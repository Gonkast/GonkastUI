local _, ns = ...

local C = ns.Canvas
local Bank = ns:GetModule("Bank")

local W, H, PAD = 470, 566, 24
local COLS, ROWS, CELL, STEP = 10, 5, 36, 40
local GRID_Y = 296
local UNKNOWN = 134400

local Flag = Enum and Enum.BagSlotFlags or {}
local FLAGS = {
    { Flag.ClassEquipment, "Equipment" }, { Flag.ClassConsumables, "Consumables" },
    { Flag.ClassProfessionGoods, "Profession goods" }, { Flag.ClassReagents, "Reagents" },
    { Flag.ClassJunk, "Junk" }, { Flag.DisableAutoSort, "Skip it in Clean up" },
}
local ERAS = { { 0, "All" }, { Flag.ExpansionCurrent, "Current" }, { Flag.ExpansionLegacy, "Older" } }
local KINDS = { { "All", "All" }, { "Item", "Items" }, { "Spell", "Spells" } }

local f, K, Kit
local tab, icons
local picked, flags, era, kind = UNKNOWN, 0, 0, "All"
local controls, cells = {}, {}

local function Has(set, flag) return flag and flag > 0 and bit.band(set, flag) ~= 0 end

local function Paint()
    for _, c in ipairs(controls) do c.Refresh() end
    f.preview:SetTexture(picked)
    for _, b in ipairs(cells) do b.on:SetShown(b:IsShown() and b.file == picked) end
end

local function Draw()
    if not icons then return end
    local n = icons:GetNumIcons()
    local first = math.floor((f.scroll:GetVerticalScroll() or 0) / STEP)
    for i, b in ipairs(cells) do
        local at = first * COLS + i
        local file = at <= n and icons:GetIconByIndex(at) or nil
        b:SetShown(file ~= nil)
        b.file = at == 1 and UNKNOWN or file
        if file then
            b.icon:SetTexture(b.file)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", f.child, "TOPLEFT", (i - 1) % COLS * STEP + 2, -(first + math.floor((i - 1) / COLS)) * STEP - 2)
        end
        b.on:SetShown(file ~= nil and b.file == picked)
    end
end

local function Measure(seek)
    f.Fit(f.panel:GetHeight() - 12, math.ceil(icons:GetNumIcons() / COLS) * STEP + 4, seek)
    Draw()
end

local function Find()
    for i = 1, icons:GetNumIcons() do
        if icons:GetIconByIndex(i) == picked then return math.floor((i - 1) / COLS) * STEP end
    end
end

local function Load()
    icons:SetIconTypes(kind ~= "All" and { IconDataProviderIconType[kind] } or nil)
    f.Top()
    Measure(Find())
end

local function Head(text, y)
    local fs = K.Text(f, 13, "title")
    fs:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
    fs:SetText(text)
    return fs
end

local function Choice(list, y, get, set)
    local x = -PAD
    for i = #list, 1, -1 do
        local value, text = list[i][1], list[i][2]
        if value then
            local b = CreateFrame("Button", nil, f)
            local fs = K.Text(b, 13, "sub", "CENTER")
            fs:SetPoint("CENTER")
            fs:SetText(text)
            local w = K.Width(fs) + 18
            b:SetSize(w, 24)
            b:SetPoint("TOPRIGHT", f, "TOPRIGHT", x, -y + 5)
            local line = b:CreateTexture(nil, "ARTWORK")
            line:SetSize(w - 14, 2)
            line:SetPoint("BOTTOM", b, "BOTTOM", 0, 1)
            C.PaintLine(line)
            b.Refresh = function()
                local on = get() == value
                line:SetShown(on)
                C.Paint(fs, on and "title" or "sub")
            end
            b:SetScript("OnClick", function()
                set(value)
                Paint()
                Kit.Click()
            end)
            controls[#controls + 1] = b
            x = x - w
        end
    end
end

local function Save()
    if not tab then return end
    local name = strtrim(f.edit:GetText() or "")
    local set = bit.bor(flags, era)
    pcall(C_Bank.UpdateBankTabSettings, tab.bankType or f.bankType, tab.ID, name ~= "" and name or tab.name or "", picked, set)
    f:Hide()
end

local function NameBox()
    local art = ((ns.GetConfig("OptionsArt") or {}).input_editbox or {}).base
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(260, 36)
    box:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 62, -78)
    local skin = box:CreateTexture(nil, "ARTWORK")
    skin:SetTexture(C.SkinFile("options\\input_editbox_base.tga"))
    if art then skin:SetTexCoord(art.l, art.r, art.t, art.b) end
    skin:SetAllPoints(box)
    local edit = CreateFrame("EditBox", nil, box)
    edit:SetPoint("TOPLEFT", box, "TOPLEFT", 16, 0)
    edit:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -14, 0)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(16)
    C.StyleText(edit, 14)
    C.Paint(edit, "text")
    edit:SetScript("OnEnterPressed", Save)
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    f.edit = edit
end

