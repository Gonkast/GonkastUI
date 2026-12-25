local _, ns = ...

local M = ns:NewModule("Fader")
M.label = "Explorer Mode"
M.standDowns = {}
M.defaults = { profile = {
    explorer = true,
    hiddenAlpha = 0,
    hold = 0.5,
    lowHealth = 0.9,
    combat = true, target = true, friendly = true, mouseover = true, dungeons = true, casting = true, power = true, flying = true,
    parts = { bars = true, player = true, pet = true, buffs = true, feet = true, birdy = true, tracker = false, chat = false, minimap = false, micro = false },
} }

local API = ns.API

local CONTEXT = {
    GonkastUIActionBarGroup = "bars", GonkastUIPlayerGroup = "player", GonkastUIPlayerAurasGroup = "player",
    GonkastUIAurasGroup = "buffs", GonkastUIPetGroup = "pet", GonkastUITrackerGroup = "tracker",
}
local HOVER = {
    GonkastUIActionBar = "bars", GonkastUIActionBar2 = "bars", GonkastUIPetBar = "bars", GonkastUIStanceBar = "bars", GonkastUIPlayerFrame = "player",
    GonkastUIPetFrame = "pet", GonkastUIAurasHot = "buffs", GonkastUITrackerHot = "tracker", GonkGlassFrame = "chat",
}
local SPLIT = { GonkastUITargetAurasGroup = true, GonkastUITotGroup = true, GonkastUITargetCastGroup = true }
local SPLIT_HOVER = { "GonkastUITargetFrame", "GonkastUIToTFrame" }
local FADE_IN, FADE_OUT = 0.2, 0.3
local CHAT_HOLD = 10
local REACH = 14
local UNITS = {
    GonkastUIPlayerGroup = true, GonkastUIPlayerAurasGroup = true, GonkastUIPlayerCastGroup = true, GonkastUIPetGroup = true,
    GonkastUITargetGroup = true, GonkastUICornerTargetGroup = true, GonkastUITargetAurasGroup = true,
    GonkastUITargetCastGroup = true, GonkastUITargetReserveGroup = true, GonkastUITotGroup = true,
}
local BARS = { GonkastUIActionBar = true, GonkastUIActionBar2 = true, GonkastUIPetBar = true, GonkastUIStanceBar = true }
local TICK = 0.1

local MAP = { GonkastUIMinimapGroup = "minimap", GonkastUIMicroMenuGroup = "micro", GonkastUIXPWheelGroup = "minimap" }
local MAP_REACH = 20
local CAST_HOLD = 1
local REST_EMPTY = { [1] = true, [6] = true, [8] = true, [11] = true, [13] = true, [17] = true, [18] = true }
local CAST_ON = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true, UNIT_SPELLCAST_EMPOWER_START = true }
local CAST_OFF = { UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_STOP = true, UNIT_SPELLCAST_EMPOWER_STOP = true,
                   UNIT_SPELLCAST_INTERRUPTED = true, UNIT_SPELLCAST_FAILED = true }

