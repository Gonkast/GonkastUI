local _, ns = ...
local C, API = ns.Canvas, ns.API

local M = ns:NewModule("Entry")
M.label = "Sit and fish buttons"
M.defaults = { profile = {} }

local NEARBY, WELCOMING = "Campfire Nearby", "Welcoming Campfire"
local FISHING, POLE_CLASS, POLE_SUBCLASS, MAIN_HAND = 7620, 2, 20, 16
local MEDAL = "skin/06_circular_medallion"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local GLOW = "Interface\\AddOns\\GonkastUI\\Media\\FX\\round_glow.tga"
local SPARK = "Interface\\AddOns\\GonkastUI\\Media\\FX\\soft_light.tga"
local KINDS = {
    fire = { icon = "Interface\\Icons\\Spell_Fire_Fire", text = "Sit by the fire", hue = { 1, 0.56, 0.2 }, stay = 20 },
    water = { icon = "Interface\\Icons\\Trade_Fishing", text = "Go fishing", hue = { 0.42, 0.78, 0.95 }, stay = 10 },
}
local SIZE, MEDAL_K, GLOW_K, SPARKS = 44, 1.44, 2.5, 7
local GAP, CHEST, SIDE, EDGE = 46, 1.35, 0.75, 120
local CHECK, AGAIN, APART = 0.1, 60, 4
local PULL, DRAG, SPRING, BRAKE = 70, 13, 260, 17
local OUT, BURST, LATE, FRAME_MAX = 0.22, 0.32, 4, 0.04
local CELL, MOST, REACH, CAST, HEARTH = 10, 8000, 40, 15, 14
local WATERS = { "lake", "river", "shore", "coast", "pond", "lagoon", "harbor", "harbour", "beach", "loch", "reef", "wharf", "canal", "waterfall", "riverbank", "marina", "fishing" }
local EXACT = { bay = true, sea = true, pier = true, dock = true, docks = true, cove = true, falls = true, creek = true, oasis = true, stream = true, spring = true, springs = true }

local function Yes(fn, ...) return fn ~= nil and API.SafeBool(fn, ...) or false end

local function Aura(name)
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    if get then
        local ok, aura = pcall(get, "player", name, "HELPFUL")
        if ok then return aura ~= nil end
    end
    local ok, aura = pcall(AuraUtil and AuraUtil.FindAuraByName or function() end, name, "player", "HELPFUL")
    return ok and aura ~= nil
end

local function Fishing()
    local all = _G.ImprovedForever
    local f = type(all) == "table" and all.Fishing
    return type(f) == "table" and type(f.SetMode) == "function" and type(f.InMode) == "function" and f or nil
end

local function IsPole(id)
    if not id then return false end
    local _, _, _, _, _, class, sub = C_Item.GetItemInfoInstant(id)
    return class == POLE_CLASS and sub == POLE_SUBCLASS
end
local function Holding() return IsPole(GetInventoryItemID("player", MAIN_HAND)) end

local pole, looked
local function BagPole()
    if looked then return pole end
    looked, pole = true, nil
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local id = C_Container.GetContainerItemID(bag, slot)
            if IsPole(id) then pole = id return pole end
        end
    end
end

local function Here()
    if not UnitPosition or IsInInstance() then return end
    local ok, a, b, _, map = pcall(UnitPosition, "player")
    if not (ok and API.IsSafeNumber(a) and API.IsSafeNumber(b) and API.IsSafeNumber(map)) then return end
    return a, b, map
end

local function Cell(v) return math.floor(v / CELL) end
local function Key(a, b, map) return map .. ":" .. a .. ":" .. b end

local RECIPES, FOCUS = { 2538, 2540, 8604, 37836, 2542, 2539, 6412, 7751, 7752 }, 0
local KITS = { [818] = true, [1229737] = true, [1283400] = true, [1291341] = true }
local function FireAtHand()
    local get = C_TradeSkillUI and C_TradeSkillUI.GetRecipeRequirements
    if not get then return end
    for _, id in ipairs(RECIPES) do
        local ok, list = pcall(get, id)
        for _, need in ipairs(ok and type(list) == "table" and list or {}) do
            if need.type == FOCUS and API.IsSafeBool(need.met) then return need.met end
        end
    end
end

