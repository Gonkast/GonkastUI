local Core, Constants, Utils = unpack(select(2, ...).Chat)
local TP = Core:GetModule("TextProcessing")
local SpamFilter = Core:GetModule("SpamFilter")
local Whispers = Core:GetModule("Whispers")

local AceHook = Core.Libs.AceHook

local LibEasing = Core.Libs.LibEasing
local LSM = Core.Libs.LSM

local CreateMessageLinePool = Core.Components.CreateMessageLinePool
local CreateScrollOverlayFrame = Core.Components.CreateScrollOverlayFrame

local Colors = Constants.COLORS

local MOUSE_ENTER = Constants.EVENTS.MOUSE_ENTER
local MOUSE_LEAVE = Constants.EVENTS.MOUSE_LEAVE
local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

local CreateFont = CreateFont
local CreateFrame = CreateFrame
local GetChatWindowInfo = GetChatWindowInfo
local CreateObjectPool = CreateObjectPool
local DEFAULT_CHAT_FRAME = DEFAULT_CHAT_FRAME
local Mixin = Mixin
local CreateColor = CreateColor
local hooksecurefunc = hooksecurefunc
local C_Timer = C_Timer

local RELAYOUT_KEEPS_MESSAGES = {
  frameHeight = true,
  tabBarHeight = true,
  tabBarPosition = true,
}

local function FadeOutLater(message)
  if Core.db.profile.messageFade ~= false then
    message:HideDelay(Core.db.profile.chatHoldTime)
  end
end

local function GetScrollRange(frame)
  local range = frame:GetVerticalScrollRange()
  if issecretvalue and issecretvalue(range) then
    local sliderHeight = frame.slider and frame.slider:GetHeight() or 0
    local frameHeight = frame:GetHeight()
    if (issecretvalue(sliderHeight)) or (issecretvalue(frameHeight)) then
      return 0
    end
    range = math.max(sliderHeight - frameHeight, 0)
  end
  return range
end

local function GetScroll(frame)
  local scroll = frame:GetVerticalScroll()
  if issecretvalue and issecretvalue(scroll) then
    return GetScrollRange(frame)
  end
  return scroll
end

local SlidingMessageFrameMixin = {}

function SlidingMessageFrameMixin:Init(chatFrame)
  self.config = {
    height = Core.db.profile.frameHeight - Utils.TabBarHeight() - 5,
    width = Core.db.profile.frameWidth,
    overflowHeight = 60,
  }
  self.state = {
    mouseOver = false,
    showingTooltip = false,
    prevEasingHandle = nil,
    incomingScrollbackMessages = {},
    incomingMessages = {},
    messages = {},
    head = nil,
    tail = nil,
    isCombatLog = false,
    detached = false,
    scrollAtBottom = true,
    unreadMessages = false,
  }
  self.chatFrame = chatFrame

  _G[chatFrame:GetName().."ButtonFrame"]:Hide()

  chatFrame:SetClampRectInsets(0,0,0,0)
  chatFrame:SetClampedToScreen(false)
  chatFrame:SetResizable(false)
  chatFrame:SetParent(self:GetParent())
  chatFrame:ClearAllPoints()
  if Constants.Quiet then Constants.Quiet(chatFrame) end

  if chatFrame == _G.ChatFrame2 then
    self.state.isCombatLog = true
    self:SecureHook(chatFrame, "SetPoint", function ()
      self:PlaceCombatLog()
    end)
    self:PlaceCombatLog()

    if self.combatLogSubscription == nil then
      self.combatLogSubscription = Core:Subscribe(UPDATE_CONFIG, function (key)
        if key == "tabBarHeight" or key == "tabBarPosition" then
          self:PlaceCombatLog()
        end
      end)
    end
    return
  end

  self:SetHeight(self.config.height + self.config.overflowHeight)
  self:SetWidth(self.config.width)
  self:UpdateFramePosition()

  self:SetVerticalScroll(self.config.overflowHeight)

  if self.overlay == nil then
    self.overlay = CreateScrollOverlayFrame(self)

    self.overlay:SetScript("OnClickSnapFrame", function () self:SnapToBottom() end)
  end
  self.overlay:QuickHide()
  self.overlay:HideNewMessageAlert()

  self:SetScript("OnMouseWheel", function (_, delta)
    self:ScrollMessages(delta < 0 and 20 or -20)
  end)

  self:SetScript("OnShow", function ()
    self:FadeTop()
    if self.state.mouseOver and Core.db.profile.chatShowOnMouseOver then
      for _, message in ipairs(self.state.messages) do
        message:Show()
      end
    elseif not self.state.mouseOver then
      self:HideMessagesLater()
    end
  end)

  if not self.glassTopHooked then
    self.glassTopHooked = true
    hooksecurefunc(self, "SetVerticalScroll", function (_, value)
      self.glassScroll = value
      self:FadeTop()
    end)
  end

  self:EnableMouse(false)

  if self.slider == nil then
    self.slider = CreateFrame("Frame", nil, self)
    hooksecurefunc(self.slider, "SetHeight", function (_, height)
      self.glassSliderHeight = height
    end)
  end
  self.slider:SetHeight(self.config.height + self.config.overflowHeight)
  self.slider:SetWidth(self.config.width)
  self:SetScrollChild(self.slider)

  if self.slider.bg == nil then
    self.slider.bg = self.slider:CreateTexture(nil, "BACKGROUND")
  end
  self.slider.bg:SetAllPoints()
  self.slider.bg:SetColorTexture(0, 0, 1, 0)

  if self.messageFramePool == nil then
    self.messageFramePool = CreateMessageLinePool(self.slider)
  end

  self:SecureHook(chatFrame, "AddMessage", function (...)
    self:AddMessage(...)
  end)

  do
    local function Follow(method, action)
      if not chatFrame[method] or self:IsHooked(chatFrame, method) then return end
      self:SecureHook(chatFrame, method, function ()
        if self.state.detached or not self:IsVisible() then return end
        action()
        if not self.state.mouseOver then
          self:HideMessagesLater()
          if not self.state.scrollAtBottom then self.overlay:HideDelay(Core.db.profile.chatHoldTime) end
        end
      end)
    end
    local function Page() return math.max(20, self.config.height - 20) end
    Follow("ScrollToBottom", function () self:SnapToBottom() end)
    Follow("PageUp", function () self:ScrollMessages(-Page()) end)
    Follow("PageDown", function () self:ScrollMessages(Page()) end)
  end

  if chatFrame.TransformMessages and not self:IsHooked(chatFrame, "TransformMessages") then
    self:SecureHook(chatFrame, "TransformMessages", function () self:ShowHiddenMessages() end)
  end

  if chatFrame.RefreshDisplay then
    self:SecureHook(chatFrame, "RefreshDisplay", function ()
      self:DrawWindowSeparators()
    end)
  end

  self:SecureHook(chatFrame.historyBuffer, "PushBack", function (_, message)
    if self.state.fillingWindow then return end
    self.state.didBackfill = true
    self:BackFillMessage(nil, message.message, message.r, message.g, message.b)
  end)

  self:TakeOverChatFrame()

  if chatFrame == DEFAULT_CHAT_FRAME then
    for i = 1, chatFrame:GetNumMessages() do
        local text, r, g, b = chatFrame:GetMessageInfo(i);
        self:AddMessage(chatFrame, text, r, g, b);
      end
  end

  if self.subscriptions == nil then
    self.subscriptions = {
      Core:Subscribe(MOUSE_ENTER, function ()
        self.state.mouseOver = true

        if not self:IsShown() then return end

        self:FadeTop()

        if not self.state.scrollAtBottom then
          self.overlay:Show()
        end

        if self.leaveTimer then
          self.leaveTimer:Cancel()
          self.leaveTimer = nil
        end

        for _, message in ipairs(self.state.messages) do
          if Core.db.profile.chatShowOnMouseOver then
            message:Show()
          elseif message.hideTimer then
            message.hideTimer:Cancel()
          end
        end
      end),
      Core:Subscribe(MOUSE_LEAVE, function ()
        self.state.mouseOver = false

        if not self:IsShown() then return end

        self.overlay:HideDelay(Core.db.profile.chatHoldTime)

        self:HideMessagesLater()
      end),
      Core:Subscribe(UPDATE_CONFIG, function (key)
        if key == "messageFade" then
          for _, message in ipairs(self.state.messages) do
            if Core.db.profile.messageFade == false then
              message:Show()
            elseif not self.state.mouseOver then
              message:HideDelay(Core.db.profile.chatHoldTime)
            end
          end
        end

        if key == "topFade" or key == "messageFontSize" then
          self:FadeTop()
        end

        if key == "font" or key == "messageLeading" then
          self:ApplyGlassFont()
        end

        if self.state.detached and (key == "windowStyle" or key == "chatHoldTime" or key == "messageFade"
          or key == "chatFadeOutDuration" or key == "chatBackgroundOpacity"
          or key == "windowMessageBackground" or key == "messageBackgroundFull"
          or key == "messageLinePadding") then
          self:ApplyWindowStyle()
        end

        if self.state.isCombatLog == false then
          if (
            key == "font" or
            key == "messageFontSize" or
            key == "frameWidth" or
            key == "frameHeight" or
            key == "messageLeading" or
            key == "messageLinePadding" or
            key == "indentWordWrap" or
            key == "tabBarHeight" or
            key == "tabBarPosition"
          ) then
            self.config.height = Core.db.profile.frameHeight - Utils.TabBarHeight() - 5
            self:UpdateFramePosition()
            self.config.width = Core.db.profile.frameWidth

            self:SetHeight(self.config.height + self.config.overflowHeight)
            self:SetWidth(self.config.width)

            if not RELAYOUT_KEEPS_MESSAGES[key] then
              for _, message in ipairs(self.state.messages) do
                message:UpdateFrame()
              end
            end

            local contentHeight = 0
            for _, message in ipairs(self.state.messages) do
              contentHeight = contentHeight + message:LayoutHeight()
            end
            self.slider:SetHeight(self.config.height + self.config.overflowHeight + contentHeight)
            self.slider:SetWidth(self.config.width)

            self.state.scrollAtBottom = true
            self.state.unreadMessages = false
            self:UpdateScrollChildRect()
            self:SetVerticalScroll(GetScrollRange(self) + self.config.overflowHeight)
            self.overlay:Hide()
            self.overlay:HideNewMessageAlert()
          end

          if key == "chatBackgroundOpacity" or key == "messageBackgroundFull" then
            for _, message in ipairs(self.state.messages) do
              message:UpdateTextures()
            end
          end
        end
      end)
    }
  end
