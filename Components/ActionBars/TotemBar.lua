local _, ns = ...

local C = ns.Canvas
local Kit = ns.ActionBarKit
local API = ns.API
local LAB = LibStub("LibActionButton-1.0", true)
local NUM = Kit.NUM

local RIM = "skin/04_square_frame"
local ORDER = SHAMAN_TOTEM_PRIORITIES or { 2, 1, 3, 4 }
local TINT = { { 0.94, 0.44, 0.15 }, { 0.49, 0.70, 0.26 }, { 0.27, 0.63, 0.94 }, { 0.75, 0.66, 1 } }
local WARM = { 0.93, 0.70, 0.30 }
local CALLS = TOTEM_MULTI_CAST_SUMMON_SPELLS or { 66842, 66843, 66844 }
local RECALL = (TOTEM_MULTI_CAST_RECALL_SPELLS or { 36936 })[1]
local PER_PAGE = 4
local GAP, APART, TIME = 5, 11, 14
local STEP, LIFT = 3, 11
local DIM, CD_SIZE, BADGE = 0.58, 13, 15
local BLANK = "Interface\\Buttons\\WHITE8X8"
local NONE = "Interface\\PaperDollInfoFrame\\UI-GearManager-LeaveItem-Transparent"
local CLICK = "CLICK GonkastUITotemButton%d:Keybind"

for i, name in ipairs({ "All", "Earth", "Fire", "Water", "Air", "Recall" }) do
    _G["BINDING_NAME_" .. CLICK:format(i)] = "Totems: " .. name
end

local TURN = [[
    self:SetAttribute("state", newstate)
    control:ChildUpdate("state", newstate)
]]
local SYNC = [[ control:ChildUpdate("state", self:GetAttribute("state")) ]]
local OPEN = [[
    if not owner:GetAttribute("filled") then return end
    owner:SetAttribute("action", self:GetAttribute("action"))
    owner:Show()
    owner:RegisterAutoHide(0.25)
    owner:AddToAutoHide(self)
]]
local PICK_PAGE = [[
    self:GetFrameRef("bar"):SetAttribute("state-totems", self:GetAttribute("page"))
    self:GetParent():Hide()
]]

local main, call, recall
local earth, plain, shown, calls = {}, {}, {}, {}

local function Game()
    return _G.MultiCastActionBarFrame and _G.GetMultiCastTotemSpells and C_ActionBar and C_ActionBar.GetMultiCastBarIndex and true or false
end

local function Knows(spell) return C_SpellBook.IsSpellInSpellBook(spell, Enum.SpellBookSpellBank.Player, false) end

local function Action(page, slot) return (C_ActionBar.GetMultiCastBarIndex() - 1) * 12 + (page - 1) * PER_PAGE + slot end

local function Page() return tonumber(main.totemBar:GetAttribute("state")) or 1 end

