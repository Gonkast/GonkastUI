local Core, Constants, Utils = unpack(select(2, ...).Chat)

local AceHook = Core.Libs.AceHook

local MOUSE_ENTER = Constants.EVENTS.MOUSE_ENTER
local MOUSE_LEAVE = Constants.EVENTS.MOUSE_LEAVE
local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

local C_Timer = C_Timer
local CreateFrame = CreateFrame
local hooksecurefunc = hooksecurefunc
local tContains = tContains
local Mixin = Mixin

local BUTTONS = {
  { "QuickJoinToastButton", "buttonSocial" },
  { "ChatFrameChannelButton", "buttonChannels" },
  { "ChatFrameToggleVoiceDeafenButton", "buttonDeafen" },
  { "ChatFrameToggleVoiceMuteButton", "buttonMute" },
  { "ChatFrameMenuButton", "buttonMenu" },
}

local ASSETS = "Interface\\AddOns\\GonkastUI\\Components\\Chat\\Glass\\Assets\\Buttons\\"
local BUTTON_SIZE = 22
local ICON_SIZE = 16
local OUTLINE_ALPHA = 0.85
local GAP = 2
local MARGIN = 2
local OFF_COLOR = { r = 1, g = 0.35, b = 0.3 }

local ChatButtonsMixin = {}

function ChatButtonsMixin:Init(container)
  self.container = container
  self.state = {
    mouseOver = false
  }
  self:SetSize(1, 1)
  self:SetFadeInDuration(0.6)
  self:SetFadeOutDuration(0.6)

  self.buttons = {}
  for _, entry in ipairs(BUTTONS) do
    local button = _G[entry[1]]
    if button then
      table.insert(self.buttons, button)
      self:Restyle(button, entry[2])
      self:SecureHook(button, "Show", function () self:Layout() end)
      self:SecureHook(button, "Hide", function () self:Layout() end)
      self:SecureHook(button, "SetPoint", function () self:Layout() end)
      self:SecureHook(button, "SetParent", function (_, parent)
        if not self.parenting and parent ~= self and parent ~= self.hiddenParent then
          self:PlaceButton(button)
        end
      end)
    end
  end

  self:RegisterEvent("VOICE_CHAT_MUTED_CHANGED")
  self:RegisterEvent("VOICE_CHAT_DEAFENED_CHANGED")
  self:SetScript("OnEvent", function () self:UpdateColors() end)

  self:Update()

  if self.subscriptions == nil then
    self.subscriptions = {
      Core:Subscribe(MOUSE_ENTER, function ()
        self.state.mouseOver = true
        self:Show()
      end),
      Core:Subscribe(MOUSE_LEAVE, function ()
        self.state.mouseOver = false
        self:FadeOut()
      end),
      Core:Subscribe(UPDATE_CONFIG, function (key)
        if key == "chatButtons" or key == "chatButtonsSide" or key == "tabBarFade"
          or key == "tabBarHeight" or key == "tabBarPosition" then
          self:Update()
        end
      end)
    }
  end
end

local function KeepHidden(region, owner)
  region.glassOwner = owner
  region:SetAlpha(0)
  region:Hide()
  if region.glassHidden then return end
  region.glassHidden = true
  local function Styled() return region.glassOwner.glassStyled ~= false end
  hooksecurefunc(region, "SetAlpha", function (_, alpha)
    if Styled() and alpha ~= 0 then region:SetAlpha(0) end
  end)
  hooksecurefunc(region, "Show", function ()
    if Styled() then region:Hide() end
  end)
  hooksecurefunc(region, "SetShown", function (_, shown)
    if Styled() and shown then region:Hide() end
  end)
end

local function Strip(button)
  if button.glassStyled == false then return end
  for _, region in ipairs({ button:GetRegions() }) do
    if region ~= button.glassIcon and region ~= button.glassOutline then
      KeepHidden(region, button)
    end
  end
end

