local Addon, ns = ...

local M = ns:GetModule("Options")
local C, P, Kit = ns.Canvas, ns.Panel, M.Kit
local Live, Group, Click = Kit.Live, Kit.Group, Kit.Click

local W, H, SIZE = 937, 576, 1.15
local SIDE, MIDDLE = 259, 419
local INNER, ROOM = 28, H - 4
local CW = MIDDLE - INNER * 2
local ROW_H, STEP = 28, 14
local RIGHT, VIEW = SIDE + MIDDLE + 14, SIDE - 28

local function MarkReload(self, key, on)
    self.pending = self.pending or {}
    self.pending[key or "other"] = on ~= false or nil
    local n = 0
    for _ in pairs(self.pending) do n = n + 1 end
    self.needsReload = n > 0
    if not self.applyBtn then return end
    for _, f in ipairs({ self.applyBtn, self.reloadNote }) do
        if n > 0 and not f:IsShown() then P.Arrive(f, 4) end
        f:SetShown(n > 0)
    end
    self.reloadNote:SetText(n == 0 and "Everything is saved" or n == 1 and "1 change needs a reload" or (n .. " changes need a reload"))
end

local function Dead(row)
    for _, fn in ipairs(row.needs) do
        if not fn() then return true end
    end
    return false
end

local function Paint(row)
    row.dead = Dead(row)
    if row.Mark and not row.box then
        row.Mark(row.state)
        row:SetAlpha(row.dead and 0.45 or 1)
        return
    end
    P.Tint(row.text, row.dead and P.DIM or row.hot and P.HIGH or P.NORMAL)
    if row.box then row.box.Mark(row.state, row.dead) end
    for _, c in ipairs(row.ctl) do c:SetAlpha(row.dead and 0.4 or 1) end
end

local function Hover(self, row, f)
    f.padRow = not row.grid and row or nil
    f:HookScript("OnEnter", function() self:Point(row) end)
end

local function Enlist(self, page, row, label, desc, reload)
    row.label, row.words = label, (label .. " " .. (desc or "")):lower()
    row.desc, row.reload, row.info, row.sec = desc, reload and true or false, self.INFO[label], page.sec
    row.needs, row.ctl, row.extra = {}, {}, ""
    row.Paint = function() Paint(row) end
    tinsert(self.controls, row)
    return row
end

local function Row(self, page, label, desc, reload)
    local row = Enlist(self, page, CreateFrame("Frame", nil, page), label, desc, reload)
    row:SetHeight(ROW_H)
    local lit = P.Glow(row)
    row.glow = {
        Show = function() row.hot = true; lit:Show(); Paint(row) end,
        Hide = function() row.hot = nil; lit:Hide(); Paint(row) end,
    }
    local fs = P.Text(row, 12)
    fs:SetPoint("LEFT", row, "LEFT", 28, 0)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs:SetText(label)
    row.text = fs
    row:EnableMouse(true)
    Hover(self, row, row)
    return row
end

local function Dot(row)
    local dot = P.Art(row, "dot")
    dot:SetSize(24, 24)
    dot:SetPoint("LEFT", row, "LEFT", 2, 0)
    dot:SetAlpha(0.55)
end

local function Side(self, row, ctl, gap)
    ctl:SetPoint("RIGHT", row, "RIGHT", -(gap or 0), 0)
    row.text:SetPoint("RIGHT", ctl, "LEFT", -4, 0)
    row.ctl[#row.ctl + 1] = ctl
    Hover(self, row, ctl)
    return ctl
end

local function Watch(self, row, get, reload)
    if not reload then return function() end end
    local base = get()
    return function() MarkReload(self, row.key or row, get() ~= base) end
end
Kit.Watch = Watch

local function Flip(self, row, btn, get, set, needsReload)
    local truth = function() return get() and true or false end
    local mark = Watch(self, row, truth, needsReload)
    row.Refresh = function() row.state = truth() end
    btn:SetScript("OnClick", function()
        if row.dead then return end
        set(not truth())
        mark()
        self:Refresh()
        Click(not truth())
    end)
    return row
end

local function Toggle(self, page, label, get, set, needsReload, desc)
    local row = Row(self, page, label, desc, needsReload)
    local btn = CreateFrame("Button", nil, row)
    btn:SetAllPoints(row)
    row.box = P.Box(btn, 24)
    row.box:SetPoint("LEFT", row, "LEFT", 2, 0)
    row.button = btn
    Hover(self, row, btn)
    return Flip(self, row, btn, get, set, needsReload)
end

local function Check(self, page, label, get, set, desc)
    return Toggle(self, page, label, get, set, nil, desc)
end

local function Chip(self, page, icon, label, get, set, desc)
    local row = Enlist(self, page, P.Tile(page, 85, 74, icon, label), label, desc)
    row.grid, row.button = "chip", row
    Hover(self, row, row)
    return Flip(self, row, row, get, set)
end

local function Slider(self, page, label, min, max, step, get, set, fmt, needsReload, desc)
    local row = Row(self, page, label, desc, needsReload)
    Dot(row)
    local mark = Watch(self, row, get, needsReload)
    local s = Side(self, row, P.Slide(row, 112, min, max, step), 46)
    local val = P.Text(row, 12)
    val:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    val:SetJustifyH("RIGHT")
    row.ctl[2], row.value, row.slide = val, val, s
    local busy
    local function Show(v) val:SetText(fmt and fmt(v) or tostring(v)) end
    s:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        if busy then return Show(v) end
        if row.dead then
            busy = true
            s:SetValue(get())
            busy = nil
            return
        end
        Show(v)
        if get() ~= v then
            set(v)
            mark()
            self:Picture()
        end
    end)
    row.Refresh = function()
        busy = true
        local v = get()
        s:SetValue(v == min and max or min)
        s:SetValue(v)
        Show(v)
        busy = nil
    end
    s:HookScript("OnShow", function() row.Refresh() end)
    return row
end

local function CloseList(self) P.CloseMenu(self.frame) end

local function DropRow(self, page, label, desc, needsReload, list, names)
    local row = Row(self, page, label, desc, needsReload)
    Dot(row)
    local btn, wide = P.Drop(row, 148), 148
    for _, v in ipairs(list or {}) do
        btn.value:SetText(names[v] or tostring(v))
        wide = math.max(wide, math.min(196, math.ceil(btn.value:GetUnboundedStringWidth() or 0) + 40))
    end
    btn:SetWidth(wide)
    row.drop = Side(self, row, btn)
    return row, btn
end

local function Radio(self, page, label, list, names, get, set, needsReload, desc)
    local row, btn = DropRow(self, page, label, desc, needsReload, list, names)
    local mark = Watch(self, row, get, needsReload)
    for _, v in ipairs(list) do row.extra = row.extra .. " " .. tostring(names[v] or v):lower() end
    row.Refresh = function() btn.value:SetText(names[get()] or tostring(get())) end
    row.Pick = function(v)
        if get() == v then return end
        set(v)
        mark()
        self:Refresh()
        Click()
    end
    btn:SetScript("OnClick", function()
        if row.dead then return end
        local items = {}
        for i, v in ipairs(list) do items[i] = { value = v, text = names[v] or tostring(v) } end
        P.Menu(self.frame, btn, items, get(), row.Pick)
    end)
    return row
end

local function Choice(self, page, label, list, names, get, set, desc)
    return Radio(self, page, label, list, names, get, set, nil, desc)
end

local function ButtonRow(self, page, label, desc, text, onClick, width)
    local row = Row(self, page, label, desc)
    Dot(row)
    local btn = P.Button(row, text, width or 104)
    if not width then btn:SetWidth(math.max(104, math.ceil(btn.label:GetStringWidth() or 0) + 26)) end
    btn:SetScript("OnClick", function() if not row.dead then onClick() end end)
    row.button = Side(self, row, btn)
    return row
end

Kit.ButtonRow = ButtonRow

local function Pick(self, page, col, list, get, set, needsReload, words)
    local base, rows = get(), {}
    for i, it in ipairs(list) do
        local row = Row(self, page, it[2], it[3], needsReload)
        row.extra, row.pic, row.value = words or "", it[4], it[1]
        local btn = CreateFrame("Button", nil, row)
        btn:SetAllPoints(row)
        row.box = P.Box(btn, 24, true)
        row.box:SetPoint("LEFT", row, "LEFT", 2, 0)
        row.button = btn
        Hover(self, row, btn)
        row.Refresh = function() row.state = get() == it[1] end
        btn:SetScript("OnClick", function()
            if row.dead or get() == it[1] then return end
            set(it[1])
            if needsReload then MarkReload(self, list, get() ~= base) end
            self:Refresh()
            Click()
        end)
        rows[i] = col.Add(row)
    end
    page.Start = function()
        for _, row in ipairs(rows) do if row.value == get() then return row end end
    end
    return rows
end

local function Cards(self, page, col, grid, list, get, set, needsReload, words)
    local base, rows = get(), {}
    for i, it in ipairs(list) do
        local size = self.GRIDS[grid]
        if it.before then it.before() end
        local row = Enlist(self, page, P.Card(page, size[2], size[3], it[2], grid == "skin" and 11 or 12), it[2], it[3], needsReload)
        row.grid, row.extra, row.pic, row.v, row.button, row.key = grid, words or "", it[4], it[1], row, needsReload and list or nil
        Hover(self, row, row)
        row.Refresh = function() row.state = get() == it[1] end
        row:SetScript("OnClick", function()
            if row.dead or get() == it[1] then return end
            set(it[1])
            if needsReload then MarkReload(self, list, get() ~= base) end
            self:Refresh()
            Click()
        end)
        rows[i] = col.Add(row)
    end
    page.Start = function()
        for _, row in ipairs(rows) do if row.v == get() then return row end end
    end
    page.cards = rows
    return rows
end
Kit.Cards = Cards

local function Needs(row, used, flat)
    if not row then return end
    tinsert(row.needs, used)
    if not flat then row.hang = true end
    return row
end

local function Column(page)
    page.flow, page.deep = {}, 0
    return { Add = function(row, deep)
        if not row then return end
        row.deep = page.deep + (deep or 0)
        tinsert(page.flow, row)
        return row
    end }
end

local function Note(page, col, text, warn)
    local fs = P.Text(page, 12, warn and P.WARN or P.READ)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    fs.note = true
    col.Add(fs)
    return fs
end
Kit.Note = Note

M.GRIDS = { layout = { 2, 176, 98, 127 }, skin = { 3, 115, 51, 80 }, bar = { 2, 176, 64, 93 }, chip = { 4, 85, 74, 81 } }

local function Flow(page, want)
    local y, grid, n, seen = 0, nil, 0, 0
    local function Close()
        if grid then y = y + math.ceil(n / grid[1]) * grid[4] + 4 end
        grid, n = nil, 0
    end
    for _, it in ipairs(page.flow) do
        local show = not want or not it.note and want(it) or false
        local deep = it.deep + (it.hang and 1 or 0)
        it:SetShown(show)
        if show then
            local g = it.grid and M.GRIDS[it.grid]
            if g ~= grid then
                Close()
                grid = g
            end
            it:ClearAllPoints()
            if g then
                local pitch = g[2] + (CW - g[2] * g[1]) / (g[1] - 1)
                it:SetPoint("TOPLEFT", page, "TOPLEFT", INNER + n % g[1] * pitch, -(y + 2 + math.floor(n / g[1]) * g[4]))
                n = n + 1
            elseif it.note then
                it:SetWidth(CW - 4 - deep * STEP)
                it:SetPoint("TOPLEFT", page, "TOPLEFT", INNER + 2 + deep * STEP, -(y + 5))
                local high = it:GetStringHeight()
                y = y + 12 + math.max(14, ns.API.IsSafeNumber(high) and high or 0)
            else
                it:SetPoint("TOPLEFT", page, "TOPLEFT", INNER + deep * STEP, -y)
                it:SetWidth(CW - deep * STEP)
                y = y + it:GetHeight()
            end
            if not it.note then seen = seen + 1 end
        end
    end
    Close()
    page:SetHeight(math.max(1, y))
    page.bottom = y
    return y, seen
