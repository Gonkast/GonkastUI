local _, ns = ...

local M = ns:NewModule("Character")
M.label = "Character"
M.standDowns = { "CharacterStatsClassic", "DejaCharacterStats", "BetterCharacterPanel" }
M.defaults = { profile = { point = false } }

local C = ns.Canvas
local Pad = ns.Pad
local API = ns.API

local W, H, TOP, BODY = 860, 600, 72, 452
local LEFT_X, LEFT_W, RIGHT_X, RIGHT_W = 22, 396, 430, 408
local CELL, STEP = 44, 53
local INNER_X, INNER_W = 20, 366
local BIG = 72
local ALT_H, ALTS = 42, 2
local FACTS = 4
local SHORT, FULL = 9, 32
local TURN = 0.012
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

local function PlaceTabs()
    local list, right = Tabs(), -44
    for _, t in ipairs(V.tabs) do t:Hide() end
    for i = #list, 1, -1 do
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
            t.text = K.Text(t, 14, nil, "CENTER")
            t.text:SetPoint("CENTER")
            V.tabs[i] = t
        end
        local e = list[i]
        t.id, t.pane = e.id, e.pane
        t.text:SetText(e.word)
        C.Paint(t.text, e.id == 1 and "title" or "text")
        t:SetWidth(math.ceil(t.text:GetStringWidth() or 60) + 14)
        t:ClearAllPoints()
        t:SetPoint("RIGHT", V.head, "RIGHT", right, 0)
        t:Show()
        right = right - t:GetWidth()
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
    pcall(function()
        local start, length, on = GetInventoryItemCooldown("player", s.id)
        s.cd:SetCooldown(on ~= 0 and start or 0, on ~= 0 and length or 0)
    end)
end

local function Pick(id)
    picked, page = id, 0
    full = false
    Click()
    Refresh()
end

local function Free(s)
    local wait = CursorHasItem and CursorHasItem() or SpellIsTargeting and SpellIsTargeting()
        or IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown()
    return not wait
end