local function Learn()
    wipe(shown)
    wipe(calls)
    if not Game() then return false end
    for _, slot in ipairs(ORDER) do
        if GetMultiCastTotemSpells(slot) then shown[#shown + 1] = slot end
    end
    for page, spell in ipairs(CALLS) do
        if Knows(spell) then calls[#calls + 1] = page end
    end
    return #shown > 0
end

local function Middle()
    local a, z = C.Get("action-1"), C.Get("action-" .. NUM)
    return a and z and (a.x + z.x + z.w) / 2 or 960
end

local function Apart(a, b) return type(a) == "table" and (a.alone or b.alone) and APART or GAP end

local function Line(list)
    local a, b = Kit.PetBox(1), Kit.PetBox(2)
    local out, x = {}, 0
    for i, f in ipairs(list) do
        if i > 1 then x = x + a.w + Apart(f, list[i - 1]) end
        out[i] = { x = x, y = a.y, w = a.w, h = a.h + TIME }
    end
    local left, forms = Middle() - (x + a.w) / 2, Kit.Forms()
    if forms > 0 then left = Middle() + ((forms - 1) * (b.x - a.x) + a.w) / 2 + APART end
    for _, box in ipairs(out) do box.x = box.x + left end
    return out
end

local function Block()
    local a, z = Kit.PetBox(1), Kit.PetBox(5)
    local step, forms = Kit.PetBox(2).x - a.x, math.min(Kit.Forms(), 5)
    local n, per = PER_PAGE, PER_PAGE
    if #shown > 0 then n, per = #shown + (calls[1] and 1 or 0) + (Knows(RECALL) and 1 or 0), #shown end
    if C.Like() then per = n end
    local s = { y = a.y, cw = a.w, ch = a.h + TIME, gap = step - a.w, n = n, per = per, tall = false, on = true, fixed = true }
    local room = forms > 0 and forms * step + APART - s.gap or 0
    s.w, s.h = per * step - s.gap, math.ceil(n / per) * (s.ch + s.gap) - s.gap
    if Kit.comb or C.Like() then
        s.x, s.ax, s.ay = a.x + room, 0, C.Like() and 1 or 0
    else
        s.x, s.ax, s.ay, s.flush = z.x + z.w - room - s.w, 1, 0, true
    end
    return s
end

Kit.BaseOf.totembar = function() return main and main.totemBar and Block() or nil end

local function Grid()
    if C.FreeBars() then return main.Shape("totembar") end
    return (Kit.comb or C.Like()) and Block() or nil
end

local function Cells(list, s)
    if not s then return Line(list) end
    local out = {}
    s.n = math.min(s.n, #list)
    for i in ipairs(list) do out[i] = Kit.CellBox(s, i) end
    return out
end

local function Put(f, box)
    local cell = { x = box.x, y = box.y, w = box.w, h = box.w }
    local ib = Kit.IconBox(cell, RIM)
    C.Place(f, nil, f:GetParent(), ib)
    if f.slotBg then C.Place(f.slotBg, nil, f:GetParent(), ib) end
    C.Place(f.gkOver, nil, f.gkOver:GetParent(), cell)
    f.cell = cell
end

local function Face(f)
    local box = Kit.PetBox(1)
    local back = f:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(f)
    back:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints(f)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local over = CreateFrame("Frame", nil, f)
    over:SetSize(box.w, box.h)
    over:SetFrameLevel(f:GetFrameLevel() + 3)
    local rim = over:CreateTexture(nil, "ARTWORK")
    rim:SetAllPoints(over)
    C.ApplyTexture(rim, RIM)
    C.Shadow(over, over, RIM)
    C.InnerShadow(over, rim, RIM, "ARTWORK", -1)
    f.gkOver = over
end

local function AddClock(f, tint)
    local line = CreateFrame("StatusBar", nil, f)
    line:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    line:SetHeight(4)
    line:SetFrameLevel(f:GetFrameLevel() + 2)
    line:SetStatusBarTexture(BLANK)
    line:SetStatusBarColor(tint[1], tint[2], tint[3])
    line:SetMinMaxValues(0, 1)
    line:SetValue(0)
    line:SetAlpha(0)
    local back = line:CreateTexture(nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", line, "TOPLEFT", 0, 1)
    back:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 0, 0)
    back:SetColorTexture(0.04, 0.03, 0.02, 0.92)
    local cd = CreateFrame("Cooldown", nil, f.gkOver, "CooldownFrameTemplate")
    cd:SetAllPoints(f.gkOver)
    cd:SetDrawSwipe(false)
    cd:SetDrawEdge(false)
    cd:SetDrawBling(false)
    cd:SetHideCountdownNumbers(false)
    cd:SetCountdownAbbrevThreshold(600)
    local text = cd:GetCountdownFontString()
    C.StyleText(text, C.TEXT.small)
    C.Paint(text, "text")
    text:ClearAllPoints()
    text:SetPoint("TOP", f.gkOver, "BOTTOM", 0, -1)
    f.gkLine, f.gkTime = line, cd
end

local function Fade(region, gone, off, on)
    if API.IsSafeBool(gone) then region:SetAlpha(gone and off or on) else region:SetAlphaFromBoolean(gone, off, on) end
end

local function Clock(f, slot)
    local span = GetTotemDuration(slot)
    local gone = span:IsZero()
    f.gkTime:SetCooldownFromDurationObject(span)
    f.gkLine:SetTimerDuration(span, nil, Enum.StatusBarTimerDirection.RemainingTime)
    Fade(f.gkLine, gone, 0, 1)
    return gone
end

local function ShowElement(b)
    local gone = Clock(b, b.slot)
    local own, sure = GetActionTexture(b:GetAttribute("action")), API.IsSafeBool(gone)
    if own then Fade(b.veil, gone, DIM, 0) else b.veil:SetAlpha(0) end
    b.icon:SetDesaturated(sure and gone)
    local other = sure and not gone and select(5, GetTotemInfo(b.slot)) or nil
    if not API.IsSafeNumber(other) or other == own then other = nil end
    b.badge:SetShown(other ~= nil)
    if other then b.badge.icon:SetTexture(other) end
end

local function ShowPlanted()
    local up, sure = {}, true
    for _, slot in ipairs(ORDER) do
        local gone = GetTotemDuration(slot):IsZero()
        if not API.IsSafeBool(gone) then sure = false elseif not gone then up[#up + 1] = slot end
    end
    if not sure then up = ORDER end
    local boxes = Cells(up, Grid())
    for i, f in ipairs(plain) do
        local slot = up[i]
        f:SetShown(slot ~= nil)
        if slot then
            f.slot = slot
            Put(f, boxes[i])
            f.icon:SetTexture((select(5, GetTotemInfo(slot))))
            Fade(f, Clock(f, slot), 0, 1)
        end
    end
end

local function Refresh()
    if #shown == 0 then return ShowPlanted() end
    for _, slot in ipairs(shown) do ShowElement(earth[slot]) end
end

local function Mark(b)
    local now = b.slot and (GetActionTexture(b:GetAttribute("action")) or NONE) or Page()
    for _, cell in ipairs(b.fly.cells) do cell.on:SetShown(cell.pick == now) end
end

local function Tip(f)
    GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
    if f.spell == 0 then GameTooltip:SetText(MULTI_CAST_TOOLTIP_NO_TOTEM or "No Totem", 1, 1, 1)
    elseif f.spell then GameTooltip:SetSpellByID(f.spell)
    else GameTooltip:SetTotem(f.slot) end
    GameTooltip:Show()
end

local function MakeChoice(b, i)
    local fly = b.fly
    local cell = CreateFrame("Button", b:GetName() .. "Choice" .. i, fly, b.slot and "SecureActionButtonTemplate" or "SecureHandlerClickTemplate")
    cell:RegisterForClicks("AnyUp")
    if b.slot then
        cell:SetAttribute("type", "multispell")
        cell:SetAttribute("useparent-action", true)
        SecureHandlerWrapScript(cell, "OnClick", fly, [[ return nil, "picked" ]], [[ owner:Hide() ]])
    else
        SecureHandlerSetFrameRef(cell, "bar", main.totemBar)
        cell:SetAttribute("_onclick", PICK_PAGE)
    end
    Face(cell)
    local light = cell:CreateTexture(nil, "HIGHLIGHT")
    light:SetAllPoints(cell)
    C.ApplyTexture(light, "skin/action_glow")
    light:SetBlendMode("ADD")
    light:SetAlpha(0.3)
    cell.on = Kit.GoldEdge(cell.gkOver, cell)
    cell:SetScript("OnEnter", Tip)
    cell:SetScript("OnLeave", GameTooltip_Hide)
    fly.cells[i] = cell
    return cell
end

local function MakeFly(b)
    local fly = CreateFrame("Frame", nil, main.totemBar, "SecureHandlerBaseTemplate")
    fly:Hide()
    fly:SetFrameStrata("HIGH")
    fly.cells = {}
    fly.arrow = fly:CreateTexture(nil, "ARTWORK")
    fly:SetScript("OnShow", function() Mark(b) end)
    b.fly = fly
    SecureHandlerWrapScript(b, "OnEnter", fly, OPEN)
    SecureHandlerWrapScript(fly, "OnHide", fly, [[ owner:Hide() ]])
end

local function Choices(b)
    local list = {}
    if b.slot then
        for _, spell in ipairs({ GetMultiCastTotemSpells(b.slot) }) do
            list[#list + 1] = { spell = spell, look = C_Spell.GetSpellTexture(spell) }
        end
        if list[1] then list[#list + 1] = { spell = 0, look = NONE } end
    elseif calls[2] then
        for _, page in ipairs(calls) do
            list[#list + 1] = { spell = CALLS[page], look = C_Spell.GetSpellTexture(CALLS[page]), page = page }
        end
    end
    return list
end

local function Fill(b)
    local list, fly = Choices(b), b.fly
    for i = 1, math.max(#list, #fly.cells) do
        local it, cell = list[i], fly.cells[i]
        if it then
            cell = cell or MakeChoice(b, i)
            cell.spell, cell.pick = it.spell, it.page or it.look
            cell:SetAttribute("spell", it.spell)
            cell:SetAttribute("page", it.page)
            cell.icon:SetTexture(it.look)
        end
        cell:SetShown(it ~= nil)
    end
    fly.count = #list
    fly:SetAttribute("filled", list[1] and "1" or nil)
end

local function Unfold(b, down)
    local fly, at = b.fly, b.cell
    if not at then return end
    local step = at.w + STEP
    local high = LIFT + math.max(1, fly.count or 1) * step
    local y = down and at.y + at.h or at.y - high
    C.Place(fly, nil, main.totemBar, { x = at.x, y = y, w = at.w, h = high })
    C.ApplyTexture(fly.arrow, down and "skin/page_arrow_down" or "skin/page_arrow_up")
    C.Place(fly.arrow, nil, fly, { x = at.x + at.w / 2 - 6, y = down and y + 1.5 or at.y - 9, w = 12, h = 7.6 })
    for i, cell in ipairs(fly.cells) do
        Put(cell, { x = at.x, y = down and y + LIFT + STEP + (i - 1) * step or at.y - LIFT - i * step, w = at.w })
    end
end

Kit.TotemWay = function()
    if not (main and call) or InCombatLockdown() then return end
    local root, bar = C.Root(), main.totemBar
    local _, cy = root:GetCenter()
    local _, y = bar:GetCenter()
    local down = cy and y and y * bar:GetEffectiveScale() / root:GetEffectiveScale() > cy or false
    for _, b in ipairs({ call, earth[1], earth[2], earth[3], earth[4] }) do Unfold(b, down) end
end

local function MakeButton(at, setup)
    local name = "GonkastUITotemButton" .. at
    local b, over = Kit.SlotButton(main.totemBar, at, name, Kit.PetBox(1), function(new)
        setup(new)
        local cfg = Kit.ButtonConfig(at)
        cfg.keyBoundTarget = CLICK:format(at)
        new:UpdateConfig(cfg)
    end, RIM)
    b:DisableDragNDrop(true)
    b.gkOver, b.gkBinding = over, CLICK:format(at)
    if b.cdText then C.StyleText(b.cdText, CD_SIZE) end
    Kit.KeyLabel(b, over)
    if ns.Pad then ns.Pad.OwnKeys(b) end
    return b
end

local function MakeElement(at, slot)
    local b = MakeButton(at, function(new)
        for page = 1, #CALLS do new:SetState(page, "action", Action(page, slot)) end
        new:SetState(0, "action", Action(1, slot))
    end)
    local tint = TINT[slot]
    b.slot = slot
    b:SetAttribute("type2", "destroytotem")
    b:SetAttribute("totem-slot2", slot)
    b.slotBg:SetColorTexture(0.05 + tint[1] * 0.16, 0.05 + tint[2] * 0.16, 0.05 + tint[3] * 0.16, 0.9)
    b.veil = b:CreateTexture(nil, "ARTWORK", nil, 7)
    b.veil:SetAllPoints(b)
    b.veil:SetColorTexture(0.03, 0.025, 0.02, 1)
    b.veil:SetAlpha(0)
    AddClock(b, tint)
    local badge = CreateFrame("Frame", nil, b.gkOver)
    badge:SetSize(BADGE, BADGE)
    badge:SetPoint("TOPLEFT", b.gkOver, "TOPLEFT", -3, 3)
    local edge = badge:CreateTexture(nil, "ARTWORK")
    edge:SetAllPoints(badge)
    edge:SetColorTexture(0.04, 0.03, 0.02, 1)
    badge.icon = badge:CreateTexture(nil, "OVERLAY")
    badge.icon:SetPoint("TOPLEFT", badge, "TOPLEFT", 1, -1)
    badge.icon:SetPoint("BOTTOMRIGHT", badge, "BOTTOMRIGHT", -1, 1)
    badge.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    badge:Hide()
    b.badge = badge
    earth[slot] = b
    return b
end

local function BuildFull()
    local bar = main.totemBar
    call = MakeButton(1, function(new)
        for page, spell in ipairs(CALLS) do new:SetState(page, "spell", spell) end
        new:SetState(0, "spell", CALLS[1])
    end)
    for i, slot in ipairs(ORDER) do MakeElement(i + 1, slot) end
    recall = MakeButton(6, function(new)
        for page = 0, #CALLS do new:SetState(page, "spell", RECALL) end
    end)
    call.alone, recall.alone = true, true
    main.totemButtons = { call }
    for i, slot in ipairs(ORDER) do main.totemButtons[i + 1] = earth[slot] end
    main.totemButtons[6] = recall
    for i = 1, 5 do MakeFly(main.totemButtons[i]) end
    bar:Execute(SYNC)
    if LAB then
        LAB.RegisterCallback(earth, "OnButtonUpdate", function(_, b)
            if b.slot and b.veil and earth[b.slot] == b then ShowElement(b) end
        end)
    end
end

local function BuildPlain()
    for i = 1, PER_PAGE do
        local f = CreateFrame("Frame", "GonkastUITotem" .. i, main.totemBar)
        Face(f)
        AddClock(f, WARM)
        f:EnableMouse(true)
        f:SetScript("OnEnter", Tip)
        f:SetScript("OnLeave", GameTooltip_Hide)
        f:Hide()
        plain[i] = f
    end
end

local function Lineup(line)
    local list = {}
    if line and calls[1] then list[1] = call end
    for _, slot in ipairs(shown) do list[#list + 1] = earth[slot] end
    if not line and calls[1] then list[#list + 1] = call end
    if Knows(RECALL) then list[#list + 1] = recall end
    return list
end

local function Around(boxes)
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, b in ipairs(boxes) do
        x0, y0 = math.min(x0, b.x), math.min(y0, b.y)
        x1, y1 = math.max(x1, b.x + b.w), math.max(y1, b.y + b.h)
    end
    return { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }
end

Kit.LayTotems = function(self)
    local bar = self.totemBar
    if not bar then return end
    self.pendingTotems = InCombatLockdown()
    if self.pendingTotems then return end
    local full = Learn()
    if full and not call then BuildFull() elseif not full and not plain[1] then BuildPlain() end
    local s = Grid()
    local list = full and Lineup(not s or s.per >= s.n) or ORDER
    local boxes = Cells(list, s)
    C.Place(bar, nil, bar:GetParent(), Around(boxes))
    for _, f in ipairs(plain) do f:Hide() end
    for _, b in ipairs(self.totemButtons or {}) do
        local on = false
        for i, f in ipairs(full and list or {}) do
            if f == b then
                on = true
                Put(b, boxes[i])
            end
        end
        b:SetShown(on)
        b.slotBg:SetShown(on)
        b.gkOver:SetShown(on)
        if b.fly then Fill(b) end
    end
    if not tContains(calls, Page()) and Page() ~= (calls[1] or 1) then bar:SetAttribute("state-totems", tostring(calls[1] or 1)) end
    Kit.TotemWay()
    Kit.Drive(bar, C.FreeBars() and self.revealed and "show" or Kit.STANCE_SHOW, not s or s.on)
    Refresh()
end

Kit.TotemKeys = function(self)
    for _, b in ipairs(self.totemButtons or {}) do
        b.keyText:SetText(ns.Pad and ns.Pad.Key(b.gkBinding) or Kit.OwnKey(b.gkBinding, b:GetName()))
    end
end

local LEARN = { "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "UPDATE_MULTI_CAST_ACTIONBAR", "UPDATE_SHAPESHIFT_FORMS" }
for _, event in ipairs(LEARN) do LEARN[event] = true end

local function Known()
    local parts = { Kit.Forms(), Knows(RECALL) and 1 or 0, table.concat(calls, ",") }
    for _, slot in ipairs(shown) do parts[#parts + 1] = slot .. ":" .. table.concat({ GetMultiCastTotemSpells(slot) }, ",") end
    return table.concat(parts, "/")
end

Kit.BuildTotemBar = function(self, g)
    local _, class = UnitClass("player")
    if class ~= "SHAMAN" or not _G.GetTotemDuration or self.db.profile.totems == false and not C.FreeBars() then return end
    main = self
    g = Kit.OwnGroup(g, "TotemBarGroup")
    local bar = CreateFrame("Frame", "GonkastUITotemBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, Kit.PetBox(1))
    bar:SetAttribute("_onstate-totems", TURN)
    bar:SetAttribute("state", tostring(self.db.profile.totemPage or 1))
    bar:HookScript("OnAttributeChanged", function(_, name, value)
        if name == "state" then self.db.profile.totemPage = tonumber(value) end
    end)
    self.totemBar = bar
    if Game() then Kit.Stow("MultiCastActionBarFrame", "MultiCastActionButton") end
    Kit.LayTotems(self)
    local before = Known()
    local ev = CreateFrame("Frame")
    for _, event in ipairs(LEARN) do pcall(ev.RegisterEvent, ev, event) end
    for _, event in ipairs({ "PLAYER_TOTEM_UPDATE", "ACTIONBAR_SLOT_CHANGED", "PLAYER_REGEN_ENABLED" }) do pcall(ev.RegisterEvent, ev, event) end
    ev:SetScript("OnEvent", function(_, event)
        if LEARN[event] and not InCombatLockdown() then
            Learn()
            local now = Known()
            if now ~= before then
                before = now
                Kit.LayTotems(self)
                Kit.TotemKeys(self)
            end
        elseif LEARN[event] then self.pendingTotems = true
        elseif event == "PLAYER_REGEN_ENABLED" and self.pendingTotems then
            Kit.LayTotems(self)
            before = Known()
        end
        if event == "UPDATE_MULTI_CAST_ACTIONBAR" then
            for _, slot in ipairs(shown) do earth[slot]:UpdateAction(true) end
        end
        if event ~= "PLAYER_REGEN_ENABLED" then Refresh() end
    end)
end
