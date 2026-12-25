local _, ns = ...

local M = ns:GetModule("NamePlates")
local C = ns.Canvas
local API = ns.API
local pcall = pcall

local WHITE = "Interface\\Buttons\\WHITE8X8"
local GLOW = "Interface\\AddOns\\GonkastUI\\Media\\FX\\soft_light.tga"
local LINE = { inset = 8, y = 4, h = 4, icon = 13, gap = 4, font = 11 }
local BAR = { wide = 1.1, y = 1, font = 10, lock = 17 }
local GOLD, TIP = { 0.80, 0.56, 0.20 }, { 1, 0.92, 0.70, 0.95 }
local HOLD = 3
local style = "bar"

local START = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_UPDATE",
    "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_UPDATE", "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }
local STOP = { "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_EMPOWER_STOP" }

local laid
local function Layout()
    if laid ~= nil then return laid end
    laid = false
    local he, from = C.Get("nameplate-health-frame"), C.Get("player-cast")
    if not (he and from) then return laid end
    local w = he.w * BAR.wide
    local k = w / from.w
    local x, y = he.x + (he.w - w) / 2, he.y + he.h + BAR.y
    local function Move(e)
        local r = {}
        for key, v in pairs(e) do r[key] = v end
        r.x, r.y = x + (e.x - from.x) * k, y + (e.y - from.y) * k
        r.w, r.h = e.w and e.w * k, e.h and e.h * k
        return r
    end
    for _, part in ipairs({ "", "-frame", "-fill", "-icon" }) do
        local e = C.Get("player-cast" .. part)
        if not e then return laid end
        local r = Move(e)
        if e.track then r.track = Move(e.track) end
        C.Override("nameplate-cast" .. part, r)
    end
    local t = C.Get("nameplate-cast-fill").track
    local top, timeW = t.y + t.h / 2 - BAR.font * 0.62, 22
    C.Override("nameplate-cast-spell", { x = t.x + 4, y = top, w = t.w - timeW - 12, h = 0, font = BAR.font, align = "LEFT" })
    C.Override("nameplate-cast-time", { x = t.x + t.w - timeW - 6, y = top, w = timeW, h = 0, font = BAR.font, align = "RIGHT" })
    laid = true
    return laid
end

local function BuildBar(f, cb)
    if not Layout() then return end
    local c = cb.BuildAlone(f, "nameplate-cast")
    if not c then return end
    if c.lock then
        c.lock:SetSize(BAR.lock, BAR.lock)
        c.lock:ClearAllPoints()
        c.lock:SetPoint("CENTER", c.icon, "BOTTOM", 0, 0)
    end
    local e = C.Get("nameplate-cast-frame")
    c.bottom = e.y + e.h
    return c
end

local function BuildLine(f, cb)
    local he = C.Get("nameplate-health-frame")
    local box = { x = he.x + LINE.inset, y = he.y + he.h + LINE.y, w = he.w - LINE.inset * 2, h = LINE.h + LINE.gap + LINE.icon }
    local c = CreateFrame("Frame", nil, f)
    C.Place(c, nil, f, box)
    c:SetFrameLevel(f:GetFrameLevel() + 3)
    local veil = c:CreateTexture(nil, "BACKGROUND", nil, -8)
    veil:SetTexture(GLOW)
    veil:SetVertexColor(0, 0, 0, 0.6)
    veil:SetPoint("TOPLEFT", c, "TOPLEFT", -14, 10)
    veil:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 14, -10)
    local bar = CreateFrame("StatusBar", nil, c)
    bar:SetPoint("TOPLEFT", c, "TOPLEFT")
    bar:SetSize(box.w, LINE.h)
    bar:SetStatusBarTexture(WHITE)
    bar:SetMinMaxValues(0, 1)
    local back = bar:CreateTexture(nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
    back:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
    back:SetColorTexture(0.05, 0.04, 0.03, 0.95)
    c.bar = bar
    local rim = c:CreateTexture(nil, "BORDER")
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(LINE.icon, LINE.icon)
    c.icon:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 0, 0)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    rim:SetPoint("TOPLEFT", c.icon, "TOPLEFT", -1, 1)
    rim:SetPoint("BOTTOMRIGHT", c.icon, "BOTTOMRIGHT", 1, -1)
    rim:SetColorTexture(0.05, 0.04, 0.03, 0.95)
    local function Text(align)
        local fs = c:CreateFontString(nil, "OVERLAY")
        C.StyleText(fs, LINE.font)
        C.Paint(fs, "text")
        fs:SetWordWrap(false)
        fs:SetJustifyH(align)
        return fs
    end
    c.time = Text("RIGHT")
    c.time:SetWidth(24)
    c.time:SetPoint("RIGHT", c, "BOTTOMRIGHT", 0, LINE.icon / 2)
    c.spell = Text("LEFT")
    c.spell:SetPoint("LEFT", c.icon, "RIGHT", 4, 0)
    c.spell:SetPoint("RIGHT", c.time, "LEFT", -2, 0)
    local top = CreateFrame("Frame", nil, c)
    top:SetAllPoints(c)
    top:SetFrameLevel(bar:GetFrameLevel() + 2)
    local lock = top:CreateTexture(nil, "OVERLAY")
    if C.ApplyTexture(lock, "icon/role_tank") then
        lock:SetSize(18, 18)
        lock:SetPoint("CENTER", bar, "LEFT", 0, 0)
        lock:Hide()
        c.lock = lock
    end
    c.bottom = box.y + box.h
    c:Hide()
    return cb.Adopt(c)
