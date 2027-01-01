local _, ns = ...

local M = ns:NewModule("PlateHUD")
M.label = "Nameplate layout (your frame follows you, the target's on its nameplate)"
M.standDowns = { "MyCustomFrames" }
M.defaults = { profile = { damageText = true, textSize = 1, myIcons = 1, targetIcons = 1 } }

local C = ns.Canvas
local API = ns.API
local pcall = pcall

local CAST_K = 0.8
local ME_X, ME_TOP = 1083, 769
local IT_X, IT_BOTTOM = 837, 915
local CAST_Y = 893
local PET = { x = 800, y = 792, w = 78 }
local MODEL_W, MODEL_H, PET_CAM = 0.9, 0.82, 1.35
PET.h = PET.w * 87 / 76

local ZOOM, FEET, TRAVEL, SIDE = 7, 0.25, 0.65, 0.15
local FAR_SIDE, SHORTEST, SHOULDER = 2.2, 0.55, 1.2
local SMOOTH = 10
local RACE = {
    Gnome = 0.55, Mechagnome = 0.55, Goblin = 0.62, Vulpera = 0.62, Dwarf = 0.78, DarkIronDwarf = 0.78,
    EarthenDwarf = 0.78, Scourge = 0.95, Orc = 1.05, MagharOrc = 1.05, Pandaren = 1.1, NightElf = 1.12,
    Nightborne = 1.12, Draenei = 1.15, LightforgedDraenei = 1.15, Worgen = 1.15, Troll = 1.15, Tauren = 1.15,
    HighmountainTauren = 1.15, KulTiran = 1.2, Dracthyr = 1.2, ZandalariTroll = 1.25,
}
local REACH = {
    Human = { 1.26, 1.458 }, Dwarf = { 1.15, 1.428 }, NightElf = { 1.2, 1.38 }, Gnome = { 1.392, 1.403 }, Worgen = { 0.936, 1.182 },
    Orc = { 0.975, 1.229 }, MagharOrc = { 1, 1.229 }, Tauren = { 0.9, 1.1 }, Troll = { 0.98, 1.25 }, Goblin = { 1.31, 1.3 },
    Vulpera = { 1.21, 1.21 }, Draenei = { 0.962, 1.28 }, VoidElf = { 1.337, 1.41 }, LightforgedDraenei = { 0.965, 1.28 },
    DarkIronDwarf = { 1.14, 1.45 }, EarthenDwarf = { 1.15, 1.428 }, KulTiran = { 0.999, 1.2 }, Mechagnome = { 1.421, 1.453 },
    Scourge = { 1.22, 1.362 }, BloodElf = { 1.337, 1.41 }, Nightborne = { 1.198, 1.267 }, HighmountainTauren = { 0.9, 1.1 },
    ZandalariTroll = { 1.046, 1.077 }, Pandaren = { 0.95, 1.07 }, Dracthyr = { 0.721, 0.721 },
}
local FORM_REACH, MOUNT_REACH = { [16] = 0.758 }, 6
local FORM = { [1] = 0.7, [3] = 0.8, [4] = 0.7, [5] = 0.9, [16] = 0.65, [27] = 0.8, [29] = 0.8 }
local MOUNTED = 1.35

local function ActionCombat()
    local ac = ns:GetModule("ActionCombat", true)
    return ac and ac.Active() or false
end
local function UnitFrames() return ns:GetModule("UnitFrames", true) end

local tall, shoulder, reach = 1, 0, 1
local function ReadBody()
    local ok, _, race = pcall(UnitRace, "player")
    race = ok and API.IsSafeString(race) and race or nil
    tall = RACE[race or ""] or 1
    local okS, sex = pcall(UnitSex or function() end, "player")
    local r = REACH[race or ""]
    reach = r and r[okS and API.IsSafeNumber(sex) and sex == 3 and 2 or 1] or 1
    local okF, form = pcall(GetShapeshiftFormID or function() end)
    if okF and API.IsSafeNumber(form) and FORM[form] then tall, reach = FORM[form], FORM_REACH[form] or 1 end
    if IsMounted and IsMounted() then tall, reach = tall + MOUNTED - 1, MOUNT_REACH end
end
local function ReadShoulder()
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    shoulder = tonumber(get and get("test_cameraOverShoulder")) or 0
end

local function Floor()
    local bar, uf, cast = C.Get("action-1"), UnitFrames(), C.Get("player-cast")
    return 1080 - (bar and bar.y or 944) + (C.BarMode() == "stacked" and 8 or 0)
        + (CAST_Y - ME_TOP) * (uf and uf.PLATE_K or 1) + (cast and cast.h or 44) * CAST_K
end

local function Travel(near, body, side, h, floor)
    local y = FEET * body * (near >= 1 and near or 1 - TRAVEL * (1 - near))
    return -SIDE * side * math.min(near, FAR_SIDE) * h, math.min(y * h, h / 2 - floor)
end

