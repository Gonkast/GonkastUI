local _, ns = ...

local M = ns:GetModule("Options")
local C, Kit = ns.Canvas, M.Kit
local Text = Kit.Text
local PX = Kit.MAP_W / Kit.SCREEN
local SHADE = { 0.045, 0.035, 0.025 }

M.INFO = {
    ["Your casts and target's"] = { "cast", "Where you see a spell being cast.\n\n- Separate bar: its own bar, with icon, name and time.\n\n- Fill the health bar: fewer bars on screen." },
    ["Face height"] = { "at:you", "Moves the face up or down inside your portrait and your target's. It changes at once on your screen." },
    ["Face size"] = { "at:you", "Brings the face closer inside your portrait and your target's. It changes at once on your screen." },
    ["Target buffs"] = { "at:target" }, ["Target debuffs"] = { "at:target" },
    ["Raid frames"] = { "raid", "Your raid, in groups of five.\n\n- Off: the game's own raid frames." },
    ["Healers' mana"] = { "raid", "A thin mana bar inside the raid frames, only for the healers.\n\n- It follows the role: if someone changes, it changes.\n\n- It needs Raid frames." },
    ["Shields and incoming heals"] = { "at:you", "Shows on the health bars what a shield will absorb and what a heal will bring back." },
    ["Group alerts"] = { "icon:ready", "Ready checks, invitations and summons, with our art." },
    ["Arena frames"] = { "icon:combat" },
    ["Nameplate settings"] = { "plate", "Sets the game's own nameplate options as we suggest: everyone's nameplates, stacked, and no names twice.\n\n- Off: yours come back." },
    ["Stack enemy nameplates"] = { "stack", "Moves them apart so they don't overlap." },
    ["Space between them"] = { "stack", "How far apart they stay when there are many together." },
    ["Our damage numbers"] = { "numbers", "The numbers that jump out of your enemies.\n\n- Off: the game's own." },
    ["Damage number size"] = { "numbers", "From 70% to 200%. The picture changes with it." },
    ["Smaller experience text"] = { "icon:upgrade", "The experience and honor that float up when you win them." },
    ["Icon size"] = { "plate", "How big the icons over your enemies are, from 70% to 160%.\n\n- The picture changes with it.\n\n- In the Nameplates layout, yours and your target's have their own size." },
    ["Your icon size"] = { "at:you", "Your buffs and debuffs, by your frame.\n\n- It changes at once on your screen." },
    ["Your target's icon size"] = { "at:target", "Over its bar.\n\n- It changes at once on your screen." },
    ["Enemy cast bars"] = { "plate", "What your enemies are casting, under their bar." },
    ["Threat warning"] = { "plate", "The enemy's name warns you in red when it goes for you, or when you lose it as a tank." },
    ["Boss timers"] = { "timers", "A line with what the boss does next. Each ability comes down as its time gets closer.\n\n- Off: the game's own." },
    ["Damage meter"] = { "meter", "The damage and healing of your group.\n\n- It needs the game's own damage meter turned on.\n\n- Off: the game's look." },
    ["Smaller warnings"] = { "icon:dead", "The game's warnings, at 80% of their size: errors, raid warnings and what bosses say." },
    ["Breath and fatigue"] = { "icon:resting" }, ["Controller notice"] = { "icon:controller" },
    ["Menu buttons"] = { "at:Minimap" }, ["House layout"] = { "icon:housing" },
    ["Bags"] = { "icon:bags" }, ["Bank"] = { "icon:bank" }, ["Merchants"] = { "icon:merchant" }, ["Mail"] = { "icon:mailbox" },
    ["World map"] = { "icon:questlog" }, ["Game menu"] = { "icon:menu" }, ["Tooltips"] = { "icon:tracking" },
    ["Honeycomb"] = { "at:Action bars", "Your buttons as a honeycomb by your character.\n\n- Only in the Nameplates layout, without Stacked." },
    ["Use a controller"] = { "icon:controller" }, ["Mouse buttons 4 and 5"] = { "bars:dynamic" },
    ["Conversation camera"] = { "icon:letter" },
    ["Explorer Mode"] = { "icon:eye", "Hides what you choose while you travel. It comes back in combat, with a target and with whatever you pick in What brings it back." },
    ["part:UnitFrames"] = { "at:you" }, ["part:Auras"] = { "at:Buffs" }, ["part:CastBar"] = { "cast" }, ["part:NamePlates"] = { "plate" },
    ["part:ActionBars"] = { "at:Action bars" }, ["part:Radial"] = { "icon:favorites" }, ["part:Minimap"] = { "at:Minimap" },
    ["part:StatusBars"] = { "icon:upgrade" }, ["part:MicroMenu"] = { "at:Minimap" }, ["part:Housing"] = { "icon:housing" },
    ["part:Tracker"] = { "at:Quests" }, ["part:WorldMap"] = { "icon:questlog" }, ["part:GameMenu"] = { "icon:menu" },
    ["part:Bags"] = { "icon:bags" }, ["part:Bank"] = { "icon:bank" }, ["part:Merchant"] = { "icon:merchant" }, ["part:Mail"] = { "icon:mailbox" },
    ["part:Character"] = { "icon:equipment" }, ["part:Loot"] = { "icon:money" }, ["part:Dialogue"] = { "icon:letter" }, ["part:Chat"] = { "at:Chat" },
    ["part:Tooltip"] = { "icon:tracking" }, ["part:GroupAlerts"] = { "icon:ready" }, ["part:MirrorTimers"] = { "icon:resting" }, ["part:PadAlert"] = { "icon:controller" },
}

