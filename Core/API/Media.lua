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

local DIR = "Icons\\Hex\\"
local NAMES = {
    "role_tank", "role_healer", "role_dps", "role_leader", "role_assistant",
    "combat", "ready", "notready", "waiting", "resting", "dead", "rez", "summon", "summon_yes", "summon_no",
    "quest", "seal_norm", "seal_ready", "seal_camp", "seal_daily", "seal_world", "key", "mail", "tracking", "calendar",
    "clean", "repair", "need", "greed", "pass", "transmog",
    "eye", "eye_left", "eye_right", "eye_up", "eye_down", "eye_closed", "ring", "ring_track",
    "gold", "silver", "copper", "favorites", "favorite", "upgrade", "controller", "controller_off",
    "character", "journal", "spells", "professions", "questlog", "guild", "groupfinder", "collections", "housing", "shop", "menu",
    "alliance", "horde", "alliance_pvp", "horde_pvp", "elite", "rare", "boss",
    "bags", "new", "questitems", "equipment", "consumables", "trade", "misc", "junk", "bank", "merchant", "mailbox", "letter",
    "money", "money_tile", "unknown", "exit", "grip", "raid_targets", "shadow",
}

ns.IconDir = DIR
ns.Icons = {}
for _, name in ipairs(NAMES) do ns.Icons[name] = API.GetMedia(DIR .. name) end
