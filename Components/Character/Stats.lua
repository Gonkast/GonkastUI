local _, ns = ...

local API = ns.API
local C = ns.Canvas
local P = ns.CharacterPanel

local SHORT, FULL = 8, 32
local STAT_Y, FULL_Y, STAT_H = 512, 194, 22
local PRIORITY = { "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT", "ARMOR", "ATTACK_AP", "RANGED_ATTACK_AP", "SPELLPOWER",
    "CRITCHANCE", "HASTE", "MASTERY", "VERSATILITY", "HITCHANCE", "DODGE", "PARRY", "BLOCK", "DEFENSE" }
local BRIEF = { ATTACK_AP = "Attack", RANGED_ATTACK_AP = "Ranged", CRITCHANCE = "Critical", SPELLPOWER = "Spells", HITCHANCE = "Hit" }
local HEAD_H, HEAD_ICON, HEAD_GAP, ROW_MIN, ROW_MAX = 28, 26, 6, 15, 22
local GROUPS = {
    { name = "Attack", icon = "combat", "MAINHAND_DAMAGE", "OFFHAND_DAMAGE", "RANGED_DAMAGE", "ATTACK_AP", "RANGED_ATTACK_AP", "CRITCHANCE", "HITCHANCE",
        "HASTE", "MASTERY", "VERSATILITY", "EXPERTISE", "ARMORPEN" },
    { name = "Spells", icon = "role_healer", "SPELLPOWER", "SPELLHEALING", "SPELLPENETRATION", "MANAREGEN" },
    { name = "Defense", icon = "role_tank", "DEFENSE", "ARMOR", "DODGE", "PARRY", "BLOCK", "STAGGER", "AVOIDANCE", "LIFESTEAL" },
    { name = "General", icon = "tracking" },
}
local GROUP_OF, ORDER = {}, {}
for g, group in ipairs(GROUPS) do
    for i, key in ipairs(group) do GROUP_OF[key], ORDER[key] = g, g * 100 + i end
end
local stats, heads, hall = {}, {}, nil
local kept, listed, crit, spare = {}, {}, GetCritChance, nil
local CRITS = { GetRangedCritChance, GetCritChance, function() return (GetSpellCritChance(2)) end }
local function Base(i) return { "SPELL_STAT" .. i .. "_NAME", "%d", function() return (select(2, UnitStat("player", i))) end } end
local LIVE = {
    STRENGTH = Base(1), AGILITY = Base(2), STAMINA = Base(3), INTELLECT = Base(4),
    ARMOR = { "STAT_ARMOR", "%d", function() return (select(2, UnitArmor("player"))) end },
    CRITCHANCE = { "STAT_CRITICAL_STRIKE", "%.0f%%", function() return (crit()) end },
    HASTE = { "STAT_HASTE", "%.0f%%", function() return (GetHaste()) end },
    MASTERY = { "STAT_MASTERY", "%.0f%%", function() return (GetMasteryEffect()) end },
}

local GIVES = {
    STRENGTH = { "STRENGTH" }, AGILITY = { "AGILITY" }, STAMINA = { "STAMINA" }, HEALTH = { "STAMINA", "MOD_HEALTH" }, INTELLECT = { "INTELLECT" }, SPIRIT = { "SPIRIT" },
    ARMOR = { "RESISTANCE0", "EXTRA_ARMOR" }, ATTACK_AP = { "MOD_ATTACK_POWER" }, RANGED_ATTACK_AP = { "ATTACK_POWER" }, SPELLPOWER = { "SPELL_POWER", "SPELL_DAMAGE" },
    SPELLHEALING = { "SPELL_POWER", "SPELL_HEALING" }, SPELLPENETRATION = { "SPELL_PENETRATION" }, MANAREGEN = { "MANA_REGEN", "POWER_REGEN0" }, CRITCHANCE = { "CRIT" }, HASTE = { "HASTE" },
    MASTERY = { "MASTERY" }, VERSATILITY = { "VERSATILITY" }, HITCHANCE = { "HIT_" }, EXPERTISE = { "EXPERTISE" }, ARMORPEN = { "ARMOR_PENETRATION" }, DEFENSE = { "DEFENSE" }, DODGE = { "DODGE" },
    PARRY = { "PARRY" }, BLOCK = { "BLOCK" }, AVOIDANCE = { "AVOIDANCE" }, LIFESTEAL = { "LIFESTEAL" }, MOVESPEED = { "CR_SPEED" },
}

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
    local lit = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    lit:SetTexture(P.FX .. "row_glow.tga")
    lit:SetBlendMode("ADD")
    lit:SetVertexColor(P.GOLD[1], P.GOLD[2], P.GOLD[3])
    lit:SetPoint("TOPLEFT", f, "TOPLEFT", -8, 1)
    lit:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 8, -1)
    C.Feel(f, function(at) lit:SetAlpha(0.34 * at) end)
    lit:SetAlpha(0)
    f:HookScript("OnEnter", function(self) V.Light(GIVES[self.stat]) end)
    f:HookScript("OnLeave", function() V.Light() end)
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
        local ok, show = pcall(function() return stat.showFunc() and true or false end)
        if ok then listed[stat.stat] = show end
        return listed[stat.stat] or false
    end
    return true
