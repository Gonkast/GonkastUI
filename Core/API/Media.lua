local Addon, ns = ...

local API = ns.API or {}
ns.API = API

local MEDIA_ROOT = "Interface\\AddOns\\" .. Addon .. "\\Media\\"

API.GetMedia = function(name)
    if name:find("%.%a+$") then
        return MEDIA_ROOT .. name
    end
    return MEDIA_ROOT .. name .. ".tga"
end

local function Micro(file) return API.GetMedia("Icons\\MicroMenu\\" .. file) end

ns.Icons = {
    MicroMenu = {
        professions  = Micro("02_crossed_hammers"),
        spells       = Micro("03_target_dart"),
        achievements = Micro("04_shield"),
        questLog     = Micro("05_exclamation"),
        housing      = Micro("06_home"),
        guild        = Micro("07_bookmark"),
        groupFinder  = Micro("08_eye"),
        collections  = Micro("09_horseshoe"),
        journal      = Micro("10_skull_banner"),
        store        = Micro("11_w_emblem"),
        storePadded  = Micro("11_w_emblem_padded"),
        mainMenu     = Micro("12_question_mark"),
    },
    AddonIcon = API.GetMedia("addon_icon"),
}
