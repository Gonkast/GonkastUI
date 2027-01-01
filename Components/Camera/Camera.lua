local _, ns = ...
local API = ns.API

local M = ns:NewModule("Camera")
M.label = "Dynamic camera"
M.standDowns = { "DynamicCam" }
M.defaults = { profile = { on = true, talk = true } }

local GetCVar = (C_CVar and C_CVar.GetCVar) or GetCVar
local SetCVar = (C_CVar and C_CVar.SetCVar) or SetCVar

local PAD_CVARS = { CameraKeepCharacterCentered = "1", CameraReduceUnexpectedMovement = "0" }
local function PadUI()
    local on = _G.InputUtil and _G.InputUtil.IsGamepadUIEnabled
    return C_CVar and C_CVar.SetTempCVar and on and API.SafeBool(on) or false
end
local function Held(name) return PAD_CVARS[name] ~= nil and PadUI() end
local function Put(name, val)
    if Held(name) then pcall(C_CVar.SetTempCVar, name, tostring(val)) else SetCVar(name, val) end
end

local CVARS = {
    { "CameraKeepCharacterCentered", "0" },
    { "test_cameraDynamicPitch", "1" },
    { "test_cameraDynamicPitchBaseFovPad", "0.99" },
    { "test_cameraDynamicPitchBaseFovPadDownScale", "1" },
    { "test_cameraDynamicPitchBaseFovPadFlying", "1" },
    { "test_cameraDynamicPitchSmartPivotCutoffDist", "39" },
    { "cameraDistanceMaxZoomFactor", "2.6" },
    { "cameraZoomSpeed", "50" },
}

local ON_PLATES = {
    test_cameraDynamicPitchBaseFovPad = "0.7",
    test_cameraDynamicPitchBaseFovPadDownScale = "0",
}

local PLATE_CVARS = {
    { "test_cameraTargetFocusEnemyEnable", "1" },
    { "test_cameraTargetFocusEnemyStrengthYaw", "0.25" },
    { "test_cameraTargetFocusEnemyStrengthPitch", "0" },
}
local function Plates() return ns.Canvas.Drawn() == "plates" end
local filming = false
local function Framed() return filming or Plates() end
local framer = { IsShown = function() return false end, Hide = function() end }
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
        if Framed() then val = ON_PLATES[name] or val end
        if Shared(name) or ON_PLATES[name] and framer:IsShown() then return end
        if Held(name) then return Put(name, val) end
        local cur = GetCVar(name)
        if cur ~= nil then
            if g.cameraOrig[name] == nil then g.cameraOrig[name] = cur end
            if cur ~= val then SetCVar(name, val) end
        end
    end
    for _, e in ipairs(CVARS) do Set(e) end
    local side = "test_cameraOverShoulder"
    if g.cameraOrig[side] == nil and not Shared(side) then g.cameraOrig[side] = GetCVar(side) end
    for _, e in ipairs(PLATE_CVARS) do
        local old = not Shared(e[1]) and g.cameraOrig[e[1]] or nil
        if Plates() then Set(e)
        elseif old ~= nil then SetCVar(e[1], old); g.cameraOrig[e[1]] = nil end
    end
end

local ZOOM = "cameraDistanceMaxZoomFactor"
local function Restore(leaving)
    local g = ns.db.global
    local orig = g.cameraOrig
    if not orig then return end
    Silence()
    local kept
    for name, val in pairs(orig) do
        if Shared(name) or leaving and name == ZOOM then
            kept = kept or {}
            kept[name] = val
        elseif GetCVar(name) ~= nil then SetCVar(name, val) end
    end
    for name, val in pairs(PAD_CVARS) do
        if PadUI() and not Shared(name) then Put(name, val) end
    end
    g.cameraOrig = kept
end

local SHOULDER, GLIDE, FRAME_MAX = 0.45, 0.35, 0.05
local SHOULDER_CORNERS, SHOULDER_PLATES = 1.0, 1.2
local TARGET_GAIN, TARGET_LOSS, TARGET_LOSS_COMBAT = 0.1, 0.35, 1

local function Corners() return ns.Canvas.Drawn() == "corners" end
local function CameraOn(self) return self.db.profile.on or Corners() or Plates() end
local glider = CreateFrame("Frame")
glider:Hide()

local talk
local function Talking()
    local f = _G.DUIQuestFrame
    return talk ~= nil or f and f:IsShown() or false
