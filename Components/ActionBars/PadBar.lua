local _, ns = ...

local C = ns.Canvas
local Kit = ns.ActionBarKit
local NUM = Kit.NUM

local KEYS = { "PADDLEFT", "PADDUP", "PADDRIGHT", "PADDDOWN", "PAD3", "PAD4", "PAD2", "PAD1" }
local HOLDS = { { "PADLTRIGGER", "GAMEPADLEFTMOD", "IsLeftModifierDown" }, { "PADRTRIGGER", "GAMEPADRIGHTMOD", "IsRightModifierDown" } }
local FADE, EVERY = 0.12, 0.03
local REST, BUSY = 0.45, 0.3
local BADGE, HOLD_BADGE, BADGE_OUT = 26, 24, 7
local FIXED, FRONT = "gamepad-actionbar-circleslot-permabound", "DIALOG"
local BOARD = { x = 729, y = 806, w = 46, step = 59.3, gap = 6, head = 16, line = 54, label = 42, hub = 107, medal = 38, rim = 1.5, dim = 0.6 }
local ROWS = { { "TopCenteredAnchor" }, { "LeftCenteredAnchor", 1 }, { "RightCenteredAnchor", 2 }, { "BottomCenteredAnchor", 1, 2 } }
local BEHIND = { "GonkastUIPetBar", "GonkastUIStanceBar", "GonkastUITotemBar", "GonkastUIDismount" }
local PAGE_ON, PAGE_OFF = "|cffffd15c%s|r", "|cff968a74%s|r"

local function Native()
    local f = ns.Pad and ns.Pad.Native() and _G.GamepadMainActionBarFrame
    return f and f.PageUnit and f or nil
end

local function Page(f)
    local t = f.PageUnit.PageTracker
    local page = t and t.currentPage
    local last = t and t.specialSlot and t.specialSlot.num
    return page and (page == last and "S" or tostring(page)) or ""
end

local function ActiveBar(self, f)
    local unit = f.PageUnit
    local bar = unit.activeBar
    if self.padExit and Page(f) == "S" and self.padExit:IsVisible() then bar = unit.ShortcutsActionBar end
    return bar and bar.actionButtons and bar or nil
end

local EXIT = [[
    self:ClearBindings()
    if not self:IsVisible() or self:GetFrameRef("own"):IsVisible() then return end
    for i = 1, 8 do
        local key = self:GetAttribute("key" .. i)
        if key then self:SetBindingClick(true, key, self:GetAttribute("to" .. i), "LeftButton") end
    end
]]

local function BuildExit(self, f)
    local tracker, own = f.PageUnit.PageTracker, f.PageUnit.ShortcutsActionBar
    if not (tracker and tracker.GetObjectType and own and own.actionButtons) then return end
    local names = {}
    for i = 1, NUM do
        local b = own.actionButtons[i]
        names[i] = b and b:GetName()
        if not names[i] then return end
    end
    local lead = CreateFrame("Frame", "GonkastUIPageExit", tracker, "SecureHandlerShowHideTemplate")
    local mate = CreateFrame("Frame", nil, own, "SecureHandlerShowHideTemplate")
    SecureHandlerSetFrameRef(lead, "own", mate)
    SecureHandlerSetFrameRef(mate, "lead", lead)
    for i = 1, NUM do lead:SetAttribute("to" .. i, names[i]) end
    lead:SetAttribute("refresh", EXIT)
    for _, on in ipairs({ "_onshow", "_onhide" }) do
        lead:SetAttribute(on, [[ self:RunAttribute("refresh") ]])
        mate:SetAttribute(on, [[ self:GetFrameRef("lead"):RunAttribute("refresh") ]])
    end
    self.padExit = lead
end

local function Copy(to, from)
    if not (from and from:IsShown()) then return false end
    local atlas = from.GetAtlas and from:GetAtlas()
    if atlas then
        to:SetAtlas(atlas)
        return true
    end
    local tex = from:GetTexture()
    if not tex then return false end
    to:SetTexture(tex)
    to:SetTexCoord(from:GetTexCoord())
    return true
