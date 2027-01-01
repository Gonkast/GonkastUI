local _, ns = ...

local M = ns:GetModule("Bags")
local B = M.parts
local C = ns.Canvas
local Pad = ns.Pad
local Kit = ns.WindowKit
local W, PAD, FOOT = 560, Kit.PAD, 108
local LIST_TOP, LIST_H = 128, 492
local GRID_TOP, GRID_MIN, GRID_MAX = 72, 388, 660
local ROWS, HEADS, BAG = 16, 26, 32
local TAB, TAB_ON = 42, 142
local CELL, GAP, COLS, GRID_W = Kit.CELL, Kit.GAP, Kit.COLS, Kit.GRID_W
local TITLE, LINE_GAP, GROUP_GAP = Kit.TITLE, 13, 18
local SMALL, SMALL_GAP, INDENT = 17, 9, 16
local SIDE_W, SIDE_COLS, SIDE_STEP, SIDE_ICON = 56, 9, 42, 36
local FX = "Interface\\AddOns\\GonkastUI\\Media\\FX\\"
local RED = Kit.RED
local Text, EdgeColor, Slot = Kit.Text, Kit.EdgeColor, C.Slot
local view, blocks = B.view, B.blocks
local QUALITY, TABS, items, fresh, KEYS, Call, ItemInfo = B.QUALITY, B.TABS, B.items, B.fresh, B.KEYS, B.Call, B.ItemInfo
local ItemInstant, redCache, SLOTS, LinkLevel, IsFavorite, BagList, Slots = B.ItemInstant, B.redCache, B.SLOTS, B.LinkLevel, B.IsFavorite, B.BagList, B.Slots
local known, ReadItem, Collect, tally, Arrivals, Settle, Scan = B.known, B.ReadItem, B.Collect, B.tally, B.Arrivals, B.Settle, B.Scan
local IsGrid, Blocks, Filter, CoinFile, Money, Settled, LIST_W = B.IsGrid, B.Blocks, B.Filter, B.CoinFile, B.Money, B.Settled, B.LIST_W
local ROW_H, COL, FRAME, WHITE, GOLD, AtMerchant, TipBeside = B.ROW_H, B.COL, B.FRAME, B.WHITE, B.GOLD, B.AtMerchant, B.TipBeside
local Scroll, Stock, Detach, MakeRow, MakeCell, Each, Cooldown = B.Scroll, B.Stock, B.Detach, B.MakeRow, B.MakeCell, B.Each, B.Cooldown
local Lock, Width, FillRow, FillCell = B.Lock, B.Width, B.FillRow, B.FillCell
local Peek, Stale, News, Lacking, MakeGem = B.Peek, B.Stale, B.News, B.Lacking, B.MakeGem
local F

