local _, ns = ...

local M = ns:NewModule("CastBar")
M.label = "Cast bars (player and target)"
M.standDowns = { "MyCustomFrames" }
M.defaults = { profile = {
    hideBlizzard = true,
    castStyle = "bar",
} }

local C = ns.Canvas
local API = ns.API
local pcall = pcall

local UNINTERRUPTIBLE = { 0.42, 0.42, 0.42 }
local INTERRUPTED_COLOR = { 0.85, 0.16, 0.14 }
local FLASH_TIME = 0.45
local SWEEP, EDGE = { 0.50, 0.39, 0.19 }, { 1, 0.86, 0.52 }
local SWEEP_LOCKED, EDGE_LOCKED = { 0.24, 0.26, 0.30 }, { 0.80, 0.84, 0.90 }
local HALO_W, LINE_W = 34, 2.5
local ENDLESS = 3600

local function CopyText(src, parent)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    local font, size, flags = src:GetFont()
    if font then fs:SetFont(font, size, flags) end
    fs:SetShadowColor(src:GetShadowColor())
    fs:SetShadowOffset(src:GetShadowOffset())
    fs:SetJustifyH(src:GetJustifyH())
    fs:SetJustifyV(src:GetJustifyV())
    fs:SetWordWrap(false)
    local j = src:GetJustifyH()
    local pt = (j == "LEFT" and "LEFT") or (j == "RIGHT" and "RIGHT") or "CENTER"
    fs:SetPoint(pt, src, pt, 0, 0)
    fs:SetTextColor(src:GetTextColor())
    fs:Hide()
    return fs
end

local WHITE = "Interface\\Buttons\\WHITE8X8"
local function AddEdge(ov, file, reverse)
    local fill = ov:GetStatusBarTexture()
    local mask
    if file then
        mask = ov:CreateMaskTexture()
        mask:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(ov)
    end
    local tip = reverse and "LEFT" or "RIGHT"
    local function Piece(width, side, alpha)
        local t = ov:CreateTexture(nil, "OVERLAY")
        t:SetTexture(WHITE)
        t:SetBlendMode("ADD")
        t:SetWidth(width)
        local toLeft = (side == "back") ~= (reverse and true or false)
        local near = toLeft and "RIGHT" or "LEFT"
        t:SetPoint("TOP" .. near, fill, "TOP" .. tip)
        t:SetPoint("BOTTOM" .. near, fill, "BOTTOM" .. tip)
        if mask then t:AddMaskTexture(mask) end
        return { tex = t, toLeft = toLeft, alpha = alpha }
    end
    local parts = { Piece(HALO_W, "back", 0.35), Piece(LINE_W, "back", 0.95), Piece(LINE_W, "front", 0.95) }
    ov.SetEdgeColor = function(_, c)
        for _, q in ipairs(parts) do
            local on, off = CreateColor(c[1], c[2], c[3], q.alpha), CreateColor(c[1], c[2], c[3], 0)
            q.tex:SetGradient("HORIZONTAL", q.toLeft and off or on, q.toLeft and on or off)
        end
    end
end

