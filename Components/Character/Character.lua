local _, ns = ...

local M = ns:NewModule("Character")
M.label = "Character"
M.standDowns = { "CharacterStatsClassic", "DejaCharacterStats", "BetterCharacterPanel", "W2UI_Character" }
M.defaults = { profile = { point = false, style = "circle" } }

local C = ns.Canvas
local Pad = ns.Pad
local API = ns.API

local P = ns.CharacterPanel
local CX, CY, RIGHT_X, INNER_W = P.CX, P.CY, P.RIGHT_X, P.INNER_W
local GOLD, FX, DISC, Safe, NoTip = P.GOLD, P.FX, P.DISC, P.Safe, P.NoTip

local W, H = 984, 676
local R = 262
local FACTS = 4
local MEDAL, HEXF = "skin/06_circular_medallion", "skin/hex_frame"
local LEVEL = 40
local FROM, TO = 27, 134
local COIN, HEX, HEX_GAP = 64, 84, 14
local LOW_Y = 556
local BIG = 60
local ALT_H, ALTS = 42, 2
local STIFF, DAMP = 520, 27
local HOVER, PRESS, CALL = 1.12, 0.9, 1.05
local WAVE, SLIDE, OPEN = 0.022, 0.24, 0.62
local FLASH, SWAP, MUTE = 0.5, 0.2, 0.4
local LIFT = { [0] = 54, 46 }
local WORDS = { Character = "Character", Reputation = "Reputation", Skills = "Skills", PVP = "PvP", Currency = "Currency", Statistics = "Statistics" }
local PANES = { Character = "PaperDollFrame", Reputation = "ReputationFrame", Skills = "SkillsFrame", PVP = "PVPRankFrame", Currency = "TokenFrame" }
local LEFT = { "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist" }
local RIGHT = { "Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1" }
local LOW = { "MainHand", "SecondaryHand", "Ranged", "Ammo" }
local FIRST = { 16, 5, 1, 7, 8, 10, 3, 6, 9, 15, 2, 11, 13, 17, 18 }
local IN_COMBAT = { [16] = true, [17] = true, [18] = true, [0] = true }

local V, K, Call, hall
local Y = { sums = 84, piece = 172, facts = 240, bags = 334, alts = 358, foot = 614, tall = ALT_H, step = ALT_H + 4 }
local slots, order, held, hooked, bag, alts = {}, {}, {}, {}, {}, {}
local picked, page, full, native = nil, 0, false, false
local Refresh, Queue
local above = 0

local function Click() PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856) end

local function Keep(f, place)
    if held[f] then
        held[f].place = place
        return place()
    end
    local pts = {}
    for i = 1, f:GetNumPoints() do pts[i] = { f:GetPoint(i) } end
    held[f] = { pts = pts, alpha = f:GetAlpha(), scale = f:GetScale(), strata = f:GetFrameStrata(), level = f:GetFrameLevel(), w = f:GetWidth(), h = f:GetHeight(), place = place }
    if not hooked[f] then
        hooked[f] = true
        hooksecurefunc(f, "SetPoint", function()
            local h = held[f]
            if h and not h.busy then h.place() end
        end)
    end
    place()
end

local function Borrow(f, over, grow)
    Keep(f, function()
        local h = held[f]
        h.busy = true
        f:SetIgnoreParentScale(true)
        f:SetScale(V:GetEffectiveScale())
        f:SetFrameStrata(V:GetFrameStrata())
        f:SetFrameLevel(V:GetFrameLevel() + LEVEL + above)
        f:SetAlpha(0)
        f:ClearAllPoints()
        f:SetPoint("CENTER", over, "CENTER")
        f:SetSize(over:GetWidth() + (grow or 0), over:GetHeight() + (grow or 0))
        h.busy = nil
    end)
end

local function OnTop()
    local level, strata = V:GetFrameLevel() + LEVEL + above, V:GetFrameStrata()
    for f, h in pairs(held) do
        if f:GetFrameLevel() ~= level or f:GetFrameStrata() ~= strata then h.place() end
    end
end

local function GiveBack()
    for f, h in pairs(held) do
        held[f] = nil
        f:SetIgnoreParentScale(false)
        f:SetScale(h.scale)
        f:SetFrameStrata(h.strata)
        f:SetFrameLevel(h.level)
        f:SetAlpha(h.alpha)
        f:SetSize(h.w, h.h)
        f:ClearAllPoints()
        for _, p in ipairs(h.pts) do f:SetPoint(unpack(p, 1, 5)) end
    end
end

local small
local function Shrink(on)
    if on == (small ~= nil) then return end
    local f = CharacterFrame
    if on then
        small = { f:GetAlpha(), f:GetScale() }
        f:SetAlpha(0)
        f:SetScale(0.01)
    else
        local s = small
        small = nil
        f:SetAlpha(s[1])
        f:SetScale(s[2])
    end
end

