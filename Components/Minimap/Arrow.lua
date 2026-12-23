local _, ns = ...

local C = ns.Canvas
local M = ns:GetModule("Minimap")

local SIZE = 33
local CHECK = 0.1

local function Turns()
    if M.Hosted and M.Hosted() then
        local db = _G.OpenMapMinimapDB
        return type(db) == "table" and db.rotateMap == true
    end
    return C_CVar and C_CVar.GetCVar("rotateMinimap") == "1"
end

M.SetupArrow = function(self)
    local file = C.CoinFile("arrow")
    local e = self.mapBox
    if self.arrow or not file or not GetPlayerFacing then return end
    local f = CreateFrame("Frame", nil, self.group)
    f:SetFrameStrata("LOW")
    f:SetFrameLevel(self.group:GetFrameLevel() + 6)
    C.Place(f, nil, self.group, { x = e.x + (e.w - SIZE) / 2, y = e.y + (e.h - SIZE) / 2, w = SIZE, h = SIZE })
    local t = f:CreateTexture(nil, "OVERLAY")
    t:SetTexture(file)
    t:SetAllPoints(f)
    t:Hide()
    self.arrow = t
    local last, wait, turns, away = nil, 0, false, false
    f:SetScript("OnUpdate", function(_, el)
        wait = wait - el
        if wait <= 0 then
            wait = CHECK
            turns = Turns()
            away = self.MapAway and self.MapAway() or false
        end
        local facing = GetPlayerFacing()
        if away or not ns.API.IsSafeNumber(facing) then
            if last then
                last = nil
                t:Hide()
            end
            return
        end
        if turns then facing = 0 end
        if facing == last then return end
        if not last then t:Show() end
        last = facing
        t:SetRotation(facing)
    end)
end