end

local function Resting(self)
    if Framed() then return SHOULDER_PLATES end
    if Corners() then return SHOULDER_CORNERS end
    if self.db.profile.on and ns.Canvas.Drawn() == "split" and not UnitExists("target") then return SHOULDER end
    return 0
end

M.Pose = function(self)
    local steady = self:IsEnabled() and CameraOn(self) and not Shared("test_cameraOverShoulder")
    local shoulder = steady and Resting(self) or tonumber(GetCVar("test_cameraOverShoulder")) or 0
    return shoulder, talk and not talk.yours and talk.base or GetCameraZoom()
end

local function Patience()
    if UnitExists("target") then return TARGET_GAIN end
    return UnitAffectingCombat("player") and TARGET_LOSS_COMBAT or TARGET_LOSS
end

local function Posing() return _G.Narci ~= nil and _G.Narci.isActive == true end

local function Shoulder(self, now)
    if framer.side or Shared("test_cameraOverShoulder") or Talking() or Posing() then return end
    local want = Resting(self)
    local cur = tonumber(GetCVar("test_cameraOverShoulder")) or 0
    local moving = glider:IsShown()
    if now then
        glider:Hide()
        if math.abs(cur - want) > 0.001 then
            Silence()
            SetCVar("test_cameraOverShoulder", string.format("%.3f", want))
        end
        return
    end
    if moving and glider.want == want or not moving and math.abs(cur - want) < 0.01 then return end
    local from, push, t = moving and glider.at or cur, moving and glider.speed * GLIDE or 0, 0
    glider.want, glider.at, glider.speed = want, from, push / GLIDE
    Silence()
    glider:SetScript("OnUpdate", function(f, el)
        if Posing() then f:Hide() return end
        t = math.min(1, t + math.min(el, FRAME_MAX) / GLIDE)
        local k, rest = t * t * (3 - 2 * t), 1 - t
        f.at = from + (want - from) * k + push * t * rest * rest
        f.speed = ((want - from) * 6 * t * rest + push * rest * (1 - 3 * t)) / GLIDE
        f.stamp = GetTime()
        SetCVar("test_cameraOverShoulder", string.format("%.3f", f.at))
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
local SETTLE, SETTLE_MAX = 0.8, 0.6
local PAGE_NEAR = 0.75
local SCENES = {
    { "DUIQuestFrame", "npc" }, { "GossipFrame", "npc" }, { "QuestFrame", "npc" },
    { "DUIBookFrame", "page" }, { "ItemTextFrame", "page" },
}
local talker = CreateFrame("Frame")
talker:Hide()

M.Moving = function() return glider:IsShown() or talker:IsShown() end

local pushing
local function Push(by)
    pushing = true
    if by < 0 then CameraZoomIn(-by) else CameraZoomOut(by) end
    pushing = nil
end

local function WatchWheel(self)
    if self.wheel then return end
    self.wheel = true
    local function Yours() if talk and not pushing then talk.yours = true end end
    hooksecurefunc("CameraZoomIn", Yours)
    hooksecurefunc("CameraZoomOut", Yours)
end

local function Scene()
    if IsMounted() then return end
    for _, s in ipairs(SCENES) do
        local f = _G[s[1]]
        if f and f:IsVisible() and not (s[2] == "page" and UnitAffectingCombat("player")) then return f, s[2] end
    end
end

local function Side(f)
    local w = GetScreenWidth() * UIParent:GetEffectiveScale()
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
    local live = GetCameraZoom()
    if live and live < to - 0.3 then
        talk.zoom, talk.speed.zoom = to, 0
        return true
    end
    local step = Damp("zoom", talk.zoom, to, time, el) - talk.zoom
    if live and step < 0 then step = math.max(step, math.min(0, (to - live) * 0.5)) end
    talk.zoom = talk.zoom + step
    Push(step)
    return false
end

local function ZoomBack(el)
    if talk.home or talk.yours then return true end
    local live = GetCameraZoom()
    if not live then return true end
    if not talk.from then talk.from, talk.sent, talk.calm, talk.speed.zoom = live, 0, 0, 0 end
    local gap = talk.base - live
    if math.abs(gap) < 0.01 then talk.home = true return true end
    local asked = talk.last or 0
    if talk.live and math.abs(asked) > 0.005 and math.abs(live - talk.live) < math.abs(asked) * 0.1 then
        talk.calm = talk.calm + el
        if talk.calm >= CALM then
            Push(talk.base - talk.from - talk.sent)
            talk.home = true
            return true
        end
    else
        talk.calm = 0
    end
    talk.live = live
    local step = Damp("zoom", live, talk.base, GO_BACK, el) - live
    if step * gap < 0 then step = 0 elseif math.abs(step) > math.abs(gap) then step = gap end
    talk.sent, talk.last = talk.sent + step, step
    Push(step)
    return false
end

local function EndTalk(self, now)
    local t = talk
    if not t then return end
    talk = nil
    talker:Hide()
    for name, val in pairs(t.cvars) do Put(name, val) end
    if Shared("test_cameraOverShoulder") then SetCVar("test_cameraOverShoulder", t.shoulder)
    elseif now then Shoulder(self, true) end
    if now and not t.yours then Push(t.base - GetCameraZoom()) end
    if not now then Shoulder(self) end
end

local function StartTalk(self)
    if not (self:IsEnabled() and CameraOn(self) and self.db.profile.talk) then return end
    local f = Scene()
    if not f then return end
    local db = _G.DialogueUI_DB
    if f == _G.DUIQuestFrame and type(db) == "table" and db.CameraMovement ~= 0 then return end
    if talk then talk.closed = nil return end
    local zoom = GetCameraZoom()
    if not zoom or zoom < 1 then return end
    Silence()
    talk = { cvars = {}, at = {}, speed = {}, base = zoom, zoom = zoom, shoulder = GetCVar("test_cameraOverShoulder") or "0" }
    for name, val in pairs(TALK_CVARS) do
        local cur = GetCVar(name)
        if cur ~= nil then talk.cvars[name] = cur; Put(name, val) end
    end
    for _, name in ipairs({ TALK_YAW, TALK_PITCH }) do
        local cur = GetCVar(name)
        if cur ~= nil then talk.cvars[name] = cur; SetCVar(name, "0") end
    end
    talker:Show()
end

local function Settled(el)
    if talk.ready then return true end
    local live = GetCameraZoom()
    talk.wait = (talk.wait or 0) + el
    if live and talk.prev and math.abs(live - talk.prev) < SETTLE * el or talk.wait >= SETTLE_MAX then
        talk.ready = true
        if live and live >= 1 then talk.base, talk.zoom = live, live end
        return true
    end
    talk.prev = live
    return false
end

local function TakeOver()
    if not glider:IsShown() then return end
    talk.speed.test_cameraOverShoulder = glider.speed
    glider:Hide()
    return glider.stamp == GetTime()
end

local function TalkTick(self, el)
    el = math.min(el, FRAME_MAX)
    local f, kind = Scene()
    if f then
        if not Settled(el) or TakeOver() then return end
        if talk.from then talk.zoom, talk.speed.zoom = GetCameraZoom() or talk.zoom, 0 end
        talk.closed, talk.live, talk.from, talk.sent, talk.last, talk.home = nil, nil, nil, nil, nil, nil
        local zoom = math.min(talk.base, TALK_ZOOM)
        if kind == "page" then zoom = math.max(zoom, talk.base * PAGE_NEAR) end
        if not talk.yours then TalkZoom(zoom, GO_IN, el) end
        Ease("test_cameraOverShoulder", Side(f) * REACH * zoom, GO_IN, el)
        Ease(TALK_YAW, kind == "npc" and YAW or 0, GO_IN, el)
        Ease(TALK_PITCH, kind == "npc" and PITCH or 0, GO_IN, el)
        return
    end
    talk.closed = (talk.closed or 0) + el
    if talk.closed < LINGER or TakeOver() then return end
    if not Shared("test_cameraOverShoulder") then talk.shoulder = Resting(self) end
    local there = ZoomBack(el)
    local a = Ease("test_cameraOverShoulder", tonumber(talk.shoulder) or 0, GO_BACK, el)
    local b, c = Ease(TALK_YAW, 0, GO_BACK, el), Ease(TALK_PITCH, 0, GO_BACK, el)
    if there and a and b and c or talk.closed > GIVE_UP then EndTalk(self) end
end

local FAREWELL, PATIENCE, RECENT = 0.1, 0.4, 0.3
local NEXT_PAGE = { GOSSIP_SHOW = true, QUEST_GREETING = true, QUEST_DETAIL = true, QUEST_PROGRESS = true, QUEST_COMPLETE = true }
local MENU = { HandleGossip = true, HandleQuestGreeting = true }
local closer = CreateFrame("Frame")
closer:Hide()

local function StillTalking()
    local is, kind = C_PlayerInteractionManager and C_PlayerInteractionManager.IsInteractingWithNpcOfType, Enum.PlayerInteractionType
    if not (is and kind) then return true end
    return API.SafeBool(is, kind.Gossip) or API.SafeBool(is, kind.QuestGiver)
end

local function Lag()
    local ok, _, _, _, world = pcall(GetNetStats)
    return ok and API.IsSafeNumber(world) and math.min(world / 1000, 0.5) or 0.1
end

local function CloseTick(_, el)
    local f = _G.DUIQuestFrame
    closer.t = closer.t + el
    if not f:IsShown() then closer:Hide() return end
    local more = API.IsSafeNumber(f.numAvailableQuests) and f.numAvailableQuests > 1
    if closer.t < (more and PATIENCE or FAREWELL) + Lag() then return end
    if StillTalking() and (MENU[f.handler] or closer.t < PATIENCE + 2 * Lag()) then
        if closer.t > 3 then closer:Hide() end
        return
    end
    closer:Hide()
    pcall(f.HideUI, f)
end

local function WatchClose(self)
    for name in pairs(NEXT_PAGE) do pcall(closer.RegisterEvent, closer, name) end
    closer:RegisterEvent("QUEST_FINISHED")
    closer:SetScript("OnUpdate", CloseTick)
    closer:SetScript("OnEvent", function(_, event)
        if NEXT_PAGE[event] then
            closer.page = GetTime()
            closer:Hide()
            return
        end
        if not (self:IsEnabled() and self.db.profile.talk and _G.DUIQuestFrame:IsShown()) then return end
        if closer.page and GetTime() - closer.page < RECENT then return end
        closer.t = 0
        closer:Show()
    end)
end

local function WatchTalk(self)
    self.watched = self.watched or {}
    WatchWheel(self)
    talker:SetScript("OnUpdate", function(_, el) TalkTick(self, el) end)
    for _, s in ipairs(SCENES) do
        local name = s[1]
        local f = _G[name]
        if f and not self.watched[name] then
            self.watched[name] = true
            if name == "DUIQuestFrame" then WatchClose(self) end
            f:HookScript("OnShow", function() StartTalk(self) end)
            f:HookScript("OnHide", function()
                if not talk and self:IsEnabled() and CameraOn(self) then Shoulder(self) end
            end)
        end
    end
end

local POSE_CHECK, POSE_OVER = 0.25, 1.3
local function WatchPose(self)
    local stage = _G.Narci and _G.Narci_Vignette
    if not stage or self.posed then return end
    self.posed = true
    local waiting
    local function Wait()
        if Posing() then C_Timer.After(POSE_CHECK, Wait) return end
        C_Timer.After(POSE_OVER, function()
            if Posing() then Wait() return end
            waiting = nil
            if self:IsEnabled() and CameraOn(self) and not talk then
                Apply()
                Shoulder(self)
            end
        end)
    end
    local function Start()
        if waiting then return end
        waiting = true
        Wait()
    end
    stage:HookScript("OnShow", Start)
    Start()
end

local function KeepPose(self)
    local db = _G.NarcissusDB
    if self.eased or type(db) ~= "table" or db.CameraSafeMode ~= true or not self:Running() then return end
    self.eased = true
    db.CameraSafeMode = false
    self.EndPose = function()
        self.EndPose = nil
        db.CameraSafeMode = true
    end
end

local WATCH = 0.5
local WATCHED = { "test_cameraDynamicPitch", "test_cameraDynamicPitchBaseFovPad", "test_cameraDynamicPitchBaseFovPadDownScale" }
local function Moved(self)
    if math.abs((tonumber(GetCVar("test_cameraOverShoulder")) or 0) - Resting(self)) > 0.01 then return true end
    for _, name in ipairs(WATCHED) do
        local want, cur = self:Normal(name), tonumber(GetCVar(name))
        if want and cur and math.abs(cur - want) > 0.001 then return true end
    end
    return false
end

local function Guard(self)
    if self.guard then return end
    local wait, off = 0, 0
    self.guard = CreateFrame("Frame")
    self.guard:SetScript("OnUpdate", function(_, el)
        wait = wait + el
        if wait < WATCH then return end
        wait = 0
        if not self:Running() or talk or framer:IsShown() or glider:IsShown() or Talking() or Posing()
            or Shared("test_cameraOverShoulder") or not Moved(self) then off = 0 return end
        off = off + 1
        if off < 2 then return end
        off = 0
        Apply()
        Shoulder(self)
    end)
end

M.Running = function(self) return self:IsEnabled() and CameraOn(self) or false end

M.Normal = function(self, name)
    if not self:Running() or Shared(name) then return end
    if name == "test_cameraOverShoulder" then return Resting(self) end
    for _, e in ipairs(CVARS) do
        if e[1] == name then return tonumber(Framed() and ON_PLATES[name] or e[2]) end
    end
end

local FRAME_TIME = 1.2
local SIDE = "test_cameraOverShoulder"
local function Frame(self)
    if not framer.Show then
        framer = CreateFrame("Frame")
        framer:Hide()
    end
    local from, t = {}, 0
    for name in pairs(ON_PLATES) do from[name] = tonumber(GetCVar(name)) end
    from[SIDE] = tonumber(GetCVar(SIDE))
    framer.side = not (talk or Talking() or Posing())
    if framer.side then glider:Hide() end
    Silence()
    framer:SetScript("OnUpdate", function(f, el)
        if not self:Running() or Shared(SIDE) then f.side = nil f:Hide() return end
        if talk or Talking() or Posing() then f.side = nil end
        t = math.min(1, t + math.min(el, FRAME_MAX) / FRAME_TIME)
        local k = t * t * (3 - 2 * t)
        for name, was in pairs(from) do
            local want = self:Normal(name)
            if want and (name ~= SIDE or f.side) then SetCVar(name, string.format("%.3f", was + (want - was) * k)) end
        end
        if t < 1 then return end
        local side = f.side
        f.side = nil
        f:Hide()
        if not side then Shoulder(self) end
    end)
    framer:Show()
end

M.SetFilming = function(self, on)
    on = on and true or false
    if on == filming then return end
    filming = on
    if self:Running() and not Plates() and not Shared(SIDE) then Frame(self) end
end

M.SetTalk = function(self, on)
    self.db.profile.talk = on and true or false
    if not on then EndTalk(self) end
end

M.SetOn = function(self, on)
    self.db.profile.on = on and true or false
    if CameraOn(self) then Apply(); Shoulder(self) else EndTalk(self, true); glider:Hide(); framer.side = nil; framer:Hide(); Restore() end
end

M.OnEnable = function(self)
    if CameraOn(self) then Apply(); Shoulder(self)
    elseif ns.db.global.cameraOrig then Restore() end
    WatchTalk(self)
    KeepPose(self)
    Guard(self)
    if ns.Pad and not self.padded then
        self.padded = true
        ns.Pad.OnChange(function()
            if talk or not (self:IsEnabled() and CameraOn(self)) then return end
            Apply()
            Shoulder(self)
        end)
    end
    if not self.ev then
        self.ev = CreateFrame("Frame")
        self.ev:RegisterEvent("PLAYER_ENTERING_WORLD")
        self.ev:RegisterEvent("PLAYER_TARGET_CHANGED")
        self.ev:RegisterEvent("PLAYER_LOGOUT")
        self.ev:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_LOGOUT" then
                if self.EndPose then self.EndPose() end
                EndTalk(self, true)
                return
            end
            if event == "PLAYER_ENTERING_WORLD" and self.EndPose then C_Timer.After(0, function() if self.EndPose then self.EndPose() end end) end
            if not (self:IsEnabled() and CameraOn(self)) then return end
            if event == "PLAYER_ENTERING_WORLD" then
                EndTalk(self, true)
                Apply()
                WatchTalk(self)
                Shoulder(self, true)
                WatchPose(self)
                return
            end
            local ask = (self.targetAsk or 0) + 1
            self.targetAsk = ask
            C_Timer.After(Patience(), function()
                if self.targetAsk == ask and self:IsEnabled() and CameraOn(self) then Shoulder(self) end
            end)
        end)
    end
end

M.GiveBack = function(self, leaving)
    EndTalk(self, true)
    glider:Hide()
    framer.side = nil
    framer:Hide()
    Restore(leaving)
end

M.OnDisable = function(self)
    EndTalk(self, true)
    glider:Hide()
    framer.side = nil
    framer:Hide()
    Restore()
end
