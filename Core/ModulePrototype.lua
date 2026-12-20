local _, ns = ...

local type = type
local ipairs = ipairs
local rawget = rawget

local Module = {}
ns.ModulePrototype = Module

Module.GetDefaults = function(self)
    if rawget(self, "defaults") == nil then self.defaults = {} end
    local defaults = self.defaults
    if type(defaults.profile) ~= "table" then defaults.profile = {} end
    if defaults.profile.enabled == nil then defaults.profile.enabled = true end
    if defaults.profile.ignoreStandDown == nil then defaults.profile.ignoreStandDown = false end
    return defaults
end

Module.GetStandDown = function(self)
    local list = self.standDowns
    if type(list) ~= "table" then return end
    for _, name in ipairs(list) do
        if ns:IsAddOnEnabled(name) then
            return name, ns:GetAddOnTitle(name)
        end
    end
end

Module.ShouldRun = function(self)
    local profile = self.db and self.db.profile
    if not profile then return false, "no database" end
    if not profile.enabled then
        return false, "off in the profile (/gui on " .. self:GetName() .. ")"
    end
    if not profile.ignoreStandDown then
        local name, title = self:GetStandDown()
        if name then
            return false, "stands down: " .. title .. " is active (/gui force " .. self:GetName() .. ")"
        end
    end
    return true, "active"
end

Module.GetStatusReason = function(self)
    local _, reason = self:ShouldRun()
    if self.label then reason = self.label .. " - " .. reason end
    if self.isSkeleton then reason = reason .. " (skeleton: does nothing yet)" end
    return reason
end

Module.OnInitialize = function(self)
    self.db = ns.db:RegisterNamespace(self:GetName(), self:GetDefaults())
    self:SetEnabledState((self:ShouldRun()) and true or false)
    if self.PostInitialize then self:PostInitialize() end
end

Module.GetConfig = function(self)
    return ns.GetConfig(self:GetName())
end

ns:SetDefaultModulePrototype(Module)
ns:SetDefaultModuleLibraries("AceEvent-3.0", "AceTimer-3.0", "AceHook-3.0")
