local addonName, ns = ...

if ns.Private.IsForever or type(_G.C_HouseEditor) ~= "table" or type(_G.C_Housing) ~= "table" then return end

local M = ns:NewModule("Housing")
M.label = "House layout"
M.standDowns = {}
M.defaults = { profile = {} }

local C = ns.Canvas
local API = ns.API

local MEDAL = "skin/06_circular_medallion"
local BLIZZARD = "Blizzard_HousingControls"
local SIZE, BIG = 40, 52
local RADIUS, BIG_OUT = 141, 5
local FIRST, STEP = 100, 24.5
local GLYPH = 0.46
local LIVE = { 1, 0.86, 0.5 }
local OFF = 0.45
local GLOW, GLOW_ON = 0.35, 0.18
local NAME_FONT, NAME_LEAST, LEVEL_FONT = 15, 11, 11
local NAME_UP, LEVEL_DOWN, TEXT_W = 4, 21, 216
local FADE, STAGGER, POP = 0.2, 0.045, 0.24

local BUTTONS = {
    { key = "InspectorButton", art = "micro/groupfinder", name = "Inspect the decor" },
    { key = "BlueprintsButton", art = "micro/guild", name = "Blueprints", global = "HOUSING_CONTROLS_BLUEPRINT_TOOLTIP" },
    { key = "HouseEditorButton", art = "micro/housing", name = "Decorate", big = true },
    { key = "SettingsButton", art = "micro/settings", name = "House settings" },
    { key = "ExitButton", art = "micro/leave", name = "Leave the house", off = "Only from inside the house" },
}

local EVENTS = { "HOUSE_PLOT_ENTERED", "HOUSE_PLOT_EXITED", "HOUSE_EDITOR_AVAILABILITY_CHANGED", "HOUSE_EDITOR_MODE_CHANGED",
    "CURRENT_HOUSE_INFO_RECIEVED", "CURRENT_HOUSE_INFO_UPDATED", "HOUSE_INFO_UPDATED", "HOUSE_LEVEL_FAVOR_UPDATED",
    "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ADDON_LOADED" }

local function Ask(space, name, ...)
    local t = _G[space]
    local fn = type(t) == "table" and t[name]
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok then return value end
end

local function Words(v)
    return API.IsSafeString(v) and v ~= "" and v or nil
end

local function AtHome()
    local kinds = Enum and Enum.HouseEditorPlayerType
    local kind = Ask("C_HouseEditor", "GetHouseEditorPlayerType")
    return kinds ~= nil and API.IsSafeNumber(kind) and kind == kinds.Owner
end

local function Editing()
    local on = Ask("C_HouseEditor", "IsHouseEditorActive")
    return API.IsSafeBool(on) and on
end

local function Active(t)
    if type(t.IsActive) ~= "function" then return false end
    local ok, on = pcall(t.IsActive, t)
    return ok and on and true or false
end

local function Usable(t)
    local ok, on = pcall(t.IsEnabled, t)
    return not ok or (on and true or false)
end

local function PaintButton(b)
    local t = b.target
    local on, live = Usable(t), Active(t)
    local c = (live or b.info.big) and LIVE or ns:GetModule("MicroMenu").Tint()
    b.icon:SetDesaturated(not on)
    b.icon:SetVertexColor(c[1], c[2], c[3])
    b.icon:SetAlpha(on and 1 or OFF)
    b.glow:SetAlpha(b.over and on and GLOW or live and GLOW_ON or 0)
end

local function Line(b)
    local t, info = b.target, b.info
    if info.big then
        local live, key = Active(t), Words(t.bindingKey)
        local with, plain = Words(live and t.exitTooltipKeybind or t.enterTooltipKeybind), Words(live and t.exitTooltip or t.enterTooltip)
        if key and with then
            local ok, text = pcall(string.format, with, key)
            if ok then return text end
        end
        return plain or info.name
    end
    return Words(t.enabledTooltip) or Words(info.global and _G[info.global]) or info.name
end