local ART_METHODS = {
  "SetNormalTexture", "SetNormalAtlas", "SetPushedTexture", "SetPushedAtlas",
  "SetHighlightTexture", "SetHighlightAtlas", "SetDisabledTexture", "SetDisabledAtlas",
}

function ChatButtonsMixin:Restyle(button, icon, buttonSize, iconSize)
  if button.glassIcon == nil then
    button.glassSize = { button:GetSize() }
  end
  button.glassStyled = true
  button:SetSize(buttonSize or BUTTON_SIZE, buttonSize or BUTTON_SIZE)

  self.styled = self.styled or {}
  if not tContains(self.styled, button) then
    table.insert(self.styled, button)
  end

  if button.glassIcon == nil then
    button.glassIcon = button:CreateTexture(nil, "OVERLAY", nil, 7)
    button.glassIcon:SetSize(iconSize or ICON_SIZE, iconSize or ICON_SIZE)
    button.glassIcon:SetPoint("CENTER")
    button.glassIcon:SetTexture(ASSETS..icon)

    button.glassOutline = button:CreateTexture(nil, "OVERLAY", nil, 6)
    button.glassOutline:SetAllPoints(button.glassIcon)
    button.glassOutline:SetTexture(ASSETS..icon.."Outline")
    button.glassOutline:SetVertexColor(0, 0, 0, OUTLINE_ALPHA)

    button:HookScript("OnEnter", function ()
      button.glassHover = true
      self:UpdateColors()
    end)
    button:HookScript("OnLeave", function ()
      button.glassHover = false
      self:UpdateColors()
    end)
    button:HookScript("OnMouseDown", function ()
      button.glassIcon:SetPoint("CENTER", 1, -1)
    end)
    button:HookScript("OnMouseUp", function ()
      button.glassIcon:SetPoint("CENTER")
    end)
    button:HookScript("OnClick", function ()
      C_Timer.After(0, function () Strip(button) end)
    end)

    for _, method in ipairs(ART_METHODS) do
      if button[method] then
        self:SecureHook(button, method, Strip)
      end
    end
  end

  button.glassIcon:Show()
  if button.glassOutline then button.glassOutline:Show() end
  Strip(button)
  self:UpdateColors()
end

function ChatButtonsMixin:Unstyle(button)
  if button.glassIcon == nil or button.glassStyled == false then return end
  button.glassStyled = false
  button.glassIcon:Hide()
  if button.glassOutline then button.glassOutline:Hide() end
  button:SetSize(unpack(button.glassSize))
  for _, region in ipairs({ button:GetRegions() }) do
    if region ~= button.glassIcon then
      region:SetAlpha(1)
    end
  end
  local normal = button:GetNormalTexture()
  if normal then normal:Show() end
end

function ChatButtonsMixin:UpdateColors()
  local apache = Constants.COLORS.apache
  local voice = _G.C_VoiceChat
  for _, button in ipairs(self.styled or {}) do
    local icon = button.glassIcon
    if icon then
      local off = voice and (
        (button == _G.ChatFrameToggleVoiceMuteButton and voice.IsMuted and voice.IsMuted()) or
        (button == _G.ChatFrameToggleVoiceDeafenButton and voice.IsDeafened and voice.IsDeafened())
      )
      if button.glassHover then
        icon:SetVertexColor(1, 1, 1)
      elseif off then
        icon:SetVertexColor(OFF_COLOR.r, OFF_COLOR.g, OFF_COLOR.b)
      else
        icon:SetVertexColor(apache.r, apache.g, apache.b)
      end
    end
  end
end

function ChatButtonsMixin:FadeOut()
  if Core.db.profile.tabBarFade == false then return end
  if Core.db.profile.chatShowOnMouseOver then
    self:HideDelay(Core.db.profile.chatHoldTime)
  else
    self:Hide()
  end
end