local W, H = 250, 216

local function Profile(name)
    local m = ns:GetModule(name, true)
    return m and m.db and m.db.profile or {}
end

local function Elements() return (ns.GetConfig("Canvas", C.Skin()) or {}).el or {} end

local function Stage(parent, x, y, s)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(10, 10)
    f:SetScale(s / PX)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", x * PX / s, -y * PX / s)
    return f
end

local function Bar(stage, name, pct, color)
    local el = Elements()
    local f = el[name .. "-frame"]
    if not f then return end
    Kit.DrawBar(stage, C.Skin(), el, name, -f.x, -f.y, pct, color)
    return f, el[name .. "-fill"]
end

local RED, GREEN, GOLD = { 0.62, 0.14, 0.11 }, { 0.27, 0.46, 0.16 }, { 0.8, 0.62, 0.3 }

local function CastIcon(stage, f)
    local icon = Elements()["player-cast-icon"]
    if not (icon and f) then return end
    local t = stage:CreateTexture(nil, "ARTWORK", nil, 3)
    t:SetTexture("Interface\\Icons\\Spell_Fire_FlameBolt")
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t:SetSize(icon.w * 0.8 * PX, icon.h * 0.8 * PX)
    t:SetPoint("TOPLEFT", stage, "TOPLEFT", (icon.x - f.x + icon.w * 0.1) * PX, -(icon.y - f.y + icon.h * 0.1) * PX)
end

local function Icon(area, name)
    local t = area:CreateTexture(nil, "ARTWORK")
    t:SetSize(118, 118)
    t:SetPoint("CENTER")
    C.SetIcon(t, ns.Icons[name] or ns.Icons.unknown)
    C.IconShadow(area, t, "BORDER")
end

