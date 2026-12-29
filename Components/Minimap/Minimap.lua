local addonName, ns = ...

local M = ns:NewModule("Minimap")
M.label = "Minimap"
M.standDowns = { "MyCustomFrames", "SexyMap", "BasicMinimap" }
M.defaults = { profile = { clock = true } }

local C = ns.Canvas
local MASK = "Interface\\AddOns\\" .. addonName .. "\\Media\\Masks\\circle"
local MAP_BLEED = 8
local ABOVE_ROUTE = 9000
local NOTE_GAP, NOTE_TRIES = 3, 30
local CLOCK_FONT, CLOCK_GAP = 12, 3
local ZONE_GAP, ZONE_FIT = 4, { 1, 0.95, 0.9, 0.85, 0.8, 0.75 }

local function MapBox()
    local e = C.Get("minimap-map")
    if not e then return end
    return { x = e.x - MAP_BLEED, y = e.y - MAP_BLEED, w = e.w + 2 * MAP_BLEED, h = e.h + 2 * MAP_BLEED }
end

local function Raw(f, method)
    local mt = getmetatable(f)
    local index = mt and mt.__index
    return type(index) == "table" and index[method] or f[method]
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

local landingSearched

local function HideOne(f)
    if f.__gonkGone then return end
    f.__gonkGone = true
    pcall(f.EnableMouse, f, false)
    HideForever(f)
end

local function FindLanding()
    for k, v in pairs(_G) do
        if type(k) == "string" and k:find("LandingPage", 1, true) and k:find("Button", 1, true)
            and type(v) == "table" and type(v.GetObjectType) == "function" and v.Hide then
            HideOne(v)
        end
    end
end

local function HideLanding(addon)
    for _, name in ipairs(LANDING) do
        local f = _G[name]
        if f then HideOne(f) end
    end
    if type(addon) == "string" and (addon:find("Landing", 1, true) or addon:find("Garrison", 1, true)) then FindLanding() end
end

local function FitMap(self)
    if self.Hosted and self.Hosted() then return end
    local e = self.mapBox
    local w = Minimap:GetWidth()
    if not (e and w and w > 0) then return end
    if InCombatLockdown() then self.pendingFit = true return end
    self.pendingFit = false
    Minimap:SetScale(e.w / w)
    Minimap:ClearAllPoints()
    Minimap:SetPoint("CENTER", self.group, "TOPLEFT", (e.x + e.w / 2) * w / e.w, -(e.y + e.h / 2) * w / e.w)
end

local function WidthOf(fs)
    local ok, w = pcall(fs.GetUnboundedStringWidth, fs)
    return ok and ns.API.IsSafeNumber(w) and w or nil
end

local function FitZone(self)
    local fs, e = self.zone, C.Get("minimap-zone")
    if not (fs and e) then return end
    local left, right = C.Get("info-fps"), C.Get("info-ms")
    local room = e.w
    if left and right and self.sides then
        room = math.min(room, right.x + right.w - left.x - 2 * (self.sides + ZONE_GAP))
    end
    fs:ClearAllPoints()
    fs:SetPoint("TOP", self.deco, "TOPLEFT", e.x + e.w / 2 - (self.deco.canvasX or 0), -(e.y - (self.deco.canvasY or 0) + (e.font or 12) * 0.1))
    fs:SetWidth(room)
    for _, k in ipairs(ZONE_FIT) do
        C.TextScale(fs, k)
        local w = WidthOf(fs)
        if not w or w <= room then break end
    end
end

local function UpdateZone(self)
    if not self.zone then return end
    self.zone:SetText(GetMinimapZoneText and GetMinimapZoneText() or GetZoneText() or "")
    FitZone(self)
    C.Paint(self.zone, "title")
end

local function UpdateClock(self)
    if not (self.clock and self.clock:IsShown()) then return end
    local ok, text = false, nil
    if GameTime_GetTime then ok, text = pcall(GameTime_GetTime, true) end
    self.clock:SetText(ok and text or date("%H:%M"))
end

local function StyleClock(self)
    C.StyleText(self.clock, CLOCK_FONT)
    C.Paint(self.clock, "sub")
end

