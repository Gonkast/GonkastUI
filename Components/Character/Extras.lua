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

local function Gem(s, top, i, w, square)
    local g = { top:CreateTexture(nil, "OVERLAY", nil, 3), top:CreateTexture(nil, "OVERLAY", nil, 4), top:CreateTexture(nil, "OVERLAY", nil, 5) }
    local tall = w * 0.19
    for k, t in ipairs(g) do
        t:SetTexture(C.SkinFile("fx\\gem"))
        t:SetTexCoord(0, 26 / 32, 0, 1)
        t:SetSize((tall + (k == 1 and 3 or k == 3 and -5 or 0)) * 26 / 32, tall + (k == 1 and 3 or k == 3 and -5 or 0))
        t:Hide()
    end
    g[1]:SetVertexColor(0, 0, 0, 0.9)
    g[3]:SetVertexColor(0.07, 0.05, 0.05)
    g[1]:SetPoint("CENTER", g[2])
    g[3]:SetPoint("CENTER", g[2])
    if square then
        g[2]:SetPoint("CENTER", s.icon, "BOTTOMLEFT", w * ((i - 1) * 0.17 - 0.03), -w * 0.02)
    else
        local a = math.rad(178 + (i - 1) * 28)
        g[2]:SetPoint("CENTER", top, "CENTER", math.cos(a) * w * 0.43, math.sin(a) * s:GetHeight() * 0.43)
    end
    return g
end

X.Slot = function(s, top, w, square)
    s.up = top:CreateTexture(nil, "OVERLAY", nil, 3)
    s.up:SetTexture(ns.Icons.upgrade)
    s.up:SetSize(w * 0.36, w * 0.36)
    s.up:SetPoint("CENTER", s.icon, "TOPRIGHT", -w * 0.1, -w * 0.12)
    s.upBack = Dot(top, w * 0.32, 0, 0, 0, 2)
    s.upBack:SetPoint("CENTER", s.up)
    s.upBack:SetAlpha(0.75)
    s.runeBack = Dot(top, w * 0.3, 0, 0, 0, 2)
    s.runeBack:SetPoint("CENTER", s.icon, "TOPLEFT", w * (square and 0 or 0.08), -w * (square and 0 or 0.1))
    s.runeBack:SetAlpha(0.9)
    s.rune = Dot(top, w * 0.26, 0.62, 0.36, 0.94, 3)
    s.rune:SetPoint("CENTER", s.runeBack)
    s.lack = Dot(top, w * 0.26, RED[1], RED[2], RED[3], 3)
    s.lack:SetPoint("CENTER", s.runeBack)
    s.lackHole = Dot(top, w * 0.18, 0.07, 0.05, 0.05, 4)
    s.lackHole:SetPoint("CENTER", s.runeBack)
    s.strokes = {}
    for i, e in ipairs({ { -0.03, 0, 0.026, 0.15 }, { 0.002, 0.052, 0.034, 0.028 }, { 0.032, 0.026, 0.034, 0.028 }, { 0.056, 0, 0.026, 0.028 } }) do
        local t = top:CreateTexture(nil, "OVERLAY", nil, 4)
        t:SetColorTexture(0.97, 0.92, 1)
        t:SetSize(w * e[3], w * e[4])
        t:SetPoint("CENTER", s.runeBack, "CENTER", w * e[1], w * e[2])
        s.strokes[i] = t
    end
    s.gems = {}
    for i = 1, 3 do s.gems[i] = Gem(s, top, i, w, square) end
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

local GEMS = {
    retail = { [3] = { 1, 0.56, 0.18 }, [5] = { 0.98, 0.26, 0.22 }, [6] = { 0.72, 0.38, 0.98 }, [7] = { 0.30, 0.88, 0.36 }, [8] = { 0.28, 0.60, 1 } },
    forever = { [0] = { 0.98, 0.26, 0.22 }, [1] = { 0.28, 0.60, 1 }, [2] = { 1, 0.86, 0.24 }, [3] = { 0.72, 0.38, 0.98 }, [4] = { 0.30, 0.88, 0.36 }, [5] = { 1, 0.56, 0.18 } },
}