end

local function Slot(b)
    if b.SpecialActionIcon and b.SpecialActionIcon:IsShown() then return nil, b.SpecialActionIcon end
    local id = b.action
    if ns.API.IsSafeNumber(id) and id > 0 then return id end
    return nil, b.icon
end

local function Fill(btn, from)
    local id, art = Slot(from)
    if btn.slot ~= id then
        btn.slot = id
        btn:UpdateAction()
    end
    local ok, drawn = false, false
    if art then ok, drawn = pcall(Copy, btn.face, art) end
    drawn = ok and drawn or false
    btn.face:SetShown(drawn)
    local a = (drawn or id and btn:HasAction()) and 1 or Kit.EmptyAlpha()
    for _, f in ipairs({ btn, btn.gkOver, btn.slotBg }) do
        if f:GetAlpha() ~= a then f:SetAlpha(a) end
    end
    local down = from:GetButtonState() == "PUSHED"
    if down and not btn.down and btn.gkPop then btn.gkPop() end
    btn.down = down
end

local function ButtonKey(i) return ns.Pad.NativeKey("GAMEPADACTIONBUTTON" .. i) or KEYS[i] end
local function HoldKey(i) return ns.Pad.NativeKey(HOLDS[i][2]) or HOLDS[i][1] end
local function Badge(key, size) return ns.Pad.Art(key, size) or Kit.ShortKey(key) end

local function Glyphs(self)
    for i, btn in ipairs(self.padBar.buttons) do
        local key = ButtonKey(i)
        if self.padExit and not InCombatLockdown() then self.padExit:SetAttribute("key" .. i, key) end
        btn.keyText:SetWidth(0)
        btn.keyText:ClearAllPoints()
        if Kit.comb then btn.keyText:SetPoint("CENTER", btn.gkOver, "TOP", 0, -BADGE_OUT)
        else btn.keyText:SetPoint("CENTER", btn.gkOver, "TOPRIGHT", -BADGE_OUT, -BADGE_OUT) end
        btn.keyText:SetText(Badge(key, BADGE))
    end
    for i, fs in ipairs(self.padBar.holds) do
        fs:SetText(Badge(HoldKey(i), HOLD_BADGE))
    end
end

local function Lights(bar)
    local mode = _G.GamepadMode
    local manager = mode and mode.FrameControlsManager
    local busy = ns.Pad.active or manager and manager.isUIFocused
    local keys = busy and BUSY or 1
    if bar.keysAlpha ~= keys then
        bar.keysAlpha = keys
        for _, btn in ipairs(bar.buttons) do btn.keyText:SetAlpha(keys) end
    end
    for i, fs in ipairs(bar.holds) do
        local ask = not busy and mode and mode[HOLDS[i][3]]
        local ok, down = false, false
        if ask then ok, down = pcall(ask) end
        local a = ok and down and 1 or busy and BUSY or REST
        if fs:GetAlpha() ~= a then fs:SetAlpha(a) end
    end
end

