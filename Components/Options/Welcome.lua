local _, ns = ...

local M = ns:GetModule("Options")
local C = ns.Canvas
local Kit = M.Kit
local Text = Kit.Text

local W, H, PAD = 1120, 720, 40
local MAP = 680 / Kit.MAP_W
local SIDE_X, SIDE_W = 752, 328
local ROW = 36

local THUMB_W, THUMB_H, THUMB_X = 326, 183, 352
local SKIN_W, SKIN_X = 165, 175
local SKIN_NAMES = { walnut = "Walnut", iron = "Iron", dwarf = "Dwarf", rexxar = "Rexxar", hunter = "Hunter", winter = "Winter" }

local BARS = {
    { "paged", "Paged", "8 buttons. Alt + mouse wheel turns the page.",
        "One small bar, with your other spells one turn away." },
    { "dynamic", "Dynamic", "8 buttons. Hold a key and they change to another bar.",
        "Shift, Ctrl and mouse buttons 4 and 5. The diamonds show which one is held." },
    { "stacked", "Stacked", "3 bars of 12 buttons, always visible.",
        "Every spell in view, with nothing to hold or turn." },
}
local CASTS = {
    { "bar", "Separate bar", "Each cast has its own bar, with the spell's icon, name and time.",
        "You can move it with /gui edit." },
    { "health", "Fill the health bar", "The cast fills the health bar itself, yours and your target's.",
        "Fewer bars on screen. The spell and its time take the place of the name and health." },
    { "off", "The game's own bar", "GonkastUI leaves casts to the game.",
        "Pick it too if you use another cast bar addon." },
}
local PAD_BAR = { "pad", "Controller", "The same 8 buttons as Paged, played with your controller.",
    "Each button shows the controller button that casts it." }
local TRAVEL = {
    { "always", "Always there", "The interface stays on screen all the time.", "You can hide it later: /gui, Explorer & camera." },
    { "hide", "Hide it", "The interface hides while you travel.", "It comes back in combat and with a target. Choose what hides in /gui." },
}
local SHORT = { bar = "Own bar", health = "Health bar", off = "Game's", pad = "Pad" }
local COMB = { "comb", "ActionBars", "Honeycomb bar", "Your buttons in a honeycomb, only in this layout.", "Off: the buttons go in a straight row." }

local FEATURES = {
    { "frames", "UnitFrames", "Unit frames", "You, your target, your group and bosses.",
        "Move them wherever you like with /gui edit." },
    { "plates", "NamePlates", "Nameplates", "The health bars over enemies in the world.",
        "Steps aside by itself if you use Plater, Platynator or Kui Nameplates." },
    { "cast", "CastBar", "Cast bars", "Your casts and your target's.",
        "Choose how they look in Fine-tune." },
    { "bars", "ActionBars", "Action bars", "Your spells, with pages, keys and controller buttons.",
        "Steps aside by itself if you use Bartender4 or Dominos." },
    { "auras", "Auras", "Buffs and debuffs", "What is on you and on your target, and how long it lasts.",
        "Each skin has its own frame for them." },
    { "map", "Minimap", "Minimap", "The round map, with your skin's frame.",
        "Steps aside by itself if you use SexyMap or BasicMinimap." },
    { "micro", "MicroMenu", "Menu buttons", "Character, talents, quests, map and more.",
        "Always one click away." },
    { "quests", "Tracker", "Quest tracker", "Your quests, with a seal when one is ready to turn in.",
        "Campaign, daily and world quests have their own color." },
    { "chat", "Chat", "Chat", "Clean text with tabs that fades when nobody talks.",
        "Steps aside by itself if you use Glass." },
    { "bags", "Bags", "Bags", "One window for everything you carry, sorted by type, with a search.",
        "Steps aside by itself if you use Sorted." },
    { "radial", "Radial", "Radial menu", "Hold a key and pick a mount, a mark or an emote.",
        "Set its key in Options > Keybindings > AddOns.", "Off: the menu is not used." },
    { "explorer", "Fader", "Explorer Mode", "Hides the interface while you travel. It returns in combat.",
        "Choose what hides and what brings it back in /gui.", "Off: the interface is always visible." },
}
local function Bound(...)
    for i = 1, select("#", ...) do
        local key = GetBindingKey((select(i, ...)))
        if key then return GetBindingText and GetBindingText(key) or key end
    end
end

local function ActionCombat()
    local m = ns:GetModule("ActionCombat", true)
    return m and m.Active and m.Active() or false
end

local function MouseHold()
    local m = ns:GetModule("ActionBars", true)
    return not (m and m.db) or m.db.profile.mouseHold ~= false
end

local RADIAL_KEY = "GONKASTUI_RADIAL"
local CONTROLS = {
    { "radial", "Radial menu", function()
        local key = Bound(RADIAL_KEY)
        if not key then
            return "No key yet", "Mounts, group marks, emotes and game menus. It needs a key to open.",
                "Set it here, or in the game's Options > Keybindings > AddOns."
        end
        return key, "Hold the key, point at an option and release. Or tap it and click.",
            "The mouse wheel changes the theme. Right-click adds an option to Favorites."
    end },
    { "frames", "Menu of a frame", function(w)
        return "Right-click", "Right-click a frame: invite, whisper, trade, inspect, set focus...",
            w.layout == "plates" and "In combat, use the next one for you and your target." or "Left-click selects it. Your portrait opens your character."
    end },
    { "frames", "Menu in combat", function(w)
        if w.layout ~= "plates" then
            return "Right-click", "The same as out of combat: right-click the frame.", "With the Nameplates layout it is Alt + right-click."
        elseif ActionCombat() then
            return "Not available", "Action Combat Mode uses Alt + right-click for itself.", "Out of combat, free the cursor and right-click the frame."
        end
        return "Alt + right-click", "Opens your target's menu from anywhere on the screen, in combat too.", "With no target, it opens yours."
    end },
    { "bars", "Change bar", function(w)
        if w.bar == "stacked" then
            return "Not needed", "The three bars are always visible.", "Paged and Dynamic use one small bar that changes."
        elseif w.bar == "pad" then
            if not _G.ConsolePort then
                return "D-pad", "Left and right turn the page; up goes back to the first.", "Hold LT with X, Y or B for buttons 6, 7 and 8."
            end
            return "ConsolePort", "The buttons and modifiers are the ones you set in ConsolePort.", "Each button shows the controller button that casts it."
        elseif w.bar == "dynamic" then
            return "Hold a key", MouseHold() and "Shift: bar 2. Ctrl: bar 3. Mouse button 4: bar 4. Mouse button 5: bar 5."
                or "Shift: bar 2. Ctrl: bar 3. Alt: bar 4.", "Hold two for more bars. With a controller: LT, LB, RT and RB."
        end
        return "Alt + wheel", "Turns the page with the mouse anywhere, in combat too.", "Over the bar, the wheel alone is enough."
    end },
    { "bags", "Bags", function()
        return Bound("TOGGLEBACKPACK", "OPENALLBAGS") or "No key yet", "Opens and closes the bag window.", "/gui bags does the same."
    end },
    { "quests", "Quests", function()
        return "Click", "Click a quest to see it on the map. Right-click to follow it.", "Shift + click removes it from the list."
    end },
    { "map", "Addon buttons", function()
        return "Click", "Click the medallion on the minimap to see the buttons of your addons.",
            "Right-click it to change between experience, reputation and honor."
    end },
    { "explorer", "Show the interface", function()
        return Bound("GONKASTUI_PEEK") or "No key yet", "Explorer Mode hides the interface. Hold this key to see it.",
            "Set it in the game's Options > Keybindings > AddOns."
    end },
    { "all", "Edit Mode", function(w)
        return "/gui edit", "Drag each piece where you want it, resize it with the mouse wheel. Right-click puts it back.",
            C.FreeLayout(w.layout) and "/gui edit reset puts them all back." or "Your frame and your target's stay in place. /gui edit reset puts all back."
    end },
    { "all", "Options", function()
        return Bound("GONKASTUI_OPTIONS") or "/gui", "Everything you chose here, and much more.", "/gui welcome opens this window again."
    end },
}
local function Native() return ns.Pad and ns.Pad.Native() or false end

