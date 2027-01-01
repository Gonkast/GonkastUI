local _, ns = ...

local M = ns:NewModule("DamageMeter")
M.label = "Damage meter"
M.defaults = { profile = { on = true, mode = 1, overall = true } }

local C, API = ns.Canvas, ns.API
local W, H = 250, 62
local BOX = { x = 1328, y = 1009, w = W, h = H, anchor = "BOTTOMRIGHT" }
local ABOVE = { x = 54, y = 693, w = W, h = H, anchor = "BOTTOMLEFT" }
local LIKE = { x = 24, y = 801, w = W, h = H, anchor = "BOTTOMLEFT" }
local PIECE, BADGE = "skin/15_bar4_rectangular", "skin/page_badge"
local BAR_H, BAR_X, MEDAL, CAP = 42, 18, 46, 112 / 364
local ROWS, ROW_H, ROW_GAP, PAD, GAP = 10, 20, 3, 13, 5
local TITLE_FONT, RATE_FONT, RANK_FONT, NAME_FONT, SMALL_FONT = 13, 15, 16, 12, 11
local HINT_H, TOTAL_W, SOFT, FADE = 32, 48, 0.62, 0.12
local FLAT = "Interface\\Buttons\\WHITE8X8"
local EVERY, CALM, BRIGHT, EMPTY = 0.3, 0.5, 1.12, 0.2
local CVAR, RENEW = "damageMeterEnabled", "damageMeterResetOnNewInstance"
local MODES = {
    { name = "Damage", kind = "DamageDone", id = 0, rate = true },
    { name = "Healing", kind = "HealingDone", id = 2, rate = true },
    { name = "Damage taken", short = "Taken", kind = "DamageTaken", id = 7, rate = true },
    { name = "Interrupts", kind = "Interrupts", id = 5 },
}
local DEMO = {
    { "Velzar", "WARLOCK", 21400, 899000 }, { "You", "HUNTER", 18200, 764000, true }, { "Brokk", "WARRIOR", 15900, 668000 },
    { "Thalindra", "DRUID", 9700, 407000 }, { "Mireya", "PRIEST", 2100, 88000 },
}

local function Try(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, v = pcall(fn, ...)
    if ok then return v end
end

M.Available = function()
    local D = _G.C_DamageMeter
    return D ~= nil and D.GetCombatSessionFromType ~= nil
end

local function Wanted()
    return M.Available() and Try(C_CVar and C_CVar.GetCVar, CVAR) ~= "0"
end

local function Counting()
    return Wanted() and Try(C_DamageMeter.IsDamageMeterAvailable) ~= false
end

local function Kind(mode)
    local e = Enum and Enum.DamageMeterType
    return e and e[mode.kind] or mode.id
end

local function Span(self)
    local e = Enum and Enum.DamageMeterSessionType
    if self.db.profile.overall then return e and e.Overall or 0 end
    return e and e.Current or 1
end

local function Mode(self) return MODES[self.db.profile.mode] or MODES[1] end

local STEPS = { breakpointData = {
    { breakpoint = 1e9, abbreviation = "B", significandDivisor = 1e7, fractionDivisor = 100, abbreviationIsGlobal = false },
    { breakpoint = 1e8, abbreviation = "M", significandDivisor = 1e6, fractionDivisor = 1, abbreviationIsGlobal = false },
    { breakpoint = 1e6, abbreviation = "M", significandDivisor = 1e5, fractionDivisor = 10, abbreviationIsGlobal = false },
    { breakpoint = 1e4, abbreviation = "K", significandDivisor = 1e3, fractionDivisor = 1, abbreviationIsGlobal = false },
    { breakpoint = 1e3, abbreviation = "K", significandDivisor = 100, fractionDivisor = 10, abbreviationIsGlobal = false },
    { breakpoint = 1, abbreviation = "", significandDivisor = 1, fractionDivisor = 1, abbreviationIsGlobal = false },
} }
local TENTHS = { breakpointData = { unpack(STEPS.breakpointData) } }
table.insert(TENTHS.breakpointData, { breakpoint = 0.1, abbreviation = "", significandDivisor = 0.1, fractionDivisor = 10, abbreviationIsGlobal = false })
local steps

local function Works(options)
    return Try(AbbreviateNumbers, 23.033, options) == "23" and Try(AbbreviateNumbers, 1234.5, options) == "1.2K"
end

local function Short(v)
    if not v then return "" end
    local safe = API.IsSafeNumber(v)
    if safe and v < 1000 then return v == 0 and "0" or (v < 10 and v % 1 ~= 0 and "%.1f" or "%.0f"):format(v) end
    if steps == nil then steps = Works(TENTHS) and TENTHS or Works(STEPS) and STEPS or false end
    return steps and Try(AbbreviateNumbers, v, steps) or not safe and Try(string.format, "%.0f", v)
        or Try(AbbreviateNumbers, v) or Try(AbbreviateLargeNumbers, v) or v
end

local function Put(fs, v)
    if not pcall(fs.SetText, fs, v) then fs:SetText("") end
end

local function Words(owner, size, side, role)
    local fs = owner:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, size)
    C.Paint(fs, role)
    fs:SetJustifyH(side)
    fs:SetWordWrap(false)
    return fs