local function Build(self, g, make)
    local bar = CreateFrame("Frame", "GonkastUIPadBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, { x = self.bar.canvasX, y = self.bar.canvasY, w = self.bar:GetWidth(), h = self.bar:GetHeight() })
    bar:SetFrameLevel(self.bar:GetFrameLevel() + 14)
    bar:EnableMouse(false)
    bar:SetAlpha(0)
    bar.buttons = {}
    for i = 1, NUM do
        local btn = make(bar, i, "GonkastUIPadButton" .. i, function(b)
            b.GetAction = function() return b.slot and "action" or "empty", b.slot end
        end)
        if not btn then return end
        btn:EnableMouse(false)
        local holder = CreateFrame("Frame", nil, bar)
        C.Place(holder, nil, bar, btn.iconBox)
        holder:SetFrameLevel(btn:GetFrameLevel() + 1)
        btn.face = holder:CreateTexture(nil, "ARTWORK")
        btn.face:SetAllPoints(holder)
        if Kit.comb then
            holder.canvasX, holder.canvasY = btn.iconBox.x, btn.iconBox.y
            btn.face:AddMaskTexture(Kit.HexMask(holder, btn.iconBox))
        end
        btn.face:Hide()
        bar.buttons[i] = btn
    end
    local top = CreateFrame("Frame", nil, bar)
    top:SetAllPoints(bar)
    top:SetFrameLevel(bar:GetFrameLevel() + 6)
    top.canvasX, top.canvasY = bar.canvasX, bar.canvasY
    C.Image(bar, "actionbar-page-medallion", "ARTWORK")
    bar.page = C.Text(top, "actionbar-page-number")
    bar.holds = {}
    local pm = C.Get("actionbar-page-medallion")
    for i = 1, pm and 2 or 0 do
        local fs = top:CreateFontString(nil, "OVERLAY")
        C.StyleText(fs, C.TEXT.small)
        C.Paint(fs, "text")
        local x = i == 1 and pm.x + 6 or pm.x + pm.w - 6
        fs:SetPoint("CENTER", top, "TOPLEFT", x - (bar.canvasX or 0), -(pm.y + pm.h + 10 - (bar.canvasY or 0)))
        bar.holds[i] = fs
    end
    return bar
end

local function Mute(self, f, e)
    if self.padMuted or InCombatLockdown() then return end
    self.padMuted = true
    for _, frame in ipairs({ f, e }) do
        for _, bar in pairs(frame.PageUnit.actionBars or {}) do
            for _, b in ipairs(bar.actionButtons or {}) do b:EnableMouse(false) end
        end
    end
    local t = f.PageUnit.PageTracker
    if t and t.ChangePageButton then t.ChangePageButton:EnableMouse(false) end
end

local function Editing()
    local f = _G.EditModeManagerFrame
    return f and f:IsShown() or false
end

local function Placer()
    local e = _G.GamepadActionBarEditFrame
    return e and e.PageUnit and e or nil
end

local function Cell(row, box, key, hex)
    local ib = Kit.IconBox(box, key)
    if hex then ib = { x = ib.x - 1, y = ib.y - 1, w = ib.w + 2, h = ib.h + 2 } end
    local c = CreateFrame("Frame", nil, row)
    C.Place(c, nil, row, box)
    local gold = C.SELECT_COLOR
    c.rim = c:CreateTexture(nil, "BACKGROUND", nil, -2)
    c.rim:SetPoint("TOPLEFT", -BOARD.rim, BOARD.rim)
    c.rim:SetPoint("BOTTOMRIGHT", BOARD.rim, -BOARD.rim)
    if hex then
        c.rim:SetTexture(C.SkinTga("hexagon"))
        c.rim:SetVertexColor(gold[1], gold[2], gold[3])
    else
        c.rim:SetColorTexture(gold[1], gold[2], gold[3])
    end
    c.rim:Hide()
    local bg = c:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.Place(bg, nil, c, ib)
    bg:SetColorTexture(0.06, 0.06, 0.06)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    C.Place(c.icon, nil, c, ib)
    c.icon:Hide()
    if hex then
        local mask = Kit.HexMask(c, ib)
        bg:AddMaskTexture(mask)
        c.icon:AddMaskTexture(mask)
    end
    local u, v = 0.42, 0.42
    if ib.w > ib.h then v = v * ib.h / ib.w else u = u * ib.w / ib.h end
    c.crop = { 0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v }
    local art = c:CreateTexture(nil, "OVERLAY")
    art:SetAllPoints(c)
    C.ApplyTexture(art, key)
    C.Shadow(c, art, key)
    C.InnerShadow(c, art, key, "ARTWORK", 1)
    local side = math.min(ib.w, ib.h)
    c.fixed = c:CreateTexture(nil, "OVERLAY", nil, 2)
    c.fixed:SetAtlas(FIXED)
    c.fixed:SetSize(side, side)
    c.fixed:SetPoint("CENTER")
    c.fixed:Hide()
    c.count = c:CreateFontString(nil, "OVERLAY")
    C.StyleText(c.count, C.TEXT.small)
    C.Paint(c.count, "text")
    c.count:SetPoint("BOTTOMRIGHT", c.icon, "BOTTOMRIGHT", -1, 2)
    return c
end

local function Label(parent, x, y, size)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, size)
    C.Paint(fs, "text")
    fs:SetPoint("CENTER", parent, "TOPLEFT", x - parent.canvasX, parent.canvasY - y)
    return fs
