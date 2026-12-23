local _, ns = ...

local M = ns:NewModule("MirrorTimers")
M.label = "Mirror timers"
M.standDowns = { "MyCustomFrames" }
M.defaults = { profile = {} }

local C = ns.Canvas
local GAP = 44

local COLORS = {
    BREATH = { 0.12, 0.25, 0.62 },
    EXHAUSTION = { 0.62, 0.42, 0.08 },
    FEIGNDEATH = { 0.55, 0.42, 0.18 },
    DEATH = { 0.45, 0.45, 0.45 },
}
local LABELS = { BREATH = "Breath", EXHAUSTION = "Fatigue", FEIGNDEATH = "Feign Death", DEATH = "Release" }

local function FormatTime(sec)
    if sec >= 60 then return ("%d:%02d"):format(math.floor(sec / 60), math.floor(sec % 60)) end
    return ("%.0f"):format(sec)
end

local function Tick(b, elapsed)
    b.acc = (b.acc or 0) + elapsed
    if b.acc < 0.05 then return end
    b.acc = 0
    local ok, ms = pcall(GetMirrorTimerProgress, b.timer)
    if not ok or type(ms) ~= "number" or (issecretvalue and issecretvalue(ms)) then return end
    local v = math.max(0, ms / 1000)
    b.bar:SetValue(v)
    b.time:SetText(FormatTime(v))
end

local function Build(self)
    local c = C.Bar(self.group, "mirror-1")
    if not c then return end
    local layer = c.textLayer
    if not layer then
        layer = CreateFrame("Frame", nil, c)
        layer:SetAllPoints(c)
        layer:SetFrameLevel(c:GetFrameLevel() + 6)
        layer.canvasX, layer.canvasY = c.canvasX, c.canvasY
    end
    c.label = C.Text(layer, "mirror-1-spell")
    c.time = C.Text(layer, "mirror-1-time")
    c:Hide()
    return c
end

local function Layout(self)
    local n = 0
    for _, b in ipairs(self.bars) do
        if b.timer then
            n = n + 1
            local base = self.base
            b:ClearAllPoints()
            b:SetPoint(base[1], base[2], base[3], base[4], base[5] - GAP * (n - 1))
        end
    end
end

local function Start(self, timer, value, maxValue, scale, paused, label)
    if not timer then return end
    local b
    for _, x in ipairs(self.bars) do if x.timer == timer then b = x end end
    if not b then for _, x in ipairs(self.bars) do if not x.timer and not b then b = x end end end
    if not b then return end
    b.timer = timer
    b.bar:SetMinMaxValues(0, math.max(1, (maxValue or 1) / 1000))
    b.bar:SetValue((value or 0) / 1000)
    local col = COLORS[timer] or COLORS.BREATH
    C.SetFillColor(b.bar, col[1], col[2], col[3])
    b.label:SetText(LABELS[timer] or label or timer)
    b.paused = paused and paused ~= 0
    b:SetScript("OnUpdate", not b.paused and Tick or nil)
    b:Show()
    Layout(self)
end

local function Stop(self, timer)
    for _, b in ipairs(self.bars) do
        if b.timer == timer then
            b.timer = nil
            b:SetScript("OnUpdate", nil)
            b:Hide()
        end
    end
    Layout(self)
end

local function Scan(self)
    if not GetMirrorTimerInfo then return end
    for i = 1, (MIRRORTIMER_NUMTIMERS or 3) do
        local ok, timer, value, maxValue, scale, paused, label = pcall(GetMirrorTimerInfo, i)
        if ok and timer and timer ~= "UNKNOWN" and type(maxValue) == "number" and maxValue > 0 then
            pcall(Start, self, timer, value, maxValue, scale, paused, label)
        end
    end
end

M.OnEnable = function(self)
    if not C.Get("mirror-1") then return end
    C.Rebase("mirror", 0, C.TopDrop())
    self.group = C.Group("MirrorGroup", "TOP")
    C.Shift(self.group, 0, C.TopDrop())
    self.bars = {}
    for i = 1, 3 do self.bars[i] = Build(self) end
    if not self.bars[1] then return end
    self.base = { self.bars[1]:GetPoint(1) }

    for _, n in ipairs({ "MirrorTimerContainer", "MirrorTimer1", "MirrorTimer2", "MirrorTimer3" }) do
        if _G[n] then ns.Blizzard.Hide(n, "alpha") end
    end

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "MIRROR_TIMER_START", "MIRROR_TIMER_STOP", "MIRROR_TIMER_PAUSE", "PLAYER_ENTERING_WORLD" }) do
        ev:RegisterEvent(e)
    end
    ev:SetScript("OnEvent", function(_, event, ...)
        if event == "MIRROR_TIMER_START" then pcall(Start, self, ...)
        elseif event == "MIRROR_TIMER_STOP" then Stop(self, ...)
        elseif event == "MIRROR_TIMER_PAUSE" then
            local a1, a2 = ...
            for _, b in ipairs(self.bars) do
                local hit, paused
                if type(a1) == "number" then hit, paused = b.timer ~= nil, a1 > 0
                else hit, paused = b.timer == a1, a2 and a2 ~= 0 end
                if hit then
                    b.paused = paused
                    b:SetScript("OnUpdate", not paused and Tick or nil)
                end
            end
        else
            for _, b in ipairs(self.bars) do b.timer = nil; b:SetScript("OnUpdate", nil); b:Hide() end
            Scan(self)
        end
    end)
    Scan(self)
end
