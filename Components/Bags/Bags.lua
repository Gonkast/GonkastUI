local Addon, ns = ...

local M = ns:NewModule("Bags")
M.label = "Bags"
M.standDowns = { "Sorted" }
M.defaults = { profile = {
    scale = 1,
    point = false,
    view = "grid",
    sort = "group",
    reverse = false,
    collapsed = {},
    favorites = {},
} }

local C = ns.Canvas
local Pad = ns.Pad

local W, PAD = 560, 22
local FOOT, STRIP, STRIP_Y, MEDAL = 108, 52, 44, 72
local LIST_TOP, LIST_H = 128, 492
local GRID_TOP, GRID_MIN, GRID_MAX = 72, 388, 660
local ROWS, ROW_H = 16, 30
local HEADS = 26
local LIST_W = W - 2 * PAD - 12 - 14
local TAB, TAB_ON = 42, 142
local SLOT, BAG = 28, 32
local COL = { name = 44, star = 346, level = 408, value = LIST_W - 8 }
local CELL, GAP, COLS = 40, 4, 11
local TITLE, LINE_GAP, GROUP_GAP = 20, 13, 18
local GRID_W = COLS * (CELL + GAP) - GAP

local PATH = "Interface\\AddOns\\" .. Addon .. "\\Media\\"
local FX = PATH .. "Icons\\Bags\\"
local FRAME = "skin/slot_frame"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local GOLD = { 1, 0.78, 0.31 }

local QUALITY = C.QUALITY

local GREEN = { 0.36, 0.92, 0.38 }
local RED = { 1, 0.36, 0.30 }

