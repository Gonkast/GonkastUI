local _, ns = ...

local C = ns.Canvas
local Kit = ns:GetModule("Options").Kit
local W, H, PAD = 958, 684, 26
local COLS, ROWS, CELL_W, CELL_H = 7, 4, 128, 90
local STEP = 1.4
local STYLES = { "hex", "round", "classic" }
local NAMES = { all = "All three", hex = "Hexagon", round = "Round", classic = "Original" }
local FILL = { hex = 128 / 97, round = 128 / 104, classic = 1.33 }
local BADGE = 2.1
local SIZES = { { "small", "Small", 20, 20 }, { "game", "Medium", 30, 30 }, { "large", "Large", 52, 35 } }
local BACKS = { { "wood", "Panel" }, { "grass", "Grass", 0.36, 0.42, 0.26 }, { "snow", "Snow", 0.84, 0.87, 0.92 } }
local MEDAL, EYE, LETTER = "skin/06_circular_medallion", "skin/08_eye_icon", "ui-hud-minimap-mail-up"

local LIST = {
    { "role_tank", "Tank", "Your group's frames" },
    { "role_healer", "Healer", "Your group's frames" },
    { "role_dps", "Damage", "Your group's frames" },
    { "role_leader", "Leader", "Your group's frames" },
    { "role_assistant", "Assistant", "Raid frames" },
    { "combat", "In combat", "The badge on your portrait" },
    { "resting", "Resting", "The badge on your portrait" },
    { "dead", "Dead", "Your group's frames" },
    { "rez", "Resurrection", "Your group's frames" },
    { "waiting", "Waiting", "Ready check, on your group's frames" },
    { "ready", "Ready", "Ready check, on your group's frames" },
    { "notready", "Not ready", "Ready check, on your group's frames" },
    { "summon", "Summon", "Your group's frames" },
    { "summonYes", "Summon accepted", "Your group's frames" },
    { "summonNo", "Summon declined", "Your group's frames" },
    { "quest", "Quest enemy", "Nameplates" },
    { "seal_norm", "Quest", "The quest tracker and the map" },
    { "seal_ready", "Quest complete", "The quest tracker and the map" },
    { "seal_camp", "Campaign", "The quest tracker" },
    { "seal_daily", "Daily", "The quest tracker" },
    { "seal_world", "World quest", "The quest tracker" },
    { "mail", "Mail", "Next to the minimap" },
    { "tracking", "Tracking", "The minimap medallion, with the mouse wheel" },
    { "calendar", "Calendar", "The minimap medallion, with the mouse wheel" },
    { "eye", "Group finder", "Next to the minimap, while you are in a queue" },
    { "clean", "Clean up", "Your bags and the bank" },
    { "repair", "Repair", "Merchants" },
    { "key", "Dungeon", "The quest tracker, inside a dungeon" },
}
local LOOPS = {
    { "Ready check", { "waiting", "ready", "waiting", "notready" } },
    { "Summon", { "summon", "summonYes", "summon", "summonNo" } },
    { "Quest", { "seal_norm", "seal_ready" } },
    { "Your badge", { "resting", "combat" } },
    { "Group member", { "dead", "rez" } },
    { "Group finder", { "eye_left", "eye", "eye_right", "eye_closed", "eye_up", "eye", "eye_down", "eye_closed" } },
}
local OLD = {
    mail = { atlas = LETTER, w = 0.56, h = 0.42 },
    tracking = { atlas = "ui-hud-minimap-tracking-up", w = 0.55, h = 0.55 },
    calendar = { atlas = "ui-hud-calendar-1-up", w = 0.55, h = 0.55 },
    clean = { file = "Interface\\Icons\\INV_Misc_Bag_10", w = 0.6, h = 0.6 },
    repair = { key = "micromenu/02_crossed_hammers", w = 0.6, h = 0.6 },
}
local LABEL, PLACE = { eye_left = "Searching", eye_right = "Searching", eye_up = "Searching", eye_down = "Searching", eye_closed = "Blinking" }, {}
for _, d in ipairs(LIST) do LABEL[d[1]], PLACE[d[1]] = d[2], d[3] end
LABEL.eye = "Searching"

local T = { style = "all", size = "game", back = "wood" }
ns.IconTest = T

local function Path(style, key)
    if style == "hex" then return ns.Icons.Hex[key] end
    if key == "combat" then return ns.Icons.Emblems.combat end
    if key == "key" then key = "seal_norm" end
    if style == "round" and ns.Icons.Round[key] then return ns.Icons.Round[key] end
    local role = key:match("^role_(.+)")
    return role and ns.Icons.Roles[role] or ns.Icons.Status[key]
end

local function Plain(style, key)
    return style == "classic" and ns.GetConfig("Textures")["roles/" .. key]
end

