local _, ns = ...

local M = ns:NewModule("Tooltip")
M.label = "Tooltips"
M.standDowns = { "TipTac", "TinyTooltip" }
M.defaults = { profile = {} }

local C = ns.Canvas
local API = ns.API

local TIPS = {
    "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2",
    "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2", "EmbeddedItemTooltip",
    "GameTooltipTooltip", "SmallTextTooltip", "NamePlateTooltip", "FriendsTooltip",
}

local function LineColor(fs)
    local ok, r, g, b = pcall(fs.GetTextColor, fs)
    if ok and API.IsSafeNumber(r) and API.IsSafeNumber(g) and API.IsSafeNumber(b) then return r, g, b end
end
local function IsWhite(r, g, b) return r > 0.97 and g > 0.97 and b > 0.97 end
local function IsYellow(r, g, b) return r > 0.97 and math.abs(g - 0.82) < 0.03 and b < 0.03 end

local function Geometry()
    local f, n, l1, l2 = C.Get("tooltip-frame"), C.Get("tooltip-name"), C.Get("tooltip-line-1"), C.Get("tooltip-line-2")
    local fill = C.Get("tooltip-health-fill")
    if not (f and n and l1) then return end
    local g = { frame = f, header = n.font or 19, text = l1.font or 16 }
    g.textX = n.x - f.x
    g.textY = n.y + (n.font or 19) * 0.1 - f.y
    if fill then
        local last = l2 or l1
        g.bar = {
            x = fill.x - f.x, h = fill.h,
            bottom = f.y + f.h - (fill.y + fill.h),
            gap = fill.y - (last.y + (last.font or 16) * 1.2),
            tex = fill.fillTex,
        }
    end
    return g
end

local PAD = 10

local function Scale(tt)
    local r = C.Root()
    local a, b = r:GetEffectiveScale(), tt:GetEffectiveScale()
    if not (a and b and b > 0) then return 1 end
    return a / b
end

local INSET = C.PLATE_INSET
local SHADOW_EDGE, SHADOW_OUT = 18, 8
local HEAD_GAP = 6
local LINE_DROP = 3

local function SkinFile(name)
    return C.SkinFile(name .. ".tga")
end

local WHITE = "Interface\\Buttons\\WHITE8X8"

local function BuildFrame(self, tt)
    local shadow = CreateFrame("Frame", nil, tt, "BackdropTemplate")
    local bd = CreateFrame("Frame", nil, tt)
    C.Plate(bd)
    tt.__gonkShadow, tt.__gonkBackdrop = shadow, bd
    local band = bd:CreateTexture(nil, "BACKGROUND", nil, 2)
    band:SetTexture(WHITE)
    band:SetGradient("VERTICAL", CreateColor(0.34, 0.38, 0.47, 0.08), CreateColor(0.34, 0.38, 0.47, 0.34))
    local line = bd:CreateTexture(nil, "BACKGROUND", nil, 3)
    line:SetTexture(WHITE)
    band:Hide(); line:Hide()
    tt.__gonkBand, tt.__gonkLine = band, line
    if tt.NineSlice then tt.NineSlice:SetAlpha(0) end
end

local function Levels(tt)
    local lvl = tt:GetFrameLevel()
    tt.__gonkBackdrop:SetFrameLevel(math.max(0, lvl - 1))
    tt.__gonkShadow:SetFrameLevel(math.max(0, lvl - 2))
end

