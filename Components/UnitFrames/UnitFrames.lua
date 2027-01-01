local _, ns = ...

local M = ns:NewModule("UnitFrames")

M.CORNER_PARTY_DY, M.CORNER_BOSS_DY = -210, 40
M.label = "Unit frames (player, target, focus, pet, party, raid, arena, bosses)"
M.standDowns = { "MyCustomFrames" }
M.defaults = { profile = {
    hideBlizzard = true,
    targetScale = 1,
    comboStyle = "gems",
    portraitY = 0.03,
    portraitZoom = 1.2,
    shields = true,
    threat = true,
    raid = true,
    raidMana = true,
    arena = true,
    quietText = true,
} }

local C = ns.Canvas
local API = ns.API
local pcall = pcall

local PARTY_DX, PARTY_DY = 1628, -310
local BOSS_DX, BOSS_DY = 128, -84
local CORNER_PARTY_UP, CORNER_ARENA_DX = -40, -56

M.PartyOnRight = function() return C.Layout() ~= "corners" and not C.Like() end

M.PartyGroup = function(name)
    if C.Like() then
        local g = C.Group(name, "TOPLEFT")
        C.Seat(g, "party")
        return g
    end
    if M.PartyOnRight() then
        local g = C.Group(name, "RIGHT")
        C.Shift(g, PARTY_DX, PARTY_DY)
        return g
    end
    C.Rebase("party", 0, CORNER_PARTY_UP)
    local g = C.Group(name, "LEFT")
    C.Shift(g, 0, M.CORNER_PARTY_DY + CORNER_PARTY_UP)
    return g
end

local NAME_LEVEL = "%s |cff3fe03f%s|r"
local DARK = 0.72

local function Box(names)
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, n in ipairs(names) do
        local e = C.Get(n)
        if e then
            x0, y0 = math.min(x0, e.x), math.min(y0, e.y)
            x1, y1 = math.max(x1, e.x + (e.w or 0)), math.max(y1, e.y + (e.h or 0))
        end
    end
    return { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }
end

M.ClickCast = function(b)
    _G.ClickCastFrames = _G.ClickCastFrames or {}
    _G.ClickCastFrames[b] = true
end

local function UnitButton(name, parent, unit, box, ownClicks)
    local b = CreateFrame("Button", name, parent, "SecureUnitButtonTemplate")
    C.Place(b, nil, parent, box)
    b:SetAttribute("unit", unit)
    b:SetAttribute("*type1", "target")
    b:SetAttribute("*type2", "togglemenu")
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnEnter", function(self)
        if GameTooltip_SetDefaultAnchor then GameTooltip_SetDefaultAnchor(GameTooltip, self) end
        pcall(GameTooltip.SetUnit, GameTooltip, unit)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b.unit = unit
    if not ownClicks then M.ClickCast(b) end
    return b
end

local function HealthBar(parent, layer)
    local h = C.Bar(parent, layer)
    if h then C.AddShield(h.bar) end
    return h
end

local function Darken(c, k)
    k = k or DARK
    return c.r * k, c.g * k, c.b * k
end

local POWER_COLOR = {
    RAGE        = { 0.62, 0.08, 0.07 },
    ENERGY      = { 0.64, 0.50, 0.07 },
    FOCUS       = { 0.66, 0.30, 0.10 },
    RUNIC_POWER = { 0.26, 0.56, 0.68 },
    LUNAR_POWER = { 0.44, 0.46, 0.70 },
    MAELSTROM   = { 0.05, 0.43, 0.40 },
    INSANITY    = { 0.36, 0.12, 0.58 },
    FURY        = { 0.62, 0.14, 0.50 },
    PAIN        = { 0.70, 0.42, 0.10 },
}
local POWER_TOKEN = { [1] = "RAGE", [2] = "FOCUS", [3] = "ENERGY", [6] = "RUNIC_POWER", [8] = "LUNAR_POWER",
    [11] = "MAELSTROM", [13] = "INSANITY", [17] = "FURY", [18] = "PAIN" }

local function PowerColor(unit, designBlue)
    local ok, ptype, token = pcall(UnitPowerType, unit)
    if not ok or not API.IsSafeNumber(ptype) then return unpack(designBlue) end
    if ptype == (Enum.PowerType and Enum.PowerType.Mana or 0) then return unpack(designBlue) end
    if not API.IsSafeString(token) then token = nil end
    local own = (token and POWER_COLOR[token]) or POWER_COLOR[POWER_TOKEN[ptype] or ""]
    if own then return unpack(own) end
    local c = PowerBarColor and ((token and PowerBarColor[token]) or PowerBarColor[ptype])
    if c and c.r then return Darken(c) end
    return unpack(designBlue)
end

