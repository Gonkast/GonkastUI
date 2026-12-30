local _, ns = ...

local C = ns.Canvas
local Quests = {}
ns.MapQuests = Quests

local PAD, BAR = 10, 9
local HEAD_H, HEAD_GAP, ROW_GAP = 26, 8, 3
local SEAL, NAME_X, LEVEL_ROOM, GEM_ROOM = 27, 38, 26, 24
local LINE_H, MAX_LINES = 15, 3
local ICON, ICON_GAP = 30, 6
local FOOT = 40
local STEP = 48
local DELAY = 0.05
local WATCH, HAND_X = 0.05, -20
local GOLD, READY, FAILED = { 1, 0.8, 0.2 }, { 0.56, 0.88, 0.48 }, { 1, 0.45, 0.4 }
local READY_TEXT, FAILED_TEXT = "Ready to turn in", "Failed"

local log, pane, list, reader
local reading, theirs, queued
local pad, skipped, lit, eye = false, false, nil, nil
local Update

local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e, f = pcall(fn, ...)
    if ok then return a, b, c, d, e, f end
end

local function Text(owner, size, role, wrap)
    local fs = owner:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, size)
    C.Paint(fs, role)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(wrap or false)
    return fs
end

local function Fill(owner, layer, r, g, b, a)
    local t = owner:CreateTexture(nil, layer or "BACKGROUND")
    t:SetAllPoints(owner)
    t:SetColorTexture(r, g, b, a)
    return t
end

local function Glow(b)
    local t = b:CreateTexture(nil, "BACKGROUND")
    C.ApplyTexture(t, "fx/row_glow")
    t:SetVertexColor(1, 0.8, 0.45)
    t:SetBlendMode("ADD")
    t:SetPoint("TOPLEFT", b, "TOPLEFT", -10, 4)
    t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 10, -4)
    C.Feel(b, function(at, push)
        t:SetAlpha(0.3 * at + 0.25 * push)
        local x, y = C.Color(b.seal and "text" or "title"), C.Color(b.seal and "title" or "text")
        b.name:SetTextColor(x[1] + (y[1] - x[1]) * at, x[2] + (y[2] - x[2]) * at, x[3] + (y[3] - x[3]) * at)
    end)
end

local function Rule(owner)
    for i = 1, 2 do
        local t = owner:CreateTexture(nil, "ARTWORK", nil, i)
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        t:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", 0, i - 1)
        t:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, i - 1)
        t:SetHeight(1)
        local r, g, b = 0, 0, 0
        if i == 2 then r, g, b = 0.8, 0.63, 0.3 end
        t:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0.9), CreateColor(r, g, b, 0))
    end
end

local function Button(owner, w, h, text)
    local b = CreateFrame("Button", nil, owner)
    b:SetSize(w, h)
    local base = C.Long(b, b, "action_btn_secondary", "base", "ARTWORK")
    C.Long(b, b, "action_btn_secondary", "hover_add", "HIGHLIGHT")
    b.text = Text(b, 13, "text")
    b.text:SetPoint("CENTER")
    b.text:SetText(text)
    C.ArtFeel(b, "action_btn_secondary", base)
    return b
end

local function Enable(b, on)
    b.off = not on
    b:SetAlpha(on and 1 or 0.4)
end

