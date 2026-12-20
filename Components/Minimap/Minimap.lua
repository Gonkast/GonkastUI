local addonName, ns = ...

local M = ns:NewModule("Minimap")
M.label = "Minimap"
M.standDowns = { "MyCustomFrames", "SexyMap", "BasicMinimap" }
M.defaults = { profile = {} }

local C = ns.Canvas
local MASK = "Interface\\AddOns\\" .. addonName .. "\\Media\\Masks\\circle"
local MAP_BLEED = 8

local function MapBox()
    local e = C.Get("minimap-map")
    if not e then return end
    return { x = e.x - MAP_BLEED, y = e.y - MAP_BLEED, w = e.w + 2 * MAP_BLEED, h = e.h + 2 * MAP_BLEED }
end

local function HideForever(f)
    if not f or f.__gonkHidden then return end
    f.__gonkHidden = true
    f:Hide()
    f:HookScript("OnShow", function(self) self:Hide() end)
    f:SetAlpha(0)
    hooksecurefunc(f, "SetAlpha", function(self, a) if a ~= 0 then self:SetAlpha(0) end end)
end

local LANDING = { "ExpansionLandingPageMinimapButton", "GarrisonLandingPageMinimapButton" }

local landingFound = {}

local function HideOne(f)
    if f.__gonkGone then return end
    f.__gonkGone = true
    pcall(f.EnableMouse, f, false)
    HideForever(f)
end

local function HideLanding()
    for k, v in pairs(_G) do
        if type(k) == "string" and k:find("LandingPage", 1, true) and k:find("Button", 1, true)
            and type(v) == "table" and type(v.GetObjectType) == "function" and v.Hide then
            if not landingFound[k] then landingFound[k] = true end
            HideOne(v)
        end
    end
    for _, name in ipairs(LANDING) do
        local f = _G[name]
        if f then HideOne(f) end
    end
end

local function FitMap(self)
    local e = self.mapBox
    local w = Minimap:GetWidth()
    if not (e and w and w > 0) then return end
    if InCombatLockdown() then self.pendingFit = true return end
    self.pendingFit = false
    Minimap:SetScale(e.w / w)
    Minimap:ClearAllPoints()
    Minimap:SetPoint("CENTER", self.group, "TOPLEFT", (e.x + e.w / 2) * w / e.w, -(e.y + e.h / 2) * w / e.w)
end

local function UpdateZone(self)
    if not self.zone then return end
    local text = GetMinimapZoneText and GetMinimapZoneText() or GetZoneText() or ""
    self.zone:SetText(text)
    local size = (C.Get("minimap-zone") or {}).font or 12
    for s = size, size - 3, -1 do
        C.StyleText(self.zone, s)
        local ok, w = pcall(self.zone.GetUnboundedStringWidth, self.zone)
        if not (ok and ns.API.IsSafeNumber(w)) or w <= self.zone:GetWidth() then break end
    end
    C.Paint(self.zone, "title")
end

local function UpdateStats(self)
    if self.fps then self.fps:SetFormattedText("%d FPS", math.floor((GetFramerate() or 0) + 0.5)) end
    if self.ms then
        local _, _, home, world = GetNetStats()
        self.ms:SetFormattedText("%d MS", math.max(home or 0, world or 0))
    end
end

local TOOLTIP_GAP = 8

local function TooltipAnchorTop()
    local top
    for _, k in ipairs({ "minimap-ring", "micro-professions", "micro-spellbook", "micro-achievements",
        "micro-questlog", "micro-housing" }) do
        local e = C.Get(k)
        if e and (not top or e.y < top) then top = e.y end
    end
    return top
end

local function SetupTooltipAnchor(self)
    local ring, top = C.Get("minimap-ring"), TooltipAnchorTop()
    if not (ring and top) then return end
    local a = CreateFrame("Frame", nil, self.group)
    a:SetSize(1, 1)
    a:SetPoint("BOTTOMRIGHT", self.group, "TOPLEFT", ring.x + ring.w, -(top - TOOLTIP_GAP))
    self.tooltipAnchor = a
    hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tooltip, parent)
        if not M:IsEnabled() or not tooltip or tooltip:IsForbidden() then return end
        if parent and type(parent.IsForbidden) == "function" and parent:IsForbidden() then return end
        if parent and parent.owningMap then return end
        pcall(function()
            tooltip:SetOwner(parent or UIParent, "ANCHOR_NONE")
            tooltip:ClearAllPoints()
            tooltip:SetPoint("BOTTOMRIGHT", a, "BOTTOMRIGHT", 0, 0)
        end)
    end)