local function OnEnter(b)
    b.over = true
    PaintButton(b)
    GameTooltip:SetOwner(b, "ANCHOR_LEFT")
    GameTooltip:SetText(Line(b), 1, 1, 1)
    if not Usable(b.target) then
        local why = Words(b.target.disabledTooltip) or b.info.off
        if why then GameTooltip:AddLine(why, 1, 0.3, 0.3, true) end
    end
    GameTooltip:Show()
end

local function OnLeave(b)
    b.over = nil
    PaintButton(b)
    GameTooltip_Hide()
end

local function NewButton(self, i, info, cx, cy)
    local size = info.big and BIG or SIZE
    local a, r = math.rad(FIRST + (i - 1) * STEP), RADIUS + (info.big and BIG_OUT or 0)
    local b = CreateFrame("Button", addonName .. "House" .. info.key, self.group, "SecureActionButtonTemplate")
    b:SetSize(size, size)
    b:SetPoint("CENTER", self.group, "TOPLEFT", cx + r * math.cos(a), -(cy - r * math.sin(a)))
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "click")
    b:SetAttribute("clickbutton", self.bar.OwnerControlFrame[info.key])
    b.info, b.target = info, self.bar.OwnerControlFrame[info.key]
    local face = CreateFrame("Frame", nil, b)
    face:SetAllPoints(b)
    local back = face:CreateTexture(nil, "ARTWORK")
    back:SetAllPoints(face)
    C.ApplyTexture(back, MEDAL)
    C.Shadow(face, back, MEDAL)
    local glow = face:CreateTexture(nil, "OVERLAY", nil, 0)
    glow:SetAllPoints(face)
    C.ApplyTexture(glow, MEDAL)
    glow:SetBlendMode("ADD")
    local front = CreateFrame("Frame", nil, face)
    front:SetAllPoints(face)
    local icon = front:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size * GLYPH, size * GLYPH)
    icon:SetPoint("CENTER", front, "CENTER", 0, 0)
    C.ApplyTexture(icon, info.art)
    C.Shadow(front, icon, info.art)
    b.face, b.glow, b.icon = face, glow, icon
    b:SetScript("OnEnter", OnEnter)
    b:SetScript("OnLeave", OnLeave)
    b:SetScript("PostClick", GameTooltip_Hide)
    if type(b.target.UpdateState) == "function" then
        hooksecurefunc(b.target, "UpdateState", function() PaintButton(b) end)
    end
    return b
end

local function NewText(self, font, role, cx, y)
    local fs = self.words:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, font)
    C.Paint(fs, role)
    fs:SetWordWrap(false)
    fs:SetJustifyH("CENTER")
    fs:SetPoint("TOP", self.words, "TOPLEFT", cx, -(y + font * 0.1))
    fs:SetWidth(TEXT_W)
    return fs
end

local function PlayIn(self)
    self.time = 0
    for i, b in ipairs(self.buttons) do
        b.face:SetAlpha(0)
        C.Pop(b.face, 0.7, POP, (i - 1) * STAGGER)
    end
    self.words:SetAlpha(0)
    self.play:Show()
end

local function Step(self, elapsed)
    self.time = self.time + elapsed
    local n = #self.buttons
    for i, b in ipairs(self.buttons) do
        b.face:SetAlpha(math.max(0, math.min(1, (self.time - (i - 1) * STAGGER) / FADE)))
    end
    self.words:SetAlpha(math.max(0, math.min(1, (self.time - n * STAGGER) / FADE)))
    if self.time >= n * STAGGER + FADE then self.play:Hide() end
end