local function Scroller(owner)
    local s = CreateFrame("ScrollFrame", nil, owner)
    local child = CreateFrame("Frame", nil, s)
    child:SetSize(10, 10)
    s:SetScrollChild(child)
    local track = CreateFrame("Frame", nil, owner)
    track:SetWidth(6)
    track:SetPoint("TOPLEFT", s, "TOPRIGHT", 3, 0)
    track:SetPoint("BOTTOMLEFT", s, "BOTTOMRIGHT", 3, 0)
    Fill(track, "BACKGROUND", 0, 0, 0, 0.4)
    local thumb = CreateFrame("Button", nil, track)
    thumb:SetWidth(6)
    thumb:SetHitRectInsets(-5, -5, 0, 0)
    local paint = thumb:CreateTexture(nil, "ARTWORK")
    paint:SetAllPoints(thumb)
    C.PaintLine(paint)
    local at, max, travel = 0, 0, 1
    local function To(v)
        at = math.max(0, math.min(max, v))
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", track, "TOP", 0, max > 0 and -travel * at / max or 0)
        s:SetVerticalScroll(at)
    end
    local function Cursor()
        local _, y = GetCursorPosition()
        return y / thumb:GetEffectiveScale()
    end
    local function Stop() thumb:SetScript("OnUpdate", nil) end
    thumb:SetScript("OnMouseDown", function()
        local y0, at0 = Cursor(), at
        thumb:SetScript("OnUpdate", function() To(at0 + (y0 - Cursor()) / math.max(1, travel) * max) end)
    end)
    thumb:SetScript("OnMouseUp", Stop)
    thumb:SetScript("OnHide", Stop)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(_, delta) To(at - delta * STEP) end)
    s.child = child
    s.To = To
    s.Part = function(v) To(v * max) end
    s.See = function(y, h)
        local shown = s:GetHeight()
        if y < at then To(y) elseif y + h > at + shown then To(y + h - shown) end
    end
    s.Fit = function(total)
        local shown = s:GetHeight()
        child:SetSize(s:GetWidth(), math.max(shown, total))
        max = math.max(0, total - shown)
        local h = math.min(shown, math.max(30, shown * shown / math.max(shown, total, 1)))
        travel = shown - h
        thumb:SetHeight(math.max(1, h))
        track:SetShown(max > 0)
        To(at)
    end
    return s
end

local function Tracked(id) return Call(C_QuestLog.GetQuestWatchType, id) ~= nil end

local function Track(id)
    if type(QuestMapQuestOptions_TrackQuest) == "function" then Call(QuestMapQuestOptions_TrackQuest, id) end
    Quests.Queue()
end

local function CanShare(id) return IsInGroup() and Call(C_QuestLog.IsPushableQuest, id) and true or false end
local function CanAbandon(id) return Call(C_QuestLog.CanAbandonQuest, id) and true or false end
local function Share(id) if CanShare(id) then Call(QuestMapQuestOptions_ShareQuest, id) end end
local function Abandon(id) if CanAbandon(id) then Call(QuestMapQuestOptions_AbandonQuest, id) end end

local function ShowZone(id)
    if InCombatLockdown() or not C_Map.OpenWorldMap then return end
    local zone = Call(GetQuestUiMapID, id)
    if zone and zone ~= 0 and zone ~= log:GetParent():GetMapID() then Call(C_Map.OpenWorldMap, zone) end
end

local function Menu(owner, q)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(q.title)
        root:CreateButton(Tracked(q.id) and "Untrack" or "Track", function() Track(q.id) end)
        if C_SuperTrack then
            local on = C_SuperTrack.GetSuperTrackedQuestID() == q.id
            root:CreateButton(on and "Clear focus" or "Focus", function() C_SuperTrack.SetSuperTrackedQuestID(on and 0 or q.id) end)
        end
        local guide = ns:GetModule("Tracker", true)
        if guide and guide.HasSpots and guide.HasSpots() then
            root:CreateButton(guide.Pointed(q.id) and "Clear waypoint" or "Set waypoint", function() guide.Point(q.id, q.title) end)
        end
        root:CreateButton("Share", function() Share(q.id) end):SetEnabled(CanShare(q.id))
        root:CreateButton("Abandon", function() Abandon(q.id) end):SetEnabled(CanAbandon(q.id))
    end)
end