end

local EYE_BOX = { w = 42, h = 42 }

local function PlaceEye(self)
    local b = self.eye
    if not b or self.placingEye then return end
    if InCombatLockdown() and b:IsProtected() then self.pendingEye = true return end
    self.pendingEye = false
    self.placingEye = true
    pcall(function()
        if b:GetParent() ~= self.deco then b:SetParent(self.deco) end
        b:SetFrameLevel(self.deco:GetFrameLevel() + 10)
        local ring = C.Get("minimap-ring") or { x = 1644, y = 742 }
        local SetScale, Clear, SetPoint = b.SetScaleBase or b.SetScale, b.ClearAllPointsBase or b.ClearAllPoints, b.SetPointBase or b.SetPoint
        SetScale(b, 1)
        Clear(b)
        SetPoint(b, "TOPLEFT", self.deco, "TOPLEFT", ring.x + 165, -(ring.y + 21))
        b:SetSize(EYE_BOX.w, EYE_BOX.h)
    end)
    self.placingEye = false
end

local function SetupEye(self)
    local b = _G.QueueStatusButton
    if not b or self.eye then return end
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Bartender4") then return end
    self.eye = b
    if b.Eye then b.Eye:SetParent(ns.Hider) end
    if b.Highlight then b.Highlight:SetParent(ns.Hider) end
    local key = "skin/08_eye_icon"
    local tex = b:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("CENTER", b, "CENTER", 0, 0)
    tex:SetSize(EYE_BOX.w, EYE_BOX.h)
    C.ApplyTexture(tex, key)
    local glow = b:CreateTexture(nil, "OVERLAY")
    glow:SetAllPoints(tex)
    C.ApplyTexture(glow, key)
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0)
    b:HookScript("OnEnter", function() glow:SetAlpha(0.35) end)
    b:HookScript("OnLeave", function() glow:SetAlpha(0) end)
    hooksecurefunc(b, "SetParent", function() PlaceEye(self) end)
    hooksecurefunc(b, "SetPoint", function() PlaceEye(self) end)
    hooksecurefunc(b, "SetSize", function() PlaceEye(self) end)
    hooksecurefunc(b, "SetScale", function() PlaceEye(self) end)
    b:HookScript("OnShow", function() PlaceEye(self) end)
    PlaceEye(self)
    C.Shadow(b, tex, key)
end