local GROUPS = {
    { key = "new", label = "New", icon = "Interface\\Icons\\INV_Misc_Gift_02" },
    { key = "fav", label = "Favorites", icon = FX .. "bag_fav" },
    { key = "quest", label = "Quest", icon = "Interface\\Icons\\INV_Misc_Book_08" },
    { key = "equip", label = "Equipment", icon = "Interface\\Icons\\INV_Sword_04" },
    { key = "use", label = "Consumables", icon = "Interface\\Icons\\INV_Potion_51" },
    { key = "trade", label = "Professions", icon = "Interface\\Icons\\Trade_BlackSmithing" },
    { key = "misc", label = "Other", icon = "Interface\\Icons\\INV_Misc_Gear_01" },
    { key = "junk", label = "Junk", icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01" },
}
local CLASS_GROUP = {
    [0] = "use", [2] = "equip", [3] = "trade", [4] = "equip", [5] = "trade", [6] = "equip",
    [7] = "trade", [8] = "use", [9] = "trade", [11] = "equip", [12] = "quest", [16] = "use", [19] = "trade",
}
local GROUP_ORDER = {}
for i, g in ipairs(GROUPS) do GROUP_ORDER[g.key] = i end

local TABS = { { key = "all", label = "All items", icon = "Interface\\Icons\\INV_Misc_Bag_08" }, GROUPS[2], GROUPS[1] }
for i = 3, #GROUPS do TABS[#TABS + 1] = GROUPS[i] end

local F
local items = {}
local view, blocks = {}, {}
local fresh = {}
local offset = 0
local KEYS = (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or KEYRING_CONTAINER

local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok then return a, b, c, d, e end
end

local function ItemInfo(link) return ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(link) end
local function ItemInstant(id) return ((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant)(id) end

local SkinFile = C.SkinTga

local function Text(parent, size, role, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, size)
    C.Paint(fs, role or "text")
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

local Slot = C.Slot

local function EdgeColor(edge, quality)
    local q = QUALITY[quality or 1]
    if q and (quality or 1) > 1 then edge:SetVertexColor(q[1], q[2], q[3], 1) else edge:SetVertexColor(0.035, 0.037, 0.045, 1) end
end

local API = ns.API

local function IsRed(c)
    if type(c) ~= "table" then return false end
    local x, y, z = c.r, c.g, c.b
    if not (API.IsSafeNumber(x) and API.IsSafeNumber(y) and API.IsSafeNumber(z)) then return false end
    return x > 0.9 and y < 0.25 and z < 0.25
end

local function ReadRed(it)
    local data = C_TooltipInfo.GetBagItem(it.bag, it.slot)
    if not (data and data.lines) then return nil end
    for i, line in ipairs(data.lines) do
        local text = line.leftText
        if type(text) == "string" then
            if text == RETRIEVING_ITEM_INFO then return nil end
            if it.class == 9 and i > 1 and text:find("^\n") then break end
            if not text:find("%d+ / %d+") and (IsRed(line.leftColor) or (line.rightText and IsRed(line.rightColor))) then
                return true
            end
        end
    end
    return false
end

local redCache = {}
local RED_CLASS = { [0] = true, [2] = true, [4] = true, [9] = true }
local function CannotUse(it)
    if not (it.link and it.known and RED_CLASS[it.class or -1] and it.quality > 0 and it.bag ~= KEYS and C_TooltipInfo) then return false end
    local v = redCache[it.link]
    if v == nil then
        local ok, red = pcall(ReadRed, it)
        if ok then v = red end
        redCache[it.link] = v
    end
    return v == true
end

local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
local BOTH_HANDS = { 16, 17 }

local function LinkLevel(link)
    return Call((C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo, link)
end

local worn = {}
local function WornLevel(slot)
    local w = worn[slot]
    if not w then
        local link = GetInventoryItemLink("player", slot)
        w = { link = link }
        if link then w.level = LinkLevel(link) elseif not GetInventoryItemID("player", slot) then w.level = 0 end
        worn[slot] = w
    end
    return w.level, w.link
end

local function HasRanged()
    local fn = C_PaperDollInfo and C_PaperDollInfo.IsRangedSlotShown
    if fn then return Call(fn) and true or false end
    return _G.CharacterRangedSlot ~= nil
end

local function IsUpgrade(it)
    local slots = SLOTS[it.equip or ""]
    if not (slots and it.level and it.level > 1 and it.quality > 0) or it.red then return false end
    if slots[1] == 18 and not HasRanged() then slots = SLOTS.INVTYPE_2HWEAPON end
    if it.equip == "INVTYPE_WEAPON" and Call(CanDualWield) then slots = BOTH_HANDS end
    local main, mainLink = WornLevel(16)
    local mainLoc = mainLink and select(4, Call(ItemInstant, mainLink))
    local twoHand = mainLoc == "INVTYPE_2HWEAPON"
    if it.equip == "INVTYPE_2HWEAPON" then
        local off = WornLevel(17)
        return main ~= nil and off ~= nil and it.level > math.max(main, off)
    end
    for _, slot in ipairs(slots) do
        local level = WornLevel(slot)
        if slot == 17 and twoHand then level = main end
        if level and it.level > level then return true end
    end
    return false
end

local function IsFavorite(id) return id ~= nil and M.db.profile.favorites[id] == true end

local function BagList()
    local list = {}
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do list[#list + 1] = bag end
    if type(KEYS) == "number" and (Call(C_Container.GetContainerNumSlots, KEYS) or 0) > 0 then list[#list + 1] = KEYS end
    return list
end

local function Slots()
    local used, total = 0, 0
    for _, bag in ipairs(BagList()) do
        if bag ~= KEYS then
            local n = Call(C_Container.GetContainerNumSlots, bag) or 0
            local free = Call(C_Container.GetContainerNumFreeSlots, bag) or 0
            used, total = used + n - free, total + n
        end
    end
    return used, total
end

local known = {}
local function ReadItem(bag, slot, ci)
    local link, count = ci.hyperlink, ci.stackCount or 1
    local it = {
        bag = bag, slot = slot, id = ci.itemID, link = link, icon = ci.iconFileID,
        count = count, least = count, locked = ci.isLocked and true or false, quality = ci.quality or 1, where = { { bag, slot } },
    }
    local k = link and known[link]
    if k then
        for key, v in pairs(k) do it[key] = v end
        it.quality = ci.quality or k.quality
        if ci.hasNoValue then it.price = 0 end
        it.fav = IsFavorite(it.id)
        it.red = CannotUse(it)
        it.up = IsUpgrade(it)
        return it
    end
    local ok, name, _, quality, level, _, kind, sub, stack, _, _, price = pcall(ItemInfo, link or ci.itemID)
    if ok and name then
        it.name, it.kind, it.sub = name, kind, sub
        it.quality = ci.quality or quality or 1
        it.level, it.price, it.maxStack, it.known = level, price, stack, true
    end
    local okI, _, kindI, subI, equip, _, classID = pcall(ItemInstant, ci.itemID)
    if okI then it.class, it.kind, it.sub, it.equip = classID, it.kind or kindI, it.sub or subI, equip end
    it.name = it.name or ci.itemName or (link and link:match("%[(.-)%]")) or ("Item " .. ci.itemID)
    it.group = it.quality == 0 and "junk" or CLASS_GROUP[it.class or -1] or "misc"
    if it.class == 2 or it.class == 4 then
        it.level = link and LinkLevel(link) or it.level
    else
        it.level = nil
    end
    it.spot = SLOTS[it.equip or ""] and _G[it.equip] or nil
    it.search = (it.name .. " " .. (it.kind or "") .. " " .. (it.sub or "") .. " " .. (it.spot or "")):lower()
    if link and it.known then
        known[link] = { name = it.name, kind = it.kind, sub = it.sub, quality = it.quality, level = it.level, price = it.price,
            maxStack = it.maxStack, known = true, class = it.class, equip = it.equip, group = it.group, spot = it.spot, search = it.search }
    end
    if ci.hasNoValue then it.price = 0 end
    it.fav = IsFavorite(it.id)
    it.red = CannotUse(it)
    it.up = IsUpgrade(it)
    return it
end

local function Collect(bags, items)
    wipe(items)
    wipe(worn)
    local byLink = {}
    for _, bag in ipairs(bags) do
        for slot = 1, (Call(C_Container.GetContainerNumSlots, bag) or 0) do
            local ci = Call(C_Container.GetContainerItemInfo, bag, slot)
            if ci and ci.itemID then
                local new = C_NewItems and Call(C_NewItems.IsNewItem, bag, slot) and true or false
                local it = ci.hyperlink and byLink[ci.hyperlink]
                if it then
                    local count = ci.stackCount or 1
                    it.count = it.count + count
                    it.where[#it.where + 1] = { bag, slot }
                    if count < it.least then it.bag, it.slot, it.least, it.locked = bag, slot, count, ci.isLocked and true or false end
                else
                    it = ReadItem(bag, slot, ci)
                    items[#items + 1] = it
                    if it.link and (it.maxStack or 1) > 1 then byLink[it.link] = it end
                end
                it.new = it.new or new
            end
        end
    end
end

local function Scan()
    Collect(BagList(), items)
    for _, it in ipairs(items) do
        local key = it.link or it.id
        if it.new then fresh[key] = true end
        it.fresh = fresh[key] == true
    end
end

local function Default(a, b)
    if a.quality ~= b.quality then return a.quality > b.quality end
    if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
    if a.name ~= b.name then return a.name < b.name end
    if a.bag ~= b.bag then return a.bag < b.bag end
    return a.slot < b.slot
end

local function Worth(it) return (it.price or 0) * it.count end
local SORT = {
    name = function(it) return it.name end,
    level = function(it) return -(it.level or 0) end,
    value = function(it) return -Worth(it) end,
}

local function GroupOf(it)
    if it.fresh and it.group ~= "junk" then return "new" end
    return it.fav and "fav" or it.group
end

local function Hit(it, query)
    query = query or M.query
    return not query or it.search:find(query, 1, true) ~= nil
end

local function IsGrid() return M.db.profile.view ~= "list" end

local function Grouped(a, b)
    local x, y = GroupOf(a), GroupOf(b)
    if x ~= y then return GROUP_ORDER[x] < GROUP_ORDER[y] end
    return Default(a, b)
end

local function Together(a, b)
    if a.group ~= b.group then return GROUP_ORDER[a.group] < GROUP_ORDER[b.group] end
    return Default(a, b)
end

local function Blocks(items, blocks, query)
    wipe(blocks)
    if M.db.profile.view == "one" then
        table.sort(items, Together)
        if #items > 0 then blocks[1] = { label = "All items" } end
        for i, it in ipairs(items) do
            blocks[1][i] = it
            it.miss = query ~= nil and not Hit(it, query)
        end
        return
    end
    table.sort(items, Grouped)
    local last, block
    for _, it in ipairs(items) do
        local group = GroupOf(it)
        if group ~= last then
            last = group
            block = { label = GROUPS[GROUP_ORDER[group]].label }
            blocks[#blocks + 1] = block
        end
        block[#block + 1] = it
        it.miss = query ~= nil and not Hit(it, query)
    end
end

local function FilterList()
    local p = M.db.profile
    local tab = M.tab or "all"
    wipe(view)
    local list = {}
    for _, it in ipairs(items) do
        it.miss = false
        local ok = tab == "all" or (tab == "new" and it.fresh) or (tab == "fav" and it.fav) or tab == it.group
        if ok and Hit(it) then list[#list + 1] = it end
    end
    if tab ~= "all" then
        local key = SORT[p.sort]
        table.sort(list, function(a, b)
            if a.fav ~= b.fav then return a.fav end
            if key then
                local x, y = key(a), key(b)
                if x ~= y then
                    if p.reverse then return x > y end
                    return x < y
                end
            end
            return Default(a, b)
        end)
        for _, it in ipairs(list) do view[#view + 1] = it end
        return
    end
    table.sort(list, Grouped)
    local last, head
    for _, it in ipairs(list) do
        local group = GroupOf(it)
        if group ~= last then
            last = group
            head = { head = group, label = GROUPS[GROUP_ORDER[group]].label, n = 0 }
            view[#view + 1] = head
        end
        head.n = head.n + 1
        if not p.collapsed[group] or M.query then view[#view + 1] = it end
    end
end

local function Filter()
    if IsGrid() then Blocks(items, blocks, M.query) else FilterList() end
end

local COIN = { { 10000, "Gold" }, { 100, "Silver" }, { 1, "Copper" } }
local function CoinFile(kind)
    return C.CoinFile(kind:lower()) or "Interface\\MoneyFrame\\UI-" .. kind .. "Icon"
end
local function CoinIcon(kind)
    return "|T" .. CoinFile(kind) .. (C.CoinFile("gold") and ":14:14:2:0|t" or ":12:12:2:0|t")
end
local function Money(v, max)
    v = math.floor(v or 0)
    local out = {}
    for _, c in ipairs(COIN) do
        local q = math.floor(v / c[1])
        v = v % c[1]
        if q > 0 and #out < (max or 2) then
            out[#out + 1] = (c[1] == 10000 and BreakUpLargeNumbers and BreakUpLargeNumbers(q) or q) .. CoinIcon(c[2])
        end
    end
    return #out > 0 and table.concat(out, "  ") or "0" .. CoinIcon(COIN[3][2])
end

local Refresh, Layout

local function AtMerchant() return MerchantFrame and MerchantFrame:IsShown() and true or false end

local function Owner(o)
    local row = o.row or o:GetParent()
    return row and row.win or F
end

local function TipBeside(btn, win)
    local F = win or Owner(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    local k = btn:GetEffectiveScale() / GameTooltip:GetEffectiveScale()
    if (F:GetLeft() or 0) * F:GetEffectiveScale() > 340 * UIParent:GetEffectiveScale() then
        GameTooltip:SetPoint("TOPRIGHT", btn, "TOPLEFT", ((F:GetLeft() or 0) - (btn:GetLeft() or 0)) * k - 8, 6)
    else
        GameTooltip:SetPoint("TOPLEFT", btn, "TOPRIGHT", ((F:GetRight() or 0) - (btn:GetRight() or 0)) * k + 8, 6)
    end
end

local function RowTooltip(btn)
    local it = btn.row and btn.row.item
    if not (it and it.bag) then return end
    TipBeside(btn)
    if it.bag == KEYS and KeyRingButtonIDToInvSlotID then
        pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", KeyRingButtonIDToInvSlotID(it.slot))
    else
        pcall(GameTooltip.SetBagItem, GameTooltip, it.bag, it.slot)
    end
    if #it.where > 1 then
        GameTooltip:AddLine(it.count .. " in " .. #it.where .. " stacks", 1, 1, 1)
        GameTooltip:Show()
    end
    if (IsModifiedClick("COMPAREITEMS") or (GetCVarBool and GetCVarBool("alwaysCompareItems"))) and GameTooltip_ShowCompareItem then
        pcall(GameTooltip_ShowCompareItem, GameTooltip)
    end
    if it.fav and AtMerchant() then
        GameTooltip:AddLine("Favorite: protected from selling", GOLD[1], GOLD[2], GOLD[3])
        GameTooltip:Show()
    elseif AtMerchant() and MerchantFrame.selectedTab == 1 and it.bag ~= KEYS and not (CursorHasItem and CursorHasItem()) then
        Call(C_Container.ShowContainerSellCursor, it.bag, it.slot)
    end
end

local function Star(row, over)
    local it = row.item
    if not (it and it.bag) then return row.star:Hide() end
    row.star:SetShown(over or (it.fav and not row.cell))
    if it.fav then
        row.star.tex:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
    else
        row.star.tex:SetVertexColor(0.85, 0.75, 0.6, row.star:IsMouseOver() and 0.9 or 0.4)
    end
end

local function RowLeave(btn)
    local row = btn.row or btn:GetParent()
    if row.hover then
        local over = row:IsMouseOver()
        row.hover:SetShown(over)
        Star(row, over)
    end
    GameTooltip:Hide()
    if ResetCursor then ResetCursor() end
end

local function PadFollow(btn)
    if Owner(btn) ~= F or IsGrid() or not (Pad and Pad.Connected()) then return end
    C_Timer.After(0, function()
        if IsGrid() or not Pad.IsNode(btn) then return end
        local at, last = 0, 0
        for i, row in ipairs(F.rows) do
            if row == (btn.row or btn:GetParent()) then at = i end
            if row:IsShown() then last = i end
        end
        local was = offset
        if at >= last - 1 then offset = offset + 5 elseif at <= 2 then offset = offset - 5 else return end
        Layout()
        local to = F.rows[at - (offset - was)]
        if offset ~= was and to and to.item then Pad.Move(to.item.head and to.head or to.button) end
    end)
end

local function Over(row) return row:IsMouseOver() or (row.button and Pad and Pad.Connected() and Pad.IsNode(row.button)) or false end

local function RowEnter(btn)
    local row = btn.row
    if not row then return end
    row.painted = nil
    PadFollow(btn)
    local it = row.item
    row.hover:Show()
    Star(row, true)
    if it and it.new then
        it.new = false
        row.gem:Hide()
        for _, w in ipairs(it.where) do Call(C_NewItems.RemoveNewItem, w[1], w[2]) end
    end
    RowTooltip(btn)
end

local function StarEnter(star)
    local row = star:GetParent()
    row.painted = nil
    row.hover:Show()
    Star(row, true)
    TipBeside(star)
    GameTooltip:AddLine(row.item and row.item.fav and "Remove from favorites" or "Add to favorites", 1, 1, 1)
    GameTooltip:AddLine("Favorites have their own group and can't be sold by accident.", 1, 0.82, 0, true)
    GameTooltip:Show()
end

local function StarClick(star)
    local it = star:GetParent().item
    if not (it and it.id) then return end
    local on = not IsFavorite(it.id)
    M.db.profile.favorites[it.id] = on or nil
    it.fav = on
    for _, other in ipairs(items) do if other.id == it.id then other.fav = on end end
    PlaySound(SOUNDKIT and (on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF) or 856)
    GameTooltip:Hide()
    Refresh(true)
    if M.OnFavorite then M.OnFavorite() end
end

local function Guard(row)
    local it, b = row.item, row.button
    if row.win then
        if b and not b.guarded then
            b.guarded = true
            b:RegisterForClicks("LeftButtonUp")
        end
        return
    end
    local on = it ~= nil and (it.fav == true and AtMerchant() or M.Deposit ~= nil)
    if not b or (b.guarded or false) == on then return end
    b.guarded = on
    if on then b:RegisterForClicks("LeftButtonUp") else b:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
end

local function GuardNotice(btn, mouse)
    if mouse ~= "RightButton" or not btn.guarded then return end
    local win = btn.row and btn.row.win
    if win then
        if btn:IsMouseOver() and btn.row.item then win.Use(btn.row.item) end
    elseif M.Deposit then
        if btn:IsMouseOver() and btn.row and btn.row.item then M.Deposit(btn.row.item) end
    elseif UIErrorsFrame then
        UIErrorsFrame:AddMessage("Favorite: remove the star to sell it.", GOLD[1], GOLD[2], GOLD[3])
    end
end

local function Scroll(self, delta)
    local win = Owner(self)
    if win ~= F then return win.Wheel(delta) end
    offset = offset - delta * (IsGrid() and CELL + GAP or 2)
    Layout()
end

local function ToggleGroup(btn)
    local e = btn:GetParent().item
    if not (e and e.head) then return end
    local c = M.db.profile.collapsed
    c[e.head] = not c[e.head] or nil
    Filter()
    Layout()
end

local function MakeGem(parent, w, h)
    local t = parent:CreateTexture(nil, "OVERLAY", nil, 3)
    t:SetTexture(C.SkinFile("fx\\gem"))
    t:SetTexCoord(0, 26 / 32, 0, 1)
    t:SetSize(w, h)
    t:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    return t
end

local function MakeButton(holder, name, slot)
    local b = CreateFrame("Button", name, holder, "ContainerFrameItemButtonTemplate")
    b:SetID(slot)
    for _, v in pairs(b) do
        if type(v) == "table" and v ~= holder and type(v.Hide) == "function" and type(v.ClearAllPoints) == "function" then
            v:Hide()
            v:ClearAllPoints()
        end
    end
    for _, r in ipairs({ b:GetRegions() }) do r:SetAlpha(0) end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do
        local t = b[get] and b[get](b)
        if t then t:SetAlpha(0) end
    end
    b:Hide()
    b:SetScript("OnUpdate", nil)
    b:SetScript("OnEnter", RowEnter)
    b:SetScript("OnLeave", RowLeave)
    b.UpdateTooltip = RowTooltip
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", Scroll)
    b:HookScript("OnMouseUp", GuardNotice)
    return b
end

local holders = { list = {}, grid = {}, bank = {} }

local function Holder(view, bag, parent)
    local h = holders[view][bag]
    if h and not (h.late and not InCombatLockdown()) then return h end
    if h then h:Hide() end
    parent = parent or (view == "grid" and F.content or F.list)
    h = CreateFrame("Frame", nil, parent)
    h:SetAllPoints(parent)
    h:SetID(bag)
    h.late, h.slots = InCombatLockdown(), {}
    holders[view][bag] = h
    return h
end

local function ItemButton(view, bag, slot, parent)
    local h = Holder(view, bag, parent)
    local b = h.slots[slot]
    if b and not (b.late and not InCombatLockdown()) then return b end
    if b then
        b:Hide()
        if b.row then b.row.button = nil end
    end
    local name = b and nil or ("GonkastUIBag%s%s_%d"):format(view, bag == KEYS and "Key" or bag, slot)
    b = MakeButton(h, name, slot)
    b.late = InCombatLockdown()
    h.slots[slot] = b
    return b
end

local function Stock()
    if not F or InCombatLockdown() then return end
    for _, bag in ipairs(BagList()) do
        for slot = 1, (Call(C_Container.GetContainerNumSlots, bag) or 0) do
            ItemButton("list", bag, slot)
            ItemButton("grid", bag, slot)
        end
    end
end

local function Detach(row)
    local b = row.button
    if not b then return end
    row.button = nil
    b.row = nil
    b:Hide()
end

local function Attach(row, e)
    local b = row.win and ItemButton("bank", e.bag, e.slot, row.win.content) or ItemButton(row.cell and "grid" or "list", e.bag, e.slot)
    if row.button == b then return end
    Detach(row)
    if b.row then b.row.button = nil end
    b.row, row.button = row, b
    b:ClearAllPoints()
    b:SetAllPoints(row)
    b:SetFrameLevel(row:GetFrameLevel() + 1)
    b:Show()
end

local function MakeStar(row, w, h, size)
    local star = CreateFrame("Button", nil, row)
    star:SetSize(w, h)
    star:SetFrameLevel(row:GetFrameLevel() + 4)
    star.tex = star:CreateTexture(nil, "OVERLAY")
    star.tex:SetTexture(FX .. "bag_star")
    star.tex:SetSize(size, size)
    star.tex:SetPoint("CENTER")
    star:SetScript("OnClick", StarClick)
    star:SetScript("OnEnter", StarEnter)
    star:SetScript("OnLeave", RowLeave)
    if star.SetPassThroughButtons and not InCombatLockdown() then pcall(star.SetPassThroughButtons, star, "RightButton") end
    star:EnableMouseWheel(true)
    star:SetScript("OnMouseWheel", Scroll)
    star:Hide()
    if Pad then Pad.Ignore(star) end
    row.star = star
    return star
end

local function MakeCooldown(row)
    local cd = CreateFrame("Cooldown", nil, row, "CooldownFrameTemplate")
    cd:SetAllPoints(row.icon)
    cd:EnableMouse(false)
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
    row.cd = cd
end

local function MakeUp(parent)
    local up = parent:CreateTexture(nil, "OVERLAY")
    up:SetTexture(FX .. "bag_up")
    up:SetSize(13, 13)
    up:SetVertexColor(GREEN[1], GREEN[2], GREEN[3])
    return up
end

local function MakeRow(parent, i)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(LIST_W, ROW_H)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(i - 1) * ROW_H)
    MakeStar(row, 24, ROW_H, 14):SetPoint("LEFT", row, "LEFT", COL.star, 0)

    if i % 2 == 0 then
        local stripe = row:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints(row)
        C.PaintLine(stripe, 0.07)
    end
    local hover = CreateFrame("Frame", nil, row)
    hover:SetAllPoints(row)
    hover:SetFrameLevel(row:GetFrameLevel())
    local band = hover:CreateTexture(nil, "BACKGROUND", nil, 1)
    band:SetPoint("TOPLEFT", 0, -1)
    band:SetPoint("BOTTOMRIGHT", 0, 1)
    band:SetTexture(WHITE)
    local c = C.Art("line") or { 0.44, 0.46, 0.53 }
    local cr, cg, cb = math.min(1, c[1] * 1.7), math.min(1, c[2] * 1.7), math.min(1, c[3] * 1.7)
    band:SetGradient("HORIZONTAL", CreateColor(cr, cg, cb, 0.15), CreateColor(cr, cg, cb, 0.03))
    local tick = hover:CreateTexture(nil, "BACKGROUND", nil, 2)
    tick:SetPoint("TOPLEFT", 0, -1)
    tick:SetPoint("BOTTOMLEFT", 0, 1)
    tick:SetWidth(2)
    tick:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
    hover:Hide()
    row.hover = hover

    row.edge, row.icon, row.frame = Slot(row, SLOT, "ARTWORK")
    row.edge:SetPoint("CENTER", row, "LEFT", 6 + SLOT / 2, 0)
    MakeCooldown(row)
    row.gem = MakeGem(row, 9, 11)
    row.gem:SetPoint("CENTER", row.frame, "TOPLEFT", 3, -3)

    row.name = Text(row, 13)
    row.name:SetPoint("LEFT", row, "LEFT", COL.name, 0)
    row.count = Text(row, 12, "sub")
    row.count:SetPoint("LEFT", row.name, "RIGHT", 6, 0)
    row.spot = Text(row, 12, "muted")
    row.spot:SetPoint("LEFT", row.name, "RIGHT", 10, 0)
    row.level = Text(row, 12, "text", "RIGHT")
    row.level:SetPoint("RIGHT", row, "LEFT", COL.level, 0)
    row.up = MakeUp(row)
    row.up:SetPoint("RIGHT", row.level, "LEFT", -4, 0)
    row.value = Text(row, 12, "text", "RIGHT")
    row.value:SetPoint("RIGHT", row, "LEFT", COL.value, 0)

    local head = CreateFrame("Button", nil, row)
    head:SetAllPoints(row)
    head:SetFrameLevel(row:GetFrameLevel() + 3)
    head:SetScript("OnClick", ToggleGroup)
    head:SetScript("OnEnter", PadFollow)
    head:EnableMouseWheel(true)
    head:SetScript("OnMouseWheel", Scroll)
    head.gem = MakeGem(head, 10, 6)
    head.gem:SetPoint("CENTER", head, "LEFT", 6 + SLOT / 2, 0)
    head.text = Text(head, 13, "title")
    head.text:SetPoint("LEFT", head, "LEFT", COL.name, 0)
    head.n = Text(head, 12, "muted")
    head.n:SetPoint("LEFT", head.text, "RIGHT", 6, 0)
    head.line = head:CreateTexture(nil, "ARTWORK")
    head.line:SetTexture(WHITE)
    head.line:SetHeight(1)
    head.line:SetPoint("LEFT", head.n, "RIGHT", 10, 0)
    head.line:SetPoint("RIGHT", head, "RIGHT", -6, 0)
    row.head = head
    return row
end

local function MakeCell(parent, win)
    local row = CreateFrame("Frame", nil, parent)
    row.win = win
    row:SetSize(CELL, CELL)
    row.cell = true
    row.edge, row.icon, row.frame = Slot(row, CELL, "ARTWORK")
    row.edge:SetPoint("CENTER")
    row.hover = C.Select(row, row, FRAME) or row:CreateTexture(nil, "BACKGROUND")
    row.hover:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    row.hover:Hide()
    MakeCooldown(row)
    local top = CreateFrame("Frame", nil, row)
    top:SetAllPoints(row)
    top:SetFrameLevel(row:GetFrameLevel() + 3)
    row.gem = MakeGem(top, 11, 13)
    row.gem:SetPoint("CENTER", row, "TOPLEFT", 4, -4)
    row.up = MakeUp(top)
    row.up:SetPoint("TOPRIGHT", row, "TOPRIGHT", -4, -4)
    row.count = Text(top, 12, "text", "RIGHT")
    row.count:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 5)
    MakeStar(row, 15, 15, 13):SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 4, 4)
    return row
end

local function Each(fn)
    if not F then return end
    for _, row in ipairs(IsGrid() and F.cells or F.rows) do
        if row:IsShown() and row.item and row.item.bag then fn(row) end
    end
end

local function Cooldown(row)
    local it = row.item
    if not (it and it.bag) then return end
    local ok, start, duration = pcall(C_Container.GetContainerItemCooldown, it.bag, it.slot)
    if not (ok and pcall(row.cd.SetCooldown, row.cd, start, duration)) then row.cd:Clear() end
end

local function Lock(row, read)
    local it = row.item
    if not (it and it.bag) then return end
    if not read then
        local ci = Call(C_Container.GetContainerItemInfo, it.bag, it.slot)
        it.locked = ci and ci.isLocked and true or false
    end
    local locked = it.locked
    row.icon:SetDesaturated(locked)
    row:SetAlpha(it.miss and 0.18 or locked and 0.5 or 1)
end

local function FillItem(row, e, over)
    EdgeColor(row.edge, e.quality)
    row.icon:SetTexture(e.icon)
    row.icon:SetVertexColor(1, e.red and 0.35 or 1, e.red and 0.35 or 1)
    local dim = e.quality == 0 and 0.6 or 1
    row.edge:SetAlpha(dim)
    row.icon:SetAlpha(dim)
    row.frame:SetAlpha(dim)
    row.gem:SetShown(e.new)
    row.up:SetShown(e.up)
    row.hover:SetShown(over)
    Star(row, over)
    Guard(row)
    Cooldown(row)
    Lock(row)
end

local function Width(fs) return Call(fs.GetUnboundedStringWidth, fs) or fs:GetStringWidth() or 0 end

local PARTS = { "edge", "icon", "frame", "cd", "gem", "name", "count", "spot", "up", "level", "value", "star" }

local function FillRow(row, e)
    row.item = e
    row:SetShown(e ~= nil)
    local isHead = e ~= nil and e.head ~= nil
    if not e or isHead then Detach(row) else Attach(row, e) end
    if not e then return end
    for _, k in ipairs(PARTS) do row[k]:SetShown(not isHead) end
    row.head:SetShown(isHead)
    if isHead then
        row:SetAlpha(1)
        row.hover:Hide()
        local closed = M.db.profile.collapsed[e.head] and not M.query
        local sub, gem = C.Color("sub"), row.head.gem
        row.head.text:SetText(e.label)
        row.head.n:SetText(e.n)
        if closed then
            gem:SetSize(6, 10)
            gem:SetTexCoord(13 / 32, 26 / 32, 0, 1)
        else
            gem:SetSize(10, 6)
            gem:SetTexCoord(0, 26 / 32, 0.5, 1)
        end
        row.head.line:SetGradient("HORIZONTAL", CreateColor(sub[1], sub[2], sub[3], closed and 0.25 or 0.5), CreateColor(sub[1], sub[2], sub[3], 0.05))
        return
    end
    FillItem(row, e, Over(row))
    row.name:SetText(e.name)
    local nc = e.red and RED or QUALITY[e.quality] or QUALITY[1]
    row.name:SetTextColor(nc[1], nc[2], nc[3])
    row.count:SetText(e.count > 1 and ("x" .. e.count) or "")
    row.spot:SetText(e.count == 1 and e.spot or "")
    local extra = math.max(Width(row.count), Width(row.spot))
    local room = COL.star - COL.name - (extra > 0 and extra + 12 or 0)
    row.name:SetWidth(math.min(room, Width(row.name) + 2))
    row.level:SetText(e.level and e.level > 1 and e.level or "")
    if e.up then row.level:SetTextColor(GREEN[1], GREEN[2], GREEN[3]) else C.Paint(row.level, "text") end
    row.value:SetText(Worth(e) > 0 and Money(Worth(e), Worth(e) >= 1e6 and 1 or 2) or "")
end

local SHOWN = { "icon", "quality", "red", "new", "up", "fav", "count", "level" }
local function Same(row, e)
    local p = row.painted
    if not p then return false end
    for _, k in ipairs(SHOWN) do if p[k] ~= e[k] then return false end end
    return true
end

local function FillCell(row, e)
    row.item = e
    row:Show()
    Attach(row, e)
    local over = Over(row) and ((row.win or F).scroll:IsMouseOver() or not row:IsMouseOver())
    if not over and Same(row, e) then
        Guard(row)
        Cooldown(row)
        Lock(row, true)
        return
    end
    FillItem(row, e, over)
    local p = not over and (row.last or {}) or nil
    if p then
        for _, k in ipairs(SHOWN) do p[k] = e[k] end
        row.last = p
    end
    row.painted = p
    local level = e.level and e.level > 1 and e.level
    if e.count > 1 then
        row.count:SetText(e.count >= 10000 and math.floor(e.count / 1000) .. "k" or e.count)
    else
        row.count:SetText(level or "")
    end
    if level and e.up then row.count:SetTextColor(GREEN[1], GREEN[2], GREEN[3]) else row.count:SetTextColor(1, 1, 1) end
end

local function Track(shown, total)
    local max = math.max(0, total - shown)
    F.track:SetShown(max > 0)
    if max > 0 then
        local h = F.track.h
        local t = math.max(30, h * shown / total)
        F.thumb:SetHeight(t)
        F.thumb:ClearAllPoints()
        F.thumb:SetPoint("TOP", F.track, "TOP", 0, -(h - t) * offset / max)
        F.thumb.travel, F.thumb.max = h - t, max
    end
end

local function Resize(top, h)
    F.panel:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -top)
    F.track.h = h - 16
    local tall = top + h + FOOT
    if math.abs(F:GetHeight() - tall) < 0.5 then return end
    local x, y = F:GetLeft(), F:GetBottom()
    if x and y then
        F:ClearAllPoints()
        F:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
    end
    F:SetHeight(tall)
end

local function LayoutList()
    local heads = (M.tab or "all") ~= "all"
    local rows = heads and ROWS - 1 or ROWS
    Resize(LIST_TOP, LIST_H)
    F.headBar:SetShown(heads)
    F.list:SetPoint("TOPLEFT", F.panel, "TOPLEFT", 6, heads and -(6 + HEADS) or -6)
    offset = math.max(0, math.min(math.max(0, #view - rows), offset))
    for i, row in ipairs(F.rows) do FillRow(row, i <= rows and view[i + offset] or nil) end
    Track(rows, #view)
    F.empty:SetShown(#view == 0)
    F.empty:SetText(M.query and "Nothing matches your search" or "Nothing here")
end

local function Flow(frame, blocks, query, win)
    local content, cells, titles = frame.content, frame.cells, frame.titles
    local x, y, line, n, hit = 0, 4, 0, 0, nil
    for i, block in ipairs(blocks) do
        local title = titles[i]
        if not title then
            title = { text = Text(content, 13, "title"), n = Text(content, 12, "muted") }
            title.n:SetPoint("LEFT", title.text, "RIGHT", 6, 0)
            titles[i] = title
        end
        title.text:SetText(block.label)
        title.n:SetText(#block)
        title.text:Show()
        title.n:Show()
        local w = math.max(math.min(COLS, #block) * (CELL + GAP) - GAP, Width(title.text) + 6 + Width(title.n))
        if x > 0 and x + w > GRID_W then
            x, y, line = 0, y + line + LINE_GAP, 0
        end
        title.text:SetPoint("TOPLEFT", content, "TOPLEFT", x + 1, -y)
        for k, it in ipairs(block) do
            n = n + 1
            local cell = cells[n]
            if not cell then
                cell = MakeCell(content, win)
                cells[n] = cell
            end
            local col, r = (k - 1) % COLS, math.floor((k - 1) / COLS)
            cell:SetPoint("TOPLEFT", content, "TOPLEFT", x + col * (CELL + GAP), -(y + TITLE + r * (CELL + GAP)))
            if query and not it.miss and not hit then hit = y end
        end
        x = x + w + GROUP_GAP
        line = math.max(line, TITLE + math.ceil(#block / COLS) * (CELL + GAP) - GAP)
    end
    for i = #blocks + 1, #titles do
        titles[i].text:Hide()
        titles[i].n:Hide()
    end
    for i = n + 1, #cells do
        cells[i].item = nil
        cells[i]:Hide()
        Detach(cells[i])
    end
    return y + line + 6, n, hit
end

local function LayoutGrid()
    local total, n, hit = Flow(F, blocks, M.query)
    M.gridH = math.max(M.gridH or GRID_MIN, math.min(GRID_MAX, total + 12))
    Resize(GRID_TOP, M.gridH)
    local shown = M.gridH - 12
    F.child:SetHeight(math.max(shown, total))
    F.content:SetHeight(math.max(shown, total))
    if M.seek and hit and (hit < offset or hit + TITLE + CELL > offset + shown) then offset = hit - 4 end
    M.seek = nil
    offset = math.max(0, math.min(math.max(0, total - shown), offset))
    F.scroll:SetVerticalScroll(offset)
    n = 0
    for _, block in ipairs(blocks) do
        for _, it in ipairs(block) do
            n = n + 1
            FillCell(F.cells[n], it)
        end
    end
    Track(shown, total)
    F.empty:SetShown(n == 0)
    F.empty:SetText("Nothing here")
end

local first
local function MarkFirst(rows)
    if not (Pad and Pad.Connected()) or InCombatLockdown() then return end
    for _, row in ipairs(rows) do
        local b = row.button
        if b then
            if b ~= first then
                if first then first:SetAttribute("nodepriority", nil) end
                Pad.First(b)
                first = b
            end
            return
        end
    end
end

Layout = function()
    if not F then return end
    local grid = IsGrid()
    F.nav:SetShown(not grid)
    F.list:SetShown(not grid)
    F.scroll:SetShown(grid)
    if grid then
        F.headBar:Hide()
        LayoutGrid()
    else
        LayoutList()
    end
    MarkFirst(grid and F.cells or F.rows)
end

local function JunkList()
    local out, total = {}, 0
    for _, bag in ipairs(BagList()) do
        if bag ~= KEYS then
            for slot = 1, (Call(C_Container.GetContainerNumSlots, bag) or 0) do
                local ci = Call(C_Container.GetContainerItemInfo, bag, slot)
                if ci and ci.quality == 0 and not IsFavorite(ci.itemID) and not ci.hasNoValue and not ci.isLocked then
                    local price = select(11, ItemInfo(ci.hyperlink or ci.itemID))
                    if price and price > 0 then
                        out[#out + 1] = { bag, slot }
                        total = total + price * (ci.stackCount or 1)
                    end
                end
            end
        end
    end
    return out, total
end

local function SellJunk()
    if not AtMerchant() or InCombatLockdown() then return end
    local list = JunkList()
    for i = 1, math.min(8, #list) do Call(C_Container.UseContainerItem, list[i][1], list[i][2]) end
    if #list > 8 then C_Timer.After(0.4, SellJunk) end
end

local function BagBar()
    for _, b in ipairs(F.bags) do
        local icon = GetInventoryItemTexture("player", b.inv)
        b.size = icon and Call(C_Container.GetContainerNumSlots, b.bag) or 0
        b.free = Call(C_Container.GetContainerNumFreeSlots, b.bag) or 0
        b.icon:SetShown(icon ~= nil)
        b.icon:SetTexture(icon)
        EdgeColor(b.edge, icon and GetInventoryItemQuality("player", b.inv))
    end
end

local CanSort = C_Container and C_Container.SortBags or SortBags

local function Footer()
    local used, total = Slots()
    local free = total - used
    BagBar()
    F.free:SetFormattedText("%d of %d slots free", free, total)
    if free <= 2 then F.free:SetTextColor(RED[1], RED[2], RED[3]) else C.Paint(F.free, "sub") end
    local money = GetMoney and GetMoney() or 0
    F.money:SetText(Money(money, money >= 1e6 and 2 or 3))
    F.action.sell = AtMerchant() and #JunkList() > 0
    F.action.label:SetText(F.action.sell and "Sell junk" or "Clean up")
    F.action:SetShown(F.action.sell or CanSort ~= nil)
    for _, b in ipairs(F.views) do
        local on = b.view == M.db.profile.view
        local c = C.Color(on and "title" or "muted")
        for _, t in ipairs(b.marks) do t:SetVertexColor(c[1], c[2], c[3], on and 1 or 0.65) end
    end
end

local function Tabs()
    if IsGrid() then return end
    local count = { all = #items, new = 0, fav = 0 }
    for _, it in ipairs(items) do
        if it.fav then count.fav = count.fav + 1 end
        count[it.group] = (count[it.group] or 0) + 1
        if it.fresh then count.new = count.new + 1 end
    end
    local tab = M.tab or "all"
    local wide = W - 2 * PAD - 8
    local gap = (wide - (#F.tabs - 1) * TAB - TAB_ON) / (#F.tabs - 1)
    local x = 0
    for _, b in ipairs(F.tabs) do
        local on, n = b.key == tab, count[b.key] or 0
        b.n = n
        b:SetWidth(on and TAB_ON or TAB)
        b:SetPoint("TOPLEFT", F.nav, "TOPLEFT", x, 0)
        x = x + b:GetWidth() + gap
        b.box:SetShown(on)
        b.sub:SetText(n == 1 and "1 item" or n .. " items")
        b.badge:SetText((on or b.key == "all" or n == 0) and "" or n)
        b.icon:SetDesaturated(n == 0)
        b:SetAlpha((on or n > 0) and 1 or 0.45)
    end
end

local function Heads()
    local p = M.db.profile
    for key, b in pairs(F.heads) do
        C.Paint(b.text, p.sort == key and "title" or "sub")
        b.arrow:SetShown(p.sort == key)
        if p.reverse then b.arrow:SetTexCoord(0, 26 / 32, 0, 0.5) else b.arrow:SetTexCoord(0, 26 / 32, 0.5, 1) end
    end
end

Refresh = function(keep)
    if not (F and F:IsShown()) then return end
    if not keep then Scan() end
    Filter()
    Tabs()
    Heads()
    Footer()
    Layout()
end

local QUIET, LONGEST, SORTING = 0.15, 0.5, 6
local queued, sortUntil, asked, started = nil, 0, 0, 0
local function Queue()
    if not (F and F:IsShown()) then return end
    asked = GetTime()
    if queued then return end
    queued, started = true, asked
    local function Try()
        local now = GetTime()
        if now < sortUntil and now - asked < QUIET and now - started < LONGEST then C_Timer.After(0.05, Try) return end
        queued = nil
        Refresh()
    end
    C_Timer.After(0.05, Try)
end

local soon = {}
local function Soon(fn)
    if soon[fn] then return end
    soon[fn] = true
    C_Timer.After(0.05, function()
        soon[fn] = nil
        if F and F:IsShown() then Each(fn) end
    end)
end

local function ArtButton(parent, widget, w, h)
    local art = (ns.GetConfig("OptionsArt") or {})[widget] or {}
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    for _, l in ipairs({ { "base", "ARTWORK" }, { "hover_add", "HIGHLIGHT" } }) do
        local e = art[l[1]]
        local t = b:CreateTexture(nil, l[2])
        t:SetTexture(C.SkinFile("options\\" .. widget .. "_" .. l[1] .. ".tga"))
        if e then t:SetTexCoord(e.l, e.r, e.t, e.b) end
        t:SetAllPoints(b)
        if l[1] == "hover_add" then t:SetBlendMode("ADD") end
    end
    return b
end

local function Inset(parent, edge)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetBackdrop({
        bgFile = SkinFile("inset_bg"), edgeFile = SkinFile("inset_border"),
        tile = true, tileSize = 128, edgeSize = edge,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    return f
end

local function Strip(win)
    local s = Inset(win, 16)
    s:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", PAD, STRIP_Y)
    s:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -PAD, STRIP_Y)
    s:SetHeight(STRIP)
    return s
end

local HEX_GROW = 1.16
local function Medal(win, strip, art)
    art = art and C.HexIcons() and ns.Icons.Hex[art]
    local b = CreateFrame("Button", nil, win)
    b:SetSize(MEDAL, MEDAL)
    b:SetPoint("CENTER", strip, "CENTER")
    b:SetFrameLevel(strip:GetFrameLevel() + 10)
    local ring = b:CreateTexture(nil, "ARTWORK", nil, 0)
    ring:SetAllPoints(b)
    if art then
        ring:ClearAllPoints()
        ring:SetPoint("CENTER")
        ring:SetSize(MEDAL * HEX_GROW, MEDAL * HEX_GROW)
        ring:SetTexture(art)
    else
        C.ApplyTexture(ring, "skin/06_circular_medallion")
    end
    C.IconShadow(b, ring, "BACKGROUND", nil, not art)
    local side = MEDAL * 0.7
    local mask = b:CreateMaskTexture()
    mask:SetTexture(PATH .. "Masks\\circle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize(side, side)
    mask:SetPoint("CENTER")
    b.icon = b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.icon:SetSize(side, side)
    b.icon:SetPoint("CENTER")
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.icon:AddMaskTexture(mask)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetSize(side, side)
    hl:SetPoint("CENTER")
    hl:SetColorTexture(0.85, 0.90, 1, 0.16)
    hl:AddMaskTexture(mask)
    b.face = b.icon
    if art then
        b.face = ring
        b.icon:Hide()
        hl:RemoveMaskTexture(mask)
        hl:SetTexture(art)
        hl:SetVertexColor(1, 1, 1, 0.25)
        hl:SetBlendMode("ADD")
        hl:SetSize(MEDAL * HEX_GROW, MEDAL * HEX_GROW)
    end
    b.label = Text(b, 13, "title", "CENTER")
    b.label:SetPoint("TOP", b, "BOTTOM", 0, -1)
    return b
end

local function TabTip(b)
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:AddLine(b.label, 1, 1, 1)
    GameTooltip:AddLine(b.n == 1 and "1 item" or (b.n or 0) .. " items", 1, 0.82, 0)
    GameTooltip:Show()
end

local windows = {}
local function ApplyScale()
    local a, b = C.Root():GetEffectiveScale(), UIParent:GetEffectiveScale()
    local k = (a and b and b > 0 and a / b or 1) * (M.db.profile.scale or 1)
    for _, win in ipairs(windows) do win:SetScale(k) end
end

local function Place()
    local pt = M.db.profile.point
    F:ClearAllPoints()
    if type(pt) == "table" and pt[1] then
        F:SetPoint(pt[1], UIParent, pt[2] or pt[1], pt[3] or 0, pt[4] or 0)
    else
        F:SetPoint("RIGHT", UIParent, "RIGHT", -40, 20)
    end
end

local function DropItem()
    if GetCursorInfo and GetCursorInfo() == "merchant" then
        local special, high = MerchantFrame.extendedCost, MerchantFrame.highPrice
        if special or high then
            if special then MerchantFrame_ConfirmExtendedItemCost(special) else MerchantFrame_ConfirmHighCostItem(high) end
            ClearCursor()
            return
        end
    elseif not (CursorHasItem and CursorHasItem()) then
        return
    end
    for _, bag in ipairs(BagList()) do
        local free, family = Call(C_Container.GetContainerNumFreeSlots, bag)
        if bag ~= KEYS and (free or 0) > 0 and (family or 0) == 0 then
            for slot = 1, (Call(C_Container.GetContainerNumSlots, bag) or 0) do
                if not Call(C_Container.GetContainerItemInfo, bag, slot) then
                    Call(C_Container.PickupContainerItem, bag, slot)
                    return
                end
            end
        end
    end
end

local function Header(F, name, texture, moved, search)
    local head = CreateFrame("Frame", nil, F)
    head:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -14)
    head:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PAD, -14)
    head:SetHeight(48)
    head:EnableMouse(true)
    if Pad then Pad.Pass(head) end
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() F:StartMoving() end)
    head:SetScript("OnDragStop", function()
        F:StopMovingOrSizing()
        moved({ "BOTTOMLEFT", "BOTTOMLEFT", F:GetLeft(), F:GetBottom() })
    end)
    local orb = head:CreateTexture(nil, "ARTWORK")
    orb:SetSize(46, 46)
    orb:SetPoint("LEFT", head, "LEFT", 8, -3)
    C.ApplyTexture(orb, "skin/06_circular_medallion")
    local icon = head:CreateTexture(nil, "OVERLAY")
    icon:SetSize(33, 33)
    icon:SetPoint("CENTER", orb, "CENTER")
    icon:SetTexture(texture)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = head:CreateMaskTexture()
    mask:SetTexture(PATH .. "Masks\\circle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    local title = Text(head, 18, "title")
    title:SetPoint("BOTTOMLEFT", orb, "RIGHT", 12, 0)
    title:SetText(name)
    F.head, F.icon, F.title = head, icon, title
    F.free = Text(head, 12, "sub")
    F.free:SetPoint("TOPLEFT", orb, "RIGHT", 12, -3)
    local close = ArtButton(head, "close_button_x", 26, 26)
    close:SetPoint("RIGHT", head, "RIGHT", 2, 0)
    close:SetScript("OnClick", function() F:Hide() end)

    local box = CreateFrame("Frame", nil, head)
    local art = ((ns.GetConfig("OptionsArt") or {}).input_editbox or {}).base
    box:SetSize(36 * (art and art.w / art.h or 5.6), 36)
    local skin = box:CreateTexture(nil, "ARTWORK")
    skin:SetTexture(C.SkinFile("options\\input_editbox_base.tga"))
    if art then skin:SetTexCoord(art.l, art.r, art.t, art.b) end
    skin:SetAllPoints(box)
    box:SetPoint("RIGHT", close, "LEFT", -12, 0)
    local edit = CreateFrame("EditBox", nil, box)
    edit:SetPoint("TOPLEFT", box, "TOPLEFT", 16, 0)
    edit:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -14, 0)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(40)
    C.StyleText(edit, 13)
    C.Paint(edit, "text")
    local hint = Text(edit, 13, "muted")
    hint:SetPoint("LEFT", edit, "LEFT", 2, 0)
    hint:SetText("Search")
    local function Hint() hint:SetShown(edit:GetText() == "" and not edit:HasFocus()) end
    edit:SetScript("OnTextChanged", function()
        local t = strtrim(edit:GetText() or ""):lower()
        Hint()
        search(t ~= "" and t or nil)
    end)
    edit:SetScript("OnEditFocusGained", Hint)
    edit:SetScript("OnEditFocusLost", Hint)
    edit:SetScript("OnEnterPressed", function() edit:ClearFocus() end)
    edit:SetScript("OnEscapePressed", function() edit:SetText(""); edit:ClearFocus() end)
    F.edit, F.box, F.close = edit, box, close
end

local function BuildHeader()
    Header(F, "Bags", "Interface\\Icons\\INV_Misc_Bag_08", function(pt) M.db.profile.point = pt end, function(query)
        M.query = query
        if IsGrid() then M.seek = true else offset = 0 end
        Refresh(true)
    end)
end

local function BuildTabs()
    F.nav = CreateFrame("Frame", nil, F)
    F.nav:SetSize(W - 2 * PAD - 8, TAB)
    F.nav:SetPoint("TOPLEFT", F, "TOPLEFT", PAD + 4, -77)
    F.tabs = {}
    for i, t in ipairs(TABS) do
        local b = CreateFrame("Button", nil, F.nav)
        b:SetSize(TAB, TAB)
        local box = CreateFrame("Frame", nil, b)
        box:SetAllPoints(b)
        box:SetFrameLevel(b:GetFrameLevel())
        local back = box:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints(box)
        back:SetColorTexture(0, 0, 0, 0.5)
        for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
            local l = box:CreateTexture(nil, "BORDER")
            l:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
            l:SetPoint(e[1])
            l:SetPoint(e[2])
            l:SetSize(1, 1)
        end
        local name = Text(box, 13, "title")
        name:SetPoint("BOTTOMLEFT", b, "LEFT", TAB + 8, 1)
        name:SetText(t.label)
        b.sub = Text(box, 12, "sub")
        b.sub:SetPoint("TOPLEFT", b, "LEFT", TAB + 8, -2)
        b.box = box
        local edge, icon, frame, side = Slot(b, TAB, "ARTWORK")
        edge:SetPoint("CENTER", b, "LEFT", TAB / 2, 0)
        EdgeColor(edge)
        icon:SetSize(side, side)
        icon:SetTexture(t.icon)
        C.InnerShadow(b, frame, FRAME, "ARTWORK", 3)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetSize(side, side)
        hl:SetPoint("CENTER", edge, "CENTER")
        hl:SetColorTexture(0.85, 0.90, 1, 0.16)
        b.badge = Text(b, 12, "text", "RIGHT")
        b.badge:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -5, 5)
        b.icon, b.key, b.label = icon, t.key, t.label
        b:SetScript("OnClick", function()
            M.tab = t.key
            offset = 0
            PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
            Refresh(true)
        end)
        b:SetScript("OnEnter", TabTip)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        F.tabs[i] = b
    end
end

local function BuildList()
    local panel = Inset(F, 16)
    panel:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -LIST_TOP)
    panel:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -PAD, FOOT)
    panel:EnableMouse(true)
    if Pad then Pad.Pass(panel) end
    panel:SetScript("OnMouseUp", DropItem)
    panel:SetScript("OnReceiveDrag", DropItem)
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", Scroll)
    F.panel = panel
    local list = CreateFrame("Frame", nil, panel)
    list:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6)
    list:SetSize(LIST_W, ROWS * ROW_H)
    F.list = list
    local scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -15, 6)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(GRID_W + 11, 10)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnVerticalScroll", function(_, v)
        if math.abs(v - offset) < 0.5 then return end
        offset = v
        Track(F.panel:GetHeight() - 12, content:GetHeight())
    end)
    F.scroll, F.child = scroll, content
    F.content = CreateFrame("Frame", nil, content)
    F.content:SetPoint("TOPLEFT", content, "TOPLEFT", 6, 0)
    F.content:SetSize(GRID_W, 10)
    F.cells, F.titles = {}, {}

    local bar = CreateFrame("Frame", nil, panel)
    bar:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -5)
    bar:SetSize(LIST_W, HEADS)
    F.headBar = bar
    F.heads = {}
    for _, h in ipairs({
        { "name", "Item", COL.name, COL.star - 40, "LEFT" },
        { "level", "Level", COL.level - 60, COL.level, "RIGHT" },
        { "value", "Value", COL.level + 6, COL.value, "RIGHT" },
    }) do
        local b = CreateFrame("Button", nil, bar)
        b:SetPoint("TOPLEFT", bar, "TOPLEFT", h[3], 0)
        b:SetSize(h[4] - h[3], HEADS)
        b.text = Text(b, 12, "sub", h[5])
        b.text:SetPoint(h[5], b, h[5], 0, 0)
        b.text:SetText(h[2])
        b.arrow = b:CreateTexture(nil, "ARTWORK")
        b.arrow:SetTexture(C.SkinFile("fx\\gem"))
        b.arrow:SetSize(8, 5)
        b.arrow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
        if h[5] == "LEFT" then
            b.arrow:SetPoint("LEFT", b.text, "RIGHT", 5, 0)
        else
            b.arrow:SetPoint("RIGHT", b.text, "LEFT", -5, 0)
        end
        b:SetScript("OnClick", function()
            local p = M.db.profile
            if p.sort ~= h[1] then
                p.sort, p.reverse = h[1], false
            elseif not p.reverse then
                p.reverse = true
            else
                p.sort, p.reverse = "group", false
            end
            offset = 0
            Refresh(true)
        end)
        F.heads[h[1]] = b
    end
    local rule = bar:CreateTexture(nil, "ARTWORK")
    C.PaintLine(rule, 0.8)
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 4, 0)
    rule:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -4, 0)

    F.rows = {}
    for i = 1, ROWS do
        F.rows[i] = MakeRow(list, i)
        F.rows[i].head:SetScript("OnReceiveDrag", DropItem)
    end
    F.empty = Text(panel, 13, "muted", "CENTER")
    F.empty:SetPoint("CENTER", panel, "CENTER")

    local track = CreateFrame("Frame", nil, panel)
    track:SetWidth(6)
    track:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -8, -8)
    track:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)
    track.h = LIST_H - 16
    local tb = track:CreateTexture(nil, "BACKGROUND")
    tb:SetAllPoints(track)
    tb:SetColorTexture(0, 0, 0, 0.4)
    local thumb = CreateFrame("Button", nil, track)
    thumb:SetSize(6, 40)
    thumb:SetHitRectInsets(-5, -5, 0, 0)
    local tt = thumb:CreateTexture(nil, "ARTWORK")
    tt:SetAllPoints(thumb)
    C.PaintLine(tt)
    local function CursorY(self)
        local _, y = GetCursorPosition()
        return y / self:GetEffectiveScale()
    end
    local function Drag(self)
        local new = math.floor(self.o0 + (self.y0 - CursorY(self)) / math.max(1, self.travel) * self.max + 0.5)
        if new ~= offset then offset = new; Layout() end
    end
    local function Stop(self) self:SetScript("OnUpdate", nil) end
    thumb:SetScript("OnMouseDown", function(self)
        self.y0, self.o0 = CursorY(self), offset
        self:SetScript("OnUpdate", Drag)
    end)
    thumb:SetScript("OnMouseUp", Stop)
    thumb:SetScript("OnHide", Stop)
    if Pad then Pad.Ignore(thumb) end
    F.track, F.thumb = track, thumb
end

local function BagEnter(b)
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    if b.size > 0 then
        Call(GameTooltip.SetInventoryItem, GameTooltip, "player", b.inv)
        GameTooltip:AddLine(b.free .. " of " .. b.size .. " slots free", 1, 1, 1)
        Each(function(row)
            local inside = false
            for _, w in ipairs(row.item.where) do inside = inside or w[1] == b.bag end
            row:SetAlpha(inside and 1 or 0.25)
        end)
    else
        GameTooltip:AddLine("Empty bag slot", 1, 1, 1)
        GameTooltip:AddLine("Drop a bag here to equip it.", 1, 0.82, 0)
    end
    GameTooltip:Show()
end

local function BagDrop(b)
    if CursorHasItem and CursorHasItem() then Call(PutItemInBag, b.inv) end
end

local function BuildBagBar()
    F.bags = {}
    for bag = 1, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        local inv = Call(C_Container.ContainerIDToInventoryID, bag)
        if inv then
            local b = CreateFrame("Button", nil, F.strip)
            b:SetSize(BAG, BAG)
            b:SetPoint("LEFT", F.strip, "LEFT", 9 + #F.bags * (BAG + 4), 0)
            b.bag, b.inv, b.size, b.free = bag, inv, 0, 0
            b.edge, b.icon = Slot(b, BAG, "ARTWORK")
            b.edge:SetPoint("CENTER")
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints(b.icon)
            hl:SetColorTexture(0.85, 0.90, 1, 0.16)
            b:RegisterForDrag("LeftButton")
            b:SetScript("OnEnter", BagEnter)
            b:SetScript("OnLeave", function() GameTooltip:Hide(); Layout() end)
            b:SetScript("OnClick", BagDrop)
            b:SetScript("OnReceiveDrag", BagDrop)
            b:SetScript("OnDragStart", function() Call(PickupBagFromSlot, b.inv) end)
            F.bags[#F.bags + 1] = b
        end
    end
end

local VIEWS = {
    { view = "one", label = "All together", tip = "All your bags in one grid, without groups.", marks = {
        { 0, 0, 4, 4 }, { 5, 0, 4, 4 }, { 10, 0, 4, 4 }, { 0, 5, 4, 4 }, { 5, 5, 4, 4 }, { 10, 5, 4, 4 }, { 0, 10, 4, 4 }, { 5, 10, 4, 4 }, { 10, 10, 4, 4 } } },
    { view = "grid", label = "By type", tip = "Every group at once.", marks = { { 0, 0, 6, 6 }, { 8, 0, 6, 6 }, { 0, 8, 6, 6 }, { 8, 8, 6, 6 } } },
    { view = "list", label = "List view", tip = "Names, levels and prices.", marks = { { 0, 1, 14, 2 }, { 0, 6, 14, 2 }, { 0, 11, 14, 2 } } },
}

local function BuildViews()
    F.views = {}
    for i, v in ipairs(VIEWS) do
        local b = CreateFrame("Button", nil, F.head)
        b:SetSize(28, 28)
        b:SetPoint("RIGHT", F.box, "LEFT", -6 - (#VIEWS - i) * 30, 0)
        local edge = Slot(b, 28, "ARTWORK")
        edge:SetPoint("CENTER")
        EdgeColor(edge)
        b.view, b.marks = v.view, {}
        for k, m in ipairs(v.marks) do
            local t = b:CreateTexture(nil, "OVERLAY")
            t:SetTexture(WHITE)
            t:SetSize(m[3], m[4])
            t:SetPoint("TOPLEFT", b, "CENTER", m[1] - 7, 7 - m[2])
            b.marks[k] = t
        end
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetSize(20, 20)
        hl:SetPoint("CENTER")
        hl:SetColorTexture(0.85, 0.90, 1, 0.16)
        b:SetScript("OnClick", function()
            if v.view == M.db.profile.view then return end
            M.db.profile.view = v.view
            if M.OnView then M.OnView() end
            M.gridH = nil
            offset = 0
            PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
            Refresh(true)
        end)
        b:SetScript("OnEnter", function()
            GameTooltip:SetOwner(b, "ANCHOR_TOP")
            GameTooltip:AddLine(v.label, 1, 1, 1)
            GameTooltip:AddLine(v.tip, 1, 0.82, 0)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        F.views[i] = b
    end
end

local function BuildFooter()
    F.strip = Strip(F)
    BuildBagBar()
    BuildViews()
    local act = Medal(F, F.strip, "clean")
    act.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    act:SetScript("OnClick", function(b)
        if b.sell then return SellJunk() end
        if InCombatLockdown() then
            if UIErrorsFrame then UIErrorsFrame:AddMessage("Can't sort your bags in combat.", RED[1], RED[2], RED[3]) end
            return
        end
        PlaySound(SOUNDKIT and SOUNDKIT.UI_BAG_SORTING_01 or 856)
        sortUntil = GetTime() + SORTING
        Call(CanSort)
    end)
    act:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        if b.sell then
            local junk, total = JunkList()
            GameTooltip:AddLine("Sell junk", 1, 1, 1)
            GameTooltip:AddLine(#junk .. (#junk == 1 and " stack, worth " or " stacks, worth ") .. Money(total, 3), 1, 0.82, 0)
        else
            GameTooltip:AddLine("Clean up", 1, 1, 1)
            GameTooltip:AddLine("Stacks up and sorts what's in your bags.", 1, 0.82, 0)
        end
        GameTooltip:Show()
    end)
    act:SetScript("OnLeave", function() GameTooltip:Hide() end)
    F.action = act
    F.money = Text(F.strip, 14, "text", "RIGHT")
    F.money:SetPoint("RIGHT", F.strip, "RIGHT", -12, 0)
end

local function Window(name, w, h, free, bare)
    local F = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    F:Hide()
    F:SetSize(w, h)
    F:SetFrameStrata("HIGH")
    F:SetToplevel(not free)
    F:SetFrameLevel(10)
    F:SetClampedToScreen(true)
    F:SetMovable(true)
    F:EnableMouse(not bare)
    if not bare then
        F:SetBackdrop({
            bgFile = SkinFile("window_bg"), edgeFile = SkinFile("window_border"),
            tile = true, tileSize = 192, edgeSize = 30,
            insets = { left = 7, right = 7, top = 7, bottom = 7 },
        })
        local shadow = CreateFrame("Frame", nil, F, "BackdropTemplate")
        shadow:SetPoint("TOPLEFT", F, "TOPLEFT", -20, 18)
        shadow:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", 20, -24)
        shadow:SetBackdrop({ edgeFile = C.WINDOW_SHADOW, edgeSize = 36 })
        shadow:SetFrameLevel(F:GetFrameLevel() - 1)
    end
    if not free then ns.EscClose(F) end
    if Pad then Pad.Window(F) end
    windows[#windows + 1] = F
    return F
end

local function Build()
    F = Window("GonkastUIBagFrame", W, LIST_TOP + LIST_H + FOOT)
    BuildHeader()
    BuildTabs()
    BuildList()
    BuildFooter()
    F:SetScript("OnShow", function()
        ApplyScale()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_BACKPACK_OPEN or 862)
        Refresh()
    end)
    F:SetScript("OnHide", function()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_BACKPACK_CLOSE or 863)
        F.edit:ClearFocus()
        wipe(fresh)
        M.gridH = nil
        M.CloseBlizzard()
    end)
    Place()
end

local WARM_WAIT, WARM_STEP = 3, 4
local blizzard = {}

local function BlizzardOpen()
    for _, f in ipairs(blizzard) do if f:IsShown() then return true end end
    return false
end

M.CloseBlizzard = function()
    for _, f in ipairs(blizzard) do if f:IsShown() then f:Hide() end end
end

local syncing
local function Sync()
    if syncing then return end
    syncing = true
    C_Timer.After(0, function()
        syncing = nil
        if F then F:SetShown(BlizzardOpen()) end
    end)
end

local function TakeOver()
    local hidden = CreateFrame("Frame", nil, UIParent)
    hidden:Hide()
    if _G.ContainerFrameCombinedBags then blizzard[1] = _G.ContainerFrameCombinedBags end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then blizzard[#blizzard + 1] = f end
    end
    for _, f in ipairs(blizzard) do f:SetParent(hidden) end
    for _, n in ipairs({ "ToggleAllBags", "OpenAllBags", "CloseAllBags", "ToggleBackpack", "OpenBackpack",
                         "CloseBackpack", "ToggleBag", "OpenBag", "CloseBag" }) do
        if type(_G[n]) == "function" then hooksecurefunc(n, Sync) end
    end
end

local warming
local ready = {}
local function Unready()
    local todo, spot = {}, 0
    for _, bag in ipairs(BagList()) do
        local n = Call(C_Container.GetContainerNumSlots, bag) or 0
        if not ready[bag] then
            ready[bag] = true
            for slot = 1, n do todo[#todo + 1] = { bag, slot, spot + slot } end
        end
        spot = spot + n
    end
    return todo
end

local function Warm()
    if warming or not F then return end
    warming = true
    local todo, at
    local function Go()
        if InCombatLockdown() or F:IsShown() then
            for i = at and at + 1 or 1, todo and #todo or 0 do ready[todo[i][1]] = nil end
            warming = nil
            return
        end
        if not todo then todo, at = Unready(), 0 end
        local left, last = WARM_STEP, math.min(#todo, at + 30)
        while left > 0 and at < last do
            at = at + 1
            local ci = Call(C_Container.GetContainerItemInfo, todo[at][1], todo[at][2])
            if ci and ci.itemID then
                if ci.hyperlink and not known[ci.hyperlink] then
                    ReadItem(todo[at][1], todo[at][2], ci)
                    left = left - 1
                end
                if not (ci.hyperlink and known[ci.hyperlink]) then ready[todo[at][1]] = nil end
                if IsGrid() and #F.cells < todo[at][3] then
                    local cell = MakeCell(F.content)
                    cell:Hide()
                    F.cells[#F.cells + 1] = cell
                    left = left - 1
                end
            end
        end
        if at < #todo then C_Timer.After(0.03, Go) else warming = nil end
    end
    C_Timer.After(WARM_WAIT, Go)
end

M.Toggle = function()
    if F then F:SetShown(not F:IsShown()) end
end

M.ResetPosition = function(self)
    self.db.profile.point = false
    if F then Place() end
    for _, win in ipairs(windows) do if win.Reset then win.Reset() end end
end

M.SetScale = function(self, v)
    self.db.profile.scale = v
    if F then ApplyScale() end
end

local function Beside(win, pt)
    win:ClearAllPoints()
    if type(pt) == "table" and pt[1] then
        win:SetPoint(pt[1], UIParent, pt[2] or pt[1], pt[3] or 0, pt[4] or 0)
    elseif (F:GetLeft() or 0) >= win:GetWidth() + 24 then
        win:SetPoint("BOTTOMRIGHT", F, "BOTTOMLEFT", -16, 0)
    elseif UIParent:GetWidth() * UIParent:GetEffectiveScale() / F:GetEffectiveScale() - (F:GetRight() or 0) < win:GetWidth() + 24 then
        win:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 16, F:GetBottom() or 0)
    else
        win:SetPoint("BOTTOMLEFT", F, "BOTTOMRIGHT", 16, 0)
    end
end

local attic
local function Banish(frame)
    if not attic then
        attic = CreateFrame("Frame", nil, UIParent)
        attic:SetSize(1, 1)
        attic:SetPoint("TOPLEFT", UIParent, "TOPLEFT")
        attic:SetAlpha(0)
        attic:SetScale(0.01)
    end
    frame:SetParent(attic)
end

local function Scroller(win, panel, step)
    local scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -15, 6)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(GRID_W + 11, 10)
    scroll:SetScrollChild(child)
    local track = CreateFrame("Frame", nil, panel)
    track:SetWidth(6)
    track:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -8, -8)
    track:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)
    local back = track:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(track)
    back:SetColorTexture(0, 0, 0, 0.4)
    local thumb = CreateFrame("Button", nil, track)
    thumb:SetSize(6, 40)
    thumb:SetHitRectInsets(-5, -5, 0, 0)
    local tex = thumb:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(thumb)
    C.PaintLine(tex)
    if Pad then Pad.Ignore(thumb) end
    local at, travel, max = 0, 1, 0
    local function To(v)
        at = math.max(0, math.min(max, v))
        thumb:SetPoint("TOP", track, "TOP", 0, max > 0 and -travel * at / max or 0)
        scroll:SetVerticalScroll(at)
    end
    local function Cursor()
        local _, y = GetCursorPosition()
        return y / thumb:GetEffectiveScale()
    end
    local y0, at0
    local function Stop() thumb:SetScript("OnUpdate", nil) end
    thumb:SetScript("OnMouseDown", function()
        y0, at0 = Cursor(), at
        thumb:SetScript("OnUpdate", function() To(at0 + (y0 - Cursor()) / math.max(1, travel) * max) end)
    end)
    thumb:SetScript("OnMouseUp", Stop)
    thumb:SetScript("OnHide", Stop)
    scroll:SetScript("OnVerticalScroll", function(_, v) if math.abs(v - at) >= 0.5 then To(v) end end)
    win.Wheel = function(delta) To(at - delta * step) end
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(_, delta) win.Wheel(delta) end)
    win.scroll, win.child, win.track, win.thumb = scroll, child, track, thumb
    win.Fit = function(shown, total, seek)
        child:SetHeight(math.max(shown, total))
        max = math.max(0, total - shown)
        local h = shown - 4
        local t = math.max(30, h * shown / math.max(shown, total))
        travel = h - t
        thumb:SetHeight(t)
        track:SetShown(max > 0)
        if seek and (seek < at or seek + TITLE + CELL > at + shown) then at = seek - 4 end
        To(at)
    end
    win.Top = function() at = 0 end
end

M.kit = {
    W = W, PAD = PAD, FOOT = FOOT, STRIP = STRIP, STRIP_Y = STRIP_Y, MEDAL = MEDAL, BAG = BAG, GRID_W = GRID_W, GOLD = GOLD, RED = RED, QUALITY = QUALITY,
    Call = Call, ItemInfo = ItemInfo, ItemInstant = ItemInstant, Text = Text, Width = Width, Money = Money, CoinFile = CoinFile,
    EdgeColor = EdgeColor, IsFavorite = IsFavorite, TipBeside = TipBeside, ArtButton = ArtButton, Inset = Inset, Strip = Strip, Medal = Medal,
    Window = Window, Header = Header, Beside = Beside, Banish = Banish, Scroller = Scroller, ApplyScale = ApplyScale,
    Collect = Collect, Blocks = Blocks, Flow = Flow, FillCell = FillCell, Lock = Lock, Cooldown = Cooldown,
    BagList = BagList, KEYS = KEYS, SLOTS = SLOTS, LinkLevel = LinkLevel,
    Refresh = function() if F and F:IsShown() then Refresh(true) end end,
}

M.OnEnable = function()
    if F or not (C_Container and C_Container.GetContainerItemInfo) then return end
    Build()
    Stock()
    TakeOver()
    C.OnRestyle(function()
        for _, cell in ipairs(F.cells) do cell.painted = nil end
        Queue()
    end)
    C.OnRescale(ApplyScale)
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "BAG_UPDATE", "BAG_UPDATE_DELAYED", "BAG_NEW_ITEMS_UPDATED", "GET_ITEM_INFO_RECEIVED",
                         "PLAYER_MONEY", "MERCHANT_SHOW", "MERCHANT_CLOSED", "ITEM_LOCK_CHANGED",
                         "BAG_UPDATE_COOLDOWN", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED",
                         "PLAYER_EQUIPMENT_CHANGED", "BAG_CONTAINER_UPDATE", "PLAYER_LEVEL_UP",
                         "SKILL_LINES_CHANGED", "SPELLS_CHANGED", "NEW_RECIPE_LEARNED",
                         "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    local RELEARN = { PLAYER_LEVEL_UP = true, SKILL_LINES_CHANGED = true, SPELLS_CHANGED = true, NEW_RECIPE_LEARNED = true }
    local STOCK = { PLAYER_ENTERING_WORLD = true, PLAYER_REGEN_ENABLED = true, BAG_CONTAINER_UPDATE = true, BAG_UPDATE_DELAYED = true }
    ev:SetScript("OnEvent", function(_, event, bag)
        if event == "BAG_UPDATE" and bag then ready[bag] = nil end
        if STOCK[event] then Stock() end
        if RELEARN[event] then wipe(redCache) wipe(known) end
        if RELEARN[event] or event == "BAG_CONTAINER_UPDATE" then wipe(ready) end
        if event == "PLAYER_LEVEL_UP" then C_Timer.After(1, function() wipe(redCache); Queue() end) end
        if not F:IsShown() then
            if STOCK[event] or RELEARN[event] then Warm() end
            return
        end
        if event == "ITEM_LOCK_CHANGED" then
            Soon(Lock)
        elseif event == "BAG_UPDATE_COOLDOWN" then
            Soon(Cooldown)
        elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
            C_Timer.After(0, ApplyScale)
        else
            Queue()
        end
    end)
end