end

function SlidingMessageFrameMixin:TakeOverChatFrame()
  local chatFrame = self.chatFrame
  self.state.detached = false

  _G[chatFrame:GetName().."ButtonFrame"]:Hide()
  for _, texture in ipairs({ chatFrame.leftBg, chatFrame.centerBg, chatFrame.rightBg }) do
    if texture then texture:SetAlpha(0) end
  end
  if chatFrame.glassLineBgs then self:UpdateLineBackgrounds() end
  chatFrame:SetClampRectInsets(0,0,0,0)
  chatFrame:SetClampedToScreen(false)
  chatFrame:SetResizable(false)
  chatFrame:SetParent(self:GetParent())

  if not self:IsHooked(chatFrame, "SetPoint") then
    self:SecureHook(chatFrame, "SetPoint", function ()
      if not self.state.detached then
        self:PlaceChatFrame()
      end
    end)
  end
  self:PlaceChatFrame()

  if not self:IsHooked(chatFrame, "Show") then
    self:SecureHook(chatFrame, "Show", function ()
      if self.state.detached then return end
      if not self.state.embedHost then self:HideChatFrame() end
      self:Show()
    end)
  end

  if not self:IsHooked(chatFrame, "Hide") then
    self:SecureHook(chatFrame, "Hide", function ()
      if self.state.detached or self.hidingChatFrame then return end
      self:Hide()
    end)
  end

  chatFrame:Hide()
end

function SlidingMessageFrameMixin:UpdateFramePosition()
  local y = Utils.TabBarAtBottom() and 0 or -(Utils.TabBarHeight() + 5)
  self:SetPoint("TOPLEFT", 0, y)
end

local COMBAT_LOG_FILTER_HEIGHT = 27
local COMBAT_LOG_X = 10

function SlidingMessageFrameMixin:PlaceCombatLog()
  if self.positioning or self.state.detached then return end
  self.positioning = true
  local chatFrame = self.chatFrame
  pcall(function ()
    chatFrame:ClearAllPoints()
    local top, bottom = Utils.TabBarHeight() + COMBAT_LOG_FILTER_HEIGHT, 0
    if Utils.TabBarAtBottom() then
      top, bottom = COMBAT_LOG_FILTER_HEIGHT, Utils.TabBarHeight() + 5
    end
    chatFrame:SetPoint("TOPLEFT", self:GetParent(), "TOPLEFT", COMBAT_LOG_X, -top)
    chatFrame:SetPoint("BOTTOMRIGHT", self:GetParent(), "BOTTOMRIGHT", -COMBAT_LOG_X, bottom)
  end)
  self.positioning = false
