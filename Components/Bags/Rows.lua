local _, ns = ...

local M = ns:GetModule("Bags")
local B = M.parts
local C = ns.Canvas
local Pad = ns.Pad
local Kit = ns.WindowKit
local LIST_W, ROW_H, SLOT, CELL, GAP = 560 - 2 * Kit.PAD - 26, 30, 28, Kit.CELL, Kit.GAP
local COL = { name = 44, star = 346, level = 408, value = LIST_W - 8 }
local FRAME = "skin/slot_frame"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local GOLD = { 1, 0.78, 0.31 }
local GREEN = { 0.36, 0.92, 0.38 }
local RED = Kit.RED
local Text, EdgeColor, Slot = Kit.Text, Kit.EdgeColor, C.Slot
local QUALITY, items, KEYS, Call, IsFavorite, BagList = B.QUALITY, B.items, B.KEYS, B.Call, B.IsFavorite, B.BagList
local Worth, IsGrid, Filter, Money = B.Worth, B.IsGrid, B.Filter, B.Money

local function AtMerchant() return MerchantFrame and MerchantFrame:IsShown() and true or false end

local function Owner(o)
    local row = o.row or o:GetParent()
    return row and row.win or B.F
end

local TIPS = { "GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }
local TIP_GAP, TIP_EDGE, TIP_LOOK = 12, 6, 0.15
local PACKS = {
    { { { 1 } } },
    { { { 1 }, { 2 } }, { { 1, 2 } } },
    { { { 1 }, { 2 }, { 3 } }, { { 1 }, { 2, 3 } }, { { 1, 2 }, { 3 } }, { { 1, 2, 3 } } },
}
local near, watcher = {}, CreateFrame("Frame")
watcher:Hide()

local function Shown()
    local list = {}
    for _, name in ipairs(TIPS) do
        local tt = _G[name]
        if tt and tt:IsShown() then
            local s, w, h = tt:GetEffectiveScale(), tt:GetWidth(), tt:GetHeight()
            if not (ns.API.IsSafeNumber(w) and ns.API.IsSafeNumber(h)) then return nil end
            local head = tt.CompareHeader
            list[#list + 1] = { tt = tt, s = s, w = w * s, h = h * s, up = head and head:IsShown() and head:GetHeight() * head:GetEffectiveScale() or 0 }
        elseif name == "GameTooltip" then
            return nil
        end
    end
    return list
end

local function Strips(home, wide)
    local taken, strips = {}, {}
    local function Take(win)
        local s, l, r = win:GetEffectiveScale(), win:GetLeft(), win:GetRight()
        if l and r then taken[#taken + 1] = { l * s, r * s } end
    end
    Take(home)
    for _, win in ipairs(Kit.windows) do
        if win ~= home and win:IsVisible() then Take(win) end
    end
    local hl, hr = (taken[1] or { 0, 0 })[1], (taken[1] or { 0, 0 })[2]
    table.sort(taken, function(a, b) return a[1] < b[1] end)
    local at = 0
    taken[#taken + 1] = { wide, wide }
    for _, t in ipairs(taken) do
        if t[1] > at then
            local left = t[1] <= hl + 1
            strips[#strips + 1] = { l = at, r = t[1], left = left, far = left and hl - t[1] or at - hr }
        end
        at = math.max(at, t[2])
    end
    table.sort(strips, function(a, b)
        if math.abs(a.far - b.far) > 1 then return a.far < b.far end
        return a.left and not b.left
    end)
    return strips
end

local function Measure(pack, list, gap)
    local wide, tall = 0, 0
    for c, col in ipairs(pack) do
        local w, h = 0, 0
        for i, n in ipairs(col) do
            w = math.max(w, list[n].w)
            h = h + list[n].h + list[n].up + (i > 1 and gap or 0)
        end
        wide, tall = wide + w + (c > 1 and gap or 0), math.max(tall, h)
    end
    return wide, tall
end

local function Choose(list, strips, high, gap)
    for _, strip in ipairs(strips) do
        for _, pack in ipairs(PACKS[#list]) do
            local w, h = Measure(pack, list, gap)
            if w <= strip.r - strip.l - 2 * gap and h <= high - 2 * gap then return pack, strip, w end
        end
    end
    local best, thin, wide
    for _, strip in ipairs(strips) do
        if not best or strip.r - strip.l > best.r - best.l then best = strip end
    end
    for _, pack in ipairs(PACKS[#list]) do
        local w, h = Measure(pack, list, gap)
        if not thin or h <= high - 2 * gap and w < wide then thin, wide = pack, w end
    end
    return thin, best, wide
end

local function Put(tt, x, y)
    local _, rel, _, ax, ay = tt:GetPoint(1)
    if rel == UIParent and tt:GetNumPoints() == 1 and math.abs(ax - x) < 0.5 and math.abs(ay - y) < 0.5 then return end
    tt:ClearAllPoints()
    tt:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end

local function Settle()
    local btn, home = near.btn, near.home
    if not (btn and GameTooltip:IsShown() and GameTooltip:GetOwner() == btn and btn:GetTop() and home:GetLeft()) then
        watcher:Hide()
        return
    end
    local list = Shown()
    if not list then return end
    local k = UIParent:GetEffectiveScale()
    local wide, high, gap = UIParent:GetWidth() * k, UIParent:GetHeight() * k, TIP_GAP * k
    local pack, strip, total = Choose(list, Strips(home, wide), high, gap)
    local edge = gap
    if strip and strip.left then
        edge = math.max(strip.r - gap, strip.l + gap + total)
    elseif strip then
        edge = math.min(strip.l + gap, strip.r - gap - total)
    end
    local from = btn:GetTop() * btn:GetEffectiveScale() + TIP_EDGE * k
    for _, col in ipairs(pack) do
        local w, h = 0, 0
        for i, n in ipairs(col) do
            w, h = math.max(w, list[n].w), h + list[n].h + list[n].up + (i > 1 and gap or 0)
        end
        local y = math.min(math.max(from + list[col[1]].up, h + gap), high - gap)
        for _, n in ipairs(col) do
            local t = list[n]
            y = y - t.up
            Put(t.tt, (strip and strip.left and edge - t.w or edge) / t.s, y / t.s)
            y = y - t.h - gap
        end
        edge = strip and strip.left and edge - w - gap or edge + w + gap
    end
end

local last = {}
local function Same()
    local same = true
    for i, name in ipairs(TIPS) do
        local tt = _G[name]
        local w, h = 0, 0
        if tt and tt:IsShown() then w, h = tt:GetWidth(), tt:GetHeight() end
        if not (ns.API.IsSafeNumber(w) and ns.API.IsSafeNumber(h)) then return false end
        if last[i] ~= w or last[-i] ~= h then last[i], last[-i], same = w, h, false end
    end
    return same
end

local wait = 0
watcher:SetScript("OnUpdate", function(_, elapsed)
    wait = wait + elapsed
    if Same() and wait < TIP_LOOK then return end
    wait = 0
    Settle()
end)
if TooltipComparisonManager and TooltipComparisonManager.AnchorShoppingTooltips then
    hooksecurefunc(TooltipComparisonManager, "AnchorShoppingTooltips", function()
        if watcher:IsShown() then Settle() end
    end)
end

local function TipBeside(btn, win)
    local home = win or Owner(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("TOPRIGHT", home, "TOPLEFT", -TIP_GAP, 0)
    near.btn, near.home = btn, home
    wait = TIP_LOOK
    watcher:Show()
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
    Settle()
end

local BINDS = { BoE = { 0.47, 0.78, 1 }, WuE = { 0.42, 0.92, 0.82 } }

local function Pinned(it) return it.fav and M.db.profile.view == "one" end

local function Star(row, over)
    local it = row.item
    if not (it and it.bag) then return row.star:Hide() end
    row.star:SetShown(over or it.fav and (not row.cell or Pinned(it)))
    if row.cell then
        local up = Pinned(it) and true or false
        if row.star.up ~= up then
            row.star.up = up
            row.star:ClearAllPoints()
            if up then row.star:SetPoint("CENTER", row, "TOPLEFT", 6, -6) else row.star:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 4, 4) end
        end
    end
    if it.fav then
        row.star.tex:SetTexture(ns.Icons.favorites)
        row.star.tex:SetAlpha(1)
    else
        row.star.tex:SetTexture(ns.Icons.favorite)
        row.star.tex:SetAlpha(row.star:IsMouseOver() and 0.95 or 0.45)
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
    if ClearCursorHoveredItem then ClearCursorHoveredItem() end
    if ResetCursor and not (SpellIsTargeting and SpellIsTargeting()) then ResetCursor() end
end

local function Point(it)
    if not (it and it.bag and it.slot and SetCursorHoveredItem and ItemLocation) then return end
    local at = ItemLocation:CreateFromBagAndSlot(it.bag, it.slot)
    if at and at:IsValid() then SetCursorHoveredItem(at) end
end

local function PadFollow(btn)
    if Owner(btn) ~= B.F or IsGrid() or not (Pad and Pad.Connected()) then return end
    C_Timer.After(0, function()
        if IsGrid() or not Pad.IsNode(btn) then return end
        local at, last = 0, 0
        for i, row in ipairs(B.F.rows) do
            if row == (btn.row or btn:GetParent()) then at = i end
            if row:IsShown() then last = i end
        end
        local was = B.offset
        if at >= last - 1 then B.offset = B.offset + 5 elseif at <= 2 then B.offset = B.offset - 5 else return end
        B.Layout()
        local to = B.F.rows[at - (B.offset - was)]
        if B.offset ~= was and to and to.item then Pad.Move(to.item.head and to.head or to.button) end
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
        if row.bind and it.loose and not Pinned(it) then row.bind:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -6) end
        for _, w in ipairs(it.where) do
            Call(C_NewItems.RemoveNewItem, w[1], w[2])
            B.Seen(w[1], w[2])
        end
    end
    RowTooltip(btn)
    pcall(Point, it)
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

local function Favor(it)
    if not (it and it.id) then return end
    local on = not IsFavorite(it.id)
    M.db.profile.favorites[it.id] = on or nil
    it.fav = on
    for _, other in ipairs(items) do if other.id == it.id then other.fav = on end end
    PlaySound(SOUNDKIT and (on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF) or 856)
    GameTooltip:Hide()
    B.Refresh(true)
    if M.OnFavorite then M.OnFavorite() end
end

local function StarClick(star) Favor(star:GetParent().item) end

local RARE, HEIRLOOM = 3, 7

local function There(at)
    local ci = Call(C_Container.GetContainerItemInfo, at.bag, at.slot)
    return ci and ci.itemID == at.id and not ci.isLocked and ci or nil
end

local function Largest(it)
    local best, most = nil, 1
    for _, w in ipairs(it.where) do
        local at = { bag = w[1], slot = w[2], id = it.id }
        local ci = There(at)
        if ci and (ci.stackCount or 1) > most then best, most = at, ci.stackCount end
    end
    return best, most
end

local function Room()
    for _, bag in ipairs(BagList()) do
        local free, family = Call(C_Container.GetContainerNumFreeSlots, bag)
        if bag ~= KEYS and (free or 0) > 0 and (family or 0) == 0 then return true end
    end
    return false
end

local function Split(btn, at, most)
    if not Room() then return Kit.Say("Your bags are full.") end
    Pad.Amount(btn, "Split stack", 1, most - 1, 1, "Split", function(n)
        local ci = There(at)
        if not ci or n < 1 or n >= (ci.stackCount or 1) or CursorHasItem() then return end
        C_Container.SplitContainerItem(at.bag, at.slot, n)
        if CursorHasItem() then B.DropItem() else C_Timer.After(0.1, B.DropItem) end
    end)
end

local function Destroy(btn, at)
    local ci = There(at)
    if not ci or CursorHasItem() then return end
    local n, yes = ci.stackCount or 1, DELETE or "Delete"
    local what = (ci.hyperlink or "this") .. (n > 1 and " x" .. n or "")
    local quest = Call(C_Container.GetContainerItemQuestInfo, at.bag, at.slot)
    local function Go()
        local now = There(at)
        if not now or (now.stackCount or 1) ~= n or CursorHasItem() then return end
        C_Container.PickupContainerItem(at.bag, at.slot)
        local kind, id = GetCursorInfo()
        if kind == "item" and id == at.id then DeleteCursorItem() else ClearCursor() end
    end
    local function Sure() Pad.Ask(btn, "It is a valuable item. Really destroy " .. what .. "?", yes, Go, true) end
    Pad.Ask(btn, "Destroy " .. what .. "? You can't get it back." .. (quest and quest.isQuestItem and " It is a quest item." or ""),
        yes, (ci.quality or 1) >= RARE and ci.quality ~= HEIRLOOM and Sure or Go, true)
end

local function ItemMenu(btn)
    local it = btn.row.item
    local at = { bag = it.bag, slot = it.slot, id = it.id }
    local ci = There(at)
    if not ci then return end
    local big, most = Largest(it)
    GameTooltip:Hide()
    Pad.Menu(btn, function(_, root)
        local function Add(text, fn, ...)
            local a, b, c = ...
            root:CreateButton(text, function() fn(a, b, c) end)
        end
        root:CreateTitle(it.name)
        if big then Add("Split stack", Split, btn, big, most) end
        Add(it.fav and "Remove from favorites" or "Add to favorites", Favor, it)
        if it.link then Add("Link in chat", Pad.ToChat, it.link) end
        Add("Destroy" .. ((ci.stackCount or 1) > 1 and " x" .. ci.stackCount or ""), Destroy, btn, at)
    end)
end

local ITEM_KEYS = { PAD4 = { says = "Options", run = ItemMenu, when = function(btn)
    local row = btn.row
    local it = row and not row.win and row.item
    return it and it.bag and it.bag ~= KEYS and not GetCursorInfo() and true or false
end } }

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

local function GuardUse(btn)
    local item = btn.row and btn.row.item
    local win = btn.row and btn.row.win
    if win then
        if item then win.Use(item) end
    elseif M.Deposit then
        if item then M.Deposit(item) end
    elseif UIErrorsFrame then
        UIErrorsFrame:AddMessage("Favorite: remove the star to sell it.", GOLD[1], GOLD[2], GOLD[3])
    end
end

local function GuardNotice(btn, mouse)
    if mouse ~= "RightButton" or not btn.guarded then return end
    if (btn.row and btn.row.win or M.Deposit) and not btn:IsMouseOver() then return end
    GuardUse(btn)
end

local function Scroll(self, delta)
    local win = Owner(self)
    if win ~= B.F then return win.Wheel(delta) end
    B.ScrollTo(B.offset - delta * (IsGrid() and CELL + GAP or 2))
end

local function ToggleGroup(btn)
    local e = btn:GetParent().item
    if not (e and e.head) then return end
    local c = M.db.profile.collapsed
    c[e.head] = not c[e.head] or nil
    Filter()
    B.Layout()
end

local function MakeGem(parent, w, h)
    local t = parent:CreateTexture(nil, "OVERLAY", nil, 3)
    t:SetTexture(C.SkinFile("fx\\gem"))
    t:SetTexCoord(0, 26 / 32, 0, 1)
    t:SetSize(w, h)
    t:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    return t
end

local TEMPLATE = "ContainerFrameItemButtonTemplate"
if C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo("GonkastUIItemButtonTemplate") then
    TEMPLATE = "GonkastUIItemButtonTemplate, " .. TEMPLATE
end

local function MakeButton(holder, name, slot)
    local b = CreateFrame("Button", name, holder, TEMPLATE)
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
    b.padUse = GuardUse
    b.padKeys = ITEM_KEYS
    return b
end

local holders = { list = {}, grid = {}, bank = {} }
local stocked = {}

local function Holder(view, bag, parent)
    local h = holders[view][bag]
    if h and not (h.late and not InCombatLockdown()) then return h end
    if h then h:Hide() end
    parent = parent or (view == "grid" and B.F.content or B.F.list)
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
    if b.late then stocked[bag] = nil end
    h.slots[slot] = b
    return b
end

local function Stock()
    if not B.F or InCombatLockdown() then return end
    B.LetThrough()
    local made = false
    for _, bag in ipairs(BagList()) do
        local size = Call(C_Container.GetContainerNumSlots, bag) or 0
        if stocked[bag] ~= size then
            stocked[bag], made = size, true
            for slot = 1, size do
                ItemButton("list", bag, slot)
                ItemButton("grid", bag, slot)
            end
        end
    end
    return made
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

local mute = {}

local function LetThrough()
    if InCombatLockdown() then return end
    for star in pairs(mute) do
        mute[star] = nil
        pcall(star.SetPassThroughButtons, star, "RightButton")
    end
end

local function MakeStar(row, w, h, size)
    local star = CreateFrame("Button", nil, row)
    star:SetSize(w, h)
    star:SetFrameLevel(row:GetFrameLevel() + 4)
    star.tex = star:CreateTexture(nil, "OVERLAY")
    star.tex:SetTexture(ns.Icons.favorite)
    star.tex:SetSize(size, size)
    star.tex:SetPoint("CENTER")
    star:SetScript("OnClick", StarClick)
    star:SetScript("OnEnter", StarEnter)
    star:SetScript("OnLeave", RowLeave)
    if star.SetPassThroughButtons then
        mute[star] = true
        LetThrough()
    end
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
    up:SetTexture(ns.Icons.upgrade)
    up:SetSize(18, 18)
    return up
end

local function MakeRow(parent, i)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(LIST_W, ROW_H)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(i - 1) * ROW_H)
    MakeStar(row, 24, ROW_H, 18):SetPoint("LEFT", row, "LEFT", COL.star - 3, 0)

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
    row.look = top:CreateTexture(nil, "OVERLAY")
    row.look:SetTexture(ns.Icons.transmog)
    row.look:SetSize(17, 17)
    row.look:SetPoint("TOPRIGHT", row, "TOPRIGHT", -3, -3)
    row.bind = Text(top, 10)
    MakeStar(row, 18, 18, 18):SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 4, 4)
    return row
end

local function Each(fn)
    if not B.F then return end
    for _, row in ipairs(IsGrid() and B.F.cells or B.F.rows) do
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
        local ci = B.Now(it.bag, it.slot)
        it.locked = ci and ci.isLocked and true or false
        if it.locked and #it.where > 1 and not (CursorHasItem and CursorHasItem()) then
            for _, at in ipairs(it.where) do
                local other = B.Now(at[1], at[2])
                if other and other.itemID == it.id and not other.isLocked then return B.Queue() end
            end
        end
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
    local corner = row.cell and Pinned(e)
    row.gem:SetShown(e.new and not corner)
    row.up:SetShown(e.up)
    if row.cell then
        row.look:SetShown(e.look == true and not e.up)
        row.bind:SetText(e.loose or "")
        if e.loose then
            local c = BINDS[e.loose]
            row.bind:SetTextColor(c[1], c[2], c[3])
            row.bind:SetPoint("TOPLEFT", row, "TOPLEFT", 6, (corner or e.new) and -14 or -6)
        end
    end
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

local SHOWN = { "icon", "quality", "red", "new", "up", "fav", "count", "level", "look", "loose" }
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
    local over = Over(row) and ((row.win or B.F).scroll:IsMouseOver() or not row:IsMouseOver())
    if not over and Same(row, e) and row.pinned == Pinned(e) then
        Guard(row)
        Cooldown(row)
        Lock(row, true)
        return
    end
    FillItem(row, e, over)
    row.pinned = Pinned(e)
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

for name, v in pairs({
    LIST_W = LIST_W, ROW_H = ROW_H, COL = COL, FRAME = FRAME, WHITE = WHITE, GOLD = GOLD,
    AtMerchant = AtMerchant, TipBeside = TipBeside, Scroll = Scroll, Stock = Stock, Detach = Detach,
    LetThrough = LetThrough, MakeRow = MakeRow, MakeCell = MakeCell, Each = Each, Cooldown = Cooldown, Lock = Lock, Width = Width,
    FillRow = FillRow, FillCell = FillCell, MakeGem = MakeGem,
}) do B[name] = v end
