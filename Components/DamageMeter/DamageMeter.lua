local _, ns = ...

local M = ns:NewModule("DamageMeter")
M.label = "Damage meter"
M.defaults = { profile = { on = true, mode = 1, overall = false } }

local C, API = ns.Canvas, ns.API
local BOX = { x = 1328, y = 882, w = 250, h = 189, anchor = "BOTTOMRIGHT" }
local ABOVE = { x = 54, y = 566, w = 250, h = 189, anchor = "BOTTOMLEFT" }
local LIKE = { x = 24, y = 674, w = 250, h = 189, anchor = "BOTTOMLEFT" }
local HEAD, RULE, FIRST, STEP, ROWS = 20, 18, 46, 30, 5
local LINE, BAR, TOTAL_W = 16, 5, 44
local TITLE_FONT, NAME_FONT, SMALL_FONT = 14, 12, 11
local EVERY, BRIGHT, EMPTY = 0.3, 1.12, 0.2
local CVAR = "damageMeterEnabled"
local MODES = {
    { name = "Damage", kind = "DamageDone", id = 0, rate = true },
    { name = "Healing", kind = "HealingDone", id = 2, rate = true },
    { name = "Damage taken", kind = "DamageTaken", id = 7, rate = true },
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

local function Short(v)
    if not v then return "" end
    return Try(AbbreviateNumbers, v) or Try(AbbreviateLargeNumbers, v) or v
end

local function Put(fs, v)
    if not pcall(fs.SetText, fs, v) then fs:SetText("") end
end

local function MakeRow(self, i)
    local r = CreateFrame("Frame", nil, self.frame)
    r:SetSize(BOX.w, LINE + 2 + BAR)
    r:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, -(FIRST + (i - 1) * STEP))
    local bar = CreateFrame("StatusBar", nil, r)
    bar:SetHeight(BAR)
    bar:SetPoint("BOTTOMLEFT")
    bar:SetPoint("BOTTOMRIGHT")
    local crystal = C.SkinFile("options\\slider_fill.tga")
    bar:SetStatusBarTexture(crystal)
    r.bar = bar
    r.back = bar:CreateTexture(nil, "BACKGROUND", nil, 0)
    r.back:SetAllPoints(bar)
    r.back:SetTexture(crystal)
    C.BarShadow(r, bar)
    local top = CreateFrame("Frame", nil, bar)
    top:SetAllPoints(bar)
    top:SetFrameLevel(bar:GetFrameLevel() + 1)
    C.BarShade(top, bar, 0.35)
    local function Text(size, side, w, role)
        local fs = r:CreateFontString(nil, "OVERLAY")
        C.StyleText(fs, size)
        C.Paint(fs, role)
        fs:SetJustifyH(side)
        fs:SetWordWrap(false)
        fs:SetSize(w, LINE)
        return fs
    end
    r.total = Text(SMALL_FONT, "RIGHT", TOTAL_W, "sub")
    r.total:SetPoint("TOPRIGHT")
    r.rate = Text(NAME_FONT, "RIGHT", TOTAL_W + 8, "text")
    r.rate:SetPoint("TOPRIGHT", r.total, "TOPLEFT", 0, 0)
    r.name = Text(NAME_FONT, "LEFT", BOX.w - 2 * TOTAL_W - 14, "text")
    r.name:SetPoint("TOPLEFT")
    r:Hide()
    return r
end

