local Addon, ns = ...

local C = {}
ns.Canvas = C

local SHADOW_OFFSET = 2
local MEDIA = "Interface\\AddOns\\" .. Addon .. "\\Media\\"
C.WINDOW_SHADOW = MEDIA .. "FX\\tooltip_shadow.tga"
C.RAID_ICONS = ns.Icons.raid_targets
local HEX = { disc = 97 / 128, seal = 0.96, spread = 0.45, edge = 0.03 }
local ICON_SHADOW = { path = ns.IconDir .. "shadow", u = 1, v = 1, fx = HEX.spread, fy = HEX.spread }
local ICON_ART = setmetatable({}, { __index = function(t, key)
    local name = type(key) == "string" and key:match("^icon/(.+)$")
    local art = name and ns.Icons[name] and { path = ns.IconDir .. name, w = 1, h = 1, cw = 1, ch = 1, shadow = ICON_SHADOW } or false
    local micro = type(key) == "string" and key:match("^micro/(.+)$")
    if micro then
        local path = "Icons\\MicroMenu\\" .. micro
        art = { path = path, w = 48, h = 48, cw = 64, ch = 64,
            shadow = { path = path .. "_shadow", u = 0.6016, v = 0.6016, fx = 1.1, fy = 1.1, baked = true } }
    end
    t[key] = art
    return art
end })
C.SealBox = function(e)
    local d = e.h * HEX.seal / HEX.disc
    return { x = e.x + (e.w - d) / 2, y = e.y + (e.h - d) / 2, w = d, h = d }
end
C.BADGE = 48
C.BadgeBox = function(e, size)
    local k = size or C.BADGE
    return { x = e.x + (e.w - k) / 2, y = e.y + (e.h - k) / 2, w = k, h = k }
end
C.Draggable = function(handle, win, done)
    local moving
    local function Drop()
        if not moving then return end
        moving = nil
        win:StopMovingOrSizing()
        if done and win:GetLeft() then done() end
    end
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        moving = true
        win:StartMoving()
    end)
    handle:SetScript("OnDragStop", Drop)
    handle:HookScript("OnHide", Drop)
end
C.IconShadow = function(owner, region, layer, sub)
    local tex = owner:CreateTexture(nil, layer or "BACKGROUND", nil, sub or -8)
    tex:SetTexture(ns.Icons.shadow)
    C.PlaceShadow(tex, region, ICON_SHADOW)
    tex:SetAlpha(C.ShadowAlpha())
    return tex
end
C.SetIcon = function(tex, file)
    tex:SetTexture(file)
    local cut = type(file) == "string" and file:find(MEDIA, 1, true) and HEX.edge or 0.08
    tex:SetTexCoord(cut, 1 - cut, cut, 1 - cut)
end
C.PaintRaidMark = function(tex, unit)
    if not tex then return false end
    local ok, idx = pcall(GetRaidTargetIndex, unit)
    if ok and ns.API.IsSafeNumber(idx) then
        SetRaidTargetIconTexture(tex, idx)
        tex:Show()
        return true
    elseif ok and issecretvalue and issecretvalue(idx) and tex.SetSpriteSheetCell then
        local shown = pcall(tex.SetSpriteSheetCell, tex, idx, 4, 4)
        tex:SetShown(shown)
        return shown
    end
    tex:Hide()
    return false
end

local function Data() return ns.GetConfig("Canvas") end
local function Textures() return ns.GetConfig("Textures") end

local moved = {}
C.Get = function(name)
    local d = Data()
    return moved[name] or d and d.el[name]
end
C.Override = function(name, box) moved[name] = box end

C.Skins = { { "walnut", "Walnut" }, { "iron", "Black Iron" }, { "dwarf", "Dwarf Mountaineer" }, { "astrolabe", "Astrolabe" },
    { "rexxar", "Rexxar Beastmaster", true }, { "hunter", "Hunter Survival", true }, { "winter", "Winter Veil", true } }
C.SkinName = function(key)
    for _, s in ipairs(C.Skins) do
        if s[1] == key then return s[2] end
    end
end
local skin
C.Skin = function()
    if skin then return skin end
    local p = ns.db and ns.db.profile
    local k = p and C.SkinName(p.skin) and p.skin or C.Skins[1][1]
    if p then skin = k end
    return k
end
C.SkinFile = function(file, other) return MEDIA .. "Theme\\" .. (other or C.Skin()) .. "\\" .. file end
C.SkinTga = function(name) return C.SkinFile(name .. ".tga") end
C.Art = function(field)
    local d = ns.GetConfig("Skin")
    return d and d[field]
end

local LONG_CAP, LONG_TILES, LONG_GIVE = 0.95, 3, 1.25
local Long = {}
Long.__index = Long
for _, name in ipairs({ "SetAlpha", "SetVertexColor", "SetBlendMode", "SetDesaturated" }) do
    Long[name] = function(self, ...)
        for _, t in ipairs(self.parts) do t[name](t, ...) end
    end
end

Long.SetShown = function(self, on)
    self.on = on and true or false
    for _, t in ipairs(self.parts) do t:SetShown(self.on and not t.spare) end
end
Long.Show = function(self) self:SetShown(true) end
Long.Hide = function(self) self:SetShown(false) end

C.Long = function(owner, region, widget, state, layer, sub)
    local art = (ns.GetConfig("OptionsArt") or {})[widget]
    local base, e = art and art.base, art and art[state]
    if not (base and e) then return end
    local tw, th = base.w / (base.r - base.l), base.h / (base.b - base.t)
    local ol, ot = (base.l - e.l) * tw, (base.t - e.t) * th
    local over, ob = (e.r - base.r) * tw, (e.b - base.b) * th
    local file = C.SkinFile("options\\" .. widget .. "_" .. state .. ".tga")
    local self = setmetatable({ parts = {}, on = true }, Long)
    for i = 1, 2 + LONG_TILES do
        local t = owner:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
        t:SetTexture(file)
        if state == "hover_add" then t:SetBlendMode("ADD") end
        self.parts[i] = t
    end
    local a, z = self.parts[1], self.parts[2]
    local function Place()
        local w, h = region:GetWidth(), region:GetHeight()
        if not (w and w > 0 and h and h > 0) then return end
        local k = h / base.h
        local cap = math.min(LONG_CAP * base.h, w / k / 2)
        local room = w / k - 2 * cap
        local tile = math.max(1, base.w - 2 * cap, room / LONG_TILES)
        if room < tile * LONG_GIVE then tile = math.max(tile, room) end
        a:ClearAllPoints()
        a:SetPoint("TOPLEFT", region, "TOPLEFT", -ol * k, ot * k)
        a:SetPoint("BOTTOMLEFT", region, "BOTTOMLEFT", -ol * k, -ob * k)
        a:SetWidth((cap + ol) * k)
        a:SetTexCoord(e.l, base.l + cap / tw, e.t, e.b)
        z:ClearAllPoints()
        z:SetPoint("TOPRIGHT", region, "TOPRIGHT", over * k, ot * k)
        z:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", over * k, -ob * k)
        z:SetWidth((cap + over) * k)
        z:SetTexCoord(base.r - cap / tw, e.r, e.t, e.b)
        local from, to = base.l + cap / tw, base.r - cap / tw
        local last = a
        for i = 1, LONG_TILES do
            local m, use = self.parts[2 + i], math.min(tile, room)
            room = room - use
            m:ClearAllPoints()
            m:SetPoint("TOPLEFT", last, "TOPRIGHT")
            m:SetPoint("BOTTOMLEFT", last, "BOTTOMRIGHT")
            m.spare = use < 0.5
            m:SetShown(self.on and not m.spare)
            m:SetWidth(math.max(0.001, use * k))
            local part = (to - from) * use / tile
            if i % 2 == 1 then m:SetTexCoord(from, from + part, e.t, e.b) else m:SetTexCoord(to, to - part, e.t, e.b) end
            last = m
        end
    end
    region:HookScript("OnSizeChanged", Place)
    Place()
    return self
end

C.PaintLine = function(tex, alpha)
    local c = C.Art("line") or { 0.44, 0.46, 0.53 }
    tex:SetColorTexture(c[1], c[2], c[3], alpha or 1)
end

C.Layout = function()
    local p = ns.db and ns.db.profile
    local l = p and p.layout
    return C.LAYOUT_NAMES[l] and l or "classic"
end
local LIKE = { modern = "modern", legacy = "legacy" }
C.Like = function() return LIKE[C.Layout()] end
local LAYOUT_BAR = { classic = "paged", split = "paged", corners = "paged", plates = "paged", modern = "stacked", legacy = "stacked" }
C.BarChoice = function(layout)
    local p = ns.db and ns.db.profile
    local m = p and p.barMode
    layout = layout or C.Layout()
    if m ~= "pad" and p and (p.layoutBars or layout ~= C.Layout()) then
        m = p.layoutBars and p.layoutBars[layout] or LAYOUT_BAR[layout]
    end
    return (m == "stacked" or m == "dynamic" or m == "pad") and m or "paged"
