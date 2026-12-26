local _, ns = ...

local M = ns:NewModule("GroupAlerts")
M.label = "Group alerts (marks, ready check, resurrection, summon, boss debuffs, loss of control)"
M.standDowns = { "MyCustomFrames" }
M.defaults = { profile = {} }

local C = ns.Canvas
local API = ns.API

local RAID_ICONS = C.RAID_ICONS
local STATUS = ns.Icons
local READY_HOLD = 8
local PARTY = { mark = { 14, -6, 24 }, status = 34, auras = { 26, 2, -6, -4 } }
local RAID = { mark = { 3, -5, 15 }, status = 19, auras = { 16, 1, -18, -4 } }
local OWN = { x = 960, y = 300, size = 46, gap = 8, n = 3 }

local units = {}
local retry = {}
local checking, hold = false, 0

local function Uf() return ns:GetModule("UnitFrames", true) end

local function PaintMark(u)
    C.PaintRaidMark(u.mark, u.unit)
end

local function ReadyState(u)
    if not checking then return end
    if checking == "done" then return u.answer == "waiting" and "notready" or u.answer end
    local ok, s = pcall(GetReadyCheckStatus, u.unit)
    u.answer = ok and API.IsSafeString(s) and s or nil
    return u.answer
end

local function Summon(unit)
    local S, K = C_IncomingSummon, Enum and Enum.SummonStatus
    if not (S and K and API.SafeBool(S.HasIncomingSummon, unit)) then return end
    local ok, s = pcall(S.IncomingSummonStatus, unit)
    if not (ok and API.IsSafeNumber(s)) then return end
    return s == K.Pending and "summon" or s == K.Accepted and "summon_yes" or s == K.Declined and "summon_no" or nil
end

local function ShowStatus(u, state)
    local t = u.status
    if state then
        t:SetTexture(STATUS[state])
        t:SetTexCoord(0, 1, 0, 1)
    end
    local shown = state and true or false
    t:SetShown(shown)
    u.statusShade:SetShown(shown and (u.statusShade.round or not u.role))
    if u.role then C.FadeWithShadow(u.role, shown and 0 or 1) end
end

local function PaintStatus(u)
    local state = ReadyState(u)
    if state and STATUS[state] then return ShowStatus(u, state) end
    local summon = Summon(u.unit)
    if summon then return ShowStatus(u, summon) end
    if UnitHasIncomingResurrection and API.SafeBool(UnitHasIncomingResurrection, u.unit) then
        return ShowStatus(u, "rez")
    end
    if UnitIsDeadOrGhost and API.SafeBool(UnitIsDeadOrGhost, u.unit) then
        return ShowStatus(u, "dead")
    end
    ShowStatus(u)
end

local function AddAnchor(slot, unit)
    local A = C_UnitAuras
    if not (A and A.AddPrivateAuraAnchor) or (slot.unit == unit and slot.id) then return end
    if slot.id then pcall(A.RemovePrivateAuraAnchor, slot.id) end
    slot.id, slot.unit = nil, unit
    if not unit then retry[slot] = nil return end
    local size = slot.size
    local ok, id = pcall(A.AddPrivateAuraAnchor, {
        unitToken = unit, auraIndex = slot.index, parent = slot.frame, isContainer = false,
        showCooldownFrame = true, showCooldownEdge = false, showCountdownNumbers = slot.numbers or false, showDispelIcon = false,
        iconInfo = {
            iconAnchor = { point = "CENTER", relativeTo = slot.frame, relativePoint = "CENTER", offsetX = 0, offsetY = 0 },
            iconWidth = size, iconHeight = size, borderScale = size / 30,
        },
    })
    slot.id = ok and id or nil
    retry[slot] = not slot.id or nil
end

local function Slot(parent, index, size, numbers)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    return { frame = f, index = index, size = size, numbers = numbers }
end

