local _, ns = ...

local M = ns:NewModule("PadAlert")
M.label = "Controller notice"
M.defaults = { profile = {} }

local C = ns.Canvas
local BOX = { x = 760, y = 690, w = 400, h = 34 }
local ICON, GAP, SIZE = 34, 8, 18
local FADE_IN, HOLD, FADE_OUT = 0.2, 2, 0.6
local TEXT = {
    [true] = { "Controller connected", { 0.94, 0.84, 0.55 }, "controller" },
    [false] = { "Controller disconnected", { 0.92, 0.47, 0.38 }, "controller_off" },
}

local function Build(self)
    local f = CreateFrame("Frame", "GonkastUIPadAlert", C.Group("PadAlertGroup", "BOTTOM", "HIGH"))
    if C.Like() then BOX.y = 577 elseif C.Layout() == "classic" then BOX.y = 640 end
    C.Place(f, nil, f:GetParent(), BOX)
    f:EnableMouse(false)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(ICON, ICON)
    f.text = f:CreateFontString(nil, "OVERLAY")
    C.StyleText(f.text, SIZE)
    f.text:SetWordWrap(false)
    f.text:SetPoint("CENTER", f, "CENTER", (ICON + GAP) / 2, 0)
    f.icon:SetPoint("RIGHT", f.text, "LEFT", -GAP, 0)
    C.IconShadow(f, f.icon)
    f:Hide()
    f:SetScript("OnUpdate", function(_, elapsed)
        f.t = f.t + elapsed
        local a = f.t < FADE_IN and f.t / FADE_IN or 1 - (f.t - FADE_IN - HOLD) / FADE_OUT
        if a <= 0 then f:Hide() return end
        f:SetAlpha(math.min(1, a))
    end)
    self.frame = f
end

M.Frame = function(self)
    if not (ns.Pad and _G.C_GamePad) then return end
    if not self.frame then Build(self) end
    return self.frame
end

M.Show = function(self, on)
    if not self.frame then Build(self) end
    local f, d = self.frame, TEXT[on and true or false]
    f.text:SetText(d[1])
    f.text:SetTextColor(d[2][1], d[2][2], d[2][3])
    f.icon:SetTexture(ns.Icons[d[3]])
    f.t = 0
    f:SetAlpha(0)
    f:Show()
end

local function Present()
    if not ns.Pad.Connected() then return false end
    local g = C_GamePad
    return not g.GetDeviceMappedState or g.GetDeviceMappedState(g.GetActiveDeviceID()) ~= nil
end

M.OnEnable = function(self)
    if not (ns.Pad and _G.C_GamePad) then return end
    local last
    ns.Pad.OnChange(function()
        local now = Present()
        if last ~= nil and now ~= last then self:Show(now) end
        last = now
    end)
end