local function LevelHex(level)
    if API.IsSafeString(level) then return "ff2020" end
    if not API.IsSafeNumber(level) or type(GetCreatureDifficultyColor) ~= "function" then return "ffd24d" end
    local ok, c = pcall(GetCreatureDifficultyColor, level)
    if not (ok and type(c) == "table" and c.r) then return "ffd24d" end
    return ("%02x%02x%02x"):format(math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
end

local function SetNameLevel(fs, unit)
    local okN, name = pcall(UnitName, unit)
    local okL, level = pcall(UnitLevel, unit)
    if okN and okL then
        if API.IsSafeNumber(level) and level < 0 then level = "??" end
        if pcall(fs.SetFormattedText, fs, NAME_LEVEL, name, level) then return end
    end
    if okN then pcall(fs.SetText, fs, name) end
end

local CLASS_POWER = {
    ROGUE = "ComboPoints", DRUID = "ComboPoints", PALADIN = "HolyPower", MONK = "Chi",
    WARLOCK = "SoulShards", MAGE = "ArcaneCharges", EVOKER = "Essence",
}

local GEM_SIZE = 22
local GEM_COLOR = {
    ComboPoints = { 0.95, 0.24, 0.16 }, HolyPower = { 1, 0.84, 0.36 }, Chi = { 0.36, 0.95, 0.72 },
    SoulShards = { 0.72, 0.42, 1 }, ArcaneCharges = { 0.45, 0.62, 1 }, Essence = { 0.32, 0.86, 0.8 },
}

local function GemLayer(g, piece, layer, draw, sub)
    local t = g:CreateTexture(nil, draw, nil, sub or 0)
    t:SetAllPoints(g)
    t:SetTexture(C.SkinFile("combat\\" .. piece .. "_" .. layer .. ".tga"))
    return t
end

local COMBO_MOST = 7
local function ComboSpot(i, n)
    local e = C.Get("player-combo-" .. math.min(i, 5))
    local a, top, z = C.Get("player-combo-1"), C.Get("player-combo-3"), C.Get("player-combo-5")
    if n <= 5 or not (a and top and z) then return e end
    local dx, dy = (z.x - a.x) / 2, (a.y + z.y) / 2 - top.y
    if dy <= 0 then return e end
    local r = (dx * dx + dy * dy) / (2 * dy)
    local at = math.asin(math.min(1, dx / r)) * (2 * (i - 1) / (n - 1) - 1)
    return { x = (a.x + z.x) / 2 + r * math.sin(at), y = top.y + r * (1 - math.cos(at)), w = top.w, h = top.h, tex = top.tex }
end

local function PlaceGem(g, b, e, size)
    C.Place(g, nil, b, { x = e.x + e.w / 2 - size / 2, y = e.y + e.h / 2 - size / 2, w = size, h = size })
end

local function SpaceCombo(p, max)
    local n = math.max(5, math.min(max, COMBO_MOST))
    if p.comboRoom == n then return end
    p.comboRoom = n
    for i, t in ipairs(p.combo) do
        local e, b = ComboSpot(i, n), t:GetParent()
        C.Place(t, nil, b, e)
        if p.gems then PlaceGem(p.gems[i], b, e, p.gemSize) end
    end
end

local function BuildGems(p, b)
    local A = ns.GetConfig("CombatArt").combo_filled
    local size = A.w * GEM_SIZE / (A.vis[4] - A.vis[2])
    p.gems, p.gemSize = {}, size
    for i, t in ipairs(p.combo) do
        local g = CreateFrame("Frame", nil, b)
        g:SetFrameLevel(b:GetFrameLevel() + 6)
        PlaceGem(g, b, ComboSpot(i, 5), size)
        C.GemShadow(g, size)
        g.empty = GemLayer(g, "combo_empty", "base", "ARTWORK", 0)
        g.full = GemLayer(g, "combo_filled", "base", "ARTWORK", 1)
        g.gem = GemLayer(g, "combo_filled", "gem_white_tintable", "ARTWORK", 2)
        g.glow = GemLayer(g, "combo_filled", "glow", "OVERLAY", 0)
        g.glow:SetBlendMode("ADD")
        g.glow:SetAlpha(0.45)
        t:SetAlpha(0)
        if t.shadow then t.shadow:SetAlpha(0) end
        p.gems[i] = g
    end
end

local CORNER_X, CORNER_Y = 80, 60
local function CornerPlayerShift()
    local pe, fa = C.Get("player-portrait"), C.Get("player-faction")
    if not pe then return 0, 0 end
    local bottom = math.max(pe.y + pe.h, fa and (fa.y + fa.h) or 0)
    return CORNER_X - pe.x, (1080 - CORNER_Y) - bottom
end
local function CornerTargetShift()
    local pe, ne, ta = C.Get("player-portrait"), C.Get("player-name-left"), C.Get("target-aura-1")
    if not pe then return 0, 0 end
    local top = ne and (ne.y - C.AURA_GAP - 2 * (ta and ta.h or 31) - 5) or pe.y
    return (1920 - CORNER_X) - (pe.x + pe.w), CORNER_Y - math.min(top, pe.y)
end
M.CornerPlayerShift, M.CornerTargetShift = CornerPlayerShift, CornerTargetShift

local function CenterName(b, fs, textLayer, nameLayer, side)
    local te, ne = C.Get(textLayer), C.Get(nameLayer)
    if not (fs and te and ne and te.w and te.w > 0) then return end
    fs:ClearAllPoints()
    local edge = side and C.NAME_EDGE or 0
    fs:SetPoint("TOPLEFT", b, "TOPLEFT", te.x + (side == "LEFT" and edge or 0) - (b.canvasX or 0),
        -(ne.y - (b.canvasY or 0) + (ne.font or 12) * 0.1))
    fs:SetWidth(te.w - edge)
    fs:SetJustifyH(side or "CENTER")
end

local function BuildPortrait(b, p)
    local pf = C.Frame(b, "player-portrait")
    pf:SetFrameLevel(b:GetFrameLevel() + 9)
    local fe = C.Get("player-portrait-frame")
    local _, _, _, _, _, ringTex = C.Texture(fe.tex)
    local hole = ringTex and ringTex.hole or { cx = 0.5, cy = 0.53, r = 0.32 }
    local d = hole.r * fe.w * 2
    local he = { x = fe.x + hole.cx * fe.w - d / 2, y = fe.y + hole.cy * fe.h - d / 2, w = d, h = d }
    local mask = pf:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    C.Place(mask, nil, pf, he)
    local bg = pf:CreateTexture(nil, "BACKGROUND", nil, 1)
    if C.ApplyTexture(bg, "fx/portrait_bg") then
        p.portraitTextured = true
        bg:SetVertexColor(0.3, 0.3, 0.3)
    else
        bg:SetColorTexture(0.07, 0.07, 0.07, 1)
    end
    C.Place(bg, nil, pf, he)
    bg:AddMaskTexture(mask)
    p.portraitBg = bg
    local model = CreateFrame("PlayerModel", nil, pf)
    local r = d / 2
    C.Place(model, nil, pf, { x = he.x + r - r * 0.87, y = he.y + r - r * 0.94, w = r * 1.74, h = r * 1.94 })
    model:SetFrameLevel(pf:GetFrameLevel() + 1)
    p.model = model
    local flat = pf:CreateTexture(nil, "BORDER", nil, 1)
    C.Place(flat, nil, pf, he)
    flat:AddMaskTexture(mask)
    flat:Hide()
    p.portrait2D = flat
    local ringLayer = CreateFrame("Frame", nil, pf)
    ringLayer:SetAllPoints(pf)
    ringLayer:SetFrameLevel(pf:GetFrameLevel() + 2)
    ringLayer.canvasX, ringLayer.canvasY = pf.canvasX, pf.canvasY
    local kitInner = ringLayer:CreateTexture(nil, "BACKGROUND", nil, 1)
    if C.InnerShadowOn() and C.ApplyTexture(kitInner, fe.tex .. "_innershadow") then
        C.Place(kitInner, nil, ringLayer, fe)
        kitInner:SetAlpha(C.ShadowAlpha())
    else
        C.ApplyTexture(kitInner, "fx/round_inner_shadow")
        C.Place(kitInner, nil, ringLayer, he)
    end
    local glass = ringLayer:CreateTexture(nil, "BACKGROUND", nil, 2)
    if C.ApplyTexture(glass, "fx/portrait_glass") then
        C.Place(glass, nil, ringLayer, he)
        glass:SetBlendMode("ADD")
        glass:SetAlpha(0.35)
    else
        glass:Hide()
    end
    p.ring = C.Image(ringLayer, "player-portrait-frame", "ARTWORK")
    p.faction = C.Image(ringLayer, "player-faction", "OVERLAY")
    return pf, he, ringLayer
end

M.PortraitClick = function(pf, he, ringLayer)
    local click = CreateFrame("Button", "GonkastUIPlayerPortraitButton", pf, "SecureActionButtonTemplate")
    C.Place(click, nil, pf, he)
    click:SetFrameLevel(ringLayer:GetFrameLevel() + 2)
    click:RegisterForClicks("AnyUp", "AnyDown")
    click:SetAttribute("unit", "player")
    click:SetAttribute("*type2", "togglemenu")
    if _G.CharacterMicroButton then
        click:SetAttribute("*type1", "click")
        click:SetAttribute("*clickbutton1", _G.CharacterMicroButton)
    else
        click:SetAttribute("*type1", "macro")
        click:SetAttribute("*macrotext1", "/run ToggleCharacter('PaperDollFrame')")
    end
    click:SetScript("OnEnter", function(f)
        GameTooltip_SetDefaultAnchor(GameTooltip, f)
        GameTooltip:AddLine(CHARACTER_BUTTON or "Character Info", 1, 0.82, 0)
        GameTooltip:Show()
    end)
    click:SetScript("OnLeave", GameTooltip_Hide)
end

M.Plates = function() return C.Layout() == "plates" end
M.Visual = function(name, parent, unit, box)
    local f = CreateFrame("Frame", name, parent)
    C.Place(f, nil, parent, box)
    f.unit = unit
    return f
end
M.PLATE_K = 0.84
M.KeepText = function(t, k)
    for _, fs in ipairs({ t.name or false, t.health and t.health.text or false, t.power and t.power.text or false }) do
        if fs then C.TextScale(fs, 1 / k) end
    end
end
local function BuildPlayer(self)
    local g = C.Group("PlayerGroup", "BOTTOM")
    local layout = C.Layout()
    local plates = M.Plates()
    local corner = layout == "corners" or plates or C.Like() ~= nil
    local box = Box(corner and { "player-name-right", "player-health-right", "player-power-right", "player-portrait" }
        or { "player-name-left", "player-health-left", "player-power-left",
             "player-health-right", "player-power-right", "player-portrait" })
    local b = (plates and M.Visual or UnitButton)("GonkastUIPlayerFrame", g, "player", box)
    local p = { button = b, split = layout == "split", corner = corner }

    p.healthL = HealthBar(b, "player-health-left")
    p.healthR = HealthBar(b, "player-health-right")
    p.powerL = C.Bar(b, "player-power-left")
    p.powerR = C.Bar(b, "player-power-right")
    p.nameL = C.Text(b, "player-name-left")
    p.nameR = C.Text(b, "player-name-right")
    CenterName(b, p.nameL, "player-health-left-text", "player-name-left", p.split and "LEFT" or nil)
    CenterName(b, p.nameR, "player-health-right-text", "player-name-right", (p.split or plates) and "RIGHT" or nil)
    p.manaColor = (C.Get("player-power-left-fill") or {}).color or { 0.12, 0.2, 0.59 }

    local pf, he, ringLayer = BuildPortrait(b, p)

    if not plates then M.PortraitClick(pf, he, ringLayer) end

    p.combo = {}
    for i = 1, COMBO_MOST do
        local name = "player-combo-" .. i
        if i > 5 then C.Override(name, C.Get("player-combo-5")) end
        local t = C.Image(b, name, "OVERLAY")
        if t then p.combo[i] = t end
    end
    if self.db.profile.comboStyle ~= "classic" and ns.GetConfig("CombatArt") then BuildGems(p, b) end
    if corner then
        for _, r in ipairs({ p.healthL, p.powerL, p.nameL }) do if r then r:Hide() end end
        local dx, dy = CornerPlayerShift()
        if plates then
            M.KeepText({ name = p.nameR, health = p.healthR, power = p.powerR }, M.PLATE_K)
        elseif C.Seat(g, "player") then
            M.KeepText({ name = p.nameR, health = p.healthR, power = p.powerR }, C.SiteScale("player"))
        else
            C.Shift(g, dx, dy, "BOTTOMLEFT")
        end
    end
    self.player = p
end

local function ColorPlayerHealth(p)
    local c = C.ClassFill("player")
    if not c then return end
    for _, bar in ipairs(p.corner and { p.healthR } or p.split and { p.healthL } or { p.healthL, p.healthR }) do
        if bar then C.SetFillColor(bar.bar, c[1], c[2], c[3]) end
    end
end

local function UpdatePlayerHealth(p)
    M.Fall(p)
    local own = p.corner and { p.healthR } or p.split and { p.healthL } or { p.healthL, p.healthR }
    for _, bar in ipairs(own) do
        if bar and M.testHealth then
            bar.bar:SetMinMaxValues(0, 1)
            bar.bar:SetValue(M.testHealth)
            C.Trail(bar.bar, M.testHealth, 1)
            if bar.text then bar.text:SetFormattedText("%d%%", M.testHealth * 100) end
            if bar.bar.extra then API.FakeShield(bar.bar.extra, M.testHealth, M.testShield and 0.15 or 0, M.testShield and 0.25 or 0) end
        elseif bar then
            API.SetHealthBar(bar.bar, "player")
            local fmt = (p.split or p.corner) and "full" or (bar == p.healthL and "value" or "percent")
            if bar.text then API.SetHealthText(bar.text, "player", fmt) end
        end
    end
end

local function UpdatePlayerPower(p)
    local r, g, b = PowerColor("player", p.manaColor)
    for _, bar in ipairs(p.corner and { p.powerR } or p.split and { p.powerL } or { p.powerL, p.powerR }) do
        if bar then
            API.SetPowerBar(bar.bar, "player")
            C.SetFillColor(bar.bar, r, g, b)
            if bar.text then API.SetPowerText(bar.text, "player") end
        end
    end
end

local POP_TIME, POP_SCALE, POP_FLASH, GLOW_TIME, GLOW = 0.28, 1.3, 0.9, 1.4, 0.28
M.PvPOn = function(unit)
    if UnitIsPVP and API.SafeBool(UnitIsPVP, unit) then return true end
    local war = unit == "player" and C_PvP and C_PvP.IsWarModeDesired
    return war and API.SafeBool(war) and true or false
end

local function CombatPulse(p, on)
    if not (p.pulse or on) then return end
    local pulse = p.pulse
    if not pulse then
        local tex = p.faction
        local layer = tex:GetParent()
        local flash = layer:CreateTexture(nil, "OVERLAY", nil, 2)
        flash:SetAllPoints(tex)
        flash:SetTexture(ns.Icons.combat)
        flash:SetBlendMode("ADD")
        flash:SetVertexColor(1, 0.55, 0.40)
        flash:SetAlpha(0)
        local function Alpha(g, from, to, time, smooth)
            local a = g:CreateAnimation("Alpha")
            a:SetFromAlpha(from)
            a:SetToAlpha(to)
            a:SetDuration(time)
            a:SetSmoothing(smooth)
        end
        local pops = {}
        for _, t in ipairs({ tex, flash }) do
            if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
            local g = t:CreateAnimationGroup()
            local s = g:CreateAnimation("Scale")
            s:SetScaleFrom(POP_SCALE, POP_SCALE)
            s:SetScaleTo(1, 1)
            s:SetOrigin("CENTER", 0, 0)
            s:SetDuration(POP_TIME)
            s:SetSmoothing("OUT")
            if t == flash then Alpha(g, POP_FLASH, 0, POP_TIME, "OUT") end
            pops[#pops + 1] = g
        end
        local glow = flash:CreateAnimationGroup()
        glow:SetLooping("BOUNCE")
        Alpha(glow, 0, GLOW, GLOW_TIME, "IN_OUT")
        pulse = { flash = flash, pops = pops, glow = glow }
        pops[#pops]:SetScript("OnFinished", function() if pulse.on then glow:Play() end end)
        p.pulse = pulse
        layer:HookScript("OnShow", function()
            if not pulse.on then return end
            for _, g in ipairs(pops) do g:Stop() end
            glow:Stop()
            glow:Play()
        end)
    end
    if pulse.on == on then return end
    pulse.on = on
    pulse.flash:SetShown(on)
    pulse.glow:Stop()
    for _, g in ipairs(pulse.pops) do
        g:Stop()
        if on then g:Play() end
    end
end

local function StatusEmblem(tex, name)
    local e = C.Get("player-faction")
    if not (e and C.Emblem(tex, name, C.BadgeBox(e))) then return false end
    tex.round = tex.round or C.IconShadow(tex:GetParent(), tex)
    if tex.round then tex.round:Show() end
    return true
end

local function UpdateFactionBadge(p, inCombat, unit)
    if not (p and p.faction) then return end
    if p.faction.round then p.faction.round:Hide() end
    unit = unit or "player"
    if inCombat == nil then inCombat = API.SafeBool(UnitAffectingCombat, unit) and true or false end
    local key
    local resting = unit == "player" and not inCombat and IsResting and API.SafeBool(IsResting)
    if inCombat and StatusEmblem(p.faction, "combat") then
        key = true
    elseif resting and StatusEmblem(p.faction, "resting") then
        key = true
    else
        local ok, faction = pcall(UnitFactionGroup, unit)
        if not (ok and API.IsSafeString(faction)) then faction = nil end
        key = faction == "Alliance" and "alliance" or faction == "Horde" and "horde"
        if key then StatusEmblem(p.faction, M.PvPOn(unit) and key .. "_pvp" or key) end
    end
    p.faction:SetShown(key and true or false)
    CombatPulse(p, inCombat and true or false)
    if p.faction.shadow then p.faction.shadow:Hide() end
    C.FadeWithShadow(p.faction, p.faction:GetAlpha())
end

local function InGroupContent()
    local ok, inInst, kind = pcall(IsInInstance)
    return ok and inInst and (kind == "party" or kind == "raid" or kind == "scenario") or false
end

local PaintPortrait

local function UpdatePortrait(p, targetOnly)
    if not (p and p.model) then return end
    local unit = (UnitExists("target") and not InGroupContent() and not p.corner) and "target" or "player"
    if targetOnly and unit == "player" and p.portraitUnit == "player" then return end
    PaintPortrait(p, unit)
end

local function HookModelShow(p)
    local m = p.model
    if m.__gonkShowHook then return end
    m.__gonkShowHook = true
    m:HookScript("OnShow", function()
        if p.portraitUnit then
            local u = p.portraitUnit
            C_Timer.After(0, function() if m:IsVisible() then PaintPortrait(p, u) end end)
        end
    end)
end

local function AimFace(p)
    local m = p.model
    if not m.__gonkFace then return end
    local set = M.db.profile
    m:SetPortraitZoom(1)
    m:SetCamDistanceScale(set.portraitZoom or 1.2)
    m:SetPosition(0, 0, set.portraitY or 0)
end

local function HookModelLoaded(p)
    local m = p.model
    if m.__gonkLoadHook then return end
    m.__gonkLoadHook = true
    local function Again() pcall(AimFace, p) end
    pcall(m.HookScript, m, "OnModelLoaded", function()
        Again()
        C_Timer.After(0, Again)
    end)
end

M.AimPortraits = function()
    for _, p in pairs({ M.player, M.target, M.cornerTarget }) do
        if type(p) == "table" and p.model then pcall(AimFace, p) end
    end
end

local function InSight()
    local ok, v = pcall(UnitIsVisible, "target")
    return not ok or API.IsSecret(v) or v and true or false
end

local function Loaded(m)
    local ok, id = pcall(m.GetModelFileID, m)
    return not ok or API.IsSecret(id) or API.IsSafeNumber(id) and id > 0
end

PaintPortrait = function(p, unit, again)
    local m = p.model
    if unit == "target" and not UnitExists("target") then
        if p.corner then return end
        unit = "player"
    end
    if unit == "target" then
        p.sight = InSight()
        if not p.sight and not p.corner then
            if p.portraitUnit == "player" and m.__gonkFace then return end
            unit = "player"
        end
    end
    HookModelShow(p)
    HookModelLoaded(p)
    if not again then
        local ask = (p.asked or 0) + 1
        p.asked = ask
        if unit == "target" then
            local function Missing()
                return p.asked == ask and p.portraitUnit == "target" and m:IsVisible() and UnitExists("target") and not Loaded(m)
            end
            C_Timer.After(0.05, function()
                if Missing() then PaintPortrait(p, "target", true) end
            end)
            C_Timer.After(0.6, function()
                if not (p.portrait2D and Missing()) then return end
                m.__gonkFlat = true
                m:Hide()
                p.portrait2D:Show()
                pcall(SetPortraitTexture, p.portrait2D, "target", true)
            end)
        end
    end
    m:ClearModel()
    local flat = p.portrait2D
    local creature = unit == "target" and p.sight and API.SafeBool(UnitCanAttack, "player", "target")
        and not API.SafeBool(UnitIsPlayer, "target")
    local use2D = flat and unit ~= "player" and (creature or InGroupContent())
    m.__gonkFlat = use2D and true or nil
    if flat then
        flat:SetShown(use2D and true or false)
        m:SetShown(not use2D)
        if use2D then
            pcall(SetPortraitTexture, flat, unit, true)
        end
    end
    if use2D then
    elseif unit == "target" and not p.sight then
        pcall(m.SetModel, m, "Interface\\Buttons\\talktomequestionmark.m2")
        m.__gonkFace = false
        m:SetPortraitZoom(0)
        m:SetCamDistanceScale(2.5)
        m:SetPosition(0, 0, 0)
    else
        m.__gonkFace = true
        m:SetUnit(unit)
        AimFace(p)
    end
    p.portraitUnit = unit
    if p.portraitBg then
        local ok, _, cls = pcall(UnitClass, unit)
        local c = ok and API.IsSafeString(cls) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
        if not c and p.reactionColor then
            local rc = p.reactionColor
            c = { r = rc[1], g = rc[2], b = rc[3] }
        end
        if p.portraitTextured then
            if c then p.portraitBg:SetVertexColor(c.r, c.g, c.b) else p.portraitBg:SetVertexColor(0.3, 0.3, 0.3) end
        elseif c then
            p.portraitBg:SetColorTexture(1, 1, 1, 1)
            p.portraitBg:SetGradient("VERTICAL", CreateColor(c.r * 0.22, c.g * 0.22, c.b * 0.22, 1),
                CreateColor(c.r * 0.62, c.g * 0.62, c.b * 0.62, 1))
        else
            local dark = CreateColor(0.07, 0.07, 0.07, 1)
            p.portraitBg:SetGradient("VERTICAL", dark, dark)
        end
    end
end

local function SetLevelClass(fs, unit)
    local okL, level = pcall(UnitLevel, unit)
    local okC, className = pcall(UnitClass, unit)
    if not (okL and API.IsSafeNumber(level)) then level = "" end
    if not (okC and type(className) == "string") then className = "" end
    local text = "Level |cffffd15c" .. tostring(level) .. "|r"
    if className ~= "" then text = text .. " · " .. className end
    pcall(fs.SetText, fs, text)
end

local function UpdatePlayerInfo(p)
    ColorPlayerHealth(p)
    if p.corner then
        if p.nameR then SetNameLevel(p.nameR, "player") end
    elseif p.split then
        if p.nameL then SetNameLevel(p.nameL, "player") end
    else
        if p.nameL then
            local okN, name = pcall(UnitName, "player")
            if okN then pcall(p.nameL.SetText, p.nameL, name) end
        end
        if p.nameR then SetLevelClass(p.nameR, "player") end
    end
    UpdatePortrait(p)
    UpdateFactionBadge(p)
end

local function ClassPowerType()
    local _, class = UnitClass("player")
    local name = CLASS_POWER[class]
    local ptype = name and Enum.PowerType and Enum.PowerType[name]
    if not ptype then return end
    if class == "DRUID" then
        local ok, cur = pcall(UnitPowerType, "player")
        if not (ok and cur == Enum.PowerType.Energy) then return end
    end
    if ns.IsRetailContent and GetSpecialization then
        local spec = GetSpecialization()
        if class == "MONK" and spec ~= 3 then return end
        if class == "MAGE" and spec ~= 1 then return end
    end
    return ptype
end

local function ComboCount()
    if M.testCombo then return M.testCombo, 5 end
    local ptype = ClassPowerType()
    if not ptype then return 0, 0 end
    local okC, c = pcall(UnitPower, "player", ptype)
    local okM, m = pcall(UnitPowerMax, "player", ptype)
    return (okC and API.IsSafeNumber(c)) and c or 0, (okM and API.IsSafeNumber(m)) and m or 0
end

local function PopCombo(p, cur, max)
    local was = p.comboWas
    p.comboWas = cur
    if not was or cur <= was or not API.Juice() then return end
    local all = cur == max and max > 1
    for i = all and 1 or was + 1, cur do
        local new, delay = i > was, all and i * 0.03 or 0
        local r = p.gems and p.gems[i] or p.combo[i]
        if r then
            C.Pop(r, new and 1.55 or 1.22, new and 0.28 or 0.22, delay)
            if r.glow then C.Flare(r.glow, 0.45, all and 0.6 or 0.4, delay) end
        end
    end
end

local function UpdateCombo(p)
    if p.gems then
        local cur, max = ComboCount()
        if p.down then cur, max = 0, 0 end
        SpaceCombo(p, max)
        local _, class = UnitClass("player")
        local col = GEM_COLOR[CLASS_POWER[class] or ""] or GEM_COLOR.ComboPoints
        for i, g in ipairs(p.gems) do
            g:SetShown(i <= max)
            local on = i <= cur
            g.empty:SetShown(not on)
            g.full:SetShown(on)
            g.gem:SetShown(on)
            g.glow:SetShown(on)
            g.gem:SetVertexColor(col[1], col[2], col[3])
            g.glow:SetVertexColor(col[1], col[2], col[3])
        end
        PopCombo(p, cur, max)
        return
    end
    local cur, max = ComboCount()
    if p.down then cur, max = 0, 0 end
    SpaceCombo(p, max)
    for i, t in ipairs(p.combo) do
        local shown = i <= max
        t:SetShown(shown)
        if t.shadow then t.shadow:SetShown(shown) end
        if shown then
            local on = i <= cur
            t:SetAlpha(on and 1 or 0.4)
            t:SetDesaturated(not on)
        end
    end
    PopCombo(p, cur, max)
end

M.Down = function()
    local test, edit = ns:GetModule("TestMode", true), ns:GetModule("EditMode", true)
    if M.testHealth or test and test.scene or edit and edit.active then return false end
    if UnitIsFeignDeath and API.SafeBool(UnitIsFeignDeath, "player") then return false end
    return API.SafeBool(UnitIsDeadOrGhost, "player") or false
end
M.Fall = function(p)
    local down = M.Down()
    if (p.down or false) == down then return end
    p.down = down
    for _, side in ipairs(p.corner and { "R" } or p.split and { "L" } or { "L", "R" }) do
        for _, bar in ipairs({ p["health" .. side] or false, p["power" .. side] or false }) do
            if bar then bar:SetAlpha(down and 0 or 1) end
        end
        if p["name" .. side] then p["name" .. side]:SetShown(not down) end
    end
    UpdateCombo(p)
end

local function ScaleAround(group, box, k)
    if not k or k == 1 then return end
    C.Recast(group, function(g)
    local point, rel, relPoint, ox, oy = g:GetPoint(1)
    if not point then return end
    local px, py = box.x + box.w / 2, -(box.y + box.h / 2)
    g:SetScale(k)
    g:ClearAllPoints()
    g:SetPoint(point, rel, relPoint, (ox + px) / k - px, (oy + py) / k - py)
    end)
end

local ERRORS_GAP, ALERT_TEXT, LIKE_ERRORS = 10, 0.8, { modern = 176, legacy = 272 }

local alertBases, alertK
local function SizeAlerts()
    local k = M.db.profile.smallAlerts == false and 1 or ALERT_TEXT
    for f, base in pairs(alertBases or {}) do f:SetScale(base * alertK * k) end
end

M.SetSmallAlerts = function(self, on)
    self.db.profile.smallAlerts = on and true or false
    SizeAlerts()
end

local function MoveErrors()
    local ef = _G.UIErrorsFrame
    if not ef or ef.__gonkAnchor then return end
    local tc = C.Get("target-cast")
    local y = tc and (tc.y + tc.h + ERRORS_GAP) or 240
    local bar = C.TopDrop() == 0 and not C.Like() and C.Get("target-boss-health")
    y = LIKE_ERRORS[C.Layout()] or y
    if bar then
        local up = bar.y + bar.h + ERRORS_GAP
        C.Rebase("errors", 0, up - y)
        y = up
    end
    local g = C.Group("ErrorsGroup", "TOP")
    local a = CreateFrame("Frame", nil, g)
    a:SetSize(1, 1)
    a:SetPoint("TOPLEFT", g, "TOPLEFT", 960, -y)
    ef.__gonkAnchor = a
    local function Place()
        ef.__gonkPlacing = true
        ef:ClearAllPoints()
        ef:SetPoint("TOP", a, "TOP", 0, 0)
        ef.__gonkPlacing = nil
    end
    Place()
    hooksecurefunc(ef, "SetPoint", function(f)
        if not f.__gonkPlacing then Place() end
    end)
    local own = {}
    for _, name in ipairs({ "UIErrorsFrame", "RaidWarningFrame", "RaidBossEmoteFrame" }) do
        local f = _G[name]
        if f and f.SetScale then own[f] = f:GetScale() end
    end
    alertBases = own
    C.OnPieceSize("errors", function(k)
        alertK = k
        SizeAlerts()
    end)
end

M.ClassLayer = function(b)
    local top = CreateFrame("Frame", nil, b)
    top:SetAllPoints(b)
    top:SetFrameLevel(b:GetFrameLevel() + 12)
    top.canvasX, top.canvasY = b.canvasX, b.canvasY
    local tex = top:CreateTexture(nil, "OVERLAY")
    tex:Hide()
    return tex
end

local TAG, TAG_LIFT, TAG_LEVEL = 28, 1, 15
M.NameTag = function(t, fs, cls)
    local name, tag = C.CLASS_EMBLEM[cls or ""], t.tag
    if not (fs and name) then
        if tag then tag:Hide() end
        return
    end
    if not tag then
        tag = M.ClassLayer(t.button or fs:GetParent())
        tag:SetSize(TAG, TAG)
        tag:GetParent():SetFrameLevel(tag:GetParent():GetParent():GetFrameLevel() + TAG_LEVEL)
        t.tag, tag.seen = tag, {}
    end
    local function Follow(_, a) if tag.name == fs then tag:SetAlpha(API.IsSafeNumber(a) and a <= 0 and 0 or 1) end end
    if not tag.seen[fs] then
        tag.seen[fs] = true
        hooksecurefunc(fs, "SetAlpha", Follow)
    end
    tag.name = fs
    Follow(fs, fs:GetAlpha())
    local point, to, side, x = C.NameLeft(fs)
    if fs:GetJustifyH() == "RIGHT" and side == "LEFT" then point, side, x = "LEFT", "RIGHT", -x end
    tag:SetTexture(ns.Icons[name])
    tag:ClearAllPoints()
    tag:SetPoint(point, to, side, x, TAG_LIFT)
    tag:Show()
end

local function MakeTargetMark(b, x, y, size)
    local tex = M.ClassLayer(b)
    C.Place(tex, nil, nil, { x = x - size / 2, y = y - size / 2, w = size, h = size })
    tex:SetTexture(C.RAID_ICONS)
    return tex
end

local function UpdateTargetMark(t)
    if not (t and t.mark) then return end
    local shown = UnitExists("target") and C.PaintRaidMark(t.mark, "target") or false
    if not shown then t.mark:Hide() end
    if t.faction then
        C.FadeWithShadow(t.faction, shown and 0 or 1)
    end
end

local function BuildSplitTarget(self)
    local p = self.player
    local box = Box({ "player-name-right", "player-health-right", "player-power-right" })
    local b = UnitButton("GonkastUITargetFrame", p.button:GetParent(), "target", box)
    b:SetFrameLevel(p.button:GetFrameLevel() + 4)
    local t = { button = b, split = true }
    t.normal = { health = p.healthR, name = p.nameR }
    t.health, t.name, t.power = p.healthR, p.nameR, p.powerR
    t.manaColor = p.manaColor
    t.hostile = C.Tint("target-health-fill") or { 0.53, 0.13, 0.1 }
    t.friendly = C.Tint("player-health-left-fill") or { 0.27, 0.46, 0.16 }
    local hr = C.Get("player-health-right-frame")
    if hr then t.mark = MakeTargetMark(b, hr.x + hr.w + 18, hr.y + hr.h / 2, 30) end
    self.target = t
    MoveErrors()
end

local function ShowSplitSide(t, shown)
    for _, bar in ipairs({ t.health, t.power }) do
        if bar then bar:SetShown(shown) end
    end
    if t.name then t.name:SetShown(shown) end
    if not shown and t.mark then t.mark:Hide() end
end

local function ClearSplitTarget(t)
    ShowSplitSide(t, false)
    if t.name then t.name:SetText("") end
    M.NameTag(t)
end

local function UpdateTargetPower(t)
    if not (t and t.power) or not UnitExists("target") then return end
    local r, g, b = PowerColor("target", t.manaColor)
    API.SetPowerBar(t.power.bar, "target")
    C.SetFillColor(t.power.bar, r, g, b)
    if t.power.text then API.SetPowerText(t.power.text, "target") end
end

local function BuildCornerTarget(self)
    local g = C.Group("CornerTargetGroup", "TOPRIGHT")
    local box = Box({ "player-name-left", "player-health-left", "player-power-left", "player-portrait" })
    local plates = M.Plates()
    local b = (plates and M.Visual or UnitButton)("GonkastUITargetFrame", g, "target", box)
    if plates then b:Hide() else RegisterUnitWatch(b) end
    local t = { button = b, corner = true, plates = plates }
    t.health = HealthBar(b, "player-health-left")
    t.power = C.Bar(b, "player-power-left")
    t.name = C.Text(b, "player-name-left")
    CenterName(b, t.name, "player-health-left-text", "player-name-left", plates and "LEFT" or nil)
    t.normal = { health = t.health, name = t.name }
    t.manaColor = (C.Get("player-power-left-fill") or {}).color or { 0.12, 0.2, 0.59 }
    t.hostile = C.Tint("target-health-fill") or { 0.53, 0.13, 0.1 }
    t.friendly = C.Tint("player-health-left-fill") or { 0.27, 0.46, 0.16 }
    BuildPortrait(b, t)
    if not plates then
        local pf = C.Get("player-faction")
        t.mark = MakeTargetMark(b, pf and (pf.x + pf.w / 2) or 960, pf and (pf.y + pf.h / 2) or 904.5, 38)
    end
    local dx, dy = CornerTargetShift()
    if plates then M.KeepText(t, M.PLATE_K)
    elseif C.Seat(g, "target") then M.KeepText(t, C.SiteScale("target"))
    else C.Shift(g, dx, dy, "TOPRIGHT") end
    self.target = t
    MoveErrors()
end

local function BuildTarget(self)
    if C.Layout() == "split" then return BuildSplitTarget(self) end
    if C.Layout() == "corners" or M.Plates() or C.Like() then return BuildCornerTarget(self) end
    local g = C.Group("TargetGroup", "TOP")
    local box = Box({ "target-name", "target-health", "target-boss-name", "target-boss-health" })
    ScaleAround(g, box, tonumber(self.db.profile.targetScale))
    local b = UnitButton("GonkastUITargetFrame", g, "target", box)
    RegisterUnitWatch(b)
    local t = { button = b }
    t.normal = { health = HealthBar(b, "target-health"), name = C.Text(b, "target-name") }
    if C.Get("target-boss-health") then
        t.boss = { health = HealthBar(b, "target-boss-health"), name = C.Text(b, "target-boss-name") }
        t.boss.health:Hide(); if t.boss.name then t.boss.name:Hide() end
    end
    t.health, t.name = t.normal.health, t.normal.name
    t.class = M.ClassLayer(b)
    local th, tn = C.Get("target-health-frame"), C.Get("target-name")
    if th then t.mark = MakeTargetMark(b, th.x + th.w / 2, (tn and tn.y or (th.y - 20)) - 16, 26) end
    t.hostile = C.Tint("target-health-fill") or { 0.53, 0.13, 0.1 }
    t.friendly = C.Tint("player-health-left-fill") or { 0.27, 0.46, 0.16 }
    self.target = t
    MoveErrors()
end

local function TargetIsBoss()
    for i = 1, 5 do
        if API.SafeBool(UnitIsUnit, "target", "boss" .. i) then return true end
    end
    local ok, cls = pcall(UnitClassification, "target")
    return ok and API.IsSafeString(cls) and cls == "worldboss" or false
end

local function UpdateTargetBadge(t)
    if not (t and t.faction) then return end
    if not t.plates then return UpdateFactionBadge(t, nil, "target") end
    if API.SafeBool(UnitIsPlayer, "target") then return UpdateFactionBadge(t, false, "target") end
    local ok, cls = pcall(UnitClassification, "target")
    cls = API.UnitIsBoss("target") and "worldboss" or ok and API.IsSafeString(cls) and cls or nil
    local e, names = C.Get("player-faction"), ns:GetModule("NamePlates", true)
    if t.faction.round then t.faction.round:Hide() end
    if e and names and names.TargetQuest and names:TargetQuest() then
        StatusEmblem(t.faction, "quest")
        t.faction:Show()
    else
        C.ClassEmblem(t.faction, cls, e and C.BadgeBox(e))
    end
    if t.faction.shadow then t.faction.shadow:Hide() end
end

M.RefreshTargetBadge = function(self)
    if self.target and self.target.plates and UnitExists("target") then UpdateTargetBadge(self.target) end
end

local function SetTargetMode(t, boss)
    local set = (boss and t.boss) or t.normal
    if t.health == set.health then return end
    local old = (set == t.boss) and t.normal or t.boss
    old.health:Hide(); if old.name then old.name:Hide() end
    set.health:Show(); if set.name then set.name:Show() end
    t.health, t.name = set.health, set.name
end

local function UpdateTargetHealth(t)
    if not UnitExists("target") then return end
    API.SetHealthBar(t.health.bar, "target")
    if t.health.text then API.SetHealthText(t.health.text, "target", "full") end
end

M.PaintClass = function(t, cls, wide)
    local be = wide and C.Get("target-boss-health")
    if not be then
        if t.class then t.class:Hide() end
        return
    end
    local k = 48
    C.ClassEmblem(t.class, cls, { x = be.x + (be.w - k) / 2, y = be.y + be.h * 0.97 - k / 2, w = k, h = k })
end

local function TargetClass(t, boss)
    if t.plates or boss or API.SafeBool(UnitIsPlayer, "target") then return end
    if API.UnitIsBoss("target") then return "worldboss" end
    local ok, cls = pcall(UnitClassification, "target")
    return ok and API.IsSafeString(cls) and cls or nil
end

local function ClassFoes()
    local np = ns:GetModule("NamePlates", true)
    return np and np:IsEnabled() and np.ClassFoes and np.ClassFoes() or false
end

local function UpdateTargetInfo(t, sameFace)
    if not UnitExists("target") then
        if t and t.split then ClearSplitTarget(t) end
        UpdateTargetMark(t)
        return
    end
    if t.split then ShowSplitSide(t, true) end
    UpdateTargetMark(t)
    local isBoss = t.boss and TargetIsBoss()
    SetTargetMode(t, isBoss)
    local fs = t.name
    local okN, name = pcall(UnitName, "target")
    local okL, level = pcall(UnitLevel, "target")
    if okL and API.IsSafeNumber(level) and level < 0 then level = "??" end
    local done = false
    if okN and okL then
        if UnitExists("targettarget") and not t.split and (t.plates or not t.corner) then
            local okT, tot = pcall(UnitName, "targettarget")
            if okT then done = pcall(fs.SetFormattedText, fs, "|cff%s%s|r %s  » |cff9fd88a%s|r", LevelHex(level), level, name, tot) end
        end
        if not done then done = pcall(fs.SetFormattedText, fs, "|cff%s%s|r %s", LevelHex(level), level, name) end
    end
    if not done and okN then pcall(fs.SetFormattedText, fs, "%s", name) end
    M.NameTag(t, fs, TargetClass(t, isBoss))

    local c = t.hostile
    if API.SafeBool(UnitIsPlayer, "target") and not API.SafeBool(UnitCanAttack, "player", "target") then
        c = C.ClassFill("target") or t.friendly
    elseif t.plates and API.SafeBool(UnitIsPlayer, "target") and ClassFoes() then
        c = C.ClassFill("target") or t.hostile
    elseif not API.SafeBool(UnitCanAttack, "player", "target") then
        local okR, reaction = pcall(UnitReaction, "target", "player")
        if okR and API.IsSafeNumber(reaction) then
            c = reaction >= 5 and t.friendly or reaction == 4 and { 0.55, 0.47, 0.14 } or t.hostile
        end
    end
    t.fill = c
    M.TintTarget(t.tint)
    if t.corner and t.model then
        t.reactionColor = c
        if not sameFace then PaintPortrait(t, "target") end
        UpdateTargetBadge(t)
    end

    if t.class then M.PaintClass(t, "worldboss", isBoss) end
    UpdateTargetHealth(t)
    UpdateTargetPower(t)
end

M.RefreshTargetColor = function()
    if M.target then UpdateTargetInfo(M.target, true) end
end

M.TintTarget = function(tint)
    local t = M.target
    if not t then return end
    if t.plates then t.tint = tint end
    local c = t.tint or t.fill
    if c then C.SetFillColor(t.health.bar, c[1], c[2], c[3]) end
end

local SMALL = {
    { key = "focus", unit = "focus", group = "TOP", name = "GonkastUIFocusFrame" },
    { key = "tot", unit = "targettarget", group = "TOP", name = "GonkastUIToTFrame" },
    { key = "pet", unit = "pet", group = "BOTTOM", name = "GonkastUIPetFrame" },
}

local function ReactionFill(unit, t)
    local c = t.hostile
    if API.SafeBool(UnitIsPlayer, unit) and not API.SafeBool(UnitCanAttack, "player", unit) then
        c = C.ClassFill(unit) or t.friendly
    elseif not API.SafeBool(UnitCanAttack, "player", unit) then
        local okR, reaction = pcall(UnitReaction, unit, "player")
        if okR and API.IsSafeNumber(reaction) then
            c = reaction >= 5 and t.friendly or reaction == 4 and { 0.55, 0.47, 0.14 } or t.hostile
        end
    end
    return c
end

local function AddSelect(u, layer)
    local h, fe = u.health, C.Get(layer .. "-frame")
    if h and h.frameTex and fe and fe.tex then u.select = C.Select(h, h.frameTex, fe.tex) end
end

local function UpdateSelect(u)
    if not u.select then return end
    u.select:SetShown(API.SafeBool(UnitIsUnit, u.unit, "target") and true or false)
end

local function UpdateSmall(s)
    local unit = s.unit
    UpdateSelect(s)
    if not UnitExists(unit) then return end
    API.SetHealthBar(s.health.bar, unit)
    if s.health.text then API.SetHealthText(s.health.text, unit, "percent") end
    local okN, name = pcall(UnitName, unit)
    if s.key == "focus" then
        local okL, level = pcall(UnitLevel, unit)
        local hex = "ffd15c"
        if okL and API.IsSafeNumber(level) then
            if level < 0 then level, hex = "??", "ff2020"
            elseif GetCreatureDifficultyColor then
                local d = GetCreatureDifficultyColor(level)
                if d then hex = ("%02x%02x%02x"):format(d.r * 255, d.g * 255, d.b * 255) end
            end
        end
        if not (okN and okL and pcall(s.name.SetFormattedText, s.name, "%s  |cff%s%s|r", name, hex, level)) and okN then
            pcall(s.name.SetText, s.name, name)
        end
    elseif okN and s.name then
        pcall(s.name.SetText, s.name, name)
    end
    local c = s.key == "pet" and s.friendly or ReactionFill(unit, s)
    C.SetFillColor(s.health.bar, c[1], c[2], c[3])
    if s.key == "tot" and s.name then
        if API.SafeBool(UnitIsUnit, unit, "player") then
            s.name:SetTextColor(0.62, 0.85, 0.54)
        elseif API.SafeBool(UnitIsPlayer, unit) then
            if not C.PaintClass(s.name, unit) then C.Paint(s.name, "text") end
        else
            C.Paint(s.name, "text")
        end
    end
end

local FOCUS_BELOW = 73
local focusPending
M.PlaceFocus = function(self, first)
    local g = self.focusGroup
    local fh, hl, hr = C.Get("focus-health"), C.Get("player-health-left"), C.Get("player-health-right")
    if not (g and fh and hl and hr) then return end
    if InCombatLockdown() then focusPending = true return end
    focusPending = nil
    local x, y = hl.x - 12 - fh.w, hl.y + (hl.h - fh.h) / 2
    local chat = ns:GetModule("Chat", true)
    local right, top, bottom
    if chat and chat.Reach and not C.Moved("focus") then right, top, bottom = chat:Reach() end
    local left = C.Root():GetWidth() / 2 + x - 960
    local below = right and right > left - 4 and top > 1080 - y - fh.h and bottom < 1080 - y + 20 or false
    if below then x, y = hr.x + hr.w + 12, y + FOCUS_BELOW end
    if not first and below == self.focusBelow then return end
    self.focusBelow = below
    C.Shift(g, x - fh.x, y - fh.y, "BOTTOM")
end

M.PetMood = function(parent, x, y, w, level)
    if not (ns.IsForever and C_PetInfo and C_PetInfo.GetPetHappiness and PetHappinessIndicatorMixin) then return end
    local made, f = pcall(CreateFrame, "Frame", nil, parent, "PetFrameHappinessTemplate")
    local face = made and f and f.Texture
    if not face then return end
    local _, _, _, _, _, info = C.Texture("skin/hex_frame")
    local r = info and info.rect or { x = 0.1653, y = 0.1657, w = 0.6694, h = 0.6661 }
    local h = w * 87 / 76
    f:SetSize(w, h)
    f:ClearAllPoints()
    f:SetPoint("CENTER", parent, "TOPLEFT", x - (parent.canvasX or 0), -(y - (parent.canvasY or 0)))
    f:SetFrameLevel(level)
    if f.SetMouseClickEnabled then f:SetMouseClickEnabled(false) end
    local mask = f:CreateMaskTexture()
    mask:SetTexture(C.SkinFile("hexagon"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize(r.w * w + 2, r.h * h + 2)
    mask:SetPoint("CENTER", f, "CENTER", 0, 0)
    face:ClearAllPoints()
    face:SetPoint("CENTER", f, "CENTER", 0, 0)
    face:SetSize(r.w * w * 1.59, r.h * h * 1.59)
    face:AddMaskTexture(mask)
    local frame = f:CreateTexture(nil, "ARTWORK")
    C.ApplyTexture(frame, "skin/hex_frame")
    frame:SetAllPoints(f)
    C.Shadow(f, frame, "skin/hex_frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:HookScript("OnEvent", function(s, event)
        if event == "PLAYER_ENTERING_WORLD" then pcall(s.UpdateHappiness, s) end
    end)
    f:Hide()
    pcall(f.UpdateHappiness, f)
    return f
end

M.BOSS_SIDE = 24
local function BuildSmall(self, d)
    local names = { d.key == "pet" and "pet-health" or d.key .. "-health", d.key .. "-name" }
    if not C.Get(names[1]) then return end
    if (d.key == "tot" or d.key == "pet") and M.Plates() then return end
    local g = C.Group(d.key:gsub("^%l", string.upper) .. "Group", d.group)
    if C.Seat(g, d.key) then
        g.seated = true
    elseif d.key == "pet" and C.BarMode() == "stacked" then
        local ph, a1, a8 = C.Get("pet-health"), C.Get("action-1"), C.Get("action-8")
        if ph and a1 and a8 then
            local right = (a1.x + a8.x + a8.w) / 2 - ((12 - 1) * 50 + 42) / 2 - 14
            C.Shift(g, right - ph.w - ph.x, a1.y - 2 - ph.y)
        end
    end
    if d.key == "focus" and C.Layout() == "split" then
        self.focusGroup = g
        self:PlaceFocus(true)
    end
    if d.key == "focus" and C.Layout() == "corners" then
        local fh, hr = C.Get("focus-health"), C.Get("player-health-right")
        if fh and hr then
            local dx, dy = CornerPlayerShift()
            C.Shift(g, hr.x + hr.w + dx + 12 - fh.x, hr.y + dy + (hr.h - fh.h) / 2 - fh.y, "BOTTOMLEFT")
        end
    end
    if d.key ~= "pet" and (M.Plates() or C.Layout() == "classic") then
        local h, be = C.Get(names[1]), C.Get("target-boss-health")
        if be then C.Shift(g, (d.key == "tot" and be.x + be.w + M.BOSS_SIDE or be.x - M.BOSS_SIDE - h.w) - h.x, 0) end
    end
    if d.key == "tot" and C.Layout() == "corners" then
        local th, hl = C.Get("tot-health"), C.Get("player-health-left")
        if th and hl then
            local dx, dy = CornerTargetShift()
            C.Shift(g, hl.x + dx - 12 - th.w - th.x, hl.y + dy + (hl.h - th.h) / 2 - th.y, "TOPRIGHT")
        end
    end
    if d.key == "tot" and C.Layout() == "split" then
        local th, hr = C.Get("tot-health"), C.Get("player-health-right")
        if th and hr then
            C.Shift(g, hr.x + hr.w + 12 - th.x, hr.y + (hr.h - th.h) / 2 - th.y, "BOTTOM")
        end
    end
    g:SetFrameLevel(40)
    local box = Box(names)
    local b = UnitButton(d.name, g, d.unit, box)
    RegisterUnitWatch(b)
    local s = { key = d.key, unit = d.unit, button = b }
    s.health = HealthBar(b, names[1])
    AddSelect(s, names[1])
    local layer = s.health.textLayer
    if not layer then
        layer = CreateFrame("Frame", nil, s.health)
        layer:SetAllPoints(s.health)
        layer:SetFrameLevel(s.health:GetFrameLevel() + 6)
        layer.canvasX, layer.canvasY = s.health.canvasX, s.health.canvasY
    end
    s.name = C.Text(d.key == "pet" and layer or b, names[2])
    s.hostile = C.Tint("target-health-fill") or { 0.53, 0.13, 0.1 }
    s.friendly = C.Tint("player-health-left-fill") or { 0.27, 0.46, 0.16 }
    if d.unit == "targettarget" then
        b:HookScript("OnUpdate", function(_, el)
            s.acc = (s.acc or 0) + el
            if s.acc < 0.2 then return end
            s.acc = 0
            UpdateSmall(s)
        end)
    end
    if d.key == "pet" then
        local ph = C.Get(names[1])
        s.mood = M.PetMood(b, ph.x - 6, ph.y + ph.h / 2, 46, layer:GetFrameLevel() + 2)
    end
    b:HookScript("OnShow", function() UpdateSmall(s) end)
    self.small = self.small or {}
    self.small[d.key] = s
    return s
end

local function UpdateAllSmall(self)
    for _, s in pairs(self.small or {}) do UpdateSmall(s) end
end

local ROLE_SEAL = { TANK = "icon/role_tank", HEALER = "icon/role_healer", DAMAGER = "icon/role_dps" }
local OUT_OF_RANGE = 0.5
local ROLE_UP, LEAD_X, LEAD_Y = 5, 23, 11

local function BuildPartyPower(u, pre, shape)
    local pe, bar = C.Get(pre .. "-power"), u.health.bar
    if not (pe and bar) then return end
    local clip = CreateFrame("Frame", nil, u.health)
    clip:SetFrameLevel(bar:GetFrameLevel() + 1)
    clip:SetClipsChildren(true)
    clip:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT")
    clip:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
    clip:SetHeight(pe.h)
    if bar.cut then
        bar.cut:ClearAllPoints()
        bar.cut:SetPoint("TOPLEFT", bar, "TOPLEFT")
        bar.cut:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, pe.h)
    end
    local path = shape and "Interface\\Buttons\\WHITE8X8" or C.SkinFile("fx\\party_power")
    local pb = CreateFrame("StatusBar", nil, clip)
    pb:SetAllPoints(bar)
    pb:SetStatusBarTexture(path)
    pb:SetMinMaxValues(0, 1)
    pb:SetValue(1)
    local bg = pb:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetAllPoints(pb)
    bg:SetTexture(path)
    bg:SetVertexColor(0.06, 0.055, 0.05)
    local line = pb:CreateTexture(nil, "OVERLAY")
    line:SetColorTexture(0, 0, 0, 0.9)
    line:SetHeight(1)
    local inset = shape and 0 or 9
    line:SetPoint("TOPLEFT", clip, "TOPLEFT", inset, 0)
    line:SetPoint("TOPRIGHT", clip, "TOPRIGHT", -inset, 0)
    if shape then
        local mask = pb:CreateMaskTexture()
        mask:SetTexture(shape, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(bar)
        local soft = pb:CreateTexture(nil, "ARTWORK", nil, 2)
        soft:SetColorTexture(1, 1, 1, 1)
        soft:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.55), CreateColor(0, 0, 0, 0))
        soft:SetAllPoints(clip)
        for _, t in ipairs({ pb:GetStatusBarTexture(), bg, line, soft }) do t:AddMaskTexture(mask) end
    end
    u.power = pb
    return clip
end

local UpdatePartyMember, UpdatePartyRange

M.SetSeal = function(tex, key)
    if not tex then return end
    if key then
        C.ApplyTexture(tex, key)
        if not tex.shadow then tex.shadow = C.Shadow(tex:GetParent(), tex, key) end
    end
    tex:SetShown(key and true or false)
    if tex.onSeal then tex.onSeal(key and true or false) end
    if tex.shadow then
        tex.shadow:SetShown(key and true or false)
        C.FadeWithShadow(tex, tex.faded or 1)
    end
end

M.PartyPieces = function(u, pre)
    local b = u.button
    u.health = HealthBar(b, pre .. "-health")
    AddSelect(u, pre .. "-health")
    local fe = C.Get(pre .. "-health-frame")
    if u.health.frameTex and fe and fe.tex then u.threat = C.Threat(u.health, u.health.frameTex, fe.tex) end
    BuildPartyPower(u, pre)
    local textLayer = u.health.textLayer or CreateFrame("Frame", nil, u.health)
    if not u.health.textLayer then
        textLayer:SetAllPoints(u.health)
        textLayer:SetFrameLevel(u.health:GetFrameLevel() + 6)
        textLayer.canvasX, textLayer.canvasY = u.health.canvasX, u.health.canvasY
    end
    u.name = C.Text(textLayer, pre .. "-name")
    u.pct = C.Text(textLayer, pre .. "-pct")
    local ne, pe = C.Get(pre .. "-name"), C.Get(pre .. "-pct")
    if u.name and ne and pe then u.name:SetWidth(pe.x + 8 - ne.x) end
    local top = CreateFrame("Frame", nil, b)
    top:SetAllPoints(b)
    top:SetFrameLevel(textLayer:GetFrameLevel() + 1)
    top.canvasX, top.canvasY = b.canvasX, b.canvasY
    local he = C.Get(pre .. "-health")
    local dy = he.y - C.Get("party-1-health").y
    local re, le = C.Get("party-1-role"), C.Get("party-1-leader")
    if re then
        u.role = top:CreateTexture(nil, "OVERLAY", nil, 1)
        C.Place(u.role, nil, top, C.SealBox({ x = re.x, y = re.y + dy - ROLE_UP, w = re.w, h = re.h }))
        u.role:Hide()
    end
    if le then
        u.leader = top:CreateTexture(nil, "OVERLAY", nil, 2)
        local up = 6
        C.Place(u.leader, nil, top, C.SealBox({ x = he.x + LEAD_X - up / 2 - le.w / 2, y = he.y + LEAD_Y - up - le.h / 2, w = le.w, h = le.h }))
        u.leader:Hide()
    end
end

local function BuildParty(self)
    local g = M.PartyGroup("PartyGroup")
    local holder = CreateFrame("Frame", "GonkastUIParty", g, "SecureHandlerStateTemplate")
    holder:SetAllPoints(g)
    holder.canvasX, holder.canvasY = 0, 0
    RegisterStateDriver(holder, "visibility", "[group:raid] hide; show")
    self.party = {}
    self.partyMana = (C.Get("player-power-left-fill") or {}).color or { 0.12, 0.2, 0.59 }
    for i = 1, 4 do
        local pre = "party-" .. i
        if C.Get(pre .. "-health") then
            local box = Box({ pre .. "-health" })
            local b = UnitButton("GonkastUIPartyFrame" .. i, holder, "party" .. i, box)
            RegisterUnitWatch(b)
            local u = { button = b, unit = "party" .. i, mana = self.partyMana }
            M.PartyPieces(u, pre)
            if u.name then u.name:SetText("") end
            if u.pct then u.pct:SetText("") end
            b:HookScript("OnShow", function() UpdatePartyMember(u) end)
            self.party[i] = u
        end
    end
    local acc = 0
    holder:HookScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc < 0.25 then return end
        acc = 0
        for _, u in pairs(self.party) do
            if u.button:IsVisible() then UpdatePartyRange(u) end
        end
    end)
end

UpdatePartyRange = function(u)
    local b = u.button
    local ok, inRange, checked = pcall(UnitInRange, u.unit)
    if not ok then b:SetAlpha(1) return end
    if API.IsSafeBool(inRange) and API.IsSafeBool(checked) then
        b:SetAlpha((checked and not inRange) and OUT_OF_RANGE or 1)
    elseif not (b.SetAlphaFromBoolean and pcall(b.SetAlphaFromBoolean, b, inRange, 1, OUT_OF_RANGE)) then
        b:SetAlpha(1)
    end
end

local function UpdatePartyHealth(u)
    local unit = u.unit
    if not UnitExists(unit) then return end
    API.SetHealthBar(u.health.bar, unit)
    local state
    if API.SafeBool(UnitIsConnected, unit) == false then state = PLAYER_OFFLINE or "Offline"
    elseif API.SafeBool(UnitIsGhost, unit) then state = "Ghost"
    elseif API.SafeBool(UnitIsDeadOrGhost, unit) then state = DEAD or "Dead" end
    if u.pct and not state then API.SetHealthText(u.pct, unit, "percent") end
    M.PaintPartyState(u, state, C.ClassFill(unit))
end

M.PaintPartyState = function(u, state, cc)
    if u.pct then
        if state then u.pct:SetText(state) end
        u.pct:SetAlpha(state and 0.75 or 1)
    end
    if u.name then u.name:SetAlpha(state and 0.6 or 1) end
    if state then
        C.SetFillColor(u.health.bar, 0.35, 0.35, 0.35)
    elseif cc then
        C.SetFillColor(u.health.bar, cc[1], cc[2], cc[3])
    end
    if u.power then u.power:GetStatusBarTexture():SetAlpha(state and 0 or 1) end
end

local function UpdatePartyPower(u)
    if not (u.power and u.hasMana ~= false and UnitExists(u.unit)) then return end
    API.SetPowerBar(u.power, u.unit, u.powerType)
    if u.powerType then C.SetFillColor(u.power, unpack(u.mana))
    else C.SetFillColor(u.power, PowerColor(u.unit, u.mana)) end
end

local MANA_EVENTS = { UNIT_POWER_UPDATE = true, UNIT_MAXPOWER = true }
local function WatchMana(u)
    if not (u.watch and u.unit) then return end
    for ev in pairs(MANA_EVENTS) do
        if u.hasMana then pcall(u.watch.RegisterUnitEvent, u.watch, ev, u.unit)
        else pcall(u.watch.UnregisterEvent, u.watch, ev) end
    end
end

local function UpdatePartyThreat(u)
    if not u.threat then return end
    local on = false
    if M.db.profile.threat ~= false and UnitExists(u.unit) then
        local okT, st = pcall(UnitThreatSituation, u.unit)
        local okR, role = pcall(UnitGroupRolesAssigned, u.unit)
        on = okT and API.IsSafeNumber(st) and st >= 2 and not (okR and API.IsSafeString(role) and role == "TANK")
    end
    u.threat(on)
end

UpdatePartyMember = function(u)
    local unit = u.unit
    UpdatePartyThreat(u)
    UpdateSelect(u)
    if M.OnMember then M.OnMember(u) end
    if not UnitExists(unit) then return end
    if u.name then
        local ok, name = pcall(UnitName, unit)
        if ok then pcall(u.name.SetText, u.name, name) end
    end
    UpdatePartyHealth(u)
    UpdatePartyPower(u)
    UpdatePartyRange(u)
    if u.role then
        local ok, role = pcall(UnitGroupRolesAssigned, unit)
        if ok and API.IsSafeString(role) then
            M.SetSeal(u.role, (u.seals or ROLE_SEAL)[role])
            u.roleOf = unit
            if u.SetMana then u.SetMana(role == "HEALER") end
        elseif u.roleOf ~= unit then
            M.SetSeal(u.role)
            if u.SetMana then u.SetMana(false) end
        end
    end
    M.SetSeal(u.leader, API.SafeBool(UnitIsGroupLeader, unit) and "icon/role_leader"
        or (UnitIsGroupAssistant and API.SafeBool(UnitIsGroupAssistant, unit) and "icon/role_assistant") or nil)
end

local function Step(fn, arg)
    local ok, err = pcall(fn, arg)
    if not ok and geterrorhandler then geterrorhandler()(err) end
end

local function UpdateParty(self)
    for _, u in pairs(self.party) do Step(UpdatePartyMember, u) end
end

local BOSSES = 5

local function UpdateBoss(u)
    local unit = u.unit
    UpdateSelect(u)
    if not UnitExists(unit) then return end
    API.SetHealthBar(u.health.bar, unit)
    if u.pct then API.SetHealthText(u.pct, unit, "percent") end
    if u.name then
        local ok, name = pcall(UnitName, unit)
        if ok then pcall(u.name.SetText, u.name, name) end
    end
    local c = ReactionFill(unit, u)
    C.SetFillColor(u.health.bar, c[1], c[2], c[3])
end

M.BossPieces = function(u, pre)
    local b = u.button
    u.health = C.Bar(b, pre .. "-health")
    AddSelect(u, pre .. "-health")
    local textLayer = u.health.textLayer or CreateFrame("Frame", nil, u.health)
    if not u.health.textLayer then
        textLayer:SetAllPoints(u.health)
        textLayer:SetFrameLevel(u.health:GetFrameLevel() + 3)
        textLayer.canvasX, textLayer.canvasY = u.health.canvasX, u.health.canvasY
    end
    u.name = C.Text(textLayer, pre .. "-name")
    u.pct = C.Text(textLayer, pre .. "-pct")
    if u.name and u.name.SetWordWrap then u.name:SetWordWrap(false) end
    local ne, pe = C.Get(pre .. "-name"), C.Get(pre .. "-pct")
    if u.name and ne and pe then u.name:SetWidth(pe.x + 12 - ne.x) end
    u.hostile = C.Tint("target-health-fill") or { 0.53, 0.13, 0.1 }
    u.friendly = C.Tint("player-health-left-fill") or { 0.27, 0.46, 0.16 }
end

M.BossBarPieces = function(f)
    local u = { frame = f, health = HealthBar(f, "target-boss-health"), name = C.Text(f, "target-boss-name") }
    u.class = M.ClassLayer(f)
    AddSelect(u, "target-boss-health")
    u.hostile = C.Tint("target-health-fill") or { 0.53, 0.13, 0.1 }
    u.friendly = C.Tint("player-health-left-fill") or { 0.27, 0.46, 0.16 }
    M.PaintClass(u, "worldboss", true)
    return u
end

local function UpdateBossBar(self)
    local u = self.bossBar
    if not u then return end
    local unit = UnitExists("boss1") and "boss1" or UnitExists("target") and TargetIsBoss() and "target" or nil
    u.unit = unit
    u.frame:SetShown(unit ~= nil)
    if not unit then return end
    UpdateSelect(u)
    API.SetHealthBar(u.health.bar, unit)
    if u.health.text then API.SetHealthText(u.health.text, unit, "full") end
    local ok, name = pcall(UnitName, unit)
    if ok then pcall(u.name.SetText, u.name, name) end
    local c = ReactionFill(unit, u)
    C.SetFillColor(u.health.bar, c[1], c[2], c[3])
end

M.HasBossBar = function()
    return C.Layout() ~= "classic" and not C.Like() and C.Get("target-boss-health") ~= nil
end

local function BuildBossBar(self)
    if not M.HasBossBar() then return end
    local g = C.Group("BossBarGroup", "TOP")
    local box = Box({ "target-boss-name", "target-boss-health" })
    local f = CreateFrame("Frame", nil, g)
    C.Place(f, nil, g, box)
    self.bossBar = M.BossBarPieces(f)
    f:Hide()
    local b = UnitButton("GonkastUIBossBar", g, "boss1", box)
    b:SetFrameLevel(f:GetFrameLevel() + 12)
    RegisterUnitWatch(b)
end

local BOSS_LIFT, BOSS_LIFT_BAR, BOSS_TOP = -122, -66, 162
local PARTY_TOP, BOSS_OVER = 377, 8
local function BossLift()
    local e = C.Get("boss-1-health")
    local top = e.y + BOSS_DY + (C.Root():GetHeight() - 1080) / 2
    return math.min(0, math.max(M.HasBossBar() and BOSS_LIFT_BAR or BOSS_LIFT, BOSS_TOP - top))
end

M.FirstBoss = function() return M.HasBossBar() and 2 or 1 end
M.BossTight = function(i)
    local a, b = C.Get("boss-1-health"), C.Get("boss-2-health")
    if not (a and b) or C.Like() then return 0 end
    local first, step = M.FirstBoss(), b.y - a.y
    local up = M.HasBossBar() and step or 0
    if not M.PartyOnRight() then return up end
    local top = a.y + BOSS_DY + BossLift()
    local fits = (PARTY_TOP + BOSS_OVER - a.h - top) / (BOSSES - first)
    return up + (i - first) * math.max(0, step - fits)
end

local function BuildBosses(self)
    if not C.Get("boss-1-health") then return end
    local lift = M.PartyOnRight() and BossLift() or 0
    C.Rebase("bosses", 0, lift)
    local g = C.Group("BossGroup", "RIGHT")
    if M.PartyOnRight() then C.Shift(g, BOSS_DX, BOSS_DY + lift) elseif not C.Seat(g, "bosses") then C.Shift(g, 0, M.CORNER_BOSS_DY) end
    g:SetFrameLevel(40)
    local holder = CreateFrame("Frame", "GonkastUIBosses", g, "SecureHandlerStateTemplate")
    holder:SetAllPoints(g)
    holder.canvasX, holder.canvasY = 0, 0
    RegisterStateDriver(holder, "visibility", C.Like() and "[@boss1,exists] show; hide" or "[@boss2,exists] show; hide")
    self.bosses = {}
    for i = M.FirstBoss(), BOSSES do
        local pre = "boss-" .. i
        if C.Get(pre .. "-health") then
            holder.canvasY = M.BossTight(i)
            local b = UnitButton("GonkastUIBossFrame" .. i, holder, "boss" .. i, Box({ pre .. "-health" }))
            RegisterUnitWatch(b)
            local u = { button = b, unit = "boss" .. i }
            M.BossPieces(u, pre)
            b:HookScript("OnShow", function() UpdateBoss(u) end)
            self.bosses[i] = u
        end
    end
end

local function UpdateBosses(self)
    for _, u in pairs(self.bosses or {}) do UpdateBoss(u) end
    UpdateBossBar(self)
end

local HEALTH_EVENTS = { UNIT_HEALTH = true, UNIT_MAXHEALTH = true, UNIT_HEAL_PREDICTION = true,
    UNIT_ABSORB_AMOUNT_CHANGED = true, UNIT_HEAL_ABSORB_AMOUNT_CHANGED = true }

local function OnUnitEvent(self, event, unit)
    if unit == "player" then
        local p = self.player
        if HEALTH_EVENTS[event] then UpdatePlayerHealth(p)
        elseif event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
            UpdatePlayerPower(p); UpdateCombo(p)
        else UpdatePlayerInfo(p) end
    elseif unit == "target" then
        if HEALTH_EVENTS[event] then UpdateTargetHealth(self.target)
        elseif event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
            UpdateTargetPower(self.target)
        elseif event == "UNIT_FLAGS" then
            UpdateTargetBadge(self.target)
        else
            UpdateTargetInfo(self.target)
            if event == "UNIT_PORTRAIT_UPDATE" or event == "UNIT_MODEL_CHANGED" then UpdatePortrait(self.player, true) end
        end
    elseif unit == "focus" or unit == "pet" then
        local s = self.small and self.small[unit]
        if s then UpdateSmall(s) end
    elseif unit and unit:match("^party%d$") then
        local u = self.party[tonumber(unit:sub(6))]
        if not u then return end
        if event == "UNIT_THREAT_SITUATION_UPDATE" then UpdatePartyThreat(u)
        elseif HEALTH_EVENTS[event] or event == "UNIT_FLAGS" then UpdatePartyHealth(u)
        elseif event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
            UpdatePartyPower(u)
        else UpdatePartyMember(u) end
    elseif unit and unit:match("^boss%d$") then
        local u = self.bosses and self.bosses[tonumber(unit:sub(5))]
        if u then UpdateBoss(u) end
        if self.bossBar and self.bossBar.unit == unit then UpdateBossBar(self) end
    end
    if unit == "target" and self.bossBar and self.bossBar.unit == unit then UpdateBossBar(self) end
end

local function CopyBar(pre, src, x, y, w, color)
    local d = ns.GetConfig("Canvas")
    local e, fill, frame = C.Get(src), C.Get(src .. "-fill"), C.Get(src .. "-frame")
    if not (d and e and frame and fill and fill.track) then return end
    local k = w / e.w
    local function Scaled(r, extra)
        local o = extra or {}
        o.x, o.y, o.w, o.h = x + (r.x - e.x) * k, y + (r.y - e.y) * k, r.w * k, r.h * k
        return o
    end
    d.el[pre] = Scaled(e)
    d.el[pre .. "-frame"] = Scaled(frame, { tex = frame.tex })
    d.el[pre .. "-fill"] = Scaled(fill, { fillTex = fill.fillTex, color = color or fill.color,
        reverse = fill.reverse, track = Scaled(fill.track) })
    return d.el, d.el[pre .. "-fill"].track
end

local function SideTexts(el, t, left, lfont, right, rfont, rw, pad)
    local cy = t.y + t.h / 2
    el[left] = { x = t.x + pad, y = cy - lfont * 0.6, w = t.w - 2 * pad - rw + 6, h = 0, font = lfont, align = "LEFT" }
    el[right] = { x = t.x + t.w - pad - rw, y = cy - rfont * 0.6, w = rw, h = 0, font = rfont, align = "RIGHT" }
end

local function TextLayer(h)
    local t = CreateFrame("Frame", nil, h)
    t:SetAllPoints(h)
    t:SetFrameLevel(h:GetFrameLevel() + 6)
    t.canvasX, t.canvasY = h.canvasX, h.canvasY
    return t
end

local RAID_W, RAID_STEP, RAID_GAP, RAID_SMALL = 124, 42, 8, 0.82
local RAID_GROUPS, RAID_LABEL, RAID_MANA = 8, 20, 0.4
local CORNER_RAID_DY = -180
M.RAID_SEAL = { TANK = ROLE_SEAL.TANK, HEALER = ROLE_SEAL.HEALER }
M.RaidLayers = function()
    if C.Get("raid-health") then return true end
    local el, t = CopyBar("raid-health", "boss-1-health", 0, 0, RAID_W)
    if not el then return false end
    SideTexts(el, t, "raid-name", 11, "raid-pct", 10, 44, 5)
    local e = el["raid-health"]
    el["raid-power"] = { x = t.x, y = t.y + t.h * (1 - RAID_MANA), w = t.w, h = t.h * RAID_MANA }
    el["raid-role"] = { x = e.w / 2 - 7.5, y = e.h - 7.5, w = 15, h = 13 }
    el["raid-aura-1"] = { x = e.w - 13, y = -4, w = 16, h = 16 }
    return true
end

local RAID_X, RAID_Y = 24, { modern = 170, legacy = 226 }
M.RaidSpot = function(i, n)
    local like = C.Like()
    if like then
        local cols, s = n > 4 and 3 or 2, n > 4 and RAID_SMALL or 1
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        return RAID_X + col * (RAID_W + RAID_GAP) * s, RAID_Y[like] + row * (5 * RAID_STEP + RAID_LABEL) * s, s
    end
    local s = n > 4 and RAID_SMALL or 1
    local w = (math.min(4, n) * (RAID_W + RAID_GAP) - RAID_GAP) * s
    local h = (4 * RAID_STEP + C.Get("raid-health").h) * s
    local x, bottom = 48, 790 + CORNER_RAID_DY
    if M.PartyOnRight() then
        x, bottom = math.min(1880 - w, 1758 - w / 2), 690
        if n > 6 and not (C.Moved("raid") or C.Moved("bosses")) then x = 1660 - w end
    end
    local g = C.Moved("raid") and C.PieceGroup("raid")
    local edge, top = g and g:GetTop(), g and C.Root():GetTop()
    if edge and top then
        local rows = n > 4 and 2 or 1
        bottom = math.max(bottom, edge - top / g:GetScale() - 2 + rows * (h + RAID_LABEL * s))
    end
    local below = (n > 4 and i <= 4) and 1 or 0
    return x + (i - 1) % 4 * (RAID_W + RAID_GAP) * s, bottom - h - below * (h + RAID_LABEL * s), s
end

M.RaidGroup = function(name) return C.Group(name, C.Like() and "TOPLEFT" or M.PartyOnRight() and "RIGHT" or "LEFT") end

M.RaidLabel = function(owner, i)
    local fs = owner:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, C.TEXT.small)
    C.Paint(fs, "title")
    fs:SetPoint("BOTTOM", owner, "TOP", 0, 2)
    fs:SetText("GROUP " .. i)
    return fs
end

local function RaidMana(u)
    local clip, bar = BuildPartyPower(u, "raid", C.Texture(C.Get("raid-health-fill").fillTex)), u.health.bar
    if not clip then return end
    local h = C.Get("raid-power").h
    u.mana, u.powerType, u.hasMana = { 0.22, 0.45, 0.92 }, 0, true
    local spots = {}
    for _, fs in ipairs({ u.name, u.pct }) do spots[fs] = { fs:GetPoint(1) } end
    u.SetMana = function(on)
        on = on and M.db.profile.raidMana ~= false or false
        if on == u.hasMana then return end
        u.hasMana = on
        clip:SetShown(on)
        if bar.cut then bar.cut:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, on and h or 0) end
        for fs, p in pairs(spots) do
            fs:ClearAllPoints()
            fs:SetPoint(p[1], p[2], p[3], p[4], p[5] + (on and h / 2 or 0))
        end
        WatchMana(u)
        UpdatePartyPower(u)
    end
    u.SetMana(false)
