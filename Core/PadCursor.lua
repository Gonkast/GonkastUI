local _, ns = ...

local Pad = ns.Pad
if not (Pad and _G.C_GamePad and SetOverrideBindingClick) then return end

local KEY = "GonkastUIPadKey"
local TICK, HOLD, AGAIN, GLIDE, QUICK = 0.1, 0.35, 0.09, 22, 10
local LOOKS = 5
local STICK, SCROLL = 0.3, 14
local POINTER, POINTER_SIZE, REACH = "gamepad-largecursor-white", 26, 8
local STEPS = { Up = { 0, 1 }, Down = { 0, -1 }, Left = { -1, 0 }, Right = { 1, 0 } }
local KEYS = { PADDUP = "Up", PADDDOWN = "Down", PADDLEFT = "Left", PADDRIGHT = "Right",
               PAD2 = "Back", PADLTRIGGER = "Before", PADRTRIGGER = "After" }
local ASKS = { Select = "PAD1", Use = "PAD3", More = "PAD4" }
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

local function InView(f, scroll, whole)
    local x, y, _, tall = Spot(f)
    if not x then return false end
    if not scroll then return true end
    local sx, sy, w, h = Spot(scroll)
    if not sx then return false end
    local edge = whole and h > tall and h - tall or h
    if y > sy + edge then return false, 1 elseif y < sy - edge then return false, -1 end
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
    local out, top = {}, nil
    for _, w in ipairs(windows) do if w.padTop and w:IsShown() then top = w end end
    for _, w in ipairs(top and { top } or windows) do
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
    for _, e in ipairs(only) do e.win = top or win end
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
    if b.Feel then b.Feel(on) end
    if b.LockHighlight then if on then b:LockHighlight() else b:UnlockHighlight() end end
end

local function Own(f, k)
    local own = f and f.padKeys and f.padKeys[k]
    return own and (not own.when or own.when(f)) and own or nil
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
        local beside = dx ~= 0 and node.f.padRow and e.f.padRow and node.f.padRow ~= e.f.padRow
        if ex and e.f ~= node.f and not beside and (same and e.scroll == node.scroll or not same and InView(e.f, e.scroll)) then
            local ahead = (ex - x) * dx + (ey - y) * dy
            local aside = dx ~= 0 and math.abs(ey - y) - (h + eh) or math.abs(ex - x) - (w + ew)
            aside = math.max(0, aside)
            local off = dx ~= 0 and math.abs(ey - y) or math.abs(ex - x)
            if ahead > 2 and (aside == 0 or not same and aside < ahead * 2) and (dx == 0 or not e.f.padTitle or node.f.padTitle) then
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
        local s, step = node.f, node.f:GetValueStep()
        if s.padFast and held then
            local low, high = s:GetMinMaxValues()
            for _ = 1, math.floor((held.n or 0) / QUICK) do if step * 10 <= (high - low) / 3 then step = step * 10 end end
        end
        s:SetValue(s:GetValue() + dx * step)
        return
    end
    if dy ~= 0 and win and win.padStep and win.padStep(node.f, dy) then
        Hover(node.f, false)
        Hover(node.f, true)
        return
    end
    local list = Nodes(shown)
    local to = dy ~= 0 and node.scroll and Seek(list, dx, dy, true) or Seek(list, dx, dy)
    if to then Focus(to) end
end

local function Jump(by)
    if #shown < 2 or win and win.padTop and win:IsShown() then return end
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
    if node and node.f:GetObjectType() == "EditBox" and node.f:HasFocus() and not node.f.padHome then return node.f:ClearFocus() end
    local _, modal = Nodes(shown)
    if modal then return (modal.padBack or modal.Hide)(modal) end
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
    elseif ASKS[what] then
        local own = node and Own(node.f, ASKS[what])
        if own then own.run(node.f)
        elseif node and what ~= "More" then Press(node.f, what == "Select" and "LeftButton" or "RightButton") end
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

local function Straight(f, k, button)
    local own = Own(f, k)
    if own then return own.click and own.click(f) end
    return Named(f, button)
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
        local f = node and node.f
        local a, x = Straight(f, "PAD1", "LeftButton"), Straight(f, "PAD3", "RightButton")
        out.PAD1 = a and { a, "LeftButton" } or { KEY, "Select" }
        out.PAD3 = x and { x, Own(f, "PAD3") and "LeftButton" or "RightButton" } or { KEY, "Use" }
        out.PAD4 = { KEY, "More" }
        for k, to in pairs(win and win.padBinds and win.padBinds() or {}) do out[k] = to end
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

local LINE, EDGE, SIDE, LEAST, MOST, MANY = 28, 6, 12, 170, 300, 14
local board, box, Open

