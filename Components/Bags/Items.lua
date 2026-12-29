local _, ns = ...

local M = ns:NewModule("Bags")
M.label = "Bags"
M.standDowns = { "Sorted", "W2UI_Bags" }
M.defaults = { profile = {
    scale = 1,
    point = false,
    view = "grid",
    sort = "group",
    reverse = false,
    collapsed = {},
    folded = {},
    order = false,
    favorites = {},
}, char = { arrived = {}, last = 0 } }

local C = ns.Canvas

local B = { offset = 0, view = {}, blocks = {} }
M.parts = B
local view, blocks = B.view, B.blocks

local ICONS = ns.Icons

local QUALITY = C.QUALITY

local GROUPS = {
    { key = "new", label = "New", icon = ICONS.new },
    { key = "fav", label = "Favorites", icon = ICONS.favorites },
    { key = "quest", label = "Quest", icon = ICONS.questitems },
    { key = "equip", label = "Equipment", icon = ICONS.equipment },
    { key = "use", label = "Consumables", icon = ICONS.consumables },
    { key = "trade", label = "Professions", icon = ICONS.trade },
    { key = "misc", label = "Other", icon = ICONS.misc },
    { key = "junk", label = "Junk", icon = ICONS.junk },
}
local CLASS_GROUP = {
    [0] = "use", [2] = "equip", [3] = "trade", [4] = "equip", [5] = "trade", [6] = "equip",
    [7] = "trade", [8] = "use", [9] = "trade", [11] = "equip", [12] = "quest", [16] = "use", [19] = "trade",
}
local GROUP_ORDER = {}
for i, g in ipairs(GROUPS) do GROUP_ORDER[g.key] = i end
local GRID_ORDER = { "fav", "new", "quest", "equip", "use", "trade", "misc", "junk" }

local PARTS = {
    equip = { "Armor", "Weapons", "Jewelry", "Ammo" },
    use = { "Food & drink", "Potions", "Scrolls & more" },
    trade = { "Materials", "Gems", "Recipes", "Tools" },
}
local EQUIP_PART = { INVTYPE_NECK = 3, INVTYPE_FINGER = 3, INVTYPE_TRINKET = 3, INVTYPE_SHIELD = 2, INVTYPE_HOLDABLE = 2, INVTYPE_RELIC = 2 }
local USE_PART = { [1] = 2, [2] = 2, [3] = 2, [5] = 1 }
local TRADE_PART = { [3] = 2, [9] = 3, [19] = 4 }
local BIND = { [2] = "BoE", [9] = "WuE" }

local function PartOf(it, sub)
    if it.group == "equip" then return EQUIP_PART[it.equip or ""] or it.class == 2 and 2 or it.class == 4 and 1 or 4 end
    if it.group == "use" then return it.class == 0 and USE_PART[sub or -1] or 3 end
    if it.group == "trade" then return TRADE_PART[it.class or -1] or 1 end
    return 1
end

local TABS = { { key = "all", label = "All items", icon = ICONS.bags }, GROUPS[2], GROUPS[1] }
for i = 3, #GROUPS do TABS[#TABS + 1] = GROUPS[i] end

