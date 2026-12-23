local _, ns = ...

local M = ns:NewModule("Bank")
M.label = "Bank"
M.standDowns = { "Sorted", "Baganator", "Bagnon", "BankItems", "ArkInventory", "AdiBags" }
M.defaults = { profile = { point = false } }

local C = ns.Canvas
local Pad = ns.Pad

local TOP, MIN, MAX = 116, 344, 616
local TAB_W, TAB_H = 132, 32
local SLOT, STEP = 28, 30
local BATCH, WAIT = 8, 0.4

local B, K, Bags, Call
local items, blocks, have = {}, {}, {}
local kind, query, seek, busy
local open = false

local Type = Enum and Enum.BankType or {}
local Index = Enum and Enum.BagIndex or {}
local KINDS = {
    { type = Type.Character, label = "Character", box = Index.Characterbanktab },
    { type = Type.Account, label = "Warband", box = Index.Accountbanktab },
}

local function Ask(name, ...) return Call(C_Bank and C_Bank[name], ...) end
local function Tabs(type) return Ask("FetchPurchasedBankTabData", type) or {} end
local function RealBags() return Ask("ShouldUsePlayerBagsInBank") and true or false end
local function Container(name, ...) return Call(C_Container[name], ...) end

local function Say(text)
    if UIErrorsFrame then UIErrorsFrame:AddMessage(text, K.RED[1], K.RED[2], K.RED[3]) end
end

local function Location(bag, slot)
    return ItemLocation and ItemLocation.CreateFromBagAndSlot and ItemLocation:CreateFromBagAndSlot(bag, slot)
end

local function Allowed(bag, slot)
    local at = Location(bag, slot)
    if not at then return true end
    return Ask("IsItemAllowedInBankType", kind.type, at) ~= false
end

local function Refundable(bag, slot)
    local at = kind.type == Type.Account and Location(bag, slot)
    return at and C_Item and Call(C_Item.CanBeRefunded, at) and true or false
end

StaticPopupDialogs["GONKASTUI_BANK_REFUND"] = {
    text = END_REFUND or "You will no longer be able to return this item for a refund.",
    button1 = OKAY or "Okay", button2 = CANCEL or "Cancel",
    OnAccept = function(_, d)
        local ci = open and d and Container("GetContainerItemInfo", d.bag, d.slot)
        if ci and ci.itemID == d.id then Container("UseContainerItem", d.bag, d.slot, nil, d.type, false) end
    end,
    timeout = 0, exclusive = 1, hideOnEscape = 1, preferredIndex = 3,
}

local function Deposit(it)
    if not Allowed(it.bag, it.slot) then return Say("That can't go in the warband bank.") end
    if Refundable(it.bag, it.slot) then
        StaticPopup_Show("GONKASTUI_BANK_REFUND", nil, nil, { bag = it.bag, slot = it.slot, id = it.id, type = kind.type })
        return
    end
    Container("UseContainerItem", it.bag, it.slot, nil, kind.type, false)
end

local function Matching()
    local out = {}
    for _, bag in ipairs(K.BagList()) do
        if bag ~= K.KEYS then
            for slot = 1, (Container("GetContainerNumSlots", bag) or 0) do
                local ci = Container("GetContainerItemInfo", bag, slot)
                if ci and ci.itemID and have[ci.itemID] and not ci.isLocked and not K.IsFavorite(ci.itemID)
                    and Allowed(bag, slot) and not Refundable(bag, slot) then
                    out[#out + 1] = { bag, slot, ci.itemID }
                end
            end
        end
    end
    return out
end

local function DepositMatching()
    if busy then return end
    local list, to, at = Matching(), kind.type, 0
    if #list == 0 then return end
    busy = true
    local function Go()
        if not open or kind.type ~= to then busy = nil return end
        for _ = 1, BATCH do
            at = at + 1
            local e = list[at]
            if not e then break end
            local ci = Container("GetContainerItemInfo", e[1], e[2])
            if ci and ci.itemID == e[3] and not ci.isLocked then Container("UseContainerItem", e[1], e[2], nil, to, false) end
        end
        if at < #list then C_Timer.After(WAIT, Go) else busy = nil end
    end
    Go()
end

local function DepositAll(_, mouse)
    if mouse == "RightButton" then
        SetCVar("bankAutoDepositReagents", GetCVarBool("bankAutoDepositReagents") and "0" or "1")
        B.all:GetScript("OnEnter")(B.all)
        return
    end
    if busy then return end
    PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION or 852)
    for _, bag in ipairs(K.BagList()) do
        if bag ~= K.KEYS then
            for slot = 1, (Container("GetContainerNumSlots", bag) or 0) do
                if Container("GetContainerItemInfo", bag, slot) and Allowed(bag, slot) and Refundable(bag, slot) then
                    StaticPopup_Show("ACCOUNT_BANK_DEPOSIT_ALL_NO_REFUND_CONFIRM", nil, nil, { bankType = kind.type })
                    return
                end
            end
        end
    end
    Ask("AutoDepositItemsIntoBank", kind.type)
