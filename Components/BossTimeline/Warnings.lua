local _, ns = ...

local M = ns:NewModule("BossWarnings")
M.label = "Boss warnings"
M.defaults = { profile = {} }

local C = ns.Canvas
local FRAMES = {
    { "CriticalEncounterWarnings", 68, 600, 48 },
    { "MediumEncounterWarnings", 112, 550, 36 },
    { "MinorEncounterWarnings", 150, 500, 36 },
}
local DROP = { modern = 0, legacy = 104 }
local HEX = "skin/hex_frame"

local function Raw(f, base, name) return f[base] or f[name] end

local function Seat(f)
    if not f.__gonkSeat then return end
    if InCombatLockdown() and f:IsProtected() then return end
    Raw(f, "ClearAllPointsBase", "ClearAllPoints")(f)
    Raw(f, "SetPointBase", "SetPoint")(f, "CENTER", f.__gonkSeat, "CENTER", 0, 0)
end

local function Dress(icon)
    if not (icon and icon.Icon) or icon.__gonkHex then return end
    icon.__gonkHex = true
    if icon.NormalOverlay then icon.NormalOverlay:SetAlpha(0) end
    if icon.IconMask then pcall(icon.Icon.RemoveMaskTexture, icon.Icon, icon.IconMask) end
    local mask = icon:CreateMaskTexture()
    mask:SetTexture(C.SkinTga("hexagon"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon.Icon)
    icon.Icon:AddMaskTexture(mask)
    local _, _, _, _, _, art = C.Texture(HEX)
    local r = art and art.rect or { x = 0.18, y = 0.18, w = 0.63, h = 0.64 }
    local w, h = 30 / r.w, 30 / r.h
    local frame = icon:CreateTexture(nil, "OVERLAY", nil, 0)
    C.ApplyTexture(frame, HEX)
    frame:SetSize(w, h)
    frame:SetPoint("TOPLEFT", icon, "TOPLEFT", -r.x * w, r.y * h)
    C.Shadow(icon, frame, HEX)
end

local function Take(self)
    for i, d in ipairs(FRAMES) do
        local f, seat = _G[d[1]], self.seats[i]
        if not seat then
            seat = CreateFrame("Frame", "GonkastUIBossWarning" .. i, self.group)
            C.Place(seat, nil, self.group, { x = 960 - d[3] / 2, y = d[2] + DROP[C.Like()] - d[4] / 2, w = d[3], h = d[4] })
            seat:EnableMouse(false)
            self.seats[i] = seat
        end
        if f and not f.__gonkSeat then
            f.__gonkSeat = seat
            if type(f.ApplySystemAnchor) == "function" then hooksecurefunc(f, "ApplySystemAnchor", Seat) end
            Seat(f)
            if f.View then
                Dress(f.View.LeftIcon)
                Dress(f.View.RightIcon)
            end
        end
    end
end

M.OnEnable = function(self)
    if not C.Like() or self.group then return end
    self.group = C.Group("BossWarningGroup", "TOP", "HIGH")
    self.seats = {}
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do ev:RegisterEvent(e) end
    ev:SetScript("OnEvent", function(_, event)
        Take(self)
        if event == "ADDON_LOADED" then return end
        for _, d in ipairs(FRAMES) do if _G[d[1]] then Seat(_G[d[1]]) end end
    end)
    Take(self)
end
