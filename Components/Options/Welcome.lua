local _, ns = ...

local M = ns:GetModule("Options")
local C = ns.Canvas
local Kit = M.Kit
local Text = Kit.Text

local W, H, PAD = 1120, 660, 40
local MAP = 680 / Kit.MAP_W
local SIDE_X, SIDE_W = 752, 328
local ROW = 36

local LAYOUTS = {
    { "classic", "Classic", "You at the bottom, your target at the top.",
        "The original GonkastUI design. A good first choice." },
    { "split", "Split", "One frame for both: you on the left half, your target on the right.",
        "Compare both health bars without moving your eyes." },
    { "corners", "Corners", "You at the bottom left, your target at the top right.",
        "The center stays clear, with an over-the-shoulder camera." },
    { "plates", "Nameplates", "Your frame stays by your character, your target's by its nameplate.",
        "For action play: shoulder camera and a honeycomb bar you can turn off." },
}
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
    { "off", "The game's own", "GonkastUI leaves casts to the game's bar.",
        "Pick it too if you use another cast bar addon." },
}
local PAD_BAR = { "pad", "Controller", "The same 8 buttons as Paged, played with your controller.",
    "Each button shows the controller button that casts it." }

local FEATURES = {
    { "frames", "UnitFrames", "Unit frames", "You, your target, your group and bosses.",
        "Move them wherever you like with /gui edit." },
    { "plates", "NamePlates", "Nameplates", "The health bars over enemies in the world.",
        "Steps aside by itself if you use Plater, Platynator or Kui Nameplates." },
    { "cast", "CastBar", "Cast bars", "Your casts and your target's.",
        "Choose how they look in the Cast bar step." },
    { "bars", "ActionBars", "Action bars", "Your spells, with pages, keys and controller buttons.",
        "Steps aside by itself if you use Bartender4 or Dominos." },
    { "auras", "Auras", "Buffs and debuffs", "What is on you and on your target, and how long it lasts.",
        "Each skin has its own frame for them." },
    { "map", "Minimap", "Minimap", "The round map, with your skin's frame.",
        "Steps aside by itself if you use SexyMap or BasicMinimap." },
    { "micro", "MicroMenu", "Menu buttons", "Character, talents, quests and more, in a ring around the map.",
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

local LIMITS = {
    { "In combat, those two frames take no clicks", function()
        return ActionCombat() and "Action Combat Mode uses Alt + right-click for itself."
            or "Alt + right-click: your target's menu, or yours."
    end },
    { "The action bar stays at the bottom", "The game doesn't let buttons move in combat." },
    { "Far or hidden targets use a fixed frame", "Also allies in dungeons: their nameplates are locked." },
}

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
    { "all", "Move the pieces", function()
        return "/gui edit", "Drag each piece where you want it, resize it with the mouse wheel. Right-click puts it back.", "/gui edit reset puts them all back."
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
local TITLES = { "Where do you want your frames?", "How do you want your action bar?", "How do you want to see casts?", "Turn off what you don't need", "How to use it" }
local STEPS = { "Layout", "Action bar", "Cast bar", "Features", "Controls" }
local CASTING, CHOOSING, LAST = 3, 4, 5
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
}
local SWEEP_AT = {
    classic = { { "player-health-left", 0, 0, 1 }, { "player-health-right", 0, 0, 1 }, { "target-health", 0, 0, 2 } },
    split = { { "player-health-left", 0, 0, 1 }, { "player-health-right", 0, 0, 2 } },
    corners = { { "player-health-right", -765, 82, 1 }, { "player-health-left", 838, -676, 2 } },
    plates = { { "player-health-right", -110, -190, 1 }, { "player-health-left", 340, -560, 2 } },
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

    local left = layout == "corners"
    area = Part("auras", left and 276 or 1642, left and 784 or 40, left and 246 or 238, left and 60 or 136)
    for i = 1, 5 do Picture(area, "skin/hex_frame", left and 284 + (i - 1) * 46 or 1650 + (i - 1) * 46, left and 792 or 48, 38, 43, i) end
    if not left then
        for i = 1, 2 do Picture(area, "skin/hex_frame", 1788 + (i - 1) * 46, 122, 38, 43, i + 1) end
    end

    area = Part("micro", 1598, 700, 190, 246)
    for name, e in pairs(el) do
        if name:find("^micro%-") and e.tex then Kit.SkinPiece(area, skin, e.tex, e.x * k, e.y * k, e.w * k, e.h * k, 7) end
    end

    local cx, cy = left and 260 or 40, left and 610 or 912
    area = Part("chat", cx - 10, cy - 12, 330, 138)
    for i, c in ipairs({ { 230, 0.4, 0.85, 0.4 }, { 290, 0.6, 0.67, 1 }, { 200, 0.5, 0.85, 0.5 }, { 270, 0.9, 0.75, 0.7 }, { 220, 1, 0.6, 0.9 } }) do
        Line(area, cx, cy + (i - 1) * 24, c[1], { c[2], c[3], c[4] })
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
        if y < 40 then f.label:SetPoint("TOP", f, "BOTTOM", 0, -2) else f.label:SetPoint("BOTTOM", f, "TOP", 0, 2) end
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
    if w.layout ~= w.was.layout or w.bar ~= w.was.bar or w.comb ~= w.was.comb or w.cast ~= w.was.style then return true end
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
            if def then list[#list + 1] = { def[1], def[2], z[4], z[5], z[6], z[7] } end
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

local function Refresh(w)
    local list = w.step == 1 and LAYOUTS or w.step == 2 and w.bars or CASTS
    local pick = w.step == 1 and w.layout or w.step == 2 and w.bar or w.on.cast and w.cast or "off"
    local castPart = w.cast == "health" and "sweep" or "cast"
    local def, control = FEATURES[w.feature], CONTROLS[w.control]
    local cur = w.step == LAST and control[1] or w.step == CHOOSING and def[1] or w.step == CASTING and "cast" or w.step == 2 and "bars" or "frames"
    local shown = cur == "cast" and castPart or cur
    local s = Scene(w)
    for _, d in ipairs(FEATURES) do
        local part = s.parts[d[1] == "cast" and castPart or d[1]]
        if part then
            local alpha = 1
            if w.step >= CHOOSING and cur ~= "all" and cur ~= d[1] then alpha = cur == "explorer" and w.on.explorer and 0.12 or cur ~= "explorer" and 0.45 or 1 end
            part:SetShown(w.on[d[1]] and not w.blocked[d[1]] and (not ON_DEMAND[d[1]] or w.step >= CHOOSING and cur == d[1]))
            part:SetAlpha(alpha)
        end
    end
    s.parts[w.cast == "health" and "cast" or "sweep"]:Hide()
    if castPart == "sweep" and not s.parts.frames:IsShown() then s.parts.sweep:Hide() end
    for _, m in ipairs(s.marks) do
        m:SetShown(m.part == shown and s.parts[shown] ~= nil and s.parts[shown]:IsShown())
        if m.label then m.label:SetShown(w.step == 1 or w.step == CASTING) end
    end

    w.title:SetText(TITLES[w.step])
    for i, b in ipairs(w.steps) do
        C.Paint(b.text, i == w.step and "title" or i < w.step and "text" or "muted")
        b.gem:SetAlpha(i > w.step and 0.6 or 1)
        b.light:SetShown(i <= w.step)
    end
    for i, b in ipairs(w.straps) do
        local it = w.step < CHOOSING and list[i]
        b:SetShown(it and true or false)
        if it then
            local on = it[1] == pick
            b.on(on)
            b.text:SetText(it[2])
            C.Paint(b.text, on and "title" or "text")
            if on then
                w.name:SetText(it[2]); w.desc:SetText(it[3]); w.why:SetText(it[4])
            end
        end
    end
    for i, r in ipairs(w.rows) do
        local d = FEATURES[i]
        r:SetShown(w.step == CHOOSING)
        r.back:SetShown(i == w.feature)
        r.switch.Set(w.on[d[1]])
        C.Paint(r.text, i == w.feature and "title" or w.on[d[1]] and "text" or "muted")
    end
    for i, r in ipairs(w.controls) do
        r:SetShown(w.step == LAST)
        if w.step == LAST then
            local c = CONTROLS[i]
            local off = w.on[c[1]] == false
            local pad = Native() and PAD_CONTROLS[i]
            local key, desc, why = (pad and pad[2] or c[3])(w)
            r.text:SetText(pad and pad[1] or c[2])
            r.back:SetShown(i == w.control)
            r.key:SetText(off and "Off" or key)
            C.Paint(r.text, i == w.control and "title" or off and "muted" or "text")
            C.Paint(r.key, off and "muted" or "title")
            if i == w.control then
                w.name:SetText(pad and pad[1] or c[2])
                w.desc:SetText(desc)
                w.why:SetText(off and "Turned off in the Features step." or why)
            end
        end
    end
    if w.step == CHOOSING then
        w.name:SetText(def[3])
        w.desc:SetText(def[4])
        w.why:SetText(not w.on[cur] and (def[6] or "Off: the game shows its own.")
            or w.blocked[cur] and ("Not running while " .. w.blocked[cur] .. " is on.") or def[5])
    end
    local asks = w.step == LAST and w.control == 1 and w.on.radial ~= false and not Native()
    w.bind:SetShown(asks)
    if not asks then w.catch:Hide() end
    w.bind.label:SetText(w.catch:IsShown() and "Press a key..." or Bound(RADIAL_KEY) and "Change key" or "Set key")
    if asks and w.hint then w.why:SetText(w.hint) end
    w.limits:SetShown(w.step == 1 and w.layout == "plates")
    w.combRow:SetShown(w.step == 2 and w.layout == "plates" and w.bar ~= "stacked" and Module(FEATURES[4]) ~= nil)
    w.combRow.switch.Set(w.comb)
    w.back:SetShown(w.step > 1)
    w.go.label:SetText(w.step < LAST and "Next" or Changes(w) and "Apply & Reload" or "Finish")
    w.go.Arm(w.step == LAST and Changes(w))
end

local function Apply(w)
    local p = ns.db.profile
    if w.layout ~= w.was.layout then C.ChooseLayout(w.layout) end
    if w.bar ~= w.was.bar then p.barMode = w.bar end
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
    local b = self.ActionButton(w, "Set key", false, 160)
    b:SetPoint("TOPRIGHT", w, "TOPRIGHT", -PAD, -500)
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
        if InCombatLockdown() then return StopAsking(w, "Keys can't be changed in combat.") end
        w.clash, w.hint = nil, "Press a key or a mouse button. Esc cancels."
        catch:Show()
        Refresh(w)
    end)
    w.bind, w.catch = b, catch
end

local function Row(w, i, top, name)
    local r = CreateFrame("Button", nil, w)
    r:SetSize(SIDE_W, ROW)
    r:SetPoint("TOPLEFT", w, "TOPLEFT", SIDE_X, top - (i - 1) * ROW)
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

local function Build(self)
    local w = Kit.Window("GonkastUIWelcomeFrame", W, H)
    w:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
    w.scenes, w.steps, w.straps, w.rows, w.controls = {}, {}, {}, {}, {}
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
        b:SetScript("OnClick", function() w.step = i; Refresh(w); Kit.Click() end)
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

    w.title = Text(w, 17)
    w.title:SetPoint("TOPLEFT", w, "TOPLEFT", SIDE_X, -90)
    w.bars = { BARS[1], BARS[2], BARS[3], (C.BarMode() == "pad" or _G.ConsolePort or ns.Pad and ns.Pad.Connected() and not Native()) and PAD_BAR or nil }
    for i = 1, 4 do
        local b = Kit.Strap(w, SIDE_W, 41)
        b:SetPoint("TOPLEFT", w, "TOPLEFT", SIDE_X, -130 - (i - 1) * 58)
        b.text = Text(b, 16)
        b.text:SetPoint("LEFT", b, "LEFT", 62, 0)
        b:SetScript("OnClick", function()
            if w.step == 1 then
                w.layout = LAYOUTS[i][1]
            elseif w.step == 2 then
                w.bar = w.bars[i][1]
            else
                local v = CASTS[i][1]
                w.on.cast = v ~= "off"
                if v ~= "off" then w.cast = v end
            end
            Refresh(w)
            Kit.Click()
        end)
        if ns.Pad then ns.Pad.First(b) end
        w.straps[i] = b
    end
    local limits = CreateFrame("Frame", nil, w)
    limits:SetSize(SIDE_W, 170)
    limits:SetPoint("TOPLEFT", w, "TOPLEFT", SIDE_X, -374)
    limits.title = Text(limits, 16, "title")
    limits.title:SetPoint("TOPLEFT")
    limits.title:SetText("Its limits")
    limits.lines = {}
    for i, l in ipairs(LIMITS) do
        local name = Text(limits, 14)
        name:SetPoint("TOPLEFT", limits, "TOPLEFT", 0, -28 - (i - 1) * 46)
        name:SetText(l[1])
        local why = Text(limits, 13, "sub")
        why:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
        why:SetText(type(l[2]) == "function" and l[2]() or l[2])
        limits.lines[i] = { name = name, why = why }
    end
    w.limits = limits
    local comb = CreateFrame("Button", nil, w)
    comb:SetSize(SIDE_W, 56)
    comb:SetPoint("TOPLEFT", w, "TOPLEFT", SIDE_X, -138 - #w.bars * 58)
    local glow = comb:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints(comb)
    glow:SetColorTexture(1, 0.9, 0.6, 0.08)
    comb.text = Text(comb, 16)
    comb.text:SetPoint("TOPLEFT", comb, "TOPLEFT", 10, -8)
    comb.text:SetText("Honeycomb")
    comb.desc = Text(comb, 14, "sub")
    comb.desc:SetPoint("TOPLEFT", comb.text, "BOTTOMLEFT", 0, -4)
    comb.desc:SetText("Off: the buttons go in a straight row")
    comb.switch = Kit.Switch(comb)
    comb.switch:SetPoint("RIGHT", comb, "RIGHT", -8, 0)
    local function Flip() w.comb = not w.comb; Refresh(w); Kit.Click() end
    comb:SetScript("OnClick", Flip)
    comb.switch:SetScript("OnClick", Flip)
    w.combRow = comb
    for i, d in ipairs(FEATURES) do
        local r = Row(w, i, -122, d[3])
        r.switch = Kit.Switch(r)
        r.switch:SetPoint("RIGHT", r, "RIGHT", -8, 0)
        r:SetScript("OnClick", function() w.feature = i; Refresh(w); Kit.Click() end)
        r.switch:SetScript("OnClick", function()
            w.feature = i
            w.on[d[1]] = not w.on[d[1]]
            Refresh(w)
            Kit.Click()
        end)
        w.rows[i] = r
    end
    for i, c in ipairs(CONTROLS) do
        local r = Row(w, i, -122, c[2])
        r.key = Text(r, 14, "title")
        r.key:SetPoint("RIGHT", r, "RIGHT", -10, 0)
        r.key:SetWidth(150)
        r.key:SetJustifyH("RIGHT")
        r.key:SetWordWrap(false)
        r:SetScript("OnClick", function() w.control, w.hint = i, nil; Refresh(w); Kit.Click() end)
        w.controls[i] = r
    end

    BuildBind(self, w)
    w.go = Kit.ReloadButton(w, "Next", 180)
    w.go:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -PAD, 26)
    w.go:SetScript("PreClick", function()
        w.applied = w.step == LAST
        if w.applied then Apply(w) end
    end)
    w.go:SetScript("PostClick", function()
        Kit.Click()
        if w.applied then w:Hide() else w.step = w.step + 1; Refresh(w) end
    end)
    w.back = self.ActionButton(w, "Back", false, 130)
    w.back:SetPoint("RIGHT", w.go, "LEFT", -14, 0)
    w.back:SetScript("OnClick", function() w.step = math.max(1, w.step - 1); Refresh(w); Kit.Click() end)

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

    w.padSays = function() return w.catch:IsShown() and "Cancel" or w.step > 1 and "Back" or "Close" end
    w.padClose = function()
        if w.catch:IsShown() then return StopAsking(w) end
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
    w.step, w.feature, w.control, w.hint = 1, 1, 1, nil
    w.catch:Hide()
    w.layout, w.bar = C.Layout(), C.BarMode()
    local ab = Module(FEATURES[4])
    w.comb = (ab and ab.db and ab.db.profile.comb ~= false) and true or false
    local cb = Module(FEATURES[3])
    w.cast = cb and cb.db and cb.db.profile.castStyle == "health" and "health" or "bar"
    w.was, w.on, w.blocked = { layout = w.layout, bar = w.bar, comb = w.comb, style = w.cast }, {}, {}
    for _, d in ipairs(FEATURES) do
        w.on[d[1]] = Saved(d)
        w.was[d[1]] = w.on[d[1]]
        w.blocked[d[1]] = Blocker(d)
    end
    w:SetScale(math.min(1, (UIParent:GetWidth() - 40) / W, (UIParent:GetHeight() - 40) / H))
    Refresh(w)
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

M.OnEnable = function()
    if ns.db.global.welcome then C_Timer.After(3, FirstTime) end
end
