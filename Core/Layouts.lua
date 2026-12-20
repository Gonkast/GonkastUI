local _, ns = ...

local configs = {}

ns.RegisterConfig = function(name, config)
    if type(name) ~= "string" or type(config) ~= "table" then return end
    if configs[name] then return end
    configs[name] = config
end

local skins = {}
ns.RegisterSkin = function(skin, name, config)
    skins[skin] = skins[skin] or {}
    skins[skin][name] = config
end

ns.GetConfig = function(name, skin)
    local s = ns.Canvas and skins[skin or ns.Canvas.Skin()]
    return s and s[name] or configs[name]
end