end
local function KeepBar(p)
    if p.layoutBars then return end
    local m = C.BarChoice()
    p.layoutBars = { [C.Layout()] = m ~= "pad" and m or nil }
end
C.SetBar = function(m)
    local p = ns.db.profile
    KeepBar(p)
    p.barMode = m
    if m ~= "pad" then p.layoutBars[C.Layout()] = m end
end
C.BarFor = function(layout, m) return LIKE[layout] and m ~= "pad" and "stacked" or m end
C.BarMode = function() return C.BarFor(C.Layout(), C.BarChoice()) end
C.LayoutBar = function(layout)
    local p = ns.db.profile
    if p.layoutBars then return p.layoutBars[layout] end
    local m = layout == C.Layout() and p.barMode
    return m ~= "pad" and m or nil
end
C.SetLayoutBar = function(layout, m)
    local p = ns.db.profile
    KeepBar(p)
    p.layoutBars[layout] = m
    if layout == C.Layout() and p.barMode ~= "pad" then p.barMode = m end
end
local drawnBar
C.DrawnBar = function()
    drawnBar = drawnBar or ns.db and C.BarMode()
    return drawnBar or C.BarMode()
end

C.Texture = function(key, skin)
    local tex = skin and ns.GetConfig("Textures", skin) or Textures()
    local t = key and (ICON_ART[key] or tex[key])
    if not t then return end
    return MEDIA .. t.path, 0, t.w / t.cw, 0, t.h / t.ch, t
end