local WORDS = { PADFORWARD = "Menu", PAD4 = "Y", PADLSHOULDER = "LB", PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT",
    PADDUP = "Up", PAD2 = "B", PADDRIGHT = "Right" }
local function Keys(...)
    local out = {}
    for i, key in ipairs({ ... }) do out[i] = ns.Pad.Icon(key) or WORDS[key] end
    return table.concat(out, " + ")
end

local PAD_CONTROLS = {
    [1] = { "Radial menu", function()
        return Keys("PADFORWARD"), "Point with the right stick and release: character, bags, map, spells and more.",
            "Inside: left for favorites, right for the GonkastUI options, up for emotes, B to close."
    end },
    [2] = { "Menu of your target", function()
        return Keys("PAD4"), "With a target: invite, whisper, trade, inspect, set focus...", "For yourself or an ally, target them first."
    end },
    [3] = { "Pick a target", function()
        return Keys("PADLSHOULDER") .. " / " .. Keys("PADRSHOULDER"), "The left one picks allies, the right one enemies.",
            "B cancels your spell. With nothing to cancel, it clears the target."
    end },
    [4] = { "Change bar", function()
        return Keys("PADLTRIGGER") .. " / " .. Keys("PADRTRIGGER"), "Hold one, or both, and the buttons show another bar.",
            "Hold LB and RB, then left or right, to turn the page."
    end },
    [5] = { "Bags", function()
        return Keys("PADLSHOULDER", "PADRSHOULDER", "PAD2"), "Opens your bags. They are in the radial menu too.",
            "In a window: D-pad to move, A to choose, X to use, B to close."
    end },
    [6] = { "Quests", function()
        return Keys("PADLSHOULDER", "PADRSHOULDER", "PADDUP"), "Opens your quests.", "The map is in the radial menu."
    end },
    [8] = { "Show the interface", function()
        return Keys("PADLSHOULDER", "PADRSHOULDER"), "Explorer Mode hides the interface. Hold both to see it.",
            "Your bar also shows with a target, and in combat."
    end },
    [10] = { "Options", function()
        return Keys("PADFORWARD", "PADDRIGHT"), "Everything you chose here, and much more.", "/gui welcome opens this window again."
    end },
}
local STEPS = { "Your look", "Fine-tune", "Ready" }
local LOOK, TUNE, LAST = 1, 2, 3
local REMEMBER, WITH_PAD = { 1, 2, 3, 7, 8, 10 }, { 1, 2, 3, 4, 5, 6, 7, 8, 10 }
local MARKS = {
    ["Your frame"] = { "frames", "You" }, ["Your target"] = { "frames", "Your target" },
    ["You and your target"] = { "frames", "You and your target" }, ["Group"] = { "frames", "Your group" },
    ["Nameplates"] = { "plates" }, ["Action bars"] = { "bars" }, ["Minimap"] = { "map" }, ["Quests"] = { "quests" },
}
local ON_DEMAND = { bags = true, radial = true }
local CAST_AT = {
    classic = { { 0, 0 }, { 0, 0 } },
    split = { { -157, 221 }, { 157, 710 } },
    corners = { { -655, 82 }, { 673, 67 } },
    plates = { { 10, 68 }, { 220, 188 } },
    modern = { { 0, 101 }, { 456, 475 } },
    legacy = { { 0, 101 }, { -407, 79 } },
}
local SWEEP_AT = {
    classic = { { "player-health-left", 0, 0, 1 }, { "player-health-right", 0, 0, 1 }, { "target-health", 0, 0, 2 } },
    split = { { "player-health-left", 0, 0, 1 }, { "player-health-right", 0, 0, 2 } },
    corners = { { "player-health-right", -765, 82, 1 }, { "player-health-left", 838, -676, 2 } },
    plates = { { "player-health-right", -110, -190, 1 }, { "player-health-left", 340, -560, 2 } },
    modern = { { "player-health-right", -596, -70, 1 }, { "player-health-left", 596, -70, 2 } },
    legacy = { { "player-health-right", -876, -754, 1 }, { "player-health-left", -225, -754, 2 } },
}
local CASTERS = { "Your cast", "Your target's cast" }

local function Sweep(area, skin, el, name, dx, dy)
    local r, k, pct = el[name .. "-fill"], Kit.MAP_W / Kit.SCREEN, 0.55
    if not (r and r.track) then return end
    local t = r.track
    local x = t.x + dx + (r.reverse and t.w * (1 - pct) or 0)
    local fill = Kit.SkinPiece(area, skin, r.fillTex, x * k, (t.y + dy) * k, t.w * pct * k, t.h * k, 2)
    local _, l, rr, top, b = C.Texture(r.fillTex, skin)
    if l then
        local cut = (rr - l) * pct
        if r.reverse then fill:SetTexCoord(rr - cut, rr, top, b) else fill:SetTexCoord(l, l + cut, top, b) end
    end
    fill:SetVertexColor(0.8, 0.62, 0.3)
    fill:SetBlendMode("ADD")
    local edge = area:CreateTexture(nil, "ARTWORK", nil, 3)
    edge:SetSize(6 * k, t.h * 0.8 * k)
    edge:SetPoint("CENTER", area, "TOPLEFT", (r.reverse and x or x + t.w * pct) * k, -(t.y + dy + t.h / 2) * k)
    edge:SetColorTexture(1, 0.9, 0.6, 1)
end