local function BuildSlot(name, x, y, col)
    local real = _G["Character" .. name .. "Slot"]
    if not real then return end
    local ok, id, empty = pcall((C_PaperDollInfo and C_PaperDollInfo.GetInventorySlotInfo) or GetInventorySlotInfo, name .. "Slot")
    if not (ok and id) then return end
    local s = CreateFrame("Frame", nil, V)
    s:SetSize(CELL, CELL)
    s:SetPoint("TOPLEFT", V, "TOPLEFT", x, -y)
    s:SetFrameLevel(V:GetFrameLevel() + 6)
    s.id, s.empty, s.real, s.col = id, empty, real, col
    s.edge, s.icon, s.art = C.Slot(s, CELL, "ARTWORK")
    s.edge:SetPoint("CENTER")
    s.cd = CreateFrame("Cooldown", nil, s, "CooldownFrameTemplate")
    s.cd:SetAllPoints(s.icon)
    local top = CreateFrame("Frame", nil, s)
    top:SetAllPoints(s)
    top:SetFrameLevel(s.cd:GetFrameLevel() + 1)
    s.n = K.Text(top, 12, "text", "RIGHT")
    s.n:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -5, 5)
    s.glow = CreateFrame("Frame", nil, top, "BackdropTemplate")
    s.glow:SetPoint("TOPLEFT", s, "TOPLEFT", -2, 2)
    s.glow:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 2, -2)
    s.glow:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    s.glow:SetBackdropBorderColor(1, 0.78, 0.31, 1)
    s.glow:Hide()
    local b = CreateFrame("Button", nil, V)
    b:SetAllPoints(s)
    b:SetFrameLevel(V:GetFrameLevel() + LEVEL + 10)
    b:RegisterForClicks("LeftButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetPassThroughButtons("RightButton")
    b:SetPropagateMouseMotion(true)
    if Pad then Pad.Pass(b) end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", s.icon)
    hl:SetPoint("BOTTOMRIGHT", s.icon)
    hl:SetColorTexture(1, 0.9, 0.7, 0.18)
    b:SetScript("OnClick", function() Pick(id) end)
    b:SetScript("OnDragStart", function() PickupInventoryItem(id) end)
    b:SetScript("OnReceiveDrag", function() PickupInventoryItem(id) end)
    s.over = b
    slots[id], order[#order + 1] = s, s
    return s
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
    local cols = full and 2 or 3
    local gap = full and 28 or 18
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
                f:SetPoint("TOPLEFT", V.right, "TOPLEFT", INNER_X + (n % cols) * (w + gap), -((full and 56 or 362) + math.floor(n / cols) * (full and 24 or 26)))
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
        if type(word) == "string" and Safe(n) and n ~= 0 then list[#list + 1] = { word, n } end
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
    V.wear:SetText(b > 0 and "Durability  " .. math.floor(a / b * 100 + 0.5) .. "%" or "")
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
    V.head2:SetPoint("TOPLEFT", V.right, "TOPLEFT", INNER_X, full and -20 or -328)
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
    pcall(SetPortraitTexture, V.icon, "player")
    V.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
end

local function Dress()
    V.model:SetUnit("player")
    V.model:SetFacing(V.model.turn or 0)
end

local function Line(parent, y)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", INNER_X, -y)
    t:SetSize(INNER_W, 1)
    C.PaintLine(t, 0.6)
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

local function BuildModel(left)
    local m = CreateFrame("PlayerModel", nil, left)
    m:SetPoint("TOPLEFT", left, "TOPLEFT", 66, -12)
    m:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -66, 62)
    m:EnableMouse(true)
    if Pad then Pad.Pass(m) end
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
end

local function BuildRight(right)
    local p = CreateFrame("Button", nil, right)
    p:SetSize(BIG, BIG)
    p:SetPoint("TOPLEFT", right, "TOPLEFT", 18, -18)
    p.edge, p.icon = C.Slot(p, BIG, "ARTWORK")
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
    V.name = K.Text(right, 18)
    V.name:SetPoint("TOPLEFT", right, "TOPLEFT", 104, -24)
    V.name:SetWidth(284)
    V.spot = K.Text(right, 13, "sub")
    V.spot:SetPoint("TOPLEFT", V.name, "BOTTOMLEFT", 0, -5)
    V.level = K.Text(right, 13, "sub")
    V.level:SetPoint("TOPLEFT", V.spot, "BOTTOMLEFT", 0, -4)
    V.facts = {}
    for i = 1, FACTS do
        local f = CreateFrame("Frame", nil, right)
        f:SetSize(INNER_W, 22)
        f:SetPoint("TOPLEFT", right, "TOPLEFT", INNER_X, -(98 + (i - 1) * 22))
        f.label = K.Text(f, 14, "sub")
        f.label:SetPoint("LEFT")
        f.value = K.Text(f, 14, "text", "RIGHT")
        f.value:SetPoint("RIGHT")
        V.facts[i] = f
    end
    local h = K.Text(right, 15, "title")
    h:SetPoint("TOPLEFT", right, "TOPLEFT", INNER_X, -196)
    h:SetText("In your bags")
    V.many = K.Text(right, 12, "sub", "RIGHT")
    V.many:SetPoint("TOPRIGHT", right, "TOPLEFT", INNER_X + INNER_W, -198)
    V.none = K.Text(right, 13, "muted")
    V.none:SetPoint("TOPLEFT", right, "TOPLEFT", INNER_X, -232)
    V.none:SetText("Nothing else for this slot")
    V.alts = {}
    local wheel = CreateFrame("Frame", nil, right)
    wheel:SetPoint("TOPLEFT", right, "TOPLEFT", INNER_X, -190)
    wheel:SetSize(INNER_W, 130)
    wheel:EnableMouseWheel(true)
    wheel:SetScript("OnMouseWheel", function(_, d)
        page = page - d
        PaintAlts(picked and picked ~= 0 and Level(picked) or nil)
    end)
    for i = 1, ALTS do
        local r = CreateFrame("Button", nil, wheel)
        r:SetSize(INNER_W, ALT_H)
        r:SetPoint("TOPLEFT", right, "TOPLEFT", INNER_X, -(226 + (i - 1) * (ALT_H + 4)))
        local back = r:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints(r)
        back:SetColorTexture(0.52, 0.38, 0.25, 0.14)
        r.edge, r.icon = C.Slot(r, 36, "ARTWORK")
        r.edge:SetPoint("CENTER", r, "LEFT", 22, 0)
        r.name = K.Text(r, 14)
        r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 48, -5)
        r.name:SetWidth(186)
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
    V.head2 = K.Text(right, 15, "title")
    V.more = Button(right, 92, "Show all", function()
        full = not full
        Click()
        Refresh()
    end)
    V.more:SetPoint("RIGHT", V.head2, "LEFT", INNER_W, 0)
    V.brief = { p, V.name, V.spot, V.level, h, wheel, Line(right, 220), Line(right, 352) }
end

local function Native()
    native = true
    V:Hide()
end

local function Build()
    V = K.Window("GonkastUICharacterFrame", W, H, true)
    K.Header(V, "Character", "Interface\\Icons\\INV_Misc_QuestionMark", function(pt) M.db.profile.point = pt end, function() end)
    V.box:Hide()
    V.close:SetScript("OnClick", function()
        if InCombatLockdown() then CharacterFrame:Hide() else HideUIPanel(CharacterFrame) end
    end)
    V.title:SetWidth(240)
    V.tabs = {}
    local left, right = K.Inset(V, 16), K.Inset(V, 16)
    left:SetPoint("TOPLEFT", V, "TOPLEFT", LEFT_X, -TOP)
    left:SetSize(LEFT_W, BODY)
    right:SetPoint("TOPLEFT", V, "TOPLEFT", RIGHT_X, -TOP)
    right:SetSize(RIGHT_W, BODY)
    V.left, V.right = left, right
    BuildModel(left)
    BuildRight(right)
    for i, n in ipairs(LEFT) do
        local s = BuildSlot(n, LEFT_X + 12, TOP + 14 + (i - 1) * STEP, "left")
        if s then s.name = n end
    end
    for i, n in ipairs(RIGHT) do
        local s = BuildSlot(n, LEFT_X + LEFT_W - 12 - CELL, TOP + 14 + (i - 1) * STEP, "right")
        if s then s.name = n end
    end
    V.low = {}
    for _, n in ipairs(LOW) do
        local s = BuildSlot(n, 0, 0, "low")
        if s then
            s.name = n
            V.low[#V.low + 1] = s
        end
    end
    local foot = K.Inset(V, 16)
    foot:SetPoint("TOPLEFT", V, "TOPLEFT", LEFT_X, -(TOP + BODY + 12))
    foot:SetSize(W - LEFT_X * 2, 44)
    local word = K.Text(foot, 13, "sub")
    word:SetPoint("LEFT", foot, "LEFT", 18, 0)
    word:SetText("Item level")
    V.avg = K.Text(foot, 17, "title")
    V.avg:SetPoint("LEFT", word, "RIGHT", 10, 0)
    V.wear = K.Text(foot, 13, "sub")
    V.wear:SetPoint("LEFT", V.avg, "RIGHT", 28, 0)
    local b = Button(foot, 150, "Titles & sets", Native)
    b:SetPoint("RIGHT", foot, "RIGHT", -10, 0)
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
    V:SetScript("OnUpdate", function()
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
    local x = LEFT_X + (LEFT_W - n * CELL - (n - 1) * 8) / 2
    for _, s in ipairs(V.low) do
        if s:IsShown() then
            s:ClearAllPoints()
            s:SetPoint("TOPLEFT", V, "TOPLEFT", x, -(TOP + BODY - 12 - CELL))
            x = x + CELL + 8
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
end

local function Shut()
    GiveBack()
    V:Hide()
    Shrink(false)
end

local EVENTS = { "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "UNIT_STATS", "UNIT_AURA", "UNIT_ATTACK_POWER", "UNIT_RANGED_ATTACK_POWER",
    "UNIT_RESISTANCES", "UNIT_MAXHEALTH", "COMBAT_RATING_UPDATE", "MASTERY_UPDATE", "PLAYER_AVG_ITEM_LEVEL_UPDATE", "UPDATE_INVENTORY_DURABILITY",
    "GET_ITEM_INFO_RECEIVED", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "BAG_UPDATE_COOLDOWN", "UNIT_MODEL_CHANGED", "CURRENCY_DISPLAY_UPDATE", "ITEM_LOCK_CHANGED" }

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
        if event:sub(1, 5) == "UNIT_" and unit ~= "player" then return end
        if event == "UNIT_MODEL_CHANGED" or event == "PLAYER_EQUIPMENT_CHANGED" then Dress() end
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
