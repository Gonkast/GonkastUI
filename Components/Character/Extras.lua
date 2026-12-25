local _, ns = ...

local C = ns.Canvas
local P = ns.CharacterPanel
local Safe = P.Safe

local GREEN, RED, AMBER = { 0.36, 0.88, 0.32 }, { 0.92, 0.26, 0.18 }, { 0.96, 0.72, 0.20 }
local WORN, BROKEN = 0.5, 0.25
local MENU_H = 420
local ENCHANTS = {
    retail = { [1] = true, [3] = true, [5] = true, [7] = true, [8] = true, [11] = true, [12] = true, [16] = true },
    forever = { [5] = true, [8] = true, [9] = true, [10] = true, [15] = true, [16] = true, [17] = true },
}
local X = {}
P.Extras = X

local V, K

local function Dot(parent, size, r, g, b, sub)
    local t = parent:CreateTexture(nil, "OVERLAY", nil, sub)
    t:SetTexture(P.DISC)
    t:SetSize(size, size)
    t:SetVertexColor(r, g, b)
    return t
end

X.Slot = function(s, top, w)
    s.up = top:CreateTexture(nil, "OVERLAY", nil, 3)
    s.up:SetTexture(ns.Icons.upgrade)
    s.up:SetSize(w * 0.36, w * 0.36)
    s.up:SetPoint("CENTER", s.icon, "TOPRIGHT", -w * 0.1, -w * 0.12)
    s.upBack = Dot(top, w * 0.32, 0, 0, 0, 2)
    s.upBack:SetPoint("CENTER", s.up)
    s.upBack:SetAlpha(0.75)
    s.lack = Dot(top, w * 0.12, RED[1], RED[2], RED[3], 3)
    s.lack:SetPoint("CENTER", s.icon, "TOPLEFT", w * 0.1, -w * 0.12)
    s.lackBack = Dot(top, w * 0.19, 0, 0, 0, 2)
    s.lackBack:SetPoint("CENTER", s.lack)
    s.lackBack:SetAlpha(0.8)
    s.gaugeW = w * 0.5
    s.gaugeBack = top:CreateTexture(nil, "OVERLAY", nil, 2)
    s.gaugeBack:SetColorTexture(0, 0, 0, 0.85)
    s.gaugeBack:SetSize(s.gaugeW + 2, 5)
    s.gaugeBack:SetPoint("CENTER", top, "BOTTOM", 0, top:GetHeight() * 0.07)
    s.gaugeRail = top:CreateTexture(nil, "OVERLAY", nil, 3)
    s.gaugeRail:SetColorTexture(0.34, 0.29, 0.23)
    s.gaugeRail:SetPoint("TOPLEFT", s.gaugeBack, "TOPLEFT", 1, -1)
    s.gaugeRail:SetPoint("BOTTOMRIGHT", s.gaugeBack, "BOTTOMRIGHT", -1, 1)
    s.gauge = top:CreateTexture(nil, "OVERLAY", nil, 4)
    s.gauge:SetColorTexture(1, 1, 1)
    s.gauge:SetHeight(3)
    s.gauge:SetPoint("LEFT", s.gaugeBack, "LEFT", 1, 0)
end

X.Lacks = function(id, link)
    if not link then return end
    local gem, enchant = false, false
    local count = C_Item and C_Item.GetItemNumSockets and K.Call(C_Item.GetItemNumSockets, link)
    for i = 1, Safe(count) or 0 do
        if not K.Call(C_Item.GetItemGemID, link, i) then gem = true end
    end
    local bars = ns:GetModule("StatusBars", true)
    local maxed = bars and bars.XPState and select(2, bars.XPState())
    local want = ENCHANTS[ns.IsForever and "forever" or "retail"][id]
    if id == 17 then
        local class = select(6, K.ItemInstant(link))
        local equip = select(4, K.ItemInstant(link))
        want = class == 2 or ns.IsForever and equip == "INVTYPE_SHIELD"
    end
    if maxed == true and want then
        local mark = link:match("item:%d+:(%d+)")
        enchant = mark == nil or mark == "0"
    end
    if gem and enchant then return "No enchant or gem" end
    return gem and "Empty socket" or enchant and "No enchant" or nil