local function LayoutFrame(self, tt)
    local bd, shadow = tt.__gonkBackdrop, tt.__gonkShadow
    if not bd then return end
    Levels(tt)
    local k = Scale(tt)
    if tt.__gonkK == k then return end
    tt.__gonkK = k
    local g = self.geo
    local ox = math.max(0, g.textX * k - PAD)
    local oy = math.max(0, g.textY * k - PAD)
    tt.__gonkOut = { x = ox, y = oy }
    bd:ClearAllPoints()
    bd:SetPoint("TOPLEFT", tt, "TOPLEFT", -ox, oy)
    bd:SetPoint("BOTTOMRIGHT", tt, "BOTTOMRIGHT", ox, -oy)
    tt.__gonkPad = { x = ox, y = oy, gap = HEAD_GAP * k }
    C.SizePlate(bd, k)
    local so = SHADOW_OUT * k
    shadow:ClearAllPoints()
    shadow:SetPoint("TOPLEFT", bd, "TOPLEFT", -so, so)
    shadow:SetPoint("BOTTOMRIGHT", bd, "BOTTOMRIGHT", so, -so)
    shadow:SetBackdrop({ edgeFile = SkinFile("tooltip_shadow"), edgeSize = SHADOW_EDGE * k })
    shadow:SetBackdropBorderColor(1, 1, 1, C.ShadowAlpha())
    for _, piece in ipairs({ shadow:GetRegions() }) do
        if piece.SetDrawLayer then piece:SetDrawLayer("BACKGROUND", -8) end
    end
    local name = tt.GetName and tt:GetName()
    local title = name and _G[name .. "TextLeft1"]
    local band, line = tt.__gonkBand, tt.__gonkLine
    tt.__gonkTitle = title
    if title then
        band:ClearAllPoints()
        band:SetPoint("TOPLEFT", bd, "TOPLEFT", INSET * k, -INSET * k)
        band:SetPoint("TOPRIGHT", bd, "TOPRIGHT", -INSET * k, -INSET * k)
        band:SetPoint("BOTTOM", title, "BOTTOM", 0, -LINE_DROP * k)
        local mx = math.max(INSET, g.textX - INSET - 4) * k
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", band, "BOTTOMLEFT", mx, 0)
        line:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT", -mx, 0)
        line:SetHeight(k)
    end
end

local function UpdateHeader(tt)
    local band, line, title = tt.__gonkBand, tt.__gonkLine, tt.__gonkTitle
    if not band then return end
    local ok, n = pcall(tt.NumLines, tt)
    local shown = title and ok and API.IsSafeNumber(n) and n >= 2 or false
    band:SetShown(shown)
    line:SetShown(shown)
    local pad = tt.__gonkPad
    if pad then
        local bd = tt.__gonkBackdrop
        bd:SetPoint("BOTTOMRIGHT", tt, "BOTTOMRIGHT", pad.x, -(pad.y + (shown and pad.gap or 0)))
        local second = shown and _G[tt:GetName() .. "TextLeft2"]
        if second then pcall(second.SetPoint, second, "TOPLEFT", title, "BOTTOMLEFT", 0, -(2 + pad.gap)) end
    end
    if not shown then return end
    local r, g, b = LineColor(title)
    local text, gold = C.Color("text"), C.Color("title")
    if not r or IsWhite(r, g, b) or IsYellow(r, g, b)
        or (math.abs(r - text[1]) < 0.02 and math.abs(g - text[2]) < 0.02 and math.abs(b - text[3]) < 0.02) then
        r, g, b = gold[1], gold[2], gold[3]
    end
    line:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0.75), CreateColor(r, g, b, 0))
end

local function PaintLines(tt)
    local name = tt.GetName and tt:GetName()
    local ok, n = pcall(tt.NumLines, tt)
    if not (name and ok and API.IsSafeNumber(n)) then return end
    local text, title, sub = C.Color("text"), C.Color("title"), C.Color("sub")
    for i = 1, n do
        for _, side in ipairs({ "Left", "Right" }) do
            local fs = _G[name .. "Text" .. side .. i]
            local r, g, b
            if fs and fs:IsShown() then r, g, b = LineColor(fs) end
            local c = r and (IsWhite(r, g, b) and text or IsYellow(r, g, b) and (i == 1 and title or sub))
            if c then fs:SetTextColor(c[1], c[2], c[3]) end
        end
    end