local function Overlay(holder)
    if holder.castOv then return holder.castOv end
    local bar = holder.bar
    if not bar then return end
    local ov = CreateFrame("StatusBar", nil, holder)
    ov:SetFrameLevel(bar:GetFrameLevel() + 3)
    local shadeParent = bar.shade and bar.shade:GetParent()
    if shadeParent and shadeParent ~= bar then shadeParent:SetFrameLevel(bar:GetFrameLevel() + 4) end
    ov:SetAllPoints(bar)
    local src = bar.art or bar:GetStatusBarTexture()
    local file = src and src:GetTexture()
    ov:SetStatusBarTexture(file or WHITE)
    local reverse = bar:GetReverseFill()
    if reverse then
        ov:SetReverseFill(true)
        local t = ov:GetStatusBarTexture()
        t:SetAlpha(0)
        local clip = CreateFrame("Frame", nil, ov)
        clip:SetFrameLevel(ov:GetFrameLevel())
        clip:SetClipsChildren(true)
        clip:SetPoint("TOPLEFT", t, "TOPLEFT")
        clip:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT")
        local inner = CreateFrame("Frame", nil, clip)
        inner:SetFrameLevel(ov:GetFrameLevel())
        inner:SetAllPoints(ov)
        local art = inner:CreateTexture(nil, "ARTWORK")
        art:SetAllPoints(inner)
        if file then art:SetTexture(file) end
        art:SetBlendMode("ADD")
        hooksecurefunc(ov, "SetStatusBarColor", function(_, r, g, b, a) art:SetVertexColor(r, g, b, a or 1) end)
    else
        ov:GetStatusBarTexture():SetBlendMode("ADD")
    end
    AddEdge(ov, file, reverse)
    ov:SetMinMaxValues(0, 1)
    ov:SetValue(0)
    if holder.text then ov.time = CopyText(holder.text, holder.textLayer or holder) end
    ov:Hide()
    holder.castOv = ov
    return ov
end

local function SpellText(nameFS)
    if not nameFS then return end
    if not nameFS.castFS then nameFS.castFS = CopyText(nameFS, nameFS:GetParent()) end
    return nameFS.castFS
end

local function Targets(unit)
    local uf = ns:GetModule("UnitFrames", true)
    if unit == "player" then
        local p = uf and uf.player
        if not p then return {} end
        if p.corner then return { p.healthR }, p.nameR end
        local split = uf.target and uf.target.split
        return { p.healthL, (not split) and p.healthR or nil }, p.nameL
    end
    local ph = ns:GetModule("PlateHUD", true)
    local t = M.testTarget or (ph and ph.mode == "reserve" and ph.reserve) or (uf and uf.target)
    if not t then return {} end
    local big = M.testTarget and M.testTarget.big or (uf and uf.bossBar)
    if big and not (M.testTarget or big.unit and API.SafeBool(UnitIsUnit, "target", big.unit)) then big = nil end
    return { t.health, big and big.health or nil }, t.name
end

local function OffHealth(c)
    for _, h in ipairs(c.onHealth or {}) do
        local ov = h.castOv
        if ov then
            ov:SetScript("OnUpdate", nil)
            ov:Hide()
            if ov.time then ov.time:Hide() end
        end
        if h.text then h.text:SetAlpha(1) end
    end
    if c.onName then
        c.onName:SetAlpha(c.onName.rest or 1)
        if c.onName.castFS then c.onName.castFS:Hide() end
    end
    c.onHealth, c.onName = nil, nil
end

M.OverHealth = function() return M.db.profile.castStyle == "health" end

