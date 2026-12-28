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

local PAGE_SNIPPET = [[
    if newstate == "possess" or newstate == "dragon" or newstate == "11" then
        if HasVehicleActionBar() then
            newstate = GetVehicleBarIndex()
        elseif HasOverrideActionBar() then
            newstate = GetOverrideBarIndex()
        elseif HasTempShapeshiftActionBar() then
            newstate = GetTempShapeshiftBarIndex()
        elseif HasBonusActionBar() then
            newstate = GetBonusBarIndex()
        else
            newstate = nil
        end
        if not newstate then newstate = 12 end
    end
    self:SetAttribute("state", newstate)
    control:ChildUpdate("state", newstate)
]]
local HOLD_SNIPPET = [[
    if newstate ~= "possess" and newstate ~= "dragon" and newstate ~= "11" then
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
]] .. PAGE_SNIPPET

local STANCE_INDEX = {
    DRUID = { cat = 1, bear = 3, moonkin = 4 },
    ROGUE = { stealth = 1 },
    EVOKER = { soar = 1 },
    WARRIOR = ns.IsForever and { battle = 1, def = 2, berserker = 3 } or nil,
}
local STANCE_PAGES = {
    DRUID = { bear = 9, cat = 7, prowl = 8 },
    ROGUE = { stealth = 7 },
    EVOKER = { soar = 7 },
    WARRIOR = ns.IsForever and { battle = 7, def = 8, berserker = 9 } or nil,
}

local MODS = { "ALT-CTRL-SHIFT-", "ALT-CTRL-", "ALT-SHIFT-", "CTRL-SHIFT-", "ALT-", "CTRL-", "SHIFT-" }

local PAIRS = 5

local function ExtraPages()
    local pages = {}
    for i = 5, 7 do
        if _G["MultiBar" .. i] then pages[#pages + 1] = i + 8 end
    end
    local _, class = UnitClass("player")
    local used = { [10] = class == "DRUID" }
    for _, page in pairs(STANCE_PAGES[class] or {}) do used[page] = true end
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
    local _, class = UnitClass("player")
    local s = "[vehicleui][overridebar][possessbar][shapeshift]possess;[bonusbar:5]dragon;"
    if dynamic then
        s = s .. ModConditions(keys)
    else
        for i = 2, 6 do s = s .. ("[bar:%d]%d;"):format(i, i) end
    end
    local idx, pages = STANCE_INDEX[class], STANCE_PAGES[class]
    if idx and pages then
        if class == "DRUID" then s = s .. ("[bonusbar:%d,stealth:1]%d;"):format(idx.cat, pages.prowl) end
        for id, bonus in pairs(idx) do
            if pages[id] then s = s .. ("[bonusbar:%d]%d;"):format(bonus, pages[id]) end
        end
    end
    return s .. "1"
end

local hider = CreateFrame("Frame")
hider:Hide()

local PurgeKey = ns.Blizzard.Purge

local function HideBarFrame(frame, clearEvents)
    if not frame then return end
    if clearEvents then frame:UnregisterAllEvents() end
    if frame.system then PurgeKey(frame, "isShownExternal") end
    if frame.HideBase then frame:HideBase() else frame:Hide() end
    frame:SetParent(hider)
end

local function HideBlizzard()
    HideBarFrame(_G.MainMenuBar, false)
    HideBarFrame(_G.MainActionBar, false)
    HideBarFrame(_G.BagsBar, true)
    for _, n in ipairs({ "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft", "MultiBarRight",
                         "MultiBar5", "MultiBar6", "MultiBar7" }) do
        HideBarFrame(_G[n], true)
    end
    for i = 1, 12 do
        for _, pre in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
                               "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button",
                               "MultiBar6Button", "MultiBar7Button" }) do
            local b = _G[pre .. i]
            if b then
                b:Hide()
                b:UnregisterAllEvents()
                local put = b.SetAttributeNoHandler or b.SetAttribute
                put(b, "statehidden", true)
            end
        end
    end
    if _G.MainMenuBar then
        for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID" }) do
            pcall(_G.MainMenuBar.UnregisterEvent, _G.MainMenuBar, e)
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
        for _, key in ipairs({ GetBindingKey(btn.__binding or ("ACTIONBUTTON" .. i)) }) do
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