local WHERE = {
    you = { "Your frame", "You and your target" }, target = { "Your target", "You and your target" },
}
local function Zoom(area, label, bars)
    local map = CreateFrame("Frame", nil, area)
    map:SetSize(Kit.MAP_W, Kit.MAP_H)
    local bg = map:CreateTexture(nil, "BACKGROUND", nil, -7)
    bg:SetAllPoints(map)
    bg:SetTexture(ns.API.GetMedia("FX\\options_map"))
    local zones, pick = Kit.DrawMap(map, C.Layout(), C.BarFor(C.Layout(), bars or C.BarMode()))
    for _, want in ipairs(WHERE[label] or { label }) do
        for _, z in ipairs(zones) do if z[3] == want then pick = pick or z end end
    end
    pick = pick or { nil, nil, nil, 0, 0, Kit.SCREEN, Kit.MAP_H / PX }
    local s = math.min(W / (pick[6] * PX * 1.2), H / (pick[7] * PX * 1.2), 4)
    s = math.max(s, H / Kit.MAP_H)
    local x = math.max(W / 2 / s, math.min(Kit.MAP_W - W / 2 / s, (pick[4] + pick[6] / 2) * PX))
    local y = math.max(H / 2 / s, math.min(Kit.MAP_H - H / 2 / s, (pick[5] + pick[7] / 2) * PX))
    map:SetScale(s)
    map:SetPoint("TOPLEFT", area, "TOPLEFT", W / 2 / s - x, -(H / 2 / s - y))
end

local function Slots(root, point, x, y, size, n, first)
    local g = CreateFrame("Frame", nil, root)
    g:SetSize((n * size + (n - 1) * 2) * PX, size * PX)
    Kit.DrawSlots(g, C.Skin(), 0, 0, size, size + 2, n, first)
    return function(k)
        k = k / PX
        g:SetScale(k)
        g:ClearAllPoints()
        g:SetPoint(point, root, "CENTER", x / k, y / k)
    end, g
end

local function Plate(area)
    local root = CreateFrame("Frame", nil, area)
    root:SetSize(2, 2)
    root:SetPoint("CENTER", area, "CENTER", 0, -6)
    local stage = Stage(root, -61, -15, 1)
    Bar(stage, "nameplate-health", 0.7, RED)
    local name = Text(root, 11)
    name:SetPoint("BOTTOM", root, "CENTER", 0, 15)
    name:SetText("Defias Bandit")
    local debuffs, d = Slots(root, "BOTTOM", 0, 30, 21, 4, 0)
    local control, k = Slots(root, "LEFT", 64, 0, 28, 1, 2)
    local buffs, b = Slots(root, "RIGHT", -64, 0, 18, 2, 3)
    local full = Stage(root, -56, 18, 0.52)
    CastIcon(full, Bar(full, "player-cast", 0.6))
    local line = root:CreateTexture(nil, "ARTWORK")
    line:SetSize(60, 3)
    line:SetPoint("TOPLEFT", root, "CENTER", -47, -17)
    line:SetColorTexture(0.95, 0.7, 0.25, 1)
    return function()
        local p = Profile("NamePlates")
        local size = p.auraSize or 1
        root:SetScale(1.2 * (p.size or 1))
        debuffs(size); control(size); buffs(size)
        d:SetShown(p.plateDebuffs ~= false)
        k:SetShown(p.plateControl ~= false)
        b:SetShown(p.plateBuffs ~= false)
        full:SetShown((p.castBar or "bar") == "bar")
        line:SetShown(p.castBar == "line")
        if p.threat ~= false and M.pointed and M.pointed.label == "Threat warning" then
            name:SetTextColor(1, 0.25, 0.2)
        else
            C.Paint(name, "text")
        end
    end
end

local GAPS = { close = 42, normal = 53, wide = 64 }
local function Stack(area)
    local plates = {}
    for i = 1, 3 do
        local f = CreateFrame("Frame", nil, area)
        f:SetSize(150, 34)
        f:SetFrameLevel(area:GetFrameLevel() + i * 4)
        Bar(Stage(f, 0, 0, 1.2), "nameplate-health", 1.1 - i * 0.25, RED)
        local name = Text(f, 12)
        name:SetPoint("BOTTOM", f, "TOP", 0, -5)
        name:SetText(({ "Defias Bandit", "Defias Pillager", "Defias Trapper" })[i])
        plates[i] = f
    end
    return function()
        local np = ns:GetModule("NamePlates", true)
        local on = np and np.Stacking and np.Stacking()
        local gap = GAPS[Profile("NamePlates").spacing or "normal"] or GAPS.normal
        for i, f in ipairs(plates) do
            f:ClearAllPoints()
            f:SetPoint("CENTER", area, "CENTER", on and 0 or (i - 2) * 14, on and (2 - i) * gap - 6 or (2 - i) * 9 - 6)
        end
    end
