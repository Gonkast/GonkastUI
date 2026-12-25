local _, ns = ...

local C = ns.Canvas
local P = ns.CharacterPanel

local ART = {
    panel = { w = 861, h = 581, cw = 1024, ch = 1024 },
    crest = { w = 1024, h = 267, cw = 1024, ch = 512, m = 42, u = 0.5410, v = 0.6797 },
    stand = { w = 512, h = 215, cw = 512, ch = 256, m = 42, u = 0.5820, v = 0.5820 },
    rule = { w = 512, h = 73, cw = 512, ch = 128, m = 18, u = 0.5352, v = 0.8438 },
    tab_on = { w = 389, h = 119, cw = 512, ch = 128, m = 27, u = 0.8633, v = 0.6719 },
    tab = { w = 387, h = 119, cw = 512, ch = 128, m = 27, u = 0.8594, v = 0.6719 },
    hexa = { w = 160, h = 183, cw = 256, ch = 256, m = 24, u = 0.8125, v = 0.9023 },
    scene = { w = 512, h = 472, cw = 512, ch = 512 },
    boards = { w = 512, h = 354, cw = 512, ch = 512 },
    card = { w = 397, h = 752, cw = 512, ch = 1024 },
    flag_on = { w = 384, h = 132, cw = 512, ch = 256, m = 27, u = 0.8555, v = 0.7266 },
    flag = { w = 321, h = 131, cw = 512, ch = 256, m = 27, u = 0.7324, v = 0.7227 },
}
local HOLE = { x = 0.13, y = 0.113, w = 0.74, h = 0.774 }
local TALL = 184 / 160
local MASK = "Interface\\AddOns\\GonkastUI\\Media\\Masks\\hexagon"
local DROP = 3
local BOARD = 340

local PANEL = { art = "panel", x = 20, y = 84, w = 1200, h = 610, cut = 112, edge = 62 }
local LEFT_X, RIGHT_X, COLUMN = 68, 918, 258
local TAB_W, TAB_H, TAB_STEP, TAB_Y = 146, 46, 156, 698
local Hall = {
    W = 1240, H = 760, CX = 620, CY = 374, INNER_W = COLUMN,
    CELL = 61, ARM = 86, HOLE = HOLE, TALL = TALL, MASK = MASK,
    STAGE = 330 / 480, BODY = 1.4, DROP = -49, SIZE = 0.86,
    CREST = { w = 660, y = 4 }, STAND = { w = 250, y = 548 }, ARM_Y = 582, CLOSE = { -28, -92 },
    Y = { piece = 236, facts = 312, bags = 416, alts = 444, foot = 616, tall = 56, step = 62, stack = true },
    STATS = { y = 318, h = 30, most = 9, fullY = 236, fullH = 24, fullRows = 15, side = RIGHT_X - LEFT_X, font = 14, life = true },
}

local CARD = { art = "card", x = 672, y = 30, w = 344, h = 700, cut = 112, edge = 44 }
local FLAG_W, FLAG_H, FLAG_STEP, FLAG_X, FLAG_Y = 132, 45, 60, 1008, 92
local SPAN, FROM, TO = 280, 43, 146
local ROUND_SHADE = 740
local Ring = {
    W = 1140, H = 760, CX = 330, CY = 362, INNER_W = 292,
    CELL = 60, ARM = 82, HOLE = HOLE, TALL = TALL, MASK = MASK,
    STAGE = 380 / 480, BODY = 1.218, DROP = -45, SIZE = 0.88,
    CREST = { w = 420, y = 4 }, STAND = { w = 230, y = 540 }, ARM_Y = 640, CLOSE = { -90, -44 },
    side = true, LIFT = { [0] = 54, 46 }, FULL = 350,
    Y = { sums = 58, piece = 190, facts = 258, bags = 346, alts = 368, foot = 654, tall = 42, step = 46 },
    STATS = { y = 536, h = 23, most = 8, cols = 2, gap = 20, fullY = 540, fullH = 22, fullRows = 20, font = 13 },
}
P.Styles = { hall = Hall, ring = Ring }

local SCENE = "Interface\\AddOns\\GonkastUI\\Media\\FX\\hall_scene.tga"
local function File(name) return name == "scene" and SCENE or C.SkinFile("hall_" .. name .. ".tga", C.Art("hall") or "walnut") end

local function Piece(owner, name, w, layer, sub, h)
    local a = ART[name]
    local t = owner:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(File(name))
    t:SetTexCoord(0, a.w / a.cw, 0, a.h / a.ch)
    t:SetSize(w, h or w * a.h / a.w)
    return t
end