local function Tabs()
    local list, ids = {}, _G.CHARACTER_FRAME_TAB
    if type(ids) ~= "table" then return list end
    local mode = CharacterFrame.ModeTabs and CharacterFrame.ModeTabs.Tabs or CharacterFrame.Tabs
    for word, id in pairs(ids) do
        local b = mode and mode[id] or _G["CharacterFrameTab" .. id]
        if b and WORDS[word] and b:IsShown() then list[#list + 1] = { id = id, word = WORDS[word], pane = b.frameName or PANES[word] } end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

local function RealTab(t)
    if t.id == 1 then return end
    local mode = CharacterFrame.ModeTabs and CharacterFrame.ModeTabs.Tabs or CharacterFrame.Tabs
    return mode and mode[t.id] or _G["CharacterFrameTab" .. t.id]
end

local function TabMissed(t)
    local pane = t.pane and _G[t.pane]
    return pane and pane.IsShown and not pane:IsShown()
end

local function PlaceTabs()
    local list, x, sum = Tabs(), 0, 0
    for _, t in ipairs(V.tabs) do t:Hide() end
    for i = 1, #list do
        local t = V.tabs[i]
        if not t then
            t = CreateFrame("Button", nil, V)
            t:SetHeight(32)
            t:SetFrameLevel(V:GetFrameLevel() + LEVEL + 10)
            t:RegisterForClicks("LeftButtonUp")
            t:SetScript("OnClick", function(self)
                if self.id ~= 1 and self.pane and _G[self.pane] then ToggleCharacter(self.pane, true) end
            end)
            t:SetScript("OnEnter", function(self) C.Paint(self.text, "title") end)
            t:SetScript("OnLeave", function(self) C.Paint(self.text, self.id == 1 and "title" or "text") end)
            ns.Blizzard.Through(t, RealTab, TabMissed)
            t.text = K.Text(t, hall and 13 or 12, nil, "CENTER")
            t.text:SetPoint("CENTER")
            if hall then hall.Tab(t) end
            t.line = t:CreateTexture(nil, "ARTWORK", nil, 1)
            t.line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
            t.line:SetHeight(1.5)
            t.line:SetPoint("TOPLEFT", t.text, "BOTTOMLEFT", 0, -4)
            t.line:SetPoint("TOPRIGHT", t.text, "BOTTOMRIGHT", 0, -4)
            t.under = t:CreateTexture(nil, "ARTWORK", nil, 0)
            t.under:SetColorTexture(0, 0, 0, 0.5)
            t.under:SetPoint("TOPLEFT", t.line, "TOPLEFT", -1, 1)
            t.under:SetPoint("BOTTOMRIGHT", t.line, "BOTTOMRIGHT", 1, -1)
            V.tabs[i] = t
        end
        local e = list[i]
        t.id, t.pane = e.id, e.pane
        t.text:SetText(e.word)
        C.Paint(t.text, e.id == 1 and "title" or "text")
        t.line:SetShown(e.id == 1 and not hall)
        t.under:SetShown(e.id == 1 and not hall)
        t.wide = math.ceil(t.text:GetStringWidth() or 60)
        sum = sum + t.wide
    end
    if hall then
        for i = 1, #list do hall.TabPlace(V.tabs[i], i, #list, list[i].id == 1) end
        return
    end
    local gap = math.max(4, (INNER_W - sum) / math.max(1, #list - 1))
    for i = 1, #list do
        local t = V.tabs[i]
        t:SetWidth(t.wide + gap)
        t:ClearAllPoints()
        t:SetPoint("LEFT", V.right, "TOPLEFT", x - gap / 2, -60)
        t:Show()
        x = x + t.wide + gap
    end
end

local function Level(id)
    local link = GetInventoryItemLink("player", id)
    return link and Safe(K.LinkLevel(link)), link
end

local function Durability(id)
    local now, max = GetInventoryItemDurability(id)
    now, max = Safe(now), Safe(max)
    if now and max and max > 0 then return now, max end
end

local function Ring(s)
    local on = s.call == true or s.gives == true or s.id == picked and not s.mute
    s.glow:SetShown(on)
    s.rim:SetShown(on)
end

local function PaintSlot(s)
    local icon = GetInventoryItemTexture("player", s.id)
    local quality = icon and Safe(GetInventoryItemQuality("player", s.id))
    s.icon:SetTexture(icon or s.empty)
    s.icon:SetDesaturated(not icon)
    s.icon:SetBlendMode(icon and "BLEND" or "ADD")
    K.EdgeColor(s.edge, quality)
    local now = icon and Durability(s.id)
    s.icon:SetVertexColor(1, now == 0 and 0.25 or 1, now == 0 and 0.25 or 1)
    if s.id == 0 then
        s.n:SetText(icon and Safe(GetInventoryItemCount("player", 0)) or "")
    else
        local level = icon and Level(s.id)
        s.n:SetText(level and level > 1 and level or "")
    end
    if hall and hall.PaintSlot then hall.PaintSlot(s, icon and true or false, quality) end
    Ring(s)
    pcall(function()
        local start, length, on = GetInventoryItemCooldown("player", s.id)
        s.cd:SetCooldown(on ~= 0 and start or 0, on ~= 0 and length or 0)
    end)
end

local function Way(s)
    local function At(o) return ((o:GetLeft() or 0) + (o:GetRight() or 0)) / 2 end
    local x = At(s)
    local left = x - (V:GetLeft() or 0) < CX
    for _, arm in ipairs(V.low) do
        if arm == s then
            for _, o in ipairs(V.low) do
                if o ~= s and o:IsShown() and (At(o) < x) == left then return 0 end
            end
            return left and -1 or 1
        end
    end
    return not left and hall and hall.Choose and 1 or -1
end

local function Pick(id)
    local same, again = id == picked, P.Extras.FanOn() == id
    local sheet = V.sheet and V.sheet.want == 1
    P.Extras.Undress()
    if sheet then hall.Choose(V, same) end
    picked, page = id, 0
    full = false
    V.swap = 0
    Click()
    Refresh()
    if sheet or again then return P.Extras.FanShut() end
    local level, link = nil, GetInventoryItemLink("player", id)
    if id ~= 0 then level = Level(id) end
    P.Extras.Fan(slots[id], Way(slots[id]), alts, level, link)
end

local function Aiming()
    return SpellIsTargeting and SpellIsTargeting() or SpellCanTargetItem and SpellCanTargetItem()
        or SpellCanTargetItemID and SpellCanTargetItemID()
        or C_Spell and C_Spell.TargetSpellIsEnchanting and C_Spell.TargetSpellIsEnchanting()
end

local function Free()
    local wait = GetCursorInfo and GetCursorInfo() == "merchant" or Aiming() or IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown()
    return not wait
end

local helper
local function Unhelp()
    if helper and helper.slot and not InCombatLockdown() then
        helper.slot = nil
        helper:Hide()
    end
end

local function BuildHelper()
    helper = CreateFrame("Button", "GonkastUIItemTarget", UIParent, "SecureActionButtonTemplate")
    helper:Hide()
    helper:RegisterForClicks("LeftButtonUp")
    helper:SetAttribute("useOnKeyDown", false)
    helper:SetMouseClickEnabled(true)
    helper:SetMouseMotionEnabled(false)
    helper:SetPassThroughButtons("RightButton")
    if Pad then Pad.Ignore(helper) end
    helper:RegisterEvent("PLAYER_REGEN_DISABLED")
    helper:SetScript("OnEvent", Unhelp)
end

local function Help(s)
    if InCombatLockdown() then return end
    local item = SpellCanTargetItem and SpellCanTargetItem() or SpellCanTargetItemID and SpellCanTargetItemID()
    local left, bottom = s and s:GetLeft(), s and s:GetBottom()
    if not (item and left and bottom and s.id > 0) then return Unhelp() end
    if not helper then BuildHelper() end
    if helper.slot == s.id then return end
    helper.slot = s.id
    helper:SetAttribute("target-slot", s.id)
    helper:SetScale(s:GetEffectiveScale() / UIParent:GetEffectiveScale())
    helper:SetFrameStrata(V:GetFrameStrata())
    helper:SetFrameLevel(V:GetFrameLevel() + LEVEL + 60)
    helper:SetSize(s:GetWidth(), s:GetHeight())
    helper:ClearAllPoints()
    helper:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
    helper:Show()
end

local pointed
local function Point(aiming)
    local at
    if aiming and SetCursorHoveredItem and ItemLocation then
        for _, s in ipairs(order) do
            if s:IsShown() and s:IsMouseOver() then at = s.id break end
        end
    end
    Help(at and GetInventoryItemID("player", at) and slots[at] or nil)
    if at and GetInventoryItemID("player", at) then
        pcall(SetCursorHoveredItem, ItemLocation:CreateFromEquipmentSlot(at))
    elseif pointed and ClearCursorHoveredItem then
        ClearCursorHoveredItem()
    end
    pointed = at
end

local function Yield()
    local free, aiming = Free(), Aiming() and true or false
    above = aiming and 30 or 0
    Point(aiming)
    for _, s in ipairs(order) do
        local want = free and s:IsShown()
        if s.over:IsShown() ~= want then s.over:SetShown(want) end
    end
end

local function Kick(s, v)
    if s then s.speed, s.busy = s.speed + v, true end
end

local function BuildArt(s, hex)
    local a = CreateFrame("Frame", nil, s)
    a:SetSize(s:GetSize())
    a:SetPoint("CENTER")
    local w, h = s:GetSize()
    local key = hex and HEXF or MEDAL
    local shape = hall and hall.MASK or hex and C.SkinTga("hexagon") or DISC
    local _, _, _, _, _, info = C.Texture(key)
    local hole = hall and hall.HOLE or hex and info and info.rect or { x = 0.13, y = 0.13, w = 0.74, h = 0.74 }
    local dx, dy = (hole.x + hole.w / 2 - 0.5) * w, (0.5 - hole.y - hole.h / 2) * h
    local function Layer(grow, sub, cut)
        local t = a:CreateTexture(nil, "ARTWORK", nil, sub)
        t:SetSize(hole.w * w + grow, hole.h * h + grow)
        t:SetPoint("CENTER", a, "CENTER", dx, dy)
        if cut then
            local mask = a:CreateMaskTexture()
            mask:SetTexture(shape, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(t)
            t:AddMaskTexture(mask)
        end
        return t
    end
    local frame
    if hall then
        frame = hall.SlotArt(a, w)
    else
        frame = a:CreateTexture(nil, "ARTWORK", nil, hex and 5 or 0)
        frame:SetSize(w, h)
        frame:SetPoint("CENTER")
        C.ApplyTexture(frame, key)
        C.Shadow(a, frame, key)
    end
    s.glow = a:CreateTexture(nil, "BACKGROUND", nil, -5)
    s.glow:SetTexture(FX .. "soft_light.tga")
    s.glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    s.glow:SetSize(w * 1.75, h * 1.75)
    s.glow:SetPoint("CENTER")
    s.rim = a:CreateTexture(nil, "BACKGROUND", nil, -4)
    s.rim:SetTexture(shape)
    s.rim:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    s.rim:SetSize(w + 5, h + 5)
    s.rim:SetPoint("CENTER")
    s.back = Layer(2, 1, true)
    s.back:SetColorTexture(0.05, 0.045, 0.04, 1)
    s.edge = Layer(1, 2, true)
    s.edge:SetTexture("Interface\\Buttons\\WHITE8X8")
    s.icon = Layer(-4, 3, true)
    s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local inner = Layer(0, 4)
    if hall then inner:Hide() elseif hex then C.InnerShadow(a, frame, HEXF, "ARTWORK", 4) inner:Hide() else C.ApplyTexture(inner, "fx/round_inner_shadow") end
    s.cd = CreateFrame("Cooldown", nil, a, "CooldownFrameTemplate")
    s.cd:SetAllPoints(s.icon)
    s.cd:SetSwipeTexture(shape)
    s.cd:SetDrawEdge(false)
    local top = CreateFrame("Frame", nil, a)
    top:SetAllPoints(a)
    top:SetFrameLevel(s.cd:GetFrameLevel() + 1)
    s.warm = top:CreateTexture(nil, "ARTWORK")
    s.warm:SetTexture(FX .. "soft_light.tga")
    s.warm:SetBlendMode("ADD")
    s.warm:SetVertexColor(1, 0.86, 0.6)
    s.warm:SetSize(w * 0.95, h * 0.95)
    s.warm:SetPoint("CENTER")
    s.warm:SetAlpha(0)
    s.n = K.Text(top, hex and hall and 16 or 13, "text", "CENTER")
    s.n:SetPoint("BOTTOM", a, "BOTTOM", 0, h * ((hex or hall) and 0.17 or 0.11))
    s.burst = top:CreateTexture(nil, "OVERLAY")
    s.burst:SetTexture(FX .. "soft_light.tga")
    s.burst:SetBlendMode("ADD")
    s.burst:SetPoint("CENTER")
    s.burst:Hide()
    s.art, s.wide = a, w
    P.Extras.Slot(s, top, w, hall and hall.Choose)
    if hall and hall.Dress then hall.Dress(s, a, w, K) end
end

local function Fighting(id)
    if not InCombatLockdown() or IN_COMBAT[id] then return false end
    UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT or "You can't do that while in combat", 1, 0.3, 0.3)
    return true
end

local tried = 0
local function Drop(id)
    if not (CursorHasItem and CursorHasItem()) then return false end
    tried = GetTime()
    if Fighting(id) then return true end
    P.Extras.Undress()
    if slots[id] and slots[id].call then picked, page = id, 0 end
    PickupInventoryItem(id)
    return true
end

local function BuildSlot(name, x, y, hex)
    local real = _G["Character" .. name .. "Slot"]
    if not real then return end
    local ok, id, empty = pcall((C_PaperDollInfo and C_PaperDollInfo.GetInventorySlotInfo) or GetInventorySlotInfo, name .. "Slot")
    if not (ok and id) then return end
    local s = CreateFrame("Frame", nil, V)
    local wide, tall = hex and HEX or COIN, COIN
    if hall then
        wide = hex and hall.ARM or hall.CELL
        tall = wide * hall.TALL
    elseif hex then
        local _, _, _, _, _, info = C.Texture(HEXF)
        tall = info and info.h and info.w and HEX * info.h / info.w or HEX * 1.145
    end
    s:SetSize(wide, tall)
    s:SetPoint("CENTER", V, "TOPLEFT", x, -y)
    s:SetFrameLevel(V:GetFrameLevel() + 6)
    s.id, s.empty, s.real, s.name = id, empty, real, name
    s.inX, s.inY = (CX - x) * 0.22, (y - CY) * 0.22
    s.size, s.speed, s.want, s.heat, s.dim = 1, 0, 1, 0, 1
    BuildArt(s, hex)
    local b = CreateFrame("Button", nil, V)
    b:SetAllPoints(s)
    b:SetFrameLevel(V:GetFrameLevel() + LEVEL + 10)
    b:RegisterForClicks("LeftButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetPassThroughButtons("RightButton")
    b:SetPropagateMouseMotion(true)
    if Pad then Pad.Pass(b) end
    local function Aim(want)
        s.want, s.busy = want, true
    end
    b:SetScript("OnEnter", function() s.hot = true Aim(HOVER) end)
    s.Rest = function() Aim(s.hot and HOVER or (s.call or s.gives) and CALL or 1) end
    b:SetScript("OnLeave", function() s.hot = nil s.Rest() end)
    b:SetScript("OnHide", function() s.hot = nil s.Rest() end)
    b:SetScript("OnMouseDown", function() Aim(PRESS) end)
    b:SetScript("OnMouseUp", s.Rest)
    b:SetScript("OnClick", function() if not Drop(id) then Pick(id) end end)
    b:SetScript("OnDragStart", function() PickupInventoryItem(id) end)
    b:SetScript("OnReceiveDrag", function() Drop(id) end)
    s.over = b
    slots[id], order[#order + 1] = s, s
    return s
end

local function Burst(id)
    local s = slots[id]
    if not (s and s:IsShown()) then return end
    local q = C.QUALITY[Safe(GetInventoryItemQuality("player", id)) or 1] or C.QUALITY[1]
    s.burst:SetVertexColor(q[1], q[2], q[3])
    s.flash = 0
    Kick(s, 5)
end

local function Settle(s, el)
    if s.busy then
        s.speed = s.speed + ((s.want - s.size) * STIFF - s.speed * DAMP) * el
        s.size = math.max(0.5, math.min(1.5, s.size + s.speed * el))
        local heat = s.hot and 1 or 0
        s.heat = s.heat + (heat - s.heat) * math.min(1, el * 16)
        local dim = s.mute and MUTE or 1
        s.dim = s.dim + (dim - s.dim) * math.min(1, el * 14)
        if math.abs(s.want - s.size) < 0.002 and math.abs(s.speed) < 0.02 and math.abs(heat - s.heat) < 0.01 and math.abs(dim - s.dim) < 0.01 then
            s.size, s.speed, s.heat, s.dim, s.busy = s.want, 0, heat, dim, nil
        end
        s.art:SetScale(s.size)
        if not V.age then s.art:SetAlpha(s.dim) end
        s.warm:SetAlpha(0.32 * s.heat)
    end
    if s.flash then
        s.flash = s.flash + el
        local t = s.flash / FLASH
        if t >= 1 then
            s.flash = nil
            s.burst:Hide()
        else
            local out = 1 - (1 - t) ^ 3
            local size = s.wide * (0.9 + 1.5 * out)
            s.burst:SetSize(size, size)
            s.burst:SetAlpha(0.95 * (1 - t) ^ 1.6)
            s.burst:Show()
        end
    end
end

local function Ease(t)
    t = math.max(0, math.min(1, t))
    return 1 - (1 - t) ^ 3
end

local function Entrance()
    local t = V.age
    local k = Ease(t / 0.3)
    V.stage:SetAlpha(k)
    V.wheelBox:SetScale(0.9 + 0.1 * Ease(t / 0.42))
    V.model:SetAlpha(Ease((t - 0.06) / 0.26))
    V.right:SetAlpha(Ease((t - 0.14) / 0.24))
    for _, b in ipairs(V.tabs) do b:SetAlpha(Ease((t - 0.14) / 0.24)) end
    for _, s in ipairs(order) do
        local e = Ease((t - 0.05 - (s.turn or 0) * WAVE) / SLIDE)
        s.art:SetAlpha(e)
        s.art:ClearAllPoints()
        s.art:SetPoint("CENTER", s, "CENTER", s.inX * (1 - e), s.inY * (1 - e))
        if e > 0 and not s.came then
            s.came = true
            s.size, s.busy = 0.72, true
        end
    end
    if t >= OPEN then V.age = nil end
end

local function Lift(v)
    V.lift = v
    V.attrs:SetPoint("TOPLEFT", V.attrsOn or V.right, "TOPLEFT", 0, v)
end

local function Animate(el)
    el = math.min(el or 0, 0.033)
    P.Step(el)
    if V.age then
        V.age = V.age + el
        Entrance()
    end
    V.beat = (V.beat or 0) + el
    local calm, call = 0.62 + 0.16 * math.sin(V.beat * 2.4), 0.72 + 0.28 * math.sin(V.beat * 6)
    for _, s in ipairs(order) do
        if s.busy or s.flash then Settle(s, el) end
        if s.call or s.gives or s.id == picked then s.glow:SetAlpha(s.call and call or calm) end
    end
    if V.swap then
        V.swap = V.swap + el
        local e = Ease(V.swap / SWAP)
        V.card:SetAlpha(0.15 + 0.85 * e)
        V.piece.art:SetScale(0.86 + 0.14 * e + 0.05 * math.sin(math.pi * e))
        if e >= 1 then V.swap = nil end
    end
    if LIFT and V.lift ~= V.liftWant then
        local now = P.Toward(V.lift, V.liftWant, el, V.liftWant < V.lift and 30 or 14)
        Lift(math.abs(now - V.liftWant) < 0.3 and V.liftWant or now)
    end
    P.Glide(el)
    P.Extras.FanStep(el)
    if hall and hall.Step then hall.Step(V, el) end
end

local function Facts(link)
    local list = {}
    local raw = link and Call((C_Item and C_Item.GetItemStats) or GetItemStats, link)
    if type(raw) ~= "table" then return list end
    for key, n in pairs(raw) do
        local word = _G[key]
        if type(word) == "string" and Safe(n) and n ~= 0 then list[#list + 1] = { (word:gsub("^%l", string.upper)), n } end
    end
    table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    return list
end

local function Fits(it, slot)
    local list = K.SLOTS[it.equip or ""]
    if not list then return false end
    for _, id in ipairs(list) do
        if id == slot then return true end
        if id == 18 and slot == 16 and not slots[18] then return true end
    end
    return slot == 17 and it.equip == "INVTYPE_WEAPON" and Call(CanDualWield) and true or false
end

local function Goes(id, link)
    if id == 0 then return Fits({ equip = select(4, K.ItemInstant(link)) }, 0) end
    return Call(C_PaperDollInfo and C_PaperDollInfo.CursorCanGoInSlot or CursorCanGoInSlot, id) == true
end

local function Ours()
    local f = GetMouseFoci and GetMouseFoci()[1] or not GetMouseFoci and V:IsMouseOver() and V
    while f do
        if f == V then return true end
        if f.IsForbidden and f:IsForbidden() then return false end
        f = f.GetParent and f:GetParent()
    end
    return false
end

local function DropAny()
    local best, low
    for _, s in ipairs(order) do
        if s:IsShown() and s.call then
            local level = s.id == picked and -2 or GetInventoryItemID("player", s.id) and (Level(s.id) or 0) or -1
            if not best or level < low then best, low = s.id, level end
        end
    end
    if best then Drop(best) end
end

local function Release(_, _, button)
    local had = button == "LeftButton" and V:IsShown() and K.Carried()
    if not had then return end
    C_Timer.After(0, function()
        local now = K.Carried()
        if not now or now.link ~= had.link or GetTime() - tried < 0.2 or not Ours() then return end
        for _, s in ipairs(order) do
            if s:IsShown() and s:IsMouseOver() then return Drop(s.id) end
        end
        DropAny()
    end)
end

local ear = CreateFrame("Frame")
ear:SetScript("OnEvent", Release)
local function Carry(now)
    local any = false
    if not V:IsShown() then now = nil end
    if now then P.Extras.FanShut() end
    for _, s in ipairs(order) do
        s.call = now and now.link and Goes(s.id, now.link) or nil
        s.gives = nil
        any = any or s.call == true
    end
    if any then ear:RegisterEvent("GLOBAL_MOUSE_UP") else ear:UnregisterEvent("GLOBAL_MOUSE_UP") end
    for _, s in ipairs(order) do
        s.mute = any and not s.call or nil
        Ring(s)
        s.Rest()
    end
end

local function Light(words)
    if not words or K.Carried() then return Carry(K.Carried()) end
    local any = false
    for _, s in ipairs(order) do
        local link = s:IsShown() and GetInventoryItemLink("player", s.id)
        local raw = link and Call((C_Item and C_Item.GetItemStats) or GetItemStats, link)
        s.gives = nil
        for key, n in pairs(type(raw) == "table" and raw or {}) do
            for _, word in ipairs(words) do
                if Safe(n) and n > 0 and key:find(word, 1, true) then s.gives, any = true, true end
            end
        end
    end
    for _, s in ipairs(order) do
        s.mute = any and not s.gives or nil
        Ring(s)
        s.Rest()
    end
end

local function FindAlts()
    wipe(alts)
    if not picked then return end
    K.Collect(K.BagList(), bag)
    for _, it in ipairs(bag) do
        if it.link and not it.red and Fits(it, picked) then alts[#alts + 1] = it end
    end
    table.sort(alts, function(a, b)
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
        return (a.name or "") < (b.name or "")
    end)
end

local function Better(id)
    if id == 0 then return false end
    local now = GetInventoryItemID("player", id) and Level(id) or 0
    for _, it in ipairs(bag) do
        if it.up and it.link and not it.red and (Safe(it.level) or 0) > now and Fits(it, id) then return true end
    end
    return false
end

local function Marks()
    for _, s in ipairs(order) do
        local link = GetInventoryItemLink("player", s.id)
        local now, max
        if link then now, max = Durability(s.id) end
        local runed, bare, gems
        s.lacks, runed, bare, gems = P.Extras.Lacks(s.id, link)
        P.Extras.Paint(s, Better(s.id), now, max, runed, bare, gems)
    end
end

local function Equip(it)
    if not it or it.locked or Fighting(picked) then return end
    P.Extras.Undress()
    ClearCursor()
    C_Container.PickupContainerItem(it.bag, it.slot)
    if CursorHasItem() then PickupInventoryItem(picked) end
    return true
end

local function Track(link)
    local info = link and not ns.IsForever and C_Item and C_Item.GetItemUpgradeInfo and Call(C_Item.GetItemUpgradeInfo, link)
    local now, max = type(info) == "table" and Safe(info.currentLevel), type(info) == "table" and Safe(info.maxLevel)
    if not (now and max and max > 0) then return end
    local name = API.IsSafeString(info.trackString) and info.trackString .. " " or ""
    return name .. now .. "/" .. max
end

local function PaintAlts(now)
    page = math.max(0, math.min(page, #alts - ALTS))
    for i, r in ipairs(V.alts) do
        local it = alts[page + i]
        r.item = it
        r:SetShown(it ~= nil and not full)
        if it then
            r.icon:SetTexture(it.icon)
            K.EdgeColor(r.edge, it.quality)
            r.name:SetText(it.name)
            local q = C.QUALITY[it.quality] or C.QUALITY[1]
            r.name:SetTextColor(q[1], q[2], q[3])
            local level = Safe(it.level)
            local on = V.trying ~= nil and V.trying == it.link
            local wait = V.loading ~= nil and V.loading == it.link
            r.info:SetText(on and "Trying it on" or wait and "Loading..." or level and level > 1 and "Item level " .. level or "")
            C.Paint(r.info, (on or wait) and "title" or "sub")
            local d = level and level - (now or 0) or 0
            r.diff:SetText(d > 0 and "+" .. d or d < 0 and d or "")
            if d > 0 then r.diff:SetTextColor(0.36, 0.88, 0.32) else r.diff:SetTextColor(0.92, 0.40, 0.32) end
        end
    end
    V.many:SetText(not full and #alts > ALTS and (page + 1) .. "-" .. math.min(page + ALTS, #alts) .. " of " .. #alts or "")
    V.none:SetShown(not full and #alts == 0)
end

local function PaintPiece()
    local s = slots[picked]
    local icon = s and GetInventoryItemTexture("player", picked)
    local level, link = nil, nil
    if s and picked ~= 0 then level, link = Level(picked) elseif s then link = GetInventoryItemLink("player", picked) end
    V.piece.icon:SetTexture(icon or s and s.empty)
    V.piece.icon:SetDesaturated(not icon)
    local quality = icon and Safe(GetInventoryItemQuality("player", picked)) or 1
    K.EdgeColor(V.piece.edge, quality)
    local q = C.QUALITY[quality] or C.QUALITY[1]
    local name = link and (K.ItemInfo(link) or link:match("%[(.-)%]"))
    V.name:SetText(name or "Nothing equipped")
    V.name:SetTextColor(q[1], q[2], q[3])
    local equip = link and select(4, K.ItemInstant(link))
    local spot = equip and equip ~= "" and _G[equip] or s and _G[(s.name or ""):upper() .. "SLOT"] or s and s.name
    V.spot:SetText(spot or "")
    if hall and hall.Line then hall.Line(V, name or "Nothing equipped", q, spot or "") end
    local text = level and level > 1 and "Item level " .. level or ""
    local track = Track(link)
    if track then text = (text ~= "" and s.lacks and "Level " .. level or text) .. "  |cffe0b060" .. track .. "|r" end
    if s and s.lacks then text = text .. (text ~= "" and "  " or "") .. "|cffeb7050" .. s.lacks .. "|r" end
    V.level:SetText(text)
    local list = Facts(link)
    local now, max = nil, nil
    if s then now, max = Durability(picked) end
    if max then
        if #list >= FACTS then for i = #list, FACTS, -1 do list[i] = nil end end
        list[#list + 1] = { "Durability", now .. " / " .. max, true }
    end
    for i, f in ipairs(V.facts) do
        local e = list[i]
        f.label:SetText(e and e[1] or "")
        f.value:SetText(e and (e[3] and e[2] or "+" .. (e[2] % 1 == 0 and e[2] or ("%.1f"):format(e[2]))) or "")
        f:SetShown(e ~= nil and not full)
    end
    return level
end

local function PaintFoot()
    local ok, _, equipped = pcall(GetAverageItemLevel)
    V.avg:SetText(ok and Safe(equipped) and equipped > 0 and math.floor(equipped + 0.5) or "-")
    local a, b = 0, 0
    for id in pairs(slots) do
        local now, max = Durability(id)
        if max then a, b = a + now, b + max end
    end
    V.wear:SetText(b > 0 and math.floor(a / b * 100 + 0.5) .. "%" or "-")
    if V.life then pcall(function()
        local life = UnitHealthMax("player")
        V.life:SetText(Safe(life) and life >= 100000 and AbbreviateLargeNumbers and AbbreviateLargeNumbers(life) or life)
    end) end
end

Refresh = function()
    if not (V and V:IsShown()) then return end
    if not picked then
        for _, id in ipairs(FIRST) do
            if slots[id] and GetInventoryItemID("player", id) then picked = id break end
        end
        picked = picked or (order[1] and order[1].id)
    end
    for _, s in ipairs(order) do PaintSlot(s) end
    for _, f in ipairs(V.brief) do f:SetShown(not full) end
    V.head2:SetText(full and (V.fullWord or "All attributes") or "Attributes")
    if hall then
        for _, f in ipairs(V.cardTop) do f:SetShown(not full) end
        for _, f in ipairs(V.sums) do f:SetShown(not full) end
        for _, f in ipairs(V.fullTop or {}) do f:SetShown(full) end
    else
        V.head2:ClearAllPoints()
        V.head2:SetPoint("TOP", V.attrs, "TOP", 0, -(full and 166 or 460))
        V.rule:SetShown(not full)
    end
    V.more.label:SetText(full and "Back" or "Show all")
    FindAlts()
    Marks()
    local level = PaintPiece()
    PaintAlts(level)
    P.Extras.FanKeep(picked, level, picked and GetInventoryItemLink("player", picked))
    if LIFT then
        V.liftWant = full and (hall and hall.FULL or 0) or not full and LIFT[#alts] or 0
        if full or V.wasFull or V.age or not V.lift then Lift(V.liftWant) end
        V.wasFull = full
    end
    P.PaintStats(V, K, full, hall)
    PaintFoot()
end

local queued
Queue = function()
    if queued or not (V and V:IsShown()) then return end
    queued = true
    C_Timer.After(0.1, function()
        queued = nil
        Refresh()
    end)
end

local CLASS_LIFT = 0.12
local function Title()
    local name, level, class, file = UnitName("player"), UnitLevel("player"), UnitClass("player")
    local c = file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
    V.title:SetText(API.IsSafeString(name) and name or "Character")
    if c then
        local function Lift(v) return v + (1 - v) * CLASS_LIFT end
        V.free:SetTextColor(Lift(c.r), Lift(c.g), Lift(c.b))
    end
    if hall then
        V.rank:SetText(Safe(level) or "")
        V.free:SetText(class or "")
    else
        V.free:SetText(("Level %s %s"):format(Safe(level) or "", class or ""))
    end
end

local function Rule(parent, y)
    local t = parent:CreateTexture(nil, "ARTWORK")
    local _, _, _, _, _, info = C.Texture("skin/01_divider_stepped")
    C.ApplyTexture(t, "skin/01_divider_stepped")
    t:SetSize(INNER_W, INNER_W * (info and info.h / info.w or 0.083))
    t:SetPoint("TOP", parent, "TOP", 0, -y)
    return t
end

local function Button(parent, w, text, click)
    local b = K.ArtButton(parent, "action_btn_secondary", w, 26)
    b.label = K.Text(b, 13, "text", "CENTER")
    b.label:SetPoint("CENTER")
    b.label:SetText(text)
    b:SetScript("OnClick", click)
    return b
end

local function BuildRight(frame)
    local right = CreateFrame("Frame", nil, frame)
    right:SetAllPoints(frame)
    V.card = right
    local p = CreateFrame("Button", nil, right)
    p:SetSize(BIG, BIG)
    p:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -Y.piece)
    p.art = CreateFrame("Frame", nil, p)
    p.art:SetSize(BIG, BIG)
    p.art:SetPoint("CENTER")
    p.edge, p.icon = C.Slot(p.art, BIG, "ARTWORK")
    p.edge:SetPoint("CENTER")
    p:SetScript("OnEnter", function(self)
        if not picked then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", picked)
    end)
    p:SetScript("OnLeave", NoTip)
    p:SetScript("OnClick", function()
        local link = picked and GetInventoryItemLink("player", picked)
        if link and IsModifiedClick() then HandleModifiedItemClick(link) end
    end)
    V.piece = p
    V.name = K.Text(right, 17)
    V.name:SetPoint("TOPLEFT", right, "TOPLEFT", 74, -Y.piece - 2)
    V.name:SetWidth(INNER_W - 74)
    V.spot = K.Text(right, 13, "sub")
    V.spot:SetPoint("TOPLEFT", V.name, "BOTTOMLEFT", 0, -5)
    V.level = K.Text(right, 13, "sub")
    V.level:SetPoint("TOPLEFT", V.spot, "BOTTOMLEFT", 0, -4)
    V.facts = {}
    for i = 1, FACTS do
        local f = CreateFrame("Frame", nil, right)
        f:SetSize(INNER_W, 21)
        f:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -(Y.facts + (i - 1) * 21))
        f.label = K.Text(f, 14, "sub")
        f.label:SetPoint("LEFT")
        f.value = K.Text(f, 14, "text", "RIGHT")
        f.value:SetPoint("RIGHT")
        V.facts[i] = f
    end
    local h = K.Text(right, 15, "title")
    h:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -Y.bags)
    h:SetText("In your bags")
    V.many = K.Text(right, 13, "sub", "RIGHT")
    V.many:SetPoint("TOPRIGHT", right, "TOPLEFT", INNER_W, -Y.bags - 2)
    V.none = K.Text(right, 13, "muted")
    V.none:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -Y.alts - 8)
    V.none:SetText("Nothing else for this slot")
    V.alts = {}
    local wheel = CreateFrame("Frame", nil, right)
    wheel:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -Y.bags + 4)
    wheel:SetSize(INNER_W, Y.alts - Y.bags + 2 * Y.step + 14)
    wheel:EnableMouseWheel(true)
    wheel:SetScript("OnMouseWheel", function(_, d)
        page = page - d
        PaintAlts(picked and picked ~= 0 and Level(picked) or nil)
    end)
    local wide = hall and (C.Art("equipWide") or 72) or 78
    for i = 1, ALTS do
        local r = CreateFrame("Button", nil, wheel)
        r:SetSize(INNER_W, Y.tall)
        r:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -(Y.alts + (i - 1) * Y.step))
        local back = r:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints(r)
        back:SetColorTexture(0.52, 0.38, 0.25, 0.14)
        r.edge, r.icon = C.Slot(r, 36, "ARTWORK")
        r.edge:SetPoint("CENTER", r, "LEFT", 22, 0)
        r.name = K.Text(r, 14)
        r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 48, -5)
        r.name:SetWidth(Y.stack and INNER_W - 56 or hall and 206 - wide or 160)
        r.info = K.Text(r, 13, "sub")
        r.info:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 48, 5)
        r.diff = K.Text(r, 15, nil, "RIGHT")
        r.diff:SetPoint("RIGHT", r, Y.stack and "BOTTOMRIGHT" or "RIGHT", hall and -12 - wide or -92, Y.stack and 17 or 0)
        local b = Button(r, wide, "Equip", function() Equip(r.item) end)
        b:SetPoint("RIGHT", r, Y.stack and "BOTTOMRIGHT" or "RIGHT", -6, Y.stack and 17 or 0)
        r:SetScript("OnEnter", function(self)
            if not self.item then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            pcall(GameTooltip.SetBagItem, GameTooltip, self.item.bag, self.item.slot)
            P.Extras.Compare(GameTooltip, self.item.link, picked and GetInventoryItemLink("player", picked))
        end)
        r:SetScript("OnLeave", NoTip)
        local lit = r:CreateTexture(nil, "BACKGROUND", nil, 1)
        lit:SetTexture(FX .. "row_glow.tga")
        lit:SetBlendMode("ADD")
        lit:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
        lit:SetPoint("TOPLEFT", r, "TOPLEFT", -10, 4)
        lit:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 10, -4)
        C.Feel(r, function(at, push) lit:SetAlpha(0.32 * at + 0.2 * push) end)
        b:HookScript("OnEnter", function() r.Feel(true) end)
        b:HookScript("OnLeave", function() r.Feel(false) end)
        r:SetScript("OnClick", function(self)
            if not self.item then return end
            if IsModifiedClick() then return HandleModifiedItemClick(self.item.link) end
            local function Show() PaintAlts(picked and picked ~= 0 and Level(picked) or nil) end
            P.Extras.Try(self.item.link, Show)
            Click()
            Show()
            self:GetScript("OnEnter")(self)
        end)
        V.alts[i] = r
    end
    if not hall then
        V.attrs = CreateFrame("Frame", nil, frame)
        V.attrs:SetSize(INNER_W, H - 24)
        V.head2 = K.Text(V.attrs, 15, "title", "CENTER")
    end
    local under = hall and not hall.side
    V.more = Button(under and V.attrs or frame, 130, "Show all", function()
        full = not full
        Click()
        Refresh()
    end)
    if under then
        V.more:SetPoint("TOP", V.attrs, "TOP", 0, -Y.foot)
    else
        V.more:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -Y.foot)
    end
    if not hall then
        Rule(frame, 132)
        V.rule = Rule(V.attrs, 480)
    end
    V.brief = { p, V.name, V.spot, V.level, h, wheel }
end

local function Native()
    native = true
    V:Hide()
end

local function Drag(f)
    f:EnableMouse(true)
    if Pad then Pad.Pass(f) end
    C.Draggable(f, V, function() M.db.profile.point = { "BOTTOMLEFT", "BOTTOMLEFT", V:GetLeft(), V:GetBottom() } end)
end

local function Number(on, x, w, word, role, y)
    local v = K.Text(on, 26, role, "CENTER")
    v:SetPoint("TOP", on, "TOPLEFT", x + w / 2, -y)
    local t = K.Text(on, 13, "sub", "CENTER")
    t:SetPoint("TOP", on, "TOPLEFT", x + w / 2, -y - 30)
    t:SetText(word)
    return v, t
end

local function Around(list, side)
    for i, n in ipairs(list) do
        local a = math.rad(FROM + (TO - FROM) * (i - 1) / (#list - 1))
        local s = BuildSlot(n, CX + side * R * math.sin(a), CY - R * math.cos(a))
        if s then s.turn = i - 1 end
    end
end

local function BuildHead()
    local head = CreateFrame("Frame", nil, V)
    head:SetPoint("TOPLEFT", V, "TOPLEFT", CX - 130, 0)
    head:SetSize(260, 52)
    head:SetFrameLevel(V:GetFrameLevel() + 5)
    Drag(head)
    V.head = head
    V.title = K.Text(head, 24, "title", "CENTER")
    V.title:SetPoint("TOP", head, "TOP", 0, -2)
    V.free = K.Text(head, 14, "sub", "CENTER")
    V.free:SetPoint("TOP", V.title, "BOTTOM", 0, -4)
end

local GROW = 1.03
local function Build()
    hall = P.Styles[M.db.profile.style]
    if hall then W, H, CX, CY, INNER_W, Y, LIFT = hall.W, hall.H, hall.CX, hall.CY, hall.INNER_W, hall.Y, hall.LIFT end
    V = K.Window("GonkastUICharacterFrame", W, H, true, true)
    V.size = (hall and hall.SIZE or 1) * GROW
    if hall then hall.Build(V, K, Drag) else BuildHead() end
    P.BuildStage(V, hall)
    V.tabs = {}
    local right = CreateFrame("Frame", nil, V)
    right:SetFrameLevel(V:GetFrameLevel() + 4)
    if hall then
        right:SetAllPoints(V)
    else
        right:SetPoint("TOPLEFT", V, "TOPLEFT", RIGHT_X, 0)
        right:SetSize(INNER_W, H - 24)
        Drag(right)
    end
    V.right = right
    local close
    if hall and hall.CloseButton then
        close = hall.CloseButton(right, V)
    else
        close = C.CloseButton(right)
        close:SetPoint("TOPRIGHT", right, "TOPRIGHT", hall and hall.CLOSE[1] or 4, hall and hall.CLOSE[2] or -12)
    end
    close:SetScript("OnClick", function()
        if InCombatLockdown() then CharacterFrame:Hide() else HideUIPanel(CharacterFrame) end
    end)
    V.close = close
    V.padClose = function() if P.Extras.FanOn() then P.Extras.FanShut(true) else close:Click() end end
    P.BuildModel()
    local card = hall and hall.Columns(V, K, right, Drag) or right
    BuildRight(card)
    if hall and hall.Numbers then
        hall.Numbers(V, Number, card)
    elseif hall and not hall.side then
        local half, a, b = INNER_W / 2, nil, nil
        V.avg, a = Number(V.attrs, 0, half, "Item level", "title", 238)
        V.wear, b = Number(V.attrs, half, half, "Durability", "text", 238)
        V.sums = { V.avg, a, V.wear, b }
    else
        local third, y = INNER_W / 3, Y.sums
        V.avg = Number(card, 0, third, "Item level", "title", y)
        V.life = Number(card, third, third, "Health", "text", y)
        V.wear = Number(card, third * 2, third, "Durability", "text", y)
        V.sums = {}
    end
    if hall then
        hall.Places(LEFT, RIGHT, function(n, x, y, i)
            local s = BuildSlot(n, x, y)
            if s then s.turn = i end
        end)
    else
        Around(LEFT, -1)
        Around(RIGHT, 1)
    end
    V.low = {}
    for i, n in ipairs(LOW) do
        local s = BuildSlot(n, CX, LOW_Y + 48, true)
        if s then
            s.turn, s.inX, s.inY = 7 + i, 0, 26
            V.low[#V.low + 1] = s
        end
    end
    local b = Button(card, 150, "Titles & sets", function(self) P.Extras.SetsMenu(self, Native) end)
    local at = hall and not hall.side and "TOP" or "TOPRIGHT"
    b:SetPoint(at, card, at, 0, -Y.foot)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Titles & sets", 1, 1, 1)
        GameTooltip:AddLine("Change your equipment set or your title, or open the game's own panel.", 1, 0.82, 0, true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", NoTip)
    P.Extras.Bind(V, K, Drag, hall and hall.FLAT, Refresh, Equip, hall and hall.Choose and function()
        hall.Choose(V, false)
        Click()
    end)
    V.Light = Light
    V.Reset = function()
        M.db.profile.point = false
        V:ClearAllPoints()
        V:SetPoint("LEFT", UIParent, "LEFT", 40, 20)
    end
    V:SetScript("OnUpdate", function(_, el)
        Animate(el)
        Yield()
        OnTop()
    end)
end

local function Low()
    local n = 0
    for _, s in ipairs(V.low) do
        local shown = s.real:IsShown()
        s:SetShown(shown)
        if shown then n = n + 1 end
    end
    if hall then
        local i = 0
        for _, s in ipairs(V.low) do
            if s:IsShown() then
                i = i + 1
                local x, y = hall.ArmPlace(i, n)
                s:ClearAllPoints()
                s:SetPoint("CENTER", V, "TOPLEFT", x, -y)
            end
        end
        return
    end
    local x = CX - (n * HEX + (n - 1) * HEX_GAP) / 2 + HEX / 2
    for _, s in ipairs(V.low) do
        if s:IsShown() then
            s:ClearAllPoints()
            s:SetPoint("CENTER", V, "TOPLEFT", x, -(LOW_Y + 48))
            x = x + HEX + HEX_GAP
        end
    end
end

local function Open()
    if native then return end
    Shrink(true)
    K.ApplyScale()
    local pt = M.db.profile.point
    if type(pt) == "table" and pt[1] then
        V:ClearAllPoints()
        V:SetPoint(pt[1], UIParent, pt[2] or pt[1], pt[3] or 0, pt[4] or 0)
    else
        V.Reset()
    end
    full, page = false, 0
    if hall and hall.Shut then hall.Shut(V) end
    V:Show()
    V:Raise()
    Low()
    Yield()
    for _, s in ipairs(order) do
        if s:IsShown() then Borrow(s.real, s) if Pad then Pad.Twin[s.real] = s.over end end
    end
    PlaceTabs()
    Title()
    P.OpenStage()
    V.lift = nil
    Refresh()
    V.age, V.swap = 0, nil
    P.LightStage()
    V.card:SetAlpha(1)
    for _, s in ipairs(order) do s.came, s.flash = nil, nil s.burst:Hide() end
    Carry(K.Carried())
    Entrance()
end

local function Shut()
    GiveBack()
    V:Hide()
    Shrink(false)
end

local learning
local LEARN = { PLAYER_EQUIPMENT_CHANGED = true, PLAYER_LEVEL_UP = true, COMBAT_RATING_UPDATE = true, MASTERY_UPDATE = true }
local function Learn()
    if learning then return end
    learning = true
    C_Timer.After(1, function()
        learning = nil
        P.LearnStats(V, K)
    end)
end

local EVENTS = { "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "UNIT_STATS", "UNIT_AURA", "UNIT_ATTACK_POWER", "UNIT_RANGED_ATTACK_POWER",
    "UNIT_RESISTANCES", "UNIT_MAXHEALTH", "COMBAT_RATING_UPDATE", "MASTERY_UPDATE", "PLAYER_AVG_ITEM_LEVEL_UPDATE", "UPDATE_INVENTORY_DURABILITY",
    "GET_ITEM_INFO_RECEIVED", "PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE", "SKILL_LINES_CHANGED", "BAG_UPDATE_COOLDOWN", "UNIT_MODEL_CHANGED", "CURRENCY_DISPLAY_UPDATE", "ITEM_LOCK_CHANGED" }

local function Ready()
    if V then return end
    Build()
    PaperDollFrame:HookScript("OnShow", function() if CharacterFrame:IsShown() then Open() end end)
    PaperDollFrame:HookScript("OnHide", Shut)
    V:HookScript("OnHide", function()
        if small and native then
            GiveBack()
            Shrink(false)
        end
        Unhelp()
        P.Extras.FanShut()
        NoTip()
        Carry()
    end)
    K.OnCarry(Carry)
    CharacterFrame:HookScript("OnHide", function() native = false end)
    hooksecurefunc(CharacterFrame, "SetScale", function(f, v)
        if small and v ~= 0.01 then
            small[2] = v
            f:SetScale(0.01)
        end
    end)
    C.OnRestyle(Queue)
    local ev = CreateFrame("Frame")
    for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event, unit)
        if not V:IsShown() then return LEARN[event] and not InCombatLockdown() and Learn() end
        if event == "PLAYER_XP_UPDATE" then return P.ReadXP() end
        if event:sub(1, 5) == "UNIT_" and unit ~= "player" then return end
        if event == "UNIT_MODEL_CHANGED" or event == "PLAYER_EQUIPMENT_CHANGED" then P.Dress() end
        if event == "PLAYER_EQUIPMENT_CHANGED" then Burst(unit) end
        if event == "CURRENCY_DISPLAY_UPDATE" then C_Timer.After(0, function() if V:IsShown() then PlaceTabs() end end) end
        if event == "PLAYER_LEVEL_UP" then C_Timer.After(1, Title) end
        Queue()
    end)
    Learn()
end

M.OnEnable = function()
    M.db.profile.clicks = nil
    local Bags = ns:GetModule("Bags", true)
    if V or not (Bags and Bags:IsEnabled() and Bags.kit and CharacterFrame and PaperDollFrame) then return end
    K = Bags.kit
    Call = K.Call
    if not InCombatLockdown() then return Ready() end
    local wait = CreateFrame("Frame")
    wait:RegisterEvent("PLAYER_REGEN_ENABLED")
    wait:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        Ready()
    end)
end