end

local menu
local function Settings(b)
    if RealBags() or not b.tab then return end
    if M.CanTune and M.CanTune() then return M.Tune(b.tab, kind.type, B) end
    menu = menu or BankFrame.BankPanel and BankFrame.BankPanel.TabSettingsMenu
    if not menu then return end
    if menu:IsShown() then
        local same = menu.selectedTabData and menu.selectedTabData.ID == b.tab.ID
        menu:Hide()
        if same then return end
    end
    menu:SetParent(UIParent)
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:ClearAllPoints()
    menu:SetPoint("CENTER", B, "CENTER")
    menu.selectedTabData = b.tab
    menu:Show()
end

local function DropItem()
    if not (CursorHasItem and CursorHasItem()) then return end
    for _, tab in ipairs(Tabs(kind.type)) do
        local free, family = Container("GetContainerNumFreeSlots", tab.ID)
        if (free or 0) > 0 and (family or 0) == 0 then
            for slot = 1, (Container("GetContainerNumSlots", tab.ID) or 0) do
                if not Container("GetContainerItemInfo", tab.ID, slot) then
                    Container("PickupContainerItem", tab.ID, slot)
                    return
                end
            end
        end
    end
end

local function Guards()
    local native = BankFrame and Call(BankFrame.GetActiveBankType, BankFrame)
    local mine = open and B:IsShown() and native ~= kind.type
    Bags.Deposit = mine and Deposit or nil
    K.Refresh()
end

local function Tip(b, title, ...)
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:AddLine(title, 1, 1, 1)
    for _, line in ipairs({ ... }) do GameTooltip:AddLine(line, 1, 0.82, 0, true) end
    GameTooltip:Show()
end
local function NoTip() GameTooltip:Hide() end