M.ClearBelow = function(right)
    local root, uf, p = C.Root(), UnitFrames(), C.Get("player-portrait")
    local w, h, k, floor = root:GetWidth(), root:GetHeight(), uf and uf.PLATE_K or 1, Floor()
    local edge = (math.min(p and p.x or 895, PET.x) - ME_X) * k
    local need = floor
    ReadShoulder()
    local r = REACH[select(2, UnitRace("player")) or ""]
    local side = math.max(SHOULDER, shoulder) / math.min(1, r and r[1] or 1)
    for i = 1, 45 do
        local x, y = Travel(i * 0.05, SHORTEST, side, h, floor)
        if w / 2 + x + edge < right then need = math.max(need, h / 2 - y) end
    end
    return need
end

local function Near()
    local ok, zoom = pcall(GetCameraZoom)
    zoom = ok and API.IsSafeNumber(zoom) and math.max(zoom, 0.5) or ZOOM
    return ZOOM / zoom
end

local function Spot(self)
    return Travel(Near(), tall, shoulder / reach, C.Root():GetHeight(), self.floor)
end

local PIVOT, HALF = 0.1625, 0.127
M.ReadBody = function() ReadBody(); ReadShoulder() end
M.ReadShoulder = ReadShoulder
M.Body = function()
    local h, near = C.Root():GetHeight(), math.min(Near(), FAR_SIDE)
    local x, feet = Travel(near, tall, shoulder / reach, h, -h)
    if C.Drawn() ~= "plates" then feet = PIVOT * near * tall * h end
    return x, feet, HALF * near * tall * h
end

local K = 1

local function PlaceCast(name, pre, owner)
    local g, e = _G["GonkastUI" .. name], C.Get(pre)
    if not (g and e) then return end
    C.Recast(g, function() g:SetScale(CAST_K) end)
    return C.Attach(g, function()
        local o, x, y = owner()
        if not o then return end
        local k = o:GetScale() / CAST_K
        return "TOPLEFT", o, "TOPLEFT", x * k - (e.x + e.w / 2), -(y * k - e.y)
    end)
end

local function Mark(uf, owner, x, y, size)
    local s = size or 26
    local tex = uf.ClassLayer(owner)
    C.Place(tex, nil, nil, { x = x - s / 2, y = y - s / 2, w = s, h = s })
    tex:SetTexture(C.RAID_ICONS)
    return tex
end

local function BuildReserve(self, uf)
    local e = C.Get("boss-1-health")
    if not e then return end
    local g = C.Group("TargetReserveGroup", "TOP")
    local b = uf.Visual("GonkastUITargetReserve", g, "target", uf.Box({ "boss-1-health" }))
    b:Hide()
    local u = { button = b, unit = "target", group = g }
    uf.BossPieces(u, "boss-1")
    u.select = nil
    u.mark = Mark(uf, b, e.x - 12, e.y + e.h / 2)
    self.reserve = u
    C.Attach(g, function()
        local boss = uf.bossBar and uf.bossBar.frame
        local y = 70 + (boss and boss:IsShown() and 78 or 0)
        return "TOPLEFT", C.Root(), "TOP", -(e.x + e.w / 2), e.y - y
    end)
    b:SetScript("OnEvent", function() if b:IsShown() then uf.UpdateBoss(u) end end)
    for _, ev in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE", "UNIT_FACTION" }) do
        pcall(b.RegisterUnitEvent, b, ev, "target")
    end
end

