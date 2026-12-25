local _, ns = ...

local Pad = ns.Pad
if not (Pad and _G.C_GamePad and SetOverrideBindingClick) then return end

local KEY = "GonkastUIPadKey"
local TICK, HOLD, AGAIN, GLIDE = 0.1, 0.35, 0.09, 22
local LOOKS = 5
local STICK, SCROLL = 0.3, 14
local POINTER, POINTER_SIZE, REACH = "gamepad-largecursor-white", 26, 8
local STEPS = { Up = { 0, 1 }, Down = { 0, -1 }, Left = { -1, 0 }, Right = { 1, 0 } }
local KEYS = { PADDUP = "Up", PADDDOWN = "Down", PADDLEFT = "Left", PADDRIGHT = "Right",
               PAD2 = "Back", PADLTRIGGER = "Before", PADRTRIGGER = "After" }
local KINDS = { Button = true, CheckButton = true, Slider = true, EditBox = true, ItemButton = true }

local cursor = CreateFrame("Frame", "GonkastUIPadCursor", UIParent)
cursor:SetSize(POINTER_SIZE, POINTER_SIZE)
cursor:SetFrameStrata("TOOLTIP")
cursor:SetFrameLevel(9000)
local hand = CreateFrame("Frame", nil, cursor)
hand:SetAllPoints(cursor)
hand:Hide()
local arrow = hand:CreateTexture(nil, "OVERLAY")
arrow:SetAllPoints(hand)
local help = CreateFrame("Frame", nil, hand)
help:SetSize(10, 10)
local helpText
local key = CreateFrame("Button", KEY, UIParent)
key:SetSize(1, 1)
key:RegisterForClicks("AnyDown", "AnyUp")

local node, win, bound, held, fight, away, grabbed, many
local seen, shown = {}, {}
local stickY, rolled, stuck, idle = 0, 0, 0, 0

local function Manager()
    local mode = _G.GamepadMode
    return type(mode) == "table" and mode.FrameControlsManager or nil
end

local function Real(f)
    if type(f) ~= "table" or not f.IsVisible or not f:IsVisible() then return false end
    return f:GetEffectiveAlpha() > 0.05 and f:GetEffectiveScale() > 0.05
end

local function Spot(f)
    local x, y = f:GetCenter()
    if not (x and y) or ns.API.IsSecret(x) then return end
    local k = f:GetEffectiveScale()
    return x * k, y * k, f:GetWidth() * k / 2, f:GetHeight() * k / 2
end

local function InView(f, scroll)
    local x, y = Spot(f)
    if not x then return false end
    if not scroll then return true end
    local sx, sy, w, h = Spot(scroll)
    if not sx then return false end
    if y > sy + h then return false, 1 elseif y < sy - h then return false, -1 end
    return math.abs(x - sx) <= w
end