end

local function Module(self, page, name, label, desc)
    local m = ns:GetModule(name, true)
    if not m then return end
    local row = Toggle(self, page, label,
        function() return m.db.profile.enabled ~= false end,
        function(v) m.db.profile.enabled = v end, true, desc)
    row.key = name
    row.info = self.INFO["part:" .. name] or row.info
    return row
end

local function Percent(v) return math.floor(v * 100 + 0.5) .. "%" end

local function BuildSize(self, page, col)
    local p = Live(ns.db)
    col.Add(Slider(self, page, "HUD scale", 0.6, 1.2, 0.05, C.HudScale, C.SetHudScale, Percent))
    col.Add(Slider(self, page, "Shadows", 0, 1, 0.05,
        function() return p.shadowAlpha or 1 end, function(v) p.shadowAlpha = v end, Percent, true))
    col.Add(Slider(self, page, "Shadow size", 0, 12, 1,
        function() return C.ShadowSize() end, function(v) p.shadowSize = v end,
        function(v) return math.floor(v + 0.5) .. " px" end, true))
    col.Add(Toggle(self, page, "Inner shadows",
        function() return p.innerShadow ~= false end, function(v) p.innerShadow = v end, true))
    col.Add(Toggle(self, page, "Combat animations",
        function() return p.juice ~= false end, function(v) p.juice = v end))
    col.Add(ButtonRow(self, page, "Default look", nil, "Reset look",
        function() ns.Pad.Popup("GONKASTUI_RESET_LOOK") end))
end

local function BuildText(self, page, col)
    local f = Live(ns.db, "font")
    local function live(key) return function(v) f[key] = v; C.RestyleAll() end end
    local function names(tbl)
        local t = {}
        for k, v in pairs(tbl) do t[k] = (v.name or k):gsub(" %(.*", ""):gsub("^%l", string.upper) end
        return t
    end
    local function get(key) return function() return C.FontSettings()[key] end end
    col.Add(Choice(self, page, "Font", C.FontFaceOrder, names(C.FontFaces), get("face"), live("face")))
    col.Add(Choice(self, page, "Text style", C.FontStyleOrder, names(C.FontStyles), get("style"), live("style")))
    col.Add(Choice(self, page, "Text color", C.PaletteOrder, names(C.Palettes), get("palette"), live("palette")))
    col.Add(Slider(self, page, "Text size", -2, 4, 1, get("size"), live("size"),
        function(v) return (v > 0 and "+" or "") .. v end))
    col.Add(Slider(self, page, "Text opacity", 0.6, 1, 0.05, get("alpha"), live("alpha"), Percent))
end

local function BuildPortrait(self, page, col)
    local uf = Group("UnitFrames")
    if not uf then return end
    local function live(key)
        return function(v)
            uf.db.profile[key] = v
            if uf.AimPortraits then uf.AimPortraits() end
        end
    end
    col.Add(Slider(self, page, "Face height", -0.3, 0.3, 0.01,
        function() return uf.db.profile.portraitY end, live("portraitY"),
        function(v) return ("%+d"):format(math.floor(v * 100 + 0.5)) end, nil, "Moves the face up or down"))
    col.Add(Slider(self, page, "Face size", 0.8, 2, 0.05,
        function() return uf.db.profile.portraitZoom end, live("portraitZoom"), Percent, nil, "Brings the face closer"))
end

local function BuildFrames(self, page, col)
    local uf, cb = Group("UnitFrames"), Group("CastBar")
    if cb then
        local row = Radio(self, page, "Cast bars", { "bar", "health", "off" },
            { bar = "Separate bar", health = "Fill the health bar", off = "The game's own" },
            function() return cb.db.profile.enabled == false and "off" or cb.db.profile.castStyle end,
            function(v)
                cb.db.profile.enabled = v ~= "off"
                if v ~= "off" then
                    if cb:IsEnabled() then cb:SetStyle(v) else cb.db.profile.castStyle = v end
                end
                MarkReload(self, "CastBar", (v ~= "off") ~= (cb:IsEnabled() and true or false))
            end)
        row.extra = row.extra .. " your casts and target's"
        col.Add(row)
    end
    if not uf then return end
    col.Add(Toggle(self, page, "Hide your health and mana text", function() return uf.db.profile.quietText == true end,
        function(v) if uf:IsEnabled() then uf:SetQuietText(v) else uf.db.profile.quietText = v end end, nil,
        "Until you fight or point at each bar"))
    BuildPortrait(self, page, col)
end

local function BuildGroup(self, page, col)
    local uf = Group("UnitFrames")
    if not uf then return end
    local p = Live(uf.db)
    col.Add(Toggle(self, page, "Raid frames", function() return p.raid ~= false end, function(v) p.raid = v end, true, "Off: the game's own raid frames"))
    Needs(col.Add(Toggle(self, page, "Healers' mana", function() return p.raidMana ~= false end,
        function(v) if uf:IsEnabled() then uf:SetRaidMana(v) else p.raidMana = v end end, nil,
        "A thin mana bar in the healers' raid frames")), function() return p.raid ~= false end)
    col.Add(Toggle(self, page, "Arena frames", function() return p.arena ~= false end, function(v) p.arena = v end, true, "Off: the game's own arena frames"))
    col.Add(Toggle(self, page, "Shields and incoming heals", function() return p.shields ~= false end,
        function(v) if uf:IsEnabled() then uf:SetShields(v) else p.shields = v end end, nil, "Over the health bars, yours and everyone's"))
    col.Add(Module(self, page, "GroupAlerts", "Group alerts", "Ready checks, invitations and summons"))
    if Group("TestMode") then
        col.Add(ButtonRow(self, page, "Made-up units", "To see your frames without a group", "See a raid", function() self:TryScene("raid") end))
    end
end

local function BuildAuras(self, page, col)
    local au = Group("Auras")
    if not au then return end
    local p, plates = Live(au.db), C.Layout() == "plates"
    local function Kind(key, label, desc)
        col.Add(Toggle(self, page, label, function() return p[key] ~= false end,
            function(v) p[key] = v end, true, desc))
    end
    if not C.Like() then
        Kind("playerBuffs", "Your buffs", plates and "By your frame" or "The short ones, by your frame")
        Kind("playerDebuffs", "Your debuffs", "By your frame")
    end
    Kind("targetBuffs", "Target buffs", "By its frame")
    Kind("targetDebuffs", "Target debuffs", "By its frame")
    col.Add(Radio(self, page, "On your party", { "mouse", "combat", "always" },
        { mouse = "With the mouse", combat = "In combat", always = "Always" },
        function() return p.partyShow or "mouse" end,
        function(v) au:SetPartyShow(v) end, nil, "When its buffs and debuffs show"))
    if C.Like() then Note(page, col, "Yours are all by the minimap.") end
end

local function Setting(name, key, set, on)
    return function() return Group(name).db.profile[key] == true or on and Group(name).db.profile[key] ~= false end,
        function(v)
            local m = Group(name)
            if m:IsEnabled() then m[set](m, v) else m.db.profile[key] = v end
        end
end

local alertsOn, setAlerts = Setting("UnitFrames", "smallAlerts", "SetSmallAlerts", true)
local xpOn, setXP = Setting("PlateHUD", "smallText", "SetSmallText", true)
local guildOn, setGuild = Setting("NamePlates", "guild", "SetGuild")
local function part(name, field, set)
    return function() return Group(name).db.profile[field] end, function(v)
        local m = Group(name)
        if m:IsEnabled() then m[set](m, v) else m.db.profile[field] = v end
    end
end
local meterOn, setMeter = part("DamageMeter", "on", "SetOn")
local timersOn, setTimers = part("BossTimeline", "line", "SetLine")
M.EXTRAS = {
    { "meter", "DamageMeter", "Damage meter", "The damage and healing of your group.",
        "It needs the game's own damage meter turned on. Off: the game's look.", meterOn, setMeter },
    { "timers", "BossTimeline", "Boss timers", "A line with what the boss does next.",
        "Each ability comes down as its time gets closer. Off: the game's own.", timersOn, setTimers },
    { "guild", "NamePlates", "Guild under allies' names", "The guild of other players, under their name.",
        "Out in the world. In dungeons and raids the game draws those names.", guildOn, setGuild },
    { "plates", "NamePlates", "Suggested nameplate settings", "Sets the game's own nameplate options for this interface.",
        "Nameplates for everyone, stacked, and no names twice. Off: yours come back.",
        function() return Group("NamePlates").Recommended() end, function(v) Group("NamePlates").SetRecommended(nil, v) end },
}

local function BuildAllies(self, page, col)
    local np = Group("NamePlates")
    if not np then return end
    local p = Live(np.db)
    col.Add(Toggle(self, page, "Name only", function() return p.friendlyNameOnly ~= false end,
        function(v) if np:IsEnabled() and np.SetNameOnly then np:SetNameOnly(v) else p.friendlyNameOnly = v end self:Refresh() end,
        nil, "No health bar over friendly players"))
    Needs(col.Add(Toggle(self, page, "Friendly NPCs", function() return np:NpcNames() end,
        function(v) if np:IsEnabled() then np:SetNpcNames(v) else p.npcNames = v end end, nil, "Off: the game's own names, with what they do")),
        function() return p.friendlyNameOnly ~= false end)
    Needs(col.Add(Toggle(self, page, "Guild under the name", guildOn, setGuild, nil, "The guild of other players")),
        function() return p.friendlyNameOnly ~= false end)
    Note(page, col, "In dungeons and raids the game draws those names, without the guild.")
end

local function BuildPlates(self, page, col)
    local np, uf = Group("NamePlates"), Group("UnitFrames")
    if not np then return end
    local p = Live(np.db)
    col.Add(Slider(self, page, "Size", 0.7, 1.5, 0.05, function() return p.size or 1 end,
        function(v) if np:IsEnabled() then np:SetSize(v) else p.size = v end end, Percent, nil,
        "Bar, name and icons"))
    if np.Stacking and np.Stacking() ~= nil then
        col.Add(Toggle(self, page, "Stack enemy nameplates", function() return np.Stacking() end,
            function(v) np:SetStacking(v) end, nil, "Moves them apart so they don't overlap"))
        Needs(col.Add(Radio(self, page, "Space between them", { "close", "normal", "wide" },
            { close = "Close", normal = "Normal", wide = "Wide" },
            function() return p.spacing or "normal" end,
            function(v) if np:IsEnabled() then np:SetSpacing(v) else p.spacing = v end end)), function() return np.Stacking() end)
    end
    if np.SetCastStyle then
        col.Add(Radio(self, page, "Enemy cast bars", { "bar", "line", "off" }, { bar = "Full bar", line = "Thin line", off = "Off" },
            function() return p.castBar or "bar" end,
            function(v) if np:IsEnabled() then np:SetCastStyle(v) else p.castBar = v end end))
    end
    col.Add(Radio(self, page, "Threat warning", { "bar", "edge", "off" },
        { bar = "Whole bar", edge = "Only the edge", off = "Off" },
        function() return p.threat == false and "off" or p.threatBar == false and "edge" or "bar" end,
        function(v)
            for _, m in pairs({ np, uf }) do
                if m:IsEnabled() and m.SetThreat then m:SetThreat(v ~= "off") else m.db.profile.threat = v ~= "off" end
            end
            if v == "off" then return end
            if np:IsEnabled() then np:SetThreatBar(v == "bar") else p.threatBar = v == "bar" end
        end, nil, "In a group. Yellow: it's on you"))
    col.Add(Toggle(self, page, "Class colors on enemy players", function() return p.foeClass == true end,
        function(v) if np:IsEnabled() then np:SetClassFoes(v) else p.foeClass = v end end, nil, "Off: red, like every enemy"))
    if np.Recommended then
        local row = col.Add(Toggle(self, page, "Suggested game settings", function() return np.Recommended() end,
            function(v) np.SetRecommended(nil, v) end, nil, "The game's own nameplate options, as we suggest them"))
        row.extra = row.extra .. " recommended nameplate settings"
    end
