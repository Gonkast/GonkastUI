local Addon, ns = ...

local B = {}
ns.Blizzard = B

local hooked = {}
local queue = {}
local waiting = false

local function HookAlpha(frame)
    if hooked[frame] or not frame.SetAlpha then return end
    hooked[frame] = true
    hooksecurefunc(frame, "SetAlpha", function(self, a)
        if self.__gonkHidden and (ns.API.IsSecret(a) or a and a > 0) then self:SetAlpha(0) end
    end)
    if frame.Show then
        hooksecurefunc(frame, "Show", function(self)
            if self.__gonkHidden then self:SetAlpha(0) end
        end)
    end
end

local function UnitFrame(frame)
    if not frame then return end
    frame.__gonkHidden = true
    pcall(RegisterStateDriver, frame, "visibility", "hide")
    frame:SetAlpha(0)
    HookAlpha(frame)
end

local function CastBar(frame)
    if not frame then return end
    frame.__gonkHidden = true
    pcall(function()
        frame:UnregisterAllEvents()
        frame:Hide()
        RegisterStateDriver(frame, "visibility", "hide")
    end)
    if not hooked[frame] then
        hooked[frame] = true
        pcall(hooksecurefunc, frame, "Show", function(self) self:Hide() end)
    end
end

local COMPACT, DEPTH = { "^CompactRaid", "^CompactParty" }, 4
local followed = setmetatable({}, { __mode = "k" })

local function Follow(region)
    if region.IsIgnoringParentAlpha and region:IsIgnoringParentAlpha() then region:SetIgnoreParentAlpha(false) end
end

local function FollowAll(frame, depth)
    if frame.IsForbidden and frame:IsForbidden() then return end
    if frame.GetRegions then
        for _, region in ipairs({ frame:GetRegions() }) do Follow(region) end
    end
    if depth >= DEPTH or not frame.GetChildren then return end
    for _, child in ipairs({ frame:GetChildren() }) do
        if not (child.IsForbidden and child:IsForbidden()) then
            Follow(child)
            FollowAll(child, depth + 1)
        end
    end
end

local function Compact(frame)
    local name = frame.GetName and frame:GetName()
    if type(name) ~= "string" then return false end
    for _, start in ipairs(COMPACT) do
        if name:find(start) then return true end
    end
    return false
end

local function FollowNew(frame)
    if type(frame) ~= "table" or followed[frame] or frame.IsForbidden and frame:IsForbidden() then return end
    if not Compact(frame) then return end
    local up = frame:GetParent()
    for _ = 1, DEPTH do
        if not up then return end
        if up.__gonkHidden then
            followed[frame] = true
            pcall(FollowAll, frame, 1)
            return
        end
        up = up:GetParent()
    end
end

if _G.CompactUnitFrame_SetUpFrame then hooksecurefunc("CompactUnitFrame_SetUpFrame", FollowNew) end

local function Alpha(frame)
    if not frame then return end
    frame.__gonkHidden = true
    frame:SetAlpha(0)
    if not followed[frame] and Compact(frame) then
        followed[frame] = true
        pcall(FollowAll, frame, 0)
    end
    if frame.EnableMouse and not InCombatLockdown() then pcall(frame.EnableMouse, frame, false) end
    HookAlpha(frame)
end

local function Silent(frame)
    if not frame then return end
    frame:UnregisterAllEvents()
    Alpha(frame)
end

B.Purge = function(t, k)
    t[k] = nil
    local spare = 0
    while spare > -1000 and not issecurevariable(t, k) do
        spare = spare - 1
        if t[spare] == nil then t[spare] = nil end
    end
end

local cover

local function Uncover()
    if not cover then return end
    cover.owner = nil
    if not InCombatLockdown() then cover:Hide() end
end
B.Uncover = Uncover

local function BuildCover()
    cover = CreateFrame("Button", "GonkastUIThrough", UIParent, "SecureActionButtonTemplate")
    cover:Hide()
    cover:RegisterForClicks("LeftButtonUp")
    cover:SetAttribute("useOnKeyDown", false)
    cover:SetMouseClickEnabled(true)
    cover:SetMouseMotionEnabled(false)
    cover:SetPassThroughButtons("RightButton")
    cover:SetScript("PreClick", function(self)
        if InCombatLockdown() then return end
        local b = self.owner
        local real = b and not IsModifierKeyDown() and b.throughReal(b) or nil
        if real and not real.Click then real = nil end
        self.sent = real ~= nil
        self:SetAttribute("type1", real and "click" or nil)
        self:SetAttribute("clickbutton1", real)
    end)
    cover:SetScript("PostClick", function(self, mouse)
        local b = self.owner
        if not b then return end
        if self.sent and not (b.throughMissed and b.throughMissed(b)) then return end
        local own = b:GetScript("OnClick")
        if own then own(b, mouse) end
    end)
    cover:RegisterEvent("PLAYER_REGEN_DISABLED")
    cover:SetScript("OnEvent", Uncover)