local function Learn(ahead, store)
    local a, b, map = Here()
    if not a then return end
    if ahead then
        local ok, facing = pcall(GetPlayerFacing or function() end)
        if not (ok and API.IsSafeNumber(facing)) then return end
        a, b = a + math.cos(facing) * ahead, b + math.sin(facing) * ahead
    end
    local g = ns.db.global
    store = store or "shore"
    g[store] = g[store] or { n = 0, at = {} }
    local seen = g[store]
    local key = Key(Cell(a), Cell(b), map)
    if seen.at[key] then return end
    if seen.n >= MOST then seen.n, seen.at = 0, {} end
    seen.at[key], seen.n = true, seen.n + 1
end

local function Near(store, far)
    local seen = ns.db.global[store]
    local a, b, map
    if seen then a, b, map = Here() end
    if not a then return false end
    local ca, cb, reach = Cell(a), Cell(b), math.ceil(far / CELL)
    for i = ca - reach, ca + reach do
        for j = cb - reach, cb + reach do
            local x, y = (i + 0.5) * CELL - a, (j + 0.5) * CELL - b
            if x * x + y * y <= far * far and seen.at[Key(i, j, map)] then return true end
        end
    end
    return false
end

local function Named()
    local name = GetSubZoneText and GetSubZoneText()
    if not API.IsSafeString(name) or name == "" then return false end
    name = name:lower()
    for _, w in ipairs(WATERS) do
        if name:find(w, 1, true) then return true end
    end
    for w in name:gmatch("%a+") do
        if EXACT[w] then return true end
    end
    return false
end

local function Shore()
    if Yes(IsIndoors) or IsInInstance() then return false end
    return Near("shore", REACH) or Named()
end

local function ByTheFire()
    if not Aura(NEARBY) or Aura(WELCOMING) then return false end
    local met = FireAtHand()
    local known = met == nil and Near("hearths", HEARTH)
    return met or known
end

local function Speed()
    local ok, v = pcall(GetUnitSpeed, "player")
    return ok and API.IsSafeNumber(v) and v or 0
end

local function Busy()
    if InCombatLockdown() or Yes(UnitAffectingCombat, "player") or Yes(UnitIsDeadOrGhost, "player") then return true end
    if Yes(IsMounted) or Yes(UnitOnTaxi, "player") or Yes(UnitInVehicle, "player") or Yes(IsSwimming) or Yes(IsFalling) then return true end
    local scenes, edit, f = ns:GetModule("Scenes", true), ns:GetModule("EditMode", true), Fishing()
    if scenes and scenes.Filming() or edit and edit.active or f and f.InMode() then return true end
    local ok, cast = pcall(UnitCastingInfo, "player")
    if ok and cast ~= nil then return true end
    ok, cast = pcall(UnitChannelInfo, "player")
    return ok and cast ~= nil or _G.DUIQuestFrame ~= nil and _G.DUIQuestFrame:IsShown()
end

local function Wanted(self)
    if Busy() then return end
    if not self.seated and ByTheFire() then return "fire" end
    if (Holding() and Fishing() or BagPole()) and Shore() then return "water" end
end

local function Offer(self)
    local now, kind = GetTime(), Wanted(self)
    if Speed() > 0 then self.moved, self.seated = now, false end
    if Yes(IsSwimming) then Learn() end
    if Speed() == 0 and Aura(WELCOMING) then Learn(nil, "hearths") end
    local f = Fishing()
    if f and f.InMode() then self.spent.water = nil end
    for k, s in pairs(self.spent) do
        if k == kind then
            s.gone = nil
            if now - s.at > AGAIN and self.moved > s.at then self.spent[k] = nil end
        else
            s.gone = s.gone or now
            if now - s.gone > APART then self.spent[k] = nil end
        end
    end
    if self.kind then
        if kind ~= self.kind then return self:Away() end
        if now - self.since > KINDS[kind].stay and not self.over then
            self.spent[kind] = { at = now }
            self:Away()
        end
        return
    end
    if kind and not self.spent[kind] then self:Come(kind) end
end

local function Spot()
    local root, hud = C.Root(), ns:GetModule("PlateHUD", true)
    local h, w = root:GetHeight(), root:GetWidth()
    local x, feet, half = 0, 0.1625 * h, 0.127 * h
    if hud and hud.Body then
        if hud.ReadBody then hud.ReadBody() end
        x, feet, half = hud.Body()
    end
    x = math.min(x + half * SIDE + GAP, w / 2 - EDGE)
    local y = math.max(-h / 2 + EDGE, math.min(h / 2 - EDGE, half * CHEST - feet))
    return x, y, root:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

