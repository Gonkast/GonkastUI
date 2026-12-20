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
        if not kind or self.combatTextFailed then return end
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
