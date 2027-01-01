local _, ns = ...

local M = ns:GetModule("Options")
local C, Kit, P = ns.Canvas, M.Kit, ns.Panel
local Text = Kit.Text
local PX = Kit.MAP_W / Kit.SCREEN

M.INFO = {
    ["Cast bars"] = { "cast", "Where you see a spell being cast. Separate bar: its own bar, with icon, name and time. Fill the health bar: fewer bars on screen." },
    ["Face height"] = { "at:you", "Moves the face up or down inside your portrait and your target's." },
    ["Face size"] = { "at:you", "Brings the face closer inside your portrait and your target's." },
    ["Target buffs"] = { "at:target" }, ["Target debuffs"] = { "at:target" },
    ["Raid frames"] = { "raid", "Your raid, in groups of five. Off: the game's own raid frames." },
    ["Healers' mana"] = { "raid", "A thin mana bar inside the raid frames, only for the healers. It follows the role: if someone changes, it changes. It needs Raid frames." },
    ["Shields and incoming heals"] = { "at:you", "Shows on the health bars what a shield will absorb and what a heal will bring back." },
    ["Group alerts"] = { "icon:ready", "Ready checks, invitations and summons, with our art." },
    ["Arena frames"] = { "icon:combat" },
    ["Suggested game settings"] = { "plate", "Sets the game's own nameplate options as we suggest: everyone's nameplates, stacked, and no names twice. Off: yours come back." },
    ["Stack enemy nameplates"] = { "stack", "Moves them apart so they don't overlap." },
    ["Space between them"] = { "stack", "How far apart they stay when there are many together." },
    ["Our damage numbers"] = { "numbers", "The numbers that jump out of your enemies. Off: the game's own." },
    ["Number size"] = { "numbers", "From 70% to 200%. The picture changes with it." },
    ["Smaller experience text"] = { "icon:upgrade", "The experience and honor that float up when you win them." },
    ["Icon size"] = { "plate", "How big the icons over your enemies are, from 70% to 160%. In the Nameplates layout, yours and your target's have their own size." },
    ["Your icon size"] = { "at:you", "Your buffs and debuffs, by your frame." },
    ["Target's icon size"] = { "at:target", "Over its bar." },
    ["Enemy cast bars"] = { "plate", "What your enemies are casting, under their bar." },
    ["On your party"] = { "mates", "Your heals and buffs, and what harms them, with the time left. What you can dispel always shows. In combat or Always, you also see them with the mouse." },
    ["Threat warning"] = { "threat", "In a group. Green: it isn't on you. Lime: you are about to pull it. Yellow: it's on you. For a tank, green is yours and yellow is lost." },
    ["Boss timers"] = { "timers", "A line with what the boss does next. Each ability comes down as its time gets closer. Off: the game's own." },
    ["Damage meter"] = { "meter", "Your place and your damage in one bar; point at it to see the whole group. It needs the game's own damage meter turned on. Off: the game's look." },
    ["Cooldown wings"] = { "wings", "Your important spells at both sides of your character, in a ring that fills again. It needs the game's own Cooldown Manager turned on. Off: the game's look." },
    ["Follow the camera"] = { "wings", "They keep around your character with the camera closer or farther, also with the shoulder camera, mounted or in another form. Off: always in the same place." },
    ["It counts"] = { "meter", "All your fights: it keeps adding until you start from zero. Only this fight: it empties when the next one begins. You can also right-click the meter." },
    ["From zero in each dungeon"] = { "meter" }, ["Repair everything"] = { "rest:bags" }, ["Sell the junk"] = { "rest:bags" },
    ["Cooldown Manager"] = { "wings", "The list of abilities the game watches for you. The wings take everything from it." },
    ["Choose your abilities"] = { "wings", "Opens the game's own window. Drag an ability to Essential, Utility or a buff list to add it, or to Not displayed to take it out." },
    ["When they show"] = { "wings", "With an enemy: in combat, and while you have a living enemy selected. With your bars: they come and go together. Never while you are dead." },
    ["Main abilities"] = { "wings" }, ["Other abilities"] = { "wings" }, ["Buffs"] = { "wings" }, ["Buff bars"] = { "wings" },
    ["Your group's progress"] = { "at:Quests", "In a party, a dot for each friend who has the quest, in the color of their class. In your main quest, their names and what they have left. Point at a quest to see it all, and Alt+click to share it." },
    ["Smaller warnings"] = { "icon:dead", "The game's warnings, at 80% of their size: errors, raid warnings and what bosses say." },
    ["Breath and fatigue"] = { "icon:resting" }, ["Controller notice"] = { "icon:controller" },
    ["Menu buttons"] = { "rest:micro" }, ["House layout"] = { "icon:housing" },
    ["Bags"] = { "rest:bags" }, ["Bank"] = { "icon:bank" }, ["Merchants"] = { "icon:merchant" }, ["Mail"] = { "icon:mailbox" },
    ["World map"] = { "icon:questlog" }, ["Game menu"] = { "icon:menu" }, ["Tooltips"] = { "icon:tracking" },
    ["Honeycomb"] = { "at:Action bars", "Your buttons as a honeycomb by your character. Only in the Nameplates layout, without Stacked." },
    ["Same three bars"] = { "bars:stacked", "Bars 2 and 3 of Paged, Dynamic and Controller are the ones Stacked shows, 8 buttons of each. Your old pages 2 and 3 are kept: turn it off to see them." },
    ["Totem bar"] = { "at:Action bars", ns.IsForever and "Earth, fire, water and air, with the time each one has left. Click to plant it, right-click to dismiss it, and point at it to choose another totem."
        or "The totems you have out, with the time each one has left. It goes away when you have none." },
    ["Hide empty buttons"] = { "bars:stacked", "You only see the buttons that have something, in every bar. Drag a spell and the empty ones come back, so you can drop it there." },
    ["Friendly NPCs"] = { "ally", "Our name over the one you target or are about to talk to, with what they do: innkeeper, trainer... Off: the game's own names, over everyone, as you have them in its options." },
    ["Use a controller"] = { "icon:controller" }, ["Mouse buttons 4 and 5"] = { "bars:dynamic", "Hold one to change bars. Off: use Alt. Only with the Dynamic bar." },
    ["Conversation camera"] = { "icon:letter" },
    ["Explorer Mode"] = { "hides", "Hides what you choose while you travel. It comes back in combat, with a target and with whatever you pick in What brings it back." },
    ["part:UnitFrames"] = { "at:you" }, ["part:Auras"] = { "at:Buffs" }, ["part:CastBar"] = { "cast" }, ["part:NamePlates"] = { "plate" },
    ["part:ActionBars"] = { "at:Action bars" }, ["part:Radial"] = { "rest:radial" }, ["part:Minimap"] = { "at:Minimap" },
    ["part:StatusBars"] = { "icon:upgrade" }, ["part:MicroMenu"] = { "rest:micro" }, ["part:Housing"] = { "icon:housing" },
    ["part:Tracker"] = { "at:Quests" }, ["part:WorldMap"] = { "icon:questlog" }, ["part:GameMenu"] = { "icon:menu" },
    ["part:Bags"] = { "rest:bags" }, ["part:Bank"] = { "icon:bank" }, ["part:Merchant"] = { "icon:merchant" }, ["part:Mail"] = { "icon:mailbox" },
    ["part:Character"] = { "icon:equipment" }, ["part:Loot"] = { "icon:money" }, ["part:Dialogue"] = { "icon:letter" }, ["part:Chat"] = { "at:Chat" },
    ["part:Tooltip"] = { "icon:tracking" }, ["part:GroupAlerts"] = { "icon:ready" }, ["part:MirrorTimers"] = { "icon:resting" }, ["part:PadAlert"] = { "icon:controller" }, ["part:Entry"] = { "icon:resting" },
    ["HUD scale"] = { "layout", "The size of the whole interface. It changes at once on your screen." },
    ["Shadows"] = { "at:you", "How dark the shadows under every piece are. 0% leaves none." },
    ["Shadow size"] = { "at:you", "How far the shadow spreads around each piece." },
    ["Inner shadows"] = { "at:you", "The depth inside bars and icons, under their frame." },
    ["Combat animations"] = { "at:Action bars", "Bars slide when you lose health, and an ability shines when it is ready." },
    ["Default look"] = { "at:you", "Puts the shadows and the text back as they came. It asks first." },
    ["Font"] = { "words", "The letters of the whole interface. All of them know every alphabet the game uses." },
    ["Text style"] = { "words", "The edge around the letters, so you can read them over anything." },
    ["Text color"] = { "words", "The color of names, titles and notes." },
    ["Text size"] = { "words", "Makes all the text bigger or smaller, a point at a time." },
    ["Text opacity"] = { "words", "How solid the text looks." },
    ["Clock"] = { "at:Minimap" }, ["Bag buttons and gold"] = { "rest:micro" }, ["Experience"] = { "icon:upgrade" },
    ["How much stays"] = { "hides", "0% leaves nothing. Higher, and a shade of each part is always there." },
    ["Its key"] = { "rest:radial" },
    ["Move things around"] = { "layout", "Every piece can be moved, in every layout. If you move one, it leaves the place the layout was designed for." },
    ["Made-up units"] = { "raid", "To see your frames without looking for a group. This window closes so you can look." },
    ["Made-up boss"] = { "timers", "To see your frames and the warnings of a fight. This window closes so you can look." },
    ["See how it looks"] = { "hides", "This window closes, so you can see what stays. Enter combat or pick an enemy, and the rest comes back." },
    ["Diamonds next to the bar"] = { "bars:dynamic", "Show which keys you are holding. Only with the Dynamic bar." },
}

