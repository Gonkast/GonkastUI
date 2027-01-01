local _, ns = ...

local C = ns.Canvas
local Kit = ns.ActionBarKit
local NUM = Kit.NUM

local PET_NUM = 10
local PET_SIZE, PET_STEP, PET_GAP = 36, 38, 14
local PET_FRAME = "skin/04_square_frame"
local LIKE_X, LIKE_Y = 672, 836
local petAutocast

local function PetBox(i)
    if Kit.comb then
        local a, z = Kit.CombBox(1), Kit.CombBox(NUM)
        local c, r = (i - 1) % 5, math.floor((i - 1) / 5)
        return { x = z.x + z.w + 14 + c * 34, y = (a.y + z.y + z.h) / 2 - 32 + r * 34, w = 30, h = 30 }
    end
    if C.Like() then
        local first, e = C.Get("pet-1"), C.Get("pet-" .. i)
        if first and e then return { x = LIKE_X + e.x - first.x, y = LIKE_Y, w = e.w, h = e.h } end
    end
    if C.BarMode() == "stacked" then
        local a1 = C.Get("action-1")
        local cx = 960
        if a1 then local a8 = C.Get("action-" .. NUM) or a1; cx = (a1.x + a8.x + a8.w) / 2 end
        local left = cx - ((12 - 1) * 50 + 42) / 2 - 14 - (5 * 34 - 4)
        local top = (a1 and a1.y or 946) + 44
        local c, r = (i - 1) % 5, math.floor((i - 1) / 5)
        return { x = left + c * 34, y = top + r * 34, w = 30, h = 30 }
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

local STANCE_NUM = 10
local FIVE = 5

local function SmallBase(n, right)
    local a, b, last = PetBox(1), PetBox(2), PetBox(C.Like() and n or math.min(FIVE, PET_NUM))
    local s = { x = a.x, y = a.y, w = last.x + last.w - a.x, h = a.h, cw = a.w, ch = a.h, n = n, gap = b.x - a.x - a.w,
        tall = false, ax = 0, ay = 1, on = true }
    if not C.Like() then
        s.per, s.ax, s.ay, s.flush = FIVE, 1, 0, right
        s.h = 2 * a.h + s.gap
    end
    return s
end

local function Forms() return math.min(GetNumShapeshiftForms and GetNumShapeshiftForms() or 0, STANCE_NUM) end

Kit.BaseOf = {
    petbar = function() return SmallBase(PET_NUM) end,
    stancebar = function()
        local s = SmallBase(math.max(1, Forms()), true)
        s.fixed = true
        return s
    end,
}

local function PlaceSmall(b, bar, box)
    local ib = Kit.IconBox(box, PET_FRAME)
    C.Place(b, nil, bar, ib)
    C.Place(b.gkBack, nil, bar, ib)
    C.Place(b.gkOver, nil, bar, box)
end

local function ShowSmall(b, on)
    b:SetShown(on)
    b.gkBack:SetShown(on)
    b.gkOver:SetShown(on)
end

local function Drive(bar, show, on)
    show = on and show or "hide"
    if bar.gkShow == show then return end
    bar.gkShow = show
    RegisterStateDriver(bar, "visibility", show)
end

local function OwnGroup(g, name) return C.FreeBars() and C.Group(name, "BOTTOM") or g end

local function Sparkle(ring, on)
    if petAutocast then petAutocast[on and "AddActiveShine" or "RemoveActiveShine"](petAutocast, ring) end
    for _, spark in ipairs(ring.sparkles or {}) do spark:SetShown(on) end
end

local function AutoMark(b, can, on)
    local mark = b.AutoCastOverlay or b.AutoCastable
    if not mark then return end
    mark:SetShown(can)
    if b.AutoCastOverlay then return mark:ShowAutoCastEnabled(on) end
    local Play = can and on and AutoCastShine_AutoCastStart or AutoCastShine_AutoCastStop
    if b.AutoCastShine then Play(b.AutoCastShine) end
end

