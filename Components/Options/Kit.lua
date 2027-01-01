local _, ns = ...

local M = ns:NewModule("Options")
M.label = "Options panel"
M.defaults = { profile = { point = false } }

local C = ns.Canvas

local MAP_W, MAP_H = 432, 243
local STAGE = { x = 28, y = 156, w = 548, h = 308 }
local CW = 360
local K = 0.55

local function Art() return ns.GetConfig("OptionsArt") or {} end

local function ArtTex(parent, widget, layer, drawLayer, sub)
    local info = Art()[widget]
    local e = info and info[layer]
    local tex = parent:CreateTexture(nil, drawLayer or "ARTWORK", nil, sub or 0)
    tex:SetTexture(C.SkinFile("options\\" .. widget .. "_" .. layer .. ".tga"))
    if e then
        tex:SetTexCoord(e.l, e.r, e.t, e.b)
        return tex, e.w * K, e.h * K, e
    end
    return tex, 32, 32
end

local function Fit(tex, region, widget, layer)
    local A = Art()[widget]
    local base, e = A and A.base, A and A[layer]
    if not (base and e) then tex:SetAllPoints(region) return end
    local texW = base.w / (base.r - base.l)
    local texH = base.h / (base.b - base.t)
    local function Place()
        local w, h = region:GetWidth(), region:GetHeight()
        if not (w and w > 0 and h and h > 0) then return end
        local sx, sy = w / base.w, h / base.h
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", region, "TOPLEFT", (e.l - base.l) * texW * sx, -(e.t - base.t) * texH * sy)
        tex:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", (e.r - base.r) * texW * sx, -(e.b - base.b) * texH * sy)
    end
    tex:SetAllPoints(region)
    region:HookScript("OnSizeChanged", Place)
    Place()
end

local GLOW = { 1, 0.78, 0.35 }

