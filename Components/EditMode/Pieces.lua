local _, ns = ...

local M = ns:NewModule("EditMode")
M.label = "Edit Mode (move, resize and hide the pieces of the HUD)"
M.defaults = { profile = { snap = true, grid = false, gridSize = 60 } }

local C = ns.Canvas
local Kit = {}
M.Kit = Kit

local QUIET = { reserve = true, warnings = true, buffs = true, tooltip = true, mirror = true, loot = true, lootfeed = true,
    rolls = true, alerts = true, talk = true, birdy = true, padalert = true, errors = true, extra = true,
    cooldowns = true, cooldownbars = true }
local FOES = { boss = true, raid = true, all = true }
local ONLY = { party = { party = true, boss = true, arena = true }, raid = { raid = true, all = true }, arena = { arena = true },
    bosses = FOES, bossbar = FOES, timeline = FOES, warnings = FOES }

local function Mod(name)
    local m = ns:GetModule(name, true)
    return m and m:IsEnabled() and m or nil
end

local function Named(...)
    local names = { ... }
    return function()
        local list = {}
        for _, n in ipairs(names) do list[#list + 1] = _G[n] end
        return list
    end
end
local function Cast(key)
    return function()
        local cb = Mod("CastBar")
        return { cb and cb.db.profile.castStyle == "bar" and cb[key] or nil }
    end
end
local function Bars()
    local ab = Mod("ActionBars")
    return ab and ab.rows and ab or nil
end
local function Row(key, name)
    return function()
        local ab = Bars()
        local s = ab and ab.Shape(key)
        return { s and s.on and _G[name] or nil }
    end
end
local function PlayerLabel() return C.PieceParent("target") and "You and your target" or "Your frame" end

local PIECES = {
    { key = "player", label = PlayerLabel, frames = Named("GonkastUIPlayerFrame") },
    { key = "target", label = "Target", frames = function()
        return C.PieceParent("target") and {} or { _G.GonkastUITargetFrame }
    end },
    { key = "reserve", label = "Target out of view", frames = Named("GonkastUITargetReserve") },
    { key = "playercast", label = "Your cast bar", frames = Cast("player") },
    { key = "targetcast", label = "Target cast bar", frames = Cast("target") },
    { key = "focus", label = "Focus", frames = Named("GonkastUIFocusFrame") },
    { key = "tot", label = "Target of target", frames = Named("GonkastUIToTFrame") },
    { key = "bars", label = function() return C.FreeBars() and "Action bar 1" or "Action bars" end, frames = function()
        return C.FreeBars() and { _G.GonkastUIActionBar } or { _G.GonkastUIActionBar, _G.GonkastUIPetBar, _G.GonkastUIStanceBar, _G.GonkastUITotemBar }
    end },
    { key = "bar2", label = "Action bar 2", frames = Row("bar2", "GonkastUIActionBar2") },
    { key = "bar3", label = "Action bar 3", frames = Row("bar3", "GonkastUIActionBar3") },
    { key = "sidebar", label = function() return C.FreeBars() and "Action bar 4" or "Side bar" end, frames = Row("sidebar", "GonkastUISideBar") },
    { key = "bar5", label = "Action bar 5", frames = Row("bar5", "GonkastUIActionBar5") },
    { key = "bar6", label = "Action bar 6", frames = Row("bar6", "GonkastUIActionBar6") },
    { key = "bar7", label = "Action bar 7", frames = Row("bar7", "GonkastUIActionBar7") },
    { key = "bar8", label = "Action bar 8", frames = Row("bar8", "GonkastUIActionBar8") },
    { key = "petbar", label = "Pet bar", frames = Row("petbar", "GonkastUIPetBar") },
    { key = "stancebar", label = "Stance bar", frames = Row("stancebar", "GonkastUIStanceBar") },
    { key = "totembar", label = "Totem bar", frames = Row("totembar", "GonkastUITotemBar") },
    { key = "pet", label = "Pet", frames = Named("GonkastUIPetFrame") },
    { key = "extra", label = "Extra and zone buttons", frames = function()
        local ab = Mod("ActionBars")
        return { ab and ab.extraAnchor or nil }
    end },
    { key = "dismount", label = "Dismount button", frames = Named("GonkastUIDismount") },
    { key = "bossdebuffs", label = "Boss debuffs on you", frames = Named("GonkastUIBossDebuffs") },
    { key = "party", label = "Party", frames = Named("GonkastUIPartyFrame1", "GonkastUIPartyFrame2", "GonkastUIPartyFrame3", "GonkastUIPartyFrame4") },
    { key = "raid", label = "Raid", box = function()
        local uf = Mod("UnitFrames")
        if not (uf and uf.raidHolder) then return end
        local x, y = uf.RaidSpot(1, 4)
        local x2 = uf.RaidSpot(4, 4)
        local e = C.Get("raid-health")
        local y2 = select(2, uf.RaidSpot(4, 4))
        return { x = x, y = y - 18, w = x2 + e.w - x, h = 18 + y2 - y + 4 * uf.RAID_STEP + e.h }
    end },
    { key = "arena", label = "Arena enemies", box = function()
        local uf = Mod("UnitFrames")
        local u = uf and uf.arena
        if not u or not u[3] then return end
        local a, b = u[1].button, u[3].button
        local w, h = a:GetSize()
        local step = (a:GetTop() - b:GetTop()) / 2
        local g = uf.arenaGroup
        return { x = a:GetLeft() - g:GetLeft() - 80, y = g:GetTop() - a:GetTop() - 18, w = w + 127, h = 18 + 2 * step + h + 46 }
    end },
    { key = "bosses", label = "Bosses", frames = Named("GonkastUIBossFrame1", "GonkastUIBossFrame2", "GonkastUIBossFrame3", "GonkastUIBossFrame4", "GonkastUIBossFrame5") },
    { key = "bossbar", label = "Boss bar", frames = Named("GonkastUIBossBar") },
    { key = "tracker", label = "Quest tracker", box = function()
        if not Mod("Tracker") then return end
        local i, n = C.Get("tracker-icon"), C.Get("tracker-focus-line-1-count")
        local right = n and n.x + (n.w or 54) or 320
        return { x = i.x - 6, y = i.y - 8, w = right - i.x + 12, h = 280 }
    end },
    { key = "xpbar", label = "Experience bar", frames = Named("GonkastUIXPBar") },
    { key = "menu", label = "Menu and bags", frames = function()
        local micro = C.Like() and Mod("MicroMenu")
        local list = { _G.GonkastUIBagRow }
        for _, b in ipairs(micro and micro.buttons or {}) do
            if b:IsShown() then list[#list + 1] = b end
        end
        return list
    end },
    { key = "timeline", label = "Boss timers", frames = function()
        local line = Mod("BossTimeline")
        return { line and line:Frame() or nil }
    end },
    { key = "warnings", label = "Boss warnings", fixed = true, frames = Named("GonkastUIBossWarning1", "GonkastUIBossWarning3") },
    { key = "meter", label = "Damage meter", frames = function()
        local meter = Mod("DamageMeter")
        return { meter and meter:Frame() or nil }
    end },
    { key = "cooldowns", label = "Cooldown wings", frames = function()
        local wings = Mod("Cooldowns")
        return { wings and wings:Frames() or nil }
    end },
    { key = "cooldownbars", label = "Cooldown buff bars", frames = function()
        local wings = Mod("Cooldowns")
        return { wings and select(2, wings:Frames()) or nil }
    end },
    { key = "minimap", label = function() return C.Like() and "Minimap" or "Minimap and menu" end, box = function()
        if not (Mod("Minimap") or Mod("MicroMenu")) then return end
        local a, b, c = C.Get("minimap-ring"), C.Get("micro-character"), C.Get("info-fps")
        local m = C.Get("micro-menu")
        if C.Like() then b, m = nil, nil end
        local x = m and math.min(a.x, m.x) or a.x
        local y = b and math.min(a.y, b.y) or a.y
        return { x = x, y = y, w = a.x + a.w - x, h = c.y + 16 - y }
    end },
    { key = "buffs", label = "Your buffs", frames = Named("GonkastUIAurasHot") },
    { key = "tooltip", label = "Tooltip", frames = function()
        local tt = Mod("Tooltip")
        return { tt and tt.anchor or nil }
    end },
    { key = "mirror", label = "Breath and fatigue", frames = function()
        local m = Mod("MirrorTimers")
        return { m and m.bars and m.bars[1] or nil }
    end },
    { key = "loot", label = "Loot row", frames = Named("GonkastUILootRow") },
    { key = "lootfeed", label = "Loot notices", frames = Named("GonkastUILootFeed") },
    { key = "rolls", label = "Loot rolls", frames = Named("GonkastUILootRolls") },
    { key = "alerts", label = "Achievements and alerts", fixed = true, frames = Named("GonkastUIGameAlerts") },
    { key = "talk", label = "NPC dialogue", frames = function()
        local d = Mod("Dialogue")
        return { d and d.mine and d.npc or nil }
    end },
    { key = "birdy", label = "Birdy's dialogue", frames = function()
        local d = Mod("Dialogue")
        return { d and d.db.profile.birdy and d.birdy or nil }
    end },
    { key = "padalert", label = "Controller notice", frames = function()
        local pad = Mod("PadAlert")
        return { pad and pad:Frame() or nil }
    end },
    { key = "errors", label = "Error messages", box = function()
        local a = _G.UIErrorsFrame and _G.UIErrorsFrame.__gonkAnchor
        local g = a and a:GetParent()
        if not g then return end
        return { x = a:GetLeft() - g:GetLeft() - 170, y = g:GetTop() - a:GetTop(), w = 340, h = 40 }
    end },
}

local function Scene()
    local test = Mod("TestMode")
    return test and (test.scene or "off")
end

local function InScene(key)
    local scene, uf = Scene(), Mod("UnitFrames")
    if not scene then return true end
    if key == "tracker" and C.Like() then
        return not (scene == "arena" or FOES[scene] or uf and uf.SideFoes and uf.SideFoes())
    end
    local only = ONLY[key]
    if not only or only[scene] then return true end
    if scene ~= "off" then return false end
    if key == "raid" then return IsInRaid() and true or false end
    if key == "party" then return IsInGroup() and not IsInRaid() end
    return false
end

local function Quiet(def)
    if QUIET[def.key] then return true end
    if def.key == "target" and (Scene() or "off") ~= "off" then return false end
    if not def.frames then return false end
    for _, f in ipairs(def.frames()) do
        if f:IsVisible() then return false end
    end
    return true
end

local function Rect(f)
    local ok, l, b, w, h = pcall(f.GetRect, f)
    local API, root = ns.API, C.Root()
    if not (ok and API.IsSafeNumber(l) and API.IsSafeNumber(b) and API.IsSafeNumber(w) and API.IsSafeNumber(h)) then return end
    local k = f:GetEffectiveScale() / root:GetEffectiveScale()
    local x0, y0 = root:GetLeft(), root:GetTop()
    return l * k - x0, y0 - (b + h) * k, (l + w) * k - x0, y0 - b * k
end

local function PieceBox(def, g)
    local k = g:GetScale()
    if def.box then
        local b = def.box()
        if not b then return end
        return b.x * k, b.y * k, b.w * k, b.h * k
    end
    local gx, gy = Rect(g)
    if not gx then return end
    local x0, y0, x1, y1
    for _, f in ipairs(def.frames()) do
        local l, t, r, b = Rect(f)
        if l then
            x0, y0 = math.min(x0 or l, l), math.min(y0 or t, t)
            x1, y1 = math.max(x1 or r, r), math.max(y1 or b, b)
        end
    end
    if x0 then return x0 - gx, y0 - gy, x1 - x0, y1 - y0 end
end

local ICON = "Interface\\Icons\\"
local SAMPLES = {
    reserve = { lines = { { "Dungeon boss", 14, "title" }, { "78%", 13, "text" } } },
    warnings = { lines = { { "Shadow Bolt on you!", 26, "title" }, { "Move away from the others", 16, "text" } } },
    buffs = { icons = { "Spell_Holy_WordFortitude", "Spell_Nature_Regeneration", "Spell_Holy_MagicalSentry", "Spell_Nature_Bloodlust" } },
    tooltip = { plate = true, lines = { { "Den Grunt", 14, "title" }, { "Level 62 Orc", 13, "text" }, { "Health 72%", 13, "text" } } },
    mirror = { lines = { { "Breath  0:48", 13, "text" } }, bar = 0.8 },
    loot = { icons = { "INV_Misc_Coin_01", "INV_Sword_04", "INV_Potion_54" } },
    lootfeed = { icons = { "INV_Sword_04" }, lines = { { "Worn Sword", 13, "title" }, { "Looted", 13, "sub" } } },
    rolls = { icons = { "INV_Helmet_03" }, lines = { { "Iron Helm", 13, "title" }, { "Need, greed or pass", 13, "sub" } } },
    alerts = { plate = true, icons = { "INV_Misc_Note_01" }, lines = { { "Achievement earned", 14, "title" } } },
    talk = { lines = { { "Welcome, traveler. What brings you here?", 16, "text" } } },
    birdy = { lines = { { "Look over there!", 14, "text" } } },
    padalert = { lines = { { "Controller connected", 14, "title" } } },
    errors = { lines = { { "Out of range", 16, "title" } } },
    extra = { icons = { "Spell_Fire_FlameBolt" } },
}
local SAMPLE_ICON, SAMPLE_GAP = 34, 4

local function MakeSample(o)
    local it = SAMPLES[o.key]
    if not it then return end
    local f = CreateFrame("Frame", nil, o)
    local icons = it.icons and #it.icons * (SAMPLE_ICON + SAMPLE_GAP) - SAMPLE_GAP or 0
    local w, h = 0, 0
    local x = icons > 0 and it.lines and icons + 8 or 0
    for _, line in ipairs(it.lines or {}) do
        local fs = f:CreateFontString(nil, "OVERLAY")
        C.StyleText(fs, line[2])
        C.Paint(fs, line[3])
        fs:SetText(line[1])
        fs:SetPoint(x > 0 and "TOPLEFT" or "TOP", f, x > 0 and "TOPLEFT" or "TOP", x, -h)
        w, h = math.max(w, fs:GetStringWidth() or 0), h + line[2] + 5
    end
    if it.bar then
        local back, fill = f:CreateTexture(nil, "BACKGROUND"), f:CreateTexture(nil, "ARTWORK")
        back:SetColorTexture(0.05, 0.04, 0.03, 0.9)
        fill:SetColorTexture(0.2, 0.42, 0.62, 1)
        back:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -h)
        back:SetSize(w, 6)
        fill:SetPoint("LEFT", back, "LEFT", 0, 0)
        fill:SetSize(w * it.bar, 6)
        h = h + 6
    end
    for i, name in ipairs(it.icons or {}) do
        local icon, rim = f:CreateTexture(nil, "ARTWORK", nil, 1), f:CreateTexture(nil, "ARTWORK", nil, 2)
        rim:SetSize(SAMPLE_ICON, SAMPLE_ICON)
        rim:SetPoint("TOPLEFT", f, "TOPLEFT", (i - 1) * (SAMPLE_ICON + SAMPLE_GAP), 0)
        C.ApplyTexture(rim, "skin/04_square_frame")
        icon:SetTexture(ICON .. name)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetSize(SAMPLE_ICON * 0.74, SAMPLE_ICON * 0.74)
        icon:SetPoint("CENTER", rim, "CENTER", 0, 0)
    end
    f:SetSize(math.max(1, x + w, icons), math.max(h, icons > 0 and SAMPLE_ICON or 1))
    f:SetPoint("CENTER", o, "CENTER", 0, 0)
    if it.plate then
        local back = CreateFrame("Frame", nil, f)
        back:SetPoint("TOPLEFT", f, "TOPLEFT", -14, 12)
        back:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 14, -10)
        back:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
        C.Plate(back)
        C.SizePlate(back, 1)
    end
    return f