local function PetUpdate(b)
    local title, picture, token, active, can, on = GetPetActionInfo(b.id)
    if token then title, picture = _G[title], _G[picture] end
    b.isToken, b.tooltipName = token, title
    b.icon:SetTexture(picture)
    b.icon:SetShown(picture ~= nil)
    b.icon:SetDesaturated(picture ~= nil and not GetPetActionsUsable())
    b:SetChecked(active and true or false)
    AutoMark(b, can and true or false, on and true or false)
    local since, length, ready = GetPetActionCooldown(b.id)
    if b.cooldown then CooldownFrame_Set(b.cooldown, since, length, ready) end
end

local function PetUpdateAll(self)
    for _, b in ipairs(self.petButtons or {}) do pcall(PetUpdate, b) end
end

Kit.PetKeys = function(self)
    for i, b in ipairs(self.petButtons or {}) do
        if b.HotKey then b.HotKey:SetText(ns.Pad and ns.Pad.Key("BONUSACTIONBUTTON" .. i) or Kit.OwnKey("BONUSACTIONBUTTON" .. i, b:GetName())) end
    end
end

local function Swap(b, wanted)
    if not wanted or InCombatLockdown() then return end
    PickupPetAction(b.id)
    b:SetChecked(false)
    PetUpdate(b)
end

local function Loose()
    return IsModifiedClick("PICKUPACTION") or not (GetCVarBool and GetCVarBool("lockActionBars"))
end

local function MakePetButton(bar, i)
    local box = PetBox(i)
    local ib = Kit.IconBox(box, PET_FRAME)
    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.Place(bg, nil, bar, ib)
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    local b = CreateFrame("CheckButton", "GonkastUIPetButton" .. i, bar, "PetActionButtonTemplate")
    C.Place(b, nil, bar, ib)
    b:SetScript("OnEvent", nil)
    b:UnregisterAllEvents()
    b:SetID(i)
    b.id = i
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
    Kit.FitStateTextures(b)
    Kit.CrystalGlow(b)
    if b.cooldown then
        b.cooldown:ClearAllPoints()
        b.cooldown:SetAllPoints(b)
    end
    if b.AutoCastOverlay then b.AutoCastOverlay.ShowAutoCastEnabled = Sparkle end
    local over = CreateFrame("Frame", nil, bar)
    C.Place(over, nil, bar, box)
    over:SetFrameLevel(b:GetFrameLevel() + 3)
    local ft = over:CreateTexture(nil, "ARTWORK")
    ft:SetAllPoints(over)
    C.ApplyTexture(ft, PET_FRAME)
    b.gkOver, b.gkBack = over, bg
    Kit.PressPop(b, bg, over, ft, PET_FRAME)
    if b.HotKey then
        b.HotKey:SetParent(over)
        b.HotKey:SetDrawLayer("OVERLAY")
        b.HotKey:ClearAllPoints()
        b.HotKey:SetPoint("TOPRIGHT", over, "TOPRIGHT", -5, -4)
        b.HotKey:SetJustifyH("RIGHT")
        C.StyleText(b.HotKey, C.TEXT.small)
        C.Paint(b.HotKey, "text")
    end
    b:SetScript("OnDragStart", function() Swap(b, Loose()) end)
    b:SetScript("OnReceiveDrag", function() Swap(b, GetCursorInfo() == "petaction") end)
    return b
end

local PET_SHOW = "[petbattle][vehicleui][overridebar][possessbar] hide; [@pet,dead] hide; [pet] show; hide"

Kit.LayPet = function(self)
    local bar, s = self.petBar, self.Shape("petbar")
    if not (bar and s) or InCombatLockdown() then return end
    C.Place(bar, nil, bar:GetParent(), s)
    for i, b in pairs(self.petButtons) do
        if i <= s.n then PlaceSmall(b, bar, Kit.CellBox(s, i)) end
        ShowSmall(b, i <= s.n)
    end
    Drive(bar, self.revealed and "show" or PET_SHOW, s.on)
end

Kit.BuildPetBar = function(self, g)
    if not (_G.GetPetActionInfo and CreateFrame) then return end
    g = OwnGroup(g, "PetBarGroup")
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
    Drive(bar, PET_SHOW, true)
    if C.FreeBars() then Kit.LayPet(self) end
    if ns.Blizzard then
        ns.Blizzard.Hide("PetActionBar", "silent")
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

