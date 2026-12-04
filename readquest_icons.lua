--[[--
Bộ biểu tượng vẽ bằng code cho ReadQuest.
Mọi hình đều dựng từ Blitbuffer:paintRect (không cần file ảnh), toạ độ 0..100.
]]

local Blitbuffer = require("ffi/blitbuffer")

local BLACK = Blitbuffer.COLOR_BLACK
local WHITE = Blitbuffer.COLOR_WHITE

local function gray(level, fallback)
    if Blitbuffer.Color8 then
        local ok, c = pcall(Blitbuffer.Color8, math.floor(level * 255 + 0.5))
        if ok and c then return c end
    end
    return fallback
end

-- k = đen, w = trắng, d = xám đậm, m = xám vừa, l = xám nhạt
local COL = {
    k = BLACK,
    w = WHITE,
    d = gray(0.28, BLACK),
    m = gray(0.55, BLACK),
    l = gray(0.88, WHITE),
}

local floor, sqrt, max, min = math.floor, math.sqrt, math.max, math.min
local function ipx(v) return floor(v + 0.5) end

-- ---------------------------------------------------------------------
-- Painter: các hình cơ bản, có phép co giãn/dịch (with)
-- ---------------------------------------------------------------------
local Painter = {}
Painter.__index = Painter

function Painter:new(bb, x, y, size, mono)
    return setmetatable({ bb = bb, x = x, y = y, k = size / 100, mono = mono,
                          tx = 0, ty = 0, sc = 1 }, Painter)
end

function Painter:col(c)
    c = c or "k"
    if c == "k" and self.mono then c = self.mono end
    return COL[c] or BLACK
end

function Painter:X(x) return self.x + self.k * (x * self.sc + self.tx) end
function Painter:Y(y) return self.y + self.k * (y * self.sc + self.ty) end
function Painter:L(len) return self.k * len * self.sc end

function Painter:with(tx, ty, sc, fn)
    local otx, oty, osc = self.tx, self.ty, self.sc
    self.tx = tx * osc + otx
    self.ty = ty * osc + oty
    self.sc = sc * osc
    fn(self)
    self.tx, self.ty, self.sc = otx, oty, osc
end

function Painter:rect(x, y, w, h, c)
    local x1, y1 = ipx(self:X(x)), ipx(self:Y(y))
    local x2, y2 = ipx(self:X(x + w)), ipx(self:Y(y + h))
    self.bb:paintRect(x1, y1, max(1, x2 - x1), max(1, y2 - y1), self:col(c))
end

function Painter:circle(cx, cy, r, c)
    local R = max(1, ipx(self:L(r)))
    local CX, CY = ipx(self:X(cx)), ipx(self:Y(cy))
    local col = self:col(c)
    for dy = -R, R do
        local dx = floor(sqrt(R * R - dy * dy) + 0.5)
        self.bb:paintRect(CX - dx, CY + dy, 2 * dx + 1, 1, col)
    end
end

function Painter:ring(cx, cy, r, t, c)
    local R = max(1, ipx(self:L(r)))
    local T = max(1, ipx(self:L(t)))
    local Ri = R - T
    local CX, CY = ipx(self:X(cx)), ipx(self:Y(cy))
    local col = self:col(c)
    for dy = -R, R do
        local dxo = floor(sqrt(R * R - dy * dy) + 0.5)
        if Ri > 0 and math.abs(dy) < Ri then
            local dxi = floor(sqrt(Ri * Ri - dy * dy) + 0.5)
            local w = dxo - dxi
            if w > 0 then
                self.bb:paintRect(CX - dxo, CY + dy, w, 1, col)
                self.bb:paintRect(CX + dxi + 1, CY + dy, w, 1, col)
            end
        else
            self.bb:paintRect(CX - dxo, CY + dy, 2 * dxo + 1, 1, col)
        end
    end
end

function Painter:ellipse(cx, cy, rx, ry, c)
    local RX, RY = max(1, ipx(self:L(rx))), max(1, ipx(self:L(ry)))
    local CX, CY = ipx(self:X(cx)), ipx(self:Y(cy))
    local col = self:col(c)
    for dy = -RY, RY do
        local t = 1 - (dy / RY) * (dy / RY)
        local dx = floor(RX * sqrt(max(0, t)) + 0.5)
        self.bb:paintRect(CX - dx, CY + dy, 2 * dx + 1, 1, col)
    end
end

function Painter:line(x1, y1, x2, y2, t, c)
    local ax, ay = self:X(x1), self:Y(y1)
    local bx, by = self:X(x2), self:Y(y2)
    local T = max(1, ipx(self:L(t)))
    local n = max(1, floor(max(math.abs(bx - ax), math.abs(by - ay))))
    local col = self:col(c)
    local half = T / 2
    for i = 0, n do
        local px = ax + (bx - ax) * i / n
        local py = ay + (by - ay) * i / n
        self.bb:paintRect(ipx(px - half), ipx(py - half), T, T, col)
    end
end

-- Đa giác đặc (quét từng hàng, quy tắc chẵn-lẻ)
function Painter:poly(pts, c)
    local n = floor(#pts / 2)
    if n < 3 then return end
    local xs, ys = {}, {}
    local miny, maxy = math.huge, -math.huge
    for i = 1, n do
        xs[i] = self:X(pts[2 * i - 1])
        ys[i] = self:Y(pts[2 * i])
        miny = min(miny, ys[i])
        maxy = max(maxy, ys[i])
    end
    local col = self:col(c)
    for y = floor(miny), math.ceil(maxy) do
        local sy = y + 0.5
        local cross = {}
        for i = 1, n do
            local j = (i % n) + 1
            local y1, y2 = ys[i], ys[j]
            if (y1 <= sy and y2 > sy) or (y2 <= sy and y1 > sy) then
                cross[#cross + 1] = xs[i] + (sy - y1) * (xs[j] - xs[i]) / (y2 - y1)
            end
        end
        table.sort(cross)
        for i = 1, #cross - 1, 2 do
            local xa, xb = ipx(cross[i]), ipx(cross[i + 1])
            if xb > xa then self.bb:paintRect(xa, y, xb - xa, 1, col) end
        end
    end
end

local function sparkle(P, cx, cy, r, c)
    local q = r * 0.28
    P:poly({ cx, cy - r, cx + q, cy - q, cx + r, cy, cx + q, cy + q,
             cx, cy + r, cx - q, cy + q, cx - r, cy, cx - q, cy - q }, c)
end

local function starPoly(P, cx, cy, ro, ri, c)
    local pts = {}
    for i = 0, 9 do
        local r = (i % 2 == 0) and ro or ri
        local a = -math.pi / 2 + i * math.pi / 5
        pts[#pts + 1] = cx + r * math.cos(a)
        pts[#pts + 1] = cy + r * math.sin(a)
    end
    P:poly(pts, c)
end

-- ---------------------------------------------------------------------
-- Ký hiệu (toạ độ 0..100)
-- ---------------------------------------------------------------------
local function sym_book(P)
    P:poly({ 10, 26, 47, 34, 47, 72, 10, 64 })
    P:poly({ 90, 26, 53, 34, 53, 72, 90, 64 })
    for i = 0, 2 do
        local dy = i * 9
        P:line(18, 38 + dy, 40, 42 + dy, 3.5, "w")
        P:line(82, 38 + dy, 60, 42 + dy, 3.5, "w")
    end
    P:poly({ 6, 68, 47, 77, 53, 77, 94, 68, 94, 75, 53, 84, 47, 84, 6, 75 })
end

local function sym_brush(P)
    P:line(84, 10, 46, 50, 9)                    -- cán bút
    P:line(46, 50, 39, 57, 13, "d")              -- khoen
    P:poly({ 30, 50, 46, 66, 12, 90 })           -- đầu lông
    P:rect(58, 74, 34, 16)                       -- nghiên mực
    P:ellipse(75, 80, 12, 3.5, "w")
end

local function sym_scroll(P)
    P:rect(14, 22, 72, 10); P:circle(14, 27, 7); P:circle(86, 27, 7)
    P:rect(14, 68, 72, 10); P:circle(14, 73, 7); P:circle(86, 73, 7)
    P:rect(20, 32, 3, 36); P:rect(77, 32, 3, 36)
    P:line(30, 42, 70, 42, 4); P:line(30, 52, 70, 52, 4); P:line(30, 62, 56, 62, 4)
end

local function sym_cap(P)
    P:poly({ 50, 16, 96, 38, 50, 60, 4, 38 })
    P:poly({ 22, 52, 50, 66, 78, 52, 78, 76, 50, 90, 22, 76 })
    P:line(88, 41, 88, 72, 3.5)
    P:circle(88, 76, 6)
end

local function sym_seal(P)
    P:circle(50, 22, 13)
    P:rect(43, 24, 14, 24)
    P:rect(12, 46, 76, 42)
    P:rect(19, 53, 62, 28, "w")
    P:line(50, 56, 50, 78, 5); P:line(29, 67, 71, 67, 5)
end

local function sym_flower(P)
    local pts = {}
    for i = 0, 4 do
        local a = -math.pi / 2 + i * 2 * math.pi / 5
        pts[#pts + 1] = { 50 + 27 * math.cos(a), 50 + 27 * math.sin(a) }
    end
    for _, p in ipairs(pts) do P:circle(p[1], p[2], 18) end
    for _, p in ipairs(pts) do P:circle(p[1], p[2], 11, "w") end
    P:circle(50, 50, 14)
    P:circle(50, 50, 5, "w")
end

local function sym_eye(P)
    P:line(12, 26, 50, 12, 5); P:line(50, 12, 88, 26, 5)
    P:ellipse(50, 56, 46, 27)
    P:ellipse(50, 56, 39, 20, "w")
    P:circle(50, 56, 17)
    P:circle(43, 49, 5, "w")
end

local function sym_crown(P)
    P:poly({ 10, 76, 6, 32, 30, 54, 50, 22, 70, 54, 94, 32, 90, 76 })
    P:rect(10, 78, 80, 10)
    P:circle(50, 62, 6, "w"); P:circle(28, 66, 4, "w"); P:circle(72, 66, 4, "w")
    P:circle(6, 28, 5); P:circle(50, 18, 6); P:circle(94, 28, 5)
end

local function skull(P)
    P:circle(50, 42, 31)
    P:rect(30, 58, 40, 28)
    P:circle(37, 44, 9, "w"); P:circle(63, 44, 9, "w")
    P:poly({ 50, 52, 43, 66, 57, 66 }, "w")
    P:line(40, 74, 40, 86, 3.5, "w"); P:line(50, 74, 50, 86, 3.5, "w"); P:line(60, 74, 60, 86, 3.5, "w")
end

local function flame(P)
    P:poly({ 50, 4, 60, 22, 76, 40, 84, 60, 76, 82, 60, 94, 40, 94, 24, 82, 16, 62, 24, 44,
             34, 52, 38, 32, 46, 20 })
    P:poly({ 50, 48, 62, 66, 60, 80, 50, 88, 40, 80, 38, 66 }, "w")
    P:poly({ 50, 66, 57, 77, 50, 84, 43, 77 })
end

local function sword(P)
    P:poly({ 38, 70, 30, 62, 66, 26, 84, 14, 74, 34 })
    P:line(24, 56, 44, 76, 7)                     -- chắn kiếm
    P:line(34, 66, 20, 80, 6)                     -- chuôi
    P:circle(17, 83, 6)
end

local function monster(P, variant)
    if variant == 1 then
        P:poly({ 24, 40, 12, 8, 42, 30 }); P:poly({ 76, 40, 88, 8, 58, 30 })
        P:ellipse(50, 58, 34, 32)
        P:poly({ 28, 50, 47, 58, 30, 63 }, "w"); P:poly({ 72, 50, 53, 58, 70, 63 }, "w")
        P:circle(40, 58, 3.5); P:circle(60, 58, 3.5)
        P:poly({ 30, 72, 70, 72, 62, 86, 38, 86 }, "w")
        P:line(41, 72, 41, 86, 3); P:line(50, 72, 50, 86, 3); P:line(59, 72, 59, 86, 3)
    elseif variant == 2 then
        P:ellipse(50, 56, 38, 36)
        P:poly({ 22, 32, 14, 8, 36, 22 }); P:poly({ 78, 32, 86, 8, 64, 22 })
        P:circle(50, 48, 17, "w"); P:circle(50, 48, 8)
        P:circle(46, 44, 3, "w")
        P:poly({ 24, 72, 34, 66, 42, 76, 50, 66, 58, 76, 66, 66, 76, 72, 76, 80, 24, 80 }, "w")
    else
        P:poly({ 14, 50, 14, 14, 30, 34, 42, 8, 50, 30, 58, 8, 70, 34, 86, 14, 86, 50 })
        P:ellipse(50, 62, 36, 30)
        P:circle(36, 58, 9, "w"); P:circle(64, 58, 9, "w")
        P:circle(36, 58, 4); P:circle(64, 58, 4)
        P:poly({ 32, 76, 68, 76, 50, 90 }, "w")
        P:poly({ 40, 76, 44, 76, 42, 83 }); P:poly({ 56, 76, 60, 76, 58, 83 })
    end
end

local function badge(P, tier)
    P:ring(50, 50, 45, tier >= 6 and 5 or 4)
    if tier >= 3 then P:ring(50, 50, 38, 2) end
    if tier >= 6 then
        P:circle(50, 5, 5); P:circle(95, 50, 5); P:circle(50, 95, 5); P:circle(5, 50, 5)
    end
end

-- ---------------------------------------------------------------------
-- Bảng biểu tượng
-- ---------------------------------------------------------------------
local I = {}

-- 8 huy hiệu danh hiệu
local RANK_SYMS = { sym_book, sym_brush, sym_scroll, sym_cap, sym_seal, sym_flower, sym_eye, sym_crown }
for i, sym in ipairs(RANK_SYMS) do
    I["rank" .. i] = function(P)
        badge(P, i)
        P:with(18, 18, 0.64, sym)
    end
end

-- thành tựu
I.ach_first = sword
I.ach_p100 = function(P)
    P:rect(26, 14, 48, 72)
    P:rect(33, 24, 34, 16, "w")
    P:line(39, 32, 61, 32, 3.5)
    P:line(26, 58, 74, 58, 3, "w"); P:line(26, 66, 74, 66, 3, "w")
end
local function bookRow(P, x, y, w)
    P:rect(x, y, w, 15)
    P:line(x + 7, y + 3, x + 7, y + 12, 2.5, "w")
    P:line(x + 12, y + 3, x + 12, y + 12, 2.5, "w")
end
I.ach_p1000 = function(P)
    bookRow(P, 14, 66, 72); bookRow(P, 22, 49, 60); bookRow(P, 12, 32, 66)
    P:line(30, 22, 70, 22, 3)
end
I.ach_p5000 = function(P)
    bookRow(P, 12, 74, 76); bookRow(P, 20, 59, 62); bookRow(P, 14, 44, 70); bookRow(P, 24, 29, 54)
    starPoly(P, 50, 14, 13, 5.5)
end
I.ach_boss1 = skull
I.ach_boss5 = function(P)
    P:line(22, 22, 78, 78, 9)
    P:line(78, 22, 22, 78, 9)
    P:line(54, 82, 84, 52, 7); P:line(16, 52, 46, 82, 7)
    P:circle(84, 84, 6); P:circle(16, 84, 6)
end
I.ach_boss20 = function(P)
    P:with(12, 22, 0.76, skull)
    P:poly({ 26, 30, 21, 6, 38, 19, 50, 2, 62, 19, 79, 6, 74, 30 })
    P:rect(26, 31, 48, 6)
end
I.ach_streak3 = flame
I.ach_streak7 = function(P)
    P:rect(38, 46, 24, 40)
    P:line(38, 58, 38, 66, 3, "w")
    P:rect(24, 86, 52, 7)
    P:line(50, 40, 50, 47, 3)
    P:poly({ 50, 6, 60, 20, 63, 32, 56, 42, 44, 42, 37, 32, 40, 20 })
    P:poly({ 50, 24, 56, 34, 50, 40, 44, 34 }, "w")
end
I.ach_streak30 = function(P)
    P:rect(10, 18, 80, 72)
    P:rect(18, 44, 64, 38, "w")
    P:rect(26, 6, 8, 20); P:rect(66, 6, 8, 20)
    for r = 0, 1 do
        for c = 0, 2 do
            P:rect(24 + c * 20, 50 + r * 16, 14, 11)
        end
    end
end
I.ach_night = function(P)
    P:circle(44, 54, 34)
    P:circle(62, 42, 29, "w")
    sparkle(P, 78, 22, 14); sparkle(P, 88, 58, 8); sparkle(P, 62, 82, 6)
end
I.ach_dawn = function(P)
    P:circle(50, 64, 26)
    P:rect(0, 64, 100, 40, "w")
    P:rect(6, 64, 88, 6)
    for i = 0, 6 do
        local a = math.pi + i * math.pi / 6
        P:line(50 + 35 * math.cos(a), 64 + 35 * math.sin(a),
               50 + 47 * math.cos(a), 64 + 47 * math.sin(a), 5)
    end
    P:line(24, 80, 76, 80, 4)
end
I.ach_legend = function(P)
    P:with(0, 8, 0.9, sym_brush)
    sparkle(P, 76, 22, 14); sparkle(P, 92, 46, 8); sparkle(P, 52, 12, 6)
end

-- biểu tượng chung
I.star = function(P) starPoly(P, 50, 54, 46, 19) end
I.flame = flame
I.book = sym_book
I.skull = skull
I.calendar = function(P)
    P:rect(12, 22, 76, 66, "k")
    P:rect(18, 34, 64, 48, "w")
    P:rect(12, 22, 76, 17, "k")
    P:rect(29, 12, 7, 22, "k")
    P:rect(64, 12, 7, 22, "k")
    for _, x in ipairs({ 28, 47, 66 }) do
        for _, y in ipairs({ 48, 66 }) do
            P:rect(x - 3, y - 3, 7, 7, "k")
        end
    end
end
I.clock = function(P)
    P:ring(50, 50, 44, 8)
    P:line(50, 50, 50, 24, 6); P:line(50, 50, 69, 60, 6)
    P:circle(50, 50, 6)
end
I.battery = function(P)
    P:rect(8, 27, 78, 46, "k")
    P:rect(14, 33, 66, 34, "w")
    P:rect(87, 40, 7, 20, "k")
end
I.monster1 = function(P) monster(P, 1) end
I.monster2 = function(P) monster(P, 2) end
I.monster3 = function(P) monster(P, 3) end

-- độ hiếm
I.rar_common = function(P) P:ring(50, 50, 36, 9); P:circle(50, 50, 11) end
I.rar_rare = function(P)
    P:poly({ 50, 8, 90, 50, 50, 92, 10, 50 })
    P:poly({ 50, 26, 72, 50, 50, 74, 28, 50 }, "w")
end
I.rar_epic = function(P)
    P:poly({ 50, 8, 90, 50, 50, 92, 10, 50 })
    P:line(10, 50, 90, 50, 3.5, "w")
    P:line(50, 8, 30, 50, 3.5, "w"); P:line(50, 8, 70, 50, 3.5, "w")
    P:line(30, 50, 50, 92, 3.5, "w"); P:line(70, 50, 50, 92, 3.5, "w")
end
I.rar_legend = function(P)
    P:ring(50, 50, 46, 4)
    starPoly(P, 50, 54, 36, 15)
end

-- giao diện
I.lock = function(P)
    P:ring(50, 38, 20, 8)
    P:rect(24, 44, 52, 42)
    P:circle(50, 62, 6, "w"); P:rect(47, 62, 6, 14, "w")
end
I.gear = function(P)
    for i = 0, 7 do
        local a = i * math.pi / 4
        P:line(50 + 29 * math.cos(a), 50 + 29 * math.sin(a),
               50 + 43 * math.cos(a), 50 + 43 * math.sin(a), 14)
    end
    P:ring(50, 50, 35, 14)
end
I.trophy = function(P)
    P:ring(22, 30, 13, 5); P:ring(78, 30, 13, 5)
    P:poly({ 24, 12, 76, 12, 70, 46, 58, 60, 42, 60, 30, 46 })
    P:rect(44, 58, 12, 16); P:rect(30, 74, 40, 10); P:rect(22, 84, 56, 7)
    P:line(38, 22, 38, 40, 4, "w")
end
I.chest = function(P)
    P:rect(10, 46, 80, 42)
    P:ellipse(50, 48, 40, 24)
    P:line(10, 56, 90, 56, 3.5, "w")
    P:rect(41, 52, 18, 20, "w")
    P:circle(50, 60, 4); P:rect(48, 60, 4, 8)
end
I.bulb = function(P)
    P:ring(50, 42, 23, 6)
    for _, d in ipairs({ -150, -120, -90, -60, -30 }) do
        local a = d * math.pi / 180
        P:line(50 + 31 * math.cos(a), 42 + 31 * math.sin(a),
               50 + 41 * math.cos(a), 42 + 41 * math.sin(a), 4.5)
    end
    P:poly({ 36, 62, 64, 62, 60, 78, 40, 78 })
    P:rect(40, 80, 20, 6); P:rect(44, 88, 12, 6)
    P:line(44, 44, 50, 54, 3.5); P:line(50, 54, 56, 44, 3.5)
end
I.warmth = function(P)
    P:ring(50, 48, 25, 6)
    P:line(50, 7, 50, 16, 5)
    P:line(50, 80, 50, 91, 5)
    P:line(9, 48, 20, 48, 5)
    P:line(80, 48, 91, 48, 5)
    P:line(20, 18, 28, 26, 5)
    P:line(72, 70, 80, 78, 5)
    P:line(20, 78, 28, 70, 5)
    P:line(72, 26, 80, 18, 5)
    P:line(38, 44, 45, 54, 4)
    P:line(45, 54, 52, 43, 4)
    P:line(52, 43, 60, 54, 4)
end
I.back = function(P)
    P:line(64, 18, 34, 50, 10); P:line(34, 50, 64, 82, 10)
end
I.home = function(P)
    P:poly({ 8, 48, 50, 12, 92, 48 })
    P:rect(18, 44, 64, 44)
    P:rect(42, 62, 16, 26, "w")
    P:rect(26, 54, 10, 10, "w")
    P:rect(64, 54, 10, 10, "w")
end
I.close = function(P)
    P:line(22, 22, 78, 78, 10); P:line(78, 22, 22, 78, 10)
end
I.plus = function(P) P:rect(12, 42, 76, 16); P:rect(42, 12, 16, 76) end
I.minus = function(P) P:rect(12, 42, 76, 16) end

-- Book Collection controls (kept monochrome for e-ink displays).
I.heart = function(P)
    P:circle(32, 34, 20); P:circle(68, 34, 20)
    P:poly({ 12, 39, 50, 88, 88, 39, 72, 18, 50, 32, 28, 18 })
end
I.heart_outline = function(P)
    -- E-ink friendly heart outline; unlike the filled favorite state, this
    -- remains visibly hollow on the white inactive button face.
    P:line(15, 39, 15, 31, 4); P:line(15, 31, 22, 23, 4)
    P:line(22, 23, 33, 20, 4); P:line(33, 20, 50, 34, 4)
    P:line(50, 34, 67, 20, 4); P:line(67, 20, 78, 23, 4)
    P:line(78, 23, 85, 31, 4); P:line(85, 31, 85, 39, 4)
    P:line(85, 39, 50, 82, 4); P:line(50, 82, 15, 39, 4)
end
I.bookmark = function(P)
    P:poly({ 20, 10, 80, 10, 80, 90, 50, 70, 20, 90 })
end
I.bookmark_outline = function(P)
    P:line(20, 10, 80, 10, 5); P:line(80, 10, 80, 90, 5)
    P:line(80, 90, 50, 70, 5); P:line(50, 70, 20, 90, 5)
    P:line(20, 90, 20, 10, 5)
end
I.trash = function(P)
    P:line(28, 20, 72, 20, 6)
    P:line(40, 12, 60, 12, 5)
    P:line(25, 28, 30, 88, 5)
    P:line(75, 28, 70, 88, 5)
    P:line(30, 88, 70, 88, 5)
    P:line(43, 38, 43, 76, 4)
    P:line(57, 38, 57, 76, 4)
end
I.edit = function(P)
    -- Slim pencil silhouette: a light shaft and a clearly shaped nib.
    P:line(25, 74, 69, 30, 7)
    P:line(32, 81, 76, 37, 7)
    P:line(25, 74, 32, 81, 7)
    P:poly({ 69, 30, 79, 20, 89, 30, 79, 40 })
    P:poly({ 18, 88, 25, 74, 32, 81 })
end
I.pen = I.edit
I.eye_off = function(P)
    -- Thin outlined eye with a restrained slash; avoids the heavy crossed-eye mark.
    P:line(13, 50, 31, 36, 4)
    P:line(31, 36, 50, 29, 4)
    P:line(50, 29, 69, 36, 4)
    P:line(69, 36, 87, 50, 4)
    P:line(13, 50, 31, 64, 4)
    P:line(31, 64, 50, 71, 4)
    P:line(50, 71, 69, 64, 4)
    P:line(69, 64, 87, 50, 4)
    P:circle(50, 50, 9)
    P:line(32, 68, 68, 32, 5)
end
I.eye_hidden = I.eye_off
I.eye = function(P) sym_eye(P) end
I.grid = function(P)
    for _, x in ipairs({ 12, 56 }) do
        for _, y in ipairs({ 12, 56 }) do P:rect(x, y, 32, 32) end
    end
end
I.list = function(P)
    for _, y in ipairs({ 20, 49, 78 }) do
        P:circle(16, y, 5); P:line(32, y, 90, y, 7)
    end
end
I.search = function(P)
    P:ring(42, 42, 28, 8); P:line(62, 62, 90, 90, 9)
end
I.tag = function(P)
    P:poly({ 12, 30, 50, 10, 90, 50, 50, 90, 12, 70 })
    P:circle(32, 40, 6, "w")
end
I.layers = function(P)
    P:poly({ 50, 12, 92, 34, 50, 56, 8, 34 })
    P:poly({ 10, 52, 50, 74, 90, 52 }, "w")
    P:poly({ 10, 70, 50, 92, 90, 70 }, "w")
end
I.users = function(P)
    P:circle(36, 30, 15); P:circle(68, 34, 12)
    P:ellipse(36, 78, 28, 18); P:ellipse(70, 78, 20, 15)
end
I.chart = function(P)
    P:rect(12, 48, 18, 40); P:rect(42, 30, 18, 58); P:rect(72, 12, 18, 76)
end
I.refresh = function(P)
    P:ring(50, 50, 35, 7)
    P:rect(68, 8, 26, 20, "w")
    P:poly({ 68, 8, 94, 8, 88, 38 })
end

-- Quick-control glyphs. They intentionally use only the foreground color so
-- they can be inverted cleanly on the filled active-state circles.
local function arc(P, cx, cy, r, start_deg, end_deg, thickness)
    local steps = max(8, floor(math.abs(end_deg - start_deg) / 5))
    local prev_x, prev_y
    for i = 0, steps do
        local a = (start_deg + (end_deg - start_deg) * i / steps) * math.pi / 180
        local x, y = cx + r * math.cos(a), cy + r * math.sin(a)
        if prev_x then P:line(prev_x, prev_y, x, y, thickness or 5) end
        prev_x, prev_y = x, y
    end
end
I.wifi = function(P)
    arc(P, 50, 58, 38, 225, 315, 6)
    arc(P, 50, 62, 26, 225, 315, 6)
    arc(P, 50, 66, 14, 225, 315, 6)
    P:circle(50, 84, 5)
end
I.rotate = function(P)
    arc(P, 50, 50, 34, -42, 235, 7)
    P:poly({ 70, 7, 94, 13, 82, 34 })
end
I.moon = function(P)
    P:ring(48, 50, 30, 7)
    P:circle(76, 28, 5)
    P:circle(82, 53, 3)
end
I.power = function(P)
    P:ring(50, 56, 31, 7)
    P:line(50, 7, 50, 52, 8)
end
I.menu = function(P)
    P:line(18, 28, 82, 28, 8)
    P:line(18, 50, 82, 50, 8)
    P:line(18, 72, 82, 72, 8)
end
I.sliders = function(P)
    P:line(12, 25, 88, 25, 6)
    P:line(12, 50, 88, 50, 6)
    P:line(12, 75, 88, 75, 6)
    P:circle(34, 25, 10, "w"); P:ring(34, 25, 10, 4)
    P:circle(66, 50, 10, "w"); P:ring(66, 50, 10, 4)
    P:circle(42, 75, 10, "w"); P:ring(42, 75, 10, 4)
end
I.planet = function(P)
    P:ring(50, 48, 25, 7); P:ellipse(50, 52, 44, 14)
    P:circle(74, 20, 5)
end
I.feather = function(P)
    P:poly({ 18, 86, 28, 44, 80, 10, 74, 52, 18, 86 })
    P:line(20, 84, 68, 28, 4)
end
I.building = function(P)
    P:poly({ 8, 34, 50, 10, 92, 34 })
    P:line(12, 40, 88, 40, 5)
    for _, x in ipairs({ 20, 40, 60, 80 }) do P:rect(x - 4, 42, 8, 38) end
    P:line(10, 84, 90, 84, 7); P:line(6, 94, 94, 94, 6)
end
I.chip = function(P)
    P:rect(22, 22, 56, 56); P:rect(34, 34, 32, 32, "w")
    for _, x in ipairs({ 30, 50, 70 }) do
        P:line(x, 6, x, 20, 5); P:line(x, 80, x, 94, 5)
    end
    for _, y in ipairs({ 30, 50, 70 }) do
        P:line(6, y, 20, y, 5); P:line(80, y, 94, y, 5)
    end
end
I.dots = function(P)
    P:circle(20, 50, 9); P:circle(50, 50, 9); P:circle(80, 50, 9)
end
I.chevron = function(P)
    P:line(30, 12, 70, 50, 8); P:line(70, 50, 30, 88, 8)
end

I.sidebar_hide = function(P)
    P:line(12, 16, 88, 16, 5); P:line(12, 16, 12, 84, 5)
    P:line(12, 84, 88, 84, 5); P:line(88, 16, 88, 84, 5)
    P:line(38, 18, 38, 82, 4)
    P:poly({ 30, 39, 18, 50, 30, 61 })
end
I.sidebar_show = function(P)
    P:line(12, 16, 88, 16, 5); P:line(12, 16, 12, 84, 5)
    P:line(12, 84, 88, 84, 5); P:line(88, 16, 88, 84, 5)
    P:line(38, 18, 38, 82, 4)
    P:poly({ 56, 39, 68, 50, 56, 61 })
end

I.expand = function(P)
    P:line(13, 38, 13, 13, 7); P:line(13, 13, 38, 13, 7)
    P:line(62, 13, 87, 13, 7); P:line(87, 13, 87, 38, 7)
    P:line(13, 62, 13, 87, 7); P:line(13, 87, 38, 87, 7)
    P:line(62, 87, 87, 87, 7); P:line(87, 62, 87, 87, 7)
end
I.minimize = function(P)
    P:line(13, 13, 38, 38, 7); P:line(26, 38, 38, 38, 7); P:line(38, 26, 38, 38, 7)
    P:line(87, 13, 62, 38, 7); P:line(74, 38, 62, 38, 7); P:line(62, 26, 62, 38, 7)
    P:line(13, 87, 38, 62, 7); P:line(26, 62, 38, 62, 7); P:line(38, 74, 38, 62, 7)
    P:line(87, 87, 62, 62, 7); P:line(74, 62, 62, 62, 7); P:line(62, 74, 62, 62, 7)
end

-- Community/plugin shortcuts. These are intentionally generic vector marks
-- (not copied brand artwork) so the icon picker can identify common services.
I.localsend = function(P)
    P:line(18, 34, 79, 34, 7)
    P:poly({ 66, 19, 86, 34, 66, 49 })
    P:line(82, 66, 21, 66, 7)
    P:poly({ 34, 51, 14, 66, 34, 81 })
    P:circle(50, 50, 5, "w")
end
I.zlibrary = function(P)
    P:poly({ 12, 22, 46, 30, 46, 82, 12, 74 })
    P:poly({ 88, 22, 54, 30, 54, 82, 88, 74 })
    P:line(60, 39, 82, 39, 4)
    P:line(82, 39, 60, 65, 4)
    P:line(60, 65, 83, 65, 4)
end
I.simpleui = function(P)
    for _, x in ipairs({ 17, 55 }) do
        for _, y in ipairs({ 17, 55 }) do
            P:rect(x, y, 28, 28)
        end
    end
end
I.syncthing = function(P)
    P:ring(50, 50, 31, 7)
    P:circle(50, 15, 9); P:circle(19, 69, 9); P:circle(81, 69, 9)
    P:line(45, 23, 25, 61, 5, "w")
    P:line(55, 23, 75, 61, 5, "w")
    P:line(29, 69, 71, 69, 5, "w")
end
I.kosync = function(P)
    P:ellipse(48, 57, 31, 19)
    P:circle(34, 45, 15); P:circle(56, 35, 20); P:circle(72, 53, 14)
    P:line(27, 76, 73, 76, 5, "w")
    P:poly({ 66, 67, 80, 76, 66, 85 }, "w")
end
I.calibre = function(P)
    bookRow(P, 14, 25, 72); bookRow(P, 14, 45, 72); bookRow(P, 14, 65, 72)
    P:line(24, 15, 76, 15, 4)
end
I.send_to_kindle = function(P)
    sym_book(P)
    P:poly({ 54, 8, 91, 23, 63, 48, 63, 33, 48, 31 })
    P:line(63, 33, 54, 8, 3, "w")
end
I.opds = function(P)
    P:rect(18, 14, 64, 72)
    for _, y in ipairs({ 31, 49, 67 }) do
        P:circle(30, y, 3, "w")
        P:line(40, y, 72, y, 4, "w")
    end
end
I.dictionary = function(P)
    P:rect(13, 18, 74, 64)
    P:line(50, 18, 50, 82, 4, "w")
    P:line(23, 32, 40, 32, 4, "w")
    P:line(23, 43, 40, 43, 4, "w")
    P:line(60, 32, 77, 32, 4, "w")
    P:line(60, 43, 77, 43, 4, "w")
    P:line(60, 58, 77, 58, 4, "w")
end
I.browser = function(P)
    P:ring(50, 50, 39, 5)
    P:line(12, 50, 88, 50, 4)
    P:ellipse(50, 50, 16, 39, "w")
    P:line(20, 30, 80, 30, 3)
    P:line(20, 70, 80, 70, 3)
end
I.translator = function(P)
    P:rect(12, 20, 76, 60)
    P:line(50, 20, 50, 80, 4, "w")
    P:line(23, 40, 40, 40, 4, "w")
    P:line(63, 39, 80, 39, 4, "w")
    P:line(71, 29, 71, 56, 3, "w")
    P:line(62, 51, 81, 51, 3, "w")
end
I.assistant = function(P)
    P:rect(12, 20, 76, 54)
    P:poly({ 28, 74, 22, 89, 44, 74 })
    sparkle(P, 50, 47, 17, "w")
end
I.plugin_manager = function(P)
    P:rect(25, 12, 50, 76)
    P:rect(39, 25, 22, 22, "w")
    P:rect(39, 55, 22, 22, "w")
    P:line(12, 36, 25, 36, 5)
    P:line(75, 64, 88, 64, 5)
end


-- Embedded vector icon pack supplied for ReadQuest shortcut customization.
-- SVG source is kept as Lua string data and rasterized lazily at the required size.
local PACK_SVG = {
    ['pack_airplane'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 512 512" xmlns="http://www.w3.org/2000/svg"><title>ionicons-v5-a</title><path d="M407.72,208c-2.72,0-14.44.08-18.67.31l-57.77,1.52L198.06,48H135.25l74.59,164.61-97.31,1.44L68.25,160H16.14l20.61,94.18c.15.54.33,1.07.53,1.59a.26.26,0,0,1,0,.15,15.42,15.42,0,0,0-.53,1.58L15.86,352H67.64l45.45-55,96.77,2.17L135.24,464h63l133-161.75,57.77,1.54c4.29.23,16,.31,18.66.31,24.35,0,44.27-3.34,59.21-9.94C492.22,283,496,265.46,496,256,496,225.94,463,208,407.72,208Zm-71.29,87.9v0Z"/></svg>]],
    ['pack_annotations'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path fill="#000" d="M18.13 12L19.39 10.74C19.83 10.3 20.39 10.06 21 10V9L15 3H5C3.89 3 3 3.89 3 5V19C3 20.1 3.89 21 5 21H11V19.13L11.13 19H5V5H12V12H18.13M14 4.5L19.5 10H14V4.5M19.13 13.83L21.17 15.87L15.04 22H13V19.96L19.13 13.83M22.85 14.19L21.87 15.17L19.83 13.13L20.81 12.15C21 11.95 21.33 11.95 21.53 12.15L22.85 13.47C23.05 13.67 23.05 14 22.85 14.19Z"/>
</svg>]],
    ['pack_app_launcher'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
  <path fill-rule="evenodd" d="M4,18 C5.1045695,18 6,18.8954305 6,20 C6,21.1045695 5.1045695,22 4,22 C2.8954305,22 2,21.1045695 2,20 C2,18.8954305 2.8954305,18 4,18 Z M12,18 C13.1045695,18 14,18.8954305 14,20 C14,21.1045695 13.1045695,22 12,22 C10.8954305,22 10,21.1045695 10,20 C10,18.8954305 10.8954305,18 12,18 Z M20,18 C21.1045695,18 22,18.8954305 22,20 C22,21.1045695 21.1045695,22 20,22 C18.8954305,22 18,21.1045695 18,20 C18,18.8954305 18.8954305,18 20,18 Z M4,10 C5.1045695,10 6,10.8954305 6,12 C6,13.1045695 5.1045695,14 4,14 C2.8954305,14 2,13.1045695 2,12 C2,10.8954305 2.8954305,10 4,10 Z M12,10 C13.1045695,10 14,10.8954305 14,12 C14,13.1045695 13.1045695,14 12,14 C10.8954305,14 10,13.1045695 10,12 C10,10.8954305 10.8954305,10 12,10 Z M20,10 C21.1045695,10 22,10.8954305 22,12 C22,13.1045695 21.1045695,14 20,14 C18.8954305,14 18,13.1045695 18,12 C18,10.8954305 18.8954305,10 20,10 Z M4,2 C5.1045695,2 6,2.8954305 6,4 C6,5.1045695 5.1045695,6 4,6 C2.8954305,6 2,5.1045695 2,4 C2,2.8954305 2.8954305,2 4,2 Z M12,2 C13.1045695,2 14,2.8954305 14,4 C14,5.1045695 13.1045695,6 12,6 C10.8954305,6 10,5.1045695 10,4 C10,2.8954305 10.8954305,2 12,2 Z M20,2 C21.1045695,2 22,2.8954305 22,4 C22,5.1045695 21.1045695,6 20,6 C18.8954305,6 18,5.1045695 18,4 C18,2.8954305 18.8954305,2 20,2 Z"/>
</svg>]],
    ['pack_app_menu'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M13 5C13 4.44772 12.5523 4 12 4C11.4477 4 11 4.44772 11 5C11 5.55228 11.4477 6 12 6C12.5523 6 13 5.55228 13 5Z" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M13 12C13 11.4477 12.5523 11 12 11C11.4477 11 11 11.4477 11 12C11 12.5523 11.4477 13 12 13C12.5523 13 13 12.5523 13 12Z" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M13 19C13 18.4477 12.5523 18 12 18C11.4477 18 11 18.4477 11 19C11 19.5523 11.4477 20 12 20C12.5523 20 13 19.5523 13 19Z" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
</svg>]],
    ['pack_archive'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48" fill="none">
  <path
    d="M5 15 24 7l19 8v4H5v-4Zm4 4v19m7-19v19m8-19v19m8-19v19m7-19v19M7 38h34v4H7v-4Zm-3 4h40v4H4v-4Z"
    stroke="#000"
    stroke-width="2"
    stroke-linecap="round"
    stroke-linejoin="round"/>
</svg>]],
    ['pack_atom'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 36 36" version="1.1"  preserveAspectRatio="xMidYMid meet" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>atom-solid</title>
    <path d="M24.23,11.71a39.14,39.14,0,0,0-4.57-3.92,22.86,22.86,0,0,1,3.48-1.72c.32-.12.62-.21.92-.3a2.28,2.28,0,0,0,3.81-.46,3.31,3.31,0,0,1,1.92.84c1.19,1.19,1.22,3.59.1,6.58.49.65.94,1.31,1.35,2,.17-.4.35-.79.49-1.18,1.47-3.85,1.28-7-.53-8.78a5.29,5.29,0,0,0-3.33-1.44,2.29,2.29,0,0,0-4.31.54c-.37.11-.74.22-1.13.37a25.79,25.79,0,0,0-4.57,2.35A26.21,26.21,0,0,0,13.28,4.2c-3.85-1.46-7-1.28-8.77.53C2.85,6.4,2.58,9.17,3.68,12.59a2.28,2.28,0,0,0,1.59,3.67c.32.61.67,1.22,1.06,1.82A25.54,25.54,0,0,0,4,22.66c-1.47,3.84-1.28,7,.53,8.77a5.63,5.63,0,0,0,4.12,1.51,13.34,13.34,0,0,0,4.65-1,26.21,26.21,0,0,0,4.58-2.35A25.79,25.79,0,0,0,22.43,32a14.16,14.16,0,0,0,3.65.9A2.3,2.3,0,0,0,30.46,32a4.55,4.55,0,0,0,.74-.57c1.81-1.81,2-4.93.53-8.77A32.68,32.68,0,0,0,24.23,11.71ZM12.57,30.09c-3,1.15-5.45,1.13-6.65-.08s-1.23-3.62-.07-6.64a22.77,22.77,0,0,1,1.71-3.48,40.19,40.19,0,0,0,3.92,4.56c.43.43.87.85,1.31,1.25q.9-.46,1.83-1.05c-.58-.52-1.16-1-1.72-1.61a34,34,0,0,1-5.74-7.47A2.29,2.29,0,0,0,5.5,11.69h0c-.75-2.5-.62-4.49.43-5.54a3.72,3.72,0,0,1,2.72-.92,11.4,11.4,0,0,1,3.93.84,22.86,22.86,0,0,1,3.48,1.72,39.14,39.14,0,0,0-4.57,3.92c-.44.44-.87.9-1.29,1.36a20.27,20.27,0,0,0,1,1.85c.54-.61,1.09-1.21,1.68-1.8a36.33,36.33,0,0,1,5-4.17,36.88,36.88,0,0,1,4.95,4.17,36.26,36.26,0,0,1,4.17,5,37,37,0,0,1-4.17,5A30.68,30.68,0,0,1,12.57,30.09ZM29.79,30l-.16.13a2.27,2.27,0,0,0-3.5.72,12.57,12.57,0,0,1-3-.77,22,22,0,0,1-3.48-1.72,39.14,39.14,0,0,0,4.57-3.92,38.26,38.26,0,0,0,3.92-4.56,22.88,22.88,0,0,1,1.72,3.48C31,26.39,31,28.81,29.79,30Z" class="clr-i-solid clr-i-solid-path-1"></path><circle cx="17.99" cy="18.07" r="3.3" transform="translate(-2.66 3.11) rotate(-9.22)" class="clr-i-solid clr-i-solid-path-2"></circle>
    <rect x="0" y="0" width="36" height="36" fill-opacity="0"/>
</svg>]],
    ['pack_avatar'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 36 36" version="1.1"  preserveAspectRatio="xMidYMid meet" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>avatar-solid</title>
    <path d="M30.61,24.52a17.16,17.16,0,0,0-25.22,0,1.51,1.51,0,0,0-.39,1v6A1.5,1.5,0,0,0,6.5,33h23A1.5,1.5,0,0,0,31,31.5v-6A1.51,1.51,0,0,0,30.61,24.52Z" class="clr-i-solid clr-i-solid-path-1"></path><circle cx="18" cy="10" r="7" class="clr-i-solid clr-i-solid-path-2"></circle>
    <rect x="0" y="0" width="36" height="36" fill-opacity="0"/>
</svg>]],
    ['pack_blocks'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 36 36" version="1.1"  preserveAspectRatio="xMidYMid meet" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>blocks-group-solid</title>
    <path d="M33.53,18.76,26.6,15.57V6.43A1,1,0,0,0,26,5.53l-7.5-3.45a1,1,0,0,0-.84,0l-7.5,3.45a1,1,0,0,0-.58.91v9.14L2.68,18.76a1,1,0,0,0-.58.91v9.78h0a1,1,0,0,0,.58.91l7.5,3.45a1,1,0,0,0,.84,0l7.08-3.26,7.08,3.26a1,1,0,0,0,.84,0l7.5-3.45a1,1,0,0,0,.58-.91h0V19.67A1,1,0,0,0,33.53,18.76ZM25.61,22,20.5,19.67l5.11-2.35,5.11,2.35Zm-1-6.44-6.44,3V10.87a1,1,0,0,0,.35-.08L24.6,8v7.58ZM18.1,4.08l5.11,2.35L18.1,8.78,13,6.43ZM10.6,17.31l5.11,2.35L10.6,22,5.49,19.67Zm6.5,11.49-6.5,3h0V24.11h0A1,1,0,0,0,11,24l6.08-2.8Zm15,0-6.46,3V24.11A1,1,0,0,0,26,24l6.08-2.8Z" class="clr-i-solid clr-i-solid-path-1"></path>
    <rect x="0" y="0" width="36" height="36" fill-opacity="0"/>
</svg>]],
    ['pack_book_closed'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 36 36" version="1.1"  preserveAspectRatio="xMidYMid meet" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>book-solid</title>
    <rect class="clr-i-solid clr-i-solid-path-1" x="10" y="5.2" width="18" height="1.55"></rect><path class="clr-i-solid clr-i-solid-path-2" d="M29,8H9.86A1.89,1.89,0,0,1,8,6,2,2,0,0,1,9.86,4H29a1,1,0,1,0,0-2H9.86A4,4,0,0,0,6,6a4.14,4.14,0,0,0,0,.49,1,1,0,0,0,0,.24V30a4,4,0,0,0,3.86,4H29a1,1,0,0,0,1-1V9.25s0-.06,0-.09,0-.06,0-.09A1.07,1.07,0,0,0,29,8Z"></path>
    <rect x="0" y="0" width="36" height="36" fill-opacity="0"/>
</svg>]],
    ['pack_book_open'] = [[<?xml version="1.0" encoding="utf-8"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 32 32" version="1.1" xmlns="http://www.w3.org/2000/svg">
<title>book</title>
<path d="M15 25.875v-19.625c0 0-2.688-2.25-6.5-2.25s-6.5 2-6.5 2v19.875c0 0 2.688-1.938 6.5-1.938s6.5 1.938 6.5 1.938zM29 25.875v-19.625c0 0-2.688-2.25-6.5-2.25s-6.5 2-6.5 2v19.875c0 0 2.688-1.938 6.5-1.938s6.5 1.938 6.5 1.938zM31 8h-1v19h-12v1h-5v-1h-12v-19h-1v20h12v1h7.062l-0.062-1h12v-20z"></path>
</svg>]],
    ['pack_bookmark'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="4 0 28 36" version="1.1" preserveAspectRatio="none" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>bookmark-solid</title>
    <path class="clr-i-solid clr-i-solid-path-1" d="M26,2H10A2,2,0,0,0,8,4V31.93a2,2,0,0,0,3.42,1.41l6.54-6.52,6.63,6.6A2,2,0,0,0,28,32V4A2,2,0,0,0,26,2Z"></path>
    <rect x="0" y="0" width="36" height="36" fill-opacity="0"/>
</svg>]],
    ['pack_bookmark_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path fill="#000" d="M17,18L12,15.82L7,18V5H17M17,3H7A2,2 0 0,0 5,5V21L12,18L19,21V5C19,3.89 18.1,3 17,3Z"/>
</svg>]],
    ['pack_bookmark_remove'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="800" height="800" viewBox="4 0 28 36" preserveAspectRatio="none" fill="#000">
  <path d="M26,2H10A2,2,0,0,0,8,4V31.93a2,2,0,0,0,3.42,1.41l6.54-6.52,6.63,6.6A2,2,0,0,0,28,32V4A2,2,0,0,0,26,2Z"/>
  <path d="m7 4 22 28" fill="none" stroke="#fff" stroke-width="4.8" stroke-linecap="round"/>
  <path d="m7 4 22 28" fill="none" stroke="#000" stroke-width="2.4" stroke-linecap="round"/>
</svg>]],
    ['pack_bookshelf'] = [[<?xml version="1.0" encoding="iso-8859-1"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" height="800px" width="800px" version="1.1" id="Layer_1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" 
	 viewBox="0 0 508 508" xml:space="preserve">
<g>
	<g>
		<path d="M493.949,0h-479.8c-7.8,0-14.1,6.3-14.1,14.1v464.1c0,7.8,6.3,14.1,14.1,14.1h24v1.6c0,7.8,6.3,14.1,14.1,14.1
			s14.1-6.3,14.1-14.1v-1.6h375.3v1.6c0,7.8,6.3,14.1,14.1,14.1c7.8,0,14.1-6.3,14.1-14.1v-1.6h24c7.8,0,14.1-6.3,14.1-14.1V14.1
			C508.049,6.3,501.749,0,493.949,0z M479.849,464.1L479.849,464.1h-451.6V337.6h451.6V464.1z M176.649,309.4v-85.5l29.8,85.5
			H176.649z M479.849,309.4L479.849,309.4h-243.5l-34.5-99.2l-25.1,8.7v-7.2h-28.2v97.7h-15.6v-97.7h-28.2v97.7h-15.8v-97.7h-28.2
			v97.7h-32.5V182.9h451.6V309.4z M479.849,154.7L479.849,154.7h-347V57h-28.2v97.7h-15.7V57h-28.2v97.7h-32.5V28.2h451.6V154.7z"/>
	</g>
</g>
</svg>]],
    ['pack_brightness'] = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <circle cx="12" cy="12" r="4" fill="#000"/>
  <path d="M12 1v3m0 16v3M1 12h3m16 0h3M4.2 4.2l2.1 2.1m11.4 11.4 2.1 2.1m0-15.6-2.1 2.1M6.3 17.7l-2.1 2.1" fill="none" stroke="#000" stroke-width="2" stroke-linecap="round"/>