end

function SlidingMessageFrameMixin:ReleaseCombatLog()
  local chatFrame = self.chatFrame
  self.state.detached = true
  local width, height = _G.GetChatWindowSavedDimensions(chatFrame:GetID())
  if not (width and height and width > 0 and height > 0) then
    width, height = chatFrame:GetSize()
  end
  if not (width and width > 0) then width = 430 end
  if not (height and height > 0) then height = 120 end
  chatFrame:SetSize(width, height)
  chatFrame:SetParent(_G.UIParent)
  chatFrame:SetClampedToScreen(true)
  chatFrame:SetResizable(true)
  _G[chatFrame:GetName().."ButtonFrame"]:Show()
  local chatButtons = Core:GetModule("UIManager").chatButtons
  local minimize = _G[chatFrame:GetName().."ButtonFrameMinimizeButton"]
  local resize = chatFrame.ResizeButton
  if chatButtons then
    local glass = self:UsesWindowStyle()
    if minimize then
      if glass then chatButtons:Restyle(minimize, "buttonMinimize") else chatButtons:Unstyle(minimize) end
    end
    if resize then
      if glass then chatButtons:Restyle(resize, "buttonResize", 16, 14) else chatButtons:Unstyle(resize) end
    end
  end
  chatFrame:Show()
  if not self.combatLogMoveHooked then
    self.combatLogMoveHooked = true
    local function Anchor()
      if not self.state.detached or chatFrame:GetNumPoints() > 0 then return end
      local x, y = _G.GetCursorPosition()
      local scale = _G.UIParent:GetEffectiveScale()
      chatFrame:SetPoint("TOPLEFT", _G.UIParent, "BOTTOMLEFT", x / scale - 20, y / scale)
    end
    self:SecureHook(chatFrame, "StartMoving", Anchor)
    self:SecureHook(chatFrame, "StopMovingOrSizing", Anchor)
  end
end

function SlidingMessageFrameMixin:TakeOverCombatLog()
  local chatFrame = self.chatFrame
  self.state.detached = false
  _G[chatFrame:GetName().."ButtonFrame"]:Hide()
  chatFrame:SetClampRectInsets(0,0,0,0)
  chatFrame:SetClampedToScreen(false)
  chatFrame:SetResizable(false)
  chatFrame:SetParent(self:GetParent())
  self:PlaceCombatLog()
end

function SlidingMessageFrameMixin:PlaceChatFrame()
  if self.positioning then return end
  self.positioning = true
  pcall(function ()
    local chatFrame, container = self.chatFrame, self:GetParent()
    local left, top = container:GetLeft(), container:GetTop()
    chatFrame:ClearAllPoints()
    local y = -45
    if self.state.embedHost then
      y = Utils.TabBarAtBottom() and 0 or -(Utils.TabBarHeight() + 5)
      chatFrame:SetSize(self.config.width, self.config.height)
    end
    if left and top then
      local scale = container:GetEffectiveScale() / chatFrame:GetEffectiveScale()
      chatFrame:SetPoint("TOPLEFT", _G.UIParent, "BOTTOMLEFT", left * scale, top * scale + y * scale)
    else
      chatFrame:SetPoint("TOPLEFT", container, "TOPLEFT", 0, y)
    end
  end)
  self.positioning = false
end

function SlidingMessageFrameMixin:UpdateEmbed()
  if not self.chatFrame or not self.state or self.state.isCombatLog or self.state.detached then return end
  local Details = _G.Details
  local embed = type(Details) == "table" and Details.chat_tab_embed
  local host = embed and embed.enabled and Details.chat_tab_embed_onframe == self.chatFrame and true or false
  if host == (self.state.embedHost or false) then return end
  self.state.embedHost = host
  self:PlaceChatFrame()
end

function SlidingMessageFrameMixin:HideChatFrame()
  self.hidingChatFrame = true
  pcall(self.chatFrame.Hide, self.chatFrame)
  self.hidingChatFrame = false
end

function SlidingMessageFrameMixin:ReleaseChatFrame(fontSize)
  local chatFrame = self.chatFrame

  self.state.detached = true

  chatFrame:SetParent(_G.UIParent)
  chatFrame:SetClampedToScreen(true)
  chatFrame:SetResizable(true)

  self:Hide()
  self:ApplyGlassFont(fontSize)
  for _, texture in ipairs({ chatFrame.leftBg, chatFrame.centerBg, chatFrame.rightBg }) do
    if texture then texture:SetAlpha(1) end
  end
  self:ApplyWindowStyle()
  self:DrawWindowSeparators()
end

function SlidingMessageFrameMixin:DrawWindowSeparators()
  local lines = self.chatFrame.visibleLines
  if not lines then return end
  local detached = self.state.detached
  for _, fontString in ipairs(lines) do
    local isSeparator = detached and fontString:IsShown()
      and Core.Components.SeparatorText(fontString:GetText()) ~= nil or false
    if isSeparator or fontString.glassSeparator then
      fontString.glassSeparator = isSeparator
      fontString:SetJustifyH(isSeparator and "CENTER" or "LEFT")
      Core.Components.DrawSeparatorLines(fontString, isSeparator)
      self:UpdateLineBackground(fontString)
    end
  end
end

local WINDOW_FADE_RATIO = 0.3
local WINDOW_BG_PAD_X = 10
local WINDOW_BG_PAD_Y = 4
local WINDOW_BG_STRENGTH = 1

local function WindowFade(chatFrame)
  return math.max(40, math.floor(chatFrame:GetWidth() * WINDOW_FADE_RATIO))
end

local WINDOW_BORDER = {
  "TopLeftTexture", "TopRightTexture", "BottomLeftTexture", "BottomRightTexture",
  "LeftTexture", "RightTexture", "TopTexture", "BottomTexture",
}

function SlidingMessageFrameMixin:UsesWindowStyle()
  return self.state.detached and Core.db.profile.windowStyle ~= false
end