end

local function BuildBoard()
    local hex = Kit.comb and true or false
    local key = hex and "skin/hex_frame" or "skin/04_square_frame"
    local _, _, _, _, _, t = C.Texture(key)
    local x, y, w = BOARD.x, BOARD.y, BOARD.w
    local h = w * (t and t.h / t.w or 1)
    local high = #ROWS * (h + BOARD.gap)
    local board = C.Group("PadBoard", "BOTTOM", FRONT)
    board:Hide()
    Kit.RowShade(board, x - 130, y - 70, NUM * BOARD.step + 140, high + 80)
    board.rows, board.heads = {}, {}
    for j, def in ipairs(ROWS) do
        local top = y + (j - 1) * (h + BOARD.gap)
        local row = CreateFrame("Frame", nil, board)
        C.Place(row, nil, board, { x = x, y = top, w = (NUM - 1) * BOARD.step + w, h = h })
        row.cells = {}
        for i = 1, NUM do row.cells[i] = Cell(row, { x = x + (i - 1) * BOARD.step, y = top, w = w, h = h }, key, hex) end
        row.anchor = def[1]
        row.label = Label(row, x - BOARD.label, top + h / 2, C.TEXT.head)
        board.rows[j] = row
    end
    for i = 1, NUM do board.heads[i] = Label(board, x + (i - 1) * BOARD.step + w / 2, y - BOARD.head, C.TEXT.small) end
    board.line = Label(board, x + ((NUM - 1) * BOARD.step + w) / 2, y - BOARD.line, C.TEXT.title)
    local medal, k = board:CreateTexture(nil, "ARTWORK"), BOARD.medal
    local mx, my = x - BOARD.hub, y + (high - BOARD.gap) / 2
    C.Place(medal, nil, board, { x = mx - k / 2, y = my - k / 2, w = k, h = k })
    C.ApplyTexture(medal, "skin/stone_medallion")
    C.Shadow(board, medal, "skin/stone_medallion")
    board.page = Label(board, mx, my, C.TEXT.head)
    return board
end

local function BoardGlyphs(board)
    for i, fs in ipairs(board.heads) do fs:SetText(Badge(ButtonKey(i), BADGE)) end
    for j, def in ipairs(ROWS) do
        local text = {}
        for n = 2, #def do text[#text + 1] = Badge(HoldKey(def[n]), HOLD_BADGE) end
        board.rows[j].label:SetText(table.concat(text, " + "))
    end
end

local function PaintCell(c, from)
    local special = from.SpecialActionIcon
    local own = not (special and special:IsShown())
    local art = own and from.icon or special
    local ok, drawn = pcall(Copy, c.icon, art)
    drawn = ok and drawn or false
    if drawn and own and not art:GetAtlas() then c.icon:SetTexCoord(unpack(c.crop)) end
    c.icon:SetShown(drawn)
    local lock = from.PermaboundOverlay
    local fixed = lock and lock:IsShown() or false
    c.fixed:SetShown(fixed)
    c.icon:SetDesaturated(fixed)
    c.icon:SetAlpha(fixed and BOARD.dim or 1)
    local n = own and drawn and from.Count and from.Count:GetText()
    c.count:SetText(ns.API.IsSafeString(n) and n or "")
end

local function BarAt(unit, anchor)
    for _, bar in pairs(unit.actionBars or {}) do
        if bar.actionButtons and bar:IsShown() and bar:GetParent() == anchor then return bar end
    end
end

