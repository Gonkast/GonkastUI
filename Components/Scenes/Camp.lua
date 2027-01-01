local _, ns = ...

local M = ns:GetModule("Scenes")

local THIN, CHECK = 0.55, 0.1
local CHAT_Y, NARROW, FADE = 40, 10.5, 0.8
local WELCOMING, BENEFITS, SIT_WAIT = "Welcoming Campfire", "Camp Benefits", 2

local function Pieces(stage)
    local bars, black, words, chat = {}, nil, nil, nil
    for _, r in ipairs({ stage:GetRegions() }) do
        if r.shade then bars[#bars + 1] = r end
    end
    for _, r in ipairs({ stage:GetRegions() }) do
        if not r.shade and r ~= (bars[1] and bars[1].shade) and r ~= (bars[2] and bars[2].shade) then black = black or r end
    end
    for _, texts in ipairs({ stage:GetChildren() }) do
        for _, f in ipairs({ texts:GetChildren() }) do
            if f:GetObjectType() == "ScrollingMessageFrame" then
                chat = f
            elseif not words and f:GetObjectType() == "Frame" and (f:GetWidth() or 0) <= NARROW then
                words = f
            end
        end
    end
    return bars, black, words, chat
end

local function Thin(r)
    local busy
    hooksecurefunc(r, "SetHeight", function(self, h)
        if busy then return end
        busy = true
        self:SetHeight(h * THIN)
        busy = nil
    end)
end

local function Seat(stage, camp)
    local box, wait = CreateFrame("Frame", "GonkastUICampButtons", UIParent), 0
    box:SetFrameStrata("DIALOG")
    box:SetSize(232, 30)
    box:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -30, -34)
    box:Hide()
    local stand = M.NewButton(box, "Stand up", true)
    stand:SetPoint("RIGHT")
    stand:SetAttribute("macrotext", "/stand")
    stand:SetScript("PostClick", function(_, _, down)
        if not down then camp.Leave() end
    end)
    local quit = M.NewButton(box, "Exit game")
    quit:SetPoint("RIGHT", stand, "LEFT", -8, 0)
    quit:SetAttribute("macrotext", "/quit")
    local function Check()
        if InCombatLockdown() then return end
        local on = camp.Active() and not (M.exits and M.exits:IsShown()) and M:IsEnabled()
        if on ~= box:IsShown() then
            box:SetAlpha(0)
            box:SetShown(on)
        end
    end
    box:SetScript("OnUpdate", function(self, el)
        if self:GetAlpha() < 1 then self:SetAlpha(math.min(1, self:GetAlpha() + el / FADE)) end
    end)
    local clock = CreateFrame("Frame")
    clock:SetScript("OnUpdate", function(_, el)
        wait = wait + el
        if wait < 0.1 or not (stage:IsShown() or box:IsShown()) then return end
        wait = 0
        Check()
    end)
    clock:RegisterEvent("PLAYER_REGEN_DISABLED")
    clock:SetScript("OnEvent", function() if not InCombatLockdown() then box:Hide() end end)
end