end

local function Cast(f)
    local all = f.casts
    if not all then
        all = {}
        f.casts = all
    end
    if all[style] == nil then
        local cb = ns:GetModule("CastBar", true)
        local ok, c = xpcall(function()
            return cb and (style == "line" and BuildLine or BuildBar)(f, cb)
        end, geterrorhandler())
        all[style] = ok and c or false
        if all[style] then
            c.tone, c.color = true, GOLD
            local tip = c.bar:CreateTexture(nil, "OVERLAY")
            tip:SetColorTexture(TIP[1], TIP[2], TIP[3], TIP[4])
            tip:SetWidth(1.5)
            local fill = c.bar:GetStatusBarTexture()
            tip:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0)
            tip:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
            c:HookScript("OnShow", function()
                f.castBottom = c.bottom
                M.Sides(f)
            end)
            c:HookScript("OnHide", function()
                if not f.castBottom then return end
                C_Timer.After(HOLD, function()
                    if c:IsShown() or not f.castBottom then return end
                    f.castBottom = nil
                    M.Sides(f)
                end)
            end)
        end
    end
    return all[style] or nil
end

local function Wanted(f)
    return style ~= "off" and f.unit and not f.nameOnly and not M.IsCovered(f)
end

local function Busy(unit)
    local ok, busy = pcall(function()
        if UnitCastingInfo(unit) then return true end
        if UnitChannelInfo(unit) then return true end
        return false
    end)
    return not ok or busy
end

local function Quiet(f)
    f.castBottom = nil
    for _, c in pairs(f.casts or {}) do
        if c then
            c.Stop()
            c.unit = nil
        end
    end
end

M.SyncCast = function(f)
    if not Wanted(f) then return Quiet(f) end
    local c = f.casts and f.casts[style]
    if c and c.unit == f.unit and c:IsShown() then return end
    if not Busy(f.unit) then return Quiet(f) end
    c = Cast(f)
    if not c then return end
    c.unit = f.unit
    c.Start()
end

M.SetCastStyle = function(self, v)
    self.db.profile.castBar = v
    for _, f in pairs(M.plates) do Quiet(f) end
    style = v
    for _, f in pairs(M.plates) do
        M.SyncCast(f)
        M.Sides(f)
    end
end

M.StartCasts = function(self)
    style = self.db.profile.castBar or "bar"
    local ev = CreateFrame("Frame")
    local starts = {}
    for _, e in ipairs(START) do
        starts[e] = true
        pcall(ev.RegisterEvent, ev, e)
    end
    for _, e in ipairs(STOP) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event, unit, _, _, a, b)
        if not API.IsSafeString(unit) then return end
        local f = M.plates[unit]
        if not f or not Wanted(f) then return end
        local c = f.casts and f.casts[style]
        if not c and starts[event] then c = Cast(f) end
        if not c or not starts[event] and c.unit ~= unit then return end
        c.unit = unit
        c.Event(event, a, b)
    end)
end
