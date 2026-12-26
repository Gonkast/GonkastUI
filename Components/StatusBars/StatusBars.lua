local _, ns = ...

local M = ns:NewModule("StatusBars")
M.label = "XP/rep/honor bars"
M.defaults = { profile = {
    hideBlizzard = true,
    xpWheel = true,
    preferXP = false,
} }

local C = ns.Canvas
local API = ns.API
local XP_COLOR = { 0.62, 0.30, 0.88 }
local RESTED_COLOR = { 0.30, 0.55, 0.95 }
local HONOR_COLOR = { 0.85, 0.28, 0.22 }
local SPAN = 100

local Quarantine = ns.Blizzard.Quarantine

local function XPState()
    local level = UnitLevel("player")
    local maxed = (IsPlayerAtEffectiveMaxLevel and IsPlayerAtEffectiveMaxLevel())
        or (IsXPUserDisabled and IsXPUserDisabled())
    local cur, max = UnitXP("player") or 0, UnitXPMax("player") or 0
    if max <= 0 then maxed = true end
    local rested = GetXPExhaustion and GetXPExhaustion() or 0
    return level, maxed, cur, max, rested
end

local RENOWN_COLOR = { 0.20, 0.62, 0.90 }
local function Try(f, ...)
    if type(f) ~= "function" then return end
    local ok, a, b, c, d, e, g = pcall(f, ...)
    if ok then return a, b, c, d, e, g end
end
local function RepState()
    local name, reaction, low, high, value, id
    local CR = C_Reputation
    if CR and CR.GetWatchedFactionData then
        local d = Try(CR.GetWatchedFactionData)
        if type(d) ~= "table" or not d.factionID or d.factionID == 0 then return end
        name, reaction, id = d.name, d.reaction, d.factionID
        low, high, value = d.currentReactionThreshold, d.nextReactionThreshold, d.currentStanding
    else
        name, reaction, low, high, value, id = Try(GetWatchedFactionInfo)
    end
    if not name or name == "" then return end
    if not (API.IsSafeNumber(low) and API.IsSafeNumber(high) and API.IsSafeNumber(value)) then return end
    local standing = _G["FACTION_STANDING_LABEL" .. tostring(reaction)] or ""
    local col = FACTION_BAR_COLORS and FACTION_BAR_COLORS[reaction]
    local color = col and { col.r, col.g, col.b } or { 0.2, 0.6, 0.2 }
    local rep = { name = name, standing = standing, cur = value - low, max = high - low, color = color }
    local friend = id and C_GossipInfo and Try(C_GossipInfo.GetFriendshipReputation, id)
    if type(friend) == "table" and (friend.friendshipFactionID or 0) > 0 then
        rep.standing = friend.reaction or standing
        if friend.nextThreshold then
            rep.cur, rep.max = friend.standing - friend.reactionThreshold, friend.nextThreshold - friend.reactionThreshold
        else
            rep.cur, rep.max = 1, 0
        end
    elseif id and CR and CR.IsMajorFaction and Try(CR.IsMajorFaction, id) then
        local m = C_MajorFactions and Try(C_MajorFactions.GetMajorFactionData, id)
        if type(m) == "table" then
            rep.standing = "Renown " .. (m.renownLevel or "")
            rep.cur, rep.max, rep.color = m.renownReputationEarned or 0, m.renownLevelThreshold or 0, RENOWN_COLOR
        end
    end
    rep.full = rep.max <= 0
    rep.frac = rep.full and 1 or math.max(0, math.min(1, rep.cur / rep.max))
    return rep
end

local function HonorState()
    if not (ns.IsRetailContent and UnitHonor and UnitHonorMax and UnitHonorLevel) then return end
    local watching = IsWatchingHonorAsXP and Try(IsWatchingHonorAsXP)
    local lvl = Try(UnitHonorLevel, "player")
    local cur, max = Try(UnitHonor, "player"), Try(UnitHonorMax, "player")
    if not (API.IsSafeNumber(cur) and API.IsSafeNumber(max) and max > 0) then return end
    if not watching and (not API.IsSafeNumber(lvl) or lvl <= 0) and cur <= 0 then return end
    return {
        level = API.IsSafeNumber(lvl) and lvl or 0,
        cur = cur, max = max,
        frac = math.max(0, math.min(1, cur / max)),
        color = HONOR_COLOR,
        watching = watching and true or false,
    }
