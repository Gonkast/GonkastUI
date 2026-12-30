local _, ns = ...

local M = ns:NewModule("ActionBars")
M.label = "Action bar"
M.standDowns = { "MyCustomFrames", "Bartender4", "Dominos" }
M.defaults = { profile = {
    pages = 3,
    modGems = true,
    mouseHold = true,
    comb = true,
    sameBars = false, hideEmpty = false,
} }

local C = ns.Canvas
local LAB = LibStub("LibActionButton-1.0", true)
local Kit = ns.ActionBarKit
local NUM = Kit.NUM

local HEX = "skin/hex_frame"
local COMB = { x = 960, y = 928, w = 62, stepX = 64, stepY = 56, hub = 45 }
local comb

M.CombBox = function(i)
    local _, _, _, _, _, t = C.Texture(HEX)
    local h = COMB.w * (t and t.h / t.w or 87 / 76)
    local row, col = math.floor((i - 1) / 4), (i - 1) % 4
    local left = COMB.x - (3.5 * COMB.stepX + COMB.w) / 2
    return { x = left + (col + row / 2) * COMB.stepX, y = COMB.y + row * COMB.stepY, w = COMB.w, h = h }
end

Kit.CombBox = M.CombBox

M.CombHub = function(pm)
    local a, z = M.CombBox(1), M.CombBox(NUM)
    return a.x - COMB.hub - (pm.x + pm.w / 2), (a.y + z.y + z.h) / 2 - (pm.y + pm.h / 2)
end

local function MoveToComb()
    local pm = C.Get("actionbar-page-medallion")
    if not pm then return end
    comb = true
    Kit.comb = true
    local dx, dy = M.CombHub(pm)
    for _, n in ipairs({ "medallion", "number", "up", "down", "dot-1", "dot-2", "dot-3" }) do
        local e = C.Get("actionbar-page-" .. n)
        if e then
            local m = {}
            for k, v in pairs(e) do m[k] = v end
            m.x, m.y = e.x + dx, e.y + dy
            C.Override("actionbar-page-" .. n, m)
        end
    end
    for i = 1, NUM do
        local b, key = M.CombBox(i), C.Get("action-" .. i .. "-key")
        C.Override("action-" .. i, b)
        C.Override("action-" .. i .. "-frame", { x = b.x, y = b.y, w = b.w, h = b.h, tex = HEX })
        if key then
            C.Override("action-" .. i .. "-key", { x = b.x, y = b.y + 7, w = b.w, h = 0, font = key.font, align = "CENTER" })
        end
    end
end

local SPECIAL = "[vehicleui][overridebar][possessbar][shapeshift][bonusbar:5]special;"
local TURN = [[
    if newstate == "special" then
        newstate = HasVehicleActionBar() and GetVehicleBarIndex()
            or HasOverrideActionBar() and GetOverrideBarIndex()
            or HasTempShapeshiftActionBar() and GetTempShapeshiftBarIndex()
            or HasBonusActionBar() and GetBonusBarIndex()
            or 12
    end
    self:SetAttribute("state", newstate)
    control:ChildUpdate("state", newstate)
]]
local HOLD_TURN = [[
    if newstate ~= "special" then
        local third = self:GetAttribute("hold1") or self:GetAttribute("hold4")
            or self:GetAttribute("altkey") and SecureCmdOptionParse("[mod:alt]1;0") == "1"
        local fourth = self:GetAttribute("hold2") or self:GetAttribute("hold3")
        if third or fourth then
            local shift = SecureCmdOptionParse("[mod:shift]1;0") == "1"
            local ctrl = SecureCmdOptionParse("[mod:ctrl]1;0") == "1"
            local pair
            if shift and ctrl then pair = "6"
            elseif third and fourth then pair = self:GetAttribute("pair5")
            elseif shift then pair = self:GetAttribute(third and "pair1" or "pair2")
            elseif ctrl then pair = self:GetAttribute(third and "pair3" or "pair4") end
            newstate = pair or (fourth and "5" or "4")
        end
    end
]] .. TURN

local FORMS = {
    DRUID = { { "bonusbar:1,stealth:1", 8 }, { "bonusbar:1", 7 }, { "bonusbar:3", 9 } },
    ROGUE = { { "bonusbar:1", 7 } },
    EVOKER = { { "bonusbar:1", 7 } },
    WARRIOR = ns.IsForever and { { "bonusbar:1", 7 }, { "bonusbar:2", 8 }, { "bonusbar:3", 9 } } or nil,
}
local function Forms() return FORMS[select(2, UnitClass("player"))] or {} end

local MODS = { "ALT-CTRL-SHIFT-", "ALT-CTRL-", "ALT-SHIFT-", "CTRL-SHIFT-", "ALT-", "CTRL-", "SHIFT-" }

local PAIRS = 5