end

local function BuildNumbers(self, page, col)
    local hud = Group("PlateHUD")
    if hud and hud.SetDamageText then
        col.Add(Toggle(self, page, "Our damage numbers", function() return hud.db.profile.damageText ~= false end,
            function(v) if hud:IsEnabled() then hud:SetDamageText(v) else hud.db.profile.damageText = v end end,
            nil, "Off shows the game's own instead"))
        Needs(col.Add(Slider(self, page, "Number size", 0.7, 2, 0.1, function() return hud.db.profile.textSize or 1 end,
            function(v) hud.db.profile.textSize = v end, Percent)), function() return hud.db.profile.damageText ~= false end)
        Needs(col.Add(Toggle(self, page, "Smaller experience text", xpOn, setXP, nil, "The experience that floats over the world")),
            function() return hud.db.profile.damageText ~= false end, true)
    end
end

local function BuildPlateIcons(self, page, col)
    local np = Group("NamePlates")
    if not np then return end
    local p = Live(np.db)
    local function aura(key, label, desc)
        return col.Add(Toggle(self, page, label, function() return p[key] ~= false end,
            function(v) p[key] = v; if np:IsEnabled() then np:ApplyAuras() end end, nil, desc))
    end
    aura("plateDebuffs", "Your debuffs on enemies", "Over the name")
    aura("plateControl", "Crowd control on enemies", "Bigger, on the right")
    aura("plateBuffs", "Enemy buffs", "On the left: the important ones")
    local only = aura("aurasTargetOnly", "Only on your target", "Off shows them on every enemy")
    Needs(only, function() return p.plateDebuffs or p.plateControl or p.plateBuffs end, true)
    Needs(col.Add(Slider(self, page, "Icon size", 0.7, 1.6, 0.1, function() return p.auraSize or 1 end,
        function(v) if np:IsEnabled() then np:SetAuraSize(v) else p.auraSize = v end end, Percent)),
        function() return p.plateDebuffs or p.plateControl or p.plateBuffs end, true)
    local hud = C.Layout() == "plates" and Group("PlateHUD")
    if hud and hud.SetIconSize then
        for _, it in ipairs({ { "myIcons", "Your icon size", "Your buffs and debuffs" }, { "targetIcons", "Target's icon size", "Over its bar" } }) do
            col.Add(Slider(self, page, it[2], 0.7, 1.6, 0.1, function() return hud.db.profile[it[1]] or 1 end,
                function(v) if hud:IsEnabled() then hud:SetIconSize(it[1], v) else hud.db.profile[it[1]] = v end end, Percent, nil, it[3]))
        end
    end
end

local SMALL_BARS = { petbar = "Pet bar", stancebar = "Stance bar", totembar = "Totem bar" }
local function StandsDown()
    local ab = Group("ActionBars")
    if ab and ab.GetStandDown then return ab:GetStandDown() end
end

local function BuildBar(self, page, col)
    local ab = Group("ActionBars")
    local by, blocker = StandsDown()
    if by == "Bartender4" then
        Note(page, col, "Bartender4 has your action bars, so ours stay hidden. Explorer Mode fades its bars too.", true)
        Note(page, col, _G.LibStub("Masque", true) and "For our art on its buttons, type /msq and choose the GonkastUI skin."
            or "With the Masque addon, its buttons can wear our art.")
    elseif blocker then
        Note(page, col, "Hidden while " .. blocker .. " is on. Turn it off in the game's AddOns list and reload.", true)
    end
    local list = {
        { "paged", "Paged", "8 buttons; Alt + wheel turns the page." },
        { "stacked", "Stacked", "The game's bars, each one your way: place, buttons, rows, direction and size." },
        { "dynamic", "Dynamic", "8 buttons; hold a key to show another bar: Shift, Ctrl, mouse 4 or mouse 5. With a controller, LT, LB, RT or RB." },
        { "pad", "Controller", "Like Paged, played with your controller." },
    }
    if C.Like() then list = { list[2], list[4] } end
    for _, it in ipairs(list) do it[4] = "bars:" .. it[1] end
    for _, card in ipairs(Cards(self, page, col, "bar", list, C.BarMode, C.SetBar, true, "action bar style buttons")) do
        card.scene = Kit.BarScene(card.view, card.v, 170, 58)
    end
    if not ab then return end
    local b = Live(ab.db)
    local function dynamic() return C.BarMode() == "dynamic" end
    col.Add(Needs(Toggle(self, page, "Diamonds next to the bar", function() return b.modGems ~= false end,
        function(v) b.modGems = v; ab:ApplyModGems() end, nil, "Show which keys you are holding"), dynamic, true))
    col.Add(Needs(Toggle(self, page, "Mouse buttons 4 and 5", function() return b.mouseHold ~= false end,
        function(v) b.mouseHold = v; ab:ApplyMouseHold() end, nil, "Hold one to change bars. Off: use Alt"), dynamic, true))
    col.Add(Needs(Toggle(self, page, "Same three bars", function() return b.sameBars == true end,
        function(v) b.sameBars = v; ab:ApplySameBars() end, nil, "Bars 2 and 3 have the same spells as in Stacked"),
        function() return C.BarMode() ~= "stacked" end, true))
    if ns.Pad and ns.Pad.Native() and not blocker then
        Note(page, col, "Controller: hold LT, RT or both for the other bars, in every style. LB + RB and left or right on the d-pad turns the page.")
    end
end

local function BuildScreen(self, page, col)
    local ab = Group("ActionBars")
    if ab then
        local b, like = Live(ab.db), C.Like()
        local rows = ab:IsEnabled() and ab.rows and ab:Bars() or {}
        local function Switched(key, v)
            if not ab:SetShape(key, "on", v) and InCombatLockdown() then ns:Print("Action bars can't be changed in combat.") end
        end
        if #rows > 0 and C.FreeBars() then
            for _, bar in ipairs(rows) do
                if not bar.locked then
                    col.Add(Check(self, page, tonumber(bar.name) and "Action bar " .. bar.name or SMALL_BARS[bar.key],
                        function() return ab.Shape(bar.key).on end, function(v) Switched(bar.key, v) end,
                        "One of the game's bars. Move it and change its buttons, rows and size in Edit Mode."))
                end
            end
        elseif like then
            col.Add(Toggle(self, page, "Side bar", function() return ab.Shape("sidebar").on end,
                function(v) Switched("sidebar", v) end, nil, "12 more buttons on the right edge: the game's right bar"))
        end
        if not like then
            col.Add(Needs(Toggle(self, page, "Honeycomb", function() return b.comb ~= false end,
                function(v) b.comb = v end, true, "Only in the Nameplates layout, without Stacked"),
                function() return C.Layout() == "plates" and C.BarMode() ~= "stacked" end, true))
        end
        if select(2, UnitClass("player")) == "SHAMAN" and not C.FreeBars() then
            col.Add(Toggle(self, page, "Totem bar", function() return b.totems ~= false end,
                function(v) b.totems = v end, true, "Your totems, with the time they have left"))
        end
        col.Add(Toggle(self, page, "Hide empty buttons", function() return b.hideEmpty == true end,
            function(v) b.hideEmpty = v; ab:ApplyEmpty() end, nil, "They come back while you drag a spell"))
    end
    if _G.C_GamePad and not _G.ConsolePort then
        col.Add(Toggle(self, page, "Use a controller", function() return GetCVar("GamePadEnable") == "1" end,
            function(v) SetCVar("GamePadEnable", v and "1" or "0") end, nil, "Turns on the game's own support; no other addon needed"))
    end
end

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
                "Set its key in Action bars, Radial menu."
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
            return "Not needed", "Your bars are always visible.", "In Edit Mode you add bars, turn them and move each one."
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
    { "edit", "Edit Mode", function()
        return "/gui edit", "Drag each piece where you want it, resize it with the mouse wheel. Right-click puts it back.",
            "Moving pieces takes you out of the layout's design. /gui edit reset puts them all back."
    end },
    { "all", "Options", function()
        return Bound("GONKASTUI_OPTIONS") or "/gui", "Opens and closes this window.", "/gui welcome opens the welcome again."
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
    [6] = { "Quests and chat", function()
        return Keys("PADLSHOULDER", "PADRSHOULDER", "PADDUP") .. " / " .. Keys("PADDDOWN"), "Up opens your quests, down the chat.",
            "In the chat: A to send, X for the channel, LB and RB for the tabs, B to leave."
    end },
    [8] = { "Show the interface", function()
        return Keys("PADLSHOULDER", "PADRSHOULDER"), "Explorer Mode hides the interface. Hold both to see it.",
            "Your bar also shows with a target, and in combat."
    end },
    [10] = { "Options", function()
        return Keys("PADFORWARD", "PADDRIGHT"), "Opens and closes this window.", "/gui welcome opens the welcome again."
    end },
}
local SHOWS = { radial = "rest:radial", frames = "at:you", bars = "at:Action bars", bags = "rest:bags", quests = "at:Quests", map = "at:Minimap",
    explorer = "hides", edit = "icon:repair", all = "icon:misc" }
local BY_KEYS, WITH_PAD = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }, { 1, 2, 3, 4, 5, 6, 7, 8, 10 }

local function BuildControls(self, page, col)
    local pad = Native()
    local function Now(i)
        local c = pad and PAD_CONTROLS[i]
        return (c and c[2] or CONTROLS[i][3])({ layout = C.Layout(), bar = C.BarMode() })
    end
    for _, i in ipairs(pad and WITH_PAD or BY_KEYS) do
        local row = Row(self, page, pad and PAD_CONTROLS[i] and PAD_CONTROLS[i][1] or CONTROLS[i][2])
        row.pic = SHOWS[CONTROLS[i][1]]
        Dot(row)
        local key = P.Text(row, 12, P.HIGH)
        key:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        key:SetJustifyH("RIGHT")
        row.Refresh = function() key:SetText((Now(i))) end
        row.Tell = function()
            local _, what, more = Now(i)
            return what .. " " .. more
        end
        row.says = key
        col.Add(row)
    end
end

local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true, UNKNOWN = true, PRINTSCREEN = true }

local function StopAsking(self, hint)
    self.clash, self.hint = nil, hint
    self.catch:Hide()
    self.keyRow.Refresh()
    self:Explain()
end

local function TakeKey(self, key)
    if MODIFIERS[key] then return end
    if key == "ESCAPE" then return StopAsking(self) end
    if InCombatLockdown() then return StopAsking(self, "Keys can't be changed in combat.") end
    if C.BarMode() == "dynamic" and MouseHold() and (key == "BUTTON4" or key == "BUTTON5") then
        self.clash, self.hint = nil, "The Dynamic bar uses that button. Press another one, or Esc to cancel."
        return self:Explain()
    end
    key = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
    local used = GetBindingAction(key)
    if used and used ~= "" and used ~= RADIAL_KEY and self.clash ~= key then
        self.clash = key
        self.hint = ("%s is used by: %s. Press it again to replace it, or Esc to cancel."):format(
            GetBindingText and GetBindingText(key) or key, _G["BINDING_NAME_" .. used] or used)
        return self:Explain()
    end
    local old = { GetBindingKey(RADIAL_KEY) }
    if not SetBinding(key, RADIAL_KEY) then return StopAsking(self, "The game doesn't allow that key. Try another one.") end
    for _, k in ipairs(old) do if k ~= key then SetBinding(k) end end
    SaveBindings(GetCurrentBindingSet())
    StopAsking(self)
end