local function Build(self)
    local art = CreateFrame("Frame", "GonkastUIEntry", UIParent)
    art:SetSize(SIZE, SIZE)
    art:SetFrameStrata("MEDIUM")
    art:Hide()
    art.glow = art:CreateTexture(nil, "BACKGROUND", nil, -2)
    art.glow:SetTexture(GLOW)
    art.glow:SetBlendMode("ADD")
    art.glow:SetPoint("CENTER")
    art.glow:SetSize(SIZE * GLOW_K, SIZE * GLOW_K)
    art.wave = art:CreateTexture(nil, "BACKGROUND", nil, -1)
    art.wave:SetTexture(GLOW)
    art.wave:SetBlendMode("ADD")
    art.wave:SetPoint("CENTER")
    art.medal = art:CreateTexture(nil, "BORDER")
    C.ApplyTexture(art.medal, MEDAL)
    art.medal:SetSize(SIZE * MEDAL_K, SIZE * MEDAL_K)
    art.medal:SetPoint("CENTER")
    art.icon = art:CreateTexture(nil, "ARTWORK")
    art.icon:SetAllPoints()
    art.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = art:CreateMaskTexture()
    mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(art.icon)
    art.icon:AddMaskTexture(mask)
    art.text = art:CreateFontString(nil, "OVERLAY")
    C.StyleText(art.text, 14)
    C.Paint(art.text, "text")
    art.text:SetWordWrap(false)
    art.text:SetPoint("LEFT", art, "RIGHT", SIZE * (MEDAL_K - 1) / 2 + 8, 0)
    art.sparks = {}
    for i = 1, SPARKS do
        local s = art:CreateTexture(nil, "OVERLAY")
        s:SetTexture(SPARK)
        s:SetBlendMode("ADD")
        s:SetSize(9, 9)
        s.phase, s.side = i / SPARKS, ((i * 37) % 11 - 5) / 5
        art.sparks[i] = s
    end

    local b = CreateFrame("Button", "GonkastUIEntryButton", UIParent, "SecureActionButtonTemplate")
    b:SetSize(SIZE * MEDAL_K, SIZE * MEDAL_K)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(art:GetFrameLevel() + 10)
    b:RegisterForClicks("AnyDown", "AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:Hide()
    b:SetScript("OnEnter", function() self.over = true end)
    b:SetScript("OnLeave", function() self.over, self.down = false, false end)
    b:SetScript("OnMouseDown", function() self.down = true end)
    b:SetScript("OnMouseUp", function() self.down = false end)
    b:SetScript("PostClick", function(_, _, down)
        if not down then self:Enter() end
    end)
    self.art, self.button = art, b
    art:SetScript("OnUpdate", function(_, el) self:Step(math.min(el, FRAME_MAX)) end)
end

M.Come = function(self, kind)
    if InCombatLockdown() then return end
    if not self.art then Build(self) end
    local art, b, k = self.art, self.button, KINDS[kind]
    self.kind, self.since, self.leaving, self.burst = kind, GetTime(), nil, nil
    self.over, self.down = false, false
    art.icon:SetTexture(k.icon)
    art.text:SetText(k.text)
    for _, t in ipairs({ art.glow, art.wave, unpack(art.sparks) }) do t:SetVertexColor(k.hue[1], k.hue[2], k.hue[3]) end
    if kind == "fire" then
        b:SetAttribute("type", "macro")
        b:SetAttribute("macrotext", "/sit")
    elseif Holding() then
        b:SetAttribute("type", nil)
    else
        b:SetAttribute("type", "macro")
        b:SetAttribute("macrotext", "/equip item:" .. BagPole())
    end
    self.x, self.y, self.k = Spot()
    self.y = self.y - 26
    self.vx, self.vy, self.s, self.vs, self.a, self.t = 0, 0, 0.35, 0, 0, 0
    self:Step(0)
    art:Show()
    b:Show()
end

M.Away = function(self, now)
    if self.button and not InCombatLockdown() then self.button:Hide() end
    if not self.kind then return end
    self.kind = nil
    self.leaving = 0
    if now and self.art then self.art:Hide() end
end

M.Enter = function(self)
    local kind = self.kind
    if not kind or InCombatLockdown() then return end
    self.burst = 0
    self.spent[kind] = { at = GetTime() }
    self:Away()
    if kind == "fire" then
        self.seated = true
        local scenes = ns:GetModule("Scenes", true)
        if scenes and scenes.SitDown then scenes.SitDown(Aura, Speed) end
    else
        self.fish = GetTime()
    end
end

M.Step = function(self, el)
    local art = self.art
    self.t = self.t + el
    local x, y, k = Spot()
    self.vx = self.vx + ((x - self.x) * PULL - self.vx * DRAG) * el
    self.vy = self.vy + ((y - self.y) * PULL - self.vy * DRAG) * el
    self.x, self.y = self.x + self.vx * el, self.y + self.vy * el
    local want = self.down and 0.9 or self.over and 1.13 or 1
    self.vs = self.vs + ((want - self.s) * SPRING - self.vs * BRAKE) * el
    self.s = self.s + self.vs * el
    local s, wave = self.s, 0
    if self.leaving then
        local time = self.burst and BURST or OUT
        self.leaving = self.leaving + el
        local u = math.min(1, self.leaving / time)
        self.a = math.min(self.a, 1 - u)
        s = s * (self.burst and 1 + 0.35 * u or 1 - 0.3 * u)
        wave = self.burst and u or 0
        if u >= 1 then
            art:Hide()
            return
        end
    else
        self.a = math.min(1, self.a + el / OUT)
    end
    s = math.max(0.05, s * k)
    local bob = math.sin(self.t * 2.1) * 2.5
    art:SetScale(s)
    art:ClearAllPoints()
    art:SetPoint("CENTER", UIParent, "CENTER", self.x * k / s, (self.y + bob) * k / s)
    art:SetAlpha(self.a)
    art.glow:SetAlpha((self.over and 0.75 or 0.42) + 0.14 * math.sin(self.t * 3.4) + 0.06 * math.sin(self.t * 8.3))
    art.wave:SetSize(SIZE * (1.4 + 3.2 * wave), SIZE * (1.4 + 3.2 * wave))
    art.wave:SetAlpha(wave > 0 and 1 - wave or 0)
    local speed = self.burst and 1.6 or 0.5
    for _, p in ipairs(art.sparks) do
        local u = (self.t * speed + p.phase) % 1
        p:SetPoint("CENTER", art, "CENTER", p.side * SIZE * (0.35 + 0.3 * u) + math.sin(self.t * 3 + p.phase * 6) * 3, SIZE * (0.3 + 0.95 * u))
        p:SetAlpha(math.sin(u * math.pi) * 0.85)
    end
    if self.button:IsShown() and not InCombatLockdown() then
        self.button:SetScale(k)
        self.button:ClearAllPoints()
        self.button:SetPoint("CENTER", UIParent, "CENTER", self.x, self.y)
    end
end

local function Cast(self)
    if not self.fish then return end
    local f = Fishing()
    if not f or GetTime() - self.fish > LATE or InCombatLockdown() then self.fish = nil return end
    if Holding() then
        self.fish = nil
        f.SetMode(true)
    end
end

M.OnEnable = function(self)
    self.spent, self.moved = {}, GetTime()
    if self.clock then self.clock:Show() return end
    local clock, wait = CreateFrame("Frame"), 0
    self.clock = clock
    clock:SetScript("OnUpdate", function(_, el)
        wait = wait + el
        if wait < CHECK then return end
        wait = 0
        Cast(self)
        Offer(self)
    end)
    clock:RegisterEvent("PLAYER_REGEN_DISABLED")
    clock:RegisterEvent("BAG_UPDATE_DELAYED")
    clock:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    clock:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
    clock:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    clock:SetScript("OnEvent", function(_, event, _, _, spell)
        if event == "PLAYER_REGEN_DISABLED" then
            self.fish = nil
            self:Away(true)
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            if API.IsSafeNumber(spell) and KITS[spell] then Learn(nil, "hearths") end
        elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
            if not API.IsSafeNumber(spell) then return end
            local name = C_Spell and C_Spell.GetSpellName
            if spell == FISHING or name and name(spell) == name(FISHING) then Learn(CAST) end
        else
            looked = false
        end
    end)
    if SitStandOrDescendStart then
        hooksecurefunc("SitStandOrDescendStart", function() self.seated = not self.seated end)
    end
end

M.OnDisable = function(self)
    if self.clock then self.clock:Hide() end
    self:Away(true)
end
