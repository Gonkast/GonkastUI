local Core, Constants, Utils = unpack(select(2, ...).Chat)
local TP = Core:GetModule("TextProcessing")

local strjoin = strjoin
local strsplit = strsplit

local function adjustTextureYOffset(texture)

  local parts = {strsplit(':', strsub(texture, 3, -3))}
  local yOffset = Core.db.profile.iconTextureYOffset

  if #parts < 5 then
    for i=1, 5 do
      if parts[i] == nil then
        if i == 3 then
          parts[i] = parts[2]
        else
          parts[i] = '0'
        end
      end
    end
  end

  parts[5] = tostring(tonumber(parts[5]) - yOffset)

  return '|T'..strjoin(':', unpack(parts))..'|t'
end

local function textureProcessor(text)
  if not strfind(text, "|T", 1, true) then return text end
  local cursor = 1
  local origLen = strlen(text)

  local parts = {}

  while cursor <= origLen do
    local mStart, mEnd = strfind(text, '%|T.-%|t', cursor)

    if mStart then
      table.insert(parts, strsub(text, cursor, mStart - 1))
      table.insert(parts, adjustTextureYOffset(strsub(text, mStart, mEnd)))
      cursor = mEnd + 1
    else
      table.insert(parts, strsub(text, cursor, origLen))
      cursor = origLen + 1
    end
  end

  return strjoin("", unpack(parts))
end

local function pratTimestampProcessor(text)
  if not _G.Prat then return text end
  return _G.Prat.Addon:GetModule("Timestamps"):InsertTimeStamp(text)
end

local URL_COLOR = "|cff6fb7ff"
local URL_CHARS = "[%w%-%._~:/%?#%[%]@!%$&'%*%+,;=%%]"

local function wrapUrl(match)
  local url, trail = match:match("^(.-)([%.,!%?;:'%]]*)$")
  if url == "" then return match end
  return URL_COLOR.."|Hglassurl:"..url.."|h["..url.."]|h|r"..trail
end

local function linkifySegment(segment)
  segment = segment:gsub("https?://"..URL_CHARS.."+", wrapUrl)
  segment = segment:gsub("%f[%S]www%."..URL_CHARS.."+", wrapUrl)
  return segment
end

local function urlProcessor(text)
  if not (strfind(text, "http", 1, true) or strfind(text, "www.", 1, true)) then return text end
  local parts = {}
  local cursor = 1

  while true do
    local mStart, mEnd = strfind(text, "|H.-|h.-|h", cursor)
    if not mStart then
      table.insert(parts, linkifySegment(strsub(text, cursor)))
      break
    end
    table.insert(parts, linkifySegment(strsub(text, cursor, mStart - 1)))
    table.insert(parts, strsub(text, mStart, mEnd))
    cursor = mEnd + 1
  end

  return table.concat(parts)
end

local SHORT_CHANNELS = {
  PARTY = { "P", "PL" },
  RAID = { "R", "RL" },
  INSTANCE_CHAT = { "I", "IL" },
  GUILD = { "G" },
  OFFICER = { "O" },
}

local function shortChannelName(data, name)
  local number = name:match("^(%d+)%.")
  if number then return number end

  local kind = data:match("^channel:(%u[%u_]*)$")
  local short = kind and SHORT_CHANNELS[kind]
  if not short then return nil end

  local leaderName = _G["CHAT_MSG_"..kind.."_LEADER"]
  if short[2] and leaderName and name == leaderName then
    return short[2]
  end
  return short[1]
end

local CHANNEL_NOTICES = {
  "CHAT_YOU_CHANGED_NOTICE", "CHAT_YOU_JOINED_NOTICE", "CHAT_YOU_LEFT_NOTICE",
  "CHAT_SUSPENDED_NOTICE", "CHAT_YOU_CHANGED_NOTICE_BN", "CHAT_YOU_JOINED_NOTICE_BN",
  "CHAT_YOU_LEFT_NOTICE_BN", "CHAT_SUSPENDED_NOTICE_BN",
}