end

X.Paint = function(s, better, now, max, lacks)
    s.up:SetShown(better)
    s.upBack:SetShown(better)
    s.lack:SetShown(lacks ~= nil)
    s.lackBack:SetShown(lacks ~= nil)
    local left = now and max and max > 0 and now / max or 1
    local low = left < WORN
    s.gauge:SetShown(low)
    s.gaugeBack:SetShown(low)
    s.gaugeRail:SetShown(low)
    if low then
        local c = left < BROKEN and RED or AMBER
        s.gauge:SetVertexColor(c[1], c[2], c[3])
        s.gauge:SetWidth(math.max(1, s.gaugeW * left))
    end
end

local function Stats(link)
    local raw = link and K.Call((C_Item and C_Item.GetItemStats) or GetItemStats, link)
    return type(raw) == "table" and raw or {}
end

X.Compare = function(tip, new, old)
    local a, b, list = Stats(new), Stats(old), {}
    local function Add(key)
        local word, d = _G[key], (Safe(a[key]) or 0) - (Safe(b[key]) or 0)
        if type(word) == "string" and math.abs(d) >= 0.05 then list[#list + 1] = { (word:gsub("^%l", string.upper)), d } end
    end
    for key in pairs(a) do Add(key) end
    for key in pairs(b) do if a[key] == nil then Add(key) end end
    table.sort(list, function(x, y) if x[2] ~= y[2] then return x[2] > y[2] end return x[1] < y[1] end)
    local t = C.Color("title")
    tip:AddLine(" ")
    tip:AddLine(old and "If you equip it" or "If you equip it (empty slot)", t[1], t[2], t[3])
    for _, e in ipairs(list) do
        local c = e[2] > 0 and GREEN or RED
        local n = e[2] % 1 == 0 and ("%d"):format(e[2]) or ("%.1f"):format(e[2])
        tip:AddDoubleLine(e[1], (e[2] > 0 and "+" or "") .. n, 0.85, 0.76, 0.6, c[1], c[2], c[3])
    end
    if #list == 0 then tip:AddLine("Same attributes", 0.85, 0.76, 0.6) end
    if V.model.TryOn then tip:AddLine((V.trying == new or V.loading == new) and "Click to take it off" or "Click to try it on", 0.6, 0.55, 0.45) end
    tip:Show()
end

X.Undress = function()
    if not (V.trying or V.loading) then return end
    V.trying, V.loading = nil, nil
    if V.model.Dress then V.model:Dress() else P.Dress() end
end

local WAIT, TRIES = 0.25, 12
local turn = 0

local function Refuse(text)
    if UIErrorsFrame then UIErrorsFrame:AddMessage(text, 1, 0.3, 0.3) end
end

local function Wear(link, done, left)
    local R = Enum and Enum.ItemTryOnReason or {}
    local ok, why = pcall(V.model.TryOn, V.model, link)
    V.trying, V.loading = nil, nil
    if ok and (why == nil or why == (R.Success or 0)) then
        V.trying = link
    elseif ok and why == (R.DataPending or 3) and left > 0 then
        V.loading = link
        local mine = turn
        C_Timer.After(WAIT, function()
            if mine ~= turn or V.loading ~= link then return end
            if not V:IsShown() then V.loading = nil return end
            Wear(link, done, left - 1)
            if V.loading ~= link then done() end
        end)
    elseif ok and why == (R.DataPending or 3) then
        Refuse("That item is still loading. Try again in a moment.")
    else
        Refuse("That item can't be shown on your character.")
    end
end

X.Try = function(link, done)
    local m = V.model
    if not (link and m.TryOn) then return end
    local same = V.trying == link or V.loading == link
    turn = turn + 1
    X.Undress()
    if same then return end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, link) end
    Wear(link, done, TRIES)