end

M.SetRaidMana = function(self, on)
    self.db.profile.raidMana = on
    for _, u in ipairs(self.raid or {}) do
        if u.unit then UpdatePartyMember(u) end
    end
end

M.RaidPieces = function(u)
    local b = u.button
    u.health = HealthBar(b, "raid-health")
    AddSelect(u, "raid-health")
    u.threat = C.Threat(u.health, u.health.frameTex, C.Get("raid-health-frame").tex)
    local text = TextLayer(u.health)
    u.name, u.pct = C.Text(text, "raid-name"), C.Text(text, "raid-pct")
    local top = CreateFrame("Frame", nil, text)
    top:SetAllPoints(text)
    top.canvasX, top.canvasY = text.canvasX, text.canvasY
    u.role = top:CreateTexture(nil, "OVERLAY", nil, 1)
    C.Place(u.role, nil, top, C.SealBox(C.Get("raid-role")))
    u.role:Hide()
    u.seals = M.RAID_SEAL
    RaidMana(u)
end

local RAID_EVENTS = { "UNIT_NAME_UPDATE", "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_THREAT_SITUATION_UPDATE" }

local function SetRaidUnit(u, unit)
    if type(unit) ~= "string" then unit = nil end
    u.watch:UnregisterAllEvents()
    u.unit = unit
    if unit then
        for _, ev in ipairs(RAID_EVENTS) do pcall(u.watch.RegisterUnitEvent, u.watch, ev, unit) end
        for ev in pairs(HEALTH_EVENTS) do pcall(u.watch.RegisterUnitEvent, u.watch, ev, unit) end
        if u.hasMana then WatchMana(u) end
        if u.auras == nil then
            local au = ns:GetModule("Auras", true)
            u.auras = au and au:IsEnabled() and au.CreateRaid and au.CreateRaid(u.button) or false
        end
        UpdatePartyMember(u)
    end
    if u.auras then u.auras.Set(unit) end
    if not unit and M.OnMember then M.OnMember(u) end
