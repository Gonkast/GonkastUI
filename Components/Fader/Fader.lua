local _, ns = ...

local M = ns:NewModule("Fader")
M.label = "Explorer Mode"
M.standDowns = {}
M.defaults = { profile = {
    explorer = true,
    hiddenAlpha = 0,
    hold = 0.5,
    lowHealth = 0.9,
    combat = true, target = true, mouseover = true, dungeons = true,
    parts = { bars = true, player = true, pet = true, buffs = true, tracker = false, chat = false },
} }

local API = ns.API

local CONTEXT = {
    GonkastUIActionBarGroup = "bars", GonkastUIPlayerGroup = "player", GonkastUIPlayerAurasGroup = "player",
    GonkastUIAurasGroup = "buffs", GonkastUIPetGroup = "pet", GonkastUITrackerGroup = "tracker",
}
local HOVER = {
    GonkastUIActionBar = "bars", GonkastUIActionBar2 = "bars", GonkastUIPetBar = "bars", GonkastUIPlayerFrame = "player",
    GonkastUIPetFrame = "pet", GonkastUIAurasHot = "buffs", GonkastUITrackerHot = "tracker", GonkGlassFrame = "chat",
}
local SPLIT = { GonkastUITargetAurasGroup = true, GonkastUITotGroup = true, GonkastUITargetCastGroup = true }
local SPLIT_HOVER = { "GonkastUITargetFrame", "GonkastUIToTFrame" }
local FADE_IN, FADE_OUT = 0.2, 0.3
local CHAT_HOLD = 10
local REACH = 14
local BARS = { GonkastUIActionBar = true, GonkastUIActionBar2 = true, GonkastUIPetBar = true }
local TICK = 0.1

