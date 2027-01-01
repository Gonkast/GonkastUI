local _, ns = ...

local M = ns:GetModule("Options")
local C = ns.Canvas
local Kit = M.Kit
local Text, STAGE, CW = Kit.Text, Kit.STAGE, Kit.CW

local W, H = 1000, 680
local MAP = STAGE.w / Kit.MAP_W
local LIST_X, STAGE_Y = 612, 144
local SKIN_W = 83
local LAYOUT, DETAILS, READY = 1, 2, 3
local STEPS = { "Layout", "Details", "Ready" }
local ASKS = { "Where do you want everything?", "Now the details", "That's it" }

local BARS = {
    { "paged", "Paged", "One small bar of 8 buttons. Alt with the mouse wheel turns the page to your other spells." },
    { "dynamic", "Dynamic", "8 buttons. Hold Shift, Ctrl or mouse button 4 or 5 and they become another bar. The diamonds show which one is held." },
    { "stacked", "Stacked", "The game's bars: 3 of 12 buttons, always in view. In Edit Mode you add more, turn them and move each one." },
}
local PAD_BAR = { "pad", "Controller", "The same 8 buttons as Paged, played with your controller. Each one shows the button that casts it." }
local CASTS = {
    { "bar", "Own bar", "Each cast has its own bar, with the spell's icon, name and time. You can move it in Edit Mode." },
    { "health", "Health bar", "The cast fills the health bar itself, yours and your target's. Fewer bars on screen." },
    { "off", "Game's", "GonkastUI leaves casts to the game. Pick it too if you use another cast bar addon." },
}
local TRAVEL = {
    { "always", "Always there", "The interface stays on screen all the time." },
    { "hide", "Hide it", "The interface hides while you travel. It comes back in combat and with a target. Choose what hides in /gui, Travel." },
}
local COMB = { "comb", "Honeycomb bar", "Your buttons in a honeycomb by your character, only in this layout. Off: a straight row." }

local PARTS = { frames = "UnitFrames", plates = "NamePlates", bars = "ActionBars", auras = "Auras", map = "Minimap", micro = "MicroMenu", quests = "Tracker", chat = "Chat" }
local MARKS = {
    ["Your frame"] = { "frames", "You" }, ["Your target"] = { "frames", "Your target" },
    ["You and your target"] = { "frames", "You and your target" }, ["Group"] = { "frames", "Your group" },
    ["Nameplates"] = { "plates" }, ["Action bars"] = { "bars" }, ["Minimap"] = { "map" }, ["Quests"] = { "quests" },
}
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
local CASTERS = { "Your cast", "Target's cast" }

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
        for i = 0, 2 do Line(area, b.x, b.y + 28 + i * 9, b.w * 0.86, { 0.67, 0.83, 0.45 }) end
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
        f.label:SetSize(math.ceil(fs:GetStringWidth()) + 8, 22)
        local from = x + (f:GetWidth() - f.label:GetWidth()) / 2
        local side = from < 1 and "LEFT" or from + f.label:GetWidth() > Kit.MAP_W * MAP - 1 and "RIGHT" or ""
        if y < 40 or z.below then
            f.label:SetPoint("TOP" .. side, f, "BOTTOM" .. side, 0, -2)
        else
            f.label:SetPoint("BOTTOM" .. side, f, "TOP" .. side, 0, 2)
        end
    end
    f.part = z[1]
    return f
end

Kit.DrawRest = DrawRest

local function Saved(name)
    local m = ns:GetModule(name, true)
    return m and m.db and m.db.profile or nil
end

local function Changes(w)
    for _, key in ipairs({ "skin", "layout", "raw", "comb", "cast", "travel" }) do if w[key] ~= w.was[key] then return true end end
    for key, on in pairs(w.extra) do if on ~= w.was.extra[key] then return true end end
    return false
end

local function BarIn(w, layout)
    return C.BarFor(layout, w.raw == "pad" and "pad" or w.picked[layout] or layout == w.layout and w.raw or C.BarChoice(layout))
end