local noticePrefixes
local function isChannelNotice(text)
  if not noticePrefixes then
    noticePrefixes = {}
    for _, key in ipairs(CHANNEL_NOTICES) do
      local format = _G[key]
      local prefix = type(format) == "string" and format:match("^(.-)|H")
      if prefix and prefix ~= "" then noticePrefixes[#noticePrefixes + 1] = prefix end
    end
  end
  for _, prefix in ipairs(noticePrefixes) do
    if strfind(text, prefix, 1, true) then return true end
  end
  return false
end

local function channelProcessor(text)
  if not Core.db.profile.shortChannelNames then return text end
  if isChannelNotice(text) then return text end

  text = text:gsub("|H(channel:.-)|h%[(.-)%]|h", function (data, name)
    local short = shortChannelName(data, name)
    if short then
      return "|H"..data.."|h["..short.."]|h"
    end
  end)

  local raidWarning = _G.CHAT_MSG_RAID_WARNING
  if raidWarning then
    local escaped = raidWarning:gsub("%p", "%%%0")
    text = text:gsub("^%["..escaped.."%]", "[RW]")
  end

  return text
end

local ALLY_ICON = "|TInterface\\AddOns\\GonkastUI\\Components\\Chat\\Glass\\Assets\\allyIcon:0:0:0:0:64:64:0:64:0:64:223:186:105|t"
local function allyProcessor(text)
  if not text:find("|Hplayer:", 1, true)
    or not (text:find("|A:", 1, true) or text:find("|T", 1, true)) then
    return text
  end
  text = text:gsub("(|Hplayer:[^|]*|h.-|h)(%s?)|A:[^|]*|a", "%1%2"..ALLY_ICON)
  text = text:gsub("(|Hplayer:[^|]*|h.-|h)(%s?)|T[^|]*|t", "%1%2"..ALLY_ICON)
  return text
end

local RACE_ATLAS = {
  Scourge = "undead", LightforgedDraenei = "lightforged", DarkIronDwarf = "darkiron",
  HighmountainTauren = "highmountain", MagharOrc = "magharorc", ZandalariTroll = "zandalari",
  EarthenDwarf = "earthen", KulTiran = "kultiran",
}
local RACE_ICON = { Skyborne = 132845 }
local atlasMarkup = {}

local function IconDrop(size)
  return -math.max(1, math.floor(size / 6 + 0.5))
end

local function AtlasIcon(atlas, size)
  local key = atlas..size
  if atlasMarkup[key] == nil then
    local info = _G.C_Texture and _G.C_Texture.GetAtlasInfo and _G.C_Texture.GetAtlasInfo(atlas)
    atlasMarkup[key] = info and ("|A:"..atlas..":"..size..":"..size..":0:"..IconDrop(size).."|a") or false
  end
  return atlasMarkup[key] or ""
end

local function SenderIcons(lineID, size)
  local profile = Core.db.profile
  local GetGUID = _G.C_ChatInfo and _G.C_ChatInfo.GetChatLineSenderGUID
  lineID = tonumber(lineID)
  if not (GetGUID and lineID and _G.GetPlayerInfoByGUID) then return "" end
  local ok, guid = pcall(GetGUID, lineID)
  if not ok or type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) or guid == "" then return "" end
  local ok2, _, class, _, race, sex = pcall(_G.GetPlayerInfoByGUID, guid)
  if not ok2 then return "" end
  local icons = ""
  if profile.chatRaceIcons and type(race) == "string" and not (issecretvalue and issecretvalue(race)) then
    local name = (RACE_ATLAS[race] or race:lower()).."-"..(sex == 3 and "female" or "male")
    local icon = AtlasIcon("raceicon128-"..name, size)
    if icon == "" then icon = AtlasIcon("raceicon-"..name, size) end
    if icon == "" and RACE_ICON[race] then
      icon = "|T"..RACE_ICON[race]..":"..size..":"..size..":0:"..IconDrop(size)..":64:64:5:59:5:59|t"
    end
    icons = icons..icon
  end
  if profile.chatClassIcons and type(class) == "string" and not (issecretvalue and issecretvalue(class)) then
    icons = icons..AtlasIcon("classicon-"..class:lower(), size)
  end
  return icons ~= "" and (icons.." ") or ""
