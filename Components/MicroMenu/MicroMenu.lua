local _, ns = ...

local M = ns:NewModule("MicroMenu")
M.label = "Micro menu"
M.standDowns = { "MyCustomFrames" }
M.defaults = { profile = { scale = 1 } }

local C = ns.Canvas

local TINT = {
    walnut = { 0.95, 0.74, 0.48 },
    iron = { 0.74, 0.80, 0.90 },
    dwarf = { 0.88, 0.83, 0.75 },
    rexxar = { 0.97, 0.88, 0.69 },
    hunter = { 0.70, 0.84, 0.52 },
    winter = { 0.72, 0.90, 0.97 },
    astrolabe = { 0.93, 0.79, 0.64 },
}

M.Tint = function() return TINT[C.Skin()] or TINT.walnut end

local SLOTS = {
    { "micro-character",    { "CharacterMicroButton" } },
    { "micro-professions",  { "ProfessionMicroButton", "ProfessionsMicroButton" } },
    { "micro-spellbook",    { "SpellbookMicroButton", "PlayerSpellsMicroButton" } },
    { "micro-talents",      { "TalentMicroButton" } },
    { "micro-legacy",       { "LegacyMicroButton" } },
    { "micro-questlog",     { "QuestLogMicroButton" } },
    { "micro-guild",        { "GuildMicroButton" } },
    { "micro-groupfinder",  { "LFDMicroButton" } },
    { "micro-collections",  { "CollectionsMicroButton" } },
    { "micro-shop",         { "StoreMicroButton" } },
    { "micro-menu",         { "MainMenuMicroButton" } },
    { "micro-achievements", { "AchievementMicroButton" }, "icon/character" },
    { "micro-housing",      { "HousingMicroButton" }, "icon/housing" },
    { "micro-journal",      { "EJMicroButton" }, "icon/journal" },
}

local ROW = { x = 1590, right = 1884, y = 1034, size = 24, step = 27 }
local Quarantine = ns.Blizzard.Quarantine

local function AllMicroButtons()
    local seen, list = {}, {}
    local function add(b)
        if type(b) == "table" and b.GetObjectType and not seen[b] then
            seen[b] = true
            list[#list + 1] = b
        end
    end
    if type(MICRO_BUTTONS) == "table" then
        for _, n in ipairs(MICRO_BUTTONS) do add(_G[n]) end
    end
    local menu = _G.MicroMenu
    if menu and menu.GetChildren then
        for _, c in ipairs({ menu:GetChildren() }) do
            if c.GetObjectType and c:GetObjectType() == "Button" then add(c) end
        end
    end
    for _, s in ipairs(SLOTS) do
        for _, n in ipairs(s[2]) do add(_G[n]) end
    end
    add(_G.CharacterMicroButton)
    return list
end

local function HideBlizzard()
    Quarantine(_G.MicroMenuContainer)
    Quarantine(_G.MicroMenu)
    for _, b in ipairs(AllMicroButtons()) do Quarantine(b) end
end

local function MenuMarks()
    for _, s in ipairs(SLOTS) do
        for _, n in ipairs(s[2]) do
            local b = _G[n]
            if b and b.layoutIndex then return true end
        end
    end
    return false
end

local function Pick(names, marks)
    local added, shown
    for _, n in ipairs(names) do
        local b = _G[n]
        if b then
            if b.layoutIndex and b:IsShown() then
                local ok, en = pcall(b.IsEnabled, b)
                if not ok or en then return b end
                added = added or b
            elseif not marks and b:IsShown() then
                shown = shown or b
            end
        end
    end
    return added or shown
end

local function OnEnter(self)
    local b = self.target
    if not b then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(b.tooltipText or b.newbieText or self.slot, 1, 1, 1)
    if b.newbieText and b.tooltipText then GameTooltip:AddLine(b.newbieText, 1, 0.82, 0, true) end
    local ok, en = pcall(b.IsEnabled, b)
    if ok and not en and b.disabledTooltip then GameTooltip:AddLine(b.disabledTooltip, 1, 0.3, 0.3, true) end
    GameTooltip:Show()
end

local function MakeButton(holder, slot, tex, size)
    local e = C.Get(slot) or (tex and size and { tex = tex, w = size.w, h = size.h })
    if not (e and e.tex) then return end
    local b = CreateFrame("Button", "GonkastUIMicro" .. slot:gsub("micro%-", ""):gsub("^%l", string.upper),
        holder, "SecureActionButtonTemplate")
    b:SetSize(e.w, e.h)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "click")
    b.slot = slot
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints(b)
    local key = e.tex:gsub("^icon/", "micro/")
    local tint = M.Tint()
    C.ApplyTexture(b.icon, key)
    b.icon:SetVertexColor(tint[1], tint[2], tint[3])
    b.icon.shadow = C.Shadow(b, b.icon, key)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(b)
    C.ApplyTexture(hl, key)
    hl:SetBlendMode("ADD")
    hl:SetVertexColor(1, 1, 1, 0.3)
    b:SetScript("OnEnter", OnEnter)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

