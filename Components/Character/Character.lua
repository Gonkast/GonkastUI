local _, ns = ...

local M = ns:NewModule("Character")
M.label = "Character"
M.standDowns = { "CharacterStatsClassic", "DejaCharacterStats", "BetterCharacterPanel" }
M.defaults = { profile = { point = false } }

local C = ns.Canvas
local Pad = ns.Pad
local API = ns.API

local W, H = 984, 676
local CX, CY, R = 290, 342, 262
local FROM, TO = 27, 134
local COIN, HEX, HEX_GAP = 64, 84, 14
local WHEEL, SHADE = 480, 700
local LOW_Y = 556
local RIGHT_X, INNER_W = 612, 344
local BIG = 60
local ALT_H, ALTS = 42, 2
local FACTS = 4
local SHORT, FULL = 8, 32
local STAT_Y, FULL_Y, STAT_H = 512, 194, 22
local MEDAL, HEXF = "skin/06_circular_medallion", "skin/hex_frame"
local FX = "Interface\\AddOns\\GonkastUI\\Media\\FX\\"
local DISC = "Interface\\AddOns\\GonkastUI\\Media\\Masks\\circle"
local HOLE = "Interface\\AddOns\\GonkastUI\\Media\\Masks\\porthole"
local GOLD = { 1, 0.78, 0.31 }
local STIFF, DAMP = 520, 27
local HOVER, PRESS = 1.12, 0.9
local WAVE, SLIDE, OPEN = 0.022, 0.24, 0.62
local FLASH, SWAP = 0.5, 0.2
local TURN = 0.012
local ZOOM_STEP, FACE = 0.2, 0.85
local BODY_W, BODY_H, PORT, DROP = 370, 460, 300, 20
local XP_ALPHA, XP_WAIT = 0.62, 0.25
local LEVEL = 40
local WORDS = { Character = "Character", Reputation = "Reputation", Skills = "Skills", PVP = "PvP", Currency = "Currency", Statistics = "Statistics" }
local PANES = { Character = "PaperDollFrame", Reputation = "ReputationFrame", Skills = "SkillsFrame", PVP = "PVPRankFrame", Currency = "TokenFrame" }
local LEFT = { "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist" }
local RIGHT = { "Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1" }
local LOW = { "MainHand", "SecondaryHand", "Ranged", "Ammo" }
local FIRST = { 16, 5, 1, 7, 8, 10, 3, 6, 9, 15, 2, 11, 13, 17, 18 }
local IN_COMBAT = { [16] = true, [17] = true, [18] = true, [0] = true }
local PRIORITY = { "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT", "ARMOR", "ATTACK_AP", "RANGED_ATTACK_AP", "SPELLPOWER",
    "CRITCHANCE", "HASTE", "MASTERY", "VERSATILITY", "HITCHANCE", "DODGE", "PARRY", "BLOCK", "DEFENSE" }

local BRIEF = { ATTACK_AP = "Attack", RANGED_ATTACK_AP = "Ranged", CRITCHANCE = "Critical", SPELLPOWER = "Spells", HITCHANCE = "Hit" }

local V, K, Call
local slots, order, held, hooked, stats, bag, alts = {}, {}, {}, {}, {}, {}, {}
local picked, page, full, native = nil, 0, false, false
local Refresh, Queue

local function Safe(v) return API.IsSafeNumber(v) and v or nil end
local function NoTip() GameTooltip:Hide() end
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
        f:SetFrameLevel(V:GetFrameLevel() + LEVEL)
        f:SetAlpha(0)
        f:ClearAllPoints()
        f:SetPoint("CENTER", over, "CENTER")
        f:SetSize(over:GetWidth() + (grow or 0), over:GetHeight() + (grow or 0))
        h.busy = nil
    end)
end