local function ShadowOf(style, key)
    local t = Plain(style, key)
    if t then
        local s = t.shadow
        return s and s.fx and { file = ns.API.GetMedia(s.path), u = s.u, v = s.v, fx = s.fx, fy = s.fy }
    end
    if style ~= "hex" and (OLD[key] or key:find("^eye")) then return end
    if key == "key" and style ~= "hex" then key = "seal_norm" end
    if style == "hex" then return { file = ns.Icons.Hex.shadow, u = 1, v = 1, fx = 0.3, fy = 0.3 } end
    if style == "round" and ns.Icons.Round[key] then
        return { file = ns.Icons.Round.shadow, u = 1, v = 1, fx = 0.9231, fy = 0.9231 }
    end
end

local function Icon(parent)
    local i = { shadow = parent:CreateTexture(nil, "BACKGROUND", nil, 1), tex = parent:CreateTexture(nil, "ARTWORK"),
        top = parent:CreateTexture(nil, "OVERLAY") }
    i.Hide = function()
        i.shadow:Hide()
        i.tex:Hide()
        i.top:Hide()
    end
    i.Show = function(style, key, size, x, y)
        local path = Path(style, key)
        local k = size * ((key == "combat" and style ~= "hex") and BADGE or FILL[style])
        i.tex:ClearAllPoints()
        i.tex:SetSize(k, k)
        i.tex:SetPoint("CENTER", parent, "TOP", x, y)
        i.tex:SetTexCoord(0, 1, 0, 1)
        i.top:Hide()
        local t = Plain(style, key)
        if t then
            i.tex:SetSize(size * t.w / t.h, size)
            i.tex:SetTexCoord(0, t.w / t.cw, 0, t.h / t.ch)
        end
        if path then
            i.tex:SetTexture(path)
        else
            local own = OLD[key]
            C.ApplyTexture(i.tex, own and MEDAL or EYE)
            i.tex:SetSize(size, size)
            if own then
                i.top:SetTexCoord(0, 1, 0, 1)
                if own.atlas then i.top:SetAtlas(own.atlas) elseif own.file then i.top:SetTexture(own.file) else C.ApplyTexture(i.top, own.key) end
                i.top:SetSize(size * own.w, size * own.h)
                i.top:ClearAllPoints()
                i.top:SetPoint("CENTER", i.tex, "CENTER", 0, 0)
                i.top:Show()
            end
        end
        i.tex:Show()
        local s = ShadowOf(style, key)
        if s then
            i.shadow:SetTexture(s.file)
            C.PlaceShadow(i.shadow, i.tex, s)
            i.shadow:SetAlpha(C.ShadowAlpha())
        end
        i.shadow:SetShown(s and true or false)
    end
    return i
end

local function Trio(parent)
    return { Icon(parent), Icon(parent), Icon(parent) }
end

local function Draw(trio, key, y)
    local size
    for _, s in ipairs(SIZES) do if s[1] == T.size then size = T.style == "all" and s[4] or s[3] end end
    if T.style == "all" then
        for i, style in ipairs(STYLES) do trio[i].Show(style, key, size, (i - 2) * 41, y) end
    else
        trio[1].Show(T.style, key, size, 0, y)
        trio[2].Hide()
        trio[3].Hide()
    end
end

local function Saved()
    local v = ns.db.profile.iconStyle
    return (v == "classic" or v == "round") and v or "hex"
end

local function Advance(f, fresh)
    for _, l in ipairs(f.loops) do
        if not fresh then l.at = l.at % #l.keys + 1 end
        local key = l.keys[l.at]
        Draw(l.trio, key, -51)
        l.state:SetText(LABEL[key])
    end
end

local function Refresh()
    local f = T.frame
    for _, c in ipairs(f.cells) do Draw(c.trio, c.key, -34) end
    Advance(f, true)
    for _, group in ipairs({ "style", "size", "back" }) do
        for key, b in pairs(f.chips[group]) do
            local on = T[group] == key
            C.Paint(b.label, on and "title" or "muted")
            b.line:SetShown(on)
        end
    end
    local back
    for _, b in ipairs(BACKS) do if b[1] == T.back then back = b end end
    f.ground:SetShown(back[3] ~= nil)
    f.ground2:SetShown(back[3] ~= nil)
    if back[3] then
        f.ground:SetColorTexture(back[3], back[4], back[5], 1)
        f.ground2:SetColorTexture(back[3], back[4], back[5], 1)
    end
    local use = T.style ~= "all" and T.style ~= Saved()
    f.use:SetShown(use)
    f.use.Arm(use)
    f.note:SetText("In use: " .. NAMES[Saved()] .. (use and "" or T.style == "all" and ". Choose one above to see it alone." or "."))
end

local function Chip(f, group, key, text)
    local b = CreateFrame("Button", nil, f)
    b.label = Kit.Text(b, 14, "muted")
    b.label:SetPoint("CENTER", b, "CENTER", 0, 1)
    b.label:SetText(text)
    b:SetSize(math.max(44, (b.label:GetStringWidth() or 0) + 16), 24)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 6, 0)
    b.line:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -6, 0)
    b.line:SetHeight(2)
    local gold = C.Color("title")
    b.line:SetColorTexture(gold[1], gold[2], gold[3], 0.9)
    b:SetScript("OnEnter", function() C.Paint(b.label, "title") end)
    b:SetScript("OnLeave", function() C.Paint(b.label, T[group] == key and "title" or "muted") end)
    b:SetScript("OnClick", function()
        T[group] = key
        Kit.Click()
        Refresh()
    end)
    f.chips[group][key] = b
    return b