local function UpdateLook(self)
    for _, b in ipairs(self.buttons) do
        local t = b.target
        local ok, en = true, true
        if t then ok, en = pcall(t.IsEnabled, t) end
        local on = not ok or en
        b.icon:SetDesaturated(not on)
        b.icon:SetAlpha(on and 1 or 0.5)
    end
end

local ALERTS = { "CharacterMicroButtonAlert", "TalentMicroButtonAlert", "CollectionsMicroButtonAlert",
    "LFDMicroButtonAlert", "EJMicroButtonAlert", "StoreMicroButtonAlert", "GuildMicroButtonAlert",
    "PlayerSpellsMicroButtonAlert", "ProfessionsMicroButtonAlert", "HousingMicroButtonAlert" }

local function Retarget(self, frame)
    if not (frame and frame.GetPoint and self.byBlizz) then return end
    local ok, p, rel, rp, x, y = pcall(frame.GetPoint, frame, 1)
    local ours = ok and rel and self.byBlizz[rel]
    if not (ours and ours:IsShown()) then return end
    frame:ClearAllPoints()
    frame:SetPoint(p, ours, rp, x, y)
    if frame.AnchorAndRotate and not frame.__gonkRetarget then
        frame.__gonkRetarget = true
        hooksecurefunc(frame, "AnchorAndRotate", function(f) Retarget(self, f) end)
    end
end

local function RetargetAll(self)
    local HT = _G.HelpTip
    if HT and HT.framePool and HT.framePool.EnumerateActive then
        for frame in HT.framePool:EnumerateActive() do Retarget(self, frame) end
    end
    for _, name in ipairs(ALERTS) do
        local f = _G[name]
        if f and f:IsShown() then Retarget(self, f) end
    end
end

local function HookAlerts(self)
    local function now() RetargetAll(self) end
    local function soon() RetargetAll(self); C_Timer.After(0, now) end
    local HT = _G.HelpTip
    if type(HT) == "table" and type(HT.Show) == "function" then hooksecurefunc(HT, "Show", soon) end
    if type(MainMenuMicroButton_ShowAlert) == "function" then hooksecurefunc("MainMenuMicroButton_ShowAlert", soon) end
    for _, name in ipairs(ALERTS) do
        local f = _G[name]
        if f and f.HookScript then f:HookScript("OnShow", function(a) Retarget(self, a) end) end
    end
    soon()
end

M.SpreadRow = function(self, marks)
    local n = 0
    for i, s in ipairs(SLOTS) do if self.buttons[i] and Pick(s[2], marks) then n = n + 1 end end
    local step = n > 1 and math.min(ROW.step, (ROW.right - ROW.size - ROW.x) / (n - 1)) or ROW.step
    for i, e in ipairs(self.positions) do
        e.w, e.h = math.min(ROW.size, step + 1), math.min(ROW.size, step + 1)
        e.x, e.y = ROW.x + (i - 1) * step, ROW.y + (ROW.size - e.h) / 2
    end
end

