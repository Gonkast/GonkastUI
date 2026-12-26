local _, ns = ...

local M = ns:GetModule("PlateHUD")
local C = ns.Canvas
local API = ns.API
local pcall = pcall

local LINES, LIFE, GAP, SLIDE = 5, 2.6, 3, 10
local SIZE, CRIT_SIZE, NOTE_SIZE = 17, 24, 13
local FADE_STEP = 0.16
local OFFSET_X, OFFSET_Y = 12, 14

local SCHOOLS = { 2, 4, 8, 16, 32, 64 }
local SCHOOL = {
    [1] = { 0.92, 0.9, 0.85 }, [2] = { 0.93, 0.86, 0.6 }, [4] = { 0.89, 0.59, 0.36 }, [8] = { 0.6, 0.8, 0.5 },
    [16] = { 0.6, 0.78, 0.9 }, [32] = { 0.72, 0.62, 0.86 }, [64] = { 0.88, 0.62, 0.82 },
}
local CRIT = { 0.94, 0.81, 0.47 }
local NOTE = { 0.69, 0.67, 0.64 }
local HEAL = { 0.56, 0.8, 0.5 }
local NOTES = { MISS = true, DODGE = true, PARRY = true, BLOCK = true, IMMUNE = true, EVADE = true,
                RESIST = true, ABSORB = true, DEFLECT = true, REFLECT = true }

M.TextSample = { { "4.5K", SCHOOL[4] }, { "1K", SCHOOL[2] }, { "131", SCHOOL[4] } }

local function Sized(size)
    local k = tonumber(M.db.profile.textSize) or 1
    return math.floor(size * math.max(0.7, math.min(2, k)) + 0.5)
end

local function Safe(s) return API.IsSafeString(s) and s or nil end

local function School(mask)
    if not API.IsSafeNumber(mask) then return SCHOOL[1] end
    if SCHOOL[mask] then return SCHOOL[mask] end
    for _, b in ipairs(SCHOOLS) do
        if bit.band(mask, b) ~= 0 then return SCHOOL[b] end
    end
    return SCHOOL[1]
end

local function Amount(fs, amount)
    local okA, short = pcall(AbbreviateNumbers, amount)
    if okA and pcall(fs.SetText, fs, short) then return true end
    if pcall(fs.SetText, fs, amount) then return true end
    return pcall(fs.SetFormattedText, fs, "%d", amount)
end

M.BuildCombatText = function(self, uf)
    local t = uf and uf.target
    local b = t and t.button
    local pe = C.Get("player-portrait")
    if not (b and pe) then return end
    local K = uf.PLATE_K or 1
    local holder = CreateFrame("Frame", nil, b)
    holder:SetSize(1, 1)
    holder:SetPoint("TOPLEFT", b, "TOPLEFT", pe.x + pe.w + OFFSET_X - (b.canvasX or 0), -(pe.y + OFFSET_Y - (b.canvasY or 0)))
    holder:SetFrameLevel(b:GetFrameLevel() + 20)

    local pool, live = {}, {}
    for i = 1, LINES do
        local fs = holder:CreateFontString(nil, "OVERLAY")
        C.StyleText(fs, SIZE)
        C.TextScale(fs, 1 / K)
        fs:SetJustifyH("LEFT")
        fs:Hide()
        pool[i] = fs
    end

    local function Height(line) return (line.size + GAP) / K end

    local function Layout()
        local y = 0
        for _, line in ipairs(live) do
            line.goal = y
            y = y + Height(line)
        end
    end

    local function Take()
        if #live >= LINES then
            local old = table.remove(live)
            old.fs:Hide()
            return old.fs
        end
        for _, fs in ipairs(pool) do
            if not fs:IsShown() then return fs end
        end
    end

    local function Push(fs, size, color)
        size = Sized(size)
        C.StyleText(fs, size)
        C.TextScale(fs, 1 / K)
        fs:SetTextColor(color[1], color[2], color[3])
        local line = { fs = fs, size = size, born = GetTime(), y = -SLIDE }
        table.insert(live, 1, line)
        Layout()
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", holder, "TOPLEFT", 0, SLIDE)
        fs:SetAlpha(0)
        fs:Show()
        holder:Show()
    end

    local function Clear()
        for _, line in ipairs(live) do line.fs:Hide() end
        wipe(live)
    end

    holder:SetScript("OnUpdate", function(_, el)
        if #live == 0 then holder:Hide() return end
        local now = GetTime()
        local k = 1 - math.exp(-el * 14)
        for i = #live, 1, -1 do
            local line = live[i]
            local age = now - line.born
            if age >= LIFE then
                line.fs:Hide()
                table.remove(live, i)
            else
                line.y = line.y + (line.goal - line.y) * k
                local fadeIn = math.min(1, age / 0.12)
                local fadeOut = 1 - (age / LIFE) ^ 3
                line.fs:SetAlpha(fadeIn * fadeOut * math.max(0, 1 - (i - 1) * FADE_STEP))
                line.fs:SetPoint("LEFT", holder, "TOPLEFT", 0, -line.y)
            end
        end
        if #live == 0 then holder:Hide() end
    end)
    holder:Hide()

    local ev = CreateFrame("Frame")
    ev:RegisterUnitEvent("UNIT_COMBAT", "target")
    ev:RegisterEvent("PLAYER_TARGET_CHANGED")
    ev:SetScript("OnEvent", function(_, event, _, kind, flag, amount, mask)
        if event == "PLAYER_TARGET_CHANGED" then Clear() return end
        kind, flag = Safe(kind), Safe(flag)
        if not kind or self.combatTextFailed or not self.TextOn() then return end
        if kind == "WOUND" or kind == "HEAL" then
            local fs = Take()
            if not fs then return end
            if not Amount(fs, amount) then
                self.combatTextFailed = true
                if self.ReturnDamageText then self:ReturnDamageText() end
                return
            end
            local crit = flag == "CRITICAL"
            local color = kind == "HEAL" and HEAL or crit and CRIT or School(mask)
            Push(fs, crit and CRIT_SIZE or SIZE, color)
        elseif NOTES[kind] then
            local fs = Take()
            if not fs then return end
            fs:SetText(Safe(_G[kind]) or kind)
            Push(fs, NOTE_SIZE, NOTE)
        end
    end)
    self.combatText = { holder = holder, Clear = Clear }