end

local function RaidButton(b)
    local e = C.Get("raid-health")
    local u = { button = b }
    b:SetSize(e.w, e.h)
    b.canvasX, b.canvasY = 0, 0
    b:SetAttribute("*type1", "target")
    b:SetAttribute("*type2", "togglemenu")
    b:RegisterForClicks("AnyUp")
    M.RaidPieces(u)
    b:SetScript("OnEnter", function(self)
        if not u.unit then return end
        if GameTooltip_SetDefaultAnchor then GameTooltip_SetDefaultAnchor(GameTooltip, self) end
        pcall(GameTooltip.SetUnit, GameTooltip, u.unit)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    M.ClickCast(b)
    u.watch = CreateFrame("Frame")
    u.watch:SetScript("OnEvent", function(_, event)
        if not b:IsVisible() then return end
        if event == "UNIT_THREAT_SITUATION_UPDATE" then UpdatePartyThreat(u)
        elseif HEALTH_EVENTS[event] then API.Live(UpdatePartyHealth, u)
        elseif MANA_EVENTS[event] then UpdatePartyPower(u)
        elseif event == "UNIT_FLAGS" then UpdatePartyHealth(u)
        else UpdatePartyMember(u) end
    end)
    b:HookScript("OnAttributeChanged", function(_, name, value)
        if name == "unit" then SetRaidUnit(u, value) end
    end)
    b:HookScript("OnShow", function() if u.unit then UpdatePartyMember(u) end end)
    SetRaidUnit(u, b:GetAttribute("unit"))
    return u
end

local function FillHeader(self, h)
    if h.filled then return end
    if not h:GetAttribute("child5") then
        h:Show()
        h:SetAttribute("startingIndex", -4)
        h:SetAttribute("startingIndex", 1)
    end
    for i = 1, 5 do
        local b = h:GetAttribute("child" .. i)
        if b and not h.seen[i] then
            h.seen[i] = true
            self.raid[#self.raid + 1] = RaidButton(b)
        end
    end
    h.filled = h.seen[5] or false
    h:SetAttribute("yOffset", C.Get("raid-health").h - RAID_STEP)
end

local raidPending
local function LayoutRaid(self)
    if not self.raidHeaders then return end
    if InCombatLockdown() then raidPending = true return end
    raidPending = nil
    local last, used = 1, {}
    local okD, _, _, difficulty = pcall(GetInstanceInfo)
    local max = okD and difficulty == 16 and 4 or RAID_GROUPS
    for i = 1, (IsInRaid() and GetNumGroupMembers() or 0) do
        local ok, _, _, sub = pcall(GetRaidRosterInfo, i)
        if ok and API.IsSafeNumber(sub) and sub <= max then used[sub] = true; last = math.max(last, sub) end
    end
    for i, h in ipairs(self.raidHeaders) do
        FillHeader(self, h)
        local x, y, s = M.RaidSpot(i, last)
        h:SetScale(s)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", self.raidHolder, "TOPLEFT", x / s, -y / s)
        h:SetShown(i <= max)
        h.label:SetShown(used[i] or false)
    end
    self.raidLast = last
    local loot = ns:GetModule("Loot", true)
    if loot and loot.feed then loot:Fit() end
end

M.RaidEdge = function(self)
    if not (self.raidHeaders and IsInRaid() and M.PartyOnRight()) or C.Moved("raid") then return end
    local x, y, s = M.RaidSpot(1, self.raidLast or 1)
    return y - RAID_LABEL * s, x
end

M.LayoutRaid = LayoutRaid

local function BuildRaid(self)
    if self.db.profile.raid == false or not M.RaidLayers() then return end
    C.Rebase("raid", 0, (M.PartyOnRight() or C.Like()) and 0 or CORNER_RAID_DY)
    local g = M.RaidGroup("RaidGroup")
    local holder = CreateFrame("Frame", "GonkastUIRaid", g, "SecureHandlerStateTemplate")
    holder:SetAllPoints(g)
    self.raidHolder, self.raidHeaders, self.raid = holder, {}, {}
    local e = C.Get("raid-health")
    for i = 1, RAID_GROUPS do
        local h = CreateFrame("Frame", "GonkastUIRaidGroup" .. i, holder, "SecureGroupHeaderTemplate")
        h:Hide()
        h.seen = {}
        h:SetSize(e.w, e.h)
        for k, v in pairs({ showRaid = true, showPlayer = true, groupFilter = tostring(i), sortMethod = "INDEX",
                            point = "TOP", template = "SecureUnitButtonTemplate", minWidth = e.w, minHeight = e.h }) do
            h:SetAttribute(k, v)
        end
        h.label = M.RaidLabel(h, i)
        self.raidHeaders[i] = h
    end
    LayoutRaid(self)
    RegisterStateDriver(holder, "visibility", "[group:raid] show; hide")
    local acc = 0
    holder:HookScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc < 0.25 then return end
        acc = 0
        for _, u in ipairs(self.raid) do
            if u.unit and u.button:IsVisible() then UpdatePartyRange(u) end
        end
    end)
end

local function MuteRaid()
    if InCombatLockdown() then return end
    for i = 1, 40 do
        local f = _G["CompactRaidFrame" .. i]
        if f then pcall(f.EnableMouse, f, false) end
        f = _G["CompactRaidGroup" .. math.ceil(i / 5) .. "Member" .. ((i - 1) % 5 + 1)]
        if f then pcall(f.EnableMouse, f, false) end
    end
end

local rosterWait
local function RaidRoster(self)
    if not self.raidHeaders or rosterWait then return end
    rosterWait = true
    C_Timer.After(0.1, function()
        rosterWait = nil
        LayoutRaid(self)
        for _, u in ipairs(self.raid) do
            if u.unit and u.button:IsVisible() then Step(UpdatePartyMember, u) end
        end
        if self.db.profile.hideBlizzard and IsInRaid() then MuteRaid() end
    end)
end

local ARENA_MAX, ARENA_X, ARENA_Y, ARENA_W, ARENA_STEP = 5, 1325, 290, 188, 102
M.ArenaLayers = function()
    if C.Get("arena-health") then return true end
    local el, t = CopyBar("arena-health", "boss-1-health", ARENA_X, ARENA_Y, ARENA_W)
    if not el then return false end
    SideTexts(el, t, "arena-name", 13, "arena-pct", 12, 52, 6)
    local e = el["arena-health"]
    el["arena-spec"] = { x = e.x - 46, y = e.y + e.h / 2 - 22, w = 44, h = 44 }
    el["arena-trinket"] = { x = e.x + e.w + 3, y = e.y + e.h / 2 - 22, w = 44, h = 44 }
    el["arena-power"] = { x = e.x + 14, y = e.y + e.h + 1, w = e.w - 28, h = 5 }
    local _, ct = CopyBar("arena-cast", "focus-health", e.x + 19, e.y + e.h + 9, 150, C.Tint("target-cast-fill"))
    if ct then SideTexts(el, ct, "arena-cast-spell", 11, "arena-cast-time", 11, 28, 5) end
    return true
end

local function Slot(parent, name)
    local f = C.Frame(parent, name)
    local _, _, _, _, _, info = C.Texture("skin/aura_frame")
    local r, e = info and info.rect or { w = 0.7, h = 0.7 }, C.Get(name)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(r.w * e.w + 2, r.h * e.h + 2)
    f.icon:SetPoint("CENTER")
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.cd:SetAllPoints(f.icon)
    f.cd:SetFrameLevel(f:GetFrameLevel() + 1)
    pcall(f.cd.SetDrawEdge, f.cd, false)
    pcall(f.cd.SetDrawBling, f.cd, false)
    pcall(f.cd.SetCountdownAbbrevThreshold, f.cd, 600)
    local rim = CreateFrame("Frame", nil, f)
    rim:SetAllPoints(f)
    rim:SetFrameLevel(f:GetFrameLevel() + 2)
    local t = rim:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints(rim)
    C.ApplyTexture(t, "skin/aura_frame")
    C.Shadow(f, f, "skin/aura_frame")
    f:Hide()
    return f
end

M.ArenaPieces = function(u, group, i)
    local e = C.Get("arena-health")
    local b = CreateFrame("Frame", nil, group)
    C.Place(b, nil, group, { x = e.x, y = e.y + (i - 1) * ARENA_STEP, w = e.w, h = e.h })
    b.canvasX, b.canvasY = e.x, e.y
    u.button, u.index = b, i
    u.health = HealthBar(b, "arena-health")
    AddSelect(u, "arena-health")
    local text = TextLayer(u.health)
    u.name, u.pct = C.Text(text, "arena-name"), C.Text(text, "arena-pct")
    u.spec, u.trinket = Slot(b, "arena-spec"), Slot(b, "arena-trinket")
    local p = CreateFrame("StatusBar", nil, b)
    C.Place(p, "arena-power", b)
    p:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    p:SetMinMaxValues(0, 1)
    p:SetValue(1)
    local back = p:CreateTexture(nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", p, "TOPLEFT", -1, 1)
    back:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 1, -1)
    back:SetColorTexture(0.04, 0.035, 0.03, 1)
    u.power = p
    u.mana = M.partyMana or { 0.12, 0.2, 0.59 }
    local cb = ns:GetModule("CastBar", true)
    u.cast = cb and cb.BuildAlone and cb.BuildAlone(b, "arena-cast", u.unit) or nil
    b:Hide()
    return u
end

M.ArenaGroup = function(name)
    if C.Like() then
        local g = C.Group(name, "TOPRIGHT")
        C.Seat(g, "arena")
        return g
    end
    local dx = M.PartyOnRight() and 0 or CORNER_ARENA_DX
    C.Rebase("arena", dx, 0)
    local g = C.Group(name, "RIGHT")
    C.Shift(g, dx, 0)
    return g
end

M.ArenaTitle = function(owner)
    local fs = owner:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, C.TEXT.body)
    C.Paint(fs, "title")
    fs:SetPoint("BOTTOM", owner, "TOPLEFT", ARENA_X + ARENA_W / 2, -(ARENA_Y - 2))
    fs:SetText("ARENA")
    return fs