local KEEP = {
    GonkastUIMinimapGroup = true, GonkastUIMicroMenuGroup = true, GonkastUIXPWheelGroup = true,
    GonkastUITargetGroup = true, GonkastUICornerTargetGroup = true, GonkastUIBossGroup = true, GonkastUIBossBarGroup = true, GonkastUITargetAurasGroup = true, GonkastUITargetCastGroup = true,
    GonkastUITooltipGroup = true, GonkastUIErrorsGroup = true, GonkastUITargetReserveGroup = true,
}
local function ChatFrames()
    local list = { _G.GonkGlassFrame }
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        if cf then list[#list + 1] = cf end
        local bf = _G["ChatFrame" .. i .. "ButtonFrame"]
        if bf then list[#list + 1] = bf end
    end
    for _, n in ipairs({ "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton",
                         "QuickJoinToastButton", "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton" }) do
        if _G[n] then list[#list + 1] = _G[n] end
    end
    return list
end

local function Safe(v) return API and API.IsSafeNumber and API.IsSafeNumber(v) end

local function LowHealth(limit)
    if InCombatLockdown() then return false end
    local cur, max = UnitHealth("player"), UnitHealthMax("player")
    if not (Safe(cur) and Safe(max)) or max <= 0 then return false end
    return cur / max < limit
end

local function Over(f, reach)
    if not (f and f:IsVisible()) then return false end
    if reach then return f:IsMouseOver(reach, -reach, -reach, reach) end
    return f:IsMouseOver()
end

local function Free() return not (IsMouselooking and IsMouselooking()) end

local function Hovered(parts)
    if not Free() then return false end
    for n, part in pairs(HOVER) do
        if parts[part] and Over(_G[n], BARS[n] and REACH) then return true end
    end
    local layout = ns.Canvas.Layout()
    if parts.player and layout == "split" then
        for _, n in ipairs(SPLIT_HOVER) do
            if Over(_G[n]) then return true end
        end
    end
    if layout == "plates" and (parts.player or parts.buffs) then
        local hud = ns:GetModule("PlateHUD", true)
        if hud and Over(hud.auraHot) then return true end
    end
    return false
end

local function Vehicle()
    return (UnitInVehicle and UnitInVehicle("player")) or (HasOverrideActionBar and HasOverrideActionBar())
        or (IsPossessBarVisible and IsPossessBarVisible()) or false
end

local function InCombat() return InCombatLockdown() or UnitAffectingCombat("player") end

local function InDungeon()
    local _, kind = IsInInstance()
    return kind == "party" or kind == "raid"
end

local function Wanted(self)
    if self.forced ~= nil then return self.forced end
    local p = self.db.profile
    if not p.explorer then return true end
    if p.combat ~= false and InCombat() then return true end
    if p.dungeons and InDungeon() then return true end
    if p.target and UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target") then return true end
    if Vehicle() or GetCursorInfo() then return true end
    if _G.SpellFlyout and _G.SpellFlyout:IsShown() then return true end
    if p.lowHealth > 0 and LowHealth(p.lowHealth) then return true end
    return p.mouseover and Hovered(p.parts) or false
end

local function ChatWanted(self, now)
    if now < (self.chatUntil or 0) then return true end
    local get = (_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow) or _G.ChatEdit_GetActiveWindow
    local ok, box = pcall(get or function() end)
    return ok and box ~= nil
end

local function PlayerModel()
    local uf = ns:GetModule("UnitFrames", true)
    return uf and uf.player and uf.player.model
end

local function Apply(self, a)
    self.alpha = a
    local d = self.dlg or 1
    local parts = self.db.profile.parts
    local root = ns.Canvas.Root()
    local split = ns.Canvas.Layout() == "split"
    for _, g in ipairs({ root:GetChildren() }) do
        local n = g:GetName()
        if n then
            local mine = split and SPLIT[n]
            local ctx = parts[mine and "player" or CONTEXT[n] or ""] and a or 1
            g:SetAlpha(ctx * ((KEEP[n] and not mine) and 1 or d))
        end
    end
    local hud = ns:GetModule("PlateHUD", true)
    for _, set in ipairs(hud and hud.mine and { "buffs", "debuffs" } or {}) do
        local row = hud.mine[set]
        if row then pcall(row.SetAlpha, row, (parts.buffs and not parts.player) and a or 1) end
    end
    local chat = d * (parts.chat and math.max(a, self.chatAlpha or 1) or 1)
    if self.chatTouched or chat < 1 then
        self.chatTouched = chat < 1
        for _, cf in ipairs(ChatFrames()) do cf:SetAlpha(chat) end
    end
    a = (parts.player and a or 1) * d
    local m = PlayerModel()
    if m then
        m:SetAlpha(a)
        if a <= 0.01 then
            if m:IsShown() then m:Hide() end
        elseif not m:IsShown() then
            m:Show()
        end
    end
end

local OPEN_EVENTS = {
    GOSSIP_SHOW = "gossip", GOSSIP_CLOSED = false,
    QUEST_GREETING = "quest", QUEST_DETAIL = "quest", QUEST_PROGRESS = "quest", QUEST_COMPLETE = "quest", QUEST_FINISHED = false,
    MERCHANT_SHOW = "merchant", MERCHANT_CLOSED = false,
    TRAINER_SHOW = "trainer", TRAINER_CLOSED = false,
    TAXIMAP_OPENED = "taxi", TAXIMAP_CLOSED = false,
}
local CLOSES = { GOSSIP_CLOSED = "gossip", QUEST_FINISHED = "quest", MERCHANT_CLOSED = "merchant",
                 TRAINER_CLOSED = "trainer", TAXIMAP_CLOSED = "taxi" }

local DIALOG_FRAMES = { "GossipFrame", "QuestFrame", "MerchantFrame", "ClassTrainerFrame", "TaxiFrame", "FlightMapFrame" }

local function DialogOpen(self)
    if next(self.open) == nil then return false end
    local ok, npc = pcall(UnitExists, "npc")
    if ok and npc == true then return true end
    for _, n in ipairs(DIALOG_FRAMES) do
        local f = _G[n]
        if f and f.IsShown and f:IsShown() then return true end
    end
    wipe(self.open)
    return false
end

M.OnEnable = function(self)
    self.alpha = 1
    self.chatAlpha = 1
    self.dlg = 1
    self.open = {}
    self.lastWanted = GetTime()
    local f = CreateFrame("Frame")
    local acc = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < TICK and not self.moving then return end
        local dt = self.moving and acc or math.min(acc, 1 / 30)
        acc = 0
        local now = GetTime()
        if Wanted(self) then self.lastWanted = now end
        local dTarget = (DialogOpen(self) and not InCombatLockdown()) and 0 or 1
        local dMoving = false
        if self.dlg ~= dTarget then
            local step = dt / (dTarget < self.dlg and FADE_OUT or FADE_IN)
            self.dlg = (self.dlg < dTarget) and math.min(dTarget, self.dlg + step) or math.max(dTarget, self.dlg - step)
            dMoving = self.dlg ~= dTarget
            Apply(self, self.alpha)
        end
        local show = (now - self.lastWanted) < math.max(TICK * 2, self.db.profile.hold)
        local low = self.db.profile.hiddenAlpha or 0
        if self.db.profile.parts.chat then
            local ct = (show or ChatWanted(self, now)) and 1 or low
            if self.chatAlpha ~= ct then
                local step = dt / (ct == 1 and FADE_IN or FADE_OUT)
                self.chatAlpha = (self.chatAlpha < ct) and math.min(ct, self.chatAlpha + step) or math.max(ct, self.chatAlpha - step)
                dMoving = dMoving or self.chatAlpha ~= ct
                Apply(self, self.alpha)
            end
        end
        local target = show and 1 or low
        local a = self.alpha
        if a ~= target then
            local step = dt / (show and FADE_IN or FADE_OUT) * math.max(0.1, 1 - low)
            a = (a < target) and math.min(target, a + step) or math.max(target, a - step)
            self.moving = (a ~= target) or dMoving
            Apply(self, a)
        else
            self.moving = dMoving
        end
    end)
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_TARGET_CHANGED")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    for e in pairs(OPEN_EVENTS) do pcall(f.RegisterEvent, f, e) end
    pcall(f.RegisterEvent, f, "PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
    pcall(f.RegisterEvent, f, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
    for _, e in ipairs({ "WHISPER", "BN_WHISPER", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "INSTANCE_CHAT",
                         "INSTANCE_CHAT_LEADER", "GUILD", "OFFICER" }) do
        pcall(f.RegisterEvent, f, "CHAT_MSG_" .. e)
    end
    f:SetScript("OnEvent", function(_, event, arg)
        if event:find("^CHAT_MSG_") then self.chatUntil = GetTime() + CHAT_HOLD return end
        if event == "PLAYER_ENTERING_WORLD" then wipe(self.open) return end
        if event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then self.open["pim" .. tostring(arg)] = true return end
        if event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then self.open["pim" .. tostring(arg)] = nil return end
        local kind = OPEN_EVENTS[event]
        if kind then self.open[kind] = true return end
        if CLOSES[event] then self.open[CLOSES[event]] = nil return end
        if Wanted(self) then
            self.lastWanted = GetTime()
            Apply(self, 1)
        end
    end)
end

M.SetForced = function(self, v) self.forced = v end

M.Reapply = function(self)
    if self.alpha then Apply(self, self.alpha) end
end

M.SetExplorer = function(self, on)
    self.db.profile.explorer = on
    if on and self.db.profile.enabled == false then
        self.db.profile.enabled = true
        return true
    end
    self:Reapply()
end

M.IsExplorer = function(self)
    return self.db.profile.enabled ~= false and self.db.profile.explorer
end
