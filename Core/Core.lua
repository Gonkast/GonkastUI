local Addon, ns = ...

ns = LibStub("AceAddon-3.0"):NewAddon(ns, Addon, "AceEvent-3.0", "AceConsole-3.0", "AceTimer-3.0")
ns.callbacks = LibStub("CallbackHandler-1.0"):New(ns, nil, nil, false)
ns.Hider = CreateFrame("Frame"); ns.Hider:Hide()
ns.Noop = function() end

local escWaiting = {}
ns.EscFrames = {}
local escEvents = CreateFrame("Frame")
local function EscReady(f)
    f:EnableKeyboard(true)
    f:SetPropagateKeyboardInput(true)
end
local function EscLater(f)
    escWaiting[f] = true
    escEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
end
escEvents:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    for f in pairs(escWaiting) do EscReady(f) end
    wipe(escWaiting)
end)
ns.EscClose = function(f)
    if type(f) == "string" then f = _G[f] end
    if not f or f.escClose then return end
    f.escClose = true
    ns.EscFrames[f] = true
    f:HookScript("OnKeyDown", function(self, key)
        if key ~= "ESCAPE" or not self:IsShown() then return end
        if not InCombatLockdown() then
            self:SetPropagateKeyboardInput(false)
            C_Timer.After(0, function()
                if InCombatLockdown() then EscLater(self) else self:SetPropagateKeyboardInput(true) end
            end)
        end
        self:Hide()
    end)
    if InCombatLockdown() then EscLater(f) else EscReady(f) end
end

_G[Addon] = ns

ns.SETTINGS_VERSION = 1

local type = type
local tostring = tostring
local select = select

local defaults = {
    global = {
        version = -1,
        secureSnippets = nil,
    },
    profile = {
        font = { style = "outline", face = "friz", size = 0, palette = "parchment", alpha = 1 },
        hudScale = 0.9,
        juice = true,
        shadowAlpha = 1,
        shadowSize = 4,
        innerShadow = true,
        skin = "walnut",
        layout = "classic",
        barMode = "paged",
        moves = {},
        sizes = {},
    },
}

local MIGRATIONS = {}

local Migrate = function(self)
    local sv, global = self.db.sv, self.db.global
    for version = global.version + 1, ns.SETTINGS_VERSION do
        local step = MIGRATIONS[version]
        local ok, err = true, nil
        if step then
            local copy = CopyTable(sv)
            ok, err = pcall(step, copy)
            if ok then ok, err = pcall(step, sv) end
        end
        if not ok then
            geterrorhandler()(err)
            return
        end
        global.version = version
    end
end

local GetAddOnCharacter = function()
    local guid = UnitGUID and UnitGUID("player")
    if type(guid) == "string" and guid ~= "" and not (issecretvalue and issecretvalue(guid)) then
        return guid
    end
    return UnitName("player")
end

ns.IsAddOnEnabled = function(self, name)
    if C_AddOns and C_AddOns.GetAddOnEnableState then
        local ok, state = pcall(C_AddOns.GetAddOnEnableState, name, GetAddOnCharacter())
        if ok and type(state) == "number" then return state > 0 end
    end
    local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return (type(isLoaded) == "function" and isLoaded(name)) and true or false
end

ns.GetAddOnTitle = function(self, name)
    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local title = type(getMeta) == "function" and getMeta(name, "Title")
    return title or name
end

local CheckSecureSnippets = function(self)
    local build = tostring(select(2, GetBuildInfo()))
    local cached = self.db.global.secureSnippets

    if self.IsForever and (tonumber(build) or 0) < self.FOREVER_FIRST_SNIPPET_BUILD then
        self.HasSecureSnippets = false
        return
    end
    if type(cached) == "table" and cached.build == build and type(cached.available) == "boolean" then
        self.HasSecureSnippets = cached.available
        return
    end
    if InCombatLockdown() then
        self.HasSecureSnippets = true
        return
    end
    local available = self.ProbeSecureSnippets() and true or false
    self.db.global.secureSnippets = { build = build, available = available }
    self.HasSecureSnippets = available
end