local function SetupMail(self)
    if not HasNewMail or self.mail then return end
    local ring = C.Get("minimap-ring") or { x = 1644, y = 742, w = 228, h = 228 }
    local size = 36
    local b = CreateFrame("Frame", "GonkastUIMail", self.deco)
    C.Place(b, nil, self.deco, { x = ring.x + ring.w * 0.972 - size / 2, y = ring.y + ring.h / 2 - size / 2, w = size, h = size })
    b:SetFrameLevel(self.deco:GetFrameLevel() + 10)
    b:EnableMouse(true)
    local key = "skin/06_circular_medallion"
    local back = b:CreateTexture(nil, "ARTWORK")
    back:SetAllPoints(b)
    C.ApplyTexture(back, key)
    C.Shadow(b, back, key)
    local icon = b:CreateTexture(nil, "OVERLAY")
    icon:SetAtlas("ui-hud-minimap-mail-up")
    icon:SetSize(size * 0.56, size * 0.42)
    icon:SetPoint("CENTER", b, "CENTER", 0, 0)
    b:SetScript("OnEnter", function(f)
        GameTooltip:SetOwner(f, "ANCHOR_LEFT")
        local who = { GetLatestThreeSenders() }
        GameTooltip:SetText(#who > 0 and HAVE_MAIL_FROM or HAVE_MAIL or "You have mail", 1, 1, 1)
        for _, name in ipairs(who) do pcall(GameTooltip.AddLine, GameTooltip, name) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    local function Check() b:SetShown(HasNewMail() and true or false) end
    b:RegisterEvent("UPDATE_PENDING_MAIL")
    b:RegisterEvent("PLAYER_ENTERING_WORLD")
    b:SetScript("OnEvent", Check)
    Check()
    self.mail = b
end

M.OnEnable = function(self)
    if not Minimap then return end
    self.mapBox = MapBox()
    if not self.mapBox then return end
    local g = C.Group("MinimapGroup", "BOTTOMRIGHT")
    self.group = g
    if not self.tooltipAnchor then SetupTooltipAnchor(self) end

    local bg = g:CreateTexture(nil, "BACKGROUND")
    C.Place(bg, nil, g, self.mapBox)
    bg:SetTexture(MASK)
    bg:SetVertexColor(0, 0, 0, 0.85)

    Minimap:SetParent(g)
    Minimap:SetMaskTexture(MASK)
    Minimap:SetFrameStrata("LOW")
    Minimap:SetFrameLevel(g:GetFrameLevel() + 2)
    FitMap(self)
    Minimap:HookScript("OnSizeChanged", function() FitMap(self) end)
    _G.GetMinimapShape = function() return "ROUND" end

    local deco = CreateFrame("Frame", nil, g)
    deco:SetAllPoints(g)
    deco:SetFrameStrata("LOW")
    deco:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    deco.canvasX, deco.canvasY = 0, 0
    self.deco = deco
    local ring = C.Get("minimap-ring")
    local hole = self.mapBox
    if ring then
        local d = math.floor(ring.w * C.Art("ringHole") * 2 + 0.5)
        local cx, cy = ring.x + ring.w / 2, ring.y + ring.h / 2
        hole = { x = cx - d / 2, y = cy - d / 2, w = d, h = d }
    end
    local cast = deco:CreateTexture(nil, "BACKGROUND", nil, 1)
    if ring and ring.tex and C.InnerShadowOn() and C.ApplyTexture(cast, ring.tex .. "_innershadow") then
        C.Place(cast, nil, deco, ring)
        cast:SetAlpha(C.ShadowAlpha())
    elseif ring and ring.tex and C.ApplyTexture(cast, ring.tex .. "_cast") then
        C.Place(cast, nil, deco, ring)
    else
        C.ApplyTexture(cast, "fx/round_lip_shadow")
        C.Place(cast, nil, deco, hole)
        cast:SetAlpha(0.8)
    end
    C.Image(deco, "minimap-ring", "ARTWORK")
    self.medallion = C.Image(deco, "minimap-medallion", "OVERLAY")
    C.Image(deco, "info-frame", "ARTWORK")
    self.zone = C.Text(deco, "minimap-zone")
    self.fps = C.Text(deco, "info-fps")
    self.ms = C.Text(deco, "info-ms")

    for _, f in ipairs({ MinimapCluster, _G.MinimapBackdrop, _G.MinimapBorder, _G.MinimapBorderTop,
                         Minimap.ZoomIn, Minimap.ZoomOut, _G.MinimapZoomIn, _G.MinimapZoomOut,
                         _G.MinimapZoneTextButton, _G.GameTimeFrame, _G.TimeManagerClockButton,
                         _G.AddonCompartmentFrame }) do
        HideForever(f)
    end
    for _, k in ipairs({ "ZoomIn", "ZoomOut" }) do
        local b = Minimap[k] or _G["Minimap" .. k]
        if b then b:SetParent(ns.Hider) end
    end
    Minimap:EnableMouseWheel(true)
    if not Minimap:GetScript("OnMouseWheel") then
        Minimap:SetScript("OnMouseWheel", function(map, d)
            local z = map:GetZoom() + (d > 0 and 1 or -1)
            map:SetZoom(math.max(0, math.min(map:GetZoomLevels() - 1, z)))
        end)
    end

    UpdateZone(self)
    UpdateStats(self)
    SetupEye(self)
    SetupMail(self)
    C.OnRestyle(function() UpdateZone(self) end)
    C_Timer.NewTicker(1, function() UpdateStats(self) end)

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
                         "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ADDON_LOADED" }) do
        ev:RegisterEvent(e)
    end
    HideLanding()
    ev:SetScript("OnEvent", function(_, event)
        if event == "ADDON_LOADED" then HideLanding() return end
        if event == "PLAYER_REGEN_ENABLED" then
            if self.pendingFit then FitMap(self) end
            if self.pendingEye then PlaceEye(self) end
        else
            UpdateZone(self)
            if event == "PLAYER_ENTERING_WORLD" then
                FitMap(self) PlaceEye(self) HideLanding()
                C_Timer.After(2, HideLanding)
            end
        end
    end)
end