local function Goals(id, index, most)
    if Call(C_QuestLog.IsFailed, id) then return { { text = FAILED_TEXT, color = FAILED } } end
    local out, more = {}, 0
    if Call(C_QuestLog.IsComplete, id) then
        local text = Call(GetQuestLogCompletionText, index)
        return { { text = text and text ~= "" and most == math.huge and text or READY_TEXT, color = READY } }
    end
    for _, o in ipairs(Call(C_QuestLog.GetQuestObjectives, id) or {}) do
        if o.text and o.text ~= "" and (most == math.huge or not o.finished) then
            if #out < most then out[#out + 1] = { text = o.text, color = o.finished and READY or nil } else more = more + 1 end
        end
    end
    if more > 0 then out[#out].text = out[#out].text .. "  +" .. more end
    if #out == 0 then
        local _, goal = Call(GetQuestLogQuestText, index)
        if goal and goal ~= "" then out[1] = { text = goal } end
    end
    return out
end

local function PaintGoal(fs, goal)
    if goal.color then fs:SetTextColor(goal.color[1], goal.color[2], goal.color[3]) else C.Paint(fs, "sub") end
end

local function Read()
    local zones, by, total = {}, {}, 0
    local zone
    for i = 1, (Call(C_QuestLog.GetNumQuestLogEntries)) or 0 do
        local info = Call(C_QuestLog.GetInfo, i)
        if info and info.isHeader then
            zone = { name = info.title, index = i, shut = info.isCollapsed, quests = {} }
            zones[#zones + 1] = zone
        elseif info and not info.isHidden and not info.isTask and (not info.isBounty or Call(C_QuestLog.IsComplete, info.questID)) then
            if not zone then
                zone = { name = "Quests", quests = {} }
                zones[1] = zone
            end
            local q = { id = info.questID, index = i, title = info.title or "", level = info.difficultyLevel or info.level, zone = zone.name }
            zone.quests[#zone.quests + 1] = q
            by[q.id] = q
            total = total + 1
        end
    end
    return zones, by, total
end

local function Level(id)
    if not (GetDifficultyColor and C_PlayerInfo and C_PlayerInfo.GetContentDifficultyQuestForPlayer) then return end
    return Call(GetDifficultyColor, Call(C_PlayerInfo.GetContentDifficultyQuestForPlayer, id))
end

local function OnHead(self)
    local z = self.zone
    if not z.index then return end
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    Call(z.shut and ExpandQuestHeader or CollapseQuestHeader, z.index)
    Quests.Queue()
end

local function MakeHead()
    local b = CreateFrame("Button", nil, list.child)
    b:SetHeight(HEAD_H)
    b.name = Text(b, 14, "title")
    b.name:SetPoint("LEFT", b, "LEFT", 4, 0)
    b.name:SetPoint("RIGHT", b, "RIGHT", -52, 0)
    b.count = Text(b, 12, "sub")
    b.count:SetPoint("RIGHT", b, "RIGHT", -26, 0)
    b.sign = Text(b, 17, "title")
    b.sign:SetPoint("CENTER", b, "RIGHT", -12, 0)
    Rule(b)
    Glow(b)
    b:SetScript("OnClick", OnHead)
    return b
end

local function OnRow(self, mouse)
    local q = self.quest
    if ChatFrameUtil and Call(ChatFrameUtil.TryInsertQuestLinkForQuestID, q.id) then return end
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    if IsShiftKeyDown() then
        Track(q.id)
    elseif mouse == "RightButton" then
        Menu(self, q)
    else
        reading, theirs = q.id, false
        reader.scroll.To(0)
        ShowZone(q.id)
        Update()
    end
end

local function PaintGem(row)
    local on = Tracked(row.quest.id)
    row.gem:SetAlpha(on and 1 or (row:IsMouseOver() and 0.35 or 0))
    row.gem:SetDesaturated(not on)
end

local function MakeRow()
    local b = CreateFrame("Button", nil, list.child)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.seal = b:CreateTexture(nil, "ARTWORK", nil, 3)
    b.seal:SetSize(SEAL, SEAL)
    b.seal:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -4)
    C.IconShadow(b, b.seal)
    b.level = Text(b, 13, "sub")
    b.level:SetPoint("TOPRIGHT", b, "TOPRIGHT", -GEM_ROOM - 2, -5)
    b.name = Text(b, 14, "text")
    b.name:SetPoint("TOPLEFT", b, "TOPLEFT", NAME_X, -5)
    b.name:SetPoint("TOPRIGHT", b, "TOPRIGHT", -GEM_ROOM - LEVEL_ROOM, -5)
    b.lines = {}
    local track = CreateFrame("Button", nil, b)
    track:SetSize(GEM_ROOM, GEM_ROOM)
    track:SetPoint("RIGHT", b, "RIGHT", -1, 0)
    b.gem = track:CreateTexture(nil, "ARTWORK")
    b.gem:SetTexture(C.SkinFile("fx\\gem"))
    b.gem:SetTexCoord(0, 26 / 32, 0, 1)
    b.gem:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    b.gem:SetSize(12, 14)
    b.gem:SetPoint("CENTER")
    b.track = track
    track:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        Track(b.quest.id)
        C.Pop(b.gem, 1.5, 0.24)
    end)
    local function Over() PaintGem(b) end
    track:SetScript("OnEnter", function(self)
        Over()
        b.Feel(true)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(Tracked(b.quest.id) and "Untrack" or "Track")
        GameTooltip:Show()
    end)
    track:SetScript("OnLeave", function()
        GameTooltip:Hide()
        Over()
        b.Feel(false)
    end)
    b:SetScript("OnEnter", function()
        Over()
        C.Pop(b.seal, 1.14, 0.2)
    end)
    b:SetScript("OnLeave", Over)
    Glow(b)
    b:SetScript("OnClick", OnRow)
    return b
end

local function Take(pool, make)
    pool.used = (pool.used or 0) + 1
    local f = pool[pool.used] or make()
    pool[pool.used] = f
    f:Show()
    return f
end

local function Rest(pool)
    for i = (pool.used or 0) + 1, #pool do pool[i]:Hide() end
end

local heads, rows = {}, {}

local function PutQuest(q, y)
    local b = Take(rows, MakeRow)
    b.quest = q
    b.top = y
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", list.child, "TOPLEFT", 0, -y)
    b:SetPoint("TOPRIGHT", list.child, "TOPRIGHT", 0, -y)
    b.level:SetText(q.level and q.level > 0 and q.level or "")
    local c = Level(q.id)
    if c then b.level:SetTextColor(c.r, c.g, c.b) end
    b.name:SetText(q.title)
    b.seal:SetTexture(ns.Icons[Call(C_QuestLog.IsComplete, q.id) and "seal_ready" or "seal_norm"])
    local goals = Goals(q.id, q.index, MAX_LINES)
    for i = 1, math.max(#goals, #b.lines) do
        local fs, goal = b.lines[i], goals[i]
        if goal and not fs then
            fs = Text(b, 12, "sub")
            fs:SetPoint("TOPLEFT", b, "TOPLEFT", NAME_X, -9 - LINE_H * i)
            fs:SetPoint("TOPRIGHT", b, "TOPRIGHT", -GEM_ROOM, -9 - LINE_H * i)
            b.lines[i] = fs
        end
        fs:SetShown(goal ~= nil)
        if goal then
            fs:SetText((goal.text:gsub("%s+", " ")))
            PaintGoal(fs, goal)
        end
    end
    local h = 28 + LINE_H * #goals
    b:SetHeight(h)
    PaintGem(b)
    return y + h + ROW_GAP
end

local function Matches(q, ask)
    if q.title:lower():find(ask, 1, true) then return true end
    for _, goal in ipairs(Goals(q.id, q.index, math.huge)) do
        if goal.text:lower():find(ask, 1, true) then return true end
    end
end

local function ShowList(zones)
    heads.used, rows.used = 0, 0
    local ask = strtrim(pane.search:GetText() or ""):lower()
    local y = 0
    for _, z in ipairs(zones) do
        local quests = z.quests
        if ask ~= "" then
            quests = {}
            local whole = z.name:lower():find(ask, 1, true)
            for _, q in ipairs(z.quests) do if whole or Matches(q, ask) then quests[#quests + 1] = q end end
        end
        if #quests > 0 then
            local open = ask ~= "" or not z.shut
            local b = Take(heads, MakeHead)
            b.zone, b.top = z, y
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", list.child, "TOPLEFT", 0, -y)
            b:SetPoint("TOPRIGHT", list.child, "TOPRIGHT", 0, -y)
            b.name:SetText(z.name)
            b.count:SetText(#quests)
            b.sign:SetText(open and "-" or "+")
            y = y + HEAD_H
            if open then
                y = y + ROW_GAP
                for _, q in ipairs(quests) do y = PutQuest(q, y) end
            end
            y = y + HEAD_GAP
        end
    end
    Rest(heads)
    Rest(rows)
    pane.none:SetShown(y == 0)
    pane.none:SetText(ask ~= "" and "No quest with that name" or "You have no quests")
    list.Fit(y)
end

local function Below(fs, text, y, x)
    fs:SetShown(text ~= nil and text ~= "")
    if not fs:IsShown() then return y end
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", reader.scroll.child, "TOPLEFT", x or 2, -y)
    fs:SetWidth(reader.scroll:GetWidth() - 4 - (x or 2))
    fs:SetText(text)
    return y + fs:GetStringHeight()
end

local function MakeGift()
    local b = CreateFrame("Button", nil, reader.scroll.child)
    b:SetHeight(ICON)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(ICON, ICON)
    b.icon:SetPoint("LEFT")
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.name = Text(b, 13, "text")
    b.name:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
    b.name:SetPoint("RIGHT")
    b.count = Text(b, 12, "text")
    b.count:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -1, 1)
    Fill(b, "HIGHLIGHT", 0.88, 0.65, 0.42, 0.12)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        Call(C_QuestLog.SetSelectedQuest, reading)
        Call(GameTooltip.SetQuestLogItem, GameTooltip, self.kind, self.slot, reading)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        local link = IsModifiedClick() and Call(GetQuestLogItemLink, self.kind, self.slot, reading)
        if link then Call(HandleModifiedItemClick, link) end
    end)
    return b
end

local gifts = {}

local function PutGifts(kind, count, get, y)
    for i = 1, count or 0 do
        local name, icon, amount, quality = Call(get, i)
        if name and name ~= "" then
            local b = Take(gifts, MakeGift)
            b.kind, b.slot, b.top = kind, i, y
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", reader.scroll.child, "TOPLEFT", 2, -y)
            b:SetPoint("TOPRIGHT", reader.scroll.child, "TOPRIGHT", -2, -y)
            b.icon:SetTexture(icon)
            b.name:SetText(name)
            b.count:SetText(amount and amount > 1 and amount or "")
            local c = quality and quality ~= 1 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
            if c then b.name:SetTextColor(c.r, c.g, c.b) else C.Paint(b.name, "text") end
            y = y + ICON + ICON_GAP
        end
    end
    return y
end

local function ShowQuest(q)
    local R = reader
    Call(C_QuestLog.SetSelectedQuest, q.id)
    R.name:SetText(q.title)
    R.zone:SetText(q.zone .. (q.level and q.level > 0 and "  -  Level " .. q.level or ""))
    local story, goal = Call(GetQuestLogQuestText, q.index)
    local y = Below(R.story, story, 2)
    y = Below(R.goalHead, "Objective", y + 14) + 5
    y = Below(R.goal, goal, y)
    local goals = Goals(q.id, q.index, math.huge)
    if #goals == 1 and goals[1].text == goal then goals = {} end
    for i = 1, math.max(#goals, #R.goals) do
        local fs = R.goals[i]
        if not fs then
            fs = Text(R.scroll.child, 13, "sub", true)
            R.goals[i] = fs
        end
        if goals[i] then PaintGoal(fs, goals[i]) end
        y = Below(fs, goals[i] and "- " .. goals[i].text, y + (goals[i] and 5 or 0), 8)
    end

    gifts.used = 0
    local choices = Call(GetNumQuestLogChoices, q.id, true) or 0
    local rewards = Call(GetNumQuestLogRewards) or 0
    local money, xp = Call(GetQuestLogRewardMoney) or 0, Call(GetQuestLogRewardXP) or 0
    local any = choices + rewards + money + xp > 0
    if any then y = y + 14 end
    y = Below(R.giftHead, any and "Rewards" or nil, y)
    if any then y = y + 6 end
    if choices > 1 then y = Below(R.pick, "Choose one of these", y) + 5 else R.pick:Hide() end
    y = PutGifts("choice", choices, GetQuestLogChoiceInfo, y)
    if choices > 1 and rewards + money + xp > 0 then y = Below(R.also, "You also receive", y + 2) + 5 else R.also:Hide() end
    y = PutGifts("reward", rewards, GetQuestLogRewardInfo, y)
    local coins = money > 0 and (Call(GetMoneyString, money, true) or "") or ""
    if xp > 0 then coins = coins .. (coins ~= "" and "    " or "") .. (Call(BreakUpLargeNumbers, xp) or xp) .. " XP" end
    y = Below(R.coins, coins, y + 2)
    Rest(gifts)
    R.scroll.Fit(y + 6)

    R.track.text:SetText(Tracked(q.id) and "Untrack" or "Track")
    Enable(R.share, CanShare(q.id))
    Enable(R.drop, CanAbandon(q.id))
end

Update = function()
    if not pane:IsVisible() then return end
    local session = log.QuestSessionManagement
    local lift = session and session:IsShown() and session:GetHeight() or 0
    if pane.lift ~= lift then
        pane.lift = lift
        pane:SetPoint("BOTTOMRIGHT", pane.box, "BOTTOMRIGHT", -3, 3 + lift)
    end
    local zones, by, total = Read()
    local q = reading and by[reading]
    if not q then reading, theirs = nil, false end
    pane.count:SetText(total .. " of " .. (Call(C_QuestLog.GetMaxNumQuestsCanAccept) or 40))
    pane.front:SetShown(not q)
    reader:SetShown(q ~= nil)
    if q then ShowQuest(q) else ShowList(zones) end
end

Quests.Queue = function()
    if queued or not pane or not pane:IsVisible() then return end
    queued = true
    C_Timer.After(DELAY, function()
        queued = false
        Update()
    end)
end

local function BuildList()
    local front = CreateFrame("Frame", nil, pane)
    front:SetAllPoints(pane)
    pane.front = front
    local title = Text(front, 17, "title")
    local gem = front:CreateTexture(nil, "ARTWORK", nil, 3)
    gem:SetTexture(C.SkinFile("fx\\gem_seal"))
    gem:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    gem:SetSize(22, 22)
    gem:SetPoint("LEFT", front, "TOPLEFT", PAD, -21)
    title:SetPoint("LEFT", gem, "RIGHT", 6, 0)
    title:SetText("Quests")
    pane.count = Text(front, 12, "sub")
    pane.count:SetPoint("LEFT", title, "RIGHT", 8, -1)

    local field = CreateFrame("Frame", nil, front)
    field:SetSize(122, 26)
    field:SetPoint("TOPRIGHT", front, "TOPRIGHT", -PAD, -8)
    local under = field:CreateTexture(nil, "ARTWORK")
    under:SetPoint("BOTTOMLEFT")
    under:SetPoint("BOTTOMRIGHT")
    under:SetHeight(1)
    under:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.5)
    local e = CreateFrame("EditBox", nil, field)
    e:SetPoint("TOPLEFT", field, "TOPLEFT", 3, 0)
    e:SetPoint("BOTTOMRIGHT", field, "BOTTOMRIGHT", -3, 0)
    e:SetAutoFocus(false)
    e:SetMaxLetters(40)
    C.StyleText(e, 13)
    C.Paint(e, "text")
    local hint = Text(field, 13, "sub")
    hint:SetPoint("LEFT", field, "LEFT", 3, 0)
    hint:SetText("Search")
    local function Hint() hint:SetShown((e:GetText() or "") == "" and not e:HasFocus()) end
    e:SetScript("OnEditFocusGained", Hint)
    e:SetScript("OnEditFocusLost", Hint)
    e:SetScript("OnEnterPressed", function() e:ClearFocus() end)
    e:SetScript("OnEscapePressed", function()
        e:SetText("")
        e:ClearFocus()
    end)
    e:SetScript("OnTextChanged", function()
        Hint()
        Quests.Queue()
    end)
    pane.search = e

    list = Scroller(front)
    list:SetPoint("TOPLEFT", front, "TOPLEFT", PAD, -44)
    list:SetPoint("BOTTOMRIGHT", front, "BOTTOMRIGHT", -PAD - BAR, PAD)
    pane.none = Text(front, 13, "sub")
    pane.none:SetPoint("TOPLEFT", list, "TOPLEFT", 4, -4)
end

local function BuildReader()
    reader = CreateFrame("Frame", nil, pane)
    reader:SetAllPoints(pane)
    reader:Hide()
    local R = reader
    R.goals = {}
    local back = CreateFrame("Button", nil, R)
    back:SetSize(28, 28)
    back:SetPoint("TOPLEFT", R, "TOPLEFT", PAD, -PAD)
    local marks = {}
    for i = 1, 2 do
        local mark = back:CreateTexture(nil, i == 1 and "ARTWORK" or "HIGHLIGHT")
        marks[i] = mark
        mark:SetTexture(Quests.Mark("back"))
        mark:SetSize(17, 17)
        mark:SetPoint("CENTER")
        local c = C.Color("title")
        mark:SetVertexColor(c[1], c[2], c[3])
        if i == 2 then mark:SetBlendMode("ADD") end
    end
    C.Feel(back, function(at, push) for _, mark in ipairs(marks) do mark:SetSize(17 + 2 * at - 3 * push, 17 + 2 * at - 3 * push) end end)
    back:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        reading, theirs = nil, false
        Update()
    end)
    R.back = back
    local narrator = _G.QuestNarratorAPI
    if narrator and narrator.AttachQuestButton then
        R.voice = narrator.AttachQuestButton(R, function() return reading end)
        R.voice:SetPoint("TOPRIGHT", R, "TOPRIGHT", -PAD, -PAD)
    end
    R.name = Text(R, 15, "title")
    R.name:SetPoint("TOPLEFT", back, "TOPRIGHT", 9, 1)
    R.name:SetPoint("TOPRIGHT", R, "TOPRIGHT", R.voice and -PAD - 36 or -PAD, 1 - PAD)
    R.zone = Text(R, 12, "sub")
    R.zone:SetPoint("TOPLEFT", R.name, "BOTTOMLEFT", 0, -3)
    R.zone:SetPoint("TOPRIGHT", R.name, "BOTTOMRIGHT", 0, -3)
    local line = R:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", back, "BOTTOMLEFT", 0, -8)
    line:SetPoint("TOPRIGHT", R, "TOPRIGHT", -PAD, -PAD - 36)
    line:SetHeight(1)
    C.PaintLine(line, 0.6)

    R.scroll = Scroller(R)
    R.scroll:SetPoint("TOPLEFT", R, "TOPLEFT", PAD, -56)
    R.scroll:SetPoint("BOTTOMRIGHT", R, "BOTTOMRIGHT", -PAD - BAR, FOOT + 8)
    local inside = R.scroll.child
    R.story = Text(inside, 14, "text", true)
    R.goalHead = Text(inside, 14, "title")
    R.goal = Text(inside, 13, "text", true)
    R.giftHead = Text(inside, 14, "title")
    R.pick = Text(inside, 12, "sub")
    R.also = Text(inside, 12, "sub")
    R.coins = Text(inside, 13, "text")

    local w = math.floor((pane:GetWidth() - 2 * PAD - 12) / 3)
    if w < 60 then w = 96 end
    for i, spec in ipairs({ { "track", "Track", Track }, { "share", "Share", Share }, { "drop", "Abandon", Abandon } }) do
        local b = Button(R, w, 28, spec[2])
        b:SetPoint("BOTTOMLEFT", R, "BOTTOMLEFT", PAD + (i - 1) * (w + 6), PAD)
        b:SetScript("OnClick", function(self)
            if not reading or self.off then return end
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            spec[3](reading)
        end)
        R[spec[1]] = b
    end
end

local function Follow(id)
    if type(id) ~= "number" then return end
    if reading ~= id then reader.scroll.To(0) end
    reading, theirs = id, true
    Update()
end

local function Unfollow()
    if not theirs then return end
    reading, theirs = nil, false
    Quests.Queue()
end

local function CoverTheirs(level)
    local scroll, details = _G.QuestScrollFrame, log.DetailsFrame
    if scroll then scroll:SetAlpha(0) end
    if not details then return end
    details:SetAlpha(0)
    local back = details.BackFrame and details.BackFrame.BackButton
    if not back then return end
    back:ClearAllPoints()
    back:SetPoint("TOPLEFT", reader.back, "TOPLEFT")
    back:SetPoint("BOTTOMRIGHT", reader.back, "BOTTOMRIGHT")
    local function Raise() back:SetFrameLevel(level + 60) end
    details:HookScript("OnShow", Raise)
    Raise()
    Quests.theirBack = back
end

local function Aimed()
    local nav, scroll = _G.SmartNavigation, _G.QuestScrollFrame
    local b = nav and nav.currentButton
    if not (b and scroll) or nav:GetAlpha() == 0 then return end
    if reader:IsShown() then
        if b.type ~= "choice" and b.type ~= "reward" then return end
        for i = 1, gifts.used or 0 do
            if gifts[i].kind == b.type and gifts[i].slot == b:GetID() then return gifts[i], reader.scroll end
        end
    elseif b == scroll.SearchBox then
        return pane.search
    elseif b:GetParent() == scroll.Contents then
        if b.questID then
            for i = 1, rows.used or 0 do
                if rows[i].quest.id == b.questID then return rows[i], list end
            end
        elseif b.questLogIndex then
            for i = 1, heads.used or 0 do
                if heads[i].zone.index == b.questLogIndex then return heads[i], list end
            end
        end
    end
end

local function Light(f, on)
    if f.Feel then
        f.Feel(on)
    elseif f.kind then
        if on then f:LockHighlight() else f:UnlockHighlight() end
    end
end

local function Point(f)
    local nav = _G.SmartNavigation
    local hand = nav and nav.Pointer
    if not hand then return end
    hand:ClearAllPoints()
    if f then hand:SetPoint("LEFT", f, "LEFT", HAND_X, 0) else hand:SetPoint("LEFT", nav, "LEFT") end
end

local function Aim(f)
    if f == lit then return end
    if lit then Light(lit, false) end
    lit = f
    if f then Light(f, true) end
    Point(f)
end

local function Watch()
    local scroll = _G.QuestScrollFrame
    local words = scroll and scroll.SearchBox and scroll.SearchBox:GetText() or ""
    if (pane.search:GetText() or "") ~= words then pane.search:SetText(words) end
    local page = log.DetailsFrame and log.DetailsFrame.ScrollFrame
    if page and reader:IsShown() then
        local most = page:GetVerticalScrollRange() or 0
        local part = most > 0 and page:GetVerticalScroll() / most or 0
        if part ~= eye.part then
            eye.part = part
            reader.scroll.Part(part)
        end
    end
    local f, inside = Call(Aimed)
    local fresh = f ~= lit
    Aim(f)
    if fresh and inside then
        local top = f.top > HEAD_H + ROW_GAP and f.top or 0
        inside.See(top, f.top - top + f:GetHeight())
    end
end

Quests.SetPad = function(on)
    if not pane then return end
    pad = on and true or false
    if pad and not theirs then reading = nil end
    if pad and not skipped and SmartNavigation_MarkFrameIgnored and not InCombatLockdown() then
        skipped = true
        SmartNavigation_MarkFrameIgnored(pane)
    end
    if not eye then
        if not pad then return end
        eye = CreateFrame("Frame", nil, pane)
        eye:SetAllPoints(pane)
        eye:SetFrameLevel(pane:GetFrameLevel() + 80)
        local rest = 0
        eye:SetScript("OnUpdate", function(_, elapsed)
            rest = rest - elapsed
            if rest > 0 then return end
            rest = WATCH
            Watch()
        end)
        eye:SetScript("OnHide", function() Aim(nil) end)
    end
    eye:EnableMouse(pad)
    eye:SetShown(pad)
    local R = reader
    for _, b in ipairs({ R.back, R.track, R.share, R.drop }) do b:SetShown(not pad) end
    R.back:SetWidth(pad and 1 or 28)
    R.scroll:SetPoint("BOTTOMRIGHT", R, "BOTTOMRIGHT", -PAD - BAR, pad and PAD or FOOT + 8)
    local icon = _G.QuestScrollFrame and _G.QuestScrollFrame.GamepadSearchFocusIcon
    if icon and pad then
        icon:SetIgnoreParentAlpha(true)
        icon:SetFrameLevel(pane:GetFrameLevel() + 90)
        icon:ClearAllPoints()
        icon:SetPoint("RIGHT", pane.search, "LEFT", -5, 0)
    end
    Quests.Queue()
end

Quests.Build = function(frame, box, art, mark)
    if pane then return end
    log, Quests.Art, Quests.Mark = frame, art, mark
    pane = CreateFrame("Frame", nil, frame.QuestsFrame or frame)
    local level = frame:GetFrameLevel() + 300
    pane:SetFrameStrata("HIGH")
    pane:SetFrameLevel(level)
    pane:EnableMouse(true)
    pane:EnableMouseWheel(true)
    pane:SetScript("OnMouseWheel", function() end)
    pane.box, pane.lift = box, 0
    pane:SetPoint("TOPLEFT", box, "TOPLEFT", 3, -3)
    pane:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -3, 3)
    BuildList()
    BuildReader()
    CoverTheirs(level)
    pane.list, pane.reader, pane.heads, pane.rows, pane.gifts = list, reader, heads, rows, gifts
    Quests.pane = pane

    hooksecurefunc("QuestMapFrame_ShowQuestDetails", Follow)
    hooksecurefunc("QuestMapFrame_CloseQuestDetails", Unfollow)
    pane:SetScript("OnShow", Update)
    pane:SetScript("OnSizeChanged", Quests.Queue)
    pane:SetScript("OnEvent", Quests.Queue)
    for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_LEVEL_UP", "GET_ITEM_INFO_RECEIVED" }) do pcall(pane.RegisterEvent, pane, e) end
end