local function BuildKey(self, page, col)
    if Native() then return end
    local catch = CreateFrame("Frame", nil, self.frame)
    catch:Hide()
    catch:SetAllPoints(UIParent)
    catch:SetFrameStrata("FULLSCREEN_DIALOG")
    catch:EnableMouse(true)
    catch:EnableKeyboard(true)
    if catch.EnableGamePadButton then catch:EnableGamePadButton(true) end
    catch:SetScript("OnKeyDown", function(_, key) TakeKey(self, key) end)
    catch:SetScript("OnGamePadButtonDown", function(_, key) TakeKey(self, key) end)
    catch:SetScript("OnMouseDown", function(_, button)
        local n = button == "MiddleButton" and "3" or button:match("^Button(%d+)$")
        if n then TakeKey(self, "BUTTON" .. n) else StopAsking(self) end
    end)
    catch:RegisterEvent("PLAYER_REGEN_DISABLED")
    catch:SetScript("OnEvent", function(f)
        if f:IsShown() then StopAsking(self, "Keys can't be changed in combat.") end
    end)
    local row
    row = col.Add(ButtonRow(self, page, "Its key", "The key you hold to open it. A mouse button works too.", "", function()
        Click()
        self:Point(row)
        if InCombatLockdown() then return StopAsking(self, "Keys can't be changed in combat.") end
        self.clash, self.hint = nil, "Press a key or a mouse button. Esc cancels."
        catch:Show()
        row.Refresh()
        self:Explain()
    end, 148))
    row.extra = row.extra .. " radial menu bind keybinding"
    row.Refresh = function() row.button.label:SetText(catch:IsShown() and "Press a key..." or Bound(RADIAL_KEY) or "Set a key") end
    row.Tell = function() return self.hint end
    self.catch, self.keyRow = catch, row
end

local function BuildRadial(self, page, col)
    local m = Group("Radial")
    if not m then return end
    BuildKey(self, page, col)
    local p = Live(m.db)
    col.Add(Radio(self, page, "Shape", { "arc", "crown" }, { arc = "Arc over your bars", crown = "Crown, in the center" },
        function() return p.style end, function(v) p.style = v end))
    Needs(col.Add(Toggle(self, page, "Hide the frames while open", function() return p.hideUnits end,
        function(v) p.hideUnits = v end, nil, "Yours and the target's; only with Arc")), function() return p.style == "arc" end)
    Note(page, col, "Right-click an entry of the menu to add it to Favorites or remove it.")
end

local function BuildNotices(self, page, col)
    local m = Group("Loot")
    if not m then return end
    local p, plumber = Live(m.db), m.HasPlumber()
    col.Add(Toggle(self, page, "Loot notices", function() return p.notices end,
        function(v) p.notices = v end, nil,
        plumber and "On the right. Plumber shows its own" or "What you pick up or win, on the right"))
    Needs(col.Add(Slider(self, page, "Notices size", 0.5, 1.5, 0.05, function() return p.feedScale end,
        function(v) m:SetSize("feedScale", v) end, Percent)), function() return p.notices end)
    if m.RollWindow then
        local own = m.HasNeed() and { "gonkast", "need", "game" } or { "gonkast", "game" }
        col.Add(Radio(self, page, "Loot rolls", own, { gonkast = "GonkastUI cards", need = "Need", game = "The game's own" },
            function() return m:RollWindow() end, function(v) if m:IsEnabled() then m:SetRolls(v) else p.rolls = v end end))
    end
end

local function BuildLoot(self, page, col)
    local m = Group("Loot")
    if not m then return end
    local p, plumber = Live(m.db), m.HasPlumber()
    local list = plumber and { "row", "plumber", "game" } or { "row", "game" }
    col.Add(Radio(self, page, "Loot window", list, { row = "GonkastUI row", plumber = "Plumber", game = "The game's own" },
        function() return m:Window() end, function(v) m:SetWindow(v) end, plumber))
    local function row() return m:Window() == "row" end
    Needs(col.Add(Slider(self, page, "Row size", 0.5, 1.5, 0.05, function() return p.rowScale end,
        function(v) m:SetSize("rowScale", v) end, Percent)), row)
    Needs(col.Add(Toggle(self, page, "Hide the rest while looting", function() return p.hide end,
        function(v) p.hide = v end, nil, "Never in combat")), row)
    col.Add(Toggle(self, page, "Auto loot", function() return GetCVarBool("autoLootDefault") end,
        function(v) SetCVar("autoLootDefault", v and "1" or "0") end, nil, "The row shows only what is left"))
    Needs(col.Add(Toggle(self, page, "Take everything in combat", function() return p.combat end,
        function(v) p.combat = v end, nil, "The row shows what could not be taken")), row)
    col.Add(ButtonRow(self, page, "Try it", "Made-up loot, to see both. Escape closes it", "Test loot", function() m:Test() end))
    BuildNotices(self, page, col)
end

local function BuildVoices(self, page, col)
    local m = Group("Dialogue")
    local p = Live(m.db)
    if m.HasBirdy() then
        col.Add(Toggle(self, page, "Birdy in the same style", function() return p.birdy end,
            function(v) p.birdy = v; if m:IsEnabled() then m:ApplyBirdy() end end, nil, "Off: Birdy's own bubble, over the bird"))
        col.Add(Radio(self, page, "Birdy has a story", { "often", "normal", "rare", "never" },
            { often = "Often", normal = "Sometimes", rare = "Rarely", never = "Never" },
            function() return p.stories end, function(v) m:SetStories(v) end))
    end
    if m.HasNarrator() then
        local voice = _G.QuestNarratorAPI
        col.Add(Toggle(self, page, "Narrator in the same style", function() return p.narrator end,
            function(v) voice.Stop(); p.narrator = v end, nil, "What it reads. Point at it to pause or stop"))
        col.Add(ButtonRow(self, page, "Voices and reading", "With which voices and how fast", "Open", function() voice.OpenOptions() end))
        if voice and voice.OpenRecent then
            col.Add(ButtonRow(self, page, "Recently read", "Hear a quest or a conversation again", "Open", function() voice.OpenRecent() end))
        end
    end
end

local function BuildDialogue(self, page, col)
    local m = Group("Dialogue")
    if not m then return end
    local p, plumber = Live(m.db), m.HasPlumber()
    local list = plumber and { "gonkast", "plumber", "game" } or { "gonkast", "game" }
    col.Add(Radio(self, page, "NPC speech", list, { gonkast = "GonkastUI text", plumber = "Plumber", game = "The game's own" },
        function() return m:Window() end, function(v) m:SetWindow(v) end, plumber, "Who shows the words when a character talks to you"))
    col.Add(Toggle(self, page, "Light up the words being read", function() return p.follow end,
        function(v) p.follow = v end, nil, "The title color moves along the text at the pace of the voice"))
    col.Add(Slider(self, page, "Text size", 0.4, 1.5, 0.05, function() return p.scale end,
        function(v) if m:IsEnabled() then m:SetSize(v) else p.scale = v end end, Percent))
    col.Add(ButtonRow(self, page, "Where it goes", "Shows the texts: drag them with the mouse", "Show & move", function() if m:IsEnabled() then m:Test() end end))
    BuildVoices(self, page, col)
end

local function Glass()
    local g = Group("Chat") and ns.Chat
    local core = g and g[1]
    if core and core.db then return core, g[2] end
end
local function GlassSetting(key)
    return function() return Glass().db.profile[key] end, function(v)
        local core, K = Glass()
        core.db.profile[key] = v
        core:Dispatch(K.ACTIONS.UpdateConfig(key))
    end
end
local function GlassSlider(self, page, col, key, label, min, max, step, fmt, desc)
    local get, set = GlassSetting(key)
    col.Add(Slider(self, page, label, min, max, step, get, set, fmt, nil, desc))
end
local function GlassToggle(self, page, col, key, label, desc)
    local get, set = GlassSetting(key)
    col.Add(Toggle(self, page, label, get, set, nil, desc))
end

local function BuildChat(self, page, col)
    if not Glass() then Note(page, col, "The chat module is off.") return end
    GlassSlider(self, page, col, "messageFontSize", "Message size", 9, 24, 1)
    GlassSlider(self, page, col, "editBoxFontSize", "Typing size", 9, 24, 1)
    GlassSlider(self, page, col, "frameWidth", "Width", 300, 800, 10)
    GlassSlider(self, page, col, "frameHeight", "Height", 100, 600, 10)
    GlassSlider(self, page, col, "chatBackgroundOpacity", "Background", 0, 1, 0.05, Percent, "Behind each message")
    local fades, setFades = GlassSetting("messageFade")
    local _, setTabs = GlassSetting("tabBarFade")
    local function fading() return fades() ~= false end
    col.Add(Toggle(self, page, "Always visible", function() return not fading() end, function(v)
        setFades(not v)
        setTabs(not v)
    end, nil, "Messages and tabs never fade"))
    local hold, setHold = GlassSetting("chatHoldTime")
    col.Add(Needs(Slider(self, page, "They fade after", 2, 60, 1, hold, setHold, function(v) return ("%d s"):format(v) end), fading))
    local over, setOver = GlassSetting("chatShowOnMouseOver")
    col.Add(Needs(Toggle(self, page, "Show them with the mouse over", over, setOver), fading))
    GlassToggle(self, page, col, "shortChannelNames", "Short channel names", "For new messages")
    GlassToggle(self, page, col, "keepHistory", "Keep chat history", "Messages are still there after a reload")
    GlassToggle(self, page, col, "mouseOverTooltips", "Item tooltips with the mouse over")
    col.Add(ButtonRow(self, page, "More settings", "Tabs, whispers and everything else", "Open", function()
        local config = Glass():GetModule("Config", true)
        if config and config.OnSlashCommand then
            self.frame:Hide()
            config:OnSlashCommand("")
        end
    end))
    Note(page, col, "They open in their own window. Also: /gchat.")
end

local function Modules(list)
    return function(self, page, col)
        for _, it in ipairs(list) do
            if type(it) == "function" then it(self, page, col) else
                local row = Module(self, page, it[1], it[2], it[3])
                if it[4] then Needs(row, function() return ns:GetModule(it[4], true).db.profile.enabled ~= false end) end
                col.Add(row)
            end
        end
    end
end

local function ClockRow(self, page, col)
    local m = Group("Minimap")
    if not m then return end
    col.Add(Needs(Toggle(self, page, "Clock", function() return m.db.profile.clock ~= false end,
        function(v) m.db.profile.clock = v; m:ShowClock() end, nil, "The time, under the name of the zone"), function() return m.db.profile.enabled ~= false end))
end

local function TimersRow(self, page, col)
    local m = Group("BossTimeline")
    if not (m and m.Available()) then return end
    local row = col.Add(Toggle(self, page, "Boss timers", function() return m.db.profile.line end,
        function(v) if m:IsEnabled() then m:SetLine(v) else m.db.profile.line = v end end, nil,
        "A line with what the boss does next. Off: the game's own"))
    row.extra = row.extra .. " timeline encounter"
end

local function BuildMeter(self, page, col)
    local m = Group("DamageMeter")
    local row = col.Add(Toggle(self, page, "Damage meter", function() return m.db.profile.on end,
        function(v) if m:IsEnabled() then m:SetOn(v) else m.db.profile.on = v end end, nil,
        "Only with the game's own damage meter turned on. Off: the game's look"))
    row.extra = row.extra .. " dps hps healing details recount"
    Needs(col.Add(Choice(self, page, "It counts", { "all", "fight" }, { all = "All your fights", fight = "Only this fight" },
        function() return m.db.profile.overall and "all" or "fight" end, function(v) m:SetOverall(v == "all") end,
        "Shift+click its title to start from zero")), function() return m.db.profile.on end)
    Needs(col.Add(Toggle(self, page, "From zero in each dungeon", m.Renews, m.SetRenews, nil, "The game's own option: a new dungeon or raid empties it")),
        function() return m.db.profile.on and m.db.profile.overall end)
end