local function PageLine(unit)
    local t, text = unit.PageTracker, {}
    for _, slot in ipairs(t and t.slots or {}) do
        if slot:IsShown() then
            local name = slot == t.specialSlot and "S" or tostring(slot.num)
            text[#text + 1] = (slot.num == t.currentPage and PAGE_ON or PAGE_OFF):format(name)
        end
    end
    return ("%s + %s + %s%s     %s"):format(Badge("PADLSHOULDER", HOLD_BADGE), Badge("PADRSHOULDER", HOLD_BADGE),
        Badge("PADDLEFT", HOLD_BADGE), Badge("PADDRIGHT", HOLD_BADGE), table.concat(text, "   "))
end

local function ShowBoard(self, e)
    local board = self.padBoard
    if not e then
        if board and board:IsShown() then board:Hide() end
        return
    end
    if not board then
        board = BuildBoard()
        self.padBoard = board
    end
    local fresh = not board:IsShown()
    if fresh then
        BoardGlyphs(board)
        board:Show()
    end
    local unit, page = e.PageUnit, Page(e)
    if page ~= board.now then
        board.now, fresh = page, true
        board.page:SetText(page)
    end
    if fresh then board.line:SetText(PageLine(unit)) end
    board.turn = (board.turn or 0) % #ROWS + 1
    for j, row in ipairs(board.rows) do
        local bar = BarAt(unit, unit[row.anchor])
        local on = bar ~= nil and bar == unit.activeBar
        local a = on and 1 or bar and BOARD.dim or 0
        if row:GetAlpha() ~= a then row:SetAlpha(a) end
        if row.on ~= on then
            row.on = on
            for _, c in ipairs(row.cells) do c.rim:SetShown(on) end
        end
        if bar and (fresh or bar ~= row.bar or board.turn == j) then
            for i, c in ipairs(row.cells) do
                local b = bar.actionButtons[i]
                if b then PaintCell(c, b) end
            end
        end
        row.bar = bar
    end
end

local function Update(self)
    local bar, f, e = self.padBar, Native(), Placer()
    if not f then
        self.padWant, self.placing = false, false
        ShowBoard(self)
        return
    end
    self.placing = e and e:IsShown() or false
    if e and e.PageUnit:GetAlpha() ~= 0 then e.PageUnit:SetAlpha(0) end
    ShowBoard(self, self.placing and e)
    local want = Editing() and 1 or 0
    if f:GetAlpha() ~= want then f:SetAlpha(want) end
    Mute(self, f, e)
    local on = ns.Pad.InUse()
    if on and not self.padWant then Glyphs(self) end
    self.padWant = on
    if not on then return end
    local from = ActiveBar(self, f)
    if not from then return end
    for i, btn in ipairs(bar.buttons) do
        local b = from.actionButtons[i]
        if b then Fill(btn, b) end
    end
    if bar.page then bar.page:SetText(Page(f)) end
    Lights(bar)
end

local function Blend(self, el)
    local to, now = self.padWant and 1 or 0, self.padShare or 0
    local veil = self.placing and 0 or 1
    if to == now and veil == (self.padVeil or 1) then return end
    if veil ~= (self.padVeil or 1) then
        for _, name in ipairs(BEHIND) do
            if _G[name] then _G[name]:SetAlpha(veil) end
        end
    end
    self.padVeil = veil
    if to > now then now = math.min(1, now + el / FADE)
    elseif to < now then now = math.max(0, now - el / FADE) end
    self.padShare = now
    self.padBar:SetAlpha(now * veil)
    self.bar:SetAlpha((1 - now) * veil)
    for i = 2, 3 do
        local row = self.rows and self.rows[i]
        if row then row.bar:SetAlpha((1 - now) * veil) end
    end
end

Kit.PadBar = function(self, g, make)
    if not (ns.Pad and _G.InputUtil) then return end
    local wait = 0
    CreateFrame("Frame", "GonkastUIPadBarWatch", UIParent):SetScript("OnUpdate", function(_, el)
        wait = wait + el
        if wait < EVERY then return end
        local past = wait
        wait = 0
        if not self.padBar then
            if not Native() or InCombatLockdown() or self.padFailed then return end
            self.padBar = Build(self, g, make)
            self.padFailed = not self.padBar
            if self.padFailed then return end
            BuildExit(self, Native())
        end
        Update(self)
        Blend(self, past)
    end)
end
