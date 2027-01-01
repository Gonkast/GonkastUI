local _, ns = ...

local M = ns:NewModule("Fader")
M.label = "Explorer Mode"
M.standDowns = {}
M.defaults = { profile = {
    explorer = true,
    hiddenAlpha = 0,
    hold = 0.5,
    lowHealth = 0.9,
    combat = true, target = true, friendly = false, mouseover = true, dungeons = true, cleared = true, pvp = true, casting = true, power = true, flying = true,
    pad = true,
    parts = { bars = true, player = true, pet = true, buffs = true, feet = true, birdy = true, tracker = false, chat = false, minimap = false, micro = false },
} }

local API = ns.API

local CONTEXT = {
    GonkastUIActionBarGroup = "bars", GonkastUIPlayerGroup = "player", GonkastUIPlayerAurasGroup = "player",
    GonkastUIAurasGroup = "buffs", GonkastUIPetGroup = "pet", GonkastUITrackerGroup = "tracker",
    GonkastUISideBarGroup = "bars", GonkastUIXPBarGroup = "bars",
    GonkastUIPetBarGroup = "bars", GonkastUIStanceBarGroup = "bars", GonkastUITotemBarGroup = "bars",
}
local HOVER = {
    GonkastUIActionBar = "bars", GonkastUIActionBar2 = "bars", GonkastUIPetBar = "bars", GonkastUIStanceBar = "bars", GonkastUITotemBar = "bars", GonkastUIPlayerFrame = "player",
    GonkastUIPetFrame = "pet", GonkastUIAurasHot = "buffs", GonkastUITrackerHot = "tracker", GonkGlassFrame = "chat",
    GonkastUISideBar = "bars", GonkastUIXPBar = "bars", GonkastUIBagRow = "micro",
}
local SPLIT = { GonkastUITargetAurasGroup = true, GonkastUITotGroup = true, GonkastUITargetCastGroup = true }
local SPLIT_HOVER = { "GonkastUITargetFrame", "GonkastUIToTFrame" }
local FADE_IN, FADE_OUT = 0.2, 0.3
local CHAT_HOLD = 10
local NEAR = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE" }
for _, e in ipairs(NEAR) do NEAR[e] = true end
local REACH = 14
local UNITS = {
    GonkastUIPlayerGroup = true, GonkastUIPlayerAurasGroup = true, GonkastUIPlayerCastGroup = true, GonkastUIPetGroup = true,
    GonkastUITargetGroup = true, GonkastUICornerTargetGroup = true, GonkastUITargetAurasGroup = true,
    GonkastUITargetCastGroup = true, GonkastUITargetReserveGroup = true, GonkastUITotGroup = true,
    GonkastUICooldownGroup = true, GonkastUICooldownBarGroup = true,
}
local BARS = { GonkastUIActionBar = true, GonkastUIActionBar2 = true, GonkastUIPetBar = true, GonkastUIStanceBar = true, GonkastUITotemBar = true, GonkastUISideBar = true, GonkastUIXPBar = true }
local TICK = 0.1
local FREE = { 2, 3, 5, 6, 7, 8 }

local MAP = { GonkastUIMinimapGroup = "minimap", GonkastUIMicroMenuGroup = "micro", GonkastUIXPWheelGroup = "minimap",
    GonkastUIHousingGroup = "minimap", GonkastUIMenuRowGroup = "micro" }
local HOUSE = {
    GonkastUIActionBarGroup = true, GonkastUIPlayerGroup = true, GonkastUIPlayerAurasGroup = true, GonkastUIAurasGroup = true,
    GonkastUIPetGroup = true, GonkastUITrackerGroup = true, GonkastUIFocusGroup = true, GonkastUIPartyGroup = true,
    GonkastUIPartyAurasGroup = true, GonkastUIRaidGroup = true, GonkastUISideBarGroup = true, GonkastUIXPBarGroup = true,
}
for _, i in ipairs(FREE) do
    CONTEXT["GonkastUIBar" .. i .. "Group"], HOUSE["GonkastUIBar" .. i .. "Group"] = "bars", true
    HOVER["GonkastUIActionBar" .. i], BARS["GonkastUIActionBar" .. i] = "bars", true