end

local function Sample(o, on)
    if on and o.key == "buffs" and C.Layout() == "corners" then return true end
    if on and not o.sample then o.sample = MakeSample(o) end
    if o.sample then o.sample:SetShown(on) end
    return on and o.sample ~= nil
end

local COLUMN = {
    { "You and your target", "character", { "player", "playercast", "pet", "target", "targetcast", "tot", "focus", "reserve", "buffs", "cooldowns", "cooldownbars" } },
    { "Group and enemies", "guild", { "party", "raid", "arena", "bosses", "bossbar", "timeline", "warnings", "bossdebuffs" } },
    { "Action bars", "combat", { "bars", "bar2", "bar3", "sidebar", "bar5", "bar6", "bar7", "bar8", "petbar", "stancebar", "totembar", "extra", "dismount" } },
    { "Everything else", "tracking", { "minimap", "tracker", "menu", "xpbar", "meter", "tooltip", "loot", "lootfeed", "rolls", "alerts", "talk", "birdy", "mirror", "padalert", "errors" } },
}
local OPTIONS = {
    ["unitframes/you"] = { "player", "playercast", "pet", "target", "targetcast", "tot", "focus", "reserve" },
    ["unitframes/buffs"] = { "buffs" },
    ["unitframes/group"] = { "party", "raid", "arena", "bosses" },
    ["alerts/cooldowns"] = { "cooldowns", "cooldownbars" },
    ["alerts/meter"] = { "meter" },
    ["alerts/alerts"] = { "bossbar", "timeline", "warnings", "bossdebuffs", "mirror", "padalert", "errors" },
    ["actionbars/bars"] = { "bars" },
    ["actionbars/screen"] = { "bar2", "bar3", "sidebar", "bar5", "bar6", "bar7", "bar8", "petbar", "stancebar", "totembar", "extra", "dismount" },
    ["minimap/map"] = { "minimap", "menu", "xpbar" },
    ["minimap/quests"] = { "tracker" },
    ["minimap/dialogue"] = { "talk", "birdy" },
    ["windows/windows"] = { "tooltip" },
    ["windows/loot"] = { "loot", "lootfeed", "rolls", "alerts" },
}
local SOLID = { tooltip = true, alerts = true }