local function Foot()
    local tabs, real = Tabs(kind.type), RealBags()
    local most = Ask("FetchMaxNumBankTabs", kind.type) or #tabs
    local nextTab = Ask("FetchNextPurchasableBankTabData", kind.type)
    local first = real and #tabs > 0 and 2 or 1
    for i, b in ipairs(B.slots) do
        local n = i + first - 1
        local tab = tabs[n]
        b:SetShown(n <= most)
        b.tab, b.n = tab, n
        local icon, quality
        if tab and real then
            local ci = Container("GetContainerItemInfo", kind.box, n)
            icon, quality = ci and ci.iconFileID, ci and ci.quality
        elseif tab then
            icon = tab.icon
        end
        b.icon:SetShown(icon ~= nil)
        b.icon:SetTexture(icon)
        K.EdgeColor(b.edge, quality)
        b:SetAlpha((tab or n == #tabs + 1) and 1 or 0.4)
    end
    local at = nextTab and #tabs < most and #tabs + 2 - first
    local spot = at and B.slots[at]
    local canBuy = spot ~= nil and B.buy ~= nil and kind.type ~= nil
    if B.buy then
        B.buy:SetShown(canBuy)
        if canBuy then
            B.buy:SetPoint("CENTER", spot, "CENTER")
            B.buy:SetAttribute("overrideBankType", kind.type)
            B.buy.data = nextTab
        end
    end
    local every = Ask("DoesBankTypeSupportAutoDeposit", kind.type) and #tabs > 0 or false
    B.all:SetShown(every)
    local gold = Ask("DoesBankTypeSupportMoneyTransfer", kind.type) and true or false
    B.gold:SetShown(gold)
    B.cost:SetShown(not gold and canBuy)
    if gold then
        local v = Ask("FetchDepositedMoney", kind.type) or 0
        B.gold.text:SetText(K.Money(v, 1))
        B.gold:SetWidth(math.max(40, K.Width(B.gold.text) + 8))
    elseif canBuy then
        B.cost:SetText("Next " .. (real and "slot" or "tab") .. "  " .. K.Money(nextTab.tabCost or 0, 1))
        if nextTab.canAfford == false then
            B.cost:SetTextColor(K.RED[1], K.RED[2], K.RED[3])
        else
            C.Paint(B.cost, "sub")
        end
    end
end

local function Header()
    local x = K.PAD + 4
    for _, b in ipairs(B.tabs) do
        local can = b.kind.type ~= nil and Ask("CanViewBank", b.kind.type) and true or false
        local on = b.kind == kind
        b:SetShown(can)
        if can then
            b:SetPoint("TOPLEFT", B, "TOPLEFT", x, -78)
            x = x + TAB_W + 4
        end
        b.on:SetShown(on)
        b.off:SetShown(not on)
        C.Paint(b.text, on and "title" or "text")
    end
    local n = #Matching()
    B.match.label:SetText(n > 0 and "Deposit matching (" .. n .. ")" or "Nothing to match")
    B.match:SetEnabled(n > 0)
    B.match:SetAlpha(n > 0 and 1 or 0.5)
end

local function Scan()
    local bags, free, total = {}, 0, 0
    for _, tab in ipairs(Tabs(kind.type)) do
        bags[#bags + 1] = tab.ID
        total = total + (Container("GetContainerNumSlots", tab.ID) or 0)
        free = free + (Container("GetContainerNumFreeSlots", tab.ID) or 0)
    end
    K.Collect(bags, items)
    wipe(have)
    for _, it in ipairs(items) do
        it.new = false
        if (it.maxStack or 1) > 1 then have[it.id] = true end
    end
    B.free:SetFormattedText("%d of %d slots free", free, total)
    if total > 0 and free <= 2 then B.free:SetTextColor(K.RED[1], K.RED[2], K.RED[3]) else C.Paint(B.free, "sub") end
    return #bags
end

local function Refresh(keep)
    if not (B and B:IsShown() and kind) then return end
    if not keep then M.bought = Scan() end
    K.Blocks(items, blocks, query)
    local total, n, hit = K.Flow(B, blocks, query, B)
    B.tall = math.max(B.tall or MIN, math.min(MAX, total + 12))
    B:SetHeight(TOP + B.tall + K.FOOT)
    B.content:SetHeight(math.max(B.tall - 12, total))
    B.Fit(B.tall - 12, total, seek and hit)
    seek = nil
    local i = 0
    for _, block in ipairs(blocks) do
        for _, it in ipairs(block) do
            i = i + 1
            K.FillCell(B.cells[i], it)
        end
    end
    local locked = Ask("FetchBankLockedReason", kind.type)
    B.empty:SetShown(n == 0)
    B.empty:SetText(locked and "This bank is not available right now"
        or M.bought == 0 and "Buy the first tab with the + below" or "Nothing here")
    Header()
    Foot()
end

local queued
local function Queue()
    if queued or not (B and B:IsShown()) then return end
    queued = true
    C_Timer.After(0.1, function()
        queued = nil
        Refresh()
    end)
end

local function Pick(k)
    if kind == k then return end
    kind = k
    B.tall = nil
    B.Top()
    PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    Refresh()
    Guards()
end

local function NavTab(k)
    local b = CreateFrame("Button", nil, B)
    b:SetSize(TAB_W, TAB_H)
    b.kind = k
    for key, art in pairs({ on = "sidebar_nav_active", off = "sidebar_nav_inactive" }) do
        local t = b:CreateTexture(nil, "ARTWORK")
        local e = ((ns.GetConfig("OptionsArt") or {})[art] or {}).base
        t:SetTexture(C.SkinFile("options\\" .. art .. "_base.tga"))
        if e then t:SetTexCoord(e.l, e.r, e.t, e.b) end
        t:SetAllPoints(b)
        b[key] = t
    end
    b.text = K.Text(b, 13, "text", "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText(k.label)
    b:SetScript("OnClick", function() Pick(k) end)
    return b
end

local function Action(w, text, click)
    local b = K.ArtButton(B, "action_btn_secondary", w, 24)
    b.label = K.Text(b, 13, "text", "CENTER")
    b.label:SetPoint("CENTER")
    b.label:SetText(text)
    b:SetScript("OnClick", click)
    b:SetScript("OnLeave", NoTip)
    return b
end

local function SlotEnter(b)
    if not b.tab then return Tip(b, "Locked", "Buy the ones before it first.") end
    local size = Container("GetContainerNumSlots", b.tab.ID) or 0
    if RealBags() and size == 0 then return Tip(b, "Empty bag slot", "Drop a bag here to use it.") end
    local free = Container("GetContainerNumFreeSlots", b.tab.ID) or 0
    local own = not RealBags()
    Tip(b, own and b.tab.name or "Bank bag", free .. " of " .. size .. " slots free", own and "Right-click: name, icon and what goes in it" or nil)
    for _, cell in ipairs(B.cells) do
        if cell:IsShown() and cell.item then
            local inside = false
            for _, w in ipairs(cell.item.where) do inside = inside or w[1] == b.tab.ID end
            cell:SetAlpha(inside and 1 or 0.25)
        end
    end
end

local function SlotLeave()
    NoTip()
    Refresh(true)
end

local function SlotClick(b, mouse)
    if mouse == "RightButton" then return Settings(b) end
    if b.tab and RealBags() and kind.box then Container("PickupContainerItem", kind.box, b.n) end
end

local function BuildFoot()
    local strip = K.Strip(B)
    B.strip, B.slots = strip, {}
    for i = 1, 7 do
        local b = CreateFrame("Button", nil, strip)
        b:SetSize(SLOT, SLOT)
        b:SetPoint("LEFT", strip, "LEFT", 9 + (i - 1) * STEP, 0)
        b.edge, b.icon = C.Slot(b, SLOT, "ARTWORK")
        b.edge:SetPoint("CENTER")
        b:RegisterForDrag("LeftButton")
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnEnter", SlotEnter)
        b:SetScript("OnLeave", SlotLeave)
        b:SetScript("OnClick", SlotClick)
        b:SetScript("OnReceiveDrag", SlotClick)
        b:SetScript("OnDragStart", SlotClick)
        B.slots[i] = b
    end
    local ok, buy = pcall(CreateFrame, "Button", nil, B, "BankPanelPurchaseButtonScriptTemplate")
    if ok and buy then
        buy:SetSize(SLOT, SLOT)
        buy:SetFrameLevel(B:GetFrameLevel() + 8)
        buy.plus = K.Text(buy, 18, "title", "CENTER")
        buy.plus:SetPoint("CENTER")
        buy.plus:SetText("+")
        local hl = buy:CreateTexture(nil, "HIGHLIGHT")
        hl:SetSize(SLOT - 8, SLOT - 8)
        hl:SetPoint("CENTER")
        hl:SetColorTexture(0.85, 0.90, 1, 0.16)
        buy:SetScript("OnEnter", function(b)
            Tip(b, RealBags() and "Buy a bag slot" or "Buy a bank tab", "Costs " .. K.Money(b.data and b.data.tabCost or 0, 3))
        end)
        buy:SetScript("OnLeave", NoTip)
        B.buy = buy
    end
    B.cost = K.Text(strip, 12, "sub", "RIGHT")
    B.cost:SetPoint("RIGHT", strip, "RIGHT", -12, 0)
    local gold = CreateFrame("Button", nil, strip)
    gold:SetSize(80, 24)
    gold:SetPoint("RIGHT", strip, "RIGHT", -12, 0)
    gold.text = K.Text(gold, 14, "text", "RIGHT")
    gold.text:SetPoint("RIGHT")
    gold:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    gold:SetScript("OnClick", function(_, mouse)
        local out = mouse == "RightButton"
        if not Ask(out and "CanWithdrawMoney" or "CanDepositMoney", kind.type) then return end
        StaticPopup_Hide(out and "BANK_MONEY_DEPOSIT" or "BANK_MONEY_WITHDRAW")
        StaticPopup_Show(out and "BANK_MONEY_WITHDRAW" or "BANK_MONEY_DEPOSIT", nil, nil, { bankType = kind.type })
    end)
    gold:SetScript("OnEnter", function(b) Tip(b, "Warband gold", "Click: deposit", "Right-click: withdraw") end)
    gold:SetScript("OnLeave", NoTip)
    B.gold = gold
    B.clean = K.Medal(B, strip, "clean")
    B.clean.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    B.clean.label:SetText("Clean up")
    B.clean:SetScript("OnLeave", NoTip)
    B.clean:SetScript("OnClick", function()
        if InCombatLockdown() then return Say("Can't sort your bank in combat.") end
        PlaySound(SOUNDKIT and SOUNDKIT.UI_BAG_SORTING_01 or 856)
        Container("SortBank", kind.type)
    end)
    B.all = Action(108, "Deposit all", DepositAll)
    B.all:SetPoint("TOPRIGHT", strip, "BOTTOMRIGHT", -2, -7)
    B.all:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    B.all:SetScript("OnEnter", function(b)
        Tip(b, "Deposit all", "Stores everything this bank accepts.",
            "Right-click: reagents " .. (GetCVarBool("bankAutoDepositReagents") and "included" or "not included"))
    end)
    B.clean:SetScript("OnEnter", function(b) Tip(b, "Clean up", "Stacks up and sorts what's in this bank.") end)
end

local function Build()
    B = K.Window("GonkastUIBankFrame", K.W, TOP + MIN + K.FOOT)
    K.Header(B, "Bank", "Interface\\Icons\\INV_Misc_Key_14", function(pt) M.db.profile.point = pt end, function(q)
        query, seek = q, true
        Refresh(true)
    end)
    B.tabs = {}
    for i, k in ipairs(KINDS) do B.tabs[i] = NavTab(k) end
    B.match = Action(180, "", DepositMatching)
    B.match:SetPoint("TOPRIGHT", B, "TOPRIGHT", -K.PAD - 2, -82)
    B.match:SetScript("OnEnter", function(b)
        Tip(b, "Deposit matching", "Stores everything you carry that already has a stack in this bank.", "Favorites stay with you.")
    end)
    local panel = K.Inset(B, 16)
    panel:SetPoint("TOPLEFT", B, "TOPLEFT", K.PAD, -TOP)
    panel:SetPoint("BOTTOMRIGHT", B, "BOTTOMRIGHT", -K.PAD, K.FOOT)
    panel:EnableMouse(true)
    if Pad then Pad.Pass(panel) end
    panel:SetScript("OnMouseUp", DropItem)
    panel:SetScript("OnReceiveDrag", DropItem)
    B.panel = panel
    K.Scroller(B, panel, 44)
    B.content = CreateFrame("Frame", nil, B.child)
    B.content:SetPoint("TOPLEFT", B.child, "TOPLEFT", 6, 0)
    B.content:SetSize(K.GRID_W, 10)
    B.cells, B.titles = {}, {}
    B.empty = K.Text(panel, 13, "muted", "CENTER")
    B.empty:SetPoint("CENTER")
    BuildFoot()
    B.Use = function(it) Container("UseContainerItem", it.bag, it.slot) end
    B.Reset = function()
        M.db.profile.point = false
        K.Beside(B, false)
    end
    B:SetScript("OnShow", function()
        K.ApplyScale()
        K.Beside(B, M.db.profile.point)
        Refresh()
        Guards()
    end)
    B:SetScript("OnHide", function()
        B.edit:SetText("")
        B.edit:ClearFocus()
        B.tall = nil
        B.Top()
        if menu then menu:Hide() end
        if M.CloseTab then M.CloseTab() end
        StaticPopup_Hide("GONKASTUI_BANK_REFUND")
        StaticPopup_Hide("ACCOUNT_BANK_DEPOSIT_ALL_NO_REFUND_CONFIRM")
        for _, n in ipairs({ "CONFIRM_BUY_BANK_TAB", "BANK_MONEY_DEPOSIT", "BANK_MONEY_WITHDRAW" }) do StaticPopup_Hide(n) end
        if open then
            open = false
            Ask("CloseBankFrame")
        end
        Guards()
    end)
end

local function Open()
    kind = nil
    for _, k in ipairs(KINDS) do
        if not kind and k.type ~= nil and Ask("CanViewBank", k.type) then kind = k end
    end
    if not kind then return end
    open = true
    B:Show()
end

local EVENTS = { "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "BAG_UPDATE", "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED",
    "BANK_TABS_CHANGED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "BAG_CONTAINER_UPDATE", "ITEM_LOCK_CHANGED",
    "GET_ITEM_INFO_RECEIVED", "PLAYER_MONEY", "ACCOUNT_MONEY", "BANK_TAB_SETTINGS_UPDATED" }

M.OnEnable = function()
    Bags = ns:GetModule("Bags", true)
    if B or not (Bags and Bags:IsEnabled() and Bags.kit and BankFrame and C_Bank and C_Bank.FetchPurchasedBankTabData) then return end
    K = Bags.kit
    Call = K.Call
    kind = KINDS[1]
    Build()
    K.Banish(BankFrame)
    Bags.OnFavorite = function() Refresh() end
    Bags.OnView = Queue
    C.OnRestyle(function()
        for _, cell in ipairs(B.cells) do cell.painted = nil end
        Queue()
    end)
    local ev = CreateFrame("Frame")
    for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event)
        if event == "BANKFRAME_OPENED" then
            Open()
        elseif event == "BANKFRAME_CLOSED" then
            open = false
            B:Hide()
        else
            Queue()
        end
    end)
end
