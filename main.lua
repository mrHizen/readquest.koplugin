--[[--
ReadQuest 3.6.37 — Focus statistics block shifted left
]]

local DataStorage = require("datastorage")
local Device = require("device")
local Dispatcher = require("dispatcher")
local Event = require("ui/event")
local InfoMessage = require("ui/widget/infomessage")
local ButtonDialog = require("ui/widget/buttondialog")
local logger = require("logger")
local DateTimeWidget = require("ui/widget/datetimewidget")
local LuaSettings = require("luasettings")
local DocSettings = require("docsettings")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")

local Core = require("readquest_core")
local I18N = require("readquest_i18n")
local Icons = require("readquest_icons")
local UI = require("readquest_ui")

local SETTINGS_FILE = DataStorage:getSettingsDir() .. "/readquest.lua"

local function rqInvalidateReaderPassportStatusCache(plugin)
    if plugin then plugin._rq_reader_passport_status_cache = nil end
    UIManager._readquest_reader_passport_status_cache = nil
end

-- ReadQuest is now a Reader-only plugin. Keep reading records and Reader
-- features, but permanently discard the old RPG progression and its data.
-- KOReader Statistics, DocSettings, book files and the user's library are never
-- opened for writing by this migration.
local function copyTrueFlags(source)
    local out = {}
    if type(source) == "table" then
        for key, value in pairs(source) do
            if value then out[key] = true end
        end
    end
    return out
end

local RQ_RPG_ONLY_FIELDS = {
    exp = true, xp = true, experience = true, reward_exp = true,
    loot = true, items = true, rewards = true,
    boss = true, bosses = true, defeated = true,
    skill_points = true, skill_points_earned = true,
    skill_points_spent = true, skills = true,
    rank = true, level = true, rarity = true,
    achievements = true, ach = true, streak = true,
    best_streak = true, last_goal_date = true,
    night_pages = true, dawn_pages = true,
    chest_claimed = true, boss_claimed = true,
}

local function stripRpgFields(record)
    if type(record) ~= "table" then return end
    for key in pairs(RQ_RPG_ONLY_FIELDS) do record[key] = nil end
end

local function stripReadingExpFields(buckets)
    if type(buckets) ~= "table" then return end
    for _, bucket in pairs(buckets) do
        if type(bucket) == "table" then
            stripRpgFields(bucket)
            if type(bucket.books) == "table" then
                for _, book in pairs(bucket.books) do stripRpgFields(book) end
            end
        end
    end
end

