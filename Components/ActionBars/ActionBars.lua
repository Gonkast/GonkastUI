local _, ns = ...

local M = ns:NewModule("ActionBars")
M.label = "Action bar"
M.standDowns = { "MyCustomFrames", "Bartender4", "Dominos", "ConsolePort_Bar" }
M.defaults = { profile = {
    pages = 3,
} }

local C = ns.Canvas
local LAB = LibStub("LibActionButton-1.0", true)
local NUM = 8

local EXIT_BUTTON = {
    func = function() if VehicleExit then VehicleExit() end end,
    texture = "Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up",
    tooltip = LEAVE_VEHICLE,
}

local PAGE_SNIPPET = [[
    if newstate == "possess" or newstate == "dragon" or newstate == "11" then
        if HasVehicleActionBar() then
            newstate = GetVehicleBarIndex()
        elseif HasOverrideActionBar() then
            newstate = GetOverrideBarIndex()
        elseif HasTempShapeshiftActionBar() then
            newstate = GetTempShapeshiftBarIndex()
        elseif HasBonusActionBar() then
            newstate = GetBonusBarIndex()
        else
            newstate = nil
        end
        if not newstate then newstate = 12 end
    end
    self:SetAttribute("state", newstate)
    control:ChildUpdate("state", newstate)
]]

local STANCE_INDEX = {
    DRUID = { cat = 1, bear = 3, moonkin = 4 },
    ROGUE = { stealth = 1 },
    EVOKER = { soar = 1 },
    WARRIOR = ns.IsForever and { battle = 1, def = 2, berserker = 3 } or nil,
}
local STANCE_PAGES = {
    DRUID = { bear = 9, cat = 7, prowl = 8 },
    ROGUE = { stealth = 7 },
    EVOKER = { soar = 7 },
    WARRIOR = ns.IsForever and { battle = 7, def = 8, berserker = 9 } or nil,
}

local function PageDriver()
    local _, class = UnitClass("player")
    local s = "[vehicleui][overridebar][possessbar][shapeshift]possess;[bonusbar:5]dragon;"
    for i = 2, 6 do s = s .. ("[bar:%d]%d;"):format(i, i) end
    local idx, pages = STANCE_INDEX[class], STANCE_PAGES[class]
    if idx and pages then
        if class == "DRUID" then s = s .. ("[bonusbar:%d,stealth:1]%d;"):format(idx.cat, pages.prowl) end
        for id, bonus in pairs(idx) do
            if pages[id] then s = s .. ("[bonusbar:%d]%d;"):format(bonus, pages[id]) end
        end
    end
    return s .. "1"
end

local hider = CreateFrame("Frame")
hider:Hide()

local function PurgeKey(t, k)
    t[k] = nil
    local c = 42
    repeat
        if t[c] == nil then t[c] = nil end
        c = c + 1
    until issecurevariable(t, k)
end

local function HideBarFrame(frame, clearEvents)
    if not frame then return end
    if clearEvents then frame:UnregisterAllEvents() end
    if frame.system then PurgeKey(frame, "isShownExternal") end
    if frame.HideBase then frame:HideBase() else frame:Hide() end
    frame:SetParent(hider)
end

local function HideBlizzard()
    HideBarFrame(_G.MainMenuBar, false)
    HideBarFrame(_G.MainActionBar, false)
    HideBarFrame(_G.BagsBar, true)
    for _, n in ipairs({ "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft", "MultiBarRight",
                         "MultiBar5", "MultiBar6", "MultiBar7" }) do
        HideBarFrame(_G[n], true)
    end
    for i = 1, 12 do
        for _, pre in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
                               "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button",
                               "MultiBar6Button", "MultiBar7Button" }) do
            local b = _G[pre .. i]
            if b then
                b:Hide()
                b:UnregisterAllEvents()
                b:SetAttribute("statehidden", true)
            end
        end
    end
    if _G.MainMenuBar then
        for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID" }) do
            pcall(_G.MainMenuBar.UnregisterEvent, _G.MainMenuBar, e)
        end
    end
end

local function CountPos()
    local e = C.Get("action-4-charges")
    return {
        font = { font = C.FontPath(), size = e and e.font or 11, flags = "OUTLINE" },
        color = C.Color("text"),
        position = { anchor = "BOTTOMRIGHT", relAnchor = "BOTTOMRIGHT", offsetX = -1, offsetY = 2 },
        justifyH = "RIGHT",
    }
end

local function ButtonConfig(i)
    return {
        outOfRangeColoring = "button",
        tooltip = "enabled",
        showGrid = true,
        colors = { range = { 0.8, 0.1, 0.1 }, mana = { 0.5, 0.5, 1.0 } },
        hideElements = { macro = true, hotkey = true, equipped = false, border = false, borderIfEmpty = true },
        keyBoundTarget = "ACTIONBUTTON" .. i,
        keyBoundClickButton = "Keybind",
        flyoutDirection = "UP",
        actionButtonUI = true,
        text = {
            count = CountPos(),
        },
    }
end

local STATE_KEYS = { "SpellHighlightTexture", "Border", "NewActionTexture", "Flash", "CheckedTexture",
                     "PushedTexture", "HighlightTexture" }
local function FitStateTextures(btn)
    local seen = {}
    local function fit(t)
        if not t or seen[t] or not t.ClearAllPoints then return end
        seen[t] = true
        t:ClearAllPoints()
        t:SetAllPoints(btn)
    end
    fit(btn.GetPushedTexture and btn:GetPushedTexture())
    fit(btn.GetHighlightTexture and btn:GetHighlightTexture())
    fit(btn.GetCheckedTexture and btn:GetCheckedTexture())
    for _, k in ipairs(STATE_KEYS) do fit(btn[k]) end
end

local GLOW = "skin/action_glow"
local function CrystalGlow(btn)
    local function put(t, alpha)
        if not t or not C.ApplyTexture(t, GLOW) then return end
        t:SetBlendMode("ADD")
        t:SetVertexColor(1, 1, 1)
        t:SetAlpha(alpha)
        t:ClearAllPoints()
        t:SetAllPoints(btn)
    end
    put(btn.GetHighlightTexture and btn:GetHighlightTexture(), 0.30)
    put(btn.GetPushedTexture and btn:GetPushedTexture(), 0.55)
end