local PET_CLASS = { HUNTER = true, WARLOCK = true, DEATHKNIGHT = true, MAGE = true }

local function StanceBox(i, n)
    if Kit.comb or C.Like() then return PetBox(i) end
    if C.BarMode() == "stacked" then
        local row = math.floor((i - 1) / 5)
        local inRow = math.min(5, n - row * 5)
        return PetBox(row * 5 + 5 - inRow + (i - 1) % 5 + 1)
    end
    local p, a1, a8 = PetBox(1), C.Get("action-1"), C.Get("action-" .. NUM)
    local step = PetBox(2).x - p.x
    local cx = a1 and a8 and (a1.x + a8.x + a8.w) / 2 or 960
    return { x = cx - ((n - 1) * step + p.w) / 2 + (i - 1) * step, y = p.y, w = p.w, h = p.h }
end

local function StanceUpdate(b)
    local texture, active, castable = GetShapeshiftFormInfo(b:GetID())
    b.icon:SetTexture(texture)
    b.icon:SetDesaturated(not castable)
    b:SetChecked(false)
    b.gkOn:SetShown(active and true or false)
    local v = active and 1 or 0.7
    b.icon:SetVertexColor(v, v, v)
    if b.cooldown and GetShapeshiftFormCooldown then
        local start, duration = GetShapeshiftFormCooldown(b:GetID())
        b.cooldown:SetCooldown(start, duration)
    end
end

local function StanceUpdateAll(self)
    for i = 1, self.stanceCount or 0 do pcall(StanceUpdate, self.stanceButtons[i]) end
end

Kit.StanceKeys = function(self)
    for i, b in ipairs(self.stanceButtons or {}) do
        local cmd = "SHAPESHIFTBUTTON" .. i
        b.keyText:SetText(ns.Pad and ns.Pad.Key(cmd) or Kit.OwnKey(cmd, b:GetName()))
    end
end

Kit.GoldEdge = function(over, b)
    local on = CreateFrame("Frame", nil, over)
    on:SetAllPoints(over)
    local c = C.SELECT_COLOR
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = on:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(c[1], c[2], c[3], 0.95)
        t:SetPoint(e[1], b, e[1])
        t:SetPoint(e[2], b, e[2])
        if e[1]:sub(1, 3) == e[2]:sub(1, 3) then t:SetHeight(2) else t:SetWidth(2) end
    end
    on:Hide()
    return on
end