end

local function Spot(i, w, gap, full)
    if not hall then
        return (i % 2) * (w + gap), -(full and FULL_Y or STAT_Y) - math.floor(i / 2) * STAT_H
    end
    local s = hall.STATS
    if s.cols then return (i % 2) * (w + gap), -(full and s.fullY or s.y) - math.floor(i / 2) * (full and s.fullH or s.h) end
    if not full then return 0, -s.y - i * s.h end
    return math.floor(i / s.fullRows) * s.side, -s.fullY - (i % s.fullRows) * s.fullH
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

local function Keep(f, key)
    local label, value = f.Label:GetText(), f.Value:GetText()
    if not (API.IsSafeString(label) and API.IsSafeString(value)) then return end
    local k = { label = label, value = value }
    for _, t in ipairs({ "tooltip", "tooltip2", "tooltip3" }) do k[t] = API.IsSafeString(f[t]) and f[t] or nil end
    kept[key] = k
    if key ~= "CRITCHANCE" then return end
    for _, from in ipairs(CRITS) do
        local ok, same = pcall(function() return from() == f.numericValue end)
        if ok and same then crit = from return end
    end
end

local function Recall(f, key)
    local k, live = kept[key], LIVE[key]
    f.onEnterFunc, f.numericValue = nil, nil
    f.tooltip, f.tooltip2, f.tooltip3 = k and k.tooltip, k and k.tooltip2, k and k.tooltip3
    local label = k and k.label or live and _G[live[1]]
    if not label then return false end
    f.Label:SetText(label)
    if live and pcall(function() f.Value:SetFormattedText(live[2], live[3]()) end) then return true end
    if k then f.Value:SetText(k.value) end
    return k ~= nil
end

local function Fill(f, stat, brief)
    f.onEnterFunc, f.UpdateTooltip, f.tooltip, f.tooltip2, f.tooltip3, f.numericValue = nil, nil, nil, nil, nil, nil
    f:SetScript("OnUpdate", nil)
    f.stat = stat.stat
    local ok = pcall(PAPERDOLL_STATINFO[stat.stat].updateFunc, f, "player")
    f:SetScript("OnUpdate", nil)
    if ok then Keep(f, stat.stat) elseif InCombatLockdown() or kept[stat.stat] then ok = Recall(f, stat.stat) end
    if ok and stat.hideAt then
        local safe, eq = pcall(function() return f.numericValue == stat.hideAt end)
        ok = not (safe and eq)
    end
    f:SetShown(ok)
    if not ok then return false end
    local text = f.Label:GetText()
    if API.IsSafeString(text) then f.Label:SetText((text:gsub(":%s*$", ""))) end
    if brief and BRIEF[stat.stat] then f.Label:SetText(BRIEF[stat.stat]) end
    return true
end

local function Size(f, w, h)
    local value = f.Value:GetStringWidth()
    f:SetSize(w, h)
    f.Label:SetWidth(w - (API.IsSafeNumber(value) and math.max(30, value) or 44) - 8 - (f.inset or 0) * 2)
    f:ClearAllPoints()
end

local function GroupHead(V, kit, g)
    local h = heads[g]
    if h then return h end
    h = CreateFrame("Frame", nil, V.rest)
    h:SetSize(hall.INNER_W, HEAD_H)
    local icon = h:CreateTexture(nil, "ARTWORK")
    icon:SetSize(HEAD_ICON, HEAD_ICON)
    icon:SetPoint("LEFT", h, "LEFT", -2, 0)
    icon:SetTexture(ns.Icons[GROUPS[g].icon], nil, nil, "TRILINEAR")
    C.IconShadow(h, icon, "BORDER")
    h.text = kit.Text(h, 14, "title")
    h.text:SetPoint("LEFT", icon, "RIGHT", 5, 0)
    h.text:SetText(GROUPS[g].name)
    local line = h:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("LEFT", h.text, "RIGHT", 10, 0)
    line:SetPoint("RIGHT", h, "RIGHT", 0, 0)
    line:SetColorTexture(1, 1, 1, 1)
    line:SetGradient("HORIZONTAL", CreateColor(0.85, 0.62, 0.32, 0.7), CreateColor(0.85, 0.62, 0.32, 0))
    heads[g] = h
    return h
