local _, ns = ...

local C = ns.Canvas
local Kit = ns.ActionBarKit
local NUM = Kit.NUM

local KEYS = { "PADDLEFT", "PADDUP", "PADDRIGHT", "PADDDOWN", "PAD3", "PAD4", "PAD2", "PAD1" }
local HOLDS = { { "PADLTRIGGER", "GAMEPADLEFTMOD", "IsLeftModifierDown" }, { "PADRTRIGGER", "GAMEPADRIGHTMOD", "IsRightModifierDown" } }
local EMPTY_DIM, FADE, EVERY = 0.3, 0.12, 0.03
local REST, BUSY = 0.45, 0.3
local BADGE, HOLD_BADGE, BADGE_OUT = 26, 24, 7

local function Native()
    local f = ns.Pad and ns.Pad.Native() and _G.GamepadMainActionBarFrame
    return f and f.PageUnit and f or nil
end

local function ActiveBar(f)
    local bar = f.PageUnit.activeBar
    return bar and bar.actionButtons and bar or nil
end

local function Page(f)
    local t = f.PageUnit.PageTracker
    local page = t and t.currentPage
    local last = t and t.specialSlot and t.specialSlot.num
    return page and (page == last and "S" or tostring(page)) or ""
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
    local a = (drawn or id and btn:HasAction()) and 1 or EMPTY_DIM
    for _, f in ipairs({ btn, btn.gkOver, btn.slotBg }) do
        if f:GetAlpha() ~= a then f:SetAlpha(a) end
    end
    local down = from:GetButtonState() == "PUSHED"
    if down and not btn.down and btn.gkPop then btn.gkPop() end
    btn.down = down
end

local function Glyphs(self)
    for i, btn in ipairs(self.padBar.buttons) do
        local key = ns.Pad.NativeKey("GAMEPADACTIONBUTTON" .. i) or KEYS[i]
        btn.keyText:SetWidth(0)
        btn.keyText:ClearAllPoints()
        if Kit.comb then btn.keyText:SetPoint("CENTER", btn.gkOver, "TOP", 0, -BADGE_OUT)
        else btn.keyText:SetPoint("CENTER", btn.gkOver, "TOPRIGHT", -BADGE_OUT, -BADGE_OUT) end
        btn.keyText:SetText(ns.Pad.Icon(key, nil, BADGE) or Kit.ShortKey(key))
    end
    for i, fs in ipairs(self.padBar.holds) do
        local key = ns.Pad.NativeKey(HOLDS[i][2]) or HOLDS[i][1]
        fs:SetText(ns.Pad.Icon(key, nil, HOLD_BADGE) or Kit.ShortKey(key))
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
    bar:SetAllPoints(self.bar)
    bar.canvasX, bar.canvasY = self.bar.canvasX, self.bar.canvasY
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

local function Mute(self, f)
    if self.padMuted or InCombatLockdown() then return end
    self.padMuted = true
    for _, bar in pairs(f.PageUnit.actionBars or {}) do
        for _, b in ipairs(bar.actionButtons or {}) do b:EnableMouse(false) end
    end
    local t = f.PageUnit.PageTracker
    if t and t.ChangePageButton then t.ChangePageButton:EnableMouse(false) end
end

local function Editing()
    local f = _G.EditModeManagerFrame
    return f and f:IsShown() or false
end

local function Update(self)
    local bar, f = self.padBar, Native()
    if not f then
        self.padWant = false
        return
    end
    local want = Editing() and 1 or 0
    if f:GetAlpha() ~= want then f:SetAlpha(want) end
    Mute(self, f)
    local on = ns.Pad.InUse()
    if on and not self.padWant then Glyphs(self) end
    self.padWant = on
    if not on then return end
    local from = ActiveBar(f)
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
    if to == now then return end
    now = to > now and math.min(1, now + el / FADE) or math.max(0, now - el / FADE)
    self.padShare = now
    self.padBar:SetAlpha(now)
    for _, b in ipairs({ self.bar, self.bar2 }) do b:SetAlpha(1 - now) end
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
        end
        Update(self)
        Blend(self, past)
    end)
end