local SIDE_INSET = 8
local POSITIONS = {
  left = { holder = { "TOPRIGHT", "TOPLEFT", SIDE_INSET - MARGIN, 0 }, first = "TOPRIGHT",
    next = { "TOP", "BOTTOM", 0, -GAP } },
  right = { holder = { "TOPLEFT", "TOPRIGHT", MARGIN - SIDE_INSET, 0 }, first = "TOPLEFT",
    next = { "TOP", "BOTTOM", 0, -GAP } },
  topleft = { holder = { "BOTTOMLEFT", "TOPLEFT", 0, MARGIN }, first = "BOTTOMLEFT",
    next = { "LEFT", "RIGHT", GAP, 0 } },
  topright = { holder = { "BOTTOMRIGHT", "TOPRIGHT", 0, MARGIN }, first = "BOTTOMRIGHT",
    next = { "RIGHT", "LEFT", -GAP, 0 }, reverse = true },
  bottomleft = { holder = { "TOPLEFT", "BOTTOMLEFT", 0, -MARGIN }, first = "TOPLEFT",
    next = { "LEFT", "RIGHT", GAP, 0 } },
  bottomright = { holder = { "TOPRIGHT", "BOTTOMRIGHT", 0, -MARGIN }, first = "TOPRIGHT",
    next = { "RIGHT", "LEFT", -GAP, 0 }, reverse = true },
}

local function Position()
  return POSITIONS[Core.db.profile.chatButtonsSide] or POSITIONS.left
end

function ChatButtonsMixin:PlaceButton(button)
  self.parenting = true
  button:SetParent(Core.db.profile.chatButtons and self or self.hiddenParent)
  self.parenting = false
  self:Layout()
end

function ChatButtonsMixin:Update()
  local enabled = Core.db.profile.chatButtons
  local holder = Position().holder

  local y = holder[4]
  if Core.db.profile.chatButtonsSide == "right" and not Utils.TabBarAtBottom() then
    y = y - Utils.TabBarHeight()
  end
  self:ClearAllPoints()
  local offsetX = Core.db.profile.chatButtonsOffsetX or 0
  local offsetY = Core.db.profile.chatButtonsOffsetY or 0
  self:SetPoint(holder[1], self.container, holder[2], holder[3] + offsetX, y + offsetY)

  for _, button in ipairs(self.buttons) do
    self:PlaceButton(button)
  end

  if enabled and (self.state.mouseOver or Core.db.profile.tabBarFade == false) then
    self:QuickShow()
  elseif enabled and self:IsShown() then
    self:FadeOut()
  else
    self:QuickHide()
  end

  self:Layout()
end

function ChatButtonsMixin:Layout()
  if self.layingOut then return end
  self.layingOut = true

  local position = Position()
  local shown = {}
  for _, button in ipairs(self.buttons) do
    if button:IsShown() then
      if position.reverse then
        table.insert(shown, 1, button)
      else
        table.insert(shown, button)
      end
    end
  end

  local nextPoint = position.next
  local previous
  for _, button in ipairs(shown) do
    button:ClearAllPoints()
    if previous then
      button:SetPoint(nextPoint[1], previous, nextPoint[2], nextPoint[3], nextPoint[4])
    else
      button:SetPoint(position.first, self, position.first, 0, 0)
    end
    previous = button
  end

  self.layingOut = false
end

function ChatButtonsMixin:IsMouseOverButtons()
  if not self:IsShown() then return false end
  for _, button in ipairs(self.buttons) do
    if button:IsVisible() and button:IsMouseOver() then
      return true
    end
  end
  return false
end

Core.Components.CreateChatButtons = function (container)
  local FadingFrameMixin = Core.Components.FadingFrameMixin

  local frame = CreateFrame("Frame", "GonkGlassChatButtons", container:GetParent())
  local object = Mixin(frame, FadingFrameMixin, ChatButtonsMixin)
  AceHook:Embed(object)

  object.hiddenParent = CreateFrame("Frame", nil, frame)
  object.hiddenParent:Hide()

  FadingFrameMixin.Init(object)
  ChatButtonsMixin.Init(object, container)
  return object
end