local function Gather(f, out, scroll)
    for _, c in ipairs({ f:GetChildren() }) do
        if not (c.IsForbidden and c:IsForbidden()) and c:IsShown() and not c:GetAttribute("nodeignore") then
            if c.padModal then out.modal = c end
            local kind = c:GetObjectType()
            if KINDS[kind] and not c.padModal and not c:GetAttribute("nodepass") and c:IsMouseEnabled()
                and not (c.IsEnabled and not c:IsEnabled()) and c:GetWidth() > 4 and c:GetHeight() > 4 then
                out[#out + 1] = { f = c, scroll = scroll }
            end
            Gather(c, out, kind == "ScrollFrame" and c or scroll)
        end
    end
    return out
end

local function Cover(f)
    local twin = Pad.Twin[f]
    return twin and twin:IsShown() and twin or nil
end

local function Nodes(windows)
    local out = {}
    for _, w in ipairs(windows) do
        local from = #out
        Gather(w, out)
        for _, extra in ipairs(Pad.windows) do
            if extra.padHome == w and extra:IsVisible() then out[#out + 1] = { f = extra } end
        end
        for real, twin in pairs(Pad.Twin) do
            if twin:GetParent() == w and real:IsVisible() then out[#out + 1] = { f = real } end
        end
        for i = from + 1, #out do out[i].win = w end
    end
    if not out.modal then return out end
    local only = Gather(out.modal, {})
    for _, e in ipairs(only) do e.win = win end
    return only, out.modal
end

local function Windows()
    local out = {}
    for _, w in ipairs(Pad.windows) do
        if not w.padHome and w:IsVisible() and (not w.padWhen or w.padWhen()) then out[#out + 1] = w end
    end
    return out
end

local function Script(f, name)
    local fn = f and f.GetScript and f:HasScript(name) and f:GetScript(name)
    if fn then pcall(fn, f) end
end

local function Hover(f, on)
    local twin = Pad.Twin[f]
    Script(f, on and "OnEnter" or "OnLeave")
    if twin then Script(twin, on and "OnEnter" or "OnLeave") end
    local b = twin or f
    if b.LockHighlight then if on then b:LockHighlight() else b:UnlockHighlight() end end
end

local function Focus(e)
    local f = e and e.f
    if grabbed and f ~= grabbed then grabbed = nil end
    if f == (node and node.f) then if e then node = e end return end
    local old = node
    node = e
    Pad.node = f
    if old then Hover(old.f, false) end
    if not e then return end
    win, stuck = e.win or win, 0
    Hover(f, true)
end

local function First(list, windows)
    local want = windows[#windows]
    for _, w in ipairs(windows) do if not seen[w] then want = w end end
    local best, score
    for _, e in ipairs(list) do
        local x, y = Spot(e.f)
        if x and InView(e.f, e.scroll) then
            local s = x - y * 2 + (e.win == want and 0 or 1e6) + (e.scroll and 0 or 1e4)
            if e.f:GetAttribute("nodepriority") then s = s - 1e5 end
            if not score or s < score then best, score = e, s end
        end
    end
    return best
end

local function Near(list, x, y)
    local best, score
    for _, e in ipairs(list) do
        local ex, ey = Spot(e.f)
        if ex and InView(e.f, e.scroll) then
            local s = (ex - x) ^ 2 + (ey - y) ^ 2 + (e.win == win and 0 or 1e6)
            if not score or s < score then best, score = e, s end
        end
    end
    return best
end

local function Seek(list, dx, dy, same)
    local x, y, w, h = Spot(node.f)
    if not x then return end
    local best, score
    for _, e in ipairs(list) do
        local ex, ey, ew, eh = Spot(e.f)
        if ex and e.f ~= node.f and (same and e.scroll == node.scroll or not same and InView(e.f, e.scroll)) then
            local ahead = (ex - x) * dx + (ey - y) * dy
            local aside = dx ~= 0 and math.abs(ey - y) - (h + eh) or math.abs(ex - x) - (w + ew)
            aside = math.max(0, aside)
            local off = dx ~= 0 and math.abs(ey - y) or math.abs(ex - x)
            if ahead > 2 and (aside == 0 or not same and aside < ahead * 2) then
                local s = ahead + aside * 3 + off * 0.35
                if not score or s < score then best, score = e, s end
            end
        end
    end
    return best
end

local function Sound(name)
    local kit = _G.SOUNDKIT and SOUNDKIT[name]
    if kit then PlaySound(kit) end
end

local function Step(way)
    if not node then return end
    local dx, dy = STEPS[way][1], STEPS[way][2]
    if grabbed then return grabbed.padGrab(dx, dy) end
    if dx ~= 0 and node.f:GetObjectType() == "Slider" then
        node.f:SetValue(node.f:GetValue() + dx * node.f:GetValueStep())
        return
    end
    local list = Nodes(shown)
    local to = dy ~= 0 and node.scroll and Seek(list, dx, dy, true) or Seek(list, dx, dy)
    if to then Focus(to) end
end

local function Jump(by)
    if #shown < 2 then return end
    local order = {}
    for _, w in ipairs(shown) do order[#order + 1] = w end
    table.sort(order, function(a, b) return (Spot(a) or 0) < (Spot(b) or 0) end)
    local at = 1
    for i, w in ipairs(order) do if w == win then at = i end end
    local to = order[(at - 1 + by) % #order + 1]
    local e = First(Nodes({ to }), { to })
    if e then Focus(e) end
end

local function Press(f, button)
    if button == "LeftButton" and f.padGrab then
        grabbed = grabbed ~= f and f or nil
        return grabbed and f.padGrab(0, 0)
    end
    if button == "RightButton" and f.guarded and f.padUse then return f.padUse(f) end
    if f:GetObjectType() == "EditBox" then return button == "LeftButton" and f:SetFocus() end
    local b = button == "LeftButton" and Cover(f) or f
    if b.Click then b:Click(button) end
end

local function Back()
    if GetCursorInfo() then return ClearCursor() end
    if grabbed then grabbed = nil return end
    if node and node.f:GetObjectType() == "EditBox" and node.f:HasFocus() then return node.f:ClearFocus() end
    local _, modal = Nodes(shown)
    if modal then return modal:Hide() end
    local w = win and win:IsVisible() and win or shown[#shown]
    if not w then return end
    if w.padClose then w.padClose() else w:Hide() end
end

local function Radial()
    local m = Pad.Native() and ns:GetModule("Radial", true)
    return m and m:IsEnabled() and m.keyButton and m or nil
end

key:SetScript("OnClick", function(_, what, down)
    idle = LOOKS
    if fight or not bound then return end
    local wheel = Radial()
    if wheel and wheel:IsOpen() then
        if down then return end
        if what == "Back" then wheel:Close() elseif what == "Before" then wheel:Turn(-1) elseif what == "After" then wheel:Turn(1) end
        cursor.wait = TICK
        return
    end
    if STEPS[what] then
        held = down and { way = what, t = HOLD } or nil
        if down then Step(what) end
    elseif down then
        return
    elseif what == "Select" or what == "Use" then
        if node then Press(node.f, what == "Select" and "LeftButton" or "RightButton") end
    elseif what == "Back" then Back()
    elseif what == "Before" then Jump(-1)
    elseif what == "After" then Jump(1)
    elseif what == "Away" then
        away = not away
        Sound("IG_MAINMENU_OPTION")
    end
    cursor.wait = TICK
end)

local function Named(f, button)
    if not f or f.guarded and button == "RightButton" or f:GetObjectType() == "EditBox" or f:GetObjectType() == "Slider" then return end
    if button == "LeftButton" and Cover(f) then return end
    local name = f:GetName()
    return name and _G[name] == f and name or nil
end

local SHUT = "InputFunctionBindingButton_PAD2"
local CIRCLE_KEYS = { PADDLEFT = { SHUT, "LeftButton" }, PADDRIGHT = { SHUT, "LeftButton" } }
local WHEEL_KEYS = {
    PAD1 = { "GonkastUIRadialClick", "LeftButton" }, PAD3 = { "GonkastUIRadialClick", "RightButton" },
    PADLSHOULDER = { KEY, "Before" }, PADRSHOULDER = { KEY, "After" }, PAD2 = { KEY, "Back" },
}

local function Wants(on, mine)
    local out = {}
    if on then
        for k, what in pairs(KEYS) do out[k] = { KEY, what } end
        local a, x = Named(node and node.f, "LeftButton"), Named(node and node.f, "RightButton")
        out.PAD1 = a and { a, "LeftButton" } or { KEY, "Select" }
        out.PAD3 = x and { x, "RightButton" } or { KEY, "Use" }
    end
    if mine then out.PADBACK = { KEY, "Away" } end
    return out
end

local function Bind(want)
    if InCombatLockdown() then return end
    if not next(want) then
        if bound then bound = nil ClearOverrideBindings(cursor) end
        return
    end
    bound = bound or {}
    for k in pairs(bound) do
        if not want[k] then bound[k] = nil SetOverrideBinding(cursor, true, k, nil) end
    end
    for k, to in pairs(want) do
        local said = to[2] and "CLICK " .. to[1] .. ":" .. to[2] or to[1]
        if bound[k] ~= said or GetBindingAction(k, true) ~= said then
            bound[k] = said
            if to[2] then SetOverrideBindingClick(cursor, true, k, to[1], to[2])
            else SetOverrideBinding(cursor, true, k, to[1]) end
        end
    end
end

local function Theirs()
    for _, n in ipairs({ "GamepadRadial", "GamepadHudMode" }) do
        local f = _G[n]
        if type(f) == "table" and f.IsShown and f:IsShown() then return true end
    end
    local m = Manager()
    if not m then return false end
    if m.isUIFocused and Real(m.focusedFrame) then return true end
    for _, f in ipairs(m.shownFrames or {}) do
        if f:IsShown() and not Real(f) then return not m.isUIFocused, true end
    end
    return false
end

local menus = {}
Pad.OnMenu = function(fn) menus[#menus + 1] = fn end
local function Menu()
    local f = Pad.Native() and _G.GamepadRadial
    local open = f and f:IsShown() or false
    if open == (Pad.menu or false) then return end
    Pad.menu = open
    for _, fn in ipairs(menus) do pcall(fn, open) end
end

Pad.Focused = function()
    local m = Pad.Native() and Manager()
    return Pad.active or m and m.isUIFocused or false
end

local heard = {}
Pad.OnFocus = function(fn) heard[#heard + 1] = fn end
local focus
local function Listen()
    local m = Pad.Native() and Manager()
    local now = m and m.isUIFocused and (m.topSuspendedFrame or m.focusedFrame) or nil
    if now == focus then return end
    focus = now
    for _, fn in ipairs(heard) do pcall(fn, now) end
end

local function Help(on)
    local w = on and win
    if not w then return help:Hide() end
    if not helpText then
        helpText = help:CreateFontString(nil, "OVERLAY")
        ns.Canvas.StyleText(helpText, 14)
        ns.Canvas.Paint(helpText, "text")
        helpText:SetPoint("CENTER")
    end
    local out, e = {}, node and node.f
    local function Add(k, text)
        local art = Pad.Icon(k)
        if art then out[#out + 1] = art .. " " .. text end
    end
    local kind = e and e:GetObjectType()
    if kind == "Slider" then Add("PADDRIGHT", "Adjust")
    elseif kind == "EditBox" then Add("PAD1", "Type")
    elseif e and e.padGrab then Add("PAD1", grabbed and "Drop" or "Move")
    elseif e then Add("PAD1", GetCursorInfo() and "Place" or "Select") end
    if e and e.padGrab then Add("PAD3", "Reset") elseif e and (e.row or Pad.Twin[e]) then Add("PAD3", "Use") end
    if #shown > 1 then Add("PADRTRIGGER", "Next window") end
    Add("PAD2", GetCursorInfo() and "Cancel" or w.padSays and w.padSays() or "Close")
    helpText:SetText(table.concat(out, "    "))
    help:ClearAllPoints()
    if w:GetHeight() > UIParent:GetHeight() * 0.95 then help:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 24)
    elseif (w:GetBottom() or 0) > 34 then help:SetPoint("TOP", w, "BOTTOM", 0, -14)
    else help:SetPoint("BOTTOM", w, "TOP", 0, 14) end
    help:Show()
end

local function Off()
    held, stickY = nil, 0
    if node then Focus(nil) end
    Pad.active, cursor.x = false, nil
    hand:Hide()
    help:Hide()
end

local function Check()
    Listen()
    Menu()
    shown = Windows()
    local fresh
    for _, w in ipairs(shown) do if not seen[w] then fresh = true end end
    if fresh or #shown == 0 then away = nil end
    local on, mine = false, false
    if not fight and not InCombatLockdown() and #shown > 0 and Pad.Theirs() then
        local yield, tied = Theirs()
        on = not yield and (tied or not away)
        mine = not yield and not tied
    end
    if on then
        idle = idle + 1
        if fresh or idle >= LOOKS or #shown ~= many or not (node and node.f:IsVisible()) then
            idle, many = 0, #shown
            local list = Nodes(shown)
            local still
            for _, e in ipairs(list) do if node and e.f == node.f then still = e end end
            if fresh or not still then
                local x, y = node and not fresh and cursor.cx, cursor.cy
                still = x and Near(list, x, y) or First(list, shown)
            end
            Focus(still)
        end
        Pad.active = true
        hand:Show()
    elseif Pad.active then
        Off()
    end
    seen = {}
    for _, w in ipairs(shown) do seen[w] = true end
    local wheel = Radial()
    if wheel and Pad.menu then wheel:Close() end
    local circle = wheel and Pad.menu and wheel.circle and _G[SHUT] and _G.GamepadRadial.currentMainMenuPageIndex
        and not fight and not InCombatLockdown() and true or false
    Pad.swap = circle
    if circle then
        Bind(CIRCLE_KEYS)
    elseif wheel and wheel:IsOpen() then
        Bind(WHEEL_KEYS)
    else
        Bind(Wants(on, mine))
    end
    Help(on)
    local stick = on
    if stick ~= cursor.stick and cursor.EnableGamePadStick then
        cursor.stick = stick
        cursor:EnableGamePadStick(stick)
    end
end

local function Wheel(way)
    local f = node and node.f
    if f and f:GetObjectType() == "Slider" then f = f:GetParent() end
    while f do
        local fn = f:HasScript("OnMouseWheel") and f:GetScript("OnMouseWheel")
        if fn then pcall(fn, f, way) return true end
        if f == win then return end
        f = f:GetParent()
    end
end

cursor:SetScript("OnUpdate", function(self, el)
    self.wait = (self.wait or 0) + el
    if self.wait >= TICK then
        self.wait = 0
        Check()
        if node and node.scroll then
            local ok, way = InView(node.f, node.scroll)
            if not ok and way and stuck < 40 and stickY == 0 then
                stuck = stuck + 1
                Wheel(way)
            end
        end
    end
    if not Pad.active then return end
    if held then
        held.t = held.t - el
        if held.t <= 0 then
            held.t = AGAIN
            Step(held.way)
        end
    end
    if stickY ~= 0 then
        rolled = rolled + stickY * el * SCROLL
        while math.abs(rolled) >= 1 do
            local way = rolled > 0 and 1 or -1
            rolled = rolled - way
            if not Wheel(way) then rolled = 0 end
        end
        if node and not InView(node.f, node.scroll) and self.cx then
            Focus(Near(Nodes(shown), self.cx, self.cy) or node)
        end
    end
    local x, y, w = nil, nil, nil
    if node then x, y, w = Spot(node.f) end
    if not x then return end
    self.cx, self.cy = x, y
    x = x - w
    if not self.x then self.x, self.y = x, y end
    local k = 1 - math.exp(-GLIDE * el)
    self.x, self.y = self.x + (x - self.x) * k, self.y + (y - self.y) * k
    local s = self:GetEffectiveScale()
    self:ClearAllPoints()
    self:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", (self.x + REACH) / s, self.y / s)
end)
if cursor:HasScript("OnGamePadStick") then
    cursor:SetScript("OnGamePadStick", function(_, stick, _, y)
        if stick ~= "Camera" or not Pad.active then return true end
        stickY = math.abs(y or 0) > STICK and y or 0
        return false
    end)
end
cursor:SetScript("OnHide", function() Off() Bind({}) end)
cursor:RegisterEvent("PLAYER_REGEN_DISABLED")
cursor:RegisterEvent("PLAYER_REGEN_ENABLED")
cursor:RegisterEvent("PLAYER_LOGIN")
cursor:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_LOGIN" then
        local found = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(POINTER)
        if found then arrow:SetAtlas(POINTER) else arrow:SetTexture("Interface\\CURSOR\\Point") end
        local tint = _G.GAMEPAD_SMARTNAV_CURSOR_COLOR
        if tint then arrow:SetVertexColor(tint:GetRGB()) end
        if _G.InputUtil then Pad.WatchDevice({}, function() self.wait = TICK end) end
        return
    end
    fight = event == "PLAYER_REGEN_DISABLED"
    if fight then
        Off()
        Pad.swap = false
        local wheel = Radial()
        if wheel and wheel:IsOpen() then wheel:Close() end
        Bind({})
    end
    self.wait = TICK
end)

Pad.Soon = function() cursor.wait = TICK end

Pad.Drop = function()
    Pad.swap = false
    if bound and bound.PADDLEFT == "CLICK " .. SHUT .. ":LeftButton" then Bind({}) end
    cursor.wait = TICK
end

Pad.Go = function(f)
    if not Pad.active then return end
    for _, e in ipairs(Nodes(shown)) do
        if e.f == f then return Focus(e) end
    end
end
