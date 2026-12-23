local _, ns = ...

local M = ns:NewModule("Loot")
M.label = "Loot"
M.standDowns = { "XLoot" }
M.defaults = { profile = { row = true, hide = true, combat = true, notices = true, rowScale = 0.9, feedScale = 0.9 } }

local C = ns.Canvas
local API = ns.API
local FRAME = "skin/slot_frame"
local GOLD = { 1, 0.82, 0.36 }
local COIN = "Interface\\Icons\\INV_Misc_Coin_02"

local MID, BASE = 960, 893
local CELL, STEP, PER, RISE = 56, 62, 10, 4
local GROW, GROW_SPEED = 0.14, 14
local ENTER, LEAVE = 0.2, 0.6
local AUTO_WAIT, PARADE = 0.6, 1.1
local COMBAT_LIFT, SETTLE = 240, 0.5
local LISTEN = 2

local FEED = { x = 1290, y = 634, w = 360, h = 56 }
local FEED_STEP, FEED_MAX = 64, 6
local FEED_AWAY = { x = -10, y = -220 }
local FEED_CORNERS = { x = -125, y = 0 }
local STRAP_X, STRAP_H = 28, 44
local IN, HOLD, OUT = 0.15, 4, 0.8

local function Sample(icon, name, kind, quality, count)
    return { icon = "Interface\\Icons\\" .. icon, name = name, kind = kind, count = count or 1, color = C.QUALITY[quality] or GOLD }
end
local SAMPLES = {
    Sample("INV_Misc_Coin_02", "2 Gold 14 Silver", "Money"),
    Sample("INV_Jewelry_Ring_03", "Band of the Last Ember", "Finger", 4),
    Sample("INV_Axe_09", "Emberfang Axe", "Two-Hand", 3),
    Sample("INV_Misc_Key_04", "Old Gate Key", "Quest item"),
    Sample("INV_Fabric_Linen_01", "Linen Cloth", "Tradeskill", 1, 4),
    Sample("INV_Potion_51", "Healing Potion", "Consumable", 1, 2),
}

local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e, f, g, h, i = pcall(fn, ...)
    if ok then return a, b, c, d, e, f, g, h, i end
end