C.FontFaces = {
    friz = { name = "Friz Quadrata (the game and canvas font)", path = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF" },
    morpheus = { name = "Morpheus (serif, medieval)", path = "Fonts\\MORPHEUS.TTF" },
    arial = { name = "Arial Narrow (narrow, very readable)", path = "Fonts\\ARIALN.TTF" },
    skurri = { name = "Skurri (decorative)", path = "Fonts\\SKURRI.TTF" },
}
C.FontFaceOrder = { "friz", "morpheus", "arial", "skurri" }
C.FontStyles = {
    outline = { name = "thin outline (readable everywhere)", flags = "OUTLINE", shadow = 0 },
    soft = { name = "thin 1 px shadow", flags = "", shadow = 1 },
}
C.FontStyleOrder = { "outline", "soft" }
C.TEXT = { small = 11, body = 12, head = 14, title = 16 }
C.TextSize = function(size)
    size = size or 12
    if size > 24 then return size end
    return size < 11.5 and 11 or size < 12.5 and 12 or size < 13.5 and 13 or size < 15 and 14 or size < 18 and 16 or 19
end
local SMALL_ALPHA = 0.85
C.FontDefaults = { style = "outline", face = "friz", size = 0, palette = "parchment", alpha = 1 }

C.FontLegacy = {
    suave = "soft", fuerte = "outline", contorno = "outline", doble = "outline", strong = "outline", double = "outline",
    pergamino = "parchment", oro = "gold", hueso = "bone", blanco = "white",
}

C.Palettes = {
    parchment = { name = "light parchment (warm, most readable)",
        text = { 0.96, 0.90, 0.77 }, title = { 1, 0.82, 0.36 }, sub = { 0.89, 0.80, 0.60 },
        muted = { 0.82, 0.73, 0.56 }, done = { 0.70, 0.66, 0.58 }, ready = { 1, 0.82, 0.36 } },
    gold = { name = "gold (more yellow, more Horde)",
        text = { 1, 0.89, 0.62 }, title = { 1, 0.71, 0.24 }, sub = { 0.94, 0.81, 0.53 },
        muted = { 0.85, 0.72, 0.47 }, done = { 0.70, 0.66, 0.58 }, ready = { 0.62, 0.85, 0.42 } },
    bone = { name = "bone (almost white, slightly warm)",
        text = { 0.94, 0.90, 0.82 }, title = { 0.95, 0.78, 0.42 }, sub = { 0.85, 0.80, 0.69 },
        muted = { 0.73, 0.68, 0.58 }, done = { 0.70, 0.66, 0.58 }, ready = { 1, 0.82, 0.3 } },
    white = { name = "canvas white (the old one)",
        text = { 0.949, 0.941, 0.918 }, title = { 1, 0.82, 0.3 }, sub = { 0.847, 0.8, 0.69 },
        muted = { 0.725, 0.678, 0.576 }, done = { 0.70, 0.66, 0.58 }, ready = { 1, 0.82, 0.3 } },
}
C.PaletteOrder = { "parchment", "gold", "bone", "white" }

local styled = setmetatable({}, { __mode = "k" })

local TEXT_VERSION = 3

C.FontSettings = function()
    local f = ns.db and ns.db.profile and ns.db.profile.font
    local d = C.FontDefaults
    if f and (f.canvasBase or 0) < TEXT_VERSION then
        f.style, f.size, f.alpha = d.style, d.size, d.alpha
        f.canvasBase = TEXT_VERSION
    end
    if f then
        f.style = C.FontLegacy[f.style] or f.style
        f.palette = C.FontLegacy[f.palette] or f.palette
    end
    return {
        style = (f and C.FontStyles[f.style]) and f.style or d.style,
        face = (f and C.FontFaces[f.face]) and f.face or d.face,
        size = (f and tonumber(f.size)) or d.size,
        palette = (f and C.Palettes[f.palette]) and f.palette or d.palette,
        alpha = (f and tonumber(f.alpha)) or d.alpha,
    }
end

C.Color = function(role)
    local p = C.Palettes[C.FontSettings().palette]
    return p[role] or p.text
end

C.Paint = function(fs, role)
    if not fs then return end
    local c = C.Color(role)
    fs:SetTextColor(c[1], c[2], c[3])
    fs.__gonkRole, fs.__gonkPainted = role, c
    return fs
end

local restyleHooks = {}
C.OnRestyle = function(fn) restyleHooks[#restyleHooks + 1] = fn end

local function SameColor(fs, c)
    local ok, r, g, b = pcall(fs.GetTextColor, fs)
    local API = ns.API
    if not (ok and API.IsSafeNumber(r) and API.IsSafeNumber(g) and API.IsSafeNumber(b)) then return false end
    return math.abs(r - c[1]) < 0.01 and math.abs(g - c[2]) < 0.01 and math.abs(b - c[3]) < 0.01
end

C.SetFont = function(obj, size, k)
    local set = C.FontSettings()
    local style = C.FontStyles[set.style]
    local px = math.max(10, C.TextSize(size) + set.size) * (k or 1)
    obj:SetFont(C.FontFaces[set.face].path, px, style.flags)
    obj:SetShadowColor(0, 0, 0, style.shadow > 0 and 1 or 0)
    obj:SetShadowOffset(style.shadow, -style.shadow)
    return px
end

local ALPHABETS = { "roman", "korean", "simplifiedchinese", "traditionalchinese", "russian" }
local families = {}

local function GameFont(alphabet)
    local font = _G.ChatFontNormal
    local part = font and font.GetFontObjectForAlphabet and font:GetFontObjectForAlphabet(alphabet)
    return part and (part:GetFont()) or nil
end

local function Family(path, px, flags)
    local key = ("%s %.1f %s"):format(path, px, flags)
    if families[key] ~= nil then return families[key] end
    local made = false
    if CreateFontFamily and GameFont("simplifiedchinese") then
        local parts = {}
        for i, alphabet in ipairs(ALPHABETS) do
            parts[i] = { alphabet = alphabet, file = i > 1 and GameFont(alphabet) or path, height = px, flags = flags }
        end
        families.count = (families.count or 0) + 1
        local ok, font = pcall(CreateFontFamily, Addon .. "Names" .. families.count, parts)
        made = ok and font or false
    end
    families[key] = made
    return made
end

local function EveryAlphabet(fs, px)
    local set = C.FontSettings()
    local style = C.FontStyles[set.style]
    local font = Family(C.FontFaces[set.face].path, px, style.flags)
    if not font then return end
    local h, v = fs:GetJustifyH(), fs:GetJustifyV()
    local r, g, b, a = fs:GetTextColor()
    fs:SetFontObject(font)
    fs:SetJustifyH(h)
    fs:SetJustifyV(v)
    fs:SetTextColor(r, g, b, a)
    fs:SetShadowColor(0, 0, 0, style.shadow > 0 and 1 or 0)
    fs:SetShadowOffset(style.shadow, -style.shadow)
end

local function ApplyStyle(fs, info)
    pcall(function()
        local px = C.SetFont(fs, info.size, info.k)
        if info.names then pcall(EveryAlphabet, fs, px) end
        fs:SetAlpha(C.FontSettings().alpha * (C.TextSize(info.size) <= C.TEXT.small and SMALL_ALPHA or 1))
    end)
end

C.StyleText = function(fs, size)
    if not fs then return end
    local info = { size = size, names = styled[fs] and styled[fs].names }
    styled[fs] = info
    ApplyStyle(fs, info)
    return fs
end

C.Names = function(fs)
    local info = fs and styled[fs]
    if not info or info.names then return fs end
    info.names = true
    ApplyStyle(fs, info)
    return fs
end

C.TextScale = function(fs, k)
    local info = fs and styled[fs]
    if not info then return end
    info.k = k
    ApplyStyle(fs, info)
end

C.RestyleAll = function()
    for fs, info in pairs(styled) do
        pcall(function()
            ApplyStyle(fs, info)
            if fs.__gonkRole and fs.__gonkPainted and SameColor(fs, fs.__gonkPainted) then
                C.Paint(fs, fs.__gonkRole)
            end
        end)
    end
    for _, fn in ipairs(restyleHooks) do pcall(fn) end
end

C.FontPath = function()
    return C.FontFaces[C.FontSettings().face].path
end

local root
local pending = false

C.HudScale = function()
    local p = ns.db and ns.db.profile
    return math.min(1.2, math.max(0.6, p and tonumber(p.hudScale) or 0.9))
end
local rescaleHooks = {}
C.OnRescale = function(fn) rescaleHooks[#rescaleHooks + 1] = fn end

local function Rescale()
    if not root then return end
    if InCombatLockdown() then pending = true return end
    pending = false
    local d = Data()
    local h = UIParent:GetHeight()
    if not h or h <= 0 then return end
    local s = h / d.height * C.HudScale()
    root:SetScale(s)
    root:SetSize(UIParent:GetWidth() / s, h / s)
    root:ClearAllPoints()
    root:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    for _, fn in ipairs(rescaleHooks) do pcall(fn) end
end

C.SetHudScale = function(v)
    ns.db.profile.hudScale = math.min(1.2, math.max(0.6, v))
    Rescale()
end

C.Root = function()
    if root then return root end
    root = CreateFrame("Frame", Addon .. "Root", UIParent)
    root:SetFrameStrata("LOW")
    Rescale()
    root:RegisterEvent("UI_SCALE_CHANGED")
    root:RegisterEvent("DISPLAY_SIZE_CHANGED")
    root:RegisterEvent("PLAYER_ENTERING_WORLD")
    root:RegisterEvent("PLAYER_REGEN_ENABLED")
    root:SetScript("OnEvent", function(_, event)
        if event ~= "PLAYER_REGEN_ENABLED" or pending then Rescale() end
        if event == "PLAYER_REGEN_ENABLED" then C.MovesAfterCombat() end
    end)
    return root
end

local AX = { LEFT = 0, CENTER = 0.5, RIGHT = 1 }
local AY = { TOP = 0, CENTER = 0.5, BOTTOM = 1 }

C.PIECES = {
    player = { groups = { "PlayerGroup", "PlayerAurasGroup" } },
    target = { groups = { "TargetGroup", "CornerTargetGroup", "TargetAurasGroup" }, with = { split = "player" } },
    playercast = { groups = { "PlayerCastGroup" }, with = { classic = "player", split = "player", corners = "player" } },
    targetcast = { groups = { "TargetCastGroup" }, with = { classic = "target", split = "target", corners = "target", modern = "target", legacy = "target" } },
    reserve = { groups = { "TargetReserveGroup" } },
    focus = { groups = { "FocusGroup" }, with = { classic = "target", split = "player", corners = "player" } },
    tot = { groups = { "TotGroup" }, with = "target" },
    bars = { groups = { "ActionBarGroup" } },
    bar2 = { groups = { "Bar2Group" } },
    bar3 = { groups = { "Bar3Group" } },
    bar5 = { groups = { "Bar5Group" } },
    bar6 = { groups = { "Bar6Group" } },
    bar7 = { groups = { "Bar7Group" } },
    bar8 = { groups = { "Bar8Group" } },
    petbar = { groups = { "PetBarGroup" } },
    stancebar = { groups = { "StanceBarGroup" } },
    totembar = { groups = { "TotemBarGroup" } },
    pet = { groups = { "PetGroup" }, with = { classic = "bars", split = "bars", corners = "bars", plates = "bars", modern = "player", legacy = "player" } },
    extra = { groups = { "ExtraAbilityGroup" } },
    dismount = { groups = { "DismountGroup" } },
    bossdebuffs = { groups = { "BossDebuffGroup" } },
    party = { groups = { "PartyGroup", "PartyAurasGroup" } },
    raid = { groups = { "RaidGroup", "TestRaidGroup" } },
    arena = { groups = { "ArenaGroup", "TestArenaGroup" } },
    bosses = { groups = { "BossGroup" } },
    bossbar = { groups = { "BossBarGroup" } },
    tracker = { groups = { "TrackerGroup" } },
    minimap = { groups = { "MinimapGroup", "XPWheelGroup", "MicroMenuGroup", "HousingGroup" } },
    menu = { groups = { "MenuRowGroup" } },
    sidebar = { groups = { "SideBarGroup" } },
    xpbar = { groups = { "XPBarGroup" } },
    timeline = { groups = { "BossTimelineGroup" } },
    warnings = { groups = { "BossWarningGroup" } },
    meter = { groups = { "DamageMeterGroup" } },
    cooldowns = { groups = { "CooldownGroup" } },
    cooldownbars = { groups = { "CooldownBarGroup" } },
    buffs = { groups = { "AurasGroup" } },
    tooltip = { groups = { "TooltipGroup" } },
    mirror = { groups = { "MirrorGroup" } },
    errors = { groups = { "ErrorsGroup" } },
    loot = { groups = { "LootGroup" } },
    lootfeed = { groups = { "LootFeedGroup" } },
    rolls = { groups = { "LootRollsGroup" } },
    alerts = { groups = { "GameAlertsGroup" } },
    talk = { groups = { "DialogueGroup" } },
    birdy = { groups = { "BirdyDialogueGroup" } },
    padalert = { groups = { "PadAlertGroup" } },
}
local pieceOf, liveGroups = {}, {}
for key, p in pairs(C.PIECES) do
    for _, n in ipairs(p.groups) do pieceOf[n] = key end
end

local liveLayout
C.Drawn = function()
    liveLayout = liveLayout or ns.db and C.Layout()
    return liveLayout or C.Layout()
end
local function Saved(kind, create)
    local p = ns.db and ns.db.profile
    if not p then return end
    liveLayout = liveLayout or C.Layout()
    if create then
        p[kind] = p[kind] or {}
        p[kind][liveLayout] = p[kind][liveLayout] or {}
    end
    return p[kind] and p[kind][liveLayout]
end
local function Moves(create) return Saved("moves", create) end
local liveFree
C.FreeBars = function()
    if liveFree == nil and ns.db then liveFree = C.BarMode() == "stacked" end
    return liveFree or false
end
local function KeyOf(key) return key == "bars" and C.FreeBars() and "rows" or key end
C.Inherit = function(mark, from, keys)
    local p = ns.db and ns.db.profile
    if not p then return end
    liveLayout = liveLayout or C.Layout()
    p.inherited = p.inherited or {}
    local done = p.inherited[liveLayout] or {}
    p.inherited[liveLayout] = done
    if done[mark] then return end
    done[mark] = true
    for _, kind in ipairs({ "moves", "sizes" }) do
        local all = Saved(kind)
        local old = all and all[from]
        for _, key in ipairs(old and keys or {}) do all[key] = all[key] or { unpack(old) } end
    end
end
C.PieceFrom = function(key)
    local w = C.PIECES[key] and C.PIECES[key].with
    if type(w) == "table" then return w[liveLayout or C.Layout()] end
    return w
end
C.PieceLoose = function(key)
    local l = key ~= "target" and Saved("loose")
    return l and l[key] and true or false
end
C.PieceParent = function(key)
    if C.PieceLoose(key) then return end
    return C.PieceFrom(key)
end
C.Move = function(key)
    local m = Moves()
    m = m and m[KeyOf(key)]
    return m and tonumber(m[1]) or 0, m and tonumber(m[2]) or 0
end
C.TotalMove = function(key)
    local x, y = 0, 0
    while key do
        local dx, dy = C.Move(key)
        x, y, key = x + dx, y + dy, C.PieceParent(key)
    end
    return x, y
end
local MIN_SIZE, MAX_SIZE = 0.5, 2
local LOCAL = "LOCAL"
local function Size(key)
    local t = Saved("sizes")
    t = t and t[KeyOf(key)]
    local k = t and tonumber(t[1])
    if not k or k == 1 then return 1 end
    return math.min(MAX_SIZE, math.max(MIN_SIZE, k)), t[2], tonumber(t[3]) or 0, tonumber(t[4]) or 0
end
C.PieceSize = function(key) return (Size(key)) end
C.PieceGroup = function(key)
    for _, n in ipairs(C.PIECES[key].groups) do
        if liveGroups[n] then return liveGroups[n] end
    end
end
C.ParentSize = function(key)
    local k = 1
    key = C.PieceParent(key)
    while key do
        local g = C.PieceGroup(key)
        if not (g and g.place) then k = k * Size(key) end
        key = C.PieceParent(key)
    end
    return k
end
C.Moved = function(key)
    local x, y = C.TotalMove(key)
    return x ~= 0 or y ~= 0 or Size(key) ~= 1 or C.ParentSize(key) ~= 1
end

local function Spot(point)
    local r = C.Root()
    local v = point:match("^TOP") and "TOP" or point:match("^BOTTOM") and "BOTTOM" or "CENTER"
    local h = point:match("LEFT$") and "LEFT" or point:match("RIGHT$") and "RIGHT" or "CENTER"
    return AX[h] * r:GetWidth(), AY[v] * r:GetHeight()
end

local function Change(key)
    local k, tx, ty = 1, 0, 0
    while key do
        local x, y = C.Move(key)
        local own, at, px, py = Size(key)
        if at == LOCAL then own = 1 end
        if own ~= 1 then
            local ax, ay = Spot(at)
            x, y = x + (ax + px) * (1 - own), y + (ay + py) * (1 - own)
        end
        k, tx, ty = own * k, own * tx + x, own * ty + y
        key = C.PieceParent(key)
    end
    return k, tx, ty
end

C.Placed = function(key) return Change(key) end

local function Bare(g)
    local b = g.base
    if not b then return end
    g:SetScale(b.scale)
    g:ClearAllPoints()
    g:SetPoint(b.point, b.rel, b.relPoint, b.x, b.y)
    g.base = nil
end

local function ApplyMove(g)
    if g.place then return g.place() end
    local k, tx, ty = Change(g.piece)
    if g.drift then k, tx, ty = g.drift[1], g.drift[2], g.drift[3] end
    local b = g.base
    if not b then
        if k == 1 and tx == 0 and ty == 0 then return end
        local point, rel, relPoint, x, y = g:GetPoint(1)
        if not point then return end
        b = { point = point, rel = rel, relPoint = relPoint, x = x, y = y, scale = g:GetScale() }
        g.base = b
    end
    local x, y = b.x + tx / b.scale, b.y - ty / b.scale
    if k ~= 1 then
        local ax, ay = Spot(b.relPoint)
        local ox, oy = ax + b.x * b.scale, ay - b.y * b.scale
        x, y = (k * ox + tx - ax) / (b.scale * k), -(k * oy + ty - ay) / (b.scale * k)
    end
    if k == b.k and x == b.atX and y == b.atY then return end
    b.k, b.atX, b.atY = k, x, y
    g:SetScale(b.scale * k)
    g:ClearAllPoints()
    g:SetPoint(b.point, b.rel, b.relPoint, x, y)
end

C.Recast = function(g, fn)
    Bare(g)
    fn(g)
    if g.piece then ApplyMove(g) end
end

local sizeHooks = {}
C.OnPieceSize = function(key, fn)
    sizeHooks[key] = fn
    fn(Size(key))
end

C.LAYOUT_NAMES = { classic = "Classic", split = "Split", corners = "Corners", plates = "Nameplates",
    modern = "Blizzard Modern", legacy = "Blizzard Classic" }

local movesPending
C.ApplyMoves = function()
    movesPending = InCombatLockdown()
    if movesPending then return end
    for _, g in pairs(liveGroups) do ApplyMove(g) end
    for key, fn in pairs(sizeHooks) do fn(Size(key)) end
end
C.MovesAfterCombat = function() if movesPending then C.ApplyMoves() end end

local GLIDE = "pieces"
C.LandPieces = function()
    if not (ns.Panel and ns.Panel.Moving(GLIDE)) then return end
    ns.Panel.Stop(GLIDE)
    for _, g in pairs(liveGroups) do g.drift = nil end
    C.ApplyMoves()
end
C.GlidePieces = function(fn, done)
    C.LandPieces()
    if ns.Panel.still or InCombatLockdown() then
        fn()
        if done then done() end
        return
    end
    local from, any = {}, false
    for _, g in pairs(liveGroups) do
        if not g.place then from[g] = { Change(g.piece) } end
    end
    fn()
    for g, a in pairs(from) do
        local k, x, y = Change(g.piece)
        if k == a[1] and x == a[2] and y == a[3] then from[g] = nil else a.to, any = { k, x, y }, true end
    end
    if not any then
        if done then done() end
        return
    end
    ns.Panel.Tween(GLIDE, 0.28, function(t)
        for g, a in pairs(from) do
            g.drift = nil
            if t < 1 then
                local way = {}
                for i = 1, 3 do way[i] = a[i] + (a.to[i] - a[i]) * t end
                g.drift = way
            end
            ApplyMove(g)
        end
    end, done)
end
C.OnRescale(C.ApplyMoves)
C.SetMove = function(key, x, y, later)
    local m = Moves(true)
    if not m then return end
    m[KeyOf(key)] = (x ~= 0 or y ~= 0) and { x, y } or nil
    if not later then C.ApplyMoves() end
end
C.SetPieceSize = function(key, k, cx, cy)
    local all, g = Saved("sizes", true), C.PieceGroup(key)
    if not (all and g) then return end
    k = math.floor(math.min(MAX_SIZE, math.max(MIN_SIZE, k)) * 100 + 0.5) / 100
    local at = KeyOf(key)
    local t = all[at]
    if k == 1 then
        all[at] = nil
    elseif t then
        t[1] = k
    elseif g.place then
        local s = g:GetScale()
        all[at] = { k, LOCAL, cx / s - (g:GetLeft() - C.Root():GetLeft() / s), cy / s - (C.Root():GetTop() / s - g:GetTop()) }
    else
        local now, tx, ty = Change(key)
        local pivot = g.base and g.base.relPoint or select(3, g:GetPoint(1))
        local ax, ay = Spot(pivot)
        all[at] = { k, pivot, (cx - tx) / now - ax, (cy - ty) / now - ay }
    end
    C.ApplyMoves()
end
C.ChooseLayout = function(name)
    local p = ns.db.profile
    KeepBar(p)
    p.layout = name
    if p.sizes then p.sizes[name] = nil end
    if name == liveLayout then C.ApplyMoves() end
end
C.UseLayout = function(name)
    local p = ns.db.profile
    KeepBar(p)
    p.layout = name
end

local MIN_OPACITY = 20
C.SEEN = { "always", "combat", "target", "mouse", "never" }
local SEEN = {}
for _, v in ipairs(C.SEEN) do SEEN[v] = v ~= "always" end
C.PieceOpacity = function(key)
    local t = Saved("opacity")
    local v = t and tonumber(t[KeyOf(key)])
    return v and math.min(100, math.max(MIN_OPACITY, v)) or 100
end
C.PieceSeen = function(key)
    local t = Saved("seen")
    local v = t and t[KeyOf(key)]
    return SEEN[v] and v or "always"
end
local function Shade(kind, key, v)
    local t = Saved(kind, true)
    if not t then return end
    t[KeyOf(key)] = v
    if ns.Seen then ns.Seen.Refresh() end
end
C.SetPieceOpacity = function(key, v)
    v = math.floor(math.min(100, math.max(MIN_OPACITY, v)) + 0.5)
    Shade("opacity", key, v < 100 and v or nil)
end
C.SetPieceSeen = function(key, v) Shade("seen", key, SEEN[v] and v or nil) end
C.SetPieceLoose = function(key, on)
    local t = Saved("loose", true)
    if not t then return end
    t[key] = on and true or nil
    C.ApplyMoves()
end

C.PIECE_KINDS = { "moves", "sizes", "opacity", "seen", "loose" }
C.PieceChanged = function(key)
    for _, kind in ipairs(C.PIECE_KINDS) do
        local t = Saved(kind)
        if t and t[kind == "loose" and key or KeyOf(key)] ~= nil then return true end
    end
    return false
end
C.ClearPiece = function(key, later)
    for _, kind in ipairs(C.PIECE_KINDS) do
        local t = Saved(kind)
        if t then t[kind == "loose" and key or KeyOf(key)] = nil end
    end
    if later then return end
    C.ApplyMoves()
    if ns.Seen then ns.Seen.Refresh() end
end
C.Rebase = function(key, dx, dy)
    local p = ns.db and ns.db.profile
    local m = Moves()
    if not p then return end
    p.rebased = p.rebased or {}
    local done = p.rebased[liveLayout] or {}
    p.rebased[liveLayout] = done
    if done[key] then return end
    done[key] = true
    local at = m and m[key]
    if at then at[1], at[2] = (tonumber(at[1]) or 0) - dx, (tonumber(at[2]) or 0) - dy end
end
local TOP_DROP = { classic = 56, plates = 56, legacy = 72 }
C.TopDrop = function() return TOP_DROP[C.Layout()] or 0 end
C.Group = function(name, anchor, strata)
    local d = Data()
    local parent = C.Root()
    local f = CreateFrame("Frame", Addon .. name, parent)
    f:SetSize(1, 1)
    local v = anchor:match("^TOP") and "TOP" or anchor:match("^BOTTOM") and "BOTTOM" or "CENTER"
    local h = anchor:match("LEFT$") and "LEFT" or anchor:match("RIGHT$") and "RIGHT" or "CENTER"
    f:SetPoint("TOPLEFT", parent, anchor, -AX[h] * d.width, AY[v] * d.height)
    f.canvasX, f.canvasY = 0, 0
    if strata then f:SetFrameStrata(strata) end
    if pieceOf[name] then
        f.piece, liveGroups[name] = pieceOf[name], f
        ApplyMove(f)
    end
    return f
end

C.Attach = function(g, where)
    Bare(g)
    local scale = g:GetScale()
    g.place = function()
        local point, rel, relPoint, x, y = where()
        if not point then return end
        local mx, my, k, at, px, py = 0, 0, 1, nil, 0, 0
        if g.piece then
            mx, my = C.TotalMove(g.piece)
            k, at, px, py = Size(g.piece)
            if at ~= LOCAL then k, px, py = 1, 0, 0 end
        end
        if g:GetScale() ~= scale * k then g:SetScale(scale * k) end
        g:ClearAllPoints()
        g:SetPoint(point, rel, relPoint, (x + mx / scale + px * (1 - k)) / k, (y - my / scale - py * (1 - k)) / k)
    end
    g.place()
    return g.place
end

C.Shift = function(g, dx, dy, anchor)
    Bare(g)
    if anchor then
        local d = Data()
        local v = anchor:match("^TOP") and "TOP" or anchor:match("^BOTTOM") and "BOTTOM" or "CENTER"
        local h = anchor:match("LEFT$") and "LEFT" or anchor:match("RIGHT$") and "RIGHT" or "CENTER"
        g:ClearAllPoints()
        g:SetPoint("TOPLEFT", C.Root(), anchor, -AX[h] * d.width, AY[v] * d.height)
    end
    local point, rel, relPoint, ox, oy = g:GetPoint(1)
    if not point then return end
    g:ClearAllPoints()
    g:SetPoint(point, rel, relPoint, ox + (dx or 0), oy - (dy or 0))
    if g.piece then ApplyMove(g) end
end

local HUB, UNIT_K = { 960, 846 }, 0.85
local SITES = {
    modern = {
        player = { "BOTTOM", 364, 776, HUB, UNIT_K },
        target = { "BOTTOM", 1556, 776, HUB, UNIT_K },
        targetcast = { "BOTTOM", 1416, 690, "target-cast", 1, true },
        pet = { "BOTTOM", 470, 836, "pet-health-frame" },
        tot = { "BOTTOM", 1300, 842, "tot-health-frame" },
        focus = { "BOTTOM", 1650, 760, "focus-health-frame" },
        party = { "TOPLEFT", 24, 150, { 48, 680 } },
    },
    legacy = {
        player = { "TOPLEFT", 84, 92, HUB, UNIT_K },
        target = { "TOPLEFT", 690, 92, HUB, UNIT_K },
        targetcast = { "TOPLEFT", 553, 294, "target-cast", 1, true },
        pet = { "TOPLEFT", 180, 152, "pet-health-frame" },
        tot = { "TOPLEFT", 446, 162, "tot-health-frame" },
        focus = { "TOPLEFT", 446, 346, "focus-health-frame" },
        party = { "TOPLEFT", 24, 222, { 48, 680 } },
    },
    both = {
        playercast = { "BOTTOM", 960, 806, "player-cast", 1, true },
        buffs = { "TOPRIGHT", -262, -24, { 0, 0 } },
        minimap = { "TOPRIGHT", 0, -660, { 0, 0 } },
        tracker = { "TOPRIGHT", 1530, 400, "tracker-icon" },
        bosses = { "TOPRIGHT", 1664, 400, "boss-1-health" },
        arena = { "TOPRIGHT", 1610, 408, { 1325, 290 } },
        tooltip = { "BOTTOMRIGHT", 1858, 980, { 1872, 690 } },
    },
}
C.Site = function(key)
    local all = SITES[C.Layout()]
    return all and (all[key] or SITES.both[key]) or nil
end
C.SiteBox = function(key, e)
    local s = C.Site(key)
    if not (s and e) then return e end
    local from, k = s[4], s[5] or 1
    if type(from) == "string" then
        local f = C.Get(from)
        if not f then return e end
        from = s[6] and { f.x + f.w / 2, f.y + f.h / 2 } or { f.x, f.y }
    end
    return { x = s[2] + (e.x - from[1]) * k, y = s[3] + (e.y - from[2]) * k, w = (e.w or 0) * k, h = (e.h or 0) * k }, s[1], k
end
C.SiteScale = function(key) return (C.Site(key) or {})[5] or 1 end
C.Seat = function(g, key)
    local s = C.Site(key)
    if not s then return false end
    local origin, anchor, k = C.SiteBox(key, { x = 0, y = 0 })
    if not anchor then return false end
    local d = Data()
    local v = anchor:match("^TOP") and "TOP" or anchor:match("^BOTTOM") and "BOTTOM" or "CENTER"
    local h = anchor:match("LEFT$") and "LEFT" or anchor:match("RIGHT$") and "RIGHT" or "CENTER"
    C.Recast(g, function()
        g:SetScale(k)
        g:ClearAllPoints()
        g:SetPoint("TOPLEFT", C.Root(), anchor, (origin.x - AX[h] * d.width) / k, (AY[v] * d.height - origin.y) / k)
    end)
    return true
end

C.Place = function(region, name, parent, e)
    e = e or C.Get(name)
    if not e then return end
    parent = parent or region:GetParent()
    local px, py = parent.canvasX or 0, parent.canvasY or 0
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", e.x - px, -(e.y - py))
    if e.w and e.w > 0 and e.h and e.h > 0 then
        region:SetSize(e.w, e.h)
    elseif e.w and e.w > 0 then
        region:SetWidth(e.w)
    end
    region.canvasX, region.canvasY = e.x, e.y
    return e
end

C.Frame = function(parent, name, template)
    local f = CreateFrame(template and "Button" or "Frame", nil, parent, template)
    C.Place(f, name, parent)
    return f
end

local function ApplyTexture(tex, key, skin)
    local path, l, r, t, b = C.Texture(key, skin)
    if not path then return false end
    tex:SetTexture(path)
    tex:SetTexCoord(l, r, t, b)
    return true
end
C.ApplyTexture = ApplyTexture

C.QUALITY = {
    [0] = { 0.72, 0.72, 0.72 }, [1] = { 0.96, 0.90, 0.77 }, [2] = { 0.30, 0.90, 0.34 },
    [3] = { 0.30, 0.62, 1.00 }, [4] = { 0.76, 0.42, 1.00 }, [5] = { 1.00, 0.56, 0.12 },
    [6] = { 0.90, 0.80, 0.50 }, [7] = { 0.40, 0.85, 1.00 }, [8] = { 0.40, 0.85, 1.00 },
}

local SLOT, WHITE = "skin/slot_frame", "Interface\\Buttons\\WHITE8X8"
C.Slot = function(owner, size, layer)
    local _, _, _, _, _, art = C.Texture(SLOT)
    local hole = size * ((art and art.rect and art.rect.w) or 0.8) + 2
    local edge = owner:CreateTexture(nil, layer, nil, 0)
    edge:SetSize(hole, hole)
    edge:SetTexture(WHITE)
    local icon = owner:CreateTexture(nil, layer, nil, 2)
    icon:SetSize(hole - 5, hole - 5)
    icon:SetPoint("CENTER", edge, "CENTER")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local frame = owner:CreateTexture(nil, layer, nil, 4)
    frame:SetSize(size, size)
    frame:SetPoint("CENTER", edge, "CENTER")
    C.ApplyTexture(frame, SLOT)
    return edge, icon, frame, hole
end

C.AURA_GAP = 11
C.NAME_EDGE = 3

C.Emblem = function(tex, name, box)
    if not (tex and box) then return false end
    tex:SetTexture(ns.Icons[name])
    tex:SetTexCoord(0, 1, 0, 1)
    C.Place(tex, nil, nil, box)
    if tex.shadow then tex.shadow:SetAlpha(0) end
    return true
end
C.CLASS_EMBLEM = { worldboss = "boss", elite = "elite", rare = "rare", rareelite = "rare" }
C.ClassEmblem = function(tex, cls, box)
    local name = C.CLASS_EMBLEM[cls or ""]
    if not tex then return name and true or false end
    if name then C.Emblem(tex, name, box) end
    tex:SetShown(name and true or false)
    return name and true or false
end

local SHUT = "close_button_x"
C.CloseArt = function(b, size)
    local art = (ns.GetConfig("OptionsArt") or {})[SHUT] or {}
    for _, l in ipairs({ { "base", "ARTWORK", 3 }, { "pushed", "ARTWORK", 4 }, { "hover_add", "HIGHLIGHT", 5 } }) do
        local e, t = art[l[1]], b:CreateTexture(nil, l[2], nil, l[3])
        t:SetTexture(C.SkinTga("options\\" .. SHUT .. "_" .. l[1]))
        if e then t:SetTexCoord(e.l, e.r, e.t, e.b) end
        t:SetSize(size, size)
        t:SetPoint("CENTER")
        if l[1] == "hover_add" then t:SetBlendMode("ADD") end
        if l[1] == "pushed" then
            t:Hide()
            b:HookScript("OnMouseDown", function() t:Show() end)
            b:HookScript("OnMouseUp", function() t:Hide() end)
            b:HookScript("OnHide", function() t:Hide() end)
        end
    end
end

C.CloseButton = function(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size or 26, size or 26)
    C.CloseArt(b, size or 26)
    return b
end

C.NameLeft = function(fs)
    local w, box = fs:GetStringWidth(), fs:GetWidth()
    local j, safe = fs:GetJustifyH(), ns.API.IsSafeNumber
    if safe(w) and safe(box) and box > 0 and w > box then w = box end
    if j == "LEFT" or not safe(w) then return "RIGHT", fs, "LEFT", -3, 0 end
    if j == "RIGHT" then return "RIGHT", fs, "RIGHT", -w - 3, 0 end
    return "RIGHT", fs, "CENTER", -w / 2 - 3, 0
end

C.ShadowAlpha = function()
    local p = ns.db and ns.db.profile
    local v = p and p.shadowAlpha
    return type(v) == "number" and v or 1
end
C.InnerShadowOn = function()
    local p = ns.db and ns.db.profile
    return not (p and p.innerShadow == false)
end

local function PlaceMargin(tex, region, s, dy, grow)
    local w, h = region:GetWidth(), region:GetHeight()
    local g = grow or 0
    tex:SetTexCoord(0, s.u, 0, s.v)
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", region, "TOPLEFT", -s.fx * w - g, s.fy * h + g - (dy or 0))
    tex:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", s.fx * w + g, -s.fy * h - g - (dy or 0))
end

C.PLATE_INSET = 9
local PLATE_EDGE = 22
C.Plate = function(f, frame, edge, inset)
    f.plateEdge, f.plateInset = edge or PLATE_EDGE, inset or C.PLATE_INSET
    local dir = C.SkinFile("")
    local stone = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    stone:SetTexture(dir .. "tooltip_stone.tga")
    f:SetScript("OnSizeChanged", function(_, w, h)
        if not (ns.API.IsSafeNumber(w) and ns.API.IsSafeNumber(h)) or w <= 0 or h <= 0 then return end
        local r = w / h / 2
        local u, v = math.min(1, r) / 2, math.min(1, 1 / r) / 2
        stone:SetTexCoord(0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v)
    end)
    local U, V = { 0, 0.125, 0.875, 1 }, { 0, 0.25, 0.75, 1 }
    local p = {}
    for row = 1, 3 do
        for col = 1, 3 do
            if row ~= 2 or col ~= 2 then
                local t = f:CreateTexture(nil, "BORDER")
                t:SetTexture(dir .. (frame or "tooltip_frame") .. ".tga")
                t:SetTexCoord(U[col], U[col + 1], V[row], V[row + 1])
                p[row * 10 + col] = t
            end
        end
    end
    p[11]:SetPoint("TOPLEFT"); p[13]:SetPoint("TOPRIGHT")
    p[31]:SetPoint("BOTTOMLEFT"); p[33]:SetPoint("BOTTOMRIGHT")
    p[12]:SetPoint("TOPLEFT", p[11], "TOPRIGHT"); p[12]:SetPoint("BOTTOMRIGHT", p[13], "BOTTOMLEFT")
    p[32]:SetPoint("TOPLEFT", p[31], "TOPRIGHT"); p[32]:SetPoint("BOTTOMRIGHT", p[33], "BOTTOMLEFT")
    p[21]:SetPoint("TOPLEFT", p[11], "BOTTOMLEFT"); p[21]:SetPoint("BOTTOMRIGHT", p[31], "TOPRIGHT")
    p[23]:SetPoint("TOPLEFT", p[13], "BOTTOMLEFT"); p[23]:SetPoint("BOTTOMRIGHT", p[33], "TOPRIGHT")
    f.stone, f.corners = stone, { p[11], p[13], p[31], p[33] }
end

C.SizePlate = function(f, k)
    for _, t in ipairs(f.corners) do t:SetSize(f.plateEdge * k, f.plateEdge * k) end
    local i = (f.plateInset - 1) * k
    f.stone:ClearAllPoints()
    f.stone:SetPoint("TOPLEFT", f, "TOPLEFT", i, -i)
    f.stone:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -i, i)
end

C.ShadowSize = function()
    local p = ns.db and ns.db.profile
    local v = p and p.shadowSize
    return type(v) == "number" and v or 4
end
C.PlaceShadow = function(tex, region, s)
    local g = C.ShadowSize()
    PlaceMargin(tex, region, s, g * 0.5, g)
end

C.Shadow = function(owner, region, key, alpha, skin)
    local _, _, _, _, _, t = C.Texture(key, skin)
    if not (t and t.shadow) then return end
    local s = t.shadow
    local tex = owner:CreateTexture(nil, "BACKGROUND", nil, -8)
    tex:SetTexture(MEDIA .. s.path)
    if s.fx then
        C.PlaceShadow(tex, region, s)
        tex.strength = alpha or 1
        tex:SetAlpha(tex.strength * C.ShadowAlpha())
        return tex
    end
    local sx, sy = region:GetWidth() / t.w, region:GetHeight() / t.h
    tex:SetTexCoord(0, (t.w + 2 * s.m) / s.cw, 0, (t.h + 2 * s.m) / s.ch)
    tex:SetPoint("TOPLEFT", region, "TOPLEFT", -s.m * sx, s.m * sy - SHADOW_OFFSET)
    tex:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", s.m * sx, -s.m * sy - SHADOW_OFFSET)
    local small = math.max(region:GetWidth(), region:GetHeight()) < 26
    tex.strength = alpha or (small and 0.7 or 1)
    tex:SetAlpha(tex.strength * C.ShadowAlpha())
    return tex
end

C.BarShadow = function(owner, bar)
    local g = C.ShadowSize()
    local cast = CreateFrame("Frame", nil, owner)
    cast:SetFrameLevel(math.max(0, bar:GetFrameLevel() - 1))
    cast:SetPoint("TOPLEFT", bar, "TOPLEFT", 4 - g, g - 4 - g * 0.5)
    cast:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", g - 4, 4 - g - g * 0.5)
    local tex = C.Long(cast, cast, "xp_track", "shadow_outer", "BACKGROUND", -8)
    if tex then tex:SetAlpha(C.ShadowAlpha()) end
    return tex
end

C.GemShadow = function(gem, size)
    local owner = CreateFrame("Frame", nil, gem)
    owner:SetFrameLevel(math.max(0, gem:GetFrameLevel() - 1))
    owner:SetAllPoints(gem)
    local tex = owner:CreateTexture(nil, "BACKGROUND")
    tex:SetTexture(C.SkinFile("combat\\combo_empty_shadow_outer.tga"))
    local g = C.ShadowSize()
    local m, dy = size * ns.GetConfig("CombatArt").shadow + (g - 4), g * 0.5
    tex:SetPoint("TOPLEFT", gem, "TOPLEFT", -m, m - dy)
    tex:SetPoint("BOTTOMRIGHT", gem, "BOTTOMRIGHT", m, -m - dy)
    tex:SetAlpha(C.ShadowAlpha())
    return tex
end

C.FadeWithShadow = function(tex, alpha)
    tex.faded = alpha
    tex:SetAlpha(alpha)
    local shadow = tex.shadow
    if shadow then shadow:SetAlpha(alpha * (shadow.strength or 1) * C.ShadowAlpha()) end
    if tex.round then tex.round:SetAlpha(alpha * C.ShadowAlpha()) end
end

C.InnerShadow = function(owner, region, key, layer, sub)
    if not (key and C.InnerShadowOn()) then return end
    local path, l, r, t, b = C.Texture(key .. "_innershadow")
    if not path then return end
    local tex = owner:CreateTexture(nil, layer or "OVERLAY", nil, sub or 0)
    tex:SetTexture(path)
    tex:SetTexCoord(l, r, t, b)
    tex:SetAllPoints(region)
    tex:SetAlpha(C.ShadowAlpha())
    return tex
end

C.SELECT_COLOR = { 1, 0.80, 0.28 }
C.Select = function(owner, region, key, grow)
    local _, _, _, _, _, t = C.Texture(key)
    if not (t and t.select) then return end
    local s, g = t.select, grow or 0
    local tex = owner:CreateTexture(nil, "BACKGROUND", nil, -7)
    tex:SetTexture(MEDIA .. s.path)
    if s.fx then
        PlaceMargin(tex, region, s, 0, g)
    else
        local w, h = s.w or t.w, s.h or t.h
        local sx, sy = region:GetWidth() / w, region:GetHeight() / h
        tex:SetTexCoord(0, (w + 2 * s.m) / s.cw, 0, (h + 2 * s.m) / s.ch)
        tex:SetPoint("TOPLEFT", region, "TOPLEFT", -s.m * sx - g, s.m * sy + g)
        tex:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", s.m * sx + g, -s.m * sy - g)
    end
    tex:SetVertexColor(unpack(C.SELECT_COLOR))
    tex:Hide()
    return tex
end

C.THREAT_COLOR = { 1, 0.16, 0.08 }
C.Threat = function(owner, region, key, color)
    local a, b = C.Select(owner, region, key, 2.5), C.Select(owner, region, key, 4)
    if not (a and b) then return end
    for _, t in ipairs({ a, b }) do t:SetVertexColor(unpack(color or C.THREAT_COLOR)) end
    b:SetAlpha(0.55)
    local on = false
    return function(show)
        show = show and true or false
        if show == on then return end
        on = show
        a:SetShown(show); b:SetShown(show)
    end
end

C.Image = function(parent, name, layer, sub, noShadow)
    local e = C.Get(name)
    if not (e and e.tex) then return end
    local tex = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    C.Place(tex, name, parent, e)
    ApplyTexture(tex, e.tex)
    if not noShadow then tex.shadow = C.Shadow(parent, tex, e.tex) end
    return tex
end

C.Text = function(parent, name, layer)
    local e = C.Get(name)
    if not e then return end
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    C.StyleText(fs, e.font or 12)
    C.Paint(fs, "text")
    fs:SetWordWrap(false)
    local px, py = parent.canvasX or 0, parent.canvasY or 0
    local align = e.align or "LEFT"
    fs:SetJustifyH(align == "CENTER" and "CENTER" or align == "RIGHT" and "RIGHT" or "LEFT")
    fs:SetJustifyV("TOP")
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", e.x - px, -(e.y - py + (e.font or 12) * 0.1))
    if e.w and e.w > 0 then fs:SetWidth(e.w) end
    if e.text then fs:SetText(e.text) end
    if name:find("%-name") then C.Names(fs) end
    return fs
end

local EMPTY_DARK, EMPTY_ALPHA, FILL_ALPHA = 0.13, 0.90, 1
C.Bar = function(parent, name)
    local holder = C.Frame(parent, name)
    if not holder then return end
    holder.frameTex = C.Image(holder, name .. "-frame", "ARTWORK", 0)
    local fe = C.Get(name .. "-fill")
    if fe and fe.track then
        local bar = CreateFrame("StatusBar", nil, holder)
        bar:SetFrameLevel(holder:GetFrameLevel() + 1)
        C.Place(bar, nil, holder, fe.track)
        local path = C.Texture(fe.fillTex)
        if path then bar:SetStatusBarTexture(path) end
        if not fe.reverse then
            local t = bar:GetStatusBarTexture()
            if t then t:SetAlpha(FILL_ALPHA) end
        end
        if fe.reverse then
            bar:SetReverseFill(true)
            local barTex = bar:GetStatusBarTexture()
            barTex:SetAlpha(0)
            local clip = CreateFrame("Frame", nil, bar)
            clip:SetClipsChildren(true)
            clip:SetPoint("TOPLEFT", barTex, "TOPLEFT")
            clip:SetPoint("BOTTOMRIGHT", barTex, "BOTTOMRIGHT")
            local inner = CreateFrame("Frame", nil, clip)
            inner:SetAllPoints(bar)
            local art = inner:CreateTexture(nil, "ARTWORK")
            art:SetAllPoints(inner)
            if path then art:SetTexture(path) end
            art:SetAlpha(FILL_ALPHA)
            bar.art = art
            hooksecurefunc(bar, "SetStatusBarColor", function(_, r, g, b, a)
                art:SetVertexColor(r, g, b, a or 1)
            end)
            hooksecurefunc(bar, "SetStatusBarTexture", function(_, file)
                if type(file) == "string" then art:SetTexture(file) end
                local t = bar:GetStatusBarTexture()
                if t then t:SetAlpha(0) end
            end)
        end
        if path then
            local bg = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
            bg:SetAllPoints(bar)
            bg:SetTexture(path)
            local function Dark(r, g, b)
                local ok = pcall(function()
                    bg:SetVertexColor(r * EMPTY_DARK, g * EMPTY_DARK, b * EMPTY_DARK, EMPTY_ALPHA)
                end)
                if not ok then bg:SetVertexColor(0.16, 0.14, 0.12, EMPTY_ALPHA) end
            end
            Dark(1, 1, 1)
            hooksecurefunc(bar, "SetStatusBarColor", function(_, r, g, b) Dark(r, g, b) end)
            bar.emptyBg = bg
        end
        local c = fe.color or { 1, 1, 1 }
        C.SetFillColor(bar, c[1], c[2], c[3])
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(1)
        local shadeLayer = CreateFrame("Frame", nil, bar)
        shadeLayer:SetAllPoints(bar)
        shadeLayer:SetFrameLevel(bar:GetFrameLevel() + 4)
        local frameKey = (C.Get(name .. "-frame") or {}).tex
        local shade = holder.frameTex and C.InnerShadow(shadeLayer, holder.frameTex, frameKey, "OVERLAY", 1)
        if not shade then
            shade = shadeLayer:CreateTexture(nil, "OVERLAY", nil, 1)
            if not ApplyTexture(shade, (fe.fillTex or "") .. "_inner") then ApplyTexture(shade, "fx/fill_shade") end
            shade:SetAllPoints(bar)
        end
        bar.shade = shade
        local over = holder.frameTex and frameKey and C.Texture(frameKey .. "_over")
        if over then
            local overLayer = CreateFrame("Frame", nil, bar)
            overLayer:SetAllPoints(bar)
            overLayer:SetFrameLevel(bar:GetFrameLevel() + 5)
            local tex = overLayer:CreateTexture(nil, "BACKGROUND")
            ApplyTexture(tex, frameKey .. "_over")
            tex:SetAllPoints(holder.frameTex)
            bar.over = tex
        end
        local cut = CreateFrame("Frame", nil, bar)
        cut:SetAllPoints(bar)
        cut:SetFrameLevel(bar:GetFrameLevel() + 4)
        cut:SetClipsChildren(true)
        bar.cut = cut
        local cutArt = CreateFrame("Frame", nil, cut)
        cutArt:SetAllPoints(cut)
        local edge = bar:GetStatusBarTexture()
        if edge then
            local a, b, dir = "LEFT", "RIGHT", 1
            if fe.reverse then a, b, dir = "RIGHT", "LEFT", -1 end
            local line = cutArt:CreateTexture(nil, "OVERLAY", nil, 1)
            line:SetColorTexture(0, 0, 0, 0.85)
            line:SetPoint("TOP" .. a, edge, "TOP" .. b, 0, 0)
            line:SetPoint("BOTTOM" .. a, edge, "BOTTOM" .. b, 0, 0)
            line:SetWidth(1.5)
            local fade = cutArt:CreateTexture(nil, "OVERLAY", nil, 0)
            fade:SetColorTexture(1, 1, 1, 1)
            local dark, clear = CreateColor(0, 0, 0, 0.6), CreateColor(0, 0, 0, 0)
            fade:SetGradient("HORIZONTAL", dir == 1 and dark or clear, dir == 1 and clear or dark)
            fade:SetPoint("TOP" .. a, edge, "TOP" .. b, 0, 0)
            fade:SetPoint("BOTTOM" .. a, edge, "BOTTOM" .. b, 0, 0)
            fade:SetWidth(8)
            if path then
                local mask = cutArt:CreateMaskTexture()
                mask:SetTexture(path, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                mask:SetAllPoints(bar)
                line:AddMaskTexture(mask)
                fade:AddMaskTexture(mask)
            end
        end
        bar.baseColor = c
        holder.bar = bar
    end
    local te = C.Get(name .. "-text")
    if te then
        local layer = CreateFrame("Frame", nil, holder)
        layer:SetAllPoints(holder)
        layer:SetFrameLevel(holder:GetFrameLevel() + 6)
        layer.canvasX, layer.canvasY = holder.canvasX, holder.canvasY
        holder.text = C.Text(layer, name .. "-text")
        holder.textLayer = layer
    end
    return holder
end

local HEAL_COLOR, SHIELD_COLOR, SHIELD_EDGE = { 0.62, 1, 0.50 }, { 0.66, 0.88, 1 }, { 0, 0, 0, 0.85 }
C.AddShield = function(bar)
    if not bar or bar.extra then return end
    local edge = bar:GetStatusBarTexture()
    if not edge then return end
    local src = bar.art or edge
    local path, reverse = src:GetTexture(), bar:GetReverseFill() and true or false
    local near, far = "LEFT", "RIGHT"
    if reverse then near, far = far, near end
    local clip = CreateFrame("Frame", nil, bar)
    clip:SetAllPoints(bar.cut or bar)
    clip:SetFrameLevel(bar:GetFrameLevel() + 3)
    clip:SetClipsChildren(true)
    local function Shape(owner, tex)
        if not path then return end
        local mask = owner:CreateMaskTexture()
        mask:SetTexture(path, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(bar)
        tex:AddMaskTexture(mask)
    end
    local function Layer(color, back)
        local b = CreateFrame("StatusBar", nil, clip)
        b:SetFrameLevel(clip:GetFrameLevel())
        b:SetSize(bar:GetWidth(), bar:GetHeight())
        b:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        b:SetReverseFill(reverse ~= (back or false))
        b:SetMinMaxValues(0, 1)
        b:SetValue(0)
        local t = b:GetStatusBarTexture()
        t:SetAlpha(0)
        local window = CreateFrame("Frame", nil, b)
        window:SetFrameLevel(b:GetFrameLevel())
        window:SetClipsChildren(true)
        window:SetPoint("TOPLEFT", t, "TOPLEFT")
        window:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT")
        local inner = CreateFrame("Frame", nil, window)
        inner:SetFrameLevel(b:GetFrameLevel())
        inner:SetAllPoints(bar)
        local art = inner:CreateTexture(nil, "ARTWORK")
        art:SetAllPoints(inner)
        art:SetTexture(path or "Interface\\Buttons\\WHITE8X8")
        art:SetVertexColor(color[1], color[2], color[3])
        return b, t
    end
    local function Edge(b, t, side)
        local box = CreateFrame("Frame", nil, b)
        box:SetFrameLevel(b:GetFrameLevel())
        box:SetClipsChildren(true)
        box:SetPoint("TOPLEFT", t, "TOPLEFT")
        box:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT")
        local line = box:CreateTexture(nil, "OVERLAY")
        line:SetColorTexture(SHIELD_EDGE[1], SHIELD_EDGE[2], SHIELD_EDGE[3], SHIELD_EDGE[4])
        line:SetPoint("TOP" .. side, box, "TOP" .. side)
        line:SetPoint("BOTTOM" .. side, box, "BOTTOM" .. side)
        line:SetWidth(1.5)
        Shape(box, line)
        return box
    end
    local function After(b, tex)
        b:SetPoint("TOP" .. near, tex, "TOP" .. far)
        b:SetPoint("BOTTOM" .. near, tex, "BOTTOM" .. far)
    end
    local x = { clip = clip }
    local healTex, shieldTex, overTex
    x.heal, healTex = Layer(HEAL_COLOR)
    After(x.heal, edge)
    x.shield, shieldTex = Layer(SHIELD_COLOR)
    After(x.shield, healTex)
    x.shieldEdge = Edge(x.shield, shieldTex, far)
    x.over, overTex = Layer(SHIELD_COLOR, true)
    x.over:SetAllPoints(bar)
    x.overEdge = Edge(x.over, overTex, near)
    x.over:SetAlpha(0)
    bar.extra = x
end

local TRAIL_COLOR, TRAIL_WAIT = { 1, 0.86, 0.62, 0.6 }, 0.3
local function BuildTrail(bar, max)
    bar.trail = false
    local edge = bar:GetStatusBarTexture()
    if not edge then return end
    local path, reverse = (bar.art or edge):GetTexture(), bar:GetReverseFill() and true or false
    local box = CreateFrame("Frame", nil, bar)
    box:SetFrameLevel(bar:GetFrameLevel() + 1)
    box:SetClipsChildren(true)
    if reverse then
        box:SetPoint("TOPLEFT", bar, "TOPLEFT")
        box:SetPoint("BOTTOMRIGHT", edge, "BOTTOMLEFT")
    else
        box:SetPoint("TOPLEFT", edge, "TOPRIGHT")
        box:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
    end
    local b = CreateFrame("StatusBar", nil, box)
    b:SetFrameLevel(box:GetFrameLevel())
    b:SetAllPoints(bar)
    b:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    b:SetReverseFill(reverse)
    b:SetStatusBarColor(TRAIL_COLOR[1], TRAIL_COLOR[2], TRAIL_COLOR[3], TRAIL_COLOR[4])
    if path then
        local mask = b:CreateMaskTexture()
        mask:SetTexture(path, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(bar)
        b:GetStatusBarTexture():AddMaskTexture(mask)
    end
    b:SetMinMaxValues(0, max)
    b:SetValue(bar:GetValue())
    local t = { bar = b }
    t.Step = function()
        t.wait = nil
        b:SetValue(t.cur, ns.API.EASED)
    end
    bar.trail = t
    return t
end

C.Trail = function(bar, cur, max, live)
    local t = bar.trail
    if not live then
        if not t then return end
        t.cur = cur
        t.bar:SetMinMaxValues(0, max)
        t.bar:SetValue(cur)
        return
    end
    if t == nil then t = BuildTrail(bar, max) end
    if not t then return end
    t.cur = cur
    t.bar:SetMinMaxValues(0, max)
    if t.wait then return end
    t.wait = true
    C_Timer.After(TRAIL_WAIT, t.Step)
end

C.Pop = function(region, from, time, delay)
    local pop = region.gkPop
    if not pop then
        pop = region:CreateAnimationGroup()
        pop.scale = pop:CreateAnimation("Scale")
        pop.scale:SetOrigin("CENTER", 0, 0)
        pop.scale:SetSmoothing("OUT")
        region.gkPop = pop
    end
    pop:Stop()
    pop.scale:SetScaleFrom(from, from)
    pop.scale:SetScaleTo(1, 1)
    pop.scale:SetDuration(time)
    pop.scale:SetStartDelay(delay or 0)
    pop:Play()
end

C.Flare = function(region, to, time, delay)
    local flare = region.gkFlare
    if not flare then
        flare = region:CreateAnimationGroup()
        flare.fade = flare:CreateAnimation("Alpha")
        flare.fade:SetSmoothing("OUT")
        region.gkFlare = flare
    end
    flare:Stop()
    flare.fade:SetFromAlpha(1)
    flare.fade:SetToAlpha(to)
    flare.fade:SetDuration(time)
    flare.fade:SetStartDelay(delay or 0)
    flare:Play()
end

C.Feel = function(b, step)
    local run, at, push, over, down = CreateFrame("Frame", nil, b), 0, 0, false, false
    run:Hide()
    run:SetScript("OnUpdate", function(_, el)
        local off = b.off or b.IsEnabled and not b:IsEnabled()
        local x, y = over and not off and 1 or 0, down and not off and 1 or 0
        at = at + (x - at) * math.min(1, el * 18)
        push = push + (y - push) * math.min(1, el * 30)
        if math.abs(x - at) < 0.01 and math.abs(y - push) < 0.01 then
            at, push = x, y
            run:Hide()
        end
        step(at, push)
    end)
    local function Set(o, d)
        over, down = o, d
        run:Show()
    end
    b:HookScript("OnEnter", function() Set(true, down) end)
    b:HookScript("OnLeave", function() Set(false, false) end)
    b:HookScript("OnMouseDown", function(_, key) Set(over, key == nil or key == "LeftButton") end)
    b:HookScript("OnMouseUp", function() Set(over, false) end)
    b:HookScript("OnHide", function()
        over, down, at, push = false, false, 0, 0
        run:Hide()
        step(0, 0)
    end)
    step(0, 0)
    b.Feel = function(on) Set(on and true or false, false) end
end

C.ArtFeel = function(b, widget, base)
    local lit = C.Long(b, b, widget, "base", "ARTWORK", 1)
    if lit then lit:SetBlendMode("ADD") end
    C.Feel(b, function(at, push)
        local v, fs = 1 - 0.24 * push, b.label or b.text
        if lit then lit:SetAlpha(0.5 * at * (1 - 0.7 * push)) end
        if base then base:SetVertexColor(v, v, v) end
        if fs then fs:SetPoint("CENTER", 0, -1.5 * push) end
    end)
    b:HookScript("OnMouseUp", function()
        if not b.off and b:IsEnabled() and b:IsMouseOver() then C.Pop(b, 0.95, 0.18) end
    end)
end

C.FILL_GAIN = 1.22
C.FILL_SAT = 0.84
C.FillColor = function(r, g, b)
    local k, l = C.FILL_GAIN, (r + g + b) / 3
    local function f(v) return math.max(0, math.min(1, (l + (v - l) * C.FILL_SAT) * k)) end
    return f(r), f(g), f(b)
end
C.SetFillColor = function(bar, r, g, b)
    bar:SetStatusBarColor(C.FillColor(r, g, b))
end

local CLASS_FILL = {
    WARRIOR     = { 0.56, 0.44, 0.31 },
    PALADIN     = { 0.62, 0.34, 0.46 },
    HUNTER      = { 0.42, 0.55, 0.24 },
    ROGUE       = { 0.66, 0.63, 0.30 },
    PRIEST      = { 0.58, 0.57, 0.54 },
    DEATHKNIGHT = { 0.55, 0.08, 0.15 },
    SHAMAN      = { 0.03, 0.36, 0.62 },
    MAGE        = { 0.18, 0.52, 0.62 },
    WARLOCK     = { 0.38, 0.36, 0.66 },
    MONK        = { 0.05, 0.56, 0.37 },
    DRUID       = { 0.66, 0.33, 0.05 },
    DEMONHUNTER = { 0.42, 0.14, 0.56 },
    EVOKER      = { 0.13, 0.42, 0.34 },
}
C.ClassFill = function(unit)
    local ok, _, class = pcall(UnitClass, unit)
    if not (ok and ns.API.IsSafeString(class)) then return end
    return C.ClassFillOf(class)
end
C.ClassFillOf = function(class)
    if CLASS_FILL[class] then return CLASS_FILL[class] end
    local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if cc then return { cc.r * 0.65, cc.g * 0.65, cc.b * 0.65 } end
end

C.PaintClass = function(fs, unit)
    return (pcall(function()
        local _, class = UnitClass(unit)
        local c
        if ns.API.IsSafeString(class) then c = RAID_CLASS_COLORS[class] else c = C_ClassColor.GetClassColor(class) end
        fs:SetTextColor(c.r, c.g, c.b)
    end))
end

C.Tint = function(fillName)
    local fe = C.Get(fillName)
    return fe and fe.color
end