local function Shade(owner, region, name, drop)
    local a = ART[name]
    local t = owner:CreateTexture(nil, "BACKGROUND", nil, -8)
    local mx, my = a.m / a.w * region:GetWidth(), a.m / a.h * region:GetHeight()
    t:SetTexture(File(name .. "_shadow"))
    t:SetTexCoord(0, a.u, 0, a.v)
    t:SetPoint("TOPLEFT", region, "TOPLEFT", -mx, my - (drop or DROP))
    t:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", mx, -my - (drop or DROP))
    t:SetAlpha(C.ShadowAlpha())
    return t
end

local function Boards(f, x, y, w, h)
    local a = ART.boards
    local tw, th = BOARD, BOARD * a.h / a.w
    for i = 0, math.ceil(w / tw) - 1 do
        for j = 0, math.ceil(h / th) - 1 do
            local pw, ph = math.min(tw, w - i * tw), math.min(th, h - j * th)
            local l, r, t, b = 0, pw / tw, 0, ph / th
            if i % 2 == 1 then l, r = 1, 1 - r end
            if j % 2 == 1 then t, b = 1, 1 - b end
            local p = f:CreateTexture(nil, "BACKGROUND", nil, -1)
            p:SetTexture(File("boards"))
            p:SetTexCoord(l * a.w / a.cw, r * a.w / a.cw, t * a.h / a.ch, b * a.h / a.ch)
            p:SetPoint("TOPLEFT", f, "TOPLEFT", x + i * tw, -y - j * th)
            p:SetSize(pw, ph)
        end
    end
end

local function Frame(f, box)
    local a, cut, edge = ART[box.art], box.cut, box.edge
    local unit = edge / cut
    local function Part(x, y, w, h, l, r, t, b)
        local p = f:CreateTexture(nil, "BACKGROUND", nil, 0)
        p:SetTexture(File(box.art))
        p:SetTexCoord(l / a.cw, r / a.cw, t / a.ch, b / a.ch)
        p:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
        p:SetSize(w, h)
    end
    local w, h = box.w - 2 * edge, box.h - 2 * edge
    local x2, y2 = box.w - edge, box.h - edge
    local r, b = a.w - cut, a.h - cut
    local under = edge * 0.25
    Boards(f, under, under, box.w - 2 * under, box.h - 2 * under)
    Part(0, 0, edge, edge, 0, cut, 0, cut)
    Part(x2, 0, edge, edge, r, a.w, 0, cut)
    Part(0, y2, edge, edge, 0, cut, b, a.h)
    Part(x2, y2, edge, edge, r, a.w, b, a.h)
    local function Run(long, full, put)
        local n = math.ceil(long / (full * unit))
        local step = long / n
        local take = step / unit
        for i = 0, n - 1 do
            local from, to = cut, cut + take
            if i % 2 == 1 then from, to = to, from end
            put(edge + i * step, step, from, to)
        end
    end
    Run(w, r - cut, function(at, step, from, to)
        Part(at, 0, step, edge, from, to, 0, cut)
        Part(at, y2, step, edge, from, to, b, a.h)
    end)
    Run(h, b - cut, function(at, step, from, to)
        Part(0, at, edge, step, 0, cut, from, to)
        Part(x2, at, edge, step, r, a.w, from, to)
    end)
end

local function Head(K, parent, w, y, word)
    local t = K.Text(parent, 15, "title", "CENTER")
    t:SetPoint("TOP", parent, "TOPLEFT", w / 2, -y)
    t:SetText(word)
    local rule = Piece(parent, "rule", w)
    rule:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y - 20)
    return t, { t, rule, Shade(parent, rule, "rule", 2) }
end

local function Floor(V, Drag, box)
    local floor = CreateFrame("Frame", nil, V)
    floor:SetPoint("TOPLEFT", V, "TOPLEFT", box.x, -box.y)
    floor:SetSize(box.w, box.h)
    floor:SetFrameLevel(V:GetFrameLevel() - 1)
    Drag(floor)
    local shadow = CreateFrame("Frame", nil, V, "BackdropTemplate")
    shadow:SetPoint("TOPLEFT", floor, "TOPLEFT", -20, 18)
    shadow:SetPoint("BOTTOMRIGHT", floor, "BOTTOMRIGHT", 20, -24)
    shadow:SetBackdrop({ edgeFile = C.WINDOW_SHADOW, edgeSize = 36 })
    shadow:SetFrameLevel(V:GetFrameLevel() - 2)
    Frame(floor, box)
    V.floor = floor
    return floor
end

