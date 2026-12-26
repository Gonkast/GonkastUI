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

local TEXT_X, TEXT_Y = 15, 14
local function Geometry()
    local f, n, l1, fill = C.Get("tooltip-frame"), C.Get("tooltip-name"), C.Get("tooltip-line-1"), C.Get("tooltip-health-fill")
    if not (f and n and l1) then return end
    return { frame = f, header = n.font or 14, text = l1.font or 12, textX = TEXT_X, textY = TEXT_Y, bar = fill and fill.fillTex }
end

local PAD = 10

local function Scale(tt)
    local r = C.Root()
    local a, b = r:GetEffectiveScale(), tt:GetEffectiveScale()
    if not (a and b and b > 0) then return 1 end
    return a / b * C.PieceSize("tooltip")
end

local EDGE, INSET = 18, 5
local BAR_H, BAR_Y, BAR_ROOM = 3, 2, 4
local SHADOW_EDGE, SHADOW_OUT = 32, 18


local function BuildFrame(self, tt)
    local shadow = CreateFrame("Frame", nil, tt, "BackdropTemplate")
    local bd = CreateFrame("Frame", nil, tt)
    C.Plate(bd, "tooltip_thin", EDGE, INSET)
    bd.stone:SetVertexColor(0.62, 0.62, 0.62)
    tt.__gonkShadow, tt.__gonkBackdrop = shadow, bd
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
    C.SizePlate(bd, k)
    local so = SHADOW_OUT * k
    shadow:ClearAllPoints()
    shadow:SetPoint("TOPLEFT", bd, "TOPLEFT", -so, so)
    shadow:SetPoint("BOTTOMRIGHT", bd, "BOTTOMRIGHT", so, -so)
    shadow:SetBackdrop({ edgeFile = C.WINDOW_SHADOW, edgeSize = SHADOW_EDGE * k })
    shadow:SetBackdropBorderColor(1, 1, 1, C.ShadowAlpha())
    for _, piece in ipairs({ shadow:GetRegions() }) do
        if piece.SetDrawLayer then piece:SetDrawLayer("BACKGROUND", -8) end
    end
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

local function Skin(self, tt)
    if not tt or tt.__gonkSkinned then return end
    tt.__gonkSkinned = true
    BuildFrame(self, tt)
    tt:HookScript("OnShow", function(s)
        if s.NineSlice then s.NineSlice:SetAlpha(0) end
        LayoutFrame(self, s)
        PaintLines(s)
    end)
    hooksecurefunc(tt, "Show", PaintLines)
    if tt:IsShown() then LayoutFrame(self, tt); PaintLines(tt) end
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
            if fo.SetSpacing and f[2] == "text" then pcall(fo.SetSpacing, fo, k) end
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
    local sb, tt = self.bar, GameTooltip
    if not sb then return end
    local k = Scale(tt)
    sb:ClearAllPoints()
    sb:SetPoint("BOTTOMLEFT", tt, "BOTTOMLEFT", PAD, BAR_Y * k)
    sb:SetPoint("BOTTOMRIGHT", tt, "BOTTOMRIGHT", -PAD, BAR_Y * k)
    sb:SetHeight(math.max(2, BAR_H * k))
    local bd, out = tt.__gonkBackdrop, tt.__gonkOut
    if bd and out then bd:SetPoint("BOTTOMRIGHT", tt, "BOTTOMRIGHT", out.x, -(out.y + (sb:IsShown() and BAR_ROOM * k or 0))) end
end

local function SkinBar(self)
    local sb = _G.GameTooltipStatusBar
    if not (sb and self.geo.bar) then return end
    self.bar = sb
    local path = C.Texture(self.geo.bar)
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
    sb:HookScript("OnHide", function() LayoutBar(self) end)
    GameTooltip:HookScript("OnShow", function() LayoutBar(self) end)
    LayoutBar(self)
end

local function Plain(text) return (text:gsub("%p", "%%%0")) end
local function Condense(tt, unit)
    local okN, n = pcall(tt.NumLines, tt)
    if not (okN and API.IsSafeNumber(n)) then return end
    local okC, class = pcall(UnitClass, unit)
    class = okC and API.IsSafeString(class) and class or nil
    local drop = { [FACTION_ALLIANCE or "Alliance"] = true, [FACTION_HORDE or "Horde"] = true, [PVP or "PvP"] = true }
    local info
    for i = 2, n do
        local fs = _G["GameTooltipTextLeft" .. i]
        local ok, text = pcall(fs.GetText, fs)
        if ok and API.IsSafeString(text) then
            if not info and text:find("^" .. Plain(LEVEL or "Level") .. " ") then
                info = fs
                text = text:gsub("^" .. Plain(LEVEL or "Level") .. " ", ""):gsub(" ?%(" .. Plain(PLAYER or "Player") .. "%)", "")
                fs:SetText(text)
            elseif drop[text] then
                fs:SetText(nil)
            elseif info and class and text == class and API.SafeBool(UnitIsPlayer, unit) then
                local line = info:GetText()
                if not line:find(Plain(class)) then info:SetText(line .. " " .. class) end
                fs:SetText(nil)
            end
        end
    end
end