local ASSIST = "ActionBarButtonAssistedCombatHighlightTemplate"
local function AssistGlow(btn, out)
    if not (_G.AssistedCombatManager and C_XMLUtil and C_XMLUtil.GetTemplateInfo(ASSIST)) then return end
    if btn.AssistedCombatHighlightFrame then return end
    local f = CreateFrame("Frame", nil, btn, ASSIST)
    f:Hide()
    f:SetPoint("CENTER")
    f:SetScale(btn:GetWidth() * out / 43)
    f:SetFrameLevel(btn:GetFrameLevel() + 10)
    if f.Flipbook and f.Flipbook.Anim then
        f.Flipbook.Anim:Play()
        f.Flipbook.Anim:Stop()
    end
    btn.AssistedCombatHighlightFrame = f
end

local KEY_SIZE = 12

local function IconBox(e, frameTex)
    local _, _, _, _, _, t = C.Texture(frameTex)
    local r = t and t.rect or { x = 0.18, y = 0.18, w = 0.63, h = 0.64 }
    return { x = e.x + r.x * e.w, y = e.y + r.y * e.h, w = r.w * e.w, h = r.h * e.h }
end

local function ShortKey(key)
    if not key then return "" end
    local s = GetBindingText and GetBindingText(key, true) or key
    s = s:gsub("SHIFT%-", "s"):gsub("CTRL%-", "c"):gsub("ALT%-", "a")
    s = s:gsub("Mouse Button ", "M"):gsub("Middle Mouse", "M3"):gsub("Num Pad ", "N")
    return s
end

local function KeyText(fs, binding)
    local pad = ns.Pad and ns.Pad.Key(binding)
    if fs.__gonkFixed then fs:SetWidth(pad and 0 or fs.__gonkFixed) end
    fs:SetText(pad or ShortKey(GetBindingKey(binding)))
end

local PadGlyphs, PadRemap, PadBind
local function UpdateKeys(self)
    if self.pad then PadGlyphs(self) return end
    for i, btn in ipairs(self.buttons) do
        if btn.keyText then KeyText(btn.keyText, btn.__binding or ("ACTIONBUTTON" .. i)) end
    end
end

local PET_NUM = 10
local PET_SIZE, PET_STEP, PET_GAP = 36, 38, 14
local PET_FRAME = "skin/04_square_frame"
local petAutocast

local function PetBox(i)
    if C.BarMode() == "stacked" then
        local a1 = C.Get("action-1")
        local cx = 960
        if a1 then local a8 = C.Get("action-" .. NUM) or a1; cx = (a1.x + a8.x + a8.w) / 2 end
        local left = cx - ((12 - 1) * 50 + 42) / 2 - 14 - (5 * 34 - 4)
        local top = (a1 and a1.y or 946) + 44
        local c, r = (i - 1) % 5, math.floor((i - 1) / 5)
        return { x = left + c * 34, y = top + r * 34, w = 30, h = 30 }
    end
    if C.BarMode() == "pad" then
        local a1, a8 = C.Get("action-1"), C.Get("action-" .. NUM)
        local cx = (a1 and a8) and (a1.x + a8.x + a8.w) / 2 or 960
        local side = i <= 5 and -290 or 290
        return { x = cx + side - 83 + ((i - 1) % 5) * 34, y = (a1 and a1.y or 944) + 90, w = 30, h = 30 }
    end
    local e = C.Get("pet-" .. i)
    if e and C.Layout() == "plates" then
        local a1, a8 = C.Get("action-1"), C.Get("action-" .. NUM)
        local p1, pn = C.Get("pet-1"), C.Get("pet-" .. PET_NUM)
        if a1 and a8 and p1 and pn then
            local dx = (a1.x + a8.x + a8.w) / 2 - (p1.x + pn.x + pn.w) / 2
            return { x = e.x + dx, y = e.y, w = e.w, h = e.h }
        end
    end
    if e then return e end
    local last = C.Get("action-" .. NUM) or { x = 1153, y = 975, w = 50, h = 50 }
    return { x = last.x + last.w + PET_GAP + (i - 1) * PET_STEP, y = last.y + last.h - PET_SIZE,
             w = PET_SIZE, h = PET_SIZE }
end

local function ShowAutoCastEnabled(overlay, on)
    if petAutocast then
        if on then petAutocast:AddActiveShine(overlay) else petAutocast:RemoveActiveShine(overlay) end
    end
    for _, sparkle in ipairs(overlay.sparkles or {}) do sparkle:SetShown(on) end
end

local function PetUpdate(b)
    local name, texture, isToken, isActive, autoCastAllowed, autoCastEnabled = GetPetActionInfo(b.id)
    if isToken then
        b.icon:SetTexture(_G[texture])
        b.tooltipName = _G[name]
    else
        b.icon:SetTexture(texture)
        b.tooltipName = name
    end
    b.isToken = isToken
    b:SetChecked(isActive and true or false)
    if b.AutoCastOverlay then
        b.AutoCastOverlay:SetShown(autoCastAllowed and true or false)
        b.AutoCastOverlay:ShowAutoCastEnabled(autoCastEnabled and true or false)
    elseif b.AutoCastable then
        b.AutoCastable:SetShown(autoCastAllowed and true or false)
        if b.AutoCastShine then
            if autoCastAllowed and autoCastEnabled then AutoCastShine_AutoCastStart(b.AutoCastShine)
            else AutoCastShine_AutoCastStop(b.AutoCastShine) end
        end
    end
    if texture then
        b.icon:SetDesaturated(not GetPetActionsUsable())
        b.icon:Show()
    else
        b.icon:Hide()
    end
    local start, duration, enable = GetPetActionCooldown(b.id)
    if b.cooldown then CooldownFrame_Set(b.cooldown, start, duration, enable) end
end

local function PetUpdateAll(self)
    for _, b in ipairs(self.petButtons or {}) do pcall(PetUpdate, b) end
end

local function PetKeys(self)
    for i, b in ipairs(self.petButtons or {}) do
        if b.HotKey then b.HotKey:SetText(ns.Pad and ns.Pad.Key("BONUSACTIONBUTTON" .. i) or ShortKey(GetBindingKey("BONUSACTIONBUTTON" .. i))) end
    end
end