local function FitShade(self)
    local shade = self.shade
    if not shade then return end
    local rows, from, to = 0, shade.n, 1
    for i, btn in ipairs(self.buttons) do
        if not btn.side and btn:GetAlpha() > 0 then
            local at = (i - 1) % shade.n + 1
            rows, from, to = math.max(rows, math.ceil(i / shade.n)), math.min(from, at), math.max(to, at)
        end
    end
    shade.tex:SetShown(rows > 0)
    if rows > 0 then
        local h = (rows - 1) * shade.row + shade.size
        Kit.RowShade(shade.owner, shade.x + (from - 1) * shade.step, shade.y + shade.h - h, (to - from) * shade.step + shade.size, h, shade.tex)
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
    if not self.bar or self.bar2 then return end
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
    bar:SetAttribute("_onstate-page", self.dynamic and HOLD_SNIPPET or PAGE_SNIPPET)
    if self.dynamic then
        bar:SetAttribute("_onstate-hold", [[ local newstate = self:GetAttribute("state-page") or "1" ]] .. HOLD_SNIPPET)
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

local STACK = {
    { name = "GonkastUIActionButton", binding = "ACTIONBUTTON", first = 1, paged = true },
    { name = "GonkastUIBottomLeftButton", binding = "MULTIACTIONBAR1BUTTON", first = 61 },
    { name = "GonkastUIBottomRightButton", binding = "MULTIACTIONBAR2BUTTON", first = 49 },
}
local STACK_N, STACK_SIZE, STACK_STEP, STACK_ROW = 12, 42, 50, 48

local ROWS_LIKE = { x = 674, y = 882, size = 44, step = 48 }

local function StackGeometry()
    if C.Like() then return ROWS_LIKE.x, ROWS_LIKE.y, (STACK_N - 1) * STACK_STEP + STACK_SIZE end
    local a1, a8 = C.Get("action-1"), C.Get("action-" .. NUM)
    local cx = (a1 and a8) and (a1.x + a8.x + a8.w) / 2 or 960
    local top = a1 and (a1.y - 8) or 938
    local w = (STACK_N - 1) * STACK_STEP + STACK_SIZE
    return cx - w / 2, top, w
end

local function StackBox(row, i)
    local x0, top = StackGeometry()
    if C.Like() then row = #STACK + 1 - row end
    return { x = x0 + (i - 1) * STACK_STEP, y = top + (row - 1) * STACK_ROW, w = STACK_SIZE, h = STACK_SIZE }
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

local function MakeStackButton(self, parent, row, i)
    local def = STACK[row]
    local btn, over = SlotButton(parent, (row - 1) * STACK_N + i, def.name .. i, StackBox(row, i), function(b)
        if def.paged then
            for k = 1, 18 do b:SetState(k, "action", (k - 1) * 12 + i) end
            b:SetState(0, "action", i)
            if i == STACK_N then for k = 16, 18 do b:SetState(k, "custom", Kit.EXIT_BUTTON) end end
        else
            for k = 0, 18 do b:SetState(k, "action", def.first + i - 1) end
        end
        local cfg = ButtonConfig(i)
        cfg.keyBoundTarget = def.binding .. i
        b:UpdateConfig(cfg)
        b.__binding = def.binding .. i
    end)
    KeyLabel(btn, over)
    btn.gkEdge, btn.still = over, not def.paged
    return btn
end

