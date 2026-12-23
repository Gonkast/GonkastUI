local _, ns = ...

local C = ns.Canvas
local M = ns:GetModule("Minimap")

local LOOKS = { "eye_left", "eye", "eye_right", "eye", "eye_up", "eye_right", "eye", "eye_down", "eye_left", "eye_up" }
local TURN = 0.22
local SHUT, HELD, OPEN = 0.07, 0.05, 0.12
local BLINK_EVERY = 3

local function Searching(b)
    local eye = b.Eye
    if not (eye and eye.IsStaticMode) then return true end
    local ok, still = pcall(eye.IsStaticMode, eye)
    return not (ok and still == true)
end

M.EyeArt = function(_, b, size)
    local art = {}
    for _, k in ipairs({ "eye", "eye_left", "eye_right", "eye_up", "eye_down", "eye_closed" }) do
        local t = b:CreateTexture(nil, "ARTWORK", nil, k == "eye_closed" and 3 or 1)
        t:SetTexture(ns.Icons.Hex[k])
        t:SetSize(size, size)
        t:SetPoint("CENTER", b, "CENTER", 0, 0)
        t:SetAlpha(k == "eye" and 1 or 0)
        art[k] = t
    end
    C.IconShadow(b, art.eye)
    local glow = b:CreateTexture(nil, "OVERLAY")
    glow:SetTexture(ns.Icons.Hex.eye)
    glow:SetAllPoints(art.eye)
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0)
    local now, to, turn, lid, wait, step, turns = "eye", nil, 0, nil, 1, 0, 0
    local over = false

    local function Settle()
        if not to then return end
        art[now]:SetAlpha(0)
        art[to]:SetAlpha(1)
        art[to]:SetDrawLayer("ARTWORK", 1)
        now, to = to, nil
    end
    local function Look(k)
        Settle()
        if k == now then return end
        to, turn = k, 0
        art[k]:SetDrawLayer("ARTWORK", 2)
        if not over then glow:SetTexture(ns.Icons.Hex[k]) end
    end
    local function Blink() lid = lid or 0 end

    local f = CreateFrame("Frame", nil, b)
    f:SetScript("OnUpdate", function(_, el)
        if to then
            turn = turn + el / TURN
            if turn >= 1 then Settle() else art[to]:SetAlpha(turn * turn * (3 - 2 * turn)) end
        end
        if lid then
            lid = lid + el
            if over then lid = math.min(lid, SHUT) end
            local a = lid < SHUT and lid / SHUT or lid < SHUT + HELD and 1 or 1 - (lid - SHUT - HELD) / OPEN
            if a <= 0 then lid, a = nil, 0 end
            art.eye_closed:SetAlpha(a)
        end
        wait = wait - el
        if wait > 0 then return end
        if Searching(b) then
            wait = 0.9 + math.random() * 0.9
            step, turns = step % #LOOKS + 1, turns + 1
            if turns % BLINK_EVERY == 0 then Blink() else Look(LOOKS[step]) end
        else
            wait = 1
            Look("eye")
        end
    end)
    f:SetScript("OnHide", function()
        Settle()
        lid, over = nil, false
        glow:SetAlpha(0)
        art.eye_closed:SetAlpha(0)
    end)
    b:HookScript("OnClick", Blink)
    b:HookScript("OnEnter", function()
        over = true
        glow:SetTexture(ns.Icons.Hex.eye_closed)
        glow:SetAlpha(0.25)
        if lid and lid > SHUT + HELD then lid = math.max(0, 1 - (lid - SHUT - HELD) / OPEN) * SHUT end
        Blink()
    end)
    b:HookScript("OnLeave", function()
        over = false
        glow:SetAlpha(0)
        glow:SetTexture(ns.Icons.Hex[to or now])
    end)
end

local RING, FILL_TIME, CATEGORIES = 1.6, 0.5, 7

local function Found()
    if not GetLFGQueueStats then return end
    for category = 1, NUM_LE_LFG_CATEGORYS or CATEGORIES do
        local ok, has, _, tank, healer, dps, tanks, healers, damage = pcall(GetLFGQueueStats, category)
        if ok and not (issecretvalue and issecretvalue(has)) and has then
            local need, total = 0, 0
            for _, v in ipairs({ tank or 0, healer or 0, dps or 0 }) do need = need + (ns.API.IsSafeNumber(v) and v or 0) end
            for _, v in ipairs({ tanks or 0, healers or 0, damage or 0 }) do total = total + (ns.API.IsSafeNumber(v) and v or 0) end
            if total > 1 then return math.max(0, math.min(1, (total - need) / total)) end
        end
    end
end

local function Clear(f)
    if f.__gonkClear or not (f.SetQueueTime and f.TimeText and f.Spinner) then return end
    f.__gonkClear = true
    for _, k in ipairs({ "Border", "BorderHighlight", "Background", "Spinner", "BlackOverlay" }) do
        if f[k] then f[k]:SetAlpha(0) end
    end
    f:SetDrawSwipe(false)
    f:SetDrawBling(false)
    f:SetDrawEdge(false)
    hooksecurefunc(f, "SetPercentage", function(s) s:SetDrawEdge(false) end)
end

M.EyeRing = function(_, b, size)
    local d = size * RING
    local track = b:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(ns.Icons.Hex.ring_track)
    track:SetSize(d, d)
    track:SetPoint("CENTER", b, "CENTER", 0, 0)
    track:Hide()
    local cd = CreateFrame("Cooldown", nil, b)
    cd:SetSize(d, d)
    cd:SetPoint("CENTER", b, "CENTER", 0, 0)
    cd:SetSwipeTexture(ns.Icons.Hex.ring)
    cd:SetDrawEdge(false)
    cd:SetDrawBling(false)
    cd:SetHideCountdownNumbers(true)
    cd:SetReverse(true)
    cd.noCooldownCount = true
    cd:Hide()

    local at, goal, kids = 0, nil, 0
    local function Draw()
        cd:Pause()
        cd:SetCooldown(GetTime() - 100 * math.min(at, 0.999), 100)
    end
    local function Update()
        goal = Found()
        track:SetShown(goal ~= nil)
        cd:SetShown(goal ~= nil)
        if goal then Draw() else at = 0 end
    end
    local f = CreateFrame("Frame", nil, b)
    for _, e in ipairs({ "LFG_UPDATE", "LFG_QUEUE_STATUS_UPDATE", "PLAYER_ENTERING_WORLD" }) do pcall(f.RegisterEvent, f, e) end
    f:SetScript("OnEvent", Update)
    f:SetScript("OnShow", Update)
    f:SetScript("OnUpdate", function(_, el)
        local n = b:GetNumChildren()
        if n ~= kids then
            kids = n
            for _, child in ipairs({ b:GetChildren() }) do Clear(child) end
        end
        if not goal or at == goal then return end
        local step = el / FILL_TIME
        at = at < goal and math.min(goal, at + step) or math.max(goal, at - step)
        Draw()
    end)
    Update()
    return f
end