local items = {}
local fresh = {}
local lacking = false
local KEYS = (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or KEYRING_CONTAINER

local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok then return a, b, c, d, e end
end

local function ItemInfo(link) return ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(link) end
local function ItemInstant(id) return ((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant)(id) end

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
        if v == nil then lacking = true end
    end
    return v == true
end

local looks = {}
local function ReadLook(link)
    local T = C_TransmogCollection
    local look, source = Call(T.GetItemInfo, link)
    if not source or Call(T.PlayerHasTransmogItemModifiedAppearance, source) then return false end
    local ready, can = Call(T.PlayerCanCollectSource, source)
    if ready == false then return nil end
    if not can then return false end
    for _, id in ipairs(look and Call(T.GetAllAppearanceSources, look) or {}) do
        if Call(T.PlayerHasTransmogItemModifiedAppearance, id) then return false end
    end
    return true
end

local function NewLook(it)
    if ns.IsForever or not (C_TransmogCollection and it.link and it.known) or it.class ~= 2 and it.class ~= 4 then return false end
    local v = looks[it.link]
    if v == nil then
        v = ReadLook(it.link)
        looks[it.link] = v
        if v == nil then lacking = true end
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
        if not w.level then lacking = true end
        worn[slot] = w
    end
    return w.level, w.link
end

local function HasRanged()
    local fn = C_PaperDollInfo and C_PaperDollInfo.IsRangedSlotShown
    if fn then return Call(fn) and true or false end
    return _G.CharacterRangedSlot ~= nil
end

local function ArmorType(id)
    local _, _, _, _, _, _, class, sub = pcall(ItemInstant, id)
    return class == 4 and API.IsSafeNumber(sub) and sub >= 1 and sub <= 4 and sub or nil
end

local function Lighter(it, slot)
    if it.class ~= 4 or slot == 15 then return false end
    local link = select(2, WornLevel(slot))
    local mine, new = link and ArmorType(link), ArmorType(it.id)
    return mine ~= nil and new ~= nil and new < mine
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
        if level and it.level > level and not Lighter(it, slot) then return true end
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

local function Judge(it, ci)
    it.fav = IsFavorite(it.id)
    it.red = CannotUse(it)
    it.up = IsUpgrade(it)
    it.look = NewLook(it)
    it.loose = it.bind and not ci.isBound and it.bind or nil
    return it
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
        return Judge(it, ci)
    end
    local ok, name, _, quality, level, _, kind, sub, stack, _, _, price, _, _, bind = pcall(ItemInfo, link or ci.itemID)
    if ok and name then
        it.name, it.kind, it.sub = name, kind, sub
        it.quality = ci.quality or quality or 1
        it.level, it.price, it.maxStack, it.known, it.bind = level, price, stack, true, BIND[bind or -1]
    end
    local okI, _, kindI, subI, equip, _, classID, subID = pcall(ItemInstant, ci.itemID)
    if okI then it.class, it.kind, it.sub, it.equip = classID, it.kind or kindI, it.sub or subI, equip end
    it.name = it.name or ci.itemName or (link and link:match("%[(.-)%]")) or ("Item " .. ci.itemID)
    it.group = it.quality == 0 and "junk" or CLASS_GROUP[it.class or -1] or "misc"
    it.part = PartOf(it, okI and subID)
    if it.class ~= 2 and it.class ~= 4 then it.bind = nil end
    if it.class == 2 or it.class == 4 then
        it.level = link and LinkLevel(link) or it.level
    else
        it.level = nil
    end
    it.spot = SLOTS[it.equip or ""] and _G[it.equip] or nil
    it.search = (it.name .. " " .. (it.kind or "") .. " " .. (it.sub or "") .. " " .. (it.spot or "")):lower()
    if not it.known then lacking = true end
    if link and it.known then
        known[link] = { name = it.name, kind = it.kind, sub = it.sub, quality = it.quality, level = it.level, price = it.price,
            maxStack = it.maxStack, known = true, class = it.class, equip = it.equip, group = it.group, part = it.part, bind = it.bind,
            spot = it.spot, search = it.search }
    end
    if ci.hasNoValue then it.price = 0 end
    return Judge(it, ci)
end

local raw, stale, rev, turn = {}, {}, 0, 0
local LAST_BAG = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
local SAME = { "itemID", "hyperlink", "stackCount", "isLocked", "quality", "hasNoValue", "iconFileID", "isBound" }

local function Twin(a, b)
    if not (a and b) then return a == b end
    for _, k in ipairs(SAME) do if a[k] ~= b[k] then return false end end
    return true
end

local function Raw(bag)
    local size, old = Call(C_Container.GetContainerNumSlots, bag) or 0, raw[bag]
    if old and old.size == size and bag ~= KEYS and not stale[bag] then return old end
    local r, moved = { size = size, new = old and old.new }, not old or old.size ~= size
    for slot = 1, size do
        local ci = Call(C_Container.GetContainerItemInfo, bag, slot)
        r[slot] = ci and ci.itemID and ci or false
        moved = moved or not Twin(old[slot], r[slot])
    end
    if bag == KEYS or bag >= 0 and bag <= LAST_BAG then
        raw[bag], stale[bag] = r, nil
        if moved then rev = rev + 1 end
    end
    return r
end

local function Marks(bag, r)
    if r.marked == turn then return end
    local was, moved = r.new, false
    r.marked, r.new = turn, {}
    for slot = 1, r.size do
        if r[slot] then
            local new = C_NewItems and Call(C_NewItems.IsNewItem, bag, slot) and true or false
            r.new[slot] = new
            moved = moved or not was or was[slot] ~= new
        end
    end
    if moved and raw[bag] == r then rev = rev + 1 end
end

local function Peek(bag, slot)
    local r = raw[bag]
    if not r or stale[bag] then r = Raw(bag) end
    return r[slot] or nil
end

local function Now(bag, slot)
    if raw[bag] then return Peek(bag, slot) end
    return Call(C_Container.GetContainerItemInfo, bag, slot)
end

local function Stale(bag)
    if bag then stale[bag] = true return end
    for id in pairs(raw) do stale[id] = true end
end

local function News() turn = turn + 1 end

local function Seen(bag, slot)
    local r = raw[bag]
    if r and r.new then r.new[slot] = false end
end

local function Collect(bags, items, last)
    local got = {}
    for i, bag in ipairs(bags) do
        got[i] = Raw(bag)
        Marks(bag, got[i])
    end
    if last == rev then return end
    wipe(items)
    wipe(worn)
    local byLink, held = {}, CursorHasItem and CursorHasItem()
    for i, bag in ipairs(bags) do
        local r = got[i]
        for slot = 1, r.size do
            local ci = r[slot]
            if ci then
                local new = r.new[slot]
                local it = ci.hyperlink and byLink[ci.hyperlink]
                if it then
                    local count, locked = ci.stackCount or 1, ci.isLocked and true or false
                    it.count = it.count + count
                    it.where[#it.where + 1] = { bag, slot }
                    local better = count < it.least
                    if not held and locked ~= it.locked then better = it.locked end
                    if better then it.bag, it.slot, it.least, it.locked = bag, slot, count, locked end
                else
                    it = ReadItem(bag, slot, ci)
                    items[#items + 1] = it
                    if it.link and (it.maxStack or 1) > 1 then byLink[it.link] = it end
                end
                it.new = it.new or new
            end
        end
    end
    return rev
end

local had, tally, settled = {}, {}, false
local function Tally(bag)
    local t, r = {}, Raw(bag)
    for slot = 1, r.size do
        local ci = r[slot]
        if ci then t[ci.itemID] = (t[ci.itemID] or 0) + (ci.stackCount or 1) end
    end
    tally[bag] = t
    return t
end

local function Arrivals()
    local c = M.db.char
    if not c then return end
    local now, bags, due = {}, BagList(), false
    for _, bag in ipairs(bags) do due = due or not tally[bag] end
    if not due then return end
    for _, bag in ipairs(bags) do
        for id, n in pairs(tally[bag] or Tally(bag)) do now[id] = (now[id] or 0) + n end
    end
    if settled then
        local stamp = c.last + 1
        for id, n in pairs(now) do
            if n > (had[id] or 0) then c.arrived[id], c.last = stamp, stamp end
        end
        if c.last == stamp then rev = rev + 1 end
        for id in pairs(c.arrived) do
            if not now[id] then c.arrived[id] = nil end
        end
    end
    had = now
end

local settling = 0
local function Settle()
    settled, settling = false, settling + 1
    wipe(tally)
    local turn = settling
    C_Timer.After(3, function()
        if turn ~= settling then return end
        wipe(tally)
        Arrivals()
        settled = true
    end)
end

local last
local function Scan(soft)
    if not soft then lacking = false end
    local now = Collect(BagList(), items, soft and last or nil)
    if not now then return false end
    last = now
    local arrived = M.db.char and M.db.char.arrived or {}
    for _, it in ipairs(items) do
        local key = it.link or it.id
        if it.new then fresh[key] = true end
        it.fresh = fresh[key] == true
        it.arrived = arrived[it.id]
    end
    return true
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

local place = {}
local function Places()
    wipe(place)
    local n, saved = 0, M.db.profile.order
    for _, list in ipairs({ type(saved) == "table" and saved or GRID_ORDER, GRID_ORDER }) do
        for _, key in ipairs(list) do
            if GROUP_ORDER[key] and not place[key] then
                n = n + 1
                place[key] = n
            end
        end
    end
    return place
end

local function Reorder(key, near, after)
    local at, list = Places(), {}
    for _, k in ipairs(GRID_ORDER) do if k ~= key then list[#list + 1] = k end end
    table.sort(list, function(a, b) return at[a] < at[b] end)
    local to = #list + 1
    for i, k in ipairs(list) do if k == near then to = after and i + 1 or i end end
    table.insert(list, to, key)
    M.db.profile.order = list
end

local function Arranged(a, b)
    local x, y = GroupOf(a), GroupOf(b)
    if x ~= y then return place[x] < place[y] end
    if PARTS[x] and a.part ~= b.part then return a.part < b.part end
    return Default(a, b)
end

local function Together(a, b)
    local f, g = a.fav and true or false, b.fav and true or false
    if f ~= g then return f end
    local x, y = a.arrived or 0, b.arrived or 0
    if x ~= y then return x > y end
    if a.group ~= b.group then return GROUP_ORDER[a.group] < GROUP_ORDER[b.group] end
    return Default(a, b)
end

local function InTab(it, tab)
    return tab == "all" or tab == "new" and it.fresh or tab == "fav" and it.fav or tab == it.group
end

local function Cut(blocks, list, key, small)
    local names, last = PARTS[key], nil
    for _, it in ipairs(list) do
        if it.part ~= last then
            last = it.part
            blocks[#blocks + 1] = { label = names[last], small = small, fresh = small == nil or nil }
        end
        local block = blocks[#blocks]
        block[#block + 1] = it
    end
end

local function Split(list, key)
    if not PARTS[key] then return false end
    for _, it in ipairs(list) do if it.part ~= list[1].part then return true end end
    return false
end

local function Junk(list)
    local sum = 0
    for _, it in ipairs(list) do sum = sum + Worth(it) end
    return sum > 0 and sum or nil
end

local function Pile(blocks, list, key, cut)
    local label = GROUPS[GROUP_ORDER[key]].label
    local worth = key == "junk" and Junk(list) or nil
    if cut and M.db.profile.folded[key] and not M.query then
        blocks[#blocks + 1] = { label = label, key = key, n = #list, shut = true, worth = worth }
    elseif cut and Split(list, key) then
        blocks[#blocks + 1] = { label = label, key = key, n = #list, line = true }
        Cut(blocks, list, key, true)
        return true
    else
        list.label, list.key, list.worth = label, key, worth
        blocks[#blocks + 1] = list
    end
end

local function Piles(items, blocks, cut)
    local list, last, after = nil, nil, false
    local function Close()
        if not list then return end
        local from = #blocks + 1
        local whole = Pile(blocks, list, last, cut)
        blocks[from].fresh = after or whole
        after = whole
    end
    for _, it in ipairs(items) do
        local group = GroupOf(it)
        if group ~= last then
            Close()
            list, last = {}, group
        end
        list[#list + 1] = it
    end
    Close()
end

local TIER = { [0] = 1, 1, 2, 3 }
local function Tier(it) return TIER[it.quality] or 4 end

local function Aside(items, blocks)
    local tab, list = M.tab or "all", {}
    local some = M.tiers and next(M.tiers) ~= nil
    for _, it in ipairs(items) do
        if InTab(it, tab) and (not some or M.tiers[Tier(it)]) then list[#list + 1] = it end
    end
    local label
    for _, t in ipairs(TABS) do if t.key == tab then label = t.label end end
    blocks[1] = { label = label, n = #list, line = true }
    if tab == "all" then
        Piles(list, blocks)
    elseif Split(list, tab) then
        table.sort(list, function(a, b)
            if a.part ~= b.part then return a.part < b.part end
            return Default(a, b)
        end)
        Cut(blocks, list, tab)
    elseif #list > 0 then
        table.sort(list, Default)
        blocks[2] = list
    end
end

local function Blocks(items, blocks, query, own)
    wipe(blocks)
    for _, it in ipairs(items) do it.miss = query ~= nil and not Hit(it, query) end
    if M.db.profile.view == "one" then
        table.sort(items, Together)
        local block
        for _, it in ipairs(items) do
            if not block or block.favs and not it.fav then
                block = { favs = it.fav and true or nil, rule = block ~= nil, label = it.fav and "Favorites" or block and "Everything else, newest first" or "All items" }
                blocks[#blocks + 1] = block
            end
            block[#block + 1] = it
        end
        return
    end
    Places()
    table.sort(items, Arranged)
    if own and M.db.profile.view == "side" then Aside(items, blocks) else Piles(items, blocks, own or false) end
end

local function FilterList()
    local p = M.db.profile
    local tab = M.tab or "all"
    wipe(view)
    local list = {}
    for _, it in ipairs(items) do
        it.miss = false
        if InTab(it, tab) and Hit(it) then list[#list + 1] = it end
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
    if IsGrid() then Blocks(items, blocks, M.query, true) else FilterList() end
end

local COIN = { { 10000, "Gold" }, { 100, "Silver" }, { 1, "Copper" } }
local function CoinFile(kind) return ICONS[kind:lower()] end
local function CoinIcon(kind)
    return "|T" .. CoinFile(kind) .. ":17:17:1:0|t"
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

local function Settled() return settled end
local function Lacking() return lacking end

for name, v in pairs({
    QUALITY = QUALITY, TABS = TABS, items = items, fresh = fresh, KEYS = KEYS, Call = Call,
    ItemInfo = ItemInfo, ItemInstant = ItemInstant, redCache = redCache, SLOTS = SLOTS, LinkLevel = LinkLevel,
    IsFavorite = IsFavorite, BagList = BagList, Slots = Slots, known = known, ReadItem = ReadItem,
    Collect = Collect, tally = tally, Arrivals = Arrivals, Settle = Settle, Scan = Scan, Worth = Worth,
    IsGrid = IsGrid, Blocks = Blocks, Filter = Filter, CoinFile = CoinFile, Money = Money, Settled = Settled,
    Reorder = Reorder, Places = Places, looks = looks, Tier = Tier,
    Lacking = Lacking, Peek = Peek, Now = Now, Stale = Stale, News = News, Seen = Seen,
}) do B[name] = v end