local function Fill(r, s, max, mode)
    local class = s.classFilename
    local c = API.IsSafeString(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    local cr, cg, cb = 0.75, 0.70, 0.60
    if c then cr, cg, cb = c.r, c.g, c.b end
    local k = math.min(BRIGHT, 1 / math.max(cr, cg, cb, 0.01))
    r.bar:SetStatusBarColor(cr * k, cg * k, cb * k)
    r.back:SetVertexColor(cr * EMPTY, cg * EMPTY, cb * EMPTY)
    if not (pcall(r.bar.SetMinMaxValues, r.bar, 0, max) and pcall(r.bar.SetValue, r.bar, s.totalAmount)) then
        r.bar:SetMinMaxValues(0, 1)
        r.bar:SetValue(0)
    end
    local name = s.name
    if API.IsSafeString(name) then name = Try(Ambiguate, name, "short") or name end
    Put(r.name, name)
    C.Paint(r.name, s.isLocalPlayer == true and "title" or "text")
    Put(r.rate, mode.rate and Short(s.amountPerSecond) or "")
    Put(r.total, Short(s.totalAmount))
    r:Show()
end

local function Clock(self)
    local v
    if self.demo then v = 42
    elseif self.since and not self.db.profile.overall then v = GetTime() - self.since
    else v = Try(C_DamageMeter.GetSessionDurationSeconds, Span(self)) end
    if not API.IsSafeNumber(v) or v <= 0 then return "" end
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

local function Pick(list)
    local out, mine = {}, nil
    for i, s in ipairs(list) do
        if i <= ROWS then out[i] = s end
        if s.isLocalPlayer == true then mine = i end
        if i >= ROWS and mine then break end
    end
    if mine and mine > ROWS then out[ROWS] = list[mine] end
    return out
end

M.Refresh = function(self)
    local f = self.frame
    if not f then return end
    self.dirty = nil
    local mode = Mode(self)
    local list, max
    if self.db.profile.on then list, max = Sources(self) end
    local ok, show = pcall(Pick, list or {})
    if not ok then show = {} end
    if #show == 0 and not (self.db.profile.on and (self.since and list or Anything())) then
        f:Hide()
        return
    end
    f.title:SetText(mode.name)
    f.span:SetText(self.db.profile.overall and "Overall" or "Current")
    f.time:SetText(Clock(self))
    f.empty:SetShown(#show == 0)
    for i, r in ipairs(self.rows) do
        if not (show[i] and pcall(Fill, r, show[i], max, mode)) then r:Hide() end
    end
    f:Show()
end

local function Tip(self)
    GameTooltip:SetOwner(self.frame.head, "ANCHOR_TOP")
    GameTooltip:SetText("Damage meter", 1, 1, 1)
    GameTooltip:AddLine("Click: what it counts", 1, 0.82, 0)
    GameTooltip:AddLine("Right-click: this fight or all of them", 1, 0.82, 0)
    GameTooltip:Show()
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
    self.frame, self.rows = f, {}
    local head = CreateFrame("Button", nil, f)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(HEAD)
    head:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f.head = head
    local function Text(size, role)
        local fs = head:CreateFontString(nil, "OVERLAY")
        C.StyleText(fs, size)
        C.Paint(fs, role)
        fs:SetWordWrap(false)
        return fs
    end
    f.title, f.span, f.time = Text(TITLE_FONT, "title"), Text(SMALL_FONT, "sub"), Text(NAME_FONT, "text")
    f.title:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", 0, 3)
    f.span:SetPoint("BOTTOMLEFT", f.title, "BOTTOMRIGHT", 6, 1)
    f.time:SetPoint("BOTTOMRIGHT", head, "BOTTOMRIGHT", 0, 3)
    local rule = f:CreateTexture(nil, "ARTWORK")
    local _, _, _, _, _, art = C.Texture("skin/01_divider_stepped")
    C.ApplyTexture(rule, "skin/01_divider_stepped")
    rule:SetSize(BOX.w, BOX.w * (art and art.h / art.w or 0.083))
    rule:SetPoint("TOP", f, "TOP", 0, -RULE)
    C.Shadow(f, rule, "skin/01_divider_stepped")
    for i = 1, ROWS do self.rows[i] = MakeRow(self, i) end
    f.empty = f:CreateFontString(nil, "OVERLAY")
    C.StyleText(f.empty, NAME_FONT)
    C.Paint(f.empty, "sub")
    f.empty:SetPoint("TOP", f, "TOP", 0, -FIRST)
    f.empty:SetText("Nothing to count yet")
    f.empty:Hide()
    head:SetScript("OnEnter", function()
        C.Paint(f.title, "text")
        Tip(self)
    end)
    head:SetScript("OnLeave", function()
        C.Paint(f.title, "title")
        GameTooltip:Hide()
    end)
    head:SetScript("OnClick", function(_, button)
        local p = self.db.profile
        if button == "RightButton" then p.overall = not p.overall
        else p.mode = p.mode % #MODES + 1 end
        self:Refresh()
    end)
    local since = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        since = since + elapsed
        if since < EVERY then return end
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