local function stripGamerData(state)
    if type(state) ~= "table" then return state end
    local old_cfg = type(state.cfg) == "table" and state.cfg or {}
    local reader_cfg = {}
    for key, default_value in pairs(Core.DEFAULT_CFG or {}) do
        if old_cfg[key] ~= nil then
            reader_cfg[key] = old_cfg[key]
        else
            reader_cfg[key] = default_value
        end
    end
    -- Preserve only the config schema version in addition to Reader settings.
    reader_cfg.ver = tonumber(old_cfg.ver) or 2
    reader_cfg.experience_mode = "reader_passport"
    state.cfg = reader_cfg

    -- Reading totals, daily buckets, session history, plans and collection
    -- metadata are shared reading features and remain available.
    local allowed = {
        cfg = true, pages = true, seconds = true, today = true,
        days = true, months = true, years = true, sessions = true,
        session_seq = true, reading_plan = true, book_collection = true,
        reader_passport_reset_at = true,
        reader_passport_imported_at = true,
        reader_passport_imported_total_pages = true,
        reader_passport_imported_daily_pages = true,
        reader_daily_pages_since_reset = true,
        reader_awards_seen = true, reader_awards_initialized = true,
        reader_awards_suppress_backfill = true,
        reader_awards_page_milestones_v2_migrated = true,
        reader_passport_excluded_books = true,
        reader_passport_source_formats = true,
        reader_passport_imported_source_signature = true, weekly = true,
        reader_profile_screensaver_backup = true,
    }
    for key in pairs(state) do
        if not allowed[key] then state[key] = nil end
    end

    state.pages = math.max(0, tonumber(state.pages) or 0)
    state.seconds = math.max(0, tonumber(state.seconds) or 0)
    if type(state.today) ~= "table" then state.today = { date = "", pages = 0, done = false } end
    stripRpgFields(state.today)
    state.today.date = type(state.today.date) == "string" and state.today.date or ""
    state.today.pages = math.max(0, tonumber(state.today.pages) or 0)
    state.today.done = state.today.done == true

    state.days = type(state.days) == "table" and state.days or {}
    state.months = type(state.months) == "table" and state.months or {}
    state.years = type(state.years) == "table" and state.years or {}
    stripReadingExpFields(state.days)
    stripReadingExpFields(state.months)
    stripReadingExpFields(state.years)

    state.sessions = type(state.sessions) == "table" and state.sessions or {}
    local clean_sessions = {}
    local session_fields = {
        id = true, started_at = true, ended_at = true, date = true,
        book_key = true, book_title = true, pages = true, seconds = true,
        start_page = true, end_page = true,
    }
    for _, session in ipairs(state.sessions) do
        if type(session) == "table" then
            local clean = {}
            for key in pairs(session_fields) do
                if session[key] ~= nil then clean[key] = session[key] end
            end
            clean.pages = math.max(0, tonumber(clean.pages) or 0)
            clean.seconds = math.max(0, tonumber(clean.seconds) or 0)
            if clean.book_key or clean.pages > 0 or clean.seconds > 0 then
                clean_sessions[#clean_sessions + 1] = clean
            end
        end
    end
    state.sessions = clean_sessions
    state.session_seq = math.max(0, tonumber(state.session_seq) or 0)

    state.reader_passport_reset_at = math.max(0, tonumber(state.reader_passport_reset_at) or 0)
    state.reader_passport_imported_at = math.max(0, tonumber(state.reader_passport_imported_at) or 0)
    state.reader_passport_imported_total_pages = math.max(0, math.floor(tonumber(state.reader_passport_imported_total_pages) or 0))
    if type(state.reader_passport_imported_daily_pages) ~= "table" then
        state.reader_passport_imported_daily_pages = {}
    else
        for date, pages in pairs(state.reader_passport_imported_daily_pages) do
            if type(date) ~= "string" or not date:match("^%d%d%d%d%-%d%d%-%d%d$") then
                state.reader_passport_imported_daily_pages[date] = nil
            else
                state.reader_passport_imported_daily_pages[date] = math.max(0, math.floor(tonumber(pages) or 0))
            end
        end
    end
    state.reader_daily_pages_since_reset = type(state.reader_daily_pages_since_reset) == "table"
        and state.reader_daily_pages_since_reset or {}
    state.reader_awards_seen = copyTrueFlags(state.reader_awards_seen)
    state.reader_awards_initialized = state.reader_awards_initialized == true
    state.reader_awards_suppress_backfill = state.reader_awards_suppress_backfill == true
    state.reader_awards_page_milestones_v2_migrated = state.reader_awards_page_milestones_v2_migrated == true
    state.reader_passport_excluded_books = copyTrueFlags(state.reader_passport_excluded_books)
    state.reader_passport_source_formats = copyTrueFlags(state.reader_passport_source_formats)
    if not next(state.reader_passport_source_formats) then state.reader_passport_source_formats = nil end
    state.reader_passport_imported_source_signature = type(state.reader_passport_imported_source_signature) == "string"
        and state.reader_passport_imported_source_signature or nil
    if type(state.reader_profile_screensaver_backup) ~= "table" then
        state.reader_profile_screensaver_backup = nil
    end

    -- Only Reader-specific weekly enrollment and recap data survive. Legacy
    -- Gamer invitations, XP claims, chest/boss rewards and recap flags are
    -- removed so they can never trigger after an upgrade.
    local old_weekly = type(state.weekly) == "table" and state.weekly or {}
    local weekly = {
        weeks = {},
        reader_recap_seen = copyTrueFlags(old_weekly.reader_recap_seen),
    }
    local keep_week_fields = {
        "reader_enrollment", "reader_accepted_at", "reader_skipped_at",
        "reader_challenge_completed_at", "reader_report_pending",
    }
    for week_key, record in pairs(type(old_weekly.weeks) == "table" and old_weekly.weeks or {}) do
        if type(week_key) == "string" and type(record) == "table" then
            local clean = {}
            for _, field in ipairs(keep_week_fields) do
                if record[field] ~= nil then clean[field] = record[field] end
            end
            if type(record.reader_claimed) == "table" then
                clean.reader_claimed = copyTrueFlags(record.reader_claimed)
            end
            if next(clean) then weekly.weeks[week_key] = clean end
        end
    end
    state.weekly = weekly
    return state
end


-- Reader Passport source formats are user-selectable. The default is ALL
-- document types KOReader can open, including comics and image-based books.
-- DocumentRegistry is the runtime source of truth; the static table is a
-- compatibility fallback for older or customized KOReader builds.
local RQ_PASSPORT_FORMAT_GROUPS = {
    { key = "ebooks", en = "E-books", vi = "Sách điện tử",
      formats = { "epub", "epub3", "mobi", "fb2", "pdb", "prc", "azw" } },
    { key = "fixed", en = "PDF, fixed-layout & comics", vi = "PDF, tài liệu cố định & truyện tranh",
      formats = { "pdf", "xps", "djvu", "djv", "cbz", "cbr", "cbt" } },
    { key = "documents", en = "Documents & text", vi = "Tài liệu & văn bản",
      formats = { "doc", "docx", "rtf", "html", "htmlz", "htm", "xhtml", "txt", "md", "chm", "xml" } },
    { key = "archives", en = "Archives", vi = "Tệp lưu trữ",
      formats = { "zip", "rar", "tar" } },
    { key = "images", en = "Images", vi = "Hình ảnh",
      formats = { "jpg", "jpeg", "png", "tif", "tiff", "gif", "svg", "hdp", "j2k", "jp2", "jxr", "pam", "pbm", "pgm", "pnm", "ppm", "wdp" } },
}

local function rqBookFileExtension(path)
    local clean = tostring(path or ""):gsub("[?#].*$", "")
    local ext = clean:match("%.([^./\\]+)$")
    return ext and ext:lower() or ""
end

local function rqNormalizeFileFormat(value)
    local format = tostring(value or ""):lower():gsub("^%.", "")
    if format:find("/", 1, true) then format = format:match("/([^/]+)$") or format end
    format = format:gsub("[^%w]+$", "")
    if format:match("^[a-z0-9]+$") then return format end
    return ""
end

local function rqPassportBookKey(title, author)
    local t = tostring(title or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local a = tostring(author or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    return t .. "\31" .. a
end

-- Create the plugin class before attaching the selectable-source methods.
-- A bare `local ReadQuest` is still nil in Lua; `function ReadQuest:method()`
-- would therefore index nil while KOReader loads this module. The class must
-- already be a table at the point these methods are declared.
local ReadQuest = WidgetContainer:extend{
    name = "readquest",
    is_doc_only = false,
}

function ReadQuest:getReaderPassportSourceFormatOptions()
    local runtime_extensions, registry_available = {}, false
    -- KOReader's DocumentRegistry exposes the extensions actually registered
    -- on this device. Use that list so the selector does not offer dead formats.
    local ok_registry, registry = pcall(require, "document/documentregistry")
    if ok_registry and type(registry) == "table" and type(registry.getExtensions) == "function" then
        local ok_ext, extension_map = pcall(registry.getExtensions, registry)
        if ok_ext and type(extension_map) == "table" and next(extension_map) then
            registry_available = true
            for ext in pairs(extension_map) do
                ext = rqNormalizeFileFormat(ext)
                if ext ~= "" then runtime_extensions[ext] = true end
            end
        end
    end

    local groups, known = {}, {}
    for _, definition in ipairs(RQ_PASSPORT_FORMAT_GROUPS) do
        local group = { key = definition.key, en = definition.en, vi = definition.vi, formats = {} }
        for _, ext in ipairs(definition.formats) do
            if (not registry_available or runtime_extensions[ext]) and not known[ext] then
                known[ext] = true
                group.formats[#group.formats + 1] = ext
            end
        end
        if #group.formats > 0 then groups[#groups + 1] = group end
    end

    -- Add any registered extensions not covered by the translated groups.
    if registry_available then
        local extra = {}
        for ext in pairs(runtime_extensions) do
            if not known[ext] then
                known[ext] = true
                extra[#extra + 1] = ext
            end
        end
        table.sort(extra)
        if #extra > 0 then
            groups[#groups + 1] = {
                key = "other", en = "Other KOReader formats", vi = "Định dạng KOReader khác",
                formats = extra,
            }
        end
    end

    local total = 0
    for _, group in ipairs(groups) do
        table.sort(group.formats)
        total = total + #group.formats
    end
    return groups, total
end

function ReadQuest:getReaderPassportSourceSignature()
    local selected = type(self.state) == "table" and self.state.reader_passport_source_formats or nil
    if type(selected) ~= "table" or not next(selected) then return "all" end
    local keys = {}
    for ext, enabled in pairs(selected) do
        if enabled then keys[#keys + 1] = rqNormalizeFileFormat(ext) end
    end
    table.sort(keys)
    return table.concat(keys, ",")
end

function ReadQuest:isReaderPassportSourceEnabled(path, format_hint)
    local selected = type(self.state) == "table" and self.state.reader_passport_source_formats or nil
    if type(selected) ~= "table" or not next(selected) then return true end
    local format = rqNormalizeFileFormat(format_hint)
    if format == "" then format = rqBookFileExtension(path) end
    return format ~= "" and selected[format] == true or false
end

function ReadQuest:rebuildReaderPassportImportBaseline(history)
    if type(self.state) ~= "table" then return false end
    history = type(history) == "table" and history or nil
    local imported_days = {}
    local live_delta = {}
    local stats_days = history and history.days or {}
    local reset_at = math.max(0, tonumber(self.state.reader_passport_reset_at) or 0)
    local reset_date = reset_at > 0 and os.date("%Y-%m-%d", reset_at) or nil
    for date, bucket in pairs(self.state.days or {}) do
        if type(date) == "string" and date:match("^%d%d%d%d%-%d%d%-%d%d$")
            and (not reset_date or date >= reset_date) and type(bucket) == "table" then
            local sidecar_pages, has_book_details = 0, false
            if type(bucket.books) == "table" and next(bucket.books) then
                has_book_details = true
                for book_key, item in pairs(bucket.books) do
                    if type(item) == "table" and self:isReaderPassportSourceEnabled(book_key, item.file_format) then
                        sidecar_pages = sidecar_pages + math.max(0, tonumber(item.pages) or 0)
                    end
                end
            elseif self:isReaderPassportSourceEnabled(nil, nil) then
                -- Old aggregate-only buckets have no safe file-format identity;
                -- they are included only when the user selected All formats.
                sidecar_pages = math.max(0, tonumber(bucket.pages) or 0)
            end
            local stats_pages = math.max(0, tonumber(stats_days[date] and stats_days[date].pages) or 0)
            local delta = math.max(0, sidecar_pages - stats_pages)
            if delta > 0 then live_delta[date] = delta end
        end
    end
    for date, day in pairs(stats_days) do
        if type(date) == "string" and date:match("^%d%d%d%d%-%d%d%-%d%d$") then
            imported_days[date] = math.max(0, math.floor(tonumber(day.pages) or 0))
        end
    end
    self.state.reader_passport_imported_at = history and tonumber(history.imported_at) or 0
    self.state.reader_passport_imported_total_pages = history and math.max(0, math.floor(tonumber(history.total_pages) or 0)) or 0
    self.state.reader_passport_imported_daily_pages = imported_days
    self.state.reader_daily_pages_since_reset = live_delta
    self.state.reader_passport_imported_source_signature = self:getReaderPassportSourceSignature()
    rqInvalidateReaderPassportStatusCache(self)
    self.dirty = true
    return true
end

function ReadQuest:setReaderPassportSourceFormats(selected_formats)
    if type(self.state) ~= "table" then return false, "Reader profile is unavailable" end
    local groups, total = self:getReaderPassportSourceFormatOptions()
    local available = {}
    for _, group in ipairs(groups) do
        for _, ext in ipairs(group.formats) do available[ext] = true end
    end
    local normalized, count = {}, 0
    if type(selected_formats) == "table" then
        for ext, enabled in pairs(selected_formats) do
            ext = rqNormalizeFileFormat(ext)
            if enabled and available[ext] then normalized[ext] = true; count = count + 1 end
        end
    end
    if type(selected_formats) ~= "table" or count >= total then
        normalized = nil -- nil is the compact, forward-compatible All setting.
    elseif count == 0 then
        return false, "Select at least one file format"
    end
    local function signature(value)
        if type(value) ~= "table" or not next(value) then return "all" end
        local keys = {}
        for ext, enabled in pairs(value) do if enabled then keys[#keys + 1] = ext end end
        table.sort(keys)
        return table.concat(keys, ",")
    end
    if signature(self.state.reader_passport_source_formats) == signature(normalized) then return true, false end

    self.state.reader_passport_source_formats = normalized
    self._rq_passport_history_cache = nil
    rqInvalidateReaderPassportStatusCache(self)
    local ok_history, history = pcall(self.readKoreaderPassportHistory, self, true)
    self:rebuildReaderPassportImportBaseline(ok_history and type(history) == "table" and history.imported_at and history or nil)

    -- Changing source formats is a profile recalculation, not a new achievement
    -- event. Quietly mark already-unlocked awards so no historical popup burst
    -- occurs when the user saves a format selection.
    if UI and UI.Hub and type(UI.Hub.getReaderPassportStatus) == "function" then
        local ok_status, status = pcall(UI.Hub.getReaderPassportStatus, self, true)
        if ok_status and type(status) == "table" and type(status.awards) == "table" then
            self.state.reader_awards_seen = copyTrueFlags(self.state.reader_awards_seen)
            for _, award in ipairs(status.awards) do
                if award.unlocked then self.state.reader_awards_seen[award.id] = true end
            end
            self.state.reader_awards_initialized = true
            self.state.reader_awards_suppress_backfill = false
        end
    end
    rqInvalidateReaderPassportStatusCache(self)
    self.dirty = true
    self:save()
    return true, true
end

-- Plugin instances are recreated when KOReader moves between ReaderUI and
-- FileManager. Keep this process-wide so the startup dashboard is never
-- reopened on every book close (which used to cover and dismiss the recap).
local READQUEST_STARTUP_HOME_OPENED = UIManager._readquest_startup_home_opened == true
local SESSION_SUMMARY_PENDING = UIManager._readquest_session_summary_pending
local SESSION_SUMMARY_TIMER = UIManager._readquest_session_summary_timer

local function markReadQuestHomeOpened()
    READQUEST_STARTUP_HOME_OPENED = true
    UIManager._readquest_startup_home_opened = true
end

-- ReadQuest keeps its already-rendered Home widget underneath ReaderUI while
-- a book is open. On return, promote that same widget instead of destroying
-- and rebuilding a large Canvas scene (cover decoding + library metadata).
local function rqPromoteWidgetToTop(widget)
    if not widget then return false end
    local stack = UIManager._window_stack
    local found = false
    if type(stack) == "table" then
        for index, window in ipairs(stack) do
            local current = window and (window.widget or window)
            if current == widget then
                found = true
                if index < #stack then
                    local entry = table.remove(stack, index)
                    table.insert(stack, entry)
                end
                break
            end
        end
    end
    if not found then
        local shown = false
        if type(UIManager.isWidgetShown) == "function" then
            local ok, value = pcall(UIManager.isWidgetShown, UIManager, widget)
            shown = ok and value == true
        end
        if not shown then
            local ok = pcall(UIManager.show, UIManager, widget, "flashui")
            if not ok then return false end
        end
    end
    pcall(UIManager.setDirty, UIManager, widget, "flashui")
    return true
end

local function rqCurrentFileManagerPlugin()
    local module = package.loaded["apps/filemanager/filemanager"]
    if not module then
        local ok, loaded = pcall(require, "apps/filemanager/filemanager")
        if ok then module = loaded end
    end
    local fm = module and module.instance
    return fm and fm.readquest or nil
end

local function rqReaderDocumentIsOpen()
    local module = package.loaded["apps/reader/readerui"]
    local reader = module and module.instance
    return reader ~= nil and reader.document ~= nil
end

-- KOReader's default "Opening file..." InfoMessage forces a full repaint
-- before DocumentRegistry starts loading the document. ReadQuest can suppress
-- just that temporary notice while preserving KOReader's nextTick/coroutine
-- loading path and all error/password dialogs.
-- Hide only KOReader's short-lived "Opening file..." InfoMessage and skip
-- the matching forced repaint. The native document coroutine and all error,
-- password, and unsupported-file dialogs remain untouched.
local function rqInstallNativeOpeningNoticeSuppression()
    -- The ReaderUI broadcasts ShowingReader immediately before it calls
    -- showReaderCoroutine(). onShowingReader() arms a one-shot token, so we
    -- only intercept the native zero-timeout "Opening file..." InfoMessage
    -- during that exact transition. We do not wrap ReaderUI's coroutine
    -- method: doing so is unnecessary and can conflict with other plugins.
    local current_show = UIManager.show
    if type(current_show) == "function"
        and UIManager._readquest_open_notice_show_wrapper ~= current_show then
        local original_show = current_show
        local wrapped_show = function(manager, widget, ...)
            if manager._readquest_suppress_next_open_notice
                and type(widget) == "table"
                and tonumber(widget.timeout) == 0
                and type(widget.text) == "string"
                and type(widget.movable) == "table" then
                manager._readquest_suppress_next_open_notice = nil
                manager._readquest_skip_open_forced_repaint = true
                manager._readquest_suppressed_open_notice_count =
                    (tonumber(manager._readquest_suppressed_open_notice_count) or 0) + 1
                manager._readquest_open_notice_suppressed = true
                return widget
            end
            return original_show(manager, widget, ...)
        end
        UIManager.show = wrapped_show
        UIManager._readquest_open_notice_show_wrapper = wrapped_show
    end

    local current_repaint = UIManager.forceRePaint
    if type(current_repaint) == "function"
        and UIManager._readquest_open_notice_repaint_wrapper ~= current_repaint then
        local original_repaint = current_repaint
        local wrapped_repaint = function(manager, ...)
            if manager._readquest_skip_open_forced_repaint then
                manager._readquest_skip_open_forced_repaint = nil
                return
            end
            return original_repaint(manager, ...)
        end
        UIManager.forceRePaint = wrapped_repaint
        UIManager._readquest_open_notice_repaint_wrapper = wrapped_repaint
    end

    return type(UIManager.show) == "function"
        and type(UIManager.forceRePaint) == "function"
end

local function rqIsAppExiting()
    return UIManager._exit_code ~= nil or UIManager._readquest_exiting == true
        or UIManager._simpleui_exiting == true
end

-- The FileManager created by ReaderUI:onHome() is covered by the parked Home.
-- Its directory scan can therefore wait until the user actually closes Home.
local function rqInstallLazyFileChooserPatch()
    local ok, FileChooser = pcall(require, "ui/widget/filechooser")
    if not ok or type(FileChooser) ~= "table" then return false end
    if FileChooser._readquest_lazy_listing_patched then return true end
    local original_init = FileChooser.init
    local original_refresh = FileChooser.refreshPath
    if type(original_init) ~= "function" or type(original_refresh) ~= "function" then return false end
    FileChooser._readquest_original_refreshPath = original_refresh
    FileChooser.init = function(fc, ...)
        if UIManager._readquest_lazy_listing_pending and fc and fc.name == "filemanager" then
            UIManager._readquest_lazy_listing_pending = nil
            fc._readquest_lazy_listing = true
            local previous_refresh = fc.refreshPath
            fc.refreshPath = function() end
            local result = { pcall(original_init, fc, ...) }
            fc.refreshPath = previous_refresh
            if not result[1] then error(result[2], 0) end
            return result[2]
        end
        return original_init(fc, ...)
    end
    -- Also cover an existing FileChooser that is reused rather than rebuilt.
    FileChooser.refreshPath = function(fc, ...)
        if UIManager._readquest_lazy_listing_pending and fc and fc.name == "filemanager" then
            UIManager._readquest_lazy_listing_pending = nil
            fc._readquest_lazy_listing = true
            return
        end
        return original_refresh(fc, ...)
    end
    FileChooser._readquest_lazy_listing_patched = true
    return true
end

local function rqMaterializeLazyFileManagerListing()
    UIManager._readquest_lazy_listing_pending = nil
    local plugin = rqCurrentFileManagerPlugin()
    local fm = plugin and plugin.ui
    local chooser = fm and fm.file_chooser
    if not (chooser and chooser._readquest_lazy_listing) then return false end
    chooser._readquest_lazy_listing = nil
    local original = package.loaded["ui/widget/filechooser"]
        and package.loaded["ui/widget/filechooser"]._readquest_original_refreshPath
    if type(original) == "function" then
        local ok = pcall(original, chooser)
        if ok then return true end
    end
    local ok = pcall(chooser.refreshPath, chooser)
    return ok
end

-- CloseDocument/FlushSettings/CloseWidget are called inside ReaderUI's close
-- stack. Keep the state dirty in memory and flush once after Home is visible.
local function rqSchedulePostCloseSave(owner)
    local generation = (tonumber(UIManager._readquest_post_close_generation) or 0) + 1
    UIManager._readquest_post_close_generation = generation
    UIManager._readquest_close_transition = true
    UIManager:nextTick(function()
        if UIManager._readquest_post_close_generation ~= generation then return end
        UIManager._readquest_close_transition = nil
        local function flush_after_paint()
            if UIManager._readquest_post_close_generation ~= generation then return end
            UIManager._readquest_post_close_timer = nil
            local target = rqCurrentFileManagerPlugin() or owner
            local shared = UIManager._readquest_state_store
            if type(shared) == "table" and shared.path == SETTINGS_FILE then
                target.settings = shared.settings or target.settings
                target.state = shared.state or target.state
                target._rq_state_store = shared
                target.dirty = target.dirty == true or shared.dirty == true
            end
            if target and target.dirty then
                local ok, err = pcall(target.save, target, true)
                if not ok and logger and logger.warn then
                    pcall(logger.warn, "ReadQuest: deferred close save failed", tostring(err))
                end
            end
        end
        local old_timer = UIManager._readquest_post_close_timer
        if old_timer then pcall(UIManager.unschedule, UIManager, old_timer) end
        UIManager._readquest_post_close_timer = flush_after_paint
        local scheduled = pcall(UIManager.scheduleIn, UIManager, 0.35, flush_after_paint)
        if not scheduled then
            UIManager._readquest_post_close_timer = nil
            flush_after_paint()
        end
    end)
end


-- Book opening intentionally uses KOReader's native loading flow. ReadQuest does
-- not replace the native InfoMessage or attach progress callbacks: rebuilding a
-- custom Canvas for every engine progress event caused extra e-ink refreshes and
-- delayed the actual ReaderUI presentation.

-- Install the same open-book mark used by the ReadQuest Home logo as a
-- KOReader user icon. Older KOReader builds may not ship the "book.opened"
-- material glyph, which otherwise renders the generic missing-icon triangle.
local function ensureReadQuestReaderIcon()
    local ok, path_or_err = pcall(function()
        local data_dir = DataStorage:getDataDir()
        local icon_dir = data_dir .. "/icons"
        local lfs_ok, lfs = pcall(require, "libs/libkoreader-lfs")
        if lfs_ok and lfs.attributes(icon_dir, "mode") ~= "directory" then
            pcall(lfs.mkdir, icon_dir)
        end
        local icon_path = icon_dir .. "/readquest-book.svg"
        local existing = io.open(icon_path, "r")
        if existing then
            existing:close()
        else
            local file, err = io.open(icon_path, "w")
            if not file then error(err or "cannot create ReadQuest icon") end
            file:write([[
<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">
  <path fill="#000" d="M10 26 47 34 47 72 10 64Z M90 26 53 34 53 72 90 64Z M6 68 47 77 53 77 94 68 94 75 53 84 47 84 6 75Z"/>
  <path fill="none" stroke="#fff" stroke-width="3.5" stroke-linecap="round" d="M18 38 40 42 M18 47 40 51 M18 56 40 60 M82 38 60 42 M82 47 60 51 M82 56 60 60"/>
</svg>
]])
            file:close()
        end

        -- IconWidget snapshots its search directories when first required.
        -- On some KOReader builds that happens before plugins are loaded, so
        -- adding /icons afterwards is not enough. Route only our unique icon
        -- name directly to the user SVG while leaving every other icon alone.
        local icon_widget_ok, IconWidget = pcall(require, "ui/widget/iconwidget")
        if icon_widget_ok and type(IconWidget) == "table" and not IconWidget._readquest_icon_patch then
            local original_init = IconWidget.init
            IconWidget.init = function(widget, ...)
                if widget and widget.icon == "readquest-book" and not widget.image then
                    widget.file = icon_path
                    return
                end
                if type(original_init) == "function" then
                    return original_init(widget, ...)
                end
            end
            IconWidget._readquest_icon_patch = true
        end
        return icon_path
    end)
    if not ok then
        logger.warn("ReadQuest: unable to install ReaderMenu icon", path_or_err)
        return false
    end
    return true
end

-- Đưa plugin ra trực tiếp menu "Công cụ" (tools) thay vì "Công cụ khác" (more_tools)
local function registerInToolsMenu()
    for _, modname in ipairs({ "ui/elements/reader_menu_order", "ui/elements/filemanager_menu_order" }) do
        local ok, order = pcall(require, modname)
        if ok and type(order) == "table" and type(order.tools) == "table" then
            local exists = false
            for _, k in ipairs(order.tools) do
                if k == "readquest" then exists = true break end
            end
            if not exists then
                table.insert(order.tools, 1, "readquest")
            end
        end
    end
end

function ReadQuest:installReaderMenuTab()
    local ok, ReaderMenu = pcall(require, "apps/reader/modules/readermenu")
    if not ok or type(ReaderMenu) ~= "table" or type(ReaderMenu.setUpdateItemTable) ~= "function" then
        return false
    end
    if ReaderMenu._readquest_reader_tab_patch then return true end

    local function getReadQuest(reader_menu)
        local reader_ui = reader_menu and reader_menu.ui
        local plugin = reader_ui and reader_ui.readquest
        if type(plugin) == "table" then return plugin end
        local loader_ok, loader = pcall(require, "pluginloader")
        if loader_ok and type(loader) == "table" then
            if type(loader.getPluginInstance) == "function" then
                local instance_ok, instance = pcall(loader.getPluginInstance, loader, "readquest")
                if instance_ok and type(instance) == "table" then return instance end
            end
            if type(loader.loaded_plugins) == "table" and type(loader.loaded_plugins.readquest) == "table" then
                return loader.loaded_plugins.readquest
            end
        end
        return nil
    end

    local function closeReaderMenu(reader_menu)
        if type(reader_menu.onTapCloseMenu) == "function" then
            pcall(reader_menu.onTapCloseMenu, reader_menu)
        elseif reader_menu.menu_container and type(reader_menu.onCloseReaderMenu) == "function" then
            pcall(reader_menu.onCloseReaderMenu, reader_menu)
        end
    end

    local function goReadQuestHome(reader_menu)
        -- PluginLoader wraps on* handlers in callable HandlerSandbox objects;
        -- they are not Lua functions. Dispatch the registered action instead
        -- of testing type(plugin.onReadQuestHome) == "function".
        local ok, result = pcall(function()
            Dispatcher:execute({ readquest_home = true })
        end)
        if not ok then
            local plugin = getReadQuest(reader_menu)
            if plugin and type(plugin.notify) == "function" then
                plugin:notify("ReadQuest: " .. tostring(result), 4)
            else
                UIManager:show(InfoMessage:new{ text = "ReadQuest: " .. tostring(result), timeout = 4 })
            end
            return false
        end
        return result ~= false
    end

    local original = ReaderMenu.setUpdateItemTable
    ReaderMenu.setUpdateItemTable = function(reader_menu, ...)
        local result = original(reader_menu, ...)
        local tabs = reader_menu.tab_item_table
        if type(tabs) ~= "table" then return result end
        for _, tab in ipairs(tabs) do
            if type(tab) == "table" and tab._readquest_reader_panel then
                return result
            end
        end

        -- Keep a native ReadQuest tab available for keyboard/manual menu access.
        -- Its only action is the same direct Home operation used by Tools.
        local plugin = getReadQuest(reader_menu)
        local language = plugin and type(plugin.lang) == "function" and plugin:lang() or "en"
        local tab = {
            _readquest_reader_panel = true,
            icon = "readquest-book", -- custom KOReader glyph matching the ReadQuest Home logo.
            remember = false,
            {
                text = "↗  " .. (language == "vi" and "Thoát" or "Exit"),
                callback = function()
                    closeReaderMenu(reader_menu)
                    UIManager:nextTick(function() goReadQuestHome(reader_menu) end)
                end,
            },
        }
        table.insert(tabs, 1, tab)
        return result
    end

    -- A normal native menu opened by a key/tap also starts on ReadQuest.
    if type(ReaderMenu.onShowMenu) == "function" then
        local originalShow = ReaderMenu.onShowMenu
        ReaderMenu.onShowMenu = function(reader_menu, tab_index, ...)
            if tab_index == nil then tab_index = 1 end
            return originalShow(reader_menu, tab_index, ...)
        end
    end

    -- A natural top-edge swipe opens the complete ReadQuest reader drawer
    -- immediately, instead of first opening KOReader's menu and requiring a
    -- second tap on a submenu row. This removes the extra gesture/menu step.
    if type(ReaderMenu.onSwipeShowMenu) == "function" then
        local originalSwipe = ReaderMenu.onSwipeShowMenu
        ReaderMenu.onSwipeShowMenu = function(reader_menu, ges)
            if reader_menu.activation_menu ~= "tap" and ges and ges.direction == "south" then
                local plugin = getReadQuest(reader_menu)
                if plugin and type(plugin.showReaderQuickControls) == "function" then
                    if reader_menu.ui and type(reader_menu.ui.handleEvent) == "function" then
                        pcall(reader_menu.ui.handleEvent, reader_menu.ui, Event:new("HandledAsSwipe"))
                    end
                    local shown_ok, shown = pcall(plugin.showReaderQuickControls, plugin)
                    if shown_ok and shown ~= false then return true end
                    if not shown_ok then
                        logger.warn("ReadQuest: unable to open reader drawer from swipe", shown)
                    end
                end
            end
            return originalSwipe(reader_menu, ges)
        end
    end

    ReaderMenu._readquest_reader_tab_patch = true
    return true
end

function ReadQuest:lang()
    return I18N.resolveLang(self.state and self.state.cfg and self.state.cfg.lang)
end

function ReadQuest:isReaderPassportMode()
    -- This edition has one experience path: Reader Passport.
    return true
end

function ReadQuest:t(key, ...)
    return I18N.t(self:lang(), key, ...)
end

-- Legacy sleep-card filenames remain excluded from the library index so
-- files created by older releases cannot appear as books. ReadQuest no longer
-- creates, updates, deletes, or registers any sleep-screen assets.
local function isLegacyReaderSleepImagePath(path)
    local name = tostring(path or ""):match("([^/]+)$") or ""
    return name == "ReadQuest-Reader-Sleep.png"
        or name:match("^ReadQuest%-Reader%-Sleep%-%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d%-?%d*%.png$") ~= nil
end

-- One-time cleanup for users upgrading from releases that modified KOReader's
-- screensaver settings. Restore only values that still exactly match what
-- ReadQuest wrote; never overwrite a newer user choice. Generated files are
-- deliberately left untouched to avoid deleting a user-selected wallpaper.
local function restoreLegacyReaderSleepSettings(state, settings)
    if type(state) ~= "table" then return true, false end
    local backup = state.reader_profile_screensaver_backup
    local cfg = type(state.cfg) == "table" and state.cfg or nil
    local legacy_enabled = cfg and cfg.reader_profile_sleep_screen == true

    if type(backup) ~= "table" then
        if legacy_enabled then cfg.reader_profile_sleep_screen = nil end
        return true, legacy_enabled == true
    end

    local applied = backup.applied
    if type(applied) == "table" and next(applied) ~= nil then
        if type(settings) ~= "table" or type(settings.readSetting) ~= "function"
            or type(settings.saveSetting) ~= "function" or type(settings.delSetting) ~= "function" then
            return false, false, "KOReader settings are not available yet"
        end

        local legacy_cover_path_still_owned = false
        if applied.screensaver_document_cover ~= nil then
            local path_ok, current_path = pcall(settings.readSetting, settings, "screensaver_document_cover")
            legacy_cover_path_still_owned = path_ok
                and current_path == applied.screensaver_document_cover
        end

        local errors = {}
        for key, expected in pairs(applied) do
            local is_legacy_background = key == "screensaver_type" or key == "screensaver_document_cover"
            if not is_legacy_background or legacy_cover_path_still_owned then
                local read_ok, current = pcall(settings.readSetting, settings, key)
                if not read_ok then
                    errors[#errors + 1] = key .. ": could not read current value"
                elseif current == expected then
                    local previous = type(backup.previous) == "table" and backup.previous[key] or nil
                    local restore_ok, restore_error = pcall(function()
                        if type(previous) == "table" and previous.present == true then
                            settings:saveSetting(key, previous.value)
                        else
                            settings:delSetting(key)
                        end
                    end)
                    if not restore_ok then
                        errors[#errors + 1] = key .. ": " .. tostring(restore_error)
                    end
                end
            end
        end
        if type(settings.flush) == "function" then
            local flush_ok, flush_error = pcall(settings.flush, settings)
            if not flush_ok then errors[#errors + 1] = "flush: " .. tostring(flush_error) end
        end
        if #errors > 0 then
            return false, false, table.concat(errors, "; ")
        end
    end

    state.reader_profile_screensaver_backup = nil
    if cfg then cfg.reader_profile_sleep_screen = nil end
    return true, true
end

function ReadQuest:restoreLegacyReaderSleepSettings()
    if type(self.state) ~= "table" then return true end
    local ok, changed, err = restoreLegacyReaderSleepSettings(self.state, G_reader_settings)
    if not ok then
        if not self._rq_legacy_sleep_restore_warned then
            self._rq_legacy_sleep_restore_warned = true
            logger.warn("ReadQuest: legacy screensaver settings will be retried when the UI is shown", tostring(err))
        end
        return false
    end
    if changed then
        self.dirty = true
        self:save()
    end
    return true
end

function ReadQuest:init()
    local init_started = os.clock()
    math.randomseed(os.time())
    self.pending = {}
    self.popq = {}
    self.dirty = false
    self.last_page, self.last_time = nil, nil
    self.session = nil
    self.suspend_time = nil
    local reader_context = self.ui and self.ui.document ~= nil
    self._rq_reader_context_at_init = reader_context == true
    self:load(false, reader_context == true)

    -- ReaderUI constructs plugins before document loading/rendering starts.
    -- Keep this init path deliberately small: the FM instance has already
    -- prepared the shared state/Home. Reader-only menus, footer integration,
    -- filesystem icon checks and weekly/home timers can wait until ReaderReady.
    -- Manager-level hook is cheap and is retried by onShowingReader just before
    -- every open, in case another plugin replaced UIManager.show/forceRePaint.
    local notice_ok, notice_installed = pcall(rqInstallNativeOpeningNoticeSuppression)
    if not notice_ok or not notice_installed then
        pcall(logger.warn, "ReadQuest: native open notice suppression is not active", tostring(notice_installed))
    end

    self:onDispatcherRegisterActions()

    if not reader_context then
        self:restoreLegacyReaderSleepSettings()
        self:scheduleWeeklyPromptCheck()
        self:scheduleStartupHome(0.20)
        -- The invitation belongs to KOReader's non-document Home state.
        self:scheduleHomePromptCheck(1.5)
        registerInToolsMenu()
        if self:isReadQuestUIEnabled() then
            ensureReadQuestReaderIcon()
            self:installReaderMenuTab()
        end
        if self.ui and self.ui.menu then
            self.ui.menu:registerToMainMenu(self)
        end
        self:hookStatusBar()
    else
        self._rq_deferred_reader_ui_setup = true
    end

    local init_elapsed = os.clock() - init_started
    if reader_context and init_elapsed >= 0.02 then
        pcall(logger.info, string.format("ReadQuest: deferred ReaderUI plugin setup (initialization %.0fms)", init_elapsed * 1000))
    elseif init_elapsed >= 0.05 then
        pcall(logger.info, string.format("ReadQuest: plugin initialization took %.0fms", init_elapsed * 1000))
    end
end

function ReadQuest:onDispatcherRegisterActions()
    Dispatcher:registerAction("readquest_profile", {
        category = "none",
        event = "ReadQuestProfile",
        title = self:t("action_profile"), general = true,
    })
    Dispatcher:registerAction("readquest_boss", {
        category = "none",
        event = "ReadQuestBoss",
        title = (self:lang() == "vi" and "ReadQuest: Danh hiệu và lịch sử đọc"
            or "ReadQuest: Reading achievements and history"), reader = true,
    })
    Dispatcher:registerAction("readquest_home", {
        category = "none",
        event = "ReadQuestHome",
        title = (self:lang() == "vi" and "Trở về trang chủ ReadQuest" or "Return to ReadQuest Home"),
        reader = true, general = true,
    })
end

function ReadQuest:isReadQuestUIEnabled()
    return not (self.state and self.state.cfg and self.state.cfg.readquest_ui == false)
end

function ReadQuest:notify(message, timeout)
    message = tostring(message or "")
    if self:isReadQuestUIEnabled() and UI and type(UI.showUXMessage) == "function" then
        return UI.showUXMessage(message, timeout or 4)
    end
    UIManager:show(InfoMessage:new{ text = message, timeout = timeout or 4 })
end

function ReadQuest:onReadQuestProfile()
    self:openHub(self:isReadQuestUIEnabled() and "book_collection" or "home")
    return true
end

function ReadQuest:onReadQuestBoss()
    -- Keep the legacy dispatcher ID for shortcut compatibility, but point it
    -- only to Reader achievements; there is no Boss screen in this edition.
    self:openHub("reader_passport")
    return true
end

function ReadQuest:onReadQuestHome()
    local ReaderUI = require("apps/reader/readerui")
    local reader = ReaderUI.instance
    if reader and reader.document then
        -- A parked ReadQuest Home is already the return destination. Otherwise
        -- transfer the Home request across ReaderUI -> FileManager as before.
        local parked = UIManager._readquest_parked_hub
        if parked and parked._rq_parked_for_reader then
            UIManager._readquest_open_home_once = nil
            rqPromoteWidgetToTop(parked)
        else
            UIManager._readquest_open_home_once = true
        end
        markReadQuestHomeOpened()
        local ok, err = pcall(function() reader:onHome() end)
        if not ok then
            UIManager._readquest_open_home_once = nil
            self:notify(tostring(err), 4)
            return false
        end
        return true
    end
    if self.ui and not self.ui.document then
        self:openHub("book_collection")
        return true
    end
    UIManager._readquest_open_home_once = true
    UIManager:broadcastEvent(Event:new("Home"))
    return true
end

function ReadQuest:showReaderQuickControls()
    if not self:isReadQuestUIEnabled() then return false end
    if not (self.ui and self.ui.document) then return false end
    if self.reader_drawer then return true end
    local ok, drawer = pcall(function()
        if type(UI.ReaderDrawer) ~= "table" then
            error("Reader drawer is unavailable")
        end
        return UI.ReaderDrawer:new{ plugin = self }
    end)
    if not ok or not drawer then
        self:notify(self:lang() == "vi" and ("Không thể mở bảng sách: " .. tostring(drawer))
            or ("Cannot open reader drawer: " .. tostring(drawer)), 4)
        return false
    end
    self.reader_drawer = drawer
    drawer.on_close = function()
        if self.reader_drawer == drawer then self.reader_drawer = nil end
    end
    UIManager:show(drawer, "flashui")
    return true
end

function ReadQuest:registerReaderQuickControlsGesture()
    -- The panel is now a native ReaderMenu tab. Do not register a second
    -- edge-swipe zone that would compete with KOReader's own menu gesture.
    return false
end

function ReadQuest:addToMainMenu(menu_items)
    registerInToolsMenu()
    menu_items.readquest = {
        text_func = function()
            return self:t("app_title")
        end,
        sorting_hint = "tools",
        callback = function()
            if self.ui and self.ui.document then
                self:onReadQuestHome()
            else
                self:openHub("book_collection")
            end
        end,
    }
    if self.ui and self.ui.document then
        menu_items.readquest_home = {
            text = (self:lang() == "vi" and "Trở về trang chủ ReadQuest" or "Return to ReadQuest Home"),
            sorting_hint = "tools",
            callback = function() self:onReadQuestHome() end,
        }
    end
end

-- --- lưu / nạp ---------------------------------------------------------
function ReadQuest:load(force_disk, defer_initial_save)
    -- KOReader creates a fresh plugin object when switching FileManager and
    -- ReaderUI. Reuse the LuaSettings handle and normalized state table during
    -- this process instead of reparsing and flushing the entire state file.
    local shared = UIManager._readquest_state_store
    if not force_disk and type(shared) == "table" and shared.path == SETTINGS_FILE
        and type(shared.settings) == "table" and type(shared.state) == "table" then
        self.settings = shared.settings
        self.state = shared.state
        self._rq_state_store = shared
        self.dirty = shared.dirty == true
        return
    end

    self.settings = LuaSettings:open(SETTINGS_FILE)
    local raw = self.settings:readSetting("state")
    if type(raw) == "table" then
        -- Restore the previous KOReader screensaver preferences before the
        -- retired ReadQuest option is removed from normalized configuration.
        restoreLegacyReaderSleepSettings(raw, G_reader_settings)
    end
    self.state = stripGamerData(Core.normalize(raw))
    -- Persist one-time storage migrations once per process, not once per
    -- FileManager/ReaderUI plugin instance.
    self.dirty = true
    self._rq_state_store = {
        path = SETTINGS_FILE, settings = self.settings, state = self.state,
        dirty = true,
    }
    UIManager._readquest_state_store = self._rq_state_store
    if defer_initial_save then
        -- A cold ReaderUI plugin instance should not flush the whole profile
        -- file before the first page appears. Commit its one-time migration
        -- after ReaderReady, or at the next normal save/suspend boundary.
        self._rq_pending_initial_state_save = true
        return
    end
    self:save(true)
end

function ReadQuest:save(force)
    if not (self.settings and self.state) then return false end
    local shared = self._rq_state_store or UIManager._readquest_state_store
    if UIManager._readquest_close_transition and not force then
        self.dirty = true
        if type(shared) == "table" and shared.path == SETTINGS_FILE then
            shared.settings = self.settings
            shared.state = self.state
            shared.dirty = true
        end
        UIManager._readquest_pending_state_save = true
        return false
    end
    if not self.dirty then
        if type(shared) == "table" and shared.path == SETTINGS_FILE then
            shared.settings = self.settings
            shared.state = self.state
            shared.dirty = false
            self._rq_state_store = shared
        end
        return false
    end
    self.state = stripGamerData(self.state)
    -- Book Collection records are derived from persisted library, session,
    -- plan and classification data. Any committed state mutation invalidates
    -- the derived list once; filter/page-only redraws can then reuse it.
    self._rq_bc_records_cache = nil
    self.settings:saveSetting("state", self.state)
    self.settings:flush()
    self.dirty = false
    if type(shared) ~= "table" or shared.path ~= SETTINGS_FILE then
        shared = { path = SETTINGS_FILE }
        UIManager._readquest_state_store = shared
    end
    shared.settings = self.settings
    shared.state = self.state
    shared.dirty = false
    self._rq_state_store = shared
    UIManager._readquest_pending_state_save = nil
    return true
end

function ReadQuest:getBackupDirectory()
    return DataStorage:getSettingsDir() .. "/readquest_backups"
end

local BACKUP_FORMAT = "ReadQuestBackup"
local BACKUP_SCHEMA = 1
local BACKUP_MAX_BYTES = 10 * 1024 * 1024
local BACKUP_KEEP = 20
local BACKUP_MAX_NODES = 100000
local BACKUP_MAX_DEPTH = 32

local function getBackupJSON()
    -- KOReader's supported JSON binding is rapidjson (encode/decode). Try it
    -- first; older community builds may expose the same API as "json".
    local candidates = { "rapidjson", "json", "ffi/rapidjson", "dkjson", "cjson.safe", "cjson" }
    local failures = {}
    for _, module_name in ipairs(candidates) do
        local ok, module = pcall(require, module_name)
        if ok and module ~= nil then
            local access_ok, encode, decode = pcall(function()
                return module.encode or module.stringify, module.decode or module.parse
            end)
            if access_ok and type(encode) == "function" and type(decode) == "function" then
                return { encode = encode, decode = decode, module = module_name }
            end
            failures[#failures + 1] = module_name .. ": encode/decode functions not found"
        else
            failures[#failures + 1] = module_name .. ": " .. tostring(module)
        end
    end
    return nil, "JSON module unavailable: " .. table.concat(failures, "; ")
end

local function getBackupLfs()
    local ok, lfs = pcall(require, "libs/libkoreader-lfs")
    if not ok or type(lfs) ~= "table" then
        return nil, "KOReader filesystem library is unavailable"
    end
    return lfs
end

local function ensureBackupDirectory(path)
    local lfs, err = getBackupLfs()
    if not lfs then return false, err end
    local attr = lfs.attributes(path)
    if attr and attr.mode == "directory" then return true end
    local ok, mkdir_err = lfs.mkdir(path)
    if not ok then
        attr = lfs.attributes(path)
        if not (attr and attr.mode == "directory") then
            return false, tostring(mkdir_err or "Cannot create backup directory")
        end
    end
    return true
end

local function backupNameParts(name)
    if type(name) ~= "string" then return nil end
    local date, clock, version, suffix = name:match(
        "^readquest%-backup%-(%d%d%d%d%d%d%d%d)%-(%d%d%d%d%d%d)%-v([%d%.]+)%-?(%d*)%.rqbackup$"
    )
    if not date then return nil end
    return date, clock, version, suffix
end

local function canonicalBackupValue(value, depth)
    depth = (depth or 0) + 1
    if depth > BACKUP_MAX_DEPTH + 8 then error("Backup value is too deeply nested") end
    local kind = type(value)
    if kind == "nil" then return "n" end
    if kind == "boolean" then return value and "b1" or "b0" end
    if kind == "number" then
        if value ~= value or value == math.huge or value == -math.huge then
            error("Backup contains a non-finite number")
        end
        return "d" .. string.format("%.17g", value) .. ";"
    end
    if kind == "string" then
        return "s" .. #value .. ":" .. value
    end
    if kind ~= "table" then error("Backup contains an unsupported value type") end

    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= tb then return ta < tb end
        if ta == "number" then return a < b end
        return tostring(a) < tostring(b)
    end)
    local out = { "t", tostring(#keys), ":" }
    for _, key in ipairs(keys) do
        out[#out + 1] = canonicalBackupValue(key, depth)
        out[#out + 1] = canonicalBackupValue(value[key], depth)
    end
    out[#out + 1] = "e"
    return table.concat(out)
end

local function backupChecksum(value)
    local canonical = canonicalBackupValue(value)
    local hash = 5381
    for i = 1, #canonical do
        hash = (hash * 33 + canonical:byte(i)) % 2147483647
    end
    return string.format("%d", hash)
end

local function packBackupValue(value, seen, depth, counter)
    depth = (depth or 0) + 1
    counter = counter or { count = 0 }
    counter.count = counter.count + 1
    if counter.count > BACKUP_MAX_NODES then error("Backup contains too many values") end
    if depth > BACKUP_MAX_DEPTH then error("Backup contains too many nested tables") end

    local kind = type(value)
    if kind == "nil" or kind == "boolean" then return value end
    if kind == "number" then
        if value ~= value or value == math.huge or value == -math.huge then
            error("Cannot back up a non-finite number")
        end
        return value
    end
    if kind == "string" then
        if #value > BACKUP_MAX_BYTES then error("A text value is too large") end
        return value
    end
    if kind ~= "table" then error("Cannot back up value of type " .. kind) end

    seen = seen or {}
    if seen[value] then error("Circular data cannot be backed up") end
    seen[value] = true
    local entries = {}
    for key, child in pairs(value) do
        local key_type = type(key)
        if key_type ~= "string" and key_type ~= "number" then
            error("Backup contains an unsupported table key")
        end
        if key_type == "number" and (key ~= key or key == math.huge or key == -math.huge) then
            error("Backup contains an invalid numeric key")
        end
        entries[#entries + 1] = {
            key_type = key_type,
            key = key,
            value = packBackupValue(child, seen, depth, counter),
        }
    end
    seen[value] = nil
    table.sort(entries, function(a, b)
        if a.key_type ~= b.key_type then return a.key_type < b.key_type end
        if a.key_type == "number" then return a.key < b.key end
        return tostring(a.key) < tostring(b.key)
    end)
    return { _rq_backup_table = 1, entries = entries }
end

local function unpackBackupValue(value, depth, counter)
    depth = (depth or 0) + 1
    counter = counter or { count = 0 }
    counter.count = counter.count + 1
    if counter.count > BACKUP_MAX_NODES then error("Backup contains too many values") end
    if depth > BACKUP_MAX_DEPTH then error("Backup contains too many nested tables") end
    if type(value) ~= "table" or value._rq_backup_table ~= 1 then
        if type(value) == "table" then error("Invalid backup table marker") end
        if type(value) == "number" and (value ~= value or value == math.huge or value == -math.huge) then
            error("Backup contains an invalid number")
        end
        if type(value) == "string" and #value > BACKUP_MAX_BYTES then error("Backup text is too large") end
        if type(value) ~= "nil" and type(value) ~= "boolean" and type(value) ~= "number" and type(value) ~= "string" then
            error("Backup contains an unsupported value")
        end
        return value
    end
    if type(value.entries) ~= "table" then error("Backup table entries are missing") end
    local out, seen_keys = {}, {}
    local entry_count = 0
    for _, entry in ipairs(value.entries) do
        entry_count = entry_count + 1
        if entry_count > BACKUP_MAX_NODES then error("Backup table is too large") end
        if type(entry) ~= "table" then error("Invalid backup entry") end
        local key_type, key = entry.key_type, entry.key
        if key_type == "string" and type(key) ~= "string" then error("Invalid string key") end
        if key_type == "number" and type(key) ~= "number" then error("Invalid numeric key") end
        if key_type ~= "string" and key_type ~= "number" then error("Unsupported backup key") end
        if key_type == "number" and (key ~= key or key == math.huge or key == -math.huge) then
            error("Invalid numeric key")
        end
        local identity = key_type .. ":" .. tostring(key)
        if seen_keys[identity] then error("Duplicate backup key") end
        seen_keys[identity] = true
        out[key] = unpackBackupValue(entry.value, depth, counter)
    end
    return out
end

local function validateBackupState(state)
    if type(state) ~= "table" then return false, "Backup state is not a table" end
    if type(state.pages) ~= "number" or type(state.cfg) ~= "table" then
        return false, "Backup is missing Reader progress or settings"
    end
    if type(state.cfg) ~= "table" then return false, "Backup settings are missing" end
    for _, key in ipairs({ "bosses", "loot", "ach", "days", "months", "years", "sessions", "weekly", "skills", "collections_claimed", "reading_plan", "book_collection" }) do
        if state[key] ~= nil and type(state[key]) ~= "table" then
            return false, "Invalid backup section: " .. key
        end
    end
    if state.bosses then
        for _, book in pairs(state.bosses) do
            if type(book) ~= "table" then return false, "Invalid book progress in backup" end
        end
    end
    if state.sessions then
        for _, session in ipairs(state.sessions) do
            if type(session) ~= "table" then return false, "Invalid session history in backup" end
        end
    end
    return true
end

function ReadQuest:listBackups()
    local dir = self:getBackupDirectory()
    local lfs = getBackupLfs()
    if not lfs then return {} end
    local attr = lfs.attributes(dir)
    if not attr or attr.mode ~= "directory" then return {} end

    local result = {}
    local ok = pcall(function()
        for name in lfs.dir(dir) do
            local date, clock, version = backupNameParts(name)
            if date then
                local path = dir .. "/" .. name
                local info = lfs.attributes(path)
                if info and info.mode == "file" then
                    local timestamp = date:sub(1, 4) .. "-" .. date:sub(5, 6) .. "-" .. date:sub(7, 8)
                        .. " " .. clock:sub(1, 2) .. ":" .. clock:sub(3, 4) .. ":" .. clock:sub(5, 6)
                    result[#result + 1] = {
                        name = name,
                        timestamp = timestamp,
                        version = version,
                        size = tonumber(info.size) or 0,
                    }
                end
            end
        end
    end)
    if not ok then return {} end
    table.sort(result, function(a, b) return a.name > b.name end)
    return result
end

function ReadQuest:createBackup()
    local ok_dir, dir_err = ensureBackupDirectory(self:getBackupDirectory())
    if not ok_dir then return false, dir_err end

    local saved, save_err = pcall(function() self:save() end)
    if not saved then return false, "Could not save current progress: " .. tostring(save_err) end
    local json, json_err = getBackupJSON()
    if not json then return false, json_err end
    local ok_pack, payload_or_err = pcall(function()
        local live_session = nil
        if type(self.session) == "table" then
            live_session = {}
            for key, value in pairs(self.session) do
                if key ~= "exp" then live_session[key] = value end
            end
        end
        return packBackupValue({ state = stripGamerData(self.state), live_session = live_session })
    end)
    if not ok_pack then return false, tostring(payload_or_err) end

    local payload = payload_or_err
    local ok_checksum, checksum_or_err = pcall(backupChecksum, payload)
    if not ok_checksum then return false, tostring(checksum_or_err) end

    local envelope = {
        format = BACKUP_FORMAT,
        schema = BACKUP_SCHEMA,
        app_version = tostring(Core.VERSION),
        created_at = os.time(),
        checksum = checksum_or_err,
        payload = payload,
    }
    local ok_encode, encoded_or_err = pcall(json.encode, envelope)
    if not ok_encode or type(encoded_or_err) ~= "string" then
        return false, "JSON encoding failed: " .. tostring(encoded_or_err)
    end
    if #encoded_or_err > BACKUP_MAX_BYTES then
        return false, "Backup exceeds the 10 MB safety limit"
    end

    local dir = self:getBackupDirectory()
    local stamp = os.date("%Y%m%d-%H%M%S")
    local version = tostring(Core.VERSION):gsub("[^%d%.]", "")
    local base = "readquest-backup-" .. stamp .. "-v" .. version
    local name = base .. ".rqbackup"
    local suffix = 0
    while true do
        local existing = io.open(dir .. "/" .. name, "rb")
        if not existing then break end
        existing:close()
        suffix = suffix + 1
        if suffix > 99 then
            return false, "Too many backups share the same timestamp; try again in a moment"
        end
        name = base .. string.format("-%02d", suffix) .. ".rqbackup"
    end

    local path = dir .. "/" .. name
    local temp_path = path .. ".tmp"
    local file, open_err = io.open(temp_path, "wb")
    if not file then return false, tostring(open_err or "Cannot create backup file") end
    local write_ok, write_err = pcall(function()
        assert(file:write(encoded_or_err))
        assert(file:flush())
    end)
    local close_ok, close_err = pcall(function() file:close() end)
    if not write_ok or not close_ok then
        pcall(os.remove, temp_path)
        return false, tostring(write_err or close_err or "Cannot write backup file")
    end
    local rename_ok, rename_err = os.rename(temp_path, path)
    if not rename_ok then
        pcall(os.remove, temp_path)
        return false, tostring(rename_err or "Cannot finalize backup file")
    end

    local backups = self:listBackups()
    for i = BACKUP_KEEP + 1, #backups do
        pcall(os.remove, dir .. "/" .. backups[i].name)
    end
    return true, { name = name, path = path, size = #encoded_or_err, timestamp = os.date("%Y-%m-%d %H:%M:%S"), version = Core.VERSION }
end

function ReadQuest:deleteBackup(name)
    if not backupNameParts(name) then return false, "Invalid backup filename" end
    local path = self:getBackupDirectory() .. "/" .. name
    local lfs = getBackupLfs()
    if not lfs then return false, "KOReader filesystem library is unavailable" end
    local attr = lfs.attributes(path)
    if not attr or attr.mode ~= "file" then return false, "Backup file not found" end
    local ok, err = os.remove(path)
    if not ok then return false, tostring(err or "Cannot delete backup") end
    return true
end

function ReadQuest:restoreBackup(name)
    if not backupNameParts(name) then return false, "Invalid backup filename" end
    local dir = self:getBackupDirectory()
    local path = dir .. "/" .. name
    local file, open_err = io.open(path, "rb")
    if not file then return false, tostring(open_err or "Backup file not found") end
    local size = file:seek("end") or 0
    if size <= 0 or size > BACKUP_MAX_BYTES then
        file:close()
        return false, "Backup file has an invalid size"
    end
    file:seek("set", 0)
    local raw = file:read("*a")
    file:close()
    if type(raw) ~= "string" or #raw ~= size then return false, "Could not read the complete backup" end

    local json, json_err = getBackupJSON()
    if not json then return false, json_err end
    local ok_decode, envelope = pcall(json.decode, raw)
    if not ok_decode or type(envelope) ~= "table" then return false, "Backup JSON is invalid" end
    if envelope.format ~= BACKUP_FORMAT or tonumber(envelope.schema) ~= BACKUP_SCHEMA then
        return false, "Unsupported backup format or schema"
    end
    if type(envelope.payload) ~= "table" or type(envelope.checksum) ~= "string" then
        return false, "Backup metadata is incomplete"
    end
    local ok_checksum, actual_checksum = pcall(backupChecksum, envelope.payload)
    if not ok_checksum or actual_checksum ~= envelope.checksum then
        return false, "Backup checksum does not match"
    end

    local ok_unpack, data = pcall(unpackBackupValue, envelope.payload)
    if not ok_unpack or type(data) ~= "table" then return false, "Backup data cannot be decoded: " .. tostring(data) end
    local valid, validation_err = validateBackupState(data.state)
    if not valid then return false, validation_err end

    local normalize_ok, restored_state = pcall(function()
        return stripGamerData(Core.normalize(data.state))
    end)
    if not normalize_ok or type(restored_state) ~= "table" then
        return false, "Backup state could not be normalized: " .. tostring(restored_state)
    end
    if data.live_session ~= nil and type(data.live_session) ~= "table" then
        return false, "Backup contains an invalid active reading session"
    end
    -- Make a safety copy of the currently installed progress before replacing it.
    local safety_ok, safety_info = self:createBackup()
    if not safety_ok then
        return false, "Could not create a safety backup: " .. tostring(safety_info)
    end

    local previous_state = self.state
    local persist_ok, persist_err = pcall(function()
        self.settings:saveSetting("state", restored_state)
        local flushed, flush_err = self.settings:flush()
        if flushed == false then error(flush_err or "Settings flush failed") end
    end)
    if not persist_ok then
        pcall(function()
            self.settings:saveSetting("state", previous_state)
            self.settings:flush()
        end)
        return false, "Could not write restored data: " .. tostring(persist_err)
    end

    self.state = restored_state
    self.dirty = false
    local shared_store = self._rq_state_store or UIManager._readquest_state_store
    if type(shared_store) == "table" and shared_store.path == SETTINGS_FILE then
        shared_store.settings = self.settings
        shared_store.state = self.state
        shared_store.dirty = false
        self._rq_state_store = shared_store
    end
    self.pending, self.popq = {}, {}
    local restored_session = data.live_session
    if type(restored_session) == "table" then restored_session.exp = nil end
    local active_file = self.ui and self.ui.document and self.ui.document.file
    if type(restored_session) == "table" and active_file and restored_session.book_key == active_file then
        -- A matching document is already open: resume its live session immediately.
        self.session = restored_session
        self.pending_restored_session = nil
        self.last_page = self:curPage()
        self.last_time = os.time()
    else
        -- When restoring from the file browser (no active document), keep the
        -- session pending until the matching book is opened. Do not lose it by
        -- calling onReaderReady with a nil session later.
        self.session = nil
        self.pending_restored_session = type(restored_session) == "table" and restored_session or nil
        if active_file then self:resetSession() end
    end
    self:refreshStatusBar()
    return true, { safety_backup = safety_info.name, version = tostring(envelope.app_version or "?") }
end


-- --- Book Collection ----------------------------------------------------
-- All paths are treated as read-only. Hiding a title only changes ReadQuest
-- metadata; it never renames, moves or deletes the original document.
function ReadQuest:getBookCollectionState()
    if type(self.state.book_collection) ~= "table" then self.state.book_collection = {} end
    local bc = self.state.book_collection
    bc.sidebar_hidden = bc.sidebar_hidden == true
    bc.show_nav_labels = bc.show_nav_labels ~= false
    if type(bc.home_folder) ~= "string" then bc.home_folder = "" end
    for _, key in ipairs({ "favorites", "hidden", "reading_again", "tags", "series", "metadata_overrides", "memberships", "books", "collections", "nav_plugins", "quick_tags", "library_folders", "library_folder_labels", "ko_reset_at" }) do
        if type(bc[key]) ~= "table" then bc[key] = {} end
    end
    if bc.view_mode ~= "list" then bc.view_mode = "grid" end
    if bc.home_style ~= "carousel" and bc.home_style ~= "gallery" and bc.home_style ~= "tree" and bc.home_style ~= "showcase" and bc.home_style ~= "bookshelf" and bc.home_style ~= "focus" then bc.home_style = "classic" end
    if not bc.sort_by then bc.sort_by = "last_read" end
    return bc
end

function ReadQuest:getBookInfoManager()
    if self._rq_book_info_manager ~= nil then return self._rq_book_info_manager or nil end
    local candidates = { "bookinfomanager", "plugins/coverbrowser.koplugin/bookinfomanager" }
    for _, module_name in ipairs(candidates) do
        local ok, manager = pcall(require, module_name)
        if ok and type(manager) == "table" and type(manager.getBookInfo) == "function" then
            -- CoverBrowser may be disabled on this KOReader install. Initialize
            -- its shared cache manager lazily when its module is available.
            if not manager.db_location and type(manager.init) == "function" then
                pcall(manager.init, manager)
            end
            self._rq_book_info_manager = manager
            return manager
        end
    end
    self._rq_book_info_manager = false
    return nil
end

-- Read KOReader's authoritative per-book lifecycle state. BookList updates its
-- in-memory cache when the native file-manager status actions or Reset action
-- are used, so this also detects resets made outside ReadQuest UX.
function ReadQuest:getKOReaderBookState(path)
    if type(path) ~= "string" or path == "" then return nil, nil end
    local BookList = self._rq_booklist_module
    if BookList == nil then
        local ok, module = pcall(require, "ui/widget/booklist")
        if ok and type(module) == "table" then
            BookList = module
            self._rq_booklist_module = module
        else
            self._rq_booklist_module = false
            return nil, nil
        end
    elseif BookList == false then
        return nil, nil
    end
    local opened
    if type(BookList.hasBookBeenOpened) == "function" then
        local opened_ok, value = pcall(BookList.hasBookBeenOpened, path)
        if opened_ok and type(value) == "boolean" then opened = value end
    end
    local status
    if type(BookList.getBookStatus) == "function" then
        local status_ok, value = pcall(BookList.getBookStatus, path)
        if status_ok and type(value) == "string" then status = value end
    end
    return opened, status
end

local function rqSafeAttributes(lfs, path, field)
    if not lfs or type(path) ~= "string" or path == "" then return nil end
    local ok, value = pcall(function()
        if field then return lfs.attributes(path, field) end
        return lfs.attributes(path)
    end)
    return ok and value or nil
end

local function rqPathDir(path)
    if type(path) ~= "string" then return nil end
    return path:match("^(.*)/[^/]*$") or "/"
end

local function rqAddedTimestamp(date_value)
    local year, month, day = tostring(date_value or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not year then return nil end
    local ok, timestamp = pcall(os.time, {
        year = tonumber(year), month = tonumber(month), day = tonumber(day),
        hour = 12, min = 0, sec = 0,
    })
    return ok and tonumber(timestamp) or nil
end

function ReadQuest:getBookCollectionRoot()
    local root
    if G_reader_settings ~= nil then
        local ok, value = pcall(function() return G_reader_settings:readSetting("home_dir") end)
        if ok and type(value) == "string" then root = value end
    end
    if (not root or root == "") and self.ui and self.ui.file_chooser then
        root = self.ui.file_chooser.path
    end
    if (not root or root == "") and self.ui and self.ui.document and self.ui.document.file then
        root = rqPathDir(self.ui.document.file)
    end
    if type(root) ~= "string" or root == "" then return nil end
    root = root:gsub("/+$", "")
    return root == "" and "/" or root
end

-- A lightweight directory-tree fingerprint. KOReader does not expose a
-- portable filesystem watcher, so the collection screen polls directory
-- names/mtimes rather than rescanning file metadata every few seconds.
function ReadQuest:getBookCollectionDirectorySignature(root)
    local lfs = getBackupLfs()
    root = root or self:getBookCollectionRoot()
    if not lfs or type(root) ~= "string" or root == "" then return nil end
    local root_attr = rqSafeAttributes(lfs, root)
    if not root_attr or root_attr.mode ~= "directory" then return nil end

    local hash, entries = 5381, 0
    local queue, index = { { path = root, depth = 0 } }, 1
    local max_depth, max_dirs = 8, 4096
    local function add(value)
        value = tostring(value or "")
        for i = 1, #value do
            hash = (hash * 33 + value:byte(i)) % 2147483647
        end
        hash = (hash * 33 + 17) % 2147483647
    end
    while index <= #queue do
        if #queue > max_dirs then return nil end
        local current = queue[index]
        index = index + 1
        local attr = rqSafeAttributes(lfs, current.path)
        if not attr or attr.mode ~= "directory" then return nil end
        add(current.path)
        add(attr.modification or attr.change or 0)
        local names = {}
        local dir_ok = pcall(function()
            for name in lfs.dir(current.path) do
                if name ~= "." and name ~= ".." and name:sub(1, 1) ~= "." then
                    names[#names + 1] = name
                end
            end
        end)
        if not dir_ok then return nil end
        table.sort(names)
        for _, name in ipairs(names) do
            local full = current.path:gsub("/$", "") .. "/" .. name
            local link = false
            if type(lfs.symlinkattributes) == "function" then
                local link_ok, link_attr = pcall(lfs.symlinkattributes, full)
                link = link_ok and type(link_attr) == "table" and link_attr.mode == "link"
            end
            if not link then
                local child_attr = rqSafeAttributes(lfs, full)
                entries = entries + 1
                add(name)
                if child_attr then
                    add(child_attr.mode)
                    add(child_attr.size or 0)
                    add(child_attr.modification or child_attr.change or 0)
                    if child_attr.mode == "directory" then
                        if current.depth < max_depth then
                            queue[#queue + 1] = { path = full, depth = current.depth + 1 }
                        end
                    end
                end
            end
        end
    end
    return tostring(hash) .. ":" .. tostring(entries)
end

function ReadQuest:getBookCollectionStatisticsSignature()
    local lfs = getBackupLfs()
    local db_path = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    local attr = rqSafeAttributes(lfs, db_path)
    if not attr or attr.mode ~= "file" then return "unavailable" end
    local wal_attr = rqSafeAttributes(lfs, db_path .. "-wal")
    return table.concat({
        tostring(attr.modification or ""), tostring(attr.change or ""), tostring(attr.size or ""),
        tostring(wal_attr and wal_attr.modification or ""), tostring(wal_attr and wal_attr.change or ""),
        tostring(wal_attr and wal_attr.size or ""),
    }, ":")
end

function ReadQuest:bookCollectionStatisticsChanged()
    local bc = self:getBookCollectionState()
    local signature = self:getBookCollectionStatisticsSignature()
    if bc.last_stats_signature == nil then
        bc.last_stats_signature = signature
        return false
    end
    -- Do not advance the saved signature here. A failed library scan must be
    -- retried on the next poll; scanBookCollection records it only on success.
    return signature ~= bc.last_stats_signature
end

function ReadQuest:bookCollectionFilesystemChanged(force)
    local bc = self:getBookCollectionState()
    local now = os.time()
    -- build_book_collection()/build_reader_passport() may run repeatedly for
    -- filter taps, pagination and popup redraws. Do not recursively walk the
    -- entire library on every render; the auto-sync timer can explicitly force
    -- a check once per minute, while screen entry/manual refresh still scans.
    local last_check = tonumber(self._rq_bc_fs_signature_checked_at) or 0
    if force ~= true and last_check > 0 and (now - last_check) < 30 then
        return false
    end
    local signature = self:getBookCollectionDirectorySignature()
    if not signature then return false end
    self._rq_bc_fs_signature_checked_at = now
    return not bc.last_scan_signature or signature ~= bc.last_scan_signature
end

local function rqStringAuthors(value)
    if type(value) == "string" then return value:gsub("[\r\n]+", ", "):gsub("^%s+", ""):gsub("%s+$", "") end
    if type(value) == "table" then
        local out = {}
        for _, author in ipairs(value) do
            if type(author) == "table" then
                author = author.name or author.author or author.value or author.text
            end
            if type(author) == "string" and author ~= "" then out[#out + 1] = author end
        end
        return table.concat(out, ", ")
    end
    return ""
end

-- Read-only bridge to KOReader's per-document sidecar. Reading progress is
-- already maintained by ReaderPaging/ReaderRolling before ReadQuest is installed:
-- PDFs/fixed-layout books commonly store last_page, while all reader modes store
-- percent_finished (0..1) and doc_pages in DocSettings. Use findSidecarFile plus
-- openSettingsFile (not DocSettings:open): the latter can delete invalid/empty
-- candidates while resolving fallbacks, which a library browser must never do.
function ReadQuest:readBookDocumentProgress(path)
    if type(path) ~= "string" or path == "" then return {} end
    self._rq_doc_progress_cache = self._rq_doc_progress_cache or {}
    local cached = self._rq_doc_progress_cache[path]
    if cached then return cached end

    local result = {}
    local bc = self:getBookCollectionState()
    local reset_at = tonumber(bc.ko_reset_at and bc.ko_reset_at[path]) or 0
    local ok, sidecar_file = pcall(function() return DocSettings:findSidecarFile(path) end)
    if ok and type(sidecar_file) == "string" and sidecar_file ~= ""
        and type(DocSettings.openSettingsFile) == "function" then
        local settings_ok, settings = pcall(DocSettings.openSettingsFile, sidecar_file)
        if settings_ok and settings then
            local function read(key)
                local read_ok, value = pcall(function()
                    if type(settings.readSetting) == "function" then
                        return settings:readSetting(key)
                    end
                    return settings.data and settings.data[key]
                end)
                return read_ok and value or nil
            end

            local page = tonumber(read("last_page"))
            local total = tonumber(read("doc_pages"))
            local percent = tonumber(read("percent_finished"))
            if percent and percent > 1 and percent <= 100 then percent = percent / 100 end
            if percent then percent = math.max(0, math.min(1, percent)) end
            if (not percent or percent <= 0) and page and total and total > 0 then
                percent = math.max(0, math.min(1, page / total))
            end
            if (not page or page < 1) and percent and total and total > 0 then
                page = math.max(1, math.floor(percent * total + 0.5))
            end
            if page and page >= 1 then result.page = math.floor(page) end
            if total and total > 0 then result.total_pages = math.floor(total) end
            if percent ~= nil then result.percent_finished = percent end
            local sidecar_md5 = read("partial_md5_checksum")
            if type(sidecar_md5) == "string" and sidecar_md5 ~= "" then
                result.partial_md5 = sidecar_md5
            end
            local summary = read("summary")
            local summary_claims_finished = false
            local summary_modified = nil
            if type(summary) == "table" then
                local summary_status = tostring(summary.status or ""):lower()
                summary_claims_finished = summary_status == "complete"
                    or summary_status == "completed" or summary_status == "finished"
                summary_modified = summary.modified or summary.updated_at or summary.timestamp
            end
            if reset_at > 0 then
                local modified_ts = tonumber(summary_modified)
                if not modified_ts or modified_ts <= reset_at then summary_claims_finished = false end
            end
            -- Some older/migrated DocSettings files retain summary.status from
            -- a previous document state. Never let that stale flag turn a book
            -- that is only 1% read into a completed book. Trust an explicit
            -- complete marker only when the available page/percentage progress
            -- does not contradict it; keep the marker as a fallback for legacy
            -- sidecars that have no progress fields at all.
            local progress_is_known = (percent ~= nil)
                or (page ~= nil and total ~= nil and total > 0)
            local progress_is_complete = (percent ~= nil and percent >= 0.999)
                or (page ~= nil and total ~= nil and total > 0 and page >= total)
            result.finished = summary_claims_finished and (not progress_is_known or progress_is_complete)
            if result.finished and summary_modified then
                local numeric = tonumber(summary_modified)
                if numeric and numeric > 0 then
                    result.finished_date = os.date("%Y-%m-%d", numeric)
                elseif type(summary_modified) == "string" and summary_modified:match("^%d%d%d%d%-%d%d%-%d%d") then
                    result.finished_date = summary_modified:sub(1, 10)
                end
            end
            -- KOReader stores percent_finished as a 0..1 fraction. A value
            -- of 1 is complete; rounded values below 100% are not.
            if percent and percent >= 0.999 then result.finished = true end
            -- Older KOReader sidecars may retain per-page reading timestamps
            -- under `stats.performance_in_pages`. Use these when available so
            -- books read before ReadQuest was installed still get a start date.
            local legacy_stats = read("stats")
            local performance = type(legacy_stats) == "table" and legacy_stats.performance_in_pages or nil
            if type(performance) == "table" then
                local legacy_pages, legacy_days = 0, {}
                for timestamp in pairs(performance) do
                    local ts = tonumber(timestamp)
                    if ts and ts > 0 and (reset_at <= 0 or ts > reset_at) then
                        legacy_pages = legacy_pages + 1
                        result.first_read_at = not result.first_read_at and ts or math.min(result.first_read_at, ts)
                        result.last_read_at = math.max(tonumber(result.last_read_at) or 0, ts)
                        local date = os.date("%Y-%m-%d", ts)
                        legacy_days[date] = (legacy_days[date] or 0) + 1
                    end
                end
                result.legacy_read_pages = legacy_pages
                result.legacy_days = legacy_days
            end
            -- Aggregate legacy duration has no per-session timestamp. After a
            -- reset it cannot be split safely, so do not re-introduce old time.
            result.legacy_read_seconds = reset_at <= 0
                and math.max(0, tonumber(type(legacy_stats) == "table" and legacy_stats.total_time_in_sec) or 0) or 0
        end
    end

    self._rq_doc_progress_cache[path] = result
    return result
end

-- Build a timestamp lookup from KOReader's own Statistics database. The DB
-- predates ReadQuestUI on many devices and stores page-level reading history,
-- so it is the best available source for historical first/last reading dates.
-- Cache it by database mtime to avoid walking the full table on every redraw.
function ReadQuest:readBookStatisticsDates(path, title, author, partial_md5)
    self._rq_stats_dates_cache = self._rq_stats_dates_cache or {}
    local lfs = getBackupLfs()
    local db_path = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    local attr = rqSafeAttributes(lfs, db_path)
    if not attr or attr.mode ~= "file" then return nil end
    local wal_attr = rqSafeAttributes(lfs, db_path .. "-wal")
    local db_mtime = table.concat({
        tostring(attr.modification or ""), tostring(attr.change or ""), tostring(attr.size or ""),
        tostring(wal_attr and wal_attr.modification or ""), tostring(wal_attr and wal_attr.change or ""),
        tostring(wal_attr and wal_attr.size or ""),
    }, ":")
    if self._rq_stats_dates_mtime ~= db_mtime then
        self._rq_stats_dates_cache = {}
        self._rq_stats_dates_mtime = db_mtime
        local ok_module, SQ3 = pcall(require, "lua-ljsqlite3/init")
        if ok_module and SQ3 and type(SQ3.open) == "function" then
            local ok_conn, conn = pcall(SQ3.open, db_path)
            if ok_conn and conn then
                local ok_query = pcall(function()
                    local stmt = conn:prepare([[
                        SELECT b.title, b.authors, b.md5,
                               MIN(ps.start_time), MAX(ps.start_time), MAX(b.last_open)
                        FROM book b
                        LEFT JOIN page_stat_data ps ON ps.id_book = b.id
                        GROUP BY b.id
                    ]])
                    if not stmt then error("statistics query could not be prepared") end
                    local row = stmt:step()
                    while row do
                        local book_title = tostring(row[1] or "")
                        local book_author = tostring(row[2] or "")
                        if book_title ~= "" then
                            local title_author_key = book_title:lower() .. "\31" .. book_author:lower()
                            local book_md5 = tostring(row[3] or "")
                            local first_ts, last_ts, last_open = tonumber(row[4]), tonumber(row[5]), tonumber(row[6])
                            local function update_entry(key)
                                local entry = self._rq_stats_dates_cache[key] or {}
                                if first_ts and first_ts > 0 then
                                    entry.first_read_at = entry.first_read_at and math.min(entry.first_read_at, first_ts) or first_ts
                                end
                                if last_ts and last_ts > 0 then entry.last_read_at = math.max(entry.last_read_at or 0, last_ts) end
                                if last_open and last_open > 0 then entry.last_open = math.max(entry.last_open or 0, last_open) end
                                self._rq_stats_dates_cache[key] = entry
                            end
                            update_entry(title_author_key)
                            if book_md5 ~= "" then
                                update_entry(title_author_key .. "\31md5:" .. book_md5:lower())
                                update_entry("md5:" .. book_md5:lower())
                            end
                        end
                        row = stmt:step()
                    end
                    pcall(stmt.close, stmt)
                end)
                pcall(conn.close, conn)
                if not ok_query and logger and logger.warn then
                    pcall(logger.warn, "ReadQuest: could not read historical KOReader reading dates")
                end
            end
        end
    end
    local title_key = tostring(title or ""):lower()
    local author_key = tostring(author or ""):lower()
    local title_author_key = title_key .. "\31" .. author_key
    local entry
    if type(partial_md5) == "string" and partial_md5 ~= "" then
        entry = self._rq_stats_dates_cache["md5:" .. partial_md5:lower()]
            or self._rq_stats_dates_cache[title_author_key .. "\31md5:" .. partial_md5:lower()]
    end
    entry = entry or self._rq_stats_dates_cache[title_author_key]
    if not entry and (author == "" or author == nil) then
        entry = self._rq_stats_dates_cache[title_key .. "\31n/a"]
    end
    if not entry then return nil end
    local reset_at = tonumber(self:getBookCollectionState().ko_reset_at[path]) or 0
    local first_read_at = entry.first_read_at
    local last_read_at = entry.last_read_at
    local last_open = entry.last_open
    if reset_at > 0 then
        if not last_read_at or last_read_at <= reset_at then
            first_read_at, last_read_at = nil, nil
        elseif first_read_at and first_read_at <= reset_at then
            -- Statistics aggregates MIN/MAX only; omit an unknowable first
            -- post-reset date rather than reporting the old lifecycle's date.
            first_read_at = nil
        end
        if last_open and last_open <= reset_at then last_open = nil end
    end
    return {
        first_read_at = first_read_at,
        last_read_at = last_read_at,
        last_open = last_open,
    }
end

-- Read KOReader's own Statistics database for Reader Passport. This is a
-- read-only import: it does not write to statistics.sqlite3 or modify Adventure
-- counters. Daily buckets are page/book pairs per local date; book totals use
-- the same distinct-page and duration data that KOReader's Statistics plugin
-- stores. A file signature keeps the query off the redraw hot path.
function ReadQuest:readKoreaderPassportHistory(force)
    self._rq_passport_history_cache = self._rq_passport_history_cache or nil
    local lfs = getBackupLfs()
    if not lfs then return self._rq_passport_history_cache end
    local db_path = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    local attr = rqSafeAttributes(lfs, db_path)
    if not attr or attr.mode ~= "file" then return self._rq_passport_history_cache end
    local wal_attr = rqSafeAttributes(lfs, db_path .. "-wal")
    local reset_at = math.max(0, tonumber(self.state.reader_passport_reset_at) or 0)
    local reset_filter = reset_at > 0 and (" AND ps.start_time > " .. tostring(math.floor(reset_at))) or ""
    local source_signature = self:getReaderPassportSourceSignature()

    -- Match Statistics rows to the current library by MD5 first, then by a
    -- unique title+author identity. If multiple formats share an identity and
    -- no MD5 is available, leave the type unknown; custom selections exclude
    -- unknown records rather than silently counting the wrong edition.
    local format_by_book_key, path_by_md5, library_format_signature = {}, {}, {}
    for path, saved in pairs((self.state.book_collection and self.state.book_collection.books) or {}) do
        if type(saved) == "table" then
            local format = rqNormalizeFileFormat(saved.file_format or rqBookFileExtension(path))
            local key = rqPassportBookKey(saved.title, saved.author)
            if key ~= "\31" then
                local state = format_by_book_key[key] or { formats = {}, path = nil, ambiguous_path = false }
                if format ~= "" then state.formats[format] = true end
                if not state.path then state.path = path
                elseif state.path ~= path then state.ambiguous_path = true end
                format_by_book_key[key] = state
            end
            if type(saved.partial_md5) == "string" and saved.partial_md5 ~= "" then
                path_by_md5[saved.partial_md5:lower()] = path
            end
            library_format_signature[#library_format_signature + 1] = tostring(path) .. "=" .. format
        end
    end
    table.sort(library_format_signature)

    local function resolve_book_format(title, author, md5)
        md5 = tostring(md5 or ""):lower()
        local matched_path = md5 ~= "" and path_by_md5[md5] or nil
        if matched_path then
            local saved = self.state.book_collection and self.state.book_collection.books
                and self.state.book_collection.books[matched_path]
            return rqNormalizeFileFormat(saved and saved.file_format or rqBookFileExtension(matched_path))
        end
        local known = format_by_book_key[rqPassportBookKey(title, author)]
        if known then
            local only_format, format_count = nil, 0
            for ext in pairs(known.formats or {}) do only_format, format_count = ext, format_count + 1 end
            if format_count == 1 then return only_format end
        end
        local title_ext = tostring(title or ""):match("%.([^./\\]+)$")
        return rqNormalizeFileFormat(title_ext)
    end

    local function passport_book_identity(title, author, md5)
        md5 = tostring(md5 or ""):lower()
        local path = md5 ~= "" and path_by_md5[md5] or nil
        if path then return path end
        local known = format_by_book_key[rqPassportBookKey(title, author)]
        if known and not known.ambiguous_path then return known.path end
        if md5 ~= "" then return "md5:" .. md5 end
        return rqPassportBookKey(title, author)
    end

    local map_signature = table.concat(library_format_signature, "|")
    local signature = table.concat({
        tostring(attr.modification or ""), tostring(attr.change or ""), tostring(attr.size or ""),
        tostring(wal_attr and wal_attr.modification or ""), tostring(wal_attr and wal_attr.change or ""),
        tostring(wal_attr and wal_attr.size or ""), source_signature, map_signature,
        tostring(math.floor(reset_at)),
    }, ":")
    if not force and self._rq_passport_history_cache
        and self._rq_passport_history_cache.signature == signature then
        return self._rq_passport_history_cache
    end

    local ok_module, SQ3 = pcall(require, "lua-ljsqlite3/init")
    if not ok_module or not SQ3 or type(SQ3.open) ~= "function" then
        return self._rq_passport_history_cache
    end
    local ok_conn, conn = pcall(SQ3.open, db_path)
    if not ok_conn or not conn then return self._rq_passport_history_cache end
    if type(conn.exec) == "function" then pcall(conn.exec, conn, "PRAGMA query_only = ON;") end

    local snapshot = {
        signature = signature, imported_at = os.time(), days = {}, books = {},
        total_pages = 0, total_seconds = 0, completed_books = 0,
        read_books = 0, active_days = 0, first_active_date = nil,
        source = source_signature == "all" and "KOReader Statistics (all supported formats)"
            or "KOReader Statistics (selected file formats)",
    }
    local query_ok, query_err = pcall(function()
        local daily = conn:prepare([[
            SELECT date(ps.start_time, 'unixepoch', 'localtime') AS read_date,
                   b.title, b.authors, b.md5,
                   COUNT(DISTINCT ps.page) AS pages,
                   COALESCE(SUM(ps.duration), 0) AS seconds
            FROM page_stat_data ps
            JOIN book b ON b.id = ps.id_book
            WHERE ps.start_time > 0]] .. reset_filter .. [[
            GROUP BY read_date, ps.id_book
            ORDER BY read_date
        ]])
        if not daily then error("Cannot read KOReader daily page history") end
        local row = daily:step()
        while row do
            local date = tostring(row[1] or "")
            local title, author, md5 = tostring(row[2] or ""), tostring(row[3] or ""), tostring(row[4] or "")
            local format = resolve_book_format(title, author, md5)
            if date:match("^%d%d%d%d%-%d%d%-%d%d$")
                and self:isReaderPassportSourceEnabled(nil, format) then
                local target = snapshot.days[date] or { pages = 0, seconds = 0, books = 0, imported = true, book_details = {} }
                local read_pages = math.max(0, tonumber(row[5]) or 0)
                local read_seconds = math.max(0, tonumber(row[6]) or 0)
                target.pages = target.pages + read_pages
                target.seconds = target.seconds + read_seconds
                target.books = target.books + 1
                local book_identity = passport_book_identity(title, author, md5)
                target.book_details[book_identity] = {
                    title = title, pages = read_pages, seconds = read_seconds,
                    file_format = format,
                }
                snapshot.days[date] = target
            end
            row = daily:step()
        end
        pcall(daily.close, daily)

        local hourly = conn:prepare([[
            SELECT date(ps.start_time, 'unixepoch', 'localtime') AS read_date,
                   b.title, b.authors, b.md5,
                   strftime('%H', ps.start_time, 'unixepoch', 'localtime') AS local_hour,
                   COALESCE(SUM(ps.duration), 0) AS seconds
            FROM page_stat_data ps
            JOIN book b ON b.id = ps.id_book
            WHERE ps.start_time > 0]] .. reset_filter .. [[
            GROUP BY read_date, ps.id_book, local_hour
            ORDER BY read_date
        ]])
        if hourly then
            local hour_row = hourly:step()
            while hour_row do
                local date = tostring(hour_row[1] or "")
                local title, author = tostring(hour_row[2] or ""), tostring(hour_row[3] or "")
                local md5 = tostring(hour_row[4] or "")
                local hour = tonumber(hour_row[5])
                local seconds = math.max(0, tonumber(hour_row[6]) or 0)
                local format = resolve_book_format(title, author, md5)
                if date:match("^%d%d%d%d%-%d%d%-%d%d$") and hour and seconds > 0
                    and self:isReaderPassportSourceEnabled(nil, format) then
                    local identity = passport_book_identity(title, author, md5)
                    local day = snapshot.days[date]
                    local detail = day and day.book_details and day.book_details[identity]
                    if detail then
                        detail.hours = type(detail.hours) == "table" and detail.hours or {}
                        detail.hours[hour] = (tonumber(detail.hours[hour]) or 0) + seconds
                    end
                end
                hour_row = hourly:step()
            end
            pcall(hourly.close, hourly)
        end

        local pages_read_expr = reset_at > 0 and "COUNT(DISTINCT ps.page)" or
            "CASE WHEN COALESCE(b.total_read_pages, 0) > COUNT(DISTINCT ps.page) THEN COALESCE(b.total_read_pages, 0) ELSE COUNT(DISTINCT ps.page) END"
        local seconds_expr = reset_at > 0 and "COALESCE(SUM(ps.duration), 0)" or
            "CASE WHEN COALESCE(b.total_read_time, 0) > COALESCE(SUM(ps.duration), 0) THEN COALESCE(b.total_read_time, 0) ELSE COALESCE(SUM(ps.duration), 0) END"
        local books = conn:prepare([[
            SELECT b.title, b.authors,
                   CASE WHEN COALESCE(b.pages, 0) > 0 THEN b.pages ELSE COALESCE(MAX(ps.total_pages), 0) END AS total_pages,
                   ]] .. pages_read_expr .. [[ AS pages_read,
                   ]] .. seconds_expr .. [[ AS seconds,
                   MAX(CASE WHEN ps.total_pages > 0 THEN CAST(ps.page AS REAL) / ps.total_pages ELSE 0 END) AS max_ratio,
                   MIN(ps.start_time) AS first_read_at,
                   MAX(ps.start_time) AS last_read_at,
                   NULLIF(b.last_open, 0) AS last_open,
                   COALESCE(b.md5, '') AS md5
            FROM book b
            LEFT JOIN page_stat_data ps ON ps.id_book = b.id]] .. reset_filter .. [[
            GROUP BY b.id
            ORDER BY b.title COLLATE NOCASE
        ]])
        if not books then error("Cannot read KOReader book statistics") end
        row = books:step()
        while row do
            local title = tostring(row[1] or "")
            local author = tostring(row[2] or "")
            local total_pages = math.max(0, tonumber(row[3]) or 0)
            local pages_read = math.max(0, tonumber(row[4]) or 0)
            local seconds = math.max(0, tonumber(row[5]) or 0)
            local max_ratio = tonumber(row[6]) or 0
            local first_read_at = tonumber(row[7])
            local last_read_at = tonumber(row[8])
            local last_open = tonumber(row[9])
            local md5 = tostring(row[10] or ""):lower()
            local format = resolve_book_format(title, author, md5)
            if total_pages > 0 then max_ratio = math.max(max_ratio, pages_read / total_pages) end
            if title ~= "" and (pages_read > 0 or seconds > 0)
                and self:isReaderPassportSourceEnabled(nil, format) then
                local finished = max_ratio >= 0.999
                local entry = {
                    title = title, author = author, total_pages = total_pages,
                    pages_read = pages_read, seconds = seconds,
                    first_read_at = first_read_at, last_read_at = last_read_at, last_open = last_open,
                    finished = finished, book_key = passport_book_identity(title, author, md5),
                    md5 = md5, file_format = format, is_comic = false,
                    finished_date = finished and last_read_at and os.date("%Y-%m-%d", last_read_at) or nil,
                }
                snapshot.books[#snapshot.books + 1] = entry
                snapshot.total_pages = snapshot.total_pages + pages_read
                snapshot.total_seconds = snapshot.total_seconds + seconds
                snapshot.read_books = snapshot.read_books + 1
                if finished then snapshot.completed_books = snapshot.completed_books + 1 end
            end
            row = books:step()
        end
        pcall(books.close, books)
    end)
    pcall(conn.close, conn)

    if not query_ok then
        if logger and logger.warn then
            pcall(logger.warn, "ReadQuest: Reader Passport could not import KOReader Statistics", query_err)
        end
        return self._rq_passport_history_cache
    end

    local active_dates = {}
    for date, day in pairs(snapshot.days) do
        if (tonumber(day.pages) or 0) > 0 or (tonumber(day.seconds) or 0) > 0 then
            active_dates[#active_dates + 1] = date
            snapshot.active_days = snapshot.active_days + 1
            if not snapshot.first_active_date or date < snapshot.first_active_date then
                snapshot.first_active_date = date
            end
        end
    end
    table.sort(active_dates)
    snapshot.last_active_date = active_dates[#active_dates]
    self._rq_passport_history_cache = snapshot
    return snapshot
end

-- Build one-pass indexes for Book Collection rendering. The previous path
-- walked the complete session and plan histories once per book and counted
-- every series by rescanning the complete library for each matching record.
-- Building these maps once makes those lookups O(1) per book.
function ReadQuest:prepareBookCollectionRenderIndexes()
    local state = self.state or {}
    local sessions = state.sessions or {}
    local reading_plan = state.reading_plan or {}
    local plan_history = reading_plan.history or {}
    local bc = self:getBookCollectionState()
    local indexes = { sessions = {}, completed_plan = {}, series_counts = {} }

    for _, session in ipairs(sessions) do
        if type(session) == "table" then
            local key = session.book_key
            local reset_at = type(key) == "string" and tonumber(bc.ko_reset_at[key]) or nil
            local session_at = tonumber(session.ended_at) or tonumber(session.started_at) or 0
            -- Keep historical entries in storage, but exclude pre-reset sessions
            -- from the current library position, duration and recent-read date.
            if type(key) == "string" and key ~= "" and (not reset_at or reset_at <= 0 or session_at > reset_at) then
                local summary = indexes.sessions[key]
                if not summary then
                    summary = { seconds = 0, last_read = 0, first_opened = nil, latest_page = nil }
                    indexes.sessions[key] = summary
                end
                summary.seconds = summary.seconds + math.max(0, tonumber(session.seconds) or 0)
                local started = tonumber(session.started_at) or tonumber(session.ended_at)
                if started and (not summary.first_opened or started < summary.first_opened) then
                    summary.first_opened = started
                end
                summary.last_read = math.max(summary.last_read, tonumber(session.ended_at) or started or 0)
                local end_page = tonumber(session.end_page)
                if end_page and end_page >= 1 then
                    -- Preserve Core.latestBookPage semantics: the last valid
                    -- session in chronological array order wins, not max(page).
                    summary.latest_page = math.floor(end_page)
                end
            end
        end
    end

    for _, item in ipairs(plan_history) do
        if type(item) == "table" and item.result == "completed"
            and type(item.book_key) == "string" and item.book_key ~= "" then
            local reset_at = tonumber(bc.ko_reset_at[item.book_key]) or 0
            local completed_at = tonumber(item.completed_at) or 0
            if reset_at <= 0 or completed_at > reset_at then
                indexes.completed_plan[item.book_key] = true
            end
        end
    end

    for path, book in pairs(bc.books or {}) do
        local series_name = (bc.series and bc.series[path]) or (type(book) == "table" and book.series) or ""
        if type(series_name) == "string" and series_name ~= "" then
            indexes.series_counts[series_name] = (indexes.series_counts[series_name] or 0) + 1
        end
    end

    self._rq_bc_render_indexes = indexes
    return indexes
end

function ReadQuest:readBookCollectionMetadata(path, lfs)
    if type(path) ~= "string" or path == "" then return {} end
    self._rq_bc_metadata_cache = self._rq_bc_metadata_cache or {}
    local cached_meta = self._rq_bc_metadata_cache[path]
    if cached_meta then return cached_meta end
    local bc = self:getBookCollectionState()
    local old = bc.books[path] or {}
    local reset_at = tonumber(bc.ko_reset_at[path]) or 0
    local name = path:match("([^/]+)$") or path
    local title = old.title or name:gsub("%.[^.]+$", "")
    local author, pages, series, keywords = old.author or "", old.pages or 0, old.series or "", old.keywords or ""
    local description = tostring(old.description or "")
    local series_index = tonumber(old.series_index)
    local attr = rqSafeAttributes(lfs, path)
    local file_size = attr and tonumber(attr.size) or old.file_size or 0
    -- POSIX change time is updated when a file is created/copied on common
    -- reader filesystems; creation time is preferred when the backend exposes it.
    -- Modification time is the portable fallback for filesystems without ctime.
    local file_added_at = attr and tonumber(attr.creation or attr.change or attr.modification) or nil
    local doc_progress = self:readBookDocumentProgress(path)
    if doc_progress.total_pages and doc_progress.total_pages > pages then
        pages = doc_progress.total_pages
    end

    local manager = self:getBookInfoManager()
    if manager then
        local ok, props = pcall(function()
            if type(manager.getDocProps) == "function" then return manager:getDocProps(path) end
            local info = manager:getBookInfo(path, false)
            return info
        end)
        if ok and type(props) == "table" then
            title = props.title or title
            local extracted_author = rqStringAuthors(props.authors)
            if extracted_author == "" then extracted_author = rqStringAuthors(props.author) end
            if extracted_author ~= "" then author = extracted_author end
            pages = tonumber(props.pages) or pages
            series = props.series or series
            series_index = tonumber(props.series_index) or series_index
            keywords = props.keywords or keywords
            description = props.description or props.description_text or props.comments or description
        end
    end

    if self.ui and self.ui.document and self.ui.document.file == path then
        local ok, props = pcall(function() return self.ui.document:getProps() end)
        if ok and type(props) == "table" then
            title = props.title or title
            local extracted_author = rqStringAuthors(props.authors)
            if extracted_author == "" then extracted_author = rqStringAuthors(props.author) end
            if extracted_author ~= "" then author = extracted_author end
            series = props.series or series
            series_index = tonumber(props.series_index) or series_index
            keywords = props.keywords or keywords
            description = props.description or props.description_text or props.comments or description
        end
        pages = self:totalPages() or pages
    end
    -- Prefer the KOReader document's own page count when available; it is the
    -- denominator paired with percent_finished in the same sidecar.
    if doc_progress.total_pages and doc_progress.total_pages > 0 then
        pages = doc_progress.total_pages
    end

    local override = bc.metadata_overrides[path]
    if type(override) == "table" then
        if type(override.title) == "string" and override.title ~= "" then title = override.title end
        if type(override.author) == "string" then author = override.author end
    end

    local stats_dates = self:readBookStatisticsDates(path, title, author, doc_progress.partial_md5)

    local render_indexes = self._rq_bc_render_indexes
    local session_summary = render_indexes and render_indexes.sessions[path]
    local old_last_read = tonumber(old.last_read) or 0
    local old_first_opened = tonumber(old.first_opened)
    if reset_at > 0 then
        if old_last_read <= reset_at then old_last_read = 0 end
        if old_first_opened and old_first_opened <= reset_at then old_first_opened = nil end
    end
    local last_read, first_opened, seconds = old_last_read, old_first_opened, 0
    if render_indexes then
        if session_summary then
            seconds = session_summary.seconds or 0
            first_opened = session_summary.first_opened or first_opened
            last_read = math.max(last_read, tonumber(session_summary.last_read) or 0)
        end
    else
        local sessions = self.state.sessions or {}
        for _, session in ipairs(sessions) do
            local session_at = tonumber(session.ended_at) or tonumber(session.started_at) or 0
            if session.book_key == path and (reset_at <= 0 or session_at > reset_at) then
                seconds = seconds + (tonumber(session.seconds) or 0)
                local started = tonumber(session.started_at) or tonumber(session.ended_at)
                if started and (not first_opened or started < first_opened) then first_opened = started end
                last_read = math.max(last_read, tonumber(session.ended_at) or started or 0)
            end
        end
    end
    if doc_progress.first_read_at then
        first_opened = first_opened and math.min(first_opened, doc_progress.first_read_at) or doc_progress.first_read_at
    end
    if stats_dates and stats_dates.first_read_at then
        first_opened = first_opened and math.min(first_opened, stats_dates.first_read_at) or stats_dates.first_read_at
    end
    if stats_dates then
        last_read = math.max(last_read, tonumber(stats_dates.last_read_at) or 0, tonumber(stats_dates.last_open) or 0)
    end
    local finished_date = doc_progress.finished_date
    if doc_progress.finished and not finished_date and stats_dates and stats_dates.last_read_at then
        finished_date = os.date("%Y-%m-%d", stats_dates.last_read_at)
    end
    if doc_progress.finished and not finished_date and doc_progress.last_read_at then
        finished_date = os.date("%Y-%m-%d", doc_progress.last_read_at)
    end
    local result = {
        title = tostring(title or name), author = tostring(author or ""), pages = math.max(0, tonumber(pages) or 0),
        series = tostring(bc.series[path] or series or ""), series_index = series_index,
        keywords = tostring(keywords or ""),
        description = tostring(description or ""),
        file_size = file_size,
        file_format = rqBookFileExtension(path),
        partial_md5 = doc_progress.partial_md5,
        added_date = old.added_date or (file_added_at and os.date("%Y-%m-%d", file_added_at)) or Core.today_str(),
        added_at = ((tonumber(old.added_at) or 0) > 0 and tonumber(old.added_at))
            or rqAddedTimestamp(old.added_date) or file_added_at,
        first_opened = first_opened, finished_date = finished_date,
        last_read_at = stats_dates and stats_dates.last_read_at or doc_progress.last_read_at,
        last_read = last_read, seconds = seconds,
        doc_page = doc_progress.page, doc_total_pages = doc_progress.total_pages,
        percent_finished = doc_progress.percent_finished, finished = doc_progress.finished == true,
        legacy_read_pages = math.max(0, tonumber(doc_progress.legacy_read_pages) or 0),
        legacy_read_seconds = math.max(0, tonumber(doc_progress.legacy_read_seconds) or 0),
        legacy_days = doc_progress.legacy_days or {},
    }
    self._rq_bc_metadata_cache[path] = result
    return result
end

function ReadQuest:queueBookCollectionCovers(paths)
    if type(paths) ~= "table" or #paths == 0 then return end
    self._rq_cover_pending = self._rq_cover_pending or {}
    self._rq_cover_pending_seen = self._rq_cover_pending_seen or {}
    for _, path in ipairs(paths) do
        if type(path) == "string" and path ~= "" and not self._rq_cover_pending_seen[path] then
            self._rq_cover_pending_seen[path] = true
            self._rq_cover_pending[#self._rq_cover_pending + 1] = path
        end
    end
    if self._rq_cover_scheduled or self._rq_cover_indexing then return end
    self._rq_cover_scheduled = true

    local function is_collection_visible()
        local hub = self.hub
        if not hub or (hub.screen ~= "book_collection" and hub.screen ~= "home") then return false end
        if type(UIManager.isWidgetShown) ~= "function" then return true end
        local ok, shown = pcall(UIManager.isWidgetShown, UIManager, hub)
        return not ok or shown == true
    end

    local function cover_poll_delay()
        -- Keep the cover worker responsive while the library is on screen, but
        -- reduce wakeups when the Hub is hidden underneath another application.
        return is_collection_visible() and 2.5 or 30
    end

    local function schedule_launch(delay)
        UIManager:scheduleIn(delay or 0.8, function()
            local manager = self:getBookInfoManager()
            if not manager or type(manager.extractInBackground) ~= "function" then
                self._rq_cover_scheduled = false
                self._rq_cover_pending = {}
                self._rq_cover_pending_seen = {}
                return
            end
            local busy = false
            if type(manager.isExtractingInBackground) == "function" then
                local busy_ok, state = pcall(manager.isExtractingInBackground, manager)
                busy = busy_ok and state == true
            end
            if busy then
                schedule_launch(cover_poll_delay())
                return
            end

            local jobs = {}
            for _, path in ipairs(self._rq_cover_pending or {}) do
                local info
                local info_ok, cached = pcall(manager.getBookInfo, manager, path, false)
                if info_ok then info = cached end
                if not info or not info.cover_fetched then
                    jobs[#jobs + 1] = {
                        filepath = path,
                        cover_specs = { max_cover_w = 420, max_cover_h = 620 },
                    }
                end
            end
            self._rq_cover_pending = {}
            self._rq_cover_pending_seen = {}
            self._rq_cover_scheduled = false
            if #jobs == 0 then return end

            local launch_ok, launched = pcall(manager.extractInBackground, manager, jobs)
            if not launch_ok or launched == false then
                if logger and logger.warn then
                    pcall(logger.warn, "ReadQuest: background cover indexing could not be started", launched)
                end
                return
            end
            self._rq_cover_indexing = true
            local function check_done()
                local still_busy = false
                if type(manager.isExtractingInBackground) == "function" then
                    local check_ok, state = pcall(manager.isExtractingInBackground, manager)
                    still_busy = check_ok and state == true
                end
                if still_busy then
                    UIManager:scheduleIn(cover_poll_delay(), check_done)
                else
                    self._rq_cover_indexing = false
                    if is_collection_visible() then
                        self.hub:refresh("partial")
                    end
                    if self._rq_cover_pending and #self._rq_cover_pending > 0 and not self._rq_cover_scheduled then
                        self._rq_cover_scheduled = true
                        schedule_launch(cover_poll_delay())
                    end
                end
            end
            UIManager:scheduleIn(cover_poll_delay(), check_done)
        end)
    end
    schedule_launch(0.8)
end

function ReadQuest:scanBookCollection(force)
    local bc = self:getBookCollectionState()
    self._rq_bc_render_indexes = nil
    self._rq_bc_metadata_cache = {}
    if type(self.prepareBookCollectionRenderIndexes) == "function" then
        self:prepareBookCollectionRenderIndexes()
    end
    -- Keep the scaled-cover LRU across statistics/library refreshes. The UI
    -- cache key includes the source file size/mtime, so replaced books naturally
    -- get a fresh cover without evicting every unchanged thumbnail.
    if not force then
        -- Avoid repeating a failed traversal on every UI repaint; the timed
        -- auto-sync performs another forced check after its normal interval.
        self._rq_bc_fs_signature_checked_at = os.time()
    end
    if force then
        self._rq_bc_fs_signature_checked_at = nil
        self._rq_doc_progress_cache = {}
        self._rq_stats_dates_cache = {}
        self._rq_stats_dates_mtime = nil
    end
    local lfs = getBackupLfs()
    if not lfs then return false, "KOReader filesystem library is unavailable" end

    local root = self:getBookCollectionRoot()
    if type(root) ~= "string" or root == "" then
        bc.last_scan_error = "home_dir is not configured"
        return false, bc.last_scan_error
    end

    local root_attr = rqSafeAttributes(lfs, root)
    if not root_attr or root_attr.mode ~= "directory" then
        -- Keep the previously indexed list intact when removable storage is absent.
        bc.last_scan_error = "Library folder is not currently available: " .. root
        bc.last_scan_root = root
        return false, bc.last_scan_error
    end

    local ok_registry, registry = pcall(require, "document/documentregistry")
    if not ok_registry or type(registry) ~= "table" or type(registry.hasProvider) ~= "function" then
        bc.last_scan_error = "KOReader document registry is unavailable"
        return false, bc.last_scan_error
    end

    local found, seen = {}, {}
    local found_directories = {}
    local scanned_dirs = 0
    local scan_complete = true
    local max_books, max_depth = 1200, 8
    local dirs = { { path = root, depth = 0 } }
    local dir_index = 1
    while dir_index <= #dirs and #found < max_books do
        local entry = dirs[dir_index]
        dir_index = dir_index + 1
        local dir_attr = rqSafeAttributes(lfs, entry.path)
        if not dir_attr or dir_attr.mode ~= "directory" then
            scan_complete = false
        else
            -- Keep the complete generic-for expression inside pcall. LuaFileSystem
            -- returns an iterator plus a directory handle; some platform builds may
            -- return an invalid/missing handle when a mount disappears between stat
            -- and open. Letting that error escape would crash the Book Collection UI.
            local iter_ok = pcall(function()
                for name in lfs.dir(entry.path) do
                    if name ~= "." and name ~= ".." and name:sub(1, 1) ~= "." then
                        local full = entry.path:gsub("/$", "") .. "/" .. name
                        local link_attr = rqSafeAttributes(lfs, full, "mode")
                        if not link_attr then scan_complete = false end
                        local symlink = false
                        if type(lfs.symlinkattributes) == "function" then
                            local link_ok, link_info = pcall(lfs.symlinkattributes, full)
                            if link_ok and type(link_info) == "table" and link_info.mode == "link" then symlink = true end
                        end
                        if not symlink and link_attr == "directory" and entry.depth < max_depth then
                            dirs[#dirs + 1] = { path = full, depth = entry.depth + 1 }
                            found_directories[full] = true
                        elseif not symlink and link_attr == "directory" then
                            found_directories[full] = true
                            -- The configured scan depth was reached; do not
                            -- prune records from a subtree that was not visited.
                            scan_complete = false
                        elseif not symlink and link_attr == "file" then
                            -- Older ReadQuest versions created a sleep-card PNG in
                            -- the library's export folder. Never index that synthetic
                            -- screen asset as a book, TBR item, or collection member.
                            if not isLegacyReaderSleepImagePath(full) then
                                local supported_ok, supported = pcall(registry.hasProvider, registry, full)
                                if supported_ok and supported and not seen[full] then
                                    seen[full] = true
                                    found[#found + 1] = full
                                    if #found >= max_books then break end
                                end
                            end
                        end
                    end
                end
            end)
            -- A directory that became unavailable mid-scan is ignored; previously
            -- indexed records are retained so unplugging an SD card never empties it.
            if iter_ok then
                scanned_dirs = scanned_dirs + 1
            else
                scan_complete = false
                if logger and logger.warn then
                    pcall(logger.warn, "ReadQuest: skipped unreadable library directory", entry.path)
                end
            end
        end
    end

    if scanned_dirs == 0 then
        bc.last_scan_error = "Unable to read the library directory; the previous collection was preserved"
        return false, bc.last_scan_error
    end

    if #found >= max_books then scan_complete = false end

    local newly_discovered = {}
    for _, path in ipairs(found) do
        local previous = bc.books[path]
        local meta = self:readBookCollectionMetadata(path, lfs)
        local added_date = previous and previous.added_date or meta.added_date
        local previous_added_at = tonumber(previous and previous.added_at)
        local metadata_added_at = tonumber(meta.added_at)
        local added_at = previous_added_at and previous_added_at > 0 and previous_added_at
            or metadata_added_at and metadata_added_at > 0 and metadata_added_at or nil
        if not added_at then
            -- For a newly discovered file, record the first time ReadQuest sees it.
            -- KOReader cannot reliably observe the exact transfer time for files
            -- copied while the app is closed. Existing v3.5.9 records are migrated
            -- from their saved scan date without pretending that date is exact.
            added_at = previous and rqAddedTimestamp(added_date) or os.time()
            added_at = added_at or os.time()
        end
        -- Keep the just-read metadata snapshot aligned with the normalized
        -- record written below, so the next redraw can reuse it without
        -- repeating DocSettings/BookInfoManager lookups for every book.
        meta.added_date = added_date
        meta.added_at = added_at
        meta.first_opened = meta.first_opened or (previous and previous.first_opened)
        meta.finished_date = meta.finished_date or (previous and previous.finished_date)
        bc.books[path] = {
            title = meta.title, author = meta.author, pages = meta.pages,
            added_date = added_date, added_at = added_at,
            series = meta.series, series_index = meta.series_index, keywords = meta.keywords,
            description = meta.description, file_size = meta.file_size,
            file_format = meta.file_format, partial_md5 = meta.partial_md5,
            last_read = meta.last_read, first_opened = meta.first_opened,
            finished_date = meta.finished_date,
        }
        if not previous then newly_discovered[#newly_discovered + 1] = path end
    end
    -- Index covers for newly discovered books in CoverBrowser's background
    -- subprocess. This avoids the blocking confirmation wizard and avoids
    -- forcing a full library re-index whenever a single book arrives.
    if #newly_discovered > 0 then
        self:queueBookCollectionCovers(newly_discovered)
    end

    -- Only prune disappeared files after a complete traversal of the same
    -- library root. A missing/unmounted SD card or an unreadable subfolder
    -- must never make the collection appear empty.
    local previous_root = bc.last_scan_root
    if scan_complete and previous_root == root then
        local prefix = root == "/" and "/" or (root:gsub("/$", "") .. "/")
        local removed = {}
        for path in pairs(bc.books) do
            if path:sub(1, #prefix) == prefix and not seen[path] then
                local attr = rqSafeAttributes(lfs, path)
                if not attr then removed[#removed + 1] = path end
            end
        end
        for _, path in ipairs(removed) do
            bc.books[path] = nil
            if self._rq_bc_metadata_cache then self._rq_bc_metadata_cache[path] = nil end
            -- Remove collection-only flags for deleted files. Reading-plan,
            -- quest and historical session records are intentionally kept.
            for _, key in ipairs({ "favorites", "hidden", "reading_again", "tags", "series", "metadata_overrides", "memberships" }) do
                if type(bc[key]) == "table" then bc[key][path] = nil end
            end
        end
    end

    -- Build virtual collection entries for existing folders that contain at
    -- least one KOReader-supported book. Counts include descendant folders.
    -- No physical directory or book file is moved, renamed or deleted here.
    local folder_book_counts = {}
    local root_prefix = root == "/" and "/" or (root:gsub("/$", "") .. "/")
    for _, book_path in ipairs(found) do
        local parent = rqPathDir(book_path)
        while parent and parent ~= root and parent ~= "/" do
            folder_book_counts[parent] = (folder_book_counts[parent] or 0) + 1
            parent = rqPathDir(parent)
        end
    end
    local indexed_folders = {}
    local previous_folder_index = bc.library_folders or {}
    for folder_path in pairs(found_directories) do
        local count = folder_book_counts[folder_path] or 0
        if count > 0 and folder_path:sub(1, #root_prefix) == root_prefix then
            local previous_folder = previous_folder_index[folder_path]
            local relative = folder_path:sub(#root_prefix + 1)
            indexed_folders[folder_path] = {
                relative = relative,
                name = folder_path:match("([^/]+)$") or relative,
                book_count = count,
                last_seen = os.time(),
            }
        end
    end
    if scan_complete then
        bc.library_folders = indexed_folders
        if type(bc.home_folder) == "string" and bc.home_folder ~= ""
            and indexed_folders[bc.home_folder] == nil then
            -- A removed/moved Home folder must not strand the user on an
            -- empty library view. The choice resets only after a complete scan.
            bc.home_folder = ""
        end
        for folder_path in pairs(bc.library_folder_labels or {}) do
            if indexed_folders[folder_path] == nil then
                bc.library_folder_labels[folder_path] = nil
            end
        end
    else
        -- An incomplete scan (unmounted card, depth/book cap, or unreadable
        -- directory) must not make a previously indexed folder disappear.
        for folder_path, info in pairs(indexed_folders) do
            bc.library_folders[folder_path] = info
        end
        for folder_path, info in pairs(previous_folder_index) do
            if bc.library_folders[folder_path] == nil then
                bc.library_folders[folder_path] = info
            end
        end
    end
    table.sort(found)
    bc.last_scan_root = root
    bc.last_scan_at = os.time()
    bc.last_scan_count = #found
    bc.last_scan_complete = scan_complete
    bc.last_scan_signature = self:getBookCollectionDirectorySignature(root)
    if bc.last_scan_signature then
        self._rq_bc_fs_signature_checked_at = os.time()
    else
        self._rq_bc_fs_signature_checked_at = nil
    end
    bc.last_stats_signature = self:getBookCollectionStatisticsSignature()
    bc.last_scan_error = nil
    self._rq_bc_render_indexes = nil
    self._rq_bc_records_cache = nil
    self.dirty = true
    self:save()
    return true, #found
end

function ReadQuest:deleteBookCollectionFile(book_key)
    if type(book_key) ~= "string" or book_key == "" then
        return false, "Invalid book path"
    end
    local bc = self:getBookCollectionState()
    if type(bc.books[book_key]) ~= "table" then
        return false, "This book is not indexed by ReadQuest"
    end
    local lfs = getBackupLfs()
    if not lfs then return false, "KOReader filesystem library is unavailable" end
    local link_mode
    if type(lfs.symlinkattributes) == "function" then
        local ok, value = pcall(lfs.symlinkattributes, book_key, "mode")
        if ok then link_mode = value end
    end
    if link_mode == "link" then
        return false, "Refusing to delete a symbolic link"
    end
    local attr = rqSafeAttributes(lfs, book_key)
    if not attr or attr.mode ~= "file" then
        return false, "Book file is not available"
    end
    local reader_ok, ReaderUI = pcall(require, "apps/reader/readerui")
    local reader = reader_ok and type(ReaderUI) == "table" and ReaderUI.instance or nil
    if reader and reader.document and reader.document.file == book_key then
        return false, "Close the currently open book before deleting it"
    end
    local removed, remove_err = os.remove(book_key)
    if not removed then return false, tostring(remove_err or "Could not delete the book file") end

    -- Remove only ReadQuest's library-index metadata. Historical sessions,
    -- achievements and reading-plan history are intentionally retained.
    bc.books[book_key] = nil
    if type(bc.ko_reset_at) == "table" then bc.ko_reset_at[book_key] = nil end
    self._rq_bc_render_indexes = nil
    for _, key in ipairs({ "favorites", "hidden", "reading_again", "tags", "series", "metadata_overrides", "memberships" }) do
        if type(bc[key]) == "table" then bc[key][book_key] = nil end
    end
    self._rq_doc_progress_cache = self._rq_doc_progress_cache or {}
    self._rq_doc_progress_cache[book_key] = nil
    if self._rq_bc_metadata_cache then self._rq_bc_metadata_cache[book_key] = nil end
    self._rq_book_info_cache = self._rq_book_info_cache or {}
    self._rq_book_info_cache[book_key] = nil
    self.dirty = true
    self:save()
    return true
end

function ReadQuest:getBookCollectionRecord(book_key, with_cover)
    local bc = self:getBookCollectionState()
    local ko_book_opened, ko_book_status = self:getKOReaderBookState(book_key)
    local render_indexes = self._rq_bc_render_indexes or self:prepareBookCollectionRenderIndexes()
    local saved = bc.books[book_key] or {}
    local meta = self:readBookCollectionMetadata(book_key, getBackupLfs())
    local reset_at = tonumber(bc.ko_reset_at[book_key]) or 0
    -- KOReader does not persist a dedicated "reset" flag. Its BookList cache
    -- reports been_opened=false after Reset. BookList.getBookStatus returns
    -- the literal status "new" for that case (not nil/empty); include it here,
    -- but require prior reading evidence so genuinely new titles are untouched.
    local ko_reports_unopened = ko_book_opened == false
        and (ko_book_status == "new" or ko_book_status == nil or ko_book_status == "")
    local ko_book_was_reset = ko_reports_unopened and reset_at > 0

    if ko_reports_unopened then
        local old_sessions = render_indexes and render_indexes.sessions[book_key]
        if reset_at <= 0 then
            local prior_activity = (tonumber(meta.last_read) or 0) > 0
                or (tonumber(saved.last_read) or 0) > 0
                or (tonumber(saved.first_opened) or 0) > 0
                or (tonumber(saved.progress) or 0) > 0
                or (tonumber(meta.doc_page) or 0) > 1
                or (tonumber(meta.percent_finished) or 0) > 0
                or meta.finished == true
                or (old_sessions and ((tonumber(old_sessions.last_read) or 0) > 0
                    or (tonumber(old_sessions.seconds) or 0) > 0))
                or (tonumber(self.state.bosses and self.state.bosses[book_key]
                    and self.state.bosses[book_key].pages) or 0) > 1
            local plan_state_for_reset = self:getReadingPlanState()
            local old_plan = plan_state_for_reset.plans[book_key]
            prior_activity = prior_activity or (tonumber(old_plan and old_plan.current_page) or 0) > 1
            if prior_activity then
                reset_at = os.time()
                ko_book_was_reset = true
                bc.ko_reset_at[book_key] = reset_at
                self.dirty = true
                self._rq_ko_reset_markers_dirty = true
                -- Rebuild derived indexes/metadata with this cutoff. Historical
                -- sessions remain in storage for the user's overall reading history.
                self._rq_bc_render_indexes = nil
                self._rq_bc_metadata_cache = self._rq_bc_metadata_cache or {}
                self._rq_bc_metadata_cache[book_key] = nil
                if self._rq_doc_progress_cache then self._rq_doc_progress_cache[book_key] = nil end
                render_indexes = self:prepareBookCollectionRenderIndexes()
                meta = self:readBookCollectionMetadata(book_key, getBackupLfs())
            end
        else
            ko_book_was_reset = true
        end
    end

    local plan_state = self:getReadingPlanState()
    local plan, tbr = plan_state.plans[book_key], plan_state.tbr[book_key]
    local boss = self.state.bosses and self.state.bosses[book_key]
    local total = tonumber(meta.pages) or 0
    if total <= 0 then total = tonumber(saved.pages) or 0 end
    if total <= 0 then total = tonumber(boss and boss.total_pages) or 0 end
    if total <= 0 then total = tonumber(plan and plan.total_pages) or 0 end
    reset_at = tonumber(bc.ko_reset_at[book_key]) or reset_at or 0
    local session_summary = render_indexes and render_indexes.sessions[book_key]
    local page
    if render_indexes then
        page = session_summary and session_summary.latest_page or 1
    else
        page = Core.latestBookPage(self.state, book_key)
    end
    -- Prefer the furthest trustworthy position from ReadQuest history and
    -- KOReader DocSettings. This restores books read before ReadQuest existed.
    if tonumber(meta.doc_page) then page = math.max(page, tonumber(meta.doc_page)) end
    if tonumber(meta.percent_finished) and total > 0 then
        local native_page = math.max(1, math.floor(meta.percent_finished * total + 0.5))
        page = math.max(page, native_page)
    end
    -- Boss and active-plan page fields have no reset-aware timestamp. Once a
    -- native Reset is recorded, do not revive positions from the old lifecycle.
    if reset_at <= 0 and boss then page = math.max(page, tonumber(boss.pages) or 0) end
    if reset_at <= 0 and plan and plan.status == "active" then
        page = math.max(page, tonumber(plan.current_page) or 1)
    end
    local native_percent = tonumber(meta.percent_finished) or 0
    if self.ui and self.ui.document and self.ui.document.file == book_key then
        page = math.max(page, tonumber(self:curPage()) or 1)
        local read_ok, active_percent = pcall(function()
            return self.ui.doc_settings and self.ui.doc_settings:readSetting("percent_finished")
        end)
        active_percent = read_ok and tonumber(active_percent) or nil
        if active_percent and active_percent > 1 and active_percent <= 100 then active_percent = active_percent / 100 end
        if active_percent then native_percent = math.max(native_percent, math.max(0, math.min(1, active_percent))) end
    end
    -- KOReader's Reset action explicitly marks the file as never opened. Do not
    -- let older ReadQuest sessions, cached DocSettings values or plan progress
    -- resurrect the previous position after that native reset.
    if ko_book_was_reset then
        page = 1
        native_percent = 0
    end
    if total > 0 then page = math.min(page, total) end
    local seconds = ko_book_was_reset and 0 or (tonumber(meta.seconds) or 0)
    local status = "unread"
    local completed_plan = reset_at <= 0 and plan and plan.status == "completed"
    if not completed_plan and render_indexes then
        completed_plan = render_indexes.completed_plan[book_key] == true
    elseif not completed_plan then
        local plan_history = self.state.reading_plan and self.state.reading_plan.history or {}
        for _, item in ipairs(plan_history) do
            local completed_at = type(item) == "table" and (tonumber(item.completed_at) or 0) or 0
            if type(item) == "table" and item.book_key == book_key and item.result == "completed"
                and (reset_at <= 0 or completed_at > reset_at) then
                completed_plan = true
                break
            end
        end
    end
    -- Completion wins over stale To-Be-Read/active-plan flags: a document
    -- already marked complete by KOReader must be discoverable in Read Again.
    -- A completed reading-plan flag is only a fallback when no explicit
    -- document progress contradicts it (for example, a stale plan entry on a
    -- file that is currently only 1% read).
    -- A page count from BookInfoManager, a plan, or an old ReadQuest record
    -- must never be used as the denominator for a KOReader page number. Only
    -- compare a page with the total saved beside that same DocSettings progress
    -- record (or the live Reader document while it is open).
    local doc_total = tonumber(meta.doc_total_pages)
    local doc_page = tonumber(meta.doc_page)
    local progress_page, progress_total = doc_page, doc_total
    if self.ui and self.ui.document and self.ui.document.file == book_key then
        local live_page = tonumber(self:curPage())
        local live_total = tonumber(self:totalPages())
        if live_page and live_total and live_total > 0 then
            progress_page, progress_total = live_page, live_total
        end
    end
    local progress_is_known = not ko_book_was_reset and (meta.percent_finished ~= nil
        or (doc_page ~= nil and doc_total ~= nil and doc_total > 0)
        or native_percent > 0 or page > 1)
    local has_started_reading = not ko_book_was_reset and (native_percent > 0 or page > 1
        or (doc_page ~= nil and doc_page > 1)
        or ko_book_status == "reading" or ko_book_status == "abandoned" or ko_book_status == "complete")
    local progress_is_complete = not ko_book_was_reset
        and (native_percent >= 0.999
            or (progress_page ~= nil and progress_total ~= nil
                and progress_total > 0 and progress_page >= progress_total))

    -- Preserve an intentional Finished action, but invalidate that choice if
    -- the reader subsequently makes progress in a new session. This also lets
    -- a stale imported KOReader summary.status=complete be ignored when newer
    -- partial reading progress proves the title is being read again.
    local manual_finished_at = tonumber(saved.manual_finished_at) or 0
    local observed_last_read = math.max(
        tonumber(meta.last_read_at) or 0,
        tonumber(meta.last_read) or 0,
        tonumber(session_summary and session_summary.last_read) or 0
    )
    if manual_finished_at > 0 and observed_last_read > manual_finished_at + 1 then
        saved.manual_finished_at = nil
        manual_finished_at = 0
        self.dirty = true
    end
    if ko_book_status ~= "complete" and manual_finished_at > 0 then
        saved.manual_finished_at = nil
        manual_finished_at = 0
        self.dirty = true
    end
    local stale_native_complete = ko_book_status == "complete"
        and progress_is_known and not progress_is_complete and manual_finished_at <= 0
    local effective_ko_book_status = ko_book_status
    if stale_native_complete then
        effective_ko_book_status = has_started_reading and "reading" or nil
    end

    local plan_claims_finished = not ko_book_was_reset and completed_plan
        and (not progress_is_known or progress_is_complete)
    local metadata_claims_finished = not ko_book_was_reset and meta.finished == true
        and (not progress_is_known or progress_is_complete)
    local is_finished = plan_claims_finished or metadata_claims_finished or progress_is_complete
    if ko_book_status == "complete" and not ko_book_was_reset and not stale_native_complete then
        is_finished = true
    end
    -- KOReader's explicit On hold state takes precedence over stale completion
    -- markers, but a genuine 100% position remains a completed title and is
    -- surfaced in the Reading Again tab as requested.
    if ko_book_status == "abandoned" and not ko_book_was_reset and not progress_is_complete then
        is_finished = false
    end
    -- TBR is a queue for books not yet started. Older versions could leave a
    -- queued entry behind after the reader opened the title; remove that stale
    -- entry at the source so the tab, counter and details action stay in sync.
    if tbr ~= nil and (has_started_reading or is_finished) then
        plan_state.tbr[book_key] = nil
        tbr = nil
        self.dirty = true
        self:save()
    end
    if is_finished then
        status = "finished"
    elseif effective_ko_book_status == "abandoned" and not ko_book_was_reset then
        status = "paused"
    elseif tbr ~= nil and tbr ~= false then
        status = "tbr"
    elseif plan and plan.status == "active" and not ko_book_was_reset then
        status = "currently_reading"
    elseif has_started_reading then
        status = "currently_reading"
    end
    -- A stale Read Again flag cannot turn an unfinished 1%-read book into a
    -- completed title. Keep the flag stored, but activate it only on completion.
    if is_finished and bc.reading_again[book_key] == true then status = "reading_again" end
    local record = {
        book_key = book_key,
        title = (type(meta.title) == "string" and meta.title ~= "" and meta.title)
            or (type(saved.title) == "string" and saved.title ~= "" and saved.title)
            or (book_key:match("([^/]+)$") or book_key),
        author = (rqStringAuthors(meta.author) ~= "" and rqStringAuthors(meta.author))
            or (rqStringAuthors(saved.author) ~= "" and rqStringAuthors(saved.author)) or "",
        pages = total, page = page,
        progress = total > 0 and math.max(
            math.floor(page * 100 / total + 0.5),
            math.floor(native_percent * 100 + 0.5)
        ) or math.floor(native_percent * 100 + 0.5),
        seconds = (reset_at <= 0 and not ko_book_was_reset)
            and math.max(seconds, tonumber(meta.legacy_read_seconds) or 0) or seconds,
        legacy_read_pages = not ko_book_was_reset
            and math.max(0, tonumber(meta.legacy_read_pages) or 0) or 0,
        legacy_days = not ko_book_was_reset and (meta.legacy_days or {}) or {},
        added_date = saved.added_date or meta.added_date,
        added_at = ((tonumber(saved.added_at) or 0) > 0 and tonumber(saved.added_at))
            or tonumber(meta.added_at) or rqAddedTimestamp(saved.added_date or meta.added_date) or 0,
        first_opened = not ko_book_was_reset and meta.first_opened or nil,
        file_size = meta.file_size or saved.file_size or 0,
        file_format = meta.file_format or saved.file_format or rqBookFileExtension(book_key),
        partial_md5 = meta.partial_md5 or saved.partial_md5,
        finished_date = not ko_book_was_reset and (meta.finished_date
            or ((reset_at <= 0 or (tonumber(saved.finished_at) or 0) > reset_at) and saved.finished_date or nil)
            or (is_finished and (meta.last_read_at or meta.last_read)
                and os.date("%Y-%m-%d", meta.last_read_at or meta.last_read) or nil)) or nil,
        series = bc.series[book_key] or meta.series or "", series_index = meta.series_index or saved.series_index,
        keywords = meta.keywords or saved.keywords or "",
        description = meta.description or saved.description or "",
        tags = bc.tags[book_key] or {}, status = status,
        favorite = bc.favorites[book_key] == true,
        hidden = bc.hidden[book_key] == true,
        finished = is_finished,
        _ko_book_opened = ko_book_opened,
        _ko_book_status = effective_ko_book_status,
        -- Completed books are never exposed as TBR, even if an old/stale
        -- reading-plan entry remains in storage for the same path.
        tbr = tbr ~= nil and tbr ~= false and not is_finished, plan = plan and plan.status == "active" and plan or nil,
        last_read = not ko_book_was_reset
            and math.max((reset_at > 0 and (tonumber(saved.last_read) or 0) <= reset_at)
                and 0 or (tonumber(saved.last_read) or 0), tonumber(meta.last_read) or 0) or 0,
    }
    if record.series ~= "" then
        if render_indexes then
            record.series_total = render_indexes.series_counts[record.series] or 0
        else
            local total = 0
            for path, book in pairs(bc.books) do
                local series_name = bc.series[path] or book.series or ""
                if series_name == record.series then total = total + 1 end
            end
            record.series_total = total
        end
    end
    if with_cover then
        local manager = self:getBookInfoManager()
        if manager then
            local ok, info = pcall(function() return manager:getBookInfo(book_key, true) end)
            if ok and type(info) == "table" then record.cover_bb = info.cover_bb end
        end
    end
    return record
end

function ReadQuest:toggleBookCollectionFlag(book_key, flag)
    local bc = self:getBookCollectionState()
    local map = bc[flag]
    if type(map) ~= "table" then return false end
    if map[book_key] then
        map[book_key] = nil
    else
        map[book_key] = true
    end
    self.dirty = true
    self:save()
    return map[book_key] and true or false
end

function ReadQuest:setBookCollectionTags(book_key, tags)
    local bc = self:getBookCollectionState()
    local out, seen = {}, {}
    for tag in tostring(tags or ""):gmatch("[^,;]+") do
        tag = tag:gsub("^%s+", ""):gsub("%s+$", "")
        local k = tag:lower()
        if tag ~= "" and not seen[k] and #out < 30 then seen[k] = true; out[#out + 1] = tag:sub(1, 80) end
    end
    bc.tags[book_key] = out
    self.dirty = true
    self:save()
end

function ReadQuest:setBookCollectionSeries(book_key, series)
    local bc = self:getBookCollectionState()
    series = tostring(series or ""):gsub("^%s+", ""):gsub("%s+$", "")
    bc.series[book_key] = series ~= "" and series or nil
    if bc.books[book_key] then bc.books[book_key].series = series end
    self._rq_bc_render_indexes = nil
    if self._rq_bc_metadata_cache then self._rq_bc_metadata_cache[book_key] = nil end
    self.dirty = true
    self:save()
end

function ReadQuest:removeBookFromCollection(book_key)
    local bc = self:getBookCollectionState()
    bc.hidden[book_key] = true
    self.dirty = true
    self:save()
end

function ReadQuest:setBookCollectionMetadata(book_key, field, value)
    if field ~= "title" and field ~= "author" then return false end
    local bc = self:getBookCollectionState()
    bc.metadata_overrides[book_key] = bc.metadata_overrides[book_key] or {}
    local clean = tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", "")
    bc.metadata_overrides[book_key][field] = clean ~= "" and clean or nil
    if bc.books[book_key] then bc.books[book_key][field] = clean end
    if self._rq_bc_metadata_cache then self._rq_bc_metadata_cache[book_key] = nil end
    self.dirty = true
    self:save()
    return true
end

function ReadQuest:restoreBookToCollection(book_key)
    local bc = self:getBookCollectionState()
    bc.hidden[book_key] = nil
    self.dirty = true
    self:save()
end

function ReadQuest:createBookCollection(name)
    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 80)
    if name == "" then return false, "Collection name cannot be empty" end
    local bc = self:getBookCollectionState()
    for existing in pairs(bc.collections or {}) do
        if tostring(existing):lower() == name:lower() then
            return false, "A collection with this name already exists"
        end
    end
    bc.collections[name] = { created_at = os.time() }
    self.dirty = true
    self:save()
    return true
end

function ReadQuest:renameBookCollection(old_name, new_name)
    old_name = tostring(old_name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    new_name = tostring(new_name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    new_name = new_name:sub(1, 80)
    if old_name == "" or new_name == "" then return false, "Collection name cannot be empty" end
    local bc = self:getBookCollectionState()
    if not bc.collections[old_name] then return false, "Collection no longer exists" end
    if old_name == new_name then return true end
    for existing in pairs(bc.collections) do
        if existing ~= old_name and tostring(existing):lower() == new_name:lower() then
            return false, "A collection with this name already exists"
        end
    end
    bc.collections[new_name] = bc.collections[old_name]
    bc.collections[old_name] = nil
    for _, memberships in pairs(bc.memberships or {}) do
        if type(memberships) == "table" and memberships[old_name] then
            memberships[old_name] = nil
            memberships[new_name] = true
        end
    end
    self.dirty = true
    self:save()
    return true
end

function ReadQuest:deleteBookCollection(name)
    name = tostring(name or "")
    local bc = self:getBookCollectionState()
    if not bc.collections[name] then return false end
    bc.collections[name] = nil
    for book_key, memberships in pairs(bc.memberships or {}) do
        if type(memberships) == "table" then
            memberships[name] = nil
            if next(memberships) == nil then bc.memberships[book_key] = nil end
        end
    end
    self.dirty = true
    self:save()
    return true
end

function ReadQuest:toggleBookCollectionMembership(book_key, collection_name)
    local bc = self:getBookCollectionState()
    bc.memberships[book_key] = bc.memberships[book_key] or {}
    local membership = bc.memberships[book_key]
    if membership[collection_name] then
        membership[collection_name] = nil
    else
        membership[collection_name] = true
    end
    self.dirty = true
    self:save()
    return membership[collection_name] and true or false
end

-- Reconcile a whole custom collection in one write. The selection map is the
-- complete desired membership set, so users can both add and remove books
-- whenever they reopen the editor (not only while the collection is empty).
function ReadQuest:updateBookCollectionMembers(collection_name, selected_map)
    local bc = self:getBookCollectionState()
    if type(collection_name) ~= "string" or collection_name == "" or not bc.collections[collection_name] then
        return false, "Collection no longer exists"
    end
    selected_map = type(selected_map) == "table" and selected_map or {}
    local added, removed = 0, 0
    for book_key, membership in pairs(bc.memberships or {}) do
        if type(membership) == "table" and membership[collection_name] then
            -- Drop stale membership keys too: they can remain after a file was
            -- removed or moved outside the library and should not consume slots.
            if selected_map[book_key] ~= true or type(bc.books[book_key]) ~= "table" then
                membership[collection_name] = nil
                removed = removed + 1
                if next(membership) == nil then bc.memberships[book_key] = nil end
            end
        end
    end
    for book_key, selected in pairs(selected_map) do
        if selected == true and bc.books[book_key] then
            local membership = bc.memberships[book_key]
            if type(membership) ~= "table" then
                membership = {}
                bc.memberships[book_key] = membership
            end
            if not membership[collection_name] then
                membership[collection_name] = true
                added = added + 1
            end
        end
    end
    self.dirty = true
    self._rq_bc_records_cache = nil
    self:save()
    return true, added, removed
end

-- Filesystem folders are virtual, read-only collection scopes. Renaming here
-- changes only the label shown by ReadQuest; it deliberately does not rename
-- the physical directory, because doing so would invalidate KOReader paths,
-- DocSettings and reading-history references.
function ReadQuest:renameBookCollectionFolderLabel(folder_path, new_label)
    local bc = self:getBookCollectionState()
    if type(folder_path) ~= "string" or type(bc.library_folders[folder_path]) ~= "table" then
        return false, "This library folder is no longer available"
    end
    new_label = tostring(new_label or ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 80)
    if new_label == "" then return false, "Folder name cannot be empty" end
    bc.library_folder_labels[folder_path] = new_label
    self.dirty = true
    self._rq_bc_records_cache = nil
    self:save()
    return true
end

function ReadQuest:indexBookCollectionCovers()
    local bc = self:getBookCollectionState()
    -- Explicit cover re-indexing may replace SQLite thumbnails even when the
    -- source book file is unchanged; let the next render load those new covers.
    self._rq_bc_cover_cache = nil
    local paths = {}
    for path in pairs(bc.books or {}) do
        if type(path) == "string" and path ~= "" then
            paths[#paths + 1] = path
        end
    end
    table.sort(paths)
    if #paths == 0 then return false, "No books are indexed yet" end
    local manager = self:getBookInfoManager()
    if not manager or type(manager.extractInBackground) ~= "function" then
        return false, "KOReader Cover Browser background indexer is unavailable"
    end
    self:queueBookCollectionCovers(paths)
    return true, #paths
end


-- --- Reading Plan & TBR Management -------------------------------------
function ReadQuest:getReadingPlanState()
    if type(self.state.reading_plan) ~= "table" then self.state.reading_plan = {} end
    local rp = self.state.reading_plan
    if type(rp.tbr) ~= "table" then rp.tbr = {} end
    if type(rp.plans) ~= "table" then rp.plans = {} end
    if type(rp.history) ~= "table" then rp.history = {} end
    return rp
end

function ReadQuest:getBookMetadata(book_key)
    if type(book_key) ~= "string" or book_key == "" then return nil end
    local rp = self:getReadingPlanState()
    local plan = rp.plans[book_key]
    local tbr = rp.tbr[book_key]
    local library_book = self.state.book_collection and self.state.book_collection.books
        and self.state.book_collection.books[book_key] or nil
    local boss = self.state.bosses and self.state.bosses[book_key]
    local title = (plan and plan.title) or (tbr and tbr.title)
        or (library_book and library_book.title) or (boss and boss.title)
    local author = (plan and plan.author) or (tbr and tbr.author)
        or (library_book and library_book.author) or ""
    local total = (plan and plan.total_pages) or (tbr and tbr.total_pages)
        or (library_book and library_book.pages) or (boss and boss.total_pages) or 0
    if self.ui and self.ui.document and self.ui.document.file == book_key then
        local ok, props = pcall(function() return self.ui.document:getProps() end)
        if ok and type(props) == "table" then
            title = props.title or title
            local author_value = props.authors or props.author or author
            if type(author_value) == "table" then
                local names = {}
                for _, name in ipairs(author_value) do
                    if type(name) == "string" and name ~= "" then names[#names + 1] = name end
                end
                author = #names > 0 and table.concat(names, ", ") or ""
            elseif type(author_value) == "string" then
                author = author_value
            end
        end
        total = self:totalPages() or total
    end
    title = title or (book_key:match("([^/]+)$") or book_key):gsub("%.[^.]+$", "")
    return { book_key = book_key, title = tostring(title), author = tostring(author or ""), total_pages = math.max(0, tonumber(total) or 0) }
end

function ReadQuest:addBookToTBR(book_key, title, author, total_pages)
    if type(book_key) ~= "string" or book_key == "" then return false, self:t("plans_need_book") end
    local rp = self:getReadingPlanState()
    local existing = rp.plans[book_key]
    if existing and existing.status == "active" then return false, self:t("plans_already_planned") end
    if rp.tbr[book_key] then return false, self:t("plans_already_added") end
    local meta = self:getBookMetadata(book_key) or {}
    rp.tbr[book_key] = {
        book_key = book_key,
        title = tostring(title or meta.title or book_key),
        author = tostring(author or meta.author or ""),
        total_pages = math.max(0, tonumber(total_pages) or tonumber(meta.total_pages) or 0),
        added_date = Core.today_str(),
        note = "",
    }
    self.dirty = true
    self:save()
    return true
end

function ReadQuest:addCurrentBookToTBR()
    local doc = self.ui and self.ui.document
    if not (doc and doc.file) then return false, self:t("plans_need_open_book") end
    local book = self:currentBook(true)
    local meta = self:getBookMetadata(doc.file) or {}
    return self:addBookToTBR(doc.file, meta.title or (book and book.title), meta.author, self:totalPages())
end

function ReadQuest:addTrackedBookToTBR(book_key)
    if type(book_key) ~= "string" or book_key == "" then
        return false, self:t("plans_need_book")
    end
    -- Book Collection can discover files that are not in the legacy metadata
    -- cache yet. Use the scanned file's own metadata first, then fall back to
    -- the older ReadQuest cache; a newly indexed book must still be addable.
    local collection_meta = self:readBookCollectionMetadata(book_key, getBackupLfs()) or {}
    local meta = self:getBookMetadata(book_key) or {}
    local filename = book_key:match("([^/]+)$") or book_key
    local title = collection_meta.title or meta.title or filename:gsub("%.[^.]+$", "")
    local author = collection_meta.author or meta.author or ""
    local pages = tonumber(collection_meta.pages) or 0
    if pages <= 0 then pages = tonumber(meta.total_pages) or 0 end
    return self:addBookToTBR(book_key, title, author, pages)
end

function ReadQuest:removeTBRBook(book_key)
    local rp = self:getReadingPlanState()
    if not rp.tbr[book_key] then return false end
    rp.tbr[book_key] = nil
    self.dirty = true
    self:save()
    return true
end

function ReadQuest:createReadingPlan(book_key, deadline)
    if not Core.isValidDate(deadline) or deadline < Core.today_str() then
        return false, self:t("plans_deadline_invalid")
    end
    local rp = self:getReadingPlanState()
    local meta = self:getBookMetadata(book_key)
    if not meta then return false, self:t("plans_need_book") end
    local current_page = Core.latestBookPage(self.state, book_key)
    if self.ui and self.ui.document and self.ui.document.file == book_key then
        current_page = self:curPage() or current_page
    end
    local total = math.max(0, tonumber(meta.total_pages) or 0)
    local old = rp.plans[book_key]
    if old and old.status == "active" then
        old.deadline = deadline
        old.total_pages = math.max(old.total_pages or 0, total)
        old.current_page = math.max(old.current_page or 1, current_page or 1)
    else
        rp.plans[book_key] = {
            book_key = book_key,
            title = meta.title,
            author = meta.author,
            total_pages = total,
            start_page = math.max(1, tonumber(current_page) or 1),
            current_page = math.max(1, tonumber(current_page) or 1),
            start_date = Core.today_str(),
            deadline = deadline,
            created_at = os.time(),
            status = "active",
        }
    end
    rp.tbr[book_key] = nil
    self.dirty = true
    self:save()
    return true
end

function ReadQuest:promptPlanDeadline(book_key)
    local rp = self:getReadingPlanState()
    if not (rp.tbr[book_key] or rp.plans[book_key]) then
        return false, self:t("plans_need_book")
    end
    local default = Core.addDateDays(Core.today_str(), 14)
    local current = rp.plans[book_key] and rp.plans[book_key].deadline or default
    local y, m, d = tostring(current):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    local picker = DateTimeWidget:new{
        year = tonumber(y), month = tonumber(m), day = tonumber(d),
        title_text = self:t("plans_deadline_title"),
        info_text = self:t("plans_deadline_hint"),
        ok_text = self:t("plans_save_deadline"),
        callback = function(date)
            if type(date) ~= "table" then return end
            local selected = string.format("%04d-%02d-%02d", date.year, date.month, date.day)
            local ok, err = self:createReadingPlan(book_key, selected)
            if ok then
                if self.hub then self.hub:go("plans", 1) end
                self:notify(self:t("plans_created"), 3)
            else
                self:notify(tostring(err), 4)
            end
        end,
    }
    UIManager:show(picker)
    return true
end

function ReadQuest:updateReadingPlanProgress(book_key, page, total_pages)
    local rp = self:getReadingPlanState()
    local plan = rp.plans[book_key]
    if not (plan and plan.status == "active") then return end
    if tonumber(page) then plan.current_page = math.max(tonumber(plan.current_page) or 1, tonumber(page)) end
    if tonumber(total_pages) and tonumber(total_pages) > 0 then plan.total_pages = tonumber(total_pages) end
    self.dirty = true
end

function ReadQuest:completeReadingPlan(book_key)
    local rp = self:getReadingPlanState()
    local plan = rp.plans[book_key]
    if not (plan and plan.status == "active") then return false end
    plan.status = "completed"
    plan.completed_at = os.time()
    plan.current_page = math.max(tonumber(plan.current_page) or 1, tonumber(plan.total_pages) or 1)
    rp.history[#rp.history + 1] = {
        book_key = book_key, title = plan.title, deadline = plan.deadline,
        start_date = plan.start_date, completed_at = plan.completed_at, result = "completed",
    }
    self._rq_bc_render_indexes = nil
    while #rp.history > 100 do table.remove(rp.history, 1) end
    self.dirty = true
end

function ReadQuest:cancelReadingPlan(book_key, return_to_tbr)
    local rp = self:getReadingPlanState()
    local plan = rp.plans[book_key]
    if not plan then return false end
    if return_to_tbr then
        rp.tbr[book_key] = {
            book_key = book_key, title = plan.title, author = plan.author,
            total_pages = plan.total_pages, added_date = Core.today_str(), note = "",
        }
    end
    plan.status = "cancelled"
    self.dirty = true
    self:save()
    return true
end


-- Reset returns to a Home surface. Do not stack the weekly invitation over
-- that transition; defer it briefly so the destination launcher/UX can finish
-- mounting first. A later Home visit can still show the pending invitation.
function ReadQuest:suppressWeeklyPromptDuringReset(seconds)
    seconds = math.max(3, tonumber(seconds) or 8)
    self._rq_reset_weekly_prompt_until = os.time() + seconds

    local timer_fields = {
        "_weekly_home_check_timer", "_weekly_hub_home_prompt_timer",
        "_weekly_prompt_timer", "_weekly_recap_timer",
    }
    for _, field in ipairs(timer_fields) do
        local timer = self[field]
        if timer then
            pcall(UIManager.unschedule, UIManager, timer)
            self[field] = nil
        end
    end
    self._weekly_prompt_scheduled = nil
    self._weekly_recap_scheduled = nil

    if self._rq_reset_weekly_prompt_retry then
        pcall(UIManager.unschedule, UIManager, self._rq_reset_weekly_prompt_retry)
        self._rq_reset_weekly_prompt_retry = nil
    end
    local function retryAfterTransition()
        self._rq_reset_weekly_prompt_retry = nil
        local hub_home = self.hub and (self.hub.screen == "home" or self.hub.screen == "book_collection")
        if self:isHomeContext() and (not self.hub or hub_home) then
            self:maybePromptWeeklyQuest(hub_home)
        else
            self:scheduleHomePromptCheck(0.8)
        end
    end
    self._rq_reset_weekly_prompt_retry = retryAfterTransition
    UIManager:scheduleIn(seconds, retryAfterTransition)
end

-- Freeze the imported KOReader Statistics totals as an additive baseline.
-- New ReadQuest page credits are tracked separately until KOReader Statistics
-- catches up; using max(baseline + live delta, current Statistics) prevents the
-- live counter from jumping forward and then reverting to the stale import.
function ReadQuest:captureReaderPassportImportBaseline(history, preserve_unflushed_live)
    if type(self.state) ~= "table" or type(history) ~= "table" then return false end
    local days = type(history.days) == "table" and history.days or {}
    local old_baseline = type(self.state.reader_passport_imported_daily_pages) == "table"
        and self.state.reader_passport_imported_daily_pages or {}
    local live_pages = type(self.state.reader_daily_pages_since_reset) == "table"
        and self.state.reader_daily_pages_since_reset or {}
    local has_old_baseline = (tonumber(self.state.reader_passport_imported_at) or 0) > 0
    local new_baseline = {}
    local delta_total = 0
    local preserved_live_total = 0
    local preserve_live = preserve_unflushed_live == true and not has_old_baseline
    local date_keys = {}
    for date in pairs(days) do date_keys[date] = true end
    for date in pairs(live_pages) do date_keys[date] = true end
    for date in pairs(old_baseline) do date_keys[date] = true end

    for date in pairs(date_keys) do
        if type(date) == "string" and date:match("^%d%d%d%d%-%d%d%-%d%d$") then
            local stats_pages = math.max(0, tonumber(days[date] and days[date].pages) or 0)
            local live_delta = math.max(0, tonumber(live_pages[date]) or 0)
            local old_pages = math.max(0, tonumber(old_baseline[date]) or 0)
            local effective_pages
            if has_old_baseline then
                local stats_delta = math.max(0, stats_pages - old_pages)
                local delta = math.max(stats_delta, live_delta)
                effective_pages = old_pages + delta
                delta_total = delta_total + delta
                -- Statistics can have been refreshed outside ReadQuest; retain
                -- any larger authoritative day total rather than moving back.
                effective_pages = math.max(effective_pages, stats_pages)
            else
                -- During the one-time migration from 3.5.69 there is no saved
                -- import snapshot to tell which live credits Statistics missed.
                -- Preserve those credits additively; all later syncs use the
                -- snapshot/delta comparison above to avoid double counting.
                effective_pages = stats_pages + (preserve_live and live_delta or 0)
                if preserve_live then preserved_live_total = preserved_live_total + live_delta end
            end
            new_baseline[date] = math.floor(effective_pages)
        end
    end

    local stats_total = math.max(0, math.floor(tonumber(history.total_pages) or 0))
    local old_total = math.max(0, math.floor(tonumber(self.state.reader_passport_imported_total_pages) or 0))
    local effective_total
    if has_old_baseline then
        effective_total = math.max(stats_total, old_total + delta_total)
    else
        effective_total = stats_total + preserved_live_total
    end

    self.state.reader_passport_imported_at = os.time()
    self.state.reader_passport_imported_total_pages = effective_total
    self.state.reader_passport_imported_daily_pages = new_baseline
    self.state.reader_passport_imported_source_signature = self:getReaderPassportSourceSignature()
    -- Start a fresh live delta from the captured snapshot. Any page already in
    -- Statistics is in the baseline; unflushed live credits were folded in.
    self.state.reader_daily_pages_since_reset = {}
    rqInvalidateReaderPassportStatusCache(self)
    self.dirty = true
    return true
end

function ReadQuest:resetAll()
    -- Compatibility alias for old UI callbacks: the only reset now available
    -- is the Reader Passport reset. No Gamer/RPG state is recreated.
    return self:resetReaderPassport()
end


-- Reset only the Reader Passport progression. Store a timestamp baseline so
-- older KOReader Statistics / DocSettings remain untouched but are excluded
-- from Reader rank and awards until the user explicitly imports them again.
function ReadQuest:resetReaderPassport()
    self._rq_bc_render_indexes = nil
    if not self.state then return false end
    local reset_at = os.time()
    local today = Core.today_str()
    self.state.reader_passport_reset_at = reset_at
    -- Reset means a clean profile from this moment, not an additive continuation
    -- of a previously imported lifetime snapshot.
    self.state.reader_passport_imported_at = 0
    self.state.reader_passport_imported_total_pages = 0
    self.state.reader_passport_imported_daily_pages = {}
    self.state.reader_daily_pages_since_reset = {}
    -- Reset the live daily-goal counter as well as the Reader Passport
    -- timestamp baseline. Otherwise today's legacy 20/20 value survives and
    -- the first page after reset is incorrectly shown as 21/20.
    self.state.today = { date = today, pages = 0, done = false }
    self.state.days = type(self.state.days) == "table" and self.state.days or {}
    self.state.days[today] = {
        pages = 0, seconds = 0, exp = 0,
        goal = math.max(1, tonumber(self.state.cfg and self.state.cfg.goal) or 20),
        goal_done = false, books = {},
    }
    -- A reset performed while reading starts a fresh timer/session from the
    -- current page, so time spent before the reset cannot credit the next turn.
    if self.session then self:resetSession() end
    if self.last_page ~= nil then self.last_time = reset_at end
    self.state.reader_awards_seen = {}
    self.state.reader_awards_initialized = true
    self.state.reader_awards_suppress_backfill = false

    -- Clear the Reader-only weekly invitation/progress ledger. KOReader reading
    -- history and book files remain untouched; there is no second experience mode.
    local weekly = self.state.weekly or {}
    weekly.weeks = type(weekly.weeks) == "table" and weekly.weeks or {}
    for _, record in pairs(weekly.weeks) do
        if type(record) == "table" then
            record.reader_enrollment = nil
            record.reader_accepted_at = nil
            record.reader_skipped_at = nil
            record.reader_claimed = {}
            record.reader_challenge_completed_at = nil
            record.reader_report_pending = nil
        end
    end
    weekly.reader_recap_seen = {}
    self.state.weekly = weekly
    local week = Core.weekInfo()
    local record = self:ensureWeeklyRecord(week.key)
    record.reader_enrollment = "pending"
    record.reader_accepted_at = nil
    record.reader_skipped_at = nil
    record.reader_claimed = {}
    record.reader_challenge_completed_at = nil
    record.reader_report_pending = nil

    self._rq_passport_history_cache = nil
    rqInvalidateReaderPassportStatusCache(self)
    self._rq_doc_progress_cache = nil
    self._rq_stats_dates_cache = nil
    self.dirty = true
    self:save()
    self:refreshStatusBar()
    return true
end


function ReadQuest:upgradeSkill(skill_id)
    local st = self.state
    local def
    for _, item in ipairs(Core.SKILL_DEFS) do
        if item.id == skill_id then def = item break end
    end
    if not def then return false, "Unknown skill" end
    local rank = Core.skillRank(st, skill_id)
    if rank >= def.max_rank then return false, self:t("skill_max") end
    if (tonumber(st.skill_points) or 0) < 1 then return false, self:t("skill_no_points") end
    st.skills[skill_id] = rank + 1
    st.skill_points = st.skill_points - 1
    st.skill_points_spent = (tonumber(st.skill_points_spent) or 0) + 1
    self.dirty = true
    self:save()
    self:refreshStatusBar()
    return true, st.skills[skill_id]
end

function ReadQuest:selectCustomTitle(title_id)
    if title_id == nil or title_id == "rank" then
        self.state.selected_title = nil
    elseif Core.isCustomTitleUnlocked(self.state, title_id) then
        self.state.selected_title = title_id
    else
        return false, self:t("custom_title_locked")
    end
    self.dirty = true
    self:save()
    self:refreshStatusBar()
    return true
end

function ReadQuest:checkCollections()
    if self:isReaderPassportMode() then return false, {} end
    local st = self.state
    if type(st.collections_claimed) ~= "table" then st.collections_claimed = {} end
    local newly_completed = {}
    for _, set in ipairs(Core.COLLECTION_SETS) do
        local _, _, complete = Core.collectionProgress(st, set)
        if complete and not st.collections_claimed[set.id] then
            st.collections_claimed[set.id] = true
            newly_completed[#newly_completed + 1] = set
            st.exp = st.exp + set.reward
            Core.recordHistory(st, { exp = set.reward })
            self:push({
                icon = set.icon or "chest",
                title = self:t("collection_complete_popup"),
                sub = self:t(set.name_key),
                note = self:t("collection_reward_fmt", set.reward),
            })
        end
    end
    if #newly_completed > 0 then
        self.dirty = true
        return true, newly_completed
    end
    return false, newly_completed
end

function ReadQuest:onFlushSettings()
    -- ReaderUI emits FlushSettings in the same close stack as CloseDocument.
    -- save() recognizes that transition and leaves the write for post-paint.
    self:save()
end

function ReadQuest:resetSession()
    local now = os.time()
    local doc = self.ui and self.ui.document
    local book_title, book_key
    if doc then
        book_key = doc.file
        local ok, title = pcall(function() return self:bookTitle() end)
        if ok then book_title = title end
    end
    self.session = {
        pages = 0,
        seconds = 0,
        book_title = book_title,
        book_key = book_key,
        opened_at = now,
        started_at = nil,
        ended_at = nil,
        start_page = nil,
        end_page = nil,
    }
end

function ReadQuest:recordSessionHistory(session)
    local s = session or self.session
    if not (s and (tonumber(s.pages) or 0) > 0) then return nil end

    local started_at = tonumber(s.started_at) or tonumber(s.opened_at) or os.time()
    local ended_at = tonumber(s.ended_at) or os.time()
    local st = self.state
    st.sessions = st.sessions or {}
    st.session_seq = (tonumber(st.session_seq) or 0) + 1
    local item = {
        id = st.session_seq,
        started_at = started_at,
        ended_at = ended_at,
        date = os.date("%Y-%m-%d", started_at),
        book_key = tostring(s.book_key or ""),
        book_title = tostring(s.book_title or s.book_key or "?"),
        pages = tonumber(s.pages) or 0,
        seconds = tonumber(s.seconds) or 0,
        start_page = tonumber(s.start_page),
        end_page = tonumber(s.end_page),
    }
    st.sessions[#st.sessions + 1] = item
    self._rq_bc_render_indexes = nil
    if self._rq_bc_metadata_cache then self._rq_bc_metadata_cache[item.book_key] = nil end
    if item.book_key ~= "" and item.end_page then
        local boss = self.state.bosses and self.state.bosses[item.book_key]
        self:updateReadingPlanProgress(item.book_key, item.end_page, boss and boss.total_pages)
    end
    -- Keep the most recent 300 sessions (roughly ten months at one session/day).
    while #st.sessions > 300 do table.remove(st.sessions, 1) end
    self.dirty = true
    self:save()
    return item
end

function ReadQuest:presentSessionSummary(entry, lang)
    local ok, popup = pcall(function() return UI.Popup:new{ entry = entry, lang = lang } end)
    if not ok or not popup then
        self:notify(tostring(entry.title) .. "\n" .. tostring(entry.sub or "") .. "\n" .. tostring(entry.note or ""), 8)
        return false
    end
    self.popup = popup
    popup.on_close = function()
        if self.popup == popup then self.popup = nil end
        UIManager:scheduleIn(0.4, function() self:nextPopup() end)
    end
    popup.timer = function() popup:dismiss() end
    UIManager:show(popup, "ui", popup.dimen)
    UIManager:scheduleIn(entry.timeout or 10, popup.timer)
    return true
end

function ReadQuest:scheduleSessionSummaryPopup(entry, lang, delay, wait_for_filemanager)
    if SESSION_SUMMARY_TIMER then
        pcall(UIManager.unschedule, UIManager, SESSION_SUMMARY_TIMER)
        SESSION_SUMMARY_TIMER = nil
        UIManager._readquest_session_summary_timer = nil
    end
    SESSION_SUMMARY_PENDING = { entry = entry, lang = lang, attempts = 0 }
    UIManager._readquest_session_summary_pending = SESSION_SUMMARY_PENDING
    local function try_present()
        SESSION_SUMMARY_TIMER = nil
        UIManager._readquest_session_summary_timer = nil
        local pending = UIManager._readquest_session_summary_pending or SESSION_SUMMARY_PENDING
        if not pending then return end
        local target = self
        if wait_for_filemanager then
            local fm_module = package.loaded["apps/filemanager/filemanager"]
            if not fm_module then
                local ok, module = pcall(require, "apps/filemanager/filemanager")
                if ok then fm_module = module end
            end
            local fm = fm_module and fm_module.instance
            local filemanager_plugin = fm and fm.readquest
            if fm and fm.document == nil and not fm.tearing_down then
                -- The popup is a standalone Canvas widget and does not need the
                -- FileManager plugin instance. Use that instance when ready, but
                -- do not delay the recap just because its plugin field is late.
                target = filemanager_plugin or self
            else
                pending.attempts = pending.attempts + 1
                if pending.attempts <= 15 then
                    SESSION_SUMMARY_TIMER = function() try_present() end
                    UIManager._readquest_session_summary_timer = SESSION_SUMMARY_TIMER
                    UIManager:scheduleIn(0.10, SESSION_SUMMARY_TIMER)
                    return
                end
                -- Avoid dropping the summary forever if a custom launcher replaces
                -- FileManager; fall back to the still-referenced originating plugin.
            end
        end
        SESSION_SUMMARY_PENDING = nil
        UIManager._readquest_session_summary_pending = nil
        target:presentSessionSummary(pending.entry, pending.lang)
    end
    SESSION_SUMMARY_TIMER = try_present
    UIManager._readquest_session_summary_timer = SESSION_SUMMARY_TIMER
    UIManager:scheduleIn(math.max(0.03, tonumber(delay) or 0.5), SESSION_SUMMARY_TIMER)
end

function ReadQuest:showSessionSummary(delay, wait_for_filemanager)
    local s = self.session
    if not (s and (tonumber(s.pages) or 0) > 0) then
        self:resetSession()
        return
    end

    -- Commit the session history before ReaderUI closes. This is the durable
    -- part and must remain synchronous so a quick exit never loses read pages.
    self:recordSessionHistory(s)
    local show_popup = self.state and self.state.cfg and self.state.cfg.session_summary
    if not show_popup then
        self:resetSession()
        return
    end

    -- Take a small immutable snapshot, then defer passport aggregation and text
    -- construction. ReaderUI:onHome() can finish closing the document and show
    -- FileManager/ReadQuest Home before expensive profile metrics are computed.
    local snapshot = {
        pages = tonumber(s.pages) or 0,
        seconds = tonumber(s.seconds) or 0,
        exp = tonumber(s.exp) or 0,
        book_title = tostring(s.book_title or ""),
        book_key = tostring(s.book_key or ""),
        start_page = tonumber(s.start_page),
        end_page = tonumber(s.end_page),
        started_at = tonumber(s.started_at) or tonumber(s.opened_at) or os.time(),
        ended_at = tonumber(s.ended_at) or os.time(),
    }
    local lang = self:lang()
    local passport_mode = self:isReaderPassportMode()
    if passport_mode then
        -- Capture the already-maintained live page milestone before the Home
        -- hand-off invalidates the Reader Passport cache. The popup must never
        -- trigger a full library/SQLite aggregation at the moment it appears.
        local cached = self._rq_reader_passport_status_cache
        if type(cached) == "table" and tonumber(cached.page_current) then
            snapshot.passport_page_status = {
                page_current = math.max(0, tonumber(cached.page_current) or 0),
                page_target = math.max(1, tonumber(cached.page_target) or 10),
                page_progress = math.max(0, math.min(1, tonumber(cached.page_progress) or 0)),
                page_stars = math.max(0, tonumber(cached.page_stars) or 0),
                page_title = cached.lang == lang and cached.page_title or nil,
            }
        end
    end
    self:resetSession()

    local build_delay
    if wait_for_filemanager then
        -- ReaderUI is still in its teardown stack. Let KOReader get the Home
        -- surface on screen first; the summary popup already waits for FileManager.
        build_delay = math.max(0.20, math.min(0.35, tonumber(delay) or 0.25))
    else
        build_delay = math.max(0.12, math.min(0.5, tonumber(delay) or 0.4))
    end

    local function build_summary_popup()
        local time_str = Core.fmtTime(math.max(60, snapshot.seconds), lang)
        local note
        if passport_mode then
            local page_status = snapshot.passport_page_status
            local pages_total = math.max(0, tonumber(page_status and page_status.page_current) or 0)
            local page_title, calculated_stars, calculated_target, calculated_progress
            if UI and UI.Hub and type(UI.Hub.getReaderPageMilestone) == "function" then
                local milestone_ok, title, stars, target, progress = pcall(
                    UI.Hub.getReaderPageMilestone, lang, pages_total)
                if milestone_ok then
                    page_title, calculated_stars, calculated_target, calculated_progress = title, stars, target, progress
                end
            end
            local page_target = math.max(1, tonumber(page_status and page_status.page_target) or tonumber(calculated_target) or 10)
            local page_progress = math.max(0, math.min(1, tonumber(page_status and page_status.page_progress)
                or tonumber(calculated_progress) or (pages_total / page_target)))
            local page_pct = math.floor((1 - page_progress) * 100 + 0.5)
            local next_title = tostring(page_title or page_status and page_status.page_title
                or self:t("reader_page_milestone_first"))
            local page_stars = math.max(0, tonumber(page_status and page_status.page_stars) or tonumber(calculated_stars) or 0)
            note = self:t("reader_session_summary", time_str, Core.fmtNum(snapshot.pages), Core.fmtNum(snapshot.pages),
                page_stars, next_title, Core.fmtNum(pages_total), Core.fmtNum(page_target), page_pct)
        else
            local lv, rem, need = Core.levelInfo(self.state.exp)
            local pct = math.floor(rem / need * 100)
            local title_rank = Core.activeTitle(self.state, lang)
            note = self:t("pop_session_note", time_str, snapshot.pages, Core.fmtNum(snapshot.exp), lv, title_rank, pct)
        end
        local entry = {
            icon = "clock",
            title = self:t("pop_session"),
            sub = snapshot.book_title,
            note = note,
            timeout = 10,
        }
        self:scheduleSessionSummaryPopup(entry, lang,
            wait_for_filemanager and 0.1 or 0.03, wait_for_filemanager == true)
    end

    if not wait_for_filemanager and type(UIManager.nextTick) == "function" then
        -- onCloseDocument runs inside ReaderUI's teardown stack. Queue only
        -- the lightweight text/popup construction for the first UI tick after
        -- Home has returned; do not add a separate 120ms build delay.
        UIManager:nextTick(build_summary_popup)
    else
        UIManager:scheduleIn(build_delay, build_summary_popup)
    end
end

function ReadQuest:onSuspend()
    self:hideToast()
    self.suspend_time = os.time()
    -- Suspend is a durability boundary: never defer the last pending state write.
    self:save(true)
end

function ReadQuest:onResume()
    local now = os.time()
    self.last_time = now
    self:scheduleWeeklyPromptCheck()
    if self:isHomeContext() then self:scheduleHomePromptCheck(0.4) end
    -- Nếu máy ngủ từ 10 phút (600s) trở lên sau một phiên đọc, tổng kết phiên trước rồi bắt đầu phiên mới
    if self.suspend_time and (now - self.suspend_time) >= 600 then
        self.suspend_time = nil
        if self.session and self.session.pages > 0 then
            self:showSessionSummary(0.6)
        else
            self:resetSession()
        end
    else
        self.suspend_time = nil
    end
end

-- --- tích hợp thanh trạng thái (ReaderFooter) & SimpleUI / ZenOS --------
function ReadQuest:getReaderPassportStatus(preloaded_keys, preloaded_records)
    local current_lang = self:lang()
    local cached = self._rq_reader_passport_status_cache
    if type(cached) == "table" and tonumber(cached.rank) and cached.lang == current_lang then return cached end

    -- FileManager and ReaderUI instantiate separate plugin objects. Reuse the
    -- already-computed Home snapshot instead of rescanning the library and
    -- querying Statistics while KOReader is still constructing the reader.
    local shared = UIManager._readquest_reader_passport_status_cache
    if type(shared) == "table" and tonumber(shared.rank) and shared.lang == current_lang
        and type(shared.awards) == "table" then
        self._rq_reader_passport_status_cache = shared
        return shared
    end

    if self._rq_defer_heavy_passport_metrics then
        -- External launchers may open a document without first rendering
        -- ReadQuest Home. In that case expose a cheap, live page milestone now
        -- and defer rank/book/award aggregation until Home is shown again.
        local state = self.state or {}
        local pages = math.max(0, tonumber(state.reader_passport_imported_total_pages) or 0)
        for _, value in pairs(state.reader_daily_pages_since_reset or {}) do
            pages = pages + math.max(0, tonumber(value) or 0)
        end
        local title, stars, target, progress, index = self:t("reader_page_milestone_first"), 0, 10, 0, 1
        if UI and UI.Hub and type(UI.Hub.getReaderPageMilestone) == "function" then
            local ok, t, st, tg, pr, ix = pcall(UI.Hub.getReaderPageMilestone, current_lang, pages)
            if ok then title, stars, target, progress, index = t, st, tg, pr, ix end
        end
        local names = { vi="Người mới bắt đầu", en="New reader", fr="Nouveau lecteur", ja="読書ビギナー", zh="新读者", ko="새 독자" }
        local fallback = {
            lang = current_lang, rank = 0, rank_index = 1, name = names[current_lang] or "New reader",
            completed_books = 0, progress = 0, page_stars = stars, page_title = title,
            page_current = pages, page_target = math.max(1, tonumber(target) or 10),
            page_progress = math.max(0, math.min(1, tonumber(progress) or 0)),
            page_rank_index = index, awards = {}, _rq_lightweight = true,
        }
        self._rq_reader_passport_status_cache = fallback
        return fallback
    end

    if UI and UI.Hub and type(UI.Hub.getReaderPassportStatus) == "function" then
        local ok, status = pcall(UI.Hub.getReaderPassportStatus, self, false, preloaded_keys, preloaded_records)
        if ok and type(status) == "table" then return status end
    end
    local names = { vi="Người mới bắt đầu", en="New reader", fr="Nouveau lecteur", ja="読書ビギナー", zh="新读者", ko="새 독자" }
    return {
        lang = current_lang, rank = 0, rank_index = 1, name = names[current_lang] or "New reader", completed_books = 0, progress = 0,
        page_stars = 0, page_title = self:t("reader_page_milestone_first"),
        page_current = 0, page_target = 10, page_progress = 0,
    }
end

function ReadQuest:getStatusText()
    if not (self.state and self.state.cfg and self.state.cfg.status_bar) then
        return nil
    end
    if self:isReaderPassportMode() then
        local info = self:getReaderPassportStatus()
        local stars = math.max(0, tonumber(info.page_stars) or 0)
        local title = tostring(info.page_title or self:t("reader_page_milestone_first"))
        local current = Core.fmtNum(info.page_current or 0)
        local target = Core.fmtNum(info.page_target or 10)
        local pct = math.floor(math.max(0, math.min(1, tonumber(info.page_progress) or 0)) * 10000 + 0.5) / 100
        local page_unit = tostring(self:t("unit_page")):gsub("^%s+", "")
        return string.format("%d★ %s · %s/%s %s · %.2f%%", stars, title, current, target, page_unit, pct)
    end
    local lv, rem, need = Core.levelInfo(self.state.exp)
    local pct = math.floor(rem / need * 100)
    local title = Core.activeTitle(self.state, self:lang())
    return string.format("Lv.%d %s (%s/%s • %d%%)", lv, title, Core.fmtNum(rem), Core.fmtNum(need), pct)
end

function ReadQuest:getShortStatusText()
    if not (self.state and self.state.cfg and self.state.cfg.status_bar) then
        return nil
    end
    if self:isReaderPassportMode() then
        local info = self:getReaderPassportStatus()
        local pct = math.floor(math.max(0, math.min(1, tonumber(info.page_progress) or 0)) * 10000 + 0.5) / 100
        return string.format("%d★ · %s/%s · %.2f%%", math.max(0, tonumber(info.page_stars) or 0),
            Core.fmtNum(info.page_current or 0), Core.fmtNum(info.page_target or 10), pct)
    end
    local lv, rem, need = Core.levelInfo(self.state.exp)
    local pct = math.floor(rem / need * 100)
    return string.format("Lv.%d (%d%%)", lv, pct)
end

function ReadQuest:getStatusIcons()
    if not (self.state and self.state.cfg and self.state.cfg.status_bar) then
        return nil, nil
    end
    if self:isReaderPassportMode() then return "pack_settings_star", nil end
    local lv = Core.levelInfo(self.state.exp)
    local rank_icon = Core.titleIcon(lv)
    local latest_ach = Core.latestAchievement(self.state)
    local ach_icon = latest_ach and latest_ach.icon or nil
    return rank_icon, ach_icon
end

function ReadQuest:hookStatusBar()
    local footer = self.ui and self.ui.view and self.ui.view.footer
    if not footer then return end
    -- ReaderUI can replace ReaderFooter during a document/view rebuild. Hook the
    -- actual current instance instead of keeping a process-wide boolean that
    -- accidentally leaves the replacement footer without ReadQuest content.
    if self._footer_hooked and self._rq_footer_ref == footer then return end
    self._footer_hooked = true
    self._rq_footer_ref = footer

    -- 1. Đăng ký vào additional_footer_content (nếu bản KOReader hỗ trợ).
    -- Keep a stable callback reference so the menu item can be named explicitly.
    if type(footer.addAdditionalFooterContent) == "function" then
        self._rq_footer_content_callback = self._rq_footer_content_callback or function()
            return self:getStatusText()
        end
        local already_added = false
        if type(footer.additional_footer_content) == "table" then
            for _, callback in ipairs(footer.additional_footer_content) do
                if callback == self._rq_footer_content_callback then
                    already_added = true
                    break
                end
            end
        end
        if not already_added then
            pcall(function()
                footer:addAdditionalFooterContent(self._rq_footer_content_callback)
            end)
        end
    end
    -- KOReader labels this footer item "External content" by default. Rename
    -- this instance's corresponding option to the user-facing ReadQuest label.
    if type(footer.textOptionTitles) == "function" and not footer._readquest_title_patch then
        local original_text_option_titles = footer.textOptionTitles
        footer.textOptionTitles = function(f_self, option, ...)
            if option == "additional_content" then
                local callbacks = f_self.additional_footer_content
                if type(callbacks) == "table" then
                    for _, callback in ipairs(callbacks) do
                        if callback == self._rq_footer_content_callback then return "Lv ReadQuest" end
                    end
                end
            end
            return original_text_option_titles(f_self, option, ...)
        end
        footer._readquest_title_patch = true
    end

    -- 2. Móc nối getStatusText của ReaderFooter để chỉ hiển thị text cấp độ & tiến độ
    if type(footer.getStatusText) == "function" then
        local orig_getStatusText = footer.getStatusText
        footer.getStatusText = function(f_self, ...)
            local res = orig_getStatusText(f_self, ...)
            local rq_txt = self:getStatusText()
            if self:isReaderPassportMode() and rq_txt and rq_txt ~= "" then
                -- KOReader add-ons may return the unresolved ReaderPassport.%d pages
                -- translation key; Reader mode uses the ReadQuest rank instead.
                return rq_txt
            end
            if rq_txt and rq_txt ~= "" then
                if res and res ~= "" then
                    return res .. "  |  " .. rq_txt
                end
                return rq_txt
            end
            return res
        end
    end

    -- 3. Xuất API toàn cục & sự kiện cho SimpleUI / ZenOS
    _G.ReadQuestStatus = function() return self:getStatusText() end
    _G.ReadQuestShortStatus = function() return self:getShortStatusText() end
    _G.ReadQuestIcons = function() return self:getStatusIcons() end
end
function ReadQuest:refreshStatusBar()
    local passport_mode = self:isReaderPassportMode()
    local rank_icon, ach_icon = self:getStatusIcons()
    local payload = {
        rank_icon = rank_icon,
        latest_ach_icon = ach_icon,
        text = self:getStatusText(),
        short_text = self:getShortStatusText(),
        mode = passport_mode and "reader_passport" or "adventure",
    }
    if passport_mode then
        local info = self:getReaderPassportStatus()
        payload.level = tonumber(info.page_stars) or 0
        payload.title = info.page_title or ""
        payload.pages = tonumber(info.page_current) or 0
        payload.rem = payload.pages
        payload.need = math.max(1, tonumber(info.page_target) or 10)
        payload.pct = math.floor(math.max(0, math.min(1, tonumber(info.page_progress) or 0)) * 10000 + 0.5) / 100
        payload.completed_books = tonumber(info.completed_books) or 0
    else
        local lv, rem, need = Core.levelInfo(self.state.exp)
        payload.level = lv
        payload.title = Core.activeTitle(self.state, self:lang())
        payload.exp = self.state.exp
        payload.rem = rem
        payload.need = need
        payload.pct = math.floor(rem / need * 100)
    end
    UIManager:broadcastEvent(require("ui/event"):new("ReadQuestUpdated", payload))
    local footer = self.ui and self.ui.view and self.ui.view.footer
    if footer then
        -- refreshFooter(force_text, force_layout) is the public ReaderFooter
        -- refresh path: it regenerates additional_footer_content before repaint.
        -- Calling onUpdateFooter first can repaint the previous cached string.
        local refreshed = false
        if type(footer.refreshFooter) == "function" then
            refreshed = pcall(function() footer:refreshFooter(true, true) end)
        end
        if not refreshed and type(footer.onUpdateFooter) == "function" then
            refreshed = pcall(function() footer:onUpdateFooter(true) end)
        end
        if not refreshed and type(footer._updateFooterText) == "function" then
            refreshed = pcall(function() footer:_updateFooterText(true, true) end)
        end
        if not refreshed and type(footer.updateFooter) == "function" then
            pcall(function() footer:updateFooter(true) end)
        end
        pcall(UIManager.setDirty, UIManager, footer, "ui")
        local dialog = self.ui and self.ui.view and self.ui.view.dialog
        if dialog then pcall(UIManager.setDirty, UIManager, dialog, "ui") end
    end
end

function ReadQuest:ensureReaderPassportImportBaseline()
    if not self:isReaderPassportMode() then return false end
    if (tonumber(self.state and self.state.reader_passport_reset_at) or 0) > 0 then return false end
    local current_signature = self:getReaderPassportSourceSignature()
    local imported_at = tonumber(self.state and self.state.reader_passport_imported_at) or 0
    local previous_signature = self.state and self.state.reader_passport_imported_source_signature
    if imported_at > 0 and previous_signature == current_signature then return false end
    -- The Home renderer already queried Statistics to build its Passport
    -- metrics. Reuse that signature-checked snapshot instead of forcing a
    -- second full SQLite pass during the same Home visit.
    local ok, history = pcall(self.readKoreaderPassportHistory, self, false)
    if not ok or type(history) ~= "table" or not history.imported_at then return false end
    -- This also migrates old installations whose 3.5.70-era baseline excluded
    -- comic formats. Rebuild from the newly selected file formats without
    -- touching KOReader Statistics or replaying historical achievement popups.
    if not self:rebuildReaderPassportImportBaseline(history) then return false end
    self:save()
    return true
end

function ReadQuest:onReaderReady()
    local reader_ready_started = os.clock()
    self._rq_bc_records_cache = nil
    local shared_status = UIManager._readquest_reader_passport_status_cache
    if type(shared_status) == "table" and tonumber(shared_status.rank)
        and shared_status.lang == self:lang() and type(shared_status.awards) == "table" then
        self._rq_reader_passport_status_cache = shared_status
    else
        -- No Home snapshot (e.g. opening from Bookshelf/another launcher):
        -- do not run a library scan or SQLite aggregation in ReaderReady.
        rqInvalidateReaderPassportStatusCache(self)
    end
    -- Even with a shared snapshot, defer full metric refreshes until Home is
    -- visible again. Page milestones are updated from the shared live counter.
    self._rq_defer_heavy_passport_metrics = true
    UIManager._readquest_suppress_next_open_notice = nil
    UIManager._readquest_skip_open_forced_repaint = nil
    if UIManager._readquest_open_notice_suppressed then
        UIManager._readquest_open_notice_suppressed = nil
        pcall(logger.info, "ReadQuest: KOReader native opening notice suppressed")
    end
    local active_file = self.ui and self.ui.document and self.ui.document.file
    if active_file and self._rq_doc_progress_cache then
        self._rq_doc_progress_cache[active_file] = nil
    end
    if active_file and self._rq_bc_metadata_cache then
        self._rq_bc_metadata_cache[active_file] = nil
    end
    self.last_page = nil
    self.last_time = os.time()
    self.suspend_time = nil
    local pending = self.pending_restored_session
    local current_file = self.ui and self.ui.document and self.ui.document.file
    if type(pending) == "table" and current_file and pending.book_key == current_file then
        self.session = pending
        self.pending_restored_session = nil
    else
        self:resetSession()
    end
    -- ReaderReady runs inside ReaderUI construction, before KOReader places the
    -- reader window on screen. Hooking and refreshing the footer here forces
    -- extra layout/repaint work into the open path. Move it just after the
    -- ReaderUI window is actually visible.
    local reader_ui = self.ui
    UIManager:scheduleIn(0.35, function()
        if self.ui ~= reader_ui or not (reader_ui and reader_ui.document) then return end
        local shown_ok, shown = pcall(UIManager.isWidgetShown, UIManager, reader_ui)
        if shown_ok and not shown then return end

        -- Complete nonessential ReaderUI setup only after the document is
        -- visible. This avoids building menu tabs/footer callbacks while
        -- ReaderUI:new() is still on KOReader's critical open/render path.
        if self._rq_deferred_reader_ui_setup then
            self._rq_deferred_reader_ui_setup = nil
            pcall(self.restoreLegacyReaderSleepSettings, self)
            self:scheduleWeeklyPromptCheck()
            registerInToolsMenu()
            if self:isReadQuestUIEnabled() then
                ensureReadQuestReaderIcon()
                self:installReaderMenuTab()
            end
            if reader_ui.menu then
                pcall(reader_ui.menu.registerToMainMenu, reader_ui.menu, self)
            end
        end
        if self._rq_pending_initial_state_save then
            self._rq_pending_initial_state_save = nil
            local save_started = os.clock()
            local save_ok, save_result = pcall(self.save, self, true)
            local save_elapsed = os.clock() - save_started
            if not save_ok then
                pcall(logger.warn, "ReadQuest: deferred initial state migration save failed", tostring(save_result))
            elseif save_elapsed >= 0.05 then
                pcall(logger.info, string.format("ReadQuest: deferred initial state migration save took %.0fms", save_elapsed * 1000))
            end
        end
        self:hookStatusBar()
        self:refreshStatusBar()
    end)
    local ready_elapsed = os.clock() - reader_ready_started
    local open_started = tonumber(UIManager._readquest_open_started_at)
    if open_started then
        local open_elapsed = math.max(0, os.clock() - open_started)
        UIManager._readquest_open_started_at = nil
        pcall(logger.info, string.format("ReadQuest: ShowingReader-to-ReaderReady %.3fs; ReaderReady work %.0fms",
            open_elapsed, ready_elapsed * 1000))
    elseif ready_elapsed >= 0.05 then
        pcall(logger.warn, string.format("ReadQuest: ReaderReady completed in %.0fms (heavy Passport metrics deferred=%s)",
            ready_elapsed * 1000, tostring(self._rq_defer_heavy_passport_metrics == true)))
    end
end

function ReadQuest:checkReaderPassportAwards()
    if not self:isReaderPassportMode() or not (UI and UI.Hub and type(UI.Hub.getReaderPassportStatus) == "function") then
        return false
    end
    local status
    if self._rq_defer_heavy_passport_metrics then
        status = self._rq_reader_passport_status_cache or self:getReaderPassportStatus()
        if type(status) ~= "table" or type(status.awards) ~= "table" or #status.awards == 0 then
            self._rq_reader_passport_awards_pending = true
            return false
        end
        -- During a live reading session, update only metrics that are already
        -- available without filesystem or SQLite access. Full library-derived
        -- award metrics are reconciled after returning Home.
        local pages = math.max(0, tonumber(status.page_current) or 0)
        local best_day_pages = 0
        for _, day in pairs((self.state and self.state.days) or {}) do
            if type(day) == "table" then
                best_day_pages = math.max(best_day_pages, tonumber(day.pages) or 0)
            end
        end
        for _, day in pairs(status.daily_history or {}) do
            if type(day) == "table" then
                best_day_pages = math.max(best_day_pages, tonumber(day.pages) or 0)
            end
        end
        for _, award in ipairs(status.awards) do
            local award_id = tostring(award.id or "")
            local value = nil
            if award_id:match("^pages_%d+$") then
                value = pages
            elseif award_id:match("^best_day_%d+$") then
                value = best_day_pages
            end
            if value ~= nil then
                award.value = value
                award.unlocked = value >= (tonumber(award.target) or math.huge)
            end
        end
        local earned = 0
        for _, award in ipairs(status.awards) do if award.unlocked then earned = earned + 1 end end
        status.awards_earned = earned
        self._rq_reader_passport_awards_pending = true
    else
        local cached = self._rq_reader_passport_status_cache
        if type(cached) == "table" and cached.lang == self:lang() and type(cached.awards) == "table" then
            status = cached
        else
            local ok
            ok, status = pcall(UI.Hub.getReaderPassportStatus, self, true)
            if not ok or type(status) ~= "table" or type(status.awards) ~= "table" then return false end
        end
    end
    local state = self.state
    if type(state.reader_awards_seen) ~= "table" then state.reader_awards_seen = {} end
    -- These four page awards are new in this release. Existing users may
    -- already be beyond one or more thresholds; record those as historical
    -- progress once, but leave every still-locked threshold eligible to pop
    -- when the reader reaches it during normal use.
    if state.reader_awards_initialized and not state.reader_awards_page_milestones_v2_migrated then
        local new_page_milestones = {
            pages_10 = true, pages_50 = true, pages_100 = true, pages_300 = true,
        }
        for _, award in ipairs(status.awards) do
            if new_page_milestones[award.id] and award.unlocked then
                state.reader_awards_seen[award.id] = true
            end
        end
        state.reader_awards_page_milestones_v2_migrated = true
        self.dirty = true
        self:save()
    end
    if not state.reader_awards_initialized or state.reader_awards_suppress_backfill then
        -- Establish a quiet baseline for imported/legacy history. This branch is
        -- deliberately one-shot: future milestones earned during normal reading
        -- still generate a notification.
        for _, award in ipairs(status.awards) do
            if award.unlocked then state.reader_awards_seen[award.id] = true end
        end
        state.reader_awards_initialized = true
        state.reader_awards_suppress_backfill = false
        state.reader_awards_page_milestones_v2_migrated = true
        self.dirty = true
        self:save()
        return false
    end
    local newly_unlocked = {}
    for _, award in ipairs(status.awards) do
        if award.unlocked and not state.reader_awards_seen[award.id] then
            state.reader_awards_seen[award.id] = true
            newly_unlocked[#newly_unlocked + 1] = award
        end
    end
    if #newly_unlocked == 0 then return false end
    -- Unlock state is always committed, even when the user disables popups.
    -- This prevents silent awards from being replayed later if notifications
    -- are enabled again. Page-turn mini notifications remain an independent
    -- setting (`toast`).
    local notify_awards = not (state.cfg and state.cfg.reader_award_notifications == false)
    if notify_awards then
        local names = {}
        for _, award in ipairs(newly_unlocked) do names[#names + 1] = tostring(award.title or award.id) end
        self:push({
            icon = "trophy",
            title = self:t("reader_award_popup_title"),
            sub = table.concat(names, " • "),
            note = self:t("reader_award_popup_note", #newly_unlocked),
            timeout = 9,
        })
        self:flushMessages()
    end
    self.dirty = true
    self:save()
    return true
end

function ReadQuest:onCloseDocument()
    local app_exiting = rqIsAppExiting()
    -- Set this before session recording/summary callbacks: both may call
    -- save(), and their whole-file flush must not block ReaderUI teardown.
    UIManager._readquest_close_transition = not app_exiting
    -- Match the fast launcher pattern: raise the already-rendered Home before
    -- ReaderUI creates/shows FileManager, and let its folder listing wait until
    -- the user actually exits ReadQuest Home. Do not reopen a parked screen on
    -- an application shutdown.
    local parked_hub = UIManager._readquest_parked_hub
    if not app_exiting and parked_hub and parked_hub._rq_parked_for_reader then
        UIManager._readquest_open_home_once = nil
        rqInstallLazyFileChooserPatch()
        UIManager._readquest_lazy_listing_pending = true
        local listing_generation = (tonumber(UIManager._readquest_lazy_listing_generation) or 0) + 1
        UIManager._readquest_lazy_listing_generation = listing_generation
        UIManager:scheduleIn(2.0, function()
            if UIManager._readquest_lazy_listing_generation == listing_generation then
                UIManager._readquest_lazy_listing_pending = nil
            end
        end)
        -- Do not promote Home yet: ReaderUI:onHome() still has to create/show
        -- FileManager. The showFileManager hook promotes/adopts Home immediately
        -- after that insertion, before KOReader gets a chance to repaint.
    end
    self._rq_bc_records_cache = nil
    -- Keep the Reader Passport status cache: creditPage updates its page
    -- counters as each page is credited, avoiding a full history rescan at close.
    -- getReaderPassportStatus() will rebuild it if missing or stale.
    -- A book close is a return to KOReader's existing Home/FileManager surface,
    -- not a fresh app startup. Do not stack the ReadQuest dashboard over the
    -- session recap or immediately reopen it on the newly-created plugin instance.
    markReadQuestHomeOpened()
    self._readquest_startup_home_opened = true
    if self._readquest_startup_home_timer then
        pcall(UIManager.unschedule, UIManager, self._readquest_startup_home_timer)
        self._readquest_startup_home_timer = nil
    end
    local closed_file = self.ui and self.ui.document and self.ui.document.file
    if closed_file and self._rq_doc_progress_cache then
        self._rq_doc_progress_cache[closed_file] = nil
    end
    if closed_file and self._rq_bc_metadata_cache then
        self._rq_bc_metadata_cache[closed_file] = nil
    end
    self:hideToast()
    self.popq, self.pending = {}, {}
    if self.popup then pcall(function() self.popup:dismiss() end) end
    local ok, status = pcall(function()
        local summary = self.ui.doc_settings and self.ui.doc_settings:readSetting("summary")
        return summary and summary.status
    end)
    if not self:isReaderPassportMode() then
        if ok and status == "complete" then
            local book = self:currentBook(false)
            if book and not book.defeated then
                self:withLevelCheck(function() self:checkBoss(nil, true) end)
            end
        end
        self:updateWeeklyQuests()
    end
    local has_session_pages = self.session and (tonumber(self.session.pages) or 0) > 0
    if has_session_pages then
        -- recordSessionHistory() inside showSessionSummary() commits all dirty
        -- Reader state in the same flush. Avoid a second synchronous settings
        -- write immediately before leaving the ReaderUI.
        self:showSessionSummary(0.12, false)
        self:save() -- no-op after the history commit; retains safety if no session was saved
    else
        self:save()
        self:showSessionSummary(0.12, false)
    end
    if self:isReaderPassportMode() then
        -- Reader Passport baseline/award backfill now runs after the retained
        -- Home has returned, not on a timer that could collide with a rapid
        -- second book open. If no ReadQuest Home is used, it remains pending
        -- until the user next opens the Passport/Home screen.
        local wait_for_summary = self.state and self.state.cfg and self.state.cfg.session_summary
        self:scheduleHomePromptCheck(wait_for_summary and 11 or 2.2)
    end

    -- FlushSettings and CloseWidget will run before ReaderUI:onHome() returns.
    -- Defer their state-file write until the retained Home has been painted.
    -- On application exit, however, commit synchronously instead of scheduling
    -- work that may be canceled while KOReader tears down its event loop.
    if app_exiting then
        UIManager._readquest_close_transition = nil
        self:save(true)
    else
        rqSchedulePostCloseSave(self)
    end
    if not app_exiting and parked_hub and parked_hub._rq_parked_for_reader then
        local generation = (UIManager._readquest_restore_home_generation or 0) + 1
        UIManager._readquest_restore_home_generation = generation
        UIManager:nextTick(function()
            if UIManager._readquest_restore_home_generation ~= generation then return end
            if rqReaderDocumentIsOpen() then
                -- A document switch/reload occurred; keep the Home parked below it.
                UIManager._readquest_lazy_listing_pending = nil
                return
            end
            local function restore_parked_home(attempt)
                if UIManager._readquest_restore_home_generation ~= generation then return end
                -- The synchronous showFileManager hook may already have
                -- adopted/promoted Home. Avoid retrying a completed transition.
                if not parked_hub._rq_parked_for_reader then return end
                if rqReaderDocumentIsOpen() then return end
                local target = rqCurrentFileManagerPlugin() or self
                if target and type(target.adoptParkedHub) == "function" then
                    target:adoptParkedHub(parked_hub)
                elseif attempt < 12 then
                    UIManager:scheduleIn(0.10, function() restore_parked_home(attempt + 1) end)
                else
                    -- If a custom launcher never creates FileManager, fall back
                    -- to the originating instance while retaining the widget.
                    self:adoptParkedHub(parked_hub)
                end
            end
            restore_parked_home(0)
        end)
    end
end

-- --- mở giao diện ------------------------------------------------------
function ReadQuest:reconcileCollections()
    if self:isReaderPassportMode() then return false end
    local st = self.state
    if type(st.collections_claimed) ~= "table" then st.collections_claimed = {} end
    local has_unclaimed_complete = false
    for _, set in ipairs(Core.COLLECTION_SETS) do
        local _, _, complete = Core.collectionProgress(st, set)
        if complete and not st.collections_claimed[set.id] then
            has_unclaimed_complete = true
            break
        end
    end
    if has_unclaimed_complete then
        self:withLevelCheck(function() self:checkCollections() end)
    end
end

function ReadQuest:scheduleReaderPassportHomeMaintenance(hub, delay)
    if not self:isReaderPassportMode() or type(hub) ~= "table" then return false end
    if self._rq_reader_passport_maintenance_timer then
        pcall(UIManager.unschedule, UIManager, self._rq_reader_passport_maintenance_timer)
    end
    local generation = (tonumber(self._rq_reader_passport_maintenance_generation) or 0) + 1
    self._rq_reader_passport_maintenance_generation = generation
    local target = self
    self._rq_reader_passport_maintenance_timer = function()
        if target._rq_reader_passport_maintenance_generation ~= generation then return end
        target._rq_reader_passport_maintenance_timer = nil
        if target.hub ~= hub or hub._rq_parked_for_reader or rqReaderDocumentIsOpen() then return end

        local baseline_ok, baseline_changed = pcall(target.ensureReaderPassportImportBaseline, target)
        baseline_changed = baseline_ok and baseline_changed == true
        if baseline_changed then
            rqInvalidateReaderPassportStatusCache(target)
            if target.hub == hub and type(hub.refresh) == "function" then
                pcall(hub.refresh, hub, "ui")
            end
        end
        -- Hub:refresh has now rebuilt the full cache while Home is visible.
        -- Reconcile all award types here (including book-completion metrics),
        -- never inside ReaderReady or on a timer that can collide with an open.
        target._rq_defer_heavy_passport_metrics = nil
        target._rq_reader_passport_awards_pending = nil
        pcall(target.checkReaderPassportAwards, target)
        if target.dirty then pcall(target.save, target) end
    end
    UIManager:scheduleIn(math.max(0.25, tonumber(delay) or 0.85), self._rq_reader_passport_maintenance_timer)
    return true
end

function ReadQuest:adoptParkedHub(hub)
    if type(hub) ~= "table" or not hub._rq_parked_for_reader then return false end
    local previous_plugin = hub.plugin
    if previous_plugin and previous_plugin ~= self and previous_plugin._rq_bc_cover_cache then
        -- Keep already-scaled native cover buffers across the ReaderUI plugin
        -- instance boundary. Progress/metadata caches are intentionally rebuilt.
        self._rq_bc_cover_cache = previous_plugin._rq_bc_cover_cache
    end
    hub.plugin = self
    hub._rq_parked_for_reader = nil
    self.hub = hub
    self._rq_doc_progress_cache = {}
    rqInvalidateReaderPassportStatusCache(self)
    self._rq_defer_heavy_passport_metrics = nil
    if UIManager._readquest_parked_hub == hub then UIManager._readquest_parked_hub = nil end
    if type(hub.resumeAfterReader) == "function" then
        pcall(hub.resumeAfterReader, hub)
    end
    hub.on_close = function()
        if self.hub == hub then self.hub = nil end
        if UIManager._readquest_parked_hub == hub then UIManager._readquest_parked_hub = nil end
        self:save()
        if self._rq_suppress_home_prompt_on_close then
            self._rq_suppress_home_prompt_on_close = nil
        elseif self.state and self.state.cfg and self.state.cfg.start_with_home then
            self:scheduleHomePromptCheck(0.8)
        end
        -- The native FileManager is only exposed after ReadQuest Home closes.
        UIManager:nextTick(rqMaterializeLazyFileManagerListing)
    end
    rqPromoteWidgetToTop(hub)
    -- First paint the retained scene immediately. Refresh the selected book's
    -- progress/metadata after the user has already returned Home.
    local refresh_target = self
    UIManager:scheduleIn(0.55, function()
        if refresh_target.hub == hub and not hub._rq_parked_for_reader then
            local shown = false
            if type(UIManager.isWidgetShown) == "function" then
                local ok, value = pcall(UIManager.isWidgetShown, UIManager, hub)
                shown = ok and value == true
            end
            if shown then
                pcall(hub.refresh, hub, "ui")
                self:scheduleReaderPassportHomeMaintenance(hub, 0.35)
            end
        end
    end)
    return true
end

function ReadQuest:openHub(screen)
    local parked_hub = UIManager._readquest_parked_hub
    if parked_hub and parked_hub._rq_parked_for_reader then
        if self:adoptParkedHub(parked_hub) then return end
    end
    if self.hub then return end
    if not self:isReadQuestUIEnabled() and (screen == nil or screen == "book_collection") then
        screen = "home"
    end
    if not (self.ui and self.ui.document) then
        markReadQuestHomeOpened()
        self._readquest_startup_home_opened = true
    end
    -- Re-read KOReader sidecar progress whenever the collection is opened.
    -- The cache is deliberately memory-only; this never writes to book metadata.
    self._rq_doc_progress_cache = {}
    self:hideToast()
    if not self.ui.document then self:load() end
    local ok, hub = pcall(function()
        return UI.Hub:new{ plugin = self, screen = screen or "book_collection" }
    end)
    if not ok or not hub then
        self:notify(self:t("ui_error", tostring(hub)), 4)
        return
    end
    self.hub = hub
    hub.on_close = function()
        self.hub = nil
        self:save()
        -- An explicit X after disabling ReadQuest UX must reveal the existing
        -- KOReader screen without scheduling another ReadQuest home overlay.
        if self._rq_suppress_home_prompt_on_close then
            self._rq_suppress_home_prompt_on_close = nil
        elseif self.state and self.state.cfg and self.state.cfg.start_with_home then
            self:scheduleHomePromptCheck(0.8)
        end
    end
    UIManager:show(hub, "flashui")
    self:scheduleReaderPassportHomeMaintenance(hub, 0.9)
    -- On the first 3.0.0 dashboard visit, grant any set already completed
    -- with legacy inventory. Reward flags make this reconciliation one-shot.
    self:reconcileCollections()
end

-- --- ngày & chuỗi ------------------------------------------------------
function ReadQuest:rollDay()
    local st = self.state
    local d = Core.today_str()
    if st.today.date ~= d then
        st.today = { date = d, pages = 0, done = false }
        self.dirty = true
    end
end

function ReadQuest:effectiveStreak()
    local st = self.state
    if st.last_goal_date == Core.today_str() or st.last_goal_date == Core.yesterday_str() then
        return st.streak
    end
    return 0
end


-- Weekly challenge enrollment. Older 2.9.0 builds tracked weekly progress
-- automatically, before the explicit Accept/Skip invitation existed. Those
-- Return Reader-only daily activity after the Reader Passport reset baseline.
-- This deliberately reuses the same filtered day map as the Reader profile and
-- never reads/writes KOReader Statistics directly from the weekly challenge code.
function ReadQuest:getReaderWeeklyState()
    local days = {}
    if UI and UI.Hub and type(UI.Hub.readerPassportDayMap) == "function" then
        local helper = setmetatable({ plugin = self }, { __index = UI.Hub })
        local ok, filtered_days = pcall(helper.readerPassportDayMap, helper)
        if ok and type(filtered_days) == "table" then days = filtered_days end
    end
    -- Reader challenges use page targets rather than Gamer EXP. Re-evaluate
    -- each post-reset day against the user's current daily page goal so imported
    -- KOReader Statistics can count toward the two-day goal objective too.
    local daily_goal = math.max(1, tonumber(self.state and self.state.cfg and self.state.cfg.goal) or 20)
    for _, day in pairs(days) do
        if type(day) == "table" then
            local goal = math.max(1, tonumber(day.goal) or daily_goal)
            day.goal = goal
            day.goal_done = day.goal_done == true or (tonumber(day.pages) or 0) >= goal
        end
    end
    return { days = days, bosses = {}, ach = {}, cfg = self.state and self.state.cfg or {} }
end

-- legacy records must NOT be interpreted as a user decision: doing so silently
-- suppresses the first invitation after upgrading. The one-time schema-2
-- migration re-opens an accepted legacy record as pending, while preserving all
-- claimed/reward flags so accepting again cannot grant duplicate rewards.
function ReadQuest:ensureWeeklyRecord(week_key)
    local weekly = self.state.weekly
    if type(weekly) ~= "table" then weekly = {}; self.state.weekly = weekly end
    if type(weekly.weeks) ~= "table" then weekly.weeks = {} end
    local record = weekly.weeks[week_key]
    if type(record) ~= "table" then
        record = { reader_claimed = {} }
        weekly.weeks[week_key] = record
        self.dirty = true
    end
    if record.reader_enrollment ~= "accepted" and record.reader_enrollment ~= "skipped"
        and record.reader_enrollment ~= "pending" then
        if record.reader_challenge_completed_at then
            record.reader_enrollment = "accepted"
        else
            record.reader_enrollment = nil
        end
        self.dirty = true
    end
    if type(record.reader_claimed) ~= "table" then
        record.reader_claimed = {}
        self.dirty = true
    end
    return record
end


function ReadQuest:isHomeContext()
    -- Home is an application state, not a specific FileManager path or widget.
    -- KOReader hosts plugins in a non-document UI (FileManager and compatible
    -- front ends) as well as in ReaderUI. A live host without an open document
    -- is the safe place for the weekly invitation; any visible launcher/home
    -- layer may sit above it. Do not require file_chooser, FileManager identity,
    -- or a particular UIManager stack shape.
    local ui = self.ui
    if not ui or ui.tearing_down then return false end
    if ui.document ~= nil then return false end
    return true
end

function ReadQuest:scheduleHomePromptCheck(delay, attempt)
    if self._weekly_home_check_timer then
        UIManager:unschedule(self._weekly_home_check_timer)
    end
    attempt = tonumber(attempt) or 0
    self._weekly_home_check_timer = function()
        self._weekly_home_check_timer = nil
        if self.weekly_prompt or self.hub then return end
        if self:isReadQuestUIEnabled() and self.state and self.state.cfg and self.state.cfg.start_with_home
            and not self._readquest_startup_home_opened and attempt < 60 then
            self:scheduleHomePromptCheck(1, attempt + 1)
            return
        end
        if not self:isHomeContext() then
            -- During startup the host may still be mounting its home widgets.
            -- Retry while this is a live non-document host; stop as soon as a
            -- document is opened or the host begins tearing down.
            local ui = self.ui
            local home_candidate = ui ~= nil and ui.document == nil and not ui.tearing_down
            if home_candidate and attempt < 60 then
                self:scheduleHomePromptCheck(1, attempt + 1)
            end
            return
        end
        self:maybePromptWeeklyQuest()
    end
    UIManager:scheduleIn(math.max(0.1, tonumber(delay) or 0.8), self._weekly_home_check_timer)
end

function ReadQuest:scheduleWeeklyPromptForHubHome(delay)
    if self._weekly_hub_home_prompt_timer then
        UIManager:unschedule(self._weekly_hub_home_prompt_timer)
        self._weekly_hub_home_prompt_timer = nil
    end
    local timer = function()
        self._weekly_hub_home_prompt_timer = nil
        local hub = self.hub
        if not hub or (hub.screen ~= "home" and hub.screen ~= "book_collection") or not self:isHomeContext() then return end
        self:maybePromptWeeklyQuest(true)
    end
    self._weekly_hub_home_prompt_timer = timer
    UIManager:scheduleIn(math.max(0.1, tonumber(delay) or 0.7), timer)
end

function ReadQuest:scheduleWeeklyPromptCheck()
    if self._weekly_boundary_timer then UIManager:unschedule(self._weekly_boundary_timer) end
    local week = Core.weekInfo()
    local y, m, d = week.start_date:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not y then return end
    local next_monday = os.time({
        year = tonumber(y), month = tonumber(m), day = tonumber(d) + 7,
        hour = 0, min = 1, sec = 0,
    })
    local delay = math.max(60, next_monday - os.time())
    self._weekly_boundary_timer = function()
        self._weekly_boundary_timer = nil
        self:maybePromptWeeklyQuest()
        self:scheduleWeeklyPromptCheck()
    end
    UIManager:scheduleIn(delay, self._weekly_boundary_timer)
end


function ReadQuest:markWeeklyRecapSeen(week_key, reader_mode)
    local weekly = self.state.weekly
    if type(weekly) ~= "table" then weekly = {}; self.state.weekly = weekly end
    local field = reader_mode and "reader_recap_seen" or "recap_seen"
    if type(weekly[field]) ~= "table" then weekly[field] = {} end
    weekly[field][week_key] = true
    self.dirty = true
    self:save()
end

function ReadQuest:finishWeeklyRecap(week_key, reader_mode)
    UIManager._readquest_weekly_popup_active = nil
    self:markWeeklyRecapSeen(week_key, reader_mode == true)
    self.weekly_recap = nil
    self._weekly_recap_week_key = nil
    -- The current week's invitation is deliberately queued after the report.
    -- When the report was opened over the ReadQuest Home dashboard, keep the
    -- follow-up invitation on that same surface instead of waiting for KOReader
    -- FileManager to be exposed underneath it.
    UIManager:scheduleIn(0.45, function()
        local allow_hub_home = self.hub and (self.hub.screen == "home" or self.hub.screen == "book_collection")
        if self:isHomeContext() and (not self.hub or allow_hub_home) then
            self:maybePromptWeeklyQuest(allow_hub_home)
        else
            self:scheduleHomePromptCheck(0.8)
        end
    end)
end

function ReadQuest:showWeeklyRecap(week, report)
    if self.weekly_recap or not self:isHomeContext() or UIManager._readquest_weekly_popup_active then return false end
    local ok, recap = pcall(function()
        return UI.WeeklyRecap:new{
            plugin = self,
            week = week,
            report = report,
            on_close = function()
                self:finishWeeklyRecap(week.key, report and report.reader_mode == true)
            end,
        }
    end)
    if not ok or not recap then
        local status_key = "weekly_report_" .. tostring(report.status)
        local lines = {
            self:t("weekly_report_title"),
            Core.shortDate(week.start_date) .. " – " .. Core.shortDate(week.end_date),
            self:t(status_key),
            self:t("weekly_report_pages") .. ": " .. Core.fmtNum(report.pages),
            self:t("weekly_report_time") .. ": " .. Core.fmtTime(report.seconds, self:lang()),
            self:t("weekly_report_books") .. ": " .. Core.fmtNum(report.books_count),
        }
        if not report.reader_mode then
            lines[#lines + 1] = self:t("weekly_report_reward_exp") .. ": " .. Core.fmtNum(report.reward_exp)
        end
        UIManager._readquest_weekly_popup_active = true
        self:notify(table.concat(lines, "\n"), 14)
        self:markWeeklyRecapSeen(week.key, report and report.reader_mode == true)
        UIManager:scheduleIn(14.5, function()
            UIManager._readquest_weekly_popup_active = nil
            self:maybePromptWeeklyQuest(self.hub and (self.hub.screen == "home" or self.hub.screen == "book_collection"))
        end)
        return true
    end
    self.weekly_recap = recap
    self._weekly_recap_week_key = week.key
    UIManager._readquest_weekly_popup_active = true
    UIManager:show(recap, "flashui", recap.dimen)
    return true
end

function ReadQuest:maybeShowPreviousWeeklyRecap(current_week, allow_hub_home)
    if self.weekly_recap or self._weekly_recap_scheduled then return true end
    current_week = current_week or Core.weekInfo()
    local previous_start = Core.addDateDays(current_week.start_date, -7)
    local previous_week = {
        key = previous_start,
        start_date = previous_start,
        end_date = Core.addDateDays(previous_start, 6),
    }
    local weekly = self.state.weekly or {}
    local reader_mode = self:isReaderPassportMode()
    local seen_field = reader_mode and "reader_recap_seen" or "recap_seen"
    if type(weekly[seen_field]) ~= "table" then weekly[seen_field] = {}; self.dirty = true end
    if weekly[seen_field][previous_week.key] then return false end

    local record = weekly.weeks and weekly.weeks[previous_week.key] or nil
    local report_state = reader_mode and self:getReaderWeeklyState() or self.state
    local report = Core.computeWeeklyReport(report_state, previous_week, record, { reader_mode = reader_mode })
    -- A week with a Reader-specific invitation/decision always gets a report,
    -- even if no pages were read. A Gamer-only record must not create an empty
    -- Reader recap or suppress the fresh Reader invitation after a reset.
    if reader_mode then
        local reader_decision = record and (record.reader_enrollment == "accepted"
            or record.reader_enrollment == "skipped")
        if not reader_decision then return false end
    elseif not record and not report.has_activity then
        return false
    end

    self._weekly_recap_scheduled = true
    local function tryShow(attempt)
        if not self._weekly_recap_scheduled then return end
        local hub_home = allow_hub_home and self.hub and (self.hub.screen == "home" or self.hub.screen == "book_collection")
        if (self.hub and not hub_home) or self.weekly_recap then
            self._weekly_recap_scheduled = nil
            return
        end
        if not self:isHomeContext() then
            if attempt < 60 then
                self._weekly_recap_timer = function() tryShow(attempt + 1) end
                UIManager:scheduleIn(1, self._weekly_recap_timer)
            else
                self._weekly_recap_scheduled = nil
                self._weekly_recap_timer = nil
            end
            return
        end
        self._weekly_recap_scheduled = nil
        self._weekly_recap_timer = nil
        self:showWeeklyRecap(previous_week, report)
    end
    self._weekly_recap_timer = function() tryShow(0) end
    UIManager:scheduleIn(0.8, self._weekly_recap_timer)
    return true
end

function ReadQuest:maybePromptWeeklyQuest(allow_hub_home)
    local reset_prompt_until = tonumber(self._rq_reset_weekly_prompt_until) or 0
    if reset_prompt_until > os.time() then
        -- Keep exactly one retry pending; the reset target Home gets time to
        -- finish switching (ReadQuest UX, ZenOS, Bookshelf, or KOReader Home).
        if not self._rq_reset_weekly_prompt_retry then
            local delay = math.max(1, reset_prompt_until - os.time() + 0.5)
            self._rq_reset_weekly_prompt_retry = function()
                self._rq_reset_weekly_prompt_retry = nil
                self._rq_reset_weekly_prompt_until = nil
                local hub_home = self.hub and (self.hub.screen == "home" or self.hub.screen == "book_collection")
                if self:isHomeContext() and (not self.hub or hub_home) then
                    self:maybePromptWeeklyQuest(hub_home)
                else
                    self:scheduleHomePromptCheck(0.8)
                end
            end
            UIManager:scheduleIn(delay, self._rq_reset_weekly_prompt_retry)
        end
        return
    end
    self._rq_reset_weekly_prompt_until = nil
    local hub_home = allow_hub_home and self.hub and (self.hub.screen == "home" or self.hub.screen == "book_collection")
    if not self:isHomeContext() or (self.hub and not hub_home) or self.weekly_prompt or self.weekly_recap
        or UIManager._readquest_weekly_popup_active
        or self._weekly_prompt_scheduled or self._weekly_recap_scheduled then return end
    local week = Core.weekInfo()
    local record = self:ensureWeeklyRecord(week.key)
    local reader_mode = self:isReaderPassportMode()
    if reader_mode and record.reader_enrollment == nil then
        -- The current week gets its own first Reader invitation. Older weeks
        -- without a Reader decision remain inert and cannot create fake recaps.
        record.reader_enrollment = "pending"
        self.dirty = true
    end
    local enrollment = reader_mode and record.reader_enrollment or record.enrollment
    local recap_seen = self.state.weekly[reader_mode and "reader_recap_seen" or "recap_seen"] or {}
    if reader_mode and enrollment == "accepted" and record.reader_challenge_completed_at and not recap_seen[week.key] then
        local report = Core.computeWeeklyReport(self:getReaderWeeklyState(), week, record, { reader_mode = true })
        if self:showWeeklyRecap(week, report) then return end
    end
    -- Always present the completed week's report before inviting the user to
    -- accept or skip the new week's challenge.
    if self:maybeShowPreviousWeeklyRecap(week, hub_home) then return end
    if enrollment ~= "pending" then
        if self.dirty then self:save() end
        return
    end
    self._weekly_prompt_scheduled = true
    local function tryShow(attempt)
        if not self._weekly_prompt_scheduled then return end
        local current_hub_home = allow_hub_home and self.hub and (self.hub.screen == "home" or self.hub.screen == "book_collection")
        if self.hub and not current_hub_home then
            self._weekly_prompt_scheduled = nil
            return
        end
        -- Other home/launcher widgets may sit above the KOReader host. The
        -- invitation is intentionally independent from FileManager visibility;
        -- only an open document or a tearing-down host blocks it. Keep retrying
        -- while the host transitions into ReaderUI or is otherwise unavailable.
        if not self:isHomeContext() then
            if attempt < 60 then
                self._weekly_prompt_timer = function() tryShow(attempt + 1) end
                UIManager:scheduleIn(1, self._weekly_prompt_timer)
            else
                self._weekly_prompt_scheduled = nil
                self._weekly_prompt_timer = nil
            end
            return
        end
        self._weekly_prompt_scheduled = nil
        self._weekly_prompt_timer = nil
        self:showWeeklyQuestPrompt(week.key, allow_hub_home)
    end
    self._weekly_prompt_timer = function() tryShow(0) end
    UIManager:scheduleIn(0.9, self._weekly_prompt_timer)
end

function ReadQuest:showWeeklyQuestPrompt(week_key, allow_hub_home)
    local hub_home = allow_hub_home and self.hub and (self.hub.screen == "home" or self.hub.screen == "book_collection")
    if not self:isHomeContext() or (self.hub and not hub_home) or self.weekly_prompt
        or UIManager._readquest_weekly_popup_active then return end
    local week = Core.weekInfo()
    if week.key ~= week_key then
        week_key = week.key
        local current = self:ensureWeeklyRecord(week_key)
        local current_enrollment = self:isReaderPassportMode() and current.reader_enrollment or current.enrollment
        if current_enrollment ~= "pending" then return end
    end
    local record = self:ensureWeeklyRecord(week_key)
    local enrollment = self:isReaderPassportMode() and record.reader_enrollment or record.enrollment
    if enrollment ~= "pending" then return end
    local prompt
    local ok, result = pcall(function()
        return UI.WeeklyPrompt:new{
            plugin = self,
            week = week,
            on_choice = function(choice)
                self.weekly_prompt = nil
                UIManager._readquest_weekly_popup_active = nil
                if choice == "accept" then
                    self:acceptWeeklyChallenge(week_key)
                elseif choice == "skip" then
                    self:skipWeeklyChallenge(week_key)
                end
            end,
        }
    end)
    if not ok or not result then
        self.weekly_prompt = nil
        local reader_mode = self:isReaderPassportMode()
        local body = self:t(reader_mode and "weekly_reader_invite_body" or "weekly_invite_body")
        local lines = { self:t("weekly_invite_title"), body }
        if reader_mode then
            for _, description in ipairs(Core.readerWeeklyObjectiveDescriptions(self:lang(), self.state.cfg)) do
                lines[#lines + 1] = "• " .. description
            end
        else
            lines[#lines + 1] = self:t("weekly_invite_note")
        end
        UIManager._readquest_weekly_popup_active = true
        self:notify(table.concat(lines, "\n"), 8)
        UIManager:scheduleIn(8.5, function() UIManager._readquest_weekly_popup_active = nil end)
        return
    end
    prompt = result
    self.weekly_prompt = prompt
    UIManager:show(prompt, "flashui", prompt.dimen)
end

function ReadQuest:acceptWeeklyChallenge(week_key)
    local week = Core.weekInfo()
    if week_key ~= week.key then return false end
    local record = self:ensureWeeklyRecord(week.key)
    local reader_mode = self:isReaderPassportMode()
    local field = reader_mode and "reader_enrollment" or "enrollment"
    local accepted_at = reader_mode and "reader_accepted_at" or "accepted_at"
    local skipped_at = reader_mode and "reader_skipped_at" or "skipped_at"
    if record[field] == "skipped" then return false end
    if record[field] ~= "accepted" then
        record[field] = "accepted"
        record[accepted_at] = os.time()
        record[skipped_at] = nil
        if not reader_mode then
            record.decision_made = true
            record.legacy_auto_enrollment = nil
        end
        self.dirty = true
        self:save()
    end
    self:updateWeeklyQuests()
    self:save()
    return true
end

function ReadQuest:skipWeeklyChallenge(week_key)
    local week = Core.weekInfo()
    if week_key ~= week.key then return false end
    local record = self:ensureWeeklyRecord(week.key)
    local reader_mode = self:isReaderPassportMode()
    local field = reader_mode and "reader_enrollment" or "enrollment"
    local accepted_at = reader_mode and "reader_accepted_at" or "accepted_at"
    local skipped_at = reader_mode and "reader_skipped_at" or "skipped_at"
    if record[field] == "accepted" then return false end
    if record[field] ~= "skipped" then
        record[field] = "skipped"
        record[skipped_at] = os.time()
        record[accepted_at] = nil
        if not reader_mode then record.decision_made = true end
        self.dirty = true
        self:save()
    end
    return true
end

function ReadQuest:scheduleStartupHome(delay, attempt)
    if self._readquest_startup_home_timer then
        UIManager:unschedule(self._readquest_startup_home_timer)
    end
    attempt = tonumber(attempt) or 0
    self._readquest_startup_home_timer = function()
        self._readquest_startup_home_timer = nil
        if not self:isReadQuestUIEnabled() or not (self.state and self.state.cfg and self.state.cfg.start_with_home) then return end
        if READQUEST_STARTUP_HOME_OPENED or UIManager._readquest_startup_home_opened
            or self._readquest_startup_home_opened or self.hub then return end
        if not self:isHomeContext() then
            local ui = self.ui
            if ui and ui.document == nil and not ui.tearing_down and attempt < 45 then
                self:scheduleStartupHome(0.25, attempt + 1)
            end
            return
        end
        -- Open once per KOReader process, on the non-document home surface.
        -- The underlying FileManager remains alive, so native menus and plugins
        -- are still available when ReadQuest is closed.
        self:openHub("book_collection")
        if self.hub then
            markReadQuestHomeOpened()
            self._readquest_startup_home_opened = true
        elseif attempt < 45 then
            -- A transient UI construction failure must not permanently skip Home.
            self:scheduleStartupHome(0.25, attempt + 1)
        end
    end
    UIManager:scheduleIn(math.max(0.1, tonumber(delay) or 1.0), self._readquest_startup_home_timer)
end

function ReadQuest:onShow()
    if self.ui and not self.ui.document then
        UIManager._readquest_suppress_next_open_notice = nil
        UIManager._readquest_skip_open_forced_repaint = nil
        UIManager._readquest_open_requested_at = nil
    end
    self:restoreLegacyReaderSleepSettings()
    -- ReaderUI and FileManager use separate plugin instances. Consume this
    -- process-wide request in the non-document host so the user lands directly
    -- on ReadQuest instead of seeing the FileManager browser in between.
    if UIManager._readquest_open_home_once and self.ui and not self.ui.document then
        UIManager._readquest_open_home_once = nil
        markReadQuestHomeOpened()
        self._readquest_startup_home_opened = true
        self:openHub("book_collection")
        return
    end
    self:scheduleStartupHome(0.15)
    self:scheduleHomePromptCheck(0.8)
end

function ReadQuest:onPathChanged()
    -- FileManager has finished changing its current path; present the dashboard
    -- only on the first startup visit, never on every folder navigation.
    self:scheduleStartupHome(0.20)
    self:scheduleHomePromptCheck(1.0)
end

function ReadQuest:onShowingReader(is_open_event)
    if is_open_event ~= false then
        local dispatch_started = tonumber(UIManager._readquest_open_requested_at)
        if dispatch_started then
            UIManager._readquest_open_requested_at = nil
            local dispatch_elapsed = math.max(0, os.clock() - dispatch_started)
            pcall(logger.info, string.format("ReadQuest: ReaderUI dispatch setup %.0fms", dispatch_elapsed * 1000))
        end
        local notice_ok, notice_installed = pcall(rqInstallNativeOpeningNoticeSuppression)
        if not notice_ok or not notice_installed then
            pcall(logger.warn, "ReadQuest: could not re-install native open notice suppression", tostring(notice_installed))
        end
        -- KOReader broadcasts ShowingReader immediately before it calls
        -- showReaderCoroutine(). Suppress exactly its following zero-timeout
        -- opening notice and the matching full repaint.
        UIManager._readquest_suppress_next_open_notice = true
        UIManager._readquest_skip_open_forced_repaint = nil
        UIManager._readquest_open_started_at = os.clock()
    end
    if self._weekly_hub_home_prompt_timer then
        UIManager:unschedule(self._weekly_hub_home_prompt_timer)
        self._weekly_hub_home_prompt_timer = nil
    end
    -- Invalidate cached DocSettings when a book is opened so the next return to
    -- Book Collection can pick up the latest native KOReader reading position.
    self._rq_doc_progress_cache = {}
    -- Do not leave a home-screen invitation or weekly report over a newly opened book.
    if self._weekly_home_check_timer then
        UIManager:unschedule(self._weekly_home_check_timer)
        self._weekly_home_check_timer = nil
    end
    if self._weekly_prompt_timer then
        UIManager:unschedule(self._weekly_prompt_timer)
        self._weekly_prompt_timer = nil
    end
    self._weekly_prompt_scheduled = nil
    if self._weekly_recap_timer then
        UIManager:unschedule(self._weekly_recap_timer)
        self._weekly_recap_timer = nil
    end
    self._weekly_recap_scheduled = nil
    if self.weekly_recap then
        local recap = self.weekly_recap
        self.weekly_recap = nil
        pcall(function() UIManager:close(recap, "flashui", recap.dimen) end)
    end
    if self.weekly_prompt then
        local prompt = self.weekly_prompt
        self.weekly_prompt = nil
        pcall(function() UIManager:close(prompt, "flashui", prompt.dimen) end)
    end
end

function ReadQuest:onCloseWidget()
    if self._readquest_startup_home_timer then UIManager:unschedule(self._readquest_startup_home_timer) end
    self._readquest_startup_home_timer = nil
    if self._weekly_prompt_timer then UIManager:unschedule(self._weekly_prompt_timer) end
    if self._weekly_home_check_timer then UIManager:unschedule(self._weekly_home_check_timer) end
    if self._weekly_boundary_timer then UIManager:unschedule(self._weekly_boundary_timer) end
    if self._weekly_recap_timer then UIManager:unschedule(self._weekly_recap_timer) end
    self._weekly_recap_timer = nil
    self._weekly_recap_scheduled = nil
    self._weekly_prompt_timer = nil
    self._weekly_home_check_timer = nil
    self._weekly_boundary_timer = nil
    self._weekly_prompt_scheduled = nil
    self:onShowingReader(false)
    local parked_hub = UIManager._readquest_parked_hub
    if type(parked_hub) == "table" and parked_hub._rq_parked_for_reader then
        -- Opening a book from ReadQuest UX closes FileManager while its Home
        -- scene and shared state remain parked in memory. Flushing the entire
        -- settings/history file here delays ReaderUI; preserve the dirty marker
        -- and commit on Home return, suspend, or application shutdown instead.
        local shared = self._rq_state_store or UIManager._readquest_state_store
        if type(shared) == "table" and shared.path == SETTINGS_FILE then
            shared.settings = self.settings or shared.settings
            shared.state = self.state or shared.state
            shared.dirty = self.dirty == true or shared.dirty == true
            self._rq_state_store = shared
        end
        if self.dirty or (type(shared) == "table" and shared.dirty) then
            self.dirty = true
            UIManager._readquest_pending_state_save = true
        end
        return
    end
    local save_started = os.clock()
    self:save()
    local save_elapsed = os.clock() - save_started
    if save_elapsed >= 0.05 then
        pcall(logger.warn, string.format("ReadQuest: CloseWidget state save took %.0fms", save_elapsed * 1000))
    end
end

-- Automatically grant weekly rewards once each objective is reached, but only
-- after the user has explicitly accepted the current week's challenge.
-- Progress is derived from daily buckets, so no duplicate counters are maintained.
function ReadQuest:updateWeeklyQuests()
    local st = self.state
    if self:isReaderPassportMode() then
        if type(st.weekly) ~= "table" then st.weekly = { weeks = {} } end
        if type(st.weekly.weeks) ~= "table" then st.weekly.weeks = {} end
        local week = Core.weekInfo()
        local reader_state = self:getReaderWeeklyState()
        local progress = Core.computeWeeklyProgress(reader_state, week)
        local record = self:ensureWeeklyRecord(week.key)
        if record.reader_enrollment ~= "accepted" then
            if self.dirty then self:save() end
            return false
        end
        if type(record.reader_claimed) ~= "table" then record.reader_claimed = {} end
        local completed, core_complete, core_total = {}, 0, 0
        local reader_quests = Core.readerWeeklyQuests(st.cfg)
        for _, quest in ipairs(reader_quests) do
            if quest.core then
                core_total = core_total + 1
                local value = tonumber(progress[quest.metric]) or 0
                if value >= quest.target then
                    core_complete = core_complete + 1
                    if not record.reader_claimed[quest.id] then
                        record.reader_claimed[quest.id] = true
                        completed[#completed + 1] = quest
                    end
                end
            end
        end
        local challenge_completed = core_total > 0 and core_complete >= core_total
            and not record.reader_challenge_completed_at
        if challenge_completed then
            record.reader_challenge_completed_at = os.time()
            record.reader_report_pending = true
        end
        if #completed > 0 then
            local names = {}
            for _, quest in ipairs(completed) do names[#names + 1] = self:t(quest.title_key) end
            self:push({
                icon = challenge_completed and "trophy" or "calendar",
                title = challenge_completed and self:t("weekly_reader_all_complete") or self:t("weekly_reader_popup_title"),
                sub = table.concat(names, " • "),
                note = self:t("weekly_reader_objective_completed"),
                timeout = 9,
            })
            self:flushMessages()
        end
        self.dirty = true
        self:save()
        if challenge_completed and self:isHomeContext() then
            local allow_hub_home = self.hub and (self.hub.screen == "home" or self.hub.screen == "book_collection")
            UIManager:scheduleIn(1.0, function() self:maybePromptWeeklyQuest(allow_hub_home) end)
        end
        return #completed > 0 or challenge_completed
    end
    if type(st.weekly) ~= "table" then st.weekly = { weeks = {} } end
    if type(st.weekly.weeks) ~= "table" then st.weekly.weeks = {} end

    local week = Core.weekInfo()
    local progress = Core.computeWeeklyProgress(st, week)
    local record = st.weekly.weeks[week.key]
    local created_record = type(record) ~= "table"
    record = self:ensureWeeklyRecord(week.key)
    if record.enrollment ~= "accepted" then
        if created_record or self.dirty then self:save() end
        return false
    end

    local completed = {}
    local core_complete = 0
    local core_total = 0
    for _, quest in ipairs(Core.WEEKLY_QUESTS) do
        local value = tonumber(progress[quest.metric]) or 0
        if quest.core then
            core_total = core_total + 1
            if value >= quest.target then core_complete = core_complete + 1 end
            if value >= quest.target and not record.claimed[quest.id] then
                record.claimed[quest.id] = true
                completed[#completed + 1] = quest
            end
        end
    end

    local chest_awarded = false
    if core_total > 0 and core_complete >= core_total and not record.chest_claimed then
        record.chest_claimed = true
        chest_awarded = true
    end

    local loot_item
    if chest_awarded then
        loot_item = Core.rollLoot(0.85, self:lang())
        loot_item.from = self:t("weekly_source")
        loot_item.date = Core.today_str()
        loot_item.week_key = week.key
        record.chest_loot = {
            name = loot_item.name, idx = loot_item.idx, rarity = loot_item.rarity,
            date = loot_item.date, week_key = week.key,
        }
        st.loot[#st.loot + 1] = loot_item
    end

    local boss_awarded = false
    if progress.bosses >= 1 and not record.boss_claimed then
        record.boss_claimed = true
        boss_awarded = true
    end

    -- Keep the weekly ledger bounded even when the user never completes a quest.
    local week_keys = {}
    for key in pairs(st.weekly.weeks) do week_keys[#week_keys + 1] = key end
    table.sort(week_keys)
    for i = 1, math.max(0, #week_keys - 52) do
        st.weekly.weeks[week_keys[i]] = nil
    end

    if #completed == 0 and not chest_awarded and not boss_awarded then
        return false
    end

    self:withLevelCheck(function()
        for _, quest in ipairs(completed) do
            st.exp = st.exp + quest.reward
            Core.recordHistory(st, { exp = quest.reward })
        end
        if chest_awarded then
            st.exp = st.exp + Core.WEEKLY_CHEST_EXP
            Core.recordHistory(st, { exp = Core.WEEKLY_CHEST_EXP })
        end
        if boss_awarded then
            st.exp = st.exp + 150
            Core.recordHistory(st, { exp = 150 })
        end
        self:checkCollections()
        local names = {}
        for _, quest in ipairs(completed) do names[#names + 1] = self:t(quest.title_key) end
        if chest_awarded then names[#names + 1] = self:t("weekly_chest_title") end
        if boss_awarded then names[#names + 1] = self:t("weekly_q_boss_title") end
        local notes = {}
        for _, quest in ipairs(completed) do
            notes[#notes + 1] = self:t("weekly_reward_fmt", quest.reward)
        end
        if chest_awarded then
            notes[#notes + 1] = self:t("weekly_chest_reward", Core.WEEKLY_CHEST_EXP,
                I18N.rarityLabel(self:lang(), loot_item and loot_item.rarity or "common"))
        end
        if boss_awarded then notes[#notes + 1] = self:t("weekly_reward_fmt", 150) end
        self:push({
            icon = chest_awarded and "chest" or "calendar",
            icon2 = loot_item and Core.RARITY_ICON[loot_item.rarity] or nil,
            title = self:t("weekly_popup_title"),
            sub = table.concat(names, " • "),
            note = table.concat(notes, "\n"),
        })
    end)
    self.dirty = true
    self:save()

    return true
end

-- --- thông tin sách ----------------------------------------------------
function ReadQuest:totalPages()
    local doc = self.ui.document
    if not doc then return nil end
    local ok, n = pcall(function() return doc:getPageCount() end)
    if ok and type(n) == "number" and n > 0 then return n end
    return nil
end

function ReadQuest:curPage()
    if self.last_page then return self.last_page end
    local ui = self.ui
    if ui.paging and ui.paging.current_page then return ui.paging.current_page end
    if ui.rolling and ui.rolling.current_page then return ui.rolling.current_page end
    if ui.document then
        local ok, p = pcall(function() return ui.document:getCurrentPage() end)
        if ok and type(p) == "number" then return p end
    end
    return nil
end

function ReadQuest:bookTitle()
    local doc = self.ui.document
    local title
    local ok, props = pcall(function() return doc:getProps() end)
    if ok and type(props) == "table" then title = props.title end
    if (not title or title == "") and self.ui.doc_settings then
        local dp = self.ui.doc_settings:readSetting("doc_props")
        if type(dp) == "table" then title = dp.title end
    end
    if not title or title == "" then
        title = (doc.file or "?"):match("([^/]+)$") or "?"
        title = title:gsub("%.[^.]+$", "")
    end
    return title
end

function ReadQuest:currentBook(create)
    local doc = self.ui.document
    if not (doc and doc.file) then return nil end
    local books = self.state.bosses
    local b = books[doc.file]
    if not b and create then
        b = {
            title = self:bookTitle(), pages = 0, total_pages = self:totalPages() or 0,
            defeated = false, ms = 0, first = Core.today_str(),
        }
        books[doc.file] = b
        self.dirty = true
    elseif b then
        local total = self:totalPages()
        if total and (tonumber(b.total_pages) or 0) ~= total then
            b.total_pages = total
            self.dirty = true
        end
    end
    return b
end

function ReadQuest:bossInfo()
    if not self.ui.document then return nil end
    local total = self:totalPages() or 1
    local page = math.max(1, math.min(self:curPage() or 1, total))
    local book = self:currentBook(false)
    local title = book and book.title or self:bookTitle()
    local defeated = book and book.defeated or false
    return {
        title = title, total = total, page = page,
        credited = book and book.pages or 0,
        defeated = defeated, date = book and book.date,
        hp = defeated and 0 or math.max(0, 1 - page / total),
        need = Core.bossMinPages(total),
        variant = Core.bossVariant(title),
    }
end

-- --- thông báo nhỏ góc phải dưới (+EXP) ---------------------------------
function ReadQuest:showToast(main, detail)
    self:hideToast()
    local ok, t = pcall(function() return UI.Toast:new{ text = main, detail = detail } end)
    if not ok or not t then return end
    self._toast = t
    UIManager:show(t, "ui", t.dimen)
    local secs = tonumber(self.state.cfg.toast_secs) or 2
    self._toast_timer = function() self:hideToast() end
    UIManager:scheduleIn(secs, self._toast_timer)
end

function ReadQuest:hideToast()
    if self._toast_timer then
        UIManager:unschedule(self._toast_timer)
        self._toast_timer = nil
    end
    local t = self._toast
    if t then
        self._toast = nil
        pcall(function() UIManager:close(t, "partial", t.dimen) end)
    end
end

-- --- bảng chúc mừng ----------------------------------------------------
function ReadQuest:push(entry, front)
    if front then table.insert(self.pending, 1, entry) else table.insert(self.pending, entry) end
end

function ReadQuest:flushMessages()
    if #self.pending == 0 then return end
    for _, e in ipairs(self.pending) do table.insert(self.popq, e) end
    self.pending = {}
    UIManager:scheduleIn(0.7, function() self:nextPopup() end)
end

function ReadQuest:nextPopup()
    if self.popup or #self.popq == 0 then return end
    local e = table.remove(self.popq, 1)
    local ok, p = pcall(function() return UI.Popup:new{ entry = e, lang = self:lang() } end)
    if not ok or not p then
        self:notify(tostring(e.title) .. "\n" .. tostring(e.sub or "") .. "\n" .. tostring(e.note or ""), 5)
        UIManager:scheduleIn(0.5, function() self:nextPopup() end)
        return
    end
    self.popup = p
    p.on_close = function()
        self.popup = nil
        UIManager:scheduleIn(0.4, function() self:nextPopup() end)
    end
    p.timer = function() p:dismiss() end
    UIManager:show(p, "ui", p.dimen)
    UIManager:scheduleIn(e.timeout or 7, p.timer)
end

function ReadQuest:withLevelCheck(fn)
    local st = self.state
    if self:isReaderPassportMode() then
        local saved_exp = st.exp
        fn()
        -- Reader records pages and reading milestones only; no RPG progression
        -- or Gamer reward state exists in this edition.
        st.exp = saved_exp
        self.dirty = true
        return
    end
    local lang = self:lang()
    local exp0 = st.exp
    local lv0 = Core.levelInfo(exp0)
    fn()
    local d_exp = st.exp - exp0
    if d_exp > 0 and self.session then
        self.session.exp = (self.session.exp or 0) + d_exp
    end
    local exp_before_achievements = st.exp
    self:checkAchievements()
    local achievement_exp = st.exp - exp_before_achievements
    if achievement_exp > 0 then
        -- Achievement bonuses belong to the current month/year and session totals too.
        Core.recordHistory(st, { exp = achievement_exp })
        if self.session then self.session.exp = (self.session.exp or 0) + achievement_exp end
    end
    local lv1 = Core.levelInfo(st.exp)
    local old_skill_milestone = math.floor(lv0 / 5)
    local new_skill_milestone = math.floor(lv1 / 5)
    local gained_skill_points = math.max(0, new_skill_milestone - old_skill_milestone)
    if gained_skill_points > 0 then
        st.skill_points = (tonumber(st.skill_points) or 0) + gained_skill_points
        st.skill_points_earned = math.max(tonumber(st.skill_points_earned) or 0, new_skill_milestone)
        self:push({
            icon = "star", title = self:t("skill_point_gained_title"),
            sub = self:t("skill_point_gained_sub", gained_skill_points),
            note = self:t("skill_points_fmt", st.skill_points),
        }, true)
    end
    if lv1 > lv0 then
        local promoted = Core.titleIndex(lv1) ~= Core.titleIndex(lv0)
        self:push({
            icon = Core.titleIcon(lv1),
            title = self:t("pop_levelup", lv1),
            sub = Core.titleOf(lv1, lang),
            note = promoted and self:t("pop_promoted") or nil,
        }, true)
    end
    self.dirty = true
    self:refreshStatusBar()
    if #self.pending > 0 then
        self:save()
        self:flushMessages()
    end
end

function ReadQuest:checkAchievements()
    local st = self.state
    local lang = self:lang()
    for _ = 1, 4 do
        local changed = false
        for _, a in ipairs(Core.ACHIEVEMENTS) do
            if not st.ach[a.id] and a.test(st) then
                st.ach[a.id] = Core.today_str()
                st.last_ach_id = a.id
                st.exp = st.exp + Core.ACH_EXP
                local aname, adesc = I18N.achInfo(lang, a.id)
                self:push({
                    icon = a.icon, title = self:t("pop_ach"), sub = aname,
                    note = string.format("%s\n+%d EXP", adesc, Core.ACH_EXP),
                })
                changed = true
            end
        end
        if not changed then break end
    end
end

-- --- cốt lõi: tính EXP cho mỗi trang -----------------------------------
function ReadQuest:onPageUpdate(pageno)
    if not (self.ui and self.ui.document and type(pageno) == "number") then return end
    local now = os.time()
    local last_page, last_time = self.last_page, self.last_time
    local page_changed = last_page ~= pageno
    local credited = false

    if not last_page or not last_time then
        self.last_page, self.last_time = pageno, now
    elseif page_changed then
        local dt = now - last_time
        local step = pageno - last_page
        local cfg = self.state and self.state.cfg or {}
        if step >= 1 and step <= 2 and dt >= (tonumber(cfg.min_secs) or 0)
            and dt <= (tonumber(cfg.max_secs) or 3600) then
            self:creditPage(dt, pageno, now)
            credited = true
        end
        -- Start timing the new page only when its page number actually changes.
        -- Repeated PosUpdate events while scrolling within one page must not
        -- continually reset the dwell-time window.
        self.last_page, self.last_time = pageno, now
    end

    if self:isReaderPassportMode() and page_changed and not credited then
        self:refreshStatusBar()
    end
    self:maybeDefeatBoss(pageno)
end

-- Reflow/scroll readers report page transitions through PosUpdate rather than
-- PageUpdate. Route those transitions through the same guarded accounting path.
function ReadQuest:onPosUpdate(pos, pageno)
    local page = tonumber(pageno)
    if page and self.ui and self.ui.document then
        self:onPageUpdate(page)
    end
end

function ReadQuest:creditPage(dt, pageno, credited_at)
    local st = self.state
    local passport_mode = self:isReaderPassportMode()
    self:rollDay()
    local gain, milestone
    local daily_goal = math.max(1, tonumber(st.cfg and st.cfg.goal) or 20)
    local daily_goal_already_done = st.today.done == true or (tonumber(st.today.pages) or 0) >= daily_goal
    local daily_goal_completed_now = false
    local passport_page_total_after_credit = nil

    local function record_page_progress()
        if not passport_mode then
            local streak = self:effectiveStreak()
            local focus_rank = Core.skillRank(st, "scholar")
            local night_rank = Core.skillRank(st, "night_owl")
            local hour_now = tonumber(os.date("%H", tonumber(credited_at) or os.time())) or 12
            local night_bonus = (hour_now < 7) and (0.03 * night_rank) or 0
            gain = math.floor(Core.BASE_EXP * (1 + 0.05 * math.min(streak, 10)
                + 0.02 * focus_rank + night_bonus) + 0.5)
            st.exp = st.exp + gain
        else
            gain = 0
        end

        st.pages = st.pages + 1
        st.seconds = st.seconds + dt
        st.today.pages = st.today.pages + 1
        if not self.session then self:resetSession() end
        self.session.pages = self.session.pages + 1
        self.session.seconds = self.session.seconds + dt

        -- Do not create/advance RPG boss records while using Reader Passport.
        local book = not passport_mode and self:currentBook(true) or nil
        local bkey = self.ui and self.ui.document and self.ui.document.file or nil
        local btitle = book and book.title or (self.ui and self.ui.document and self:bookTitle() or nil)
        if bkey then self:updateReadingPlanProgress(bkey, pageno, self:totalPages()) end
        local timestamp = tonumber(credited_at) or os.time()
        if not self.session.started_at then
            self.session.started_at = timestamp - dt
            self.session.start_page = pageno
        end
        self.session.ended_at = timestamp
        self.session.end_page = pageno
        self.session.book_key = bkey or self.session.book_key
        self.session.book_title = btitle or self.session.book_title
        local recorded_goal = tonumber(st.cfg.goal) or 0
        Core.recordHistory(st, {
            pages = 1,
            seconds = dt,
            exp = gain or 0,
            book_key = bkey,
            book_title = btitle,
            book_format = rqBookFileExtension(bkey),
            goal = recorded_goal,
        })
        if passport_mode and st.today.pages >= daily_goal then
            local today_bucket = st.days and st.days[Core.today_str()]
            if type(today_bucket) == "table" then
                today_bucket.goal_done = true
                today_bucket.goal = daily_goal
            end
            st.today.done = true
            if not daily_goal_already_done then
                local reading_seconds = tonumber(today_bucket and today_bucket.seconds)
                    or tonumber(self.session and self.session.seconds) or dt
                self:push({
                    icon = "trophy",
                    title = self:t("reader_daily_goal_title"),
                    sub = self:t("reader_daily_goal_sub", daily_goal),
                    note = self:t("reader_daily_goal_note", Core.fmtTime(reading_seconds, self:lang())),
                    timeout = 9,
                })
                daily_goal_completed_now = true
            end
        end

        local hour = tonumber(os.date("%H")) or 12
        if hour < 5 then
            st.night_pages = st.night_pages + 1
        elseif hour < 7 then
            st.dawn_pages = st.dawn_pages + 1
        end

        if book then
            book.pages = book.pages + 1
            milestone = self:bossMilestone(book, pageno)
        end

        if not passport_mode and not st.today.done and st.today.pages >= st.cfg.goal then
            self:completeDaily()
        end
    end

    if passport_mode then
        record_page_progress()
        local page_date = Core.today_str()
        st.reader_daily_pages_since_reset = type(st.reader_daily_pages_since_reset) == "table"
            and st.reader_daily_pages_since_reset or {}
        local current_book_path = self.ui and self.ui.document and self.ui.document.file or nil
        local passport_tracks_current_page = self:isReaderPassportSourceEnabled(current_book_path)
        if passport_tracks_current_page then
            st.reader_daily_pages_since_reset[page_date] = (tonumber(st.reader_daily_pages_since_reset[page_date]) or 0) + 1
        end
        self.dirty = true
        local status_cache = self._rq_reader_passport_status_cache
        local cache_is_current = type(status_cache) == "table" and status_cache.lang == self:lang()
        if passport_tracks_current_page and UI and UI.Hub
            and type(UI.Hub.bumpReaderPageStatus) == "function" then
            local bump_ok, bumped = pcall(UI.Hub.bumpReaderPageStatus, self, cache_is_current and 1 or 0)
            if bump_ok and type(bumped) == "table" then
                passport_page_total_after_credit = tonumber(bumped.page_current)
            end
        elseif not passport_tracks_current_page then
            passport_page_total_after_credit = tonumber(status_cache and status_cache.page_current)
        else
            rqInvalidateReaderPassportStatusCache(self)
        end
        if not passport_page_total_after_credit then
            local current_cache = self._rq_reader_passport_status_cache
            passport_page_total_after_credit = tonumber(current_cache and current_cache.page_current)
        end
        self:refreshStatusBar()
        self:updateWeeklyQuests()
        -- Beginner page awards use 10/50/100/300 page checkpoints. Check against
        -- the Reader Passport total (not the all-time legacy counter) so Reset
        -- does not shift the unlock boundaries.
        if daily_goal_completed_now or (passport_tracks_current_page and passport_page_total_after_credit
            and passport_page_total_after_credit > 0 and passport_page_total_after_credit % 10 == 0) then
            self:checkReaderPassportAwards()
        end
    else
        self:withLevelCheck(record_page_progress)
        self:updateWeeklyQuests()
    end

    if st.cfg.toast and not daily_goal_completed_now then
        if passport_mode then
            local detail
            if st.cfg.toast_detail then
                local today_pages = tonumber(st.today and st.today.pages) or 0
                local goal = math.max(1, tonumber(st.cfg.goal) or 20)
                detail = self:lang() == "vi"
                    and ("Hôm nay: " .. tostring(today_pages) .. "/" .. tostring(goal) .. " trang")
                    or ("Today: " .. tostring(today_pages) .. "/" .. tostring(goal) .. " pages")
            end
            self:showToast("+1 " .. self:t("unit_page"), detail)
        elseif gain then
            local lv, rem, need = Core.levelInfo(st.exp)
            local detail
            if st.cfg.toast_detail then
                detail = self:t("toast_detail_fmt", lv, math.floor(rem / need * 100))
            end
            if milestone then
                detail = (detail and (detail .. "  •  ") or "") .. milestone
            end
            self:showToast("+" .. gain .. " EXP", detail)
        end
    end
    if daily_goal_completed_now or #self.pending > 0 then
        self.dirty = true
        self:save()
        if #self.pending > 0 then self:flushMessages() end
    elseif st.pages % 10 == 0 then
        self:save()
    end
end

function ReadQuest:completeDaily()
    if self:isReaderPassportMode() then return false end
    local st = self.state
    local d, y = Core.today_str(), Core.yesterday_str()
    st.today.done = true
    if st.last_goal_date == y then
        st.streak = st.streak + 1
    elseif st.last_goal_date ~= d then
        st.streak = 1
    end
    st.last_goal_date = d
    st.best_streak = math.max(st.best_streak, st.streak)
    local bonus = 100 + 10 * math.min(st.streak, 30)
    st.exp = st.exp + bonus
    Core.recordHistory(st, {
        pages = 0, seconds = 0, exp = bonus,
        goal = st.cfg.goal, goal_done = true,
    })
    self:push({
        icon = "flame", title = self:t("pop_daily"),
        sub = self:t("streak_fmt", st.streak),
        note = self:t("pop_daily_note", st.today.pages, bonus),
    })
end

-- --- boss --------------------------------------------------------------
function ReadQuest:bossMilestone(book, pageno)
    if book.defeated then return nil end
    local total = self:totalPages()
    if not total then return nil end
    local pct = pageno / total
    local hit
    for _, m in ipairs(Core.MILESTONES) do
        if pct >= m and (book.ms or 0) < m then hit = m end
    end
    if hit then
        book.ms = hit
        return self:t("boss_hp_toast", math.floor((1 - hit) * 100 + 0.5))
    end
    return nil
end

function ReadQuest:maybeDefeatBoss(pageno)
    if self:isReaderPassportMode() then return false end
    local book = self:currentBook(false)
    if not book or book.defeated then return end
    local total = self:totalPages()
    if not total then return end
    if pageno / total >= Core.BOSS_END_RATIO and book.pages >= Core.bossMinPages(total) then
        self:withLevelCheck(function() self:checkBoss(pageno, false) end)
        self:updateWeeklyQuests()
    end
end

function ReadQuest:checkBoss(pageno, force)
    if self:isReaderPassportMode() then return false end
    local book = self:currentBook(false)
    if not book or book.defeated then return false end
    local total = self:totalPages() or 1
    if book.pages < Core.bossMinPages(total) then return false end
    if not force then
        if not pageno or pageno / total < Core.BOSS_END_RATIO then return false end
    end

    local st = self.state
    local lang = self:lang()
    book.defeated = true
    book.date = Core.today_str()
    local active_file = self.ui and self.ui.document and self.ui.document.file
    if active_file then self:completeReadingPlan(active_file) end
    book.defeated_at = os.time()
    book.total_pages = total
    st.defeated = st.defeated + 1

    local bonus = 200 + book.pages * 5
    st.exp = st.exp + bonus
    Core.recordHistory(st, {
        pages = 0,
        seconds = 0,
        exp = bonus,
        book_key = self.ui and self.ui.document and self.ui.document.file or book.title,
        book_title = book.title,
    })
    local explorer_bonus = 0.06 * Core.skillRank(st, "explorer")
    local item = Core.rollLoot(book.pages / total, lang, explorer_bonus)
    item.from = book.title
    item.from_key = self.ui and self.ui.document and self.ui.document.file or nil
    item.date = Core.today_str()
    table.insert(st.loot, item)
    self:checkCollections()

    self:push({
        icon = "monster" .. Core.bossVariant(book.title),
        icon2 = Core.RARITY_ICON[item.rarity],
        title = self:t("pop_boss"),
        sub = Core.bossName(book.title, lang),
        note = self:t("pop_boss_note", bonus, I18N.rarityLabel(lang, item.rarity), item.name),
    })
    return true
end

return ReadQuest