local function Attach(u, look)
    if u.mark then return end
    local top = CreateFrame("Frame", nil, u.button)
    top:SetAllPoints(u.button)
    top:SetFrameLevel(u.button:GetFrameLevel() + 14)
    local mx, my, ms = look.mark[1], look.mark[2], look.mark[3]
    u.mark = top:CreateTexture(nil, "OVERLAY", nil, 3)
    u.mark:SetTexture(RAID_ICONS)
    u.mark:SetSize(ms, ms)
    local function Spot(beside)
        u.mark:ClearAllPoints()
        if beside then u.mark:SetPoint("TOP", top, "TOP", 0, -my) else u.mark:SetPoint("TOPLEFT", top, "TOPLEFT", mx, -my) end
    end
    Spot(u.leader and u.leader:IsShown())
    if u.leader then u.leader.onSeal = Spot end
    u.mark:Hide()
    local bar = u.health.bar or u.button
    local spot = u.role or bar
    u.statusShade = top:CreateTexture(nil, "OVERLAY", nil, 1)
    C.ApplyTexture(u.statusShade, "fx/row_glow")
    u.statusShade:SetVertexColor(0, 0, 0, 0.75)
    u.statusShade:SetSize(look.status * 2.2, look.status * 1.3)
    u.statusShade:SetPoint("CENTER", spot, "CENTER", 0, 0)
    u.statusShade:Hide()
    u.status = top:CreateTexture(nil, "OVERLAY", nil, 4)
    u.status:SetSize(look.status, look.status)
    u.status:SetPoint("CENTER", spot, "CENTER", 0, 0)
    u.status:Hide()
    local round = C.IconShadow(top, u.status, "OVERLAY", 1)
    if round then
        round.round = true
        round:Hide()
        u.statusShade = round
    end
    u.private = {}
    local size, n, ax, ay = look.auras[1], look.auras[2], look.auras[3], look.auras[4]
    for i = 1, n do
        local s = Slot(top, i, size)
        s.frame:SetPoint("TOPRIGHT", top, "TOPRIGHT", ax - (i - 1) * (size + 3), -ay)
        u.private[i] = s
    end
end

local function Member(u)
    if not u.mark then return end
    for _, s in ipairs(u.private) do AddAnchor(s, u.unit) end
    if not (u.unit and UnitExists(u.unit)) then
        u.mark:Hide()
        ShowStatus(u)
        return
    end
    PaintMark(u)
    PaintStatus(u)
end

local function Each(fn)
    for _, u in ipairs(units) do
        if u.unit and u.button:IsVisible() and UnitExists(u.unit) then fn(u) end
    end
end

local OWN_DROP, OWN_LIFT = 100, 24
local function OwnDebuffs(self)
    if not (C_UnitAuras and C_UnitAuras.AddPrivateAuraAnchor) then return end
    local drop = OWN_DROP + C.TopDrop() - (C.Layout() == "legacy" and OWN_LIFT or 0)
    C.Rebase("bossdebuffs", 0, drop)
    local g = C.Group("BossDebuffGroup", "TOP", "MEDIUM")
    local w = OWN.n * OWN.size + (OWN.n - 1) * OWN.gap
    local holder = CreateFrame("Frame", "GonkastUIBossDebuffs", g)
    C.Place(holder, nil, g, { x = OWN.x - w / 2, y = OWN.y + drop, w = w, h = OWN.size })
    self.own = {}
    for i = 1, OWN.n do
        local s = Slot(holder, i, OWN.size, true)
        local side = i % 2 == 0 and -1 or 1
        s.frame:SetPoint("CENTER", holder, "CENTER", side * math.floor(i / 2) * (OWN.size + OWN.gap), 0)
        AddAnchor(s, "player")
        self.own[i] = s
    end
end