end

local function Slice(owner, f, wide, high, art, layer, sub)
    local fx, fy, grow, drop = art.fx or 0, art.fy or 0, art.grow or 0, art.drop or 0
    local cap, mid = CAP * wide, (1 - 2 * CAP) * wide
    local function U(x) return (x + fx) / (1 + 2 * fx) * art.u end
    local a, b = U(CAP), U(1 - CAP)
    local side = fx * wide + grow
    local full = 2 * (cap + mid)
    for _, p in ipairs({ { -side, cap, 0, a }, { cap, cap + mid, a, b }, { cap + mid, cap + 2 * mid, b, a }, { cap + 2 * mid, full + side, b, art.u } }) do
        local t = owner:CreateTexture(nil, layer, nil, sub or 0)
        t:SetTexture(art.path)
        t:SetTexCoord(p[3], p[4], 0, art.v)
        t:SetPoint("TOPLEFT", f, "TOPLEFT", p[1], fy * high + grow - drop)
        t:SetSize(p[2] - p[1], high * (1 + 2 * fy) + 2 * grow)
        t:SetAlpha(art.alpha or 1)
    end
    return full
end

local function Channel(wide, high)
    local frame, fill = C.Get("boss-1-health-frame"), C.Get("boss-1-health-fill")
    local t = fill and fill.track
    if not (frame and t) then return 0.06 * wide, 0.24 * high, 0.5 * high end
    return (t.x - frame.x) / frame.w * wide, (t.y - frame.y) / frame.h * high, t.h / frame.h * high
end

local function MakeBar(f)
    local path, _, u, _, v, t = C.Texture(PIECE)
    local wide = BAR_H * t.w / t.h
    local b = CreateFrame("Frame", nil, f)
    b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", BAR_X, 2)
    b:SetHeight(BAR_H)
    local s = t.shadow
    if s and s.fx then
        local g = C.ShadowSize()
        local under = CreateFrame("Frame", nil, f)
        under:SetAllPoints(b)
        under:SetFrameLevel(f:GetFrameLevel())
        Slice(under, b, wide, BAR_H, { path = API.GetMedia(s.path), u = s.u, v = s.v, fx = s.fx, fy = s.fy, grow = g, drop = g * 0.5, alpha = C.ShadowAlpha() }, "BACKGROUND", -8)
    end
    b:SetFrameLevel(f:GetFrameLevel() + 1)
    b:SetWidth(Slice(b, b, wide, BAR_H, { path = path, u = u, v = v }, "ARTWORK"))
    local x, y, h = Channel(wide, BAR_H)
    local bar = CreateFrame("StatusBar", nil, b)
    bar:SetFrameLevel(b:GetFrameLevel() + 1)
    bar:SetPoint("TOPLEFT", b, "TOPLEFT", x, -y)
    bar:SetPoint("TOPRIGHT", b, "TOPRIGHT", -x, -y)
    bar:SetHeight(h)
    local crystal = C.Texture(PIECE .. "_fill")
    bar:SetStatusBarTexture(crystal)
    f.back = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
    f.back:SetAllPoints(bar)
    f.back:SetTexture(crystal)
    local top = CreateFrame("Frame", nil, bar)
    top:SetAllPoints(bar)
    top:SetFrameLevel(bar:GetFrameLevel() + 2)
    local inner, _, iu, _, iv = C.Texture(PIECE .. "_innershadow")
    if inner and C.InnerShadowOn() then Slice(top, b, wide, BAR_H, { path = inner, u = iu, v = iv, alpha = C.ShadowAlpha() }, "BACKGROUND") end
    f.rate = Words(top, RATE_FONT, "LEFT", "text")
    f.rate:SetPoint("LEFT", bar, "LEFT", MEDAL - BAR_X - x + 8, 0)
    f.total = Words(top, SMALL_FONT, "RIGHT", "sub")
    f.total:SetPoint("RIGHT", bar, "RIGHT", -12, 0)
    f.rate:SetPoint("RIGHT", f.total, "LEFT", -6, 0)

    local m = CreateFrame("Frame", nil, f)
    m:SetFrameLevel(top:GetFrameLevel() + 2)
    m:SetSize(MEDAL, MEDAL)
    m:SetPoint("LEFT", f, "BOTTOMLEFT", 0, 2 + BAR_H / 2)
    local badge = m:CreateTexture(nil, "ARTWORK")
    C.ApplyTexture(badge, BADGE)
    badge:SetAllPoints(m)
    C.Shadow(m, badge, BADGE)
    f.rank = Words(m, RANK_FONT, "CENTER", "title")
    f.rank:SetPoint("CENTER", m, "CENTER", 0, 0)
    f.bar = bar
