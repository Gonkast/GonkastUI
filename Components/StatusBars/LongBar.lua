local _, ns = ...

local M = ns:GetModule("StatusBars")
local C = ns.Canvas

local BOX = { x = 640, y = 1043, w = 640, h = 26 }
local TICKS, TEXT, UNDER = 10, 11, 0.5
local BRIGHT, REST, EMPTY = 1.12, 0.45, 0.2
local EASE, SHADE = 6, 0.7

local function Ease(bar, elapsed)
    local v = bar:GetValue()
    local gap = bar.goal - v
    if math.abs(gap) < 0.0008 then
        bar:SetValue(bar.goal)
        bar:SetScript("OnUpdate", nil)
        return
    end
    bar:SetValue(v + gap * math.min(1, elapsed * EASE))
end

M.BuildLong = function(self)
    local g = C.Group("XPBarGroup", "BOTTOM", "MEDIUM")
    local f = CreateFrame("Button", "GonkastUIXPBar", g)
    C.Place(f, nil, g, BOX)
    f:RegisterForClicks("AnyUp")
    self.long = f

    C.BarShadow(f, f)
    local edge = CreateFrame("Frame", nil, f)
    edge:SetAllPoints(f)
    edge:SetFrameLevel(f:GetFrameLevel() + 2)
    C.Long(edge, edge, "xp_track", "base", "BORDER")

    local bar = CreateFrame("StatusBar", nil, f)
    bar:SetFrameLevel(f:GetFrameLevel() + 1)
    local art = ns.GetConfig("OptionsArt").xp_track.base
    local ch, wide = art.channel, art.w * BOX.h / art.h
    local left, right = ch[1] * wide, (1 - ch[3]) * wide
    bar:SetPoint("TOPLEFT", f, "TOPLEFT", left, -ch[2] * BOX.h + UNDER)
    bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -right, (1 - ch[4]) * BOX.h - UNDER)
    self.longWide = BOX.w - left - right
    local back = bar:CreateTexture(nil, "BACKGROUND", nil, -2)
    local crystal = C.SkinFile("options\\xp_track_fill.tga")
    back:SetAllPoints(bar)
    back:SetTexture(crystal)
    self.longBack = back
    bar:SetStatusBarTexture(crystal)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar.goal = 0
    self.longBar = bar
    local rest = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    rest:SetPoint("TOPLEFT", bar, "TOPLEFT")
    rest:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT")
    rest:SetTexture(crystal)
    rest:Hide()
    self.longRest = rest

    local top = CreateFrame("Frame", nil, bar)
    top:SetAllPoints(bar)
    top:SetFrameLevel(edge:GetFrameLevel() + 1)
    local shade = C.InnerShadowOn() and C.Long(edge, edge, "xp_track", "inner_shadow", "BACKGROUND")
    if shade then shade:SetAlpha(SHADE * C.ShadowAlpha()) end
    local w = self.longWide
    for i = 1, TICKS - 1 do
        if i ~= TICKS / 2 then
            local t = top:CreateTexture(nil, "ARTWORK", nil, 1)
            t:SetColorTexture(0.05, 0.035, 0.025, 0.7)
            t:SetWidth(1)
            t:SetPoint("TOP", top, "TOPLEFT", w * i / TICKS, -1)
            t:SetPoint("BOTTOM", top, "BOTTOMLEFT", w * i / TICKS, 1)
        end
    end
    local fs = top:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, TEXT)
    C.Paint(fs, "text")
    fs:SetPoint("CENTER", f, "CENTER", 0, 0)
    fs:SetWordWrap(false)
    self.longText = fs

    f:SetScript("OnEnter", function() self:ShowTooltip(f) end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:SetScript("OnClick", function(_, button)
        if button == "RightButton" and self:NextMode() and f:IsMouseOver() then self:ShowTooltip(f) end
    end)
end

M.UpdateLong = function(self, _, mode, color, frac, text, rested)
    local f, bar = self.long, self.longBar
    if not f then return end
    f:SetShown(mode ~= nil)
    if not mode then return end
    local r, g, b = C.FillColor(color[1], color[2], color[3])
    local k = math.min(BRIGHT, 1 / math.max(r, g, b, 0.01))
    bar:SetStatusBarColor(r * k, g * k, b * k)
    self.longBack:SetVertexColor(r * EMPTY, g * EMPTY, b * EMPTY)
    if self.longMode ~= mode or frac < bar.goal then
        bar:SetScript("OnUpdate", nil)
        bar:SetValue(frac)
    elseif frac > bar.goal then
        bar:SetScript("OnUpdate", Ease)
    end
    self.longMode, bar.goal = mode, frac
    self.longRest:SetShown(rested ~= nil and rested > frac)
    if rested then
        local part = math.min(1, rested)
        self.longRest:SetWidth(math.max(1, self.longWide * part))
        self.longRest:SetTexCoord(0, part, 0, 1)
        self.longRest:SetVertexColor(r * REST, g * REST, b * REST)
    end
    self.longText:SetFormattedText("%d%%   %s", math.floor(frac * 100), text)
end
