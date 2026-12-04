-- Vietnamese lunisolar calendar and annual observances for ReadQuest.
-- Solar-to-lunar conversion follows the classic Ho Ngoc Duc astronomical
-- method (new moons and solar longitude). Pure Lua, offline, and independent
-- of the device timezone (UTC+7 is used
-- for the Vietnamese astronomical calendar). Gregorian dates remain the
-- canonical keys for every ReadQuest reading-history record.

local VNCalendar = {}

local floor, sin = math.floor, math.sin
local PI = math.pi
local TZ = 7
local SYNODIC_MONTH = 29.530588853
local lunar_cache = {}
local lunar_cache_count = 0

local function jdFromDate(dd, mm, yy)
    local a = floor((14 - mm) / 12)
    local y = yy + 4800 - a
    local m = mm + 12 * a - 3
    local jd = dd + floor((153 * m + 2) / 5) + 365 * y
        + floor(y / 4) - floor(y / 100) + floor(y / 400) - 32045
    if jd < 2299161 then
        jd = dd + floor((153 * m + 2) / 5) + 365 * y
            + floor(y / 4) - 32083
    end
    return jd
end

local function newMoonDay(k)
    local t = k / 1236.85
    local t2, t3 = t * t, t * t * t
    local dr = PI / 180
    local jd1 = 2415020.75933 + 29.53058868 * k + 0.0001178 * t2
        - 0.000000155 * t3
    jd1 = jd1 + 0.00033 * sin((166.56 + 132.87 * t - 0.009173 * t2) * dr)

    local m = 359.2242 + 29.10535608 * k - 0.0000333 * t2 - 0.00000347 * t3
    local mp = 306.0253 + 385.81691806 * k + 0.0107306 * t2 + 0.00001236 * t3
    local f = 21.2964 + 390.67050646 * k - 0.0016528 * t2 - 0.00000239 * t3

    local c1 = (0.1734 - 0.000393 * t) * sin(m * dr)
        + 0.0021 * sin(2 * m * dr)
        - 0.4068 * sin(mp * dr)
        + 0.0161 * sin(2 * mp * dr)
        - 0.0004 * sin(3 * mp * dr)
        + 0.0104 * sin(2 * f * dr)
        - 0.0051 * sin((m + mp) * dr)
        - 0.0074 * sin((m - mp) * dr)
        + 0.0004 * sin((2 * f + m) * dr)
        - 0.0004 * sin((2 * f - m) * dr)
        - 0.0006 * sin((2 * f + mp) * dr)
        + 0.0010 * sin((2 * f - mp) * dr)
        + 0.0005 * sin((2 * mp + m) * dr)

    local delta_t
    if t < -11 then
        delta_t = 0.001 + 0.000839 * t + 0.0002261 * t2
            - 0.00000845 * t3 - 0.000000081 * t * t3
    else
        delta_t = -0.000278 + 0.000265 * t + 0.000262 * t2
    end
    local jd_new = jd1 + c1 - delta_t
    return floor(jd_new + 0.5 + TZ / 24)
end

local function sunLongitude(day_number)
    local t = (day_number - 2451545.5 - TZ / 24) / 36525
    local t2 = t * t
    local dr = PI / 180
    local m = 357.52910 + 35999.05030 * t - 0.0001559 * t2 - 0.00000048 * t * t2
    local l0 = 280.46645 + 36000.76983 * t + 0.0003032 * t2
    local dl = (1.914600 - 0.004817 * t - 0.000014 * t2) * sin(dr * m)
        + (0.019993 - 0.000101 * t) * sin(2 * dr * m)
        + 0.000290 * sin(3 * dr * m)
    local longitude = l0 + dl
    longitude = longitude - 360 * floor(longitude / 360)
    return floor(longitude / 30)
end

local function lunarMonth11(year)
    local off = jdFromDate(31, 12, year) - 2415021
    local k = floor(off / SYNODIC_MONTH)
    local nm = newMoonDay(k)
    if sunLongitude(nm) >= 9 then
        nm = newMoonDay(k - 1)
    end
    return nm
end

local function leapMonthOffset(a11)
    local k = floor(0.5 + (a11 - 2415021.076998695) / SYNODIC_MONTH)
    local last = 0
    local i = 1
    local arc = sunLongitude(newMoonDay(k + i))
    repeat
        last = arc
        i = i + 1
        arc = sunLongitude(newMoonDay(k + i))
    until arc == last or i >= 14
    return i - 1
end