ns.OnInitialize = function(self)
    self.db = LibStub("AceDB-3.0"):New("GonkastUIDB", defaults, true)

    if self.Errors then
        local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
        self.Errors.Attach(self.db.global, type(getMeta) == "function" and getMeta(Addon, "Version") or "")
    end

    self.IsFreshInstall = (self.db.global.version == -1)
    if self.IsFreshInstall then self.db.global.welcome = true end
    if self.db.global.version < ns.SETTINGS_VERSION then
        if self.IsFreshInstall then self.db.global.version = ns.SETTINGS_VERSION else Migrate(self) end
    end

    CheckSecureSnippets(self)

    self.db.RegisterCallback(self, "OnProfileChanged", "RefreshConfig")
    self.db.RegisterCallback(self, "OnProfileCopied", "RefreshConfig")
    self.db.RegisterCallback(self, "OnProfileReset", "RefreshConfig")

    self:RegisterChatCommand("gui", "SlashCommand")
    self:RegisterChatCommand("gonkastui", "SlashCommand")

    local cf = _G.AddonCompartmentFrame
    if cf and cf.RegisterAddon then
        cf:RegisterAddon({
            text = "GonkastUI",
            icon = "Interface\\AddOns\\GonkastUI\\Media\\addon_icon.tga",
            notCheckable = true,
            func = function(_, input)
                local button = type(input) == "table" and input.buttonName or input
                if button == "RightButton" then
                    local ed = self:GetModule("EditMode", true)
                    if ed and ed.Toggle then ed:Toggle() end
                    return
                end
                local o = self:GetModule("Options", true)
                if o and o.Toggle then o:Toggle() end
            end,
            funcOnEnter = function(button)
                GameTooltip:SetOwner(button, "ANCHOR_LEFT")
                GameTooltip:SetText("GonkastUI")
                GameTooltip:AddLine("Click: options", 1, 1, 1)
                GameTooltip:AddLine("Right-click: Edit Mode", 1, 1, 1)
                GameTooltip:Show()
            end,
            funcOnLeave = function() GameTooltip:Hide() end,
        })
    end
end

local function SwitchedOff(module)
    local profile = module.db.profile
    return profile and profile.enabled == false
end

local function GiveBack(leaving, staying)
    for _, module in ipairs(ns.orderedModules or {}) do
        local running = module.db and module:IsEnabled() or false
        if module.db and module.GiveBack and running == leaving and (not staying or SwitchedOff(module)) then
            local ok, err = pcall(module.GiveBack, module, leaving)
            if not ok then geterrorhandler()(err) end
        end
    end
end

local reloading = false
local function Leaving()
    if InCombatLockdown() then return end
    GiveBack(true, reloading and ns:IsAddOnEnabled(Addon))
end

local function Late(self)
    self:UnregisterAllEvents()
    GiveBack(false)
end

ns.OnEnable = function(self)
    for _, module in ipairs(self.orderedModules or {}) do
        if module.db then module:SetEnabledState((module:ShouldRun()) and true or false) end
    end
    if C_UI and C_UI.Reload then hooksecurefunc(C_UI, "Reload", function() reloading = true end) end
    self.db.RegisterCallback(self, "OnDatabaseShutdown", Leaving)
    if InCombatLockdown() then
        local wait = CreateFrame("Frame")
        wait:RegisterEvent("PLAYER_REGEN_ENABLED")
        wait:SetScript("OnEvent", Late)
    else
        GiveBack(false)
    end
end

ns.RefreshConfig = function(self)
    self.Canvas.ApplyMoves()
    for _, module in self:IterateModules() do
        if module:IsEnabled() and module.Refresh then
            module:Refresh()
        end
    end
    self.callbacks:Fire("GonkastUI_ConfigChanged")
end

local FindModule = function(self, name)
    if type(name) ~= "string" or name == "" then return end
    name = name:lower()
    for moduleName, module in self:IterateModules() do
        if moduleName:lower() == name then return module end
    end
end

local PrintHelp = function(self)
    self:Print("Commands:")
    print("  /gui  (or /gui options) - open the options panel (layout, text, modules...)")
    print("  /gui welcome - choose the layout, the skin, the action bar and the extras in three steps")
    print("  /gui layout  |  /gui skin  |  /gui bars  - the layout, the skin and the action bar (with no name, they list the choices)")
    print("  /gui edit - Edit Mode: drag the pieces of the HUD, mouse wheel to resize | /gui edit reset")
    print("  /gui report - a text to copy when something does not work")
    print("  /gui status - state of each module")
    print("  /gui on <module>  /  /gui off <module>  - turn on/off (needs /reload)")
    print("  /gui force <module>  - ignore/respect 'stands down for another addon'")
    print("  /gui micro  - list the micro menu buttons this client has")
    print("  /gui reset  - reset the current profile settings (needs /reload)")
    print("  /gui scale <60-120>  - size of the whole HUD, in %")
    print("  /gui font  - text: /gui font <style|font|color|bigger|smaller|default|60-100>")
    print("  /gui cvars <text>  - list game CVars whose name contains <text> (default: friendly)")
    print("  /gui allies  - friendly nameplates: /gui allies name | bar (no argument toggles)")
    print("  /gui camera  - dynamic centered camera: /gui camera on | off (no argument toggles)")
    print("  /gui bags    - open/close the bags | /gui bags scale <0.6-1.4> | /gui bags reset (position)")
    print("  /gui test party | boss | raid | arena | all | loot | dialogue | off  - show made-up units to check the interface")
    print("  /gui explorer  - Explorer Mode: on | off | show (visible until /reload) | auto")