</svg>]],
    ['pack_calculator'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M1 21V3C1 1.89543 1.89543 1 3 1H21C22.1046 1 23 1.89543 23 3V21C23 22.1046 22.1046 23 21 23H3C1.89543 23 1 22.1046 1 21Z" stroke="#000000" stroke-width="1.5"/>
<path d="M15 7L17 7H19" stroke="#000000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M15 15.5H17L19 15.5" stroke="#000000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M15 18.5H17H19" stroke="#000000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M5 7H7M9 7H7M7 7V5M7 7V9" stroke="#000000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M5.58609 18.4142L7.0003 17M8.41452 15.5858L7.0003 17M7.0003 17L5.58609 15.5858M7.0003 17L8.41452 18.4142" stroke="#000000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
</svg>]],
    ['pack_calendar'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg" stroke-width="3" stroke="#000000" fill="none" stroke-linecap="round"><rect x="6" y="10" width="52" height="48" rx="0.5"/><path d="M6 22h52M18 6v8M46 6v8M18 34h4M18 46h4M30 34h4M30 46h4M42 34h4M42 46h4"/></svg>]],
    ['pack_candle'] = [[<?xml version="1.0" encoding="utf-8"?>

<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg version="1.1" id="_x32_" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" 
	 viewBox="0 0 512 512"  xml:space="preserve">
<style type="text/css">
	.st0{fill:#000000;}
</style>
<g>
	<path class="st0" d="M229.874,197.727c-14.948-17.564-8.797-68.324,22.837-68.324c31.632,0,37.803,63.276,16.705,71.186
		c24.164,2.412,56.871-8.846,68.988-56.911C352.013,89.637,314.668,14.499,266.779,0c-16.695,35.588-90.731,56.745-95.788,124.785
		C167.027,177.957,216.683,197.727,229.874,197.727z"/>
	<rect x="207.262" y="224.567" class="st0" width="97.477" height="169.96"/>
	<path class="st0" d="M69.637,412.023C109.726,472.273,178.206,512,256,512c77.794,0,146.274-39.727,186.363-99.977H69.637z"/>
</g>
</svg>]],
    ['pack_close'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none">
  <path d="M5 5L19 19M19 5L5 19" stroke="#000" stroke-width="2" stroke-linecap="round"/>
</svg>]],
    ['pack_close_light'] = [[<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
	<g transform="translate(-3,-3) scale(1.25)">
		<path fill="#000" d="m12 12.708l-5.246 5.246q-.14.14-.344.15t-.364-.15t-.16-.354t.16-.354L11.292 12L6.046 6.754q-.14-.14-.15-.344t.15-.364t.354-.16t.354.16L12 11.292l5.246-5.246q.14-.14.345-.15q.203-.01.363.15t.16.354t-.16.354L12.708 12l5.246 5.246q.14.14.15.345q.01.203-.15.363t-.354.16t-.354-.16z" />
	</g>
</svg>]],
    ['pack_cloud'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 36 36" version="1.1"  preserveAspectRatio="xMidYMid meet" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>cloud-solid</title>
    <path class="clr-i-solid clr-i-solid-path-1" d="M29,16.66a10.07,10.07,0,0,0,.25-2.24A10.19,10.19,0,0,0,8.91,13.36,10,10,0,0,0,1,23.1C1,28.19,5.62,33,10.57,33H27.09C31.28,33,35,29.1,35,24.65A8.29,8.29,0,0,0,29,16.66Z"></path>
    <rect x="0" y="0" width="36" height="36" fill-opacity="0"/>
</svg>]],
    ['pack_compass'] = [[<?xml version="1.0" encoding="iso-8859-1"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">
<svg fill="#000000" version="1.1" id="Capa_1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" 
	 width="800px" height="800px" viewBox="0 0 554.883 554.883"
	 xml:space="preserve">
<g>
	<g>
		<path d="M277.441,554.883c153.227,0,277.442-124.215,277.442-277.442C554.883,124.214,430.668,0,277.441,0
			C124.214,0,0,124.214,0,277.441C0,430.668,124.214,554.883,277.441,554.883z M222.199,222.199l197.022-86.54L332.684,332.68
			l-197.021,86.541L222.199,222.199z"/>
		<circle cx="277.441" cy="274.274" r="31.827"/>
	</g>
</g>
</svg>]],
    ['pack_coverflow'] = [[<?xml version="1.0" encoding="utf-8"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 17 17" version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" class="si-glyph si-glyph-cover-flow">

<title>1192</title>

<defs>

</defs>

<g stroke="none" stroke-width="1" fill="none" fill-rule="evenodd">

<g transform="translate(1.000000, 2.000000)" fill="#000000">

<rect x="4" y="0" width="8" height="12" rx="1" class="si-glyph-fill">

</rect>

<rect x="13" y="2" width="0.916" height="8" rx="0.2" class="si-glyph-fill">

</rect>

<rect x="15" y="0" width="1" height="12" rx="0.2" class="si-glyph-fill">

</rect>

<rect x="2" y="2" width="1" height="8" rx="0.2" class="si-glyph-fill">

</rect>

<rect x="0" y="0" width="0.979" height="11.918" rx="0.2" class="si-glyph-fill">

</rect>

</g>

</g>

</svg>]],
    ['pack_cpu'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 36 36" version="1.1"  preserveAspectRatio="xMidYMid meet" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>cpu-solid</title>
    <path d="M32.2,18.15a.8.8,0,1,0,0-1.6H30v-5.4h2.2a.8.8,0,1,0,0-1.6H30V8.1A2.1,2.1,0,0,0,27.9,6H26.35V3.8a.8.8,0,1,0-1.6,0V6h-5.4V3.8a.8.8,0,1,0-1.6,0V6h-5.4V3.8a.8.8,0,1,0-1.6,0V6H8.1A2.1,2.1,0,0,0,6,8.1V9.55H3.8a.8.8,0,1,0,0,1.6H6v5.4H3.8a.8.8,0,1,0,0,1.6H6v5.4H3.8a.8.8,0,1,0,0,1.6H6V27.9A2.1,2.1,0,0,0,8.1,30h2.65v2.2a.8.8,0,1,0,1.6,0V30h5.4v2.2a.8.8,0,1,0,1.6,0V30h5.4v2.2a.8.8,0,1,0,1.6,0V30H27.9A2.1,2.1,0,0,0,30,27.9V25.15h2.2a.8.8,0,1,0,0-1.6H30v-5.4ZM25,23.81A1.18,1.18,0,0,1,24,25H13V23H23V11h2Z" class="clr-i-solid clr-i-solid-path-1"></path>
    <rect x="0" y="0" width="36" height="36" fill-opacity="0"/>
</svg>]],
    ['pack_database'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 512 512" xmlns="http://www.w3.org/2000/svg"><title>ionicons-v5-l</title><path d="M409.43,389.87C362,410,305.4,421.05,256,421.05s-105.87-11.3-153.44-31.18S48,353.16,48,353.16v38.2c0,31.15,18,43.64,67.32,64.35C153.13,471.59,203.18,480,256,480s102.87-8.41,140.68-24.29C446,435,464,422.51,464,391.36v-38.2S456.86,369.75,409.43,389.87Z"/><path d="M63.69,173.22c11.23,9.84,27.82,19.49,48,27.92,42.48,17.76,96.45,28.37,144.36,28.37s101.88-10.61,144.36-28.37c20.13-8.43,36.72-18.08,47.95-27.92,6.06-5.31,10.85-10.12,13.47-12.85a8,8,0,0,0,2.22-5.54l0-26.06v-.1c-.84-28.79-24.71-54.41-67.21-72.14C358.83,40.71,308.84,32,256,32S153.17,40.71,115.26,56.53C72.85,74.22,49,99.78,48.05,128.5l0,26.33a8,8,0,0,0,2.21,5.54C52.84,163.1,57.62,167.91,63.69,173.22Z"/><path d="M409.43,221.91C365,241,305.4,253.09,256,253.09s-108.87-12.27-153.43-31.18S48,185.2,48,185.2v47.36c.08,7.52,5.5,16.2,15.69,25.13,11.24,9.84,27.82,19.5,48,27.92C154.12,303.38,208.09,314,256,314s101.88-10.6,144.36-28.37c20.13-8.42,36.72-18.08,47.95-27.92,10.25-9,15.68-17.71,15.69-25.27V185.2S453.87,202.82,409.43,221.91Z"/><path d="M409.43,306.38C362,326,305.4,337.56,256,337.56s-109.87-12.8-153.43-31.18S48,269.67,48,269.67v46.25c0,7.55,5.44,16.28,15.69,25.26,11.23,9.84,27.81,19.5,48,27.92,42.48,17.77,96.44,28.37,144.36,28.37s101.88-10.6,144.36-28.37c20.13-8.43,36.72-18.08,47.95-27.92,10.19-8.93,15.61-17.61,15.69-25.13V269.67S456.87,286.76,409.43,306.38Z"/></svg>]],
    ['pack_document'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="2" stroke-linejoin="round">
  <path d="M14 2H4v20h16V8ZM14 2v6h6M8 12h8M8 16h8"/>
</svg>]],
    ['pack_edit'] = [[<svg width="24" height="24" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M22 10.5V12C22 16.714 22 19.0711 20.5355 20.5355C19.0711 22 16.714 22 12 22C7.28595 22 4.92893 22 3.46447 20.5355C2 19.0711 2 16.714 2 12C2 7.28595 2 4.92893 3.46447 3.46447C4.92893 2 7.28595 2 12 2H13.5" stroke="black" stroke-width="1.5" stroke-linecap="round"/>
<path d="M16.652 3.45506L17.3009 2.80624C18.3759 1.73125 20.1188 1.73125 21.1938 2.80624C22.2687 3.88124 22.2687 5.62415 21.1938 6.69914L20.5449 7.34795M16.652 3.45506C16.652 3.45506 16.7331 4.83379 17.9497 6.05032C19.1662 7.26685 20.5449 7.34795 20.5449 7.34795M16.652 3.45506L10.6872 9.41993C10.2832 9.82394 10.0812 10.0259 9.90743 10.2487C9.70249 10.5114 9.52679 10.7957 9.38344 11.0965C9.26191 11.3515 9.17157 11.6225 8.99089 12.1646L8.41242 13.9M20.5449 7.34795L14.5801 13.3128C14.1761 13.7168 13.9741 13.9188 13.7513 14.0926C13.4886 14.2975 13.2043 14.4732 12.9035 14.6166C12.6485 14.7381 12.3775 14.8284 11.8354 15.0091L10.1 15.5876M10.1 15.5876L8.97709 15.9619C8.71035 16.0508 8.41626 15.9814 8.21744 15.7826C8.01862 15.5837 7.9492 15.2897 8.03811 15.0229L8.41242 13.9M10.1 15.5876L8.41242 13.9" stroke="black" stroke-width="1.5"/>
<path d="M16 17H20M18 15V19" stroke="black" stroke-width="1.5" stroke-linecap="round"/>
</svg>]],
    ['pack_education'] = [[<?xml version="1.0" encoding="utf-8"?>

<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg height="800px" width="800px" version="1.1" id="_x32_" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" 
	 viewBox="0 0 512 512"  xml:space="preserve">
<style type="text/css">
	.st0{fill:#000000;}
</style>
<g>
	<path class="st0" d="M505.837,180.418L279.265,76.124c-7.349-3.385-15.177-5.093-23.265-5.093c-8.088,0-15.914,1.708-23.265,5.093
		L6.163,180.418C2.418,182.149,0,185.922,0,190.045s2.418,7.896,6.163,9.627l226.572,104.294c7.349,3.385,15.177,5.101,23.265,5.101
		c8.088,0,15.916-1.716,23.267-5.101l178.812-82.306v82.881c-7.096,0.8-12.63,6.84-12.63,14.138c0,6.359,4.208,11.864,10.206,13.618
		l-12.092,79.791h55.676l-12.09-79.791c5.996-1.754,10.204-7.259,10.204-13.618c0-7.298-5.534-13.338-12.63-14.138v-95.148
		l21.116-9.721c3.744-1.731,6.163-5.504,6.163-9.627S509.582,182.149,505.837,180.418z"/>
	<path class="st0" d="M256,346.831c-11.246,0-22.143-2.391-32.386-7.104L112.793,288.71v101.638
		c0,22.314,67.426,50.621,143.207,50.621c75.782,0,143.209-28.308,143.209-50.621V288.71l-110.827,51.017
		C278.145,344.44,267.25,346.831,256,346.831z"/>
</g>
</svg>]],
    ['pack_filter'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
  <path d="M4 5h16l-6 7v6l-4 2v-8z"/>
</svg>]],
    ['pack_flame'] = [[<?xml version="1.0" encoding="iso-8859-1"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" height="800px" width="800px" version="1.1" id="Capa_1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" 
	 viewBox="0 0 611.999 611.999" xml:space="preserve">
<g>
	<path d="M216.02,611.195c5.978,3.178,12.284-3.704,8.624-9.4c-19.866-30.919-38.678-82.947-8.706-149.952
		c49.982-111.737,80.396-169.609,80.396-169.609s16.177,67.536,60.029,127.585c42.205,57.793,65.306,130.478,28.064,191.029
		c-3.495,5.683,2.668,12.388,8.607,9.349c46.1-23.582,97.806-70.885,103.64-165.017c2.151-28.764-1.075-69.034-17.206-119.851
		c-20.741-64.406-46.239-94.459-60.992-107.365c-4.413-3.861-11.276-0.439-10.914,5.413c4.299,69.494-21.845,87.129-36.726,47.386
		c-5.943-15.874-9.409-43.33-9.409-76.766c0-55.665-16.15-112.967-51.755-159.531c-9.259-12.109-20.093-23.424-32.523-33.073
		c-4.5-3.494-11.023,0.018-10.611,5.7c2.734,37.736,0.257,145.885-94.624,275.089c-86.029,119.851-52.693,211.896-40.864,236.826
		C153.666,566.767,185.212,594.814,216.02,611.195z"/>
</g>
</svg>]],
    ['pack_folder'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 512 512" xmlns="http://www.w3.org/2000/svg"><path d="M464 128H272l-64-64H48C21.49 64 0 85.49 0 112v288c0 26.51 21.49 48 48 48h416c26.51 0 48-21.49 48-48V176c0-26.51-21.49-48-48-48z"/></svg>]],
    ['pack_folder_open'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 512 512" xmlns="http://www.w3.org/2000/svg"><title>ionicons-v5-n</title><path d="M408,96H252.11a23.89,23.89,0,0,1-13.31-4L211,73.41A55.77,55.77,0,0,0,179.89,64H104a56.06,56.06,0,0,0-56,56v24H464C464,113.12,438.88,96,408,96Z"/><path d="M423.75,448H88.25a56,56,0,0,1-55.93-55.15L16.18,228.11l0-.28A48,48,0,0,1,64,176h384.1a48,48,0,0,1,47.8,51.83l0,.28L479.68,392.85A56,56,0,0,1,423.75,448ZM479.9,226.55h0Z"/></svg>]],
    ['pack_font'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path transform="translate(-4.2 -4.2) scale(1.35)" fill="#000" d="M3.275 17.7L7.4 6.7h1.975l4.125 11h-1.9l-.975-2.8h-4.45l-1 2.8zm3.475-4.4h3.275l-1.6-4.55h-.1zm9.875 4.65q-1.275 0-2.025-.687t-.75-1.813q0-1.1.863-1.812t2.212-.713q.575 0 1.125.1t.95.275V13q0-.725-.513-1.175t-1.362-.45q-.575 0-1.05.238t-.825.687l-1.175-.875q.6-.725 1.363-1.075T17.15 10q1.725 0 2.575.813t.85 2.437v4.45H19v-.925h-.1q-.35.575-.95.875t-1.325.3m.3-1.35q.875 0 1.488-.6t.612-1.4q-.35-.2-.837-.312t-.963-.113q-.8 0-1.25.35t-.45.925q0 .5.4.825t1 .325"/>
</svg>]],
    ['pack_footnote'] = [[<?xml version="1.0" encoding="utf-8"?>

<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
    <g>
        <path fill="none" d="M0 0h24v24H0z"/>
        <path d="M11 6v13H9V6H3V4h14v2h-6zm8.55 10.58a.8.8 0 1 0-1.32-.36l-1.154.33A2.001 2.001 0 0 1 19 14a2 2 0 0 1 1.373 3.454L18.744 19H21v1h-4v-1l2.55-2.42z"/>
    </g>
</svg>]],
    ['pack_fullscreen'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path fill="#000" d="M10,21V19H6.41L10.91,14.5L9.5,13.09L5,17.59V14H3V21H10M21,10V3H14V5H17.59L13.09,9.5L14.5,10.91L19,6.41V10H21Z"/>
</svg>]],
    ['pack_fullscreen_exit'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path fill="#000" d="M19.5,3.09L20.91,4.5L16.41,9H20V11H13V4H15V7.59L19.5,3.09M3.09,19.5L7.59,15H4V13H11V20H9V16.41L4.5,20.91L3.09,19.5Z"/>
</svg>]],
    ['pack_globe'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 36 36" version="1.1"  preserveAspectRatio="xMidYMid meet" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>world-solid</title>
    <path d="M10.05,18a20.46,20.46,0,0,0,.62,4.93h6.48V13.45H10.58A20.55,20.55,0,0,0,10.05,18Z" class="clr-i-solid clr-i-solid-path-1"></path><path d="M18.85,13.45v9.48h6.48A20.46,20.46,0,0,0,26,18a20.55,20.55,0,0,0-.52-4.55Z" class="clr-i-solid clr-i-solid-path-2"></path><path d="M18,2A16,16,0,1,0,34,18,16,16,0,0,0,18,2ZM30.22,24.71H26.6a21.8,21.8,0,0,1-3,6,13.86,13.86,0,0,1-3,.92,20.21,20.21,0,0,0,4.18-6.94H18.86v7.15c-.29,0-.57,0-.86,0s-.55,0-.83,0V24.71H11.22a20.21,20.21,0,0,0,4.18,6.95,13.86,13.86,0,0,1-2.94-.9,21.8,21.8,0,0,1-3-6.05H5.78a13.94,13.94,0,0,1-.83-1.81h4A22.2,22.2,0,0,1,8.37,18a21.88,21.88,0,0,1,.48-4.55H4.76a13.88,13.88,0,0,1,.76-1.81H9.33A22.26,22.26,0,0,1,12.61,5a13.86,13.86,0,0,1,2.87-.84,20.13,20.13,0,0,0-4.4,7.45h6.09V4c.28,0,.55,0,.83,0s.58,0,.86,0v7.64h6.09a20.13,20.13,0,0,0-4.39-7.44A13.89,13.89,0,0,1,23.43,5a22.26,22.26,0,0,1,3.27,6.59h3.77a13.89,13.89,0,0,1,.76,1.81H27.17A21.88,21.88,0,0,1,27.66,18a22.2,22.2,0,0,1-.57,4.93h4A13.94,13.94,0,0,1,30.22,24.71Z" class="clr-i-solid clr-i-solid-path-3"></path>
    <rect x="0" y="0" width="36" height="36" fill-opacity="0"/>
</svg>]],
    ['pack_grid'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path fill="#000" d="M3 11h8V3H3m0 18h8v-8H3m10 8h8v-8h-8m0-10v8h8V3"/>
</svg>]],
    ['pack_grid_slide'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 16 16" xmlns="http://www.w3.org/2000/svg" fill="#000000" class="bi bi-file-fill">
  <path fill-rule="evenodd" d="M4 0h8a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V2a2 2 0 0 1 2-2z"/>
</svg>]],
    ['pack_history'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
  <path d="M3 5v5.5h5.5"/><path d="M4.4 14.4a8.3 8.3 0 1 0 2-7.8L3 10.5"/><path d="M12.7 8v5.5l3.6 1.8"/>
</svg>]],
    ['pack_home'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg" stroke-width="3" stroke="#000000" fill="none"><path d="M51.61,25.21,33.2,11.4a2,2,0,0,0-2.4,0L12.39,25.21a2,2,0,0,0-.8,1.6V53.45a2,2,0,0,0,2,2H25a2,2,0,0,0,2-2V45a2,2,0,0,1,2-2h7a2,2,0,0,1,2,2v8.45a2,2,0,0,0,2,2H50.41a2,2,0,0,0,2-2V26.81A2,2,0,0,0,51.61,25.21Z"/></svg>]],
    ['pack_info'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path fill="#000" d="M11 9h2V7h-2m1 13c-4.41 0-8-3.59-8-8s3.59-8 8-8s8 3.59 8 8s-3.59 8-8 8m0-18A10 10 0 0 0 2 12a10 10 0 0 0 10 10a10 10 0 0 0 10-10A10 10 0 0 0 12 2m-1 15h2v-6h-2z"/>
</svg>]],
    ['pack_large_chevron_up'] = [[<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg
   xmlns="http://www.w3.org/2000/svg"
   version="1.1"
   width="96"
   height="48"
   viewBox="0 0 96 48">
    <path
       fill="#000000"
       fill-opacity="1"
       stroke-width="0.205196"
       stroke-linejoin="round"
       d="M 47.999998,18.682479 16.0000002,33.833334 V 29.727073 L 48.000224,14.166666 80,29.727073 v 4.106261 z" />
</svg>]],
    ['pack_library'] = [[<?xml version="1.0" encoding="utf-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="800px" height="800px" viewBox="0 0 36 36" fill="none" stroke="#000000" stroke-width="1.5" stroke-linejoin="round">
    <title>library-line</title>
    <path d="M20.25 13.2l4.25-1.6c.76-.29 1.61.1 1.9.86l6.37 16.8c.29.76-.1 1.61-.86 1.9l-4.25 1.61c-.76.29-1.61-.1-1.9-.86l-5.51-14.54"/>
    <rect x="13.25" y="7.75" width="7" height="24.5" rx="1.25"/>
    <rect x="3.75" y="3.75" width="9.5" height="28.5" rx="1.25"/>
</svg>]],
    ['pack_library_shelves'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path fill="#000" d="M19.5 9V1.5h-3V9h-3V1.5h-3V9h-3V1.5H4.65V9H3v1.5h18V9zm0 4.5h-3V21h-3v-7.5h-3V21h-3v-7.5H4.65V21H3v1.5h18V21h-1.5z"/>
</svg>]],
    ['pack_lightbulb'] = [[<?xml version="1.0" encoding="utf-8"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 32 32" version="1.1" xmlns="http://www.w3.org/2000/svg">
<title>lightbulb</title>
<path d="M20 24.75h-8c-0.69 0-1.25 0.56-1.25 1.25v2c0 0 0 0 0 0 0 0.345 0.14 0.658 0.366 0.885l2 2c0.226 0.226 0.538 0.365 0.883 0.365 0 0 0.001 0 0.001 0h4c0 0 0.001 0 0.002 0 0.345 0 0.657-0.14 0.883-0.365l2-2c0.226-0.226 0.365-0.538 0.365-0.883 0-0.001 0-0.001 0-0.002v0-2c-0.001-0.69-0.56-1.249-1.25-1.25h-0zM18.75 27.482l-1.268 1.268h-2.965l-1.268-1.268v-0.232h5.5zM25.377 6.358c-1.919-3.252-5.328-5.447-9.263-5.644l-0.027-0.001h-0.071c-3.934 0.165-7.338 2.292-9.274 5.423l-0.028 0.049c-1.17 1.687-1.869 3.777-1.869 6.031 0 0.012 0 0.025 0 0.037v-0.002c0.184 2.294 0.923 4.383 2.081 6.176l-0.032-0.052c0.322 0.555 0.664 1.102 1.006 1.646 0.671 0.991 1.314 2.13 1.862 3.322l0.062 0.151c0.194 0.455 0.637 0.768 1.153 0.768 0 0 0.001 0 0.001 0h-0c0.173-0 0.338-0.035 0.489-0.099l-0.008 0.003c0.455-0.194 0.768-0.638 0.768-1.155 0-0.174-0.036-0.34-0.1-0.49l0.003 0.008c-0.669-1.481-1.374-2.739-2.173-3.929l0.060 0.095c-0.327-0.523-0.654-1.044-0.962-1.575-0.939-1.397-1.557-3.083-1.71-4.901l-0.003-0.038c0.019-1.735 0.565-3.338 1.485-4.662l-0.018 0.027c1.512-2.491 4.147-4.17 7.185-4.332l0.022-0.001h0.052c3.071 0.212 5.697 1.934 7.162 4.423l0.023 0.042c0.864 1.293 1.378 2.883 1.378 4.593 0 0.053-0 0.107-0.002 0.16l0-0.008c-0.22 1.839-0.854 3.496-1.807 4.922l0.026-0.041c-0.287 0.487-0.588 0.968-0.889 1.446-0.716 1.066-1.414 2.298-2.020 3.581l-0.074 0.175c-0.067 0.148-0.106 0.321-0.106 0.503 0 0.69 0.56 1.25 1.25 1.25 0.512 0 0.952-0.308 1.146-0.749l0.003-0.008c0.625-1.33 1.264-2.452 1.978-3.52l-0.060 0.096c0.313-0.498 0.625-0.998 0.924-1.502 1.131-1.708 1.891-3.756 2.12-5.961l0.005-0.058c0.003-0.098 0.005-0.213 0.005-0.329 0-2.184-0.654-4.216-1.778-5.91l0.025 0.040zM15.139 5.687c-0.199-0.438-0.633-0.737-1.136-0.737-0.188 0-0.365 0.041-0.525 0.116l0.008-0.003c-2.463 1.415-4.215 3.829-4.711 6.675l-0.008 0.057c-0.011 0.061-0.017 0.132-0.017 0.204 0 0.617 0.447 1.129 1.035 1.231l0.007 0.001c0.063 0.011 0.135 0.018 0.209 0.018h0c0.615-0.001 1.126-0.446 1.23-1.031l0.001-0.008c0.366-2.067 1.575-3.797 3.252-4.852l0.030-0.017c0.437-0.2 0.735-0.634 0.735-1.138 0-0.187-0.041-0.364-0.115-0.523l0.003 0.008z"></path>
</svg>]],
    ['pack_lightning'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 16 16" xmlns="http://www.w3.org/2000/svg" fill="#000000" class="bi bi-lightning-charge-fill">
  <path d="M11.251.068a.5.5 0 0 1 .227.58L9.677 6.5H13a.5.5 0 0 1 .364.843l-8 8.5a.5.5 0 0 1-.842-.49L6.323 9.5H3a.5.5 0 0 1-.364-.843l8-8.5a.5.5 0 0 1 .615-.09z"/>
</svg>]],
    ['pack_lookup_ai'] = [[<?xml version="1.0" encoding="utf-8"?>
<svg width="800px" height="800px" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M10.5 6.5C10.85 10.35 13.65 13.15 17.5 13.5C13.65 13.85 10.85 16.65 10.5 20.5C10.15 16.65 7.35 13.85 3.5 13.5C7.35 13.15 10.15 10.35 10.5 6.5Z" fill="#000000"/>
<path d="M17.75 2.5C17.9 4.15 19.1 5.35 20.75 5.5C19.1 5.65 17.9 6.85 17.75 8.5C17.6 6.85 16.4 5.65 14.75 5.5C16.4 5.35 17.6 4.15 17.75 2.5Z" fill="#000000"/>
</svg>]],
    ['pack_lookup_dictionary'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M12.0393 6.01656C9.5726 6.18879 7.625 8.24439 7.625 10.7549C7.625 13.3782 9.75165 15.5049 12.375 15.5049C14.9984 15.5049 17.125 13.3782 17.125 10.7549C17.125 8.13153 14.9984 6.00488 12.375 6.00488C12.3717 6.00488 12.3684 6.00489 12.3651 6.00489C12.3274 6.00167 12.2891 6 12.25 6C12.1773 6 12.1071 6.00578 12.0393 6.01656ZM10.4183 7.85249C10.1924 8.52871 10.0498 9.3576 10.0108 10.25H8.91115C9.05517 9.25313 9.61933 8.3922 10.4183 7.85249ZM10.044 11.75C10.1073 12.4565 10.2372 13.1094 10.4226 13.6601C9.75575 13.2111 9.25194 12.5386 9.01849 11.75H10.044ZM14.0096 13.8505C14.0107 13.8476 14.0118 13.8447 14.0129 13.8418C14.2328 13.2554 14.3856 12.5359 14.456 11.75H15.7315C15.4623 12.6595 14.8334 13.4146 14.0096 13.8505ZM12.949 11.75C12.8843 12.3676 12.7625 12.9043 12.6084 13.3151C12.4911 13.6278 12.3696 13.8288 12.2727 13.9381C12.2645 13.9473 12.2569 13.9554 12.25 13.9626C12.2431 13.9554 12.2355 13.9473 12.2273 13.9381C12.1304 13.8288 12.0089 13.6278 11.8916 13.3151C11.7375 12.9043 11.6157 12.3676 11.551 11.75H12.949ZM12.9875 10.25H11.5125C11.5542 9.42163 11.6973 8.70308 11.8916 8.18492C12.0089 7.87219 12.1304 7.67121 12.2273 7.56189C12.2355 7.55267 12.2431 7.54456 12.25 7.53743C12.2569 7.54456 12.2645 7.55267 12.2727 7.56189C12.3696 7.67121 12.4911 7.87219 12.6084 8.18492C12.8027 8.70308 12.9458 9.42163 12.9875 10.25ZM14.4892 10.25C14.4465 9.27176 14.2792 8.36984 14.0142 7.66168C14.9796 8.17434 15.6764 9.12572 15.8389 10.25H14.4892ZM12.3075 7.48948C12.3079 7.48922 12.3075 7.48953 12.3075 7.48948C12.3075 7.48935 12.3061 7.48991 12.3034 7.49154C12.305 7.49088 12.3068 7.48985 12.3075 7.48948ZM12.194 7.49035C12.1946 7.49068 12.1955 7.49109 12.1966 7.49154C12.1939 7.48991 12.1925 7.48935 12.1925 7.48948C12.1925 7.48955 12.193 7.48987 12.194 7.49035Z" fill="#000000"/>
<path d="M6.5 2C5.11929 2 4 3.11929 4 4.5V19.5C4 20.8807 5.11929 22 6.5 22H19.75C20.1642 22 20.5 21.6642 20.5 21.25C20.5 20.8358 20.1642 20.5 19.75 20.5H6.5C5.94772 20.5 5.5 20.0523 5.5 19.5H19.75C20.1642 19.5 20.5 19.1642 20.5 18.75V4.5C20.5 3.11929 19.3807 2 18 2H6.5ZM19 4.5V18H5.5V4.5C5.5 3.94772 5.94772 3.5 6.5 3.5H18C18.5523 3.5 19 3.94772 19 4.5Z" fill="#000000"/>
</svg>]],
    ['pack_lookup_extend'] = [[<?xml version="1.0" encoding="utf-8"?>

<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 48 48" xmlns="http://www.w3.org/2000/svg">
  <title>expand-horizontal</title>
  <g id="Layer_2" data-name="Layer 2">
    <g id="invisible_box" data-name="invisible box">
      <rect width="48" height="48" fill="none"/>
    </g>
    <g id="Q3_icons" data-name="Q3 icons">
      <g>
        <path d="M30.6,28.6a1.9,1.9,0,0,0,.2,3,2.1,2.1,0,0,0,2.7-.2l5.9-6a1.9,1.9,0,0,0,0-2.8l-5.9-6a2.1,2.1,0,0,0-2.7-.2,1.9,1.9,0,0,0-.2,3L33.2,22H14.8l2.6-2.6a1.9,1.9,0,0,0-.2-3,2.1,2.1,0,0,0-2.7.2l-5.9,6a1.9,1.9,0,0,0,0,2.8l5.9,6a2.1,2.1,0,0,0,2.7.2,1.9,1.9,0,0,0,.2-3L14.8,26H33.2Z"/>
        <path d="M42,6V42a2,2,0,0,0,4,0V6a2,2,0,0,0-4,0Z"/>
        <path d="M6,42V6A2,2,0,0,0,2,6V42a2,2,0,0,0,4,0Z"/>
      </g>
    </g>
  </g>
</svg>]],
    ['pack_lookup_highlight'] = [[<?xml version="1.0" encoding="UTF-8"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 512 512" version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>highlight</title>
    <g id="Page-1" stroke="none" stroke-width="1" fill="none" fill-rule="evenodd">
        <g id="drop" fill="#000000" transform="translate(64.000000, 44.956885)">
            <path d="M405.333333,381.709781 L362.666667,424.376448 L85.3333333,424.376448 L128,381.709781 L405.333333,381.709781 Z M282.327442,7.10542736e-15 L403.006999,120.679557 L384.970948,143.928809 L352.415716,185.42913 L333.317316,209.393653 L316.302987,230.396289 L304.909911,244.204529 L291.542704,260.023864 L282.884971,269.944627 L275.399527,278.199329 L269.086373,284.787971 L254.094195,299.615469 L223.246131,330.913053 L206.971557,347.655494 L201.097332,347.365048 L194.94444,347.269241 C184.457401,347.271762 172.809254,348.085275 160,349.709781 L151.970104,350.837434 L144.123951,352.129117 L136.61735,353.518237 L126.334944,355.638938 L106.666667,360.376448 L42.6666667,392.376448 L1.42108547e-14,403.043115 L10.6666667,360.376448 L42.6666667,296.376448 L43.6781629,293.970042 L45.4668727,289.038094 L46.9677202,284.280153 L48.6019332,278.358143 C50.270448,271.857501 51.9932963,263.626067 53.3333333,253.709781 C55.8645145,234.979019 56.7941068,216.011107 56.1221103,196.806047 L59.4284876,193.08414 L62.8024546,189.492637 L78.5389897,173.389008 L116.39305,135.764502 L128.060065,124.568671 L141.033549,112.687653 L152.352994,102.689504 L164.50858,92.2528346 L177.500305,81.3776459 L191.328171,70.0639374 L205.992177,58.3117091 L229.55595,39.8611422 L246.310307,27.0126145 L263.900804,13.7255671 L282.327442,7.10542736e-15 Z M98.2491614,232.79585 C97.9559598,237.447641 97.5768923,242.08805 97.1119193,246.716812 L95.6156779,259.423605 C94.6195581,266.7949 93.4216694,273.638856 92.0665399,279.972262 L87.7883357,298.089846 L106.435281,315.212199 L124.845508,312.355266 C135.006153,310.301434 145.001214,308.603546 154.631889,307.382156 C160.282804,306.665491 165.770852,306.085382 171.099187,305.644179 L98.2491614,232.79585 Z M278.293333,56.312448 L272.274533,60.8697171 L247.868843,79.6578618 L232.674928,91.6054817 L218.346317,103.086115 L204.887227,114.094629 L192.302682,124.624617 L180.598706,134.668 L169.782552,144.214456 L156.548615,156.344005 L146.471044,166.026008 L119.059,193.266 L209.655,283.862 L215.23475,278.178375 L234.212668,259.239604 L238.2793,255.269016 L243.792887,249.538123 L250.73823,241.890545 L258.952887,232.48574 L271.99948,217.050376 L283.149955,203.53887 L299.950576,182.802205 L318.845645,159.094841 L346.197333,124.216448 L278.293333,56.312448 Z" id="Combined-Shape">

</path>
        </g>
    </g>
</svg>]],
    ['pack_lookup_search'] = [[<?xml version="1.0" encoding="UTF-8"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 512 512" version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>search</title>
    <g id="Page-1" stroke="none" stroke-width="1" fill="none" fill-rule="evenodd">
        <g id="Shape" fill="#000000" transform="translate(42.666667, 42.666667)">
            <path d="M426.630187,396.463573 L305.314987,275.148373 C327.799467,246.239573 341.333333,210.04032 341.333333,170.666667 C341.333333,76.56256 264.770773,-7.10542736e-15 170.666667,-7.10542736e-15 C76.56256,-7.10542736e-15 7.10542736e-15,76.56256 7.10542736e-15,170.666667 C7.10542736e-15,264.770773 76.56256,341.333333 170.666667,341.333333 C210.04032,341.333333 246.239573,327.799467 275.148373,305.3152 L396.463573,426.6304 L426.630187,396.463573 Z M170.666667,298.666667 C100.083413,298.666667 42.6666667,241.24992 42.6666667,170.666667 C42.6666667,100.083413 100.083413,42.6666667 170.666667,42.6666667 C241.24992,42.6666667 298.666667,100.083413 298.666667,170.666667 C298.666667,241.24992 241.24992,298.666667 170.666667,298.666667 Z">

</path>
        </g>
    </g>
</svg>]],
    ['pack_lookup_translate'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M12.913 17H20.087M12.913 17L11 21M12.913 17L15.7783 11.009C16.0092 10.5263 16.1246 10.2849 16.2826 10.2086C16.4199 10.1423 16.5801 10.1423 16.7174 10.2086C16.8754 10.2849 16.9908 10.5263 17.2217 11.009L20.087 17M20.087 17L22 21M2 5H8M8 5H11.5M8 5V3M11.5 5H14M11.5 5C11.0039 7.95729 9.85259 10.6362 8.16555 12.8844M10 14C9.38747 13.7248 8.76265 13.3421 8.16555 12.8844M8.16555 12.8844C6.81302 11.8478 5.60276 10.4266 5 9M8.16555 12.8844C6.56086 15.0229 4.47143 16.7718 2 18" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
</svg>]],
    ['pack_lookup_vocab'] = [[<?xml version="1.0" encoding="utf-8"?>

<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
    <g>
        <path fill="none" d="M0 0H24V24H0z"/>
        <path d="M11 2c4.068 0 7.426 3.036 7.934 6.965l2.25 3.539c.148.233.118.58-.225.728L19 14.07V17c0 1.105-.895 2-2 2h-1.999L15 22H6v-3.694c0-1.18-.436-2.297-1.244-3.305C3.657 13.631 3 11.892 3 10c0-4.418 3.582-8 8-8zm0 2c-3.314 0-6 2.686-6 6 0 1.385.468 2.693 1.316 3.75C7.41 15.114 8 16.667 8 18.306V20h5l.002-3H17v-4.248l1.55-.664-1.543-2.425-.057-.442C16.566 6.251 14.024 4 11 4zm0 3c.552 0 1 .448 1 1v1h1c.552 0 1 .448 1 1s-.448 1-1 1h-1v1c0 .552-.448 1-1 1s-1-.448-1-1v-1.001L9 11c-.552 0-1-.448-1-1s.448-1 1-1l1-.001V8c0-.552.448-1 1-1z"/>
    </g>
</svg>]],
    ['pack_lookup_vocab_remove'] = [[<?xml version="1.0" encoding="utf-8"?>

<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
    <g>
        <path fill="none" d="M0 0H24V24H0z"/>
        <path d="M11 2c4.068 0 7.426 3.036 7.934 6.965l2.25 3.539c.148.233.118.58-.225.728L19 14.07V17c0 1.105-.895 2-2 2h-1.999L15 22H6v-3.694c0-1.18-.436-2.297-1.244-3.305C3.657 13.631 3 11.892 3 10c0-4.418 3.582-8 8-8zm0 2c-3.314 0-6 2.686-6 6 0 1.385.468 2.693 1.316 3.75C7.41 15.114 8 16.667 8 18.306V20h5l.002-3H17v-4.248l1.55-.664-1.543-2.425-.057-.442C16.566 6.251 14.024 4 11 4zm-2 5c-.552 0-1 .448-1 1s.448 1 1 1h4c.552 0 1-.448 1-1s-.448-1-1-1z"/>
    </g>
</svg>]],
    ['pack_lookup_wikipedia'] = [[<?xml version="1.0" encoding="utf-8"?>

<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 50.8 50.8" xmlns="http://www.w3.org/2000/svg">

<g style="display:inline">

<g style="display:inline;stroke-width:.879477">

<path d="m35.684 49.707 39.875 89.56 47.62-89.56" style="fill:none;stroke:#000000;stroke-width:10.8109;stroke-linecap:round;stroke-linejoin:round;stroke-miterlimit:4;stroke-dasharray:none;stroke-opacity:1" transform="matrix(.29284 0 0 .29453 -2.8 -1.01)"/>

<path d="m79.2 49.707 43.933 89.56 38.627-89.56" style="fill:none;stroke:#000000;stroke-width:10.8109;stroke-linecap:round;stroke-linejoin:round;stroke-miterlimit:4;stroke-dasharray:none;stroke-opacity:1" transform="matrix(.29284 0 0 .29453 -2.8 -1.01)"/>

<path d="M25.998 49.707h23.746" style="fill:none;stroke:#000000;stroke-width:8.3921;stroke-linecap:round;stroke-linejoin:round;stroke-miterlimit:4;stroke-dasharray:none;stroke-opacity:1" transform="matrix(.37724 0 0 .37942 -6.637 -5.23)"/>

<path d="M71.033 49.707h19.815" style="fill:none;stroke:#000000;stroke-width:8.30325;stroke-linecap:round;stroke-linejoin:round;stroke-miterlimit:4;stroke-dasharray:none;stroke-opacity:1" transform="matrix(.38128 0 0 .38348 -10.469 -5.431)"/>

<path d="M115.277 49.707h17.031" style="fill:none;stroke:#000000;stroke-width:8.41527;stroke-linecap:round;stroke-linejoin:round;stroke-miterlimit:4;stroke-dasharray:none;stroke-opacity:1" transform="matrix(.3762 0 0 .37838 -13.313 -5.152)"/>

<path d="M152.151 49.707h20.116" style="fill:none;stroke:#000000;stroke-width:10.4052;stroke-linecap:round;stroke-linejoin:round;stroke-miterlimit:4;stroke-dasharray:none;stroke-opacity:1" transform="matrix(.30426 0 0 .30602 -4.784 -1.58)"/>

</g>

</g>

</svg>]],
    ['pack_moon_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path fill="#000" d="M9.37,5.51C9.19,6.15,9.1,6.82,9.1,7.5c0,4.08,3.32,7.4,7.4,7.4c0.68,0,1.35-0.09,1.99-0.27C17.45,17.19,14.93,19,12,19 c-3.86,0-7-3.14-7-7C5,9.07,6.81,6.55,9.37,5.51z M12,3c-4.97,0-9,4.03-9,9s4.03,9,9,9s9-4.03,9-9c0-0.46-0.04-0.92-0.1-1.36 c-0.98,1.37-2.58,2.26-4.4,2.26c-2.98,0-5.4-2.42-5.4-5.4c0-1.81,0.89-3.42,2.26-4.4C12.92,3.04,12.46,3,12,3L12,3z"/>
</svg>]],
    ['pack_more_vertical'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <circle cx="12" cy="6" r="1.5" fill="#000"/>
  <circle cx="12" cy="12" r="1.5" fill="#000"/>
  <circle cx="12" cy="18" r="1.5" fill="#000"/>
</svg>]],
    ['pack_network'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 36 36" version="1.1"  preserveAspectRatio="xMidYMid meet" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>network-globe-solid</title>
    <path d="M26.58,32h-18a1,1,0,1,0,0,2h18a1,1,0,0,0,0-2Z" class="clr-i-solid clr-i-solid-path-1"></path><path d="M14.72,9.87a2.25,2.25,0,0,1-.47,1.77,16,16,0,0,0,4.93,5.23c.34.23.69.43,1,.63a2.28,2.28,0,0,1,2.58-.57,16.9,16.9,0,0,0,3.11-7A17,17,0,0,0,14.72,9.87Z" class="clr-i-solid clr-i-solid-path-2"></path><path d="M17.75,2a14,14,0,0,0-14,14c0,.45,0,.89.07,1.33l0,0h0A14,14,0,1,0,17.75,2ZM28.1,21.09a17.41,17.41,0,0,1-4.32-.56,2.29,2.29,0,0,1-3,.62,18.43,18.43,0,0,1-7,3.5,2.34,2.34,0,0,1-1.57,1.79l-.29.06a11.93,11.93,0,0,1-3.39-2.8l.66,0a2.33,2.33,0,0,1,4.37-.58A16.94,16.94,0,0,0,19.78,20a2.32,2.32,0,0,1-.18-1.17c-.42-.24-.84-.49-1.25-.76A17.53,17.53,0,0,1,13,12.47a2.31,2.31,0,0,1-2.28-.63,27.31,27.31,0,0,0-5,4.74c0-.2,0-.39,0-.57a12,12,0,0,1,.14-1.73,18.75,18.75,0,0,1,4.2-3.8,2.28,2.28,0,0,1,1.1-2.25c-.12-.43-.24-.86-.33-1.3,0-.14,0-.29-.11-.64a12,12,0,0,1,1.37-.87c.1.59.14.9.21,1.21s.2.85.32,1.27l.25,0A2.33,2.33,0,0,1,14,8.53a18.51,18.51,0,0,1,12.11-.07c0-.32,0-.65,0-1h0a12,12,0,0,1,2.62,3.85h0q-.73-.43-1.48-.78a18.4,18.4,0,0,1-3.39,7.37,2.33,2.33,0,0,1,.33,1.19,22,22,0,0,0,5,.45,11.88,11.88,0,0,1-.61,1.53Z" class="clr-i-solid clr-i-solid-path-3"></path>
    <rect x="0" y="0" width="36" height="36" fill-opacity="0"/>
</svg>]],
    ['pack_page'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="2">
  <rect x="4" y="2" width="16" height="20" rx="1"/>
  <path d="M8 7h8M8 11h8M8 15h8M8 19h5"/>
</svg>]],
    ['pack_paint_palette'] = [[<svg width="24" height="24" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M2 12.0261C2 17.1723 5.86713 21.413 10.8468 21.9863C11.5816 22.0709 12.2938 21.7576 12.8168 21.2333C13.4703 20.5781 13.4703 19.5159 12.8168 18.8607C12.2938 18.3364 11.8674 17.5541 12.2619 16.9268C13.8385 14.4192 22 20.178 22 12.0261C22 6.48884 17.5228 2 12 2C6.47715 2 2 6.48884 2 12.0261Z" stroke="black" stroke-width="1.5"/>
<circle cx="17.5" cy="11.5" r="1.5" stroke="black" stroke-width="1.5"/>
<circle cx="6.5" cy="11.5" r="1.5" stroke="black" stroke-width="1.5"/>
<path d="M11.085 7C11.085 7.82843 10.4134 8.5 9.58502 8.5C8.75659 8.5 8.08502 7.82843 8.08502 7C8.08502 6.17157 8.75659 5.5 9.58502 5.5C10.4134 5.5 11.085 6.17157 11.085 7Z" stroke="black" stroke-width="1.5"/>
<path d="M16 7C16 7.82843 15.3284 8.5 14.5 8.5C13.6716 8.5 13 7.82843 13 7C13 6.17157 13.6716 5.5 14.5 5.5C15.3284 5.5 16 6.17157 16 7Z" stroke="black" stroke-width="1.5"/>
</svg>]],
    ['pack_pie_chart'] = [[<?xml version="1.0" encoding="utf-8"?>

<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 32 32" version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
<g id="icomoon-ignore">
</g>
<path d="M29.328 16c0-7.181-5.682-13.034-12.796-13.315v-0.014h-1.066v0.014c-7.113 0.28-12.795 6.133-12.795 13.315 0 7.362 5.967 13.328 13.328 13.328 2.586 0 4.997-0.739 7.042-2.013l0.007 0.010 0.397-0.27c0.005-0.003 0.009-0.006 0.014-0.009l0.472-0.32-0.007-0.010c3.279-2.428 5.405-6.323 5.405-10.717zM27.218 11.057l-10.685 4.163v-11.468c4.774 0.206 8.848 3.153 10.685 7.305zM16 28.262c-6.761 0-12.262-5.5-12.262-12.262 0-6.582 5.214-11.968 11.729-12.248v12.412l6.973 10.265c-1.873 1.16-4.079 1.833-6.44 1.833zM23.321 25.831l-6.505-9.577 10.788-4.204c0.424 1.24 0.657 2.568 0.657 3.95 0 4.019-1.944 7.593-4.941 9.831z" fill="#000000">

</path>
</svg>]],
    ['pack_pin'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="-160 -160 2240 2240" xmlns="http://www.w3.org/2000/svg">
    <path d="M1154.976 0 988.342 166.52c-60.448 60.447-63.436 153.418-15.4 220.646L670.359 689.751c-4.022 4.022-6.55 8.964-9.079 13.79-147.212-61.022-328.671-34.246-444.626 81.709l-98.027 98.141 418.31 418.195-520.129 520.129c-22.41 22.409-22.41 58.724 0 81.248 11.262 11.147 25.972 16.778 40.682 16.778s29.42-5.63 40.567-16.778l520.128-520.129 418.195 418.31 98.142-98.142c75.962-75.847 117.793-176.862 117.793-284.313 0-56.195-12.067-110.208-33.787-160.198 2.758-1.839 5.861-2.988 8.275-5.516l303.963-303.964c29.19 21.145 63.896 33.097 100.67 33.097 46.083 0 89.293-17.928 121.93-50.565L1920 764.909 1154.976 0Z" fill-rule="evenodd"/>
</svg>]],
    ['pack_pin_remove'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="800" height="800" viewBox="-160 -160 2240 2240" fill="#000">
  <path d="M1154.976 0 988.342 166.52c-60.448 60.447-63.436 153.418-15.4 220.646L670.359 689.751c-4.022 4.022-6.55 8.964-9.079 13.79-147.212-61.022-328.671-34.246-444.626 81.709l-98.027 98.141 418.31 418.195-520.129 520.129c-22.41 22.409-22.41 58.724 0 81.248 11.262 11.147 25.972 16.778 40.682 16.778s29.42-5.63 40.567-16.778l520.128-520.129 418.195 418.31 98.142-98.142c75.962-75.847 117.793-176.862 117.793-284.313 0-56.195-12.067-110.208-33.787-160.198 2.758-1.839 5.861-2.988 8.275-5.516l303.963-303.964c29.19 21.145 63.896 33.097 100.67 33.097 46.083 0 89.293-17.928 121.93-50.565L1920 764.909 1154.976 0Z"/>
  <path d="m160 160 1600 1600" fill="none" stroke="#fff" stroke-width="260" stroke-linecap="round"/>
  <path d="m160 160 1600 1600" fill="none" stroke="#000" stroke-width="130" stroke-linecap="round"/>
</svg>]],
    ['pack_plus'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M4 12H20M12 4V20" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
</svg>]],
    ['pack_profiles'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="2">
  <path d="M2 5h4m6 0h10M2 12h10m6 0h4M2 19h4m6 0h10"/>
  <circle cx="9" cy="5" r="3"/>
  <circle cx="15" cy="12" r="3"/>
  <circle cx="9" cy="19" r="3"/>
</svg>]],
    ['pack_quick_aa'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 15 15" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path
    fill-rule="evenodd"
    clip-rule="evenodd"
    d="M3.6255 2.75C3.83478 2.75 4.02192 2.88034 4.09448 3.07664L7.16985 11.3962C7.2656 11.6552 7.13324 11.9428 6.87423 12.0386C6.61522 12.1343 6.32763 12.002 6.23188 11.7429L5.22387 9.01603H2.02712L1.01911 11.7429C0.923362 12.002 0.635774 12.1343 0.376762 12.0386C0.117749 11.9428 -0.0146052 11.6552 0.0811401 11.3962L3.15651 3.07664C3.22908 2.88034 3.41621 2.75 3.6255 2.75ZM3.6255 4.69207L4.90966 8.16603H2.34133L3.6255 4.69207ZM11.3719 2.75C11.5811 2.75 11.7683 2.88034 11.8408 3.07664L14.9162 11.3962C15.012 11.6552 14.8796 11.9428 14.6206 12.0386C14.3616 12.1343 14.074 12.002 13.9782 11.7429L12.9702 9.01603H9.77348L8.76547 11.7429C8.66972 12.002 8.38213 12.1343 8.12312 12.0386C7.86411 11.9428 7.73175 11.6552 7.8275 11.3962L10.9029 3.07664C10.9754 2.88034 11.1626 2.75 11.3719 2.75ZM11.3719 4.69207L12.656 8.16603H10.0877L11.3719 4.69207Z"
    fill="#000000"
  />
</svg>]],
    ['pack_quick_battery'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 56 56" xmlns="http://www.w3.org/2000/svg"><g transform="rotate(-90, 28, 28)"><path d="M 9.4633 42.0000 L 40.8481 42.0000 C 43.8786 42.0000 46.4304 41.7165 48.2379 39.9089 C 50.0457 38.1013 50.2935 35.5848 50.2935 32.5545 L 50.2935 23.4633 C 50.2935 20.4329 50.0457 17.8987 48.2379 16.1089 C 46.4127 14.3013 43.8786 14.0000 40.8481 14.0000 L 9.4101 14.0000 C 6.4329 14.0000 3.8810 14.3013 2.0734 16.1089 C .2658 17.9164 0 20.4329 0 23.4101 L 0 32.5545 C 0 35.5848 .2658 38.1190 2.0734 39.9089 C 3.8810 41.7165 6.4329 42.0000 9.4633 42.0000 Z M 8.9671 39.1468 C 7.1418 39.1468 5.2279 38.8987 4.1646 37.8355 C 3.0835 36.7544 2.8532 34.8759 2.8532 33.0506 L 2.8532 23.0202 C 2.8532 21.1595 3.0835 19.2456 4.1468 18.1823 C 5.2279 17.1013 7.1595 16.8532 9.0203 16.8532 L 41.3442 16.8532 C 43.1520 16.8532 45.0836 17.1190 46.1470 18.1823 C 47.2278 19.2633 47.4405 21.1418 47.4405 22.9671 L 47.4405 33.0506 C 47.4405 34.8759 47.2100 36.7544 46.1470 37.8355 C 45.0836 38.9165 43.1520 39.1468 41.3442 39.1468 Z M 8.6126 36.7367 L 41.6988 36.7367 C 43.0101 36.7367 43.7367 36.5595 44.3036 36.0101 C 44.8709 35.4430 45.0302 34.6988 45.0302 33.4051 L 45.0302 22.6127 C 45.0302 21.3013 44.8531 20.5747 44.3036 20.0076 C 43.7367 19.4405 43.0101 19.2810 41.6988 19.2810 L 8.6126 19.2810 C 7.3013 19.2810 6.5747 19.4405 6.0076 20.0076 C 5.4405 20.5747 5.2810 21.3013 5.2810 22.6127 L 5.2810 33.4051 C 5.2810 34.6988 5.4405 35.4430 6.0076 36.0101 C 6.5747 36.5595 7.3013 36.7367 8.6126 36.7367 Z M 52.7216 32.4835 C 54.1214 32.3949 56 30.6051 56 27.8937 C 56 25.2000 54.1214 23.4101 52.7216 23.3215 Z"/></g></svg>]],
    ['pack_quick_bluetooth'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M7 17L17 7L12 2V22L17 17L7 7" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
</svg>]],
    ['pack_quick_calibre'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M9.07103 10.4277H6.35668C5.60714 10.4277 4.99951 11.0354 4.99951 11.7849V40.2855C4.99951 41.0351 5.60714 41.6427 6.35668 41.6427H9.07103C9.82058 41.6427 10.4282 41.0351 10.4282 40.2855V11.7849C10.4282 11.0354 9.82058 10.4277 9.07103 10.4277Z" stroke="black" stroke-width="2.71435" stroke-linejoin="round"/>
<path d="M11.7852 21.2832H22.6425M11.7852 36.2121H22.6425" stroke="black" stroke-width="2.71435" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M21.2854 15.8574H13.1423C12.3928 15.8574 11.7852 16.465 11.7852 17.2146V40.2865C11.7852 41.0361 12.3928 41.6437 13.1423 41.6437H21.2854C22.0349 41.6437 22.6425 41.0361 22.6425 40.2865V17.2146C22.6425 16.465 22.0349 15.8574 21.2854 15.8574Z" stroke="black" stroke-width="2.71435" stroke-linejoin="round"/>
<path d="M30.7859 6.35742H25.3572C24.6076 6.35742 24 6.96505 24 7.71459V40.2867C24 41.0363 24.6076 41.6439 25.3572 41.6439H30.7859C31.5354 41.6439 32.143 41.0363 32.143 40.2867V7.71459C32.143 6.96505 31.5354 6.35742 30.7859 6.35742Z" stroke="black" stroke-width="2.71435" stroke-linejoin="round"/>
<path d="M38.1192 10.4369L34.6924 10.7974C33.7491 10.8966 33.0655 11.7788 33.1715 12.7568L36.1335 40.0351C36.2404 41.0131 37.098 41.7316 38.0412 41.6332L41.4681 41.2727C42.4113 41.1735 43.095 40.2913 42.9889 39.3133L40.0311 12.0392C39.92 11.0569 39.0625 10.3376 38.1192 10.4369Z" stroke="black" stroke-width="2.71435" stroke-linejoin="round"/>
</svg>]],
    ['pack_quick_calibre_dark'] = [[<svg width="48" height="48" viewBox="0 0 48 48" xmlns="http://www.w3.org/2000/svg">

  <!-- Book 1 -->
  <rect x="2" y="4" width="10" height="40" rx="2" fill="black"/>
  <rect x="2" y="10" width="10" height="1.5" fill="white" opacity="0.6"/>
  <rect x="2" y="36" width="10" height="1.5" fill="white" opacity="0.6"/>

  <!-- Book 2 -->
  <rect x="14" y="6" width="10" height="38" rx="2" fill="black"/>
  <rect x="14" y="20" width="10" height="1.5" fill="white" opacity="0.6"/>

  <!-- Book 3 (corrected tilt: leans left) -->
  <g transform="rotate(-8 31 24)">
    <rect x="26" y="4" width="10" height="40" rx="2" fill="black"/>
    <rect x="26" y="4" width="10" height="2" fill="white" opacity="0.5"/>
    <rect x="26" y="42" width="10" height="2" fill="white" opacity="0.5"/>
  </g>

  <!-- Book 4 -->
  <g transform="rotate(-12 40 28)">
    <rect x="36" y="10" width="10" height="34" rx="2" fill="black"/>
    <path d="M40 10V28L42 25L44 28V10Z" fill="white"/>
  </g>

</svg>]],
    ['pack_quick_chess'] = [[<?xml version="1.0" encoding="utf-8"?>

<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg height="800px" width="800px" version="1.1" id="_x32_" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" 
	 viewBox="0 0 512 512"  xml:space="preserve">
<style type="text/css">
	.st0{fill:#000000;}
</style>
<g>
	<path class="st0" d="M256,161.408c44.568,0,80.71-36.13,80.71-80.698C336.71,36.142,300.567,0,256,0
		c-44.568,0-80.698,36.142-80.698,80.71C175.302,125.278,211.431,161.408,256,161.408z"/>
	<path class="st0" d="M113.114,431.973h285.783c0,0,16.267-3.756,16.267-22.57c0-28.216-50.702-46.641-63.92-56.664
		c-61.577-46.726-57.334-145.58,18.023-145.58v-29.74H142.745v29.74c75.345,0,79.588,98.854,18.01,145.58
		c-13.218,10.023-63.92,28.448-63.92,56.664C96.836,428.217,113.114,431.973,113.114,431.973z"/>
	<polygon class="st0" points="113.114,451.8 97.544,478.028 97.544,512 414.456,512 414.456,478.028 398.897,451.8 	"/>
</g>
</svg>]],
    ['pack_quick_cloud'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M4.73291 30.2856C4.73291 32.3316 5.5457 34.2938 6.99247 35.7406C8.43924 37.1874 10.4015 38.0002 12.4475 38.0002H33.6627C34.9291 37.9897 36.181 37.7298 37.3469 37.2355C38.5129 36.7412 39.57 36.022 40.4581 35.1191C41.3461 34.2162 42.0476 33.1473 42.5225 31.9733C42.9974 30.7993 43.2364 29.5432 43.2259 28.2769C43.2154 27.0105 42.9556 25.7586 42.4612 24.5927C41.9669 23.4267 41.2478 22.3695 40.3449 21.4815C39.442 20.5935 38.373 19.892 37.199 19.4171C36.025 18.9422 34.769 18.7031 33.5026 18.7137C33.2649 17.1914 32.7257 15.732 31.9167 14.4208C31.1076 13.1097 30.045 11.9732 28.791 11.0781C27.5371 10.1829 26.117 9.54712 24.6142 9.2079C23.1113 8.86868 21.5558 8.83288 20.0389 9.10259C18.5221 9.37231 17.0743 9.94212 15.7805 10.7786C14.4866 11.6151 13.3728 12.7015 12.5043 13.974C11.6358 15.2465 11.03 16.6797 10.7226 18.1893C10.4151 19.699 10.412 21.2549 10.7137 22.7658C9.0132 23.158 7.49596 24.1151 6.4097 25.4809C5.32343 26.8467 4.73233 28.5405 4.73291 30.2856Z" stroke="black" stroke-width="3.32661"/>
</svg>]],
    ['pack_quick_connections'] = [[<?xml version="1.0" standalone="no"?>
<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.0//EN" "http://www.w3.org/TR/2001/REC-SVG-20010904/DTD/svg10.dtd">
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" id="body_1" width="800" height="800" viewBox="0 0 1024 1024">

<defs>
				<clipPath  id="1">

					<path  clip-rule="evenodd"  d="M0 0L1024 0L1024 1024L0 1024z" />				</clipPath>
</defs>

<g transform="matrix(1.3333334 0 0 1.3333334 0 0)">
	<g transform="matrix(0.75 0 0 0.75 0 0)">
		<g transform="matrix(1 0 0 1 0 0)">
			<g clip-path="url(#1)" >
				<g transform="translate(51.2 51.2) scale(0.9)">
				<g>
					<path  d="M895.47 0.7L128.53 0.7C 57.97 0.7 0.71 57.96 0.71 128.52L0.71 128.52L0.71 895.47003C 0.71 966.03 57.96 1023.30005 128.53 1023.30005L128.53 1023.30005L895.45996 1023.30005C 966.02997 1023.30005 1023.27997 966.04004 1023.27997 895.47003L1023.27997 895.47003L1023.27997 128.52C 1023.27997 57.960007 966.02997 0.69000244 895.45996 0.69000244L895.45996 0.69000244L895.47 0.7zM537.56 51.83L729.31 51.83L729.31 243.57L537.56 243.57L537.56 51.83zM51.82 128.52C 51.82 86.270004 86.28 51.820007 128.53 51.820007L128.53 51.820007L486.44 51.820007L486.44 243.56001L51.82 243.56001L51.82 128.52002zM51.82 294.69L729.31 294.69L729.31 486.43L51.82 486.43L51.82 294.69zM486.44 537.56L486.44 729.3L294.69 729.3L294.69 537.56L486.44 537.56zM243.58 972.17L128.54001 972.17C 86.29001 972.17 51.83001 937.72 51.83001 895.47L51.83001 895.47L51.83001 780.43L243.58002 780.43L243.58002 972.17zM243.58 729.3L51.82 729.3L51.82 537.56L243.57 537.56L243.57 729.3zM972.18 895.47C 972.18 937.72 937.72 972.17 895.47 972.17L895.47 972.17L294.69 972.17L294.69 780.43L972.18 780.43L972.18 895.47zM972.18 729.3L537.56 729.3L537.56 537.56L972.18 537.56L972.18 729.3zM972.18 486.43L780.43 486.43L780.43 294.69L972.18 294.69L972.18 486.43zM972.18 243.56L780.43 243.56L780.43 51.83L895.47 51.83C 937.72 51.83 972.18 86.270004 972.18 128.53L972.18 128.53L972.18 243.57z" stroke="none"  fill="#000000" fill-rule="nonzero" />
					<path  d="M243.58 780.43L243.58 972.17L128.54001 972.17C 86.29001 972.17 51.83001 937.73 51.83001 895.48L51.83001 895.48L51.83001 780.44L243.58002 780.44L243.58 780.43z" stroke="none"  fill="#FFFFFF" fill-rule="nonzero" />
					<path  d="M486.44 537.56L294.69 537.56L294.69 729.3L486.44 729.3L486.44 537.56z" stroke="none"  fill="#FFFFFF" fill-rule="nonzero" />
					<path  d="M972.18 294.7L780.43 294.7L780.43 486.44L972.18 486.44L972.18 294.7z" stroke="none"  fill="#FFFFFF" fill-rule="nonzero" />
					<path  d="M729.31 51.83L537.56 51.83L537.56 243.57L729.31 243.57L729.31 51.83z" stroke="none"  fill="#FFFFFF" fill-rule="nonzero" />
					<path  d="M972.18 128.52L972.18 243.56L780.43 243.56L780.43 51.83L895.47 51.83C 937.72 51.83 972.18 86.270004 972.18 128.53L972.18 128.53L972.18 128.52z" stroke="none"  fill="#888888" fill-rule="nonzero" />
					<path  d="M243.58 537.56L51.82 537.56L51.82 729.3L243.57 729.3L243.57 537.56L243.58 537.56z" stroke="none"  fill="#888888" fill-rule="nonzero" />
					<path  d="M972.18 780.43L972.18 895.47C 972.18 937.72 937.72 972.16 895.47 972.16L895.47 972.16L294.69 972.16L294.69 780.42L972.18 780.42L972.18 780.43z" stroke="none"  fill="#888888" fill-rule="nonzero" />
					<path  d="M972.18 537.56L537.56 537.56L537.56 729.3L972.18 729.3L972.18 537.56z" stroke="none"  fill="#888888" fill-rule="nonzero" />
					<path  d="M729.31 294.7L51.82 294.7L51.82 486.44L729.31 486.44L729.31 294.7z" stroke="none"  fill="#888888" fill-rule="nonzero" />
					<path  d="M486.44 51.83L486.44 243.57L51.82 243.57L51.82 128.53C 51.82 86.28 86.28 51.83 128.53 51.83L128.53 51.83L486.44 51.83z" stroke="none"  fill="#888888" fill-rule="nonzero" />
				</g>
				</g>
			</g>
		</g>
	</g>
</g>
</svg>]],
    ['pack_quick_crossword'] = [[<?xml version="1.0" encoding="utf-8"?>
<svg width="800px" height="800px" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect width="48" height="48" fill="white" fill-opacity="0.01"/>
<!-- Black squares (crossword pattern) drawn first so grid strokes overlay them -->
<rect x="4" y="4" width="13" height="13" fill="#000000"/>
<rect x="17" y="17" width="14" height="14" fill="#000000"/>
<rect x="31" y="31" width="13" height="13" fill="#000000"/>
<!-- Grid lines -->
<rect x="4" y="4" width="40" height="40" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M17 4V44" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M31 4V44" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M4 17H44" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M4 31H44" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
</svg>]],
    ['pack_quick_exit'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M30 8H10V36C10 37.0609 10.4214 38.0783 11.1716 38.8284C11.9217 39.5786 12.9391 40 14 40H30M32 30L38 24M38 24L32 18M38 24H18" stroke="black" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
</svg>]],
    ['pack_quick_filebrowser'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg" data-name="Layer 1"><path d="M8,6A1,1,0,1,0,7,5,1,1,0,0,0,8,6ZM21,19H14.82A3,3,0,0,0,13,17.18V15h4a3,3,0,0,0,3-3V10a3,3,0,0,0-.78-2A3,3,0,0,0,20,6V4a3,3,0,0,0-3-3H7A3,3,0,0,0,4,4V6a3,3,0,0,0,.78,2A3,3,0,0,0,4,10v2a3,3,0,0,0,3,3h4v2.18A3,3,0,0,0,9.18,19H3a1,1,0,0,0,0,2H9.18a3,3,0,0,0,5.64,0H21a1,1,0,0,0,0-2ZM6,4A1,1,0,0,1,7,3H17a1,1,0,0,1,1,1V6a1,1,0,0,1-1,1H7A1,1,0,0,1,6,6Zm1,9a1,1,0,0,1-1-1V10A1,1,0,0,1,7,9H17a1,1,0,0,1,1,1v2a1,1,0,0,1-1,1Zm5,8a1,1,0,1,1,1-1A1,1,0,0,1,12,21ZM8,10a1,1,0,1,0,1,1A1,1,0,0,0,8,10Z"/></svg>]],
    ['pack_quick_incognito'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 512 512" xmlns="http://www.w3.org/2000/svg"><path fill="#000000" d="M218 19c-1 0-2.76.52-5.502 3.107-2.742 2.589-6.006 7.021-9.191 12.76-6.37 11.478-12.527 28.033-17.666 45.653-4.33 14.844-7.91 30.457-10.616 44.601 54.351 24.019 107.599 24.019 161.95 0-2.706-14.144-6.286-29.757-10.616-44.601-5.139-17.62-11.295-34.175-17.666-45.653-3.185-5.739-6.45-10.171-9.191-12.76C296.76 19.52 295 19 294 19c-6.5 0-9.092 1.375-10.822 2.85-1.73 1.474-3.02 3.81-4.358 7.34-1.338 3.53-2.397 8.024-5.55 12.783C270.116 46.73 263.367 51 256 51c-7.433 0-14.24-4.195-17.455-8.988-3.214-4.794-4.26-9.335-5.576-12.881-1.316-3.546-2.575-5.867-4.254-7.315C227.035 20.37 224.5 19 218 19zm-46.111 124.334c-1.41 9.278-2.296 17.16-2.57 22.602 6.61 5.087 17.736 10.007 31.742 13.302C217.18 183.031 236.6 185 256 185s38.82-1.969 54.94-5.762c14.005-3.295 25.13-8.215 31.742-13.302-.275-5.443-1.161-13.324-2.57-22.602-55.757 23.332-112.467 23.332-168.223 0zM151.945 155.1c-19.206 3.36-36.706 7.385-51.918 11.63-19.879 5.548-35.905 11.489-46.545 16.57-5.32 2.542-9.312 4.915-11.494 6.57-.37.28-.247.306-.445.546.333.677.82 1.456 1.73 2.479 1.973 2.216 5.564 4.992 10.627 7.744 10.127 5.504 25.944 10.958 45.725 15.506C139.187 225.24 194.703 231 256 231s116.813-5.76 156.375-14.855c19.78-4.548 35.598-10.002 45.725-15.506 5.063-2.752 8.653-5.528 10.627-7.744.91-1.023 1.397-1.802 1.73-2.479-.198-.24-.075-.266-.445-.547-2.182-1.654-6.174-4.027-11.494-6.568-10.64-5.082-26.666-11.023-46.545-16.57-15.212-4.246-32.712-8.272-51.918-11.631.608 5.787.945 10.866.945 14.9v3.729l-2.637 2.634c-10.121 10.122-25.422 16.191-43.302 20.399C297.18 200.969 276.6 203 256 203s-41.18-2.031-59.06-6.238c-17.881-4.208-33.182-10.277-43.303-20.399L151 173.73V170c0-4.034.337-9.113.945-14.9zm1.094 88.205C154.558 308.17 200.64 359 256 359c55.36 0 101.442-50.83 102.96-115.695a748.452 748.452 0 0 1-19.284 2.013c-1.33 5.252-6.884 25.248-15.676 30.682-13.61 8.412-34.006 7.756-48 0-7.986-4.426-14.865-19.196-18.064-27.012-.648.002-1.287.012-1.936.012-.65 0-1.288-.01-1.936-.012-3.2 7.816-10.078 22.586-18.064 27.012-13.994 7.756-34.39 8.412-48 0-8.792-5.434-14.346-25.43-15.676-30.682a748.452 748.452 0 0 1-19.285-2.013zM137.4 267.209c-47.432 13.23-77.243 32.253-113.546 61.082 42.575 4.442 67.486 21.318 101.265 48.719l16.928 13.732-21.686 2.211c-13.663 1.393-28.446 8.622-39.3 17.3-5.925 4.738-10.178 10.06-12.957 14.356 44.68 5.864 73.463 10.086 98.011 20.147 18.603 7.624 34.81 18.89 53.737 35.781l5.304-23.576c-1.838-9.734-4.134-19.884-6.879-30.3-5.12-7.23-9.698-14.866-13.136-22.007C201.612 397.326 199 391 199 384c0-3.283.936-6.396 2.428-9.133a480.414 480.414 0 0 0-6.942-16.863c-29.083-19.498-50.217-52.359-57.086-90.795zm237.2 0c-6.87 38.436-28.003 71.297-57.086 90.795a480.521 480.521 0 0 0-6.942 16.861c1.493 2.737 2.428 5.851 2.428 9.135 0 7-2.612 13.326-6.14 20.654-3.44 7.142-8.019 14.78-13.14 22.01-2.778 10.547-5.099 20.82-6.949 30.666l5.14 23.42c19.03-17.01 35.293-28.338 53.974-35.994 24.548-10.06 53.33-14.283 98.011-20.147-2.78-4.297-7.032-9.618-12.957-14.355-10.854-8.679-25.637-15.908-39.3-17.3l-21.686-2.212 16.928-13.732c33.779-27.4 58.69-44.277 101.265-48.719-36.303-28.829-66.114-47.851-113.546-61.082zM256 377c-8 0-19.592.098-28.234 1.826-4.321.864-7.8 2.222-9.393 3.324-1.592 1.103-1.373.85-1.373 1.85s1.388 6.674 4.36 12.846c2.971 6.172 7.247 13.32 11.964 19.924 4.717 6.604 9.925 12.699 14.465 16.806 4.075 3.687 7.842 5.121 8.211 5.377.37-.256 4.136-1.69 8.21-5.377 4.54-4.107 9.749-10.202 14.466-16.806 4.717-6.605 8.993-13.752 11.965-19.924C293.612 390.674 295 385 295 384s.22-.747-1.373-1.85c-1.593-1.102-5.072-2.46-9.393-3.324C275.592 377.098 264 377 256 377zm0 61.953c-.042.03-.051.047 0 .047s.042-.018 0-.047zm-11.648 14.701L235.047 495h41.56l-9.058-41.285C264.162 455.71 260.449 457 256 457c-4.492 0-8.235-1.316-11.648-3.346z"/></svg>]],
    ['pack_quick_localsend'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 24 24" fill="#000000"><path fill="#000000" d="M5.538 12.015A6.46 6.46 0 0 1 12 5.561a6.46 6.46 0 0 1 6.462 6.454A6.46 6.46 0 0 1 12 18.389a6.46 6.46 0 0 1-6.461-6.374zM22.53 6.262a1.847 1.847 0 0 1-2.472-.42a10.2 10.2 0 0 0-1.877-1.875a1.843 1.843 0 0 1-.421-2.469a12.05 12.05 0 0 1 4.77 4.764m-18.587-.42a1.847 1.847 0 0 1-2.472.42a12.05 12.05 0 0 1 4.77-4.764a1.843 1.843 0 0 1-.42 2.469a10.2 10.2 0 0 0-1.878 1.875M24 12.015c.001 1.14-.16 2.275-.48 3.37a1.844 1.844 0 0 1-1.452-2.043c.115-.88.115-1.773 0-2.654a1.844 1.844 0 0 1 1.451-2.043c.32 1.095.482 2.23.481 3.37m-24 0c0-1.14.162-2.275.482-3.37a1.844 1.844 0 0 1 1.45 2.043c-.115.88-.115 1.773 0 2.654a1.844 1.844 0 0 1-1.45 2.043A12 12 0 0 1 0 12.014Zm17.76 10.518a1.843 1.843 0 0 1 .42-2.47a10.2 10.2 0 0 0 1.878-1.875a1.847 1.847 0 0 1 2.472-.42a12.05 12.05 0 0 1-4.77 4.765m-11.519 0a12.05 12.05 0 0 1-4.77-4.764a1.847 1.847 0 0 1 2.472.42a10.2 10.2 0 0 0 1.877 1.874c.765.587.948 1.663.421 2.47M12.001 24a12 12 0 0 1-3.375-.48a1.846 1.846 0 0 1 2.046-1.45c.882.115 1.775.115 2.657 0a1.846 1.846 0 0 1 2.046 1.449c-1.096.32-2.233.482-3.375.481Zm1.506-22.057c-.945-.136-1.888-.1-2.834-.013A1.85 1.85 0 0 1 8.626.48A12 12 0 0 1 11.999 0h.002c1.142-.001 2.277.16 3.373.48a1.845 1.845 0 0 1-1.867 1.463"/></svg>]],
    ['pack_quick_lockdown'] = [[<?xml version="1.0" encoding="utf-8"?>

<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 48 48" xmlns="http://www.w3.org/2000/svg">
  <title>lock-close-solid</title>
  <g id="Layer_2" data-name="Layer 2">
    <g id="invisible_box" data-name="invisible box">
      <rect width="48" height="48" fill="none"/>
    </g>
    <g id="icons_Q2" data-name="icons Q2">
      <path d="M40,18H36V13A11,11,0,0,0,25,2H23A11,11,0,0,0,12,13v5H8a2,2,0,0,0-2,2V44a2,2,0,0,0,2,2H40a2,2,0,0,0,2-2V20A2,2,0,0,0,40,18ZM25.9,33.4v2.5a2,2,0,0,1-4,0V33.4a4,4,0,1,1,4,0ZM32,18H16V13a7,7,0,0,1,7-7h2a7,7,0,0,1,7,7Z"/>
    </g>
  </g>
</svg>]],
    ['pack_quick_nightmode'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M24.1242 41C19.3665 41 15.3231 39.3375 11.9938 36.0125C8.66461 32.6874 7 28.6491 7 23.8974C7 19.5661 8.41274 15.8107 11.2382 12.631C14.0637 9.45137 17.5627 7.57436 21.7353 7C21.8509 7 21.9644 7.00428 22.0757 7.01283C22.187 7.02138 22.2961 7.03349 22.4032 7.04917C21.6811 8.05537 21.1096 9.17417 20.6886 10.4056C20.2676 11.6369 20.0572 12.9275 20.0572 14.2772C20.0572 18.0782 21.3886 21.3085 24.0514 23.9679C26.7142 26.6274 29.9492 27.9578 33.7565 27.9593C35.1136 27.9593 36.4072 27.749 37.6372 27.3286C38.8673 26.9082 39.9718 26.3374 40.9508 25.6162C40.9679 25.7231 40.98 25.8321 40.9872 25.9433C40.9943 26.0545 40.9986 26.1678 41 26.2832C40.452 30.4491 38.5862 33.943 35.4025 36.765C32.2189 39.5869 28.4608 40.9986 24.1242 41Z" fill="black"/>
</svg>]],
    ['pack_quick_notion'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">

<!-- Outer tilted square -->
<rect x="4" y="4" width="40" height="40" rx="4" stroke="black" stroke-width="4"/>

<!-- Inner page -->
<rect x="10" y="10" width="28" height="28" rx="3" fill="black"/>

<!-- Letter N -->
<path d="M18 34V14L30 34V14" stroke="white" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>

</svg>]],
    ['pack_quick_opds'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M12 10V20M12 20L9.5 17.5M12 20L14.5 17.5" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path fill-rule="evenodd" clip-rule="evenodd" d="M6.3218 7.05726C7.12925 4.69709 9.36551 3 12 3C14.6345 3 16.8708 4.69709 17.6782 7.05726C19.5643 7.37938 21 9.02203 21 11C21 13.2091 19.2091 15 17 15H16C15.4477 15 15 14.5523 15 14C15 13.4477 15.4477 13 16 13H17C18.1046 13 19 12.1046 19 11C19 9.89543 18.1046 9 17 9C16.9776 9 16.9552 9.00037 16.9329 9.0011C16.4452 9.01702 16.0172 8.67854 15.9202 8.20023C15.5502 6.37422 13.9345 5 12 5C10.0655 5 8.44979 6.37422 8.07977 8.20023C7.98284 8.67854 7.55482 9.01702 7.06706 9.0011C7.04476 9.00037 7.02241 9 7 9C5.89543 9 5 9.89543 5 11C5 12.1046 5.89543 13 7 13H8C8.55228 13 9 13.4477 9 14C9 14.5523 8.55228 15 8 15H7C4.79086 15 3 13.2091 3 11C3 9.02203 4.43567 7.37938 6.3218 7.05726Z" fill="#000000"/>
</svg>]],
    ['pack_quick_puzzle'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<rect width="48" height="48" fill="white" fill-opacity="0.01"/>
<rect x="4" y="4" width="40" height="40" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M17 4V44" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M31 4V44" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M4 17H44" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M4 31H44" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
</svg>]],
    ['pack_quick_quickrss'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M12.4833 30.7532C13.6723 30.7532 14.8127 31.2403 15.6535 32.1074C16.4942 32.9744 16.9666 34.1504 16.9666 35.3766C16.9666 37.8792 14.9512 40 12.4833 40C10.0566 40 8 37.8792 8 35.3766C8 34.1504 8.47235 32.9744 9.31313 32.1074C10.1539 31.2403 11.2942 30.7532 12.4833 30.7532ZM8 7C16.4869 7 24.6263 10.4768 30.6274 16.6655C36.6286 22.8542 40 31.2479 40 40H34.1799C34.1799 32.8397 31.4217 25.9726 26.512 20.9095C21.6023 15.8464 14.9434 13.0019 8 13.0019V7ZM8 19.0039C13.3998 19.0039 18.5784 21.2159 22.3966 25.1535C26.2148 29.091 28.3599 34.4315 28.3599 40H22.5398C22.5398 36.0233 21.008 32.2094 18.2812 29.3975C15.5545 26.5855 11.8562 25.0058 8 25.0058V19.0039Z" fill="black"/>
</svg>]],
    ['pack_quick_restart'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M24.0799 10.8468C28.2985 10.8468 32.3162 12.4578 35.3294 15.4784C41.5569 21.721 41.5569 31.9911 35.3294 38.2338C31.7135 42.0599 26.6914 43.4695 21.8702 42.8654L22.8746 38.8379C26.2896 39.2406 29.9056 38.0324 32.5171 35.4145C37.1374 30.7829 37.1374 23.1306 32.5171 18.2976C30.3073 16.0825 27.0932 14.8743 24.0799 14.8743V24.1375L14.0357 14.0688L24.0799 4V10.8468ZM12.6295 38.2338C7.40648 32.998 6.60294 24.943 10.2189 18.7004L13.2321 21.721C11.0224 26.1513 11.8259 31.7898 15.6427 35.4145C16.6472 36.4214 17.8525 37.2269 19.2587 37.831L18.0534 41.8585C16.0445 41.053 14.2366 39.8448 12.6295 38.2338Z" fill="black"/>
</svg>]],
    ['pack_quick_rotate'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M33.5395 14.5H29.9474L35.8421 20.941L40.6684 14.5H37.3895C37.3895 9.009 33.9079 5 28.1053 5V8.99C31.9737 8.99 33.5395 11.194 33.5395 14.5ZM6 6.9H24.4211V24H41V43H15.2105V33.5H6V6.9ZM9.68421 10.7V29.7H15.2105V24H20.7368V10.7H9.68421ZM18.8947 27.8V39.2H37.3158V27.8H18.8947Z" fill="black"/>
</svg>]],
    ['pack_quick_screenshot'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 1920 1920" xmlns="http://www.w3.org/2000/svg">
    <path d="M155.676 1349.19v337.3c0 42.99 34.849 77.83 77.838 77.83h337.297V1920H233.514C104.548 1920 0 1815.45 0 1686.49v-337.3h155.676Zm1764.324 0v337.3c0 128.96-104.55 233.51-233.51 233.51h-337.3v-155.68h337.3c42.99 0 77.83-34.84 77.83-77.83v-337.3H1920ZM960 544.865c229.27 0 415.14 185.862 415.14 415.135 0 229.27-185.87 415.14-415.14 415.14-229.273 0-415.135-185.87-415.135-415.14 0-229.273 185.862-415.135 415.135-415.135ZM1686.49 0C1815.45 0 1920 104.548 1920 233.514v337.297h-155.68V233.514c0-42.989-34.84-77.838-77.83-77.838h-337.3V0ZM570.811 0v155.676H233.514c-42.989 0-77.838 34.849-77.838 77.838v337.297H0V233.514C0 104.548 104.548 0 233.514 0h337.297Z"/>
</svg>]],
    ['pack_quick_search'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M30.196 29.3333C36.6393 29.3333 41.8626 24.11 41.8626 17.6667C41.8626 11.2233 36.6393 6 30.196 6C23.7526 6 18.5293 11.2233 18.5293 17.6667C18.5293 24.11 23.7526 29.3333 30.196 29.3333Z" stroke="black" stroke-width="4" stroke-linejoin="round"/>
<path d="M7 41.6016L22 26.6016" stroke="black" stroke-width="4"/>
</svg>]],
    ['pack_quick_sleep'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M22.576 23.9148C22.192 23.5409 22 23.0781 22 22.5263V6.94737C22 6.39562 22.192 5.93345 22.576 5.56085C22.96 5.18825 23.4347 5.0013 24 5.00001C24.5653 4.99871 25.0407 5.18566 25.426 5.56085C25.8113 5.93604 26.0027 6.39822 26 6.94737V22.5263C26 23.0781 25.808 23.5409 25.424 23.9148C25.04 24.2887 24.5653 24.475 24 24.4737C23.4347 24.4724 22.96 24.2854 22.576 23.9128M16.976 40.6135C14.792 39.6878 12.892 38.4383 11.276 36.8648C9.66001 35.2913 8.37601 33.4413 7.42401 31.3148C6.47201 29.1883 5.99734 26.9079 6.00001 24.4737C6.00001 22.4939 6.33334 20.5705 7.00001 18.7036C7.66668 16.8368 8.63334 15.125 9.90001 13.5684C10.2667 13.114 10.7333 12.8953 11.3 12.9122C11.8667 12.929 12.3667 13.1478 12.8 13.5684C13.1667 13.9254 13.3333 14.3636 13.3 14.8829C13.2667 15.4022 13.0833 15.889 12.75 16.3434C11.85 17.5118 11.1667 18.7939 10.7 20.1895C10.2333 21.5851 10 23.0132 10 24.4737C10 28.2711 11.3587 31.4926 14.076 34.1385C16.7933 36.7843 20.1013 38.1066 24 38.1053C27.8987 38.104 31.2073 36.7817 33.926 34.1385C36.6447 31.4952 38.0027 28.2736 38 24.4737C38 22.9807 37.7753 21.528 37.326 20.1155C36.8767 18.703 36.168 17.4132 35.2 16.2461C34.8667 15.8241 34.6833 15.362 34.65 14.8595C34.6167 14.3571 34.7833 13.9267 35.15 13.5684C35.55 13.179 36.0333 12.9764 36.6 12.9608C37.1667 12.9453 37.6333 13.1478 38 13.5684C39.3 15.1263 40.292 16.8303 40.976 18.6803C41.66 20.5303 42.0013 22.4614 42 24.4737C42 26.9079 41.5253 29.1883 40.576 31.3148C39.6267 33.4413 38.3433 35.2913 36.726 36.8648C35.1087 38.4383 33.2087 39.6878 31.026 40.6135C28.8433 41.5391 26.5013 42.0013 24 42C21.4987 41.9987 19.1573 41.5365 16.976 40.6135Z" fill="black"/>
</svg>]],
    ['pack_quick_stats_calendar'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M3 10H21M7 3V5M17 3V5M6.2 21H17.8C18.9201 21 19.4802 21 19.908 20.782C20.2843 20.5903 20.5903 20.2843 20.782 19.908C21 19.4802 21 18.9201 21 17.8V8.2C21 7.07989 21 6.51984 20.782 6.09202C20.5903 5.71569 20.2843 5.40973 19.908 5.21799C19.4802 5 18.9201 5 17.8 5H6.2C5.0799 5 4.51984 5 4.09202 5.21799C3.71569 5.40973 3.40973 5.71569 3.21799 6.09202C3 6.51984 3 7.07989 3 8.2V17.8C3 18.9201 3 19.4802 3.21799 19.908C3.40973 20.2843 3.71569 20.5903 4.09202 20.782C4.51984 21 5.07989 21 6.2 21Z" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
</svg>]],
    ['pack_quick_stats_progress'] = [[<?xml version="1.0" encoding="utf-8"?>

<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg version="1.1" id="Layer_1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" 
	 viewBox="0 0 32 32" enable-background="new 0 0 32 32" xml:space="preserve">
<line fill="none" stroke="#000000" stroke-width="2" stroke-miterlimit="10" x1="5" y1="28" x2="5" y2="4"/>
<circle fill="none" stroke="#000000" stroke-width="2" stroke-miterlimit="10" cx="16" cy="10" r="2"/>
<circle fill="none" stroke="#000000" stroke-width="2" stroke-miterlimit="10" cx="23" cy="16" r="2"/>
<circle fill="none" stroke="#000000" stroke-width="2" stroke-miterlimit="10" cx="11" cy="22" r="2"/>
<line fill="none" stroke="#000000" stroke-width="2" stroke-miterlimit="10" x1="28" y1="16" x2="25" y2="16"/>
<line fill="none" stroke="#000000" stroke-width="2" stroke-miterlimit="10" x1="21" y1="16" x2="5" y2="16"/>
<line fill="none" stroke="#000000" stroke-width="2" stroke-miterlimit="10" x1="28" y1="10" x2="18" y2="10"/>
<line fill="none" stroke="#000000" stroke-width="2" stroke-miterlimit="10" x1="14" y1="10" x2="5" y2="10"/>
<line fill="none" stroke="#000000" stroke-width="2" stroke-miterlimit="10" x1="28" y1="22" x2="13" y2="22"/>
<line fill="none" stroke="#000000" stroke-width="2" stroke-miterlimit="10" x1="9" y1="22" x2="5" y2="22"/>
</svg>]],
    ['pack_quick_streak'] = [[<svg width="48" height="48" viewBox="0 0 48 48" xmlns="http://www.w3.org/2000/svg">
  <path d="
    M24 6
    C28 12 36 16 36 26
    C36 33.732 30.732 38 24 38
    C17.268 38 12 33.732 12 26
    C12 19 17 15 20 11
    C20.5 15 22.5 18 24 19.5
    C24.5 15 25.5 11 24 6
  " fill="black"/>
</svg>]],
    ['pack_quick_sync'] = [[<?xml version="1.0" encoding="UTF-8"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    
    <title>sync</title>
    <desc>Created with sketchtool.</desc>
    <g id="web-app" stroke="none" stroke-width="1" fill="none" fill-rule="evenodd">
        <g id="sync" fill="#000000">
            <path d="M6.8762659,15.1237341 C7.93014755,16.8486822 9.83062143,18 12,18 C14.6124377,18 16.8349158,16.3303847 17.6585886,14 L19.747965,14 C18.8598794,17.4504544 15.7276789,20 12,20 C9.28005374,20 6.87714422,18.6426044 5.43172915,16.5682708 L3,19 L3,13 L9,13 L6.8762659,15.1237341 Z M17.1245693,8.87543068 C16.0703077,7.15094618 14.1695981,6 12,6 C9.3868762,6 7.16381436,7.66961525 6.33992521,10 L4.25,10 C5.13831884,6.54954557 8.27134208,4 12,4 C14.7202162,4 17.123416,5.35695218 18.5692874,7.43071264 L21,5 L21,11 L15,11 L17.1245693,8.87543068 Z" id="Shape">

</path>
        </g>
    </g>
</svg>]],
    ['pack_quick_usb'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M21.176 42.826C20.392 42.042 20 41.1 20 40C20 39.3 20.1833 38.65 20.55 38.05C20.9167 37.45 21.4 36.9667 22 36.6V32H16C14.9 32 13.9587 31.6087 13.176 30.826C12.3933 30.0433 12.0013 29.1013 12 28V23.4C11.4 23.1 10.9167 22.65 10.55 22.05C10.1833 21.45 10 20.7667 10 20C10 18.9 10.392 17.958 11.176 17.174C11.96 16.39 12.9013 15.9987 14 16C15.0987 16.0013 16.0407 16.3933 16.826 17.176C17.6113 17.9587 18.0027 18.9 18 20C18 20.7667 17.8167 21.4333 17.45 22C17.0833 22.5667 16.6 23.0333 16 23.4V28H22V12H18L24 4L30 12H26V28H32V24H30V16H38V24H36V28C36 29.1 35.6087 30.042 34.826 30.826C34.0433 31.61 33.1013 32.0013 32 32H26V36.6C26.6333 36.9333 27.1253 37.4 27.476 38C27.8267 38.6 28.0013 39.2667 28 40C28 41.1 27.6087 42.042 26.826 42.826C26.0433 43.61 25.1013 44.0013 24 44C22.8987 43.9987 21.9573 43.6073 21.176 42.826Z" fill="black"/>
</svg>]],
    ['pack_quick_wifi'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M21.0417 36.7632C20.2361 35.9387 19.8333 34.9294 19.8333 33.7353C19.8333 32.5412 20.2361 31.5319 21.0417 30.7074C21.8472 29.8828 22.8333 29.4706 24 29.4706C25.1667 29.4706 26.1528 29.8828 26.9583 30.7074C27.7639 31.5319 28.1667 32.5412 28.1667 33.7353C28.1667 34.9294 27.7639 35.9387 26.9583 36.7632C26.1528 37.5877 25.1667 38 24 38C22.8333 38 21.8472 37.5877 21.0417 36.7632ZM14.5833 28.3618L11.0833 24.6941C12.7222 23.0167 14.6461 21.6878 16.855 20.7075C19.0639 19.7272 21.4456 19.2364 24 19.2353C26.5544 19.2342 28.9367 19.7317 31.1467 20.7279C33.3567 21.7242 35.28 23.0747 36.9167 24.7794L33.4167 28.3618C32.1944 27.1108 30.7778 26.1299 29.1667 25.4191C27.5556 24.7083 25.8333 24.3529 24 24.3529C22.1667 24.3529 20.4444 24.7083 18.8333 25.4191C17.2222 26.1299 15.8056 27.1108 14.5833 28.3618ZM7.5 21.1118L4 17.5294C6.55556 14.8569 9.54167 12.7672 12.9583 11.2603C16.375 9.75343 20.0556 9 24 9C27.9444 9 31.625 9.75343 35.0417 11.2603C38.4583 12.7672 41.4444 14.8569 44 17.5294L40.5 21.1118C38.3611 18.9225 35.8822 17.2098 33.0633 15.9736C30.2444 14.7375 27.2233 14.1188 24 14.1176C20.7767 14.1165 17.7561 14.7352 14.9383 15.9736C12.1206 17.2121 9.64111 18.9248 7.5 21.1118Z" fill="black"/>
</svg>]],
    ['pack_quick_zlib'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<g clip-path="url(#clip0_1168_306)">
<path d="M21.2454 10.8654C20.4311 10.8654 19.7072 10.8956 19.0739 10.9559C18.4707 11.0162 17.9579 11.1218 17.5357 11.2726C17.1436 11.4234 16.842 11.6345 16.6309 11.906C16.4198 12.1472 16.2841 12.479 16.2237 12.9012L15.7713 17.0181H12.6498V7.8796H36.5817V11.4536L17.3547 39.4119L16.088 37.0142H27.9409C29.1775 37.0142 30.1727 36.9538 30.9267 36.8332C31.7109 36.7126 32.2839 36.5165 32.6459 36.2451C33.0379 35.9435 33.2641 35.5212 33.3245 34.9784L33.8673 29.9115H37.0341V40H11.7902V36.2903L30.5196 9.0106L31.7411 10.8654H21.2454Z" fill="black"/>
</g>
<defs>
<clipPath id="clip0_1168_306">
<rect width="48" height="48" fill="white"/>
</clipPath>
</defs>
</svg>]],
    ['pack_quicksettings'] = [[<svg viewBox="0 0 16 16" xmlns="http://www.w3.org/2000/svg" fill="#000000" class="bi bi-toggles"><g id="SVGRepo_bgCarrier" stroke-width="0"></g><g id="SVGRepo_tracerCarrier" stroke-linecap="round" stroke-linejoin="round"></g><g id="SVGRepo_iconCarrier"> <path d="M4.5 9a3.5 3.5 0 1 0 0 7h7a3.5 3.5 0 1 0 0-7h-7zm7 6a2.5 2.5 0 1 1 0-5 2.5 2.5 0 0 1 0 5zm-7-14a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5zm2.45 0A3.49 3.49 0 0 1 8 3.5 3.49 3.49 0 0 1 6.95 6h4.55a2.5 2.5 0 0 0 0-5H6.95zM4.5 0h7a3.5 3.5 0 1 1 0 7h-7a3.5 3.5 0 1 1 0-7z"></path> </g></svg>]],
    ['pack_reader_controls_bookmark_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M7 3.5h10a1 1 0 0 1 1 1V20l-6-3-6 3V4.5a1 1 0 0 1 1-1z"/>
</svg>]],
    ['pack_reader_controls_coverflow'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <rect x="8" y="4" width="8" height="16" rx="1"/><path d="M5 7v10M2.5 8.5v7M19 7v10M21.5 8.5v7"/>
</svg>]],
    ['pack_reader_controls_document'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M14 3H6.5A1.5 1.5 0 0 0 5 4.5v15A1.5 1.5 0 0 0 6.5 21h11a1.5 1.5 0 0 0 1.5-1.5V8zM14 3v5h5M8.5 13h7M8.5 17h7"/>
</svg>]],
    ['pack_reader_controls_font'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <path transform="translate(-4.2 -4.2) scale(1.35)" stroke-width="1.11" d="M4.2 17.7 8 7.2h.8l3.8 10.5M5.5 14.1h5.8M14.5 11.4q.9-.6 2.6-.6 2.7 0 2.7 2.5v4.4m0-3.4q-1.2-.5-2.6-.5-2.6 0-2.6 1.8 0 2 2.2 2 3 0 3-2.4"/>
</svg>]],
    ['pack_reader_controls_history'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M3 5v5.5h5.5"/><path d="M4.4 14.4a8.3 8.3 0 1 0 2-7.8L3 10.5"/><path d="M12.7 8v5.5l3.6 1.8"/>
</svg>]],
    ['pack_reader_controls_info'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="12" cy="12" r="9"/><path d="M12 11v6"/><circle cx="12" cy="7.75" r="1" fill="#000" stroke="none"/>
</svg>]],
    ['pack_reader_controls_moon_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9z"/>
</svg>]],
    ['pack_reader_controls_page'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <rect x="5" y="3" width="14" height="18" rx="1.5"/><path d="M8.5 8h7M8.5 12h7M8.5 16h4"/>
</svg>]],
    ['pack_reader_controls_profiles'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M3 5h3.5M11.5 5H21M3 12h9.5M17.5 12H21M3 19h3.5M11.5 19H21"/><circle cx="9" cy="5" r="2.5"/><circle cx="15" cy="12" r="2.5"/><circle cx="9" cy="19" r="2.5"/>
</svg>]],
    ['pack_reader_controls_quick_search'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="14.5" cy="9.5" r="6"/><path d="M4 20l6.25-6.25"/>
</svg>]],
    ['pack_reader_controls_settings_brush'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20.1 3.9a1.2 1.2 0 0 0-1.7 0L10 12.3l1.7 1.7 8.4-8.4a1.2 1.2 0 0 0 0-1.7z"/><path d="M7.2 13.8a2.9 2.9 0 0 0-2.9 2.9c0 1.3-1 2.2-2 2.4 1 1.2 2.5 1.8 3.9 1.8a3.9 3.9 0 0 0 3.9-3.9 3.2 3.2 0 0 0-2.9-3.2z"/>
</svg>]],
    ['pack_reader_controls_toc'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M3 6h13M3 12h13M3 18h13M20 6h1M20 12h1M20 18h1"/>
</svg>]],
    ['pack_reader_controls_view_carousel_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
  <rect x="7.5" y="4.5" width="9" height="15" rx="1"/><path d="M4.5 7h-2v10h2M19.5 7h2v10h-2"/>
</svg>]],
    ['pack_restart'] = [[<?xml version="1.0" encoding="utf-8"?>
<svg width="800px" height="800px" viewBox="0 0 32 32" xmlns="http://www.w3.org/2000/svg" fill="none" stroke="#000000" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">
    <path d="M17 3 L13 7 L17 11"/>
    <path d="M8 10.5 A11 11 0 1 0 16 7 H13"/>
</svg>]],
    ['pack_return'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 56 56" xmlns="http://www.w3.org/2000/svg"><path d="M 19.2811 49.5156 C 20.5233 49.5156 21.3436 48.6719 21.3436 47.4531 C 21.3436 46.8438 21.1561 46.3984 20.7811 46.0234 L 14.0311 39.4375 L 9.5780 35.6406 L 15.0858 35.8750 L 44.9920 35.8750 C 50.4529 35.8750 52.7267 33.3672 52.7267 28.0703 L 52.7267 14.2188 C 52.7267 8.7578 50.4529 6.4844 44.9920 6.4844 L 31.8671 6.4844 C 30.5780 6.4844 29.7342 7.4219 29.7342 8.5703 C 29.7342 9.7188 30.5780 10.6562 31.8671 10.6562 L 44.9920 10.6562 C 47.4764 10.6562 48.5545 11.7344 48.5545 14.2188 L 48.5545 28.0703 C 48.5545 30.6250 47.4764 31.7031 44.9920 31.7031 L 15.0858 31.7031 L 9.5780 31.9375 L 14.0311 28.1406 L 20.7811 21.5547 C 21.1561 21.1797 21.3436 20.7109 21.3436 20.1016 C 21.3436 18.9062 20.5233 18.0391 19.2811 18.0391 C 18.7655 18.0391 18.1561 18.2969 17.7577 18.6953 L 3.9764 32.2188 C 3.5077 32.6640 3.2733 33.2031 3.2733 33.7891 C 3.2733 34.3516 3.5077 34.9140 3.9764 35.3594 L 17.7577 48.8828 C 18.1561 49.2813 18.7655 49.5156 19.2811 49.5156 Z"/></svg>]],
    ['pack_return_old'] = [[<?xml version="1.0" encoding="iso-8859-1"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">
<svg version="1.1" id="Capa_1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" 
	 width="800px" height="800px" viewBox="0 0 156.199 156.199"
	 xml:space="preserve">
<g>
	<path style="fill:#030303;" d="M102.496,45.204h-2.499v-0.012l-77.613-0.368l32.958-32.959l-8.277-8.28L0,50.65l47.882,47.889
		l8.28-8.28l-33.719-33.73l71.642,0.346v0.04h8.417c23.151,0,41.993,18.838,41.993,41.997c0,23.151-18.842,41.992-41.993,41.992H0
		v11.711h102.496c29.613,0,53.703-24.09,53.703-53.703C156.199,69.293,132.109,45.204,102.496,45.204z"/>
</g>
</svg>]],
    ['pack_settings_account_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12,4A4,4 0 0,1 16,8A4,4 0 0,1 12,12A4,4 0 0,1 8,8A4,4 0 0,1 12,4M12,6A2,2 0 0,0 10,8A2,2 0 0,0 12,10A2,2 0 0,0 14,8A2,2 0 0,0 12,6M12,13C14.67,13 20,14.33 20,17V20H4V17C4,14.33 9.33,13 12,13M12,14.9C9.03,14.9 5.9,16.36 5.9,17V18.1H18.1V17C18.1,16.36 14.97,14.9 12,14.9Z"/></svg>]],
    ['pack_settings_archive_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M20 21H4V10h2v9h12v-9h2zM3 3h18v6H3zm6.5 8h5c.28 0 .5.22.5.5V13H9v-1.5c0-.28.22-.5.5-.5M5 5v2h14V5z"/></svg>]],
    ['pack_settings_arrow_up_circle_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M13 18h-2v-8l-3.5 3.5l-1.42-1.42L12 6.16l5.92 5.92l-1.42 1.42L13 10zM12 2a10 10 0 0 1 10 10a10 10 0 0 1-10 10A10 10 0 0 1 2 12A10 10 0 0 1 12 2m0 2a8 8 0 0 0-8 8a8 8 0 0 0 8 8a8 8 0 0 0 8-8a8 8 0 0 0-8-8"/></svg>]],
    ['pack_settings_backup_restore'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12 3a9 9 0 0 0-9 9H0l4 4l4-4H5a7 7 0 0 1 7-7a7 7 0 0 1 7 7a7 7 0 0 1-7 7c-1.5 0-2.91-.5-4.06-1.3L6.5 19.14A9.1 9.1 0 0 0 12 21a9 9 0 0 0 9-9a9 9 0 0 0-9-9m2 9a2 2 0 0 0-2-2a2 2 0 0 0-2 2a2 2 0 0 0 2 2a2 2 0 0 0 2-2"/></svg>]],
    ['pack_settings_battery_70'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M16 10H8V6h8m.67-2H15V2H9v2H7.33A1.33 1.33 0 0 0 6 5.33v15.34C6 21.4 6.6 22 7.33 22h9.34A1.33 1.33 0 0 0 18 20.67V5.33C18 4.6 17.4 4 16.67 4"/></svg>]],
    ['pack_settings_bluetooth'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M14.88 16.29L13 18.17v-3.76m0-8.58l1.88 1.88L13 9.58m4.71-1.87L12 2h-1v7.58L6.41 5L5 6.41L10.59 12L5 17.58L6.41 19L11 14.41V22h1l5.71-5.71l-4.3-4.29z"/></svg>]],
    ['pack_settings_blur'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M14 8.5a1.5 1.5 0 0 0-1.5 1.5a1.5 1.5 0 0 0 1.5 1.5a1.5 1.5 0 0 0 1.5-1.5A1.5 1.5 0 0 0 14 8.5m0 4a1.5 1.5 0 0 0-1.5 1.5a1.5 1.5 0 0 0 1.5 1.5a1.5 1.5 0 0 0 1.5-1.5a1.5 1.5 0 0 0-1.5-1.5M10 17a1 1 0 0 0-1 1a1 1 0 0 0 1 1a1 1 0 0 0 1-1a1 1 0 0 0-1-1m0-8.5A1.5 1.5 0 0 0 8.5 10a1.5 1.5 0 0 0 1.5 1.5a1.5 1.5 0 0 0 1.5-1.5A1.5 1.5 0 0 0 10 8.5m4 12a.5.5 0 0 0-.5.5a.5.5 0 0 0 .5.5a.5.5 0 0 0 .5-.5a.5.5 0 0 0-.5-.5m0-3.5a1 1 0 0 0-1 1a1 1 0 0 0 1 1a1 1 0 0 0 1-1a1 1 0 0 0-1-1m7-3.5a.5.5 0 0 0-.5.5a.5.5 0 0 0 .5.5a.5.5 0 0 0 .5-.5a.5.5 0 0 0-.5-.5M18 5a1 1 0 0 0-1 1a1 1 0 0 0 1 1a1 1 0 0 0 1-1a1 1 0 0 0-1-1m0 4a1 1 0 0 0-1 1a1 1 0 0 0 1 1a1 1 0 0 0 1-1a1 1 0 0 0-1-1m0 8a1 1 0 0 0-1 1a1 1 0 0 0 1 1a1 1 0 0 0 1-1a1 1 0 0 0-1-1m0-4a1 1 0 0 0-1 1a1 1 0 0 0 1 1a1 1 0 0 0 1-1a1 1 0 0 0-1-1m-8-.5A1.5 1.5 0 0 0 8.5 14a1.5 1.5 0 0 0 1.5 1.5a1.5 1.5 0 0 0 1.5-1.5a1.5 1.5 0 0 0-1.5-1.5M10 7a1 1 0 0 0 1-1a1 1 0 0 0-1-1a1 1 0 0 0-1 1a1 1 0 0 0 1 1m0-3.5a.5.5 0 0 0 .5-.5a.5.5 0 0 0-.5-.5a.5.5 0 0 0-.5.5a.5.5 0 0 0 .5.5m0 17a.5.5 0 0 0-.5.5a.5.5 0 0 0 .5.5a.5.5 0 0 0 .5-.5a.5.5 0 0 0-.5-.5m-7-7a.5.5 0 0 0-.5.5a.5.5 0 0 0 .5.5a.5.5 0 0 0 .5-.5a.5.5 0 0 0-.5-.5m11-10a.5.5 0 0 0 .5-.5a.5.5 0 0 0-.5-.5a.5.5 0 0 0-.5.5a.5.5 0 0 0 .5.5M14 7a1 1 0 0 0 1-1a1 1 0 0 0-1-1a1 1 0 0 0-1 1a1 1 0 0 0 1 1m7 3.5a.5.5 0 0 0 .5-.5a.5.5 0 0 0-.5-.5a.5.5 0 0 0-.5.5a.5.5 0 0 0 .5.5M6 5a1 1 0 0 0-1 1a1 1 0 0 0 1 1a1 1 0 0 0 1-1a1 1 0 0 0-1-1M3 9.5a.5.5 0 0 0-.5.5a.5.5 0 0 0 .5.5a.5.5 0 0 0 .5-.5a.5.5 0 0 0-.5-.5M6 9a1 1 0 0 0-1 1a1 1 0 0 0 1 1a1 1 0 0 0 1-1a1 1 0 0 0-1-1m0 8a1 1 0 0 0-1 1a1 1 0 0 0 1 1a1 1 0 0 0 1-1a1 1 0 0 0-1-1m0-4a1 1 0 0 0-1 1a1 1 0 0 0 1 1a1 1 0 0 0 1-1a1 1 0 0 0-1-1"/></svg>]],
    ['pack_settings_book'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M18,22A2,2 0 0,0 20,20V4C20,2.89 19.1,2 18,2H12V9L9.5,7.5L7,9V2H6A2,2 0 0,0 4,4V20A2,2 0 0,0 6,22H18Z"/></svg>]],
    ['pack_settings_book_check'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="m16.75 22.16l-2.75-3L15.16 18l1.59 1.59L20.34 16l1.16 1.41zM6 22a2 2 0 0 1-2-2V4c0-1.11.89-2 2-2h1v7l2.5-1.5L12 9V2h6a2 2 0 0 1 2 2v9.34A6.005 6.005 0 0 0 12.8 22z"/></svg>]],
    ['pack_settings_book_cog_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M18 4h-5v8l-2.5-2.25L8 12V4H6v16h6.08c.1.71.31 1.38.61 2H6c-1.11 0-2-.89-2-2V4a2 2 0 0 1 2-2h12a2 2 0 0 1 2 2v8.08c-.33-.05-.66-.08-1-.08s-.67.03-1 .08zm5.8 16.4c.1 0 .1.1 0 .2l-1 1.7c-.1.1-.2.1-.3.1l-1.2-.4c-.3.2-.5.3-.8.5l-.2 1.3c0 .1-.1.2-.2.2h-2c-.1 0-.2-.1-.3-.2l-.2-1.3c-.3-.1-.6-.3-.8-.5l-1.2.5c-.1 0-.2 0-.3-.1l-1-1.7c-.1-.1 0-.2.1-.3l1.1-.8v-1l-1.1-.8c-.1-.1-.1-.2-.1-.3l1-1.7c.1-.1.2-.1.3-.1l1.2.5c.3-.2.5-.3.8-.5l.2-1.3c0-.1.1-.2.3-.2h2c.1 0 .2.1.2.2l.2 1.3c.3.1.6.3.9.5l1.2-.5c.1 0 .3 0 .3.1l1 1.7c.1.1 0 .2-.1.3l-1.1.8v1zM20.5 19c0-.8-.7-1.5-1.5-1.5s-1.5.7-1.5 1.5s.7 1.5 1.5 1.5s1.5-.7 1.5-1.5"/></svg>]],
    ['pack_settings_book_multiple_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M19 2A2 2 0 0 1 21 4V16A2 2 0 0 1 19 18H9A2 2 0 0 1 7 16V4A2 2 0 0 1 9 2H19M19 4H16V10L13.5 7.75L11 10V4H9V16H19M3 20A2 2 0 0 0 5 22H17V20H5V6H3Z"/></svg>]],
    ['pack_settings_book_open_variant'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12 21.5c-1.35-.85-3.8-1.5-5.5-1.5c-1.65 0-3.35.3-4.75 1.05c-.1.05-.15.05-.25.05c-.25 0-.5-.25-.5-.5V6c.6-.45 1.25-.75 2-1c1.11-.35 2.33-.5 3.5-.5c1.95 0 4.05.4 5.5 1.5c1.45-1.1 3.55-1.5 5.5-1.5c1.17 0 2.39.15 3.5.5c.75.25 1.4.55 2 1v14.6c0 .25-.25.5-.5.5c-.1 0-.15 0-.25-.05c-1.4-.75-3.1-1.05-4.75-1.05c-1.7 0-4.15.65-5.5 1.5M12 8v11.5c1.35-.85 3.8-1.5 5.5-1.5c1.2 0 2.4.15 3.5.5V7c-1.1-.35-2.3-.5-3.5-.5c-1.7 0-4.15.65-5.5 1.5m1 3.5c1.11-.68 2.6-1 4.5-1c.91 0 1.76.09 2.5.28V9.23c-.87-.15-1.71-.23-2.5-.23q-2.655 0-4.5.84zm4.5.17c-1.71 0-3.21.26-4.5.79v1.69c1.11-.65 2.6-.99 4.5-.99c1.04 0 1.88.08 2.5.24v-1.5c-.87-.16-1.71-.23-2.5-.23m2.5 2.9c-.87-.16-1.71-.24-2.5-.24c-1.83 0-3.33.27-4.5.8v1.69c1.11-.66 2.6-.99 4.5-.99c1.04 0 1.88.08 2.5.24z"/></svg>]],
    ['pack_settings_book_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M18,2A2,2 0 0,1 20,4V20A2,2 0 0,1 18,22H6A2,2 0 0,1 4,20V4A2,2 0 0,1 6,2H18M18,4H13V12L10.5,9.75L8,12V4H6V20H18V4Z"/></svg>]],
    ['pack_settings_bookshelf'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M9 3v15h3V3zm3 2l4 13l3-1l-4-13zM5 5v13h3V5zM3 19v2h18v-2z"/></svg>]],
    ['pack_settings_brush'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="m20.71 4.63l-1.34-1.34c-.37-.39-1.02-.39-1.41 0L9 12.25L11.75 15l8.96-8.96c.39-.39.39-1.04 0-1.41M7 14a3 3 0 0 0-3 3c0 1.31-1.16 2-2 2c.92 1.22 2.5 2 4 2a4 4 0 0 0 4-4a3 3 0 0 0-3-3"/></svg>]],
    ['pack_settings_bug'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M14 12h-4v-2h4m0 6h-4v-2h4m6-6h-2.81a6 6 0 0 0-1.82-1.96L17 4.41L15.59 3l-2.17 2.17a6 6 0 0 0-2.83 0L8.41 3L7 4.41l1.62 1.63C7.88 6.55 7.26 7.22 6.81 8H4v2h2.09c-.05.33-.09.66-.09 1v1H4v2h2v1c0 .34.04.67.09 1H4v2h2.81c1.04 1.79 2.97 3 5.19 3s4.15-1.21 5.19-3H20v-2h-2.09c.05-.33.09-.66.09-1v-1h2v-2h-2v-1c0-.34-.04-.67-.09-1H20z"/></svg>]],
    ['pack_settings_calendar_month_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M7 11h2v2H7zm14-6v14c0 1.11-.89 2-2 2H5a2 2 0 0 1-2-2V5c0-1.1.9-2 2-2h1V1h2v2h8V1h2v2h1a2 2 0 0 1 2 2M5 7h14V5H5zm14 12V9H5v10zm-4-6v-2h2v2zm-4 0v-2h2v2zm-4 2h2v2H7zm8 2v-2h2v2zm-4 0v-2h2v2z"/></svg>]],
    ['pack_settings_chart_line'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="m16 11.78l4.24-7.33l1.73 1l-5.23 9.05l-6.51-3.75L5.46 19H22v2H2V3h2v14.54L9.5 8z"/></svg>]],
    ['pack_settings_check'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M21,7L9,19L3.5,13.5L4.91,12.09L9,16.17L19.59,5.59L21,7Z"/></svg>]],
    ['pack_settings_chevron_left'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M15.41,16.58L10.83,12L15.41,7.41L14,6L8,12L14,18L15.41,16.58Z"/></svg>]],
    ['pack_settings_chevron_right'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M8.59,16.58L13.17,12L8.59,7.41L10,6L16,12L10,18L8.59,16.58Z"/></svg>]],
    ['pack_settings_chip'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M6 4h12v1h3v2h-3v2h3v2h-3v2h3v2h-3v2h3v2h-3v1H6v-1H3v-2h3v-2H3v-2h3v-2H3V9h3V7H3V5h3zm5 11v3h1v-3zm2 0v3h1v-3zm2 0v3h1v-3z"/></svg>]],
    ['pack_settings_clipboard_play_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M19 3h-4.18C14.25 1.44 12.53.64 11 1.2c-.86.3-1.5.96-1.82 1.8H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V5a2 2 0 0 0-2-2m-7 0a1 1 0 0 1 1 1a1 1 0 0 1-1 1a1 1 0 0 1-1-1a1 1 0 0 1 1-1M7 7h10V5h2v14H5V5h2zm3 10V9l5 4z"/></svg>]],
    ['pack_settings_clock_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12 20a8 8 0 0 0 8-8a8 8 0 0 0-8-8a8 8 0 0 0-8 8a8 8 0 0 0 8 8m0-18a10 10 0 0 1 10 10a10 10 0 0 1-10 10C6.47 22 2 17.5 2 12A10 10 0 0 1 12 2m.5 5v5.25l4.5 2.67l-.75 1.23L11 13V7z"/></svg>]],
    ['pack_settings_cloud_download_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M6.5 20q-2.28 0-3.89-1.57Q1 16.85 1 14.58q0-1.95 1.17-3.48q1.18-1.53 3.08-1.95q.43-1.8 2.13-3.42Q9.07 4.1 11 4.1q.83 0 1.41.59q.59.59.59 1.41v6.05l1.6-1.55L16 12l-4 4l-4-4l1.4-1.4l1.6 1.55V6.1q-1.9.35-2.95 1.84T7 11h-.5q-1.45 0-2.47 1.03Q3 13.05 3 14.5T4.03 17q1.02 1 2.47 1h12q1.05 0 1.77-.73q.73-.72.73-1.77t-.73-1.77Q19.55 13 18.5 13H17v-2q0-1.2-.55-2.24Q15.9 7.73 15 7V4.68q1.85.87 2.93 2.58Q19 9 19 11q1.73.2 2.86 1.5q1.14 1.28 1.14 3q0 1.88-1.31 3.19T18.5 20M12 11.05"/></svg>]],
    ['pack_settings_cog'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12 15.5A3.5 3.5 0 0 1 8.5 12A3.5 3.5 0 0 1 12 8.5a3.5 3.5 0 0 1 3.5 3.5a3.5 3.5 0 0 1-3.5 3.5m7.43-2.53c.04-.32.07-.64.07-.97s-.03-.66-.07-1l2.11-1.63c.19-.15.24-.42.12-.64l-2-3.46c-.12-.22-.39-.31-.61-.22l-2.49 1c-.52-.39-1.06-.73-1.69-.98l-.37-2.65A.506.506 0 0 0 14 2h-4c-.25 0-.46.18-.5.42l-.37 2.65c-.63.25-1.17.59-1.69.98l-2.49-1c-.22-.09-.49 0-.61.22l-2 3.46c-.13.22-.07.49.12.64L4.57 11c-.04.34-.07.67-.07 1s.03.65.07.97l-2.11 1.66c-.19.15-.25.42-.12.64l2 3.46c.12.22.39.3.61.22l2.49-1.01c.52.4 1.06.74 1.69.99l.37 2.65c.04.24.25.42.5.42h4c.25 0 .46-.18.5-.42l.37-2.65c.63-.26 1.17-.59 1.69-.99l2.49 1.01c.22.08.49 0 .61-.22l2-3.46c.12-.22.07-.49-.12-.64z"/></svg>]],
    ['pack_settings_content_copy'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M19,21H8V7H19M19,5H8A2,2 0 0,0 6,7V21A2,2 0 0,0 8,23H19A2,2 0 0,0 21,21V7A2,2 0 0,0 19,5M16,1H4A2,2 0 0,0 2,3V17H4V3H16V1Z"/></svg>]],
    ['pack_settings_content_cut'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M19,3L13,9L15,11L22,4V3M12,12.5A0.5,0.5 0 0,1 11.5,12A0.5,0.5 0 0,1 12,11.5A0.5,0.5 0 0,1 12.5,12A0.5,0.5 0 0,1 12,12.5M6,20A2,2 0 0,1 4,18C4,16.89 4.9,16 6,16A2,2 0 0,1 8,18C8,19.11 7.1,20 6,20M6,8A2,2 0 0,1 4,6C4,4.89 4.9,4 6,4A2,2 0 0,1 8,6C8,7.11 7.1,8 6,8M9.64,7.64C9.87,7.14 10,6.59 10,6A4,4 0 0,0 6,2A4,4 0 0,0 2,6A4,4 0 0,0 6,10C6.59,10 7.14,9.87 7.64,9.64L10,12L7.64,14.36C7.14,14.13 6.59,14 6,14A4,4 0 0,0 2,18A4,4 0 0,0 6,22A4,4 0 0,0 10,18C10,17.41 9.87,16.86 9.64,16.36L12,14L19,21H22V20L9.64,7.64Z"/></svg>]],
    ['pack_settings_content_paste'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M19,20H5V4H7V7H17V4H19M12,2A1,1 0 0,1 13,3A1,1 0 0,1 12,4A1,1 0 0,1 11,3A1,1 0 0,1 12,2M19,2H14.82C14.4,0.84 13.3,0 12,0C10.7,0 9.6,0.84 9.18,2H5A2,2 0 0,0 3,4V20A2,2 0 0,0 5,22H19A2,2 0 0,0 21,20V4A2,2 0 0,0 19,2Z"/></svg>]],
    ['pack_settings_content_save'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M15 9H5V5h10m-3 14a3 3 0 0 1-3-3a3 3 0 0 1 3-3a3 3 0 0 1 3 3a3 3 0 0 1-3 3m5-16H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V7z"/></svg>]],
    ['pack_settings_cursor_move'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M13,6V11H18V7.75L22.25,12L18,16.25V13H13V18H16.25L12,22.25L7.75,18H11V13H6V16.25L1.75,12L6,7.75V11H11V6H7.75L12,1.75L16.25,6H13Z"/></svg>]],
    ['pack_settings_delete_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M6 19a2 2 0 0 0 2 2h8a2 2 0 0 0 2-2V7H6zM8 9h8v10H8zm7.5-5l-1-1h-5l-1 1H5v2h14V4z"/></svg>]],
    ['pack_settings_division'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M19 13H5v-2h14zm-7-8a2 2 0 0 1 2 2a2 2 0 0 1-2 2a2 2 0 0 1-2-2a2 2 0 0 1 2-2m0 10a2 2 0 0 1 2 2a2 2 0 0 1-2 2a2 2 0 0 1-2-2a2 2 0 0 1 2-2"/></svg>]],
    ['pack_settings_dock_bottom'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M20 4H4a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2V6a2 2 0 0 0-2-2m0 9H4V6h16Z"/></svg>]],
    ['pack_settings_dots_grid'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12 16c1.1 0 2 .9 2 2s-.9 2-2 2s-2-.9-2-2s.9-2 2-2m0-6c1.1 0 2 .9 2 2s-.9 2-2 2s-2-.9-2-2s.9-2 2-2m0-6c1.1 0 2 .9 2 2s-.9 2-2 2s-2-.9-2-2s.9-2 2-2M6 16c1.1 0 2 .9 2 2s-.9 2-2 2s-2-.9-2-2s.9-2 2-2m0-6c1.1 0 2 .9 2 2s-.9 2-2 2s-2-.9-2-2s.9-2 2-2m0-6c1.1 0 2 .9 2 2s-.9 2-2 2s-2-.9-2-2s.9-2 2-2m12 12c1.1 0 2 .9 2 2s-.9 2-2 2s-2-.9-2-2s.9-2 2-2m0-6c1.1 0 2 .9 2 2s-.9 2-2 2s-2-.9-2-2s.9-2 2-2m0-6c1.1 0 2 .9 2 2s-.9 2-2 2s-2-.9-2-2s.9-2 2-2"/></svg>]],
    ['pack_settings_dots_horizontal'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M16,12A2,2 0 0,1 18,10A2,2 0 0,1 20,12A2,2 0 0,1 18,14A2,2 0 0,1 16,12M10,12A2,2 0 0,1 12,10A2,2 0 0,1 14,12A2,2 0 0,1 12,14A2,2 0 0,1 10,12M4,12A2,2 0 0,1 6,10A2,2 0 0,1 8,12A2,2 0 0,1 6,14A2,2 0 0,1 4,12Z"/></svg>]],
    ['pack_settings_download'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M5,20H19V18H5M19,9H15V3H9V9H5L12,16L19,9Z"/></svg>]],
    ['pack_settings_drag_horizontal_variant'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M21 11H3V9h18zm0 2H3v2h18z"/></svg>]],
    ['pack_settings_draw_pen'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M9.75 20.85c1.78-.7 1.39-2.63.49-3.85c-.89-1.25-2.12-2.11-3.36-2.94A9.8 9.8 0 0 1 4.54 12c-.28-.33-.85-.94-.27-1.06c.59-.12 1.61.46 2.13.68c.91.38 1.81.82 2.65 1.34l1.01-1.7C8.5 10.23 6.5 9.32 4.64 9.05c-1.06-.16-2.18.06-2.54 1.21c-.32.99.19 1.99.77 2.77c1.37 1.83 3.5 2.71 5.09 4.29c.34.33.75.72.95 1.18c.21.44.16.47-.31.47c-1.24 0-2.79-.97-3.8-1.61l-1.01 1.7c1.53.94 4.09 2.41 5.96 1.79m9.21-13.52L13.29 13H11v-2.29l5.67-5.68zm3.4-.78c-.01.3-.32.61-.64.92L19.2 10l-.87-.87l2.6-2.59l-.59-.59l-.67.67l-2.29-2.29l2.15-2.15c.24-.24.63-.24.86 0l1.43 1.43c.24.22.24.62 0 .86c-.21.21-.41.41-.41.61c-.02.2.18.42.38.59c.29.3.58.58.57.88"/></svg>]],
    ['pack_settings_eye_off'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M11.83 9L15 12.16V12a3 3 0 0 0-3-3zm-4.3.8l1.55 1.55c-.05.21-.08.42-.08.65a3 3 0 0 0 3 3c.22 0 .44-.03.65-.08l1.55 1.55c-.67.33-1.41.53-2.2.53a5 5 0 0 1-5-5c0-.79.2-1.53.53-2.2M2 4.27l2.28 2.28l.45.45C3.08 8.3 1.78 10 1 12c1.73 4.39 6 7.5 11 7.5c1.55 0 3.03-.3 4.38-.84l.43.42L19.73 22L21 20.73L3.27 3M12 7a5 5 0 0 1 5 5c0 .64-.13 1.26-.36 1.82l2.93 2.93c1.5-1.25 2.7-2.89 3.43-4.75c-1.73-4.39-6-7.5-11-7.5c-1.4 0-2.74.25-4 .7l2.17 2.15C10.74 7.13 11.35 7 12 7"/></svg>]],
    ['pack_settings_eye_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12,9A3,3 0 0,1 15,12A3,3 0 0,1 12,15A3,3 0 0,1 9,12A3,3 0 0,1 12,9M12,4.5C17,4.5 21.27,7.61 23,12C21.27,16.39 17,19.5 12,19.5C7,19.5 2.73,16.39 1,12C2.73,7.61 7,4.5 12,4.5M3.18,12C4.83,15.36 8.24,17.5 12,17.5C15.76,17.5 19.17,15.36 20.82,12C19.17,8.64 15.76,6.5 12,6.5C8.24,6.5 4.83,8.64 3.18,12Z"/></svg>]],
    ['pack_settings_file_cabinet'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M14,8H10V6H14V8M20,4V20C20,21.11 19.11,22 18,22H6C4.89,22 4,21.11 4,20V4A2,2 0 0,1 6,2H18C19.11,2 20,2.9 20,4M18,13H6V20H18V13M18,4H6V11H18V4M14,15H10V17H14V15Z"/></svg>]],
    ['pack_settings_file_document_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M6,2A2,2 0 0,0 4,4V20A2,2 0 0,0 6,22H18A2,2 0 0,0 20,20V8L14,2H6M6,4H13V9H18V20H6V4M8,12V14H16V12H8M8,16V18H13V16H8Z"/></svg>]],
    ['pack_settings_file_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M14,2H6A2,2 0 0,0 4,4V20A2,2 0 0,0 6,22H18A2,2 0 0,0 20,20V8L14,2M18,20H6V4H13V9H18V20Z"/></svg>]],
    ['pack_settings_file_tree'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M3 3h6v4H3zm12 7h6v4h-6zm0 7h6v4h-6zm-2-4H7v5h6v2H5V9h2v2h6z"/></svg>]],
    ['pack_settings_flash'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M7 2v11h3v9l7-12h-4l4-8z"/></svg>]],
    ['pack_settings_folder_home_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M20 6h-8l-2-2H4a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2m0 12H4V8h16m-7 9v-3h2v3h2v-4h2l-5-4l-5 4h2v4Z"/></svg>]],
    ['pack_settings_folder_open_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M6.1,10L4,18V8H21A2,2 0 0,0 19,6H12L10,4H4A2,2 0 0,0 2,6V18A2,2 0 0,0 4,20H19C19.9,20 20.7,19.4 20.9,18.5L23.2,10H6.1M19,18H6L7.6,12H20.6L19,18Z"/></svg>]],
    ['pack_settings_folder_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M20,18H4V8H20M20,6H12L10,4H4C2.89,4 2,4.89 2,6V18A2,2 0 0,0 4,20H20A2,2 0 0,0 22,18V8C22,6.89 21.1,6 20,6Z"/></svg>]],
    ['pack_settings_folder_plus_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M13 19c0 .34.04.67.09 1H4a2 2 0 0 1-2-2V6c0-1.11.89-2 2-2h6l2 2h8a2 2 0 0 1 2 2v5.81c-.61-.35-1.28-.59-2-.72V8H4v10h9.09c-.05.33-.09.66-.09 1m7-1v-3h-2v3h-3v2h3v3h2v-3h3v-2z"/></svg>]],
    ['pack_settings_format_horizontal_align_center'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M19 16v-3h4v-2h-4V8l-4 4zM5 8v3H1v2h4v3l4-4zm6 12h2V4h-2z"/></svg>]],
    ['pack_settings_format_list_bulleted'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M7,5H21V7H7V5M7,13V11H21V13H7M4,4.5A1.5,1.5 0 0,1 5.5,6A1.5,1.5 0 0,1 4,7.5A1.5,1.5 0 0,1 2.5,6A1.5,1.5 0 0,1 4,4.5M4,10.5A1.5,1.5 0 0,1 5.5,12A1.5,1.5 0 0,1 4,13.5A1.5,1.5 0 0,1 2.5,12A1.5,1.5 0 0,1 4,10.5M7,19V17H21V19H7M4,16.5A1.5,1.5 0 0,1 5.5,18A1.5,1.5 0 0,1 4,19.5A1.5,1.5 0 0,1 2.5,18A1.5,1.5 0 0,1 4,16.5Z"/></svg>]],
    ['pack_settings_format_underline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M5 21h14v-2H5zm7-4a6 6 0 0 0 6-6V3h-2.5v8a3.5 3.5 0 0 1-3.5 3.5A3.5 3.5 0 0 1 8.5 11V3H6v8a6 6 0 0 0 6 6"/></svg>]],
    ['pack_settings_gesture_double_tap'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M10,9A1,1 0 0,1 11,8A1,1 0 0,1 12,9V13.47L13.21,13.6L18.15,15.79C18.68,16.03 19,16.56 19,17.14V21.5C18.97,22.32 18.32,22.97 17.5,23H11C10.62,23 10.26,22.85 10,22.57L5.1,18.37L5.84,17.6C6.03,17.39 6.3,17.28 6.58,17.28H6.8L10,19V9M11,5A4,4 0 0,1 15,9C15,10.5 14.2,11.77 13,12.46V11.24C13.61,10.69 14,9.89 14,9A3,3 0 0,0 11,6A3,3 0 0,0 8,9C8,9.89 8.39,10.69 9,11.24V12.46C7.8,11.77 7,10.5 7,9A4,4 0 0,1 11,5M11,3A6,6 0 0,1 17,9C17,10.7 16.29,12.23 15.16,13.33L14.16,12.88C15.28,11.96 16,10.56 16,9A5,5 0 0,0 11,4A5,5 0 0,0 6,9C6,11.05 7.23,12.81 9,13.58V14.66C6.67,13.83 5,11.61 5,9A6,6 0 0,1 11,3Z"/></svg>]],
    ['pack_settings_gesture_swipe_down'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M10 9a1 1 0 0 1 1-1a1 1 0 0 1 1 1v4.47l1.21.13l4.94 2.19c.53.24.85.77.85 1.35v4.36c-.03.82-.68 1.47-1.5 1.5H11c-.38 0-.74-.15-1-.43l-4.9-4.2l.74-.77c.19-.21.46-.32.74-.32h.22L10 19zM1 9l3 3l3-3H5V3H3v6z"/></svg>]],
    ['pack_settings_gesture_swipe_up'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M10 9a1 1 0 0 1 1-1a1 1 0 0 1 1 1v4.47l1.21.13l4.94 2.19c.53.24.85.77.85 1.35v4.36c-.03.82-.68 1.47-1.5 1.5H11c-.38 0-.74-.15-1-.43l-4.9-4.2l.74-.77c.19-.21.46-.32.74-.32h.22L10 19zM7 6L4 3L1 6h2v6h2V6z"/></svg>]],
    ['pack_settings_grid_large'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M4 2h16a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H4c-1.08 0-2-.9-2-2V4a2 2 0 0 1 2-2m0 2v7h7V4zm0 16h7v-7H4zm16 0v-7h-7v7zm0-16h-7v7h7z"/></svg>]],
    ['pack_settings_harddisk'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M6,2H18A2,2 0 0,1 20,4V20A2,2 0 0,1 18,22H6A2,2 0 0,1 4,20V4A2,2 0 0,1 6,2M12,4A6,6 0 0,0 6,10C6,13.31 8.69,16 12.1,16L11.22,13.77C10.95,13.29 11.11,12.68 11.59,12.4L12.45,11.9C12.93,11.63 13.54,11.79 13.82,12.27L15.74,14.69C17.12,13.59 18,11.9 18,10A6,6 0 0,0 12,4M12,9A1,1 0 0,1 13,10A1,1 0 0,1 12,11A1,1 0 0,1 11,10A1,1 0 0,1 12,9M7,18A1,1 0 0,0 6,19A1,1 0 0,0 7,20A1,1 0 0,0 8,19A1,1 0 0,0 7,18M12.09,13.27L14.58,19.58L17.17,18.08L12.95,12.77L12.09,13.27Z"/></svg>]],
    ['pack_settings_history'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M13.5 8H12v5l4.28 2.54l.72-1.21l-3.5-2.08zM13 3a9 9 0 0 0-9 9H1l3.96 4.03L9 12H6a7 7 0 0 1 7-7a7 7 0 0 1 7 7a7 7 0 0 1-7 7c-1.93 0-3.68-.79-4.94-2.06l-1.42 1.42A8.9 8.9 0 0 0 13 21a9 9 0 0 0 9-9a9 9 0 0 0-9-9"/></svg>]],
    ['pack_settings_home_variant'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="m12 3l8 6v12h-5v-7H9v7H4V9z"/></svg>]],
    ['pack_settings_image_filter_hdr'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M14,6L10.25,11L13.1,14.8L11.5,16C9.81,13.75 7,10 7,10L1,18H23L14,6Z"/></svg>]],
    ['pack_settings_image_multiple_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M21,17H7V3H21M21,1H7A2,2 0 0,0 5,3V17A2,2 0 0,0 7,19H21A2,2 0 0,0 23,17V3A2,2 0 0,0 21,1M3,5H1V21A2,2 0 0,0 3,23H19V21H3M15.96,10.29L13.21,13.83L11.25,11.47L8.5,15H19.5L15.96,10.29Z"/></svg>]],
    ['pack_settings_incognito'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M17.06 13C15.2 13 13.64 14.33 13.24 16.1C12.29 15.69 11.42 15.8 10.76 16.09C10.35 14.31 8.79 13 6.94 13C4.77 13 3 14.79 3 17C3 19.21 4.77 21 6.94 21C9 21 10.68 19.38 10.84 17.32C11.18 17.08 12.07 16.63 13.16 17.34C13.34 19.39 15 21 17.06 21C19.23 21 21 19.21 21 17C21 14.79 19.23 13 17.06 13M6.94 19.86C5.38 19.86 4.13 18.58 4.13 17S5.39 14.14 6.94 14.14C8.5 14.14 9.75 15.42 9.75 17S8.5 19.86 6.94 19.86M17.06 19.86C15.5 19.86 14.25 18.58 14.25 17S15.5 14.14 17.06 14.14C18.62 14.14 19.88 15.42 19.88 17S18.61 19.86 17.06 19.86M22 10.5H2V12H22V10.5M15.53 2.63C15.31 2.14 14.75 1.88 14.22 2.05L12 2.79L9.77 2.05L9.72 2.04C9.19 1.89 8.63 2.17 8.43 2.68L6 9H18L15.56 2.68L15.53 2.63Z"/></svg>]],
    ['pack_settings_keyboard'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M19,10H17V8H19M19,13H17V11H19M16,10H14V8H16M16,13H14V11H16M16,17H8V15H16M7,10H5V8H7M7,13H5V11H7M8,11H10V13H8M8,8H10V10H8M11,11H13V13H11M11,8H13V10H11M20,5H4C2.89,5 2,5.89 2,7V17A2,2 0 0,0 4,19H20A2,2 0 0,0 22,17V7C22,5.89 21.1,5 20,5Z"/></svg>]],
    ['pack_settings_lightning_bolt'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M11 15H6l7-14v8h5l-7 14z"/></svg>]],
    ['pack_settings_link'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M3.9,12C3.9,10.29 5.29,8.9 7,8.9H11V7H7A5,5 0 0,0 2,12A5,5 0 0,0 7,17H11V15.1H7C5.29,15.1 3.9,13.71 3.9,12M8,13H16V11H8V13M17,7H13V8.9H17C18.71,8.9 20.1,10.29 20.1,12C20.1,13.71 18.71,15.1 17,15.1H13V17H17A5,5 0 0,0 22,12A5,5 0 0,0 17,7Z"/></svg>]],
    ['pack_settings_lock'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12,17A2,2 0 0,0 14,15C14,13.89 13.1,13 12,13A2,2 0 0,0 10,15A2,2 0 0,0 12,17M18,8A2,2 0 0,1 20,10V20A2,2 0 0,1 18,22H6A2,2 0 0,1 4,20V10C4,8.89 4.9,8 6,8H7V6A5,5 0 0,1 12,1A5,5 0 0,1 17,6V8H18M12,3A3,3 0 0,0 9,6V8H15V6A3,3 0 0,0 12,3Z"/></svg>]],
    ['pack_settings_magnify'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M9.5 3A6.5 6.5 0 0 1 16 9.5c0 1.61-.59 3.09-1.56 4.23l.27.27h.79l5 5l-1.5 1.5l-5-5v-.79l-.27-.27A6.52 6.52 0 0 1 9.5 16A6.5 6.5 0 0 1 3 9.5A6.5 6.5 0 0 1 9.5 3m0 2C7 5 5 7 5 9.5S7 14 9.5 14S14 12 14 9.5S12 5 9.5 5"/></svg>]],
    ['pack_settings_memory'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M17 17H7V7h10m4 4V9h-2V7a2 2 0 0 0-2-2h-2V3h-2v2h-2V3H9v2H7c-1.11 0-2 .89-2 2v2H3v2h2v2H3v2h2v2a2 2 0 0 0 2 2h2v2h2v-2h2v2h2v-2h2a2 2 0 0 0 2-2v-2h2v-2h-2v-2m-6 2h-2v-2h2m2-2H9v6h6z"/></svg>]],
    ['pack_settings_menu'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M3 6h18v2H3zm0 5h18v2H3zm0 5h18v2H3z"/></svg>]],
    ['pack_settings_note_plus_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M5 19V5h7v7h7v1c.7 0 1.37.13 2 .35V9l-6-6H5c-1.11 0-2 .89-2 2v14a2 2 0 0 0 2 2h8.35c-.22-.63-.35-1.3-.35-2zm9-14.5l5.5 5.5H14zM23 18v2h-3v3h-2v-3h-3v-2h3v-3h2v3z"/></svg>]],
    ['pack_settings_palette'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M17.5 12a1.5 1.5 0 0 1-1.5-1.5A1.5 1.5 0 0 1 17.5 9a1.5 1.5 0 0 1 1.5 1.5a1.5 1.5 0 0 1-1.5 1.5m-3-4A1.5 1.5 0 0 1 13 6.5A1.5 1.5 0 0 1 14.5 5A1.5 1.5 0 0 1 16 6.5A1.5 1.5 0 0 1 14.5 8m-5 0A1.5 1.5 0 0 1 8 6.5A1.5 1.5 0 0 1 9.5 5A1.5 1.5 0 0 1 11 6.5A1.5 1.5 0 0 1 9.5 8m-3 4A1.5 1.5 0 0 1 5 10.5A1.5 1.5 0 0 1 6.5 9A1.5 1.5 0 0 1 8 10.5A1.5 1.5 0 0 1 6.5 12M12 3a9 9 0 0 0-9 9a9 9 0 0 0 9 9a1.5 1.5 0 0 0 1.5-1.5c0-.39-.15-.74-.39-1c-.23-.27-.38-.62-.38-1a1.5 1.5 0 0 1 1.5-1.5H16a5 5 0 0 0 5-5c0-4.42-4.03-8-9-8"/></svg>]],
    ['pack_settings_pan_horizontal'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="m7 8l-4.5 4L7 16zm10 0v8l4.5-4zm-5 2a2 2 0 0 0-2 2a2 2 0 0 0 2 2a2 2 0 0 0 2-2a2 2 0 0 0-2-2"/></svg>]],
    ['pack_settings_pause'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M14,19H18V5H14M6,19H10V5H6V19Z"/></svg>]],
    ['pack_settings_pencil_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M14.06,9L15,9.94L5.92,19H5V18.08L14.06,9M17.66,3C17.41,3 17.15,3.1 16.96,3.29L15.13,5.12L18.88,8.87L20.71,7.04C21.1,6.65 21.1,6 20.71,5.63L18.37,3.29C18.17,3.09 17.92,3 17.66,3M14.06,6.19L3,17.25V21H6.75L17.81,9.94L14.06,6.19Z"/></svg>]],
    ['pack_settings_play'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M8 5.14v14l11-7z"/></svg>]],
    ['pack_settings_power_plug'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M16,7V3H14V7H10V3H8V7H8C7,7 6,8 6,9V14.5L9.5,18V21H14.5V18L18,14.5V9C18,8 17,7 16,7Z"/></svg>]],
    ['pack_settings_receipt_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M19.5 3.5L18 2l-1.5 1.5L15 2l-1.5 1.5L12 2l-1.5 1.5L9 2L7.5 3.5L6 2L4.5 3.5L3 2v20l1.5-1.5L6 22l1.5-1.5L9 22l1.5-1.5L12 22l1.5-1.5L15 22l1.5-1.5L18 22l1.5-1.5L21 22V2zM19 19H5V5h14z"/></svg>]],
    ['pack_settings_reflect_horizontal'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M22,20H14A1,1 0 0,1 13,19V4.97C13,4.5 13.31,4.12 13.74,4C14.19,3.88 14.65,4.08 14.87,4.47L22.89,18.5C23.07,18.81 23.07,19.19 22.89,19.5C22.71,19.81 22.38,20 22,20M2,20C1.62,20 1.29,19.81 1.11,19.5C0.93,19.19 0.93,18.81 1.11,18.5L9.13,4.47C9.35,4.08 9.81,3.88 10.26,4C10.69,4.12 11,4.5 11,4.97V19A1,1 0 0,1 10,20H2M9,18V8.74L3.71,18H9Z"/></svg>]],
    ['pack_settings_refresh'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M17.65,6.35C16.2,4.9 14.21,4 12,4A8,8 0 0,0 4,12A8,8 0 0,0 12,20C15.73,20 18.84,17.45 19.73,14H17.65C16.83,16.33 14.61,18 12,18A6,6 0 0,1 6,12A6,6 0 0,1 12,6C13.66,6 15.14,6.69 16.22,7.78L13,11H20V4L17.65,6.35Z"/></svg>]],
    ['pack_settings_restart'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12,4C14.1,4 16.1,4.8 17.6,6.3C20.7,9.4 20.7,14.5 17.6,17.6C15.8,19.5 13.3,20.2 10.9,19.9L11.4,17.9C13.1,18.1 14.9,17.5 16.2,16.2C18.5,13.9 18.5,10.1 16.2,7.7C15.1,6.6 13.5,6 12,6V10.6L7,5.6L12,0.6V4M6.3,17.6C3.7,15 3.3,11 5.1,7.9L6.6,9.4C5.5,11.6 5.9,14.4 7.8,16.2C8.3,16.7 8.9,17.1 9.6,17.4L9,19.4C8,19 7.1,18.4 6.3,17.6Z"/></svg>]],
    ['pack_settings_restore'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M13,3A9,9 0 0,0 4,12H1L4.89,15.89L4.96,16.03L9,12H6A7,7 0 0,1 13,5A7,7 0 0,1 20,12A7,7 0 0,1 13,19C11.07,19 9.32,18.21 8.06,16.94L6.64,18.36C8.27,20 10.5,21 13,21A9,9 0 0,0 22,12A9,9 0 0,0 13,3Z"/></svg>]],
    ['pack_settings_selection'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M2,4C2,2.89 2.9,2 4,2H7V4H4V7H2V4M22,4V7H20V4H17V2H20A2,2 0 0,1 22,4M20,20V17H22V20C22,21.11 21.1,22 20,22H17V20H20M2,20V17H4V20H7V22H4A2,2 0 0,1 2,20M10,2H14V4H10V2M10,20H14V22H10V20M20,10H22V14H20V10M2,10H4V14H2V10Z"/></svg>]],
    ['pack_settings_send'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M2,21L23,12L2,3V10L17,12L2,14V21Z"/></svg>]],
    ['pack_settings_sleep'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M23,12H17V10L20.39,6H17V4H23V6L19.62,10H23V12M15,16H9V14L12.39,10H9V8H15V10L11.62,14H15V16M7,20H1V18L4.39,14H1V12H7V14L3.62,18H7V20Z"/></svg>]],
    ['pack_settings_sort_alphabetical_ascending'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M19 17H22L18 21L14 17H17V3H19M11 13V15L7.67 19H11V21H5V19L8.33 15H5V13M9 3H7C5.9 3 5 3.9 5 5V11H7V9H9V11H11V5C11 3.9 10.11 3 9 3M9 7H7V5H9Z"/></svg>]],
    ['pack_settings_sort_alphabetical_descending'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M19 7H22L18 3L14 7H17V21H19M11 13V15L7.67 19H11V21H5V19L8.33 15H5V13M9 3H7C5.9 3 5 3.9 5 5V11H7V9H9V11H11V5C11 3.9 10.11 3 9 3M9 7H7V5H9Z"/></svg>]],
    ['pack_settings_sort_alphabetical_variant'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="m9.25 5l3.25-3.25L15.75 5zm6.5 14l-3.25 3.25L9.25 19zm-6.86-4.7H6L5.28 17H2.91L6 7h3l3.13 10H9.67zm-2.56-1.62h2.23l-.63-2.12l-.26-.97l-.25-.96h-.03l-.22.97l-.24.98zM13.05 17v-1.26l4.75-6.77v-.06h-4.3V7h7.23v1.34L16.09 15v.08h4.71V17z"/></svg>]],
    ['pack_settings_sort_variant'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M3 13h12v-2H3m0-5v2h18V6M3 18h6v-2H3z"/></svg>]],
    ['pack_settings_square_edit_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M5 3c-1.11 0-2 .89-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7h-2v7H5V5h7V3zm12.78 1a.7.7 0 0 0-.48.2l-1.22 1.21l2.5 2.5L19.8 6.7c.26-.26.26-.7 0-.95L18.25 4.2c-.13-.13-.3-.2-.47-.2m-2.41 2.12L8 13.5V16h2.5l7.37-7.38z"/></svg>]],
    ['pack_settings_star'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12 17.27L18.18 21l-1.64-7.03L22 9.24l-7.19-.62L12 2L9.19 8.62L2 9.24l5.45 4.73L5.82 21z"/></svg>]],
    ['pack_settings_star_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12,15.39L8.24,17.66L9.23,13.38L5.91,10.5L10.29,10.13L12,6.09L13.71,10.13L18.09,10.5L14.77,13.38L15.76,17.66M22,9.24L14.81,8.63L12,2L9.19,8.63L2,9.24L7.45,13.97L5.82,21L12,17.27L18.18,21L16.54,13.97L22,9.24Z"/></svg>]],
    ['pack_settings_sync'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12,18A6,6 0 0,1 6,12C6,11 6.25,10.03 6.7,9.2L5.24,7.74C4.46,8.97 4,10.43 4,12A8,8 0 0,0 12,20V23L16,19L12,15M12,4V1L8,5L12,9V6A6,6 0 0,1 18,12C18,13 17.75,13.97 17.3,14.8L18.76,16.26C19.54,15.03 20,13.57 20,12A8,8 0 0,0 12,4Z"/></svg>]],
    ['pack_settings_table_row'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M22,14A2,2 0 0,1 20,16H4A2,2 0 0,1 2,14V10A2,2 0 0,1 4,8H20A2,2 0 0,1 22,10V14M4,14H8V10H4V14M10,14H14V10H10V14M16,14H20V10H16V14Z"/></svg>]],
    ['pack_settings_tag'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M5.5,7A1.5,1.5 0 0,1 4,5.5A1.5,1.5 0 0,1 5.5,4A1.5,1.5 0 0,1 7,5.5A1.5,1.5 0 0,1 5.5,7M21.41,11.58L12.41,2.58C12.05,2.22 11.55,2 11,2H4C2.89,2 2,2.89 2,4V11C2,11.55 2.22,12.05 2.59,12.41L11.58,21.41C11.95,21.77 12.45,22 13,22C13.55,22 14.05,21.77 14.41,21.41L21.41,14.41C21.78,14.05 22,13.55 22,13C22,12.44 21.77,11.94 21.41,11.58Z"/></svg>]],
    ['pack_settings_tag_multiple_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M6.5 10C7.3 10 8 9.3 8 8.5S7.3 7 6.5 7 5 7.7 5 8.5 5.7 10 6.5 10M9 6L16 13L11 18L4 11V6H9M9 4H4C2.9 4 2 4.9 2 6V11C2 11.6 2.2 12.1 2.6 12.4L9.6 19.4C9.9 19.8 10.4 20 11 20S12.1 19.8 12.4 19.4L17.4 14.4C17.8 14 18 13.5 18 13C18 12.4 17.8 11.9 17.4 11.6L10.4 4.6C10.1 4.2 9.6 4 9 4M13.5 5.7L14.5 4.7L21.4 11.6C21.8 12 22 12.5 22 13S21.8 14.1 21.4 14.4L16 19.8L15 18.8L20.7 13L13.5 5.7Z"/></svg>]],
    ['pack_settings_tag_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="m21.41 11.58l-9-9A2 2 0 0 0 11 2H4a2 2 0 0 0-2 2v7a2 2 0 0 0 .59 1.42l9 9A2 2 0 0 0 13 22a2 2 0 0 0 1.41-.59l7-7A2 2 0 0 0 22 13a2 2 0 0 0-.59-1.42M13 20l-9-9V4h7l9 9M6.5 5A1.5 1.5 0 1 1 5 6.5A1.5 1.5 0 0 1 6.5 5"/></svg>]],
    ['pack_settings_thermometer_lines'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M17 3h4v2h-4zm0 4h4v2h-4zm0 4h4v2h-3.25l-.75-.9zm4 4v2h-2c0-.69-.1-1.37-.29-2zM7 3v2H3V3zm0 4v2H3V7zm0 4v1.1l-.75.9H3v-2zm-4 4h2.29c-.19.63-.29 1.31-.29 2H3zm12-2V5c0-1.66-1.34-3-3-3S9 3.34 9 5v8c-2.21 1.66-2.66 4.79-1 7s4.79 2.66 7 1s2.66-4.79 1-7a4.7 4.7 0 0 0-1-1m-3-9c.55 0 1 .45 1 1v3h-2V5c0-.55.45-1 1-1"/></svg>]],
    ['pack_settings_toggle_switch'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M17 7H7a5 5 0 0 0-5 5a5 5 0 0 0 5 5h10a5 5 0 0 0 5-5a5 5 0 0 0-5-5m0 8a3 3 0 0 1-3-3a3 3 0 0 1 3-3a3 3 0 0 1 3 3a3 3 0 0 1-3 3"/></svg>]],
    ['pack_settings_tools'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M21.71 20.29L20.29 21.71A1 1 0 0 1 18.88 21.71L7 9.85A3.81 3.81 0 0 1 6 10A4 4 0 0 1 2.22 4.7L4.76 7.24L5.29 6.71L6.71 5.29L7.24 4.76L4.7 2.22A4 4 0 0 1 10 6A3.81 3.81 0 0 1 9.85 7L21.71 18.88A1 1 0 0 1 21.71 20.29M2.29 18.88A1 1 0 0 0 2.29 20.29L3.71 21.71A1 1 0 0 0 5.12 21.71L10.59 16.25L7.76 13.42M20 2L16 4V6L13.83 8.17L15.83 10.17L18 8H20L22 4Z"/></svg>]],
    ['pack_settings_translate'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="m12.87 15.07l-2.54-2.51l.03-.03A17.5 17.5 0 0 0 14.07 6H17V4h-7V2H8v2H1v2h11.17C11.5 7.92 10.44 9.75 9 11.35C8.07 10.32 7.3 9.19 6.69 8h-2c.73 1.63 1.73 3.17 2.98 4.56l-5.09 5.02L4 19l5-5l3.11 3.11zM18.5 10h-2L12 22h2l1.12-3h4.75L21 22h2zm-2.62 7l1.62-4.33L19.12 17z"/></svg>]],
    ['pack_settings_view_grid_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M3 11h8V3H3m2 2h4v4H5m8 12h8v-8h-8m2 2h4v4h-4M3 21h8v-8H3m2 2h4v4H5m8-16v8h8V3m-2 6h-4V5h4Z"/></svg>]],
    ['pack_settings_view_list_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M3 5v14h17V5zm4 2v2H5V7zm-2 6v-2h2v2zm0 2h2v2H5zm13 2H9v-2h9zm0-4H9v-2h9zm0-4H9V7h9z"/></svg>]],
    ['pack_settings_view_quilt'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M10 5v6h11V5m-5 13h5v-6h-5M4 18h5V5H4m6 13h5v-6h-5z"/></svg>]],
    ['pack_settings_wallpaper'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M4 4h7V2H4a2 2 0 0 0-2 2v7h2zm6 9l-4 5h12l-3-4l-2.03 2.71zm7-4.5A1.5 1.5 0 0 0 15.5 7A1.5 1.5 0 0 0 14 8.5a1.5 1.5 0 0 0 1.5 1.5A1.5 1.5 0 0 0 17 8.5M20 2h-7v2h7v7h2V4a2 2 0 0 0-2-2m0 18h-7v2h7a2 2 0 0 0 2-2v-7h-2zM4 13H2v7a2 2 0 0 0 2 2h7v-2H4z"/></svg>]],
    ['pack_settings_weather_night'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="m17.75 4.09l-2.53 1.94l.91 3.06l-2.63-1.81l-2.63 1.81l.91-3.06l-2.53-1.94L12.44 4l1.06-3l1.06 3zm3.5 6.91l-1.64 1.25l.59 1.98l-1.7-1.17l-1.7 1.17l.59-1.98L15.75 11l2.06-.05L18.5 9l.69 1.95zm-2.28 4.95c.83-.08 1.72 1.1 1.19 1.85c-.32.45-.66.87-1.08 1.27C15.17 23 8.84 23 4.94 19.07c-3.91-3.9-3.91-10.24 0-14.14c.4-.4.82-.76 1.27-1.08c.75-.53 1.93.36 1.85 1.19c-.27 2.86.69 5.83 2.89 8.02a9.96 9.96 0 0 0 8.02 2.89m-1.64 2.02a12.08 12.08 0 0 1-7.8-3.47c-2.17-2.19-3.33-5-3.49-7.82c-2.81 3.14-2.7 7.96.31 10.98c3.02 3.01 7.84 3.12 10.98.31"/></svg>]],
    ['pack_settings_weather_sunny'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M12,7A5,5 0 0,1 17,12A5,5 0 0,1 12,17A5,5 0 0,1 7,12A5,5 0 0,1 12,7M12,9A3,3 0 0,0 9,12A3,3 0 0,0 12,15A3,3 0 0,0 15,12A3,3 0 0,0 12,9M12,2L14.39,5.42C13.65,5.15 12.84,5 12,5C11.16,5 10.35,5.15 9.61,5.42L12,2M3.34,7L7.5,6.65C6.9,7.16 6.36,7.78 5.94,8.5C5.5,9.24 5.25,10 5.11,10.79L3.34,7M3.36,17L5.12,13.23C5.26,14 5.53,14.78 5.95,15.5C6.37,16.24 6.91,16.86 7.5,17.37L3.36,17M20.65,7L18.88,10.79C18.74,10 18.47,9.23 18.05,8.5C17.63,7.78 17.1,7.15 16.5,6.64L20.65,7M20.64,17L16.5,17.36C17.09,16.85 17.62,16.22 18.04,15.5C18.46,14.77 18.73,14 18.87,13.21L20.64,17M12,22L9.59,18.56C10.33,18.83 11.14,19 12,19C12.82,19 13.63,18.83 14.37,18.56L12,22Z"/></svg>]],
    ['pack_settings_widgets'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M3 3h8v4.34l5.66-5.65l5.65 5.65L16.66 13H21v8h-8v-8h3.66L11 7.34V11H3zm0 10h8v8H3z"/></svg>]],
    ['pack_settings_wifi'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="m12 21l3.6-4.8c-1-.75-2.25-1.2-3.6-1.2s-2.6.45-3.6 1.2zm0-18C7.95 3 4.21 4.34 1.2 6.6L3 9c2.5-1.88 5.62-3 9-3s6.5 1.12 9 3l1.8-2.4C19.79 4.34 16.05 3 12 3m0 6c-2.7 0-5.19.89-7.2 2.4l1.8 2.4C8.1 12.67 9.97 12 12 12s3.9.67 5.4 1.8l1.8-2.4C17.19 9.89 14.7 9 12 9"/></svg>]],
    ['pack_settings_wifi_off'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path fill="#000" d="M2.28,3L1,4.27L2.47,5.74C2.04,6 1.61,6.29 1.2,6.6L3,9C3.53,8.6 4.08,8.25 4.66,7.93L6.89,10.16C6.15,10.5 5.44,10.91 4.8,11.4L6.6,13.8C7.38,13.22 8.26,12.77 9.2,12.47L11.75,15C10.5,15.07 9.34,15.5 8.4,16.2L12,21L14.46,17.73L17.74,21L19,19.72M12,3C9.85,3 7.8,3.38 5.9,4.07L8.29,6.47C9.5,6.16 10.72,6 12,6C15.38,6 18.5,7.11 21,9L22.8,6.6C19.79,4.34 16.06,3 12,3M12,9C11.62,9 11.25,9 10.88,9.05L14.07,12.25C15.29,12.53 16.43,13.07 17.4,13.8L19.2,11.4C17.2,9.89 14.7,9 12,9Z"/></svg>]],
    ['pack_share'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 36 36" version="1.1"  preserveAspectRatio="xMidYMid meet" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>share-solid</title>
    <path class="clr-i-solid clr-i-solid-path-1" d="M27.53,24a5,5,0,0,0-3.6,1.55L11.74,19.45a4.47,4.47,0,0,0,0-2.8l12.21-6.21a5.12,5.12,0,1,0-1.07-1.7L10.79,14.89a5,5,0,1,0,0,6.33l12.06,6.07A4.93,4.93,0,0,0,22.54,29a5,5,0,1,0,5-5Z"></path>
    <rect x="0" y="0" width="36" height="36" fill-opacity="0"/>
</svg>]],
    ['pack_skip_left'] = [[<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg xmlns="http://www.w3.org/2000/svg" version="1.1" width="48" height="48" viewBox="0 0 48 48">
  <path fill="#000000" fill-opacity="1" stroke-width="0.205196" stroke-linejoin="round"
    d="M 18.682479,24.000001 33.833334,40 H 29.727073 L 14.166666,23.999888 29.727073,8.0000003 h 4.106261 z"/>
  <line x1="10" y1="8" x2="10" y2="40" stroke="#000000" stroke-width="3" stroke-linecap="butt"/>
</svg>]],
    ['pack_skip_right'] = [[<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg xmlns="http://www.w3.org/2000/svg" version="1.1" width="48" height="48" viewBox="0 0 48 48">
  <path fill="#000000" fill-opacity="1" stroke-width="0.205196" stroke-linejoin="round"
    d="M 29.317521,24.000001 14.166666,40 h 4.106261 L 33.833334,23.999888 18.272927,8.0000003 h -4.106261 z"/>
  <line x1="38" y1="8" x2="38" y2="40" stroke="#000000" stroke-width="3" stroke-linecap="butt"/>
</svg>]],
    ['pack_sleep'] = [[<?xml version="1.0" encoding="utf-8"?>

<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 192 192" xmlns="http://www.w3.org/2000/svg" fill="none">

<g stroke="#000000" stroke-linecap="round" stroke-linejoin="round" stroke-width="12" clip-path="url(#a)">

<path d="M30 22h62L30 96h62m25-24h46l-46 55h46m-109 0h36l-36 43h36"/>

</g>

<defs>

<clipPath id="a">

<path fill="#ffffff" d="M0 0h192v192H0z"/>

</clipPath>

</defs>

</svg>]],
    ['pack_sort'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
  <path d="M8 4v16m-4-4 4 4 4-4m2-11h6m-6 5h4m-4 5h2"/>
</svg>]],
    ['pack_speed'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 36 36" version="1.1"  preserveAspectRatio="xMidYMid meet" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>dashboard-solid</title>
    <path class="clr-i-solid clr-i-solid-path-1" d="M18,4.25A16.49,16.49,0,0,0,5.4,31.4l.3.35H30.3l.3-.35A16.49,16.49,0,0,0,18,4.25Zm8.6,9.48-5.92,5.81a3,3,0,1,1-1.41-1.42l5.91-5.81Zm-23,6.17H7v2H3.56c0-.39-.05-.77-.05-1.17S3.53,20.18,3.55,19.9Zm4.88-10,2.46,2.46L9.47,13.74,7,11.29A14.57,14.57,0,0,1,8.43,9.87ZM19,9.79H17V6.29c.32,0,.63,0,1,0s.7,0,1,.05ZM32.49,20.74c0,.39,0,.79-.05,1.17H28.92v-2h3.53C32.47,20.18,32.49,20.46,32.49,20.74Z"></path>
    <rect x="0" y="0" width="36" height="36" fill-opacity="0"/>
</svg>]],
    ['pack_sun'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<circle cx="12" cy="12" r="5.09677" fill="#000000"/>
<path fill-rule="evenodd" clip-rule="evenodd" d="M12.9556 3.08065C12.9556 2.55286 12.5277 2.125 12 2.125C11.4722 2.125 11.0443 2.55286 11.0443 3.08065L11.0443 5.64078C11.3561 5.59432 11.6753 5.57024 12 5.57024C12.3247 5.57024 12.6438 5.59431 12.9556 5.64076L12.9556 3.08065ZM12.9556 18.3594C12.6438 18.4059 12.3247 18.4299 12 18.4299C11.6753 18.4299 11.3561 18.4058 11.0443 18.3594L11.0443 20.9194C11.0443 21.4471 11.4722 21.875 12 21.875C12.5277 21.875 12.9556 21.4471 12.9556 20.9194L12.9556 18.3594Z" fill="#000000"/>
<path fill-rule="evenodd" clip-rule="evenodd" d="M20.9194 12.9556C21.4471 12.9556 21.875 12.5277 21.875 12C21.875 11.4722 21.4471 11.0443 20.9194 11.0443L18.3592 11.0443C18.4057 11.3561 18.4298 11.6753 18.4298 12C18.4298 12.3247 18.4057 12.6438 18.3592 12.9556L20.9194 12.9556ZM5.6406 12.9556C5.59415 12.6438 5.57008 12.3247 5.57008 12C5.57008 11.6753 5.59416 11.3561 5.64062 11.0443L3.08064 11.0443C2.55286 11.0443 2.125 11.4722 2.125 12C2.125 12.5277 2.55286 12.9556 3.08064 12.9556L5.6406 12.9556Z" fill="#000000"/>
<path fill-rule="evenodd" clip-rule="evenodd" d="M18.9828 6.36876C19.356 5.99555 19.356 5.39047 18.9828 5.01727C18.6096 4.64407 18.0045 4.64407 17.6313 5.01727L15.8209 6.82764C16.0743 7.01528 16.3169 7.22391 16.5466 7.45354C16.7762 7.68315 16.9848 7.92581 17.1724 8.17912L18.9828 6.36876ZM8.17898 17.1725C7.92567 16.9849 7.68302 16.7763 7.45341 16.5467C7.22378 16.3171 7.01514 16.0744 6.82751 15.8211L5.01742 17.6311C4.64422 18.0043 4.64422 18.6094 5.01742 18.9826C5.39062 19.3558 5.9957 19.3558 6.36891 18.9826L8.17898 17.1725Z" fill="#000000"/>
<path fill-rule="evenodd" clip-rule="evenodd" d="M6.36888 5.01722C5.99568 4.64402 5.3906 4.64402 5.01739 5.01722C4.64419 5.39043 4.64419 5.99551 5.01739 6.36871L6.82776 8.17908C7.0154 7.92574 7.22403 7.68306 7.45366 7.45342C7.68327 7.22381 7.92593 7.0152 8.17924 6.82758L6.36888 5.01722ZM17.1727 15.821C16.9851 16.0743 16.7764 16.317 16.5468 16.5466C16.3172 16.7762 16.0745 16.9849 15.8212 17.1725L17.6313 18.9826C18.0045 19.3558 18.6095 19.3558 18.9828 18.9826C19.356 18.6094 19.356 18.0043 18.9828 17.6311L17.1727 15.821Z" fill="#000000"/>
</svg>]],
    ['pack_swap_horizontal'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path fill="#000" d="M21,9L17,5V8H10V10H17V13M7,11L3,15L7,19V16H14V14H7V11Z"/>
</svg>]],
    ['pack_tab_authors'] = [[<?xml version="1.0" encoding="utf-8"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 1024 1024" fill="#000000" class="icon"  version="1.1" xmlns="http://www.w3.org/2000/svg"><path d="M309.52 494.12c-1.94 0-3.47 0.28-4.67 0.76 1.63-0.49 3.37-0.76 5.16-0.76h-0.49z m535.61 213.4c0.05-0.99 0.18-1.96 0.39-2.9-0.23 0.43-0.35 1.35-0.39 2.9z m35.73-394.23c0.01-0.04 0.01-0.09 0.01-0.13v-0.46c0 0.2 0 0.4-0.01 0.59z m-35.75-0.06c0 0.04 0 0.08 0.01 0.12-0.01-0.21-0.01-0.43-0.01-0.65v0.53z" /><path stroke="#000000" stroke-width="10" stroke-linejoin="round" d="M866.673 849.43a348 348 0 0 0-32.69-107.48c-3.26-6.62-6.71-13.13-10.37-19.51a0.21 0.21 0 0 0-0.04-0.06c-15.86-26.86-35.32-51.8-58-74.06l-0.01-0.01c-4.93-4.84-10.01-9.56-15.24-14.14-37.29-32.68-80.34-56.91-126.25-71.65 8.31-4.6 16.35-9.76 24.07-15.47 8.79-6.48 17.16-13.68 25.03-21.55 41.39-41.39 64.19-96.43 64.19-154.97 0-58.54-22.8-113.58-64.19-154.97-40.64-40.64-94.44-63.35-151.78-64.17-0.91-0.01-1.82-0.02-2.73-0.02-0.91 0-1.82 0.01-2.73 0.02-57.34 0.82-111.14 23.53-151.78 64.17-41.39 41.39-64.19 96.43-64.19 154.97 0 58.54 22.8 113.58 64.19 154.97 7.87 7.87 16.24 15.07 25.03 21.55 7.72 5.71 15.76 10.87 24.07 15.47-45.91 14.74-88.96 38.97-126.25 71.65-5.23 4.58-10.31 9.3-15.24 14.14-22.7 22.28-42.18 47.24-58.05 74.13-3.66 6.38-7.11 12.89-10.37 19.51a348 348 0 0 0-32.69 107.48c-1.61 12 6.81 23.03 18.8 24.64 0.99 0.13 1.98 0.2 2.95 0.2 0.89 0 1.76-0.05 2.63-0.16 8.67-1.89 15.67-8.96 17.03-18.25 10.1-69.32 43.14-132.31 90.63-180.28 56.36-56.95 133.07-92.74 215.97-92.88h0.47c82.72 0.28 159.25 36.04 215.5 92.88 47.49 47.97 80.53 110.96 90.63 180.28 1.36 9.27 8.33 16.33 16.98 18.24 0.02 0 0.03 0.01 0.05 0.01 0.87 0.11 1.74 0.16 2.63 0.16 0.97 0 1.96-0.07 2.95-0.2 11.99-1.61 20.41-12.64 18.8-24.64z m-348.48-303.57c-0.44 0-0.88 0-1.32-0.01-81.8-0.6-154.73-57.43-174.66-133.66-0.22-0.83-0.44-1.67-0.64-2.51-3.12-12.6-4.78-25.7-4.78-39.15s1.66-26.7 4.78-39.52c0.2-0.86 0.42-1.71 0.64-2.56 20.04-78.14 93.65-140.25 175.98-140.25h0.94c82.33 0 155.94 62.11 175.98 140.25 0.22 0.85 0.44 1.7 0.64 2.56 3.12 12.82 4.78 26.07 4.78 39.52 0 13.45-1.66 26.55-4.78 39.15-0.2 0.84-0.42 1.68-0.64 2.51-19.93 76.23-92.86 133.06-174.66 133.66-0.75 0.01-1.5 0.01-2.26 0.01z" /></svg>]],
    ['pack_tab_books'] = [[<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg
   xmlns:dc="http://purl.org/dc/elements/1.1/"
   xmlns:cc="http://creativecommons.org/ns#"
   xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
   xmlns:svg="http://www.w3.org/2000/svg"
   xmlns="http://www.w3.org/2000/svg"
   xmlns:sodipodi="http://sodipodi.sourceforge.net/DTD/sodipodi-0.dtd"
   xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape"
   version="1.1"
   width="48"
   height="48"
   viewBox="0 0 48 48"
   enable-background="new 0 0 24.00 24.00"
   xml:space="preserve"
   id="svg4"
   sodipodi:docname="appbar.book.open.svg"
   inkscape:version="1.0.1 (3bc2e813f5, 2020-09-07)"><sodipodi:namedview
   pagecolor="#ffffff"
   bordercolor="#666666"
   borderopacity="1"
   objecttolerance="10"
   gridtolerance="10"
   guidetolerance="10"
   inkscape:pageopacity="0"
   inkscape:pageshadow="2"
   inkscape:window-width="1914"
   inkscape:window-height="1004"
   id="namedview11"
   showgrid="true"
   inkscape:zoom="1"
   inkscape:cx="24"
   inkscape:cy="24"
   inkscape:window-x="0"
   inkscape:window-y="54"
   inkscape:window-maximized="0"
   inkscape:current-layer="svg4"
   inkscape:document-rotation="0"><inkscape:grid
     type="xygrid"
     id="grid7036"
     originx="0"
     originy="0" /></sodipodi:namedview><metadata
   id="metadata10"><rdf:RDF><cc:Work
       rdf:about=""><dc:format>image/svg+xml</dc:format><dc:type
         rdf:resource="http://purl.org/dc/dcmitype/StillImage" /><dc:title /></cc:Work></rdf:RDF></metadata><defs
   id="defs8">















	

		
	</defs>

<path
   id="path1054"
   style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;stroke-opacity:1"
   d="M 24,14.666667 C 29.333333,9.3333336 31.333333,9.3333336 38,9.3333336 M 24,37.333333 C 28.614032,33.333333 31.333333,32 38,32 m 0,0 V 9.3333336 M 24,14.666667 c 0.171488,5.812943 0,22.666666 0,22.666666"
   sodipodi:nodetypes="cccccccc" /><path
   id="path1054-7"
   style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;stroke-opacity:1"
   d="M 39.28119,13.08902 C 40.12712,13.0283 41.028743,13 42,13 M 26.166666,39.833333 C 30.7807,35.833333 35.333333,36 42,36 m 0,0 V 13"
   sodipodi:nodetypes="cccccc" /><path
   id="path1099"
   style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;stroke-opacity:1"
   d="M 24,14.666667 C 18.666666,9.3333336 16.666666,9.3333336 9.9999999,9.3333336 M 24,37.333333 C 19.385967,33.333333 16.666666,32 9.9999999,32 m 0,0 V 9.3333336 M 24,14.666667 c -0.171488,5.812943 0,22.666666 0,22.666666"
   sodipodi:nodetypes="cccccccc" /><path
   style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:butt;stroke-linejoin:miter;stroke-opacity:1"
   d="m 21.833333,39.833333 c 1.219957,0.572627 3.058176,0.68452 4.333333,0"
   id="path1107" /><path
   id="path7038"
   style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;stroke-opacity:1"
   d="M 8.718809,13.08902 C 7.872879,13.0283 6.971256,13 5.999999,13 M 21.833333,39.833333 C 17.219299,35.833333 12.666666,36 5.999999,36 m 0,0 V 13"
   sodipodi:nodetypes="cccccc" /></svg>]],
    ['pack_tab_collections'] = [[<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg xmlns="http://www.w3.org/2000/svg" version="1.1" width="48" height="48" viewBox="0 0 48 48">
  <polygon
     style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:butt;stroke-linejoin:miter;stroke-opacity:1"
     points="24.04,7.49 7.64,15.7 24.04,23.9 40.45,15.7 24.04,7.49"/>
  <polyline
     style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:butt;stroke-linejoin:miter;stroke-opacity:1"
     points="7.64,23.9 24.04,32.1 40.45,23.9"/>
  <polyline
     style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:butt;stroke-linejoin:miter;stroke-opacity:1"
     points="7.64,32.1 24.04,40.31 40.45,32.1"/>
</svg>]],
    ['pack_tab_continue'] = [[<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg
   xmlns:dc="http://purl.org/dc/elements/1.1/"
   xmlns:cc="http://creativecommons.org/ns#"
   xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
   xmlns:svg="http://www.w3.org/2000/svg"
   xmlns="http://www.w3.org/2000/svg"
   xmlns:sodipodi="http://sodipodi.sourceforge.net/DTD/sodipodi-0.dtd"
   xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape"
   version="1.1"
   width="48"
   height="48"
   viewBox="0 0 48 48"
   enable-background="new 0 0 24.00 24.00"
   xml:space="preserve"
   id="svg4"
   sodipodi:docname="appbar.book.open.svg"
   inkscape:version="1.0.1 (3bc2e813f5, 2020-09-07)"><sodipodi:namedview
   pagecolor="#ffffff"
   bordercolor="#666666"
   borderopacity="1"
   objecttolerance="10"
   gridtolerance="10"
   guidetolerance="10"
   inkscape:pageopacity="0"
   inkscape:pageshadow="2"
   inkscape:window-width="1914"
   inkscape:window-height="1004"
   id="namedview11"
   showgrid="true"
   inkscape:zoom="1"
   inkscape:cx="24"
   inkscape:cy="24"
   inkscape:window-x="0"
   inkscape:window-y="54"
   inkscape:window-maximized="0"
   inkscape:current-layer="svg4"
   inkscape:document-rotation="0"><inkscape:grid
     type="xygrid"
     id="grid7036"
     originx="0"
     originy="0" /></sodipodi:namedview><metadata
   id="metadata10"><rdf:RDF><cc:Work
       rdf:about=""><dc:format>image/svg+xml</dc:format><dc:type
         rdf:resource="http://purl.org/dc/dcmitype/StillImage" /><dc:title /></cc:Work></rdf:RDF></metadata><defs
   id="defs8">


















	</defs>

<path
   id="path1054"
   style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;stroke-opacity:1"
   d="M 24,14.666667 C 29.333333,9.3333336 31.333333,9.3333336 38,9.3333336 M 24,37.333333 C 28.614032,33.333333 31.333333,32 38,32 m 0,0 V 9.3333336 M 24,14.666667 c 0.171488,5.812943 0,22.666666 0,22.666666"
   sodipodi:nodetypes="cccccccc" /><path
   id="path1054-7"
   style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;stroke-opacity:1"
   d="M 39.28119,13.08902 C 40.12712,13.0283 41.028743,13 42,13 M 26.166666,39.833333 C 30.7807,35.833333 35.333333,36 42,36 m 0,0 V 13"
   sodipodi:nodetypes="cccccc" /><path
   id="path1099"
   style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;stroke-opacity:1"
   d="M 24,14.666667 C 18.666666,9.3333336 16.666666,9.3333336 9.9999999,9.3333336 M 24,37.333333 C 19.385967,33.333333 16.666666,32 9.9999999,32 m 0,0 V 9.3333336 M 24,14.666667 c -0.171488,5.812943 0,22.666666 0,22.666666"
   sodipodi:nodetypes="cccccccc" /><path
   style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:butt;stroke-linejoin:miter;stroke-opacity:1"
   d="m 21.833333,39.833333 c 1.219957,0.572627 3.058176,0.68452 4.333333,0"
   id="path1107" /><path
   id="path7038"
   style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;stroke-opacity:1"
   d="M 8.718809,13.08902 C 7.872879,13.0283 6.971256,13 5.999999,13 M 21.833333,39.833333 C 17.219299,35.833333 12.666666,36 5.999999,36 m 0,0 V 13"
   sodipodi:nodetypes="cccccc" /></svg>]],
    ['pack_tab_exit'] = [[<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg
   xmlns:dc="http://purl.org/dc/elements/1.1/"
   xmlns:cc="http://creativecommons.org/ns#"
   xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
   xmlns:svg="http://www.w3.org/2000/svg"
   xmlns="http://www.w3.org/2000/svg"
   xmlns:sodipodi="http://sodipodi.sourceforge.net/DTD/sodipodi-0.dtd"
   xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape"
   version="1.1"
   width="24"
   height="24"
   viewBox="2 2 20 20"
   enable-background="new 0 0 24.00 24.00"
   xml:space="preserve"
   id="svg4"
   sodipodi:docname="exit.svg"
   inkscape:version="1.0.2 (e86c870879, 2021-01-15)"><metadata
   id="metadata10"><rdf:RDF><cc:Work
       rdf:about=""><dc:format>image/svg+xml</dc:format><dc:type
         rdf:resource="http://purl.org/dc/dcmitype/StillImage" /><dc:title /></cc:Work></rdf:RDF></metadata><defs
   id="defs8" /><sodipodi:namedview
   pagecolor="#ffffff"
   bordercolor="#666666"
   borderopacity="1"
   objecttolerance="10"
   gridtolerance="10"
   guidetolerance="10"
   inkscape:pageopacity="0"
   inkscape:pageshadow="2"
   inkscape:window-width="2560"
   inkscape:window-height="1381"
   id="namedview6"
   showgrid="true"
   inkscape:zoom="42"
   inkscape:cx="12"
   inkscape:cy="12"
   inkscape:window-x="0"
   inkscape:window-y="0"
   inkscape:window-maximized="1"
   inkscape:current-layer="svg4"
   inkscape:document-rotation="0"><inkscape:grid
     type="xygrid"
     id="grid855" /></sodipodi:namedview>
	
<path
   style="fill:none;fill-rule:evenodd;stroke:#000000;stroke-width:1.5;stroke-linecap:butt;stroke-linejoin:miter;stroke-opacity:1;stroke-miterlimit:4;stroke-dasharray:none"
   d="M 18,6 5,19"
   id="path834" /><path
   style="fill:none;fill-rule:evenodd;stroke:#000000;stroke-width:1.5;stroke-linecap:butt;stroke-linejoin:miter;stroke-opacity:1;stroke-miterlimit:4;stroke-dasharray:none"
   d="M 5,6 18,19"
   id="path836"
   sodipodi:nodetypes="cc" /></svg>]],
    ['pack_tab_favorites'] = [[<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg
   xmlns:dc="http://purl.org/dc/elements/1.1/"
   xmlns:cc="http://creativecommons.org/ns#"
   xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
   xmlns:svg="http://www.w3.org/2000/svg"
   xmlns="http://www.w3.org/2000/svg"
   xmlns:sodipodi="http://sodipodi.sourceforge.net/DTD/sodipodi-0.dtd"
   xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape"
   version="1.1"
   width="48.636189"
   height="48"
   viewBox="0 0 48.636189 48"
   enable-background="new 0 0 76.00 76.00"
   xml:space="preserve"
   id="svg2003"
   sodipodi:docname="stats.star.empty.svg"
   inkscape:version="1.0.1 (3bc2e813f5, 2020-09-07)"
   inkscape:export-xdpi="96"
   inkscape:export-ydpi="96"><metadata
   id="metadata2009"><rdf:RDF><cc:Work
       rdf:about=""><dc:format>image/svg+xml</dc:format><dc:type
         rdf:resource="http://purl.org/dc/dcmitype/StillImage" /><dc:title /></cc:Work></rdf:RDF></metadata><defs
   id="defs2007" /><sodipodi:namedview
   pagecolor="#ffffff"
   bordercolor="#666666"
   borderopacity="1"
   objecttolerance="10"
   gridtolerance="10"
   guidetolerance="10"
   inkscape:pageopacity="0"
   inkscape:pageshadow="2"
   inkscape:window-width="1914"
   inkscape:window-height="950"
   id="namedview2005"
   showgrid="false"
   inkscape:zoom="7.7026831"
   inkscape:cx="35.111518"
   inkscape:cy="32.439245"
   inkscape:window-x="0"
   inkscape:window-y="108"
   inkscape:window-maximized="0"
   inkscape:current-layer="svg2003"
   inkscape:snap-page="true"
   inkscape:document-rotation="0" />
    <path
   d="M 6.3180805,20.086301 H 20.068942 L 24.318082,7.4210791 28.567175,20.086301 H 42.31808 L 31.193367,27.913706 35.442691,40.578923 24.318082,32.75127 13.193395,40.578923 17.442734,27.913706 Z"
   id="path2001"
   style="opacity:1;fill:none;stroke:#000000;stroke-width:2;stroke-opacity:1" />
</svg>]],
    ['pack_tab_folder'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" viewBox="0 0 24 24">
	<path d="M0 0h24v24H0z" fill="none" />
	<path fill="#000" d="M5 5h4l3 3h6a3 3 0 0 1 3 3v6a3 3 0 0 1-3 3H5a3 3 0 0 1-3-3V8a3 3 0 0 1 3-3m0 1a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h13a2 2 0 0 0 2-2v-6a2 2 0 0 0-2-2h-6.41l-3-3z" />
</svg>]],
    ['pack_tab_history'] = [[<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg xmlns="http://www.w3.org/2000/svg" version="1.1" width="48" height="48" viewBox="0 0 48 48">
  <polyline
     style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:butt;stroke-linejoin:miter;stroke-opacity:1"
     points="6.09,10.41 6.09,21.39 17.07,21.39"/>
  <path
     style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:butt;stroke-linejoin:miter;stroke-opacity:1"
     d="M8.83,28.71c2.26,8.81,11.24,14.11,20.05,11.85,8.81-2.26,14.11-11.24,11.85-20.05s-11.24-14.11-20.05-11.85c-2.94.76-5.62,2.31-7.73,4.5l-6.86,8.23"/>
  <polyline
     style="fill:none;stroke:#000000;stroke-width:2;stroke-linecap:butt;stroke-linejoin:miter;stroke-opacity:1"
     points="25.3,15.9 25.3,26.88 32.62,30.54"/>
</svg>]],
    ['pack_tab_left'] = [[<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg
   xmlns:dc="http://purl.org/dc/elements/1.1/"
   xmlns:cc="http://creativecommons.org/ns#"
   xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
   xmlns:svg="http://www.w3.org/2000/svg"
   xmlns="http://www.w3.org/2000/svg"
   xmlns:sodipodi="http://sodipodi.sourceforge.net/DTD/sodipodi-0.dtd"
   xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape"
   version="1.1"
   width="48"
   height="48"
   viewBox="0 0 48 48"
   enable-background="new 0 0 76.00 76.00"
   xml:space="preserve"
   id="svg4"
   sodipodi:docname="appbar.chevron.left.svg"
   inkscape:export-xdpi="96"
   inkscape:export-ydpi="96"
   inkscape:version="1.0.1 (3bc2e813f5, 2020-09-07)"><metadata
   id="metadata10"><rdf:RDF><cc:Work
       rdf:about=""><dc:format>image/svg+xml</dc:format><dc:type
         rdf:resource="http://purl.org/dc/dcmitype/StillImage" /><dc:title></dc:title></cc:Work></rdf:RDF></metadata><defs
   id="defs8" /><sodipodi:namedview
   pagecolor="#ffffff"
   bordercolor="#666666"
   borderopacity="1"
   objecttolerance="10"
   gridtolerance="10"
   guidetolerance="10"
   inkscape:pageopacity="0"
   inkscape:pageshadow="2"
   inkscape:window-width="1914"
   inkscape:window-height="1004"
   id="namedview6"
   showgrid="true"
   inkscape:zoom="16.8125"
   inkscape:cx="24"
   inkscape:cy="24"
   inkscape:window-x="0"
   inkscape:window-y="54"
   inkscape:window-maximized="0"
   inkscape:current-layer="svg4"
   inkscape:document-rotation="0"
   inkscape:snap-page="true"><inkscape:grid
     type="xygrid"
     id="grid835"
     originx="0"
     originy="0" /></sodipodi:namedview>
	<path
   fill="#000000"
   fill-opacity="1"
   stroke-width="0.205196"
   stroke-linejoin="round"
   d="M 18.682479,24.000001 33.833334,40 H 29.727073 L 14.166666,23.999888 29.727073,8.0000003 h 4.106261 z"
   id="path2"
   sodipodi:nodetypes="ccccccc" />
</svg>]],
    ['pack_tab_manga'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M28.2926 42L26.8742 39.7954C30.6523 39.2707 33.6824 38.0265 35.9644 36.0628C38.2485 34.101 39.3905 31.7362 39.3905 28.9681C39.3905 27.2411 38.7673 25.6805 37.5209 24.2863C36.2765 22.8921 34.6126 21.8755 32.5291 21.2365C31.2356 24.3026 29.7631 27.0237 28.1114 29.3998C26.4598 31.776 24.6423 33.8234 22.6591 35.5422L23.1289 37.1743C23.2885 37.7275 23.4706 38.3103 23.6753 38.9227L21.1364 39.5994C21.0218 39.2075 20.9133 38.8196 20.811 38.4358C20.7087 38.0521 20.5859 37.6101 20.4426 37.11C18.838 38.0204 17.4371 38.6767 16.2398 39.0788C15.0446 39.481 13.8841 39.6821 12.7585 39.6821C11.3954 39.6821 10.2616 39.185 9.35693 38.1909C8.45231 37.1967 8 35.9842 8 34.5532C8 31.8096 8.96397 29.2182 10.8919 26.7788C12.8219 24.3414 15.4969 22.3184 18.9168 20.7099C18.968 19.5443 19.0386 18.3909 19.1287 17.2498C19.2187 16.1087 19.3149 14.9553 19.4172 13.7897C17.827 13.8408 16.2296 13.8377 14.625 13.7806C13.0184 13.7234 11.3729 13.6387 9.68849 13.5264L9.61174 10.939C10.9421 11.1554 12.4044 11.3024 13.9987 11.3799C15.5931 11.4575 17.5139 11.4759 19.7611 11.4351C19.8634 10.5165 19.978 9.6101 20.1049 8.716C20.2318 7.82189 20.2646 6.91656 20.2032 6L23.0951 6.07655C22.8167 6.94412 22.611 7.82393 22.478 8.716C22.3429 9.6101 22.1986 10.5103 22.0451 11.4167C25.1315 11.2636 27.9088 11.0441 30.3771 10.7584C32.8453 10.4726 35.1591 10.0939 37.3183 9.62235L37.395 12.1301C34.8797 12.5384 32.3398 12.8732 29.7753 13.1345C27.2109 13.3958 24.5656 13.603 21.8395 13.7561C21.6962 14.7829 21.5928 15.7974 21.5294 16.7997C21.4659 17.802 21.382 18.8176 21.2777 19.8464C23.0255 19.3606 24.6956 19.0115 26.2879 18.7992C27.8802 18.5869 29.3998 18.5318 30.8468 18.6338C31.0003 18.0827 31.1159 17.5825 31.1937 17.1335C31.2694 16.6823 31.3533 16.2404 31.4454 15.8076L34.1071 16.4078C33.9925 16.7772 33.8656 17.1753 33.7264 17.6019C33.5872 18.0286 33.4204 18.5236 33.226 19.087C35.9153 19.8423 38.05 21.1304 39.63 22.9513C41.21 24.7721 42 26.8033 42 29.0447C42 32.2251 40.7515 34.988 38.2546 37.3335C35.7577 39.679 32.437 41.2345 28.2926 42ZM13.4492 37.0824C14.4377 37.0824 15.4406 36.8742 16.4578 36.4578C17.475 36.0413 18.615 35.3983 19.8777 34.5287C19.4807 32.5894 19.2054 30.6808 19.0519 28.8028C18.8984 26.9247 18.8217 25.0365 18.8217 23.138C16.1303 24.8344 14.0949 26.595 12.7155 28.42C11.336 30.245 10.6484 32.1056 10.6525 34.002C10.6525 34.8614 10.9185 35.5902 11.4507 36.1883C11.9828 36.7864 12.649 37.0845 13.4492 37.0824ZM22.0943 32.9303C23.8912 31.187 25.4672 29.31 26.822 27.2993C28.179 25.2866 29.3149 23.1207 30.2297 20.8017C28.8155 20.7221 27.3501 20.814 25.8335 21.0773C24.3149 21.3406 22.784 21.7356 21.2408 22.2623C21.1385 23.7851 21.161 25.408 21.3084 27.1309C21.4557 28.8538 21.7197 30.7869 22.0943 32.9303Z" fill="black"/>
</svg>]],
    ['pack_tab_news'] = [[<svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M7.125 9V35.25C7.125 36.2446 7.52009 37.1984 8.22335 37.9016C8.92661 38.6049 9.88044 39 10.875 39H37.125C38.1196 39 39.0734 38.6049 39.7766 37.9016C40.4799 37.1984 40.875 36.2446 40.875 35.25V16.5H33.375" stroke="black" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M7.125 9H33.375V35.25C33.375 36.2446 33.7701 37.1984 34.4734 37.9016C35.1766 38.6049 36.1304 39 37.125 39M25.875 16.5H14.625M25.875 24H18.375" stroke="black" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
</svg>]],
    ['pack_tab_right'] = [[<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<svg
   xmlns:dc="http://purl.org/dc/elements/1.1/"
   xmlns:cc="http://creativecommons.org/ns#"
   xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
   xmlns:svg="http://www.w3.org/2000/svg"
   xmlns="http://www.w3.org/2000/svg"
   xmlns:sodipodi="http://sodipodi.sourceforge.net/DTD/sodipodi-0.dtd"
   xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape"
   version="1.1"
   width="48"
   height="48"
   viewBox="0 0 48 48"
   enable-background="new 0 0 76.00 76.00"
   xml:space="preserve"
   id="svg4"
   sodipodi:docname="appbar.chevron.right.svg"
   inkscape:export-xdpi="96"
   inkscape:export-ydpi="96"
   inkscape:version="1.0.1 (3bc2e813f5, 2020-09-07)"><metadata
   id="metadata10"><rdf:RDF><cc:Work
       rdf:about=""><dc:format>image/svg+xml</dc:format><dc:type
         rdf:resource="http://purl.org/dc/dcmitype/StillImage" /><dc:title></dc:title></cc:Work></rdf:RDF></metadata><defs
   id="defs8" /><sodipodi:namedview
   pagecolor="#ffffff"
   bordercolor="#666666"
   borderopacity="1"
   objecttolerance="10"
   gridtolerance="10"
   guidetolerance="10"
   inkscape:pageopacity="0"
   inkscape:pageshadow="2"
   inkscape:window-width="1914"
   inkscape:window-height="1004"
   id="namedview6"
   showgrid="true"
   inkscape:zoom="16.8125"
   inkscape:cx="24"
   inkscape:cy="24"
   inkscape:window-x="0"
   inkscape:window-y="54"
   inkscape:window-maximized="0"
   inkscape:current-layer="svg4"
   inkscape:document-rotation="0"
   inkscape:snap-page="true"><inkscape:grid
     type="xygrid"
     id="grid835"
     originx="0"
     originy="0" /></sodipodi:namedview>
	<path
   fill="#000000"
   fill-opacity="1"
   stroke-width="0.205196"
   stroke-linejoin="round"
   d="M 29.317521,24.000001 14.166666,40 h 4.106261 L 33.833334,23.999888 18.272927,8.0000003 h -4.106261 z"
   id="path2"
   sodipodi:nodetypes="ccccccc" />
</svg>]],
    ['pack_tab_series'] = [[<?xml version="1.0" encoding="utf-8"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" height="800px" width="800px" version="1.1" id="Layer_1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" 
	 viewBox="0 0 64 64" enable-background="new 0 0 64 64" xml:space="preserve">
<g id="Books_1_" transform="translate(32, 32) scale(0.85) translate(-32, -32)" stroke="#000000" stroke-width="0.8" stroke-linejoin="round">
	<path d="M62.9994125,39.4741516h-1.9568176c-2.3530006-5.0440025-2.3532982-9.9673023,0-15.0459023h1.9568176
		c0.5526848,0,1-0.4477997,1-1c0-0.5522995-0.4473152-1-1-1H25.8977966v-0.7432003h31.9053001c0.5527,0,1-0.4476986,1-1
		c0-0.5521984-0.4473-1-1-1h-1.9568024c-2.3532982-5.0436993-2.3522987-9.9664993,0.0003014-15.0463991h1.956501
		c0.5527,0,1-0.4477,1-1c0-0.5521998-0.4473-1-1-1H5.2444973c-0.3632998,0-0.6981997,0.1973-0.875,0.5152001
		C0.7366974,9.70895,0.7522975,15.7949495,4.414412,21.2431507c0.1855855,0.2763996,0.4970856,0.4418983,0.8300853,0.4418983
		h10.1299143v0.7432003h-4.9336147c-0.3632994,0-0.6981993,0.1972008-0.875,0.5151005
		C5.9319973,29.4980507,5.9475975,35.58395,9.6106968,41.0322495c0.1856003,0.2763023,0.4971008,0.4419022,0.8301001,0.4419022
		h52.5586166c0.5526848,0,1-0.4478035,1-1C63.9994125,39.9218483,63.5520973,39.4741516,62.9994125,39.4741516z
		 M17.3744125,11.6435499h6.5233841v17.3358994l-2.8486004-1.2915001c-0.2636986-0.1191006-0.5625-0.1191006-0.8261986,0
		l-2.8485851,1.2915001V11.6435499z M5.7874975,19.6850491c-2.875-4.5765991-2.8574002-9.5087986,0.0537-15.0463991h47.8217964
		c-2.0849991,5.0116997-2.0861969,10.0642004-0.0029984,15.0463991H25.8977966v-8.0414991h16.0458984c0.552803,0,1-0.4476995,1-1
		c0-0.5522003-0.447197-1-1-1H12.1126976c-0.5528002,0-1,0.4477997-1,1c0,0.5523005,0.4471998,1,1,1h3.261714v8.0414991H5.7874975z
		 M11.0374975,24.4282494h4.3369141v6.1025009c0,0.3398991,0.1727858,0.6562996,0.4580002,0.8402996
		c0.2860861,0.1846008,0.6464853,0.2115002,0.9550848,0.0704002l3.8486004-1.7446995l3.8486004,1.7446995
		c0.1318989,0.0599995,0.2724991,0.0893002,0.4130993,0.0893002c0.1895008,0,0.3780003-0.0536995,0.5419998-0.1597004
		c0.2852001-0.184,0.4580002-0.5004005,0.4580002-0.8402996v-6.1025009h32.9612007
		c-2.085701,5.0107002-2.0862007,10.0629997-0.0023994,15.0459023H10.9827976
		C8.1077976,34.8974495,8.125412,29.9658508,11.0374975,24.4282494z"/>
	<path d="M54.1919975,44.3154488h1.9567986c0.5527,0,1-0.4477997,1-1c0-0.5522995-0.4473-1-1-1H3.5901973
		c-0.3632998,0-0.6982,0.1972008-0.875,0.5151024c-3.6346998,6.5546989-3.6190999,12.6405983,0.0449002,18.0888977
		c0.1866,0.2764015,0.4970999,0.4419022,0.8300998,0.4419022h52.5585976c0.5527,0,1-0.4477997,1-1c0-0.5522995-0.4473-1-1-1
		h-1.9567986C51.8389969,54.3168488,51.8387947,49.3940506,54.1919975,44.3154488z M4.1321974,59.361351
		c-2.8759999-4.5767021-2.8583999-9.5088005,0.0546999-15.0459023h47.8215141
		c-2.0857162,5.0107002-2.0859146,10.0627022-0.0024147,15.0459023H4.1321974z"/>
</g>
</svg>]],
    ['pack_tab_stats'] = [[<?xml version="1.0" encoding="utf-8"?>

<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 21 21" xmlns="http://www.w3.org/2000/svg">

<g fill="none" fill-rule="evenodd" stroke="#000000" stroke-linecap="round" stroke-linejoin="round" transform="translate(3 3)">

<path d="m.5.5v12c0 1.1045695.8954305 2 2 2h11.5"/>

<path d="m3.5 8.5v3"/>

<path d="m7.5 5.5v6"/>

<path d="m11.5 2.5v9"/>

</g>

</svg>]],
    ['pack_tab_tags'] = [[<?xml version="1.0" encoding="iso-8859-1"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" height="800px" width="800px" version="1.1" id="Layer_1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"
	 viewBox="-40.24 -40.24 428.57 428.57" xml:space="preserve">
<g>
	<g>
		<g>
			<path d="M260.1,48.65c-22,0-40,18-40,40s18,40,40,40s40-18,40-40S282.1,48.65,260.1,48.65z M260.1,112.65c-13.2,0-24-10.8-24-24
				s10.8-24,24-24s24,10.8,24,24S273.3,112.65,260.1,112.65z"/>
			<path d="M308.1,1.05h-108c-10.8,0-20.8,4-28,11.6L11.7,172.25c-15.6,15.6-15.6,40.8,0,56.4l107.2,106.8
				c7.6,7.6,17.6,11.6,28.4,11.6s20.8-4,28.4-11.6l160.4-160.4c7.6-7.2,12-17.2,12-27.6V41.05C348.1,19.05,330.1,1.05,308.1,1.05z
				 M332.1,147.45c0,6-2.4,12-7.2,16l-160.8,160.8c-4.4,4.4-10.4,6.8-16.8,6.8s-12.4-2.4-16.8-6.8L22.9,217.45
				c-9.2-9.2-9.2-24.4,0-34l160.4-159.6c4.4-4.4,10.4-6.8,16.8-6.8h108c13.2,0,24,10.8,24,24V147.45z"/>
		</g>
	</g>
</g>
</svg>]],
    ['pack_tab_to_be_read'] = [[<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd"><svg height="24" viewBox="0 0 24 24" width="24" xmlns="http://www.w3.org/2000/svg"><path d="M11.5,3A9.5,9.5 0 0,1 21,12.5A9.5,9.5 0 0,1 11.5,22A9.5,9.5 0 0,1 2,12.5A9.5,9.5 0 0,1 11.5,3M11.5,4A8.5,8.5 0 0,0 3,12.5A8.5,8.5 0 0,0 11.5,21A8.5,8.5 0 0,0 20,12.5A8.5,8.5 0 0,0 11.5,4M11,7H12V12.42L16.7,15.13L16.2,16L11,13V7Z"/></svg>]],
    ['pack_tab_translate'] = [[<?xml version="1.0" encoding="utf-8"?>
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 256 256" id="Flat" xmlns="http://www.w3.org/2000/svg">
  <path stroke="#000000" stroke-width="4" stroke-linejoin="round" d="M235.57178,214.21094l-56-112a4.00006,4.00006,0,0,0-7.15528,0l-22.854,45.708a92.04522,92.04522,0,0,1-55.57275-20.5752A99.707,99.707,0,0,0,123.90723,60h28.08691a4,4,0,0,0,0-8h-60V32a4,4,0,0,0-8,0V52h-60a4,4,0,0,0,0,8h91.90772a91.74207,91.74207,0,0,1-27.91895,62.03357A91.67371,91.67371,0,0,1,65.23389,86.667a4,4,0,0,0-7.542,2.668,99.63009,99.63009,0,0,0,24.30469,38.02075A91.5649,91.5649,0,0,1,23.99414,148a4,4,0,0,0,0,8,99.54451,99.54451,0,0,0,63.99951-23.22461,100.10427,100.10427,0,0,0,57.65479,22.97192L116.4165,214.21094a4,4,0,1,0,7.15528,3.57812L138.46631,188H213.522l14.89453,29.78906a4,4,0,1,0,7.15528-3.57812ZM142.46631,180l33.52783-67.05566L209.522,180Z"/>
</svg>]],
    ['pack_tab_vocab'] = [[<?xml version="1.0" encoding="utf-8"?>
<svg width="800px" height="800px" viewBox="0 0 48 48" xmlns="http://www.w3.org/2000/svg">
  <path fill="none" d="M0 0H48V48H0z"/>
  <path
    fill="none"
    stroke="#000000"
    stroke-width="2"
    stroke-linecap="round"
    stroke-linejoin="round"
    d="M22 4c8.136 0 14.852 6.072 15.868 13.93l4.5 7.078c.296.466.236 1.16-.45 1.456L38 28.14V34c0 2.21-1.79 4-4 4h-3.998L30 44H12v-7.388c0-2.36-.872-4.594-2.488-6.61C7.314 27.262 6 23.784 6 20c0-8.836 7.164-16 16-16z"/>
  <line stroke="#000000" stroke-width="2" stroke-linecap="round" x1="22" y1="14" x2="22" y2="26"/>
  <line stroke="#000000" stroke-width="2" stroke-linecap="round" x1="16" y1="20" x2="28" y2="20"/>
</svg>]],
    ['pack_tablet'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 32 32" version="1.1" xmlns="http://www.w3.org/2000/svg">
    <path d="M26.005 0h-20.009c-1.657 0-3 1.343-3 3v26c0 1.657 1.343 3 3 3h20.009c1.657 0 3-1.343 3-3v-26c0-1.657-1.343-3-3-3zM27.005 29c0 0.552-0.448 1-1 1h-20.009c-0.552 0-1-0.448-1-1v-26c0-0.552 0.448-1 1-1h20.009c0.552 0 1 0.448 1 1v26zM16.002 25.006c-1.102 0-1.995 0.893-1.995 1.994s0.893 1.995 1.995 1.995c1.102 0 1.995-0.894 1.995-1.995s-0.893-1.994-1.995-1.994zM18.002 3h-4c-0.552 0-1 0.448-1 1s0.448 1 1 1h4c0.552 0 1-0.448 1-1s-0.448-1-1-1z"></path>
</svg>]],
    ['pack_terminal'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" width="800px" height="800px" viewBox="0 0 36 36" version="1.1"  preserveAspectRatio="xMidYMid meet" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
    <title>command-solid</title>
    <path d="M32,5H4A2,2,0,0,0,2,7V29a2,2,0,0,0,2,2H32a2,2,0,0,0,2-2V7A2,2,0,0,0,32,5ZM6.8,15.81V13.17l10,4.59v2.08l-10,4.59V21.78l6.51-3ZM23.4,25.4H17V23h6.4ZM4,9.2V7H32V9.2Z" class="clr-i-solid clr-i-solid-path-1"></path>
    <rect x="0" y="0" width="36" height="36" fill-opacity="0"/>
</svg>]],
    ['pack_timer'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M4.51555 7C3.55827 8.4301 3 10.1499 3 12C3 16.9706 7.02944 21 12 21C16.9706 21 21 16.9706 21 12C21 7.02944 16.9706 3 12 3V6M12 12L8 8" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
</svg>]],
    ['pack_toc'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path fill="#000" d="M2 6h16V4H2zm0 7h16v-2H2zm0 7h16v-2H2zm18 0h2v-2h-2zm0-16v2h2V4zm0 9h2v-2h-2z"/>
</svg>]],
    ['pack_top'] = [[<?xml version="1.0" encoding="utf-8"?>

<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg height="800px" width="800px" version="1.1" id="_x32_" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" 
	 viewBox="0 0 512 512"  xml:space="preserve">
<style type="text/css">
	.st0{fill:#000000;}
</style>
<g>
	<path class="st0" d="M409.59,89.695c-35.232-20.184-79.893-32.568-127.762-35.887V14.795C281.829,6.624,270.263,0,255.996,0
		c-14.267,0-25.832,6.624-25.832,14.795v39.013c-47.862,3.319-92.523,15.703-127.755,35.887
		C55.553,116.531,29.75,154.078,29.75,195.412v78.39c0,32.538,16.351,62.456,43.739,80.034l162.8,104.46v42.414
		c0,6.236,8.827,11.29,19.707,11.29c10.88,0,19.708-5.054,19.708-11.29v-42.406l162.8-104.468
		c27.395-17.578,43.746-47.496,43.746-80.034v-78.39C482.25,154.078,456.447,116.531,409.59,89.695z M255.996,176.352
		c14.267,0,25.833-6.623,25.833-14.795v-23.994c26.167,5.902,44.706,20.474,44.706,37.561c0,22.312-31.578,40.404-70.538,40.404
		c-38.952,0-70.53-18.093-70.53-40.404c0-17.08,18.538-31.652,44.699-37.561v23.994
		C230.164,169.729,241.729,176.352,255.996,176.352z M451.825,211.986c-4.22,11.588-12.004,22.922-23.168,33.446
		c-16.917,15.979-41.498,29.896-71.178,39.652c-29.68,9.779-64.398,15.451-101.483,15.451c-56.501,0.03-107.533-13.226-143.554-33.9
		c-18.018-10.315-32.233-22.438-41.722-35.306c-4.636-6.289-8.149-12.734-10.546-19.29v-16.626
		c0-56.934,74.058-103.924,169.99-111.173v18.971c-63.252,6.929-111.076,38.737-111.076,76.99
		c0,43.322,61.294,78.427,136.908,78.427c75.622,0,136.916-35.105,136.916-78.427c0-38.253-47.824-70.061-111.083-76.99V84.239
		c95.938,7.242,169.996,54.24,169.996,111.173V211.986z"/>
</g>
</svg>]],
    ['pack_trash'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path d="M4 6h16M9 6V3h6v3M6 6l1 15h10l1-15M10 10v7M14 10v7" fill="none" stroke="#000" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</svg>]],
    ['pack_usb'] = [[<?xml version="1.0" encoding="iso-8859-1"?>
<!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg fill="#000000" height="800px" width="800px" version="1.1" id="Layer_1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" 
	 viewBox="0 0 511.955 511.955" xml:space="preserve">
<g>
	<g>
		<path d="M373.026,96.027h-64c-5.867,0-10.667,4.8-10.667,10.667v64c0,5.867,4.8,10.667,10.667,10.667h21.333v38.933l-64,38.08
			V36.4l35.093,35.093c4.267,4.053,10.987,3.947,15.04-0.213c3.947-4.16,3.947-10.667,0-14.827L263.266,3.12
			c-4.16-4.16-10.88-4.16-15.04,0l-53.333,53.333c-4.267,4.053-4.373,10.88-0.213,15.04c4.053,4.267,10.88,4.373,15.04,0.213
			c0.107-0.107,0.213-0.213,0.213-0.213L245.026,36.4v275.627l-64-37.44V232.88c23.573-6.08,37.44-30.933,29.653-54.507
			c-6.613-19.84-27.2-32.107-47.787-28.267c-24.427,4.48-39.467,28.587-33.387,52.267c3.84,14.827,15.36,26.56,30.293,30.4v47.893
			c0,3.84,2.027,7.253,5.333,9.173l80,46.827v48.213c-35.84,6.08-59.627,40.853-51.84,76.693
			c6.933,32.107,37.653,53.867,70.187,49.92c36.48-4.48,61.44-38.4,55.467-74.24c-4.587-26.88-25.6-47.893-52.48-52.48v-101.76
			l80.107-47.68c3.2-1.92,5.227-5.44,5.227-9.173v-44.8h21.333c5.867,0,10.667-4.8,10.667-10.667v-64
			C383.692,100.827,378.892,96.027,373.026,96.027z M149.132,192.133c0-11.627,9.387-21.013,21.013-21.013
			c11.627,0,21.013,9.387,21.013,21.013s-9.387,21.013-21.013,21.013C158.519,213.147,149.132,203.653,149.132,192.133z
			 M298.039,448.027c0,23.573-19.093,42.667-42.667,42.667c-23.573,0-42.667-19.093-42.667-42.667
			c0-23.573,19.093-42.667,42.667-42.667C278.946,405.36,298.039,424.453,298.039,448.027z M362.359,160.027h-20.48
			c-0.64-0.32-1.387-0.32-2.027,0h-20.16V117.36h42.667V160.027z"/>
	</g>
</g>
</svg>]],
    ['pack_view_carousel_outline'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
  <rect x="7.5" y="4.5" width="9" height="15" rx="1"/><path d="M4.5 7h-2v10h2M19.5 7h2v10h-2"/>
</svg>]],
    ['pack_warmth'] = [[<?xml version="1.0" encoding="utf-8"?><!-- Uploaded to: SVG Repo, www.svgrepo.com, Generator: SVG Repo Mixer Tools -->
<svg width="800px" height="800px" viewBox="0 0 16 16" xmlns="http://www.w3.org/2000/svg" fill="#000000" class="bi bi-thermometer-high">
  <path d="M9.5 12.5a1.5 1.5 0 1 1-2-1.415V2.5a.5.5 0 0 1 1 0v8.585a1.5 1.5 0 0 1 1 1.415z"/>
  <path d="M5.5 2.5a2.5 2.5 0 0 1 5 0v7.55a3.5 3.5 0 1 1-5 0V2.5zM8 1a1.5 1.5 0 0 0-1.5 1.5v7.987l-.167.15a2.5 2.5 0 1 0 3.333 0l-.166-.15V2.5A1.5 1.5 0 0 0 8 1z"/>
</svg>]],
    ['pack_zoom_in'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path fill="#000" d="M19,13H13V19H11V13H5V11H11V5H13V11H19V13Z"/>
</svg>]],
    ['pack_zoom_out'] = [[<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">
  <path fill="#000" d="M19,13H5V11H19V13Z"/>
</svg>]],
}

local Icons = { COL = COL, Painter = Painter, defs = I }

-- Use the supplied vector pack for everyday interface controls.
-- Keep ReadQuest's original hand-drawn RPG, reward, inventory and level symbols
-- (book, heart, star, trophy, chest, flame, monsters, ranks and rarity) untouched.
local PACK_ICON_OVERRIDES = {
    back = 'pack_return',
    browser = 'pack_quick_filebrowser',
    bulb = 'pack_lightbulb',
    calendar = 'pack_calendar',
    chart = 'pack_pie_chart',
    chip = 'pack_settings_chip',
    clock = 'pack_settings_clock_outline',
    close = 'pack_close',
    dictionary = 'pack_lookup_dictionary',
    dots = 'pack_more_vertical',
    edit = 'pack_settings_pencil_outline',
    eye = 'pack_settings_eye_outline',
    eye_hidden = 'pack_settings_eye_off',
    eye_off = 'pack_settings_eye_off',
    gear = 'pack_settings_cog',
    carousel = 'pack_view_carousel_outline',
    grid = 'pack_grid',
    home = 'pack_home',
    layers = 'pack_blocks',
    list = 'pack_settings_view_list_outline',
    lock = 'pack_settings_lock',
    localsend = 'pack_quick_localsend',
    menu = 'pack_settings_menu',
    moon = 'pack_quick_nightmode',
    opds = 'pack_quick_opds',
    pen = 'pack_edit',
    power = 'pack_quick_sleep',
    refresh = 'pack_settings_refresh',
    rotate = 'pack_quick_rotate',
    search = 'pack_settings_magnify',
    send_to_kindle = 'pack_share',
    sidebar_hide = 'pack_settings_pan_horizontal',
    sidebar_show = 'pack_settings_view_quilt',
    simpleui = 'pack_quick_filebrowser',
    sliders = 'pack_quicksettings',
    syncthing = 'pack_quick_sync',
    translator = 'pack_lookup_translate',
    trash = 'pack_trash',
    users = 'pack_profiles',
    warmth = 'pack_warmth',
    wifi = 'pack_quick_wifi',
    zlibrary = 'pack_quick_zlib',
    calibre = 'pack_quick_calibre',
    kosync = 'pack_quick_sync',
    assistant = 'pack_lookup_ai',
}

local SVG_CACHE = {}
local SVG_CACHE_ORDER = {}
local SVG_CACHE_LIMIT = 112
local SVG_FAILURES = {}
local SVG_TONES = {
    w = '#FFFFFF', d = '#484848', m = '#888888', l = '#D8D8D8',
}

local function getPackSvgBuffer(name, size, mono)
    local tone = SVG_TONES[mono]
    local cache_key = tostring(name) .. ':' .. tostring(size) .. ':' .. tostring(mono or 'k')
    local cached = SVG_CACHE[cache_key]
    if cached then return cached end
    if SVG_FAILURES[cache_key] then return nil end
    local source = PACK_SVG[name]
    if not source then return nil end
    if tone then
        -- The source pack is monochrome. Recolor its black artwork for dark
        -- selected controls while keeping transparent/white cut-outs intact.
        source = source:gsub('#000000', tone):gsub('#000', tone):gsub('black', tone)
        if not source:match('<svg[^>]-fill%s*=') then
            source = source:gsub('<svg([%s>])', '<svg fill="' .. tone .. '"%1', 1)
        end
    end

    local ok, rendered = pcall(function()
        -- NanoSVG accepts source strings directly and draws into an RGBA
        -- BlitBuffer with transparency. This avoids a white square around
        -- outlined icons on dark/selected shortcut tiles.
        local NnSVG = require('libs/libkoreader-nnsvg')
        local svg = NnSVG.new(source, true)
        local svg_w, svg_h = svg:getSize()
        if not svg_w or not svg_h or svg_w <= 0 or svg_h <= 0 then
            pcall(svg.free, svg)
            error('Invalid SVG dimensions')
        end
        local scale = math.min(size / svg_w, size / svg_h)
        local draw_w, draw_h = svg_w * scale, svg_h * scale
        local offset_x = math.floor((size - draw_w) / 2 + 0.5)
        local offset_y = math.floor((size - draw_h) / 2 + 0.5)
        local bb = Blitbuffer.new(size, size, Blitbuffer.TYPE_BBRGB32)
        local draw_ok, draw_err = pcall(svg.drawTo, svg, bb, scale, offset_x, offset_y)
        pcall(svg.free, svg)
        if not draw_ok then
            if bb and bb.free then pcall(bb.free, bb) end
            error(draw_err or 'NanoSVG render failed')
        end
        return bb
    end)
    if not ok or not rendered then
        -- Compatibility fallback for KOReader builds without NanoSVG string
        -- parsing; its normal image-data renderer still supports SVG data.
        local fallback_ok, fallback_bb = pcall(function()
            local RenderImage = require('ui/renderimage')
            return RenderImage:renderImageData(source, #source, false, size, size)
        end)
        if fallback_ok and fallback_bb then
            ok, rendered = true, fallback_bb
        end
    end
    if not ok or not rendered then
        SVG_FAILURES[cache_key] = true
        return nil
    end

    SVG_CACHE[cache_key] = rendered
    SVG_CACHE_ORDER[#SVG_CACHE_ORDER + 1] = cache_key
    while #SVG_CACHE_ORDER > SVG_CACHE_LIMIT do
        local oldest = table.remove(SVG_CACHE_ORDER, 1)
        local old_bb = SVG_CACHE[oldest]
        SVG_CACHE[oldest] = nil
        if old_bb and type(old_bb.free) == 'function' then pcall(old_bb.free, old_bb) end
    end
    return rendered
end

local function packIconLabel(name)
    local label = name:gsub('^pack_', '')
    label = label:gsub('^quick_localsend$', 'LocalSend')
        :gsub('^quick_zlib$', 'Z-Library')
        :gsub('^quick_quickrss$', 'QuickRSS')
        :gsub('^quick_calibre_dark$', 'Calibre Dark')
        :gsub('^quick_calibre$', 'Calibre')
    label = label:gsub('^reader_controls_', 'Reader controls / ')
        :gsub('^quick_', 'Quick / ')
        :gsub('^settings_', 'Settings / ')
        :gsub('^tab_', 'Tab / ')
    label = label:gsub('_', ' ')
    label = label:gsub('(%a)([%w]*)', function(a, b) return a:upper() .. b end)
    return 'Icon pack · ' .. label
end

local PACK_CHOICES
function Icons.packChoices()
    if PACK_CHOICES then
        local copy = {}
        for i, item in ipairs(PACK_CHOICES) do copy[i] = { item[1], item[2] } end
        return copy
    end
    local out = {}
    for name in pairs(PACK_SVG) do out[#out + 1] = { name, packIconLabel(name) } end
    table.sort(out, function(a, b) return a[2]:lower() < b[2]:lower() end)
    PACK_CHOICES = out
    local copy = {}
    for i, item in ipairs(out) do copy[i] = { item[1], item[2] } end
    return copy
end

function Icons.has(name)
    local pack_name = PACK_ICON_OVERRIDES[name] or name
    return I[name] ~= nil or PACK_SVG[pack_name] ~= nil
end

function Icons.draw(bb, name, x, y, size, mono)
    -- Prefer the supplied high-quality pack asset for common interface glyphs.
    -- User-selected pack_... icons continue to resolve directly.
    local pack_name = PACK_ICON_OVERRIDES[name] or name
    if PACK_SVG[pack_name] then
        local image = getPackSvgBuffer(pack_name, size, mono)
        if image and type(bb.blitFrom) == 'function' then
            local dimensions_ok, image_w, image_h = pcall(function()
                return image:getWidth(), image:getHeight()
            end)
            if dimensions_ok and image_w and image_h then
                local blit_method = type(bb.alphablitFrom) == 'function' and bb.alphablitFrom or bb.blitFrom
                local blit_ok = pcall(blit_method, bb, image, x, y, 0, 0,
                    math.min(size, image_w), math.min(size, image_h))
                if blit_ok then return end
            end
        end
        -- Keep a safe lightweight glyph if this KOReader build cannot render
        -- one particular SVG. One unsupported asset must never break the UI.
        local fallback = I.plugin_manager
        if fallback then fallback(Painter:new(bb, x, y, size, mono)) end
        return
    end
    local f = I[name]
    if f then
        local P = Painter:new(bb, x, y, size, mono)
        f(P)
        return
    end
    -- Existing settings may reference an icon removed in this release.
    if type(name) == 'string' and name:match('^pack_') then
        local fallback = I.plugin_manager
        if fallback then fallback(Painter:new(bb, x, y, size, mono)) end
    end
end

return Icons