local function Gains()
    local find, read = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName, C_TooltipInfo and C_TooltipInfo.GetUnitBuffByAuraInstanceID
    if not (find and read) then return end
    local ok, aura = pcall(find, "player", BENEFITS, "HELPFUL")
    if not (ok and aura) or not ns.API.IsSafeNumber(aura.auraInstanceID) or not ns.API.IsSafeNumber(aura.expirationTime) then return end
    local fine, tip = pcall(read, "player", aura.auraInstanceID)
    local list = {}
    for _, line in ipairs(fine and tip and tip.lines or {}) do
        if ns.API.IsSafeString(line.leftText) then
            for part in line.leftText:gmatch("[^\r\n]+") do
                if part:find("^[^:]+: .+") then list[#list + 1] = part end
            end
        end
    end
    return list, aura.expirationTime
end

local sitting, stood = false, false
local function Sit(on)
    if sitting and not on then stood = true elseif on then stood = false end
    sitting = on
end

local function Moving()
    local ok, v = pcall(GetUnitSpeed, "player")
    return ok and ns.API.IsSafeNumber(v) and v > 0 or IsFalling and ns.API.SafeBool(IsFalling) or false
end

local function Emoted(token)
    if not ns.API.IsSafeString(token) then return end
    token = token:upper()
    if token == "SIT" and not Moving() then Sit(true) elseif token == "STAND" then Sit(false) end
end

local function WatchSeat()
    if SitStandOrDescendStart then
        hooksecurefunc("SitStandOrDescendStart", function() Sit(not sitting and not Moving()) end)
    end
    if DoEmote then hooksecurefunc("DoEmote", Emoted) end
    if C_ChatInfo and C_ChatInfo.PerformEmote then hooksecurefunc(C_ChatInfo, "PerformEmote", Emoted) end
    local clock, wait = CreateFrame("Frame"), 0
    clock:SetScript("OnUpdate", function(_, el)
        wait = wait + el
        if wait < CHECK then return end
        wait = 0
        if sitting and Moving() then Sit(false) end
    end)
    clock:RegisterEvent("PLAYER_REGEN_DISABLED")
    clock:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
    clock:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
    clock:SetScript("OnEvent", function() Sit(false) end)
end

local function Remaining()
    local find = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    if not find then return end
    local ok, aura = pcall(find, "player", WELCOMING, "HELPFUL")
    if not (ok and aura) or not ns.API.IsSafeNumber(aura.duration) or not ns.API.IsSafeNumber(aura.expirationTime) then return end
    return aura.duration > 0 and math.max(0, aura.expirationTime - GetTime()) or nil
end

local function CardOf(frame)
    for _, r in ipairs({ frame:GetRegions() }) do
        if r:GetObjectType() == "FontString" and r:GetText() == "Benefits in" then
            local _, clock = r:GetPoint()
            return frame, clock
        end
    end
    for _, f in ipairs({ frame:GetChildren() }) do
        local card, clock = CardOf(f)
        if card then return card, clock end
    end
end

local function Sitting(stage, camp)
    local Rewards, mine, card, digits, left = camp.Rewards, false, nil, nil, nil
    if not (camp.Test and Rewards) then return end
    camp.Rewards = function(...)
        if mine then return Gains() end
        return Rewards(...)
    end
    stage:HookScript("OnHide", function() mine, stood = false, false end)
    local wait = 0
    local function Count(_, el)
        wait = wait + el
        if not mine or wait < CHECK then return end
        wait, left = 0, Remaining()
        if left and digits then digits:SetText(("%d:%02d"):format(math.floor(left / 60), math.floor(left % 60))) end
    end
    CreateFrame("Frame"):SetScript("OnUpdate", Count)
    local function Start(Aura, Speed)
        if not M:IsEnabled() or InCombatLockdown() or camp.Active() or stage:IsShown() or not camp.Settings().scene then return end
        if Aura(WELCOMING) or Speed() > 0 then return end
        mine, left = true, nil
        camp.Test(0)
        if not camp.Active() then mine = false return end
        if card then return end
        card, digits = CardOf(stage)
        if not card then return end
        local busy
        hooksecurefunc(card, "SetAlpha", function(self, a)
            if busy or not mine or left or a <= 0 then return end
            busy = true
            self:SetAlpha(0)
            busy = nil
        end)
    end
    M.SitDown = function(Aura, Speed)
        Sit(true)
        C_Timer.After(SIT_WAIT, function() Start(Aura, Speed) end)
    end
end

M.CalmCamp = function(all)
    local stage, camp = _G.ImprovedForeverCampScene, all and all.Camp
    if not (stage and camp and camp.Settings and camp.Active) then return end
    local Settings, open = camp.Settings, M.theirOpen or all.Focus and all.Focus.OursOpen
    WatchSeat()
    local view = setmetatable({}, {
        __index = function(_, k)
            local v = Settings()[k]
            if not M:IsEnabled() then return v end
            if k == "camera" then return "off" end
            if k == "scene" and v and not (open and open()) then
                if camp.Active() then return not stood end
                return sitting
            end
            return v
        end,
        __newindex = function(_, k, v) Settings()[k] = v end,
    })
    camp.Settings = function()
        Settings()
        return view
    end
    Seat(stage, camp)
    Sitting(stage, camp)
    local bars, black, words, chat = Pieces(stage)
    for _, bar in ipairs(bars) do
        Thin(bar)
        Thin(bar.shade)
    end
    if chat and bars[2] then
        chat:ClearAllPoints()
        chat:SetPoint("BOTTOM", bars[2], "BOTTOM", 0, CHAT_Y)
    end
    if black then
        local hiding
        hooksecurefunc(black, "SetAlpha", function(self, a)
            if hiding or a <= 0 or not M:IsEnabled() then return end
            hiding = true
            self:SetAlpha(0)
            hiding = nil
        end)
    end
    if words then
        words:Hide()
        words:HookScript("OnShow", function(self) if M:IsEnabled() then self:Hide() end end)
    end
end