end
HOUSE.GonkastUIPetBarGroup, HOUSE.GonkastUIStanceBarGroup, HOUSE.GonkastUITotemBarGroup = true, true, true
HOUSE.GonkastUICooldownGroup, HOUSE.GonkastUICooldownBarGroup = true, true
local FISH_AWAY = {
    GonkastUIMicroMenuGroup = true, GonkastUIMenuRowGroup = true, GonkastUIDamageMeterGroup = true,
    GonkastUILootFeedGroup = true, GonkastUIPlayerCastGroup = true,
}
local HOUSE_HOVER = { bars = true, player = true, pet = true, buffs = true, tracker = true }
local HOUSE_HOLD = 0.5
local MAP_REACH = 20
local CAST_HOLD = 1
local REST_EMPTY = { [1] = true, [6] = true, [8] = true, [11] = true, [13] = true, [17] = true, [18] = true }
local CAST_ON = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true, UNIT_SPELLCAST_EMPOWER_START = true }
local CAST_OFF = { UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_STOP = true, UNIT_SPELLCAST_EMPOWER_STOP = true,
                   UNIT_SPELLCAST_INTERRUPTED = true, UNIT_SPELLCAST_FAILED = true }

local KEEP = {
    GonkastUIMinimapGroup = true, GonkastUIMicroMenuGroup = true, GonkastUIXPWheelGroup = true, GonkastUIHousingGroup = true,
    GonkastUIBossGroup = true, GonkastUIBossBarGroup = true, GonkastUITooltipGroup = true, GonkastUIErrorsGroup = true,
    GonkastUILootGroup = true, GonkastUILootFeedGroup = true, GonkastUILootRollsGroup = true,
    GonkastUIDialogueGroup = true, GonkastUIBirdyDialogueGroup = true,
    GonkastUIMenuRowGroup = true, GonkastUIBossTimelineGroup = true, GonkastUIBossWarningGroup = true,
}
local PLATED = {
    GonkastUITargetGroup = true, GonkastUICornerTargetGroup = true, GonkastUITargetAurasGroup = true, GonkastUITargetCastGroup = true,
    GonkastUITargetReserveGroup = true,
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

local GUEST = { PetBar = "bars", StanceBar = "bars", TotemBar = "bars", Status = "bars", BlizzardArt = "bars",
                MicroMenu = "micro", BagBar = "micro" }
local function Guests()
    local bt = _G.Bartender4
    local list = type(bt) == "table" and type(bt.Bar) == "table" and bt.Bar.barregistry
    return type(list) == "table" and list or {}
end
local function GuestPart(id) return tonumber(id) and "bars" or GUEST[id] end

local guests = {}
local function FadeGuest(bar, k)
    local g = guests[bar]
    if g and g.k == k or not g and k >= 1 then return end
    if not g then
        g = { own = bar:GetAlpha(), set = bar.SetAlpha }
        guests[bar] = g
        hooksecurefunc(bar, "SetAlpha", function(_, v)
            if g.busy then return end
            g.own = v
            if g.k < 1 then g.set(bar, v * g.k) end
        end)
    end
    g.k, g.busy = k, true
    bar:SetAlpha(g.own * k)
    g.busy = nil
    if (k <= 0 or k >= 1) and bar.ForAll then pcall(bar.ForAll, bar, "UpdateAlpha") end
end

local function Handling()
    if _G.SpellFlyout and _G.SpellFlyout:IsShown() then return true end
    for _, bar in pairs(Guests()) do if bar.unlocked then return true end end
    local lab = next(Guests()) and LibStub("LibActionButton-1.0", true)
    local f = lab and lab.GetSpellFlyoutFrame and lab:GetSpellFlyoutFrame()
    return f and f:IsShown() or false
end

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
    for id, bar in pairs(Guests()) do
        local part = GuestPart(id)
        if part and parts[part] and bar.overlay and bar:IsVisible()
            and bar.overlay:IsMouseOver(REACH, -REACH, -REACH, REACH) then return true end
    end
    if parts.player and parts.birdy ~= false and Over(_G.BirdyPerch) then return true end
    local layout = ns.Canvas.Drawn()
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

local BOSS, ASK, DELVE = 165, 1, 208
local PROGRESS = { "PLAYER_ENTERING_WORLD", "BOSS_KILL", "ENCOUNTER_END", "SCENARIO_UPDATE", "SCENARIO_CRITERIA_UPDATE", "SCENARIO_COMPLETED",
    "LFG_COMPLETION_REWARD", "CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED", "UPDATE_INSTANCE_INFO" }
local ENDS = { SCENARIO_COMPLETED = true, LFG_COMPLETION_REWARD = true, CHALLENGE_MODE_COMPLETED = true }
local run = { fallen = {} }

local function Ask(fn, ...)
    if not fn then return end
    local r = { pcall(fn, ...) }
    if r[1] then return unpack(r, 2, 16) end
end

local function ByStage()
    local CS, CI = _G.C_Scenario, _G.C_ScenarioInfo
    if not CS then return end
    local _, stage, stages = Ask(CS.GetInfo)
    if not (Safe(stage) and Safe(stages) and stages > 0) then return end
    if stage > stages then return true end
    if stage < stages or not (CI and CI.GetCriteriaInfo) then return end
    local _, _, count = Ask(CS.GetStepInfo)
    local bosses, down = 0, 0
    for i = 1, Safe(count) and count or 0 do
        local c = Ask(CI.GetCriteriaInfo, i)
        if type(c) == "table" and Safe(c.criteriaType) and c.criteriaType == BOSS then
            bosses = bosses + 1
            if API.IsSafeBool(c.completed) and c.completed then down = down + 1 end
        end
    end
    if bosses > 0 then return down == bosses end
end

local function ByJournal()
    local EJ, locks = _G.C_EncounterJournal, _G.C_RaidLocks
    if not (EJ and EJ.GetInstanceForGameMap and _G.EJ_GetEncounterInfoByIndex) then return end
    local _, _, difficulty, _, _, _, _, map = GetInstanceInfo()
    local journal = Safe(map) and Ask(EJ.GetInstanceForGameMap, map)
    if not (Safe(journal) and journal > 0) then return end
    for i = 1, 30 do
        local name, _, _, _, _, _, id = Ask(_G.EJ_GetEncounterInfoByIndex, i, journal)
        if not name then
            if i == 1 then return end
            return true
        end
        if not Safe(id) then return end
        if not (run.fallen[id] or locks and Ask(locks.IsEncounterComplete, map, id, difficulty) == true) then return false end
    end
end

local function ByLock()
    local _, _, total, down = Ask(_G.GetInstanceLockTimeRemaining)
    if Safe(total) and Safe(down) and total > 0 then return down >= total end
end

local function Cleared()
    if not run.asked then
        run.asked = true
        local done = run.ended or false
        for _, By in ipairs({ ByStage, ByJournal, ByLock }) do
            if done then break end
            local known = By()
            if known ~= nil then done = known break end
        end
        run.done = done
    end
    return run.done
end

local function Track(event, id, _, _, _, won)
    if event == "PLAYER_ENTERING_WORLD" then
        local _, _, _, _, _, _, _, map = GetInstanceInfo()
        if map ~= run.map then run = { fallen = {}, map = map } end
        if _G.RequestRaidInfo and select(2, IsInInstance()) ~= "none" then RequestRaidInfo() end
    elseif event == "CHALLENGE_MODE_START" then
        run = { fallen = {}, map = run.map }
    elseif Safe(id) and (event == "BOSS_KILL" or event == "ENCOUNTER_END" and won == 1) then
        run.fallen[id] = true
    end
    if ENDS[event] then run.ended = true end
    if run.due then return end
    run.due = true
    C_Timer.After(ASK, function() run.due, run.asked = nil, nil end)
end

local function InDungeon(p)
    local _, kind = IsInInstance()
    if kind == "pvp" or kind == "arena" then return p.pvp ~= false end
    local delve = kind == "scenario" and select(3, GetInstanceInfo()) == DELVE
    if not p.dungeons or not delve and kind ~= "party" and kind ~= "raid" then return false end
    return p.cleared == false or not Cleared()
end

local function PadHeld() return ns.Pad and ns.Pad.Held() or false end

local PAD_PARTS = { "bars", "player", "pet", "buffs", "feet", "birdy", "tracker", "chat", "minimap", "micro" }
local PAD_ALSO = { tracker = true, chat = true, micro = true }
local PAD_FIGHT = { "bars", "player", "pet", "buffs", "feet" }

local function Shares(v)
    local out = {}
    for _, part in ipairs(PAD_PARTS) do out[part] = v end
    return out
end

local function PadMode(self)
    local P, p = ns.Pad, self.db.profile
    return p.explorer and p.pad ~= false and P and P.Theirs and P.Theirs() or false
end

local function OwnPad(self)
    local P = ns.Pad
    return self.db.profile.explorer and P and P.InUse and P.InUse() and not (P.Native and P.Native()) or false
end

local function PartOn(self, part)
    return self.db.profile.parts[part] or PAD_ALSO[part] and (self.also or 0) > 0 or false
end

local function Picking()
    local t = ns:GetModule("Tracker", true)
    return t and t.picking and ns.Pad and ns.Pad.active or false
end

local function PadWanted(self)
    local P, p = ns.Pad, self.db.profile
    if self.peek or self.dragging or GetCursorInfo() then return true end
    local set = {}
    local fight = p.combat ~= false and InCombat() or Vehicle()
    if not (p.flying ~= false and Flying()) then
        if InDungeon(p) then fight, set.tracker = true, true end
        if UnitExists("target") then set.bars = true end
        if p.target and UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target") then fight = true end
    end
    if fight then
        for _, part in ipairs(PAD_FIGHT) do set[part] = true end
    end
    if p.casting ~= false and (self.casting or GetTime() - (self.castPulse or 0) < CAST_HOLD) then set.bars = true end
    if P.menu then
        set.minimap, set.tracker, set.player = true, true, true
    elseif not (P.Focused and P.Focused()) then
        local lt, rt, lb, rb = P.Down("PADLTRIGGER"), P.Down("PADRTRIGGER"), P.Down("PADLSHOULDER"), P.Down("PADRSHOULDER")
        if lt or rt or lb or rb then set.bars = true end
        if lb and rb then set.buffs, set.feet, set.tracker, set.chat, set.minimap, set.player = true, true, true, true, true, true end
        if Handling() then set.bars = true end
    end
    if Picking() then set.tracker = true end
    if p.friendly and UnitExists("target") then set.player = true end
    if p.power ~= false and PowerAway() then set.player = true end
    if p.lowHealth > 0 and LowHealth(p.lowHealth) then set.player, set.pet = true, true end
    if set.player then set.birdy = true end
    return next(set) ~= nil, set
end

local function Usual(self)
    local p = self.db.profile
    if self.peek or Picking() then return true end
    if p.combat ~= false and InCombat() then return true end
    if not (p.flying ~= false and Flying()) then
        if InDungeon(p) then return true end
        if p.friendly and UnitExists("target") then return true end
        if p.target and UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target") then return true end
    end
    if Vehicle() or self.dragging or GetCursorInfo() then return true end
    if Handling() then return true end
    if p.casting ~= false and (self.casting or GetTime() - (self.castPulse or 0) < CAST_HOLD) then return true end
    if p.power ~= false and PowerAway() then return true end
    if p.lowHealth > 0 and LowHealth(p.lowHealth) then return true end
    if p.mouseover and PadHeld() then return true end
    return p.mouseover and Hovered(p.parts) or false
end

local function Wanted(self)
    if self.forced ~= nil then return self.forced end
    local p = self.db.profile
    if not p.explorer then return true end
    if self.padMode then return PadWanted(self) end
    if Usual(self) then return true end
    if self.mode == "own" and UnitExists("target") and not (p.flying ~= false and Flying()) then return true, { bars = true } end
    return false
end

local function HouseWanted(self)
    if self.forced ~= nil then return self.forced end
    if self.peek or Picking() or InCombat() or Vehicle() or self.dragging or GetCursorInfo() then return true end
    if Handling() then return true end
    return PadHeld() or Hovered(HOUSE_HOVER)
end

local function InChat()
    local f = ns.Pad and ns.Pad.FocusOn and ns.Pad.FocusOn()
    return f and f.editBox and f.GetName and tContains(_G.CHAT_FRAMES or {}, f:GetName()) or false
end

local function ChatWanted(self, now)
    if now < (self.chatUntil or 0) or InChat() then return true end
    local get = (_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow) or _G.ChatEdit_GetActiveWindow
    local ok, box = pcall(get or function() end)
    return ok and box ~= nil
end

local function PlayerModel()
    local uf = ns:GetModule("UnitFrames", true)
    return uf and uf.player and uf.player.model
end

local function TargetModel()
    local uf = ns:GetModule("UnitFrames", true)
    return uf and uf.target and uf.target.model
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
    if not map or on == not mapHidden and (on or not map:IsShown()) or (InCombatLockdown() and map:IsProtected()) then return end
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
    local mm = ns:GetModule("Minimap", true)
    local level = math.max(BIRD_LEVEL, mm and mm.deco and mm.deco:GetFrameLevel() + 50 or 0)
    Lower(perch, level)
    for _, f in ipairs({ UIParent:GetChildren() }) do
        if not (f.IsForbidden and f:IsForbidden()) and f:GetObjectType() == "Button" and not f:GetName() then
            local ok, _, to = pcall(f.GetPoint, f, 1)
            if ok and to == perch then
                bird.icon = f
                Lower(f, level + 10)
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

local function Share(self, part, a)
    local m = self.mode and self.share and self.share[part] or 1
    local low = self.db.profile.hiddenAlpha or 0
    a = m >= 1 and a or math.min(a, low + math.max(0, a - low) * m)
    if self.db.profile.parts[part] or not PAD_ALSO[part] then return a end
    return 1 - (self.also or 0) * (1 - a)
end

local muted, late = {}, false
local function Collect(f, list)
    if f.IsForbidden and f:IsForbidden() or not f.IsMouseClickEnabled then return end
    local click, motion = f:IsMouseClickEnabled(), f:IsMouseMotionEnabled()
    if not (ns.API.IsSafeBool(click) and ns.API.IsSafeBool(motion)) then click, motion = false, false end
    if click or motion then list[#list + 1] = { f, click, motion } end
    for _, child in ipairs({ f:GetChildren() }) do Collect(child, list) end
end

local function Mute(g, on)
    local was = muted[g]
    if (was ~= nil) == (on or false) then return end
    if InCombatLockdown() then late = true return end
    for _, e in ipairs(was or {}) do
        e[1]:SetMouseClickEnabled(e[2])
        e[1]:SetMouseMotionEnabled(e[3])
    end
    muted[g] = nil
    if not on then return end
    local list = {}
    Collect(g, list)
    for _, e in ipairs(list) do
        e[1]:SetMouseClickEnabled(false)
        e[1]:SetMouseMotionEnabled(false)
    end
    muted[g] = list
end

local function Gone(g) return g.piece and ns.Seen and ns.Seen.Gone(g.piece) or false end
local function Unmute()
    for g in pairs(muted) do
        if not Gone(g) then Mute(g) end
    end
end

M.Unmute = Unmute

local function Worn(key) return ns.Seen and key and ns.Seen.Alpha(key) or 1 end
local function Deaf(g) return g.piece and ns.Seen and ns.Seen.Deaf(g.piece) or false end

local function FadeModel(m, a)
    if not m then return end
    m:SetAlpha(a)
    if a <= 0.01 and m:IsShown() then
        m.__gonkWorn = true
        m:Hide()
    elseif a > 0.01 and m.__gonkWorn then
        m.__gonkWorn = nil
        if not m.__gonkFlat then m:Show() end
    end
end

local function Apply(self, a)
    self.alpha = a
    local clear = (1 - (self.loot or 0)) * (1 - (self.camp or 0))
    local d = (self.dlg or 1) * clear
    local u = 1 - (self.radial or 0)
    local fish = self.fish or 0
    local home = math.max(self.home or 0, fish)
    local out = 1 - home
    local asleep = fish >= 1 or (self.camp or 0) >= 1
    local parts = self.db.profile.parts
    local root = ns.Canvas.Root()
    local layout = ns.Canvas.Drawn()
    local split, plates = layout == "split", layout == "plates"
    local ally = split and (self.ally or 0) * d or 0
    local deaf = self.db.profile.explorer and self.db.profile.mouseover == false and self.forced == nil
    for _, g in ipairs({ root:GetChildren() }) do
        local n = g:GetName()
        if n then
            local kept = KEEP[n] or plates and PLATED[n]
            local part = split and SPLIT[n] and "player" or CONTEXT[n] or ""
            local shown = n == "GonkastUIPlayerAurasGroup" and (self.near or 0) * d * out or part == "player" and ally or 0
            local ctx = PartOn(self, part) and Share(self, part, a) or 1
            if HOUSE[n] then ctx = ctx * out end
            if MAP[n] then ctx = math.max(PartOn(self, MAP[n]) and Share(self, MAP[n], a) or 1, MAP[n] == "minimap" and home or 0) * (self.corner or 1) end
            if kept and not LOOTING[n] then ctx = ctx * clear end
            local worn = Worn(g.piece)
            if n == "GonkastUIMinimapGroup" then ShowMap(ctx * worn > 0.01) end
            if Deaf(g) then
                Mute(g, true)
            elseif asleep and (HOUSE[n] or FISH_AWAY[n]) and shown <= 0.01 then
                Mute(g, true)
            elseif part ~= "" or MAP[n] == "micro" or muted[g] then
                Mute(g, (part ~= "" or MAP[n] == "micro") and deaf and math.max(ctx, shown) <= 0.01)
            end
            if FISH_AWAY[n] then ctx = ctx * (1 - fish) * (1 - (self.camp or 0)) end
            ctx = math.max(ctx * (kept and 1 or d), shown)
            g:SetAlpha(ctx * (UNITS[n] and u or 1) * worn)
        end
    end
    for id, bar in pairs(Guests()) do
        local part = GuestPart(id)
        if part then
            local k = PartOn(self, part) and Share(self, part, a) or 1
            k = k * (part == "bars" and out * d or clear * (self.corner or 1))
            Mute(bar, (deaf or asleep) and k <= 0.01)
            FadeGuest(bar, k)
        end
    end
    local hud = ns:GetModule("PlateHUD", true)
    for _, set in ipairs(hud and hud.mine and { "buffs", "debuffs" } or {}) do
        local row = hud.mine[set]
        if row then
            local fa = (parts.feet ~= false and math.max(Share(self, "feet", a), self.feetAlpha or 1) or 1) * Worn("player")
            if fa >= 1 and a >= 1 and d >= 1 and u >= 1 and out >= 1 then
                if row.SetIgnoreParentAlpha then pcall(row.SetIgnoreParentAlpha, row, false) end
                pcall(row.SetAlpha, row, 1)
            else
                if row.SetIgnoreParentAlpha then pcall(row.SetIgnoreParentAlpha, row, true) end
                pcall(row.SetAlpha, row, fa * d * u * out)
            end
        end
    end
    local chat = d * (PartOn(self, "chat") and math.max(Share(self, "chat", a), self.chatAlpha or 1) or 1) * (1 - (self.homeChat or 0))
    if self.chatTouched or chat < 1 then
        self.chatTouched = chat < 1
        for _, cf in ipairs(ChatFrames()) do cf:SetAlpha(chat) end
    end
    a = math.max((parts.player and Share(self, "player", a) or 1) * d * out, ally) * u
    FadeBird((self.birdBusy or parts.birdy == false) and 1 or a)
    local pet = a * Worn("pet")
    a = a * Worn("player")
    local m = PlayerModel()
    if m then
        m:SetAlpha(a)
        if a <= 0.01 then
            if m:IsShown() then m:Hide() end
        elseif not m:IsShown() and not m.__gonkFlat then
            m:Show()
        end
    end
    local tm = TargetModel()
    if tm then
        local ta = (plates and clear or d) * u * Worn("target")
        tm:SetAlpha(ta)
        if ta <= 0.01 and tm:IsShown() then
            tm.__gonkFaded = true
            tm:Hide()
        elseif ta > 0.01 and tm.__gonkFaded then
            tm.__gonkFaded = nil
            if not tm.__gonkFlat then tm:Show() end
        end
    end
    local pm = PetModel()
    if pm then
        pm:SetAlpha(pet)
        pm.__gonkFaded = pet <= 0.01 or nil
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

local function Slide(self, key, to, dt)
    local at = self[key] or 0
    if at == to then return false, false end
    local step = dt / (to == 1 and FADE_OUT or FADE_IN)
    self[key] = at < to and math.min(to, at + step) or math.max(to, at - step)
    return true, self[key] ~= to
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
        local pad = PadMode(self)
        local mode = pad and "theirs" or OwnPad(self) and "own" or false
        if mode ~= (self.mode or false) then self.mode, self.padMode, self.share, self.moving, self.want = mode, pad, Shares(1), true, nil end
        local wanted, set = Wanted(self)
        if wanted then
            self.lastWanted = now
            self.want = set
        end
        local sharing = false
        if mode then
            for _, part in ipairs(PAD_PARTS) do
                local to = (not self.want or self.want[part]) and 1 or 0
                local at = self.share[part] or 0
                if at ~= to then
                    if self.alpha <= 0.01 or to == 0 and not wanted then
                        if wanted then self.share[part] = to end
                    else
                        local step = dt / (to == 1 and FADE_IN or FADE_OUT)
                        self.share[part] = at < to and math.min(to, at + step) or math.max(to, at - step)
                    end
                    sharing = sharing or self.share[part] ~= at
                end
            end
        end
        local dTarget = (DialogOpen(self) and not InCombatLockdown()) and 0 or 1
        local also, alsoMoving = Slide(self, "also", pad and 1 or 0, dt)
        local ally, allyMoving, near, nearMoving = false, false, false, false
        if ns.Canvas.Drawn() == "split" then
            local p = self.db.profile
            ally, allyMoving = Slide(self, "ally", UnitExists("target") and 1 or 0, dt)
            near, nearMoving = Slide(self, "near", p.mouseover ~= false and Free() and Over(_G.GonkastUIPlayerAurasHot) and 1 or 0, dt)
        end
        local dMoving, dirty = sharing or alsoMoving or allyMoving or nearMoving, sharing or also or ally or near or late and not InCombatLockdown()
        if late and not InCombatLockdown() then late = false end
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
        if PartOn(self, "chat") then
            local ct = (show and (not mode or not self.want or self.want.chat) or ChatWanted(self, now)) and 1 or low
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
            local ft = (show and (not mode or not self.want or self.want.feet) or (p.mouseover ~= false and Free() and (Over(hud.auraHot) or Over(hud.debuffHot)))) and 1 or low
            if self.feetAlpha ~= ft then
                local fa = self.feetAlpha or 1
                local step = dt / (ft == 1 and FADE_IN or FADE_OUT)
                self.feetAlpha = (fa < ft) and math.min(ft, fa + step) or math.max(ft, fa - step)
                dMoving = dMoving or self.feetAlpha ~= ft
                dirty = true
            end
        end
        if self.house or (self.home or 0) > 0 or (self.homeChat or 0) > 0 then
            if self.house and HouseWanted(self) then self.houseWanted = now end
            local away = self.house and now - (self.houseWanted or 0) >= HOUSE_HOLD
            local talk = ChatWanted(self, now) or now < (self.nearUntil or 0) or (Free() and Over(_G.GonkGlassFrame or _G.ChatFrame1))
            local h, hMoving = Slide(self, "home", away and 1 or 0, dt)
            local t, tMoving = Slide(self, "homeChat", away and not talk and 1 or 0, dt)
            dirty = dirty or h or t
            dMoving = dMoving or hMoving or tMoving
        end
        local scenes = ns:GetModule("Scenes", true)
        local camp, cMoving = Slide(self, "camp", scenes and scenes.Camping() and 1 or 0, dt)
        dirty = dirty or camp
        dMoving = dMoving or cMoving
        local cast = scenes and scenes.Framing() and not self.peek and self.forced ~= true or false
        local fish, fMoving = Slide(self, "fish", cast and 1 or 0, dt)
        dirty = dirty or fish
        dMoving = dMoving or fMoving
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
    local progress = CreateFrame("Frame")
    for _, e in ipairs(PROGRESS) do pcall(progress.RegisterEvent, progress, e) end
    progress:SetScript("OnEvent", function(_, ...) Track(...) end)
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
    for _, e in ipairs(NEAR) do pcall(f.RegisterEvent, f, e) end
    for e in pairs(CAST_ON) do pcall(f.RegisterUnitEvent, f, e, "player") end
    for e in pairs(CAST_OFF) do pcall(f.RegisterUnitEvent, f, e, "player") end
    pcall(f.RegisterUnitEvent, f, "UNIT_SPELLCAST_SUCCEEDED", "player")
    pcall(f.RegisterEvent, f, "ACTIONBAR_SHOWGRID")
    pcall(f.RegisterEvent, f, "ACTIONBAR_HIDEGRID")
    f:SetScript("OnEvent", function(_, event, arg)
        if event == "PLAYER_REGEN_DISABLED" then
            if ns.Seen then ns.Seen.Fight(true) end
            if (self.fish or 0) > 0 or (self.camp or 0) > 0 then
                self.fish, self.camp = 0, 0
                Apply(self, self.alpha)
            end
            Unmute()
            late = true
        end
        if CAST_ON[event] then self.casting = true return end
        if CAST_OFF[event] then self.casting = false return end
        if event == "UNIT_SPELLCAST_SUCCEEDED" then self.castPulse = GetTime() return end
        if event == "ACTIONBAR_HIDEGRID" then self.dragging = nil return end
        if event == "ACTIONBAR_SHOWGRID" then self.dragging = true end
        if NEAR[event] then self.nearUntil = GetTime() + CHAT_HOLD return end
        if event:find("^CHAT_MSG_") then self.chatUntil = GetTime() + CHAT_HOLD return end
        if event == "PLAYER_ENTERING_WORLD" then wipe(self.open) return end
        if event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then self.open["pim" .. tostring(arg)] = true return end
        if event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then self.open["pim" .. tostring(arg)] = nil return end
        local kind = OPEN_EVENTS[event]
        if kind then self.open[kind] = true return end
        if CLOSES[event] then self.open[CLOSES[event]] = nil return end
        if self.house and HouseWanted(self) then
            self.houseWanted, self.home, self.homeChat = GetTime(), 0, 0
            Apply(self, self.alpha)
        end
        local wanted, set = Wanted(self)
        if wanted then
            self.lastWanted, self.want = GetTime(), set
            if self.mode then
                if not set then
                    self.share = Shares(1)
                else
                    if self.alpha <= 0.01 then self.share = Shares(0) end
                    for part in pairs(set) do self.share[part] = 1 end
                end
            end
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

M.SetHouse = function(self, on)
    self.house = on and true or nil
    self.houseWanted = nil
end

M.SetLoot = function(self, hidden)
    self.loot = hidden > 0 and hidden or nil
    Apply(self, self.alpha or 1)
end

M.Reapply = function(self)
    if self.alpha then Apply(self, self.alpha) end
end

M.Bare = function()
    for _, g in ipairs({ ns.Canvas.Root():GetChildren() }) do
        if g.piece then
            local worn = Worn(g.piece)
            if g:GetName() == "GonkastUIMinimapGroup" then ShowMap(worn > 0.01) end
            g:SetAlpha(worn)
            Mute(g, Deaf(g))
        end
    end
    FadeModel(PlayerModel(), Worn("player"))
    FadeModel(TargetModel(), Worn("target"))
    FadeModel(PetModel(), Worn("pet"))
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