end

local function MakeRow(self, i)
    local r = CreateFrame("Frame", nil, self.list)
    r:SetSize(W - 2 * PAD, ROW_H)
    r:SetPoint("TOPLEFT", self.list, "TOPLEFT", PAD, -(PAD + (i - 1) * (ROW_H + ROW_GAP)))
    local bar = CreateFrame("StatusBar", nil, r)
    bar:SetAllPoints(r)
    bar:SetStatusBarTexture(FLAT)
    r.bar = bar
    local back = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
    back:SetAllPoints(bar)
    back:SetColorTexture(0, 0, 0, 0.38)
    local shade = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    shade:SetAllPoints(bar)
    shade:SetColorTexture(1, 1, 1, 1)
    shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.42), CreateColor(0, 0, 0, 0))
    r.tip = bar:CreateTexture(nil, "ARTWORK", nil, 3)
    r.tip:SetPoint("TOPRIGHT", bar:GetStatusBarTexture(), "TOPRIGHT")
    r.tip:SetPoint("BOTTOMRIGHT", bar:GetStatusBarTexture(), "BOTTOMRIGHT")
    r.tip:SetWidth(1.5)
    local top = CreateFrame("Frame", nil, bar)
    top:SetAllPoints(bar)
    top:SetFrameLevel(bar:GetFrameLevel() + 1)
    r.rank = Words(top, NAME_FONT, "CENTER", "sub")
    r.rank:SetPoint("LEFT", r, "LEFT", 2, 0)
    r.rank:SetWidth(20)
    r.total = Words(top, SMALL_FONT, "RIGHT", "sub")
    r.total:SetPoint("RIGHT", r, "RIGHT", -4, 0)
    r.total:SetWidth(TOTAL_W - 3)
    r.rate = Words(top, NAME_FONT, "RIGHT", "text")
    r.rate:SetPoint("RIGHT", r, "RIGHT", -TOTAL_W - 2, 0)
    r.rate:SetWidth(TOTAL_W + 2)
    r.name = Words(top, NAME_FONT, "LEFT", "text")
    r.name:SetPoint("LEFT", r, "LEFT", 24, 0)
    r.name:SetPoint("RIGHT", r.rate, "LEFT", -2, 0)
    r:Hide()
    return r
end