end

M.SideFoes = function()
    local n = 0
    for i = 1, BOSSES do
        if API.SafeBool(UnitExists, "boss" .. i) then n = i end
    end
    if n > 0 and M.bosses then return "bosses", C.Site("bosses")[3] + n * M.BossStep() end
    n = 0
    for i, u in ipairs(M.arena or {}) do
        if u.button:IsShown() then n = i end
    end
    if n > 0 then return "arena", C.Site("arena")[3] + n * ARENA_STEP end
end

M.BossStep = function() return C.Get("boss-2-health").y - C.Get("boss-1-health").y end

local function InArena()
    if C_PvP.IsMatchConsideredArena and API.SafeBool(C_PvP.IsMatchConsideredArena) then return true end
    local ok, _, kind = pcall(IsInInstance)
    return ok and API.IsSafeString(kind) and kind == "arena"
end

local function Count(f)
    if type(f) ~= "function" then return 0 end
    local ok, n = pcall(f)
    return ok and API.IsSafeNumber(n) and n or 0
end

local function SpecInfo(i)
    local f = UnitFrameUtil and UnitFrameUtil.GetArenaOpponentSpecDisplayInfo
    if type(f) ~= "function" then return end
    local ok, info = pcall(f, i)
    return ok and type(info) == "table" and info or nil
