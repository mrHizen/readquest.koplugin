--[[--
Dữ liệu & hàm tiện ích cho ReadQuest (hỗ trợ đa ngôn ngữ & bản địa hóa văn hóa).
]]

local I18N = require("readquest_i18n")

local Core = {}

Core.VERSION = "3.6.11"
Core.BASE_EXP = 10
Core.ACH_EXP = 150
Core.BOSS_END_RATIO = 0.97
Core.MILESTONES = { 0.25, 0.5, 0.75, 0.9 }

Core.DEFAULT_CFG = {
    lang = "auto",      -- auto | vi | en | fr | ja | zh | ko
    min_secs = 10,
    max_secs = 600,
    goal = 20,
    toast = true,
    toast_detail = true,
    reader_award_notifications = true, -- Show Reader Passport milestone popups while reading.
    toast_secs = 2,
    status_bar = true,
    session_summary = true,
    start_with_home = true,
    readquest_ui = true,
    hardware_key_navigation = true, -- Use KOReader PgFwd/PgBack on ReadQuest screens when available.
    hide_book_grid_metadata = false,
    experience_mode = "reader_passport", -- ReadQuest is Reader-only
}

-- { cấp tối thiểu, biểu tượng }
Core.TITLES = {
    { 1, "rank1" }, { 5, "rank2" }, { 10, "rank3" }, { 15, "rank4" },
    { 25, "rank5" }, { 35, "rank6" }, { 45, "rank7" }, { 55, "rank8" },
}

Core.RARITY_ICON = { common = "rar_common", rare = "rar_rare", epic = "rar_epic", legend = "rar_legend" }


-- RPG expansion: skills, collectible titles and stable loot collection IDs.
Core.SKILL_DEFS = {
    { id = "scholar", title_key = "skill_scholar_title", desc_key = "skill_scholar_desc", icon = "book", max_rank = 3 },
    { id = "explorer", title_key = "skill_explorer_title", desc_key = "skill_explorer_desc", icon = "chest", max_rank = 3 },
    { id = "night_owl", title_key = "skill_night_title", desc_key = "skill_night_desc", icon = "ach_night", max_rank = 3 },
}

Core.CUSTOM_TITLES = {
    { id = "bookworm", name_key = "custom_title_bookworm", desc_key = "custom_title_bookworm_desc",
      test = function(st) return (tonumber(st.pages) or 0) >= 500 end },
    { id = "boss_slayer", name_key = "custom_title_boss_slayer", desc_key = "custom_title_boss_slayer_desc",
      test = function(st) return (tonumber(st.defeated) or 0) >= 5 end },
    { id = "night_reader", name_key = "custom_title_night_reader", desc_key = "custom_title_night_reader_desc",
      test = function(st) return (tonumber(st.night_pages) or 0) + (tonumber(st.dawn_pages) or 0) >= 60 end },
    { id = "collector", name_key = "custom_title_collector", desc_key = "custom_title_collector_desc",
      test = function(st) return #(st.loot or {}) >= 10 end },
    { id = "legend_keeper", name_key = "custom_title_legend_keeper", desc_key = "custom_title_legend_keeper_desc",
      test = function(st) return Core.countRarity(st, "legend") >= 1 end },
    { id = "weekly_champion", name_key = "custom_title_weekly_champion", desc_key = "custom_title_weekly_champion_desc",
      test = function(st)
          local n = 0
          for _, rec in pairs((st.weekly and st.weekly.weeks) or {}) do
              if type(rec) == "table" and rec.chest_claimed then n = n + 1 end
          end
          return n >= 4
      end },
}

Core.COLLECTION_SETS = {
    { id = "readers_kit", name_key = "collection_set_readers_kit", desc_key = "collection_desc_readers_kit",
      rarity = "common", items = { 1, 2, 3 }, reward = 100, icon = "book" },
    { id = "archivists_desk", name_key = "collection_set_archivists_desk", desc_key = "collection_desc_archivists_desk",
      rarity = "rare", items = { 1, 2, 3, 4, 5 }, reward = 160, icon = "book" },
    { id = "scholars_regalia", name_key = "collection_set_scholars_regalia", desc_key = "collection_desc_scholars_regalia",
      rarity = "epic", items = { 1, 2, 3, 4 }, reward = 240, icon = "trophy" },
    { id = "legendary_archive", name_key = "collection_set_legendary_archive", desc_key = "collection_desc_legendary_archive",
      rarity = "legend", items = { 1, 2, 3 }, reward = 400, icon = "chest" },
}



-- Weekly quests are calculated from the existing daily history buckets.
-- Monday is the first day of the week in every supported locale.
Core.WEEKLY_QUESTS = {
    { id = "pages", metric = "pages", target = 150, reward = 100, core = true,
      title_key = "weekly_q_pages_title", desc_key = "weekly_q_pages_desc", icon = "book" },
    { id = "days", metric = "days", target = 5, reward = 120, core = true,
      title_key = "weekly_q_days_title", desc_key = "weekly_q_days_desc", icon = "calendar" },
    { id = "books", metric = "books", target = 3, reward = 120, core = true,
      title_key = "weekly_q_books_title", desc_key = "weekly_q_books_desc", icon = "book" },
    { id = "daily_goals", metric = "daily_goals", target = 2, reward = 100, core = true,
      title_key = "weekly_q_goals_title", desc_key = "weekly_q_goals_desc", icon = "star" },
    { id = "boss", metric = "bosses", target = 1, reward = 150, core = false,
      title_key = "weekly_q_boss_title", desc_key = "weekly_q_boss_desc", icon = "skull" },
}
Core.WEEKLY_CHEST_EXP = 250

-- Reader Passport challenge targets share one source of truth across the
-- invitation, weekly-goal screen, progress checks and historical report.
-- The weekly page target follows the configured daily goal (7 days). The
-- minimum page time remains a qualification rule: it determines whether a
-- live ReadQuest page is credited, rather than multiplying the page target.
function Core.readerWeeklyTargets(cfg)
    cfg = type(cfg) == "table" and cfg or {}
    local daily_goal = math.max(1, math.floor(tonumber(cfg.goal) or 20))
    local min_secs = math.max(0, math.floor(tonumber(cfg.min_secs) or 10))
    return {
        pages = daily_goal * 7,
        days = 5,
        books = 3,
        daily_goals = 2,
        daily_goal = daily_goal,
        min_secs = min_secs,
    }
end

function Core.readerWeeklyQuests(cfg)
    local targets = Core.readerWeeklyTargets(cfg)
    local quests = {}
    for _, source in ipairs(Core.WEEKLY_QUESTS) do
        if source.core then
            local quest = {}
            for key, value in pairs(source) do quest[key] = value end
            quest.target = targets[quest.metric] or quest.target
            quest.desc_key = "weekly_reader_goal_" .. quest.id .. "_desc"
            quests[#quests + 1] = quest
        end
    end
    return quests, targets
end

function Core.readerWeeklyObjectiveDescriptions(lang, cfg)
    local targets = Core.readerWeeklyTargets(cfg)
    return {
        I18N.t(lang, "weekly_reader_goal_pages_desc", targets.pages, targets.min_secs),
        I18N.t(lang, "weekly_reader_goal_days_desc", targets.days),
        I18N.t(lang, "weekly_reader_goal_books_desc", targets.books),
        I18N.t(lang, "weekly_reader_goal_daily_desc", targets.daily_goal, targets.daily_goals),
    }
end

function Core.addDateDays(date, days)
    local y, m, d = tostring(date or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not y then return tostring(date or "") end
    local ts = os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d) + (tonumber(days) or 0), hour = 12 })
    return os.date("%Y-%m-%d", ts)
end

function Core.weekInfo(timestamp)
    local ts = tonumber(timestamp) or os.time()
    local today = os.date("%Y-%m-%d", ts)
    local dt = os.date("*t", ts)
    -- Lua: Sunday=1, Monday=2, ..., Saturday=7. Convert to Monday=0.
    local monday_offset = (dt.wday + 5) % 7
    local start_date = Core.addDateDays(today, -monday_offset)
    local end_date = Core.addDateDays(start_date, 6)
    return {
        key = start_date,
        start_date = start_date,
        end_date = end_date,
    }
end

function Core.computeWeeklyProgress(st, week)
    st = st or {}
    week = week or Core.weekInfo()
    local result = { pages = 0, days = 0, books = 0, daily_goals = 0, bosses = 0 }
    local book_seen = {}
    local date = week.start_date or week.key
    for offset = 0, 6 do
        local day_key = Core.addDateDays(date, offset)
        local day = st.days and st.days[day_key]
        if type(day) == "table" then
            local pages = tonumber(day.pages) or 0
            local seconds = tonumber(day.seconds) or 0
            if pages > 0 or seconds > 0 then result.days = result.days + 1 end
            result.pages = result.pages + math.max(0, pages)
            if day.goal_done then result.daily_goals = result.daily_goals + 1 end
            for book_key, book in pairs(day.books or {}) do
                if type(book) == "table" and ((tonumber(book.pages) or 0) > 0
                    or (tonumber(book.seconds) or 0) > 0) then
                    book_seen[tostring(book_key)] = true
                end
            end
        end
    end
    for _ in pairs(book_seen) do result.books = result.books + 1 end
    for _, boss in pairs(st.bosses or {}) do
        if type(boss) == "table" and boss.defeated and type(boss.date) == "string"
            and boss.date >= week.start_date and boss.date <= week.end_date then
            result.bosses = result.bosses + 1
        end
    end
    return result
end