local function SkinControl()
    local f = _G.LossOfControlFrame
    if not (f and f.Icon and f.AbilityName) then return end
    for _, k in ipairs({ "RedLineTop", "RedLineBottom" }) do
        if f[k] then f[k]:SetAlpha(0) end
    end
    local ICON = 56
    if f.blackBg then
        C.ApplyTexture(f.blackBg, "fx/row_glow")
        f.blackBg:SetVertexColor(0, 0, 0, 0.7)
        f.blackBg:ClearAllPoints()
        f.blackBg:SetPoint("CENTER", f, "CENTER", 0, 2)
        f.blackBg:SetSize(240, 190)
    end
    f.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.Icon:SetSize(ICON, ICON)
    local key = "skin/04_square_frame"
    local _, _, _, _, _, t = C.Texture(key)
    local r = t and t.rect or { x = 0.18, y = 0.18, w = 0.63, h = 0.64 }
    local over = CreateFrame("Frame", nil, f)
    over:SetPoint("TOPLEFT", f.Icon, "TOPLEFT", 0, 0)
    over:SetPoint("BOTTOMRIGHT", f.Icon, "BOTTOMRIGHT", 0, 0)
    over:SetFrameLevel(f:GetFrameLevel() + 4)
    local edge = over:CreateTexture(nil, "ARTWORK")
    C.ApplyTexture(edge, key)
    edge:SetSize(ICON / r.w, ICON / r.h)
    edge:SetPoint("TOPLEFT", over, "TOPLEFT", -r.x / r.w * ICON, r.y / r.h * ICON)
    local top = r.y / r.h * ICON
    local bottom = (1 - r.y - r.h) / r.h * ICON
    local pillKey = "skin/timer_pill"
    local _, _, _, _, _, pt = C.Texture(pillKey)
    local pw = 70
    local ph = pt and pt.w and pw * pt.h / pt.w or 30
    local pill = over:CreateTexture(nil, "ARTWORK", nil, 2)
    C.ApplyTexture(pill, pillKey)
    pill:SetSize(pw, ph)
    pill:SetPoint("TOP", f.Icon, "BOTTOM", 0, -bottom + 2)
    C.Shadow(over, pill, pillKey)
    local left = f.TimeLeft
    local function Layout()
        f.Icon:ClearAllPoints()
        f.Icon:SetPoint("CENTER", f, "CENTER", 0, 4)
        f.AbilityName:ClearAllPoints()
        f.AbilityName:SetPoint("BOTTOM", f.Icon, "TOP", 0, top + 4)
        if left then
            left:ClearAllPoints()
            left:SetPoint("CENTER", pill, "CENTER", 0, 0)
        end
    end
    if f.SetUpDisplay then hooksecurefunc(f, "SetUpDisplay", Layout) end
    Layout()
    C.StyleText(f.AbilityName, 19)
    f.AbilityName:SetTextColor(1, 0.42, 0.34)
    if left and left.NumberText then
        left:SetFrameLevel(over:GetFrameLevel() + 2)
        C.StyleText(left.NumberText, 16)
        C.Paint(left.NumberText, "title")
        left.NumberText:ClearAllPoints()
        left.NumberText:SetPoint("CENTER", left, "CENTER", 0, 0)
        if left.SecondsText then left.SecondsText:SetAlpha(0) end
    end
end

M.Sample = function(u, i, small)
    Attach(u, small and RAID or PARTY)
    local mark = ({ 8, nil, nil, 1 })[i]
    if mark then SetRaidTargetIconTexture(u.mark, mark) end
    u.mark:SetShown(mark ~= nil)
    if i == 4 then ShowStatus(u, "rez") else ShowStatus(u, ({ "ready", "waiting", "notready" })[i]) end
end

M.OnEnable = function(self)
    local uf = Uf()
    if uf and uf:IsEnabled() then
        for _, u in pairs(uf.party or {}) do Attach(u, PARTY); units[#units + 1] = u end
        for _, u in ipairs(uf.raid or {}) do Attach(u, RAID); units[#units + 1] = u end
        uf.OnMember = function(u)
            if not u.mark and u.seals then Attach(u, RAID); units[#units + 1] = u end
            Member(u)
        end
        for _, u in ipairs(units) do Member(u) end
    end
    OwnDebuffs(self)
    SkinControl()

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "RAID_TARGET_UPDATE", "READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED",
                         "INCOMING_RESURRECT_CHANGED", "INCOMING_SUMMON_CHANGED", "UNIT_FLAGS",
                         "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event, unit)
        if event == "RAID_TARGET_UPDATE" then
            Each(PaintMark)
        elseif event == "UNIT_FLAGS" then
            for _, u in ipairs(units) do
                if u.unit == unit and u.button:IsVisible() and UnitExists(unit) then PaintStatus(u) end
            end
        elseif event == "PLAYER_REGEN_ENABLED" then
            local list = retry
            retry = {}
            for s in pairs(list) do AddAnchor(s, s.unit) end
        else
            if event == "READY_CHECK" then
                checking, hold = "on", hold + 1
            elseif event == "READY_CHECK_FINISHED" and checking then
                checking, hold = "done", hold + 1
                local mine = hold
                C_Timer.After(READY_HOLD, function()
                    if hold ~= mine then return end
                    checking = false
                    Each(PaintStatus)
                end)
            end
            Each(PaintStatus)
        end
    end)
end