local function Measure(bar, s, max)
    local class = s.classFilename
    local c = API.IsSafeString(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    local cr, cg, cb = 0.75, 0.70, 0.60
    if c then cr, cg, cb = c.r, c.g, c.b end
    local k = math.min(BRIGHT, 1 / math.max(cr, cg, cb, 0.01))
    if not (pcall(bar.SetMinMaxValues, bar, 0, max) and pcall(bar.SetValue, bar, s.totalAmount)) then
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(0)
    end
    return cr, cg, cb, k
end

local function Fill(r, one, max, mode)
    local s = one.source
    local cr, cg, cb, k = Measure(r.bar, s, max)
    r.bar:SetStatusBarColor(cr * SOFT, cg * SOFT, cb * SOFT)
    r.tip:SetColorTexture(cr * k, cg * k, cb * k, 0.9)
    local name = s.name
    if API.IsSafeString(name) then name = Try(Ambiguate, name, "short") or name end
    Put(r.name, name)
    C.Paint(r.name, one.mine and "title" or "text")
    r.rank:SetText(one.at)
    Put(r.rate, mode.rate and Short(s.amountPerSecond) or "")
    Put(r.total, Short(s.totalAmount))
    r:Show()
end

local function FillMine(f, one, max, mode)
    if not one then
        f.bar:SetMinMaxValues(0, 1)
        f.bar:SetValue(0)
        f.back:SetVertexColor(EMPTY, EMPTY, EMPTY)
        f.rank:SetText("-")
        f.rate:SetText("")
        f.total:SetText("")
        return
    end
    local s = one.source
    local cr, cg, cb, k = Measure(f.bar, s, max)
    f.bar:SetStatusBarColor(cr * k, cg * k, cb * k)
    f.back:SetVertexColor(cr * EMPTY, cg * EMPTY, cb * EMPTY)
    f.rank:SetText(one.at)
    Put(f.rate, Short(mode.rate and s.amountPerSecond or s.totalAmount))
    Put(f.total, mode.rate and Short(s.totalAmount) or "")
end

local function Clock(self)
    local v
    if self.demo then v = 42
    elseif self.since and not self.db.profile.overall then v = GetTime() - self.since
    else v = Try(C_DamageMeter.GetSessionDurationSeconds, Span(self)) end
    if not API.IsSafeNumber(v) or v <= 0 then return "" end
    if v >= 6000 then return ("%dh %02dm"):format(math.floor(v / 3600), math.floor(v % 3600 / 60)) end
    return ("%d:%02d"):format(math.floor(v / 60), math.floor(v % 60))
end

local function Session(span, mode)
    local session = Try(C_DamageMeter.GetCombatSessionFromType, span, Kind(mode))
    if session == nil or API.IsSecret(session) then return end
    local list = session.combatSources
    if type(list) ~= "table" or API.IsSecret(list) then return end
    return list, session.maxAmount
end

local function Sources(self)
    if self.demo then return self.demo, DEMO[1][4] end
    if Counting() then return Session(Span(self), Mode(self)) end
end

local function Anything()
    if not Counting() then return false end
    local e = Enum and Enum.DamageMeterSessionType
    for _, span in ipairs({ e and e.Current or 1, e and e.Overall or 0 }) do
        for _, mode in ipairs(MODES) do
            local list = Session(span, mode)
            if list and list[1] then return true end
        end
    end
    return false
end

local function Pick(list, open)
    local out, mine = {}, nil
    for i, s in ipairs(list) do
        local me = s.isLocalPlayer == true
        if me or open and i <= ROWS then
            local one = { source = s, at = i, mine = me }
            if open and i <= ROWS then out[i] = one end
            if me then mine = one end
        end
        if mine and (not open or i >= ROWS) then break end
    end
    if not open then return out, mine end
    if mine and mine.at > ROWS then out[ROWS] = mine end
    return out, mine
end

local function Others(self, show, max, mode)
    local l, p = self.list, self.db.profile
    local n = 0
    for i, r in ipairs(self.rows) do
        if show[i] and pcall(Fill, r, show[i], max, mode) then n = i else r:Hide() end
    end
    l.empty:SetShown(n == 0)
    l.next:SetText("Click: " .. MODES[p.mode % #MODES + 1].name)
    l.turn:SetText("Right-click: " .. (p.overall and "only this fight" or "all your fights"))
    l:SetHeight(2 * PAD + math.max(1, n) * (ROW_H + ROW_GAP) + HINT_H)
end

M.Refresh = function(self)
    local f = self.frame
    if not f then return end
    self.dirty = nil
    local mode = Mode(self)
    local list, max
    if self.db.profile.on then list, max = Sources(self) end
    local open = self.list:IsShown()
    local ok, show, mine = pcall(Pick, list or {}, open)
    if not ok then show, mine = {}, nil end
    if not (ok and list and list[1]) and not (self.db.profile.on and (self.since and list or Anything())) then
        f:Hide()
        return
    end
    f.title:SetText(mode.short or mode.name)
    f.span:SetText(self.db.profile.overall and "All fights" or "This fight")
    f.time:SetText(Clock(self))
    f.fit()
    if not pcall(FillMine, f, mine, max, mode) then FillMine(f) end
    if open then Others(self, show, max, mode) end
    f:Show()
end

local function Open(self)
    local f, l = self.frame, self.list
    l:Show()
    self:Refresh()
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local room = UIParent:GetHeight() - (f:GetTop() or 0) * k
    l:ClearAllPoints()
    if room < (l:GetHeight() + GAP) * k then
        l:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -GAP)
    else
        l:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, GAP)
    end
end

local function MakeList(self)
    local l = CreateFrame("Frame", nil, self.frame)
    l:SetFrameStrata("HIGH")
    l:SetSize(W, 100)
    l:SetPoint("BOTTOMLEFT", self.frame, "TOPLEFT", 0, GAP)
    l:Hide()
    C.Plate(l, "tooltip_thin", 18, 5)
    C.SizePlate(l, 1)
    self.list, self.rows = l, {}
    for i = 1, ROWS do self.rows[i] = MakeRow(self, i) end
    l.empty = Words(l, NAME_FONT, "CENTER", "sub")
    l.empty:SetPoint("TOP", l, "TOP", 0, -PAD - 3)
    l.empty:SetText("Nothing to count yet")
    l.next = Words(l, SMALL_FONT, "LEFT", "sub")
    l.next:SetPoint("BOTTOMLEFT", l, "BOTTOMLEFT", PAD + 2, PAD + 13)
    l.turn = Words(l, SMALL_FONT, "LEFT", "sub")
    l.turn:SetPoint("BOTTOMLEFT", l, "BOTTOMLEFT", PAD + 2, PAD - 2)
    l.zero = Words(l, SMALL_FONT, "RIGHT", "sub")
    l.zero:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT", -PAD - 2, PAD + 13)
    l.zero:SetText("Shift+click: reset")
    l:SetScript("OnShow", function() l:SetAlpha(0) end)
    l:SetScript("OnUpdate", function(_, elapsed)
        local a = l:GetAlpha()
        if a < 1 then l:SetAlpha(math.min(1, a + elapsed / FADE)) end
    end)
end

M.Sample = function(area, k, x, y)
    local f = CreateFrame("Frame", nil, area)
    f:SetSize(W, H)
    f:SetScale(k)
    f:SetPoint("TOPLEFT", area, "TOPLEFT", x / k, -y / k)
    MakeBar(f)
    local title = Words(f, TITLE_FONT, "LEFT", "title")
    title:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", MEDAL - 4, BAR_H + 3)
    title:SetText(MODES[1].name)
    local list = CreateFrame("Frame", nil, f)
    list:SetSize(W, 2 * PAD + #DEMO * (ROW_H + ROW_GAP) - ROW_GAP)
    list:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -GAP)
    C.Plate(list, "tooltip_thin", 18, 5)
    C.SizePlate(list, 1)
    for i, d in ipairs(DEMO) do
        local one = { at = i, mine = d[5], source = { name = d[1], classFilename = d[2], amountPerSecond = d[3], totalAmount = d[4] } }
        Fill(MakeRow({ list = list }, i), one, DEMO[1][4], MODES[1])
        if d[5] then FillMine(f, one, DEMO[1][4], MODES[1]) end
    end
    return f
end

M.Spot = function(layout)
    return (layout == "modern" or layout == "legacy") and LIKE or layout == "split" and ABOVE or BOX
end

local function Build(self)
    if self.frame then return end
    local b = M.Spot(C.Layout())
    local g = C.Group("DamageMeterGroup", b.anchor, "MEDIUM")
    local f = CreateFrame("Frame", "GonkastUIDamageMeter", g)
    C.Place(f, nil, g, b)
    f:Hide()
    self.frame = f
    local head = CreateFrame("Button", nil, f)
    head:SetAllPoints(f)
    head:SetFrameLevel(f:GetFrameLevel() + 12)
    head:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f.head = head
    MakeBar(f)
    f.title, f.span, f.time = Words(head, TITLE_FONT, "LEFT", "title"), Words(head, SMALL_FONT, "LEFT", "sub"), Words(head, NAME_FONT, "RIGHT", "text")
    f.title:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", MEDAL - 4, BAR_H + 3)
    f.span:SetPoint("BOTTOMLEFT", f.title, "BOTTOMRIGHT", 6, 0)
    f.time:SetPoint("BOTTOMRIGHT", f.bar, "TOPRIGHT", 0, 13)
    f.fit = ns.Panel.Fit(f.span, function()
        return (f.bar:GetRight() or 0) - (f:GetLeft() or 0) - MEDAL + 4 - f.title:GetStringWidth() - f.time:GetStringWidth() - 14
    end)
    MakeList(self)
    head:SetScript("OnEnter", function() Open(self) end)
    head:SetScript("OnLeave", function() self.list:Hide() end)
    f:SetScript("OnHide", function() self.list:Hide() end)
    head:SetScript("OnClick", function(_, button)
        local p = self.db.profile
        if IsShiftKeyDown() then Try(C_DamageMeter.ResetAllCombatSessions)
        elseif button == "RightButton" then p.overall = not p.overall
        else p.mode = p.mode % #MODES + 1 end
        self:Refresh()
    end)
    local since = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        since = since + elapsed
        if since < (self.list:IsShown() and EVERY or CALM) then return end
        since = 0
        if self.dirty then self:Refresh() elseif self.since then f.time:SetText(Clock(self)) end
    end)
