local _, ns = ...

local C = ns.Canvas
local P = ns.CharacterPanel
local Parts = P.Parts
local ART = Parts.ART
local Piece, Shade, Head = Parts.Piece, Parts.Shade, Parts.Head

ART.alcove = { w = 459, h = 494, cw = 512, ch = 512 }
ART.ledger = { w = 487, h = 182, cw = 512, ch = 256 }
ART.badge = { w = 162, h = 90, cw = 256, ch = 128, m = 21, u = 0.7969, v = 0.5156 }
ART.shut = { w = 64, h = 63, cw = 64, ch = 64, m = 15, u = 0.7344, v = 0.7266 }

local FRAME = "skin/aura_frame"
local HEX = "Interface\\AddOns\\GonkastUI\\Media\\Icons\\Hex\\"
local PANEL = { art = "panel", x = 20, y = 52, w = 560, h = 728, cut = 112, edge = 55 }
local SHEET = { art = "card", x = 0, y = 0, w = 344, h = 548, cut = 112, edge = 44 }
local SCENE = { x = 126, y = 122, w = 348 }
local BOX_Y, BADGE_W, BADGE_Y, LINE_Y = 556, 102, 470, 533
local COL_X, COL_Y, COL_STEP, ARM_STEP = 90, 148, 63, 74
local SHEET_Y, SLIDE, OUT = 116, 13, 46
local RISE = 0.45
local RIM, HOLE_SHARE = 9, 52 / 68
local TAB_W, TAB_H, TAB_STEP, TAB_Y, ICON = 98, 88, 102, 782, 70
local TABS = { Character = "role_tank", Reputation = "quest", Skills = "repair", PvP = "combat", Currency = "greed", Statistics = "tracking" }
local NAMES = { Finger0 = "Ring", Finger1 = "Ring", Trinket0 = "Trinket", Trinket1 = "Trinket", MainHand = "Main hand", SecondaryHand = "Off hand" }

local Look = {
    W = 600, H = 870, CX = 300, CY = 309, INNER_W = 292,
    CELL = 60, ARM = 66, TALL = 1, MASK = "Interface\\Buttons\\WHITE8X8",
    STAGE = 0.7, BODY = 1.3416, DROP = 47, SIZE = 0.82,
    FLAT = true, HEAD = 196, CLOSEST = 2.4, AURA = 0.1, GLOW = 430,
    CREST = { w = 400, y = 0 }, STAND = { w = 236, y = 412 }, ARM_Y = 689,
    side = true,
    Y = { piece = 92, facts = 161, bags = 250, alts = 274, foot = 482, tall = 42, step = 46 },
    STATS = { y = 572, h = 24, most = 8, cols = 2, gap = 24, w = 304, font = 14, more = true, restY = 90, restEnd = 474, restMost = 24 },
}
P.Styles.classic = Look

Look.Build = function(V, K, Drag)
    local _, _, _, _, _, info = C.Texture(FRAME)
    Look.HOLE = info and info.rect or { x = 0.15, y = 0.15, w = 0.7, h = 0.7 }
    local floor = Parts.Floor(V, Drag, PANEL)
    Piece(floor, "alcove", SCENE.w, "BACKGROUND", 2):SetPoint("TOPLEFT", V, "TOPLEFT", SCENE.x, -SCENE.y)
    Piece(floor, "ledger", SCENE.w, "BACKGROUND", 2):SetPoint("TOPLEFT", V, "TOPLEFT", SCENE.x, -BOX_Y)
    Parts.Theatre(V, K, Drag, Look)

    local top = CreateFrame("Frame", nil, V)
    top:SetAllPoints(V)
    top:SetFrameLevel(V:GetFrameLevel() + 8)
    local badge = Piece(top, "badge", BADGE_W)
    badge:SetPoint("TOP", V, "TOPLEFT", Look.CX, -BADGE_Y)
    Shade(top, badge, "badge")
    V.avg = K.Text(top, 20, "title", "CENTER")
    V.avg:SetPoint("CENTER", badge, "CENTER", 0, 8)
    local word = K.Text(top, 12, "sub", "CENTER")
    word:SetPoint("CENTER", badge, "CENTER", 0, -11)
    word:SetText("Item level")
    V.line = K.Text(top, 15, "text", "CENTER")
    V.line:SetPoint("TOP", V, "TOPLEFT", Look.CX, -LINE_Y)
    V.line:SetWidth(SCENE.w - 8)
end

