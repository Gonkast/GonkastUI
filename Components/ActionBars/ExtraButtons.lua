local _, ns = ...

local C = ns.Canvas
local Kit = ns.ActionBarKit

local EXTRA_FRAME = "skin/04_square_frame"
local EXTRA_BOX = { x = 1235, y = 932, w = 76, h = 76 }

local function noop() end

local function SkinExtraButton(b)
    if not b or b.__gonkSkinned then return end
    b.__gonkSkinned = true
    local nt = b.NormalTexture or (b.GetNormalTexture and b:GetNormalTexture())
    if nt then nt:SetAlpha(0) end
    if b.style then b.style:SetAlpha(0) end
    local icon = b.Icon or b.icon
    if icon then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    local _, _, _, _, _, t = C.Texture(EXTRA_FRAME)
    local r = t and t.rect or { x = 0.18, y = 0.18, w = 0.63, h = 0.64 }
    local w, h = b:GetWidth(), b:GetHeight()
    local over = CreateFrame("Frame", nil, b)
    over:SetAllPoints(b)
    over:SetFrameLevel(b:GetFrameLevel() + 3)
    local f = over:CreateTexture(nil, "ARTWORK")
    C.ApplyTexture(f, EXTRA_FRAME)
    f:SetSize(w / r.w, h / r.h)
    f:SetPoint("TOPLEFT", b, "TOPLEFT", -r.x / r.w * w, r.y / r.h * h)
    C.Shadow(b, f, EXTRA_FRAME)
    C.InnerShadow(over, f, EXTRA_FRAME, "ARTWORK", -1)
    for _, k in ipairs({ "HotKey", "Count" }) do
        local fs = b[k]
        if fs and fs.SetParent then fs:SetParent(over) fs:SetDrawLayer("OVERLAY", 7) end
    end
end

local function StyleZone()
    local z = _G.ZoneAbilityFrame
    if not z then return end
    if z.Style then z.Style:SetAlpha(0) end
    if z.SpellButtonContainer and z.SpellButtonContainer.EnumerateActive then
        for b in z.SpellButtonContainer:EnumerateActive() do SkinExtraButton(b) end
    end
end

local function StyleExtra()
    local f = _G.ExtraActionBarFrame
    SkinExtraButton((f and f.button) or _G.ExtraActionButton1)
end

Kit.PlaceExtra = function(self)
    local c = _G.ExtraAbilityContainer
    if not (c and self.extraAnchor) then return end
    if InCombatLockdown() then self.pendingExtra = true return end
    self.pendingExtra = false
    c:SetToplevel(false)
    c:SetClampedToScreen(false)
    c:SetParent(self.extraAnchor)
    self.extraClear(c)
    self.extraSet(c, "CENTER", self.extraAnchor, "CENTER", 0, 0)
end

Kit.SetupExtra = function(self)
    local c = _G.ExtraAbilityContainer
    if not c or self.extraAnchor then return end
    local eg = C.Group("ExtraAbilityGroup", "BOTTOM", "MEDIUM")
    local a = CreateFrame("Frame", nil, eg)
    local box = EXTRA_BOX
    if C.BarMode() == "stacked" then box = { x = 1272, y = EXTRA_BOX.y, w = EXTRA_BOX.w, h = EXTRA_BOX.h } end
    if Kit.comb then box = { x = 1300, y = EXTRA_BOX.y + 22, w = EXTRA_BOX.w, h = EXTRA_BOX.h } end
    C.Place(a, nil, eg, box)
    self.extraAnchor = a
    self.extraClear = c.ClearAllPointsBase or c.ClearAllPoints
    self.extraSet = c.SetPointBase or c.SetPoint
    if c.isManagedFrame then ns.Blizzard.Purge(c, "isManagedFrame") end
    c:SetScript("OnShow", nil)
    c:SetScript("OnHide", nil)
    local showing = c.layoutParent and c.layoutParent.showingFrames
    if showing and showing[c] then showing[c] = nil end
    if c.SetPointBase and c.ClearAllPointsBase then
        c.SetPoint = noop
        c.ClearAllPoints = noop
    end
    if c.snappedToFrame and c.snappedToFrame.RemoveSnappedFrame then
        c.snappedToFrame:RemoveSnappedFrame(c)
        ns.Blizzard.Purge(c, "snappedToFrame")
    end
    if c.Selection then
        c.Selection:SetAlpha(0)
        c.Selection:EnableMouse(false)
    end
    if c.HighlightSystem then
        hooksecurefunc(c, "HighlightSystem", function()
            if EditModeMagnetismManager then EditModeMagnetismManager:UnregisterFrame(c) end
        end)
    end
    local z = _G.ZoneAbilityFrame
    if z and z.UpdateDisplayedZoneAbilities then hooksecurefunc(z, "UpdateDisplayedZoneAbilities", StyleZone) end
    if _G.ExtraActionBar_Update then hooksecurefunc("ExtraActionBar_Update", StyleExtra) end
    StyleZone()
    StyleExtra()
    Kit.PlaceExtra(self)