end

local levels = {}

local function Clean(value)
  return type(value) == "string" and not (issecretvalue and issecretvalue(value)) and value ~= ""
end

local function Remember(name, level, realm)
  if not Clean(name) or type(level) ~= "number" or (issecretvalue and issecretvalue(level)) or level <= 0 then return end
  if Clean(realm) then
    levels[name.." "..realm] = level
    name = name.."-"..realm
  end
  levels[name] = level
  local short = name:match("^([^%-]+)%-")
  if short then levels[short] = level end
end

local function RememberUnit(unit)
  if not (_G.UnitExists(unit) and _G.UnitIsPlayer(unit)) then return end
  local ok, name, realm = pcall(_G.UnitName, unit)
  if not ok then return end
  local ok2, level = pcall(_G.UnitLevel, unit)
  if ok2 then Remember(name, level, realm) end
end

local function RememberGroup()
  RememberUnit("player")
  local raid = _G.IsInRaid()
  local count = raid and _G.GetNumGroupMembers() or _G.GetNumSubgroupMembers()
  for i = 1, count do RememberUnit((raid and "raid" or "party")..i) end
end

local guildRead = 0
local function RememberGuild()
  if not (_G.IsInGuild() and _G.GetGuildRosterInfo) then return end
  local now = _G.GetTime()
  if now - guildRead < 30 then return end
  if _G.GetNumGuildMembers() == 0 then return end
  guildRead = now
  for i = 1, _G.GetNumGuildMembers() do
    local name, _, _, level = _G.GetGuildRosterInfo(i)
    Remember(name, level)
  end
end

local function RememberFriends()
  local list = _G.C_FriendList
  if not (list and list.GetNumFriends) then return end
  for i = 1, list.GetNumFriends() do
    local info = list.GetFriendInfoByIndex(i)
    if info and info.connected then Remember(info.name, info.level) end
  end
end

local whoPending

local function RememberWho()
  local list = _G.C_FriendList
  if not (list and list.GetNumWhoResults) then return end
  local pending = whoPending and _G.GetTime() <= whoPending.untilTime and whoPending
  for i = 1, list.GetNumWhoResults() do
    local info = list.GetWhoInfo(i)
    if info then
      Remember(info.fullName, info.level)
      if pending and info.fullName == pending.name and info.level then
        Core.db.global.chatLevels = Core.db.global.chatLevels or {}
        Core.db.global.chatLevels[info.fullName] = { info.level, time() }
      end
    end
  end
  if pending then
    C_Timer.After(0, function ()
      if _G.InCombatLockdown() then return end
      for name, wasOpen in pairs(pending.wasOpen) do
        local frame = _G[name]
        if not wasOpen and frame and frame:IsShown() then _G.HideUIPanel(frame) end
      end
    end)
  end
end

local WHO_GAP = 6
local KEEP_FOR = 8 * 3600
local WAIT_ANSWER = 4
local QUEUE_MAX = 30
local whoQueue, whoAsked, whoLast = {}, {}, 0
local WHO_WINDOWS = { "FriendsFrame", "LFGParentFrame" }

local function Kept()
  local kept = Core.db.global.chatLevels
  if not kept then
    kept = {}
    Core.db.global.chatLevels = kept
  end
  return kept
end