end

local function PaintArena(u, info)
    local c = u.here and C.ClassFill(u.unit)
    if c then C.SetFillColor(u.health.bar, c[1], c[2], c[3]) return end
    if not info then return end
    local r, g, b = info.barColorR, info.barColorG, info.barColorB
    if API.IsSafeNumber(r) and API.IsSafeNumber(g) and API.IsSafeNumber(b) then
        C.SetFillColor(u.health.bar, r * 0.65, g * 0.65, b * 0.65)
    else
        pcall(u.health.bar.SetStatusBarColor, u.health.bar, r, g, b)
    end
end

local function UpdateArenaTrinket(u)
    local t = u.trinket
    local ok, id = pcall(C_PvP.GetArenaCrowdControlInfo, u.unit)
    if not (ok and type(id) == "number") then return end
    local okT, icon = pcall(C_Spell.GetSpellTexture, id)
    if okT and type(icon) ~= "nil" and pcall(t.icon.SetTexture, t.icon, icon) then t:Show() end
    local okD, left = pcall(C_PvP.GetArenaCrowdControlDuration, u.unit)
    if not (okD and left and t.cd.SetCooldownFromDurationObject
            and pcall(t.cd.SetCooldownFromDurationObject, t.cd, left)) then
        t.cd:Clear()
    end