end

local function Ally(area)
    local function Someone(x, y, name, under, r, g, b)
        local f = CreateFrame("Frame", nil, area)
        f:SetSize(150, 60)
        f:SetPoint("CENTER", area, "CENTER", x, y)
        local fs = Text(f, 15)
        fs:SetPoint("CENTER", f, "CENTER", 0, 8)
        fs:SetText(name)
        fs:SetTextColor(r, g, b)
        local sub = Text(f, 12, "sub")
        sub:SetPoint("TOP", fs, "BOTTOM", 0, -2)
        sub:SetText(under)
        local bar = Stage(f, 11, 34, 1)
        Bar(bar, "nameplate-health", 1, GREEN)
        return f, sub, bar
    end
    local _, guild, bar = Someone(0, 34, "Thalindra", "<The Night Watch>", 1, 0.49, 0.04)
    local npc, _, other = Someone(0, -46, "Innkeeper Allison", "", 0.4, 0.85, 0.4)
    other:Hide()
    return function()
        local p, np = Profile("NamePlates"), ns:GetModule("NamePlates", true)
        local only = p.friendlyNameOnly ~= false
        guild:SetShown(p.guild == true and only)
        bar:SetShown(not only)
        npc:SetShown(not np or not np.NpcNames or np:NpcNames() and true or false)
    end
end

