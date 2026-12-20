local _, ns = ...

local API = ns.API or {}
ns.API = API

local type = type
local pcall = pcall

local function IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) or false
end

API.IsSecret = IsSecret

API.CanAccess = function(value)
    return not IsSecret(value)
end

API.IsSafeNumber = function(value)
    return type(value) == "number" and not IsSecret(value)
end

API.IsSafeString = function(value)
    return type(value) == "string" and not IsSecret(value)
end

API.IsSafeBool = function(value)
    return type(value) == "boolean" and not IsSecret(value)
end

API.SafeNumber = function(value, cache, key, fallback)
    if type(value) == "number" and not IsSecret(value) then
        if cache and key then cache[key] = value end
        return value
    end
    if cache and key and cache[key] ~= nil then return cache[key] end
    return fallback
end

API.SafeString = function(value, fallback)
    if type(value) == "string" and not IsSecret(value) then return value end
    return fallback
end

API.SafeCall = function(func, ...)
    if type(func) ~= "function" then return end
    local ok, result = pcall(func, ...)
    if ok then return result end
end