local function Build(self)
    if self.group then return true end
    local map, ring, zone = ns:GetModule("Minimap", true), C.Get("minimap-ring"), C.Get("minimap-zone")
    local bar = _G.HousingControlsFrame
    local owner = bar and bar.OwnerControlFrame
    if not (map and map:IsEnabled() and map.deco and ring and zone and owner) then return false end
    for _, info in ipairs(BUTTONS) do
        if not owner[info.key] then return false end
    end
    self.bar, self.map = bar, map
    self.group = C.Group("HousingGroup", "BOTTOMRIGHT", "MEDIUM")
    C.Seat(self.group, "minimap")
    self.group:Hide()
    local cx, cy = ring.x + ring.w / 2, ring.y + ring.h / 2
    self.words = CreateFrame("Frame", nil, self.group)
    self.words:SetAllPoints(self.group)
    self.name = NewText(self, NAME_FONT, "title", cx, zone.y - NAME_UP)
    self.level = NewText(self, LEVEL_FONT, "text", cx, zone.y - NAME_UP + LEVEL_DOWN)
    self.buttons = {}
    for i, info in ipairs(BUTTONS) do self.buttons[i] = NewButton(self, i, info, cx, cy) end
    self.play = CreateFrame("Frame", nil, self.group)
    self.play:Hide()
    self.play:SetScript("OnUpdate", function(_, elapsed) Step(self, elapsed) end)
    C.OnRestyle(function() self:Describe() end)
    return true
end

M.Describe = function(self)
    if not (self.name and self.inside) then return end
    local info = Ask("C_Housing", "GetCurrentHouseInfo")
    if type(info) ~= "table" then info = {} end
    local owner, whose = Words(info.ownerName), Words(_G.HOUSING_DASHBOARD_OWNERS_HOUSE)
    local text = Words(info.houseName) or (owner and whose and whose:format(owner)) or Words(info.neighborhoodName)
        or (GetMinimapZoneText and GetMinimapZoneText()) or ""
    self.name:SetText(text)
    for size = NAME_FONT, NAME_LEAST, -1 do
        C.StyleText(self.name, size)
        local ok, w = pcall(self.name.GetUnboundedStringWidth, self.name)
        if not (ok and API.IsSafeNumber(w)) or w <= TEXT_W then break end
    end
    C.Paint(self.name, "title")
    local guid = Words(info.houseGUID)
    if guid ~= self.guid then
        self.guid, self.houseLevel = guid, nil
        if guid then Ask("C_Housing", "GetCurrentHouseLevelFavor", guid) end
    end
    self.level:SetText(self.houseLevel and ("House level %d"):format(self.houseLevel) or "")
end

local function Cover(self)
    if not self.bar then return end
    local on = self.inside and not Editing() or false
    if on == (self.covered or false) then return end
    self.covered = on
    self.bar:SetAlpha(on and 0 or 1)
    for _, b in ipairs(self.buttons) do pcall(b.target.EnableMouse, b.target, not on) end
end

local function Swap(self, on)
    self.inside = on
    local micro, fader, map = ns:GetModule("MicroMenu", true), ns:GetModule("Fader", true), self.map
    self.group:SetShown(on)
    if micro and micro.holder then micro.holder:SetShown(not on) end
    for _, k in ipairs({ "zone", "fps", "ms" }) do
        if map[k] then map[k]:SetShown(not on) end
    end
    map:ShowClock()
    if fader and fader.SetHouse then fader:SetHouse(on) end
    if on then
        self:Describe()
        for _, b in ipairs(self.buttons) do PaintButton(b) end
        PlayIn(self)
    end
end

M.Check = function(self)
    local on = AtHome()
    if on ~= (self.inside or false) then
        if InCombatLockdown() then
            self.pending = true
        elseif not on or Build(self) then
            self.pending = nil
            Swap(self, on)
        end
    end
    Cover(self)
end

local function Soon(self)
    if self.soon then return end
    self.soon = true
    C_Timer.After(0.1, function()
        self.soon = nil
        self:Check()
        self:Describe()
    end)
end

M.OnEnable = function(self)
    local ev = CreateFrame("Frame")
    for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event, arg)
        if event == "ADDON_LOADED" then
            if arg == BLIZZARD then Soon(self) end
            return
        end
        if event == "PLAYER_REGEN_ENABLED" and not self.pending then return end
        if event == "HOUSE_LEVEL_FAVOR_UPDATED" then
            if type(arg) == "table" and self.guid and Words(arg.houseGUID) == self.guid and API.IsSafeNumber(arg.houseLevel) then
                self.houseLevel = arg.houseLevel
                self:Describe()
            end
            return
        end
        self:Check()
        Soon(self)
    end)
end
