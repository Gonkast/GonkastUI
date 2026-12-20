local _, ns = ...

local M = ns:NewModule("Camera")
M.label = "Dynamic camera"
M.standDowns = { "DynamicCam" }
M.defaults = { profile = { on = true } }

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
        local old = g.cameraOrig[e[1]]
        if Plates() then Set(e)
        elseif old ~= nil then SetCVar(e[1], old); g.cameraOrig[e[1]] = nil end
    end
end

local function Restore()
    local g = ns.db.global
    local orig = g.cameraOrig
    if not orig then return end
    Silence()
    for name, val in pairs(orig) do
        if GetCVar(name) ~= nil then SetCVar(name, val) end
    end
    g.cameraOrig = nil
end

local SHOULDER, GLIDE = 0.45, 0.45
local SHOULDER_CORNERS, SHOULDER_PLATES = 1.0, 1.2

local function Corners() return ns.Canvas.Layout() == "corners" end
local function CameraOn(self) return self.db.profile.on or Corners() or Plates() end
local glider = CreateFrame("Frame")
glider:Hide()

local function Shoulder(self)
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

M.SetOn = function(self, on)
    self.db.profile.on = on and true or false
    if CameraOn(self) then Apply(); Shoulder(self) else glider:Hide(); Restore() end
end

M.OnEnable = function(self)
    if CameraOn(self) then Apply(); Shoulder(self)
    elseif ns.db.global.cameraOrig then Restore() end
    if not self.ev then
        self.ev = CreateFrame("Frame")
        self.ev:RegisterEvent("PLAYER_ENTERING_WORLD")
        self.ev:RegisterEvent("PLAYER_TARGET_CHANGED")
        self.ev:SetScript("OnEvent", function(_, event)
            if not (self:IsEnabled() and CameraOn(self)) then return end
            if event == "PLAYER_ENTERING_WORLD" then Apply() end
            Shoulder(self)
        end)
    end
end

M.OnDisable = function(self)
    glider:Hide()
    Restore()
end
