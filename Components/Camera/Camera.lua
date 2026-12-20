local _, ns = ...

local M = ns:NewModule("Camera")
M.label = "Dynamic camera"
M.standDowns = { "DynamicCam" }
M.defaults = { profile = { on = true, talk = true } }

local GetCVar = (C_CVar and C_CVar.GetCVar) or GetCVar
local SetCVar = (C_CVar and C_CVar.SetCVar) or SetCVar

local CVARS = {
    { "CameraKeepCharacterCentered", "0" },
    { "test_cameraOverShoulder", "0" },
    { "test_cameraDynamicPitch", "1" },
    { "test_cameraDynamicPitchBaseFovPad", "0.99" },
    { "test_cameraDynamicPitchBaseFovPadDownScale", "1" },
    { "test_cameraDynamicPitchBaseFovPadFlying", "1" },
    { "test_cameraDynamicPitchSmartPivotCutoffDist", "39" },
    { "cameraDistanceMaxZoomFactor", "2.6" },
    { "cameraZoomSpeed", "50" },
}

local PLATE_CVARS = {
    { "test_cameraTargetFocusEnemyEnable", "1" },
    { "test_cameraTargetFocusEnemyStrengthYaw", "0.5" },
    { "test_cameraTargetFocusEnemyStrengthPitch", "0" },
}
local function Plates() return ns.Canvas.Layout() == "plates" end
local function Shared(name)
    if not (name:find("^test_camera") or name == "CameraKeepCharacterCentered") then return false end
    local ac = ns:GetModule("ActionCombat", true)
    return ac and ac.Active() or false
end

local function Silence()
    if GameEvent and GameEvent.UnregisterInternalEvent then
        pcall(GameEvent.UnregisterInternalEvent, "EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED")
    elseif UIParent then
        UIParent:UnregisterEvent("EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED")
    end
end

local function Apply()
    local g = ns.db.global
    g.cameraOrig = g.cameraOrig or {}
    Silence()
    local function Set(e)
        local name, val = e[1], e[2]
        if Shared(name) then return end
        local cur = GetCVar(name)
        if cur ~= nil then
            if g.cameraOrig[name] == nil then g.cameraOrig[name] = cur end
            if cur ~= val then SetCVar(name, val) end
        end
    end
    for _, e in ipairs(CVARS) do
        if e[1] ~= "test_cameraOverShoulder" or not Plates() then Set(e)
        elseif g.cameraOrig[e[1]] == nil then g.cameraOrig[e[1]] = GetCVar(e[1]) end
    end
    for _, e in ipairs(PLATE_CVARS) do
        local old = not Shared(e[1]) and g.cameraOrig[e[1]] or nil
        if Plates() then Set(e)
        elseif old ~= nil then SetCVar(e[1], old); g.cameraOrig[e[1]] = nil end
    end
end

local function Restore()
    local g = ns.db.global
    local orig = g.cameraOrig
    if not orig then return end
    Silence()
    local kept
    for name, val in pairs(orig) do
        if Shared(name) then
            kept = kept or {}
            kept[name] = val
        elseif GetCVar(name) ~= nil then SetCVar(name, val) end
    end
    g.cameraOrig = kept
end

local SHOULDER, GLIDE = 0.45, 0.45
local SHOULDER_CORNERS, SHOULDER_PLATES = 1.0, 1.2

local function Corners() return ns.Canvas.Layout() == "corners" end
local function CameraOn(self) return self.db.profile.on or Corners() or Plates() end
local glider = CreateFrame("Frame")
glider:Hide()

local talk
local function Talking()
    local f = _G.DUIQuestFrame
    return talk ~= nil or f and f:IsShown() or false
end

