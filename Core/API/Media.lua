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

local function Icon(folder, file) return API.GetMedia("Icons\\" .. folder .. "\\" .. file) end
local function NoExt(name) return MEDIA_ROOT .. name end

ns.Icons = {
    Badges = {
        alliance = Icon("Badges", "icon_badges_alliance"),
        horde    = Icon("Badges", "icon_badges_horde"),
        alliancePvP = Icon("Badges", "icon_badges_alliance_pvp"),
        hordePvP    = Icon("Badges", "icon_badges_horde_pvp"),
    },
    Bags = {
        fav  = Icon("Bags", "bag_fav"),
        star = Icon("Bags", "bag_star"),
        up   = Icon("Bags", "bag_up"),
    },
    Emblems = {
        boss   = Icon("Emblems", "boss"),
        combat = Icon("Emblems", "combat"),
        elite  = Icon("Emblems", "elite"),
        rare   = Icon("Emblems", "rare"),
    },
    MicroMenu = {
        professions  = Icon("MicroMenu", "02_crossed_hammers"),
        spells       = Icon("MicroMenu", "03_target_dart"),
        achievements = Icon("MicroMenu", "04_shield"),
        questLog     = Icon("MicroMenu", "05_exclamation"),
        housing      = Icon("MicroMenu", "06_home"),
        guild        = Icon("MicroMenu", "07_bookmark"),
        groupFinder  = Icon("MicroMenu", "08_eye"),
        collections  = Icon("MicroMenu", "09_horseshoe"),
        journal      = Icon("MicroMenu", "10_skull_banner"),
        store        = Icon("MicroMenu", "11_w_emblem"),
        mainMenu     = Icon("MicroMenu", "12_question_mark"),
    },
    RaidTargets = NoExt("Icons\\Marks\\RaidTargets"),
    Roles = {
        tank      = Icon("Roles", "role_tank"),
        healer    = Icon("Roles", "role_healer"),
        dps       = Icon("Roles", "role_dps"),
        leader    = Icon("Roles", "role_leader"),
        assistant = Icon("Roles", "role_assistant"),
    },
    Status = {
        ready    = NoExt("Icons\\Status\\ReadyCheck-Ready"),
        notready = NoExt("Icons\\Status\\ReadyCheck-NotReady"),
        waiting  = NoExt("Icons\\Status\\ReadyCheck-Waiting"),
        resting  = NoExt("Icons\\Status\\resting"),
        rez      = NoExt("Icons\\Status\\rez"),
        summon   = NoExt("Icons\\Status\\summon"),
        summonYes = NoExt("Icons\\Status\\summon_yes"),
        summonNo = NoExt("Icons\\Status\\summon_no"),
        dead     = NoExt("Icons\\Status\\dead"),
        quest    = NoExt("Icons\\Status\\quest"),
        seal_norm = NoExt("Icons\\Status\\seal_norm"),
        seal_camp = NoExt("Icons\\Status\\seal_camp"),
        seal_daily = NoExt("Icons\\Status\\seal_daily"),
        seal_world = NoExt("Icons\\Status\\seal_world"),
        seal_ready = NoExt("Icons\\Status\\seal_ready"),
        controller = NoExt("Icons\\Status\\controller"),
        controllerOff = NoExt("Icons\\Status\\controller_off"),
    },
    Round = {
        role_tank = Icon("Round", "role_tank"),
        role_healer = Icon("Round", "role_healer"),
        role_dps = Icon("Round", "role_dps"),
        role_leader = Icon("Round", "role_leader"),
        role_assistant = Icon("Round", "role_assistant"),
        ready = Icon("Round", "ready"),
        notready = Icon("Round", "notready"),
        waiting = Icon("Round", "waiting"),
        resting = Icon("Round", "resting"),
        dead = Icon("Round", "dead"),
        quest = Icon("Round", "quest"),
        rez = Icon("Round", "rez"),
        summon = Icon("Round", "summon"),
        summonYes = Icon("Round", "summon_yes"),
        summonNo = Icon("Round", "summon_no"),
        seal_norm = Icon("Round", "seal_norm"),
        seal_camp = Icon("Round", "seal_camp"),
        seal_daily = Icon("Round", "seal_daily"),
        seal_world = Icon("Round", "seal_world"),
        seal_ready = Icon("Round", "seal_ready"),
        shadow = Icon("Round", "shadow"),
    },
    AddonIcon = API.GetMedia("addon_icon"),
}