local function ClockTip(b)
    GameTooltip:SetOwner(b, "ANCHOR_LEFT")
    local mine = GetCVarBool("timeMgrUseLocalTime")
    for _, t in ipairs({ { _G.TIMEMANAGER_TOOLTIP_LOCALTIME or "Local time:", GameTime_GetLocalTime, mine },
                         { _G.TIMEMANAGER_TOOLTIP_REALMTIME or "Realm time:", GameTime_GetGameTime, not mine } }) do
        local v = t[3] and 1 or 0.6
        GameTooltip:AddDoubleLine(t[1], (t[2](true)), v, v * 0.82, 0, v, v, v)
    end
    GameTooltip:AddLine(mine and "Click to show realm time" or "Click to show local time", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function ClockButton(self)
    if not (_G.GameTime_GetLocalTime and _G.GameTime_GetGameTime) then return end
    local b = CreateFrame("Button", nil, self.deco)
    b:SetPoint("TOPLEFT", self.clock, "TOPLEFT", -8, 2)
    b:SetPoint("BOTTOMRIGHT", self.clock, "BOTTOMRIGHT", 8, -4)
    b:SetScript("OnEnter", function() C.Paint(self.clock, "title") ClockTip(b) end)
    b:SetScript("OnLeave", function() C.Paint(self.clock, "sub") GameTooltip:Hide() end)
    b:SetScript("OnClick", function()
        SetCVar("timeMgrUseLocalTime", GetCVarBool("timeMgrUseLocalTime") and "0" or "1")
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
        UpdateClock(self)
        ClockTip(b)
    end)
    self.clockButton = b
end

local function UpdateStats(self)
    if self.fps then self.fps:SetFormattedText("%d FPS", math.floor((GetFramerate() or 0) + 0.5)) end
    if self.ms then
        local _, _, home, world = GetNetStats()
        self.ms:SetFormattedText("%d MS", math.max(home or 0, world or 0))
    end
    local wide = math.max(self.fps and WidthOf(self.fps) or 0, self.ms and WidthOf(self.ms) or 0)
    if wide > (self.sides or 0) then
        self.sides = wide
        if self.zone then FitZone(self) end
    end
end

local function OnMap(f)
    if f:IsForbidden() or f:GetName() or f:GetNumPoints() ~= 1 or not f:IsMovable() then return false end
    local point, rel, to = f:GetPoint(1)
    return rel == Minimap and (point == "TOP" and to == "BOTTOM" or point == "BOTTOM" and to == "TOP")
end

local function Seated(self, f)
    local _, rel = f:GetPoint(1)
    return rel ~= nil and (rel == self.zone or rel == self.clock)
end

local function SeatNote(self, f)
    if self.seating or not (OnMap(f) or Seated(self, f)) then return end
    self.seating = true
    f:ClearAllPoints()
    f:SetPoint("TOP", self.clock and self.clock:IsShown() and self.clock or self.zone, "BOTTOM", 0, -NOTE_GAP)
    self.seating = false
end

M.ShowClock = function(self)
    if not self.clock then return end
    self.clock:SetShown(self.db.profile.clock ~= false and self.zone:IsShown())
    if self.clockButton then self.clockButton:SetShown(self.clock:IsShown()) end
    UpdateClock(self)
    if self.note then SeatNote(self, self.note) end
end

local function FindNote(self)
    if self.note or not (_G.PathlabAPI and self.zone) then return end
    self.noteTries = (self.noteTries or 0) + 1
    if self.noteTries > NOTE_TRIES then return end
    for _, f in ipairs({ UIParent:GetChildren() }) do
        local ok, found = pcall(OnMap, f)
        if ok and found then
            self.note = f
            hooksecurefunc(f, "SetPoint", function() SeatNote(self, f) end)
            SeatNote(self, f)
            return
        end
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
    local site = C.Site("tooltip")
    if site then
        a:SetPoint("BOTTOMRIGHT", C.Root(), "BOTTOMRIGHT", site[2] - 1920, 1080 - site[3])
    else
        a:SetPoint("BOTTOMRIGHT", self.group, "TOPLEFT", ring.x + ring.w, -(top - TOOLTIP_GAP))
    end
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

local EYE_BOX = { w = 50, h = 50 }

local BADGE_LEVEL = 30
local function OverWheel(b)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(BADGE_LEVEL)
end

local function PlaceEye(self)
    local b = self.eye
    if not b or self.placingEye then return end
    if InCombatLockdown() and b:IsProtected() then self.pendingEye = true return end
    self.pendingEye = false
    self.placingEye = true
    pcall(function()
        if b:GetParent() ~= self.deco then Raw(b, "SetParent")(b, self.deco) end
        OverWheel(b)
        local ring = C.Get("minimap-ring") or { x = 1644, y = 742 }
        local SetScale, Clear, SetPoint = b.SetScaleBase or Raw(b, "SetScale"), b.ClearAllPointsBase or Raw(b, "ClearAllPoints"), b.SetPointBase or Raw(b, "SetPoint")
        SetScale(b, 1)
        Clear(b)
        SetPoint(b, "TOPLEFT", self.deco, "TOPLEFT", ring.x + 186 - EYE_BOX.w / 2, -(ring.y + 42 - EYE_BOX.h / 2))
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
    self:EyeArt(b, EYE_BOX.w)
    self:EyeRing(b, EYE_BOX.w)
    hooksecurefunc(b, "SetParent", function() PlaceEye(self) end)
    hooksecurefunc(b, "SetPoint", function() PlaceEye(self) end)
    hooksecurefunc(b, "SetSize", function() PlaceEye(self) end)
    hooksecurefunc(b, "SetScale", function() PlaceEye(self) end)
    b:HookScript("OnShow", function() PlaceEye(self) end)
    PlaceEye(self)
end

local function SetupMail(self)
    if not HasNewMail or self.mail then return end
    local ring = C.Get("minimap-ring") or { x = 1644, y = 742, w = 228, h = 228 }
    local size = 42
    local b = CreateFrame("Frame", "GonkastUIMail", self.deco)
    C.Place(b, nil, self.deco, { x = ring.x + ring.w * 0.972 - size / 2, y = ring.y + ring.h / 2 - size / 2, w = size, h = size })
    OverWheel(b)
    b:EnableMouse(true)
    local back = b:CreateTexture(nil, "ARTWORK")
    back:SetAllPoints(b)
    back:SetTexture(ns.Icons.mail)
    C.IconShadow(b, back)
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

local DRAWER = { angle = 38, size = 29, slot = 25, step = 34, row = 32, padX = 10.5, padY = 9.5, dx = 20, dy = 18, icon = 0.62 }
local NOT_ADDON = { "^MiniMap", "^Minimap", "^GameTime", "^TimeManager", "^QueueStatus", "^LFG", "LandingPage",
    "^Garrison", "^Expansion", "^GonkastUI", "^AddonCompartment", "^LibDBIcon", "^QuestieFrame%d", "[Pp]in" }
local QUESTION = ns.Icons.unknown

local function Noop() end

local function Plain(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s", ""):lower())
end

local function Tip(owner, text)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetText(text or "", 1, 1, 1)
    GameTooltip:Show()
end

local function IsAddonButton(f)
    if type(f) ~= "table" or type(f.GetObjectType) ~= "function" or f:GetObjectType() ~= "Button" then return false end
    local name = f:GetName()
    if type(name) ~= "string" or f:IsProtected() then return false end
    for _, p in ipairs(NOT_ADDON) do
        if name:find(p) then return false end
    end
    if not (f:GetScript("OnClick") or f:GetScript("OnMouseUp") or f:GetScript("OnMouseDown")) then return false end
    local w, h = f:GetSize()
    return ns.API.IsSafeNumber(w) and ns.API.IsSafeNumber(h) and w >= 16 and w <= 48 and h >= 16 and h <= 48
end

local function SetIcon(tex, icon, coords)
    tex:SetTexCoord(0, 1, 0, 1)
    if type(icon) == "string" and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(icon) then
        tex:SetAtlas(icon)
        return
    end
    tex:SetTexture(icon or QUESTION)
    if type(coords) == "table" and coords[4] then tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) end
end

local function Medallion(f, skin)
    local key = "skin/06_circular_medallion"
    local back = f:CreateTexture(nil, "ARTWORK")
    back:SetAllPoints(f)
    C.ApplyTexture(back, key, skin)
    C.Shadow(f, back, key, nil, skin)
    return back, key
end

local function NewSlot(d, sortKey, visible)
    local slot = CreateFrame("Frame", nil, d.panel)
    slot:SetSize(DRAWER.slot, DRAWER.slot)
    slot:SetFrameLevel(d.panel:GetFrameLevel() + 2)
    Medallion(slot)
    slot.sortKey, slot.visible = sortKey, visible
    d.list[#d.list + 1] = slot
    table.sort(d.list, function(x, y) return x.sortKey < y.sortKey end)
    return slot
end

local function DrawerLayout(self)
    local d = self.drawer
    local shown = {}
    for _, slot in ipairs(d.list) do
        local on = slot.visible() and true or false
        slot:SetShown(on)
        if on then
            shown[#shown + 1] = slot
            if slot.icon and slot.entry then SetIcon(slot.icon, slot.entry.icon()) end
        end
    end
    local n = #shown
    d.count = n
    d.button:Hide()
    if n == 0 then d.panel:Hide() return end
    local cols = n <= 8 and math.min(n, 4) or math.ceil(n / 2)
    local rows = math.ceil(n / cols)
    d.panel:SetSize(2 * DRAWER.padX + (cols - 1) * DRAWER.step + DRAWER.slot, 2 * DRAWER.padY + (rows - 1) * DRAWER.row + DRAWER.slot)
    for i, slot in ipairs(shown) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        slot:ClearAllPoints()
        slot:SetPoint("TOPLEFT", d.panel, "TOPLEFT", DRAWER.padX + col * DRAWER.step, -(DRAWER.padY + row * DRAWER.row))
    end
end

local function AddEntry(self, key, e)
    local d = self.drawer
    if d.keys[key] then return end
    d.keys[key] = true
    local slot = NewSlot(d, Plain(e.text), e.shown or function() return true end)
    local b = CreateFrame("Button", nil, slot)
    local s = DRAWER.slot * DRAWER.icon
    b:SetSize(s, s)
    b:SetPoint("CENTER", slot, "CENTER", 0, 0)
    b:SetFrameLevel(slot:GetFrameLevel() + 2)
    b:RegisterForClicks("AnyUp")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(b)
    local m = b:CreateMaskTexture()
    m:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(b)
    icon:AddMaskTexture(m)
    local glow = slot:CreateTexture(nil, "OVERLAY")
    glow:SetAllPoints(slot)
    C.ApplyTexture(glow, "skin/06_circular_medallion")
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0)
    b:SetScript("OnClick", function(f, mouse)
        GameTooltip_Hide()
        d.panel:Hide()
        e.click(f, mouse)
    end)
    b:SetScript("OnEnter", function(f) glow:SetAlpha(0.35) e.enter(f) end)
    b:SetScript("OnLeave", function(f) glow:SetAlpha(0) e.leave(f) end)
    slot.icon, slot.entry, slot.button = icon, e, b
    SetIcon(icon, e.icon())
end

local function FromLDB(name, button)
    local o = button.dataObject
    if type(o) ~= "table" then return end
    local text = o.label or name
    return {
        text = text,
        icon = function() return o.icon, o.iconCoords end,
        click = function(f, mouse) if o.OnClick then o.OnClick(f, mouse) end end,
        enter = function(f)
            if o.OnTooltipShow then
                GameTooltip:SetOwner(f, "ANCHOR_LEFT")
                o.OnTooltipShow(GameTooltip)
                GameTooltip:Show()
            elseif o.OnEnter then
                o.OnEnter(f)
            else
                Tip(f, text)
            end
        end,
        leave = function(f)
            if o.OnLeave then o.OnLeave(f) end
            GameTooltip_Hide()
        end,
        shown = function() return not (button.db and button.db.hide) end,
    }
end

local function FromCompartment(info)
    return {
        text = info.text,
        icon = function() return info.icon end,
        click = function(_, mouse) if info.func then info.func(nil, { buttonName = mouse }, nil) end end,
        enter = function(f)
            if info.funcOnEnter then info.funcOnEnter(f) else Tip(f, info.text) end
        end,
        leave = function(f)
            if info.funcOnLeave then info.funcOnLeave(f) end
            GameTooltip_Hide()
        end,
    }
end

local function Adopt(self, b)
    local d = self.drawer
    if d.keys[b] or not IsAddonButton(b) then return end
    d.keys[b] = true
    local slot = NewSlot(d, Plain(b:GetName()), function() return b:IsShown() end)
    local w = b:GetWidth()
    Raw(b, "SetParent")(b, slot)
    Raw(b, "ClearAllPoints")(b)
    Raw(b, "SetPoint")(b, "CENTER", slot, "CENTER", 0, 0)
    b.SetPoint, b.ClearAllPoints, b.SetParent, b.SetAllPoints = Noop, Noop, Noop, Noop
    b:SetFrameStrata(d.panel:GetFrameStrata())
    b:SetFrameLevel(slot:GetFrameLevel() + 2)
    if ns.API.IsSafeNumber(w) and w > 0 then b:SetScale(DRAWER.slot * 0.8 / w) end
    b:SetScript("OnDragStart", nil)
    b:SetScript("OnDragStop", nil)
    b:RegisterForDrag()
    b:HookScript("OnShow", function() DrawerLayout(self) end)
    b:HookScript("OnHide", function() DrawerLayout(self) end)
end

local function HideLDB(b)
    if b.__gonkHidden then return end
    b.__gonkHidden = true
    b:SetParent(ns.Hider)
end

local function CollectButtons(self)
    local d = self.drawer
    if not d then return end
    local lib = _G.LibStub and _G.LibStub("LibDBIcon-1.0", true)
    local taken = {}
    if lib then
        for name, b in pairs(lib.objects or {}) do
            local e = FromLDB(name, b)
            if e then
                AddEntry(self, b, e)
                HideLDB(b)
                taken[Plain(name)] = true
                if b.compartmentData then d.keys[b.compartmentData] = true end
            end
        end
        if not d.libHooked and lib.RegisterCallback then
            d.libHooked = true
            lib.RegisterCallback(d, "LibDBIcon_IconCreated", function() CollectButtons(self) end)
        end
    end
    local cf = _G.AddonCompartmentFrame
    if cf and type(cf.registeredAddons) == "table" then
        for _, info in ipairs(cf.registeredAddons) do
            if type(info) == "table" and type(info.text) == "string" and not taken[Plain(info.text)] then
                AddEntry(self, info, FromCompartment(info))
            end
        end
        if not d.cfHooked and type(cf.RegisterAddon) == "function" then
            d.cfHooked = true
            hooksecurefunc(cf, "RegisterAddon", function() CollectButtons(self) end)
        end
    end
    for _, f in ipairs({ Minimap:GetChildren() }) do Adopt(self, f) end
    if _G.OpenMapMinimapAddonTray then
        for _, f in ipairs({ _G.OpenMapMinimapAddonTray:GetChildren() }) do Adopt(self, f) end
    end
    DrawerLayout(self)
end

local function SetupDrawer(self)
    if self.drawer then return end
    local ring = C.Get("minimap-ring") or { x = 1644, y = 742, w = 228, h = 228 }
    local a = math.rad(DRAWER.angle)
    local cx = ring.x + ring.w / 2 + math.cos(a) * ring.w / 2
    local cy = ring.y + ring.h / 2 + math.sin(a) * ring.h / 2
    local s = DRAWER.size
    local t = CreateFrame("Button", "GonkastUIAddonsButton", self.deco)
    C.Place(t, nil, self.deco, { x = cx - s / 2, y = cy - s / 2, w = s, h = s })
    t:SetFrameLevel(self.deco:GetFrameLevel() + 10)
    local back, key = Medallion(t, "walnut")
    local glow = t:CreateTexture(nil, "OVERLAY", nil, 1)
    glow:SetAllPoints(back)
    C.ApplyTexture(glow, key, "walnut")
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0)
    local c = C.Color("title") or { 0.91, 0.67, 0.31 }
    for i = 0, 3 do
        local q = t:CreateTexture(nil, "OVERLAY", nil, 2)
        q:SetColorTexture(c[1], c[2], c[3], 1)
        q:SetSize(s * 0.15, s * 0.15)
        q:SetPoint("CENTER", t, "CENTER", (i % 2 == 0 and -1 or 1) * s * 0.1, (i < 2 and 1 or -1) * s * 0.1)
    end
    local p = CreateFrame("Frame", "GonkastUIAddonDrawer", self.deco)
    p:SetFrameStrata("HIGH")
    p:SetPoint("TOPRIGHT", self.deco, "TOPLEFT", cx + DRAWER.dx, -(cy + DRAWER.dy))
    C.Plate(p, "tooltip_thin", 18, 5)
    C.SizePlate(p, 1)
    p.stone:SetVertexColor(0.62, 0.62, 0.62)
    p:EnableMouse(true)
    p:Hide()
    ns.EscClose(p)
    t:SetScript("OnClick", function() p:SetShown(not p:IsShown()) end)
    t:SetScript("OnEnter", function(f)
        glow:SetAlpha(0.35)
        GameTooltip:SetOwner(f, "ANCHOR_LEFT")
        GameTooltip:SetText("AddOns", 1, 1, 1)
        GameTooltip:AddLine("Click to show the addon buttons.", nil, nil, nil, true)
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function()
        glow:SetAlpha(0)
        GameTooltip_Hide()
    end)
    t:Hide()
    self.drawer = { button = t, panel = p, keys = {}, list = {} }
    CollectButtons(self)
end

M.Raw, M.HideForever, M.Medallion = Raw, HideForever, Medallion
M.AddEntry, M.CollectButtons = AddEntry, CollectButtons

M.Claim = function(self)
    if InCombatLockdown() and Minimap:IsProtected() then self.pendingClaim = true return end
    self.pendingClaim = false
    Minimap:SetParent(self.group)
    Minimap:SetMaskTexture(MASK)
    Minimap:SetFrameStrata("LOW")
    Minimap:SetFrameLevel(self.group:GetFrameLevel() + 2)
    FitMap(self)
end

local COAT = { key = "minimap", layout = "UI-HUD-Minimap-Frame", size = 1.18, art = 253 }
local FROST = { key = "GonkastUIMinimap", layout = "GonkastUI", edge = 98, rim = 105 }

local early = CreateFrame("Frame")
early:RegisterEvent("ADDON_LOADED")
early:SetScript("OnEvent", function(f, _, name)
    if name ~= "Skycoat" then return end
    f:UnregisterEvent("ADDON_LOADED")
    local sky = _G.SkycoatWeatherProfiles
    if type(sky) ~= "table" or type(sky.RegisterProfile) ~= "function" then return end
    hooksecurefunc(sky, "RegisterProfile", function(key, layout, art)
        if key == COAT.key and layout == COAT.layout then COAT.sheet = art end
    end)
end)

local function Shrink(layer, k)
    local c, small = COAT.art / 2, {}
    for key, v in pairs(layer) do small[key] = v end
    small.x, small.y = c + (layer.x - c) * k, (layer.y + c) * k - c
    small.width, small.height = layer.width * k, layer.height * k
    return small
end

local function SplitCoat()
    local art = COAT.sheet
    if not (type(art) == "table" and type(art.layers) == "table" and art.width == COAT.art) then return end
    local rim, glass = {}, {}
    for _, layer in ipairs(art.layers) do
        if layer.class == "ice" then glass[#glass + 1] = Shrink(layer, FROST.edge / FROST.rim)
        else rim[#rim + 1] = layer end
    end
    for _, layer in ipairs(art.immersive or {}) do glass[#glass + 1] = layer end
    if #glass == 0 then return end
    return { width = COAT.art, height = COAT.art, layers = rim, snowCoverSalt = art.snowCoverSalt },
        { width = COAT.art, height = COAT.art, layers = glass }
end

local function CoatOn()
    local set = _G.SkycoatDB
    return not (type(set) == "table" and set[COAT.key] == false)
end

local function CoatFrame(self, ring, size, level)
    local f = CreateFrame("Frame", nil, self.deco)
    C.Place(f, nil, self.deco, { x = ring.x + (ring.w - size) / 2, y = ring.y + (ring.h - size) / 2, w = size, h = size })
    f:SetFrameLevel(level)
    return f
end

local function SetupCoat(self, ring, hole)
    local sky = _G.SkycoatWeatherProfiles
    if not (ring and type(sky) == "table" and sky.RegisterTarget and sky.Invalidate) then return end
    local level = self.deco:GetFrameLevel()
    local f, layout = CoatFrame(self, ring, math.floor(ring.w * COAT.size + 0.5), level), COAT.layout
    local ok, rim, glass = pcall(SplitCoat)
    if ok and rim and sky.RegisterProfile and pcall(sky.RegisterProfile, COAT.key, FROST.layout, rim)
        and pcall(sky.RegisterProfile, FROST.key, FROST.layout, glass) then
        local g = CoatFrame(self, ring, hole.w * COAT.art / (2 * FROST.edge), level - 2)
        if pcall(sky.RegisterTarget, FROST.key, function()
            if CoatOn() then return FROST.layout, g, g, g:GetWidth(), g:GetHeight() end
        end) then
            layout, self.frost = FROST.layout, g
        end
    end
    if pcall(sky.RegisterTarget, COAT.key, function() return layout, f, f, f:GetWidth(), f:GetHeight() end) then
        self.coat = f
    end
end

local function WakeCoat(self)
    if not self.coat then return end
    local seen, on = self.coat:IsVisible() and self.coat:GetEffectiveAlpha() > 0.01, CoatOn()
    local sky = _G.SkycoatWeatherProfiles
    if seen and not self.coatSeen then pcall(sky.Invalidate, COAT.key) end
    if self.frost and (seen and not self.coatSeen or on ~= self.coatOn) then pcall(sky.Invalidate, FROST.key) end
    self.coatSeen, self.coatOn = seen, on
end

M.OnEnable = function(self)
    if not Minimap then return end
    self.mapBox = MapBox()
    if not self.mapBox then return end
    local g = C.Group("MinimapGroup", "BOTTOMRIGHT")
    C.Seat(g, "minimap")
    self.group = g
    if not self.tooltipAnchor then SetupTooltipAnchor(self) end

    local bg = g:CreateTexture(nil, "BACKGROUND")
    C.Place(bg, nil, g, self.mapBox)
    bg:SetTexture(MASK)
    bg:SetVertexColor(0, 0, 0, 0.85)
    self.bg = bg

    if self.SetupOpenMap then self.SetupOpenMap() end
    if not (self.Hosted and self.Hosted()) then self.Claim(self) end
    local hot = CreateFrame("Frame", "GonkastUIMinimapHot", g)
    C.Place(hot, nil, g, self.mapBox)
    Minimap:HookScript("OnSizeChanged", function() FitMap(self) end)
    _G.GetMinimapShape = function() return "ROUND" end

    local deco = CreateFrame("Frame", nil, g)
    deco:SetAllPoints(g)
    deco:SetFrameStrata("LOW")
    deco:SetFrameLevel(_G.PathlabAPI and ABOVE_ROUTE or g:GetFrameLevel() + 7)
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
    self.clock = self.zone and deco:CreateFontString(nil, "OVERLAY")
    if self.clock then
        self.clock:SetPoint("TOP", self.zone, "BOTTOM", 0, -CLOCK_GAP)
        StyleClock(self)
        ClockButton(self)
    end
    self.fps = C.Text(deco, "info-fps")
    self.ms = C.Text(deco, "info-ms")
    if self.fps then
        self.fps:SetText("888 FPS")
        self.sides = WidthOf(self.fps)
    end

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
    self:ShowClock()
    SetupEye(self)
    SetupMail(self)
    SetupDrawer(self)
    SetupCoat(self, ring, hole)
    if self.OpenMapReady then self.OpenMapReady() end
    C.OnRestyle(function()
        self.sides = nil
        UpdateStats(self)
        UpdateZone(self)
        if self.clock then StyleClock(self) end
    end)
    C_Timer.NewTicker(1, function() UpdateStats(self) UpdateClock(self) FindNote(self) WakeCoat(self) end)

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
                         "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ADDON_LOADED" }) do
        ev:RegisterEvent(e)
    end
    HideLanding()
    ev:SetScript("OnEvent", function(_, event, addon)
        if event == "ADDON_LOADED" then HideLanding(addon) CollectButtons(self) return end
        if event == "PLAYER_REGEN_ENABLED" then
            if self.pendingClaim then self.Claim(self) end
            if self.pendingFit then FitMap(self) end
            if self.HostAfterCombat then self.HostAfterCombat() end
            if self.pendingEye then PlaceEye(self) end
        else
            UpdateZone(self)
            if event == "PLAYER_ENTERING_WORLD" then
                FitMap(self) PlaceEye(self) HideLanding() CollectButtons(self)
                C_Timer.After(2, function()
                    HideLanding()
                    if not landingSearched then
                        landingSearched = true
                        FindLanding()
                    end
                    CollectButtons(self)
                end)
            end
        end
    end)
end

M.ToggleDrawer = function(self)
    local d = self.drawer
    if not (d and (d.count or 0) > 0) then return false end
    local badge = _G.GonkastUIXPButton
    if badge and not d.panel:IsShown() then
        d.panel:ClearAllPoints()
        local at = C.Like() and "TOP" or "BOTTOM"
        d.panel:SetPoint(at .. "RIGHT", badge, at .. "LEFT", -6, 0)
    end
    d.panel:SetShown(not d.panel:IsShown())
    return true
end

M.HasDrawer = function(self)
    return self.drawer and (self.drawer.count or 0) > 0 or false
end