function SlidingMessageFrameMixin:ApplyWindowStyle()
  local chatFrame = self.chatFrame
  local name = chatFrame:GetName()
  local glass = self:UsesWindowStyle()

  _G[name.."ButtonFrame"]:Show()

  local parts = {}
  for _, part in ipairs(WINDOW_BORDER) do
    table.insert(parts, name..part)
    table.insert(parts, name.."ButtonFrame"..part)
  end
  table.insert(parts, name.."ButtonFrameBackground")
  for _, part in ipairs(parts) do
    local texture = _G[part]
    if texture then
      if not self:IsHooked(texture, "SetAlpha") then
        self:SecureHook(texture, "SetAlpha", function (_, alpha)
          if self:UsesWindowStyle() and alpha ~= 0 then texture:SetAlpha(0) end
        end)
      end
      texture:SetAlpha(glass and 0 or 1)
    end
  end

  local chatButtons = Core:GetModule("UIManager").chatButtons
  local minimize = _G[name.."ButtonFrameMinimizeButton"]
  local resize = chatFrame.ResizeButton or _G[name.."ResizeButton"]
  if chatButtons then
    if minimize then
      if glass then chatButtons:Restyle(minimize, "buttonMinimize") else chatButtons:Unstyle(minimize) end
    end
    if resize then
      if glass then chatButtons:Restyle(resize, "buttonResize", 16, 14) else chatButtons:Unstyle(resize) end
    end
  end
  self:StyleScrollBar(glass, chatButtons)

  local background = _G[name.."Background"]
  if background then
    if chatFrame.leftBg == nil then
      local fade = WindowFade(chatFrame)
      Core.Components.GradientBackgroundMixin.SetGradientBackground(chatFrame, fade, fade, Colors.codGray, 0)
      for _, texture in ipairs({ chatFrame.leftBg, chatFrame.centerBg, chatFrame.rightBg }) do
        texture:SetDrawLayer("BACKGROUND", -8)
      end
      chatFrame.leftBg:ClearAllPoints()
      chatFrame.leftBg:SetPoint("TOPLEFT", chatFrame, "TOPLEFT", -WINDOW_BG_PAD_X, WINDOW_BG_PAD_Y)
      chatFrame.leftBg:SetPoint("BOTTOMLEFT", chatFrame, "BOTTOMLEFT", -WINDOW_BG_PAD_X, -WINDOW_BG_PAD_Y)
      chatFrame.rightBg:ClearAllPoints()
      chatFrame.rightBg:SetPoint("TOPRIGHT", chatFrame, "TOPRIGHT", WINDOW_BG_PAD_X, WINDOW_BG_PAD_Y)
      chatFrame.rightBg:SetPoint("BOTTOMRIGHT", chatFrame, "BOTTOMRIGHT", WINDOW_BG_PAD_X, -WINDOW_BG_PAD_Y)

      chatFrame:HookScript("OnSizeChanged", function ()
        if self:UsesWindowStyle() then
          self:ShowWindowBackground(self.windowBackgroundAlpha)
        end
      end)
    end

    if not self:IsHooked(background, "SetAlpha") then
      self:SecureHook(background, "SetAlpha", function (_, alpha)
        if not self:UsesWindowStyle() or self.settingBackground then return end
        self:ShowWindowBackground(alpha)
      end)
    end

    self:ShowWindowBackground(glass and background:GetAlpha() or nil)
  end

  self:HookLineBackgrounds()
  self:SpaceLines()
  self:UpdateLineBackgrounds()

  if glass then
    chatFrame:SetFading(Core.db.profile.messageFade ~= false)
    chatFrame:SetTimeVisible(Core.db.profile.chatHoldTime)
    chatFrame:SetFadeDuration(Core.db.profile.chatFadeOutDuration)
  end

  self:StyleMinimizedFrame()
end

local SCROLL_LINE_ALPHA = 0.15
local SCROLL_THUMB_WIDTH = 3
local SCROLL_SETTLE = 0.08

local function ScrollArt(smf, region, glass)
  if region.glassOwnArt then return end
  if not smf:IsHooked(region, "SetAlpha") then
    smf:SecureHook(region, "SetAlpha", function (_, alpha)
      if smf:UsesWindowStyle() and alpha ~= 0 then region:SetAlpha(0) end
    end)
  end
  region:SetAlpha(glass and 0 or 1)
end

function SlidingMessageFrameMixin:StyleScrollBar(glass, chatButtons)
  local chatFrame = self.chatFrame
  local scrollBar = chatFrame.ScrollBar
  local track = scrollBar and scrollBar.Track
  local thumb = track and track.Thumb

  if track then
    for _, region in ipairs({ track:GetRegions() }) do ScrollArt(self, region, glass) end
    if not track.glassLine then
      local line = track:CreateTexture(nil, "ARTWORK")
      line.glassOwnArt = true
      line:SetColorTexture(1, 1, 1, SCROLL_LINE_ALPHA)
      line:SetWidth(1)
      line:SetPoint("TOP", 0, -2)
      line:SetPoint("BOTTOM", 0, 2)
      track.glassLine = line
    end
    track.glassLine:SetShown(glass)
  end

  if thumb then
    for _, region in ipairs({ thumb:GetRegions() }) do ScrollArt(self, region, glass) end
    if not thumb.glassBar then
      local bar = (track or thumb):CreateTexture(nil, "OVERLAY")
      bar.glassOwnArt = true
      bar:SetColorTexture(1, 1, 1, 1)
      bar:SetWidth(SCROLL_THUMB_WIDTH)
      bar:SetPoint("TOP", thumb, "TOP", 0, -1)
      bar:SetPoint("BOTTOM", thumb, "BOTTOM", 0, 1)
      thumb.glassBar = bar
      if track then
        track:HookScript("OnUpdate", function ()
          if not bar:IsShown() then return end
          local trackTop, top, bottom = track:GetTop(), thumb:GetTop(), thumb:GetBottom()
          if not (trackTop and top and bottom) then return end
          top, bottom = top - trackTop, bottom - trackTop
          local now = GetTime()
          if top ~= bar.wantTop or bottom ~= bar.wantBottom then
            bar.wantTop, bar.wantBottom, bar.wantSince = top, bottom, now
          end
          if (top ~= bar.shownTop or bottom ~= bar.shownBottom)
            and (thumb:IsMouseOver() or now - bar.wantSince >= SCROLL_SETTLE) then
            bar.shownTop, bar.shownBottom = top, bottom
            bar:ClearAllPoints()
            bar:SetPoint("TOP", track, "TOP", 0, top - 1)
            bar:SetPoint("BOTTOM", track, "TOP", 0, bottom + 1)
          end
        end)
      end
      local function Color(hover)
        if hover then
          bar:SetVertexColor(1, 1, 1, 1)
        else
          bar:SetVertexColor(Colors.apache.r, Colors.apache.g, Colors.apache.b, 0.8)
        end
      end
      Color(false)
      thumb:HookScript("OnEnter", function () Color(true) end)
      thumb:HookScript("OnLeave", function () Color(false) end)
    end
    thumb.glassBar:SetShown(glass)
  end

  if chatButtons then
    local buttons = {
      { scrollBar and scrollBar.Back, "buttonScrollUp", 16, 12 },
      { scrollBar and scrollBar.Forward, "buttonScrollDown", 16, 12 },
      { chatFrame.ScrollToBottomButton, "buttonScrollBottom", 16, 14 },
    }
    for _, entry in ipairs(buttons) do
      local button = entry[1]
      if button then
        if glass then chatButtons:Restyle(button, entry[2], entry[3], entry[4]) else chatButtons:Unstyle(button) end
      end
    end
  end