local function Scene(w, layout, bar)
    local id = layout .. ":" .. bar .. (w.comb and ":comb" or "")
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
        for _, z in ipairs(Kit.DrawMap(art, layout, bar, s.parts)) do
            local def = MARKS[z[3]]
            if def then
                list[#list + 1] = { def[1], def[2], z[4], z[5], z[6], z[7], below = layout == "legacy" and z[3] == "Group" }
            end
        end
        DrawRest(art, layout, s.parts, list)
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

local function Find(list, key)
    for _, it in ipairs(list) do if it[1] == key then return it end end
    return list[1]
end

local function Say(w, name, text, part, show)
    w.name:SetText(name)
    w.desc:SetText(text)
    w.part, w.show = part, show
end

local function LayoutRow(w, key)
    for _, r in ipairs(w.cards) do if r.v == key then return r end end
end

local function Stage(w)
    local show, part = w.show or {}, w.part or "all"
    for key, card in pairs(w.bigSkins) do card:SetShown(key == show.skin) end
    if show.skin and not w.bigSkins[show.skin] then
        local card = Kit.SkinCard(w.map, show.skin, 500)
        card:SetPoint("CENTER")
        card:EnableMouse(false)
        w.bigSkins[show.skin] = card
    end
    if show.skin then
        for _, s in pairs(w.scenes) do s:Hide() end
        return
    end
    local layout = show.layout or w.layout
    local s = Scene(w, layout, show.bar and C.BarFor(layout, show.bar) or BarIn(w, layout))
    local cast = show.cast or w.cast
    local hidden = show.travel or w.travel
    if part ~= "explorer" then hidden = "always" end
    for key, name in pairs(PARTS) do
        local area, p = s.parts[key], Saved(name)
        if area then
            area:SetShown(p == nil or p.enabled ~= false)
            area:SetAlpha(hidden == "hide" and 0.12 or 1)
        end
    end
    for _, key in ipairs({ "meter", "timers" }) do
        if s.parts[key] then
            s.parts[key]:SetShown(w.extra[key] and true or false)
            s.parts[key]:SetAlpha(hidden == "hide" and 0.12 or 1)
        end
    end
    for _, key in ipairs({ "bags", "radial" }) do s.parts[key]:Hide() end
    s.parts.cast:SetShown(cast == "bar" and hidden ~= "hide")
    s.parts.sweep:SetShown(cast == "health" and s.parts.frames:IsShown() and hidden ~= "hide")
    local lit = part == "cast" and cast == "health" and "sweep" or part
    for _, m in ipairs(s.marks) do m:SetShown(m.part == lit and s.parts[lit] ~= nil and s.parts[lit]:IsShown()) end
end

local function Choices(row, list, pick)
    local gap, n = 8, #list
    local wide = (CW - gap * (n - 1)) / n
    for i, b in ipairs(row) do
        local it = list[i]
        b:SetShown(it ~= nil)
        b.it = it
        if it then
            b:SetWidth(wide)
            b:SetPoint("TOPLEFT", row.box, "TOPLEFT", (i - 1) * (wide + gap), 0)
            b.on(it[1] == pick)
            b.text:SetText(it[1] == "pad" and "Pad" or it[2])
            C.Paint(b.text, it[1] == pick and "title" or "text")
        end
    end
end

local function BarList(w)
    return C.BarFor(w.layout, "paged") == "stacked" and { BARS[3], w.bars[4] } or w.bars
end

local function Refresh(w)
    for i, b in ipairs(w.steps) do
        C.Paint(b.text, i == w.step and "title" or i < w.step and "text" or "muted")
        b.gem:SetAlpha(i > w.step and 0.6 or 1)
        b.light:SetShown(i <= w.step)
    end
    w.ask:SetText(ASKS[w.step])
    w.look:SetShown(w.step == LAYOUT)
    w.tune:SetShown(w.step == DETAILS)
    w.ready:SetShown(w.step == READY)
    if w.step == LAYOUT then
        w.cards.Refresh(w.layout)
    elseif w.step == DETAILS then
        for key, c in pairs(w.skins) do c.gold:SetShown(key == w.skin) end
        w.skinName:SetText(C.SkinName(w.skin) or "")
        Choices(w.barRow, BarList(w), w.bar)
        Choices(w.castRow, CASTS, w.cast)
        Choices(w.travelRow, TRAVEL, w.travel)
        w.combRow:SetShown(w.layout == "plates" and w.bar ~= "stacked" and Saved("ActionBars") ~= nil)
        w.combRow.switch.Set(w.comb)
    else
        for _, r in ipairs(w.extras) do r.switch.Set(w.extra[r.def[1]]) end
    end
    w.back:SetShown(w.step > LAYOUT)
    w.skip:SetShown(w.step < READY)
    local arm = w.step == READY and Changes(w)
    w.go.label:SetText(w.step < READY and "Next" or arm and "Apply & Reload" or "Finish")
    for _, b in ipairs({ w.go, w.nexts[1], w.nexts[2], w.nexts[3] }) do b.Arm(arm) end
    Stage(w)
end

local function Step(w, n)
    w.step = n
    if w.pointed then w.pointed.glow:Hide(); w.pointed = nil end
    if n == LAYOUT then
        local r = LayoutRow(w, w.layout)
        Say(w, r.label, r.desc, "frames")
    elseif n == DETAILS then
        local it = w.bar == "pad" and PAD_BAR or Find(BARS, w.bar)
        Say(w, it[2], it[3], "bars")
    else
        Say(w, LayoutRow(w, w.layout).label .. ", in " .. (C.SkinName(w.skin) or ""), "This is how it stays. Add what you like, or try it on your own screen before you play.", "all")
    end
    Refresh(w)
end

local function Apply(w)
    local p = ns.db.profile
    if w.skin ~= w.was.skin then p.skin = w.skin end
    if w.layout ~= w.was.layout then C.ChooseLayout(w.layout) end
    if w.raw ~= C.BarChoice() then C.SetBar(w.raw) end
    local bars, casts, fader = Saved("ActionBars"), Saved("CastBar"), ns:GetModule("Fader", true)
    if bars and w.comb ~= w.was.comb then bars.comb = w.comb end
    if casts and w.cast ~= w.was.cast then
        casts.enabled = w.cast ~= "off"
        if w.cast ~= "off" then casts.castStyle = w.cast end
    end
    if fader and w.travel ~= w.was.travel then fader:SetExplorer(w.travel == "hide") end
    for _, r in ipairs(w.extras) do
        local key = r.def[1]
        if w.extra[key] ~= w.was.extra[key] then r.def[7](w.extra[key]) end
    end
end

local function Light(w, row)
    if w.pointed == row then return end
    if w.pointed then w.pointed.glow:Hide() end
    w.pointed = row
    row.glow:Show()
end

local function Head(parent, y, text)
    local fs = Text(parent, 16, "title")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", LIST_X, -y)
    fs:SetText(text)
    return fs
end

local function SwitchRow(w, parent, y, name, point, flip)
    local r = CreateFrame("Button", nil, parent)
    r:SetSize(CW, 50)
    r:SetPoint("TOPLEFT", parent, "TOPLEFT", LIST_X, -y)
    Kit.Lit(r)
    local line = r:CreateTexture(nil, "BORDER")
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    C.PaintLine(line, 0.5)
    r.text = Text(r, 15)
    r.text:SetPoint("LEFT", r, "LEFT", 0, 0)
    r.text:SetText(name)
    r.switch = Kit.Switch(r)
    r.switch:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    local function Point() Light(w, r); point(); Refresh(w) end
    local function Flip() flip(); Point(); Kit.Click() end
    r:SetScript("OnEnter", Point)
    r:SetScript("OnClick", Flip)
    r.switch:SetScript("OnClick", Flip)
    return r
end

local function Pill(row)
    local b = CreateFrame("Button", nil, row.box)
    b:SetSize(100, 34)
    C.Long(b, b, "action_btn_secondary", "shadow_outer", "BACKGROUND")
    local idle = C.Long(b, b, "action_btn_secondary", "base", "ARTWORK", 0)
    local act = C.Long(b, b, "action_btn_primary", "base", "ARTWORK", 1)
    C.Long(b, b, "action_btn_secondary", "hover_add", "HIGHLIGHT"):SetBlendMode("ADD")
    b.on = function(v) act:SetShown(v); idle:SetShown(not v) end
    b.text = Text(b, 14)
    b.text:SetPoint("CENTER", b, "CENTER", 0, 1)
    return b
end

local function ChoiceRow(w, y, n, part, field, take)
    local row = { box = CreateFrame("Frame", nil, w.tune) }
    row.box:SetPoint("TOPLEFT", w.tune, "TOPLEFT", LIST_X, -y)
    row.box:SetSize(CW, 34)
    for i = 1, n do
        local b = Pill(row)
        local function Point() Say(w, b.it[2], b.it[3], part, { [field] = b.it[1] }) end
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
    w.cards = Kit.LayoutRows(w.look, LIST_X, 142, 77, function(row)
        Light(w, row)
        Say(w, row.label, row.desc, "frames", { layout = row.v })
        Refresh(w)
    end, function(row)
        w.layout = row.v
        if w.raw ~= "pad" then w.raw = w.picked[row.v] or C.BarChoice(row.v) end
        w.bar = C.BarFor(row.v, w.raw)
        Say(w, row.label, row.desc, "frames")
        Refresh(w)
    end)
    for _, r in ipairs(w.cards) do if ns.Pad then ns.Pad.First(r) end end
end

local function BuildTune(w)
    local f = w.tune
    Head(f, 142, "Skin")
    w.skinName = Text(f, 15)
    w.skinName:SetPoint("TOPRIGHT", f, "TOPLEFT", LIST_X + CW, -143)
    w.skins = {}
    local good, apart = 0, 0
    for _, s in ipairs(C.Skins) do
        local across, down
        if s[3] then
            apart = apart + 1
            across, down = apart, 1
        else
            across, down = good, 0
            good = good + 1
        end
        local card = Kit.SkinCard(f, s[1], SKIN_W)
        local k = card:GetScale()
        card:SetPoint("TOPLEFT", f, "TOPLEFT", (LIST_X + across * (SKIN_W + 9)) / k, -(170 + down * 54) / k)
        card.gold = Kit.Gold(card)
        card.gold:SetScale(1 / k)
        local function Point() Say(w, s[2], s[3] and "Rexxar, Hunter and Winter are not recommended for now. They still work, but they may be redone." or "The frames, the bars and the windows, all in the same material.", "skin", { skin = s[1] }) end
        card:SetScript("OnEnter", function() Point(); Refresh(w) end)
        card:SetScript("OnClick", function()
            w.skin = s[1]
            Point()
            Refresh(w)
            Kit.Click()
        end)
        w.skins[s[1]] = card
    end
    w.apart = Text(f, 12)
    w.apart:SetPoint("LEFT", f, "TOPLEFT", LIST_X, -247)
    w.apart:SetWidth(SKIN_W)
    w.apart:SetJustifyH("LEFT")
    w.apart:SetTextColor(ns.Panel.WARN[1], ns.Panel.WARN[2], ns.Panel.WARN[3])
    w.apart:SetText("Not advised for now")
    Head(f, 290, "Action bar")
    w.barRow = ChoiceRow(w, 316, 4, "bars", "bar", function(v)
        w.raw, w.bar = v, v
        w.picked[w.layout] = v ~= "pad" and v or nil
    end)
    Head(f, 370, "Casts")
    w.castRow = ChoiceRow(w, 396, 3, "cast", "cast", function(v) w.cast = v end)
    Head(f, 450, "While you travel")
    w.travelRow = ChoiceRow(w, 476, 2, "explorer", "travel", function(v) w.travel = v end)
    w.combRow = SwitchRow(w, f, 534, COMB[2], function() Say(w, COMB[2], COMB[3], "bars") end, function() w.comb = not w.comb end)
end

local TRY = { edit = "edit", raid = "test raid", options = "options" }
local NEXTS = {
    { "edit", "repair", "Move things around", "Edit Mode", "Drag each piece where you want it, and resize it with the mouse wheel." },
    { "raid", "need", "See a raid", "Test mode", "A made-up raid on your screen, to see your frames without a group. /gui test off ends it." },
    { "options", "misc", "Everything else", "/gui", "All the options, with a picture of each one." },
}
local function BuildReady(w)
    local f = w.ready
    Head(f, 142, "Extras")
    for _, d in ipairs(M.EXTRAS) do
        local m = ns:GetModule(d[2], true)
        if m and m.db and m:IsEnabled() and (not m.Available or m.Available()) then
            local i = #w.extras + 1
            local r = SwitchRow(w, f, 166 + (i - 1) * 52, d[3],
                function() Say(w, d[3], d[4] .. " " .. d[5], d[2] == "NamePlates" and "plates" or d[1]) end,
                function() w.extra[d[1]] = not w.extra[d[1]] end)
            r.def = d
            w.extras[i] = r
        end
    end
    Head(f, 398, "And then")
    for i, it in ipairs(NEXTS) do
        local b, grow = Kit.IconButton(f, it[2], 42, 21, 0)
        b:SetSize(CW, 56)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", LIST_X, -(424 + (i - 1) * 60))
        Kit.Lit(b)
        b.text:SetPoint("LEFT", b, "LEFT", 60, 0)
        b.text:SetText(it[3])
        b.to = Text(b, 14, "sub")
        b.to:SetPoint("RIGHT", b, "RIGHT", 0, 0)
        b.to:SetText(it[4])
        Kit.Secured(b, f)
        b:SetScript("OnEnter", function()
            grow(47)
            Light(w, b)
            Say(w, it[3], (Changes(w) and "It applies what you chose and reloads first. " or "") .. it[5], "all")
            Refresh(w)
        end)
        b:SetScript("OnLeave", function() grow(42) end)
        b:SetScript("PreClick", function()
            w.reloads = Changes(w)
            if w.reloads then
                Apply(w)
                ns.db.global.welcome, ns.db.global.after = nil, it[1]
            end
        end)
        b:SetScript("PostClick", function()
            Kit.Click()
            w:Hide()
            if not w.reloads then ns:SlashCommand(TRY[it[1]]) end
        end)
        w.nexts[i] = b
    end
end

local function Build(self)
    local w = Kit.Window("GonkastUIWelcomeFrame", W, H)
    w:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
    w.scenes, w.steps, w.extras, w.nexts, w.bigSkins = {}, {}, {}, {}, {}
    self.welcome = w
    Kit.Rule(w, 88)
    for _, key in ipairs({ "look", "tune", "ready" }) do
        w[key] = CreateFrame("Frame", nil, w)
        w[key]:SetAllPoints(w)
        w[key]:Hide()
    end

    local house = w:CreateTexture(nil, "ARTWORK")
    house:SetSize(50, 50)
    house:SetPoint("TOPLEFT", w, "TOPLEFT", 28, -22)
    C.SetIcon(house, ns.Icons.housing)
    C.IconShadow(w, house, "BORDER")
    local title = Text(w, 22, "title")
    title:SetPoint("TOPLEFT", w, "TOPLEFT", 92, -25)
    title:SetText("Welcome to GonkastUI")
    local later = Text(w, 14, "sub")
    later:SetPoint("TOPLEFT", w, "TOPLEFT", 92, -54)
    later:SetText("You can change all of it later with /gui")

    local x = -28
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
        b:SetPoint("TOPRIGHT", w, "TOPRIGHT", x, -27)
        x = x - b:GetWidth() - 22
        b:SetScript("OnClick", function() Step(w, i); Kit.Click() end)
        w.steps[i] = b
    end

    w.ask = Text(w, 18)
    w.ask:SetPoint("TOPLEFT", w, "TOPLEFT", 32, -106)
    local map = CreateFrame("Frame", nil, w)
    map:SetPoint("TOPLEFT", w, "TOPLEFT", STAGE.x, -STAGE_Y)
    map:SetSize(STAGE.w, STAGE.h)
    local art = map:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints(map)
    art:SetTexture(ns.API.GetMedia("FX\\options_map"))
    Kit.Rim(map, 28)
    w.map = map
    w.name = Text(w, 20, "title")
    w.name:SetPoint("TOPLEFT", map, "BOTTOMLEFT", 4, -16)
    w.desc = Text(w, 15)
    w.desc:SetPoint("TOPLEFT", w.name, "BOTTOMLEFT", 0, -9)
    w.desc:SetSpacing(4)
    for _, fs in ipairs({ w.name, w.desc }) do
        fs:SetWidth(STAGE.w - 8)
        fs:SetJustifyH("LEFT")
    end

    local native = ns.Pad and ns.Pad.Native()
    w.bars = { BARS[1], BARS[2], BARS[3], (C.BarChoice() == "pad" or _G.ConsolePort or ns.Pad and ns.Pad.Connected() and not native) and PAD_BAR or nil }
    BuildLook(w)
    BuildTune(w)
    BuildReady(w)
    w.go = Kit.ReloadButton(w, "Next", 164)
    w.go:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -26, 22)
    w.go:SetScript("PreClick", function()
        w.applied = w.step == READY
        if w.applied then Apply(w) end
    end)
    w.go:SetScript("PostClick", function()
        Kit.Click()
        if w.applied then w:Hide() else Step(w, w.step + 1) end
    end)
    w.back = self.ActionButton(w, "Back", false, 120)
    w.back:SetPoint("RIGHT", w.go, "LEFT", -10, 0)
    w.back:SetScript("OnClick", function() Step(w, math.max(1, w.step - 1)); Kit.Click() end)

    local skip = CreateFrame("Button", nil, w)
    skip:SetPoint("BOTTOMLEFT", w, "BOTTOMLEFT", 32, 19)
    local words = Text(skip, 14, "sub")
    words:SetPoint("LEFT")
    words:SetText("Skip, use it as it is")
    skip:SetSize(math.ceil(words:GetStringWidth()) + 4, 36)
    skip:SetScript("OnEnter", function() C.Paint(words, "title") end)
    skip:SetScript("OnLeave", function() C.Paint(words, "sub") end)
    skip:SetScript("OnClick", function() w:Hide() end)
    w.skip = skip

    w.padSays = function() return w.step > 1 and "Back" or "Close" end
    w.padClose = function() if w.step > 1 then w.back:Click() else w:Hide() end end
    w:SetScript("OnHide", function() if not w:IsShown() then ns.db.global.welcome = nil end end)
    return w
end

M.Welcome = function(self)
    if self.frame then self.frame:Hide() end
    local w = self.welcome or Build(self)
    w.layout, w.bar, w.raw, w.picked = C.Layout(), C.BarMode(), C.BarChoice(), {}
    local p = ns.db.profile
    w.skin = C.SkinName(p.skin) and p.skin or C.Skins[1][1]
    local bars, casts, fader = Saved("ActionBars"), Saved("CastBar"), ns:GetModule("Fader", true)
    w.comb = bars ~= nil and bars.comb ~= false
    w.cast = casts and (casts.enabled == false and "off" or casts.castStyle == "health" and "health") or "bar"
    w.travel = fader and fader:IsExplorer() and "hide" or "always"
    w.was, w.extra = { skin = w.skin, layout = w.layout, raw = w.raw, comb = w.comb, cast = w.cast, travel = w.travel, extra = {} }, {}
    for _, r in ipairs(w.extras) do
        local on = r.def[6]() and true or false
        w.extra[r.def[1]], w.was.extra[r.def[1]] = on, on
    end
    w:SetScale(math.min(1, (UIParent:GetWidth() - 40) / W, (UIParent:GetHeight() - 40) / H))
    Step(w, LAYOUT)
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