local function Shoulder(self)
    if Shared("test_cameraOverShoulder") or Talking() then return end
    local want = 0
    if Corners() then
        want = SHOULDER_CORNERS
    elseif Plates() then
        want = SHOULDER_PLATES
    elseif self.db.profile.on and ns.Canvas.Layout() == "split" and not UnitExists("target") then
        want = SHOULDER
    end
    local cur = tonumber(GetCVar("test_cameraOverShoulder")) or 0
    if math.abs(cur - want) < 0.01 then return end
    local from, t = cur, 0
    glider:SetScript("OnUpdate", function(f, el)
        t = math.min(1, t + el / GLIDE)
        local k = t * t * (3 - 2 * t)
        Silence()
        SetCVar("test_cameraOverShoulder", string.format("%.3f", from + (want - from) * k))
        if t >= 1 then f:Hide() end
    end)
    glider:Show()
end

local TALK_CVARS = {
    CameraKeepCharacterCentered = 0,
    CameraReduceUnexpectedMovement = 0,
    test_cameraTargetFocusEnemyEnable = 0,
    test_cameraTargetFocusInteractEnable = 1,
}
local TALK_YAW, TALK_PITCH, TALK_ZOOM = "test_cameraTargetFocusInteractStrengthYaw", "test_cameraTargetFocusInteractStrengthPitch", 4.5
local YAW, PITCH, LINGER, FRAMING, REACH = 0.5, 0.6, 0.25, 0.45, 0.85
local GO_IN, GO_BACK, GIVE_UP, CALM = 0.4, 0.6, 8, 0.15
local talker = CreateFrame("Frame")
talker:Hide()

local function Side()
    local f, w = _G.DUIQuestFrame, GetScreenWidth() * UIParent:GetEffectiveScale()
    local l, r = f:GetLeft(), f:GetRight()
    if not (l and r) or w <= 0 then return 0 end
    local k = f:GetEffectiveScale()
    l, r = l * k / w, r * k / w
    if (l + r) / 2 < 0.5 then return -math.max(0, math.min(FRAMING, r)) end
    return math.max(0, math.min(FRAMING, 1 - l))
end

local function Damp(name, cur, to, time, el)
    local w = 2 / time
    local x = w * el
    local fall = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)
    local gap = cur - to
    local speed = talk.speed[name] or 0
    local push = (speed + w * gap) * el
    talk.speed[name] = (speed - w * push) * fall
    return to + (gap + push) * fall
end

local function Ease(name, to, time, el)
    local live, cur = tonumber(GetCVar(name)) or 0, talk.at[name]
    if not cur or math.abs(live - cur) > 0.002 then cur = live end
    if math.abs(cur - to) < 0.004 and math.abs(talk.speed[name] or 0) < 0.02 then return true end
    cur = Damp(name, cur, to, time, el)
    talk.at[name] = cur
    SetCVar(name, string.format("%.4f", cur))
end

local function TalkZoom(to, time, el)
    if math.abs(to - talk.zoom) < 0.01 and math.abs(talk.speed.zoom or 0) < 0.02 then return true end
    local step = Damp("zoom", talk.zoom, to, time, el) - talk.zoom
    talk.zoom = talk.zoom + step
    if step < 0 then CameraZoomIn(-step) else CameraZoomOut(step) end
    return false
end

local function Push(by)
    if by < 0 then CameraZoomIn(-by) else CameraZoomOut(by) end
end

local function ZoomIsBack(el)
    local live = GetCameraZoom()
    if math.abs(live - (talk.live or -1)) > 0.002 then
        talk.live, talk.calm = live, 0
        return false
    end
    talk.calm = talk.calm + el
    if talk.calm < CALM then return false end
    local gap, last = talk.base - live, talk.push
    if math.abs(gap) < 0.01 then return true end
    if last and math.abs(gap) > math.abs(last) * 0.9 then
        Push(-last)
        return true
    end
    talk.tries = (talk.tries or 0) + 1
    if talk.tries > 10 then return true end
    talk.push, talk.calm = gap, 0
    Push(gap)
    return false
end

local function EndTalk(self, now)
    local t = talk
    if not t then return end
    talk = nil
    talker:Hide()
    for name, val in pairs(t.cvars) do SetCVar(name, val) end
    if now or Shared("test_cameraOverShoulder") then SetCVar("test_cameraOverShoulder", t.shoulder) end
    if now then Push(t.base - GetCameraZoom()) end
    if not now then Shoulder(self) end
