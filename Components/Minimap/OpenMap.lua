local _, ns = ...

local C = ns.Canvas
local M = ns:GetModule("Minimap")

local STRATA = "BACKGROUND"
local BUTTON = { angle = 218, size = 30 }
local SKIN_LEVELS = { 9490, 9500 }
local EVERY = 0.5

local host

local function Slash(text)
    local run = _G.SlashCmdList and _G.SlashCmdList.OPENMAPMINIMAP
    if run then run(text) end
end

local function Saved()
    return type(_G.OpenMapMinimapDB) == "table" and _G.OpenMapMinimapDB or {}
end

M.Hosted = function()
    return host ~= nil and host:IsShown() and true or false
end

local function Pin()
    local e, area = M.mapBox, host.ScrollContainer
    if not (M.group and e and area) then return end
    if InCombatLockdown() then M.pendingHost = true return end
    M.pendingHost = false
    local w = area:GetWidth()
    if not (ns.API.IsSafeNumber(w) and w > 0) then return end
    local _, _, _, _, top = area:GetPoint(1)
    local k = e.w / w
    M.Raw(host, "SetScale")(host, k)
    M.Raw(host, "ClearAllPoints")(host)
    M.Raw(host, "SetPoint")(host, "TOPLEFT", M.group, "TOPLEFT", e.x / k, -e.y / k - (top or 0))
end

local function Quiet(f)
    f:SetAlpha(0)
    f:EnableMouse(false)
end

local function IsChrome(f)
    if f == host.omBackdrop or f:GetObjectType() == "Button" then return true end
    local level = f:GetFrameLevel()
    if level >= SKIN_LEVELS[1] and level <= SKIN_LEVELS[2] then return true end
    if level < host:GetFrameLevel() then return true end
    local w, h = f:GetSize()
    return math.floor(w + 0.5) == 116 and math.floor(h + 0.5) == 18
end

local function Sweep()
    for _, r in ipairs({ host:GetRegions() }) do r:SetAlpha(0) end
    for _, f in ipairs({ host:GetChildren() }) do
        if f ~= host.ScrollContainer and not f:IsProtected() then
            if IsChrome(f) then
                Quiet(f)
            elseif not f:IsShown() and not f:GetScript("OnMouseWheel") then
                f:SetFrameStrata("MEDIUM")
            end
        end
    end
    local tray = _G.OpenMapMinimapAddonTray
    if tray and not tray.__gonkHidden then
        tray.__gonkHidden = true
        tray:HookScript("OnShow", function(f) f:Hide() end)
        tray:Hide()
    end
    local cluster = _G.MinimapCluster or {}
    for _, f in pairs({ cluster.Tracking, cluster.DielFrame, cluster.IndicatorFrame, cluster.InstanceDifficulty,
                        _G.MiniMapTracking, _G.MiniMapMailFrame, _G.MiniMapInstanceDifficulty }) do
        M.HideForever(f)
    end
end

local function Away()
    if not M.Hosted() then return false end
    local db = Saved()
    if db.follow == false then return true end
    return db.liveTracking ~= false and Minimap:GetParent() == M.group
end

M.MapAway = Away

local function MakeHome()
    local ring = C.Get("minimap-ring")
    if M.homeButton or not ring then return end
    local a, s = math.rad(BUTTON.angle), BUTTON.size
    local b = CreateFrame("Button", "GonkastUIMapHome", M.deco)
    C.Place(b, nil, M.deco, { x = ring.x + ring.w / 2 + math.cos(a) * ring.w / 2 - s / 2,
        y = ring.y + ring.h / 2 + math.sin(a) * ring.h / 2 - s / 2, w = s, h = s })
    b:SetFrameLevel(M.deco:GetFrameLevel() + 10)
    local back = M.Medallion(b)
    local arrow = b:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture(C.CoinFile("arrow") or "Interface\\Minimap\\MinimapArrow")
    arrow:SetSize(s * 0.8, s * 0.8)
    arrow:SetPoint("CENTER", b, "CENTER", 0, 0)
    local glow = b:CreateTexture(nil, "OVERLAY")
    glow:SetAllPoints(back)
    C.ApplyTexture(glow, "skin/06_circular_medallion")
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0)
    b:SetScript("OnClick", function()
        Slash("home")
        b:Hide()
    end)
    b:SetScript("OnEnter", function(f)
        glow:SetAlpha(0.35)
        GameTooltip:SetOwner(f, "ANCHOR_LEFT")
        GameTooltip:SetText("Back to your character", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        glow:SetAlpha(0)
        GameTooltip_Hide()
    end)
    b:Hide()
    M.homeButton = b
end

local function Host()
    M.bg:Hide()
    if InCombatLockdown() then M.pendingHost = true return end
    if host:GetParent() ~= M.group then host:SetParent(M.group) end
    host:SetClampedToScreen(false)
    host:SetFrameStrata(STRATA)
    if Minimap:GetParent() ~= M.group then Minimap:SetFrameStrata(STRATA) end
    Pin()
end

local function Release()
    C_Timer.After(0, function()
        if M.Hosted() then return end
        M.bg:Show()
        if M.homeButton then M.homeButton:Hide() end
        M.Claim(M)
    end)
end

local function Ready()
    local profile = M.db.profile
    if Saved().shape ~= "circle" then Slash("shape circle") end
    if not profile.openMapSized then
        profile.openMapSized = true
        Slash("size " .. math.floor(M.mapBox.w + 0.5))
    end
    Host()
    Sweep()
    MakeHome()
    M.AddEntry(M, "OpenMapMinimap", {
        text = "OpenMap Minimap",
        icon = function() return "Interface\\AddOns\\OpenMap\\Media\\Textures\\OpenMapIcon" end,
        click = function(_, mouse)
            local tools = _G.OpenMapMinimapMenuButton
            if mouse == "RightButton" and tools then tools:Click() else Slash("") end
        end,
        enter = function(f)
            GameTooltip:SetOwner(f, "ANCHOR_LEFT")
            GameTooltip:SetText("OpenMap Minimap", 1, 1, 1)
            GameTooltip:AddLine("Click: settings", 0.6, 0.6, 0.6)
            GameTooltip:AddLine("Right click: map tools", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end,
        leave = GameTooltip_Hide,
    })
    M.CollectButtons(M)
    C_Timer.NewTicker(EVERY, function()
        if M.homeButton then M.homeButton:SetShown(Away()) end
    end)
end

M.SetupOpenMap = function()
    local api = _G.OpenMapMinimapStyleAPI
    host = _G.OpenMapMinimapFrame
    if not (host and host.ScrollContainer and api and api.OnReady) then host = nil return end
    hooksecurefunc(host, "SetPoint", Pin)
    hooksecurefunc(host, "SetScale", Pin)
    host:HookScript("OnSizeChanged", Pin)
    host:HookScript("OnShow", Host)
    host:HookScript("OnHide", Release)
    if host:IsShown() then Host() end
end

M.OpenMapReady = function()
    if host then _G.OpenMapMinimapStyleAPI.OnReady(Ready) end
end

M.HostAfterCombat = function()
    if host and M.pendingHost and M.Hosted() then Host() end
end
