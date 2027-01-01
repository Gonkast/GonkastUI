local _, ns = ...

local M = ns:NewModule("Scenes")
M.label = "Fishing and camp scenes (Improved Forever)"
M.defaults = { profile = {} }

local CHECK = 0.1
local ABOVE, BELOW = 0.22, 0.45
local HEADROOM, LEAST = 20, 0.6
local GUIDE_Y = -14
local BAND = 0.55

local function Theirs()
    local all = _G.ImprovedForever
    local f = type(all) == "table" and all.Fishing
    if type(f) == "table" and type(f.ViewActive) == "function" then return f, all end
end

M.Fishing = function()
    if not M:IsEnabled() then return false end
    local f = Theirs()
    return f and f.ViewActive() and true or false
end

M.Camping = function()
    local stage = M:IsEnabled() and _G.ImprovedForeverCampScene
    return stage and stage:IsShown() and not InCombatLockdown() or false
end

M.Filming = function() return M.Fishing() or M.Camping() end

M.Framing = M.Fishing

local function Ours()
    local cam = ns:GetModule("Camera", true)
    return cam and cam:Running() or false
end

local function Forget(all)
    local db = all and all.charDB
    if type(db) ~= "table" then return end
    if Ours() then
        db.fishCamSaved, db.campCamSaved = nil, nil
    elseif db.campCamSaved then
        db.campCamSaved.zoom = nil
    end
end

local function OurChat()
    local m, f = ns:GetModule("Chat", true), _G.GonkGlassFrame
    return m and m:IsEnabled() and f and f:IsShown() or false
end

local function Offered()
    local entry = ns:GetModule("Entry", true)
    return entry and entry:IsEnabled() or false
end

local function KeepChat(f)
    local Settings = f.Settings
    local seen = setmetatable({}, {
        __index = function(_, k)
            if k == "camera" and M:IsEnabled() then return false end
            if k == "chat" and OurChat() then return false end
            local v = Settings()[k]
            if k == "guide" and v and not f.InMode() and Offered() and not (f.CameraEditing and f.CameraEditing()) then return false end
            return v
        end,
        __newindex = function(_, k, v) Settings()[k] = v end,
    })
    f.Settings = function()
        Settings()
        return seen
    end
end

local function Fit(rack)
    local under, bottom, map = rack.under, rack.bottom, _G.Minimap
    if not (under and bottom) or under - bottom < 1 then return end
    local screen, wide = UIParent:GetHeight(), UIParent:GetWidth()
    local top, floor = under, bottom
    rack.gonkLoose = true
    local x, y = nil, nil
    if map then x, y = map:GetCenter() end
    if x and y then
        local k = map:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local h = map:GetHeight() * k
        x, y = x * k, y * k
        if x > wide / 2 and y > screen / 2 then
            top = math.min(under, y - h * (0.5 + BELOW))
            rack.gonkLoose = false
        elseif x > wide / 2 then
            top, floor = screen - HEADROOM, math.max(bottom, y + h * (0.5 + ABOVE))
        end
    end
    local tall = under - bottom
    local s = math.max(LEAST, math.min(1, (top - floor) / tall))
    rack.gonkBusy = true
    rack:SetScale(s)
    rack:ClearAllPoints()
    rack:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24 / s, (top - screen) / s)
    rack:SetHeight(tall)
    rack.gonkBusy = nil
end

local function Rope()
    local rack = _G.ImprovedForeverFishingLoot
    if not rack then return end
    local GetTop = rack.GetTop
    rack.GetTop = function(self)
        if self.gonkLoose then return nil end
        return GetTop(self)
    end
    hooksecurefunc(rack, "SetPoint", function(self)
        if not self.gonkBusy then Fit(self) end
    end)
    Fit(rack)
    return rack
end

local function Guide(f)
    local guide = _G.ImprovedForeverFishingGuide
    if not guide then return end
    local band, fish, text
    for _, r in ipairs({ guide:GetRegions() }) do
        local kind, layer = r:GetObjectType(), r:GetDrawLayer()
        if kind == "FontString" then text = text or r
        elseif kind == "Texture" and layer == "BACKGROUND" then band = band or r
        elseif kind == "Texture" and layer == "ARTWORK" then fish = fish or r end
    end
    if fish and text then
        fish:Hide()
        text:ClearAllPoints()
        text:SetPoint("CENTER")
    end
    local busy
    local function Center(self)
        if busy then return end
        local ok, s = pcall(f.Settings)
        local moved = ok and type(s) == "table" and ((s.guideX or 0) ~= 0 or (s.guideY or 0) ~= 0)
        if band then band:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, moved and BAND or 0), CreateColor(0, 0, 0, BAND)) end
        if moved then return end
        busy = true
        self:ClearAllPoints()
        self:SetPoint("TOP", UIParent, "TOP", 0, GUIDE_Y)
        busy = nil
    end
    hooksecurefunc(guide, "SetPoint", Center)
    if f.PlaceGuide then pcall(f.PlaceGuide) end
end

local function WindowOpen()
    for f in pairs(ns.EscFrames) do
        if f:IsVisible() then return true end
    end
    return false
end

local function Editing()
    local e = ns:GetModule("EditMode", true)
    return e and e.active and true or false
end

local function Lured()
    local list = C_Item and C_Item.GetWeaponEnchantInfo
    if list then
        local ok, all = pcall(list, 0)
        for _, e in ipairs(ok and type(all) == "table" and all or {}) do
            if not ns.API.IsSecret(e.hasEnchant) and e.hasEnchant then return true end
        end
    end
    local ok, has = pcall(GetWeaponEnchantInfo or function() end)
    return ok and not ns.API.IsSecret(has) and has and true or false
end

local function OneLure(f)
    local Lure, binds = f.Lure, _G.ImprovedForeverFishingBinds
    local set = binds and binds:GetScript("OnEvent")
    if not (Lure and set) then return end
    f.Lure = function(...)
        if not Lured() then return Lure(...) end
    end
    local was
    M.CheckLure = function()
        local now = Lured()
        if now == was or InCombatLockdown() then return end
        was = now
        set(binds, "BAG_UPDATE_DELAYED")
    end
end

local function Join(f, all)
    local open, edit = all.Focus and all.Focus.OursOpen, f.EditMode
    M.theirOpen = open
    if open then all.Focus.OursOpen = function(...) return WindowOpen() or open(...) end end
    if edit then f.EditMode = function(...) return Editing() or edit(...) end end
    KeepChat(f)
    OneLure(f)
    Guide(f)
    return Rope()
end

M.OnEnable = function(self)
    local f, all = Theirs()
    if self.ready or not (f or _G.ImprovedForeverCampScene) then return end
    self.ready = true
    local rack = f and Join(f, all)
    Forget(all)
    M.DressFirst()
    M.CalmCamp(all or _G.ImprovedForever)
    local g = ns.db.global
    g.sceneCamera, g.campView, g.cameraTrace, g.water = nil, nil, nil, nil
    local wait, was = 0, false
    local clock = CreateFrame("Frame")
    clock:SetScript("OnUpdate", function(_, el)
        wait = wait + el
        if wait < CHECK then return end
        wait = 0
        if M.CheckLure then M.CheckLure() end
        local now = M.Filming()
        if now ~= was then
            local cam = ns:GetModule("Camera", true)
            if cam then cam:SetFilming(now) end
        end
        was = now
        if now then Forget(all or _G.ImprovedForever) end
        if rack and rack:IsShown() then Fit(rack) end
        M.DressUp()
    end)
end