end

local function Dress(tt)
    PaintLines(tt)
    UpdateHeader(tt)
end

local function Skin(self, tt)
    if not tt or tt.__gonkSkinned then return end
    tt.__gonkSkinned = true
    BuildFrame(self, tt)
    tt:HookScript("OnShow", function(s)
        if s.NineSlice then s.NineSlice:SetAlpha(0) end
        LayoutFrame(self, s)
        Dress(s)
    end)
    hooksecurefunc(tt, "Show", Dress)
    if tt:IsShown() then LayoutFrame(self, tt); Dress(tt) end
end

local FONTS = {
    { "GameTooltipHeaderText", "header" },
    { "GameTooltipText", "text" },
    { "GameTooltipTextSmall", "text" },
}

local function ApplyFonts(self)
    local k = Scale(GameTooltip)
    for _, f in ipairs(FONTS) do
        local fo = _G[f[1]]
        if fo and fo.SetFont then
            pcall(C.SetFont, fo, self.geo[f[2]], k)
            if fo.SetSpacing and f[2] == "text" then pcall(fo.SetSpacing, fo, 2 * k) end
        end
    end
end

local function ReactionColor(self, unit)
    local hostile, friendly = self.hostile, self.friendly
    if not unit then return nil end
    local okE, exists = pcall(UnitExists, unit)
    if not (okE and API.IsSafeBool(exists) and exists) then return nil end
    if API.SafeBool(UnitIsPlayer, unit) and not API.SafeBool(UnitCanAttack, "player", unit) then return C.ClassFill(unit) or friendly end
    if API.SafeBool(UnitCanAttack, "player", unit) then return hostile end
    local okR, reaction = pcall(UnitReaction, unit, "player")
    if okR and API.IsSafeNumber(reaction) then
        return reaction >= 5 and friendly or reaction == 4 and { 0.55, 0.47, 0.14 } or hostile
    end
    return friendly
end

local function LayoutBar(self)
    local sb, tt, g = self.bar, GameTooltip, self.geo
    if not (sb and g.bar) then return end
    local k = Scale(tt)
    local line = self.barLine
    sb:ClearAllPoints()
    if line then
        sb:SetPoint("LEFT", line, "LEFT", 0, 0)
    else
        sb:SetPoint("BOTTOMLEFT", tt, "BOTTOMLEFT", PAD, PAD)
    end
    sb:SetPoint("RIGHT", tt, "RIGHT", -PAD, 0)
    sb:SetHeight(math.max(2, g.bar.h * k))
end

local function SkinBar(self)
    local sb = _G.GameTooltipStatusBar
    if not (sb and self.geo.bar) then return end
    self.bar = sb
    local path = C.Texture(self.geo.bar.tex)
    if path then sb:SetStatusBarTexture(path) end
    local edge = sb:CreateTexture(nil, "BACKGROUND", nil, -2)
    edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1)
    C.PaintLine(edge, 0.5)
    local back = sb:CreateTexture(nil, "BACKGROUND", nil, -1)
    back:SetAllPoints(sb)
    back:SetColorTexture(0.032, 0.033, 0.040, 1)
    local shade = sb:CreateTexture(nil, "OVERLAY")
    local sp, l, r, t, b = C.Texture("fx/fill_shade")
    if sp then
        shade:SetTexture(sp); shade:SetTexCoord(l, r, t, b)
        shade:SetAllPoints(sb:GetStatusBarTexture())
    end
    hooksecurefunc(sb, "SetStatusBarColor", function(s)
        if s.__gonkSet or not s.__gonkColor then return end
        s.__gonkSet = true
        s:SetStatusBarColor(C.FillColor(unpack(s.__gonkColor)))
        s.__gonkSet = nil
    end)
    sb:HookScript("OnShow", function() LayoutBar(self) end)
    GameTooltip:HookScript("OnTooltipCleared", function() self.barLine = nil end)
    LayoutBar(self)