local W, H = 308, 308
local SMALL_W, SMALL_H = 250, 216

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
    t:SetSize(150, 150)
    t:SetPoint("CENTER")
    C.SetIcon(t, ns.Icons[name] or ns.Icons.unknown)
    C.IconShadow(area, t, "BORDER")
end

local WHERE = {
    you = { "Your frame", "You and your target" }, target = { "Your target", "You and your target" },
}
local function Backed(area)
    local map = CreateFrame("Frame", nil, area)
    map:SetSize(Kit.MAP_W, Kit.MAP_H)
    local bg = map:CreateTexture(nil, "BACKGROUND", nil, -7)
    bg:SetAllPoints(map)
    bg:SetTexture(ns.API.GetMedia("FX\\options_map"))
    return map
end

local function Zoom(area, label, bars, rest)
    local map, pick, zones = Backed(area), nil, nil
    if rest then
        local parts, marks = {}, {}
        Kit.DrawMap(map, C.Layout(), C.BarFor(C.Layout(), C.BarMode()))
        local over = CreateFrame("Frame", nil, map)
        over:SetAllPoints(map)
        over:SetFrameLevel(map:GetFrameLevel() + 12)
        Kit.DrawRest(over, C.Layout(), parts, marks)
        for name, part in pairs(parts) do part:SetShown(name == rest) end
        for _, m in ipairs(marks) do if m[1] == rest then pick = { nil, nil, nil, m[3], m[4], m[5], m[6] } end end
    else
        zones = Kit.DrawMap(map, C.Layout(), C.BarFor(C.Layout(), bars or C.BarMode()))
        for _, want in ipairs(WHERE[label] or { label }) do
            for _, z in ipairs(zones) do if z[3] == want then pick = pick or z end end
        end
    end
    pick = pick or { nil, nil, nil, 0, 0, Kit.SCREEN, Kit.MAP_H / PX }
    local s = math.min(W / (pick[6] * PX * 1.2), H / (pick[7] * PX * 1.2), 4)
    s = math.max(s, H / Kit.MAP_H, W / Kit.MAP_W)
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
    end