-- Build a read-only report for a completed Monday-Sunday challenge week.
-- Daily buckets are the source of truth for reading totals and per-book detail;
-- weekly ledger flags are the source of truth for rewards already granted.
function Core.computeWeeklyReport(st, week, record, options)
    st = st or {}
    week = week or Core.weekInfo()
    record = type(record) == "table" and record or nil
    options = type(options) == "table" and options or {}
    local reader_mode = options.reader_mode == true
    local progress = Core.computeWeeklyProgress(st, week)
    local books_by_key, total_seconds, total_exp = {}, 0, 0
    local achievement_count = 0
    local week_start = week.start_date or week.key
    local week_end = week.end_date or Core.addDateDays(week_start, 6)
    for _, unlocked_at in pairs(st.ach or {}) do
        if type(unlocked_at) == "string" and unlocked_at >= week_start and unlocked_at <= week_end then
            achievement_count = achievement_count + 1
        end
    end

    for offset = 0, 6 do
        local date = Core.addDateDays(week.start_date or week.key, offset)
        local day = st.days and st.days[date]
        if type(day) == "table" then
            total_seconds = total_seconds + math.max(0, tonumber(day.seconds) or 0)
            total_exp = total_exp + math.max(0, tonumber(day.exp) or 0)
            for book_key, item in pairs(day.books or {}) do
                if type(item) == "table" then
                    local pages = math.max(0, tonumber(item.pages) or 0)
                    local seconds = math.max(0, tonumber(item.seconds) or 0)
                    local exp = math.max(0, tonumber(item.exp) or 0)
                    if pages > 0 or seconds > 0 then
                        local key = tostring(book_key)
                        local book = books_by_key[key] or {
                            key = key, title = tostring(item.title or key),
                            pages = 0, seconds = 0, exp = 0,
                        }
                        book.title = tostring(item.title or book.title)
                        book.pages = book.pages + pages
                        book.seconds = book.seconds + seconds
                        book.exp = book.exp + exp
                        books_by_key[key] = book
                    end
                end
            end
        end
    end

    local books = {}
    for key, book in pairs(books_by_key) do
        local boss = st.bosses and st.bosses[key]
        book.boss_defeated = boss and boss.defeated == true
            and type(boss.date) == "string"
            and boss.date >= week_start and boss.date <= week_end or false
        book.defeated = book.boss_defeated
        books[#books + 1] = book
    end
    table.sort(books, function(a, b)
        if a.pages ~= b.pages then return a.pages > b.pages end
        if a.seconds ~= b.seconds then return a.seconds > b.seconds end
        return tostring(a.title):lower() < tostring(b.title):lower()
    end)

    local claimed = reader_mode and (record and record.reader_claimed or {}) or (record and record.claimed or {})
    local core_done, core_total, reward_exp = 0, 0, 0
    local objectives = {}
    local quest_catalog = reader_mode and Core.readerWeeklyQuests(st.cfg) or Core.WEEKLY_QUESTS
    for _, quest in ipairs(quest_catalog) do
        if not reader_mode or quest.core then
            local value = math.max(0, tonumber(progress[quest.metric]) or 0)
            local complete = value >= quest.target
            local was_claimed
            if reader_mode then
                was_claimed = claimed and claimed[quest.id] == true
            else
                was_claimed = quest.id == "boss"
                    and (record and record.boss_claimed == true)
                    or (quest.id ~= "boss" and claimed and claimed[quest.id] == true)
            end
            if quest.core then
                core_total = core_total + 1
                if complete then core_done = core_done + 1 end
            end
            if was_claimed and not reader_mode then reward_exp = reward_exp + (tonumber(quest.reward) or 0) end
            objectives[#objectives + 1] = {
            id = quest.id,
            metric = quest.metric,
            title_key = quest.title_key,
            desc_key = quest.desc_key,
            current = value,
            target = quest.target,
            reward = quest.reward,
            core = quest.core,
            complete = complete,
            claimed = was_claimed and true or false,
            }
        end
    end
    local chest_claimed = not reader_mode and record and record.chest_claimed == true or false
    local boss_claimed = not reader_mode and record and record.boss_claimed == true or false
    local reader_challenge_completed = reader_mode and record and record.reader_challenge_completed_at ~= nil or false
    if chest_claimed then reward_exp = reward_exp + Core.WEEKLY_CHEST_EXP end
    if reader_mode then reward_exp = 0; total_exp = 0 end
    -- The optional Boss quest is included in objectives and reward_exp above.

    local enrollment
    if reader_mode then
        -- A missing Reader decision means this week was never enrolled in the
        -- Reader challenge. Only the current-week prompt path may create pending.
        enrollment = record and (record.reader_enrollment
            or (record.reader_challenge_completed_at and "accepted")) or "not_joined"
    else
        enrollment = record and record.enrollment or "not_joined"
    end
    local status
    if enrollment == "skipped" then
        status = "skipped"
    elseif enrollment ~= "accepted" then
        status = "not_joined"
    elseif core_done >= core_total then
        status = "complete"
    else
        status = "incomplete"
    end

    local has_activity = (progress.pages or 0) > 0
        or (progress.days or 0) > 0
        or (progress.books or 0) > 0
        or (progress.bosses or 0) > 0
        or total_seconds > 0

    return {
        week = week,
        enrollment = enrollment,
        status = status,
        reader_mode = reader_mode,
        reader_challenge_completed = reader_challenge_completed,
        progress = progress,
        objectives = objectives,
        core_done = core_done,
        core_total = core_total,
        pages = progress.pages or 0,
        seconds = total_seconds,
        days = progress.days or 0,
        books_count = #books,
        daily_goals = progress.daily_goals or 0,
        bosses = progress.bosses or 0,
        total_exp = total_exp,
        achievement_count = achievement_count,
        defeated_count = progress.bosses or 0,
        book_count = #books,
        period = tostring(week_start) .. "–" .. tostring(week_end),
        reward_exp = reward_exp,
        chest_claimed = chest_claimed,
        chest_loot = record and record.chest_loot or nil,
        boss_claimed = boss_claimed,
        books = books,
        has_activity = has_activity,
        has_record = record ~= nil,
    }
end

function Core.today_str() return os.date("%Y-%m-%d") end
function Core.yesterday_str() return os.date("%Y-%m-%d", os.time() - 86400) end

function Core.fmtNum(n)
    local s = tostring(math.floor(n or 0))
    local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
    return (out:gsub("^%.", ""))
end

function Core.fmtTime(secs, lang)
    secs = math.floor(secs or 0)
    local h = math.floor(secs / 3600)
    local m = math.floor((secs % 3600) / 60)
    if h > 0 then return I18N.t(lang, "time_hm", h, m) end
    return I18N.t(lang, "time_m", m)
end

function Core.fmtTimeShort(secs, lang)
    secs = math.floor(secs or 0)
    local h = math.floor(secs / 3600)
    local m = math.floor((secs % 3600) / 60)
    if h > 0 then return I18N.t(lang, "time_hm_short", h, m) end
    return I18N.t(lang, "time_m_short", m)
end

function Core.shortDate(d)
    local y, m, dd = tostring(d or ""):match("(%d+)-(%d+)-(%d+)")
    if not y then return tostring(d or "") end
    return string.format("%s/%s/%s", dd, m, y:sub(3))
end

function Core.shorten(s, max)
    s = tostring(s or "")
    local chars = {}
    for ch in s:gmatch("[\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
    if #chars <= max then return s end
    return table.concat(chars, "", 1, max - 1) .. "…"
end

function Core.hashStr(s)
    local h = 0
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 1000003 end
    return h
end

function Core.bossName(title, lang)
    title = tostring(title or "?")
    local prefixes = I18N.bossPrefixList(lang)
    local prefix = prefixes[Core.hashStr(title) % #prefixes + 1]
    return prefix .. " «" .. Core.shorten(title, 34) .. "»"
end

function Core.bossVariant(title)
    return Core.hashStr(tostring(title or "?")) % 3 + 1
end

function Core.bossMinPages(total)
    return math.min(15, math.max(3, math.ceil(total * 0.05)))
end

function Core.expNeed(lv) return 300 + 50 * lv + 5 * lv * lv end

function Core.levelInfo(exp)
    -- Reader-only saves intentionally omit RPG EXP; keep legacy callers safe.
    local lv, rem = 1, math.max(0, tonumber(exp) or 0)
    while rem >= Core.expNeed(lv) do
        rem = rem - Core.expNeed(lv)
        lv = lv + 1
    end
    return lv, rem, Core.expNeed(lv)
end

function Core.titleIndex(lv)
    local idx = 1
    for i, t in ipairs(Core.TITLES) do
        if lv >= t[1] then idx = i end
    end
    return idx
end

function Core.titleOf(lv, lang)
    return I18N.titleName(lang, Core.titleIndex(lv))
end

function Core.titleIcon(lv)
    return Core.TITLES[Core.titleIndex(lv)][2]
end

function Core.rollLoot(ratio, lang, loot_bonus)
    ratio = math.max(0, math.min(1, (ratio or 0) + (tonumber(loot_bonus) or 0)))
    local r = math.random()
    local legend = 0.01 + 0.04 * ratio
    local epic = legend + 0.09 + 0.10 * ratio
    local rare = epic + 0.30 + 0.10 * ratio
    local rarity = "common"
    if r < legend then rarity = "legend"
    elseif r < epic then rarity = "epic"
    elseif r < rare then rarity = "rare" end
    local pool = I18N.lootPool(lang, rarity)
    local idx = math.random(#pool)
    return { name = pool[idx], idx = idx, rarity = rarity }
end

function Core.lootDisplayName(item, lang)
    if item and item.idx and item.rarity then
        local pool = I18N.lootPool(lang, item.rarity)
        if pool[item.idx] then return pool[item.idx] end
    end
    return item and item.name or "?"
end

function Core.countRarity(st, rarity)
    local n = 0
    for _, it in ipairs((st and st.loot) or {}) do
        if type(it) == "table" and it.rarity == rarity then n = n + 1 end
    end
    return n
end


function Core.skillRank(st, skill_id)
    local skills = st and st.skills or {}
    return math.max(0, math.min(3, math.floor(tonumber(skills[skill_id]) or 0)))
end

function Core.collectionProgress(st, set)
    local owned_ids = {}
    for _, item in ipairs((st and st.loot) or {}) do
        if item and item.rarity == set.rarity and tonumber(item.idx) then
            owned_ids[tonumber(item.idx)] = true
        end
    end
    local owned = 0
    for _, item_id in ipairs(set.items) do
        if owned_ids[item_id] then owned = owned + 1 end
    end
    return owned, #set.items, owned == #set.items
end

function Core.isCustomTitleUnlocked(st, title_id)
    for _, title in ipairs(Core.CUSTOM_TITLES) do
        if title.id == title_id then
            local ok, unlocked = pcall(title.test, st or {})
            return ok and unlocked == true
        end
    end
    return false
end

function Core.activeTitle(st, lang)
    local selected = st and st.selected_title
    if selected and Core.isCustomTitleUnlocked(st, selected) then
        for _, title in ipairs(Core.CUSTOM_TITLES) do
            if title.id == selected then return I18N.t(lang, title.name_key) end
        end
    end
    local lv = Core.levelInfo(st and st.exp or 0)
    return Core.titleOf(lv, lang)
end

function Core.unlockedCustomTitleCount(st)
    local n = 0
    for _, title in ipairs(Core.CUSTOM_TITLES) do
        if Core.isCustomTitleUnlocked(st, title.id) then n = n + 1 end
    end
    return n
end

Core.ACHIEVEMENTS = {
    { id = "first",    icon = "ach_first",    test = function(s) return s.pages >= 1 end },
    { id = "p100",     icon = "ach_p100",     test = function(s) return s.pages >= 100 end },
    { id = "p1000",    icon = "ach_p1000",    test = function(s) return s.pages >= 1000 end },
    { id = "p5000",    icon = "ach_p5000",    test = function(s) return s.pages >= 5000 end },
    { id = "boss1",    icon = "ach_boss1",    test = function(s) return s.defeated >= 1 end },
    { id = "boss5",    icon = "ach_boss5",    test = function(s) return s.defeated >= 5 end },
    { id = "boss20",   icon = "ach_boss20",   test = function(s) return s.defeated >= 20 end },
    { id = "streak3",  icon = "ach_streak3",  test = function(s) return s.best_streak >= 3 end },
    { id = "streak7",  icon = "ach_streak7",  test = function(s) return s.best_streak >= 7 end },
    { id = "streak30", icon = "ach_streak30", test = function(s) return s.best_streak >= 30 end },
    { id = "lv10",     icon = "rank3",        test = function(s) return (Core.levelInfo(s.exp)) >= 10 end },
    { id = "lv25",     icon = "rank5",        test = function(s) return (Core.levelInfo(s.exp)) >= 25 end },
    { id = "night",    icon = "ach_night",    test = function(s) return s.night_pages >= 30 end },
    { id = "dawn",     icon = "ach_dawn",     test = function(s) return s.dawn_pages >= 30 end },
    { id = "legend",   icon = "ach_legend",   test = function(s) return Core.countRarity(s, "legend") >= 1 end },
}

-- Unified tier progression catalogue. This only groups existing achievements,
-- custom titles, skill-point milestones and collection sets for display; it
-- does not add duplicate rewards or change any original unlock condition.
-- Duplicate conditions are intentionally represented once:
--   boss5 + Boss Slayer, legendary + Legend Keeper, Lv.10/Lv.25 rank badges.
Core.PROGRESSION_TIERS = {
    { rank_index = 1, unlocks = {
        { kind = "achievement", id = "first" },
    } },
    { rank_index = 2, skill_levels = { 5 }, unlocks = {
        { kind = "achievement", id = "p100" },
        { kind = "achievement", id = "boss1" },
        { kind = "achievement", id = "streak3" },
        { kind = "title", id = "bookworm" },
        { kind = "collection", id = "readers_kit" },
    } },
    { rank_index = 3, rank_achievement = "lv10", skill_levels = { 10 }, unlocks = {
        { kind = "achievement", id = "p1000" },
        { kind = "combined", achievement_id = "boss5", title_id = "boss_slayer" },
        { kind = "achievement", id = "streak7" },
        { kind = "collection", id = "archivists_desk" },
    } },
    { rank_index = 4, skill_levels = { 15, 20 }, unlocks = {
        { kind = "achievement", id = "night" },
        { kind = "achievement", id = "dawn" },
        { kind = "title", id = "night_reader" },
    } },
    { rank_index = 5, rank_achievement = "lv25", skill_levels = { 25, 30 }, unlocks = {
        { kind = "achievement", id = "p5000" },
        { kind = "achievement", id = "boss20" },
        { kind = "achievement", id = "streak30" },
        { kind = "title", id = "collector" },
        { kind = "collection", id = "scholars_regalia" },
    } },
    { rank_index = 6, skill_levels = { 35, 40 }, unlocks = {
        { kind = "combined", achievement_id = "legend", title_id = "legend_keeper" },
        { kind = "title", id = "weekly_champion" },
    } },
    { rank_index = 7, skill_levels = { 45, 50 }, unlocks = {} },
    { rank_index = 8, skill_levels = { 55 }, unlocks = {
        { kind = "collection", id = "legendary_archive" },
    } },
}

local function progressionTitleDef(title_id)
    for _, title in ipairs(Core.CUSTOM_TITLES) do
        if title.id == title_id then return title end
    end
end

local function progressionCollectionDef(set_id)
    for _, set in ipairs(Core.COLLECTION_SETS) do
        if set.id == set_id then return set end
    end
end

function Core.progressionUnlockState(st, unlock)
    st = st or {}
    if type(unlock) ~= "table" then return false end
    if unlock.kind == "achievement" then
        return type(st.ach) == "table" and st.ach[unlock.id] ~= nil
    elseif unlock.kind == "title" then
        return Core.isCustomTitleUnlocked(st, unlock.id)
    elseif unlock.kind == "combined" then
        -- These pairs have identical unlock conditions. Either stored achievement
        -- state or the derived custom-title condition is enough to light the one
        -- combined icon, which is also resilient to older saves with sparse ach data.
        return (type(st.ach) == "table" and st.ach[unlock.achievement_id] ~= nil)
            or Core.isCustomTitleUnlocked(st, unlock.title_id)
    elseif unlock.kind == "collection" then
        local set = progressionCollectionDef(unlock.id)
        if not set then return false end
        local _, _, complete = Core.collectionProgress(st, set)
        return complete == true
    end
    return false
end

function Core.progressionUnlockIcon(unlock)
    if type(unlock) ~= "table" then return "star" end
    if unlock.kind == "achievement" then
        for _, achievement in ipairs(Core.ACHIEVEMENTS) do
            if achievement.id == unlock.id then return achievement.icon end
        end
    elseif unlock.kind == "title" then
        local map = {
            bookworm = "book", boss_slayer = "ach_boss5", night_reader = "ach_night",
            collector = "chest", legend_keeper = "ach_legend", weekly_champion = "ach_streak7",
        }
        return map[unlock.id] or "trophy"
    elseif unlock.kind == "combined" then
        for _, achievement in ipairs(Core.ACHIEVEMENTS) do
            if achievement.id == unlock.achievement_id then return achievement.icon end
        end
    elseif unlock.kind == "collection" then
        local set = progressionCollectionDef(unlock.id)
        return set and set.icon or "chest"
    end
    return "star"
end

function Core.progressionUnlockText(unlock, lang)
    if type(unlock) ~= "table" then return "" end
    if unlock.kind == "achievement" then
        local name, desc = I18N.achInfo(lang, unlock.id)
        return name .. "\n" .. desc
    elseif unlock.kind == "title" then
        local title = progressionTitleDef(unlock.id)
        return title and (I18N.t(lang, title.name_key) .. "\n" .. I18N.t(lang, title.desc_key)) or ""
    elseif unlock.kind == "combined" then
        local name, desc = I18N.achInfo(lang, unlock.achievement_id)
        local title = progressionTitleDef(unlock.title_id)
        local title_name = title and I18N.t(lang, title.name_key) or unlock.title_id
        local title_desc = title and I18N.t(lang, title.desc_key) or ""
        return name .. " + " .. title_name .. "\n" .. desc .. "\n" .. title_desc
    elseif unlock.kind == "collection" then
        local set = progressionCollectionDef(unlock.id)
        return set and (I18N.t(lang, set.name_key) .. "\n" .. I18N.t(lang, set.desc_key)) or ""
    end
    return ""
end

-- Lấy thông tin thành tựu mới nhất đã đạt được (icon, id, date)
function Core.latestAchievement(st)
    if not (st and type(st.ach) == "table") then return nil end
    -- Ưu tiên thành tựu vừa mở gần nhất theo thứ tự thời gian / danh sách
    if st.last_ach_id then
        for _, a in ipairs(Core.ACHIEVEMENTS) do
            if a.id == st.last_ach_id and st.ach[a.id] then
                return a
            end
        end
    end
    local best_a, best_date = nil, ""
    for _, a in ipairs(Core.ACHIEVEMENTS) do
        local d = st.ach[a.id]
        if d then
            if type(d) == "string" and d >= best_date then
                best_date = d
                best_a = a
            elseif not best_a then
                best_a = a
            end
        end
    end
    return best_a
end

function Core.countAch(st)
    local n = 0
    for _ in pairs(st.ach) do n = n + 1 end
    return n
end

local function newPeriodBucket()
    return {
        pages = 0,
        seconds = 0,
        exp = 0,
        hours = {},
        books = {},
    }
end

local function normalizeBucket(b)
    if type(b) ~= "table" then b = {} end
    b.pages = tonumber(b.pages) or 0
    b.seconds = tonumber(b.seconds) or 0
    b.exp = tonumber(b.exp) or 0
    if type(b.hours) ~= "table" then b.hours = {} end
    for h = 0, 23 do b.hours[h] = tonumber(b.hours[h]) or 0 end
    if type(b.books) ~= "table" then b.books = {} end
    for k, v in pairs(b.books) do
        if type(v) == "table" then
            b.books[k] = {
                title = tostring(v.title or k),
                pages = tonumber(v.pages) or 0,
                seconds = tonumber(v.seconds) or 0,
                exp = tonumber(v.exp) or 0,
                file_format = type(v.file_format) == "string" and v.file_format:lower() or nil,
                hours = type(v.hours) == "table" and v.hours or {},
            }
            for h = 0, 23 do
                b.books[k].hours[h] = tonumber(b.books[k].hours[h]) or 0
            end
        else
            b.books[k] = {
                title = tostring(k),
                pages = tonumber(v) or 0,
                seconds = 0,
                exp = 0,
                hours = {},
            }
        end
    end
    return b
end

local function normalizeDayBucket(day)
    if type(day) ~= "table" then day = {} end
    day.pages = tonumber(day.pages) or 0
    day.seconds = tonumber(day.seconds) or 0
    day.exp = tonumber(day.exp) or 0
    day.goal = tonumber(day.goal) or 0
    day.goal_done = day.goal_done and true or false
    if type(day.books) ~= "table" then day.books = {} end
    for key, book in pairs(day.books) do
        if type(book) ~= "table" then book = {} end
        book.title = tostring(book.title or key)
        book.pages = tonumber(book.pages) or 0
        book.seconds = tonumber(book.seconds) or 0
        book.exp = tonumber(book.exp) or 0
        book.file_format = type(book.file_format) == "string" and book.file_format:lower() or nil
        day.books[key] = book
    end
    return day
end

function Core.recordHistory(st, opts)
    opts = opts or {}
    local date = tostring(opts.date or Core.today_str())
    local ym = date:sub(1, 7)
    local yr = date:sub(1, 4)
    local hr = tonumber(opts.hour) or tonumber(os.date("%H")) or 12
    st.days = st.days or {}
    st.months = st.months or {}
    st.years = st.years or {}

    local daily = normalizeDayBucket(st.days[date])
    local month = normalizeBucket(st.months[ym])
    local year = normalizeBucket(st.years[yr])
    st.days[date] = daily
    st.months[ym] = month
    st.years[yr] = year

    local pages = tonumber(opts.pages) or 0
    local secs = tonumber(opts.seconds) or 0
    local exp = tonumber(opts.exp) or 0
    local bkey = opts.book_key
    local btitle = opts.book_title

    daily.pages = daily.pages + pages
    daily.seconds = daily.seconds + secs
    daily.exp = daily.exp + exp
    if opts.goal ~= nil then daily.goal = tonumber(opts.goal) or daily.goal end
    if opts.goal_done then daily.goal_done = true end

    if bkey and (pages > 0 or secs > 0 or exp > 0) then
        local bk = daily.books[bkey] or {
            title = btitle or bkey, pages = 0, seconds = 0, exp = 0,
            file_format = opts.book_format,
        }
        bk.title = btitle or bk.title
        bk.file_format = tostring(opts.book_format or bk.file_format or ""):lower()
        if bk.file_format == "" then bk.file_format = nil end
        bk.pages = (tonumber(bk.pages) or 0) + pages
        bk.seconds = (tonumber(bk.seconds) or 0) + secs
        bk.exp = (tonumber(bk.exp) or 0) + exp
        daily.books[bkey] = bk
    end

    for _, bucket in ipairs({ month, year }) do
        bucket.pages = bucket.pages + pages
        bucket.seconds = bucket.seconds + secs
        bucket.exp = bucket.exp + exp
        if pages > 0 or secs > 0 then
            bucket.hours[hr] = (bucket.hours[hr] or 0) + math.max(1, pages)
        end
        if bkey and (pages > 0 or secs > 0 or exp > 0) then
            local bk = bucket.books[bkey] or {
                title = btitle or bkey, pages = 0, seconds = 0, exp = 0, hours = {},
                file_format = opts.book_format,
            }
            bk.title = btitle or bk.title
            bk.file_format = tostring(opts.book_format or bk.file_format or ""):lower()
            if bk.file_format == "" then bk.file_format = nil end
            bk.pages = (tonumber(bk.pages) or 0) + pages
            bk.seconds = (tonumber(bk.seconds) or 0) + secs
            bk.exp = (tonumber(bk.exp) or 0) + exp
            bk.hours = bk.hours or {}
            if pages > 0 or secs > 0 then
                bk.hours[hr] = (tonumber(bk.hours[hr]) or 0) + math.max(1, pages)
            end
            bucket.books[bkey] = bk
        end
    end
end

function Core.formatSlotRange(hr)
    hr = tonumber(hr)
    if not hr then return "--" end
    local h1 = hr % 24
    local h2 = (hr + 1) % 24
    return string.format("%02d:00–%02d:00", h1, h2)
end

function Core.computeRecap(st, mode, key)
    mode = (mode == "year") and "year" or "month"
    local now_ym = os.date("%Y-%m")
    local now_yr = os.date("%Y")
    local target_key = key or (mode == "year" and now_yr or now_ym)

    local bucket
    if mode == "year" then
        bucket = st.years and st.years[target_key]
    else
        bucket = st.months and st.months[target_key]
    end

    local top_book, top_pages = nil, 0
    local best_hour, best_hour_score = nil, 0
    local total_pages, total_seconds, total_exp = 0, 0, 0
    local books = {}

    if type(bucket) == "table" then
        total_pages = tonumber(bucket.pages) or 0
        total_seconds = tonumber(bucket.seconds) or 0
        total_exp = tonumber(bucket.exp) or 0
        if type(bucket.books) == "table" then
            for key_id, bk in pairs(bucket.books) do
                local p = tonumber(bk.pages) or 0
                local secs = tonumber(bk.seconds) or 0
                local exp = tonumber(bk.exp) or 0
                local title = tostring(bk.title or key_id)
                local book_hours = bk.hours or {}
                local book_best_hour, book_best_score = nil, 0
                for h = 0, 23 do
                    local score = tonumber(book_hours[h]) or 0
                    if score > book_best_score then
                        book_best_hour, book_best_score = h, score
                    end
                end
                local boss = st.bosses and st.bosses[key_id] or nil
                books[#books + 1] = {
                    key = key_id,
                    title = title,
                    pages = p,
                    seconds = secs,
                    exp = exp,
                    best_hour = book_best_hour,
                    best_slot = book_best_hour ~= nil and Core.formatSlotRange(book_best_hour) or nil,
                    defeated = boss and boss.defeated and true or false,
                    defeated_date = boss and boss.date or nil,
                    lifetime_pages = boss and (tonumber(boss.pages) or 0) or p,
                }
                if p > top_pages then
                    top_pages, top_book = p, title
                end
            end
        end
        if type(bucket.hours) == "table" then
            for h = 0, 23 do
                local score = tonumber(bucket.hours[h]) or 0
                if score > best_hour_score then
                    best_hour_score, best_hour = score, h
                end
            end
        end
    end

    -- Older saves may predate the per-book period history. Do not invent time
    -- data, but keep their tracked titles visible in the current-period recap.
    if total_pages == 0 and total_seconds == 0
        and target_key == (mode == "year" and now_yr or now_ym)
        and #books == 0 and type(st.bosses) == "table" then
        for key_id, boss in pairs(st.bosses) do
            local p = tonumber(boss.pages) or 0
            if p > 0 or boss.defeated then
                books[#books + 1] = {
                    key = key_id,
                    title = tostring(boss.title or key_id),
                    pages = p,
                    seconds = 0,
                    exp = 0,
                    best_hour = nil,
                    best_slot = nil,
                    defeated = boss.defeated and true or false,
                    defeated_date = boss.date,
                    lifetime_pages = p,
                }
                if p > top_pages then top_pages, top_book = p, tostring(boss.title or key_id) end
            end
        end
        if #books > 0 then
            total_pages = tonumber(st.pages) or 0
            total_seconds = tonumber(st.seconds) or 0
            total_exp = tonumber(st.exp) or 0
        end
    end

    table.sort(books, function(a, b)
        if a.pages ~= b.pages then return a.pages > b.pages end
        if a.seconds ~= b.seconds then return a.seconds > b.seconds end
        return tostring(a.title):lower() < tostring(b.title):lower()
    end)

    local prefix = mode == "year" and tostring(target_key) or tostring(target_key)
    local achievement_count, defeated_count = 0, 0
    for _, date in pairs(st.ach or {}) do
        if type(date) == "string" and date:sub(1, #prefix) == prefix then
            achievement_count = achievement_count + 1
        end
    end
    for _, boss in pairs(st.bosses or {}) do
        local date = boss and boss.date
        if boss and boss.defeated and type(date) == "string" and date:sub(1, #prefix) == prefix then
            defeated_count = defeated_count + 1
        end
    end

    local best_streak = tonumber(st.best_streak) or tonumber(st.streak) or 0
    return {
        mode = mode,
        period = target_key,
        top_book = top_book,
        top_book_pages = top_pages,
        books = books,
        book_count = #books,
        achievement_count = achievement_count,
        defeated_count = defeated_count,
        total_seconds = total_seconds,
        total_hours = total_seconds / 3600,
        total_pages = total_pages,
        total_exp = total_exp,
        best_hour = best_hour,
        best_slot = best_hour ~= nil and Core.formatSlotRange(best_hour) or nil,
        best_streak = best_streak,
    }
end


-- Advanced reading analytics. These helpers only derive metrics from the
-- existing daily buckets, period buckets and bounded session history; they
-- do not add a second tracking store or mutate the user's progress.
local function previousPeriodKey(mode, key)
    if mode == "year" then
        local year = tonumber(tostring(key):match("^(%d%d%d%d)$"))
        return year and string.format("%04d", year - 1) or nil
    elseif mode == "week" then
        return Core.addDateDays(tostring(key), -7)
    end
    local year, month = tostring(key):match("^(%d%d%d%d)%-(%d%d)$")
    year, month = tonumber(year), tonumber(month)
    if not year or not month then return nil end
    month = month - 1
    if month < 1 then year, month = year - 1, 12 end
    return string.format("%04d-%02d", year, month)
end

local function monthDayCount(year, month)
    local ts = os.time({ year = year, month = month + 1, day = 0, hour = 12 })
    return tonumber(os.date("%d", ts)) or 30
end

function Core.shiftPeriodKey(mode, key, delta)
    delta = tonumber(delta) or 0
    key = tostring(key or "")
    if mode == "week" then
        return Core.addDateDays(key, delta * 7)
    elseif mode == "year" then
        local year = tonumber(key:match("^(%d%d%d%d)$"))
        return year and string.format("%04d", year + delta) or key
    end
    local year, month = key:match("^(%d%d%d%d)%-(%d%d)$")
    year, month = tonumber(year), tonumber(month)
    if not year or not month then return key end
    local ts = os.time({ year = year, month = month + delta, day = 1, hour = 12 })
    return os.date("%Y-%m", ts)
end

function Core.computePeriodTrend(st, mode, key)
    st = st or {}
    mode = (mode == "year" or mode == "week") and mode or "month"
    key = tostring(key or (mode == "year" and os.date("%Y")
        or mode == "week" and Core.weekInfo().start_date or os.date("%Y-%m")))
    local out = {}
    if mode == "week" then
        for day = 0, 6 do
            local date = Core.addDateDays(key, day)
            local bucket = st.days and st.days[date]
            out[#out + 1] = {
                key = date, label = tostring(day + 1),
                value = type(bucket) == "table" and math.max(0, tonumber(bucket.pages) or 0) or 0,
            }
        end
    elseif mode == "year" then
        local year = tonumber(key:match("^(%d%d%d%d)$"))
        if not year then return out end
        for month = 1, 12 do
            local month_key = string.format("%04d-%02d", year, month)
            local bucket = st.months and st.months[month_key]
            out[#out + 1] = {
                key = month_key, label = string.format("%02d", month),
                value = type(bucket) == "table" and math.max(0, tonumber(bucket.pages) or 0) or 0,
            }
        end
    else
        local year, month = key:match("^(%d%d%d%d)%-(%d%d)$")
        year, month = tonumber(year), tonumber(month)
        if not year or not month then return out end
        local count = monthDayCount(year, month)
        for day = 1, count do
            local date = string.format("%04d-%02d-%02d", year, month, day)
            local bucket = st.days and st.days[date]
            out[#out + 1] = {
                key = date, label = tostring(day),
                value = type(bucket) == "table" and math.max(0, tonumber(bucket.pages) or 0) or 0,
            }
        end
    end
    -- Compare the first and second halves of the selected period. For the
    -- current period, ignore future dates/months so empty future buckets do not
    -- falsely make the trend look like it is falling.
    local observed = {}
    local today = Core.today_str()
    local current_month = os.date("%Y-%m")
    local current_year = os.date("%Y")
    local current_week = Core.weekInfo().start_date
    for _, point in ipairs(out) do
        local include = true
        if mode == "week" and key == current_week then
            include = tostring(point.key) <= today
        elseif mode == "month" and key == current_month then
            include = tostring(point.key) <= today
        elseif mode == "year" and key == current_year then
            include = tostring(point.key) <= current_month
        end
        if include then observed[#observed + 1] = tonumber(point.value) or 0 end
    end
    local direction, change_percent = "stable", nil
    if #observed >= 2 then
        local split = math.floor(#observed / 2)
        split = math.max(1, math.min(split, #observed - 1))
        local first_sum, last_sum = 0, 0
        for i = 1, split do first_sum = first_sum + observed[i] end
        for i = split + 1, #observed do last_sum = last_sum + observed[i] end
        local first_avg = first_sum / split
        local last_avg = last_sum / (#observed - split)
        if first_avg > 0 then change_percent = (last_avg - first_avg) * 100 / first_avg end
        local tolerance = math.max(0.01, first_avg * 0.05)
        if last_avg > first_avg + tolerance then
            direction = "up"
        elseif last_avg < first_avg - tolerance then
            direction = "down"
        end
    end
    out.direction = direction
    out.change_percent = change_percent
    return out
end

local function recapTotals(rec)
    return {
        total_pages = tonumber(rec.total_pages) or 0,
        total_seconds = tonumber(rec.total_seconds) or 0,
        total_exp = tonumber(rec.total_exp) or 0,
        book_count = tonumber(rec.book_count) or #(rec.books or {}),
    }
end

function Core.computePeriodComparison(st, mode, key)
    st = st or {}
    mode = (mode == "year" or mode == "week") and mode or "month"
    key = tostring(key or (mode == "year" and os.date("%Y")
        or mode == "week" and Core.weekInfo().start_date or os.date("%Y-%m")))
    local previous_key = previousPeriodKey(mode, key)
    local current, previous
    if mode == "week" then
        local current_week = { key = key, start_date = key, end_date = Core.addDateDays(key, 6) }
        local prior_week = { key = previous_key, start_date = previous_key,
            end_date = Core.addDateDays(previous_key, 6) }
        local current_report = Core.computeWeeklyReport(st, current_week,
            st.weekly and st.weekly.weeks and st.weekly.weeks[key])
        local previous_report = Core.computeWeeklyReport(st, prior_week,
            st.weekly and st.weekly.weeks and st.weekly.weeks[previous_key])
        current = recapTotals({ total_pages = current_report.pages, total_seconds = current_report.seconds,
            total_exp = current_report.total_exp, book_count = current_report.books_count })
        previous = recapTotals({ total_pages = previous_report.pages, total_seconds = previous_report.seconds,
            total_exp = previous_report.total_exp, book_count = previous_report.books_count })
    else
        current = recapTotals(Core.computeRecap(st, mode, key))
        previous = previous_key and recapTotals(Core.computeRecap(st, mode, previous_key)) or nil
    end
    local result = { mode = mode, current = current, previous = previous, previous_key = previous_key }
    result.previous_has_data = previous and (
        previous.total_pages > 0 or previous.total_seconds > 0 or previous.total_exp > 0
    ) or false
    if previous then
        result.pages_delta = current.total_pages - previous.total_pages
        result.seconds_delta = current.total_seconds - previous.total_seconds
        result.exp_delta = current.total_exp - previous.total_exp
        if previous.total_pages > 0 then result.pages_percent = result.pages_delta * 100 / previous.total_pages end
        if previous.total_seconds > 0 then result.seconds_percent = result.seconds_delta * 100 / previous.total_seconds end
        if previous.total_exp > 0 then result.exp_percent = result.exp_delta * 100 / previous.total_exp end
    end
    return result
end

function Core.computePeriodSessionStats(st, mode, key)
    st = st or {}
    mode = (mode == "year" or mode == "week") and mode or "month"
    key = tostring(key or (mode == "year" and os.date("%Y")
        or mode == "week" and Core.weekInfo().start_date or os.date("%Y-%m")))
    local week_end = mode == "week" and Core.addDateDays(key, 6) or nil
    local pages, seconds, count = 0, 0, 0
    for _, session in ipairs(st.sessions or {}) do
        if type(session) == "table" then
            local date = tostring(session.date or "")
            local matches = (mode == "year" and date:sub(1, 4) == key)
                or (mode == "month" and date:sub(1, 7) == key)
                or (mode == "week" and date >= key and date <= week_end)
            if matches then
                local p = math.max(0, tonumber(session.pages) or 0)
                local sec = math.max(0, tonumber(session.seconds) or 0)
                if p > 0 and sec >= 60 then
                    pages, seconds, count = pages + p, seconds + sec, count + 1
                end
            end
        end
    end
    return { pages = pages, seconds = seconds, sessions = count,
        speed = seconds > 0 and pages * 3600 / seconds or 0,
        average_seconds = count > 0 and seconds / count or 0 }
end

function Core.computePeriodConsistency(st, mode, key)
    st = st or {}
    mode = (mode == "year" or mode == "week") and mode or "month"
    key = tostring(key or (mode == "year" and os.date("%Y")
        or mode == "week" and Core.weekInfo().start_date or os.date("%Y-%m")))
    local week_end = mode == "week" and Core.addDateDays(key, 6) or nil
    local active_days, goal_days, goals_done = 0, 0, 0
    for date, day in pairs(st.days or {}) do
        if type(date) == "string" and type(day) == "table" then
            local matches = (mode == "year" and date:sub(1, 4) == key)
                or (mode == "month" and date:sub(1, 7) == key)
                or (mode == "week" and date >= key and date <= week_end)
            if matches then
                if (tonumber(day.pages) or 0) > 0 or (tonumber(day.seconds) or 0) > 0 then active_days = active_days + 1 end
                if (tonumber(day.goal) or 0) > 0 then
                    goal_days = goal_days + 1
                    if day.goal_done then goals_done = goals_done + 1 end
                end
            end
        end
    end
    local possible_days
    if mode == "week" then
        possible_days = 7
        if key == Core.weekInfo().start_date then
            local today = os.date("*t")
            possible_days = ((today.wday + 5) % 7) + 1
        end
    elseif mode == "month" then
        local year, month = key:match("^(%d%d%d%d)%-(%d%d)$")
        year, month = tonumber(year), tonumber(month)
        possible_days = year and month and monthDayCount(year, month) or 30
        if key == os.date("%Y-%m") then possible_days = tonumber(os.date("%d")) or possible_days end
    else
        local year = tonumber(key)
        local is_leap = year and (year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0))
        possible_days = is_leap and 366 or 365
        if key == os.date("%Y") then
            local now = os.date("*t")
            possible_days = tonumber(os.date("%j", os.time({ year = now.year, month = now.month, day = now.day, hour = 12 }))) or possible_days
        end
    end
    return {
        active_days = active_days, possible_days = possible_days,
        active_percent = possible_days > 0 and active_days * 100 / possible_days or 0,
        goal_days = goal_days, goals_done = goals_done,
        goal_percent = goal_days > 0 and goals_done * 100 / goal_days or 0,
    }
end

-- Convert a validated local YYYY-MM-DD key to a noon-local timestamp.
-- Keep this helper local: several analytics routines need it when grouping
-- historical day buckets by ISO week.
local function dateTimestamp(date)
    local year, month, day = tostring(date or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    year, month, day = tonumber(year), tonumber(month), tonumber(day)
    if not year or not month or not day or month < 1 or month > 12 or day < 1 or day > 31 then
        return nil
    end
    local ok, timestamp = pcall(os.time, {
        year = year, month = month, day = day, hour = 12, min = 0, sec = 0,
    })
    if not ok or not timestamp then return nil end
    if os.date("%Y-%m-%d", timestamp) ~= string.format("%04d-%02d-%02d", year, month, day) then
        return nil
    end
    return timestamp
end

function Core.computePersonalRecords(st)
    st = st or {}
    local records = {
        best_day = nil, best_week = nil, best_month = nil,
        longest_session = nil, fastest_session = nil,
        total_session_pages = 0, total_session_seconds = 0,
        average_speed = 0, average_session_seconds = 0,
        session_count = 0, active_days_this_month = 0,
        elapsed_days_this_month = tonumber(os.date("%d")) or 1,
        goal_days_this_month = 0, goals_completed_this_month = 0,
    }
    local week_totals = {}
    local current_month = os.date("%Y-%m")
    for date, day in pairs(st.days or {}) do
        if type(date) == "string" and type(day) == "table" then
            local pages = math.max(0, tonumber(day.pages) or 0)
            local seconds = math.max(0, tonumber(day.seconds) or 0)
            if pages > 0 or seconds > 0 then
                if not records.best_day or pages > records.best_day.pages then
                    records.best_day = { date = date, pages = pages, seconds = seconds }
                end
                local ts = dateTimestamp(date)
                if ts then
                    local week = Core.weekInfo(ts)
                    week_totals[week.key] = (week_totals[week.key] or 0) + pages
                end
            end
            if date:sub(1, 7) == current_month then
                if pages > 0 or seconds > 0 then records.active_days_this_month = records.active_days_this_month + 1 end
                if (tonumber(day.goal) or 0) > 0 then
                    records.goal_days_this_month = records.goal_days_this_month + 1
                    if day.goal_done then records.goals_completed_this_month = records.goals_completed_this_month + 1 end
                end
            end
        end
    end
    for key, pages in pairs(week_totals) do
        if not records.best_week or pages > records.best_week.pages then
            records.best_week = { key = key, pages = pages, end_date = Core.addDateDays(key, 6) }
        end
    end
    for key, bucket in pairs(st.months or {}) do
        local pages = type(bucket) == "table" and math.max(0, tonumber(bucket.pages) or 0) or 0
        if not records.best_month or pages > records.best_month.pages then
            records.best_month = { key = key, pages = pages }
        end
    end
    local session_seconds_sum = 0
    for _, session in ipairs(st.sessions or {}) do
        if type(session) == "table" then
            local pages = math.max(0, tonumber(session.pages) or 0)
            local seconds = math.max(0, tonumber(session.seconds) or 0)
            if pages > 0 and seconds > 0 then
                if not records.longest_session or seconds > records.longest_session.seconds then
                    records.longest_session = {
                        book_title = tostring(session.book_title or "?"),
                        seconds = seconds, pages = pages, date = tostring(session.date or ""),
                    }
                end
                -- Exclude very short sessions from speed records to avoid noisy estimates.
                if seconds >= 60 then
                    records.session_count = records.session_count + 1
                    records.total_session_pages = records.total_session_pages + pages
                    records.total_session_seconds = records.total_session_seconds + seconds
                    session_seconds_sum = session_seconds_sum + seconds
                    local speed = pages * 3600 / seconds
                    if not records.fastest_session or speed > records.fastest_session.speed then
                        records.fastest_session = {
                            book_title = tostring(session.book_title or "?"),
                            speed = speed, pages = pages, seconds = seconds,
                            date = tostring(session.date or ""),
                        }
                    end
                end
            end
        end
    end
    if records.total_session_seconds > 0 then
        records.average_speed = records.total_session_pages * 3600 / records.total_session_seconds
    end
    if records.session_count > 0 then
        records.average_session_seconds = session_seconds_sum / records.session_count
    end
    records.consistency_percent = records.elapsed_days_this_month > 0
        and records.active_days_this_month * 100 / records.elapsed_days_this_month or 0
    records.goal_completion_percent = records.goal_days_this_month > 0
        and records.goals_completed_this_month * 100 / records.goal_days_this_month or 0
    return records
end

function Core.computeReadingPace(st, book_key, current_page, total_pages, lookback_days)
    if type(book_key) ~= "string" or book_key == "" then return nil end
    st = st or {}
    lookback_days = math.max(7, math.min(60, tonumber(lookback_days) or 30))
    local today = Core.today_str()
    local total_pages_read, total_seconds, active_days = 0, 0, 0
    for offset = 0, lookback_days - 1 do
        local date = Core.addDateDays(today, -offset)
        local day = st.days and st.days[date]
        local book = type(day) == "table" and day.books and day.books[book_key]
        if type(book) == "table" then
            local pages = math.max(0, tonumber(book.pages) or 0)
            local seconds = math.max(0, tonumber(book.seconds) or 0)
            total_pages_read = total_pages_read + pages
            total_seconds = total_seconds + seconds
            if pages > 0 or seconds > 0 then active_days = active_days + 1 end
        end
    end
    local remaining = math.max(0, (tonumber(total_pages) or 0) - (tonumber(current_page) or 1))
    local pages_per_day = total_pages_read / lookback_days
    local pages_per_hour = total_seconds > 0 and total_pages_read * 3600 / total_seconds or 0
    local result = {
        book_key = book_key, recent_pages = total_pages_read, active_days = active_days,
        recent_seconds = total_seconds, pages_per_day = pages_per_day,
        pages_per_hour = pages_per_hour, remaining_pages = remaining,
        lookback_days = lookback_days,
        confidence = total_pages_read >= 20 and active_days >= 3,
    }
    if remaining == 0 then
        result.eta_days = 0
        result.finish_date = today
    elseif pages_per_day > 0 then
        result.eta_days = math.ceil(remaining / pages_per_day)
        result.finish_date = Core.addDateDays(today, result.eta_days)
    end
    return result
end



-- Reading Plan & TBR helpers. This feature reuses existing daily/session data;
-- it stores only user intent (queue entries, deadlines and current plan state).
function Core.dateDiff(from_date, to_date)
    local function stamp(value)
        local y, m, d = tostring(value or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
        if not y then return nil end
        return os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 })
    end
    local a, b = stamp(from_date), stamp(to_date)
    if not a or not b then return nil end
    return math.floor((b - a) / 86400 + 0.5)
end

function Core.isValidDate(value)
    local y, m, d = tostring(value or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not y then return false end
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    if m < 1 or m > 12 or d < 1 or d > 31 then return false end
    local ts = os.time({ year = y, month = m, day = d, hour = 12 })
    return os.date("%Y-%m-%d", ts) == string.format("%04d-%02d-%02d", y, m, d)
end

function Core.latestBookPage(st, book_key)
    if type(book_key) ~= "string" or book_key == "" then return 1 end
    for i = #(st and st.sessions or {}), 1, -1 do
        local session = st.sessions[i]
        if type(session) == "table" and session.book_key == book_key then
            local page = tonumber(session.end_page)
            if page and page >= 1 then return math.floor(page) end
        end
    end
    return 1
end

function Core.computePlanMetrics(st, plan, current_page, total_pages, today)
    if type(plan) ~= "table" then return nil end
    st = st or {}
    today = today or Core.today_str()
    local total = math.max(0, tonumber(total_pages) or tonumber(plan.total_pages) or 0)
    local page = math.max(1, tonumber(current_page) or tonumber(plan.current_page) or tonumber(plan.start_page) or 1)
    if total > 0 then page = math.min(page, total) end
    local remaining = total > 0 and math.max(0, total - page) or 0
    local days_to_deadline = Core.dateDiff(today, plan.deadline)
    local days_available = days_to_deadline and math.max(1, days_to_deadline + 1) or nil
    local daily_target = (days_available and total > 0) and math.ceil(remaining / days_available) or nil
    local pace = Core.computeReadingPace(st, tostring(plan.book_key or ""), page, total, 30)
    local status = tostring(plan.status or "active")
    if status == "active" and days_to_deadline and days_to_deadline < 0 then
        status = "overdue"
    end
    -- A plan can start in the middle of a book. Measure plan progress from
    -- the page where the user created the plan, not from page 1 of the book.
    local start_page = math.max(1, tonumber(plan.start_page) or 1)
    if total > 0 then start_page = math.min(start_page, total) end
    local planned_pages = total > 0 and math.max(0, total - start_page) or 0
    local planned_done = math.max(0, page - start_page)
    if planned_pages > 0 then planned_done = math.min(planned_done, planned_pages) end
    local progress
    if total <= 0 then
        progress = 0
    elseif planned_pages == 0 then
        progress = page >= total and 1 or 0
    else
        progress = math.max(0, math.min(1, planned_done / planned_pages))
    end
    return {
        status = status,
        current_page = page,
        total_pages = total,
        start_page = start_page,
        plan_total_pages = planned_pages,
        plan_done_pages = planned_done,
        remaining_pages = remaining,
        progress = progress,
        days_to_deadline = days_to_deadline,
        days_available = days_available,
        pages_per_day_needed = daily_target,
        pace = pace,
        predicted_finish = pace and pace.confidence and pace.finish_date or nil,
        pace_confident = pace and pace.confidence or false,
    }
end

function Core.normalize(st)
    if type(st) ~= "table" then st = {} end
    local numbers = { "exp", "pages", "seconds", "streak", "best_streak",
                      "defeated", "night_pages", "dawn_pages" }
    for _, k in ipairs(numbers) do st[k] = tonumber(st[k]) or 0 end
    st.last_goal_date = type(st.last_goal_date) == "string" and st.last_goal_date or ""
    -- A Reader Passport reset is a ReadQuest-only timestamp baseline. It never
    -- modifies KOReader Statistics or per-book DocSettings files.
    st.reader_passport_reset_at = math.max(0, tonumber(st.reader_passport_reset_at) or 0)
    st.reader_passport_imported_at = math.max(0, tonumber(st.reader_passport_imported_at) or 0)
    st.reader_passport_imported_total_pages = math.max(0, math.floor(tonumber(st.reader_passport_imported_total_pages) or 0))
    if type(st.reader_passport_imported_daily_pages) ~= "table" then
        st.reader_passport_imported_daily_pages = {}
    else
        for date, pages in pairs(st.reader_passport_imported_daily_pages) do
            if type(date) ~= "string" or not date:match("^%d%d%d%d%-%d%d%-%d%d$") then
                st.reader_passport_imported_daily_pages[date] = nil
            else
                st.reader_passport_imported_daily_pages[date] = math.max(0, math.floor(tonumber(pages) or 0))
            end
        end
    end
    if type(st.reader_daily_pages_since_reset) ~= "table" then st.reader_daily_pages_since_reset = {} end
    for date, pages in pairs(st.reader_daily_pages_since_reset) do
        if type(date) ~= "string" or not date:match("^%d%d%d%d%-%d%d%-%d%d$") then
            st.reader_daily_pages_since_reset[date] = nil
        else
            st.reader_daily_pages_since_reset[date] = math.max(0, math.floor(tonumber(pages) or 0))
        end
    end
    st.last_ach_id = type(st.last_ach_id) == "string" and st.last_ach_id or nil
    if type(st.today) ~= "table" then st.today = {} end
    st.today.date = st.today.date or ""
    st.today.pages = tonumber(st.today.pages) or 0
    st.today.done = st.today.done and true or false
    if type(st.bosses) ~= "table" then st.bosses = {} end
    for key, book in pairs(st.bosses) do
        if type(book) == "table" then
            book.title = tostring(book.title or key)
            book.pages = math.max(0, tonumber(book.pages) or 0)
            book.total_pages = math.max(0, tonumber(book.total_pages) or 0)
            book.defeated = book.defeated and true or false
            book.ms = tonumber(book.ms) or 0
            book.first = type(book.first) == "string" and book.first or ""
            book.date = type(book.date) == "string" and book.date or nil
        end
    end
    if type(st.loot) ~= "table" then st.loot = {} end
    if type(st.ach) ~= "table" then st.ach = {} end
    if type(st.skills) ~= "table" then st.skills = {} end
    local spent_skill_points = 0
    for _, def in ipairs(Core.SKILL_DEFS) do
        st.skills[def.id] = math.max(0, math.min(def.max_rank,
            math.floor(tonumber(st.skills[def.id]) or 0)))
        spent_skill_points = spent_skill_points + st.skills[def.id]
    end
    local current_level = Core.levelInfo(st.exp)
    local level_points = math.floor(current_level / 5)
    if st.skill_points_earned == nil then
        st.skill_points_earned = level_points
    else
        st.skill_points_earned = math.max(level_points, math.floor(tonumber(st.skill_points_earned) or 0))
    end
    if st.skill_points == nil then
        st.skill_points = math.max(0, st.skill_points_earned - spent_skill_points)
    else
        st.skill_points = math.max(0, math.floor(tonumber(st.skill_points) or 0))
    end
    if type(st.selected_title) ~= "string" or not Core.isCustomTitleUnlocked(st, st.selected_title) then
        st.selected_title = nil
    end
    if type(st.collections_claimed) ~= "table" then st.collections_claimed = {} end
    for set_id, claimed in pairs(st.collections_claimed) do
        st.collections_claimed[set_id] = claimed and true or nil
    end
    if type(st.days) ~= "table" then st.days = {} end
    for k, v in pairs(st.days) do st.days[k] = normalizeDayBucket(v) end
    -- Persistent per-reading-session history. Keep a bounded local history so
    -- settings storage remains small on e-ink devices.
    if type(st.sessions) ~= "table" then st.sessions = {} end
    local normalized_sessions = {}
    for i, session in ipairs(st.sessions) do
        if type(session) == "table" then
            normalized_sessions[#normalized_sessions + 1] = {
                id = tonumber(session.id) or i,
                started_at = tonumber(session.started_at) or 0,
                ended_at = tonumber(session.ended_at) or 0,
                date = type(session.date) == "string" and session.date or "",
                book_key = tostring(session.book_key or ""),
                book_title = tostring(session.book_title or session.book_key or "?"),
                pages = tonumber(session.pages) or 0,
                seconds = tonumber(session.seconds) or 0,
                exp = tonumber(session.exp) or 0,
                start_page = tonumber(session.start_page),
                end_page = tonumber(session.end_page),
            }
        end
    end
    st.sessions = normalized_sessions
    local max_session_id = 0
    for _, session in ipairs(st.sessions) do
        max_session_id = math.max(max_session_id, tonumber(session.id) or 0)
    end
    st.session_seq = math.max(tonumber(st.session_seq) or 0, max_session_id)

    -- Reading plans and the TBR queue are persisted as user-created metadata.
    if type(st.reading_plan) ~= "table" then st.reading_plan = {} end
    local reading_plan = st.reading_plan
    if type(reading_plan.tbr) ~= "table" then reading_plan.tbr = {} end
    if type(reading_plan.plans) ~= "table" then reading_plan.plans = {} end
    local normalized_tbr, normalized_plans = {}, {}
    for key, item in pairs(reading_plan.tbr) do
        if type(key) == "string" and key ~= "" and type(item) == "table" then
            normalized_tbr[key] = {
                book_key = key,
                title = tostring(item.title or key:match("([^/]+)$") or key),
                author = tostring(item.author or ""),
                total_pages = math.max(0, tonumber(item.total_pages) or 0),
                added_date = Core.isValidDate(item.added_date) and item.added_date or Core.today_str(),
                note = tostring(item.note or ""),
            }
        end
    end
    for key, item in pairs(reading_plan.plans) do
        if type(key) == "string" and key ~= "" and type(item) == "table"
            and Core.isValidDate(item.deadline) then
            local status = item.status
            if status ~= "active" and status ~= "completed" and status ~= "cancelled" then status = "active" end
            normalized_plans[key] = {
                book_key = key,
                title = tostring(item.title or key:match("([^/]+)$") or key),
                author = tostring(item.author or ""),
                total_pages = math.max(0, tonumber(item.total_pages) or 0),
                start_page = math.max(1, tonumber(item.start_page) or 1),
                current_page = math.max(1, tonumber(item.current_page) or tonumber(item.start_page) or 1),
                start_date = Core.isValidDate(item.start_date) and item.start_date or Core.today_str(),
                deadline = item.deadline,
                created_at = tonumber(item.created_at) or 0,
                completed_at = tonumber(item.completed_at),
                status = status,
                note = tostring(item.note or ""),
            }
        end
    end
    reading_plan.tbr = normalized_tbr
    reading_plan.plans = normalized_plans
    if type(reading_plan.history) ~= "table" then reading_plan.history = {} end
    local normalized_plan_history = {}
    for i, item in ipairs(reading_plan.history) do
        if type(item) == "table" and type(item.book_key) == "string" then
            normalized_plan_history[#normalized_plan_history + 1] = {
                book_key = item.book_key,
                title = tostring(item.title or item.book_key),
                deadline = Core.isValidDate(item.deadline) and item.deadline or "",
                start_date = Core.isValidDate(item.start_date) and item.start_date or "",
                completed_at = tonumber(item.completed_at) or 0,
                result = tostring(item.result or "completed"),
            }
        end
    end
    while #normalized_plan_history > 100 do table.remove(normalized_plan_history, 1) end
    reading_plan.history = normalized_plan_history

    -- Book Collection metadata is additive: older 3.4.0 saves have no such
    -- section and are upgraded without touching RPG, session or plan data.
    if type(st.book_collection) ~= "table" then st.book_collection = {} end
    local collection = st.book_collection
    collection.sidebar_hidden = collection.sidebar_hidden == true
    collection.show_nav_labels = collection.show_nav_labels ~= false
    for _, key in ipairs({ "favorites", "hidden", "reading_again", "tags", "series", "metadata_overrides", "memberships", "books", "collections", "nav_plugins", "quick_tags", "ko_reset_at" }) do
        if type(collection[key]) ~= "table" then collection[key] = {} end
    end
    local function normalize_book_flags(source)
        local out = {}
        for key, value in pairs(source) do
            if type(key) == "string" and key ~= "" and value then out[key] = true end
        end
        return out
    end
    local normalized_nav_plugins = {}
    for _, item in ipairs(collection.nav_plugins) do
        if type(item) == "table" and type(item.plugin) == "string" and item.plugin ~= ""
            and type(item.key) == "string" and item.key ~= "" then
            normalized_nav_plugins[#normalized_nav_plugins + 1] = {
                plugin = item.plugin,
                key = item.key,
                path = type(item.path) == "string" and item.path:sub(1, 240) or "",
                label = tostring(item.label or item.key),
                icon = tostring(item.icon or "book"),
            }
        end
    end
    collection.nav_plugins = normalized_nav_plugins
    local normalized_quick_tags, seen_quick_tags = {}, {}
    for _, tag in ipairs(collection.quick_tags) do
        if type(tag) == "string" then
            tag = tag:gsub("^%s+", ""):gsub("%s+$", "")
            local key = tag:lower()
            if tag ~= "" and not seen_quick_tags[key] and #normalized_quick_tags < 4 then
                seen_quick_tags[key] = true
                normalized_quick_tags[#normalized_quick_tags + 1] = tag:sub(1, 80)
            end
        end
    end
    collection.quick_tags = normalized_quick_tags
    collection.quick_tags_customized = collection.quick_tags_customized == true
    collection.favorites = normalize_book_flags(collection.favorites)
    collection.hidden = normalize_book_flags(collection.hidden)
    collection.reading_again = normalize_book_flags(collection.reading_again)
    local normalized_ko_reset_at = {}
    local reset_marker_count = 0
    for key, value in pairs(collection.ko_reset_at) do
        local timestamp = tonumber(value)
        if type(key) == "string" and key ~= "" and #key <= 600 and timestamp and timestamp > 0 then
            normalized_ko_reset_at[key] = math.floor(timestamp)
            reset_marker_count = reset_marker_count + 1
            if reset_marker_count >= 5000 then break end
        end
    end
    collection.ko_reset_at = normalized_ko_reset_at
    collection.ko_reset_sort_last_read = nil -- discard the ineffective 3.6.2 ordering experiment
    local normalized_tags = {}
    for key, tags in pairs(collection.tags) do
        if type(key) == "string" and key ~= "" and type(tags) == "table" then
            local clean, seen = {}, {}
            for _, tag in ipairs(tags) do
                tag = type(tag) == "string" and tag:gsub("^%s+", ""):gsub("%s+$", "") or ""
                local lower = tag:lower()
                if tag ~= "" and not seen[lower] and #clean < 40 then
                    seen[lower] = true
                    clean[#clean + 1] = tag:sub(1, 80)
                end
            end
            normalized_tags[key] = clean
        end
    end
    collection.tags = normalized_tags
    local normalized_series = {}
    for key, value in pairs(collection.series) do
        if type(key) == "string" and key ~= "" and type(value) == "string" and value ~= "" then
            normalized_series[key] = value:sub(1, 160)
        end
    end
    collection.series = normalized_series
    local normalized_metadata = {}
    for key, value in pairs(collection.metadata_overrides) do
        if type(key) == "string" and key ~= "" and type(value) == "table" then
            normalized_metadata[key] = {
                title = type(value.title) == "string" and value.title:sub(1, 240) or nil,
                author = type(value.author) == "string" and value.author:sub(1, 200) or nil,
            }
        end
    end
    collection.metadata_overrides = normalized_metadata
    local normalized_memberships = {}
    for key, groups in pairs(collection.memberships) do
        if type(key) == "string" and key ~= "" and type(groups) == "table" then
            local clean = {}
            for name, enabled in pairs(groups) do
                if type(name) == "string" and name ~= "" and enabled then clean[name:sub(1, 80)] = true end
            end
            normalized_memberships[key] = clean
        end
    end
    collection.memberships = normalized_memberships
    local normalized_books = {}
    for key, book in pairs(collection.books) do
        if type(key) == "string" and key ~= "" and type(book) == "table" then
            normalized_books[key] = {
                title = tostring(book.title or key:match("([^/]+)$") or key):sub(1, 240),
                author = tostring(book.author or ""):sub(1, 200),
                pages = math.max(0, tonumber(book.pages) or 0),
                added_date = Core.isValidDate(book.added_date) and book.added_date or Core.today_str(),
                added_at = math.max(0, tonumber(book.added_at) or 0),
                series = tostring(book.series or ""):sub(1, 160),
                series_index = tonumber(book.series_index),
                keywords = tostring(book.keywords or ""):sub(1, 500),
                description = tostring(book.description or ""):sub(1, 4000),
                file_size = math.max(0, tonumber(book.file_size) or 0),
                last_read = math.max(0, tonumber(book.last_read) or 0),
                -- Preserve format identity and KOReader MD5 so Reader Passport
                -- can keep excluding manga archives after the next restart.
                file_format = type(book.file_format) == "string" and book.file_format:lower():sub(1, 12) or "",
                partial_md5 = type(book.partial_md5) == "string" and book.partial_md5:lower():sub(1, 64) or nil,
                first_opened = math.max(0, tonumber(book.first_opened) or 0),
                finished_date = Core.isValidDate(book.finished_date) and book.finished_date or nil,
                manual_finished_at = math.max(0, tonumber(book.manual_finished_at) or 0),
            }
        end
    end
    collection.books = normalized_books

    -- Persist format/MD5 exclusions for imported KOReader Statistics records.
    -- This is metadata only; it never edits KOReader's SQLite or DocSettings.
    local excluded_books = type(st.reader_passport_excluded_books) == "table"
        and st.reader_passport_excluded_books or {}
    local normalized_excluded_books = {}
    local excluded_count = 0
    for key, value in pairs(excluded_books) do
        if type(key) == "string" and #key <= 600 and value then
            normalized_excluded_books[key] = true
            excluded_count = excluded_count + 1
            if excluded_count >= 5000 then break end
        end
    end
    st.reader_passport_excluded_books = normalized_excluded_books
    local normalized_custom = {}
    for name, item in pairs(collection.collections) do
        if type(name) == "string" and name ~= "" then
            normalized_custom[name:sub(1, 80)] = {
                created_at = type(item) == "table" and (tonumber(item.created_at) or 0) or 0,
            }
        end
    end
    collection.collections = normalized_custom
    if collection.view_mode ~= "list" then collection.view_mode = "grid" end
    local valid_sorts = { last_read = true, title = true, author = true, progress = true, added = true, newest = true }
    if not valid_sorts[collection.sort_by] then collection.sort_by = "last_read" end

    if type(st.months) ~= "table" then st.months = {} end
    for k, v in pairs(st.months) do st.months[k] = normalizeBucket(v) end
    if type(st.years) ~= "table" then st.years = {} end
    for k, v in pairs(st.years) do st.years[k] = normalizeBucket(v) end
    if type(st.weekly) ~= "table" then st.weekly = {} end
    if type(st.weekly.weeks) ~= "table" then st.weekly.weeks = {} end
    if type(st.weekly.recap_seen) ~= "table" then st.weekly.recap_seen = {} end
    if type(st.weekly.reader_recap_seen) ~= "table" then st.weekly.reader_recap_seen = {} end
    for _, seen_field in ipairs({ "recap_seen", "reader_recap_seen" }) do
        for key, value in pairs(st.weekly[seen_field]) do
            if type(key) ~= "string" or not key:match("^%d%d%d%d%-%d%d%-%d%d$") or not value then
                st.weekly[seen_field][key] = nil
            end
        end
    end
    local valid_weeks = {}
    local current_week_key = Core.weekInfo().key
    for key, record in pairs(st.weekly.weeks) do
        if type(key) == "string" and key:match("^%d%d%d%d%-%d%d%-%d%d$") and type(record) == "table" then
            if type(record.claimed) ~= "table" then record.claimed = {} end
            if record.enrollment ~= "accepted" and record.enrollment ~= "skipped" and record.enrollment ~= "pending" then
                record.enrollment = nil
            end
            record.accepted_at = tonumber(record.accepted_at)
            record.skipped_at = tonumber(record.skipped_at)
            if record.reader_enrollment == "pending" and key ~= current_week_key then
                -- Older releases accidentally copied Gamer's pending state to
                -- Reader. It is not a real Reader invitation and must not replay.
                record.reader_enrollment = nil
                record.reader_report_pending = nil
            elseif record.reader_enrollment ~= "accepted" and record.reader_enrollment ~= "skipped"
                and record.reader_enrollment ~= "pending" then
                -- Do not turn a historical Gamer-only weekly record into a
                -- Reader invitation. Reader enrollment is created only when
                -- the user actually enters Reader mode for the current week.
                record.reader_enrollment = record.reader_challenge_completed_at and "accepted" or nil
            end
            if record.reader_enrollment ~= "accepted" then
                record.reader_report_pending = nil
            end
            record.reader_accepted_at = tonumber(record.reader_accepted_at)
            record.reader_skipped_at = tonumber(record.reader_skipped_at)
            if type(record.reader_claimed) ~= "table" then record.reader_claimed = {} end
            record.chest_claimed = record.chest_claimed and true or false
            record.boss_claimed = record.boss_claimed and true or false
            for id, value in pairs(record.claimed) do
                record.claimed[id] = value and true or nil
            end
            for id, value in pairs(record.reader_claimed) do
                record.reader_claimed[id] = value and true or nil
            end
            valid_weeks[key] = record
        end
    end
    st.weekly.weeks = valid_weeks
    st.weekly.enrollment_schema = tonumber(st.weekly.enrollment_schema)
    local week_keys = {}
    for key in pairs(st.weekly.weeks) do week_keys[#week_keys + 1] = key end
    table.sort(week_keys)
    for i = 1, math.max(0, #week_keys - 52) do
        st.weekly.weeks[week_keys[i]] = nil
    end
    for _, seen_field in ipairs({ "recap_seen", "reader_recap_seen" }) do
        local recap_keys = {}
        for key in pairs(st.weekly[seen_field]) do recap_keys[#recap_keys + 1] = key end
        table.sort(recap_keys)
        for i = 1, math.max(0, #recap_keys - 52) do
            st.weekly[seen_field][recap_keys[i]] = nil
        end
    end
    if type(st.cfg) ~= "table" then st.cfg = {} end
    for k, v in pairs(Core.DEFAULT_CFG) do
        if st.cfg[k] == nil then st.cfg[k] = v end
    end
    -- ReadQuest 3.5.58 keeps Reader-only mode and fixes reset/import notification flow. Older saved configurations are
    -- migrated to the only supported experience without touching KOReader data.
    st.cfg.experience_mode = "reader_passport"
    if (tonumber(st.cfg.ver) or 1) < 2 then
        st.cfg.toast = true
        st.cfg.ver = 2
    end
    return st
end

return Core
