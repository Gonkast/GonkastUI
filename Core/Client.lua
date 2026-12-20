local Addon, ns = ...

local interface = 0
do
    local ok, _, _, _, toc = pcall(GetBuildInfo)
    if ok then interface = tonumber(toc) or 0 end
end

local mainline = WOW_PROJECT_MAINLINE ~= nil and WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
local camelot = WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
local forever = camelot or (interface >= 16000 and interface < 17000)

local private = ns.Private
private.TocVersion = interface
private.IsForever = forever and true or false
private.IsRetailContent = (mainline and not forever) and true or false
private.IsMidnightNext = (interface >= 120100) or private.IsForever
private.HasSecretValues = type(issecretvalue) == "function"

private.FOREVER_FIRST_SNIPPET_BUILD = 70009

private.ProbeSecureSnippets = function()
    local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if type(isLoaded) == "function" and not isLoaded("Blizzard_RestrictedAddOnEnvironment") then
        return true
    end
    local f = CreateFrame("Frame", nil, nil, "SecureHandlerStateTemplate")
    f:Hide()
    f:SetAttribute("_onstate-gonkprobe", [[ self:SetAttribute("gonkprobeok", newstate) ]])
    local ok = pcall(f.SetAttribute, f, "state-gonkprobe", "ok")
    return (ok and f:GetAttribute("gonkprobeok") == "ok") and true or false
end
