local _, ns = ...

local API = ns.API or {}
ns.API = API

local type = type

local function IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) or false
end

API.IsSecret = IsSecret

API.IsSafeNumber = function(value)
    return type(value) == "number" and not IsSecret(value)
end

API.IsSafeString = function(value)
    return type(value) == "string" and not IsSecret(value)
end

API.IsSafeBool = function(value)
    return type(value) == "boolean" and not IsSecret(value)
end