local function OnUnit(self, tt)
    if tt ~= GameTooltip or not self.bar then return end
    LayoutBar(self)
    local ok, _, unit = pcall(tt.GetUnit, tt)
    local safe = ok and API.IsSafeString(unit)
    if safe then Condense(tt, unit) end
    local c = safe and ReactionColor(self, unit) or nil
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

local TALKS = { "DUIQuestFrame", "DUIBookFrame" }
local ROOM_W, ROOM_H, TALK_GAP = 340, 170, 16

local function Edges(f)
    local l, b, w, h = f:GetRect()
    local k = f:GetEffectiveScale()
    if API.IsSafeNumber(l) and API.IsSafeNumber(b) and API.IsSafeNumber(w) and API.IsSafeNumber(h) and API.IsSafeNumber(k) then
        return l * k, b * k, (l + w) * k, (b + h) * k
    end
end

local function BesideTalk(home, k)
    for _, name in ipairs(TALKS) do
        local f = _G[name]
        if f and f:IsShown() then
            local l, b, r, t = Edges(f)
            local _, low, right = Edges(home)
            if l and right and right > l and right - ROOM_W * k < r and low < t and low + ROOM_H * k > b then
                local wide = UIParent:GetWidth() * UIParent:GetEffectiveScale()
                local x = l - TALK_GAP * k
                if x < ROOM_W * k then x = r + (TALK_GAP + ROOM_W) * k end
                if x > wide then return end
                return x, math.max(b, TALK_GAP * k)
            end
        end
    end
end

local function AboveText(x, y, k)
    local talk = ns:GetModule("Dialogue", true)
    local f = talk and talk.npc
    if not (f and f.box and f:IsShown()) then return end
    local l, b, r, t = Edges(f.box)
    if not l or x <= l or x - ROOM_W * k >= r or y >= t or y + ROOM_H * k <= b then return end
    local up = t + TALK_GAP * k
    if up + ROOM_H * k > UIParent:GetHeight() * UIParent:GetEffectiveScale() then return end
    return up
end

local function Spot(self)
    local home = ColumnBusy() and self.aside or self.anchor
    local k = C.Root():GetEffectiveScale()
    local x, y = BesideTalk(home, k)
    local hx, hy
    if not x then
        local _, low, right = Edges(home)
        hx, hy = right, low
    end
    local up = (x or hx) and AboveText(x or hx, y or hy, k)
    if not (x or up) then return home end
    local s = self.beside:GetEffectiveScale()
    x, y = (x or hx) / s, (up or y) / s
    if self.besideX ~= x or self.besideY ~= y then
        self.besideX, self.besideY = x, y
        self.beside:ClearAllPoints()
        self.beside:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", x, y)
    end
    return self.beside
end

local function WatchTalk(self)
    for _, name in ipairs(TALKS) do
        local f = _G[name]
        if f then
            f:HookScript("OnShow", function()
                if self:IsEnabled() and GameTooltip:IsShown() and GameTooltip:GetOwner() == UIParent then GameTooltip:Hide() end
            end)
        end
    end
end

local function Anchor(self, tt)
    if tt ~= GameTooltip or not self.anchor then return end
    LayoutFrame(self, tt)
    local out = tt.__gonkOut or { x = 0, y = 0 }
    self.spot = Spot(self)
    tt:ClearAllPoints()
    tt:SetPoint("BOTTOMRIGHT", self.spot, "BOTTOMRIGHT", -out.x, out.y)
end

local FOLLOW = 0.1
local function WatchText(self)
    local talk = ns:GetModule("Dialogue", true)
    local f = talk and talk.npc
    if not f or self.watching then return end
    self.watching = true
    local wait = 0
    f:HookScript("OnUpdate", function(_, dt)
        wait = wait + dt
        if wait < FOLLOW then return end
        wait = 0
        if not (self:IsEnabled() and self.spot and GameTooltip:IsShown()) then return end
        local _, _, at = pcall(GameTooltip.GetPoint, GameTooltip, 1)
        if at == self.spot and Spot(self) ~= at then Anchor(self, GameTooltip) end
    end)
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
    C.Seat(g, "tooltip")
    self.anchor = C.Frame(g, "tooltip-frame")
    self.aside = CreateFrame("Frame", nil, g)
    self.aside:SetSize(1, 1)
    self.aside:SetPoint("BOTTOMRIGHT", g, "TOPLEFT", ASIDE_X, -ASIDE_Y)

    self.beside = CreateFrame("Frame", nil, UIParent)
    self.beside:SetSize(1, 1)
    WatchTalk(self)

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
    local size = C.PieceSize("tooltip")
    C.OnPieceSize("tooltip", function(k)
        if k == size then return end
        size = k
        ApplyFonts(self)
    end)

    local TDP = _G.TooltipDataProcessor
    if TDP and TDP.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TDP.AddTooltipPostCall(TDP.AllTypes or "ALL", function(tt)
            if tt and tt.__gonkSkinned then PaintLines(tt) end
        end)
        TDP.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) OnUnit(self, tt) end)
    end

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("UI_SCALE_CHANGED")
    ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    local function Refresh()
        C_Timer.After(0, function()
            WatchText(self)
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