local PEOPLE = {
    { "Brokk", 0.91 }, { "Thalindra", 0.63, 0.7 }, { "Mireya", 0.97 }, { "Velzar", 0.79 },
    { "Orsic", 0.55 }, { "Lunae", 1, 0.45 }, { "Garrick", 0.84 }, { "Sithra", 0.7 },
}
local function Raid(area)
    local el, skin, manas = Elements(), C.Skin(), {}
    local f = el["boss-1-health-frame"]
    if not f then return Icon(area, "guild") end
    local s = 0.64
    for i, p in ipairs(PEOPLE) do
        local x, y = 7 + (i - 1) % 2 * 120, 16 + math.floor((i - 1) / 2) * 48
        local stage = Stage(area, x, y, s)
        local _, r = Bar(stage, "boss-1-health", p[2], GREEN)
        if p[3] and r and r.track then
            local mana = CreateFrame("Frame", nil, stage)
            mana:SetAllPoints(stage)
            local t = r.track
            local _, l, rr, top, b = C.Texture(r.fillTex, skin)
            for n = 1, 2 do
                local part = n == 1 and 1 or p[3]
                local m = Kit.SkinPiece(mana, skin, r.fillTex, (t.x - f.x) * PX, (t.y - f.y + t.h * 0.6) * PX, t.w * part * PX, t.h * 0.4 * PX, n + 2)
                if l then m:SetTexCoord(l, l + (rr - l) * part, top + (b - top) * 0.6, b) end
                m:SetVertexColor(n == 1 and 0.04 or 0.16, n == 1 and 0.05 or 0.34, n == 1 and 0.1 or 0.85)
            end
            manas[#manas + 1] = mana
        end
        local top = CreateFrame("Frame", nil, area)
        top:SetFrameLevel(stage:GetFrameLevel() + 6)
        top:SetSize(f.w * s, f.h * s)
        top:SetPoint("TOPLEFT", area, "TOPLEFT", x, -y)
        local name = Text(top, 11)
        name:SetPoint("CENTER", top, "CENTER", 0, 1)
        name:SetText(p[1])
    end
    return function()
        local on = Profile("UnitFrames").raidMana ~= false
        for _, m in ipairs(manas) do m:SetShown(on) end
    end
end

local SPOTS = { { 0, -4, 1.5 }, { -56, 40, 1 }, { 60, 34, 0.9 } }
local function Numbers(area)
    local hud, list = ns:GetModule("PlateHUD", true), {}
    for i, it in ipairs(hud and hud.TextSample or {}) do
        local fs = Text(area, 20)
        fs:SetPoint("CENTER", area, "CENTER", SPOTS[i][1], SPOTS[i][2])
        fs:SetText(it[1])
        list[i] = fs
    end
    return function()
        local p = Profile("PlateHUD")
        for i, fs in ipairs(list) do
            C.StyleText(fs, math.floor(18 * SPOTS[i][3] * (p.textSize or 1) + 0.5))
            local c = hud.TextSample[i][2]
            fs:SetTextColor(c[1], c[2], c[3])
            fs:SetAlpha(p.damageText ~= false and 1 or 0.3)
        end
    end
end

local METER = { { "Velzar", "21.4K", 1, 0.53, 0.53, 0.93 }, { "You", "18.2K", 0.85, 0.67, 0.83, 0.45 }, { "Brokk", "15.9K", 0.74, 0.78, 0.61, 0.43 },
    { "Thalindra", "9.7K", 0.45, 1, 0.49, 0.04 }, { "Mireya", "2.1K", 0.1, 0.9, 0.9, 0.9 } }
local function Meter(area)
    local title = Text(area, 14, "title")
    title:SetPoint("TOPLEFT", area, "TOPLEFT", 24, -14)
    title:SetText("Damage")
    for i, it in ipairs(METER) do
        local y = 42 + (i - 1) * 32
        local name = Text(area, 13, it[1] == "You" and "title" or "text")
        name:SetPoint("TOPLEFT", area, "TOPLEFT", 24, -y)
        name:SetText(it[1])
        local rate = Text(area, 13)
        rate:SetPoint("TOPRIGHT", area, "TOPRIGHT", -24, -y)
        rate:SetText(it[2])
        for n = 1, 2 do
            local bar = area:CreateTexture(nil, "ARTWORK", nil, n)
            bar:SetTexture(C.SkinFile("options\\slider_fill.tga"))
            bar:SetSize((W - 48) * (n == 1 and 1 or it[3]), 6)
            bar:SetPoint("TOPLEFT", area, "TOPLEFT", 24, -(y + 17))
            local k = n == 1 and 0.2 or 1
            bar:SetVertexColor(it[4] * k, it[5] * k, it[6] * k)
        end
    end
end

local NEXT = { { "Spell_Shadow_ShadowBolt", "Ruin", "4", 150 }, { "Spell_Shadow_AntiShadow", "Shadow Rift", "11", 98 }, { "Spell_Shadow_SummonVoidWalker", "Summon Adds", "26", 40 } }
local function Timers(area)
    local line = area:CreateTexture(nil, "BACKGROUND", nil, 2)
    C.PaintLine(line)
    line:SetSize(2, 176)
    line:SetPoint("TOPLEFT", area, "TOPLEFT", 73, -18)
    for i, it in ipairs(NEXT) do
        local stage = Stage(area, 52, it[4] - 6, 1)
        local size = 44
        local icon = stage:CreateTexture(nil, "ARTWORK", nil, 1)
        icon:SetTexture("Interface\\Icons\\" .. it[1])
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetSize(size * 0.76 * PX, size * 0.76 * PX)
        icon:SetPoint("TOPLEFT", stage, "TOPLEFT", size * 0.12 * PX, -size * 0.12 * PX)
        Kit.SkinPiece(stage, C.Skin(), "skin/04_square_frame", 0, 0, size * PX, size * PX, 2)
        local top = CreateFrame("Frame", nil, area)
        top:SetFrameLevel(stage:GetFrameLevel() + 4)
        top:SetSize(size, size)
        top:SetPoint("TOPLEFT", area, "TOPLEFT", 52, -(it[4] - 6))
        local left = Text(top, 16)
        left:SetPoint("CENTER")
        left:SetText(it[3])
        local name = Text(top, 13, i == 1 and "title" or "sub")
        name:SetPoint("LEFT", top, "RIGHT", 8, 0)
        name:SetText(it[2])
    end
end

local function Cast(area)
    local s, y = 1.05, 86
    local own = Stage(area, 13, y, s)
    CastIcon(own, Bar(own, "player-cast", 0.62))
    local health = Stage(area, 9, y - 4, 1.28)
    Bar(health, "boss-1-health", 0.55, GOLD)
    local top = CreateFrame("Frame", nil, area)
    top:SetAllPoints(area)
    top:SetFrameLevel(own:GetFrameLevel() + 6)
    local name = Text(top, 14)
    name:SetPoint("CENTER", top, "TOPLEFT", 142, -(y + 24))
    name:SetText("Fireball")
    return function()
        local p = Profile("CastBar")
        local how = p.enabled == false and "off" or p.castStyle or "bar"
        own:SetShown(how == "bar")
        health:SetShown(how == "health")
        name:SetShown(how ~= "off")
    end
end

local DRAW = { plate = Plate, stack = Stack, ally = Ally, raid = Raid, numbers = Numbers, meter = Meter, timers = Timers, cast = Cast }

M.BuildPicture = function(self, parent, w, h)
    W, H = w, h
    local f = CreateFrame("Frame", nil, parent)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    f:SetSize(w, h)
    f:SetClipsChildren(true)
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetAllPoints(f)
    bg:SetTexture(ns.API.GetMedia("FX\\options_map"))
    bg:SetTexCoord(0.42, 0.72, 0.08, 0.08 + 0.3 * 2 * h / w)
    local dim = f:CreateTexture(nil, "BACKGROUND", nil, -6)
    dim:SetAllPoints(f)
    dim:SetColorTexture(0, 0, 0, 0.25)
    local soft = CreateFrame("Frame", nil, f)
    soft:SetAllPoints(f)
    soft:SetFrameLevel(f:GetFrameLevel() + 60)
    local solid, clear = CreateColor(SHADE[1], SHADE[2], SHADE[3], 1), CreateColor(SHADE[1], SHADE[2], SHADE[3], 0)
    for _, e in ipairs({
        { "TOPLEFT", "BOTTOMLEFT", "HORIZONTAL", solid, clear }, { "TOPRIGHT", "BOTTOMRIGHT", "HORIZONTAL", clear, solid },
        { "BOTTOMLEFT", "BOTTOMRIGHT", "VERTICAL", solid, clear }, { "TOPLEFT", "TOPRIGHT", "VERTICAL", clear, solid },
    }) do
        local t = soft:CreateTexture(nil, "OVERLAY")
        t:SetPoint(e[1]); t:SetPoint(e[2])
        if e[3] == "HORIZONTAL" then t:SetWidth(18) else t:SetHeight(18) end
        t:SetColorTexture(1, 1, 1, 1)
        t:SetGradient(e[3], e[4], e[5])
    end
    self.picture, self.pictures = f, {}
end

M.Picture = function(self)
    local f, kind = self.picture, self.kind
    if not (f and kind and f:GetParent():IsShown()) then return end
    local what, arg = kind:match("^(%w+):(.+)$")
    local key = kind
    if what == "at" or what == "bars" then
        local comb = Profile("ActionBars").comb ~= false
        key = kind .. ":" .. C.Layout() .. ":" .. C.BarMode() .. (comb and ":comb" or "")
    end
    local p = self.pictures[key]
    if not p then
        p = CreateFrame("Frame", nil, f)
        p:SetAllPoints(f)
        if what == "icon" then
            Icon(p, arg)
        elseif what == "at" then
            Zoom(p, arg)
        elseif what == "bars" then
            Zoom(p, "Action bars", arg)
        elseif DRAW[kind] then
            p.Update = DRAW[kind](p)
        end
        self.pictures[key] = p
    end
    for k, other in pairs(self.pictures) do other:SetShown(k == key) end
    self.shown = key
    if p.Update then p.Update() end
end