end

local THREAT = { { "good", "It isn't on you" }, { "warn", "Careful" }, { "bad", "It's on you" } }
local function Threat(area)
    local np, bars, edge = ns:GetModule("NamePlates", true), { {}, {} }, nil
    for i, it in ipairs(THREAT) do
        local f = CreateFrame("Frame", nil, area)
        f:SetSize(150, 34)
        f:SetPoint("CENTER", area, "CENTER", 0, (2 - i) * 62 - 6)
        for n = 1, 2 do
            local stage = Stage(f, 0, 0, 1.2)
            local c = np and np.SHADE and np.SHADE[it[1]] or RED
            local data = Bar(stage, "nameplate-health", 1, n == 1 and RED or { C.FillColor(c[1], c[2], c[3]) })
            bars[n][i] = stage
            if n == 2 and i == 3 and data then
                local rim = CreateFrame("Frame", nil, f)
                rim:SetSize(data.w * 1.2, data.h * 1.2)
                rim:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
                edge = C.Threat(rim, rim, data.tex, np and np.THREAT_EDGE)
            end
        end
        local name = Text(f, 12)
        name:SetPoint("BOTTOM", f, "TOP", 0, 3)
        name:SetText(it[2])
    end
    return function()
        local p = Profile("NamePlates")
        local on = p.threat ~= false
        local colored = on and p.threatBar ~= false
        for i = 1, #THREAT do
            bars[1][i]:SetShown(not colored)
            bars[2][i]:SetShown(colored)
        end
        if edge then edge(on) end
    end
