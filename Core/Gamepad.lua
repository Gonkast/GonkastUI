local _, ns = ...

local Pad = {}
ns.Pad = Pad

local function CP(method)
    local c = _G.ConsolePort
    return type(c) == "table" and type(c[method]) == "function" and c or nil
end

local function Try(method, ...)
    local c = CP(method)
    if not c then return end
    local ok, r = pcall(c[method], c, ...)
    if ok then return r end
end

Pad.Ignore = function(frame) frame:SetAttribute("nodeignore", true) end
Pad.Pass = function(frame) frame:SetAttribute("nodepass", true) end
Pad.First = function(frame) frame:SetAttribute("nodepriority", 1) end
Pad.OwnKeys = function(button) button:SetAttribute("ignoregamepadhotkey", true) end

Pad.windows = {}
Pad.Twin = setmetatable({}, { __mode = "k" })
Pad.Window = function(frame, own)
    if not tContains(Pad.windows, frame) then Pad.windows[#Pad.windows + 1] = frame end
    if not own then Try("AddInterfaceCursorFrame", frame) end
end
Pad.IsNode = function(frame) return Pad.active and Pad.node == frame or Try("IsCursorNode", frame) and true or false end
Pad.Move = function(frame)
    if Pad.active then return Pad.Go(frame) end
    Try("SetCursorNodeIfActive", frame)
end

local HELD = { "PADLTRIGGER", "PADRTRIGGER", "PADLSHOULDER", "PADRSHOULDER" }
Pad.Held = function()
    if Pad.active or not (IsKeyDown and Pad.InUse()) then return false end
    for _, key in ipairs(HELD) do
        local ok, down = pcall(IsKeyDown, key)
        if ok and down then return true end
    end
    return false
end

Pad.Down = function(key)
    local ok, down = pcall(IsKeyDown or function() end, key)
    if ok and down then return true end
    local g = _G.C_GamePad
    if not (g and g.ButtonBindingToIndex and g.GetDeviceMappedState) then return false end
    local at = g.ButtonBindingToIndex(key)
    local state = at and g.GetDeviceMappedState(g.GetActiveDeviceID())
    return state and state.buttons and state.buttons[at + 1] and true or false
end

Pad.Connected = function()
    local g = _G.C_GamePad
    if not (g and g.IsEnabled and g.GetActiveDeviceID) then return false end
    return g.IsEnabled() and g.GetActiveDeviceID() ~= nil
end

Pad.Native = function()
    local u = _G.InputUtil
    if _G.ConsolePort or not (u and u.IsGamepadUIEnabled) then return false end
    local ok, on = pcall(u.IsGamepadUIEnabled)
    return ok and on == true
end

local ART = {
    Letters = {
        PADLTRIGGER = "xbox1-trigger-lt", PADRTRIGGER = "xbox1-trigger-rt", PADLSHOULDER = "xbox1-trigger-lb",
        PADRSHOULDER = "xbox1-trigger-rb", PADDUP = "xbox1-dpadup", PADDDOWN = "xbox1-dpaddown",
        PADDLEFT = "xbox1-dpadleft", PADDRIGHT = "xbox1-dpadright", PAD1 = "xbox1-buttona", PAD2 = "xbox1-buttonb",
        PAD3 = "xbox1-buttonx", PAD4 = "xbox1-buttony", PADLSTICK = "xbox1-stick-l3", PADRSTICK = "xbox1-stick-r3",
        PADFORWARD = "xbox1-menu", PADBACK = "xbox1-view",
    },
    Shapes = {
        PADLTRIGGER = "ps-triggerl2", PADRTRIGGER = "ps-triggerr2", PADLSHOULDER = "ps-triggerl1",
        PADRSHOULDER = "ps-triggerr1", PADDUP = "ps-dpadup", PADDDOWN = "ps-dpaddown", PADDLEFT = "ps-dpadleft",
        PADDRIGHT = "ps-dpadright", PAD1 = "ps-buttoncrox", PAD2 = "ps-buttoncircle", PAD3 = "ps-buttonsquare",
        PAD4 = "ps-buttontriangle", PADLSTICK = "ps-stickl3", PADRSTICK = "ps-stickr3", PADFORWARD = "ps-menu",
        PADBACK = "ps-touchpad",
    },
    Reverse = {
        PADLTRIGGER = "switch-128x-zl", PADRTRIGGER = "switch-128x-zr", PADLSHOULDER = "switch-128x-shoulder-l",
        PADRSHOULDER = "switch-128x-shoulder-r", PADDUP = "switch-128x-dpad-up", PADDDOWN = "switch-128x-dpad-down",
        PADDLEFT = "switch-128x-dpad-left", PADDRIGHT = "switch-128x-dpad-right", PAD1 = "switch-128x-face-b",
        PAD2 = "switch-128x-face-a", PAD3 = "switch-128x-face-y", PAD4 = "switch-128x-face-x",
        PADLSTICK = "switch-128x-stick-l3", PADRSTICK = "switch-128x-stick-r3", PADFORWARD = "switch-128x-plus",
        PADBACK = "switch-128x-minus",
    },
}
local GLYPH = 16
local INK = { PAD1 = "120:220:90", PAD2 = "255:96:84", PAD3 = "92:170:255", PAD4 = "255:208:70" }

local function Glyph(key, size)
    local g = _G.C_GamePad
    local state = g and g.GetDeviceMappedState and g.GetDeviceMappedState(g.GetActiveDeviceID())
    local name = (ART[state and state.labelStyle] or ART.Letters)[key]
    name = name and "gamepad-" .. name .. "-normal"
    local found = name and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
    if not found then return end
    size = size or GLYPH
    local ink = name:find("xbox1", 1, true) and INK[key]
    return ink and ("|A:%s:%d:%d:0:0:%s|a"):format(name, size, size, ink) or ("|A:%s:%d:%d|a"):format(name, size, size)
end
Pad.Art = Glyph

local device
Pad.InUse = function() return device ~= "keys" and Pad.Connected() end

Pad.BoardKey = function(binding)
    for _, key in ipairs({ GetBindingKey(binding) }) do
        if key ~= "" and not key:find("^PAD") and not key:find("%-PAD") then return key end
    end
end

Pad.Key = function(binding)
    if not Pad.InUse() then return end
    if not _G.ConsolePort then
        for _, key in ipairs({ GetBindingKey(binding) }) do
            local mod, pad = key:match("^(.-)(PAD.+)$")
            if pad and (mod == "" or mod:find("%-$")) then return Pad.Icon(pad, mod) end
        end
        return
    end
    local slug = Try("GetFormattedBindingOwner", binding)
    return type(slug) == "string" and slug ~= "" and slug or nil
end

Pad.Icon = function(key, mod, size)
    if not Pad.InUse() then return end
    if not _G.ConsolePort then
        local out = Glyph(key, size)
        for _, m in ipairs({ "Ctrl", "Shift" }) do
            if out and mod and mod:find(m:upper() .. "-", 1, true) then
                local held = Pad.Modifier(m)
                local art = held and Glyph(held, size)
                out = art and art .. out or nil
            end
        end
        return out
    end
    local slug = Try("GetFormattedButtonCombination", key, mod or "")
    return type(slug) == "string" and slug ~= "" and slug or nil
end

Pad.Binding = function(chord)
    local b = GetBindingAction(chord)
    local ctx = _G.Enum and Enum.BindingContext and Enum.BindingContext.GamepadModeInGameCore
    if (not b or b == "") and ns.IsForever and ctx and _G.ConsolePort then b = GetBindingAction(chord, false, ctx) end
    return b or ""
end

Pad.NativeKey = function(binding)
    local ctx = _G.Enum and Enum.BindingContext and Enum.BindingContext.GamepadModeInGameCore
    if not ctx then return end
    for _, key in ipairs({ GetBindingKey(binding, ctx) }) do
        if type(key) == "string" and key:find("^PAD") then return key end
    end
end

Pad.Modifier = function(mod)
    local v = GetCVar and GetCVar("GamePadEmulate" .. mod)
    return type(v) == "string" and v:match("^PAD") and v or nil
end

local HOLD = { Shift = "PADLTRIGGER", Ctrl = "PADLSHOULDER", Alt = "none" }
local function TellConsolePort()
    local db = Try("GetData")
    local pad = type(db) == "table" and db.Gamepad
    if not (pad and pad.IsMapped and pad.ReindexModifiers) then return end
    pcall(pad.ReindexModifiers, pad)
    if db.Layers and db.Layers.SetModifiers then pcall(db.Layers.SetModifiers, db.Layers) end
    pcall(db.TriggerEvent, db, "OnModifierChanged")
end

Pad.HoldKeys = function(on)
    local g, set = ns.db.global, C_CVar and C_CVar.SetCVar or SetCVar
    local now, todo = {}, {}
    for mod in pairs(HOLD) do now[mod] = GetCVar("GamePadEmulate" .. mod) end
    if on then
        local saved = g.padModifiers or {}
        for mod, key in pairs(HOLD) do
            if now[mod] ~= nil and now[mod] ~= key then
                saved[mod] = saved[mod] or now[mod]
                todo[mod] = key
            end
        end
        g.padModifiers = next(saved) and saved or nil
    elseif g.padModifiers then
        for mod, old in pairs(g.padModifiers) do
            if now[mod] == HOLD[mod] then todo[mod] = old end
        end
        g.padModifiers = nil
    end
    for mod, key in pairs(todo) do pcall(set, "GamePadEmulate" .. mod, key) end
    if next(todo) then TellConsolePort() end
end
Pad.EachHold = function(fn)
    for mod, key in pairs(HOLD) do
        if key ~= "none" then fn(key, mod:upper() .. "-") end
    end
end

local function Layers()
    local l = _G.ConsolePortLayers
    return type(l) == "table" and type(l.Claim) == "function" and type(l.ReleaseAll) == "function" and l or nil
end

Pad.Apply = function(owner, map)
    local keys, sig = {}, {}
    for key in pairs(map) do keys[#keys + 1] = key end
    table.sort(keys)
    for i, key in ipairs(keys) do
        local e = map[key]
        sig[i] = key .. "=" .. (e.click or e.action) .. ":" .. (e.button or "")
    end
    sig = table.concat(sig, ";")
    if owner.padSignature == sig then return end
    owner.padSignature = sig
    local layers, name = Layers(), owner:GetName()
    ClearOverrideBindings(owner)
    if layers then pcall(layers.ReleaseAll, layers, name) end
    for _, key in ipairs(keys) do
        local e = map[key]
        local ok, done = false, nil
        if layers then
            ok, done = pcall(layers.Claim, layers, name, "OVERRIDE", key, e.click and "click" or "binding",
                e.click or e.action, e.click and e.button or nil)
        end
        if not (ok and done) then
            if e.click then SetOverrideBindingClick(owner, false, key, e.click, e.button)
            else SetOverrideBinding(owner, false, key, e.action) end
        end
    end
end

local FACE = { "PAD1", "PAD2", "PAD3", "PAD4" }
local SHOULDERS = { "PADLSHOULDER", "PADLTRIGGER", "PADRSHOULDER", "PADRTRIGGER" }
local function Casts(v)
    return type(v) == "string" and (v:match("^ACTIONBUTTON") or v:match("^MULTIACTIONBAR")) and true or false
end
local function Acts(set) return type(set) == "table" and Casts(set[""]) or false end
Pad.Preset = function()
    for _, key in ipairs(FACE) do if Pad.Binding(key) ~= "" then return end end
    local db = Try("GetData")
    local ok, gen = pcall(function() return db.Gamepad.Active.Generator end)
    if not ok or type(gen) ~= "table" or type(gen.Face) ~= "table" then return end
    local shift, ctrl = Pad.Modifier("Shift"), Pad.Modifier("Ctrl")
    local top = shift == "PADLSHOULDER" and ctrl == "PADLTRIGGER" and gen.LeftHand
        or shift == "PADLTRIGGER" and ctrl == "PADRTRIGGER" and gen.Triggers or nil
    if not top then
        top = {}
        for _, key in ipairs(SHOULDERS) do
            if key ~= shift and key ~= ctrl then
                local a, b = gen.LeftHand and gen.LeftHand[key], gen.Triggers and gen.Triggers[key]
                top[key] = Acts(a) and a or Acts(b) and b or a or b
            end
        end
    end
    local out = {}
    for _, part in ipairs({ gen.Face, top or {} }) do
        for key, set in pairs(part) do
            for mod, binding in pairs(set) do
                local click = binding:match("^CLICK ([^:]+)")
                if binding ~= "" and (not click or _G[click]) then out[mod .. key] = binding end
            end
        end
    end
    return out
end

local DIRECT = {
    PAD3 = "ACTIONBUTTON1", PAD4 = "ACTIONBUTTON2", PAD2 = "ACTIONBUTTON3", PADRSHOULDER = "ACTIONBUTTON4",
    PADRTRIGGER = "ACTIONBUTTON5", ["SHIFT-PAD3"] = "ACTIONBUTTON6", ["SHIFT-PAD4"] = "ACTIONBUTTON7",
    ["SHIFT-PAD2"] = "ACTIONBUTTON8", PAD1 = "JUMP", ["SHIFT-PAD1"] = "TARGETNEARESTENEMY",
    ["CTRL-PAD1"] = "INTERACTTARGET",
}
Pad.Direct = function()
    local out = {}
    for chord, action in pairs(DIRECT) do
        local own = Pad.Binding(chord)
        if Casts(action) or own == "" or Casts(own) then out[chord] = action end
    end
    return out
end

local hooks = {}
Pad.OnChange = function(fn) hooks[#hooks + 1] = fn end
Pad.Popup = function(...) return StaticPopup_Show(...) end
Pad.Menu = function(...) return MenuUtil.CreateContextMenu(...) end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED", "GAME_PAD_ACTIVE_CHANGED", "PLAYER_ENTERING_WORLD",
    "INPUT_DEVICE_INTERFACE_TRANSITION" }) do
    pcall(ev.RegisterEvent, ev, e)
end
local queued
ev:SetScript("OnEvent", function()
    if queued then return end
    queued = true
    C_Timer.After(0.5, function()
        queued = nil
        for _, fn in ipairs(hooks) do pcall(fn) end
    end)
end)

local STICK_MOVED = 0.35
local MOVE_KEYS = { "MOVEFORWARD", "MOVEBACKWARD", "TURNLEFT", "TURNRIGHT", "STRAFELEFT", "STRAFERIGHT", "JUMP" }

Pad.AnyDown = function()
    local g = _G.C_GamePad
    local state = g and g.GetDeviceMappedState and g.GetDeviceMappedState(g.GetActiveDeviceID())
    for _, down in ipairs(state and state.buttons or {}) do
        if down then return true end
    end
    return false
end

local function PadTouched()
    local g = _G.C_GamePad
    local state = g.GetDeviceMappedState and g.GetDeviceMappedState(g.GetActiveDeviceID())
    if not state then return false end
    for _, down in ipairs(state.buttons or {}) do
        if down then return true end
    end
    for _, stick in ipairs(state.sticks or {}) do
        if (stick.len or 0) > STICK_MOVED then return true end
    end
    return false
end

local boardKeys
local function BoardKeys(bindings)
    local list, seen = {}, {}
    for _, group in ipairs({ MOVE_KEYS, bindings }) do
        for _, binding in ipairs(group) do
            local key = Pad.BoardKey(binding) or (#binding == 1 and binding)
            key = key and (key:match("([^%-]+)$") or key)
            if key and not key:find("^MOUSEWHEEL") and not seen[key] then
                seen[key] = true
                list[#list + 1] = key
            end
        end
    end
    return list
end

local function BoardTouched(bindings)
    if IsMouseButtonDown and IsMouseButtonDown() then return true end
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return false end
    if IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown() then return true end
    if not IsKeyDown then return false end
    boardKeys = boardKeys or BoardKeys(bindings)
    for _, key in ipairs(boardKeys) do
        if IsKeyDown(key) then return true end
    end
    return false
end

Pad.Theirs = function() return Pad.Native() and Pad.InUse() end

local watched, told = {}, {}
Pad.WatchDevice = function(bindings, changed)
    if not _G.C_GamePad then return end
    for _, binding in ipairs(bindings) do watched[#watched + 1] = binding end
    told[#told + 1] = changed
    boardKeys = nil
    if told[2] then return end
    local wait, quiet = 0, 0
    local watch = CreateFrame("Frame", "GonkastUIDeviceWatch", UIParent)
    watch:RegisterEvent("UPDATE_BINDINGS")
    watch:RegisterEvent("PLAYER_ENTERING_WORLD")
    watch:SetScript("OnEvent", function() boardKeys = nil end)
    watch:SetScript("OnUpdate", function(_, el)
        wait, quiet = wait + el, quiet + el
        if wait < 0.05 then return end
        wait = 0
        if not Pad.Connected() then return end
        local now
        if PadTouched() then
            now, quiet = "pad", 0
        elseif quiet > 0.15 and BoardTouched(watched) then
            now = "keys"
        end
        if now and now ~= device then
            device = now
            for _, fn in ipairs(told) do pcall(fn) end
        end
    end)
end