end

local PrintStatus = function(self)
    local snippets = self.HasSecureSnippets and "yes" or "NO"
    local client = self.IsForever and "Forever" or (self.IsRetailContent and "Retail" or "other")
    self:Print(string.format("client %s (toc %d), secure snippets: %s", client, self.TocVersion or 0, snippets))
    for _, module in ipairs(self.orderedModules or {}) do
        local state = module:IsEnabled() and "|cff60c43eon|r" or "|cff999999off|r"
        print(string.format("  %s: %s - %s", module:GetName(), state, module:GetStatusReason()))
    end
end

ns.FontCommand = function(self, arg)
    local C = self.Canvas
    local f = self.db.profile.font
    arg = type(arg) == "string" and arg:lower() or ""
    local changed = true
    if C.FontStyles[arg] then f.style = arg
    elseif C.Palettes[arg] then f.palette = arg
    elseif arg == "palette" or arg == "p" then
        local order, cur = C.PaletteOrder, C.FontSettings().palette
        for i, k in ipairs(order) do
            if k == cur then f.palette = order[i % #order + 1] break end
        end
    elseif C.FontFaces[arg] then f.face = arg
    elseif arg == "bigger" or arg == "+" then f.size = math.min(4, (f.size or 0) + 1)
    elseif arg == "smaller" or arg == "-" then f.size = math.max(-2, (f.size or 0) - 1)
    elseif arg == "default" then f.size = C.FontDefaults.size
    elseif arg:match("^%d+%%?$") then
        f.alpha = math.min(100, math.max(60, tonumber(arg:match("%d+")))) / 100
    elseif arg == "next" or arg == "s" then
        local order, cur = C.FontStyleOrder, C.FontSettings().style
        for i, k in ipairs(order) do
            if k == cur then f.style = order[i % #order + 1] break end
        end
    else
        changed = false
    end
    if changed then C.RestyleAll() end

    local set = C.FontSettings()
    self:Print(string.format("text: style |cfff06018%s|r, font |cfff06018%s|r, color |cfff06018%s|r, size %+d, opacity %d%%",
        set.style, set.face, set.palette, set.size, math.floor(set.alpha * 100 + 0.5)))
    if not changed then
        print("  Styles:")
        for _, k in ipairs(C.FontStyleOrder) do print("    /gui font " .. k .. "  - " .. C.FontStyles[k].name) end
        print("  Fonts:")
        for _, k in ipairs(C.FontFaceOrder) do print("    /gui font " .. k .. "  - " .. C.FontFaces[k].name) end
        print("  Colors:")
        for _, k in ipairs(C.PaletteOrder) do print("    /gui font " .. k .. "  - " .. C.Palettes[k].name) end
        print("  Size: /gui font bigger | smaller | default.  Opacity: /gui font 90 (60 to 100).")
        print("  Cycle: /gui font s (styles), /gui font p (colors)")
    end
end

ns.SlashCommand = function(self, input)
    local cmd, arg = self:GetArgs(input or "", 2)
    cmd = type(cmd) == "string" and cmd:lower() or ""
    arg = type(arg) == "string" and arg:lower() or arg
    if not (self.GetConfig("Canvas") and self.GetConfig("OptionsArt")) then
        self:Print("GonkastUI was updated while the game was open. Close the game completely and start it again.")
        return
    end

    if cmd == "" or cmd == "options" or cmd == "config" then
        local m = self:GetModule("Options", true)
        if m and m.Toggle then m:Toggle(arg and arg:lower() or nil) else PrintStatus(self) end
    elseif cmd == "welcome" then
        local m = self:GetModule("Options", true)
        if m and m.Welcome then m:Welcome()
        else self:Print("The welcome is new. Close the game completely and start it again.") end
    elseif cmd == "edit" or cmd == "move" then
        local m = self:GetModule("EditMode", true)
        if not m then self:Print("Edit Mode is new. Close the game completely and start it again.")
        elseif arg and arg:lower() == "reset" then m:ResetAll()
        else m:Toggle() end
    elseif cmd == "report" or cmd == "bug" then
        if self.Report then self.Report.Toggle()
        else self:Print("The report is new. Close the game completely and start it again.") end
    elseif cmd == "status" then
        PrintStatus(self)
    elseif cmd == "on" or cmd == "off" or cmd == "force" then
        local module = FindModule(self, arg)
        if not module then
            self:Print("Unknown module: " .. tostring(arg) .. ". Use /gui status to see the names.")
            return
        end
        local profile = module.db.profile
        if cmd == "force" then
            profile.ignoreStandDown = not profile.ignoreStandDown
            self:Print(module:GetName() .. ": ignore other addons = " .. tostring(profile.ignoreStandDown) .. ". Do /reload.")
        else
            profile.enabled = (cmd == "on")
            self:Print(module:GetName() .. (profile.enabled and " on" or " off") .. ". Do /reload.")
        end
    elseif cmd == "explorer" or cmd == "fade" then
        local m = self:GetModule("Fader", true)
        local want = arg and arg:lower() or ""
        if not (m and m:IsEnabled()) then
            self:Print("Explorer Mode is not running. Turn it on with /gui on Fader and /reload.")
        elseif want == "on" or want == "off" then
            m:SetForced(nil)
            m:SetExplorer(want == "on")
            self:Print("Explorer Mode: " .. want .. ".")
        elseif want == "show" then
            m:SetForced(true)
            self:Print("Explorer Mode: everything visible (until /gui explorer auto or /reload).")
        else
            m:SetForced(nil)
            self:Print("Explorer Mode: auto. Choose what hides and what brings it back in /gui.")
        end
    elseif cmd == "cvars" then
        local want = (arg and arg:lower()) or "friendly"
        local list = (C_Console and C_Console.GetAllCommands and C_Console.GetAllCommands())
            or (ConsoleGetAllCommands and ConsoleGetAllCommands()) or {}
        local n = 0
        for _, info in ipairs(list) do
            local name = info.command
            if type(name) == "string" and name:lower():find(want, 1, true) then
                local ok, v = pcall(GetCVar, name)
                if ok and v ~= nil then
                    print("  " .. name .. " = " .. tostring(v))
                    n = n + 1
                end
            end
        end
        self:Print(n .. " CVars contain '" .. want .. "'.")
    elseif cmd == "scale" then
        local C, n = self.Canvas, tonumber((input or ""):match("(%d+)"))
        if n then C.SetHudScale(n / 100) end
        self:Print(("HUD scale: %d%%.  Change it with /gui scale 60-120."):format(C.HudScale() * 100 + 0.5))
    elseif cmd == "skin" then
        local C = self.Canvas
        if C.SkinName(arg) then
            self.db.profile.skin = arg
            self:Print("Skin: " .. C.SkinName(arg) .. ". Type /reload to apply.")
        else
            local names = {}
            for i, s in ipairs(C.Skins) do names[i] = s[1] end
            self:Print("Skin: " .. (C.SkinName(self.db.profile.skin) or C.Skins[1][2]) .. ". Use /gui skin " .. table.concat(names, "|"))
        end
    elseif cmd == "layout" then
        local names = self.Canvas.LAYOUT_NAMES
        if names[arg] then
            self.Canvas.ChooseLayout(arg)
            self:Print("HUD layout: " .. names[arg] .. ". Type /reload to apply.")
        else
            self:Print("HUD layout: " .. names[self.Canvas.Layout()] .. ". Use /gui layout classic|split|corners|plates|modern|legacy")
        end
    elseif cmd == "bars" then
        if arg == "paged" or arg == "stacked" or arg == "dynamic" or arg == "pad" then
            self.Canvas.SetBar(arg)
            self:Print("Action bars: " .. arg .. ". Type /reload to apply.")
        else
            self:Print("Action bars: " .. self.Canvas.BarMode() .. ". Use /gui bars paged|stacked|dynamic|pad")
        end
    elseif cmd == "mouse" then
        local foci = GetMouseFoci and GetMouseFoci() or { GetMouseFocus and GetMouseFocus() }
        local f = foci and foci[1]
        if not f then self:Print("Nothing under the mouse.") return end
        local chain, n = {}, 0
        while f and n < 6 do
            chain[#chain + 1] = (f.GetName and f:GetName()) or ("<" .. (f.GetObjectType and f:GetObjectType() or "?") .. ">")
            f = f.GetParent and f:GetParent()
            n = n + 1
        end
        self:Print("Under the mouse: " .. table.concat(chain, " < "))
    elseif cmd == "castfill" then
        local m = self:GetModule("CastBar", true)
        if m and arg == "test" and m.Test then
            m:Test()
        elseif m and m.db and (arg == "on" or arg == "off") then
            m.db.profile.castStyle = arg == "on" and "health" or "bar"
            if not m:IsEnabled() then
                m.db.profile.enabled = true
                self:Print("The cast bar module was off: type /reload to turn it on.")
            end
            if m:IsEnabled() then m:SetStyle(m.db.profile.castStyle) end
            self:Print("Cast over health bars: " .. arg .. ".")
        else
            self:Print("Cast over health bars: " .. ((m and m.db and m.db.profile.castStyle == "health") and "on" or "off") .. ". Use /gui castfill on|off")
        end
    elseif cmd == "combo" then
        local m = self:GetModule("UnitFrames", true)
        if m and m.db and (arg == "gems" or arg == "classic") then
            m.db.profile.comboStyle = arg
            self:Print("Combo points: " .. arg .. ". Type /reload to apply.")
        else
            self:Print("Combo points: " .. ((m and m.db and m.db.profile.comboStyle) or "gems") .. ". Use /gui combo gems|classic")
        end
    elseif cmd == "radial" then
        local m = self:GetModule("Radial", true)
        if m and m.db then
            if arg == "arc" or arg == "crown" then m.db.profile.style = arg end
            self:Print("Radial menu: " .. m.db.profile.style .. ". Use /gui radial arc|crown")
        end
    elseif cmd == "camera" then
        local m = self:GetModule("Camera", true)
        local want = arg and arg:lower() or ""
        if not (m and m:IsEnabled() and m.SetOn) then
            self:Print("Camera module is off (DynamicCam makes it stand down).")
        else
            local on
            if want == "on" then on = true
            elseif want == "off" then on = false
            else on = not m.db.profile.on end
            m:SetOn(on)
            self:Print("Dynamic camera: " .. (on and "on (centered, dynamic pitch)" or "off (your previous camera settings restored)") .. ".")
        end
    elseif cmd == "bags" or cmd == "bag" then
        local m = self:GetModule("Bags", true)
        local sub, val = (input or ""):match("^%s*%S+%s*(%S*)%s*(%S*)")
        sub = (sub or ""):lower()
        if not (m and m:IsEnabled()) then
            self:Print("Bags: " .. (m and m:GetStatusReason() or "not loaded") .. ".")
        elseif sub == "scale" and tonumber(val) then
            m:SetScale(math.min(1.4, math.max(0.6, tonumber(val))))
            self:Print(("Bags scale: %.2f."):format(m.db.profile.scale))
        elseif sub == "reset" then
            m:ResetPosition()
        else
            m:Toggle()
        end
    elseif cmd == "allies" then
        local m = self:GetModule("NamePlates", true)
        local want = arg and arg:lower() or ""
        if not (m and m:IsEnabled() and m.SetNameOnly) then
            self:Print("Nameplates module is off.")
        else
            local on
            if want == "name" then on = true
            elseif want == "bar" then on = false
            else on = not m.db.profile.friendlyNameOnly end
            m:SetNameOnly(on)
            self:Print("Friendly nameplates: " .. (on and "name only (class color)" or "full bar") .. ".")
        end
    elseif cmd == "font" or cmd == "color" then
        self:FontCommand(arg)
    elseif cmd == "micro" then
        local m = self:GetModule("MicroMenu", true)
        if m and m.Report and m:IsEnabled() then m:Report() else self:Print("The micro menu module is off.") end
    elseif cmd == "test" then
        local m, loot = self:GetModule("TestMode", true), self:GetModule("Loot", true)
        local which = arg and arg:lower()
        if which == "loot" then
            if loot and loot:IsEnabled() then loot:Test() else self:Print("The loot module is off.") end
            return
        end
        if loot and loot.testing then loot:Test(false) end
        local talk = self:GetModule("Dialogue", true)
        if which == "dialogue" then
            if talk and talk:IsEnabled() then talk:Test() else self:Print("The dialogue module is off.") end
            return
        end
        if talk and talk.testing then talk:Test(false) end
        if m and m:IsEnabled() then m:SetScene(arg and arg:lower() or (m.scene and "off" or "party"))
        else self:Print("The test mode module is off.") end
    elseif cmd == "reset" then
        self.db:ResetProfile()
        self:Print("Profile reset. Do /reload.")
    else
        PrintHelp(self)
    end
end