local function PetDrag(b)
    if InCombatLockdown() then return end
    local locked = GetCVarBool and GetCVarBool("lockActionBars")
    if not locked or IsModifiedClick("PICKUPACTION") then
        b:SetChecked(false)
        PickupPetAction(b.id)
        PetUpdate(b)
    end
end

local function PetReceive(b)
    if InCombatLockdown() then return end
    if GetCursorInfo() == "petaction" then
        b:SetChecked(false)
        PickupPetAction(b.id)
        PetUpdate(b)
    end
end

local function MakePetButton(bar, i)
    local box = PetBox(i)
    local ib = IconBox(box, PET_FRAME)
    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.Place(bg, nil, bar, ib)
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    local b = CreateFrame("CheckButton", "GonkastUIPetButton" .. i, bar, "PetActionButtonTemplate")
    b.id = i
    b:SetID(i)
    b:UnregisterAllEvents()
    b:SetScript("OnEvent", nil)
    C.Place(b, nil, bar, ib)
    local nt = b:GetNormalTexture()
    if nt then nt:SetAlpha(0) end
    if b.SlotBackground then b.SlotBackground:SetAlpha(0) end
    if b.SlotArt then b.SlotArt:SetAlpha(0) end
    if b.IconMask and b.icon.RemoveMaskTexture then b.icon:RemoveMaskTexture(b.IconMask) end
    b.icon:ClearAllPoints()
    b.icon:SetAllPoints(b)
    local u, v = 0.42, 0.42
    if ib.w > ib.h then v = v * ib.h / ib.w else u = u * ib.w / ib.h end
    b.icon:SetTexCoord(0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v)
    FitStateTextures(b)
    CrystalGlow(b)
    if b.cooldown then
        b.cooldown:ClearAllPoints()
        b.cooldown:SetAllPoints(b)
    end
    if b.AutoCastOverlay then b.AutoCastOverlay.ShowAutoCastEnabled = ShowAutoCastEnabled end
    local over = CreateFrame("Frame", nil, bar)
    C.Place(over, nil, bar, box)
    over:SetFrameLevel(b:GetFrameLevel() + 3)
    local ft = over:CreateTexture(nil, "ARTWORK")
    ft:SetAllPoints(over)
    C.ApplyTexture(ft, PET_FRAME)
    b.over = over
    if b.HotKey then
        b.HotKey:SetParent(over)
        b.HotKey:SetDrawLayer("OVERLAY")
        b.HotKey:ClearAllPoints()
        b.HotKey:SetPoint("TOPRIGHT", over, "TOPRIGHT", -5, -4)
        b.HotKey:SetJustifyH("RIGHT")
        C.StyleText(b.HotKey, C.TEXT.small)
        C.Paint(b.HotKey, "text")
    end
    b:SetScript("OnDragStart", PetDrag)
    b:SetScript("OnReceiveDrag", PetReceive)
    return b
end