local function Instant(link) return Call((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, link) end
local function Kit() return ns:GetModule("Options").Kit end
local function Quality(link)
    local _, _, q = Call((C_Item and C_Item.GetItemInfo) or GetItemInfo, link)
    return q
end

local running

M.HasPlumber = function() return ns:IsAddOnEnabled("Plumber") and type(_G.PlumberDB) == "table" end

M.Taken = function()
    if not M.HasPlumber() then return false end
    if running ~= nil then return running end
    return _G.PlumberDB.LootUI == true
end

M.Window = function(self)
    if M.HasPlumber() and _G.PlumberDB.LootUI == true then return "plumber" end
    return self.db.profile.row and "row" or "game"
end

M.SetWindow = function(self, v)
    if M.HasPlumber() then
        if running == nil then running = _G.PlumberDB.LootUI == true end
        _G.PlumberDB.LootUI = v == "plumber"
    end
    if v ~= "plumber" then self.db.profile.row = v == "row" end
    self:Claim()
end

local function Master()
    local method, party, raid = Call((C_PartyInfo and C_PartyInfo.GetLootMethod) or _G.GetLootMethod)
    local master = Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter
    if method == nil or (method ~= master and method ~= "master") then return false end
    return party == 0 or (raid ~= nil and UnitIsUnit("raid" .. raid, "player")) or false
end

local OTHERS = { "LootFrame", "ConsolePortLootFrame" }
local OPENERS = { "LOOT_OPENED", "LOOT_CLOSED" }

M.Claim = function(self)
    if M.Taken() then self.mine = false return end
    self.mine = self.db.profile.row and not Master()
    self.muted = self.muted or {}
    for _, n in ipairs(OTHERS) do
        local f = _G[n]
        if f and f.IsEventRegistered then
            if self.mine and f:IsEventRegistered("LOOT_OPENED") then
                self.muted[f] = true
                for _, e in ipairs(OPENERS) do f:UnregisterEvent(e) end
            elseif not self.mine and self.muted[f] then
                self.muted[f] = nil
                for _, e in ipairs(OPENERS) do f:RegisterEvent(e) end
            end
        end
    end
end

local function Read(slot)
    if not LootSlotHasItem(slot) then return end
    local icon, name, count, currency, quality, locked, isQuest, questID = GetLootSlotInfo(slot)
    if not icon then return end
    local kind = GetLootSlotType and GetLootSlotType(slot)
    local link = GetLootSlotLink(slot)
    local it = { slot = slot, icon = icon, count = count or 1, locked = locked, link = link, currency = currency,
                 name = tostring(name or ""):gsub("\n", " "), color = C.QUALITY[quality or 1] or C.QUALITY[1] }
    if kind == 2 then
        it.kind, it.color, it.count = _G.MONEY or "Money", GOLD, 1
    elseif isQuest or questID then
        it.kind, it.color = _G.ITEM_BIND_QUEST or "Quest item", GOLD
    elseif currency then
        it.kind = _G.CURRENCY or "Currency"
    elseif link then
        local _, _, sub, equip, _, class = Instant(link)
        local worn = class == 4 and equip and equip ~= "" and _G[equip]
        it.kind = worn or sub or ""
    end
    return it
end

local function Take(b)
    if not M.open then return end
    if b.it.link and IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick and HandleModifiedItemClick(b.it.link) then return end
    LootSlot(b.it.slot)
end

local function TakeAll()
    for i = GetNumLootItems(), 1, -1 do
        if LootSlotHasItem(i) then LootSlot(i) end
    end
end

local function Point(self, b)
    self.at = b
    local it = b and b.it
    self.name:SetText(it and it.name or "")
    self.kind:SetText(it and it.kind or "")
    if it then self.name:SetTextColor(it.color[1], it.color[2], it.color[3]) end
end

local function Near(v, want, k)
    v = v + (want - v) * k
    return math.abs(want - v) < 0.01 and want or v
end

local function Lively(self, dt)
    local k = math.min(1, dt * GROW_SPEED)
    for _, b in ipairs(self.cells) do
        local big, up = b.over and 1 or 0, b == self.at and 1 or 0
        if b:IsShown() and (b.big ~= big or b.up ~= up) then
            b.big, b.up = Near(b.big, big, k), Near(b.up, up, k)
            local s = 1 + GROW * b.big
            b.body:SetScale(s)
            b.body:SetPoint("CENTER", b, "CENTER", 0, RISE * b.up / s)
        end
    end
end

local function Tip(b)
    if not M.open then return end
    GameTooltip_SetDefaultAnchor(GameTooltip, b)
    if b.it.currency and GameTooltip.SetLootCurrency then
        pcall(GameTooltip.SetLootCurrency, GameTooltip, b.it.slot)
    elseif b.it.link then
        pcall(GameTooltip.SetLootItem, GameTooltip, b.it.slot)
    else
        GameTooltip:Hide()
        return
    end
    GameTooltip:Show()
end

local function Cell(self, i)
    local b = self.cells[i]
    if b then return b end
    b = CreateFrame("Button", nil, self.frame)
    b:SetSize(CELL, CELL)
    b.big, b.up = 0, 0
    b.body = CreateFrame("Frame", nil, b)
    b.body:SetSize(CELL, CELL)
    b.body:SetPoint("CENTER")
    b.edge, b.icon, b.art = C.Slot(b.body, CELL, "ARTWORK")
    b.edge:SetPoint("CENTER", b.body, "CENTER")
    C.Shadow(b.body, b.art, FRAME)
    b.count = b.body:CreateFontString(nil, "OVERLAY")
    C.StyleText(b.count, 14)
    b.count:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -2, 2)
    b:SetScript("OnClick", Take)
    b:SetScript("OnEnter", function() b.over = true Point(self, b) Tip(b) end)
    b:SetScript("OnLeave", function() b.over = false GameTooltip:Hide() end)
    b:SetScript("OnHide", function() b.over = false end)
    self.cells[i] = b
    return b