end

local P_LINES, P_LIFE, P_RISE, P_GAP = 3, 1.5, 22, 2
local P_SIZE, P_CRIT, P_NOTE = 13, 17, 11

M.BuildPlateText = function(self)
    local active = {}
    local runner = CreateFrame("Frame")
    runner:Hide()

    local function Holder(np)
        local f = np.__gonk
        local h = np.__gonkText
        if h then return h end
        h = CreateFrame("Frame", nil, f or np)
        h:SetSize(1, 1)
        h.live, h.pool = {}, {}
        for i = 1, P_LINES do
            local fs = h:CreateFontString(nil, "OVERLAY")
            C.StyleText(fs, P_SIZE)
            fs:SetJustifyH("CENTER")
            fs:Hide()
            h.pool[i] = fs
        end
        np.__gonkText = h
        return h
    end

    local function Anchor(h, np)
        local f = np.__gonk
        local name = f and (f.nameOnly and f.nameOnlyText or f.name)
        local dy = (f and f.aurasShown) and 36 * math.max(1, f.auras and f.auras.k or 1) or 4
        h:ClearAllPoints()
        if name then h:SetPoint("BOTTOM", name, "TOP", 0, dy)
        else h:SetPoint("BOTTOM", np, "TOP", 0, 0) end
        h:SetFrameLevel((f or np):GetFrameLevel() + 20)
    end

    local function Clear(h)
        for _, line in ipairs(h.live) do line.fs:Hide() end
        wipe(h.live)
        active[h] = nil
    end

    self.ClearText = function()
        for h in pairs(active) do Clear(h) end
        if self.combatText then self.combatText.Clear() end
    end

    local function Push(np, size, color)
        size = Sized(size)
        local h = Holder(np)
        Anchor(h, np)
        local fs
        if #h.live >= P_LINES then
            fs = table.remove(h.live).fs
        else
            for _, f in ipairs(h.pool) do if not f:IsShown() then fs = f break end end
        end
        if not fs then return end
        C.StyleText(fs, size)
        fs:SetTextColor(color[1], color[2], color[3])
        fs:SetAlpha(0)
        fs:Show()
        table.insert(h.live, 1, { fs = fs, size = size, born = GetTime(), stack = 0 })
        active[h] = true
        runner:Show()
        return fs
    end

    runner:SetScript("OnUpdate", function(_, el)
        local now, k, any = GetTime(), 1 - math.exp(-el * 14), false
        for h in pairs(active) do
            local y = 0
            for i = #h.live, 1, -1 do
                local line = h.live[i]
                if now - line.born >= P_LIFE then
                    line.fs:Hide()
                    table.remove(h.live, i)
                end
            end
            for _, line in ipairs(h.live) do
                local age = now - line.born
                line.stack = line.stack + (y - line.stack) * k
                y = y + line.size + P_GAP
                local fadeIn = math.min(1, age / 0.1)
                local fadeOut = 1 - (age / P_LIFE) ^ 3
                line.fs:SetAlpha(fadeIn * fadeOut)
                line.fs:ClearAllPoints()
                line.fs:SetPoint("BOTTOM", h, "BOTTOM", 0, line.stack + P_RISE * (age / P_LIFE))
            end
            if #h.live == 0 then active[h] = nil else any = true end
        end
        if not any then runner:Hide() end
    end)

    local function Covered(np)
        return self.mode == "plate" and self.np == np
    end

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("UNIT_COMBAT")
    ev:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
    ev:SetScript("OnEvent", function(_, event, unit, kind, flag, amount, mask)
        if not (type(unit) == "string" and unit:find("^nameplate")) then return end
        local np = C_NamePlate.GetNamePlateForUnit(unit)
        if not np then return end
        if event == "NAME_PLATE_UNIT_REMOVED" then
            if np.__gonkText then Clear(np.__gonkText) end
            return
        end
        if Covered(np) or self.combatTextFailed or not self.TextOn() then return end
        kind, flag = Safe(kind), Safe(flag)
        if not kind then return end
        if kind == "WOUND" or kind == "HEAL" then
            local crit = flag == "CRITICAL"
            local fs = Push(np, crit and P_CRIT or P_SIZE, kind == "HEAL" and HEAL or crit and CRIT or School(mask))
            if fs and not Amount(fs, amount) then
                fs:Hide()
                self.combatTextFailed = true
                if self.ReturnDamageText then self:ReturnDamageText() end
            end
        elseif NOTES[kind] then
            local fs = Push(np, P_NOTE, NOTE)
            if fs then fs:SetText(Safe(_G[kind]) or kind) end
        end
    end)
    self.plateText = ev
end