end

local function Titles()
    local list = {}
    if not (GetNumTitles and IsTitleKnown and GetTitleName and SetCurrentTitle) then return list end
    for i = 1, K.Call(GetNumTitles) or 0 do
        if K.Call(IsTitleKnown, i) then
            local name, mine = GetTitleName(i)
            if name and mine then list[#list + 1] = { id = i, name = strtrim(name) } end
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

local function AddTitles(root, list)
    if root.SetScrollMode then root:SetScrollMode(MENU_H) end
    local function On(id)
        local now = K.Call(GetCurrentTitle) or 0
        if id == -1 then return now <= 0 end
        return now == id
    end
    local function Set(id) SetCurrentTitle(id) end
    root:CreateRadio("No title", On, Set, -1)
    for _, e in ipairs(list) do root:CreateRadio(e.name, On, Set, e.id) end
end

local function Sets()
    local list, api = {}, C_EquipmentSet
    if not (api and api.GetEquipmentSetIDs and api.GetEquipmentSetInfo) then return list end
    for _, id in ipairs(K.Call(api.GetEquipmentSetIDs) or {}) do
        local name, icon, _, worn, _, _, _, lost = api.GetEquipmentSetInfo(id)
        if name then list[#list + 1] = { id = id, name = name, icon = icon, worn = worn, lost = Safe(lost) or 0 } end
    end
    return list
end

local function UseSet(id)
    X.Undress()
    if EquipmentManager_EquipSet then EquipmentManager_EquipSet(id) else C_EquipmentSet.UseEquipmentSet(id) end
end

X.SetsMenu = function(owner, native)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return native() end
    GameTooltip:Hide()
    local sets, titles = Sets(), Titles()
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("Equipment sets")
        for _, e in ipairs(sets) do
            local text = ("|T%s:16:16:0:0:64:64:5:59:5:59|t %s"):format(e.icon or 134400, e.name)
            if e.lost > 0 then text = text .. ("  |cffeb4230%d missing|r"):format(e.lost) end
            root:CreateRadio(text, function() return e.worn end, UseSet, e.id)
        end
        if #sets == 0 then root:CreateTitle("|cff9a8f7eNone saved yet|r") end
        root:CreateDivider()
        if #titles > 0 then AddTitles(root:CreateButton("Title"), titles) end
        root:CreateButton("Open the game's panel", function() native() end)
    end)
end

local function Over(parent, region, w, h, Drag)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b:SetPoint("CENTER", region, "CENTER")
    b:SetFrameLevel(parent:GetFrameLevel() + 6)
    Drag(b)
    return b
end

X.Bind = function(view, kit, Drag, flat)
    V, K = view, kit
    local name = Over(V.head, V.title, 130, 26, Drag)
    name:SetScript("OnEnter", function(self)
        C.Paint(V.title, "text")
        local t = C.Color("title")
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        local full = UnitPVPName and UnitPVPName("player")
        GameTooltip:AddLine(ns.API.IsSafeString(full) and full or "Title", t[1], t[2], t[3])
        GameTooltip:AddLine(#Titles() > 0 and "Click to choose your title" or "You have no titles yet", 0.85, 0.76, 0.6)
        GameTooltip:Show()
    end)
    name:SetScript("OnLeave", function()
        C.Paint(V.title, "title")
        GameTooltip:Hide()
    end)
    name:SetScript("OnClick", function(self)
        local list = Titles()
        if #list == 0 or not (MenuUtil and MenuUtil.CreateContextMenu) then return end
        GameTooltip:Hide()
        MenuUtil.CreateContextMenu(self, function(_, root)
            root:CreateTitle("Title")
            AddTitles(root, list)
        end)
    end)
    V.nameOver = name
    if flat then
        local shield = Over(V.head, V.rank, 84, 80, Drag)
        shield:SetScript("OnEnter", function(self) P.TipXP(self) end)
        shield:SetScript("OnLeave", P.NoTip)
        V.shield = shield
    end
end