local NUMBERS = 0.82
local HELP, CONTROL = { x = 643, y = 846 }, { x = 1033, y = 865 }
local BUFFS, DEBUFFS = { x = 1279, y = 808 }, { x = 1035, y = 794 }
local function BuildAuras(self, uf)
    local au = ns:GetModule("Auras", true)
    if not (au and au:IsEnabled() and au.CreateStrips) then return end
    local p = au.db.profile
    local function Strips(...)
        local ok, s = xpcall(au.CreateStrips, geterrorhandler(), ...)
        return ok and s or nil
    end
    local list = {}
    if p.playerBuffs ~= false then
        list[1] = { set = "buffs", x = BUFFS.x, y = BUFFS.y, side = "LEFT", down = true, low = true, gap = 6, per = 3, size = 24, max = 6 }
    end
    if p.playerDebuffs ~= false then
        list[#list + 1] = { set = "debuffs", x = DEBUFFS.x, y = DEBUFFS.y, side = "LEFT", low = true, gap = 5, per = 3, size = 24, max = 3 }
    end
    if #list > 0 then
        local s = Strips(uf.player.button, list, 1 / K)
        if s then
            s.Set("player")
            self.mine = s
            local f = uf.player.button
            local function Hot(x, y, h)
                local hot = CreateFrame("Frame", nil, f)
                hot:SetPoint("TOPLEFT", f, "TOPLEFT", x - f.canvasX, -(y - f.canvasY))
                hot:SetSize(84, h)
                hot:EnableMouse(false)
                hot.Scale = function(k)
                    hot:SetSize(84 * k, h * k)
                    if y < DEBUFFS.y then hot:SetPoint("TOPLEFT", f, "TOPLEFT", x - f.canvasX, -(DEBUFFS.y - h * k - f.canvasY)) end
                end
                return hot
            end
            self.auraHot = Hot(BUFFS.x, BUFFS.y, 54)
            self.debuffHot = Hot(DEBUFFS.x, DEBUFFS.y - 24, 24)
        end
    end
    local tip = "ANCHOR_CURSOR_RIGHT"
    local harm = p.targetDebuffs ~= false
    list = {}
    if harm then
        list[1] = { set = "own", x = 665, y = 772, side = "LEFT", low = NUMBERS, gap = 6, per = 6, size = 30, tooltip = tip }
        list[2] = { set = "control", x = CONTROL.x, y = CONTROL.y, side = "LEFT", low = NUMBERS, per = 2, size = 42, tooltip = tip }
    end
    if p.targetBuffs ~= false then
        list[#list + 1] = { set = "help", x = HELP.x, y = HELP.y, side = "RIGHT", low = NUMBERS, gap = 6, per = 3, size = 30, tooltip = tip }
    end
    if #list > 0 then self.auras = Strips(uf.target.button, list, 1 / K) end
    local r, e = self.reserve, C.Get("boss-1-health")
    list = {}
    if r and harm then
        list[1] = { set = "awayHarm", x = e.x + 14, y = e.y + e.h + 26, side = "LEFT", low = NUMBERS, gap = 5, per = 6, size = 24 }
    end
    if r and p.targetBuffs ~= false then
        list[#list + 1] = { set = "awayHelp", x = e.x - 30, y = e.y + e.h / 2 - 12, side = "RIGHT", down = true, low = NUMBERS, gap = 6, per = 3, size = 24 }
    end
    if #list > 0 then
        local host = CreateFrame("Frame", nil, r.group)
        host:SetAllPoints(r.button)
        host.canvasX, host.canvasY = r.button.canvasX, r.button.canvasY
        r.auras = Strips(host, list)
    end
end

local function IconSize(v) return math.max(0.7, math.min(1.6, tonumber(v) or 1)) end
M.ApplyIconSize = function(self)
    local p = self.db.profile
    local mine, theirs = IconSize(p.myIcons), IconSize(p.targetIcons)
    if self.mine then
        self.mine.Scale(mine)
        for _, hot in ipairs({ self.auraHot, self.debuffHot }) do hot.Scale(self.mine.k or 1) end
    end
    if self.auras then self.auras.Scale(theirs) end
    if self.reserve and self.reserve.auras then self.reserve.auras.Scale(theirs) end
end

M.SetIconSize = function(self, key, v)
    self.db.profile[key] = v
    self:ApplyIconSize()
end

local function BuildPet(self, uf)
    local b = uf.player.button
    local f = CreateFrame("Frame", "GonkastUIPetPortrait", b)
    C.Place(f, nil, b, PET)
    f:SetFrameLevel(b:GetFrameLevel() + 8)
    local _, _, _, _, _, info = C.Texture("skin/hex_frame")
    local r = info and info.rect or { x = 0.1653, y = 0.1657, w = 0.6694, h = 0.6661 }
    local inner = { x = PET.x + r.x * PET.w - 1, y = PET.y + r.y * PET.h - 1, w = r.w * PET.w + 2, h = r.h * PET.h + 2 }
    local mask = f:CreateMaskTexture()
    mask:SetTexture(C.SkinFile("hexagon"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    C.Place(mask, nil, f, inner)
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetColorTexture(0.07, 0.07, 0.07, 1)
    C.Place(bg, nil, f, inner)
    bg:AddMaskTexture(mask)
    local face = f:CreateTexture(nil, "BORDER", nil, 1)
    C.Place(face, nil, f, inner)
    face:AddMaskTexture(mask)
    face:Hide()
    local mw, mh = inner.w * MODEL_W, inner.h * MODEL_H
    local model = CreateFrame("PlayerModel", nil, f)
    C.Place(model, nil, f, { x = inner.x + (inner.w - mw) / 2, y = inner.y + (inner.h - mh) / 2, w = mw, h = mh })
    model:SetFrameLevel(f:GetFrameLevel() + 1)
    local function Aim()
        local set = uf.db and uf.db.profile or {}
        pcall(model.SetPortraitZoom, model, 1)
        pcall(model.SetCamDistanceScale, model, (set.portraitZoom or 1.2) * PET_CAM)
        pcall(model.SetPosition, model, 0, 0, set.portraitY or 0)
    end
    pcall(model.HookScript, model, "OnModelLoaded", function() Aim(); C_Timer.After(0, Aim) end)
    local top = CreateFrame("Frame", nil, f)
    top:SetAllPoints(f)
    top:SetFrameLevel(f:GetFrameLevel() + 2)
    top.canvasX, top.canvasY = f.canvasX, f.canvasY
    local veil = top:CreateTexture(nil, "BACKGROUND")
    veil:SetTexture(C.SkinFile("fx\\hex_veil"))
    veil:SetVertexColor(0.07, 0.07, 0.07, 1)
    C.Place(veil, nil, top, inner)
    local frame = top:CreateTexture(nil, "ARTWORK")
    C.ApplyTexture(frame, "skin/hex_frame")
    frame:SetAllPoints(top)
    C.Shadow(f, frame, "skin/hex_frame")
    local pct = top:CreateFontString(nil, "OVERLAY")
    C.StyleText(pct, C.TEXT.small)
    C.Paint(pct, "text")
    C.TextScale(pct, 1 / K)
    pct:SetPoint("TOP", f, "BOTTOM", 0, 2)
    f.mood = uf.PetMood(f, PET.x + PET.w * 0.92, PET.y + PET.h * 0.74, 38, top:GetFrameLevel() + 2)
    local function Update()
        local has = UnitExists("pet") and true or false
        f:SetShown(has)
        if not has then return end
        API.SetHealthText(pct, "pet", "percent")
        pcall(SetPortraitTexture, face, "pet")
        face:Hide()
        if not model.__gonkFaded then model:Show() end
        pcall(model.ClearModel, model)
        pcall(model.SetUnit, model, "pet")
        Aim()
        local ask = (f.asked or 0) + 1
        f.asked = ask
        C_Timer.After(0.6, function()
            if f.asked ~= ask or not UnitExists("pet") then return end
            local ok, id = pcall(model.GetModelFileID, model)
            if ok and not ns.API.IsSecret(id) and (id == nil or id == 0) then
                model:Hide()
                model.__gonkFlat = true
                face:Show()
            else
                model.__gonkFlat = nil
            end
        end)
    end
    f:HookScript("OnShow", function() C_Timer.After(0, function() if f:IsVisible() then Update() end end) end)
    local ev = CreateFrame("Frame", nil, b)
    pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
    pcall(ev.RegisterUnitEvent, ev, "UNIT_PET", "player")
    for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED", "UNIT_NAME_UPDATE" }) do
        pcall(ev.RegisterUnitEvent, ev, e, "pet")
    end
    ev:SetScript("OnEvent", function(_, event)
        if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
            API.SetHealthText(pct, "pet", "percent")
        else Update() end
    end)
    Update()
    self.pet = { frame = f, face = face, model = model, veil = veil, text = pct, Update = Update }
    return f
end

local function BuildMenu()
    local b = CreateFrame("Button", "GonkastUITargetMenu", UIParent, "SecureActionButtonTemplate")
    b:SetSize(1, 1)
    b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    b:EnableMouse(false)
    b:RegisterForClicks("AnyDown", "AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("unit", "target")
    b:SetAttribute("*type2", "togglemenu")
    if RegisterAttributeDriver then RegisterAttributeDriver(b, "unit", "[@target,exists] target; player") end
    if not ActionCombat() then SetOverrideBindingClick(b, false, "ALT-BUTTON2", "GonkastUITargetMenu", "RightButton") end
end

local function Looking() return IsMouselooking ~= nil and IsMouselooking() end
local QUICK = 0.35
local zones, hoverMenu = {}, nil
local caught, pressed, opened = false, nil, 0
local function Release()
    if not caught or not hoverMenu or InCombatLockdown() then return end
    caught = false
    ClearOverrideBindings(hoverMenu)
end
local function Grab(z)
    if caught == z or not hoverMenu or InCombatLockdown() or Looking() then return end
    if caught then ClearOverrideBindings(hoverMenu) end
    caught = z
    hoverMenu:SetAttribute("unit", z.unit)
    SetOverrideBindingClick(hoverMenu, true, "BUTTON2", "GonkastUIHoverMenu", "RightButton")
end
local function Hover(owner, unit, onPlate)
    local z = { owner = owner, unit = unit, onPlate = onPlate }
    zones[#zones + 1] = z
    if not onPlate then return end
    local h = CreateFrame("Frame", nil, owner)
    h:SetAllPoints(owner)
    h:SetFrameLevel(owner:GetFrameLevel() + 20)
    local function Leave()
        z.inside = false
        if caught == z then Release() end
    end
    h:SetScript("OnEnter", function() z.inside = true; Grab(z) end)
    h:SetScript("OnLeave", Leave)
    h:SetScript("OnHide", Leave)
    h.__gonkHot = true
    z.hot = h
end
local function Catch(on)
    for _, z in ipairs(zones) do
        if z.hot then
            z.hot:EnableMouse(on)
            if on then z.hot:SetMouseClickEnabled(false) else z.inside = false end
        end
    end
end
local function Free()
    local foci = GetMouseFoci and GetMouseFoci()
    local f = foci and foci[1]
    return f == nil or f == WorldFrame or f.__gonkHot == true
end
local function Under()
    for _, z in ipairs(zones) do
        if z.inside then return z end
    end
    if not Free() then return end
    for _, z in ipairs(zones) do
        if not z.onPlate and z.owner:IsVisible() and z.owner:GetEffectiveAlpha() > 0.05 then
            local ok, over = pcall(z.owner.IsMouseOver, z.owner)
            if ok and over then return z end
        end
    end
end
local function Poll()
    if InCombatLockdown() then return end
    local z = not Looking() and Under()
    if z then Grab(z) else Release() end
end
local function Press(button)
    pressed = nil
    if button ~= "RightButton" or not (caught and caught.onPlate) or InCombatLockdown() then return end
    pressed = { zone = caught, at = GetTime() }
end
local function Lift(button)
    if button ~= "RightButton" or not pressed then return end
    local p = pressed
    pressed = nil
    if GetTime() - p.at > QUICK then return end
    C_Timer.After(0.05, function()
        if opened >= p.at - 0.05 or InCombatLockdown() then return end
        hoverMenu:SetAttribute("unit", p.zone.unit)
        hoverMenu:Click("RightButton", true)
    end)
end
local function BuildHoverMenu()
    local b = CreateFrame("Button", "GonkastUIHoverMenu", UIParent, "SecureUnitButtonTemplate")
    b:SetSize(1, 1)
    b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    b:EnableMouse(false)
    b:RegisterForClicks("AnyDown")
    b:SetAttribute("*type2", "togglemenu")
    b:SetScript("PostClick", function() opened = GetTime() end)
    hoverMenu = b
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP" }) do
        ev:RegisterEvent(e)
    end
    ev:SetScript("OnEvent", function(_, event, button)
        if event == "GLOBAL_MOUSE_DOWN" then Press(button)
        elseif event == "GLOBAL_MOUSE_UP" then Lift(button)
        elseif event == "PLAYER_REGEN_ENABLED" then Catch(true) M:ApplyIconSize()
        else
            caught, pressed = false, nil
            ClearOverrideBindings(b)
            Catch(false)
        end
    end)
    local t = 0
    ev:SetScript("OnUpdate", function(_, el)
        t = t + el
        if t < 0.05 then return end
        t = 0
        Poll()
    end)
    Catch(true)
end

local function TargetPlate()
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
    local np = C_NamePlate.GetNamePlateForUnit("target", true)
    if not np or np:IsForbidden() then return end
    local f = np.__gonk
    if not (f and f.unit) then return end
    local behind = C_NamePlateManager and C_NamePlateManager.IsNamePlateUnitBehindCamera
    if behind and API.SafeBool(behind, f.unit) then return end
    return np, f
end

local TIP_GAP = 10
local tip
local function Holds(np, rel)
    if not np then return false end
    local u = np.UnitFrame
    local soft = u and u.SoftTargetFrame
    return rel == np or u ~= nil and rel == u or soft ~= nil and rel == soft.Icon
end
local function PlaceTip(self)
    if not tip then return end
    local on = self.mode == "plate" and Holds(self.np, tip.rel)
    if on == tip.moved then return end
    tip.moved = on
    tip.busy = true
    GameTooltip:ClearAllPoints()
    if on then
        local out = GameTooltip.__gonkOut
        GameTooltip:SetPoint("LEFT", self.tipSpot, "RIGHT", TIP_GAP + (out and out.x or 0), 0)
    else
        GameTooltip:SetPoint(tip.point, tip.rel, tip.to, tip.x, tip.y)
    end
    tip.busy = false
end
local function BuildTip(self, uf)
    local b, e = uf.target.button, C.Get("player-portrait")
    if not (e and GameTooltip) then return end
    local spot = CreateFrame("Frame", nil, b)
    C.Place(spot, nil, b, e)
    self.tipSpot = spot
    hooksecurefunc(GameTooltip, "ClearAllPoints", function()
        if not (tip and tip.busy) then tip = nil end
    end)
    hooksecurefunc(GameTooltip, "SetPoint", function(_, point, rel, to, x, y)
        if tip and tip.busy then return end
        tip = nil
        if type(rel) ~= "table" then return end
        tip = { point = point, rel = rel, to = to, x = x, y = y, moved = false }
        PlaceTip(self)
    end)
end

local function Testing()
    local test, edit = ns:GetModule("TestMode", true), ns:GetModule("EditMode", true)
    return (test and test.scene or edit and edit.active) and true or false
end

local function UpdateMarks(self, uf)
    local shown = false
    for _, tex in ipairs({ self.mark or false, self.reserve and self.reserve.mark or false }) do
        if tex and C.PaintRaidMark(tex, "target") then shown = true end
    end
    if uf and uf.target and uf.target.faction then
        C.FadeWithShadow(uf.target.faction, shown and 0 or 1)
    end
end

local STACK_PAD, STACK_TOP, STACK_BOTTOM, STACK_AURA = 12, 10, 10, 4

local function BuildStackBox(self, uf)
    local b = uf.target.button
    local w, h = b:GetSize()
    if not (w and h and w > 1 and h > 1) then return end
    local pad = CreateFrame("Frame", nil, b)
    pad:EnableMouse(false)
    C.Place(pad, nil, b, { x = b.canvasX - STACK_PAD, y = b.canvasY - STACK_TOP,
        w = w + STACK_PAD * 2, h = h + STACK_TOP + STACK_BOTTOM })
    self.stackPad = pad
end

local function StackBox(self, np)
    if not self.stackPad then return end
    local box = np.__gonkStack
    if not box then
        box = CreateFrame("Frame", nil, np)
        box:EnableMouse(false)
        local tex = box:CreateTexture(nil, "BACKGROUND")
        tex:SetColorTexture(0, 0, 0, 0)
        tex:SetAllPoints(box)
        for _, set in ipairs(self.auras and { "own", "help", "control" } or {}) do
            local c = self.auras[set]
            if c then
                local t = box:CreateTexture(nil, "BACKGROUND")
                t:SetColorTexture(0, 0, 0, 0)
                pcall(t.SetPoint, t, "TOPLEFT", c, "TOPLEFT", -STACK_AURA, STACK_AURA)
                pcall(t.SetPoint, t, "BOTTOMRIGHT", c, "BOTTOMRIGHT", STACK_AURA, 0)
            end
        end
        np.__gonkStack = box
    end
    box:ClearAllPoints()
    box:SetAllPoints(self.stackPad)
    box:Show()
    return box
end

local GAP, CLOSE, SETTLE = 64, 10, 0.4
local INSET, RADIAL, BEHIND = "nameplateBottomInset", "nameplateTargetRadialPosition", "nameplateTargetBehindMaxDistance"
local TEXT_SCALE, TEXT_SMALL = "0.55", "0.35"
local DAMAGE_TEXT = "floatingCombatTextCombatDamage_v2"
local TEXT_RISE = { WorldTextScreenY_v2 = "0.07", WorldTextCritScreenY_v2 = "0.085" }
local TOP_INSET = { nameplateTopInset = "0.12", nameplateOtherTopInset = "0.12", nameplateLargeTopInset = "0.12" }

local function ReadCVar(name)
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    local ok, v = pcall(get, name)
    return ok and v or nil
end

local function WriteCVar(name, val)
    local set = (C_CVar and C_CVar.SetCVar) or SetCVar
    local saved = ns.db.global.plateCVars or {}
    ns.db.global.plateCVars = saved
    local cur = ReadCVar(name)
    if cur == nil then return end
    if saved[name] == nil then saved[name] = cur end
    if cur ~= val then pcall(set, name, val) end
end

local function ReturnCVars()
    local saved = ns.db.global.plateCVars
    if not saved or InCombatLockdown() then return end
    local set = (C_CVar and C_CVar.SetCVar) or SetCVar
    for name, val in pairs(saved) do pcall(set, name, val) end
    ns.db.global.plateCVars = nil
end

local function TextCVar()
    if ReadCVar("WorldTextScale_v2") then return "WorldTextScale_v2" end
    if ReadCVar("WorldTextScale") then return "WorldTextScale" end
end

M.TextOn = function() return M.db.profile.damageText ~= false end

local function ScaleText(self)
    if not M.TextOn() then return end
    local name = TextCVar()
    if name and M.db.profile.smallText == false then
        local saved = ns.db.global.plateCVars
        if saved and saved[name] ~= nil then
            pcall((C_CVar and C_CVar.SetCVar) or SetCVar, name, saved[name])
            saved[name] = nil
        end
    elseif name then WriteCVar(name, self.combatTextFailed and TEXT_SCALE or TEXT_SMALL) end
end

local function Bounds(self, np)
    if not (np and np.SetStackingBoundsFrame) or np:IsForbidden() then return end
    local frame = (np == self.np and self.mode == "plate") and StackBox(self, np) or np.__gonkPad or np.__gonk
    if np.__gonkStack and frame ~= np.__gonkStack then np.__gonkStack:Hide() end
    if frame then pcall(np.SetStackingBoundsFrame, np, frame) end
end

local function WantInset(self)
    local saved = ns.db.global.plateCVars
    local first = saved and saved[INSET] or ReadCVar(INSET)
    local base = tonumber(first)
    if not base then return end
    local ok, zoom = pcall(GetCameraZoom)
    if not (ok and API.IsSafeNumber(zoom)) or zoom > CLOSE then return first end
    local h = C.Root():GetHeight()
    local need = (h / 2 - self.y - (self.player.moveY or 0) + GAP) / h
    need = math.ceil(math.max(0, math.min(0.5, need)) * 50) / 50
    local unit = base > 1 and 100 or 1
    if need * unit <= base then return first end
    return string.format("%.2f", need * unit)
end

local function Separate(self, el)
    if InCombatLockdown() then return end
    local want = WantInset(self)
    if want ~= self.inset then
        self.inset, self.insetWait = want, SETTLE
    elseif self.insetWait then
        self.insetWait = self.insetWait - el
        if self.insetWait > 0 then return end
        self.insetWait = nil
        if want then WriteCVar(INSET, want) end
        WriteCVar(RADIAL, "0")
        WriteCVar(BEHIND, "0")
        ScaleText(self)
        if M.TextOn() then for name, val in pairs(TEXT_RISE) do WriteCVar(name, val) end end
        for name, val in pairs(TOP_INSET) do
            local cur = tonumber(ReadCVar(name))
            if cur and (cur < 0 or cur < tonumber(val)) then WriteCVar(name, val) end
        end
        if self.combatTextFailed then self:ReturnDamageText()
        elseif self.combatText and M.TextOn() then WriteCVar(DAMAGE_TEXT, "0") end
    end
end

M.ReturnDamageText = function(self)
    local saved = ns.db.global.plateCVars
    local was = saved and saved[DAMAGE_TEXT]
    if was and not InCombatLockdown() then WriteCVar(DAMAGE_TEXT, was) end
end

local function GiveTextBack()
    local saved = ns.db.global.plateCVars
    local set = (C_CVar and C_CVar.SetCVar) or SetCVar
    local names = { DAMAGE_TEXT, TextCVar() }
    for name in pairs(TEXT_RISE) do names[#names + 1] = name end
    for _, name in ipairs(names) do
        if saved and saved[name] ~= nil then
            pcall(set, name, saved[name])
            saved[name] = nil
        end
    end
    if ReadCVar(DAMAGE_TEXT) == "0" then pcall(set, DAMAGE_TEXT, "1") end
end

local textWait
local function SwitchText()
    if InCombatLockdown() then
        if not textWait then
            textWait = CreateFrame("Frame")
            textWait:SetScript("OnEvent", function(f)
                f:UnregisterAllEvents()
                SwitchText()
            end)
        end
        textWait:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    if not M.TextOn() then return GiveTextBack() end
    ScaleText(M)
    if not (M.combatText or M.plateText) then return end
    if M.combatTextFailed then M:ReturnDamageText() else WriteCVar(DAMAGE_TEXT, "0") end
    if M.built then for name, val in pairs(TEXT_RISE) do WriteCVar(name, val) end end
end

M.SetDamageText = function(self, on)
    self.db.profile.damageText = on and true or false
    if self.ClearText then self.ClearText() end
    SwitchText()
end

M.SetSmallText = function(self, on)
    self.db.profile.smallText = on and true or false
    if M.TextOn() then SwitchText() end
end

M.Check = function(self, again)
    local uf = UnitFrames()
    if not (self.built and uf and uf.target) then return end
    local np, f
    local exists, away = UnitExists("target"), false
    local mode = Testing() and "demo" or nil
    if not mode and exists then
        np, f = TargetPlate()
        mode = np and "plate" or "reserve"
        if mode == "reserve" then
            local boss, me = uf.bossBar, API.SafeBool(UnitIsUnit, "target", "player")
            if me or boss and boss.frame:IsShown() and boss.unit and API.SafeBool(UnitIsUnit, "target", boss.unit) then mode = "none" end
            away = not me
        end
    end
    local bossOn = uf.bossBar and uf.bossBar.frame:IsShown() or false
    if not again and mode == self.mode and np == self.np and exists == self.exists and bossOn == self.bossOn then return end
    local old = self.np
    self.mode, self.np, self.exists, self.bossOn = mode, np, exists, bossOn
    if old ~= np then Bounds(self, old) end
    Bounds(self, np)

    local names = ns:GetModule("NamePlates", true)
    if names and names.Cover then names:Cover(f) end
    self.placeTarget()
    uf.target.button:SetShown(exists and (mode == "plate" or mode == "demo"))
    PlaceTip(self)
    if self.auras then self.auras.Set(exists and (mode == "plate" or mode == "demo") and "target" or nil) end
    local r = self.reserve
    if r then
        r.group.place()
        r.button:SetShown(mode == "reserve")
        if r.auras then r.auras.Set(away and "target" or nil) end
        if mode == "reserve" then uf.UpdateBoss(r) end
    end
    if self.placeTargetCast then self.placeTargetCast() end
    UpdateMarks(self, uf)
    local cb = ns:GetModule("CastBar", true)
    if exists and cb and cb:IsEnabled() and cb.OverHealth() and not Testing() then cb:Refresh() end
end

local function PlainText(self)
    if self.plateText or not self.BuildPlateText then return end
    if not pcall(self.BuildPlateText, self) or not self.plateText then return end
    local function Apply()
        if InCombatLockdown() or not M.TextOn() then return end
        if self.combatTextFailed then self:ReturnDamageText() else WriteCVar(DAMAGE_TEXT, "0") end
        ScaleText(self)
    end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LOGOUT")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_LOGOUT" then ReturnCVars() else Apply() end
    end)
    self.applyText = Apply
    Apply()
end

M.GiveBack = function() ReturnCVars() end

M.OnEnable = function(self)
    if C.Layout() ~= "plates" then ReturnCVars() return PlainText(self) end
    if self.built then return end
    local uf = UnitFrames()
    local pg, tg = _G.GonkastUIPlayerGroup, _G.GonkastUICornerTargetGroup
    if not (uf and uf:IsEnabled() and uf.player and uf.target and pg and tg) then return end
    self.built = true
    K = uf.PLATE_K
    self.player, self.target = pg, tg

    self.floor = Floor()

    for _, g in ipairs({ pg, tg }) do C.Recast(g, function() g:SetScale(K) end) end
    tg:SetClampedToScreen(true)
    tg:SetClampRectInsets(0, 0, -36, 0)
    ReadBody(); ReadShoulder()
    self.x, self.y = Spot(self)
    local face = C.Get("player-portrait")
    face = face and face.x + face.w / 2 or ME_X
    local function Middle() return uf.player.down and face or ME_X end
    self.middle = Middle()
    local placeMe = C.Attach(pg, function()
        return "TOPLEFT", C.Root(), "CENTER", self.x / K - self.middle, ME_TOP - self.y / K
    end)
    self.placeTarget = C.Attach(tg, function()
        if self.np then return "TOPLEFT", self.np, "BOTTOM", -IT_X, IT_BOTTOM end
        return "TOPLEFT", C.Root(), "CENTER", 150 / K - IT_X, 120 / K + IT_BOTTOM
    end)
    local pf = C.Get("player-faction")
    self.mark = Mark(uf, uf.target.button, pf and (pf.x + pf.w / 2) or 960, pf and (pf.y + pf.h / 2) or 904.5, 38)
    BuildReserve(self, uf)
    BuildAuras(self, uf)
    self:ApplyIconSize()
    BuildStackBox(self, uf)
    local pet = BuildPet(self, uf)
    BuildTip(self, uf)
    if self.BuildCombatText then pcall(self.BuildCombatText, self, uf) end
    if self.BuildPlateText then pcall(self.BuildPlateText, self) end
    PlaceCast("PlayerCastGroup", "player-cast", function() return pg, 1130, CAST_Y end)
    self.placeTargetCast = PlaceCast("TargetCastGroup", "target-cast", function()
        local r, e = self.reserve, C.Get("boss-1-health")
        if self.mode == "reserve" and r then return r.group, e.x + e.w / 2, e.y + e.h + 32 end
        if self.mode == "none" then
            local be = C.Get("target-boss-health")
            if self.bossOn and be then return uf.bossBar.frame:GetParent(), be.x + be.w / 2, be.y + be.h + 4 end
            return pg, 1130, CAST_Y
        end
        return tg, 790, CAST_Y
    end)

    local ev = CreateFrame("Frame")
    self.events = ev
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
                         "NAME_PLATE_UNIT_BEHIND_CAMERA_CHANGED", "RAID_TARGET_UPDATE", "PLAYER_MOUNT_DISPLAY_CHANGED",
                         "UPDATE_SHAPESHIFT_FORM", "PLAYER_LOGOUT" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event, unit)
        if event == "NAME_PLATE_UNIT_ADDED" and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
            local np = C_NamePlate.GetNamePlateForUnit(unit)
            if np then C_Timer.After(0, function() Bounds(self, np) end) end
        end
        if event == "PLAYER_LOGOUT" then ReturnCVars()
        elseif event == "RAID_TARGET_UPDATE" then UpdateMarks(self, uf)
        elseif event == "PLAYER_MOUNT_DISPLAY_CHANGED" or event == "UPDATE_SHAPESHIFT_FORM" then ReadBody()
        else
            if event == "PLAYER_ENTERING_WORLD" then
                ReadBody()
                if self.mine then self.mine.Set("player") end
            end
            self:Check(event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_ENTERING_WORLD")
        end
    end)
    local acc, cam = 0, ns:GetModule("Camera", true)
    ev:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if cam and cam.Moving and cam.Moving() then ReadShoulder() end
        if acc >= 0.1 then
            Separate(self, acc)
            acc = 0
            ReadShoulder()
            if caught and Looking() then Release() end
            self:Check()
        end
        local x, y = Spot(self)
        local k = 1 - math.exp(-el * SMOOTH)
        local nx, ny, nm = self.x + (x - self.x) * k, self.y + (y - self.y) * k, self.middle + (Middle() - self.middle) * k
        if math.abs(nx - self.x) < 0.02 and math.abs(ny - self.y) < 0.02 and math.abs(nm - self.middle) < 0.02 then return end
        self.x, self.y, self.middle = nx, ny, nm
        placeMe()
    end)
    C.OnRescale(function() self.x, self.y = Spot(self); self.middle = Middle(); placeMe() end)
    Hover(uf.player.button, "player")
    Hover(uf.target.button, "target", true)
    if self.reserve then Hover(self.reserve.button, "target") end
    Hover(pet, "pet")
    Catch(false)
    if InCombatLockdown() then
        ev:RegisterEvent("PLAYER_REGEN_ENABLED")
        ev:HookScript("OnEvent", function(_, event)
            if event == "PLAYER_REGEN_ENABLED" and not self.menu then self.menu = true; BuildMenu(); BuildHoverMenu() end
        end)
    else
        self.menu = true
        BuildMenu()
        BuildHoverMenu()
    end
    self:Check(true)
end