Look.Numbers = function(V, Number, card)
    local half, a, b = Look.INNER_W / 2, nil, nil
    V.life, a = Number(card, 0, half, "Health", "text", 414)
    V.wear, b = Number(card, half, half, "Durability", "text", 414)
    V.sums = { V.life, a, V.wear, b }
end

Look.Columns = function(V, K, right, Drag)
    local sheet = CreateFrame("Frame", nil, right)
    sheet:SetSize(SHEET.w, SHEET.h)
    sheet:SetFrameLevel(math.max(1, V:GetFrameLevel() - 4))
    Parts.Floor(sheet, Drag, SHEET)
    sheet:Hide()
    sheet.t, sheet.want = 0, 0
    V.sheet = sheet
    local card = CreateFrame("Frame", nil, sheet)
    card:SetPoint("TOPLEFT", sheet, "TOPLEFT", (SHEET.w - Look.INNER_W) / 2, 0)
    card:SetSize(Look.INNER_W, SHEET.h)
    card:SetFrameLevel(sheet:GetFrameLevel() + 1)
    local attrs = CreateFrame("Frame", nil, right)
    attrs:SetPoint("TOPLEFT", V, "TOPLEFT", (Look.W - Look.STATS.w) / 2, 0)
    attrs:SetSize(Look.STATS.w, BOX_Y + 130)
    V.attrs, V.rest = attrs, card
    local _, top = Head(K, card, Look.INNER_W, 34, "Selected piece")
    V.cardTop = top
    V.head2, V.fullTop = Head(K, card, Look.INNER_W, 34, "More attributes")
    V.fullWord = "More attributes"
    return card
end

local function PlaceSheet(V)
    local sheet = V.sheet
    local left = sheet.left
    local slide = OUT * (1 - sheet.t)
    sheet:ClearAllPoints()
    if left then
        sheet:SetPoint("TOPRIGHT", V, "TOPLEFT", PANEL.x + 4 + slide, -SHEET_Y)
    else
        sheet:SetPoint("TOPLEFT", V, "TOPLEFT", PANEL.x + PANEL.w - 4 - slide, -SHEET_Y)
    end
    sheet:SetAlpha(sheet.t)
    sheet:SetShown(sheet.t > 0)
end

Look.Choose = function(V, same)
    local sheet = V.sheet
    sheet.want = same and sheet.want == 1 and 0 or 1
    if sheet.want == 1 and sheet.t == 0 then
        local scale = V:GetEffectiveScale()
        sheet.left = ((V:GetRight() or 0) + SHEET.w - 20) * scale > UIParent:GetWidth() * UIParent:GetEffectiveScale()
    end
end

Look.Shut = function(V)
    V.sheet.t, V.sheet.want = 0, 0
    PlaceSheet(V)
end

Look.Step = function(V, el)
    local sheet = V.sheet
    if sheet.t == sheet.want then return end
    sheet.t = P.Toward(sheet.t, sheet.want, el, SLIDE)
    if math.abs(sheet.t - sheet.want) < 0.01 then sheet.t = sheet.want end
    PlaceSheet(V)
end

Look.SlotArt = function(a, w)
    local frame = a:CreateTexture(nil, "ARTWORK", nil, 5)
    frame:SetSize(w, w)
    frame:SetPoint("CENTER")
    C.ApplyTexture(frame, FRAME)
    C.Shadow(a, frame, FRAME)
    a.frame = frame
    return frame
end

Look.Dress = function(s, a, w, K)
    C.InnerShadow(a, a.frame, FRAME, "ARTWORK", 4)
    C.ApplyTexture(s.rim, FRAME .. "_hole")
    s.rim:SetSize((w + RIM) / HOLE_SHARE, (w + RIM) / HOLE_SHARE)
    s.rise = a:CreateTexture(nil, "ARTWORK", nil, 4)
    s.rise:SetTexture("Interface\\Buttons\\WHITE8X8")
    s.rise:SetPoint("BOTTOMLEFT", s.icon, "BOTTOMLEFT")
    s.rise:SetPoint("BOTTOMRIGHT", s.icon, "BOTTOMRIGHT")
    s.rise:SetHeight(w * 0.32)
    s.n:ClearAllPoints()
    s.n:SetPoint("BOTTOMRIGHT", s.icon, "BOTTOMRIGHT", -1, 2)
    s.word = K.Text(a, 11, "muted", "CENTER")
    s.word:SetPoint("CENTER", s.icon, "CENTER")
    s.word:SetWidth(w * 0.8)
    s.word:SetWordWrap(true)
    s.word:SetText(NAMES[s.name] or s.name)
