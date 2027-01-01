local _, ns = ...

local M = ns:NewModule("Tracker")
M.label = "Quest tracker"
M.standDowns = { "MyCustomFrames" }
M.defaults = { profile = {
    maxQuests = 2,
    zone = true,
    blizzardInInstances = false,
    questie = true,
    nearest = false,
    mates = true,
    background = 0,
} }

local C = ns.Canvas
local API = ns.API
local TITLE_MIN = 13
local OBJ_LINE_H = 19
local DESC_LINES = 3
local DESC_GAP, LIST_GAP = 13, 26
local DESC_COLOR = { 0.80, 0.82, 0.86 }
local MAX_FOCUS_LINES = 6
local TINT = {
    norm = { 1, 0.78, 0.31 },
    camp = { 1, 0.5, 0.22 },
    daily = { 0.45, 0.7, 1 },
    ready = { 0.49, 0.86, 0.33 },
    world = { 0.36, 0.84, 0.86 },
}
local FAILED, LATE = { 0.85, 0.32, 0.26 }, { 1, 0.42, 0.34 }
local LINE = { 0.80, 0.63, 0.30 }
local ZONE_GAP = 16
local SEAL, SEAL_DY = 27, 1
local MORE_H = 18
local CHAT_GAP = 14
local INSTANCE_LINES = 11
local BOSS_H, BOSS_HEAD_H, BOSS_GAP = 25, 27, 10
local BOSS_ICON, BOSS_FONT = 42, 14
local ENCOUNTER_CRITERION = 165
local READY_TEXT = QUEST_WATCH_QUEST_READY or "Ready for turn-in"
local FAILED_TEXT = "Failed"
local NOOP = {}

local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(f, ...)
    if ok then return a, b, c, d end
end

local function CleanObjective(text)
    if type(text) ~= "string" then return "" end
    local t = text:gsub("^%s*%d+%s*/%s*%d+%s*", ""):gsub(":?%s*%d+%s*/%s*%d+%s*$", "")
    t = t:gsub("%s*%(?%d+%s*%%%)?%s*$", "")
    return t ~= "" and t or text
end

local book, timers = {}, nil

local function LogInfo(i)
    local info = book[i]
    if info == nil then
        info = Call(C_QuestLog.GetInfo, i) or false
        book[i] = info
    end
    return info or nil
end

local function Header(logIndex)
    for i = (logIndex or 0) - 1, 1, -1 do
        local info = LogInfo(i)
        if info and info.isHeader then return info.title end
    end
end

local function QuestZone(id, logIndex)
    local mapID = Call(GetQuestUiMapID, id)
    if mapID and mapID ~= 0 and C_Map then
        local info = Call(C_Map.GetMapInfo, mapID)
        if info and info.name and info.name ~= "" then return info.name end
    end
    return Header(logIndex) or GetZoneText and GetZoneText() or ""
end

local function Questie()
    local q = M.Questie
    return q and q.On() and q or nil
end

local function Guide()
    local api = _G.WaypointUIAPI
    local nav = type(api) == "table" and api.Navigation
    return type(nav) == "table" and type(nav.NewUserNavigation) == "function" and nav or nil
end

local function Path()
    local api = _G.PathlabAPI
    return type(api) == "table" and type(api.SetGoal) == "function" and type(api.GetGoal) == "function" and api or nil
end

local route = {}

local function Routed(id)
    local path = route.id == id and Path()
    local goal = path and Call(path.GetGoal)
    return type(goal) == "table" and goal.id == route.goal
end

local function Flag(id) return "GonkastUI_Quest" .. id end

M.HasSpots = function() return (Guide() or Path()) and Questie() and true or false end

M.Pointed = function(id, task)
    local nav = Guide()
    if not (nav or Path()) then return false end
    if not task and Questie() then return nav and Call(nav.IsUserNavigationFlagged, Flag(id)) == true or Routed(id) end
    return C_SuperTrack ~= nil and Call(C_SuperTrack.GetSuperTrackedQuestID) == id
end

M.CanPoint = function(task)
    local q = not task and Questie()
    if q and q.CanPoint() then return "TomTom arrow" end
    if not (q or C_SuperTrack) then return end
    return Guide() and "waypoint" or Path() and "route" or nil
end

M.Point = function(id, title, task)
    local q = not task and Questie()
    if q and q.CanPoint() then return q.Point(id) end
    local nav, path = Guide(), Path()
    if not (nav or path) then return false end
    local on = M.Pointed(id, task)
    if not q then
        if C_SuperTrack then Call(C_SuperTrack.SetSuperTrackedQuestID, on and 0 or id) end
        return true
    end
    if on then
        local mine = Routed(id)
        if nav and Call(nav.IsUserNavigationFlagged, Flag(id)) then Call(nav.ClearUserNavigation, nil, true) end
        if mine then Call(path.ClearGoal, route.goal) end
        route.id, route.goal = nil, nil
        return true
    end
    local map, x, y, name = q.Spot(id)
    local set = map and nav and Call(nav.NewUserNavigation, { name = name or title, mapID = map, x = x, y = y, flags = Flag(id) })
    if map and path then
        local went, goal = Call(path.SetGoal, map, x / 100, y / 100, name or title)
        if went then set, route.id, route.goal = true, id, goal end
    end
    if not set and UIErrorsFrame then UIErrorsFrame:AddMessage("No waypoint for this quest", 1, 0.82, 0) end
    return set and true or false
end

local function QuestTimer(id)
    timers = timers or Call(C_QuestLog.GetQuestTimers) or NOOP
    for _, t in ipairs(timers) do
        if t.questID == id and API.IsSafeNumber(t.questTimer) then return t.questTimer end
    end
end