end

local MINIMIZED_ART = { "Left", "Right", "Middle", "HighlightLeft", "HighlightRight", "HighlightMiddle" }

function SlidingMessageFrameMixin:StyleMinimizedFrame()
  local minFrame = self.chatFrame.minFrame
  if not minFrame then return end
  local glass = self:UsesWindowStyle()

  for _, key in ipairs(MINIMIZED_ART) do
    local texture = minFrame[key]
    if texture then
      if not self:IsHooked(texture, "SetAlpha") then
        self:SecureHook(texture, "SetAlpha", function (_, alpha)
          if self:UsesWindowStyle() and alpha ~= 0 then texture:SetAlpha(0) end
        end)
      end
      texture:SetAlpha(glass and 0 or 1)
    end
  end

  local GradientBackgroundMixin = Core.Components.GradientBackgroundMixin
  local opacity = glass and math.max(Core.db.profile.chatBackgroundOpacity * 0.8, 0.35) or 0
  GradientBackgroundMixin.SetGradientBackground(minFrame, 20, 60, Colors.codGray, opacity)

  if minFrame.glassFont == nil then
    minFrame.glassGameFont = minFrame:GetNormalFontObject()
    minFrame.glassFont = CreateFont(minFrame:GetName().."GonkGlassFont")
  end
  if glass then
    minFrame.glassFont:CopyFontObject(_G.GonkGlassChatDockFont)
    minFrame.glassFont:SetTextColor(Colors.apache.r, Colors.apache.g, Colors.apache.b)
    minFrame.glassFont:SetJustifyH("CENTER")
    minFrame:SetNormalFontObject(minFrame.glassFont)
  elseif minFrame.glassGameFont then
    minFrame:SetNormalFontObject(minFrame.glassGameFont)
  end

  local maximize = _G[minFrame:GetName().."MaximizeButton"]
  local chatButtons = Core:GetModule("UIManager").chatButtons
  if maximize and chatButtons then
    if glass then
      chatButtons:Restyle(maximize, "buttonMaximize")
    else
      chatButtons:Unstyle(maximize)
    end
  end
end

function SlidingMessageFrameMixin:ShowWindowBackground(alpha)
  local chatFrame = self.chatFrame
  local background = _G[chatFrame:GetName().."Background"]
  local fade = WindowFade(chatFrame)
  local strength = 0
  self.windowBackgroundAlpha = alpha
  if alpha then
    local maxAlpha = select(6, GetChatWindowInfo(chatFrame:GetID())) or 0.25
    strength = math.min(1, alpha / math.max(maxAlpha, 0.01))
  end

  if alpha then
    self.settingBackground = true
    background:SetAlpha(0)
    self.settingBackground = false
  end

  local opacity = Core.db.profile.chatBackgroundOpacity * WINDOW_BG_STRENGTH * strength
  if self:UsesLineBackgrounds() then opacity = 0 end
  Core.Components.GradientBackgroundMixin.SetGradientBackground(chatFrame, fade, fade, Colors.codGray, opacity)
end

local LINE_BG_LEFT, LINE_BG_RIGHT = 50, 250
local LinePad
local LINE_BG_FULL_EDGE = 12
local LINE_BG_PAD_X = Constants.TEXT_XPADDING

function SlidingMessageFrameMixin:UsesLineBackgrounds()
  return self:UsesWindowStyle() and Core.db.profile.windowMessageBackground == true
end

local function Readable(value)
  return value ~= nil and not (issecretvalue and issecretvalue(value))
end

local function LineBackgroundSizes(width)
  local left, right = LINE_BG_LEFT, LINE_BG_RIGHT
  if Core.db.profile.messageBackgroundFull then left, right = LINE_BG_FULL_EDGE, LINE_BG_FULL_EDGE end
  if left + right > width then
    local k = width / (left + right)
    left, right = left * k, right * k
  end
  return math.max(1, left), math.max(1, right)
end

function SlidingMessageFrameMixin:UpdateLineBackground(line)
  local backgrounds = self.chatFrame.glassLineBgs
  local bg = backgrounds and backgrounds[line]
  if not bg then return end
  local alpha = line:GetAlpha()
  local shown = self:UsesLineBackgrounds() and line:IsShown() and line.messageInfo ~= nil
    and not line.glassSeparator
    and Readable(alpha) and alpha > 0
  for _, texture in ipairs(bg.textures) do
    texture:SetShown(shown)
  end
  if not shown then return end
  local opacity = Core.db.profile.chatBackgroundOpacity * alpha
  if bg.drawn == opacity then return end
  bg.drawn = opacity
  local color = Colors.codGray
  bg.clear = bg.clear or CreateColor(color.r, color.g, color.b, 0)
  bg.full = bg.full or CreateColor(color.r, color.g, color.b, 0)
  bg.full:SetRGBA(color.r, color.g, color.b, opacity)
  bg.left:SetGradient("HORIZONTAL", bg.clear, bg.full)
  bg.right:SetGradient("HORIZONTAL", bg.full, bg.clear)
  bg.center:SetColorTexture(color.r, color.g, color.b, opacity)
end

local function NewLineBackground(smf, line)
  local chatFrame = smf.chatFrame
  local bg = { textures = {} }
  for _, key in ipairs({ "left", "center", "right" }) do
    local texture = chatFrame.glassLineBgHolder:CreateTexture(nil, "BACKGROUND")
    texture:SetColorTexture(1, 1, 1, 1)
    bg[key] = texture
    table.insert(bg.textures, texture)
  end
  bg.center:SetPoint("TOPLEFT", bg.left, "TOPRIGHT")
  bg.center:SetPoint("BOTTOMRIGHT", bg.right, "BOTTOMLEFT")
  chatFrame.glassLineBgs[line] = bg

  local function Follow() smf:UpdateLineBackground(line) end
  hooksecurefunc(line, "SetAlpha", Follow)
  hooksecurefunc(line, "SetShown", Follow)
  hooksecurefunc(line, "Show", Follow)
  hooksecurefunc(line, "Hide", Follow)
  return bg