local function Assign(self)
    if InCombatLockdown() then self.pending = true return end
    self.pending = false
    HideBlizzard()
    self.byBlizz = {}
    local n, marks = 0, MenuMarks()
    if C.Like() then self:SpreadRow(marks) end
    for i, s in ipairs(SLOTS) do
        local b = self.buttons[i]
        local target = b and Pick(s[2], marks)
        if target and not self.positions[n + 1] then target = nil end
        if b then
            b.target = target
            b:SetAttribute("clickbutton", target)
            if target then
                self.byBlizz[target] = b
                n = n + 1
                local e = self.positions[n]
                local k = tonumber(self.db.profile.scale) or 1
                local px, py = self.holder.canvasX or 0, self.holder.canvasY or 0
                b:ClearAllPoints()
                b:SetSize(e.w * k, e.h * k)
                b:SetPoint("CENTER", self.holder, "TOPLEFT", e.x - px + e.w / 2, -(e.y - py + e.h / 2))
                b:Show()
            else
                b:Hide()
            end
        end
    end
    UpdateLook(self)
    RetargetAll(self)
end

M.Report = function(self)
    local used = {}
    for i, s in ipairs(SLOTS) do
        local b = self.buttons and self.buttons[i]
        if b and b.target then used[b.target] = s[1] end
    end
    local saved = {}
    local function out(line)
        print(line)
        saved[#saved + 1] = (line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end
    ns:Print("Blizzard micro buttons in this client (* = in its menu):")
    for _, b in ipairs(AllMicroButtons()) do
        local ok, en = pcall(b.IsEnabled, b)
        local tip = b.tooltipText or b.newbieText or ""
        out(("  %s%s  %s%s%s  -> %s"):format(b.layoutIndex and "*" or " ", b:GetName() or "?",
            tip ~= "" and ("\"" .. tip .. "\" ") or "", (ok and not en) and "(off)" or "",
            b:IsShown() and "" or " (hidden)", used[b] or "|cffff6060not in the arc|r"))
    end
    for _, s in ipairs(SLOTS) do
        local hit = false
        for _, b in pairs(self.buttons or {}) do if b.slot == s[1] and b.target then hit = true end end
        if not hit then out("  |cff9d9d9d" .. s[1] .. ": no button in this client|r") end
    end
    if ns.db and ns.db.global then
        ns.db.global.microReport = saved
        ns:Print("Saved. Do /reload so it is written to disk.")
    end
end

M.OnEnable = function(self)
    local like = C.Like()
    local g = C.Group(like and "MenuRowGroup" or "MicroMenuGroup", "BOTTOMRIGHT")
    local holder = CreateFrame("Frame", nil, g)
    holder:SetAllPoints(g)
    holder:SetFrameStrata("MEDIUM")
    holder.canvasX, holder.canvasY = 0, 0
    self.holder = holder

    self.buttons, self.positions = {}, {}
    local size
    for i, s in ipairs(SLOTS) do
        self.positions[i] = C.Get(s[1])
        size = size or self.positions[i]
        self.buttons[i] = MakeButton(holder, s[1], s[3], size)
    end
    for i = #self.positions, 1, -1 do
        if not self.positions[i] then table.remove(self.positions, i) end
    end
    if like then
        wipe(self.positions)
        for i = 1, #SLOTS do
            self.positions[i] = { x = ROW.x + (i - 1) * ROW.step, y = ROW.y, w = ROW.size, h = ROW.size }
        end
    end
    Assign(self)
    HookAlerts(self)

    local function later()
        if self.scheduled then return end
        self.scheduled = true
        C_Timer.After(0, function()
            self.scheduled = false
            Assign(self)
        end)
    end
    local menu = _G.MicroMenu
    if menu and menu.RefreshButtons then hooksecurefunc(menu, "RefreshButtons", later) end
    if type(UpdateMicroButtons) == "function" then
        hooksecurefunc("UpdateMicroButtons", function()
            if InCombatLockdown() then UpdateLook(self) else later() end
        end)
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_LEVEL_UP" }) do
        ev:RegisterEvent(e)
    end
    ev:SetScript("OnEvent", function(_, event)
        if event ~= "PLAYER_REGEN_ENABLED" or self.pending then later() end
    end)
end