local function MakeStanceButton(bar, i)
    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    local b = CreateFrame("CheckButton", "GonkastUIStanceButton" .. i, bar, "ActionButtonTemplate, SecureActionButtonTemplate")
    b:SetID(i)
    b:SetAttribute("type", "spell")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.icon = b.icon or b:CreateTexture(nil, "ARTWORK")
    local nt = b:GetNormalTexture()
    if nt then nt:SetAlpha(0) end
    if b.SlotBackground then b.SlotBackground:SetAlpha(0) end
    if b.SlotArt then b.SlotArt:SetAlpha(0) end
    if b.IconMask and b.icon.RemoveMaskTexture then b.icon:RemoveMaskTexture(b.IconMask) end
    b.icon:ClearAllPoints()
    b.icon:SetAllPoints(b)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.icon:Show()
    Kit.FitStateTextures(b)
    Kit.CrystalGlow(b)
    if b.cooldown then
        b.cooldown:ClearAllPoints()
        b.cooldown:SetAllPoints(b)
    end
    local over = CreateFrame("Frame", nil, bar)
    over:SetFrameLevel(b:GetFrameLevel() + 3)
    local box = StanceBox(1, 1)
    over:SetSize(box.w, box.h)
    local ft = over:CreateTexture(nil, "ARTWORK")
    ft:SetAllPoints(over)
    C.ApplyTexture(ft, PET_FRAME)
    C.Shadow(over, over, PET_FRAME)
    C.InnerShadow(over, ft, PET_FRAME, "ARTWORK", -1)
    local on = Kit.GoldEdge(over, b)
    local key = over:CreateFontString(nil, "OVERLAY")
    C.StyleText(key, C.TEXT.small)
    C.Paint(key, "text")
    key:SetPoint("TOPRIGHT", over, "TOPRIGHT", -5, -4)
    key:SetJustifyH("RIGHT")
    if b.HotKey then b.HotKey:SetAlpha(0) end
    b.gkOver, b.gkBack, b.gkOn, b.keyText = over, bg, on, key
    b:SetScript("PostClick", function() b:SetChecked(false) end)
    Kit.PressPop(b, bg, over, ft, PET_FRAME)
    b:SetScript("OnEnter", function()
        if not GameTooltip then return end
        GameTooltip_SetDefaultAnchor(GameTooltip, b)
        GameTooltip:SetShapeshift(i)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return b
end

local STANCE_SHOW = "[petbattle][vehicleui][overridebar][possessbar] hide; [@pet,dead] show; [pet] hide; show"

Kit.PetBox, Kit.Forms, Kit.Drive, Kit.OwnGroup, Kit.STANCE_SHOW = PetBox, Forms, Drive, OwnGroup, STANCE_SHOW

local function StanceLayout(self)
    if InCombatLockdown() then self.pendingStances = true return end
    self.pendingStances = false
    local n = math.min(Forms(), #self.stanceButtons)
    self.stanceCount = n
    local bar = self.stanceBar
    local s = C.FreeBars() and self.Shape("stancebar")
    if s then
        C.Place(bar, nil, bar:GetParent(), s)
        Drive(bar, self.revealed and n > 0 and "show" or STANCE_SHOW, s.on)
    elseif n > 0 then
        local a, z = StanceBox(1, n), StanceBox(n, n)
        local x0, x1 = a.x, z.x + z.w
        if n > 5 and Kit.comb then x1 = StanceBox(5, n).x + a.w; x0 = a.x
        elseif n > 5 and C.BarMode() == "stacked" and not C.Like() then x1 = StanceBox(5, n).x + a.w; x0 = math.min(x0, StanceBox(6, n).x) end
        C.Place(bar, nil, bar:GetParent(), { x = x0, y = a.y, w = x1 - x0, h = z.y + z.h - a.y })
    end
    for i, b in ipairs(self.stanceButtons) do
        local shown = i <= n
        if shown then
            PlaceSmall(b, bar, s and Kit.CellBox(s, i) or StanceBox(i, n))
            local _, _, _, spell = GetShapeshiftFormInfo(i)
            b:SetAttribute("spell", spell)
        end
        ShowSmall(b, shown)
    end
    StanceUpdateAll(self)
end

Kit.LayStances = function(self)
    if self.stanceBar then StanceLayout(self) end
end

Kit.BuildStanceBar = function(self, g)
    local _, class = UnitClass("player")
    if PET_CLASS[class] or not (_G.GetNumShapeshiftForms and _G.GetShapeshiftFormInfo) then return end
    g = OwnGroup(g, "StanceBarGroup")
    local bar = CreateFrame("Frame", "GonkastUIStanceBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, StanceBox(1, 1))
    self.stanceBar, self.stanceButtons = bar, {}
    for i = 1, STANCE_NUM do
        local ok, b = pcall(MakeStanceButton, bar, i)
        if not ok then break end
        self.stanceButtons[i] = b
    end
    Drive(bar, STANCE_SHOW, true)
    if ns.Blizzard then
        ns.Blizzard.Hide("StanceBar", "silent")
        for i = 1, STANCE_NUM do ns.Blizzard.Hide("StanceButton" .. i, "alpha") end
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_SHAPESHIFT_FORMS", "UPDATE_SHAPESHIFT_FORM",
                         "UPDATE_SHAPESHIFT_USABLE", "UPDATE_SHAPESHIFT_COOLDOWN", "PLAYER_REGEN_ENABLED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_ENTERING_WORLD" or event == "UPDATE_SHAPESHIFT_FORMS"
            or (event == "PLAYER_REGEN_ENABLED" and self.pendingStances) then
            StanceLayout(self)
        else StanceUpdateAll(self) end
    end)
    StanceLayout(self)
end