end

function SlidingMessageFrameMixin:UpdateLineBackgrounds()
  local chatFrame = self.chatFrame
  local backgrounds = chatFrame.glassLineBgs
  if not backgrounds then
    if not self:UsesLineBackgrounds() then return end
    backgrounds = {}
    chatFrame.glassLineBgs = backgrounds
    local container = chatFrame.FontStringContainer or chatFrame
    local holder = CreateFrame("Frame", nil, chatFrame)
    holder:SetPoint("TOPLEFT", container, "TOPLEFT", -LINE_BG_PAD_X, 0)
    holder:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", LINE_BG_PAD_X, 0)
    holder:SetClipsChildren(true)
    holder:SetFrameLevel(math.max(0, container:GetFrameLevel() - 1))
    holder:EnableMouse(false)
    chatFrame.glassLineBgHolder = holder
  end

  local width = chatFrame:GetWidth()
  width = (Readable(width) and width or 300) + LINE_BG_PAD_X * 2
  local left, right = LineBackgroundSizes(width)

  if self:UsesLineBackgrounds() then
    for _, line in ipairs(chatFrame.visibleLines or {}) do
      local bg = backgrounds[line] or NewLineBackground(self, line)
      local spacing = line:GetSpacing()
      spacing = Readable(spacing) and spacing or 0
      local pad = chatFrame.glassLinesSpaced and LinePad(line) or 0
      bg.left:ClearAllPoints()
      bg.left:SetPoint("TOPLEFT", line, "TOPLEFT", -LINE_BG_PAD_X, pad)
      bg.left:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", -LINE_BG_PAD_X, -spacing - pad)
      bg.right:ClearAllPoints()
      bg.right:SetPoint("TOPRIGHT", line, "TOPRIGHT", LINE_BG_PAD_X, pad)
      bg.right:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", LINE_BG_PAD_X, -spacing - pad)
      bg.left:SetWidth(left)
      bg.right:SetWidth(right)
    end
  end
  for line, bg in pairs(backgrounds) do
    bg.drawn = nil
    self:UpdateLineBackground(line)
  end
end

LinePad = function (line)
  local height = line:GetLineHeight()
  if not Readable(height) then return 0 end
  return math.floor(height * (Core.db.profile.messageLinePadding or 0.25) + 0.5)
end

function SlidingMessageFrameMixin:SpaceLines()
  local chatFrame = self.chatFrame
  local lines = chatFrame.visibleLines
  if not lines or not lines[1] then return end
  if not self:UsesLineBackgrounds() then
    if chatFrame.glassLinesSpaced then
      chatFrame.glassLinesSpaced = nil
      if chatFrame.MarkLayoutDirty then chatFrame:MarkLayoutDirty() end
    end
    return
  end
  if not chatFrame.glassLinesSpaced and lines[1]:GetPoint(1) ~= "BOTTOMLEFT" then return end
  chatFrame.glassLinesSpaced = true
  local pad = LinePad(lines[1])
  for i, line in ipairs(lines) do
    local spacing = line:GetSpacing()
    if not Readable(spacing) then spacing = 0 end
    line:ClearAllPoints()
    if i == 1 then
      line:SetPoint("BOTTOMLEFT", chatFrame, "BOTTOMLEFT", 0, pad)
    else
      line:SetPoint("BOTTOMLEFT", lines[i - 1], "TOPLEFT", 0, spacing + pad * 2)
    end
  end
end

function SlidingMessageFrameMixin:HookLineBackgrounds()
  local chatFrame = self.chatFrame
  if chatFrame.glassLineHooks or not chatFrame.RefreshDisplay then return end
  chatFrame.glassLineHooks = true
  local function Update()
    if self:UsesLineBackgrounds() or chatFrame.glassLineBgs then self:UpdateLineBackgrounds() end
  end
  hooksecurefunc(chatFrame, "RefreshDisplay", Update)
  if chatFrame.RefreshLayout then
    hooksecurefunc(chatFrame, "RefreshLayout", function ()
      if self:UsesLineBackgrounds() or chatFrame.glassLinesSpaced then self:SpaceLines() end
      Update()
    end)
  end
end

function SlidingMessageFrameMixin:ApplyGlassFont(size)
  if not self.state.detached then return end

  local chatFrame = self.chatFrame
  size = size or select(2, chatFrame:GetFont())
  local font = Core:GetModule("Fonts"):Set(
    "GonkGlassWindowFont"..chatFrame:GetID(),
    LSM:Fetch(LSM.MediaType.FONT, Core.db.profile.font),
    size or Core.db.profile.messageFontSize,
    Core.db.profile.fontFlags
  )
  Core:GetModule("Fonts"):StyleLikeMessages(font)
  chatFrame:SetFontObject(font)
end

function SlidingMessageFrameMixin:HideMessagesLater()
  if Core.db.profile.messageFade == false then return end
  if self.leaveTimer then self.leaveTimer:Cancel() end
  self.hideUpTo = GetTime()
  if not self.hideMessagesCallback then
    self.hideMessagesCallback = function ()
      self.leaveTimer = nil
      if self.state.mouseOver then return end
      local upTo = self.hideUpTo or math.huge
      for _, message in ipairs(self.state.messages) do
        if message:IsShown() and (message.glassArrivedAt or 0) <= upTo then message:Hide() end
      end
    end
  end
  self.leaveTimer = C_Timer.NewTimer(Core.db.profile.chatHoldTime, self.hideMessagesCallback)
end

function SlidingMessageFrameMixin:CreateMessageFrame(frame, text, red, green, blue, messageId, holdTime)
  red = red or 1
  green = green or 1
  blue = blue or 1

  local message = self.messageFramePool:Acquire()

  message.raw = { text = text, r = red, g = green, b = blue }
  message.chatFrame = self.chatFrame

  message.text:SetTextColor(Constants.Tint(red, green, blue))
  message.glassTopAlpha = 1
  message.text:SetAlpha(1)
  local separator = Core.Components.SeparatorText(text)
  local shown = separator and separator:upper() or TP:ProcessText(text)
  message.glassTime = not separator and self.pendingTime or nil
  if message.glassTime then shown = TP:Timestamp(message.glassTime, text)..shown end
  message.text:SetText(shown)
  message:SetSeparator(separator ~= nil)

  message:UpdateFrame()

  return message
