local _, ns = ...

local M = ns:NewModule("ActionCombat")
M.label = "Action Combat Mode support"
M.standDowns = {}
M.defaults = { profile = {} }

local WINDOWS = { "GonkastUIBagFrame", "GonkastUIOptionsFrame", "GonkastUIWelcomeFrame", "GonkastUIEditModePanel", "GonkastUIRadial" }

M.Active = function()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return type(loaded) == "function" and loaded("CombatMode") and M:IsEnabled() and true or false
end

local function FreeCursor()
    local db = _G.CombatModeDB
    local list = type(db) == "table" and type(db.global) == "table" and db.global.watchlist
    if type(list) ~= "table" then return end
    local has = {}
    for _, name in ipairs(list) do has[name] = true end
    for _, name in ipairs(WINDOWS) do
        if not has[name] then list[#list + 1] = name end
    end
end

M.OnEnable = function()
    if not M.Active() then return end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", FreeCursor)
    FreeCursor()
end