local function OnHealth(c, spell, col, duration, channel, force)
    if c.alone then return end
    OffHealth(c)
    local over = M.OverHealth()
    c:SetAlpha(over and 0 or 1)
    if not (over or force) then return end
    local holders, nameFS = Targets(c.unit)
    c.onHealth = {}
    for _, h in ipairs(holders) do
        local ov = h and h.bar and h:IsShown() and Overlay(h)
        if ov then
            local locked = col == UNINTERRUPTIBLE
            local sweep = locked and SWEEP_LOCKED or SWEEP
            ov:SetStatusBarColor(sweep[1], sweep[2], sweep[3])
            ov:SetEdgeColor(locked and EDGE_LOCKED or EDGE)
            if duration and ov.SetTimerDuration then
                local dir = Enum.StatusBarTimerDirection
                ov:SetTimerDuration(duration, nil, dir and (channel and dir.RemainingTime or dir.ElapsedTime))
            elseif c.endTime then
                ov:SetMinMaxValues(0, c.endTime - c.startTime)
            end
            ov:Show()
            if h.text and ov.time then h.text:SetAlpha(0); ov.time:Show() end
            c.onHealth[#c.onHealth + 1] = h
        end
    end
    local fs = SpellText(nameFS)
    if fs and nameFS:IsShown() then
        pcall(fs.SetText, fs, spell)
        if nameFS.rest and fs.SetIgnoreParentAlpha then
            fs:SetIgnoreParentAlpha(nameFS:IsIgnoringParentAlpha())
            fs:SetAlpha(nameFS.rest)
        end
        fs:Show()
        nameFS:SetAlpha(0)
        c.onName = nameFS
    end
end

local function Endless(rem) return API.IsSafeNumber(rem) and rem >= ENDLESS end

local function HealthTick(c, rem, value)
    local endless = Endless(rem)
    for _, h in ipairs(c.onHealth or {}) do
        local ov = h.castOv
        if ov then
            if ov.time and h.text and ov.time:IsShown() == endless then
                ov.time:SetShown(not endless)
                h.text:SetAlpha(endless and 1 or 0)
            end
            if ov.time and rem ~= nil then pcall(ov.time.SetFormattedText, ov.time, "%.1f", rem) end
            if value then ov:SetValue(value) end
        end
    end
end

local function Build(group, name, unit)
    local c = C.Bar(group, name)
    if not c then return end
    local layer = c.textLayer
    if not layer then
        layer = CreateFrame("Frame", nil, c)
        layer:SetAllPoints(c)
        layer:SetFrameLevel(c:GetFrameLevel() + 3)
        layer.canvasX, layer.canvasY = c.canvasX, c.canvasY
    end
    local ie = C.Get(name .. "-icon")
    if ie then
        local icon = layer:CreateTexture(nil, "ARTWORK")
        C.Place(icon, nil, layer, ie)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        c.icon = icon
        local lock = layer:CreateTexture(nil, "OVERLAY", nil, 3)
        if C.ApplyTexture(lock, "icon/role_tank") then
            lock:SetSize(20, 20)
            lock:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 3, -3)
            lock:Hide()
            c.lock = lock
        end
    end
    c.spell = C.Text(layer, name .. "-spell")
    c.time = C.Text(layer, name .. "-time")
    c.unit = unit
    c.color = c.bar.baseColor
    c:Hide()
    return c
end

local function SetLocked(c, ni)
    if not c.lock then return end
    if API.IsSafeBool(ni) then
        c.lock:SetAlpha(1)
        c.lock:SetShown(ni)
    elseif issecretvalue and issecretvalue(ni) and c.lock.SetAlphaFromBoolean then
        c.lock:Show()
        pcall(c.lock.SetAlphaFromBoolean, c.lock, ni, 1, 0)
    else
        c.lock:Hide()
    end
end

local function Stop(c)
    OffHealth(c)
    c.casting = nil
    c.flashing = nil
    c.duration = nil
    SetLocked(c, false)
    c:SetScript("OnUpdate", nil)
    c:SetAlpha(1)
    c:Hide()
end

local function FlashInterrupted(c)
    if not c.casting then return Stop(c) end
    OffHealth(c)
    c.casting = nil
    c.duration = nil
    c.flashing = FLASH_TIME
    SetLocked(c, false)
    if not c.alone and M.OverHealth() then return Stop(c) end
    C.SetFillColor(c.bar, INTERRUPTED_COLOR[1], INTERRUPTED_COLOR[2], INTERRUPTED_COLOR[3])
    c.bar:SetMinMaxValues(0, 1)
    c.bar:SetValue(1)
    if c.spell then c.spell:SetText(INTERRUPTED or "Interrupted") end
    if c.time then c.time:SetText("") end
    c:SetAlpha(1)
    c:Show()
    c:SetScript("OnUpdate", function(f, elapsed)
        f.flashing = (f.flashing or 0) - elapsed
        if f.flashing <= 0 then Stop(f) return end
        f:SetAlpha(math.max(0, f.flashing / FLASH_TIME))
    end)