end

local function Band(f)
    if f.band then return end
    f.inset = 8
    f.Label:ClearAllPoints()
    f.Label:SetPoint("LEFT", f, "LEFT", f.inset, 0)
    f.Label:SetAlpha(0.82)
    f.Value:ClearAllPoints()
    f.Value:SetPoint("RIGHT", f, "RIGHT", -f.inset, 0)
    f.band = f:CreateTexture(nil, "BACKGROUND")
    f.band:SetAllPoints(f)
    f.band:SetColorTexture(0, 0, 0, 1)
end

local function Empty(f)
    local text = f.Value:GetText()
    return API.IsSafeString(text) and (text == "0" or text:find("^0[%.,]?0*%%$") ~= nil)
end

local function Groups(V, kit, rest, n)
    local place = {}
    for i, stat in ipairs(rest) do place[stat.stat] = ORDER[stat.stat] or 1000 + i end
    table.sort(rest, function(a, b) return place[a.stat] < place[b.stat] end)
    local shown, used = {}, 0
    for g, group in ipairs(GROUPS) do shown[g] = { name = group.name } end
    for _, stat in ipairs(rest) do
        if used < hall.STATS.restMost then
            local f = StatFrame(V, kit, n + used + 1)
            if Fill(f, stat) and not Empty(f) then
                local rows = shown[GROUP_OF[stat.stat] or #GROUPS]
                rows[#rows + 1] = f
                used = used + 1
            end
        end
    end
    local filled = 0
    for _, rows in ipairs(shown) do filled = filled + (#rows > 0 and 1 or 0) end
    local s = hall.STATS
    local room = s.restEnd - s.restY - filled * HEAD_H - math.max(0, filled - 1) * HEAD_GAP
    local step = math.max(ROW_MIN, math.min(ROW_MAX, math.floor(room / math.max(1, used))))
    local y = s.restY
    for g, rows in ipairs(shown) do
        if #rows > 0 then
            local h = GroupHead(V, kit, g)
            h:SetPoint("TOPLEFT", V.rest, "TOPLEFT", 0, -y)
            h:Show()
            y = y + HEAD_H
            for i, f in ipairs(rows) do
                Band(f)
                Size(f, hall.INNER_W, step)
                f:SetPoint("TOPLEFT", V.rest, "TOPLEFT", 0, -y)
                f.band:SetAlpha(i % 2 == 1 and 0.26 or 0.1)
                y = y + step
            end
            y = y + HEAD_GAP
        end
    end
    return n + used
end

P.LearnStats = function(V, kit)
    if InCombatLockdown() or V:IsShown() then return end
    if not spare then
        spare = CreateFrame("Frame", nil, V)
        spare:Hide()
        spare.Label, spare.Value = kit.Text(spare, 13, "sub"), kit.Text(spare, 13, "text")
        spare.Background = spare:CreateTexture(nil, "BACKGROUND")
    end
    for _, stat in ipairs(StatList(kit.Call, true)) do Fill(spare, stat) end
    spare:Hide()
end

P.PaintStats = function(V, kit, full, style)
    hall = style
    local s = hall and hall.STATS
    local grouped = full and s and s.more
    local n, most = 0, full and not grouped and (s and s.fullRows * 2 or FULL) or s and s.most or SHORT
    local gap = s and s.gap or 28
    local w = s and not s.cols and hall.INNER_W or ((s and (s.w or hall.INNER_W) or P.INNER_W) - gap) / 2
    local rest = {}
    for _, h in pairs(heads) do h:Hide() end
    for _, stat in ipairs(StatList(kit.Call, full)) do
        if n < most then
            local f = StatFrame(V, kit, n + 1)
            if Fill(f, stat, not full or grouped) then
                Size(f, w, 20)
                f:SetPoint("TOPLEFT", V.attrs, "TOPLEFT", Spot(n, w, gap, full and not grouped))
                if f.line then f.line:SetShown(not full) end
                n = n + 1
            end
        elseif grouped then
            rest[#rest + 1] = stat
        end
    end
    if grouped then n = Groups(V, kit, rest, n) end
    for i = n + 1, #stats do stats[i]:Hide() end
end