end

local function UpdateArenaHealth(u)
    if not u.here then return end
    API.SetHealthBar(u.health.bar, u.unit)
    local state = API.SafeBool(UnitIsDeadOrGhost, u.unit) and (DEAD or "Dead") or nil
    if not state then API.SetHealthText(u.pct, u.unit, "percent") end
    M.PaintPartyState(u, state, C.ClassFill(u.unit))
end

local function UpdateArenaPower(u)
    if not u.here then return end
    API.SetPowerBar(u.power, u.unit)
    C.SetFillColor(u.power, PowerColor(u.unit, u.mana))
end

local function ArenaHere(unit)
    return API.SafeBool(ArenaUtil and ArenaUtil.UnitExists or UnitExists, unit) or false
end

local function UpdateArenaUnit(u, inside, count)
    u.here = inside and ArenaHere(u.unit)
    local show = inside and (u.here or u.index <= count) or false
    u.button:SetShown(show)
    if not show then
        u.seen = nil
        u.trinket:Hide()
        if u.cast then u.cast.Stop() end
        return false
    end
    UpdateSelect(u)
    local info = u.index <= count and SpecInfo(u.index) or nil
    u.spec:SetShown(info ~= nil)
    if info then pcall(u.spec.icon.SetTexture, u.spec.icon, info.specIcon) end
    PaintArena(u, info)
    if u.here then
        u.seen = true
        local ok, name = pcall(UnitName, u.unit)
        if ok then pcall(u.name.SetText, u.name, name) end
        UpdateArenaHealth(u)
        UpdateArenaPower(u)
        pcall(C_PvP.RequestCrowdControlSpell, u.unit)
        UpdateArenaTrinket(u)
        if u.cast then u.cast.Start() end
    else
        if not u.seen then
            u.health.bar:SetMinMaxValues(0, 1)
            u.health.bar:SetValue(1)
            u.name:SetText("")
            if info then pcall(u.name.SetText, u.name, info.specName) end
        end
        u.pct:SetText("")
        if u.cast then u.cast.Stop() end
    end
    u.button:SetAlpha(u.here and 1 or OUT_OF_RANGE)
    return true
end

local taken = {}
local function TakeArena(self)
    local list = CompactArenaFrame and CompactArenaFrame.memberUnitFrames
    if type(list) ~= "table" then return end
    for i, m in ipairs(list) do
        local u = self.arena[i]
        if u and not taken[m] then
            taken[m] = true
            pcall(m.EnableMouse, m, false)
            for _, k in ipairs({ "DebuffFrame", "CcRemoverFrame", "CastingBarFrame" }) do
                if m[k] then ns.Blizzard.Hide(m[k], "alpha") end
            end
            local tray = m.SpellDiminishStatusTray
            if tray then
                pcall(function()
                    tray:SetIgnoreParentAlpha(true)
                    tray:ClearAllPoints()
                    tray:SetPoint("RIGHT", u.spec, "LEFT", -4, 0)
                end)
            end
        end
    end
end

local arenaPending
local function UpdateArena(self)
    if not self.arena then return end
    local inside = InArena()
    local count = inside and math.max(Count(GetNumArenaOpponentSpecs), Count(GetNumArenaOpponents)) or 0
    local any = false
    for _, u in ipairs(self.arena) do any = UpdateArenaUnit(u, inside, count) or any end
    self.arenaTitle:SetShown(any)
    if InCombatLockdown() then arenaPending = true return end
    arenaPending = nil
    self.arenaClicks:SetShown(inside)
    if inside and self.db.profile.hideBlizzard then TakeArena(self) end
end

local ARENA_UNIT = { "UNIT_NAME_UPDATE", "UNIT_FLAGS", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
    "ARENA_CROWD_CONTROL_SPELL_UPDATE" }