end

local MATES = { { 0.91, { "8", "3" }, { "12", "5" } }, { 0.68, { "14" }, { "4", "7", "6" } }, { 0.97, {}, { "9" } } }
local function Mates(area)
    local icons = {}
    for i, it in ipairs(MATES) do
        local f = CreateFrame("Frame", nil, area)
        f:SetSize(2, 2)
        f:SetPoint("CENTER", area, "CENTER", -8, (2 - i) * 64)
        local stage = Stage(f, 8, -28, 0.86)
        if not Bar(stage, "party-1-health", it[1], GREEN) then return Icon(area, "guild") end
        local own = CreateFrame("Frame", nil, f)
        own:SetAllPoints(f)
        icons[i] = own
        for line = 2, 3 do
            local n = #it[line]
            for k = 1, n do
                local x, y = -(k - 1) * 28, line == 2 and 14 or -14
                local place, g = Slots(own, "RIGHT", x, y, 26, 1, line == 2 and k or k + 2)
                place(1)
                local top = CreateFrame("Frame", nil, own)
                top:SetFrameLevel(g:GetFrameLevel() + 8)
                top:SetSize(26, 26)
                top:SetPoint("RIGHT", own, "CENTER", x, y)
                local time = Text(top, 12)
                time:SetPoint("CENTER", top, "CENTER", 0, 0)
                time:SetText(it[line][k])
            end
        end
    end
    return function()
        local mode = Profile("Auras").partyShow or "mouse"
        for i, own in ipairs(icons) do own:SetShown(mode ~= "mouse" or i == 2) end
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
        name:SetPoint("BOTTOM", f, "TOP", 0, 1)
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
    local npc, _, other = Someone(0, -46, "Allison", "<Innkeeper>", 0.4, 0.85, 0.4)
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

local function Meter(area)
    local meter = ns:GetModule("DamageMeter", true)
    if meter then meter.Sample(area, 0.86, (SMALL_W - 250 * 0.86) / 2, 12) end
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