local function BuildWings(self, page, col)
    local m = Group("Cooldowns")
    if not (m and m.Available()) then Note(page, col, "The game's Cooldown Manager isn't here.") return end
    local p = m.db.profile
    local function On() return p.wings and m.Running() end
    local row = col.Add(Toggle(self, page, "Cooldown Manager", m.Running, m.SetRunning, nil, "The game's own. Without it there is nothing to show"))
    row.extra = row.extra .. " cdm viewer essential utility tracked buffs recharge"
    Needs(col.Add(ButtonRow(self, page, "Choose your abilities", "What shows, and in which group", "Open", function()
        if m.Choose() then self.frame:Hide() end
    end)), m.Running)
    Needs(col.Add(Toggle(self, page, "Cooldown wings", function() return p.wings end,
        function(v) p.wings = v end, true, "At both sides of your character. Off: the game's look")), m.Running)
    Needs(col.Add(Choice(self, page, "When they show", { "fight", "combat", "bars", "always" },
        { fight = "With an enemy", combat = "In combat", bars = "With your bars", always = "Always" },
        function() return p.show end, function(v) p.show = v end, "They go away a second later")), On)
    Needs(col.Add(Toggle(self, page, "Follow the camera", function() return p.follow end,
        function(v) if m:IsEnabled() then m:SetFollow(v) else p.follow = v end end, nil,
        "They open as you come closer and close as you move away")), On)
    for _, it in ipairs({ { "main", "Main abilities", "The game calls them Essential" }, { "side", "Other abilities", "The game calls them Utility" },
                          { "buffs", "Buffs", "The round ones, by your feet or over your head" }, { "bars", "Buff bars", "The long ones, with name and time" } }) do
        Needs(col.Add(Check(self, page, it[2], function() return p[it[1]] end, function(v) m:SetPart(it[1], v) end, it[3])), On)
    end
    if m.Centered() then Note(page, col, "Cooldown Manager Centered works with them: its extra icons join the wings, and its square icons stay square.") end
end

local function WarningsRow(self, page, col)
    if not Group("UnitFrames") then return end
    local row = col.Add(Toggle(self, page, "Smaller warnings", alertsOn, setAlerts, nil, "Errors, raid warnings and what bosses say"))
    row.extra = row.extra .. " recommended alerts"
end

local function TryBoss(self, page, col)
    if not Group("TestMode") then return end
    col.Add(ButtonRow(self, page, "Made-up boss", "To see a fight without one", "See a boss", function() self:TryScene("boss") end))
end

local function BagRowRow(self, page, col)
    if C.Like() then
        col.Add(Module(self, page, "BagRow", "Bag buttons and gold", "Next to the menu buttons"))
    end
end

local function BuildQuests(self, page, col)
    local m = Group("Tracker")
    if not m then Note(page, col, "The quest tracker is off.") return end
    local p = Live(m.db)
    col.Add(Slider(self, page, "Quests in the list", 2, 12, 1, function() return p.maxQuests end,
        function(v) p.maxQuests = v; m:Refresh() end, nil, nil, "Below your main quest, as many as fit"))
    col.Add(Toggle(self, page, "Quests of your zone first", function() return p.zone ~= false end,
        function(v) p.zone = v; m:Refresh() end, nil, "One of them becomes your main quest"))
    col.Add(Toggle(self, page, "Your group's progress", function() return p.mates ~= false end,
        function(v) p.mates = v; m:Refresh() end, nil, "Who has each quest, and what they have left"))
    col.Add(Slider(self, page, "Background", 0, 1, 0.05, function() return p.background end,
        function(v) m:SetBackground(v) end, Percent, nil, "A soft shade behind them"))
    if not _G.QuestieLoader then
        Note(page, col, "With the Questie addon, the tracker also gets quest levels, distances and its menu.")
        return
    end
    col.Add(Toggle(self, page, "Use Questie in the tracker", function() return p.questie end,
        function(v) p.questie = v; MarkReload(self, "Tracker") end, nil,
        "Levels, distances and its menu"))
    col.Add(Needs(Toggle(self, page, "Nearest quests first", function() return p.nearest end,
        function(v) p.nearest = v; m:Refresh() end, nil, "They change place as you move"), function() return p.questie end))
end