end

local function Row(f, group, list, title, from, x, y)
    local t = Kit.Text(f, 12, "sub")
    t:SetPoint("TOPLEFT", f, "TOPLEFT", x, y - 6)
    t:SetText(title)
    f.heads[#f.heads + 1] = t
    local last
    for _, d in ipairs(list) do
        local b = Chip(f, group, d[1], d[2])
        if last then b:SetPoint("LEFT", last, "RIGHT", 2, 0) else b:SetPoint("TOPLEFT", f, "TOPLEFT", x + from, y) end
        last = b
    end
end

local function Ground(box)
    local t = box:CreateTexture(nil, "BACKGROUND", nil, 0)
    t:SetPoint("TOPLEFT", box, "TOPLEFT", 5, -5)
    t:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -5, 5)
    return t
end

local function Build()
    local f = Kit.Window("GonkastUIIconTestFrame", W, H)
    T.frame = f
    f.chips, f.cells, f.loops, f.heads = { style = {}, size = {}, back = {} }, {}, {}, {}
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -14)
    head:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -14)
    head:SetHeight(36)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() f:StartMoving() end)
    head:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    local title = Kit.Text(head, 20, "title")
    title:SetPoint("LEFT", head, "LEFT", 2, 0)
    title:SetText("Icon test")

    local styles = { { "all", NAMES.all } }
    for _, s in ipairs(STYLES) do styles[#styles + 1] = { s, NAMES[s] } end
    Row(f, "style", styles, "Style", 40, PAD + 2, -54)
    Row(f, "size", SIZES, "Size", 34, PAD + 348, -54)
    Row(f, "back", BACKS, "Behind", 48, PAD + 562, -54)

    local box = Kit.Inset(f)
    box:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -86)
    box:SetSize(W - PAD * 2, ROWS * CELL_H + 10)
    f.box, f.ground = box, Ground(box)
    for i, d in ipairs(LIST) do
        local c = CreateFrame("Frame", nil, box)
        c.key = d[1]
        c:SetSize(CELL_W, CELL_H)
        c:SetPoint("TOPLEFT", box, "TOPLEFT", 5 + (i - 1) % COLS * CELL_W, -5 - math.floor((i - 1) / COLS) * CELL_H)
        c.trio = Trio(c)
        c.name = Kit.Text(c, 12, "text")
        c.name:SetPoint("BOTTOM", c, "BOTTOM", 0, 6)
        c.name:SetText(d[2])
        c:EnableMouse(true)
        c:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(d[2], 1, 1, 1)
            GameTooltip:AddLine(PLACE[d[1]])
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.cells[i] = c
    end

    local how = Kit.Text(f, 14, "title")
    how:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 2, -8)
    how:SetText("How they change")
    local strip = Kit.Inset(f)
    strip:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -28)
    strip:SetSize(W - PAD * 2, 112)
    f.strip, f.ground2 = strip, Ground(strip)
    local wide = (W - PAD * 2 - 10) / #LOOPS
    for i, d in ipairs(LOOPS) do
        local l = CreateFrame("Frame", nil, strip)
        l.keys, l.at = d[2], 1
        l:SetSize(wide, 102)
        l:SetPoint("TOPLEFT", strip, "TOPLEFT", 5 + (i - 1) * wide, -5)
        l.trio = Trio(l)
        l.name = Kit.Text(l, 12, "title")
        l.name:SetPoint("TOP", l, "TOP", 0, -4)
        l.name:SetText(d[1])
        l.state = Kit.Text(l, 12, "text")
        l.state:SetPoint("BOTTOM", l, "BOTTOM", 0, 4)
        f.loops[i] = l
    end

    f.note = Kit.Text(f, 13, "text")
    f.note:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD + 2, 32)
    local close = Kit.ActionButton(f, "Close", false, 120)
    close:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 22)
    close:SetScript("OnClick", function() f:Hide() end)
    f.close = close
    f.use = Kit.ReloadButton(f, "Use it & Reload", 180)
    f.use:SetPoint("RIGHT", close, "LEFT", -10, 0)
    f.use:SetScript("PreClick", function() if T.style ~= "all" then ns.db.profile.iconStyle = T.style end end)
    f.wait = 0
    f:SetScript("OnUpdate", function(_, dt)
        f.wait = f.wait + dt
        if f.wait < STEP then return end
        f.wait = 0
        Advance(f)
    end)
    f:SetScript("OnShow", Refresh)
end

T.Toggle = function()
    if not T.frame then Build() end
    T.frame:SetShown(not T.frame:IsShown())
end