local WINGS = {
    { "Ability_Warrior_Charge", -1, 30 }, { "Ability_Warrior_SavageBlow", -1, 44, 0.55 }, { "Ability_MeleeDamage", -1, 44 }, { "Ability_Warrior_Sunder", -1, 30 },
    { "INV_Sword_48", 1, 30 }, { "Ability_Warrior_BloodFrenzy", 1, 44 }, { "Ability_Whirlwind", 1, 44, 0.3 }, { "Spell_Nature_ThunderClap", 1, 30 },
}
local WINGS_AT = { -50, -21, 21, 50 }
local function Wings(area)
    local cx, cy, r = area:GetWidth() / 2, 102, 84
    for i, it in ipairs(WINGS) do
        local a, size = math.rad(WINGS_AT[(i - 1) % 4 + 1]), it[3]
        local stage = Stage(area, cx + it[2] * r * math.cos(a) - size / 2, cy + r * math.sin(a) - size / 2, 1)
        Kit.SkinPiece(stage, C.Skin(), "skin/06_circular_medallion", 0, 0, size * PX, size * PX, 0)
        local icon = stage:CreateTexture(nil, "ARTWORK", nil, 1)
        icon:SetTexture("Interface\\Icons\\" .. it[1])
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetSize(size * 0.7 * PX, size * 0.7 * PX)
        icon:SetPoint("CENTER", stage, "TOPLEFT", size / 2 * PX, -size / 2 * PX)
        icon:SetDesaturated(it[4] ~= nil)
        local mask = stage:CreateMaskTexture()
        mask:SetTexture(ns.API.GetMedia("Masks\\circle"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
        if it[4] then
            local top = CreateFrame("Frame", nil, area)
            top:SetFrameLevel(stage:GetFrameLevel() + 4)
            top:SetSize(size, size)
            top:SetPoint("CENTER", area, "TOPLEFT", cx + it[2] * r * math.cos(a), -(cy + r * math.sin(a)))
            local left = Text(top, 15, "title")
            left:SetPoint("CENTER")
            left:SetText(math.ceil(it[4] * 10))
        end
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

local function Words(area)
    local list = {}
    for i, it in ipairs({ { "Thalindra", 26, "title" }, { "The Night Watch", 15, "sub" }, { "12.4K / 14.1K", 20, "text" }, { "Defias Bandit is casting Fireball.", 16, "text" },
        { "You receive 42 gold, 15 silver.", 14, "muted" } }) do
        local fs = Text(area, it[2], it[3])
        fs:SetPoint("CENTER", area, "TOP", 0, -({ 40, 66, 96, 134, 180 })[i])
        if i > 3 then fs:SetWidth(210) end
        fs:SetText(it[1])
        list[i] = fs
    end
end

local HIDES = {
    ["Action bars"] = "bars", ["Your frame"] = "player", ["You and your target"] = "player", ["Buffs"] = "buffs",
    ["Quests"] = "tracker", ["Chat"] = "chat", ["Minimap"] = "minimap",
}
local function Hides(area)
    local map, boxes = Backed(area), {}
    map:SetScale(W / Kit.MAP_W)
    map:SetPoint("LEFT", area, "LEFT", 0, 0)
    local zones = Kit.DrawMap(map, C.Layout(), C.BarFor(C.Layout(), C.BarMode()))
    for _, z in ipairs(zones) do
        local part = HIDES[z[3]]
        if part then
            local f = CreateFrame("Frame", nil, map)
            f:SetFrameLevel(map:GetFrameLevel() + 20)
            local x, y = math.max(z[4], 6), math.max(z[5], 6)
            f:SetPoint("TOPLEFT", map, "TOPLEFT", x * PX, -y * PX)
            f:SetSize(math.min(z[6], Kit.SCREEN - 6 - x) * PX, math.min(z[7], Kit.MAP_H / PX - 6 - y) * PX)
            local fill = f:CreateTexture(nil, "BACKGROUND")
            fill:SetAllPoints(f)
            fill:SetColorTexture(1, 0.78, 0.35, 0.14)
            Kit.Gold(f):Show()
            boxes[#boxes + 1] = { part, f }
        end
    end
    return function()
        local p, fader = Profile("Fader"), ns:GetModule("Fader", true)
        local on = fader and fader:IsExplorer()
        for _, b in ipairs(boxes) do b[2]:SetShown(on and (p.parts or {})[b[1]] ~= false and true or false) end
    end
end

local DRAW = { plate = Plate, threat = Threat, mates = Mates, stack = Stack, ally = Ally, raid = Raid, numbers = Numbers, meter = Meter, timers = Timers, wings = Wings, cast = Cast, words = Words }

local function Close(area, layout)
    local map = Backed(area)
    map:SetFrameLevel(area:GetFrameLevel() + 30)
    local zones, pick = Kit.DrawMap(map, layout, C.BarFor(layout, (C.BarChoice(layout)))), nil
    for _, want in ipairs(WHERE.you) do
        for _, z in ipairs(zones) do if z[3] == want then pick = pick or z end end
    end
    local wide = W / Kit.MAP_W
    local low = H - Kit.MAP_H * wide - 3
    local s = math.min(W / (pick[6] * PX * 1.15), low / (pick[7] * PX * 1.1))
    local x = math.max(W / 2 / s, math.min(Kit.MAP_W - W / 2 / s, (pick[4] + pick[6] / 2) * PX))
    local y = math.max(low / 2 / s, math.min(Kit.MAP_H - low / 2 / s, (pick[5] + pick[7] / 2) * PX))
    map:SetScale(s)
    map:SetPoint("TOPLEFT", area, "TOPLEFT", W / 2 / s - x, -(low / 2 / s - y))
end

local function Both(area, layout)
    local high = Kit.MAP_H * W / Kit.MAP_W
    local near = CreateFrame("Frame", nil, area)
    near:SetPoint("TOPLEFT", area, "TOPLEFT", 0, -(high + 3))
    near:SetSize(W, H - high - 3)
    near:SetClipsChildren(true)
    Close(near, layout)
    return function() Kit.ShowScene(area, layout, W, high, 10) end
end

local GEMS = { { 0, 14, "shift" }, { 17, 0, "ctrl" }, { 17, 28, "alt" }, { 34, 14, "fourth" } }
Kit.BarScene = function(view, mode, w, h)
    local bg = view:CreateTexture(nil, "BACKGROUND", nil, -6)
    bg:SetAllPoints(view)
    bg:SetTexture(ns.API.GetMedia("FX\\options_map"))
    bg:SetTexCoord(0.3, 0.7, 0.68, 0.68 + 0.4 * h / w * 16 / 9)
    local root = CreateFrame("Frame", nil, view)
    root:SetPoint("CENTER", view, "CENTER", 0, 0)
    local skin = C.Skin()
    if mode == "stacked" then
        root:SetSize(12 * 48 * PX, 3 * 52 * PX)
        for i = 0, 2 do Kit.DrawSlots(root, skin, 0, i * 52, 46, 48, 12, i * 5) end
    else
        local from = mode == "paged" and 66 or mode == "dynamic" and 72 or 70
        root:SetSize((from + 8 * 52) * PX, 54 * PX)
        Kit.DrawSlots(root, skin, from, 2, 50, 52, 8, 1)
        if mode == "paged" then
            Kit.SkinPiece(root, skin, "skin/06_circular_medallion", 0, -2, 58, 58, 2):SetSize(58 * PX, 58 * PX)
        elseif mode == "dynamic" then
            for _, g in ipairs(GEMS) do
                local c = Kit.SCHEME[g[3]]
                local t = Kit.SkinPiece(root, skin, "skin/05_diamond_badge", g[1] * PX, g[2] * PX, 24 * PX, 26 * PX, 3)
                local gem = root:CreateTexture(nil, "ARTWORK", nil, 4)
                gem:SetSize(16 * PX, 17 * PX)
                gem:SetPoint("CENTER", t, "CENTER", 0, 0)
                gem:SetTexture(C.SkinTga("fx\\gem_seal"))
                gem:SetVertexColor(c[1], c[2], c[3])
            end
        else
            local pad = root:CreateTexture(nil, "ARTWORK", nil, 2)
            pad:SetSize(60 * PX, 60 * PX)
            pad:SetPoint("LEFT", root, "LEFT", 0, 0)
            C.SetIcon(pad, ns.Icons.controller)
        end
    end
    root:SetScale(math.min((w - 12) / root:GetWidth(), (h - 12) / root:GetHeight()))
    return root
end

M.BuildPicture = function(self, parent, size)
    local box = CreateFrame("Frame", nil, parent)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    box:SetSize(size, size)
    box:SetClipsChildren(true)
    local f = CreateFrame("Frame", nil, box)
    f:SetSize(W, H)
    f:SetScale(size / W)
    f:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetAllPoints(f)
    bg:SetTexture(ns.API.GetMedia("FX\\options_map"))
    bg:SetTexCoord(0.36, 0.66, 0.12, 0.12 + 0.3 * 16 / 9)
    local dim = f:CreateTexture(nil, "BACKGROUND", nil, -6)
    dim:SetAllPoints(f)
    dim:SetColorTexture(0, 0, 0, 0.35)
    local top = CreateFrame("Frame", nil, parent)
    top:SetPoint("TOPLEFT", box, "TOPLEFT", -1, 1)
    top:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 1, -1)
    top:SetFrameLevel(box:GetFrameLevel() + 80)
    local edge = top:CreateTexture(nil, "OVERLAY")
    edge:SetAllPoints(top)
    edge:SetTexture(P.EDGE)
    self.picture, self.pictures = f, {}
end

M.Picture = function(self)
    local f, kind = self.picture, self.kind
    if not (f and kind and self.view:IsShown()) then return end
    local what, arg = kind:match("^(%w+):(.+)$")
    local key = kind
    if what == "at" or what == "bars" or what == "rest" or what == "layout" or kind == "hides" or kind == "layout" then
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
        elseif what == "rest" then
            Zoom(p, nil, nil, arg)
        elseif what == "layout" or kind == "layout" then
            p.Update = Both(p, arg or C.Layout())
        elseif what == "skin" then
            local card = Kit.SkinCard(p, arg, 296)
            card:SetPoint("CENTER")
            card:EnableMouse(false)
        elseif kind == "hides" then
            p.Update = Hides(p)
        elseif DRAW[kind] then
            local small = CreateFrame("Frame", nil, p)
            small:SetSize(SMALL_W, SMALL_H)
            small:SetScale(math.min(W / SMALL_W, H / SMALL_H))
            small:SetPoint("CENTER")
            p.Update = DRAW[kind](small)
        end
        self.pictures[key] = p
    end
    local last = self.shown and self.pictures[self.shown]
    for k, other in pairs(self.pictures) do
        if k ~= key and other ~= last then
            P.Stop(other)
            other:Hide()
        end
    end
    if p ~= last then
        p:SetAlpha(0)
        p:Show()
        P.FadeTo(p, 1, 6)
        if last then P.FadeTo(last, 0, 6, function() last:Hide() end) end
    end
    self.shown = key
    if p.Update then p.Update() end
end