X.Lacks = function(id, link)
    if not link then return end
    local gems, gem, enchant = {}, false, false
    local tints = GEMS[ns.IsForever and "forever" or "retail"]
    local count = C_Item and C_Item.GetItemNumSockets and K.Call(C_Item.GetItemNumSockets, link)
    for i = 1, Safe(count) or 0 do
        local set = K.Call(C_Item.GetItemGemID, link, i)
        if set then gems[i] = tints[select(7, K.ItemInstant(set)) or -1] or P.GOLD else gems[i], gem = false, true end
    end
    local mark = link:match("item:%d+:(%d+)")
    local runed = mark ~= nil and mark ~= "0"
    local bars = ns:GetModule("StatusBars", true)
    local maxed = bars and bars.XPState and select(2, bars.XPState())
    local want = ENCHANTS[ns.IsForever and "forever" or "retail"][id]
    if id == 17 then
        local class = select(6, K.ItemInstant(link))
        local equip = select(4, K.ItemInstant(link))
        want = class == 2 or ns.IsForever and equip == "INVTYPE_SHIELD"
    end
    if maxed == true and want then enchant = not runed end
    return gem and enchant and "No enchant or gem" or gem and "Empty socket" or enchant and "No enchant" or nil, runed, enchant, gems
end

X.Paint = function(s, better, now, max, runed, bare, gems)
    s.up:SetShown(better)
    s.upBack:SetShown(better)
    s.rune:SetShown(runed == true)
    for _, t in ipairs(s.strokes) do t:SetShown(runed == true) end
    s.lack:SetShown(bare == true)
    s.lackHole:SetShown(bare == true)
    s.runeBack:SetShown(runed == true or bare == true)
    for i, g in ipairs(s.gems) do
        local tint = gems and gems[i]
        g[1]:SetShown(tint ~= nil)
        g[2]:SetShown(tint ~= nil)
        g[3]:SetShown(tint == false)
        local c = tint or RED
        if tint ~= nil then g[2]:SetVertexColor(c[1], c[2], c[3]) end
    end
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

X.Compare = function(tip, new, old, fan, now, was)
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
    if fan and now and now ~= (was or 0) then table.insert(list, 1, { "Item level", now - (was or 0) }) end
    for _, e in ipairs(list) do
        local c = e[2] > 0 and GREEN or RED
        local n = e[2] % 1 == 0 and ("%d"):format(e[2]) or ("%.1f"):format(e[2])
        tip:AddDoubleLine(e[1], (e[2] > 0 and "+" or "") .. n, 0.85, 0.76, 0.6, c[1], c[2], c[3])
    end
    if #list == 0 then tip:AddLine("Same attributes", 0.85, 0.76, 0.6) end
    local press = fan and "Right-click" or "Click"
    if fan then tip:AddLine("Click to equip", 1, 0.82, 0) end
    if V.model.TryOn then tip:AddLine(press .. ((V.trying == new or V.loading == new) and " to take it off" or " to try it on"), 0.6, 0.55, 0.45) end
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

local ICON, STEP, MOST, ROWS, FOOT, AIR = 52, 58, 5, 4, 30, 8
local STAGGER, SPREAD, NUDGE = 0.022, 0.16, 26
local fan