end

local function TimeTick(c, elapsed)
    c.acc = (c.acc or 0) + elapsed
    if c.acc < 0.05 then return end
    c.acc = 0
    if c.duration and c.duration.GetRemainingDuration then
        local ok, rem = pcall(c.duration.GetRemainingDuration, c.duration)
        if ok and Endless(rem) then c.time:SetText("")
        elseif ok and rem ~= nil then pcall(c.time.SetFormattedText, c.time, "%.1f", rem) end
        if ok then HealthTick(c, rem) end
    elseif c.endTime then
        local rem = c.endTime - GetTime()
        if rem <= 0 then Stop(c) return end
        if Endless(rem) then c.time:SetText("") else c.time:SetFormattedText("%.1f", rem) end
        local v = c.channel and rem or (GetTime() - c.startTime)
        c.bar:SetValue(v)
        HealthTick(c, rem, v)
    end
end

local function Tone(c, ni)
    local tex = c.bar.art or c.bar:GetStatusBarTexture()
    if not (tex and tex.SetVertexColorFromBoolean) then return end
    local u, n = UNINTERRUPTIBLE, c.color
    pcall(tex.SetVertexColorFromBoolean, tex, ni, CreateColor(C.FillColor(u[1], u[2], u[3])), CreateColor(C.FillColor(n[1], n[2], n[3])))
end

local function Start(c)
    local unit = c.unit
    local ok = pcall(function()
        local name, _, icon, startMS, endMS, _, _, notInterruptible = UnitCastingInfo(unit)
        local channel, empowered = false, false
        if not name then
            name, _, icon, startMS, endMS, _, notInterruptible, _, empowered = UnitChannelInfo(unit)
            channel = true
        end
        if not name then Stop(c) return end
        c.spell:SetText(name)
        if c.icon then pcall(c.icon.SetTexture, c.icon, icon) end
        local ni = API.IsSafeBool(notInterruptible) and notInterruptible
        local col = ni and UNINTERRUPTIBLE or c.color
        C.SetFillColor(c.bar, col[1], col[2], col[3])
        SetLocked(c, notInterruptible)
        if c.tone and API.IsSecret(notInterruptible) then Tone(c, notInterruptible) end
        c.flashing = nil
        c:SetAlpha(1)
        empowered = channel and API.IsSafeBool(empowered) and empowered
        if empowered then channel = false end
        c.channel = channel
        c.duration, c.endTime = nil, nil
        local duration = empowered and UnitEmpoweredChannelDuration and UnitEmpoweredChannelDuration(unit, true)
            or channel and UnitChannelDuration and UnitChannelDuration(unit)
            or (not channel and not empowered and UnitCastingDuration and UnitCastingDuration(unit))
        if duration and c.bar.SetTimerDuration then
            local dir = Enum.StatusBarTimerDirection
            c.bar:SetTimerDuration(duration, nil, dir and (channel and dir.RemainingTime or dir.ElapsedTime))
            c.duration = duration
        elseif API.IsSafeNumber(startMS) and API.IsSafeNumber(endMS) then
            local hold = empowered and GetUnitEmpowerHoldAtMaxTime and GetUnitEmpowerHoldAtMaxTime(unit)
            if API.IsSafeNumber(hold) then endMS = endMS + hold end
            c.startTime, c.endTime = startMS / 1000, endMS / 1000
            c.bar:SetMinMaxValues(0, c.endTime - c.startTime)
        end
        c.pendingHealth = { name, col, c.duration, channel }
        c.casting = true
        c.acc = 1
        c:SetScript("OnUpdate", TimeTick)
        c:Show()
    end)
    if not ok then Stop(c) return end
    local ph = c.pendingHealth
    c.pendingHealth = nil
    if ph then
        local ok2, err = pcall(OnHealth, c, ph[1], ph[2], ph[3], ph[4])
        if not ok2 and not M.reported then
            M.reported = true
            ns:Print("Cast over health bar failed: " .. tostring(err))
        end
    end
