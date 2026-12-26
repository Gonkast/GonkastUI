local _, ns = ...

local M = ns:NewModule("BossTimeline")
M.label = "Boss timers"
M.defaults = { profile = { line = true } }

local C, API = ns.Canvas, ns.API
local LINE = { x = 580, top = 250, bottom = 680 }
local TOPS, WIDER = { corners = 170, legacy = 400 }, { corners = 640, plates = 640 }
local SPAN, ROWS, GAP, SIZE = 36, 6, 40, 34
local NAME_X, NAME_W, NAME_FONT, TIME_FONT = 25, 180, 12, 14
local EVERY, SLIDE, FADE_IN, FADE_OUT, LATE = 0.25, 9, 0.25, 0.3, 5
local PAUSED, DIM = 1, 0.55

M.Spot = function(layout)
    local top = TOPS[layout] or 250
    return { x = (WIDER[layout] or 580) - SIZE / 2, y = top, w = SIZE + NAME_X + NAME_W * 0.6, h = 430 }
end
local FRAME = "skin/04_square_frame"
local ATTR = "overrideViewType"
local DEMO = {
    { left = 4, every = 24, name = "Ruin", icon = "Interface\\Icons\\Spell_Shadow_ShadowBolt" },
    { left = 11, every = 31, name = "Shadow Rift", icon = "Interface\\Icons\\Spell_Shadow_AntiShadow" },
    { left = 26, every = 35, name = "Summon Adds", icon = "Interface\\Icons\\Spell_Shadow_SummonVoidWalker" },
}