local function BuildArena(self)
    if self.db.profile.arena == false or type(GetNumArenaOpponentSpecs) ~= "function"
        or not (C_PvP and C_PvP.GetArenaCrowdControlInfo) or not M.ArenaLayers() then return end
    local g = M.ArenaGroup("ArenaGroup")
    local clicks = CreateFrame("Frame", "GonkastUIArena", g, "SecureHandlerStateTemplate")
    clicks:SetAllPoints(g)
    clicks.canvasX, clicks.canvasY = 0, 0
    clicks:Hide()
    self.arenaGroup, self.arenaClicks, self.arena = g, clicks, {}
    self.arenaTitle = M.ArenaTitle(g)
    self.arenaTitle:Hide()
    local e = C.Get("arena-health")
    for i = 1, ARENA_MAX do
        local u = M.ArenaPieces({ unit = "arena" .. i }, g, i)
        self.arena[i] = u
        local b = UnitButton("GonkastUIArenaFrame" .. i, clicks, u.unit,
            { x = e.x, y = e.y + (i - 1) * ARENA_STEP, w = e.w, h = e.h }, true)
        b:SetFrameLevel(u.button:GetFrameLevel() + 14)
        b:SetAttribute("*type2", "focus")
        RegisterUnitWatch(b)
        local w = CreateFrame("Frame")
        for _, ev in ipairs(ARENA_UNIT) do pcall(w.RegisterUnitEvent, w, ev, u.unit) end
        for ev in pairs(HEALTH_EVENTS) do pcall(w.RegisterUnitEvent, w, ev, u.unit) end
        w:SetScript("OnEvent", function(_, event)
            if not u.button:IsShown() then return end
            if HEALTH_EVENTS[event] then API.Live(UpdateArenaHealth, u)
            elseif event == "UNIT_FLAGS" then UpdateArenaHealth(u)
            elseif event == "ARENA_CROWD_CONTROL_SPELL_UPDATE" then UpdateArenaTrinket(u)
            elseif event == "UNIT_NAME_UPDATE" then UpdateArena(self)
            else UpdateArenaPower(u) end
        end)
    end
    local f = CreateFrame("Frame")
    for _, ev in ipairs({ "ARENA_OPPONENT_UPDATE", "ARENA_PREP_OPPONENT_SPECIALIZATIONS", "PVP_MATCH_STATE_CHANGED",
                          "ARENA_COOLDOWNS_UPDATE" }) do pcall(f.RegisterEvent, f, ev) end
    f:SetScript("OnEvent", function(_, event)
        if event == "ARENA_COOLDOWNS_UPDATE" then
            for _, u in ipairs(self.arena) do if u.here then UpdateArenaTrinket(u) end end
            return
        end
        if event == "ARENA_PREP_OPPONENT_SPECIALIZATIONS" then
            for _, u in ipairs(self.arena) do u.seen = nil; u.trinket:Hide() end
        end
        UpdateArena(self)
    end)
end

local function AfterCombat(self)
    if raidPending then LayoutRaid(self) end
    if arenaPending then UpdateArena(self) end
    if focusPending then self:PlaceFocus() end
end

M.OnEnable = function(self)
    local prof = self.db.profile
    if not prof.gemsDefault then
        prof.gemsDefault = true
        if prof.comboStyle == "classic" then prof.comboStyle = "gems" end
    end
    API.shields = prof.shields ~= false
    BuildPlayer(self)
    BuildTarget(self)
    BuildParty(self)
    BuildRaid(self)
    BuildArena(self)
    BuildBosses(self)
    BuildBossBar(self)
    for _, d in ipairs(SMALL) do BuildSmall(self, d) end
    if prof.quietText then self:SetQuietText(true) end

    local function OnEvent(_, event, unit)
        if HEALTH_EVENTS[event] then return API.Live(OnUnitEvent, self, event, unit) end
        OnUnitEvent(self, event, unit)
    end
    for _, unit in ipairs({ "player", "target", "party1", "party2", "party3", "party4", "focus", "pet",
                            "boss1", "boss2", "boss3", "boss4", "boss5" }) do
        local uf = CreateFrame("Frame")
        for _, ev in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_FACTION",
                              "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED", "UNIT_CONNECTION" }) do
            uf:RegisterUnitEvent(ev, unit)
        end
        for ev in pairs(HEALTH_EVENTS) do pcall(uf.RegisterUnitEvent, uf, ev, unit) end
        if unit == "target" and self.target and self.target.corner then
            uf:RegisterUnitEvent("UNIT_FLAGS", unit)
            uf:RegisterUnitEvent("UNIT_CLASSIFICATION_CHANGED", unit)
        end
        local party = unit:match("^party") ~= nil
        if party then
            uf:RegisterUnitEvent("UNIT_FLAGS", unit)
            uf:RegisterUnitEvent("UNIT_THREAT_SITUATION_UPDATE", unit)
        end
        if party or unit == "player" or (unit == "target" and self.target and (self.target.split or self.target.corner)) then
            for _, ev in ipairs({ "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }) do
                uf:RegisterUnitEvent(ev, unit)
            end
        end
        uf:SetScript("OnEvent", OnEvent)
    end
    C_Timer.NewTicker(1, function()
        local p = self.player
        if p then M.Fall(p) end
        if p and p.model and not p.corner and p.sight ~= nil and UnitExists("target") and InSight() ~= p.sight then
            UpdatePortrait(p, true)
        end
    end)
    local f = CreateFrame("Frame")
    self.events = f
    f:RegisterUnitEvent("UNIT_TARGET", "target")
    for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "RAID_TARGET_UPDATE", "GROUP_ROSTER_UPDATE",
                          "PARTY_LEADER_CHANGED", "PLAYER_ROLES_ASSIGNED", "UPDATE_SHAPESHIFT_FORM",
                          "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
                          "PLAYER_UPDATE_RESTING", "PLAYER_FLAGS_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_PET",
                          "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "UNIT_TARGETABLE_CHANGED",
                          "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
        pcall(f.RegisterEvent, f, ev)
    end
    f:SetScript("OnEvent", function(_, event, unit)
        if event == "PLAYER_ENTERING_WORLD" then
            self:Refresh()
        elseif event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
            UpdatePlayerHealth(self.player)
        elseif event == "RAID_TARGET_UPDATE" then
            UpdateTargetMark(self.target)
        elseif event == "PLAYER_TARGET_CHANGED" then
            UpdateTargetInfo(self.target)
            UpdatePortrait(self.player, true)
            UpdateAllSmall(self)
            for _, u in pairs(self.party) do UpdateSelect(u) end
            for _, u in ipairs(self.raid or {}) do if u.unit then UpdateSelect(u) end end
            for _, u in ipairs(self.arena or {}) do UpdateSelect(u) end
            UpdateBosses(self)
        elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" or event == "UNIT_TARGETABLE_CHANGED" then
            UpdateBosses(self)
            UpdateTargetInfo(self.target)
        elseif event == "PLAYER_FOCUS_CHANGED" then
            if self.small and self.small.focus then UpdateSmall(self.small.focus) end
        elseif event == "UNIT_PET" then
            if unit == "player" and self.small and self.small.pet then UpdateSmall(self.small.pet) end
        elseif event == "GROUP_ROSTER_UPDATE" or event == "PARTY_LEADER_CHANGED" or event == "PLAYER_ROLES_ASSIGNED" then
            UpdateParty(self)
            RaidRoster(self)
            if event == "GROUP_ROSTER_UPDATE" and self.db.profile.hideBlizzard then
                ns.Blizzard.Hide("CompactPartyFrame", "alpha")
            end
        elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
            UpdateFactionBadge(self.player, event == "PLAYER_REGEN_DISABLED")
            if event == "PLAYER_REGEN_ENABLED" then AfterCombat(self); UpdateParty(self) end
        elseif event == "PLAYER_UPDATE_RESTING" or (event == "PLAYER_FLAGS_CHANGED" and unit == "player") then
            UpdateFactionBadge(self.player)
        elseif event == "UPDATE_SHAPESHIFT_FORM" or event == "PLAYER_SPECIALIZATION_CHANGED" then
            UpdatePlayerPower(self.player); UpdateCombo(self.player)
        elseif event == "UNIT_TARGET" then
            if unit == "target" then UpdateTargetInfo(self.target, true) end
        else
            OnUnitEvent(self, event, unit)
        end
    end)

    if self.db.profile.hideBlizzard then
        ns.Blizzard.Hide("PlayerFrame", "unit")
        ns.Blizzard.Lend("TargetFrame", "target", function() return _G.GonkastUITargetFrame end)
        ns.Blizzard.Hide("TargetFrameToT", "unit")
        ns.Blizzard.Hide("FocusFrame", "unit")
        ns.Blizzard.Hide("FocusFrameToT", "unit")
        ns.Blizzard.Hide("PetFrame", "unit")
        ns.Blizzard.Hide("PartyFrame", "unit")
        if self.bosses then
            for i = 1, BOSSES do ns.Blizzard.Hide("Boss" .. i .. "TargetFrame", "unit") end
        end
        ns.Blizzard.Hide("CompactPartyFrame", "alpha")
        ns.Blizzard.Hide("CompactRaidFrameManager", "alpha")
        ns.Blizzard.Hide("CompactRaidFrameManagerToggleButton", "alpha")
        if self.raidHeaders then ns.Blizzard.Hide("CompactRaidFrameContainer", "alpha") end
        if self.arena then
            for _, n in ipairs({ "CompactArenaFrame", "ArenaEnemyFramesContainer", "ArenaEnemyPrepFramesContainer" }) do
                ns.Blizzard.Hide(n, "alpha")
            end
        end
    end
    self:Refresh()
end

M.Box, M.BuildPortrait, M.CenterName = Box, BuildPortrait, CenterName
M.POWER_COLOR, M.ROLE_SEAL, M.OUT_OF_RANGE = POWER_COLOR, ROLE_SEAL, OUT_OF_RANGE
M.UpdateCombo, M.UpdatePlayerHealth = UpdateCombo, UpdatePlayerHealth
M.HealthBar, M.RAID_STEP = HealthBar, RAID_STEP
M.UpdateBoss = UpdateBoss

local QUIET_IN, QUIET_OUT, QUIET_LOOK, QUIET_PAD = 0.15, 0.4, 0.1, 6
local function OwnLayer(fs)
    local over = fs:GetParent()
    local layer = CreateFrame("Frame", nil, over)
    layer:SetAllPoints(over)
    layer:SetFrameLevel(over:GetFrameLevel())
    layer.canvasX, layer.canvasY = over.canvasX, over.canvasY
    fs:SetParent(layer)
    return layer
end

local function QuietSpots(self)
    if self.quietSpots and (self.quietSpots.pet or not M.Plates()) then return self.quietSpots end
    local p, s, hud = self.player, self.small and self.small.pet, ns:GetModule("PlateHUD", true)
    local pet = hud and hud.pet
    local spots = self.quietSpots or {}
    self.quietSpots = spots
    local function Add(key, owners, list, pad)
        if spots[key] or not owners[1] then return end
        local spot = { alpha = 1, layers = {}, owners = owners, pad = pad or 0 }
        for _, fs in ipairs(list) do spot.layers[#spot.layers + 1] = OwnLayer(fs) end
        spots[key] = spot
    end
    local function Bars(key)
        local owners, list = {}, {}
        for _, side in ipairs(p.corner and { "R" } or p.split and { "L" } or { "L", "R" }) do
            local bar = p[key .. side]
            if bar and bar.text then
                owners[#owners + 1] = bar.bar or bar
                list[#list + 1] = bar.text
            end
        end
        Add(key, owners, list, QUIET_PAD)
    end
    if p then
        Bars("health")
        Bars("power")
    end
    if pet and pet.frame and pet.text then Add("pet", { pet.frame }, { pet.text })
    elseif s and s.health and s.health.text then Add("pet", { s.button }, { s.health.text }) end
    return spots
end

local function Pointed(spot)
    local pad = spot.pad
    for _, owner in ipairs(spot.owners) do
        if owner:IsVisible() and owner:IsMouseOver(pad, -pad, -pad, pad) then return true end
    end
    return false
end

local function QuietBusy(self)
    if not self.db.profile.quietText or self.testHealth or InCombatLockdown() or UnitAffectingCombat("player") then return true end
    local fd = ns:GetModule("Fader", true)
    return fd and fd.forced or false
end

local function QuietStep(self, elapsed)
    self.quietWait = (self.quietWait or 0) - elapsed
    if self.quietWait <= 0 then
        self.quietWait = QUIET_LOOK
        local busy, free = QuietBusy(self), not (IsMouselooking and IsMouselooking())
        for _, spot in pairs(QuietSpots(self)) do
            spot.want = (busy or free and Pointed(spot)) and 1 or 0
        end
    end
    local still = true
    for _, spot in pairs(self.quietSpots) do
        local want = spot.want or 1
        if spot.alpha ~= want then
            still = false
            spot.alpha = want == 1 and math.min(1, spot.alpha + elapsed / QUIET_IN) or math.max(0, spot.alpha - elapsed / QUIET_OUT)
            for _, layer in ipairs(spot.layers) do layer:SetAlpha(spot.alpha) end
        end
    end
    if still and not self.db.profile.quietText then self.quiet:Hide() end
end

M.SetQuietText = function(self, on)
    self.db.profile.quietText = on and true or false
    if not self.quiet then
        if not on then return end
        self.quiet = CreateFrame("Frame")
        self.quiet:SetScript("OnUpdate", function(_, elapsed) QuietStep(self, elapsed) end)
    end
    self.quietWait = 0
    self.quiet:Show()
end

M.SetShields = function(self, on)
    self.db.profile.shields = on and true or false
    API.shields = self.db.profile.shields
    self:Refresh()
end
M.SetThreat = function(self, on)
    self.db.profile.threat = on and true or false
    for _, u in pairs(self.party or {}) do UpdatePartyThreat(u) end
    for _, u in ipairs(self.raid or {}) do if u.unit then UpdatePartyThreat(u) end end
end

M.Refresh = function(self)
    if not self.player then return end
    Step(UpdatePlayerInfo, self.player)
    Step(UpdatePlayerHealth, self.player)
    Step(UpdatePlayerPower, self.player)
    Step(UpdateCombo, self.player)
    Step(UpdateTargetInfo, self.target)
    Step(UpdateParty, self)
    Step(RaidRoster, self)
    Step(UpdateArena, self)
    Step(UpdateBosses, self)
    Step(UpdateAllSmall, self)
end