end

local function StartTalk(self)
    if not (self:IsEnabled() and CameraOn(self) and self.db.profile.talk) or IsMounted() then return end
    local db = _G.DialogueUI_DB
    if type(db) == "table" and db.CameraMovement ~= 0 then return end
    if talk then talk.closed = nil return end
    local zoom = GetCameraZoom()
    if not zoom or zoom < 1 then return end
    glider:Hide()
    Silence()
    talk = { cvars = {}, at = {}, speed = {}, base = zoom, zoom = zoom, shoulder = GetCVar("test_cameraOverShoulder") or "0" }
    for name, val in pairs(TALK_CVARS) do
        local cur = GetCVar(name)
        if cur ~= nil then talk.cvars[name] = cur; SetCVar(name, val) end
    end
    for _, name in ipairs({ TALK_YAW, TALK_PITCH }) do
        local cur = GetCVar(name)
        if cur ~= nil then talk.cvars[name] = cur; SetCVar(name, "0") end
    end
    talker:Show()
end

local function TalkTick(self, el)
    el = math.min(el, 0.05)
    if _G.DUIQuestFrame:IsShown() and not IsMounted() then
        talk.closed, talk.live, talk.push, talk.tries = nil, nil, nil, nil
        local zoom = math.min(talk.base, TALK_ZOOM)
        TalkZoom(zoom, GO_IN, el)
        Ease("test_cameraOverShoulder", Side() * REACH * zoom, GO_IN, el)
        Ease(TALK_YAW, YAW, GO_IN, el)
        Ease(TALK_PITCH, PITCH, GO_IN, el)
        return
    end
    talk.closed = (talk.closed or 0) + el
    if talk.closed < LINGER then return end
    local there = TalkZoom(talk.base, GO_BACK, el)
    local a = Ease("test_cameraOverShoulder", tonumber(talk.shoulder) or 0, GO_BACK, el)
    local b, c = Ease(TALK_YAW, 0, GO_BACK, el), Ease(TALK_PITCH, 0, GO_BACK, el)
    if there and ZoomIsBack(el) and a and b and c or talk.closed > GIVE_UP then EndTalk(self) end
end

local function WatchTalk(self)
    local f = _G.DUIQuestFrame
    if not f or self.talkHooked then return end
    self.talkHooked = true
    talker:SetScript("OnUpdate", function(_, el) TalkTick(self, el) end)
    f:HookScript("OnShow", function() StartTalk(self) end)
    f:HookScript("OnHide", function()
        if not talk and self:IsEnabled() and CameraOn(self) then Shoulder(self) end
    end)
end

M.SetTalk = function(self, on)
    self.db.profile.talk = on and true or false
    if not on then EndTalk(self) end
end

M.SetOn = function(self, on)
    self.db.profile.on = on and true or false
    if CameraOn(self) then Apply(); Shoulder(self) else EndTalk(self, true); glider:Hide(); Restore() end
end

M.OnEnable = function(self)
    if CameraOn(self) then Apply(); Shoulder(self)
    elseif ns.db.global.cameraOrig then Restore() end
    WatchTalk(self)
    if not self.ev then
        self.ev = CreateFrame("Frame")
        self.ev:RegisterEvent("PLAYER_ENTERING_WORLD")
        self.ev:RegisterEvent("PLAYER_TARGET_CHANGED")
        self.ev:RegisterEvent("PLAYER_LOGOUT")
        self.ev:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_LOGOUT" then EndTalk(self, true) return end
            if not (self:IsEnabled() and CameraOn(self)) then return end
            if event == "PLAYER_ENTERING_WORLD" then
                EndTalk(self, true)
                Apply()
                WatchTalk(self)
            end
            Shoulder(self)
        end)
    end
end

M.OnDisable = function(self)
    EndTalk(self, true)
    glider:Hide()
    Restore()
end