local function ExtraPages()
    local pages = {}
    for i = 5, 7 do
        if _G["MultiBar" .. i] then pages[#pages + 1] = i + 8 end
    end
    local _, class = UnitClass("player")
    local used = { [10] = class == "DRUID" }
    for _, form in ipairs(Forms()) do used[form[2]] = true end
    for page = 10, 7, -1 do
        if not used[page] then pages[#pages + 1] = page end
    end
    return pages
end

local function ModConditions(alt)
    local s = "[mod:shift,mod:ctrl]6;"
    if alt then
        local pages = ExtraPages()
        if pages[1] then s = s .. ("[mod:shift,mod:alt]%d;"):format(pages[1]) end
        if pages[3] then s = s .. ("[mod:ctrl,mod:alt]%d;"):format(pages[3]) end
        s = s .. "[mod:alt]4;"
    end
    return s .. "[mod:ctrl]3;[mod:shift]2;"
end

local function PageDriver(dynamic, keys)
    local s = SPECIAL
    if dynamic then
        s = s .. ModConditions(keys)
    else
        for page = 2, 6 do s = s .. ("[bar:%d]%d;"):format(page, page) end
    end
    for _, form in ipairs(Forms()) do s = s .. ("[%s]%d;"):format(form[1], form[2]) end
    return s .. "1"
end

local attic = CreateFrame("Frame")
attic:Hide()

local OLD_BARS = {
    { "MainMenuBar", "ActionButton", events = { "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID" } },
    { "MainActionBar", events = {} }, { "BagsBar" },
    { "MultiBarBottomLeft" }, { "MultiBarBottomRight" }, { "MultiBarLeft" }, { "MultiBarRight" },
    { "MultiBar5" }, { "MultiBar6" }, { "MultiBar7" },
}

local function StowButton(b)
    b:UnregisterAllEvents()
    b:Hide()
    local put = b.SetAttributeNoHandler or b.SetAttribute
    put(b, "statehidden", true)
end

local function StowOldBars()
    for _, old in ipairs(OLD_BARS) do
        local bar, name = _G[old[1]], old[2] or old[1] .. "Button"
        if bar then
            for _, event in ipairs(old.events or {}) do pcall(bar.UnregisterEvent, bar, event) end
            if not old.events then bar:UnregisterAllEvents() end
            if bar.system then ns.Blizzard.Purge(bar, "isShownExternal") end
            local Hide = bar.HideBase or bar.Hide
            Hide(bar)
            bar:SetParent(attic)
        end
        for i = 1, 12 do
            if _G[name .. i] then StowButton(_G[name .. i]) end
        end
    end
end

local function CountPos()
    local e = C.Get("action-4-charges")
    return {
        font = { font = C.FontPath(), size = e and e.font or 11, flags = "OUTLINE" },
        color = C.Color("text"),
        position = { anchor = comb and "BOTTOM" or "BOTTOMRIGHT", relAnchor = comb and "BOTTOM" or "BOTTOMRIGHT", offsetX = comb and 0 or -1, offsetY = 2 },
        justifyH = comb and "CENTER" or "RIGHT",
    }
end

local function ButtonConfig(i)
    return {
        outOfRangeColoring = "button",
        tooltip = "enabled",
        showGrid = true,
        colors = { range = { 0.8, 0.1, 0.1 }, mana = { 0.5, 0.5, 1.0 } },
        hideElements = { macro = true, hotkey = true, equipped = false, border = false, borderIfEmpty = true },
        keyBoundTarget = "ACTIONBUTTON" .. i,
        keyBoundClickButton = "Keybind",
        flyoutDirection = "UP",
        actionButtonUI = true,
        text = {
            count = CountPos(),
        },
    }
end

local KEY_SIZE = 12
local MOD_GEM_SIZE, MOD_GEM_STEP, MOD_GEM_X = 32, 19, -10

local function PlaceModGem(self, g)
    local pm, k = C.Get("actionbar-page-medallion"), MOD_GEM_SIZE
    C.Place(g, nil, self.bar, {
        x = pm.x + pm.w / 2 + MOD_GEM_X + g.x * MOD_GEM_STEP - k / 2,
        y = pm.y + pm.h / 2 + g.y * MOD_GEM_STEP - k / 2, w = k, h = k,
    })
end

local function UpdateKeys(self)
    for i, btn in ipairs(self.buttons) do
        if btn.keyText then
            local b = btn.__binding or ("ACTIONBUTTON" .. i)
            local c = ns.Pad and ns.Pad.InUse() and self.padChord and self.padChord[b]
            if c then
                local fs = btn.keyText
                if fs.__gonkFixed then fs:SetWidth(0) end
                fs:SetText(ns.Pad.Icon(c.key, c.mod, c.mod == "" and 24 or 19) or Kit.ShortKey(c.mod .. c.key))
            elseif self.plainKeys and self.plainKeys[i] then
                Kit.KeyText(btn.keyText, b)
                btn.keyText:SetText(Kit.ShortKey(self.plainKeys[i]))
            else
                Kit.KeyText(btn.keyText, b)
            end
        end
    end
end

local function PadKey(self, key)
    local taken = ns.Pad and ns.Pad.Native() or self.padHold or self.dynamic and _G.ConsolePort
    return taken and (key:find("^PAD") or key:find("%-PAD")) and true or false
end

local HOLD_KEYS = {
    { name = "GonkastUIMouseHold4", key = "BUTTON4" },
    { name = "GonkastUIMouseHold5", key = "BUTTON5" },
    { name = "GonkastUIPadFourth" },
    { name = "GonkastUIPadThird" },
}

local function LockBars(self)
    self.pendingLock = InCombatLockdown()
    if self.pendingLock then return end
    local locked = GetCVarBool and GetCVarBool("lockActionBars") or nil
    for _, btn in ipairs(self.buttons) do btn:SetAttribute("buttonlock", locked) end
end

local HOLD_CLICK = [[
    owner:SetAttribute("hold" .. self:GetAttribute("holdslot"), down and "1" or nil)
    local held = "0"
    for i = 1, 4 do
        if owner:GetAttribute("hold" .. i) then held = held .. i end
    end
    owner:SetAttribute("state-hold", held)
]]

local function BuildHolds(self)
    for i, h in ipairs(HOLD_KEYS) do
        local b = CreateFrame("Button", h.name, UIParent, "SecureActionButtonTemplate")
        b:RegisterForClicks("AnyDown", "AnyUp")
        b:Hide()
        b:SetAttribute("holdslot", tostring(i))
        SecureHandlerWrapScript(b, "OnClick", self.bar, HOLD_CLICK)
    end
end

local function ClearHolds(self)
    for i = 1, #HOLD_KEYS do self.bar:SetAttribute("hold" .. i, nil) end
    self.bar:SetAttribute("state-hold", "0")
end

local function BindHolds(self)
    for _, h in ipairs(HOLD_KEYS) do
        if h.key then
            SetOverrideBindingClick(self.bar, false, h.key, h.name, "LeftButton")
            for _, m in ipairs(MODS) do
                SetOverrideBindingClick(self.bar, false, m .. h.key, h.name, "LeftButton")
            end
        end
    end
end

local function PlainKeys(self)
    local mouse, out = self.db.profile.mouseHold ~= false, {}
    for i in ipairs(self.buttons) do
        for _, key in ipairs({ GetBindingKey("ACTIONBUTTON" .. i) }) do
            local held = mouse and (key == "BUTTON4" or key == "BUTTON5")
            if not out[i] and key ~= "" and not key:find("^%u+%-.") and not key:find("^PAD") and not held then out[i] = key end
        end
        if not out[i] and (GetBindingAction(tostring(i)) or "") == "" then out[i] = tostring(i) end
    end
    return out
end

local function ApplyModKeys(self)
    local keys = self.db.profile.mouseHold == false
    if self.modKeys == keys then return end
    self.modKeys = keys
    local bar, driver = self.bar, PageDriver(true, keys)
    local pages = ExtraPages()
    bar:SetAttribute("altkey", keys and "1" or nil)
    for i = 1, PAIRS do bar:SetAttribute("pair" .. i, pages[i] and tostring(pages[i]) or nil) end
    self.driver = driver
    RegisterStateDriver(bar, "page", driver)
end

local function BindWithMods(self, key, btn)
    local alt = key:match("^ALT%-") or ""
    for _, m in ipairs({ "CTRL-", "SHIFT-", "CTRL-SHIFT-" }) do
        SetOverrideBindingClick(self.bar, false, alt .. m .. key:sub(#alt + 1), btn:GetName(), "Keybind")
    end
end

local function ReassignBindings(self)
    if InCombatLockdown() then self.pendingBindings = true return end
    self.pendingBindings = false
    if self.dynamic then ApplyModKeys(self) end
    ClearOverrideBindings(self.bar)
    for i, btn in ipairs(self.buttons) do
        for _, key in ipairs(btn.off and {} or { GetBindingKey(btn.__binding or ("ACTIONBUTTON" .. i)) }) do
            if key and key ~= "" and not PadKey(self, key) then
                SetOverrideBindingClick(self.bar, false, key, btn:GetName(), "Keybind")
            end
        end
    end
    for i, b in ipairs(self.petButtons or {}) do
        for _, key in ipairs({ GetBindingKey("BONUSACTIONBUTTON" .. i) }) do
            if key and key ~= "" then SetOverrideBindingClick(self.bar, false, key, b:GetName()) end
        end
    end
    for i, b in ipairs(self.stanceButtons or {}) do
        for _, key in ipairs({ GetBindingKey("SHAPESHIFTBUTTON" .. i) }) do
            if key and key ~= "" and not PadKey(self, key) then
                SetOverrideBindingClick(self.bar, false, key, b:GetName(), "Keybind")
            end
        end
    end
    if self.dynamic then
        self.plainKeys = PlainKeys(self)
        for i, btn in ipairs(self.buttons) do
            local keys = { GetBindingKey("ACTIONBUTTON" .. i) }
            local plain = self.plainKeys[i]
            for _, key in ipairs(keys) do if key == plain then plain = nil end end
            if plain then
                SetOverrideBindingClick(self.bar, false, plain, btn:GetName(), "Keybind")
                keys[#keys + 1] = plain
            end
            for _, key in ipairs(keys) do
                local usable = key ~= "" and not PadKey(self, key)
                if usable and not self.modKeys and not key:find("SHIFT%-.") and not key:find("CTRL%-.") then
                    BindWithMods(self, key, btn)
                elseif usable and self.modKeys and not key:find("^%u+%-.") then
                    for _, m in ipairs(MODS) do
                        SetOverrideBindingClick(self.bar, false, m .. key, btn:GetName(), "Keybind")
                    end
                end
            end
        end
        if self.db.profile.mouseHold ~= false then BindHolds(self) end
    elseif _G.GonkastUIPageUp and _G.GonkastUIPageDown then
        SetOverrideBindingClick(self.bar, true, "ALT-MOUSEWHEELUP", "GonkastUIPageDown", "LeftButton")
        SetOverrideBindingClick(self.bar, true, "ALT-MOUSEWHEELDOWN", "GonkastUIPageUp", "LeftButton")
    end
    UpdateKeys(self)
    Kit.PetKeys(self)
    Kit.StanceKeys(self)
end

local NUM_PAGES = 6
local FADE_TIME, FADE_FROM, GOLD_TIME = 0.3, 0.35, 0.5
local EMPTY_DIM = 0.3
local PEEK_SCALE = 0.45

local function PageFade(self)
    local f = self.fadeFrame or CreateFrame("Frame", nil, self.bar)
    self.fadeFrame = f
    local t = 0
    if self.pageText then C.Paint(self.pageText, "title") end
    for _, btn in ipairs(self.buttons) do
        if btn.icon and not btn.side then btn.icon:SetAlpha(FADE_FROM) end
    end
    f:SetScript("OnUpdate", function(_, elapsed)
        t = t + elapsed
        local k = math.min(1, t / FADE_TIME)
        for _, btn in ipairs(self.buttons) do
            if btn.icon and not btn.side then btn.icon:SetAlpha(FADE_FROM + (1 - FADE_FROM) * k) end
        end
        if t >= GOLD_TIME then
            if self.pageText then C.Paint(self.pageText, "text") end
            f:SetScript("OnUpdate", nil)
        end
    end)
end

Kit.EmptyAlpha = function(usual)
    return M.db.profile.hideEmpty and not M.dragging and 0 or usual or EMPTY_DIM
end

local function LetThrough(btn, on)
    if not btn.still or on == (btn.gkThrough or false) or InCombatLockdown() then return end
    if on and not btn:IsMouseClickEnabled() then return end
    btn.gkThrough = on
    btn:SetMouseClickEnabled(not on)
    btn:SetMouseMotionEnabled(not on)
end

local function DimEmpty(self, btn)
    if not btn.gkEdge then return end
    local a = (self.dragging or btn:HasAction()) and 1 or Kit.EmptyAlpha(btn.slotted and 1)
    btn:SetAlpha(a)
    btn.gkEdge:SetAlpha(a)
    if btn.slotBg then btn.slotBg:SetAlpha(a) end
    LetThrough(btn, a == 0)
end

local function Span(row)
    local x0, y0, x1, y1
    for i = 1, row.shape.n do
        local btn = row.buttons[i]
        if btn and btn:GetAlpha() > 0 then
            local b = btn.cell
            x0, y0 = math.min(x0 or b.x, b.x), math.min(y0 or b.y, b.y)
            x1, y1 = math.max(x1 or 0, b.x + b.w), math.max(y1 or 0, b.y + b.h)
        end
    end
    return x0 and { x0, y0, x1, y1 } or nil
end

local BLOCK = 3
local function Together(self)
    local k, x, y
    for i = 1, BLOCK do
        local row = self.rows[i]
        if row and row.shape.on then
            if row.shape.own then return false end
            local k2, x2, y2 = C.Placed(row.def.key)
            if k and (k ~= k2 or x ~= x2 or y ~= y2) then return false end
            k, x, y = k2, x2, y2
        end
    end
    return true
end

local function FitShade(self)
    if not self.shaded then return end
    local spans = {}
    for i, row in pairs(self.rows) do
        if row.shade and row.shape.on then spans[i] = Span(row) end
    end
    if Together(self) then
        local all
        for i = 1, BLOCK do
            local b = spans[i]
            if b then
                all = all and { math.min(all[1], b[1]), math.min(all[2], b[2]), math.max(all[3], b[3]), math.max(all[4], b[4]) } or b
            end
            spans[i] = nil
        end
        spans[1] = all
    end
    for i, row in pairs(self.rows) do
        local b = spans[i]
        if row.shade then row.shade:SetShown(b ~= nil) end
        if b then Kit.RowShade(row.bar, b[1], b[2], b[3] - b[1], b[4] - b[2], row.shade) end
    end
end

local function DimAll(self)
    for _, btn in ipairs(self.buttons) do DimEmpty(self, btn) end
    FitShade(self)
end

local SAME = { [2] = 6, [3] = 5, [5] = 3, [6] = 2 }
local function Slot(self, page, i)
    return ((self.db.profile.sameBars and SAME[page] or page) - 1) * 12 + i
end

local function NextPage()
    local page = GetActionBarPage and GetActionBarPage() or 1
    return page % NUM_PAGES + 1
end

local function UpdatePeek(self)
    local peek = self.peek
    if not peek then return end
    local page = NextPage()
    peek.label:SetText(page)
    for i, m in ipairs(peek.slots) do
        local tex = GetActionTexture(Slot(self, page, i))
        if tex then m.icon:SetTexture(tex) end
        m.icon:SetShown(tex ~= nil)
        m:SetAlpha(tex and 1 or Kit.EmptyAlpha())
    end
end

local function ShowPeek(self, on)
    local peek = self.peek
    if not peek then return end
    if on then UpdatePeek(self) end
    peek:SetShown(on)
end

local function BuildPeek(self)
    local bar, list = self.bar, {}
    for _, btn in ipairs(self.buttons) do
        if not btn.side then list[#list + 1] = btn end
    end
    local first, second = list[1], list[2]
    if not (first and first.frameBox and first.iconBox) then return end
    local fe = first.frameBox
    local gap = second and second.frameBox and math.max(4, second.frameBox.x - (fe.x + fe.w)) or 6
    local base = list[#list].frameBox
    local peek = CreateFrame("Frame", nil, bar)
    peek:SetAllPoints(bar)
    peek.canvasX, peek.canvasY = bar.canvasX, bar.canvasY
    peek:SetFrameLevel(bar:GetFrameLevel() + 12)
    peek:Hide()
    peek.slots = {}
    for i, btn in ipairs(list) do
        local f, ib = btn.frameBox, btn.iconBox
        local w, h = f.w * PEEK_SCALE, f.h * PEEK_SCALE
        local box = { x = f.x + (f.w - w) / 2, y = f.y - gap - h, w = w, h = h }
        if comb then
            box.x = COMB.x + (f.x - COMB.x) * PEEK_SCALE
            box.y = fe.y - gap - (base.y + base.h - f.y) * PEEK_SCALE
        end
        local m = CreateFrame("Frame", nil, peek)
        C.Place(m, nil, peek, box)
        local ibox = { x = box.x + (ib.x - f.x) * PEEK_SCALE, y = box.y + (ib.y - f.y) * PEEK_SCALE, w = ib.w * PEEK_SCALE, h = ib.h * PEEK_SCALE }
        local bg = m:CreateTexture(nil, "BACKGROUND")
        C.Place(bg, nil, m, ibox)
        bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
        m.icon = m:CreateTexture(nil, "ARTWORK")
        C.Place(m.icon, nil, m, ibox)
        if btn.crop then m.icon:SetTexCoord(unpack(btn.crop)) end
        if comb then
            local mask = Kit.HexMask(m, ibox)
            bg:AddMaskTexture(mask)
            m.icon:AddMaskTexture(mask)
        end
        local art = m:CreateTexture(nil, "OVERLAY")
        C.Place(art, nil, m, box)
        C.ApplyTexture(art, f.tex)
        peek.slots[i] = m
    end
    local label = peek:CreateFontString(nil, "OVERLAY")
    C.StyleText(label, KEY_SIZE)
    C.Paint(label, "title")
    local m1 = peek.slots[1]
    label:SetPoint("RIGHT", m1, "LEFT", -gap, 0)
    peek.label = label
    peek:SetScript("OnUpdate", function(f)
        if not IsAltKeyDown() then f:Hide() end
    end)
    self.peek = peek
end

local HOLDS = {
    shift = { color = { 0.42, 0.72, 1 } },
    ctrl = { color = { 0.45, 1, 0.5 } },
    third = { color = { 1, 0.62, 0.25 } },
    fourth = { color = { 1, 0.8, 0.32 } },
}
local MOD_GEMS = {
    { x = 0, y = -1, kind = "ctrl" },
    { x = -1, y = 0, kind = "shift" },
    { x = 0, y = 1, kind = "third" },
    { x = 1, y = 0, kind = "fourth" },
}
local AWAY = "[vehicleui][overridebar][possessbar][shapeshift][bonusbar:5]"

local lit = {}
local function UpdateMods(self)
    local free = SecureCmdOptionParse(AWAY .. "1;0") ~= "1"
    local bar, keys = self.bar, self.modKeys
    wipe(lit)
    if free then
        lit.shift = IsShiftKeyDown()
        lit.ctrl = IsControlKeyDown()
        lit.third = bar:GetAttribute("hold1") or bar:GetAttribute("hold4") or (keys and IsAltKeyDown())
        lit.fourth = bar:GetAttribute("hold2") or bar:GetAttribute("hold3")
    end
    for _, g in ipairs(self.modGems or {}) do
        local on = lit[g.kind] and true or false
        if g.on ~= on then
            g.on = on
            g.empty:SetShown(not on)
            g.full:SetShown(on)
            g.gem:SetShown(on)
            g.glow:SetShown(on)
        end
    end
end

local stuck, padSeen = 0, false
local function Unstick(self)
    if InCombatLockdown() or not self.driver then stuck = 0 return end
    local bar = self.bar
    local m4, m5 = bar:GetAttribute("hold1"), bar:GetAttribute("hold2")
    local p4, p3 = bar:GetAttribute("hold3"), bar:GetAttribute("hold4")
    local padDown = (p4 or p3) and ns.Pad and ns.Pad.AnyDown()
    if padDown then padSeen = true elseif not (p4 or p3) then padSeen = false end
    local lost = m4 and not IsMouseButtonDown("Button4") or m5 and not IsMouseButtonDown("Button5")
        or padSeen and not padDown
    local page
    if not (m4 or m5 or p4 or p3) then
        page = SecureCmdOptionParse(self.driver)
        if not tonumber(page) or tostring(bar:GetAttribute("state")) == tostring(page) then page = nil end
    end
    if not (lost or page) then stuck = 0 return end
    stuck = stuck + 1
    if stuck < 3 then return end
    stuck = 0
    if lost then ClearHolds(self) else bar:SetAttribute("state-page", page) end
end

M.ApplyMouseHold = function(self)
    if not self.dynamic or not self.bar then return end
    if not InCombatLockdown() then ClearHolds(self) end
    ReassignBindings(self)
    UpdateMods(self)
end

M.ApplySameBars = function(self)
    self.pendingSame = nil
    if not self.bar or C.FreeBars() then return end
    if InCombatLockdown() then self.pendingSame = true return end
    for i = 1, NUM do
        for page in pairs(SAME) do self.buttons[i]:SetState(page, "action", Slot(self, page, i)) end
    end
    UpdatePeek(self)
end

M.ApplyEmpty = function(self)
    if not self.bar then return end
    DimAll(self)
    UpdatePeek(self)
end

M.ApplyModGems = function(self)
    for _, g in ipairs(self.modGems or {}) do g:SetShown(self.db.profile.modGems ~= false) end
end

local function BuildModGems(self)
    local pm = C.Get("actionbar-page-medallion")
    if not pm then return end
    self.modGems = {}
    for i, d in ipairs(MOD_GEMS) do
        local k = MOD_GEM_SIZE
        local g = CreateFrame("Frame", nil, self.bar)
        g:SetFrameLevel(self.bar:GetFrameLevel() + 7)
        g:SetSize(k, k)
        g.x, g.y = d.x, d.y
        local function Layer(file, draw, sub)
            local t = g:CreateTexture(nil, draw, nil, sub)
            t:SetAllPoints(g)
            t:SetTexture(C.SkinFile("combat\\" .. file .. ".tga"))
            return t
        end
        C.GemShadow(g, k)
        g.empty = Layer("combo_empty_base", "ARTWORK", 0)
        g.full = Layer("combo_filled_base", "ARTWORK", 1)
        g.gem = Layer("combo_filled_gem_white_tintable", "ARTWORK", 2)
        g.glow = Layer("combo_filled_glow", "OVERLAY", 0)
        g.glow:SetBlendMode("ADD")
        PlaceModGem(self, g)
        g.kind = d.kind
        local tint = HOLDS[d.kind].color
        g.gem:SetVertexColor(tint[1], tint[2], tint[3])
        g.glow:SetVertexColor(tint[1], tint[2], tint[3])
        self.modGems[i] = g
    end
    local wait = 0
    CreateFrame("Frame", "GonkastUIModGemWatch", self.bar):SetScript("OnUpdate", function(_, el)
        wait = wait + el
        if wait < 0.05 then return end
        wait = 0
        Unstick(self)
        UpdateMods(self)
    end)
    self:ApplyModGems()
end

local function UpdatePage(self)
    local page = not self.dynamic and GetActionBarPage and GetActionBarPage() or 1
    if self.lastPage and page ~= self.lastPage then PageFade(self) end
    self.lastPage = page
    if self.peek and self.peek:IsShown() then UpdatePeek(self) end
    if self.pageText then self.pageText:SetText(page) end
    if self.dynamic then UpdateMods(self) end
    for i, dot in ipairs(self.dots) do
        local on = (i == page)
        dot:SetAlpha(on and 1 or 0.35)
        dot:SetDesaturated(not on)
    end
    if self.hint then
        self.hint:SetFormattedText("Bar %d", page)
    end
end

local function PageButton(self, name, action, globalName)
    local e = C.Get(name)
    if not e then return end
    local art = C.Image(self.bar, name, "OVERLAY")
    local b = CreateFrame("Button", globalName, self.bar, "SecureActionButtonTemplate")
    C.Place(b, nil, self.bar, { x = e.x - 9, y = e.y - 4, w = e.w + 18, h = e.h + 8 })
    b:SetAttribute("type", "actionbar")
    b:SetAttribute("action", action)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.art = art
    return b
end

local function FadeArrows(bar, list)
    local alpha, wait, every = -1, 0, 0.1
    local f = CreateFrame("Frame", nil, bar)
    f:SetScript("OnUpdate", function(_, el)
        wait = wait + el
        if wait < every then return end
        wait = math.min(wait, 1 / 30)
        local over = bar:IsMouseOver(6, -6, -6, 6)
        for _, b in ipairs(list) do over = over or b:IsMouseOver() end
        local to = over and 1 or 0.45
        if alpha ~= to then
            if alpha < 0 then alpha = to
            else alpha = over and math.min(1, alpha + wait / 0.12) or math.max(to, alpha - wait / 0.3) end
            for _, b in ipairs(list) do
                if b.art then
                    b.art:SetAlpha(alpha)
                    if b.art.shadow then b.art.shadow:SetAlpha(alpha * C.ShadowAlpha()) end
                end
            end
        end
        wait, every = 0, alpha == to and 0.1 or 0.03
    end)
end

local function RaiseArrow(btn, over)
    local a = btn.Arrow or btn.FlyoutArrowContainer
    if not a then return end
    a:SetParent(over)
    if a.SetDrawLayer then a:SetDrawLayer("OVERLAY", 7) else a:SetFrameLevel(over:GetFrameLevel() + 2) end
end

local function NewButton(id, name, parent)
    local btn = LAB:CreateButton(id, name, parent, nil)
    btn.UpdateFlyout, btn.UpdateFlyoutPopup = nil, nil
    btn:SetAttribute("checkmouseovercast", true)
    return btn
end

local function PagedButton(bar, i, name, setup, dynamic)
    local fe = C.Get("action-" .. i .. "-frame")
    if not (C.Get("action-" .. i) and fe) then return end
    local ib = Kit.IconBox(fe, fe.tex)
    if comb then ib = { x = ib.x - 1, y = ib.y - 1, w = ib.w + 2, h = ib.h + 2 } end
    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.Place(bg, nil, bar, ib)
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    local btn = NewButton(i, name, bar)
    btn.slotBg, btn.frameBox, btn.iconBox = bg, fe, ib
    C.Place(btn, nil, bar, ib)
    setup(btn)
    btn:UpdateConfig(ButtonConfig(i))
    btn:SetAttribute("checkselfcast", not dynamic)
    btn:SetAttribute("unlockedpreventdrag", true)
    btn:SetAttribute("buttonlock", GetCVarBool and GetCVarBool("lockActionBars") or nil)
    local nt = btn:GetNormalTexture()
    if nt then nt:SetAlpha(0) end
    Kit.FitStateTextures(btn)
    Kit.CrystalGlow(btn)
    if comb then
        bg:AddMaskTexture(Kit.HexMask(bar, ib))
        Kit.HexButton(btn)
        Kit.HexGlows(btn, fe)
    else
        Kit.AssistGlow(btn, fe.w / ib.w)
    end
    if btn.icon then
        local u, v = 0.42, 0.42
        if ib.w > ib.h then v = v * ib.h / ib.w else u = u * ib.w / ib.h end
        btn.icon:SetTexCoord(0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v)
        btn.crop = { 0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v }
    end
    local over = C.Frame(bar, "action-" .. i)
    over:SetFrameLevel(btn:GetFrameLevel() + 3)
    btn.gkOver, btn.gkEdge = over, over
    RaiseArrow(btn, over)
    local frameTex = C.Image(over, "action-" .. i .. "-frame", "ARTWORK")
    if frameTex then C.InnerShadow(over, frameTex, (C.Get("action-" .. i .. "-frame") or {}).tex, "ARTWORK", -1) end
    btn.keyText = C.Text(over, "action-" .. i .. "-key")
    local ke = C.Get("action-" .. i .. "-key")
    if btn.keyText and ke then
        local size = KEY_SIZE
        C.StyleText(btn.keyText, size)
        btn.keyText:ClearAllPoints()
        btn.keyText:SetPoint("TOPRIGHT", over, "TOPLEFT",
            ke.x + ke.w - (over.canvasX or 0), -(ke.y - (over.canvasY or 0) + size * 0.1 - 1))
        btn.keyText.__gonkFixed = math.max(ke.w, 34)
        btn.keyText:SetWidth(btn.keyText.__gonkFixed)
        if comb then
            btn.keyText.__gonkFixed = nil
            btn.keyText:SetWidth(0)
            btn.keyText:ClearAllPoints()
            btn.keyText:SetPoint("TOP", over, "TOP", 0, over.canvasY - ke.y)
            btn.keyText:SetJustifyH("CENTER")
        end
    end
    if btn.Count then
        C.StyleText(btn.Count, C.TEXT.small)
        C.Paint(btn.Count, "text")
    end
    Kit.CooldownText(btn)
    Kit.PressPop(btn, bg, over, frameTex, (C.Get("action-" .. i .. "-frame") or {}).tex)
    Kit.Ready(btn, over, frameTex, (C.Get("action-" .. i .. "-frame") or {}).tex)
    return btn
end

local function BuildPaged(self, g)
    local names = { "actionbar-page-up", "actionbar-page-down", "actionbar-page-medallion", "actionbar-hint" }
    for i = 1, NUM do names[#names + 1] = "action-" .. i end
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, n in ipairs(names) do
        local e = C.Get(n)
        if e then
            x0, y0 = math.min(x0, e.x), math.min(y0, e.y)
            x1, y1 = math.max(x1, e.x + (e.w or 0)), math.max(y1, e.y + (e.h or 0))
        end
    end
    local bar = CreateFrame("Frame", "GonkastUIActionBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, { x = x0, y = y0, w = x1 - x0, h = y1 - y0 })
    bar:SetAttribute("_onstate-page", self.dynamic and HOLD_TURN or TURN)
    if self.dynamic then
        bar:SetAttribute("_onstate-hold", [[ local newstate = self:GetAttribute("state-page") or "1" ]] .. HOLD_TURN)
    end
    self.bar = bar
    if self.dynamic then BuildHolds(self) end
    self.buttons = {}

    for i = 1, NUM do
        self.buttons[i] = PagedButton(bar, i, "GonkastUIActionButton" .. i, function(btn)
            for k = 1, 18 do btn:SetState(k, "action", Slot(self, k, i)) end
            btn:SetState(0, "action", i)
            if i == NUM then for k = 16, 18 do btn:SetState(k, "custom", Kit.EXIT_BUTTON) end end
        end, self.dynamic)
    end

    self.dots = {}
    if not self.dynamic then C.Image(bar, "actionbar-page-medallion", "ARTWORK") end
    local pm = C.Get("actionbar-page-medallion")
    if pm and not self.dynamic then
        local disc = bar:CreateTexture(nil, "ARTWORK", nil, 3)
        C.ApplyTexture(disc, "fx/soft_disc")
        C.Place(disc, nil, bar, { x = pm.x + pm.w * 0.14, y = pm.y + pm.h * 0.14, w = pm.w * 0.72, h = pm.h * 0.72 })
    end
    local layer = CreateFrame("Frame", nil, bar)
    layer:SetAllPoints(bar)
    layer:SetFrameLevel(bar:GetFrameLevel() + 6)
    layer.canvasX, layer.canvasY = bar.canvasX, bar.canvasY
    local up, down
    if not self.dynamic then
        self.pageText = C.Text(layer, "actionbar-page-number")
        up = PageButton(self, "actionbar-page-up", "increment", "GonkastUIPageUp")
        down = PageButton(self, "actionbar-page-down", "decrement", "GonkastUIPageDown")
        FadeArrows(bar, { up, down })
    end
    for i = 1, 3 do
        local d = not self.dynamic and C.Image(bar, "actionbar-page-dot-" .. i, "ARTWORK")
        if d then self.dots[i] = d end
    end
    self.hint = C.Text(layer, "actionbar-hint")
    local a1, a8 = C.Get("action-1"), C.Get("action-8")
    local he = C.Get("actionbar-hint")
    if self.hint and a1 and a8 and he then
        local cx = (a1.x + a8.x + a8.w) / 2
        C.Place(self.hint, nil, layer, { x = cx - he.w / 2, y = he.y + (he.font or 12) * 0.1, w = he.w, h = he.h })
        self.hint:SetJustifyH("CENTER")
    end

    bar:SetAttribute("pages", self.db.profile.pages)
    if up then
        SecureHandlerWrapScript(up, "OnClick", bar, [[
            local p, n = tonumber(owner:GetAttribute("state")), owner:GetAttribute("pages") or 3
            if p and p >= n and p <= 6 then self:SetAttribute("action", 1)
            else self:SetAttribute("action", "increment") end
        ]])
    end
    if down then
        SecureHandlerWrapScript(down, "OnClick", bar, [[
            local p, n = tonumber(owner:GetAttribute("state")), owner:GetAttribute("pages") or 3
            if p and (p <= 1 or p > n) then self:SetAttribute("action", n)
            else self:SetAttribute("action", "decrement") end
        ]])
    end
    if up and down then
        local wheel = CreateFrame("Frame", "GonkastUIActionBarWheel", bar, "SecureHandlerBaseTemplate")
        bar:SetFrameRef("wheel", wheel)
        local ENTER = [[
            local w = owner:GetFrameRef("wheel")
            w:ClearBindings()
            w:SetBindingClick(true, "MOUSEWHEELUP", "GonkastUIPageDown", "LeftButton")
            w:SetBindingClick(true, "MOUSEWHEELDOWN", "GonkastUIPageUp", "LeftButton")
            w:SetAttribute("bound", true)
        ]]
        local LEAVE = [[
            local w = owner:GetFrameRef("wheel")
            w:ClearBindings()
            w:SetAttribute("bound", false)
        ]]
        bar:EnableMouse(true)
        local hovered = { bar, up, down }
        for _, btn in ipairs(self.buttons) do hovered[#hovered + 1] = btn end
        for _, f in ipairs(hovered) do
            SecureHandlerWrapScript(f, "OnEnter", bar, ENTER)
            SecureHandlerWrapScript(f, "OnLeave", bar, LEAVE)
        end
        SecureHandlerWrapScript(bar, "OnHide", bar, [[
            local w = owner:GetFrameRef("wheel")
            w:ClearBindings()
            w:SetAttribute("bound", false)
        ]])
        local mine = {}
        for _, f in ipairs(hovered) do mine[f] = true end
        local wait = 0
        wheel:SetScript("OnUpdate", function(w, el)
            wait = wait + el
            if wait < 0.2 then return end
            wait = 0
            if not w:GetAttribute("bound") or InCombatLockdown() then return end
            local focus
            if GetMouseFoci then focus = GetMouseFoci()[1] elseif GetMouseFocus then focus = GetMouseFocus() end
            local away = (IsMouselooking and IsMouselooking()) or not (focus and mine[focus])
            if away then
                ClearOverrideBindings(w)
                w:SetAttribute("bound", false)
            end
        end)
    end

    if self.dynamic then ApplyModKeys(self) else RegisterStateDriver(bar, "page", PageDriver()) end
    RegisterStateDriver(bar, "visibility", "[petbattle] hide; show")
    for _, btn in ipairs(self.buttons) do btn:UpdateAction() end
end

local SLOTS, GRID, SIDE = 12, { size = 42, step = 50, line = 48 }, { x = 1866, y = 190, size = 40, step = 45 }
local LIKE_GRID, LIKE_SIDE_Y = { x = 674, y = 882, size = 44, step = 48, line = 48 }, 400
local SPARE_Y, MOST_GAP = 560, 24
local ROWS = {
    { key = "bars", name = "GonkastUIActionBar", group = "ActionBarGroup", button = "GonkastUIActionButton", binding = "ACTIONBUTTON", first = 1, paged = true },
    { key = "bar2", name = "GonkastUIActionBar2", group = "Bar2Group", button = "GonkastUIBottomLeftButton", binding = "MULTIACTIONBAR1BUTTON", first = 61 },
    { key = "bar3", name = "GonkastUIActionBar3", group = "Bar3Group", button = "GonkastUIBottomRightButton", binding = "MULTIACTIONBAR2BUTTON", first = 49 },
    { key = "sidebar", name = "GonkastUISideBar", group = "SideBarGroup", button = "GonkastUISideButton", binding = "MULTIACTIONBAR3BUTTON", first = 25, side = 0 },
    { key = "bar5", name = "GonkastUIActionBar5", group = "Bar5Group", button = "GonkastUIBar5Button", binding = "MULTIACTIONBAR4BUTTON", first = 37, side = 1 },
    { key = "bar6", name = "GonkastUIActionBar6", group = "Bar6Group", button = "GonkastUIBar6Button", binding = "MULTIACTIONBAR5BUTTON", first = 145, game = "MultiBar5" },
    { key = "bar7", name = "GonkastUIActionBar7", group = "Bar7Group", button = "GonkastUIBar7Button", binding = "MULTIACTIONBAR6BUTTON", first = 157, game = "MultiBar6" },
    { key = "bar8", name = "GonkastUIActionBar8", group = "Bar8Group", button = "GonkastUIBar8Button", binding = "MULTIACTIONBAR7BUTTON", first = 169, game = "MultiBar7" },
}
local AT = {}
for i, def in ipairs(ROWS) do AT[def.key] = i end
local BAR_SHOW = "[petbattle] hide; show"
local ROW_SHOW = "[petbattle][vehicleui][overridebar][possessbar] hide; show"

local function Offered(at)
    local def = ROWS[at]
    if def.game and not _G[def.game] then return false end
    return C.FreeBars() or def.key == "sidebar" and C.Like() ~= nil
end

local function RowBase(at)
    local def, like = ROWS[at], C.Like()
    if def.side then
        return { x = SIDE.x - def.side * SIDE.step, y = like and LIKE_SIDE_Y or SIDE.y, w = SIDE.size, h = (SLOTS - 1) * SIDE.step + SIDE.size,
            cw = SIDE.size, ch = SIDE.size, n = SLOTS, tall = true, gap = SIDE.step - SIDE.size, ax = 1, ay = 0,
            on = at == AT.sidebar and like ~= nil and M.db.profile.sideBar ~= false }
    end
    local g = like and LIKE_GRID or GRID
    local w = (SLOTS - 1) * g.step + g.size
    local x, y = g.x, g.y
    if not like then
        local a1, a8 = C.Get("action-1"), C.Get("action-" .. NUM)
        x = ((a1 and a8) and (a1.x + a8.x + a8.w) / 2 or 960) - w / 2
        y = a1 and a1.y - 8 or 938
    end
    local line = like and BLOCK - at or at - 1
    if at > BLOCK then y, line = SPARE_Y, at - AT.bar6 end
    return { x = x, y = y + line * g.line, w = w, h = g.size, cw = g.size, ch = g.size,
        n = SLOTS, tall = false, gap = g.step - g.size, ax = 0.5, ay = 1, on = at <= BLOCK }
end

local function Stored(key, create)
    local p, layout = M.db.profile, C.Drawn()
    if create then
        p.shapes = p.shapes or {}
        p.shapes[layout] = p.shapes[layout] or {}
        p.shapes[layout][key] = p.shapes[layout][key] or {}
    end
    local all = p.shapes and p.shapes[layout]
    return all and all[key]
end

local function Whole(v, low, high, usual)
    v = tonumber(v) or usual
    return math.max(low, math.min(high, math.floor(v + 0.5)))
end

local function BaseOf(key)
    if AT[key] then return Offered(AT[key]) and RowBase(AT[key]) or nil end
    return C.FreeBars() and Kit.BaseOf[key] and Kit.BaseOf[key]() or nil
end

M.Shape = function(key)
    local s = BaseOf(key)
    if not s then return end
    local own = Stored(key) or {}
    s.key, s.most = key, s.n
    if not s.fixed then s.n = Whole(own.n, 1, s.most, s.n) end
    if own.on ~= nil and key ~= "bars" then s.on = own.on end
    if own.tall ~= nil then s.tall = own.tall end
    s.own = own.lines ~= nil or own.tall ~= nil or own.gap ~= nil
    s.gap = Whole(own.gap, 0, MOST_GAP, s.gap)
    s.per = own.lines and math.ceil(s.n / Whole(own.lines, 1, s.n, 1)) or math.min(s.per or s.n, s.n)
    s.lines = math.ceil(s.n / s.per)
    if own.lines or own.tall ~= nil then s.flush = nil end
    local cols, rows = s.per, s.lines
    if s.tall then cols, rows = rows, cols end
    local w, h = cols * (s.cw + s.gap) - s.gap, rows * (s.ch + s.gap) - s.gap
    s.x, s.y, s.w, s.h = s.x + s.ax * (s.w - w), s.y + s.ay * (s.h - h), w, h
    return s
end

Kit.CellBox = function(s, i)
    local a, b = (i - 1) % s.per, math.floor((i - 1) / s.per)
    if s.flush then a = a + s.per - math.min(s.per, s.n - b * s.per) end
    if s.tall then a, b = b, a end
    return { x = s.x + a * (s.cw + s.gap), y = s.y + b * (s.ch + s.gap), w = s.cw, h = s.ch }
end

local function SlotButton(parent, id, name, box, setup)
    local frameTex = (C.Get("action-1-frame") or {}).tex or "skin/04_square_frame"
    local ib = Kit.IconBox(box, frameTex)
    local bg = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.Place(bg, nil, parent, ib)
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    local btn = NewButton(id, name, parent)
    btn.slotBg, btn.slotted = bg, true
    C.Place(btn, nil, parent, ib)
    setup(btn)
    btn:SetAttribute("checkselfcast", true)
    btn:SetAttribute("unlockedpreventdrag", true)
    btn:SetAttribute("buttonlock", GetCVarBool and GetCVarBool("lockActionBars") or nil)
    local nt = btn:GetNormalTexture()
    if nt then nt:SetAlpha(0) end
    Kit.FitStateTextures(btn)
    Kit.CrystalGlow(btn)
    Kit.AssistGlow(btn, box.w / ib.w)
    if btn.icon then
        local u, v = 0.42, 0.42
        if ib.w > ib.h then v = v * ib.h / ib.w else u = u * ib.w / ib.h end
        btn.icon:SetTexCoord(0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v)
    end
    local over = CreateFrame("Frame", nil, parent)
    C.Place(over, nil, parent, box)
    over:SetFrameLevel(btn:GetFrameLevel() + 3)
    RaiseArrow(btn, over)
    local ft = over:CreateTexture(nil, "ARTWORK")
    ft:SetAllPoints(over)
    C.ApplyTexture(ft, frameTex)
    C.Shadow(over, ft, frameTex)
    C.InnerShadow(over, ft, frameTex, "ARTWORK", -1)
    if btn.Count then
        C.StyleText(btn.Count, C.TEXT.small)
        C.Paint(btn.Count, "text")
    end
    Kit.CooldownText(btn)
    Kit.PressPop(btn, bg, over, ft, frameTex)
    Kit.Ready(btn, over, ft, frameTex)
    return btn, over
end

local SHADE_OUT = 0.14
local function KeyLabel(btn, over)
    local key = over:CreateFontString(nil, "OVERLAY")
    C.StyleText(key, KEY_SIZE - 2)
    C.Paint(key, "text")
    key:SetPoint("TOPRIGHT", over, "TOPRIGHT", -4, -3)
    key:SetJustifyH("RIGHT")
    btn.keyText = key
end

Kit.RowShade = function(owner, x, y, w, h, t)
    if not t then
        t = owner:CreateTexture(nil, "BACKGROUND", nil, -8)
        C.ApplyTexture(t, "fx/soft_disc")
        t:SetVertexColor(0, 0, 0)
        t:SetAlpha(0.42 * C.ShadowAlpha())
    end
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", owner, "TOPLEFT", x - owner.canvasX - w * SHADE_OUT, owner.canvasY - y + h * SHADE_OUT)
    t:SetSize(w * (1 + 2 * SHADE_OUT), h * (1 + 2 * SHADE_OUT))
    return t
end

local function PlaceCell(btn, bar, box)
    local ib = Kit.IconBox(box, btn.rim)
    btn.cell = box
    C.Place(btn, nil, bar, ib)
    C.Place(btn.slotBg, nil, bar, ib)
    C.Place(btn.gkEdge, nil, bar, box)
end

local function LayRow(row)
    local s = M.Shape(row.def.key)
    row.shape = s
    C.Place(row.bar, nil, row.group, s)
    for i, btn in pairs(row.buttons) do
        local on = i <= s.n
        btn.off = not s.on
        if on then PlaceCell(btn, row.bar, Kit.CellBox(s, i)) end
        btn:SetShown(on)
        btn.slotBg:SetShown(on)
        btn.gkEdge:SetShown(on)
    end
    local show = not s.on and "hide" or row.def.paged and BAR_SHOW or ROW_SHOW
    if show ~= row.show then
        row.show = show
        RegisterStateDriver(row.bar, "visibility", show)
    end
end

local function MakeCell(row, at, i)
    local def, frameTex = row.def, (C.Get("action-1-frame") or {}).tex or "skin/04_square_frame"
    local btn, over = SlotButton(row.bar, (at - 1) * SLOTS + i, def.button .. i, Kit.CellBox(row.whole, i), function(b)
        if def.paged then
            for k = 1, 18 do b:SetState(k, "action", (k - 1) * 12 + i) end
            b:SetState(0, "action", i)
            if i == SLOTS then for k = 16, 18 do b:SetState(k, "custom", Kit.EXIT_BUTTON) end end
        else
            for k = 0, 18 do b:SetState(k, "action", def.first + i - 1) end
        end
        local cfg = ButtonConfig(i)
        cfg.keyBoundTarget = def.binding .. i
        b:UpdateConfig(cfg)
        b.__binding = def.binding .. i
    end)
    KeyLabel(btn, over)
    btn.rim, btn.gkEdge, btn.still = frameTex, over, not def.paged
    btn.side = at > BLOCK or nil
    btn.below = at ~= (C.Like() and BLOCK or 1)
    if ns.Pad then ns.Pad.OwnKeys(btn) end
    return btn
end

local function BuildRow(self, at)
    local def, s = ROWS[at], M.Shape(ROWS[at].key)
    local g = C.Group(def.group, def.side and "RIGHT" or "BOTTOM")
    local bar = CreateFrame("Frame", def.name, g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, s)
    local row = { def = def, group = g, bar = bar, shape = s, whole = RowBase(at), buttons = {} }
    row.whole.per = SLOTS
    self.rows[at] = row
    if def.paged then
        bar:SetAttribute("_onstate-page", TURN)
        self.bar = bar
    end
    if self.shaded and not def.side then
        row.shade = Kit.RowShade(bar, s.x, s.y, s.w, s.h)
        row.shade:Hide()
    end
    for i = 1, SLOTS do
        local ok, btn = pcall(MakeCell, row, at, i)
        if ok and btn then
            row.buttons[i] = btn
            self.buttons[#self.buttons + 1] = btn
        end
    end
    LayRow(row)
    if def.paged then RegisterStateDriver(bar, "page", PageDriver()) end
    for _, btn in pairs(row.buttons) do btn:UpdateAction() end
    return row
end

local function BuildRows(self)
    self.rows, self.buttons = {}, self.buttons or {}
    self.dots = self.dots or {}
    if C.FreeBars() then
        self.shaded = C.Like() ~= nil
        C.Inherit("rows", "bars", { "rows", "bar2", "bar3", "petbar", "stancebar" })
    end
    for at, def in ipairs(ROWS) do
        local s = M.Shape(def.key)
        if s and s.on then BuildRow(self, at) end
    end
end

M.FlyOut = function(self)
    self.pendingFly = InCombatLockdown()
    if self.pendingFly then return end
    local root = C.Root()
    local cx, cy = root:GetCenter()
    if not cx then return end
    for _, row in pairs(self.rows or {}) do
        local x, y = row.bar:GetCenter()
        local k = row.bar:GetEffectiveScale() / root:GetEffectiveScale()
        local way = "UP"
        if x and row.shape.tall then way = x * k > cx and "LEFT" or "RIGHT"
        elseif y and y * k > cy then way = "DOWN" end
        for _, btn in pairs(row.buttons) do
            if btn:GetAttribute("flyoutDirection") ~= way then
                btn:SetAttribute("flyoutDirection", way)
                if btn.UpdateFlyout then pcall(btn.UpdateFlyout, btn) end
            end
        end
    end
end

M.ApplyShapes = function(self)
    if not (self.rows and self.bar) or InCombatLockdown() then return false end
    for at, def in ipairs(ROWS) do
        local s, row = M.Shape(def.key), self.rows[at]
        if row and s then LayRow(row) elseif s and s.on then BuildRow(self, at) end
    end
    if C.FreeBars() then
        Kit.LayPet(self)
        Kit.LayStances(self)
    end
    ReassignBindings(self)
    DimAll(self)
    self:FlyOut()
    return true
end

M.Reveal = function(self, on)
    self.revealed = on or nil
    if not C.FreeBars() then return end
    self.pendingShapes = InCombatLockdown()
    if self.pendingShapes then return end
    Kit.LayPet(self)
    Kit.LayStances(self)
end

local NAMES = { petbar = "Pet", stancebar = "Stances" }
M.Bars = function(self)
    local list = {}
    if not self.rows then return list end
    for at, def in ipairs(ROWS) do
        local s = M.Shape(def.key)
        if s then list[#list + 1] = { key = def.key, name = tostring(at), on = s.on, locked = def.paged } end
    end
    for _, key in ipairs({ "petbar", "stancebar" }) do
        local s = self[key == "petbar" and "petBar" or "stanceBar"] and M.Shape(key)
        if s then list[#list + 1] = { key = key, name = NAMES[key], on = s.on } end
    end
    return list
end

M.SetShape = function(self, key, field, value)
    local base = not InCombatLockdown() and BaseOf(key)
    if not base then return false end
    local own = Stored(key, true)
    own[field] = value
    if value == base[field] and field ~= "lines" then own[field] = nil end
    if next(own) == nil then self.db.profile.shapes[C.Drawn()][key] = nil end
    return self:ApplyShapes()
end

M.StepShape = function(self, key, field, way)
    local s = M.Shape(key)
    if not s then return false end
    if field == "lines" then
        for lines = s.lines + way, way > 0 and s.n or 1, way do
            if math.ceil(s.n / math.ceil(s.n / lines)) == lines then return self:SetShape(key, field, lines) end
        end
        return false
    end
    return self:SetShape(key, field, Whole(s[field] + way, field == "n" and 1 or 0, field == "n" and s.most or MOST_GAP))
end

local FIELDS = { "n", "lines", "tall", "gap" }
M.Reshaped = function(_, key)
    local own = Stored(key)
    for _, field in ipairs(own and FIELDS or {}) do
        if own[field] ~= nil then return true end
    end
    return false
end

M.ResetShape = function(self, key)
    local own = Stored(key)
    if not own or InCombatLockdown() then return end
    for _, field in ipairs(FIELDS) do own[field] = nil end
    if next(own) == nil then self.db.profile.shapes[C.Drawn()][key] = nil end
    self:ApplyShapes()
end

local function Copies(all)
    local out = {}
    for key, own in pairs(all or {}) do
        out[key] = {}
        for field, v in pairs(own) do out[key][field] = v end
    end
    return out
end
M.Shapes = function(self, new)
    local p, layout = self.db.profile, C.Drawn()
    if new then
        p.shapes = p.shapes or {}
        p.shapes[layout] = Copies(new)
        self:ApplyShapes()
    end
    return Copies(p.shapes and p.shapes[layout])
end

local PAD_STICKS = {
    PADLSTICK = "INTERACTTARGET", ["SHIFT-PADLSTICK"] = "TARGETNEARESTENEMY",
    ["CTRL-PADLSTICK"] = "OPENALLBAGS", ["CTRL-SHIFT-PADLSTICK"] = "TOGGLECHARACTER0",
    PADRSTICK = "TOGGLEGAMEMENU", ["SHIFT-PADRSTICK"] = "TOGGLEWORLDMAP",
    ["CTRL-PADRSTICK"] = "CLICK ConsolePortRaidCursorToggle:LeftButton", ["CTRL-SHIFT-PADRSTICK"] = "TOGGLEAUTORUN",
}

local function PadClick(map, key, name, button) map[key] = { click = name, button = button } end
local function PadAction(map, key, action) map[key] = { action = action } end
local function OnBar(action) return action:find("^ACTIONBUTTON") or action:find("^MULTIACTIONBAR") end

local function PadSticks(map)
    local preset = ns.Pad.Preset()
    for chord, action in pairs(PAD_STICKS) do
        if not _G.ConsolePort and action:find("^CLICK ConsolePort") then action = "TARGETNEARESTFRIEND" end
        local own = preset and preset[chord] or ns.Pad.Binding(chord)
        if own == "" and not map[chord] then PadAction(map, chord, action) end
    end
end

local function PadPreset(self, map)
    self.padChord = {}
    local preset = self.direct and ns.Pad.Direct() or ns.Pad.Preset()
    if not preset then return end
    local mine = {}
    for i, b in ipairs(self.buttons) do mine[b.__binding or ("ACTIONBUTTON" .. i)] = b end
    for chord, action in pairs(preset) do
        local mod, key = chord:match("^(.-)(PAD.+)$")
        local btn = mine[action]
        if btn and key then
            PadClick(map, chord, btn:GetName(), "Keybind")
            local cur = self.padChord[action]
            if not cur or #mod < #cur.mod then self.padChord[action] = { key = key, mod = mod } end
        elseif not action:match("^ACTIONBUTTON") then
            PadAction(map, chord, action)
        end
    end
end

local PAD_HOLDS = { PADRTRIGGER = "GonkastUIPadThird", PADRSHOULDER = "GonkastUIPadFourth" }
local PAD_SLOTS = { "PADDLEFT", "PADRSTICK", "PAD3", "PAD4", "PAD2", "PADDUP", "PADDRIGHT", "PADDDOWN" }

local function PadDynamic(self, map)
    self.padChord = {}
    for key, name in pairs(PAD_HOLDS) do
        PadClick(map, key, name, "LeftButton")
        for _, m in ipairs(MODS) do PadClick(map, m .. key, name, "LeftButton") end
    end
    for i, key in ipairs(PAD_SLOTS) do
        local btn = self.buttons[i]
        local own = ns.Pad.Binding(key)
        if btn and (_G.ConsolePort or own == "" or OnBar(own)) then
            PadClick(map, key, btn:GetName(), "Keybind")
            for _, m in ipairs(MODS) do PadClick(map, m .. key, btn:GetName(), "Keybind") end
            self.padChord[btn.__binding or ("ACTIONBUTTON" .. i)] = { key = key, mod = "" }
        end
    end
    local preset = ns.Pad.Preset()
    local function Jump(chord)
        local own = ns.Pad.Binding(chord)
        if own ~= "" and not OnBar(own) then return end
        local action = own == "" and preset and preset[chord]
        PadAction(map, chord, action and not OnBar(action) and action or "JUMP")
    end
    Jump("PAD1")
    for _, m in ipairs(MODS) do Jump(m .. "PAD1") end
    if not _G.GonkastUIPadVoid then CreateFrame("Button", "GonkastUIPadVoid", UIParent):Hide() end
    ns.Pad.EachHold(function(key, own)
        local function Mute(prefix)
            if not prefix:find(own, 1, true) and OnBar(ns.Pad.Binding(prefix .. key)) then
                PadClick(map, prefix .. key, "GonkastUIPadVoid", "LeftButton")
            end
        end
        Mute("")
        for _, m in ipairs(MODS) do Mute(m) end
    end)
end

local PAD_PAGES = { PADDRIGHT = "GonkastUIPageUp", PADDLEFT = "GonkastUIPageDown", PADDUP = "GonkastUIPageFirst" }

local function PadPageButton(self)
    if self.pageFirst or not self.bar then return end
    local b = CreateFrame("Button", "GonkastUIPageFirst", self.bar, "SecureActionButtonTemplate")
    b:SetAttribute("type", "actionbar")
    b:SetAttribute("action", 1)
    b:RegisterForClicks("AnyDown")
    b:Hide()
    self.pageFirst = b
    local pm = C.Get("actionbar-page-medallion")
    if not pm then return end
    self.pageGlyphs = {}
    for side, key in pairs({ LEFT = "PADDLEFT", RIGHT = "PADDRIGHT" }) do
        local fs = self.bar:CreateFontString(nil, "OVERLAY")
        C.StyleText(fs, C.TEXT.small)
        C.Paint(fs, "text")
        local x = side == "LEFT" and pm.x - 2 or pm.x + pm.w + 2
        fs:SetPoint(side == "LEFT" and "RIGHT" or "LEFT", self.bar, "TOPLEFT",
            x - (self.bar.canvasX or 0), -(pm.y + pm.h / 2 - (self.bar.canvasY or 0)))
        fs.key = key
        self.pageGlyphs[#self.pageGlyphs + 1] = fs
    end
end

local function PageGlyphs(self)
    for _, fs in ipairs(self.pageGlyphs or {}) do
        fs:SetText(ns.Pad.InUse() and (ns.Pad.Icon(fs.key, nil, 22) or Kit.ShortKey(fs.key)) or "")
    end
end

local function PadPages(self, map)
    if not self.pageFirst then return end
    for key, button in pairs(PAD_PAGES) do
        if _G[button] then PadClick(map, key, button, "LeftButton") end
    end
    PageGlyphs(self)
end

local function UseSticks(self)
    local owner = CreateFrame("Frame", "GonkastUIPadBindings")
    self.stickOwner = owner
    if not self.dynamic then PadPageButton(self) end
    local function Sticks()
        if InCombatLockdown() then return end
        local map = {}
        local native = ns.Pad.Native()
        if self.dynamic then
            local before = self.padHold
            self.padHold, self.padChord = ns.Pad.Connected() and not native, nil
            if self.padHold then
                ns.Pad.HoldKeys(true)
                PadDynamic(self, map)
                PadSticks(map)
            elseif before then
                ClearHolds(self)
            end
            if native then ns.Pad.HoldKeys(false) end
            if (before or false) ~= (self.padHold or false) then ReassignBindings(self) end
            UpdateMods(self)
        elseif self.direct then
            local before = self.padHold or false
            self.padHold, self.padChord = ns.Pad.Connected() and not native, nil
            ns.Pad.HoldKeys(self.padHold)
            if self.padHold then
                PadPreset(self, map)
                PadPages(self, map)
                PadSticks(map)
            end
            if before ~= self.padHold then ReassignBindings(self) end
        else
            PadPreset(self, map)
            PadPages(self, map)
            PadSticks(map)
        end
        ns.Pad.Apply(owner, map)
        UpdateKeys(self)
        PageGlyphs(self)
    end
    owner:RegisterEvent("UPDATE_BINDINGS")
    owner:RegisterEvent("PLAYER_REGEN_ENABLED")
    owner:SetScript("OnEvent", Sticks)
    if self.dynamic or self.direct or ns.IsForever then ns.Pad.OnChange(Sticks) end
    Sticks()
end

local function MuteConsolePortBar(self)
    local bar = _G.ConsolePortBarManager
    if self.padBarMuted or not bar then return end
    bar.RegisterOverride = function() end
    if InCombatLockdown() then return end
    self.padBarMuted = true
    if bar.hasEnvironment and bar.ClearOverrides then pcall(bar.ClearOverrides, bar) end
    local attic = CreateFrame("Frame", nil, UIParent)
    attic:Hide()
    bar:SetParent(attic)
end

local function WatchConsolePortBar(self)
    if not _G.ConsolePort then return end
    MuteConsolePortBar(self)
    if self.padBarMuted then return end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("ADDON_LOADED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function()
        MuteConsolePortBar(self)
        if self.padBarMuted then ev:UnregisterAllEvents() end
    end)
end

M.OnEnable = function(self)
    if not LAB then
        ns:Print("Action bar: LibActionButton is missing. Restart the game (new files don't load with /reload).")
        return
    end
    if not ns.HasSecureSnippets then
        ns:Print("Action bar: secure snippets don't work on this client; Blizzard's bar stays.")
        return
    end
    local mode = C.BarMode()
    local g = mode ~= "stacked" and C.Group("ActionBarGroup", "BOTTOM")
    self.dynamic = mode == "dynamic"
    self.direct = mode == "pad" and not _G.ConsolePort
    if C.Layout() == "plates" and mode ~= "stacked" and self.db.profile.comb ~= false then MoveToComb() end
    if mode ~= "stacked" then BuildPaged(self, g) end
    BuildRows(self)

    g = g or self.rows[1].group
    StowOldBars()
    WatchConsolePortBar(self)
    Kit.BuildPetBar(self, g)
    Kit.BuildStanceBar(self, g)
    Kit.SetupExtra(self)
    Kit.BuildDismount(self)
    if ns.Pad then
        for _, b in ipairs(self.buttons) do ns.Pad.OwnKeys(b) end
        for _, b in ipairs(self.petButtons or {}) do ns.Pad.OwnKeys(b) end
        for _, b in ipairs(self.stanceButtons or {}) do ns.Pad.OwnKeys(b) end
        ns.Pad.OnChange(function()
            local native = ns.Pad.Native()
            if native ~= (self.padNative or false) then
                self.padNative = native
                ReassignBindings(self)
            end
            UpdateKeys(self); Kit.PetKeys(self); Kit.StanceKeys(self)
        end)
    end
    if ns.Pad then
        if not self.dynamic and not self.direct and not InCombatLockdown() then ns.Pad.HoldKeys(false) end
        if mode == "pad" or self.dynamic then UseSticks(self) end
    end
    if self.dynamic then BuildModGems(self) end
    if ns.Pad then
        local bindings = {}
        for i, btn in ipairs(self.buttons) do
            bindings[#bindings + 1] = btn.__binding or ("ACTIONBUTTON" .. i)
            if self.dynamic then bindings[#bindings + 1] = tostring(i) end
        end
        for at, def in ipairs(ROWS) do
            for i = 1, Offered(at) and not self.rows[at] and SLOTS or 0 do bindings[#bindings + 1] = def.binding .. i end
        end
        ns.Pad.WatchDevice(bindings, function()
            UpdateKeys(self)
            Kit.PetKeys(self)
            Kit.StanceKeys(self)
            PageGlyphs(self)
        end)
    end
    self.padNative = ns.Pad and ns.Pad.Native() or false
    Kit.PadBar(self, g, PagedButton)
    Kit.CooldownTicker()
    ReassignBindings(self)
    UpdatePage(self)

    local paged = mode ~= "stacked"
    if paged and not self.dynamic then BuildPeek(self) end
    local late
    LAB.RegisterCallback(self, "OnButtonUpdate", function(_, btn)
        if not (btn.gkEdge and (btn.slotted or btn:GetParent() == self.bar)) then return end
        DimEmpty(self, btn)
        if self.shaded and not late then
            late = true
            C_Timer.After(0, function() late = nil FitShade(self) end)
        end
    end)
    DimAll(self)
    self:FlyOut()
    if self.shaded then C.OnPieceSize("bars", function() FitShade(self) end) end

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "UPDATE_BINDINGS", "PLAYER_REGEN_ENABLED", "ACTIONBAR_PAGE_CHANGED", "PLAYER_ENTERING_WORLD",
        "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID", "MODIFIER_STATE_CHANGED", "ACTIONBAR_SLOT_CHANGED", "CVAR_UPDATE" }) do
        ev:RegisterEvent(e)
    end
    ev:SetScript("OnEvent", function(_, event, key, down)
        if event == "UPDATE_BINDINGS" then ReassignBindings(self)
        elseif event == "CVAR_UPDATE" then
            if key == "lockActionBars" then LockBars(self) end
        elseif event == "PLAYER_REGEN_ENABLED" then
            if self.pendingBindings then ReassignBindings(self) end
            if self.pendingLock then LockBars(self) end
            if self.pendingSame then self:ApplySameBars() end
            if self.pendingExtra then Kit.PlaceExtra(self) end
            DimAll(self)
            if self.pendingFly then self:FlyOut() end
            if self.pendingShapes then self:Reveal(self.revealed) end
            if paged and GetActionBarPage and GetActionBarPage() ~= 1 then
                local set = (C_ActionBar and C_ActionBar.SetActionBarPage) or ChangeActionBarPage
                if set then pcall(set, 1) end
            end
        elseif event == "ACTIONBAR_SHOWGRID" or event == "ACTIONBAR_HIDEGRID" then
            self.dragging = event == "ACTIONBAR_SHOWGRID"
            DimAll(self)
        elseif event == "MODIFIER_STATE_CHANGED" then
            if self.dynamic then UpdateMods(self)
            elseif paged and (key == "LALT" or key == "RALT") then ShowPeek(self, down == 1) end
        elseif event == "ACTIONBAR_SLOT_CHANGED" then
            if self.peek and self.peek:IsShown() then UpdatePeek(self) end
        else UpdatePage(self) end
    end)
end