end

local function Modes(maxed, rep, honor)
    local list = {}
    if not maxed then list[#list + 1] = "xp" end
    if rep then list[#list + 1] = "rep" end
    if honor then list[#list + 1] = "honor" end
    return list
end

local function ActiveMode(self, maxed, rep, honor)
    local list = Modes(maxed, rep, honor)
    if #list == 0 then return nil, list end
    local want = self.db.profile.wheelMode
    if not want then
        if rep and not (self.db.profile.preferXP and not maxed) then want = "rep"
        elseif honor and honor.watching and maxed then want = "honor"
        elseif not maxed then want = "xp"
        else want = list[1] end
    end
    for _, m in ipairs(list) do if m == want then return m, list end end
    return list[1], list
end

local function SetProgress(cd, p)
    if p <= 0 then cd:Hide() return end
    cd:Show()
    p = math.min(p, 1)
    if cd.Resume then pcall(cd.Resume, cd) end
    cd:SetCooldown(GetTime() - (1 - p) * SPAN, SPAN)
    if cd.Pause then pcall(cd.Pause, cd) end
end

M.XPState, M.Progress = XPState, SetProgress
local SWIPE = 0.9

local function State(self)
    local level, maxed, cur, max, rested = XPState()
    local rep, honor = RepState(), HonorState()
    local mode = ActiveMode(self, maxed, rep, honor)
    if not mode then return level end
    local c = mode == "rep" and rep.color or mode == "honor" and honor.color
        or (rested and rested > 0) and RESTED_COLOR or XP_COLOR
    local frac = mode == "rep" and rep.frac or mode == "honor" and honor.frac or cur / max
    local text = mode == "rep" and rep.name or mode == "honor" and (HONOR or "Honor") .. " " .. honor.level
        or (LEVEL or "Level") .. " " .. (level or "")
    return level, mode, c, frac, text, mode == "xp" and math.min(1, (cur + (rested or 0)) / max) or nil
end

local function Update(self)
    if self.UpdateLong then self:UpdateLong(State(self)) end
    local btn, w = self.button, self.wheel
    if not btn then return end
    local level, mode, c, frac = State(self)
    btn.level:SetText(level or "")
    if not mode then
        w.cd:Hide()
        self.Finish(w, 0, 1, 1, 1)
        w.value:SetText("Max")
        w.value:SetTextColor(1, 1, 1)
        return
    end
    local r, g, b = C.FillColor(c[1], c[2], c[3])
    w.cd:SetSwipeColor(r, g, b, SWIPE)
    self.Finish(w, frac, r, g, b)
    if w:IsShown() then SetProgress(w.cd, frac) end
    w.value:SetFormattedText("%d%%", math.floor(frac * 100))
    w.value:SetTextColor(c[1] + (1 - c[1]) * 0.55, c[2] + (1 - c[2]) * 0.55, c[3] + (1 - c[3]) * 0.55)
end

local function ShowTooltip(self, owner)
    local level, maxed, cur, max, rested = XPState()
    GameTooltip_SetDefaultAnchor(GameTooltip, owner or self.button)
    local t = C.Color("title")
    GameTooltip:AddLine((LEVEL or "Level") .. " " .. (level or ""), t[1], t[2], t[3])
    if maxed then
        GameTooltip:AddLine(MAX_PLAYER_LEVEL_TEXT or "Max level", 1, 1, 1)
    else
        GameTooltip:AddDoubleLine(XP or "XP", string.format("%s / %s  (%.1f%%)",
            BreakUpLargeNumbers(cur), BreakUpLargeNumbers(max), cur / max * 100), 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine("Remaining", BreakUpLargeNumbers(max - cur), 0.8, 0.8, 0.8, 0.8, 0.8, 0.8)
        if rested and rested > 0 then
            GameTooltip:AddDoubleLine(TUTORIAL_TITLE26 or "Rested", string.format("%s  (%.0f%%)",
                BreakUpLargeNumbers(rested), rested / max * 100), RESTED_COLOR[1], RESTED_COLOR[2], RESTED_COLOR[3],
                RESTED_COLOR[1], RESTED_COLOR[2], RESTED_COLOR[3])
        end
    end
    local rep, honor = RepState(), HonorState()
    if rep then
        local c = rep.color
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(rep.name, rep.standing, t[1], t[2], t[3],
            c[1] + (1 - c[1]) * 0.4, c[2] + (1 - c[2]) * 0.4, c[3] + (1 - c[3]) * 0.4)
        if not rep.full then
            GameTooltip:AddDoubleLine(REPUTATION or "Reputation", string.format("%s / %s  (%.1f%%)",
                BreakUpLargeNumbers(rep.cur), BreakUpLargeNumbers(rep.max), rep.frac * 100), 1, 1, 1, 1, 1, 1)
        end
    end
    if honor then
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(HONOR or "Honor", (LEVEL or "Level") .. " " .. honor.level, t[1], t[2], t[3],
            HONOR_COLOR[1] + 0.15, HONOR_COLOR[2] + 0.35, HONOR_COLOR[3] + 0.35)
        GameTooltip:AddDoubleLine(HONOR or "Honor", string.format("%s / %s  (%.1f%%)",
            BreakUpLargeNumbers(honor.cur), BreakUpLargeNumbers(honor.max), honor.frac * 100), 1, 1, 1, 1, 1, 1)
    end
    local _, list = ActiveMode(self, maxed, rep, honor)
    if #list > 1 then
        GameTooltip:AddLine(owner and "Right click: show another bar" or "Right click: cycle wheel mode", 0.6, 0.6, 0.6)
    end
    if owner then GameTooltip:Show() return end
    local map = ns:GetModule("Minimap", true)
    if map and map.HasDrawer and map:HasDrawer() then
        GameTooltip:AddLine("Click: addon buttons", 0.6, 0.6, 0.6)
    end
    if self.dial then
        GameTooltip:AddLine("Mouse wheel: tracking, calendar and more", 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end

local function NextMode(self)
    local _, maxed = XPState()
    local mode, list = ActiveMode(self, maxed, RepState(), HonorState())
    if #list < 2 then return false end
    local idx = 1
    for i, m in ipairs(list) do if m == mode then idx = i break end end
    local nextMode = list[idx % #list + 1]
    self.db.profile.wheelMode = nextMode
    self.db.profile.preferXP = nextMode == "xp"
    Update(self)
    return true
end

M.ShowTooltip, M.NextMode = ShowTooltip, NextMode

local function ShowPage(self, page)
    if page.key == "level" then return ShowTooltip(self) end
    local t = C.Color("title")
    GameTooltip_SetDefaultAnchor(GameTooltip, self.button)
    GameTooltip:AddLine(page.title, t[1], t[2], t[3])
    GameTooltip:AddLine(page.line, 1, 1, 1)
    GameTooltip:AddLine("Mouse wheel: next", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local FADE = 0.25
local function FadeTo(w, target)
    w.target = target
    if target > 0 then w:Show() end
    w:SetScript("OnUpdate", function(f, elapsed)
        local a = f:GetAlpha()
        local step = elapsed / FADE
        a = (f.target > a) and math.min(f.target, a + step) or math.max(f.target, a - step)
        f:SetAlpha(a)
        if a == f.target then
            f:SetScript("OnUpdate", nil)
            if a == 0 then f:Hide() end
        end
    end)
end

local MASKS = "Interface\\AddOns\\GonkastUI\\Media\\Masks\\"
local LIP_ALPHA = 0.5
local function Sink(w, over, art, size)
    w.live = {}
    for i, name in ipairs({ "edge", "lip" }) do
        local t = over:CreateTexture(nil, "BACKGROUND", nil, -8 + i)
        t:SetTexture(art)
        t:SetPoint("CENTER", w, "CENTER")
        t:SetSize(size, size)
        local m = over:CreateMaskTexture()
        m:SetTexture(MASKS .. name, "CLAMP", "CLAMP")
        m:SetAllPoints(t)
        t:AddMaskTexture(m)
        t.turn = m
        w[name], w.live[i] = t, t
    end
    w.edge:SetVertexColor(0, 0, 0)
    w.lip:SetBlendMode("ADD")
    local shade = over:CreateTexture(nil, "BACKGROUND", nil, -5)
    shade:SetTexture(C.SkinTga("xp_ring_innershadow"))
    shade:SetPoint("CENTER", w, "CENTER")
    shade:SetSize(size, size)
end

local function Finish(w, frac, r, g, b)
    local on = frac > 0 and frac < 1
    for _, t in ipairs(w.live) do
        t:SetShown(on)
        t.turn:SetRotation(frac * 2 * math.pi)
    end
    w.lip:SetVertexColor(0.4 + r * 0.6, 0.4 + g * 0.6, 0.4 + b * 0.6, LIP_ALPHA)
end

M.Finish = Finish

local CIRCLE = [[Interface\AddOns\GonkastUI\Media\Masks\circle.tga]]
local function BuildWheel(self)
    local me, map, ring = C.Get("minimap-medallion"), C.Get("minimap-map"), C.Get("minimap-ring")
    if not (me and map) then return end
    local g = C.Group("XPWheelGroup", "BOTTOMRIGHT", "MEDIUM")
    C.Seat(g, "minimap")

    local btn = CreateFrame("Frame", "GonkastUIXPButton", g)
    C.Place(btn, nil, g, me)
    btn:SetFrameLevel(g:GetFrameLevel() + 20)
    btn:EnableMouse(true)
    C.Image(btn, "minimap-medallion", "BACKGROUND", -6)
    local disc = btn:CreateTexture(nil, "BACKGROUND")
    C.ApplyTexture(disc, "fx/soft_disc")
    disc:SetPoint("CENTER", btn, "CENTER", 0, 0)
    disc:SetSize(me.w * 0.78, me.h * 0.78)
    btn.level = btn:CreateFontString(nil, "OVERLAY")
    local le = C.Get("minimap-level")
    C.StyleText(btn.level, le and le.font or 15)
    C.Paint(btn.level, "title")
    btn.level:SetJustifyH("CENTER")
    btn.level:SetJustifyV("MIDDLE")
    btn.level:SetPoint("CENTER", btn, "CENTER", 0, 1)
    self.button = btn

    local size = ring and math.floor(ring.w * C.Art("ringHole") * 2 + 0.5) or map.w
    local cx, cy = map.x + map.w / 2, map.y + map.h / 2
    local w = CreateFrame("Frame", nil, g)
    C.Place(w, nil, g, { x = cx - size / 2, y = cy - size / 2, w = size, h = size })
    w:SetFrameLevel(g:GetFrameLevel() + 2)
    w:SetAlpha(0)
    w:Hide()
    local back = w:CreateTexture(nil, "BACKGROUND")
    back:SetTexture(CIRCLE)
    back:SetVertexColor(0.02, 0.018, 0.016, 1)
    back:SetPoint("CENTER", w, "CENTER")
    back:SetSize(size + 4, size + 4)
    local frame = w:CreateTexture(nil, "ARTWORK")
    frame:SetAllPoints(w)
    C.ApplyTexture(frame, "skin/10_xp_wheel")

    local cd = CreateFrame("Cooldown", nil, w)
    local fill = size * C.Art("xpFill")
    cd:SetSize(fill, fill)
    cd:SetPoint("CENTER", w, "CENTER")
    cd:SetFrameLevel(w:GetFrameLevel() + 1)
    local art = C.Texture("skin/xp_fill_ring") .. "_big"
    cd:SetSwipeTexture(art)
    cd:SetDrawEdge(false)
    cd:SetDrawBling(false)
    cd:SetHideCountdownNumbers(true)
    cd:SetReverse(false)
    w.cd = cd

    local top = CreateFrame("Frame", nil, w)
    top:SetAllPoints(w)
    top:SetFrameLevel(cd:GetFrameLevel() + 2)
    Sink(w, top, art, fill)
    local lip = top:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.ApplyTexture(lip, "fx/round_lip_shadow")
    lip:SetAllPoints(w)
    for k, d0 in ipairs({ { 1, 0.48 }, { 1, 0.56 }, { 0.8, 0.66 } }) do
        local d = top:CreateTexture(nil, "BACKGROUND", nil, 1 + k)
        C.ApplyTexture(d, "fx/soft_disc")
        d:SetVertexColor(0, 0, 0, d0[1])
        d:SetPoint("CENTER", w, "CENTER", 0, 0)
        d:SetSize(size * d0[2], size * d0[2])
    end
    w.value = top:CreateFontString(nil, "OVERLAY")
    C.StyleText(w.value, 26)
    w.value:SetPoint("CENTER", w, "CENTER", 0, 0)
    self.wheel = w

    local over, plain = false, C.Like() ~= nil
    local minimap = ns:GetModule("Minimap", true)
    if minimap and minimap:IsEnabled() and minimap.BuildDial then
        self.dial = minimap:BuildDial(btn, btn.level, function(page)
            if not over then return end
            if plain and page.key == "level" then return GameTooltip:Hide() end
            FadeTo(w, page.key == "level" and 1 or 0)
            Update(self)
            ShowPage(self, page)
        end)
        btn:EnableMouseWheel(true)
        btn:SetScript("OnMouseWheel", function(_, d) self.dial.Turn(d > 0 and -1 or 1) end)
    end
    btn:SetScript("OnEnter", function()
        over = true
        local page = self.dial and self.dial.Page()
        if page and page.key ~= "level" then return ShowPage(self, page) end
        if plain then return end
        FadeTo(w, 1)
        Update(self)
        ShowTooltip(self)
    end)
    btn:SetScript("OnMouseUp", function(_, button)
        local page = self.dial and self.dial.Page()
        if page and page.click then
            GameTooltip:Hide()
            page.click(btn)
            return
        end
        if button ~= "RightButton" then
            local map = ns:GetModule("Minimap", true)
            if map and map.ToggleDrawer then map:ToggleDrawer() end
            return
        end
        if NextMode(self) and not plain then ShowTooltip(self) end
    end)
    btn:SetScript("OnLeave", function()
        over = false
        if self.dial then self.dial.Home() end
        FadeTo(w, 0)
        GameTooltip:Hide()
    end)
    if self.dial and self.dial.Feel then self.dial.Feel() end

    if ns.Pad and ns.Pad.OnMenu and not plain then
        ns.Pad.OnMenu(function(open)
            if over then return end
            if open then Update(self) end
            FadeTo(w, open and 1 or 0)
        end)
    end
end

local function Watch(self)
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION",
        "ENABLE_XP_GAIN", "DISABLE_XP_GAIN", "UPDATE_FACTION", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED",
        "HONOR_XP_UPDATE", "HONOR_LEVEL_UPDATE" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function() Update(self) end)
    Update(self)
end

M.OnEnable = function(self)
    if self.db.profile.hideBlizzard then
        Quarantine(_G.StatusTrackingBarManager)
        Quarantine(_G.MainStatusTrackingBarContainer)
        Quarantine(_G.SecondaryStatusTrackingBarContainer)
    end
    if self.db.profile.xpWheel and not self.button then BuildWheel(self) end
    if C.Like() and self.BuildLong and not self.long then self:BuildLong() end
    if (self.button or self.long) and not self.watching then
        self.watching = true
        Watch(self)
    end
end

M.Refresh = function(self)
    Update(self)
end