local function Text(parent, size, role, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    C.StyleText(fs, size)
    C.Paint(fs, role or "text")
    return fs
end

local SkinFile = C.SkinTga

local function Inset(parent)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetBackdrop({
        bgFile = SkinFile("inset_bg"), edgeFile = SkinFile("inset_border"),
        tile = true, tileSize = 128, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    return f
end

local function Carved(f, edge, back)
    f:SetBackdrop({
        bgFile = back and SkinFile("window_bg") or nil, edgeFile = SkinFile("window_border"),
        tile = true, tileSize = 192, edgeSize = edge,
        insets = { left = 5, right = 5, top = 5, bottom = 5 },
    })
end

local function SoftShadow(f, reach)
    reach = reach or 0
    local s = CreateFrame("Frame", nil, f, "BackdropTemplate")
    s:SetPoint("TOPLEFT", f, "TOPLEFT", -12 - reach, 10 + reach)
    s:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 12 + reach, -14 - reach)
    s:SetBackdrop({ edgeFile = C.WINDOW_SHADOW, edgeSize = 22 + reach })
    s:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
end

local function Piece(parent, key, w, sub)
    local t = parent:CreateTexture(nil, "ARTWORK", nil, sub or 0)
    C.ApplyTexture(t, key)
    local _, _, _, _, _, info = C.Texture(key)
    t:SetSize(w, info and w * info.h / info.w or w)
    C.Shadow(parent, t, key)
    return t
end

local function LongButton(btn, widget)
    C.Long(btn, btn, widget, "base", "ARTWORK")
    C.Long(btn, btn, widget, "shadow_outer", "BACKGROUND")
    local hl = C.Long(btn, btn, widget, "hover_add", "HIGHLIGHT")
    if hl then hl:SetBlendMode("ADD") end
    local p = C.Long(btn, btn, widget, "pushed", "ARTWORK", 1)
    if p then
        p:Hide()
        btn:HookScript("OnMouseDown", function() p:Show() end)
        btn:HookScript("OnMouseUp", function() p:Hide() end)
        btn:HookScript("OnHide", function() p:Hide() end)
    end
    return btn
end

local function SkinButton(btn, widget, w, h)
    local base = ArtTex(btn, widget, "base", "ARTWORK")
    base:SetAllPoints(btn)
    local shadow = ArtTex(btn, widget, "shadow_outer", "BACKGROUND")
    Fit(shadow, btn, widget, "shadow_outer")
    local hl = ArtTex(btn, widget, "hover_add", "HIGHLIGHT")
    Fit(hl, btn, widget, "hover_add")
    hl:SetBlendMode("ADD")
    local pushed = Art()[widget] and Art()[widget].pushed
    if pushed then
        local p = ArtTex(btn, widget, "pushed", "ARTWORK", 1)
        Fit(p, btn, widget, "pushed")
        p:Hide()
        btn:HookScript("OnMouseDown", function() p:Show() end)
        btn:HookScript("OnMouseUp", function() p:Hide() end)
        btn:HookScript("OnHide", function() p:Hide() end)
    end
    if w then btn:SetSize(w, h) end
    btn.base = base
    return btn
end

local function Live(db, key)
    local function Now() return key and db.profile[key] or db.profile end
    return setmetatable({}, { __index = function(_, k) return Now()[k] end, __newindex = function(_, k, v) Now()[k] = v end })
end

local function Lit(row, right)
    local wash = row:CreateTexture(nil, "BACKGROUND", nil, -1)
    wash:SetPoint("TOPLEFT", row, "TOPLEFT", -12, -1)
    wash:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", right or 12, row.mid and row.mid * 2 + 1 or 1)
    wash:SetColorTexture(1, 1, 1, 1)
    wash:SetGradient("HORIZONTAL", CreateColor(1, 0.78, 0.35, 0.24), CreateColor(1, 0.78, 0.35, 0.04))
    local edge = row:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT", wash, "TOPLEFT", 0, 0)
    edge:SetPoint("BOTTOMLEFT", wash, "BOTTOMLEFT", 0, 0)
    edge:SetWidth(2)
    edge:SetColorTexture(1, 0.78, 0.35, 1)
    local glow = {}
    glow.Show = function() wash:Show(); edge:Show() end
    glow.Hide = function() wash:Hide(); edge:Hide() end
    glow:Hide()
    row.glow = glow
end

local Click = ns.Panel.Click

local function Switch(parent)
    local btn = CreateFrame("Button", nil, parent)
    local on, w, h = ArtTex(btn, "toggle_switch_on", "base", "ARTWORK")
    local off = ArtTex(btn, "toggle_switch_off", "base", "ARTWORK")
    on:SetAllPoints(btn); off:SetAllPoints(btn)
    local hl = ArtTex(btn, "toggle_switch_off", "hover_add", "HIGHLIGHT")
    Fit(hl, btn, "toggle_switch_off", "hover_add"); hl:SetBlendMode("ADD")
    btn:SetSize(w * 1.1, h * 1.1)
    btn.Set = function(v) on:SetShown(v); off:SetShown(not v) end
    return btn
end

local BUTTON_H = 30
local function ActionButton(parent, label, primary, width, template)
    local widget = primary and "action_btn_primary" or "action_btn_secondary"
    local btn = CreateFrame("Button", nil, parent, template)
    btn:SetSize(width or 170, BUTTON_H)
    LongButton(btn, widget)
    local fs = Text(btn, 14, primary and "title" or "text")
    fs:SetPoint("CENTER", btn, "CENTER", 0, 1)
    fs:SetText(label)
    btn.label = fs
    local glow = C.Long(btn, btn, widget, "glow", "BACKGROUND", 1)
    glow:SetVertexColor(GLOW[1], GLOW[2], GLOW[3], 0.8)
    glow:SetBlendMode("ADD")
    glow:Hide()
    btn.glow = glow
    return btn
end

local covers = 0
local function Secured(btn, parent)
    btn:RegisterForClicks("AnyUp")
    local armed, cover, sign = false, nil, nil
    local function Forward(event)
        return function(_, ...)
            local f = btn:GetScript(event)
            if f then f(btn, ...) end
        end
    end
    local function Build()
        covers = covers + 1
        cover = CreateFrame("Button", "GonkastUIReloadKey" .. covers, UIParent, "SecureActionButtonTemplate")
        cover:Hide()
        cover:RegisterForClicks("AnyUp")
        cover:SetAttribute("useOnKeyDown", false)
        cover:SetAttribute("type", "macro")
        cover:SetAttribute("macrotext", "/reload")
        for _, e in ipairs({ "PreClick", "PostClick", "OnMouseDown", "OnMouseUp" }) do cover:SetScript(e, Forward(e)) end
        cover:SetScript("OnEnter", function()
            btn:LockHighlight()
            Forward("OnEnter")()
        end)
        cover:SetScript("OnLeave", function()
            btn:UnlockHighlight()
            Forward("OnLeave")()
        end)
        cover:SetScript("OnHide", function() btn:UnlockHighlight() end)
        cover.padHome = parent
        if ns.Pad then ns.Pad.Window(cover) end
        btn.cover = cover
    end
    local function Place()
        if InCombatLockdown() then return end
        local left, bottom = btn:GetLeft(), btn:GetBottom()
        if not (armed and btn:IsVisible() and left and bottom) then
            sign = nil
            if cover and cover:IsShown() then
                cover:Hide()
                btn:SetAttribute("nodeignore", nil)
            end
            return
        end
        local scale, level = btn:GetEffectiveScale(), btn:GetFrameLevel()
        local now = table.concat({ left, bottom, scale, level }, " ")
        if now == sign then return end
        sign = now
        if not cover then Build() end
        cover:SetScale(scale / UIParent:GetEffectiveScale())
        cover:SetFrameStrata("FULLSCREEN_DIALOG")
        cover:SetFrameLevel(math.min(level + 10, 9990))
        cover:SetSize(btn:GetWidth(), btn:GetHeight())
        cover:ClearAllPoints()
        cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
        cover:Show()
        btn:SetAttribute("nodeignore", true)
    end
    local watch = CreateFrame("Frame", nil, btn)
    watch:SetScript("OnUpdate", Place)
    watch:SetScript("OnShow", Place)
    watch:SetScript("OnHide", Place)
    watch:RegisterEvent("PLAYER_REGEN_DISABLED")
    watch:SetScript("OnEvent", function()
        sign = nil
        if cover and not InCombatLockdown() then cover:Hide() end
    end)
    btn.Arm = function(on)
        armed = on and true or false
        Place()
    end
    return btn
end

local function ReloadButton(parent, label, width)
    return Secured(ActionButton(parent, label, true, width), parent)
end

local SCHEME_COLOR = {
    xp = { 0.55, 0.32, 0.72 }, shift = { 0.42, 0.72, 1 }, ctrl = { 0.45, 1, 0.5 }, alt = { 1, 0.62, 0.25 }, fourth = { 1, 0.82, 0.36 },
}

local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local SKIN_ICONS = { "Ability_Warrior_SavageBlow", "Spell_Fire_FlameBolt", "Spell_Nature_Rejuvenation", "Spell_Frost_FrostBolt02" }

local function SkinPiece(area, skin, key, x, y, w, h, sub, shadow)
    local tex = area:CreateTexture(nil, "ARTWORK", nil, sub)
    if not C.ApplyTexture(tex, key, skin) then tex:Hide() return tex end
    tex:SetSize(w, h)
    tex:SetPoint("TOPLEFT", area, "TOPLEFT", x, -y)
    if shadow then C.Shadow(area, tex, key, 1, skin) end
    return tex
end

local function SkinHole(area, skin, key, x, y, w, h)
    local _, _, _, _, _, info = C.Texture(key, skin)
    local hole = info and info.hole or { cx = 0.5, cy = 0.5, r = 0.38 }
    local d = hole.r * w * 2 + 2
    local back = area:CreateTexture(nil, "ARTWORK", nil, 3)
    back:SetSize(d, d)
    back:SetPoint("CENTER", area, "TOPLEFT", x + hole.cx * w, -(y + hole.cy * h))
    back:SetTexture(ROUND)
    back:SetVertexColor(0.05, 0.05, 0.06)
    local mask = area:CreateMaskTexture()
    mask:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(back)
    return back, mask, d
end

local CONTINENTS = { 1415, 13 }
local VIEW = { x = 0.53, y = 0.355, size = 0.38 }
local function WorldArt(area, hole, mask, d)
    for _, id in ipairs(CONTINENTS) do
        local layers = C_Map.GetMapArtLayers(id)
        local layer, tiles = layers and layers[1], C_Map.GetMapArtLayerTextures(id, 1)
        if layer and tiles and tiles[1] then
            local k = d / (VIEW.size * layer.layerHeight)
            local w, h = layer.tileWidth * k, layer.tileHeight * k
            local left, top = d / 2 - VIEW.x * layer.layerWidth * k, d / 2 - VIEW.y * layer.layerHeight * k
            local cols = math.ceil(layer.layerWidth / layer.tileWidth)
            for i, file in ipairs(tiles) do
                local x, y = left + (i - 1) % cols * w, top + math.floor((i - 1) / cols) * h
                if x < d and y < d and x + w > 0 and y + h > 0 then
                    local t = area:CreateTexture(nil, "ARTWORK", nil, 4)
                    t:SetTexture(file)
                    t:SetSize(w, h)
                    t:SetPoint("TOPLEFT", hole, "TOPLEFT", x, -y)
                    t:AddMaskTexture(mask)
                end
            end
            return
        end
    end
end

local function Group(name) return ns:GetModule(name, true) end

local SCREEN = 1920

local function DrawBar(area, skin, el, name, dx, dy, pct, color)
    local f, r, k = el[name .. "-frame"], el[name .. "-fill"], MAP_W / SCREEN
    if not (f and r and r.track) then return end
    local t = r.track
    SkinPiece(area, skin, r.fillTex, (t.x + dx) * k, (t.y + dy) * k, t.w * k, t.h * k, 0):SetVertexColor(0.1, 0.1, 0.11)
    local fill = SkinPiece(area, skin, r.fillTex, (t.x + dx) * k, (t.y + dy) * k, t.w * k * pct, t.h * k, 1)
    local _, l, rr, top, b = C.Texture(r.fillTex, skin)
    if l then fill:SetTexCoord(l, l + (rr - l) * pct, top, b) end
    local c = color or r.color
    fill:SetVertexColor(c[1], c[2], c[3])
    SkinPiece(area, skin, f.tex, (f.x + dx) * k, (f.y + dy) * k, f.w * k, f.h * k, -1)
end

local function DrawFace(area, skin, el, dx, dy, tint)
    local o, k = el["player-portrait-frame"], MAP_W / SCREEN
    if not o then return end
    local back = SkinHole(area, skin, o.tex, (o.x + dx) * k, (o.y + dy) * k, o.w * k, o.h * k)
    back:SetVertexColor(tint[1], tint[2], tint[3])
    SkinPiece(area, skin, o.tex, (o.x + dx) * k, (o.y + dy) * k, o.w * k, o.h * k, 6)
end

local GREEN, RED = { 0.27, 0.46, 0.16 }, { 0.62, 0.14, 0.11 }
local FACE, FOE = { 0.16, 0.17, 0.2 }, { 0.3, 0.09, 0.07 }

local function DrawSlots(area, skin, x, y, size, step, n, first)
    local k, key = MAP_W / SCREEN, "skin/04_square_frame"
    for i = 1, n do
        local icon = area:CreateTexture(nil, "ARTWORK", nil, 1)
        icon:SetTexture("Interface\\Icons\\" .. SKIN_ICONS[(i - 1 + (first or 0)) % #SKIN_ICONS + 1])
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetSize(size * 0.76 * k, size * 0.76 * k)
        icon:SetPoint("TOPLEFT", area, "TOPLEFT", (x + (i - 1) * step + size * 0.12) * k, -(y + size * 0.12) * k)
        SkinPiece(area, skin, key, (x + (i - 1) * step) * k, y * k, size * k, size * k, 2)
    end
end

local function DrawComb(area, skin)
    local k, key = MAP_W / SCREEN, "skin/hex_frame"
    local file = C.SkinFile("hexagon", skin)
    for i = 1, 8 do
        local box = Group("ActionBars").CombBox(i)
        local mask = area:CreateMaskTexture()
        mask:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        local icon = area:CreateTexture(nil, "ARTWORK", nil, 1)
        icon:SetTexture("Interface\\Icons\\" .. SKIN_ICONS[(i - 1) % #SKIN_ICONS + 1])
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetSize(box.w * 0.74 * k, box.h * 0.74 * k)
        icon:SetPoint("CENTER", area, "TOPLEFT", (box.x + box.w / 2) * k, -(box.y + box.h / 2) * k)
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
        SkinPiece(area, skin, key, box.x * k, box.y * k, box.w * k, box.h * k, 2)
    end
end

local WORDS, NAME = { 0.86, 0.83, 0.76 }, { 0.95, 0.78, 0.4 }

local function DrawLine(area, x, y, w, color, alpha)
    local k = MAP_W / SCREEN
    local t = area:CreateTexture(nil, "ARTWORK", nil, 2)
    t:SetSize(w * k, 9 * k)
    t:SetPoint("TOPLEFT", area, "TOPLEFT", x * k, -y * k)
    t:SetColorTexture(color[1], color[2], color[3], alpha or 0.75)
end

local function DrawPanel(area, x, y, w, h, alpha)
    local k = MAP_W / SCREEN
    local t = area:CreateTexture(nil, "ARTWORK", nil, 0)
    t:SetSize(w * k, h * k)
    t:SetPoint("TOPLEFT", area, "TOPLEFT", x * k, -y * k)
    t:SetColorTexture(0.05, 0.045, 0.04, alpha)
end

local LIKE = {
    modern = { you = { -596, -70, 290, 690, 394, 160 }, target = { 596, -70, 1236, 690, 394, 160 }, party = { -24, -530 } },
    legacy = { you = { -876, -754, 12, 12, 392, 150 }, target = { -225, -754, 416, 12, 392, 150 }, party = { -24, -458 } },
}

local function DrawExtras(area, skin, layout, Zone)
    local corners, like = layout == "corners", LIKE[layout]
    if not corners then
        local dx, dy = like and -262 or 0, like and -24 or 0
        DrawSlots(area, skin, 1644 + dx, 44 + dy, 42, 48, 5)
        Zone("unitframes", "buffs", "Buffs", 1632 + dx, 32 + dy, 260, 66)
    end
    local x, y = corners and 256 or like and 24 or 48, corners and 590 or like and 882 or 822
    DrawPanel(area, x, y, 340, 170, 0.35)
    for i, w in ipairs({ 250, 300, 190, 270, 220 }) do
        DrawLine(area, x + 16, y - 8 + i * 28, 56, NAME, 0.8)
        DrawLine(area, x + 80, y - 8 + i * 28, w - 64, WORDS, 0.7)
    end
    Zone("chat", "chat", "Chat", x - 12, y - 12, 364, 194)
end

local function DrawMap(root, layout, bars, parts)
    local area = root
    local function Part(name)
        if not parts then return end
        if not parts[name] then
            parts[name] = CreateFrame("Frame", nil, root)
            parts[name]:SetAllPoints(root)
        end
        area = parts[name]
    end
    Part("frames")
    local skin = C.Skin()
    local el, k = (ns.GetConfig("Canvas", skin) or {}).el or {}, MAP_W / SCREEN
    local zones = {}
    local function Zone(theme, tab, label, x, y, w, h) zones[#zones + 1] = { theme, tab, label, x, y, w, h } end
    local function Bars(side, dx, dy, health)
        DrawBar(area, skin, el, "player-health-" .. side, dx, dy, 0.82, health)
        DrawBar(area, skin, el, "player-power-" .. side, dx, dy, 0.6)
    end
    local function Half(side, dx, dy, health, tint)
        Bars(side, dx, dy, health)
        DrawFace(area, skin, el, dx, dy, tint)
    end
    local function Plate(dx, dy)
        DrawBar(area, skin, el, "nameplate-health", dx, dy, 0.7, RED)
    end
    if layout == "classic" or layout == "split" then
        Bars("left", 0, 0, GREEN)
        Bars("right", 0, 0, layout == "split" and RED or GREEN)
        DrawFace(area, skin, el, 0, 0, FACE)
        Zone("unitframes", "you", layout == "split" and "You and your target" or "Your frame", 630, 750, 660, 178)
        if layout == "classic" then
            DrawBar(area, skin, el, "target-health", 0, 0, 0.75, RED)
            Zone("unitframes", "you", "Your target", 820, 56, 280, 104)
        end
    elseif layout == "corners" then
        Half("right", -765, 82, GREEN, FACE)
        Half("left", 838, -676, RED, FOE)
        Zone("unitframes", "you", "Your frame", 110, 834, 420, 178)
        Zone("unitframes", "you", "Your target", 1468, 76, 414, 178)
    elseif LIKE[layout] then
        local a, b = LIKE[layout].you, LIKE[layout].target
        Half("right", a[1], a[2], GREEN, FACE)
        Half("left", b[1], b[2], RED, FOE)
        Zone("unitframes", "you", "Your frame", a[3], a[4], a[5], a[6])
        Zone("unitframes", "you", "Your target", b[3], b[4], b[5], b[6])
    else
        Half("right", -110, -190, GREEN, FACE)
        Half("left", 340, -560, RED, FOE)
        Zone("unitframes", "you", "Your frame", 765, 562, 420, 178)
        Zone("unitframes", "you", "Your target", 970, 192, 414, 178)
    end
    Part("plates")
    Plate(layout == "plates" and -560 or 0, layout == "plates" and -30 or 40)
    Plate(-720, 90)
    Zone("nameplates", nil, "Nameplates", layout == "plates" and 560 or 1120, layout == "plates" and 210 or 280, 160, 66)
    Zone("nameplates", nil, "Nameplates", 400, 330, 160, 66)
    Part("frames")
    local px, py = layout == "corners" and 0 or 1628, layout == "corners" and -240 or -310
    if LIKE[layout] then px, py = LIKE[layout].party[1], LIKE[layout].party[2] end
    for i = 1, 4 do
        local n = "party-" .. i .. "-health"
        if el[n .. "-frame"] then DrawBar(area, skin, el, n, px, py, 1 - i * 0.12, GREEN) end
    end
    Zone("unitframes", "group", "Group", 34 + px, 675 + py, 196, 350)
    Part("bars")
    if LIKE[layout] then
        for i = 1, 12 do DrawSlots(area, skin, 1866, 400 + (i - 1) * 45, 40, 45, 1, i) end
        Zone("actionbars", nil, "Action bars", 1858, 392, 56, 551)
        DrawPanel(area, 640, 1046, 640, 22, 0.85)
        DrawLine(area, 654, 1053, 380, SCHEME_COLOR.xp, 0.95)
    end
    if bars == "stacked" and LIKE[layout] then
        for i = 0, 2 do DrawSlots(area, skin, 674, 882 + i * 48, 44, 48, 12, i * 3) end
        Zone("actionbars", nil, "Action bars", 666, 874, 588, 156)
    elseif bars == "stacked" then
        for i = 0, 2 do DrawSlots(area, skin, 650, 912 + i * 54, 50, 53, 12) end
        Zone("actionbars", nil, "Action bars", 640, 904, 650, 170)
    else
        local m = el["actionbar-page-medallion"]
        local ab = Group("ActionBars")
        local comb = ab and layout == "plates" and ab.db.profile.comb ~= false
        if parts and parts.comb ~= nil then comb = ab and layout == "plates" and parts.comb end
        local ox, oy = 0, 0
        if comb then ox, oy = ab.CombHub(m) end
        if m and bars ~= "dynamic" then SkinPiece(area, skin, m.tex, (m.x + ox - 6) * k, (m.y + oy - 6) * k, m.w * 1.3 * k, m.h * 1.3 * k, 2) end
        if bars == "dynamic" then
            for _, g in ipairs({ { 0, 14, "shift" }, { 17, 0, "ctrl" }, { 17, 28, "alt" }, { 34, 14, "fourth" } }) do
                local t, c = SkinPiece(area, skin, "skin/05_diamond_badge", (636 + ox + g[1]) * k, (948 + oy + g[2]) * k, 24 * k, 26 * k, 3), SCHEME_COLOR[g[3]]
                local gem = area:CreateTexture(nil, "ARTWORK", nil, 4)
                gem:SetSize(16 * k, 17 * k)
                gem:SetPoint("CENTER", t, "CENTER", 0, 0)
                gem:SetTexture(C.SkinTga("fx\\gem_seal"))
                gem:SetVertexColor(c[1], c[2], c[3])
            end
        end
        if comb then
            DrawComb(area, skin)
            Zone("actionbars", nil, "Action bars", 735, 918, 380, 144)
        else
            DrawSlots(area, skin, 701, 944, 56, 66, 8)
            Zone("actionbars", nil, "Action bars", 624, 934, 610, 76)
        end
    end
    Part("map")
    local ring = el["minimap-ring"]
    local my = LIKE[layout] and -660 or 0
    if ring then
        local x, y, w, h = ring.x * k, (ring.y + my) * k, ring.w * k, ring.h * k
        WorldArt(area, SkinHole(area, skin, ring.tex, x, y, w, h))
        SkinPiece(area, skin, ring.tex, x, y, w, h, 6)
        Zone("minimap", "map", "Minimap", 1630, 730 + my, 256, 252)
    end
    Part("quests")
    local badge = el["tracker-icon"]
    if badge then
        local qx, qy = LIKE[layout] and 1530 - badge.x or 0, LIKE[layout] and 400 - badge.y or 0
        SkinPiece(area, skin, badge.tex, (badge.x + qx) * k, (badge.y + qy) * k, badge.w * k, badge.h * k, 2)
        for i, w in ipairs({ 170, 120, 146, 96 }) do
            DrawLine(area, (i == 1 and 98 or 60) + qx, (i == 1 and 62 or 74 + i * 20) + qy, w, i == 1 and NAME or WORDS, i == 1 and 0.95 or 0.75)
        end
        Zone("minimap", "map", "Quests", 36 + qx, 36 + qy, 260, 142)
    end
    if not parts then DrawExtras(area, skin, layout, Zone) end
    return zones
end

local function Strap(parent, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    C.Long(b, b, "sidebar_nav_active", "shadow_outer", "BACKGROUND")
    local idle = C.Long(b, b, "sidebar_nav_inactive", "base", "ARTWORK", 0)
    local act = C.Long(b, b, "sidebar_nav_active", "base", "ARTWORK", 1)
    local hl = C.Long(b, b, "sidebar_nav_inactive", "hover_add", "HIGHLIGHT")
    hl:SetBlendMode("ADD")
    b.on = function(v) act:SetShown(v); idle:SetShown(not v) end
    return b
end

local function Grower(b, icon, size)
    local at, want = size, size
    local function Grow(_, el)
        at = at + (want - at) * math.min(1, el * 16)
        if math.abs(want - at) < 0.2 then at = want; b:SetScript("OnUpdate", nil) end
        icon:SetSize(at, at)
    end
    icon:SetSize(at, at)
    return function(v) want = v; b:SetScript("OnUpdate", Grow) end
end

local function IconButton(parent, name, size, x, y)
    local b = CreateFrame("Button", nil, parent)
    local halo = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    halo:SetTexture(ns.API.GetMedia("FX\\soft_light"))
    halo:SetVertexColor(1, 0.76, 0.32)
    halo:SetBlendMode("ADD")
    halo:SetSize(size * 2.1, size * 2.1)
    halo:Hide()
    local icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
    icon:SetPoint("CENTER", b, x and "LEFT" or "TOP", x or 0, y)
    halo:SetPoint("CENTER", icon, "CENTER", 0, 0)
    C.SetIcon(icon, ns.Icons[name])
    C.IconShadow(b, icon, "BACKGROUND", 2)
    local lit = b:CreateTexture(nil, "HIGHLIGHT")
    lit:SetAllPoints(icon)
    C.SetIcon(lit, ns.Icons[name])
    lit:SetBlendMode("ADD")
    lit:SetAlpha(0.35)
    b.icon, b.halo, b.text = icon, halo, Text(b, 14)
    return b, Grower(b, icon, size)
end

local function Rule(f, y)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    t:SetHeight(1)
    t:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -y)
    t:SetPoint("TOPRIGHT", f, "TOPRIGHT", -24, -y)
    C.PaintLine(t, 0.7)
end

local function Window(name, w, h)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(w, h)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:Hide()
    f:SetBackdrop({
        bgFile = SkinFile("window_bg"), edgeFile = SkinFile("window_border"),
        tile = true, tileSize = 192, edgeSize = 30,
        insets = { left = 7, right = 7, top = 7, bottom = 7 },
    })
    local shadow = CreateFrame("Frame", nil, f, "BackdropTemplate")
    shadow:SetPoint("TOPLEFT", f, "TOPLEFT", -20, 18)
    shadow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 20, -24)
    shadow:SetBackdrop({ edgeFile = C.WINDOW_SHADOW, edgeSize = 36 })
    shadow:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
    local shade = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    shade:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
    shade:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
    shade:SetColorTexture(0.04, 0.03, 0.02, 0.4)
    Rule(f, h - 62)
    ns.EscClose(f)
    if ns.Pad then ns.Pad.Window(f) end
    return f
end

local function LooseCheck(self, page, label, get, set)
    local row = CreateFrame("Frame", nil, page)
    row:SetHeight(28)
    row.label, row.words = label, label:lower()
    local btn = CreateFrame("Button", nil, row)
    local on, w, h = ArtTex(btn, "checkbox_checked", "base", "ARTWORK")
    local off = ArtTex(btn, "checkbox_unchecked", "base", "ARTWORK")
    on:SetAllPoints(btn); off:SetAllPoints(btn)
    local hl = ArtTex(btn, "checkbox_unchecked", "hover_add", "HIGHLIGHT")
    Fit(hl, btn, "checkbox_unchecked", "hover_add"); hl:SetBlendMode("ADD")
    local k = 24 / h
    btn:SetSize(w * k, h * k)
    btn:SetPoint("LEFT", row, "LEFT", 0, 0)
    local fs = Text(row, 14)
    fs:SetPoint("LEFT", btn, "RIGHT", 9, 0)
    fs:SetText(label)
    row.text = fs
    btn:SetHitRectInsets(0, -170, 0, 0)
    row.Refresh = function()
        local v = get() and true or false
        on:SetShown(v); off:SetShown(not v)
    end
    btn:SetScript("OnClick", function()
        set(not get())
        row.Refresh()
        Click()
    end)
    row.button = btn
    tinsert(self.controls, row)
    return row
end

M.ActionButton = ActionButton
M.Kit = {
    MAP_W = MAP_W, MAP_H = MAP_H, SCREEN = SCREEN, ICONS = SKIN_ICONS, SCHEME = SCHEME_COLOR,
    Window = Window, Text = Text, Piece = Piece, Strap = Strap, Switch = Switch, ActionButton = ActionButton, SkinButton = SkinButton,
    Inset = Inset, Carved = Carved, SoftShadow = SoftShadow, SkinPiece = SkinPiece, Group = Group,
    STAGE = STAGE, CW = CW, Lit = Lit, Rule = Rule, Secured = Secured, IconButton = IconButton, ROUND = ROUND, GLOW = GLOW, SkinHole = SkinHole, WorldArt = WorldArt,
    Live = Live, DrawMap = DrawMap, DrawBar = DrawBar, DrawSlots = DrawSlots, Click = Click, ReloadButton = ReloadButton, Check = LooseCheck,
}