local by = {}
for _, def in ipairs(PIECES) do
    by[def.key] = def
    def.solid = SOLID[def.key]
end
for where, keys in pairs(OPTIONS) do
    for _, key in ipairs(keys) do by[key].where = where end
end

Kit.Name = function(def) return type(def.label) == "function" and def.label() or def.label end
Kit.Bar = function(key)
    for _, bar in ipairs(Bars() and Bars():Bars() or {}) do
        if bar.key == key then return bar end
    end
end
Kit.There = function(key)
    local def = by[key]
    if Kit.Bar(key) then return true end
    local g = def and C.PieceGroup(key)
    return g and PieceBox(def, g) ~= nil or false
end
Kit.PieceRect = function(key)
    local def, g = by[key], C.PieceGroup(key)
    if not (def and g) then return end
    local x, y, w, h = PieceBox(def, g)
    local gx, gy = Rect(g)
    if x and gx then return gx + x, gy + y, gx + x + w, gy + y + h end
end
Kit.FirstScene = function(key)
    local only = ONLY[key]
    for _, scene in ipairs({ "party", "boss", "raid", "arena", "all" }) do
        if only and only[scene] then return scene end
    end
    return "off"
end

Kit.PIECES, Kit.BY, Kit.COLUMN = PIECES, by, COLUMN
Kit.Mod, Kit.Bars, Kit.Scene, Kit.InScene, Kit.Quiet = Mod, Bars, Scene, InScene, Quiet
Kit.Rect, Kit.PieceBox, Kit.Sample = Rect, PieceBox, Sample
