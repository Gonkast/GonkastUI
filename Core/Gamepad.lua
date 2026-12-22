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

Pad.Window = function(frame) Try("AddInterfaceCursorFrame", frame) end
Pad.IsNode = function(frame) return Try("IsCursorNode", frame) and true or false end
Pad.Move = function(frame) Try("SetCursorNodeIfActive", frame) end

Pad.Connected = function()
    local g = _G.C_GamePad
    if not (g and g.IsEnabled and g.GetActiveDeviceID) then return false end
    return g.IsEnabled() and g.GetActiveDeviceID() ~= nil
end

Pad.Key = function(binding)
    if not Pad.Connected() then return end
    local slug = Try("GetFormattedBindingOwner", binding)
    return type(slug) == "string" and slug ~= "" and slug or nil
end

Pad.Icon = function(key, mod)
    if not Pad.Connected() then return end
    local slug = Try("GetFormattedButtonCombination", key, mod or "")
    return type(slug) == "string" and slug ~= "" and slug or nil
end

Pad.Binding = function(chord)
    local b = GetBindingAction(chord)
    local ctx = _G.Enum and Enum.BindingContext and Enum.BindingContext.GamepadModeInGameCore
    if (not b or b == "") and ns.IsForever and ctx then b = GetBindingAction(chord, false, ctx) end
    return b or ""
end

Pad.Modifier = function(mod)
    local v = GetCVar and GetCVar("GamePadEmulate" .. mod)
    return type(v) == "string" and v:match("^PAD") and v or nil
end

local HOLD = { Shift = "PADLTRIGGER", Ctrl = "PADLSHOULDER", Alt = "PADRTRIGGER" }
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
    for mod, key in pairs(HOLD) do fn(key, mod:upper() .. "-") end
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
local function Acts(set)
    local v = type(set) == "table" and set[""]
    return type(v) == "string" and (v:match("^ACTIONBUTTON") or v:match("^MULTIACTIONBAR")) and true or false
end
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

local hooks = {}
Pad.OnChange = function(fn) hooks[#hooks + 1] = fn end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED", "GAME_PAD_ACTIVE_CHANGED", "PLAYER_ENTERING_WORLD" }) do
    pcall(ev.RegisterEvent, ev, e)
end
local queued
ev:SetScript("OnEvent", function()
    if queued or not CP("GetFormattedBindingOwner") then return end
    queued = true
    C_Timer.After(0.5, function()
        queued = nil
        for _, fn in ipairs(hooks) do pcall(fn) end
    end)
end)