local function BuildStacked(self, g)
    if C.Like() then STACK_SIZE, STACK_STEP, STACK_ROW = ROWS_LIKE.size, ROWS_LIKE.step, ROWS_LIKE.step end
    local x0, top, w = StackGeometry()
    local h = (#STACK - 1) * STACK_ROW + STACK_SIZE
    local bar = CreateFrame("Frame", "GonkastUIActionBar", g, "SecureHandlerStateTemplate")
    local up = C.Like() and #STACK - 1 or 0
    C.Place(bar, nil, g, { x = x0, y = top + up * STACK_ROW, w = w, h = STACK_SIZE })
    bar:SetAttribute("_onstate-page", PAGE_SNIPPET)
    local rest = CreateFrame("Frame", "GonkastUIActionBar2", g, "SecureHandlerStateTemplate")
    C.Place(rest, nil, g, { x = x0, y = top + (up > 0 and 0 or STACK_ROW), w = w, h = h - STACK_ROW })
    self.shade = up > 0 and { tex = Kit.RowShade(bar, x0, top, w, h), owner = bar, x = x0, y = top, h = h,
        n = STACK_N, step = STACK_STEP, row = STACK_ROW, size = STACK_SIZE } or nil
    self.bar, self.bar2 = bar, rest
    self.buttons, self.dots = {}, {}
    for row = 1, #STACK do
        for i = 1, STACK_N do
            local ok, btn = pcall(MakeStackButton, self, row == 1 and bar or rest, row, i)
            if ok and btn then
                btn.below = row ~= (up > 0 and #STACK or 1)
                self.buttons[#self.buttons + 1] = btn
            end
        end
    end
    RegisterStateDriver(bar, "page", PageDriver())
    RegisterStateDriver(bar, "visibility", "[petbattle] hide; show")
    RegisterStateDriver(rest, "visibility", "[petbattle][vehicleui][overridebar][possessbar] hide; show")
    for _, btn in ipairs(self.buttons) do btn:UpdateAction() end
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

local SIDE = { x = 1866, y = 400, size = 40, step = 45, n = 12, first = 25, binding = "MULTIACTIONBAR3BUTTON" }
M.HasSide = function(self) return C.Like() ~= nil and self.db.profile.sideBar ~= false end
local function BuildSide(self)
    if not M.HasSide(self) then return end
    local g = C.Group("SideBarGroup", "RIGHT")
    local bar = CreateFrame("Frame", "GonkastUISideBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, { x = SIDE.x, y = SIDE.y, w = SIDE.size, h = (SIDE.n - 1) * SIDE.step + SIDE.size })
    self.sideBar = bar
    for i = 1, SIDE.n do
        local box = { x = SIDE.x, y = SIDE.y + (i - 1) * SIDE.step, w = SIDE.size, h = SIDE.size }
        local made, btn, over = pcall(SlotButton, bar, #STACK * STACK_N + i, "GonkastUISideButton" .. i, box, function(b)
            for k = 0, 18 do b:SetState(k, "action", SIDE.first + i - 1) end
            local cfg = ButtonConfig(i)
            cfg.keyBoundTarget = SIDE.binding .. i
            b:UpdateConfig(cfg)
            b.__binding = SIDE.binding .. i
        end)
        if made and btn then
            btn.side, btn.still, btn.gkEdge = true, true, over
            KeyLabel(btn, over)
            self.buttons[#self.buttons + 1] = btn
            btn:UpdateAction()
        end
    end
    RegisterStateDriver(bar, "visibility", "[petbattle][vehicleui][overridebar][possessbar] hide; show")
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
    local g = C.Group("ActionBarGroup", "BOTTOM")
    local mode = C.BarMode()
    self.dynamic = mode == "dynamic"
    self.direct = mode == "pad" and not _G.ConsolePort
    if C.Layout() == "plates" and mode ~= "stacked" and self.db.profile.comb ~= false then MoveToComb() end
    if mode == "stacked" then BuildStacked(self, g)
    else BuildPaged(self, g) end
    BuildSide(self)

    HideBlizzard()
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
        if self.shade and not late then
            late = true
            C_Timer.After(0, function() late = nil FitShade(self) end)
        end
    end)
    DimAll(self)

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