end

M.Frame = function(self)
    if not (self.db.profile.on and Wanted()) then return end
    Build(self)
    return self.frame
end

M.Demo = function(self, on)
    if on and not (self.db.profile.on and Wanted()) then on = false end
    if (self.demo ~= nil) == (on and true or false) then return end
    if on then
        Build(self)
        self.demo = {}
        for i, d in ipairs(DEMO) do
            self.demo[i] = { name = d[1], classFilename = d[2], amountPerSecond = d[3], totalAmount = d[4], isLocalPlayer = d[5] or false }
        end
    else
        self.demo = nil
    end
    self:Refresh()
end

local function Cover(self)
    local theirs = _G.DamageMeter
    if not theirs or type(theirs.HookScript) ~= "function" then return end
    if not self.covered then
        self.covered = true
        theirs:HookScript("OnShow", function() Cover(self) end)
    end
    if not self.db.profile.on or (InCombatLockdown() and theirs:IsProtected()) then return end
    theirs:Hide()
end

M.Renews = function() return Try(C_CVar and C_CVar.GetCVar, RENEW) == "1" end

M.SetRenews = function(on) Try(C_CVar and C_CVar.SetCVar, RENEW, on and "1" or "0") end

M.SetOverall = function(self, on)
    self.db.profile.overall = on and true or false
    self:Refresh()
