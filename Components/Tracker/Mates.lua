local _, ns = ...

local M = ns:GetModule("Tracker")
local C, API = ns.Canvas, ns.API

local KIND = Enum and Enum.TooltipDataLineType or {}
local PLAYER, GOAL = KIND.QuestPlayer or 18, KIND.QuestObjective or 8
local PLAIN = { 0.85, 0.8, 0.7 }
local DOT, DOT_STEP = 8, 11
local known = {}

local function Call(f, ...)
    if type(f) ~= "function" then return end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
end

local function Paint(unit)
    local _, class = Call(UnitClass, unit)
    local c = API.IsSafeString(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and { c.r, c.g, c.b } or PLAIN
end

local function Str(v) return API.IsSafeString(v) and v ~= "" and v or nil end

local function Goal(line)
    local text = Str(line.leftText)
    if not text then return end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^[%s%-]+", "")
    local cur, max = text:match("(%d+)%s*/%s*(%d+)")
    cur, max = tonumber(cur), tonumber(max)
    local done = max ~= nil and cur >= max
    if API.IsSafeBool(line.completed) then done = line.completed end
    text = text:gsub("^%d+%s*/%s*%d+%s*", ""):gsub(":?%s*%d+%s*/%s*%d+%s*$", "")
    return { text = text, cur = cur, max = max, done = done }
end

local function Read(id)
    local out, goals = {}, nil
    local info = C_TooltipInfo and Call(C_TooltipInfo.GetQuestPartyProgress, id, true, true)
    for _, line in ipairs(type(info) == "table" and type(info.lines) == "table" and info.lines or {}) do
        if line.type == PLAYER then
            local name = Str(line.leftText)
            name = name and name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("[%s:]+$", "")
            goals = {}
            if Str(line.guid) then out[line.guid] = goals end
            if name then out[Str(Call(Ambiguate, name, "short")) or name] = goals end
        elseif line.type == GOAL and goals then
            goals[#goals + 1] = Goal(line)
        end
    end
    return out
end

local function Left(goals)
    local open, last = 0, nil
    for _, g in ipairs(goals) do
        if not g.done then open, last = open + 1, g end
    end
    if #goals == 0 then return end
    if open == 0 then return "Done", true end
    if open == 1 and last.max then return last.cur .. "/" .. last.max end
    return open .. " left"
end

M.Mates = function(id)
    if not id or M.db.profile.mates == false or not IsInGroup() or IsInRaid() then return {} end
    if known[id] then return known[id] end
    local list, said = {}, Read(id)
    for i = 1, 4 do
        local unit = "party" .. i
        local name = UnitExists(unit) and Str(Call(UnitName, unit))
        if name and API.SafeBool(UnitIsPlayer, unit) ~= false then
            local guid = Str(Call(UnitGUID, unit))
            local goals = guid and said[guid] or said[name] or said[name:match("^%S+")]
            local m = { name = name, color = Paint(unit), goals = goals or {} }
            m.on = goals ~= nil or Call(C_QuestLog.IsUnitOnQuest, unit, id) == true
            m.left, m.done = Left(m.goals)
            list[#list + 1] = m
        end
    end
    known[id] = list
    return list
end

M.MatesTip = function(e)
    local list = e.id and M.Mates(e.id) or {}
    if #list == 0 then return end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Your group", 1, 0.82, 0)
    for _, m in ipairs(list) do
        local c = m.color
        if not m.on then
            GameTooltip:AddDoubleLine(m.name, "Doesn't have it", c[1], c[2], c[3], 0.55, 0.55, 0.55)
        elseif m.done then
            local g = C.Color("ready")
            GameTooltip:AddDoubleLine(m.name, m.left, c[1], c[2], c[3], g[1], g[2], g[3])
        else
            GameTooltip:AddDoubleLine(m.name, m.left or "Has it", c[1], c[2], c[3], 1, 0.82, 0)
            for _, g in ipairs(m.goals) do
                if not g.done then
                    GameTooltip:AddLine("   " .. g.text .. (g.max and " " .. g.cur .. "/" .. g.max or ""), 0.8, 0.8, 0.8)
                end
            end
        end
    end
end

M.CanShare = function(e)
    return e and e.id and not e.scenario and IsInGroup() and QuestUtil and QuestUtil.ShareQuest
        and Call(C_QuestLog.IsPushableQuest, e.id) and true or false
end

M.MakeDots = function(parent, right, y)
    local dots = {}
    for i = 1, 4 do
        local x = right - (i - 1) * DOT_STEP - DOT / 2
        local back = parent:CreateTexture(nil, "ARTWORK", nil, 1)
        back:SetTexture(API.GetMedia("Masks\\circle"))
        back:SetVertexColor(0, 0, 0, 0.8)
        back:SetSize(DOT + 3, DOT + 3)
        back:SetPoint("CENTER", parent, "TOPLEFT", x, -y)
        local dot = parent:CreateTexture(nil, "ARTWORK", nil, 2)
        dot:SetTexture(API.GetMedia("Masks\\circle"))
        dot:SetSize(DOT, DOT)
        dot:SetPoint("CENTER", back, "CENTER", 0, 0)
        dot.back = back
        dots[i] = dot
    end
    return dots
end

M.PaintDots = function(dots, id)
    local n = 0
    for _, m in ipairs(M.Mates(id)) do
        if m.on then
            n = n + 1
            dots[n]:SetVertexColor(m.color[1], m.color[2], m.color[3])
        end
    end
    for i, dot in ipairs(dots) do
        dot:SetShown(i <= n)
        dot.back:SetShown(i <= n)
    end
    return n > 0 and n * DOT_STEP + 4 or 0
end

M.WatchMates = function(self)
    local function Changed(_, event)
        if event ~= "UNIT_QUEST_LOG_CHANGED" and event ~= "UNIT_NAME_UPDATE" then return end
        wipe(known)
        self:Refresh()
    end
    for i = 1, 4 do
        local f = CreateFrame("Frame")
        for _, e in ipairs({ "UNIT_QUEST_LOG_CHANGED", "UNIT_NAME_UPDATE" }) do pcall(f.RegisterUnitEvent, f, e, "party" .. i) end
        f:SetScript("OnEvent", Changed)
    end
    local f = CreateFrame("Frame")
    f:RegisterEvent("QUEST_LOG_UPDATE")
    f:RegisterEvent("GROUP_ROSTER_UPDATE")
    f:SetScript("OnEvent", function(_, event)
        if event ~= "QUEST_LOG_UPDATE" and event ~= "GROUP_ROSTER_UPDATE" then return end
        wipe(known)
        if event == "GROUP_ROSTER_UPDATE" then self:Refresh() end
    end)
end
