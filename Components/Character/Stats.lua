local _, ns = ...

local API = ns.API
local P = ns.CharacterPanel

local SHORT, FULL = 8, 32
local STAT_Y, FULL_Y, STAT_H = 512, 194, 22
local PRIORITY = { "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT", "ARMOR", "ATTACK_AP", "RANGED_ATTACK_AP", "SPELLPOWER",
    "CRITCHANCE", "HASTE", "MASTERY", "VERSATILITY", "HITCHANCE", "DODGE", "PARRY", "BLOCK", "DEFENSE" }
local BRIEF = { ATTACK_AP = "Attack", RANGED_ATTACK_AP = "Ranged", CRITCHANCE = "Critical", SPELLPOWER = "Spells", HITCHANCE = "Hit" }
local stats, hall = {}, nil

local function StatFrame(V, kit, i)
    local f = stats[i]
    if f then return f end
    f = CreateFrame("Frame", nil, V.attrs)
    if hall and hall.STATS.Line then f.line = hall.STATS.Line(f) end
    f:SetHeight(20)
    f:EnableMouse(true)
    f.Label = kit.Text(f, hall and hall.STATS.font or 13, "sub")
    f.Label:SetPoint("LEFT")
    f.Value = kit.Text(f, hall and hall.STATS.font or 13, "text", "RIGHT")
    f.Value:SetPoint("RIGHT")
    f.Background = f:CreateTexture(nil, "BACKGROUND")
    f.Background:SetAlpha(0)
    f:SetScript("OnEnter", function(self)
        if self.onEnterFunc then
            if not pcall(self.onEnterFunc, self) then GameTooltip:Hide() end
        elseif self.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            pcall(GameTooltip.SetText, GameTooltip, self.tooltip)
            if self.tooltip2 then pcall(GameTooltip.AddLine, GameTooltip, self.tooltip2, 1, 0.82, 0, true) end
            if self.tooltip3 then pcall(GameTooltip.AddLine, GameTooltip, self.tooltip3, 1, 0.82, 0, true) end
            GameTooltip:Show()
        end
    end)
    f:SetScript("OnLeave", P.NoTip)
    stats[i] = f
    return f
end

local function Wanted(stat, spec, role)
    if stat.primary and spec then
        local ok, main = pcall(function() return select(6, C_SpecializationInfo.GetSpecializationInfo(spec, false, false, nil, UnitSex("player"))) end)
        if ok and main and stat.primary ~= main then return false end
    end
    if stat.roles then
        local found = false
        for _, r in pairs(stat.roles) do found = found or r == role end
        if not found then return false end
    end
    if stat.showFunc then
        local ok, show = pcall(stat.showFunc)
        return ok and show and true or false
    end
    return true
end

local function Spot(i, w, gap, full)
    local rest = full and hall and hall.STATS.more and i - hall.STATS.most
    if rest and rest >= 0 then
        local s = hall.STATS
        return (rest % 2) * ((hall.INNER_W + gap) / 2), s.restY + math.floor(rest / 2) * s.restH, true
    end
    full = full and not rest
    if not hall then
        return (i % 2) * (w + gap), (full and FULL_Y or STAT_Y) + math.floor(i / 2) * STAT_H
    end
    local s = hall.STATS
    if s.cols then return (i % 2) * (w + gap), (full and s.fullY or s.y) + math.floor(i / 2) * (full and s.fullH or s.h) end
    if not full then return 0, s.y + i * s.h end
    return math.floor(i / s.fullRows) * s.side, s.fullY + (i % s.fullRows) * s.fullH
end

local function StatList(Call, full)
    local list = {}
    if type(PAPERDOLL_STATCATEGORIES) ~= "table" or type(PAPERDOLL_STATINFO) ~= "table" then return list end
    local spec = C_SpecializationInfo and Call(C_SpecializationInfo.GetSpecialization)
    local role = spec and Call(GetSpecializationRoleEnum, spec)
    for _, cat in ipairs(PAPERDOLL_STATCATEGORIES) do
        if cat.unit ~= "pet" then
            for _, stat in ipairs(cat.stats) do
                if PAPERDOLL_STATINFO[stat.stat] and Wanted(stat, spec, role) then list[#list + 1] = stat end
            end
        end
    end
    if not full or hall and hall.STATS.more then
        local rank = {}
        for i, k in ipairs(PRIORITY) do rank[k] = i end
        if hall and hall.STATS.life then rank.HEALTH = 0 end
        for i, s in ipairs(list) do rank[s.stat] = rank[s.stat] or (100 + i) end
        table.sort(list, function(a, b) return rank[a.stat] < rank[b.stat] end)
    end
    return list
end

P.PaintStats = function(V, kit, full, style)
    hall = style
    local n, most = 0, full and (hall and (hall.STATS.more and hall.STATS.most + hall.STATS.restMost or hall.STATS.fullRows * 2) or FULL) or (hall and hall.STATS.most or SHORT)
    local gap = hall and hall.STATS.gap or 28
    local w = hall and not hall.STATS.cols and hall.INNER_W or ((hall and (hall.STATS.w or hall.INNER_W) or P.INNER_W) - gap) / 2
    local list = StatList(kit.Call, full)
    for _, stat in ipairs(list) do
        if n < most then
            local f = StatFrame(V, kit, n + 1)
            f.onEnterFunc, f.UpdateTooltip, f.tooltip, f.tooltip2, f.tooltip3, f.numericValue = nil, nil, nil, nil, nil, nil
            f:SetScript("OnUpdate", nil)
            local ok = pcall(PAPERDOLL_STATINFO[stat.stat].updateFunc, f, "player")
            f:SetScript("OnUpdate", nil)
            local same
            if ok and stat.hideAt then
                local safe, eq = pcall(function() return f.numericValue == stat.hideAt end)
                same = safe and eq
            end
            if ok and not same then
                local text = f.Label:GetText()
                if API.IsSafeString(text) then f.Label:SetText((text:gsub(":%s*$", ""))) end
                if (not full or hall and hall.STATS.more) and BRIEF[stat.stat] then f.Label:SetText(BRIEF[stat.stat]) end
                local x, y, away = Spot(n, w, gap, full)
                local wide = away and (hall.INNER_W - gap) / 2 or w
                f:SetSize(wide, 20)
                f.Label:SetWidth(wide - 44)
                f:ClearAllPoints()
                f:SetPoint("TOPLEFT", away and V.rest or V.attrs, "TOPLEFT", x, -y)
                if f.line then f.line:SetShown(not full) end
                f:Show()
                n = n + 1
            else
                f:Hide()
            end
        end
    end
    for i = n + 1, #stats do stats[i]:Hide() end
end