local function OnTop()
    local level, strata = V:GetFrameLevel() + LEVEL, V:GetFrameStrata()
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
            t.text = K.Text(t, 13, nil, "CENTER")
            t.text:SetPoint("CENTER")
            V.tabs[i] = t
        end
        local e = list[i]
        t.id, t.pane = e.id, e.pane
        t.text:SetText(e.word)
        C.Paint(t.text, e.id == 1 and "title" or "text")
        t.wide = math.ceil(t.text:GetStringWidth() or 60)
        sum = sum + t.wide
    end
    local gap = math.max(4, math.min(26, (INNER_W - sum) / math.max(1, #list - 1)))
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

local function PaintSlot(s)
    local icon = GetInventoryItemTexture("player", s.id)
    local quality = icon and Safe(GetInventoryItemQuality("player", s.id))
    s.icon:SetTexture(icon or s.empty)
    s.icon:SetDesaturated(not icon)
    s.icon:SetAlpha(icon and 1 or 0.45)
    K.EdgeColor(s.edge, quality)
    local now = icon and Durability(s.id)
    s.icon:SetVertexColor(1, now == 0 and 0.25 or 1, now == 0 and 0.25 or 1)
    if s.id == 0 then
        s.n:SetText(icon and Safe(GetInventoryItemCount("player", 0)) or "")
    else
        local level = icon and Level(s.id)
        s.n:SetText(level and level > 1 and level or "")
    end
    s.glow:SetShown(s.id == picked)
    s.rim:SetShown(s.id == picked)
    pcall(function()
        local start, length, on = GetInventoryItemCooldown("player", s.id)
        s.cd:SetCooldown(on ~= 0 and start or 0, on ~= 0 and length or 0)
    end)
end

local function Pick(id)
    picked, page = id, 0
    full = false
    V.swap = 0
    Click()
    Refresh()
end

local function Free(s)
    local wait = CursorHasItem and CursorHasItem() or SpellIsTargeting and SpellIsTargeting()
        or IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown()
    return not wait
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
    local shape = hex and C.SkinTga("hexagon") or DISC
    local _, _, _, _, _, info = C.Texture(key)
    local hole = hex and info and info.rect or { x = 0.13, y = 0.13, w = 0.74, h = 0.74 }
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
    local frame = a:CreateTexture(nil, "ARTWORK", nil, hex and 5 or 0)
    frame:SetSize(w, h)
    frame:SetPoint("CENTER")
    C.ApplyTexture(frame, key)
    C.Shadow(a, frame, key)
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
    if hex then C.InnerShadow(a, frame, HEXF, "ARTWORK", 4) inner:Hide() else C.ApplyTexture(inner, "fx/round_inner_shadow") end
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
    s.n = K.Text(top, 12, "text", "CENTER")
    s.n:SetPoint("BOTTOM", a, "BOTTOM", 0, h * (hex and 0.17 or 0.11))
    s.burst = top:CreateTexture(nil, "OVERLAY")
    s.burst:SetTexture(FX .. "soft_light.tga")
    s.burst:SetBlendMode("ADD")
    s.burst:SetPoint("CENTER")
    s.burst:Hide()
    s.art, s.wide = a, w
end

local function BuildSlot(name, x, y, hex)
    local real = _G["Character" .. name .. "Slot"]
    if not real then return end
    local ok, id, empty = pcall((C_PaperDollInfo and C_PaperDollInfo.GetInventorySlotInfo) or GetInventorySlotInfo, name .. "Slot")
    if not (ok and id) then return end
    local s = CreateFrame("Frame", nil, V)
    local tall = COIN
    if hex then
        local _, _, _, _, _, info = C.Texture(HEXF)
        tall = info and info.h and info.w and HEX * info.h / info.w or HEX * 1.145
    end
    s:SetSize(hex and HEX or COIN, tall)
    s:SetPoint("CENTER", V, "TOPLEFT", x, -y)
    s:SetFrameLevel(V:GetFrameLevel() + 6)
    s.id, s.empty, s.real, s.name = id, empty, real, name
    s.inX, s.inY = (CX - x) * 0.22, (y - CY) * 0.22
    s.size, s.speed, s.want, s.heat = 1, 0, 1, 0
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
    b:SetScript("OnLeave", function() s.hot = nil Aim(1) end)
    b:SetScript("OnHide", function() s.hot = nil Aim(1) end)
    b:SetScript("OnMouseDown", function() Aim(PRESS) end)
    b:SetScript("OnMouseUp", function() Aim(s.hot and HOVER or 1) end)
    b:SetScript("OnClick", function() Pick(id) end)
    b:SetScript("OnDragStart", function() PickupInventoryItem(id) end)
    b:SetScript("OnReceiveDrag", function() PickupInventoryItem(id) end)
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
        if math.abs(s.want - s.size) < 0.002 and math.abs(s.speed) < 0.02 and math.abs(heat - s.heat) < 0.01 then
            s.size, s.speed, s.heat, s.busy = s.want, 0, heat, nil
        end
        s.art:SetScale(s.size)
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

local function Zoom(z)
    local m = V.model
    V.zoom = z
    m:SetSize(BODY_W + (PORT - BODY_W) * z, BODY_H + (PORT - BODY_H) * z)
    m:ClearAllPoints()
    m:SetPoint("CENTER", V, "TOPLEFT", CX, -(CY - DROP * (1 - z)))
    if m.SetPortraitZoom then m:SetPortraitZoom(FACE * z) end
    V.front:SetAlpha(math.min(1, z * 2.5))
    V.front:SetShown(z > 0)
end

local function PaintXP(v)
    V.xp = v
    local bars = ns:GetModule("StatusBars", true)
    for _, cd in ipairs(V.fills) do
        if bars and bars.Progress then bars.Progress(cd, v) else cd:Hide() end
    end
end

local function ReadXP()
    local bars = ns:GetModule("StatusBars", true)
    if not (bars and bars.XPState) then V.xpWant = 0 return end
    local _, maxed, cur, max = bars.XPState()
    V.xpWant = not maxed and Safe(cur) and Safe(max) and max > 0 and math.min(1, cur / max) or 0
    local c = C.ClassFill("player") or GOLD
    local r, g, b = C.FillColor(c[1], c[2], c[3])
    local art = C.Texture("skin/xp_fill_ring") .. "_big"
    local size = WHEEL * C.Art("xpFill")
    for _, cd in ipairs(V.fills) do
        if cd.art ~= art then
            cd.art = art
            cd:SetSwipeTexture(art)
            cd:SetSize(size, size)
        end
        cd:SetSwipeColor(r, g, b, XP_ALPHA)
    end
end

local function Toward(now, want, el, rate)
    now = now + (want - now) * (1 - math.exp(-rate * el))
    return math.abs(want - now) < 0.002 and want or now
end

local function Animate(el)
    el = math.min(el or 0, 0.033)
    if V.zoom ~= V.zoomWant then Zoom(Toward(V.zoom, V.zoomWant, el, 11)) end
    if V.xp ~= V.xpWant and (V.age or OPEN) > XP_WAIT then PaintXP(Toward(V.xp, V.xpWant, el, 5)) end
    if V.age then
        V.age = V.age + el
        Entrance()
    end
    for _, s in ipairs(order) do
        if s.busy or s.flash then Settle(s, el) end
    end
    if V.swap then
        V.swap = V.swap + el
        local e = Ease(V.swap / SWAP)
        V.card:SetAlpha(0.15 + 0.85 * e)
        V.piece.art:SetScale(0.86 + 0.14 * e + 0.05 * math.sin(math.pi * e))
        if e >= 1 then V.swap = nil end
    end
    local s = slots[picked]
    if s then
        V.beat = (V.beat or 0) + el
        s.glow:SetAlpha(0.62 + 0.16 * math.sin(V.beat * 2.4))
    end
end

local function StatFrame(i)
    local f = stats[i]
    if f then return f end
    f = CreateFrame("Frame", nil, V.right)
    f:SetHeight(20)
    f:EnableMouse(true)
    f.Label = K.Text(f, 13, "sub")
    f.Label:SetPoint("LEFT")
    f.Value = K.Text(f, 13, "text", "RIGHT")
    f.Value:SetPoint("RIGHT")
    f.Background = f:CreateTexture(nil, "BACKGROUND")
    f.Background:SetAlpha(0)
    f:SetScript("OnEnter", function(self)
        if self.onEnterFunc then
            if not pcall(self.onEnterFunc, self) then GameTooltip:Hide() end
        elseif self.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            pcall(GameTooltip.SetText, GameTooltip, self.tooltip)
            if self.tooltip2 then pcall(GameTooltip.AddLine, GameTooltip, self.tooltip2, 1, 0.82, 0, true) end
            if self.tooltip3 then pcall(GameTooltip.AddLine, GameTooltip, self.tooltip3, 1, 0.82, 0, true) end
            GameTooltip:Show()
        end
    end)
    f:SetScript("OnLeave", NoTip)
    stats[i] = f
    return f
end

local function Wanted(stat, spec, role)
    if stat.primary and spec then
        local ok, main = pcall(function() return select(6, C_SpecializationInfo.GetSpecializationInfo(spec, false, false, nil, UnitSex("player"))) end)
        if ok and main and stat.primary ~= main then return false end
    end
    if stat.roles then
        local found = false
        for _, r in pairs(stat.roles) do found = found or r == role end
        if not found then return false end
    end
    if stat.showFunc then
        local ok, show = pcall(stat.showFunc)
        return ok and show and true or false
    end
    return true
end

local function StatList()
    local list = {}
    if type(PAPERDOLL_STATCATEGORIES) ~= "table" or type(PAPERDOLL_STATINFO) ~= "table" then return list end
    local spec = C_SpecializationInfo and Call(C_SpecializationInfo.GetSpecialization)
    local role = spec and Call(GetSpecializationRoleEnum, spec)
    for _, cat in ipairs(PAPERDOLL_STATCATEGORIES) do
        if cat.unit ~= "pet" then
            for _, stat in ipairs(cat.stats) do
                if PAPERDOLL_STATINFO[stat.stat] and Wanted(stat, spec, role) then list[#list + 1] = stat end
            end
        end
    end
    if not full then
        local rank = {}
        for i, k in ipairs(PRIORITY) do rank[k] = i end
        for i, s in ipairs(list) do rank[s.stat] = rank[s.stat] or (100 + i) end
        table.sort(list, function(a, b) return rank[a.stat] < rank[b.stat] end)
    end
    return list
end

local function PaintStats()
    local n, most = 0, full and FULL or SHORT
    local cols, gap = 2, 28
    local w = (INNER_W - gap * (cols - 1)) / cols
    local list = StatList()
    for _, stat in ipairs(list) do
        if n < most then
            local f = StatFrame(n + 1)
            f.onEnterFunc, f.UpdateTooltip, f.tooltip, f.tooltip2, f.tooltip3, f.numericValue = nil, nil, nil, nil, nil, nil
            f:SetScript("OnUpdate", nil)
            local ok = pcall(PAPERDOLL_STATINFO[stat.stat].updateFunc, f, "player")
            f:SetScript("OnUpdate", nil)
            local same
            if ok and stat.hideAt then
                local safe, eq = pcall(function() return f.numericValue == stat.hideAt end)
                same = safe and eq
            end
            if ok and not same then
                local text = f.Label:GetText()
                if API.IsSafeString(text) then f.Label:SetText((text:gsub(":%s*$", ""))) end
                if not full and BRIEF[stat.stat] then f.Label:SetText(BRIEF[stat.stat]) end
                f:SetSize(w, 20)
                f.Label:SetWidth(w - 44)
                f:ClearAllPoints()
                f:SetPoint("TOPLEFT", V.right, "TOPLEFT", (n % cols) * (w + gap), -((full and FULL_Y or STAT_Y) + math.floor(n / cols) * STAT_H))
                f:Show()
                n = n + 1
            else
                f:Hide()
            end
        end
    end
    for i = n + 1, #stats do stats[i]:Hide() end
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

local function Fits(it)
    local list = K.SLOTS[it.equip or ""]
    if not list then return false end
    for _, id in ipairs(list) do
        if id == picked then return true end
        if id == 18 and picked == 16 and not slots[18] then return true end
    end
    return picked == 17 and it.equip == "INVTYPE_WEAPON" and Call(CanDualWield) and true or false
end

local function FindAlts()
    wipe(alts)
    if not picked then return end
    K.Collect(K.BagList(), bag)
    for _, it in ipairs(bag) do
        if it.link and not it.red and Fits(it) then alts[#alts + 1] = it end
    end
    table.sort(alts, function(a, b)
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
        return (a.name or "") < (b.name or "")
    end)
end

local function Equip(it)
    if not it or it.locked then return end
    if InCombatLockdown() and not IN_COMBAT[picked] then
        UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT or "You can't do that while in combat", 1, 0.3, 0.3)
        return
    end
    ClearCursor()
    C_Container.PickupContainerItem(it.bag, it.slot)
    if CursorHasItem() then PickupInventoryItem(picked) end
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
            r.info:SetText(level and level > 1 and "Item level " .. level or "")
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
    V.level:SetText(level and level > 1 and "Item level " .. level or "")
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
    pcall(function()
        local life = UnitHealthMax("player")
        V.life:SetText(Safe(life) and life >= 100000 and AbbreviateLargeNumbers and AbbreviateLargeNumbers(life) or life)
    end)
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
    V.head2:SetText(full and "All attributes" or "Attributes")
    V.head2:ClearAllPoints()
    V.head2:SetPoint("TOP", V.right, "TOP", 0, -(full and 166 or 460))
    V.rule:SetShown(not full)
    V.more.label:SetText(full and "Back" or "Show all")
    FindAlts()
    PaintAlts(PaintPiece())
    PaintStats()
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

local function Title()
    local name, level, class = UnitName("player"), UnitLevel("player"), UnitClass("player")
    V.title:SetText(API.IsSafeString(name) and name or "Character")
    V.free:SetText(("Level %s %s"):format(Safe(level) or "", class or ""))
end

local function Dress()
    V.model:SetUnit("player")
    V.model:SetFacing(V.model.turn or 0)
    if V.zoom > 0 then Zoom(V.zoom) end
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
    b.label = K.Text(b, 12, "text", "CENTER")
    b.label:SetPoint("CENTER")
    b.label:SetText(text)
    b:SetScript("OnClick", click)
    return b
end

local function BuildModel()
    local m = CreateFrame("PlayerModel", nil, V)
    m:SetPoint("CENTER", V, "TOPLEFT", CX, -(CY - DROP))
    m:SetSize(BODY_W, BODY_H)
    m:SetFrameLevel(V:GetFrameLevel() + 3)
    m:EnableMouse(true)
    if Pad then Pad.Pass(m) end
    m:EnableMouseWheel(true)
    m:SetScript("OnMouseWheel", function(_, d)
        V.zoomWant = math.max(0, math.min(1, V.zoomWant + d * ZOOM_STEP))
    end)
    m:SetScript("OnModelLoaded", function() if V.zoom > 0 then Zoom(V.zoom) end end)
    m.turn = 0
    local from
    m:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then from = GetCursorPosition() end end)
    m:SetScript("OnMouseUp", function() from = nil end)
    m:SetScript("OnHide", function() from = nil end)
    m:SetScript("OnUpdate", function(self)
        if not from then return end
        local x = GetCursorPosition()
        if x ~= from then
            self.turn = self.turn + (x - from) * TURN
            from = x
            self:SetFacing(self.turn)
        end
    end)
    V.model = m
    V.zoom, V.zoomWant = 0, 0
end

local function BuildRight(frame)
    local right = CreateFrame("Frame", nil, frame)
    right:SetAllPoints(frame)
    V.card = right
    local p = CreateFrame("Button", nil, right)
    p:SetSize(BIG, BIG)
    p:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -172)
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
    V.name:SetPoint("TOPLEFT", right, "TOPLEFT", 74, -174)
    V.name:SetWidth(INNER_W - 74)
    V.spot = K.Text(right, 13, "sub")
    V.spot:SetPoint("TOPLEFT", V.name, "BOTTOMLEFT", 0, -5)
    V.level = K.Text(right, 13, "sub")
    V.level:SetPoint("TOPLEFT", V.spot, "BOTTOMLEFT", 0, -4)
    V.facts = {}
    for i = 1, FACTS do
        local f = CreateFrame("Frame", nil, right)
        f:SetSize(INNER_W, 21)
        f:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -(240 + (i - 1) * 21))
        f.label = K.Text(f, 14, "sub")
        f.label:SetPoint("LEFT")
        f.value = K.Text(f, 14, "text", "RIGHT")
        f.value:SetPoint("RIGHT")
        V.facts[i] = f
    end
    local h = K.Text(right, 15, "title")
    h:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -334)
    h:SetText("In your bags")
    V.many = K.Text(right, 12, "sub", "RIGHT")
    V.many:SetPoint("TOPRIGHT", right, "TOPLEFT", INNER_W, -336)
    V.none = K.Text(right, 13, "muted")
    V.none:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -366)
    V.none:SetText("Nothing else for this slot")
    V.alts = {}
    local wheel = CreateFrame("Frame", nil, right)
    wheel:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -330)
    wheel:SetSize(INNER_W, 130)
    wheel:EnableMouseWheel(true)
    wheel:SetScript("OnMouseWheel", function(_, d)
        page = page - d
        PaintAlts(picked and picked ~= 0 and Level(picked) or nil)
    end)
    for i = 1, ALTS do
        local r = CreateFrame("Button", nil, wheel)
        r:SetSize(INNER_W, ALT_H)
        r:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -(358 + (i - 1) * (ALT_H + 4)))
        local back = r:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints(r)
        back:SetColorTexture(0.52, 0.38, 0.25, 0.14)
        r.edge, r.icon = C.Slot(r, 36, "ARTWORK")
        r.edge:SetPoint("CENTER", r, "LEFT", 22, 0)
        r.name = K.Text(r, 14)
        r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 48, -5)
        r.name:SetWidth(160)
        r.info = K.Text(r, 12, "sub")
        r.info:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 48, 5)
        r.diff = K.Text(r, 15, nil, "RIGHT")
        r.diff:SetPoint("RIGHT", r, "RIGHT", -92, 0)
        local b = Button(r, 78, "Equip", function() Equip(r.item) end)
        b:SetPoint("RIGHT", r, "RIGHT", -6, 0)
        r:SetScript("OnEnter", function(self)
            if not self.item then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            pcall(GameTooltip.SetBagItem, GameTooltip, self.item.bag, self.item.slot)
        end)
        r:SetScript("OnLeave", NoTip)
        r:SetScript("OnClick", function(self)
            if self.item and IsModifiedClick() then HandleModifiedItemClick(self.item.link) end
        end)
        V.alts[i] = r
    end
    V.head2 = K.Text(frame, 15, "title", "CENTER")
    V.more = Button(frame, 130, "Show all", function()
        full = not full
        Click()
        Refresh()
    end)
    V.more:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -614)
    Rule(frame, 132)
    V.rule = Rule(frame, 480)
    V.brief = { p, V.name, V.spot, V.level, h, wheel }
