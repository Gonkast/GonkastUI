local _, ns = ...

local M = ns:GetModule("Loot")
local C = ns.Canvas
local API = ns.API

local K, W, H, GAP, MOST = 0.8, 586, 88, 16, 4
local BAR = { x = 92, y = 28, w = 314, h = 35 }
local ICON = { x = 16, y = 15, w = 56, h = 57 }
local RIM, WELL = 0.7, 78
local SHADE, INNER = 0.4, 0.55
local HEX, HEX_X, HEX_Y, HEX_STEP = 48, 436, 20, 50
local FADE, SAID, TRIES, LATE = 0.25, 1.6, 20, 2
local DIM = 0.62
local LOOK, WON, PATIENCE, LINES = 0.3, 4, 15, 14
local PASS, NEED, GREED, MOG = 0, 1, 2, 4
local WORDS = { [PASS] = "Pass", [NEED] = "Need", [GREED] = "Greed", [MOG] = "Transmog" }
local ART = { [PASS] = "pass", [NEED] = "need", [GREED] = "greed", [MOG] = "transmog" }
local SAMPLES = {
    { icon = "INV_Sword_39", name = "Blade of the Ashen Vow", quality = 4, level = 63, kind = "Sword", bop = true, need = true, greed = true, time = 58 },
    { icon = "INV_Jewelry_Ring_03", name = "Band of the Last Ember", quality = 3, level = 58, kind = "Finger", need = false, greed = true, time = 41, why = "Your class cannot use this item." },
}

local KINDS = { "need", "transmog", "greed", "pass", "waiting" }
local KIND_WORDS = { need = "Need", transmog = "Transmog", greed = "Greed", pass = "Pass", waiting = "Choosing" }
local RANK = { need = 1, transmog = 2, greed = 3, pass = 4, waiting = 5 }
local function SamplePicks()
    return { players = {
        { name = "Aldric", class = "PALADIN", kind = "need", roll = 87 },
        { name = "Bryn", class = "DRUID", kind = "need", roll = 42 },
        { name = "Caelum", class = "MAGE", kind = "greed", roll = 65 },
        { name = "Dorna", class = "SHAMAN", kind = "waiting" },
    } }
end

local cards, order, spare = {}, {}, {}
local hider = CreateFrame("Frame")
hider:Hide()

local function Good(ok, ...)
    if ok then return ... end
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return end
    return Good(pcall(fn, ...))
end

M.HasNeed = function() return ns:IsAddOnEnabled("Need") and _G.NeedAnchor ~= nil end

M.RollWindow = function(self)
    local v = self.db.profile.rolls
    if v == "need" and not M.HasNeed() then v = nil end
    return v or (M.HasNeed() and "need" or "gonkast")
end

local function Pads()
    local u = _G.InputUtil
    if not (u and u.IsGamepadUIEnabled) then return false end
    local ok, on = pcall(u.IsGamepadUIEnabled)
    return ok and on == true
end

local function Ours(self) return self.rolls ~= nil and self:RollWindow() == "gonkast" and not Pads() end