local function FanTip(b)
    if not b.item then return end
    local a, z = fan.up and "BOTTOM" or "TOP", fan.up and "TOP" or "BOTTOM"
    local side = fan.way < 0 and "RIGHT" or "LEFT"
    GameTooltip:SetOwner(b, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint(a .. side, fan, z .. side, 0, fan.up and AIR or -AIR)
    pcall(GameTooltip.SetBagItem, GameTooltip, b.item.bag, b.item.slot)
    X.Compare(GameTooltip, b.item.link, fan.worn, true, Safe(b.item.level), fan.level)
end

local function TryIt(b)
    if not (b.item and V.model.TryOn) then return end
    fan.tried = true
    X.Try(b.item.link, function() if GameTooltip:IsOwned(b) then FanTip(b) end end)
    fan.again()
    FanTip(b)
end

local FAN_KEYS = { PAD4 = { says = "Try it on", run = TryIt, when = function() return V.model.TryOn ~= nil end } }

local function FanIcon(i)
    local b = CreateFrame("Button", nil, fan)
    b:SetSize(ICON, ICON)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    local art = CreateFrame("Frame", nil, b)
    art:SetSize(ICON, ICON)
    art:SetPoint("CENTER")
    local halo = art:CreateTexture(nil, "BACKGROUND", nil, -2)
    halo:SetTexture(P.FX .. "soft_light.tga")
    halo:SetVertexColor(P.GOLD[1], P.GOLD[2], P.GOLD[3])
    halo:SetSize(ICON * 1.8, ICON * 1.8)
    halo:SetPoint("CENTER")
    local rim = art:CreateTexture(nil, "BACKGROUND", nil, -1)
    rim:SetColorTexture(P.GOLD[1], P.GOLD[2], P.GOLD[3], 1)
    rim:SetSize(ICON + 5, ICON + 5)
    rim:SetPoint("CENTER")
    b.edge, b.icon = C.Slot(art, ICON, "ARTWORK")
    b.edge:SetPoint("CENTER")
    local top = CreateFrame("Frame", nil, art)
    top:SetAllPoints(art)
    top:SetFrameLevel(art:GetFrameLevel() + 1)
    b.n = K.Text(top, 14, "text", "RIGHT")
    b.n:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT", -6, 6)
    b.up = top:CreateTexture(nil, "OVERLAY")
    b.up:SetTexture(ns.Icons.upgrade)
    b.up:SetSize(20, 20)
    b.up:SetPoint("CENTER", art, "TOPRIGHT", -8, -8)
    b.art = art
    C.Feel(b, function(at, push)
        art:SetScale(1 + 0.1 * at - 0.14 * push)
        halo:SetAlpha(0.8 * at)
        rim:SetAlpha(at)
    end)
    halo:SetAlpha(0)
    rim:SetAlpha(0)
    b:HookScript("OnEnter", FanTip)
    b:HookScript("OnLeave", P.NoTip)
    b:SetScript("OnClick", function(self, button)
        local it = self.item
        if not it then return end
        if IsModifiedClick() then return HandleModifiedItemClick(it.link) end
        if button == "RightButton" then return TryIt(self) end
        if fan.equip(it) then X.FanShut(true) end
    end)
    b:SetScript("OnDragStart", function(self)
        local it = self.item
        if it and not it.locked then C_Container.PickupContainerItem(it.bag, it.slot) end
    end)
    b.padKeys = FAN_KEYS
    fan.icons[i] = b
    return b
end

local function BuildFan(again, equip, details)
    fan = CreateFrame("Frame", nil, V)
    fan:Hide()
    fan:EnableMouse(true)
    fan:EnableMouseWheel(true)
    fan:SetClampedToScreen(true)
    if ns.Pad then ns.Pad.Pass(fan) end
    fan.icons, fan.again, fan.equip = {}, again, equip
    fan.shade = fan:CreateTexture(nil, "BACKGROUND", nil, -8)
    fan.shade:SetTexture(P.FX .. "soft_disc.tga")
    fan.shade:SetPoint("TOPLEFT", fan, "TOPLEFT", -34, 30)
    fan.shade:SetPoint("BOTTOMRIGHT", fan, "BOTTOMRIGHT", 34, -30)
    fan.none = K.Text(fan, 14, "text")
    fan.none:SetText("Nothing else for this slot")
    fan.many = K.Text(fan, 12, "sub")
    if details then
        local b = K.ArtButton(fan, "action_btn_secondary", 84, 24)
        b.label = K.Text(b, 12, "text", "CENTER")
        b.label:SetPoint("CENTER")
        b.label:SetText("Details")
        b:SetScript("OnClick", function()
            X.FanShut()
            details()
        end)
        fan.more = b
    end
    fan:SetScript("OnMouseWheel", function(_, d)
        local last = math.max(0, math.ceil(#fan.list / fan.cols) - ROWS)
        local to = math.max(0, math.min(last, fan.page - d))
        if to == fan.page then return end
        fan.page = to
        X.FanPaint()
        for _, b in ipairs(fan.icons) do if b:IsShown() and b:IsMouseOver() then FanTip(b) end end
    end)
    fan:SetScript("OnEvent", function()
        if fan:IsMouseOver() or fan.slot and fan.slot.over:IsMouseOver() then return end
        X.FanShut()
    end)
    V.fan = fan
end

X.FanOn = function() return fan and fan:IsShown() and fan.slot.id or nil end

X.FanShut = function(back)
    if not (fan and fan:IsShown()) then return end
    fan:Hide()
    fan:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    P.NoTip()
    if fan.tried then
        fan.tried = nil
        X.Undress()
        fan.again()
    end
    if back and ns.Pad and ns.Pad.Move then ns.Pad.Move(fan.slot.real) end
end

local function FanStep()
    local last = 0
    for i, b in ipairs(fan.icons) do
        if b:IsShown() then
            local t = math.max(0, math.min(1, (fan.age - (i - 1) * STAGGER) / SPREAD))
            local e = 1 - (1 - t) ^ 3
            b.art:SetAlpha(e * (b.item and b.item.locked and 0.4 or 1))
            b.art:SetPoint("CENTER", b, "CENTER", -fan.way * NUDGE * (1 - e), fan.way == 0 and (fan.up and -NUDGE or NUDGE) * (1 - e) or 0)
            last = math.max(last, t < 1 and 1 or 0)
        end
    end
    fan.shade:SetAlpha(0.7 * math.min(1, fan.age / SPREAD))
    if last == 0 and fan.age > SPREAD then fan.age = nil end
end

X.FanStep = function(el)
    if not (fan and fan.age and fan:IsShown()) then return end
    fan.age = fan.age + el
    FanStep()
end

X.FanPaint = function()
    local n, cols = #fan.list, fan.cols
    local rows = math.min(ROWS, math.ceil(n / cols))
    local foot = fan.more or n > ROWS * cols
    local row = math.min(cols, n) * STEP - (STEP - ICON)
    local wide = math.max(n == 0 and Safe(fan.none:GetStringWidth()) or row, fan.more and 84 or 0)
    local body = n == 0 and 24 or rows * STEP - (STEP - ICON)
    local tall = body + (foot and FOOT or 0)
    fan:SetSize(wide, tall)
    for i = 1, math.max(#fan.icons, rows * cols) do
        local it = i <= rows * cols and fan.list[fan.page * cols + i] or nil
        local b = fan.icons[i] or it and FanIcon(i)
        if b then
            b.item = it
            b:SetShown(it ~= nil)
        end
        if it then
            local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
            local x = fan.way < 0 and wide - ICON - c * STEP or c * STEP + (fan.way == 0 and (wide - row) / 2 or 0)
            b:SetPoint("BOTTOMLEFT", fan, "BOTTOMLEFT", x, fan.up and r * STEP or tall - ICON - r * STEP)
            b.icon:SetTexture(it.icon)
            b.icon:SetDesaturated(it.locked and true or false)
            K.EdgeColor(b.edge, it.quality)
            local level = Safe(it.level)
            local better = (level or 0) > (fan.level or 0)
            b.n:SetText(level and level > 1 and level or "")
            if better then b.n:SetTextColor(GREEN[1], GREEN[2], GREEN[3]) else C.Paint(b.n, "text") end
            b.up:SetShown(better and it.up and true or false)
        end
    end
    local side = fan.way < 0 and "RIGHT" or "LEFT"
    local edge, y = (fan.up and "TOP" or "BOTTOM") .. (fan.way == 0 and "" or side), 0
    fan.none:SetShown(n == 0)
    fan.none:ClearAllPoints()
    fan.none:SetPoint((fan.up and "BOTTOM" or "TOP") .. (fan.way == 0 and "" or side), fan, (fan.up and "BOTTOM" or "TOP") .. (fan.way == 0 and "" or side), 0, fan.up and 4 or -4)
    fan.many:SetText(n > ROWS * cols and (fan.page * cols + 1) .. "-" .. math.min(n, (fan.page + ROWS) * cols) .. " of " .. n or "")
    fan.many:ClearAllPoints()
    if fan.more then
        fan.more:ClearAllPoints()
        fan.more:SetPoint(edge, fan, edge, 0, y)
        fan.many:SetPoint(side, fan.more, fan.way < 0 and "LEFT" or "RIGHT", fan.way < 0 and -8 or 8, 0)
    else
        fan.many:SetPoint(edge, fan, edge, 0, y)
    end
end

local function FanPlace(s, way)
    local k = UIParent:GetEffectiveScale() / V:GetEffectiveScale()
    local screenW, screenH = UIParent:GetWidth() * k, UIParent:GetHeight() * k
    local left, right, top, low = s:GetLeft() or 0, s:GetRight() or 0, s:GetTop() or 0, s:GetBottom() or 0
    local n = #fan.list
    local need = math.max(n == 0 and 190 or ICON, fan.more and 84 or 0)
    local function Cols(dir)
        local room = (dir < 0 and left or screenW - right) - AIR
        return room >= need and math.min(MOST, math.max(1, math.floor((room + STEP - ICON) / STEP))) or 0
    end
    fan.up = (top + low) / 2 < screenH * 0.42
    fan:ClearAllPoints()
    if way == 0 then
        fan.cols = MOST
        fan:SetPoint(fan.up and "BOTTOM" or "TOP", s, fan.up and "TOP" or "BOTTOM", 0, fan.up and AIR or -AIR)
    else
        local cols = Cols(way)
        if cols * ROWS < math.min(n, 2 * ROWS) or cols == 0 then
            local other = Cols(-way)
            if other > cols then way, cols = -way, other end
        end
        fan.cols = math.max(1, cols)
        local a, off = fan.up and "BOTTOM" or "TOP", (ICON - s:GetHeight()) / 2
        if n == 0 then off = -s:GetHeight() / 2 + 12 end
        fan:SetPoint(a .. (way < 0 and "RIGHT" or "LEFT"), s, a .. (way < 0 and "LEFT" or "RIGHT"), way * AIR, fan.up and -off or off)
    end
    fan.way = way
end

X.Fan = function(s, way, list, level, worn)
    X.FanShut()
    fan.slot, fan.list, fan.level, fan.worn, fan.page, fan.want = s, list, level, worn, 0, way
    fan:SetFrameLevel(V:GetFrameLevel() + 120)
    FanPlace(s, way)
    X.FanPaint()
    fan.age = 0
    FanStep()
    fan:Show()
    fan:RegisterEvent("GLOBAL_MOUSE_DOWN")
    local first = #list > 0 and fan.icons[1] or fan.more
    if first and ns.Pad and ns.Pad.Move then
        C_Timer.After(0, function() if fan:IsShown() and fan.slot == s then ns.Pad.Move(first) end end)
    end
end

X.FanKeep = function(id, level, worn)
    if X.FanOn() == nil then return end
    if fan.slot.id ~= id then return X.FanShut() end
    fan.level, fan.worn = level, worn
    fan.page = math.max(0, math.min(fan.page, math.ceil(#fan.list / fan.cols) - ROWS))
    FanPlace(fan.slot, fan.want)
    X.FanPaint()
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
    ns.Pad.Menu(owner, function(_, root)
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

X.Bind = function(view, kit, Drag, flat, again, equip, details)
    V, K = view, kit
    BuildFan(again, equip, details)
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
        ns.Pad.Menu(self, function(_, root)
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
