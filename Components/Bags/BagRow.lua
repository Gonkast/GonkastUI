local _, ns = ...

local M = ns:NewModule("BagRow")
M.label = "Bag row"
M.defaults = { profile = {} }

local C = ns.Canvas
local B = ns:GetModule("Bags").parts

local SIZE, STEP, X, Y = 34, 38, 1694, 992
local GOLD = { x = 1590, y = 1001, w = 98, h = 18 }
local PACK = "Interface\\Buttons\\Button-Backpack-Up"
local EMPTY = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"

local function Free(bag)
    local n = B.Call(C_Container.GetContainerNumSlots, bag) or 0
    return n, B.Call(C_Container.GetContainerNumFreeSlots, bag) or 0
end

local function Enter(b)
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    if b.bag == 0 then
        GameTooltip:SetText(BACKPACK_TOOLTIP or "Backpack", 1, 1, 1)
    elseif b.size > 0 then
        B.Call(GameTooltip.SetInventoryItem, GameTooltip, "player", b.inv)
    else
        GameTooltip:SetText("Empty bag slot", 1, 1, 1)
        GameTooltip:AddLine("Drop a bag here to equip it.", 1, 0.82, 0)
    end
    if b.size > 0 then GameTooltip:AddLine(b.free .. " of " .. b.size .. " slots free", 1, 1, 1) end
    GameTooltip:Show()
end

local function Drop(b)
    if not (CursorHasItem and CursorHasItem()) then return false end
    if b.bag == 0 then B.Call(PutItemInBackpack) else B.Call(PutItemInBag, b.inv) end
    return true
end

local function Click(b)
    if Drop(b) then return end
    if ToggleAllBags then ToggleAllBags() end
end

local function MakeSlot(self, bag, i)
    local b = CreateFrame("Button", "GonkastUIBagRow" .. bag, self.row)
    b:SetSize(SIZE, SIZE)
    b:SetPoint("TOPLEFT", self.row, "TOPLEFT", (i - 1) * STEP, 0)
    b.bag, b.size, b.free = bag, 0, 0
    b.inv = bag > 0 and B.Call(C_Container.ContainerIDToInventoryID, bag) or nil
    local edge
    edge, b.icon, b.frame = C.Slot(b, SIZE, "ARTWORK")
    edge:SetPoint("CENTER")
    edge:SetVertexColor(0.05, 0.04, 0.035)
    C.IconShadow(b, b)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(b.icon)
    hl:SetColorTexture(0.85, 0.90, 1, 0.16)
    b:SetScript("OnEnter", Enter)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", Click)
    b:SetScript("OnReceiveDrag", Drop)
    if bag > 0 then
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart", function() B.Call(PickupBagFromSlot, b.inv) end)
    else
        b.count = b:CreateFontString(nil, "OVERLAY", nil)
        C.StyleText(b.count, 11)
        C.Paint(b.count, "text")
        b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -5, 5)
    end
    return b
end

local function Update(self)
    local total = 0
    for _, b in ipairs(self.slots) do
        b.size, b.free = Free(b.bag)
        total = total + b.free
        local art = b.bag == 0 and PACK or b.inv and GetInventoryItemTexture("player", b.inv)
        b.icon:SetTexture(art or EMPTY)
        b.icon:SetAlpha(art and 1 or 0.45)
    end
    self.slots[1].count:SetText(total)
    self.gold:SetText(B.Money(GetMoney and GetMoney() or 0, 2))
end

M.OnEnable = function(self)
    if self.row or not C.Like() or not (C_Container and C_Container.GetContainerNumSlots) then return end
    local g = C.Group("MenuRowGroup", "BOTTOMRIGHT")
    local n = (NUM_BAG_SLOTS or 4) + 1
    local row = CreateFrame("Frame", "GonkastUIBagRow", g)
    C.Place(row, nil, g, { x = X, y = Y, w = (n - 1) * STEP + SIZE, h = SIZE })
    self.row, self.slots = row, {}
    for i = 1, n do self.slots[i] = MakeSlot(self, i - 1, i) end
    local fs = row:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, 13)
    C.Paint(fs, "title")
    fs:SetWordWrap(false)
    fs:SetJustifyH("LEFT")
    fs:SetPoint("LEFT", row, "LEFT", GOLD.x - X, 0)
    fs:SetWidth(GOLD.w)
    self.gold = fs
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "BAG_CONTAINER_UPDATE",
        "PLAYER_EQUIPMENT_CHANGED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function() Update(self) end)
    Update(self)
end