local function solarToLunar(dd, mm, yy)
    if mm < 1 or mm > 12 or dd < 1 or dd > 31 or yy < 1800 or yy > 2200 then
        return nil
    end
    local day_number = jdFromDate(dd, mm, yy)
    local k = floor((day_number - 2415021.076998695) / SYNODIC_MONTH)
    local month_start = newMoonDay(k + 1)
    if month_start > day_number then
        month_start = newMoonDay(k)
    end

    local a11 = lunarMonth11(yy)
    local b11 = a11
    local lunar_year
    if a11 >= month_start then
        lunar_year = yy
        a11 = lunarMonth11(yy - 1)
    else
        lunar_year = yy + 1
        b11 = lunarMonth11(yy + 1)
    end

    local lunar_day = day_number - month_start + 1
    local diff = floor((month_start - a11) / 29)
    local lunar_month = diff + 11
    local lunar_leap = 0
    if b11 - a11 > 365 then
        local leap_diff = leapMonthOffset(a11)
        if diff >= leap_diff then
            lunar_month = diff + 10
            if diff == leap_diff then lunar_leap = 1 end
        end
    end
    if lunar_month > 12 then lunar_month = lunar_month - 12 end
    if lunar_month >= 11 and diff < 4 then lunar_year = lunar_year - 1 end

    return {
        day = lunar_day,
        month = lunar_month,
        year = lunar_year,
        leap = lunar_leap == 1,
    }
end

function VNCalendar.lunarDate(dd, mm, yy)
    dd, mm, yy = tonumber(dd), tonumber(mm), tonumber(yy)
    if not dd or not mm or not yy then return nil end
    local key = string.format("%04d-%02d-%02d", yy, mm, dd)
    local cached = lunar_cache[key]
    if cached then
        return { day = cached.day, month = cached.month, year = cached.year, leap = cached.leap }
    end
    local value = solarToLunar(dd, mm, yy)
    if not value then return nil end
    lunar_cache[key] = value
    lunar_cache_count = lunar_cache_count + 1
    if lunar_cache_count > 600 then
        lunar_cache = { [key] = value }
        lunar_cache_count = 1
    end
    return { day = value.day, month = value.month, year = value.year, leap = value.leap }
end

local function iso(year, month, day)
    return string.format("%04d-%02d-%02d", year, month, day)
end

-- Event names are translated by readquest_i18n.calendarData(). `holiday`
-- means a statutory or officially announced public-holiday date; `festival`
-- and `observance` are cultural/social dates, not automatically days off.
function VNCalendar.eventsForDate(year, month, day, lunar, next_lunar)
    local events = {}
    local function add(key, kind)
        events[#events + 1] = { key = key, kind = kind }
    end

    if month == 1 and day == 1 then add("solar_new_year", "holiday") end
    if month == 3 and day == 8 then add("international_womens_day", "observance") end
    if month == 4 and day == 30 then add("reunification_day", "holiday") end
    if month == 5 and day == 1 then add("labor_day", "holiday") end
    if month == 6 and day == 1 then add("childrens_day", "observance") end
    if month == 7 and day == 27 and year >= 2027 then add("war_invalids_day", "holiday") end
    if month == 9 and day == 2 then add("national_day", "holiday") end
    if month == 10 and day == 20 then add("vietnamese_womens_day", "observance") end
    if month == 11 and day == 20 then add("teachers_day", "observance") end
    if month == 11 and day == 24 and year >= 2026 then add("vietnamese_culture_day", "holiday") end
    if month == 12 and (day == 24 or day == 25) then add("christmas", "observance") end

    -- The 2027 government/administrative-sector schedule was officially
    -- announced: Tet break 4–10 February; National Day's adjacent leave day
    -- is 3 September. Private employers may select a different Tet option.
    local date_key = iso(year, month, day)
    if year == 2027 and date_key >= "2027-02-04" and date_key <= "2027-02-10" then
        add("tet_leave_schedule_2027", "holiday")
    end
    if year == 2027 and month == 5 and day == 3 then
        add("labor_compensatory_2027", "holiday")
    end
    if year == 2027 and month == 9 and day == 3 then
        add("national_day_adjacent_2027", "holiday")
    end

    if lunar and not lunar.leap then
        -- Traditional fixed lunar-month observances belong to the regular
        -- month, not a duplicate intercalary month with the same month number.
        if lunar.month == 12 and lunar.day == 23 then add("kitchen_gods_day", "festival") end
        if lunar.month == 12 and lunar.day >= 29 and next_lunar
            and next_lunar.month == 1 and next_lunar.day == 1 then
            add("lunar_new_year_eve", "festival")
        end
        if lunar.month == 1 and lunar.day >= 1 and lunar.day <= 5 then
            add("lunar_new_year", "festival")
        end
        if lunar.month == 1 and lunar.day == 15 then add("first_full_moon", "festival") end
        if lunar.month == 3 and lunar.day == 10 then add("hung_kings_day", "holiday") end
        if lunar.month == 4 and lunar.day == 15 then add("vesak", "festival") end
        if lunar.month == 5 and lunar.day == 5 then add("doan_ngo", "festival") end
        if lunar.month == 7 and lunar.day == 15 then add("vu_lan", "festival") end
        if lunar.month == 8 and lunar.day == 15 then add("mid_autumn", "festival") end
    end

    return events
end

return VNCalendar