local muted = {}
local function Quiet(f, list)
    if f:IsMouseEnabled() then
        list[#list + 1] = f
        f:EnableMouse(false)
    end
    for _, child in ipairs({ f:GetChildren() }) do Quiet(child, list) end
end

local function Mute(f, on)
    if on then
        local list = muted[f] or {}
        muted[f] = list
        f:SetAlpha(0)
        Quiet(f, list)
    elseif muted[f] then
        for _, r in ipairs(muted[f]) do r:EnableMouse(true) end
        muted[f] = nil
        f:SetAlpha(1)
    end
end

local function Silence(self)
    local ours = Ours(self)
    for i = 1, MOST do
        local f = _G["GroupLootFrame" .. i]
        if f then
            Mute(f, ours)
        end
    end
    if _G.GroupLootContainer then Mute(_G.GroupLootContainer, ours) end
    local need = _G.NeedAnchor
    if need and M.HasNeed() then
        if ours and not self.needHome then
            self.needHome = need:GetParent()
            need:SetParent(hider)
        elseif not ours and self.needHome then
            need:SetParent(self.needHome)
            self.needHome = nil
        end
    end
end

local function Place(self)
    local root, a = C.Root(), self.rolls
    local k = a:GetEffectiveScale() / root:GetEffectiveScale()
    local top, bottom = root:GetTop(), a:GetBottom()
    local down = top and bottom and top / k - bottom < (H + GAP) * K * self.RollFit() * MOST
    local n, room = 0, MOST
    for _, id in ipairs(order) do if not cards[id].hold then room = room - 1 end end
    for _, id in ipairs(order) do
        local c = cards[id]
        local fits = n < MOST
        if c.hold then
            fits = fits and room > 0
            room = room - 1
        end
        c:SetScale(K * self.RollFit())
        c:ClearAllPoints()
        if fits then
            local off = n * (H + GAP)
            if down then c:SetPoint("TOPLEFT", a, "TOPLEFT", 0, -off) else c:SetPoint("BOTTOMLEFT", a, "BOTTOMLEFT", 0, off) end
            c:Show()
            n = n + 1
        else
            c:Hide()
        end
    end
end

local function Drop(self, c)
    for i, id in ipairs(order) do
        if id == c.id then table.remove(order, i) break end
    end
    cards[c.id] = nil
    c:Hide()
    spare[#spare + 1] = c
    Place(self)
end

local function Finish(c, text, wait)
    if c.going then
        if text then c.said:SetText(text) end
        return
    end
    c.going, c.hold = wait or 0, nil
    c.time:SetText("")
    for _, b in pairs(c.buttons) do b:Hide() end
    c.said:SetText(text or "")
    GameTooltip:Hide()
end

local function Picks(c)
    if c.drop or c.sample or not M.HasNeed() then return c.drop end
    local drops = type(_G.Need) == "table" and _G.Need.drops
    if type(drops) ~= "table" then return end
    for _, d in ipairs(drops) do
        if d.rollID == c.id and type(d.players) == "table" then
            c.drop = d
            return d
        end
    end
end

local function Mine(p) return Call(_G.Need and _G.Need.IsMe, p) == true end

local function Tinted(p)
    local color = p.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[p.class]
    local name = p.name:match("^[^%s%-]+") or p.name
    return color and color.colorStr and "|c" .. color.colorStr .. name .. "|r" or name
end

local function Outcome(d)
    if d.winner then
        local roll
        for _, p in ipairs(d.players) do if p.winner or p.name == d.winner.name then roll = p.roll end end
        return (Mine(d.winner) and "You win" or Tinted(d.winner)) .. (roll and "  " .. roll or "")
    end
    return d.allPassed and "All passed" or ""
end

local function Summary(c, d)
    local count, parts = {}, {}
    for _, p in ipairs(d.players) do count[p.kind] = (count[p.kind] or 0) + 1 end
    if #d.players == (count.waiting or 0) then return end
    if c.level then parts[1] = c.level end
    for _, k in ipairs(KINDS) do
        if count[k] and (k ~= "waiting" or not d.done) then parts[#parts + 1] = count[k] .. " " .. (k == "waiting" and "choosing" or KIND_WORDS[k]) end
    end
    return table.concat(parts, " · ")
end

local function Look(c)
    local d = Picks(c)
    if not d then return end
    if c.sample and c.hold and GetTime() > c.hold + 2 then
        d.players[1].winner, d.winner, d.done = true, d.players[1], true
        d.players[4].kind = "pass"
    end
    local text = Summary(c, d)
    if text and text ~= c.picks then
        c.picks = text
        c.info:SetText(text)
    end
    if d.done then Finish(c, Outcome(d), WON) end
end

local function Rest(c, text, wait)
    local d = not c.going and Picks(c)
    if not d or d.done then
        Finish(c, text, wait)
        if d then c.said:SetText(Outcome(d)) end
        return
    end
    if not c.hold then
        c.hold = GetTime()
        c.time:SetText("")
        c.bar:SetValue(0)
        for _, b in pairs(c.buttons) do b:Hide() end
        GameTooltip:Hide()
        Place(M)
    end
    if text then c.said:SetText(text) end
end

local function Left(c)
    if c.sample then return c.ends - GetTime() end
    local ms = Call(GetLootRollTimeLeft, c.id)
    return API.IsSafeNumber(ms) and ms / 1000 or 0
end

local function Tick(c, elapsed)
    if c.going then
        c.going = c.going - elapsed
        if c.going <= 0 then
            local v = c:GetAlpha() - elapsed / FADE
            if v <= 0 then return Drop(M, c) end
            c:SetAlpha(v)
        end
        return
    end
    local v = c:GetAlpha()
    if v < 1 then c:SetAlpha(math.min(1, v + elapsed / FADE)) end
    c.look = c.look - elapsed
    if c.look <= 0 then
        c.look = LOOK
        Look(c)
        if c.going then return end
    end
    if c.hold then
        if GetTime() > c.ends + PATIENCE then Finish(c) end
        return
    end
    local left = Left(c)
    c.bar:SetValue(math.max(0, left))
    c.wait = (c.wait or 0) - elapsed
    if c.wait <= 0 then
        c.wait = 0.1
        c.time:SetFormattedText("%d", math.max(0, math.ceil(left)))
    end
    if left > 0 then
        c.late = 0
    else
        c.late = (c.late or 0) + elapsed
        if c.late > LATE then Rest(c) end
    end
end

local function ButtonTip(b)
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:AddLine(WORDS[b.kind], 1, 1, 1)
    if not b.can then GameTooltip:AddLine(b.why or "You cannot pick this for this item.", 1, 0.3, 0.3, true) end
    GameTooltip:Show()
end

local function PickLines(c)
    local d = Picks(c)
    if not d or #d.players == 0 then return end
    local list = {}
    for i, p in ipairs(d.players) do list[i] = p end
    table.sort(list, function(a, b)
        if (a.winner == true) ~= (b.winner == true) then return a.winner == true end
        local x, y = (RANK[a.kind] or 9) + (a.spec == "off" and 0.5 or 0), (RANK[b.kind] or 9) + (b.spec == "off" and 0.5 or 0)
        if x ~= y then return x < y end
        if (a.roll or -1) ~= (b.roll or -1) then return (a.roll or -1) > (b.roll or -1) end
        return a.name < b.name
    end)
    GameTooltip:AddLine(" ")
    for i, p in ipairs(list) do
        if i > LINES then
            GameTooltip:AddLine((#list - LINES) .. " more", 0.7, 0.7, 0.7)
            break
        end
        local word = p.winner and "Won, " .. (KIND_WORDS[p.kind] or "") or KIND_WORDS[p.kind] or ""
        GameTooltip:AddDoubleLine(Tinted(p), word .. (p.roll and "  " .. p.roll or ""), 1, 1, 1, 1, 0.82, 0)
    end
    if c.hold then GameTooltip:AddLine("Right-click to hide this card", 0.7, 0.7, 0.7) end
end

local function ItemTip(b)
    local c = b.card
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    if c.sample then
        GameTooltip:AddLine(c.name:GetText(), 1, 1, 1)
    elseif (c.hold or c.going) and c.link then
        pcall(GameTooltip.SetHyperlink, GameTooltip, c.link)
    else
        pcall(GameTooltip.SetLootRollItem, GameTooltip, c.id)
    end
    PickLines(c)
    GameTooltip:Show()
end

local function Leave() GameTooltip:Hide() end

local function Pick(b)
    local c = b.card
    if not b.can or c.going or c.hold then return end
    c.choice = b.kind
    if c.sample then
        Rest(c, WORDS[b.kind], SAID)
    else
        RollOnLoot(c.id, b.kind)
    end
end

local function HexButton(c, kind, slot)
    local b = CreateFrame("Button", nil, c)
    b:SetSize(HEX, HEX)
    b:SetPoint("TOPLEFT", c, "TOPLEFT", HEX_X + (slot - 1) * HEX_STEP, -HEX_Y)
    b:SetFrameLevel(c:GetFrameLevel() + 4)
    local art = b:CreateTexture(nil, "ARTWORK")
    art:SetSize(HEX, HEX)
    art:SetPoint("CENTER")
    art:SetTexture(ns.Icons[ART[kind]])
    C.IconShadow(b, art, "BACKGROUND")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(b)
    hl:SetTexture(ns.Icons[ART[kind]])
    hl:SetBlendMode("ADD")
    hl:SetVertexColor(1, 1, 1, 0.3)
    b.card, b.kind, b.art = c, kind, art
    b:SetScript("OnClick", Pick)
    b:SetScript("OnEnter", ButtonTip)
    b:SetScript("OnLeave", Leave)
    return b
end

local function Text(parent, size, x, y, w, role)
    local t = parent:CreateFontString(nil, "OVERLAY")
    C.StyleText(t, size)
    if role then C.Paint(t, role) end
    t:SetJustifyH("LEFT")
    t:SetWordWrap(false)
    t:SetPoint("LEFT", parent:GetParent(), "TOPLEFT", x, -y)
    t:SetWidth(w)
    return t
end

local function Build(self)
    local c = CreateFrame("Frame", nil, self.rolls)
    c:SetSize(W, H)
    c:SetScale(K)
    c.edge = c:CreateTexture(nil, "BORDER")
    c.edge:SetPoint("TOPLEFT", c, "TOPLEFT", ICON.x - 1.5, -ICON.y + 1.5)
    c.edge:SetSize(ICON.w + 3, ICON.h + 3)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetPoint("TOPLEFT", c, "TOPLEFT", ICON.x, -ICON.y)
    c.icon:SetSize(ICON.w, ICON.h)
    c.icon:SetTexCoord(0.10, 0.90, 0.07, 0.93)
    local bar = CreateFrame("StatusBar", nil, c)
    bar:SetPoint("TOPLEFT", c, "TOPLEFT", BAR.x, -BAR.y)
    bar:SetSize(BAR.w, BAR.h)
    bar:SetStatusBarTexture(C.SkinTga("castbar_icon_fill"))
    c.bar = bar
    local top = CreateFrame("Frame", nil, c)
    top:SetAllPoints(c)
    top:SetFrameLevel(bar:GetFrameLevel() + 2)
    local frame = c:CreateTexture(nil, "BACKGROUND", nil, -2)
    C.ApplyTexture(frame, "skin/castbar_icon")
    frame:SetPoint("TOPLEFT")
    frame:SetSize(428, 88)
    C.Shadow(c, frame, "skin/castbar_icon", SHADE)
    local inner = C.InnerShadow(top, frame, "skin/castbar_icon", "ARTWORK", 1)
    if inner then inner:SetAlpha(inner:GetAlpha() * INNER) end
    local well = c:CreateTexture(nil, "ARTWORK")
    well:SetPoint("CENTER", c.icon, "CENTER")
    well:SetSize(WELL, WELL)
    C.InnerShadow(c, well, "skin/slot_frame", "ARTWORK", 3)
    c.name = Text(top, 17, 104, 45, 250)
    c.time = Text(top, 16, 362, 45, 40)
    c.info = C.Names(Text(top, 14, 100, 88, 330, "sub"))
    c.said = Text(top, 17, HEX_X + 4, HEX_Y + HEX / 2, 150, "title")
    c.count = Text(top, 14, ICON.x + 4, ICON.y + ICON.h - 10, ICON.w - 8)
    c.count:SetJustifyH("RIGHT")
    local over = CreateFrame("Button", nil, c)
    over:SetPoint("TOPLEFT", c, "TOPLEFT", ICON.x, -ICON.y)
    over:SetSize(ICON.w, ICON.h)
    over:SetFrameLevel(c:GetFrameLevel() + 4)
    over.card = c
    over:SetScript("OnEnter", ItemTip)
    over:SetScript("OnLeave", Leave)
    over:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    over:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            if c.hold then Finish(c) end
            return
        end
        local link = c.link
        if link and IsModifiedClick() then HandleModifiedItemClick(link) end
    end)
    c.over = over
    c.buttons = { [NEED] = HexButton(c, NEED, 1), [GREED] = HexButton(c, GREED, 2), [MOG] = HexButton(c, MOG, 2), [PASS] = HexButton(c, PASS, 3) }
    c:SetScript("OnUpdate", Tick)
    return c
end

local function Allow(b, can, why)
    b.can, b.why = can and true or false, why
    b.art:SetDesaturated(not b.can)
    b:SetAlpha(b.can and 1 or 0.4)
    b:Show()
end

local function Reason(n) return n and n ~= 0 and _G["LOOT_ROLL_INELIGIBLE_REASON" .. n] or nil end

local function Show(self, id, d)
    if cards[id] then return end
    local c = table.remove(spare) or Build(self)
    c.id, c.sample, c.going, c.choice, c.late, c.wait = id, d.sample, nil, nil, 0, 0
    c.ends = GetTime() + d.time
    c.drop, c.hold, c.picks, c.look, c.link = d.drop, nil, nil, 0, d.link
    c.level = d.level and d.level > 1 and "Level " .. d.level or nil
    c.icon:SetTexture(d.icon)
    local q = C.QUALITY[d.quality or 1] or C.QUALITY[1]
    c.edge:SetColorTexture(q[1] * RIM, q[2] * RIM, q[3] * RIM, 1)
    c.bar:SetStatusBarColor(q[1] * DIM, q[2] * DIM, q[3] * DIM)
    c.bar:SetMinMaxValues(0, d.time)
    c.bar:SetValue(d.time)
    c.name:SetText(d.name)
    c.count:SetText((d.count or 1) > 1 and d.count or "")
    local info = {}
    if d.kind and d.kind ~= "" then info[#info + 1] = d.kind end
    if d.level and d.level > 1 then info[#info + 1] = c.level end
    if d.bop then info[#info + 1] = "Soulbound" end
    c.info:SetText(table.concat(info, "  ·  "))
    c.said:SetText("")
    Allow(c.buttons[NEED], d.need, d.why)
    Allow(c.buttons[PASS], true)
    if d.mog then Allow(c.buttons[MOG], true) else c.buttons[MOG]:Hide() end
    if d.mog then c.buttons[GREED]:Hide() else Allow(c.buttons[GREED], d.greed, d.whyGreed) end
    c:SetAlpha(0)
    cards[id] = c
    order[#order + 1] = id
    Place(self)
end

local function Start(self, id, ms, try)
    if not Ours(self) or cards[id] then return end
    local ok, icon, name, count, quality, bop, need, greed, _, whyNeed, whyGreed, _, _, mog = pcall(GetLootRollItemInfo, id)
    if not ok or not API.IsSafeString(name) then
        try = (try or 0) + 1
        if try <= TRIES then C_Timer.After(0.1, function() Start(self, id, ms, try) end) end
        return
    end
    local link = Call(GetLootRollItemLink, id)
    local kind, level
    if link then
        local _, _, sub, equip, _, class = Call((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, link)
        kind = (class == 2 and sub) or (equip and equip ~= "" and _G[equip]) or sub
        if class == 2 or class == 4 then level = Call((C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo, link) end
    end
    if level and not API.IsSafeNumber(level) then level = nil end
    Show(self, id, { icon = icon, name = name, count = count, quality = quality, bop = bop, need = need, greed = greed, mog = mog,
        why = Reason(whyNeed), whyGreed = Reason(whyGreed), kind = kind, level = level, link = link, time = math.max(1, (ms or 60000) / 1000) })
end

local function Resume(self)
    local list = Call(_G.GetActiveLootRollIDs)
    if type(list) ~= "table" then return end
    for _, id in ipairs(list) do
        Start(self, id, Call(C_Loot and C_Loot.GetLootRollDuration, id))
    end
end

local function Clear()
    for i = #order, 1, -1 do
        local c = cards[order[i]]
        if c then Drop(M, c) end
    end
end

M.SetRolls = function(self, v)
    self.db.profile.rolls = v
    Clear()
    Silence(self)
    if Ours(self) then Resume(self) end
end

M.TestRolls = function(self, on)
    if on and not Ours(self) then
        ns:Print((self:RollWindow() == "need" and "Need draws your loot rolls." or "The game draws your loot rolls.")
            .. " To see ours: /gui, Loot, Loot rolls, GonkastUI cards.")
    end
    for i, s in ipairs(SAMPLES) do
        local id = "test" .. i
        if on and self.rolls and self:RollWindow() == "gonkast" then
            Show(self, id, { sample = true, icon = "Interface\\Icons\\" .. s.icon, name = s.name, quality = s.quality, level = s.level,
                kind = s.kind, bop = s.bop, need = s.need, greed = s.greed, why = s.why, time = s.time,
                drop = M.HasNeed() and SamplePicks() or nil })
        elseif not on and cards[id] then
            Finish(cards[id])
            cards[id].going = 0
        end
    end
end

local EVENTS = {
    START_LOOT_ROLL = function(self, id, ms) Start(self, id, ms) end,
    CANCEL_LOOT_ROLL = function(_, id)
        local c = cards[id]
        if c then Rest(c, c.choice and WORDS[c.choice], c.choice and SAID or 0) end
    end,
    CANCEL_ALL_LOOT_ROLLS = function() for _, id in ipairs(order) do if not cards[id].sample then Rest(cards[id]) end end end,
    MAIN_SPEC_NEED_ROLL = function(_, id, roll)
        local c = cards[id]
        if c and API.IsSafeNumber(roll) then
            Rest(c, "Need  " .. roll, SAID)
            if c.going then c.going = SAID end
        end
    end,
    PLAYER_ENTERING_WORLD = function(self)
        Silence(self)
        Resume(self)
    end,
}

M.StartRolls = function(self)
    if not self.rolls then return end
    self.rolls:GetParent():SetFrameStrata("HIGH")
    for i = 1, MOST do
        local f = _G["GroupLootFrame" .. i]
        if f then
            f:HookScript("OnShow", function() if Ours(self) then Mute(f, true) end end)
            hooksecurefunc(f, "SetAlpha", function(_, v) if muted[f] and v ~= 0 then f:SetAlpha(0) end end)
        end
    end
    local f = CreateFrame("Frame")
    for e in pairs(EVENTS) do pcall(f.RegisterEvent, f, e) end
    f:SetScript("OnEvent", function(_, e, ...) EVENTS[e](self, ...) end)
    Silence(self)
end