local function Picture(area, key, x, y, w, h, i)
    local k = Kit.MAP_W / Kit.SCREEN
    local icon = area:CreateTexture(nil, "ARTWORK", nil, 1)
    icon:SetTexture("Interface\\Icons\\" .. Kit.ICONS[(i - 1) % #Kit.ICONS + 1])
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetSize(w * 0.74 * k, h * 0.74 * k)
    icon:SetPoint("CENTER", area, "TOPLEFT", (x + w / 2) * k, -(y + h / 2) * k)
    local mask = area:CreateMaskTexture()
    mask:SetTexture(C.SkinFile("hexagon", C.Skin()), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    Kit.SkinPiece(area, C.Skin(), key, x * k, y * k, w * k, h * k, 2)
end

local function Line(area, x, y, w, c)
    local k = Kit.MAP_W / Kit.SCREEN
    local t = area:CreateTexture(nil, "ARTWORK", nil, 3)
    t:SetSize(w * k, 9 * k)
    t:SetPoint("TOPLEFT", area, "TOPLEFT", x * k, -y * k)
    t:SetColorTexture(c[1], c[2], c[3], 0.85)
end

local function DrawRest(root, layout, parts, marks)
    local skin, k = C.Skin(), Kit.MAP_W / Kit.SCREEN
    local el = (ns.GetConfig("Canvas", skin) or {}).el or {}
    local function Part(name, x, y, w, h)
        local area = CreateFrame("Frame", nil, root)
        area:SetAllPoints(root)
        parts[name] = area
        marks[#marks + 1] = { name, nil, x, y, w, h }
        return area
    end

    local function Shared(name)
        parts[name] = CreateFrame("Frame", nil, root)
        parts[name]:SetAllPoints(root)
        return parts[name]
    end
    local area = Shared("cast")
    for i, name in ipairs({ "player-cast", "target-cast" }) do
        local f, at = el[name .. "-frame"], (CAST_AT[layout] or CAST_AT.classic)[i]
        if f then
            Kit.DrawBar(area, skin, el, name, at[1], at[2], 0.62)
            marks[#marks + 1] = { "cast", CASTERS[i], f.x + at[1] - 8, f.y + at[2] - 8, f.w + 16, f.h + 16 }
        end
    end
    area = Shared("sweep")
    local boxes = {}
    for _, s in ipairs(SWEEP_AT[layout] or SWEEP_AT.classic) do
        Sweep(area, skin, el, s[1], s[2], s[3])
        local f, b = el[s[1] .. "-frame"], boxes[s[4]]
        if f then
            local x0, y0, x1, y1 = f.x + s[2] - 8, f.y + s[3] - 8, f.x + s[2] + f.w + 8, f.y + s[3] + f.h + 8
            boxes[s[4]] = b and { math.min(b[1], x0), math.min(b[2], y0), math.max(b[3], x1), math.max(b[4], y1) } or { x0, y0, x1, y1 }
        end
    end
    for i, b in pairs(boxes) do marks[#marks + 1] = { "sweep", CASTERS[i], b[1], b[2], b[3] - b[1], b[4] - b[2] } end

    local left, like = layout == "corners", layout == "modern" or layout == "legacy"
    local ax, ay = like and -262 or 0, like and -24 or 0
    area = Part("auras", left and 276 or 1642 + ax, left and 784 or 40 + ay, left and 246 or 238, left and 60 or 136)
    for i = 1, 5 do Picture(area, "skin/hex_frame", left and 284 + (i - 1) * 46 or 1650 + ax + (i - 1) * 46, left and 792 or 48 + ay, 38, 43, i) end
    if not left then
        for i = 1, 2 do Picture(area, "skin/hex_frame", 1788 + ax + (i - 1) * 46, 122 + ay, 38, 43, i + 1) end
    end

    area = like and Part("micro", 1582, 984, 312, 82) or Part("micro", 1598, 700, 190, 246)
    if like then Kit.DrawSlots(area, skin, 1694, 992, 34, 38, 5, 4) end
    local at = 0
    for name, e in pairs(el) do
        if like and name:find("^micro%-") and e.tex then
            if at < 11 then Kit.SkinPiece(area, skin, e.tex, (1590 + at * 27) * k, 1034 * k, 24 * k, 24 * k, 7) end
            at = at + 1
        elseif name:find("^micro%-") and e.tex then Kit.SkinPiece(area, skin, e.tex, e.x * k, e.y * k, e.w * k, e.h * k, 7) end
    end

    local cx, cy = left and 260 or 40, left and 610 or 912
    area = Part("chat", cx - 10, cy - 12, 330, 138)
    for i, c in ipairs({ { 230, 0.4, 0.85, 0.4 }, { 290, 0.6, 0.67, 1 }, { 200, 0.5, 0.85, 0.5 }, { 270, 0.9, 0.75, 0.7 }, { 220, 1, 0.6, 0.9 } }) do
        Line(area, cx, cy + (i - 1) * 24, c[1], { c[2], c[3], c[4] })
    end

    local meter, timers = ns:GetModule("DamageMeter", true), ns:GetModule("BossTimeline", true)
    if meter and meter.Spot then
        local b = meter.Spot(layout)
        area = Part("meter", b.x - 8, b.y - 8, b.w + 16, b.h + 16)
        Line(area, b.x, b.y + 6, 96, { 0.95, 0.78, 0.4 })
        for i, c in ipairs({ { 1, 0.53, 0.53, 0.93 }, { 0.86, 0.67, 0.83, 0.45 }, { 0.7, 0.78, 0.61, 0.43 }, { 0.42, 1, 0.49, 0.04 }, { 0.12, 1, 1, 1 } }) do
            local y = b.y + 46 + (i - 1) * 30
            Line(area, b.x, y, 70, { 0.9, 0.85, 0.75 })
            Line(area, b.x + b.w - 46, y, 46, { 0.9, 0.85, 0.75 })
            Line(area, b.x, y + 14, b.w * c[1], { c[2], c[3], c[4] })
        end
    end
    if timers and timers.Spot then
        local b = timers.Spot(layout)
        area = Part("timers", b.x - 8, b.y - 8, b.w + 16, b.h + 16)
        local line = area:CreateTexture(nil, "ARTWORK", nil, 0)
        line:SetSize(4 * k, b.h * k)
        line:SetPoint("TOPLEFT", area, "TOPLEFT", (b.x + 15) * k, -b.y * k)
        line:SetColorTexture(0.85, 0.65, 0.35, 0.7)
        for i, at in ipairs({ 0.1, 0.42, 0.8 }) do
            local y = b.y + b.h * at
            Kit.DrawSlots(area, skin, b.x - 3, y, 40, 40, 1, i)
            Line(area, b.x + 50, y + 15, i == 1 and 104 or 80, { 0.95, 0.85, 0.65 })
        end
    end

    area = Part("bags", 1338, 410, 500, 540)
    local bag = CreateFrame("Frame", nil, area, "BackdropTemplate")
    bag:SetPoint("TOPLEFT", area, "TOPLEFT", 1346 * k, -418 * k)
    bag:SetSize(484 * k, 524 * k)
    Kit.Carved(bag, 14, true)
    local slots = CreateFrame("Frame", nil, bag)
    slots:SetAllPoints(root)
    for i, n in ipairs({ 5, 8, 4, 8, 3, 6 }) do
        Line(slots, 1376, 484 + (i - 1) * 72, 84, { 0.95, 0.78, 0.4 })
        Kit.DrawSlots(slots, skin, 1374, 496 + (i - 1) * 72, 48, 53, n)
    end

    area = Part("radial", 640, 700, 640, 160)
    for i = 1, 8 do
        local off = (i - 4.5) / 3.5
        local x, y = 960 + off * 276, 800 - off * off * 60
        Kit.SkinPiece(area, skin, "skin/06_circular_medallion", (x - 30) * k, (y - 30) * k, 60 * k, 60 * k, 1)
        local mark = area:CreateTexture(nil, "ARTWORK", nil, 3)
        mark:SetTexture(ns.Icons.raid_targets)
        local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
        mark:SetTexCoord(col / 4, (col + 1) / 4, row / 4, (row + 1) / 4)
        mark:SetSize(34 * k, 34 * k)
        mark:SetPoint("CENTER", area, "TOPLEFT", x * k, -y * k)
    end
end

local function Mark(parent, z)
    local k = Kit.MAP_W / Kit.SCREEN * MAP
    local f = CreateFrame("Frame", nil, parent)
    local x, y = math.max(1, z[3] * k), math.max(1, z[4] * k)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    f:SetSize(math.min(z[5] * k, Kit.MAP_W * MAP - 1 - x), math.min(z[6] * k, Kit.MAP_H * MAP - 1 - y))
    local fill = f:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(f)
    fill:SetColorTexture(1, 0.78, 0.35, 0.08)
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true } }) do
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetPoint(e[1]); t:SetPoint(e[2])
        if e[3] then t:SetWidth(2) else t:SetHeight(2) end
        t:SetColorTexture(1, 0.78, 0.35, 1)
    end
    if z[2] then
        f.label = CreateFrame("Frame", nil, f)
        local back = f.label:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints(f.label)
        back:SetColorTexture(0.08, 0.05, 0.03, 0.88)
        local fs = Text(f.label, 14, "title")
        fs:SetPoint("CENTER")
        fs:SetText(z[2])
        f.label:SetSize(math.ceil(fs:GetStringWidth()) + 16, 22)
        local side = x + (f:GetWidth() - f.label:GetWidth()) / 2 < 1 and "LEFT" or ""
        if y < 40 or z.below then
            f.label:SetPoint("TOP" .. side, f, "BOTTOM" .. side, 0, -2)
        else
            f.label:SetPoint("BOTTOM" .. side, f, "TOP" .. side, 0, 2)
        end
    end
    f.part = z[1]
    return f
end

local function Module(def) return ns:GetModule(def[2], true) end

local function Blocker(def)
    local m = Module(def)
    if not (m and m.GetStandDown) or m.db.profile.ignoreStandDown then return end
    local _, title = m:GetStandDown()
    return title
end

local function Saved(def)
    local m = Module(def)
    if not (m and m.db) then return false end
    if def[1] == "explorer" then return m:IsExplorer() and true or false end
    return m.db.profile.enabled ~= false
end

local function Changes(w)
    for key, on in pairs(w.extra) do if on ~= w.was.extra[key] then return true end end
    if w.skin ~= w.was.skin or w.layout ~= w.was.layout or w.raw ~= w.was.raw or w.comb ~= w.was.comb or w.cast ~= w.was.style then return true end
    for _, d in ipairs(FEATURES) do if w.on[d[1]] ~= w.was[d[1]] then return true end end
    return false
end

local function Scene(w)
    local id = w.layout .. ":" .. w.bar .. (w.comb and ":comb" or "")
    local s = w.scenes[id]
    if not s then
        s = CreateFrame("Frame", nil, w.map)
        s:SetAllPoints(w.map)
        s.parts, s.marks = { comb = w.comb }, {}
        local art = CreateFrame("Frame", nil, s)
        art:SetSize(Kit.MAP_W, Kit.MAP_H)
        art:SetScale(MAP)
        art:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
        local list = {}
        for _, z in ipairs(Kit.DrawMap(art, w.layout, w.bar, s.parts)) do
            local def = MARKS[z[3]]
            if def then
                list[#list + 1] = { def[1], def[2], z[4], z[5], z[6], z[7], below = w.layout == "legacy" and z[3] == "Group" }
            end
        end
        DrawRest(art, w.layout, s.parts, list)
        local over = CreateFrame("Frame", nil, s)
        over:SetAllPoints(s)
        over:SetFrameLevel(s:GetFrameLevel() + 20)
        for i, z in ipairs(list) do s.marks[i] = Mark(over, z) end
        w.scenes[id] = s
    end
    for k, other in pairs(w.scenes) do other:SetShown(k == id) end
    w.scene = s
    return s
end

local function BarList(w)
    return C.BarFor(w.layout, "paged") == "stacked" and { BARS[3], w.bars[4] } or w.bars
end

local function Find(list, key)
    for _, it in ipairs(list) do if it[1] == key then return it end end
    return list[1]
end

local function Say(w, it, part, fade)
    w.say = { it = it, part = part, fade = fade }
end

local function Tell(w, name, desc, why)
    w.name:SetText(name)
    w.desc:SetText(desc)
    w.why:SetText(why)
end

local function Choices(w, row, list, pick)
    local gap, n = 8, #list
    local wide = (SIDE_W - gap * (n - 1)) / n
    for i, b in ipairs(row) do
        local it = list[i]
        b:SetShown(it ~= nil)
        b.it = it
        if it then
            b:SetWidth(wide)
            b:SetPoint("TOPLEFT", row.box, "TOPLEFT", (i - 1) * (wide + gap), 0)
            b.on(it[1] == pick)
            b.text:SetText(SHORT[it[1]] or it[2])
            C.Paint(b.text, it[1] == pick and "title" or "text")
        end
    end
end

local function RefreshLook(w)
    for _, c in ipairs(w.cards) do
        local on = c.v == w.layout
        Kit.ShowScene(c.button, c.v, THUMB_W, THUMB_H, 10.5)
        c.halo:SetShown(on)
        C.Paint(c.name, on and "title" or "text")
    end
    for key, c in pairs(w.skins) do
        c.halo:SetShown(key == w.skin)
        C.Paint(c.name, key == w.skin and "title" or "text")
    end
end

local function RefreshTune(w)
    Choices(w, w.barRow, BarList(w), w.bar)
    Choices(w, w.castRow, CASTS, w.on.cast and w.cast or "off")
    Choices(w, w.travelRow, TRAVEL, w.on.explorer and "hide" or "always")
    local at = 0
    for _, r in ipairs(w.extras) do
        local comb = r.def == COMB
        local fits = not comb or w.layout == "plates" and w.bar ~= "stacked"
        r:SetShown(fits)
        if fits then
            local on = w.extra[r.def[1]]
            if comb then on = w.comb end
            r:SetPoint("TOPLEFT", w.tune, "TOPLEFT", SIDE_X, -324 - at * ROW)
            at = at + 1
            local cur = w.say and w.say.it == r.def
            r.back:SetShown(cur and true or false)
            r.switch.Set(on)
            C.Paint(r.text, cur and "title" or on and "text" or "muted")
        end
    end
    w.partsOpen:SetPoint("TOPLEFT", w.tune, "TOPLEFT", SIDE_X, -338 - at * ROW)
    local it = w.say.it
    Tell(w, it[3] and it[5] and it[3] or it[2], it[5] and it[4] or it[3], it[5] or it[4])
end

local function RefreshParts(w)
    for i, r in ipairs(w.rows) do
        local on = w.on[FEATURES[i][1]]
        r.back:SetShown(i == w.feature)
        r.switch.Set(on)
        C.Paint(r.text, i == w.feature and "title" or on and "text" or "muted")
    end
    local def = FEATURES[w.feature]
    local key = def[1]
    Tell(w, def[3], def[4], not w.on[key] and (def[6] or "Off: the game shows its own.")
        or w.blocked[key] and ("Not running while " .. w.blocked[key] .. " is on.") or def[5])
end

local function RefreshReady(w)
    local native = Native()
    local list = native and WITH_PAD or REMEMBER
    if w.control == 0 then
        Tell(w, "That's it", "Try it on your own screen before you play.", w.layout == "plates"
            and "In this layout your frame and your target's stay in place, and take no clicks in combat."
            or "/gui opens the options, /gui welcome opens this again.")
    elseif w.control < 0 then
        Tell(w, w.control == -1 and "Edit Mode" or "Test mode",
            w.control == -1 and "Drag each piece where you want it, and resize it with the mouse wheel." or "A made-up raid on your screen, to see your frames without a group.",
            Changes(w) and "It applies what you chose and reloads first. Then it opens on its own."
                or w.control == -2 and "/gui test off ends it. It also ends when combat starts."
                or C.FreeLayout(w.layout) and "In this layout you can move everything." or "In this layout your frame and your target's stay in place.")
    end
    for _, r in ipairs(w.controls) do r:Hide() end
    for n, i in ipairs(list) do
        local r, c = w.controls[i], CONTROLS[i]
        local off = w.on[c[1]] == false
        local pad = native and PAD_CONTROLS[i]
        local key, desc, why = (pad and pad[2] or c[3])(w)
        local name = pad and pad[1] or c[2]
        r:Show()
        r:SetPoint("TOPLEFT", w.ready, "TOPLEFT", SIDE_X, -236 - (n - 1) * ROW)
        r.text:SetText(name)
        r.back:SetShown(i == w.control)
        r.key:SetText(off and "Off" or key)
        C.Paint(r.text, i == w.control and "title" or off and "muted" or "text")
        C.Paint(r.key, off and "muted" or "title")
        if i == w.control then Tell(w, name, desc, off and "Turned off in Fine-tune, Turn off whole parts." or why) end
    end
    local asks = w.on.radial ~= false and not native
    w.bind:SetShown(asks)
    if not asks then w.catch:Hide() end
    w.bind.label:SetText(w.catch:IsShown() and "Press a key..." or Bound(RADIAL_KEY) and "Change the radial menu's key" or "Set the radial menu's key")
    if asks and w.hint then w.why:SetText(w.hint) end
end

local function RefreshScene(w)
    local tune = w.step == TUNE and not w.parts
    local cur = w.parts and FEATURES[w.feature][1] or tune and w.say.part or w.control > 0 and CONTROLS[w.control][1] or "all"
    local castPart = w.cast == "health" and "sweep" or "cast"
    local shown = cur == "cast" and castPart or cur
    local fade = w.on.explorer
    if tune and w.say.fade ~= nil then fade = w.say.fade end
    local dims = cur ~= "all" and (not tune or cur == "explorer")
    local s = Scene(w)
    for _, d in ipairs(FEATURES) do
        local part = s.parts[d[1] == "cast" and castPart or d[1]]
        if part then
            local alpha = 1
            if dims and cur ~= d[1] then alpha = cur == "explorer" and fade and 0.12 or cur ~= "explorer" and 0.45 or 1 end
            part:SetShown(w.on[d[1]] and not w.blocked[d[1]] and (not ON_DEMAND[d[1]] or not tune and cur == d[1]))
            part:SetAlpha(alpha)
        end
    end
    for _, key in ipairs({ "meter", "timers" }) do
        if s.parts[key] then
            s.parts[key]:SetShown(not w.parts and w.extra[key] and true or false)
            s.parts[key]:SetAlpha(not dims and 1 or cur ~= "explorer" and 0.45 or fade and 0.12 or 1)
        end
    end
    s.parts[w.cast == "health" and "cast" or "sweep"]:Hide()
    if castPart == "sweep" and not s.parts.frames:IsShown() then s.parts.sweep:Hide() end
    for _, m in ipairs(s.marks) do
        m:SetShown(m.part == shown and s.parts[shown] ~= nil and s.parts[shown]:IsShown())
        if m.label then m.label:SetShown(tune) end
    end
end

local function Refresh(w)
    for i, b in ipairs(w.steps) do
        C.Paint(b.text, i == w.step and "title" or i < w.step and "text" or "muted")
        b.gem:SetAlpha(i > w.step and 0.6 or 1)
        b.light:SetShown(i <= w.step)
    end
    w.look:SetShown(w.step == LOOK)
    w.tune:SetShown(w.step == TUNE and not w.parts)
    w.partList:SetShown(w.parts)
    w.ready:SetShown(w.step == LAST)
    for _, f in ipairs({ w.map, w.name, w.desc, w.why }) do f:SetShown(w.step > LOOK) end
    if w.step == LOOK then
        w.catch:Hide()
        RefreshLook(w)
    else
        if w.step == LAST then RefreshReady(w)
        else
            w.catch:Hide()
            if w.parts then RefreshParts(w) else RefreshTune(w) end
        end
        RefreshScene(w)
    end
    w.back:SetShown(w.step > LOOK and not w.parts)
    w.go.label:SetText(w.parts and "Done" or w.step < LAST and "Next" or Changes(w) and "Apply & Reload" or "Finish")
    local arm = w.step == LAST and Changes(w)
    for _, b in ipairs({ w.go, w.editNow, w.testNow }) do b.Arm(arm) end
end

local function Step(w, n)
    w.step, w.parts, w.control, w.hint = n, false, 0, nil
    Say(w, Find(BARS, w.bar), "bars")
    if w.bar == "pad" then Say(w, PAD_BAR, "bars") end
    Refresh(w)
end

local function Apply(w)
    local p = ns.db.profile
    if w.skin ~= w.was.skin then p.skin = w.skin end
    if w.layout ~= w.was.layout then C.ChooseLayout(w.layout) end
    if w.raw ~= C.BarChoice() then C.SetBar(w.raw) end
    local ab = Module(FEATURES[4])
    if ab and ab.db and w.comb ~= w.was.comb then ab.db.profile.comb = w.comb end
    local cb = Module(FEATURES[3])
    if cb and cb.db and w.cast ~= w.was.style then cb.db.profile.castStyle = w.cast end
    for _, d in ipairs(FEATURES) do
        local m, on = Module(d), w.on[d[1]]
        if m and m.db and on ~= w.was[d[1]] then
            if d[1] == "explorer" then
                m:SetExplorer(on)
            else
                m.db.profile.enabled = on
            end
        end
    end
    for _, r in ipairs(w.extras) do
        local key = r.def[1]
        if r.def ~= COMB and w.extra[key] ~= w.was.extra[key] then r.def[7](w.extra[key]) end
    end
end

local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true, UNKNOWN = true, PRINTSCREEN = true }

local function StopAsking(w, hint)
    w.clash, w.hint = nil, hint
    w.catch:Hide()
    Refresh(w)
end

local function Take(w, key)
    if MODIFIERS[key] then return end
    if key == "ESCAPE" then return StopAsking(w) end
    if InCombatLockdown() then return StopAsking(w, "Keys can't be changed in combat.") end
    if w.bar == "dynamic" and MouseHold() and (key == "BUTTON4" or key == "BUTTON5") then
        w.clash, w.hint = nil, "The Dynamic bar uses that button. Press another one, or Esc to cancel."
        return Refresh(w)
    end
    key = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
    local used = GetBindingAction(key)
    if used and used ~= "" and used ~= RADIAL_KEY and w.clash ~= key then
        w.clash = key
        w.hint = ("%s is used by: %s. Press it again to replace it, or Esc to cancel."):format(
            GetBindingText and GetBindingText(key) or key, _G["BINDING_NAME_" .. used] or used)
        return Refresh(w)
    end
    local old = { GetBindingKey(RADIAL_KEY) }
    if not SetBinding(key, RADIAL_KEY) then return StopAsking(w, "The game doesn't allow that key. Try another one.") end
    for _, k in ipairs(old) do if k ~= key then SetBinding(k) end end
    SaveBindings(GetCurrentBindingSet())
    StopAsking(w)
end

local function BuildBind(self, w)
    local b = self.ActionButton(w.ready, "", false, SIDE_W)
    b:SetPoint("TOPLEFT", w.ready, "TOPLEFT", SIDE_X, -250 - #REMEMBER * ROW)
    local catch = CreateFrame("Frame", nil, w)
    catch:Hide()
    catch:SetAllPoints(UIParent)
    catch:SetFrameStrata("FULLSCREEN_DIALOG")
    catch:EnableMouse(true)
    catch:EnableKeyboard(true)
    if catch.EnableGamePadButton then catch:EnableGamePadButton(true) end
    catch:SetScript("OnKeyDown", function(_, key) Take(w, key) end)
    catch:SetScript("OnGamePadButtonDown", function(_, key) Take(w, key) end)
    catch:SetScript("OnMouseDown", function(_, button)
        local n = button == "MiddleButton" and "3" or button:match("^Button(%d+)$")
        if n then Take(w, "BUTTON" .. n) else StopAsking(w) end
    end)
    catch:RegisterEvent("PLAYER_REGEN_DISABLED")
    catch:SetScript("OnEvent", function(f)
        if f:IsShown() then StopAsking(w, "Keys can't be changed in combat.") end
    end)
    b:SetScript("OnClick", function()
        Kit.Click()
        w.control = 1
        if InCombatLockdown() then return StopAsking(w, "Keys can't be changed in combat.") end
        w.clash, w.hint = nil, "Press a key or a mouse button. Esc cancels."
        catch:Show()
        Refresh(w)
    end)
    w.bind, w.catch = b, catch
end

local function Row(parent, i, top, name)
    local r = CreateFrame("Button", nil, parent)
    r:SetSize(SIDE_W, ROW)
    r:SetPoint("TOPLEFT", parent, "TOPLEFT", SIDE_X, top - (i - 1) * ROW)
    r.back = r:CreateTexture(nil, "BACKGROUND")
    r.back:SetAllPoints(r)
    r.back:SetColorTexture(1, 0.78, 0.35, 0.13)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(r)
    hl:SetColorTexture(1, 0.9, 0.6, 0.08)
    local line = r:CreateTexture(nil, "BORDER")
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    C.PaintLine(line, 0.3)
    r.text = Text(r, 15)
    r.text:SetPoint("LEFT", r, "LEFT", 10, 0)
    r.text:SetText(name)
    return r
end

local function Head(parent, x, y, text)
    local fs = Text(parent, 16, "title")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    fs:SetText(text)
    return fs
end

local function Pill(row)
    local b = CreateFrame("Button", nil, row.box)
    b:SetSize(100, 30)
    C.Long(b, b, "action_btn_secondary", "shadow_outer", "BACKGROUND")
    local idle = C.Long(b, b, "action_btn_secondary", "base", "ARTWORK", 0)
    local act = C.Long(b, b, "action_btn_primary", "base", "ARTWORK", 1)
    C.Long(b, b, "action_btn_secondary", "hover_add", "HIGHLIGHT"):SetBlendMode("ADD")
    b.on = function(v) act:SetShown(v); idle:SetShown(not v) end
    b.text = Text(b, 14)
    b.text:SetPoint("CENTER", b, "CENTER", 0, 1)
    return b
end

local function ChoiceRow(w, y, n, part, take)
    local row = { box = CreateFrame("Frame", nil, w.tune) }
    row.box:SetPoint("TOPLEFT", w.tune, "TOPLEFT", SIDE_X, -y)
    row.box:SetSize(SIDE_W, 30)
    for i = 1, n do
        local b = Pill(row)
        local function Point()
            local fade
            if part == "explorer" then fade = b.it[1] == "hide" end
            Say(w, b.it, part, fade)
        end
        b:SetScript("OnEnter", function() Point(); Refresh(w) end)
        b:SetScript("OnClick", function()
            Point()
            take(b.it[1])
            Refresh(w)
            Kit.Click()
        end)
        row[i] = b
    end
    return row
end

local function BuildLook(w)
    local f = w.look
    local lead = Text(f, 16)
    lead:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -86)
    lead:SetText("Pick the one you like. You can change it any time.")
    w.cards, w.skins = {}, {}
    for i, it in ipairs(Kit.LAYOUTS) do
        local card = CreateFrame("Button", nil, f)
        card:SetSize(THUMB_W, THUMB_H)
        card:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 5 + (i - 1) % 3 * THUMB_X, -116 - math.floor((i - 1) / 3) * (THUMB_H + 46))
        local rim = Kit.Rim(card, 22)
        local halo = CreateFrame("Frame", nil, card, "BackdropTemplate")
        halo:SetPoint("TOPLEFT", card, "TOPLEFT", -5, 5)
        halo:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 5, -5)
        halo:SetFrameLevel(card:GetFrameLevel() + 41)
        Kit.EdgeGlow(halo)
        local lit = CreateFrame("Frame", nil, rim)
        lit:SetAllPoints(card)
        local wash = lit:CreateTexture(nil, "OVERLAY")
        wash:SetAllPoints(card)
        wash:SetColorTexture(1, 0.9, 0.7, 0.08)
        lit:Hide()
        card:SetScript("OnEnter", function() lit:Show() end)
        card:SetScript("OnLeave", function() lit:Hide() end)
        card:SetScript("OnClick", function()
            w.layout = it[1]
            if w.raw ~= "pad" then w.raw = w.picked[w.layout] or C.BarChoice(w.layout) end
            w.bar = C.BarFor(w.layout, w.raw)
            Refresh(w)
            Kit.Click()
        end)
        if ns.Pad then ns.Pad.First(card) end
        local name = Text(f, 15)
        name:SetPoint("TOPLEFT", card, "BOTTOMLEFT", -3, -7)
        name:SetText(it[2])
        local desc = Text(f, 12, "sub")
        desc:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
        desc:SetText(it[3])
        if C.FreeLayout(it[1]) then
            local free = Text(f, 13)
            free:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", 3, -8)
            free:SetText("Everything moves")
            free:SetTextColor(0.66, 0.83, 0.58)
        end
        w.cards[i] = { v = it[1], button = card, halo = halo, name = name, desc = desc }
    end
    for i, s in ipairs(C.Skins) do
        local card = Kit.SkinCard(f, s[1], SKIN_NAMES[s[1]] or s[2], SKIN_W, 27)
        local k = card:GetScale()
        card:SetPoint("TOPLEFT", f, "TOPLEFT", (PAD + (i - 1) * SKIN_X) / k, -578 / k)
        card:SetScript("OnClick", function()
            w.skin = s[1]
            Refresh(w)
            Kit.Click()
        end)
        w.skins[s[1]] = card
    end
end

local function BuildTune(w)
    local f = w.tune
    Head(f, SIDE_X, 88, "Your action bar")
    w.barRow = ChoiceRow(w, 112, 4, "bars", function(v)
        w.raw, w.bar = v, v
        w.picked[w.layout] = v ~= "pad" and v or nil
    end)
    Head(f, SIDE_X, 158, "Casts")
    w.castRow = ChoiceRow(w, 182, 3, "cast", function(v)
        w.on.cast = v ~= "off"
        if v ~= "off" then w.cast = v end
    end)
    Head(f, SIDE_X, 228, "While you travel")
    w.travelRow = ChoiceRow(w, 252, 2, "explorer", function(v) w.on.explorer = v == "hide" end)
    Head(f, SIDE_X, 298, "Extras")
    local defs = { Module(FEATURES[4]) and COMB or nil }
    for _, d in ipairs(M.EXTRAS) do
        local m = ns:GetModule(d[2], true)
        if m and m.db and m:IsEnabled() and (not m.Available or m.Available()) then defs[#defs + 1] = d end
    end
    for i, d in ipairs(defs) do
        local r = Row(f, i, -324, d[3])
        r.def, r.switch = d, Kit.Switch(r)
        r.switch:SetPoint("RIGHT", r, "RIGHT", -4, 0)
        local part = d == COMB and "bars" or d[2] == "NamePlates" and "plates" or d[1]
        local function Point() Say(w, d, part); Refresh(w) end
        local function Flip()
            if d == COMB then w.comb = not w.comb else w.extra[d[1]] = not w.extra[d[1]] end
            Point()
            Kit.Click()
        end
        r:SetScript("OnEnter", Point)
        r:SetScript("OnClick", Flip)
        r.switch:SetScript("OnClick", Flip)
        w.extras[i] = r
    end
    w.partsOpen = Kit.ActionButton(f, "Turn off whole parts", false, SIDE_W)
    w.partsOpen:SetScript("OnClick", function() w.parts = true; Refresh(w); Kit.Click() end)
end

local function BuildParts(w)
    Head(w.partList, SIDE_X, 88, "Turn off what you don't need")
    for i, d in ipairs(FEATURES) do
        local r = Row(w.partList, i, -116, d[3])
        r.switch = Kit.Switch(r)
        r.switch:SetPoint("RIGHT", r, "RIGHT", -4, 0)
        r:SetScript("OnClick", function() w.feature = i; Refresh(w); Kit.Click() end)
        r.switch:SetScript("OnClick", function()
            w.feature = i
            w.on[d[1]] = not w.on[d[1]]
            Refresh(w)
            Kit.Click()
        end)
        w.rows[i] = r
    end
end

local TRY = { edit = "edit", raid = "test raid" }
local function TryButton(w, y, label, key, control)
    local b = Kit.ReloadButton(w.ready, label, SIDE_W, true)
    b:SetPoint("TOPLEFT", w.ready, "TOPLEFT", SIDE_X, -y)
    b:SetScript("OnEnter", function() w.control, w.hint = control, nil; Refresh(w) end)
    b:SetScript("PreClick", function()
        w.reloads = Changes(w)
        if w.reloads then
            Apply(w)
            ns.db.global.welcome, ns.db.global.after = nil, key
        end
    end)
    b:SetScript("PostClick", function()
        Kit.Click()
        w:Hide()
        if not w.reloads then ns:SlashCommand(TRY[key]) end
    end)
    return b
end

local function BuildReady(self, w)
    Head(w.ready, SIDE_X, 88, "Try it")
    w.editNow = TryButton(w, 112, "Move things around: Edit Mode", "edit", -1)
    w.testNow = TryButton(w, 152, "See a raid: test mode", "raid", -2)
    Head(w.ready, SIDE_X, 208, "What to remember")
    for i, c in ipairs(CONTROLS) do
        local r = Row(w.ready, i, -236, c[2])
        r.key = Text(r, 14, "title")
        r.key:SetPoint("RIGHT", r, "RIGHT", -10, 0)
        r.key:SetWidth(150)
        r.key:SetJustifyH("RIGHT")
        r.key:SetWordWrap(false)
        r:SetScript("OnClick", function() w.control, w.hint = i, nil; Refresh(w); Kit.Click() end)
        w.controls[i] = r
    end
    BuildBind(self, w)
end

local function Build(self)
    local w = Kit.Window("GonkastUIWelcomeFrame", W, H)
    w:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
    w.scenes, w.steps, w.rows, w.controls, w.extras = {}, {}, {}, {}, {}
    for _, key in ipairs({ "look", "tune", "partList", "ready" }) do
        w[key] = CreateFrame("Frame", nil, w)
        w[key]:SetAllPoints(w)
        w[key]:Hide()
    end
    self.welcome = w

    local title = Text(w, 24, "title")
    title:SetPoint("TOPLEFT", w, "TOPLEFT", PAD, -36)
    title:SetText("Welcome to GonkastUI")

    local x = -PAD
    for i = #STEPS, 1, -1 do
        local b = CreateFrame("Button", nil, w)
        b.gem = Kit.Piece(b, "skin/05_diamond_badge", 22)
        b.gem:SetPoint("LEFT", b, "LEFT", 0, 0)
        b.light = b:CreateTexture(nil, "OVERLAY")
        b.light:SetSize(13, 13)
        b.light:SetPoint("CENTER", b.gem, "CENTER", 0, 0)
        b.light:SetTexture(C.SkinTga("fx\\gem_seal"))
        b.light:SetVertexColor(1, 0.78, 0.31)
        b.text = Text(b, 15)
        b.text:SetPoint("LEFT", b, "LEFT", 30, 0)
        b.text:SetText(STEPS[i])
        b:SetSize(math.ceil(b.text:GetStringWidth()) + 32, 40)
        b:SetPoint("TOPRIGHT", w, "TOPRIGHT", x, -28)
        x = x - b:GetWidth() - 24
        b:SetScript("OnClick", function() Step(w, i); Kit.Click() end)
        w.steps[i] = b
    end

    local map = CreateFrame("Frame", nil, w)
    map:SetPoint("TOPLEFT", w, "TOPLEFT", PAD, -92)
    map:SetSize(Kit.MAP_W * MAP, Kit.MAP_H * MAP)
    Kit.SoftShadow(map, 8)
    Kit.SoftShadow(map, 18)
    local art = map:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints(map)
    art:SetTexture(ns.API.GetMedia("FX\\options_map"))
    local rim = CreateFrame("Frame", nil, map, "BackdropTemplate")
    rim:SetPoint("TOPLEFT", map, "TOPLEFT", -6, 6)
    rim:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", 6, -6)
    rim:SetFrameLevel(map:GetFrameLevel() + 40)
    Kit.Carved(rim, 26)
    w.map = map

    w.name = Text(w, 20, "title")
    w.name:SetPoint("TOPLEFT", map, "BOTTOMLEFT", 0, -20)
    w.desc = Text(w, 16)
    w.desc:SetPoint("TOPLEFT", w.name, "BOTTOMLEFT", 0, -7)
    w.why = Text(w, 14, "sub")
    w.why:SetPoint("TOPLEFT", w.desc, "BOTTOMLEFT", 0, -7)
    for _, fs in ipairs({ w.name, w.desc, w.why }) do
        fs:SetWidth(Kit.MAP_W * MAP)
        fs:SetJustifyH("LEFT")
    end

    w.bars = { BARS[1], BARS[2], BARS[3], (C.BarChoice() == "pad" or _G.ConsolePort or ns.Pad and ns.Pad.Connected() and not Native()) and PAD_BAR or nil }
    BuildLook(w)
    BuildTune(w)
    BuildParts(w)
    BuildReady(self, w)
    w.go = Kit.ReloadButton(w, "Next", 180)
    w.go:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -PAD, 26)
    w.go:SetScript("PreClick", function()
        w.applied = w.step == LAST
        if w.applied then Apply(w) end
    end)
    w.go:SetScript("PostClick", function()
        Kit.Click()
        if w.applied then w:Hide() elseif w.parts then w.parts = false; Refresh(w) else Step(w, w.step + 1) end
    end)
    w.back = self.ActionButton(w, "Back", false, 130)
    w.back:SetPoint("RIGHT", w.go, "LEFT", -14, 0)
    w.back:SetScript("OnClick", function() Step(w, math.max(1, w.step - 1)); Kit.Click() end)

    local skip = CreateFrame("Button", nil, w)
    skip:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", PAD, 24)
    local words = Text(skip, 14, "sub")
    words:SetPoint("LEFT")
    words:SetText("Skip, I'll use it as it is")
    skip:SetSize(math.ceil(words:GetStringWidth()) + 4, 36)
    skip:SetScript("OnEnter", function() C.Paint(words, "title") end)
    skip:SetScript("OnLeave", function() C.Paint(words, "sub") end)
    skip:SetScript("OnClick", function() w:Hide() end)
    w.skip = skip

    w.padSays = function() return w.catch:IsShown() and "Cancel" or (w.parts or w.step > 1) and "Back" or "Close" end
    w.padClose = function()
        if w.catch:IsShown() then return StopAsking(w) end
        if w.parts then w.parts = false; return Refresh(w) end
        if w.step > 1 then w.back:Click() else w:Hide() end
    end

    w:RegisterEvent("UPDATE_BINDINGS")
    w:SetScript("OnEvent", function() if w:IsShown() and w.was then Refresh(w) end end)
    w:SetScript("OnHide", function() if not w:IsShown() then ns.db.global.welcome = nil end end)
    return w
end

M.Welcome = function(self)
    if self.frame then self.frame:Hide() end
    local w = self.welcome or Build(self)
    w.feature = 1
    w.catch:Hide()
    w.layout, w.bar, w.raw = C.Layout(), C.BarMode(), C.BarChoice()
    local p = ns.db.profile
    w.picked, w.skin = {}, C.SkinName(p.skin) and p.skin or C.Skins[1][1]
    local ab = Module(FEATURES[4])
    w.comb = (ab and ab.db and ab.db.profile.comb ~= false) and true or false
    local cb = Module(FEATURES[3])
    w.cast = cb and cb.db and cb.db.profile.castStyle == "health" and "health" or "bar"
    w.was, w.on, w.blocked = { skin = w.skin, layout = w.layout, raw = w.raw, comb = w.comb, style = w.cast }, {}, {}
    w.extra, w.was.extra = {}, {}
    for _, r in ipairs(w.extras) do
        if r.def ~= COMB then
            local on = r.def[6]() and true or false
            w.extra[r.def[1]], w.was.extra[r.def[1]] = on, on
        end
    end
    for _, d in ipairs(FEATURES) do
        w.on[d[1]] = Saved(d)
        w.was[d[1]] = w.on[d[1]]
        w.blocked[d[1]] = Blocker(d)
    end
    w:SetScale(math.min(1, (UIParent:GetWidth() - 40) / W, (UIParent:GetHeight() - 40) / H))
    Step(w, LOOK)
    w:Show()
end

local function FirstTime()
    if not ns.db.global.welcome or (M.welcome and M.welcome:IsShown()) then return end
    if InCombatLockdown() or not UIParent:IsShown() then
        C_Timer.After(3, FirstTime)
        return
    end
    M:Welcome()
end

local function Continue()
    if InCombatLockdown() or not UIParent:IsShown() then
        C_Timer.After(3, Continue)
        return
    end
    local key = TRY[ns.db.global.after]
    ns.db.global.after = nil
    if key then ns:SlashCommand(key) end
end

M.OnEnable = function()
    if ns.db.global.after then C_Timer.After(3, Continue) return end
    if ns.db.global.welcome then C_Timer.After(3, FirstTime) end
end
