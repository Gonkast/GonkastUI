local _, ns = ...

local M = ns:NewModule("Merchant")
M.label = "Merchant"
M.standDowns = { "CompactVendor", "Krowi_ExtendedVendorUI" }
M.defaults = { profile = { point = false, show = "all", repair = true, junk = true } }

local C = ns.Canvas
local Pad = ns.Pad

local W, TOP, LIST = 560, 72, 380
local CARD_W, CARD_H, GAP_X, GAP_Y = 244, 48, 5, 4
local FEW, GAP, GAP_SHOW = 2, 12, 28
local BUY_SIZE, BUY_STEP, BUY_SIDE = 32, 34, 304
local HIGH, UNCOMMON = 1500000, 2
local GREY = { 0.55, 0.55, 0.55 }

local V, K, Call
local cards, goods, known = {}, {}, {}
local query, spec

local FILTERS = {
    { key = "all", label = "Everything", value = LE_LOOT_FILTER_ALL },
    { key = "class", label = "For my class", value = LE_LOOT_FILTER_CLASS },
    { key = "boe", label = "Bind on equip", value = LE_LOOT_FILTER_BOE },
}
local ROW_H = 24

local function Have(i)
    local costs = {}
    for k = 1, (MAX_ITEM_COST or 3) do
        local icon, amount, link, currency = Call(GetMerchantItemCostItem, i, k)
        if icon and (amount or 0) > 0 then costs[#costs + 1] = { icon = icon, n = amount, link = link, currency = currency } end
    end
    return costs
end

local function Known(i, link, class)
    if not link or not (class == 9 or class == 15 or class == 17) then return false end
    if known[link] == nil then
        local data = C_TooltipInfo and Call(C_TooltipInfo.GetMerchantItem, i)
        local found = false
        for _, line in ipairs(data and data.lines or {}) do
            if ns.API.IsSafeString(line.leftText) and line.leftText == ITEM_SPELL_KNOWN then found = true end
        end
        if data then known[link] = found end
        return found
    end
    return known[link]
end

local function Read()
    wipe(goods)
    for i = 1, (GetMerchantNumItems() or 0) do
        local info = Call(C_MerchantFrame.GetItemInfo, i)
        if info then
            local link = Call(GetMerchantItemLink, i)
            local isItem = link and link:find("item:", 1, true)
            local name, _, quality = nil, nil, nil
            if isItem then name, _, quality = K.ItemInfo(link) end
            local sub, class
            if isItem then
                local _, _, s, _, _, c = K.ItemInstant(link)
                sub, class = s, c
            end
            local e = {
                index = i, link = link, texture = info.texture, price = info.price or 0, stack = info.stackCount or 1,
                left = info.numAvailable or -1, name = info.name or name or "...", quality = quality or 1, kind = sub or "",
                usable = info.isUsable ~= false, buyable = info.isPurchasable ~= false, extended = info.hasExtendedCost == true,
            }
            e.costs = e.extended and Have(i) or {}
            e.refundable = Call(C_MerchantFrame.IsMerchantItemRefundable, i)
            e.sold = e.left == 0
            e.known = Known(i, link, class)
            e.short = e.price > (GetMoney() or 0) or Call(CanAffordMerchantItem, i) == false
            e.search = (e.name .. " " .. e.kind):lower()
            goods[#goods + 1] = e
        end
    end
end

local function Price(e, times)
    local out = {}
    times = times or 1
    if e.price > 0 then out[1] = K.Money(e.price * times, 2) end
    for _, c in ipairs(e.costs) do out[#out + 1] = c.n * times .. " |T" .. c.icon .. ":14:14:0:0:64:64:5:59:5:59|t" end
    return #out > 0 and table.concat(out, "  ") or "Free"
end

local Say = ns.WindowKit.Say

local function Precious(e)
    for _, c in ipairs(e.costs) do
        if c.currency or not c.link then return true end
        local _, _, quality = K.ItemInfo(c.link)
        if not quality or quality > UNCOMMON then return true end
    end
    return e.refundable == false and #e.costs > 0
end

local function Buy(b, count)
    local e = b.item
    if not e then return end
    if e.sold then return Say("Sold out.") end
    if not e.buyable then return Say("You can't buy that.") end
    local n = count or e.stack
    local times = n / math.max(1, e.stack)
    local dear = e.price * times >= HIGH
    if Pad.Native() then
        if not (dear or Precious(e)) then return BuyMerchantItem(e.index, count) end
        local text = "Buy " .. (e.link or e.name) .. (n > 1 and " x" .. n or "") .. " for " .. Price(e, times) .. "?"
        if e.refundable == false then text = text .. " You can't return it." end
        return Pad.Ask(b, text, BUY or "Buy", function() BuyMerchantItem(e.index, count) end)
    end
    if (b.extendedCost or b.showNonrefundablePrompt) and MerchantFrame_ConfirmExtendedItemCost then
        MerchantFrame_ConfirmExtendedItemCost(b, count)
    elseif dear and MerchantFrame_ConfirmHighCostItem then
        MerchantFrame_ConfirmHighCostItem(b, count)
    else
        BuyMerchantItem(e.index, count)
    end
end

local function Several(b)
    local e = b.item
    local most = Call(GetMerchantItemMaxStack, e.index) or 1
    if e.sold or most <= 1 then return Buy(b) end
    local each = math.max(1, e.stack)
    if e.price > 0 then most = math.min(most, math.floor((GetMoney() or 0) / (e.price / each))) end
    for _, c in ipairs(e.costs) do
        if c.link and not c.currency then
            local mine = Call(C_Item.GetItemCount, c.link, false, false, true) or 0
            most = math.min(most, math.floor(mine / (c.n / each)))
        end
    end
    if e.left > 0 then most = math.min(most, e.left * each) end
    if most < 1 then return Say("You can't afford that.") end
    if Pad.Native() then
        return Pad.Amount(b, "How many?", each, math.floor(most / each) * each, each, BUY or "Buy", function(n) Buy(b, n) end)
    end
    StackSplitFrame:OpenStackSplitFrame(most, b, "BOTTOMLEFT", "TOPLEFT", each)
end

local CARD_KEYS = { PAD4 = { says = "Buy several", run = Several, when = function(b)
    local e = b.item
    return e and e.buyable and not e.sold and not GetCursorInfo() and (Call(GetMerchantItemMaxStack, e.index) or 1) > 1
end } }

local function SellCursor()
    if GetCursorInfo and GetCursorInfo() == "merchant" then
        ClearCursor()
        return true
    end
    if not (CursorHasItem and CursorHasItem()) then return false end
    PickupMerchantItem(0)
    return true
end

local function CardClick(b)
    if not b.item or SellCursor() then return end
    if IsModifiedClick() then
        if b.item.link and HandleModifiedItemClick(b.item.link) then return end
        if IsModifiedClick("SPLITSTACK") then return Several(b) end
    end
    Buy(b)
end

local function Costs(special, high)
    for k, v in pairs({ extendedCost = special or false, highPrice = high or false }) do
        if v then MerchantFrame[k] = v elseif not issecurevariable(MerchantFrame, k) then ns.Blizzard.Purge(MerchantFrame, k) end
    end
end

local function CardDrag(b)
    local e = b.item
    if not e or e.sold or not e.buyable then return end
    local special = b.extendedCost or b.showNonrefundablePrompt
    Costs(special and b, not special and e.price >= HIGH and b)
    PickupMerchantItem(e.index)
end

local function CardEnter(b)
    b.hover:Show()
    if not b.item then return end
    K.TipBeside(b, V)
    GameTooltip:SetMerchantItem(b.item.index)
    GameTooltip:Show()
    if GameTooltip_ShowCompareItem and IsModifiedClick("COMPAREITEMS") then GameTooltip_ShowCompareItem(GameTooltip) end
end

local function CardLeave(b)
    b.hover:Hide()
    GameTooltip:Hide()
end

local function MakeCard()
    local b = CreateFrame("Button", nil, V.content)
    b:SetSize(CARD_W, CARD_H)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local back = b:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(b)
    back:SetColorTexture(0, 0, 0, 0.22)
    b.hover = b:CreateTexture(nil, "BORDER")
    b.hover:SetAllPoints(b)
    b.hover:SetColorTexture(0.85, 0.90, 1, 0.08)
    b.hover:Hide()
    b.edge, b.icon = C.Slot(b, 40, "ARTWORK")
    b.edge:SetPoint("CENTER", b, "LEFT", 24, 0)
    b.n = K.Text(b, 12, "text", "RIGHT")
    b.n:SetPoint("BOTTOMRIGHT", b, "LEFT", 41, -17)
    b.label = K.Text(b, 13, "text")
    b.label:SetPoint("TOPLEFT", b, "TOPLEFT", 50, -7)
    b.label:SetWidth(CARD_W - 56)
    b.cost = K.Text(b, 12, "text", "RIGHT")
    b.cost:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -6, 7)
    b.sub = K.Text(b, 12, "sub")
    b.sub:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 50, 7)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", CardClick)
    b:SetScript("OnDragStart", CardDrag)
    b:SetScript("OnReceiveDrag", SellCursor)
    b:SetScript("OnEnter", CardEnter)
    b:SetScript("OnLeave", CardLeave)
    b.SplitStack = function(self, n) if n > 0 then Buy(self, n) end end
    b.UpdateTooltip = CardEnter
    b.padKeys = CARD_KEYS
    return b
end

local function FillCard(b, e)
    b.item = e
    b:SetID(e.index)
    b.price, b.count, b.link, b.texture, b.name = e.price, e.stack, e.link, e.texture, e.name
    b.extendedCost = e.extended or nil
    b.showNonrefundablePrompt = e.refundable == false or nil
    b.icon:SetTexture(e.texture)
    b.icon:SetDesaturated(e.sold or e.known)
    b.icon:SetVertexColor(1, e.usable and 1 or 0.35, e.usable and 1 or 0.35)
    K.EdgeColor(b.edge, e.quality)
    b.n:SetText(e.stack > 1 and e.stack or "")
    b.label:SetText(e.name)
    local dim = e.sold or e.known
    local q = dim and GREY or not e.usable and K.RED or K.QUALITY[e.quality] or K.QUALITY[1]
    b.label:SetTextColor(q[1], q[2], q[3])
    b.cost:SetText(Price(e))
    if e.short and not dim then b.cost:SetTextColor(K.RED[1], K.RED[2], K.RED[3]) else C.Paint(b.cost, "text") end
    local sub = e.sold and "Sold out" or e.known and "Already known" or e.kind
    if not dim and e.left > 0 then sub = (sub ~= "" and sub .. " · " or "") .. e.left .. " left" end
    b.sub:SetText(sub)
    b.sub:SetWidth(math.max(10, CARD_W - 64 - K.Width(b.cost)))
    b:SetAlpha(dim and 0.6 or 1)
    b:Show()
end

local function BackTip(b)
    if not b.index then return end
    K.TipBeside(b, V)
    GameTooltip:SetBuybackItem(b.index)
    GameTooltip:Show()
end

local function Buyback()
    local n = GetNumBuybackItems() or 0
    for i, b in ipairs(V.back) do
        local at = n - i + 1
        local name, icon, price, count, _, usable
        if at > 0 then name, icon, price, count, _, usable = GetBuybackItemInfo(at) end
        b.index = name and at or nil
        b:SetShown(name ~= nil)
        if name then
            local link = Call(GetBuybackItemLink, at)
            local _, _, quality = nil, nil, nil
            if link then _, _, quality = K.ItemInfo(link) end
            b.icon:SetTexture(icon)
            b.icon:SetVertexColor(1, usable == false and 0.35 or 1, usable == false and 0.35 or 1)
            b.n:SetText((count or 1) > 1 and count or "")
            K.EdgeColor(b.edge, quality)
            b:SetAlpha((price or 0) > (GetMoney() or 0) and 0.5 or 1)
        end
    end
    V.backHint:SetShown(n == 0)
end

local function BackSpots(split)
    if V.split == split then return end
    V.split = split
    for i, b in ipairs(V.back) do
        local x = 10 + (i - 1) * BUY_STEP
        if split and i > 6 then x = BUY_SIDE + (i - 7) * BUY_STEP end
        b:SetPoint("LEFT", V.backPanel, "LEFT", x, 0)
    end
end

local function Foot()
    local can = CanMerchantRepair() and true or false
    local r = V.repair
    r:SetShown(can)
    BackSpots(can)
    if can then
        local cost, needs = GetRepairAllCost()
        r.cost, r.needs = cost or 0, needs and true or false
        r.fixing = InRepairMode and InRepairMode() and true or false
        if r.fixing and not needs then
            HideRepairCursor()
            r.fixing = false
        end
        r.label:SetText(r.fixing and "Click an item" or needs and "Repair  " .. K.Money(cost, 2) or "Repaired")
        C.Paint(r.label, needs and "title" or "sub")
        r.face:SetAlpha(needs and 1 or 0.4)
    end
    local out = {}
    for _, id in ipairs(Call(C_MerchantFrame.GetMerchantCurrencies) or {}) do
        local c = C_CurrencyInfo and Call(C_CurrencyInfo.GetCurrencyInfo, id)
        if c and c.name and c.name ~= "" and #out < 3 then
            out[#out + 1] = c.quantity .. " |T" .. c.iconFileID .. ":14:14:0:0:64:64:5:59:5:59|t"
        end
    end
    V.note:SetText(#out > 0 and table.concat(out, "   ") or "")
end

local function Size()
    local rows = math.max(FEW, math.ceil(#goods / 2))
    local list = math.min(LIST, 14 + rows * (CARD_H + GAP_Y))
    local gap = V.show:IsShown() and GAP_SHOW or GAP
    V.panel:SetHeight(list)
    V:SetHeight(TOP + list + gap + K.STRIP + K.STRIP_Y)
    return list - 12
end

local function Refresh()
    if not (V and V:IsShown()) then return end
    Read()
    local room = Size()
    local n = 0
    for _, e in ipairs(goods) do
        if not query or e.search:find(query, 1, true) then
            n = n + 1
            local b = cards[n]
            if not b then
                b = MakeCard()
                cards[n] = b
                b:SetPoint("TOPLEFT", V.content, "TOPLEFT", ((n - 1) % 2) * (CARD_W + GAP_X), -2 - math.floor((n - 1) / 2) * (CARD_H + GAP_Y))
            end
            FillCard(b, e)
        end
    end
    for i = n + 1, #cards do
        cards[i].item = nil
        cards[i]:Hide()
    end
    local total = 2 + math.ceil(n / 2) * (CARD_H + GAP_Y)
    V.Fit(room, total)
    V.empty:SetShown(n == 0)
    V.free:SetText(#goods == 1 and "1 item" or #goods .. " items")
    Buyback()
    Foot()
end

local queued
local function Queue()
    if queued or not (V and V:IsShown()) then return end
    queued = true
    C_Timer.After(0.1, function()
        queued = nil
        Refresh()
    end)
end

local function GuildPays()
    return CanGuildBankRepair and CanGuildBankRepair() and true or false
end

local function Repair(r, mouse)
    if r.fixing or mouse == "RightButton" then
        if r.fixing then HideRepairCursor() elseif r.needs then ShowRepairCursor() else return end
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION or 852)
        return Foot()
    end
    if not r.needs then return end
    local guild = IsShiftKeyDown() and GuildPays()
    if not guild and r.cost > (GetMoney() or 0) then return Say("You can't afford the repair.") end
    RepairAllItems(guild)
    PlaySound(SOUNDKIT and SOUNDKIT.ITEM_REPAIR or 7994)
    Queue()
end

local function Errands()
    if not (V:IsShown() and MerchantFrame:IsShown()) or InCombatLockdown() then return end
    local p = M.db.profile
    if p.junk then
        local list, total = K.JunkList()
        if #list > 0 then
            K.SellJunk()
            ns:Print("Junk sold for " .. K.Money(total, 3) .. ".")
        end
    end
    if p.repair and CanMerchantRepair() then
        local cost, needs = GetRepairAllCost()
        if needs and (cost or 0) > 0 then
            if cost > (GetMoney() or 0) then return Say("You can't afford the repair.") end
            RepairAllItems(false)
            ns:Print("Repaired for " .. K.Money(cost, 3) .. ".")
        end
    end
    Queue()
end

local function RepairTip(r)
    GameTooltip:SetOwner(r, "ANCHOR_TOP")
    if r.fixing then
        GameTooltip:AddLine("Repair one item", 1, 1, 1)
        GameTooltip:AddLine("Click it in your bags or on your character. Click here to stop.", 1, 0.82, 0, true)
    elseif r.needs then
        GameTooltip:AddLine("Repair everything", 1, 1, 1)
        GameTooltip:AddLine("Right-click: repair one item", 1, 0.82, 0)
        if GuildPays() then GameTooltip:AddLine("Shift-click: pay with guild funds", 1, 0.82, 0) end
    else
        GameTooltip:AddLine("Everything is repaired", 1, 1, 1)
    end
    GameTooltip:Show()
end

local function Choices()
    local out = {}
    for _, f in ipairs(FILTERS) do if f.value ~= nil then out[#out + 1] = f end end
    local n = LE_LOOT_FILTER_SPEC1 and GetNumSpecializations and GetNumSpecializations() or 0
    for i = 1, n do
        local get = C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo or GetSpecializationInfo
        local _, name = Call(get, i)
        if name then tinsert(out, #out, { key = "spec" .. i, label = name, value = LE_LOOT_FILTER_SPEC1 + i - 1, spec = true }) end
    end
    return out
end

local function Filter()
    local rule = Enum and Enum.GameRule and Enum.GameRule.MerchantFilterDisabled
    if rule and C_GameRules and Call(C_GameRules.IsGameRuleActive, rule) then
        V.show:Hide()
        return
    end
    local list, pick = Choices(), spec or M.db.profile.show
    local now = list[1]
    for _, f in ipairs(list) do if f.key == pick then now = f end end
    V.show:SetShown(now ~= nil and SetMerchantFilter ~= nil)
    if not (now and SetMerchantFilter) then return end
    V.show.label:SetText("Show:  " .. now.label)
    Call(SetMerchantFilter, now.value)
end

local function PickFilter(f)
    if f.spec then spec = f.key else spec, M.db.profile.show = nil, f.key end
    V.list:Hide()
    PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    V.Top()
    Filter()
    Refresh()
end

local function OpenFilter()
    if V.list:IsShown() then return V.list:Hide() end
    local list, pick = Choices(), spec or M.db.profile.show
    for i, f in ipairs(list) do
        local r = V.list.rows[i]
        if not r then
            r = CreateFrame("Button", nil, V.list)
            r:SetHeight(ROW_H)
            r:SetPoint("TOPLEFT", V.list, "TOPLEFT", 6, -6 - (i - 1) * ROW_H)
            r:SetPoint("RIGHT", V.list, "RIGHT", -6, 0)
            r.text = K.Text(r, 13)
            r.text:SetPoint("LEFT", r, "LEFT", 10, 0)
            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints(r)
            hl:SetColorTexture(1, 0.9, 0.7, 0.10)
            V.list.rows[i] = r
        end
        r.text:SetText(f.label)
        C.Paint(r.text, f.key == pick and "title" or "text")
        r:SetScript("OnClick", function() PickFilter(f) end)
        r:Show()
    end
    for i = #list + 1, #V.list.rows do V.list.rows[i]:Hide() end
    V.list:SetHeight(#list * ROW_H + 12)
    V.list:Show()
end

local function Takes(p)
    p:EnableMouse(true)
    if Pad then Pad.Pass(p) end
    p:SetScript("OnMouseUp", SellCursor)
    p:SetScript("OnReceiveDrag", SellCursor)
    return p
end

local function Panel(top, height)
    local p = K.Inset(V, 16)
    p:SetPoint("TOPLEFT", V, "TOPLEFT", K.PAD, -top)
    p:SetPoint("TOPRIGHT", V, "TOPRIGHT", -K.PAD, -top)
    p:SetHeight(height)
    return Takes(p)
end

local function Build()
    V = K.Window("GonkastUIMerchantFrame", W, TOP + LIST + GAP_SHOW + K.STRIP + K.STRIP_Y)
    K.Header(V, "Merchant", ns.Icons.merchant, function(pt) M.db.profile.point = pt end, function(q)
        query = q
        V.Top()
        Refresh()
    end)
    V.title:SetWidth(210)
    local panel = Panel(TOP, LIST)
    V.panel = panel
    K.Scroller(V, panel, CARD_H + GAP_Y)
    V.child:SetWidth(CARD_W * 2 + GAP_X)
    V.content = V.child
    V.empty = K.Text(panel, 13, "muted", "CENTER")
    V.empty:SetPoint("CENTER")
    V.empty:SetText("Nothing here")

    local back = Takes(K.Strip(V))
    V.backPanel = back
    local head = K.Text(V, 12, "sub")
    head:SetPoint("TOPLEFT", back, "BOTTOMLEFT", 10, -11)
    head:SetText("Buyback")
    V.backHint = K.Text(back, 12, "muted")
    V.backHint:SetPoint("LEFT", back, "LEFT", 12, 0)
    V.backHint:SetText("What you sell shows up here")
    V.back = {}
    for i = 1, 12 do
        local b = CreateFrame("Button", nil, back)
        b:SetSize(BUY_SIZE, BUY_SIZE)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b.edge, b.icon = C.Slot(b, BUY_SIZE, "ARTWORK")
        b.edge:SetPoint("CENTER")
        b.n = K.Text(b, 12, "text", "RIGHT")
        b.n:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -4, 4)
        b:SetScript("OnClick", function(self)
            if SellCursor() or not self.index then return end
            local link = Call(GetBuybackItemLink, self.index)
            if IsModifiedClick() and link and HandleModifiedItemClick(link) then return end
            BuybackItem(self.index)
        end)
        b:SetScript("OnReceiveDrag", SellCursor)
        b:SetScript("OnEnter", BackTip)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        V.back[i] = b
    end

    local show = K.ArtButton(V, "action_btn_secondary", 200, 24)
    show:SetPoint("TOPRIGHT", panel, "BOTTOMRIGHT", -2, -2)
    show.label = K.Text(show, 12, "text", "CENTER")
    show.label:SetPoint("CENTER")
    show.label:SetWidth(180)
    show:SetScript("OnClick", OpenFilter)
    V.show = show
    local list = K.Inset(V, 16)
    list:SetWidth(200)
    list:SetPoint("BOTTOMRIGHT", show, "TOPRIGHT", 0, 2)
    list:SetFrameLevel(V:GetFrameLevel() + 40)
    list:EnableMouse(true)
    local solid = list:CreateTexture(nil, "BACKGROUND", nil, -8)
    solid:SetPoint("TOPLEFT", 3, -3)
    solid:SetPoint("BOTTOMRIGHT", -3, 3)
    solid:SetColorTexture(0.05, 0.045, 0.04, 1)
    list.rows = {}
    list:Hide()
    list.padModal = true
    V.list = list

    local r = K.Medal(V, back, "repair")
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.cost = 0
    r:SetScript("OnClick", Repair)
    r:SetScript("OnEnter", RepairTip)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    V.repair = r
    V.note = K.Text(V, 12, "sub", "RIGHT")
    V.note:SetPoint("TOPRIGHT", back, "BOTTOMRIGHT", -10, -11)

    V.Reset = function()
        M.db.profile.point = false
        K.Beside(V, false)
    end
    V:SetScript("OnShow", function()
        local npc = Call(UnitName, "npc")
        V.title:SetText(ns.API.IsSafeString(npc) and npc or "Merchant")
        wipe(known)
        K.ApplyScale()
        K.Beside(V, M.db.profile.point)
        V.Top()
        Filter()
        Refresh()
    end)
    V:SetScript("OnHide", function()
        V.list:Hide()
        if InRepairMode and InRepairMode() then HideRepairCursor() end
        Costs()
        V.edit:SetText("")
        V.edit:ClearFocus()
        if StackSplitFrame and StackSplitFrame:IsShown() then
            for _, b in ipairs(cards) do if StackSplitFrame.owner == b then StackSplitFrame:Hide() break end end
        end
        if MerchantFrame:IsShown() then CloseMerchant() end
    end)
end

local EVENTS = { "MERCHANT_UPDATE", "MERCHANT_FILTER_ITEM_UPDATE", "GET_ITEM_INFO_RECEIVED", "PLAYER_MONEY", "BAG_UPDATE_DELAYED",
    "CURRENCY_DISPLAY_UPDATE", "UPDATE_INVENTORY_DURABILITY", "UNIT_INVENTORY_CHANGED", "GUILDBANK_UPDATE_MONEY", "HEIRLOOMS_UPDATED" }

M.OnEnable = function()
    local Bags = ns:GetModule("Bags", true)
    if V or not (Bags and Bags:IsEnabled() and Bags.kit and MerchantFrame and C_MerchantFrame and C_MerchantFrame.GetItemInfo) then return end
    K = Bags.kit
    Call = K.Call
    Build()
    K.Banish(MerchantFrame)
    MerchantFrame:HookScript("OnShow", function()
        V:Show()
        C_Timer.After(0.2, Errands)
    end)
    MerchantFrame:HookScript("OnHide", function() V:Hide() end)
    C.OnRestyle(Queue)
    local ev = CreateFrame("Frame")
    for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event)
        if event == "HEIRLOOMS_UPDATED" or event == "BAG_UPDATE_DELAYED" then wipe(known) end
        Queue()
    end)
end