local function Theatre(V, K, Drag, look)
    local level, cx, cy = V:GetFrameLevel(), look.CX, look.CY
    local base = CreateFrame("Frame", nil, V)
    base:SetScale(look.STAGE)
    base:SetSize(P.CX * 2, P.CY * 2)
    base:SetPoint("TOPLEFT", V, "TOPLEFT", cx / look.STAGE - P.CX, P.CY - cy / look.STAGE)
    base:SetFrameLevel(level)
    V.base = base

    local stand = CreateFrame("Frame", nil, V)
    stand:SetAllPoints(V)
    stand:SetFrameLevel(level + 2)
    local wood = Piece(stand, "stand", look.STAND.w, "OVERLAY", 2)
    wood:SetPoint("TOP", V, "TOPLEFT", cx, -look.STAND.y)
    local dark = Shade(stand, wood, "stand", 6)
    dark:SetDrawLayer("OVERLAY", 1)
    local function Dark(w, h, y, sub, a)
        local t = stand:CreateTexture(nil, "OVERLAY", nil, sub)
        t:SetTexture(P.FX .. "soft_light.tga")
        t:SetVertexColor(0, 0, 0)
        t:SetSize(w, h)
        t:SetPoint("CENTER", V, "TOPLEFT", cx, -look.STAND.y - y)
        t:SetAlpha(a * C.ShadowAlpha())
        return t
    end
    Dark(look.STAND.w * 1.52, 110, 88, 0, 1)
    V.feet = CreateFrame("Frame", nil, stand)
    V.feet:SetAllPoints(stand)
    V.feet:SetFrameLevel(level + 2)
    for i = 1, 2 do
        local t = Dark(i == 1 and 250 or 180, i == 1 and 62 or 40, 29, 3, i == 1 and 0.7 or 0.45)
        t:SetParent(V.feet)
    end
    V.stand = stand

    local head = CreateFrame("Frame", nil, V)
    local wide = look.CREST.w
    head:SetSize(wide, wide * ART.crest.h / ART.crest.w)
    head:SetPoint("TOP", V, "TOPLEFT", cx, -look.CREST.y)
    head:SetFrameLevel(level + 7)
    Drag(head)
    local crest = Piece(head, "crest", wide)
    crest:SetPoint("CENTER")
    Shade(head, crest, "crest", 5)
    local k, font = wide / 1180, wide / 660
    local function Word(size, role, from, to, y)
        local t = K.Text(head, math.max(14, math.floor(size * font + 0.5)), role, "CENTER")
        t:SetPoint("CENTER", head, "TOPLEFT", (from + to) / 2 * k, -y * k)
        t:SetWidth((to - from) * k)
        return t
    end
    V.head = head
    V.rank = Word(36, "title", 480, 700, 152)
    local words = C.Art("crestWords")
    local from, to = words and words[1] or 45, words and words[2] or 425
    V.title = Word(21, "title", from, to, 207)
    V.free = Word(18, "text", 1180 - to, 1180 - from, 207)
end

P.Parts = { ART = ART, Piece = Piece, Shade = Shade, Head = Head, Floor = Floor, Theatre = Theatre }

Hall.Build = function(V, K, Drag)
    local floor = Floor(V, Drag, PANEL)
    local scene = Piece(floor, "scene", 564, "BACKGROUND", 2, 520)
    scene:SetPoint("TOP", V, "TOPLEFT", Hall.CX, -134)
    Theatre(V, K, Drag, Hall)
end

Ring.Build = function(V, K, Drag)
    Floor(V, Drag, CARD)
    local back = CreateFrame("Frame", nil, V)
    back:SetAllPoints(V)
    back:SetFrameLevel(V:GetFrameLevel() - 1)
    local t = back:CreateTexture(nil, "BACKGROUND", nil, -8)
    t:SetTexture(P.FX .. "round_shade.tga")
    t:SetVertexColor(0.04, 0.028, 0.02, 0.92)
    t:SetSize(ROUND_SHADE, ROUND_SHADE)
    t:SetPoint("CENTER", V, "TOPLEFT", Ring.CX, -Ring.CY)
    Theatre(V, K, Drag, Ring)
end

Hall.Columns = function(V, K, right, Drag)
    local card = CreateFrame("Frame", nil, right)
    card:SetPoint("TOPLEFT", right, "TOPLEFT", RIGHT_X, 0)
    card:SetSize(COLUMN, 660)
    local attrs = CreateFrame("Frame", nil, right)
    attrs:SetPoint("TOPLEFT", right, "TOPLEFT", LEFT_X, 0)
    attrs:SetSize(COLUMN, 660)
    for _, f in ipairs({ card, attrs }) do
        f:SetHitRectInsets(0, 0, 150, 0)
        Drag(f)
    end
    V.head2 = Head(K, attrs, COLUMN, 166, "Attributes")
    local _, top = Head(K, card, COLUMN, 166, "Selected piece")
    V.cardTop, V.attrs = top, attrs
    return card