local KEEP = {
    GonkastUIMinimapGroup = true, GonkastUIMicroMenuGroup = true, GonkastUIXPWheelGroup = true,
    GonkastUITargetGroup = true, GonkastUICornerTargetGroup = true, GonkastUIBossGroup = true, GonkastUIBossBarGroup = true, GonkastUITargetAurasGroup = true, GonkastUITargetCastGroup = true,
    GonkastUITooltipGroup = true, GonkastUIErrorsGroup = true, GonkastUITargetReserveGroup = true,
    GonkastUILootGroup = true, GonkastUILootFeedGroup = true, GonkastUILootRollsGroup = true,
    GonkastUIDialogueGroup = true, GonkastUIBirdyDialogueGroup = true,
}
local LOOTING = {
    GonkastUITooltipGroup = true, GonkastUIErrorsGroup = true, GonkastUILootGroup = true, GonkastUILootFeedGroup = true, GonkastUILootRollsGroup = true,
    GonkastUIDialogueGroup = true, GonkastUIBirdyDialogueGroup = true,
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
    if parts.player and parts.birdy ~= false and Over(_G.BirdyPerch) then return true end
    local layout = ns.Canvas.Layout()
    if parts.player and layout == "split" then
        for _, n in ipairs(SPLIT_HOVER) do
            if Over(_G[n]) then return true end
        end
    end
    if parts.minimap and Over(_G.GonkastUIMinimapHot or _G.Minimap, MAP_REACH) then return true end
    if parts.micro then
        local micro = ns:GetModule("MicroMenu", true)
        for _, b in ipairs(micro and micro.buttons or {}) do
            if Over(b) then return true end
        end
    end
    return false
end

local function Vehicle()
    return (UnitInVehicle and UnitInVehicle("player")) or (HasOverrideActionBar and HasOverrideActionBar())
        or (IsPossessBarVisible and IsPossessBarVisible()) or false
end

local function InCombat() return InCombatLockdown() or UnitAffectingCombat("player") end

local function PowerAway()
    if InCombatLockdown() then return false end
    local ok, kind = pcall(UnitPowerType, "player")
    if not (ok and Safe(kind)) then return false end
    local cur, max = UnitPower("player", kind), UnitPowerMax("player", kind)
    if not (Safe(cur) and Safe(max)) or max <= 0 then return false end
    if REST_EMPTY[kind] then return cur > 0 end
    return cur < max
end

local function Flying() return IsFlying and IsFlying() or false end

local function InDungeon()
    local _, kind = IsInInstance()
    return kind == "party" or kind == "raid"
end

local function Wanted(self)
    if self.forced ~= nil then return self.forced end
    local p = self.db.profile
    if not p.explorer then return true end
    if self.peek then return true end
    if p.combat ~= false and InCombat() then return true end
    if not (p.flying ~= false and Flying()) then
        if p.dungeons and InDungeon() then return true end
        if p.friendly ~= false and ns.Canvas.Layout() == "split" and UnitExists("target") then return true end
        if p.target and UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target") then return true end
    end
    if Vehicle() or self.dragging or GetCursorInfo() then return true end
    if _G.SpellFlyout and _G.SpellFlyout:IsShown() then return true end
    if p.casting ~= false and (self.casting or GetTime() - (self.castPulse or 0) < CAST_HOLD) then return true end
    if p.power ~= false and PowerAway() then return true end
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

local function PetModel()
    local hud = ns:GetModule("PlateHUD", true)
    return hud and hud.pet and hud.pet.model
end

local function RightHalf(f)
    if not (f and f:IsShown()) then return false end
    local l, r = f:GetLeft(), f:GetRight()
    if not (Safe(l) and Safe(r)) then return false end
    local w = GetScreenWidth() * UIParent:GetEffectiveScale()
    return (l + r) / 2 * f:GetEffectiveScale() > w / 2
end

local dimmedTips = {}
local function FadeTips(a)
    local pool = _G.HelpTip and _G.HelpTip.framePool
    if a < 1 and pool and pool.EnumerateActive then
        for tip in pool:EnumerateActive() do
            if dimmedTips[tip] or RightHalf(tip) then dimmedTips[tip] = true end
        end
    end
    for tip in pairs(dimmedTips) do tip:SetAlpha(a) end
    if a >= 1 then wipe(dimmedTips) end
end

local mapHidden
local function ShowMap(on)
    local map = _G.Minimap
    if not map or on == not mapHidden or (InCombatLockdown() and map:IsProtected()) then return end
    if on then
        mapHidden = nil
        map:Show()
    elseif map:IsShown() then
        mapHidden = true
        map:Hide()
    end
end

local BIRD_LEVEL = 100
local function Lower(f, level)
    f:SetFrameStrata("LOW")
    f:SetFrameLevel(level)
end

local bird
local function FindBird()
    local perch = _G.BirdyPerch
    if bird ~= nil or not perch then return bird end
    bird = false
    for _, f in ipairs({ perch:GetChildren() }) do
        if f:GetObjectType() == "PlayerModel" then bird = { perch = perch, model = f } break end
    end
    if not bird then return bird end
    Lower(perch, BIRD_LEVEL)
    for _, f in ipairs({ UIParent:GetChildren() }) do
        if not (f.IsForbidden and f:IsForbidden()) and f:GetObjectType() == "Button" and not f:GetName() then
            local ok, _, to = pcall(f.GetPoint, f, 1)
            if ok and to == perch then
                bird.icon = f
                Lower(f, BIRD_LEVEL + 10)
                f:HookScript("OnShow", function() if bird.away then f:Hide() end end)
                break
            end
        end
    end
    return bird
end

M.BirdIcon = function()
    local b = FindBird()
    if b then return b.icon, b.away end
end

local BIRD_BUSY = { "BirdySkyGuardEsc", "BirdyOnboarding" }
local function BirdBusy()
    for _, n in ipairs(BIRD_BUSY) do
        local f = _G[n]
        if f and f:IsShown() then return true end
    end
    return false
end

local function FadeBird(a)
    local b = FindBird()
    if not b then return end
    local away = a <= 0.01
    b.model:SetAlpha(a)
    if b.icon then b.icon:SetAlpha(a) end
    if away == (b.away or false) then return end
    b.away = away
    b.perch:EnableMouse(not away)
    b.model:SetShown(not away)
    if away then
        if b.icon then b.icon:Hide() end
    elseif b.perch:IsShown() then
        local wake = b.perch:GetScript("OnShow")
        if wake then pcall(wake, b.perch) end
    end
end

local function Apply(self, a)
    self.alpha = a
    local clear = 1 - (self.loot or 0)
    local d = (self.dlg or 1) * clear
    local u = 1 - (self.radial or 0)
    local parts = self.db.profile.parts
    local root = ns.Canvas.Root()
    local split = ns.Canvas.Layout() == "split"
    for _, g in ipairs({ root:GetChildren() }) do
        local n = g:GetName()
        if n then
            local mine = split and SPLIT[n]
            local ctx = parts[mine and "player" or CONTEXT[n] or ""] and a or 1
            if MAP[n] then ctx = (parts[MAP[n]] and a or 1) * (self.corner or 1) end
            if (KEEP[n] and not mine) and not LOOTING[n] then ctx = ctx * clear end
            if n == "GonkastUIMinimapGroup" then ShowMap(ctx > 0.01) end
            g:SetAlpha(ctx * ((KEEP[n] and not mine) and 1 or d) * (UNITS[n] and u or 1))
        end
    end
    local hud = ns:GetModule("PlateHUD", true)
    for _, set in ipairs(hud and hud.mine and { "buffs", "debuffs" } or {}) do
        local row = hud.mine[set]
        if row then
            local fa = parts.feet ~= false and math.max(a, self.feetAlpha or 1) or 1
            if fa >= 1 and a >= 1 and d >= 1 and u >= 1 then
                if row.SetIgnoreParentAlpha then pcall(row.SetIgnoreParentAlpha, row, false) end
                pcall(row.SetAlpha, row, 1)
            else
                if row.SetIgnoreParentAlpha then pcall(row.SetIgnoreParentAlpha, row, true) end
                pcall(row.SetAlpha, row, fa * d * u)
            end
        end
    end
    local chat = d * (parts.chat and math.max(a, self.chatAlpha or 1) or 1)
    if self.chatTouched or chat < 1 then
        self.chatTouched = chat < 1
        for _, cf in ipairs(ChatFrames()) do cf:SetAlpha(chat) end
    end
    a = (parts.player and a or 1) * d * u
    FadeBird((self.birdBusy or parts.birdy == false) and 1 or a)
    local m = PlayerModel()
    if m then
        m:SetAlpha(a)
        if a <= 0.01 then
            if m:IsShown() then m:Hide() end
        elseif not m:IsShown() then
            m:Show()
        end
    end
    local pm = PetModel()
    if pm then
        pm:SetAlpha(a)
        pm.__gonkFaded = a <= 0.01 or nil
        if pm.__gonkFaded then
            if pm:IsShown() then pm:Hide() end
        elseif not pm:IsShown() and not pm.__gonkFlat and UnitExists("pet") then
            pm:Show()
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

local PAGES = { "DUIBookFrame", "ItemTextFrame" }
local function Reading()
    for _, n in ipairs(PAGES) do
        local f = _G[n]
        if f and f.IsVisible and f:IsVisible() then return true end
    end
    return false
end

local function DialogOpen(self)
    if self.dragging then return false end
    if Reading() then return true end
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
    self.corner = 1
    self.open = {}
    self.lastWanted = GetTime()
    FindBird()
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
        local dMoving, dirty = false, false
        if _G.BirdyPerch then
            local busy = BirdBusy()
            if busy ~= (self.birdBusy or false) then self.birdBusy, dirty = busy, true end
        end
        if self.dlg ~= dTarget then
            local step = dt / (dTarget < self.dlg and FADE_OUT or FADE_IN)
            self.dlg = (self.dlg < dTarget) and math.min(dTarget, self.dlg + step) or math.max(dTarget, self.dlg - step)
            dMoving = self.dlg ~= dTarget
            dirty = true
        end
        local cTarget = (dTarget == 0 and RightHalf(_G.DUIQuestFrame)) and 0 or 1
        if self.corner ~= cTarget then
            local step = dt / (cTarget < self.corner and FADE_OUT or FADE_IN)
            self.corner = (self.corner < cTarget) and math.min(cTarget, self.corner + step) or math.max(cTarget, self.corner - step)
            dMoving = dMoving or self.corner ~= cTarget
            dirty = true
        end
        if self.corner < 1 or next(dimmedTips) then pcall(FadeTips, self.corner) end
        local show = (now - self.lastWanted) < math.max(TICK * 2, self.db.profile.hold)
        local low = self.db.profile.hiddenAlpha or 0
        if self.db.profile.parts.chat then
            local ct = (show or ChatWanted(self, now)) and 1 or low
            if self.chatAlpha ~= ct then
                local step = dt / (ct == 1 and FADE_IN or FADE_OUT)
                self.chatAlpha = (self.chatAlpha < ct) and math.min(ct, self.chatAlpha + step) or math.max(ct, self.chatAlpha - step)
                dMoving = dMoving or self.chatAlpha ~= ct
                dirty = true
            end
        end
        local hud = ns:GetModule("PlateHUD", true)
        if self.db.profile.parts.feet ~= false and hud and hud.auraHot then
            local p = self.db.profile
            local ft = (show or (p.mouseover ~= false and Free() and (Over(hud.auraHot) or Over(hud.debuffHot)))) and 1 or low
            if self.feetAlpha ~= ft then
                local fa = self.feetAlpha or 1
                local step = dt / (ft == 1 and FADE_IN or FADE_OUT)
                self.feetAlpha = (fa < ft) and math.min(ft, fa + step) or math.max(ft, fa - step)
                dMoving = dMoving or self.feetAlpha ~= ft
                dirty = true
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
            if dirty then Apply(self, a) end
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
    for e in pairs(CAST_ON) do pcall(f.RegisterUnitEvent, f, e, "player") end
    for e in pairs(CAST_OFF) do pcall(f.RegisterUnitEvent, f, e, "player") end
    pcall(f.RegisterUnitEvent, f, "UNIT_SPELLCAST_SUCCEEDED", "player")
    pcall(f.RegisterEvent, f, "ACTIONBAR_SHOWGRID")
    pcall(f.RegisterEvent, f, "ACTIONBAR_HIDEGRID")
    f:SetScript("OnEvent", function(_, event, arg)
        if CAST_ON[event] then self.casting = true return end
        if CAST_OFF[event] then self.casting = false return end
        if event == "UNIT_SPELLCAST_SUCCEEDED" then self.castPulse = GetTime() return end
        if event == "ACTIONBAR_HIDEGRID" then self.dragging = nil return end
        if event == "ACTIONBAR_SHOWGRID" then self.dragging = true end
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

M.Peek = function(self, on)
    self.peek = on and true or nil
    if on then self.lastWanted = GetTime() end
end

BINDING_NAME_GONKASTUI_PEEK = "Show the Interface (hold)"
function GonkastUI_Peek(keystate)
    local m = ns:GetModule("Fader", true)
    if m and m.IsEnabled and m:IsEnabled() then m:Peek(keystate == "down") end
end

M.SetRadial = function(self, hidden)
    self.radial = hidden > 0 and hidden or nil
    Apply(self, self.alpha or 1)
end

M.SetLoot = function(self, hidden)
    self.loot = hidden > 0 and hidden or nil
    Apply(self, self.alpha or 1)
end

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