end

function SlidingMessageFrameMixin:ShowHiddenMessages()
  local chatFrame = self.chatFrame
  for _, message in ipairs(self.state.messages) do
    local old = message.raw and message.raw.text
    local id = Readable(old) and type(old) == "string" and old:match("|Hcensoredmessage:(%d+)")
    if id then
      local mark = "|Hreportcensoredmessage:"..id.."[|:]"
      for i = chatFrame:GetNumMessages(), 1, -1 do
        local text = chatFrame:GetMessageInfo(i)
        if Readable(text) and type(text) == "string" and text:find(mark) then
          local height = message:LayoutHeight()
          message.raw.text = text
          local shown = TP:ProcessText(text)
          if message.glassTime then shown = TP:Timestamp(message.glassTime, text)..shown end
          message.text:SetText(shown)
          message:UpdateFrame()
          local change = message:LayoutHeight() - height
          self.slider:SetHeight((self.glassSliderHeight or self.slider:GetHeight()) + change)
          if self.state.scrollAtBottom ~= false then
            self:SetVerticalScroll(GetScroll(self) + change)
          end
          message:Show()
          break
        end
      end
    end
  end
end

function SlidingMessageFrameMixin:ScrollMessages(amount)
  if amount > 0 and self.state.scrollAtBottom then
    for _, message in ipairs(self.state.messages) do
      message:Show()
    end
    return
  end

  if self.state.prevEasingHandle ~= nil then
    LibEasing:StopEasing(self.state.prevEasingHandle)
    self.state.prevEasingHandle = nil
  end

  local maxScroll = (
    self.state.scrollAtBottom and
    GetScrollRange(self) + self.config.overflowHeight
    or GetScrollRange(self)
  )
  local minScroll = self.config.height + self.config.overflowHeight
  local scrollValue

  if amount > 0 then
    scrollValue = math.min(GetScroll(self) + amount, maxScroll)
  else
    scrollValue = math.max(GetScroll(self) + amount, math.min(minScroll, maxScroll))
  end

  self:UpdateScrollChildRect()
  self:SetVerticalScroll(scrollValue)

  local wasAtBottom = self.state.scrollAtBottom
  self.state.scrollAtBottom = scrollValue == maxScroll
  if wasAtBottom ~= self.state.scrollAtBottom then self:FadeTop() end

  if self.state.scrollAtBottom then
    self:SetHeight(self.config.height + self.config.overflowHeight)
    self.overlay:Hide()
    self.overlay:HideNewMessageAlert()
    self.state.unreadMessages = false
  else
    self:SetHeight(self.config.height)
    self.overlay:Show()
  end

  for _, message in ipairs(self.state.messages) do
    message:Show()
  end
end

function SlidingMessageFrameMixin:SnapToBottom()
  for _, message in ipairs(self.state.messages) do
    message:Show()
  end
  if self.state.scrollAtBottom then return end
  self.state.scrollAtBottom = true
  self.state.unreadMessages = false
  self.overlay:Hide()
  self.overlay:HideNewMessageAlert()

  local startOffset = math.max(
    GetScrollRange(self) - self.config.height * 2,
    GetScroll(self)
  )
  local endOffset = GetScrollRange(self)

  if self.state.prevEasingHandle ~= nil then
    LibEasing:StopEasing(self.state.prevEasingHandle)
  end
  self.state.prevEasingHandle = LibEasing:Ease(
    function (offset) self:SetVerticalScroll(offset) end,
    startOffset,
    endOffset,
    0.3,
    LibEasing.OutCubic,
    function ()
      self:SetHeight(self.config.height + self.config.overflowHeight)
      self:FadeTop()
    end
  )
end

function SlidingMessageFrameMixin:AddMessage(...)
  local args = {...}
  if SpamFilter:IsSpam(args[2]) then return end
  if Whispers:HidesLine(args[1], args[2], args[6]) then return end
  args.glassTime = time()
  table.insert(self.state.incomingMessages, args)
  if self.glassTab and not self:IsShown() and not self.state.detached then
    self.glassTab:CountUnread()
  end
end

function SlidingMessageFrameMixin:BackFillMessage(...)
  local args = {...}
  if SpamFilter:IsSpam(args[2]) then return end
  table.insert(self.state.incomingScrollbackMessages, args)
end

function SlidingMessageFrameMixin:BackFillWindow(lines)
  self.state.fillingWindow = true
  pcall(function ()
    for _, line in ipairs(lines) do
      if not SpamFilter:IsSpam(line[1]) then
        self.chatFrame:BackFillMessage(line[1], line[2], line[3], line[4])
      end
    end
  end)
  self.state.fillingWindow = false
end

function SlidingMessageFrameMixin:BackFillMessageAt(savedTime, ...)
  local args = {...}
  if SpamFilter:IsSpam(args[2]) then return end
  args.glassTime = savedTime
  table.insert(self.state.incomingScrollbackMessages, args)
end

local function TakeQueue(state, key)
  local queue = state[key]
  local spareKey = key.."Spare"
  state[key] = state[spareKey] or {}
  state[spareKey] = queue
  return queue
end

local reported = false
local function Report(err)
  if reported then return end
  reported = true
  local handler = _G.geterrorhandler and _G.geterrorhandler()
  if handler then handler(err) end
end

function SlidingMessageFrameMixin:OnFrame()
  if #self.state.incomingMessages > 0 then
    local incoming = TakeQueue(self.state, "incomingMessages")
    local ok, err = pcall(self.Update, self, incoming, false)
    wipe(incoming)
    if not ok then Report(err) end
  end

  if #self.state.incomingScrollbackMessages > 0 then
    local incoming = TakeQueue(self.state, "incomingScrollbackMessages")
    local ok, err = pcall(self.Update, self, incoming, true)
    wipe(incoming)
    if not ok then Report(err) end
  end
end

local HISTORY_LIMIT = 128