end

local function OnUnit(self, tt)
    if tt ~= GameTooltip or not self.bar then return end
    tt:AddLine(" ")
    local n = tt:NumLines()
    self.barLine = _G["GameTooltipTextLeft" .. n]
    LayoutBar(self)
    local ok, _, unit = pcall(tt.GetUnit, tt)
    local c = ok and API.IsSafeString(unit) and ReactionColor(self, unit) or nil
    self.bar.__gonkColor = c
    if c then
        self.bar.__gonkSet = true
        self.bar:SetStatusBarColor(C.FillColor(c[1], c[2], c[3]))
        self.bar.__gonkSet = nil
    end
end

local ASIDE_X, ASIDE_Y = 1584, 1032
local COLUMN = { GonkastUIPartyFrame1 = "party", GonkastUIBosses = "bosses", GonkastUIRaid = "raid" }
local function ColumnBusy()
    local uf = ns:GetModule("UnitFrames", true)
    if C.Moved("tooltip") then return false end
    if not (uf and uf.PartyOnRight and uf.PartyOnRight()) then return false end
    for n, piece in pairs(COLUMN) do
        local f = _G[n]
        if f and f:IsVisible() and not C.Moved(piece) then return true end
    end
    return false
end

local function Anchor(self, tt)
    if tt ~= GameTooltip or not self.anchor then return end
    LayoutFrame(self, tt)
    local out = tt.__gonkOut or { x = 0, y = 0 }
    tt:ClearAllPoints()
    tt:SetPoint("BOTTOMRIGHT", ColumnBusy() and self.aside or self.anchor, "BOTTOMRIGHT", -out.x, out.y)
end

M.OnEnable = function(self)
    self.geo = Geometry()
    if not self.geo then
        ns:Print("Tooltip: the canvas has no tooltip layers (re-export the canvas).")
        return
    end
    self.hostile = C.Tint("target-health-fill") or { 0.53, 0.13, 0.1 }
    self.friendly = C.Tint("player-health-left-fill") or { 0.27, 0.46, 0.16 }

    local g = C.Group("TooltipGroup", "BOTTOMRIGHT")
    self.anchor = C.Frame(g, "tooltip-frame")
    self.aside = CreateFrame("Frame", nil, g)
    self.aside:SetSize(1, 1)
    self.aside:SetPoint("BOTTOMRIGHT", g, "TOPLEFT", ASIDE_X, -ASIDE_Y)

    for _, n in ipairs(TIPS) do Skin(self, _G[n]) end
    if type(GameTooltip_SetDefaultAnchor) == "function" then
        hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tt) Anchor(self, tt) end)
    end
    if type(SharedTooltip_SetBackdropStyle) == "function" then
        hooksecurefunc("SharedTooltip_SetBackdropStyle", function(tt)
            if tt and tt.__gonkSkinned and tt.NineSlice then tt.NineSlice:SetAlpha(0) end
        end)
    end
    SkinBar(self)
    ApplyFonts(self)
    C.OnRestyle(function() ApplyFonts(self) end)

    local TDP = _G.TooltipDataProcessor
    if TDP and TDP.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TDP.AddTooltipPostCall(TDP.AllTypes or "ALL", function(tt)
            if tt and tt.__gonkSkinned then Dress(tt) end
        end)
        TDP.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) OnUnit(self, tt) end)
    end

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("UI_SCALE_CHANGED")
    ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    local function Refresh()
        C_Timer.After(0, function()
            for _, n in ipairs(TIPS) do
                local tt = _G[n]
                if tt then tt.__gonkK = nil; LayoutFrame(self, tt) end
            end
            LayoutBar(self)
            ApplyFonts(self)
        end)
    end
    ev:SetScript("OnEvent", Refresh)
    C.OnRescale(Refresh)
end