local function Track(shown, total)
    local max = math.max(0, total - shown)
    F.track:SetShown(max > 0)
    if max > 0 then
        local h = F.track.h
        local t = math.max(30, h * shown / total)
        F.thumb:SetHeight(t)
        F.thumb:ClearAllPoints()
        F.thumb:SetPoint("TOP", F.track, "TOP", 0, -(h - t) * B.offset / max)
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
    B.offset = math.max(0, math.min(math.max(0, #view - rows), B.offset))
    for i, row in ipairs(F.rows) do FillRow(row, i <= rows and view[i + B.offset] or nil) end
    Track(rows, #view)
    F.empty:SetShown(#view == 0)
    F.empty:SetText(M.query and "Nothing matches your search" or "Nothing here")
end

local Refresh, Layout, DropItem

local function Sound(on)
    PlaySound(SOUNDKIT and (on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF) or 856)
end

local function Fold(key)
    local folded = M.db.profile.folded
    folded[key] = not folded[key] or nil
    Sound(not folded[key])
    Refresh(true)
end

local function Keys()
    local out = {}
    for _, block in ipairs(blocks) do if block.key then out[#out + 1] = block.key end end
    return out
end

local function Shift(key, by)
    local keys = Keys()
    for i, k in ipairs(keys) do
        if k == key and keys[i + by] then
            B.Reorder(key, keys[i + by], by > 0)
            Sound(true)
            return Refresh(true)
        end
    end
end

local function GroupMenu(t)
    local key, label, shut, keys = t.key, t.label, t.shut, Keys()
    if not (key and Pad) then return end
    GameTooltip:Hide()
    Pad.Menu(t, function(_, root)
        root:CreateTitle(label)
        root:CreateButton(shut and "Unfold" or "Fold", function() Fold(key) end)
        if keys[1] ~= key then root:CreateButton("Move up", function() Shift(key, -1) end) end
        if keys[#keys] ~= key then root:CreateButton("Move down", function() Shift(key, 1) end) end
        if M.db.profile.order then
            root:CreateButton("Put every group back in place", function()
                M.db.profile.order = false
                Refresh(true)
            end)
        end
    end)
end

local move
local function Aim(key)
    local scale = F.content:GetEffectiveScale()
    local x, y = GetCursorPosition()
    x, y = x / scale - (F.content:GetLeft() or 0), (F.content:GetTop() or 0) - y / scale
    local best, far, rows = nil, nil, {}
    for _, s in ipairs(F.spots) do
        rows[s.row] = (rows[s.row] or 0) + 1
        if s.key ~= key then
            local dx, dy = math.max(s.x - x, 0, x - s.x - s.w), math.max(s.y - y, 0, y - s.y - s.h)
            local d = dx * dx + 4 * dy * dy
            if not far or d < far then best, far = s, d end
        end
    end
    if not best then return end
    local across = rows[best.row] > 1
    return best, across and x > best.x + best.w / 2 or not across and y > best.y + best.h / 2, across
end

local function Drift(self, el)
    local scale = UIParent:GetEffectiveScale()
    local x, y = GetCursorPosition()
    self:ClearAllPoints()
    self:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x / scale + 14, y / scale - 6)
    local top, low = F.scroll:GetTop() or 0, F.scroll:GetBottom() or 0
    y = y / F.scroll:GetEffectiveScale()
    if y > top - 26 then B.ScrollTo(B.offset - 320 * el) elseif y < low + 26 then B.ScrollTo(B.offset + 320 * el) end
    local s, after, across = Aim(self.key)
    F.mark:SetShown(s ~= nil)
    if not s then return end
    F.mark:ClearAllPoints()
    if across then
        F.mark:SetSize(3, s.h)
        F.mark:SetPoint("TOP", F.content, "TOPLEFT", math.max(-3, after and s.x + s.w + GROUP_GAP / 2 or s.x - GROUP_GAP / 2), -s.y)
    else
        F.mark:SetSize(F.wide or GRID_W, 3)
        F.mark:SetPoint("LEFT", F.content, "TOPLEFT", 0, -math.max(2, after and s.y + s.h + LINE_GAP / 2 or s.y - LINE_GAP / 2))
    end
end

local function Lift(t)
    if not t.key or #F.spots < 2 then return end
    if not move then
        move = CreateFrame("Frame", nil, UIParent)
        move:SetFrameStrata("TOOLTIP")
        move:SetSize(10, 26)
        move.back = move:CreateTexture(nil, "BACKGROUND")
        move.back:SetTexture(FX .. "soft_disc.tga")
        move.back:SetAlpha(0.8)
        move.icon = move:CreateTexture(nil, "ARTWORK")
        move.icon:SetSize(26, 26)
        move.icon:SetPoint("LEFT")
        move.text = Text(move, 14, "title")
        move.text:SetPoint("LEFT", move.icon, "RIGHT", 5, 0)
        move.back:SetPoint("TOPLEFT", move.icon, "TOPLEFT", -16, 10)
        move.back:SetPoint("BOTTOMRIGHT", move.text, "BOTTOMRIGHT", 24, -16)
        move:SetScript("OnUpdate", Drift)
    end
    move.key, move.title = t.key, t
    for _, tab in ipairs(TABS) do if tab.key == t.key then move.icon:SetTexture(tab.icon) end end
    move.text:SetText(t.label)
    t:SetAlpha(0.35)
    GameTooltip:Hide()
    move:Show()
end

local function Put(drop)
    if not (move and move:IsShown()) then return end
    move:Hide()
    move.title:SetAlpha(1)
    F.mark:Hide()
    local s, after = Aim(move.key)
    if drop == false or not s then return end
    B.Reorder(move.key, s.key, after)
    Sound(true)
    Refresh(true)
end

local GROUP_KEYS = { PAD4 = { says = "Options", run = GroupMenu, when = function(t) return t.key ~= nil end } }

local function Grip(t)
    t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    t:RegisterForDrag("LeftButton")
    t:SetScript("OnClick", function(self, button)
        if CursorHasItem and CursorHasItem() then return DropItem() end
        if button == "RightButton" then GroupMenu(self) elseif self.key then Fold(self.key) end
    end)
    t:SetScript("OnReceiveDrag", function() DropItem() end)
    t:SetScript("OnDragStart", Lift)
    t:SetScript("OnDragStop", Put)
    t:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(self.label or "", 1, 1, 1)
        GameTooltip:AddLine(self.shut and "Click to unfold it" or "Click to fold it", 1, 0.82, 0)
        GameTooltip:AddLine("Drag it to put it somewhere else", 1, 0.82, 0)
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    t:EnableMouseWheel(true)
    t:SetScript("OnMouseWheel", Scroll)
    t.padKeys, t.padTitle = GROUP_KEYS, true
    local lit = t:CreateTexture(nil, "BACKGROUND")
    lit:SetTexture(FX .. "row_glow.tga")
    lit:SetBlendMode("ADD")
    lit:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    lit:SetPoint("TOPLEFT", t, "TOPLEFT", -8, 4)
    lit:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 10, -1)
    lit:SetAlpha(0)
    C.Feel(t, function(at, push) lit:SetAlpha(0.3 * at + 0.2 * push) end)
end

local function Title(frame, i)
    local t = frame.titles[i]
    if t then return t end
    t = CreateFrame("Button", nil, frame.content)
    t.gem = MakeGem(t, 10, 6)
    t.gem:SetPoint("CENTER", t, "TOPLEFT", 6, -7)
    t.text, t.n, t.worth = Text(t, 13, "title"), Text(t, 12, "muted"), Text(t, 12, "sub")
    t.n:SetPoint("LEFT", t.text, "RIGHT", 6, 0)
    t.worth:SetPoint("LEFT", t.n, "RIGHT", 10, 0)
    if frame == F then Grip(t) end
    frame.titles[i] = t
    return t
end

local function Dress(t, block, keyed)
    local small = block.small and true or false
    if t.small ~= small then
        t.small = small
        C.StyleText(t.text, small and 12 or 13)
        C.Paint(t.text, small and "sub" or "title")
    end
    t.key, t.label, t.shut = keyed and block.key or nil, block.label, block.shut
    t.text:SetText(block.label)
    t.n:SetText(block.n or #block)
    t.worth:SetText(block.worth and Money(block.worth, 2) or "")
    t.text:SetPoint("TOPLEFT", t, "TOPLEFT", keyed and INDENT or 1, 0)
    t.gem:SetShown(keyed)
    if block.shut then
        t.gem:SetSize(6, 10)
        t.gem:SetTexCoord(13 / 32, 26 / 32, 0, 1)
    else
        t.gem:SetSize(10, 6)
        t.gem:SetTexCoord(0, 26 / 32, 0.5, 1)
    end
    t:EnableMouse(keyed)
    local w = (keyed and INDENT or 0) + Width(t.text) + 6 + Width(t.n) + (block.worth and 10 + Width(t.worth) or 0)
    t:SetSize(w, (small and SMALL or TITLE) - 2)
    return w
end

local function Divide(frame, y)
    local rule = frame.rule
    if not rule then
        rule = frame.content:CreateTexture(nil, "ARTWORK")
        rule:SetTexture(WHITE)
        rule:SetHeight(1)
        rule:SetGradient("HORIZONTAL", CreateColor(GOLD[1], GOLD[2], GOLD[3], 0.75), CreateColor(GOLD[1], GOLD[2], GOLD[3], 0))
        frame.rule = rule
    end
    rule:SetShown(y ~= nil)
    if y then
        rule:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, -y)
        rule:SetPoint("TOPRIGHT", frame.content, "TOPRIGHT", 0, -y)
    end
end

local function Flow(frame, blocks, query, win)
    local content, cells = frame.content, frame.cells
    local cols, wide = frame.cols or COLS, frame.wide or GRID_W
    local fold = frame == F and M.db.profile.view == "grid"
    local spots, spot, tail, rule = {}, nil, nil, nil
    local x, y, line, n, hit, row = 0, 4, 0, 0, nil, 1
    for i, block in ipairs(blocks) do
        local title, count, high, w = Title(frame, i), #block, 0, 0
        local keyed = fold and block.key ~= nil
        title:SetShown(block.label ~= nil)
        if block.label then
            w = Dress(title, block, keyed)
            high = block.small and SMALL or TITLE
        end
        w = math.max(math.min(cols, count) * (CELL + GAP) - GAP, w)
        if x > 0 and (block.fresh or block.line or block.rule or x + w > wide) then
            x, y, line, row = 0, y + line + (block.small and SMALL_GAP or LINE_GAP), 0, row + 1
        end
        if block.rule then
            rule = y - 4
            y = y + 5
        end
        if block.label then title:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y) end
        for k, it in ipairs(block) do
            n = n + 1
            local cell = cells[n]
            if not cell then
                cell = MakeCell(content, win)
                cells[n] = cell
            end
            local col, r = (k - 1) % cols, math.floor((k - 1) / cols)
            cell:SetPoint("TOPLEFT", content, "TOPLEFT", x + col * (CELL + GAP), -(y + high + r * (CELL + GAP)))
            if query and not it.miss and not hit then hit = y end
        end
        local tall = count > 0 and high + math.ceil(count / cols) * (CELL + GAP) - GAP or high - 4
        if keyed then
            spot = { key = block.key, x = x, y = y, w = block.line and wide or w, h = tall, row = row }
            spots[#spots + 1] = spot
        elseif spot and block.small then
            spot.h = y + tall - spot.y
        end
        tail = { x = x, y = y + high, count = count }
        if block.line then
            y = y + high + (keyed and 0 or 6)
        else
            x = x + w + GROUP_GAP
            line = math.max(line, tall)
        end
    end
    Divide(frame, rule)
    frame.spots, frame.tail = spots, tail
    for i = #blocks + 1, #frame.titles do frame.titles[i]:Hide() end
    for i = n + 1, #cells do
        cells[i].item = nil
        cells[i]:Hide()
        Detach(cells[i])
    end
    return y + line + 6, n, hit
end

local function Holes(x, y, from, count, cols)
    for i = 1, math.max(count, #F.holes) do
        local hole = F.holes[i]
        if i > count then
            hole:Hide()
        else
            if not hole then
                hole = CreateFrame("Frame", nil, F.content)
                hole:SetSize(CELL, CELL)
                local edge = Slot(hole, CELL, "ARTWORK")
                edge:SetPoint("CENTER")
                EdgeColor(edge)
                hole:SetAlpha(0.5)
                F.holes[i] = hole
            end
            local k = from + i - 1
            hole:SetPoint("TOPLEFT", F.content, "TOPLEFT", x + k % cols * (CELL + GAP), -(y + math.floor(k / cols) * (CELL + GAP)))
            hole:Show()
        end
    end
end

local function Vacant(kind, bottom, shown)
    local free, tail = F.spare or 0, F.tail
    F.vacant:SetShown(kind == "side" and free > 0)
    F.vacantN:SetShown(kind == "side" and free > 0)
    if kind == "side" and free > 0 then
        local y = math.max(bottom, shown - TITLE - CELL - 4)
        F.vacant:SetPoint("TOPLEFT", F.content, "TOPLEFT", 1, -y)
        F.vacantN:SetText(free)
        return Holes(0, y + TITLE, 0, math.min(free, SIDE_COLS), SIDE_COLS)
    elseif kind == "one" and tail and tail.count > 0 then
        local rows = math.max(math.ceil(tail.count / COLS), math.floor((shown - tail.y - 2 + GAP) / (CELL + GAP)))
        return Holes(0, tail.y, tail.count, math.min(free, rows * COLS - tail.count), COLS)
    end
    Holes(0, 0, 0, 0, COLS)
end

local function LayoutGrid()
    local kind = M.db.profile.view
    local side = kind == "side"
    F.cols, F.wide = side and SIDE_COLS or nil, side and SIDE_COLS * (CELL + GAP) - GAP or nil
    F.content:SetPoint("TOPLEFT", F.child, "TOPLEFT", side and SIDE_W + 20 or 6, 0)
    F.content:SetWidth(F.wide or GRID_W)
    F.tiers:SetShown(side)
    local total, n, hit = Flow(F, blocks, M.query)
    local bottom = total + LINE_GAP - 6
    if side and (F.spare or 0) > 0 then total = bottom + TITLE + CELL + 4 end
    F.total = total
    M.gridH = math.max(M.gridH or GRID_MIN, math.min(GRID_MAX, total + 12))
    Resize(GRID_TOP, M.gridH)
    local shown = M.gridH - 12
    Vacant(kind, bottom, shown)
    F.child:SetHeight(math.max(shown, total))
    F.content:SetHeight(math.max(shown, total))
    if M.seek and hit and (hit < B.offset or hit + TITLE + CELL > B.offset + shown) then B.offset = hit - 4 end
    M.seek = nil
    B.offset = math.max(0, math.min(math.max(0, total - shown), B.offset))
    F.scroll:SetVerticalScroll(B.offset)
    n = 0
    for _, block in ipairs(blocks) do
        for _, it in ipairs(block) do
            n = n + 1
            FillCell(F.cells[n], it)
        end
    end
    Track(shown, total)
    local shut = false
    for _, block in ipairs(blocks) do shut = shut or block.shut == true end
    F.empty:SetShown(n == 0 and not shut)
    F.empty:SetText(side and M.tiers and "Nothing of that quality here" or "Nothing here")
end

local function Slide(to)
    local shown, total = M.gridH - 12, F.total
    B.offset = math.max(0, math.min(math.max(0, total - shown), to))
    F.scroll:SetVerticalScroll(B.offset)
    Track(shown, total)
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
    F.side:SetShown(M.db.profile.view == "side")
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
                local ci = Peek(bag, slot)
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

local function SellJunk(last, stuck)
    if not AtMerchant() or InCombatLockdown() then return end
    local list = JunkList()
    stuck = last and #list >= last and (stuck or 0) + 1 or 0
    if stuck > 2 then return end
    for i = 1, math.min(8, #list) do Call(C_Container.UseContainerItem, list[i][1], list[i][2]) end
    if #list > 8 then C_Timer.After(0.4, function() SellJunk(#list, stuck) end) end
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
    F.spare = free
    F.free:SetFormattedText("%d/%d free", free, total)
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
    if IsGrid() and M.db.profile.view ~= "side" then return end
    local count = { all = #items, new = 0, fav = 0 }
    for _, it in ipairs(items) do
        if it.fav then count.fav = count.fav + 1 end
        count[it.group] = (count[it.group] or 0) + 1
        if it.fresh then count.new = count.new + 1 end
    end
    local tab = M.tab or "all"
    if IsGrid() then
        for _, b in ipairs(F.side.tabs) do
            local on, n = b.key == tab, count[b.key] or 0
            b.n = n
            b.lit:SetShown(on)
            b.count:SetText(n > 0 and n or "")
            b.icon:SetDesaturated(n == 0)
            b:SetAlpha((on or n > 0) and 1 or 0.45)
        end
        for k, b in ipairs(F.tiers.dots) do
            local on = M.tiers and M.tiers[k]
            b.ring:SetShown(on and true or false)
            b:SetAlpha((on or not M.tiers) and 1 or 0.4)
        end
        return
    end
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

local Land
Refresh = function(keep, soft)
    if not (F and F:IsShown()) then return end
    if not keep and not Scan(soft) then return Footer() end
    Filter()
    Tabs()
    Heads()
    Footer()
    Layout()
    Land()
end
B.Refresh, B.Layout = Refresh, Layout
B.ScrollTo = function(to)
    if IsGrid() and F.total then return Slide(to) end
    B.offset = to
    Layout()
end

local QUIET, LONGEST, SORTING = 0.15, 0.5, 6
local queued, sortUntil, asked, started, full = nil, 0, 0, 0, false
local function Queue(soft)
    if not (F and F:IsShown()) then return end
    asked = GetTime()
    if soft ~= true then full = true end
    if queued then return end
    queued, started = true, asked
    local function Try()
        local now = GetTime()
        if now < sortUntil and now - asked < QUIET and now - started < LONGEST then C_Timer.After(0.05, Try) return end
        local all = full
        queued, full = nil, false
        Refresh(nil, not all)
    end
    C_Timer.After(0.05, Try)
end
B.Queue = Queue

local soon = {}
local function Soon(fn)
    if soon[fn] then return end
    soon[fn] = true
    C_Timer.After(0.05, function()
        soon[fn] = nil
        if F and F:IsShown() then Each(fn) end
    end)
end

local function TabTip(b)
    GameTooltip:SetOwner(b, b.beside and "ANCHOR_LEFT" or "ANCHOR_TOP")
    GameTooltip:AddLine(b.label, 1, 1, 1)
    GameTooltip:AddLine(b.n == 1 and "1 item" or (b.n or 0) .. " items", 1, 0.82, 0)
    GameTooltip:Show()
end

local function ApplyScale()
    local a, b = C.Root():GetEffectiveScale(), UIParent:GetEffectiveScale()
    local k = (a and b and b > 0 and a / b or 1) * (M.db.profile.scale or 1)
    for _, win in ipairs(Kit.windows) do win:SetScale(k * (win.size or 1)) end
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

DropItem = function()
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
    Kit.Say(ERR_INV_FULL or "Your bags are full.")
end

local function BuildLure()
    local lure = CreateFrame("Frame", nil, F.panel)
    lure:SetPoint("TOPLEFT", F.panel, "TOPLEFT", 3, -3)
    lure:SetPoint("BOTTOMRIGHT", F.panel, "BOTTOMRIGHT", -3, 3)
    lure:SetFrameLevel(F.panel:GetFrameLevel() + 60)
    lure:EnableMouse(true)
    if Pad then Pad.Ignore(lure) end
    lure:SetScript("OnReceiveDrag", DropItem)
    lure:SetScript("OnMouseUp", DropItem)
    lure:EnableMouseWheel(true)
    lure:SetScript("OnMouseWheel", Scroll)
    local full, none = CreateColor(GOLD[1], GOLD[2], GOLD[3], 0.5), CreateColor(GOLD[1], GOLD[2], GOLD[3], 0)
    for _, e in ipairs({ { "TOPLEFT", "BOTTOMLEFT", 1, "HORIZONTAL", full, none }, { "TOPRIGHT", "BOTTOMRIGHT", 1, "HORIZONTAL", none, full },
        { "TOPLEFT", "TOPRIGHT", 2, "VERTICAL", none, full }, { "BOTTOMLEFT", "BOTTOMRIGHT", 2, "VERTICAL", full, none } }) do
        local t = lure:CreateTexture(nil, "OVERLAY")
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        t:SetBlendMode("ADD")
        t:SetPoint(e[1])
        t:SetPoint(e[2])
        if e[3] == 1 then t:SetWidth(20) else t:SetHeight(20) end
        t:SetGradient(e[4], e[5], e[6])
    end
    lure:SetScript("OnShow", function(self) self.t, self.hot = 0, 0 self:SetAlpha(0) end)
    lure:SetScript("OnUpdate", function(self, el)
        self.t = self.t + el
        self.hot = self.hot + ((self:IsMouseOver() and 1 or 0) - self.hot) * math.min(1, el * 14)
        self:SetAlpha(math.min(1, self.t / 0.15) * (0.4 + 0.12 * math.sin(self.t * 6) + 0.45 * self.hot))
    end)
    lure:Hide()
    F.lure = lure
end

local land, spark
local function Spark(row)
    if not spark then
        spark = CreateFrame("Frame", nil, row)
        spark.tex = spark:CreateTexture(nil, "OVERLAY")
        spark.tex:SetTexture("Interface\\AddOns\\GonkastUI\\Media\\FX\\soft_light.tga")
        spark.tex:SetBlendMode("ADD")
        spark.tex:SetAllPoints()
        spark:SetAlpha(0)
    end
    local q, w = QUALITY[row.item.quality or 1] or QUALITY[1], row.icon:GetWidth() * 1.9
    spark:SetParent(row)
    spark:SetFrameLevel(row:GetFrameLevel() + 6)
    spark:ClearAllPoints()
    spark:SetPoint("CENTER", row.icon, "CENTER")
    spark:SetSize(w, w)
    spark.tex:SetVertexColor(q[1], q[2], q[3])
    C.Flare(spark, 0, 0.45)
    for _, t in ipairs({ row.icon, row.edge, row.frame }) do C.Pop(t, 1.18, 0.22) end
end

Land = function()
    if not land then return end
    if GetTime() > land.till then land = nil return end
    local best
    Each(function(row)
        local it = row.item
        if it and it.id == land.id and not it.locked and (not best or row:IsMouseOver()) then best = row end
    end)
    if not best then return end
    land = nil
    Spark(best)
end

local function Carry(now, was)
    F.lure:SetShown(now ~= nil and now.worn ~= nil)
    if now or not was or not F:IsShown() then return end
    land = { id = was.id, till = GetTime() + 1.5 }
    B.Queue()
end

B.DropItem = DropItem

local function BuildHeader()
    Kit.Header(F, "Bags", ns.Icons.bags, function(pt) M.db.profile.point = pt end, function(query)
        M.query = query
        if IsGrid() then M.seek = true else B.offset = 0 end
        Refresh(true)
    end)
end

local function PickTab(key)
    M.tab = key
    B.offset = 0
    PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    Refresh(true)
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
        C.SetIcon(icon, t.icon)
        C.InnerShadow(b, frame, FRAME, "ARTWORK", 3)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetSize(side, side)
        hl:SetPoint("CENTER", edge, "CENTER")
        hl:SetColorTexture(0.85, 0.90, 1, 0.16)
        b.badge = Text(b, 12, "text", "RIGHT")
        b.badge:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -5, 5)
        b.icon, b.key, b.label = icon, t.key, t.label
        b:SetScript("OnClick", function() PickTab(t.key) end)
        b:SetScript("OnEnter", TabTip)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        F.tabs[i] = b
    end
end

local function BuildSide()
    local side = CreateFrame("Frame", nil, F.panel)
    side:SetPoint("TOPLEFT", F.panel, "TOPLEFT", 4, -4)
    side:SetPoint("BOTTOMLEFT", F.panel, "BOTTOMLEFT", 4, 4)
    side:SetWidth(SIDE_W)
    local back = side:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(side)
    back:SetColorTexture(0, 0, 0, 0.3)
    local line = side:CreateTexture(nil, "BORDER")
    line:SetPoint("TOPRIGHT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetWidth(1)
    C.PaintLine(line, 0.8)
    side.tabs = {}
    for i, t in ipairs(TABS) do
        local b = CreateFrame("Button", nil, side)
        b:SetSize(SIDE_W - 1, SIDE_STEP)
        b:SetPoint("TOPLEFT", side, "TOPLEFT", 0, -(i - 1) * SIDE_STEP)
        b.key, b.label, b.beside = t.key, t.label, true
        b.lit = CreateFrame("Frame", nil, b)
        b.lit:SetAllPoints(b)
        b.lit:SetFrameLevel(b:GetFrameLevel())
        local band = b.lit:CreateTexture(nil, "BACKGROUND")
        band:SetAllPoints(b.lit)
        band:SetTexture(WHITE)
        band:SetGradient("HORIZONTAL", CreateColor(GOLD[1], GOLD[2], GOLD[3], 0.34), CreateColor(GOLD[1], GOLD[2], GOLD[3], 0.08))
        local tick = b.lit:CreateTexture(nil, "BORDER")
        tick:SetPoint("TOPLEFT")
        tick:SetPoint("BOTTOMLEFT")
        tick:SetWidth(3)
        tick:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
        local art = CreateFrame("Frame", nil, b)
        art:SetSize(SIDE_ICON, SIDE_ICON)
        art:SetPoint("CENTER", b, "CENTER", -3, 0)
        b.icon = art:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints(art)
        b.icon:SetTexture(t.icon)
        C.IconShadow(art, b.icon)
        local top = CreateFrame("Frame", nil, b)
        top:SetAllPoints(b)
        top:SetFrameLevel(art:GetFrameLevel() + 1)
        b.count = Text(top, 12, "text", "RIGHT")
        b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -5, 3)
        b:SetScript("OnClick", function() PickTab(t.key) end)
        b:SetScript("OnEnter", TabTip)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnReceiveDrag", function() DropItem() end)
        C.Feel(b, function(at, push) art:SetScale(1 + 0.12 * at - 0.16 * push) end)
        side.tabs[i] = b
    end
    F.side = side

    local tiers = CreateFrame("Frame", nil, F.content)
    tiers:SetSize(100, 18)
    tiers:SetPoint("TOPRIGHT", F.content, "TOPRIGHT", 0, -1)
    tiers.dots = {}
    for i, words in ipairs({ "Poor and common", "Uncommon", "Rare", "Epic and better" }) do
        local b = CreateFrame("Button", nil, tiers)
        b:SetSize(18, 18)
        b:SetPoint("RIGHT", tiers, "RIGHT", -(4 - i) * 21, 0)
        b.ring = b:CreateTexture(nil, "BACKGROUND")
        b.ring:SetSize(18, 18)
        b.ring:SetPoint("CENTER")
        b.ring:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
        local dark = b:CreateTexture(nil, "BORDER")
        dark:SetSize(15, 15)
        dark:SetPoint("CENTER")
        dark:SetColorTexture(0.04, 0.03, 0.03, 1)
        local q = QUALITY[i] or QUALITY[1]
        local dot = b:CreateTexture(nil, "ARTWORK")
        dot:SetSize(12, 12)
        dot:SetPoint("CENTER")
        dot:SetColorTexture(q[1], q[2], q[3], 1)
        C.Feel(b, function(at, push)
            local side = 12 + 2 * at - 3 * push
            dot:SetSize(side, side)
        end)
        b:SetScript("OnClick", function()
            local on = M.tiers or {}
            on[i] = not on[i] or nil
            M.tiers = next(on) and on or nil
            B.offset = 0
            Sound(on[i])
            Refresh(true)
        end)
        b:SetScript("OnEnter", function()
            GameTooltip:SetOwner(b, "ANCHOR_TOP")
            GameTooltip:AddLine(words, 1, 1, 1)
            GameTooltip:AddLine(M.tiers and M.tiers[i] and "Click to stop filtering by it" or "Click to see only these", 1, 0.82, 0)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        tiers.dots[i] = b
    end
    local word = Text(tiers, 12, "muted", "RIGHT")
    word:SetPoint("RIGHT", tiers.dots[1], "LEFT", -6, 0)
    word:SetText("Show")
    F.tiers = tiers
    F.vacant = Text(F.content, 13, "sub")
    F.vacant:SetText("Free slots")
    F.vacantN = Text(F.content, 12, "muted")
    F.vacantN:SetPoint("LEFT", F.vacant, "RIGHT", 6, 0)
end

local function BuildList()
    local panel = Kit.Inset(F, 16)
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
        if math.abs(v - B.offset) < 0.5 then return end
        B.offset = v
        Track(F.panel:GetHeight() - 12, content:GetHeight())
    end)
    F.scroll, F.child = scroll, content
    F.content = CreateFrame("Frame", nil, content)
    F.content:SetPoint("TOPLEFT", content, "TOPLEFT", 6, 0)
    F.content:SetSize(GRID_W, 10)
    F.cells, F.titles, F.holes, F.spots = {}, {}, {}, {}
    local over = CreateFrame("Frame", nil, F.content)
    over:SetAllPoints(F.content)
    over:SetFrameLevel(F.content:GetFrameLevel() + 12)
    F.mark = over:CreateTexture(nil, "OVERLAY")
    F.mark:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
    F.mark:Hide()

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
            B.offset = 0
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
        if new ~= B.offset then B.ScrollTo(new) end
    end
    local function Stop(self) self:SetScript("OnUpdate", nil) end
    thumb:SetScript("OnMouseDown", function(self)
        self.y0, self.o0 = CursorY(self), B.offset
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
    { view = "one", label = "All together", tip = "All your bags in one grid: your favorites first, then the newest.", marks = {
        { 0, 0, 4, 4 }, { 5, 0, 4, 4 }, { 10, 0, 4, 4 }, { 0, 5, 4, 4 }, { 5, 5, 4, 4 }, { 10, 5, 4, 4 }, { 0, 10, 4, 4 }, { 5, 10, 4, 4 }, { 10, 10, 4, 4 } } },
    { view = "grid", label = "By type", tip = "Every group at once. Click a title to fold it, drag it to move it.", marks = { { 0, 0, 6, 6 }, { 8, 0, 6, 6 }, { 0, 8, 6, 6 }, { 8, 8, 6, 6 } } },
    { view = "list", label = "List view", tip = "Names, levels and prices.", marks = { { 0, 1, 14, 2 }, { 0, 6, 14, 2 }, { 0, 11, 14, 2 } } },
    { view = "side", label = "Categories", tip = "A column with every type, and only the one you pick.", marks = {
        { 0, 0, 3, 14 }, { 5, 0, 4, 6 }, { 10, 0, 4, 6 }, { 5, 8, 4, 6 }, { 10, 8, 4, 6 } } },
}

M.SetView = function(self, view)
    if view == M.db.profile.view then return end
    M.db.profile.view = view
    if M.OnView then M.OnView() end
    M.gridH = nil
    B.offset = 0
    Refresh(true)
end

local function BuildViews()
    F.views = {}
    F.box:SetWidth(F.box:GetWidth() - 32)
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
            PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
            M:SetView(v.view)
        end)
        b:SetScript("OnEnter", function()
            GameTooltip:SetOwner(b, "ANCHOR_TOP")
            GameTooltip:AddLine(v.label, 1, 1, 1)
            GameTooltip:AddLine(v.tip, 1, 0.82, 0, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        F.views[i] = b
    end
end

local COINS, COIN_ROOM = 4, 196
local function Coins()
    if not F then return end
    local api, used, shown = C_CurrencyInfo, 0, {}
    for i = 1, api and api.GetBackpackCurrencyInfo and COINS or 0 do
        local info, b = Call(api.GetBackpackCurrencyInfo, i), F.coins[i]
        local n = info and info.quantity
        if n and ns.API.IsSafeNumber(n) then
            b.id = info.currencyTypesID
            b.icon:SetTexture(info.iconFileID)
            b.text:SetText(n >= 100000 and AbbreviateLargeNumbers and AbbreviateLargeNumbers(n) or BreakUpLargeNumbers and BreakUpLargeNumbers(n) or n)
            local w = 21 + Width(b.text)
            if used + w <= COIN_ROOM then
                b:SetWidth(w)
                used = used + w + 12
                shown[#shown + 1] = b
            end
        end
    end
    for _, b in ipairs(F.coins) do b:Hide() end
    for i = #shown, 1, -1 do
        local b, after = shown[i], shown[i + 1]
        b:ClearAllPoints()
        if after then b:SetPoint("RIGHT", after, "LEFT", -12, 0) else b:SetPoint("TOPRIGHT", F.strip, "BOTTOMRIGHT", -12, -7) end
        b:Show()
    end
end

local function BuildCoins()
    F.coins = {}
    for i = 1, COINS do
        local b = CreateFrame("Button", nil, F)
        b:SetSize(40, 20)
        local back = b:CreateTexture(nil, "ARTWORK")
        back:SetSize(18, 18)
        back:SetPoint("RIGHT")
        back:SetColorTexture(0.42, 0.30, 0.16, 1)
        b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.icon:SetSize(16, 16)
        b.icon:SetPoint("CENTER", back, "CENTER")
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.text = Text(b, 12, "text", "RIGHT")
        b.text:SetPoint("RIGHT", back, "LEFT", -4, 0)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            if not pcall(GameTooltip.SetCurrencyByID, GameTooltip, self.id) then GameTooltip:Hide() end
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnClick", function(self)
            local link = IsModifiedClick("CHATLINK") and self.id and Call(C_CurrencyInfo.GetCurrencyLink, self.id, 0)
            if link then HandleModifiedItemClick(link) end
        end)
        b:Hide()
        F.coins[i] = b
    end
    local ear = CreateFrame("Frame")
    pcall(ear.RegisterEvent, ear, "CURRENCY_DISPLAY_UPDATE")
    local waiting
    local function Soon()
        if waiting or not F:IsShown() then return end
        waiting = true
        C_Timer.After(0.1, function()
            waiting = nil
            Coins()
        end)
    end
    ear:SetScript("OnEvent", Soon)
    for _, name in ipairs({ "SetCurrencyBackpack", "SetCurrencyBackpackByID" }) do
        if C_CurrencyInfo and C_CurrencyInfo[name] then hooksecurefunc(C_CurrencyInfo, name, Soon) end
    end
end

local function BuildFooter()
    F.strip = Kit.Strip(F)
    BuildBagBar()
    BuildViews()
    F.Room(F.views[1])
    local act = Kit.Medal(F, F.strip, "clean")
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
    BuildCoins()
end

local TRAY_ROOM = 200
local tray

local function PlaceTray()
    local inside = tray:GetWidth() <= TRAY_ROOM
    if tray.__gonkInside == inside then return end
    tray.__gonkInside = inside
    tray:ClearAllPoints()
    if inside then
        tray:SetPoint("LEFT", F, "BOTTOMLEFT", PAD, 28)
    else
        tray:SetPoint("TOPLEFT", F, "BOTTOMLEFT", PAD, -4)
    end
    tray:SetShowBackground(not inside)
end

local function FindTray()
    for _, host in ipairs({ _G.ContainerFrameCombinedBags or false, _G.ContainerFrame1 or false, UIParent }) do
        for _, f in ipairs(host and { host:GetChildren() } or {}) do
            local ok, found = pcall(function()
                return f.ParentTo_ElvUI and f.UpdateTray and f.SetFrameWidth and f.SetShowBackground and f.IsTrackingAnyItems
            end)
            if ok and found then return f end
        end
    end
end

local function Fill() if tray:IsTrackingAnyItems() then tray:UpdateTray() end end

local function Adopt()
    if tray or not ns:IsAddOnEnabled("Plumber") then return end
    tray = FindTray()
    if not tray then return end
    tray.isBlizzardBag = false
    tray.UpdateAnchor = function() end
    tray.SetFrameWidth = function(f, w)
        f:SetWidth(w)
        PlaceTray()
    end
    tray.SearchItemByID = function(_, id)
        local name = id and Call(C_Item.GetItemNameByID, id)
        if not name then return end
        F.edit:SetText(F.edit:GetText() == name and "" or name)
    end
    tray:SetParent(F)
    tray:SetFrameStrata(F:GetFrameStrata())
    tray:SetFrameLevel(F.strip:GetFrameLevel() + 5)
    tray:SetClampedToScreen(true)
    if tray.Border then
        tray.Border:ClearAllPoints()
        tray.Border:SetPoint("LEFT", tray, "LEFT", 2, 0)
    end
    PlaceTray()
    tray:HookScript("OnShow", Fill)
    Fill()
end

local function Build()
    F = Kit.Window("GonkastUIBagFrame", W, LIST_TOP + LIST_H + FOOT)
    B.F = F
    BuildHeader()
    BuildTabs()
    BuildList()
    BuildSide()
    BuildLure()
    Kit.OnCarry(Carry)
    BuildFooter()
    F:SetScript("OnShow", function()
        ApplyScale()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_BACKPACK_OPEN or 862)
        Refresh()
        Coins()
        Adopt()
    end)
    F:SetScript("OnHide", function()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_BACKPACK_CLOSE or 863)
        F.edit:ClearFocus()
        wipe(fresh)
        Put(false)
        M.gridH, M.tiers = nil, nil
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
    local attic = CreateFrame("Frame", nil, UIParent)
    attic:Hide()
    if _G.ContainerFrameCombinedBags then blizzard[1] = _G.ContainerFrameCombinedBags end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then blizzard[#blizzard + 1] = f end
    end
    for _, f in ipairs(blizzard) do f:SetParent(attic) end
    for _, n in ipairs({ "ToggleAllBags", "OpenAllBags", "CloseAllBags", "ToggleBackpack", "OpenBackpack",
                         "CloseBackpack", "ToggleBag", "OpenBag", "CloseBag", "ToggleBackpack_Combined" }) do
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
            local ci = Peek(todo[at][1], todo[at][2])
            if ci then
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
    for _, win in ipairs(Kit.windows) do if win.Reset then win.Reset() end end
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

M.kit = setmetatable({
    W = W, FOOT = FOOT, BAG = BAG, GOLD = GOLD, QUALITY = QUALITY,
    Call = Call, ItemInfo = ItemInfo, ItemInstant = ItemInstant, Width = Width, Money = Money, CoinFile = CoinFile,
    IsFavorite = IsFavorite, TipBeside = TipBeside,
    Beside = Beside, ApplyScale = ApplyScale, JunkList = JunkList, SellJunk = SellJunk,
    Collect = Collect, Blocks = Blocks, Flow = Flow, FillCell = FillCell, Lock = Lock, Cooldown = Cooldown,
    BagList = BagList, KEYS = KEYS, SLOTS = SLOTS, LinkLevel = LinkLevel,
    Refresh = function() if F and F:IsShown() then Refresh(true) end end,
}, { __index = Kit })

M.OnEnable = function()
    if F or not (C_Container and C_Container.GetContainerItemInfo) then return end
    Build()
    Stock()
    TakeOver()
    Settle()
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
                         "SKILL_LINES_CHANGED", "SPELLS_CHANGED", "NEW_RECIPE_LEARNED", "TRANSMOG_COLLECTION_UPDATED",
                         "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    local RELEARN = { PLAYER_LEVEL_UP = true, SKILL_LINES_CHANGED = true, SPELLS_CHANGED = true, NEW_RECIPE_LEARNED = true }
    local STOCK = { PLAYER_ENTERING_WORLD = true, PLAYER_REGEN_ENABLED = true, BAG_CONTAINER_UPDATE = true, BAG_UPDATE_DELAYED = true }
    local SOFT = { BAG_UPDATE = true, BAG_UPDATE_DELAYED = true, BAG_NEW_ITEMS_UPDATED = true, PLAYER_MONEY = true }
    local told
    ev:SetScript("OnEvent", function(_, event, bag, slot)
        if event == "GET_ITEM_INFO_RECEIVED" and not Lacking() then return end
        if event == "TRANSMOG_COLLECTION_UPDATED" then wipe(B.looks) end
        if event == "BAG_UPDATE" then
            told = true
            Stale(bag)
            if bag then ready[bag], tally[bag] = nil, nil end
        elseif event == "BAG_UPDATE_DELAYED" then
            if not told then Stale() end
            told = nil
        elseif event == "ITEM_LOCK_CHANGED" then
            if slot or not bag then Stale(bag) end
        elseif event == "BAG_NEW_ITEMS_UPDATED" then
            News()
        elseif event == "PLAYER_ENTERING_WORLD" or event == "BAG_CONTAINER_UPDATE" then
            Stale()
        end
        local made = STOCK[event] and Stock()
        if RELEARN[event] then wipe(redCache) wipe(known) end
        if RELEARN[event] or event == "BAG_CONTAINER_UPDATE" then wipe(ready) wipe(tally) end
        if event == "PLAYER_ENTERING_WORLD" then Settle() elseif event == "BAG_UPDATE_DELAYED" and Settled() then Arrivals() end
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
            Queue(SOFT[event] and not made)
        end
    end)
end
