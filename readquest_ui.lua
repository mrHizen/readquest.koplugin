--[[--
ReadQuest 3.6.37 — Focus statistics block shifted left.
]]

local Device = require("device")
local Dispatcher = require("dispatcher")
local Event = require("ui/event")
local Font = require("ui/font")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InfoMessage = require("ui/widget/infomessage")
local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local InputContainer = require("ui/widget/container/inputcontainer")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local RenderImage = require("ui/renderimage")
local BlitBuffer = require("ffi/blitbuffer")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")

local Core = require("readquest_core")
local I18N = require("readquest_i18n")
local VNCalendar = require("readquest_vn_calendar")
local Icons = require("readquest_icons")

local COL = Icons.COL
local Screen = Device.screen
local floor, max, min = math.floor, math.max, math.min

local function dp(n) return Screen:scaleBySize(n) end
local function clamp(v, a, b) return max(a, min(b, v)) end

-- The supplied transparent tree PNG is flattened onto the white Home canvas and
-- embedded losslessly as an 8-bit grayscale PNG in readquest_tree_art.lua.
-- Decode it only when Tree Home is first opened and reuse the buffer across
-- Canvas rebuilds. A second size may be cached for device rotation.
local TREE_ARTWORK_SOURCE_W, TREE_ARTWORK_SOURCE_H = 716, 915
local TREE_ARTWORK_CACHE, TREE_ARTWORK_CACHE_ORDER = {}, {}
local TREE_ARTWORK_DATA, TREE_ARTWORK_LOAD_ATTEMPTED
local function getTreeArtworkData()
    if TREE_ARTWORK_LOAD_ATTEMPTED then return TREE_ARTWORK_DATA end
    TREE_ARTWORK_LOAD_ATTEMPTED = true
    local ok, data = pcall(require, "readquest_tree_art")
    if ok and type(data) == "string" and #data > 32
        and data:sub(1, 8) == "\137PNG\r\n\26\n" then
        TREE_ARTWORK_DATA = data
    end
    return TREE_ARTWORK_DATA
end

local function getTreeArtworkBuffer(max_w, max_h)
    local image_data = getTreeArtworkData()
    if not image_data then return nil end
    max_w, max_h = max(1, floor(tonumber(max_w) or 1)), max(1, floor(tonumber(max_h) or 1))
    local scale = math.min(max_w / TREE_ARTWORK_SOURCE_W, max_h / TREE_ARTWORK_SOURCE_H)
    local target_w = max(1, floor(TREE_ARTWORK_SOURCE_W * scale + 0.5))
    local target_h = max(1, floor(TREE_ARTWORK_SOURCE_H * scale + 0.5))
    local cache_key = tostring(target_w) .. "x" .. tostring(target_h)
    local cached = TREE_ARTWORK_CACHE[cache_key]
    if cached then return cached.bb, cached.w, cached.h end

    local rendered
    -- PNG is handled by KOReader's generic image renderer (MuPDF fallback).
    -- The embedded file is lossless 8-bit grayscale with its original alpha
    -- composited onto white, so the resulting BlitBuffer has no alpha channel
    -- and can use the normal fast blit path on every supported framebuffer.
    local ok, result = pcall(RenderImage.renderImageData, RenderImage,
        image_data, #image_data, false, target_w, target_h)
    if ok and result then
        rendered = result
    else
        ok, result = pcall(RenderImage.renderImageDataWithMupdf, RenderImage,
            image_data, #image_data, target_w, target_h)
        if ok and result then rendered = result end
    end
    if not rendered then return nil end

    local actual_w = tonumber(rendered:getWidth()) or target_w
    local actual_h = tonumber(rendered:getHeight()) or target_h
    TREE_ARTWORK_CACHE[cache_key] = { bb = rendered, w = actual_w, h = actual_h }
    TREE_ARTWORK_CACHE_ORDER[#TREE_ARTWORK_CACHE_ORDER + 1] = cache_key
    while #TREE_ARTWORK_CACHE_ORDER > 2 do
        local oldest = table.remove(TREE_ARTWORK_CACHE_ORDER, 1)
        local old = TREE_ARTWORK_CACHE[oldest]
        TREE_ARTWORK_CACHE[oldest] = nil
        if old and old.bb and type(old.bb.free) == "function" then pcall(old.bb.free, old.bb) end
    end
    return rendered, actual_w, actual_h
end

-- Bookshelf Home uses the revised wall-cubby PNG measured for the full
-- content area below the header and above the bottom navigation. The embedded
-- grayscale source is flattened onto white and decoded lazily.
local BOOKSHELF_ARTWORK_SOURCE_W, BOOKSHELF_ARTWORK_SOURCE_H = 1072, 1231
local BOOKSHELF_ARTWORK_CACHE, BOOKSHELF_ARTWORK_CACHE_ORDER = {}, {}
local BOOKSHELF_ARTWORK_DATA, BOOKSHELF_ARTWORK_LOAD_ATTEMPTED
local function getBookshelfArtworkData()
    if BOOKSHELF_ARTWORK_LOAD_ATTEMPTED then return BOOKSHELF_ARTWORK_DATA end
    BOOKSHELF_ARTWORK_LOAD_ATTEMPTED = true
    local ok, data = pcall(require, "readquest_bookshelf_art")
    if ok and type(data) == "string" and #data > 32
        and data:sub(1, 8) == "\137PNG\r\n\26\n" then
        BOOKSHELF_ARTWORK_DATA = data
    end
    return BOOKSHELF_ARTWORK_DATA
end

local function getBookshelfArtworkBuffer(max_w, max_h)
    local image_data = getBookshelfArtworkData()
    if not image_data then return nil end
    max_w, max_h = max(1, floor(tonumber(max_w) or 1)), max(1, floor(tonumber(max_h) or 1))
    local scale = math.min(max_w / BOOKSHELF_ARTWORK_SOURCE_W, max_h / BOOKSHELF_ARTWORK_SOURCE_H)
    local target_w = max(1, floor(BOOKSHELF_ARTWORK_SOURCE_W * scale + 0.5))
    local target_h = max(1, floor(BOOKSHELF_ARTWORK_SOURCE_H * scale + 0.5))
    local cache_key = tostring(target_w) .. "x" .. tostring(target_h)
    local cached = BOOKSHELF_ARTWORK_CACHE[cache_key]
    if cached then return cached.bb, cached.w, cached.h end

    local rendered
    local ok, result = pcall(RenderImage.renderImageData, RenderImage,
        image_data, #image_data, false, target_w, target_h)
    if ok and result then
        rendered = result
    else
        ok, result = pcall(RenderImage.renderImageDataWithMupdf, RenderImage,
            image_data, #image_data, target_w, target_h)
        if ok and result then rendered = result end
    end
    if not rendered then return nil end

    local actual_w = tonumber(rendered:getWidth()) or target_w
    local actual_h = tonumber(rendered:getHeight()) or target_h
    BOOKSHELF_ARTWORK_CACHE[cache_key] = { bb = rendered, w = actual_w, h = actual_h }
    BOOKSHELF_ARTWORK_CACHE_ORDER[#BOOKSHELF_ARTWORK_CACHE_ORDER + 1] = cache_key
    while #BOOKSHELF_ARTWORK_CACHE_ORDER > 2 do
        local oldest = table.remove(BOOKSHELF_ARTWORK_CACHE_ORDER, 1)
        local old = BOOKSHELF_ARTWORK_CACHE[oldest]
        BOOKSHELF_ARTWORK_CACHE[oldest] = nil
        if old and old.bb and type(old.bb.free) == "function" then pcall(old.bb.free, old.bb) end
    end
    return rendered, actual_w, actual_h
end

-- Hardware page keys are exposed by KOReader as normalized PgFwd/PgBack
-- input groups on devices with physical page buttons. Keep feature detection
-- conservative so touchscreen-only devices never receive a non-functional row.
local function hardwarePageKeyGroups()
    local ok, has_keys = pcall(function() return Device:hasKeys() end)
    local groups = Device.input and Device.input.group
    if not ok or not has_keys or not groups or not groups.PgFwd or not groups.PgBack then
        return nil, nil
    end
    return groups.PgFwd, groups.PgBack
end

local function hardwarePageNavigationEnabled(plugin)
    local forward, backward = hardwarePageKeyGroups()
    if not forward or not backward then return false end
    local cfg = plugin and plugin.state and plugin.state.cfg
    if type(cfg) == "table" and cfg.hardware_key_navigation ~= nil then
        return cfg.hardware_key_navigation == true
    end
    -- Auto-enabled on devices where KOReader exposes both page-key groups.
    return true
end

local function validGuideRect(rect)
    return type(rect) == "table" and tonumber(rect.x) and tonumber(rect.y)
        and tonumber(rect.w) and tonumber(rect.h) and rect.w > 0 and rect.h > 0
end

-- Improve legibility for small labels across settings, detail pages, drawers
-- and dialogs. The two dense dashboards keep their existing compact scale.
local function readableFontSize(size)
    size = tonumber(size) or 16
    if size < 10 then return 10 end
    if size < 12 then return size + 1 end
    return size
end

-- Measure a short UI label with the same font face used by Canvas:text.
-- Used for responsive chips so localized strings never escape their cover.
local function measureCanvasTextWidth(text, size, bold)
    local widget = TextWidget:new{
        text = tostring(text or ""),
        face = Font:getFace(bold and "tfont" or "cfont", size or 9),
        fgcolor = COL.k,
    }
    local measured = widget:getSize()
    local width = measured and tonumber(measured.w) or 0
    if widget.free then pcall(widget.free, widget) end
    return width
end

-- Fit a label to one visual line using the same font metrics as Canvas:text.
-- Unicode code points are kept intact, and an ellipsis is included when needed.
local function fitCanvasSingleLine(text, width, size, bold)
    text = tostring(text or "")
    width = max(1, tonumber(width) or 1)
    if measureCanvasTextWidth(text, size, bold) <= width then return text end
    local chars = {}
    for ch in text:gmatch("[\1-\127\194-\244][\128-\191]*") do
        chars[#chars + 1] = ch
    end
    local lo, hi, best = 1, #chars, 0
    while lo <= hi do
        local mid = floor((lo + hi) / 2)
        local candidate = table.concat(chars, "", 1, mid):gsub("%s+$", "") .. "…"
        if measureCanvasTextWidth(candidate, size, bold) <= width then
            best = mid
            lo = mid + 1
        else
            hi = mid - 1
        end
    end
    if best <= 0 then return "…" end
    return table.concat(chars, "", 1, best):gsub("%s+$", "") .. "…"
end

-- Keep a wrapped title within a fixed number of visual lines. TextBoxWidget is
-- used only for measurement; the actual paragraph is still drawn by Canvas.
local function fitTextBoxLines(text, width, size, max_lines, bold)
    text = tostring(text or "")
    width = max(1, floor(tonumber(width) or 1))
    size = tonumber(size) or 16
    max_lines = max(1, floor(tonumber(max_lines) or 1))
    local face = Font:getFace(bold and "tfont" or "cfont", size)
    local function measure_height(value)
        local widget = TextBoxWidget:new{
            text = value,
            face = face,
            width = width,
            alignment = "left",
            fgcolor = COL.k,
        }
        local measured = widget:getSize()
        local height = measured and tonumber(measured.h) or 0
        if widget.free then pcall(widget.free, widget) end
        return height
    end
    local line_height = measure_height("Ag")
    if line_height <= 0 or measure_height(text) <= line_height * max_lines then
        return text
    end
    local chars = {}
    for ch in text:gmatch("[\1-\127\194-\244][\128-\191]*") do
        chars[#chars + 1] = ch
    end
    local lo, hi, best = 1, #chars, 0
    local max_height = line_height * max_lines
    while lo <= hi do
        local mid = floor((lo + hi) / 2)
        local prefix = table.concat(chars, "", 1, mid):gsub("%s+$", "")
        local candidate = prefix .. "…"
        if measure_height(candidate) <= max_height then
            best = mid
            lo = mid + 1
        else
            hi = mid - 1
        end
    end
    if best <= 0 then return "…" end
    return table.concat(chars, "", 1, best):gsub("%s+$", "") .. "…"
end

-- Rotated spine labels are cached independently of each Canvas scene. The
-- cache is deliberately bounded because titles vary across large libraries.
local BOOKSHELF_SPINE_LABEL_CACHE, BOOKSHELF_SPINE_LABEL_ORDER = {}, {}
local function getBookshelfSpineLabel(text, max_length, size, background_name, foreground_name)
    text = tostring(text or "")
    max_length = max(8, floor(tonumber(max_length) or 8))
    size = max(6, floor(tonumber(size) or 8))
    local cache_key = table.concat({ text, max_length, size, background_name, foreground_name }, "\1")
    local cached = BOOKSHELF_SPINE_LABEL_CACHE[cache_key]
    if cached then return cached end

    local widget = TextWidget:new{
        text = text,
        face = Font:getFace("cfont", size),
        fgcolor = COL[foreground_name] or COL.k,
        max_width = max_length,
        truncate_with_ellipsis = true,
    }
    local measured = widget:getSize()
    local width = max(1, floor(tonumber(measured and measured.w) or 1))
    local height = max(1, floor(tonumber(measured and measured.h) or 1))
    local raw, rotated
    local ok = pcall(function()
        raw = BlitBuffer.new(width, height, BlitBuffer.TYPE_BB8)
        raw:fill(COL[background_name] or COL.l)
        widget:paintTo(raw, 0, 0)
        rotated = raw:rotatedCopy(90)
    end)
    if raw and type(raw.free) == "function" then pcall(raw.free, raw) end
    if widget.free then pcall(widget.free, widget) end
    if not ok or not rotated then return nil end

    BOOKSHELF_SPINE_LABEL_CACHE[cache_key] = rotated
    BOOKSHELF_SPINE_LABEL_ORDER[#BOOKSHELF_SPINE_LABEL_ORDER + 1] = cache_key
    while #BOOKSHELF_SPINE_LABEL_ORDER > 64 do
        local oldest = table.remove(BOOKSHELF_SPINE_LABEL_ORDER, 1)
        local old = BOOKSHELF_SPINE_LABEL_CACHE[oldest]
        BOOKSHELF_SPINE_LABEL_CACHE[oldest] = nil
        if old and type(old.free) == "function" then pcall(old.free, old) end
    end
    return rotated
end

local function bookshelfBookSeed(record, index)
    local key = tostring(record and (record.book_key or record.title) or index or "")
    local seed = tonumber(index) or 0
    for i = 1, #key do seed = (seed * 33 + key:byte(i)) % 2147483647 end
    return seed
end

-- Rotate only tiny cached cover copies used by Carousel's angled neighbours.
-- The source cover stays untouched; the temporary output is a scene-owned BB.
local function rotateCoverCopy(source, degrees)
    if not source or not degrees or math.abs(degrees) < 0.5 then return nil end
    local ok, rotated = pcall(function()
        local sw, sh = source:getWidth(), source:getHeight()
        if not sw or not sh or sw < 1 or sh < 1 then return nil end
        local radians = math.rad(degrees)
        local c, si = math.cos(radians), math.sin(radians)
        local ac, as = math.abs(c), math.abs(si)
        local dw = math.max(1, math.ceil(sw * ac + sh * as))
        local dh = math.max(1, math.ceil(sw * as + sh * ac))
        local dst = BlitBuffer.new(dw, dh, source:getType())
        dst:fill(BlitBuffer.COLOR_WHITE)
        local scx, scy = (sw - 1) / 2, (sh - 1) / 2
        local dcx, dcy = (dw - 1) / 2, (dh - 1) / 2
        for y = 0, dh - 1 do
            local dy = y - dcy
            for x = 0, dw - 1 do
                local dx = x - dcx
                local sx = math.floor(c * dx + si * dy + scx + 0.5)
                local sy = math.floor(-si * dx + c * dy + scy + 0.5)
                if sx >= 0 and sx < sw and sy >= 0 and sy < sh then
                    dst:setPixel(x, y, source:getPixel(sx, sy))
                end
            end
        end
        return dst
    end)
    if ok then return rotated end
    return nil
end

local function passportXmlEscape(value)
    return tostring(value or ""):gsub("&", "&amp;"):gsub("<", "&lt;")
        :gsub(">", "&gt;"):gsub('"', "&quot;"):gsub("'", "&apos;")
end

-- Reader Passport statistics use the same user-selected source formats as
-- the page-credit engine. The default (nil/empty setting) means every file
-- type registered by KOReader is included, comics and image-based books too.
local function passportSourceSelectedAll(plugin)
    local selected = plugin and plugin.state and plugin.state.reader_passport_source_formats
    return type(selected) ~= "table" or not next(selected)
end

local function passportSourceEnabled(plugin, path, format_hint)
    if plugin and type(plugin.isReaderPassportSourceEnabled) == "function" then
        local ok, enabled = pcall(plugin.isReaderPassportSourceEnabled, plugin, path, format_hint)
        if ok then return enabled == true end
    end
    -- Compatibility fallback for a partially upgraded plugin instance. Do not
    -- silently exclude comics here: All formats is the safe/default behavior.
    return true
end

local function passportMetricText(value)
    value = tonumber(value) or 0
    if value >= 1000000 then return string.format("%.1fM", value / 1000000) end
    if value >= 10000 then return string.format("%.1fK", value / 1000) end
    return Core.fmtNum(value)
end

-- Map a tier's position to a compact 0-5 star badge. The first milestone is
-- deliberately 0★ and the final milestone is 5★.
local function rankStarScore(index, total)
    index = math.max(1, tonumber(index) or 1)
    total = math.max(1, tonumber(total) or 1)
    if total == 1 then return 3 end
    return clamp(math.floor(((index - 1) * 5 / (total - 1)) + 0.5), 0, 5)
end

local READER_PAGE_MILESTONES = { 10, 50, 100, 300, 500, 1000, 5000, 10000, 25000, 50000, 100000, 250000, 500000, 1000000 }
local READER_PAGE_MILESTONE_NAMES = {
    vi = { "Mười trang đầu tiên", "Năm mươi trang", "Trăm trang khai mở", "Ba trăm trang bền bỉ", "Năm trăm trang", "Ngàn trang tri thức", "Hành trình năm ngàn trang", "Vạn trang khai trí", "Người bền bỉ lật trang", "Biển trang sách", "Kho tri thức trăm ngàn", "Đại dương văn bản", "Thư khố nửa triệu trang", "Triệu trang huyền thoại" },
    en = { "First Ten Pages", "Fifty Pages", "One Hundred Pages", "Three Hundred Pages", "Five Hundred Pages", "One Thousand Pages", "Five Thousand Pages", "Ten Thousand Pages", "Twenty-Five Thousand Pages", "Fifty Thousand Pages", "One Hundred Thousand Pages", "A Quarter Million Pages", "Half a Million Pages", "One Million Pages" },
    fr = { "Dix premières pages", "Cinquante pages", "Cent pages", "Trois cents pages", "Cinq cents pages", "Mille pages", "Cinq mille pages", "Dix mille pages", "Vingt-cinq mille pages", "Cinquante mille pages", "Cent mille pages", "Un quart de million de pages", "Un demi-million de pages", "Un million de pages" },
    ja = { "最初の十ページ", "五十ページ", "百ページ", "三百ページ", "五百ページ", "千ページ", "五千ページ", "一万ページ", "二万五千ページ", "五万ページ", "十万ページ", "二十五万ページ", "五十万ページ", "百万ページ" },
    zh = { "最初十页", "五十页", "一百页", "三百页", "五百页", "一千页", "五千页", "一万页", "两万五千页", "五万页", "十万页", "二十五万页", "五十万页", "一百万页" },
    ko = { "첫 10페이지", "50페이지", "100페이지", "300페이지", "500페이지", "천 페이지", "오천 페이지", "일만 페이지", "이만오천 페이지", "오만 페이지", "십만 페이지", "이십오만 페이지", "오십만 페이지", "백만 페이지" },
}

local function readerPageMilestone(lang, pages)
    pages = math.max(0, tonumber(pages) or 0)
    lang = READER_PAGE_MILESTONE_NAMES[lang] and lang or "en"
    local index = 1
    for i, target in ipairs(READER_PAGE_MILESTONES) do
        if pages >= target then index = math.min(#READER_PAGE_MILESTONES, i + 1) else break end
    end
    local target = READER_PAGE_MILESTONES[index]
    local title = READER_PAGE_MILESTONE_NAMES[lang][index]
    local progress = target and clamp(pages / target, 0, 1) or 1
    return title, rankStarScore(index, #READER_PAGE_MILESTONES), target or READER_PAGE_MILESTONES[#READER_PAGE_MILESTONES], progress, index
end

-- Reader achievement names are user-facing strings too. Keep the original
-- Vietnamese names, but generate fully localized titles for every supported
-- language instead of leaking Vietnamese text into unlock notifications.
-- Page milestones reuse the richer, translated names defined above.
local READER_AWARD_TITLE_FORMATS = {
    en = {
        books = "Books completed: %s",
        streak = "Reading streak: %s days",
        authors = "Authors read: %s",
        genres = "Subjects explored: %s",
        active_days = "Active reading days: %s",
        long_book = "Read a %s-page book",
        best_day = "Pages read in one day: %s",
        year_books = "Books completed this year: %s",
    },
    fr = {
        books = "Livres terminés : %s",
        streak = "Jours de lecture consécutifs : %s",
        authors = "Auteurs lus : %s",
        genres = "Sujets explorés : %s",
        active_days = "Jours de lecture active : %s",
        long_book = "Lire un livre de %s pages",
        best_day = "Pages lues en une journée : %s",
        year_books = "Livres terminés cette année : %s",
    },
    ja = {
        books = "%s冊読了",
        streak = "連続読書：%s日",
        authors = "読んだ著者：%s人",
        genres = "探索したテーマ：%s件",
        active_days = "読書活動日数：%s日",
        long_book = "%sページの本を読了",
        best_day = "1日の読書ページ数：%s",
        year_books = "今年読了した本：%s冊",
    },
    zh = {
        books = "已读完 %s 本书",
        streak = "连续阅读：%s 天",
        authors = "阅读过的作者：%s 位",
        genres = "探索的主题：%s 个",
        active_days = "活跃阅读天数：%s 天",
        long_book = "读完一本 %s 页的书",
        best_day = "单日阅读页数：%s",
        year_books = "今年读完的书：%s 本",
    },
    ko = {
        books = "%s권 완독",
        streak = "%s일 연속 독서",
        authors = "읽은 작가: %s명",
        genres = "탐색한 주제: %s개",
        active_days = "독서 활동 일수: %s일",
        long_book = "%s페이지 책 완독",
        best_day = "하루 독서 페이지: %s",
        year_books = "올해 완독한 책: %s권",
    },
}

local function readerAwardMilestoneTitle(lang, prefix, target, index, vietnamese_names)
    if lang == "vi" then
        return vietnamese_names and vietnamese_names[index]
            or ("Đạt mốc " .. passportMetricText(target))
    end
    if prefix == "pages" then
        local names = READER_PAGE_MILESTONE_NAMES[lang] or READER_PAGE_MILESTONE_NAMES.en
        return names[index] or names[1]
    end
    local formats = READER_AWARD_TITLE_FORMATS[lang] or READER_AWARD_TITLE_FORMATS.en
    local template = formats[prefix] or "Milestone: %s"
    return string.format(template, passportMetricText(target))
end

-- Shared device status for both the Home and in-reader Quick Controls panels.
-- Read KOReader's PowerD backend defensively: some devices expose no battery.
local function getQuickStatus()
    local status_time = os.date("%H:%M")
    local status_date = os.date("%d/%m/%Y")
    local battery_percent
    local has_battery_ok, has_battery = pcall(function() return Device:hasBattery() end)
    if has_battery_ok and has_battery then
        local power_ok, power = pcall(function() return Device:getPowerDevice() end)
        if power_ok and type(power) == "table" and type(power.getCapacity) == "function" then
            local capacity_ok, capacity = pcall(function() return power:getCapacity() end)
            if capacity_ok then
                capacity = tonumber(capacity)
                if capacity then
                    if Device.hasAuxBattery then
                        local aux_supported_ok, aux_supported = pcall(function() return Device:hasAuxBattery() end)
                        if aux_supported_ok and aux_supported and power.isAuxBatteryConnected
                            and power.getAuxCapacity then
                            local connected_ok, connected = pcall(function() return power:isAuxBatteryConnected() end)
                            if connected_ok and connected then
                                local aux_ok, aux_capacity = pcall(function() return power:getAuxCapacity() end)
                                if aux_ok and tonumber(aux_capacity) then
                                    capacity = capacity + tonumber(aux_capacity)
                                end
                            end
                        end
                    end
                    battery_percent = tostring(clamp(math.floor(capacity + 0.5), 0, 100)) .. "%"
                end
            end
        end
    end
    return status_time, status_date, battery_percent
end

-- Draw icon + readable value for each status field, right-aligned before the X.
-- Returns the width used so the title can reserve enough room on narrow screens.
local function drawQuickStatus(self, right_x, y, max_width)
    local status_time, status_date, battery_percent = getQuickStatus()
    local compact = max_width < dp(220)
    local icon_size = dp(compact and 14 or 16)
    local font_size = compact and 11 or 13
    local gap = dp(compact and 2 or 3)
    local item_gap = dp(compact and 5 or 7)
    local items = {
        { icon = "clock", value = status_time, text_w = dp(compact and 37 or 43) },
        { icon = "calendar", value = status_date, text_w = dp(compact and 70 or 80) },
    }
    if battery_percent then
        items[#items + 1] = { icon = "battery", value = battery_percent, text_w = dp(compact and 29 or 34) }
    end
    local total_w = 0
    for i, item in ipairs(items) do
        total_w = total_w + icon_size + gap + item.text_w
        if i < #items then total_w = total_w + item_gap end
    end
    local x = right_x - total_w
    for _, item in ipairs(items) do
        self:icon(x, y + dp(4), icon_size, item.icon)
        self:text(x + icon_size + gap, y, item.value, font_size,
            { boxw = item.text_w, boxh = dp(25), maxw = item.text_w, c = "d" })
        x = x + icon_size + gap + item.text_w + item_gap
    end
    return total_w
end

-- Digital clock and date shown in the Book Collection header between
-- the identity block and the level / Quick Controls cluster.
local function drawHomeHeaderClock(self, x, y, right_limit)
    local time_text, date_text, battery_percent = getQuickStatus()
    local available = right_limit - x
    local battery_required_w = dp(48) + dp(3) + dp(66) + dp(3) + dp(13) + dp(2) + dp(26)
    local show_battery = battery_percent ~= nil and available >= battery_required_w
    -- Make a little room for the battery on narrower portrait headers without
    -- shrinking the date so far that it becomes hard to read.
    local time_w = dp(show_battery and 48 or 62)
    local date_w = dp(show_battery and 66 or 82)
    local gap = dp(show_battery and 3 or 7)
    local battery_icon_w = dp(13)
    local battery_text_w = dp(26)
    local battery_gap = dp(2)
    if available < time_w then return end

    local _, _, time_item = self:text(x, y, time_text, show_battery and 18 or 20,
        { bold = true, boxw = time_w, boxh = dp(36), maxw = time_w })
    local date_item, battery_item
    local date_x = x + time_w + gap
    if available >= time_w + gap + date_w then
        local _, _, item = self:text(date_x, y + dp(7), date_text, show_battery and 10 or 11,
            { boxw = date_w, boxh = dp(25), maxw = date_w, c = "d" })
        date_item = item

        local battery_x = date_x + date_w + gap
        local battery_total_w = battery_icon_w + battery_gap + battery_text_w
        if show_battery and available >= time_w + gap + date_w + gap + battery_total_w then
            -- Align the battery glyph to the *painted text*, not to the text
            -- origin. Canvas:text vertically centers glyphs inside boxh, while
            -- Canvas:icon uses the top-left of a square. The two origins are
            -- therefore not interchangeable (especially at this small size).
            local _, _, item = self:text(battery_x + battery_icon_w + battery_gap, y + dp(7),
                battery_percent, 10, { boxw = battery_text_w, boxh = dp(25), maxw = battery_text_w, c = "d" })
            battery_item = item
            local text_height = dp(10)
            if item and item.tw and type(item.tw.getSize) == "function" then
                local text_size = item.tw:getSize()
                if type(text_size) == "table" and tonumber(text_size.h) then
                    text_height = tonumber(text_size.h)
                end
            end
            -- The custom horizontal battery drawing is centered in its icon
            -- square (visible body spans y=27..73 in a 0..100 viewBox). Center
            -- that square on the actual percentage glyph for precise alignment.
            local icon_y = floor((item and item.y or (y + dp(7)))
                + (text_height - battery_icon_w) / 2 + 0.5)
            self:icon(battery_x, icon_y, battery_icon_w, "battery")
        end
    end
    self._rq_home_clock_items = { time = time_item, date = date_item, battery = battery_item }
end

local function copyArray(source)
    local out = {}
    for i, value in ipairs(source or {}) do out[i] = value end
    return out
end

local function getFrontlightInfo()
    local supported_ok, supported = pcall(Device.hasFrontlight, Device)
    if not supported_ok or not supported then return nil end
    local power_ok, power = pcall(Device.getPowerDevice, Device)
    if not power_ok or type(power) ~= "table" then return nil end
    local minimum = tonumber(power.fl_min) or 0
    local maximum = tonumber(power.fl_max) or 100
    if maximum <= minimum then maximum = minimum + 100 end
    local intensity
    if type(power.frontlightIntensity) == "function" then
        local value_ok, value = pcall(power.frontlightIntensity, power)
        if value_ok then intensity = tonumber(value) end
    end
    if intensity == nil then intensity = tonumber(power.fl_intensity or power.intensity) end
    if intensity == nil then intensity = minimum end
    intensity = clamp(intensity, minimum, maximum)
    return power, minimum, maximum, intensity
end

local function setFrontlightIntensity(power, value)
    if type(power) ~= "table" then return false end
    if type(power.setIntensity) == "function" then
        local ok, result = pcall(power.setIntensity, power, value)
        if ok and result ~= false then return true end
    end
    -- Compatibility path for devices whose power backend is driven by the
    -- DeviceListener event rather than exposing PowerD:setIntensity directly.
    local ok = pcall(function()
        UIManager:broadcastEvent(Event:new("SetFlIntensity", value))
    end)
    return ok
end

local function getWarmthInfo()
    -- Natural light (warm/amber LED) is a separate hardware capability from
    -- ordinary frontlight. Never show a slider unless KOReader exposes the
    -- conversion and setter API for this device.
    local supported_ok, supported = pcall(Device.hasNaturalLight, Device)
    if not supported_ok or not supported then return nil end
    local power_ok, power = pcall(Device.getPowerDevice, Device)
    if not power_ok or type(power) ~= "table" then return nil end
    if type(power.frontlightWarmth) ~= "function"
        or type(power.toNativeWarmth) ~= "function"
        or type(power.fromNativeWarmth) ~= "function"
        or type(power.setWarmth) ~= "function" then
        return nil
    end
    local minimum = tonumber(power.fl_warmth_min)
    local maximum = tonumber(power.fl_warmth_max)
    if not minimum or not maximum or maximum <= minimum then return nil end
    local ok, normalized = pcall(power.frontlightWarmth, power)
    if not ok or tonumber(normalized) == nil then return nil end
    local native_ok, native = pcall(power.toNativeWarmth, power, normalized)
    if not native_ok or tonumber(native) == nil then return nil end
    native = clamp(tonumber(native), minimum, maximum)
    return power, minimum, maximum, native
end

local function setWarmthNative(power, value)
    if type(power) ~= "table" or type(power.fromNativeWarmth) ~= "function"
        or type(power.setWarmth) ~= "function" then return false end
    local converted_ok, normalized = pcall(power.fromNativeWarmth, power, value)
    if not converted_ok or tonumber(normalized) == nil then return false end
    local set_ok, result = pcall(power.setWarmth, power, normalized)
    return set_ok and result ~= false
end

local function settingEnabled(settings, key)
    if not settings or type(settings.readSetting) ~= "function" then return true end
    local ok, value = pcall(settings.readSetting, settings, key)
    return not ok or value ~= false
end

local function getQuickSliderVisibility(owner)
    local settings = owner and owner.plugin and owner.plugin.settings
    local brightness = settingEnabled(settings, "quick_controls_show_brightness") and getFrontlightInfo() ~= nil
    local warmth = settingEnabled(settings, "quick_controls_show_warmth") and getWarmthInfo() ~= nil
    return brightness, warmth
end

local function quickControlsShowLabels(owner)
    local settings = owner and owner.plugin and owner.plugin.settings
    -- The preference is opt-out: existing installations keep their current
    -- labelled layout until the user explicitly turns labels off.
    return settingEnabled(settings, "quick_controls_show_labels")
end

local function paint(bb, x, y, w, h, col)
    if w > 0 and h > 0 then bb:paintRect(x, y, w, h, col) end
end

local function fillRound(bb, x, y, w, h, r, col)
    if w <= 0 or h <= 0 then return end
    r = max(0, min(r, floor(min(w, h) / 2)))
    if r == 0 then
        paint(bb, x, y, w, h, col)
        return
    end
    for i = 0, r - 1 do
        local dy = r - i - 0.5
        local inset = r - floor(math.sqrt(r * r - dy * dy) + 0.5)
        paint(bb, x + inset, y + i, w - 2 * inset, 1, col)
        paint(bb, x + inset, y + h - 1 - i, w - 2 * inset, 1, col)
    end
    paint(bb, x, y + r, w, h - 2 * r, col)
end

local function fillCircle(bb, cx, cy, r, col)
    for dy = -r, r do
        local dx = floor(math.sqrt(r * r - dy * dy) + 0.5)
        paint(bb, cx - dx, cy + dy, 2 * dx + 1, 1, col)
    end
end

local function drawItem(bb, it)
    local t = it.t
    if t == "rect" then
        paint(bb, it.x, it.y, it.w, it.h, COL[it.c])
    elseif t == "round" then
        fillRound(bb, it.x, it.y, it.w, it.h, it.r, COL[it.c])
    elseif t == "frame" then
        fillRound(bb, it.x, it.y, it.w, it.h, it.r, COL[it.c])
        fillRound(bb, it.x + it.th, it.y + it.th, it.w - 2 * it.th, it.h - 2 * it.th,
                  max(0, it.r - it.th), COL[it.fill])
    elseif t == "circle" then
        fillCircle(bb, it.x, it.y, it.r, COL[it.c])
    elseif t == "livebar" then
        local g = it.g or 3
        local ix, iy = it.x + g, it.y + g
        local iw, ih = it.w - 2 * g, it.h - 2 * g
        local fw = floor(max(0, iw) * clamp(it.frac or 0, 0, 1))
        if fw > 0 and ih > 0 then
            fillRound(bb, ix, iy, fw, ih, floor(ih / 2), COL[it.c or "k"])
        end
    elseif t == "line" then
        local dx, dy = it.x2 - it.x1, it.y2 - it.y1
        local n = max(1, floor(max(math.abs(dx), math.abs(dy))))
        local thickness = max(1, it.th or 2)
        local half = floor(thickness / 2)
        for i = 0, n do
            local px = floor(it.x1 + dx * i / n + 0.5)
            local py = floor(it.y1 + dy * i / n + 0.5)
            paint(bb, px - half, py - half, thickness, thickness, COL[it.c])
        end
    elseif t == "text" then
        it.tw:paintTo(bb, it.x, it.y)
    elseif t == "icon" then
        Icons.draw(bb, it.name, it.x, it.y, it.size, it.mono)
    elseif (t == "cover" or t == "tree_art") and it.bb then
        local bw = it.bb:getWidth()
        local bh = it.bb:getHeight()
        if bw > 0 and bh > 0 then
            bb:blitFrom(it.bb, it.x, it.y, 0, 0, math.min(bw, it.w), math.min(bh, it.h))
        end
    end
end

-- ---------------------------------------------------------------------
-- Canvas
-- ---------------------------------------------------------------------
local Canvas = InputContainer:extend{ modal = false }

function Canvas:freeScene()
    for _, it in ipairs(self.items or {}) do
        if it.tw and it.tw.free then pcall(it.tw.free, it.tw) end
        -- The displayed/scaled cover belongs to this scene and is freed here.
        -- BookInfoManager's decoded source buffer is freed immediately after scaling.
        if it.owned_bb and it.owned_bb.free then pcall(it.owned_bb.free, it.owned_bb) end
    end
end

function Canvas:resetScene()
    self:freeScene()
    self.items = {}
    self.hits = {}
    -- Hit regions must only exist while their controls are actually drawn.
    -- Otherwise a closed Quick Controls panel can keep intercepting Home taps.
    self._brightness_slider_rect = nil
    self._warmth_slider_rect = nil
    self._page_slider_rect = nil
    self._page_slider_visual = nil
    self._brightness_slider_visual = nil
    self._warmth_slider_visual = nil
    self._quick_controls_panel_drawn = false
    self._quick_brightness_visible = false
    self._quick_warmth_visible = false
    self._quick_controls_overlay_items_start = nil
    self._base_items = nil
    self._base_hits = nil
    self._rq_book_cover_regions = {}
    self._rq_last_tap_rect = nil
end

function Canvas:sliderInteractionAllowed(which)
    -- Hub keeps its canvas alive while the optional Quick Controls overlay is
    -- closed. Never let a stale slider rectangle intercept Home interactions.
    if self.screen ~= nil then
        if not self.quick_controls_open or not self._quick_controls_panel_drawn then return false end
        if which == "brightness" and not self._quick_brightness_visible then return false end
        if which == "warmth" and not self._quick_warmth_visible then return false end
    end
    return true
end

function Canvas:add(it) self.items[#self.items + 1] = it; return it end

function Canvas:fill(x, y, w, h, c)
    self:add{ t = "rect", x = floor(x), y = floor(y), w = floor(w), h = floor(h), c = c or "k" }
end

function Canvas:round(x, y, w, h, r, c)
    self:add{ t = "round", x = floor(x), y = floor(y), w = floor(w), h = floor(h), r = floor(r), c = c or "k" }
end

function Canvas:frame(x, y, w, h, r, th, fill, c)
    self:add{ t = "frame", x = floor(x), y = floor(y), w = floor(w), h = floor(h), r = floor(r),
              th = th or 2, fill = fill or "w", c = c or "k" }
end

function Canvas:circle(cx, cy, r, c)
    return self:add{ t = "circle", x = floor(cx), y = floor(cy), r = floor(r), c = c or "k" }
end

function Canvas:line(x1, y1, x2, y2, thickness, c)
    self:add{ t = "line", x1 = floor(x1), y1 = floor(y1), x2 = floor(x2), y2 = floor(y2),
        th = floor(thickness or 2), c = c or "k" }
end

function Canvas:icon(x, y, size, name, mono)
    self:add{ t = "icon", x = floor(x), y = floor(y), size = floor(size), name = name, mono = mono }
end

function Canvas:hit(x, y, w, h, fn)
    self.hits[#self.hits + 1] = { x = floor(x), y = floor(y), w = floor(w), h = floor(h), fn = fn }
end

function Canvas:liveBar(x, y, w, h, frac)
    local th = max(2, dp(1))
    self:frame(x, y, w, h, floor(h / 2), th, "w", "k")
    local g = th + 2
    return self:add{
        t = "livebar", x = floor(x), y = floor(y), w = floor(w), h = floor(h),
        g = g, frac = clamp(frac or 0, 0, 1), c = "k",
    }
end

function Canvas:updateTextItem(item, value)
    if not item or item.t ~= "text" then return false end
    local o = item.opts or {}
    local tw = TextWidget:new{
        text = tostring(value or ""),
        face = Font:getFace(o.bold and "tfont" or "cfont", item.size or 12),
        fgcolor = COL[o.c or "k"],
        max_width = o.maxw,
    }
    local sz = tw:getSize()
    local px, py = item.origin_x or item.x, item.origin_y or item.y
    if o.boxw then
        if o.align == "center" then px = px + (o.boxw - sz.w) / 2
        elseif o.align == "right" then px = px + o.boxw - sz.w end
    end
    if o.boxh then py = py + (o.boxh - sz.h) / 2 end
    if item.tw and item.tw.free then pcall(item.tw.free, item.tw) end
    item.tw = tw
    item.x, item.y = floor(px), floor(py)
    item.text = tostring(value or "")
    return true
end

function Canvas:refreshSliderRegion(rect)
    if not rect then
        UIManager:setDirty(self, "fast")
        return
    end
    -- Fast waveform updates only the slider band. Avoid a full-panel flash on
    -- every e-ink pan sample while the finger is moving.
    local x = max(0, floor(rect.x - dp(4)))
    local y = max(0, floor(rect.y - dp(30)))
    local w = min(self.W - x, floor(rect.w + dp(8)))
    local h = min(self.H - y, floor(rect.h + dp(38)))
    UIManager:setDirty(self, "fast", Geom:new{ x = x, y = y, w = max(1, w), h = max(1, h) })
end

function Canvas:updateLightSlider(which, value, minimum, maximum)
    local visual = which == "brightness" and self._brightness_slider_visual or self._warmth_slider_visual
    if not visual then return false end
    local percent = floor((clamp(value, minimum, maximum) - minimum) / max(1, maximum - minimum) * 100 + 0.5)
    local fraction = percent / 100
    if visual.fill then visual.fill.frac = fraction end
    local knob_x = visual.track_x + dp(4) + floor((visual.track_w - dp(8)) * fraction + 0.5)
    if visual.knob then visual.knob.x = knob_x end
    if visual.knob_inner then visual.knob_inner.x = knob_x end
    self:updateTextItem(visual.value_text, tostring(percent) .. "%")
    self:refreshSliderRegion(visual.rect)
    return true
end

function Canvas:drawBrightnessSlider(x, y, w)
    local power, minimum, maximum, intensity = getFrontlightInfo()
    if not power then
        self._brightness_slider_rect = nil
        self._brightness_slider_visual = nil
        return 0
    end
    local percent = floor(((intensity - minimum) / (maximum - minimum)) * 100 + 0.5)
    self:icon(x, y + dp(1), dp(18), "bulb")
    local label = type(self.bcText) == "function" and self:bcText("Brightness", "Độ sáng") or "Brightness"
    self:text(x + dp(25), y, label, 12, { bold = true, boxh = dp(20) })
    local _, _, value_text = self:text(x + w - dp(44), y, tostring(percent) .. "%", 12,
        { align = "right", boxw = dp(44), boxh = dp(20), bold = true })
    local track_x = x + dp(4)
    local track_y = y + dp(27)
    local track_w = max(dp(70), w - dp(8))
    local track_h = dp(9)
    local fill = self:liveBar(track_x, track_y, track_w, track_h, percent / 100)
    local knob_x = track_x + dp(4) + floor((track_w - dp(8)) * percent / 100 + 0.5)
    local knob = self:circle(knob_x, track_y + floor(track_h / 2), dp(7), "k")
    local knob_inner = self:circle(knob_x, track_y + floor(track_h / 2), dp(3), "w")
    local rect = { x = track_x, y = track_y - dp(8), w = track_w, h = dp(27), min = minimum, max = maximum }
    self._brightness_slider_rect = rect
    self._brightness_slider_visual = {
        value_text = value_text, fill = fill, knob = knob, knob_inner = knob_inner,
        track_x = track_x, track_w = track_w, rect = rect,
    }
    return dp(43)
end

function Canvas:drawWarmthSlider(x, y, w)
    local power, minimum, maximum, native = getWarmthInfo()
    if not power then
        self._warmth_slider_rect = nil
        self._warmth_slider_visual = nil
        return 0
    end
    local percent = floor(((native - minimum) / (maximum - minimum)) * 100 + 0.5)
    self:icon(x, y + dp(1), dp(18), "warmth")
    local label = type(self.bcText) == "function" and self:bcText("Warm light", "Ánh sáng vàng") or "Warm light"
    self:text(x + dp(25), y, label, 12, { bold = true, boxh = dp(20) })
    local _, _, value_text = self:text(x + w - dp(44), y, tostring(percent) .. "%", 12,
        { align = "right", boxw = dp(44), boxh = dp(20), bold = true })
    local track_x = x + dp(4)
    local track_y = y + dp(27)
    local track_w = max(dp(70), w - dp(8))
    local track_h = dp(9)
    local fill = self:liveBar(track_x, track_y, track_w, track_h, percent / 100)
    local knob_x = track_x + dp(4) + floor((track_w - dp(8)) * percent / 100 + 0.5)
    local knob = self:circle(knob_x, track_y + floor(track_h / 2), dp(7), "k")
    local knob_inner = self:circle(knob_x, track_y + floor(track_h / 2), dp(3), "w")
    local rect = { x = track_x, y = track_y - dp(8), w = track_w, h = dp(27), min = minimum, max = maximum }
    self._warmth_slider_rect = rect
    self._warmth_slider_visual = {
        value_text = value_text, fill = fill, knob = knob, knob_inner = knob_inner,
        track_x = track_x, track_w = track_w, rect = rect,
    }
    return dp(43)
end

function Canvas:redrawBrightnessUI()
    -- Retained for non-drag callers: the current slider scene is updated in
    -- place and only its local screen region is refreshed.
    if self._brightness_slider_visual then
        self:refreshSliderRegion(self._brightness_slider_visual.rect)
    elseif self._warmth_slider_visual then
        self:refreshSliderRegion(self._warmth_slider_visual.rect)
    else
        UIManager:setDirty(self, "fast")
    end
end

function Canvas:applyBrightnessFromX(x)
    local rect = self._brightness_slider_rect
    if not rect then return false end
    local power, minimum, maximum = getFrontlightInfo()
    if not power then return false end
    local fraction = clamp((x - rect.x) / max(1, rect.w), 0, 1)
    local value = floor(minimum + (maximum - minimum) * fraction + 0.5)
    if value == self._brightness_last_applied then return true end
    if setFrontlightIntensity(power, value) then
        self._brightness_last_applied = value
        self:updateLightSlider("brightness", value, minimum, maximum)
        return true
    end
    return false
end

function Canvas:applyWarmthFromX(x)
    local rect = self._warmth_slider_rect
    if not rect then return false end
    local power, minimum, maximum = getWarmthInfo()
    if not power then return false end
    local fraction = clamp((x - rect.x) / max(1, rect.w), 0, 1)
    local value = floor(minimum + (maximum - minimum) * fraction + 0.5)
    if value == self._warmth_last_applied then return true end
    if setWarmthNative(power, value) then
        self._warmth_last_applied = value
        self:updateLightSlider("warmth", value, minimum, maximum)
        return true
    end
    return false
end

local function pointInSlider(rect, pos)
    return rect ~= nil and pos ~= nil
        and pos.x >= rect.x and pos.x <= rect.x + rect.w
        and pos.y >= rect.y and pos.y <= rect.y + rect.h
end

function Canvas:beginSliderDrag(pos)
    if not pos then return false end
    self._slider_touch_origin = { x = pos.x, y = pos.y }
    self._active_light_slider = nil
    self._brightness_dragging = false
    self._warmth_dragging = false
    if self._page_slider_rect and pointInSlider(self._page_slider_rect, pos) then
        self._active_light_slider = "page"
        self._page_slider_last_x = pos.x
        if type(self.pageFromSliderX) == "function" then
            self._page_slider_preview = self:pageFromSliderX(pos.x)
        end
    elseif self:sliderInteractionAllowed("brightness")
        and pointInSlider(self._brightness_slider_rect, pos) then
        self._active_light_slider = "brightness"
        self._brightness_dragging = true
        self:applyBrightnessFromX(pos.x)
    elseif self:sliderInteractionAllowed("warmth")
        and pointInSlider(self._warmth_slider_rect, pos) then
        self._active_light_slider = "warmth"
        self._warmth_dragging = true
        self:applyWarmthFromX(pos.x)
    end
    return self._active_light_slider ~= nil
end

function Canvas:onTouchScreen(_, ges)
    local pos = ges and (ges.pos or ges.start_pos or ges.start)
    return self:beginSliderDrag(pos)
end

function Canvas:onPanScreen(_, ges)
    local pos = ges and ges.pos
    if not self._active_light_slider then
        -- Some e-ink touch drivers only emit a hold-pan sequence (not a plain
        -- touch start) for a press-and-drag. Recover the original slider here.
        local start = self._slider_touch_origin or (ges and (ges.start_pos or ges.start)) or pos
        if start then self:beginSliderDrag(start) end
    end
    if not self._active_light_slider then return false end
    if pos then
        self._slider_pan_consumed = true
        if self._active_light_slider == "brightness" then
            self:applyBrightnessFromX(pos.x)
        elseif self._active_light_slider == "warmth" then
            self:applyWarmthFromX(pos.x)
        elseif self._active_light_slider == "page" then
            self._page_slider_last_x = pos.x
            if type(self.pageFromSliderX) == "function" then
                self._page_slider_preview = self:pageFromSliderX(pos.x)
                self:updatePageSliderVisual(self._page_slider_preview)
                if type(self.previewSeekToPage) == "function" then
                    self:previewSeekToPage(self._page_slider_preview)
                end
            end
        end
    end
    return true
end

function Canvas:onPanReleaseScreen()
    local active = self._active_light_slider
    local was_dragging = active ~= nil
    self._active_light_slider = nil
    self._brightness_dragging = false
    self._warmth_dragging = false
    self._brightness_last_applied = nil
    self._warmth_last_applied = nil
    self._slider_touch_origin = nil
    if self._slider_pan_consumed then
        self._ignore_slider_tap = true
        self._slider_pan_consumed = nil
        UIManager:scheduleIn(0.22, function() self._ignore_slider_tap = nil end)
    end
    if active == "page" then
        local page = self._page_slider_preview
        self._page_slider_preview = nil
        if not page and self._page_slider_last_x and type(self.pageFromSliderX) == "function" then
            page = self:pageFromSliderX(self._page_slider_last_x)
        end
        self._page_slider_last_x = nil
        if page and type(self.commitPageDrag) == "function" then
            self:commitPageDrag(page)
        elseif page and type(self.seekToPage) == "function" then
            self:seekToPage(page)
        end
        return true
    end
    self._brightness_pending_redraw = false
    self._warmth_pending_redraw = false
    if active == "brightness" and self._brightness_slider_visual then
        self:refreshSliderRegion(self._brightness_slider_visual.rect)
    elseif active == "warmth" and self._warmth_slider_visual then
        self:refreshSliderRegion(self._warmth_slider_visual.rect)
    end
    return was_dragging
end

function Canvas:text(x, y, str, size, o)
    o = o or {}
    local original_size = tonumber(size) or 16
    if self.screen ~= "home" and self.screen ~= "book_collection" then
        size = readableFontSize(original_size)
        if original_size <= 10 and o.bold == nil then o.bold = true end
    end
    local tw = TextWidget:new{
        text = tostring(str or ""),
        face = Font:getFace(o.bold and "tfont" or "cfont", size),
        fgcolor = COL[o.c or "k"],
        max_width = o.maxw,
    }
    local sz = tw:getSize()
    local w, h = sz.w, sz.h
    local px, py = x, y
    if o.boxw then
        if o.align == "center" then px = x + (o.boxw - w) / 2
        elseif o.align == "right" then px = x + o.boxw - w end
    end
    if o.boxh then py = y + (o.boxh - h) / 2 end
    local opts = {}
    for k, v in pairs(o) do opts[k] = v end
    local item = self:add{
        t = "text", tw = tw, x = floor(px), y = floor(py),
        origin_x = x, origin_y = y, size = size, opts = opts, text = tostring(str or ""),
    }
    return w, h, item
end

function Canvas:para(x, y, w, str, size, o)
    o = o or {}
    local original_size = tonumber(size) or 16
    if self.screen ~= "home" and self.screen ~= "book_collection" then
        size = readableFontSize(original_size)
        if original_size <= 10 and o.bold == nil then o.bold = true end
    end
    local tb = TextBoxWidget:new{
        text = tostring(str or ""),
        face = Font:getFace(o.bold and "tfont" or "cfont", size),
        width = floor(w),
        alignment = o.align or "left",
        fgcolor = COL[o.c or "k"],
    }
    local h = tb:getSize().h
    self:add{ t = "text", tw = tb, x = floor(x), y = floor(y) }
    return h
end

function Canvas.measurePara(str, size, w, bold)
    local original_size = tonumber(size) or 16
    size = readableFontSize(original_size)
    if original_size <= 10 then bold = true end
    local tb = TextBoxWidget:new{
        text = tostring(str or ""),
        face = Font:getFace(bold and "tfont" or "cfont", size),
        width = floor(w),
    }
    local h = tb:getSize().h
    if tb.free then pcall(tb.free, tb) end
    return h
end

function Canvas:bar(x, y, w, h, frac)
    frac = clamp(frac or 0, 0, 1)
    local th = max(2, dp(1))
    self:frame(x, y, w, h, floor(h / 2), th, "w", "k")
    local g = th + 2
    local ix, iy, iw, ih = x + g, y + g, w - 2 * g, h - 2 * g
    local fw = floor(iw * frac)
    if fw > 0 and ih > 0 then
        self:round(ix, iy, fw, ih, floor(ih / 2), "k")
    end
end

function Canvas:button(x, y, w, h, label, fn, o)
    o = o or {}
    local style = o.style or "outline"
    local r = o.r or dp(12)
    local fg = "k"
    if style == "solid" then
        self:round(x, y, w, h, r, "k")
        fg = "w"
    elseif style == "disabled" then
        self:round(x, y, w, h, r, "w")
        self:frame(x, y, w, h, r, 2, "w", "m")
        fg = "m"
    else
        -- Outline controls always paint their own white face. This prevents a
        -- stale/underlying dark pixel region from making an inactive Like or
        -- TBR action look selected after navigating between screens.
        self:round(x, y, w, h, r, "w")
        self:frame(x, y, w, h, r, 2, "w", "k")
    end
    local label_size = o.size or 18
    if o.icon and Icons.has(o.icon) then
        -- Keep icon + label as one centered group. Measuring with the same face
        -- used by Canvas:text avoids shifting the group when KOReader scales UI
        -- fonts on compact screens. Icons inherit the button foreground, too.
        local icon_size = min(tonumber(o.icon_size) or dp(13), max(dp(10), h - dp(8)))
        local icon_gap = tonumber(o.icon_gap) or dp(4)
        local text_max_w = max(dp(12), w - dp(16) - icon_size - icon_gap)
        local face = Font:getFace(o.bold and "tfont" or "cfont", label_size)
        local probe = TextWidget:new{
            text = tostring(label or ""), face = face, fgcolor = COL[fg],
            max_width = text_max_w,
        }
        local probe_size = probe:getSize()
        local measured_w = max(0, tonumber(probe_size and probe_size.w) or 0)
        if probe.free then pcall(probe.free, probe) end
        local text_w = min(measured_w, text_max_w)
        local group_w = icon_size + icon_gap + text_w
        local group_x = x + (w - group_w) / 2
        self:icon(group_x, y + (h - icon_size) / 2, icon_size, o.icon, fg)
        self:text(group_x + icon_size + icon_gap, y, label, label_size,
            { bold = o.bold, c = fg, boxh = h, maxw = text_max_w })
    else
        self:text(x + dp(6), y, label, label_size,
            { bold = o.bold, c = fg, align = "center", boxw = w - dp(12), boxh = h, maxw = w - dp(12) })
    end
    if fn and style ~= "disabled" then self:hit(x, y, w, h, fn) end
end

function Canvas:paintTo(bb)
    for _, it in ipairs(self.items or {}) do
        local ok, err = pcall(drawItem, bb, it)
        if not ok then self.paint_err = tostring(err) end
    end
end

-- A one-frame visual acknowledgement attached to the tapped book cover.
-- It is deliberately not a toast/progress dialog: only a small cover region
-- is refreshed once, then KOReader's existing seamless open path is invoked.
local BookOpeningFeedback = Canvas:extend{ modal = false, covers_fullscreen = false }

function BookOpeningFeedback:init()
    local r = self.cover_rect or {}
    local x = clamp(floor(tonumber(r.x) or 0), 0, Screen:getWidth() - 1)
    local y = clamp(floor(tonumber(r.y) or 0), 0, Screen:getHeight() - 1)
    local w = max(1, min(floor(tonumber(r.w) or dp(48)), Screen:getWidth() - x))
    local h = max(1, min(floor(tonumber(r.h) or dp(60)), Screen:getHeight() - y))
    self.cover_rect = { x = x, y = y, w = w, h = h }
    self.W, self.H = Screen:getWidth(), Screen:getHeight()
    -- Keep a full-screen widget coordinate space so the absolute cover rect
    -- lines up with the Hub canvas, but request a refresh of this cover region
    -- only. This avoids a full-screen repaint on e-ink.
    self.dimen = Geom:new{ x = 0, y = 0, w = self.W, h = self.H }
    self.refresh_region = Geom:new{ x = x, y = y, w = w, h = h }
    self:resetScene()

    -- Draw a transparent outline: never paint an opaque white frame over the
    -- actual cover. A few line primitives are cheaper than rebuilding a cover
    -- or re-rendering the Home scene.
    local border = max(1, dp(2))
    if w >= dp(22) and h >= dp(28) then
        local left, top = x + dp(1), y + dp(1)
        local right, bottom = x + w - dp(2), y + h - dp(2)
        self:line(left, top, right, top, border, "k")
        self:line(left, bottom, right, bottom, border, "k")
        self:line(left, top, left, bottom, border, "k")
        self:line(right, top, right, bottom, border, "k")
    end
    local badge_h = min(dp(23), max(dp(16), h - dp(8)))
    local badge_w = min(dp(49), max(dp(31), w - dp(8)))
    local bx = x + w - badge_w - dp(4)
    local by = y + dp(4)
    if bx < x + dp(2) then bx = x + dp(2) end
    self:round(bx, by, badge_w, badge_h, dp(5), "k")
    local icon_size = min(dp(14), max(dp(10), badge_h - dp(5)))
    self:icon(bx + dp(4), by + (badge_h - icon_size) / 2, icon_size, "book", "w")
    -- Three static dots read as "opening" without an animation loop, timer,
    -- popup, progress polling, or repeated E-Ink refreshes.
    local dot_r = max(1, dp(1))
    local dot_y = by + floor(badge_h / 2)
    for i = 0, 2 do
        self:circle(bx + badge_w - dp(6) - i * dp(4), dot_y, dot_r, "w")
    end
end

function BookOpeningFeedback:onTapEmpty()
    -- Briefly absorb further touches during the two-tick handoff so a rapid
    -- second tap cannot change the selected cover or queue another open.
    return true
end

local UXTransientMessage = Canvas:extend{ modal = false, covers_fullscreen = false }

function UXTransientMessage:init()
    self.W, self.H = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = self.W, h = self.H }
    self:resetScene()
    -- Do not paint a full-screen background: this widget is a transparent
    -- overlay, so the active KOReader page or ReadQuest screen stays visible.
    local message = tostring(self.message or "")
    local w = min(self.W - dp(24), dp(460))
    local pad = dp(12)
    local text_w = w - dp(50)
    local text_h = min(dp(76), max(dp(22), Canvas.measurePara(message, 12, text_w)))
    local h = max(dp(48), text_h + dp(18))
    local x, y = floor((self.W - w) / 2), max(dp(8), self.H - h - dp(30))
    self:round(x, y, w, h, dp(10), "w")
    self:frame(x, y, w, h, dp(10), 2, "w", "k")
    self:icon(x + pad, y + (h - dp(20)) / 2, dp(20), "info")
    self:para(x + dp(38), y + dp(7), text_w, message, 12, { c = "k" })
end

local function showUXTransientMessage(message, timeout)
    local widget = UXTransientMessage:new{ message = tostring(message or "") }
    UIManager:show(widget)
    UIManager:scheduleIn(tonumber(timeout) or 4, function()
        if UIManager:isWidgetShown(widget) then UIManager:close(widget, "ui") end
    end)
    return widget
end

local UXConfirmDialog = Canvas:extend{ modal = true, covers_fullscreen = true }

function UXConfirmDialog:init()
    self.W, self.H = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = self.W, h = self.H }
    self:resetScene()
    self:fill(0, 0, self.W, self.H, "l")
    local w, pad = min(self.W - dp(28), dp(450)), dp(14)
    local text_w = w - 2 * pad
    local message = tostring(self.message or "")
    local message_h = min(dp(132), max(dp(42), Canvas.measurePara(message, 13, text_w)))
    local footer_h = self.no_label and dp(58) or dp(50)
    local h = dp(48) + message_h + footer_h
    local x, y = floor((self.W - w) / 2), floor((self.H - h) / 2)
    self:hit(0, 0, self.W, self.H, function() end)
    self:round(x, y, w, h, dp(14), "w")
    self:frame(x, y, w, h, dp(14), 2, "w", "k")
    self:hit(x, y, w, h, function() end)
    self:icon(x + pad, y + dp(10), dp(22), "info")
    self:text(x + pad + dp(30), y + dp(7), tostring(self.title or "ReadQuest"), 16,
        { bold = true, maxw = w - dp(58), boxh = dp(30) })
    self:fill(x + pad, y + dp(40), w - 2 * pad, 1, "m")
    self:para(x + pad, y + dp(49), text_w, message, 13, { c = "k" })
    local button_y = y + h - dp(45)
    local yes_label = tostring(self.yes_label or "OK")
    if self.no_label then
        local gap = dp(8)
        local bw = (w - 2 * pad - gap) / 2
        self:button(x + pad, button_y, bw, dp(34), tostring(self.no_label), function()
            self:finish(false)
        end, { size = 12, style = "outline", r = dp(8) })
        self:button(x + pad + bw + gap, button_y, bw, dp(34), yes_label, function()
            self:finish(true)
        end, { size = 12, bold = true, style = "solid", r = dp(8) })
    else
        self:button(x + pad, button_y, w - 2 * pad, dp(34), yes_label, function()
            self:finish(true)
        end, { size = 12, bold = true, style = "solid", r = dp(8) })
    end
end

function UXConfirmDialog:finish(accepted)
    local callback = accepted and self.on_yes or self.on_no
    UIManager:close(self, "ui")
    if type(callback) == "function" then
        UIManager:nextTick(function() pcall(callback) end)
    end
end

function UXConfirmDialog:onBack()
    self:finish(false)
    return true
end

local function showUXConfirm(message, on_yes, on_no, yes_label, no_label, title)
    local widget = UXConfirmDialog:new{
        message = tostring(message or ""), on_yes = on_yes, on_no = on_no,
        yes_label = yes_label or "OK", no_label = no_label,
        title = title or "ReadQuest",
    }
    UIManager:show(widget, "ui", widget.dimen)
    return widget
end

local function triggerKOReaderScreenshot(prefix, lang)
    -- Prefer the Screenshoter instance already registered on ReaderUI. It has
    -- the real reader context (document, file chooser, settings) and is the
    -- same handler KOReader uses for its built-in screenshot gesture.
    local clean_prefix = tostring(prefix or "ReadQuest"):gsub("[^%w_%-]", "_")
    local ok, result = pcall(function()
        local ReaderUI = require("apps/reader/readerui")
        local reader = ReaderUI.instance
        local helper = reader and reader.screenshot

        -- ReadQuest may also be opened without an active reader. Keep a safe
        -- fallback for that case, but still delegate capture to KOReader.
        if not helper then
            local Screenshoter = require("ui/widget/screenshoter")
            helper = Screenshoter:new{ ui = {}, prefix = clean_prefix }
        end

        local previous_prefix = helper.prefix
        helper.prefix = clean_prefix
        local call_ok, shot_result = pcall(helper.onScreenshot, helper)
        helper.prefix = previous_prefix
        if not call_ok then error(shot_result) end
        return shot_result
    end)

    if not ok then
        local error_labels = {
            vi = "Không thể chụp màn hình: ", en = "Screenshot failed: ",
            fr = "Échec de la capture d’écran : ", ja = "スクリーンショットに失敗しました：",
            zh = "截图失败：", ko = "스크린샷 실패: ",
        }
        local message = error_labels[I18N.resolveLang(lang)] or error_labels.en
        showUXTransientMessage(message .. tostring(result), 4)
        return false
    end

    -- KOReader's Screenshoter displays its own detailed error message on a
    -- normal capture failure, so do not stack a duplicate notification.
    return result == true
end

function Canvas:onTapScreen(arg, ges)
    if self._ignore_slider_tap then
        self._ignore_slider_tap = nil
        return true
    end
    if ges and ges.ges == "two_finger_tap" then
        triggerKOReaderScreenshot()
        return true
    end
    local p = ges and ges.pos
    if p and self._page_slider_rect and pointInSlider(self._page_slider_rect, p)
        and type(self.pageFromSliderX) == "function" and type(self.seekToPage) == "function" then
        self:seekToPage(self:pageFromSliderX(p.x))
        return true
    end
    if p and self:sliderInteractionAllowed("brightness")
        and pointInSlider(self._brightness_slider_rect, p) then
        self._active_light_slider = "brightness"
        self._brightness_dragging = false
        self:applyBrightnessFromX(p.x)
        self._brightness_last_applied = nil
        self._active_light_slider = nil
        return true
    elseif p and self:sliderInteractionAllowed("warmth")
        and pointInSlider(self._warmth_slider_rect, p) then
        self._active_light_slider = "warmth"
        self._warmth_dragging = false
        self:applyWarmthFromX(p.x)
        self._warmth_last_applied = nil
        self._active_light_slider = nil
        return true
    end
    if p then
        for i = #self.hits, 1, -1 do
            local h = self.hits[i]
            if p.x >= h.x and p.x < h.x + h.w and p.y >= h.y and p.y < h.y + h.h then
                self._rq_last_tap_rect = { x = h.x, y = h.y, w = h.w, h = h.h }
                local ok, err = pcall(h.fn)
                self._rq_last_tap_rect = nil
                if not ok then
                    local current_lang = self.plugin and type(self.plugin.lang) == "function"
                        and self.plugin:lang() or nil
                    local error_prefix = {
                        vi = "Lỗi: ", en = "Error: ", fr = "Erreur : ",
                        ja = "エラー：", zh = "错误：", ko = "오류: ",
                    }
                    local message = (error_prefix[I18N.resolveLang(current_lang)] or error_prefix.en)
                        .. tostring(err)
                    if type(self.bcNotify) == "function" then
                        self:bcNotify(message)
                    else
                        showUXTransientMessage(message, 4)
                    end
                end
                return true
            end
        end
    end
    return self:onTapEmpty(p)
end

function Canvas:onTapEmpty() return true end

function Canvas:onCloseWidget()
    self:freeScene()
    self.items = {}
end

-- ---------------------------------------------------------------------
-- Hub
-- ---------------------------------------------------------------------
local Hub = Canvas:extend{
    screen = "book_collection",
    page = 1,
    inv_tab = 1,
    recap_tab = 2,
    plans_tab = 1,
    modal = false,
    covers_fullscreen = false,
}

function Hub:t(key, ...)
    return self.plugin:t(key, ...)
end

function Hub:lang()
    return self.plugin:lang()
end

function Hub:syncHardwarePageKeyBindings()
    self.key_events = self.key_events or {}
    local forward, backward = hardwarePageKeyGroups()
    local enabled = forward ~= nil and backward ~= nil and hardwarePageNavigationEnabled(self.plugin)
    if enabled then
        self.key_events.ReadQuestHardwareForward = {
            { forward }, event = "ReadQuestHardwareForward",
        }
        self.key_events.ReadQuestHardwareBackward = {
            { backward }, event = "ReadQuestHardwareBackward",
        }
    else
        self.key_events.ReadQuestHardwareForward = nil
        self.key_events.ReadQuestHardwareBackward = nil
    end
    self._rq_hardware_page_keys_bound = enabled == true
    return self._rq_hardware_page_keys_bound
end

function Hub:cancelHardwarePageKeyTimer()
    if self._rq_hardware_page_key_timer then
        pcall(UIManager.unschedule, UIManager, self._rq_hardware_page_key_timer)
        self._rq_hardware_page_key_timer = nil
    end
    self._rq_hardware_page_key_last = nil
end

local function keyMatchesGroup(key, group)
    if not key or not group or type(key.match) ~= "function" then return false end
    local ok, matched = pcall(key.match, key, { group })
    return ok and not not matched
end

function Hub:onKeyRepeat(key)
    -- KOReader invokes key_events from onKeyRepeat too. Ignore auto-repeat for
    -- page buttons so a long hold remains one action and cannot look like a
    -- deliberate double press.
    if self._rq_hardware_page_keys_bound then
        local forward, backward = hardwarePageKeyGroups()
        if keyMatchesGroup(key, forward) or keyMatchesGroup(key, backward) then
            return true
        end
    end
    if InputContainer.onKeyRepeat then
        return InputContainer.onKeyRepeat(self, key)
    end
    return false
end

function Hub:onReadQuestHardwareForward()
    return self:handleHardwarePageKey("forward")
end

function Hub:onReadQuestHardwareBackward()
    return self:handleHardwarePageKey("backward")
end

function Hub:handleHardwarePageKey(direction)
    if not self._rq_hardware_page_keys_bound or not hardwarePageNavigationEnabled(self.plugin) then
        return false
    end
    local previous = self._rq_hardware_page_key_last
    local is_double = previous ~= nil and previous.direction == direction
    self:cancelHardwarePageKeyTimer()
    if not is_double then
        self._rq_hardware_page_key_last = { direction = direction }
        self._rq_hardware_page_key_timer = function()
            self._rq_hardware_page_key_timer = nil
            self._rq_hardware_page_key_last = nil
        end
        UIManager:scheduleIn(0.30, self._rq_hardware_page_key_timer)
    end
    self:applyHardwarePageNavigation(direction, is_double)
    return true
end

function Hub:hardwareSelectBook(direction, jump_to_end)
    local style = self:bcState().home_style
    -- Carousel owns a separate indexed result set. Other Home styles must use
    -- the list produced by the current Book Collection render; never reuse a
    -- stale Carousel array after switching layouts.
    local filtered = style == "carousel" and self._rq_beta_filtered
        or (style == "tree" and self._rq_tree_filtered
        or (style == "showcase" and self._rq_showcase_filtered
        or (style == "bookshelf" and self._rq_bookshelf_filtered or self._rq_home_filtered)))
    if type(filtered) ~= "table" or #filtered == 0 then return true end
    local current = nil
    if style == "carousel" then
        current = tonumber(self.bc_beta_index)
    end
    if not current then
        for i, record in ipairs(filtered) do
            if record and record.book_key == self.bc_selected then current = i; break end
        end
    end
    current = clamp(current or 1, 1, #filtered)
    local target
    if jump_to_end then
        target = direction == "forward" and #filtered or 1
    else
        target = clamp(current + (direction == "forward" and 1 or -1), 1, #filtered)
    end
    if target == current then return true end
    if style == "carousel" then
        self:bcBetaSelect(filtered, target)
    else
        local record = filtered[target]
        self.bc_selected = record and record.book_key or nil
        local per_page = max(1, tonumber(self._rq_home_per_page) or 1)
        if style == "tree" or style == "showcase" or style == "bookshelf" then
            -- Tree anchors four books, Showcase one, and Bookshelf three covers.
            -- Hardware navigation pages the remaining branch/quick shelf.
            local anchored_count = style == "showcase" and 1 or (style == "bookshelf" and 3 or 4)
            local shelf_index = target - min(anchored_count, #filtered)
            self.page = shelf_index <= 0 and 1 or max(1, math.ceil(shelf_index / per_page))
        else
            self.page = max(1, math.ceil(target / per_page))
        end
        self:refresh("ui")
    end
    return true
end

function Hub:applyHardwarePageNavigation(direction, jump_to_end)
    if self._rq_home_guide_active then
        if jump_to_end then
            local steps = self:getHomeGuideSteps()
            self._rq_home_guide_step = direction == "forward" and #steps or 1
            self:refresh("ui")
        else
            self:advanceHomeGuide(direction == "forward")
        end
        return true
    end
    -- A visible overlay owns its own controls; never change the list beneath it.
    if self.quick_controls_open or self.bc_popup or self.bc_confirm then return true end
    if self.rank_popup then
        local count = math.max(1, math.min(5, tonumber(self._rank_cover_count) or 1))
        if jump_to_end then
            self._rank_cover_offset = direction == "forward" and count or 1
        else
            local current = clamp(tonumber(self._rank_cover_offset) or 1, 1, count)
            self._rank_cover_offset = direction == "forward" and (current % count) + 1 or ((current - 2) % count) + 1
        end
        self:refresh("ui")
        return true
    end
    if self.screen == "book_collection" then
        return self:hardwareSelectBook(direction, jump_to_end)
    end
    local page_count = max(1, tonumber(self.npages) or 1)
    if page_count > 1 then
        local target = jump_to_end and (direction == "forward" and page_count or 1)
            or clamp((tonumber(self.page) or 1) + (direction == "forward" and 1 or -1), 1, page_count)
        if target ~= (tonumber(self.page) or 1) then
            self.page = target
            self:refresh("partial")
        end
        return true
    end
    -- Screens without explicit pages reuse the same horizontal navigation
    -- semantics as the existing swipe gesture implementation.
    self:onSwipeScreen(nil, { direction = direction == "forward" and "west" or "east", _rq_hardware = true })
    return true
end

function Hub:getHomeGuideSteps()
    local targets = self._rq_home_guide_targets or {}
    local home_style = self:bcState().home_style or "classic"
    local carousel = home_style == "carousel"
    local gallery = home_style == "gallery"
    local tree = home_style == "tree"
    local showcase = home_style == "showcase"
    local bookshelf = home_style == "bookshelf"
    local focus = home_style == "focus"
    local definitions = {
        { "header", "Home header", "Thanh tiêu đề", "The header keeps the ReadQuest identity, clock and date visible while you browse your library.", "Thanh trên cùng hiển thị ReadQuest, giờ và ngày trong khi bạn duyệt thư viện." },
        { "rank", "Reader level", "Cấp độ độc giả", "Tap the level badge to open Reader Passport, achievements and your reading journey.", "Chạm vào huy hiệu cấp độ để mở Hồ sơ độc giả, danh hiệu và hành trình đọc." },
        { "quick_controls", "Quick Controls", "Điều khiển nhanh", "Open quick controls for lighting, screen rotation and other device shortcuts.", "Mở Điều khiển nhanh để chỉnh đèn, xoay màn hình và các lối tắt thiết bị." },
        { "categories", "Book categories", "Danh mục sách", "Switch between All, Favorites, TBR, Read Again and Series. Each tab keeps its own book count.", "Chuyển giữa Tất cả, Yêu thích, TBR, Đọc lại và Bộ sách. Mỗi danh mục hiển thị số lượng riêng." },
        { "sidebar", "Library filters", "Bộ lọc thư viện", "Filter books by genre, author, series, reading status or your custom collections.", "Lọc sách theo thể loại, tác giả, bộ sách, trạng thái đọc hoặc bộ sưu tập tự tạo." },
        { "search", "Search books", "Tìm kiếm sách", "Search the current library view by title, author or available book metadata.", "Tìm trong thư viện hiện tại theo tên sách, tác giả hoặc thông tin sách." },
        { "layouts", "Sort and layouts", "Sắp xếp và bố cục", "Choose the sort order and switch between Grid, List, Carousel Home, Gallery Home, Tree Home, Details, Bookshelf and Focus Reading.", "Chọn thứ tự sắp xếp và chuyển giữa Lưới, Danh sách, Carousel Home, Gallery Home, Tree Home, Details, Bookshelf và Đọc siêu tập trung." },
        { "selected_book", "Selected book", "Sách đang chọn", "This panel shows the selected book and its actions: Open, Like, TBR, Edit and Hide.", "Khu vực này hiển thị thông tin sách đang chọn cùng các thao tác Mở, Thích, TBR, Sửa và Ẩn." },
        { "books", "Book display", "Khu vực sách",
            focus and "Focus Reading presents one active or selected title with a framed cover, a progress gauge and a compact reading summary. Tap the cover to continue reading; use Palette to choose another Home style or Back to return to Classic Home."
                or (bookshelf and "Bookshelf puts the three most recently read covers in the top divided cubby. The two square cubbies show the next books as decorated spines; the long lower cubby mixes covers and spines around the built-in plants. The expand icon hides the Home controls; Palette and Back remain available."
                or (showcase and "Details features one large cover for the most recently read book. A full Book Information panel fills the space beside it, with reading details, an optional summary and compact book actions. Every other book starts in the quick shelf."
                or (tree and "Tree Home shows four prominent books first, with the following books arranged on alternating branch shelves. The expand icon hides the Home controls; Palette and Back remain available. Use the bottom controls to filter and browse the shelves."
                or (gallery and "Gallery Home shows twelve covers per page in a 4-column by 3-row layout. The expand icon opens an immersive 3x3 cover-only view; Palette remains over the covers and Back returns to normal Gallery Home. Swipe or use hardware page keys to browse."
                or (carousel and "Tap a cover to select or open it. In Carousel Home, the center cover is selected and the angled covers let you browse nearby books."
                or "Tap a cover or book row to select it, then use Open to start reading."))))),
            focus and "Đọc siêu tập trung chỉ hiển thị một cuốn đang đọc hoặc đang chọn, với bìa có khung trang trí, vòng tiến độ và bảng thống kê. Chạm bìa để tiếp tục đọc; dùng Palette để chọn giao diện Home khác hoặc nhấn Back để về Classic Home."
                or (bookshelf and "Bookshelf đặt ba bìa sách vừa mở ở hộc chia ngăn phía trên. Hai hộc vuông bên dưới trưng bày các gáy sách có hoa văn; hộc dài cuối cùng kết hợp bìa và gáy sách, bố trí quanh các chậu cây có sẵn trong artwork. Nút phóng to sẽ ẩn các điều khiển Home; vẫn giữ Palette và phím Back để thoát."
                or (showcase and "Details đặt một bìa lớn cho cuốn đọc gần nhất. Bên cạnh là bảng Thông tin sách với tiến độ, ngày đọc, mô tả tóm tắt nếu có và các nút thao tác nhanh. Tất cả sách còn lại, bắt đầu từ cuốn thứ hai, nằm trong dãy bìa nhanh."
                or (tree and "Tree Home hiển thị bốn cuốn nổi bật trước; các sách tiếp theo được sắp trên những kệ cành cây xen kẽ trái/phải. Nút phóng to sẽ ẩn các điều khiển Home; vẫn giữ Palette và phím Back để thoát."
                or (gallery and "Gallery Home hiển thị 12 bìa mỗi trang theo bố cục 4 cột × 3 hàng. Icon phóng to mở chế độ toàn màn hình 3×3 chỉ có bìa sách; Palette nằm đè trên bìa và phím Back đưa về Gallery Home thường. Vuốt hoặc dùng phím cứng để chuyển trang."
                or (carousel and "Chạm vào bìa để chọn hoặc mở sách. Ở Carousel, bìa giữa là sách đang chọn và hai bìa nghiêng giúp duyệt sách lân cận."
                or "Chạm vào bìa hoặc hàng sách để chọn; dùng nút Mở để bắt đầu đọc."))))) },
        { "shelf", bookshelf and "Wall bookshelves" or (showcase and "Quick shelf" or "Thumbnail shelf"), "Dãy bìa nhanh",
            bookshelf and "The two square wall cubbies show the next books as spines. The long bottom cubby continues the same quick-shelf sequence with a mix of covers and spines arranged around the built-in plants; tap any book to open it."
                or (showcase and "The quick shelf starts with book two and continues through the rest of the filtered list. Use the bottom arrows to browse more covers; the single featured book stays in place."
                or "The selected book starts this row. Tap another cover to select it, or use the end buttons to jump to the first or last book."),
            bookshelf and "Hai hộc vuông trên tường trưng bày các sách tiếp theo bằng gáy sách. Hộc dài phía dưới tiếp tục cùng dãy sách nhanh với cả bìa và gáy sách, được bố trí quanh các chậu cây có sẵn; chạm vào bất kỳ cuốn nào để mở."
                or (showcase and "Dãy bìa nhanh bắt đầu từ cuốn thứ hai và tiếp tục với toàn bộ sách còn lại trong danh sách lọc. Dùng mũi tên bên dưới để duyệt thêm; chỉ cuốn nổi bật nhất được giữ cố định."
                or "Cuốn đang chọn nằm đầu dãy. Chạm bìa khác để chọn, hoặc dùng hai nút ở đầu/cuối để nhảy đến sách đầu tiên hay cuối cùng.") },
        { "gallery_menu", "Library controls", "Điều khiển thư viện", "Open the bottom-left control to switch book categories, filter by author, genre, status or collection, search and sort the library, or return to another Home style.", "Mở nút dưới bên trái để đổi danh mục, lọc theo tác giả, thể loại, trạng thái hoặc bộ sưu tập, tìm kiếm, sắp xếp và chuyển về kiểu Home khác." },
        { "gallery_pager", bookshelf and "Bookshelf pages" or (tree and "Tree branch shelves" or (showcase and "Quick shelf pages" or "Gallery pages")),
            bookshelf and "Phân trang kệ sách" or (tree and "Các kệ sách trên cành cây" or (showcase and "Trang dãy bìa nhanh" or "Chuyển trang Gallery")),
            bookshelf and "Use the bottom-right arrows to browse the next groups of spine books and the mixed lower shelf. The three most recently read covers in the top cubby stay fixed."
                or (tree and "Use the arrows at the bottom-right to browse the next books on the branch shelves. The four prominent covers remain the most recent books in the current filtered list."
                or (showcase and "Use the arrows at the bottom-right to browse the quick-shelf covers. The featured book stays fixed." or "Use the arrows at the bottom-right to browse twelve covers at a time.")),
            bookshelf and "Dùng mũi tên dưới bên phải để duyệt các nhóm gáy sách tiếp theo và dãy sách phối hợp ở hộc dưới. Ba bìa đọc gần nhất trong hộc trên luôn được giữ nguyên."
                or (tree and "Dùng mũi tên dưới bên phải để duyệt những cuốn tiếp theo trên các kệ cành cây. Bốn bìa lớn vẫn là những sách đầu tiên theo thứ tự hiện tại của bộ lọc."
                or (showcase and "Dùng mũi tên dưới bên phải để duyệt các bìa tiếp theo. Cuốn nổi bật nhất vẫn được giữ cố định." or "Dùng các mũi tên dưới bên phải để duyệt từng trang gồm 12 bìa sách.")) },
        { "footer", "Home navigation", "Thanh điều hướng", "Use the bottom bar to open Reader Passport, Settings and your configured plugin shortcuts.", "Dùng thanh dưới cùng để mở Hồ sơ độc giả, Cài đặt và các lối tắt plugin đã cấu hình." },
    }
    local steps = {}
    for _, def in ipairs(definitions) do
        local rect = targets[def[1]]
        if validGuideRect(rect) and (def[1] ~= "shelf" or carousel or showcase or bookshelf) then
            steps[#steps + 1] = {
                target = rect,
                title = self:bcText(def[2], def[3]),
                description = self:bcText(def[4], def[5]),
            }
        end
    end
    return steps
end

function Hub:startHomeGuide()
    if not self.plugin or type(self.plugin.isReadQuestUIEnabled) ~= "function"
        or not self.plugin:isReadQuestUIEnabled() then
        return false
    end
    self:cancelHardwarePageKeyTimer()
    local bc = self:bcState()
    self._rq_home_guide_sidebar_before = bc.sidebar_hidden
    -- Show the sidebar during the walkthrough so filter controls can be pointed out.
    bc.sidebar_hidden = false
    self.quick_controls_open = false
    self.rank_popup = nil
    self.bc_popup = nil
    self.bc_confirm = nil
    self._rq_home_guide_active = true
    self._rq_home_guide_step = 1
    self:go("book_collection", 1, true)
    return true
end

function Hub:finishHomeGuide(refresh_after)
    if not self._rq_home_guide_active and self._rq_home_guide_sidebar_before == nil then return false end
    self._rq_home_guide_active = nil
    self._rq_home_guide_step = nil
    self._rq_home_guide_targets = nil
    local bc = self:bcState()
    if self._rq_home_guide_sidebar_before ~= nil then
        bc.sidebar_hidden = self._rq_home_guide_sidebar_before
        self._rq_home_guide_sidebar_before = nil
        self.plugin.dirty = true
        self.plugin:save()
    end
    if refresh_after ~= false and self.screen == "book_collection" then
        self:refresh("ui")
    end
    return true
end

function Hub:advanceHomeGuide(forward)
    if not self._rq_home_guide_active then return false end
    local steps = self:getHomeGuideSteps()
    if #steps == 0 then return self:finishHomeGuide(true) end
    local current = clamp(tonumber(self._rq_home_guide_step) or 1, 1, #steps)
    local next_step = current + (forward and 1 or -1)
    if next_step > #steps then return self:finishHomeGuide(true) end
    if next_step < 1 then next_step = 1 end
    self._rq_home_guide_step = next_step
    self:refresh("ui")
    return true
end

function Hub:drawHomeGuideOverlay()
    local steps = self:getHomeGuideSteps()
    if #steps == 0 then
        self:finishHomeGuide(false)
        return
    end
    local index = clamp(tonumber(self._rq_home_guide_step) or 1, 1, #steps)
    self._rq_home_guide_step = index
    local step = steps[index]
    local target = step.target
    -- Swallow taps on the underlying Home; only the walkthrough buttons work.
    self:hit(0, 0, self.W, self.H, function() end)

    local pad = dp(5)
    local x1 = clamp(target.x - pad, dp(2), self.W - dp(4))
    local y1 = clamp(target.y - pad, dp(2), self.H - dp(4))
    local x2 = clamp(target.x + target.w + pad, x1 + dp(3), self.W - dp(2))
    local y2 = clamp(target.y + target.h + pad, y1 + dp(3), self.H - dp(2))
    -- Draw an open rectangular spotlight so the target remains readable on
    -- e-ink. Do not use Canvas:frame here: it paints a white face over controls.
    local edge = dp(3)
    self:line(x1, y1, x2, y1, edge, "k")
    self:line(x2, y1, x2, y2, edge, "k")
    self:line(x2, y2, x1, y2, edge, "k")
    self:line(x1, y2, x1, y1, edge, "k")
    local badge_r = dp(12)
    self:circle(x1 + badge_r, y1 + badge_r, badge_r, "k")
    self:text(x1 + dp(2), y1 + dp(1), tostring(index), 11,
        { bold = true, c = "w", align = "center", boxw = badge_r * 2 - dp(4), boxh = badge_r * 2 - dp(2) })

    local card_w = min(self.W - dp(16), dp(390))
    local card_h = dp(154)
    local card_x = floor((self.W - card_w) / 2)
    local target_center_y = target.y + target.h / 2
    local card_y
    if target_center_y > self.H * 0.52 then
        card_y = dp(62)
    else
        card_y = self.H - card_h - dp(8)
    end
    card_y = clamp(card_y, dp(4), self.H - card_h - dp(4))
    self:round(card_x, card_y, card_w, card_h, dp(10), "w")
    self:frame(card_x, card_y, card_w, card_h, dp(10), dp(2), "w", "k")
    self:text(card_x + dp(12), card_y + dp(7), self:bcText("HOME GUIDE", "HƯỚNG DẪN HOME") .. " · " .. tostring(index) .. "/" .. tostring(#steps), 10,
        { bold = true, c = "d", boxh = dp(18), maxw = card_w - dp(48) })
    self:text(card_x + dp(12), card_y + dp(27), step.title, 14,
        { bold = true, boxh = dp(22), maxw = card_w - dp(24) })
    self:para(card_x + dp(12), card_y + dp(52), card_w - dp(24), step.description, 11,
        { c = "k", align = "left" })

    local button_y = card_y + card_h - dp(38)
    local gap = dp(5)
    local button_h = dp(29)
    local button_w = (card_w - dp(24) - 2 * gap) / 3
    self:button(card_x + dp(12), button_y, button_w, button_h,
        self:bcText("Back", "Quay lại"), function() self:advanceHomeGuide(false) end,
        { size = 10, bold = true, style = index > 1 and "outline" or "disabled", r = dp(6) })
    self:button(card_x + dp(12) + button_w + gap, button_y, button_w, button_h,
        self:bcText("Skip", "Bỏ qua"), function() self:finishHomeGuide(true) end,
        { size = 10, bold = true, style = "outline", r = dp(6) })
    self:button(card_x + dp(12) + 2 * (button_w + gap), button_y, button_w, button_h,
        index >= #steps and self:bcText("Finish", "Hoàn tất") or self:bcText("Next", "Tiếp"),
        function() self:advanceHomeGuide(true) end,
        { size = 10, bold = true, style = "solid", r = dp(6) })
end

function Hub:init()
    self.W, self.H = Screen:getWidth(), Screen:getHeight()
    local mode_ok, mode = pcall(Screen.getRotationMode, Screen)
    self._rq_rotation_mode = mode_ok and mode or nil
    self.M = dp(14)
    self.dimen = Geom:new{ x = 0, y = 0, w = self.W, h = self.H }
    local full = Geom:new{ x = 0, y = 0, w = self.W, h = self.H }
    -- Do not claim the Kindle firmware's absolute top-edge strip. On some
    -- Kindle builds, a swipe beginning at y=0 is handled by the firmware and
    -- can dismiss/restart KOReader. ReadQuest uses a safe band just below it.
    local quick_edge_y = dp(20)
    local quick_edge_h = min(dp(58), floor(self.H * 0.12))
    local quick_edge = Geom:new{ x = 0, y = quick_edge_y, w = self.W, h = quick_edge_h }
    local content_swipe = Geom:new{ x = 0, y = quick_edge_y + quick_edge_h, w = self.W,
        h = max(1, self.H - quick_edge_y - quick_edge_h) }
    self.quick_edge_y = quick_edge_y
    self.quick_edge_h = quick_edge_h
    self.ges_events = {
        TapScreen = { GestureRange:new{ ges = "tap", range = full } },
        SwipeScreen = { GestureRange:new{ ges = "swipe", range = content_swipe } },
        SwipeQuickControls = { GestureRange:new{ ges = "swipe", direction = "south", range = quick_edge } },
        SwipeQuickControlsClose = { GestureRange:new{ ges = "swipe", direction = "north", range = quick_edge } },
        TouchScreen = { GestureRange:new{ ges = "touch", range = full } },
        PanScreen = { GestureRange:new{ ges = "pan", range = full } },
        PanReleaseScreen = { GestureRange:new{ ges = "pan_release", range = full } },
        HoldQuickReorder = { GestureRange:new{ ges = "hold", range = full } },
        HoldPanQuickReorder = { GestureRange:new{ ges = "hold_pan", range = full, rate = Screen.low_pan_rate and 5.0 or 30.0 } },
        HoldReleaseQuickReorder = { GestureRange:new{ ges = "hold_release", range = full } },
        TwoFingerSwipe = { GestureRange:new{ ges = "two_finger_swipe", range = full } },
        TwoFingerPan = { GestureRange:new{ ges = "two_finger_pan", range = full } },
        TwoFingerTap = { GestureRange:new{ ges = "two_finger_tap", range = full } },
        MultiSwipe = { GestureRange:new{ ges = "multiswipe", range = full } },
    }
    self.key_events = self.key_events or {}
    if Device:hasKeys() and Device.input and Device.input.group and Device.input.group.Back then
        self.key_events.Back = self.key_events.Back or { { Device.input.group.Back } }
    end
    self:syncHardwarePageKeyBindings()
    self.items, self.hits = {}, {}
    self.screen_history = self.screen_history or {}
    self.bc_scan_done = false
    self:rebuild()
end

function Hub:onTapScreen(arg, ges)
    self:cancelHardwarePageKeyTimer()
    return Canvas.onTapScreen(self, arg, ges)
end

function Hub:onGesture(gesture)
    -- Compare both geometry and the exact rotation mode. A landscape→portrait
    -- cycle can end at the original W/H while the cached scene was last built
    -- in landscape; a width/height-only test misses that transition.
    local screen_w, screen_h = Screen:getWidth(), Screen:getHeight()
    local mode_ok, mode = pcall(Screen.getRotationMode, Screen)
    if screen_w ~= self.W or screen_h ~= self.H
        or (mode_ok and mode ~= self._rq_rotation_mode) then
        self:onSetDimensions(Geom:new{ x = 0, y = 0, w = screen_w, h = screen_h })
    end
    return InputContainer.onGesture(self, gesture)
end

function Hub:onSetRotationMode(mode)
    local screen_w, screen_h = Screen:getWidth(), Screen:getHeight()
    -- Event handlers may be notified just before Screen applies the new mode.
    -- Keep the requested mode after rebuilding; the next gesture will reconcile
    -- dimensions again if the framebuffer changes a moment later.
    self:onSetDimensions(Geom:new{ x = 0, y = 0, w = screen_w, h = screen_h })
    if mode ~= nil then self._rq_rotation_mode = mode end
    return true
end

function Hub:onSetDimensions(dimen)
    -- KOReader keeps widgets alive across rotations. Refresh the cached geometry
    -- and gesture ranges or landscape taps may land on stale portrait hitboxes.
    self.W = Screen:getWidth()
    self.H = Screen:getHeight()
    if not self.W or not self.H then
        self.W = tonumber(dimen and dimen.w) or self.W
        self.H = tonumber(dimen and dimen.h) or self.H
    end
    local mode_ok, mode = pcall(Screen.getRotationMode, Screen)
    self._rq_rotation_mode = mode_ok and mode or self._rq_rotation_mode
    self.M = dp(14)
    self.dimen = dimen or Geom:new{ x = 0, y = 0, w = self.W, h = self.H }
    local full = Geom:new{ x = 0, y = 0, w = self.W, h = self.H }
    local quick_edge_y = dp(20)
    local quick_edge_h = min(dp(58), floor(self.H * 0.12))
    self.quick_edge_y = quick_edge_y
    self.quick_edge_h = quick_edge_h
    self.ges_events = {
        TapScreen = { GestureRange:new{ ges = "tap", range = full } },
        SwipeScreen = { GestureRange:new{ ges = "swipe", range = Geom:new{ x = 0, y = quick_edge_y + quick_edge_h, w = self.W, h = max(1, self.H - quick_edge_y - quick_edge_h) } } },
        SwipeQuickControls = { GestureRange:new{ ges = "swipe", direction = "south", range = Geom:new{ x = 0, y = quick_edge_y, w = self.W, h = quick_edge_h } } },
        SwipeQuickControlsClose = { GestureRange:new{ ges = "swipe", direction = "north", range = Geom:new{ x = 0, y = quick_edge_y, w = self.W, h = quick_edge_h } } },
        TouchScreen = { GestureRange:new{ ges = "touch", range = full } },
        PanScreen = { GestureRange:new{ ges = "pan", range = full } },
        PanReleaseScreen = { GestureRange:new{ ges = "pan_release", range = full } },
        HoldQuickReorder = { GestureRange:new{ ges = "hold", range = full } },
        HoldPanQuickReorder = { GestureRange:new{ ges = "hold_pan", range = full, rate = Screen.low_pan_rate and 5.0 or 30.0 } },
        HoldReleaseQuickReorder = { GestureRange:new{ ges = "hold_release", range = full } },
        TwoFingerSwipe = { GestureRange:new{ ges = "two_finger_swipe", range = full } },
        TwoFingerPan = { GestureRange:new{ ges = "two_finger_pan", range = full } },
        TwoFingerTap = { GestureRange:new{ ges = "two_finger_tap", range = full } },
        MultiSwipe = { GestureRange:new{ ges = "multiswipe", range = full } },
    }
    self:refresh("full")
    return true
end

local READER_ONLY_SCREENS = {
    home = true, book_collection = true, book_detail = true, collection_add_books = true,
    reader_passport = true, passport_progression = true,
    passport_weekly = true, passport_summary = true,
    calendar = true, sessions = true, session_detail = true, recap = true,
    plans = true, plan_add = true, tbr_detail = true, plan_detail = true,
    quick_controls_settings = true, navigation_settings = true,
    passport_source_settings = true,
    settings = true, backup = true, backup_detail = true,
}

local READER_SCREEN_REMAP = {
    progression = "passport_progression",
    weekly = "passport_weekly",
}

local function normalizeReaderScreen(screen, page)
    if not screen then return screen, page end
    if READER_SCREEN_REMAP[screen] then
        return READER_SCREEN_REMAP[screen], page or 1
    end
    if not READER_ONLY_SCREENS[screen] then
        return "reader_passport", 1
    end
    return screen, page
end

function Hub:rebuild()
    local render_started_at = os.clock()
    self.screen, self.page = normalizeReaderScreen(self.screen, self.page)
    -- Tree Home contains a detailed grayscale bitmap. Reset this hint on every
    -- rebuild so hardware dithering is requested only while that artwork is
    -- actually present; KOReader honors it through UIManager:setDirty().
    self.dithered = false
    self._rq_home_guide_targets = nil
    self._rq_home_clock_items = nil
    self._rq_home_fullscreen_status_items = nil
    self:resetScene()
    self:fill(0, 0, self.W, self.H, "w")
    local builder = self["build_" .. tostring(self.screen)] or self.build_home
    local ok, err = pcall(function()
        builder(self)
        -- Popups belong to the current screen, not to Book Collection alone.
        -- This also makes collection membership work immediately from Book Details.
        if self.bc_popup then self:bcShowPopup() end
        if self.rank_popup and (self.screen == "book_collection" or self.screen == "home") then
            self.quick_controls_open = false
            self:drawHomeRankPopup()
        end
        -- ReadQuest UX uses its own matching toast/confirmation surfaces rather
        -- than the plain default KOReader InfoMessage/ConfirmBox styling.
        if self.bc_confirm then self:drawUXConfirm() end
        if self.bc_toast and not self.bc_confirm then self:drawUXToast() end
        if self._rq_home_guide_active and self.screen == "book_collection" then
            self:drawHomeGuideOverlay()
        end
    end)
    if not ok then
        self:resetScene()
        self:fill(0, 0, self.W, self.H, "w")
        self:para(self.M, self.M, self.W - 2 * self.M,
            self:t("render_error", tostring(self.screen), tostring(err)), 16)
        self:button(self.M, self.H - self.M - dp(50), self.W - 2 * self.M, dp(50), self:t("close"),
            function() self:close() end, { style = "solid" })
    end
    -- Snapshot only the base screen before drawing optional overlays. Opening
    -- Quick Controls can now reuse this scene instead of rebuilding Book
    -- Collection (and decoding every visible cover) on an e-ink Kindle.
    self._base_items = copyArray(self.items)
    self._base_hits = copyArray(self.hits)
    if self.quick_controls_open then self:drawQuickControlsSafely() end
    local render_elapsed = os.clock() - render_started_at
    if render_elapsed >= 0.20 and logger and logger.warn then
        pcall(logger.warn, string.format("ReadQuest: slow Home render screen=%s elapsed=%.0fms items=%d",
            tostring(self.screen), render_elapsed * 1000, #(self.items or {})))
    end
end

function Hub:refresh(kind)
    self:rebuild()
    UIManager:setDirty(self, kind or "ui")
end

function Hub:go(screen, page, skip_history)
    self:cancelHardwarePageKeyTimer()
    if screen ~= "book_collection" then
        self._rq_gallery_fullscreen = nil
        self._rq_home_fullscreen_style = nil
    end
    -- A strict screen allowlist prevents old Gamer/RPG shortcuts or saved
    -- navigation entries from reopening removed pages after migration.
    screen, page = normalizeReaderScreen(screen, page)
    -- The legacy dashboard is the Home when ReadQuest UX is disabled. Older
    -- child screens may still carry a Book Collection parent in their history;
    -- normalize that target here so Back/Close never reopens the modern UI.
    if screen == "book_collection" and self.plugin
        and type(self.plugin.isReadQuestUIEnabled) == "function"
        and not self.plugin:isReadQuestUIEnabled() then
        screen, page = "home", 1
    end
    if self.screen and screen and screen ~= self.screen and not skip_history then
        self.screen_history = self.screen_history or {}
        local last = self.screen_history[#self.screen_history]
        if not last or last.screen ~= self.screen or last.page ~= (self.page or 1) then
            self.screen_history[#self.screen_history + 1] = { screen = self.screen, page = self.page or 1 }
            while #self.screen_history > 40 do table.remove(self.screen_history, 1) end
        end
    end
    if screen ~= "book_collection" and self.bc_auto_sync_timer then
        UIManager:unschedule(self.bc_auto_sync_timer)
        self.bc_auto_sync_timer = nil
    end
    self.screen = screen
    self.page = page or 1
    self.confirm_reset = false
    if screen ~= "backup_detail" then
        self.confirm_restore = false
        self.confirm_delete = false
        self.backup_detail_notice = nil
    end
    self:refresh("partial")
    -- Home means the Book Collection in ReadQuest UX, or the legacy RPG home
    -- when UX is disabled. Let a pending weekly invitation appear on either.
    if (screen == "home" or screen == "book_collection") and self.plugin
        and type(self.plugin.scheduleWeeklyPromptForHubHome) == "function" then
        self.plugin:scheduleWeeklyPromptForHubHome(0.7)
    end
end

function Hub:hasBackDestination()
    local history = self.screen_history or {}
    for i = #history, 1, -1 do
        local item = history[i]
        if type(item) == "table" and item.screen and item.screen ~= self.screen then
            return true
        end
    end
    return self.back_screen ~= nil and self.back_screen ~= self.screen
end

function Hub:goBack(fallback)
    local target, target_page
    local history = self.screen_history or {}
    while #history > 0 do
        local item = table.remove(history)
        if type(item) == "table" and item.screen and item.screen ~= self.screen then
            target, target_page = item.screen, item.page
            break
        end
    end
    -- Explicit parent destinations remain a compatibility fallback for screens
    -- opened by older callbacks that do not have a matching history entry.
    if not target and self.back_screen and self.back_screen ~= self.screen then
        target, target_page = self.back_screen, 1
    end
    self.back_screen = nil
    target = target or fallback or "book_collection"
    self:go(target, target_page or 1, true)
    return true
end

function Hub:parkForReader()
    if self._rq_parked_for_reader then return true end
    self:cancelHardwarePageKeyTimer()
    if self._rq_home_guide_active then self:finishHomeGuide(false) end
    if self.bc_auto_sync_timer then
        pcall(UIManager.unschedule, UIManager, self.bc_auto_sync_timer)
        self.bc_auto_sync_timer = nil
    end
    if self.quick_controls_poll then
        pcall(UIManager.unschedule, UIManager, self.quick_controls_poll)
        self.quick_controls_poll = nil
    end
    self.quick_controls_open = false
    self._rq_parked_for_reader = true
    self._rq_parked_screen = self.screen
    self._rq_parked_at = os.time()
    UIManager._readquest_parked_hub = self
    if self.plugin then self.plugin._rq_parked_hub = self end
    -- Keep the already-rendered Canvas and scaled cover buffers parked below
    -- ReaderUI. Do not mark the whole Home dirty here: it is already painted,
    -- and a forced full-screen refresh adds latency just before opening a book.
    return true
end

function Hub:resumeAfterReader()
    self._rq_parked_for_reader = nil
    self._rq_parked_screen = nil
    self._rq_parked_at = nil
    if self.screen == "book_collection" then
        self:bcScheduleAutoSync()
    end
    return true
end

function Hub:close()
    self:cancelHardwarePageKeyTimer()
    if self._rq_home_guide_active then self:finishHomeGuide(false) end
    local returning_to_host = self:shouldReturnToHostOnExit()
    if returning_to_host then
        -- Do not let onCloseWidget restore a shortcut-launched Hub after the
        -- user has explicitly disabled ReadQuest UX and pressed X.
        self._rq_shortcut_launch_active = nil
        self._rq_shortcut_restore_pending = nil
        self._rq_shortcut_stack_before = nil
        if self.plugin then self.plugin._rq_suppress_home_prompt_on_close = true end
    end
    if self.bc_auto_sync_timer then
        UIManager:unschedule(self.bc_auto_sync_timer)
        self.bc_auto_sync_timer = nil
    end
    if self.quick_controls_poll then
        pcall(UIManager.unschedule, UIManager, self.quick_controls_poll)
        self.quick_controls_poll = nil
    end
    self.quick_controls_open = false
    if UIManager._readquest_parked_hub == self then UIManager._readquest_parked_hub = nil end
    UIManager:close(self, "flashui")
    if self.on_close then
        local cb = self.on_close
        self.on_close = nil
        cb()
    end
end

function Hub:onCloseWidget()
    if UIManager._readquest_parked_hub == self then UIManager._readquest_parked_hub = nil end
    self:cancelHardwarePageKeyTimer()
    if self._rq_home_guide_active then self:finishHomeGuide(false) end
    if self.bc_auto_sync_timer then
        UIManager:unschedule(self.bc_auto_sync_timer)
        self.bc_auto_sync_timer = nil
    end
    if self.quick_controls_poll then
        pcall(UIManager.unschedule, UIManager, self.quick_controls_poll)
        self.quick_controls_poll = nil
    end
    Canvas.onCloseWidget(self)

    -- A few third-party plugin launchers close the current FileManager overlay
    -- before showing their own window. If that happens while launched from a
    -- ReadQuest shortcut, restore this same Hub underneath the newly opened
    -- plugin window. This keeps the return destination on ReadQuest Home.
    if self._rq_shortcut_launch_active and not self._rq_shortcut_restore_pending then
        self._rq_shortcut_restore_pending = true
        UIManager:nextTick(function()
            self._rq_shortcut_restore_pending = nil
            if not self._rq_shortcut_launch_active or UIManager:isWidgetShown(self) then return end

            local before = self._rq_shortcut_stack_before or {}
            self:rebuild()
            UIManager:show(self, "flashui")

            -- UIManager keeps a bottom-to-top window stack. Put the restored
            -- Home just below the first new window created by the plugin
            -- callback (if any), rather than on top of the plugin screen.
            local stack = UIManager._window_stack
            local home_index, plugin_index
            if type(stack) == "table" then
                for index, window in ipairs(stack) do
                    local widget = window and window.widget
                    if widget == self then
                        home_index = index
                    elseif widget and not before[widget] and not widget.toast then
                        if not plugin_index then plugin_index = index end
                    end
                end
                if home_index and plugin_index then
                    local home_window = table.remove(stack, home_index)
                    if home_index < plugin_index then plugin_index = plugin_index - 1 end
                    table.insert(stack, plugin_index, home_window)
                end
            end

            if self.plugin then
                self.plugin.hub = self
                if not self.on_close then
                    local plugin = self.plugin
                    self.on_close = function()
                        if plugin.hub == self then plugin.hub = nil end
                        plugin:save()
                        if plugin._rq_suppress_home_prompt_on_close then
                            plugin._rq_suppress_home_prompt_on_close = nil
                        elseif plugin.state and plugin.state.cfg and plugin.state.cfg.start_with_home then
                            plugin:scheduleHomePromptCheck(0.8)
                        end
                    end
                end
            end
            UIManager:setDirty(self, "flashui")
            self._rq_shortcut_launch_active = nil
            self._rq_shortcut_stack_before = nil
        end)
    end
end

function Hub:shouldReturnToHostOnExit()
    local plugin = self.plugin
    -- Disabling ReadQuest UX restores whichever KOReader host surface is
    -- underneath the overlay while Reader-only navigation is active.
    return plugin ~= nil
        and type(plugin.isReadQuestUIEnabled) == "function" and not plugin:isReadQuestUIEnabled()
end

function Hub:onBack()
    if self._rq_home_guide_active then
        self:finishHomeGuide(true)
        return true
    end
    if self.screen == "book_collection" and self:getHomeFullscreenStyle() then
        self:toggleHomeFullscreen(self:getHomeFullscreenStyle())
        return true
    end
    self:cancelHardwarePageKeyTimer()
    if self.rank_popup then
        self.rank_popup = nil
        self._rank_cover_offset = nil
        self._rank_cover_count = nil
        self._rank_cover_extraction_started = nil
        self:refresh("ui")
        return true
    end
    if self.screen == "book_collection" and self:bcState().home_style == "focus" then
        if self.bc_popup then
            self.bc_popup = nil
            self:refresh("ui")
        else
            self:bcSetHomeStyle("classic")
        end
        return true
    end
    -- Back always navigates within ReadQuest while a child screen is open,
    -- including when UX is disabled. X remains the explicit host-exit action.
    if self.screen == "book_collection" or self.screen == "home" then
        if self:hasBackDestination() then return self:goBack("home") end
        self:close()
        return true
    end
    if self.screen == "plan_add" then self.plans_tab = 2 end
    local fallback = self:shouldReturnToHostOnExit() and "home" or "book_collection"
    if self.screen == "settings" then fallback = "home"
    elseif self.screen == "passport_source_settings" then fallback = "settings"
    elseif self.screen == "book_detail" or self.screen == "collection_add_books" then fallback = "book_collection"
    elseif self.screen == "plan_detail" or self.screen == "tbr_detail" or self.screen == "plan_add" then fallback = "plans"
    elseif self.screen == "backup_detail" then fallback = "backup"
    elseif self.screen == "bestiary_detail" then fallback = "bestiary"
    elseif self.screen == "collection_detail" then fallback = "collections" end
    return self:goBack(fallback)
end

function Hub:nextPage()
    if self.npages and self.page < self.npages then
        self.page = self.page + 1
        self:refresh("partial")
    end
end

function Hub:prevPage()
    if self.page > 1 then
        self.page = self.page - 1
        self:refresh("partial")
    end
end

function Hub:onScreenshot()
    triggerKOReaderScreenshot("ReadQuest", self:lang())
    return true
end

function Hub:onTwoFingerSwipe(arg, ges)
    triggerKOReaderScreenshot("ReadQuest", self:lang())
    return true
end

function Hub:onTwoFingerPan(arg, ges)
    triggerKOReaderScreenshot("ReadQuest", self:lang())
    return true
end

function Hub:onTwoFingerTap(arg, ges)
    triggerKOReaderScreenshot("ReadQuest", self:lang())
    return true
end

function Hub:onMultiSwipe(arg, ges)
    triggerKOReaderScreenshot("ReadQuest", self:lang())
    return true
end

function Hub:onSwipeScreen(arg, ges)
    local d = ges and ges.direction
    if self._rq_home_guide_active and (d == "west" or d == "east") then
        self:advanceHomeGuide(d == "west")
        return true
    end
    if not (ges and ges._rq_hardware) then
        self:cancelHardwarePageKeyTimer()
    end
    if self.rank_popup and (d == "west" or d == "east") then
        local count = math.max(1, math.min(5, tonumber(self._rank_cover_count) or 0))
        local current = tonumber(self._rank_cover_offset) or 1
        self._rank_cover_offset = d == "west" and (current % count) + 1 or ((current - 2) % count) + 1
        self:refresh("ui")
        return true
    end
    if self.screen == "book_collection" and self:bcState().home_style == "carousel"
        and (d == "west" or d == "east") then
        local filtered = self._rq_beta_filtered or {}
        local index = tonumber(self.bc_beta_index) or 1
        local next_index = d == "west" and (index + 1) or (index - 1)
        if next_index >= 1 and next_index <= #filtered then
            self:bcBetaSelect(filtered, next_index)
        end
        return true
    end
    if d == "west" then
        self:nextPage()
    elseif d == "east" then
        if self.screen == "backup_detail" then
            self:go("backup")
        elseif self.page > 1 then
            self:prevPage()
        elseif self.screen ~= "book_collection" then
            self:go("book_collection")
        end
    end
    return true
end

function Hub:onSwipeQuickControls()
    -- Immersive Home layouts deliberately hide their header Quick Controls
    -- button, but the edge-swipe gesture remains available as the access path.
    -- Do not swallow the gesture merely because Gallery/Tree/Bookshelf is full-screen.
    self:openQuickControls()
    return true
end

function Hub:onSwipeQuickControlsClose()
    if self.quick_controls_open then self:closeQuickControls("ui") end
    return true
end

function Hub:restoreQuickControlsBaseScene()
    local first = self._quick_controls_overlay_items_start
        or ((self._base_items and #self._base_items or 0) + 1)
    -- Free only objects created for the overlay. The underlying Book Collection
    -- widgets/covers stay alive, avoiding a second expensive cover decode pass.
    for i = first, #(self.items or {}) do
        local item = self.items[i]
        if item and item.tw and item.tw.free then pcall(item.tw.free, item.tw) end
        if item and item.owned_bb and item.owned_bb.free then pcall(item.owned_bb.free, item.owned_bb) end
    end
    self.items = copyArray(self._base_items)
    self.hits = copyArray(self._base_hits)
    self._quick_controls_overlay_items_start = nil
    self._quick_controls_panel_drawn = false
    self._quick_brightness_visible = false
    self._quick_warmth_visible = false
    self._brightness_slider_rect = nil
    self._warmth_slider_rect = nil
end

function Hub:drawQuickControlsSafely()
    local ok, err = pcall(self.drawQuickControls, self)
    if not ok then
        self.quick_controls_open = false
        self:restoreQuickControlsBaseScene()
        UIManager:setDirty(self, "ui")
        self:bcNotify(self:bcText("Could not open Quick Controls: ", "Không thể mở Điều khiển nhanh: ") .. tostring(err))
        return false
    end
    return true
end

function Hub:openQuickControls()
    if self.quick_controls_open then return true end
    self.quick_controls_open = true
    if not self._base_items then
        -- Normally the scene is already built before input is accepted. Keep a
        -- guarded fallback for unusual UIManager resume/rotation paths.
        self:rebuild()
    else
        self:restoreQuickControlsBaseScene()
        self:drawQuickControlsSafely()
    end
    UIManager:setDirty(self, "ui")
    return self.quick_controls_open == true
end

function Hub:updateQuickControlsOverlay(refresh_kind)
    if not self.quick_controls_open then return false end
    if not self._base_items then
        self:refresh(refresh_kind or "ui")
        return true
    end
    self:restoreQuickControlsBaseScene()
    self:drawQuickControlsSafely()
    UIManager:setDirty(self, refresh_kind or "ui")
    return true
end

function Hub:closeQuickControls(refresh_kind)
    if not self.quick_controls_open then return false end
    self.quick_controls_open = false
    if self.quick_controls_poll then
        pcall(UIManager.unschedule, UIManager, self.quick_controls_poll)
        self.quick_controls_poll = nil
    end
    self:restoreQuickControlsBaseScene()
    UIManager:setDirty(self, refresh_kind or "ui")
    return true
end

function Hub:onHome()
    -- Kindle firmware/reader combinations may synthesize Home while processing
    -- a top-edge gesture. Never let that event daisy-chain out of ReadQuest Home.
    if self.quick_controls_open then
        self:closeQuickControls("ui")
        return true
    end
    if self.screen == "book_collection" then return true end
    return InputContainer.onHome(self)
end

function Hub:closeToHostHome()
    local plugin = self.plugin
    if plugin then
        plugin._rq_suppress_home_prompt_on_close = true
        plugin._readquest_startup_home_opened = true
        if plugin._readquest_startup_home_timer then
            pcall(UIManager.unschedule, UIManager, plugin._readquest_startup_home_timer)
            plugin._readquest_startup_home_timer = nil
        end
    end
    -- An intentional Reset must not restore a shortcut-launched ReadQuest Hub.
    self._rq_shortcut_launch_active = nil
    self._rq_shortcut_restore_pending = nil
    self._rq_shortcut_stack_before = nil
    self.quick_controls_open = false
    self:close()
    -- Return control to the active host instead of forcing KOReader FileManager.
    -- This follows KOReader's own Home-navigation pattern: send the event to the
    -- active widget stack so the installed Home/launcher handler gets first say.
    UIManager:scheduleIn(0.18, function()
        local ok = pcall(function() UIManager:sendEvent(Event:new("Home")) end)
        -- Only use the legacy broadcast as a compatibility fallback if the
        -- host event dispatcher itself is unavailable or raises an error.
        if not ok then pcall(function() UIManager:broadcastEvent(Event:new("Home")) end) end
    end)
    return true
end

function Hub:runNativeAction(action, close_first)
    local function execute()
        local ok, err = pcall(function()
            Dispatcher:execute({ [action] = true })
        end)
        if not ok then
            self:bcNotify(self:bcText("KOReader action failed: ", "Không thể chạy thao tác KOReader: ") .. tostring(err))
        end
    end
    self.quick_controls_open = false
    if close_first then
        self:close()
        UIManager:scheduleIn(0.15, execute)
    else
        execute()
        self:refresh("ui")
    end
end

local QUICK_CONTROL_ORDER = { "wifi", "rotate", "night", "frontlight", "sleep", "koreader", "home", "refresh" }
local QUICK_CONTROL_DEFAULTS = { "wifi", "rotate", "night", "frontlight", "sleep", "koreader" }

local QUICK_CONTROL_INFO = {
    wifi = {
        label_en = "Wi-Fi", label_vi = "Wi-Fi",
        sub_en = "Wireless connection", sub_vi = "Kết nối không dây",
        icon = "wifi", action = "toggle_wifi", event = "ToggleWifi", toggle = true,
    },
    rotate = {
        label_en = "Rotate", label_vi = "Xoay màn hình",
        sub_en = "Change orientation", sub_vi = "Đổi hướng hiển thị",
        icon = "rotate", action = "toggle_rotation", event = "SwapRotation", toggle = true,
    },
    night = {
        label_en = "Night mode", label_vi = "Chế độ đêm",
        sub_en = "Invert screen colors", sub_vi = "Đảo màu màn hình",
        icon = "moon", action = "night_mode", event = "ToggleNightMode", toggle = true,
    },
    frontlight = {
        label_en = "Frontlight", label_vi = "Đèn nền",
        sub_en = "Toggle frontlight", sub_vi = "Bật / tắt đèn nền",
        icon = "bulb", action = "toggle_frontlight", event = "ToggleFrontlight", toggle = true,
    },
    sleep = {
        label_en = "Sleep", label_vi = "Ngủ",
        sub_en = "Suspend device", sub_vi = "Đưa thiết bị vào chế độ ngủ",
        icon = "power", action = "suspend",
    },
    koreader = {
        label_en = "KOReader", label_vi = "Menu KOReader",
        sub_en = "Open main menu", sub_vi = "Mở menu chính",
        icon = "menu", action = "show_menu",
    },
    home = {
        label_en = "ReadQuest", label_vi = "ReadQuest",
        sub_en = "Return to dashboard", sub_vi = "Về trang chủ ReadQuest",
        icon = "home", action = "home",
    },
    refresh = {
        label_en = "Refresh", label_vi = "Làm mới",
        sub_en = "Refresh library or redraw screen", sub_vi = "Cập nhật thư viện / làm mới màn hình",
        icon = "refresh", action = "full_refresh", event = "FullRefresh",
    },
}

local function quickControlIdentity(item)
    if type(item) == "table" then
        return table.concat({ "plugin", tostring(item.plugin or ""), tostring(item.key or ""), tostring(item.path or "") }, "|")
    end
    return tostring(item or "")
end

local function copyQuickControl(item)
    if type(item) ~= "table" then return item end
    return {
        plugin = tostring(item.plugin or ""), key = tostring(item.key or ""),
        path = tostring(item.path or ""), label = tostring(item.label or item.key or "Plugin"),
        icon = Icons.has(item.icon) and item.icon or "book",
    }
end

-- Read the enabled list maintained by KOReader's PluginLoader. This covers
-- built-in and user plugins alike. We intentionally enumerate menu callbacks,
-- not Dispatcher actions: plugin menu entries may live under Tools, Search,
-- Navigation, Settings, or any other tab.
local function bcActivePlugins()
    local ok, loader = pcall(require, "pluginloader")
    if not ok or type(loader) ~= "table" then return {}, nil end

    if type(loader.genPluginManagerSubItem) == "function" and type(loader.all_plugins) ~= "table" then
        pcall(loader.genPluginManagerSubItem, loader)
    end

    local active = {}
    if type(loader.all_plugins) == "table" then
        for _, plugin in ipairs(loader.all_plugins) do
            if type(plugin) == "table" and plugin.enable == true
                and type(plugin.name) == "string" and plugin.name ~= "" then
                active[plugin.name] = plugin
            end
        end
    elseif type(loader.enabled_plugins) == "table" then
        -- Compatibility fallback for KOReader builds predating all_plugins.
        for _, plugin in ipairs(loader.enabled_plugins) do
            if type(plugin) == "table" and type(plugin.name) == "string" and plugin.name ~= "" then
                active[plugin.name] = plugin
            end
        end
    end
    return active, loader
end

local function bcLivePluginUIs(owner)
    local out, seen = {}, {}
    local function add(ui)
        if type(ui) == "table" and not seen[ui] then
            seen[ui] = true
            out[#out + 1] = ui
        end
    end
    add(owner and owner.plugin and owner.plugin.ui)
    -- ReaderUI and FileManager have separate plugin instances. Resolve against
    -- both live hosts so a shortcut can be configured from Home and used while
    -- reading (or vice versa) whenever that plugin supports both contexts.
    local ok_fm, FileManager = pcall(require, "apps/filemanager/filemanager")
    if ok_fm and type(FileManager) == "table" then add(FileManager.instance) end
    local ok_reader, ReaderUI = pcall(require, "apps/reader/readerui")
    if ok_reader and type(ReaderUI) == "table" then add(ReaderUI.instance) end
    return out
end

local function bcFindPluginInUI(ui, plugin_name, plugin_meta)
    if type(ui) ~= "table" then return nil end
    local wanted = tostring(plugin_name or ""):lower()
    local wanted_path = type(plugin_meta) == "table" and tostring(plugin_meta.path or "") or ""
    local direct = ui[plugin_name]
    if type(direct) == "table" then return direct end

    local function matches(candidate)
        if type(candidate) ~= "table" then return false end
        local name = tostring(candidate.name or ""):lower()
        if name ~= "" and name == wanted then return true end
        if wanted_path ~= "" and tostring(candidate.path or "") == wanted_path then return true end
        return false
    end

    -- KOReader stores plugin modules both in named fields and in its module
    -- array. Third-party plugins do not always use the metadata name as the
    -- field key, so inspect both representations and the registered menu list.
    for _, candidate in ipairs(ui) do
        if matches(candidate) then return candidate end
    end
    for _, candidate in pairs(ui) do
        if matches(candidate) then return candidate end
    end
    local menu = ui.menu
    for _, candidate in ipairs(menu and menu.registered_widgets or {}) do
        if matches(candidate) then return candidate end
    end
    return nil
end

local function bcResolvePluginWidget(owner, plugin_name, loader)
    plugin_name = tostring(plugin_name or "")
    if plugin_name == "" then return nil, nil end
    local active = select(1, bcActivePlugins())
    local meta = active[plugin_name]
    for _, ui in ipairs(bcLivePluginUIs(owner)) do
        local widget = bcFindPluginInUI(ui, plugin_name, meta)
        if type(widget) == "table" then return widget, ui end
    end
    loader = loader or select(2, bcActivePlugins())
    if type(loader) == "table" then
        if type(loader.loaded_plugins) == "table" and type(loader.loaded_plugins[plugin_name]) == "table" then
            return loader.loaded_plugins[plugin_name], nil
        end
        if type(loader.getPluginInstance) == "function" then
            local ok, widget = pcall(loader.getPluginInstance, loader, plugin_name)
            if ok and type(widget) == "table" then return widget, nil end
        end
    end
    return nil, nil
end

function Hub:getQuickControls()
    local settings = self.plugin and self.plugin.settings
    local stored = settings and settings:readSetting("quick_controls")
    local source = type(stored) == "table" and stored or QUICK_CONTROL_DEFAULTS
    local result, seen = {}, {}
    for _, item in ipairs(source) do
        local normalized = nil
        if type(item) == "string" and QUICK_CONTROL_INFO[item] then
            normalized = item
        elseif type(item) == "table" and type(item.plugin) == "string" and item.plugin ~= ""
            and type(item.key) == "string" and item.key ~= "" then
            normalized = copyQuickControl(item)
        end
        if normalized then
            local identity = quickControlIdentity(normalized)
            if not seen[identity] then
                result[#result + 1] = normalized
                seen[identity] = true
            end
        end
    end
    if #result == 0 then
        for _, key in ipairs(QUICK_CONTROL_DEFAULTS) do result[#result + 1] = key end
    end
    return result
end

function Hub:saveQuickControls(chosen)
    local settings = self.plugin and self.plugin.settings
    if not settings then return end
    settings:saveSetting("quick_controls", chosen)
    settings:flush()
end

local bcGetDispatcherActionDefinitions
local bcPluginHasDispatcherActions

function Hub:quickControlAvailable(key)
    if type(key) == "table" then
        if tostring(key.plugin or "") == "__koreader__" then
            local definitions = type(bcGetDispatcherActionDefinitions) == "function"
                and bcGetDispatcherActionDefinitions() or {}
            local definition = definitions[tostring(key.key or "")]
            return type(definition) == "table" and definition.category == "none"
                and type(definition.event) == "string" and definition.event ~= ""
                and definition.condition ~= false
        end
        local active = bcActivePlugins()
        -- The picker deliberately contains every enabled plugin, including
        -- reader-only and submenu-only plugins. Keep those shortcuts visible in
        -- Quick Controls as well; the launcher resolves the live context on tap.
        return active[tostring(key.plugin or "")] ~= nil
    end
    local ok, available = pcall(function()
        if key == "wifi" then return Device:hasWifiToggle() end
        if key == "frontlight" then return Device:hasFrontlight() end
        if key == "sleep" then return Device:canSuspend() end
        return true
    end)
    return ok and not not available
end

function Hub:quickControlState(key)
    if type(key) == "table" then return false, nil, true, true end
    if key == "wifi" then
        -- KOReader's Android backend maps isWifiOn to isConnected (which may
        -- also mean mobile data). It cannot expose the radio switch or SSID.
        -- Only mark Wi-Fi active there when the reported active network is Wi-Fi.
        local ok_android, is_android = pcall(Device.isAndroid, Device)
        if ok_android and is_android and type(Device.retrieveNetworkInfo) == "function" then
            local ok_info, info = pcall(Device.retrieveNetworkInfo, Device)
            local info_text = ok_info and type(info) == "string" and info:lower() or ""
            if info_text:find("wi%-fi") then
                return true, self:bcText("Connected to Wi-Fi", "Đã kết nối Wi-Fi"), true, true
            end
            return nil, self:bcText("Check Android Wi-Fi settings", "Kiểm tra trong Cài đặt Wi-Fi"), false, false
        end

        local ok_mgr, network = pcall(require, "ui/network/manager")
        if not ok_mgr or type(network) ~= "table" then return false, nil, false, false end
        local ok_on, is_on = pcall(network.isWifiOn, network)
        local active = ok_on and is_on == true
        local connected = false
        if active and type(network.isConnected) == "function" then
            local ok_connected, value = pcall(network.isConnected, network)
            connected = ok_connected and value == true
        end
        local detail
        if active and connected and type(network.getCurrentNetwork) == "function" then
            local ok_current, current = pcall(network.getCurrentNetwork, network)
            if ok_current and type(current) == "table" and type(current.ssid) == "string" then
                detail = current.ssid
            end
        end
        if active and not detail then
            if connected then
                detail = self:bcText("Connected", "Đã kết nối")
            else
                detail = self:bcText("On", "Đã bật")
            end
        end
        return active, detail, true, connected
    elseif key == "rotate" then
        local ok, mode = pcall(Screen.getRotationMode, Screen)
        local active = ok and tonumber(mode) ~= nil and (tonumber(mode) % 2 == 1)
        return active, active and self:bcText("Landscape", "Ngang") or self:bcText("Portrait", "Dọc"), true, true
    elseif key == "night" then
        local active = false
        if G_reader_settings and type(G_reader_settings.isTrue) == "function" then
            local ok, value = pcall(G_reader_settings.isTrue, G_reader_settings, "night_mode")
            active = ok and value == true
        end
        return active, active and self:bcText("On", "Đang bật") or nil, true, true
    elseif key == "frontlight" then
        local active, known = false, false
        local ok, power = pcall(Device.getPowerDevice, Device)
        if ok and power then
            if type(power.isFrontlightOn) == "function" then
                local state_ok, state = pcall(power.isFrontlightOn, power)
                if state_ok and type(state) == "boolean" then active, known = state, true end
            end
            if not known and type(power.frontlightIntensity) == "function" then
                local intensity_ok, intensity = pcall(power.frontlightIntensity, power)
                if intensity_ok and tonumber(intensity) ~= nil then
                    active, known = tonumber(intensity) > 0, true
                end
            end
        end
        return known and active or nil, active and self:bcText("On", "Đang bật") or nil, known, true
    end
    return false, nil, true, true
end

function Hub:scheduleQuickControlWifiRefresh(attempt)
    attempt = tonumber(attempt) or 1
    if self.quick_controls_poll then
        pcall(UIManager.unschedule, UIManager, self.quick_controls_poll)
        self.quick_controls_poll = nil
    end
    self.quick_controls_poll = function()
        self.quick_controls_poll = nil
        if not self.quick_controls_open then return end
        local active, detail, state_known, connected = self:quickControlState("wifi")
        local snapshot = table.concat({ tostring(active), tostring(detail), tostring(state_known), tostring(connected) }, "|")
        if snapshot ~= self.quick_controls_wifi_snapshot then
            self.quick_controls_wifi_snapshot = snapshot
            self:updateQuickControlsOverlay("partial")
        end
        if (not state_known or (active and not connected)) and attempt < 16 then
            self:scheduleQuickControlWifiRefresh(attempt + 1)
        end
    end
    UIManager:scheduleIn(attempt == 1 and 0.35 or 0.75, self.quick_controls_poll)
end

function Hub:runQuickControl(key)
    if type(key) == "table" then
        if not self:quickControlAvailable(key) then
            self:bcNotify(self:bcText("This plugin is not active in KOReader.", "Plugin này hiện chưa được bật trong KOReader."))
            return
        end
        self:closeQuickControls("ui")
        self:bcRunPluginShortcut(key)
        return
    end
    local info = QUICK_CONTROL_INFO[key]
    if not info then return end
    if key == "home" then
        self.quick_controls_open = false
        self:go("book_collection")
        return
    end
    if key == "refresh" then
        -- In the Book Collection Home, Refresh means rescan the document tree
        -- so added/removed books and their metadata are reflected immediately.
        -- While a document is open, retain KOReader's native full-screen refresh.
        if self.screen == "book_collection" then
            local P = self.plugin
            P._rq_doc_progress_cache = nil
            local ok, result = P:scanBookCollection(true)
            if ok then
                self.bc_scan_done = true
                self:bcNotify(self:bcText("Library updated: ", "Đã cập nhật thư viện: ") .. tostring(result)
                    .. self:bcText(" books", " sách"))
                self:refresh("ui")
            else
                self:bcNotify(self:bcText("Library refresh failed: ", "Không thể làm mới thư viện: ") .. tostring(result))
            end
            return
        end
    end
    if not self:quickControlAvailable(key) then return end
    if key == "sleep" then
        -- Do not close the ReadQuest Hub before suspending. Closing it exposes
        -- FileManager underneath; after wake the device therefore resumes on
        -- KOReader's folder browser instead of the active ReadQuest screen.
        -- Hide only the Quick Controls overlay, keep the Hub in UIManager's
        -- window stack, then ask KOReader's own suspend handler to sleep.
        if self.quick_controls_open then
            self:closeQuickControls("ui")
        end
        local ok, err = pcall(function()
            if type(UIManager.suspend) ~= "function" then
                error("KOReader suspend handler is unavailable")
            end
            UIManager:suspend()
        end)
        if not ok then
            self:bcNotify(self:bcText("Could not suspend the device: ", "Không thể đưa thiết bị vào chế độ ngủ: ") .. tostring(err))
        end
        return
    elseif key == "koreader" then
        -- Opening the native KOReader menu intentionally closes the Hub first.
        self:runNativeAction(info.action, true)
        return
    end
    -- Dispatcher:execute() routes through UIManager:sendEvent(). Because the
    -- ReadQuest Home canvas is the topmost window, that route can be consumed
    -- before KOReader's underlying FileManager/Reader device listeners see it.
    -- Broadcast the exact KOReader event instead so the owning listener performs
    -- the real operation (Wi-Fi, rotation, night mode, frontlight, refresh).
    local ok, err = pcall(function()
        if type(info.event) ~= "string" or info.event == "" then
            error("KOReader event is unavailable for this control")
        end
        UIManager:broadcastEvent(Event:new(info.event))
    end)
    if not ok then
        self:bcNotify(self:bcText("KOReader action failed: ", "Không thể chạy thao tác KOReader: ") .. tostring(err))
        return
    end
    self:updateQuickControlsOverlay("ui")
    if key == "wifi" then
        self.quick_controls_wifi_snapshot = nil
        self:scheduleQuickControlWifiRefresh(1)
    elseif key == "rotate" then
        -- Rotation can change the screen dimensions; rebuild against the new geometry.
        UIManager:scheduleIn(0.25, function()
            if not self.quick_controls_open then return end
            local screen_w, screen_h = Screen:getWidth(), Screen:getHeight()
            local mode_ok, mode = pcall(Screen.getRotationMode, Screen)
            if screen_w ~= self.W or screen_h ~= self.H or (mode_ok and mode ~= self._rq_rotation_mode) then
                self:onSetDimensions(Geom:new{ x = 0, y = 0, w = screen_w, h = screen_h })
            else
                self:updateQuickControlsOverlay("ui")
            end
        end)
    elseif key == "night" or key == "frontlight" then
        -- Some device backends apply these changes after the dispatcher returns.
        UIManager:scheduleIn(0.18, function()
            if self.quick_controls_open then self:updateQuickControlsOverlay("ui") end
        end)
    end
end

function Hub:drawQuickControls()
    self._quick_controls_overlay_items_start = #self.items + 1
    local W, H = self.W, self.H
    local chosen = self:getQuickControls()
    self._quick_controls_panel_drawn = true
    local show_labels = quickControlsShowLabels(self)
    -- Keep the compact controls in one horizontal row; at most eight tiles
    -- are shown here and any remaining links stay available in settings.
    local cols = max(1, min(8, #chosen))
    local cell_h = show_labels and dp(116) or dp(88)
    local header_h = dp(42)
    local footer_h = dp(42)
    local show_brightness, show_warmth = getQuickSliderVisibility(self)
    self._quick_brightness_visible = show_brightness == true
    self._quick_warmth_visible = show_warmth == true
    local brightness_h = show_brightness and dp(46) or 0
    local warmth_h = show_warmth and dp(46) or 0
    local slider_gap = (brightness_h > 0 and warmth_h > 0) and dp(3) or 0
    local slider_h = brightness_h + warmth_h + slider_gap
    local pad_x = dp(10)
    local max_panel_h = min(dp(450), floor(H * 0.76))
    -- A single horizontal row is intentional; remaining shortcuts stay in settings.
    local max_tiles = cols
    local visible = {}
    for i, key in ipairs(chosen) do
        if #visible >= max_tiles then break end
        visible[#visible + 1] = key
    end
    local rows = math.ceil(#visible / cols)
    local more_h = #chosen > #visible and dp(18) or 0
    local desired_h = header_h + rows * cell_h + more_h + slider_h + footer_h + dp(12)
    local panel_h = min(max_panel_h, desired_h)
    local panel_x = dp(5)
    local panel_w = W - dp(10)
    local circle_d = min(show_labels and dp(48) or dp(56),
        max(show_labels and dp(34) or dp(42), floor((panel_w - 2 * pad_x) / cols) - dp(12)))
    local radius = floor(circle_d / 2)
    local grid_y = header_h
    local disabled_text = self:bcText("Unavailable", "Không hỗ trợ")

    -- First register the outside-tap dismiss target; tile hits are appended later
    -- and therefore take priority during hit testing.
    self:hit(0, 0, W, H, function()
        self:closeQuickControls("ui")
    end)
    self:round(panel_x, 0, panel_w, panel_h, dp(17), "w")
    self:frame(panel_x, 0, panel_w, panel_h, dp(17), 2, "w", "k")
    -- A larger icon-led status strip sits immediately before the close control.
    local status_w = min(dp(250), floor(panel_w * 0.58))
    drawQuickStatus(self, panel_x + panel_w - dp(56), dp(7), status_w)
    self:text(panel_x + dp(15), dp(5), self:bcText("Quick controls", "Điều khiển nhanh"), 17,
        { bold = true, boxh = dp(30), maxw = max(dp(70), panel_w - status_w - dp(92)) })
    self:text(panel_x + panel_w - dp(52), dp(3), "×", 24, { align = "center", boxw = dp(34), boxh = dp(34) })
    self:hit(panel_x + panel_w - dp(48), 0, dp(43), dp(39), function()
        self:closeQuickControls("ui")
    end)

    local cell_w = (panel_w - 2 * pad_x) / cols
    for i, key in ipairs(visible) do
        local info = type(key) == "string" and QUICK_CONTROL_INFO[key] or nil
        local is_plugin = type(key) == "table"
        if info or is_plugin then
            local col, row = (i - 1) % cols, floor((i - 1) / cols)
            local cx = panel_x + pad_x + col * cell_w + cell_w / 2
            local active, detail, state_known = self:quickControlState(key)
            local available = self:quickControlAvailable(key)
            -- In icon-only mode, hide every secondary caption as well as the
            -- primary control name. Wi-Fi SSID / rotation detail text and
            -- unavailable-state hints must not remain under individual tiles,
            -- otherwise they pull those icons off the shared visual baseline.
            local has_detail = show_labels and not is_plugin and (key == "wifi" or key == "rotate")
                and detail ~= nil and tostring(detail) ~= ""
            local icon_name = info and info.icon or (Icons.has(key.icon) and key.icon or "book")
            local label = info and self:bcText(info.label_en, info.label_vi) or tostring(key.label or key.plugin or "Plugin")
            local icon_color = active and "w" or ((not available or not state_known) and "m" or nil)
            local outer = available and state_known and "k" or "m"
            local cy = grid_y + (show_labels and dp(32) or floor(cell_h / 2))
            if active and available then
                self:circle(cx, cy, radius, "k")
            else
                self:circle(cx, cy, radius, outer)
                self:circle(cx, cy, max(1, radius - dp(2)), "w")
            end
            local icon_size = min(show_labels and dp(28) or dp(36), circle_d - (show_labels and dp(14) or dp(12)))
            self:icon(cx - icon_size / 2, cy - icon_size / 2, icon_size, icon_name, icon_color)
            if show_labels then
                self:text(cx - cell_w / 2 + dp(3), cy + radius + dp(3), label, 10,
                    { bold = active, align = "center", boxw = cell_w - dp(6), boxh = dp(18), maxw = cell_w - dp(8), c = available and "k" or "m" })
            end
            if has_detail then
                local detail_y = cy + radius + (show_labels and dp(20) or dp(2))
                self:text(cx - cell_w / 2 + dp(2), detail_y, detail, 9,
                    { align = "center", boxw = cell_w - dp(4), boxh = dp(15), maxw = cell_w - dp(8), c = "d" })
            end
            if available then
                self:hit(cx - cell_w / 2, grid_y + row * cell_h, cell_w, cell_h, function()
                    self:runQuickControl(key)
                end)
            elseif show_labels then
                local disabled_y = cy + radius + dp(20)
                self:text(cx - cell_w / 2 + dp(2), disabled_y, disabled_text, 9,
                    { align = "center", boxw = cell_w - dp(4), boxh = dp(14), maxw = cell_w - dp(8), c = "m" })
            end
        end
    end
    local after_grid_y = grid_y + rows * cell_h
    if more_h > 0 then
        self:text(panel_x + dp(16), after_grid_y, string.format(
            self:bcText("%d more shortcuts · open settings", "Còn %d lối tắt · mở cài đặt"), #chosen - #visible),
            10, { c = "d", boxh = more_h })
    end
    local slider_y = after_grid_y + more_h + dp(2)
    if brightness_h > 0 then
        slider_y = slider_y + self:drawBrightnessSlider(panel_x + dp(18), slider_y, panel_w - dp(36)) + dp(2)
    else
        self._brightness_slider_rect = nil
    end
    if warmth_h > 0 then
        self:drawWarmthSlider(panel_x + dp(18), slider_y, panel_w - dp(36))
    else
        self._warmth_slider_rect = nil
    end
    local footer_y = panel_h - footer_h
    self:fill(panel_x + dp(12), footer_y, panel_w - dp(24), 1, "m")
    -- One plain-text customization row avoids duplicating the gear glyph
    -- when a user has also assigned a Settings/plugin tile with that icon.
    self:text(panel_x + dp(18), footer_y + dp(5), self:bcText("Customize controls", "Tùy chỉnh nút"), 12,
        { boxh = dp(30), maxw = panel_w - dp(150) })
    self:hit(panel_x + dp(10), footer_y, panel_w - dp(20), footer_h, function()
        self:closeQuickControls("partial")
        self:go("quick_controls_settings")
    end)
end

function Hub:header(title, with_back)
    local W, M = self.W, self.M
    local hh = dp(54)
    self.hh = hh
    local isz = dp(26)
    local x = M
    if with_back then
        self:icon(M, (hh - isz) / 2, isz, "back")
        self:hit(0, 0, dp(70), hh, function()
            -- A header Back tap is navigation, never the explicit X/close action.
            local fallback = self:shouldReturnToHostOnExit() and "home" or "book_collection"
            if self.screen == "settings" then fallback = "home" end
            if (self.screen == "home" or self.screen == "book_collection") and not self:hasBackDestination() then
                self:close()
            else
                self:goBack(fallback)
            end
        end)
        x = M + isz + dp(12)
    else
        self:icon(M, (hh - dp(30)) / 2, dp(30), "star")
        x = M + dp(30) + dp(12)
    end
    self:text(x, 0, title, 23, { bold = true, boxh = hh, maxw = W - x - M - dp(50) })
    self:icon(W - M - isz, (hh - isz) / 2, isz, "close")
    self:hit(W - dp(70), 0, dp(70), hh, function()
        if self.screen == "passport_source_settings" then
            self:go("settings")
        elseif self:shouldReturnToHostOnExit() then
            self:close()
        elseif self.screen == "reader_passport" then
            self:goBack("book_collection")
        elseif self.screen ~= "book_collection" then
            self:go("book_collection")
        else
            self:close()
        end
    end)
    self:fill(0, hh, W, 2, "k")
end

function Hub:pager()
    local W, M = self.W, self.M
    local bh = dp(46)
    local y = self.H - M - bh
    local bw = dp(116)
    local np = self.npages or 1
    self:button(M, y, bw, bh, self:t("prev"), function() self:prevPage() end,
        { style = self.page > 1 and "outline" or "disabled" })
    self:button(W - M - bw, y, bw, bh, self:t("next"), function() self:nextPage() end,
        { style = self.page < np and "outline" or "disabled" })
    self:text(M + bw, y, self:t("page_of", self.page, np), 17,
        { align = "center", boxw = W - 2 * M - 2 * bw, boxh = bh, c = "d" })
end

function Hub:listRow(y, rh, row)
    local M = self.M
    local cw = self.W - 2 * M
    self:frame(M, y, cw, rh, dp(14), row.dim and 1 or 2)
    local isz = min(dp(50), rh - dp(14))
    self:icon(M + dp(12), y + (rh - isz) / 2, isz, row.icon, row.mono)
    local tx = M + dp(12) + isz + dp(14)
    local rw = 0
    if row.right then rw = dp(78) elseif row.lock then rw = dp(40) end
    local tw = M + cw - dp(12) - rw - tx
    local ty = y + (rh - dp(46)) / 2
    self:text(tx, ty, row.title, 18, { bold = true, c = row.dim and "d" or "k", maxw = tw })
    if row.sub then self:text(tx, ty + dp(26), row.sub, 14, { c = "d", maxw = tw }) end
    if row.right then
        self:text(M + cw - dp(12) - rw, y, row.right, 14,
            { align = "right", boxw = rw, boxh = rh, c = "d" })
    end
    if row.lock then
        self:icon(M + cw - dp(12) - dp(24), y + (rh - dp(24)) / 2, dp(24), "lock", "m")
    end
end

-- --- Book Collection interface -----------------------------------------
local function bcLower(s)
    return tostring(s or ""):lower()
end

-- Fold Vietnamese accents for search matching without changing displayed metadata.
-- Both precomposed Vietnamese letters (upper/lower case) and decomposed combining
-- marks are handled so a query like "tieng viet" matches "Tiếng Việt".
local BC_SEARCH_FOLD = {
    ["à"]="a", ["á"]="a", ["ả"]="a", ["ã"]="a", ["ạ"]="a",
    ["ă"]="a", ["ằ"]="a", ["ắ"]="a", ["ẳ"]="a", ["ẵ"]="a", ["ặ"]="a",
    ["â"]="a", ["ầ"]="a", ["ấ"]="a", ["ẩ"]="a", ["ẫ"]="a", ["ậ"]="a",
    ["è"]="e", ["é"]="e", ["ẻ"]="e", ["ẽ"]="e", ["ẹ"]="e",
    ["ê"]="e", ["ề"]="e", ["ế"]="e", ["ể"]="e", ["ễ"]="e", ["ệ"]="e",
    ["ì"]="i", ["í"]="i", ["ỉ"]="i", ["ĩ"]="i", ["ị"]="i",
    ["ò"]="o", ["ó"]="o", ["ỏ"]="o", ["õ"]="o", ["ọ"]="o",
    ["ô"]="o", ["ồ"]="o", ["ố"]="o", ["ổ"]="o", ["ỗ"]="o", ["ộ"]="o",
    ["ơ"]="o", ["ờ"]="o", ["ớ"]="o", ["ở"]="o", ["ỡ"]="o", ["ợ"]="o",
    ["ù"]="u", ["ú"]="u", ["ủ"]="u", ["ũ"]="u", ["ụ"]="u",
    ["ư"]="u", ["ừ"]="u", ["ứ"]="u", ["ử"]="u", ["ữ"]="u", ["ự"]="u",
    ["ỳ"]="y", ["ý"]="y", ["ỷ"]="y", ["ỹ"]="y", ["ỵ"]="y",
    ["đ"]="d",
    ["À"]="a", ["Á"]="a", ["Ả"]="a", ["Ã"]="a", ["Ạ"]="a",
    ["Ă"]="a", ["Ằ"]="a", ["Ắ"]="a", ["Ẳ"]="a", ["Ẵ"]="a", ["Ặ"]="a",
    ["Â"]="a", ["Ầ"]="a", ["Ấ"]="a", ["Ẩ"]="a", ["Ẫ"]="a", ["Ậ"]="a",
    ["È"]="e", ["É"]="e", ["Ẻ"]="e", ["Ẽ"]="e", ["Ẹ"]="e",
    ["Ê"]="e", ["Ề"]="e", ["Ế"]="e", ["Ể"]="e", ["Ễ"]="e", ["Ệ"]="e",
    ["Ì"]="i", ["Í"]="i", ["Ỉ"]="i", ["Ĩ"]="i", ["Ị"]="i",
    ["Ò"]="o", ["Ó"]="o", ["Ỏ"]="o", ["Õ"]="o", ["Ọ"]="o",
    ["Ô"]="o", ["Ồ"]="o", ["Ố"]="o", ["Ổ"]="o", ["Ỗ"]="o", ["Ộ"]="o",
    ["Ơ"]="o", ["Ờ"]="o", ["Ớ"]="o", ["Ở"]="o", ["Ỡ"]="o", ["Ợ"]="o",
    ["Ù"]="u", ["Ú"]="u", ["Ủ"]="u", ["Ũ"]="u", ["Ụ"]="u",
    ["Ư"]="u", ["Ừ"]="u", ["Ứ"]="u", ["Ử"]="u", ["Ữ"]="u", ["Ự"]="u",
    ["Ỳ"]="y", ["Ý"]="y", ["Ỷ"]="y", ["Ỹ"]="y", ["Ỵ"]="y",
    ["Đ"]="d",
}
local function bcSearchNormalize(s)
    s = tostring(s or "")
    for accented, plain in pairs(BC_SEARCH_FOLD) do
        s = s:gsub(accented, plain)
    end
    -- UTF-8 combining marks U+0300..U+037F (e.g. decomposed e + acute).
    s = s:gsub("\204[\128-\191]", ""):gsub("\205[\128-\191]", "")
    return s:lower()
end

local function bcFormatDate(value)
    if type(value) == "number" or tonumber(value) then
        local stamp = tonumber(value)
        if stamp and stamp > 0 then
            local ok, formatted = pcall(os.date, "%Y-%m-%d", stamp)
            if ok and formatted then return formatted end
        end
    end
    local value_text = tostring(value or "")
    if value_text == "" or value_text == "0" then return "—" end
    return value_text
end

local function bcShortDate(value)
    local stamp = tonumber(value)
    if stamp and stamp > 0 then
        local ok, formatted = pcall(os.date, "%d/%m/%y", stamp)
        if ok and formatted then return formatted end
    end
    local text = tostring(value or "")
    local y, m, d = text:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)")
    if y and m and d then return d .. "/" .. m .. "/" .. y:sub(3, 4) end
    return text ~= "" and text or nil
end

local function bcFormatSize(bytes)
    bytes = tonumber(bytes) or 0
    if bytes <= 0 then return "—" end
    if bytes < 1024 * 1024 then return string.format("%.0f KB", bytes / 1024) end
    return string.format("%.1f MB", bytes / (1024 * 1024))
end

local function bcGenreIcon(tag, index)
    local value = bcLower(tag)
    if value:find("fantasy", 1, true) or value:find("giả tưởng", 1, true) or value:find("huyền ảo", 1, true) then return "flame" end
    if value:find("sci", 1, true) or value:find("science", 1, true) or value:find("viễn tưởng", 1, true) then return "planet" end
    if value:find("literature", 1, true) or value:find("văn học", 1, true) then return "feather" end
    if value:find("history", 1, true) or value:find("lịch sử", 1, true) then return "building" end
    if value:find("technology", 1, true) or value:find("công nghệ", 1, true) then return "chip" end
    if value:find("other", 1, true) or value:find("khác", 1, true) then return "dots" end
    return ({ "planet", "feather", "building", "chip", "dots", "book" })[index] or "book"
end

local BC_LOCALIZED_TEXT = {
    ["Library controls"] = { fr="Commandes de la bibliothèque", ja="ライブラリー操作", zh="书库控制", ko="서재 제어" },
    ["Tags & genres"] = { fr="Étiquettes et genres", ja="タグ・ジャンル", zh="标签与类型", ko="태그 및 장르" },
    ["Filter by series"] = { fr="Filtrer par série", ja="シリーズで絞り込む", zh="按丛书筛选", ko="시리즈별 필터" },
    ["Collections & folders"] = { fr="Collections et dossiers", ja="コレクションとフォルダー", zh="书集与文件夹", ko="컬렉션 및 폴더" },
    ["Clear filters"] = { fr="Effacer les filtres", ja="フィルターをクリア", zh="清除筛选", ko="필터 지우기" },
    ["Classic Home"] = { fr="Accueil classique", ja="クラシックホーム", zh="经典主页", ko="클래식 홈" },
    ["Carousel Home"] = { fr="Accueil carrousel", ja="カルーセルホーム", zh="轮播主页", ko="캐러셀 홈" },
    ["Gallery Home"] = { fr="Accueil Galerie", ja="ギャラリーホーム", zh="画廊主页", ko="갤러리 홈" },
    ["Tree Home"] = { fr="Accueil Arbre", ja="ツリーホーム", zh="树形主页", ko="나무 홈" },
    ["Bookshelf Home"] = { fr="Accueil Bibliothèque", ja="本棚ホーム", zh="墙面书架主页", ko="책장 홈" },
    ["Focus Reading"] = { fr="Lecture concentrée", ja="集中読書", zh="专注阅读", ko="집중 독서" },
    ["FOCUS READING"] = { fr="LECTURE CONCENTRÉE", ja="集中読書中", zh="专注阅读中", ko="집중 독서 중" },
    ["Today"] = { fr="Aujourd’hui", ja="今日", zh="今天", ko="오늘" },
    ["Remaining"] = { fr="Restant", ja="残り", zh="剩余", ko="남음" },
    ["Total"] = { fr="Total", ja="合計", zh="总计", ko="전체" },
    ["Tap the cover to continue reading"] = { fr="Touchez la couverture pour continuer", ja="表紙をタップして読書を続ける", zh="点击封面继续阅读", ko="표지를 눌러 계속 읽으세요" },
    ["No book is ready for focused reading"] = { fr="Aucun livre n’est prêt pour une lecture concentrée", ja="集中読書できる本がありません", zh="目前没有适合专注阅读的书籍", ko="집중해서 읽을 책이 없습니다" },
    ["Choose a book in another Home layout, then return to Focus Reading."] = {
        fr="Choisissez un livre dans une autre présentation, puis revenez à Lecture concentrée.",
        ja="別のホーム画面で本を選び、集中読書に戻ってください。",
        zh="请先在其他主页布局中选择一本书，再返回专注阅读。",
        ko="다른 홈 레이아웃에서 책을 선택한 다음 집중 독서로 돌아오세요.",
    },
    ["Bookshelf Library"] = { fr="Bibliothèque murale", ja="壁面本棚", zh="墙面书架", ko="벽걸이 책장" },
    ["Wall bookshelves"] = { fr="Étagères murales", ja="壁の本棚", zh="墙面书架", ko="벽걸이 책장" },
    ["Bookshelf pages"] = { fr="Pages de la bibliothèque", ja="本棚のページ", zh="书架分页", ko="책장 페이지" },
    ["Bookshelf artwork could not be loaded"] = { fr="Impossible de charger l’illustration de la bibliothèque", ja="本棚の画像を読み込めませんでした", zh="无法加载书架图像", ko="책장 이미지를 불러오지 못했습니다" },
    ["Untitled book"] = { fr="Livre sans titre", ja="無題の本", zh="无标题书籍", ko="제목 없는 책" },
    ["The two square wall cubbies show the next books as spines. The long bottom cubby continues the same quick-shelf sequence with covers and spines arranged around the built-in plants; tap any book to open it."] = {
        fr="Les deux casiers carrés présentent les livres suivants par leur tranche. Le long casier inférieur poursuit la séquence avec des couvertures et des tranches disposées autour des plantes intégrées ; touchez un livre pour l’ouvrir.",
        ja="中央の2つの四角い棚には次の本を背表紙で表示します。下の長い棚は、備え付けの植物を囲むように表紙と背表紙を混在させて続きます。本をタップすると開きます。",
        zh="中间两个方格以书脊展示后续书籍。底部长格围绕内置植物继续混合展示封面和书脊；点击任一本书即可打开。",
        ko="가운데 두 개의 정사각형 칸에는 다음 책들을 책등으로 표시합니다. 아래 긴 칸은 내장된 화분 주변에 표지와 책등을 섞어 이어집니다. 책을 누르면 열립니다.",
    },
    ["Use the bottom-right arrows to browse the next groups of spine books and the mixed lower shelf. The three most recently read covers in the top cubby stay fixed."] = {
        fr="Utilisez les flèches en bas à droite pour parcourir les groupes de tranches suivants et l’étagère inférieure mixte. Les trois couvertures les plus récentes du casier supérieur restent fixes.",
        ja="右下の矢印で次の背表紙グループと、表紙・背表紙が混在する下段を閲覧できます。上段の最近読んだ3冊は固定されます。",
        zh="使用右下角箭头浏览后续书脊组和底部混合书架。顶部格中的最近阅读三本书封面保持固定。",
        ko="오른쪽 아래 화살표로 다음 책등 그룹과 표지·책등이 섞인 아래 선반을 둘러보세요. 위쪽 칸의 최근 읽은 세 권은 고정됩니다.",
    },
    ["Tree Library"] = { fr="Bibliothèque Arbre", ja="ツリーライブラリ", zh="树形书库", ko="나무 서재" },
    ["Home appearance"] = { fr="Apparence de l’accueil", ja="ホームの外観", zh="主页外观", ko="홈 화면 스타일" },
    ["Choose Home appearance"] = { fr="Choisir l’apparence de l’accueil", ja="ホームの外観を選択", zh="选择主页外观", ko="홈 화면 스타일 선택" },
    ["Classic · Grid"] = { fr="Classique · Grille", ja="クラシック · グリッド", zh="经典 · 网格", ko="클래식 · 격자" },
    ["Classic · List"] = { fr="Classique · Liste", ja="クラシック · リスト", zh="经典 · 列表", ko="클래식 · 목록" },
    ["Quick shelf pages"] = { fr="Pages de l’étagère rapide", ja="クイック棚のページ", zh="快捷书架分页", ko="빠른 책장 페이지" },
    ["Use the arrows at the bottom-right to browse the quick-shelf covers. The featured book stays fixed."] = {
        fr="Utilisez les flèches en bas à droite pour parcourir l’étagère rapide. Le livre vedette reste fixe.",
        ja="右下の矢印でクイック棚を閲覧できます。注目の本は固定されたままです。",
        zh="使用右下角箭头浏览快捷书架。精选书籍保持固定。",
        ko="오른쪽 아래 화살표로 빠른 책장을 둘러보세요. 대표 도서는 고정됩니다.",
    },
    ["Showcase Home"] = { fr="Accueil Vitrine", ja="ショーケースホーム", zh="精选书架主页", ko="쇼케이스 홈" },
    ["Showcase Library"] = { fr="Bibliothèque Vitrine", ja="ショーケースライブラリ", zh="精选图书馆", ko="쇼케이스 서재" },
    ["Showcase books"] = { fr="Livres à la une", ja="注目の本", zh="精选图书", ko="추천 도서" },
    ["Featured book"] = { fr="LIVRE À LA UNE", ja="注目の本", zh="精选书籍", ko="추천 도서" },
    ["Reading progress"] = { fr="Progression de lecture", ja="読書の進捗", zh="阅读进度", ko="읽기 진행률" },
    ["Quick shelf"] = { fr="Étagère rapide", ja="クイック本棚", zh="快捷书架", ko="빠른 책장" },
    ["Preparing to open"] = { fr="Ouverture…", ja="開く準備中…", zh="正在打开…", ko="여는 중…" },
    ["Tree Home shows four prominent books first, with the following books arranged on alternating branch shelves. Use the bottom-left control for filters and the bottom-right arrows to browse the branch shelves."] = {
        fr="L’accueil Arbre met en avant quatre livres, puis dispose les suivants sur des rayons alternés en branches. Utilisez le bouton en bas à gauche pour filtrer et les flèches en bas à droite pour parcourir les rayons.",
        ja="ツリーホームでは最初の4冊を大きく表示し、その次の本を左右交互の枝の棚に並べます。左下のボタンで絞り込み、右下の矢印で棚を閲覧します。",
        zh="树形主页首先突出显示四本书，其后的书籍交替排列在左右树枝书架上。使用左下角按钮筛选，使用右下角箭头浏览树枝书架。",
        ko="나무 홈은 처음 네 권을 크게 표시하고 다음 책들은 좌우 가지 선반에 번갈아 배치합니다. 왼쪽 아래 버튼으로 필터링하고 오른쪽 아래 화살표로 선반을 탐색하세요.",
    },
    ["Sort and layouts"] = { fr="Tri et affichages", ja="並べ替えとレイアウト", zh="排序与布局", ko="정렬 및 보기 방식" },
    ["Choose the sort order and switch between Grid, List, Carousel Home, Gallery Home, Tree Home, Details and Bookshelf."] = {
        fr="Choisissez l’ordre de tri et passez entre Grille, Liste, Carrousel, Galerie, Arbre, Vitrine et Bibliothèque.",
        ja="並べ替え順を選び、グリッド、リスト、カルーセル、ギャラリー、ツリー、ショーケース、本棚ホームを切り替えます。",
        zh="选择排序方式，并在网格、列表、轮播、画廊、树形、精选和墙面书架主页之间切换。",
        ko="정렬 순서를 선택하고 격자, 목록, 캐러셀, 갤러리, 나무, 쇼케이스 및 책장 홈을 전환합니다.",
    },
    ["Bookshelf Home puts the three most recently read covers in the top divided cubby. The two square cubbies show the following books as decorated, varied-width spines; the long lower cubby mixes covers and spines around the built-in plants. Use the bottom controls to filter and page through the shelves."] = {
        fr="L’accueil Bibliothèque place les trois couvertures les plus récentes dans le casier supérieur divisé. Les deux casiers carrés présentent les livres suivants sous forme de tranches décorées de largeurs variées ; le long casier inférieur mélange couvertures et tranches autour des plantes intégrées. Utilisez les commandes du bas pour filtrer et parcourir les rayons.",
        ja="本棚ホームでは、最近読んだ3冊の表紙を上部の仕切り付き棚に表示します。中央の2つの四角い棚には幅や装飾の異なる背表紙を並べ、一番下の長い棚には内蔵植物の周囲に表紙と背表紙を混在させます。下部の操作で絞り込みやページ移動ができます。",
        zh="墙面书架主页在顶部隔层中展示最近阅读的三本书封面。中间两个方格以宽度和装饰各异的书脊展示后续书籍；最下方长格围绕内置植物混合展示封面和书脊。使用底部控件筛选并翻阅书架。",
        ko="책장 홈의 맨 위 구획에는 최근 읽은 세 권의 표지를 표시합니다. 가운데 두 개의 정사각형 칸에는 너비와 장식이 다양한 책등을 배치하고, 맨 아래 긴 칸에는 내장 화분 주변에 표지와 책등을 함께 배치합니다. 아래쪽 컨트롤로 필터링하고 페이지를 이동합니다.",
    },
    ["Choose the sort order and switch between Grid, List, Carousel Home, Gallery Home, Tree Home and Details."] = {
        fr="Choisissez l’ordre de tri et passez entre Grille, Liste, Carrousel, Galerie, Arbre et accueil Vitrine.",
        ja="並べ替え順を選び、グリッド、リスト、カルーセル、ギャラリー、ツリーホーム、ショーケースホームを切り替えます。",
        zh="选择排序方式，并在网格、列表、轮播、画廊、树形主页和精选主页之间切换。",
        ko="정렬 순서를 선택하고 격자, 목록, 캐러셀, 갤러리, 나무 홈 및 쇼케이스 홈을 전환합니다.",
    },
    ["Details features one large cover for the most recently read book. A full Book Information panel fills the space beside it, with reading details, an optional summary and compact book actions. Every other book starts in the quick shelf."] = {
        fr="L’accueil Vitrine présente une grande couverture pour le livre lu le plus récemment. Un panneau Informations du livre occupe l’espace à côté, avec les données de lecture, un résumé facultatif et des actions rapides. Tous les autres livres apparaissent dans l’étagère rapide.",
        ja="ショーケースホームでは、最も最近読んだ本を大きく1冊表示します。隣の「本の情報」欄には読書データ、任意のあらすじ、クイック操作を表示します。その他の本はすべてクイック棚に並びます。",
        zh="精选主页以大封面展示最近阅读的一本书。旁边的图书信息面板显示阅读数据、可选简介和快捷操作。其余所有书籍都从快捷书架开始显示。",
        ko="쇼케이스 홈은 가장 최근에 읽은 책 한 권을 큰 표지로 보여줍니다. 옆의 도서 정보 패널에는 독서 정보, 선택적 요약 및 빠른 작업이 표시됩니다. 나머지 모든 책은 빠른 책장에 표시됩니다.",
    },
    ["The quick shelf starts with book two and continues through the rest of the filtered list. Use the bottom arrows to browse more covers; the single featured book stays in place."] = {
        fr="L’étagère rapide commence au deuxième livre et contient la suite de la liste filtrée. Utilisez les flèches du bas pour parcourir les couvertures ; le livre vedette reste en place.",
        ja="クイック棚は2冊目から始まり、フィルター済みリストの残りを表示します。下部の矢印で表紙を閲覧できます。注目の本は固定されます。",
        zh="快捷书架从第二本书开始，继续显示筛选列表中的其余书籍。使用底部箭头浏览封面；精选书籍保持固定。",
        ko="빠른 책장은 두 번째 책부터 필터링된 목록의 나머지 책을 표시합니다. 아래 화살표로 표지를 둘러보세요. 대표 도서는 고정됩니다.",
    },
    ["Choose the sort order and switch between Grid, List and Carousel and cover-only Gallery Home."] = {
        fr="Choisissez l’ordre de tri et passez entre la grille, la liste, le carrousel et l’accueil Galerie sans texte.",
        ja="並べ替え順を選び、グリッド、リスト、カルーセル、表紙のみのギャラリーホームを切り替えます。",
        zh="选择排序方式，并在网格、列表、轮播和仅封面的画廊主页之间切换。",
        ko="정렬 순서를 선택하고 격자, 목록, 캐러셀 및 표지만 표시하는 갤러리 홈을 전환합니다.",
    },
    ["Gallery Home shows twelve covers per page in a 4-column by 3-row layout. The expand icon opens an immersive 3x3 cover-only view; Palette floats over the covers and Back returns to normal Gallery. Swipe or use hardware page keys to browse."] = {
        fr="L’accueil Galerie affiche douze couvertures par page sur 4 colonnes et 3 rangées. L’icône d’agrandissement ouvre une vue immersive 3×3 ; Palette flotte sur les couvertures et Retour revient à la galerie normale. Balayez l’écran ou utilisez les touches de page.",
        ja="ギャラリーホームは通常4列×3行で12冊を表示します。拡大アイコンで表紙だけの3×3全画面表示になり、Paletteは表紙の上に表示されます。戻るキーで通常表示に戻れます。スワイプまたはページキーで移動できます。",
        zh="Gallery 普通模式每页以4列×3行显示12本书。点击放大图标可进入仅显示封面的3×3沉浸模式；Palette悬浮在封面上，按返回键即可恢复普通模式。可通过滑动或硬件翻页键浏览。",
        ko="갤러리 홈은 일반 모드에서 4열×3행으로 12권을 표시합니다. 확대 아이콘을 누르면 표지만 보이는 3×3 전체 화면으로 전환되며 Palette는 표지 위에 표시됩니다. 뒤로 가기 키로 일반 모드로 돌아갈 수 있습니다. 스와이프 또는 하드웨어 페이지 키로 이동하세요.",
    },
    ["Gallery hiển thị 12 bìa mỗi trang theo bố cục 4 cột × 3 hàng. Chạm bìa để mở sách; dùng nút dưới bên trái để lọc và mũi tên dưới bên phải để chuyển trang."] = {
        fr="La galerie affiche 12 couvertures par page sur 4 colonnes et 3 rangées. Touchez une couverture pour ouvrir le livre ; utilisez le bouton en bas à gauche pour filtrer et les flèches en bas à droite pour changer de page.",
        ja="ギャラリーは4列×3行で1ページに12冊を表示します。表紙をタップして本を開き、左下のボタンで絞り込み、右下の矢印でページを切り替えます。",
        zh="画廊每页以4列×3行显示12本书。点击封面打开书籍；使用左下角按钮筛选，使用右下角箭头翻页。",
        ko="갤러리는 4열×3행으로 페이지당 12권을 표시합니다. 표지를 눌러 책을 열고 왼쪽 아래 버튼으로 필터링, 오른쪽 아래 화살표로 페이지를 이동합니다.",
    },
    ["Gallery filters"] = { fr="Filtres de la galerie", ja="ギャラリーのフィルター", zh="画廊筛选", ko="갤러리 필터" },
    ["Open the bottom-left control to switch book categories, filter by author, genre, status or collection, search and sort the library, or return to another Home style."] = {
        fr="Ouvrez le bouton en bas à gauche pour changer de catégorie, filtrer par auteur, genre, état ou collection, rechercher et trier la bibliothèque, ou revenir à un autre affichage d’accueil.",
        ja="左下のボタンからカテゴリの切り替え、著者・ジャンル・状態・コレクションによる絞り込み、検索、並べ替え、別のホーム表示への切り替えができます。",
        zh="打开左下角按钮可切换书籍分类，按作者、类型、状态或书集筛选，搜索和排序书库，或切换回其他主页样式。",
        ko="왼쪽 아래 버튼에서 도서 카테고리 전환, 작가·장르·상태·컬렉션별 필터링, 검색 및 정렬을 하거나 다른 홈 스타일로 돌아갈 수 있습니다.",
    },
    ["Gallery pages"] = { fr="Pages de la galerie", ja="ギャラリーのページ", zh="画廊翻页", ko="갤러리 페이지" },
    ["Use the arrows at the bottom-right to browse twelve covers at a time."] = {
        fr="Utilisez les flèches en bas à droite pour parcourir douze couvertures à la fois.",
        ja="右下の矢印で12冊ずつ閲覧できます。",
        zh="使用右下角箭头，每页浏览12本书。",
        ko="오른쪽 아래 화살표를 사용해 한 번에 12권씩 둘러보세요.",
    },
    ["Home folder"] = { fr="Dossier d’accueil", ja="ホームフォルダー", zh="主页文件夹", ko="홈 폴더" },
    ["Choose Home folder"] = { fr="Choisir le dossier d’accueil", ja="ホームフォルダーを選択", zh="选择主页文件夹", ko="홈 폴더 선택" },
    ["All folders"] = { fr="Tous les dossiers", ja="すべてのフォルダー", zh="所有文件夹", ko="모든 폴더" },
    ["Start guide ›"] = { fr="Démarrer le guide ›", ja="ガイドを開始 ›", zh="开始指南 ›", ko="안내 시작 ›" },
    ["HOME GUIDE"] = { fr="GUIDE DE L’ACCUEIL", ja="ホームガイド", zh="主页指南", ko="홈 안내" },
    ["Home header"] = { fr="En-tête de l’accueil", ja="ホームヘッダー", zh="主页顶部", ko="홈 머리글" },
    ["The header keeps the ReadQuest identity, clock and date visible while you browse your library."] = { fr="L’en-tête affiche l’identité ReadQuest, l’heure et la date pendant la navigation dans la bibliothèque.", ja="ライブラリを閲覧している間、ReadQuestの名前、時刻、日付を表示します。", zh="浏览书库时，顶部会显示 ReadQuest 名称、时间和日期。", ko="서재를 탐색하는 동안 ReadQuest 이름, 시각 및 날짜를 표시합니다." },
    ["Reader level"] = { fr="Niveau de lecteur", ja="読者レベル", zh="读者等级", ko="독자 레벨" },
    ["Tap the level badge to open Reader Passport, achievements and your reading journey."] = { fr="Touchez le badge de niveau pour ouvrir le passeport lecteur, les réussites et votre parcours.", ja="レベルバッジをタップすると、読者パスポート、実績、読書の歩みを開きます。", zh="点击等级徽章可打开读者护照、成就和阅读历程。", ko="레벨 배지를 누르면 독자 패스포트, 업적 및 독서 여정을 엽니다." },
    ["Quick Controls"] = { fr="Commandes rapides", ja="クイックコントロール", zh="快速控制", ko="빠른 제어" },
    ["Open quick controls for lighting, screen rotation and other device shortcuts."] = { fr="Ouvrez les commandes rapides pour l’éclairage, la rotation de l’écran et d’autres raccourcis.", ja="クイックコントロールから照明、画面回転などのショートカットを開きます。", zh="打开快速控制以调整灯光、屏幕旋转及其他设备快捷功能。", ko="빠른 제어에서 조명, 화면 회전 및 기타 기기 바로가기를 엽니다." },
    ["Book categories"] = { fr="Catégories de livres", ja="本のカテゴリ", zh="图书分类", ko="도서 카테고리" },
    ["Switch between All, Favorites, TBR, Read Again and Series. Each tab keeps its own book count."] = { fr="Passez de Tous aux Favoris, À lire, À relire et aux séries. Chaque onglet affiche son nombre de livres.", ja="すべて、お気に入り、TBR、再読、シリーズを切り替えます。各タブに冊数が表示されます。", zh="在全部、收藏、待读、重读和丛书之间切换，每个标签都会显示书籍数量。", ko="전체, 즐겨찾기, TBR, 다시 읽기 및 시리즈를 전환합니다. 각 탭에 도서 수가 표시됩니다." },
    ["Library filters"] = { fr="Filtres de bibliothèque", ja="ライブラリーフィルター", zh="书库筛选", ko="서재 필터" },
    ["Filter books by genre, author, series, reading status or your custom collections."] = { fr="Filtrez par genre, auteur, série, état de lecture ou collection personnalisée.", ja="ジャンル、著者、シリーズ、読書状態、カスタムコレクションで絞り込みます。", zh="可按类型、作者、丛书、阅读状态或自定义书单筛选。", ko="장르, 작가, 시리즈, 읽기 상태 또는 사용자 컬렉션으로 도서를 필터링합니다." },
    ["Search books"] = { fr="Rechercher des livres", ja="本を検索", zh="搜索图书", ko="도서 검색" },
    ["Search the current library view by title, author or available book metadata."] = { fr="Recherchez dans la bibliothèque affichée par titre, auteur ou métadonnées disponibles.", ja="現在のライブラリーをタイトル、著者、書籍メタデータで検索します。", zh="按书名、作者或可用书籍信息搜索当前书库。", ko="현재 서재에서 제목, 작가 또는 사용 가능한 도서 메타데이터로 검색합니다." },
    ["Sort and layouts"] = { fr="Tri et affichages", ja="並べ替えとレイアウト", zh="排序与布局", ko="정렬 및 보기 방식" },
    ["Choose the sort order and switch between Grid, List and Carousel Home."] = { fr="Choisissez l’ordre de tri et passez entre Grille, Liste et accueil Carrousel.", ja="並べ替え順を選び、グリッド、リスト、カルーセルホームを切り替えます。", zh="选择排序方式，并在网格、列表和轮播主页之间切换。", ko="정렬 순서를 선택하고 격자, 목록 및 캐러셀 홈을 전환합니다." },
    ["Selected book"] = { fr="Livre sélectionné", ja="選択中の本", zh="当前选中的书", ko="선택한 도서" },
    ["This panel shows the selected book and its actions: Open, Like, TBR, Edit and Hide."] = { fr="Ce panneau affiche le livre sélectionné et ses actions : ouvrir, aimer, À lire, modifier et masquer.", ja="選択した本と、開く、お気に入り、TBR、編集、非表示の操作を表示します。", zh="此区域显示当前书籍及打开、喜欢、待读、编辑和隐藏操作。", ko="선택한 도서와 열기, 좋아요, TBR, 편집 및 숨기기 작업을 표시합니다." },
    ["Book display"] = { fr="Affichage des livres", ja="本の表示", zh="图书展示区", ko="도서 표시" },
    ["Tap a cover to select or open it. In Carousel, the center cover is selected and the angled covers let you browse nearby books."] = { fr="Touchez une couverture pour la sélectionner ou l’ouvrir. Dans le carrousel, la couverture centrale est sélectionnée et les couvertures inclinées permettent de parcourir les livres voisins.", ja="表紙をタップして選択または開きます。カルーセルでは中央の本が選択され、左右の傾いた表紙から前後の本を閲覧できます。", zh="点击封面以选择或打开。在轮播模式中，中间封面为当前选中，两侧倾斜封面可浏览相邻书籍。", ko="표지를 눌러 선택하거나 엽니다. 캐러셀에서는 가운데 표지가 선택되며 기울어진 양쪽 표지로 주변 도서를 탐색합니다." },
    ["Thumbnail shelf"] = { fr="Rayon des couvertures", ja="サムネイル棚", zh="封面缩略栏", ko="표지 썸네일 선반" },
    ["The selected book starts this row. Tap another cover to select it, or use the end buttons to jump to the first or last book."] = { fr="Le livre sélectionné commence cette rangée. Touchez une autre couverture ou utilisez les boutons aux extrémités pour aller au premier ou au dernier livre.", ja="選択中の本がこの列の先頭です。別の表紙をタップするか、端のボタンで最初または最後の本へ移動します。", zh="当前选中的书位于此行开头。点击其他封面选择，或使用两端按钮跳到第一本或最后一本。", ko="선택한 도서가 이 행의 시작입니다. 다른 표지를 누르거나 양 끝 버튼으로 첫 번째 또는 마지막 도서로 이동하세요." },
    ["Home navigation"] = { fr="Navigation de l’accueil", ja="ホームナビゲーション", zh="主页导航", ko="홈 탐색" },
    ["Use the bottom bar to open Reader Passport, Settings and your configured plugin shortcuts."] = { fr="Utilisez la barre inférieure pour ouvrir le passeport lecteur, les réglages et les raccourcis de plugins.", ja="下部バーから読者パスポート、設定、登録したプラグインのショートカットを開きます。", zh="使用底部导航栏打开读者护照、设置和已配置的插件快捷方式。", ko="하단 표시줄에서 독자 패스포트, 설정 및 구성한 플러그인 바로가기를 엽니다." },
    ["Back"] = { fr="Retour", ja="戻る", zh="上一步", ko="뒤로" },
    ["Skip"] = { fr="Passer", ja="スキップ", zh="跳过", ko="건너뛰기" },
    ["Next"] = { fr="Suivant", ja="次へ", zh="下一步", ko="다음" },
    ["Finish"] = { fr="Terminer", ja="完了", zh="完成", ko="완료" },
    ["Navigate with hardware page keys"] = { fr="Navigation avec les touches de page", ja="ハードウェアページキーで移動", zh="使用实体翻页键导航", ko="하드웨어 페이지 키로 이동" },
    ["ReadQuest Home guide"] = { fr="Guide de l’accueil ReadQuest", ja="ReadQuestホームガイド", zh="ReadQuest主页指南", ko="ReadQuest 홈 안내" },
    ["Statistics data sources"] = { fr="Sources des statistiques", ja="統計データのソース", zh="统计数据来源", ko="통계 데이터 소스" },
    ["Choose which file types count toward Reader level, awards and reading timeline."] = {
        fr="Choisissez les formats pris en compte pour le niveau Lecteur, les récompenses et la chronologie.",
        ja="読者レベル、実績、読書タイムラインに含めるファイル形式を選択します。",
        zh="选择计入读者等级、成就和阅读时间线的文件格式。",
        ko="독자 레벨, 업적 및 독서 타임라인에 반영할 파일 형식을 선택하세요.",
    },
    ["All KOReader-supported formats"] = { fr="Tous les formats pris en charge par KOReader", ja="KOReader対応のすべての形式", zh="所有 KOReader 支持的格式", ko="KOReader가 지원하는 모든 형식" },
    ["E-books"] = { fr="Livres numériques", ja="電子書籍", zh="电子书", ko="전자책" },
    ["PDF, fixed-layout & comics"] = { fr="PDF, mise en page fixe et bandes dessinées", ja="PDF・固定レイアウト・コミック", zh="PDF、固定版式和漫画", ko="PDF, 고정 레이아웃 및 만화" },
    ["Documents & text"] = { fr="Documents et texte", ja="文書・テキスト", zh="文档和文本", ko="문서 및 텍스트" },
    ["Archives"] = { fr="Archives", ja="アーカイブ", zh="压缩档案", ko="압축 파일" },
    ["Images"] = { fr="Images", ja="画像", zh="图像", ko="이미지" },
    ["Other KOReader formats"] = { fr="Autres formats KOReader", ja="その他のKOReader形式", zh="其他 KOReader 格式", ko="기타 KOReader 형식" },
    ["All formats selected"] = { fr="Tous les formats sont sélectionnés", ja="すべての形式を選択中", zh="已选择所有格式", ko="모든 형식 선택됨" },
    ["Select at least one format."] = { fr="Sélectionnez au moins un format.", ja="少なくとも1つの形式を選択してください。", zh="请至少选择一种格式。", ko="하나 이상의 형식을 선택하세요." },
    ["Could not save formats."] = { fr="Impossible d’enregistrer les formats.", ja="形式を保存できませんでした。", zh="无法保存格式设置。", ko="형식 설정을 저장하지 못했습니다." },
    ["Statistics sources updated. Reader Passport will use the selected formats."] = {
        fr="Sources statistiques mises à jour. Le profil Lecteur utilisera les formats sélectionnés.",
        ja="統計ソースを更新しました。読者プロフィールに選択した形式が適用されます。",
        zh="统计来源已更新。读者档案将使用所选格式。",
        ko="통계 소스가 업데이트되었습니다. 독자 프로필에 선택한 형식이 적용됩니다.",
    },
    ["File format"] = { fr="Format du fichier", ja="ファイル形式", zh="文件格式", ko="파일 형식" },
    ["Due"] = { fr="Échéance", ja="期限", zh="截止日期", ko="마감일" },
    ["New books"] = { fr="Nouveaux livres", ja="新しい本", zh="新书", ko="새 책" },
    ["Mini corner notification on page turn"] = {
        fr="Mini-notification dans le coin à chaque changement de page",
        ja="ページめくり時に本の隅へミニ通知",
        zh="翻页时在书页角落显示迷你通知",
        ko="페이지를 넘길 때 책 모서리에 미니 알림",
    },
    ["Achievement and title notifications while reading"] = {
        fr="Notifications de réussites et de titres pendant la lecture",
        ja="読書中の実績・称号通知",
        zh="阅读时显示成就与称号通知",
        ko="읽는 동안 업적 및 칭호 알림",
    },
    ["Switch to carousel home"] = { fr="Passer à l’accueil carrousel", ja="カルーセルホームに切替", zh="切换到轮播主页", ko="캐러셀 홈으로 전환" },
    ["Switch to classic home"] = { fr="Revenir à l’accueil classique", ja="標準ホームに戻る", zh="返回经典主页", ko="기본 홈으로 돌아가기" },
    ["No books in this view"] = { fr="Aucun livre dans cette vue", ja="この表示に本はありません", zh="此视图中没有书籍", ko="이 보기에는 책이 없습니다" },
    ["Tap a cover to select it"] = { fr="Touchez une couverture pour la sélectionner", ja="表紙をタップして選択", zh="点击封面以选择", ko="표지를 눌러 선택하세요" },
    ["Reading achievements"] = { fr="Réussites de lecture", ja="読書の実績", zh="阅读成就", ko="독서 성과" },
    ["Achievements"] = { fr="Réussites", ja="実績", zh="成就", ko="성과" },
    ["Overview"] = { fr="Vue d’ensemble", ja="概要", zh="总览", ko="개요" },
    ["Timeline"] = { fr="Chronologie", ja="タイムライン", zh="时间线", ko="타임라인" },
    ["READING MILESTONES"] = { fr="ÉTAPES DE LECTURE", ja="読書の節目", zh="阅读里程碑", ko="독서 이정표" },
    ["COMPLETED BOOKS WITH A RECORDED DATE"] = { fr="LIVRES TERMINÉS AVEC DATE ENREGISTRÉE", ja="完了日が記録された読了本", zh="有完成日期记录的书籍", ko="완료 날짜가 기록된 책" },
    ["READING HIGHLIGHTS"] = { fr="FAITS MARQUANTS DE LECTURE", ja="読書ハイライト", zh="阅读亮点", ko="독서 하이라이트" },
    ["Your reading journey"] = { fr="Votre parcours de lecture", ja="あなたの読書の歩み", zh="你的阅读历程", ko="나의 독서 여정" },
    ["Pages tracked"] = { fr="Pages suivies", ja="記録したページ", zh="已记录页数", ko="기록된 페이지" },
    ["Authors"] = { fr="Auteurs", ja="著者", zh="作者", ko="작가" },
    ["Books completed this year"] = { fr="Livres terminés cette année", ja="今年読了した本", zh="今年读完的书", ko="올해 완독한 책" },
    ["Best reading streak"] = { fr="Meilleure série de lecture", ja="最長読書連続日数", zh="最长连续阅读天数", ko="최장 연속 독서일" },
    ["longest reading streak"] = { fr="plus longue série de lecture", ja="最長の連続読書記録", zh="最长连续阅读记录", ko="최장 연속 독서 기록" },
    ["pages"] = { fr="pages", ja="ページ", zh="页", ko="페이지" },
    ["Your reading level"] = { fr="Votre rang de lecteur", ja="あなたの読書ランク", zh="你的阅读等级", ko="독서 등급" },
    ["Starting rank"] = { fr="Rang de départ", ja="スタートランク", zh="起始等级", ko="시작 등급" },
    ["Next milestone: "] = { fr="Prochaine étape : ", ja="次の目標：", zh="下一个里程碑：", ko="다음 목표: " },
    ["PAGE MILESTONES"] = { fr="JALONS DE PAGES", ja="ページの目標", zh="阅读页数里程碑", ko="페이지 이정표" },
    ["Today's reading goal"] = { fr="Objectif de lecture du jour", ja="今日の読書目標", zh="今日阅读目标", ko="오늘의 독서 목표" },
    ["Reading calendar"] = { fr="Calendrier de lecture", ja="読書カレンダー", zh="阅读日历", ko="독서 달력" },
    ["Reading plan"] = { fr="Plan de lecture", ja="読書プラン", zh="阅读计划", ko="독서 계획" },
    ["Reading summary"] = { fr="Bilan de lecture", ja="読書の概要", zh="阅读总结", ko="독서 요약" },
    -- Short verb labels fit the small action chip on narrow book covers.
    ["OPEN"] = { fr="OUVRIR", ja="開く", zh="打开", ko="열기" },
    ["Reading time window: no data"] = { fr="Plage horaire : aucune donnée", ja="読書時間帯：データなし", zh="阅读时段：暂无数据", ko="독서 시간대: 데이터 없음" },
    ["Not enough trend data"] = { fr="Tendance : données insuffisantes", ja="傾向：データ不足", zh="趋势：数据不足", ko="추세: 데이터 부족" },
    ["Weekly reading goal"] = { fr="Objectif de lecture hebdomadaire", ja="週間読書目標", zh="每周阅读目标", ko="주간 독서 목표" },
    ["PAGES THIS WEEK"] = { fr="PAGES CETTE SEMAINE", ja="今週のページ数", zh="本周阅读页数", ko="이번 주 페이지" },
    ["Reading days"] = { fr="Jours de lecture", ja="読書した日数", zh="阅读天数", ko="독서한 날" },
    ["Time recorded"] = { fr="Temps enregistré", ja="記録した時間", zh="已记录时长", ko="기록된 시간" },
    ["BOOKS COMPLETED IN THIS PERIOD"] = { fr="LIVRES TERMINÉS PENDANT CETTE PÉRIODE", ja="この期間に読了した本", zh="此期间完成的书籍", ko="이 기간에 완독한 책" },
    ["No completed books have a recorded date in this period."] = { fr="Aucun livre terminé avec une date enregistrée pour cette période.", ja="この期間に完了日が記録された本はありません。", zh="此时间段没有记录完成日期的书籍。", ko="이 기간에 완료 날짜가 기록된 책이 없습니다." },
    ["No reliable completion dates are available yet."] = { fr="Aucune date d’achèvement fiable n’est encore disponible.", ja="信頼できる完了日の記録はまだありません。", zh="目前还没有可靠的完成日期。", ko="아직 신뢰할 수 있는 완료 날짜가 없습니다." },
    ["No daily record yet"] = { fr="Aucun relevé quotidien", ja="日別記録はまだありません", zh="暂无每日记录", ko="일일 기록이 아직 없습니다" },
    ["Tracked reading time: "] = { fr="Temps de lecture suivi : ", ja="記録された読書時間：", zh="已记录阅读时间：", ko="기록된 독서 시간: " },
    ["Longest book: "] = { fr="Livre le plus long : ", ja="最長の本：", zh="最长的书：", ko="가장 긴 책: " },
    ["Most-read author: "] = { fr="Auteur le plus lu : ", ja="最も読んだ著者：", zh="阅读最多的作者：", ko="가장 많이 읽은 작가: " },
    ["Top subject / tag: "] = { fr="Sujet / étiquette principal : ", ja="最多の主題・タグ：", zh="最常阅读的主题 / 标签：", ko="가장 많이 읽은 주제 / 태그: " },
    ["Based on saved ReadQuest / KOReader data"] = { fr="D’après les données ReadQuest / KOReader enregistrées", ja="保存済みのReadQuest / KOReaderデータに基づく", zh="依据已保存的 ReadQuest / KOReader 数据", ko="저장된 ReadQuest / KOReader 데이터를 기준으로 함" },
    ["Source: "] = { fr="Source : ", ja="ソース：", zh="来源：", ko="출처: " },
    ["Imported "] = { fr="Importé ", ja="インポート済み ", zh="已导入 ", ko="가져옴 " },
    ["Sync KOReader history"] = { fr="Synchroniser l’historique KOReader", ja="KOReaderの履歴を同期", zh="同步 KOReader 阅读历史", ko="KOReader 기록 동기화" },
    ["Share achievement card"] = { fr="Partager la carte de réussite", ja="実績カードを共有", zh="分享成就卡片", ko="성과 카드 공유" },
    ["Export achievement card"] = { fr="Exporter la carte de réussite", ja="実績カードを書き出す", zh="导出成就卡片", ko="성과 카드 내보내기" },
    ["Achievements & timeline"] = { fr="Réussites et chronologie", ja="実績とタイムライン", zh="成就与时间线", ko="성과 및 타임라인" },
    ["Milestone path"] = { fr="Parcours des jalons", ja="マイルストーン", zh="里程碑路线", ko="이정표 경로" },
    ["New reader"] = { fr="Nouveau lecteur", ja="読書ビギナー", zh="新读者", ko="새 독자" },
    ["Page opener"] = { fr="Ouvreur de pages", ja="ページを開く人", zh="翻开第一页的人", ko="첫 페이지를 여는 독자" },
    ["Apprentice reader"] = { fr="Lecteur apprenti", ja="読書見習い", zh="阅读学徒", ko="독서 수습생" },
    ["Book companion"] = { fr="Compagnon des livres", ja="本の友", zh="书籍伙伴", ko="책의 동반자" },
    ["Steadfast reader"] = { fr="Lecteur assidu", ja="こつこつ読む読者", zh="坚持阅读者", ko="꾸준한 독자" },
    ["Well-read mind"] = { fr="Esprit cultivé", ja="博識な読者", zh="博学读者", ko="박식한 독자" },
    ["Knowledge explorer"] = { fr="Explorateur du savoir", ja="知識の探究者", zh="知识探索者", ko="지식 탐험가" },
    ["Scholar"] = { fr="Érudit", ja="学者", zh="学者", ko="학자" },
    ["Distinguished scholar"] = { fr="Érudit distingué", ja="優れた学者", zh="杰出学者", ko="저명한 학자" },
    ["Master bibliophile"] = { fr="Maître bibliophile", ja="本を愛する達人", zh="藏书大家", ko="책 애호가의 대가" },
    ["Literary ambassador"] = { fr="Ambassadeur littéraire", ja="文学の大使", zh="文学使者", ko="문학 대사" },
    ["Honored librarian"] = { fr="Bibliothécaire honoré", ja="名誉司書", zh="荣誉馆员", ko="명예 사서" },
    ["Keeper of knowledge"] = { fr="Gardien du savoir", ja="知識の守り手", zh="知识守护者", ko="지식의 수호자" },
    ["Literary sage"] = { fr="Sage des lettres", ja="文学の賢人", zh="文学智者", ko="문학 현자" },
    ["Legendary reader"] = { fr="Lecteur légendaire", ja="伝説の読者", zh="传奇读者", ko="전설적인 독자" },
    ["Grand archivist"] = { fr="Grand archiviste", ja="大アーキビスト", zh="首席档案学者", ko="대기록관" },
    ["Reader"] = { fr="Lecteur", ja="読者", zh="读者", ko="독자" },
    ["Advanced"] = { fr="Avancé", ja="詳細設定", zh="高级", ko="고급" },
    ["Experience style"] = { fr="Mode d’expérience", ja="体験モード", zh="体验模式", ko="경험 모드" },
    ["Gamer"] = { fr="Joueur", ja="ゲーマー", zh="游戏玩家", ko="게이머" },
    ["Gamer keeps RPG features; Reader focuses on reading records. Switching never deletes game data."] = { fr="Le mode Joueur conserve les fonctions RPG ; le mode Lecteur privilégie le suivi de lecture. Le changement ne supprime aucune donnée de jeu.", ja="ゲーマーモードではRPG機能を維持し、読者モードでは読書記録に集中します。切り替えてもゲームデータは削除されません。", zh="游戏玩家模式保留 RPG 功能；读者模式专注阅读记录。切换模式不会删除游戏数据。", ko="게이머 모드는 RPG 기능을 유지하고 독자 모드는 독서 기록에 집중합니다. 전환해도 게임 데이터는 삭제되지 않습니다." },
    ["ReadQuest UX"] = { fr="Interface ReadQuest", ja="ReadQuest画面", zh="ReadQuest 界面", ko="ReadQuest 인터페이스" },
    ["Hide book titles and authors"] = { fr="Masquer les titres et auteurs", ja="書名と著者名を隠す", zh="隐藏书名和作者", ko="책 제목과 작가 숨기기" },
    ["Quick controls"] = { fr="Commandes rapides", ja="クイック操作", zh="快捷控制", ko="빠른 제어" },
    ["Show quick control labels"] = { fr="Afficher les libellés des commandes rapides", ja="クイック操作の名前を表示", zh="显示快捷控制名称", ko="빠른 제어 이름 표시" },
    ["Turn off to show larger icons only."] = { fr="Désactivez pour afficher uniquement de grandes icônes.", ja="オフにすると大きなアイコンのみ表示します。", zh="关闭后仅显示更大的图标。", ko="끄면 더 큰 아이콘만 표시합니다." },
    ["Home & Navigation"] = { fr="Accueil et navigation", ja="ホームとナビゲーション", zh="主页与导航", ko="홈 및 탐색" },
    ["Show navigation labels"] = { fr="Afficher les libellés de navigation", ja="ナビゲーション名を表示", zh="显示导航名称", ko="탐색 레이블 표시" },
    ["Turn off to use larger icons only."] = { fr="Désactivez pour n’utiliser que de grandes icônes.", ja="オフにすると大きなアイコンのみ表示します。", zh="关闭后仅显示更大的图标。", ko="끄면 더 큰 아이콘만 표시합니다." },
    ["Notification display duration"] = { fr="Durée d’affichage des notifications", ja="通知の表示時間", zh="通知显示时长", ko="알림 표시 시간" },
    ["Minimum time per page"] = { fr="Durée minimale par page", ja="ページごとの最短表示時間", zh="每页最短停留时间", ko="페이지당 최소 시간" },
    ["Daily reading goal"] = { fr="Objectif de lecture quotidien", ja="毎日の読書目標", zh="每日阅读目标", ko="일일 독서 목표" },
    ["End-of-session summary"] = { fr="Résumé de fin de session", ja="読書セッションのまとめ", zh="阅读会话结束摘要", ko="세션 종료 요약" },
    ["Notify when turning a page"] = { fr="Notification à chaque changement de page", ja="ページめくり時に通知", zh="翻页时通知", ko="페이지 넘길 때 알림" },
    ["Show reading progress on status bar"] = { fr="Afficher le rang de lecture dans la barre d’état", ja="ステータスバーに読書ランクを表示", zh="在状态栏显示阅读等级", ko="상태 표시줄에 독서 등급 표시" },
    ["Reader milestone path"] = { fr="Parcours des jalons du lecteur", ja="読者のマイルストーン", zh="读者里程碑路线", ko="독자 이정표 경로" },
    ["Configure ›"] = { fr="Configurer ›", ja="設定 ›", zh="配置 ›", ko="설정 ›" },
    ["Books completed"] = { fr="Livres terminés", ja="読了した本", zh="已读完的书", ko="완독한 책" },
    ["Pages read"] = { fr="Pages lues", ja="読んだページ", zh="已读页数", ko="읽은 페이지" },
    ["Weeks"] = { fr="Semaines", ja="週", zh="周", ko="주" },
    ["Month"] = { fr="Mois", ja="月", zh="月", ko="월" },
    ["Week"] = { fr="Semaine", ja="週", zh="周", ko="주" },
    ["Year"] = { fr="Année", ja="年", zh="年", ko="년" },
    ["Close"] = { fr="Fermer", ja="閉じる", zh="关闭", ko="닫기" },
    ["Prev"] = { fr="Précédent", ja="前へ", zh="上一页", ko="이전" },
    ["Next"] = { fr="Suivant", ja="次へ", zh="下一页", ko="다음" },
    ["READER PROFILE"] = { fr="PROFIL DE LECTEUR", ja="読者プロフィール", zh="读者档案", ko="독자 프로필" },
    ["GAMER PROFILE"] = { fr="PROFIL DE JOUEUR", ja="ゲーマープロフィール", zh="玩家档案", ko="게이머 프로필" },
    ["MY TOP 5 READ BOOKS"] = { fr="MES 5 LIVRES LES PLUS LUS", ja="よく読んだ本 TOP 5", zh="阅读最多的 5 本书", ko="가장 많이 읽은 책 TOP 5" },
    ["QUICK STATS"] = { fr="STATISTIQUES RAPIDES", ja="クイック統計", zh="快速统计", ko="빠른 통계" },
    ["READING ENTHUSIASM"] = { fr="ENVIE DE LIRE", ja="読書意欲", zh="阅读热情", ko="독서 열정" },
    ["LAST 30 DAYS"] = { fr="30 DERNIERS JOURS", ja="過去30日間", zh="最近30天", ko="최근 30일" },
    ["Low motivation"] = { fr="Peu d’envie", ja="低調", zh="兴趣低落", ko="의욕 저하" },
    ["Passionate"] = { fr="Passionné", ja="夢中", zh="热爱阅读", ko="독서에 몰입" },
    ["CLOSE"] = { fr="FERMER", ja="閉じる", zh="关闭", ko="닫기" },
    ["Levels passed"] = { fr="Niveaux franchis", ja="到達したランク", zh="已通过等级", ko="통과한 등급" },
    ["Reading hours"] = { fr="Heures de lecture", ja="読書時間", zh="阅读小时数", ko="독서 시간" },
    ["Achievements earned"] = { fr="Succès obtenus", ja="獲得した実績", zh="已获得成就", ko="획득한 성과" },
    ["Most-read author"] = { fr="Auteur le plus lu", ja="最も読んだ著者", zh="阅读最多的作者", ko="가장 많이 읽은 작가" },
    ["Not available"] = { fr="Indisponible", ja="データなし", zh="暂无数据", ko="사용할 수 없음" },
    ["Total EXP"] = { fr="EXP totale", ja="合計EXP", zh="总经验值", ko="총 경험치" },
    ["Bosses defeated"] = { fr="Boss vaincus", ja="倒したボス", zh="击败的首领", ko="처치한 보스" },
    ["Items"] = { fr="Objets", ja="アイテム", zh="物品", ko="아이템" },
    ["Reading time"] = { fr="Temps de lecture", ja="読書時間", zh="阅读时长", ko="독서 시간" },
    ["Books"] = { fr="Livres", ja="本", zh="书籍", ko="도서" },
    ["Pages"] = { fr="Pages", ja="ページ", zh="页数", ko="페이지" },
    ["Reading streak"] = { fr="Série de lecture", ja="連続読書", zh="连续阅读", ko="연속 독서" },
    ["Subjects / tags"] = { fr="Sujets / étiquettes", ja="主題・タグ", zh="主题 / 标签", ko="주제 / 태그" },
    ["Active days"] = { fr="Jours actifs", ja="活動日数", zh="活跃天数", ko="활동 일수" },
    ["Long book"] = { fr="Livre volumineux", ja="長編読書", zh="长篇阅读", ko="장편 도서" },
    ["Best reading day"] = { fr="Meilleure journée de lecture", ja="最高の読書日", zh="最佳阅读日", ko="최고의 독서일" },
    ["Books this year"] = { fr="Livres cette année", ja="今年読んだ本", zh="今年阅读的书", ko="올해 읽은 책" },
    ["Rank"] = { fr="Rang", ja="ランク", zh="等级", ko="등급" },
    ["books"] = { fr="livres", ja="冊", zh="本", ko="권" },
    ["books completed"] = { fr="livres terminés", ja="読了した本", zh="已读完的书", ko="완독한 책" },
    ["books for the next milestone"] = { fr="livres pour le prochain palier", ja="次の目標までの本", zh="达到下个里程碑还需的书", ko="다음 이정표까지 필요한 책" },
    ["pages tracked"] = { fr="pages suivies", ja="記録したページ", zh="已记录页数", ko="기록된 페이지" },
    ["Pages recorded"] = { fr="Pages enregistrées", ja="記録したページ", zh="已记录页数", ko="기록된 페이지" },
    ["books completed this year"] = { fr="livres terminés cette année", ja="今年読了した本", zh="今年读完的书", ko="올해 완독한 책" },
    ["pages in one day"] = { fr="pages en une journée", ja="1日の読書ページ数", zh="单日阅读页数", ko="하루 동안 읽은 페이지" },
    ["days"] = { fr="jours", ja="日", zh="天", ko="일" },
    ["No featured book data yet"] = { fr="Aucun livre mis en avant pour le moment", ja="注目の本はまだありません", zh="暂无精选书籍数据", ko="아직 추천 도서 데이터가 없습니다" },
    ["Reader mode keeps recording pages and reading history. Close ReadQuest with X to return to KOReader."] = { fr="Le mode Lecteur continue d’enregistrer les pages et l’historique. Appuyez sur X pour revenir à KOReader.", ja="読者モードではページ数と読書履歴を記録します。XでReadQuestを閉じ、KOReaderに戻ります。", zh="读者模式仍会记录页数和阅读历史。按 X 关闭 ReadQuest 并返回 KOReader。", ko="독자 모드는 페이지와 독서 기록을 계속 저장합니다. X를 눌러 ReadQuest를 닫고 KOReader로 돌아가세요." },
    ["Turn off for SimpleUI / ZenOS; Reader mode keeps recording pages and reading history. Close ReadQuest with X to return to KOReader."] = { fr="Désactivez pour utiliser SimpleUI / ZenOS ; le mode Lecteur continue d’enregistrer la lecture. Appuyez sur X pour revenir à KOReader.", ja="SimpleUI / ZenOSを使う場合はオフにします。読者モードの記録は継続します。XでKOReaderに戻ります。", zh="使用 SimpleUI / ZenOS 时请关闭；读者模式仍会记录阅读。按 X 返回 KOReader。", ko="SimpleUI / ZenOS 사용 시 끄세요. 독자 모드의 기록은 계속됩니다. X를 눌러 KOReader로 돌아가세요." },
    ["Turn off for SimpleUI / ZenOS; reading EXP, tracking and reminders remain active. Close ReadQuest with X to return to KOReader."] = { fr="Désactivez pour utiliser SimpleUI / ZenOS ; le suivi et les rappels restent actifs. Appuyez sur X pour revenir à KOReader.", ja="SimpleUI / ZenOSを使う場合はオフにします。EXP、記録、通知は継続します。XでKOReaderに戻ります。", zh="使用 SimpleUI / ZenOS 时请关闭；经验值、追踪和提醒仍会运行。按 X 返回 KOReader。", ko="SimpleUI / ZenOS 사용 시 끄세요. 경험치, 기록, 알림은 계속됩니다. X를 눌러 KOReader로 돌아가세요." },
    ["Show your Reader rank in the status bar; EXP is not used in this mode."] = { fr="Afficher votre rang de lecteur dans la barre d’état ; ce mode n’utilise pas l’EXP.", ja="ステータスバーに読者ランクを表示します。このモードではEXPを使用しません。", zh="在状态栏显示读者等级；此模式不使用经验值。", ko="상태 표시줄에 독자 등급을 표시합니다. 이 모드에서는 경험치를 사용하지 않습니다." },
    ["Show a one-page reading notification after each page turn; no RPG rewards are given."] = { fr="Afficher une notification d’une page après chaque changement de page, sans récompense RPG.", ja="ページをめくるたびに1ページ記録の通知を表示します。RPG報酬はありません。", zh="每次翻页后显示已记录一页的通知；不会发放 RPG 奖励。", ko="페이지를 넘길 때마다 1페이지 기록 알림을 표시합니다. RPG 보상은 없습니다." },
    ["Show pages and time recorded when a reading session ends."] = { fr="Afficher les pages et le temps enregistrés à la fin d’une session.", ja="読書セッション終了時に記録したページ数と時間を表示します。", zh="阅读会话结束时显示已记录的页数和时长。", ko="독서 세션이 끝나면 기록된 페이지와 시간을 표시합니다." },
    ["Show larger covers in the Book Collection grid"] = { fr="Afficher de plus grandes couvertures dans la bibliothèque", ja="本棚の一覧で表紙を大きく表示", zh="在书库网格中显示更大的封面", ko="책 컬렉션 격자에서 표지를 더 크게 표시" },
    ["Choose and arrange buttons in the reader panel"] = { fr="Choisir et organiser les boutons du panneau de lecture", ja="読書パネルのボタンを選択・配置", zh="选择并排列阅读面板中的按钮", ko="읽기 패널의 버튼 선택 및 정렬" },
    ["Startup dashboard and plugin shortcuts"] = { fr="Tableau de bord au démarrage et raccourcis des extensions", ja="起動時のホーム画面とプラグインショートカット", zh="启动主页和插件快捷方式", ko="시작 대시보드 및 플러그인 바로가기" },
    ["How long the page-recorded message stays visible."] = { fr="Durée d’affichage du message de page enregistrée.", ja="ページ記録メッセージの表示時間。", zh="页面记录提示的显示时长。", ko="페이지 기록 메시지가 표시되는 시간입니다." },
    ["A page must stay open this long before its turn is recorded."] = { fr="Une page doit rester ouverte pendant cette durée pour être comptabilisée.", ja="ページめくりを記録するには、この時間以上ページを開いておく必要があります。", zh="页面至少保持打开这么久才会记录翻页。", ko="페이지 넘김으로 기록되려면 이 시간 이상 페이지를 열어 두어야 합니다." },
    ["Set the number of pages you would like to read each day."] = { fr="Définir le nombre de pages à lire chaque jour.", ja="1日に読みたいページ数を設定します。", zh="设置每天希望阅读的页数。", ko="매일 읽을 페이지 수를 설정합니다." },
    ["◎ SHARE READER PROFILE"] = { fr="◎ PARTAGER LE PROFIL", ja="◎ プロフィールを共有", zh="◎ 分享读者档案", ko="◎ 독자 프로필 공유" },
    ["Reader profile refreshed. Reading history and KOReader data were preserved."] = { fr="Profil lecteur actualisé. L’historique et les données KOReader ont été conservés.", ja="読者プロフィールを更新しました。読書履歴とKOReaderデータは保持されています。", zh="读者档案已刷新。阅读历史和 KOReader 数据均已保留。", ko="독자 프로필을 새로 고쳤습니다. 독서 기록과 KOReader 데이터는 유지되었습니다." },
    ["maximum"] = { fr="maximum", ja="上限", zh="最高", ko="최대" },
    ["The highest reading milestone in this path"] = { fr="Le plus haut palier de ce parcours de lecture", ja="この読書コースの最上位マイルストーン", zh="已达到此阅读路线的最高里程碑", ko="이 독서 경로의 최고 이정표에 도달했습니다" },
    ["Author details are not available yet"] = { fr="Les informations sur les auteurs ne sont pas encore disponibles", ja="著者情報はまだありません", zh="暂时没有作者信息", ko="작가 정보가 아직 없습니다" },
    ["Book length data is not available yet"] = { fr="Les données de longueur des livres ne sont pas encore disponibles", ja="本のページ数データはまだありません", zh="暂时没有书籍页数数据", ko="책 분량 데이터가 아직 없습니다" },
    ["No subject tags recorded yet"] = { fr="Aucun sujet n’a encore été enregistré", ja="主題タグはまだ記録されていません", zh="尚未记录主题标签", ko="주제 태그가 아직 기록되지 않았습니다" },
    ["Collection"] = { fr="Collection", ja="Collection", zh="书库", ko="컬렉션" },
    ["Favorites"] = { fr="Favoris", ja="お気に入り", zh="收藏", ko="즐겨찾기" },
    ["Read Again"] = { fr="À relire", ja="再読", zh="重读", ko="다시 읽기" },
    ["Series"] = { fr="Séries", ja="シリーズ", zh="丛书", ko="시리즈" },
    ["All"] = { fr="Tout", ja="すべて", zh="全部", ko="전체" },
    ["Like"] = { fr="Aimer", ja="いいね", zh="喜欢", ko="좋아요" },
    ["Again"] = { fr="À nouveau", ja="もう一度", zh="再次", ko="다시" },
    ["All Books"] = { fr="Tous les livres", ja="すべての本", zh="所有书籍", ko="모든 책" },
    ["More tags"] = { fr="Autres étiquettes", ja="その他のタグ", zh="更多标签", ko="태그 더 보기" },
    ["Reading Status"] = { fr="État de lecture", ja="読書状況", zh="阅读状态", ko="읽기 상태" },
    ["KOReader reading status"] = { fr="Statut de lecture KOReader", ja="KOReaderの読書状態", zh="KOReader 阅读状态", ko="KOReader 읽기 상태" },
    ["On hold"] = { fr="En pause", ja="一時停止", zh="暂时搁置", ko="일시 중지" },
    ["Nothing to reset for this book."] = { fr="Aucune donnée à réinitialiser pour ce livre.", ja="この本にはリセットするデータがありません。", zh="这本书没有可重置的数据。", ko="이 책에는 초기화할 데이터가 없습니다." },
    ["My Collections"] = { fr="Mes collections", ja="マイコレクション", zh="我的书集", ko="내 컬렉션" },
    ["Search books..."] = { fr="Rechercher des livres…", ja="本を検索…", zh="搜索书籍…", ko="책 검색…" },
    ["Unknown author"] = { fr="Auteur inconnu", ja="著者不明", zh="未知作者", ko="작가 미상" },
    ["tags"] = { fr="étiquettes", ja="タグ", zh="标签", ko="태그" },
    ["Library scan warning: "] = { fr="Avertissement d’analyse de la bibliothèque : ", ja="ライブラリースキャン警告：", zh="书库扫描警告：", ko="서재 검색 경고: " },
    ["Indexed "] = { fr="Indexés : ", ja="登録済み：", zh="已索引：", ko="색인 완료: " },
    ["Quest"] = { fr="Quête", ja="クエスト", zh="任务", ko="퀘스트" },
    ["Settings"] = { fr="Paramètres", ja="設定", zh="设置", ko="설정" },
    ["More"] = { fr="Plus", ja="その他", zh="更多", ko="더 보기" },
    ["Could not find the KOReader home folder for export."] = { fr="Impossible de trouver le dossier d’accueil KOReader pour l’exportation.", ja="エクスポート先のKOReaderホームフォルダーが見つかりません。", zh="找不到 KOReader 主目录，无法导出。", ko="내보낼 KOReader 홈 폴더를 찾을 수 없습니다." },
    ["Filesystem support is unavailable."] = { fr="La prise en charge du système de fichiers est indisponible.", ja="ファイルシステム機能を利用できません。", zh="文件系统功能不可用。", ko="파일 시스템 기능을 사용할 수 없습니다." },
    ["Could not create the export folder: "] = { fr="Impossible de créer le dossier d’exportation : ", ja="エクスポートフォルダーを作成できません：", zh="无法创建导出文件夹：", ko="내보내기 폴더를 만들 수 없습니다: " },
    ["Too many exports with the same timestamp."] = { fr="Trop d’exports portent le même horodatage.", ja="同じタイムスタンプのエクスポートが多すぎます。", zh="相同时间戳的导出文件过多。", ko="동일한 타임스탬프의 내보내기 파일이 너무 많습니다." },
    ["KOReader could not render the share card."] = { fr="KOReader n’a pas pu générer la carte de partage.", ja="KOReaderで共有カードを生成できませんでした。", zh="KOReader 无法生成分享卡片。", ko="KOReader에서 공유 카드를 렌더링하지 못했습니다." },
    ["Could not save the PNG: "] = { fr="Impossible d’enregistrer le PNG : ", ja="PNGを保存できません：", zh="无法保存 PNG：", ko="PNG를 저장할 수 없습니다: " },
    ["achievements earned"] = { fr="réussites obtenues", ja="獲得した実績", zh="已获得成就", ko="획득한 업적" },
    [" book records and "] = { fr=" fiches de livres et ", ja=" 冊の記録と", zh=" 条书籍记录和", ko="권의 책 기록과 " },
    [" reading days from KOReader."] = { fr=" jours de lecture depuis KOReader.", ja=" 日分の読書記録をKOReaderから読み込みました。", zh=" 个阅读日记录，来源为 KOReader。", ko="일의 독서 기록을 KOReader에서 가져왔습니다." },
    ["KOReader Statistics history is unavailable; current library records are still used."] = { fr="L’historique Statistics de KOReader est indisponible ; les données actuelles de la bibliothèque sont conservées.", ja="KOReader Statisticsの履歴は利用できません。現在のライブラリー記録を引き続き使用します。", zh="KOReader Statistics 历史不可用；仍将使用当前书库记录。", ko="KOReader Statistics 기록을 사용할 수 없어 현재 서재 기록을 계속 사용합니다." },
    ["KOReader Statistics not found; library sidecar data is still used."] = { fr="Statistics de KOReader introuvable ; les données annexes de la bibliothèque restent utilisées.", ja="KOReader Statisticsが見つかりません。ライブラリーのサイドカーデータを引き続き使用します。", zh="未找到 KOReader Statistics；仍使用书库附属数据。", ko="KOReader Statistics를 찾을 수 없어 서재 보조 데이터를 계속 사용합니다." },
    ["Book Details"] = { fr="Détails du livre", ja="本の詳細", zh="书籍详情", ko="책 상세 정보" },
    ["Book is not available in the collection."] = { fr="Ce livre n’est pas disponible dans la collection.", ja="この本はコレクションにありません。", zh="书库中没有这本书。", ko="컬렉션에서 이 책을 찾을 수 없습니다." },
    ["Cover not indexed"] = { fr="Couverture non indexée", ja="表紙未登録", zh="封面尚未索引", ko="표지 색인이 없습니다" },
    ["Open / Resume"] = { fr="Ouvrir / Reprendre", ja="開く／続きを読む", zh="打开 / 继续阅读", ko="열기 / 이어 읽기" },
    ["Reading information"] = { fr="Informations de lecture", ja="読書情報", zh="阅读信息", ko="읽기 정보" },
    ["read"] = { fr="lu", ja="読了", zh="已读", ko="읽음" },
    ["Started"] = { fr="Commencé", ja="開始日", zh="开始日期", ko="시작일" },
    ["Finished"] = { fr="Terminé", ja="完了", zh="已完成", ko="완료" },
    ["Last read"] = { fr="Dernière lecture", ja="最終読書日", zh="上次阅读", ko="마지막으로 읽음" },
    ["File size"] = { fr="Taille du fichier", ja="ファイルサイズ", zh="文件大小", ko="파일 크기" },
    ["Description"] = { fr="Description", ja="説明", zh="简介", ko="설명" },
    ["Book information"] = { fr="Informations du livre", ja="本の情報", zh="图书信息", ko="도서 정보" },
    ["Pause"] = { fr="Pause", ja="一時停止", zh="暂停", ko="일시 정지" },
    ["Reset"] = { fr="Réinitialiser", ja="リセット", zh="重置", ko="초기화" },
    ["Delete"] = { fr="Supprimer", ja="削除", zh="删除", ko="삭제" },
    ["Tags"] = { fr="Étiquettes", ja="タグ", zh="标签", ko="태그" },
    ["Remove TBR"] = { fr="Retirer de la liste à lire", ja="読書予定から削除", zh="从待读列表移除", ko="읽을 책 목록에서 제거" },
    ["Read again"] = { fr="Relire", ja="再読する", zh="再次阅读", ko="다시 읽기" },
    ["Collections"] = { fr="Collections", ja="コレクション", zh="收藏集", ko="컬렉션" },
    ["Show"] = { fr="Afficher", ja="表示", zh="显示", ko="표시" },
    ["Hide"] = { fr="Masquer", ja="非表示", zh="隐藏", ko="숨기기" },
    ["Delete file"] = { fr="Supprimer le fichier", ja="ファイルを削除", zh="删除文件", ko="파일 삭제" },
    ["Delete this book file from the device? This cannot be undone."] = { fr="Supprimer ce fichier du livre de l’appareil ? Cette action est irréversible.", ja="この本のファイルを端末から削除しますか？この操作は取り消せません。", zh="要从设备删除这本书的文件吗？此操作无法撤销。", ko="기기에서 이 책 파일을 삭제할까요? 이 작업은 되돌릴 수 없습니다." },
    ["Delete"] = { fr="Supprimer", ja="削除", zh="删除", ko="삭제" },
    ["Cancel"] = { fr="Annuler", ja="キャンセル", zh="取消", ko="취소" },
    ["Could not delete the book."] = { fr="Impossible de supprimer le livre.", ja="本を削除できませんでした。", zh="无法删除此书。", ko="책을 삭제하지 못했습니다." },
    ["Book file deleted from the device."] = { fr="Le fichier du livre a été supprimé de l’appareil.", ja="本のファイルを端末から削除しました。", zh="已从设备删除书籍文件。", ko="기기에서 책 파일을 삭제했습니다." },
    ["active reading days"] = { fr="jours de lecture active", ja="読書した日数", zh="活跃阅读天数", ko="독서 활동 일수" },
    ["Completed books this week: "] = { fr="Livres terminés cette semaine : ", ja="今週読了した本：", zh="本周完成的书籍：", ko="이번 주 완독한 책: " },
    ["Your weekly target is based on your daily page goal. This is a personal reading guide, not a reward quest."] = { fr="Votre objectif hebdomadaire dépend de votre objectif quotidien de pages. C’est un guide de lecture personnel, pas une quête de récompense.", ja="週間目標は1日のページ目標に基づきます。報酬クエストではなく、個人向けの読書ガイドです。", zh="每周目标根据每日页数目标制定。这是个人阅读指引，不是奖励任务。", ko="주간 목표는 일일 페이지 목표를 기준으로 합니다. 보상 퀘스트가 아닌 개인 독서 가이드입니다." },
    ["Choose buttons for the reader panel. Add one top-level link from any active KOReader plugin."] = { fr="Choisissez les boutons du panneau de lecture. Ajoutez un raccourci principal vers un plugin KOReader actif.", ja="読書パネルのボタンを選びます。利用可能なKOReaderプラグインのトップレベル項目を追加できます。", zh="选择阅读面板按钮。可添加任一已启用 KOReader 插件的一级入口。", ko="읽기 패널 버튼을 선택하세요. 활성화된 KOReader 플러그인의 최상위 링크를 추가할 수 있습니다." },
    ["+ Plugin"] = { fr="+ Plugin", ja="+ プラグイン", zh="+ 插件", ko="+ 플러그인" },
    ["Brightness slider"] = { fr="Curseur de luminosité", ja="明るさスライダー", zh="亮度滑块", ko="밝기 슬라이더" },
    ["Warm light slider"] = { fr="Curseur de lumière chaude", ja="暖色ライトスライダー", zh="暖光滑块", ko="따뜻한 조명 슬라이더" },
    ["On"] = { fr="Activé", ja="オン", zh="开启", ko="켜짐" },
    ["Off"] = { fr="Désactivé", ja="オフ", zh="关闭", ko="꺼짐" },
    ["Keep at least one Quick control."] = { fr="Conservez au moins une commande rapide.", ja="クイック操作を1つ以上残してください。", zh="请至少保留一个快捷控制项。", ko="빠른 컨트롤을 하나 이상 남겨 두세요." },
    ["Done"] = { fr="Terminé", ja="完了", zh="完成", ko="완료" },
    ["Open ReadQuest at startup"] = { fr="Ouvrir ReadQuest au démarrage", ja="起動時にReadQuestを開く", zh="启动时打开 ReadQuest", ko="시작할 때 ReadQuest 열기" },
    ["You can still close it to return to KOReader."] = { fr="Vous pouvez toujours le fermer pour revenir à KOReader.", ja="閉じるとKOReaderに戻れます。", zh="仍可关闭并返回 KOReader。", ko="닫으면 KOReader로 돌아갈 수 있습니다." },
    ["+ Add KOReader plugin shortcut"] = { fr="+ Ajouter un raccourci de plugin KOReader", ja="+ KOReaderプラグインのショートカットを追加", zh="+ 添加 KOReader 插件快捷方式", ko="+ KOReader 플러그인 바로가기 추가" },
    ["Navigation shortcuts"] = { fr="Raccourcis de navigation", ja="ナビゲーションのショートカット", zh="导航快捷方式", ko="탐색 바로가기" },
    ["No plugin shortcuts yet. Add any enabled KOReader plugin from the list."] = { fr="Aucun raccourci de plugin. Ajoutez un plugin KOReader actif depuis la liste.", ja="プラグインのショートカットはまだありません。リストから有効なKOReaderプラグインを追加してください。", zh="尚无插件快捷方式。可从列表添加任一已启用的 KOReader 插件。", ko="아직 플러그인 바로가기가 없습니다. 목록에서 활성화된 KOReader 플러그인을 추가하세요." },
    ["KOReader plugin"] = { fr="Plugin KOReader", ja="KOReaderプラグイン", zh="KOReader 插件", ko="KOReader 플러그인" },
    ["Show +1 page recorded after a page turn, without RPG rewards."] = { fr="Afficher +1 page enregistrée après chaque changement de page, sans récompense RPG.", ja="ページ移動後に+1ページを記録したことを表示します。RPG報酬はありません。", zh="翻页后显示已记录 +1 页，不提供 RPG 奖励。", ko="페이지를 넘긴 뒤 +1페이지 기록 알림을 표시합니다. RPG 보상은 없습니다." },
    ["ReadQuest UX is now off. Press X to close ReadQuest and return to your KOReader interface. Your data is preserved."] = { fr="L’interface ReadQuest UX est désactivée. Appuyez sur X pour fermer ReadQuest et retrouver votre interface KOReader. Vos données sont conservées.", ja="ReadQuest UXをオフにしました。Xを押してReadQuestを閉じ、KOReaderの画面に戻ってください。データは保持されます。", zh="ReadQuest UX 已关闭。按 X 关闭 ReadQuest 并返回当前 KOReader 界面。数据会保留。", ko="ReadQuest UX가 꺼졌습니다. X를 눌러 ReadQuest를 닫고 KOReader 화면으로 돌아가세요. 데이터는 유지됩니다." },
    ["ReadQuest UX is now on. Close ReadQuest with X to return to the ReadQuest interface."] = { fr="L’interface ReadQuest UX est activée. Appuyez sur X pour fermer ReadQuest et revenir à l’interface ReadQuest.", ja="ReadQuest UXをオンにしました。Xを押すとReadQuestを閉じ、ReadQuestの画面に戻ります。", zh="ReadQuest UX 已开启。按 X 关闭 ReadQuest 并返回 ReadQuest 界面。", ko="ReadQuest UX가 켜졌습니다. X를 눌러 ReadQuest를 닫고 ReadQuest 인터페이스로 돌아가세요." },
    ["Restart KOReader now?"] = { fr="Voulez-vous redémarrer KOReader maintenant ?", ja="KOReaderを今すぐ再起動しますか？", zh="现在重新启动 KOReader 吗？", ko="지금 KOReader를 다시 시작할까요?" },
    ["ReadQuest UX setting changed. Restart KOReader now to apply it fully?"] = { fr="Le réglage de l’interface ReadQuest UX a changé. Redémarrer KOReader maintenant pour l’appliquer complètement ?", ja="ReadQuest UXの設定が変更されました。完全に適用するため、今すぐKOReaderを再起動しますか？", zh="ReadQuest UX 设置已更改。现在重启 KOReader 以完全应用吗？", ko="ReadQuest UX 설정이 변경되었습니다. 완전히 적용하려면 지금 KOReader를 다시 시작할까요?" },
    ["KOReader history has been imported. Restart KOReader now to reload the updated data?"] = { fr="L’historique KOReader a été importé. Redémarrer KOReader maintenant pour recharger les données mises à jour ?", ja="KOReaderの履歴をインポートしました。更新データを読み込むため、今すぐ再起動しますか？", zh="KOReader 历史记录已导入。现在重启 KOReader 以重新载入更新数据吗？", ko="KOReader 기록을 가져왔습니다. 업데이트된 데이터를 불러오려면 지금 다시 시작할까요?" },
    ["Are you sure you want to restart KOReader now?"] = { fr="Voulez-vous vraiment redémarrer KOReader maintenant ?", ja="今すぐKOReaderを再起動してもよろしいですか？", zh="确定现在重新启动 KOReader 吗？", ko="지금 KOReader를 다시 시작할까요?" },
    ["Restart now"] = { fr="Redémarrer maintenant", ja="今すぐ再起動", zh="立即重启", ko="지금 다시 시작" },
    ["Not now"] = { fr="Pas maintenant", ja="後で", zh="暂不", ko="나중에" },
    ["Preference saved. Restart KOReader later to fully apply it."] = { fr="Préférence enregistrée. Redémarrez KOReader plus tard pour l’appliquer complètement.", ja="設定を保存しました。完全に適用するには後でKOReaderを再起動してください。", zh="设置已保存。稍后重启 KOReader 以完全应用。", ko="설정을 저장했습니다. 완전히 적용하려면 나중에 KOReader를 다시 시작하세요." },
    ["KOReader history imported. Restart later to reload the updated reading data."] = { fr="Historique KOReader importé. Redémarrez plus tard pour recharger les données de lecture.", ja="KOReaderの履歴をインポートしました。更新した読書データを読み込むには後で再起動してください。", zh="已导入 KOReader 历史。稍后重启以重新载入更新后的阅读数据。", ko="KOReader 기록을 가져왔습니다. 업데이트된 독서 데이터를 불러오려면 나중에 다시 시작하세요." },
    ["Could not refresh KOReader history; existing records were preserved."] = { fr="Impossible d’actualiser l’historique KOReader ; les données existantes ont été conservées.", ja="KOReaderの履歴を更新できませんでした。既存の記録は保持されています。", zh="无法刷新 KOReader 历史；现有记录已保留。", ko="KOReader 기록을 새로 고치지 못했지만 기존 기록은 보존되었습니다." },
    ["Refresh only. KOReader Statistics and DocSettings are never erased here."] = { fr="Actualisation uniquement. Les données Statistics et DocSettings de KOReader ne sont jamais supprimées ici.", ja="更新のみを行います。KOReaderのStatisticsとDocSettingsは削除されません。", zh="仅执行刷新，不会删除 KOReader Statistics 或 DocSettings。", ko="새로 고침만 수행합니다. KOReader Statistics와 DocSettings는 삭제하지 않습니다." },
    ["Làm mới hồ sơ"] = { fr="Actualiser le profil", ja="プロフィールを更新", zh="刷新档案", ko="프로필 새로 고침" },
    ["Data from KOReader"] = { fr="Données de KOReader", ja="KOReaderのデータ", zh="来自 KOReader 的数据", ko="KOReader 데이터" },
    ["Reset"] = { fr="Réinitialiser", ja="リセット", zh="重置", ko="초기화" },
    ["READER PROFILE"] = { fr="PROFIL LECTEUR", ja="読者プロフィール", zh="读者档案", ko="독자 프로필" },
    ["LEVEL"] = { fr="NIVEAU", ja="レベル", zh="等级", ko="레벨" },
    ["BOOKS COMPLETED"] = { fr="LIVRES TERMINÉS", ja="読了した本", zh="已读完书籍", ko="완독한 책" },
    ["PAGES READ"] = { fr="PAGES LUES", ja="読んだページ", zh="已读页数", ko="읽은 페이지" },
    ["READING TIME"] = { fr="TEMPS DE LECTURE", ja="読書時間", zh="阅读时长", ko="독서 시간" },
    ["AUTHORS READ"] = { fr="AUTEURS LUS", ja="読んだ著者", zh="阅读过的作者", ko="읽은 작가" },
    ["ACTIVE DAYS"] = { fr="JOURS ACTIFS", ja="読書活動日", zh="活跃天数", ko="활동 일수" },
    ["TOP 5 FEATURED BOOKS"] = { fr="TOP 5 DES LIVRES MARQUANTS", ja="注目の本 TOP 5", zh="精选书籍 TOP 5", ko="주요 도서 TOP 5" },
    ["TOP 5 BOOKS IN YOUR JOURNEY"] = { fr="TOP 5 DES LIVRES DE VOTRE PARCOURS", ja="読書履歴の本 TOP 5", zh="阅读历程书籍 TOP 5", ko="독서 여정 도서 TOP 5" },
    ["No book data yet"] = { fr="Aucune donnée de livre pour le moment", ja="本のデータはまだありません", zh="暂无书籍数据", ko="아직 도서 데이터가 없습니다" },
    ["Reader profile saved to: "] = { fr="Profil lecteur enregistré dans : ", ja="読者プロフィールの保存先：", zh="读者档案已保存至：", ko="독자 프로필 저장 위치: " },
    ["Gamer profile saved to: "] = { fr="Profil joueur enregistré dans : ", ja="ゲーマープロフィールの保存先：", zh="玩家档案已保存至：", ko="게이머 프로필 저장 위치: " },
    [" added, "] = { fr=" ajoutés, ", ja=" 冊を追加、", zh=" 本已添加，", ko="개 추가, " },
    [" books"] = { fr=" livres", ja=" 冊", zh=" 本", ko="권" },
    [" days"] = { fr=" jours", ja="日", zh="天", ko="일" },
    [" days remaining"] = { fr=" jours restants", ja="日残り", zh="天剩余", ko="일 남음" },
    [" removed."] = { fr=" retirés.", ja=" 冊を削除しました。", zh=" 本已移除。", ko="개 제거됨." },
    ["%d more shortcuts in Home settings"] = { fr="%d raccourcis supplémentaires dans les paramètres de l’accueil", ja="ホーム設定にショートカットがあと%d件あります", zh="主页设置中还有 %d 个快捷方式", ko="홈 설정에 바로가기 %d개가 더 있습니다" },
    ["%d more shortcuts · open settings"] = { fr="%d raccourcis supplémentaires · ouvrir les paramètres", ja="%d件のショートカット · 設定を開く", zh="还有 %d 个快捷方式 · 打开设置", ko="바로가기 %d개 더 있음 · 설정 열기" },
    ["Add a plugin to Quick controls"] = { fr="Ajouter un plugin aux commandes rapides", ja="クイック操作にプラグインを追加", zh="将插件添加到快捷控制", ko="빠른 제어에 플러그인 추가" },
    ["Add a shortcut"] = { fr="Ajouter un raccourci", ja="ショートカットを追加", zh="添加快捷方式", ko="바로가기 추가" },
    ["Add books"] = { fr="Ajouter des livres", ja="本を追加", zh="添加书籍", ko="도서 추가" },
    ["Add books to collection"] = { fr="Ajouter des livres à la collection", ja="コレクションに本を追加", zh="将书籍添加到书集", ko="컬렉션에 도서 추가" },
    ["Add to TBR"] = { fr="Ajouter à la liste à lire", ja="読書予定に追加", zh="加入待读列表", ko="읽을 책 목록에 추가" },
    ["All Authors"] = { fr="Tous les auteurs", ja="すべての著者", zh="所有作者", ko="모든 작가" },
    ["All Genres"] = { fr="Tous les genres", ja="すべてのジャンル", zh="所有类型", ko="모든 장르" },
    ["All Series"] = { fr="Toutes les séries", ja="すべてのシリーズ", zh="所有丛书", ko="모든 시리즈" },
    ["All books"] = { fr="Tous les livres", ja="すべての本", zh="全部图书", ko="모든 책" },
    ["All statuses"] = { fr="Tous les statuts", ja="すべての状態", zh="所有状态", ko="모든 상태" },
    ["Author"] = { fr="Auteur", ja="著者", zh="作者", ko="작가" },
    ["Book collections"] = { fr="Collections de livres", ja="本のコレクション", zh="图书收藏集", ko="도서 컬렉션" },
    ["Brightness"] = { fr="Luminosité", ja="明るさ", zh="亮度", ko="밝기" },
    ["Check Android Wi-Fi settings"] = { fr="Vérifiez les paramètres Wi-Fi d’Android", ja="AndroidのWi-Fi設定を確認してください", zh="请检查 Android Wi-Fi 设置", ko="Android Wi-Fi 설정을 확인하세요" },
    ["Choose an icon"] = { fr="Choisir une icône", ja="アイコンを選択", zh="选择图标", ko="아이콘 선택" },
    ["Choose up to four quick tags."] = { fr="Choisissez jusqu’à quatre étiquettes rapides.", ja="クイックタグは最大4個まで選択できます。", zh="最多可选择 4 个快捷标签。", ko="빠른 태그는 최대 4개까지 선택할 수 있습니다." },
    ["Collection name is invalid"] = { fr="Le nom de la collection n’est pas valide", ja="コレクション名が無効です", zh="书集名称无效", ko="컬렉션 이름이 올바르지 않습니다" },
    ["Completed "] = { fr="Terminé ", ja="完了 ", zh="已完成 ", ko="완료 " },
    ["Confirm"] = { fr="Confirmer", ja="確認", zh="确认", ko="확인" },
    ["Confirm restart"] = { fr="Confirmer le redémarrage", ja="再起動を確認", zh="确认重启", ko="다시 시작 확인" },
    ["Connected"] = { fr="Connecté", ja="接続済み", zh="已连接", ko="연결됨" },
    ["Connected to Wi-Fi"] = { fr="Connecté au Wi-Fi", ja="Wi-Fiに接続しました", zh="已连接 Wi-Fi", ko="Wi-Fi에 연결됨" },
    ["Could not open Quick Controls: "] = { fr="Impossible d’ouvrir les commandes rapides : ", ja="クイック操作を開けません：", zh="无法打开快捷控制：", ko="빠른 제어를 열 수 없습니다: " },
    ["Could not open bookmark navigation."] = { fr="Impossible d’ouvrir la navigation des signets.", ja="しおりナビゲーションを開けませんでした。", zh="无法打开书签导航。", ko="책갈피 탐색을 열 수 없습니다." },
    ["Could not open the table of contents."] = { fr="Impossible d’ouvrir la table des matières.", ja="目次を開けませんでした。", zh="无法打开目录。", ko="목차를 열 수 없습니다." },
    ["Could not read KOReader Statistics. The previous Reader profile state was kept."] = { fr="Impossible de lire les statistiques KOReader. Le profil lecteur précédent a été conservé.", ja="KOReaderの統計を読み取れませんでした。以前の読者プロフィールは保持されました。", zh="无法读取 KOReader 统计数据。已保留之前的读者档案。", ko="KOReader 통계를 읽을 수 없습니다. 이전 독자 프로필은 유지되었습니다." },
    ["Could not rename collection"] = { fr="Impossible de renommer la collection", ja="コレクション名を変更できません", zh="无法重命名书集", ko="컬렉션 이름을 변경할 수 없습니다" },
    ["Could not rename folder label"] = { fr="Impossible de renommer le libellé du dossier", ja="フォルダーの表示名を変更できません", zh="无法重命名文件夹标签", ko="폴더 표시 이름을 변경할 수 없습니다" },
    ["Could not restart KOReader: "] = { fr="Impossible de redémarrer KOReader : ", ja="KOReaderを再起動できません：", zh="无法重启 KOReader：", ko="KOReader를 다시 시작할 수 없습니다: " },
    ["Could not save this icon: "] = { fr="Impossible d’enregistrer cette icône : ", ja="このアイコンを保存できません：", zh="无法保存此图标：", ko="이 아이콘을 저장할 수 없습니다: " },
    ["Could not suspend the device: "] = { fr="Impossible de mettre l’appareil en veille : ", ja="端末をスリープ状態にできません：", zh="无法让设备进入休眠：", ko="기기를 절전 모드로 전환할 수 없습니다: " },
    ["Could not update this collection."] = { fr="Impossible de mettre à jour cette collection.", ja="このコレクションを更新できませんでした。", zh="无法更新此书集。", ko="이 컬렉션을 업데이트할 수 없습니다." },
    ["Could not verify this book file."] = { fr="Impossible de vérifier ce fichier de livre.", ja="この書籍ファイルを確認できません。", zh="无法验证此书籍文件。", ko="이 도서 파일을 확인할 수 없습니다." },
    ["Currently Reading"] = { fr="En cours de lecture", ja="読書中", zh="正在阅读", ko="읽는 중" },
    ["Customize controls"] = { fr="Personnaliser les commandes", ja="操作をカスタマイズ", zh="自定义控制", ko="컨트롤 사용자 지정" },
    ["Daily goal reached"] = { fr="Objectif quotidien atteint", ja="毎日の目標を達成", zh="已达到每日目标", ko="일일 목표 달성" },
    ["Daily reading progress"] = { fr="Progression quotidienne de lecture", ja="毎日の読書進捗", zh="每日阅读进度", ko="일일 독서 진행률" },
    ["Date Added"] = { fr="Date d’ajout", ja="追加日", zh="添加日期", ko="추가 날짜" },
    ["Delete book file"] = { fr="Supprimer le fichier du livre", ja="書籍ファイルを削除", zh="删除书籍文件", ko="도서 파일 삭제" },
    ["Delete collection"] = { fr="Supprimer la collection", ja="コレクションを削除", zh="删除书集", ko="컬렉션 삭제" },
    ["Delete this collection? Books and original files will not be deleted."] = { fr="Supprimer cette collection ? Les livres et les fichiers d’origine ne seront pas supprimés.", ja="このコレクションを削除しますか？本や元のファイルは削除されません。", zh="确定删除此书集吗？书籍和原始文件不会被删除。", ko="이 컬렉션을 삭제할까요? 책과 원본 파일은 삭제되지 않습니다." },
    ["Details / Edit"] = { fr="Détails / Modifier", ja="詳細・編集", zh="详情 / 编辑", ko="세부 정보 / 편집" },
    ["Done "] = { fr="Terminé ", ja="完了 ", zh="完成 ", ko="완료 " },
    ["Due: "] = { fr="Échéance : ", ja="期限：", zh="截止日期：", ko="마감일: " },
    ["Edit"] = { fr="Modifier", ja="編集", zh="编辑", ko="편집" },
    ["Edit author"] = { fr="Modifier l’auteur", ja="著者を編集", zh="编辑作者", ko="작가 편집" },
    ["Edit series"] = { fr="Modifier la série", ja="シリーズを編集", zh="编辑丛书", ko="시리즈 편집" },
    ["Edit shortcut name"] = { fr="Modifier le nom du raccourci", ja="ショートカット名を編集", zh="编辑快捷方式名称", ko="바로가기 이름 편집" },
    ["Edit title"] = { fr="Modifier le titre", ja="タイトルを編集", zh="编辑书名", ko="제목 편집" },
    ["Favorite"] = { fr="Favori", ja="お気に入り", zh="收藏", ko="즐겨찾기" },
    ["Hidden"] = { fr="Masqués", ja="非表示", zh="已隐藏", ko="숨김" },
    ["Hide from collection"] = { fr="Masquer de la collection", ja="コレクションから非表示", zh="从书集中隐藏", ko="컬렉션에서 숨기기" },
    ["Jump to page"] = { fr="Aller à la page", ja="ページへ移動", zh="跳转到页面", ko="페이지로 이동" },
    ["KOReader action failed: "] = { fr="Échec de l’action KOReader : ", ja="KOReaderの操作に失敗しました：", zh="KOReader 操作失败：", ko="KOReader 작업 실패: " },
    ["KOReader recorded daily page totals; individual book titles may not be available for older dates."] = { fr="KOReader a enregistré le total quotidien de pages ; les titres de livres individuels peuvent manquer pour les anciennes dates.", ja="KOReaderは日ごとの読書ページ数を記録しています。過去の日付では個々の書名が残っていない場合があります。", zh="KOReader 记录了每日阅读页数总量；较早日期可能没有各本书的书名。", ko="KOReader는 일일 페이지 합계를 기록합니다. 오래된 날짜에는 개별 도서 제목이 없을 수 있습니다." },
    ["Landscape"] = { fr="Paysage", ja="横向き", zh="横屏", ko="가로" },
    ["Last Read"] = { fr="Lus récemment", ja="最近読んだ順", zh="最近阅读", ko="최근 읽은 순" },
    ["Library refresh failed: "] = { fr="Échec de l’actualisation de la bibliothèque : ", ja="ライブラリの更新に失敗しました：", zh="书库刷新失败：", ko="서재 새로 고침 실패: " },
    ["Library updated: "] = { fr="Bibliothèque mise à jour : ", ja="ライブラリを更新しました：", zh="书库已更新：", ko="서재 업데이트 완료: " },
    ["Liked"] = { fr="Aimé", ja="お気に入り", zh="已喜欢", ko="좋아요 표시됨" },
    ["My Collections & Folders"] = { fr="Mes collections et dossiers", ja="マイコレクションとフォルダー", zh="我的书集与文件夹", ko="내 컬렉션 및 폴더" },
    ["New collection name"] = { fr="Nom de la nouvelle collection", ja="新しいコレクション名", zh="新建书集名称", ko="새 컬렉션 이름" },
    ["Newest Books"] = { fr="Livres les plus récents", ja="新着順", zh="最新书籍", ko="최신 도서" },
    ["No books are currently indexed in the library."] = { fr="Aucun livre n’est actuellement indexé dans la bibliothèque.", ja="ライブラリに登録された本はまだありません。", zh="书库中目前没有已编入索引的书籍。", ko="서재에 색인된 도서가 없습니다." },
    ["No books match these filters"] = { fr="Aucun livre ne correspond à ces filtres", ja="条件に一致する本はありません", zh="没有符合这些筛选条件的书籍", ko="필터와 일치하는 도서가 없습니다" },
    ["No indexed books in this folder"] = { fr="Aucun livre indexé dans ce dossier", ja="このフォルダーに登録済みの本はありません", zh="此文件夹中没有已索引的书籍", ko="이 폴더에 색인된 도서가 없습니다" },
    ["No items"] = { fr="Aucun élément", ja="項目がありません", zh="没有项目", ko="항목 없음" },
    ["Open"] = { fr="Ouvrir", ja="開く", zh="打开", ko="열기" },
    ["Overdue by "] = { fr="En retard de ", ja="期限超過 ", zh="已逾期 ", ko="기한 초과 " },
    ["Planned"] = { fr="Prévu", ja="読書予定", zh="计划阅读", ko="읽을 예정" },
    ["Please confirm"] = { fr="Veuillez confirmer", ja="確認してください", zh="请确认", ko="확인해 주세요" },
    ["Portrait"] = { fr="Portrait", ja="縦向き", zh="竖屏", ko="세로" },
    ["Progress"] = { fr="Progression", ja="進捗", zh="阅读进度", ko="진행률" },
    ["Read"] = { fr="Lu", ja="読了", zh="已读", ko="읽음" },
    ["Start date"] = { fr="Début de lecture", ja="読書開始日", zh="开始阅读", ko="읽기 시작일" },
    ["Usual reading time"] = { fr="Horaire habituel", ja="よく読む時間帯", zh="常用阅读时段", ko="주로 읽는 시간" },
    ["Not enough data"] = { fr="Données insuffisantes", ja="データ不足", zh="数据不足", ko="데이터 부족" },
    ["Reader profile reset. KOReader Statistics and book files were not changed."] = { fr="Profil lecteur réinitialisé. Les statistiques KOReader et les fichiers des livres n’ont pas été modifiés.", ja="読者プロフィールをリセットしました。KOReaderの統計と書籍ファイルは変更されていません。", zh="读者档案已重置。KOReader 统计数据和书籍文件均未更改。", ko="독자 프로필을 초기화했습니다. KOReader 통계와 도서 파일은 변경되지 않았습니다." },
    ["Reading Again"] = { fr="À relire", ja="再読", zh="重读", ko="다시 읽기" },
    ["Reading Plan"] = { fr="Plan de lecture", ja="読書プラン", zh="阅读计划", ko="읽기 계획" },
    ["Remove favorite"] = { fr="Retirer des favoris", ja="お気に入りから削除", zh="取消收藏", ko="즐겨찾기 해제" },
    ["Remove from TBR"] = { fr="Retirer de la liste à lire", ja="読書予定から削除", zh="从待读列表移除", ko="읽을 책 목록에서 제거" },
    ["Rename collection"] = { fr="Renommer la collection", ja="コレクション名を変更", zh="重命名书集", ko="컬렉션 이름 변경" },
    ["Rename display name (folder on device is unchanged)"] = { fr="Renommer le nom affiché (le dossier sur l’appareil ne change pas)", ja="表示名を変更（端末上のフォルダー名は変更されません）", zh="重命名显示名称（设备上的文件夹不会更改）", ko="표시 이름 변경(기기의 폴더명은 변경되지 않음)" },
    ["Restore to collection"] = { fr="Restaurer dans la collection", ja="コレクションに戻す", zh="恢复到书集", ko="컬렉션에 복원" },
    ["Save"] = { fr="Enregistrer", ja="保存", zh="保存", ko="저장" },
    ["Saved"] = { fr="Enregistré", ja="保存済み", zh="已保存", ko="저장됨" },
    ["Select a book"] = { fr="Sélectionner un livre", ja="本を選択", zh="选择一本书", ko="도서 선택" },
    ["Size"] = { fr="Taille", ja="サイズ", zh="大小", ko="크기" },
    ["Sort books"] = { fr="Trier les livres", ja="本を並べ替え", zh="图书排序", ko="도서 정렬" },
    ["Start "] = { fr="Début ", ja="開始 ", zh="开始 ", ko="시작 " },
    ["Tags & genres · pin up to 4"] = { fr="Étiquettes et genres · épingler jusqu’à 4", ja="タグ・ジャンル · 最大4件を固定", zh="标签与类型 · 最多固定 4 个", ko="태그 및 장르 · 최대 4개 고정" },
    ["Tags (comma separated)"] = { fr="Étiquettes (séparées par des virgules)", ja="タグ（カンマ区切り）", zh="标签（用逗号分隔）", ko="태그(쉼표로 구분)" },
    ["Tap a book to see its details"] = { fr="Touchez un livre pour afficher ses détails", ja="本をタップして詳細を表示", zh="点击书籍查看详情", ko="도서를 눌러 세부 정보를 확인하세요" },
    ["Tap to add or remove books"] = { fr="Touchez pour ajouter ou retirer des livres", ja="タップして本を追加・削除", zh="点击以添加或移除书籍", ko="눌러서 도서를 추가하거나 제거하세요" },
    ["The plugin is active, but it does not expose a direct launch action in this KOReader screen. Its name is still available in the picker; use it from the plugin's own menu when its screen is required."] = { fr="Le plugin est actif, mais ne propose pas de lancement direct dans cet écran KOReader. Son nom reste disponible dans la liste ; utilisez son propre menu lorsque son écran est nécessaire.", ja="プラグインは有効ですが、このKOReader画面から直接起動できません。選択リストには表示されるため、専用画面が必要な場合はプラグイン独自のメニューから開いてください。", zh="插件已启用，但无法从当前 KOReader 界面直接启动。它仍会显示在选择列表中；需要进入插件界面时，请从插件自己的菜单打开。", ko="플러그인은 활성화되어 있지만 현재 KOReader 화면에서 바로 실행할 수 없습니다. 선택 목록에는 표시되므로 해당 화면이 필요할 때 플러그인 자체 메뉴에서 여세요." },
    ["The shortcut name cannot be empty."] = { fr="Le nom du raccourci ne peut pas être vide.", ja="ショートカット名は空にできません。", zh="快捷方式名称不能为空。", ko="바로가기 이름은 비워 둘 수 없습니다." },
    ["This KOReader action is not available."] = { fr="Cette action KOReader n’est pas disponible.", ja="このKOReader操作は利用できません。", zh="此 KOReader 操作不可用。", ko="이 KOReader 작업은 사용할 수 없습니다." },
    ["This book file is no longer available on the device."] = { fr="Ce fichier de livre n’est plus disponible sur l’appareil.", ja="この書籍ファイルは端末上にありません。", zh="此书籍文件已不在设备上。", ko="이 도서 파일은 기기에서 더 이상 사용할 수 없습니다." },
    ["This collection is empty"] = { fr="Cette collection est vide", ja="このコレクションには本がありません", zh="此书集为空", ko="이 컬렉션은 비어 있습니다" },
    ["This collection is no longer available."] = { fr="Cette collection n’est plus disponible.", ja="このコレクションは利用できなくなりました。", zh="此书集已不可用。", ko="이 컬렉션은 더 이상 사용할 수 없습니다." },
    ["This menu item cannot be opened directly."] = { fr="Cet élément de menu ne peut pas être ouvert directement.", ja="このメニュー項目は直接開けません。", zh="无法直接打开此菜单项。", ko="이 메뉴 항목은 바로 열 수 없습니다." },
    ["This plugin action is already in the navigation bar."] = { fr="Cette action du plugin figure déjà dans la barre de navigation.", ja="このプラグイン操作はすでにナビゲーションバーにあります。", zh="此插件操作已在导航栏中。", ko="이 플러그인 작업은 이미 탐색 표시줄에 있습니다." },
    ["This plugin does not expose an openable menu item in the current KOReader screen."] = { fr="Ce plugin ne propose aucun élément de menu ouvrable dans l’écran KOReader actuel.", ja="このプラグインには現在のKOReader画面で開けるメニュー項目がありません。", zh="此插件未在当前 KOReader 界面提供可打开的菜单项。", ko="이 플러그인은 현재 KOReader 화면에서 열 수 있는 메뉴 항목을 제공하지 않습니다." },
    ["This plugin has no menu items to open here."] = { fr="Ce plugin ne propose aucun élément de menu à ouvrir ici.", ja="この画面で開けるプラグインメニュー項目はありません。", zh="此插件没有可在此处打开的菜单项。", ko="여기에서 열 수 있는 플러그인 메뉴 항목이 없습니다." },
    ["This plugin is enabled, but KOReader has not loaded it in the current screen. Open its KOReader menu once, or use it in the screen where it is available."] = { fr="Ce plugin est activé, mais KOReader ne l’a pas chargé dans l’écran actuel. Ouvrez une fois son menu KOReader ou utilisez-le dans un écran compatible.", ja="このプラグインは有効ですが、現在の画面ではKOReaderに読み込まれていません。KOReaderメニューを一度開くか、対応画面で使用してください。", zh="此插件已启用，但 KOReader 尚未在当前界面加载它。请先打开一次它的 KOReader 菜单，或在支持它的界面中使用。", ko="이 플러그인은 활성화되어 있지만 현재 화면에서 KOReader가 불러오지 않았습니다. KOReader 메뉴를 한 번 열거나 지원되는 화면에서 사용하세요." },
    ["This plugin is no longer active."] = { fr="Ce plugin n’est plus actif.", ja="このプラグインは現在有効ではありません。", zh="此插件已不再启用。", ko="이 플러그인은 더 이상 활성화되어 있지 않습니다." },
    ["This plugin is not active in KOReader."] = { fr="Ce plugin n’est pas actif dans KOReader.", ja="このプラグインはKOReaderで有効になっていません。", zh="此插件在 KOReader 中未启用。", ko="이 플러그인은 KOReader에서 활성화되어 있지 않습니다." },
    ["This plugin is not currently active."] = { fr="Ce plugin n’est pas actif actuellement.", ja="このプラグインは現在有効ではありません。", zh="此插件当前未启用。", ko="이 플러그인은 현재 활성화되어 있지 않습니다." },
    ["This plugin menu is nested too deeply."] = { fr="Ce menu de plugin comporte trop de niveaux.", ja="このプラグインメニューは階層が深すぎます。", zh="此插件菜单嵌套层级过深。", ko="이 플러그인 메뉴의 중첩 단계가 너무 깊습니다." },
    ["This plugin submenu has no available actions."] = { fr="Ce sous-menu du plugin ne contient aucune action disponible.", ja="このプラグインのサブメニューに利用可能な操作はありません。", zh="此插件子菜单中没有可用操作。", ko="이 플러그인 하위 메뉴에는 사용 가능한 작업이 없습니다." },
    ["This shortcut is already in Quick controls."] = { fr="Ce raccourci figure déjà dans les commandes rapides.", ja="このショートカットはクイック操作に追加済みです。", zh="此快捷方式已在快捷控制中。", ko="이 바로가기는 빠른 제어에 이미 있습니다." },
    ["This shortcut no longer exists."] = { fr="Ce raccourci n’existe plus.", ja="このショートカットはもう存在しません。", zh="此快捷方式已不存在。", ko="이 바로가기는 더 이상 존재하지 않습니다." },
    ["Time"] = { fr="Heure", ja="時刻", zh="时间", ko="시간" },
    ["Title"] = { fr="Titre", ja="タイトル", zh="书名", ko="제목" },
    ["To Be Read"] = { fr="À lire", ja="読む予定", zh="待读", ko="읽을 예정" },
    ["Unavailable"] = { fr="Indisponible", ja="利用不可", zh="不可用", ko="사용할 수 없음" },
    ["Unread"] = { fr="Non lus", ja="未読", zh="未读", ko="읽지 않음" },
    ["Updated collection: "] = { fr="Collection mise à jour : ", ja="コレクションを更新：", zh="已更新书集：", ko="컬렉션 업데이트: " },
    ["Warm light"] = { fr="Lumière chaude", ja="暖色光", zh="暖光", ko="따뜻한 조명" },
    ["d late"] = { fr=" j de retard", ja="日遅れ", zh="天逾期", ko="일 지연" },
    ["d left"] = { fr=" j restantes", ja="日残り", zh="天剩余", ko="일 남음" },
    ["selected"] = { fr="sélectionnés", ja="選択済み", zh="已选择", ko="선택됨" },
    ["%d shortcuts selected"] = { fr="%d raccourcis sélectionnés", ja="%d件のショートカットを選択", zh="已选择 %d 个快捷方式", ko="바로가기 %d개 선택됨" },
    ["Book Collection"] = { fr="Collection de livres", ja="本のコレクション", zh="图书收藏", ko="도서 컬렉션" },
    ["Rotate"] = { fr="Rotation", ja="画面回転", zh="屏幕旋转", ko="화면 회전" },
    ["Night mode"] = { fr="Mode nuit", ja="夜間モード", zh="夜间模式", ko="야간 모드" },
    ["Refresh"] = { fr="Actualiser", ja="更新", zh="刷新", ko="새로고침" },
    ["Wireless connection"] = { fr="Connexion sans fil", ja="ワイヤレス接続", zh="无线连接", ko="무선 연결" },
    ["Change orientation"] = { fr="Changer l’orientation", ja="画面の向きを変更", zh="更改屏幕方向", ko="화면 방향 변경" },
    ["Invert screen colors"] = { fr="Inverser les couleurs de l’écran", ja="画面の色を反転", zh="反转屏幕颜色", ko="화면 색상 반전" },
    ["Frontlight"] = { fr="Éclairage frontal", ja="フロントライト", zh="前置灯", ko="전면 조명" },
    ["Toggle frontlight"] = { fr="Activer/désactiver l’éclairage frontal", ja="フロントライトの切り替え", zh="切换前置灯", ko="전면 조명 전환" },
    ["Sleep"] = { fr="Veille", ja="スリープ", zh="休眠", ko="절전" },
    ["Suspend device"] = { fr="Mettre l’appareil en veille", ja="端末をスリープ", zh="让设备进入休眠", ko="기기 절전 모드" },
    ["Open main menu"] = { fr="Ouvrir le menu principal", ja="メインメニューを開く", zh="打开主菜单", ko="메인 메뉴 열기" },
    ["Return to dashboard"] = { fr="Retourner au tableau de bord", ja="ダッシュボードに戻る", zh="返回仪表板", ko="대시보드로 돌아가기" },
    ["Refresh library or redraw screen"] = { fr="Actualiser la bibliothèque ou redessiner l’écran", ja="ライブラリを更新、または画面を再描画", zh="刷新书库或重绘屏幕", ko="서재 새로 고침 또는 화면 다시 그리기" },
    ["Exit KOReader"] = { fr="Quitter KOReader", ja="KOReaderを終了", zh="退出 KOReader", ko="KOReader 종료" },
    ["Restart KOReader"] = { fr="Redémarrer KOReader", ja="KOReaderを再起動", zh="重启 KOReader", ko="KOReader 다시 시작" },
}
function Hub:bcText(en, vi)
    local lang = self:lang()
    if lang == "vi" then return vi or en end
    local text = tostring(en or "")
    if lang == "en" then return text end

    if text == "%d of %d formats selected" then
        local formats = {
            fr = "%d sur %d formats sélectionnés",
            ja = "%d/%d形式を選択",
            zh = "已选择 %d/%d 种格式",
            ko = "%d/%d개 형식 선택",
        }
        return formats[lang] or text
    end
    local amount = text:match("^Complete ([%d,%.]+) books$")
    if amount then
        local formats = {
            fr = "Terminer " .. amount .. " livres",
            ja = amount .. "冊の本を読了する",
            zh = "完成" .. amount .. "本书",
            ko = amount .. "권의 책 완독",
        }
        return formats[lang] or text
    end
    local reach_amount, reach_noun = text:match("^Reach ([%d,%.]+) (.+)$")
    if reach_amount then
        local formats = {
            books = { fr="Atteindre " .. reach_amount .. " livres terminés", ja=reach_amount .. "冊の本を読了する", zh="完成" .. reach_amount .. "本书", ko=reach_amount .. "권의 책 완독" },
            ["pages read"] = { fr="Lire " .. reach_amount .. " pages", ja=reach_amount .. "ページ読む", zh="阅读" .. reach_amount .. "页", ko=reach_amount .. "페이지 읽기" },
            ["consecutive reading days"] = { fr="Lire " .. reach_amount .. " jours consécutifs", ja=reach_amount .. "日連続で読む", zh="连续阅读" .. reach_amount .. "天", ko=reach_amount .. "일 연속 독서" },
            authors = { fr="Découvrir " .. reach_amount .. " auteurs", ja=reach_amount .. "人の著者の本を読む", zh="阅读" .. reach_amount .. "位作者的作品", ko=reach_amount .. "명의 작가 책 읽기" },
            ["subjects / tags"] = { fr="Explorer " .. reach_amount .. " sujets / étiquettes", ja=reach_amount .. "個のテーマを読む", zh="探索" .. reach_amount .. "个主题", ko=reach_amount .. "개 주제 탐색" },
            ["active reading days"] = { fr="Lire pendant " .. reach_amount .. " jours", ja=reach_amount .. "日読書する", zh="在" .. reach_amount .. "天进行阅读", ko=reach_amount .. "일 독서 기록" },
            ["pages in one book"] = { fr="Lire un livre de " .. reach_amount .. " pages", ja=reach_amount .. "ページの本を読了する", zh="读完一本" .. reach_amount .. "页的书", ko=reach_amount .. "페이지 책 완독" },
            ["pages in one day"] = { fr="Lire " .. reach_amount .. " pages en une journée", ja="1日で" .. reach_amount .. "ページ読む", zh="单日阅读" .. reach_amount .. "页", ko="하루에 " .. reach_amount .. "페이지 읽기" },
            ["books completed this year"] = { fr="Terminer " .. reach_amount .. " livres cette année", ja="今年" .. reach_amount .. "冊を読了する", zh="今年读完" .. reach_amount .. "本书", ko="올해 " .. reach_amount .. "권 완독" },
        }
        local localized = formats[reach_noun]
        if localized and localized[lang] then return localized[lang] end
    end
    local translations = BC_LOCALIZED_TEXT[text]
    return (translations and translations[lang]) or text
end

function Hub:bcState()
    return self.plugin:getBookCollectionState()
end

local function bcIsWithinHomeFolder(path, folder)
    folder = type(folder) == "string" and folder or ""
    if folder == "" then return true end
    if type(path) ~= "string" then return false end
    local prefix = folder:gsub("/+$", "") .. "/"
    return path:sub(1, #prefix) == prefix
end

local function bcRecordAuthor(record, unknown_label)
    local author = record and (record.author or record.authors) or nil
    if type(author) == "table" then
        local parts = {}
        for _, value in ipairs(author) do
            if type(value) == "string" and value ~= "" then parts[#parts + 1] = value end
        end
        author = table.concat(parts, ", ")
    end
    author = tostring(author or ""):gsub("[\r\n]+", ", "):gsub("%s*,%s*", ", ")
        :gsub("^%s+", ""):gsub("%s+$", "")
    if author == "" then return unknown_label or "" end
    return author
end

function Hub:bcToggleQuickTag(tag)
    local bc = self:bcState()
    bc.quick_tags = type(bc.quick_tags) == "table" and bc.quick_tags or {}
    bc.quick_tags_customized = true

    -- Older library states can retain pinned labels after a tag was renamed or
    -- removed. The sidebar only renders tags that still exist, but the old
    -- stale entries used to consume the four-pin quota invisibly. Canonicalize
    -- the stored list against the current library before counting or toggling.
    local available, cleaned, seen = {}, {}, {}
    for _, available_tag in ipairs(self.bc_genres or {}) do
        local key = bcLower(available_tag)
        if key ~= "" and not available[key] then available[key] = available_tag end
    end
    for _, existing in ipairs(bc.quick_tags) do
        local key = bcLower(existing)
        local canonical = available[key]
        if canonical and not seen[key] and #cleaned < 4 then
            seen[key] = true
            cleaned[#cleaned + 1] = canonical
        end
    end
    bc.quick_tags = cleaned

    local normalized = bcLower(tag)
    for i, existing in ipairs(bc.quick_tags) do
        if bcLower(existing) == normalized then
            table.remove(bc.quick_tags, i)
            self.plugin.dirty = true
            self.plugin:save()
            self:refresh("ui")
            return true
        end
    end
    if #bc.quick_tags >= 4 then
        self:bcNotify(self:bcText("Choose up to four quick tags.", "Chỉ ghim tối đa bốn thẻ nhanh."))
        return false
    end
    local canonical_tag = available[normalized] or tostring(tag)
    bc.quick_tags[#bc.quick_tags + 1] = canonical_tag
    self.plugin.dirty = true
    self.plugin:save()
    self:refresh("ui")
    return true
end

bcGetDispatcherActionDefinitions = function()
    local source = type(Dispatcher.settingsList) == "table" and Dispatcher.settingsList or nil
    if not source and type(debug) == "table" and type(debug.getupvalue) == "function"
        and type(Dispatcher.registerAction) == "function" then
        for index = 1, 20 do
            local upvalue_name, value = debug.getupvalue(Dispatcher.registerAction, index)
            if not upvalue_name then break end
            if upvalue_name == "settingsList" and type(value) == "table" then
                source = value
                break
            end
        end
    end
    if source then
        -- Older KOReader builds may expose a partial settingsList. Keep a
        -- private merged lookup table so the common Exit/Restart events remain
        -- selectable without mutating KOReader's Dispatcher internals.
        local definitions = {}
        for key, value in pairs(source) do definitions[key] = value end
        if type(definitions.exit) ~= "table" then
            definitions.exit = { category = "none", event = "Exit", title = "Exit KOReader", device = true }
        end
        if type(definitions.restart) ~= "table" then
            definitions.restart = { category = "none", event = "Restart", title = "Restart KOReader", device = true }
        end
        return definitions
    end
    return {
        filemanager = { category = "none", event = "Home", title = "File browser", general = true },
        poweroff = { category = "none", event = "RequestPowerOff", title = "Power off", device = true },
        suspend = { category = "none", event = "RequestSuspend", title = "Sleep", device = true },
        restart = { category = "none", event = "Restart", title = "Restart KOReader", device = true },
        exit = { category = "none", event = "Exit", title = "Exit KOReader", device = true },
        reboot = { category = "none", event = "RequestReboot", title = "Reboot device", device = true },
        show_menu = { category = "none", event = "ShowMenu", title = "Show menu", general = true },
        history = { category = "none", event = "ShowHist", title = "History", general = true },
        favorites = { category = "none", event = "ShowColl", title = "Favorites", general = true },
        folder_shortcuts = { category = "none", event = "ShowFolderShortcutsDialog", title = "Folder shortcuts", filemanager = true },
        toggle_rotation = { category = "none", event = "SwapRotation", title = "Rotate screen", screen = true },
        toggle_wifi = { category = "none", event = "ToggleWifi", title = "Toggle Wi-Fi", device = true },
        toggle_frontlight = { category = "none", event = "ToggleFrontlight", title = "Toggle frontlight", screen = true },
        night_mode = { category = "none", event = "ToggleNightMode", title = "Night mode", screen = true },
        full_refresh = { category = "none", event = "FullRefresh", title = "Full screen refresh", screen = true },
        show_frontlight_dialog = { category = "none", event = "ShowFlDialog", title = "Frontlight settings", screen = true },
    }
end

-- Retain Dispatcher-only support for shortcuts saved by older ReadQuest builds.
-- The new plugin picker intentionally lists only one direct main-menu launcher
-- per enabled plugin, never every Dispatcher leaf action.
bcPluginHasDispatcherActions = function(plugin_name)
    local prefix = tostring(plugin_name or ""):lower():gsub("%-", "_"):gsub("%.", "_") .. "_"
    if prefix == "_" then return false end
    local definitions = type(bcGetDispatcherActionDefinitions) == "function"
        and bcGetDispatcherActionDefinitions() or {}
    for action_name, definition in pairs(definitions) do
        if type(action_name) == "string" and action_name:lower():sub(1, #prefix) == prefix
            and type(definition) == "table" and type(definition.event) == "string" then
            return true
        end
    end
    return false
end

local function bcMenuEntryLabel(entry, fallback)
    local label = type(entry) == "table" and entry.text or nil
    if type(entry) == "table" and type(entry.text_func) == "function" then
        local ok, value = pcall(entry.text_func)
        if ok and value ~= nil then label = value end
    elseif type(label) == "function" then
        local ok, value = pcall(label)
        if ok and value ~= nil then label = value end
    end
    return tostring(label or fallback or "Action")
end

local function bcMenuEntryEnabled(entry)
    if type(entry) ~= "table" then return false end
    if entry.enabled == false then return false end
    if type(entry.enabled_func) == "function" then
        local ok, enabled = pcall(entry.enabled_func)
        if ok and not enabled then return false end
    end
    return true
end

local function bcGetSubItems(widget, entry)
    if type(entry.sub_item_table) == "table" then return entry.sub_item_table end
    if type(entry.sub_item_table_func) == "function" then
        local ok, result = pcall(entry.sub_item_table_func, widget)
        if not ok or type(result) ~= "table" then
            ok, result = pcall(entry.sub_item_table_func)
        end
        if ok and type(result) == "table" then return result end
    end
    return nil
end

local function bcCloneMenuTree(value, depth, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local copy = {}
    seen[value] = copy
    depth = depth or 0
    for key, child in pairs(value) do
        if type(child) == "table" and depth < 5 then
            copy[key] = bcCloneMenuTree(child, depth + 1, seen)
        else
            copy[key] = child
        end
    end
    return copy
end

local function bcSeedPluginMenuGroup(entries, key, label)
    local group = entries[key]
    if type(group) ~= "table" then
        group = { text = label, sub_item_table = {} }
        entries[key] = group
    elseif type(group.sub_item_table) ~= "table" and type(group.sub_item_table_func) ~= "function" then
        group.sub_item_table = {}
    end
end

local function bcSnapshotMenuTree(entries, depth, snapshot, seen)
    if type(entries) ~= "table" or depth > 5 then return end
    seen = seen or {}
    snapshot = snapshot or {}
    if seen[entries] then return snapshot end
    seen[entries] = true
    local siblings = {}
    snapshot[entries] = siblings
    for _, entry in pairs(entries) do
        if type(entry) == "table" then
            siblings[entry] = true
            if type(entry.sub_item_table) == "table" then
                bcSnapshotMenuTree(entry.sub_item_table, depth + 1, snapshot, seen)
            end
        end
    end
    return snapshot
end

local function bcBuildPluginMenuEntries(ui, only_widget)
    local menu = type(ui) == "table" and ui.menu or nil
    local base = nil
    if type(menu) == "table" and type(menu.getDefaultMenuButtons) == "function" then
        local ok, result = pcall(menu.getDefaultMenuButtons, menu)
        if ok and type(result) == "table" then base = result end
    end
    if type(base) ~= "table" and type(menu) == "table" and type(menu.menu_items) == "table" then
        base = menu.menu_items
    end
    local entries = bcCloneMenuTree(type(base) == "table" and base or {}, 0)

    -- A number of third-party plugins attach themselves to an existing parent
    -- menu (Network, More tools, Settings...) instead of adding a root item.
    -- Seed the common parent groups used by KOReader and popular plugins.
    for _, group in ipairs({
        { "network", "Network" }, { "more_tools", "More tools" },
        { "tools", "Tools" }, { "setting", "Settings" },
        { "search", "Search" }, { "navi", "Navigation" },
        { "typeset", "Typesetting" }, { "filemanager_settings", "File browser settings" },
    }) do
        bcSeedPluginMenuGroup(entries, group[1], group[2])
    end

    -- Snapshot the original tree before invoking addToMainMenu. Comparing new
    -- item identities lets us discover plugins whose menu item has a generic
    -- label or is inserted inside an existing tab instead of at the root.
    local snapshot = bcSnapshotMenuTree(entries, 0)
    local widgets, seen_widgets = {}, {}
    local function add_widget(widget)
        if type(widget) == "table" and type(widget.addToMainMenu) == "function" and not seen_widgets[widget] then
            seen_widgets[widget] = true
            widgets[#widgets + 1] = widget
        end
    end
    if type(only_widget) == "table" then
        add_widget(only_widget)
    else
        for _, widget in ipairs(menu and menu.registered_widgets or {}) do add_widget(widget) end
        if type(ui) == "table" then
            for _, widget in ipairs(ui) do add_widget(widget) end
        end
    end
    for _, widget in ipairs(widgets) do
        pcall(widget.addToMainMenu, widget, entries)
    end
    return entries, snapshot
end

local function bcFindAddedPluginMenuTarget(entries, snapshot)
    if type(entries) ~= "table" then return nil end
    local best, nodes, visited = nil, 0, {}
    local function walk(table_value, root_key, path, depth)
        if type(table_value) ~= "table" or depth > 4 or visited[table_value] then return end
        visited[table_value] = true
        local old_siblings = snapshot and snapshot[table_value] or nil
        local keys = {}
        for key in pairs(table_value) do
            if type(key) == "string" or type(key) == "number" then keys[#keys + 1] = key end
        end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for _, key in ipairs(keys) do
            nodes = nodes + 1
            if nodes > 420 then return end
            local entry = table_value[key]
            if type(entry) == "table" and bcMenuEntryEnabled(entry) then
                local current_path = path == "" and tostring(key) or path .. "." .. tostring(key)
                if not old_siblings or not old_siblings[entry] then
                    local candidate = {
                        key = tostring(root_key or key),
                        path = current_path == tostring(root_key or key) and ""
                            or current_path:sub(#tostring(root_key or key) + 2),
                        entry = entry, item_label = bcMenuEntryLabel(entry, key),
                        score = 100 - depth * 10 + ((type(entry.callback) == "function") and 3 or 0),
                        depth = depth,
                    }
                    if not best or candidate.score > best.score then best = candidate end
                end
                if type(entry.sub_item_table) == "table" then
                    local next_root = root_key or key
                    walk(entry.sub_item_table, next_root, current_path, depth + 1)
                end
            end
        end
    end
    walk(entries, nil, "", 0)
    return best
end

local function bcPluginNameKey(value)
    return bcSearchNormalize(value):gsub("[%s%p_]+", "")
end

local function bcFindPluginMenuTarget(entries, plugin_name, plugin_label)
    if type(entries) ~= "table" then return nil end
    local wanted_name = bcPluginNameKey(plugin_name)
    local wanted_label = bcPluginNameKey(plugin_label)
    local best = nil
    local visited, nodes = {}, 0

    local function walk(table_value, root_key, path, depth)
        if type(table_value) ~= "table" or depth > 4 or visited[table_value] then return end
        visited[table_value] = true
        local keys = {}
        for key in pairs(table_value) do
            if type(key) == "string" or type(key) == "number" then keys[#keys + 1] = key end
        end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for _, key in ipairs(keys) do
            nodes = nodes + 1
            if nodes > 420 then return end
            local entry = table_value[key]
            if type(entry) == "table" and bcMenuEntryEnabled(entry) then
                local label = bcMenuEntryLabel(entry, key)
                local key_norm = bcPluginNameKey(key)
                local label_norm = bcPluginNameKey(label)
                local score = 0
                if wanted_name ~= "" and key_norm == wanted_name then score = score + 140 end
                if wanted_label ~= "" and label_norm == wanted_label then score = score + 160 end
                if wanted_name ~= "" and label_norm:find(wanted_name, 1, true) then score = score + 75 end
                if wanted_label ~= "" and label_norm:find(wanted_label, 1, true) then score = score + 90 end
                if score > 0 then
                    local current_path = path == "" and "" or path .. "."
                    current_path = current_path .. tostring(key)
                    local candidate = {
                        key = tostring(root_key or key),
                        path = current_path == tostring(root_key or key) and ""
                            or current_path:sub(#tostring(root_key or key) + 2),
                        entry = entry, item_label = label, score = score,
                        depth = depth,
                    }
                    if not best or candidate.score > best.score
                        or (candidate.score == best.score and candidate.depth < best.depth) then
                        best = candidate
                    end
                end
                -- Only traverse static submenus here. Dynamic catalogue/source
                -- lists are resolved lazily when the user opens that submenu.
                if type(entry.sub_item_table) == "table" then
                    local next_root = root_key or key
                    local next_path = path
                    if root_key == nil then
                        next_path = tostring(key)
                    else
                        next_path = tostring(path) .. "." .. tostring(key)
                    end
                    walk(entry.sub_item_table, next_root, next_path, depth + 1)
                end
            end
        end
    end

    walk(entries, nil, "", 0)
    return best
end

local function bcFindPluginOpenMethod(widget)
    if type(widget) ~= "table" then return nil end
    for _, method in ipairs({ "onShow", "show", "open", "launch", "onOpen" }) do
        if type(widget[method]) == "function" then return method end
    end
    return nil
end

local function bcFindPluginDispatcherAction(plugin_name)
    local prefix = tostring(plugin_name or ""):lower():gsub("%-", "_"):gsub("%.", "_") .. "_"
    if prefix == "_" then return nil end
    local definitions = type(bcGetDispatcherActionDefinitions) == "function"
        and bcGetDispatcherActionDefinitions() or {}
    local candidates = {}
    for action_name, definition in pairs(definitions) do
        if type(action_name) == "string" and action_name:lower():sub(1, #prefix) == prefix
            and type(definition) == "table" and type(definition.event) == "string"
            and definition.event ~= "" and definition.condition ~= false then
            candidates[#candidates + 1] = action_name
        end
    end
    table.sort(candidates, function(a, b)
        local al, bl = a:lower(), b:lower()
        local a_open = al:find("open", 1, true) or al:find("show", 1, true) or al:find("launch", 1, true)
        local b_open = bl:find("open", 1, true) or bl:find("show", 1, true) or bl:find("launch", 1, true)
        if not not a_open ~= not not b_open then return not not a_open end
        return al < bl
    end)
    return candidates[1]
end

function Hub:bcPluginMenuItems()
    local out = {}
    local active_plugins = bcActivePlugins()
    local native_actions = type(bcGetDispatcherActionDefinitions) == "function"
        and bcGetDispatcherActionDefinitions() or {}

    for _, spec in ipairs({
        { key = "exit", label_en = "Exit KOReader", label_vi = "Thoát KOReader", icon = "power" },
        { key = "restart", label_en = "Restart KOReader", label_vi = "Khởi động lại KOReader", icon = "refresh" },
    }) do
        local definition = native_actions[spec.key]
        local enabled = type(definition) == "table" and definition.category == "none"
            and type(definition.event) == "string" and definition.event ~= ""
            and definition.condition ~= false
        if enabled then
            out[#out + 1] = {
                plugin = "__koreader__", key = spec.key, path = "",
                label = self:bcText(spec.label_en, spec.label_vi),
                item_label = self:bcText(spec.label_en, spec.label_vi), icon = spec.icon,
            }
        end
    end

    local plugin_names = {}
    for plugin_name in pairs(active_plugins) do plugin_names[#plugin_names + 1] = plugin_name end
    table.sort(plugin_names, function(a, b) return bcLower(a) < bcLower(b) end)

    for _, plugin_name in ipairs(plugin_names) do
        if plugin_name ~= "readquest" then
            local plugin_meta = active_plugins[plugin_name]
            local fullname = plugin_meta and plugin_meta.fullname
            if type(fullname) ~= "string" or fullname == "" then fullname = plugin_name end
            fullname = tostring(fullname)

            local widget, ui = bcResolvePluginWidget(self, plugin_name)
            local target = nil
            if type(ui) == "table" and type(widget) == "table" then
                local plugin_entries, baseline = bcBuildPluginMenuEntries(ui, widget)
                target = bcFindPluginMenuTarget(plugin_entries, plugin_name, fullname)
                if not target then target = bcFindAddedPluginMenuTarget(plugin_entries, baseline) end
            end

            local item = {
                plugin = plugin_name, key = "__plugin_root__", path = "",
                label = fullname, item_label = fullname, plugin_label = fullname,
                icon = "plugin_manager",
            }
            if target then
                item.key = target.key
                item.path = target.path
                item.item_label = target.item_label
            else
                local method = bcFindPluginOpenMethod(widget)
                local action = not method and bcFindPluginDispatcherAction(plugin_name) or nil
                if method then
                    item.key = "__plugin_method__"
                    item.path = method
                    item.item_label = fullname
                elseif action then
                    item.key = action
                    item.path = ""
                    item.item_label = fullname
                end
            end
            -- Keep every enabled plugin in the picker even when it is only
            -- available in ReaderUI, exposes a submenu-only entry, or does not
            -- provide a generic opener in this specific host. The launcher can
            -- resolve it again at tap time and report a precise availability
            -- message only when no live entry point exists.
            out[#out + 1] = item
        end
    end

    table.sort(out, function(a, b)
        local ap = tostring(a.plugin_label or a.plugin or "")
        local bp = tostring(b.plugin_label or b.plugin or "")
        if ap == bp then return bcLower(a.label) < bcLower(b.label) end
        return bcLower(ap) < bcLower(bp)
    end)
    return out
end

function Hub:bcPickNavigationIcon(callback)
    self.bc_nav_icon_callback = callback
    self:bcPopup("nav_icon")
end

function Hub:bcAddPluginShortcut(plugin_name, item_key, label, icon, item_path)
    local bc = self:bcState()
    local list = bc.nav_plugins or {}
    for _, item in ipairs(list) do
        if item.plugin == plugin_name and item.key == item_key and tostring(item.path or "") == tostring(item_path or "") then
            self:bcNotify(self:bcText("This plugin action is already in the navigation bar.", "Lối tắt plugin này đã có trên thanh điều hướng."))
            return false
        end
    end
    list[#list + 1] = {
        plugin = tostring(plugin_name), key = tostring(item_key), path = tostring(item_path or ""),
        label = tostring(label or item_key), icon = Icons.has(icon) and icon or "book",
    }
    bc.nav_plugins = list
    self.plugin.dirty = true
    self.plugin:save()
    self:refresh("ui")
    return true
end

function Hub:bcBeginPluginShortcutHandoff()
    local before = {}
    local stack = UIManager._window_stack
    if type(stack) == "table" then
        for _, window in ipairs(stack) do
            if window and window.widget then before[window.widget] = true end
        end
    end
    self._rq_shortcut_stack_before = before
    self._rq_shortcut_launch_active = true
    self._rq_shortcut_restore_count = 0
    -- Do not leave the recovery flag armed indefinitely if a plugin simply
    -- reports a message and does not open another screen.
    UIManager:scheduleIn(2.5, function()
        self._rq_shortcut_launch_active = nil
        self._rq_shortcut_stack_before = nil
        self._rq_shortcut_restore_pending = nil
    end)
end

function Hub:bcRunPluginShortcut(item)
    if item.plugin == "__koreader__" then
        local definitions = type(bcGetDispatcherActionDefinitions) == "function"
            and bcGetDispatcherActionDefinitions() or {}
        local definition = definitions[item.key]
        if type(definition) ~= "table" or definition.category ~= "none" or type(definition.event) ~= "string" then
            self:bcNotify(self:bcText("This KOReader action is not available.", "Thao tác KOReader này hiện không khả dụng."))
            return
        end
        local action = tostring(item.key or "")
        if action == "restart" then
            self:confirmKOReaderRestart(self:bcText(
                "Are you sure you want to restart KOReader now?",
                "Bạn có chắc chắn muốn khởi động lại KOReader ngay bây giờ không?"))
            return
        end
        -- Exit terminates the KOReader session, so close ReadQuest first.
        self:close()
        UIManager:scheduleIn(0.08, function()
            local native = action == "restart" and UIManager.restartKOReader
                or (action == "exit" and UIManager.quit or nil)
            local native_err
            if type(native) == "function" then
                local native_ok
                if action == "exit" then
                    native_ok, native_err = pcall(native, UIManager, 0)
                else
                    native_ok, native_err = pcall(native, UIManager)
                end
                if native_ok then return end
                -- Fall through to Dispatcher if this KOReader build exposes
                -- the method but cannot use it on the current platform.
            end
            local ok, result = pcall(Dispatcher.execute, Dispatcher, { [action] = true })
            if not ok or result == false then
                local event_ok, event_err = pcall(function()
                    UIManager:broadcastEvent(Event:new(definition.event, definition.arg))
                end)
                if not event_ok then
                    self:bcNotify("KOReader: " .. tostring(event_err or native_err))
                end
            end
        end)
        return
    end

    local active_plugins, loader = bcActivePlugins()
    local plugin_name = tostring(item.plugin or "")
    if not active_plugins[plugin_name] then
        self:bcNotify(self:bcText("This plugin is no longer active.", "Plugin này hiện không còn hoạt động."))
        return
    end

    local widget, widget_ui = bcResolvePluginWidget(self, plugin_name, loader)
    local definitions = type(bcGetDispatcherActionDefinitions) == "function"
        and bcGetDispatcherActionDefinitions() or {}
    local action_name = tostring(item.key or "")
    local dispatcher_definition = definitions[action_name]
    local dispatcher_prefix = plugin_name:lower():gsub("%-", "_"):gsub("%.", "_") .. "_"
    local function run_plugin_dispatcher(action, definition)
        self:bcBeginPluginShortcutHandoff()
        UIManager:nextTick(function()
            local ok, result = pcall(Dispatcher.execute, Dispatcher, { [action] = true })
            if not ok or result == false then
                local event_ok, err = pcall(function()
                    UIManager:broadcastEvent(Event:new(definition.event, definition.arg))
                end)
                if not event_ok then self:bcNotify("Plugin: " .. tostring(err)) end
            end
        end)
    end
    if type(dispatcher_definition) == "table" and type(dispatcher_definition.event) == "string"
        and dispatcher_definition.event ~= "" and dispatcher_definition.condition ~= false
        and action_name:lower():sub(1, #dispatcher_prefix) == dispatcher_prefix then
        run_plugin_dispatcher(action_name, dispatcher_definition)
        return
    end

    if not widget then
        -- A plugin may have registered Dispatcher actions even when its UI
        -- module is not instantiated in this host (e.g. Reader-only plugins).
        local action = item.key == "__plugin_root__" and bcFindPluginDispatcherAction(plugin_name) or nil
        local definition = action and definitions[action] or nil
        if type(definition) == "table" then
            run_plugin_dispatcher(action, definition)
            return
        end
        self:bcNotify(self:bcText(
            "This plugin is enabled, but KOReader has not loaded it in the current screen. Open its KOReader menu once, or use it in the screen where it is available.",
            "Plugin đã được bật nhưng KOReader chưa nạp nó trong màn hình hiện tại. Hãy mở menu KOReader của plugin một lần hoặc dùng plugin ở giao diện mà nó hỗ trợ."))
        return
    end

    if item.key == "__plugin_method__" then
        local method = tostring(item.path or "")
        if method ~= "" and type(widget[method]) == "function" then
            self:bcBeginPluginShortcutHandoff()
            UIManager:nextTick(function()
                local ok, err = pcall(widget[method], widget)
                if not ok then self:bcNotify("Plugin: " .. tostring(err)) end
            end)
            return
        end
    end

    -- Dispatcher actions were tried above, before requiring a live widget.
    local entries = type(widget_ui) == "table" and bcBuildPluginMenuEntries(widget_ui) or {}
    local root_key = tostring(item.key or "")
    local entry = nil
    if root_key == "__plugin_root__" then
        local target = bcFindPluginMenuTarget(entries, plugin_name,
            item.plugin_label or item.label or plugin_name)
        if target then
            root_key = target.key
            item.path = target.path
        end
    end
    if root_key ~= "__plugin_root__" and root_key ~= "__plugin_method__" then
        entry = entries[root_key] or entries[tonumber(root_key)]
        if type(entry) == "table" and tostring(item.path or "") ~= "" then
            for segment in tostring(item.path):gmatch("[^%.]+") do
                local children = bcGetSubItems(widget, entry)
                local child_key = tonumber(segment) or segment
                entry = type(children) == "table" and children[child_key] or nil
                if type(entry) ~= "table" then break end
            end
        end
    end

    -- Many KOReader plugin callbacks accept the TouchMenu instance and call
    -- onClose()/updateItems() on it. Shortcuts do not display KOReader's menu,
    -- so provide the small compatible surface those callbacks commonly use.
    local menu_stub = {
        item_table = entries,
        page = 1,
        item_table_stack = {},
        closeMenu = function() end,
        onClose = function() end,
        onTapCloseMenu = function() end,
        updateItems = function() end,
    }
    local function show_plugin_submenu(submenu_entry, title, depth)
        depth = tonumber(depth) or 0
        if depth > 4 then
            self:bcNotify(self:bcText("This plugin menu is nested too deeply.", "Menu plugin này có quá nhiều cấp lồng nhau."))
            return
        end
        local children = bcGetSubItems(widget, submenu_entry)
        if type(children) ~= "table" then
            self:bcNotify(self:bcText("This plugin has no menu items to open here.", "Plugin này không có mục menu để mở tại đây."))
            return
        end
        local child_keys = {}
        for key in pairs(children) do
            if type(key) == "string" or type(key) == "number" then child_keys[#child_keys + 1] = key end
        end
        table.sort(child_keys, function(a, b)
            if type(a) == "number" and type(b) == "number" then return a < b end
            return tostring(a) < tostring(b)
        end)
        local buttons = {}
        local dialog
        local dialog_closed = false
        local submenu_stub = {
            item_table = children,
            page = 1,
            item_table_stack = {},
            updateItems = function() end,
            onClose = function()
                if dialog and not dialog_closed then
                    dialog_closed = true
                    UIManager:close(dialog)
                end
            end,
        }
        submenu_stub.closeMenu = submenu_stub.onClose
        submenu_stub.onTapCloseMenu = submenu_stub.onClose
        local count = 0
        for _, child_key in ipairs(child_keys) do
            local child = children[child_key]
            if type(child) == "table" and bcMenuEntryEnabled(child) then
                count = count + 1
                if count > 48 then break end
                local child_label = bcMenuEntryLabel(child, child_key)
                local child_item = child
                buttons[#buttons + 1] = { {
                    text = child_label,
                    callback = function()
                        UIManager:nextTick(function()
                            if type(child_item.callback) == "function" then
                                self:bcBeginPluginShortcutHandoff()
                                local ok, err = pcall(child_item.callback, submenu_stub)
                                if not ok then
                                    submenu_stub:onClose()
                                    self:bcNotify("Plugin: " .. tostring(err))
                                elseif not child_item.keep_menu_open then
                                    submenu_stub:onClose()
                                end
                            elseif type(child_item.sub_item_table) == "table" or type(child_item.sub_item_table_func) == "function" then
                                submenu_stub:onClose()
                                show_plugin_submenu(child_item, child_label, depth + 1)
                            else
                                submenu_stub:onClose()
                                self:bcNotify(self:bcText("This menu item cannot be opened directly.", "Mục menu này không thể mở trực tiếp."))
                            end
                        end)
                    end,
                } }
            end
        end
        if #buttons == 0 then
            self:bcNotify(self:bcText("This plugin submenu has no available actions.", "Menu con của plugin không có thao tác khả dụng."))
            return
        end
        dialog = ButtonDialog:new{ title = title or plugin_name, buttons = buttons }
        UIManager:show(dialog)
    end

    if type(entry) == "table" and bcMenuEntryEnabled(entry) then
        if type(entry.callback) == "function" then
            local callback = entry.callback
            self:bcBeginPluginShortcutHandoff()
            UIManager:nextTick(function()
                local ok, err = pcall(callback, menu_stub)
                if not ok then self:bcNotify("Plugin: " .. tostring(err)) end
            end)
        elseif type(entry.sub_item_table) == "table" or type(entry.sub_item_table_func) == "function" then
            show_plugin_submenu(entry, bcMenuEntryLabel(entry, item.label or plugin_name), 0)
        else
            self:bcNotify(self:bcText(
                "This plugin does not expose an openable menu item in the current KOReader screen.",
                "Plugin này không cung cấp mục menu có thể mở trong giao diện KOReader hiện tại."))
        end
        return
    end

    -- Old saved shortcuts may point to the old __plugin_root__ placeholder.
    -- Re-resolve all new plugin menu entries before asking the user to recreate it.
    if root_key == "__plugin_root__" then
        local method = bcFindPluginOpenMethod(widget)
        if method then
            self:bcBeginPluginShortcutHandoff()
            UIManager:nextTick(function()
                local ok, err = pcall(widget[method], widget)
                if not ok then self:bcNotify("Plugin: " .. tostring(err)) end
            end)
            return
        end
        local action = bcFindPluginDispatcherAction(plugin_name)
        local definition = action and definitions[action] or nil
        if type(definition) == "table" then
            self:bcBeginPluginShortcutHandoff()
            UIManager:nextTick(function()
                local ok, result = pcall(Dispatcher.execute, Dispatcher, { [action] = true })
                if not ok or result == false then
                    pcall(function() UIManager:broadcastEvent(Event:new(definition.event, definition.arg)) end)
                end
            end)
            return
        end
    end

    self:bcNotify(self:bcText(
        "The plugin is active, but it does not expose a direct launch action in this KOReader screen. Its name is still available in the picker; use it from the plugin's own menu when its screen is required.",
        "Plugin đã bật nhưng không cung cấp thao tác mở trực tiếp trong giao diện KOReader này. Plugin vẫn hiện trong danh sách; hãy mở từ menu riêng của nó khi cần đúng màn hình hỗ trợ."))

end

function Hub:bcEditPluginShortcut(index)
    local bc = self:bcState()
    local item = bc.nav_plugins and bc.nav_plugins[index]
    if not item then return end
    local identity = table.concat({ tostring(item.plugin or ""), tostring(item.key or ""), tostring(item.path or "") }, "|")
    self:bcInput(self:bcText("Edit shortcut name", "Sửa tên lối tắt"), item.label or item.plugin, function(value)
        local label = tostring(value or ""):gsub("^[%s]+", ""):gsub("[%s]+$", "")
        if label == "" then
            self:bcNotify(self:bcText("The shortcut name cannot be empty.", "Tên lối tắt không được để trống."))
            return
        end
        local current = self:bcState().nav_plugins or {}
        for _, candidate in ipairs(current) do
            local current_identity = table.concat({ tostring(candidate.plugin or ""), tostring(candidate.key or ""), tostring(candidate.path or "") }, "|")
            if current_identity == identity then
                candidate.label = label
                self.plugin.dirty = true
                self.plugin:save()
                self:refresh("ui")
                return
            end
        end
        self:bcNotify(self:bcText("This shortcut no longer exists.", "Lối tắt này không còn tồn tại."))
        self:refresh("ui")
    end)
end

function Hub:bcEditPluginShortcutIcon(index)
    local bc = self:bcState()
    local item = bc.nav_plugins and bc.nav_plugins[index]
    if not item then return end
    local identity = table.concat({ tostring(item.plugin or ""), tostring(item.key or ""), tostring(item.path or "") }, "|")
    self:bcPickNavigationIcon(function(icon)
        local current = self:bcState().nav_plugins or {}
        for _, candidate in ipairs(current) do
            local current_identity = table.concat({ tostring(candidate.plugin or ""), tostring(candidate.key or ""), tostring(candidate.path or "") }, "|")
            if current_identity == identity then
                candidate.icon = icon
                self.plugin.dirty = true
                self.plugin:save()
                self:refresh("ui")
                return
            end
        end
        self:bcNotify(self:bcText("This shortcut no longer exists.", "Lối tắt này không còn tồn tại."))
        self:refresh("ui")
    end)
end

function Hub:bcEditQuickControlName(item)
    if type(item) ~= "table" then return end
    local identity = quickControlIdentity(item)
    self:bcInput(self:bcText("Edit shortcut name", "Sửa tên lối tắt"), item.label or item.plugin, function(value)
        local label = tostring(value or ""):gsub("^[%s]+", ""):gsub("[%s]+$", "")
        if label == "" then
            self:bcNotify(self:bcText("The shortcut name cannot be empty.", "Tên lối tắt không được để trống."))
            return
        end
        local chosen = self:getQuickControls()
        for _, current in ipairs(chosen) do
            if quickControlIdentity(current) == identity and type(current) == "table" then
                current.label = label
                self:saveQuickControls(chosen)
                self:refresh("ui")
                return
            end
        end
        self:bcNotify(self:bcText("This shortcut no longer exists.", "Lối tắt này không còn tồn tại."))
        self:refresh("ui")
    end)
end

function Hub:bcEditQuickControlIcon(item)
    if type(item) ~= "table" then return end
    local identity = quickControlIdentity(item)
    self:bcPickNavigationIcon(function(icon)
        local chosen = self:getQuickControls()
        local changed = false
        for _, current in ipairs(chosen) do
            if quickControlIdentity(current) == identity and type(current) == "table" then
                current.icon = icon
                changed = true
                break
            end
        end
        if changed then
            self:saveQuickControls(chosen)
            self:refresh("ui")
        end
    end)
end

function Canvas:confirmKOReaderRestart(prompt, cancel_note)
    local function restart_now()
        -- Close the Hub only after the user explicitly accepts. Let its
        -- close callback finish before invoking KOReader's native restart.
        self:close()
        UIManager:nextTick(function()
            local native = UIManager.restartKOReader
            if type(native) == "function" then
                local ok = pcall(native, UIManager)
                if ok then return end
            end
            local ok, result = pcall(Dispatcher.execute, Dispatcher, { restart = true })
            if not ok or result == false then
                local event_ok, event_err = pcall(function()
                    UIManager:broadcastEvent(Event:new("Restart"))
                end)
                if not event_ok then
                    local message = self:bcText("Could not restart KOReader: ", "Không thể khởi động lại KOReader: ")
                        .. tostring(event_err or result)
                    if type(self.bcNotify) == "function" then
                        self:bcNotify(message)
                    elseif self.plugin and type(self.plugin.isReadQuestUIEnabled) == "function"
                        and self.plugin:isReadQuestUIEnabled() then
                        showUXTransientMessage(message, 5)
                    else
                        UIManager:show(InfoMessage:new{ text = message, timeout = 5 })
                    end
                end
            end
        end)
    end
    if type(self.bcConfirm) == "function" then
        self:bcConfirm(prompt or self:bcText("Restart KOReader now?", "Bạn có muốn khởi động lại KOReader ngay bây giờ không?"),
            restart_now, function()
                if cancel_note and cancel_note ~= "" and type(self.bcNotify) == "function" then
                    self:bcNotify(cancel_note)
                end
            end,
            self:bcText("Restart now", "Khởi động lại ngay"), self:bcText("Not now", "Để sau"),
            self:bcText("Confirm restart", "Xác nhận khởi động lại"))
        return true
    end
    local restart_prompt = prompt or self:bcText("Restart KOReader now?", "Bạn có muốn khởi động lại KOReader ngay bây giờ không?")
    local cancel_label = self:bcText("Not now", "Để sau")
    if self.plugin and type(self.plugin.isReadQuestUIEnabled) == "function"
        and self.plugin:isReadQuestUIEnabled() then
        showUXConfirm(restart_prompt, restart_now, function()
            if cancel_note and cancel_note ~= "" then showUXTransientMessage(cancel_note, 3.5) end
        end, self:bcText("Restart now", "Khởi động lại ngay"), cancel_label,
            self:bcText("Confirm restart", "Xác nhận khởi động lại"))
        return true
    end
    UIManager:show(ConfirmBox:new{
        text = restart_prompt,
        ok_text = self:bcText("Restart now", "Khởi động lại ngay"),
        cancel_text = cancel_label,
        ok_callback = restart_now,
        cancel_callback = function()
            if cancel_note and cancel_note ~= "" and type(self.bcNotify) == "function" then self:bcNotify(cancel_note) end
        end,
    })
end

function Hub:bcConfirm(message, on_yes, on_no, yes_label, no_label, title)
    self.bc_confirm = {
        message = tostring(message or ""),
        on_yes = on_yes,
        on_no = on_no,
        yes_label = yes_label or self:bcText("Confirm", "Xác nhận"),
        no_label = no_label or self:bcText("Cancel", "Hủy"),
        title = title or self:bcText("Please confirm", "Vui lòng xác nhận"),
    }
    self:refresh("ui")
end

function Hub:drawUXConfirm()
    local modal = self.bc_confirm
    if not modal then return end
    local w = min(self.W - dp(28), dp(440))
    local pad = dp(14)
    local text_w = w - 2 * pad
    local message_h = min(dp(112), max(dp(40), Canvas.measurePara(modal.message, 13, text_w)))
    local h = dp(46) + message_h + dp(58)
    local x, y = floor((self.W - w) / 2), floor((self.H - h) / 2)

    -- A soft monochrome veil keeps the current ReadQuest screen recognizable;
    -- the modal itself follows the same white-card / ink-border language.
    self:fill(0, 0, self.W, self.H, "l")
    self:hit(0, 0, self.W, self.H, function()
        local current = self.bc_confirm
        self.bc_confirm = nil
        self:refresh("ui")
        if current and type(current.on_no) == "function" then
            UIManager:nextTick(function() pcall(current.on_no) end)
        end
    end)
    self:round(x, y, w, h, dp(14), "w")
    self:frame(x, y, w, h, dp(14), 2, "w", "k")
    self:hit(x, y, w, h, function() end)
    self:icon(x + pad, y + dp(10), dp(22), "info")
    self:text(x + pad + dp(30), y + dp(7), modal.title, 16,
        { bold = true, maxw = w - dp(60), boxh = dp(30) })
    self:fill(x + pad, y + dp(40), w - 2 * pad, 1, "m")
    self:para(x + pad, y + dp(49), text_w, modal.message, 13, { c = "k" })
    local button_y = y + h - dp(48)
    local gap = dp(8)
    local button_w = (w - 2 * pad - gap) / 2
    self:button(x + pad, button_y, button_w, dp(36), modal.no_label, function()
        local current = self.bc_confirm
        self.bc_confirm = nil
        self:refresh("ui")
        if current and type(current.on_no) == "function" then
            UIManager:nextTick(function() pcall(current.on_no) end)
        end
    end, { size = 12, style = "outline", r = dp(8) })
    self:button(x + pad + button_w + gap, button_y, button_w, dp(36), modal.yes_label, function()
        local current = self.bc_confirm
        self.bc_confirm = nil
        self:refresh("ui")
        if current and type(current.on_yes) == "function" then
            UIManager:nextTick(function()
                local ok, err = pcall(current.on_yes)
                if not ok and UIManager:isWidgetShown(self) then self:bcNotify(tostring(err)) end
            end)
        end
    end, { size = 12, bold = true, style = "solid", r = dp(8) })
end

function Hub:drawUXToast()
    local message = tostring(self.bc_toast or "")
    if message == "" then return end
    local w = min(self.W - dp(28), dp(470))
    local text_w = w - dp(54)
    local text_h = min(dp(72), max(dp(22), Canvas.measurePara(message, 12, text_w)))
    local h = max(dp(48), text_h + dp(18))
    local x, y = floor((self.W - w) / 2), max(dp(8), self.H - h - dp(72))
    self:round(x, y, w, h, dp(10), "w")
    self:frame(x, y, w, h, dp(10), 2, "w", "k")
    self:icon(x + dp(10), y + (h - dp(20)) / 2, dp(20), "info")
    self:para(x + dp(38), y + dp(7), text_w, message, 12, { c = "k" })
end

function Hub:bcNotify(message, timeout)
    self._bc_toast_token = (tonumber(self._bc_toast_token) or 0) + 1
    local token = self._bc_toast_token
    self.bc_toast = tostring(message or "")
    if UIManager:isWidgetShown(self) then
        self:refresh("ui")
    else
        showUXTransientMessage(self.bc_toast, timeout or 3.8)
        self.bc_toast = nil
        return
    end
    UIManager:scheduleIn(tonumber(timeout) or 3.8, function()
        if self._bc_toast_token == token then
            self.bc_toast = nil
            if UIManager:isWidgetShown(self) then self:refresh("ui") end
        end
    end)
end

-- KOReader has no cross-platform filesystem notification API. Check the
-- library signature only while Book Collection is visible. A two-minute
-- directory cadence avoids periodic blocking walks on large SD cards; the
-- Statistics file is still checked every minute and manual refresh is immediate.

function Hub:updateHomeHeaderClock()
    local items = self._rq_home_clock_items
    local fullscreen_items = self._rq_home_fullscreen_status_items
    if type(items) ~= "table" and type(fullscreen_items) ~= "table" then return false end
    local dirty_rects = {}
    local function update(item, value)
        if not item or value == nil then return end
        local x, y = item.origin_x or item.x or 0, item.origin_y or item.y or 0
        local opts = item.opts or {}
        local w = tonumber(opts.boxw) or dp(70)
        local h = tonumber(opts.boxh) or dp(30)
        if self:updateTextItem(item, value) then
            dirty_rects[#dirty_rects + 1] = Geom:new{
                x = max(0, floor(x - dp(2))), y = max(0, floor(y - dp(2))),
                w = min(self.W, floor(w + dp(4))), h = floor(h + dp(4)),
            }
        end
    end
    local status_time, status_date, battery_percent = getQuickStatus()
    if type(items) == "table" then
        update(items.time, status_time)
        update(items.date, status_date)
        update(items.battery, battery_percent)
    end
    if type(fullscreen_items) == "table" then
        update(fullscreen_items.time, status_time)
        update(fullscreen_items.battery, battery_percent or "--%")
    end
    for _, rect in ipairs(dirty_rects) do
        UIManager:setDirty(self, "ui", rect)
    end
    return #dirty_rects > 0
end

function Hub:bcScheduleAutoSync()
    if self.bc_auto_sync_timer or self.screen ~= "book_collection" then return end
    if self.bc_clock_minute == nil then self.bc_clock_minute = math.floor(os.time() / 60) end
    local timer
    timer = function()
        self.bc_auto_sync_timer = nil
        if self.screen ~= "book_collection" then return end
        -- A Hub can remain in the widget stack underneath another plugin. Do
        -- not traverse the library while the dashboard is not actually shown.
        if type(UIManager.isWidgetShown) == "function" then
            local shown_ok, shown = pcall(UIManager.isWidgetShown, UIManager, self)
            if shown_ok and not shown then
                -- The Hub may be underneath another home/plugin widget. Keep
                -- the watcher alive at its normal one-minute cadence, but do
                -- not scan the library or repaint a hidden dashboard.
                self:bcScheduleAutoSync()
                return
            end
        end
        local changed_ok, changed = pcall(function()
            -- Statistics file checks are cheap and stay at the one-minute
            -- cadence. A recursive directory fingerprint is more expensive;
            -- run it every second tick to avoid periodic UI stalls on large SD cards.
            local stats_changed = self.plugin:bookCollectionStatisticsChanged()
            local minute = math.floor(os.time() / 60)
            local files_changed = (minute % 2 == 0)
                and self.plugin:bookCollectionFilesystemChanged(true) or false
            return files_changed or stats_changed
        end)
        local should_refresh = false
        if changed_ok and changed then
            -- DocSettings/statistics may have changed while a book was open.
            -- Drop cached values before rebuilding records and filter lists.
            self.plugin._rq_doc_progress_cache = nil
            local scan_ok = false
            local result
            local scan_call_ok
            scan_call_ok, scan_ok, result = pcall(function()
                return self.plugin:scanBookCollection(true)
            end)
            if scan_call_ok and scan_ok then
                -- scanBookCollection queues only newly discovered covers in the
                -- CoverBrowser background worker; don't launch a second full scan.
            elseif scan_call_ok and not scan_ok then
                self:bcState().last_scan_error = tostring(result)
            else
                self:bcState().last_scan_error = tostring(scan_ok)
            end
            should_refresh = true
        end
        -- Update only the clock/date text items once per minute. Rebuilding the
        -- complete Book Collection for a clock tick recreated every TextWidget
        -- and revisited the full screen tree for no user-visible data change.
        local current_minute = math.floor(os.time() / 60)
        if current_minute ~= self.bc_clock_minute then
            self.bc_clock_minute = current_minute
            self:updateHomeHeaderClock()
        end
        if should_refresh and self.screen == "book_collection" then self:refresh("ui") end
        -- Keep polling after successful scans too; the previous implementation
        -- stopped its watcher after the first detected add/remove operation.
        self:bcScheduleAutoSync()
    end
    self.bc_auto_sync_timer = timer
    -- Keep the inexpensive Statistics check on a one-minute cadence.
    UIManager:scheduleIn(60, timer)
end

function Hub:bcInput(title, initial, callback)
    if self.bc_input_open then return end
    local InputDialog = require("ui/widget/inputdialog")
    local dialog
    local finished = false
    self.bc_input_open = true

    local function finish(value, apply)
        if finished then return end
        finished = true
        self.bc_input_open = false
        if dialog and UIManager:isWidgetShown(dialog) then
            UIManager:close(dialog)
        end
        if apply then
            -- Do not rebuild/close the underlying dashboard while InputDialog is
            -- still unwinding its Enter/keyboard event handler.
            UIManager:nextTick(function()
                if not UIManager:isWidgetShown(self) then return end
                local ok, err = pcall(callback, tostring(value or ""))
                if not ok then
                    self:bcNotify(tostring(err))
                end
            end)
        end
    end

    local ok, result = pcall(function()
        dialog = InputDialog:new{
            title = title,
            input = tostring(initial or ""),
            input_type = "text",
            close_callback = function()
                -- Back/tap-outside may close InputDialog without using our buttons.
                -- Always release the guard so Search can be opened again safely.
                if not finished then
                    finished = true
                    self.bc_input_open = false
                end
            end,
            buttons = {
                {
                    { text = self:bcText("Cancel", "Hủy"), id = "close", callback = function()
                        finish(nil, false)
                    end },
                    { text = self:bcText("Save", "Lưu"), is_enter_default = true, callback = function()
                        local value = ""
                        local read_ok, read_value = pcall(dialog.getInputText, dialog)
                        if read_ok then value = read_value end
                        finish(value, read_ok)
                    end },
                },
            },
        }
        UIManager:show(dialog)
        if type(dialog.onShowKeyboard) == "function" then
            dialog:onShowKeyboard()
        end
    end)
    if not ok then
        self.bc_input_open = false
        if dialog and UIManager:isWidgetShown(dialog) then pcall(UIManager.close, UIManager, dialog) end
        self:bcNotify(tostring(result))
    end
end

function Hub:bcOpenSearch()
    local bc = self:bcState()
    self:bcInput(self:bcText("Search books", "Tìm sách"), self.bc_search or "", function(value)
        self.bc_search = tostring(value or "")
        self.page = 1
        self:refresh("ui")
    end)
end

function Hub:bcPopup(kind)
    self.bc_popup = kind
    self:refresh("ui")
end

function Hub:bcSelectPopup(value)
    local bc = self:bcState()
    local kind = self.bc_popup
    self.bc_popup = nil
    self.bc_popup_page = 1
    if kind == "nav_plugin" then
        local index = tonumber(value)
        local item = index and self.bc_nav_plugin_choices and self.bc_nav_plugin_choices[index] or nil
        self.bc_nav_plugin_choices = nil
        if item then
            self:bcAddPluginShortcut(item.plugin, item.key, item.label, item.icon, item.path)
        else
            self:refresh("ui")
        end
        return
    elseif kind == "gallery_menu" then
        local group, target = tostring(value or ""):match("^([^:]+):(.+)$")
        if group == "tab" then
            self.bc_tab = target
            if target == "collection" then
                self.bc_genre, self.bc_author, self.bc_series = nil, nil, nil
                self.bc_status, self.bc_custom_collection, self.bc_custom_folder, self.bc_search = nil, nil, nil, nil
            end
            self.page = 1
            self:refresh("ui")
        elseif group == "filter" then
            self:bcPopup(target)
        elseif group == "action" then
            if target == "search" then
                self:bcOpenSearch()
            elseif target == "sort" then
                self:bcPopup("sort")
            elseif target == "style" then
                self:bcPopup("home_style")
            elseif target == "clear" then
                self.bc_tab = "collection"
                self.bc_genre, self.bc_author, self.bc_series = nil, nil, nil
                self.bc_status, self.bc_custom_collection, self.bc_custom_folder, self.bc_search = nil, nil, nil, nil
                self.page = 1
                self:refresh("ui")
            end
        elseif group == "style" then
            self:bcSetHomeStyle(target)
        else
            self:refresh("ui")
        end
        return
    elseif kind == "home_style" then
        if value == "classic_grid" or value == "classic_list" then
            bc.view_mode = value == "classic_list" and "list" or "grid"
            self.plugin.dirty = true
            self.plugin:save()
            self:bcSetHomeStyle("classic")
        elseif value == "carousel" or value == "gallery" or value == "tree" or value == "showcase" or value == "bookshelf" or value == "focus" then
            self:bcSetHomeStyle(value)
        else
            self:refresh("ui")
        end
        return
    elseif kind == "quick_plugin" then
        local index = tonumber(value)
        local item = index and self.bc_quick_plugin_choices and self.bc_quick_plugin_choices[index] or nil
        self.bc_quick_plugin_choices = nil
        if item then
            local chosen = self:getQuickControls()
            local identity = quickControlIdentity(item)
            for _, current in ipairs(chosen) do
                if quickControlIdentity(current) == identity then
                    self:bcNotify(self:bcText("This shortcut is already in Quick controls.", "Lối tắt này đã có trong Điều khiển nhanh."))
                    self:refresh("ui")
                    return
                end
            end
            chosen[#chosen + 1] = copyQuickControl(item)
            self:saveQuickControls(chosen)
            self:refresh("ui")
        else
            self:refresh("ui")
        end
        return
    elseif kind == "sort" then
        bc.sort_by = value
        -- Carousel's large cover is indexed by the currently selected book.
        -- Reset that selection after a sort change so the new first result is
        -- shown immediately instead of retaining a book from the old order.
        if bc.home_style == "carousel" then
            self.bc_selected = nil
            self.bc_beta_index = 1
        end
    elseif kind == "status" then
        self.bc_status = value ~= "" and value or nil
    elseif kind == "author" then
        self.bc_author = value ~= "" and value or nil
    elseif kind == "series" then
        self.bc_series = value ~= "" and value or nil
    elseif kind == "genre" then
        self.bc_genre = value ~= "" and value or nil
    elseif kind == "custom_collection" then
        local folder_prefix = "\1RQ_FOLDER:"
        if type(value) == "string" and value:sub(1, #folder_prefix) == folder_prefix then
            self.bc_custom_collection = nil
            self.bc_custom_folder = value:sub(#folder_prefix + 1)
        else
            self.bc_custom_collection = value ~= "" and value or nil
            self.bc_custom_folder = nil
        end
    elseif kind == "home_folder" then
        bc.home_folder = type(value) == "string" and value or ""
        -- Do not stack the temporary folder filter on top of the saved Home
        -- scope; other filters (favorites, TBR, tags, status) remain composable.
        self.bc_custom_folder = nil
        self.bc_selected = nil
        self:bcResetCarouselSelection()
        self.plugin.dirty = true
        self.plugin:save()
    elseif kind == "nav_icon" then
        local callback = self.bc_nav_icon_callback
        self.bc_nav_icon_callback = nil
        if Icons.has(value) and type(callback) == "function" then
            local ok, err = pcall(callback, value)
            if not ok then
                self:bcNotify(self:bcText("Could not save this icon: ", "Không thể lưu biểu tượng: ") .. tostring(err))
            end
        end
        self:refresh("ui")
        return
    end
    self.page = 1
    self:refresh("ui")
end

function Hub:bcShowPopup()
    local kind = self.bc_popup
    if not kind then return end
    local bc = self:bcState()
    local choices, title = {}, ""
    if kind == "gallery_menu" then
        title = self:bcText("Library controls", "Điều khiển thư viện")
        choices = {
            { "tab:collection", self:bcText("All books", "Tất cả sách"), "pack_tab_books" },
            { "tab:favorites", self:bcText("Favorites", "Yêu thích"), "heart" },
            { "tab:tbr", "TBR", "pack_bookmark_outline" },
            { "tab:reading_again", self:bcText("Read Again", "Đọc lại"), "pack_tab_history" },
            { "tab:series", self:bcText("Series", "Bộ sách"), "pack_tab_series" },
            { "filter:genre", self:bcText("Tags & genres", "Thẻ & thể loại"), "pack_tab_tags" },
            { "filter:author", self:bcText("Authors", "Tác giả"), "pack_tab_authors" },
            { "filter:series", self:bcText("Filter by series", "Lọc theo bộ sách"), "pack_tab_series" },
            { "filter:status", self:bcText("Reading Status", "Trạng thái đọc"), "pack_settings_book_open_variant" },
            { "filter:custom_collection", self:bcText("Collections & folders", "Bộ sưu tập & thư mục"), "pack_tab_collections" },
            { "filter:home_folder", self:bcText("Home folder", "Thư mục Home"), "pack_settings_folder_home_outline" },
            { "action:search", self:bcText("Search books", "Tìm sách"), "pack_lookup_search" },
            { "action:sort", self:bcText("Sort books", "Sắp xếp sách"), "pack_settings_sort_variant" },
            { "action:style", self:bcText("Home appearance", "Giao diện thư viện"), "pack_settings_palette" },
            { "action:clear", self:bcText("Clear filters", "Xóa bộ lọc"), "pack_filter" },
        }
    elseif kind == "home_style" then
        title = self:bcText("Choose Home appearance", "Chọn giao diện thư viện")
        choices = {
            { "classic_grid", self:bcText("Classic · Grid", "Classic · Dạng lưới"), "pack_settings_view_grid_outline" },
            { "classic_list", self:bcText("Classic · List", "Classic · Dạng danh sách"), "pack_settings_view_list_outline" },
            { "carousel", self:bcText("Carousel Home", "Carousel Home"), "pack_reader_controls_coverflow" },
            { "gallery", self:bcText("Gallery Home", "Gallery Home"), "pack_library_shelves" },
            { "tree", self:bcText("Tree Home", "Tree Home"), "pack_settings_file_tree" },
            { "showcase", self:bcText("Details", "Details"), "book" },
            { "bookshelf", self:bcText("Bookshelf", "Bookshelf"), "pack_library_shelves" },
            { "focus", self:bcText("Focus Reading", "Đọc siêu tập trung"), "pack_book_open" },
        }
    elseif kind == "sort" then
        title = self:bcText("Sort books", "Sắp xếp sách")
        choices = {
            { "last_read", self:bcText("Last Read", "Đọc gần đây") },
            { "title", self:bcText("Title", "Tên sách") },
            { "author", self:bcText("Author", "Tác giả") },
            { "progress", self:bcText("Progress", "Tiến độ") },
            { "added", self:bcText("Date Added", "Ngày thêm") },
            { "newest", self:bcText("Newest Books", "Sách mới") },
        }
    elseif kind == "status" then
        title = self:bcText("Reading Status", "Trạng thái đọc")
        choices = {
            { "", self:bcText("All statuses", "Tất cả trạng thái") },
            { "currently_reading", self:bcText("Currently Reading", "Đang đọc") },
            { "paused", self:bcText("On hold", "Tạm dừng") },
            { "planned", self:bcText("Planned", "Dự định đọc") },
            { "finished", self:bcText("Finished", "Đã đọc xong") },
            { "unread", self:bcText("Unread", "Chưa đọc") },
            { "tbr", self:bcText("To Be Read", "Sắp đọc") },
            { "reading_again", self:bcText("Reading Again", "Đọc lại") },
            { "hidden", self:bcText("Hidden", "Đã ẩn") },
        }
    elseif kind == "author" then
        title = self:bcText("Authors", "Tác giả")
        choices = { { "", self:bcText("All Authors", "Tất cả tác giả") } }
        for _, v in ipairs(self.bc_authors or {}) do choices[#choices + 1] = { v, v } end
    elseif kind == "series" then
        title = self:bcText("Series", "Bộ sách")
        choices = { { "", self:bcText("All Series", "Tất cả bộ sách") } }
        for _, v in ipairs(self.bc_series_list or {}) do choices[#choices + 1] = { v, v } end
    elseif kind == "genre" then
        title = self:bcText("Tags & genres · pin up to 4", "Thẻ & thể loại · ghim tối đa 4")
        choices = { { "", self:bcText("All Genres", "Tất cả thể loại") } }
        for _, v in ipairs(self.bc_genres or {}) do choices[#choices + 1] = { v, v } end
    elseif kind == "membership" then
        title = self:bcText("Book collections", "Bộ sưu tập của cuốn sách")
        for name in pairs(bc.collections) do choices[#choices + 1] = { name, name } end
        table.sort(choices, function(a, b) return bcLower(a[2]) < bcLower(b[2]) end)
    elseif kind == "custom_collection" then
        title = self:bcText("My Collections & Folders", "Bộ sưu tập & thư mục")
        choices[1] = { "", self:bcText("All books", "Tất cả sách") }
        local names = {}
        for name in pairs(bc.collections) do names[#names + 1] = name end
        table.sort(names, function(a, b) return bcLower(a) < bcLower(b) end)
        for _, name in ipairs(names) do choices[#choices + 1] = { name, name } end
        local folder_paths = {}
        for folder_path, info in pairs(bc.library_folders or {}) do
            if type(info) == "table" and (tonumber(info.book_count) or 0) > 0 then
                folder_paths[#folder_paths + 1] = folder_path
            end
        end
        table.sort(folder_paths, function(a, b)
            local ia, ib = bc.library_folders[a] or {}, bc.library_folders[b] or {}
            return bcLower(ia.relative or ia.name or a) < bcLower(ib.relative or ib.name or b)
        end)
        for _, folder_path in ipairs(folder_paths) do
            local info = bc.library_folders[folder_path]
            local display_name = bc.library_folder_labels[folder_path] or info.relative or info.name or folder_path
            local count = tonumber(info.book_count) or 0
            local value = "\1RQ_FOLDER:" .. folder_path
            choices[#choices + 1] = { value, tostring(display_name) .. " (" .. tostring(count) .. ")" }
        end
    elseif kind == "home_folder" then
        title = self:bcText("Choose Home folder", "Chọn thư mục Home")
        choices[1] = { "", self:bcText("All folders", "Tất cả thư mục") }
        local folder_paths = {}
        for folder_path, info in pairs(bc.library_folders or {}) do
            if type(info) == "table" and (tonumber(info.book_count) or 0) > 0 then
                folder_paths[#folder_paths + 1] = folder_path
            end
        end
        table.sort(folder_paths, function(a, b)
            local ia, ib = bc.library_folders[a] or {}, bc.library_folders[b] or {}
            return bcLower(ia.relative or ia.name or a) < bcLower(ib.relative or ib.name or b)
        end)
        for _, folder_path in ipairs(folder_paths) do
            local info = bc.library_folders[folder_path]
            local display_name = bc.library_folder_labels[folder_path] or info.relative or info.name or folder_path
            local count = tonumber(info.book_count) or 0
            choices[#choices + 1] = { folder_path, tostring(display_name) .. " (" .. tostring(count) .. ")" }
        end
    elseif kind == "nav_plugin" then
        title = self:bcText("Add a shortcut", "Thêm lối tắt")
        self.bc_nav_plugin_choices = self:bcPluginMenuItems()
        for index, item in ipairs(self.bc_nav_plugin_choices) do
            choices[#choices + 1] = { tostring(index), item.plugin_label or item.label }
        end
    elseif kind == "quick_plugin" then
        title = self:bcText("Add a plugin to Quick controls", "Thêm plugin vào Điều khiển nhanh")
        self.bc_quick_plugin_choices = self:bcPluginMenuItems()
        for index, item in ipairs(self.bc_quick_plugin_choices) do
            choices[#choices + 1] = { tostring(index), item.plugin_label or item.label }
        end
    elseif kind == "nav_icon" then
        title = self:bcText("Choose an icon", "Chọn biểu tượng")
        local icon_choices = {
            { "wifi", "Wi-Fi" }, { "rotate", "Rotate" }, { "moon", "Night mode" },
            { "power", "Power" }, { "menu", "KOReader menu" }, { "bulb", "Brightness" },
            { "home", "Home" }, { "refresh", "Reload" }, { "search", "Search" },
            { "grid", "Grid" }, { "list", "List" }, { "dots", "More" },
            { "chevron", "Next" }, { "back", "Back" }, { "close", "Close" }, { "lock", "Lock" },
            { "localsend", "LocalSend" }, { "zlibrary", "Z-Library" },
            { "simpleui", "SimpleUI" }, { "syncthing", "Syncthing" },
            { "kosync", "KOReader Sync" }, { "calibre", "Calibre" },
            { "send_to_kindle", "Send to Kindle" }, { "opds", "OPDS catalog" },
            { "dictionary", "Dictionary" }, { "browser", "Browser" },
            { "translator", "Translator" }, { "assistant", "Assistant" },
            { "plugin_manager", "Plugin manager" },
            { "book", "Book" }, { "bookmark", "Bookmark" }, { "heart", "Favorite" },
            { "tag", "Tag" }, { "layers", "Collections" }, { "users", "Users" },
            { "calendar", "Calendar" }, { "clock", "Clock" }, { "gear", "Settings" },
            { "edit", "Edit" }, { "pen", "Pen" }, { "eye_off", "Hide" }, { "plus", "Add" },
            { "minus", "Remove" }, { "chart", "Statistics" }, { "chip", "Device" },
            { "building", "Library" }, { "star", "Star" }, { "trophy", "Trophy" },
            { "chest", "Chest" }, { "skull", "Boss" }, { "flame", "Streak" },
            { "planet", "Planet" }, { "feather", "Feather" }, { "monster1", "Monster" },
            { "monster2", "Monster 2" }, { "monster3", "Monster 3" },
            { "ach_first", "First achievement" }, { "ach_p100", "100 pages" },
            { "ach_p1000", "1,000 pages" }, { "ach_p5000", "5,000 pages" },
            { "ach_boss1", "First boss" }, { "ach_boss5", "5 bosses" },
            { "ach_boss20", "20 bosses" }, { "ach_streak3", "3-day streak" },
            { "ach_streak7", "7-day streak" }, { "ach_streak30", "30-day streak" },
            { "ach_night", "Night reader" }, { "ach_dawn", "Early reader" },
            { "rar_common", "Common" }, { "rar_rare", "Rare" },
            { "rar_epic", "Epic" }, { "rar_legend", "Legendary" },
            { "rank1", "Rank 1" }, { "rank2", "Rank 2" }, { "rank3", "Rank 3" },
            { "rank4", "Rank 4" }, { "rank5", "Rank 5" }, { "rank6", "Rank 6" },
            { "rank7", "Rank 7" }, { "rank8", "Rank 8" },
        }
        local icon_labels = {
            ["Wi-Fi"] = { vi="Wi-Fi", fr="Wi-Fi", ja="Wi-Fi", zh="Wi-Fi", ko="Wi-Fi" },
            ["Rotate"] = { vi="Xoay màn hình", fr="Rotation", ja="画面回転", zh="屏幕旋转", ko="화면 회전" },
            ["Night mode"] = { vi="Chế độ đêm", fr="Mode nuit", ja="夜間モード", zh="夜间模式", ko="야간 모드" },
            ["Power"] = { vi="Nguồn", fr="Alimentation", ja="電源", zh="电源", ko="전원" },
            ["KOReader menu"] = { vi="Menu KOReader", fr="Menu KOReader", ja="KOReaderメニュー", zh="KOReader 菜单", ko="KOReader 메뉴" },
            ["Brightness"] = { vi="Độ sáng", fr="Luminosité", ja="明るさ", zh="亮度", ko="밝기" },
            ["Home"] = { vi="Trang chủ", fr="Accueil", ja="ホーム", zh="主页", ko="홈" },
            ["Reload"] = { vi="Tải lại", fr="Actualiser", ja="再読み込み", zh="重新加载", ko="새로고침" },
            ["Search"] = { vi="Tìm kiếm", fr="Rechercher", ja="検索", zh="搜索", ko="검색" },
            ["Grid"] = { vi="Dạng lưới", fr="Grille", ja="グリッド", zh="网格", ko="격자" },
            ["List"] = { vi="Dạng danh sách", fr="Liste", ja="リスト", zh="列表", ko="목록" },
            ["More"] = { vi="Thêm", fr="Plus", ja="その他", zh="更多", ko="더 보기" },
            ["Next"] = { vi="Tiếp", fr="Suivant", ja="次へ", zh="下一步", ko="다음" },
            ["Back"] = { vi="Quay lại", fr="Retour", ja="戻る", zh="返回", ko="뒤로" },
            ["Close"] = { vi="Đóng", fr="Fermer", ja="閉じる", zh="关闭", ko="닫기" },
            ["Lock"] = { vi="Khóa", fr="Verrouiller", ja="ロック", zh="锁定", ko="잠금" },
            ["Send to Kindle"] = { vi="Gửi tới Kindle", fr="Envoyer vers Kindle", ja="Kindleに送信", zh="发送到 Kindle", ko="Kindle로 보내기" },
            ["OPDS catalog"] = { vi="Danh mục OPDS", fr="Catalogue OPDS", ja="OPDSカタログ", zh="OPDS 目录", ko="OPDS 카탈로그" },
            ["Dictionary"] = { vi="Từ điển", fr="Dictionnaire", ja="辞書", zh="词典", ko="사전" },
            ["Browser"] = { vi="Trình duyệt", fr="Navigateur", ja="ブラウザー", zh="浏览器", ko="브라우저" },
            ["Translator"] = { vi="Dịch thuật", fr="Traducteur", ja="翻訳", zh="翻译", ko="번역기" },
            ["Assistant"] = { vi="Trợ lý", fr="Assistant", ja="アシスタント", zh="助手", ko="도우미" },
            ["Plugin manager"] = { vi="Quản lý plugin", fr="Gestionnaire de plugins", ja="プラグイン管理", zh="插件管理器", ko="플러그인 관리자" },
            ["Book"] = { vi="Sách", fr="Livre", ja="本", zh="书籍", ko="도서" },
            ["Bookmark"] = { vi="Dấu trang", fr="Signet", ja="しおり", zh="书签", ko="책갈피" },
            ["Favorite"] = { vi="Yêu thích", fr="Favori", ja="お気に入り", zh="收藏", ko="즐겨찾기" },
            ["Tag"] = { vi="Thẻ", fr="Étiquette", ja="タグ", zh="标签", ko="태그" },
            ["Collections"] = { vi="Bộ sưu tập", fr="Collections", ja="コレクション", zh="收藏集", ko="컬렉션" },
            ["Users"] = { vi="Người dùng", fr="Utilisateurs", ja="ユーザー", zh="用户", ko="사용자" },
            ["Calendar"] = { vi="Lịch", fr="Calendrier", ja="カレンダー", zh="日历", ko="달력" },
            ["Clock"] = { vi="Đồng hồ", fr="Horloge", ja="時計", zh="时钟", ko="시계" },
            ["Settings"] = { vi="Cài đặt", fr="Paramètres", ja="設定", zh="设置", ko="설정" },
            ["Edit"] = { vi="Chỉnh sửa", fr="Modifier", ja="編集", zh="编辑", ko="편집" },
            ["Pen"] = { vi="Bút", fr="Stylo", ja="ペン", zh="笔", ko="펜" },
            ["Hide"] = { vi="Ẩn", fr="Masquer", ja="非表示", zh="隐藏", ko="숨기기" },
            ["Add"] = { vi="Thêm", fr="Ajouter", ja="追加", zh="添加", ko="추가" },
            ["Remove"] = { vi="Xóa", fr="Retirer", ja="削除", zh="移除", ko="제거" },
            ["Statistics"] = { vi="Thống kê", fr="Statistiques", ja="統計", zh="统计", ko="통계" },
            ["Device"] = { vi="Thiết bị", fr="Appareil", ja="端末", zh="设备", ko="기기" },
            ["Library"] = { vi="Thư viện", fr="Bibliothèque", ja="ライブラリ", zh="书库", ko="서재" },
            ["Star"] = { vi="Ngôi sao", fr="Étoile", ja="星", zh="星星", ko="별" },
            ["Trophy"] = { vi="Cúp", fr="Trophée", ja="トロフィー", zh="奖杯", ko="트로피" },
            ["Chest"] = { vi="Rương", fr="Coffre", ja="宝箱", zh="宝箱", ko="상자" },
            ["Boss"] = { vi="Trùm", fr="Boss", ja="ボス", zh="首领", ko="보스" },
            ["Streak"] = { vi="Chuỗi ngày", fr="Série", ja="連続記録", zh="连续记录", ko="연속 기록" },
            ["Planet"] = { vi="Hành tinh", fr="Planète", ja="惑星", zh="行星", ko="행성" },
            ["Feather"] = { vi="Lông vũ", fr="Plume", ja="羽根", zh="羽毛", ko="깃털" },
            ["Monster"] = { vi="Quái vật", fr="Monstre", ja="モンスター", zh="怪物", ko="몬스터" },
            ["Monster 2"] = { vi="Quái vật 2", fr="Monstre 2", ja="モンスター 2", zh="怪物 2", ko="몬스터 2" },
            ["Monster 3"] = { vi="Quái vật 3", fr="Monstre 3", ja="モンスター 3", zh="怪物 3", ko="몬스터 3" },
            ["First achievement"] = { vi="Danh hiệu đầu tiên", fr="Premier succès", ja="最初の実績", zh="首个成就", ko="첫 업적" },
            ["100 pages"] = { vi="100 trang", fr="100 pages", ja="100ページ", zh="100 页", ko="100페이지" },
            ["1,000 pages"] = { vi="1.000 trang", fr="1 000 pages", ja="1,000ページ", zh="1,000 页", ko="1,000페이지" },
            ["5,000 pages"] = { vi="5.000 trang", fr="5 000 pages", ja="5,000ページ", zh="5,000 页", ko="5,000페이지" },
            ["First boss"] = { vi="Trùm đầu tiên", fr="Premier boss", ja="最初のボス", zh="首个首领", ko="첫 보스" },
            ["5 bosses"] = { vi="5 trùm", fr="5 boss", ja="ボス5体", zh="5 个首领", ko="보스 5마리" },
            ["20 bosses"] = { vi="20 trùm", fr="20 boss", ja="ボス20体", zh="20 个首领", ko="보스 20마리" },
            ["3-day streak"] = { vi="Chuỗi 3 ngày", fr="Série de 3 jours", ja="3日連続", zh="连续 3 天", ko="3일 연속" },
            ["7-day streak"] = { vi="Chuỗi 7 ngày", fr="Série de 7 jours", ja="7日連続", zh="连续 7 天", ko="7일 연속" },
            ["30-day streak"] = { vi="Chuỗi 30 ngày", fr="Série de 30 jours", ja="30日連続", zh="连续 30 天", ko="30일 연속" },
            ["Night reader"] = { vi="Độc giả ban đêm", fr="Lecteur nocturne", ja="夜の読者", zh="夜间读者", ko="야간 독자" },
            ["Early reader"] = { vi="Độc giả buổi sớm", fr="Lecteur matinal", ja="早朝の読者", zh="清晨读者", ko="이른 아침 독자" },
            ["Common"] = { vi="Thường", fr="Commun", ja="コモン", zh="普通", ko="일반" },
            ["Rare"] = { vi="Hiếm", fr="Rare", ja="レア", zh="稀有", ko="희귀" },
            ["Epic"] = { vi="Sử thi", fr="Épique", ja="エピック", zh="史诗", ko="에픽" },
            ["Legendary"] = { vi="Huyền thoại", fr="Légendaire", ja="レジェンダリー", zh="传说", ko="전설" },
            ["Rank 1"] = { vi="Hạng 1", fr="Rang 1", ja="ランク 1", zh="等级 1", ko="랭크 1" },
            ["Rank 2"] = { vi="Hạng 2", fr="Rang 2", ja="ランク 2", zh="等级 2", ko="랭크 2" },
            ["Rank 3"] = { vi="Hạng 3", fr="Rang 3", ja="ランク 3", zh="等级 3", ko="랭크 3" },
            ["Rank 4"] = { vi="Hạng 4", fr="Rang 4", ja="ランク 4", zh="等级 4", ko="랭크 4" },
            ["Rank 5"] = { vi="Hạng 5", fr="Rang 5", ja="ランク 5", zh="等级 5", ko="랭크 5" },
            ["Rank 6"] = { vi="Hạng 6", fr="Rang 6", ja="ランク 6", zh="等级 6", ko="랭크 6" },
            ["Rank 7"] = { vi="Hạng 7", fr="Rang 7", ja="ランク 7", zh="等级 7", ko="랭크 7" },
            ["Rank 8"] = { vi="Hạng 8", fr="Rang 8", ja="ランク 8", zh="等级 8", ko="랭크 8" },
        }
        for _, spec in ipairs(icon_choices) do
            if Icons.has(spec[1]) then
                local labels = icon_labels[spec[2]]
                choices[#choices + 1] = { spec[1], labels and labels[self:lang()] or spec[2] }
            end
        end
        -- Add the bundled, license-attributed SVG vector pack. SVGs are rendered
        -- lazily and cached at display size, so opening the picker stays light.
        if type(Icons.packChoices) == "function" then
            for _, spec in ipairs(Icons.packChoices()) do
                choices[#choices + 1] = { spec[1], spec[2] }
            end
        end
    end
    if #choices == 0 then choices[1] = { "", self:bcText("No items", "Không có mục nào") } end

    -- Shared compact popup geometry: keep library filters, folders, sort and
    -- icon pickers visually consistent instead of letting the Gallery menu
    -- occupy almost the whole screen on portrait e-readers.
    local popup_w = min(self.W - dp(28), dp(400))
    local row_h = dp(39)
    local header_h, footer_h = dp(50), dp(44)
    -- Keep every row and both paging targets inside the current viewport. This
    -- also protects the last list row on compact landscape displays.
    local available_h = max(dp(150), self.H - dp(32))
    local max_rows = max(1, floor((available_h - header_h - footer_h) / row_h))
    local page = self.bc_popup_page or 1
    local pages = max(1, math.ceil(#choices / max_rows))
    page = clamp(page, 1, pages)
    self.bc_popup_page = page
    local first = (page - 1) * max_rows + 1
    local last = min(#choices, first + max_rows - 1)
    local row_count = last - first + 1
    local visible_footer_h = pages > 1 and footer_h or dp(8)
    local h = header_h + row_count * row_h + visible_footer_h
    local w = popup_w
    local x = floor((self.W - w) / 2)
    local y = max(dp(8), floor((self.H - h) / 2))
    local outer_pad = dp(6)

    self:fill(x - outer_pad, y - outer_pad, w + outer_pad * 2, h + outer_pad * 2, "w")
    self:frame(x - outer_pad, y - outer_pad, w + outer_pad * 2, h + outer_pad * 2, dp(12), 2, "w", "k")
    self:text(x + dp(10), y + dp(2), title, 17, { bold = true, boxh = dp(40), maxw = w - dp(62) })
    if kind == "membership" or kind == "custom_collection" then
        self:round(x + w - dp(38), y + dp(8), dp(28), dp(28), dp(7), "l")
        self:icon(x + w - dp(32), y + dp(13), dp(16), "plus")
    end
    -- Register the dim-background dismissal first; row and icon targets below
    -- take precedence because Canvas dispatches hits in reverse order.
    self:hit(0, 0, self.W, self.H, function() self.bc_popup = nil; self:refresh("ui") end)

    local function createCollection(assign_to_book)
        -- Keep the current collection popup underneath InputDialog; when the
        -- dialog closes, the user returns to the same list without reopening it.
        self:bcInput(self:bcText("New collection name", "Tên bộ sưu tập"), "", function(name)
            local ok, err = self.plugin:createBookCollection(name)
            if not ok then
                self:bcNotify(err or self:bcText("Collection name is invalid", "Tên bộ sưu tập không hợp lệ"))
            elseif assign_to_book and self.bc_selected then
                self.plugin:toggleBookCollectionMembership(self.bc_selected, name)
            elseif kind == "custom_collection" then
                self.bc_tab = "collection"
                self.bc_custom_collection = name
                self.bc_custom_folder = nil
                self.bc_genre, self.bc_author, self.bc_series = nil, nil, nil
                self.bc_status, self.bc_search = nil, nil
                self.bc_popup = nil
                self.page = 1
            end
            self.bc_popup_page = 1
            self:refresh("ui")
        end)
    end

    local function renameCollection(name)
        self:bcInput(self:bcText("Rename collection", "Đổi tên bộ sưu tập"), name, function(new_name)
            local ok, err = self.plugin:renameBookCollection(name, new_name)
            if not ok then
                self:bcNotify(err or self:bcText("Could not rename collection", "Không thể đổi tên bộ sưu tập"))
            elseif self.bc_custom_collection == name then
                self.bc_custom_collection = new_name
                self.bc_custom_folder = nil
            end
            self:refresh("ui")
        end)
    end

    local function renameFolderLabel(folder_path)
        local info = bc.library_folders and bc.library_folders[folder_path] or {}
        local current = (bc.library_folder_labels or {})[folder_path] or info.relative or info.name or folder_path
        self:bcInput(self:bcText("Rename display name (folder on device is unchanged)", "Đổi tên hiển thị (thư mục trên máy không đổi)"), current, function(new_name)
            local ok, err = self.plugin:renameBookCollectionFolderLabel(folder_path, new_name)
            if not ok then
                self:bcNotify(err or self:bcText("Could not rename folder label", "Không thể đổi tên hiển thị thư mục"))
            end
            self:refresh("ui")
        end)
    end

    local function deleteCollection(name)
        self:bcConfirm(self:bcText("Delete this collection? Books and original files will not be deleted.",
            "Xóa bộ sưu tập này? Sách và tệp gốc sẽ không bị xóa."), function()
            self.plugin:deleteBookCollection(name)
            if self.bc_custom_collection == name then self.bc_custom_collection = nil end
            self:refresh("ui")
        end, nil, self:bcText("Delete", "Xóa"), self:bcText("Cancel", "Hủy"),
            self:bcText("Delete collection", "Xóa bộ sưu tập"))
    end

    if kind == "membership" or kind == "custom_collection" then
        self:hit(x + w - dp(46), y + dp(3), dp(42), dp(40), function()
            createCollection(kind == "membership")
        end)
    end

    local function toggleMembership(name)
        if self.bc_selected then
            self.plugin:toggleBookCollectionMembership(self.bc_selected, name)
            -- Keep the picker open so several collections can be added/removed
            -- in one visit; the plus/minus artwork mirrors current membership.
            self:refresh("ui")
        end
    end

    local yy = y + header_h
    local row_hits = {}
    for i = first, last do
        local value, label = choices[i][1], choices[i][2]
        local row_icon = (kind == "gallery_menu" or kind == "home_style") and choices[i][3] or nil
        local row_y = yy
        local active_folder_prefix = "\1RQ_FOLDER:"
        local is_folder_choice = kind == "custom_collection" and type(value) == "string"
            and value:sub(1, #active_folder_prefix) == active_folder_prefix
        local folder_path_for_active = is_folder_choice and value:sub(#active_folder_prefix + 1) or nil
        local gallery_group, gallery_target
        if kind == "gallery_menu" then
            gallery_group, gallery_target = tostring(value or ""):match("^([^:]+):(.+)$")
        end
        local active = (kind == "gallery_menu" and gallery_group == "tab" and (self.bc_tab or "collection") == gallery_target)
            or (kind == "home_style" and value == "classic_grid" and (bc.home_style or "classic") == "classic" and bc.view_mode ~= "list")
            or (kind == "home_style" and value == "classic_list" and (bc.home_style or "classic") == "classic" and bc.view_mode == "list")
            or (kind == "home_style" and value == (bc.home_style or "classic") and value ~= "classic_grid" and value ~= "classic_list")
            or (kind == "sort" and bc.sort_by == value)
            or (kind == "status" and (self.bc_status or "") == value)
            or (kind == "author" and (self.bc_author or "") == value)
            or (kind == "series" and (self.bc_series or "") == value)
            or (kind == "genre" and (self.bc_genre or "") == value)
            or (kind == "custom_collection" and not is_folder_choice and (self.bc_custom_collection or "") == value)
            or (kind == "custom_collection" and is_folder_choice and self.bc_custom_folder == folder_path_for_active)
            or (kind == "home_folder" and (bc.home_folder or "") == value)
            or (kind == "membership" and value ~= "__create" and (bc.memberships[self.bc_selected] or {})[value] == true)
        if active then self:round(x + dp(4), row_y, w - dp(8), row_h - dp(2), dp(8), "l") end

        local folder_prefix = "\1RQ_FOLDER:"
        local folder_row = kind == "custom_collection" and type(value) == "string"
            and value:sub(1, #folder_prefix) == folder_prefix
        local folder_path = folder_row and value:sub(#folder_prefix + 1) or nil
        local special_collection_row = kind == "custom_collection" and value ~= "" and not folder_row
        local membership_row = kind == "membership"
        local genre_pin_row = kind == "genre" and value ~= ""
        local quick_tag_pinned = false
        if genre_pin_row then
            for _, pinned in ipairs(bc.quick_tags or {}) do
                if bcLower(pinned) == bcLower(value) then quick_tag_pinned = true break end
            end
            self:icon(x + w - dp(31), row_y + (row_h - dp(18)) / 2, dp(18), quick_tag_pinned and "bookmark" or "bookmark_outline")
        end
        local right_reserved = special_collection_row and dp(154)
            or membership_row and dp(118)
            or folder_row and dp(72)
            or (genre_pin_row and dp(48) or dp(14))
        if row_icon and Icons.has(row_icon) then
            self:icon(x + dp(12), row_y + (row_h - dp(20)) / 2, dp(20), row_icon)
        end
        if kind == "nav_icon" then self:icon(x + dp(12), row_y + (row_h - dp(20)) / 2, dp(20), value) end
        if folder_row then
            self:icon(x + dp(12), row_y + (row_h - dp(18)) / 2, dp(18), "pack_settings_folder_outline")
            self:icon(x + w - dp(47), row_y + (row_h - dp(16)) / 2, dp(16), "edit")
        elseif membership_row then
            local member_map = bc.memberships[self.bc_selected] or {}
            local is_member = member_map[value] == true
            self:icon(x + w - dp(28), row_y + (row_h - dp(16)) / 2, dp(16), is_member and "minus" or "plus")
            self:icon(x + w - dp(64), row_y + (row_h - dp(16)) / 2, dp(16), "edit")
            self:icon(x + w - dp(100), row_y + (row_h - dp(16)) / 2, dp(16), "trash")
        elseif special_collection_row then
            self:icon(x + w - dp(136), row_y + (row_h - dp(16)) / 2, dp(16), "pack_settings_folder_plus_outline")
            self:icon(x + w - dp(100), row_y + (row_h - dp(16)) / 2, dp(16), "edit")
            self:icon(x + w - dp(64), row_y + (row_h - dp(16)) / 2, dp(16), "trash")
        end
        local text_x = x + ((kind == "nav_icon" or folder_row or row_icon) and dp(44) or dp(14))
        self:text(text_x, row_y, label, 14, {
            boxh = row_h - dp(2), maxw = w - (text_x - x) - right_reserved,
            bold = active, c = active and "k" or "k",
        })
        self:line(x + dp(8), row_y + row_h - dp(1), x + w - dp(8), row_y + row_h - dp(1), 1, "l")

        local idx_value = value
        local row_hit_w = (membership_row or special_collection_row or folder_row or genre_pin_row) and (w - right_reserved) or w
        self:hit(x, row_y, row_hit_w, row_h, function()
            if kind == "membership" then
                toggleMembership(idx_value)
            elseif kind == "custom_collection" then
                local folder_prefix = "\1RQ_FOLDER:"
                self.bc_tab = "collection"
                if type(idx_value) == "string" and idx_value:sub(1, #folder_prefix) == folder_prefix then
                    self.bc_custom_folder = idx_value:sub(#folder_prefix + 1)
                    self.bc_custom_collection = nil
                else
                    self.bc_custom_collection = idx_value ~= "" and idx_value or nil
                    self.bc_custom_folder = nil
                end
                -- A collection/folder is a primary library scope, not an extra
                -- condition silently combined with previous filters.
                self.bc_genre, self.bc_author, self.bc_series = nil, nil, nil
                self.bc_status, self.bc_search = nil, nil
                self.bc_popup = nil
                self.page = 1
                self:refresh("ui")
            else
                self:bcSelectPopup(idx_value)
            end
        end)
        row_hits[#row_hits + 1] = { value = idx_value, y = row_y, special = special_collection_row,
            folder = folder_row, folder_path = folder_path, membership = membership_row, genre_pin = genre_pin_row }
        yy = yy + row_h
    end

    if pages > 1 then
        local pager_y = y + h - dp(39)
        self:button(x + dp(8), pager_y, dp(78), dp(32), self:bcText("Prev", "Trước"), function()
            self.bc_popup_page = max(1, page - 1); self:refresh("ui")
        end, { size = 12, style = page > 1 and "outline" or "disabled", r = dp(8) })
        self:text(x + dp(90), pager_y, page .. "/" .. pages, 12,
            { boxw = w - dp(180), boxh = dp(32), align = "center", c = "d" })
        self:button(x + w - dp(86), pager_y, dp(78), dp(32), self:bcText("Next", "Sau"), function()
            self.bc_popup_page = min(pages, page + 1); self:refresh("ui")
        end, { size = 12, style = page < pages and "outline" or "disabled", r = dp(8) })
    end

    -- Icon-only affordances for custom collection/folder management. Filesystem
    -- folder rows deliberately have no delete action; physical folders/books
    -- remain untouched and only their ReadQuest display label can be changed.
    for _, row in ipairs(row_hits) do
        if row.special then
            local name = row.value
            -- Match the drawn icons from left to right: manage books, rename,
            -- delete. Register the same action in each corresponding hit area.
            self:hit(x + w - dp(154), row.y, dp(36), row_h, function()
                self.bc_popup = nil
                self.bc_popup_page = 1
                self:bcStartAddBooks(name)
            end)
            self:hit(x + w - dp(118), row.y, dp(36), row_h, function() renameCollection(name) end)
            self:hit(x + w - dp(82), row.y, dp(36), row_h, function() deleteCollection(name) end)
        elseif row.folder then
            local folder_path = row.folder_path
            self:hit(x + w - dp(72), row.y, dp(68), row_h, function() renameFolderLabel(folder_path) end)
        elseif row.membership then
            local name = row.value
            -- Match the icon centers in the membership row (trash, edit, toggle).
            self:hit(x + w - dp(109), row.y, dp(36), row_h, function() deleteCollection(name) end)
            self:hit(x + w - dp(73), row.y, dp(36), row_h, function() renameCollection(name) end)
            self:hit(x + w - dp(37), row.y, dp(36), row_h, function() toggleMembership(name) end)
        elseif row.genre_pin then
            local tag = row.value
            self:hit(x + w - dp(48), row.y, dp(48), row_h, function() self:bcToggleQuickTag(tag) end)
        end
    end
end

local function isLegacyReadQuestSleepImagePath(path)
    local name = tostring(path or ""):match("([^/]+)$") or ""
    return name == "ReadQuest-Reader-Sleep.png"
        or name:match("^ReadQuest%-Reader%-Sleep%-%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d%-?%d*%.png$") ~= nil
end

function Hub:bcBuildRecords()
    local build_started_at = os.clock()
    local P, bc = self.plugin, self:bcState()
    local current_lang = self:lang()
    -- If a callback has changed state but has not flushed it yet, do not reuse
    -- records derived from the previous state snapshot.
    if P.dirty then P._rq_bc_records_cache = nil end
    local cached = P._rq_bc_records_cache
    if type(cached) == "table" and cached.bc == bc and cached.lang == current_lang
        and type(cached.keys) == "table" and type(cached.records) == "table"
        and type(cached.genres) == "table" then
        -- KOReader changes BookList's cache immediately when native status or
        -- Reset actions are used. Compare those tiny in-memory values before
        -- reusing our larger record snapshot, so external changes become visible
        -- on the next Home redraw without rescanning the filesystem.
        local changed_paths = {}
        if type(P.getKOReaderBookState) == "function" then
            for _, path in ipairs(cached.keys) do
                local old_record = cached.records[path] or {}
                local opened, native_status = P:getKOReaderBookState(path)
                if (opened ~= nil and opened ~= old_record._ko_book_opened)
                    or (native_status ~= nil and native_status ~= old_record._ko_book_status) then
                    changed_paths[#changed_paths + 1] = path
                end
            end
        end
        if #changed_paths > 0 then
            for _, path in ipairs(changed_paths) do
                if P._rq_doc_progress_cache then P._rq_doc_progress_cache[path] = nil end
                if P._rq_bc_metadata_cache then P._rq_bc_metadata_cache[path] = nil end
            end
            P._rq_bc_records_cache = nil
            P._rq_bc_render_indexes = nil
            self._rq_bc_filtered_cache = nil
            cached = nil
        else
            self.bc_genres, self.bc_authors, self.bc_series_list = cached.genre_list, cached.author_list, cached.series_list
            return cached.keys, cached.records, cached.genres
        end
    end
    local keys, records = {}, {}
    local removed_legacy_sleep_records = false
    for path in pairs(bc.books) do
        if isLegacyReadQuestSleepImagePath(path) then
            -- Old releases indexed their generated screensaver PNG as a book.
            -- Remove that synthetic record and every per-book classification
            -- so it cannot leak into TBR, Reading Again, favorites or collections.
            bc.books[path] = nil
            for _, index_name in ipairs({
                "favorites", "hidden", "reading_again", "tags", "series",
                "metadata_overrides", "memberships",
            }) do
                local index = bc[index_name]
                if type(index) == "table" then index[path] = nil end
            end
            local plan_state = P.state and P.state.reading_plan
            if type(plan_state) == "table" then
                if type(plan_state.tbr) == "table" then plan_state.tbr[path] = nil end
                if type(plan_state.plans) == "table" then plan_state.plans[path] = nil end
                if type(plan_state.history) == "table" then
                    for i = #plan_state.history, 1, -1 do
                        if type(plan_state.history[i]) == "table" and plan_state.history[i].book_key == path then
                            table.remove(plan_state.history, i)
                        end
                    end
                end
            end
            removed_legacy_sleep_records = true
        else
            keys[#keys + 1] = path
        end
    end
    if removed_legacy_sleep_records then
        P.dirty = true
        pcall(P.save, P)
    end
    if type(P.prepareBookCollectionRenderIndexes) == "function" and type(P._rq_bc_render_indexes) ~= "table" then
        P:prepareBookCollectionRenderIndexes()
    end
    table.sort(keys)
    local genres, authors, series = {}, {}, {}
    for _, path in ipairs(keys) do
        local record = P:getBookCollectionRecord(path, false)
        if record then
            records[path] = record
            local author = bcRecordAuthor(record, self:bcText("Unknown author", "Chưa rõ tác giả"))
            authors[author] = true
            if record.series ~= "" then series[record.series] = true end
            local function add_tag(tag)
                tag = tostring(tag or ""):gsub("^%s+", ""):gsub("%s+$", "")
                if tag ~= "" then genres[tag] = (genres[tag] or 0) + 1 end
            end
            for _, tag in ipairs(record.tags or {}) do add_tag(tag) end
            for tag in tostring(record.keywords or ""):gmatch("[^,;]+") do add_tag(tag) end
        end
    end
    if P._rq_ko_reset_markers_dirty then
        P._rq_ko_reset_markers_dirty = nil
        P.dirty = true
        local save_ok, save_err = pcall(P.save, P)
        if not save_ok and logger and logger.warn then
            pcall(logger.warn, "ReadQuest: could not persist KOReader reset markers", save_err)
        end
    end
    local genre_list, author_list, series_list = {}, {}, {}
    for tag in pairs(genres) do genre_list[#genre_list + 1] = tag end
    for author in pairs(authors) do author_list[#author_list + 1] = author end
    for name in pairs(series) do series_list[#series_list + 1] = name end
    table.sort(genre_list, function(a, b)
        if genres[a] ~= genres[b] then return genres[a] > genres[b] end
        return bcLower(a) < bcLower(b)
    end)
    table.sort(author_list); table.sort(series_list)
    self.bc_genres, self.bc_authors, self.bc_series_list = genre_list, author_list, series_list
    P._rq_bc_records_cache = {
        bc = bc, lang = current_lang, keys = keys, records = records, genres = genres,
        genre_list = genre_list, author_list = author_list, series_list = series_list,
    }
    local build_elapsed = os.clock() - build_started_at
    if build_elapsed >= 0.20 and logger and logger.warn then
        pcall(logger.warn, string.format("ReadQuest: Book Collection record build books=%d elapsed=%.0fms",
            #keys, build_elapsed * 1000))
    end
    return keys, records, genres
end

function Hub:bcFilteredRecords(keys, records, genres)
    local bc = self:bcState()
    local tab = self.bc_tab or "collection"
    local query = bcSearchNormalize(self.bc_search or "")
    local sort = bc.sort_by or "last_read"
    local signature = table.concat({
        tab, tostring(self.bc_status or ""), tostring(self.bc_genre or ""),
        tostring(self.bc_author or ""), tostring(self.bc_series or ""),
        tostring(self.bc_custom_collection or ""), tostring(self.bc_custom_folder or ""),
        tostring(bc.home_folder or ""), query, sort,
    }, "\30")
    local filtered_cache = self._rq_bc_filtered_cache
    if type(filtered_cache) == "table" and filtered_cache.records == records
        and filtered_cache.signature == signature then
        return filtered_cache.items
    end
    local out = {}
    for _, path in ipairs(keys) do
        local r = records[path]
        local show = r ~= nil and (self.bc_status == "hidden" and r.hidden or self.bc_status ~= "hidden" and not r.hidden)
        if r then
        if tab == "favorites" then show = show and r.favorite end
        if tab == "tbr" then show = show and r.tbr end
        if tab == "reading_again" then show = show and (r.status == "finished" or r.status == "reading_again") end
        if tab == "series" then show = show and r.series ~= "" end
        if self.bc_genre and self.bc_genre ~= "" then
            local hit = false
            for _, tag in ipairs(r.tags or {}) do if bcLower(tag) == bcLower(self.bc_genre) then hit = true end end
            for tag in tostring(r.keywords or ""):gmatch("[^,;]+") do
                if bcLower(tag:gsub("^%s+", ""):gsub("%s+$", "")) == bcLower(self.bc_genre) then hit = true end
            end
            show = show and hit
        end
        if self.bc_author and self.bc_author ~= "" then
            show = show and bcRecordAuthor(r, self:bcText("Unknown author", "Chưa rõ tác giả")) == self.bc_author
        end
        if self.bc_series and self.bc_series ~= "" then show = show and r.series == self.bc_series end
        if self.bc_status and self.bc_status ~= "" then
            local want = self.bc_status
            if want == "planned" then show = show and r.tbr
            elseif want == "tbr" then show = show and r.tbr
            elseif want == "currently_reading" then show = show and r.status == want
            elseif want == "paused" then show = show and r.status == "paused"
            elseif want == "finished" then show = show and (r.status == "finished" or r.status == "reading_again")
            elseif want == "unread" then show = show and r.status == want
            elseif want == "reading_again" then show = show and (r.status == "finished" or r.status == "reading_again") end
        end
        -- A configured Home folder is a persistent display scope. The full
        -- library index remains intact so Reader Passport metrics continue to
        -- include every supported book under KOReader's configured home_dir.
        show = show and bcIsWithinHomeFolder(path, bc.home_folder)
        if self.bc_custom_collection then
            show = show and bc.memberships[path] and bc.memberships[path][self.bc_custom_collection]
        elseif self.bc_custom_folder then
            local folder_prefix = self.bc_custom_folder:gsub("/+$", "") .. "/"
            show = show and type(path) == "string" and path:sub(1, #folder_prefix) == folder_prefix
        end
        if query ~= "" then
            local hay = bcSearchNormalize(r.title .. " " .. r.author .. " " .. r.series .. " " .. r.keywords .. " " .. table.concat(r.tags or {}, " "))
            show = show and hay:find(query, 1, true) ~= nil
        end
        -- The default All Books / Last Read view is a currently-reading
        -- discovery surface. Finished titles are automatically surfaced in
        -- the dedicated Reading Again tab instead of occupying recent slots.
        if tab == "collection" and sort == "last_read"
            and not self.bc_status and not self.bc_genre and not self.bc_author and not self.bc_series
            and not self.bc_custom_collection and not self.bc_custom_folder and query == ""
            and (r.finished == true or r.status == "finished" or r.status == "reading_again") then
            show = false
        end
        end -- r exists
        if show then out[#out + 1] = r end
    end
    table.sort(out, function(a, b)
        if sort == "title" then return bcLower(a.title) < bcLower(b.title) end
        if sort == "author" then return bcLower(a.author) < bcLower(b.author) end
        if sort == "progress" then return (a.progress or 0) > (b.progress or 0) end
        if sort == "added" then return tostring(a.added_date) > tostring(b.added_date) end
        if sort == "newest" then
            local a_added, b_added = tonumber(a.added_at) or 0, tonumber(b.added_at) or 0
            if a_added ~= b_added then return a_added > b_added end
            return bcLower(a.title) < bcLower(b.title)
        end
        return (a.last_read or 0) > (b.last_read or 0)
    end)
    self._rq_bc_filtered_cache = { records = records, signature = signature, items = out }
    return out
end

function Hub:bcOpenBook(path)
    if type(path) ~= "string" or path == "" then return end
    -- A rapid double tap must remain one open request, not two ReaderUI instances.
    if self._rq_open_book_pending then return false end

    -- Verify the file before showing feedback. A stale/deleted cover should
    -- never leave an "opening" mark behind on the e-ink framebuffer.
    local lfs_ok, lfs = pcall(require, "libs/libkoreader-lfs")
    if not lfs_ok or not lfs or type(lfs.attributes) ~= "function" then
        return self:_bcOpenBookNow(path)
    end
    local attr_ok, attr = pcall(lfs.attributes, path)
    if not attr_ok or type(attr) ~= "table" or attr.mode ~= "file" then
        return self:_bcOpenBookNow(path)
    end

    local rect = self._rq_book_cover_regions and self._rq_book_cover_regions[path]
    rect = rect or self._rq_last_tap_rect
    local shown_ok, is_shown = pcall(UIManager.isWidgetShown, UIManager, self)
    if not rect or not shown_ok or not is_shown then
        return self:_bcOpenBookNow(path, true)
    end

    self._rq_open_book_pending = true
    self._rq_open_book_pending_path = path
    local feedback_ok, feedback = pcall(function()
        local widget = BookOpeningFeedback:new{ cover_rect = rect }
        UIManager:show(widget, "ui", widget.refresh_region)
        return widget
    end)
    if not feedback_ok or not feedback then
        self._rq_open_book_pending = nil
        self._rq_open_book_pending_path = nil
        return self:_bcOpenBookNow(path, true)
    end
    self._rq_open_feedback_widget = feedback

    local function open_after_feedback_frame()
        if self._rq_open_book_pending_path ~= path then return end
        self._rq_open_book_pending = nil
        self._rq_open_book_pending_path = nil
        self._rq_open_feedback_widget = nil
        -- Normally close without a second refresh: the seamless ReaderUI handoff
        -- immediately replaces the Home framebuffer. Only when the user has
        -- explicitly enabled the native "ask before opening" preference do a
        -- small regional repaint, so cancelling that confirmation never leaves
        -- the temporary opening mark burned into the Home screen.
        local ask_before_open = G_reader_settings
            and type(G_reader_settings.isTrue) == "function"
            and G_reader_settings:isTrue("file_ask_to_open")
        if ask_before_open then
            pcall(UIManager.close, UIManager, feedback, "ui", feedback.refresh_region)
        else
            pcall(UIManager.close, UIManager, feedback)
        end
        local opened, err = pcall(self._bcOpenBookNow, self, path, true)
        if not opened then
            self:refresh("ui")
            self:bcNotify(self:bcText("Could not open this book: ", "Không thể mở sách này: ") .. tostring(err))
        end
    end

    -- tickAfterNext deliberately leaves one UI paint/refresh between the tap
    -- and opening. No timer loop, popup progress, cover decode or full Home rebuild.
    local scheduled = false
    if type(UIManager.tickAfterNext) == "function" then
        scheduled = pcall(UIManager.tickAfterNext, UIManager, open_after_feedback_frame)
    elseif type(UIManager.nextTick) == "function" then
        scheduled = pcall(UIManager.nextTick, UIManager, open_after_feedback_frame)
    end
    if not scheduled then
        self._rq_open_book_pending = nil
        self._rq_open_book_pending_path = nil
        self._rq_open_feedback_widget = nil
        pcall(UIManager.close, UIManager, feedback)
        return self:_bcOpenBookNow(path, true)
    end
    return true
end

function Hub:_bcOpenBookNow(path, preverified)
    if type(path) ~= "string" or path == "" then return end
    if not preverified then
        local lfs_ok, lfs = pcall(require, "libs/libkoreader-lfs")
        if not lfs_ok or not lfs or type(lfs.attributes) ~= "function" then
            self:bcNotify(self:bcText("Could not verify this book file.", "Không thể xác minh tệp sách này."))
            return
        end
        local ok_attr, value = pcall(lfs.attributes, path)
        if not ok_attr or type(value) ~= "table" or value.mode ~= "file" then
            self:bcNotify(self:bcText("This book file is no longer available on the device.", "Tệp sách này không còn tồn tại trên thiết bị."))
            return
        end
    end
    local filemanagerutil = require("apps/filemanager/filemanagerutil")
    local plugin = self.plugin
    local host_ui = plugin and plugin.ui
    -- Keep the ReadQuest UX Home and its decoded/scaled covers alive while
    -- ReaderUI is open. When UX is disabled, retain the legacy close behavior
    -- so external launchers remain the return destination.
    local park_home = plugin and type(plugin.isReadQuestUIEnabled) == "function"
        and plugin:isReadQuestUIEnabled()
    if park_home then
        self:parkForReader()
    else
        self:close()
    end

    local function open_with_native_reader()
        local ReaderUI = require("apps/reader/readerui")
        if type(ReaderUI) ~= "table" or type(ReaderUI.showReader) ~= "function" then
            error("KOReader ReaderUI is unavailable")
        end
        local DocumentRegistry = require("document/documentregistry")
        local provider, is_provider_forced = DocumentRegistry:getProvider(path, true)
        -- Auxiliary providers (archive/plugin actions) must keep FileManager's
        -- routing. Regular documents use KOReader's native seamless transition,
        -- which makes its Opening-file notice invisible and avoids an extra
        -- visible loading repaint on e-ink screens. Pass the resolved provider
        -- and its forced-selection flag so KOReader does not repeat registry
        -- lookups or override a user's per-file engine choice (notably archives).
        if type(provider) == "table" and provider.order ~= nil then
            return filemanagerutil.openFile(host_ui, path, nil, true)
        end
        UIManager._readquest_open_requested_at = os.clock()
        return ReaderUI:showReader(path, provider, true, is_provider_forced)
    end

    -- Preserve KOReader's explicit confirmation preference. Without that
    -- preference, use the native seamless ReaderUI entry point directly.
    local ask_before_open = G_reader_settings
        and type(G_reader_settings.isTrue) == "function"
        and G_reader_settings:isTrue("file_ask_to_open")
    local open_ok, open_err = pcall(function()
        if ask_before_open then
            filemanagerutil.openFile(host_ui, path)
        else
            open_with_native_reader()
        end
    end)
    if not open_ok then
        -- Fall back to FileManager's standard routing if a vendor KOReader
        -- build lacks the seamless ReaderUI entry point or auxiliary registry.
        local fallback_ok, fallback_err = pcall(function()
            filemanagerutil.openFile(host_ui, path, nil, true)
        end)
        if not fallback_ok then
            self._rq_parked_for_reader = nil
            self._rq_open_book_pending = nil
            self._rq_open_book_pending_path = nil
            self._rq_open_feedback_widget = nil
            if UIManager._readquest_parked_hub == self then UIManager._readquest_parked_hub = nil end
            if park_home then pcall(self.resumeAfterReader, self) end
            if plugin and type(plugin.notify) == "function" then
                plugin:notify(tostring(fallback_err or open_err), 4)
            else
                self:bcNotify(tostring(fallback_err or open_err))
            end
            self:refresh("ui")
        end
    end
end

-- A small byte-bounded LRU for scaled cover buffers. Book Collection rebuilds
-- its Canvas scene after filter/tab/page interactions; retaining the already
-- scaled thumbnails avoids decoding each cover from SQLite and scaling it again.
-- Buffers in the cache are shared scene resources, so scene teardown must not
-- explicitly free them; eviction only drops the cache reference.
local function bcCoverCacheBytes(bb)
    if not bb then return 0 end
    local ok, width, height, stride, bpp = pcall(function()
        return bb:getWidth(), bb:getHeight(), tonumber(bb.stride),
            type(bb.getBpp) == "function" and bb:getBpp() or 8
    end)
    if not ok or not width or not height then return 0 end
    if not stride or stride <= 0 then stride = width * math.max(1, math.ceil((tonumber(bpp) or 8) / 8)) end
    return math.max(1, stride * height)
end

local function bcCoverCacheBudget()
    -- Keep the native BlitBuffer cache smaller on low-RAM readers. On devices
    -- where KOReader cannot report total RAM, use a conservative 6 MiB cap.
    local ok_util, util = pcall(require, "util")
    if ok_util and util and type(util.calcFreeMem) == "function" then
        local ok_mem, _, total = pcall(util.calcFreeMem)
        total = ok_mem and tonumber(total) or nil
        if total and total > 0 then
            if total < 384 * 1024 * 1024 then return 3 * 1024 * 1024 end
            if total < 768 * 1024 * 1024 then return 6 * 1024 * 1024 end
            if total < 1536 * 1024 * 1024 then return 8 * 1024 * 1024 end
            return 12 * 1024 * 1024
        end
    end
    return 6 * 1024 * 1024
end

local function bcCoverCacheGet(plugin, key)
    local cache = plugin._rq_bc_cover_cache
    local entry = cache and cache.entries and cache.entries[key]
    if not entry then return nil end
    cache.clock = (cache.clock or 0) + 1
    entry.used = cache.clock
    return entry
end

local bc_cover_gc_pending = false
local bc_cover_gc_released_bytes = 0

local function bcScheduleCoverCacheGC(released_bytes)
    bc_cover_gc_released_bytes = bc_cover_gc_released_bytes + math.max(0, tonumber(released_bytes) or 0)
    if bc_cover_gc_released_bytes < 2 * 1024 * 1024 or bc_cover_gc_pending then return end
    bc_cover_gc_pending = true
    local ok = pcall(function()
        -- Let the screen finish its current draw before asking LuaJIT to run
        -- finalizers for evicted native cover buffers.
        UIManager:scheduleIn(1.5, function()
            bc_cover_gc_pending = false
            bc_cover_gc_released_bytes = 0
            pcall(collectgarbage, "collect")
        end)
    end)
    if not ok then
        bc_cover_gc_pending = false
        bc_cover_gc_released_bytes = 0
    end
end

local function bcCoverCachePut(plugin, key, bb, draw_w, draw_h, base_w, base_h)
    if not (plugin and bb) then return end
    local cache = plugin._rq_bc_cover_cache
    if type(cache) ~= "table" or type(cache.entries) ~= "table" then
        cache = { entries = {}, bytes = 0, clock = 0, max_bytes = bcCoverCacheBudget(), max_items = 128 }
        plugin._rq_bc_cover_cache = cache
    end
    local bytes = bcCoverCacheBytes(bb)
    if bytes <= 0 or bytes > cache.max_bytes then return false end
    cache.clock = (cache.clock or 0) + 1
    local previous = cache.entries[key]
    if previous then cache.bytes = math.max(0, (cache.bytes or 0) - (previous.bytes or 0)) end
    cache.entries[key] = { bb = bb, w = draw_w, h = draw_h,
        base_w = base_w or draw_w, base_h = base_h or draw_h,
        bytes = bytes, used = cache.clock }
    cache.bytes = (cache.bytes or 0) + bytes

    local count = 0
    for _ in pairs(cache.entries) do count = count + 1 end
    while cache.bytes > cache.max_bytes or count > cache.max_items do
        local oldest_key, oldest_used
        for candidate, item in pairs(cache.entries) do
            if candidate ~= key and (not oldest_used or (tonumber(item.used) or 0) < oldest_used) then
                oldest_key, oldest_used = candidate, tonumber(item.used) or 0
            end
        end
        if not oldest_key then break end
        local evicted = cache.entries[oldest_key]
        cache.entries[oldest_key] = nil
        local evicted_bytes = tonumber(evicted.bytes) or 0
        cache.bytes = math.max(0, cache.bytes - evicted_bytes)
        count = count - 1
        -- Do not call free(): an already-built Canvas scene may still reference it.
        bcScheduleCoverCacheGC(evicted_bytes)
    end
    return cache.entries[key] ~= nil
end

local function bcCoverCacheKey(path, w, h, angle, night_mode, file_signature)
    return table.concat({ tostring(path or ""), tostring(file_signature or ""),
        tostring(floor(w or 0)), tostring(floor(h or 0)),
        string.format("%.2f", tonumber(angle) or 0), night_mode and "night" or "day" }, "\30")
end

local function rememberBookCoverRegion(owner, path, x, y, w, h)
    if type(owner) ~= "table" or type(path) ~= "string" or path == "" then return end
    owner._rq_book_cover_regions = owner._rq_book_cover_regions or {}
    owner._rq_book_cover_regions[path] = {
        x = floor(tonumber(x) or 0), y = floor(tonumber(y) or 0),
        w = max(1, floor(tonumber(w) or 1)), h = max(1, floor(tonumber(h) or 1)),
    }
end

function Hub:bcAddCover(path, x, y, w, h, angle, quiet_placeholder, before_cover_draw)
    local P = self.plugin
    -- A book can be replaced in place without changing its path. Include the
    -- inexpensive file size/mtime pair so a fresh cover is used after replacement.
    local file_signature = ""
    if type(path) == "string" and path ~= "" then
        local lfs_ok, lfs = pcall(require, "libs/libkoreader-lfs")
        if lfs_ok and lfs and type(lfs.attributes) == "function" then
            local stat_ok, attr = pcall(lfs.attributes, path)
            if stat_ok and type(attr) == "table" then
                file_signature = tostring(attr.size or "") .. ":" .. tostring(attr.modification or attr.change or "")
            end
        end
    end
    local cache_key = bcCoverCacheKey(path, w, h, angle, Screen.night_mode, file_signature)
    local cached = bcCoverCacheGet(P, cache_key)
    if cached and cached.bb then
        local draw_x = floor(x + (w - cached.w) / 2)
        local draw_y = floor(y + (h - cached.h) / 2)
        rememberBookCoverRegion(self, path, draw_x, draw_y, cached.w, cached.h)
        if type(before_cover_draw) == "function" then
            pcall(before_cover_draw, draw_x, draw_y, cached.w, cached.h,
                cached.base_w or cached.w, cached.base_h or cached.h)
        end
        self:add{ t = "cover", bb = cached.bb,
            x = draw_x, y = draw_y, w = cached.w, h = cached.h }
        return true, draw_x, draw_y, cached.w, cached.h,
            cached.base_w or cached.w, cached.base_h or cached.h
    end

    -- Fetch only the cover. Calling getBookCollectionRecord(..., true) here
    -- used to rebuild all metadata and read session/plan history just to get a
    -- single image buffer.
    local source
    local manager = P and P:getBookInfoManager()
    if manager then
        local ok, info = pcall(function() return manager:getBookInfo(path, true) end)
        if ok and type(info) == "table" then source = info.cover_bb end
    end
    if source then
        local ok, sw, sh = pcall(function() return source:getWidth(), source:getHeight() end)
        if ok and sw and sh and sw > 0 and sh > 0 then
            local scale = min(w / sw, h / sh)
            local tw, th = max(1, floor(sw * scale)), max(1, floor(sh * scale))
            local base_tw, base_th = tw, th
            local scaled_ok, scaled = pcall(RenderImage.scaleBlitBuffer, RenderImage, source, tw, th, true)
            if source.free then pcall(source.free, source) end
            if scaled_ok and scaled then
                if angle and math.abs(angle) >= 0.5 then
                    local rotated = rotateCoverCopy(scaled, angle)
                    if rotated then
                        if scaled.free then pcall(scaled.free, scaled) end
                        scaled = rotated
                        tw, th = scaled:getWidth(), scaled:getHeight()
                    end
                end
                -- KOReader's night-mode inversion is cancelled on a private
                -- scaled copy; include night mode in the cache key.
                if Screen.night_mode and type(scaled.invertRect) == "function" then
                    pcall(scaled.invertRect, scaled, 0, 0, tw, th)
                end
                local cached_ok = bcCoverCachePut(P, cache_key, scaled, tw, th, base_tw, base_th)
                local draw_x = floor(x + (w - tw) / 2)
                local draw_y = floor(y + (h - th) / 2)
                rememberBookCoverRegion(self, path, draw_x, draw_y, tw, th)
                if type(before_cover_draw) == "function" then
                    pcall(before_cover_draw, draw_x, draw_y, tw, th, base_tw, base_th)
                end
                self:add{ t = "cover", bb = scaled, owned_bb = not cached_ok and scaled or nil,
                    x = draw_x, y = draw_y, w = tw, h = th }
                return true, draw_x, draw_y, tw, th, base_tw, base_th
            end
        elseif source.free then
            pcall(source.free, source)
        end
    end
    local bc = P:getBookCollectionState()
    local saved = bc and bc.books and bc.books[path] or {}
    local override = bc and bc.metadata_overrides and bc.metadata_overrides[path] or nil
    local fallback_title = type(override) == "table" and override.title or saved.title
    fallback_title = (type(fallback_title) == "string" and fallback_title ~= "" and fallback_title)
        or (tostring(path or "?"):match("([^/]+)$") or "?"):gsub("%.[^.]+$", "")
    rememberBookCoverRegion(self, path, x, y, w, h)
    self:round(x, y, w, h, max(1, floor(dp(2) + 0.5)), "w")
    if quiet_placeholder then
        self:icon(x + (w - dp(28)) / 2, y + (h - dp(28)) / 2, dp(28), "book", "m")
    else
        local initials = tostring(fallback_title):sub(1, 1):upper()
        self:text(x + dp(4), y + h / 2 - dp(26), initials, 30, { bold = true, align = "center", boxw = w - dp(8), c = "d" })
        self:text(x + dp(8), y + h - dp(35), self:bcText("Cover not indexed", "Chưa lập chỉ mục bìa"), 10,
            { align = "center", boxw = w - dp(16), c = "d", maxw = w - dp(16) })
    end
    return false
end

-- Optional physical-book treatment for Home thumbnails. This is a purely
-- decorative layer: the original KOReader cover buffer is never modified.
-- Carousel's angled neighbours receive a rotated spine overlay; no page block
-- is drawn on the bottom or right edges.
function Hub:bcAddBookCover3D(path, x, y, w, h, angle, quiet_placeholder)
    if w <= dp(8) or h <= dp(12) then
        return self:bcAddCover(path, x, y, w, h, angle, quiet_placeholder)
    end

    local cover_x, cover_y = x + dp(1), y + dp(1)
    local cover_w = max(1, w - dp(2))
    local cover_h = max(1, h - dp(2))
    local is_angled = angle and math.abs(tonumber(angle) or 0) >= 0.5
    local has_cover, draw_x, draw_y, draw_w, draw_h, base_w, base_h

    if is_angled then
        -- Carousel's side covers are raster-rotated around their center. Draw
        -- the spine as transformed line strips over the same rotated bounds so
        -- both angled neighbour covers retain the physical binding treatment.
        has_cover, draw_x, draw_y, draw_w, draw_h, base_w, base_h =
            self:bcAddCover(path, cover_x, cover_y, cover_w, cover_h, angle, quiet_placeholder)
        if not has_cover then return false end

        local spine_w = min(dp(8), max(dp(4), floor((base_w or cover_w) * 0.065)))
        local line_width = max(1, floor(dp(1) + 0.5))
        local radians = math.rad(tonumber(angle) or 0)
        local cosine, sine = math.cos(radians), math.sin(radians)
        local cx, cy = draw_x + draw_w / 2, draw_y + draw_h / 2
        local source_w = tonumber(base_w) or cover_w
        local source_h = tonumber(base_h) or cover_h
        local function transformed(u, v)
            local dx, dy = u - source_w / 2, v - source_h / 2
            return cx + cosine * dx - sine * dy,
                cy + sine * dx + cosine * dy
        end
        local step = max(1, floor(dp(1) + 0.5))
        for u = 0, spine_w, step do
            local x1, y1 = transformed(u, 0)
            local x2, y2 = transformed(u, source_h)
            local ratio = u / max(1, spine_w)
            local color = ratio < 0.38 and "d"
                or (ratio < 0.82 and "m" or "l")
            self:line(x1, y1, x2, y2, line_width, color)
        end
        local hx1, hy1 = transformed(spine_w, dp(1))
        local hx2, hy2 = transformed(spine_w, source_h - dp(1))
        self:line(hx1, hy1, hx2, hy2, line_width, "w")
        local sx1, sy1 = transformed(spine_w + dp(2), dp(2))
        local sx2, sy2 = transformed(spine_w + dp(2), source_h - dp(2))
        self:line(sx1, sy1, sx2, sy2, 1, "d")
        return true
    end

    -- Draw the cast shadow using the *actual scaled cover bounds*. When title
    -- and author labels are visible, the cell can be much shorter than a full
    -- book ratio. bcAddCover then letterboxes the cover inside its target box;
    -- a shadow based on the larger target box leaves a broad grey strip beside
    -- the real cover. The callback runs immediately before the cover is added,
    -- for both cached and freshly decoded buffers, so shadow and binding always
    -- share exactly the same geometry.
    local radius = min(dp(5), max(dp(2), floor(min(cover_w, cover_h) * 0.035)))
    local draw_x, draw_y, draw_w, draw_h
    local function draw_exact_shadow(actual_x, actual_y, actual_w, actual_h)
        draw_x, draw_y, draw_w, draw_h = actual_x, actual_y, actual_w, actual_h
        local shadow_w = max(1, actual_w - dp(4))
        local shadow_h = max(1, actual_h - dp(4))
        local actual_radius = min(radius, floor(min(shadow_w, shadow_h) / 2))
        self:round(actual_x + dp(2), actual_y + dp(3), shadow_w, shadow_h,
            max(1, actual_radius), "m")
    end
    has_cover = self:bcAddCover(path, cover_x, cover_y, cover_w, cover_h,
        nil, quiet_placeholder, draw_exact_shadow)
    if not has_cover then return false end

    -- The cover's real scaled dimensions, not the larger cell reservation,
    -- determine where the spine is drawn. This prevents the spine from drifting
    -- into the empty side margin when metadata reduces available cover height.
    draw_x = draw_x or cover_x
    draw_y = draw_y or cover_y
    draw_w = draw_w or cover_w
    draw_h = draw_h or cover_h
    local spine_w = min(dp(8), max(dp(4), floor(draw_w * 0.065)))
    self:fill(draw_x, draw_y + dp(1), spine_w, max(1, draw_h - dp(2)), "d")
    self:fill(draw_x + dp(2), draw_y + dp(2), max(1, spine_w - dp(3)), max(1, draw_h - dp(4)), "m")
    self:line(draw_x + spine_w, draw_y + dp(2), draw_x + spine_w,
        draw_y + draw_h - dp(2), 1, "w")
    self:line(draw_x + spine_w + dp(2), draw_y + dp(2), draw_x + spine_w + dp(2),
        draw_y + draw_h - dp(2), 1, "d")
    self:line(draw_x + spine_w + dp(2), draw_y, draw_x + draw_w - dp(2), draw_y, 1, "l")
    return true
end

function Hub:bcDrawSelectedActions(record, x, y, w, compact, borderless)
    if not record then return end
    local P = self.plugin
    local gap = dp(5)
    local cell_h = compact and dp(42) or dp(46)
    local icon_size = compact and dp(23) or dp(25)
    local label_size = compact and 12 or 13
    local is_favorite = record.favorite == true
    local is_tbr = record.tbr == true
    local actions = {
        { icon = "book", label = self:bcText("Open", "Mở"), hint = self:bcText("Open / Resume", "Mở / Đọc tiếp"), run = function() self:bcOpenBook(record.book_key) end },
        { icon = is_favorite and "heart" or "heart_outline", label = is_favorite and self:bcText("Liked", "Đã thích") or self:bcText("Like", "Thích"), hint = is_favorite and self:bcText("Remove favorite", "Bỏ yêu thích") or self:bcText("Favorite", "Yêu thích"), active = is_favorite, run = function()
            P:toggleBookCollectionFlag(record.book_key, "favorites"); self:refresh("ui")
        end },
        { icon = is_tbr and "bookmark" or "bookmark_outline", label = is_tbr and self:bcText("Saved", "Đã lưu") or "TBR", hint = is_tbr and self:bcText("Remove from TBR", "Bỏ khỏi TBR") or self:bcText("Add to TBR", "Thêm vào TBR"), active = is_tbr, run = function()
            if is_tbr then
                P:removeTBRBook(record.book_key)
            else
                local ok, err = P:addTrackedBookToTBR(record.book_key)
                if not ok then self:bcNotify(err or "Cannot add to TBR") end
            end
            self:refresh("ui")
        end },
        { icon = "pen", label = self:bcText("Edit", "Sửa"), hint = self:bcText("Details / Edit", "Chi tiết / Chỉnh sửa"), run = function() self:go("book_detail") end },
        { icon = record.hidden and "eye" or "eye_off", label = record.hidden and self:bcText("Show", "Hiện") or self:bcText("Hide", "Ẩn"), hint = record.hidden and self:bcText("Restore to collection", "Hiện lại trong bộ sưu tập") or self:bcText("Hide from collection", "Ẩn khỏi bộ sưu tập"), active = record.hidden, run = function()
            if record.hidden then
                P:restoreBookToCollection(record.book_key)
                self.bc_status = nil
            else
                P:removeBookFromCollection(record.book_key)
                -- Keep the just-hidden title selected so the state change is
                -- visible immediately as a filled eye + the action "Hiện".
                self.bc_status = "hidden"
            end
            self.bc_tab = "collection"
            self.bc_genre, self.bc_author, self.bc_series, self.bc_custom_collection, self.bc_custom_folder = nil, nil, nil, nil, nil
            self.bc_search = nil
            self.bc_selected = record.book_key
            self.page = 1
            self:refresh("ui")
        end },
    }

    local function drawRow(first, count, row_y)
        -- All five actions use the same width. The two secondary actions are
        -- centered in the same three-column grid rather than stretched wider.
        local row_w = (w - gap * 2) / 3
        local group_w = row_w * count + gap * (count - 1)
        local start_x = x + (w - group_w) / 2
        for offset = 0, count - 1 do
            local action = actions[first + offset]
            local xx = start_x + offset * (row_w + gap)
            -- The portrait sidebar uses clean icon actions without individual
            -- button frames; the full details screen keeps its outlined buttons.
            if not borderless then
                self:frame(xx, row_y, row_w, cell_h, dp(7), 1, action.active and "k" or "w", "k")
            end
            self:icon(xx + (row_w - icon_size) / 2, row_y + dp(2), icon_size, action.icon,
                (action.active and not borderless) and "w" or nil)
            self:text(xx + dp(2), row_y + cell_h - dp(15), action.label, label_size,
                { align = "center", boxw = row_w - dp(4), boxh = dp(14), maxw = row_w - dp(4),
                    c = (action.active and not borderless) and "w" or "k", bold = action.active })
            self:hit(xx, row_y, row_w, cell_h, action.run)
        end
    end

    -- Three primary actions, then two secondary actions centered below.
    -- In the selected-book sidebar, a single divider separates the two rows.
    drawRow(1, 3, y)
    if borderless then
        local divider_y = y + cell_h + dp(2)
        self:fill(x + dp(5), divider_y, w - dp(10), 1, "m")
        drawRow(4, 2, y + cell_h + dp(7))
    else
        drawRow(4, 2, y + cell_h + gap)
    end
end

function Hub:bcDrawDetails(record, x, y, w, h)
    local P, bc = self.plugin, self:bcState()
    local pad = dp(10)
    local cover_w = min(w - 2 * pad, dp(174))
    local cover_h = min(dp(210), h * 0.27, cover_w * 1.42)
    self:frame(x, y, w, h, dp(12), 2, "w", "k")
    self:fill(x + 1, y + 1, w - 2, h - 2, "w")
    if not record then
        self:text(x + pad, y + pad, self:bcText("Select a book", "Chọn một cuốn sách"), 18,
            { bold = true, boxw = w - 2 * pad, align = "center" })
        return
    end
    local has_cover = self:bcAddCover(record.book_key, x + (w - cover_w) / 2, y + pad, cover_w, cover_h)
    local cover_x, cover_y = x + (w - cover_w) / 2, y + pad
    self:hit(cover_x, cover_y, cover_w, cover_h, function() self:bcOpenBook(record.book_key) end)
    local yy = y + pad + cover_h + dp(6)
    self:text(x + pad, yy, record.title, 19, { bold = true, align = "center", boxw = w - 2 * pad, maxw = w - 2 * pad })
    self:hit(x + pad, yy, w - 2 * pad, dp(26), function()
        self:bcInput(self:bcText("Edit title", "Sửa tên sách"), record.title, function(value)
            P:setBookCollectionMetadata(record.book_key, "title", value); self:refresh("ui")
        end)
    end)
    yy = yy + dp(28)
    self:text(x + pad, yy, bcRecordAuthor(record, self:bcText("Unknown author", "Chưa rõ tác giả")), 14,
        { align = "center", boxw = w - 2 * pad, c = "d", maxw = w - 2 * pad })
    self:hit(x + pad, yy, w - 2 * pad, dp(24), function()
        self:bcInput(self:bcText("Edit author", "Sửa tác giả"), record.author, function(value)
            P:setBookCollectionMetadata(record.book_key, "author", value); self:refresh("ui")
        end)
    end)
    yy = yy + dp(28)
    self:fill(x + pad, yy, w - 2 * pad, 1, "m"); yy = yy + dp(7)
    local function row(icon, label, value)
        self:icon(x + pad, yy + dp(2), dp(18), icon)
        self:text(x + pad + dp(26), yy, label, 13, { boxh = dp(23), maxw = w * 0.48 })
        self:text(x + w - pad - dp(4), yy, value, 13, { align = "right", boxw = w * 0.45, boxh = dp(23), maxw = w * 0.45 })
        yy = yy + dp(27)
    end
    row("book", self:bcText("Pages", "Số trang"), tostring(record.pages or 0))
    local ptxt = tostring(record.progress or 0) .. "% (" .. tostring(record.page or 1) .. "p)"
    row("star", self:bcText("Read", "Đã đọc"), ptxt)
    row("clock", self:bcText("Time", "Thời gian"), Core.fmtTimeShort(record.seconds or 0, self:lang()))
    local first_date, done_date = bcShortDate(record.first_opened), bcShortDate(record.finished_date)
    local history_date = first_date and (self:bcText("Start ", "Đầu ") .. first_date) or "—"
    if done_date then history_date = history_date .. " · " .. self:bcText("Done ", "Xong ") .. done_date end
    self:icon(x + pad, yy + dp(2), dp(18), "calendar")
    self:text(x + pad + dp(26), yy, history_date, 10,
        { boxh = dp(23), maxw = w - dp(42) })
    yy = yy + dp(27)
    local action_top = y + h - dp(106)
    if yy + dp(29) < action_top then
    self:fill(x + pad, yy, w - 2 * pad, 1, "m"); yy = yy + dp(6)
    self:text(x + pad, yy, self:bcText("Tags", "Thẻ"), 13, { boxh = dp(24) })
    local tags = {}
    for _, tag in ipairs(record.tags or {}) do tags[#tags + 1] = tag end
    for tag in tostring(record.keywords or ""):gmatch("[^,;]+") do
        tag = tag:gsub("^%s+", ""):gsub("%s+$", "")
        if tag ~= "" then tags[#tags + 1] = tag end
    end
    local chip_x = x + dp(54)
    local chip_y = yy + dp(1)
    if #tags == 0 then
        self:text(chip_x, yy, "—", 12, { maxw = w - dp(62), boxh = dp(24), c = "d" })
    else
        for i = 1, min(3, #tags) do
            local tag = tags[i]
            local label = #tag > 15 and (tag:sub(1, 13) .. "…") or tag
            local chip_w = min(w - pad - dp(54), max(dp(42), dp(14 + #label * 6)))
            self:round(chip_x, chip_y + dp(1), chip_w, dp(21), dp(11), "l")
            self:text(chip_x + dp(5), chip_y, label, 10, { boxw = chip_w - dp(10), boxh = dp(22), align = "center", maxw = chip_w - dp(10) })
            local selected_tag = tag
            self:hit(chip_x, chip_y, chip_w, dp(23), function()
                self.bc_genre = selected_tag; self.bc_tab = "collection"; self:go("book_collection")
            end)
            chip_x = chip_x + chip_w + dp(4)
            if chip_x > x + w - dp(34) then break end
        end
    end
    self:hit(x + pad, yy, w - 2 * pad, dp(24), function()
        self:bcInput(self:bcText("Tags (comma separated)", "Thẻ (cách nhau bằng dấu phẩy)"), table.concat(record.tags or {}, ", "), function(value)
            P:setBookCollectionTags(record.book_key, value); self:refresh("ui")
        end)
    end)
    yy = yy + dp(27)
    end
    if yy + dp(26) < action_top then
    self:fill(x + pad, yy, w - 2 * pad, 1, "m"); yy = yy + dp(5)
    self:text(x + pad, yy, self:bcText("Series", "Bộ sách"), 13, { boxh = dp(24) })
    local series_label = record.series ~= "" and record.series or "—"
    if record.series ~= "" and record.series_index and record.series_total then
        series_label = series_label .. " (" .. tostring(record.series_index) .. "/" .. tostring(record.series_total) .. ")"
    end
    self:text(x + dp(70), yy, series_label, 12,
        { boxh = dp(24), maxw = w - dp(84) })
    self:hit(x + pad, yy, w - 2 * pad, dp(24), function()
        self:bcInput(self:bcText("Edit series", "Sửa bộ sách"), record.series, function(value)
            P:setBookCollectionSeries(record.book_key, value); self:refresh("ui")
        end)
    end)
    yy = yy + dp(26)
    end
    if record.plan and yy + dp(78) < y + h - dp(100) then
        self:frame(x + pad, yy, w - 2 * pad, dp(78), dp(9), 1, "w", "m")
        self:icon(x + pad + dp(6), yy + dp(8), dp(20), "trophy")
        self:text(x + pad + dp(32), yy + dp(5), self:bcText("Reading Plan", "Kế hoạch đọc"), 13, { bold = true })
        self:text(x + pad + dp(8), yy + dp(28), self:bcText("Due: ", "Hạn: ") .. tostring(record.plan.deadline), 11)
        self:bar(x + pad + dp(8), yy + dp(52), w - 2 * pad - dp(16), dp(8), record.progress / 100)
        local remaining = Core.dateDiff(Core.today_str(), record.plan.deadline)
        if remaining ~= nil then
            self:text(x + pad + dp(8), yy + dp(61),
                remaining >= 0 and ("~ " .. tostring(remaining) .. self:bcText(" days remaining", " ngày còn lại"))
                    or (self:bcText("Overdue by ", "Quá hạn ") .. tostring(-remaining) .. self:bcText(" days", " ngày")), 10, { c = "d" })
        end
        yy = yy + dp(84)
    end
    local action_y = action_top
    self:bcDrawSelectedActions(record, x + pad, action_y, w - 2 * pad, false)
end

function Hub:bcDrawPortraitDetails(record, x, y, w, h)
    if h < dp(160) then return end
    local P = self.plugin
    local pad = dp(7)
    self:frame(x, y, w, h, dp(9), 1, "w", "m")
    self:text(x + pad, y + dp(2), self:bcText("Selected book", "Sách đang chọn"), 12,
        { bold = true, boxh = dp(20), maxw = w - 2 * pad })
    if not record then
        self:text(x + pad, y + dp(28), self:bcText("Tap a book to see its details", "Chạm một cuốn sách để xem chi tiết"), 11,
            { c = "d", maxw = w - 2 * pad })
        return
    end

    local top = y + dp(24)
    local cover_w, cover_h = dp(52), dp(78)
    self:bcAddCover(record.book_key, x + pad, top, cover_w, cover_h)
    self:hit(x + pad, top, cover_w, cover_h, function() self:bcOpenBook(record.book_key) end)
    local tx = x + pad + cover_w + dp(7)
    local tw = w - (tx - x) - pad
    self:text(tx, top + dp(2), record.title, 12, { bold = true, maxw = tw })
    self:text(tx, top + dp(29), bcRecordAuthor(record, self:bcText("Unknown author", "Chưa rõ tác giả")), 10, { c = "d", maxw = tw })
    self:text(tx, top + dp(50), tostring(record.progress or 0) .. "% " .. self:bcText("read", "đã đọc"), 11,
        { bold = true, maxw = tw })
    self:bar(tx, top + dp(68), tw, dp(5), (record.progress or 0) / 100)

    local yy = top + cover_h + dp(4)
    local action_top = y + h - dp(104)
    self:fill(x + pad, yy, w - 2 * pad, 1, "m")
    yy = yy + dp(3)
    local half = (w - 2 * pad) / 2
    if yy + dp(17) < action_top then
        self:text(x + pad, yy, self:bcText("Pages", "Trang") .. ": " .. tostring(record.pages or 0), 10,
            { boxh = dp(17), maxw = half - dp(2) })
        self:text(x + pad + half, yy, self:bcText("Read", "Đọc") .. ": " .. tostring(record.page or 1), 10,
            { boxh = dp(17), maxw = half - dp(2) })
        yy = yy + dp(17)
    end
    if yy + dp(17) < action_top then
        self:text(x + pad, yy, self:bcText("Time", "Giờ") .. ": " .. Core.fmtTimeShort(record.seconds or 0, self:lang()), 10,
            { boxh = dp(17), maxw = half - dp(2) })
        self:text(x + pad + half, yy, self:bcText("Size", "Cỡ tệp") .. ": " .. bcFormatSize(record.file_size), 9,
            { boxh = dp(17), maxw = half - dp(2) })
        yy = yy + dp(17)
    end
    local first_read = bcShortDate(record.first_opened)
    local finished_read = bcShortDate(record.finished_date)
    if yy + dp(17) < action_top then
        local history_label
        if first_read and finished_read then
            history_label = self:bcText("Start ", "Đầu ") .. first_read .. " · " .. self:bcText("Done ", "Xong ") .. finished_read
        elseif first_read then
            history_label = self:bcText("Start ", "Đầu ") .. first_read
        elseif finished_read then
            history_label = self:bcText("Completed ", "Hoàn tất ") .. finished_read
        end
        if history_label then
            self:text(x + pad, yy, history_label, 9,
            { boxh = dp(17), maxw = w - 2 * pad })
            yy = yy + dp(18)
        end
    end

    -- Display the actual document extension in the previously empty line
    -- below the reading-date information (e.g. "Định dạng: cbz").
    local file_format = tostring(record.file_format or ""):lower():gsub("^%.", "")
    if file_format == "" then
        local file_path = tostring(record.book_key or record.path or "")
        file_format = file_path:match("%.([^%.%/\\]+)$") or ""
        file_format = tostring(file_format):lower()
    end
    if file_format == "" then file_format = "—" end
    if yy + dp(16) < action_top then
        self:text(x + pad, yy, self:bcText("File format", "Định dạng") .. ": " .. file_format, 9,
            { boxh = dp(16), maxw = w - 2 * pad })
        yy = yy + dp(16)
    end

    local tags = {}
    for _, tag in ipairs(record.tags or {}) do tags[#tags + 1] = tag end
    for tag in tostring(record.keywords or ""):gmatch("[^,;]+") do
        tag = tag:gsub("^%s+", ""):gsub("%s+$", "")
        if tag ~= "" then tags[#tags + 1] = tag end
    end
    local tag_text = #tags > 0 and table.concat(tags, ", ") or "—"
    if yy + dp(30) < action_top then
        self:text(x + pad, yy, self:bcText("Tags", "Thẻ") .. ": " .. tag_text, 10,
            { boxh = dp(30), maxw = w - 2 * pad })
        yy = yy + dp(29)
    end
    local series_label = record.series ~= "" and record.series or "—"
    if record.series ~= "" and record.series_index and record.series_total then
        series_label = series_label .. " (" .. tostring(record.series_index) .. "/" .. tostring(record.series_total) .. ")"
    end
    if yy + dp(18) < action_top then
        self:text(x + pad, yy, self:bcText("Series", "Bộ sách") .. ": " .. series_label, 10,
            { boxh = dp(18), maxw = w - 2 * pad })
        yy = yy + dp(19)
    end

    if record.plan and yy + dp(46) < action_top then
        self:frame(x + pad, yy, w - 2 * pad, dp(44), dp(6), 1, "w", "m")
        self:icon(x + pad + dp(4), yy + dp(3), dp(14), "trophy")
        self:text(x + pad + dp(22), yy + dp(1), self:bcText("Reading Plan", "Kế hoạch đọc"), 10,
            { bold = true, boxh = dp(16), maxw = w - dp(45) })
        local remaining = record.plan.deadline and Core.dateDiff(Core.today_str(), record.plan.deadline) or nil
        local due_text = self:bcText("Due: ", "Hạn: ") .. tostring(record.plan.deadline or "—")
        if remaining ~= nil then
            due_text = due_text .. (remaining >= 0 and (" · " .. tostring(remaining) .. self:bcText("d left", " ngày"))
                or (" · " .. tostring(-remaining) .. self:bcText("d late", " ngày trễ")))
        end
        self:text(x + pad + dp(4), yy + dp(16), due_text, 8,
            { c = "d", boxh = dp(12), maxw = w - 2 * pad - dp(8) })
        self:bar(x + pad + dp(4), yy + dp(32), w - 2 * pad - dp(36), dp(5), (record.progress or 0) / 100)
        self:text(x + w - pad - dp(29), yy + dp(28), tostring(record.progress or 0) .. "%", 8,
            { align = "right", boxw = dp(27), boxh = dp(12), c = "d" })
        yy = yy + dp(48)
    end

    -- Keep all five primary actions visible as compact icon buttons.
    self:bcDrawSelectedActions(record, x + pad, y + h - dp(97), w - 2 * pad, true, true)
end

function Hub:bcStartAddBooks(collection_name)
    collection_name = collection_name or self.bc_custom_collection
    if type(collection_name) ~= "string" or collection_name == "" then return end
    local bc = self:bcState()
    if not bc.collections[collection_name] then return end
    self.bc_add_collection = collection_name
    self.bc_add_selection = {}
    for book_key, memberships in pairs(bc.memberships or {}) do
        if type(memberships) == "table" and memberships[collection_name]
            and type(bc.books[book_key]) == "table" then
            self.bc_add_selection[book_key] = true
        end
    end
    self.bc_add_page = 1
    self:go("collection_add_books")
end

function Hub:build_collection_add_books()
    local P, bc = self.plugin, self:bcState()
    local collection_name = self.bc_add_collection or self.bc_custom_collection
    if type(collection_name) ~= "string" or not bc.collections[collection_name] then
        self:header(self:bcText("Add books", "Thêm sách"), true)
        self:para(dp(16), self.hh + dp(14), self.W - dp(32),
            self:bcText("This collection is no longer available.", "Bộ sưu tập này không còn tồn tại."), 14)
        self:button(dp(16), self.H - dp(54), self.W - dp(32), dp(42), self:bcText("Back", "Quay lại"),
            function() self:go("book_collection") end, { size = 13, style = "outline" })
        return
    end

    self:header(self:bcText("Add books to collection", "Thêm sách vào bộ sưu tập"), true)
    local keys, records = self:bcBuildRecords()
    local candidates = {}
    local members = bc.memberships or {}
    for _, path in ipairs(keys) do
        local record = records[path]
        local membership = members[path] or {}
        -- Show current members as checked rows too, so this screen can edit
        -- an existing collection by both adding and removing books.
        if record and (not record.hidden or membership[collection_name] == true) then
            candidates[#candidates + 1] = record
        end
    end
    table.sort(candidates, function(a, b)
        local at, bt = bcLower(a.title), bcLower(b.title)
        if at ~= bt then return at < bt end
        return tostring(a.book_key) < tostring(b.book_key)
    end)

    self:text(dp(14), self.hh + dp(3), collection_name, 16,
        { bold = true, maxw = self.W - dp(28), boxh = dp(24) })
    local selected_count = 0
    self.bc_add_selection = self.bc_add_selection or {}
    for path, selected in pairs(self.bc_add_selection) do
        if selected then selected_count = selected_count + 1 end
    end
    self:text(dp(14), self.hh + dp(27), self:bcText("Tap to add or remove books", "Chạm để thêm hoặc bỏ sách")
        .. " · " .. tostring(selected_count) .. " " .. self:bcText("selected", "đã chọn"),
        11, { c = "d", boxh = dp(20), maxw = self.W - dp(28) })
    self:fill(dp(12), self.hh + dp(50), self.W - dp(24), 1, "m")

    local top = self.hh + dp(58)
    -- Leave separate bands for pagination and the fixed Cancel/Done footer.
    local bottom = self.H - dp(96)
    local row_h, gap = dp(60), dp(3)
    local available = max(dp(60), bottom - top)
    local per_page = max(1, floor((available + gap) / (row_h + gap)))
    local pages = max(1, math.ceil(#candidates / per_page))
    self.bc_add_page = clamp(self.bc_add_page or 1, 1, pages)
    local first = (self.bc_add_page - 1) * per_page + 1
    local last = min(#candidates, first + per_page - 1)

    if #candidates == 0 then
        self:frame(dp(14), top + dp(12), self.W - dp(28), dp(104), dp(10), 1, "w", "m")
        self:icon(self.W / 2 - dp(16), top + dp(25), dp(32), "check", "m")
        self:text(dp(24), top + dp(61), self:bcText("No books are currently indexed in the library.",
            "Thư viện hiện chưa có sách được lập chỉ mục."), 12,
            { c = "d", align = "center", boxw = self.W - dp(48), maxw = self.W - dp(48) })
    else
        for i = first, last do
            local record = candidates[i]
            local yy = top + (i - first) * (row_h + gap)
            local path = record.book_key
            local selected = self.bc_add_selection[path] == true
            self:frame(dp(12), yy, self.W - dp(24), row_h, dp(8), 1,
                selected and "l" or "w", selected and "k" or "m")
            self:bcAddCover(path, dp(18), yy + dp(5), dp(34), dp(50))
            local text_x = dp(60)
            local check_size = dp(26)
            local check_x = self.W - dp(44)
            self:text(text_x, yy + dp(7), record.title, 13,
                { bold = true, maxw = check_x - text_x - dp(9), boxh = dp(21) })
            self:text(text_x, yy + dp(30), bcRecordAuthor(record, self:bcText("Unknown author", "Chưa rõ tác giả")), 10,
                { c = "d", maxw = check_x - text_x - dp(9), boxh = dp(17) })
            if selected then
                self:round(check_x, yy + dp(17), check_size, check_size, dp(6), "k")
                self:text(check_x, yy + dp(15), "✓", 17,
                    { bold = true, c = "w", align = "center", boxw = check_size, boxh = check_size + dp(4) })
            else
                self:frame(check_x, yy + dp(17), check_size, check_size, dp(6), 2, "w", "m")
            end
            self:hit(dp(12), yy, self.W - dp(24), row_h, function()
                self.bc_add_selection[path] = not self.bc_add_selection[path]
                self:refresh("ui")
            end)
        end
    end

    if pages > 1 then
        local pager_y = self.H - dp(88)
        self:button(self.W / 2 - dp(88), pager_y, dp(54), dp(28), "‹", function()
            self.bc_add_page = max(1, self.bc_add_page - 1); self:refresh("ui")
        end, { size = 18, style = self.bc_add_page > 1 and "outline" or "disabled" })
        self:text(self.W / 2 - dp(26), pager_y, tostring(self.bc_add_page) .. " / " .. tostring(pages), 11,
            { align = "center", boxw = dp(52), boxh = dp(28), c = "d" })
        self:button(self.W / 2 + dp(34), pager_y, dp(54), dp(28), "›", function()
            self.bc_add_page = min(pages, self.bc_add_page + 1); self:refresh("ui")
        end, { size = 18, style = self.bc_add_page < pages and "outline" or "disabled" })
    end

    local footer_y, button_gap = self.H - dp(46), dp(8)
    local button_w = (self.W - dp(28) - button_gap) / 2
    self:button(dp(14), footer_y, button_w, dp(38), self:bcText("Cancel", "Hủy"), function()
        self:go("book_collection")
    end, { size = 12, style = "outline" })
    self:button(dp(14) + button_w + button_gap, footer_y, button_w, dp(38),
        self:bcText("Done", "Xong") .. " (" .. tostring(selected_count) .. ")", function()
            local ok, added, removed = P:updateBookCollectionMembers(collection_name, self.bc_add_selection or {})
            if not ok then
                self:bcNotify(tostring(added or self:bcText("Could not update this collection.", "Không thể cập nhật bộ sưu tập này.")))
                return
            end
            self.bc_custom_collection = collection_name
            self.bc_custom_folder = nil
            self.bc_tab = "collection"
            self.bc_add_selection = nil
            self.bc_add_collection = nil
            self.bc_add_page = 1
            self.page = 1
            self:go("book_collection")
            self:bcNotify(self:bcText("Updated collection: ", "Đã cập nhật bộ sưu tập: ")
                .. tostring(added or 0) .. self:bcText(" added, ", " thêm, ")
                .. tostring(removed or 0) .. self:bcText(" removed.", " đã bỏ."))
        end, { size = 12, bold = true, style = "solid" })
end

function Hub:bcSetHomeStyle(style)
    local bc = self:bcState()
    if style ~= "carousel" and style ~= "gallery" and style ~= "tree" and style ~= "showcase" and style ~= "bookshelf" and style ~= "focus" then style = "classic" end
    if bc.home_style == style then
        -- Also repaint when the same style is selected from the shared popup,
        -- so the popup closes immediately instead of waiting for an outside tap.
        self:refresh("ui")
        return
    end
    if style == "focus" then
        self._rq_focus_book_key = self.bc_selected or self._rq_focus_book_key
    else
        self._rq_focus_book_key = nil
    end
    bc.home_style = style
    self._rq_gallery_fullscreen = nil
    self._rq_home_fullscreen_style = nil
    self.bc_beta_index = nil
    self._rq_beta_filtered = nil
    self._rq_tree_filtered = nil
    self._rq_showcase_filtered = nil
    self._rq_bookshelf_filtered = nil
    -- Entering Carousel should start at the first item in the active sorted
    -- result set. Tree and Gallery keep their own page presentation, while
    -- Classic's selected-book behaviour remains unchanged.
    if style == "carousel" then self.bc_selected = nil end
    self.page = 1
    self.plugin.dirty = true
    self.plugin:save()
    self:refresh("ui")
end

-- Return Carousel to the first book when all library filters are cleared.
function Hub:bcResetCarouselSelection()
    local bc = self:bcState()
    if bc.home_style == "carousel" then
        self.bc_selected = nil
        self.bc_beta_index = 1
        self._rq_beta_filtered = nil
    end
end

function Hub:bcBetaSelect(filtered, index)
    if type(filtered) ~= "table" or #filtered == 0 then return end
    index = clamp(tonumber(index) or 1, 1, #filtered)
    local record = filtered[index]
    if not record then return end
    self.bc_beta_index = index
    self.bc_selected = record.book_key
    self:refresh("ui")
end

-- Experimental carousel Home, based on the user's 2026-11-30 hand-drawn layout.
-- It shares the exact Book Collection records, filters, metadata and navigation
-- with the classic Home; only the book presentation area is different.
function Hub:build_book_collection_beta(keys, records, genres, filtered)
    local P, bc = self.plugin, self:bcState()
    local guide_targets = {}
    self._rq_home_guide_targets = guide_targets
    local portrait = self.W <= self.H * 1.05
    local M = dp(8)
    local header_h, tab_h, footer_h = dp(54), dp(38), (portrait and dp(54) or dp(48))
    local footer_y = self.H - footer_h
    guide_targets.header = { x = 0, y = 0, w = self.W, h = header_h }

    -- Keep the currently selected book stable across filters and redraws.
    local selected_index = nil
    for i, r in ipairs(filtered) do
        if r.book_key == self.bc_selected then selected_index = i; break end
    end
    if not selected_index then
        selected_index = 1
        self.bc_selected = filtered[1] and filtered[1].book_key or nil
    end
    self.bc_beta_index = selected_index
    self._rq_beta_filtered = filtered
    local selected = filtered[selected_index]

    -- Header: same identity, clock, level and Reader Passport badge as classic Home.
    self:fill(0, 0, self.W, header_h, "w")
    self:icon(M + dp(4), dp(12), dp(29), "book")
    local passport_mode = P.isReaderPassportMode and P:isReaderPassportMode() or false
    local lv, rank_index, rank_name
    if passport_mode then
        local passport_status = P:getReaderPassportStatus(keys, records) or {}
        lv = tonumber(passport_status.rank) or 0
        rank_index = tonumber(passport_status.rank_index) or 1
        rank_name = passport_status.name or self:bcText("New reader", "Người mới bắt đầu")
    else
        lv = Core.levelInfo(P.state.exp)
        rank_index = Core.titleIndex(lv)
        rank_name = I18N.titleName(self:lang(), rank_index)
    end
    if portrait then
        local title_w = max(dp(92), self.W - dp(288))
        self:text(dp(53), dp(1), "ReadQuest", 18, { bold = true, boxh = dp(27), maxw = title_w })
        self:text(dp(53), dp(26), self:bcText("Carousel Home", "Carousel Home"), 13, { boxh = dp(22), c = "d", maxw = title_w })
        local badge_x, badge_w = self.W - dp(130) - M, dp(130)
        guide_targets.rank = { x = badge_x, y = dp(4), w = badge_w, h = dp(44) }
        local badge_stars = rankStarScore(rank_index, passport_mode and 16 or #Core.TITLES)
        self:round(badge_x, dp(4), badge_w, dp(44), dp(8), "l")
        self:text(badge_x + dp(2), dp(7), tostring(badge_stars) .. "★", 13,
            { bold = true, align = "center", boxw = dp(34), boxh = dp(34), maxw = dp(34) })
        self:text(badge_x + dp(39), dp(6), "LV " .. tostring(lv), 12,
            { bold = true, boxh = dp(17), maxw = badge_w - dp(44) })
        self:text(badge_x + dp(39), dp(25), Core.shorten(rank_name, 15), 8,
            { c = "d", boxh = dp(17), maxw = badge_w - dp(44) })
        self:hit(badge_x, dp(4), badge_w, dp(44), function()
            self.rank_popup = true; self.quick_controls_open = false; self:refresh("ui")
        end)
        local quick_x = badge_x - dp(43)
        guide_targets.quick_controls = { x = quick_x, y = dp(5), w = dp(40), h = dp(42) }
        drawHomeHeaderClock(self, dp(185), dp(9), quick_x - dp(7))
        self:round(quick_x, dp(7), dp(37), dp(37), dp(9), "l")
        self:icon(quick_x + dp(7), dp(14), dp(23), "sliders")
        self:hit(quick_x, dp(5), dp(40), dp(42), function() self:openQuickControls() end)
    else
        local badge_w = self.W < dp(700) and dp(152) or dp(200)
        local badge_x = self.W - badge_w - M
        if badge_x < dp(430) then
            local title_w = max(dp(100), badge_x - dp(66))
            self:text(dp(54), dp(1), "ReadQuest", 18, { bold = true, boxh = dp(25), maxw = title_w })
            self:text(dp(54), dp(26), self:bcText("Carousel Home", "Carousel Home"), 12, { c = "d", boxh = dp(20), maxw = title_w })
            local header_right = badge_x >= dp(420) and (badge_x - dp(43) - dp(7)) or (badge_x - dp(7))
            drawHomeHeaderClock(self, dp(185), dp(9), header_right)
        else
            self:text(dp(54), 0, "ReadQuest", 22, { bold = true, boxh = header_h, maxw = dp(145) })
            self:fill(dp(210), dp(10), 2, dp(34), "k")
            self:text(dp(230), 0, self:bcText("Carousel Home", "Carousel Home"), 21, { bold = true, boxh = header_h, maxw = badge_x - dp(294) })
            local quick_x = badge_x - dp(43)
            drawHomeHeaderClock(self, dp(405), dp(9), quick_x - dp(7))
        end
        guide_targets.rank = { x = badge_x, y = dp(5), w = badge_w, h = dp(44) }
        self:round(badge_x, dp(5), badge_w, dp(44), dp(8), "l")
        local badge_stars = rankStarScore(rank_index, passport_mode and 16 or #Core.TITLES)
        local badge_text_x = badge_x + (badge_w < dp(170) and dp(41) or dp(47))
        self:text(badge_x + dp(2), dp(8), tostring(badge_stars) .. "★", 14,
            { bold = true, align = "center", boxw = dp(36), boxh = dp(34), maxw = dp(36) })
        self:text(badge_text_x, dp(7), "LV " .. tostring(lv), 14,
            { bold = true, boxh = dp(18), maxw = badge_x + badge_w - badge_text_x - dp(5) })
        self:text(badge_text_x, dp(26), Core.shorten(rank_name, badge_w < dp(170) and 14 or 22), 9,
            { c = "d", boxh = dp(18), maxw = badge_x + badge_w - badge_text_x - dp(5) })
        self:hit(badge_x, dp(5), badge_w, dp(44), function()
            self.rank_popup = true; self.quick_controls_open = false; self:refresh("ui")
        end)
        if badge_x >= dp(420) then
            local quick_x = badge_x - dp(43)
            guide_targets.quick_controls = { x = quick_x, y = dp(5), w = dp(40), h = dp(42) }
            self:round(quick_x, dp(7), dp(37), dp(37), dp(9), "l")
            self:icon(quick_x + dp(7), dp(14), dp(23), "sliders")
            self:hit(quick_x, dp(5), dp(40), dp(42), function() self:openQuickControls() end)
        end
    end
    self:fill(0, header_h, self.W, 1, "k")

    -- Horizontal collection tabs, using the same filter state as classic Home.
    local tabs = {
        { "collection", self:bcText("Collection", "Bộ sưu tập"), "book", self:bcText("Collection", "Bộ sưu tập") },
        { "favorites", self:bcText("Favorites", "Yêu thích"), "star", self:bcText("Favorites", "Yêu thích") },
        { "tbr", "To Be Read", "bookmark", "TBR" },
        { "reading_again", "Reading Again", "refresh", self:bcText("Read Again", "Đọc lại") },
        { "series", self:bcText("Series", "Bộ sách"), "layers", self:bcText("Series", "Bộ sách") },
    }
    local tab_y = header_h + dp(3)
    local tab_w = (self.W - 2 * M) / #tabs
    -- Tabs are intentionally borderless as a group; only the active tab is filled.
    for i, tab in ipairs(tabs) do
        local tx = M + (i - 1) * tab_w
        local count = 0
        for path, r in pairs(records) do
            if r and not r.hidden and bcIsWithinHomeFolder(path, bc.home_folder) then
                if tab[1] == "favorites" and r.favorite then count = count + 1
                elseif tab[1] == "tbr" and r.tbr then count = count + 1
                elseif tab[1] == "reading_again" and (r.status == "finished" or r.status == "reading_again") then count = count + 1
                elseif tab[1] == "series" and r.series ~= "" then count = count + 1
                elseif tab[1] == "collection" then count = count + 1 end
            end
        end
        local tab_name = portrait and (tab[4] or tab[2]) or tab[2]
        local compact_name = ({ collection = self:bcText("All", "Tất cả"), favorites = self:bcText("Like", "Thích"),
            tbr = "TBR", reading_again = self:bcText("Again", "Đọc lại"), series = self:bcText("Series", "Bộ") })[tab[1]] or tab_name
        local label = (tab_w < dp(128) and compact_name or tab_name) .. " (" .. tostring(count) .. ")"
        local active = (self.bc_tab or "collection") == tab[1]
        if active then self:round(tx + dp(2), tab_y + dp(2), tab_w - dp(4), tab_h - dp(4), dp(8), "k") end
        if tab_w >= dp(150) then
            self:icon(tx + dp(13), tab_y + dp(12), dp(18), tab[3])
            self:text(tx + dp(38), tab_y + dp(2), label, 13,
                { bold = active, c = active and "w" or "k", align = "left", boxw = tab_w - dp(44), boxh = tab_h - dp(4), maxw = tab_w - dp(48) })
        else
            self:text(tx + dp(3), tab_y + dp(2), label, 12,
                { bold = active, c = active and "w" or "k", align = "center", boxw = tab_w - dp(6), boxh = tab_h - dp(4), maxw = tab_w - dp(10) })
        end
        if i > 1 then self:fill(tx, tab_y + dp(6), 1, tab_h - dp(12), "m") end
        self:hit(tx, tab_y, tab_w, tab_h, function()
            self.bc_tab = tab[1]
            if tab[1] == "collection" then
                self.bc_genre, self.bc_author, self.bc_series = nil, nil, nil
                self.bc_status, self.bc_custom_collection, self.bc_custom_folder, self.bc_search = nil, nil, nil, nil
                self:bcResetCarouselSelection()
            end
            self.page = 1
            self:refresh("ui")
        end)
    end
    guide_targets.categories = { x = M, y = tab_y, w = self.W - 2 * M, h = tab_h }

    local body_y = tab_y + tab_h + dp(3)
    -- Carousel Home uses the full vertical area down to the bottom navigation.
    -- Classic keeps its own body geometry; this change only affects the Beta
    -- carousel scene and makes room for taller thumbnail covers.
    local body_h = footer_y - body_y - dp(1)
    local sidebar_hidden = bc.sidebar_hidden == true
    local gap = dp(8)
    local sidebar_w = sidebar_hidden and 0 or (landscape and (self.W < dp(820) and dp(152) or dp(184)) or dp(174))
    local center_x = M + (sidebar_hidden and 0 or sidebar_w + gap)
    local center_w = self.W - center_x - M
    if not sidebar_hidden and center_w < dp(270) then
        sidebar_w = dp(138)
        center_x = M + sidebar_w + gap
        center_w = self.W - center_x - M
    end

    if not sidebar_hidden then
        guide_targets.sidebar = { x = M, y = body_y, w = sidebar_w, h = body_h }
        self:frame(M, body_y, sidebar_w, body_h, dp(12), 1, "w", "m")
        local side_y = body_y + dp(8)
        local side_row = landscape and (body_h < dp(280) and dp(26) or body_h < dp(360) and dp(29) or dp(34)) or dp(31)
        local function sideRow(label, count, active, callback, icon)
            if active then self:round(M + dp(5), side_y, sidebar_w - dp(10), side_row - dp(3), dp(8), "l") end
            if icon and Icons.has(icon) then self:icon(M + dp(8), side_y + dp(7), dp(18), icon) end
            local ix = icon and dp(32) or dp(10)
            self:text(M + ix, side_y, label, 13, { bold = active, boxh = side_row - dp(3), maxw = sidebar_w - ix - dp(34) })
            if count ~= nil then self:text(M + sidebar_w - dp(29), side_y, tostring(count), 11,
                { align = "right", boxw = dp(21), boxh = side_row - dp(3), c = "d" }) end
            self:hit(M + dp(4), side_y, sidebar_w - dp(8), side_row - dp(3), callback)
            side_y = side_y + side_row
        end
        local visible_genres = landscape and (body_h < dp(280) and 1 or body_h < dp(360) and 2 or 3) or 4
        local quick_tags, quick_seen = {}, {}
        if bc.quick_tags_customized then
            for _, pinned in ipairs(bc.quick_tags or {}) do
                for _, available_tag in ipairs(self.bc_genres or {}) do
                    if bcLower(available_tag) == bcLower(pinned) and not quick_seen[bcLower(available_tag)] then
                        quick_tags[#quick_tags + 1] = available_tag; quick_seen[bcLower(available_tag)] = true; break
                    end
                end
            end
        else
            for i = 1, min(visible_genres, #self.bc_genres) do
                quick_tags[#quick_tags + 1] = self.bc_genres[i]; quick_seen[bcLower(self.bc_genres[i])] = true
            end
        end
        local all_active = not self.bc_genre and not self.bc_author and not self.bc_series and not self.bc_status
            and not self.bc_custom_collection and not self.bc_custom_folder and (not self.bc_search or self.bc_search == "")
            and (self.bc_tab or "collection") == "collection"
        local all_books_count = #keys
        if type(bc.home_folder) == "string" and bc.home_folder ~= "" then
            local scoped_info = bc.library_folders[bc.home_folder]
            all_books_count = math.max(0, tonumber(scoped_info and scoped_info.book_count) or 0)
        end
        sideRow(self:bcText("All Books", "Tất cả sách"), all_books_count, all_active, function()
            self.bc_tab = "collection"
            self.bc_genre, self.bc_author, self.bc_series = nil, nil, nil
            self.bc_status, self.bc_custom_collection, self.bc_custom_folder, self.bc_search = nil, nil, nil, nil
            self:bcResetCarouselSelection()
            self.bc_popup = nil; self.page = 1; self:refresh("ui")
        end, "grid")
        for i = 1, min(visible_genres, #quick_tags) do
            local tag = quick_tags[i]
            sideRow(tag, genres[tag], self.bc_genre == tag, function() self.bc_genre = tag; self.page = 1; self:refresh("ui") end, bcGenreIcon(tag, i))
        end
        local has_unpinned = false
        for _, tag in ipairs(self.bc_genres or {}) do if not quick_seen[bcLower(tag)] then has_unpinned = true; break end end
        if #self.bc_genres > 0 or has_unpinned or #quick_tags > visible_genres or bc.quick_tags_customized then
            sideRow(self:bcText("More tags", "Thẻ khác") .. "  ›", nil, self.bc_genre ~= nil,
                function() self:bcPopup("genre") end, "dots")
        end
        side_y = side_y + dp(portrait and 2 or 5)
        self:fill(M + dp(12), side_y, sidebar_w - dp(24), 1, "m"); side_y = side_y + dp(portrait and 3 or 7)
        sideRow(self:bcText("Authors", "Tác giả") .. "  ›", nil, self.bc_author ~= nil,
            function() self:bcPopup("author") end, "book")
        sideRow(self:bcText("Series", "Bộ sách") .. "  ›", nil, self.bc_series ~= nil,
            function() self:bcPopup("series") end, "book")
        sideRow(self:bcText("Reading Status", "Trạng thái") .. "  ›", nil, self.bc_status ~= nil,
            function() self:bcPopup("status") end, "calendar")
        sideRow(self:bcText("My Collections", "Bộ sưu tập") .. "  ›", nil, self.bc_custom_collection ~= nil or self.bc_custom_folder ~= nil,
            function() self:bcPopup("custom_collection") end, "chest")
        local home_folder_path = tostring(bc.home_folder or "")
        local home_folder_name
        if home_folder_path == "" then
            home_folder_name = self:bcText("All folders", "Tất cả thư mục")
        else
            local home_info = bc.library_folders[home_folder_path] or {}
            home_folder_name = bc.library_folder_labels[home_folder_path] or home_info.relative
                or home_info.name or home_folder_path:match("([^/]+)$") or home_folder_path
        end
        sideRow(self:bcText("Home folder", "Thư mục Home") .. ": " .. tostring(home_folder_name), nil,
            home_folder_path ~= "", function() self:bcPopup("home_folder") end, "pack_settings_folder_home_outline")
        if portrait then
            local detail_y = side_y + dp(5)
            local detail_h = body_y + body_h - detail_y - dp(5)
            guide_targets.selected_book = { x = M, y = detail_y, w = sidebar_w, h = max(dp(40), detail_h) }
            self:bcDrawPortraitDetails(selected, M, detail_y, sidebar_w, detail_h)
        end
    end

    -- Toolbar: sidebar, search, sort, and one shared Home appearance chooser.
    local ctl_y, ctl_h = body_y + dp(1), dp(34)
    local side_toggle_w = dp(34)
    guide_targets.toolbar = { x = center_x, y = ctl_y, w = center_w, h = ctl_h }
    self:round(center_x, ctl_y, side_toggle_w, ctl_h, dp(8), "w")
    self:frame(center_x, ctl_y, side_toggle_w, ctl_h, dp(8), 1, "w", "m")
    self:icon(center_x + dp(8), ctl_y + dp(8), dp(18), sidebar_hidden and "sidebar_show" or "sidebar_hide")
    self:hit(center_x, ctl_y, side_toggle_w, ctl_h, function()
        bc.sidebar_hidden = not (bc.sidebar_hidden == true); P.dirty = true; P:save(); self:refresh("ui")
    end)
    local toolbar_x = center_x + side_toggle_w + dp(5)
    local toolbar_w = center_w - side_toggle_w - dp(5)
    local compact_toolbar = toolbar_w < dp(344)
    local sort_w = dp(compact_toolbar and 34 or 40)
    local style_w = dp(compact_toolbar and 30 or 36)
    local control_gaps = dp(compact_toolbar and 14 or 18)
    local search_min_w = dp(compact_toolbar and 58 or 70)
    local search_w = max(search_min_w, toolbar_w - sort_w - style_w - control_gaps)
    self:frame(toolbar_x, ctl_y, search_w, ctl_h, dp(8), 1, "w", "m")
    self:icon(toolbar_x + dp(8), ctl_y + dp(8), dp(18), "search")
    self:text(toolbar_x + dp(34), ctl_y, (self.bc_search and self.bc_search ~= "") and self.bc_search or self:bcText("Search books...", "Tìm sách..."), 13,
        { boxh = ctl_h, maxw = search_w - dp(40), c = self.bc_search and self.bc_search ~= "" and "k" or "d" })
    self:hit(toolbar_x, ctl_y, search_w, ctl_h, function() self:bcOpenSearch() end)
    guide_targets.search = { x = toolbar_x, y = ctl_y, w = search_w, h = ctl_h }
    local sort_x = toolbar_x + search_w + dp(5)
    self:button(sort_x, ctl_y, sort_w, ctl_h, "⇅", function() self:bcPopup("sort") end, { size = 18 })
    local style_x = sort_x + sort_w + dp(4)
    self:round(style_x, ctl_y, style_w, ctl_h, dp(8), "w")
    self:frame(style_x, ctl_y, style_w, ctl_h, dp(8), 1, "w", "m")
    self:icon(style_x + (style_w - dp(20)) / 2, ctl_y + dp(7), dp(20), "pack_settings_palette")
    self:hit(style_x, ctl_y, style_w, ctl_h, function() self:bcPopup("home_style") end)
    guide_targets.layouts = { x = style_x, y = ctl_y, w = style_w, h = ctl_h }

    local content_y = ctl_y + ctl_h + dp(5)
    -- The former 22dp status reservation was not used for a visible status
    -- line and created the large empty band below the thumbnail shelf. Reserve
    -- a warning line only when a scan warning actually needs to be displayed.
    local status_h = bc.last_scan_error and dp(22) or 0
    local status_y = body_y + body_h - status_h - dp(1)
    local content_bottom = status_h > 0 and (status_y - dp(2)) or (status_y - dp(1))
    local usable_h = max(dp(130), content_bottom - content_y)
    -- Keep the thumbnail shelf flush with the bottom navigation. The selected
    -- book's title/author/position now occupy a compact band at the bottom of
    -- the main carousel stage, rather than floating under a short cover.
    local carousel_h = max(dp(80), min(floor(usable_h * 0.72), usable_h - dp(34)))
    local shelf_y = content_y + carousel_h + dp(3)
    local shelf_h = max(dp(44), content_bottom - shelf_y - dp(1))
    guide_targets.books = { x = center_x, y = content_y, w = center_w, h = carousel_h }
    guide_targets.shelf = { x = center_x, y = shelf_y, w = center_w, h = shelf_h }

    -- Three-cover fan: neighbours are tilted and painted first; the chosen cover
    -- is drawn last so it remains visually dominant, as in the sketch. Center the
    -- fan vertically in the space above its fixed metadata band for balanced top
    -- and bottom breathing room on both sidebar layouts.
    local carousel_last_cover_index = selected_index or 0
    if selected then
        local position_y = content_y + carousel_h - dp(13)
        -- Compact the metadata band by a few dp. The saved vertical space is
        -- returned to the central cover so the fan fills the stage more evenly.
        local info_y = position_y - dp(32)
        local cover_top = content_y + dp(1)
        local cover_area_bottom = info_y - dp(3)
        local cover_area_h = max(dp(44), cover_area_bottom - cover_top)
        local max_main_h = cover_area_h
        -- The title/author band is more compact now, so use the recovered
        -- space for a slightly larger selected cover instead of leaving a gap.
        local main_w = min(center_w * (portrait and 0.65 or 0.54), max_main_h / 1.46)
        main_w = max(dp(28), main_w)
        local main_h = main_w * 1.46
        local main_x = center_x + (center_w - main_w) / 2
        local main_y = cover_top + max(0, (cover_area_h - main_h) / 2)
        -- With the sidebar hidden there is room to show both neighbours almost
        -- as large as the selected cover: exactly 5% smaller in each dimension.
        -- When the sidebar is visible, retain the narrower side-cover envelope so
        -- the fan does not intrude into the filter/details panel.
        local side_w = sidebar_hidden and (main_w * 0.95)
            or min(main_w * 0.90, center_w * 0.40)
        local side_h = sidebar_hidden and (main_h * 0.95) or (main_h * 0.96)
        -- Keep the three-cover fan visually complete at both list boundaries.
        -- At the beginning, place the next-next book on the left and the next
        -- book on the right. At the end, mirror that arrangement with the two
        -- immediately preceding books. Never duplicate a cover when the list
        -- contains fewer than three books.
        local left_index, right_index
        local filtered_count = #filtered
        if filtered_count >= 3 then
            if selected_index == 1 then
                left_index, right_index = 3, 2
            elseif selected_index == filtered_count then
                left_index, right_index = filtered_count - 1, filtered_count - 2
            else
                left_index, right_index = selected_index - 1, selected_index + 1
            end
        elseif filtered_count == 2 then
            if selected_index == 1 then right_index = 2 else left_index = 1 end
        end
        -- Track the last item represented by the three large covers. The
        -- quick shelf below must begin strictly after this window so it never
        -- repeats a cover already visible in the main carousel stage.
        carousel_last_cover_index = max(selected_index, left_index or selected_index, right_index or selected_index)
        local left_record = left_index and filtered[left_index] or nil
        local right_record = right_index and filtered[right_index] or nil
        if left_record then
            local side_x = main_x - side_w * 0.58
            local side_y = main_y + (main_h - side_h) / 2
            self:bcAddBookCover3D(left_record.book_key, side_x, side_y, side_w, side_h, -11)
            self:hit(side_x, side_y, side_w, side_h, function() self:bcBetaSelect(filtered, left_index) end)
        end
        if right_record then
            local side_x = main_x + main_w - side_w * 0.42
            local side_y = main_y + (main_h - side_h) / 2
            self:bcAddBookCover3D(right_record.book_key, side_x, side_y, side_w, side_h, 11)
            self:hit(side_x, side_y, side_w, side_h, function() self:bcBetaSelect(filtered, right_index) end)
        end
        self:bcAddBookCover3D(selected.book_key, main_x, main_y, main_w, main_h)
        -- Match Classic Home: show the reading percentage as a small badge on
        -- the upper-right corner of the cover, never as a progress bar below it.
        local pct = tostring(math.floor((tonumber(selected.progress) or 0) + 0.5)) .. "%"
        local pct_w, pct_h = dp(38), dp(20)
        self:round(main_x + main_w - pct_w - dp(4), main_y + dp(4), pct_w, pct_h, dp(6), "k")
        self:text(main_x + main_w - pct_w - dp(3), main_y + dp(4), pct, 10,
            { bold = true, c = "w", align = "center", boxw = pct_w - dp(2), boxh = pct_h })
        -- The main card is the selected book; tapping its cover or Open chip opens it.
        self:hit(main_x, main_y, main_w, main_h, function() self:bcOpenBook(selected.book_key) end)
        local open_h = dp(28)
        local open_label = self:bcText("OPEN", "MỞ")
        local max_open_w = max(dp(1), main_w - dp(10))
        local open_font = 9
        local label_width = measureCanvasTextWidth(open_label, open_font, true)
        while label_width + dp(34) > max_open_w and open_font > 7 do
            open_font = open_font - 1
            label_width = measureCanvasTextWidth(open_label, open_font, true)
        end
        local show_open = label_width + dp(34) <= max_open_w
        local open_w = show_open and min(max_open_w, max(dp(64), label_width + dp(34))) or min(max_open_w, dp(42))
        local open_x = main_x + main_w - open_w - dp(5)
        local open_y = main_y + main_h - open_h - dp(5)
        self:round(open_x, open_y, open_w, open_h, dp(7), "w")
        self:frame(open_x, open_y, open_w, open_h, dp(7), 2, "w", "k")
        if show_open then
            self:icon(open_x + dp(5), open_y + dp(6), dp(15), "book", "k")
            self:text(open_x + dp(21), open_y, open_label, open_font,
                { bold = true, c = "k", align = "center", boxw = max(dp(1), open_w - dp(25)), boxh = open_h, maxw = max(dp(1), open_w - dp(25)) })
        else
            self:icon(open_x + (open_w - dp(15)) / 2, open_y + dp(6), dp(15), "book", "k")
        end
        self:hit(open_x, open_y, open_w, open_h, function() self:bcOpenBook(selected.book_key) end)

        local info_x, info_w = center_x + dp(6), max(dp(20), center_w - dp(12))
        -- Anchor title and author immediately above the live position counter.
        -- This removes the large blank band when the cover is narrower than the
        -- available stage, while the cover itself is centered in its own area.
        self:text(info_x, info_y, selected.title, 12,
            { bold = true, align = "center", boxw = info_w, boxh = dp(16), maxw = info_w })
        local author_text = bcRecordAuthor(selected, self:bcText("Unknown author", "Chưa rõ tác giả"))
        self:text(info_x, info_y + dp(16), author_text, 10,
            { c = "d", align = "center", boxw = info_w, boxh = dp(13), maxw = info_w })
        guide_targets.selected_book = { x = info_x, y = info_y, w = info_w, h = dp(31) }

        local arrow_y = main_y + (main_h - dp(38)) / 2
        self:button(center_x + dp(2), arrow_y, dp(34), dp(38), "‹", function()
            self:bcBetaSelect(filtered, selected_index - 1)
        end, { size = 24, style = selected_index > 1 and "outline" or "disabled", r = dp(8) })
        self:button(center_x + center_w - dp(36), arrow_y, dp(34), dp(38), "›", function()
            self:bcBetaSelect(filtered, selected_index + 1)
        end, { size = 24, style = selected_index < #filtered and "outline" or "disabled", r = dp(8) })

        -- Show the selected position immediately under the title/author band,
        -- where the old five-dot indicator lived.
        self:text(center_x + (center_w - dp(90)) / 2, position_y,
            tostring(selected_index) .. "/" .. tostring(#filtered), 10,
            { c = "d", bold = true, align = "center", boxw = dp(90), boxh = dp(16), maxw = dp(90) })
    else
        local empty_y = content_y + carousel_h * 0.30
        if self.bc_custom_collection and bc.collections[self.bc_custom_collection] then
            self:icon(center_x + (center_w - dp(38)) / 2, empty_y, dp(38), "book", "m")
            self:text(center_x + dp(8), empty_y + dp(48), self:bcText("This collection is empty", "Bộ sưu tập này chưa có sách"), 14,
                { bold = true, align = "center", boxw = center_w - dp(16), maxw = center_w - dp(16) })
            local add_w = min(center_w - dp(36), dp(230))
            self:button(center_x + (center_w - add_w) / 2, empty_y + dp(82), add_w, dp(42),
                "+ " .. self:bcText("Add books", "Thêm sách"), function()
                    self:bcStartAddBooks(self.bc_custom_collection)
                end, { size = 14, bold = true, style = "solid", r = dp(9) })
        else
            self:icon(center_x + (center_w - dp(32)) / 2, empty_y, dp(32), "book", "m")
            self:text(center_x + dp(8), empty_y + dp(42), self:bcText("No books in this view", "Không có sách trong chế độ xem này"), 13,
                { c = "d", align = "center", boxw = center_w - dp(16), maxw = center_w - dp(16) })
        end
    end

    -- Cover-only quick shelf. The three large carousel covers are the current
    -- main window; quick thumbnails begin after the last book in that window,
    -- so no cover is repeated between the large stage and the shelf. Keep the
    -- existing capacity of three thumbnails with the sidebar visible and four
    -- when it is hidden.
    local shelf_nav_w, shelf_nav_h, shelf_nav_gap = dp(22), dp(32), dp(2)
    local shelf_x = center_x + shelf_nav_w + shelf_nav_gap
    local shelf_w = max(dp(20), center_w - (shelf_nav_w + shelf_nav_gap) * 2)
    local thumb_target = sidebar_hidden and 4 or 3
    local start_index = max(1, carousel_last_cover_index + 1)
    local thumb_count = min(thumb_target, max(0, #filtered - start_index + 1))
    if thumb_count > 0 then
        local thumb_gap = dp(2)
        local cell_w = (shelf_w - thumb_gap * (thumb_count - 1)) / thumb_count
        for slot = 1, thumb_count do
            local index = start_index + slot - 1
            local record = filtered[index]
            local cell_x = shelf_x + (slot - 1) * (cell_w + thumb_gap)
            -- None of these shelf covers is part of the large three-cover window.
            -- Let each cover occupy almost the whole shelf height. A tiny 6%
            -- width allowance makes the row feel full without large gaps.
            local max_thumb_h = max(dp(36), shelf_h - dp(4))
            local cover_w = min(cell_w * 1.06, max_thumb_h / 1.46, dp(180))
            local cover_h = cover_w * 1.46
            local cover_x = cell_x + (cell_w - cover_w) / 2
            local cover_y = shelf_y + (shelf_h - cover_h) / 2
            self:bcAddBookCover3D(record.book_key, cover_x, cover_y, cover_w, cover_h)
            self:hit(cell_x, shelf_y, cell_w, shelf_h, function() self:bcBetaSelect(filtered, index) end)
        end

        local shelf_nav_y = shelf_y + (shelf_h - shelf_nav_h) / 2
        local left_icon = dp(19)
        self:icon(center_x + (shelf_nav_w - left_icon) / 2, shelf_nav_y + (shelf_nav_h - left_icon) / 2,
            left_icon, "pack_skip_left")
        self:hit(center_x, shelf_nav_y, shelf_nav_w, shelf_nav_h, function()
            self:bcBetaSelect(filtered, 1)
        end)
        local last_nav_x = center_x + center_w - shelf_nav_w
        self:icon(last_nav_x + (shelf_nav_w - left_icon) / 2, shelf_nav_y + (shelf_nav_h - left_icon) / 2,
            left_icon, "pack_skip_right")
        self:hit(last_nav_x, shelf_nav_y, shelf_nav_w, shelf_nav_h, function()
            self:bcBetaSelect(filtered, #filtered)
        end)
    end

    if bc.last_scan_error then
        self:text(center_x, status_y - dp(19), self:bcText("Library scan warning: ", "Cảnh báo quét thư viện: ") .. tostring(bc.last_scan_error), 9,
            { c = "d", align = "center", boxw = center_w, maxw = center_w })
    end

    -- Bottom navigation is identical to the stable Home.
    guide_targets.footer = { x = 0, y = footer_y, w = self.W, h = footer_h }
    self:fill(0, footer_y, self.W, 1, "k")
    local nav = {
        { self:bcText("Reader", "Độc giả"), "reader_passport", "book" },
        { self:bcText("Settings", "Cài đặt"), "home", "gear" },
    }
    local custom = bc.nav_plugins or {}
    for i = 1, min(#custom, 2) do
        local item = custom[i]
        nav[#nav + 1] = { item.label or item.plugin, item, Icons.has(item.icon) and item.icon or "book", true }
    end
    if #custom > 2 then nav[#nav + 1] = { self:bcText("More", "Thêm"), "navigation_settings", "dots" } end
    local nw = self.W / #nav
    local show_nav_labels = bc.show_nav_labels ~= false
    for i, item in ipairs(nav) do
        local nx = (i - 1) * nw
        if portrait then
            if show_nav_labels then
                self:icon(nx + (nw - dp(20)) / 2, footer_y + dp(3), dp(20), item[3])
                self:text(nx + dp(2), footer_y + dp(26), item[1], 11,
                    { boxw = nw - dp(4), boxh = dp(23), align = "center", maxw = nw - dp(6) })
            else
                local icon_size = dp(29)
                self:icon(nx + (nw - icon_size) / 2, footer_y + (footer_h - icon_size) / 2, icon_size, item[3])
            end
        else
            if show_nav_labels then
                self:icon(nx + dp(9), footer_y + dp(11), dp(24), item[3])
                self:text(nx + dp(39), footer_y, item[1], 13, { boxh = footer_h, maxw = nw - dp(42) })
            else
                local icon_size = dp(30)
                self:icon(nx + (nw - icon_size) / 2, footer_y + (footer_h - icon_size) / 2, icon_size, item[3])
            end
        end
        if i > 1 then self:fill(nx, footer_y + dp(8), 1, footer_h - dp(16), "m") end
        self:hit(nx, footer_y, nw, footer_h, function()
            if type(item[2]) == "table" then self:bcRunPluginShortcut(item[2])
            elseif item[2] == "navigation_settings" then self:go("navigation_settings")
            else
                if item[2] == "reader_passport" then self.back_screen = "book_collection" end
                self:go(item[2])
            end
        end)
    end
end

-- Toggle Gallery's immersive 3x3 cover-only view. The same filtered list is
-- reused; only page capacity and visible controls change.
function Hub:getHomeFullscreenStyle()
    if self.screen ~= "book_collection" then return nil end
    local style = self._rq_home_fullscreen_style
    if not style and self._rq_gallery_fullscreen then style = "gallery" end
    if style ~= "gallery" and style ~= "tree" and style ~= "bookshelf" then return nil end
    if self:bcState().home_style ~= style then return nil end
    return style
end

function Hub:drawHomeFullscreenPalette(guide_targets)
    -- Floating scoreboard: battery on the left, clock between battery and
    -- Palette, and a larger Palette hit target on the right. No header row or
    -- reserved cover area is added; all controls overlay the first book row.
    local margin = dp(11)
    local status_h = dp(27)
    local status_y = dp(10)
    local battery_x = margin
    local battery_w = dp(61)
    local palette_size = dp(43)
    local palette_x = self.W - margin - palette_size
    local palette_y = dp(9)

    local status_time, _, battery_percent = getQuickStatus()
    local battery_text = battery_percent or "--%"
    self:round(battery_x, status_y, battery_w, status_h, dp(6), "w")
    self:frame(battery_x, status_y, battery_w, status_h, dp(6), 1, "w", "m")
    self:icon(battery_x + dp(5), status_y + dp(6), dp(15), "battery")
    local _, _, battery_item = self:text(battery_x + dp(23), status_y + dp(1), battery_text, 11,
        { bold = true, boxw = battery_w - dp(26), boxh = status_h - dp(2),
            maxw = battery_w - dp(26), align = "center" })

    -- Center the clock in the free span between the battery tag and Palette.
    local clock_w = dp(54)
    local free_left = battery_x + battery_w + dp(5)
    local free_right = palette_x - dp(5)
    local free_w = max(dp(20), free_right - free_left)
    clock_w = min(clock_w, free_w)
    local clock_x = floor(free_left + (free_w - clock_w) / 2)
    self:round(clock_x, status_y, clock_w, status_h, dp(6), "w")
    self:frame(clock_x, status_y, clock_w, status_h, dp(6), 1, "w", "m")
    local _, _, clock_item = self:text(clock_x + dp(1), status_y + dp(1), status_time, 13,
        { bold = true, boxw = clock_w - dp(2), boxh = status_h - dp(2),
            maxw = clock_w - dp(2), align = "center" })

    self:round(palette_x, palette_y, palette_size, palette_size, dp(9), "w")
    self:frame(palette_x, palette_y, palette_size, palette_size, dp(9), 1, "w", "m")
    local palette_icon = dp(25)
    self:icon(palette_x + (palette_size - palette_icon) / 2,
        palette_y + (palette_size - palette_icon) / 2, palette_icon, "pack_settings_palette")
    self:hit(palette_x, palette_y, palette_size, palette_size, function() self:bcPopup("home_style") end)

    self._rq_home_fullscreen_status_items = {
        battery = battery_item,
        time = clock_item,
    }
    if guide_targets then
        guide_targets.layouts = { x = palette_x, y = palette_y, w = palette_size, h = palette_size }
        guide_targets.fullscreen_status = { x = battery_x, y = status_y,
            w = clock_x + clock_w - battery_x, h = status_h }
    end
end

function Hub:toggleHomeFullscreen(style)
    if self.screen ~= "book_collection" then return false end
    style = style or self:bcState().home_style
    if style ~= "gallery" and style ~= "tree" and style ~= "bookshelf" then return false end
    if self:bcState().home_style ~= style then return false end

    local entering = self:getHomeFullscreenStyle() ~= style
    if style == "gallery" then
        -- Gallery changes from twelve covers to nine; preserve the first item
        -- currently visible when entering or leaving immersive mode.
        local filtered = self._rq_home_filtered or {}
        local old_capacity = entering and 12 or 9
        local new_capacity = entering and 9 or 12
        local first_index = max(1, ((tonumber(self.page) or 1) - 1) * old_capacity + 1)
        local page_count = max(1, math.ceil(#filtered / new_capacity))
        self.page = clamp(math.ceil(first_index / new_capacity), 1, page_count)
    end
    self._rq_home_fullscreen_style = entering and style or nil
    self._rq_gallery_fullscreen = style == "gallery" and entering or nil
    if entering then
        self.quick_controls_open = false
        self.rank_popup = nil
        self._rank_cover_offset = nil
        self._rank_cover_count = nil
    end
    self:refresh("full")
    return true
end

function Hub:toggleGalleryFullscreen()
    return self:toggleHomeFullscreen("gallery")
end

function Hub:build_book_collection_gallery_fullscreen(filtered, guide_targets)
    -- Only the Palette floats over the top-right corner. The nine covers use
    -- the full screen from the first pixel; there is no reserved control strip.
    local content_x, content_y = 0, 0
    local content_w = max(dp(1), self.W)
    local content_h = max(dp(1), self.H)
    local columns, rows, per_page = 3, 3, 9
    self._rq_home_per_page = per_page
    self.npages = max(1, math.ceil(#filtered / per_page))
    self.page = clamp(self.page or 1, 1, self.npages)
    local first = (self.page - 1) * per_page + 1
    local last = min(#filtered, first + per_page - 1)
    local gap_x, gap_y = dp(2), dp(2)
    local cell_w = (content_w - gap_x * (columns - 1)) / columns
    local cell_h = (content_h - gap_y * (rows - 1)) / rows
    guide_targets.books = { x = content_x, y = content_y, w = content_w, h = content_h }

    for i = first, last do
        local local_index = i - first
        local col, row = local_index % columns, floor(local_index / columns)
        local cell_x = content_x + col * (cell_w + gap_x)
        local cell_y = content_y + row * (cell_h + gap_y)
        local record = filtered[i]
        local cover_w = min(cell_w - dp(2), (cell_h - dp(2)) / 1.46)
        local cover_h = cover_w * 1.46
        local cover_x = cell_x + (cell_w - cover_w) / 2
        local cover_y = cell_y + (cell_h - cover_h) / 2
        self:bcAddBookCover3D(record.book_key, cover_x, cover_y, cover_w, cover_h)
        -- Keep the reading percentage visible in immersive Gallery mode too.
        -- Bottom-left placement avoids the familiar upper-right cover badge and
        -- stays inside the cover silhouette without reserving layout space.
        local progress = floor((tonumber(record.progress) or 0) + 0.5)
        local badge_w, badge_h = dp(36), dp(19)
        local badge_x = cover_x + dp(4)
        local badge_y = cover_y + cover_h - badge_h - dp(5)
        self:round(badge_x, badge_y, badge_w, badge_h, dp(5), "k")
        self:text(badge_x + dp(1), badge_y, tostring(progress) .. "%", 9,
            { bold = true, c = "w", align = "center", boxw = badge_w - dp(2), boxh = badge_h })
        self:hit(cell_x, cell_y, cell_w, cell_h, function()
            self.bc_selected = record.book_key
            self:bcOpenBook(record.book_key)
        end)
    end
    -- Draw Palette last so it floats above the book cover in the top-right cell.
    self:drawHomeFullscreenPalette(guide_targets)
end

-- Cover-only Home experiment for portrait e-readers.  It reuses the same
-- records and filter pipeline as Classic/Carousel; only the presentation and
-- placement of the controls differ.  Four covers per row x three rows gives
-- twelve books per page, with the sidebar and top filter strip removed.
function Hub:build_book_collection_gallery(keys, records, genres, filtered)
    local P, bc = self.plugin, self:bcState()
    local guide_targets = {}
    self._rq_home_guide_targets = guide_targets
    local portrait = self.W <= self.H * 1.05
    local M = dp(5)
    if self:getHomeFullscreenStyle() == "gallery" then
        self:build_book_collection_gallery_fullscreen(filtered, guide_targets)
        return
    end
    local header_h = dp(54)
    local footer_h = portrait and dp(54) or dp(48)
    local footer_y = self.H - footer_h
    guide_targets.header = { x = 0, y = 0, w = self.W, h = header_h }

    -- Keep the established ReadQuest header and Reader Passport rank badge.
    self:fill(0, 0, self.W, header_h, "w")
    self:icon(M + dp(4), dp(12), dp(29), "book")
    local passport_mode = P.isReaderPassportMode and P:isReaderPassportMode() or false
    local lv, rank_index, rank_name
    if passport_mode then
        local passport_status = P:getReaderPassportStatus(keys, records) or {}
        lv = tonumber(passport_status.rank) or 0
        rank_index = tonumber(passport_status.rank_index) or 1
        rank_name = passport_status.name or self:bcText("New reader", "Người mới bắt đầu")
    else
        lv = Core.levelInfo(P.state.exp)
        rank_index = Core.titleIndex(lv)
        rank_name = I18N.titleName(self:lang(), rank_index)
    end
    local palette_button_w, palette_button_h = dp(36), dp(38)
    local palette_button_x = self.W - M - palette_button_w
    self:round(palette_button_x, dp(7), palette_button_w, palette_button_h, dp(9), "l")
    self:frame(palette_button_x, dp(7), palette_button_w, palette_button_h, dp(9), 1, "l", "m")
    self:icon(palette_button_x + dp(8), dp(15), dp(20), "pack_settings_palette")
    self:hit(palette_button_x, dp(5), palette_button_w, dp(42), function() self:bcPopup("home_style") end)
    guide_targets.layouts = { x = palette_button_x, y = dp(5), w = palette_button_w, h = dp(42) }

    if portrait then
        local badge_w = dp(130)
        local badge_x = palette_button_x - dp(5) - badge_w
        local quick_x = badge_x - dp(43)
        local title_w = max(dp(92), min(self.W - dp(328), quick_x - dp(62)))
        self:text(dp(53), dp(1), "ReadQuest", 18, { bold = true, boxh = dp(27), maxw = title_w })
        self:text(dp(53), dp(26), self:bcText("Gallery Home", "Gallery Home"), 13,
            { boxh = dp(22), c = "d", maxw = title_w })
        guide_targets.rank = { x = badge_x, y = dp(4), w = badge_w, h = dp(44) }
        self:round(badge_x, dp(4), badge_w, dp(44), dp(8), "l")
        self:text(badge_x + dp(2), dp(7), tostring(rankStarScore(rank_index, passport_mode and 16 or #Core.TITLES)) .. "★", 13,
            { bold = true, align = "center", boxw = dp(34), boxh = dp(34), maxw = dp(34) })
        self:text(badge_x + dp(39), dp(6), "LV " .. tostring(lv), 12,
            { bold = true, boxh = dp(17), maxw = badge_w - dp(44) })
        self:text(badge_x + dp(39), dp(25), Core.shorten(rank_name, 15), 8,
            { c = "d", boxh = dp(17), maxw = badge_w - dp(44) })
        self:hit(badge_x, dp(4), badge_w, dp(44), function()
            self.rank_popup = true
            self.quick_controls_open = false
            self:refresh("ui")
        end)
        guide_targets.quick_controls = { x = quick_x, y = dp(5), w = dp(40), h = dp(42) }
        drawHomeHeaderClock(self, dp(185), dp(9), quick_x - dp(7))
        self:round(quick_x, dp(7), dp(37), dp(37), dp(9), "l")
        self:icon(quick_x + dp(7), dp(14), dp(23), "sliders")
        self:hit(quick_x, dp(5), dp(40), dp(42), function() self:openQuickControls() end)
    else
        local badge_w = self.W < dp(700) and dp(152) or dp(200)
        local badge_x = palette_button_x - dp(5) - badge_w
        if badge_x < dp(430) then
            local title_w = max(dp(100), badge_x - dp(66))
            self:text(dp(54), dp(1), "ReadQuest", 18, { bold = true, boxh = dp(25), maxw = title_w })
            self:text(dp(54), dp(26), self:bcText("Gallery Home", "Gallery Home"), 12,
                { c = "d", boxh = dp(20), maxw = title_w })
            drawHomeHeaderClock(self, dp(185), dp(9), badge_x - dp(50))
        else
            self:text(dp(54), 0, "ReadQuest", 22, { bold = true, boxh = header_h, maxw = dp(145) })
            self:fill(dp(210), dp(10), 2, dp(34), "k")
            self:text(dp(230), 0, self:bcText("Gallery Home", "Gallery Home"), 21,
                { bold = true, boxh = header_h, maxw = badge_x - dp(294) })
            drawHomeHeaderClock(self, dp(405), dp(9), badge_x - dp(50))
        end
        guide_targets.rank = { x = badge_x, y = dp(5), w = badge_w, h = dp(44) }
        self:round(badge_x, dp(5), badge_w, dp(44), dp(8), "l")
        local badge_text_x = badge_x + (badge_w < dp(170) and dp(41) or dp(47))
        self:text(badge_x + dp(2), dp(8), tostring(rankStarScore(rank_index, passport_mode and 16 or #Core.TITLES)) .. "★", 14,
            { bold = true, align = "center", boxw = dp(36), boxh = dp(34), maxw = dp(36) })
        self:text(badge_text_x, dp(7), "LV " .. tostring(lv), 14,
            { bold = true, boxh = dp(18), maxw = badge_x + badge_w - badge_text_x - dp(5) })
        self:text(badge_text_x, dp(26), Core.shorten(rank_name, badge_w < dp(170) and 14 or 22), 9,
            { c = "d", boxh = dp(18), maxw = badge_x + badge_w - badge_text_x - dp(5) })
        self:hit(badge_x, dp(5), badge_w, dp(44), function()
            self.rank_popup = true
            self.quick_controls_open = false
            self:refresh("ui")
        end)
        if badge_x >= dp(420) then
            local quick_x = badge_x - dp(43)
            guide_targets.quick_controls = { x = quick_x, y = dp(5), w = dp(40), h = dp(42) }
            self:round(quick_x, dp(7), dp(37), dp(37), dp(9), "l")
            self:icon(quick_x + dp(7), dp(14), dp(23), "sliders")
            self:hit(quick_x, dp(5), dp(40), dp(42), function() self:openQuickControls() end)
        end
    end
    self:fill(0, header_h, self.W, 1, "k")

    -- The gallery deliberately uses all available width and keeps the stored
    -- Classic sidebar preference untouched. Only this presentation hides it.
    local content_x = M
    local content_y = header_h + dp(3)
    local content_w = self.W - M * 2
    local content_h = max(dp(120), footer_y - content_y - dp(2))
    local columns, rows, per_page = 4, 3, 12
    self._rq_home_per_page = per_page
    guide_targets.books = { x = content_x, y = content_y, w = content_w, h = content_h }
    local pages = max(1, math.ceil(#filtered / per_page))
    self.npages = pages
    self.page = clamp(self.page or 1, 1, pages)
    local first = (self.page - 1) * per_page + 1
    local last = min(#filtered, first + per_page - 1)
    local gap_x, gap_y = dp(4), dp(3)
    local cell_w = (content_w - gap_x * (columns - 1)) / columns
    local cell_h = (content_h - gap_y * (rows - 1)) / rows
    local hide_gallery_metadata = P.state.cfg and P.state.cfg.hide_book_grid_metadata == true
    local gallery_label_h = hide_gallery_metadata and dp(1) or dp(16)

    for i = first, last do
        local local_index = i - first
        local col, row = local_index % columns, floor(local_index / columns)
        local cell_x = content_x + col * (cell_w + gap_x)
        local cell_y = content_y + row * (cell_h + gap_y)
        local record = filtered[i]
        local cover_area_h = max(dp(24), cell_h - gallery_label_h - dp(2))
        local cover_w = min(cell_w - dp(3), cover_area_h / 1.46)
        local cover_h = cover_w * 1.46
        local cover_x = cell_x + (cell_w - cover_w) / 2
        local cover_y = cell_y + max(0, (cover_area_h - cover_h) / 2)
        self:bcAddBookCover3D(record.book_key, cover_x, cover_y, cover_w, cover_h)
        if not hide_gallery_metadata then
            -- Keep Gallery visually cover-led: show only a compact title line;
            -- author labels stay hidden because the four-column cells are narrow.
            local title = Core.shorten(record.title or "", 18)
            self:text(cell_x + dp(2), cell_y + cell_h - dp(16), title, 9,
                { bold = true, align = "center", boxw = cell_w - dp(4), boxh = dp(14), maxw = cell_w - dp(6) })
        end
        local progress = floor((tonumber(record.progress) or 0) + 0.5)
        if progress > 0 then
            local badge_w, badge_h = dp(34), dp(18)
            self:round(cover_x + cover_w - badge_w - dp(5), cover_y + dp(5), badge_w, badge_h, dp(5), "k")
            self:text(cover_x + cover_w - badge_w - dp(4), cover_y + dp(5), tostring(progress) .. "%", 9,
                { bold = true, c = "w", align = "center", boxw = badge_w - dp(2), boxh = badge_h })
        end
        self:hit(cell_x, cell_y, cell_w, cell_h, function()
            self.bc_selected = record.book_key
            self:bcOpenBook(record.book_key)
        end)
    end

    if #filtered == 0 then
        self:icon(content_x + (content_w - dp(34)) / 2, content_y + content_h / 2 - dp(22), dp(34), "book", "m")
        self:text(content_x + dp(8), content_y + content_h / 2 + dp(16),
            self:bcText("No books match these filters", "Không có sách phù hợp với bộ lọc"), 13,
            { c = "d", align = "center", boxw = content_w - dp(16), maxw = content_w - dp(16) })
    end

    -- Keep the existing navigation plugins centered. The two edge zones from
    -- the design sketch host the filter drawer (left) and page controls (right).
    guide_targets.footer = { x = 0, y = footer_y, w = self.W, h = footer_h }
    self:fill(0, footer_y, self.W, 1, "k")
    local nav = {
        { self:bcText("Reader", "Độc giả"), "reader_passport", "book" },
        { self:bcText("Settings", "Cài đặt"), "home", "gear" },
    }
    local custom = bc.nav_plugins or {}
    for i = 1, min(#custom, 2) do
        local item = custom[i]
        nav[#nav + 1] = { item.label or item.plugin, item, Icons.has(item.icon) and item.icon or "book", true }
    end
    if #custom > 2 then nav[#nav + 1] = { self:bcText("More", "Thêm"), "navigation_settings", "dots" } end

    local left_zone, right_zone = dp(84), dp(96)
    local nav_start, nav_end = left_zone, self.W - right_zone
    local nav_w = max(dp(32), (nav_end - nav_start) / #nav)
    local show_nav_labels = bc.show_nav_labels ~= false
    for i, item in ipairs(nav) do
        local nx = nav_start + (i - 1) * nav_w
        if portrait then
            if show_nav_labels then
                self:icon(nx + (nav_w - dp(20)) / 2, footer_y + dp(3), dp(20), item[3])
                self:text(nx + dp(2), footer_y + dp(26), item[1], 10,
                    { boxw = nav_w - dp(4), boxh = dp(23), align = "center", maxw = nav_w - dp(6) })
            else
                local icon_size = dp(29)
                self:icon(nx + (nav_w - icon_size) / 2, footer_y + (footer_h - icon_size) / 2, icon_size, item[3])
            end
        else
            if show_nav_labels then
                self:icon(nx + dp(7), footer_y + dp(11), dp(24), item[3])
                self:text(nx + dp(35), footer_y, item[1], 12, { boxh = footer_h, maxw = nav_w - dp(38) })
            else
                local icon_size = dp(30)
                self:icon(nx + (nav_w - icon_size) / 2, footer_y + (footer_h - icon_size) / 2, icon_size, item[3])
            end
        end
        if i > 1 then self:fill(nx, footer_y + dp(8), 1, footer_h - dp(16), "m") end
        self:hit(nx, footer_y, nav_w, footer_h, function()
            if type(item[2]) == "table" then self:bcRunPluginShortcut(item[2])
            elseif item[2] == "navigation_settings" then self:go("navigation_settings")
            else
                if item[2] == "reader_passport" then self.back_screen = "book_collection" end
                self:go(item[2])
            end
        end)
    end

    local menu_x, menu_y, menu_w, menu_h = dp(4), footer_y + dp(6), dp(36), dp(42)
    self:round(menu_x, menu_y, menu_w, menu_h, dp(9), "l")
    self:frame(menu_x, menu_y, menu_w, menu_h, dp(9), 1, "l", "m")
    self:icon(menu_x + dp(7), menu_y + dp(9), dp(22), "pack_reader_controls_profiles")
    self:hit(menu_x - dp(2), footer_y, menu_w + dp(4), footer_h, function() self:bcPopup("gallery_menu") end)
    guide_targets.gallery_menu = { x = menu_x - dp(2), y = footer_y, w = menu_w + dp(4), h = footer_h }

    local fullscreen_x = menu_x + menu_w + dp(4)
    self:round(fullscreen_x, menu_y, menu_w, menu_h, dp(9), "l")
    self:frame(fullscreen_x, menu_y, menu_w, menu_h, dp(9), 1, "l", "m")
    self:icon(fullscreen_x + dp(8), menu_y + dp(9), dp(20), "expand")
    self:hit(fullscreen_x - dp(1), footer_y, menu_w + dp(2), footer_h, function()
        self:toggleGalleryFullscreen()
    end)
    guide_targets.gallery_fullscreen_toggle = {
        x = fullscreen_x - dp(1), y = footer_y, w = menu_w + dp(2), h = footer_h,
    }

    local pager_x = self.W - right_zone + dp(2)
    local pager_y = footer_y + dp(10)
    local arrow_w, page_w, pager_h = dp(26), dp(37), dp(34)
    self:button(pager_x, pager_y, arrow_w, pager_h, "‹", function()
        if self.page > 1 then self:prevPage() end
    end, { size = 20, style = self.page > 1 and "outline" or "disabled" })
    self:text(pager_x + arrow_w, pager_y, tostring(self.page) .. "/" .. tostring(pages), 10,
        { align = "center", boxw = page_w, boxh = pager_h, c = "d" })
    self:button(pager_x + arrow_w + page_w, pager_y, arrow_w, pager_h, "›", function()
        if self.page < pages then self:nextPage() end
    end, { size = 20, style = self.page < pages and "outline" or "disabled" })
    guide_targets.gallery_pager = { x = pager_x, y = pager_y, w = arrow_w * 2 + page_w, h = pager_h }
end


-- Tree Library Home: the first four books in the active filtered/sorted list
-- remain large at the foot of the tree; the following books are browsed on
-- alternating branch shelves. This is presentation-only and reuses the exact
-- Book Collection records, filters, cover cache and open-book path.
function Hub:build_book_collection_tree(keys, records, genres, filtered)
    local P, bc = self.plugin, self:bcState()
    local guide_targets = {}
    self._rq_home_guide_targets = guide_targets
    local portrait = self.W <= self.H * 1.05
    local M = dp(5)
    local fullscreen = self:getHomeFullscreenStyle() == "tree"
    local header_h = fullscreen and 0 or dp(54)
    local footer_h = fullscreen and 0 or (portrait and dp(54) or dp(48))
    local footer_y = self.H - footer_h
    if not fullscreen then
        guide_targets.header = { x = 0, y = 0, w = self.W, h = header_h }

    -- Match Gallery's uncluttered header, preserving rank and Quick Controls.
    self:fill(0, 0, self.W, header_h, "w")
    self:icon(M + dp(4), dp(12), dp(29), "book")
    local passport_mode = P.isReaderPassportMode and P:isReaderPassportMode() or false
    local lv, rank_index, rank_name
    if passport_mode then
        local passport_status = P:getReaderPassportStatus(keys, records) or {}
        lv = tonumber(passport_status.rank) or 0
        rank_index = tonumber(passport_status.rank_index) or 1
        rank_name = passport_status.name or self:bcText("New reader", "Người mới bắt đầu")
    else
        lv = Core.levelInfo(P.state.exp)
        rank_index = Core.titleIndex(lv)
        rank_name = I18N.titleName(self:lang(), rank_index)
    end
    local palette_button_w, palette_button_h = dp(36), dp(38)
    local palette_button_x = self.W - M - palette_button_w
    self:round(palette_button_x, dp(7), palette_button_w, palette_button_h, dp(9), "l")
    self:frame(palette_button_x, dp(7), palette_button_w, palette_button_h, dp(9), 1, "l", "m")
    self:icon(palette_button_x + dp(8), dp(15), dp(20), "pack_settings_palette")
    self:hit(palette_button_x, dp(5), palette_button_w, dp(42), function() self:bcPopup("home_style") end)
    guide_targets.layouts = { x = palette_button_x, y = dp(5), w = palette_button_w, h = dp(42) }

    if portrait then
        local badge_w = dp(130)
        local badge_x = palette_button_x - dp(5) - badge_w
        local quick_x = badge_x - dp(43)
        local title_w = max(dp(92), min(self.W - dp(328), quick_x - dp(62)))
        self:text(dp(53), dp(1), "ReadQuest", 18, { bold = true, boxh = dp(27), maxw = title_w })
        self:text(dp(53), dp(26), self:bcText("Tree Home", "Tree Home"), 13,
            { boxh = dp(22), c = "d", maxw = title_w })
        guide_targets.rank = { x = badge_x, y = dp(4), w = badge_w, h = dp(44) }
        self:round(badge_x, dp(4), badge_w, dp(44), dp(8), "l")
        self:text(badge_x + dp(2), dp(7), tostring(rankStarScore(rank_index, passport_mode and 16 or #Core.TITLES)) .. "★", 13,
            { bold = true, align = "center", boxw = dp(34), boxh = dp(34), maxw = dp(34) })
        self:text(badge_x + dp(39), dp(6), "LV " .. tostring(lv), 12,
            { bold = true, boxh = dp(17), maxw = badge_w - dp(44) })
        self:text(badge_x + dp(39), dp(25), Core.shorten(rank_name, 15), 8,
            { c = "d", boxh = dp(17), maxw = badge_w - dp(44) })
        self:hit(badge_x, dp(4), badge_w, dp(44), function()
            self.rank_popup = true
            self.quick_controls_open = false
            self:refresh("ui")
        end)
        guide_targets.quick_controls = { x = quick_x, y = dp(5), w = dp(40), h = dp(42) }
        drawHomeHeaderClock(self, dp(185), dp(9), quick_x - dp(7))
        self:round(quick_x, dp(7), dp(37), dp(37), dp(9), "l")
        self:icon(quick_x + dp(7), dp(14), dp(23), "sliders")
        self:hit(quick_x, dp(5), dp(40), dp(42), function() self:openQuickControls() end)
    else
        local badge_w = self.W < dp(700) and dp(152) or dp(200)
        local badge_x = palette_button_x - dp(5) - badge_w
        if badge_x < dp(430) then
            local title_w = max(dp(100), badge_x - dp(66))
            self:text(dp(54), dp(1), "ReadQuest", 18, { bold = true, boxh = dp(25), maxw = title_w })
            self:text(dp(54), dp(26), self:bcText("Tree Home", "Tree Home"), 12,
                { c = "d", boxh = dp(20), maxw = title_w })
            drawHomeHeaderClock(self, dp(185), dp(9), badge_x - dp(50))
        else
            self:text(dp(54), 0, "ReadQuest", 22, { bold = true, boxh = header_h, maxw = dp(145) })
            self:fill(dp(210), dp(10), 2, dp(34), "k")
            self:text(dp(230), 0, self:bcText("Tree Home", "Tree Home"), 21,
                { bold = true, boxh = header_h, maxw = badge_x - dp(294) })
            drawHomeHeaderClock(self, dp(405), dp(9), badge_x - dp(50))
        end
        guide_targets.rank = { x = badge_x, y = dp(5), w = badge_w, h = dp(44) }
        self:round(badge_x, dp(5), badge_w, dp(44), dp(8), "l")
        local badge_text_x = badge_x + (badge_w < dp(170) and dp(41) or dp(47))
        self:text(badge_x + dp(2), dp(8), tostring(rankStarScore(rank_index, passport_mode and 16 or #Core.TITLES)) .. "★", 14,
            { bold = true, align = "center", boxw = dp(36), boxh = dp(34), maxw = dp(36) })
        self:text(badge_text_x, dp(7), "LV " .. tostring(lv), 14,
            { bold = true, boxh = dp(18), maxw = badge_x + badge_w - badge_text_x - dp(5) })
        self:text(badge_text_x, dp(26), Core.shorten(rank_name, badge_w < dp(170) and 14 or 22), 9,
            { c = "d", boxh = dp(18), maxw = badge_x + badge_w - badge_text_x - dp(5) })
        self:hit(badge_x, dp(5), badge_w, dp(44), function()
            self.rank_popup = true
            self.quick_controls_open = false
            self:refresh("ui")
        end)
        if badge_x >= dp(420) then
            local quick_x = badge_x - dp(43)
            guide_targets.quick_controls = { x = quick_x, y = dp(5), w = dp(40), h = dp(42) }
            self:round(quick_x, dp(7), dp(37), dp(37), dp(9), "l")
            self:icon(quick_x + dp(7), dp(14), dp(23), "sliders")
            self:hit(quick_x, dp(5), dp(40), dp(42), function() self:openQuickControls() end)
        end
    end
    self:fill(0, header_h, self.W, 1, "k")
    end

    local content_x = fullscreen and 0 or M
    local content_y = fullscreen and 0 or (header_h + dp(3))
    local content_w = fullscreen and self.W or (self.W - 2 * M)
    local content_h = fullscreen and self.H or max(dp(180), footer_y - content_y - dp(2))
    guide_targets.books = { x = content_x, y = content_y, w = content_w, h = content_h }

    -- Keep the four most recently read books as the prominent covers, even if
    -- the user chooses another sort order for the branch shelves. The branch
    -- list then contains every remaining title in the currently selected sort.
    local recent_ranked = {}
    for _, record in ipairs(filtered) do recent_ranked[#recent_ranked + 1] = record end
    table.sort(recent_ranked, function(a, b)
        local a_time, b_time = tonumber(a.last_read) or 0, tonumber(b.last_read) or 0
        if a_time ~= b_time then return a_time > b_time end
        return bcLower(a.title or "") < bcLower(b.title or "")
    end)
    local main_books, main_keys = {}, {}
    local main_count = min(4, #recent_ranked)
    for i = 1, main_count do
        main_books[i] = recent_ranked[i]
        main_keys[recent_ranked[i].book_key] = true
    end
    local branch_books = {}
    for _, record in ipairs(filtered) do
        if not main_keys[record.book_key] then branch_books[#branch_books + 1] = record end
    end
    -- Expose the actual displayed order to hardware page-key navigation.
    self._rq_tree_filtered = {}
    for i = 1, main_count do self._rq_tree_filtered[#self._rq_tree_filtered + 1] = main_books[i] end
    for _, record in ipairs(branch_books) do self._rq_tree_filtered[#self._rq_tree_filtered + 1] = record end

    local main_gap = dp(5)
    local main_cell_w = (content_w - main_gap * 3) / 4
    local main_row_w = main_count > 0 and (main_count * main_cell_w + (main_count - 1) * main_gap) or 0
    local main_start_x = content_x + (content_w - main_row_w) / 2
    local main_max_h = min(dp(230), content_h * 0.29)
    local main_cover_w = min(main_cell_w - dp(3), main_max_h / 1.46)
    local main_cover_h = main_cover_w * 1.46
    local main_y = content_y + content_h - main_cover_h - dp(3)
    -- Draw the user's supplied transparent PNG, embedded losslessly as grayscale.
    -- The image contains all six shelf rails; books are positioned against those
    -- rails so no procedural branches or duplicate shelf strokes are added.
    local tree_art_bb, tree_art_w, tree_art_h = getTreeArtworkBuffer(content_w, content_h)
    -- Do not request hardware dithering for this artwork. On some e-ink
    -- controllers the optional refresh-dither path produces coarse, visible
    -- block patterns even though KOReader's software screenshot is clean.
    -- Keep the source grayscale intact and let the normal framebuffer/driver
    -- path handle it. Hub:rebuild() resets this flag to false as well.
    self.dithered = false
    -- Keep safe geometry defaults in case an older KOReader build cannot
    -- decode PNG. The Home remains interactive instead of doing nil math.
    tree_art_w, tree_art_h = tonumber(tree_art_w) or content_w, tonumber(tree_art_h) or content_h
    local tree_art_x, tree_art_y = content_x, content_y
    if tree_art_bb then
        tree_art_w = min(content_w, tonumber(tree_art_w) or content_w)
        tree_art_h = min(content_h, tonumber(tree_art_h) or content_h)
        tree_art_x = content_x + floor((content_w - tree_art_w) / 2)
        tree_art_y = content_y + floor((content_h - tree_art_h) / 2)
        self:add{ t = "tree_art", bb = tree_art_bb, x = floor(tree_art_x), y = floor(tree_art_y),
            w = floor(tree_art_w), h = floor(tree_art_h) }
    end

    -- Coordinates are normalized to the tightly cropped lossless PNG (716 × 915).
    -- They follow the six physical shelf rails in the newly supplied artwork.
    -- Each shelf can hold a pair of covers, upper-left through lower-right.
    local tree_shelves = {
        { x = 0.061, y = 0.190, w = 0.319, side = "left" },
        { x = 0.656, y = 0.233, w = 0.310, side = "right" },
        { x = 0.567, y = 0.428, w = 0.355, side = "right" },
        { x = 0.144, y = 0.486, w = 0.334, side = "left" },
        { x = 0.050, y = 0.656, w = 0.268, side = "left" },
        { x = 0.688, y = 0.656, w = 0.281, side = "right" },
    }
    local shelf_count = #tree_shelves
    local branch_page_size = shelf_count * 2
    self._rq_home_per_page = branch_page_size
    local branch_book_count = #branch_books
    local pages = max(1, math.ceil(branch_book_count / branch_page_size))
    self.npages = pages
    self.page = clamp(self.page or 1, 1, pages)
    local branch_first = 1 + (self.page - 1) * branch_page_size
    local branch_last = min(branch_book_count, branch_first + branch_page_size - 1)

    local shelf_items = {}
    local small_cover_h = min(dp(108), max(dp(44), tree_art_h * 0.120))
    local small_cover_w = small_cover_h / 1.46
    for row, shelf_def in ipairs(tree_shelves) do
        local idx1 = branch_first + (row - 1) * 2
        local idx2 = idx1 + 1
        local r1 = branch_books[idx1]
        local r2 = idx2 <= branch_last and branch_books[idx2] or nil
        if r1 then
            local shelf_x = tree_art_x + tree_art_w * shelf_def.x
            local shelf_y = tree_art_y + tree_art_h * shelf_def.y
            local shelf_width = tree_art_w * shelf_def.w
            -- Keep both books safely inside the drawn shelf ends on narrow screens.
            local available_cover_w = max(dp(24), (shelf_width - dp(12)) / 2)
            local cover_w = min(small_cover_w, available_cover_w)
            local cover_h = cover_w * 1.46
            local count = r2 and 2 or 1
            local group_w = count * cover_w + (count - 1) * dp(5)
            local book_x = shelf_x + (shelf_width - group_w) / 2
            local cover_y = shelf_y - cover_h - dp(1)
            shelf_items[#shelf_items + 1] = {
                x = book_x, y = cover_y, cover_w = cover_w, cover_h = cover_h,
                shelf_x = shelf_x, shelf_y = shelf_y, width = shelf_width,
                first = r1, second = r2, side = shelf_def.side,
            }
        end
    end

    -- Small books: the first page begins immediately after the four large
    -- covers; later pages keep the same four recent books and advance only the
    -- branch shelves, avoiding visual duplication between the two areas.
    for _, shelf in ipairs(shelf_items) do
        local first_book_key = shelf.first.book_key
        local first_x, first_y = shelf.x, shelf.y
        local first_w, first_h = shelf.cover_w, shelf.cover_h
        self:bcAddBookCover3D(first_book_key, first_x, first_y, first_w, first_h)
        self:hit(first_x - dp(2), first_y - dp(2), first_w + dp(4), first_h + dp(5), function()
            self.bc_selected = first_book_key
            self:bcOpenBook(first_book_key)
        end)
        if shelf.second then
            local second_book_key = shelf.second.book_key
            local sx, sy = first_x + first_w + dp(5), first_y
            self:bcAddBookCover3D(second_book_key, sx, sy, first_w, first_h)
            self:hit(sx - dp(2), sy - dp(2), first_w + dp(4), first_h + dp(5), function()
                self.bc_selected = second_book_key
                self:bcOpenBook(second_book_key)
            end)
        end
    end

    -- Four prominent covers at the base of the tree.
    for i = 1, main_count do
        local record = main_books[i]
        local book_key = record.book_key
        local cell_x = main_start_x + (i - 1) * (main_cell_w + main_gap)
        local cover_x = cell_x + (main_cell_w - main_cover_w) / 2
        self:bcAddBookCover3D(book_key, cover_x, main_y, main_cover_w, main_cover_h)
        local progress = floor((tonumber(record.progress) or 0) + 0.5)
        if progress > 0 then
            local badge_w, badge_h = dp(34), dp(18)
            self:round(cover_x + main_cover_w - badge_w - dp(2), main_y + dp(3), badge_w, badge_h, dp(5), "k")
            self:text(cover_x + main_cover_w - badge_w - dp(1), main_y + dp(3), tostring(progress) .. "%", 9,
                { bold = true, c = "w", align = "center", boxw = badge_w - dp(2), boxh = badge_h })
        end
        self:hit(cell_x, main_y - dp(2), main_cell_w, main_cover_h + dp(6), function()
            self.bc_selected = book_key
            self:bcOpenBook(book_key)
        end)
    end


    if not fullscreen then
    -- Same Gallery-style bottom navigation and compact filter drawer.
    guide_targets.footer = { x = 0, y = footer_y, w = self.W, h = footer_h }
    self:fill(0, footer_y, self.W, 1, "k")
    local nav = {
        { self:bcText("Reader", "Độc giả"), "reader_passport", "book" },
        { self:bcText("Settings", "Cài đặt"), "home", "gear" },
    }
    local custom = bc.nav_plugins or {}
    for i = 1, min(#custom, 2) do
        local item = custom[i]
        nav[#nav + 1] = { item.label or item.plugin, item, Icons.has(item.icon) and item.icon or "book", true }
    end
    if #custom > 2 then nav[#nav + 1] = { self:bcText("More", "Thêm"), "navigation_settings", "dots" } end
    local left_zone, right_zone = dp(84), dp(96)
    local nav_start, nav_end = left_zone, self.W - right_zone
    local nav_w = max(dp(32), (nav_end - nav_start) / #nav)
    local show_nav_labels = bc.show_nav_labels ~= false
    for i, item in ipairs(nav) do
        local nx = nav_start + (i - 1) * nav_w
        if portrait then
            if show_nav_labels then
                self:icon(nx + (nav_w - dp(20)) / 2, footer_y + dp(3), dp(20), item[3])
                self:text(nx + dp(2), footer_y + dp(26), item[1], 10,
                    { boxw = nav_w - dp(4), boxh = dp(23), align = "center", maxw = nav_w - dp(6) })
            else
                local icon_size = dp(29)
                self:icon(nx + (nav_w - icon_size) / 2, footer_y + (footer_h - icon_size) / 2, icon_size, item[3])
            end
        else
            if show_nav_labels then
                self:icon(nx + dp(7), footer_y + dp(11), dp(24), item[3])
                self:text(nx + dp(35), footer_y, item[1], 12, { boxh = footer_h, maxw = nav_w - dp(38) })
            else
                local icon_size = dp(30)
                self:icon(nx + (nav_w - icon_size) / 2, footer_y + (footer_h - icon_size) / 2, icon_size, item[3])
            end
        end
        if i > 1 then self:fill(nx, footer_y + dp(8), 1, footer_h - dp(16), "m") end
        self:hit(nx, footer_y, nav_w, footer_h, function()
            if type(item[2]) == "table" then self:bcRunPluginShortcut(item[2])
            elseif item[2] == "navigation_settings" then self:go("navigation_settings")
            else
                if item[2] == "reader_passport" then self.back_screen = "book_collection" end
                self:go(item[2])
            end
        end)
    end

    local menu_x, menu_y, menu_w, menu_h = dp(4), footer_y + dp(6), dp(36), dp(42)
    self:round(menu_x, menu_y, menu_w, menu_h, dp(9), "l")
    self:frame(menu_x, menu_y, menu_w, menu_h, dp(9), 1, "l", "m")
    self:icon(menu_x + dp(7), menu_y + dp(9), dp(22), "pack_reader_controls_profiles")
    self:hit(menu_x - dp(2), footer_y, menu_w + dp(4), footer_h, function() self:bcPopup("gallery_menu") end)
    guide_targets.gallery_menu = { x = menu_x - dp(2), y = footer_y, w = menu_w + dp(4), h = footer_h }

    local fullscreen_x = menu_x + menu_w + dp(4)
    self:round(fullscreen_x, menu_y, menu_w, menu_h, dp(9), "l")
    self:frame(fullscreen_x, menu_y, menu_w, menu_h, dp(9), 1, "l", "m")
    self:icon(fullscreen_x + dp(8), menu_y + dp(9), dp(20), "expand")
    self:hit(fullscreen_x - dp(1), footer_y, menu_w + dp(2), footer_h,
        function() self:toggleHomeFullscreen("tree") end)
    guide_targets.tree_fullscreen_toggle = { x = fullscreen_x - dp(1), y = footer_y, w = menu_w + dp(2), h = footer_h }

    local pager_x = self.W - right_zone + dp(2)
    local pager_y = footer_y + dp(10)
    local arrow_w, page_w, pager_h = dp(26), dp(37), dp(34)
    self:button(pager_x, pager_y, arrow_w, pager_h, "‹", function()
        if self.page > 1 then self:prevPage() end
    end, { size = 20, style = self.page > 1 and "outline" or "disabled" })
    self:text(pager_x + arrow_w, pager_y, tostring(self.page) .. "/" .. tostring(pages), 10,
        { align = "center", boxw = page_w, boxh = pager_h, c = "d" })
    self:button(pager_x + arrow_w + page_w, pager_y, arrow_w, pager_h, "›", function()
        if self.page < pages then self:nextPage() end
    end, { size = 20, style = self.page < pages and "outline" or "disabled" })
    guide_targets.gallery_pager = { x = pager_x, y = pager_y, w = arrow_w * 2 + page_w, h = pager_h }
    else
        self:drawHomeFullscreenPalette(guide_targets)
    end
end


-- Bookshelf Home: three recent covers in the upper divided cubby, decorated
-- spine-only books in two middle cubbies, and a mixed cover/spine row arranged
-- around the plants in the lower long cubby. Uses Book Collection records and opener.
function Hub:build_book_collection_bookshelf(keys, records, genres, filtered)
    local P, bc = self.plugin, self:bcState()
    local guide_targets = {}
    self._rq_home_guide_targets = guide_targets
    local portrait = self.W <= self.H * 1.05
    local M = dp(5)
    local fullscreen = self:getHomeFullscreenStyle() == "bookshelf"
    local header_h = fullscreen and 0 or dp(54)
    local footer_h = fullscreen and 0 or (portrait and dp(54) or dp(48))
    local footer_y = self.H - footer_h
    if not fullscreen then
        guide_targets.header = { x = 0, y = 0, w = self.W, h = header_h }

    -- Shared ReadQuest header and Palette switcher.
    self:fill(0, 0, self.W, header_h, "w")
    self:icon(M + dp(4), dp(12), dp(29), "book")
    local passport_mode = P.isReaderPassportMode and P:isReaderPassportMode() or false
    local lv, rank_index, rank_name
    if passport_mode then
        local passport_status = P:getReaderPassportStatus(keys, records) or {}
        lv = tonumber(passport_status.rank) or 0
        rank_index = tonumber(passport_status.rank_index) or 1
        rank_name = passport_status.name or self:bcText("New reader", "Người mới bắt đầu")
    else
        lv = Core.levelInfo(P.state.exp)
        rank_index = Core.titleIndex(lv)
        rank_name = I18N.titleName(self:lang(), rank_index)
    end
    local palette_w, palette_h = dp(36), dp(38)
    local palette_x = self.W - M - palette_w
    self:round(palette_x, dp(7), palette_w, palette_h, dp(9), "l")
    self:frame(palette_x, dp(7), palette_w, palette_h, dp(9), 1, "l", "m")
    self:icon(palette_x + dp(8), dp(15), dp(20), "pack_settings_palette")
    self:hit(palette_x, dp(5), palette_w, dp(42), function() self:bcPopup("home_style") end)
    guide_targets.layouts = { x = palette_x, y = dp(5), w = palette_w, h = dp(42) }

    if portrait then
        local badge_w = dp(130)
        local badge_x = palette_x - dp(5) - badge_w
        local quick_x = badge_x - dp(43)
        local title_w = max(dp(92), min(self.W - dp(328), quick_x - dp(62)))
        self:text(dp(53), dp(1), "ReadQuest", 18, { bold = true, boxh = dp(27), maxw = title_w })
        self:text(dp(53), dp(26), self:bcText("Bookshelf", "Bookshelf"), 13,
            { boxh = dp(22), c = "d", maxw = title_w })
        guide_targets.rank = { x = badge_x, y = dp(4), w = badge_w, h = dp(44) }
        self:round(badge_x, dp(4), badge_w, dp(44), dp(8), "l")
        self:text(badge_x + dp(2), dp(7), tostring(rankStarScore(rank_index, passport_mode and 16 or #Core.TITLES)) .. "★", 13,
            { bold = true, align = "center", boxw = dp(34), boxh = dp(34), maxw = dp(34) })
        self:text(badge_x + dp(39), dp(6), "LV " .. tostring(lv), 12,
            { bold = true, boxh = dp(17), maxw = badge_w - dp(44) })
        self:text(badge_x + dp(39), dp(25), Core.shorten(rank_name, 15), 8,
            { c = "d", boxh = dp(17), maxw = badge_w - dp(44) })
        self:hit(badge_x, dp(4), badge_w, dp(44), function()
            self.rank_popup = true
            self.quick_controls_open = false
            self:refresh("ui")
        end)
        guide_targets.quick_controls = { x = quick_x, y = dp(5), w = dp(40), h = dp(42) }
        drawHomeHeaderClock(self, dp(185), dp(9), quick_x - dp(7))
        self:round(quick_x, dp(7), dp(37), dp(37), dp(9), "l")
        self:icon(quick_x + dp(7), dp(14), dp(23), "sliders")
        self:hit(quick_x, dp(5), dp(40), dp(42), function() self:openQuickControls() end)
    else
        local badge_w = self.W < dp(700) and dp(152) or dp(200)
        local badge_x = palette_x - dp(5) - badge_w
        if badge_x < dp(430) then
            local title_w = max(dp(100), badge_x - dp(66))
            self:text(dp(54), dp(1), "ReadQuest", 18, { bold = true, boxh = dp(25), maxw = title_w })
            self:text(dp(54), dp(26), self:bcText("Bookshelf", "Bookshelf"), 12,
                { c = "d", boxh = dp(20), maxw = title_w })
            drawHomeHeaderClock(self, dp(185), dp(9), badge_x - dp(50))
        else
            self:text(dp(54), 0, "ReadQuest", 22, { bold = true, boxh = header_h, maxw = dp(145) })
            self:fill(dp(210), dp(10), 2, dp(34), "k")
            self:text(dp(230), 0, self:bcText("Bookshelf", "Bookshelf"), 21,
                { bold = true, boxh = header_h, maxw = badge_x - dp(294) })
            drawHomeHeaderClock(self, dp(405), dp(9), badge_x - dp(50))
        end
        guide_targets.rank = { x = badge_x, y = dp(5), w = badge_w, h = dp(44) }
        self:round(badge_x, dp(5), badge_w, dp(44), dp(8), "l")
        local badge_text_x = badge_x + (badge_w < dp(170) and dp(41) or dp(47))
        self:text(badge_x + dp(2), dp(8), tostring(rankStarScore(rank_index, passport_mode and 16 or #Core.TITLES)) .. "★", 14,
            { bold = true, align = "center", boxw = dp(36), boxh = dp(34), maxw = dp(36) })
        self:text(badge_text_x, dp(7), "LV " .. tostring(lv), 14,
            { bold = true, boxh = dp(18), maxw = badge_x + badge_w - badge_text_x - dp(5) })
        self:text(badge_text_x, dp(26), Core.shorten(rank_name, badge_w < dp(170) and 14 or 22), 9,
            { c = "d", boxh = dp(18), maxw = badge_x + badge_w - badge_text_x - dp(5) })
        self:hit(badge_x, dp(5), badge_w, dp(44), function()
            self.rank_popup = true
            self.quick_controls_open = false
            self:refresh("ui")
        end)
        if badge_x >= dp(420) then
            local quick_x = badge_x - dp(43)
            guide_targets.quick_controls = { x = quick_x, y = dp(5), w = dp(40), h = dp(42) }
            self:round(quick_x, dp(7), dp(37), dp(37), dp(9), "l")
            self:icon(quick_x + dp(7), dp(14), dp(23), "sliders")
            self:hit(quick_x, dp(5), dp(40), dp(42), function() self:openQuickControls() end)
        end
    end
    self:fill(0, header_h, self.W, 1, "k")
    end

    local content_x = fullscreen and 0 or M
    local content_y = fullscreen and 0 or (header_h + dp(3))
    local content_w = fullscreen and self.W or (self.W - 2 * M)
    local content_h = fullscreen and self.H or max(dp(180), footer_y - content_y - dp(2))
    guide_targets.books = { x = content_x, y = content_y, w = content_w, h = content_h }

    -- Pin the three most recently read books at the top, independent of the
    -- user's chosen sort. The remaining books follow the active filtered order.
    local recent_ranked = {}
    for _, record in ipairs(filtered) do recent_ranked[#recent_ranked + 1] = record end
    table.sort(recent_ranked, function(a, b)
        local a_time, b_time = tonumber(a.last_read) or 0, tonumber(b.last_read) or 0
        if a_time ~= b_time then return a_time > b_time end
        return bcLower(a.title or "") < bcLower(b.title or "")
    end)
    local top_books, top_keys = {}, {}
    local top_count = min(3, #recent_ranked)
    for i = 1, top_count do
        top_books[i] = recent_ranked[i]
        top_keys[recent_ranked[i].book_key] = true
    end
    local quick_books = {}
    for _, record in ipairs(filtered) do
        if not top_keys[record.book_key] then quick_books[#quick_books + 1] = record end
    end
    self._rq_bookshelf_filtered = {}
    for i = 1, top_count do self._rq_bookshelf_filtered[#self._rq_bookshelf_filtered + 1] = top_books[i] end
    for _, record in ipairs(quick_books) do self._rq_bookshelf_filtered[#self._rq_bookshelf_filtered + 1] = record end

    -- Artwork is drawn first. It is pre-flattened grayscale, and we explicitly
    -- keep hardware dithering off to avoid the coarse block artifacts seen on
    -- some E-Ink controllers with full-screen dither refreshes.
    self.dithered = false
    local shelf_art, art_w, art_h = getBookshelfArtworkBuffer(content_w, content_h)
    art_w, art_h = tonumber(art_w) or content_w, tonumber(art_h) or content_h
    local art_x = content_x + floor((content_w - art_w) / 2)
    local art_y = content_y + floor((content_h - art_h) / 2)
    if shelf_art then
        self:add{ t = "tree_art", bb = shelf_art, x = floor(art_x), y = floor(art_y), w = floor(art_w), h = floor(art_h) }
    else
        self:frame(content_x, content_y, content_w, min(content_h, art_h), dp(8), 1, "w", "m")
        self:text(content_x + dp(8), content_y + dp(12),
            self:bcText("Bookshelf artwork could not be loaded", "Không thể tải hình ảnh kệ sách"), 12,
            { c = "d", boxw = content_w - dp(16), boxh = dp(24), align = "center" })
    end

    -- Upper long cubby: three recent covers, centered in the three actual bays
    -- of the revised 1072x1231 background. Keep the covers inside the opening,
    -- with their lower edges just above the front rail.
    local top_centers = { 0.202, 0.500, 0.790 }
    local top_cover_h = min(art_h * 0.198, dp(160), content_w * 0.24)
    local top_cover_w = top_cover_h / 1.46
    local top_cover_bottom = art_y + art_h * 0.235
    for i = 1, top_count do
        local record = top_books[i]
        local cx = art_x + art_w * top_centers[i]
        local cover_x = cx - top_cover_w / 2
        local cover_y = top_cover_bottom - top_cover_h
        self:bcAddBookCover3D(record.book_key, cover_x, cover_y, top_cover_w, top_cover_h)
        local progress = floor((tonumber(record.progress) or 0) + 0.5)
        if progress > 0 then
            local badge_w, badge_h = dp(29), dp(17)
            self:round(cover_x + top_cover_w - badge_w - dp(1), cover_y + dp(2), badge_w, badge_h, dp(4), "k")
            self:text(cover_x + top_cover_w - badge_w, cover_y + dp(2), tostring(progress) .. "%", 8,
                { bold = true, c = "w", align = "center", boxw = badge_w - dp(1), boxh = badge_h })
        end
        self:hit(cover_x - dp(2), cover_y - dp(2), top_cover_w + dp(4), top_cover_h + dp(5), function()
            self.bc_selected = record.book_key
            self:bcOpenBook(record.book_key)
        end)
    end
    guide_targets.bookshelf_top = { x = art_x, y = art_y, w = art_w, h = art_h * 0.32 }

    -- The revised background has exactly two square cubbies. Books are
    -- grouped into left/right bays; their varied widths and ornaments are
    -- stable for each title so a refresh never shuffles the display.
    local middle_shelves = {
        { x = 0.075, w = 0.285, bottom = 0.638 },
        { x = 0.645, w = 0.285, bottom = 0.638 },
    }
    local middle_capacity = clamp(floor((art_w * middle_shelves[1].w) / dp(20)), 7, 9)
    -- Lower cubby: one short spine + cover on the left, six tall spines in the
    -- center, one cover + two short spines on the right (11 titles total).
    local bottom_capacity = 11
    local page_size = middle_capacity * #middle_shelves + bottom_capacity
    self._rq_home_per_page = page_size
    local pages = max(1, math.ceil(#quick_books / page_size))
    self.npages = pages
    self.page = clamp(self.page or 1, 1, pages)
    local page_first = 1 + (self.page - 1) * page_size
    local page_last = min(#quick_books, page_first + page_size - 1)

    local spine_tones = { "d", "m", "k", "l", "d", "m", "k", "l" }
    local function drawSpine(record, x, y, w, h, local_index)
        w, h = max(dp(5), floor(w)), max(dp(20), floor(h))
        local seed = bookshelfBookSeed(record, local_index or 1)
        local pattern = seed % 6 + 1
        local tone = spine_tones[pattern]
        local foreground = (tone == "k" or tone == "d") and "w" or "k"
        local trim = foreground
        self:round(x, y, w, h, dp(2), tone)
        -- Side binding highlights and a narrow shadow make each spine look
        -- like a separate volume rather than a flat vertical bar.
        self:line(x + dp(1), y + dp(3), x + dp(1), y + h - dp(3), 1, trim)
        self:line(x + w - dp(2), y + dp(3), x + w - dp(2), y + h - dp(3), 1, "m")
        if pattern == 1 then
            self:line(x + dp(3), y + dp(5), x + w - dp(3), y + dp(5), 1, trim)
            self:line(x + dp(3), y + h - dp(6), x + w - dp(3), y + h - dp(6), 1, trim)
            self:line(x + dp(4), y + dp(9), x + w - dp(4), y + dp(9), 1, trim)
        elseif pattern == 2 then
            self:frame(x + dp(2), y + dp(7), w - dp(4), h - dp(14), dp(2), 1, tone, trim)
            self:circle(x + w / 2, y + dp(5), max(1, dp(1)), trim)
        elseif pattern == 3 then
            self:line(x + dp(3), y + dp(7), x + w - dp(3), y + dp(7), 1, trim)
            self:line(x + dp(3), y + h * 0.32, x + w - dp(3), y + h * 0.32, 1, trim)
            self:line(x + dp(3), y + h - dp(7), x + w - dp(3), y + h - dp(7), 1, trim)
        elseif pattern == 4 then
            self:frame(x + dp(2), y + dp(5), w - dp(4), h - dp(10), dp(2), 1, tone, trim)
            self:line(x + dp(3), y + h * 0.20, x + w - dp(3), y + h * 0.20, 1, trim)
        elseif pattern == 5 then
            self:line(x + dp(3), y + dp(5), x + w - dp(3), y + dp(5), 1, trim)
            self:circle(x + w / 2, y + h * 0.18, max(1, dp(2)), trim)
            self:line(x + dp(3), y + h - dp(5), x + w - dp(3), y + h - dp(5), 1, trim)
        else
            self:line(x + dp(3), y + dp(5), x + w - dp(3), y + dp(5), 1, trim)
            self:line(x + dp(3), y + h * 0.26, x + w - dp(3), y + h * 0.26, 1, trim)
            self:line(x + dp(3), y + h - dp(5), x + w - dp(3), y + h - dp(5), 1, trim)
        end
        local title = tostring(record.title or self:bcText("Untitled book", "Sách chưa có tên"))
        local label = getBookshelfSpineLabel(title, max(dp(24), h - dp(16)), 8, tone, foreground)
        if label then
            local label_w = tonumber(label:getWidth()) or dp(7)
            local label_h = tonumber(label:getHeight()) or dp(16)
            self:add{ t = "cover", bb = label, x = floor(x + (w - label_w) / 2),
                y = floor(y + (h - label_h) / 2), w = label_w, h = label_h }
        else
            local fallback = fitCanvasSingleLine(title, h - dp(12), 7, true)
            self:text(x + (w - dp(8)) / 2, y + dp(4), fallback, 7,
                { boxw = dp(8), boxh = h - dp(8), align = "center" })
        end
        if self.bc_selected == record.book_key then
            self:frame(x - dp(1), y - dp(1), w + dp(2), h + dp(2), dp(2), 1, tone, "k")
        end
        self:hit(x - dp(1), y - dp(1), w + dp(2), h + dp(2), function()
            self.bc_selected = record.book_key
            self:bcOpenBook(record.book_key)
        end)
    end

    local function drawSpineGroup(group, records_for_group, page_offset)
        if #records_for_group == 0 then return end
        local widths, total_w = {}, 0
        local gap = dp(2)
        for i, record in ipairs(records_for_group) do
            local seed = bookshelfBookSeed(record, page_offset + i)
            local width = dp(13 + (seed % 9))
            widths[i] = width
            total_w = total_w + width
        end
        total_w = total_w + gap * (#records_for_group - 1)
        local x0 = group.x + (group.w - total_w) / 2
        if total_w > group.w then
            local factor = group.w / total_w
            x0 = group.x
            for i = 1, #widths do widths[i] = max(dp(6), floor(widths[i] * factor)) end
            total_w = 0
            for _, width in ipairs(widths) do total_w = total_w + width end
            total_w = total_w + gap * (#widths - 1)
            x0 = group.x + max(0, (group.w - total_w) / 2)
        end
        local x = x0
        for i, record in ipairs(records_for_group) do
            local seed = bookshelfBookSeed(record, page_offset + i)
            local height_base = tonumber(group.height_base) or 0.145
            local height_variation = tonumber(group.height_variation) or 0.006
            local height = art_h * (height_base + (seed % 4) * height_variation)
            height = min(group.bottom - group.top, height)
            local y = group.bottom - height
            drawSpine(record, x, y, widths[i], height, page_offset + i)
            x = x + widths[i] + gap
        end
    end

    local middle_first = page_first
    for shelf_index, def in ipairs(middle_shelves) do
        local group_records = {}
        local first = middle_first + (shelf_index - 1) * middle_capacity
        local last = min(#quick_books, first + middle_capacity - 1, page_last)
        for index = first, last do group_records[#group_records + 1] = quick_books[index] end
        local group = {
            x = art_x + art_w * def.x,
            w = art_w * def.w,
            top = art_y + art_h * 0.472,
            bottom = art_y + art_h * def.bottom,
            height_base = 0.158,
            height_variation = 0.003,
        }
        drawSpineGroup(group, group_records, first - 1)
    end
    guide_targets.bookshelf_spines = { x = art_x + art_w * 0.06, y = art_y + art_h * 0.46,
        w = art_w * 0.88, h = art_h * 0.20 }
    guide_targets.shelf = { x = art_x, y = art_y + art_h * 0.44, w = art_w, h = art_h * 0.54 }

    -- Lower long cubby. The supplied PNG already contains two potted plants;
    -- place covers to either side and book spines in the gaps so the props stay
    -- visible. The central spine group is taller; outer spines are shorter.
    local bottom_first = page_first + middle_capacity * #middle_shelves
    local bottom_last = min(#quick_books, bottom_first + bottom_capacity - 1, page_last)
    local bottom_items = {}
    for index = bottom_first, bottom_last do bottom_items[#bottom_items + 1] = quick_books[index] end
    -- Drop the lower-cubby book baseline by about 1.5 mm so covers and spines
    -- sit on the shelf surface instead of leaving a visible white gap.
    local bottom_y = min(art_y + art_h * 0.920 + dp(8), art_y + art_h * 0.940)
    local bottom_cover_h = min(art_h * 0.200, dp(160))
    local bottom_cover_w = bottom_cover_h / 1.46

    local function drawBottomCover(record, x_norm, index)
        if not record then return end
        local cover_x = art_x + art_w * x_norm
        local cover_y = bottom_y - bottom_cover_h
        self:bcAddBookCover3D(record.book_key, cover_x, cover_y, bottom_cover_w, bottom_cover_h)
        local progress = floor((tonumber(record.progress) or 0) + 0.5)
        if progress > 0 and bottom_cover_w >= dp(27) then
            local badge_w, badge_h = dp(23), dp(14)
            self:round(cover_x + bottom_cover_w - badge_w, cover_y + dp(1), badge_w, badge_h, dp(3), "k")
            self:text(cover_x + bottom_cover_w - badge_w, cover_y + dp(1), tostring(progress) .. "%", 7,
                { bold = true, c = "w", align = "center", boxw = badge_w, boxh = badge_h })
        end
        self:hit(cover_x - dp(1), cover_y - dp(1), bottom_cover_w + dp(2), bottom_cover_h + dp(3), function()
            self.bc_selected = record.book_key
            self:bcOpenBook(record.book_key)
        end)
    end

    local function drawShortBottomSpine(record, x_norm, width_norm, index)
        if not record then return end
        local seed = bookshelfBookSeed(record, bottom_first + index - 1)
        local width = min(art_w * width_norm, dp(32 + (seed % 9)))
        local height = art_h * (0.128 + (seed % 4) * 0.007)
        drawSpine(record, art_x + art_w * x_norm, bottom_y - height, width, height, bottom_first + index - 1)
    end

    -- Slot 1: left short spine. Slot 2: left cover. Slots 3-8: six tall,
    -- varied spines between the two built-in plants. Slot 9: right cover.
    -- Slots 10-11: two short spines at the far right edge.
    drawShortBottomSpine(bottom_items[1], 0.078, 0.061, 1)
    drawBottomCover(bottom_items[2], 0.150, 2)

    local center_items = {}
    for i = 3, min(8, #bottom_items) do center_items[#center_items + 1] = bottom_items[i] end
    if #center_items > 0 then
        drawSpineGroup({
            x = art_x + art_w * 0.414,
            w = art_w * 0.171,
            top = art_y + art_h * 0.700,
            bottom = bottom_y,
            height_base = 0.185,
            height_variation = 0.006,
        }, center_items, bottom_first + 1)
    end

    drawBottomCover(bottom_items[9], 0.700, 9)
    local right_spines = {}
    for i = 10, min(11, #bottom_items) do right_spines[#right_spines + 1] = bottom_items[i] end
    if #right_spines > 0 then
        drawSpineGroup({
            x = art_x + art_w * 0.872,
            w = art_w * 0.075,
            top = art_y + art_h * 0.760,
            bottom = bottom_y,
            height_base = 0.128,
            height_variation = 0.007,
        }, right_spines, bottom_first + 8)
    end
    guide_targets.bookshelf_bottom = { x = art_x + art_w * 0.06, y = art_y + art_h * 0.70,
        w = art_w * 0.90, h = art_h * 0.225 }

    if not fullscreen then
    -- Gallery/Tree shared footer, including the filter drawer and page controls.
    guide_targets.footer = { x = 0, y = footer_y, w = self.W, h = footer_h }
    self:fill(0, footer_y, self.W, 1, "k")
    local nav = {
        { self:bcText("Reader", "Độc giả"), "reader_passport", "book" },
        { self:bcText("Settings", "Cài đặt"), "home", "gear" },
    }
    local custom = bc.nav_plugins or {}
    for i = 1, min(#custom, 2) do
        local item = custom[i]
        nav[#nav + 1] = { item.label or item.plugin, item, Icons.has(item.icon) and item.icon or "book", true }
    end
    if #custom > 2 then nav[#nav + 1] = { self:bcText("More", "Thêm"), "navigation_settings", "dots" } end
    local left_zone, right_zone = dp(84), dp(96)
    local nav_start, nav_end = left_zone, self.W - right_zone
    local nav_w = max(dp(32), (nav_end - nav_start) / #nav)
    local show_nav_labels = bc.show_nav_labels ~= false
    for i, item in ipairs(nav) do
        local nx = nav_start + (i - 1) * nav_w
        if portrait then
            if show_nav_labels then
                self:icon(nx + (nav_w - dp(20)) / 2, footer_y + dp(3), dp(20), item[3])
                self:text(nx + dp(2), footer_y + dp(26), item[1], 10,
                    { boxw = nav_w - dp(4), boxh = dp(23), align = "center", maxw = nav_w - dp(6) })
            else
                local icon_size = dp(29)
                self:icon(nx + (nav_w - icon_size) / 2, footer_y + (footer_h - icon_size) / 2, icon_size, item[3])
            end
        else
            if show_nav_labels then
                self:icon(nx + dp(7), footer_y + dp(11), dp(24), item[3])
                self:text(nx + dp(35), footer_y, item[1], 12, { boxh = footer_h, maxw = nav_w - dp(38) })
            else
                local icon_size = dp(30)
                self:icon(nx + (nav_w - icon_size) / 2, footer_y + (footer_h - icon_size) / 2, icon_size, item[3])
            end
        end
        if i > 1 then self:fill(nx, footer_y + dp(8), 1, footer_h - dp(16), "m") end
        self:hit(nx, footer_y, nav_w, footer_h, function()
            if type(item[2]) == "table" then self:bcRunPluginShortcut(item[2])
            elseif item[2] == "navigation_settings" then self:go("navigation_settings")
            else
                if item[2] == "reader_passport" then self.back_screen = "book_collection" end
                self:go(item[2])
            end
        end)
    end
    local menu_x, menu_y, menu_w, menu_h = dp(4), footer_y + dp(6), dp(36), dp(42)
    self:round(menu_x, menu_y, menu_w, menu_h, dp(9), "l")
    self:frame(menu_x, menu_y, menu_w, menu_h, dp(9), 1, "l", "m")
    self:icon(menu_x + dp(7), menu_y + dp(9), dp(22), "pack_reader_controls_profiles")
    self:hit(menu_x - dp(2), footer_y, menu_w + dp(4), footer_h, function() self:bcPopup("gallery_menu") end)
    guide_targets.gallery_menu = { x = menu_x - dp(2), y = footer_y, w = menu_w + dp(4), h = footer_h }

    local fullscreen_x = menu_x + menu_w + dp(4)
    self:round(fullscreen_x, menu_y, menu_w, menu_h, dp(9), "l")
    self:frame(fullscreen_x, menu_y, menu_w, menu_h, dp(9), 1, "l", "m")
    self:icon(fullscreen_x + dp(8), menu_y + dp(9), dp(20), "expand")
    self:hit(fullscreen_x - dp(1), footer_y, menu_w + dp(2), footer_h,
        function() self:toggleHomeFullscreen("bookshelf") end)
    guide_targets.bookshelf_fullscreen_toggle = { x = fullscreen_x - dp(1), y = footer_y, w = menu_w + dp(2), h = footer_h }
    local pager_x = self.W - right_zone + dp(2)
    local pager_y = footer_y + dp(10)
    local arrow_w, page_w, pager_h = dp(26), dp(37), dp(34)
    self:button(pager_x, pager_y, arrow_w, pager_h, "‹", function()
        if self.page > 1 then self:prevPage() end
    end, { size = 20, style = self.page > 1 and "outline" or "disabled" })
    self:text(pager_x + arrow_w, pager_y, tostring(self.page) .. "/" .. tostring(pages), 10,
        { align = "center", boxw = page_w, boxh = pager_h, c = "d" })
    self:button(pager_x + arrow_w + page_w, pager_y, arrow_w, pager_h, "›", function()
        if self.page < pages then self:nextPage() end
    end, { size = 20, style = self.page < pages and "outline" or "disabled" })
    guide_targets.gallery_pager = { x = pager_x, y = pager_y, w = arrow_w * 2 + page_w, h = pager_h }
    else
        self:drawHomeFullscreenPalette(guide_targets)
    end
end

-- Showcase Home: one large hero cover and a full Book Information panel to its right.
-- All titles after the hero begin in the paged quick shelf. No library or
-- statistics logic is duplicated; the existing record and KOReader status APIs are reused.
-- Focus Reading Home: a distraction-free, single-book dashboard. It uses the
-- same Book Collection record and Core.recordHistory day ledger as every other
-- ReadQuest screen; the enlarged cover has a restrained low-angle 3D edge.
function Hub:build_book_collection_focus(keys, records, genres, filtered)
    local P = self.plugin
    local guide_targets = {}
    self._rq_home_guide_targets = guide_targets
    self._rq_focus_filtered = filtered

    -- Preserve the selected focus title. If it is no longer in the current
    -- filter, prefer the most recently active unfinished book.
    local by_key = {}
    for _, record in ipairs(filtered) do by_key[record.book_key] = record end
    local hero = self._rq_focus_book_key and by_key[self._rq_focus_book_key] or nil
    if not hero and self.bc_selected then hero = by_key[self.bc_selected] end
    if not hero then
        local candidates = {}
        for _, record in ipairs(filtered) do
            if record.status == "currently_reading" or record.status == "paused" then
                candidates[#candidates + 1] = record
            end
        end
        table.sort(candidates, function(a, b)
            local at, bt = tonumber(a.last_read) or 0, tonumber(b.last_read) or 0
            if at ~= bt then return at > bt end
            return bcLower(a.title or "") < bcLower(b.title or "")
        end)
        hero = candidates[1]
    end
    if not hero then
        local candidates = {}
        for _, record in ipairs(filtered) do
            local progress = tonumber(record.progress) or 0
            if progress > 0 and progress < 100 then candidates[#candidates + 1] = record end
        end
        table.sort(candidates, function(a, b)
            local at, bt = tonumber(a.last_read) or 0, tonumber(b.last_read) or 0
            if at ~= bt then return at > bt end
            return bcLower(a.title or "") < bcLower(b.title or "")
        end)
        hero = candidates[1]
    end
    if not hero then
        for _, record in ipairs(filtered) do
            if record.status ~= "finished" and record.status ~= "reading_again"
                and (tonumber(record.progress) or 0) < 100 then
                hero = record
                break
            end
        end
    end
    if not hero then hero = filtered[1] end

    self:drawHomeFullscreenPalette(guide_targets)
    local W, H = self.W, self.H
    local M = dp(16)
    guide_targets.books = { x = 0, y = dp(48), w = W, h = max(dp(1), H - dp(56)) }

    if not hero then
        local msg = self:bcText("No book is ready for focused reading", "Chưa có sách để đọc tập trung")
        self:icon((W - dp(42)) / 2, H * 0.38, dp(42), "pack_book_open", "m")
        self:para(M + dp(8), H * 0.45, W - 2 * (M + dp(8)), msg, 16,
            { bold = true, align = "center", c = "d" })
        local hint = self:bcText("Choose a book in another Home layout, then return to Focus Reading.",
            "Hãy chọn một cuốn sách ở giao diện thư viện khác, sau đó quay lại Đọc siêu tập trung.")
        self:para(M + dp(12), H * 0.52, W - 2 * (M + dp(12)), hint, 11,
            { align = "center", c = "d" })
        return
    end

    self._rq_focus_book_key = hero.book_key
    self.bc_selected = hero.book_key

    local total_pages = max(0, tonumber(hero.pages) or 0)
    local current_page = max(1, tonumber(hero.page) or 1)
    local progress = clamp(tonumber(hero.progress) or 0, 0, 100)
    local pages_read
    if total_pages > 0 then
        pages_read = progress >= 100 and total_pages or clamp(current_page - 1, 0, total_pages)
    else
        pages_read = max(0, current_page - 1)
    end
    local remaining = total_pages > 0 and max(0, total_pages - pages_read) or nil

    -- Start date is taken from Book Collection's already-computed first_opened
    -- timestamp, with the earliest retained session as a compatibility fallback.
    local first_opened = tonumber(hero.first_opened)
    if first_opened and first_opened <= 0 then first_opened = nil end
    local session_list = P.state and P.state.sessions or {}
    local focus_bc_state = P.getBookCollectionState and P:getBookCollectionState() or {}
    local focus_reset_at = tonumber(focus_bc_state.ko_reset_at and focus_bc_state.ko_reset_at[hero.book_key]) or 0
    if first_opened and focus_reset_at > 0 and first_opened <= focus_reset_at then first_opened = nil end
    local usual_bins, first_session = {}, nil
    for _, session in ipairs(session_list) do
        if type(session) == "table" and session.book_key == hero.book_key then
            local started = tonumber(session.started_at) or tonumber(session.ended_at)
            local pages = tonumber(session.pages) or 0
            local seconds = max(0, tonumber(session.seconds) or 0)
            if started and pages > 0 and (focus_reset_at <= 0 or started > focus_reset_at) then
                if not first_session or started < first_session then first_session = started end
                local hour = tonumber(os.date("%H", started)) or 0
                local bin = floor(hour / 2) -- two-hour windows: 00–02, 02–04, ...
                local slot = usual_bins[bin] or { score = 0, count = 0 }
                slot.score = slot.score + max(seconds, 60)
                slot.count = slot.count + 1
                usual_bins[bin] = slot
            end
        end
    end
    if not first_opened then first_opened = first_session end
    local start_date_text = first_opened and os.date("%d/%m/%Y", first_opened)
        or self:bcText("Not enough data", "Chưa có dữ liệu")

    -- Determine the most common two-hour start window from this book's real
    -- reading sessions. Require at least two sessions before calling it usual.
    local best_bin, best_score, best_count = nil, 0, 0
    for bin, slot in pairs(usual_bins) do
        if slot.score > best_score then
            best_bin, best_score, best_count = bin, slot.score, slot.count
        end
    end
    local usual_time_text = self:bcText("Not enough data", "Chưa đủ dữ liệu")
    if best_bin ~= nil and best_count >= 2 then
        local from_hour = best_bin * 2
        local to_hour = (from_hour + 2) % 24
        usual_time_text = string.format("%02d:00–%02d:00", from_hour, to_hour)
    end

    -- Today's per-book count comes from the canonical daily ledger. Session
    -- history is used only as a fallback when that ledger has no book bucket.
    local today_key = Core.today_str()
    local today_pages = 0
    local today_bucket = P.state and P.state.days and P.state.days[today_key]
    local today_book = today_bucket and today_bucket.books and today_bucket.books[hero.book_key]
    if type(today_book) == "table" then
        today_pages = max(0, tonumber(today_book.pages) or 0)
    else
        for _, session in ipairs(session_list) do
            if type(session) == "table" and session.book_key == hero.book_key then
                local session_date = session.date
                local started = tonumber(session.started_at)
                if not session_date and started then session_date = os.date("%Y-%m-%d", started) end
                local after_reset = focus_reset_at <= 0
                    or (started and started > focus_reset_at)
                    or (not started and session_date and session_date > os.date("%Y-%m-%d", focus_reset_at))
                if session_date == today_key and after_reset then
                    today_pages = today_pages + max(0, tonumber(session.pages) or 0)
                end
            end
        end
    end

    -- Treat the progress gauge and six-row statistics card as one dashboard.
    -- The same outer inset is used at left/right/bottom and between the cover
    -- frame and dashboard, so the two pieces read as one balanced block.
    local dashboard_margin = dp(18)
    local dashboard_x = dashboard_margin
    local dashboard_w = max(dp(120), W - dashboard_margin * 2)
    local panel_bottom = H - dashboard_margin
    -- Six information rows are deliberately compact: a 24–29 dp rhythm keeps
    -- the table readable while making the gauge + statistics feel like one
    -- balanced block rather than a tall boxed panel.
    local row_h = min(dp(29), max(dp(24), H * 0.20 / 6))
    local panel_h = row_h * 6
    local panel_y = panel_bottom - panel_h
    local gap_to_book = dashboard_margin
    local book_bottom = panel_y - gap_to_book

    -- Scoreboard title, then book title/author, then one large central cover.
    local badge_w = min(W * 0.68, dp(290))
    local badge_h = dp(28)
    local badge_x = (W - badge_w) / 2
    local badge_y = dp(54)
    self:round(badge_x, badge_y, badge_w, badge_h, dp(7), "w")
    self:frame(badge_x, badge_y, badge_w, badge_h, dp(7), 2, "w", "k")
    self:icon(badge_x + dp(8), badge_y + dp(6), dp(16), "pack_book_open")
    self:text(badge_x + dp(29), badge_y, self:bcText("FOCUS READING", "ĐANG ĐỌC TẬP TRUNG"), 12,
        { bold = true, align = "center", boxw = badge_w - dp(37), boxh = badge_h, maxw = badge_w - dp(37) })

    local title_y = badge_y + badge_h + dp(5)
    local title_size = H < dp(850) and 13 or 16
    local title = fitTextBoxLines(tostring(hero.title or ""), W - 2 * M, title_size, 2, true)
    local title_h = self:para(M, title_y, W - 2 * M, title, title_size,
        { bold = true, align = "center" })
    local author = bcRecordAuthor(hero, self:bcText("Unknown author", "Chưa rõ tác giả"))
    local author_y = title_y + title_h + dp(1)
    self:text(M, author_y, author, 11,
        { align = "center", boxw = W - 2 * M, boxh = dp(17), c = "d", maxw = W - 2 * M })
    local cover_top = author_y + dp(20)

    -- Grow the portrait cover into the space below the title and right down to
    -- the statistics card. Width remains within the screen, preserving the
    -- source book aspect ratio at every device size/orientation.
    local available_cover_h = max(dp(80), book_bottom - cover_top)
    local max_cover_w = min(W * 0.76, dp(620))
    local cover_h = min(max(dp(80), available_cover_h - dp(12)), max_cover_w * 1.46)
    local cover_w = cover_h / 1.46
    local side_depth = dp(4)
    local cover_group_w = cover_w + side_depth
    local cover_x = (W - cover_group_w) / 2
    local cover_y = book_bottom - cover_h
    local frame_pad = dp(11)
    local frame_x = cover_x - frame_pad
    local frame_y = cover_y - dp(9)
    local frame_w = cover_w + frame_pad * 2 + side_depth
    local frame_h = cover_h + dp(18)

    -- Double decorative frame with a visible breathing gap around the jacket.
    -- The inner border no longer crosses the actual cover edge or its binding.
    self:frame(frame_x, frame_y, frame_w, frame_h, dp(13), 2, "w", "k")
    self:frame(frame_x + dp(6), frame_y + dp(6), frame_w - dp(12), frame_h - dp(12), dp(10), 1, "w", "m")
    local ornament = dp(15)
    local inset = dp(6)
    self:line(frame_x - inset, frame_y + ornament, frame_x - inset, frame_y - inset, 1, "k")
    self:line(frame_x - inset, frame_y - inset, frame_x + ornament, frame_y - inset, 1, "k")
    self:line(frame_x + frame_w - ornament, frame_y - inset, frame_x + frame_w + inset, frame_y - inset, 1, "k")
    self:line(frame_x + frame_w + inset, frame_y - inset, frame_x + frame_w + inset, frame_y + ornament, 1, "k")
    local lower_ornament_y = min(panel_y - dp(7), frame_y + frame_h + inset)
    self:line(frame_x - inset, frame_y + frame_h - ornament, frame_x - inset, lower_ornament_y, 1, "k")
    self:line(frame_x - inset, lower_ornament_y, frame_x + ornament, lower_ornament_y, 1, "k")
    self:line(frame_x + frame_w - ornament, lower_ornament_y, frame_x + frame_w + inset, lower_ornament_y, 1, "k")
    self:line(frame_x + frame_w + inset, frame_y + frame_h - ornament, frame_x + frame_w + inset, lower_ornament_y, 1, "k")

    -- Subtle low-angle 3D binding: the existing spine/shadow treatment is
    -- augmented with a thin right-hand side and a shallow page block visible
    -- under the bottom edge. A wider frame inset keeps these edges distinct.
    self:bcAddBookCover3D(hero.book_key, cover_x, cover_y, cover_w, cover_h)
    local underside_y = cover_y + cover_h
    self:line(cover_x + dp(7), underside_y, cover_x + cover_w + side_depth,
        underside_y + dp(3), dp(3), "d")
    self:line(cover_x + dp(10), underside_y + dp(2), cover_x + cover_w + side_depth - dp(2),
        underside_y + dp(4), 1, "w")
    self:line(cover_x + cover_w - dp(1), cover_y + dp(5), cover_x + cover_w + side_depth,
        underside_y + dp(3), dp(2), "d")
    self:line(cover_x + cover_w, cover_y + dp(10), cover_x + cover_w + side_depth - dp(1),
        underside_y, 1, "w")

    self:hit(frame_x - dp(2), frame_y - dp(1), frame_w + dp(4), frame_h + dp(4), function()
        self.bc_selected = hero.book_key
        self:bcOpenBook(hero.book_key)
    end)
    guide_targets.focus_cover = { x = frame_x - dp(2), y = frame_y - dp(1), w = frame_w + dp(4), h = frame_h + dp(4) }

    -- Bottom dashboard: same vertical center for progress ring and detail card.
    local detail_w = min(dashboard_w * 0.53, dp(410))
    local gap = dp(12)
    local gauge_w = max(dp(100), dashboard_w - detail_w - gap)
    -- The whole left/right span is exactly dashboard_x .. dashboard_x+dashboard_w.
    local gauge_x = dashboard_x
    -- Shift the entire six-row information block left by about 1 cm on the
    -- target E-Ink scale. Keep a measured safety gap from the visible progress
    -- arc and its caption on narrower screens, so the two dashboard columns
    -- never collide when KOReader scales the UI differently.
    local detail_base_x = dashboard_x + gauge_w + gap
    local planned_gauge_size = min(gauge_w - dp(12), panel_h * 0.88, dp(220))
    local planned_gauge_radius = min(planned_gauge_size * 0.39, panel_h * 0.37)
    local gauge_label_extent = dp(73) -- caption width from the gauge center to its right edge
    local gauge_right_extent = max(planned_gauge_radius, gauge_label_extent)
    local minimum_detail_x = gauge_x + gauge_w / 2 + gauge_right_extent + dp(2)
    local desired_detail_shift = dp(36)
    local safe_detail_shift = max(0, detail_base_x - minimum_detail_x)
    local detail_shift = min(desired_detail_shift, safe_detail_shift)
    local detail_x = detail_base_x - detail_shift

    local stats = {
        { icon = "calendar", label = self:bcText("Today", "Hôm nay"), value = Core.fmtNum(today_pages) .. " " .. self:bcText("Pages", "trang") },
        { icon = "clock", label = self:bcText("Remaining", "Còn lại"), value = remaining and (Core.fmtNum(remaining) .. " " .. self:bcText("Pages", "trang")) or "—" },
        { icon = "book", label = self:bcText("Total", "Tổng"), value = total_pages > 0 and (Core.fmtNum(total_pages) .. " " .. self:bcText("Pages", "trang")) or "—" },
        { icon = "pack_settings_check", label = self:bcText("Read", "Đã đọc"), value = Core.fmtNum(pages_read) .. " " .. self:bcText("Pages", "trang") },
        { icon = "calendar", label = self:bcText("Start date", "Bắt đầu đọc"), value = start_date_text },
        { icon = "clock", label = self:bcText("Usual reading time", "Khung giờ hay đọc"), value = usual_time_text },
    }
    -- Keep the six rows on a fixed compact rhythm. The old rounded frame around
    -- this card is intentionally removed; the table now sits cleanly beside
    -- the progress gauge as one two-column dashboard.
    for i, item in ipairs(stats) do
        local ry = panel_y + (i - 1) * row_h
        local icon_size = min(dp(16), row_h - dp(6))
        self:icon(detail_x + dp(9), ry + (row_h - icon_size) / 2, icon_size, item.icon)
        self:text(detail_x + dp(31), ry, item.label, 11,
            { boxh = row_h, maxw = detail_w * 0.44, c = "d" })
        self:text(detail_x + detail_w * 0.47, ry, item.value, 11,
            { align = "right", boxw = detail_w * 0.50 - dp(8), boxh = row_h,
              maxw = detail_w * 0.50 - dp(8), bold = true })
        if i < #stats then
            self:fill(detail_x + dp(9), ry + row_h - 1, detail_w - dp(18), 1, "w")
        end
    end

    -- A compact open progress arc is centered vertically alongside the card.
    local gauge_size = min(gauge_w - dp(12), panel_h * 0.88, dp(220))
    local radius = min(gauge_size * 0.39, panel_h * 0.37)
    local cx = gauge_x + gauge_w / 2
    local cy = panel_y + panel_h * 0.43
    local start_deg, sweep_deg, segments = 135, 270, 40
    local function arcPoint(deg)
        local rad = math.rad(deg)
        return cx + math.cos(rad) * radius, cy + math.sin(rad) * radius
    end
    local prev_x, prev_y
    for i = 0, segments do
        local px, py = arcPoint(start_deg + sweep_deg * i / segments)
        if prev_x then self:line(prev_x, prev_y, px, py, dp(6), "m") end
        prev_x, prev_y = px, py
    end
    local progress_segments = floor(segments * progress / 100 + 0.5)
    prev_x, prev_y = nil, nil
    for i = 0, progress_segments do
        local px, py = arcPoint(start_deg + sweep_deg * i / segments)
        if prev_x then self:line(prev_x, prev_y, px, py, dp(6), "k") end
        prev_x, prev_y = px, py
    end
    self:icon(cx - dp(10), cy - dp(31), dp(20), "trophy")
    self:text(cx - gauge_w / 2, cy - dp(10), tostring(floor(progress + 0.5)) .. "%", 29,
        { bold = true, align = "center", boxw = gauge_w, boxh = dp(43), maxw = gauge_w })
    local label_y = panel_y + panel_h - dp(25)
    self:icon(cx - dp(52), label_y + dp(1), dp(16), "pack_tab_stats")
    self:text(cx - dp(29), label_y, self:bcText("Reading progress", "TIẾN ĐỘ ĐỌC"), 10,
        { bold = true, align = "center", boxw = dp(102), boxh = dp(19), maxw = dp(102) })
end

function Hub:build_book_collection_showcase(keys, records, genres, filtered)
    local P, bc = self.plugin, self:bcState()
    local guide_targets = {}
    self._rq_home_guide_targets = guide_targets
    local portrait = self.W <= self.H * 1.05
    local M = dp(5)
    local header_h = dp(54)
    local footer_h = portrait and dp(54) or dp(48)
    local footer_y = self.H - footer_h
    guide_targets.header = { x = 0, y = 0, w = self.W, h = header_h }

    -- Shared ReadQuest header: title, clock, reader rank, Quick Controls and Palette.
    self:fill(0, 0, self.W, header_h, "w")
    self:icon(M + dp(4), dp(12), dp(29), "book")
    local passport_mode = P.isReaderPassportMode and P:isReaderPassportMode() or false
    local lv, rank_index, rank_name
    if passport_mode then
        local passport_status = P:getReaderPassportStatus(keys, records) or {}
        lv = tonumber(passport_status.rank) or 0
        rank_index = tonumber(passport_status.rank_index) or 1
        rank_name = passport_status.name or self:bcText("New reader", "Người mới bắt đầu")
    else
        lv = Core.levelInfo(P.state.exp)
        rank_index = Core.titleIndex(lv)
        rank_name = I18N.titleName(self:lang(), rank_index)
    end
    local palette_w, palette_h = dp(36), dp(38)
    local palette_x = self.W - M - palette_w
    self:round(palette_x, dp(7), palette_w, palette_h, dp(9), "l")
    self:frame(palette_x, dp(7), palette_w, palette_h, dp(9), 1, "l", "m")
    self:icon(palette_x + dp(8), dp(15), dp(20), "pack_settings_palette")
    self:hit(palette_x, dp(5), palette_w, dp(42), function() self:bcPopup("home_style") end)
    guide_targets.layouts = { x = palette_x, y = dp(5), w = palette_w, h = dp(42) }

    if portrait then
        local badge_w = dp(130)
        local badge_x = palette_x - dp(5) - badge_w
        local quick_x = badge_x - dp(43)
        local title_w = max(dp(92), min(self.W - dp(328), quick_x - dp(62)))
        self:text(dp(53), dp(1), "ReadQuest", 18, { bold = true, boxh = dp(27), maxw = title_w })
        self:text(dp(53), dp(26), self:bcText("Details", "Details"), 13,
            { boxh = dp(22), c = "d", maxw = title_w })
        guide_targets.rank = { x = badge_x, y = dp(4), w = badge_w, h = dp(44) }
        self:round(badge_x, dp(4), badge_w, dp(44), dp(8), "l")
        self:text(badge_x + dp(2), dp(7), tostring(rankStarScore(rank_index, passport_mode and 16 or #Core.TITLES)) .. "★", 13,
            { bold = true, align = "center", boxw = dp(34), boxh = dp(34), maxw = dp(34) })
        self:text(badge_x + dp(39), dp(6), "LV " .. tostring(lv), 12,
            { bold = true, boxh = dp(17), maxw = badge_w - dp(44) })
        self:text(badge_x + dp(39), dp(25), Core.shorten(rank_name, 15), 8,
            { c = "d", boxh = dp(17), maxw = badge_w - dp(44) })
        self:hit(badge_x, dp(4), badge_w, dp(44), function()
            self.rank_popup = true
            self.quick_controls_open = false
            self:refresh("ui")
        end)
        guide_targets.quick_controls = { x = quick_x, y = dp(5), w = dp(40), h = dp(42) }
        drawHomeHeaderClock(self, dp(185), dp(9), quick_x - dp(7))
        self:round(quick_x, dp(7), dp(37), dp(37), dp(9), "l")
        self:icon(quick_x + dp(7), dp(14), dp(23), "sliders")
        self:hit(quick_x, dp(5), dp(40), dp(42), function() self:openQuickControls() end)
    else
        local badge_w = self.W < dp(700) and dp(152) or dp(200)
        local badge_x = palette_x - dp(5) - badge_w
        if badge_x < dp(430) then
            local title_w = max(dp(100), badge_x - dp(66))
            self:text(dp(54), dp(1), "ReadQuest", 18, { bold = true, boxh = dp(25), maxw = title_w })
            self:text(dp(54), dp(26), self:bcText("Details", "Details"), 12,
                { c = "d", boxh = dp(20), maxw = title_w })
            drawHomeHeaderClock(self, dp(185), dp(9), badge_x - dp(50))
        else
            self:text(dp(54), 0, "ReadQuest", 22, { bold = true, boxh = header_h, maxw = dp(145) })
            self:fill(dp(210), dp(10), 2, dp(34), "k")
            self:text(dp(230), 0, self:bcText("Details", "Details"), 21,
                { bold = true, boxh = header_h, maxw = badge_x - dp(294) })
            drawHomeHeaderClock(self, dp(405), dp(9), badge_x - dp(50))
        end
        guide_targets.rank = { x = badge_x, y = dp(5), w = badge_w, h = dp(44) }
        self:round(badge_x, dp(5), badge_w, dp(44), dp(8), "l")
        local badge_text_x = badge_x + (badge_w < dp(170) and dp(41) or dp(47))
        self:text(badge_x + dp(2), dp(8), tostring(rankStarScore(rank_index, passport_mode and 16 or #Core.TITLES)) .. "★", 14,
            { bold = true, align = "center", boxw = dp(36), boxh = dp(34), maxw = dp(36) })
        self:text(badge_text_x, dp(7), "LV " .. tostring(lv), 14,
            { bold = true, boxh = dp(18), maxw = badge_x + badge_w - badge_text_x - dp(5) })
        self:text(badge_text_x, dp(26), Core.shorten(rank_name, badge_w < dp(170) and 14 or 22), 9,
            { c = "d", boxh = dp(18), maxw = badge_x + badge_w - badge_text_x - dp(5) })
        self:hit(badge_x, dp(5), badge_w, dp(44), function()
            self.rank_popup = true
            self.quick_controls_open = false
            self:refresh("ui")
        end)
        if badge_x >= dp(420) then
            local quick_x = badge_x - dp(43)
            guide_targets.quick_controls = { x = quick_x, y = dp(5), w = dp(40), h = dp(42) }
            self:round(quick_x, dp(7), dp(37), dp(37), dp(9), "l")
            self:icon(quick_x + dp(7), dp(14), dp(23), "sliders")
            self:hit(quick_x, dp(5), dp(40), dp(42), function() self:openQuickControls() end)
        end
    end
    self:fill(0, header_h, self.W, 1, "k")

    local content_x, content_y = M, header_h + dp(3)
    local content_w = self.W - 2 * M
    local content_h = max(dp(160), footer_y - content_y - dp(2))
    guide_targets.books = { x = content_x, y = content_y, w = content_w, h = content_h }

    -- Identify recent titles inside the active filter, irrespective of the
    -- sort selected for Classic/Gallery/Tree/Showcase.
    local recent = {}
    for _, record in ipairs(filtered) do recent[#recent + 1] = record end
    table.sort(recent, function(a, b)
        local at, bt = tonumber(a.last_read) or 0, tonumber(b.last_read) or 0
        if at ~= bt then return at > bt end
        return bcLower(a.title or "") < bcLower(b.title or "")
    end)
    self._rq_showcase_filtered = recent
    -- Only book #1 is featured in the main stage. All later titles, including
    -- book #2, join the same quick-shelf sequence below.
    local featured_count = min(1, #recent)

    local shelf_gap, stage_gap = dp(4), dp(8)
    local quick_h = min(dp(136), max(dp(88), floor(content_h * 0.265)))
    local stage_h = max(dp(130), content_h - quick_h - stage_gap)
    local hero_w = (content_w - dp(7)) * 0.60
    local right_x = content_x + hero_w + dp(7)
    local right_w = max(dp(50), content_w - hero_w - dp(7))

    -- The quick shelf begins at book #2. Its available width determines
    -- whether the device shows five, four or three covers at a time.
    local capacity = 5
    if (content_w - shelf_gap * (capacity - 1)) / capacity < dp(70) then capacity = 4 end
    if (content_w - shelf_gap * (capacity - 1)) / capacity < dp(64) then capacity = 3 end
    local quick_area_h = max(dp(24), content_h - stage_h - stage_gap)
    local hide_quick_shelf_metadata = P.state and P.state.cfg
        and P.state.cfg.hide_book_grid_metadata == true
    local show_quick_shelf_metadata = not hide_quick_shelf_metadata and quick_area_h >= dp(58)
    -- When labels are visible, reserve a compact two-line caption area below
    -- each small cover. Hiding metadata gives the covers their full height back.
    local quick_label_h = show_quick_shelf_metadata and dp(25) or 0
    local quick_cover_area_h = max(dp(18), quick_area_h - quick_label_h)
    local quick_cell_w = (content_w - shelf_gap * (capacity - 1)) / capacity
    local quick_cover_w = min(quick_cell_w - dp(4), (quick_cover_area_h - dp(5)) / 1.46)
    quick_cover_w = max(dp(18), quick_cover_w)
    local quick_cover_h = quick_cover_w * 1.46

    local hero = recent[1]
    local hero_rect = nil
    if hero then
        local hero_box_w, hero_box_h = hero_w - dp(3), stage_h - dp(3)
        local hero_x = content_x + (hero_w - hero_box_w) / 2
        local hero_y = content_y + (stage_h - hero_box_h) / 2
        self:bcAddBookCover3D(hero.book_key, hero_x, hero_y, hero_box_w, hero_box_h)
        hero_rect = self._rq_book_cover_regions and self._rq_book_cover_regions[hero.book_key]
        local pct = floor((tonumber(hero.progress) or 0) + 0.5)
        if hero_rect and pct > 0 then
            local badge_w, badge_h = dp(38), dp(20)
            self:round(hero_rect.x + hero_rect.w - badge_w - dp(3), hero_rect.y + dp(4), badge_w, badge_h, dp(5), "k")
            self:text(hero_rect.x + hero_rect.w - badge_w - dp(2), hero_rect.y + dp(4), tostring(pct) .. "%", 9,
                { bold = true, c = "w", align = "center", boxw = badge_w - dp(2), boxh = badge_h })
        end
        self:hit(hero_x, hero_y, hero_box_w, hero_box_h, function()
            self.bc_selected = hero.book_key
            self:bcOpenBook(hero.book_key)
        end)
        guide_targets.showcase_featured = { x = hero_x, y = hero_y, w = hero_box_w, h = hero_box_h }

        -- Full-height, borderless Book Information panel. Its top and bottom
        -- align with the hero cover. Advanced metadata visibility is reserved
        -- for the captions beneath the smaller Quick Shelf covers.
        local panel_x, panel_y, panel_w, panel_h = right_x, hero_y, right_w, hero_box_h
        local panel_pad = dp(4)
        local inner_x = panel_x + panel_pad
        local inner_w = max(dp(20), panel_w - panel_pad * 2)
        -- The Advanced metadata preference belongs to the small Quick Shelf
        -- captions, never to the featured book's title or author.
        -- The seven action buttons retain their existing sizing and layout.
        local action_row_h = dp(50)
        local action_rows_h = action_row_h * 2 + dp(1)
        local action_top = panel_y + panel_h - action_rows_h - dp(2)
        local info_y = panel_y + dp(2)

        -- The panel begins directly with the featured book's title; the
        -- redundant "Book information" heading is intentionally omitted.
        -- Long titles are measured and shortened to no more than three lines.
        local title_size = panel_h >= dp(260) and 24 or 19
        local hero_title = fitTextBoxLines(tostring(hero.title or ""), inner_w,
            title_size, 3, true)
        local title_h = self:para(inner_x, info_y, inner_w, hero_title,
            title_size, { bold = true, align = "left" })
        info_y = info_y + title_h + dp(3)
        local author = bcRecordAuthor(hero, self:bcText("Unknown author", "Chưa rõ tác giả"))
        if info_y + dp(22) < action_top then
            self:text(inner_x, info_y, author, 14, { c = "d", boxh = dp(19), maxw = inner_w })
            info_y = info_y + dp(20)
        end

        -- Reading data reuses the same Book Collection record as Book Details;
        -- this is a presentation-only enlargement with no new file/DB reads.
        local progress = clamp(tonumber(hero.progress) or 0, 0, 100)
        local page = max(1, tonumber(hero.page) or 1)
        local total_pages = max(0, tonumber(hero.pages) or 0)
        local pages_text = total_pages > 0
            and (tostring(min(page, total_pages)) .. "/" .. tostring(total_pages) .. " " .. self:bcText("pages", "trang"))
            or (tostring(page) .. " " .. self:bcText("pages", "trang"))
        self:fill(inner_x, info_y, inner_w, 1, "m")
        info_y = info_y + dp(6)
        self:icon(inner_x, info_y + dp(1), dp(21), "star")
        self:text(inner_x + dp(25), info_y, tostring(floor(progress + 0.5)) .. "%  ·  " .. pages_text, 14,
            { bold = true, boxh = dp(22), maxw = inner_w - dp(25) })
        info_y = info_y + dp(23)
        self:bar(inner_x, info_y, inner_w, dp(10), progress / 100)
        info_y = info_y + dp(14)

        local function infoLine(icon, label, value)
            -- Six compact metadata rows: reduced vertical pitch and icon size
            -- prevent the date/format lines from looking excessively spaced.
            local row_h = dp(22)
            if info_y + row_h > action_top - dp(2) then return false end
            self:icon(inner_x, info_y + dp(3), dp(15), icon)
            local label_w = min(dp(94), inner_w * 0.37)
            self:text(inner_x + dp(20), info_y, label, 12,
                { c = "d", boxh = row_h, maxw = label_w })
            self:text(inner_x + dp(23) + label_w, info_y, value or "—", 12,
                { boxh = row_h, maxw = max(dp(20), inner_w - label_w - dp(25)) })
            info_y = info_y + row_h
            return true
        end
        infoLine("clock", self:bcText("Time", "Thời gian đọc"), Core.fmtTimeShort(hero.seconds or 0, self:lang()))
        infoLine("calendar", self:bcText("Started", "Bắt đầu đọc"), hero.first_opened and bcFormatDate(hero.first_opened) or "—")
        infoLine("clock", self:bcText("Last read", "Đọc gần nhất"), (tonumber(hero.last_read) or 0) > 0 and bcFormatDate(hero.last_read) or "—")
        infoLine("calendar", self:bcText("Finished", "Hoàn thành"), hero.finished_date and bcFormatDate(hero.finished_date) or "—")
        infoLine("book", self:bcText("File size", "Dung lượng"), bcFormatSize(hero.file_size))

        local file_format = tostring(hero.file_format or ""):lower():gsub("^%.", "")
        if file_format == "" then
            local file_path = tostring(hero.book_key or hero.path or "")
            file_format = tostring(file_path:match("%.([^%.%/\\]+)$") or ""):lower()
        end
        infoLine("book", self:bcText("File format", "Định dạng"), file_format ~= "" and file_format:upper() or "—")

        local series_label = tostring(hero.series or "")
        if series_label ~= "" and hero.series_index and hero.series_total then
            series_label = series_label .. " (" .. tostring(hero.series_index) .. "/" .. tostring(hero.series_total) .. ")"
        end
        if series_label ~= "" then infoLine("book", self:bcText("Series", "Bộ sách"), series_label) end
        if type(hero.plan) == "table" and hero.plan.deadline then
            infoLine("calendar", self:bcText("Due", "Hạn kế hoạch"), tostring(hero.plan.deadline))
        end

        local description = tostring(hero.description or "")
        description = description:gsub("<[^>]->", " "):gsub("&nbsp;", " "):gsub("&amp;", "&")
            :gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("%s+", " ")
            :gsub("^%s+", ""):gsub("%s+$", "")
        if description ~= "" and info_y + dp(28) < action_top then
            self:fill(inner_x, info_y, inner_w, 1, "m")
            info_y = info_y + dp(4)
            self:text(inner_x, info_y, self:bcText("Description", "Mô tả tóm tắt"), 14,
                { bold = true, boxh = dp(22), maxw = inner_w })
            info_y = info_y + dp(22)
            local remaining_h = max(dp(24), action_top - info_y - dp(2))
            local max_chars = clamp(floor((inner_w / dp(8.8)) * (remaining_h / dp(20)) * 0.92), 32, 260)
            if #description > max_chars then description = description:sub(1, max_chars - 1) .. "…" end
            self:para(inner_x, info_y, inner_w, description, 13, { c = "d" })
        elseif description == "" then
            local tags = {}
            for _, tag in ipairs(hero.tags or {}) do
                if type(tag) == "string" and tag ~= "" then tags[#tags + 1] = tag end
            end
            for tag in tostring(hero.keywords or ""):gmatch("[^,;]+") do
                tag = tag:gsub("^%s+", ""):gsub("%s+$", "")
                if tag ~= "" then tags[#tags + 1] = tag end
            end
            if #tags > 0 and info_y + dp(18) < action_top then
                self:fill(inner_x, info_y, inner_w, 1, "m")
                info_y = info_y + dp(4)
                self:text(inner_x, info_y, self:bcText("Tags", "Thẻ"), 14,
                    { bold = true, boxh = dp(22), maxw = inner_w })
                info_y = info_y + dp(22)
                local tag_text = table.concat(tags, " · ")
                local remaining_h = max(dp(20), action_top - info_y - dp(2))
                local max_chars = clamp(floor((inner_w / dp(8.5)) * (remaining_h / dp(19)) * 0.9), 16, 120)
                if #tag_text > max_chars then tag_text = tag_text:sub(1, max_chars - 1) .. "…" end
                self:para(inner_x, info_y, inner_w, tag_text, 13, { c = "d" })
            end
        end

        -- Seven compact square icon actions, matching the Book Details screen.
        -- Native KOReader APIs are used for Pause, Reset and Finished so their
        -- status semantics and Reset confirmation remain exactly the same.
        local bc_state = self:bcState()
        local is_favorite = type(bc_state.favorites) == "table" and bc_state.favorites[hero.book_key] == true
        local is_hidden = hero.hidden == true
        local ko_status = hero._ko_book_status
        local filemanagerutil_ok, filemanagerutil = pcall(require, "apps/filemanager/filemanagerutil")

        local function refreshAfterKOReaderBookAction()
            local _, native_status = P:getKOReaderBookState(hero.book_key)
            local state = P:getBookCollectionState()
            local saved = state.books[hero.book_key]
            if type(saved) == "table" and native_status ~= "complete" and saved.manual_finished_at then
                saved.manual_finished_at = nil
                P.dirty = true
                P:save()
            end
            P._rq_bc_records_cache = nil
            P._rq_bc_render_indexes = nil
            if P._rq_doc_progress_cache then P._rq_doc_progress_cache[hero.book_key] = nil end
            if P._rq_bc_metadata_cache then P._rq_bc_metadata_cache[hero.book_key] = nil end
            self._rq_bc_filtered_cache = nil
            self._rq_bc_records_cache = nil
            self._rq_showcase_filtered = nil
            self.bc_selected = hero.book_key
            self.page = 1
            self:refresh("ui")
        end

        local native_reset_button
        if filemanagerutil_ok and type(filemanagerutil.genResetSettingsButton) == "function" then
            local reset_ok, reset_button = pcall(filemanagerutil.genResetSettingsButton,
                hero.book_key, refreshAfterKOReaderBookAction)
            if reset_ok and type(reset_button) == "table" then native_reset_button = reset_button end
        end

        local function applyNativeBookStatus(target_status)
            if not filemanagerutil_ok or type(filemanagerutil.genStatusButtonsRow) ~= "function" then
                self:bcNotify(self:bcText("This KOReader action is not available.", "Thao tác KOReader này hiện không khả dụng."))
                return
            end
            local ok, native_buttons = pcall(filemanagerutil.genStatusButtonsRow,
                hero.book_key, refreshAfterKOReaderBookAction)
            if not ok or type(native_buttons) ~= "table" then
                self:bcNotify(self:bcText("KOReader action failed: ", "Thao tác KOReader thất bại: ") .. tostring(native_buttons))
                return
            end
            local status_index = ({ abandoned = 2, complete = 3 })[target_status]
            local native_button = status_index and native_buttons[status_index] or nil
            if not native_button or type(native_button.callback) ~= "function" then return end
            local state = P:getBookCollectionState()
            state.books[hero.book_key] = state.books[hero.book_key] or {}
            local saved = state.books[hero.book_key]
            saved.manual_finished_at = target_status == "complete" and os.time() or nil
            P.dirty = true
            P:save()
            local action_ok, action_err
            if native_button.enabled == false then
                if target_status ~= ko_status and filemanagerutil.saveSummary then
                    local doc_ok, DocSettings = pcall(require, "docsettings")
                    local list_ok, BookList = pcall(require, "ui/widget/booklist")
                    if doc_ok and list_ok then
                        action_ok, action_err = pcall(function()
                            local doc_settings = DocSettings:open(hero.book_key)
                            local summary = doc_settings:readSetting("summary") or {}
                            summary.status = target_status
                            filemanagerutil.saveSummary(doc_settings, summary)
                            BookList.setBookInfoCacheProperty(hero.book_key, "status", target_status)
                            refreshAfterKOReaderBookAction()
                        end)
                    end
                end
                if action_ok == nil then
                    saved.manual_finished_at = nil
                    P.dirty = true
                    P:save()
                    return
                end
            else
                action_ok, action_err = pcall(native_button.callback)
            end
            if not action_ok then
                saved.manual_finished_at = nil
                P.dirty = true
                P:save()
                self:bcNotify(self:bcText("KOReader action failed: ", "Thao tác KOReader thất bại: ") .. tostring(action_err))
            end
        end

        local function resetNativeBookStatus()
            if not native_reset_button then
                self:bcNotify(self:bcText("This KOReader action is not available.", "Thao tác KOReader này hiện không khả dụng."))
                return
            end
            if native_reset_button.enabled == false or type(native_reset_button.callback) ~= "function" then
                self:bcNotify(self:bcText("Nothing to reset for this book.", "Sách này không có dữ liệu cần đặt lại."))
                return
            end
            local ok, err = pcall(native_reset_button.callback)
            if not ok then self:bcNotify(self:bcText("KOReader action failed: ", "Thao tác KOReader thất bại: ") .. tostring(err)) end
        end

        local action_items = {
            { icon = is_favorite and "heart" or "heart_outline", label = self:bcText("Like", "Thích"), active = is_favorite,
                run = function()
                    P:toggleBookCollectionFlag(hero.book_key, "favorites")
                    P._rq_bc_records_cache = nil; P._rq_bc_render_indexes = nil
                    if P._rq_bc_metadata_cache then P._rq_bc_metadata_cache[hero.book_key] = nil end
                    self.bc_selected = hero.book_key
                    self:refresh("ui")
                end },
            { icon = "pack_settings_pause", label = self:bcText("Pause", "Tạm dừng"), active = ko_status == "abandoned",
                run = function() applyNativeBookStatus("abandoned") end },
            { icon = "rotate", label = self:bcText("Reset", "Đặt lại"), active = false,
                disabled = not (native_reset_button and native_reset_button.enabled ~= false),
                run = resetNativeBookStatus },
            { icon = "pack_settings_book_check", label = self:bcText("Finished", "Hoàn thành"), active = ko_status == "complete",
                run = function() applyNativeBookStatus("complete") end },
            { icon = "pack_folder", label = self:bcText("Collections", "Bộ sưu tập"), active = false,
                run = function() self.bc_selected = hero.book_key; self:bcPopup("membership") end },
            { icon = is_hidden and "eye" or "eye_off", label = is_hidden and self:bcText("Show", "Hiện") or self:bcText("Hide", "Ẩn"), active = is_hidden,
                run = function()
                    if is_hidden then P:restoreBookToCollection(hero.book_key) else P:removeBookFromCollection(hero.book_key) end
                    self.bc_selected = hero.book_key
                    self.bc_tab = "collection"
                    self.bc_genre, self.bc_author, self.bc_series, self.bc_custom_collection, self.bc_custom_folder = nil, nil, nil, nil, nil
                    self.bc_search = nil
                    self.page = 1
                    self:refresh("ui")
                end },
            { icon = "trash", label = self:bcText("Delete", "Xóa sách"), active = false,
                run = function()
                    self:bcConfirm(self:bcText("Delete this book file from the device? This cannot be undone.",
                        "Xóa tệp sách này khỏi thiết bị? Thao tác này không thể hoàn tác."), function()
                        local ok, err = P:deleteBookCollectionFile(hero.book_key)
                        if not ok then
                            self:bcNotify(err or self:bcText("Could not delete the book.", "Không thể xóa sách."))
                            return
                        end
                        self.bc_selected = nil
                        self.bc_scan_done = false
                        self.bc_popup = nil
                        self.page = 1
                        self:go("book_collection")
                        self:bcNotify(self:bcText("Book file deleted from the device.", "Đã xóa tệp sách khỏi thiết bị."))
                    end, nil, self:bcText("Delete", "Xóa"), self:bcText("Cancel", "Hủy"),
                        self:bcText("Delete book file", "Xóa tệp sách"))
                end },
        }
        -- Flat icon-action grid: no rounded boxes or button outlines. Thin
        -- horizontal/vertical separators define the seven tap targets instead.
        -- The original action icon size is retained; labels are doubled (7→14).
        local action_start_y = action_top
        local row_h = action_row_h
        local first_row_items, second_row_items = 4, 3
        self:fill(inner_x, action_start_y + row_h, inner_w, 1, "m")
        local function drawActionCell(item, bx, by, cell_w, cell_h)
            local disabled = item.disabled == true
            local icon_size = dp(18)
            local icon_x = bx + (cell_w - icon_size) / 2
            self:icon(icon_x, by + dp(2), icon_size, item.icon,
                disabled and "d" or (item.active and "k" or "k"))
            self:text(bx + dp(2), by + dp(24), item.label, 14,
                { align = "center", boxw = cell_w - dp(4), boxh = dp(22), maxw = cell_w - dp(4),
                    c = disabled and "d" or "k", bold = item.active })
            self:hit(bx, by, cell_w, cell_h, not disabled and item.run or function()
                self:bcNotify(self:bcText("This action is not available.", "Thao tác này hiện không khả dụng."))
            end)
        end
        for i = 1, first_row_items do
            local item = action_items[i]
            local cell_w = inner_w / first_row_items
            local bx = inner_x + (i - 1) * cell_w
            if i > 1 then self:fill(floor(bx), action_start_y + dp(5), 1, row_h - dp(10), "m") end
            drawActionCell(item, bx, action_start_y, cell_w, row_h)
        end
        for i = 1, second_row_items do
            local item = action_items[first_row_items + i]
            local cell_w = inner_w / second_row_items
            local bx = inner_x + (i - 1) * cell_w
            if i > 1 then self:fill(floor(bx), action_start_y + row_h + dp(5), 1, row_h - dp(10), "m") end
            drawActionCell(item, bx, action_start_y + row_h + dp(1), cell_w, row_h)
        end
        guide_targets.showcase_hero_metadata = { x = panel_x, y = panel_y, w = panel_w, h = panel_h }
    end

    -- Every book after the single featured hero joins the quick-shelf sequence.
    self._rq_home_per_page = capacity
    local quick_count = max(0, #recent - featured_count)
    local pages = max(1, math.ceil(quick_count / capacity))
    self.npages = pages
    self.page = clamp(self.page or 1, 1, pages)
    local quick_first = featured_count + 1 + (self.page - 1) * capacity
    local quick_last = min(#recent, quick_first + capacity - 1)
    local quick_y = content_y + stage_h + stage_gap
    local count = max(0, quick_last - quick_first + 1)
    local cell_gap = shelf_gap
    local cell_w = count > 0 and (content_w - cell_gap * (count - 1)) / count or 0
    local row_w = count * cell_w + max(0, count - 1) * cell_gap
    local row_x = content_x + (content_w - row_w) / 2
    for slot = 1, count do
        local record = recent[quick_first + slot - 1]
        local cell_x = row_x + (slot - 1) * (cell_w + cell_gap)
        local cover_w = quick_cover_w
        local cover_h = quick_cover_h
        local cover_x = cell_x + (cell_w - cover_w) / 2
        local cover_y = quick_y + (quick_cover_area_h - cover_h) / 2
        self:bcAddBookCover3D(record.book_key, cover_x, cover_y, cover_w, cover_h)
        if show_quick_shelf_metadata then
            local caption_y = quick_y + quick_area_h - quick_label_h
            local title = fitCanvasSingleLine(record.title or "", cell_w - dp(6), 9, true)
            local author = fitCanvasSingleLine(
                bcRecordAuthor(record, self:bcText("Unknown author", "Chưa rõ tác giả")),
                cell_w - dp(6), 8, false)
            self:text(cell_x + dp(2), caption_y, title, 9,
                { bold = true, align = "center", boxw = cell_w - dp(4),
                    boxh = dp(13), maxw = cell_w - dp(6) })
            self:text(cell_x + dp(2), caption_y + dp(12), author, 8,
                { c = "d", align = "center", boxw = cell_w - dp(4),
                    boxh = dp(11), maxw = cell_w - dp(6) })
        end
        local cover_rect = self._rq_book_cover_regions and self._rq_book_cover_regions[record.book_key]
        local pct = floor((tonumber(record.progress) or 0) + 0.5)
        if cover_rect and pct > 0 and cover_rect.w >= dp(40) then
            local badge_w, badge_h = dp(30), dp(17)
            self:round(cover_rect.x + cover_rect.w - badge_w - dp(2), cover_rect.y + dp(2), badge_w, badge_h, dp(4), "k")
            self:text(cover_rect.x + cover_rect.w - badge_w - dp(1), cover_rect.y + dp(2), tostring(pct) .. "%", 8,
                { bold = true, c = "w", align = "center", boxw = badge_w - dp(2), boxh = badge_h })
        end
        self:hit(cell_x, quick_y, cell_w, quick_area_h, function()
            self.bc_selected = record.book_key
            self:bcOpenBook(record.book_key)
        end)
    end
    guide_targets.showcase_quick_shelf = { x = content_x, y = quick_y, w = content_w, h = quick_area_h }
    guide_targets.shelf = guide_targets.showcase_quick_shelf

    -- Gallery/Tree-style footer: the Library control remains bottom-left,
    -- existing navigation plugins stay centered, and page arrows sit right.
    guide_targets.footer = { x = 0, y = footer_y, w = self.W, h = footer_h }
    self:fill(0, footer_y, self.W, 1, "k")
    local nav = {
        { self:bcText("Reader", "Độc giả"), "reader_passport", "book" },
        { self:bcText("Settings", "Cài đặt"), "home", "gear" },
    }
    local custom = bc.nav_plugins or {}
    for i = 1, min(#custom, 2) do
        local item = custom[i]
        nav[#nav + 1] = { item.label or item.plugin, item, Icons.has(item.icon) and item.icon or "book", true }
    end
    if #custom > 2 then nav[#nav + 1] = { self:bcText("More", "Thêm"), "navigation_settings", "dots" } end

    local left_zone, right_zone = dp(44), dp(96)
    local nav_start, nav_end = left_zone, self.W - right_zone
    local nav_w = max(dp(32), (nav_end - nav_start) / #nav)
    local show_nav_labels = bc.show_nav_labels ~= false
    for i, item in ipairs(nav) do
        local nx = nav_start + (i - 1) * nav_w
        if portrait then
            if show_nav_labels then
                self:icon(nx + (nav_w - dp(20)) / 2, footer_y + dp(3), dp(20), item[3])
                self:text(nx + dp(2), footer_y + dp(26), item[1], 10,
                    { boxw = nav_w - dp(4), boxh = dp(23), align = "center", maxw = nav_w - dp(6) })
            else
                local icon_size = dp(29)
                self:icon(nx + (nav_w - icon_size) / 2, footer_y + (footer_h - icon_size) / 2, icon_size, item[3])
            end
        else
            if show_nav_labels then
                self:icon(nx + dp(7), footer_y + dp(11), dp(24), item[3])
                self:text(nx + dp(35), footer_y, item[1], 12, { boxh = footer_h, maxw = nav_w - dp(38) })
            else
                local icon_size = dp(30)
                self:icon(nx + (nav_w - icon_size) / 2, footer_y + (footer_h - icon_size) / 2, icon_size, item[3])
            end
        end
        if i > 1 then self:fill(nx, footer_y + dp(8), 1, footer_h - dp(16), "m") end
        self:hit(nx, footer_y, nav_w, footer_h, function()
            if type(item[2]) == "table" then self:bcRunPluginShortcut(item[2])
            elseif item[2] == "navigation_settings" then self:go("navigation_settings")
            else
                if item[2] == "reader_passport" then self.back_screen = "book_collection" end
                self:go(item[2])
            end
        end)
    end

    local menu_x, menu_y, menu_w, menu_h = dp(4), footer_y + dp(6), dp(36), dp(42)
    self:round(menu_x, menu_y, menu_w, menu_h, dp(9), "l")
    self:frame(menu_x, menu_y, menu_w, menu_h, dp(9), 1, "l", "m")
    self:icon(menu_x + dp(7), menu_y + dp(9), dp(22), "pack_reader_controls_profiles")
    self:hit(menu_x - dp(2), footer_y, menu_w + dp(4), footer_h, function() self:bcPopup("gallery_menu") end)
    guide_targets.gallery_menu = { x = menu_x - dp(2), y = footer_y, w = menu_w + dp(4), h = footer_h }

    local pager_x = self.W - right_zone + dp(2)
    local pager_y = footer_y + dp(10)
    local arrow_w, page_w, pager_h = dp(26), dp(37), dp(34)
    self:button(pager_x, pager_y, arrow_w, pager_h, "‹", function()
        if self.page > 1 then self:prevPage() end
    end, { size = 20, style = self.page > 1 and "outline" or "disabled" })
    self:text(pager_x + arrow_w, pager_y, tostring(self.page) .. "/" .. tostring(pages), 10,
        { align = "center", boxw = page_w, boxh = pager_h, c = "d" })
    self:button(pager_x + arrow_w + page_w, pager_y, arrow_w, pager_h, "›", function()
        if self.page < pages then self:nextPage() end
    end, { size = 20, style = self.page < pages and "outline" or "disabled" })
    guide_targets.gallery_pager = { x = pager_x, y = pager_y, w = arrow_w * 2 + page_w, h = pager_h }
end

function Hub:build_book_collection()
    local P, bc = self.plugin, self:bcState()
    local guide_targets = {}
    self._rq_home_guide_targets = guide_targets
    if not self.bc_scan_done then
        self.bc_scan_done = true
        -- A saved directory signature means this library was already scanned.
        -- Do a cheap signature comparison on Home entry instead of repeating a
        -- full metadata scan on every new Hub instance. The normal auto-sync
        -- watcher still discovers later file/statistics changes.
        if not bc.last_scan_signature or bc.last_scan_root ~= P:getBookCollectionRoot()
            or P:bookCollectionFilesystemChanged() then
            local ok, err = P:scanBookCollection(false)
            if not ok then bc.last_scan_error = err end
        end
    elseif P:bookCollectionFilesystemChanged() then
        local ok, err = P:scanBookCollection(false)
        if not ok then bc.last_scan_error = err end
    end
    self:bcScheduleAutoSync()
    local keys, records, genres = self:bcBuildRecords()
    local filtered = self:bcFilteredRecords(keys, records, genres)
    self._rq_home_filtered = filtered
    if bc.home_style == "focus" then
        return self:build_book_collection_focus(keys, records, genres, filtered)
    elseif bc.home_style == "carousel" then
        return self:build_book_collection_beta(keys, records, genres, filtered)
    elseif bc.home_style == "gallery" then
        return self:build_book_collection_gallery(keys, records, genres, filtered)
    elseif bc.home_style == "tree" then
        return self:build_book_collection_tree(keys, records, genres, filtered)
    elseif bc.home_style == "showcase" then
        return self:build_book_collection_showcase(keys, records, genres, filtered)
    elseif bc.home_style == "bookshelf" then
        return self:build_book_collection_bookshelf(keys, records, genres, filtered)
    end
    local selected_in_filter = false
    for _, candidate in ipairs(filtered) do
        if candidate.book_key == self.bc_selected then selected_in_filter = true break end
    end
    if not selected_in_filter then self.bc_selected = filtered[1] and filtered[1].book_key or nil end
    local selected = self.bc_selected and records[self.bc_selected] or nil
    local landscape = self.W > self.H * 1.05
    local M = dp(8)
    local portrait = self.W <= self.H * 1.05
    local header_h, tab_h, footer_h = dp(54), dp(42), (portrait and dp(54) or dp(48))
    local footer_y = self.H - footer_h
    guide_targets.header = { x = 0, y = 0, w = self.W, h = header_h }

    -- Header
    self:fill(0, 0, self.W, header_h, "w")
    -- Book Collection is the ReadQuest home now; no close button beside the logo.
    self:icon(M + dp(4), dp(12), dp(29), "book")
    local passport_mode = P.isReaderPassportMode and P:isReaderPassportMode() or false
    local lv, rank_index, rank_name
    if passport_mode then
        local passport_status = P:getReaderPassportStatus(keys, records) or {}
        lv = tonumber(passport_status.rank) or 0
        rank_index = tonumber(passport_status.rank_index) or 1
        rank_name = passport_status.name or self:bcText("New reader", "Người mới bắt đầu")
    else
        lv = Core.levelInfo(P.state.exp)
        rank_index = Core.titleIndex(lv)
        rank_name = I18N.titleName(self:lang(), rank_index)
    end
    if portrait then
        -- Compact two-line title leaves a reserved area for the player's live level and rank.
        local title_w = max(dp(92), self.W - dp(288))
        self:text(dp(53), dp(1), "ReadQuest", 18, { bold = true, boxh = dp(27), maxw = title_w })
        self:text(dp(53), dp(26), self:bcText("Book Collection", "Thư viện sách"), 13, { boxh = dp(22), c = "d", maxw = title_w })
        local badge_x, badge_w = self.W - dp(130) - M, dp(130)
        guide_targets.rank = { x = badge_x, y = dp(4), w = badge_w, h = dp(44) }
        local badge_stars = rankStarScore(rank_index, passport_mode and 16 or #Core.TITLES)
        self:round(badge_x, dp(4), badge_w, dp(44), dp(8), "l")
        self:text(badge_x + dp(2), dp(7), tostring(badge_stars) .. "★", 13,
            { bold = true, align = "center", boxw = dp(34), boxh = dp(34), maxw = dp(34) })
        self:text(badge_x + dp(39), dp(6), "LV " .. tostring(lv), 12,
            { bold = true, boxh = dp(17), maxw = badge_w - dp(44) })
        self:text(badge_x + dp(39), dp(25), Core.shorten(rank_name, 15), 8,
            { c = "d", boxh = dp(17), maxw = badge_w - dp(44) })
        self:hit(badge_x, dp(4), badge_w, dp(44), function()
            self.rank_popup = true
            self.quick_controls_open = false
            self:refresh("ui")
        end)
        local quick_x = badge_x - dp(43)
        guide_targets.quick_controls = { x = quick_x, y = dp(5), w = dp(40), h = dp(42) }
        drawHomeHeaderClock(self, dp(185), dp(9), quick_x - dp(7))
        self:round(quick_x, dp(7), dp(37), dp(37), dp(9), "l")
        self:icon(quick_x + dp(7), dp(14), dp(23), "sliders")
        self:hit(quick_x, dp(5), dp(40), dp(42), function() self:openQuickControls() end)
    else
        local badge_w = self.W < dp(700) and dp(152) or dp(200)
        local badge_x = self.W - badge_w - M
        if badge_x < dp(430) then
            -- Narrow landscape: stack the title instead of allowing it to
            -- run underneath the level card.
            local title_w = max(dp(100), badge_x - dp(66))
            self:text(dp(54), dp(1), "ReadQuest", 18, { bold = true, boxh = dp(25), maxw = title_w })
            self:text(dp(54), dp(26), self:bcText("Book Collection", "Thư viện sách"), 12, { c = "d", boxh = dp(20), maxw = title_w })
            local header_right = badge_x >= dp(420) and (badge_x - dp(43) - dp(7)) or (badge_x - dp(7))
            drawHomeHeaderClock(self, dp(185), dp(9), header_right)
        else
            self:text(dp(54), 0, "ReadQuest", 22, { bold = true, boxh = header_h, maxw = dp(145) })
            self:fill(dp(210), dp(10), 2, dp(34), "k")
            self:text(dp(230), 0, self:bcText("Book Collection", "Thư viện sách"), 21, { bold = true, boxh = header_h, maxw = badge_x - dp(294) })
            local quick_x = badge_x - dp(43)
            drawHomeHeaderClock(self, dp(405), dp(9), quick_x - dp(7))
        end
        guide_targets.rank = { x = badge_x, y = dp(5), w = badge_w, h = dp(44) }
        self:round(badge_x, dp(5), badge_w, dp(44), dp(8), "l")
        local badge_stars = rankStarScore(rank_index, passport_mode and 16 or #Core.TITLES)
        local badge_text_x = badge_x + (badge_w < dp(170) and dp(41) or dp(47))
        self:text(badge_x + dp(2), dp(8), tostring(badge_stars) .. "★", 14,
            { bold = true, align = "center", boxw = dp(36), boxh = dp(34), maxw = dp(36) })
        self:text(badge_text_x, dp(7), "LV " .. tostring(lv), 14,
            { bold = true, boxh = dp(18), maxw = badge_x + badge_w - badge_text_x - dp(5) })
        self:text(badge_text_x, dp(26), Core.shorten(rank_name, badge_w < dp(170) and 14 or 22), 9,
            { c = "d", boxh = dp(18), maxw = badge_x + badge_w - badge_text_x - dp(5) })
        self:hit(badge_x, dp(5), badge_w, dp(44), function()
            self.rank_popup = true
            self.quick_controls_open = false
            self:refresh("ui")
        end)
        if badge_x >= dp(420) then
            local quick_x = badge_x - dp(43)
            guide_targets.quick_controls = { x = quick_x, y = dp(5), w = dp(40), h = dp(42) }
            self:round(quick_x, dp(7), dp(37), dp(37), dp(9), "l")
            self:icon(quick_x + dp(7), dp(14), dp(23), "sliders")
            self:hit(quick_x, dp(5), dp(40), dp(42), function() self:openQuickControls() end)
        end
    end
    self:fill(0, header_h, self.W, 1, "k")

    -- Top collection tabs
    local tabs = {
        { "collection", self:bcText("Collection", "Bộ sưu tập"), "book", self:bcText("Collection", "Bộ sưu tập") },
        { "favorites", self:bcText("Favorites", "Yêu thích"), "star", self:bcText("Favorites", "Yêu thích") },
        { "tbr", "To Be Read", "bookmark", "TBR" },
        { "reading_again", "Reading Again", "refresh", self:bcText("Read Again", "Đọc lại") },
        { "series", self:bcText("Series", "Bộ sách"), "layers", self:bcText("Series", "Bộ sách") },
    }
    local tab_y = header_h + dp(3)
    local tab_w = (self.W - 2 * M) / #tabs
    self:frame(M, tab_y, self.W - 2 * M, tab_h, dp(10), 1, "w", "k")
    for i, tab in ipairs(tabs) do
        local tx = M + (i - 1) * tab_w
        local count = 0
        if tab[1] == "favorites" then
            for k in pairs(bc.favorites) do
                if bcIsWithinHomeFolder(k, bc.home_folder) and not bc.hidden[k] and records[k] then count = count + 1 end
            end
        elseif tab[1] == "tbr" then
            for path in pairs(P:getReadingPlanState().tbr) do
                if bcIsWithinHomeFolder(path, bc.home_folder) and records[path] and records[path].tbr and not records[path].hidden then count = count + 1 end
            end
        elseif tab[1] == "reading_again" then
            for path, record in pairs(records) do
                if bcIsWithinHomeFolder(path, bc.home_folder) and record and not record.hidden
                    and (record.status == "finished" or record.status == "reading_again") then
                    count = count + 1
                end
            end
        elseif tab[1] == "series" then
            for path, r in pairs(records) do
                if bcIsWithinHomeFolder(path, bc.home_folder) and r.series ~= "" and not r.hidden then count = count + 1 end
            end
        else
            for path, r in pairs(records) do
                if bcIsWithinHomeFolder(path, bc.home_folder) and not r.hidden then count = count + 1 end
            end
        end
        local tab_name = portrait and (tab[4] or tab[2]) or tab[2]
        local compact_name = ({ collection = self:bcText("All", "Tất cả"), favorites = self:bcText("Like", "Thích"),
            tbr = "TBR", reading_again = self:bcText("Again", "Đọc lại"), series = self:bcText("Series", "Bộ") })[tab[1]] or tab_name
        local label = (tab_w < dp(128) and compact_name or tab_name) .. " (" .. tostring(count) .. ")"
        local active = (self.bc_tab or "collection") == tab[1]
        if active then self:round(tx + dp(2), tab_y + dp(2), tab_w - dp(4), tab_h - dp(4), dp(8), "k") end
        if tab_w >= dp(150) then
            self:icon(tx + dp(13), tab_y + dp(12), dp(18), tab[3])
            self:text(tx + dp(38), tab_y + dp(2), label, 13,
                { bold = active, c = active and "w" or "k", align = "left", boxw = tab_w - dp(44), boxh = tab_h - dp(4), maxw = tab_w - dp(48) })
        else
            self:text(tx + dp(3), tab_y + dp(2), label, 12,
                { bold = active, c = active and "w" or "k", align = "center", boxw = tab_w - dp(6), boxh = tab_h - dp(4), maxw = tab_w - dp(10) })
        end
        if i > 1 then self:fill(tx, tab_y + dp(6), 1, tab_h - dp(12), "m") end
        self:hit(tx, tab_y, tab_w, tab_h, function()
            self.bc_tab = tab[1]
            if tab[1] == "collection" then
                self.bc_genre, self.bc_author, self.bc_series = nil, nil, nil
                self.bc_status, self.bc_custom_collection, self.bc_custom_folder, self.bc_search = nil, nil, nil, nil
                self:bcResetCarouselSelection()
            end
            self.page = 1
            self:refresh("ui")
        end)
    end
    guide_targets.categories = { x = M, y = tab_y, w = self.W - 2 * M, h = tab_h }

    local body_y = tab_y + tab_h + dp(7)
    local body_h = footer_y - body_y - dp(5)
    -- The complete left rail can be collapsed so the cover grid uses the full
    -- display width. Keep the preference in the Book Collection state.
    local sidebar_hidden = bc.sidebar_hidden == true
    local gap = dp(8)
    local sidebar_w, detail_w
    if sidebar_hidden then
        sidebar_w, detail_w = 0, 0
    elseif landscape then
        sidebar_w = self.W < dp(820) and dp(152) or dp(184)
        -- A full detail card needs enough vertical space for its cover, history
        -- rows and two action rows. Drop it on short landscape screens rather
        -- than squeezing its contents into the controls below.
        detail_w = (self.W < dp(660) or body_h < dp(250)) and 0
            or (self.W < dp(920) and dp(232) or dp(260))
    else
        sidebar_w, detail_w = dp(174), 0
    end
    local center_x = M + (sidebar_hidden and 0 or sidebar_w + gap)
    local center_w = self.W - center_x - M - detail_w - (detail_w > 0 and gap or 0)
    -- Never force a minimum width that pushes the center pane beyond the
    -- screen edge. Drop the right detail pane first on very narrow landscape.
    if not sidebar_hidden and landscape and center_w < dp(270) and detail_w > 0 then
        detail_w = 0
        center_w = self.W - center_x - M
    end
    if not sidebar_hidden and center_w < dp(250) then
        sidebar_w = dp(138)
        center_x = M + sidebar_w + gap
        center_w = self.W - center_x - M - detail_w - (detail_w > 0 and gap or 0)
    end

    if not sidebar_hidden then
        -- Left sidebar: genres, authors, series, status, and selected-book details.
        guide_targets.sidebar = { x = M, y = body_y, w = sidebar_w, h = body_h }
        self:frame(M, body_y, sidebar_w, body_h, dp(12), 1, "w", "m")
        local side_y = body_y + dp(8)
        local side_row = landscape and (body_h < dp(280) and dp(26) or body_h < dp(360) and dp(29) or dp(34)) or dp(31)
        local function sideRow(label, count, active, callback, icon)
            if active then self:round(M + dp(5), side_y, sidebar_w - dp(10), side_row - dp(3), dp(8), "l") end
            local icon_size = dp(18)
            if icon and Icons.has(icon) then self:icon(M + dp(8), side_y + dp(7), icon_size, icon) end
            local ix = icon and dp(32) or dp(10)
            self:text(M + ix, side_y, label, 13,
                { bold = active, boxh = side_row - dp(3), maxw = sidebar_w - ix - dp(34) })
            if count ~= nil then self:text(M + sidebar_w - dp(29), side_y, tostring(count), 11,
                { align = "right", boxw = dp(21), boxh = side_row - dp(3), c = "d" }) end
            self:hit(M + dp(4), side_y, sidebar_w - dp(8), side_row - dp(3), callback)
            side_y = side_y + side_row
        end
        local visible_genres = landscape and (body_h < dp(280) and 1 or body_h < dp(360) and 2 or 3) or 4
        local quick_tags, quick_seen = {}, {}
        if bc.quick_tags_customized then
            for _, pinned in ipairs(bc.quick_tags or {}) do
                for _, available_tag in ipairs(self.bc_genres or {}) do
                    if bcLower(available_tag) == bcLower(pinned) and not quick_seen[bcLower(available_tag)] then
                        quick_tags[#quick_tags + 1] = available_tag
                        quick_seen[bcLower(available_tag)] = true
                        break
                    end
                end
            end
        else
            for i = 1, min(visible_genres, #self.bc_genres) do
                quick_tags[#quick_tags + 1] = self.bc_genres[i]
                quick_seen[bcLower(self.bc_genres[i])] = true
            end
        end
        local all_books_active = not self.bc_genre and not self.bc_author and not self.bc_series
            and not self.bc_status and not self.bc_custom_collection
            and (not self.bc_search or self.bc_search == "") and (self.bc_tab or "collection") == "collection"
        local all_books_count = #keys
        if type(bc.home_folder) == "string" and bc.home_folder ~= "" then
            local scoped_info = bc.library_folders[bc.home_folder]
            all_books_count = math.max(0, tonumber(scoped_info and scoped_info.book_count) or 0)
        end
        sideRow(self:bcText("All Books", "Tất cả sách"), all_books_count, all_books_active, function()
            self.bc_tab = "collection"
            self.bc_genre, self.bc_author, self.bc_series = nil, nil, nil
            self.bc_status, self.bc_custom_collection, self.bc_custom_folder, self.bc_search = nil, nil, nil, nil
            self:bcResetCarouselSelection()
            self.bc_popup = nil
            self.page = 1
            self:refresh("ui")
        end, "grid")
        local shown_tags = min(visible_genres, #quick_tags)
        for i = 1, shown_tags do
            local tag = quick_tags[i]
            sideRow(tag, genres[tag], self.bc_genre == tag, function() self.bc_genre = tag; self.page = 1; self:refresh("ui") end, bcGenreIcon(tag, i))
        end
        local has_unpinned = false
        for _, tag in ipairs(self.bc_genres or {}) do
            if not quick_seen[bcLower(tag)] then has_unpinned = true; break end
        end
        if #self.bc_genres > 0 or has_unpinned or #quick_tags > visible_genres or bc.quick_tags_customized then
            sideRow(self:bcText("More tags", "Thẻ khác") .. "  ›", nil, self.bc_genre ~= nil,
                function() self:bcPopup("genre") end, "dots")
        end
        side_y = side_y + dp(portrait and 2 or 5)
        self:fill(M + dp(12), side_y, sidebar_w - dp(24), 1, "m"); side_y = side_y + dp(portrait and 3 or 7)
        sideRow(self:bcText("Authors", "Tác giả") .. "  ›", nil, self.bc_author ~= nil,
            function() self:bcPopup("author") end, "book")
        sideRow(self:bcText("Series", "Bộ sách") .. "  ›", nil, self.bc_series ~= nil,
            function() self:bcPopup("series") end, "book")
        sideRow(self:bcText("Reading Status", "Trạng thái") .. "  ›", nil, self.bc_status ~= nil,
            function() self:bcPopup("status") end, "calendar")
        sideRow(self:bcText("My Collections", "Bộ sưu tập") .. "  ›", nil, self.bc_custom_collection ~= nil or self.bc_custom_folder ~= nil,
            function() self:bcPopup("custom_collection") end, "chest")
        local home_folder_path = tostring(bc.home_folder or "")
        local home_folder_name
        if home_folder_path == "" then
            home_folder_name = self:bcText("All folders", "Tất cả thư mục")
        else
            local home_info = bc.library_folders[home_folder_path] or {}
            home_folder_name = bc.library_folder_labels[home_folder_path] or home_info.relative or home_info.name
                or home_folder_path:match("([^/]+)$") or home_folder_path
        end
        sideRow(self:bcText("Home folder", "Thư mục Home") .. ": " .. tostring(home_folder_name), nil,
            home_folder_path ~= "", function() self:bcPopup("home_folder") end, "pack_settings_folder_home_outline")
        if portrait then
            local detail_y = side_y + dp(5)
            local detail_h = body_y + body_h - detail_y - dp(5)
            guide_targets.selected_book = { x = M, y = detail_y, w = sidebar_w, h = max(dp(36), detail_h) }
            self:bcDrawPortraitDetails(selected, M, detail_y, sidebar_w, detail_h)
        end
    end

    -- Search, sorting, layout controls, and a permanent sidebar hide/show toggle.
    local ctl_y, ctl_h = body_y + dp(3), dp(34)
    local side_toggle_w = dp(34)
    guide_targets.toolbar = { x = center_x, y = ctl_y, w = center_w, h = ctl_h }
    self:round(center_x, ctl_y, side_toggle_w, ctl_h, dp(8), "w")
    self:frame(center_x, ctl_y, side_toggle_w, ctl_h, dp(8), 1, "w", "m")
    self:icon(center_x + dp(8), ctl_y + dp(8), dp(18), sidebar_hidden and "sidebar_show" or "sidebar_hide")
    self:hit(center_x, ctl_y, side_toggle_w, ctl_h, function()
        bc.sidebar_hidden = not (bc.sidebar_hidden == true)
        P.dirty = true
        P:save()
        self:refresh("ui")
    end)
    local toolbar_x = center_x + side_toggle_w + dp(5)
    local toolbar_w = center_w - side_toggle_w - dp(5)
    local sort_w, style_w = dp(42), dp(38)
    -- One palette opens the shared list of all Home styles (including Tree).
    local search_w = max(dp(64), toolbar_w - sort_w - style_w - dp(16))
    self:frame(toolbar_x, ctl_y, search_w, ctl_h, dp(8), 1, "w", "m")
    self:icon(toolbar_x + dp(8), ctl_y + dp(8), dp(18), "book")
    self:text(toolbar_x + dp(38), ctl_y, (self.bc_search and self.bc_search ~= "") and self.bc_search or self:bcText("Search books...", "Tìm sách..."), 14,
        { boxh = ctl_h, maxw = search_w - dp(46), c = self.bc_search and self.bc_search ~= "" and "k" or "d" })
    self:hit(toolbar_x, ctl_y, search_w, ctl_h, function() self:bcOpenSearch() end)
    guide_targets.search = { x = toolbar_x, y = ctl_y, w = search_w, h = ctl_h }
    local sort_x = toolbar_x + search_w + dp(6)
    self:button(sort_x, ctl_y, sort_w, ctl_h, "⇅",
        function() self:bcPopup("sort") end, { size = 19 })
    local style_x = sort_x + sort_w + dp(5)
    self:button(style_x, ctl_y, style_w, ctl_h, "", function()
        self:bcPopup("home_style")
    end, { style = "outline", icon = "pack_settings_palette", icon_size = dp(20) })
    guide_targets.layouts = { x = sort_x, y = ctl_y, w = sort_w + dp(5) + style_w, h = ctl_h }

    local content_y = ctl_y + ctl_h + dp(4)
    local content_h = body_y + body_h - content_y - dp(34)
    -- In portrait mode, hiding the sidebar should always use three columns.
    -- The old 560dp width threshold prevented 6-inch e-ink screens from ever
    -- reaching the requested three-cover layout.
    local grid_cols = portrait and (sidebar_hidden and 3 or 2)
        or (center_w < dp(380) and 2 or center_w < dp(520) and 3 or 4)
    local grid_rows = (portrait and sidebar_hidden and bc.view_mode == "grid") and 2
        or (content_h >= dp(290) and 2 or 1)
    local list_row_target = landscape and dp(70) or dp(64)
    local list_per_page = max(1, floor(content_h / list_row_target))
    local per_page = bc.view_mode == "list" and list_per_page or (grid_cols * grid_rows)
    self._rq_home_per_page = per_page
    guide_targets.books = { x = center_x, y = content_y, w = center_w, h = content_h }
    local pages = max(1, math.ceil(#filtered / per_page))
    self.npages = pages
    self.page = clamp(self.page or 1, 1, pages)
    local first = (self.page - 1) * per_page + 1
    local last = min(#filtered, first + per_page - 1)
    if bc.view_mode == "grid" then
        local cols = grid_cols
        local cell_gap = dp(10)
        local cell_w = (center_w - cell_gap * (cols - 1)) / cols
        local rows = math.ceil(per_page / cols)
        local cell_h = content_h / rows
        for i = first, last do
            local local_i = i - first
            local col, row = local_i % cols, floor(local_i / cols)
            local cx = center_x + col * (cell_w + cell_gap)
            local cy = content_y + row * cell_h
            local r = filtered[i]
            local hide_grid_metadata = P.state.cfg and P.state.cfg.hide_book_grid_metadata == true
            local cover_w = min(cell_w - dp(hide_grid_metadata and 4 or 8), portrait and dp(sidebar_hidden and 224 or 198) or dp(174))
            local reserved_below = hide_grid_metadata and dp(8) or dp(54)
            local cover_h = min(cell_h - reserved_below, cover_w * 1.46)
            local cover_x = cx + (cell_w - cover_w) / 2
            local cover_y = cy + dp(2)
            local is_selected = r.book_key == self.bc_selected
            if is_selected then
                self:round(cx + dp(1), cy + dp(1), cell_w - dp(2), cell_h - dp(5), dp(7), "l")
            end
            self:bcAddBookCover3D(r.book_key, cover_x, cover_y, cover_w, cover_h)
            -- Compact percentage badge on the cover keeps the artwork large and uncluttered.
            local pct = tostring(math.floor((r.progress or 0) + 0.5)) .. "%"
            local badge_w, badge_h = dp(38), dp(20)
            self:round(cover_x + cover_w - badge_w - dp(4), cover_y + dp(4), badge_w, badge_h, dp(6), "k")
            self:text(cover_x + cover_w - badge_w - dp(3), cover_y + dp(4), pct, 10,
                { bold = true, c = "w", align = "center", boxw = badge_w - dp(2), boxh = badge_h })
            if not hide_grid_metadata then
                self:text(cx + dp(3), cover_y + cover_h + dp(5), r.title, 14,
                    { bold = true, maxw = cell_w - dp(6) })
                self:text(cx + dp(3), cover_y + cover_h + dp(25), bcRecordAuthor(r, self:bcText("Unknown author", "Chưa rõ tác giả")), 12,
                    { c = "d", maxw = cell_w - dp(6) })
            end
            self:hit(cx, cy, cell_w, cell_h, function()
                self.bc_selected = r.book_key
                self:refresh("ui")
            end)
            -- Show the open badge only on the currently selected large cover.
            -- Tapping another cover selects it first; its badge appears on redraw.
            if is_selected then
                -- Use a labelled, light action chip instead of an icon-only
                -- dark badge. The light surface stays legible on dark covers,
                -- while the words make the action discoverable without guesswork.
                local open_h = dp(30)
                local open_label = self:bcText("OPEN", "MỞ")
                -- The action chip grows only as much as the translated label
                -- needs, and is always clamped to the actual cover width.
                local max_open_w = max(dp(1), cover_w - dp(10))
                local open_font_size = 9
                local label_width = measureCanvasTextWidth(open_label, open_font_size, true)
                while label_width + dp(34) > max_open_w and open_font_size > 7 do
                    open_font_size = open_font_size - 1
                    label_width = measureCanvasTextWidth(open_label, open_font_size, true)
                end
                local show_open_label = label_width + dp(34) <= max_open_w
                local open_w
                if show_open_label then
                    open_w = min(max_open_w, max(dp(72), label_width + dp(34)))
                else
                    -- On exceptionally narrow covers keep a centered book icon
                    -- rather than allowing translated text to spill outside.
                    open_w = min(max_open_w, dp(44))
                end
                local open_x = cover_x + cover_w - open_w - dp(5)
                local open_y = cover_y + cover_h - open_h - dp(5)
                self:round(open_x, open_y, open_w, open_h, dp(7), "w")
                self:frame(open_x, open_y, open_w, open_h, dp(7), 2, "w", "k")
                if show_open_label then
                    self:icon(open_x + dp(6), open_y + dp(7), dp(16), "book", "k")
                    self:text(open_x + dp(25), open_y, open_label, open_font_size,
                        { bold = true, c = "k", align = "center", boxw = max(dp(1), open_w - dp(30)),
                            boxh = open_h, maxw = max(dp(1), open_w - dp(30)) })
                else
                    self:icon(open_x + (open_w - dp(16)) / 2, open_y + dp(7), dp(16), "book", "k")
                end
                self:hit(open_x, open_y, open_w, open_h, function() self:bcOpenBook(r.book_key) end)
            end
        end
    else
        local row_h = content_h / per_page
        for i = first, last do
            local r = filtered[i]
            local yy = content_y + (i - first) * row_h
            if r.book_key == self.bc_selected then
                self:round(center_x + dp(1), yy, center_w - dp(2), row_h - dp(3), dp(7), "l")
            end
            self:bcAddCover(r.book_key, center_x + dp(4), yy + dp(4), dp(42), row_h - dp(11))
            local open_w = dp(58)
            local open_x = center_x + center_w - open_w - dp(5)
            local text_w = max(dp(70), open_x - (center_x + dp(60)) - dp(8))
            self:text(center_x + dp(54), yy + dp(6), r.title, 15, { bold = true, maxw = text_w })
            self:text(center_x + dp(54), yy + dp(27), bcRecordAuthor(r, self:bcText("Unknown author", "Chưa rõ tác giả")), 11, { c = "d", maxw = text_w })
            self:bar(center_x + dp(54), yy + dp(47), max(dp(28), text_w - dp(42)), dp(6), r.progress / 100)
            self:text(center_x + dp(54) + max(dp(28), text_w - dp(38)), yy + dp(42), r.progress .. "%", 10,
                { align = "right", boxw = dp(38), c = "d" })
            self:hit(center_x, yy, center_w, row_h, function()
                self.bc_selected = r.book_key
                self:refresh("ui")
            end)
            -- The row layout keeps the primary reading action visible without
            -- requiring a second tap to select the book first.
            self:button(open_x, yy + (row_h - dp(32)) / 2, open_w, dp(32), self:bcText("Open", "Mở"),
                function() self:bcOpenBook(r.book_key) end, { size = 10, bold = true, style = "outline", r = dp(7) })
        end
    end
    if #filtered == 0 then
        local empty_w = max(dp(150), center_w - dp(24))
        local empty_h = min(dp(190), max(dp(112), content_h - dp(24)))
        local empty_x = center_x + (center_w - empty_w) / 2
        local empty_y = content_y + max(dp(3), (content_h - empty_h) / 2)
        self:frame(empty_x, empty_y, empty_w, empty_h, dp(12), 1, "w", "m")
        if self.bc_custom_collection then
            self:icon(center_x + (center_w - dp(30)) / 2, empty_y + dp(14), dp(30), "book", "m")
            self:text(empty_x + dp(8), empty_y + dp(49), self:bcText("This collection is empty", "Bộ sưu tập này chưa có sách"), 13,
                { bold = true, align = "center", boxw = empty_w - dp(16), maxw = empty_w - dp(16) })
            self:button(empty_x + dp(12), empty_y + dp(82), empty_w - dp(24), dp(40),
                "+ " .. self:bcText("Add books", "Thêm sách"), function()
                    self:bcStartAddBooks(self.bc_custom_collection)
                end, { size = 13, bold = true, style = "solid", r = dp(8) })
        elseif self.bc_custom_folder then
            self:icon(center_x + (center_w - dp(30)) / 2, empty_y + dp(14), dp(30), "pack_settings_folder_outline", "m")
            self:text(empty_x + dp(8), empty_y + dp(49), self:bcText("No indexed books in this folder", "Thư mục này chưa có sách được lập chỉ mục"), 13,
                { bold = true, align = "center", boxw = empty_w - dp(16), maxw = empty_w - dp(16) })
        else
            self:icon(center_x + (center_w - dp(28)) / 2, empty_y + dp(18), dp(28), "search", "m")
            self:text(empty_x + dp(8), empty_y + dp(54), self:bcText("No books match these filters", "Không có sách phù hợp với bộ lọc"), 12,
                { c = "d", align = "center", boxw = empty_w - dp(16), maxw = empty_w - dp(16) })
        end
    end

    local pager_y = body_y + body_h - dp(31)
    -- The old 30dp arrows were difficult to hit on touch e-readers. Expand
    -- each target up to 48dp; on unusually narrow panes, scale them back only
    -- as far as the previous 30dp so the page counter and book statistics do
    -- not overlap.
    local pager_gap, pager_label_w = dp(3), dp(56)
    local pager_w = min(dp(48), max(dp(30), (center_w - dp(100)) / 4))
    local pager_cluster_w = 4 * pager_w + pager_label_w + 4 * pager_gap
    local stats_w = max(dp(24), center_w - pager_cluster_w - dp(8))
    self:text(center_x, body_y + body_h - dp(28), tostring(#filtered) .. " " .. self:bcText("books", "sách") .. "  •  " .. tostring(#genres) .. " " .. self:bcText("tags", "thẻ"), 11,
        { c = "d", align = "center", boxw = stats_w, maxw = stats_w, boxh = dp(28) })
    local pager_x = center_x + center_w - pager_cluster_w
    self:button(pager_x, pager_y, pager_w, dp(28), "«", function()
        if self.page ~= 1 then self.page = 1; self:refresh("partial") end
    end, { size = 16, style = self.page > 1 and "outline" or "disabled" })
    self:button(pager_x + pager_w + pager_gap, pager_y, pager_w, dp(28), "‹", function() self:prevPage() end,
        { size = 20, style = self.page > 1 and "outline" or "disabled" })
    self:text(pager_x + 2 * (pager_w + pager_gap), pager_y, self.page .. " / " .. pages, 12,
        { align = "center", boxw = pager_label_w, boxh = dp(28), c = "d" })
    local next_x = pager_x + 2 * (pager_w + pager_gap) + pager_label_w + pager_gap
    self:button(next_x, pager_y, pager_w, dp(28), "›", function() self:nextPage() end,
        { size = 20, style = self.page < pages and "outline" or "disabled" })
    self:button(next_x + pager_w + pager_gap, pager_y, pager_w, dp(28), "»", function()
        if self.page ~= pages then self.page = pages; self:refresh("partial") end
    end, { size = 16, style = self.page < pages and "outline" or "disabled" })

    if landscape and detail_w > 0 then
        guide_targets.selected_book = { x = center_x + center_w + gap, y = body_y, w = detail_w, h = body_h }
        self:bcDrawDetails(selected, center_x + center_w + gap, body_y, detail_w, body_h)
    end
    if bc.last_scan_error then
        self:text(center_x, body_y + body_h - dp(53), self:bcText("Library scan warning: ", "Cảnh báo quét thư viện: ") .. tostring(bc.last_scan_error), 10,
            { c = "d", maxw = center_w - dp(145) })
        self:hit(center_x, body_y + body_h - dp(56), center_w - dp(130), dp(25), function()
            local ok, result = P:scanBookCollection(true)
            self:bcNotify(ok and (self:bcText("Indexed ", "Đã quét ") .. tostring(result) .. " books") or result)
            self:refresh("ui")
        end)
    end

    -- Bottom navigation strip
    guide_targets.footer = { x = 0, y = footer_y, w = self.W, h = footer_h }
    self:fill(0, footer_y, self.W, 1, "k")
    local passport_mode = true -- this release has no Gamer mode
    local nav = {
        { passport_mode and self:bcText("Reader", "Độc giả") or self:bcText("Quest", "Nhiệm vụ"),
            passport_mode and "reader_passport" or "progression", passport_mode and "book" or "chart" },
        -- The modern Book Collection is already the Home; Settings opens the
        -- legacy dashboard or the Reader Passport landing page, depending on mode.
        { self:bcText("Settings", "Cài đặt"), "home", "gear" },
    }
    local custom = bc.nav_plugins or {}
    for i = 1, min(#custom, 2) do
        local item = custom[i]
        nav[#nav + 1] = { item.label or item.plugin, item, Icons.has(item.icon) and item.icon or "book", true }
    end
    if #custom > 2 then nav[#nav + 1] = { self:bcText("More", "Thêm"), "navigation_settings", "dots" } end
    local nw = self.W / #nav
    local show_nav_labels = bc.show_nav_labels ~= false
    for i, item in ipairs(nav) do
        local nx = (i - 1) * nw
        if portrait then
            if show_nav_labels then
                self:icon(nx + (nw - dp(20)) / 2, footer_y + dp(3), dp(20), item[3])
                self:text(nx + dp(2), footer_y + dp(26), item[1], 11,
                    { boxw = nw - dp(4), boxh = dp(23), align = "center", maxw = nw - dp(6) })
            else
                local icon_size = dp(29)
                self:icon(nx + (nw - icon_size) / 2, footer_y + (footer_h - icon_size) / 2, icon_size, item[3])
            end
        else
            if show_nav_labels then
                self:icon(nx + dp(9), footer_y + dp(11), dp(24), item[3])
                self:text(nx + dp(39), footer_y, item[1], 13, { boxh = footer_h, maxw = nw - dp(42) })
            else
                local icon_size = dp(30)
                self:icon(nx + (nw - icon_size) / 2, footer_y + (footer_h - icon_size) / 2, icon_size, item[3])
            end
        end
        if i > 1 then self:fill(nx, footer_y + dp(8), 1, footer_h - dp(16), "m") end
        self:hit(nx, footer_y, nw, footer_h, function()
            if type(item[2]) == "table" then
                self:bcRunPluginShortcut(item[2])
            elseif item[2] == "navigation_settings" then
                self:go("navigation_settings")
            else
                if item[2] == "reader_passport" then self.back_screen = "book_collection" end
                self:go(item[2])
            end
        end)
    end
end


-- Reader Passport ------------------------------------------------------------
-- A read-only presentation layer over the existing Book Collection index and
-- reading-history buckets. No RPG inventory, boss, or loot state is modified.
function Hub:readerPassportDayMap()
    local st = self.plugin.state or {}
    local history = self.plugin.readKoreaderPassportHistory
        and self.plugin:readKoreaderPassportHistory(false) or nil
    local reset_at = math.max(0, tonumber(st.reader_passport_reset_at) or 0)
    local reset_date = reset_at > 0 and os.date("%Y-%m-%d", reset_at) or nil
    local days = {}
    for date, source in pairs(st.days or {}) do
        -- Daily ReadQuest buckets have no per-page timestamps. Skip the reset
        -- date (Statistics supplies only post-reset events for that day) and
        -- all older dates so the Reader profile truly starts from zero.
        if type(date) == "string" and type(source) == "table"
            and (not reset_date or date > reset_date) then
            local books, pages, seconds = {}, 0, 0
            local has_book_details = type(source.books) == "table" and next(source.books) ~= nil
            if has_book_details then
                for book_key, item in pairs(source.books) do
                    if type(item) == "table" and passportSourceEnabled(self.plugin, book_key, item.file_format) then
                        local copy = {
                            title = tostring(item.title or book_key),
                            pages = math.max(0, tonumber(item.pages) or 0),
                            seconds = math.max(0, tonumber(item.seconds) or 0),
                            file_format = item.file_format,
                            hours = type(item.hours) == "table" and item.hours or {},
                        }
                        books[book_key] = copy
                        pages = pages + copy.pages
                        seconds = seconds + copy.seconds
                    end
                end
            elseif not (history and history.imported_at) and passportSourceSelectedAll(self.plugin) then
                -- Aggregate-only legacy days have no filename to classify.
                -- Count them only in All mode; a custom source selection must
                -- not guess which format produced those old pages.
                pages = math.max(0, tonumber(source.pages) or 0)
                seconds = math.max(0, tonumber(source.seconds) or 0)
            end
            days[date] = {
                pages = pages,
                seconds = seconds,
                goal = tonumber(source.goal) or 0,
                goal_done = source.goal_done == true,
                books = books,
            }
        end
    end
    for date, source in pairs(history and history.days or {}) do
        if type(date) == "string" and type(source) == "table" then
            local target = days[date] or { pages = 0, seconds = 0, goal = 0, goal_done = false, books = {} }
            -- KOReader Statistics days were already filtered by book format.
            -- Use the larger same-day figure instead of adding overlapping data.
            target.pages = math.max(tonumber(target.pages) or 0, tonumber(source.pages) or 0)
            target.seconds = math.max(tonumber(target.seconds) or 0, tonumber(source.seconds) or 0)
            target.books = type(target.books) == "table" and target.books or {}
            for book_key, item in pairs(source.book_details or {}) do
                if type(item) == "table" then
                    local previous = target.books[book_key]
                    if type(previous) ~= "table" then
                        previous = {
                            title = tostring(item.title or book_key),
                            pages = 0, seconds = 0, file_format = item.file_format, hours = {},
                        }
                        target.books[book_key] = previous
                    end
                    previous.title = tostring(item.title or previous.title or book_key)
                    previous.file_format = item.file_format or previous.file_format
                    previous.pages = math.max(tonumber(previous.pages) or 0, tonumber(item.pages) or 0)
                    previous.seconds = math.max(tonumber(previous.seconds) or 0, tonumber(item.seconds) or 0)
                    -- Statistics hourly values are durations in seconds;
                    -- replace any ReadQuest page-count hour buckets with them.
                    if type(item.hours) == "table" and next(item.hours) ~= nil then
                        previous.hours = {}
                        for hour, seconds in pairs(item.hours) do
                            previous.hours[hour] = math.max(0, tonumber(seconds) or 0)
                        end
                    end
                end
            end
            days[date] = target
        end
    end
    -- Page credits made after a Statistics import are a delta, not a competing
    -- lifetime total. Preserve the imported daily baseline and take the larger
    -- of (a) pages newly persisted by KOReader Statistics and (b) live credits
    -- still held by ReadQuest. This prevents 9,519 -> 9,520 -> 9,519 rollbacks.
    local imported_at = math.max(0, tonumber(st.reader_passport_imported_at) or 0)
    local imported_days = type(st.reader_passport_imported_daily_pages) == "table"
        and st.reader_passport_imported_daily_pages or {}
    local live_days = type(st.reader_daily_pages_since_reset) == "table"
        and st.reader_daily_pages_since_reset or {}
    local post_import_delta = 0
    if imported_at > 0 then
        local date_keys = {}
        for date in pairs(imported_days) do date_keys[date] = true end
        for date in pairs(history and history.days or {}) do date_keys[date] = true end
        for date in pairs(live_days) do date_keys[date] = true end
        for date in pairs(date_keys) do
            if type(date) == "string" and date:match("^%d%d%d%d%-%d%d%-%d%d$")
                and (not reset_date or date >= reset_date) then
                local baseline = math.max(0, tonumber(imported_days[date]) or 0)
                local stats_pages = math.max(0, tonumber(history and history.days
                    and history.days[date] and history.days[date].pages) or baseline)
                local stats_delta = math.max(0, stats_pages - baseline)
                local live_delta = math.max(0, tonumber(live_days[date]) or 0)
                local delta = math.max(stats_delta, live_delta)
                post_import_delta = post_import_delta + delta
                local target = days[date] or { pages = 0, seconds = 0, goal = 0, goal_done = false, books = {} }
                target.pages = baseline + delta
                days[date] = target
            end
        end
    else
        -- Before an import (or after Reset), retain the historical max-merge.
        for date, pages in pairs(live_days) do
            if type(date) == "string" and date:match("^%d%d%d%d%-%d%d%-%d%d$")
                and (not reset_date or date >= reset_date) then
                local target = days[date] or { pages = 0, seconds = 0, goal = 0, goal_done = false, books = {} }
                target.pages = math.max(tonumber(target.pages) or 0, tonumber(pages) or 0)
                days[date] = target
            end
        end
    end
    return days, history, post_import_delta
end

local function readerPassportRankDefinitions(self)
    return {
        { min = 0, en = "New reader", vi = "Người mới bắt đầu" },
        { min = 1, en = "Page opener", vi = "Người mở trang sách" },
        { min = 5, en = "Apprentice reader", vi = "Độc giả tập sự" },
        { min = 15, en = "Book companion", vi = "Người bạn của sách" },
        { min = 30, en = "Steadfast reader", vi = "Độc giả chuyên cần" },
        { min = 50, en = "Well-read mind", vi = "Tâm trí uyên bác" },
        { min = 75, en = "Knowledge explorer", vi = "Nhà khám phá tri thức" },
        { min = 100, en = "Scholar", vi = "Học giả" },
        { min = 150, en = "Distinguished scholar", vi = "Học giả tinh hoa" },
        { min = 250, en = "Master bibliophile", vi = "Bậc thầy đọc sách" },
        { min = 400, en = "Literary ambassador", vi = "Đại sứ văn chương" },
        { min = 600, en = "Honored librarian", vi = "Thủ thư danh dự" },
        { min = 850, en = "Keeper of knowledge", vi = "Người gìn giữ tri thức" },
        { min = 1200, en = "Literary sage", vi = "Hiền triết văn chương" },
        { min = 1800, en = "Legendary reader", vi = "Huyền thoại đọc sách" },
        { min = 2500, en = "Grand archivist", vi = "Đại tàng thư" },
    }
end

function Hub:readerPassportMetrics(preloaded_keys, preloaded_records)
    local P, st = self.plugin, self.plugin.state or {}
    local keys, records
    if type(preloaded_keys) == "table" and type(preloaded_records) == "table" then
        keys, records = preloaded_keys, preloaded_records
    else
        keys, records = self:bcBuildRecords()
    end
    local reset_at = math.max(0, tonumber(st.reader_passport_reset_at) or 0)
    local reset_active = reset_at > 0
    local function source_allowed(record_or_path, path_or_hint)
        if type(record_or_path) == "table" then
            local record = record_or_path
            return passportSourceEnabled(P, record.book_key or path_or_hint, record.file_format)
        end
        return passportSourceEnabled(P, record_or_path, path_or_hint)
    end
    local day_map, history, post_import_delta = self:readerPassportDayMap()
    history = history or { books = {}, days = {}, total_pages = 0, total_seconds = 0 }
    local completed_by_key, completed = {}, {}
    local read_book_seen = {}
    local book_read_totals = {}
    local all_book_read_totals = {}
    local sidecar_day_pages = {}
    local authors, genres = {}, {}
    local author_counts, genre_counts = {}, {}
    local longest_book, first_finished = nil, nil
    local current_year = os.date("%Y")
    local completed_this_year = 0

    local function normalized_book_key(title, author)
        return tostring(title or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
            .. "\31" .. tostring(author or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    end
    local function merge_book_totals(target, title, author, read_pages, read_seconds, book_key, partial_md5)
        local key = normalized_book_key(title, author)
        if key == "\31" then return end
        local entry = target[key] or { title = tostring(title or ""), author = tostring(author or ""), pages = 0, seconds = 0 }
        entry.pages = math.max(entry.pages, math.max(0, tonumber(read_pages) or 0))
        entry.seconds = math.max(entry.seconds, math.max(0, tonumber(read_seconds) or 0))
        if book_key and (not entry.book_key or entry.book_key == "") then entry.book_key = book_key end
        if type(partial_md5) == "string" and partial_md5 ~= "" and not entry.partial_md5 then
            entry.partial_md5 = partial_md5:lower()
        end
        target[key] = entry
    end
    local function add_book_read_totals(title, author, read_pages, read_seconds, book_key, partial_md5)
        merge_book_totals(book_read_totals, title, author, read_pages, read_seconds, book_key, partial_md5)
    end
    local function add_all_book_read_totals(title, author, read_pages, read_seconds, book_key, partial_md5)
        merge_book_totals(all_book_read_totals, title, author, read_pages, read_seconds, book_key, partial_md5)
    end
    local add_author
    local function add_read_book(title, author)
        local key = normalized_book_key(title, author)
        if key == "\31" or read_book_seen[key] then return false end
        read_book_seen[key] = true
        add_author(author)
        return true
    end
    add_author = function(value)
        value = tostring(value or "")
        for author in value:gmatch("[^,;]+") do
            author = author:gsub("^%s+", ""):gsub("%s+$", "")
            if author ~= "" then
                local key = author:lower()
                authors[key] = authors[key] or author
                author_counts[key] = (author_counts[key] or 0) + 1
            end
        end
    end
    local function add_genre(value)
        value = tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if value ~= "" then
            local key = value:lower()
            genres[key] = genres[key] or value
            genre_counts[key] = (genre_counts[key] or 0) + 1
        end
    end
    -- Statistics history may retain only title/author or an old path. Resolve
    -- those entries to the current library file (MD5 first, then unique title +
    -- author) so the timeline can render the actual front cover when available.
    local library_by_identity, library_by_title, library_by_md5 = {}, {}, {}
    for _, path in ipairs(keys or {}) do
        local record = records and records[path]
        if record then
            local identity = normalized_book_key(record.title, record.author)
            library_by_identity[identity] = library_by_identity[identity] or {}
            library_by_identity[identity][#library_by_identity[identity] + 1] = path
            local title_key = normalized_book_key(record.title, "")
            library_by_title[title_key] = library_by_title[title_key] or {}
            library_by_title[title_key][#library_by_title[title_key] + 1] = path
            local md5 = tostring(record.partial_md5 or ""):lower()
            if md5 ~= "" then library_by_md5[md5] = path end
        end
    end
    local function resolve_completed_book_key(title, author, book_key, partial_md5)
        if type(book_key) == "string" and book_key ~= "" and records and records[book_key] then
            return book_key
        end
        local md5 = tostring(partial_md5 or ""):lower()
        if md5 ~= "" and library_by_md5[md5] then return library_by_md5[md5] end
        local matches = library_by_identity[normalized_book_key(title, author)] or {}
        if #matches == 1 then return matches[1] end
        -- Older Statistics databases sometimes omit or alter the author. A
        -- unique title match is safe; duplicate titles remain deliberately
        -- unresolved so the timeline never shows the wrong cover.
        local title_matches = library_by_title[normalized_book_key(title, "")] or {}
        if #title_matches == 1 then return title_matches[1] end
        return nil
    end
    local function add_completed(title, author, pages, finish_date, source, book_key, partial_md5)
        title = tostring(title or ""):gsub("^%s+", ""):gsub("%s+$", "")
        author = tostring(author or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if title == "" then return end
        book_key = resolve_completed_book_key(title, author, book_key, partial_md5)
        local key = normalized_book_key(title, author)
        local old = completed_by_key[key]
        local counted_date = nil
        if not old then
            local item = {
                title = title, author = author, pages = math.max(0, tonumber(pages) or 0),
                finished_date = type(finish_date) == "string" and finish_date or nil,
                source = source,
                book_key = type(book_key) == "string" and book_key ~= "" and book_key or nil,
            }
            completed_by_key[key] = item
            completed[#completed + 1] = item
            counted_date = item.finished_date
        else
            if (not old.finished_date or old.finished_date == "") and type(finish_date) == "string" then
                old.finished_date = finish_date
                counted_date = finish_date
            end
            if (not old.book_key or old.book_key == "") and type(book_key) == "string" and book_key ~= "" then
                old.book_key = book_key
            end
        end
        if type(counted_date) == "string" and counted_date:match("^%d%d%d%d%-%d%d%-%d%d$") then
            if counted_date:sub(1, 4) == current_year then completed_this_year = completed_this_year + 1 end
        end
        if type(finish_date) == "string" and finish_date:match("^%d%d%d%d%-%d%d%-%d%d$") then
            if not first_finished or finish_date < first_finished.date then
                first_finished = { title = title, author = author, date = finish_date }
            end
        end
        pages = math.max(0, tonumber(pages) or 0)
        if pages > 0 and (not longest_book or pages > longest_book.pages) then
            longest_book = { title = title, pages = pages, author = author }
        end
    end

    -- Library books contribute to Reader Passport only when their file format
    -- is enabled in Advanced > Statistics data sources. The same decision is
    -- applied to completed-book rank, pages, author/genre counts and timeline.
    if not reset_active then
        for _, path in ipairs(keys) do
            local record = records[path]
            if record and source_allowed(record, path) then
                local was_read = record.status == "finished" or record.status == "reading_again"
                    or (tonumber(record.page) or 0) > 1 or (tonumber(record.progress) or 0) > 0
                    or (tonumber(record.legacy_read_pages) or 0) > 0 or (tonumber(record.seconds) or 0) > 0
                if was_read then
                    local visual_pages = math.max(0, tonumber(record.legacy_read_pages) or 0)
                    if visual_pages <= 0 then visual_pages = math.max(0, (tonumber(record.page) or 0) - 1) end
                    if visual_pages <= 0 then visual_pages = 1 end
                    local visual_seconds = math.max(0, tonumber(record.legacy_read_seconds) or 0,
                        tonumber(record.seconds) or 0)
                    add_all_book_read_totals(record.title, record.author,
                        visual_pages, visual_seconds, record.book_key or path, record.partial_md5)
                    add_read_book(record.title, record.author)
                    add_book_read_totals(record.title, record.author, record.legacy_read_pages,
                        record.legacy_read_seconds, record.book_key or path, record.partial_md5)
                    for date, day_pages in pairs(record.legacy_days or {}) do
                        if type(date) == "string" and date:match("^%d%d%d%d%-%d%d%-%d%d$") then
                            sidecar_day_pages[date] = (sidecar_day_pages[date] or 0) + math.max(0, tonumber(day_pages) or 0)
                        end
                    end
                    for _, tag in ipairs(record.tags or {}) do add_genre(tag) end
                    for tag in tostring(record.keywords or ""):gmatch("[^,;]+") do add_genre(tag) end
                end
                if record.status == "finished" or record.status == "reading_again" then
                    add_completed(record.title, record.author, record.pages, record.finished_date,
                        "library", record.book_key or path)
                end
            end
        end
    end -- not reset_active: historical collection / DocSettings are excluded after Reset.

    -- Add historical KOReader Statistics books even if their files are no
    -- longer in the current library. Deduplicate by title + author against the
    -- collection records above.
    local read_books = 0
    for _, book in ipairs(history.books or {}) do
        local has_activity = (tonumber(book.pages_read) or 0) > 0 or (tonumber(book.seconds) or 0) > 0
        if has_activity and source_allowed(book, book.book_key) then
            add_all_book_read_totals(book.title, book.author, book.pages_read, book.seconds, book.book_key, book.md5)
            read_books = read_books + 1
            add_read_book(book.title, book.author)
            add_book_read_totals(book.title, book.author, book.pages_read, book.seconds, book.book_key, book.md5)
            if book.finished then
                add_completed(book.title, book.author, book.total_pages, book.finished_date,
                    "statistics", book.book_key, book.md5)
            end
        end
    end

    -- Legacy per-book sidecars contain timestamp -> page events. Sum pages
    -- across books for each date, then take the maximum against Statistics DB
    -- / ReadQuest day buckets to avoid counting the same history twice.
    for date, pages in pairs(sidecar_day_pages) do
        local target = day_map[date] or { pages = 0, seconds = 0, goal = 0, goal_done = false, books = {} }
        target.pages = math.max(tonumber(target.pages) or 0, pages)
        day_map[date] = target
    end

    -- Reading enthusiasm is a rolling 30-calendar-day indicator. It uses the
    -- same source-filtered daily reading seconds as the Reader Passport, so
    -- imported KOReader Statistics and live ReadQuest tracking share one view.
    -- A day is considered active after at least one minute of recorded reading.
    local recent_30_seconds, recent_30_active_days = 0, 0
    local recent_30_today = os.date("%Y-%m-%d")
    for offset = 29, 0, -1 do
        local date = Core.addDateDays(recent_30_today, -offset)
        local day = day_map[date]
        local seconds = math.max(0, tonumber(day and day.seconds) or 0)
        recent_30_seconds = recent_30_seconds + seconds
        if seconds >= 60 then recent_30_active_days = recent_30_active_days + 1 end
    end
    -- The gauge combines regularity and accumulated reading time. Reaching
    -- 30 active days fills the consistency scale; 15 hours in the 30-day
    -- window fills the time scale. Either sustained daily reading or a strong
    -- amount of actual reading time can move the needle toward Passionate.
    local recent_30_consistency = clamp(recent_30_active_days / 30, 0, 1)
    local recent_30_time = clamp(recent_30_seconds / (30 * 30 * 60), 0, 1)
    local enthusiasm_score = (1 - (1 - recent_30_consistency) * (1 - recent_30_time)) * 100

    local active_dates, first_active_date = {}, nil
    local best_day = nil
    for date, day in pairs(day_map) do
        if type(date) == "string" and date:match("^%d%d%d%d%-%d%d%-%d%d$")
            and ((tonumber(day.pages) or 0) > 0 or (tonumber(day.seconds) or 0) > 0) then
            active_dates[#active_dates + 1] = date
            if not first_active_date or date < first_active_date then first_active_date = date end
            if not best_day or (tonumber(day.pages) or 0) > best_day.pages then
                best_day = { date = date, pages = tonumber(day.pages) or 0, seconds = tonumber(day.seconds) or 0 }
            end
        end
    end
    table.sort(active_dates)
    local reading_streak, best_reading_streak, previous_active_date = 0, 0, nil
    for _, date in ipairs(active_dates) do
        if previous_active_date and Core.addDateDays(previous_active_date, 1) == date then
            reading_streak = reading_streak + 1
        else
            reading_streak = 1
        end
        if reading_streak > best_reading_streak then best_reading_streak = reading_streak end
        previous_active_date = date
    end

    local top_author, top_author_count, top_genre, top_genre_count
    for key, value in pairs(authors) do
        if not top_author_count or (author_counts[key] or 0) > top_author_count then
            top_author, top_author_count = value, author_counts[key] or 0
        end
    end
    for key, value in pairs(genres) do
        if not top_genre_count or (genre_counts[key] or 0) > top_genre_count then
            top_genre, top_genre_count = value, genre_counts[key] or 0
        end
    end

    local total_active_books = 0
    for _ in pairs(read_book_seen) do total_active_books = total_active_books + 1 end
    local tracked_pages, tracked_seconds, top_books = 0, 0, {}
    for _, book_totals in pairs(book_read_totals) do
        tracked_pages = tracked_pages + (tonumber(book_totals.pages) or 0)
        tracked_seconds = tracked_seconds + (tonumber(book_totals.seconds) or 0)
        if (tonumber(book_totals.pages) or 0) > 0 or (tonumber(book_totals.seconds) or 0) > 0 then
            top_books[#top_books + 1] = book_totals
        end
    end
    local day_map_pages = 0
    for _, day in pairs(day_map) do
        day_map_pages = day_map_pages + math.max(0, tonumber(day.pages) or 0)
    end
    tracked_pages = math.max(tracked_pages, day_map_pages)
    if (tonumber(st.reader_passport_imported_at) or 0) > 0 then
        local imported_total = math.max(0, tonumber(st.reader_passport_imported_total_pages) or 0)
        tracked_pages = math.max(tracked_pages, imported_total + math.max(0, tonumber(post_import_delta) or 0))
    end
    local function sort_book_totals(list)
        table.sort(list, function(a, b)
            if (tonumber(a.pages) or 0) ~= (tonumber(b.pages) or 0) then
                return (tonumber(a.pages) or 0) > (tonumber(b.pages) or 0)
            end
            if (tonumber(a.seconds) or 0) ~= (tonumber(b.seconds) or 0) then
                return (tonumber(a.seconds) or 0) > (tonumber(b.seconds) or 0)
            end
            return tostring(a.title) < tostring(b.title)
        end)
    end
    sort_book_totals(top_books)
    -- Session analytics use the same selected source formats. Legacy sessions
    -- without a book path remain visible only in All mode.
    local top_books_all = {}
    for _, book_totals in pairs(all_book_read_totals) do
        if (tonumber(book_totals.pages) or 0) > 0 or (tonumber(book_totals.seconds) or 0) > 0 then
            top_books_all[#top_books_all + 1] = book_totals
        end
    end
    sort_book_totals(top_books_all)
    local longest_session, sessions_in_window = 0, 0
    for _, session in ipairs(st.sessions or {}) do
        local ended_at = tonumber(session.ended_at) or tonumber(session.started_at) or 0
        if (not reset_active or ended_at > reset_at)
            and passportSourceEnabled(P, session.book_key) then
            sessions_in_window = sessions_in_window + 1
            longest_session = math.max(longest_session, tonumber(session.seconds) or 0)
        end
    end
    local metrics = {
        library_books = #keys,
        read_books = total_active_books,
        completed_books = #completed,
        completed_this_year = completed_this_year,
        tracked_pages = tracked_pages,
        tracked_seconds = tracked_seconds,
        authors = 0,
        genres = 0,
        active_days = #active_dates,
        best_streak = best_reading_streak,
        longest_book = longest_book,
        first_finished = first_finished,
        first_active_date = first_active_date,
        top_author = top_author,
        top_author_count = top_author_count or 0,
        top_genre = top_genre,
        top_genre_count = top_genre_count or 0,
        best_day = best_day,
        longest_session = longest_session,
        sessions_in_window = sessions_in_window,
        recent_30_seconds = recent_30_seconds,
        recent_30_active_days = recent_30_active_days,
        enthusiasm_score = clamp(enthusiasm_score, 0, 100),
        history_imported = history.imported_at ~= nil,
        history_source = history.source or "",
        history_books = read_books,
        top_books = top_books,
        top_books_all = top_books_all,
    }
    local reader_ranks = readerPassportRankDefinitions(self)
    local rank_index = 1
    for i, rank in ipairs(reader_ranks) do
        if metrics.completed_books >= rank.min then rank_index = i end
    end
    local current_rank, next_rank = reader_ranks[rank_index], reader_ranks[rank_index + 1]
    metrics.reader_rank = rank_index -- Internal 1-based tier index for star scoring.
    metrics.reader_level = math.max(0, rank_index - 1) -- Reader-facing level starts at LV 0.
    metrics.reader_rank_name = self:bcText(current_rank.en, current_rank.vi)
    metrics.reader_rank_min = current_rank.min
    metrics.reader_rank_next = next_rank and next_rank.min or nil
    metrics.reader_rank_progress = next_rank
        and clamp((metrics.completed_books - current_rank.min) / math.max(1, next_rank.min - current_rank.min), 0, 1) or 1
    metrics.page_title, metrics.page_stars, metrics.page_target, metrics.page_progress, metrics.page_rank_index =
        readerPageMilestone(self:lang(), metrics.tracked_pages)
    P._rq_reader_passport_status_cache = {
        lang = self:lang(), rank = metrics.reader_level, rank_index = rank_index, name = metrics.reader_rank_name,
        completed_books = metrics.completed_books,
        rank_min = metrics.reader_rank_min, next_target = metrics.reader_rank_next,
        progress = metrics.reader_rank_progress,
        page_title = metrics.page_title, page_stars = metrics.page_stars,
        page_current = metrics.tracked_pages, page_target = metrics.page_target,
        page_progress = metrics.page_progress, page_rank_index = metrics.page_rank_index,
        daily_history = day_map,
    }
    for _ in pairs(authors) do metrics.authors = metrics.authors + 1 end
    for _ in pairs(genres) do metrics.genres = metrics.genres + 1 end

    local awards = {}
    local function add_award(id, title, desc, value, target, icon, stars)
        awards[#awards + 1] = {
            id = id, title = title, desc = desc,
            value = math.max(0, tonumber(value) or 0), target = target,
            icon = icon or "trophy", stars = clamp(tonumber(stars) or 3, 0, 5),
        }
    end
    local function add_milestones(prefix, values, value, names, noun_en, noun_vi, icon)
        for i, target in ipairs(values) do
            local title = readerAwardMilestoneTitle(self:lang(), prefix, target, i, names)
            add_award(prefix .. "_" .. tostring(target), title,
                self:bcText("Reach " .. passportMetricText(target) .. " " .. noun_en,
                    "Đạt mốc " .. passportMetricText(target) .. " " .. noun_vi), value, target, icon,
                rankStarScore(i, #values))
        end
    end
    add_milestones("books", {1, 5, 10, 25, 50, 100, 250, 500, 1000, 2000}, metrics.completed_books,
        { "Người mới bắt đầu", "Mầm đọc sách", "Người yêu sách", "Tủ sách đang lớn", "Độc giả uyên bác", "Học giả", "Bậc thầy thư viện", "Đại sứ văn chương", "Huyền thoại đọc sách", "Đại tàng thư" }, "books", "cuốn sách", "book")
    add_milestones("pages", {10, 50, 100, 300, 500, 1000, 5000, 10000, 25000, 50000, 100000, 250000, 500000, 1000000}, metrics.tracked_pages,
        { "Mười trang đầu tiên", "Năm mươi trang", "Trăm trang khai mở", "Ba trăm trang bền bỉ", "Năm trăm trang", "Ngàn trang tri thức", "Hành trình năm ngàn trang", "Vạn trang khai trí", "Người bền bỉ lật trang", "Biển trang sách", "Kho tri thức trăm ngàn", "Đại dương văn bản", "Thư khố nửa triệu trang", "Triệu trang huyền thoại" }, "pages read", "trang đã đọc", "book")
    add_milestones("streak", {7, 14, 30, 60, 100, 180, 365, 500, 730, 1000}, metrics.best_streak,
        { "Một tuần bền bỉ", "Hai tuần không ngắt quãng", "Thói quen thành hình", "Hai tháng chuyên tâm", "Trăm ngày kiên định", "Nửa năm cùng sách", "Một năm đồng hành", "Năm trăm ngày bền chí", "Hai năm không rời trang sách", "Ngàn ngày kiên tâm" }, "consecutive reading days", "ngày đọc liên tục", "calendar")
    add_milestones("authors", {5, 10, 25, 50, 100, 250}, metrics.authors,
        { "Năm tiếng nói mới", "Người gặp gỡ tác giả", "Chân trời tác giả", "Năm mươi góc nhìn", "Bách gia tri thức", "Thư viện của nhiều thế hệ" }, "authors", "tác giả", "users")
    add_milestones("genres", {5, 10, 20, 30, 50}, metrics.genres,
        { "Năm miền khám phá", "Đa dạng tri thức", "Hai mươi chân trời", "Người đọc đa lĩnh vực", "Bản đồ tri thức rộng lớn" }, "subjects / tags", "chủ đề / thẻ sách", "layers")
    add_milestones("active_days", {30, 100, 365, 730, 1000}, metrics.active_days,
        { "Ba mươi ngày có đọc", "Trăm ngày có dấu chân", "Một năm hiện diện", "Hai năm tích lũy", "Ngàn ngày cùng sách" }, "active reading days", "ngày có hoạt động đọc", "calendar")
    local longest_pages = metrics.longest_book and tonumber(metrics.longest_book.pages) or 0
    add_milestones("long_book", {300, 500, 800, 1200, 2000}, longest_pages,
        { "Vượt qua cuốn sách dày", "Người chinh phục sách dài", "Tâm trí bền bỉ", "Qua ngàn trang sách", "Đỉnh cao kiên nhẫn" }, "pages in one book", "trang trong một cuốn sách", "book")
    local best_day_pages = metrics.best_day and tonumber(metrics.best_day.pages) or 0
    add_milestones("best_day", {50, 100, 200, 300, 500}, best_day_pages,
        { "Ngày đọc hứng khởi", "Trăm trang trong ngày", "Ngày của tri thức", "Ba trăm trang tập trung", "Ngày đọc phi thường" }, "pages in one day", "trang trong một ngày", "sun")
    add_milestones("year_books", {12, 25, 50, 75, 100}, metrics.completed_this_year,
        { "Mỗi tháng một cuốn", "Một năm phong phú", "Năm mươi câu chuyện", "Mùa đọc rực rỡ", "Trăm cuốn trong năm" }, "books completed this year", "cuốn hoàn thành trong năm nay", "calendar")
    local earned = 0
    for _, award in ipairs(awards) do
        award.unlocked = award.value >= award.target
        if award.unlocked then earned = earned + 1 end
    end
    metrics.completed_list = completed
    metrics.daily_history = day_map
    metrics.awards, metrics.awards_earned = awards, earned
    if type(P._rq_reader_passport_status_cache) == "table" then
        P._rq_reader_passport_status_cache.awards = awards
        P._rq_reader_passport_status_cache.awards_earned = earned
        -- ReaderUI and FileManager have different plugin instances. This
        -- process-wide immutable-ish snapshot lets ReaderReady reuse Home's
        -- expensive calculations without rebuilding the library/SQLite data.
        UIManager._readquest_reader_passport_status_cache = P._rq_reader_passport_status_cache
    end
    return metrics
end

function Hub.getReaderPassportStatus(plugin, force, preloaded_keys, preloaded_records)
    if not plugin then return nil end
    local cached = plugin._rq_reader_passport_status_cache
    local current_lang = type(plugin.lang) == "function" and plugin:lang() or nil
    if not force and type(cached) == "table" and tonumber(cached.rank) and cached.lang == current_lang
        and type(cached.awards) == "table" then return cached end
    local shared = UIManager._readquest_reader_passport_status_cache
    if not force and type(shared) == "table" and tonumber(shared.rank) and shared.lang == current_lang
        and type(shared.awards) == "table" then
        plugin._rq_reader_passport_status_cache = shared
        return shared
    end
    if not force and plugin._rq_defer_heavy_passport_metrics
        and type(cached) == "table" and cached.lang == current_lang then
        return cached
    end
    -- The metrics builder uses only plugin data and Book Collection helpers;
    -- provide the Hub method table without constructing or displaying a widget.
    local helper = setmetatable({ plugin = plugin }, { __index = Hub })
    local ok, metrics = pcall(helper.readerPassportMetrics, helper, preloaded_keys, preloaded_records)
    if not ok or type(metrics) ~= "table" then return nil end
    return plugin._rq_reader_passport_status_cache or {
        lang = current_lang, rank = metrics.reader_level or 0, rank_index = metrics.reader_rank or 1, name = metrics.reader_rank_name,
        completed_books = metrics.completed_books or 0,
        rank_min = metrics.reader_rank_min or 0,
        next_target = metrics.reader_rank_next,
        progress = metrics.reader_rank_progress or 0,
        page_title = metrics.page_title, page_stars = metrics.page_stars or 0,
        page_current = metrics.tracked_pages or 0, page_target = metrics.page_target or 10,
        page_progress = metrics.page_progress or 0, page_rank_index = metrics.page_rank_index or 1,
        daily_history = metrics.daily_history,
    }
end

-- A lightweight milestone lookup for callers that already hold a page
-- total. It intentionally avoids scanning the library or querying Statistics.
function Hub.getReaderPageMilestone(lang, pages)
    return readerPageMilestone(lang or "en", math.max(0, tonumber(pages) or 0))
end

-- Increment the cached Reader page milestone without re-reading SQLite on every
-- page turn. The fresh metrics cache is populated once; subsequent credited
-- pages update the visible count and percentage immediately.
function Hub.bumpReaderPageStatus(plugin, delta)
    if not plugin then return nil end
    local current_lang = type(plugin.lang) == "function" and plugin:lang() or nil
    local status = plugin._rq_reader_passport_status_cache
    if type(status) ~= "table" or status.lang ~= current_lang then
        local shared = UIManager._readquest_reader_passport_status_cache
        if type(shared) == "table" and shared.lang == current_lang and type(shared.awards) == "table" then
            status = shared
            plugin._rq_reader_passport_status_cache = shared
        elseif plugin._rq_defer_heavy_passport_metrics and type(plugin.getReaderPassportStatus) == "function" then
            status = plugin:getReaderPassportStatus()
        else
            status = Hub.getReaderPassportStatus(plugin, true)
        end
    end
    if type(status) ~= "table" then return nil end
    local pages = math.max(0, tonumber(status.page_current) or 0) + math.max(0, tonumber(delta) or 0)
    local title, stars, target, progress, index = readerPageMilestone(
        type(plugin.lang) == "function" and plugin:lang() or "en", pages)
    status.page_current = pages
    status.page_title = title
    status.page_stars = stars
    status.page_target = target
    status.page_progress = progress
    status.page_rank_index = index
    plugin._rq_reader_passport_status_cache = status
    if not plugin._rq_defer_heavy_passport_metrics and type(status.awards) == "table" then
        UIManager._readquest_reader_passport_status_cache = status
    end
    return status
end

function Hub:exportReaderPassportPNG(options)
    options = type(options) == "table" and options or {}
    local P = self.plugin
    local function exportFailure(message)
        if not options.silent then self:bcNotify(message) end
    end
    local is_reader = P.isReaderPassportMode and P:isReaderPassportMode() or false
    local metrics = self:readerPassportMetrics()
    local st = P.state or {}
    local lv, rem, need = Core.levelInfo(tonumber(st.exp) or 0)
    local rank_index = is_reader and (metrics.reader_rank or 1) or Core.titleIndex(lv)
    local rank_total = is_reader and #readerPassportRankDefinitions(self) or #Core.TITLES
    local rank_name = is_reader and (metrics.reader_rank_name or "Độc giả") or I18N.titleName(self:lang(), rank_index)
    local stars = rankStarScore(rank_index, rank_total)
    local profile_label = is_reader and self:bcText("READER PROFILE", "HỒ SƠ ĐỘC GIẢ") or self:bcText("GAMER PROFILE", "HỒ SƠ GAME THỦ")
    local current_level = is_reader and (self:bcText("Rank", "Bậc") .. " " .. tostring(metrics.reader_level or 0)) or ("LV " .. tostring(lv))
    local stat_a_value = is_reader and passportMetricText(metrics.tracked_pages) or passportMetricText(st.exp)
    local stat_a_label = is_reader and self:bcText("PAGES READ", "TRANG ĐÃ ĐỌC") or "EXP TÍCH LŨY"
    local stat_b_value = is_reader and Core.fmtTime(metrics.tracked_seconds, self:lang()) or passportMetricText(st.defeated)
    local stat_b_label = is_reader and self:bcText("READING TIME", "THỜI GIAN ĐỌC") or "BOSS ĐÃ HẠ"
    local stat_c_value = is_reader and passportMetricText(metrics.authors) or passportMetricText(#(st.loot or {}))
    local stat_c_label = is_reader and self:bcText("AUTHORS READ", "TÁC GIẢ ĐÃ ĐỌC") or "VẬT PHẨM SỞ HỮU"
    local stat_d_value = is_reader and passportMetricText(metrics.active_days) or passportMetricText(metrics.completed_books)
    local stat_d_label = is_reader and self:bcText("ACTIVE DAYS", "NGÀY CÓ HOẠT ĐỘNG") or "SÁCH ĐÃ HOÀN THÀNH"
    local lower_summary = is_reader
        and (tostring(metrics.awards_earned or 0) .. " / " .. tostring(#(metrics.awards or {})) .. " " .. self:bcText("achievements earned", "danh hiệu đã đạt") .. " · " .. tostring(metrics.best_streak or 0) .. " " .. self:bcText("days", "ngày") .. " " .. self:bcText("longest reading streak", "chuỗi ngày đọc dài nhất"))
        or (passportMetricText(st.exp) .. " EXP · " .. passportMetricText(st.defeated) .. " BOSS · " .. passportMetricText(#(st.loot or {})) .. " VẬT PHẨM")
    local year = os.date("%Y")
    local function svgText(x, y, value, size, color, weight, anchor)
        return string.format('<text x="%d" y="%d" font-family="sans-serif" font-size="%d" fill="%s" font-weight="%s" text-anchor="%s">%s</text>',
            x, y, size, color or "#332F29", weight or "400", anchor or "start", passportXmlEscape(value))
    end
    local rows = {}
    for i = 1, 5 do
        local visual_books = metrics.top_books_all or metrics.top_books
        local book = visual_books and visual_books[i]
        local title = book and book.title or (i == 1 and self:bcText("No book data yet", "Chưa có dữ liệu") or "—")
        local pages = book and (passportMetricText(book.pages) .. " " .. self:bcText("pages", "trang")) or ""
        rows[#rows + 1] = svgText(112, 970 + (i - 1) * 30, tostring(i) .. ". " .. Core.shorten(title, 48), 17, "#3D382F", "600")
        rows[#rows + 1] = svgText(788, 970 + (i - 1) * 30, pages, 15, "#766D60", "500", "end")
    end
    local svg_parts = {
        '<svg xmlns="http://www.w3.org/2000/svg" width="900" height="1200" viewBox="0 0 900 1200">',
        '<rect width="900" height="1200" fill="#F2EBDD"/>',
        '<rect x="28" y="28" width="844" height="1144" rx="30" fill="#F8F4EB" stroke="#A99A7F" stroke-width="4"/>',
        '<rect x="54" y="54" width="792" height="82" rx="18" fill="#E8E0CD"/>',
        svgText(450, 108, "READQUEST", 34, "#3D382F", "700", "middle"),
        svgText(450, 178, profile_label, 25, "#806744", "700", "middle"),
        svgText(450, 212, year .. " · " .. current_level .. " · " .. tostring(stars) .. "★", 19, "#766D60", "600", "middle"),
        svgText(450, 270, rank_name, 32, "#3D382F", "700", "middle"),
        '<rect x="105" y="300" width="690" height="10" rx="5" fill="#DDD3BF" stroke="#8B806D" stroke-width="2"/>',
        '<rect x="108" y="303" width="' .. tostring(math.floor(684 * (is_reader and (metrics.reader_rank_progress or 0) or (rem / math.max(1, need)))) ) .. '" height="4" rx="2" fill="#75664F"/>',
        svgText(450, 340, is_reader and (tostring(metrics.completed_books) .. " CUỐN SÁCH HOÀN THÀNH") or (passportMetricText(st.exp) .. " EXP TÍCH LŨY"), 22, "#806744", "700", "middle"),
        '<rect x="82" y="390" width="350" height="160" rx="18" fill="#EAE1D2"/>',
        '<rect x="468" y="390" width="350" height="160" rx="18" fill="#EAE1D2"/>',
        '<rect x="82" y="572" width="350" height="160" rx="18" fill="#EAE1D2"/>',
        '<rect x="468" y="572" width="350" height="160" rx="18" fill="#EAE1D2"/>',
        svgText(112, 462, stat_a_value, 44, "#3D382F", "700"),
        svgText(112, 512, stat_a_label, 17, "#766D60", "600"),
        svgText(498, 462, stat_b_value, 44, "#3D382F", "700"),
        svgText(498, 512, stat_b_label, 17, "#766D60", "600"),
        svgText(112, 644, stat_c_value, 44, "#3D382F", "700"),
        svgText(112, 694, stat_c_label, 17, "#766D60", "600"),
        svgText(498, 644, stat_d_value, 44, "#3D382F", "700"),
        svgText(498, 694, stat_d_label, 17, "#766D60", "600"),
        '<path d="M82 770 H818" stroke="#C8BBA6" stroke-width="2"/>',
        svgText(450, 820, is_reader and self:bcText("TOP 5 FEATURED BOOKS", "TOP 5 CUỐN SÁCH NỔI BẬT") or self:bcText("TOP 5 BOOKS IN YOUR JOURNEY", "TOP 5 CUỐN SÁCH TRONG HÀNH TRÌNH"), 19, "#3D382F", "700", "middle"),
    }
    for _, row in ipairs(rows) do svg_parts[#svg_parts + 1] = row end
    svg_parts[#svg_parts + 1] = '<path d="M82 1125 H818" stroke="#C8BBA6" stroke-width="2"/>'
    svg_parts[#svg_parts + 1] = svgText(450, 1150, lower_summary, 15, "#3D382F", "600", "middle")
    svg_parts[#svg_parts + 1] = svgText(450, 1166, "READQUEST · " .. (is_reader and self:bcText("Reader", "Độc giả") or self:bcText("Gamer", "Game thủ")), 11, "#766D60", "500", "middle")
    svg_parts[#svg_parts + 1] = '</svg>'
    local svg = table.concat(svg_parts, "\n")

    local root = self.plugin:getBookCollectionRoot()
    if type(root) ~= "string" or root == "" then
        exportFailure(self:bcText("Could not find the KOReader home folder for export.", "Không tìm được thư mục Home của KOReader để lưu thẻ."))
        return false
    end
    local lfs_ok, lfs = pcall(require, "libs/libkoreader-lfs")
    if not lfs_ok or type(lfs) ~= "table" or type(lfs.mkdir) ~= "function" then
        exportFailure(self:bcText("Filesystem support is unavailable.", "Không có thư viện thao tác tệp để xuất thẻ."))
        return false
    end
    local out_dir = root:gsub("/+$", "") .. "/ReadQuest Exports"
    local attr_ok, attr = pcall(lfs.attributes, out_dir)
    if not attr_ok or not attr or attr.mode ~= "directory" then
        local mkdir_ok, made = pcall(lfs.mkdir, out_dir)
        if not mkdir_ok or not made then
            exportFailure(self:bcText("Could not create the export folder: ", "Không thể tạo thư mục xuất: ") .. out_dir)
            return false
        end
    end
    -- This function exports only user-requested share cards.
    local mode_stem = is_reader and "ReadQuest-Reader-Level-" or "ReadQuest-Gamer-Level-"
    local stem = mode_stem .. os.date("%Y%m%d-%H%M%S")
    local output = out_dir .. "/" .. stem .. ".png"
    local suffix = 2
    while true do
        local exists_ok, exists = pcall(lfs.attributes, output)
        if not exists_ok or not exists then break end
        output = out_dir .. "/" .. stem .. "-" .. suffix .. ".png"
        suffix = suffix + 1
        if suffix > 99 then
            if not options.silent then
                self:bcNotify(self:bcText("Too many exports with the same timestamp.", "Quá nhiều bản xuất cùng thời điểm."))
            end
            return false
        end
    end
    local render_ok, rendered = pcall(RenderImage.renderImageData, RenderImage, svg, #svg, false, 900, 1200)
    if not render_ok or not rendered then
        exportFailure(self:bcText("KOReader could not render the share card.", "KOReader không thể dựng ảnh thẻ chia sẻ."))
        return false
    end
    local save_detail
    local function exported_file_is_valid()
        local check_ok, info = pcall(lfs.attributes, output)
        if not check_ok or type(info) ~= "table" or info.mode ~= "file"
            or (tonumber(info.size) or 0) <= 32 then
            return false
        end
        -- Verify the PNG signature instead of accepting a partially written file.
        local open_ok, file = pcall(io.open, output, "rb")
        if not open_ok or not file then return false end
        local read_ok, signature = pcall(file.read, file, 8)
        pcall(file.close, file)
        return read_ok and signature == "\137PNG\r\n\26\n"
    end

    -- Use KOReader's own BlitBuffer PNG writer (the same primitive used by
    -- Framebuffer:shot). This avoids repacking raw RGB rows with a second FFI
    -- encoder, which is sensitive to pixel format, stride and pointer layout.
    local write_call_ok, write_result, write_error = pcall(function()
        return rendered:writePNG(output, false)
    end)
    if not write_call_ok then
        save_detail = tostring(write_result)
    elseif write_result == false or write_result == nil then
        save_detail = tostring(write_error or "BlitBuffer:writePNG returned false")
    end

    -- Older KOReader builds may expose a renderer buffer type that the PNG
    -- writer cannot encode directly. Try a regular RGB24 copy as a safe fallback.
    if not exported_file_is_valid() then
        local normalized
        local fallback_ok, fallback_result, fallback_error = pcall(function()
            local width, height = rendered:getWidth(), rendered:getHeight()
            if not width or not height or width < 1 or height < 1 then
                error("Invalid rendered image dimensions")
            end
            normalized = BlitBuffer.new(width, height, BlitBuffer.TYPE_BBRGB24)
            normalized:fill(BlitBuffer.COLOR_WHITE)
            normalized:blitFrom(rendered, 0, 0, 0, 0, width, height)
            return normalized:writePNG(output, false)
        end)
        if normalized and type(normalized.free) == "function" then
            pcall(normalized.free, normalized)
        end
        if not fallback_ok then
            save_detail = tostring(fallback_result)
        elseif fallback_result == false or fallback_result == nil then
            save_detail = tostring(fallback_error or save_detail or "RGB24 PNG fallback returned false")
        end
    end
    local saved_to_disk = exported_file_is_valid()
    if type(rendered.free) == "function" then pcall(rendered.free, rendered) end
    if not saved_to_disk then
        pcall(os.remove, output)
        exportFailure(self:bcText("Could not save the PNG: ", "Không thể lưu PNG: ")
            .. tostring(save_detail or "KOReader did not create a valid PNG file in the export folder."))
        return false
    end

    local success_text = is_reader and self:bcText("Reader profile saved to: ", "Đã lưu thẻ hồ sơ Độc giả tại: ") or self:bcText("Gamer profile saved to: ", "Đã lưu thẻ hồ sơ Game thủ tại: ")
    -- Share-card exports are user-initiated and unrelated to KOReader sleep.
    if not options.silent then self:bcNotify(success_text .. output) end
    return true, output
end

function Hub:scheduleRankPopupCoverRefresh()
    if not self.rank_popup or (self.screen ~= "book_collection" and self.screen ~= "home") then return end
    self._rank_cover_refresh_attempts = (self._rank_cover_refresh_attempts or 0) + 1
    if self._rank_cover_refresh_attempts > 10 then return end
    if self._rank_cover_refresh_timer then return end
    self._rank_cover_refresh_timer = UIManager:scheduleIn(5, function()
        self._rank_cover_refresh_timer = nil
        if not self.rank_popup or (self.screen ~= "book_collection" and self.screen ~= "home") then return end
        if type(UIManager.isWidgetShown) == "function" then
            local shown_ok, shown = pcall(UIManager.isWidgetShown, UIManager, self)
            if shown_ok and not shown then return end
        end
        local P = self.plugin
        local manager = P and P.getBookInfoManager and P:getBookInfoManager() or nil
        local extracting = false
        if manager and type(manager.isExtractingInBackground) == "function" then
            local ok, value = pcall(manager.isExtractingInBackground, manager)
            extracting = ok and value == true
        end
        self:refresh("partial")
        if extracting then self:scheduleRankPopupCoverRefresh() end
    end)
end

function Hub:ensureRankPopupCovers(top_books)
    if self._rank_cover_extraction_started then return end
    local P = self.plugin
    local manager = P and P.getBookInfoManager and P:getBookInfoManager() or nil
    if not manager or type(manager.getBookInfo) ~= "function"
        or type(manager.extractInBackground) ~= "function" then
        return
    end
    local currently_extracting = false
    if type(manager.isExtractingInBackground) == "function" then
        local ok, value = pcall(manager.isExtractingInBackground, manager)
        currently_extracting = ok and value == true
    end
    local started = false
    if not currently_extracting then
        local lfs_ok, lfs = pcall(require, "libs/libkoreader-lfs")
        local pending = {}
        for i = 1, math.min(5, #(top_books or {})) do
            local book = top_books[i]
            local path = book and book.book_key
            -- Include the currently open document too: its KOReader cover may
            -- not yet exist in BookInfoManager's cache even though it was read.
            if type(path) == "string" and path ~= "" then
                local is_file = false
                if lfs_ok and lfs and type(lfs.attributes) == "function" then
                    local attr_ok, attr = pcall(lfs.attributes, path)
                    is_file = attr_ok and type(attr) == "table" and attr.mode == "file"
                end
                if is_file then
                    local info_ok, info = pcall(manager.getBookInfo, manager, path, false)
                    -- cover_fetched=Y means KOReader has already tried this
                    -- file (including archives). Do not keep retrying a format
                    -- which its document provider explicitly reports unsupported.
                    local has_cover = info_ok and type(info) == "table" and info.has_cover == "Y"
                    self._rank_cover_retry_attempted = self._rank_cover_retry_attempted or {}
                    local attempted = self._rank_cover_retry_attempted[path] == true
                    if not has_cover and not attempted then
                        pending[#pending + 1] = {
                            filepath = path,
                            cover_specs = { max_cover_w = 320, max_cover_h = 460 },
                        }
                        self._rank_cover_retry_attempted[path] = true
                    end
                end
            end
        end
        if #pending > 0 then
            -- KOReader's BookInfoManager extracts EPUB/PDF/CBZ covers in a
            -- subprocess. Never open or decode a large comic archive in paint().
            local call_ok, launched = pcall(manager.extractInBackground, manager, pending)
            if not call_ok or launched == false then return end
            started = true
            self._rank_cover_extraction_started = true
        end
    end
    if currently_extracting or started then
        self:scheduleRankPopupCoverRefresh()
    end
end

function Hub:drawHomeRankPopup()
    local P, st = self.plugin, self.plugin.state or {}
    local is_reader = P.isReaderPassportMode and P:isReaderPassportMode() or false
    local metrics = self:readerPassportMetrics()
    local lv, rem, need = Core.levelInfo(tonumber(st.exp) or 0)
    local rank_index = is_reader and (metrics.reader_rank or 1) or Core.titleIndex(lv)
    local rank_total = is_reader and #readerPassportRankDefinitions(self) or #Core.TITLES
    local rank_name = is_reader and (metrics.reader_rank_name or "Người mới bắt đầu") or I18N.titleName(self:lang(), rank_index)
    local rank_stars = rankStarScore(rank_index, rank_total)
    local progress = is_reader and (metrics.reader_rank_progress or 0) or (rem / math.max(1, need))
    local top_books = is_reader and (metrics.top_books_all or metrics.top_books or {}) or (metrics.top_books_all or metrics.top_books or {})

    -- Resolve Statistics rows back to actual library files. Exact MD5 is the
    -- most reliable key; title/author matching is only a fallback for legacy rows.
    local library_keys, library_records = self:bcBuildRecords()
    local function cover_match_key(value)
        return tostring(value or ""):lower():gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    end
    local by_md5, by_title = {}, {}
    for _, path in ipairs(library_keys or {}) do
        local record = library_records and library_records[path]
        if record then
            local md5 = tostring(record.partial_md5 or ""):lower()
            if md5 ~= "" then by_md5[md5] = path end
            local title_key = cover_match_key(record.title)
            if title_key ~= "" then
                by_title[title_key] = by_title[title_key] or {}
                by_title[title_key][#by_title[title_key] + 1] = {
                    path = path, author = cover_match_key(record.author),
                }
            end
        end
    end
    local lfs_ok, lfs = pcall(require, "libs/libkoreader-lfs")
    for _, book in ipairs(top_books) do
        local path = book and book.book_key
        local valid_path = false
        if type(path) == "string" and path ~= "" and lfs_ok and lfs and type(lfs.attributes) == "function" then
            local attr_ok, attr = pcall(lfs.attributes, path)
            valid_path = attr_ok and type(attr) == "table" and attr.mode == "file"
        end
        if book and not valid_path then
            local md5 = tostring(book.partial_md5 or ""):lower()
            local selected = md5 ~= "" and by_md5[md5] or nil
            if not selected then
                local matches = by_title[cover_match_key(book.title)] or {}
                local author_key = cover_match_key(book.author)
                local unique_title_match = #matches == 1 and matches[1].path or nil
                for _, candidate in ipairs(matches) do
                    if author_key ~= "" and candidate.author == author_key then
                        selected = candidate.path
                        break
                    end
                end
                selected = selected or unique_title_match
            end
            if selected then book.book_key = selected end
        end
    end
    -- KOReader Statistics retains historical entries after a source file is
    -- deleted. Keep those entries in numeric history, but show only files that
    -- still exist in the Top 5 cover strip (so no blank, untappable covers).
    local available_top_books = {}
    for _, book in ipairs(top_books or {}) do
        local path = book and book.book_key
        local valid_path = false
        if type(path) == "string" and path ~= "" and lfs_ok and lfs and type(lfs.attributes) == "function" then
            local attr_ok, attr = pcall(lfs.attributes, path)
            valid_path = attr_ok and type(attr) == "table" and attr.mode == "file"
        end
        if valid_path then
            available_top_books[#available_top_books + 1] = book
            if #available_top_books >= 5 then break end
        end
    end
    top_books = available_top_books
    self._rank_cover_count = #top_books
    self:ensureRankPopupCovers(top_books)

    -- Keep matching 9% proportional margins on all four sides by using
    -- the same 82% footprint for width and height.
    local M = dp(10)
    -- Keep the popup centered with balanced margins: use the same 82%
    -- footprint on both axes instead of making it noticeably wider than tall.
    local pw = math.min(self.W - dp(24), math.max(dp(270), math.floor(self.W * 0.82)))
    local ph = math.min(self.H - dp(24), math.max(dp(360), math.floor(self.H * 0.82)))
    local px, py = math.floor((self.W - pw) / 2), math.floor((self.H - ph) / 2)
    local inner_x, inner_w = px + M, pw - M * 2
    local compact = ph < dp(430)

    -- Tapping outside closes the card without covering the Home underneath visually.
    self:hit(0, 0, self.W, self.H, function()
        self.rank_popup = nil
        self._rank_cover_offset = nil
        self._rank_cover_count = nil
        self._rank_cover_extraction_started = nil
        if self._rank_cover_refresh_timer then
            pcall(UIManager.unschedule, UIManager, self._rank_cover_refresh_timer)
            self._rank_cover_refresh_timer = nil
        end
        self:refresh("ui")
    end)
    self:round(px, py, pw, ph, dp(13), "w")
    self:frame(px, py, pw, ph, dp(13), dp(2), "w", "k")
    self:frame(px + dp(4), py + dp(4), pw - dp(8), ph - dp(8), dp(10), 1, "w", "m")
    self:hit(px, py, pw, ph, function() end)

    local function close_popup()
        self.rank_popup = nil
        self._rank_cover_offset = nil
        self._rank_cover_count = nil
        self._rank_cover_extraction_started = nil
        if self._rank_cover_refresh_timer then
            pcall(UIManager.unschedule, UIManager, self._rank_cover_refresh_timer)
            self._rank_cover_refresh_timer = nil
        end
        self:refresh("ui")
    end
    local close_size = dp(26)
    self:text(px + pw - close_size - dp(6), py + dp(4), "×", 20,
        { bold = true, align = "center", boxw = close_size, boxh = close_size })
    self:hit(px + pw - close_size - dp(6), py + dp(4), close_size, close_size, close_popup)

    self:text(inner_x, py + dp(6), is_reader and self:bcText("READER PROFILE", "HỒ SƠ ĐỘC GIẢ") or self:bcText("GAMER PROFILE", "HỒ SƠ GAME THỦ"),
        compact and 16 or 18,
        { bold = true, align = "center", boxw = inner_w, boxh = dp(23), maxw = inner_w })
    self:line(inner_x + dp(8), py + dp(30), inner_x + inner_w - dp(8), py + dp(30), 1, "m")

    local rank_y = py + dp(34)
    local rank_h = dp(compact and 46 or 52)
    -- The rank, star and achievement name sit directly on the plain white
    -- popup canvas; no gray card or shaded badge is drawn behind them.
    local star_box = dp(compact and 39 or 44)
    self:text(inner_x + dp(5), rank_y + dp(2), "★", compact and 21 or 23,
        { bold = true, align = "center", boxw = star_box, boxh = dp(25), maxw = star_box })
    self:text(inner_x + dp(5), rank_y + dp(26), tostring(rank_stars), compact and 10 or 11,
        { bold = true, align = "center", boxw = star_box, boxh = dp(13), maxw = star_box })
    local detail_x = inner_x + star_box + dp(12)
    local rank_label = is_reader and (self:bcText("Rank", "Bậc") .. " " .. tostring(metrics.reader_level or 0) .. " · " .. rank_name)
        or ("LV " .. tostring(lv) .. " · " .. rank_name)
    self:text(detail_x, rank_y + dp(4), rank_label, compact and 14 or 16,
        { bold = true, maxw = inner_w - star_box - dp(22), boxh = dp(18) })
    local progress_text = is_reader
        and (tostring(metrics.completed_books or 0) .. (metrics.reader_rank_next and (" / " .. tostring(metrics.reader_rank_next) .. " " .. self:bcText("books", "cuốn")) or (" " .. self:bcText("books", "cuốn") .. " · " .. self:bcText("maximum", "tối đa"))))
        or (passportMetricText(st.exp) .. " / " .. passportMetricText(tonumber(st.exp or 0) + rem) .. " EXP")
    self:text(detail_x, rank_y + dp(compact and 21 or 23), progress_text, compact and 11 or 13,
        { c = "d", maxw = inner_w - star_box - dp(22), boxh = dp(13) })
    self:bar(detail_x, rank_y + rank_h - dp(11), inner_w - star_box - dp(22), dp(5), progress)

    -- Three framed figures: title, large value, then a centered icon underneath.
    local stats_y = rank_y + rank_h + dp(4)
    local stats_h = dp(compact and 61 or 66)
    local stats_gap = dp(4)
    local stat_w = (inner_w - stats_gap * 2) / 3
    local passed = math.max(0, rank_index - 1)
    local hours = math.floor((tonumber(metrics.tracked_seconds) or 0) / 3600)
    local stats = {
        { label = self:bcText("Levels passed", "Cấp đã qua"), value = tostring(passed), icon = "pack_settings_star" },
        { label = self:bcText("Books completed", "Sách hoàn thành"), value = passportMetricText(metrics.completed_books), icon = "pack_book_open" },
        { label = self:bcText("Reading hours", "Giờ đọc"), value = passportMetricText(hours), icon = "clock" },
    }
    for i, stat in ipairs(stats) do
        local sx = inner_x + (i - 1) * (stat_w + stats_gap)
        self:frame(sx, stats_y, stat_w, stats_h, dp(6), 1, "w", "m")
        self:text(sx + dp(2), stats_y + dp(3), stat.label, compact and 11 or 12,
            { bold = true, align = "center", boxw = stat_w - dp(4), boxh = dp(14), maxw = stat_w - dp(4) })
        self:text(sx + dp(2), stats_y + dp(15), stat.value, compact and 20 or 23,
            { bold = true, align = "center", boxw = stat_w - dp(4), boxh = dp(22), maxw = stat_w - dp(4) })
        local stat_icon = dp(compact and 16 or 18)
        self:icon(sx + (stat_w - stat_icon) / 2, stats_y + stats_h - stat_icon - dp(3), stat_icon, stat.icon, "m")
    end

    local books_title_y = stats_y + stats_h + dp(11)
    self:text(inner_x, books_title_y, self:bcText("MY TOP 5 READ BOOKS", "SÁCH NỔI BẬT CỦA TÔI · TOP 5"), compact and 13 or 15,
        { bold = true, align = "center", boxw = inner_w, boxh = dp(22) })
    local fan_y = books_title_y + dp(34)
    local footer_h = dp(compact and 32 or 36)
    local footer_y = py + ph - footer_h - dp(7)
    -- Quick Stats is anchored directly above the Share/Close buttons. Its
    -- contents use a compact 3x2 grid with enough internal padding, while the
    -- cover viewport is strictly clipped to the real gap between the headings.
    local summary_h = dp(compact and 116 or 122)
    local summary_y = footer_y - summary_h - dp(7)
    -- Keep a real breathing gap under the Top 5 heading and above Quick Stats.
    -- The cover fan is allowed to overlap sideways, never vertically into text.
    local cover_top = fan_y + dp(12)
    local cover_bottom = summary_y - dp(16)
    local cover_area_h = math.max(0, cover_bottom - cover_top)
    local cover_w = 0
    if cover_area_h >= dp(40) then
        cover_w = math.min(dp(compact and 220 or 270), math.floor(inner_w * 0.72), math.floor(cover_area_h / 1.43))
    end
    local cover_h = cover_w > 0 and math.min(math.floor(cover_w * 1.43), cover_area_h) or 0
    local count = math.min(5, #top_books)
    if count > 0 and cover_w > 0 and cover_h > 0 then
        local selected = ((tonumber(self._rank_cover_offset) or 1) - 1) % count + 1
        local left_index = ((selected - 2) % count) + 1
        local right_index = (selected % count) + 1
        local center_x = inner_x + inner_w / 2
        local center_y = cover_top + math.max(0, (cover_area_h - cover_h) / 2)
        local side_w = math.floor(cover_w * 0.74)
        local side_h = math.floor(cover_h * 0.88)
        local side_y = center_y + math.floor((cover_h - side_h) / 2) + dp(4)
        local left_x = math.max(inner_x, center_x - math.floor(cover_w / 2) - math.floor(side_w * 0.60))
        local right_x = math.min(inner_x + inner_w - side_w, center_x + math.floor(cover_w / 2) - math.floor(side_w * 0.40))
        local function draw_cover(index, x, y, w, h, is_center)
            local book = top_books[index]
            if not book or type(book.book_key) ~= "string" or book.book_key == "" then return end
            self:bcAddCover(book.book_key, x, y, w, h, 0, true)
            local open_path = book.book_key
            self:hit(x, y, w, h, function() self:bcOpenBook(open_path) end)
        end
        -- Back cards are rendered first so the selected book is always on top.
        if count > 1 then draw_cover(left_index, left_x, side_y, side_w, side_h, false) end
        if count > 2 and right_index ~= left_index then draw_cover(right_index, right_x, side_y, side_w, side_h, false) end
        local center_index = selected
        draw_cover(center_index, center_x - cover_w / 2, center_y, cover_w, cover_h, true)
        -- Small position dots and explicit arrow buttons make the hidden covers
        -- discoverable even for readers who do not know the swipe gesture.
        if count > 1 then
            local dot_gap, dot_size = dp(10), dp(4)
            local dots_w = count * dot_size + (count - 1) * dot_gap
            local dots_x = inner_x + (inner_w - dots_w) / 2
            local dots_y = summary_y - dp(7)
            for i = 1, count do
                self:circle(dots_x + (i - 1) * (dot_size + dot_gap) + dot_size / 2,
                    dots_y, dot_size / 2, i == selected and "k" or "m")
            end

            local arrow_size = dp(29)
            local arrow_y = center_y + math.floor((cover_h - arrow_size) / 2)
            local left_arrow_x = inner_x + dp(2)
            local right_arrow_x = inner_x + inner_w - arrow_size - dp(2)
            local function draw_cover_arrow(x, glyph, direction)
                self:round(x, arrow_y, arrow_size, arrow_size, dp(14), "l")
                self:frame(x, arrow_y, arrow_size, arrow_size, dp(14), 1, "w", "m")
                self:text(x, arrow_y - dp(1), glyph, 23,
                    { bold = true, align = "center", boxw = arrow_size, boxh = arrow_size + dp(2), maxw = arrow_size })
                self:hit(x, arrow_y, arrow_size, arrow_size, function()
                    local current = ((tonumber(self._rank_cover_offset) or 1) - 1) % count + 1
                    self._rank_cover_offset = direction < 0 and ((current - 2) % count) + 1
                        or (current % count) + 1
                    self:refresh("ui")
                end)
            end
            draw_cover_arrow(left_arrow_x, "‹", -1)
            draw_cover_arrow(right_arrow_x, "›", 1)
        end
    else
        local empty_y = cover_top + math.max(0, (cover_area_h - dp(42)) / 2)
        if cover_area_h >= dp(42) then
            self:icon(inner_x + (inner_w - dp(26)) / 2, empty_y, dp(26), "book", "m")
            self:text(inner_x, empty_y + dp(28), self:bcText("No featured book data yet", "Chưa có dữ liệu sách nổi bật"), 11,
                { c = "d", align = "center", boxw = inner_w, maxw = inner_w })
        end
    end

    self:frame(inner_x, summary_y, inner_w, summary_h, dp(4), 1, "w", "m")
    local quick_area_w = is_reader and math.floor(inner_w * 0.66) or inner_w
    local gauge_x = inner_x + quick_area_w
    local gauge_w = inner_w - quick_area_w
    self:icon(inner_x + dp(9), summary_y + dp(2), dp(13), "chart", "m")
    self:text(inner_x + dp(25), summary_y + dp(1), self:bcText("QUICK STATS", "THỐNG KÊ NHANH"), compact and 10 or 12,
        { bold = true, align = "left", boxw = quick_area_w - dp(33), boxh = dp(17) })
    if is_reader and gauge_w > dp(72) then
        self:line(gauge_x, summary_y + dp(7), gauge_x, summary_y + summary_h - dp(7), 1, "m")
        self:text(gauge_x + dp(2), summary_y + dp(3), self:bcText("READING ENTHUSIASM", "NHIỆT HUYẾT"),
            compact and 8 or 9, { bold = true, align = "center", boxw = gauge_w - dp(4), boxh = dp(12), maxw = gauge_w - dp(4) })
        self:text(gauge_x + dp(2), summary_y + dp(15), self:bcText("LAST 30 DAYS", "30 NGÀY GẦN NHẤT"),
            8, { c = "d", align = "center", boxw = gauge_w - dp(4), boxh = dp(10), maxw = gauge_w - dp(4) })
        local gauge_cx = gauge_x + gauge_w / 2
        local gauge_radius = math.min(gauge_w * 0.39, summary_h * 0.34)
        local gauge_cy = summary_y + summary_h - dp(29)
        local score = clamp(tonumber(metrics.enthusiasm_score) or 0, 0, 100)
        -- Draw the semicircle as short Canvas line segments. Completed progress
        -- is black; the remaining arc is muted, matching the monochrome UI.
        local segments = 28
        local previous_x, previous_y
        for i = 0, segments do
            local fraction = i / segments
            local angle = math.pi - fraction * math.pi
            local x = gauge_cx + math.cos(angle) * gauge_radius
            local y = gauge_cy - math.sin(angle) * gauge_radius
            if previous_x then
                local midpoint = ((i - 0.5) / segments) * 100
                self:line(previous_x, previous_y, x, y, dp(2), midpoint <= score and "k" or "m")
            end
            previous_x, previous_y = x, y
        end
        -- Needle sweeps from Low motivation (left) to Passionate (right).
        local needle_angle = math.pi - (score / 100) * math.pi
        local needle_x = gauge_cx + math.cos(needle_angle) * (gauge_radius * 0.82)
        local needle_y = gauge_cy - math.sin(needle_angle) * (gauge_radius * 0.82)
        self:line(gauge_cx, gauge_cy, needle_x, needle_y, dp(2), "k")
        self:circle(gauge_cx, gauge_cy, dp(3), "k")
        self:text(gauge_x + dp(1), gauge_cy + dp(2), self:bcText("Low motivation", "Tụt hứng"), 8,
            { align = "left", boxw = gauge_w * 0.48, boxh = dp(11), maxw = gauge_w * 0.48 })
        self:text(gauge_x + gauge_w * 0.52, gauge_cy + dp(2), self:bcText("Passionate", "Say mê"), 8,
            { align = "right", boxw = gauge_w * 0.47, boxh = dp(11), maxw = gauge_w * 0.47 })
        self:text(gauge_x + dp(1), gauge_cy + dp(13), tostring(math.floor(score + 0.5)) .. "/100", 8,
            { bold = true, align = "center", boxw = gauge_w - dp(2), boxh = dp(10) })
    end
    local quick_stats
    if is_reader then
        quick_stats = {
            { "pack_settings_file_document_outline", self:bcText("Pages read", "Trang đã đọc"), passportMetricText(metrics.tracked_pages) },
            { "calendar", self:bcText("Active days", "Ngày có hoạt động"), passportMetricText(metrics.active_days) },
            { "flame", self:bcText("Best reading streak", "Chuỗi tốt nhất"), tostring(metrics.best_streak or 0) .. " " .. self:bcText("days", "ngày") },
            { "trophy", self:bcText("Achievements earned", "Danh hiệu đạt"), tostring(metrics.awards_earned or 0) },
            { "users", self:bcText("Most-read author", "Tác giả nổi bật"), Core.shorten(metrics.top_author or self:bcText("Not available", "Chưa có"), 22) },
            { "layers", self:bcText("Subjects / tags", "Chủ đề đã đọc"), passportMetricText(metrics.genres) },
        }
    else
        quick_stats = {
            { "pack_settings_lightning_bolt", self:bcText("Total EXP", "EXP tích lũy"), passportMetricText(st.exp) },
            { "skull", self:bcText("Bosses defeated", "Boss đã hạ"), passportMetricText(st.defeated) },
            { "pack_archive", self:bcText("Items", "Vật phẩm"), passportMetricText(#(st.loot or {})) },
            { "pack_book_open", self:bcText("Books completed", "Sách hoàn thành"), passportMetricText(metrics.completed_books) },
            { "clock", self:bcText("Reading time", "Thời gian đọc"), Core.fmtTime(metrics.tracked_seconds, self:lang()) },
            { "trophy", self:bcText("Achievements", "Danh hiệu"), tostring(metrics.awards_earned or 0) },
        }
    end
    local quick_top = summary_y + dp(18)
    local cols, rows = 2, math.ceil(#quick_stats / 2)
    local quick_row_h = dp(compact and 28 or 30)
    local col_w = (quick_area_w - dp(16)) / cols
    for i, item in ipairs(quick_stats) do
        local row, col = math.floor((i - 1) / cols), (i - 1) % cols
        local qx = inner_x + dp(6) + col * col_w
        local qy = quick_top + row * quick_row_h
        local icon_size = dp(compact and 13 or 15)
        self:icon(qx, qy + dp(1), icon_size, item[1], "m")
        self:text(qx + icon_size + dp(3), qy, item[2], compact and 10 or 12,
            { c = "d", bold = true, maxw = col_w - icon_size - dp(9), boxh = dp(13) })
        self:text(qx + icon_size + dp(3), qy + dp(13), item[3], compact and 11 or 13,
            { bold = true, maxw = col_w - icon_size - dp(9), boxh = dp(15) })
    end

    self:button(inner_x, footer_y, inner_w * 0.64, footer_h, self:bcText("◎ SHARE READER PROFILE", "◎ CHỤP ẢNH & KHOE CẤP ĐỘ"), function()
        self:exportReaderPassportPNG()
    end, { size = compact and 11 or 12, bold = true, style = "outline" })
    local footer_gap = dp(4)
    self:button(inner_x + inner_w * 0.64 + footer_gap, footer_y,
        inner_w * 0.36 - footer_gap, footer_h, self:bcText("CLOSE", "ĐÓNG"), close_popup,
        { size = compact and 11 or 12, bold = true, style = "outline" })
end

function Hub:readerAwardTitle(award)
    if type(award) ~= "table" then return "" end
    if self:lang() == "vi" then return award.title or "" end
    local prefix = tostring(award.id or ""):match("^([^_]+)_") or "books"
    local labels = {
        books = { "Books", "Sách" }, pages = { "Pages", "Trang" },
        streak = { "Reading streak", "Chuỗi đọc sách" }, authors = { "Authors", "Tác giả" },
        genres = { "Subjects / tags", "Chủ đề / thẻ" }, active_days = { "Active days", "Ngày đọc" },
        long_book = { "Long book", "Sách dài" }, best_day = { "Best reading day", "Ngày đọc tốt nhất" },
        year_books = { "Books this year", "Sách trong năm" },
    }
    local label = labels[prefix] or labels.books
    return self:bcText(label[1], label[2]) .. " · " .. passportMetricText(award.target)
end

function Hub:build_reader_passport()
    local P, W, M = self.plugin, self.W, self.M
    local scan_needed = not self.bc_scan_done
    if not scan_needed then
        local check_ok, changed = pcall(function()
            return P:bookCollectionFilesystemChanged() or P:bookCollectionStatisticsChanged()
        end)
        scan_needed = check_ok and changed or false
    end
    if scan_needed then
        self.bc_scan_done = true
        P._rq_doc_progress_cache = nil
        P:scanBookCollection(false)
    end
    self:header(self:bcText("Reading achievements", "Danh hiệu & lịch sử đọc"), true)
    local metrics = self:readerPassportMetrics()
    local y = self.hh + dp(8)
    local tab_h = dp(38)
    local tabs = {
        { "overview", self:bcText("Overview", "Tổng quan") },
        { "awards", self:bcText("Achievements", "Danh hiệu") },
        { "timeline", self:bcText("Timeline", "Dòng thời gian") },
    }
    local tab_w = (W - 2 * M) / #tabs
    for i, tab in ipairs(tabs) do
        local x = M + (i - 1) * tab_w
        self:button(x, y, tab_w - dp(4), tab_h, tab[2], function()
            self.passport_tab = tab[1]
            self.page = 1
            self:refresh("ui")
        end, { size = 12, bold = self.passport_tab == tab[1],
            style = self.passport_tab == tab[1] and "solid" or "outline" })
    end
    y = y + tab_h + dp(8)

    if self.passport_tab == "awards" then
        self:text(M + dp(2), y, self:bcText("READING MILESTONES", "NHỮNG CỘT MỐC ĐỌC SÁCH"), 12,
            { bold = true, c = "d", boxh = dp(24) })
        y = y + dp(28)
        local awards = metrics.awards
        local row_h, gap = dp(58), dp(5)
        local footer = dp(52)
        local available = self.H - M - footer - y
        local per = max(1, floor((available + gap) / (row_h + gap)))
        local pages = max(1, math.ceil(#awards / per))
        self.npages = pages
        self.page = clamp(self.page or 1, 1, pages)
        local first = (self.page - 1) * per + 1
        local last = min(#awards, first + per - 1)
        for i = first, last do
            local award = awards[i]
            local ry = y + (i - first) * (row_h + gap)
            self:frame(M, ry, W - 2 * M, row_h, dp(10), award.unlocked and 2 or 1)
            self:frame(M + dp(8), ry + dp(12), dp(38), dp(34), dp(8), 1,
                award.unlocked and "l" or "w", award.unlocked and "k" or "m")
            self:text(M + dp(8), ry + dp(12), tostring(award.stars or 0) .. "★", 12,
                { bold = true, align = "center", boxw = dp(38), boxh = dp(34), maxw = dp(38), c = award.unlocked and "k" or "d" })
            self:text(M + dp(54), ry + dp(5), self:readerAwardTitle(award), 14, { bold = true, maxw = W - dp(174) })
            self:text(M + dp(54), ry + dp(29), award.desc, 10, { c = "d", maxw = W - dp(174) })
            local progress = math.min(1, award.target > 0 and award.value / award.target or 0)
            self:bar(W - M - dp(91), ry + dp(17), dp(76), dp(8), progress)
            self:text(W - M - dp(91), ry + dp(29), tostring(math.min(award.value, award.target)) .. "/" .. tostring(award.target), 9,
                { c = "d", align = "center", boxw = dp(76), boxh = dp(18) })
            if award.unlocked then self:text(W - M - dp(25), ry + dp(4), "✓", 16,
                { bold = true, align = "center", boxw = dp(18), boxh = dp(22) }) end
        end
        self:button(M, self.H - M - dp(40), dp(78), dp(36), self:bcText("Prev", "Trước"), function()
            self.page = max(1, self.page - 1); self:refresh("ui")
        end, { size = 11, style = self.page > 1 and "outline" or "disabled" })
        self:text(M + dp(82), self.H - M - dp(40), self.page .. " / " .. pages, 12,
            { boxw = dp(54), boxh = dp(36), align = "center", c = "d" })
        self:button(W - M - dp(78), self.H - M - dp(40), dp(78), dp(36), self:bcText("Next", "Sau"), function()
            self.page = min(pages, self.page + 1); self:refresh("ui")
        end, { size = 11, style = self.page < pages and "outline" or "disabled" })
        self:text(W / 2, self.H - M - dp(72), tostring(metrics.awards_earned) .. " / " .. tostring(#awards)
            .. " " .. self:bcText("achievements earned", "danh hiệu đã đạt"), 11,
            { c = "d", align = "center", boxw = W - 2 * M })

    elseif self.passport_tab == "timeline" then
        local events = {}
        for _, record in ipairs(metrics.completed_list or {}) do
            local date = record and record.finished_date
            if record and type(date) == "string" and date:match("^%d%d%d%d%-%d%d%-%d%d$") then
                events[#events + 1] = { date = date, title = record.title, author = record.author,
                    book_key = record.book_key }
            end
        end
        table.sort(events, function(a, b)
            if a.date ~= b.date then return a.date > b.date end
            return tostring(a.title) < tostring(b.title)
        end)
        self:text(M + dp(2), y, self:bcText("COMPLETED BOOKS WITH A RECORDED DATE", "SÁCH ĐÃ HOÀN THÀNH CÓ NGÀY GHI NHẬN") .. " · " .. tostring(#events), 11,
            { bold = true, c = "d", boxh = dp(24) })
        y = y + dp(28)
        if #events == 0 then
            self:frame(M, y, W - 2 * M, dp(112), dp(12), 1)
            self:icon(W / 2 - dp(18), y + dp(14), dp(36), "calendar", "m")
            self:text(M + dp(12), y + dp(56), self:bcText("No reliable completion dates are available yet.", "Chưa có ngày hoàn thành đủ tin cậy để hiển thị."), 12,
                { c = "d", align = "center", boxw = W - 2 * M - dp(24) })
            return
        end
        local row_h, gap = dp(66), dp(5)
        local footer = dp(52)
        local available = self.H - M - footer - y
        local per = max(1, floor((available + gap) / (row_h + gap)))
        local pages = max(1, math.ceil(#events / per))
        self.npages = pages
        self.page = clamp(self.page or 1, 1, pages)
        local first = (self.page - 1) * per + 1
        local last = min(#events, first + per - 1)
        for i = first, last do
            local event = events[i]
            local ry = y + (i - first) * (row_h + gap)
            self:frame(M, ry, W - 2 * M, row_h, dp(10), 1)
            local cover_x, cover_y = M + dp(8), ry + dp(7)
            local cover_w, cover_h = dp(36), dp(52)
            local has_cover = event.book_key and self:bcAddCover(event.book_key, cover_x, cover_y, cover_w, cover_h, 0, true)
            if not has_cover then self:icon(cover_x + dp(7), cover_y + dp(11), dp(22), "book", "m") end
            self:text(M + dp(54), ry + dp(8), Core.shorten(event.title, 36), 13,
                { bold = true, maxw = W - dp(110) })
            self:text(M + dp(54), ry + dp(35), Core.shortDate(event.date), 11, { c = "d" })
            if type(event.book_key) == "string" and event.book_key ~= "" then
                local book_path = event.book_key
                self:hit(cover_x, ry, dp(46), row_h, function() self:bcOpenBook(book_path) end)
            end
        end
        self:button(M, self.H - M - dp(40), dp(78), dp(36), self:bcText("Prev", "Trước"), function()
            self.page = max(1, self.page - 1); self:refresh("ui")
        end, { size = 11, style = self.page > 1 and "outline" or "disabled" })
        self:text(M + dp(82), self.H - M - dp(40), self.page .. " / " .. pages, 12,
            { boxw = dp(54), boxh = dp(36), align = "center", c = "d" })
        self:button(W - M - dp(78), self.H - M - dp(40), dp(78), dp(36), self:bcText("Next", "Sau"), function()
            self.page = min(pages, self.page + 1); self:refresh("ui")
        end, { size = 11, style = self.page < pages and "outline" or "disabled" })

    else
        -- Overview: only figures already held by KOReader/ReadQuest are shown.
        local hero_h = dp(84)
        self:frame(M, y, W - 2 * M, hero_h, dp(14), 2)
        self:icon(M + dp(12), y + dp(20), dp(42), "pack_settings_star", "m")
        self:text(M + dp(64), y + dp(5), self:bcText("Rank", "Bậc") .. " " .. tostring(metrics.reader_level or 0) .. " · " .. tostring(metrics.reader_rank_name or self:bcText("Reader", "Độc giả")), 16,
            { bold = true, maxw = W - 2 * M - dp(78) })
        self:text(M + dp(64), y + dp(29), self:bcText("Your reading journey", "Hành trình đọc sách của bạn") .. " · "
            .. passportMetricText(metrics.completed_books) .. " " .. self:bcText("books completed", "cuốn đã hoàn thành"), 10,
            { c = "d", maxw = W - 2 * M - dp(78) })
        self:bar(M + dp(64), y + dp(54), W - 2 * M - dp(78), dp(7), metrics.reader_rank_progress or 0)
        y = y + hero_h + dp(9)

        local stats = {
            { "book", metrics.completed_books, self:bcText("Books completed", "Sách đã hoàn thành") },
            { "book", metrics.tracked_pages, self:bcText("Pages tracked", "Trang được ghi nhận") },
            { "users", metrics.authors, self:bcText("Authors", "Tác giả / nhóm tác giả") },
            { "layers", metrics.genres, self:bcText("Subjects / tags", "Chủ đề / thẻ sách") },
        }
        local gap = dp(7)
        local card_w, card_h = (W - 2 * M - gap) / 2, dp(76)
        for i, stat in ipairs(stats) do
            local col, row = (i - 1) % 2, floor((i - 1) / 2)
            local x, yy = M + col * (card_w + gap), y + row * (card_h + gap)
            self:frame(x, yy, card_w, card_h, dp(10), 1)
            self:icon(x + dp(9), yy + dp(13), dp(27), stat[1])
            self:text(x + dp(44), yy + dp(5), passportMetricText(stat[2]), 22, { bold = true, maxw = card_w - dp(52) })
            self:text(x + dp(44), yy + dp(39), stat[3], 10, { c = "d", maxw = card_w - dp(52) })
        end
        y = y + 2 * card_h + gap + dp(8)

        local highlight_h = dp(194)
        self:frame(M, y, W - 2 * M, highlight_h, dp(11), 1)
        self:text(M + dp(10), y + dp(6), self:bcText("READING HIGHLIGHTS", "DẤU ẤN ĐỌC SÁCH"), 11, { bold = true, c = "d" })
        local best_day = metrics.best_day and (passportMetricText(metrics.best_day.pages) .. " " .. self:bcText("pages in one day", "trang trong một ngày"))
            or self:bcText("No daily record yet", "Chưa có kỷ lục ngày")
        local streak_text = tostring(metrics.best_streak) .. " " .. self:bcText("days", "ngày") .. " · " .. self:bcText("longest reading streak", "chuỗi ngày đọc dài nhất")
        local year_text = tostring(metrics.completed_this_year) .. " " .. self:bcText("books completed this year", "cuốn hoàn thành năm nay")
        local time_text = self:bcText("Tracked reading time: ", "Thời gian đọc được ghi nhận: ")
            .. Core.fmtTime(metrics.tracked_seconds, self:lang())
        local author_text = metrics.top_author and (self:bcText("Most-read author: ", "Tác giả xuất hiện nhiều nhất: ")
            .. Core.shorten(metrics.top_author, 28) .. " (" .. tostring(metrics.top_author_count) .. ")")
            or self:bcText("Author details are not available yet", "Chưa có dữ liệu tác giả")
        local longest_text = metrics.longest_book and (self:bcText("Longest book: ", "Cuốn dài nhất: ")
            .. Core.shorten(metrics.longest_book.title, 28) .. " · " .. passportMetricText(metrics.longest_book.pages) .. " " .. self:bcText("pages", "trang"))
            or self:bcText("Book length data is not available yet", "Chưa có dữ liệu số trang")
        local topic_text = metrics.top_genre and (self:bcText("Top subject / tag: ", "Chủ đề / thẻ nổi bật: ")
            .. Core.shorten(metrics.top_genre, 30)) or self:bcText("No subject tags recorded yet", "Chưa có thẻ chủ đề")
        self:text(M + dp(10), y + dp(29), best_day, 11, { maxw = W - 2 * M - dp(20) })
        self:text(M + dp(10), y + dp(50), streak_text, 11, { maxw = W - 2 * M - dp(20) })
        self:text(M + dp(10), y + dp(71), time_text, 11, { maxw = W - 2 * M - dp(20) })
        self:text(M + dp(10), y + dp(92), author_text, 11, { maxw = W - 2 * M - dp(20) })
        self:text(M + dp(10), y + dp(113), longest_text, 11, { maxw = W - 2 * M - dp(20) })
        self:text(M + dp(10), y + dp(134), topic_text, 11, { maxw = W - 2 * M - dp(20) })
        self:text(M + dp(10), y + dp(155), year_text, 11, { maxw = W - 2 * M - dp(20) })
        self:text(M + dp(10), y + dp(176), self:bcText("Based on saved ReadQuest / KOReader data", "Dựa trên dữ liệu ReadQuest / KOReader đã lưu"), 9, { c = "d" })
        y = y + highlight_h + dp(8)

        self:button(M, y, W - 2 * M, dp(42), self:bcText("Share achievement card", "Chụp thẻ thành tích"), function()
            self:exportReaderPassportPNG()
        end, { size = 12, bold = true, style = "solid" })
        y = y + dp(48)
        local source_note = metrics.history_imported
            and (self:bcText("Source: ", "Nguồn: ") .. (metrics.history_source or "KOReader"))
            or self:bcText("KOReader Statistics not found; library sidecar data is still used.", "Chưa tìm thấy KOReader Statistics; dữ liệu DocSettings trong thư viện vẫn được sử dụng.")
        self:text(M, y, tostring(metrics.awards_earned) .. " / " .. tostring(#metrics.awards)
            .. " " .. self:bcText("achievements earned", "danh hiệu đã đạt") .. " · " .. source_note, 9,
            { c = "d", align = "center", boxw = W - 2 * M })
    end
end

function Hub:build_book_detail()
    local P = self.plugin
    local record = self.bc_selected and P:getBookCollectionRecord(self.bc_selected, true) or nil
    if P._rq_ko_reset_markers_dirty then
        P._rq_ko_reset_markers_dirty = nil
        P.dirty = true
        pcall(P.save, P)
    end
    local M = dp(12)
    self:header(self:bcText("Book Details", "Chi tiết sách"), true)
    local top = self.hh + dp(6)
    local available_h = self.H - top - M
    if not record then
        self:para(M, top, self.W - 2 * M,
            self:bcText("Book is not available in the collection.", "Không tìm thấy sách trong bộ sưu tập."), 16)
        return
    end

    local gap = dp(10)
    local content_w = self.W - 2 * M - gap
    -- Give the cover column a little more room without shrinking the native
    -- status/action column so far that KOReader controls become cramped.
    local left_w = content_w * 0.53
    local right_w = content_w - left_w
    local col_w = left_w
    local left_x, right_x = M, M + left_w + gap
    self:frame(left_x, top, left_w, available_h, dp(10), 1, "w", "m")
    self:frame(right_x, top, right_w, available_h, dp(10), 1, "w", "m")

    -- LEFT: a slightly larger physical-looking cover; title and author sit
    -- directly below it, followed by the primary Open/Resume button.
    local cover_pad = dp(4)
    local cover_w = col_w - 2 * cover_pad
    local open_h = dp(42)
    local open_y = top + available_h - open_h - dp(8)
    local cover_y = top + dp(7)
    local text_block_h = dp(60)
    local max_cover_h = open_y - cover_y - text_block_h - dp(7)
    local cover_h = max(dp(95), min(cover_w * 1.48, max_cover_h))
    local cover_x = left_x + (col_w - cover_w) / 2
    local has_cover = self:bcAddBookCover3D(record.book_key, cover_x, cover_y, cover_w, cover_h)
    self:hit(cover_x, cover_y, cover_w, cover_h, function() self:bcOpenBook(record.book_key) end)
    if not has_cover then
        self:text(cover_x, cover_y + cover_h - dp(22),
            self:bcText("Cover not indexed", "Chưa có ảnh bìa"), 9,
            { align = "center", boxw = cover_w, c = "d", boxh = dp(18) })
    end
    local book_title = tostring(record.title or "")
    local title_y = cover_y + cover_h + dp(5)
    local title_h = self:para(left_x + cover_pad, title_y, cover_w, book_title, 15,
        { bold = true, align = "center" })
    local author_y = title_y + min(dp(38), max(dp(22), title_h + dp(2)))
    self:text(left_x + cover_pad, author_y,
        bcRecordAuthor(record, self:bcText("Unknown author", "Chưa rõ tác giả")), 11,
        { c = "d", align = "center", boxw = cover_w, boxh = dp(22), maxw = cover_w })
    self:button(left_x + cover_pad, open_y, cover_w, open_h,
        self:bcText("Open / Resume", "Mở / Tiếp tục đọc"),
        function() self:bcOpenBook(record.book_key) end,
        { size = 13, bold = true, style = "solid", icon = "pack_book_open", icon_size = dp(15) })

    -- RIGHT: reading information, native KOReader status controls, and
    -- ReadQuest collection actions. Native status buttons call KOReader's own
    -- filemanagerutil helpers so Reset keeps its original confirmation dialog.
    local x = right_x + dp(9)
    local rw = right_w - dp(18)
    local y = top + dp(8)
    local action_gap = dp(5)
    local action_h = self.H < dp(600) and dp(28) or dp(34)
    local status_gap = dp(4)
    local status_h = self.H < dp(600) and dp(25) or dp(30)
    local status_title_h = dp(16)
    local action_block_h = action_h * 3 + action_gap * 2
    local status_block_h = status_title_h + dp(3) + status_h * 2 + status_gap
    local footer_gap = dp(6)
    local footer_h = status_block_h + footer_gap + action_block_h
    local status_top = top + available_h - footer_h - dp(8)
    local action_top = status_top + status_block_h + footer_gap
    local info_limit = status_top - dp(6)
    local half = (rw - dp(8)) / 2

    self:text(x, y, self:bcText("Reading information", "Thông tin đọc"), 13,
        { bold = true, boxh = dp(20) })
    y = y + dp(22)
    self:icon(x, y + dp(1), dp(14), "book")
    self:text(x + dp(18), y, tostring(record.pages or 0) .. " " .. self:bcText("pages", "trang"), 11,
        { boxh = dp(20), maxw = half - dp(18) })
    self:icon(x + half + dp(3), y + dp(1), dp(14), "star")
    self:text(x + half + dp(21), y, tostring(record.progress or 0) .. "% " .. self:bcText("read", "đã đọc"), 11,
        { boxh = dp(20), maxw = half - dp(21) })
    y = y + dp(21)
    self:bar(x, y, rw, dp(7), (tonumber(record.progress) or 0) / 100)
    y = y + dp(12)
    self:icon(x, y + dp(1), dp(14), "clock")
    self:text(x + dp(19), y, Core.fmtTimeShort(record.seconds or 0, self:lang()), 11,
        { boxh = dp(19), maxw = rw - dp(22) })
    y = y + dp(21)

    local function dateLine(icon, label, value)
        self:icon(x, y + dp(1), dp(13), icon)
        self:text(x + dp(18), y, label, 10, { c = "d", boxh = dp(18), maxw = dp(68) })
        self:text(x + dp(88), y, value or "—", 10, { boxh = dp(18), maxw = rw - dp(90) })
        y = y + dp(19)
    end
    dateLine("calendar", self:bcText("Started", "Bắt đầu"), record.first_opened and bcFormatDate(record.first_opened) or "—")
    dateLine("calendar", self:bcText("Finished", "Hoàn thành"), record.finished_date and bcFormatDate(record.finished_date) or "—")
    dateLine("clock", self:bcText("Last read", "Gần nhất"), (record.last_read or 0) > 0 and bcFormatDate(record.last_read) or "—")
    dateLine("book", self:bcText("File size", "Dung lượng"), bcFormatSize(record.file_size))

    local description = tostring(record.description or "")
    description = description:gsub("<[^>]->", " "):gsub("&nbsp;", " "):gsub("&amp;", "&")
        :gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if description ~= "" and y + dp(36) < info_limit then
        self:fill(x, y, rw, 1, "m")
        y = y + dp(5)
        self:text(x, y, self:bcText("Description", "Mô tả"), 12,
            { bold = true, boxh = dp(18) })
        y = y + dp(18)
        local remaining_h = max(dp(28), info_limit - y)
        -- Keep metadata readable on short screens; the complete description is
        -- still available from the document itself when it is longer.
        local max_chars = clamp(floor((rw / dp(5.5)) * (remaining_h / dp(13)) * 0.82), 90, 520)
        if #description > max_chars then description = description:sub(1, max_chars - 1) .. "…" end
        self:para(x, y, rw, description, 10, { c = "d" })
        y = info_limit
    elseif description == "" then
        -- Do not waste the right column when the document has no description.
        local tags = {}
        for _, tag in ipairs(record.tags or {}) do tags[#tags + 1] = tag end
        for tag in tostring(record.keywords or ""):gmatch("[^,;]+") do
            tag = tag:gsub("^%s+", ""):gsub("%s+$", "")
            if tag ~= "" then tags[#tags + 1] = tag end
        end
        if #tags > 0 and y + dp(25) < info_limit then
            self:text(x, y, self:bcText("Tags", "Thẻ") .. ": " .. table.concat(tags, " · "), 10,
                { maxw = rw })
            y = y + dp(22)
        end
    end

    local bc_state = self:bcState()
    local is_favorite = type(bc_state.favorites) == "table" and bc_state.favorites[record.book_key] == true
    local is_tbr = record.tbr == true
    -- A saved Read Again flag is only visually active after the book is complete.
    local is_read_again = record.status == "reading_again"
    local actions = {
        { is_favorite and self:bcText("Liked", "Đã thích") or self:bcText("Like", "Thích"), function() P:toggleBookCollectionFlag(record.book_key, "favorites"); self:refresh("ui") end, is_favorite, is_favorite and "heart" or "heart_outline" },
        { record.tbr and self:bcText("Remove TBR", "Bỏ TBR") or "TBR", function()
            if record.tbr then P:removeTBRBook(record.book_key)
            else local ok, err = P:addTrackedBookToTBR(record.book_key); if not ok then self:bcNotify(err or "Cannot add to TBR") end end
            self:refresh("ui")
        end, is_tbr, "bookmark" },
        { self:bcText("Read again", "Đọc lại"), function() P:toggleBookCollectionFlag(record.book_key, "reading_again"); self:refresh("ui") end, is_read_again, "rotate" },
        { self:bcText("Collections", "Bộ sưu tập"), function() self:bcPopup("membership") end, false, "pack_folder" },
        { record.hidden and self:bcText("Show", "Hiện") or self:bcText("Hide", "Ẩn"), function()
            if record.hidden then P:restoreBookToCollection(record.book_key) else P:removeBookFromCollection(record.book_key) end
            self:go("book_collection")
        end, false, record.hidden and "eye" or "eye_off" },
        { self:bcText("Delete file", "Xóa tệp sách"), function()
            self:bcConfirm(self:bcText("Delete this book file from the device? This cannot be undone.",
                "Xóa tệp sách này khỏi thiết bị? Thao tác này không thể hoàn tác."), function()
                local ok, err = P:deleteBookCollectionFile(record.book_key)
                if not ok then
                    self:bcNotify(err or self:bcText("Could not delete the book.", "Không thể xóa sách."))
                    return
                end
                self.bc_selected = nil
                self.bc_scan_done = false
                self.bc_popup = nil
                self:go("book_collection")
                self:bcNotify(self:bcText("Book file deleted from the device.", "Đã xóa tệp sách khỏi thiết bị."))
            end, nil, self:bcText("Delete", "Xóa"), self:bcText("Cancel", "Hủy"),
                self:bcText("Delete book file", "Xóa tệp sách"))
        end, false, "trash" },
    }
    local button_w = (rw - action_gap) / 2
    self:text(x, status_top, self:bcText("KOReader reading status", "Trạng thái KOReader"), 10,
        { bold = true, boxh = status_title_h, maxw = rw })

    local filemanagerutil_ok, filemanagerutil = pcall(require, "apps/filemanager/filemanagerutil")
    local function refreshAfterKOReaderBookAction()
        -- Drop a ReadQuest-confirmed Finished override when KOReader reports a
        -- different native state (Reading, On hold, or Reset).
        local _, native_status = P:getKOReaderBookState(record.book_key)
        local bc = P:getBookCollectionState()
        local saved = bc.books[record.book_key]
        if type(saved) == "table" and native_status ~= "complete" and saved.manual_finished_at then
            saved.manual_finished_at = nil
            P.dirty = true
            P:save()
        end
        P._rq_bc_records_cache = nil
        P._rq_bc_render_indexes = nil
        if P._rq_doc_progress_cache then P._rq_doc_progress_cache[record.book_key] = nil end
        if P._rq_bc_metadata_cache then P._rq_bc_metadata_cache[record.book_key] = nil end
        self._rq_bc_filtered_cache = nil
        self.bc_selected = record.book_key
        self:refresh("ui")
    end

    local ko_opened, ko_status = record._ko_book_opened, record._ko_book_status
    local native_reset_button
    if filemanagerutil_ok and type(filemanagerutil.genResetSettingsButton) == "function" then
        local reset_button_ok, reset_button = pcall(filemanagerutil.genResetSettingsButton,
            record.book_key, refreshAfterKOReaderBookAction)
        if reset_button_ok and type(reset_button) == "table" then
            native_reset_button = reset_button
        end
    end
    local status_actions = {
        { "reading", self:bcText("Currently Reading", "Đang đọc"), "pack_book_open" },
        { "abandoned", self:bcText("On hold", "Tạm dừng"), "pack_settings_pause" },
        { "complete", self:bcText("Finished", "Đã hoàn thành"), "pack_settings_book_check" },
        { "reset", self:bcText("Reset", "Đặt lại"), "rotate" },
    }
    local status_y = status_top + status_title_h + dp(3)
    local function applyNativeBookStatus(target_status)
        if not filemanagerutil_ok or type(filemanagerutil.genStatusButtonsRow) ~= "function" then
            self:bcNotify(self:bcText("This KOReader action is not available.", "Thao tác KOReader này hiện không khả dụng."))
            return
        end
        local ok, native_buttons = pcall(filemanagerutil.genStatusButtonsRow, record.book_key,
            refreshAfterKOReaderBookAction)
        if not ok or type(native_buttons) ~= "table" then
            self:bcNotify(self:bcText("KOReader action failed: ", "Thao tác KOReader thất bại: ") .. tostring(native_buttons))
            return
        end
        local status_index = ({ reading = 1, abandoned = 2, complete = 3 })[target_status]
        local native_button = status_index and native_buttons[status_index] or nil
        if not native_button or type(native_button.callback) ~= "function" then return end
        -- Save an explicit Finished choice so a deliberately chosen native
        -- status remains authoritative even when the reader is not at 100%.
        local bc = P:getBookCollectionState()
        bc.books[record.book_key] = bc.books[record.book_key] or {}
        local saved = bc.books[record.book_key]
        if target_status == "complete" then
            saved.manual_finished_at = os.time()
        else
            saved.manual_finished_at = nil
        end
        P.dirty = true
        P:save()
        local action_ok, action_err
        if native_button.enabled == false then
            -- KOReader may report an old Finished status even though ReadQuest
            -- has just identified newer partial progress. Let the user explicitly
            -- re-apply the visible effective status through KOReader's own APIs.
            local effective_status_differs = target_status ~= ko_status
            if effective_status_differs and filemanagerutil.saveSummary then
                local doc_ok, DocSettings = pcall(require, "docsettings")
                local booklist_ok, BookList = pcall(require, "ui/widget/booklist")
                if doc_ok and booklist_ok then
                    action_ok, action_err = pcall(function()
                        local doc_settings = DocSettings:open(record.book_key)
                        local summary = doc_settings:readSetting("summary") or {}
                        summary.status = target_status
                        filemanagerutil.saveSummary(doc_settings, summary)
                        BookList.setBookInfoCacheProperty(record.book_key, "status", target_status)
                        refreshAfterKOReaderBookAction()
                    end)
                end
            end
            if action_ok == nil then
                saved.manual_finished_at = nil
                P.dirty = true
                P:save()
                return
            end
        else
            action_ok, action_err = pcall(native_button.callback)
        end
        if not action_ok then
            saved.manual_finished_at = nil
            P.dirty = true
            P:save()
            self:bcNotify(self:bcText("KOReader action failed: ", "Thao tác KOReader thất bại: ") .. tostring(action_err))
        end
    end
    local function resetNativeBookStatus()
        if not native_reset_button then
            self:bcNotify(self:bcText("This KOReader action is not available.", "Thao tác KOReader này hiện không khả dụng."))
            return
        end
        if native_reset_button.enabled == false or type(native_reset_button.callback) ~= "function" then
            self:bcNotify(self:bcText("Nothing to reset for this book.", "Sách này không có dữ liệu cần đặt lại."))
            return
        end
        local action_ok, action_err = pcall(native_reset_button.callback)
        if not action_ok then
            self:bcNotify(self:bcText("KOReader action failed: ", "Thao tác KOReader thất bại: ") .. tostring(action_err))
        end
    end
    for i, action in ipairs(status_actions) do
        local row = floor((i - 1) / 2)
        local col = (i - 1) % 2
        local bx = x + col * (button_w + action_gap)
        local by = status_y + row * (status_h + status_gap)
        local active = (action[1] == "reading" and ko_status == "reading")
            or (action[1] == "abandoned" and ko_status == "abandoned")
            or (action[1] == "complete" and ko_status == "complete")
        local enabled = action[1] ~= "reset" or (native_reset_button ~= nil and native_reset_button.enabled ~= false)
        local style = not enabled and "disabled" or (active and "solid" or "outline")
        local callback
        if enabled then
            if action[1] == "reset" then
                callback = resetNativeBookStatus
            else
                local target_status = action[1]
                callback = function() applyNativeBookStatus(target_status) end
            end
        end
        self:button(bx, by, button_w, status_h, action[2], callback,
            { size = self.H < dp(600) and 9 or 10, bold = active, style = style, r = dp(6),
                icon = action[3], icon_size = dp(12), icon_gap = dp(3) })
    end

    for i, action in ipairs(actions) do
        local row = floor((i - 1) / 2)
        local col = (i - 1) % 2
        local bx = x + col * (button_w + action_gap)
        local by = action_top + row * (action_h + action_gap)
        local action_style = (i <= 3 and action[3] == true) and "solid" or "outline"
        self:button(bx, by, button_w, action_h, action[1], action[2],
            { size = 10, bold = i == 1, style = action_style, r = dp(6),
                icon = action[4], icon_size = dp(13), icon_gap = dp(3) })
    end
end

-- --- màn hình chính -----------------------------------------------------
function Hub:build_home()
    local P, W, M = self.plugin, self.W, self.M
    local st = P.state
    local lang = self:lang()
    if st.cfg and st.cfg.experience_mode == "reader_passport" then
        P:rollDay()
        self:header(self:bcText("Reader", "Độc giả"), false)
        local metrics = self:readerPassportMetrics()
        local day_map = metrics.daily_history or {}
        local today_key = Core.today_str()
        local today = day_map[today_key] or {}
        local today_pages = tonumber(today.pages) or 0
        if (tonumber(st.reader_passport_reset_at) or 0) <= 0 then
            today_pages = math.max(today_pages,
                (st.today and st.today.date == today_key) and (tonumber(st.today.pages) or 0) or 0)
        end
        local goal = math.max(1, tonumber(st.cfg.goal) or 20)
        local cw, gap = W - 2 * M, dp(7)
        local y = self.hh + dp(7)

        local rank_index = metrics.reader_rank or 1
        local rank_name = metrics.reader_rank_name or self:bcText("New reader", "Người mới bắt đầu")
        local rank_min = metrics.reader_rank_min or 0
        local next_target = metrics.reader_rank_next
        local hero_h = dp(82)
        self:frame(M, y, cw, hero_h, dp(13), 2)
        self:icon(M + dp(12), y + dp(18), dp(42), "pack_settings_star", "m")
        self:text(M + dp(62), y + dp(7), self:bcText("Rank", "Bậc") .. " " .. tostring(metrics.reader_level or 0) .. " · " .. rank_name, 18, { bold = true, maxw = cw - dp(74) })
        local rank_sub = next_target
            and (tostring(metrics.completed_books) .. " / " .. tostring(next_target) .. " " .. self:bcText("books for the next milestone", "cuốn để đạt cột mốc tiếp theo"))
            or self:bcText("The highest reading milestone in this path", "Đã đạt bậc cao nhất trong lộ trình này")
        self:text(M + dp(62), y + dp(33), rank_sub, 10, { c = "d", maxw = cw - dp(74) })
        if next_target then
            local span = math.max(1, next_target - rank_min)
            self:bar(M + dp(62), y + dp(59), cw - dp(76), dp(8), (metrics.completed_books - rank_min) / span)
        else
            self:bar(M + dp(62), y + dp(59), cw - dp(76), dp(8), 1)
        end
        self:hit(M, y, cw, hero_h, function()
            self.rank_popup = true
            self.quick_controls_open = false
            self:refresh("ui")
        end)
        y = y + hero_h + gap

        local goal_h = dp(72)
        self:frame(M, y, cw, goal_h, dp(11), 1)
        self:icon(M + dp(10), y + dp(12), dp(28), "calendar")
        self:text(M + dp(46), y + dp(5), self:bcText("Today's reading goal", "Mục tiêu đọc hôm nay"), 14, { bold = true, maxw = cw - dp(58) })
        self:text(M + dp(46), y + dp(27), tostring(today_pages) .. " / " .. tostring(goal) .. " " .. self:bcText("pages", "trang"), 12, { c = "d" })
        self:bar(M + dp(46), y + dp(49), cw - dp(60), dp(8), today_pages / goal)
        y = y + goal_h + gap

        local stats = {
            { "book", metrics.completed_books, self:bcText("Books completed", "Sách hoàn thành") },
            { "book", metrics.tracked_pages, self:bcText("Pages recorded", "Trang ghi nhận") },
            { "calendar", metrics.best_streak, self:bcText("Best reading streak", "Chuỗi ngày tốt nhất") },
        }
        local stat_gap = dp(5)
        local stat_w = (cw - 2 * stat_gap) / 3
        for i, item in ipairs(stats) do
            local x = M + (i - 1) * (stat_w + stat_gap)
            self:frame(x, y, stat_w, dp(62), dp(9), 1)
            self:icon(x + dp(7), y + dp(7), dp(19), item[1])
            self:text(x + dp(7), y + dp(27), passportMetricText(item[2]), 18, { bold = true, maxw = stat_w - dp(14) })
            self:text(x + dp(7), y + dp(46), item[3], 9, { c = "d", maxw = stat_w - dp(14) })
        end
        y = y + dp(62) + gap

        local tiles = {
            { "reader_passport", self:bcText("Achievements & timeline", "Danh hiệu & dòng thời gian"), "trophy" },
            { "passport_progression", self:bcText("Milestone path", "Lộ trình thành tựu"), "trophy" },
            { "recap", self:bcText("Reading summary", "Tổng kết đọc sách"), "chart" },
            { "calendar", self:bcText("Reading calendar", "Lịch đọc"), "calendar" },
            { "weekly", self:bcText("Weekly reading goal", "Mục tiêu tuần"), "chart" },
            { "plans", self:bcText("Reading plan", "Kế hoạch đọc"), "calendar" },
            { "settings", self:bcText("Advanced", "Nâng cao"), "gear" },
        }
        -- Let the seven Reader destinations use the remaining screen height.
        -- A slightly larger minimum keeps each row finger-friendly on small e-ink screens.
        local tile_gap = dp(7)
        local available = math.max(0, self.H - y - M - dp(3))
        local tile_h = math.max(dp(60), math.floor((available - (#tiles - 1) * tile_gap) / #tiles))
        for i, item in ipairs(tiles) do
            local yy = y + (i - 1) * (tile_h + tile_gap)
            self:line(M + dp(2), yy + tile_h - dp(1), M + cw - dp(2), yy + tile_h - dp(1), 1, "m")
            self:icon(M + dp(12), yy + (tile_h - dp(36)) / 2, dp(36), item[3])
            self:text(M + dp(62), yy, item[2], 22, { bold = true, boxh = tile_h, maxw = cw - dp(74) })
            self:hit(M, yy, cw, tile_h, function()
                if item[1] == "reader_passport" then self.passport_tab = "awards" end
                if item[1] == "recap" then self.recap_tab = 2 end
                self.page = 1
                self:go(item[1])
            end)
        end
        return
    end
    P:rollDay()
    self:header(self:t("app_title"), false)
    local cw = W - 2 * M
    local gap = dp(10)
    local y = self.hh + M

    -- thẻ nhân vật
    local lv, rem, need = Core.levelInfo(st.exp)
    local ti = Core.titleIndex(lv)
    local hero_h = dp(122)
    self:frame(M, y, cw, hero_h, dp(16), 2)
    local S = dp(94)
    self:icon(M + dp(12), y + (hero_h - S) / 2, S, Core.TITLES[ti][2])
    local tx = M + dp(12) + S + dp(16)
    local tw = M + cw - dp(14) - tx
    self:text(tx, y + dp(10), Core.activeTitle(st, lang), 27, { bold = true, maxw = tw })
    self:text(tx, y + dp(50), self:t("level_fmt", lv), 19, { maxw = tw })
    self:text(tx, y + dp(52), self:t("total_exp_fmt", Core.fmtNum(st.exp)), 14,
        { align = "right", boxw = tw, c = "d" })
    self:bar(tx, y + dp(80), tw, dp(13), rem / need)
    self:text(tx, y + dp(97), self:t("exp_prog_fmt", Core.fmtNum(rem), Core.fmtNum(need)), 14,
        { maxw = tw })
    self:hit(M, y, cw, hero_h, function()
        self.rank_popup = true
        self.quick_controls_open = false
        self:refresh("ui")
    end)
    y = y + hero_h + gap

    -- nhiệm vụ ngày
    local goal = max(1, st.cfg.goal)
    local streak = P:effectiveStreak()
    local q_h = dp(100)
    self:frame(M, y, cw, q_h, dp(16), 2)
    self:icon(M + dp(12), y + dp(12), dp(36), "flame", streak == 0 and "m" or nil)
    self:text(M + dp(58), y + dp(12), self:t("daily_quest"), 20, { bold = true, boxh = dp(36) })
    self:text(M + dp(12), y + dp(12), self:t("streak_fmt", streak), 16,
        { bold = true, align = "right", boxw = cw - dp(24), boxh = dp(36) })
    self:bar(M + dp(12), y + dp(58), cw - dp(24), dp(14), st.today.pages / goal)
    self:text(M + dp(12), y + dp(76), self:t("pages_prog_fmt", st.today.pages, goal), 15)
    local right = st.today.done and self:t("completed") or self:t("pages_left_fmt", max(0, goal - st.today.pages))
    self:text(M + dp(12), y + dp(76), right, 15,
        { align = "right", boxw = cw - dp(24), c = "d" })
    y = y + q_h + gap

    -- thống kê
    local s_h = dp(66)
    self:frame(M, y, cw, s_h, dp(16), 2)
    local colw = cw / 3
    local stats = {
        { "book", Core.fmtNum(st.pages), self:t("stat_pages") },
        { "clock", Core.fmtTimeShort(st.seconds, lang), self:t("stat_time") },
        { "skull", tostring(st.defeated), self:t("stat_bosses") },
    }
    for i, s in ipairs(stats) do
        local cx = M + (i - 1) * colw
        if i > 1 then self:fill(cx, y + dp(12), 2, s_h - dp(24), "m") end
        self:icon(cx + dp(12), y + (s_h - dp(30)) / 2, dp(30), s[1])
        self:text(cx + dp(50), y + dp(9), s[2], 20, { bold = true, maxw = colw - dp(58) })
        self:text(cx + dp(50), y + dp(36), s[3], 13, { c = "d", maxw = colw - dp(58) })
    end
    y = y + s_h + gap

    -- Four compact shortcuts keep recap, calendar, sessions and weekly quests one tap away.
    local rc_h = dp(44)
    local card_gap = dp(6)
    local card_w = (cw - 3 * card_gap) / 4
    local shortcuts = {
        { "recap", self:t("tile_recap"), "trophy" },
        { "calendar", self:t("tile_calendar"), "calendar" },
        { "sessions", self:t("tile_sessions"), "clock" },
        { "weekly", self:t("tile_weekly"), "calendar" },
    }
    for i, item in ipairs(shortcuts) do
        local sx = M + (i - 1) * (card_w + card_gap)
        self:frame(sx, y, card_w, rc_h, dp(14), 2)
        self:icon(sx + dp(8), y + (rc_h - dp(20)) / 2, dp(20), item[3])
        self:text(sx + dp(32), y, item[2], 12,
            { bold = true, boxh = rc_h, maxw = card_w - dp(36) })
        local target = item[1]
        self:hit(sx, y, card_w, rc_h, function() self:go(target) end)
    end
    y = y + rc_h + gap

    -- lưới danh mục chính
    local has_doc = P.ui.document ~= nil
    local tiles = {
        { "boss", self:t("tile_boss"), has_doc and self:t("tile_boss_sub") or self:t("tile_boss_empty"), "monster1", not has_doc },
        { "progression", self:t("progression_title"), self:t("progression_sub"), "rank1" },
        { "inv", self:t("tile_inv"), self:t("tile_inv_sub", #st.loot, st.defeated), "chest" },
        { "plans", self:t("tile_plans"), self:t("tile_plans_sub"), "calendar" },
        { "collections", self:bcText("Collections", "Bộ sưu tập vật phẩm"), self:t("tile_inv_sub", #st.loot, st.defeated), "chest" },
        { "settings", self:t("tile_settings"), self:t("tile_settings_sub"), "gear" },
        { "help", self:t("tile_help"), self:t("tile_help_sub"), "bulb" },
    }
    local avail = self.H - y - M
    local tile_rows = math.ceil(#tiles / 2)
    local th = clamp(floor((avail - (tile_rows - 1) * gap) / tile_rows), dp(54), dp(108))
    local tw2 = (cw - gap) / 2
    for i, t in ipairs(tiles) do
        local col, row = (i - 1) % 2, floor((i - 1) / 2)
        local x = M + col * (tw2 + gap)
        local ty = y + row * (th + gap)
        self:frame(x, ty, tw2, th, dp(16), 2)
        local isz = min(dp(56), th - dp(26))
        self:icon(x + dp(14), ty + (th - isz) / 2, isz, t[4], t[5] and "m" or nil)
        local lx = x + dp(14) + isz + dp(12)
        local lw = x + tw2 - dp(10) - lx
        self:text(lx, ty + floor(th / 2) - dp(27), t[2], 20, { bold = true, maxw = lw })
        self:text(lx, ty + floor(th / 2) + dp(2), t[3], 14, { c = "d", maxw = lw })
        self:hit(x, ty, tw2, th, function() self:go(t[1]) end)
    end
end

-- --- RPG expansion menu --------------------------------------------------
function Hub:build_rpg()
    return self:build_progression()
end

local function progressionItemLabel(self, unlock)
    local st, lang = self.plugin.state, self:lang()
    if unlock.kind == "achievement" then
        local name = I18N.achInfo(lang, unlock.id)
        return name
    elseif unlock.kind == "title" then
        for _, title in ipairs(Core.CUSTOM_TITLES) do
            if title.id == unlock.id then return self:t(title.name_key) end
        end
    elseif unlock.kind == "combined" then
        local ach_name = I18N.achInfo(lang, unlock.achievement_id)
        for _, title in ipairs(Core.CUSTOM_TITLES) do
            if title.id == unlock.title_id then return ach_name .. " + " .. self:t(title.name_key) end
        end
    elseif unlock.kind == "collection" then
        for _, set in ipairs(Core.COLLECTION_SETS) do
            if set.id == unlock.id then return self:t(set.name_key) end
        end
    end
    return ""
end

function Hub:build_passport_progression()
    local P, W, M = self.plugin, self.W, self.M
    self:header(self:bcText("Reader milestone path", "Lộ trình thành tựu đọc sách"), true)
    local metrics = self:readerPassportMetrics()
    local cw = W - 2 * M
    local y = self.hh + M
    local rank_defs = readerPassportRankDefinitions(self)
    local ranks = {}
    for index, definition in ipairs(rank_defs) do
        ranks[#ranks + 1] = {
            definition.min,
            self:bcText(definition.en, definition.vi),
            self:bcText("Complete " .. tostring(definition.min) .. " books", "Hoàn thành " .. tostring(definition.min) .. " cuốn sách"),
            self:bcText("Complete " .. tostring(definition.min) .. " books", "Hoàn thành " .. tostring(definition.min) .. " cuốn sách"),
            rankStarScore(index, #rank_defs),
        }
    end
    local current = metrics.completed_books
    local next_target = ranks[#ranks][1]
    local next_title = ranks[#ranks][2]
    for _, item in ipairs(ranks) do
        if current < item[1] then next_target, next_title = item[1], item[2]; break end
    end
    local hero_h = dp(96)
    self:frame(M, y, cw, hero_h, dp(13), 2)
    self:round(M + dp(10), y + dp(21), dp(48), dp(48), dp(10), "l")
    self:icon(M + dp(23), y + dp(25), dp(22), "star", "m")
    self:text(M + dp(10), y + dp(47), tostring(rankStarScore(metrics.reader_rank or 1, #rank_defs)), 9,
        { bold = true, align = "center", boxw = dp(48), boxh = dp(14), maxw = dp(48) })
    self:text(M + dp(66), y + dp(8), self:bcText("Your reading level", "Cấp bậc độc giả của bạn"), 11, { c = "d" })
    self:text(M + dp(66), y + dp(27), tostring(current) .. " " .. self:bcText("books completed", "sách đã hoàn thành"), 19, { bold = true })
    self:text(M + dp(66), y + dp(57), self:bcText("Next milestone: ", "Cột mốc tiếp theo: ") .. next_title .. " · " .. tostring(next_target), 10, { c = "d", maxw = cw - dp(78) })
    y = y + hero_h + dp(10)

    local row_h, gap = dp(66), dp(6)
    local footer_h = dp(44)
    local available = self.H - M - footer_h - y
    local per = math.max(1, math.floor((available + gap) / (row_h + gap)))
    self.npages = math.max(1, math.ceil(#ranks / per))
    self.page = clamp(self.page or 1, 1, self.npages)
    local first = (self.page - 1) * per + 1
    local last = math.min(#ranks, first + per - 1)
    for i = first, last do
        local item = ranks[i]
        local done = current >= item[1]
        local ry = y + (i - first) * (row_h + gap)
        self:frame(M, ry, cw, row_h, dp(10), done and 2 or 1)
        self:frame(M + dp(8), ry + dp(15), dp(38), dp(34), dp(8), 1, done and "l" or "w", done and "k" or "m")
        self:icon(M + dp(18), ry + dp(16), dp(18), "star", done and "k" or "m")
        self:text(M + dp(8), ry + dp(32), tostring(item[5] or 0), 8,
            { bold = true, align = "center", boxw = dp(38), boxh = dp(14), maxw = dp(38), c = done and "k" or "d" })
        self:text(M + dp(54), ry + dp(6), item[2], 14, { bold = true, maxw = cw - dp(68) })
        self:text(M + dp(54), ry + dp(28), self:bcText(item[3], item[4]), 10, { c = "d", maxw = cw - dp(68) })
        self:text(M + dp(54), ry + dp(46), item[1] == 0 and self:bcText("Starting rank", "Bậc khởi đầu")
            or (tostring(math.min(current, item[1])) .. " / " .. tostring(item[1]) .. " " .. self:bcText("books", "cuốn")), 10, { c = "d" })
        self:bar(M + cw - dp(95), ry + dp(29), dp(80), dp(8), item[1] == 0 and 1 or math.min(1, current / item[1]))
    end
    -- Page-count and reading-habit milestones complement the book-count rank path.
    local page_targets = { 10, 50, 100, 300, 500, 1000, 5000, 10000, 25000 }
    local page_target = page_targets[#page_targets]
    for _, target in ipairs(page_targets) do
        if metrics.tracked_pages < target then page_target = target; break end
    end
    local page_progress_y = y + (last - first + 1) * (row_h + gap) + dp(4)
    if page_progress_y + dp(45) < self.H - M - footer_h then
        self:text(M + dp(2), page_progress_y, self:bcText("PAGE MILESTONES", "CỘT MỐC SỐ TRANG"), 10,
            { bold = true, c = "d", boxh = dp(18) })
        self:text(M + dp(2), page_progress_y + dp(18), passportMetricText(metrics.tracked_pages) .. " / " .. passportMetricText(page_target) .. " " .. self:bcText("pages", "trang"), 12,
            { bold = true, boxh = dp(20) })
        self:bar(M + cw - dp(105), page_progress_y + dp(24), dp(98), dp(8), metrics.tracked_pages / page_target)
    end
    self:button(M, self.H - M - footer_h, dp(82), footer_h, self:t("prev"), function()
        self.page = math.max(1, self.page - 1); self:refresh("ui")
    end, { style = self.page > 1 and "outline" or "disabled" })
    self:text(M + dp(86), self.H - M - footer_h, tostring(self.page) .. " / " .. tostring(self.npages), 12,
        { boxw = dp(55), boxh = footer_h, align = "center", c = "d" })
    self:button(W - M - dp(82), self.H - M - footer_h, dp(82), footer_h, self:t("next"), function()
        self.page = math.min(self.npages, self.page + 1); self:refresh("ui")
    end, { style = self.page < self.npages and "outline" or "disabled" })
end

function Hub:build_progression()
    if self.plugin.isReaderPassportMode and self.plugin:isReaderPassportMode() then
        return self:build_passport_progression()
    end
    local P, W, M = self.plugin, self.W, self.M
    local st, lang = P.state, self:lang()
    self:header(self:t("progression_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M
    local lv = Core.levelInfo(st.exp)
    local current_rank = Core.titleIndex(lv)
    local unlocked_count, total_count = 0, 0
    for _, tier in ipairs(Core.PROGRESSION_TIERS) do
        total_count = total_count + 1 -- the rank badge itself
        if current_rank >= tier.rank_index then unlocked_count = unlocked_count + 1 end
        for _, unlock in ipairs(tier.unlocks) do
            total_count = total_count + 1
            if Core.progressionUnlockState(st, unlock) then unlocked_count = unlocked_count + 1 end
        end
        for _, milestone in ipairs(tier.skill_levels or {}) do
            total_count = total_count + 1
            if lv >= milestone then unlocked_count = unlocked_count + 1 end
        end
    end
    self:frame(M, y, cw, dp(66), dp(13), 2)
    self:icon(M + dp(10), y + dp(12), dp(42), Core.TITLES[current_rank][2])
    self:text(M + dp(60), y + dp(7), I18N.titleName(lang, current_rank) .. " • " .. self:t("level_fmt", lv), 17,
        { bold = true, maxw = cw - dp(72) })
    self:text(M + dp(60), y + dp(34), self:t("progression_unlock_count", unlocked_count, total_count), 12, { c = "d" })
    self:bar(M + dp(60), y + dp(51), cw - dp(72), dp(7), total_count > 0 and unlocked_count / total_count or 0)
    y = y + dp(74)

    local quick = {
        { "skilltree", self:t("progression_skills"), "star" },
        { "ach", self:t("progression_achievements"), "trophy" },
        { "titles", self:t("progression_titles"), "rank1" },
        { "collections", self:t("progression_collections"), "chest" },
        { "bestiary", self:t("progression_bosses"), "skull" },
    }
    local quick_gap = dp(5)
    local quick_w = (cw - quick_gap * 4) / 5
    for i, item in ipairs(quick) do
        local x = M + (i - 1) * (quick_w + quick_gap)
        self:button(x, y, quick_w, dp(38), item[2], function() self:go(item[1]) end,
            { size = 10, bold = true, style = "outline" })
    end
    y = y + dp(46)
    self:text(M + dp(2), y, self:t("progression_tap_hint"), 10, { c = "d", maxw = cw - dp(4) })
    y = y + dp(20)

    local rows = Core.PROGRESSION_TIERS
    local row_gap = dp(7)
    local bottom = self.H - M - dp(46) - dp(4)
    local available = bottom - y
    local row_h = clamp(dp(136), dp(112), dp(148))
    local per = max(1, floor((available + row_gap) / (row_h + row_gap)))
    self.npages = max(1, math.ceil(#rows / per))
    self.page = clamp(self.page, 1, self.npages)
    local first = (self.page - 1) * per + 1
    local last = min(#rows, first + per - 1)

    for idx = first, last do
        local tier = rows[idx]
        local def = Core.TITLES[tier.rank_index]
        local reached = current_rank >= tier.rank_index
        local ry = y + (idx - first) * (row_h + row_gap)
        self:frame(M, ry, cw, row_h, dp(12), reached and 3 or 1)
        self:icon(M + dp(9), ry + dp(9), dp(42), def[2], not reached and "m" or nil)
        local tx = M + dp(58)
        local rank_name = I18N.titleName(lang, tier.rank_index)
        self:text(tx, ry + dp(7), rank_name, 16, { bold = true, c = reached and "k" or "d", maxw = cw - dp(72) })
        self:text(tx, ry + dp(29), self:t("from_level_fmt", def[1]), 11, { c = "d" })
        local tier_unlock_count, tier_total = 0, 1 + #tier.unlocks + #(tier.skill_levels or {})
        if reached then tier_unlock_count = tier_unlock_count + 1 end
        for _, unlock in ipairs(tier.unlocks) do
            if Core.progressionUnlockState(st, unlock) then tier_unlock_count = tier_unlock_count + 1 end
        end
        for _, milestone in ipairs(tier.skill_levels or {}) do
            if lv >= milestone then tier_unlock_count = tier_unlock_count + 1 end
        end
        local right_text = self:t("progression_unlock_count", tier_unlock_count, tier_total)
        if tier.rank_index == current_rank then right_text = right_text .. " • " .. self:t("you_are_here") end
        self:text(tx, ry + dp(29), right_text, 10,
            { c = "d", align = "right", boxw = cw - dp(72), maxw = cw - dp(72) })
        if tier.rank_achievement then
            self:hit(M + dp(8), ry + dp(6), dp(46), dp(46), function()
                local name, desc = I18N.achInfo(lang, tier.rank_achievement)
                self:bcNotify(name .. "\n" .. desc .. "\n" .. self:t("progression_rank_achievement"))
            end)
        end

        local strip_y = ry + dp(61)
        local icon_size = dp(28)
        local gap = dp(8)
        local ix = M + dp(12)
        for _, unlock in ipairs(tier.unlocks) do
            local got = Core.progressionUnlockState(st, unlock)
            self:icon(ix, strip_y, icon_size, Core.progressionUnlockIcon(unlock), not got and "m" or nil)
            self:text(ix, strip_y + icon_size + dp(1), got and "✓" or "·", 10,
                { bold = true, c = got and "k" or "m", align = "center", boxw = icon_size })
            local label = progressionItemLabel(self, unlock)
            self:hit(ix - dp(2), strip_y - dp(2), icon_size + dp(4), icon_size + dp(18), function()
                local detail = Core.progressionUnlockText(unlock, lang)
                local state = got and self:t("progression_unlocked") or self:t("progression_locked")
                self:bcNotify(label .. "\n" .. state .. (detail ~= "" and "\n\n" .. detail or ""))
            end)
            ix = ix + icon_size + gap
        end

        for _, milestone in ipairs(tier.skill_levels or {}) do
            local skill_unlocked = lv >= milestone
            local sp_x = ix
            self:icon(sp_x, strip_y, icon_size, "star", not skill_unlocked and "m" or nil)
            self:text(sp_x, strip_y + icon_size + dp(1), "Lv" .. tostring(milestone), 8,
                { bold = true, c = skill_unlocked and "k" or "m", align = "center", boxw = icon_size })
            self:hit(sp_x - dp(2), strip_y - dp(2), icon_size + dp(4), icon_size + dp(18), function()
                self:bcNotify(self:t("progression_skill_points") .. "\n"
                    .. self:t("progression_skill_milestone", 1) .. "\nLv." .. tostring(milestone))
            end)
            ix = ix + icon_size + gap
        end
        if tier.rank_achievement then
            self:text(M + dp(12), ry + dp(112), self:t("progression_rank_achievement"), 9, { c = "d", maxw = cw - dp(24) })
        end
    end
    self:pager()
end

function Hub:build_skilltree()
    local P, W, M = self.plugin, self.W, self.M
    local st = P.state
    self:header(self:t("skill_tree_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M
    self:frame(M, y, cw, dp(68), dp(14), 2)
    self:icon(M + dp(12), y + dp(13), dp(40), "star")
    self:text(M + dp(62), y + dp(8), self:t("skill_points_fmt", st.skill_points or 0), 18, { bold = true })
    self:text(M + dp(62), y + dp(36), self:t("skill_points_hint"), 12, { c = "d" })
    y = y + dp(80)
    local row_h, gap = dp(126), dp(8)
    local available = self.H - M - y - dp(48)
    row_h = min(row_h, floor((available - 2 * gap) / 3))
    for i, skill in ipairs(Core.SKILL_DEFS) do
        local rank = Core.skillRank(st, skill.id)
        local ry = y + (i - 1) * (row_h + gap)
        self:frame(M, ry, cw, row_h, dp(13), 2)
        self:icon(M + dp(10), ry + dp(10), dp(34), skill.icon)
        self:text(M + dp(54), ry + dp(7), self:t(skill.title_key), 16, { bold = true, maxw = cw - dp(68) })
        self:text(M + dp(54), ry + dp(29), self:t("skill_rank_fmt", rank, skill.max_rank), 12, { c = "d" })
        self:text(M + dp(12), ry + dp(53), self:t(skill.desc_key), 12, { c = "d", maxw = cw - dp(24) })
        local bar_x, bar_y = M + dp(12), ry + row_h - dp(33)
        self:bar(bar_x, bar_y, cw - dp(128), dp(9), rank / skill.max_rank)
        local button_w, button_h = dp(104), dp(34)
        self:button(M + cw - dp(12) - button_w, ry + row_h - dp(46), button_w, button_h,
            rank >= skill.max_rank and self:t("skill_max") or self:t("skill_upgrade"), function()
                local ok, err = P:upgradeSkill(skill.id)
                if not ok then self:bcNotify(tostring(err)) end
                self:refresh("ui")
            end, { size = 13, bold = true, style = (rank >= skill.max_rank or (st.skill_points or 0) < 1) and "disabled" or "solid" })
    end
end

function Hub:build_titles()
    local P, W, M = self.plugin, self.W, self.M
    local st, lang = P.state, self:lang()
    self:header(self:t("custom_titles_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M
    local current = Core.activeTitle(st, lang)
    local intro_h = self:para(M, y, cw, self:t("custom_titles_desc", current), 13, { c = "d" })
    y = y + intro_h + dp(8)
    local entries = { { id = "rank", name = self:t("custom_title_rank_default"), desc = self:t("custom_title_rank_desc"), unlocked = true, icon = "rank1" } }
    for _, title in ipairs(Core.CUSTOM_TITLES) do
        entries[#entries + 1] = {
            id = title.id, name = self:t(title.name_key), desc = self:t(title.desc_key),
            unlocked = Core.isCustomTitleUnlocked(st, title.id), icon = "trophy",
        }
    end
    local row_h, gap = dp(68), dp(7)
    local bottom = self.H - M - dp(46) - dp(4)
    local per = max(1, floor((bottom - y + gap) / (row_h + gap)))
    self.npages = max(1, math.ceil(#entries / per))
    self.page = clamp(self.page, 1, self.npages)
    local first = (self.page - 1) * per + 1
    local last = min(#entries, first + per - 1)
    for i = first, last do
        local item = entries[i]
        local ry = y + (i - first) * (row_h + gap)
        local selected = (item.id == "rank" and not st.selected_title) or (item.id == st.selected_title)
        self:frame(M, ry, cw, row_h, dp(12), selected and 4 or 1)
        self:icon(M + dp(10), ry + dp(15), dp(36), item.icon, not item.unlocked and "m" or nil)
        self:text(M + dp(56), ry + dp(7), item.name, 16, { bold = true, c = item.unlocked and "k" or "d", maxw = cw - dp(72) })
        self:text(M + dp(56), ry + dp(31), item.desc, 11, { c = "d", maxw = cw - dp(72) })
        if selected then self:text(M + dp(56), ry + dp(48), self:t("custom_title_equipped"), 10, { bold = true }) end
        if item.unlocked then
            self:hit(M, ry, cw, row_h, function()
                P:selectCustomTitle(item.id)
                self:refresh("ui")
            end)
        else
            self:icon(M + cw - dp(34), ry + dp(22), dp(22), "lock", "m")
        end
    end
    self:pager()
end

function Hub:build_bestiary()
    local P, W, M = self.plugin, self.W, self.M
    local st = P.state
    self:header(self:t("boss_encyclopedia_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M
    local entries = {}
    for key, book in pairs(st.bosses or {}) do
        if type(book) == "table" then
            local defeated = book.defeated and true or false
            local filter = self.bestiary_filter or 1
            if filter == 1 or (filter == 2 and defeated) or (filter == 3 and not defeated) then
                entries[#entries + 1] = { key = key, book = book }
            end
        end
    end
    table.sort(entries, function(a, b)
        if (a.book.defeated and 1 or 0) ~= (b.book.defeated and 1 or 0) then
            return (a.book.defeated and 1 or 0) > (b.book.defeated and 1 or 0)
        end
        return tostring(a.book.date or a.book.first or "") > tostring(b.book.date or b.book.first or "")
    end)
    local labels = { self:t("boss_filter_all", #entries), self:t("boss_filter_defeated"), self:t("boss_filter_active") }
    local gap, tabw = dp(5), (cw - 2 * dp(10)) / 3
    for i, label in ipairs(labels) do
        self:button(M + (i - 1) * (tabw + gap), y, tabw, dp(40), label, function()
            self.bestiary_filter = i; self.page = 1; self:refresh("partial")
        end, { size = 12, bold = true, style = (self.bestiary_filter or 1) == i and "solid" or "outline" })
    end
    y = y + dp(50)
    if #entries == 0 then
        self:icon((W - dp(80)) / 2, y + dp(70), dp(80), "skull", "m")
        self:para(M + dp(14), y + dp(164), cw - dp(28), self:t("boss_encyclopedia_empty"), 14, { align = "center", c = "d" })
        self.npages = 1
        return
    end
    local row_h, row_gap = dp(68), dp(7)
    local bottom = self.H - M - dp(46) - dp(4)
    local per = max(1, floor((bottom - y + row_gap) / (row_h + row_gap)))
    self.npages = max(1, math.ceil(#entries / per))
    self.page = clamp(self.page, 1, self.npages)
    local first = (self.page - 1) * per + 1
    local last = min(#entries, first + per - 1)
    for i = first, last do
        local item = entries[i]
        local book = item.book
        local ry = y + (i - first) * (row_h + row_gap)
        self:listRow(ry, row_h, {
            icon = "monster" .. Core.bossVariant(book.title),
            title = Core.bossName(book.title, self:lang()),
            sub = book.defeated and self:t("boss_encyclopedia_defeated", Core.shortDate(book.date))
                or self:t("boss_encyclopedia_active", book.pages or 0),
            right = tostring(book.pages or 0) .. "p",
        })
        self:hit(M, ry, cw, row_h, function()
            self.selected_boss_key = item.key
            self:go("bestiary_detail")
        end)
    end
    self:pager()
end

function Hub:build_bestiary_detail()
    local P, W, M = self.plugin, self.W, self.M
    local st = P.state
    local key = self.selected_boss_key
    local book = key and st.bosses[key]
    self:header(self:t("boss_record_detail"), true)
    local cw = W - 2 * M
    if type(book) ~= "table" then
        self:para(M, self.hh + M, cw, self:t("boss_encyclopedia_empty"), 15, { c = "d" })
        return
    end
    local y = self.hh + M
    local card_h = dp(112)
    self:frame(M, y, cw, card_h, dp(14), 2)
    self:icon(M + dp(12), y + dp(22), dp(64), "monster" .. Core.bossVariant(book.title))
    self:text(M + dp(88), y + dp(10), Core.bossName(book.title, self:lang()), 18, { bold = true, maxw = cw - dp(100) })
    self:text(M + dp(88), y + dp(47), book.defeated and self:t("boss_defeated") or self:t("boss_waiting"), 14, { c = "d" })
    self:text(M + dp(88), y + dp(72), tostring(book.title or "?"), 12, { c = "d", maxw = cw - dp(100) })
    y = y + card_h + dp(10)
    local stats = {
        { self:t("boss_first_seen"), Core.shortDate(book.first or "?") },
        { self:t("boss_credited_pages"), tostring(book.pages or 0) },
        { self:t("boss_total_pages"), (tonumber(book.total_pages) or 0) > 0 and tostring(book.total_pages) or "—" },
        { self:t("boss_victory_date"), book.defeated and Core.shortDate(book.date or "?") or "—" },
    }
    for _, row in ipairs(stats) do
        self:frame(M, y, cw, dp(42), dp(9), 1)
        self:text(M + dp(10), y, row[1], 13, { boxh = dp(42), maxw = cw * 0.55 })
        self:text(M + dp(10), y, row[2], 14, { bold = true, align = "right", boxw = cw - dp(20) })
        y = y + dp(48)
    end
    y = y + dp(5)
    self:text(M, y, self:t("boss_loot_found"), 16, { bold = true })
    y = y + dp(28)
    local loot = {}
    for _, item in ipairs(st.loot or {}) do
        if item.from_key == key or (not item.from_key and item.from == book.title) then loot[#loot + 1] = item end
    end
    if #loot == 0 then
        self:para(M + dp(4), y, cw - dp(8), self:t("boss_loot_none"), 13, { c = "d" })
    else
        for i = math.max(1, #loot - 2), #loot do
            local item = loot[i]
            self:listRow(y, dp(50), {
                icon = Core.RARITY_ICON[item.rarity] or "rar_common",
                title = Core.lootDisplayName(item, self:lang()),
                sub = I18N.rarityLabel(self:lang(), item.rarity),
            })
            y = y + dp(56)
        end
    end
end

function Hub:build_collections()
    local P, W, M = self.plugin, self.W, self.M
    local st, lang = P.state, self:lang()
    self:header(self:t("collection_sets_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M
    local completed = 0
    for _, set in ipairs(Core.COLLECTION_SETS) do
        local _, _, done = Core.collectionProgress(st, set)
        if done then completed = completed + 1 end
    end
    self:frame(M, y, cw, dp(62), dp(13), 2)
    self:text(M + dp(12), y + dp(8), self:t("collection_sets_summary", completed, #Core.COLLECTION_SETS), 16, { bold = true })
    self:bar(M + dp(12), y + dp(36), cw - dp(24), dp(10), completed / #Core.COLLECTION_SETS)
    y = y + dp(74)
    local row_h, gap = dp(116), dp(8)
    local available = self.H - M - dp(46) - y
    local per = max(1, floor((available + gap) / (row_h + gap)))
    self.npages = max(1, math.ceil(#Core.COLLECTION_SETS / per))
    self.page = clamp(self.page, 1, self.npages)
    local first = (self.page - 1) * per + 1
    local last = min(#Core.COLLECTION_SETS, first + per - 1)
    for i = first, last do
        local set = Core.COLLECTION_SETS[i]
        local owned, total, done = Core.collectionProgress(st, set)
        local ry = y + (i - first) * (row_h + gap)
        self:frame(M, ry, cw, row_h, dp(13), done and 3 or 1)
        self:icon(M + dp(10), ry + dp(10), dp(38), set.icon)
        self:text(M + dp(58), ry + dp(7), self:t(set.name_key), 17, { bold = true, maxw = cw - dp(70) })
        self:text(M + dp(12), ry + dp(49), self:t(set.desc_key), 12, { c = "d", maxw = cw - dp(24) })
        self:bar(M + dp(12), ry + dp(76), cw - dp(24), dp(10), owned / total)
        local reward = st.collections_claimed[set.id] and self:t("collection_reward_claimed")
            or self:t("collection_reward_fmt", set.reward)
        self:text(M + dp(12), ry + dp(91), self:t("collection_progress", owned, total), 11, { c = "d" })
        self:text(M + dp(12), ry + dp(91), reward, 11, { align = "right", boxw = cw - dp(24), bold = done })
        self:text(M + dp(12), ry + dp(103), self:t("collection_tap_detail"), 9,
            { align = "right", boxw = cw - dp(24), c = "d" })
        self:hit(M, ry, cw, row_h, function()
            self.selected_collection_id = set.id
            self:go("collection_detail")
        end)
    end
    self:pager()
end

function Hub:build_collection_detail()
    local P, W, M = self.plugin, self.W, self.M
    local st, lang = P.state, self:lang()
    local selected
    for _, set in ipairs(Core.COLLECTION_SETS) do
        if set.id == self.selected_collection_id then selected = set break end
    end
    if not selected then
        self:header(self:t("collection_sets_title"), true)
        self:para(M, self.hh + M, W - 2 * M, self:t("collection_sets_title"), 15, { c = "d" })
        return
    end
    self:header(self:t(selected.name_key), true)
    local cw = W - 2 * M
    local y = self.hh + M
    local owned, total, done = Core.collectionProgress(st, selected)
    self:frame(M, y, cw, dp(86), dp(13), done and 3 or 2)
    self:text(M + dp(12), y + dp(8), self:t(selected.desc_key), 13, { maxw = cw - dp(24), c = "d" })
    self:text(M + dp(12), y + dp(38), self:t("collection_progress", owned, total), 15, { bold = true })
    local reward = st.collections_claimed and st.collections_claimed[selected.id]
        and self:t("collection_reward_claimed") or self:t("collection_reward_fmt", selected.reward)
    self:text(M + dp(12), y + dp(60), reward, 13, { bold = done, c = "d" })
    self:bar(M + dp(12), y + dp(76), cw - dp(24), dp(7), total > 0 and owned / total or 0)
    y = y + dp(98)

    local pool = I18N.lootPool(lang, selected.rarity)
    local owned_ids = {}
    for _, item in ipairs(st.loot or {}) do
        if type(item) == "table" and item.rarity == selected.rarity then
            local idx = tonumber(item.idx)
            if idx then owned_ids[idx] = true end
        end
    end
    for i, item_id in ipairs(selected.items) do
        local has_item = owned_ids[item_id] and true or false
        local item_name = pool[item_id] or (self:t("collection_item") .. " #" .. tostring(item_id))
        self:listRow(y, dp(64), {
            icon = Core.RARITY_ICON[selected.rarity] or "rar_common",
            title = item_name,
            sub = has_item and self:t("collection_item_owned") or self:t("collection_item_missing"),
            right = has_item and "+" or "-",
            dim = not has_item,
        })
        y = y + dp(70)
    end
end


-- --- kỷ lục cá nhân --------------------------------------------------------
function Hub:build_personal_records()
    local st, W, M = self.plugin.state, self.W, self.M
    local lang = self:lang()
    self:header(self:t("records_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M
    local r = Core.computePersonalRecords(st)
    local rows = {}
    rows[#rows + 1] = {
        icon = "calendar", title = self:t("records_best_day"),
        sub = r.best_day and self:t("records_pages_fmt", Core.fmtNum(r.best_day.pages), Core.shortDate(r.best_day.date)) or self:t("records_none"),
        right = r.best_day and Core.fmtTimeShort(r.best_day.seconds, lang) or nil,
        dim = not r.best_day,
    }
    rows[#rows + 1] = {
        icon = "calendar", title = self:t("records_best_week"),
        sub = r.best_week and self:t("records_pages_fmt", Core.fmtNum(r.best_week.pages), Core.shortDate(r.best_week.key)) or self:t("records_none"),
        right = r.best_week and (Core.shortDate(r.best_week.end_date) or "") or nil,
        dim = not r.best_week,
    }
    rows[#rows + 1] = {
        icon = "calendar", title = self:t("records_best_month"),
        sub = r.best_month and self:t("records_pages_fmt", Core.fmtNum(r.best_month.pages), r.best_month.key) or self:t("records_none"),
        dim = not r.best_month,
    }
    rows[#rows + 1] = {
        icon = "clock", title = self:t("records_longest_session"),
        sub = r.longest_session and self:t("records_time_fmt", Core.fmtTimeShort(r.longest_session.seconds, lang), Core.fmtNum(r.longest_session.pages)) or self:t("records_none"),
        right = r.longest_session and Core.shorten(r.longest_session.book_title, 18) or nil,
        dim = not r.longest_session,
    }
    rows[#rows + 1] = {
        icon = "clock", title = self:t("records_fastest_session"),
        sub = r.fastest_session and self:t("records_speed_fmt", r.fastest_session.speed, Core.shortDate(r.fastest_session.date)) or self:t("records_none"),
        right = r.fastest_session and Core.shorten(r.fastest_session.book_title, 18) or nil,
        dim = not r.fastest_session,
    }
    rows[#rows + 1] = {
        icon = "book", title = self:t("records_average_speed"),
        sub = r.session_count > 0 and self:t("records_speed_fmt", r.average_speed, self:t("records_sessions_count_fmt", r.session_count)) or self:t("records_none"),
        dim = r.session_count == 0,
    }
    local row_h, gap = dp(66), dp(6)
    local info_h = dp(82)
    local footer_h = dp(46)
    local available = self.H - M - footer_h - y - info_h - dp(12)
    local per = math.max(1, math.floor((available + gap) / (row_h + gap)))
    self.npages = math.max(1, math.ceil(#rows / per))
    self.page = clamp(self.page, 1, self.npages)
    local first = (self.page - 1) * per + 1
    local last = math.min(#rows, first + per - 1)
    for i = first, last do
        local row = rows[i]
        local ry = y + (i - first) * (row_h + gap)
        self:listRow(ry, row_h, row)
    end
    local visible_rows = math.min(per, #rows)
    local iy = y + visible_rows * (row_h + gap) + dp(3)
    self:frame(M, iy, cw, info_h, dp(12), 1)
    self:text(M + dp(10), iy + dp(7), self:t("records_consistency"), 13, { bold = true })
    self:text(M + dp(10), iy + dp(28), self:t("analytics_active_days_fmt", r.active_days_this_month, r.elapsed_days_this_month), 12, { c = "d" })
    self:text(M + dp(10), iy + dp(49), self:t("records_goal_rate") .. ": " .. self:t("records_percent_fmt", math.floor(r.goal_completion_percent + 0.5)), 12, { c = "d" })
    self:bar(M + cw - dp(92), iy + dp(35), dp(78), dp(11), r.consistency_percent / 100)
    self:pager()
end

-- --- boss -----------------------------------------------------------------
function Hub:build_boss()
    local P, W, M = self.plugin, self.W, self.M
    local lang = self:lang()
    self:header(self:t("boss_screen_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M
    local info = P:bossInfo()

    if not info then
        local S = dp(130)
        self:icon((W - S) / 2, y + dp(50), S, "monster1", "m")
        local py = y + dp(50) + S + dp(24)
        py = py + self:para(M + dp(20), py, cw - dp(40), self:t("boss_none_title"), 23,
            { bold = true, align = "center" }) + dp(10)
        self:para(M + dp(20), py, cw - dp(40), self:t("boss_none_desc"), 17, { align = "center", c = "d" })
        return
    end

    local card_h = dp(144)
    self:frame(M, y, cw, card_h, dp(16), 2)
    local S = dp(106)
    self:icon(M + dp(14), y + (card_h - S) / 2, S, "monster" .. info.variant, info.defeated and "m" or nil)
    local tx = M + dp(14) + S + dp(16)
    local tw = M + cw - dp(14) - tx
    local h1 = self:para(tx, y + dp(16), tw, Core.bossName(info.title, lang), 21, { bold = true })
    self:text(tx, y + dp(16) + h1 + dp(4), info.defeated and self:t("boss_defeated") or self:t("boss_waiting"), 15,
        { c = "d", maxw = tw })
    y = y + card_h + dp(14)

    local pct = floor(info.hp * 100 + 0.5)
    self:text(M, y, self:t("hp_left"), 18, { bold = true })
    self:text(M, y, pct .. "%", 18, { bold = true, align = "right", boxw = cw })
    y = y + dp(32)
    self:bar(M, y, cw, dp(24), info.hp)
    y = y + dp(32)
    self:text(M, y, self:t("boss_page_fmt", info.page, info.total), 15, { c = "d" })
    y = y + dp(34)

    local gap = dp(10)
    local bw = (cw - gap) / 2
    local bh = dp(74)
    local boxes = {
        { tostring(info.credited), self:t("pages_slashed") },
        { tostring(info.need), self:t("min_pages_boss") },
    }
    for i, b in ipairs(boxes) do
        local bx = M + (i - 1) * (bw + gap)
        self:frame(bx, y, bw, bh, dp(14), 2)
        self:text(bx, y + dp(8), b[1], 26, { bold = true, align = "center", boxw = bw })
        self:text(bx + dp(6), y + dp(46), b[2], 13, { c = "d", align = "center", boxw = bw - dp(12), maxw = bw - dp(12) })
    end
    y = y + bh + dp(14)

    if info.defeated then
        self:frame(M, y, cw, dp(64), dp(14), 2)
        self:icon(M + dp(12), y + dp(10), dp(44), "skull", "m")
        self:text(M + dp(70), y, self:t("boss_defeated_date", Core.shortDate(info.date)), 17,
            { bold = true, boxh = dp(64), maxw = cw - dp(84) })
        y = y + dp(64)
    else
        local prog = min(1, info.credited / max(1, info.need))
        self:text(M, y, self:t("boss_cond"), 17, { bold = true })
        self:text(M, y, self:t("boss_cond_prog", min(info.credited, info.need), info.need), 15,
            { align = "right", boxw = cw, c = "d" })
        y = y + dp(28)
        self:bar(M, y, cw, dp(14), prog)
        y = y + dp(26)
        y = y + self:para(M, y, cw, self:t("boss_cond_desc", floor(Core.BOSS_END_RATIO * 100)), 15, { c = "d" })
        local doc = P.ui and P.ui.document
        local pace = doc and doc.file and Core.computeReadingPace(P.state, doc.file, info.page, info.total, 30) or nil
        local pace_h = dp(86)
        self:frame(M, y + dp(5), cw, pace_h, dp(12), 1)
        self:text(M + dp(10), y + dp(10), self:t("pace_title"), 13, { bold = true })
        if pace then
            self:text(M + dp(10), y + dp(31), self:t("pace_remaining_fmt", pace.remaining_pages), 12, { maxw = cw - dp(20) })
            if pace.confidence and pace.eta_days then
                self:text(M + dp(10), y + dp(49), self:t("pace_speed_fmt", pace.pages_per_day), 11, { c = "d", maxw = cw - dp(20) })
                self:text(M + dp(10), y + dp(66), self:t("pace_eta_fmt", Core.shortDate(pace.finish_date), pace.eta_days), 11, { c = "d", maxw = cw - dp(20) })
            else
                self:text(M + dp(10), y + dp(51), self:t("pace_not_enough"), 10, { c = "d", maxw = cw - dp(20) })
            end
        else
            self:para(M + dp(10), y + dp(32), cw - dp(20), self:t("pace_not_enough"), 11, { c = "d" })
        end
        y = y + pace_h + dp(8)
    end

    y = y + dp(18)
    if y + dp(100) < self.H - M then
        self:text(M, y, self:t("possible_loot"), 17, { bold = true })
        y = y + dp(32)
        local colw = cw / 4
        for i, r in ipairs({ "common", "rare", "epic", "legend" }) do
            local cx = M + (i - 1) * colw
            self:icon(cx + (colw - dp(48)) / 2, y, dp(48), Core.RARITY_ICON[r])
            self:text(cx, y + dp(54), I18N.rarityLabel(lang, r), 14, { align = "center", boxw = colw, c = "d" })
        end
    end
end

-- --- thành tựu ------------------------------------------------------------
function Hub:build_ach()
    local P, W, M = self.plugin, self.W, self.M
    local st = P.state
    local lang = self:lang()
    local ACH = Core.ACHIEVEMENTS
    self:header(self:t("tile_ach"), true)
    local cw = W - 2 * M
    local y = self.hh + M

    local sum_h = dp(74)
    self:frame(M, y, cw, sum_h, dp(16), 2)
    self:icon(M + dp(14), y + (sum_h - dp(46)) / 2, dp(46), "trophy")
    local n = Core.countAch(st)
    self:text(M + dp(74), y + dp(10), self:t("ach_unlocked_fmt", n, #ACH), 19,
        { bold = true, maxw = cw - dp(90) })
    self:bar(M + dp(74), y + dp(44), cw - dp(90), dp(14), n / #ACH)
    y = y + sum_h + dp(10)

    local rh, g = dp(68), dp(8)
    local bottom = self.H - self.M - dp(46) - dp(10)
    local per = max(1, floor((bottom - y + g) / (rh + g)))
    self.npages = max(1, math.ceil(#ACH / per))
    self.page = clamp(self.page, 1, self.npages)
    local first = (self.page - 1) * per + 1
    local last = min(#ACH, first + per - 1)
    for i = first, last do
        local a = ACH[i]
        local got = st.ach[a.id]
        local aname, adesc = I18N.achInfo(lang, a.id)
        self:listRow(y + (i - first) * (rh + g), rh, {
            icon = a.icon, mono = (not got) and "m" or nil, title = aname, sub = adesc,
            dim = not got, right = got and Core.shortDate(got) or nil, lock = not got,
        })
    end
    self:pager()
end

-- --- kho đồ & chiến tích --------------------------------------------------
function Hub:build_inv()
    local P, W, M = self.plugin, self.W, self.M
    local st = P.state
    local lang = self:lang()
    self:header(self:t("inv_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M

    local won, fighting = {}, {}
    for _, b in pairs(st.bosses) do
        if b.defeated then
            won[#won + 1] = b
        elseif (b.pages or 0) > 0 then
            fighting[#fighting + 1] = b
        end
    end
    table.sort(won, function(a, b) return (a.date or "") > (b.date or "") end)
    table.sort(fighting, function(a, b) return (a.pages or 0) > (b.pages or 0) end)

    local tabs = {
        self:t("tab_loot", #st.loot),
        self:t("tab_won", #won),
        self:t("tab_fighting", #fighting),
    }
    local tg = dp(8)
    local tw = (cw - 2 * tg) / 3
    for i, label in ipairs(tabs) do
        self:button(M + (i - 1) * (tw + tg), y, tw, dp(46), label,
            function() self.inv_tab = i; self.page = 1; self:refresh("partial") end,
            { style = (self.inv_tab == i) and "solid" or "outline", size = 16, bold = true })
    end
    y = y + dp(46) + dp(12)

    local rows = {}
    if self.inv_tab == 1 then
        for i = #st.loot, 1, -1 do
            local it = st.loot[i]
            rows[#rows + 1] = {
                icon = Core.RARITY_ICON[it.rarity] or "rar_common",
                title = Core.lootDisplayName(it, lang),
                sub = self:t("loot_from", Core.shorten(it.from or "?", 28), Core.shortDate(it.date)),
                right = I18N.rarityLabel(lang, it.rarity),
            }
        end
    elseif self.inv_tab == 2 then
        for _, b in ipairs(won) do
            rows[#rows + 1] = {
                icon = "monster" .. Core.bossVariant(b.title),
                title = Core.bossName(b.title, lang),
                sub = self:t("won_sub", Core.shortDate(b.date), b.pages or 0),
            }
        end
    else
        for _, b in ipairs(fighting) do
            rows[#rows + 1] = {
                icon = "monster" .. Core.bossVariant(b.title),
                title = Core.bossName(b.title, lang),
                sub = self:t("fighting_sub", b.pages or 0),
            }
        end
    end

    if #rows == 0 then
        local S = dp(90)
        local icon = ({ "chest", "skull", "monster1" })[self.inv_tab]
        self:icon((W - S) / 2, y + dp(60), S, icon, "m")
        local msg = ({ self:t("empty_loot"), self:t("empty_won"), self:t("empty_fighting") })[self.inv_tab]
        self:para(M + dp(20), y + dp(60) + S + dp(16), cw - dp(40), msg, 17, { align = "center", c = "d" })
        self.npages = 1
        return
    end

    local rh, g = dp(64), dp(8)
    local bottom = self.H - self.M - dp(46) - dp(10)
    local per = max(1, floor((bottom - y + g) / (rh + g)))
    self.npages = max(1, math.ceil(#rows / per))
    self.page = clamp(self.page, 1, self.npages)
    local first = (self.page - 1) * per + 1
    local last = min(#rows, first + per - 1)
    for i = first, last do
        self:listRow(y + (i - first) * (rh + g), rh, rows[i])
    end
    self:pager()
end

-- --- danh hiệu ------------------------------------------------------------
function Hub:build_ranks()
    return self:build_progression()
end

-- --- lịch đọc dạng heatmap theo tháng --------------------------------------
function Hub:build_calendar()
    local P, W, M = self.plugin, self.W, self.M
    local st = P.state
    local passport_mode = P.isReaderPassportMode and P:isReaderPassportMode() or false
    local passport_days
    if passport_mode then
        local passport_metrics = self:readerPassportMetrics()
        passport_days = passport_metrics.daily_history or {}
    end
    local lang = self:lang()
    local calendar_data = I18N.calendarData(lang)
    local event_names = calendar_data.event_names or {}
    self:header(self:t("calendar_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M

    local current_year = tonumber(os.date("%Y"))
    local current_month = tonumber(os.date("%m"))
    local year = tonumber(self.calendar_year) or current_year
    local month = tonumber(self.calendar_month) or current_month
    local first_ts = os.time{ year = year, month = month, day = 1, hour = 12 }
    local normalized = os.date("*t", first_ts)
    year, month = normalized.year, normalized.month
    self.calendar_year, self.calendar_month = year, month
    local days_in_month = tonumber(os.date("%d", os.time{
        year = year, month = month + 1, day = 0, hour = 12,
    })) or 30
    local first_wday = tonumber(os.date("%w", first_ts)) or 0 -- Sunday = 0
    local rows = math.ceil((first_wday + days_in_month) / 7)
    rows = math.max(4, math.min(6, rows))

    local function changeMonth(delta)
        local ts = os.time{ year = year, month = month + delta, day = 1, hour = 12 }
        local t = os.date("*t", ts)
        self.calendar_year, self.calendar_month = t.year, t.month
        self.calendar_selected = nil
        self:refresh("partial")
    end

    local nav_h = dp(42)
    local arrow_w = dp(48)
    self:button(M, y, arrow_w, nav_h, "‹", function() changeMonth(-1) end,
        { size = 24, bold = true })
    local month_label = string.format("%04d-%02d", year, month)
    self:text(M + arrow_w, y, month_label, 20,
        { bold = true, align = "center", boxw = cw - 2 * arrow_w, boxh = nav_h })
    self:hit(M + arrow_w, y, cw - 2 * arrow_w, nav_h, function()
        self.calendar_year, self.calendar_month = current_year, current_month
        self.calendar_selected = Core.today_str()
        self:refresh("partial")
    end)
    self:button(M + cw - arrow_w, y, arrow_w, nav_h, "›", function() changeMonth(1) end,
        { size = 24, bold = true })
    y = y + nav_h + dp(6)

    local weekdays = I18N.calendarWeekdays(lang)
    local cell_gap = dp(4)
    local cell_w = math.floor((cw - 6 * cell_gap) / 7)
    -- Keep the original compact grid height; the second line in each cell
    -- shows the Vietnamese lunar day/month without displacing the heatmap.
    local cell_h = dp(38)
    for col = 0, 6 do
        self:text(M + col * (cell_w + cell_gap), y, weekdays[col + 1], 12,
            { align = "center", boxw = cell_w, boxh = dp(20), c = "d" })
    end
    y = y + dp(22)

    local today_key = Core.today_str()
    local reader_reset_active = passport_mode and (tonumber(st.reader_passport_reset_at) or 0) > 0
    local month_key = string.format("%04d-%02d", year, month)
    local selected = self.calendar_selected
    if not selected or selected:sub(1, 7) ~= month_key then
        selected = today_key:sub(1, 7) == month_key and today_key or nil
        -- On older months, open on the most recent day that has stored activity
        -- instead of always landing on an empty first-of-month cell.
        if not selected then
            for day = days_in_month, 1, -1 do
                local key = string.format("%04d-%02d-%02d", year, month, day)
                local record = passport_mode and passport_days[key] or (st.days and st.days[key])
                if record and ((tonumber(record.pages) or 0) > 0
                    or (tonumber(record.seconds) or 0) > 0) then
                    selected = key
                    break
                end
            end
        end
        selected = selected or string.format("%04d-%02d-01", year, month)
    end
    self.calendar_selected = selected

    local goal_default = tonumber(st.cfg.goal) or 20
    local events_by_date = {}
    for day = 1, days_in_month do
        local slot = first_wday + day - 1
        local row, col = math.floor(slot / 7), slot % 7
        local x = M + col * (cell_w + cell_gap)
        local cy = y + row * (cell_h + cell_gap)
        local key = string.format("%04d-%02d-%02d", year, month, day)
        local data = passport_mode and passport_days[key] or (st.days and st.days[key]) or nil
        local pages = data and (tonumber(data.pages) or 0) or 0
        local goal = data and (tonumber(data.goal) or 0) or goal_default
        if goal <= 0 then goal = goal_default end
        local done = data and (data.goal_done == true or pages >= goal) or false
        if key == today_key then
            -- Compatibility fallback for today's legacy counter after upgrading.
            if not reader_reset_active then
                if pages == 0 and st.today and st.today.date == key then pages = tonumber(st.today.pages) or 0 end
                if st.today and st.today.date == key and st.today.done then done = true end
            end
        end

        local lunar = VNCalendar.lunarDate(day, month, year)
        local next_day, next_month, next_year = day + 1, month, year
        if next_day > days_in_month then
            next_day = 1
            next_month = month + 1
            if next_month > 12 then next_month, next_year = 1, year + 1 end
        end
        local next_lunar = VNCalendar.lunarDate(next_day, next_month, next_year)
        local events = VNCalendar.eventsForDate(year, month, day, lunar, next_lunar)
        events_by_date[key] = { lunar = lunar, events = events }
        local has_holiday, has_festival = false, false
        for _, event in ipairs(events) do
            if event.kind == "holiday" then has_holiday = true else has_festival = true end
        end

        local cell_fill = "w"
        if pages <= 0 then
            self:frame(x, cy, cell_w, cell_h, dp(7), 1, "w", "m")
        else
            cell_fill = "l"
            if done or pages >= goal then cell_fill = "k"
            elseif pages >= goal * 0.60 then cell_fill = "d"
            elseif pages >= goal * 0.30 then cell_fill = "m" end
            self:round(x, cy, cell_w, cell_h, dp(7), cell_fill)
        end
        -- Draw the selection/today outline BEFORE the numerals. Repaint its
        -- center with the original heatmap tone so the two date lines stay clear.
        if key == selected or key == today_key then
            self:round(x - dp(1), cy - dp(1), cell_w + dp(2), cell_h + dp(2), dp(8), "k")
            self:round(x + dp(2), cy + dp(2), cell_w - dp(4), cell_h - dp(4), dp(5), cell_fill)
        end
        local text_color = (cell_fill == "k" or cell_fill == "d") and "w" or "k"
        self:text(x, cy + dp(2), tostring(day), 14,
            { bold = key == today_key or key == selected, align = "center",
              boxw = cell_w, boxh = dp(17), c = text_color })
        if lunar then
            local lunar_label = tostring(lunar.day) .. "/" .. tostring(lunar.month)
            if lunar.leap then lunar_label = lunar_label .. "*" end
            self:text(x, cy + dp(22), lunar_label, 9,
                { align = "center", boxw = cell_w, boxh = dp(13), c = text_color })
        end
        -- A black dot marks an official public holiday; a grey dot marks a
        -- cultural festival/observance. All event names are shown on selection.
        if has_holiday or has_festival then
            local marker_color = (cell_fill == "k" or cell_fill == "d") and "w" or "k"
            if has_holiday then
                self:circle(x + cell_w - dp(5), cy + dp(5), dp(2), marker_color)
            else
                self:circle(x + cell_w - dp(5), cy + dp(5), dp(2), marker_color == "k" and "d" or "w")
            end
        end
        local selected_date = key
        self:hit(x, cy, cell_w, cell_h, function()
            self.calendar_selected = selected_date
            self:refresh("partial")
        end)
    end
    y = y + rows * (cell_h + cell_gap) - cell_gap + dp(7)

    local legend_colors = { "l", "m", "d", "k" }
    for i, color in ipairs(legend_colors) do
        self:round(M + (i - 1) * dp(15), y + dp(3), dp(10), dp(10), dp(2), color)
    end
    self:text(M + dp(64), y, self:t("calendar_legend"), 11,
        { c = "d", maxw = cw * 0.40 })
    self:circle(M + cw * 0.62, y + dp(8), dp(3), "k")
    self:text(M + cw * 0.62 + dp(7), y, calendar_data.holiday, 10,
        { c = "d", maxw = cw * 0.12 })
    self:circle(M + cw * 0.80, y + dp(8), dp(3), "d")
    self:text(M + cw * 0.80 + dp(7), y, calendar_data.festival, 10,
        { c = "d", maxw = cw * 0.16 })
    y = y + dp(22)

    -- Solar ISO keys remain the only keys used for persisted reading data.
    -- The lunar date and event layer is calculated offline and is display-only.
    local selected_info = events_by_date[selected]
    if not selected_info then
        local selected_day = tonumber(selected:sub(9, 10)) or 1
        local next_day, next_month, next_year = selected_day + 1, month, year
        if next_day > days_in_month then
            next_day = 1
            next_month = month + 1
            if next_month > 12 then next_month, next_year = 1, year + 1 end
        end
        local lunar = VNCalendar.lunarDate(selected_day, month, year)
        local next_lunar = VNCalendar.lunarDate(next_day, next_month, next_year)
        selected_info = {
            lunar = lunar,
            events = VNCalendar.eventsForDate(year, month, selected_day, lunar, next_lunar),
        }
    end
    local selected_lunar = selected_info.lunar
    local selected_event_labels = {}
    for _, event in ipairs(selected_info.events or {}) do
        local category = event.kind == "holiday" and calendar_data.holiday
            or (event.kind == "festival" and calendar_data.festival or calendar_data.observance)
        local name = event_names[event.key] or event.key
        selected_event_labels[#selected_event_labels + 1] = category .. ": " .. name
    end
    local event_summary = Core.shorten(table.concat(selected_event_labels, " · "), 54)

    -- Resolve the selected day's aggregate. Older versions did not save daily
    -- buckets; only the current legacy counter can be displayed as a fallback.
    local day_data = passport_mode and passport_days[selected] or (st.days and st.days[selected] or nil)
    if not reader_reset_active and not day_data and selected == today_key and st.today and st.today.date == selected
        and (tonumber(st.today.pages) or 0) > 0 then
        day_data = {
            pages = tonumber(st.today.pages) or 0,
            seconds = 0,
            exp = 0,
            goal = goal_default,
            goal_done = st.today.done and true or false,
            books = {},
            legacy = true,
        }
    end
    local pages = day_data and (tonumber(day_data.pages) or 0) or 0
    local seconds = day_data and (tonumber(day_data.seconds) or 0) or 0
    local exp = day_data and (tonumber(day_data.exp) or 0) or 0
    local goal = day_data and (tonumber(day_data.goal) or 0) or goal_default
    if goal <= 0 then goal = goal_default end
    local done = day_data and (day_data.goal_done == true or pages >= goal) or false
    if not reader_reset_active and selected == today_key and st.today and st.today.done then done = true end

    local bottom = self.H - M
    local detail_h = math.max(0, bottom - y)
    self:frame(M, y, cw, detail_h, dp(14), 2)
    local title = selected
    local status = passport_mode
        and (done and self:bcText("Daily goal reached", "Đã đạt mục tiêu ngày")
            or self:bcText("Daily reading progress", "Tiến độ đọc trong ngày"))
        or (done and self:t("calendar_goal_done") or self:t("calendar_goal_progress", pages, goal))
    self:text(M + dp(12), y + dp(7), title, 16, { bold = true, maxw = cw * 0.48 })
    self:text(M + dp(12), y + dp(7), status, 13,
        { align = "right", boxw = cw - dp(24), c = done and "k" or "d", maxw = cw * 0.46 })

    local lunar_summary = selected_lunar and (calendar_data.lunar .. " "
        .. tostring(selected_lunar.day) .. "/" .. tostring(selected_lunar.month)
        .. (selected_lunar.leap and (" (" .. calendar_data.leap .. ")") or "")) or ""
    self:text(M + dp(12), y + dp(27), lunar_summary, 10,
        { c = "d", maxw = cw * 0.27 })
    if event_summary ~= "" then
        self:text(M + dp(12) + cw * 0.28, y + dp(27), event_summary, 10,
            { c = "d", align = "right", boxw = cw * 0.68, maxw = cw * 0.68 })
    end

    local metric_y = y + dp(43)
    local metric_w = (cw - dp(24)) / (passport_mode and 2 or 3)
    local metrics
    if passport_mode then
        metrics = {
            { self:t("calendar_pages"), Core.fmtNum(pages) },
            { self:t("calendar_time"), Core.fmtTimeShort(seconds, lang) },
        }
    else
        metrics = {
            { self:t("calendar_pages"), Core.fmtNum(pages) },
            { self:t("calendar_time"), Core.fmtTimeShort(seconds, lang) },
            { self:t("calendar_exp"), "+" .. Core.fmtNum(exp) },
        }
    end
    for i, metric in ipairs(metrics) do
        local mx = M + dp(12) + (i - 1) * metric_w
        if i > 1 then self:fill(mx - dp(5), metric_y + dp(2), 1, dp(34), "m") end
        self:text(mx, metric_y, metric[2], 17, { bold = true, maxw = metric_w - dp(6) })
        self:text(mx, metric_y + dp(22), metric[1], 11, { c = "d", maxw = metric_w - dp(6) })
    end
    local goal_y = metric_y + dp(40)
    self:bar(M + dp(12), goal_y, cw - dp(24), dp(9), pages / math.max(1, goal))

    local books = {}
    for key, book in pairs(day_data and day_data.books or {}) do
        books[#books + 1] = {
            title = tostring(book.title or key),
            pages = tonumber(book.pages) or 0,
            seconds = tonumber(book.seconds) or 0,
            exp = tonumber(book.exp) or 0,
        }
    end
    table.sort(books, function(a, b)
        if a.pages ~= b.pages then return a.pages > b.pages end
        if a.seconds ~= b.seconds then return a.seconds > b.seconds end
        return a.title:lower() < b.title:lower()
    end)

    local books_y = goal_y + dp(18)
    self:text(M + dp(12), books_y, self:t("calendar_books", #books), 13,
        { bold = true, maxw = cw - dp(24) })
    books_y = books_y + dp(21)
    local line_h = dp(28)
    local visible = math.max(0, math.floor((bottom - dp(8) - books_y) / line_h))
    visible = math.min(visible, 4, #books)
    for i = 1, visible do
        local book = books[i]
        local by = books_y + (i - 1) * line_h
        self:text(M + dp(12), by, Core.shorten(book.title, 28), 12,
            { bold = true, maxw = cw * 0.48 })
        local detail = passport_mode
            and (Core.fmtNum(book.pages) .. " " .. self:t("unit_page") .. " · " .. Core.fmtTimeShort(book.seconds, lang))
            or self:t("calendar_book_stats", book.pages, Core.fmtTimeShort(book.seconds, lang), Core.fmtNum(book.exp))
        self:text(M + dp(12), by, detail, 11,
            { align = "right", boxw = cw - dp(24), c = "d", maxw = cw * 0.48 })
    end
    if #books > visible then
        self:text(M + dp(12), books_y + visible * line_h,
            self:t("calendar_book_more", #books - visible), 11, { c = "d" })
    elseif #books == 0 then
        local note = day_data and day_data.legacy and self:t("calendar_legacy_note")
            or (passport_mode and self:bcText("KOReader recorded daily page totals; individual book titles may not be available for older dates.",
                "KOReader lưu tổng số trang theo ngày; tên từng sách có thể không còn trong dữ liệu cũ.") or self:t("calendar_no_activity"))
        self:text(M + dp(12), books_y, note, 12, { c = "d", maxw = cw - dp(24) })
    end
end

-- --- lịch sử từng phiên đọc -----------------------------------------------
local function sessionDate(ts)
    ts = tonumber(ts) or 0
    if ts <= 0 then return "--" end
    return os.date("%d/%m/%Y", ts)
end

local function sessionTime(ts)
    ts = tonumber(ts) or 0
    if ts <= 0 then return "--:--" end
    return os.date("%H:%M", ts)
end

function Hub:build_sessions()
    local st, W, M = self.plugin.state, self.W, self.M
    local lang = self:lang()
    self:header(self:t("sessions_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M
    local sessions = {}
    local total_pages, total_seconds = 0, 0
    for _, item in ipairs(st.sessions or {}) do
        if type(item) == "table" and (tonumber(item.pages) or 0) > 0 then
            sessions[#sessions + 1] = item
            total_pages = total_pages + (tonumber(item.pages) or 0)
            total_seconds = total_seconds + (tonumber(item.seconds) or 0)
        end
    end
    table.sort(sessions, function(a, b)
        local ae, be = tonumber(a.ended_at) or 0, tonumber(b.ended_at) or 0
        if ae ~= be then return ae > be end
        return (tonumber(a.id) or 0) > (tonumber(b.id) or 0)
    end)

    self:frame(M, y, cw, dp(58), dp(14), 2)
    self:text(M + dp(12), y + dp(7), self:t("sessions_total", #sessions,
        Core.fmtNum(total_pages), Core.fmtTimeShort(total_seconds, lang)), 15,
        { bold = true, maxw = cw - dp(24) })
    self:text(M + dp(12), y + dp(32), self:t("sessions_retention", math.min(#sessions, 300)), 11,
        { c = "d", maxw = cw - dp(24) })
    y = y + dp(70)

    if #sessions == 0 then
        self:para(M + dp(12), y + dp(8), cw - dp(24), self:t("sessions_empty"), 16,
            { align = "center" })
        return
    end

    local row_h = dp(68)
    local pager_h = dp(48)
    local available = self.H - M - pager_h - y - dp(4)
    local per = math.max(1, math.floor(available / row_h))
    per = math.min(per, 10)
    self.npages = math.max(1, math.ceil(#sessions / per))
    self.page = clamp(self.page, 1, self.npages)
    local first = (self.page - 1) * per + 1
    local last = math.min(#sessions, first + per - 1)
    for i = first, last do
        local item = sessions[i]
        local ry = y + (i - first) * row_h
        self:frame(M, ry, cw, row_h - dp(5), dp(12), 1)
        self:text(M + dp(11), ry + dp(7), Core.shorten(item.book_title or "?", 34), 16,
            { bold = true, maxw = cw - dp(22) })
        local started = tonumber(item.started_at) or 0
        local ended = tonumber(item.ended_at) or 0
        local when = sessionDate(started) .. "  •  " .. sessionTime(started) .. "–" .. sessionTime(ended)
        self:text(M + dp(11), ry + dp(31), when, 12, { c = "d", maxw = cw - dp(22) })
        self:text(M + dp(11), ry + dp(47), self:t("sessions_summary",
            Core.fmtNum(item.pages), Core.fmtTimeShort(item.seconds, lang), Core.fmtNum(item.exp)),
            12, { maxw = cw - dp(22) })
        local id = item.id
        self:hit(M, ry, cw, row_h - dp(5), function()
            self.selected_session_id = id
            self:go("session_detail")
        end)
    end
    self:pager()
end

function Hub:build_session_detail()
    local st, W, M = self.plugin.state, self.W, self.M
    local lang = self:lang()
    local item
    for _, candidate in ipairs(st.sessions or {}) do
        if tonumber(candidate.id) == tonumber(self.selected_session_id) then
            item = candidate
            break
        end
    end
    self.back_screen = "sessions"
    self:header(self:t("sessions_detail_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M
    if not item then
        self:para(M + dp(10), y, cw - dp(20), self:t("sessions_missing"), 16)
        return
    end

    self:frame(M, y, cw, dp(82), dp(14), 2)
    self:text(M + dp(12), y + dp(9), Core.shorten(item.book_title or "?", 42), 20,
        { bold = true, maxw = cw - dp(24) })
    self:text(M + dp(12), y + dp(43), sessionDate(item.started_at), 14,
        { c = "d", maxw = cw - dp(24) })
    y = y + dp(94)

    local metric_h, gap = dp(76), dp(8)
    local metric_w = (cw - 2 * gap) / 3
    local metrics = {
        { Core.fmtNum(item.pages), self:t("sessions_pages") },
        { Core.fmtTimeShort(item.seconds, lang), self:t("sessions_time") },
        { "+" .. Core.fmtNum(item.exp), self:t("sessions_exp") },
    }
    for i, metric in ipairs(metrics) do
        local mx = M + (i - 1) * (metric_w + gap)
        self:frame(mx, y, metric_w, metric_h, dp(12), 1)
        self:text(mx + dp(5), y + dp(8), metric[1], 18,
            { bold = true, align = "center", boxw = metric_w - dp(10), maxw = metric_w - dp(10) })
        self:text(mx + dp(5), y + dp(43), metric[2], 11,
            { align = "center", boxw = metric_w - dp(10), c = "d", maxw = metric_w - dp(10) })
    end
    y = y + metric_h + dp(18)

    local start_page = tonumber(item.start_page)
    local end_page = tonumber(item.end_page)
    local page_range = (start_page and end_page)
        and self:t("sessions_page_range", start_page, end_page) or "--"
    local seconds = tonumber(item.seconds) or 0
    local pages = tonumber(item.pages) or 0
    local speed = seconds > 0 and (pages * 3600 / seconds) or 0
    local rows = {
        { self:t("sessions_started"), sessionTime(item.started_at) },
        { self:t("sessions_ended"), sessionTime(item.ended_at) },
        { self:t("sessions_range"), page_range },
        { self:t("sessions_speed"), string.format("%.1f %s", speed, self:t("sessions_pages_per_hour")) },
    }
    local row_h = dp(58)
    for i, row in ipairs(rows) do
        local ry = y + (i - 1) * row_h
        self:frame(M, ry, cw, row_h - dp(5), dp(10), 1)
        self:text(M + dp(12), ry + dp(5), row[1], 12, { c = "d", maxw = cw * 0.48 })
        self:text(M + dp(12), ry + dp(25), row[2], 17,
            { bold = true, align = "right", boxw = cw - dp(24), maxw = cw * 0.55 })
    end
end

-- --- nhiệm vụ hàng tuần ----------------------------------------------------
function Hub:build_passport_weekly()
    local P, W, M = self.plugin, self.W, self.M
    self:header(self:bcText("Weekly reading goal", "Mục tiêu đọc sách tuần"), true)
    local metrics = self:readerPassportMetrics()
    local days = metrics.daily_history or {}
    local offset = math.max(0, tonumber(self.week_offset) or 0)
    local week = Core.weekInfo(os.time() - offset * 7 * 86400)
    local cw, y = W - 2 * M, self.hh + M
    local reader_quests, targets = Core.readerWeeklyQuests(P.state and P.state.cfg)
    -- Use the same filtered and goal-normalized day buckets as challenge progress.
    -- This keeps the weekly page, invitation and completion checks in sync, including imports.
    local weekly_progress = Core.computeWeeklyProgress(P:getReaderWeeklyState(), week)
    local page_goal = targets.pages
    local day_goal = targets.days
    local total_pages, total_seconds, active_days = 0, 0, 0
    for i = 0, 6 do
        local key = Core.addDateDays(week.start_date, i)
        local day = days[key]
        if day then
            local pages = tonumber(day.pages) or 0
            local seconds = tonumber(day.seconds) or 0
            total_pages = total_pages + pages
            total_seconds = total_seconds + seconds
            if pages > 0 or seconds > 0 then active_days = active_days + 1 end
        end
    end
    local completed = 0
    for _, book in ipairs(metrics.completed_list or {}) do
        if type(book.finished_date) == "string" and book.finished_date >= week.start_date
            and book.finished_date <= week.end_date then completed = completed + 1 end
    end

    local nav_h, arrow_w = dp(40), dp(46)
    self:button(M, y, arrow_w, nav_h, "‹", function()
        self.week_offset = offset + 1; self:refresh("partial")
    end, { size = 23, bold = true })
    self:text(M + arrow_w, y, Core.shortDate(week.start_date) .. " – " .. Core.shortDate(week.end_date), 14,
        { bold = true, align = "center", boxw = cw - 2 * arrow_w, boxh = nav_h })
    self:button(M + cw - arrow_w, y, arrow_w, nav_h, "›", function()
        self.week_offset = math.max(0, offset - 1); self:refresh("partial")
    end, { size = 23, bold = true, style = offset > 0 and "outline" or "disabled" })
    y = y + nav_h + dp(10)

    local hero_h = dp(112)
    self:frame(M, y, cw, hero_h, dp(13), 2)
    self:text(M + dp(12), y + dp(8), self:bcText("PAGES THIS WEEK", "SỐ TRANG TRONG TUẦN"), 11, { bold = true, c = "d" })
    self:text(M + dp(12), y + dp(29), Core.fmtNum(total_pages) .. " / " .. Core.fmtNum(page_goal), 24, { bold = true })
    self:bar(M + dp(12), y + dp(62), cw - dp(24), dp(10), total_pages / page_goal)
    self:text(M + dp(12), y + dp(79), active_days .. " / " .. day_goal .. " " .. self:bcText("active reading days", "ngày có đọc"), 12, { c = "d" })
    self:text(M + dp(12), y + dp(95), self:bcText("Completed books this week: ", "Sách hoàn thành tuần này: ") .. tostring(completed), 11)
    y = y + hero_h + dp(9)

    local card_gap = dp(7)
    local card_w, card_h = (cw - card_gap) / 2, dp(76)
    local cards = {
        { "calendar", tostring(active_days) .. " / 7", self:bcText("Reading days", "Ngày có đọc") },
        { "clock", Core.fmtTimeShort(total_seconds, self:lang()), self:bcText("Time recorded", "Thời gian ghi nhận") },
    }
    for i, card in ipairs(cards) do
        local x = M + (i - 1) * (card_w + card_gap)
        self:frame(x, y, card_w, card_h, dp(10), 1)
        self:icon(x + dp(9), y + dp(11), dp(25), card[1])
        self:text(x + dp(42), y + dp(8), card[2], 18, { bold = true, maxw = card_w - dp(50) })
        self:text(x + dp(42), y + dp(39), card[3], 10, { c = "d", maxw = card_w - dp(50) })
    end
    y = y + card_h + dp(12)

    local descriptions = Core.readerWeeklyObjectiveDescriptions(self:lang(), P.state and P.state.cfg)
    self:text(M + dp(6), y, self:t("weekly_reader_goals_heading"),
        11, { bold = true, c = "d" })
    y = y + dp(25)
    for i, quest in ipairs(reader_quests) do
        local description = descriptions[i] or ""
        local description_h = Canvas.measurePara(description, 10, cw - dp(54), false)
        local row_h = math.max(dp(64), dp(25) + description_h + dp(18))
        local ry = y
        local value = tonumber(weekly_progress[quest.metric]) or 0
        local target = math.max(1, tonumber(quest.target) or 1)
        self:frame(M, ry, cw, row_h - dp(5), dp(9), 1)
        self:icon(M + dp(9), ry + dp(13), dp(25), quest.icon, value < target and "m" or nil)
        self:text(M + dp(43), ry + dp(5), self:t(quest.title_key), 13,
            { bold = true, maxw = cw - dp(132) })
        self:text(M + cw - dp(83), ry + dp(5), self:t("weekly_progress",
            Core.fmtNum(math.min(value, target)), Core.fmtNum(target)), 11,
            { align = "right", boxw = dp(73), c = "d" })
        self:para(M + dp(43), ry + dp(25), cw - dp(54), description, 10, { c = "d" })
        self:bar(M + dp(43), ry + row_h - dp(11), cw - dp(55), dp(5), value / target)
        y = y + row_h
    end
end

function Hub:build_weekly()
    if self.plugin.isReaderPassportMode and self.plugin:isReaderPassportMode() then
        return self:build_passport_weekly()
    end
    local P, W, M = self.plugin, self.W, self.M
    local st = P.state
    local lang = self:lang()
    self:header(self:t("weekly_title"), true)

    local offset = math.max(0, tonumber(self.week_offset) or 0)
    local week = Core.weekInfo(os.time() - offset * 7 * 86400)
    local current_week = offset == 0
    if current_week then P:updateWeeklyQuests() end
    local progress = Core.computeWeeklyProgress(st, week)
    local record = st.weekly and st.weekly.weeks and st.weekly.weeks[week.key] or {}
    if current_week then record = P:ensureWeeklyRecord(week.key) end
    local enrollment = current_week and record.enrollment or (record.enrollment or "accepted")
    local claimed = type(record.claimed) == "table" and record.claimed or {}
    local cw = W - 2 * M
    local y = self.hh + M
    local nav_h = dp(42)
    local arrow_w = dp(48)
    self:button(M, y, arrow_w, nav_h, "‹", function()
        self.week_offset = offset + 1
        self.page = 1
        self:refresh("partial")
    end, { size = 24, bold = true })
    local range = Core.shortDate(week.start_date) .. " – " .. Core.shortDate(week.end_date)
    self:text(M + arrow_w, y, range, 16,
        { bold = true, align = "center", boxw = cw - 2 * arrow_w, boxh = nav_h })
    if offset > 0 then
        self:button(M + cw - arrow_w, y, arrow_w, nav_h, "›", function()
            self.week_offset = math.max(0, offset - 1)
            self.page = 1
            self:refresh("partial")
        end, { size = 24, bold = true })
    else
        self:button(M + cw - arrow_w, y, arrow_w, nav_h, "›", nil,
            { size = 24, bold = true, style = "disabled" })
    end
    y = y + nav_h + dp(8)

    if current_week and enrollment == "pending" then
        local panel_h = dp(104)
        self:frame(M, y, cw, panel_h, dp(12), 1)
        self:para(M + dp(10), y + dp(7), cw - dp(20), self:t("weekly_pending_note"), 14,
            { bold = true, align = "center" })
        local bgap = dp(8)
        local bw = floor((cw - dp(20) - bgap) / 2)
        self:button(M + dp(10), y + dp(52), bw, dp(42), self:t("weekly_invite_accept"), function()
            P:acceptWeeklyChallenge(week.key)
            self:refresh("partial")
        end, { style = "solid", size = 13, bold = true })
        self:button(M + dp(10) + bw + bgap, y + dp(52), cw - dp(20) - bw - bgap,
            dp(42), self:t("weekly_invite_skip"), function()
                P:skipWeeklyChallenge(week.key)
                self:refresh("partial")
            end, { style = "outline", size = 13, bold = true })
        y = y + panel_h + dp(8)
    elseif current_week and enrollment == "skipped" then
        local note_h = Canvas.measurePara(self:t("weekly_skipped_note"), 13, cw - dp(20), false)
        local panel_h = note_h + dp(18)
        self:frame(M, y, cw, panel_h, dp(10), 1)
        self:para(M + dp(10), y + dp(8), cw - dp(20), self:t("weekly_skipped_note"), 13,
            { align = "center", c = "d" })
        y = y + panel_h + dp(8)
    elseif current_week and enrollment == "accepted" then
        local note_h = Canvas.measurePara(self:t("weekly_accepted_note"), 12, cw - dp(20), false)
        local panel_h = note_h + dp(14)
        self:frame(M, y, cw, panel_h, dp(10), 1)
        self:para(M + dp(10), y + dp(7), cw - dp(20), self:t("weekly_accepted_note"), 12,
            { align = "center", c = "d" })
        y = y + panel_h + dp(8)
    end

    local core_total, core_done = 0, 0
    for _, quest in ipairs(Core.WEEKLY_QUESTS) do
        if quest.core then
            core_total = core_total + 1
            if (tonumber(progress[quest.metric]) or 0) >= quest.target then core_done = core_done + 1 end
        end
    end
    local summary_h = dp(78)
    self:frame(M, y, cw, summary_h, dp(14), 2)
    self:text(M + dp(12), y + dp(8), self:t("weekly_summary", core_done, core_total), 17,
        { bold = true, maxw = cw - dp(24) })
    self:bar(M + dp(12), y + dp(36), cw - dp(24), dp(12), core_total > 0 and core_done / core_total or 0)
    local chest_text
    if enrollment == "pending" then
        chest_text = self:t("weekly_pending_short")
    elseif enrollment == "skipped" then
        chest_text = self:t("weekly_skipped_short")
    elseif record.chest_claimed then
        chest_text = self:t("weekly_chest_claimed")
    elseif core_done >= core_total then
        chest_text = self:t("weekly_chest_ready")
    else
        chest_text = self:t("weekly_chest_hint")
    end
    self:text(M + dp(12), y + dp(54), chest_text, 12,
        { c = "d", maxw = cw - dp(24) })
    y = y + summary_h + dp(10)

    local entries = {}
    for _, quest in ipairs(Core.WEEKLY_QUESTS) do
        entries[#entries + 1] = quest
    end
    local row_h = dp(88)
    local pager_h = dp(48)
    local available = self.H - M - pager_h - y - dp(4)
    local per = math.max(1, math.floor(available / row_h))
    per = math.min(per, 4)
    self.npages = math.max(1, math.ceil(#entries / per))
    self.page = clamp(self.page, 1, self.npages)
    local first = (self.page - 1) * per + 1
    local last = math.min(#entries, first + per - 1)

    for i = first, last do
        local quest = entries[i]
        local value = tonumber(progress[quest.metric]) or 0
        local ratio = clamp(value / quest.target, 0, 1)
        local completed = value >= quest.target
        local paid = quest.id == "boss" and record.boss_claimed or claimed[quest.id]
        local ry = y + (i - first) * row_h
        self:frame(M, ry, cw, row_h - dp(6), dp(12), 1)
        self:icon(M + dp(10), ry + dp(10), dp(25), quest.icon, not completed and "m" or nil)
        self:text(M + dp(44), ry + dp(7), self:t(quest.title_key), 15,
            { bold = true, maxw = cw - dp(56) })
        self:text(M + dp(44), ry + dp(27), self:t(quest.desc_key), 11,
            { c = "d", maxw = cw - dp(56) })
        self:bar(M + dp(44), ry + dp(47), cw - dp(56), dp(9), ratio)
        local stat = self:t("weekly_progress", Core.fmtNum(math.min(value, quest.target)), Core.fmtNum(quest.target))
        local status
        if enrollment == "skipped" then
            status = self:t("weekly_skipped_short")
        elseif enrollment == "pending" then
            status = self:t("weekly_pending_short")
        else
            status = paid and self:t("weekly_claimed")
                or (completed and self:t("weekly_complete") or self:t("weekly_reward_fmt", quest.reward))
        end
        self:text(M + dp(44), ry + dp(60), stat, 11, { c = "d", maxw = cw * 0.48 })
        self:text(M + dp(44), ry + dp(60), status, 11,
            { c = paid and "k" or "d", bold = paid, align = "right", boxw = cw - dp(56) })
    end
    self:pager()
end

-- --- thẻ tổng kết tháng & năm ---------------------------------------------
local function passportPeriodContains(mode, key, date)
    if type(date) ~= "string" or date == "" then return false end
    if mode == "week" then
        return date >= key and date <= Core.addDateDays(key, 6)
    elseif mode == "month" then
        return date:sub(1, 7) == key
    end
    return date:sub(1, 4) == key
end

local function passportBookNameKey(value)
    return tostring(value or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
end

function Hub:passportPeriodBookMetrics(books, mode, key, day_map, st)
    local results, active_ranks = {}, 0
    st = st or {}
    local today = Core.today_str()
    local current_month, current_year = os.date("%Y-%m"), os.date("%Y")
    local current_week = Core.weekInfo().start_date

    local function matches_period(date)
        return passportPeriodContains(mode, key, date)
    end

    for index, book in ipairs(books or {}) do
        local stats_pages, stats_seconds = {}, {}
        local session_pages, session_seconds = {}, {}
        local stats_hours, session_hours = {}, {}
        local title_key = passportBookNameKey(book.title)
        local book_key = tostring(book.book_key or "")

        -- Per-book daily buckets come from ReadQuest's saved day ledger and
        -- KOReader Statistics. They are preferred over session totals because
        -- both sources can describe some of the same page turns.
        for date, day in pairs(day_map or {}) do
            if matches_period(date) then
                for daily_key, item in pairs((day and day.books) or {}) do
                    if type(item) == "table" then
                        local same_book = book_key ~= "" and tostring(daily_key) == book_key
                        if not same_book and title_key ~= "" then
                            same_book = passportBookNameKey(item.title) == title_key
                        end
                        if same_book then
                            stats_pages[date] = math.max(stats_pages[date] or 0, tonumber(item.pages) or 0)
                            stats_seconds[date] = math.max(stats_seconds[date] or 0, tonumber(item.seconds) or 0)
                            for hour, seconds in pairs(item.hours or {}) do
                                local h = tonumber(hour)
                                if h and h >= 0 and h <= 23 then
                                    stats_hours[h] = (stats_hours[h] or 0) + math.max(0, tonumber(seconds) or 0)
                                end
                            end
                        end
                    end
                end
            end
        end

        -- Session history fills gaps in older daily buckets and provides an
        -- hour-of-day fallback when KOReader's Statistics database is absent.
        for _, session in ipairs(st.sessions or {}) do
            if type(session) == "table" then
                local session_key = tostring(session.book_key or "")
                local session_title = passportBookNameKey(session.book_title)
                local same_book = book_key ~= "" and session_key ~= "" and session_key == book_key
                if not same_book and title_key ~= "" then same_book = session_title == title_key end
                if same_book then
                    local started = tonumber(session.started_at) or tonumber(session.ended_at) or 0
                    local date = tostring(session.date or "")
                    if date == "" and started > 0 then date = os.date("%Y-%m-%d", started) end
                    if matches_period(date) then
                        session_pages[date] = (session_pages[date] or 0) + math.max(0, tonumber(session.pages) or 0)
                        session_seconds[date] = (session_seconds[date] or 0) + math.max(0, tonumber(session.seconds) or 0)
                        if started > 0 then
                            local hour = tonumber(os.date("%H", started))
                            if hour then session_hours[hour] = (session_hours[hour] or 0) + math.max(0, tonumber(session.seconds) or 0) end
                        end
                    end
                end
            end
        end

        local pages_by_date, all_dates = {}, {}
        for date, value in pairs(stats_pages) do all_dates[date] = true end
        for date, value in pairs(session_pages) do all_dates[date] = true end
        for date in pairs(all_dates) do
            pages_by_date[date] = math.max(stats_pages[date] or 0, session_pages[date] or 0)
        end

        local total_pages, total_seconds = 0, 0
        for date, value in pairs(pages_by_date) do total_pages = total_pages + math.max(0, value or 0) end
        all_dates = {}
        for date in pairs(stats_seconds) do all_dates[date] = true end
        for date in pairs(session_seconds) do all_dates[date] = true end
        for date in pairs(all_dates) do
            total_seconds = total_seconds + math.max(stats_seconds[date] or 0, session_seconds[date] or 0)
        end

        local hour_totals = stats_hours
        local stats_hour_sum = 0
        for _, seconds in pairs(stats_hours) do stats_hour_sum = stats_hour_sum + (tonumber(seconds) or 0) end
        if stats_hour_sum <= 0 then hour_totals = session_hours end
        local best_hour, best_hour_seconds = nil, 0
        for hour = 0, 23 do
            local seconds = tonumber(hour_totals[hour]) or tonumber(hour_totals[tostring(hour)]) or 0
            if seconds > best_hour_seconds then best_hour, best_hour_seconds = hour, seconds end
        end

        local bins = {}
        if mode == "week" then
            for day = 0, 6 do
                local date = Core.addDateDays(key, day)
                bins[#bins + 1] = { key = date, label = tostring(day + 1), value = pages_by_date[date] or 0 }
            end
        elseif mode == "year" then
            for month = 1, 12 do
                local month_key = string.format("%04d-%02d", tonumber(key) or 0, month)
                local value = 0
                for date, pages in pairs(pages_by_date) do
                    if date:sub(1, 7) == month_key then value = value + pages end
                end
                bins[#bins + 1] = { key = month_key, label = string.format("%02d", month), value = value }
            end
        else
            local year, month = key:match("^(%d%d%d%d)%-(%d%d)$")
            year, month = tonumber(year), tonumber(month)
            if year and month then
                local count = tonumber(os.date("%d", os.time({ year = year, month = month + 1, day = 0, hour = 12 }))) or 30
                for day = 1, count do
                    local date = string.format("%04d-%02d-%02d", year, month, day)
                    bins[#bins + 1] = { key = date, label = tostring(day), value = pages_by_date[date] or 0 }
                end
            end
        end

        -- Ignore unelapsed days/months in the current period. Compare average
        -- pages per time bucket, so the direction is meaningful for week,
        -- month and year views even when their bucket counts differ.
        local observed = {}
        for _, point in ipairs(bins) do
            local include = true
            if mode == "week" and key == current_week then include = tostring(point.key) <= today
            elseif mode == "month" and key == current_month then include = tostring(point.key) <= today
            elseif mode == "year" and key == current_year then include = tostring(point.key) <= current_month end
            if include then observed[#observed + 1] = tonumber(point.value) or 0 end
        end
        local observed_total = 0
        for _, value in ipairs(observed) do observed_total = observed_total + (tonumber(value) or 0) end
        local direction, change_percent, trend_score = "none", nil, 0
        if #observed >= 2 and observed_total > 0 then
            local split = math.max(1, math.min(math.floor(#observed / 2), #observed - 1))
            local first_sum, last_sum = 0, 0
            for i = 1, split do first_sum = first_sum + observed[i] end
            for i = split + 1, #observed do last_sum = last_sum + observed[i] end
            local first_avg, last_avg = first_sum / split, last_sum / (#observed - split)
            if first_avg > 0 then
                change_percent = (last_avg - first_avg) * 100 / first_avg
                trend_score = change_percent
            elseif last_avg > 0 then
                -- A book that begins receiving reading activity only in the
                -- second half is shown as newly active rather than +infinity.
                direction, trend_score = "up", 100
            end
            if direction ~= "up" or first_avg > 0 then
                local tolerance = math.max(0.01, first_avg * 0.05)
                if last_avg > first_avg + tolerance then direction = "up"
                elseif last_avg < first_avg - tolerance then direction = "down"
                else direction = "stable" end
            end
            if first_avg == 0 and last_avg == 0 then direction = "stable" end
        end
        if direction ~= "none" then active_ranks = active_ranks + 1 end
        results[index] = {
            pages = total_pages,
            seconds = total_seconds,
            best_slot = best_hour ~= nil and Core.formatSlotRange(best_hour) or nil,
            points = bins,
            direction = direction,
            change_percent = change_percent,
            trend_score = trend_score,
            chart_has_data = #observed >= 2 and (function()
                for _, value in ipairs(observed) do if value > 0 then return true end end
                return false
            end)(),
        }
    end

    for index, item in ipairs(results) do
        if item.direction ~= "none" then
            local rank = 1
            for other_index, other in ipairs(results) do
                if other_index ~= index and other.direction ~= "none"
                    and (tonumber(other.trend_score) or 0) > (tonumber(item.trend_score) or 0) then
                    rank = rank + 1
                end
            end
            item.relative_rank, item.relative_total = rank, active_ranks
        end
    end
    return results
end

function Hub:passportPeriodTotals(mode, key)
    local metrics = self:readerPassportMetrics()
    local total_pages, total_seconds, active_days = 0, 0, 0
    local function in_period(date)
        if type(date) ~= "string" then return false end
        if mode == "week" then
            return date >= key and date <= Core.addDateDays(key, 6)
        elseif mode == "month" then
            return date:sub(1, 7) == key
        end
        return date:sub(1, 4) == key
    end
    for date, day in pairs(metrics.daily_history or {}) do
        if in_period(date) then
            local pages = tonumber(day.pages) or 0
            local seconds = tonumber(day.seconds) or 0
            total_pages = total_pages + pages
            total_seconds = total_seconds + seconds
            if pages > 0 or seconds > 0 then active_days = active_days + 1 end
        end
    end
    local books = {}
    for _, book in ipairs(metrics.completed_list or {}) do
        if in_period(book.finished_date) then books[#books + 1] = book end
    end
    table.sort(books, function(a, b)
        if tostring(a.finished_date) ~= tostring(b.finished_date) then return tostring(a.finished_date) > tostring(b.finished_date) end
        return tostring(a.title) < tostring(b.title)
    end)
    return metrics, { total_pages = total_pages, total_seconds = total_seconds, active_days = active_days, books = books,
        daily_history = metrics.daily_history or {} }
end

function Hub:build_passport_summary()
    local P, W, M = self.plugin, self.W, self.M
    self:header(self:bcText("Reading summary", "Tổng kết hành trình đọc"), true)
    local tab = self.recap_tab or 2
    local mode = tab == 1 and "week" or (tab == 3 and "year" or "month")
    self.recap_period_keys = self.recap_period_keys or {}
    local current_keys = { week = Core.weekInfo().start_date, month = os.date("%Y-%m"), year = os.date("%Y") }
    local key = self.recap_period_keys[mode] or current_keys[mode]
    self.recap_period_keys[mode] = key
    local metrics, totals = self:passportPeriodTotals(mode, key)
    local book_stats = self:passportPeriodBookMetrics(totals.books, mode, key, totals.daily_history, self.plugin.state)
    local label = mode == "week" and (Core.shortDate(key) .. " – " .. Core.shortDate(Core.addDateDays(key, 6))) or key
    local cw, y = W - 2 * M, self.hh + M
    local tab_gap, tab_w = dp(5), (cw - 2 * dp(5)) / 3
    local tabs = { { 1, self:bcText("Week", "Tuần") }, { 2, self:bcText("Month", "Tháng") }, { 3, self:bcText("Year", "Năm") } }
    for i, item in ipairs(tabs) do
        local x = M + (i - 1) * (tab_w + tab_gap)
        self:button(x, y, tab_w, dp(34), item[2], function()
            self.recap_tab = item[1]; self.page = 1; self:refresh("partial")
        end, { size = 12, bold = tab == item[1], style = tab == item[1] and "solid" or "outline" })
    end
    y = y + dp(42)
    local arrow_w = dp(48)
    self:button(M, y, arrow_w, dp(34), "‹", function()
        self.recap_period_keys[mode] = Core.shiftPeriodKey(mode, key, -1); self.page = 1; self:refresh("partial")
    end, { size = 20, bold = true })
    self:text(M + arrow_w, y, label, 14, { bold = true, align = "center", boxw = cw - 2 * arrow_w, boxh = dp(34) })
    local next_key = Core.shiftPeriodKey(mode, key, 1)
    self:button(M + cw - arrow_w, y, arrow_w, dp(34), "›", function()
        self.recap_period_keys[mode] = next_key; self.page = 1; self:refresh("partial")
    end, { size = 20, bold = true, style = next_key <= current_keys[mode] and "outline" or "disabled" })
    y = y + dp(42)

    local stats = {
        { "book", totals.total_pages, self:bcText("Pages read", "Trang đã đọc") },
        { "clock", Core.fmtTimeShort(totals.total_seconds, self:lang()), self:bcText("Reading time", "Thời gian đọc") },
        { "calendar", totals.active_days, self:bcText("Active days", "Ngày có đọc") },
        { "book", #totals.books, self:bcText("Books completed", "Sách hoàn thành") },
    }
    local gap, card_w, card_h = dp(6), (cw - dp(6)) / 2, dp(65)
    for i, item in ipairs(stats) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local x, yy = M + col * (card_w + gap), y + row * (card_h + gap)
        self:frame(x, yy, card_w, card_h, dp(9), 1)
        self:icon(x + dp(8), yy + dp(8), dp(22), item[1])
        self:text(x + dp(37), yy + dp(5), passportMetricText(item[2]), 18, { bold = true, maxw = card_w - dp(44) })
        self:text(x + dp(37), yy + dp(35), item[3], 10, { c = "d", maxw = card_w - dp(44) })
    end
    y = y + 2 * card_h + gap + dp(8)
    self:text(M + dp(3), y, self:bcText("BOOKS COMPLETED IN THIS PERIOD", "SÁCH HOÀN THÀNH TRONG GIAI ĐOẠN NÀY"), 11, { bold = true, c = "d" })
    y = y + dp(23)
    local footer_y = self.H - M - dp(44)
    local pager_h = dp(26)
    local list_bottom = footer_y - pager_h - dp(3)
    local row_h = dp(112)
    local row_gap = dp(5)
    local available = math.max(0, list_bottom - y - dp(4))
    local per = math.max(1, math.floor((available + row_gap) / (row_h + row_gap)))
    self.npages = math.max(1, math.ceil(#totals.books / per))
    self.page = clamp(self.page or 1, 1, self.npages)
    local first, last = (self.page - 1) * per + 1, math.min(#totals.books, self.page * per)
    if #totals.books == 0 then
        self:para(M + dp(4), y + dp(8), cw - dp(8), self:bcText("No completed books have a recorded date in this period.", "Chưa có sách hoàn thành có ngày ghi nhận trong giai đoạn này."), 12, { align = "center", c = "d" })
    else
        for i = first, last do
            local book = totals.books[i]
            local detail = book_stats[i] or {}
            local ry = y + (i - first) * (row_h + row_gap)
            self:frame(M, ry, cw, row_h, dp(9), 1)

            local cover_x, cover_y = M + dp(8), ry + dp(9)
            local cover_w, cover_h = dp(43), dp(64)
            -- Only a real absolute path can resolve a KOReader cover or be
            -- opened. Statistics-only identities (md5:/title keys) still get
            -- a neutral placeholder instead of an invalid tap target.
            local can_resolve_file = type(book.book_key) == "string"
                and book.book_key:sub(1, 1) == "/"
            if can_resolve_file then
                self:bcAddCover(book.book_key, cover_x, cover_y, cover_w, cover_h, nil, true)
                self:hit(cover_x, cover_y, cover_w, cover_h, function() self:bcOpenBook(book.book_key) end)
            else
                self:round(cover_x, cover_y, cover_w, cover_h, dp(4), "l")
                self:frame(cover_x, cover_y, cover_w, cover_h, dp(4), 1, "l", "m")
                self:icon(cover_x + dp(8), cover_y + dp(18), dp(27), "book", "m")
            end

            local tx = cover_x + cover_w + dp(9)
            local tw = cw - (tx - M) - dp(8)
            self:text(tx, ry + dp(5), Core.shorten(book.title, 40), 12,
                { bold = true, maxw = tw })
            local meta = (book.author and book.author ~= "" and Core.shorten(book.author, 20) or self:bcText("Unknown author", "Chưa rõ tác giả"))
                .. (book.finished_date and (" · " .. Core.shortDate(book.finished_date)) or "")
            self:text(tx, ry + dp(23), meta, 9, { c = "d", maxw = tw })

            local pages_text = Core.fmtNum(detail.pages or 0) .. " " .. self:bcText("pages", "trang")
            local time_text = (tonumber(detail.seconds) or 0) > 0
                and Core.fmtTimeShort(detail.seconds, self:lang()) or "—"
            self:text(tx, ry + dp(40), pages_text .. "  ·  " .. time_text, 10,
                { bold = true, maxw = tw })
            local slot_text = detail.best_slot or self:bcText("Reading time window: no data", "Khung giờ đọc: chưa có dữ liệu")
            self:text(tx, ry + dp(56), slot_text, 9, { c = "d", maxw = tw })

            local points = detail.points or {}
            local chart_x, chart_y = tx, ry + dp(78)
            local chart_w = math.min(dp(88), math.max(dp(52), tw * 0.40))
            local chart_h = dp(18)
            local maximum = 0
            for _, point in ipairs(points) do maximum = math.max(maximum, tonumber(point.value) or 0) end
            self:fill(chart_x, chart_y + chart_h - dp(1), chart_w, dp(1), "m")
            if detail.chart_has_data and maximum > 0 and #points >= 2 then
                local observed_count = #points
                if mode == "week" and key == Core.weekInfo().start_date then
                    observed_count = 0
                    for _, point in ipairs(points) do if tostring(point.key) <= Core.today_str() then observed_count = observed_count + 1 end end
                elseif mode == "month" and key == os.date("%Y-%m") then
                    observed_count = 0
                    for _, point in ipairs(points) do if tostring(point.key) <= Core.today_str() then observed_count = observed_count + 1 end end
                elseif mode == "year" and key == os.date("%Y") then
                    observed_count = 0
                    for _, point in ipairs(points) do if tostring(point.key) <= os.date("%Y-%m") then observed_count = observed_count + 1 end end
                end
                local prev_x, prev_y
                for point_index = 1, math.max(0, observed_count) do
                    local point = points[point_index]
                    local x = chart_x + (point_index - 1) * chart_w / math.max(1, observed_count - 1)
                    local value = math.max(0, tonumber(point.value) or 0)
                    local yy = chart_y + chart_h - dp(2) - (chart_h - dp(4)) * value / maximum
                    if prev_x then self:line(prev_x, prev_y, x, yy, dp(2), "k") end
                    self:circle(x, yy, dp(1.5), "k")
                    prev_x, prev_y = x, yy
                end
            end

            local trend_text
            if detail.direction == "up" then trend_text = self:t("analytics_trend_more")
            elseif detail.direction == "down" then trend_text = self:t("analytics_trend_less")
            elseif detail.direction == "stable" then trend_text = self:t("analytics_trend_same")
            else trend_text = self:bcText("Not enough trend data", "Chưa đủ dữ liệu xu hướng") end
            if detail.change_percent ~= nil then trend_text = trend_text .. " " .. string.format("%+.0f%%", detail.change_percent) end
            if detail.relative_rank and detail.relative_total and detail.relative_total > 1 then
                trend_text = trend_text .. " · " .. tostring(detail.relative_rank) .. "/" .. tostring(detail.relative_total)
            end
            self:text(chart_x + chart_w + dp(5), ry + dp(76), trend_text, 9,
                { c = "d", bold = true, maxw = tw - chart_w - dp(5) })
        end
    end
    if self.npages > 1 then
        local nav_w = dp(32)
        local nav_y = footer_y - pager_h
        local center = M + cw / 2
        self:button(center - nav_w - dp(28), nav_y, nav_w, dp(24), "‹", function()
            self.page = math.max(1, self.page - 1); self:refresh("partial")
        end, { size = 18, style = self.page > 1 and "outline" or "disabled" })
        self:text(center - dp(24), nav_y, tostring(self.page) .. " / " .. tostring(self.npages), 10,
            { align = "center", boxw = dp(48), boxh = dp(24), c = "d" })
        self:button(center + dp(28), nav_y, nav_w, dp(24), "›", function()
            self.page = math.min(self.npages, self.page + 1); self:refresh("partial")
        end, { size = 18, style = self.page < self.npages and "outline" or "disabled" })
    end
    local btn_gap, btn_w = dp(6), (cw - dp(6)) / 2
    self:button(M, footer_y, btn_w, dp(40), self:bcText("Export achievement card", "Chụp thẻ thành tích"), function()
        self:exportReaderPassportPNG()
    end, { size = 11, bold = true, style = "solid" })
    self:button(M + btn_w + btn_gap, footer_y, btn_w, dp(40), self:bcText("Reading calendar", "Lịch đọc"), function()
        self:go("calendar")
    end, { size = 11, style = "outline" })
end

function Hub:build_recap()
    if self.plugin.isReaderPassportMode and self.plugin:isReaderPassportMode() then
        return self:build_passport_summary()
    end
    local P, W, M = self.plugin, self.W, self.M
    local st = P.state
    local lang = self:lang()
    self:header(self:t("recap_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M

    -- Week is new; month remains the default, preserving the familiar entry point.
    local tab = self.recap_tab or 2
    local mode = tab == 1 and "week" or (tab == 3 and "year" or "month")
    self.recap_period_keys = self.recap_period_keys or {}
    local current_week = Core.weekInfo().start_date
    local current_keys = { week = current_week, month = os.date("%Y-%m"), year = os.date("%Y") }
    local key = self.recap_period_keys[mode] or current_keys[mode]
    if not key or key == "" then key = current_keys[mode] end
    self.recap_period_keys[mode] = key

    local tab_h, tg = dp(36), dp(5)
    local tw = (cw - 2 * tg) / 3
    local tabs = {
        { mode = "week", label = self:t("recap_tab_week"), id = 1 },
        { mode = "month", label = self:t("recap_tab_month"), id = 2 },
        { mode = "year", label = self:t("recap_tab_year"), id = 3 },
    }
    for i, item in ipairs(tabs) do
        local x = M + (i - 1) * (tw + tg)
        self:button(x, y, tw, tab_h, item.label, function()
            self.recap_tab = item.id
            self.page = 1
            self:refresh("partial")
        end, { style = mode == item.mode and "solid" or "outline", size = 13, bold = true })
    end
    y = y + tab_h + dp(5)

    local period_label
    if mode == "week" then
        period_label = Core.shortDate(key) .. " – " .. Core.shortDate(Core.addDateDays(key, 6))
    elseif mode == "month" then
        period_label = key
    else
        period_label = key
    end
    local current_key = current_keys[mode]
    local prev_key = Core.shiftPeriodKey(mode, key, -1)
    local next_key = Core.shiftPeriodKey(mode, key, 1)
    local can_next = next_key <= current_key
    self:button(M, y, dp(52), dp(32), "‹", function()
        self.recap_period_keys[mode] = prev_key
        self.page = 1
        self:refresh("partial")
    end, { style = "outline", size = 19, bold = true })
    self:text(M + dp(56), y, period_label, 13, { bold = true, align = "center", boxw = cw - dp(112), boxh = dp(32) })
    self:button(M + cw - dp(52), y, dp(52), dp(32), "›", function()
        self.recap_period_keys[mode] = next_key
        self.page = 1
        self:refresh("partial")
    end, { style = can_next and "outline" or "disabled", size = 19, bold = true })
    y = y + dp(38)

    local section = self.recap_section or "insights"
    local section_gap = dp(6)
    local section_w = (cw - section_gap) / 2
    self:button(M, y, section_w, dp(32), self:t("recap_view_insights"), function()
        self.recap_section = "insights"; self.page = 1; self:refresh("partial")
    end, { style = section == "insights" and "solid" or "outline", size = 12, bold = true })
    self:button(M + section_w + section_gap, y, section_w, dp(32), self:t("recap_view_books"), function()
        self.recap_section = "books"; self.page = 1; self:refresh("partial")
    end, { style = section == "books" and "solid" or "outline", size = 12, bold = true })
    y = y + dp(32) + dp(7)

    local rec
    if mode == "week" then
        local week = { key = key, start_date = key, end_date = Core.addDateDays(key, 6) }
        local record = st.weekly and st.weekly.weeks and st.weekly.weeks[key]
        local report = Core.computeWeeklyReport(st, week, record)
        rec = {
            mode = "week", period = period_label, total_pages = report.pages or 0,
            total_seconds = report.seconds or 0, total_exp = report.total_exp or 0,
            book_count = report.book_count or report.books_count or #report.books,
            books = report.books or {}, defeated_count = report.defeated_count or report.bosses or 0,
            achievement_count = report.achievement_count or 0, best_slot = nil,
        }
    else
        rec = Core.computeRecap(st, mode, key)
    end

    if section == "insights" then
        local comparison = Core.computePeriodComparison(st, mode, key)
        local trend = Core.computePeriodTrend(st, mode, key)
        local sessions = Core.computePeriodSessionStats(st, mode, key)
        local consistency = Core.computePeriodConsistency(st, mode, key)
        local summary_h = dp(90)
        self:frame(M, y, cw, summary_h, dp(12), 1)
        local heading_key = mode == "week" and "recap_card_week" or (mode == "year" and "recap_card_year" or "recap_card_month")
        self:text(M + dp(10), y + dp(6), self:t(heading_key, rec.period), 12,
            { bold = true, maxw = cw - dp(20) })
        local metric_y = y + dp(27)
        local metric_w = (cw - dp(26)) / 2
        self:text(M + dp(10), metric_y, self:t("stat_pages") .. ": " .. Core.fmtNum(rec.total_pages), 12,
            { bold = true, maxw = metric_w })
        self:text(M + dp(10) + metric_w, metric_y, self:t("recap_total_hours") .. ": " .. Core.fmtTimeShort(rec.total_seconds, lang), 12,
            { bold = true, maxw = metric_w })
        self:text(M + dp(10), metric_y + dp(20), self:t("analytics_avg_speed") .. ": " .. string.format("%.1f %s", sessions.speed, self:t("sessions_pages_per_hour")), 10,
            { c = "d", maxw = metric_w })
        self:text(M + dp(10) + metric_w, metric_y + dp(20), self:t("analytics_avg_session") .. ": " .. Core.fmtTimeShort(sessions.average_seconds, lang), 10,
            { c = "d", maxw = metric_w })
        self:text(M + dp(10), metric_y + dp(40), self:t("recap_exp_total", Core.fmtNum(rec.total_exp)), 10,
            { c = "d", maxw = metric_w })
        y = y + summary_h + dp(6)

        local compare_h = dp(69)
        self:frame(M, y, cw, compare_h, dp(12), 1)
        self:text(M + dp(10), y + dp(5), self:t("analytics_compare_title"), 11, { bold = true })
        local previous_label = mode == "week" and self:t("analytics_previous_week")
            or (mode == "year" and self:t("analytics_previous_year") or self:t("analytics_previous_month"))
        self:text(M + dp(10), y + dp(20), previous_label, 10, { c = "d" })
        if comparison.previous and comparison.previous_has_data then
            local direction_key = (comparison.pages_delta or 0) > 0 and "analytics_trend_more"
                or ((comparison.pages_delta or 0) < 0 and "analytics_trend_less" or "analytics_trend_same")
            self:text(M + cw - dp(190), y + dp(5), self:t(direction_key), 9,
                { c = "d", align = "right", boxw = dp(180), maxw = dp(180) })
            local function deltaText(delta, percent, time_value)
                delta = tonumber(delta) or 0
                local absolute = math.abs(delta)
                local value = time_value and Core.fmtTimeShort(absolute, lang) or Core.fmtNum(absolute)
                if delta < 0 then value = "−" .. value elseif delta > 0 then value = "+" .. value else value = "±" .. value end
                if percent ~= nil then value = value .. string.format(" (%.0f%%)", math.abs(percent)) end
                return value
            end
            local colw = (cw - dp(24)) / 3
            local values = {
                { self:t("analytics_pages_delta"), deltaText(comparison.pages_delta, comparison.pages_percent, false) },
                { self:t("analytics_time_delta"), deltaText(comparison.seconds_delta, comparison.seconds_percent, true) },
                { self:t("analytics_exp_delta"), deltaText(comparison.exp_delta, comparison.exp_percent, false) },
            }
            for i, item in ipairs(values) do
                local x = M + dp(10) + (i - 1) * colw
                self:text(x, y + dp(40), item[1], 9, { c = "d", maxw = colw - dp(4) })
                self:text(x, y + dp(51), item[2], 10, { bold = true, maxw = colw - dp(4) })
            end
        else
            self:text(M + dp(10), y + dp(43), self:t("analytics_no_previous"), 9, { c = "d", maxw = cw - dp(20) })
        end
        y = y + compare_h + dp(6)

        local footer_h = dp(40)
        local footer_y = self.H - M - footer_h
        local available_chart_h = footer_y - y - dp(4) - dp(50)
        local chart_h = clamp(available_chart_h, dp(98), dp(220))
        self:frame(M, y, cw, chart_h, dp(12), 1)
        self:text(M + dp(10), y + dp(5), self:t("analytics_trend_title"), 12, { bold = true })
        local trend_key = mode == "week" and "analytics_trend_weekly"
            or (mode == "year" and "analytics_trend_monthly" or "analytics_trend_daily")
        self:text(M + dp(10), y + dp(22), self:t(trend_key), 9,
            { c = "d", maxw = cw - dp(145) })
        local direction_key = trend.direction == "up" and "analytics_direction_up"
            or (trend.direction == "down" and "analytics_direction_down" or "analytics_direction_stable")
        local direction_label = self:t(direction_key)
        if trend.change_percent ~= nil then
            direction_label = direction_label .. " " .. string.format("%+.0f%%", trend.change_percent)
        end
        self:text(M + cw - dp(132), y + dp(22), direction_label, 9,
            { c = "d", bold = true, align = "right", boxw = dp(120), maxw = dp(120) })
        local chart_left = M + dp(12)
        local chart_top = y + dp(40)
        local baseline = y + chart_h - dp(21)
        local chart_width = cw - dp(24)
        local chart_height = math.max(dp(12), baseline - chart_top)
        local maximum = 0
        for _, point in ipairs(trend) do maximum = math.max(maximum, tonumber(point.value) or 0) end
        if maximum <= 0 then
            self:para(chart_left, chart_top + dp(7), chart_width, self:t("analytics_no_trend"), 10, { align = "center", c = "d" })
        else
            self:fill(chart_left, baseline, chart_width, dp(1), "m")
            local n = #trend
            local step = chart_width / math.max(1, n - 1)
            local points = {}
            for i, point in ipairs(trend) do
                local value = math.max(0, tonumber(point.value) or 0)
                local x = chart_left + (i - 1) * step
                local yy = baseline - (chart_height * value / maximum)
                points[i] = { x = x, y = yy, value = value, key = point.key }
            end
            -- Catmull-Rom interpolation gives the calm, smooth profile shown
            -- in the reference statistics screen without using image assets.
            for i = 1, #points - 1 do
                local p0 = points[math.max(1, i - 1)]
                local p1, p2 = points[i], points[i + 1]
                local p3 = points[math.min(#points, i + 2)]
                local prev_x, prev_y = p1.x, p1.y
                for sample = 1, 4 do
                    local t = sample / 4
                    local t2, t3 = t * t, t * t * t
                    local x = 0.5 * ((2 * p1.x) + (-p0.x + p2.x) * t
                        + (2 * p0.x - 5 * p1.x + 4 * p2.x - p3.x) * t2
                        + (-p0.x + 3 * p1.x - 3 * p2.x + p3.x) * t3)
                    local yy = 0.5 * ((2 * p1.y) + (-p0.y + p2.y) * t
                        + (2 * p0.y - 5 * p1.y + 4 * p2.y - p3.y) * t2
                        + (-p0.y + 3 * p1.y - 3 * p2.y + p3.y) * t3)
                    yy = clamp(yy, chart_top + dp(1), baseline)
                    self:line(prev_x, prev_y, x, yy, dp(2), "k")
                    prev_x, prev_y = x, yy
                end
            end
            local point_r = mode == "month" and dp(1) or dp(2)
            for i, point in ipairs(points) do
                self:circle(point.x, point.y, point_r, "k")
            end
            local weekdays = I18N.calendarWeekdays(lang) -- Sunday first.
            for i, point in ipairs(trend) do
                local show_label = mode == "week" or mode == "year" or i == 1 or i == #trend or i % 5 == 0
                if show_label then
                    local label = point.label
                    if mode == "week" then
                        local ymd = tostring(point.key):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
                        if ymd then
                            local yy, mm, dd = tostring(point.key):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
                            local ts = os.time({ year = tonumber(yy), month = tonumber(mm), day = tonumber(dd), hour = 12 })
                            local wday = os.date("*t", ts).wday
                            label = weekdays[wday] or label
                        end
                    end
                    local x = chart_left + (i - 1) * step
                    local label_w = mode == "week" and (chart_width / 7) or math.max(dp(12), step)
                    local label_x = x - label_w / 2
                    if i == 1 then label_x = chart_left end
                    if i == #trend then label_x = chart_left + chart_width - label_w end
                    self:text(label_x, baseline + dp(2), label, 8,
                        { c = "d", maxw = label_w, align = "center", boxw = label_w })
                end
            end
        end
        y = y + chart_h + dp(6)

        local consistency_h = clamp(footer_y - y - dp(3), dp(45), dp(70))
        self:frame(M, y, cw, consistency_h, dp(12), 1)
        self:text(M + dp(10), y + dp(5), self:t("analytics_consistency"), 11, { bold = true })
        self:text(M + dp(10), y + dp(22), self:t("analytics_active_days_fmt", consistency.active_days, consistency.possible_days), 10, { c = "d" })
        self:text(M + dp(10), y + dp(36), self:t("analytics_goal_rate_fmt", math.floor(consistency.goal_percent + 0.5)), 9, { c = "d" })
        self:bar(M + cw - dp(77), y + dp(24), dp(65), dp(9), consistency.active_percent / 100)
        self:button(M, footer_y, cw, footer_h, self:t("recap_snap_short"), function()
            triggerKOReaderScreenshot("ReadQuest_Analytics", lang)
        end, { style = "solid", size = 13, bold = true })
        self.npages = 1
        self.page = 1
        return
    end

    -- The existing newspaper-style multi-book list is reused for all periods.
    local lv = Core.levelInfo(st.exp)
    local rank_name = Core.titleOf(lv, lang)
    local rank_icon = Core.titleIcon(lv)
    local summary_h = dp(90)
    self:frame(M, y, cw, summary_h, dp(14), 2)
    self:icon(M + dp(12), y + dp(9), dp(30), rank_icon)
    local heading_key = mode == "week" and "recap_card_week" or (mode == "year" and "recap_card_year" or "recap_card_month")
    self:text(M + dp(50), y + dp(7), self:t(heading_key, rec.period), 15,
        { bold = true, maxw = cw - dp(190) })
    self:text(M + cw - dp(132), y + dp(10), self:t("level_fmt", lv) .. " • " .. rank_name, 11,
        { align = "right", boxw = dp(118), c = "d", maxw = dp(118) })
    local metrics_y = y + dp(42)
    local col_w = (cw - dp(30)) / 2
    local metric_rows = {
        { icon = "book", label = self:t("stat_pages"), value = Core.fmtNum(rec.total_pages) },
        { icon = "clock", label = self:t("recap_total_hours"), value = Core.fmtTimeShort(rec.total_seconds, lang) },
        { icon = "ach_dawn", label = self:t("recap_best_slot"), value = rec.best_slot or self:t("recap_none") },
        { icon = "chest", label = self:t("recap_trophies"), value = self:t("recap_trophies_val", rec.defeated_count or 0, rec.achievement_count or 0) },
    }
    for i, metric in ipairs(metric_rows) do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local mx = M + dp(12) + col * col_w
        local my = metrics_y + row * dp(23)
        self:icon(mx, my + dp(1), dp(16), metric.icon)
        self:text(mx + dp(21), my, metric.label .. ": " .. metric.value, 10,
            { maxw = col_w - dp(24), bold = true })
    end
    y = y + summary_h + dp(7)

    local footer_h = dp(46)
    local footer_y = self.H - M - footer_h
    local list_title_y = y
    local list_area_y = list_title_y + dp(22)
    local list_bottom = footer_y - dp(6)
    local available_h = math.max(dp(72), list_bottom - list_area_y)
    local gap = dp(7)
    local min_row_h = dp(82)
    local per = math.max(1, math.floor((available_h + gap) / (min_row_h + gap)))
    if #rec.books > 0 then per = math.min(per, #rec.books) else per = 1 end
    self.npages = math.max(1, math.ceil(#rec.books / per))
    self.page = clamp(self.page, 1, self.npages)
    local row_h = math.max(dp(82), math.floor((available_h - (per - 1) * gap) / per))
    self:text(M + dp(2), list_title_y, self:t("recap_books_title", rec.book_count or #rec.books, self.page, self.npages), 13,
        { bold = true, maxw = cw - dp(4) })
    if #rec.books == 0 then
        self:icon((W - dp(58)) / 2, list_area_y + dp(30), dp(58), "book", "m")
        self:para(M + dp(18), list_area_y + dp(100), cw - dp(36), self:t("recap_empty_books"), 14,
            { align = "center", c = "d" })
    else
        local first = (self.page - 1) * per + 1
        local last = math.min(#rec.books, first + per - 1)
        for idx = first, last do
            local book = rec.books[idx]
            local row_index = idx - first
            local ry = list_area_y + row_index * (row_h + gap)
            self:frame(M, ry, cw, row_h, dp(12), 1)
            local isz = math.min(dp(34), row_h - dp(14))
            self:icon(M + dp(10), ry + dp(8), isz, "monster" .. Core.bossVariant(book.title))
            local tx = M + dp(10) + isz + dp(12)
            local text_w = cw - isz - dp(42)
            local status = book.defeated and self:t("recap_book_won") or self:t("recap_book_active")
            self:text(tx, ry + dp(7), Core.shorten(book.title, 40), 14,
                { bold = true, maxw = text_w })
            local stats = self:t("recap_book_stats", Core.fmtNum(book.pages),
                Core.fmtTimeShort(book.seconds, lang), Core.fmtNum(book.exp))
            self:text(tx, ry + dp(28), stats, 10, { maxw = text_w, c = "d" })
            local slot = book.best_slot or self:t("recap_none")
            self:text(tx, ry + dp(47), self:t("recap_book_slot", slot), 10,
                { maxw = text_w, c = "d" })
            self:text(tx, ry + dp(65), status, 10, { maxw = text_w, bold = true })
        end
    end
    local button_gap = dp(6)
    local small_w = dp(66)
    local shot_w = cw - 2 * small_w - 2 * button_gap
    self:button(M, footer_y, small_w, footer_h, "‹", function() self:prevPage() end,
        { style = self.page > 1 and "outline" or "disabled", size = 22, bold = true })
    self:button(M + small_w + button_gap, footer_y, shot_w, footer_h, self:t("recap_snap_short"), function()
        triggerKOReaderScreenshot("ReadQuest_Recap", lang)
    end, { style = "solid", bold = true, size = 13 })
    self:button(M + small_w + button_gap + shot_w + button_gap, footer_y, small_w, footer_h, "›", function()
        self:nextPage()
    end, { style = self.page < self.npages and "outline" or "disabled", size = 22, bold = true })
end

-- --- Reading Plan & TBR ---------------------------------------------------
function Hub:build_plans()
    local P, st, W, M = self.plugin, self.plugin.state, self.W, self.M
    local rp = P:getReadingPlanState()
    local cw = W - 2 * M
    self:header(self:t("plans_title"), true)
    local y = self.hh + M
    local active, overdue, tbr_count, completed = {}, 0, 0, 0
    for key, plan in pairs(rp.plans or {}) do
        if plan.status == "active" then
            local metrics = Core.computePlanMetrics(st, plan, plan.current_page, plan.total_pages)
            active[#active + 1] = { key = key, plan = plan, metrics = metrics }
            if metrics and metrics.status == "overdue" then overdue = overdue + 1 end
        elseif plan.status == "completed" then completed = completed + 1 end
    end
    for _ in pairs(rp.tbr or {}) do tbr_count = tbr_count + 1 end
    table.sort(active, function(a, b)
        local da, db = tostring(a.plan.deadline), tostring(b.plan.deadline)
        if da ~= db then return da < db end
        return tostring(a.plan.title):lower() < tostring(b.plan.title):lower()
    end)
    local summary_h = dp(62)
    self:frame(M, y, cw, summary_h, dp(12), 1)
    local colw = cw / 3
    local summary = {
        { tostring(#active), self:t("plans_active_count") },
        { tostring(overdue), self:t("plans_overdue_count") },
        { tostring(tbr_count), self:t("plans_tbr_count") },
    }
    for i, item in ipairs(summary) do
        local x = M + (i - 1) * colw
        self:text(x, y + dp(7), item[1], 20, { bold = true, align = "center", boxw = colw })
        self:text(x, y + dp(34), item[2], 10, { c = "d", align = "center", boxw = colw })
        if i > 1 then self:fill(x, y + dp(10), 1, summary_h - dp(20), "m") end
    end
    y = y + summary_h + dp(8)
    local tab_w = (cw - dp(6)) / 2
    self:button(M, y, tab_w, dp(42), self:t("plans_tab_active"), function()
        self.plans_tab = 1; self.page = 1; self:refresh("ui")
    end, { style = self.plans_tab == 1 and "solid" or "outline", size = 14 })
    self:button(M + tab_w + dp(6), y, tab_w, dp(42), self:t("plans_tab_tbr"), function()
        self.plans_tab = 2; self.page = 1; self:refresh("ui")
    end, { style = self.plans_tab == 2 and "solid" or "outline", size = 14 })
    y = y + dp(52)

    local footer_h, footer_y = dp(48), self.H - M - dp(48)
    local add_h = dp(44)
    local add_y = footer_y - add_h - dp(7)
    local entries = {}
    if self.plans_tab == 1 then
        for _, item in ipairs(active) do entries[#entries + 1] = item end
    else
        for key, item in pairs(rp.tbr or {}) do entries[#entries + 1] = { key = key, plan = item, metrics = nil } end
        table.sort(entries, function(a, b)
            if a.plan.added_date ~= b.plan.added_date then return tostring(a.plan.added_date) > tostring(b.plan.added_date) end
            return tostring(a.plan.title):lower() < tostring(b.plan.title):lower()
        end)
    end
    local row_h, gap = dp(82), dp(6)
    local available = math.max(dp(72), add_y - y - dp(5))
    local per = math.max(1, math.floor((available + gap) / (row_h + gap)))
    self.npages = math.max(1, math.ceil(#entries / per))
    self.page = clamp(self.page, 1, self.npages)
    local first = (self.page - 1) * per + 1
    local last = math.min(#entries, first + per - 1)
    if #entries == 0 then
        self:icon((W - dp(54)) / 2, y + dp(30), dp(54), "book", "m")
        self:para(M + dp(16), y + dp(94), cw - dp(32), self.plans_tab == 1 and self:t("plans_empty") or self:t("plans_empty_tbr"), 14,
            { align = "center", c = "d" })
    else
        for i = first, last do
            local entry = entries[i]
            local ry = y + (i - first) * (row_h + gap)
            self:frame(M, ry, cw, row_h, dp(12), 1)
            self:icon(M + dp(10), ry + dp(12), dp(36), self.plans_tab == 1 and "calendar" or "book")
            local tx = M + dp(56)
            local tw = cw - dp(68)
            self:text(tx, ry + dp(7), Core.shorten(entry.plan.title, 42), 15, { bold = true, maxw = tw })
            if self.plans_tab == 1 then
                local metrics = entry.metrics or {}
                local status = metrics.status == "overdue" and self:t("plans_overdue")
                    or self:t("plans_deadline_fmt", Core.shortDate(entry.plan.deadline))
                self:text(tx, ry + dp(29), status, 11, { c = metrics.status == "overdue" and "k" or "d", maxw = tw })
                local prog = metrics.total_pages > 0 and metrics.progress or 0
                self:bar(tx, ry + dp(52), tw, dp(9), prog)
                local need = metrics.pages_per_day_needed and self:t("plans_daily_target_fmt", metrics.pages_per_day_needed) or self:t("plans_pages_unknown")
                self:text(tx, ry + dp(64), need, 10, { c = "d", maxw = tw })
                self:hit(M, ry, cw, row_h, function() self.selected_plan_key = entry.key; self:go("plan_detail") end)
            else
                self:text(tx, ry + dp(31), entry.plan.author ~= "" and entry.plan.author or self:t("plans_added_fmt", Core.shortDate(entry.plan.added_date)), 11,
                    { c = "d", maxw = tw })
                self:text(tx, ry + dp(52), entry.plan.total_pages > 0 and self:t("plans_total_pages_fmt", entry.plan.total_pages) or self:t("plans_pages_unknown"), 10, { c = "d", maxw = tw })
                self:hit(M, ry, cw, row_h, function() self.selected_plan_key = entry.key; self:go("tbr_detail") end)
            end
        end
    end
    self:button(M, add_y, cw, add_h, self:t("plans_add_current"), function()
        local ok, err = P:addCurrentBookToTBR()
        if ok then
            self.plans_tab = 2
            self.page = 1
        else
            self:bcNotify(tostring(err))
        end
        self:refresh("ui")
    end, { size = 13, style = (P.ui and P.ui.document) and "outline" or "disabled" })
    self:button(M, footer_y, dp(86), footer_h, "‹", function() self:prevPage() end,
        { style = self.page > 1 and "outline" or "disabled", size = 22 })
    self:button(M + dp(92), footer_y, cw - dp(184), footer_h, self:t("plans_add_tracked"), function()
        self:go("plan_add")
    end, { size = 12, bold = true })
    self:button(M + cw - dp(86), footer_y, dp(86), footer_h, "›", function() self:nextPage() end,
        { style = self.page < self.npages and "outline" or "disabled", size = 22 })
end

function Hub:build_plan_add()
    local P, st, W, M = self.plugin, self.plugin.state, self.W, self.M
    local rp = P:getReadingPlanState()
    self:header(self:t("plans_add_tracked"), true)
    local collection = type(P.getBookCollectionState) == "function" and P:getBookCollectionState() or (st.book_collection or {})
    if type(collection.books) ~= "table" or not next(collection.books) then
        if type(P.scanBookCollection) == "function" then pcall(P.scanBookCollection, P, false) end
        collection = type(P.getBookCollectionState) == "function" and P:getBookCollectionState() or (st.book_collection or {})
    end
    local candidates = {}
    for key, book in pairs(collection.books or {}) do
        local plan = rp.plans and rp.plans[key]
        if type(key) == "string" and key ~= "" and type(book) == "table"
            and not (rp.tbr and rp.tbr[key]) and not (plan and plan.status == "active") then
            candidates[#candidates + 1] = {
                key = key,
                book = {
                    title = tostring(book.title or key:match("([^/]+)$") or key),
                    total_pages = tonumber(book.pages) or 0,
                },
            }
        end
    end
    table.sort(candidates, function(a, b) return tostring(a.book.title):lower() < tostring(b.book.title):lower() end)
    local y, cw = self.hh + M, W - 2 * M
    if #candidates == 0 then
        self:para(M + dp(12), y + dp(30), cw - dp(24), self:t("plans_no_tracked"), 15, { align = "center", c = "d" })
        return
    end
    local row_h, gap = dp(68), dp(6)
    local footer_h = dp(46)
    local available = self.H - M - footer_h - y
    local per = math.max(1, math.floor((available + gap) / (row_h + gap)))
    self.npages = math.max(1, math.ceil(#candidates / per))
    self.page = clamp(self.page, 1, self.npages)
    local first, last = (self.page - 1) * per + 1, math.min(#candidates, self.page * per)
    for i = first, last do
        local item = candidates[i]
        local ry = y + (i - first) * (row_h + gap)
        self:listRow(ry, row_h, {
            icon = "book", title = item.book.title,
            sub = self:t("plans_total_pages_fmt", item.book.total_pages or 0),
            right = "+",
        })
        self:hit(M, ry, cw, row_h, function()
            local ok, err = P:addTrackedBookToTBR(item.key)
            if not ok then
                self:bcNotify(tostring(err))
            else
                self.plans_tab = 2
            end
            self:go("plans", 1)
        end)
    end
    self:pager()
end

function Hub:build_tbr_detail()
    local P, W, M = self.plugin, self.W, self.M
    local rp = P:getReadingPlanState()
    local key = self.selected_plan_key
    local item = key and rp.tbr[key]
    self:header(self:t("plans_tbr_detail"), true)
    local cw, y = W - 2 * M, self.hh + M
    if not item then self:para(M, y, cw, self:t("plans_not_found"), 14); return end
    self:icon(M + dp(8), y + dp(8), dp(54), "book")
    self:text(M + dp(74), y + dp(5), Core.shorten(item.title, 40), 19, { bold = true, maxw = cw - dp(86) })
    self:text(M + dp(74), y + dp(34), item.author ~= "" and item.author or self:t("plans_unknown_author"), 13, { c = "d", maxw = cw - dp(86) })
    self:text(M + dp(74), y + dp(54), self:t("plans_added_fmt", Core.shortDate(item.added_date)), 11, { c = "d" })
    y = y + dp(92)
    self:frame(M, y, cw, dp(76), dp(12), 1)
    self:text(M + dp(12), y + dp(9), self:t("plans_total_pages_fmt", item.total_pages or 0), 15, { bold = true })
    self:para(M + dp(12), y + dp(35), cw - dp(24), self:t("plans_detail_hint"), 12, { c = "d" })
    y = y + dp(92)
    self:button(M, y, cw, dp(48), self:t("plans_create"), function()
        P:promptPlanDeadline(key)
    end, { style = "solid", bold = true })
    y = y + dp(58)
    self:button(M, y, cw, dp(44), self:t("plans_remove_tbr"), function()
        P:removeTBRBook(key); self:go("plans", 2)
    end)
end

function Hub:build_plan_detail()
    local P, W, M = self.plugin, self.W, self.M
    local st, rp = P.state, P:getReadingPlanState()
    local key = self.selected_plan_key
    local plan = key and rp.plans[key]
    self:header(self:t("plans_detail_title"), true)
    local cw, y = W - 2 * M, self.hh + M
    if not plan then self:para(M, y, cw, self:t("plans_not_found"), 14); return end
    local current = plan.current_page or plan.start_page or 1
    local total = plan.total_pages or 0
    if P.ui and P.ui.document and P.ui.document.file == key then
        current = P:curPage() or current
        total = P:totalPages() or total
    else
        current = math.max(current, Core.latestBookPage(st, key))
    end
    local metrics = Core.computePlanMetrics(st, plan, current, total)
    self:text(M, y, Core.shorten(plan.title, 46), 20, { bold = true, maxw = cw })
    y = y + dp(31)
    if plan.author ~= "" then self:text(M, y, plan.author, 13, { c = "d", maxw = cw }); y = y + dp(22) end
    local stat_h = dp(122)
    self:frame(M, y, cw, stat_h, dp(14), 1)
    self:text(M + dp(12), y + dp(8), self:t("plans_page_progress_fmt", current, total > 0 and total or "?"), 14, { bold = true })
    self:bar(M + dp(12), y + dp(32), cw - dp(24), dp(11), metrics.progress)
    self:text(M + dp(12), y + dp(49), self:t("plans_plan_progress_fmt", math.floor(metrics.progress * 100 + 0.5)), 11, { c = "d" })
    self:text(M + dp(12), y + dp(70), self:t("plans_remaining_fmt", metrics.remaining_pages), 12, { c = "d" })
    self:text(M + dp(12), y + dp(94), self:t("plans_deadline_fmt", Core.shortDate(plan.deadline)), 12, { bold = true })
    y = y + stat_h + dp(10)
    local days_text
    if metrics.days_to_deadline and metrics.days_to_deadline < 0 then
        days_text = self:t("plans_overdue_days_fmt", math.abs(metrics.days_to_deadline))
    elseif metrics.days_to_deadline == 0 then
        days_text = self:t("plans_due_today")
    else
        days_text = self:t("plans_days_left_fmt", metrics.days_to_deadline or 0)
    end
    self:text(M, y, days_text, 14, { bold = true, c = metrics.status == "overdue" and "k" or "d" })
    y = y + dp(25)
    if metrics.pages_per_day_needed then
        self:text(M, y, self:t("plans_daily_target_fmt", metrics.pages_per_day_needed), 14, { bold = true })
    else
        self:text(M, y, self:t("plans_pages_unknown"), 13, { c = "d" })
    end
    y = y + dp(25)
    if metrics.pace_confident and metrics.predicted_finish then
        self:text(M, y, self:t("plans_predicted_fmt", Core.shortDate(metrics.predicted_finish)), 13, { c = "d" })
    else
        self:text(M, y, self:t("plans_need_more_data"), 12, { c = "d" })
    end
    y = y + dp(36)
    self:button(M, y, cw, dp(44), self:t("plans_change_deadline"), function() P:promptPlanDeadline(key) end)
    y = y + dp(52)
    self:button(M, y, cw, dp(44), self:t("plans_move_tbr"), function()
        P:cancelReadingPlan(key, true); self:go("plans", 2)
    end)
    y = y + dp(52)
    self:button(M, y, cw, dp(44), self:t("plans_mark_complete"), function()
        P:completeReadingPlan(key); P:save(); self:go("plans", 1)
    end, { style = "solid" })
end

-- --- cài đặt --------------------------------------------------------------
function Hub:build_quick_controls_settings()
    local W, H, M = self.W, self.H, self.M
    self.back_screen = "settings"
    self:header(self:bcText("Quick controls", "Điều khiển nhanh"), true)
    local chosen = self:getQuickControls()
    local cw = W - 2 * M
    local compact = H < dp(760)
    local y = self.hh + dp(7)
    local add_w, add_h = dp(124), compact and dp(34) or dp(38)
    local description_h = self:para(M, y, cw - add_w - dp(9),
        self:bcText("Choose buttons for the reader panel. Add one top-level link from any active KOReader plugin.",
            "Chọn nút cho bảng điều khiển khi đọc. Có thể thêm liên kết cấp đầu từ bất kỳ plugin KOReader đang hoạt động."),
        11, { c = "d" })
    local add_x = M + cw - add_w
    self:button(add_x, y, add_w, add_h, self:bcText("+ Plugin", "+ Plugin"), nil,
        { size = compact and 11 or 12, bold = true })
    self:hit(add_x, y, add_w, add_h, function() self:bcPopup("quick_plugin") end)
    y = y + max(description_h, add_h) + dp(7)

    local settings = self.plugin and self.plugin.settings
    local function read_enabled(key)
        return settingEnabled(settings, key)
    end
    local function toggle_setting(key)
        if not settings then return end
        settings:saveSetting(key, not read_enabled(key))
        settings:flush()
        self:refresh("ui")
    end

    -- Independent label visibility for the circular tiles in both Quick
    -- Controls panels (Home overlay and the in-reader drawer).
    local show_control_labels = read_enabled("quick_controls_show_labels")
    local labels_row_h = dp(52)
    self:line(M, y + labels_row_h - dp(1), M + cw, y + labels_row_h - dp(1), 1, "m")
    self:text(M + dp(7), y + dp(3), self:bcText("Show quick control labels", "Hiển thị tên nút điều khiển"), 12,
        { bold = true, maxw = cw - dp(112) })
    self:text(M + dp(7), y + dp(27), self:bcText("Turn off to show larger icons only.", "Tắt để chỉ hiển thị biểu tượng lớn hơn."), 9,
        { c = "d", maxw = cw - dp(112) })
    local qc_toggle_w, qc_toggle_h = dp(58), dp(30)
    local qc_toggle_x = M + cw - qc_toggle_w - dp(8)
    local qc_toggle_y = y + (labels_row_h - qc_toggle_h) / 2
    if show_control_labels then
        self:round(qc_toggle_x, qc_toggle_y, qc_toggle_w, qc_toggle_h, qc_toggle_h / 2, "k")
        self:circle(qc_toggle_x + qc_toggle_w - qc_toggle_h / 2, qc_toggle_y + qc_toggle_h / 2,
            qc_toggle_h / 2 - dp(4), "w")
    else
        self:frame(qc_toggle_x, qc_toggle_y, qc_toggle_w, qc_toggle_h, qc_toggle_h / 2, 3, "w", "k")
        self:circle(qc_toggle_x + qc_toggle_h / 2, qc_toggle_y + qc_toggle_h / 2,
            qc_toggle_h / 2 - dp(7), "k")
    end
    self:hit(M, y, cw, labels_row_h, function() toggle_setting("quick_controls_show_labels") end)
    y = y + labels_row_h + dp(6)

    local toggle_gap = dp(6)
    local toggle_w = (cw - toggle_gap) / 2
    local toggle_h = dp(38)
    local slider_options = {
        { key = "quick_controls_show_brightness", label = self:bcText("Brightness slider", "Thanh độ sáng"), available = getFrontlightInfo() ~= nil },
        { key = "quick_controls_show_warmth", label = self:bcText("Warm light slider", "Thanh ánh sáng vàng"), available = getWarmthInfo() ~= nil },
    }
    for i, option in ipairs(slider_options) do
        local ox = M + (i - 1) * (toggle_w + toggle_gap)
        local enabled = read_enabled(option.key)
        local muted = not option.available
        self:line(ox, y + toggle_h - dp(1), ox + toggle_w, y + toggle_h - dp(1), 1, "m")
        self:text(ox + dp(7), y + dp(2), option.label, 10,
            { bold = true, maxw = toggle_w - dp(58), c = muted and "m" or "k" })
        local state_label = enabled and self:bcText("On", "Bật") or self:bcText("Off", "Tắt")
        self:button(ox + toggle_w - dp(48), y + dp(5), dp(42), dp(28), state_label,
            function() toggle_setting(option.key) end,
            { size = 9, style = enabled and (muted and "disabled" or "solid") or "outline" })
        if not muted then
            self:hit(ox, y, toggle_w, toggle_h, function() toggle_setting(option.key) end)
        end
    end
    y = y + toggle_h + dp(8)

    local selected = {}
    for _, item in ipairs(chosen) do selected[quickControlIdentity(item)] = true end
    local entries = {}
    for index, item in ipairs(chosen) do
        entries[#entries + 1] = {
            item = copyQuickControl(item), selected = true,
            chosen_index = index, identity = quickControlIdentity(item),
        }
    end
    for _, key in ipairs(QUICK_CONTROL_ORDER) do
        if not selected[quickControlIdentity(key)] then
            entries[#entries + 1] = { item = key, selected = false, identity = quickControlIdentity(key) }
        end
    end

    local row_h, gap = compact and dp(47) or dp(56), compact and dp(3) or dp(4)
    local done_h = compact and dp(34) or dp(38)
    local pager_h = dp(30)
    local available_h = max(row_h, H - y - M - done_h - dp(18) - pager_h)
    local per_page = max(1, floor((available_h + gap) / (row_h + gap)))
    local pages = max(1, math.ceil(#entries / per_page))
    self.quick_setting_page = clamp(self.quick_setting_page or 1, 1, pages)
    local page = self.quick_setting_page
    local first = (page - 1) * per_page + 1
    local last = min(#entries, first + per_page - 1)
    local list_y = y
    self.quick_reorder_rows = {}

    for i = first, last do
        local entry = entries[i]
        local item = entry.item
        local info = type(item) == "string" and QUICK_CONTROL_INFO[item] or nil
        local plugin_item = type(item) == "table"
        local label = info and self:bcText(info.label_en, info.label_vi)
            or (plugin_item and tostring(item.label or item.plugin or "Plugin") or tostring(item))
        local sub = plugin_item and (tostring(item.plugin or "") == "__koreader__"
            and "KOReader" or tostring(item.plugin or ""))
            or (info and self:bcText(info.sub_en, info.sub_vi) or "")
        local ry = list_y + (i - first) * (row_h + gap)
        self:line(M, ry + row_h - dp(1), M + cw, ry + row_h - dp(1), entry.selected and 2 or 1, "m")
        if entry.selected then
            self:text(M + dp(7), ry + dp(1), "≡", 19,
                { bold = true, align = "center", boxw = dp(24), boxh = row_h - dp(2), c = "d" })
        end
        local icon_name = info and info.icon or (plugin_item and Icons.has(item.icon) and item.icon or "book")
        self:icon(M + dp(34), ry + (row_h - dp(24)) / 2, dp(24), icon_name, entry.selected and nil or "m")
        self:text(M + dp(65), ry + dp(3), label, compact and 12 or 14,
            { bold = true, maxw = cw - dp(plugin_item and 165 or 125) })
        if sub ~= "" then
            self:text(M + dp(65), ry + (compact and dp(25) or dp(30)), sub, compact and 9 or 10,
                { c = "d", maxw = cw - dp(125) })
        end
        local bx, bw = M + cw - dp(38), dp(30)
        local edit_x = M + cw - dp(76)
        local icon_edit_x = M + cw - dp(114)
        self:button(bx, ry + (row_h - dp(30)) / 2, bw, dp(30), entry.selected and "×" or "+",
            nil, { size = entry.selected and 18 or 16, bold = true,
                style = entry.selected and "outline" or "solid" })
        if entry.selected and plugin_item then
            self:button(icon_edit_x, ry + (row_h - dp(30)) / 2, bw, dp(30), "✎", function()
                self:bcEditQuickControlIcon(item)
            end, { size = 14, style = "outline" })
            self:button(edit_x, ry + (row_h - dp(30)) / 2, bw, dp(30), "Aa", function()
                self:bcEditQuickControlName(item)
            end, { size = 9, style = "outline" })
        end
        if entry.selected then
            local chosen_index = entry.chosen_index
            self.quick_reorder_rows[#self.quick_reorder_rows + 1] = {
                identity = entry.identity, chosen_index = chosen_index,
                x = M, y = ry, w = cw - dp(plugin_item and 80 or 42), h = row_h,
            }
            self:hit(bx, ry, bw, row_h, function()
                local next_list = {}
                for j, current in ipairs(chosen) do
                    if j ~= chosen_index then next_list[#next_list + 1] = copyQuickControl(current) end
                end
                if #next_list == 0 then
                    self:bcNotify(self:bcText("Keep at least one Quick control.", "Cần giữ lại ít nhất một nút Điều khiển nhanh."))
                    return
                end
                self:saveQuickControls(next_list)
                self:refresh("ui")
            end)
        else
            self:hit(M, ry, cw, row_h, function()
                local next_list = {}
                for j, current in ipairs(chosen) do next_list[j] = copyQuickControl(current) end
                next_list[#next_list + 1] = item
                self:saveQuickControls(next_list)
                self:refresh("ui")
            end)
            self:hit(bx, ry, bw, row_h, function()
                local next_list = {}
                for j, current in ipairs(chosen) do next_list[j] = copyQuickControl(current) end
                next_list[#next_list + 1] = item
                self:saveQuickControls(next_list)
                self:refresh("ui")
            end)
        end
    end

    if pages > 1 then
        local pager_y = min(H - M - done_h - dp(34), list_y + per_page * (row_h + gap))
        self:button(M, pager_y, dp(42), dp(28), "‹", function()
            self.quick_setting_page = max(1, page - 1); self:refresh("ui")
        end, { size = 16, style = page > 1 and "outline" or "disabled" })
        self:text(M + dp(48), pager_y, page .. "/" .. pages, 10,
            { boxw = dp(55), boxh = dp(28), align = "center", c = "d" })
        self:button(M + dp(108), pager_y, dp(42), dp(28), "›", function()
            self.quick_setting_page = min(pages, page + 1); self:refresh("ui")
        end, { size = 16, style = page < pages and "outline" or "disabled" })
    end

    local footer_y = H - M - done_h
    self:text(M, footer_y, string.format(self:bcText("%d shortcuts selected", "Đang chọn %d nút"), #chosen), 10,
        { c = "d", boxh = done_h })
    self:button(W - M - dp(112), footer_y, dp(112), done_h, self:bcText("Done", "Xong"), function()
        self:go("settings")
    end, { size = compact and 12 or 13, bold = true, style = "solid" })
end

function Hub:updateQuickReorderTarget(pos)
    local drag = self.quick_reorder_drag
    if not drag or not pos then return false end
    local target_before = nil
    local last_index = drag.source_index
    for _, row in ipairs(self.quick_reorder_rows or {}) do
        last_index = max(last_index, row.chosen_index)
        if row.chosen_index ~= drag.source_index and pos.y < row.y + row.h / 2 then
            target_before = row.chosen_index
            break
        end
    end
    drag.target_before = target_before or (last_index + 1)
    return true
end

function Hub:onHoldQuickReorder(_, ges)
    local pos = ges and ges.pos
    if not pos then return false end
    if self.screen == "quick_controls_settings" then
        for _, row in ipairs(self.quick_reorder_rows or {}) do
            if pos.x >= row.x and pos.x <= row.x + row.w
                and pos.y >= row.y and pos.y <= row.y + row.h then
                self.quick_reorder_drag = {
                    identity = row.identity, source_index = row.chosen_index,
                    target_before = row.chosen_index,
                }
                return true
            end
        end
        return false
    end
    -- On the Home overlay, the same hold gesture starts a slider drag.
    return self:beginSliderDrag(pos)
end

function Hub:onHoldPanQuickReorder(_, ges)
    if self.quick_reorder_drag then return self:updateQuickReorderTarget(ges and ges.pos) end
    return Canvas.onPanScreen(self, nil, ges)
end

function Hub:onHoldReleaseQuickReorder(_, ges)
    if not self.quick_reorder_drag then return Canvas.onPanReleaseScreen(self, nil, ges) end
    if ges and ges.pos then self:updateQuickReorderTarget(ges.pos) end
    local drag = self.quick_reorder_drag
    self.quick_reorder_drag = nil
    local next_list, source_index = {}, nil
    for i, item in ipairs(self:getQuickControls()) do
        if quickControlIdentity(item) == drag.identity then source_index = i end
        next_list[i] = copyQuickControl(item)
    end
    if not source_index then return false end
    local moved = table.remove(next_list, source_index)
    local target = tonumber(drag.target_before) or source_index
    if target > source_index then target = target - 1 end
    target = clamp(target, 1, #next_list + 1)
    table.insert(next_list, target, moved)
    self:saveQuickControls(next_list)
    self:refresh("ui")
    return true
end

function Hub:onPanScreen(arg, ges)
    if self.quick_reorder_drag then
        self:updateQuickReorderTarget(ges and ges.pos)
        return true
    end
    return Canvas.onPanScreen(self, arg, ges)
end

function Hub:build_passport_source_settings()
    local P, W, H, M = self.plugin, self.W, self.H, self.M
    self.back_screen = "settings"
    self:header(self:bcText("Statistics data sources", "Nguồn dữ liệu thống kê"), true)
    local groups, total_formats = P:getReaderPassportSourceFormatOptions()
    local current_signature = P:getReaderPassportSourceSignature()
    if self.passport_source_draft_signature ~= current_signature then
        self.passport_source_draft_signature = current_signature
        self.passport_source_draft_all = current_signature == "all"
        self.passport_source_draft = {}
        if self.passport_source_draft_all then
            for _, group in ipairs(groups) do
                for _, ext in ipairs(group.formats) do self.passport_source_draft[ext] = true end
            end
        else
            for ext, enabled in pairs(P.state.reader_passport_source_formats or {}) do
                if enabled then self.passport_source_draft[ext] = true end
            end
        end
    end

    local draft = self.passport_source_draft or {}
    local selected_count = 0
    for _, group in ipairs(groups) do
        for _, ext in ipairs(group.formats) do
            if draft[ext] then selected_count = selected_count + 1 end
        end
    end
    local all_selected = self.passport_source_draft_all == true or selected_count >= total_formats
    local y = self.hh + dp(7)
    self:text(M + dp(4), y, self:bcText(
        "Choose which file types count toward Reader level, awards and reading timeline.",
        "Chọn loại tệp được tính vào cấp độ Độc giả, danh hiệu và dòng thời gian đọc."),
        11, { c = "d", maxw = W - 2 * M - dp(8), boxh = dp(36) })
    y = y + dp(40)

    local all_h = dp(38)
    self:button(M, y, W - 2 * M, all_h,
        self:bcText("All KOReader-supported formats", "Tất cả định dạng KOReader hỗ trợ"), function()
            self.passport_source_draft_all = true
            self.passport_source_draft = {}
            for _, group in ipairs(groups) do
                for _, ext in ipairs(group.formats) do self.passport_source_draft[ext] = true end
            end
            self:refresh("ui")
        end, { size = 13, bold = true, style = all_selected and "solid" or "outline" })
    y = y + all_h + dp(7)

    local page_descriptors = {}
    local per_group_page = 16 -- 2 columns x 8 rows: comfortable touch targets on e-ink.
    for group_index, group in ipairs(groups) do
        local page_count = math.max(1, math.ceil(#group.formats / per_group_page))
        for chunk = 1, page_count do
            page_descriptors[#page_descriptors + 1] = {
                group_index = group_index, group = group, chunk = chunk,
                first = (chunk - 1) * per_group_page + 1,
                last = math.min(#group.formats, chunk * per_group_page),
                page_count = page_count,
            }
        end
    end
    local page_total = math.max(1, #page_descriptors)
    self.passport_source_page = clamp(self.passport_source_page or 1, 1, page_total)
    local page = page_descriptors[self.passport_source_page] or page_descriptors[1]
    local compact = H < dp(760)
    local row_h = compact and dp(35) or dp(39)
    local col_gap = dp(7)
    local col_w = (W - 2 * M - col_gap) / 2
    local group_label = self:bcText(page.group.en, page.group.vi)
    if page.page_count > 1 then
        group_label = group_label .. " · " .. tostring(page.chunk) .. "/" .. tostring(page.page_count)
    end
    self:text(M + dp(3), y, group_label, 14, { bold = true, boxh = dp(25) })
    y = y + dp(27)

    local visible_count = page.last - page.first + 1
    local rows = math.ceil(visible_count / 2)
    local available_h = H - y - M - dp(78)
    local max_rows = math.max(1, math.floor(available_h / row_h))
    -- If a small screen has fewer rows than a category chunk, show a second
    -- compact sub-page rather than letting chips collide with footer controls.
    if rows > max_rows then
        local per_page_small = max_rows * 2
        local extra_chunks = math.ceil(#page.group.formats / per_page_small)
        local descriptors = {}
        for group_index, group in ipairs(groups) do
            local chunks = math.max(1, math.ceil(#group.formats / per_page_small))
            for chunk = 1, chunks do
                descriptors[#descriptors + 1] = {
                    group_index = group_index, group = group, chunk = chunk,
                    first = (chunk - 1) * per_page_small + 1,
                    last = math.min(#group.formats, chunk * per_page_small),
                    page_count = chunks,
                }
            end
        end
        if #descriptors > page_total then
            page_descriptors = descriptors
            page_total = #descriptors
            self.passport_source_page = clamp(self.passport_source_page or 1, 1, page_total)
            page = page_descriptors[self.passport_source_page]
            group_label = self:bcText(page.group.en, page.group.vi)
            if page.page_count > 1 then group_label = group_label .. " · " .. tostring(page.chunk) .. "/" .. tostring(page.page_count) end
            -- Repaint the category label in-place before drawing its format rows.
            self:fill(M, y - dp(27), W - 2 * M, dp(27), "w")
            self:text(M + dp(3), y - dp(27), group_label, 14, { bold = true, boxh = dp(25) })
            visible_count = page.last - page.first + 1
            rows = math.ceil(visible_count / 2)
        end
    end

    for offset = 0, rows - 1 do
        local yy = y + offset * row_h
        for col = 0, 1 do
            local index = page.first + offset * 2 + col
            local ext = page.group.formats[index]
            if ext and index <= page.last then
                local xx = M + col * (col_w + col_gap)
                local active = self.passport_source_draft_all or draft[ext] == true
                local label = "." .. ext:upper()
                self:button(xx, yy, col_w, row_h - dp(3), label, function()
                    if self.passport_source_draft_all then
                        self.passport_source_draft_all = false
                        self.passport_source_draft = {}
                        for _, group in ipairs(groups) do
                            for _, format in ipairs(group.formats) do self.passport_source_draft[format] = true end
                        end
                    end
                    local next_draft = self.passport_source_draft
                    local was_selected = next_draft[ext] == true
                    if was_selected and selected_count <= 1 then
                        self:bcNotify(self:bcText("Select at least one format.", "Hãy giữ lại ít nhất một định dạng."))
                        return
                    end
                    next_draft[ext] = not was_selected
                    local count = 0
                    for _, group in ipairs(groups) do
                        for _, format in ipairs(group.formats) do
                            if next_draft[format] then count = count + 1 end
                        end
                    end
                    if count >= total_formats then
                        self.passport_source_draft_all = true
                    else
                        self.passport_source_draft_all = false
                    end
                    self:refresh("ui")
                end, { size = compact and 12 or 13, bold = true,
                    style = active and "solid" or "outline" })
            end
        end
    end

    local footer_h = dp(38)
    local done_y = H - M - footer_h
    if page_total > 1 then
        local pager_y = done_y - dp(35)
        self:button(M, pager_y, dp(72), dp(29), self:bcText("Prev", "Trước"), function()
            self.passport_source_page = max(1, self.passport_source_page - 1); self:refresh("ui")
        end, { size = 11, style = self.passport_source_page > 1 and "outline" or "disabled" })
        self:text(M + dp(76), pager_y, tostring(self.passport_source_page) .. " / " .. tostring(page_total), 11,
            { align = "center", boxw = W - 2 * M - dp(152), boxh = dp(29), c = "d" })
        self:button(W - M - dp(72), pager_y, dp(72), dp(29), self:bcText("Next", "Sau"), function()
            self.passport_source_page = min(page_total, self.passport_source_page + 1); self:refresh("ui")
        end, { size = 11, style = self.passport_source_page < page_total and "outline" or "disabled" })
    end
    local summary = all_selected and self:bcText("All formats selected", "Đang chọn tất cả định dạng")
        or string.format(self:bcText("%d of %d formats selected", "Đang chọn %d/%d định dạng"), selected_count, total_formats)
    self:text(M + dp(3), done_y - dp(2), summary, 10, { c = "d", boxh = footer_h, maxw = W - 2 * M - dp(132) })
    self:button(W - M - dp(112), done_y, dp(112), footer_h, self:bcText("Done", "Xong"), function()
        local chosen = nil
        if not self.passport_source_draft_all then chosen = self.passport_source_draft end
        local ok, changed_or_error = P:setReaderPassportSourceFormats(chosen)
        if not ok then
            self:bcNotify(tostring(changed_or_error or self:bcText("Could not save formats.", "Không thể lưu định dạng.")))
            return
        end
        self.passport_source_draft_signature = nil
        self.passport_source_page = 1
        self:go("settings")
        if changed_or_error then
            self:bcNotify(self:bcText("Statistics sources updated. Reader Passport will use the selected formats.",
                "Đã cập nhật nguồn thống kê. Hồ sơ Độc giả sẽ dùng các định dạng đã chọn."))
        end
    end, { size = 12, bold = true, style = "solid" })
end

function Hub:build_navigation_settings()
    local P, W, M = self.plugin, self.W, self.M
    local bc = self:bcState()
    self:header(self:bcText("Home & Navigation", "Trang chủ & Điều hướng"), true)
    local y = self.hh + dp(8)
    local cw = W - 2 * M
    self:line(M, y + dp(58) - dp(1), M + cw, y + dp(58) - dp(1), 1, "m")
    self:text(M + dp(10), y + dp(5), self:bcText("Open ReadQuest at startup", "Mở ReadQuest khi khởi động"), 13,
        { bold = true, maxw = cw - dp(100) })
    self:text(M + dp(10), y + dp(29), self:bcText("You can still close it to return to KOReader.", "Có thể đóng để trở về giao diện KOReader."), 9,
        { c = "d", maxw = cw - dp(100) })
    local on = P.state.cfg.start_with_home and true or false
    local pw, ph = dp(58), dp(30)
    local px, py = M + cw - pw - dp(9), y + (dp(58) - ph) / 2
    if on then
        self:round(px, py, pw, ph, ph / 2, "k")
        self:circle(px + pw - ph / 2, py + ph / 2, ph / 2 - dp(4), "w")
    else
        self:frame(px, py, pw, ph, ph / 2, 3, "w", "k")
        self:circle(px + ph / 2, py + ph / 2, ph / 2 - dp(7), "k")
    end
    self:hit(M, y, cw, dp(58), function()
        P.state.cfg.start_with_home = not P.state.cfg.start_with_home
        P.dirty = true; P:save(); self:refresh("ui")
    end)
    y = y + dp(68)

    -- Optional compact Home navigation: hide text labels and enlarge icons.
    local show_nav_labels = bc.show_nav_labels ~= false
    local label_row_h = dp(52)
    self:line(M, y + label_row_h - dp(1), M + cw, y + label_row_h - dp(1), 1, "m")
    self:text(M + dp(10), y + dp(4), self:bcText("Show navigation labels", "Hiển thị tên nút điều hướng"), 13,
        { bold = true, maxw = cw - dp(112) })
    self:text(M + dp(10), y + dp(27), self:bcText("Turn off to use larger icons only.", "Tắt để chỉ hiện biểu tượng với kích thước lớn hơn."), 9,
        { c = "d", maxw = cw - dp(112) })
    local label_toggle_w, label_toggle_h = dp(58), dp(30)
    local label_toggle_x = M + cw - label_toggle_w - dp(9)
    local label_toggle_y = y + (label_row_h - label_toggle_h) / 2
    if show_nav_labels then
        self:round(label_toggle_x, label_toggle_y, label_toggle_w, label_toggle_h, label_toggle_h / 2, "k")
        self:circle(label_toggle_x + label_toggle_w - label_toggle_h / 2, label_toggle_y + label_toggle_h / 2,
            label_toggle_h / 2 - dp(4), "w")
    else
        self:frame(label_toggle_x, label_toggle_y, label_toggle_w, label_toggle_h, label_toggle_h / 2, 3, "w", "k")
        self:circle(label_toggle_x + label_toggle_h / 2, label_toggle_y + label_toggle_h / 2,
            label_toggle_h / 2 - dp(7), "k")
    end
    self:hit(M, y, cw, label_row_h, function()
        bc.show_nav_labels = not (bc.show_nav_labels ~= false)
        P.dirty = true; P:save(); self:refresh("ui")
    end)
    y = y + dp(60)

    self:button(M, y, cw, dp(42), self:bcText("+ Add KOReader plugin shortcut", "+ Thêm lối tắt plugin KOReader"), function()
        self:bcPopup("nav_plugin")
    end, { size = 13, bold = true })
    y = y + dp(50)
    self:text(M + dp(2), y, self:bcText("Navigation shortcuts", "Lối tắt trên thanh điều hướng"), 14,
        { bold = true, boxh = dp(25) })
    y = y + dp(28)

    local list = bc.nav_plugins or {}
    local row_h, gap = dp(54), dp(5)
    local available = self.H - y - dp(58)
    local per = max(1, floor((available + gap) / (row_h + gap)))
    local pages = max(1, math.ceil(#list / per))
    self.page = clamp(self.page or 1, 1, pages)
    local first = (self.page - 1) * per + 1
    local last = min(#list, first + per - 1)
    if #list == 0 then
        self:para(M + dp(4), y, cw - dp(8), self:bcText(
            "No plugin shortcuts yet. Add any enabled KOReader plugin from the list.",
            "Chưa có lối tắt. Bạn có thể thêm bất kỳ plugin KOReader nào đang được bật từ danh sách."), 12, { c = "d" })
    else
        for i = first, last do
            local item = list[i]
            local ry = y + (i - first) * (row_h + gap)
            self:line(M, ry + row_h - dp(1), M + cw, ry + row_h - dp(1), 1, "m")
            self:icon(M + dp(8), ry + dp(14), dp(24), Icons.has(item.icon) and item.icon or "book")
            -- The pencil button at the right edits this icon explicitly.
            self:text(M + dp(40), ry + dp(3), item.label or item.key, 12,
                { bold = true, boxh = dp(22), maxw = cw - dp(174) })
            self:text(M + dp(40), ry + dp(27), self:bcText("KOReader plugin", "Plugin KOReader") .. " · " .. tostring(item.plugin), 9,
                { c = "d", boxh = dp(18), maxw = cw - dp(174) })
            self:button(M + cw - dp(125), ry + dp(8), dp(36), dp(38), "✎", function()
                self:bcEditPluginShortcutIcon(i)
            end, { size = 14 })
            self:button(M + cw - dp(84), ry + dp(8), dp(36), dp(38), "T", function()
                self:bcEditPluginShortcut(i)
            end, { size = 14 })
            self:button(M + cw - dp(43), ry + dp(8), dp(36), dp(38), "×", function()
                table.remove(list, i)
                bc.nav_plugins = list
                P.dirty = true; P:save(); self:refresh("ui")
            end, { size = 18 })
            -- Keep the icon tap target for icon editing and the two right-side
            -- buttons for rename/remove; launch by tapping the shortcut label.
            -- The previous label hit box extended beneath the pencil button.
            -- Since this hit was registered last, it intercepted the icon-editor
            -- tap and launched the plugin instead. Stop before the edit buttons.
            self:hit(M + dp(40), ry, max(dp(1), cw - dp(170)), row_h,
                function() self:bcRunPluginShortcut(item) end)
        end
    end
    if pages > 1 then
        self:button(M, self.H - M - dp(42), dp(88), dp(36), self:bcText("Prev", "Trước"), function()
            self.page = max(1, self.page - 1); self:refresh("ui")
        end, { size = 12, style = self.page > 1 and "outline" or "disabled" })
        self:text(M + dp(92), self.H - M - dp(42), self.page .. " / " .. pages, 12,
            { boxw = cw - dp(184), boxh = dp(36), align = "center", c = "d" })
        self:button(M + cw - dp(88), self.H - M - dp(42), dp(88), dp(36), self:bcText("Next", "Sau"), function()
            self.page = min(pages, self.page + 1); self:refresh("ui")
        end, { size = 12, style = self.page < pages and "outline" or "disabled" })
    end
    -- Render pending selectors here as well as on Book Collection. Without this,
    -- the add-plugin popup stayed queued until the user returned to the library.
end

function Hub:build_settings()
    local P, W, M = self.plugin, self.W, self.M
    -- Also support settings opened directly from the KOReader plugin menu.
    self.back_screen = self:shouldReturnToHostOnExit() and "home" or "book_collection"
    local cfg = P.state.cfg
    local lang = self:lang()
    local passport_mode = true -- the only supported mode is Reader
    self:header(self:bcText("Advanced", "Nâng cao"), true)
    local cw = W - 2 * M
    local y = self.hh + dp(6)
    local compact = self.H < dp(760)
    local rh, g = compact and dp(38) or dp(46), compact and dp(6) or dp(8)

    -- Reader Passport's public profile, reading statistics, Top 3 books and
    -- share-card action live on the Home dashboard. Keep Advanced focused on
    -- configuration only so the same information is not repeated here.

    local function touch()
        P.dirty = true
        P:save()
        if P.refreshStatusBar then P:refreshStatusBar() end
        self:refresh("ui")
    end

    local function cycleLang()
        local order = I18N.LANG_ORDER
        local cur = cfg.lang or "auto"
        local next_idx = 1
        for i, code in ipairs(order) do
            if code == cur then
                next_idx = (i % #order) + 1
                break
            end
        end
        cfg.lang = order[next_idx]
        touch()
    end

    local rows = {
        { kind = "lang", label = self:t("set_lang") },
        { kind = "ui_toggle", label = self:bcText("ReadQuest UX", "Giao diện ReadQuest UX"), key = "readquest_ui" },
        { kind = "hardware_keys", label = self:bcText("Navigate with hardware page keys", "Điều hướng bằng phím cứng"), key = "hardware_key_navigation", default_on = true },
        { kind = "toggle", label = self:bcText("Show reading progress on status bar", "Hiện tiến độ đọc trên thanh trạng thái"), key = "status_bar" },
        { kind = "toggle", label = self:bcText("Mini corner notification on page turn", "Thông báo mini ở góc sách khi lật trang"), key = "toast", label_size = 16 },
        { kind = "toggle", label = self:bcText("Achievement and title notifications while reading", "Thông báo thành tựu, danh hiệu khi đọc"), key = "reader_award_notifications", label_size = 16 },
        { kind = "toggle", label = self:bcText("End-of-session summary", "Tổng kết phiên đọc"), key = "session_summary" },
        { kind = "toggle", label = self:bcText("Hide book titles and authors", "Ẩn tên sách và tên tác giả"), key = "hide_book_grid_metadata" },
        { kind = "quick_controls", label = self:bcText("Quick controls", "Điều khiển nhanh") },
        { kind = "passport_sources", label = self:bcText("Statistics data sources", "Nguồn dữ liệu thống kê") },
        { kind = "nav", label = self:bcText("Home & Navigation", "Trang chủ & Điều hướng") },
        { kind = "guide", label = self:bcText("ReadQuest Home guide", "Hướng dẫn giao diện ReadQuest Home") },
        { kind = "step", label = self:bcText("Notification display duration", "Thời gian hiện thông báo"),
            key = "toast_secs", vmin = 1, vmax = 5, step = 1, unit = self:t("unit_sec") },
        { kind = "step", label = self:bcText("Minimum time per page", "Thời gian tối thiểu mỗi trang"),
            key = "min_secs", vmin = 3, vmax = 60, step = 1, unit = self:t("unit_sec") },
        { kind = "step", label = self:bcText("Daily reading goal", "Mục tiêu đọc mỗi ngày"),
            key = "goal", vmin = 5, vmax = 300, step = 5, unit = self:t("unit_page") },
    }
    local readquest_ux_enabled = P.isReadQuestUIEnabled and P:isReadQuestUIEnabled()
    local has_hardware_page_keys = hardwarePageKeyGroups() ~= nil
    do
        local visible_rows = {}
        for _, row in ipairs(rows) do
            local supported = true
            if row.kind == "hardware_keys" and not has_hardware_page_keys then supported = false end
            if not readquest_ux_enabled and (row.kind == "nav" or row.kind == "quick_controls" or row.kind == "guide") then
                supported = false
            end
            if supported then visible_rows[#visible_rows + 1] = row end
        end
        rows = visible_rows
    end

    -- Reader-only footer: keep four actions in two compact rows, preserving a
    -- clear band for version/copyright and giving the settings rows more height.
    local footer_button_h = dp(34)
    local footer_region_h = dp(82)
    local footer_button_y = self.H - M - footer_region_h - footer_button_h
    local available_rows_h = math.max(dp(30), footer_button_y - y - dp(10))
    -- Distribute the whole free height across every Reader setting. If the
    -- device has a short viewport, tighten only the gaps before reducing row
    -- height; never let the last row spill into the footer/version area.
    local row_count = math.max(1, #rows)
    g = dp(14)
    local min_rh = dp(34)
    if row_count * min_rh + (row_count - 1) * g > available_rows_h then
        g = dp(8)
    end
    if row_count * min_rh + (row_count - 1) * g > available_rows_h then
        g = dp(4)
        min_rh = dp(30)
    end
    rh = math.max(min_rh, math.floor((available_rows_h - (row_count - 1) * g) / row_count))
    compact = rh < dp(40)

    for i, r in ipairs(rows) do
        local ry = y + (i - 1) * (rh + g)
        -- Minimal list styling: a single underline under each setting row.
        self:line(M, ry + rh - dp(1), M + cw, ry + rh - dp(1), 1, "m")
        local ctrl_w = (r.kind == "toggle" or r.kind == "ui_toggle" or r.kind == "hardware_keys") and dp(76) or dp(176)
        local lw = cw - dp(14) - ctrl_w - dp(20)
        local tight_row = rh < dp(32)
        local label_h = dp(28)
        local label_offset = math.max(0, math.floor((rh - label_h) / 2))
        self:text(M + dp(14), ry + label_offset, r.label,
            r.label_size or (tight_row and 18 or 20),
            { bold = true, maxw = lw, boxh = label_h })
        local cx = M + cw - dp(14) - ctrl_w
        if r.kind == "lang" then
            local bh = min(dp(38), rh - dp(4))
            local by = ry + (rh - bh) / 2
            local lbl = I18N.langOptionLabel(lang, cfg.lang or "auto")
            self:button(cx, by, ctrl_w, bh, lbl, cycleLang, { size = compact and 13 or 15, bold = true })
            self:hit(M, ry, cw, rh, cycleLang)
        elseif r.kind == "toggle" or r.kind == "ui_toggle" or r.kind == "hardware_keys" then
            local on = cfg[r.key] == nil and r.default_on == true or cfg[r.key] == true
            local pw, ph = dp(58), min(dp(30), rh - dp(6))
            local px, py = cx + ctrl_w - pw, ry + (rh - ph) / 2
            if on then
                self:round(px, py, pw, ph, ph / 2, "k")
                self:circle(px + pw - ph / 2, py + ph / 2, ph / 2 - dp(4), "w")
            else
                self:frame(px, py, pw, ph, ph / 2, 3, "w", "k")
                self:circle(px + ph / 2, py + ph / 2, ph / 2 - dp(7), "k")
            end
            self:hit(M, ry, cw, rh, function()
                local current = cfg[r.key]
                if current == nil then current = r.default_on == true end
                cfg[r.key] = not current
                if r.kind == "hardware_keys" then self:syncHardwarePageKeyBindings() end
                touch()
                if r.kind == "ui_toggle" then
                    self:confirmKOReaderRestart(self:bcText(
                        "ReadQuest UX setting changed. Restart KOReader now to apply it fully?",
                        "Thiết lập ReadQuest UX đã thay đổi. Bạn có muốn khởi động lại KOReader ngay để áp dụng đầy đủ không?"),
                        self:bcText("Preference saved. Restart KOReader later to fully apply it.",
                            "Đã lưu lựa chọn giao diện. Bạn có thể khởi động lại KOReader sau để áp dụng đầy đủ."))
                end
            end)
        elseif r.kind == "nav" then
            local bh = min(dp(38), rh - dp(4))
            self:button(cx + dp(24), ry + (rh - bh) / 2, ctrl_w - dp(24), bh, self:bcText("Configure ›", "Thiết lập ›"), function()
                self.page = 1
                self:go("navigation_settings")
            end, { size = 14, bold = true })
            self:hit(M, ry, cw, rh, function() self:go("navigation_settings") end)
        elseif r.kind == "quick_controls" then
            local bh = min(dp(38), rh - dp(4))
            self:button(cx + dp(24), ry + (rh - bh) / 2, ctrl_w - dp(24), bh, self:bcText("Configure ›", "Thiết lập ›"), function()
                self:go("quick_controls_settings")
            end, { size = 14, bold = true })
            self:hit(M, ry, cw, rh, function() self:go("quick_controls_settings") end)
        elseif r.kind == "passport_sources" then
            local bh = min(dp(38), rh - dp(4))
            self:button(cx + dp(24), ry + (rh - bh) / 2, ctrl_w - dp(24), bh, self:bcText("Configure ›", "Thiết lập ›"), function()
                self:go("passport_source_settings")
            end, { size = 14, bold = true })
            self:hit(M, ry, cw, rh, function() self:go("passport_source_settings") end)
        elseif r.kind == "guide" then
            local bh = min(dp(38), rh - dp(4))
            self:button(cx + dp(24), ry + (rh - bh) / 2, ctrl_w - dp(24), bh,
                self:bcText("Start guide ›", "Bắt đầu ›"), function() self:startHomeGuide() end,
                { size = 14, bold = true })
            self:hit(M, ry, cw, rh, function() self:startHomeGuide() end)
        else
            local bs = min(dp(40), rh - dp(4))
            local vy = ry + (rh - bs) / 2
            local vw = ctrl_w - 2 * bs - dp(8)
            local v = tonumber(cfg[r.key]) or r.vmin
            self:button(cx, vy, bs, bs, "−", function()
                cfg[r.key] = max(r.vmin, v - r.step); touch()
            end, { size = 24, bold = true, style = v > r.vmin and "outline" or "disabled" })
            self:text(cx + bs + dp(4), vy, v .. r.unit, 18,
                { bold = true, align = "center", boxw = vw, boxh = bs, maxw = vw })
            self:button(cx + bs + dp(8) + vw, vy, bs, bs, "+", function()
                cfg[r.key] = min(r.vmax, v + r.step); touch()
            end, { size = 24, bold = true, style = v < r.vmax and "outline" or "disabled" })
        end
    end

    local by = footer_button_y
    local bh = footer_button_h
    local button_gap = dp(6)
    local function checkForUpdate()
        local ok, updater = pcall(require, "readquest_updater")
        if not ok then
            self:bcNotify(self:t("update_failed", tostring(updater)))
            return
        end
        updater.check(P)
    end
    local function openBackup()
        self.backup_notice = nil
        self:go("backup")
    end
    local function refreshFromKOReader()
        local old_reset_at = math.max(0, tonumber(P.state.reader_passport_reset_at) or 0)
        -- Temporarily remove the Reader-only baseline to import all existing
        -- KOReader history. If the read-only import fails, restore the baseline.
        P.state.reader_passport_reset_at = nil
        P._rq_doc_progress_cache = nil
        P._rq_stats_dates_cache = nil
        P._rq_passport_history_cache = nil
        P._rq_reader_passport_status_cache = nil
        UIManager._readquest_reader_passport_status_cache = nil
        self.bc_scan_done = false
        pcall(P.scanBookCollection, P, true)
        self.bc_scan_done = true
        local history_ok, history = pcall(P.readKoreaderPassportHistory, P, true)
        self.confirm_reset = false
        if history_ok and type(history) == "table" then
            if P.captureReaderPassportImportBaseline then
                P:captureReaderPassportImportBaseline(history, old_reset_at <= 0)
            end
            -- Historical import must establish a quiet baseline. If the first
            -- forced status calculation is temporarily unavailable (for example
            -- while Book Collection metadata is being rebuilt), defer baseline
            -- initialization to checkReaderPassportAwards; never mark an empty
            -- baseline as initialized, or old milestones will pop in a batch.
            P.state.reader_awards_seen = {}
            local status_ok, status = pcall(function()
                return UI.Hub.getReaderPassportStatus(P, true)
            end)
            local baseline_ready = status_ok and type(status) == "table"
                and type(status.awards) == "table" and #status.awards > 0
            if baseline_ready then
                for _, award in ipairs(status.awards) do
                    if award.unlocked then P.state.reader_awards_seen[award.id] = true end
                end
            end
            -- Re-baseline once more when ReaderUI opens a real document. That
            -- catches DocSettings metadata that may not have been available
            -- while the KOReader library/Statistics import ran. The first new
            -- page is credited only after this quiet baseline is established.
            P.state.reader_awards_initialized = false
            P.state.reader_awards_suppress_backfill = true
            P.dirty = true
            P:save()
            P:refreshStatusBar()
            self:confirmKOReaderRestart(self:bcText(
                "KOReader history has been imported. Restart KOReader now to reload the updated data?",
                "Đã nạp lịch sử KOReader. Bạn có muốn khởi động lại KOReader ngay để nạp lại dữ liệu vừa cập nhật không?"),
                self:bcText("KOReader history imported. Restart later to reload the updated reading data.",
                    "Đã nạp lịch sử KOReader. Bạn có thể khởi động lại sau để nạp lại dữ liệu đọc đã cập nhật."))
        else
            P.state.reader_passport_reset_at = old_reset_at > 0 and old_reset_at or nil
            P.state.reader_awards_suppress_backfill = false
            P._rq_passport_history_cache = nil
            P._rq_reader_passport_status_cache = nil
            UIManager._readquest_reader_passport_status_cache = nil
            P.dirty = true
            P:save()
            self:bcNotify(self:bcText("Could not read KOReader Statistics. The previous Reader profile state was kept.",
                "Không thể đọc Statistics của KOReader. Trạng thái hồ sơ Độc giả trước đó được giữ nguyên."))
        end
        self:refresh("ui")
    end
    if passport_mode then
        local half_w = (cw - button_gap) / 2
        -- First row: update and backup.
        self:button(M, by, half_w, bh, self:t("set_update_short"), checkForUpdate,
            { size = 13, bold = true })
        self:button(M + half_w + button_gap, by, half_w, bh, self:t("backup_btn_short"), openBackup,
            { size = 13, bold = true })
        local second_y = by + bh + dp(5)
        self:button(M, second_y, half_w, bh, self:bcText("Data from KOReader", "Dữ liệu từ KOReader"),
            refreshFromKOReader, { size = 12, bold = true, style = "outline" })
        local reset_label = self.confirm_reset and self:t("reset_confirm_short")
            or self:bcText("Reset", "Đặt lại")
        self:button(M + half_w + button_gap, second_y, half_w, bh, reset_label, function()
            if self.confirm_reset then
                if P.resetReaderPassport then P:resetReaderPassport() end
                self.confirm_reset = false
                if P.suppressWeeklyPromptDuringReset then P:suppressWeeklyPromptDuringReset(3) end
                self:bcNotify(self:bcText("Reader profile reset. KOReader Statistics and book files were not changed.",
                    "Đã đặt lại hồ sơ Độc giả. Statistics và các tệp sách của KOReader không bị thay đổi."))
                if P.isReadQuestUIEnabled and P:isReadQuestUIEnabled() then
                    -- ReadQuest UX is the active Home surface: keep the Hub open
                    -- and return to its Book Collection instead of sending Home
                    -- to KOReader's configured folder/third-party launcher.
                    self.screen_history = {}
                    self.back_screen = nil
                    self:go("book_collection", 1, true)
                else
                    -- With UX disabled, close the overlay and let the currently
                    -- active launcher handle Home (ZenOS, Bookshelf, etc.).
                    self:closeToHostHome()
                end
            else
                self.confirm_reset = true
                self:refresh("ui")
            end
        end, { size = 13, bold = self.confirm_reset, style = self.confirm_reset and "solid" or "outline" })

    else
        -- Defensive Reader-only fallback (normally passport_mode is always true).
        local half_w = (cw - button_gap) / 2
        self:button(M, by, half_w, bh, self:t("set_update_short"), checkForUpdate,
            { size = 13, bold = true })
        self:button(M + half_w + button_gap, by, half_w, bh, self:t("backup_btn_short"), openBackup,
            { size = 13, bold = true })
    end
    self:text(M, self.H - M - dp(37), self:t("version_fmt", Core.VERSION), 12,
        { bold = true, c = "d", align = "center", boxw = cw })
    self:text(M, self.H - M - dp(20), "© Le Nguyen Sinh", 11,
        { c = "d", align = "center", boxw = cw })
end

function Hub:onTapEmpty()
    local changed = false
    if self.confirm_reset then self.confirm_reset = false; changed = true end
    if self.confirm_restore then self.confirm_restore = false; changed = true end
    if self.confirm_delete then self.confirm_delete = false; changed = true end
    if changed then self:refresh("ui") end
    return true
end

-- --- sao lưu & khôi phục --------------------------------------------------
local function formatBackupSize(bytes)
    bytes = tonumber(bytes) or 0
    if bytes < 1024 then return tostring(bytes) .. " B" end
    return string.format("%.1f KB", bytes / 1024)
end

function Hub:build_backup()
    local P, W, M = self.plugin, self.W, self.M
    self:header(self:t("backup_title"), true)
    local cw = W - 2 * M
    local y = self.hh + M
    local intro_h = self:para(M, y, cw, self:t("backup_intro"), 14, { c = "d" })
    y = y + intro_h + dp(10)

    local create_h = dp(46)
    self:button(M, y, cw, create_h, self:t("backup_create"), function()
        local ok, info = P:createBackup()
        if ok then
            self.page = 1
            self.backup_notice = self:t("backup_created", info.timestamp, formatBackupSize(info.size))
        else
            self.backup_notice = self:t("backup_failed", tostring(info))
        end
        self:refresh("ui")
    end, { style = "solid", bold = true, size = 16 })
    y = y + create_h + dp(8)

    if self.backup_notice then
        local note_h = self:para(M + dp(2), y, cw - dp(4), self.backup_notice, 12, { c = "d" })
        y = y + note_h + dp(6)
    end

    local path_label = self:t("backup_directory", P:getBackupDirectory())
    local path_h = self:para(M + dp(2), y, cw - dp(4), path_label, 11, { c = "d" })
    y = y + path_h + dp(4)
    local transfer_h = self:para(M + dp(2), y, cw - dp(4), self:t("backup_transfer_note"), 11, { c = "d" })
    y = y + transfer_h + dp(8)

    local backups = P:listBackups()
    self:text(M + dp(2), y, self:t("backup_list_title", #backups), 16, { bold = true })
    y = y + dp(28)
    local footer_h = dp(42)
    local footer_y = self.H - M - footer_h
    local available = math.max(dp(70), footer_y - y - dp(4))
    local gap = dp(6)
    local row_h = dp(68)
    local per = math.max(1, math.floor((available + gap) / (row_h + gap)))
    if #backups > 0 then per = math.min(per, #backups) else per = 1 end
    self.npages = math.max(1, math.ceil(#backups / per))
    self.page = clamp(self.page, 1, self.npages)

    if #backups == 0 then
        self:para(M + dp(10), y + dp(14), cw - dp(20), self:t("backup_empty"), 14,
            { align = "center", c = "d" })
    else
        local first = (self.page - 1) * per + 1
        local last = math.min(#backups, first + per - 1)
        for idx = first, last do
            local item = backups[idx]
            local ry = y + (idx - first) * (row_h + gap)
            self:frame(M, ry, cw, row_h, dp(12), 1)
            self:icon(M + dp(10), ry + dp(15), dp(34), "book")
            local tx = M + dp(54)
            self:text(tx, ry + dp(8), item.timestamp, 15, { bold = true, maxw = cw - dp(68) })
            self:text(tx, ry + dp(36), self:t("backup_item_sub", item.version, formatBackupSize(item.size)),
                12, { c = "d", maxw = cw - dp(68) })
            self:hit(M, ry, cw, row_h, function()
                self.selected_backup = item.name
                self.confirm_restore = false
                self.confirm_delete = false
                self:go("backup_detail")
            end)
        end
    end

    self:button(M, footer_y, dp(86), footer_h, self:t("prev"), function() self:prevPage() end,
        { style = self.page > 1 and "outline" or "disabled", size = 13 })
    self:text(M + dp(90), footer_y, self:t("page_of", self.page, self.npages), 13,
        { align = "center", boxw = cw - dp(180), boxh = footer_h, c = "d" })
    self:button(W - M - dp(86), footer_y, dp(86), footer_h, self:t("next"), function() self:nextPage() end,
        { style = self.page < self.npages and "outline" or "disabled", size = 13 })
end

function Hub:build_backup_detail()
    local P, W, M = self.plugin, self.W, self.M
    self.back_screen = "backup"
    self:header(self:t("backup_detail_title"), true)
    local cw = W - 2 * M
    local backups = P:listBackups()
    local selected
    for _, item in ipairs(backups) do
        if item.name == self.selected_backup then selected = item break end
    end
    if not selected then
        self:para(M, self.hh + M, cw, self:t("backup_missing"), 15, { c = "d" })
        self:button(M, self.H - M - dp(48), cw, dp(48), self:t("backup_cancel"), function()
            self.selected_backup = nil
            self:goBack("backup")
        end, { style = "solid" })
        return
    end

    local y = self.hh + M
    self:frame(M, y, cw, dp(124), dp(14), 2)
    self:icon(M + dp(14), y + dp(15), dp(42), "book")
    self:text(M + dp(68), y + dp(12), selected.timestamp, 16, { bold = true, maxw = cw - dp(82) })
    self:text(M + dp(68), y + dp(42), self:t("backup_item_sub", selected.version, formatBackupSize(selected.size)),
        13, { c = "d", maxw = cw - dp(82) })
    self:para(M + dp(14), y + dp(76), cw - dp(28), selected.name, 10, { c = "d" })
    y = y + dp(140)

    local warning_h = self:para(M, y, cw, self:t("backup_restore_warning"), 14, { c = "d" })
    y = y + warning_h + dp(10)
    if self.backup_detail_notice then
        local notice_h = self:para(M, y, cw, self.backup_detail_notice, 12, { c = "d" })
        y = y + notice_h + dp(8)
    end

    local button_h = dp(48)
    local button_gap = dp(8)
    local half_w = (cw - button_gap) / 2
    local bottom = self.H - M - button_h
    self:button(M, bottom, half_w, button_h,
        self.confirm_restore and self:t("backup_restore_confirm") or self:t("backup_restore"), function()
            if not self.confirm_restore then
                self.confirm_restore = true
                self.confirm_delete = false
                self:refresh("ui")
                return
            end
            local ok, result = P:restoreBackup(selected.name)
            if ok then
                self.backup_notice = self:t("backup_restored", result.safety_backup)
                self.selected_backup = nil
                -- Pop the detail screen from history instead of pushing it
                -- again; otherwise Back on the list reopens a stale detail page.
                self:goBack("backup")
            else
                self.backup_detail_notice = self:t("backup_failed", tostring(result))
                self.confirm_restore = false
                self:refresh("ui")
            end
        end, { style = self.confirm_restore and "solid" or "outline", size = 14, bold = true })
    self:button(M + half_w + button_gap, bottom, half_w, button_h,
        self.confirm_delete and self:t("backup_delete_confirm") or self:t("backup_delete"), function()
            if not self.confirm_delete then
                self.confirm_delete = true
                self.confirm_restore = false
                self:refresh("ui")
                return
            end
            local ok, result = P:deleteBackup(selected.name)
            if ok then
                self.backup_notice = self:t("backup_deleted")
                self.selected_backup = nil
                -- Return to the existing parent entry and remove backup_detail
                -- from history so the list Back button cannot form a loop.
                self:goBack("backup")
            else
                self.backup_detail_notice = self:t("backup_failed", tostring(result))
                self.confirm_delete = false
                self:refresh("ui")
            end
        end, { style = self.confirm_delete and "solid" or "outline", size = 14, bold = true })
end

-- --- cách chơi ------------------------------------------------------------
function Hub:build_help()
    local P, W, M = self.plugin, self.W, self.M
    local cfg = P.state.cfg
    local lang = self:lang()
    self:header(self:t("tile_help"), true)
    local cw = W - 2 * M
    local y0 = self.hh + M

    local rank_chain = {}
    for i = 1, #Core.TITLES do
        rank_chain[#rank_chain + 1] = I18N.titleName(lang, i)
    end

    local entries = {
        { "star", self:t("help_exp_t"), self:t("help_exp_d", cfg.min_secs, Core.BASE_EXP) },
        { "flame", self:t("help_streak_t"), self:t("help_streak_d") },
        { "calendar", self:t("help_weekly_t"), self:t("help_weekly_d") },
        { "monster1", self:t("help_boss_t"), self:t("help_boss_d") },
        { "chest", self:t("help_loot_t"), self:t("help_loot_d") },
        { "rank5", self:t("help_rank_t"), table.concat(rank_chain, " → ") .. "." },
        { "bulb", self:t("help_tip_t"), self:t("help_tip_d") },
    }

    local isz = dp(44)
    local pad = dp(14)
    local tx_w = cw - 2 * pad - isz - dp(14)
    local g = dp(10)
    local bottom = self.H - self.M - dp(46) - dp(10)

    local pages, cur, used = {}, {}, 0
    for _, e in ipairs(entries) do
        local h = 2 * pad + dp(28) + Canvas.measurePara(e[3], 15, tx_w) + dp(4)
        h = max(h, 2 * pad + isz)
        e.h = h
        if #cur > 0 and used + h + g > bottom - y0 then
            pages[#pages + 1] = cur
            cur, used = {}, 0
        end
        cur[#cur + 1] = e
        used = used + h + g
    end
    if #cur > 0 then pages[#pages + 1] = cur end

    self.npages = max(1, #pages)
    self.page = clamp(self.page, 1, self.npages)
    local y = y0
    for _, e in ipairs(pages[self.page] or {}) do
        self:frame(M, y, cw, e.h, dp(14), 2)
        self:icon(M + pad, y + pad, isz, e[1])
        local tx = M + pad + isz + dp(14)
        self:text(tx, y + pad - dp(2), e[2], 19, { bold = true, maxw = tx_w })
        self:para(tx, y + pad + dp(28), tx_w, e[3], 15, { c = "d" })
        y = y + e.h + g
    end
    self:pager()
end

-- ---------------------------------------------------------------------
-- Popup chúc mừng
-- ---------------------------------------------------------------------
local Popup = Canvas:extend{
    modal = false,
    covers_fullscreen = false,
}

function Popup:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local e = self.entry
    local lang = self.lang or "vi"
    self.items, self.hits = {}, {}
    local cw = floor(sw * 0.86)
    local pad = dp(20)
    local inner = cw - 2 * pad
    local isz = dp(108)
    local gsz = dp(70)
    local btn_h = dp(38)
    local btn_w = min(inner, dp(190))

    local ht = Canvas.measurePara(e.title, 25, inner, true)
    local hs = e.sub and Canvas.measurePara(e.sub, 20, inner, true) or 0
    local hn = e.note and Canvas.measurePara(e.note, 16, inner) or 0
    local hint_h = dp(22)
    local ch = pad + isz + dp(14) + ht
        + (hs > 0 and (dp(6) + hs) or 0)
        + (hn > 0 and (dp(10) + hn) or 0)
        + dp(12) + btn_h + dp(10) + hint_h + pad
    local cx, cy = floor((sw - cw) / 2), floor((sh - ch) / 2)
    self.dimen = Geom:new{ x = cx, y = cy, w = cw, h = ch }
    local full_pop = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    self.ges_events = {
        TapScreen = { GestureRange:new{ ges = "tap", range = full_pop } },
        TwoFingerSwipe = { GestureRange:new{ ges = "two_finger_swipe", range = full_pop } },
        MultiSwipe = { GestureRange:new{ ges = "multiswipe", range = full_pop } },
    }

    self:frame(cx, cy, cw, ch, dp(20), 4)
    self:frame(cx + dp(8), cy + dp(8), cw - dp(16), ch - dp(16), dp(14), 1)

    local y = cy + pad
    if e.icon2 then
        local total = isz + dp(16) + gsz
        local ix = cx + (cw - total) / 2
        self:icon(ix, y, isz, e.icon)
        self:icon(ix + isz + dp(16), y + (isz - gsz) / 2, gsz, e.icon2)
    else
        self:icon(cx + (cw - isz) / 2, y, isz, e.icon)
    end
    y = y + isz + dp(14)
    y = y + self:para(cx + pad, y, inner, e.title, 25, { bold = true, align = "center" })
    if e.sub then
        y = y + dp(6)
        y = y + self:para(cx + pad, y, inner, e.sub, 20, { bold = true, align = "center", c = "d" })
    end
    if e.note then
        y = y + dp(10)
        y = y + self:para(cx + pad, y, inner, e.note, 16, { align = "center" })
    end
    y = y + dp(12)
    local shot_labels = {
        vi = "Chụp màn hình", en = "Screenshot", fr = "Capture d’écran",
        ja = "スクリーンショット", zh = "截图", ko = "스크린샷",
    }
    local shot_label = shot_labels[I18N.resolveLang(lang)] or shot_labels.en
    self:button(cx + floor((cw - btn_w) / 2), y, btn_w, btn_h, shot_label, function()
        self:takeScreenshot()
    end, { size = 15, bold = true })
    self:text(cx, y + btn_h + dp(10), I18N.t(lang, "tap_continue"), 13,
        { c = "d", align = "center", boxw = cw })
end

function Popup:onScreenshot()
    triggerKOReaderScreenshot("ReadQuest_Popup", self.lang)
    return true
end

function Popup:takeScreenshot()
    triggerKOReaderScreenshot("ReadQuest_Popup", self.lang)
end

function Popup:onTwoFingerSwipe()
    self:takeScreenshot()
    return true
end

function Popup:onMultiSwipe()
    self:takeScreenshot()
    return true
end

function Popup:dismiss()
    if self.dismissed then return end
    self.dismissed = true
    if self.timer then UIManager:unschedule(self.timer) end
    UIManager:close(self, "partial", self.dimen)
    if self.on_close then
        local cb = self.on_close
        self.on_close = nil
        cb()
    end
end

function Popup:onTapEmpty()
    self:dismiss()
    return true
end

-- ---------------------------------------------------------------------
-- Weekly challenge invitation shown from the KOReader FileManager/home screen.
-- ---------------------------------------------------------------------
-- Reader Drawer (SimpleUI-style pull-down panel while a document is open)
-- ---------------------------------------------------------------------
local ReaderDrawer = Canvas:extend{ modal = false }

function ReaderDrawer:lang()
    return self.plugin and self.plugin.lang and self.plugin:lang() or "vi"
end

function ReaderDrawer:bcText(en, vi)
    local lang = I18N.resolveLang(self:lang())
    if lang == "vi" then return vi or en end
    if lang == "en" then return en end
    local translated = BC_LOCALIZED_TEXT[tostring(en or "")]
    return (translated and translated[lang]) or en
end

function ReaderDrawer:drawUXToast()
    local message = tostring(self._rq_toast or "")
    if message == "" then return end
    local w = min(self.W - dp(24), dp(450))
    local text_w = w - dp(52)
    local text_h = min(dp(68), max(dp(22), Canvas.measurePara(message, 12, text_w)))
    local h = max(dp(48), text_h + dp(18))
    local x, y = floor((self.W - w) / 2), max(dp(8), self.H - h - dp(28))
    self:round(x, y, w, h, dp(10), "w")
    self:frame(x, y, w, h, dp(10), 2, "w", "k")
    self:icon(x + dp(9), y + (h - dp(20)) / 2, dp(20), "info")
    self:para(x + dp(36), y + dp(7), text_w, message, 12, { c = "k" })
end

function ReaderDrawer:bcNotify(message, timeout)
    self._rq_toast_token = (tonumber(self._rq_toast_token) or 0) + 1
    local token = self._rq_toast_token
    self._rq_toast = tostring(message or "")
    if UIManager:isWidgetShown(self) then
        self:rebuild()
        UIManager:setDirty(self, "ui")
    else
        -- If the drawer has already closed, keep the notice in the same
        -- ReadQuest visual language as a small transparent overlay.
        showUXTransientMessage(self._rq_toast, timeout or 4)
    end
    UIManager:scheduleIn(tonumber(timeout) or 4, function()
        if self._rq_toast_token == token then
            self._rq_toast = nil
            if UIManager:isWidgetShown(self) then
                self:rebuild()
                UIManager:setDirty(self, "ui")
            end
        end
    end)
end

function ReaderDrawer:init()
    self.W, self.H = Screen:getWidth(), Screen:getHeight()
    local mode_ok, mode = pcall(Screen.getRotationMode, Screen)
    self._rq_rotation_mode = mode_ok and mode or nil
    self.M = dp(12)
    self.dimen = Geom:new{ x = 0, y = 0, w = self.W, h = self.H }
    local full = Geom:new{ x = 0, y = 0, w = self.W, h = self.H }
    self.ges_events = {
        TapScreen = { GestureRange:new{ ges = "tap", range = full } },
        SwipeScreen = { GestureRange:new{ ges = "swipe", range = full } },
        TouchScreen = { GestureRange:new{ ges = "touch", range = full } },
        PanScreen = { GestureRange:new{ ges = "pan", range = full } },
        PanReleaseScreen = { GestureRange:new{ ges = "pan_release", range = full } },
        HoldSlider = { GestureRange:new{ ges = "hold", range = full } },
        HoldPanSlider = { GestureRange:new{ ges = "hold_pan", range = full, rate = Screen.low_pan_rate and 5.0 or 30.0 } },
        HoldReleaseSlider = { GestureRange:new{ ges = "hold_release", range = full } },
        TwoFingerTap = { GestureRange:new{ ges = "two_finger_tap", range = full } },
        TwoFingerSwipe = { GestureRange:new{ ges = "two_finger_swipe", range = full } },
        TwoFingerPan = { GestureRange:new{ ges = "two_finger_pan", range = full } },
        MultiSwipe = { GestureRange:new{ ges = "multiswipe", range = full } },
    }
    if Device:hasKeys() then self.key_events = { Back = { { Device.input.group.Back } } } end
    self.items, self.hits = {}, {}
    self:rebuild()
end

function ReaderDrawer:onGesture(gesture)
    local screen_w, screen_h = Screen:getWidth(), Screen:getHeight()
    local mode_ok, mode = pcall(Screen.getRotationMode, Screen)
    if screen_w ~= self.W or screen_h ~= self.H
        or (mode_ok and mode ~= self._rq_rotation_mode) then
        self:onSetDimensions(Geom:new{ x = 0, y = 0, w = screen_w, h = screen_h })
    end
    return InputContainer.onGesture(self, gesture)
end

function ReaderDrawer:onSetRotationMode(mode)
    -- SetRotationMode can reach plugin widgets before Screen has finished
    -- applying the new framebuffer orientation; preserve the target mode.
    self:onSetDimensions(Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() })
    if mode ~= nil then self._rq_rotation_mode = mode end
    return true
end

function ReaderDrawer:onSetDimensions(dimen)
    self.W = Screen:getWidth()
    self.H = Screen:getHeight()
    if not self.W or not self.H then
        self.W = tonumber(dimen and dimen.w) or self.W
        self.H = tonumber(dimen and dimen.h) or self.H
    end
    local mode_ok, mode = pcall(Screen.getRotationMode, Screen)
    self._rq_rotation_mode = mode_ok and mode or self._rq_rotation_mode
    self.M = dp(12)
    self.dimen = dimen or Geom:new{ x = 0, y = 0, w = self.W, h = self.H }
    local full = Geom:new{ x = 0, y = 0, w = self.W, h = self.H }
    self.ges_events = {
        TapScreen = { GestureRange:new{ ges = "tap", range = full } },
        SwipeScreen = { GestureRange:new{ ges = "swipe", range = full } },
        TouchScreen = { GestureRange:new{ ges = "touch", range = full } },
        PanScreen = { GestureRange:new{ ges = "pan", range = full } },
        PanReleaseScreen = { GestureRange:new{ ges = "pan_release", range = full } },
        HoldSlider = { GestureRange:new{ ges = "hold", range = full } },
        HoldPanSlider = { GestureRange:new{ ges = "hold_pan", range = full, rate = Screen.low_pan_rate and 5.0 or 30.0 } },
        HoldReleaseSlider = { GestureRange:new{ ges = "hold_release", range = full } },
        TwoFingerTap = { GestureRange:new{ ges = "two_finger_tap", range = full } },
        TwoFingerSwipe = { GestureRange:new{ ges = "two_finger_swipe", range = full } },
        TwoFingerPan = { GestureRange:new{ ges = "two_finger_pan", range = full } },
        MultiSwipe = { GestureRange:new{ ges = "multiswipe", range = full } },
    }
    self:rebuild()
    UIManager:setDirty(self, "full")
    return true
end

function ReaderDrawer:onHoldSlider(_, ges)
    return self:beginSliderDrag(ges and ges.pos)
end

function ReaderDrawer:onHoldPanSlider(_, ges)
    return Canvas.onPanScreen(self, nil, ges)
end

function ReaderDrawer:onHoldReleaseSlider(_, ges)
    return Canvas.onPanReleaseScreen(self, nil, ges)
end

function ReaderDrawer:close()
    if self._page_seek_timer then
        pcall(UIManager.unschedule, UIManager, self._page_seek_timer)
        self._page_seek_timer = nil
    end
    UIManager:close(self, "flashui")
    if self.on_close then
        local cb = self.on_close
        self.on_close = nil
        cb()
    end
end

function ReaderDrawer:onCloseWidget()
    Canvas.onCloseWidget(self)
end

function ReaderDrawer:onBack()
    self:close()
    return true
end

function ReaderDrawer:onTapEmpty()
    self:close()
    return true
end

function ReaderDrawer:takeScreenshot()
    triggerKOReaderScreenshot("ReadQuest_Reader_Drawer", self:lang())
end

function ReaderDrawer:onScreenshot()
    self:takeScreenshot()
    return true
end

function ReaderDrawer:onTwoFingerTap()
    self:takeScreenshot()
    return true
end

function ReaderDrawer:onTwoFingerSwipe()
    self:takeScreenshot()
    return true
end

function ReaderDrawer:onTwoFingerPan()
    self:takeScreenshot()
    return true
end

function ReaderDrawer:onMultiSwipe()
    self:takeScreenshot()
    return true
end

function ReaderDrawer:onSwipeScreen(arg, ges)
    if ges and (ges.direction == "north" or ges.direction == "west" or ges.direction == "east") then
        self:close()
    end
    return true
end

function ReaderDrawer:addReaderCover(record, x, y, w, h)
    local source = record and record.cover_bb
    if source then
        local ok, sw, sh = pcall(function() return source:getWidth(), source:getHeight() end)
        if ok and sw and sh and sw > 0 and sh > 0 then
            local scale = min(w / sw, h / sh)
            local tw, th = max(1, floor(sw * scale)), max(1, floor(sh * scale))
            local scaled_ok, scaled = pcall(RenderImage.scaleBlitBuffer, RenderImage, source, tw, th, true)
            if source.free then pcall(source.free, source) end
            if scaled_ok and scaled then
                -- Match the Home cover treatment in the Reader Drawer.
                if Screen.night_mode and type(scaled.invertRect) == "function" then
                    pcall(scaled.invertRect, scaled, 0, 0, tw, th)
                end
                self:add{ t = "cover", bb = scaled, owned_bb = scaled,
                    x = floor(x + (w - tw) / 2), y = floor(y + (h - th) / 2), w = tw, h = th }
                return true
            end
        elseif source.free then
            pcall(source.free, source)
        end
    end
    self:round(x, y, w, h, dp(4), "l")
    self:frame(x, y, w, h, dp(4), 1, "w", "m")
    local initials = tostring(record and record.title or "?"):sub(1, 1):upper()
    self:text(x + dp(4), y + h / 2 - dp(22), initials, 28,
        { bold = true, align = "center", boxw = w - dp(8), c = "d" })
    return false
end

function ReaderDrawer:pageFromSliderX(x)
    local rect = self._page_slider_rect
    if not rect then return nil end
    local total = tonumber(rect.total) or 0
    if total < 1 then return nil end
    local fraction = clamp((x - rect.x) / max(1, rect.w), 0, 1)
    return clamp(floor(1 + fraction * (total - 1) + 0.5), 1, total)
end

function ReaderDrawer:dispatchPageSeek(page)
    local total = tonumber(self._page_slider_rect and self._page_slider_rect.total)
        or (self.plugin and self.plugin.totalPages and self.plugin:totalPages()) or 0
    page = tonumber(page)
    if not page or total < 1 then return false end
    page = clamp(floor(page + 0.5), 1, total)
    local reader = self.plugin and self.plugin.ui
    local ok = false
    if reader and type(reader.handleEvent) == "function" then
        ok = pcall(reader.handleEvent, reader, Event:new("GotoPage", page))
    end
    if not ok then
        ok = pcall(function() UIManager:broadcastEvent(Event:new("GotoPage", page)) end)
    end
    return ok
end

function ReaderDrawer:updatePageSliderVisual(page)
    local visual = self._page_slider_visual
    local rect = self._page_slider_rect
    local total = tonumber(rect and rect.total) or 0
    if not visual or total < 2 then return false end
    page = clamp(floor(tonumber(page) or 1), 1, total)
    local fraction = (page - 1) / (total - 1)
    if visual.fill then visual.fill.frac = fraction end
    local knob_x = visual.track_x + dp(4) + floor((visual.track_w - dp(8)) * fraction + 0.5)
    if visual.knob then visual.knob.x = knob_x end
    if visual.knob_inner then visual.knob_inner.x = knob_x end
    self:updateTextItem(visual.page_text, tostring(page) .. " / " .. tostring(total))
    self:refreshSliderRegion(rect)
    return true
end

function ReaderDrawer:previewSeekToPage(page)
    self._page_seek_pending = tonumber(page)
    if self._page_seek_timer then return true end
    self._page_seek_timer = UIManager:scheduleIn(0.11, function()
        self._page_seek_timer = nil
        if self._page_seek_pending then self:dispatchPageSeek(self._page_seek_pending) end
    end)
    return true
end

function ReaderDrawer:commitPageDrag(page)
    if self._page_seek_timer then
        pcall(UIManager.unschedule, UIManager, self._page_seek_timer)
        self._page_seek_timer = nil
    end
    self._page_seek_pending = nil
    local ok = self:dispatchPageSeek(page)
    UIManager:setDirty(self, "partial")
    return ok
end

function ReaderDrawer:seekToPage(page)
    local total = tonumber(self._page_slider_rect and self._page_slider_rect.total)
        or (self.plugin and self.plugin.totalPages and self.plugin:totalPages()) or 0
    page = tonumber(page)
    if not page or total < 1 then return false end
    page = clamp(floor(page + 0.5), 1, total)
    local plugin = self.plugin
    self:close()
    UIManager:scheduleIn(0.08, function()
        local reader = plugin and plugin.ui
        local ok = false
        if reader and type(reader.handleEvent) == "function" then
            ok = pcall(reader.handleEvent, reader, Event:new("GotoPage", page))
        end
        if not ok then
            pcall(function() UIManager:broadcastEvent(Event:new("GotoPage", page)) end)
        end
    end)
    return true
end

function ReaderDrawer:runReaderNavigationAction(action)
    local action_payload = {}
    action_payload[action] = true
    self:close()
    UIManager:scheduleIn(0.08, function()
        local ok, result = pcall(Dispatcher.execute, Dispatcher, action_payload)
        if not ok or result == false then
            local fallback_events = {
                prev_bookmark = "GotoPreviousBookmarkFromPage",
                next_bookmark = "GotoNextBookmarkFromPage",
                bookmarks = "ShowBookmark",
                toc = "ShowToc",
            }
            local event_name = fallback_events[action]
            local sent_ok = event_name and pcall(function()
                UIManager:broadcastEvent(Event:new(event_name))
            end)
            if not sent_ok then
                local message = action == "toc"
                    and self:bcText("Could not open the table of contents.", "Không thể mở mục lục.")
                    or self:bcText("Could not open bookmark navigation.", "Không thể mở điều hướng dấu trang.")
                self:bcNotify(message)
            end
        end
    end)
end

function ReaderDrawer:runBookmarkAction(action)
    return self:runReaderNavigationAction(action)
end

function ReaderDrawer:openTableOfContents()
    return self:runReaderNavigationAction("toc")
end

function ReaderDrawer:runControl(item)
    if type(item) == "table" then
        if not Hub.quickControlAvailable(self, item) then
            self:bcNotify(self:bcText("This plugin is not currently active.", "Plugin này hiện chưa được bật."))
            return
        end
        local shortcut = copyQuickControl(item)
        UIManager:scheduleIn(0.15, function() Hub.bcRunPluginShortcut(self, shortcut) end)
        return
    end
    local info = QUICK_CONTROL_INFO[item]
    if not info then return end
    if item == "home" then
        self:exitBook()
        return
    end
    if not Hub.quickControlAvailable(self, item) then return end
    local event = (item == "sleep" and "RequestSuspend")
        or (item == "koreader" and "ShowMenu") or info.event
    if type(event) ~= "string" or event == "" then return end
    self:close()
    UIManager:scheduleIn(0.08, function()
        local ok, err = pcall(function() UIManager:broadcastEvent(Event:new(event)) end)
        if not ok then
            self:bcNotify(self:bcText("KOReader action failed: ", "Không thể chạy thao tác KOReader: ") .. tostring(err))
        end
    end)
end

function ReaderDrawer:exitBook()
    -- Close the overlay first, then call the same handler directly. This avoids
    -- an extra Dispatcher lookup in the latency-sensitive Reader -> Home path.
    -- The handler still delegates document teardown to KOReader's ReaderUI:onHome
    -- so DocSettings, read history and the document cache are closed normally.
    local plugin = self.plugin
    self:close()
    UIManager:nextTick(function()
        local ok, result = pcall(function()
            if plugin and type(plugin.onReadQuestHome) == "function" then
                return plugin:onReadQuestHome()
            end
            return Dispatcher:execute({ readquest_home = true })
        end)
        if not ok or result == false then
            self:bcNotify(tostring(ok and "ReadQuest Home could not be opened" or result), 5)
        end
    end)
end

function ReaderDrawer:rebuild()
    self:resetScene()
    local W, H, M = self.W, self.H, self.M
    local plugin = self.plugin
    local is_landscape = W > H
    local chosen = Hub.getQuickControls(self)
    local cols = max(1, min(8, #chosen))
    local panel_x, panel_w = dp(4), W - dp(8)
    local show_labels = quickControlsShowLabels(self)
    local show_brightness, show_warmth = getQuickSliderVisibility(self)
    local brightness_h = show_brightness and dp(46) or 0
    local warmth_h = show_warmth and dp(46) or 0
    local slider_gap = (brightness_h > 0 and warmth_h > 0) and dp(3) or 0
    local sliders_h = brightness_h + warmth_h + slider_gap
    local estimated_cover_y = dp(54)
    local estimated_cover_h = is_landscape and dp(90) or dp(108)
    local total_pages = plugin and plugin.totalPages and plugin:totalPages() or nil
    local has_page_seek = tonumber(total_pages) and tonumber(total_pages) > 1
    -- The four reader actions now occupy a larger, icon-only row below the
    -- book metadata. The duplicate mini progress label/bar is removed; the
    -- full-width page-seek control below remains the single page-position UI.
    -- Reserve a small possible overflow when a long title/author pushes the
    -- action row below the cover's bottom edge.
    -- Reserve additional height for the larger, borderless three-action row.
    local action_button_h_est = min(dp(58), estimated_cover_h - dp(20))
    action_button_h_est = max(dp(50), action_button_h_est)
    -- Estimate the actual compact action row + seek area rather than reserving
    -- a second oversized blank band above and below the slider.
    local navigation_h = (has_page_seek and dp(34) or 0) + dp(30)
    local estimated_section_y = estimated_cover_y + estimated_cover_h + navigation_h + dp(8)
    local estimated_grid_y = estimated_section_y + dp(27)
    local cell_h = show_labels and dp(70) or dp(58)
    -- Keep the reader drawer quick controls to one row, with an eight-tile cap.
    local max_tiles = cols
    local visible = {}
    for i, item in ipairs(chosen) do
        if #visible >= max_tiles then break end
        visible[#visible + 1] = item
    end
    local rows = math.ceil(#visible / cols)
    local more_h = #chosen > #visible and dp(17) or 0
    local panel_bottom = estimated_grid_y + rows * cell_h + more_h + sliders_h + dp(12)
    local panel_h = min(H - dp(8), max(dp(300), panel_bottom))

    -- Leave the reading page visible below the floating white panel.
    self:round(panel_x, 0, panel_w, panel_h, dp(14), "w")
    self:frame(panel_x, 0, panel_w, panel_h, dp(14), 2, "w", "k")
    self:round(W / 2 - dp(20), dp(7), dp(40), dp(4), dp(2), "m")
    -- Center the book glyph on the ReadQuest title's text box instead of
    -- letting the icon sit visibly above the text baseline.
    self:icon(M, dp(21), dp(20), "book")
    self:text(M + dp(27), dp(17), "ReadQuest", 16, { bold = true, boxh = dp(30) })
    local status_right = W - M - dp(40)
    local status_max = min(dp(250), max(dp(130), status_right - (M + dp(142))))
    drawQuickStatus(self, status_right, dp(14), status_max)
    self:text(W - M - dp(32), dp(12), "×", 23, { align = "center", boxw = dp(32), boxh = dp(34) })
    self:hit(W - M - dp(38), dp(8), dp(38), dp(40), function() self:close() end)

    local path = plugin and plugin.ui and plugin.ui.document and plugin.ui.document.file
    local record = path and plugin:getBookCollectionRecord(path, true) or nil
    local title = record and record.title or (plugin and plugin.bookTitle and plugin:bookTitle()) or "?"
    local author = record and record.author or ""
    local cover_x, cover_y = M, dp(54)
    local cover_w, cover_h = is_landscape and dp(62) or dp(78), is_landscape and dp(90) or dp(108)
    self:addReaderCover(record, cover_x, cover_y, cover_w, cover_h)

    local text_x = cover_x + cover_w + dp(12)
    local text_w = W - text_x - M
    local title_h = self:para(text_x, cover_y, text_w, title, is_landscape and 15 or 17,
        { bold = true })
    local info_y = cover_y + min(dp(45), title_h + dp(3))
    if author ~= "" then
        self:text(text_x, info_y, author, 11, { c = "d", maxw = text_w, boxh = dp(20) })
        info_y = info_y + dp(22)
    end
    local page, total = plugin and plugin.curPage and plugin:curPage() or nil,
        plugin and plugin.totalPages and plugin:totalPages() or nil

    -- The page-seek slider remains the only page-position indicator. Keep
    -- three icon-only actions (TOC, Bookmarks, Home) in the metadata column:
    -- remove the redundant Close tile, omit button borders, and use a taller
    -- touch area close to the cover height. Align the row to the right edge
    -- of the final circular Quick Control below it.
    local action_gap = dp(7)
    local action_count = 3
    local action_button_w = min(dp(70), floor((text_w - action_gap * (action_count - 1)) / action_count))
    action_button_w = max(dp(34), action_button_w)
    local action_button_h = min(cover_h - dp(20), is_landscape and dp(50) or dp(58))
    action_button_h = max(dp(50), action_button_h)
    local action_group_w = action_button_w * action_count + action_gap * (action_count - 1)
    local quick_cell_w = (W - 2 * M) / cols
    local quick_circle_d = min(show_labels and dp(42) or dp(52), max(dp(30), quick_cell_w - dp(10)))
    local action_right = W - M
    if #chosen > 0 then
        local last_quick_center = M + (cols - 0.5) * quick_cell_w
        action_right = min(action_right, last_quick_center + quick_circle_d / 2)
    end
    local action_x = max(text_x, action_right - action_group_w)
    local action_y = info_y + dp(2)
    local action_icon = min(dp(38), action_button_w - dp(10), action_button_h - dp(10))
    local compact_actions = {
        { "list", "Table of contents", function() self:openTableOfContents() end },
        { "bookmark", "Bookmarks", function() self:runBookmarkAction("bookmarks") end },
        { "home", "Exit to ReadQuest Home", function() self:exitBook() end },
    }
    for index, item in ipairs(compact_actions) do
        local bx = action_x + (index - 1) * (action_button_w + action_gap)
        -- Borderless icons keep the row visually light; the full touch target
        -- remains the same size as the invisible button area.
        self:icon(bx + (action_button_w - action_icon) / 2,
            action_y + (action_button_h - action_icon) / 2, action_icon, item[1])
        self:hit(bx, action_y, action_button_w, action_button_h, item[3])
    end

    local nav_y = max(cover_y + cover_h + dp(2), action_y + action_button_h + dp(2))
    if has_page_seek then
        local current_page = tonumber(page) or 1
        total_pages = tonumber(total_pages)
        self:text(M, nav_y, self:bcText("Jump to page", "Tua nhanh đến trang"), 10,
            { bold = true, boxh = dp(18) })
        local _, _, page_text = self:text(W - M - dp(112), nav_y, tostring(current_page) .. " / " .. tostring(total_pages), 10,
            { align = "right", boxw = dp(112), boxh = dp(18), c = "d" })
        local seek_x, seek_y, seek_w = M + dp(3), nav_y + dp(21), W - 2 * M - dp(6)
        local fraction = total_pages > 1 and ((current_page - 1) / (total_pages - 1)) or 0
        local fill = self:liveBar(seek_x, seek_y, seek_w, dp(8), fraction)
        local knob_x = seek_x + dp(4) + floor((seek_w - dp(8)) * fraction + 0.5)
        local knob = self:circle(knob_x, seek_y + dp(4), dp(7), "k")
        local knob_inner = self:circle(knob_x, seek_y + dp(4), dp(3), "w")
        -- Keep the page-seek hitbox above the Quick Controls section. Its bottom
        -- edge ends before the section divider so taps on quick controls cannot
        -- be interpreted as a page seek.
        self._page_slider_rect = {
            x = seek_x, y = seek_y - dp(9), w = seek_w, h = dp(25), total = total_pages,
        }
        self._page_slider_visual = {
            fill = fill, knob = knob, knob_inner = knob_inner, page_text = page_text,
            track_x = seek_x, track_w = seek_w, rect = self._page_slider_rect,
        }
        nav_y = nav_y + dp(34)
    else
        self._page_slider_rect = nil
    end

    -- Contents, Bookmarks, Close and Home now live in the metadata column
    -- beside the cover. The duplicate mini progress row is gone; the full-width
    -- page-seek slider remains below this cover/action block.
    local section_y = nav_y + dp(3)
    self:fill(M, section_y, W - 2 * M, 1, "m")
    self:text(M, section_y + dp(5), self:bcText("Quick controls", "Điều khiển nhanh"), 13, { bold = true, boxh = dp(22) })
    local grid_y = section_y + dp(27)
    local cell_w = (W - 2 * M) / cols
    local circle_d = min(show_labels and dp(42) or dp(52), max(dp(30), cell_w - dp(10)))
    local radius = floor(circle_d / 2)
    for i, item in ipairs(visible) do
        local col, row = (i - 1) % cols, floor((i - 1) / cols)
        local cx = M + col * cell_w + cell_w / 2
        local cy = grid_y + row * cell_h + (show_labels and radius + dp(2) or floor(cell_h / 2))
        local info = type(item) == "string" and QUICK_CONTROL_INFO[item] or nil
        local is_plugin = type(item) == "table"
        local active, detail, state_known = Hub.quickControlState(self, item)
        local available = Hub.quickControlAvailable(self, item)
        local icon_name = info and info.icon or (is_plugin and Icons.has(item.icon) and item.icon or "book")
        local label = info and self:bcText(info.label_en, info.label_vi) or (is_plugin and tostring(item.label or item.plugin) or "")
        local icon_inset = show_labels and dp(7) or dp(6)
        if active and available then
            self:circle(cx, cy, radius, "k")
            self:icon(cx - circle_d / 2 + icon_inset, cy - circle_d / 2 + icon_inset,
                circle_d - icon_inset * 2, icon_name, "w")
        else
            self:circle(cx, cy, radius, available and "k" or "m")
            self:circle(cx, cy, max(1, radius - dp(2)), "w")
            self:icon(cx - circle_d / 2 + icon_inset, cy - circle_d / 2 + icon_inset,
                circle_d - icon_inset * 2, icon_name, available and nil or "m")
        end
        if show_labels then
            self:text(M + col * cell_w + dp(2), cy + radius + dp(2), label, 9,
                { align = "center", boxw = cell_w - dp(4), boxh = dp(16), maxw = cell_w - dp(6), c = available and "k" or "m" })
        end
        if available then
            self:hit(M + col * cell_w, grid_y + row * cell_h, cell_w, cell_h, function() self:runControl(item) end)
        end
    end

    local after_grid_y = grid_y + rows * cell_h
    if more_h > 0 then
        self:text(M, after_grid_y, string.format(self:bcText("%d more shortcuts in Home settings", "Còn %d nút trong cài đặt Home"), #chosen - #visible), 10,
            { c = "d", boxh = more_h })
        after_grid_y = after_grid_y + more_h
    end
    local slider_y = after_grid_y + dp(2)
    if brightness_h > 0 then
        slider_y = slider_y + self:drawBrightnessSlider(M, slider_y, W - 2 * M) + dp(2)
    else
        self._brightness_slider_rect = nil
    end
    if warmth_h > 0 then
        self:drawWarmthSlider(M, slider_y, W - 2 * M)
    else
        self._warmth_slider_rect = nil
    end
    -- Close/Exit controls are now in the icon navigation row above. Keep a
    -- quiet bottom margin instead of drawing a second row of tiny text buttons.
    local footer_y = panel_h - dp(9)
    self:fill(M, footer_y, W - 2 * M, 1, "l")
    if self._rq_toast then self:drawUXToast() end
end

function ReaderDrawer:paintTo(bb)
    for _, it in ipairs(self.items or {}) do
        local ok, err = pcall(drawItem, bb, it)
        if not ok then self.paint_err = tostring(err) end
    end
end

local WeeklyPrompt = Canvas:extend{
    modal = true,
    covers_fullscreen = true,
}

function WeeklyPrompt:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local p = self.plugin
    local pad = dp(18)
    local cw = floor(sw * 0.90)
    local inner = cw - 2 * pad
    local icon_size = dp(58)
    local button_h = dp(48)
    local range = Core.shortDate(self.week.start_date) .. " – " .. Core.shortDate(self.week.end_date)
    local reader_mode = p.isReaderPassportMode and p:isReaderPassportMode() or false
    local descriptions
    if reader_mode then
        descriptions = Core.readerWeeklyObjectiveDescriptions(p:lang(), p.state and p.state.cfg)
    else
        descriptions = {
            p:t("weekly_q_pages_desc"),
            p:t("weekly_q_days_desc"),
            p:t("weekly_q_books_desc"),
            p:t("weekly_q_goals_desc"),
            p:t("weekly_q_boss_desc"),
        }
    end
    local body = "• " .. table.concat(descriptions, "\n• ")
    local invite_body = p:t(reader_mode and "weekly_reader_invite_body" or "weekly_invite_body")
    -- Reader Passport invitations contain only reading objectives. The old
    -- RPG disclaimer is irrelevant in this edition and is intentionally hidden.
    local invite_note = reader_mode and "" or p:t("weekly_invite_note")
    local title_h = Canvas.measurePara(p:t("weekly_invite_title"), 22, inner, true)
    local body_h = Canvas.measurePara(body, 14, inner, false)
    local intro_h = Canvas.measurePara(invite_body, 15, inner, false)
    local note_h = invite_note ~= "" and Canvas.measurePara(invite_note, 13, inner, false) or 0
    local range_h = Canvas.measurePara(range, 15, inner, true)
    local body_size, intro_size, note_size = 14, 15, 13
    local note_spacing = invite_note ~= "" and (dp(8) + note_h + dp(12)) or dp(10)
    local ch = pad + icon_size + dp(8) + title_h + dp(5) + range_h + dp(10)
        + intro_h + dp(8) + body_h + note_spacing + button_h + pad
    local max_h = floor(sh * 0.92)
    if ch > max_h then
        body_size, intro_size, note_size = 13, 14, 12
        icon_size = dp(48)
        body_h = Canvas.measurePara(body, body_size, inner, false)
        intro_h = Canvas.measurePara(invite_body, intro_size, inner, false)
        note_h = invite_note ~= "" and Canvas.measurePara(invite_note, note_size, inner, false) or 0
        note_spacing = invite_note ~= "" and (dp(6) + note_h + dp(10)) or dp(10)
        ch = pad + icon_size + dp(6) + title_h + dp(4) + range_h + dp(8)
            + intro_h + dp(6) + body_h + note_spacing + button_h + pad
    end
    ch = math.min(ch, max_h)
    local cx, cy = floor((sw - cw) / 2), floor((sh - ch) / 2)
    self.dimen = Geom:new{ x = cx, y = cy, w = cw, h = ch }
    local full = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    self.ges_events = {
        TapScreen = {
            GestureRange:new{ ges = "tap", range = full },
            GestureRange:new{ ges = "two_finger_tap", range = full },
        },
        TwoFingerSwipe = { GestureRange:new{ ges = "two_finger_swipe", range = full } },
        MultiSwipe = { GestureRange:new{ ges = "multiswipe", range = full } },
    }
    if Device:hasKeys() then self.key_events = { Back = { { Device.input.group.Back } } } end
    self.items, self.hits = {}, {}
    self:frame(cx, cy, cw, ch, dp(18), 4)
    self:frame(cx + dp(7), cy + dp(7), cw - dp(14), ch - dp(14), dp(13), 1)

    local y = cy + pad
    self:icon(cx + floor((cw - icon_size) / 2), y, icon_size, "calendar")
    y = y + icon_size + dp(8)
    y = y + self:para(cx + pad, y, inner, p:t("weekly_invite_title"), 22,
        { bold = true, align = "center" }) + dp(5)
    y = y + self:para(cx + pad, y, inner, range, 15,
        { bold = true, align = "center", c = "d" }) + dp(10)
    y = y + self:para(cx + pad, y, inner, invite_body, intro_size,
        { align = "center" }) + dp(8)
    y = y + self:para(cx + pad, y, inner, body, body_size, { align = "left" })
    if invite_note ~= "" then
        y = y + dp(6) + self:para(cx + pad, y + dp(6), inner, invite_note, note_size,
            { align = "center", c = "d" })
    end
    y = y + dp(10)

    local button_gap = dp(8)
    local button_w = floor((inner - button_gap) / 2)
    self:button(cx + pad, y, button_w, button_h, p:t("weekly_invite_accept"), function()
        self:choose("accept")
    end, { style = "solid", size = 14, bold = true })
    self:button(cx + pad + button_w + button_gap, y, inner - button_w - button_gap,
        button_h, p:t("weekly_invite_skip"), function()
            self:choose("skip")
        end, { style = "outline", size = 14, bold = true })
end

function WeeklyPrompt:choose(choice)
    if self.chosen then return end
    self.chosen = true
    UIManager._readquest_weekly_popup_active = nil
    UIManager:close(self, "flashui", self.dimen)
    if self.on_choice then
        local callback = self.on_choice
        self.on_choice = nil
        callback(choice)
    end
end

function WeeklyPrompt:onBack()
    -- The invitation stays open until the user explicitly accepts or skips.
    return true
end

function WeeklyPrompt:onCloseWidget()
    UIManager._readquest_weekly_popup_active = nil
    if not self.chosen then
        self.chosen = true
        local callback = self.on_choice
        self.on_choice = nil
        if callback then pcall(callback, "skip") end
    end
    self:freeScene()
    self.items, self.hits = {}, {}
end

function WeeklyPrompt:onScreenshot()
    triggerKOReaderScreenshot("ReadQuest_Weekly_Challenge")
    return true
end

function WeeklyPrompt:onTwoFingerSwipe()
    triggerKOReaderScreenshot("ReadQuest_Weekly_Challenge")
    return true
end

function WeeklyPrompt:onMultiSwipe()
    triggerKOReaderScreenshot("ReadQuest_Weekly_Challenge")
    return true
end

-- ---------------------------------------------------------------------

-- ---------------------------------------------------------------------
-- Weekly recap shown once when the app first reaches Home in a new week.
local WeeklyRecap = Canvas:extend{
    modal = true,
    covers_fullscreen = true,
}

function WeeklyRecap:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.W, self.H = sw, sh
    self.page = 1 -- 1 overview, 2 objectives, 3 books
    self.book_page = 1
    self.pad = dp(16)
    local cx, cy = dp(12), dp(12)
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    local full = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    self.ges_events = {
        TapScreen = {
            GestureRange:new{ ges = "tap", range = full },
            GestureRange:new{ ges = "two_finger_tap", range = full },
        },
        TwoFingerSwipe = { GestureRange:new{ ges = "two_finger_swipe", range = full } },
        MultiSwipe = { GestureRange:new{ ges = "multiswipe", range = full } },
    }
    if Device:hasKeys() then self.key_events = { Back = { { Device.input.group.Back } } } end
    self.card = { x = cx, y = cy, w = sw - 2 * cx, h = sh - 2 * cy }
    self:rebuild()
end

function WeeklyRecap:t(key, ...)
    return self.plugin:t(key, ...)
end

function WeeklyRecap:rebuild()
    self:resetScene()
    local d, p = self.card, self.plugin
    local report = self.report or {}
    local week = self.week or {}
    local x, y, w, h = d.x, d.y, d.w, d.h
    local pad = dp(14)
    self:frame(x, y, w, h, dp(18), 4, "w", "k")
    self:frame(x + dp(6), y + dp(6), w - dp(12), h - dp(12), dp(14), 1, "w", "k")

    local inner_x, inner_w = x + pad, w - 2 * pad
    local title = self:t("weekly_report_title")
    self:text(inner_x, y + pad, title, 20, { bold = true, align = "center", boxw = inner_w, maxw = inner_w })
    local range = Core.shortDate(week.start_date) .. " – " .. Core.shortDate(week.end_date)
    self:text(inner_x, y + pad + dp(27), range, 14, { c = "d", align = "center", boxw = inner_w })

    local status_key = "weekly_report_" .. tostring(report.status or "not_joined")
    self:frame(inner_x, y + pad + dp(48), inner_w, dp(34), dp(9), 1)
    self:text(inner_x + dp(5), y + pad + dp(48), self:t(status_key), 14,
        { bold = true, align = "center", boxw = inner_w - dp(10), boxh = dp(34), maxw = inner_w - dp(18) })

    local footer_y = y + h - dp(58)
    local content_y = y + pad + dp(91)
    if self.page == 1 then
        self:text(inner_x, content_y, self:t("weekly_report_overview"), 16, { bold = true })
        content_y = content_y + dp(28)
        local gap = dp(7)
        local box_w = (inner_w - gap) / 2
        local box_h = dp(53)
        local stats = {
            { self:t("weekly_report_pages"), Core.fmtNum(report.pages or 0) },
            { self:t("weekly_report_time"), Core.fmtTime(report.seconds or 0, self.plugin:lang()) },
            { self:t("weekly_report_days"), Core.fmtNum(report.days or 0) .. "/7" },
            { self:t("weekly_report_books"), Core.fmtNum(report.books_count or 0) },
            { self:t(report.reader_mode and "weekly_reader_report_daily_goals" or "weekly_report_daily_goals"), Core.fmtNum(report.daily_goals or 0) },
        }
        if not report.reader_mode then
            stats[#stats + 1] = { self:t("weekly_report_bosses"), Core.fmtNum(report.bosses or 0) }
        end
        for i, stat in ipairs(stats) do
            local row = math.floor((i - 1) / 2)
            local col = (i - 1) % 2
            local sx = inner_x + col * (box_w + gap)
            local sy = content_y + row * (box_h + gap)
            self:frame(sx, sy, box_w, box_h, dp(8), 1)
            self:text(sx + dp(6), sy + dp(5), stat[1], 11, { c = "d", maxw = box_w - dp(12) })
            self:text(sx + dp(6), sy + dp(22), stat[2], 16,
                { bold = true, maxw = box_w - dp(12) })
        end
        local stat_rows = math.ceil(#stats / 2)
        content_y = content_y + stat_rows * (box_h + gap) + dp(3)
        local reward_h = dp(62)
        if not report.reader_mode and content_y + reward_h < footer_y - dp(4) then
            self:frame(inner_x, content_y, inner_w, reward_h, dp(9), 1)
            self:text(inner_x + dp(9), content_y + dp(6), self:t("weekly_report_exp"), 11, { c = "d" })
            self:text(inner_x + dp(9), content_y + dp(21), Core.fmtNum(report.total_exp or 0) .. " EXP", 15, { bold = true })
            self:text(inner_x + dp(9), content_y + dp(41),
                self:t("weekly_report_reward_exp") .. ": " .. Core.fmtNum(report.reward_exp or 0),
                12, { bold = true, c = "d", maxw = inner_w - dp(18) })
        elseif report.reader_mode and content_y + dp(22) < footer_y then
            self:text(inner_x + dp(2), content_y + dp(4), self:t("weekly_reader_report_note"), 12,
                { c = "d", maxw = inner_w - dp(4) })
        end
    elseif self.page == 2 then
        self:text(inner_x, content_y, self:t("weekly_report_objectives"), 16, { bold = true })
        content_y = content_y + dp(30)
        local objectives = report.objectives or {}
        local gap = dp(6)
        local usable = math.max(dp(180), footer_y - content_y - dp(42))
        local row_h = math.min(dp(62), math.floor((usable - gap * 4) / math.max(1, #objectives)))
        for i, quest in ipairs(objectives) do
            local ry = content_y + (i - 1) * (row_h + gap)
            if ry + row_h > footer_y - dp(36) then break end
            self:frame(inner_x, ry, inner_w, row_h, dp(8), 1)
            self:text(inner_x + dp(8), ry + dp(5), self:t(quest.title_key), 13,
                { bold = true, maxw = inner_w - dp(16) })
            local current = Core.fmtNum(math.min(tonumber(quest.current) or 0, tonumber(quest.target) or 0))
            local target = Core.fmtNum(quest.target or 0)
            self:text(inner_x + dp(8), ry + dp(24), self:t("weekly_progress", current, target), 11, { c = "d" })
            local status
            -- Historical reward flags are authoritative. A legacy week may
            -- have granted a reward before the user later skipped during the
            -- enrollment migration; the report must not hide an actual payout.
            if quest.claimed and report.reader_mode then
                status = self:t("weekly_complete")
            elseif quest.claimed then
                status = self:t("weekly_report_claimed")
            elseif report.enrollment == "skipped" then
                status = self:t("weekly_report_no_reward")
            elseif report.enrollment ~= "accepted" then
                status = self:t("weekly_report_not_joined")
            elseif quest.complete then
                status = self:t("weekly_complete")
            else
                status = self:t("weekly_report_not_completed")
            end
            self:text(inner_x + dp(8), ry + dp(39), status, 11,
                { c = quest.claimed and "k" or "d", bold = quest.claimed, maxw = inner_w - dp(16) })
        end
        local chest_y = math.min(footer_y - dp(31), content_y + #objectives * (row_h + gap) + dp(2))
        if not report.reader_mode and chest_y + dp(25) < footer_y then
            local chest_key = report.chest_claimed and "weekly_report_chest_claimed" or "weekly_report_chest_missing"
            self:text(inner_x + dp(2), chest_y, self:t(chest_key), 12, { bold = true, maxw = inner_w - dp(4) })
            if report.chest_claimed and type(report.chest_loot) == "table" then
                local item_name = Core.lootDisplayName(report.chest_loot, self.plugin:lang())
                local rarity = I18N.rarityLabel(self.plugin:lang(), report.chest_loot.rarity or "common")
                local loot_y = chest_y + dp(17)
                if loot_y + dp(18) < footer_y then
                    self:text(inner_x + dp(2), loot_y,
                        self:t("weekly_report_chest_item", item_name, rarity), 11,
                        { c = "d", maxw = inner_w - dp(4) })
                end
            end
        end
    else
        self:text(inner_x, content_y, self:t("weekly_report_books_title"), 16, { bold = true })
        local books = report.books or {}
        local per_page = 4
        local pages = math.max(1, math.ceil(#books / per_page))
        self.book_page = clamp(self.book_page or 1, 1, pages)
        self:text(inner_x, content_y + dp(23), self:t("weekly_report_page", self.book_page, pages), 11, { c = "d" })
        content_y = content_y + dp(45)
        if #books == 0 then
            self:para(inner_x + dp(5), content_y + dp(20), inner_w - dp(10),
                self:t("weekly_report_no_books"), 14, { align = "center", c = "d" })
        else
            local first = (self.book_page - 1) * per_page + 1
            local last = math.min(#books, first + per_page - 1)
            local gap = dp(8)
            local row_h = math.min(dp(92), math.floor((footer_y - content_y - dp(8) - (last - first) * gap) / (last - first + 1)))
            for i = first, last do
                local book = books[i]
                local ry = content_y + (i - first) * (row_h + gap)
                self:frame(inner_x, ry, inner_w, row_h, dp(9), 1)
                self:text(inner_x + dp(8), ry + dp(7), Core.shorten(book.title, 42), 13,
                    { bold = true, maxw = inner_w - dp(16) })
                local book_stats
                if report.reader_mode then
                    book_stats = Core.fmtNum(book.pages or 0) .. " " .. self:t("unit_page")
                        .. " • " .. Core.fmtTime(book.seconds or 0, self.plugin:lang())
                else
                    book_stats = self:t("weekly_report_book_stats", book.pages or 0,
                        Core.fmtTime(book.seconds or 0, self.plugin:lang()), book.exp or 0)
                end
                self:text(inner_x + dp(8), ry + dp(29), book_stats, 11,
                    { c = "d", maxw = inner_w - dp(16) })
                if not report.reader_mode and book.boss_defeated then
                    self:text(inner_x + dp(8), ry + dp(50), self:t("weekly_report_boss_defeated"), 11,
                        { bold = true, maxw = inner_w - dp(16) })
                end
            end
        end
    end

    local button_y = footer_y + dp(5)
    local gap = dp(7)
    local bw = math.floor((inner_w - gap * 2) / 3)
    self:button(inner_x, button_y, bw, dp(42), self:t("weekly_report_prev"), function()
        if self.page == 3 and self.book_page > 1 then
            self.book_page = self.book_page - 1
        else
            self.page = math.max(1, self.page - 1)
        end
        self:refreshScene()
    end, { size = 12, style = (self.page == 1 and self.book_page == 1) and "disabled" or "outline" })
    self:button(inner_x + bw + gap, button_y, bw, dp(42), self:t("weekly_report_close"), function()
        self:dismiss()
    end, { size = 12, style = "solid", bold = true })
    local books = report.books or {}
    local book_pages = math.max(1, math.ceil(#books / 4))
    local can_next = self.page < 2 or (self.page == 2) or (self.page == 3 and self.book_page < book_pages)
    self:button(inner_x + 2 * (bw + gap), button_y, inner_w - 2 * (bw + gap), dp(42), self:t("weekly_report_next"), function()
        if self.page < 3 then self.page = self.page + 1
        elseif self.book_page < book_pages then self.book_page = self.book_page + 1 end
        self:refreshScene()
    end, { size = 12, style = can_next and "outline" or "disabled" })
end

function WeeklyRecap:refreshScene()
    self:rebuild()
    UIManager:setDirty(self, "partial")
end

function WeeklyRecap:dismiss()
    if self.dismissed then return end
    self.dismissed = true
    UIManager._readquest_weekly_popup_active = nil
    UIManager:close(self, "flashui", self.dimen)
    if self.on_close then
        local cb = self.on_close
        self.on_close = nil
        cb()
    end
end

function WeeklyRecap:onBack()
    self:dismiss()
    return true
end

function WeeklyRecap:onTapEmpty()
    return true
end

function WeeklyRecap:onScreenshot()
    triggerKOReaderScreenshot("ReadQuest_Weekly_Report", self.plugin:lang())
    return true
end

function WeeklyRecap:onTwoFingerSwipe()
    triggerKOReaderScreenshot("ReadQuest_Weekly_Report", self.plugin:lang())
    return true
end

function WeeklyRecap:onMultiSwipe()
    triggerKOReaderScreenshot("ReadQuest_Weekly_Report", self.plugin:lang())
    return true
end

function WeeklyRecap:onCloseWidget()
    UIManager._readquest_weekly_popup_active = nil
    if not self.dismissed then
        self.dismissed = true
        local callback = self.on_close
        self.on_close = nil
        if callback then pcall(callback) end
    end
    self:freeScene()
    self.items, self.hits = {}, {}
end

-- Toast "+10 EXP" góc phải dưới
-- ---------------------------------------------------------------------
local Toast = WidgetContainer:extend{ toast = true }

function Toast:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local padx, pady = dp(7), dp(3)
    local isz = dp(15)
    self.main_tw = TextWidget:new{
        text = tostring(self.text or ""), face = Font:getFace("tfont", 14), fgcolor = COL.k,
    }
    local mw, mh = self.main_tw:getSize().w, self.main_tw:getSize().h
    local dw, dh = 0, 0
    if self.detail and self.detail ~= "" then
        self.detail_tw = TextWidget:new{
            text = tostring(self.detail), face = Font:getFace("cfont", 13), fgcolor = COL.d,
            max_width = floor(sw * 0.7),
        }
        dw, dh = self.detail_tw:getSize().w, self.detail_tw:getSize().h
    end
    self.isz = isz
    self.padx, self.pady = padx, pady
    self.mw, self.mh, self.dw, self.dh = mw, mh, dw, dh
    local w = padx + isz + dp(4) + mw + (dw > 0 and (dp(8) + dw) or 0) + padx
    local h = max(mh, dh, isz) + 2 * pady
    self.dimen = Geom:new{ x = sw - w - dp(3), y = sh - h - dp(2), w = w, h = h }
end

function Toast:paintTo(bb)
    local d = self.dimen
    local x, y, w, h = d.x, d.y, d.w, d.h
    bb:paintRect(x, y, w, h, COL.w)
    bb:paintRect(x, y, w, 1, COL.k)
    bb:paintRect(x, y, 1, h, COL.k)
    local ix = x + self.padx
    Icons.draw(bb, "star", ix, y + floor((h - self.isz) / 2), self.isz)
    local tx = ix + self.isz + dp(4)
    self.main_tw:paintTo(bb, tx, y + floor((h - self.mh) / 2))
    if self.detail_tw then
        self.detail_tw:paintTo(bb, tx + self.mw + dp(8), y + floor((h - self.dh) / 2))
    end
end

function Toast:onCloseWidget()
    if self.main_tw and self.main_tw.free then pcall(self.main_tw.free, self.main_tw) end
    if self.detail_tw and self.detail_tw.free then pcall(self.detail_tw.free, self.detail_tw) end
end




return {
    Hub = Hub, ReaderDrawer = ReaderDrawer,
    Popup = Popup, WeeklyPrompt = WeeklyPrompt, WeeklyRecap = WeeklyRecap, Toast = Toast,
    Canvas = Canvas, showUXMessage = showUXTransientMessage, showUXConfirm = showUXConfirm,
}