end

M.FakeCast = function(c, spell, icon, seconds, locked)
    c.spell:SetText(spell)
    if c.icon then c.icon:SetTexture(icon) end
    local col = locked and UNINTERRUPTIBLE or c.color
    C.SetFillColor(c.bar, col[1], col[2], col[3])
    SetLocked(c, locked and true or false)
    c.flashing = nil
    c:SetAlpha(1)
    c.channel, c.duration = false, nil
    c.startTime, c.endTime = GetTime(), GetTime() + seconds
    c.bar:SetMinMaxValues(0, seconds)
    c.bar:SetValue(0)
    c.casting, c.acc = true, 1
    c:SetScript("OnUpdate", TimeTick)
    c:Show()
    OnHealth(c, spell, col, nil, false)
end
M.StopCast = function(c) Stop(c) end

M.Test = function(self)
    local c = self.player
    if not c then ns:Print("No player cast bar.") return end
    c.startTime, c.endTime, c.duration, c.channel = GetTime(), GetTime() + 3, nil, false
    local ok, err = pcall(OnHealth, c, "Test Cast", c.color or { 0.85, 0.62, 0.2 }, nil, false, true)
    if not ok then ns:Print("Cast over health bar failed: " .. tostring(err)) return end
    ns:Print("Test cast on " .. #(c.onHealth or {}) .. " health bar(s), name " .. (c.onName and "replaced" or "not found") .. ".")
    local t = CreateFrame("Frame")
    t:SetScript("OnUpdate", function(f)
        local rem = c.endTime - GetTime()
        if rem <= 0 then f:SetScript("OnUpdate", nil); OffHealth(c) return end
        HealthTick(c, rem, GetTime() - c.startTime)
    end)
end

local START = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true, UNIT_SPELLCAST_DELAYED = true,
    UNIT_SPELLCAST_CHANNEL_UPDATE = true, UNIT_SPELLCAST_EMPOWER_START = true, UNIT_SPELLCAST_EMPOWER_UPDATE = true,
    UNIT_SPELLCAST_INTERRUPTIBLE = true, UNIT_SPELLCAST_NOT_INTERRUPTIBLE = true }
local STOP = { UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_STOP = true, UNIT_SPELLCAST_FAILED = true,
    UNIT_SPELLCAST_INTERRUPTED = true, UNIT_SPELLCAST_EMPOWER_STOP = true }

local function CutShort(event, a, b)
    if event == "UNIT_SPELLCAST_INTERRUPTED" then return true end
    if event == "UNIT_SPELLCAST_CHANNEL_STOP" then return type(a) ~= "nil" end
    if event ~= "UNIT_SPELLCAST_EMPOWER_STOP" then return false end
    return type(b) ~= "nil" or (API.IsSafeBool(a) and not a)
end

local function OnCastEvent(c, event, a, b)
    if START[event] then Start(c)
    elseif CutShort(event, a, b) then
        if not c.flashing then FlashInterrupted(c) end
    elseif STOP[event] and not c.flashing then
        Start(c)
    end
end

local function Watch(c)
    local f = CreateFrame("Frame")
    for ev in pairs(START) do pcall(f.RegisterUnitEvent, f, ev, c.unit) end
    for ev in pairs(STOP) do pcall(f.RegisterUnitEvent, f, ev, c.unit) end
    f:SetScript("OnEvent", function(_, event, _, _, _, a, b) OnCastEvent(c, event, a, b) end)
    return f
end

M.Adopt = function(c)
    c.alone = true
    c.Start = function() Start(c) end
    c.Stop = function() Stop(c) end
    c.Event = function(event, a, b) OnCastEvent(c, event, a, b) end
    return c
end