local function Cell()
    local b = CreateFrame("Button", nil, f.child)
    b:SetSize(CELL, CELL)
    local edge
    edge, b.icon = C.Slot(b, CELL, "ARTWORK")
    edge:SetPoint("CENTER", b, "CENTER")
    b.on = b:CreateTexture(nil, "OVERLAY")
    b.on:SetAllPoints(b)
    b.on:SetColorTexture(1, 0.78, 0.25, 0.38)
    b.on:Hide()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(b)
    hl:SetColorTexture(0.85, 0.90, 1, 0.16)
    b:SetScript("OnClick", function()
        picked = b.file
        Paint()
        Kit.Click()
    end)
    cells[#cells + 1] = b
end

local function Build()
    K, Kit = ns:GetModule("Bags").kit, ns:GetModule("Options").Kit
    f = K.Window("GonkastUIBankTabFrame", W, H)
    f:SetFrameStrata("DIALOG")
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -14)
    head:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -14)
    head:SetHeight(36)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() f:StartMoving() end)
    head:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    local title = K.Text(head, 18, "title")
    title:SetPoint("LEFT", head, "LEFT", 0, 0)
    title:SetText("Tab settings")
    local close = K.ArtButton(head, "close_button_x", 26, 26)
    close:SetPoint("RIGHT", head, "RIGHT", 2, 0)
    close:SetScript("OnClick", function() f:Hide() end)

    local face = CreateFrame("Frame", nil, f)
    face:SetSize(50, 50)
    face:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -60)
    local edge
    edge, f.preview = C.Slot(face, 50, "ARTWORK")
    edge:SetPoint("CENTER", face, "CENTER")
    local name = K.Text(f, 12, "sub")
    name:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 66, -60)
    name:SetText("Name")
    NameBox()

    Head("What goes in this tab", 130)
    local at = 0
    for _, d in ipairs(FLAGS) do
        local flag, text = d[1], d[2]
        if flag then
            local row = Kit.Check({ controls = controls }, f, text, function() return Has(flags, flag) end,
                function(v) flags = v and bit.bor(flags, flag) or bit.band(flags, bit.bnot(flag)) end)
            row:SetWidth(200)
            row:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + at % 2 * 212, -152 - math.floor(at / 2) * 28)
            at = at + 1
        end
    end
    Head("Expansion", 244)
    Choice(ERAS, 244, function() return era end, function(v) era = v end)
    Head("Icon", 272)
    Choice(KINDS, 272, function() return kind end, function(v) kind = v Load() end)

    f.panel = K.Inset(f, 16)
    f.panel:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -GRID_Y)
    f.panel:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -GRID_Y)
    f.panel:SetHeight(ROWS * STEP + 14)
    K.Scroller(f, f.panel, STEP)
    for _ = 1, COLS * (ROWS + 2) do Cell() end
    f.scroll:HookScript("OnVerticalScroll", Draw)

    f.save = Kit.ActionButton(f, "Save", true, 130)
    f.save:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 18)
    f.save:SetScript("OnClick", Save)
    f.cancel = Kit.ActionButton(f, "Cancel", false, 110)
    f.cancel:SetPoint("RIGHT", f.save, "LEFT", -10, 0)
    f.cancel:SetScript("OnClick", function() f:Hide() end)
    f.cells, f.controls = cells, controls
    f:SetScript("OnHide", function()
        if icons then icons:Release() end
        icons, tab = nil, nil
    end)
end

local function Tune()
    local set = tab.depositFlags or 0
    flags, era = 0, 0
    for _, d in ipairs(FLAGS) do
        if Has(set, d[1]) then flags = bit.bor(flags, d[1]) end
    end
    for _, d in ipairs(ERAS) do
        if Has(set, d[1]) then era = d[1] end
    end
    picked = tab.icon or UNKNOWN
    f.edit:SetText(tab.name or "")
end

Bank.CanTune = function()
    return IconDataProviderMixin and IconDataProviderIconType and CreateAndInitFromMixin
        and C_Bank and C_Bank.UpdateBankTabSettings and true or false
end

Bank.CloseTab = function() if f then f:Hide() end end

Bank.Tune = function(data, bankType, beside)
    if not f then Build() end
    if f:IsShown() then
        local same = tab and tab.ID == data.ID
        f:Hide()
        if same then return end
    end
    tab, f.bankType, kind = data, bankType, "All"
    icons = CreateAndInitFromMixin(IconDataProviderMixin, IconDataProviderExtraType.None)
    f:SetScale(beside:GetScale())
    f:ClearAllPoints()
    f:SetPoint("CENTER", beside, "CENTER")
    f:Show()
    f:Raise()
    Tune()
    Load()
    Paint()
    f.edit:SetFocus()
    f.edit:HighlightText()
end