end

M.SetOn = function(self, on)
    self.db.profile.on = on and true or false
    if on then
        Build(self)
        Cover(self)
    else
        self.demo = nil
        local theirs = _G.DamageMeter
        if theirs then Try(theirs.UpdateShownState, theirs) end
    end
    self:Refresh()
end

M.OnEnable = function(self)
    if not M.Available() then return end
    if self.db.profile.on then Build(self) end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "ADDON_LOADED", "CVAR_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
        "DAMAGE_METER_COMBAT_SESSION_UPDATED", "DAMAGE_METER_CURRENT_SESSION_UPDATED", "DAMAGE_METER_RESET" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event, name)
        if event == "CVAR_UPDATE" then
            if not (API.IsSafeString(name) and name == CVAR) then return end
            if self.demo and not Wanted() then self.demo = nil end
        end
        if event == "ADDON_LOADED" then Cover(self) return end
        if event == "PLAYER_REGEN_DISABLED" then self.since = GetTime()
        elseif event == "PLAYER_REGEN_ENABLED" then self.since = nil
        elseif event == "PLAYER_ENTERING_WORLD" then Cover(self) end
        if self.frame and self.frame:IsShown() and event:find("SESSION_UPDATED", 1, true) then self.dirty = true
        else self:Refresh() end
    end)
    Cover(self)
    self:Refresh()
end