function SlidingMessageFrameMixin:Update(incoming, reverse)
  local newMessages = {}

  for _, message in ipairs(incoming) do
    self.pendingTime = message.glassTime
    local ok, messageFrame = pcall(self.CreateMessageFrame, self, unpack(message))
    self.pendingTime = nil
    if not ok then
      Report(messageFrame)
    else
      messageFrame:SetPoint("BOTTOMLEFT")

      if reverse then
        if self.state.tail then
          messageFrame:ClearAllPoints()
          local anchor, x, y = self.state.tail:TopAnchor()
          messageFrame:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", x, y)
        end
      else
        if self.state.head then
          self.state.head:ClearAllPoints()
          local anchor, x, y = messageFrame:TopAnchor()
          self.state.head:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", x, y)
        end
      end

      if self.state.tail == nil then
        self.state.tail = messageFrame
      end

      if self.state.head == nil then
        self.state.head = messageFrame
      end

      if reverse then
        self.state.tail = messageFrame
      else
        self.state.head = messageFrame
      end

      table.insert(newMessages, messageFrame)
    end
  end

  local offset = 0
  for _, message in ipairs(newMessages) do
    offset = offset + message:LayoutHeight()
  end

  local messages = self.state.messages
  local count = #newMessages
  local removed = 0
  for i = 1, #messages + count - HISTORY_LIMIT do
    local message
    if reverse then
      message = i <= count and newMessages[count + 1 - i] or messages[i - count]
    else
      message = messages[i] or newMessages[i - #messages]
    end
    removed = removed + message:LayoutHeight()
  end

  local newHeight = self.slider:GetHeight() + offset - removed
  self.slider:SetHeight(newHeight)

  if self.state.scrollAtBottom then
    if self.state.prevEasingHandle ~= nil then
      LibEasing:StopEasing(self.state.prevEasingHandle)
    end

    self:SetHeight(self.config.height + self.config.overflowHeight)

    local startOffset = GetScroll(self) - removed
    if removed > 0 then self:SetVerticalScroll(startOffset) end
    local endOffset = newHeight - self:GetHeight() + self.config.overflowHeight

    if Core.db.profile.chatSlideInDuration > 0 then
      self.state.prevEasingHandle = LibEasing:Ease(
        function (n) self:SetVerticalScroll(n) end,
        startOffset,
        endOffset,
        Core.db.profile.chatSlideInDuration,
        LibEasing.OutCubic
      )
    else
      self:SetVerticalScroll(endOffset)
    end
  else
    if removed > 0 then
      self:UpdateScrollChildRect()
      self:SetVerticalScroll(math.max(
        GetScroll(self) - removed, self.config.height + self.config.overflowHeight))
    end

    self.state.unreadMessages = true
    self.overlay:Show()
    self.overlay:ShowNewMessageAlert()
    if not self.state.mouseOver then
      self.overlay:HideDelay(Core.db.profile.chatHoldTime)
    end
  end

  local now = GetTime()
  for _, message in ipairs(newMessages) do
    message:Show()
    message.glassArrivedAt = now
    if not self.state.mouseOver then
      FadeOutLater(message)
    end
    if reverse then
      table.insert(self.state.messages, 1, message)
    else
      table.insert(self.state.messages, message)
    end
  end

  if #self.state.messages > HISTORY_LIMIT then
    while #self.state.messages > HISTORY_LIMIT do
      self.messageFramePool:Release(table.remove(self.state.messages, 1))
    end
    self.state.tail = self.state.messages[1]
  end

  self:FadeTop()
end

local TOP_FADE_LINES = 4
local TOP_FADE_SHARE = 0.25
local TOP_FADE_LINE_HEIGHT = 1.75
local TOP_FADE_LONG = 1

function SlidingMessageFrameMixin:FadeTop()
  if self.state.isCombatLog then return end
  local messages = self.state.messages
  local on = Core.db.profile.topFade ~= false and not self.state.detached
    and self.state.scrollAtBottom ~= false
  local sliderHeight = on and self.slider and (self.glassSliderHeight or self.slider:GetHeight())
  if not (sliderHeight and Readable(sliderHeight)) then on = false end
  local row = (Core.db.profile.messageFontSize or 12) * TOP_FADE_LINE_HEIGHT
  local zone = math.max(row, math.min(row * TOP_FADE_LINES, (self.config.height or 0) * TOP_FADE_SHARE))
  local edge = on and (self.glassScroll or GetScroll(self)) or 0

  local below = 0
  for i = #messages, 1, -1 do
    local message = messages[i]
    local alpha = 1
    message:SetTopMask(on and self or nil, zone)
    if on then
      local height = message:LayoutHeight()
      local bottom = sliderHeight - below
      below = below + height
      if bottom <= edge then
        message:SetTopAlpha(0)
        break
      end
      local depth = bottom - height + math.min(height / 2, row * TOP_FADE_LONG) - edge
      if depth < zone then
        local t = math.max(0, depth / zone)
        alpha = t * t * (3 - 2 * t)
      end
    end
    message:SetTopAlpha(alpha)
  end
end

local function CreateSlidingMessageFrame(name, parent, chatFrame)
  local frame = CreateFrame("ScrollFrame", name, parent)
  local object = Mixin(frame, SlidingMessageFrameMixin)
  AceHook:Embed(object)

  if chatFrame then
    object:Init(chatFrame)
  end
  object:Hide()
  return object
end

local function CreateSlidingMessageFramePool(parent)
  return CreateObjectPool(
    function () return CreateSlidingMessageFrame(nil, parent) end,
    function (_, smf)
      smf:Hide()

      if smf.chatFrame then
        smf:Unhook(smf.chatFrame, "SetPoint")
        smf:Unhook(smf.chatFrame, "AddMessage")
        smf:Unhook(smf.chatFrame, "Show")
        smf:Unhook(smf.chatFrame, "Hide")
        smf:Unhook(smf.chatFrame, "RefreshDisplay")
        if smf:IsHooked(smf.chatFrame, "TransformMessages") then smf:Unhook(smf.chatFrame, "TransformMessages") end
        for _, method in ipairs({ "ScrollToBottom", "PageUp", "PageDown" }) do
          smf:Unhook(smf.chatFrame, method)
        end
        if smf.chatFrame.historyBuffer then
          smf:Unhook(smf.chatFrame.historyBuffer, "PushBack")
        end
      end

      if smf.leaveTimer then
        smf.leaveTimer:Cancel()
        smf.leaveTimer = nil
      end

      if smf.state ~= nil then
        smf.state.detached = false
        smf.state.head = nil
        smf.state.tail = nil
        smf.state.messages = {}
        smf.state.incomingMessages = {}
        smf.state.incomingScrollbackMessages = {}
      end

      if smf.messageFramePool ~= nil then
        smf.messageFramePool:ReleaseAll()
      end
    end
  )
end

Core.Components.CreateSlidingMessageFrame = CreateSlidingMessageFrame
Core.Components.CreateSlidingMessageFramePool = CreateSlidingMessageFramePool