local function Try(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
end

local function None() return Enum and Enum.EncounterTimelineViewType and Enum.EncounterTimelineViewType.None end

local function Ready()
    local T = _G.C_EncounterTimeline
    if not (T and T.GetSortedEventList and T.GetEventTimeRemaining and T.GetEventInfo and T.SetViewType and None()) then return false end
    return Try(T.IsFeatureAvailable) ~= false
end

M.Available = Ready

local function MakeRow(self)
    local r = CreateFrame("Frame", nil, self.frame)
    r:SetSize(SIZE, SIZE)
    r:SetFrameLevel(self.frame:GetFrameLevel() + 2)
    local _, _, _, _, _, art = C.Texture(FRAME)
    local hole = art and art.rect or { x = 0.18, y = 0.18, w = 0.63, h = 0.64 }
    local back = r:CreateTexture(nil, "BACKGROUND", nil, 0)
    back:SetPoint("TOPLEFT", r, "TOPLEFT", hole.x * SIZE, -hole.y * SIZE)
    back:SetSize(hole.w * SIZE, hole.h * SIZE)
    back:SetColorTexture(0.05, 0.04, 0.035, 1)
    r.icon = r:CreateTexture(nil, "BACKGROUND", nil, 1)
    r.icon:SetAllPoints(back)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local veil = r:CreateTexture(nil, "BORDER")
    veil:SetAllPoints(back)
    veil:SetColorTexture(0, 0, 0, 0.35)
    r.edge = r:CreateTexture(nil, "ARTWORK")
    r.edge:SetSize(SIZE, SIZE)
    r.edge:SetPoint("CENTER", r, "CENTER", 0, 0)
    C.ApplyTexture(r.edge, FRAME)
    C.Shadow(r, r.edge, FRAME)
    r.time = r:CreateFontString(nil, "OVERLAY")
    C.StyleText(r.time, TIME_FONT)
    r.time:SetPoint("CENTER", r, "CENTER", 0, 0)
    r.name = r:CreateFontString(nil, "OVERLAY")
    C.StyleText(r.name, NAME_FONT)
    C.Names(r.name)
    r.name:SetPoint("LEFT", r, "CENTER", NAME_X, 0)
    r.name:SetWidth(NAME_W)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r:Hide()
    return r
end

local function Free(self)
    for _, r in ipairs(self.rows) do
        if not r.id then return r end
    end
    local r = MakeRow(self)
    self.rows[#self.rows + 1] = r
    return r
end

local function Fill(r, id, demo)
    r.id, r.demo, r.leaving, r.late, r.y, r.alpha, r.wrote = id, demo, nil, nil, nil, 0, nil
    if demo then
        r.icon:SetTexture(demo.icon)
        r.name:SetText(demo.name)
    else
        local info = Try(C_EncounterTimeline.GetEventInfo, id)
        if type(info) == "table" then
            pcall(r.icon.SetTexture, r.icon, info.iconFileID)
            pcall(r.name.SetText, r.name, info.spellName)
        end
    end
    C.Paint(r.name, "sub")
    C.Paint(r.time, "text")
    r.icon:SetDesaturated(false)
    r:SetAlpha(0)
    r:Show()
end

local function Left(r)
    if r.demo then return r.demo.ends - GetTime() end
    local v = Try(C_EncounterTimeline.GetEventTimeRemaining, r.id)
    return API.IsSafeNumber(v) and v or nil
end

local function Leave(r)
    if not r.leaving then r.leaving = true end
end

local function Gather(self)
    local live = {}
    if self.demo then
        for _, d in ipairs(self.demo) do
            if d.ends <= GetTime() then d.ends, d.id = d.ends + d.every, {} end
            if d.ends - GetTime() <= SPAN then live[#live + 1] = { d.id, d } end
        end
    else
        local list = Try(C_EncounterTimeline.GetSortedEventList, ROWS, SPAN, true, false)
        for i, id in ipairs(type(list) == "table" and list or {}) do
            if i <= ROWS then live[#live + 1] = { id } end
        end
    end
    local keep = {}
    for _, e in ipairs(live) do keep[e[1]] = e end
    for _, r in ipairs(self.rows) do
        if r.id and not r.leaving then
            if keep[r.id] then keep[r.id] = nil else Leave(r) end
        end
    end
    for _, e in ipairs(live) do
        if keep[e[1]] then Fill(Free(self), e[1], e[2]) end
    end
    for _, r in ipairs(self.rows) do
        if r.id and not r.demo then
            local paused = Try(C_EncounterTimeline.GetEventState, r.id) == PAUSED
            r.icon:SetDesaturated(paused)
            r.dim = paused and DIM or 1
        end
    end
end

local function Sooner(a, b) return a.left < b.left end

local order = {}
local function Draw(self, elapsed)
    wipe(order)
    for _, r in ipairs(self.rows) do
        if r.id then
            local left = Left(r)
            if left then r.left = left elseif not r.left then Leave(r) r.left = 0 end
            if r.left <= 0 then Leave(r) end
            if not r.leaving then order[#order + 1] = r end
        end
    end
    table.sort(order, Sooner)
    local height, floor = LINE.bottom - LINE.top - SIZE, nil
    for _, r in ipairs(order) do
        local y = math.min(1, math.max(0, r.left / SPAN)) * height
        if floor and y < floor + GAP then y = floor + GAP end
        floor = y
        r.goal = y
        local s = math.ceil(r.left)
        if s ~= r.wrote then
            r.wrote = s
            r.time:SetText(s)
        end
        local late = r.left <= LATE
        if late ~= (r.late or false) then
            r.late = late
            C.Paint(r.time, late and "title" or "text")
            C.Paint(r.name, late and "title" or "sub")
            if late then C.Pop(r, 1.18, 0.3) end
        end
    end
    local any = false
    for _, r in ipairs(self.rows) do
        if r.id then
            any = true
            local out = r.leaving or r.goal and r.goal > height + 1
            local k = out and -elapsed / FADE_OUT or elapsed / FADE_IN
            r.alpha = math.max(0, math.min(1, r.alpha + k))
            local goal = r.goal or 0
            if r.leaving and r.left <= 0 then goal = 0 end
            r.y = r.y and r.y + (goal - r.y) * math.min(1, elapsed * SLIDE) or goal
            if r.leaving and r.alpha == 0 then
                r.id, r.demo, r.y, r.goal, r.left = nil, nil, nil, nil, nil
                r:Hide()
            else
                r:SetAlpha(r.alpha * (r.dim or 1))
                r:ClearAllPoints()
                r:SetPoint("BOTTOM", self.frame, "BOTTOM", 0, r.y)
            end
        end
    end
    local goal = any and 1 or 0
    local a = self.frame:GetAlpha()
    if a ~= goal then
        a = goal > a and math.min(1, a + elapsed / FADE_IN) or math.max(0, a - elapsed / FADE_OUT)
        self.frame:SetAlpha(a)
    end
    if not any and a == 0 then self.frame:Hide() end
end

local function Look(self)
    if not (self.frame and (self.demo or self.mine)) then return end
    Gather(self)
    for _, r in ipairs(self.rows) do
        if r.id then self.frame:Show() return end
    end
end

local function Build(self)
    if self.frame then return end
    local top = TOPS[C.Layout()]
    LINE.x = WIDER[C.Layout()] or LINE.x
    if top then LINE.top, LINE.bottom = top, top + LINE.bottom - LINE.top end
    local g = C.Group("BossTimelineGroup", "CENTER", "MEDIUM")
    local f = CreateFrame("Frame", "GonkastUIBossTimeline", g)
    C.Place(f, nil, g, { x = LINE.x - SIZE / 2, y = LINE.top, w = SIZE, h = LINE.bottom - LINE.top })
    f:SetAlpha(0)
    f:Hide()
    self.frame, self.rows = f, {}
    local soft = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    C.ApplyTexture(soft, "fx/soft_disc")
    soft:SetVertexColor(0, 0, 0)
    soft:SetAlpha(0.6 * C.ShadowAlpha())
    soft:SetPoint("TOPLEFT", f, "TOPLEFT", -8, 34)
    soft:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 8, -34)
    local line = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.PaintLine(line)
    line:SetWidth(2)
    line:SetPoint("TOP", f, "TOP", 0, 0)
    line:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
    local since = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        since = since + elapsed
        if since >= EVERY then
            since = 0
            Gather(self)
        end
        Draw(self, elapsed)
    end)
end

M.Demo = function(self, on)
    if on and not self.db.profile.line then on = false end
    if (self.demo ~= nil) == (on and true or false) then return end
    if on then
        Build(self)
        self.demo = {}
        for i, d in ipairs(DEMO) do
            self.demo[i] = { id = {}, ends = GetTime() + d.left, every = d.every, name = d.name, icon = d.icon }
        end
    else
        self.demo = nil
    end
    if self.frame then
        for _, r in ipairs(self.rows) do if r.id then Leave(r) end end
    end
    Look(self)
end

M.Frame = function(self)
    if not (self.db.profile.line and _G.C_EncounterTimeline) then return end
    Build(self)
    return self.frame
end

local function Take(self)
    local box, T = _G.EncounterTimeline, _G.C_EncounterTimeline
    if not (box and Ready()) then return end
    if InCombatLockdown() and box:IsProtected() then self.waiting = true return end
    self.waiting = nil
    local set = box:GetAttribute(ATTR)
    if self.db.profile.line then
        if set ~= nil and not self.mine then return end
        self.mine = true
        Build(self)
        box:SetAttribute(ATTR, None())
        Try(T.SetViewType, None())
        Look(self)
    elseif self.mine then
        self.mine = nil
        box:SetAttribute(ATTR, nil)
        Try(box.UpdateSystemSettingViewType, box)
        for _, r in ipairs(self.rows) do if r.id then Leave(r) end end
    end
end

M.SetLine = function(self, on)
    self.db.profile.line = on and true or false
    if not on then self:Demo(false) end
    Take(self)
end

M.OnEnable = function(self)
    if not Ready() then return end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ENCOUNTER_TIMELINE_EVENT_ADDED",
        "ENCOUNTER_TIMELINE_EVENT_REMOVED", "ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", "ENCOUNTER_TIMELINE_STATE_UPDATED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event)
        if event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" then
            if not self.mine and self.db.profile.line then Take(self) end
        elseif event == "PLAYER_REGEN_ENABLED" then
            if self.waiting then Take(self) end
        else
            Look(self)
        end
    end)
    Take(self)
end