M.BuildAlone = function(parent, name, unit)
    local c = Build(parent, name, unit)
    if not c then return end
    M.Adopt(c)
    if unit then Watch(c) end
    return c
end

local function Resize(pre, x, w, cy, undo)
    local e, fill = C.Get(pre), C.Get(pre .. "-fill")
    if not (e and fill and fill.track) then return end
    local ox, k = e.x, w / e.w
    local t = fill.track
    local ocy = t.y + t.h / 2
    local function Save(r) undo[#undo + 1] = { r, r.x, r.y, r.w, r.h } end
    for _, r in ipairs({ e, C.Get(pre .. "-frame") or {}, fill, t, C.Get(pre .. "-icon") or {} }) do
        if r.x then
            Save(r)
            r.x, r.y = x + (r.x - ox) * k, cy + (r.y - ocy) * k
            r.w, r.h = r.w * k, r.h * k
        end
    end
    for _, n in ipairs({ "-spell", "-time" }) do
        local r = C.Get(pre .. n)
        if r then Save(r); r.x, r.y, r.w = x + (r.x - ox) * k, cy + r.y - ocy, r.w * k end
    end
end

M.OnEnable = function(self)
    local pg = C.Group("PlayerCastGroup", "BOTTOM")
    local tg = C.Group("TargetCastGroup", "TOP")
    local tc, hr = C.Get("target-cast"), C.Get("player-health-right")
    local undo = {}
    if C.Layout() == "split" and tc and hr then
        local orb, pw = C.Get("player-portrait"), C.Get("player-power-left")
        local a1, a8 = C.Get("action-1"), C.Get("action-8")
        local cy = (pw.y + pw.h + a1.y - (C.BarMode() == "stacked" and 8 or 0)) / 2
        Resize("player-cast", a1.x, orb.x - a1.x, cy, undo)
        Resize("target-cast", orb.x + orb.w, a8.x + a8.w - orb.x - orb.w, cy, undo)
        C.Shift(tg, 0, 0, "BOTTOM")
    end
    local uf = ns:GetModule("UnitFrames", true)
    if C.Layout() == "corners" and uf and uf.CornerPlayerShift then
        local pdx, pdy = uf.CornerPlayerShift()
        C.Shift(pg, pdx, pdy, "BOTTOMLEFT")
        local hl, pe = C.Get("player-health-left"), C.Get("player-portrait")
        if tc and hl and pe then
            local tdx, tdy = uf.CornerTargetShift()
            C.Shift(tg, hl.x + hl.w / 2 + tdx - (tc.x + tc.w / 2), pe.y + pe.h + tdy + 8 - tc.y, "TOPRIGHT")
        end
    end
    C.Seat(pg, "playercast")
    C.Seat(tg, "targetcast")
    self.player = Build(pg, "player-cast", "player")
    self.target = Build(tg, "target-cast", "target")
    for _, u in ipairs(undo) do u[1].x, u[1].y, u[1].w, u[1].h = u[2], u[3], u[4], u[5] end
    if self.player then Watch(self.player) end
    if self.target then
        Watch(self.target)
        local f = CreateFrame("Frame")
        f:RegisterEvent("PLAYER_TARGET_CHANGED")
        f:SetScript("OnEvent", function()
            if UnitExists("target") then Start(self.target) else Stop(self.target) end
        end)
    end
    if self.db.profile.hideBlizzard then
        ns.Blizzard.Hide("PlayerCastingBarFrame", "cast")
        ns.Blizzard.Hide("CastingBarFrame", "cast")
        ns.Blizzard.Hide("PetCastingBarFrame", "cast")
    end
end

M.SetStyle = function(self, v)
    self.db.profile.castStyle = v
    for _, c in ipairs({ self.player or false, self.target or false }) do
        if c then Stop(c) end
    end
    self:Refresh()
end

M.Refresh = function(self)
    if self.player then Start(self.player) end
    if self.target then Start(self.target) end
end
