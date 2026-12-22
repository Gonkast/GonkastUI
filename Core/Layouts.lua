local _, ns = ...

local skins = {}
ns.RegisterSkin = function(skin, name, config)
    skins[skin] = skins[skin] or {}
    skins[skin][name] = config
end

ns.GetConfig = function(name, skin)
    local s = ns.Canvas and skins[skin or ns.Canvas.Skin()]
    return s and s[name]
end
