local _G = _G

local AceAddon = _G.LibStub("AceAddon-3.0")

local _, GonkNS = ...
local AddonName, AddonVars = "GonkastUIChat", {}
GonkNS.Chat = AddonVars
local Core = AceAddon:NewAddon(AddonName)
local Constants = {}
local Utils = {}
AddonVars[1] = Core
AddonVars[2] = Constants
AddonVars[3] = Utils
_G[AddonName] = Core

Core.Libs = {
  AceConfig = _G.LibStub("AceConfig-3.0"),
  AceConfigDialog = _G.LibStub("AceConfigDialog-3.0"),
  AceDB = _G.LibStub("AceDB-3.0"),
  AceDBOptions = _G.LibStub("AceDBOptions-3.0"),
  AceGUI = _G.LibStub("AceGUI-3.0"),
  AceHook = _G.LibStub("AceHook-3.0"),
  LSM = _G.LibStub("LibSharedMedia-3.0"),
  LibEasing = _G.LibStub("LibEasing-1.0"),
  lodash = _G.LibStub("lodash.wow")
}
Core.Components = {}
Core.Version = "1.3.0-forever"

Core:NewModule("Config", "AceConsole-3.0")
Core:NewModule("Copy")
Core:NewModule("ChatBubbles")
Core:NewModule("SpamFilter")
Core:NewModule("VersionCheck")
Core:NewModule("Fonts")
Core:NewModule("Hyperlinks")
Core:NewModule("News")
Core:NewModule("OptionsPanel")
Core:NewModule("TextProcessing")
Core:NewModule("UIManager", "AceHook-3.0")
Core:NewModule("EditMode")
Core:NewModule("History")
Core:NewModule("Whispers")
Core:NewModule("DefaultTabs")

Core.defaults = {
  profile = {
    font = "Friz Quadrata TT",
    fontFlags = "",
    frameWidth = 450,
    frameHeight = 230,
    windowStyle = true,
    windowMessageBackground = false,
    alertStyle = true,
    bubbleStyle = true,
    bubbleLook = "glass",
    bubbleLineColor = "channel",
    bubbleLinePosition = "top",
    bubbleTail = false,
    bubbleOpacity = 0,
    bubbleFontSize = 0,
    bubbleLift = 20,
    bubbleTextColor = "default",
    bubbleShowName = false,
    bubblePadding = 0,
    windowOpenPosition = "above",
    positionAnchor = {
      point = "BOTTOMLEFT",
      xOfs = 20,
      yOfs = 230
    },

    chatButtons = false,
    chatButtonsSide = "left",
    chatButtonsOffsetX = 0,
    chatButtonsOffsetY = 0,

    tabFont = "",
    tabFontSize = 12,
    tabBarHeight = 20,
    tabPadding = 15,
    tabBarOpacity = 0.4,
    tabBarBackgroundFull = false,
    tabAlerts = true,
    tabUnreadCount = false,
    tabStyle = "minimal",
    tabAccent = "default",
    tabLineAnimation = "slide",
    tabTextColor = "auto",
    tabBarPosition = "top",
    tabAlign = "left",
    tabBarFade = true,
    tabBarOffsetX = 0,
    tabBarOffsetY = 0,

    editBoxFontSize = 12,
    editBoxBackgroundOpacity = 0.6,
    editBoxStyle = "minimal",
    editBoxAnchor = {
      position = "BELOW",
      yOfs = -5
    },

    messageFontSize = 12,
    chatBackgroundOpacity = 0.4,
    messageBackgroundFull = false,
    messageLeading = 3,
    messageLinePadding = 0.25,

    messageFade = true,
    topFade = false,
    chatHoldTime = 10,
    chatShowOnMouseOver = true,
    chatFadeInDuration = 0.6,
    chatFadeOutDuration = 0.6,
    chatSlideInDuration = 0.3,

    indentWordWrap = true,
    shortChannelNames = true,
    emoteStyle = "glass",
    emoteButton = false,
    timestamps = "off",
    chatClassIcons = false,
    chatRaceIcons = false,
    chatLevels = false,
    firstNamesOnly = false,
    keepHistory = true,
    whisperWindows = true,
    whisperOneWindow = false,
    whisperTabs = false,
    whisperIconSize = 20,
    whisperListOpacity = 0.7,
    whisperSound = "none",
    whisperIconStyle = "envelope",
    whisperIconAnimation = "shake",
    whisperIconColor = "gold",
    whisperIconPosition = "barRight",
    whisperIconKeep = true,
    whisperIconOffsetX = 0,
    whisperIconOffsetY = 0,
    whisperNameColor = "class",
    whisperWindowOpacity = 0.75,
    whisperLook = "tracker",
    whisperWindowStyle = "auto",
    whisperWindowColor = "dark",
    whisperBubbleTheirs = "dark",
    whisperBubbleYours = "whisper",
    whisperBubbleOpacity = 0.9,
    whisperBubbleShape = "round",
    whisperFontSize = 0,
    whisperFont = "",
    whisperFontFlags = "same",
    whisperTextColor = "auto",
    whisperShowNames = true,
    whisperTimestamps = "auto",
    whisperAutoOpen = false,
    whisperLocked = false,
    arrowKeyHistory = true,
    spamFilter = true,
    spamWords = {
      "safe gold", "cheap gold", "buy gold", "gold for sale", "wts gold",
      "refund if not delivered",
    },
    mouseOverTooltips = true,
    iconTextureYOffset = 4,
  }
}

function Core:OnInitialize()
  do
    local m = GonkNS.GetModule and GonkNS:GetModule("Chat", true)
    if not (m and m.ShouldRun and m:ShouldRun()) then
      self:SetEnabledState(false)
      for _, part in self:IterateModules() do part:SetEnabledState(false) end
    end
  end
  self.listeners = {}

  self.db = self.Libs.AceDB:New("GonkastUIChatDB", self.defaults, true)
  self.printBuffer = {}
end

function Core:OnEnable()
  for _, item in ipairs(self.printBuffer) do
    Utils.print(unpack(item))
  end
  self.printBuffer = {}
end

function Core:Subscribe(messageType, listener)
  if self.listeners[messageType] == nil then
    self.listeners[messageType] = {}
  end

  local listeners = self.listeners[messageType]
  local index = #listeners + 1
  listeners[index] = listener

  return function ()
    self.Libs.lodash.remove(listeners, function (val) return val == listener end)
  end
end

function Core:Dispatch(messageType, payload)

  local listeners = self.listeners[messageType] or {}
  for _, listener in ipairs(listeners) do
    listener(payload)
  end
end
