local _, ns = ...

local C = ns.Canvas
local Kit = ns:GetModule("EditMode").Kit
local Seen = {}
ns.Seen = Seen

local FADE, TICK, GHOST, REACH = 0.2, 0.1, 0.25, 10
local OUTSIDE = { extra = "ExtraAbilityContainer", errors = "UIErrorsFrame", rolls = "GroupLootContainer" }
local share, used, touched = {}, false, {}

local function Edit()
    local m = ns:GetModule("EditMode", true)
    return m and m.active and m or nil
end

local function Testing()
    local test = Kit.Mod("TestMode")
    return test and test.scene and true or false
end

local function Near(key)
    local l, t, r, b = Kit.PieceRect(key)
    if not l then return false end
    local root, x, y = C.Root(), GetCursorPosition()
    local k = root:GetEffectiveScale()
    x, y = x / k - root:GetLeft(), root:GetTop() - y / k
    return x >= l - REACH and x <= r + REACH and y >= t - REACH and y <= b + REACH
end

local WHEN = {
    combat = function() return InCombatLockdown() or UnitAffectingCombat("player") end,
    target = function() return UnitExists("target") end,
    mouse = function(key) return not (IsMouselooking and IsMouselooking()) and Near(key) end,
}

local function Owner(key)
    return key == "target" and C.PieceParent("target") or key
end

local function Want(key, seen)
    if seen == "always" then return 1 end
    if seen == "never" then
        local edit = Edit()
        return edit and edit.picked and edit.picked[key] and not edit.clean and GHOST or 0
    end
    if Edit() or Testing() then return 1 end
    return WHEN[seen](key) and 1 or 0
end

Seen.Alpha = function(key)
    if not (used and key) then return 1 end
    key = Owner(key)
    return C.PieceOpacity(key) / 100 * (share[key] or 1)
end

Seen.Gone = function(key) return used and key and C.PieceSeen(Owner(key)) == "never" or false end

local fight = false
Seen.Fight = function(on) fight = on end

Seen.Deaf = function(key)
    if not (used and key) or Edit() then return false end
    key = Owner(key)
    local seen = C.PieceSeen(key)
    if seen == "never" then return true end
    return not fight and seen ~= "always" and seen ~= "mouse" and (share[key] or 1) <= 0.01
end

local function Paint()
    local fader = ns:GetModule("Fader", true)
    if fader and fader.alpha then fader:Reapply() elseif fader and fader.Bare then fader:Bare() end
    for key, name in pairs(OUTSIDE) do
        local f, a = _G[name], Seen.Alpha(key)
        if f and (a < 1 or touched[key]) then
            touched[key] = a < 1 or nil
            f:SetAlpha(a)
        end
    end
end

local driver = CreateFrame("Frame")
driver:Hide()

local function Step(dt, now)
    local moved = false
    for key in pairs(C.PIECES) do
        local seen = C.PieceSeen(key)
        local to, at = Want(key, seen), share[key] or 1
        if at ~= to then
            at = now and to or at < to and math.min(to, at + dt / FADE) or math.max(to, at - dt / FADE)
            share[key], moved = at ~= 1 and at or nil, true
        end
    end
    return moved
end

local wait, moving, waits = 0, false, false
driver:SetScript("OnUpdate", function(_, elapsed)
    wait = wait + elapsed
    if wait < TICK and not moving then return end
    local dt = moving and wait or 0.02
    wait = 0
    moving = Step(dt)
    if moving then Paint() elseif not waits then driver:Hide() end
end)

Seen.Refresh = function()
    if not ns.db then return end
    local was = used
    used, waits = false, false
    for key in pairs(C.PIECES) do
        local seen = C.PieceSeen(key)
        if seen ~= "always" or C.PieceOpacity(key) < 100 then used = true end
        if WHEN[seen] then waits = true end
    end
    moving = Edit() and not ns.Panel.still or false
    if not moving then Step(0, true) end
    used = used or moving and was
    driver:SetShown(waits or moving)
    if used or was then Paint() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, event)
    fight = event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_ENTERING_WORLD" and InCombatLockdown()
    if fight then
        local fader = ns:GetModule("Fader", true)
        if fader and fader.Unmute and used then fader.Unmute() end
    end
    Seen.Refresh()
end)