end

local function Native()
    native = true
    V:Hide()
end

local function Drag(f)
    f:EnableMouse(true)
    if Pad then Pad.Pass(f) end
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() V:StartMoving() end)
    f:SetScript("OnDragStop", function()
        V:StopMovingOrSizing()
        M.db.profile.point = { "BOTTOMLEFT", "BOTTOMLEFT", V:GetLeft(), V:GetBottom() }
    end)
end

local function Glow(parent, file, size, layer, sub, r, g, b, a)
    local t = parent:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(FX .. file)
    t:SetSize(size, size)
    t:SetPoint("CENTER", V, "TOPLEFT", CX, -CY)
    t:SetVertexColor(r, g, b, a)
    return t
end

local function Fill(parent, level)
    local cd = CreateFrame("Cooldown", nil, parent)
    local size = WHEEL * C.Art("xpFill")
    cd:SetSize(size, size)
    cd:SetPoint("CENTER", parent, "CENTER")
    cd:SetFrameLevel(level)
    cd:EnableMouse(false)
    cd:SetSwipeTexture((C.Texture("skin/xp_fill_ring")) .. "_big")
    cd:SetDrawEdge(false)
    cd:SetDrawBling(false)
    cd:SetHideCountdownNumbers(true)
    cd:SetReverse(false)
    cd:Hide()
    V.fills[#V.fills + 1] = cd
end

local function BuildStage()
    local st = CreateFrame("Frame", nil, V)
    st:SetAllPoints(V)
    st:SetFrameLevel(V:GetFrameLevel() + 1)
    Glow(st, "round_shade.tga", SHADE, "BACKGROUND", -8, 0.04, 0.028, 0.02, 0.92)
    for i = 1, 2 do
        local t = st:CreateTexture(nil, "BACKGROUND", nil, -7)
        t:SetTexture(FX .. "dialogue_shade.tga")
        if t.SetTextureSliceMargins then t:SetTextureSliceMargins(48, 48, 48, 48) end
        t:SetPoint("TOPLEFT", V, "TOPLEFT", RIGHT_X - 44, 20)
        t:SetPoint("BOTTOMRIGHT", V, "BOTTOMRIGHT", 16, -14)
        t:SetAlpha(i == 1 and 1 or 0.9)
    end
    local box = CreateFrame("Frame", nil, st)
    box:SetSize(WHEEL, WHEEL)
    box:SetPoint("CENTER", V, "TOPLEFT", CX, -CY)
    local wheel = box:CreateTexture(nil, "BACKGROUND", nil, -4)
    wheel:SetAllPoints(box)
    C.ApplyTexture(wheel, "skin/10_xp_wheel")
    Glow(st, "soft_light.tga", 520, "ARTWORK", 0, 1, 0.70, 0.34, 0.42)
    V.stage, V.wheelBox = st, box
    box:SetFrameLevel(st:GetFrameLevel())
    V.fills = {}
    Fill(box, st:GetFrameLevel() + 1)
    local front = CreateFrame("Frame", nil, box)
    front:SetAllPoints(box)
    front:SetFrameLevel(V:GetFrameLevel() + 4)
    local rim = front:CreateTexture(nil, "ARTWORK")
    rim:SetAllPoints(front)
    C.ApplyTexture(rim, "skin/10_xp_wheel")
    local hole = front:CreateMaskTexture()
    hole:SetTexture(HOLE)
    hole:SetAllPoints(front)
    rim:AddMaskTexture(hole)
    Fill(front, front:GetFrameLevel() + 1)
    front:Hide()
    V.front, V.xp, V.xpWant = front, 0, 0
end

local function Number(x, w, word, role)
    local v = K.Text(V.right, 26, role, "CENTER")
    v:SetPoint("TOP", V.right, "TOPLEFT", x + w / 2, -84)
    local t = K.Text(V.right, 12, "sub", "CENTER")
    t:SetPoint("TOP", V.right, "TOPLEFT", x + w / 2, -114)
    t:SetText(word)
    return v
end

local function Around(list, side)
    for i, n in ipairs(list) do
        local a = math.rad(FROM + (TO - FROM) * (i - 1) / (#list - 1))
        local s = BuildSlot(n, CX + side * R * math.sin(a), CY - R * math.cos(a))
        if s then s.turn = i - 1 end
    end
end

local function Build()
    V = K.Window("GonkastUICharacterFrame", W, H, true, true)
    BuildStage()
    local head = CreateFrame("Frame", nil, V)
    head:SetPoint("TOPLEFT", V, "TOPLEFT", CX - 130, 0)
    head:SetSize(260, 52)
    head:SetFrameLevel(V:GetFrameLevel() + 5)
    Drag(head)
    V.head = head
    V.title = K.Text(head, 24, "title", "CENTER")
    V.title:SetPoint("TOP", head, "TOP", 0, -2)
    V.free = K.Text(head, 13, "sub", "CENTER")
    V.free:SetPoint("TOP", V.title, "BOTTOM", 0, -4)
    V.tabs = {}
    local right = CreateFrame("Frame", nil, V)
    right:SetPoint("TOPLEFT", V, "TOPLEFT", RIGHT_X, 0)
    right:SetSize(INNER_W, H - 24)
    right:SetFrameLevel(V:GetFrameLevel() + 4)
    Drag(right)
    V.right = right
    local close = K.ArtButton(right, "close_button_x", 26, 26)
    close:SetPoint("TOPRIGHT", right, "TOPRIGHT", 4, -12)
    close:SetScript("OnClick", function()
        if InCombatLockdown() then CharacterFrame:Hide() else HideUIPanel(CharacterFrame) end
    end)
    V.close = close
    BuildModel()
    BuildRight(right)
    local third = INNER_W / 3
    V.avg = Number(0, third, "Item level", "title")
    V.life = Number(third, third, "Health", "text")
    V.wear = Number(third * 2, third, "Durability", "text")
    Around(LEFT, -1)
    Around(RIGHT, 1)
    V.low = {}
    for i, n in ipairs(LOW) do
        local s = BuildSlot(n, CX, LOW_Y + 48, true)
        if s then
            s.turn, s.inX, s.inY = 7 + i, 0, 26
            V.low[#V.low + 1] = s
        end
    end
    local b = Button(right, 150, "Titles & sets", Native)
    b:SetPoint("TOPRIGHT", right, "TOPRIGHT", 0, -614)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Titles & sets", 1, 1, 1)
        GameTooltip:AddLine("Opens the game's own panel, with titles, equipment sets and your pet.", 1, 0.82, 0, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", NoTip)
    V.Reset = function()
        M.db.profile.point = false
        V:ClearAllPoints()
        V:SetPoint("LEFT", UIParent, "LEFT", 40, 20)
    end
    V:SetScript("OnUpdate", function(_, el)
        Animate(el)
        OnTop()
        local free = Free()
        if free ~= V.loose then
            V.loose = free
            for _, s in ipairs(order) do s.over:SetShown(free and s:IsShown()) end
        end
    end)
end

local function Low()
    local n = 0
    for _, s in ipairs(V.low) do
        local shown = s.real:IsShown()
        s:SetShown(shown)
        s.over:SetShown(shown)
        if shown then n = n + 1 end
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
    V:Show()
    V:Raise()
    Low()
    for _, s in ipairs(order) do
        if s:IsShown() then Borrow(s.real, s) end
    end
    PlaceTabs()
    Title()
    Dress()
    Refresh()
    V.age, V.swap = 0, nil
    V.zoomWant = 0
    Zoom(0)
    ReadXP()
    PaintXP(0)
    V.card:SetAlpha(1)
    for _, s in ipairs(order) do s.came, s.flash = nil, nil s.burst:Hide() end
    Entrance()
end

local function Shut()
    GiveBack()
    V:Hide()
    Shrink(false)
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
        NoTip()
    end)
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
        if not V:IsShown() then return end
        if event == "PLAYER_XP_UPDATE" then return ReadXP() end
        if event:sub(1, 5) == "UNIT_" and unit ~= "player" then return end
        if event == "UNIT_MODEL_CHANGED" or event == "PLAYER_EQUIPMENT_CHANGED" then Dress() end
        if event == "PLAYER_EQUIPMENT_CHANGED" then Burst(unit) end
        if event == "CURRENCY_DISPLAY_UPDATE" then C_Timer.After(0, function() if V:IsShown() then PlaceTabs() end end) end
        if event == "PLAYER_LEVEL_UP" then C_Timer.After(1, Title) end
        Queue()
    end)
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