local function Lines()
    local d = {}
    local function Add(kind, text, run, on)
        local e = Lines()
        e.kind, e.text, e.run, e.on = kind, text, run, on
        d[#d + 1] = e
        return e
    end
    d.CreateTitle = function(_, text) return Add("title", text) end
    d.CreateButton = function(_, text, run) return Add("button", text, run) end
    d.CreateCheckbox = function(_, text, on, run) return Add("button", text, run, on) end
    d.CreateRadio = function(_, text, on, set, id)
        return Add("button", text, function() set(id) end, function() return on(id) end)
    end
    d.CreateDivider = function() end
    d.CreateCount = function(_, count) return Add("count", count) end
    return d
end

local function Fit(root)
    if #root <= MANY then return end
    local rest = Lines()
    rest.kind, rest.text = "button", "More"
    for i = MANY, #root do
        rest[#rest + 1] = root[i]
        root[i] = nil
    end
    root[MANY] = rest
end

local function Choose(e)
    if #e > 0 then
        e.up = box.now
        return Open(e, box.owner)
    end
    box:Hide()
    if e.run then e.run(box.count) end
end

local function Label(parent)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    ns.Canvas.StyleText(fs, 14)
    return fs
end

local function Slide()
    local s = CreateFrame("Slider", nil, box)
    s:SetOrientation("HORIZONTAL")
    s:SetObeyStepOnDrag(true)
    s:SetHeight(LINE)
    local thumb = s:CreateTexture(nil, "ARTWORK")
    thumb:SetColorTexture(1, 0.78, 0.31, 0.5)
    thumb:SetSize(4, LINE - 6)
    s:SetThumbTexture(thumb)
    s.text = Label(s)
    s.text:SetPoint("CENTER")
    ns.Canvas.Paint(s.text, "title")
    s.Say = function(_, v)
        local step = s:GetValueStep()
        box.count = math.floor(v / step + 0.5) * step
        s.text:SetText((Pad.Icon("PADDLEFT") or "<") .. "   " .. box.count .. "   " .. (Pad.Icon("PADDRIGHT") or ">"))
    end
    s:SetScript("OnValueChanged", s.Say)
    s.padFast = true
    s.padKeys = { PAD1 = { says = function() return box.yes.text end, run = function() Choose(box.yes) end } }
    return s
end

local function Build()
    board = CreateFrame("Button", "GonkastUIPadList", UIParent)
    board:Hide()
    board:SetAllPoints(UIParent)
    board:SetFrameStrata("FULLSCREEN_DIALOG")
    board:RegisterForClicks("AnyUp")
    box = CreateFrame("Frame", nil, board, "BackdropTemplate")
    box:SetBackdrop({
        bgFile = ns.Canvas.SkinTga("inset_bg"), edgeFile = ns.Canvas.SkinTga("inset_border"),
        tile = true, tileSize = 128, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    local bg = box:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetPoint("TOPLEFT", box, "TOPLEFT", 3, -3)
    bg:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -3, 3)
    bg:SetColorTexture(0.05, 0.04, 0.03, 0.96)
    box:EnableMouse(true)
    box:SetClampedToScreen(true)
    box.padModal, box.rows = true, {}
    box.padBack = function()
        if box.now.up then Open(box.now.up, box.owner) else box:Hide() end
    end
    board:SetScript("OnClick", function() box:Hide() end)
    board:SetScript("OnHide", function() box:Hide() end)
    box:SetScript("OnHide", function()
        board:Hide()
        if box.owner then Pad.Go(box.owner) end
    end)
    board.padTop = true
    ns.EscClose(board)
    Pad.Window(board, true)
end

local function Row(i)
    local r = box.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, box)
    r.text = Label(r)
    r.text:SetPoint("LEFT", r, "LEFT", SIDE, 0)
    r.text:SetJustifyH("LEFT")
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(r)
    hl:SetColorTexture(1, 0.9, 0.7, 0.10)
    r:SetScript("OnClick", function() Choose(r.entry) end)
    box.rows[i] = r
    return r
end

Open = function(root, owner)
    if not board then Build() end
    Fit(root)
    box.owner, box.now, box.count, box.yes = owner, root, nil, root[#root]
    local wide, high, n = LEAST, EDGE, 0
    for i, e in ipairs(root) do
        if e.kind ~= "count" then
            local r = Row(i)
            r.entry = e
            r.text:SetWidth(0)
            r.text:SetText((e.text or "") .. (#e > 0 and "  >" or ""))
            wide = math.max(wide, math.min(MOST, math.ceil(r.text:GetStringWidth() or 0) + 1))
        end
    end
    if box.slide then box.slide:Hide() end
    for i, e in ipairs(root) do
        local r = box.rows[i]
        if e.kind == "count" then
            if r then r:Hide() end
            box.slide = box.slide or Slide()
            r = box.slide
            r:SetValueStep(e.text.step)
            r:SetMinMaxValues(e.text.low, e.text.high)
            r:SetValue(e.text.low)
            r:Say(e.text.low)
        else
            local title = e.kind == "title"
            r:EnableMouse(not title)
            ns.Canvas.Paint(r.text, (title or e.on and e.on()) and "title" or "text")
            r.text:SetWidth(wide)
            r:SetHeight(math.max(LINE, math.ceil(r.text:GetStringHeight() or 0) + 12))
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", box, "TOPLEFT", EDGE, -high)
        r:SetWidth(wide + SIDE * 2)
        r:Show()
        high, n = high + r:GetHeight(), i
    end
    for i = n + 1, #box.rows do box.rows[i]:Hide() end
    box:SetSize(wide + SIDE * 2 + EDGE * 2, high + EDGE)
    box:ClearAllPoints()
    local x = owner and owner:GetCenter()
    if x then
        local right = x * owner:GetEffectiveScale() > UIParent:GetWidth() * UIParent:GetEffectiveScale() / 2
        box:SetPoint(right and "RIGHT" or "LEFT", owner, right and "LEFT" or "RIGHT", right and -8 or 8, 0)
    else
        box:SetPoint("CENTER", board, "CENTER")
    end
    box:Show()
    board:Show()
    seen[board] = nil
    cursor.wait = TICK
end

Pad.Menu = function(owner, fill)
    if not Pad.Native() then return MenuUtil.CreateContextMenu(owner, fill) end
    local root = Lines()
    fill(owner, root)
    Open(root, owner)
end

Pad.Ask = function(owner, text, yes, run, careful)
    Pad.Menu(owner, function(_, root)
        root:CreateTitle(text)
        if careful then root:CreateButton(CANCEL or "Cancel") end
        root:CreateButton(yes, run)
        if not careful then root:CreateButton(CANCEL or "Cancel") end
    end)
end

Pad.Amount = function(owner, text, low, high, step, yes, run)
    Pad.Menu(owner, function(_, root)
        root:CreateTitle(text)
        root:CreateCount({ low = low, high = high, step = step })
        root:CreateButton(yes, run)
    end)
end

Pad.Popup = function(name, a, b, data)
    local info = StaticPopupDialogs[name]
    if not (Pad.Native() and info) then return StaticPopup_Show(name, a, b, data) end
    Pad.Ask(Pad.node, info.text:format(a, b), info.button1, function() info.OnAccept(nil, data) end,
        info.showAlert or info.padCareful)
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

Pad.FocusOn = function() return focus end

Pad.Release = function(f)
    local m = Pad.Native() and not InCombatLockdown() and Manager()
    if m and f and m.FrameHidden then pcall(m.FrameHidden, m, f) end
end

Pad.OnShortcut = function(setup, name, fn)
    local f = _G.GamepadMainActionBarFrame
    local bar = f and f.PageUnit and f.PageUnit.ShortcutsActionBar
    if not (bar and bar[setup]) then return false end
    local function Hook()
        local b = bar[name]
        if b then b:HookScript("OnClick", function(_, _, down) if down then fn() end end) end
    end
    Hook()
    hooksecurefunc(bar, setup, Hook)
    return true
end

Pad.ToChat = function(link)
    local u = _G.ChatFrameUtil or {}
    local insert, open = u.InsertLink or _G.ChatEdit_InsertLink, u.OpenChat or _G.ChatFrame_OpenChat
    if link and not (insert and insert(link)) and open then open(link) end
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
    local function Mine(k)
        local own = Own(e, k)
        local says = own and own.says
        if own then Add(k, type(says) == "function" and says(e) or says) end
        return own ~= nil
    end
    local kind = e and e:GetObjectType()
    if Mine("PAD1") then
    elseif kind == "Slider" then Add("PADDRIGHT", "Adjust")
    elseif kind == "EditBox" then Add("PAD1", "Type")
    elseif e and e.padGrab then Add("PAD1", grabbed and "Drop" or "Move")
    elseif e then Add("PAD1", GetCursorInfo() and "Place" or "Select") end
    if Mine("PAD3") then
    elseif e and e.padGrab then Add("PAD3", "Reset") elseif e and (e.row or Pad.Twin[e]) then Add("PAD3", "Use") end
    Mine("PAD4")
    if w.padHints then w.padHints(Add) end
    if #shown > 1 and not w.padTop then Add("PADRTRIGGER", "Next window") end
    Add("PAD2", GetCursorInfo() and "Cancel" or w.padSays and w.padSays() or "Close")
    helpText:SetText(table.concat(out, "    "))
    help:ClearAllPoints()
    local box = w.padBox or w
    if box:GetHeight() > UIParent:GetHeight() * 0.95 then help:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 24)
    elseif (box:GetBottom() or 0) > 34 then help:SetPoint("TOP", box, "BOTTOM", 0, -14)
    else help:SetPoint("BOTTOM", box, "TOP", 0, 14) end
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
    if win and win.padWheel and not win.padWheel(way) then return true end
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
            local ok, way = InView(node.f, node.scroll, true)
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
            held.t, held.n = AGAIN, (held.n or 0) + 1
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
        if box then box:Hide() end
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