local function Hidden(page, col, list)
    local groups = {}
    for _, it in ipairs(list) do
        local titles = {}
        for _, name in ipairs({ it[1], it[3] }) do
            local m = Group(name)
            local p = m and m.db and m.db.profile
            if p and p.enabled == false then titles = {} break end
            local by, title
            if p and not p.ignoreStandDown and m.GetStandDown then by, title = m:GetStandDown() end
            title = by and (title or by):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            if title and not tContains(titles, title) then titles[#titles + 1] = title end
        end
        if titles[1] then
            local key = table.concat(titles, " and ")
            if not groups[key] then
                groups[key] = { many = titles[2] }
                groups[#groups + 1] = key
            end
            tinsert(groups[key], it[2])
        end
    end
    for _, key in ipairs(groups) do
        local g = groups[key]
        local what = list[2] and ": " .. table.concat(g, ", ") or ""
        Note(page, col, ("Hidden while %s %s on%s. Turn %s off in the game's AddOns list and reload."):format(
            key, g.many and "are" or "is", what, g.many and "them" or "it"), true)
    end
end

local function BuildCharacter(self, page, col)
    local m = Group("Character")
    if not m then return end
    Hidden(page, col, { { "Character", "Character", "Bags" } })
    local p = Live(m.db)
    col.Add(Radio(self, page, "Character style", { "circle", "classic", "hall", "ring" }, { circle = "Circle", classic = "Classic", hall = "Honeycomb", ring = "Hexagon ring" },
        function() return p.style end, function(v) p.style = v end, true)).extra = "character window style circle classic honeycomb hexagon ring"
end

local function BuildBags(self, page, col)
    Hidden(page, col, { { "Bags", "Bags" }, { "Bank", "Bank", "Bags" }, { "Merchant", "Merchants", "Bags" }, { "Mail", "Mail", "Bags" } })
    local m = Group("Bags")
    if not m then return end
    local function On() return m.db.profile.enabled ~= false end
    col.Add(Module(self, page, "Bags", "Bags", "One window for everything you carry"))
    col.Add(Needs(Choice(self, page, "Bag view", { "one", "grid", "side", "list" }, { one = "All together", grid = "By type", side = "Categories", list = "List" },
        function() return m.db.profile.view end, function(v) m:SetView(v) end,
        "The same four buttons at the top of your bags. By type folds with a click on a title and moves if you drag it."), On))
        .extra = "inventory all together favorites by type groups fold categories column list"
    col.Add(Needs(Module(self, page, "Bank", "Bank", "Next to your bags. Needs Bags"), On))
    col.Add(Needs(Module(self, page, "Merchant", "Merchants", "Everything for sale at a glance. Needs Bags"), On))
    col.Add(Needs(Module(self, page, "Mail", "Mail", "Your letters and what they bring. Needs Bags"), On))
    local shop = Group("Merchant")
    if not (shop and shop:IsEnabled()) then return end
    for _, it in ipairs({ { "repair", "Repair everything", "When you talk to a merchant, with your own gold. The chat tells you how much" },
                          { "junk", "Sell the junk", "Gray items, never your favorites. The last 12 can be bought back" } }) do
        col.Add(Needs(Toggle(self, page, it[2], function() return shop.db.profile[it[1]] end, function(v) shop.db.profile[it[1]] = v end, nil, it[3]), On))
            .extra = "auto automatic vendor merchant repair sell junk gray"
    end
end

local PART_ICONS = { bars = "combat", player = "character", pet = "collections", buffs = "upgrade", feet = "consumables", tracker = "quest",
    chat = "mail", minimap = "tracking", micro = "menu", birdy = "letter" }
local function BuildHides(self, page, col)
    local m, cam = Group("Fader"), Group("Camera")
    if not m then return end
    local p, layout = Live(m.db), C.Layout()
    local function used() return m:IsExplorer() end
    for _, it in ipairs({
        { "bars", "Action bars" }, { "player", layout == "plates" and "Your frame and pet" or "Your frame",
            layout == "split" and "It hides while you travel. With a target it comes back whole, portrait and all. Point at the buffs beside it to see them." },
        layout ~= "plates" and { "pet", "Pet frame" } or false, { "buffs", layout == "plates" and "Top-right buffs" or "Buffs and debuffs" },
        layout == "plates" and { "feet", "Buffs at your feet" } or false,
        { "tracker", "Quest tracker" }, { "chat", "Chat" }, { "minimap", "Minimap" }, { "micro", "Menu buttons" },
        _G.BirdyPerch and { "birdy", "Birdy" } or false,
    }) do
        if it then
            local chip = Needs(Chip(self, page, PART_ICONS[it[1]], it[2], function() return p.parts[it[1]] ~= false end,
                function(v) p.parts[it[1]] = v; m:Reapply() end, it[3] or "It hides while you travel. Marked on the picture: everything that hides now."), used)
            chip.info, chip.pic = nil, "hides"
            col.Add(chip)
        end
    end
    col.Add(Needs(Slider(self, page, "How much stays", 0, 0.8, 0.05,
        function() return p.hiddenAlpha end, function(v) p.hiddenAlpha = v; m:Reapply() end, Percent), used, true))
    col.Add(Needs(Toggle(self, page, cam and ns:IsAddOnEnabled("DialogueUI") and "Also flying or talking" or "Also while flying",
        function() return p.flying ~= false end, function(v) p.flying = v; m:Reapply() end, nil, "Even with a target"), used, true))
    if ns.Pad and ns.Pad.Native() then
        col.Add(Needs(Toggle(self, page, "Cleaner with the gamepad", function() return p.pad ~= false end,
            function(v) p.pad = v; m:Reapply() end, nil, "Each button brings back only its own part"), used, true))
    end
    col.Add(Needs(ButtonRow(self, page, "See how it looks", "This window closes, and you see what stays", "Try it now", function() self.frame:Hide() end),
        function() return m:IsExplorer() and m:IsEnabled() end, true))
end

local function BuildReturns(self, page, col)
    local m = Group("Fader")
    if not m then return end
    local p = Live(m.db)
    for _, it in ipairs({
        { "combat", "Combat", "Entering combat", "combat" }, { "target", "An enemy target", "A target you can attack", "boss" },
        { "friendly", "Any target", "Any target, friends too", "spells" }, { "mouseover", "The mouse over it", "The mouse over a hidden part", "eye" },
        { "dungeons", "Dungeons, raids", "Being in a dungeon or raid", "journal" }, { "pvp", "PvP", "Being in a battleground or arena", "alliance_pvp" },
        { "casting", "Casting a spell", "Casting a spell", "new" }, { "power", "Power not full", "Your mana, rage or energy not being full", "consumables" },
    }) do
        local chip = Chip(self, page, it[4], it[2], function() return p[it[1]] ~= false end, function(v) p[it[1]] = v; m:Reapply() end,
            it[3] .. " brings the hidden parts back.")
        chip.info, chip.pic = nil, "hides"
        col.Add(chip)
    end
    col.Add(Needs(Toggle(self, page, "Hide after the last boss", function() return p.cleared ~= false end,
        function(v) p.cleared = v; m:Reapply() end, nil, "In dungeons and raids"), function() return p.dungeons ~= false end, true))
    col.Add(Slider(self, page, "Health below", 0, 1, 0.05,
        function() return p.lowHealth end, function(v) p.lowHealth = v end,
        function(v) return v <= 0 and "Never" or Percent(v) end))
    col.Add(Slider(self, page, "Wait before hiding", 0.5, 5, 0.5,
        function() return p.hold end, function(v) p.hold = v end, function(v) return ("%.1f s"):format(v) end))
end

local function BuildCamera(self, page, col)
    local cam = Group("Camera")
    if not cam then return end
    local p = Live(cam.db)
    col.Add(Toggle(self, page, "Dynamic camera", function() return p.on ~= false end,
        function(v) if cam:IsEnabled() and cam.SetOn then cam:SetOn(v) else p.on = v end end,
        nil, "Centered, with pitch; follows your layout"))
    col.Add(Toggle(self, page, "Conversation camera", function() return p.talk ~= false end,
        function(v) cam:SetTalk(v) end, nil, "Frames the NPC, and eases in while you read a book"))
end

local function BuildProfiles(self, page, col)
    local db, picked = ns.db, nil
    local function Current() return db.GetCurrentProfile and db:GetCurrentProfile() or "Default" end
    local function List(others)
        local all, out, cur = {}, {}, Current()
        if db.GetProfiles then db:GetProfiles(all) end
        if #all == 0 then all[1] = cur end
        table.sort(all)
        for _, n in ipairs(all) do
            if not others or n ~= cur then out[#out + 1] = { value = n, text = n } end
        end
        return out
    end
    local function Use(name)
        if not db.SetProfile or name == Current() then return end
        db:SetProfile(name)
        MarkReload(self, "profile")
        self:Refresh()
    end
    local function CharKey()
        local n, r = UnitName("player") or "Character", GetRealmName and GetRealmName() or ""
        return r ~= "" and (n .. " - " .. r) or n
    end
    local active, drop = DropRow(self, page, "Active profile", "The settings this character uses")
    drop:SetWidth(180)
    drop:SetScript("OnClick", function() P.Menu(self.frame, drop, List(), Current(), Use) end)
    active.Refresh = function() drop.value:SetText(Current()) end
    col.Add(active)
    local own = ButtonRow(self, page, "Only for this character", "A profile with its name, just for it", "Use it", function() Use(CharKey()) end)
    local all = ButtonRow(self, page, "Shared by all", "One set for every character", "Use it", function() Use("Default") end)
    own.Refresh = function() own.button.Live(Current() ~= CharKey()) end
    all.Refresh = function() all.button.Live(Current() ~= "Default") end
    col.Add(own, 1)
    col.Add(all, 1)
    local other, pick = DropRow(self, page, "Another profile", "To copy it or delete it")
    pick:SetWidth(180)
    col.Add(other)
    local copy, del
    other.Refresh = function()
        local list, found = List(true), false
        for _, it in ipairs(list) do found = found or it.value == picked end
        if not found then picked = list[1] and list[1].value end
        pick.value:SetText(picked or "No other profiles")
    end
    pick:SetScript("OnClick", function()
        local list = List(true)
        if #list > 0 then P.Menu(self.frame, pick, list, picked, function(v) picked = v; self:Refresh() end) end
    end)
    local function Picked() return picked ~= nil end
    copy = ButtonRow(self, page, "Copy it here", "Its settings replace the ones of the active profile", "Copy into active", function()
        if not (picked and db.CopyProfile) then return end
        db:CopyProfile(picked)
        MarkReload(self, "profile")
        self:Refresh()
    end)
    del = ButtonRow(self, page, "Delete it", "It asks first. The active one can't be deleted", "Delete", function()
        if picked then ns.Pad.Popup("GONKASTUI_DELETE_PROFILE", picked, nil, { name = picked, refresh = function() self:Refresh() end }) end
    end)
    col.Add(Needs(copy, Picked))
    col.Add(Needs(del, Picked))
    col.Add(ButtonRow(self, page, "Start over", "Every setting of the active profile", "Reset profile",
        function() ns.Pad.Popup("GONKASTUI_RESET_ALL") end))
end

local function BuildHelp(self, page, col)
    if ns.Report then
        col.Add(ButtonRow(self, page, "Something not working?", "A text to copy with everything needed to fix it", "Make a report", function()
            self.frame:Hide()
            ns.Report.Toggle()
        end))
    end
    if self.Welcome then
        col.Add(ButtonRow(self, page, "Welcome", "Set everything up step by step", "Open", function() self:Welcome() end))
    end
    Note(page, col, "/gui report makes that text too. Nothing is sent on its own.")
    Note(page, col, "To turn off one part, use the first switch of its list, or /gui off and its name. /gui status shows the names.")
    Note(page, col, "For the game's own interface, disable GonkastUI in the AddOns list.")
    local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    Note(page, col, "GonkastUI " .. (getMeta and getMeta(Addon, "Version") or ""))
end

local function BuildTest(self, page, col)
    local t = Group("TestMode")
    if not t then return end
    local list = {}
    for i, v in ipairs(t.SCENES) do list[i] = { v, v == "off" and "Nothing" or t.SCENE_NAMES[v], v == "off" and "Ends the test." or "Made-up units, to see your frames without a group. This window closes so you can look." } end
    Pick(self, page, col, list, function() return t.scene or "off" end, function(v) self:TryScene(v) end, nil, "test mode show made-up units")
    Note(page, col, "It ends on its own when combat starts. Also: /gui test")
end

local function BuildSituations(self, page, col)
    local t = Group("TestMode")
    if not t then return end
    for _, o in ipairs(t.OPTIONS) do
        col.Add(Check(self, page, o[2], function() return t.opt[o[1]] end,
            function(v) t.opt[o[1]] = v; t:Update() end, "What the made-up units are doing while the test is on."))
    end
end

local function HasMeter()
    local m = Group("DamageMeter")
    return m ~= nil and m.Available() and true or false
end

local THEMES = {
    { key = "style", label = "Look", icon = "housing", book = "options", sections = {
        { "layout", "Layout", function(self, ...) return self.BuildLayout(self, ...) end, icon = "misc", sub = "Where everything goes." },
        { "skin", "Skin", function(self, ...) return self.BuildSkin(self, ...) end, icon = "transmog", sub = "What everything is made of." },
        { "size", "Size & shadows", BuildSize, icon = "upgrade", sub = "How big and how deep everything looks.", pic = "at:you" },
        { "text", "Text", BuildText, icon = "letter", sub = "The letters of the whole interface. The picture changes with them.", pic = "words" } } },
    { key = "explorer", label = "Travel", icon = "eye", book = "options", sections = {
        { "hides", "What hides while you travel", BuildHides, part = "Explorer", flat = true, icon = "eye",
            sub = "What is marked fades away when nothing is going on, and comes back when you need it.", pic = "hides" },
        { "returns", "What brings it back", BuildReturns, part = "Explorer", icon = "combat",
            sub = "What makes the hidden parts appear again. The chat also comes back when a message arrives.", pic = "hides" },
        { "camera", "Camera", BuildCamera, icon = "tracking", sub = "How the camera looks at your character and at who you talk to.", pic = "icon:tracking" } } },
    { key = "unitframes", label = "Frames", icon = "character", book = "options", sections = {
        { "you", "You & your target", BuildFrames, part = "UnitFrames", icon = "character", sub = "Your frame, your target's and what you are both casting.", pic = "at:you" },
        { "buffs", "Buffs & debuffs", BuildAuras, part = "Auras", icon = "consumables", sub = "What is on you, your target and your party, and how long it lasts.", pic = "at:Buffs" },
        { "group", "Group & raid", BuildGroup, icon = "guild", sub = "Your party, your raid and the arena.", pic = "raid" } } },
    { key = "nameplates", label = "Nameplates", icon = "spells", book = "options", sections = {
        { "plates", "Bars", BuildPlates, part = "NamePlates", flat = true, icon = "spells", sub = "The bars over everyone's heads.", pic = "plate" },
        { "icons", "Icons", BuildPlateIcons, part = "NamePlates", icon = "new", sub = "The buffs and debuffs over your enemies.", pic = "plate" },
        { "numbers", "Numbers", BuildNumbers, part = "NamePlates", icon = "combat", sub = "The damage and the experience that float over the world.", pic = "numbers" },
        { "allies", "Allies", BuildAllies, part = "NamePlates", icon = "role_healer", sub = "What you see over other players and friendly characters.", pic = "ally" } } },
    { key = "actionbars", label = "Action bars", icon = "combat", book = "options", sections = {
        { "bars", "Your bar", BuildBar, part = "ActionBars", flat = true, icon = "combat", sub = "Your spells. Each layout remembers the bar you choose for it.", pic = "at:Action bars" },
        { "screen", "Bars on screen", BuildScreen, part = "ActionBars", icon = "equipment", sub = "Which bars you see. In Edit Mode each one has its own place, buttons, rows, direction and size.", pic = "at:Action bars" },
        { "radial", "Radial menu", BuildRadial, part = "Radial", icon = "controller", sub = "Hold a key and pick a mount, a mark or an emote.", pic = "rest:radial" } } },
    { key = "alerts", label = "Combat", icon = "boss", book = "options", sections = {
        { "cooldowns", "Cooldowns", BuildWings, icon = "calendar", sub = "Your important abilities, and how long until they are back.", pic = "wings" },
        { "meter", "Damage meter", BuildMeter, cond = HasMeter, icon = "combat", sub = "The damage and healing of your group.", pic = "meter" },
        { "alerts", "Bosses & warnings", Modules({
            TimersRow,
            WarningsRow,
            { "MirrorTimers", "Breath and fatigue", "The bars that appear under water, or far out at sea" },
            { "PadAlert", "Controller notice", "When your controller connects or disconnects" },
            TryBoss }), icon = "boss", sub = "What a fight tells you.", pic = "timers" } } },
    { key = "minimap", label = "World", icon = "questlog", book = "options", sections = {
        { "map", "Minimap", Modules({
            ClockRow,
            { "MicroMenu", "Menu buttons", "Character, talents, map and the rest" },
            { "Entry", "Sit and fish buttons", "Beside you near a campfire or the water. Never in combat" },
            BagRowRow,
            { "Housing", "House layout", "On your own plot: just the map, with the house buttons around it" },
            { "StatusBars", "Experience", "Your level, reputation and honor" } }), part = "Minimap", loose = true, icon = "tracking", sub = "The map and what is around it.", pic = "at:Minimap" },
        { "quests", "Quests", BuildQuests, part = "Tracker", icon = "quest", sub = "Your quests and what is left to do.", pic = "at:Quests" },
        { "chat", "Chat", BuildChat, part = "Chat", icon = "mail", sub = "The size and the look of the chat, and when it fades.", pic = "at:Chat" },
        { "dialogue", "Dialogue", BuildDialogue, part = "Dialogue", icon = "letter", sub = "What characters say when you talk to them.", pic = "icon:letter" } } },
    { key = "windows", label = "Windows", icon = "bags", book = "options", sections = {
        { "windows", "Windows", Modules({
            { "WorldMap", "World map", "Bigger, with your quests beside it" },
            { "GameMenu", "Game menu", "The window that opens with Escape" },
            { "Tooltip", "Tooltips", "Same frame as the rest of the HUD" } }), icon = "housing", sub = "The windows you open while you play. Turn one off and the game's own comes back.", pic = "icon:questlog" },
        { "bags", "Bags", BuildBags, icon = "bags", sub = "How your bags show what you carry, and the windows that open with them.", pic = "rest:bags" },
        { "character", "Character", BuildCharacter, part = "Character", icon = "character", sub = "Your gear, what else fits, and your attributes. It needs Bags.", pic = "icon:equipment" },
        { "loot", "Loot", BuildLoot, part = "Loot", icon = "money", sub = "What you pick up, what you won, and what your group rolls for.", pic = "icon:money" } } },
    { key = "test", label = "Test mode", book = "test", sections = {
        { "test", "Made-up units", BuildTest, icon = "need", sub = "Made-up units, to see your frames without looking for a group. This window closes so you can look.", pic = "raid" },
        { "details", "What they do", BuildSituations, icon = "combat", sub = "What the made-up units are doing while the test is on.", pic = "raid" } } },
    { key = "profiles", label = "Profiles", book = "profiles", sections = {
        { "profiles", "Profiles", BuildProfiles, icon = "journal", sub = "Your settings, saved with a name. Share one between characters or keep one for each.", pic = "icon:journal" } } },
    { key = "help", label = "Help", book = "help", sections = {
        { "controls", "Controls", BuildControls, icon = "controller", sub = "The keys and the clicks worth remembering.", pic = "icon:controller" },
        { "help", "Help", BuildHelp, icon = "unknown", sub = "When something is not right.", pic = "icon:unknown" } } },
}
local ALIAS = {
    skin = "style/skin", look = "style/size", layout = "style/layout", modules = "help/help", parts = "help/help",
    tooltips = "windows/windows", bags = "windows/bags", character = "windows/character", loot = "windows/loot",
    chat = "minimap/chat", dialogue = "minimap/dialogue", quests = "minimap/quests", group = "unitframes/group",
    controls = "help/controls", help = "help/help", cooldowns = "alerts/cooldowns", meter = "alerts/meter", camera = "explorer/camera",
}
local MOVED = {
    ["profiles/controls"] = "help/controls", ["profiles/help"] = "help/help", ["actionbars/dynamic"] = "actionbars/bars",
    ["minimap/messages"] = "minimap/chat", ["minimap/voices"] = "minimap/dialogue", ["windows/notices"] = "windows/loot",
}

local function Theme(key)
    for _, t in ipairs(THEMES) do if t.key == key then return t end end
end

StaticPopupDialogs["GONKASTUI_RESET_ALL"] = {
    text = "Reset every GonkastUI setting? Press Apply & Reload afterwards to finish.",
    button1 = YES or "Yes", button2 = NO or "No", padCareful = true,
    OnAccept = function() ns.db:ResetProfile() MarkReload(M, "profile") end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs["GONKASTUI_DELETE_PROFILE"] = {
    text = "Delete profile \"%s\"?",
    button1 = YES or "Yes", button2 = NO or "No", padCareful = true,
    OnAccept = function(_, data)
        if data and data.name and ns.db and ns.db.DeleteProfile then
            pcall(ns.db.DeleteProfile, ns.db, data.name, true)
            if data.refresh then data.refresh() end
        end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs["GONKASTUI_RESET_LOOK"] = {
    text = "Restore the default look (shadows and text)?",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function()
        local p = ns.db.profile
        p.shadowAlpha, p.innerShadow, p.shadowSize = 1, true, nil
        local f = p.font
        for k, v in pairs(C.FontDefaults) do f[k] = v end
        C.RestyleAll()
        local m = ns:GetModule("Options", true)
        if m then m:MarkReload() m:Refresh() end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

M.MarkReload = function(self, key) MarkReload(self, key) end

local OWN_NAME = { UnitFrames = "Unit frames", NamePlates = "Nameplates", ActionBars = "Action bars", Radial = "Radial menu", Loot = "Loot", Minimap = "Minimap",
    Dialogue = "Dialogue", Auras = "Buffs and debuffs", Tracker = "Quest tracker", Chat = "Chat", Character = "Character window" }

local function PartOn(name)
    if name == "Explorer" then
        return function()
            local m = Group("Fader")
            return m and m:IsExplorer() or false
        end
    end
    return function()
        local m = Group(name)
        return not m or m.db.profile.enabled ~= false
    end
end

local function PartRow(self, page, name)
    if self.moduleRows[name] then return end
    local row
    if name == "Explorer" then
        local m = Group("Fader")
        row = m and Toggle(self, page, "Explorer Mode", function() return m:IsExplorer() end,
            function(v) if m:SetExplorer(v) then MarkReload(self, "Fader") end end, nil, "Hides what you choose when you don't need it")
    else
        row = Module(self, page, name, OWN_NAME[name], "Off: the game's own comes back.")
    end
    self.moduleRows[name] = row
    return row
end

local function Header(box, label, icon)
    local tip = P.Art(box, "tip")
    tip:SetSize(20, 20)
    tip:SetPoint("TOPLEFT", box, "TOPLEFT", INNER - 8, -6)
    P.Rule(box, CW - 12, box, INNER + 12, -6)
    local art = box:CreateTexture(nil, "ARTWORK", nil, 1)
    art:SetSize(26, 26)
    art:SetPoint("TOPLEFT", box, "TOPLEFT", INNER + 1, 15)
    C.SetIcon(art, ns.Icons[icon] or ns.Icons.unknown)
    local fs = P.Text(box, 12, P.HEAD)
    fs:SetPoint("LEFT", box, "TOPLEFT", INNER + 32, 2)
    fs:SetText(label)
    box.title, box.icon = fs, art
end

local HEAD_H, GAP = 28, 34
local function BuildSection(self, t, d)
    local name = d.part
    local sec = { theme = t, tab = d[1], label = d[2], title = d[2], sub = d.sub or "", pic = d.pic, part = name, key = t.key .. "/" .. d[1] }
    local box = CreateFrame("Frame", nil, self.list.child)
    box:SetSize(MIDDLE, HEAD_H)
    Header(box, d[2], d.icon)
    local page = CreateFrame("Frame", nil, box)
    page:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -HEAD_H)
    page:SetWidth(MIDDLE)
    page.sec, sec.page, sec.box = sec, page, box
    local from, col = #self.controls, Column(page)
    local own = name and col.Add(PartRow(self, page, name))
    if own then page.deep = (d.flat or d.loose) and 0 or 1 end
    local ok, err = pcall(d[3], self, page, col)
    if not ok then ns:Print("Options: " .. d[2] .. " failed: " .. tostring(err)) end
    if name and not d.loose then
        local on = PartOn(name)
        for i = from + 1, #self.controls do
            local row = self.controls[i]
            if row ~= own and row.needs then tinsert(row.needs, on) end
        end
    end
    self.pages[sec.key], self.sections[sec.key] = page, sec
    self.order[#self.order + 1] = sec
    t.shown[#t.shown + 1] = sec
end

local function Arrange(self)
    local y, first, want = 28, true, self.want
    self.found = {}
    for _, t in ipairs(THEMES) do t.hits = 0 end
    for _, sec in ipairs(self.order) do
        local here, seen, high = self.query ~= "" or sec.theme.book == self.book, 0, 0
        if here then high, seen = Flow(sec.page, want and function(row) return want(row, sec) end or nil) end
        here = here and (not want or seen > 0)
        sec.box:SetShown(here)
        if here then
            if not first then y = y + GAP end
            first = false
            sec.y = y
            sec.box:ClearAllPoints()
            sec.box:SetPoint("TOPLEFT", self.list.child, "TOPLEFT", 0, -y)
            sec.box:SetHeight(HEAD_H + high)
            y = y + HEAD_H + high
            sec.theme.hits = sec.theme.hits + seen
            if want then
                for _, row in ipairs(sec.page.flow) do if not row.note and row:IsShown() then self.found[#self.found + 1] = { row = row } end end
            end
        else
            sec.y = nil
        end
    end
    self.total = y + 40
    self.list.Fit(ROOM, self.total)
end

local function Spot(self, at)
    if self.searching or self.list.quiet then return end
    local now
    for _, sec in ipairs(self.order) do
        if sec.y and (not now or sec.y - 60 <= at) then now = sec end
    end
    if now and now.key ~= self.section then
        self.theme, self.tab, self.section = now.theme.key, now.tab, now.key
        self:MarkNav()
    end
end

M.TryScene = function(self, scene)
    local t = Group("TestMode")
    if not t then return end
    t:SetScene(scene)
    if t.scene and self.frame then self.frame:Hide() end
end

local function BuildView(self, f)
    local v = CreateFrame("Frame", nil, f)
    v:SetPoint("TOPLEFT", f, "TOPLEFT", RIGHT, -14)
    v:SetSize(VIEW, H - 28)
    self.view = v
    self:BuildPicture(v, VIEW)
    v.text = P.Text(v, 12, P.READ)
    v.text:SetPoint("TOPLEFT", v, "TOPLEFT", 2, -(VIEW + 16))
    v.text:SetWidth(VIEW - 4)
    v.text:SetJustifyH("LEFT")
    v.text:SetSpacing(4)
end

M.Point = function(self, row)
    if self.pointed == row then return end
    if self.pointed and self.pointed.glow then self.pointed.glow.Hide() end
    self.pointed = row
    if row and row.glow then row.glow.Show() end
    self:Explain()
end

M.Explain = function(self)
    local v = self.view
    if not (v and v:IsShown()) then return end
    local row, sec = self.pointed, self.sections[self.section]
    if row and row.sec then sec = row.sec end
    local info = row and row.info
    local text = row and row.Tell and row.Tell() or info and info[2] or row and row.desc or sec.sub
    if row and row.reload then text = text .. (text:find("%.$") and "" or ".") .. " Changes after a reload." end
    if v.text:GetText() ~= text then
        v.text:SetText(text)
        v.text:SetAlpha(0)
        P.FadeTo(v.text, 1, 6)
    end
    self.kind = row and row.pic or info and info[1] or sec.pic or "layout"
    self:Picture()
end

M.MarkNav = function(self)
    local counting = self.searching
    for _, b in ipairs(self.nav) do
        b.on(b.key == self.theme and not counting)
        local n = Theme(b.key).hits or 0
        local said = counting and n > 0 and tostring(n) or ""
        if said ~= "" and (b.said or "") == "" then
            b.count:SetAlpha(0)
            P.FadeTo(b.count, 1, 8)
        end
        b.said = said
        b.count:SetText(said)
        local to = counting and n == 0 and 0.45 or 1
        if b.to ~= to then
            b.to = to
            P.FadeTo(b, to, 5)
        end
    end
    for book, b in pairs(self.tabs) do b.on(book == self.book and not (counting and book ~= "options")) end
    self.foot.test.hold(self.book == "test" and not counting)
    self.filter.lit:SetShown(self.show ~= "all")
end

local SHOW = {
    { value = "all", text = "Everything" }, { value = "on", text = "Only what is on" }, { value = "off", text = "Only what is off" },
    { value = "reload", text = "Needs a reload" },
}

local function Said(text, query)
    if text:find(query, 1, true) == 1 then return true end
    return text:find("[^%w]" .. query:gsub("%p", "%%%0")) ~= nil
end

local function Wanted(self)
    local query, show = self.query, self.show
    if query == "" and show == "all" then return end
    local function Shows(row)
        if show == "all" then return true end
        if show == "reload" then return self.pending and self.pending[row.key or row] or false end
        return row.state == (show == "on")
    end
    if query == "" then return Shows end
    local function Near(row, sec)
        return row.label:lower():find(query, 1, true) or Said((sec.label .. " " .. sec.theme.label .. " " .. row.extra):lower(), query)
    end
    local function Far(row) return Said(row.words, query) end
    local close = false
    for _, sec in ipairs(self.order) do
        for _, row in ipairs(sec.page.flow) do
            if not row.note and Near(row, sec) then close = true break end
        end
    end
    return function(row, sec) return (close and Near(row, sec) or not close and Far(row)) and Shows(row) and true or false end
end

local function Look(self)
    CloseList(self)
    self.want = Wanted(self)
    self.searching = self.want ~= nil
    self:Refresh()
    Arrange(self)
    self.list.To(0)
    self:MarkNav()
    self.count:SetShown(self.searching and #self.found == 0)
end

M.Search = function(self, query)
    self.query = strtrim(query or ""):lower()
    self.clear:SetShown(self.query ~= "")
    if self.query == "" and self.show == "all" then
        if self.searching then
            self.want, self.searching, self.fresh = nil, false, true
            self.count:Hide()
            self:ShowSection(self.theme, self.tab)
        end
        return
    end
    Look(self)
    self:Point(nil)
    self:Point(self.found[1] and self.found[1].row)
end

M.ClearSearch = function(self)
    if not (self.searching or self.show ~= "all") then return end
    self.show = "all"
    self.edit:SetText("")
    self.edit:ClearFocus()
    if self.searching then self:Search("") end
end

local function BuildSearch(self, f)
    local s, edit = P.Input(f, 205, 40, 34, 28)
    s:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -8)
    edit:SetMaxLetters(30)
    local lens = P.Art(s, "lens", "OVERLAY")
    lens:SetSize(20, 20)
    lens:SetPoint("LEFT", s, "LEFT", 12, 0)
    lens:SetAlpha(0.75)
    local hint = P.Text(edit, 12, { 0.608, 0.608, 0.608 })
    hint:SetPoint("LEFT", edit, "LEFT", 1, 0)
    hint:SetText("Search")
    local clear = P.Round(s, "clear", 20)
    clear:SetPoint("RIGHT", s, "RIGHT", -11, 0)
    clear:SetScript("OnClick", function() edit:SetText(""); edit:ClearFocus() end)
    clear:Hide()
    local function Hint() hint:SetShown(edit:GetText() == "" and not edit:HasFocus()) end
    self.edit, self.clear, self.query, self.show = edit, clear, "", "all"
    self.count = P.Text(f, 12, P.HEAD)
    self.count:SetPoint("CENTER", f, "TOPLEFT", SIDE + MIDDLE / 2, -260)
    self.count:SetText("Nothing found")
    self.count:Hide()
    edit:SetScript("OnTextChanged", function()
        Hint()
        if strtrim(edit:GetText()):lower() ~= self.query then self:Search(edit:GetText()) end
    end)
    edit:SetScript("OnEditFocusGained", Hint)
    edit:SetScript("OnEditFocusLost", Hint)
    edit:SetScript("OnEnterPressed", function() edit:ClearFocus() end)
    edit:SetScript("OnEscapePressed", function() edit:SetText(""); edit:ClearFocus() end)

    local b = CreateFrame("Button", nil, f)
    b:SetSize(28, 28)
    b:SetPoint("TOPLEFT", f, "TOPLEFT", 217, -14)
    local ring, art = P.Art(b, "square", "BORDER"), P.Art(b, "filter")
    ring:SetSize(40, 40)
    ring:SetPoint("CENTER")
    art:SetSize(24, 24)
    art:SetPoint("CENTER")
    b.lit = P.Art(b, "filter", "OVERLAY")
    b.lit:SetAllPoints(art)
    b.lit:SetBlendMode("ADD")
    local hot = P.Art(b, "filter", "HIGHLIGHT")
    hot:SetAllPoints(art)
    hot:SetBlendMode("ADD")
    hot:SetAlpha(0.5)
    b:SetScript("OnClick", function()
        Click()
        P.Menu(f, b, SHOW, self.show, function(v)
            self.show = v
            if v == "all" and self.query == "" then
                self.searching = true
                return self:Search("")
            end
            self:Search(self.query)
        end)
    end)
    self.filter = b
end

local function BuildNav(self, f)
    self.nav, self.tabs, self.foot = {}, {}, {}
    for _, t in ipairs(THEMES) do
        if t.book == "options" then
            local b = CreateFrame("Button", nil, f)
            b:SetSize(SIDE - 28, 34)
            b:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -(70 + #self.nav * 36))
            b.key = t.key
            local glow = P.Glow(b)
            local art = b:CreateTexture(nil, "ARTWORK")
            art:SetSize(28, 28)
            art:SetPoint("LEFT", b, "LEFT", 7, 0)
            C.SetIcon(art, ns.Icons[t.icon])
            b.text, b.count, b.icon = P.Text(b, 13), P.Text(b, 12, P.HEAD), art
            b.text:SetPoint("LEFT", b, "LEFT", 43, 0)
            b.text:SetText(t.label)
            b.count:SetPoint("RIGHT", b, "RIGHT", -9, 0)
            local hot
            local function Show()
                P.Tint(b.text, (b.active or hot) and P.HIGH or P.NORMAL)
                P.Quiet(art, not (b.active or hot), 0.25, 0.8)
                glow:SetShown(hot)
            end
            b.on = function(v) b.active = v; Show() end
            b:SetScript("OnEnter", function() hot = true; Show() end)
            b:SetScript("OnLeave", function() hot = nil; Show() end)
            b:SetScript("OnClick", function()
                P.Sound("step")
                if self.searching then
                    for _, sec in ipairs(t.shown) do
                        if sec.y then return self.list.Glide(sec.y - 28) end
                    end
                    return
                end
                self:ShowSection(t.key)
            end)
            self.nav[#self.nav + 1] = b
        end
    end
    local edit, test = P.Button(f, "Edit Mode", 110, 28), P.Button(f, "Test mode", 110, 28)
    edit:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -(H - 42))
    test:SetPoint("TOPLEFT", f, "TOPLEFT", 134, -(H - 42))
    edit:SetScript("OnClick", function() Click(); ns:SlashCommand("edit") end)
    test:SetScript("OnClick", function() Click(); self:ShowSection("test") end)
    local held = P.Three(test, "buttonLit", 28, "ARTWORK", 2)
    test.hold = function(v) held:SetShown(v) end
    edit.padRow, test.padRow = "foot", "foot"
    self.foot.edit, self.foot.test = edit, test
    for i, it in ipairs({ { "options", "Options" }, { "profiles", "Profiles" }, { "help", "Help" } }) do
        local b = P.Tab(f, it[2], 100)
        b.padRow = "tabs"
        b:SetPoint("TOPLEFT", f, "TOPLEFT", 14 + (i - 1) * 107, -H)
        b:SetScript("OnClick", function()
            P.Sound("tab")
            if it[1] == "options" then self:ShowSection(self.last or "style", self.lastTab) else self:ShowSection(it[1]) end
        end)
        self.tabs[it[1]] = b
    end
end

local function BuildFrame(self)
    local f = CreateFrame("Frame", "GonkastUIOptionsFrame", UIParent)
    self.frame = f
    f:SetScale(SIZE)
    f:SetSize(W, H)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:SetClampRectInsets(-8, 8, 8, -48)
    f:EnableMouse(true)
    f:Hide()
    local back = P.Cut(f:CreateTexture(nil, "BACKGROUND", nil, -7), "back", 0, 0, 1024, 1024)
    back:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE - 8, 0)
    back:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    local xs, ys = { { 0, SIDE - 20, 0, 280 }, { SIDE - 20, SIDE + 20, 280, 360 } }, { { 0, 32, 176, 240 }, { 32, H - 32, 240, 832 }, { H - 32, H, 832, 896 } }
    for _, x in ipairs(xs) do
        for _, y in ipairs(ys) do
            local t = P.Cut(f:CreateTexture(nil, "BACKGROUND", nil, -5), "panel", x[3], y[3], x[4], y[4])
            t:SetPoint("TOPLEFT", f, "TOPLEFT", x[1], -y[1])
            t:SetSize(x[2] - x[1], y[2] - y[1])
        end
    end
    for _, y in ipairs({ 44, H - 74 }) do
        local line = P.Art(f, "line", "BACKGROUND", -4)
        line:SetSize(SIDE - 7, 24)
        line:SetPoint("TOPLEFT", f, "TOPLEFT", 3.5, -y)
    end
    local rim = CreateFrame("Frame", nil, f)
    rim:SetAllPoints(f)
    rim:SetFrameLevel(f:GetFrameLevel() + 90)
    local edge = P.Nine(rim, "frame", 64, 8)
    P.Put(edge["31"], "notch")
    local close = P.Close(f, 24)
    close:SetPoint("CENTER", f, "TOPRIGHT", -12.5, -12.5)
    close:SetFrameLevel(f:GetFrameLevel() + 95)
    close:SetScript("OnClick", function() f:Hide() end)
    ns.EscClose(f)
    f.padBox = CreateFrame("Frame", nil, f)
    f.padBox:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    f.padBox:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, -48)
    if ns.Pad then ns.Pad.Window(f) end
    return f
end

M.Build = function(self)
    if self.frame then return end
    self.controls = {}
    self.pages, self.sections, self.moduleRows, self.order = {}, {}, {}, {}
    local f = BuildFrame(self)

    local pt = self.db.profile.point
    if type(pt) == "table" and pt[1] then
        f:SetPoint(pt[1], UIParent, pt[2] or pt[1], pt[3] or 0, pt[4] or 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 24)
    end
    C.Draggable(f, f, function()
        local a, _, b, x, y = f:GetPoint(1)
        self.db.profile.point = { a, b, x, y }
    end)

    BuildNav(self, f)
    BuildView(self, f)
    local panel = CreateFrame("Frame", nil, f)
    panel:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE, -2)
    panel:SetSize(MIDDLE, ROOM)
    if ns.Pad then ns.Pad.Pass(panel) end
    self.list = P.Scroller({}, panel, 84, 8)
    self.list.child:SetWidth(MIDDLE)
    self.list.OnScroll = function(at) Spot(self, at) end
    BuildSearch(self, f)

    local apply = Kit.Secured(P.Button(f, "Apply & Reload", 164, 28), f)
    apply.Arm(true)
    apply:SetScript("OnClick", function()
        ns:Print(InCombatLockdown() and "Leave combat, then press it again." or "Type /reload to apply your changes.")
    end)
    apply:SetPoint("BOTTOM", f, "BOTTOMRIGHT", -(W - RIGHT - VIEW / 2), 14)
    self.applyBtn = apply
    self.reloadNote = P.Text(f, 12, P.WARN)
    self.reloadNote:SetPoint("BOTTOM", apply, "TOP", 0, 7)

    for _, t in ipairs(THEMES) do
        t.shown = {}
        for _, d in ipairs(t.sections) do
            if not d.cond or d.cond() then BuildSection(self, t, d) end
        end
    end
    MarkReload(self, "none", false)

    f:SetScript("OnShow", function()
        self:Refresh()
        Arrange(self)
        self.list.To(self.list.at)
        f:SetAlpha(0)
        P.FadeTo(f, 1, 6)
    end)
    f:HookScript("OnHide", function()
        CloseList(self)
        self:ClearSearch()
        if self.catch then self.catch:Hide() end
    end)
    C.OnRestyle(function() if f:IsShown() then Arrange(self) end end)
    self:ShowSection("style")
end

M.ShowSection = function(self, key, tab, part)
    local path = not tab and ALIAS[key] or MOVED[key .. "/" .. (tab or "")]
    if path then key, tab = path:match("^(%w+)/(%w+)$") end
    local t = Theme(key)
    if not t then return end
    if self.searching or self.show ~= "all" then
        self.searching, self.want = false, nil
        self:ClearSearch()
        self.query, self.show = "", "all"
        self.edit:SetText("")
        self.clear:Hide()
        self.count:Hide()
    end
    local own = part and self.moduleRows[part]
    local sec = own and own.sec or self.sections[key .. "/" .. (tab or "")] or t.shown[1]
    CloseList(self)
    t = sec.theme
    local near = self.book == t.book and sec.y ~= nil and not self.fresh
    self.fresh = nil
    self.book, self.hint, self.section = t.book, nil, sec.key
    self:Refresh()
    Arrange(self)
    self.section = sec.key
    if near then
        self.list.Glide(sec.y - 28, true)
    else
        self.list.To(sec.y - 28)
        self.list.child:SetAlpha(0)
        P.FadeTo(self.list.child, 1, 6)
    end
    P.Tween(sec.box.title, 0.9, function(k)
        local a, b = P.HIGH, P.HEAD
        sec.box.title:SetTextColor(a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k)
    end, nil, function(k) return k * k end)
    self.theme, self.tab, self.section = t.key, sec.tab, sec.key
    if t.book == "options" then self.last, self.lastTab = t.key, sec.tab end
    self:MarkNav()
    self:Point(nil)
    self:Point(own or sec.page.Start and sec.page.Start() or nil)
    self:Explain()
end

M.Refresh = function(self)
    for _, row in ipairs(self.controls or {}) do
        if row.Refresh then pcall(row.Refresh) end
    end
    for _, row in ipairs(self.controls or {}) do
        if row.Paint then row.Paint() end
    end
    if self.view then self:Explain() end
end

M.Toggle = function(self, section)
    self:Build()
    if self.frame:IsShown() and not section then
        self.frame:Hide()
    else
        self.frame:Show()
        if section then self:ShowSection(section) end
    end
end

BINDING_HEADER_GONKASTUI = "GonkastUI"
BINDING_NAME_GONKASTUI_OPTIONS = "Toggle Options Panel"
function GonkastUI_ToggleOptions()
    local m = ns:GetModule("Options", true)
    if m then m:Toggle() end
end