end

Look.PaintSlot = function(s, full, quality)
    s.word:SetShown(not full)
    s.icon:SetAlpha(full and 1 or 0)
    local q = full and (quality or 1) > 1 and C.QUALITY[quality]
    s.rise:SetShown(q and true or false)
    if q then s.rise:SetGradient("VERTICAL", CreateColor(q[1], q[2], q[3], RISE), CreateColor(q[1], q[2], q[3], 0)) end
end

Look.Line = function(V, name, q, spot)
    local g = C.Color("sub")
    V.line:SetText(("|cff%02x%02x%02x%s|r  |cff%02x%02x%02x%s|r"):format(q[1] * 255, q[2] * 255, q[3] * 255, name, g[1] * 255, g[2] * 255, g[3] * 255, spot))
end

Look.Places = function(left, right, put)
    for i = 0, #left - 1 do
        local y = COL_Y + i * COL_STEP
        put(left[i + 1], COL_X, y, i)
        put(right[i + 1], 2 * Look.CX - COL_X, y, i)
    end
end

Look.ArmPlace = function(i, n)
    return Look.CX + (i - (n + 1) / 2) * ARM_STEP, Look.ARM_Y + Look.ARM / 2
end

Look.CloseButton = function(right, V, K)
    local b = CreateFrame("Button", nil, right)
    b:SetSize(36, 36)
    b:SetPoint("CENTER", V, "TOPLEFT", PANEL.x + PANEL.w - 19, -PANEL.y - 19)
    b:SetFrameLevel(V:GetFrameLevel() + 12)
    local art = Piece(b, "shut", 32)
    art:SetPoint("CENTER")
    Shade(b, art, "shut")
    local cross = K.Text(b, 17, "title", "CENTER")
    cross:SetPoint("CENTER", b, "CENTER", 0, 1)
    cross:SetText("×")
    local warm = Piece(b, "shut", 32, "HIGHLIGHT")
    warm:SetPoint("CENTER")
    warm:SetBlendMode("ADD")
    warm:SetAlpha(0.4)
    return b
end

Look.Tab = function(t)
    local box = CreateFrame("Frame", nil, t)
    box:SetSize(ICON, ICON)
    box:SetPoint("CENTER", t, "TOP", 0, -ICON / 2)
    box:SetFrameLevel(t:GetFrameLevel())
    t.hex = box:CreateTexture(nil, "ARTWORK")
    t.hex:SetAllPoints(box)
    C.IconShadow(box, t.hex)
    local halo = t:CreateTexture(nil, "BACKGROUND", nil, -8)
    halo:SetTexture(P.FX .. "soft_disc.tga")
    halo:SetSize(ICON * 1.6, ICON * 1.6)
    halo:SetPoint("CENTER", t, "TOP", 0, -ICON / 2 - 4)
    halo:SetAlpha(0.9 * C.ShadowAlpha())
    C.StyleText(t.text, 14)
    t.shade = t:CreateTexture(nil, "BACKGROUND", nil, -7)
    t.shade:SetTexture(P.FX .. "soft_disc.tga")
    t.shade:SetPoint("CENTER", t.text, "CENTER", 0, -1)
    t.shade:SetAlpha(C.ShadowAlpha())
    t.on, t.off = CreateFrame("Frame", nil, box), CreateFrame("Frame", nil, box)
    t.text:ClearAllPoints()
    t.text:SetPoint("TOP", box, "BOTTOM", 0, 2)
    local function Size(v) return function() box:SetScale(v) end end
    t:HookScript("OnEnter", Size(1.08))
    t:HookScript("OnLeave", Size(1))
    t:HookScript("OnMouseDown", Size(0.94))
    t:HookScript("OnMouseUp", Size(1))
end

Look.TabPlace = function(t, i, n, on)
    t:SetSize(TAB_W, TAB_H)
    t.shade:SetSize((t.text:GetStringWidth() or 60) + 44, 38)
    t.hex:SetTexture(HEX .. (TABS[t.text:GetText()] or "tracking"))
    t:ClearAllPoints()
    t:SetPoint("TOP", t:GetParent(), "TOPLEFT", Look.CX + (i - (n + 1) / 2) * TAB_STEP, -TAB_Y)
    local v = on and 1 or 0.72
    t.hex:SetDesaturation(on and 0 or 0.45)
    t.hex:SetVertexColor(v, v, v)
    t.on:SetShown(on)
    t.off:SetShown(not on)
    t:Show()
end
