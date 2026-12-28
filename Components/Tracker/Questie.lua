local _, ns = ...

local M = ns:GetModule("Tracker")
local API = ns.API
local Q = {}
M.Questie = Q

local FAR = 500000
local EVERY = 3
local KEEP = 2.5
local SKIP = { "Lock Tracker", "Unlock Tracker", "Minimize Quest", "Maximize Quest" }

local ready = false
local fresh, near = {}, {}

local function Mod(name)
    local loader = _G.QuestieLoader
    local ok, m = pcall(loader.ImportModule, loader, name)
    return ok and type(m) == "table" and m or {}
end

local function Run(f, ...)
    if type(f) ~= "function" then return end
    local ok, a, b, c, d = pcall(f, ...)
    if ok then return a, b, c, d end
end

local function Profile() return _G.Questie.db.profile end

Q.On = function()
    return ready and M.db.profile.questie ~= false
end

local function Quest(id)
    local data = Mod("TrackerData")
    if Profile().trackerEnabled then
        local quest = Run(data.GetQuest, id)
        if quest then return quest end
    end
    if fresh[id] == nil then fresh[id] = Run(data.RefreshQuest, id) or false end
    return fresh[id] or nil
end

local function Placed()
    local map = Run(C_Map.GetBestMapForUnit, "player")
    return map and Run(C_Map.GetPlayerMapPosition, map, "player") ~= nil
end

Q.Tracks = function(id)
    return Q.On() and Profile().trackerEnabled and Run(Mod("QuestieTracker").IsTrackedByQuestie, id) and true or false
end

Q.Keeps = function()
    local ok, on = pcall(function() return _G.QuestieLoader ~= nil and Profile().trackerEnabled end)
    return ok and on and true or false
end

Q.Dropped = function(id)
    local char = Q.Keeps() and Profile().autoTrackQuests and _G.Questie.db.char
    return char and char.AutoUntrackedQuests and char.AutoUntrackedQuests[id] and true or false
end

Q.Fill = function(e)
    if not Q.On() then return end
    local quest = Quest(e.id)
    if not quest then return end
    if Profile().trackerShowQuestLevel and API.IsSafeNumber(quest.level) and quest.level > 0 then
        local lib = Mod("QuestieLib")
        local text = Run(lib.GetLevelString, lib, e.id, quest.level)
        local c = Run(GetQuestDifficultyColor, quest.level)
        if text then
            e.level = c and ("|cff%02x%02x%02x%s|r"):format(c.r * 255, c.g * 255, c.b * 255, text) or text
        end
    end
    if not Placed() then return end
    local n = near[e.id]
    if not n or GetTime() - n.at >= KEEP then
        n = { at = GetTime() }
        near[e.id] = n
        local caps = Run(Mod("TrackerMapEligibility").GetCapabilities, quest)
        if caps and caps.canNavigateQuest then
            local spawn, zone, name, dist = Run(Mod("DistanceUtils").GetNearestSpawnForQuest, quest)
            if spawn and API.IsSafeNumber(dist) then
                n.dist, n.name, n.zone = dist, name, Run(Mod("ZoneDB").GetZoneName, zone)
            end
        end
    end
    if not n.dist then return end
    e.dist, e.place, e.placeZone = n.dist, n.name, n.zone
    if n.dist < FAR then e.away = ("%d yd"):format(n.dist) end
end

Q.ShowOnMap = function(id)
    if not Q.On() or InCombatLockdown() then return false end
    return Run(Mod("TrackerUtils").ShowQuestOnMap, id) and true or false
end

Q.CanPoint = function()
    return Q.On() and Run(Mod("TrackerUtils").IsTomTomAvailable) and true or false
end

Q.Point = function(id)
    return Q.CanPoint() and Run(Mod("TrackerUtils").SetQuestTomTomTarget, id) and true or false
end

Q.Spot = function(id)
    local quest = Q.On() and Quest(id)
    local caps = quest and Run(Mod("TrackerMapEligibility").GetCapabilities, quest)
    if not (caps and caps.canNavigateQuest) then return end
    local spawn, zone, name = Run(Mod("DistanceUtils").GetNearestSpawnForQuest, quest)
    if type(spawn) ~= "table" then return end
    local zones = Mod("ZoneDB")
    local map, x, y = Run(zones.GetUiMapIdByAreaId, zones, zone), spawn[1], spawn[2]
    if not (map and type(x) == "number" and type(y) == "number" and x > 0 and y > 0) then return end
    return map, x, y, name
end

local function Real(v)
    if type(v) == "function" then return v() end
    return v
end

local function Fill(root, list)
    for _, entry in ipairs(list) do
        if entry.isTitle then
            root:CreateTitle(entry.text)
        elseif entry.text and not Real(entry.disabled) then
            local text = entry.icon and "|T" .. entry.icon .. ":16|t " .. entry.text or entry.text
            local function Go() if entry.func then entry.func("LeftButton") end end
            if entry.menuList then Fill(root:CreateButton(text), entry.menuList)
            elseif entry.checked ~= nil then root:CreateCheckbox(text, function() return Real(entry.checked) end, Go)
            else root:CreateButton(text, Go) end
        end
    end
end

Q.Menu = function(id, beside)
    if not Q.On() then return false end
    local quest, menus = Quest(id), Mod("TrackerMenu")
    local list = quest and Run(menus.GetMenuForQuest, menus, quest)
    local show = Mod("QuestieMenuBuilder").Show
    if not (list and show) then return false end
    local l10n, drop = Mod("l10n"), {}
    for _, text in ipairs(SKIP) do
        drop[text] = true
        local ok, own = pcall(function() return l10n(text) end)
        if ok and own then drop[own] = true end
    end
    local kept = {}
    for _, entry in ipairs(list) do
        if not drop[entry.text] then kept[#kept + 1] = entry end
    end
    if beside and ns.Pad and ns.Pad.Native() then
        ns.Pad.Menu(beside, function(_, root) Fill(root, kept) end)
        return true
    end
    return (pcall(show, kept, beside))
end

Q.Conceal = function()
    local f = _G.Questie_BaseFrame
    if not (f and Q.On()) then return end
    f:SetAlpha(0)
    if InCombatLockdown() then Q.pending = true return end
    Q.pending = false
    f:SetScale(0.001)
end

local function Ready()
    ready = true
    if not Q.On() then return end
    local tracker = Mod("QuestieTracker")
    if type(tracker.QueueUpdate) == "function" then
        hooksecurefunc(tracker, "QueueUpdate", function() M:Refresh() end)
    end
    local base = _G.Questie_BaseFrame
    if base then
        base:HookScript("OnShow", Q.Conceal)
        hooksecurefunc(base, "SetAlpha", function(f, a)
            if a ~= 0 and Q.On() then f:SetAlpha(0) end
        end)
    end
    Q.Conceal()
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("QUEST_LOG_UPDATE")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function(_, event)
        if event == "QUEST_LOG_UPDATE" then wipe(fresh) elseif Q.pending then Q.Conceal() end
    end)
    C_Timer.NewTicker(EVERY, function()
        if IsPlayerMoving() and not InCombatLockdown() and M.group and M.group:IsVisible() then M:Refresh() end
    end)
    M:Refresh()
end

Q.Setup = function()
    local api = _G.Questie and _G.Questie.API
    if api and api.RegisterOnReady and _G.QuestieLoader then api.RegisterOnReady(Ready) end
end