local keptLoaded = false
local function LoadKept()
  if keptLoaded then return end
  keptLoaded = true
  local kept, now = Kept(), time()
  for name, one in pairs(kept) do
    if type(one) ~= "table" or now - (one[2] or 0) > KEEP_FOR then
      kept[name] = nil
    elseif not levels[name] then
      levels[name] = one[1]
    end
  end
end

local function AskLevel(name)
  if not Clean(name) or levels[name] or whoAsked[name] then return end
  if _G.IsInInstance and select(2, _G.IsInInstance()) ~= "none" then return end
  whoAsked[name] = true
  whoQueue[#whoQueue + 1] = name
  if #whoQueue > QUEUE_MAX then table.remove(whoQueue, 1) end
end

local WhoFilter
local whoFilterOn = false
local function WhoFilterOn(on)
  if whoFilterOn == on then return end
  local util = _G.ChatFrameUtil
  local change = on and ((util and util.AddMessageEventFilter) or _G.ChatFrame_AddMessageEventFilter)
    or ((util and util.RemoveMessageEventFilter) or _G.ChatFrame_RemoveMessageEventFilter)
  if not change then return end
  whoFilterOn = on
  change("CHAT_MSG_SYSTEM", WhoFilter)
end

local function WhoTick()
  local now = _G.GetTime()
  if #whoQueue == 0 or now - whoLast < WHO_GAP or _G.InCombatLockdown() then return end
  if _G.IsInInstance and select(2, _G.IsInInstance()) ~= "none" then return end
  if _G.WhoFrame and _G.WhoFrame:IsVisible() then return end
  if _G.LFGParentFrame and _G.LFGParentFrame:IsVisible() then return end
  local list = _G.C_FriendList
  if not (list and list.SendWho) then return end
  local name
  repeat
    name = table.remove(whoQueue)
  until not name or not levels[name]
  if not name then return end
  whoLast = now
  local wasOpen = {}
  for _, frameName in ipairs(WHO_WINDOWS) do
    local frame = _G[frameName]
    if frame then wasOpen[frameName] = frame:IsShown() end
  end
  whoPending = { name = name:match("^([^%-]+)") or name, untilTime = now + WAIT_ANSWER,
    wasOpen = wasOpen }
  WhoFilterOn(true)
  C_Timer.After(WAIT_ANSWER + 0.5, function ()
    if whoPending and _G.GetTime() <= whoPending.untilTime then return end
    whoPending = nil
    WhoFilterOn(false)
  end)
  pcall(list.SendWho, 'n-"'..whoPending.name..'"')
end

WhoFilter = function (_, _, message)
  if not whoPending or type(message) ~= "string" or (issecretvalue and issecretvalue(message)) then return false end
  if _G.GetTime() > whoPending.untilTime then
    whoPending = nil
    return false
  end
  local found = message:match("^|Hplayer:([^|:]+)")
  local level = found and tonumber(message:match("|h:%D-(%d+)"))
  if level then
    Remember(found, level)
    Kept()[found] = { level, time() }
    return true
  end
  if #message < 40 and message:match("^%d+ ") then
    whoPending = nil
    C_Timer.After(0, function () if not whoPending then WhoFilterOn(false) end end)
    return true
  end
  return false
end

local whoHooked = false
local function WatchWho()
  if whoHooked or _G.InCombatLockdown() then return end
  whoHooked = true
  LoadKept()
  if _G.WorldFrame then
    _G.WorldFrame:HookScript("OnMouseDown", function ()
      if Core.db.profile.chatLevels then WhoTick() end
    end)
  end
  local keys = CreateFrame("Frame", nil, _G.UIParent)
  keys:EnableKeyboard(true)
  keys:SetPropagateKeyboardInput(true)
  keys:SetScript("OnKeyDown", function ()
    if Core.db.profile.chatLevels then WhoTick() end
  end)
end

local LEVEL_EVENTS = {
  PLAYER_ENTERING_WORLD = RememberGroup,
  PLAYER_REGEN_ENABLED = WatchWho,
  GROUP_ROSTER_UPDATE = RememberGroup,
  PLAYER_LEVEL_UP = function (level)
    RememberGroup()
    local name, surname = _G.UnitName("player")
    Remember(name, level, surname)
  end,
  GUILD_ROSTER_UPDATE = RememberGuild,
  FRIENDLIST_UPDATE = RememberFriends,
  WHO_LIST_UPDATE = RememberWho,
  PLAYER_TARGET_CHANGED = function () RememberUnit("target") end,
  UPDATE_MOUSEOVER_UNIT = function () RememberUnit("mouseover") end,
  NAME_PLATE_UNIT_ADDED = function (unit) RememberUnit(unit) end,
  UNIT_LEVEL = function (unit) RememberUnit(unit) end,
}

local levelEvents
local function WatchLevels()
  local want = Core.db.profile.chatLevels
  if want and not levelEvents then
    levelEvents = CreateFrame("Frame")
    levelEvents:SetScript("OnEvent", function (_, event, unit)
      pcall(LEVEL_EVENTS[event], unit)
    end)
    for event in pairs(LEVEL_EVENTS) do pcall(levelEvents.RegisterEvent, levelEvents, event) end
    pcall(RememberGroup)
    pcall(RememberGuild)
    pcall(RememberFriends)
    pcall(WatchWho)
    if _G.C_GuildInfo and _G.C_GuildInfo.GuildRoster and _G.IsInGuild() then _G.C_GuildInfo.GuildRoster() end
  elseif not want and levelEvents then
    levelEvents:UnregisterAllEvents()
    levelEvents = nil
  end
end
TP.WatchLevels = WatchLevels

local function LevelText(data)
  local name = data:match("^([^:]+)")
  if Clean(name) and (_G.UnitInParty(name) or _G.UnitInRaid(name)) then pcall(RememberUnit, name) end
  local level = name and (levels[name] or levels[name:match("^([^%-]+)") or name])
  if not level then return nil end
  local color = _G.GetQuestDifficultyColor and _G.GetQuestDifficultyColor(level)
  if color then
    return string.format("|cff%02x%02x%02x[%d]|r", color.r * 255, color.g * 255, color.b * 255, level)
  end
  return "["..level.."]"
end

local function nameProcessor(text)
  local profile = Core.db.profile
  local icons = profile.chatClassIcons or profile.chatRaceIcons
  local withLevels = profile.chatLevels
  if not (icons or withLevels or profile.firstNamesOnly) or not strfind(text, "|Hplayer:", 1, true) then return text end
  local size = math.floor((profile.messageFontSize or 14) + 0.5)
  return (text:gsub("(|Hplayer:([^|]*)|h)(.-)(|h)", function (open, data, shown, close)
    if profile.firstNamesOnly then
      shown = shown:gsub("^(.-%a)%s+[^%s|%]]+", "%1", 1)
    end
    local level = withLevels and LevelText(data)
    if withLevels and not level then AskLevel(data:match("^([^:]+)")) end
    local prefix = icons and SenderIcons(data:match("^[^:]*:(%d+)"), size) or ""
    if level then prefix = prefix..level.." " end
    return prefix..open..shown..close
  end))
end

local EMOTE_PATH = "Interface\\AddOns\\GonkastUI\\Components\\Chat\\Glass\\Assets\\Emotes\\"
local EMOTES = {
  [":)"] = "smile", [":-)"] = "smile",
  [":("] = "sad", [":-("] = "sad",
  [":D"] = "grin", [":-D"] = "grin",
  [";)"] = "wink", [";-)"] = "wink",
  [":P"] = "tongue", [":p"] = "tongue", [":-P"] = "tongue", [":-p"] = "tongue",
  [":O"] = "wow", [":o"] = "wow", [":-O"] = "wow", [":-o"] = "wow",
  [":||"] = "neutral", [":-||"] = "neutral",
  [":/"] = "meh", [":-/"] = "meh",
  ["xD"] = "laugh", ["XD"] = "laugh",
  ["<3"] = "heart",
  ["D:"] = "horror",
  [":S"] = "confused", [":s"] = "confused", [":-S"] = "confused", [":-s"] = "confused",
  [":*"] = "kiss", [":-*"] = "kiss",
  ["B)"] = "cool", ["B-)"] = "cool",
  [":'("] = "cry",
  [">:("] = "angry", [">:-("] = "angry",
  ["^^"] = "joy", ["^_^"] = "joy",
  ["-_-"] = "unamused",
  ["o.O"] = "wtf", ["O.o"] = "wtf",
  [":3"] = "cat",
  ["</3"] = "brokenheart",
  ["T_T"] = "sob",
  [":$"] = "blush",
}
TP.EMOTE_PICKS = {
  { "smile", ":)" }, { "grin", ":D" }, { "laugh", "xD" }, { "joy", "^^" }, { "wink", ";)" }, { "tongue", ":P" },
  { "cool", "B)" }, { "kiss", ":*" }, { "cat", ":3" }, { "blush", ":$" }, { "heart", "<3" }, { "brokenheart", "</3" },
  { "wow", ":O" }, { "wtf", "o.O" }, { "meh", ":/" }, { "unamused", "-_-" }, { "confused", ":S" }, { "sad", ":(" },
  { "cry", ":'(" }, { "sob", "T_T" }, { "horror", "D:" }, { "angry", ">:(" },
}

function TP:EmoteTexture(name)
  local style = Core.db.profile.emoteStyle
  if style == "classic" then return EMOTE_PATH.."classic_"..name end
  return EMOTE_PATH.."glass_"..name, 223 / 255, 186 / 255, 105 / 255
end

local EMOTE_SCALE = 1.15
local emoteMarkup = { glass = {}, classic = {} }
local emoteStyle, emoteSize

local function EmoteMarkup(name)
  local cache = emoteMarkup[emoteStyle]
  local key = name..emoteSize
  if not cache[key] then
    local size = emoteSize..":"..emoteSize
    if emoteStyle == "glass" then
      cache[key] = "|T"..EMOTE_PATH.."glass_"..name..":"..size..":0:0:32:32:0:32:0:32:223:186:105|t"
    else
      cache[key] = "|T"..EMOTE_PATH.."classic_"..name..":"..size..":0:0:32:32:0:32:0:32|t"
    end
  end
  return cache[key]
end

local function emoteWord(word)
  local name = EMOTES[word]
  if name then return EmoteMarkup(name) end
  local core, trail = word:match("^(.-)([%.,!%?]+)$")
  name = core and EMOTES[core]
  if name then return EmoteMarkup(name)..trail end
end

local function emoteSegment(segment)
  return (segment:gsub("%S+", emoteWord))
end

local function emoteProcessor(text)
  emoteStyle = Core.db.profile.emoteStyle
  if emoteStyle ~= "glass" and emoteStyle ~= "classic" then return text end
  if not (strfind(text, "[:;]'?%-?[%)%(DPpOoSs/|%*3%$]") or strfind(text, "<3", 1, true)
    or strfind(text, "[xX]D") or strfind(text, "D:", 1, true) or strfind(text, "B%-?%)")
    or strfind(text, "%^_?%^") or strfind(text, "-_-", 1, true) or strfind(text, "[oO]%.[oO]")
    or strfind(text, "T_T", 1, true) or strfind(text, "</3", 1, true)) then
    return text
  end
  emoteSize = math.floor((Core.db.profile.messageFontSize or 14) * EMOTE_SCALE + 0.5)

  local parts = {}
  local cursor = 1
  while true do
    local mStart, mEnd = strfind(text, "|H.-|h.-|h", cursor)
    if not mStart then
      table.insert(parts, emoteSegment(strsub(text, cursor)))
      break
    end
    table.insert(parts, emoteSegment(strsub(text, cursor, mStart - 1)))
    table.insert(parts, strsub(text, mStart, mEnd))
    cursor = mEnd + 1
  end
  return table.concat(parts)
end

local TIME_COLOR = "|cff8a8a8a"
local TIME_FORMATS = { hm = "%H:%M", hms = "%H:%M:%S" }
local TIME_KEEP = 600
local stampTexts, stampCount = {}, 0

function TP:Timestamp(t, text)
  local format = TIME_FORMATS[Core.db.profile.timestamps]
  if not format then return "" end
  stampCount = stampCount + 1
  stampTexts[stampCount] = text
  stampTexts[stampCount - TIME_KEEP] = nil
  return TIME_COLOR.."|Hglasstime:"..stampCount.."|h["..date(format, t).."]|h|r "
end

function TP:StampText(id)
  local text = stampTexts[tonumber(id)]
  if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return nil end
  return Utils.PlainText(text)
end

function TP:AllyIconInTabName(text)
  if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return text end
  local swapped = text:gsub("^|A:[^|]*|a", ALLY_ICON):gsub("^|T[^|]*|t", function (icon)
    return icon == ALLY_ICON and icon or ALLY_ICON
  end)
  return swapped
end

local EMOTE_EVENTS = {
  "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
  "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
  "CHAT_MSG_RAID_WARNING", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
  "CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL",
}

local function SeparateWindowEmotes(chatFrame, _, text, ...)
  if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return false end
  local ui = Core:GetModule("UIManager", true)
  if not (ui and ui.IsSeparateWindow and ui:IsSeparateWindow(chatFrame)) then return false end
  local ok, changed = pcall(emoteProcessor, text)
  if ok and changed ~= text then return false, changed, ... end
  return false
end

function TP:OnEnable()
  local util = _G.ChatFrameUtil
  local AddFilter = (util and util.AddMessageEventFilter) or _G.ChatFrame_AddMessageEventFilter
  local RemoveFilter = (util and util.RemoveMessageEventFilter) or _G.ChatFrame_RemoveMessageEventFilter
  WatchLevels()
  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG, function (key)
    if key == "chatLevels" then WatchLevels() end
  end)
  if not AddFilter or not RemoveFilter then return end
  local added = false
  local function Update()
    local ui = Core:GetModule("UIManager", true)
    local want = not (_G.IsInInstance and _G.IsInInstance())
      and ui and ui.HasSeparateWindow and ui:HasSeparateWindow()
    if not want and added then
      for _, event in ipairs(EMOTE_EVENTS) do RemoveFilter(event, SeparateWindowEmotes) end
      added = false
    elseif want and not added then
      for _, event in ipairs(EMOTE_EVENTS) do AddFilter(event, SeparateWindowEmotes) end
      added = true
    end
  end
  Update()
  local events = CreateFrame("Frame")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
  events:SetScript("OnEvent", Update)
  local function Later() C_Timer.After(0.1, Update) end
  Core:Subscribe("Glass/SEPARATE_WINDOWS", Update)
  for _, name in ipairs({ "FCF_UnDockFrame", "FCF_DockFrame", "FCF_Close" }) do
    if _G[name] then hooksecurefunc(name, Later) end
  end
end

local TEXT_PROCESSORS = {
  nameProcessor,
  allyProcessor,
  emoteProcessor,
  textureProcessor,
  channelProcessor,
  function (text) return Constants.Tidy(text, isChannelNotice(text)) end,
  urlProcessor,
  pratTimestampProcessor
}

function TP:Linkify(text)
  if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return text end
  local ok, result = pcall(urlProcessor, text)
  return ok and result or text
end

function TP:ProcessText(text)
  if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return text end
  local result = text

  for _, processor in ipairs(TEXT_PROCESSORS) do
    local retOk, retVal = pcall(processor, result)

    if retOk then
      result = retVal
    end
  end

  return result
end
