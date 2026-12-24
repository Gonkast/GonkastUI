local _, ns = ...

local API = ns.API
local pcall = pcall

API.HealthPercent = function(unit)
    if not (UnitHealthPercent and unit) then return end
    local ok, pct = pcall(UnitHealthPercent, unit, true, CurveConstants and CurveConstants.ScaleTo100)
    if ok then return pct end
end

API.PowerPercent = function(unit, powerType)
    if not (UnitPowerPercent and unit) then return end
    local ok, pct = pcall(UnitPowerPercent, unit, powerType, true, CurveConstants and CurveConstants.ScaleTo100)
    if ok then return pct end
end

API.shields = true
local calc
API.SetShield = function(x, unit)
    if calc == nil then
        calc = type(CreateUnitHealPredictionCalculator) == "function" and CreateUnitHealPredictionCalculator() or false
    end
    local ok = calc and API.shields and pcall(function()
        UnitGetDetailedHealPrediction(unit, nil, calc)
        local max = calc:GetMaximumHealth()
        local heal = calc:GetIncomingHeals()
        local amount, over = calc:GetDamageAbsorbs()
        API.PaintShield(x, max, heal, amount, over, calc:GetTotalDamageAbsorbs())
    end)
    x.clip:SetShown(ok and true or false)
end

API.PaintShield = function(x, max, heal, amount, over, total)
    x.heal:SetMinMaxValues(0, max); x.heal:SetValue(heal)
    x.shield:SetMinMaxValues(0, max); x.shield:SetValue(amount)
    x.over:SetMinMaxValues(0, max); x.over:SetValue(total)
    x.shield:SetAlphaFromBoolean(over, 0, 1)
    x.over:SetAlphaFromBoolean(over, 1, 0)
    pcall(x.shieldEdge.SetAlpha, x.shieldEdge, amount)
    pcall(x.overEdge.SetAlpha, x.overEdge, total)
end

API.FakeShield = function(x, health, heal, shield)
    heal = math.min(heal, 1 - health)
    local room = 1 - health - heal
    API.PaintShield(x, 1, heal, math.min(shield, room), shield > room, shield)
    x.shieldEdge:SetAlpha(shield > 0 and 1 or 0)
    x.overEdge:SetAlpha(shield > 0 and 1 or 0)
    x.clip:Show()
end

API.Juice = function()
    local p = ns.db and ns.db.profile
    return p and p.juice ~= false or false
end

local EASED = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
local live = false
API.EASED = EASED
API.Live = function(fn, ...)
    live = EASED and API.Juice() or false
    local ok, err = pcall(fn, ...)
    live = false
    if not ok then geterrorhandler()(err) end
end

API.SetHealthBar = function(bar, unit)
    local okM, max = pcall(UnitHealthMax, unit)
    local okH, cur = pcall(UnitHealth, unit)
    if okM and okH then
        pcall(ns.Canvas.Trail, bar, cur, max, live)
        pcall(bar.SetMinMaxValues, bar, 0, max)
        if live then pcall(bar.SetValue, bar, cur, EASED) else pcall(bar.SetValue, bar, cur) end
    end
    if bar.extra then API.SetShield(bar.extra, unit) end
end

API.SetPowerBar = function(bar, unit, powerType)
    local okM, max = pcall(UnitPowerMax, unit, powerType)
    local okP, cur = pcall(UnitPower, unit, powerType)
    if okM and okP then
        pcall(bar.SetMinMaxValues, bar, 0, max)
        pcall(bar.SetValue, bar, cur)
    end
end

local function Abbrev(value)
    if type(AbbreviateNumbers) ~= "function" then return end
    local ok, s = pcall(AbbreviateNumbers, value)
    if ok then return s end
end

API.SetHealthText = function(fs, unit, format)
    local okD, dead = pcall(UnitIsDeadOrGhost, unit)
    if okD and API.IsSafeBool(dead) and dead then
        fs:SetText(DEAD or "Dead")
        return
    end
    if format == "value" then
        local okH, cur = pcall(UnitHealth, unit)
        local abbr = okH and Abbrev(cur)
        if abbr ~= nil and pcall(fs.SetText, fs, abbr) then return end
    end
    local pct = API.HealthPercent(unit)
    if pct ~= nil then
        if format ~= "percent" then
            local okH, cur = pcall(UnitHealth, unit)
            local abbr = okH and Abbrev(cur)
            if abbr ~= nil and pcall(fs.SetFormattedText, fs, "%.0f%% | %s", pct, abbr) then return end
        end
        if pcall(fs.SetFormattedText, fs, "%.0f%%", pct) then return end
    end
    local okH, cur = pcall(UnitHealth, unit)
    local abbr = okH and Abbrev(cur)
    if abbr ~= nil then fs:SetText(abbr) else fs:SetText("") end
end

API.SetPowerText = function(fs, unit, powerType)
    local pct = API.PowerPercent(unit, powerType)
    if pct ~= nil and pcall(fs.SetFormattedText, fs, "%.0f%%", pct) then return end
    local okP, cur = pcall(UnitPower, unit, powerType)
    local okM, max = pcall(UnitPowerMax, unit, powerType)
    if okP and okM and API.IsSafeNumber(cur) and API.IsSafeNumber(max) and max > 0 then
        fs:SetFormattedText("%.0f%%", cur / max * 100)
    else
        fs:SetText("")
    end
end

API.SafeBool = function(func, ...)
    local ok, v = pcall(func, ...)
    if ok and API.IsSafeBool(v) then return v end
end

API.UnitIsBoss = function(unit)
    if UnitIsBossMob and API.SafeBool(UnitIsBossMob, unit) then return true end
    for i = 1, 5 do
        if API.SafeBool(UnitIsUnit, unit, "boss" .. i) then return true end
    end
    return false
end