end

Ring.Columns = function(V, K, right, Drag)
    local card = CreateFrame("Frame", nil, right)
    card:SetPoint("TOPLEFT", right, "TOPLEFT", CARD.x + (CARD.w - Ring.INNER_W) / 2, 0)
    card:SetSize(Ring.INNER_W, CARD.y + CARD.h)
    card:SetHitRectInsets(0, 0, CARD.y, 0)
    Drag(card)
    local attrs = CreateFrame("Frame", nil, card)
    attrs:SetSize(Ring.INNER_W, 700)
    V.attrs, V.attrsOn = attrs, card
    V.head2 = Head(K, attrs, Ring.INNER_W, 468, "Attributes")
    local _, top = Head(K, card, Ring.INNER_W, 118, "Selected piece")
    V.cardTop = top
    return card
end

Hall.STATS.Line = function(f)
    local t = f:CreateTexture(nil, "BACKGROUND")
    t:SetColorTexture(0.52, 0.38, 0.25, 0.4)
    t:SetHeight(1)
    t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, -5)
    t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, -5)
    return t
end

local function SlotArt(a, w)
    local frame = Piece(a, "hexa", w, "ARTWORK", 5)
    frame:SetPoint("CENTER")
    Shade(a, frame, "hexa")
    return frame
end
Hall.SlotArt, Ring.SlotArt = SlotArt, SlotArt

Hall.Places = function(left, right, put)
    for i = 0, #left - 1 do
        local x, y = 366 + ((i + 1) % 2) * 33 + Hall.CELL / 2, 174 + i * 56 + Hall.CELL * TALL / 2
        put(left[i + 1], x, y, i)
        put(right[i + 1], 2 * Hall.CX - x, y, i)
    end
end

Ring.Places = function(left, right, put)
    for i = 0, #left - 1 do
        local a = math.rad(FROM + (TO - FROM) * i / (#left - 1))
        local x, y = SPAN * math.sin(a), Ring.CY - SPAN * math.cos(a)
        put(left[i + 1], Ring.CX - x, y, i)
        put(right[i + 1], Ring.CX + x, y, i)
    end
end

local function ArmPlace(look)
    return function(i, n)
        local inner = n > 2 and i > 1 and i < n
        return look.CX + (i - (n + 1) / 2) * (look.ARM + 6), look.ARM_Y + look.ARM * TALL / 2 + (inner and 8 or 0)
    end
end
Hall.ArmPlace, Ring.ArmPlace = ArmPlace(Hall), ArmPlace(Ring)

local function Tab(t, w, h, arts, side)
    t:SetSize(w, h)
    for name, key in pairs(arts) do
        local box = CreateFrame("Frame", nil, t)
        box:SetAllPoints(t)
        box:SetFrameLevel(t:GetFrameLevel())
        local art = Piece(box, key, w * ART[key].w / ART[arts.on].w, "ARTWORK", -2)
        art:SetPoint(side, t, side)
        Shade(box, art, key)
        t[name] = box
    end
    local warm = Piece(t, arts.off, w * ART[arts.off].w / ART[arts.on].w, "HIGHLIGHT")
    warm:SetPoint(side, t, side)
    warm:SetBlendMode("ADD")
    warm:SetAlpha(0.35)
    local top = CreateFrame("Frame", nil, t)
    top:SetAllPoints(t)
    top:SetFrameLevel(t:GetFrameLevel() + 1)
    t.text:SetParent(top)
end

Hall.Tab = function(t) Tab(t, TAB_W, TAB_H, { on = "tab_on", off = "tab" }, "CENTER") end

Ring.Tab = function(t)
    Tab(t, FLAG_W, FLAG_H, { on = "flag_on", off = "flag" }, "LEFT")
    t.text:ClearAllPoints()
    t.text:SetPoint("LEFT", t, "LEFT", 26, 0)
end

Ring.TabPlace = function(t, i, _, on)
    t:SetSize(FLAG_W, FLAG_H)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", t:GetParent(), "TOPLEFT", FLAG_X, -FLAG_Y - (i - 1) * FLAG_STEP)
    t.on:SetShown(on)
    t.off:SetShown(not on)
    t:Show()
end

Hall.TabPlace = function(t, i, n, on)
    t:SetSize(TAB_W, TAB_H)
    t:ClearAllPoints()
    t:SetPoint("TOP", t:GetParent(), "TOPLEFT", Hall.CX + (i - (n + 1) / 2) * TAB_STEP, -TAB_Y)
    t.on:SetShown(on)
    t.off:SetShown(not on)
    t:Show()
end