end

local function FreeSlots()
    local free = C_Container and C_Container.GetContainerNumFreeSlots or _G.GetContainerNumFreeSlots
    local n = 0
    for bag = 0, NUM_BAG_SLOTS or 4 do n = n + (Call(free, bag) or 0) end
    return n
end

M.Fit = function(self)
    local p, f, g = self.db.profile, self.frame, self.feed
    f:SetScale(p.rowScale)
    f:ClearAllPoints()
    local at = C.Layout()
    local lift = self.lift and (at == "split" or at == "classic") and not C.Moved("loot") and COMBAT_LIFT or 0
    f:SetPoint("BOTTOM", f:GetParent(), "TOPLEFT", MID / p.rowScale, -(BASE + 48 - lift) / p.rowScale)
    g:SetScale(p.feedScale)
    g:ClearAllPoints()
    g:SetPoint("BOTTOMRIGHT", g:GetParent(), "TOPLEFT", (FEED.x + FEED.w) / p.feedScale, -(FEED.y + FEED.h) / p.feedScale)
end

M.SetSize = function(self, key, v)
    self.db.profile[key] = v
    self:Fit()
end

M.SetFull = function(self, full)
    self.full = full
    self.all.label:SetText(full and "Leave the rest" or "Take all")
end

M.Refresh = function(self)
    self.stale = false
    if not self.keep:IsShown() or self.parade then return end
    local list = {}
    if self.testing then list = SAMPLES else
        for i = 1, GetNumLootItems() do list[#list + 1] = Read(i) end
    end
    if #list == 0 then self.keep:Hide() return end
    self:Fill(list)
end

M.Fill = function(self, list)
    local live = not (self.testing or self.parade)
    local lines = math.ceil(#list / PER)
    for i, it in ipairs(list) do
        local b = Cell(self, i)
        local line = math.ceil(i / PER)
        local n = line < lines and PER or #list - (lines - 1) * PER
        local col = (i - 1) % PER
        b.it = it
        b:EnableMouse(not self.parade)
        b:SetMouseClickEnabled(live)
        b.icon:SetTexture(it.icon)
        b.icon:SetDesaturated(it.locked and true or false)
        b.edge:SetVertexColor(it.color[1], it.color[2], it.color[3])
        b.count:SetText(it.count > 1 and it.count or "")
        b:ClearAllPoints()
        b:SetPoint("TOP", self.frame, "TOP", (col - (n - 1) / 2) * STEP, -41 - (line - 1) * STEP)
        b:Show()
    end
    for i = #list + 1, #self.cells do self.cells[i]:Hide() end
    self.all:EnableMouse(live)
    self.all:SetShown(not self.parade)
    self.frame:SetSize(math.min(#list, PER) * STEP, 41 + lines * STEP + 40)
    if self.parade then Point(self) return end
    local over
    for i = 1, #list do if self.cells[i]:IsMouseOver() then over = self.cells[i] end end
    local at = over or (self.at and self.at:IsShown() and self.at) or self.cells[1]
    Point(self, at)
    if over then Tip(over) else GameTooltip:Hide() end
end

local function Toward(v, want, dt)
    if v < want then return math.min(want, v + dt / ENTER) end
    return math.max(want, v - dt / LEAVE)
end

local function Smooth(t) return t * t * (3 - 2 * t) end

local function Curtain(self)
    local d, f = self.curtain, self.frame
    if self.parade and not self.open and GetTime() >= self.parade then self.parade = nil end
    local kept = self.keep:IsShown()
    local open = kept or self.parade ~= nil
    if d.row ~= (open and 1 or 0) then
        d.row = Toward(d.row, open and 1 or 0, d.dt)
        f:SetAlpha(Smooth(d.row))
    end
    if not open and d.row == 0 then f:Hide() end
    local want = kept and self.db.profile.hide and not InCombatLockdown() and 1 or 0
    if d.v == want then
        if want == 0 and not f:IsShown() then d:Hide() end
        return
    end
    d.v = Toward(d.v, want, d.dt)
    local fader = ns:GetModule("Fader", true)
    if fader and fader.SetLoot then fader:SetLoot(Smooth(d.v)) end
end

local function BuildRow(self)
    local f = CreateFrame("Frame", "GonkastUILootRow", C.Group("LootGroup", "BOTTOM", "HIGH"))
    self.frame, self.cells = f, {}
    f:SetSize(480, 172)
    self.name = f:CreateFontString(nil, "OVERLAY")
    C.StyleText(self.name, 17)
    self.name:SetPoint("TOP", f, "TOP", 0, 0)
    self.kind = f:CreateFontString(nil, "OVERLAY")
    C.StyleText(self.kind, 13)
    C.Paint(self.kind, "text")
    self.kind:SetPoint("TOP", self.name, "BOTTOM", 0, -2)
    self.all = Kit().ActionButton(f, "Take all", false, 137)
    self.all:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
    self.all:SetScript("OnClick", function()
        if self.full then self.keep:Hide() return end
        if self.open then
            self.hold = GetTime() + SETTLE
            TakeAll()
        end
    end)
    f:Hide()
    f:SetScript("OnHide", function() self.at = nil end)
    local keep = CreateFrame("Frame", nil, f:GetParent())
    self.keep = keep
    keep:SetAllPoints(f)
    keep:Hide()
    keep:SetScript("OnHide", function()
        GameTooltip:Hide()
        if self.testing then self:EndTest() end
        if self.open then
            self.open = false
            CloseLoot()
        end
    end)
    ns.EscClose(keep)
    if ns.Pad then ns.Pad.Window(f) end
    self.curtain = CreateFrame("Frame")
    self.curtain.v, self.curtain.row = 0, 0
    self.curtain:Hide()
    self.curtain:SetScript("OnUpdate", function(d, el)
        d.dt = el
        if self.stale and GetTime() >= (self.hold or 0) then self:Refresh() end
        Lively(self, el)
        Curtain(self)
    end)
end

M.ShowRow = function(self)
    if not (self.open and self.mine) then return end
    self:SetFull(self.full or false)
    self:OpenRow()
end

M.OpenRow = function(self)
    self.parade = nil
    self:Fit()
    self.keep:Show()
    self:Refresh()
    if not self.keep:IsShown() then return end
    self:Reveal()
end

M.Reveal = function(self)
    self.frame:SetAlpha(Smooth(self.curtain.row))
    self.frame:Show()
    self.curtain:Show()
end

M.Parade = function(self)
    local list = {}
    for i = 1, GetNumLootItems() do list[#list + 1] = Read(i) end
    if #list == 0 then return end
    self.parade = GetTime() + PARADE
    self:Fit()
    self:Fill(list)
    self:Reveal()
end

local function FeedRow(self)
    local r = CreateFrame("Frame", nil, self.feed)
    r:SetSize(FEED.w, FEED.h)
    local strap = Kit().Strap(r, FEED.w - STRAP_X, STRAP_H)
    strap:SetPoint("LEFT", r, "LEFT", STRAP_X, 0)
    strap.on(false)
    strap:EnableMouse(false)
    r.top = CreateFrame("Frame", nil, r)
    r.top:SetAllPoints(r)
    r.top:SetFrameLevel(strap:GetFrameLevel() + 1)
    r.edge, r.icon, r.art = C.Slot(r.top, FEED.h, "ARTWORK")
    r.edge:SetPoint("CENTER", r.top, "LEFT", FEED.h / 2, 0)
    C.Shadow(r.top, r.art, FRAME)
    r.text = r.top:CreateFontString(nil, "OVERLAY")
    C.StyleText(r.text, 17)
    r.text:SetWordWrap(false)
    r.text:SetJustifyH("LEFT")
    r.text:SetPoint("LEFT", r, "LEFT", FEED.h + 12, 0)
    r.text:SetWidth(FEED.w - FEED.h - 34)
    return r
end

local function BuildFeed(self)
    local away = C.Layout() == "corners" and FEED_CORNERS or FEED_AWAY
    FEED.x, FEED.y = FEED.x + away.x, FEED.y + away.y
    C.Rebase("lootfeed", away.x, away.y)
    local f = CreateFrame("Frame", "GonkastUILootFeed", C.Group("LootFeedGroup", "RIGHT", "HIGH"))
    self.feed, self.live, self.spare = f, {}, {}
    f:SetSize(FEED.w, (FEED_MAX - 1) * FEED_STEP + FEED.h)
    f:EnableMouse(false)
    f:Hide()
    f:SetScript("OnUpdate", function(_, el)
        local n = #self.live
        for i = n, 1, -1 do
            local r = self.live[i]
            r.t = r.t + el
            if self.testing then r.t = math.min(r.t, IN) end
            r.y = r.y + ((n - i) * FEED_STEP - r.y) * math.min(1, el * 14)
            r:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, r.y)
            local a = r.t < IN and r.t / IN or 1 - (r.t - IN - HOLD) / OUT
            r:SetAlpha(math.max(0, math.min(1, a)))
            if a <= 0 and r.t > IN then
                table.remove(self.live, i)
                r:Hide()
                self.spare[#self.spare + 1] = r
            end
        end
        if #self.live == 0 then f:Hide() end
    end)
end

local function Words(r)
    if r.key == "money" then
        local coins = (C_CurrencyInfo and C_CurrencyInfo.GetCoinText) or _G.GetCoinText
        return Call(coins, r.count, " ") or tostring(r.count)
    end
    return r.count > 1 and r.name .. " x" .. r.count or r.name
end

M.Notice = function(self, key, icon, name, count, color)
    local r
    for _, o in ipairs(self.live) do
        if o.key == key and o.t < IN + HOLD then r = o end
    end
    if r then
        r.count, r.t = r.count + count, IN
    else
        if #self.live >= FEED_MAX then
            r = table.remove(self.live, 1)
        else
            r = table.remove(self.spare) or FeedRow(self)
        end
        r.key, r.name, r.count, r.t, r.y = key, name, count, 0, 0
        self.live[#self.live + 1] = r
        r:SetAlpha(0)
        r:Show()
    end
    r.icon:SetTexture(icon)
    r.edge:SetVertexColor(color[1], color[2], color[3])
    r.text:SetText(Words(r))
    r.text:SetTextColor(color[1], color[2], color[3])
    self.feed:Show()
end

local function Strata(self, name)
    self.frame:GetParent():SetFrameStrata(name)
    self.feed:GetParent():SetFrameStrata(name)
end

M.EndTest = function(self)
    self.testing = false
    for _, r in ipairs(self.live) do r.t = IN + HOLD end
    Strata(self, "HIGH")
end

M.Test = function(self, on)
    if on == nil then on = not self.testing end
    if not on then
        if self.testing then self.keep:Hide() end
        return
    end
    if self.testing or self.open or self.parade or InCombatLockdown() then return end
    self.lift = false
    self.testing = true
    Strata(self, "FULLSCREEN_DIALOG")
    self:SetFull(false)
    self:OpenRow()
    for i = 1, 4 do
        local it = SAMPLES[i == 4 and 5 or i]
        self:Notice("test" .. i, it.icon, it.name, it.count, it.color)
    end
end

local function Listening(self)
    if M.Taken() or not self.db.profile.notices then return false end
    return self.session or GetTime() < (self.listenUntil or 0)
end

local function Mine(name, guid)
    if API.IsSecret(guid) or API.IsSecret(name) then return false end
    if guid and guid ~= "" then return guid == UnitGUID("player") end
    return name == UnitName("player")
end

local function Heard(self, event, text, _, _, _, name, ...)
    if not API.IsSafeString(text) or not Listening(self) then return end
    local link, label, tail = text:match("|H(%a+:.-)|h%[(.+)%]|h(.*)$")
    if not link then return end
    local count = tonumber((tail:match("x(%d+)"))) or 1
    if event == "CHAT_MSG_CURRENCY" then
        local id = tonumber(link:match("^currency:(%d+)"))
        local info = id and Call(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, id)
        if info then self:Notice(link:match("^%a+:%d+"), info.iconFileID, label, count, C.QUALITY[info.quality or 1] or C.QUALITY[1]) end
        return
    end
    if not link:find("^item:") or not Mine(name, (select(7, ...))) then return end
    local id, _, _, _, icon, class = Instant(link)
    if not id then return end
    local color = class == 12 and GOLD or C.QUALITY[Quality(link) or self.seen and self.seen[id] or 1] or C.QUALITY[1]
    self:Notice("item:" .. id .. ":" .. label, icon, label, count, color)
end

local function Note(self)
    if not self.session and not (self.money and GetTime() < (self.listenUntil or 0)) then self.money = GetMoney() end
    self.session = true
    self.seen = self.seen or {}
    for i = 1, GetNumLootItems() do
        local link = GetLootSlotLink(i)
        local _, _, _, _, quality = GetLootSlotInfo(i)
        local id = link and link:find("item:", 1, true) and Instant(link)
        if id then self.seen[id] = quality end
    end
end

local EVENTS = {}

EVENTS.LOOT_READY = function(self)
    self:Claim()
    Note(self)
end

EVENTS.LOOT_OPENED = function(self, auto, fromItem)
    self:Test(false)
    self:Claim()
    Note(self)
    if not self.mine then return end
    self.open = true
    if SOUNDKIT then
        if IsFishingLoot and IsFishingLoot() then
            PlaySound(SOUNDKIT.FISHING_REEL_IN)
        elseif fromItem then
            PlaySound(SOUNDKIT.UI_CONTAINER_ITEM_OPEN)
        end
    end
    local sweep = self.db.profile.combat and InCombatLockdown()
    self.lift = sweep
    if GetNumLootItems() == 0 then
        self.open = false
        CloseLoot()
    elseif sweep or auto == true or auto == 1 then
        self.turn = (self.turn or 0) + 1
        local turn = self.turn
        C_Timer.After(AUTO_WAIT, function() if turn == self.turn then self:ShowRow() end end)
        if sweep then
            self:Parade()
            TakeAll()
        end
    else
        self:ShowRow()
    end
end

EVENTS.LOOT_CLOSED = function(self)
    self.open, self.session, self.seen = false, false, nil
    self.turn = (self.turn or 0) + 1
    self.listenUntil = GetTime() + LISTEN
    self.keep:Hide()
    self.full = false
end

EVENTS.UI_ERROR_MESSAGE = function(self, _, text)
    if self.session and API.IsSafeString(text) and text == _G.ERR_INV_FULL then self:SetFull(true) end
end

EVENTS.PLAYER_REGEN_DISABLED = function(self) self:Test(false) end

EVENTS.BAG_UPDATE_DELAYED = function(self)
    if self.full and self.open and FreeSlots() > 0 then self:SetFull(false) end
end

EVENTS.LOOT_SLOT_CLEARED = function(self) self.stale = true end
EVENTS.LOOT_SLOT_CHANGED = EVENTS.LOOT_SLOT_CLEARED
EVENTS.PLAYER_ENTERING_WORLD = function(self) self:Claim() end
EVENTS.PARTY_LOOT_METHOD_CHANGED = EVENTS.PLAYER_ENTERING_WORLD

EVENTS.PLAYER_MONEY = function(self)
    local now = GetMoney()
    if Listening(self) and self.money and now > self.money then
        self:Notice("money", COIN, "", now - self.money, GOLD)
        self.money = now
    elseif not self.session then
        self.money = nil
    end
end

M.OnEnable = function(self)
    BuildRow(self)
    BuildFeed(self)
    self:Fit()
    local f = CreateFrame("Frame")
    for e in pairs(EVENTS) do pcall(f.RegisterEvent, f, e) end
    f:RegisterEvent("CHAT_MSG_LOOT")
    f:RegisterEvent("CHAT_MSG_CURRENCY")
    f:SetScript("OnEvent", function(_, event, ...)
        if EVENTS[event] then EVENTS[event](self, ...) else Heard(self, event, ...) end
    end)
    self:Claim()
end