local function BuildPetBar(self, g)
    if not (_G.GetPetActionInfo and CreateFrame) then return end
    if AutoCastOverlayManagerMixin and not petAutocast then
        petAutocast = CreateFrame("Frame")
        Mixin(petAutocast, AutoCastOverlayManagerMixin)
        petAutocast:OnLoad()
        petAutocast:SetScript("OnUpdate", petAutocast.OnUpdate)
    end
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for i = 1, PET_NUM do
        local e = PetBox(i)
        x0, y0 = math.min(x0, e.x), math.min(y0, e.y)
        x1, y1 = math.max(x1, e.x + e.w), math.max(y1, e.y + e.h)
    end
    local bar = CreateFrame("Frame", "GonkastUIPetBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, { x = x0, y = y0, w = x1 - x0, h = y1 - y0 })
    self.petBar = bar
    self.petButtons = {}
    for i = 1, PET_NUM do
        local ok, b = pcall(MakePetButton, bar, i)
        if ok and b then self.petButtons[i] = b end
    end
    RegisterStateDriver(bar, "visibility", "[petbattle][vehicleui][overridebar][possessbar] hide; [@pet,dead] hide; [pet] show; hide")
    if ns.Blizzard then
        ns.Blizzard.Hide("PetActionBar", "alpha")
        for i = 1, PET_NUM do ns.Blizzard.Hide("PetActionButton" .. i, "alpha") end
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "PLAYER_FARSIGHT_FOCUS_CHANGED",
                         "UNIT_PET", "UNIT_FLAGS", "PET_BAR_UPDATE", "PET_BAR_UPDATE_COOLDOWN",
                         "PET_BAR_UPDATE_USABLE", "PET_UI_UPDATE", "PLAYER_TARGET_CHANGED",
                         "UPDATE_VEHICLE_ACTIONBAR", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_ENTERING_WORLD" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "pet")
    ev:SetScript("OnEvent", function(_, event, unit)
        if (event == "UNIT_FLAGS" or event == "UNIT_AURA") and unit ~= "pet" then return end
        if event == "UNIT_PET" and unit ~= "player" then return end
        PetUpdateAll(self)
    end)
    PetUpdateAll(self)
end

local function ReassignBindings(self)
    if InCombatLockdown() then self.pendingBindings = true return end
    self.pendingBindings = false
    ClearOverrideBindings(self.bar)
    if self.pad then PadRemap(self); PadBind(self) end
    for i, btn in ipairs(self.pad and {} or self.buttons) do
        for _, key in ipairs({ GetBindingKey(btn.__binding or ("ACTIONBUTTON" .. i)) }) do
            if key and key ~= "" then SetOverrideBindingClick(self.bar, false, key, btn:GetName(), "Keybind") end
        end
    end
    for i, b in ipairs(self.petButtons or {}) do
        for _, key in ipairs({ GetBindingKey("BONUSACTIONBUTTON" .. i) }) do
            if key and key ~= "" then SetOverrideBindingClick(self.bar, false, key, b:GetName()) end
        end
    end
    if _G.GonkastUIPageUp and _G.GonkastUIPageDown then
        SetOverrideBindingClick(self.bar, true, "ALT-MOUSEWHEELUP", "GonkastUIPageDown", "LeftButton")
        SetOverrideBindingClick(self.bar, true, "ALT-MOUSEWHEELDOWN", "GonkastUIPageUp", "LeftButton")
    end
    UpdateKeys(self)
    PetKeys(self)
end

local function UpdatePage(self)
    local page = GetActionBarPage and GetActionBarPage() or 1
    if self.pageText then self.pageText:SetText(page) end
    for i, dot in ipairs(self.dots) do
        local on = (i == page)
        dot:SetAlpha(on and 1 or 0.35)
        dot:SetDesaturated(not on)
    end
    if self.hint then
        self.hint:SetFormattedText("Bar %d", page)
    end
end

local function PageButton(self, name, action, globalName)
    local e = C.Get(name)
    if not e then return end
    local art = C.Image(self.bar, name, "OVERLAY")
    local b = CreateFrame("Button", globalName, self.bar, "SecureActionButtonTemplate")
    C.Place(b, nil, self.bar, { x = e.x - 9, y = e.y - 4, w = e.w + 18, h = e.h + 8 })
    b:SetAttribute("type", "actionbar")
    b:SetAttribute("action", action)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.art = art
    return b
end

local function FadeArrows(bar, list)
    local alpha, wait = -1, 0
    local f = CreateFrame("Frame", nil, bar)
    f:SetScript("OnUpdate", function(_, el)
        wait = wait + el
        if wait < 0.03 then return end
        local over = bar:IsMouseOver(6, -6, -6, 6)
        for _, b in ipairs(list) do over = over or b:IsMouseOver() end
        local to = over and 1 or 0.45
        if alpha ~= to then
            if alpha < 0 then alpha = to
            else alpha = over and math.min(1, alpha + wait / 0.12) or math.max(to, alpha - wait / 0.3) end
            for _, b in ipairs(list) do
                if b.art then
                    b.art:SetAlpha(alpha)
                    if b.art.shadow then b.art.shadow:SetAlpha(alpha * C.ShadowAlpha()) end
                end
            end
        end
        wait = 0
    end)
end

local EXTRA_FRAME = "skin/04_square_frame"
local EXTRA_BOX = { x = 1235, y = 932, w = 76, h = 76 }

local function noop() end

local function PurgeKey(t, k)
    t[k] = nil
    local c = 42
    repeat
        if t[c] == nil then t[c] = nil end
        c = c + 1
    until issecurevariable(t, k)
end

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

local function PlaceExtra(self)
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

local function SetupExtra(self)
    local c = _G.ExtraAbilityContainer
    if not c or self.extraAnchor then return end
    local eg = C.Group("ExtraAbilityGroup", "BOTTOM", "MEDIUM")
    local a = CreateFrame("Frame", nil, eg)
    local box = EXTRA_BOX
    if C.BarMode() == "stacked" then box = { x = 1272, y = EXTRA_BOX.y, w = EXTRA_BOX.w, h = EXTRA_BOX.h } end
    C.Place(a, nil, eg, box)
    self.extraAnchor = a
    self.extraClear = c.ClearAllPointsBase or c.ClearAllPoints
    self.extraSet = c.SetPointBase or c.SetPoint
    if c.isManagedFrame then PurgeKey(c, "isManagedFrame") end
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
        PurgeKey(c, "snappedToFrame")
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
    PlaceExtra(self)
end

local DISMOUNT_BOX = { x = 590, y = 934, w = 52, h = 52 }

local function DismountInfo()
    if UnitOnTaxi and UnitOnTaxi("player") then return TAXI_CANCEL or "Request stop", TAXI_CANCEL_DESCRIPTION, true end
    if IsMounted and IsMounted() then
        return BINDING_NAME_DISMOUNT or "Dismount", IsFlying and IsFlying() and "You are flying: you will fall." or nil
    end
    return LEAVE_VEHICLE or "Leave vehicle", nil, true
end

local function BuildDismount(self)
    if self.dismount then return end
    if C.BarMode() ~= "stacked" then DISMOUNT_BOX.y = 946 end
    local holder = CreateFrame("Frame", "GonkastUIDismount", C.Group("DismountGroup", "BOTTOM", "MEDIUM"))
    C.Place(holder, nil, holder:GetParent(), DISMOUNT_BOX)
    holder.canvasX, holder.canvasY = DISMOUNT_BOX.x, DISMOUNT_BOX.y
    local b = CreateFrame("Button", "GonkastUIDismountButton", holder, "SecureActionButtonTemplate")
    b:SetAllPoints(holder)
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", "/leavevehicle [canexitvehicle]\n/dismount [mounted]")
    b:RegisterForClicks("AnyUp", "AnyDown")
    local ib = IconBox(DISMOUNT_BOX, EXTRA_FRAME)
    local inner = { x = ib.x - DISMOUNT_BOX.x, y = ib.y - DISMOUNT_BOX.y, w = ib.w, h = ib.h }
    local bg = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.Place(bg, nil, b, inner)
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    local shoe = b:CreateTexture(nil, "BORDER")
    C.ApplyTexture(shoe, "micromenu/09_horseshoe")
    shoe:SetSize(inner.w * 0.9, inner.h * 0.9)
    shoe:SetPoint("CENTER", bg, "CENTER", 0, 0)
    local exit = b:CreateTexture(nil, "BORDER")
    exit:SetTexture(EXIT_BUTTON.texture)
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

local function BuildPaged(self, g)
    local names = { "actionbar-page-up", "actionbar-page-down", "actionbar-page-medallion", "actionbar-hint" }
    for i = 1, NUM do names[#names + 1] = "action-" .. i end
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, n in ipairs(names) do
        local e = C.Get(n)
        if e then
            x0, y0 = math.min(x0, e.x), math.min(y0, e.y)
            x1, y1 = math.max(x1, e.x + (e.w or 0)), math.max(y1, e.y + (e.h or 0))
        end
    end
    local bar = CreateFrame("Frame", "GonkastUIActionBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, { x = x0, y = y0, w = x1 - x0, h = y1 - y0 })
    bar:SetAttribute("_onstate-page", PAGE_SNIPPET)
    self.bar = bar
    self.buttons = {}

    for i = 1, NUM do
        local e = C.Get("action-" .. i)
        local fe = C.Get("action-" .. i .. "-frame")
        if e and fe then
            local ib = IconBox(fe, fe.tex)
            local bg = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
            C.Place(bg, nil, bar, ib)
            bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
            local btn = LAB:CreateButton(i, "GonkastUIActionButton" .. i, bar, nil)
            C.Place(btn, nil, bar, ib)
            for k = 1, 18 do btn:SetState(k, "action", (k - 1) * 12 + i) end
            btn:SetState(0, "action", i)
            if i == NUM then for k = 16, 18 do btn:SetState(k, "custom", EXIT_BUTTON) end end
            btn:UpdateConfig(ButtonConfig(i))
            btn:SetAttribute("checkselfcast", true)
            btn:SetAttribute("unlockedpreventdrag", true)
            btn:SetAttribute("buttonlock", GetCVarBool and GetCVarBool("lockActionBars") or nil)
            local nt = btn:GetNormalTexture()
            if nt then nt:SetAlpha(0) end
            FitStateTextures(btn)
            CrystalGlow(btn)
            AssistGlow(btn, fe.w / ib.w)
            if btn.icon then
                local u, v = 0.42, 0.42
                if ib.w > ib.h then v = v * ib.h / ib.w else u = u * ib.w / ib.h end
                btn.icon:SetTexCoord(0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v)
            end
            local over = C.Frame(bar, "action-" .. i)
            over:SetFrameLevel(btn:GetFrameLevel() + 3)
            local frameTex = C.Image(over, "action-" .. i .. "-frame", "ARTWORK")
            if frameTex then C.InnerShadow(over, frameTex, (C.Get("action-" .. i .. "-frame") or {}).tex, "ARTWORK", -1) end
            btn.keyText = C.Text(over, "action-" .. i .. "-key")
            local ke = C.Get("action-" .. i .. "-key")
            if btn.keyText and ke then
                local size = KEY_SIZE
                C.StyleText(btn.keyText, size)
                btn.keyText:ClearAllPoints()
                btn.keyText:SetPoint("TOPRIGHT", over, "TOPLEFT",
                    ke.x + ke.w - (over.canvasX or 0), -(ke.y - (over.canvasY or 0) + size * 0.1 - 1))
                btn.keyText.__gonkFixed = math.max(ke.w, 34)
                btn.keyText:SetWidth(btn.keyText.__gonkFixed)
            end
            if btn.Count then
                C.StyleText(btn.Count, C.TEXT.small)
                C.Paint(btn.Count, "text")
            end
            self.buttons[i] = btn
        end
    end

    self.dots = {}
    C.Image(bar, "actionbar-page-medallion", "ARTWORK")
    local pm = C.Get("actionbar-page-medallion")
    if pm then
        local disc = bar:CreateTexture(nil, "ARTWORK", nil, 3)
        C.ApplyTexture(disc, "fx/soft_disc")
        C.Place(disc, nil, bar, { x = pm.x + pm.w * 0.14, y = pm.y + pm.h * 0.14, w = pm.w * 0.72, h = pm.h * 0.72 })
    end
    local layer = CreateFrame("Frame", nil, bar)
    layer:SetAllPoints(bar)
    layer:SetFrameLevel(bar:GetFrameLevel() + 6)
    layer.canvasX, layer.canvasY = bar.canvasX, bar.canvasY
    self.pageText = C.Text(layer, "actionbar-page-number")
    local up = PageButton(self, "actionbar-page-up", "increment", "GonkastUIPageUp")
    local down = PageButton(self, "actionbar-page-down", "decrement", "GonkastUIPageDown")
    FadeArrows(bar, { up, down })
    for i = 1, 3 do
        local d = C.Image(bar, "actionbar-page-dot-" .. i, "ARTWORK")
        if d then self.dots[i] = d end
    end
    self.hint = C.Text(layer, "actionbar-hint")
    local a1, a8 = C.Get("action-1"), C.Get("action-8")
    local he = C.Get("actionbar-hint")
    if self.hint and a1 and a8 and he then
        local cx = (a1.x + a8.x + a8.w) / 2
        C.Place(self.hint, nil, layer, { x = cx - he.w / 2, y = he.y + (he.font or 12) * 0.1, w = he.w, h = he.h })
        self.hint:SetJustifyH("CENTER")
    end

    bar:SetAttribute("pages", self.db.profile.pages)
    if up then
        SecureHandlerWrapScript(up, "OnClick", bar, [[
            local p, n = tonumber(owner:GetAttribute("state")), owner:GetAttribute("pages") or 3
            if p and p >= n and p <= 6 then self:SetAttribute("action", 1)
            else self:SetAttribute("action", "increment") end
        ]])
    end
    if down then
        SecureHandlerWrapScript(down, "OnClick", bar, [[
            local p, n = tonumber(owner:GetAttribute("state")), owner:GetAttribute("pages") or 3
            if p and (p <= 1 or p > n) then self:SetAttribute("action", n)
            else self:SetAttribute("action", "decrement") end
        ]])
    end
    if up and down then
        local wheel = CreateFrame("Frame", "GonkastUIActionBarWheel", bar, "SecureHandlerBaseTemplate")
        bar:SetFrameRef("wheel", wheel)
        local ENTER = [[
            local w = owner:GetFrameRef("wheel")
            w:ClearBindings()
            w:SetBindingClick(true, "MOUSEWHEELUP", "GonkastUIPageDown", "LeftButton")
            w:SetBindingClick(true, "MOUSEWHEELDOWN", "GonkastUIPageUp", "LeftButton")
            w:SetAttribute("bound", true)
        ]]
        local LEAVE = [[
            local w = owner:GetFrameRef("wheel")
            w:ClearBindings()
            w:SetAttribute("bound", false)
        ]]
        bar:EnableMouse(true)
        local hovered = { bar, up, down }
        for _, btn in ipairs(self.buttons) do hovered[#hovered + 1] = btn end
        for _, f in ipairs(hovered) do
            SecureHandlerWrapScript(f, "OnEnter", bar, ENTER)
            SecureHandlerWrapScript(f, "OnLeave", bar, LEAVE)
        end
        SecureHandlerWrapScript(bar, "OnHide", bar, [[
            local w = owner:GetFrameRef("wheel")
            w:ClearBindings()
            w:SetAttribute("bound", false)
        ]])
        local mine = {}
        for _, f in ipairs(hovered) do mine[f] = true end
        local wait = 0
        wheel:SetScript("OnUpdate", function(w, el)
            wait = wait + el
            if wait < 0.2 then return end
            wait = 0
            if not w:GetAttribute("bound") or InCombatLockdown() then return end
            local focus
            if GetMouseFoci then focus = GetMouseFoci()[1] elseif GetMouseFocus then focus = GetMouseFocus() end
            local away = (IsMouselooking and IsMouselooking()) or not (focus and mine[focus])
            if away then
                ClearOverrideBindings(w)
                w:SetAttribute("bound", false)
            end
        end)
    end

    RegisterStateDriver(bar, "page", PageDriver())
    RegisterStateDriver(bar, "visibility", "[petbattle] hide; show")
    for _, btn in ipairs(self.buttons) do btn:UpdateAction() end
end

local STACK = {
    { name = "GonkastUIActionButton", binding = "ACTIONBUTTON", first = 1, paged = true },
    { name = "GonkastUIBottomLeftButton", binding = "MULTIACTIONBAR1BUTTON", first = 61 },
    { name = "GonkastUIBottomRightButton", binding = "MULTIACTIONBAR2BUTTON", first = 49 },
}
local STACK_N, STACK_SIZE, STACK_STEP, STACK_ROW = 12, 42, 50, 48

local function StackGeometry()
    local a1, a8 = C.Get("action-1"), C.Get("action-" .. NUM)
    local cx = (a1 and a8) and (a1.x + a8.x + a8.w) / 2 or 960
    local top = a1 and (a1.y - 8) or 938
    local w = (STACK_N - 1) * STACK_STEP + STACK_SIZE
    return cx - w / 2, top, w
end

local function StackBox(row, i)
    local x0, top = StackGeometry()
    return { x = x0 + (i - 1) * STACK_STEP, y = top + (row - 1) * STACK_ROW, w = STACK_SIZE, h = STACK_SIZE }
end

local function SlotButton(parent, id, name, box, setup)
    local frameTex = (C.Get("action-1-frame") or {}).tex or "skin/04_square_frame"
    local ib = IconBox(box, frameTex)
    local bg = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.Place(bg, nil, parent, ib)
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    local btn = LAB:CreateButton(id, name, parent, nil)
    C.Place(btn, nil, parent, ib)
    setup(btn)
    btn:SetAttribute("checkselfcast", true)
    btn:SetAttribute("unlockedpreventdrag", true)
    btn:SetAttribute("buttonlock", GetCVarBool and GetCVarBool("lockActionBars") or nil)
    local nt = btn:GetNormalTexture()
    if nt then nt:SetAlpha(0) end
    FitStateTextures(btn)
    CrystalGlow(btn)
    AssistGlow(btn, box.w / ib.w)
    if btn.icon then
        local u, v = 0.42, 0.42
        if ib.w > ib.h then v = v * ib.h / ib.w else u = u * ib.w / ib.h end
        btn.icon:SetTexCoord(0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v)
    end
    local over = CreateFrame("Frame", nil, parent)
    C.Place(over, nil, parent, box)
    over:SetFrameLevel(btn:GetFrameLevel() + 3)
    local ft = over:CreateTexture(nil, "ARTWORK")
    ft:SetAllPoints(over)
    C.ApplyTexture(ft, frameTex)
    C.Shadow(over, ft, frameTex)
    C.InnerShadow(over, ft, frameTex, "ARTWORK", -1)
    if btn.Count then
        C.StyleText(btn.Count, C.TEXT.small)
        C.Paint(btn.Count, "text")
    end
    return btn, over
end

local function MakeStackButton(self, parent, row, i)
    local def = STACK[row]
    local btn, over = SlotButton(parent, (row - 1) * STACK_N + i, def.name .. i, StackBox(row, i), function(b)
        if def.paged then
            for k = 1, 18 do b:SetState(k, "action", (k - 1) * 12 + i) end
            b:SetState(0, "action", i)
            if i == STACK_N then for k = 16, 18 do b:SetState(k, "custom", EXIT_BUTTON) end end
        else
            for k = 0, 18 do b:SetState(k, "action", def.first + i - 1) end
        end
        local cfg = ButtonConfig(i)
        cfg.keyBoundTarget = def.binding .. i
        b:UpdateConfig(cfg)
        b.__binding = def.binding .. i
    end)
    local key = over:CreateFontString(nil, "OVERLAY")
    C.StyleText(key, KEY_SIZE - 2)
    C.Paint(key, "text")
    key:SetPoint("TOPRIGHT", over, "TOPRIGHT", -4, -3)
    key:SetJustifyH("RIGHT")
    btn.keyText = key
    return btn
end

local function BuildStacked(self, g)
    local x0, top, w = StackGeometry()
    local h = (#STACK - 1) * STACK_ROW + STACK_SIZE
    local bar = CreateFrame("Frame", "GonkastUIActionBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, { x = x0, y = top, w = w, h = STACK_SIZE })
    bar:SetAttribute("_onstate-page", PAGE_SNIPPET)
    local rest = CreateFrame("Frame", "GonkastUIActionBar2", g, "SecureHandlerStateTemplate")
    C.Place(rest, nil, g, { x = x0, y = top + STACK_ROW, w = w, h = h - STACK_ROW })
    self.bar, self.bar2 = bar, rest
    self.buttons, self.dots = {}, {}
    for row = 1, #STACK do
        for i = 1, STACK_N do
            local ok, btn = pcall(MakeStackButton, self, row == 1 and bar or rest, row, i)
            if ok and btn then self.buttons[#self.buttons + 1] = btn end
        end
    end
    RegisterStateDriver(bar, "page", PageDriver())
    RegisterStateDriver(bar, "visibility", "[petbattle] hide; show")
    RegisterStateDriver(rest, "visibility", "[petbattle][vehicleui][overridebar][possessbar] hide; show")
    for _, btn in ipairs(self.buttons) do btn:UpdateAction() end
end

local PAD_SIZE, PAD_STEP, PAD_SIDE, PAD_GLYPH = 42, 43, 130, 14
local PAD_LAYERS = {
    { mod = "", show = "[mod:shift][mod:ctrl] hide; show" },
    { mod = "SHIFT-", show = "[mod:ctrl] hide; [mod:shift] show; hide", shift = true },
    { mod = "CTRL-", show = "[mod:shift] hide; [mod:ctrl] show; hide", ctrl = true },
    { mod = "CTRL-SHIFT-", show = "[mod:ctrl,mod:shift] show; hide", shift = true, ctrl = true },
}
local PAD_CELLS = {
    { "PADDLEFT", -PAD_SIDE - PAD_STEP, 0 }, { "PADDUP", -PAD_SIDE, -PAD_STEP },
    { "PADDRIGHT", -PAD_SIDE + PAD_STEP, 0 }, { "PADDDOWN", -PAD_SIDE, PAD_STEP },
    { "PAD3", PAD_SIDE - PAD_STEP, 0 }, { "PAD4", PAD_SIDE, -PAD_STEP },
    { "PAD2", PAD_SIDE + PAD_STEP, 0 }, { "PAD1", PAD_SIDE, PAD_STEP },
    { 1, -24, -43 }, { 2, 24, -43 },
}
local PAD_FIRST = { 61, 49, 25, 37, 145, 157, 169 }
local PAD_LABEL = {
    JUMP = "Jump", TARGETSCANENEMY = "Target", TARGETNEARESTENEMY = "Target", TARGETNEARESTFRIEND = "Friend",
    INTERACTTARGET = "Interact", EXTRAACTIONBUTTON1 = "Extra", TOGGLEAUTORUN = "Run", TOGGLEWORLDMAP = "Map",
    OPENALLBAGS = "Bags", TOGGLEGAMEMENU = "Menu", TOGGLESHEATH = "Sheathe", SITORSTAND = "Sit",
    ["CLICK ConsolePortQuickMenu:LeftButton"] = "Menu", ["CLICK ConsolePortUtilityToggle:LeftButton"] = "Ring",
}

local function PadCenter()
    local a1, a8 = C.Get("action-1"), C.Get("action-" .. NUM)
    return (a1 and a8) and (a1.x + a8.x + a8.w) / 2 or 960, (a1 and a1.y or 944) + 62
end

local function PadTriggers()
    local used, free = { [ns.Pad.Modifier("Shift") or ""] = true, [ns.Pad.Modifier("Ctrl") or ""] = true }, {}
    for _, k in ipairs({ "PADLSHOULDER", "PADLTRIGGER", "PADRSHOULDER", "PADRTRIGGER" }) do
        if not used[k] then free[#free + 1] = k end
    end
    if #free == 4 then return { free[1], free[3] } end
    return free
end

local function PadLabel(binding)
    if binding == "" then return "" end
    if PAD_LABEL[binding] then return PAD_LABEL[binding] end
    local what = binding:match("^SPELL (.+)") or binding:match("^MACRO (.+)") or binding:match("^ITEM (.+)")
    return what or (GetBindingName and GetBindingName(binding)) or binding
end

PadRemap = function(self)
    local triggers, exit, preset = PadTriggers(), nil, ns.Pad.Preset()
    for _, cell in ipairs(self.pad) do
        cell.key = type(cell.slot) == "number" and triggers[cell.slot] or type(cell.slot) == "string" and cell.slot or nil
        cell.chord = cell.key and (cell.mod .. cell.key)
        cell.preset = preset and cell.chord and preset[cell.chord] or nil
        cell.binding = cell.preset or cell.chord and ns.Pad.Binding(cell.chord) or ""
        local n = tonumber(cell.binding:match("^ACTIONBUTTON(%d+)$"))
        if n and n > 6 and n <= 12 and n > (exit or 0) then exit = n end
    end
    for _, cell in ipairs(self.pad) do
        local btn, b = cell.btn, cell.binding
        local sig = b .. "|" .. (exit or 0)
        if cell.sig ~= sig then
            cell.sig = sig
            local n = tonumber(b:match("^ACTIONBUTTON(%d+)$"))
            local bar, m = b:match("^MULTIACTIONBAR(%d)BUTTON(%d+)$")
            local first = bar and PAD_FIRST[tonumber(bar)]
            cell.action = (n or first) and true or false
            if n then
                btn:SetState(0, "action", n)
                for k = 1, 18 do btn:SetState(k, "action", (k - 1) * 12 + n) end
                if n == exit then for k = 16, 18 do btn:SetState(k, "custom", EXIT_BUTTON) end end
            elseif first then
                for k = 0, 15 do btn:SetState(k, "action", first + tonumber(m) - 1) end
                for k = 16, 18 do btn:SetState(k, "empty") end
            else
                for k = 0, 18 do btn:SetState(k, "empty") end
            end
            local cfg = ButtonConfig(1)
            cfg.keyBoundTarget = cell.action and b or nil
            btn:UpdateConfig(cfg)
            btn.__binding = cell.action and b or nil
            btn:EnableMouse(cell.action)
            cell.label:SetText(cell.action and "" or PadLabel(b))
        end
    end
end

PadGlyphs = function(self)
    for _, cell in ipairs(self.pad) do
        cell.glyph:SetText(cell.key and (ns.Pad.Icon(cell.key) or ShortKey(cell.key)) or "")
    end
    for _, chip in ipairs(self.chips) do
        local key = ns.Pad.Modifier(chip.mod)
        chip.text:SetText(key and (ns.Pad.Icon(key) or ShortKey(key)) or "")
        chip:SetShown(key ~= nil)
    end
end

PadBind = function(self)
    local seen = {}
    for _, cell in ipairs(self.pad) do
        if cell.chord and not seen[cell.chord] then
            seen[cell.chord] = true
            if cell.action then SetOverrideBindingClick(self.bar, false, cell.chord, cell.btn:GetName(), "Keybind")
            elseif cell.preset then SetOverrideBinding(self.bar, false, cell.chord, cell.preset) end
        end
    end
    for _, cell in ipairs(self.pad) do
        for _, key in ipairs(cell.action and { GetBindingKey(cell.binding) } or {}) do
            if key and key ~= "" and not seen[key] then
                seen[key] = true
                SetOverrideBindingClick(self.bar, false, key, cell.btn:GetName(), "Keybind")
            end
        end
    end
end

local CHIP_ON, CHIP_OFF, CHIP_HINT = { 1, 0.82, 0.36 }, { 0.43, 0.36, 0.26 }, { 0.25, 0.85, 1 }
local function MakeChip(parent, mod, box)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    C.Place(f, nil, parent, box)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = C.SkinFile("inset_border.tga"), edgeSize = 8,
                    insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    f.mod = mod
    f.text = f:CreateFontString(nil, "OVERLAY")
    C.StyleText(f.text, C.TEXT.small)
    C.Paint(f.text, "text")
    f.text:SetPoint("CENTER")
    f.Light = function(on, hint)
        local c = hint and CHIP_HINT or on and CHIP_ON or CHIP_OFF
        f:SetBackdropBorderColor(c[1], c[2], c[3], 1)
        if on then f:SetBackdropColor(0.38, 0.26, 0.10, 1) else f:SetBackdropColor(0.08, 0.07, 0.06, 0.88) end
        f.text:SetAlpha((on or hint) and 1 or 0.7)
    end
    f.Light(false)
    return f
end

local function PadChips(self)
    local now, hint = PAD_LAYERS[self.layer or 1], nil
    local m = _G.AssistedCombatManager
    local spell = m and GetCVarBool and GetCVarBool("assistedCombatHighlight") and m.lastNextCastSpellID
    if spell then
        for i, cell in ipairs(self.pad) do
            if cell.action and cell.btn:GetSpellId() == spell then
                local l = math.ceil(i / #PAD_CELLS)
                if l == (self.layer or 1) then hint = nil break end
                hint = hint or PAD_LAYERS[l]
            end
        end
    end
    self.chips[1].Light(now.shift, hint and hint.shift and not now.shift)
    self.chips[2].Light(now.ctrl, hint and hint.ctrl and not now.ctrl)
end

local function BuildPad(self, g)
    local cx, cy = PadCenter()
    local w, h = 2 * (PAD_SIDE + PAD_STEP) + PAD_SIZE, 2 * PAD_STEP + PAD_SIZE
    local area = { x = cx - w / 2, y = cy - h / 2, w = w, h = h }
    local bar = CreateFrame("Frame", "GonkastUIActionBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, area)
    self.bar = bar
    self.buttons, self.dots, self.pad, self.chips = {}, {}, {}, {}
    self.chips[1] = MakeChip(bar, "Shift", { x = cx - 43, y = cy - 14, w = 38, h = 20 })
    self.chips[2] = MakeChip(bar, "Ctrl", { x = cx + 5, y = cy - 14, w = 38, h = 20 })
    for l, def in ipairs(PAD_LAYERS) do
        local layer = CreateFrame("Frame", "GonkastUIPadLayer" .. l, bar, "SecureHandlerStateTemplate")
        C.Place(layer, nil, bar, area)
        layer:SetAttribute("_onstate-page", PAGE_SNIPPET)
        for i, at in ipairs(PAD_CELLS) do
            local cell = { slot = at[1], mod = def.mod }
            local box = { x = cx + at[2] - PAD_SIZE / 2, y = cy + at[3] - PAD_SIZE / 2, w = PAD_SIZE, h = PAD_SIZE }
            local btn, over = SlotButton(layer, (l - 1) * #PAD_CELLS + i, "GonkastUIPadButton" .. l .. "_" .. i, box, function(b)
                b:UpdateConfig(ButtonConfig(1))
            end)
            cell.btn = btn
            cell.label = over:CreateFontString(nil, "OVERLAY")
            C.StyleText(cell.label, C.TEXT.small)
            C.Paint(cell.label, "sub")
            cell.label:SetPoint("CENTER", over, "CENTER", 0, -2)
            cell.label:SetWidth(PAD_SIZE - 2)
            cell.label:SetMaxLines(2)
            cell.label:SetJustifyH("CENTER")
            cell.glyph = over:CreateFontString(nil, "OVERLAY")
            C.StyleText(cell.glyph, C.TEXT.small)
            C.Paint(cell.glyph, "text")
            cell.glyph:SetPoint("CENTER", over, "TOPRIGHT", -PAD_GLYPH * 0.62, -PAD_GLYPH * 0.62)
            self.pad[#self.pad + 1] = cell
            self.buttons[#self.buttons + 1] = btn
        end
        layer:HookScript("OnShow", function()
            self.layer = l
            PadChips(self)
        end)
    end
    if _G.AssistedCombatManager and EventRegistry then
        for _, e in ipairs({ "OnAssistedHighlightSpellChange", "OnSetUseAssistedHighlight" }) do
            EventRegistry:RegisterCallback("AssistedCombatManager." .. e, function() PadChips(self) end, bar)
        end
    end
    PadRemap(self)
    for l, def in ipairs(PAD_LAYERS) do
        local layer = _G["GonkastUIPadLayer" .. l]
        RegisterStateDriver(layer, "page", PageDriver())
        RegisterStateDriver(layer, "visibility", def.show)
    end
    RegisterStateDriver(bar, "visibility", "[petbattle] hide; show")
    for _, btn in ipairs(self.buttons) do btn:UpdateAction() end
end

M.OnEnable = function(self)
    if not LAB then
        ns:Print("Action bar: LibActionButton is missing. Restart the game (new files don't load with /reload).")
        return
    end
    if not ns.HasSecureSnippets then
        ns:Print("Action bar: secure snippets don't work on this client; Blizzard's bar stays.")
        return
    end
    local g = C.Group("ActionBarGroup", "BOTTOM")
    local mode = C.BarMode()
    if mode == "pad" then BuildPad(self, g)
    elseif mode == "stacked" then BuildStacked(self, g)
    else BuildPaged(self, g) end

    HideBlizzard()
    BuildPetBar(self, g)
    SetupExtra(self)
    BuildDismount(self)
    if ns.Pad then
        for _, b in ipairs(self.buttons) do ns.Pad.OwnKeys(b) end
        for _, b in ipairs(self.petButtons or {}) do ns.Pad.OwnKeys(b) end
        ns.Pad.OnChange(function()
            if self.pad then ReassignBindings(self) else UpdateKeys(self); PetKeys(self) end
        end)
    end
    ReassignBindings(self)
    UpdatePage(self)

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "UPDATE_BINDINGS", "PLAYER_REGEN_ENABLED", "ACTIONBAR_PAGE_CHANGED", "PLAYER_ENTERING_WORLD" }) do
        ev:RegisterEvent(e)
    end
    ev:SetScript("OnEvent", function(_, event)
        if event == "UPDATE_BINDINGS" then ReassignBindings(self)
        elseif event == "PLAYER_REGEN_ENABLED" then
            if self.pendingBindings then ReassignBindings(self) end
            if self.pendingExtra then PlaceExtra(self) end
        else UpdatePage(self) end
    end)
end
