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
        glow:SetTexture(ns.Icons.Hex[k])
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
        lid = nil
        art.eye_closed:SetAlpha(0)
    end)
    b:HookScript("OnClick", Blink)
    b:HookScript("OnEnter", function() glow:SetAlpha(0.25) end)
    b:HookScript("OnLeave", function() glow:SetAlpha(0) end)
end