end

B.Cover = function(b)
    if InCombatLockdown() or not (b.throughReal and b.throughReal(b)) then return end
    local left, bottom = b:GetLeft(), b:GetBottom()
    if not (left and bottom) then return end
    if not cover then BuildCover() end
    cover.owner = b
    cover:SetScale(b:GetEffectiveScale() / UIParent:GetEffectiveScale())
    cover:SetFrameStrata(b:GetFrameStrata())
    cover:SetFrameLevel(math.min(b:GetFrameLevel() + 10, 9990))
    cover:SetSize(b:GetWidth(), b:GetHeight())
    cover:ClearAllPoints()
    cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
    cover:Show()
    return "GonkastUIThrough"
end

B.Through = function(btn, real, missed)
    btn.throughReal, btn.throughMissed = real, missed
    btn:HookScript("OnEnter", B.Cover)
    local function Leave(b) if cover and cover.owner == b then Uncover() end end
    btn:HookScript("OnLeave", Leave)
    btn:HookScript("OnHide", Leave)
end

B.How = { unit = UnitFrame, cast = CastBar, alpha = Alpha, silent = Silent }

local function Run()
    waiting = false
    if InCombatLockdown() then
        waiting = true
        for _, item in ipairs(queue) do
            local frame = item[1]
            if type(frame) == "string" then frame = _G[frame] end
            if type(frame) == "table" then pcall(item[2] == "silent" and Silent or Alpha, frame) end
        end
        return
    end
    for i = #queue, 1, -1 do
        local item = table.remove(queue, i)
        local frame = item[1]
        if type(frame) == "string" then frame = _G[frame] end
        if type(frame) == "table" then
            local ok, err = pcall(B.How[item[2]], frame)
            if not ok and ns.Print then
                ns:Print("Couldn't hide " .. tostring(item[1]) .. ": " .. tostring(err))
            end
        end
    end
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:SetScript("OnEvent", function() if waiting or #queue > 0 then Run() end end)

B.Hide = function(frame, how)
    queue[#queue + 1] = { frame, how or "unit" }
    if UnitAffectingCombat("player") then Run() else C_Timer.After(0, Run) end
end

local function Auras(frame)
    local ok, list = pcall(function() return frame:GetAuraContainer() end)
    return ok and type(list) == "table" and list.Hide and list or nil
end

local function Beside(to)
    local menu = _G.Menu.GetManager():GetOpenMenu()
    if not menu then return end
    local x = to:GetCenter() * to:GetEffectiveScale()
    local right = x > UIParent:GetWidth() * UIParent:GetEffectiveScale() / 2
    menu:ClearAllPoints()
    menu:SetPoint(right and "RIGHT" or "LEFT", to, right and "LEFT" or "RIGHT", right and -8 or 8, 0)
    menu:SetClampedToScreen(true)
end

B.Lend = function(name, unit, ours)
    B.Hide(name, "unit")
    local Pad, frame = ns.Pad, _G[name]
    if not (frame and Pad and Pad.Native and _G.TargetFrame_OpenMenu) then return end
    local lent, late = false, false
    local function Apply()
        late = InCombatLockdown() and true or false
        if late then return end
        local on = Pad.Native()
        if on == lent then return end
        lent = on
        pcall(RegisterStateDriver, frame, "visibility", on and ("[@%s,exists] show; hide"):format(unit) or "hide")
        pcall(frame.EnableMouse, frame, not on)
        frame:SetAlpha(0)
        local list = on and Auras(frame)
        if list then list:Hide() end
    end
    local list = Auras(frame)
    if list then
        hooksecurefunc(list, "Show", function(self) if lent then self:Hide() end end)
    end
    hooksecurefunc("TargetFrame_OpenMenu", function(owner)
        local to = owner == frame and lent and ours()
        if to and to:IsVisible() then pcall(Beside, to) end
    end)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function() if late then Apply() end end)
    Pad.OnChange(function() C_Timer.After(0, Apply) end)
    C_Timer.After(0.1, Apply)
end

local function NoMouse(f)
    if InCombatLockdown() and f.IsProtected and f:IsProtected() then return end
    if f.EnableMouse then pcall(f.EnableMouse, f, false) end
end

B.Quarantine = function(f)
    if not f then return end
    f.__gonkAlpha = true
    f:SetAlpha(0)
    f.__gonkAlpha = nil
    NoMouse(f)
    if f.__gonkQuarantined then return end
    f.__gonkQuarantined = true
    hooksecurefunc(f, "SetAlpha", function(s)
        if s.__gonkAlpha then return end
        s.__gonkAlpha = true
        s:SetAlpha(0)
        s.__gonkAlpha = nil
    end)
    hooksecurefunc(f, "EnableMouse", function(s, on)
        if on and not s.__gonkMouse then
            s.__gonkMouse = true
            NoMouse(s)
            s.__gonkMouse = nil
        end
    end)
end

local EDGE = 12
local HIGH = { DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true, TOOLTIP = true }

local function Shift(region, dx, dy)
    local p, rel, rp, x, y = region:GetPoint(1)
    if not p then return end
    region:ClearAllPoints()
    region:SetPoint(p, rel, rp, (x or 0) + dx, (y or 0) + dy)
end

local function FitTip(tip)
    if not tip:IsShown() then return end
    if not HIGH[tip:GetFrameStrata()] then tip:SetFrameStrata("DIALOG") end
    local l, b, w, h = tip:GetRect()
    if not (l and w) then return end
    local k = UIParent:GetEffectiveScale() / tip:GetEffectiveScale()
    local sw, sh = UIParent:GetWidth() * k, UIParent:GetHeight() * k
    local dx = math.max(EDGE - l, math.min(0, sw - EDGE - l - w))
    local dy = math.max(EDGE - b, math.min(0, sh - EDGE - b - h))
    if math.abs(dx) < 0.5 and math.abs(dy) < 0.5 then return end
    Shift(tip, dx, dy)
    local arrow = tip.Arrow
    local ax, ay
    if arrow and arrow:IsShown() then ax, ay = arrow:GetCenter() end
    if not (ax and ay) then return end
    l, b = l + dx, b + dy
    if ay <= b or ay >= b + h then
        Shift(arrow, math.max(l + 24, math.min(l + w - 24, ax - dx)) - ax, 0)
    elseif ax <= l or ax >= l + w then
        Shift(arrow, 0, math.max(b + 24, math.min(b + h - 24, ay - dy)) - ay)
    end
end

local fitting
local function FitTips()
    if fitting then return end
    fitting = true
    C_Timer.After(0.05, function()
        fitting = nil
        for tip in _G.HelpTip.framePool:EnumerateActive() do
            if tip.AnchorAndRotate and not tip.__gonkFit then
                tip.__gonkFit = true
                hooksecurefunc(tip, "AnchorAndRotate", FitTips)
            end
            pcall(FitTip, tip)
        end
    end)
end

local tips = CreateFrame("Frame")
tips:RegisterEvent("PLAYER_ENTERING_WORLD")
tips:RegisterEvent("UI_SCALE_CHANGED")
tips:RegisterEvent("DISPLAY_SIZE_CHANGED")
tips:SetScript("OnEvent", function(self)
    local HT = _G.HelpTip
    if not (type(HT) == "table" and HT.Show and HT.framePool and HT.framePool.EnumerateActive) then return end
    if not self.hooked then
        self.hooked = true
        hooksecurefunc(HT, "Show", FitTips)
    end
    FitTips()
end)

local function Spoiled()
    local mode, util, bar = _G.GamepadMode, _G.GamepadSharedUtility, _G.GamepadMainActionBarFrame
    local m, b, out = mode and mode.FrameControlsManager, util and util.InputBindingManager, {}
    local function Look(t, ...)
        for _, k in ipairs({ ... }) do
            local fine, who = issecurevariable(t, k)
            if not fine then out[#out + 1] = tostring(k) .. "=" .. tostring(who) end
        end
    end
    if m then Look(m, "isUIFocused", "focusedFrame", "topSuspendedFrame", "shownFrames") end
    if b then
        Look(b, "currentCoreBindingActive", "bindingSetStack")
        for i = 1, #(b.bindingSetStack or {}) do Look(b.bindingSetStack, i) end
    end
    if bar and bar.PageUnit then Look(bar.PageUnit, "activeBar") end
    return table.concat(out, " ")
end

local blocked, MAX_BLOCKED = {}, 20
local log = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do pcall(log.RegisterEvent, log, e) end
log:RegisterEvent("PLAYER_LOGIN")
log:SetScript("OnEvent", function(_, event, addon, func)
    if event ~= "PLAYER_LOGIN" then
        local key = tostring(addon) .. ": " .. tostring(func)
        local e = blocked[key]
        if e then
            e.n = e.n + 1
        elseif #blocked < MAX_BLOCKED then
            e = { n = 1, what = key, event = event, at = date("%Y-%m-%d %H:%M:%S"), combat = InCombatLockdown() and true or false }
            local forced = type(addon) == "string" and addon:find("TaintForced", 1, true)
            if (addon == Addon or forced) and debugstack then e.stack = debugstack(3) end
            local ok, pad = pcall(Spoiled)
            e.pad = ok and pad ~= "" and pad or nil
            blocked[key] = e
            blocked[#blocked + 1] = key
        end
    end
    local g = ns.db and ns.db.global
    if not g then return end
    local read = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    blocked.version = blocked.version or read and read(Addon, "Version") or "?"
    if #blocked > 0 then g.blocked = blocked
    elseif g.blocked and g.blocked.version ~= blocked.version then g.blocked = nil end
end)