local function Entry(id, task)
    local CQ = C_QuestLog
    local title = Call(CQ.GetTitleForQuestID, id)
    if task and (not title or title == "") then title = Call((C_TaskQuest or NOOP).GetQuestInfoByQuestID, id) end
    if not title or title == "" then return end
    local e = { id = id, title = title, objectives = {}, have = 0, need = 0 }
    e.logIndex = Call(CQ.GetLogIndexForQuestID, id)
    e.failed = Call(CQ.IsFailed, id) and true or false
    e.ready = not e.failed and (Call(CQ.ReadyForTurnIn, id) or Call(CQ.IsComplete, id)) and true or false
    e.task = task
    e.group = task == "world" and "World quests" or task and "Bonus objectives" or Header(e.logIndex) or QuestZone(id)
    local objs = Call(CQ.GetQuestObjectives, id)
    if type(objs) == "table" then
        for _, o in ipairs(objs) do
            if o and o.text and o.text ~= "" then
                local ob = { text = CleanObjective(o.text), done = o.finished and true or false }
                if o.type == "progressbar" then
                    ob.cur, ob.max = Call(GetQuestProgressBarPercent, id) or 0, 100
                else
                    ob.cur, ob.max = o.numFulfilled or 0, math.max(1, o.numRequired or 1)
                end
                if ob.done then ob.cur = ob.max end
                e.have, e.need = e.have + math.min(ob.cur, ob.max), e.need + ob.max
                e.objectives[#e.objectives + 1] = ob
                if not ob.done and not e.next then e.next = ob end
            end
        end
    end
    local info = e.logIndex and LogInfo(e.logIndex)
    local QC = Enum and Enum.QuestClassification or NOOP
    local cls = Call((C_QuestInfoSystem or NOOP).GetQuestClassification, id)
    if e.ready then e.kind = "ready"
    elseif task then e.kind = "world"
    elseif (QC.Campaign and cls == QC.Campaign) or Call((C_CampaignInfo or NOOP).IsCampaignQuest, id) then e.kind = "camp"
    elseif (info and info.frequency and info.frequency ~= 0) or (QC.Recurring and cls == QC.Recurring) then e.kind = "daily"
    else e.kind = "norm" end
    local left = not task and QuestTimer(id)
    if left then e.extra = { { text = "Time left", ends = GetTime() + left } } end
    local q = not task and Questie()
    if q then q.Fill(e) end
    return e
end

local function Str(v) return API.IsSafeString(v) and v ~= "" and v or nil end
local function Num(v) return API.IsSafeNumber(v) and v or nil end
local function Yes(v) return API.IsSafeBool(v) and v end

local function Clock(t)
    local over = t < 0
    t = math.floor(math.abs(t))
    local s = t >= 3600 and ("%d:%02d:%02d"):format(t / 3600, t / 60 % 60, t % 60) or ("%d:%02d"):format(t / 60, t % 60)
    return over and "+" .. s or s
end

local function AddObjective(e, ob)
    e.have = e.have + (ob.done and 1 or math.min(1, ob.cur / math.max(1, ob.max)))
    e.need = e.need + 1
    e.objectives[#e.objectives + 1] = ob
    if not ob.done and not e.next then e.next = ob end
end

local function BossName(c, ob)
    if ob.max ~= 1 or ob.pct or ob.ends then return end
    local name = ob.text:match("^(.-)%s+[Dd]efeated%.?$")
    if name and name ~= "" then return name end
    return Num(c.criteriaType) == ENCOUNTER_CRITERION and ob.text or nil
end

local function AddCriterion(e, c)
    local text = type(c) == "table" and Str(c.description)
    if not text then return end
    local ob = { text = text, done = Yes(c.completed), failed = Yes(c.failed), cur = 0, max = 1 }
    if Yes(c.isWeightedProgress) then
        ob.cur, ob.max, ob.pct = Num(c.quantity) or 0, 100, true
    elseif not Yes(c.isFormatted) then
        ob.cur, ob.max = Num(c.quantity) or 0, math.max(1, Num(c.totalQuantity) or 1)
    end
    local long, gone = Num(c.duration), Num(c.elapsed)
    if long and gone and long > 0 and gone <= long and not ob.done and not ob.failed then
        ob.ends = GetTime() + long - gone
    end
    ob.boss = BossName(c, ob)
    AddObjective(e, ob)
end

local TOP_SET, BOTTOM_SET = 514, 252

local function ReadWidgets(e, set)
    local W, T = C_UIWidgetManager, Enum and Enum.UIWidgetVisualizationType
    if not (W and T and Num(set) and set ~= 0) then return end
    for _, w in ipairs(Call(W.GetAllWidgetsBySetID, set) or NOOP) do
        local id, t = w.widgetID, w.widgetType
        local delve = t == T.ScenarioHeaderDelves
        local i = delve and Call(W.GetScenarioHeaderDelvesWidgetVisualizationInfo, id)
            or t == T.ScenarioHeaderCurrenciesAndBackground and Call(W.GetScenarioHeaderCurrenciesAndBackgroundWidgetVisualizationInfo, id)
            or t == T.ScenarioHeaderTimer and Call(W.GetScenarioHeaderTimerWidgetVisualizationInfo, id)
            or t == T.StatusBar and Call(W.GetStatusBarWidgetVisualizationInfo, id)
            or t == T.IconAndText and Call(W.GetIconAndTextWidgetVisualizationInfo, id)
        if type(i) == "table" and Num(i.shownState or i.state) ~= 0 then
            if delve then
                e.title = Str(i.headerText) or e.title
                local tier = Str(i.tierText)
                if tier then e.sub = tier:match("^%d+$") and "Tier " .. tier or tier end
            end
            for _, c in ipairs(type(i.currencies) == "table" and i.currencies or NOOP) do
                local count = Str(c.text) or (Num(c.text) and tostring(c.text))
                if count then
                    local icon = Num(c.iconFileID)
                    local label = (Str(c.tooltip) or Str(c.leadingText) or ""):match("^[^\n]*")
                    e.extra[#e.extra + 1] = { text = (icon and "|T" .. icon .. ":0|t " or "") .. label, count = count }
                end
            end
            if t == T.ScenarioHeaderTimer and Num(i.timerValue) then
                e.extra[#e.extra + 1] = { text = Str(i.headerText) or "Time left", ends = GetTime() + i.timerValue }
            elseif t == T.StatusBar and Num(i.barValue) and Num(i.barMax) and i.barMax > 0 then
                local low = Num(i.barMin) or 0
                AddObjective(e, { text = Str(i.text) or Str(i.overrideBarText) or "Progress", pct = true,
                    cur = (i.barValue - low) / math.max(1, i.barMax - low) * 100, max = 100, done = false })
            elseif t == T.IconAndText and Str(i.text) then
                e.extra[#e.extra + 1] = { text = i.text }
            end
        end
    end
end

local EXIT = 22
local HOSTS = { "UIWidgetBelowMinimapContainerFrame", "UIWidgetTopCenterContainerFrame" }

local function ReadExit(id)
    local i = Call(C_UIWidgetManager.GetButtonHeaderWidgetVisualizationInfo, id)
    if type(i) ~= "table" or Num(i.shownState) == 0 or type(i.buttons) ~= "table" or #i.buttons ~= 1 then return end
    local b, K = i.buttons[1], Enum.UIWidgetButtonIconType or NOOP
    if not (Num(b.spellID) and b.icon ~= nil and (b.icon == K.Exit or b.icon == K.RedX)) then return end
    return { id = id, spell = b.spellID, text = Str(i.headerText) or "Leave", tip = Str(b.tooltip) or Str(i.tooltip), on = Num(b.enabledState) ~= 0 }
end

local function FindExit()
    local W, T = C_UIWidgetManager, Enum and Enum.UIWidgetVisualizationType
    if not (W and T and T.ButtonHeader) then return end
    local step = C_Scenario and C_Scenario.GetStepInfo and select(13, pcall(C_Scenario.GetStepInfo))
    for _, set in ipairs({ Num(step) or 0, Num(Call(W.GetObjectiveTrackerWidgetSetID)) or 0, Num(Call(W.GetBelowMinimapWidgetSetID)) or 0,
                           Num(Call(W.GetTopCenterWidgetSetID)) or 0, TOP_SET, BOTTOM_SET }) do
        for _, w in ipairs(set ~= 0 and Call(W.GetAllWidgetsBySetID, set) or NOOP) do
            local exit = w.widgetType == T.ButtonHeader and ReadExit(w.widgetID)
            if exit then return exit end
        end
    end
end

local function WorldTimer(e, challenge)
    local ids = { pcall(GetWorldElapsedTimers) }
    local K = Enum and Enum.WorldElapsedTimerTypes or NOOP
    for n = 2, ids[1] and #ids or 0 do
        local id = ids[n]
        local _, _, kind = Call(GetWorldElapsedTime, id)
        local limit
        if kind and kind == K.ChallengeMode and challenge then
            local map = Call(C_ChallengeMode.GetActiveChallengeMapID)
            if map then _, _, limit = Call(C_ChallengeMode.GetMapUIInfo, map) end
        elseif kind and kind == K.ProvingGround then
            local _, wave, waves, long = Call(C_Scenario.GetProvingGroundsInfo)
            limit = Num(long) and long > 0 and long or nil
            if Num(wave) then
                e.extra[#e.extra + 1] = { text = "Wave", count = (Num(waves) and waves > 0) and wave .. "/" .. waves or tostring(wave) }
            end
        end
        if Num(limit) then
            e.extra[#e.extra + 1] = { text = "Time left", left = function()
                local _, gone = Call(GetWorldElapsedTime, id)
                return Num(gone) and limit - gone
            end }
            return
        end
    end
end

local function Scenario()
    local CS, CI = C_Scenario, C_ScenarioInfo
    if not (CS and CS.GetInfo and CS.GetStepInfo) then return end
    local ok, name, stage, stages, flags, _, _, _, _, _, kind = pcall(CS.GetInfo)
    stage, stages = Num(stage), Num(stages)
    if not (ok and stage and stages and stages > 0) then return end
    local okS, step, desc, count, _, _, _, _, _, _, weight, _, set = pcall(CS.GetStepInfo)
    if not okS then return end
    step, desc = Str(step), Str(desc)
    local e = { scenario = true, kind = "norm", title = Str(name) or step or "", objectives = {}, extra = {}, have = 0, need = 0 }
    local challenge = kind ~= nil and kind == LE_SCENARIO_TYPE_CHALLENGE_MODE
    local inside = GetInstanceInfo and select(2, GetInstanceInfo())
    e.key = challenge or inside == "party"
    if challenge then
        local level = Call(C_ChallengeMode.GetActiveKeystoneInfo)
        e.sub = Num(level) and level > 0 and "Mythic +" .. level or "Mythic+"
    else
        local plain = Num(flags) and SCENARIO_FLAG_SUPRESS_STAGE_TEXT and bit.band(flags, SCENARIO_FLAG_SUPRESS_STAGE_TEXT) ~= 0
        local own = step ~= e.title and step or nil
        if stages > 1 and stage <= stages and not plain then
            e.sub = ("Stage %d/%d"):format(stage, stages) .. (own and "  " .. own or "")
        else
            e.sub = own
        end
        if not e.sub and GetInstanceInfo then
            local _, place, _, difficulty = GetInstanceInfo()
            if place == "party" or place == "raid" then e.sub = Str(difficulty) end
        end
        e.desc = desc
    end
    WorldTimer(e, challenge)
    if challenge then
        local dead, lost = Call(C_ChallengeMode.GetDeathCount)
        if Num(dead) and dead > 0 then
            e.extra[#e.extra + 1] = { text = "Deaths", count = dead .. (Num(lost) and lost > 0 and "  +" .. Clock(lost) or "") }
        end
    end
    if stage > stages then
        e.ready, e.kind, e.doneText, e.desc = true, "ready", "Completed", nil
    elseif Num(weight) then
        AddObjective(e, { text = desc or step or "Progress", cur = weight, max = 100, pct = true, done = weight >= 100 })
        e.desc = nil
    elseif CI and CI.GetCriteriaInfo then
        for i = 1, Num(count) or 0 do AddCriterion(e, Call(CI.GetCriteriaInfo, i)) end
    end
    for _, s in ipairs({ set or 0, TOP_SET, BOTTOM_SET }) do ReadWidgets(e, s) end
    if e.desc and (e.desc == e.title or e.desc == step or (#e.objectives == 1 and e.desc == e.objectives[1].text)) then e.desc = nil end

    local bonus = {}
    for _, id in ipairs(Call(CS.GetBonusSteps) or NOOP) do
        local okB, title, about, n, failed, _, _, show = pcall(CS.GetStepInfo, id)
        if okB and Yes(show) and not Yes(failed) and CI and CI.GetCriteriaInfoByStep then
            local b = { scenario = true, kind = "world", title = Str(title) or Str(about) or "Bonus objective",
                group = "Bonus objectives", near = true, objectives = {}, have = 0, need = 0 }
            for i = 1, Num(n) or 0 do AddCriterion(b, Call(CI.GetCriteriaInfoByStep, id, i)) end
            if b.next then bonus[#bonus + 1] = b end
        end
    end
    return e, bonus
end

local MICRO = Enum and Enum.UIMapType and Enum.UIMapType.Micro or 5

local function ZoneOf(map)
    local info = Num(map) and map ~= 0 and C_Map and Call(C_Map.GetMapInfo, map) or nil
    if info and info.mapType == MICRO and (info.parentMapID or 0) ~= 0 then return info.parentMapID end
    return info and map or nil
end

local function Here()
    if M.db.profile.zone == false then return end
    return { name = Str(Call(GetRealZoneText)), map = ZoneOf(C_Map and Call(C_Map.GetBestMapForUnit, "player")) }
end

local function InZone(here, id, logIndex)
    if here.map and ZoneOf(Call(GetQuestUiMapID, id)) == here.map then return 2 end
    return here.name and Header(logIndex) == here.name and 1 or nil
end

local function Dropped(id)
    local q = Questie()
    return M.memo.off[id] or q and q.Dropped(id) or false
end

local function Away(e)
    if e.dist then return e.dist end
    local square, reach = Call(C_QuestLog.GetDistanceSqToQuest, e.id)
    return reach and Num(square) and math.sqrt(square) or math.huge
end

local function Main(list, id)
    local own, best, far = M.memo.own, nil, nil
    local mine = own and own.id == id
    for _, e in ipairs(list) do
        if e.here and e.id == id then
            if mine then own.been = true end
            return id
        end
    end
    if mine and not own.been then return id end
    for _, e in ipairs(list) do
        if e.here and not e.failed then
            if e.id == M.main then return e.id end
            local d = Away(e)
            if not best or e.here > best.here or e.here == best.here and d < far then best, far = e, d end
        end
    end
    M.main = best and best.id
    return M.main or id
end

local function Untrack(e)
    if e.task then return Call(C_QuestLog.RemoveWorldQuestWatch, e.id) end
    M.memo.off[e.id] = true
    Call(C_QuestLog.RemoveQuestWatch, e.id)
    M:Refresh()
end

local function Remember(self)
    local memo = self.db.char or {}
    memo.off = memo.off or {}
    self.memo = memo
    if not (C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID) then return end
    hooksecurefunc(C_SuperTrack, "SetSuperTrackedQuestID", function(id)
        local now = GetTime()
        if not Num(id) or id == 0 then
            memo.own = nil
        elseif not (self.taken == id and self.takenAt == now) then
            memo.own, self.ownAt = { id = id }, now
        end
    end)
end

local function Note(self, event, id, added)
    local memo = self.memo
    if not Num(id) then return end
    if event == "QUEST_ACCEPTED" then
        memo.off[id] = nil
        self.taken, self.takenAt = id, GetTime()
        if memo.own and memo.own.id == id and self.ownAt == self.takenAt then memo.own = nil end
    elseif event == "QUEST_WATCH_LIST_CHANGED" then
        if added then memo.off[id] = nil
        elseif added == false and not (self.Questie and self.Questie.Keeps()) and Call(C_QuestLog.GetLogIndexForQuestID, id) then memo.off[id] = true end
    elseif event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN" then
        memo.off[id] = nil
        if memo.own and memo.own.id == id then memo.own = nil end
    end
end

local function Collect()
    local list, seen = {}, {}
    local CQ = C_QuestLog
    wipe(book)
    timers = nil
    for i = 1, (Call(CQ.GetNumQuestWatches) or 0) do
        local id = Call(CQ.GetQuestIDForQuestWatchIndex, i)
        if id and not seen[id] then
            seen[id] = true
            local e = Entry(id)
            if e then list[#list + 1] = e end
        end
    end
    local q = Questie()
    for i = 1, q and Call(CQ.GetNumQuestLogEntries) or 0 do
        local info = LogInfo(i)
        local id = info and not info.isHeader and info.questID
        if id and not seen[id] and q.Tracks(id) then
            seen[id] = true
            local e = Entry(id)
            if e then list[#list + 1] = e end
        end
    end
    local here = Here()
    for i = 1, here and Call(CQ.GetNumQuestLogEntries) or 0 do
        local info = LogInfo(i)
        local id = info and not (info.isHeader or info.isHidden or info.isTask or info.isBounty) and info.questID
        if id and not seen[id] and not Dropped(id) and InZone(here, id, i) then
            seen[id] = true
            local e = Entry(id)
            if e then list[#list + 1] = e end
        end
    end
    for _, e in ipairs(here and list or NOOP) do
        e.here = InZone(here, e.id, e.logIndex)
        if e.here then e.group = here.name or e.group end
    end
    local function Task(id, near)
        if not id or seen[id] then return end
        seen[id] = true
        local e = Entry(id, Call(CQ.IsWorldQuest, id) and "world" or "bonus")
        if e then e.near = near; list[#list + 1] = e end
    end
    for _, id in ipairs(Call(GetTasksTable) or NOOP) do
        if Call(GetTaskInfo, id) then Task(id, true) end
    end
    for i = 1, (Call(CQ.GetNumWorldQuestWatches) or 0) do Task(Call(CQ.GetQuestIDForWorldQuestWatchIndex, i)) end
    local instance, bonus = Scenario()
    local focusID = C_SuperTrack and Call(C_SuperTrack.GetSuperTrackedQuestID)
    local focus
    if here then focusID = Main(list, focusID) end
    if focusID and focusID ~= 0 then
        for i, e in ipairs(list) do
            if e.id == focusID then focus = table.remove(list, i) break end
        end
        if not focus and Call(CQ.GetLogIndexForQuestID, focusID) then focus = Entry(focusID) end
    end
    focus = focus or table.remove(list, 1)
    if not (focus or instance) then return nil, list end
    local focusGroup = focus and focus.group
    if instance then
        if focus then focus.first = true; table.insert(list, 1, focus) end
        for i, b in ipairs(bonus) do table.insert(list, i, b) end
        focus = instance
    end
    local order, n = { [focusGroup or ""] = 0 }, 0
    local zone = Str(Call(GetRealZoneText))
    if zone then order[zone] = -1 end
    if q and M.db.profile.nearest then
        table.sort(list, function(a, b)
            if (a.dist or math.huge) ~= (b.dist or math.huge) then return (a.dist or math.huge) < (b.dist or math.huge) end
            return a.title < b.title
        end)
        wipe(order)
    end
    for i, e in ipairs(list) do
        local g = e.group or ""
        if not order[g] then n = n + 1; order[g] = n end
        e.sort = (e.near and -3 or e.first and -2 or order[g]) * 1000 + i
    end
    table.sort(list, function(a, b) return a.sort < b.sort end)
    return focus, list
end

local function Text(parent, name, dy, color, width, dx, font)
    local e = C.Get(name)
    if not e then return end
    local fs = parent:CreateFontString(nil, "OVERLAY")
    local size = font or e.font or 11
    C.StyleText(fs, size)
    C.Paint(fs, color or "text")
    fs:SetWordWrap(false)
    local align = e.align or "LEFT"
    fs:SetJustifyH(align)
    fs:SetJustifyV("TOP")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", e.x + (dx or 0) - (parent.canvasX or 0),
        -(e.y + (dy or 0) - (parent.canvasY or 0) + size * 0.1))
    local w = width or ((e.w and e.w > 0) and e.w)
    if w then fs:SetWidth(w) end
    return fs
end

local pixelFns = {}
local function OnPixel(frame, fn)
    local function run()
        local scale = frame:GetEffectiveScale()
        local unit = PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor() or 1
        fn(unit / (scale > 0 and scale or 1))
    end
    pixelFns[#pixelFns + 1] = run
    run()
end

local function GoldLine(parent)
    local back = parent:CreateTexture(nil, "ARTWORK", nil, 0)
    back:SetTexture("Interface\\Buttons\\WHITE8X8")
    local line = parent:CreateTexture(nil, "ARTWORK", nil, 1)
    line:SetTexture("Interface\\Buttons\\WHITE8X8")
    OnPixel(parent, function(px)
        line:SetHeight(px * 1.25)
        back:SetPoint("TOPLEFT", line, "TOPLEFT", -px, px)
        back:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", px, -px)
    end)
    for _, t in ipairs({ line, back }) do
        if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
    end
    line:SetGradient("HORIZONTAL", CreateColor(LINE[1], LINE[2], LINE[3], 0.95), CreateColor(LINE[1], LINE[2], LINE[3], 0))
    back:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0.55), CreateColor(0, 0, 0, 0))
    return line, back
end

M.GoldLine = GoldLine

local function Green(fs) fs:SetTextColor(TINT.ready[1], TINT.ready[2], TINT.ready[3]) end
local function Red(fs) fs:SetTextColor(FAILED[1], FAILED[2], FAILED[3]) end

local KEY_SIZE = 1.18
local function Gem(parent, x, y, w, h)
    local t = parent:CreateTexture(nil, "ARTWORK", nil, 3)
    t:SetTexture(C.SkinFile("fx\\gem_seal"))
    C.Place(t, nil, parent, { x = x, y = y, w = w, h = h })
    return t
end

local function Tint(tex, kind)
    if not tex then return end
    local c = TINT[kind] or TINT.norm
    tex:SetVertexColor(c[1], c[2], c[3])
end

local function Seal(parent, e)
    local t = parent:CreateTexture(nil, "ARTWORK", nil, 3)
    C.Place(t, nil, parent, { x = e.x + (e.w - SEAL) / 2, y = e.y + (e.h - SEAL) / 2 + SEAL_DY, w = SEAL, h = SEAL })
    t.shadow = C.IconShadow(parent, t)
    return t
end

local function SetSeal(tex, kind, key)
    if not tex then return end
    tex:SetTexture(ns.Icons[key and "key" or "seal_" .. (TINT[kind] and kind or "norm")])
end

local function FitTitle(fs, text, size)
    fs:SetText(text)
    local width = fs.fitWidth
    for s = size, math.min(size, TITLE_MIN), -1 do
        C.StyleText(fs, s)
        local ok, w = pcall(fs.GetUnboundedStringWidth, fs)
        if not (ok and width and type(w) == "number") or w <= width then return end
    end
end

local function HitBox(parent, x0, y0, x1, y1)
    local b = CreateFrame("Button", nil, parent)
    C.Place(b, nil, parent, { x = x0, y = y0, w = x1 - x0, h = y1 - y0 })
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetFrameLevel(parent:GetFrameLevel() + 5)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    C.ApplyTexture(hl, "fx/row_glow")
    hl:SetVertexColor(1, 0.80, 0.45, 0.13)
    hl:SetBlendMode("ADD")
    hl:SetPoint("TOPLEFT", b, "TOPLEFT", -26, 6)
    hl:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 26, -6)
    local shade = parent:CreateTexture(nil, "BACKGROUND", nil, -6)
    C.ApplyTexture(shade, "fx/row_glow")
    shade:SetVertexColor(0, 0, 0, 0.45)
    shade:SetAllPoints(hl)
    shade:Hide()
    b.shade = shade
    return b
end

local function HookShade(b)
    b:HookScript("OnEnter", function(self) self.shade:Show() end)
    b:HookScript("OnLeave", function(self) self.shade:Hide() end)
    b:HookScript("OnHide", function(self) self.shade:Hide() end)
end

local function OpenOnMap(id)
    if InCombatLockdown() or not id then return end
    if ns.Pad and ns.Pad.Native() and C_Map.OpenWorldMap then
        Call(C_QuestLog.SetSelectedQuest, id)
        local map = Call(GetQuestUiMapID, id)
        Call(C_Map.OpenWorldMap, map and map ~= 0 and map or Call(C_Map.GetBestMapForUnit, "player"))
    elseif type(QuestMapFrame_OpenToQuestDetails) == "function" then
        Call(QuestMapFrame_OpenToQuestDetails, id)
    else
        Call(ToggleQuestLog)
    end
end

local function OnRowClick(btn, mouse)
    local e = btn.entry
    if not e or e.scenario then return end
    local q = not e.task and Questie()
    if IsShiftKeyDown() then
        Untrack(e)
    elseif IsAltKeyDown() and M.CanShare(e) then
        Call(QuestUtil.ShareQuest, e.id)
    elseif IsControlKeyDown() and M.CanPoint(e.task) then
        M.Point(e.id, e.title, e.task)
    elseif mouse == "RightButton" then
        if q and q.Menu(e.id) then
            GameTooltip:Hide()
        elseif C_SuperTrack then Call(C_SuperTrack.SetSuperTrackedQuestID, e.id) end
    elseif e.task then
        local map = Call((C_TaskQuest or NOOP).GetQuestZoneID, e.id)
        if map and not InCombatLockdown() then Call(C_Map.OpenWorldMap or OpenWorldMap, map) end
    elseif not (q and q.ShowOnMap(e.id)) then
        OpenOnMap(e.id)
    end
end

local function Watched(b)
    return C_SuperTrack and Call(C_SuperTrack.GetSuperTrackedQuestID) == b.entry.id
end

local function QuestRow(b) return b.entry and b.entry.id and not b.entry.scenario and true or false end

local function RowMenu(b)
    local e = b.entry
    local q = not e.task and Questie()
    GameTooltip:Hide()
    if q and q.Menu(e.id, b) then return end
    ns.Pad.Menu(b, function(_, root)
        root:CreateTitle(e.title)
        local point = M.CanPoint(e.task)
        if point then
            local text = point ~= "TomTom arrow" and M.Pointed(e.id, e.task) and "Clear " .. point or point
            root:CreateButton((text:gsub("^%l", string.upper)), function() M.Point(e.id, e.title, e.task) end)
        end
        if M.CanShare(e) then
            root:CreateButton("Share quest", function() Call(QuestUtil.ShareQuest, e.id) end)
        end
        local link = Str(Call(GetQuestLink, e.id))
        if link then
            root:CreateButton("Link in chat", function() ns.Pad.ToChat(link) end)
        end
        root:CreateButton("Untrack", function() Untrack(e) end)
    end)
end

local ROW_KEYS = {
    PAD1 = {
        when = function(b) return C_SuperTrack and QuestRow(b) end,
        says = function(b) return Watched(b) and "Unfocus" or "Focus" end,
        run = function(b)
            Call(C_SuperTrack.SetSuperTrackedQuestID, Watched(b) and 0 or b.entry.id)
            M:Repaint()
            ns.Pad.Go(M.header.button)
        end,
    },
    PAD3 = {
        when = QuestRow,
        says = function(b) return not b.entry.task and Questie() and "Show on map" or "Open" end,
        run = function(b) OnRowClick(b, "LeftButton") end,
        click = function(b) return ns.Blizzard.Cover(b) end,
    },
    PAD4 = { when = QuestRow, says = "Options", run = RowMenu },
}

local QUEST_LISTS = { "QuestObjectiveTracker", "CampaignQuestObjectiveTracker" }
local TASK_LISTS = { "WorldQuestObjectiveTracker" }

local function RealHeader(btn)
    local e = btn.entry
    if not e or e.scenario or not e.task and Questie() then return end
    for _, name in ipairs(e.task and TASK_LISTS or QUEST_LISTS) do
        local list = _G[name]
        local block = list and Call(list.GetExistingBlock, list, e.id)
        if block and block.HeaderButton then return block.HeaderButton end
    end
end

local OnWheel, Queue

local function OnRowEnter(btn)
    local e = btn.entry
    if not e then return end
    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
    GameTooltip:AddLine((e.level or "") .. e.title, 1, 0.82, 0)
    for _, ob in ipairs(e.objectives) do
        local c = ob.done and 0.5 or 1
        local count = ob.pct and (" %d%%"):format(ob.cur) or (ob.max and ob.max > 1) and (" " .. ob.cur .. "/" .. ob.max) or ""
        GameTooltip:AddLine("- " .. ob.text .. count, c, c, c)
    end
    if e.ready then
        local c = C.Color("ready")
        GameTooltip:AddLine(e.doneText or READY_TEXT, c[1], c[2], c[3])
    end
    if e.failed then GameTooltip:AddLine(FAILED_TEXT, FAILED[1], FAILED[2], FAILED[3]) end
    if e.scenario then GameTooltip:Show() return end
    M.MatesTip(e)
    local left = e.task and Num(Call((C_TaskQuest or NOOP).GetQuestTimeLeftMinutes, e.id))
    if left and left > 0 then
        local text = left >= 1440 and ("%dd %dh"):format(left / 1440, left / 60 % 24)
            or left >= 60 and ("%dh %dm"):format(left / 60, left % 60) or ("%dm"):format(left)
        GameTooltip:AddLine("Time left: " .. text, 0.75, 0.75, 0.75)
    end
    if e.place then
        GameTooltip:AddLine((e.ready and "Turn in: " or "Nearest: ") .. e.place .. (e.placeZone and ", " .. e.placeZone or "")
            .. (e.away and "  (" .. e.away .. ")" or ""), 0.75, 0.75, 0.75, true)
    end
    GameTooltip:AddLine(" ")
    local q = not e.task and Questie()
    local point = M.CanPoint(e.task)
    GameTooltip:AddLine((q and "Click: show on map  -  Right-click: Questie menu  -  " or "Click: open quest  -  Right-click: focus  -  ")
        .. (point and "Ctrl+click: " .. (point ~= "TomTom arrow" and M.Pointed(e.id, e.task) and "clear " .. point or point) .. "  -  " or "")
        .. (M.CanShare(e) and "Alt+click: share with your group  -  " or "") .. "Shift+click: untrack  -  Wheel: next quests", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local ITEM_HEAD, ITEM_ROW = 30, 24

local function ItemInfo(e)
    if not (e and e.logIndex) or type(GetQuestLogSpecialItemInfo) ~= "function" then return end
    local ok, link, tex, charges, showWhenComplete = pcall(GetQuestLogSpecialItemInfo, e.logIndex)
    if not (ok and link and tex) then return end
    if e.ready and not showWhenComplete then return end
    return link, tex, charges
end

local function ItemOnEnter(b)
    if not b.logIndex then return end
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    if GameTooltip.SetQuestLogSpecialItem then
        pcall(GameTooltip.SetQuestLogSpecialItem, GameTooltip, b.logIndex)
    elseif b.link then
        GameTooltip:SetHyperlink(b.link)
    end
    GameTooltip:Show()
end

local function MakeItemButton(parent, i)
    local b = CreateFrame("Button", "GonkastUIQuestItem" .. i, parent, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "item")
    b:SetFrameLevel(parent:GetFrameLevel() + 20)
    b:Hide()
    local frameKey = "skin/04_square_frame"
    local _, _, _, _, _, t = C.Texture(frameKey)
    local icon = b:CreateTexture(nil, "ARTWORK")
    if t and t.rect then
        local r = t.rect
        icon:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
        b.rect = r
    else
        icon:SetAllPoints(b)
    end
    b.icon = icon
    local frame = b:CreateTexture(nil, "OVERLAY")
    frame:SetAllPoints(b)
    C.ApplyTexture(frame, frameKey)
    b.frameTex = frame
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints(icon)
    b.count = b:CreateFontString(nil, "OVERLAY", nil, 2)
    C.StyleText(b.count, 13)
    C.Paint(b.count, "text")
    b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(icon)
    hl:SetColorTexture(1, 0.85, 0.5, 0.2)
    b:SetScript("OnEnter", ItemOnEnter)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

local function SizeItemButton(b, size)
    b:SetSize(size, size)
    local r = b.rect
    if r then
        b.icon:ClearAllPoints()
        b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", r.x * size, -r.y * size)
        b.icon:SetSize(r.w * size, r.h * size)
        local u, v = 0.42, 0.42
        if r.w > r.h then v = v * r.h / r.w else u = u * r.w / r.h end
        b.icon:SetTexCoord(0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v)
    else
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
end

local function MoreItems(self)
    for i = self.items[0] and #self.items + 1 or 0, #self.rows do
        local b = MakeItemButton(self.group, i)
        SizeItemButton(b, i == 0 and ITEM_HEAD or ITEM_ROW)
        self.items[i] = b
    end
end

local function BuildItems(self, geo)
    self.itemGeo = geo
    self.items = {}
    MoreItems(self)
    local acc = 0
    self.group:HookScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.2 then return end
        acc = 0
        if self.floor and not self.paused and self.holder:IsShown() and math.abs(self.measure(self) - self.floor) > 1 then
            Queue(self)
        end
        for _, b in pairs(self.items) do
            if b:IsShown() and b.logIndex then
                local ok, inRange = pcall(IsQuestLogSpecialItemInRange, b.logIndex)
                local far = ok and inRange == 0
                b.icon:SetVertexColor(far and 0.9 or 1, far and 0.3 or 1, far and 0.3 or 1)
            end
        end
    end)
end

local function ItemCooldown(b)
    if type(GetQuestLogSpecialItemCooldown) ~= "function" then return end
    local ok, start, duration, enable = pcall(GetQuestLogSpecialItemCooldown, b.logIndex)
    if ok and start and duration and duration > 0 and enable ~= 0 then
        b.cd:SetCooldown(start, duration)
    else
        b.cd:Clear()
    end
end

local function UpdateItemCooldowns(self)
    for _, b in pairs(self.items or NOOP) do
        if b.logIndex and b:IsShown() then
            local link, _, charges = ItemInfo(b)
            if link then b.count:SetText((charges and charges > 1) and charges or "") end
            ItemCooldown(b)
        end
    end
end

local function UpdateItems(self, slots, shift)
    if not self.items then return end
    local geo = self.itemGeo
    local inCombat = InCombatLockdown()
    if inCombat then self.itemsPending = true else MoreItems(self) end
    for i, b in pairs(self.items) do
        local e = slots and slots[i]
        local link, tex, charges = ItemInfo(e)
        if inCombat then
            local same = e and b.questID == e.id
            b:SetAlpha((b:IsShown() and same) and 1 or 0)
            if same and charges then b.count:SetText(charges > 1 and charges or "") end
        else
            if link then
                local size = i == 0 and ITEM_HEAD or ITEM_ROW
                local y
                if i == 0 then
                    y = geo.headY - size / 2
                else
                    y = (self.rowTop and self.rowTop[i] or 0) + geo.rowMid + shift - size / 2
                end
                C.Place(b, nil, self.group, { x = geo.x, y = y, w = size, h = size })
                b:SetAttribute("item", link)
                b.icon:SetTexture(tex)
                b.count:SetText((charges and charges > 1) and charges or "")
                b.questID, b.logIndex, b.link = e.id, e.logIndex, link
                b:SetAlpha(1)
                b:Show()
            else
                b:Hide()
                b.questID, b.logIndex, b.link = nil, nil, nil
            end
        end
        if link and b.logIndex then ItemCooldown(b) end
    end
    if not inCombat then self.itemsPending = false end
end

local function Mute(f, on)
    f:SetAlpha(on and 0 or 1)
    for _, b in ipairs({ (f.ButtonContainer or f):GetChildren() }) do
        if b:IsObjectType("Button") then b:EnableMouse(not on) end
    end
end

local function MuteHeader(self, id)
    local found
    for _, name in ipairs(id and HOSTS or NOOP) do
        local host = _G[name]
        found = found or host and host.widgetFrames and host.widgetFrames[id]
    end
    if self.muted and self.muted ~= found then pcall(Mute, self.muted, false) end
    self.muted = found
    if found then pcall(Mute, found, true) end
end

local function MakeExit(self, right, y)
    local b = CreateFrame("Button", "GonkastUITrackerLeave", self.group, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "spell")
    b:SetFrameLevel(self.group:GetFrameLevel() + 20)
    C.Place(b, nil, self.group, { x = right - EXIT, y = y, w = EXIT, h = EXIT })
    local art = (ns.GetConfig("OptionsArt") or NOOP).close_button_x or NOOP
    for layer, blend in pairs({ base = "BLEND", hover_add = "ADD" }) do
        local t, e = b:CreateTexture(nil, blend == "ADD" and "HIGHLIGHT" or "ARTWORK"), art[layer]
        t:SetTexture(C.SkinFile("options\\close_button_x_" .. layer .. ".tga"))
        if e then t:SetTexCoord(e.l, e.r, e.t, e.b) end
        t:SetBlendMode(blend)
        t:SetAllPoints(b)
        if layer == "base" then b.art = t end
    end
    C.IconShadow(b, b)
    b:SetScript("OnEnter", function()
        local x = b.exit
        if not x then return end
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText(x.text, 1, 0.82, 0)
        if x.tip and x.tip ~= x.text then GameTooltip:AddLine(x.tip, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:Hide()
    self.leave = b
end

local function UpdateExit(self, exit)
    local b = self.leave
    if not b then return end
    local spell = exit and exit.on and exit.spell or nil
    if InCombatLockdown() then
        if b:IsShown() ~= (exit ~= nil) or b.spell ~= spell then self.exitPending = true end
        b:SetAlpha(exit and b:IsShown() and b.spell == spell and 1 or 0)
    else
        self.exitPending = nil
        b.spell = spell
        b:SetAttribute("spell", spell)
        b:SetShown(exit ~= nil)
        b:SetAlpha(1)
        b.art:SetDesaturated(spell == nil)
    end
    b.exit = exit
    MuteHeader(self, exit and b:IsShown() and b.spell == spell and exit.id or nil)
end

local FOLD_W, FOLD_H, FOLD_GAP = 178, 22, 10
local FOLD_AT = { bosses = { 1666, -190 }, arena = { 1612, -350 } }
M.BuildFold = function(self)
    local site, icon = C.Site("tracker"), C.Get("tracker-icon")
    local b = CreateFrame("Button", "GonkastUITrackerFold", self.group)
    b:SetSize(FOLD_W, FOLD_H)
    b.dx, b.dy = icon.x - site[2], icon.y - site[3]
    b.text, b.sign = b:CreateFontString(nil, "OVERLAY"), b:CreateFontString(nil, "OVERLAY")
    for side, fs in pairs({ LEFT = b.text, RIGHT = b.sign }) do
        C.StyleText(fs, C.TEXT.head)
        fs:SetPoint(side, b, side, 0, 0)
    end
    C.Paint(b.text, "title")
    C.Paint(b.sign, "sub")
    b.text:SetText("All Objectives")
    b:SetScript("OnClick", function()
        self.unfolded = not self.unfolded
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
        Queue(self)
    end)
    b:SetScript("OnEnter", function() C.Paint(b.sign, "title") end)
    b:SetScript("OnLeave", function() C.Paint(b.sign, "sub") end)
    b:Hide()
    self.fold = b
end

local function Folded(self, on)
    local b, uf = self.fold, ns:GetModule("UnitFrames", true)
    if not b then return false end
    local kind, y
    if on and uf and uf.SideFoes and not C.Moved("tracker") then kind, y = uf.SideFoes() end
    local at = FOLD_AT[kind or ""]
    b:SetShown(at ~= nil)
    if not at then self.unfolded = nil end
    if at then
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", self.group, "TOPLEFT", at[1] + b.dx, -(y + FOLD_GAP + b.dy))
        b.sign:SetText(self.unfolded and "-" or "+")
    end
    self.holder:ClearAllPoints()
    self.holder:SetPoint("TOPLEFT", self.group, "TOPLEFT", at and self.unfolded and at[2] or 0, 0)
    return at ~= nil
end

local BAND = { x = 44, y = 12, left = 0.2, right = 0.5 }

M.SetBackground = function(self, v)
    if v then self.db.profile.background = v end
    local a = self.db.profile.background or 0
    for i, t in ipairs(self.shade or {}) do
        t:SetShown(a > 0)
        t:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, i == 1 and 0 or a), CreateColor(0, 0, 0, i == 3 and 0 or a))
    end
end

local function Build(self)
    local g = C.Group("TrackerGroup", "TOPLEFT")
    C.Seat(g, "tracker")
    self.group = g
    local holder = CreateFrame("Frame", nil, g)
    holder:SetSize(1, 1)
    holder:SetPoint("TOPLEFT", g, "TOPLEFT", 0, 0)
    holder.canvasX, holder.canvasY = 0, 0
    self.holder = holder
    if C.Like() then M.BuildFold(self) end

    local count = C.Get("tracker-focus-line-1-count")
    local right = count and (count.x + (count.w or 54)) or 320

    local h = {}
    local ie = C.Get("tracker-icon")
    h.icon = C.Image(holder, "tracker-icon", "ARTWORK", 1)
    if ie then h.gem = Gem(holder, ie.x + ie.w * 0.18, ie.y + ie.h * 0.18, ie.w * 0.64, ie.h * 0.64) end
    if ie then
        local d = ie.h * KEY_SIZE
        h.key = holder:CreateTexture(nil, "ARTWORK", nil, 5)
        h.key:SetTexture(ns.Icons.key)
        C.Place(h.key, nil, holder, { x = ie.x + (ie.w - d) / 2, y = ie.y + (ie.h - d) / 2, w = d, h = d })
        h.key:Hide()
    end
    h.percent = Text(holder, "tracker-progress-text", 0, "sub")
    local sub = C.Get("tracker-subtitle")
    h.subtitle = Text(holder, "tracker-subtitle", 0, "sub", sub and (right - sub.x - 50))
    local pe = C.Get("tracker-progress-line")
    if pe then
        local track = CreateFrame("Frame", nil, holder)
        C.Place(track, nil, holder, pe)
        local function Layer(level, out, r1, g1, b1, a1)
            local t = track:CreateTexture(nil, "BACKGROUND", nil, level)
            t:SetColorTexture(r1, g1, b1, a1)
            OnPixel(track, function(px)
                t:SetPoint("TOPLEFT", -out * px, out * px)
                t:SetPoint("BOTTOMRIGHT", out * px, -out * px)
            end)
        end
        Layer(-3, 2, 0, 0, 0, 0.5)
        Layer(-2, 1, 0.55, 0.43, 0.24, 1)
        Layer(-1, 0, 0.06, 0.045, 0.04, 1)
        h.track = track
        h.bar = track:CreateTexture(nil, "ARTWORK")
        h.bar:SetTexture("Interface\\Buttons\\WHITE8X8")
        h.bar:SetPoint("TOPLEFT")
        h.bar:SetHeight(pe.h)
        h.barWidth = pe.w
        h.notches = {}
        for i = 1, INSTANCE_LINES - 1 do
            local back = track:CreateTexture(nil, "OVERLAY", nil, 1)
            back:SetColorTexture(0, 0, 0, 0.85)
            local line = track:CreateTexture(nil, "OVERLAY", nil, 2)
            line:SetColorTexture(0.93, 0.76, 0.42, 1)
            OnPixel(track, function(px)
                line:SetSize(px, pe.h + 4 * px)
                back:SetSize(px * 3, pe.h + 6 * px)
            end)
            back:SetPoint("CENTER", line, "CENTER", 0, 0)
            h.notches[i] = { line = line, back = back }
        end
    end
    local title = C.Get("tracker-title")
    h.title = Text(holder, "tracker-title", 0, "title", title and (right - title.x))
    if h.title then h.title.fitWidth, h.titleSize = right - title.x, title.font or 19 end
    if h.title then MakeExit(self, right, title.y - 1) end
    local body = CreateFrame("Frame", nil, holder)
    body:SetSize(1, 1)
    body:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    body.canvasX, body.canvasY = 0, 0
    self.body = body
    local icon = C.Get("tracker-icon")
    h.lines = {}
    local de, fl = C.Get("tracker-focus-desc"), C.Get("tracker-focus-line-1")
    if fl then
        self.flowTop = (de or fl).y
        if de then
            h.desc = Text(holder, "tracker-focus-desc", 0, "sub", right - de.x)
            h.desc:SetWordWrap(true)
            h.descLine, h.descBack = GoldLine(holder)
            h.descLine:SetWidth(right - de.x)
            h.desc:SetSpacing(2)
            if h.desc.SetMaxLines then h.desc:SetMaxLines(DESC_LINES) end
        end
        local goals = CreateFrame("Frame", nil, holder)
        goals:SetSize(1, 1)
        self.goals, self.goalsWidth = goals, right - fl.x
        for i = 1, INSTANCE_LINES do
            local y = fl.font * 0.1 + (i - 1) * OBJ_LINE_H
            local l = goals:CreateFontString(nil, "OVERLAY")
            C.StyleText(l, fl.font)
            l:SetWordWrap(false)
            l:SetJustifyH("LEFT")
            l:SetPoint("TOPLEFT", goals, "TOPLEFT", fl.x, -y)
            local c = goals:CreateFontString(nil, "OVERLAY")
            C.StyleText(c, fl.font)
            c:SetJustifyH("RIGHT")
            c:SetPoint("TOPRIGHT", goals, "TOPLEFT", right, -y)
            h.lines[i] = { text = l, count = c }
        end
        local bosses = CreateFrame("Frame", nil, goals)
        bosses:SetSize(1, 1)
        h.bosses = bosses
        local zone = C.Get("tracker-zone1")
        local small = zone and zone.font or C.TEXT.small
        local left = icon and icon.x + icon.w / 2 or fl.x - 24
        local head = bosses:CreateFontString(nil, "OVERLAY")
        C.StyleText(head, small)
        C.Paint(head, "title")
        head:SetPoint("LEFT", bosses, "TOPLEFT", fl.x, -BOSS_HEAD_H / 2)
        head:SetText("BOSSES")
        h.bossCount = bosses:CreateFontString(nil, "OVERLAY")
        C.StyleText(h.bossCount, fl.font)
        C.Paint(h.bossCount, "title")
        h.bossCount:SetJustifyH("RIGHT")
        h.bossCount:SetPoint("RIGHT", bosses, "TOPLEFT", right, -BOSS_HEAD_H / 2)
        local rule = GoldLine(bosses)
        rule:SetPoint("LEFT", head, "RIGHT", 10, 0)
        rule:SetPoint("RIGHT", bosses, "TOPLEFT", right - 40, -BOSS_HEAD_H / 2)
        h.bossRows = {}
        for i = 1, INSTANCE_LINES do
            local y = BOSS_HEAD_H + (i - 0.5) * BOSS_H
            local r = { skull = bosses:CreateTexture(nil, "ARTWORK", nil, 3) }
            r.skull:SetTexture(ns.Icons.boss)
            r.skull:SetSize(BOSS_ICON, BOSS_ICON)
            r.skull:SetPoint("CENTER", bosses, "TOPLEFT", left, -y)
            r.state = bosses:CreateFontString(nil, "OVERLAY")
            C.StyleText(r.state, small)
            r.state:SetJustifyH("RIGHT")
            r.state:SetPoint("RIGHT", bosses, "TOPLEFT", right, -y)
            r.name = bosses:CreateFontString(nil, "OVERLAY")
            C.StyleText(r.name, BOSS_FONT)
            r.name:SetWordWrap(false)
            r.name:SetJustifyH("LEFT")
            r.name:SetPoint("LEFT", bosses, "TOPLEFT", fl.x, -y)
            h.bossRows[i] = r
        end
    end

    if icon and fl then
        h.button = HitBox(holder, icon.x - 4, icon.y - 8, right + 4, fl.y + OBJ_LINE_H)
        h.button:SetScript("OnClick", OnRowClick)
        h.button:SetScript("OnEnter", OnRowEnter)
        h.button:SetScript("OnLeave", GameTooltip_Hide)
        HookShade(h.button)
        ns.Blizzard.Through(h.button, RealHeader)
        h.button.padKeys = ROW_KEYS
        h.button:EnableMouseWheel(true)
        h.button:SetScript("OnMouseWheel", OnWheel)
    end
    self.header = h

    self.rows = {}
    self.rowTop = {}
    local q1, q2 = C.Get("tracker-quest1"), C.Get("tracker-quest2")
    local ic1 = C.Get("tracker-quest1-icon")
    local z1 = C.Get("tracker-zone1")
    if q1 then
        local step = q2 and (q2.y - q1.y) or 40
        self.list = {
            top = z1 and z1.y or q1.y,
            zoneH = z1 and (q1.y - z1.y) or 0,
            step = step,
            x0 = icon and icon.x or q1.x, right = right,
        }
        local textX = q1.x
        self.AddRow = function(i)
            local f = CreateFrame("Frame", nil, body)
            f:SetSize(1, 1)
            f.canvasX, f.canvasY = 0, q1.y
            local r = { frame = f }
            if ic1 then r.icon = Seal(f, ic1) end
            r.title = Text(f, "tracker-quest1", 0, "text", right - textX)
            r.count = Text(f, "tracker-quest1-count", 0, "sub")
            local ce = C.Get("tracker-quest1-count")
            if r.count and ce then
                r.count:ClearAllPoints()
                r.count:SetWidth(0)
                r.count:SetPoint("TOPRIGHT", f, "TOPLEFT", right, -(ce.y - q1.y + (ce.font or 11) * 0.1))
            end
            r.objective = Text(f, "tracker-quest1-objective", 0, "muted", right - textX)
            r.dots = M.MakeDots(f, right, (q1.font or 13) * 0.65)
            r.button = HitBox(f, self.list.x0, q1.y - 4, right + 4, q1.y + step - 4)
            r.button:SetScript("OnClick", OnRowClick)
            r.button:SetScript("OnEnter", OnRowEnter)
            r.button:SetScript("OnLeave", GameTooltip_Hide)
            HookShade(r.button)
            ns.Blizzard.Through(r.button, RealHeader)
            r.button.padKeys = ROW_KEYS
            r.button:EnableMouseWheel(true)
            r.button:SetScript("OnMouseWheel", OnWheel)
            if z1 then
                r.zone = Text(f, "tracker-zone1", 0, "sub")
                r.zoneLine, r.zoneBack = GoldLine(f)
                r.zoneLine:SetPoint("LEFT", r.zone, "RIGHT", 10, 0)
                r.zoneLine:SetPoint("RIGHT", f, "TOPLEFT", right, -(z1.y + z1.font * 0.6 - q1.y))
            end
            f:Hide()
            self.rows[i] = r
        end
        for i = 1, self.db.profile.maxQuests do self.AddRow(i) end
        self.more = body:CreateFontString(nil, "OVERLAY")
        C.StyleText(self.more, C.TEXT.small)
        C.Paint(self.more, "muted")
        self.hot = CreateFrame("Frame", "GonkastUITrackerHot", holder)
        self.shade = {}
        for i = 1, 3 do
            local t = holder:CreateTexture(nil, "BACKGROUND", nil, -8)
            t:SetColorTexture(1, 1, 1, 1)
            self.shade[i] = t
        end
        local a, b, c = unpack(self.shade)
        a:SetPoint("TOPLEFT", self.hot, "TOPLEFT", -BAND.x, BAND.y)
        a:SetPoint("BOTTOMLEFT", self.hot, "BOTTOMLEFT", -BAND.x, -BAND.y)
        c:SetPoint("TOPRIGHT", self.hot, "TOPRIGHT", BAND.x, BAND.y)
        c:SetPoint("BOTTOMRIGHT", self.hot, "BOTTOMRIGHT", BAND.x, -BAND.y)
        b:SetPoint("TOPLEFT", a, "TOPRIGHT")
        b:SetPoint("BOTTOMRIGHT", c, "BOTTOMLEFT")
        self:SetBackground()
        self.hot:EnableMouseWheel(true)
        self.hot:SetScript("OnMouseWheel", OnWheel)
        BuildItems(self, {
            x = C.Like() and icon and icon.x - ITEM_HEAD - 8 or right + 8,
            headY = icon and (icon.y + icon.h / 2) or 60,
            rowMid = (step - 6) / 2,
        })
    end
end

local function ZoneText(text)
    if type(text) ~= "string" then return "" end
    return (strupper or string.upper)(text)
end

local BELOW = { "GonkGlassFrame", "GeneralDockManager", "ChatFrame1", "GonkastUIPartyFrame1",
    "GonkastUIFocusFrame", "GonkastUITargetFrame", "GonkastUIBagRow" }

local function Floor(self)
    local top, scale = self.holder:GetTop(), self.holder:GetEffectiveScale()
    if not (API.IsSafeNumber(top) and API.IsSafeNumber(scale)) or scale <= 0 then return math.huge end
    local L = self.list
    local left, right = (self.holder:GetLeft() + L.x0) * scale, (self.holder:GetLeft() + L.right) * scale
    local floor = top
    for _, name in ipairs(BELOW) do
        local f = _G[name]
        if f and f:IsVisible() then
            local ok, x, y, w, h = pcall(f.GetRect, f)
            if ok and API.IsSafeNumber(x) and API.IsSafeNumber(y) and API.IsSafeNumber(w) and API.IsSafeNumber(h) then
                local k = f:GetEffectiveScale()
                local under = top - (y + h) * k / scale
                if x * k < right and (x + w) * k > left and under > L.top + L.step then floor = math.min(floor, under) end
            end
        end
    end
    return floor - CHAT_GAP
end

local function RowHeight(L, rows, i)
    local head = i == 1 or rows[i].group ~= rows[i - 1].group
    local gap = (head and i > 1) and ZONE_GAP or 0
    return gap + (head and L.zoneH or 0) + L.step, head, gap
end

local function CountRoom(fs)
    local text = fs:GetText()
    if not text or text == "" then return 0 end
    local ok, w = pcall(fs.GetUnboundedStringWidth, fs)
    return (ok and API.IsSafeNumber(w) and w > 0 and w or #text * 7) + 10
end

local function Summary(e)
    if e.scenario then return e.desc end
    if e.ready or not e.logIndex then return end
    local _, text = Call(GetQuestLogQuestText, e.logIndex)
    if not API.IsSafeString(text) then return end
    text = text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if text == "" then return end
    local only = #e.objectives == 1 and e.objectives[1].text
    if only and only:lower():gsub("%p", "") == text:lower():gsub("%p", "") then return end
    return text
end

local function CountText(ob)
    if not (ob and ob.max and ob.max > 1) then return end
    return ob.pct and ("%d%%"):format(ob.cur) or ("%d/%d"):format(ob.cur, ob.max)
end

local function TickClocks(self)
    for _, l in ipairs(self.header and self.header.lines or NOOP) do
        local c = l.clock
        local left = c and (c.ends and c.ends - GetTime() or c.left and c.left())
        if left then
            l.count:SetText(Clock(c.ends and math.max(0, left) or left))
            if left <= 0 then l.count:SetTextColor(LATE[1], LATE[2], LATE[3]) end
        end
    end
end

local function RunClocks(self, on)
    if on and not self.ticker then
        self.ticker = C_Timer.NewTicker(1, function() TickClocks(self) end)
    elseif not on and self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
    if on then TickClocks(self) end
end

local function ShowBosses(self, list, most)
    local h = self.header
    if not h.bosses then return 0 end
    local dead, n = 0, 0
    for _, ob in ipairs(list) do if ob.done then dead = dead + 1 end end
    local spare = #list - most
    for _, ob in ipairs(list) do
        if n >= most then break end
        if ob.done and spare > 0 then
            spare = spare - 1
        else
            n = n + 1
            local r = h.bossRows[n]
            r.state:SetText(ob.done and "Defeated" or "")
            Green(r.state)
            r.name:SetText(ob.boss)
            r.name:SetWidth(self.goalsWidth - CountRoom(r.state))
            C.Paint(r.name, ob.done and "done" or "text")
            r.skull:SetDesaturated(ob.done)
            r.skull:SetAlpha(ob.done and 0.4 or 1)
        end
    end
    for i, r in ipairs(h.bossRows) do
        r.skull:SetShown(i <= n); r.name:SetShown(i <= n); r.state:SetShown(i <= n)
    end
    h.bossCount:SetText(dead .. "/" .. #list)
    if dead == #list then Green(h.bossCount) else C.Paint(h.bossCount, "title") end
    h.bosses:SetShown(n > 0)
    return n
end

local function RowKey(e) return e.id or e.title end

local function First(self, list)
    local total, at = #list, self.offset or 0
    if at ~= 0 and self.anchor then
        local found
        for i, e in ipairs(list) do
            if RowKey(e) == self.anchor then found = i - 1 break end
        end
        at = found or math.min(at, total - 1)
    end
    at = total > 0 and at % total or 0
    self.offset = at
    self.anchor = at > 0 and RowKey(list[at + 1]) or nil
    return at
end

local function Update(self)
    self.queued = false
    if self.paused then return end
    local focus, list = Collect()
    local exit = FindExit()
    if exit and not focus then
        focus = { scenario = true, bare = true, kind = "norm", title = exit.text, objectives = {}, have = 0, need = 0 }
    end
    UpdateExit(self, exit)
    if not focus then
        RunClocks(self, false)
        self.widgets = nil
        Folded(self, false)
        self.holder:Hide()
        UpdateItems(self, nil, 0)
        return
    end
    local folded = Folded(self, true)
    if folded then UpdateExit(self, nil) end
    self.holder:SetShown(not folded or self.unfolded or false)
    self.widgets = focus.scenario

    local h = self.header
    if h.title then
        h.titleRoom = h.titleRoom or h.title.fitWidth
        h.title.fitWidth = h.titleRoom - (exit and EXIT + 8 or 0)
        h.title:SetWidth(h.title.fitWidth)
        FitTitle(h.title, (focus.level or "") .. focus.title, h.titleSize or 19)
        C.Paint(h.title, "title")
        if focus.ready then Green(h.title) elseif focus.failed then Red(h.title) end
    end
    if h.subtitle then
        h.subtitle:SetText(focus.scenario and (focus.sub or "") or focus.task and focus.group or QuestZone(focus.id, focus.logIndex)
            .. (focus.away and "  -  " .. focus.away or ""))
    end
    Tint(h.gem, focus.kind)
    if h.key then
        h.key:SetShown(focus.key and true or false)
        h.gem:SetShown(not focus.key)
    end

    local n = 0
    local lines = h.lines or {}
    local most = math.min(#lines, focus.scenario and INSTANCE_LINES or MAX_FOCUS_LINES)
    local clocks = false
    local bosses = {}
    local function line(text, count, color, clock)
        n = n + 1
        local l = lines[n]
        if not l then return end
        l.clock = clock
        clocks = clocks or clock ~= nil
        l.count:SetText(clock and "0:00:00" or count or "")
        l.text:SetText(text)
        l.text:SetWidth(self.goalsWidth - CountRoom(l.count))
        C.Paint(l.text, color)
        C.Paint(l.count, color == "done" and color or "title")
    end
    for _, x in ipairs(focus.extra or NOOP) do
        if n < most then line(x.text, x.count, "sub", (x.ends or x.left) and x or nil) end
    end
    if focus.ready then
        line(focus.doneText or READY_TEXT, nil, "text")
    elseif focus.failed then
        line(FAILED_TEXT, nil, "text")
        if lines[n] then Red(lines[n].text) end
    else
        local goals = {}
        for _, ob in ipairs(focus.objectives) do
            if ob.boss and h.bosses then bosses[#bosses + 1] = ob else goals[#goals + 1] = ob end
        end
        local spare = #goals - (most - n)
        for _, ob in ipairs(goals) do
            if n >= most then break end
            if ob.done and spare > 0 then
                spare = spare - 1
            else
                line(ob.text, not ob.done and CountText(ob) or nil, ob.done and "done" or "text", ob.ends and ob or nil)
                if ob.failed then Red(lines[n].text) end
            end
        end
    end
    for _, m in ipairs(not focus.scenario and M.Mates(focus.id) or NOOP) do
        if m.on and n < #lines then
            line(m.name, m.left, "text")
            lines[n].text:SetTextColor(m.color[1], m.color[2], m.color[3])
            if m.done then Green(lines[n].count) end
        end
    end
    for i, l in ipairs(lines) do
        l.text:SetShown(i <= n)
        l.count:SetShown(i <= n)
        if i > n then l.clock = nil end
    end
    RunClocks(self, clocks)
    local fighting = ShowBosses(self, bosses, math.max(1, most - n))
    local ruled = n > 0 or fighting == 0
    local bottom = self.flowTop or 0
    if h.desc then
        local text = Summary(focus)
        h.desc:SetText(text or "")
        h.desc:SetShown(text ~= nil)
        h.desc:SetTextColor(DESC_COLOR[1], DESC_COLOR[2], DESC_COLOR[3])
        h.descLine:SetShown(text ~= nil and ruled); h.descBack:SetShown(text ~= nil and ruled)
        if text then
            local ok, dh = pcall(h.desc.GetStringHeight, h.desc)
            bottom = bottom + (ok and API.IsSafeNumber(dh) and dh > 0 and dh or 28) + DESC_GAP
            h.descLine:ClearAllPoints()
            h.descLine:SetPoint("TOPLEFT", self.holder, "TOPLEFT", C.Get("tracker-focus-desc").x, -bottom)
            bottom = bottom + (ruled and DESC_GAP - 3 or 0)
        end
    end
    if self.goals then
        self.goals:ClearAllPoints()
        self.goals:SetPoint("TOPLEFT", self.holder, "TOPLEFT", 0, -bottom)
    end
    bottom = bottom + n * OBJ_LINE_H
    if fighting > 0 then
        local top = n > 0 and n * OBJ_LINE_H + BOSS_GAP or 0
        h.bosses:ClearAllPoints()
        h.bosses:SetPoint("TOPLEFT", self.goals, "TOPLEFT", 0, -top)
        bottom = bottom + (n > 0 and BOSS_GAP or 0) + BOSS_HEAD_H + fighting * BOSS_H
    end
    local shift = self.list and bottom + LIST_GAP - self.list.top or 0
    self.shift = shift
    self.body:ClearAllPoints()
    self.body:SetPoint("TOPLEFT", self.holder, "TOPLEFT", 0, -shift)
    if h.bar then
        local frac = focus.ready and 1 or (focus.need > 0 and math.min(1, focus.have / focus.need) or 0)
        h.bar:SetShown(frac > 0)
        if h.percent then h.percent:SetText(focus.bare and "" or math.floor(frac * 100 + 0.5) .. "%") end
        h.track:SetShown(not focus.bare)
        h.bar:SetWidth(math.max(1, h.barWidth * frac))
        local parts = #bosses > 0 and focus.need or 0
        for i, t in ipairs(h.notches) do
            local on = i < parts and parts <= #h.notches + 1
            t.line:SetShown(on)
            t.back:SetShown(on)
            if on then t.line:SetPoint("CENTER", h.bar, "LEFT", h.barWidth * i / parts, 0) end
        end
        local c = focus.ready and TINT.ready or TINT.norm
        h.bar:SetGradient("VERTICAL", CreateColor(c[1] * 0.8, c[2] * 0.7, c[3] * 0.6, 1), CreateColor(c[1], c[2], c[3], 1))
    end
    if h.button then
        local ie = C.Get("tracker-icon")
        h.button:SetHeight(math.max(ie.h, bottom - ie.y))
        h.button.entry = focus
    end

    local slots = { [0] = focus }
    local L = self.list
    if L then
        local total = #list
        local rows = {}
        local from = First(self, list)
        local most = self.db.profile.maxQuests
        for i = #self.rows + 1, most do self.AddRow(i) end
        for i = 1, math.min(most, total) do rows[i] = list[(from + i - 1) % total + 1] end
        self.floor = Floor(self)
        local room = self.floor - shift - L.top
        local y, shown = L.top, 0
        for i, r in ipairs(self.rows) do
            local e = rows[i]
            local tall, head, gap = 0, false, 0
            if e then tall, head, gap = RowHeight(L, rows, i) end
            if e and (i > 1 or focus.scenario) and (shown < i - 1 or y - L.top + tall + MORE_H > room) then e = nil end
            slots[i] = e
            r.frame:SetShown(e ~= nil)
            if e then
                shown = i
                y = y + gap + (head and L.zoneH or 0)
                if r.zone then
                    r.zone:SetShown(head); r.zoneLine:SetShown(head); r.zoneBack:SetShown(head)
                    r.zone:SetText(ZoneText(e.group))
                end
                self.rowTop[i] = y
                r.frame:ClearAllPoints()
                r.frame:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, -y)
                y = y + L.step
                r.button.entry = e
                SetSeal(r.icon, e.kind, e.key)
                r.title:SetText((e.level or "") .. e.title)
                r.title:SetWidth(L.right - C.Get("tracker-quest1").x - M.PaintDots(r.dots, e.id))
                C.Paint(r.title, "text")
                if e.ready then Green(r.title) elseif e.failed then Red(r.title) end
                local ob = not e.ready and not e.failed and (e.next or e.objectives[1]) or nil
                local cnt = CountText(ob) or ""
                r.count:SetText(cnt)
                r.objective:SetText(e.ready and READY_TEXT or e.failed and FAILED_TEXT or ob and ob.text or "")
                C.Paint(r.objective, "sub")
                if e.ready then Green(r.objective) elseif e.failed then Red(r.objective) end
                r.objective:SetWidth(L.right - C.Get("tracker-quest1-objective").x - CountRoom(r.count))
                C.Paint(r.count, ob and ob.cur > 0 and "title" or "sub")
            end
        end
        local hidden = total - shown
        self.listed, self.total = shown, total
        self.more:SetShown(hidden > 0)
        if hidden > 0 then
            self.more:SetText("+" .. hidden .. " more")
            self.more:ClearAllPoints()
            self.more:SetPoint("TOPLEFT", self.body, "TOPLEFT", C.Get("tracker-quest1").x, -y)
            y = y + MORE_H
        end
        self.hot:ClearAllPoints()
        self.hot:SetPoint("TOPLEFT", self.holder, "TOPLEFT", L.x0, -40)
        self.hot:SetSize(L.right - L.x0, math.max(1, y + shift - 40))
        local wide = L.right - L.x0 + 2 * BAND.x
        self.shade[1]:SetWidth(wide * BAND.left)
        self.shade[3]:SetWidth(wide * BAND.right)
    end

    UpdateItems(self, not (folded and self.unfolded) and slots or nil, self.shift or 0)
end

M.Repaint = Update

Queue = function(self)
    if self.queued then return end
    self.queued = true
    C_Timer.After(0.1, function() Update(self) end)
end

OnWheel = function(_, delta)
    local self = M
    self.offset, self.anchor = (self.offset or 0) - delta, nil
    GameTooltip:Hide()
    Update(self)
end

local function InBlizzardInstance()
    local ok, inInst, kind = pcall(IsInInstance)
    if not (ok and inInst) then return false end
    return kind == "party" or kind == "raid" or kind == "scenario" or kind == "arena" or kind == "pvp"
end

local function SetBlizzardHidden(self, hide)
    local otf = _G.ObjectiveTrackerFrame
    if not otf then return end
    if InCombatLockdown() then self.pendingBlizzard = hide return end
    self.pendingBlizzard = nil
    if hide then
        if not self.blizzardHidden then self.blizzardScale = otf:GetScale() end
        otf:SetScale(0.001)
        otf:SetAlpha(0)
        self.blizzardHidden = true
    elseif self.blizzardHidden then
        otf:SetScale(self.blizzardScale or 1)
        otf:SetAlpha(1)
        self.blizzardHidden = false
    end
end

local LEND = 0.2
local function Lend(self, on)
    local otf = _G.ObjectiveTrackerFrame
    if not otf or on == (self.lent or false) then return end
    if on and (not self.blizzardHidden or InCombatLockdown()) then return end
    self.lent = on
    if not on then
        self.inAlpha = true
        otf:SetAlpha(0)
        self.inAlpha = nil
        SetBlizzardHidden(self, true)
    else
        otf:SetScale(self.blizzardScale or 1)
    end
    self.lender = self.lender or CreateFrame("Frame")
    local t = 0
    self.lender:SetScript("OnUpdate", function(f, el)
        t = math.min(1, t + el / LEND)
        self.holder:SetAlpha(on and 1 - t or t)
        if on then
            self.inAlpha = true
            otf:SetAlpha(t)
            self.inAlpha = nil
        end
        if t >= 1 then f:SetScript("OnUpdate", nil) end
    end)
end

local function Drawn(self)
    return not self.paused and (self.holder:IsVisible() or self.fold and self.fold:IsVisible()) or false
end

local function Leave(self)
    if not self.picking then return end
    self.picking = false
    ns.Blizzard.Uncover()
    ns.Pad.Soon()
end

local function Pick(self)
    local Pad = ns.Pad
    if InCombatLockdown() or not (Pad.Theirs() and Drawn(self)) then return end
    Pad.Release(_G.ObjectiveTrackerFrame)
    self.picking = true
    Pad.Soon()
end

local function Edge(self, button, way)
    local more, at = (self.total or 0) - (self.listed or 0), self.offset or 0
    local first, last = self.rows[1], self.rows[self.listed or 0]
    if not (way < 0 and last and last.button == button and at < more or way > 0 and first and first.button == button and at > 0) then
        return false
    end
    OnWheel(nil, way)
    return true
end

local function PadWindow(self)
    local Pad, g = ns.Pad, self.group
    if not (Pad and Pad.OnShortcut) then return end
    g.padBox = self.hot
    g.padWhen = function() return self.picking and Drawn(self) end
    g.padClose = function() Leave(self) end
    g.padSays = function() return "Leave" end
    g.padStep = function(button, way) return Edge(self, button, way) end
    Pad.Window(g, true)
    local heard
    local function Hear() heard = heard or Pad.OnShortcut("SetUpDpadTop", "dpadTopButton", function() Pick(self) end) end
    Hear()
    Pad.OnChange(Hear)
    Pad.OnFocus(function(f) if f and not f.isMenuProxy then Leave(self) end end)
end

local LEGEND_GAP, LEGEND_SCALE, LEGEND_WIDE = 24, 0.8, 320
local LEGEND_SITE = { modern = 290, legacy = { 250, 205 } }
local function MoveLegend(self, name)
    local legend = _G.GamepadPersistentInputLegend
    if not legend or not ns.Pad.Native() or legend:IsProtected() and InCombatLockdown() then return end
    local ui, like = UIParent:GetEffectiveScale(), C.Like()
    local k = C.Root():GetEffectiveScale() / ui
    local x, y, scale = 5, 5, 1
    if like == "modern" then
        scale = LEGEND_SCALE
        if IsInGroup() then x = LEGEND_SITE.modern * k end
    elseif like == "legacy" then
        scale = LEGEND_SCALE
        self.legendGroup = name or self.legendGroup
        local wide = self.legendGroup and legend:GetGroupWidth(self.legendGroup) or 0
        x = UIParent:GetWidth() - LEGEND_SITE.legacy[1] * k - (wide > 0 and wide or LEGEND_WIDE) * scale
        y = LEGEND_SITE.legacy[2] * k / scale
    else
        local right = self.hot and self.hot:GetRight()
        if right and not C.Moved("tracker") then
            scale = LEGEND_SCALE
            x = right * self.hot:GetEffectiveScale() / ui + LEGEND_GAP
        end
    end
    legend:SetScale(scale)
    legend:ClearAllPoints()
    legend:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x / scale, -y)
end

local function WatchLegend(self)
    local legend, like = _G.GamepadPersistentInputLegend, C.Like()
    if not legend then return end
    if like == "modern" then
        local ev = CreateFrame("Frame")
        ev:RegisterEvent("GROUP_ROSTER_UPDATE")
        ev:SetScript("OnEvent", function() MoveLegend(self) end)
    elseif like == "legacy" and legend.ShowGroup then
        hooksecurefunc(legend, "ShowGroup", function(_, name)
            if name ~= self.legendGroup then MoveLegend(self, name) end
        end)
    end
end

local function ChooseTracker(self)
    local pref = self.db.profile.blizzardInInstances
    if pref == nil then pref = ns.IsRetailContent end
    local useBlizzard = pref and InBlizzardInstance()
    SetBlizzardHidden(self, not useBlizzard)
    if useBlizzard then
        RunClocks(self, false)
        Folded(self, false)
        self.holder:Hide()
        UpdateItems(self, nil, 0)
        UpdateExit(self, nil)
        self.paused = true
    else
        self.paused = false
        Queue(self)
    end
end

M.Refresh = function(self)
    if self.holder and not self.paused then Queue(self) end
end

M.OnEnable = function(self)
    if not (C_QuestLog and C_QuestLog.GetNumQuestWatches) then return end
    self.measure = Floor
    Remember(self)
    Build(self)
    if C.OnRescale then C.OnRescale(function() for _, f in ipairs(pixelFns) do f() end end) end
    C.OnRestyle(function() Queue(self) end)
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_CHANGED",
                         "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN",
                         "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
                         "BAG_UPDATE_COOLDOWN", "QUEST_ITEM_UPDATE",
                         "SCENARIO_UPDATE", "SCENARIO_CRITERIA_UPDATE", "SCENARIO_COMPLETED", "CRITERIA_COMPLETE",
                         "SCENARIO_BONUS_VISIBILITY_UPDATE", "ACTIVE_DELVE_DATA_UPDATE", "WORLD_STATE_TIMER_START",
                         "WORLD_STATE_TIMER_STOP", "CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED",
                         "CHALLENGE_MODE_DEATH_COUNT_UPDATED", "UPDATE_UI_WIDGET",
                         "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "ARENA_OPPONENT_UPDATE", "ENCOUNTER_END" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    pcall(ev.RegisterUnitEvent, ev, "UNIT_QUEST_LOG_CHANGED", "player")
    local header = Enum and Enum.UIWidgetVisualizationType and Enum.UIWidgetVisualizationType.ButtonHeader
    ev:SetScript("OnEvent", function(_, event, info, added)
        Note(self, event, info, added)
        if event == "UPDATE_UI_WIDGET" and not self.widgets
            and not (header and type(info) == "table" and info.widgetType == header) then return end
        if event == "PLAYER_REGEN_DISABLED" then return Leave(self) end
        if event == "BAG_UPDATE_COOLDOWN" then
            if not self.paused then UpdateItemCooldowns(self) end
            return
        end
        if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
            self.offset, self.anchor, self.main = nil, nil, nil
            ChooseTracker(self)
        elseif event == "PLAYER_REGEN_ENABLED" then
            if self.pendingBlizzard ~= nil then SetBlizzardHidden(self, self.pendingBlizzard) end
            if (self.itemsPending or self.exitPending) and not self.paused then Queue(self) end
        elseif not self.paused then
            Queue(self)
        end
    end)
    self:WatchMates()
    ChooseTracker(self)
    if self.Questie then self.Questie.Setup() end
    local otf = _G.ObjectiveTrackerFrame
    if ns.Pad and ns.Pad.OnFocus then
        ns.Pad.OnFocus(function(f) Lend(self, otf ~= nil and f == otf) end)
        ns.Pad.OnChange(function() MoveLegend(self) end)
        PadWindow(self)
        if C.OnRescale then C.OnRescale(function() MoveLegend(self) end) end
        WatchLegend(self)
    end
    if otf then
        hooksecurefunc(otf, "SetAlpha", function(f, a)
            if self.blizzardHidden and not self.inAlpha and not self.lent and a ~= 0 and not InCombatLockdown() then
                self.inAlpha = true
                f:SetAlpha(0)
                self.inAlpha = nil
            end
        end)
    end
end