end

local DISMOUNT_BOX = { x = 590, y = 934, w = 52, h = 52 }

local function DismountInfo()
    if UnitOnTaxi and UnitOnTaxi("player") then return TAXI_CANCEL or "Request stop", TAXI_CANCEL_DESCRIPTION, true end
    if IsMounted and IsMounted() then
        return BINDING_NAME_DISMOUNT or "Dismount", IsFlying and IsFlying() and "You are flying: you will fall." or nil
    end
    return LEAVE_VEHICLE or "Leave vehicle", nil, true
end

Kit.BuildDismount = function(self)
    if self.dismount then return end
    if C.BarMode() ~= "stacked" then DISMOUNT_BOX.y = 946 end
    if C.BarMode() == "dynamic" then DISMOUNT_BOX.x = 565 end
    if Kit.comb then DISMOUNT_BOX.x, DISMOUNT_BOX.y = 660, 966 end
    local holder = CreateFrame("Frame", "GonkastUIDismount", C.Group("DismountGroup", "BOTTOM", "MEDIUM"))
    C.Place(holder, nil, holder:GetParent(), DISMOUNT_BOX)
    holder.canvasX, holder.canvasY = DISMOUNT_BOX.x, DISMOUNT_BOX.y
    local b = CreateFrame("Button", "GonkastUIDismountButton", holder, "SecureActionButtonTemplate")
    b:SetAllPoints(holder)
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", "/leavevehicle [canexitvehicle]\n/dismount [mounted]")
    b:RegisterForClicks("AnyUp", "AnyDown")
    local ib = Kit.IconBox(DISMOUNT_BOX, EXTRA_FRAME)
    local inner = { x = ib.x - DISMOUNT_BOX.x, y = ib.y - DISMOUNT_BOX.y, w = ib.w, h = ib.h }
    local bg = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.Place(bg, nil, b, inner)
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    local shoe = b:CreateTexture(nil, "BORDER")
    C.ApplyTexture(shoe, "micromenu/09_horseshoe")
    shoe:SetSize(inner.w * 0.9, inner.h * 0.9)
    shoe:SetPoint("CENTER", bg, "CENTER", 0, 0)
    local exit = b:CreateTexture(nil, "BORDER")
    exit:SetTexture(Kit.EXIT_BUTTON.texture)
    exit:SetTexCoord(0.14, 0.86, 0.14, 0.86)
    exit:SetAllPoints(bg)
    local frame = b:CreateTexture(nil, "ARTWORK")
    frame:SetAllPoints(b)
    C.ApplyTexture(frame, EXTRA_FRAME)
    C.Shadow(b, frame, EXTRA_FRAME)
    C.InnerShadow(b, frame, EXTRA_FRAME, "ARTWORK", -1)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(bg)
    hl:SetColorTexture(1, 0.85, 0.5, 0.22)
    hl:SetBlendMode("ADD")
    local function Look()
        local _, _, leaving = DismountInfo()
        shoe:SetShown(not leaving)
        exit:SetShown(leaving and true or false)
    end
    b:SetScript("OnEnter", function(f)
        local title, text = DismountInfo()
        GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        if text then GameTooltip:AddLine(text, 1, 0.82, 0, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:HookScript("OnShow", Look)
    b:SetScript("PostClick", function(_, _, down)
        if not down and UnitOnTaxi and UnitOnTaxi("player") and TaxiRequestEarlyLanding then TaxiRequestEarlyLanding() end
    end)
    for _, e in ipairs({ "PLAYER_MOUNT_DISPLAY_CHANGED", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE",
                         "VEHICLE_UPDATE", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED" }) do
        pcall(b.RegisterEvent, b, e)
    end
    b:SetScript("OnEvent", Look)
    Look()
    RegisterStateDriver(b, "visibility", "[petbattle] hide; [canexitvehicle][mounted] show; hide")
    self.dismount = b
end
