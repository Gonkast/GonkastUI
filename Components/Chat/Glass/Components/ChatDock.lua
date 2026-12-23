local Core, Constants, Utils = unpack(select(2, ...).Chat)

local AceHook = Core.Libs.AceHook

local Colors = Constants.COLORS

local MOUSE_ENTER = Constants.EVENTS.MOUSE_ENTER
local MOUSE_LEAVE = Constants.EVENTS.MOUSE_LEAVE
local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

local Mixin = Mixin
local GeneralDockManager = GeneralDockManager

local ChatDockMixin = {}

function ChatDockMixin:Init(parent)
  self.state = {
    mouseOver = false
  }

  self:SetWidth(Core.db.profile.frameWidth)
  self.container = parent
  self:UpdatePosition()
  self:SetFadeInDuration(0.6)
  self:SetFadeOutDuration(0.6)

  self:AnchorScrollFrame()

  self:UpdateHeight()
  self:UpdateBackground()

  if _G.FCFDock_UpdateTabs and not self:IsHooked("FCFDock_UpdateTabs") then
    self.glassTabsChanged = true
    local function TabsChanged(dock)
      if dock == self then self.glassTabsChanged = true end
    end
    for _, name in ipairs({ "FCFDock_SetDirty", "FCFDock_AddChatFrame", "FCFDock_RemoveChatFrame",
      "FCFDock_SelectWindow", "FCFDock_OnPrimarySizeChanged" }) do
      if _G[name] and not self:IsHooked(name) then
        self:SecureHook(name, TabsChanged)
      end
    end

    self:SecureHook("FCFDock_UpdateTabs", function (dock, forceUpdate)
      if dock == self and (forceUpdate or self.glassTabsChanged) then
        self.glassTabsChanged = false
        self:AnchorScrollFrame()
        for _, chatFrame in ipairs(self.DOCKED_CHAT_FRAMES or {}) do
          local tab = _G[chatFrame:GetName().."Tab"]
          if tab and tab.UpdateLayout then
            tab:UpdateLayout()
          end
        end
        self:UpdateOverflow()
        self:UpdateAlignment()
      end
    end)
  end
  self:UpdateAlignment()

  if not self:IsHooked(self.scrollFrame, "SetHorizontalScroll") then
    self:SecureHook(self.scrollFrame, "SetHorizontalScroll", function (_, offset)
      if self.tabsOverflow == false and offset ~= 0 and not self.resettingScroll then
        self.resettingScroll = true
        self.scrollFrame:SetHorizontalScroll(0)
        self.resettingScroll = false
      end
    end)
  end

  if Core.db.profile.tabBarFade == false then
    self:QuickShow()
  else
    self:QuickHide()
  end

  if self.subscriptions == nil then
    self.subscriptions = {
      Core:Subscribe(MOUSE_ENTER, function ()
        self.state.mouseOver = true
        self:Show()
      end),
      Core:Subscribe(MOUSE_LEAVE, function ()
        self.state.mouseOver = false

        if Core.db.profile.tabBarFade == false then return end

        if Core.db.profile.chatShowOnMouseOver then
          self:HideDelay(Core.db.profile.chatHoldTime)
        else
          self:Hide()
        end
      end),
      Core:Subscribe(UPDATE_CONFIG, function (key)
        if key == "frameWidth" then
          self:SetWidth(Core.db.profile.frameWidth)
          self:UpdateBackground()
          self:UpdateAlignment()
        end

        if key == "tabAlign" then
          self:UpdateAlignment()
        end

        if key == "tabBarHeight" then
          self:UpdateHeight()
        end

        if key == "tabBarOpacity" or key == "tabBarBackgroundFull" then
          self:UpdateBackground()
        end

        if key == "tabBarFade" then
          if Core.db.profile.tabBarFade == false then
            self:Show()
          elseif not self.state.mouseOver then
            self:HideDelay(Core.db.profile.chatHoldTime)
          end
        end

        if key == "tabBarPosition" or key == "tabBarOffsetX" or key == "tabBarOffsetY" then
          self:UpdatePosition()
        end
      end)
    }
  end
end

function ChatDockMixin:AnchorScrollFrame()
  local last = _G.ChatFrame1Tab
  for _, chatFrame in ipairs(self.DOCKED_CHAT_FRAMES or {}) do
    if chatFrame.isStaticDocked and chatFrame.isDocked ~= false then
      last = _G[chatFrame:GetName().."Tab"] or last
    end
  end
  if last and last ~= self.glassScrollAnchor then
    self.glassScrollAnchor = last
    self.scrollFrame:SetPoint("TOPLEFT", last, "TOPRIGHT")
  end
end

function ChatDockMixin:UpdatePosition()
  local x = Core.db.profile.tabBarOffsetX or 0
  local y = Core.db.profile.tabBarOffsetY or 0
  self:ClearAllPoints()
  if Utils.TabBarAtBottom() then
    self:SetPoint("BOTTOMLEFT", self.container, "BOTTOMLEFT", x, y)
  else
    self:SetPoint("TOPLEFT", self.container, "TOPLEFT", x, y)
  end
end

local ALIGN_SLACK = 2

function ChatDockMixin:UpdateAlignment()
  local frames = self.DOCKED_CHAT_FRAMES
  if not frames or not frames[1] then return end

  local first = _G[frames[1]:GetName().."Tab"]
  if not first or first:GetNumPoints() == 0 then return end

  local point, relativeTo, relativePoint, _, y = first:GetPoint(1)
  if relativeTo ~= self then return end

  local tabsWidth = 0
  for _, chatFrame in ipairs(frames) do
    local tab = _G[chatFrame:GetName().."Tab"]
    if tab and tab:IsShown() then
      tabsWidth = tabsWidth + tab:GetWidth() + 1
    end
  end

  local free = math.max(0, self:GetWidth() - tabsWidth - 2)
  local x = Constants.TabInset
  if Core.db.profile.tabAlign == "center" then
    x = math.floor(free / 2)
  elseif Core.db.profile.tabAlign == "right" then
    x = math.floor(free)
  end

  local _, _, _, currentX = first:GetPoint(1)
  if currentX and math.abs(currentX - x) <= ALIGN_SLACK then return end
  first:SetPoint(point, relativeTo, relativePoint, x, y)
end

local MIN_TAB_WIDTH = 50

local function ShareRoom(widths, room)
  table.sort(widths)
  local left = #widths
  for _, width in ipairs(widths) do
    local share = room / left
    if width > share then
      return math.floor(share)
    end
    room = room - width
    left = left - 1
  end
  return nil
end

local function Sum(widths)
  local total = 0
  for _, width in ipairs(widths) do
    total = total + width
  end
  return total
end

function ChatDockMixin:TabLayout()
  local scrollChild = self.scrollFrame and self.scrollFrame.child
  local padding = Utils.TabPadding()
  local SHRUNK_PADDING = Constants.TAB_SHRUNK_PADDING
  local fixedWidth = 0
  local tabs = {}
  local count = 0

  for _, chatFrame in ipairs(self.DOCKED_CHAT_FRAMES or {}) do
    local tab = _G[chatFrame:GetName().."Tab"]
    if tab then
      count = count + 1
      local text = tab.FullTextWidth and tab:FullTextWidth() or tab:GetWidth() - padding * 2
      local bnet = tab.IsBattleNetWhisper and tab:IsBattleNetWhisper()
      if tab:GetParent() ~= scrollChild or bnet then
        local real = tab:IsShown() and tab:GetWidth() or 0
        if issecretvalue and issecretvalue(real) then real = 0 end
        fixedWidth = fixedWidth + math.max(text + padding * 2, real)
      else
        local icon = tab.conversationIcon
        local iconWidth = icon and icon:IsShown() and icon:GetWidth() or 0
        local full = text + padding * 2
        local compact = math.min(full, text + SHRUNK_PADDING * 2 + iconWidth)
        table.insert(tabs, { tab, full, compact, chatFrame.isTemporary })
      end
    end
  end

  local room = self:GetWidth() - fixedWidth - count - Constants.TabInset
  local widths = {}

  local fullSum, compactSum, chatCompactSum = 0, 0, 0
  local chatMinSum, whisperMinSum = 0, 0
  for _, entry in ipairs(tabs) do
    fullSum = fullSum + entry[2]
    compactSum = compactSum + entry[3]
    local smallest = math.min(entry[3], MIN_TAB_WIDTH)
    if entry[4] then
      whisperMinSum = whisperMinSum + smallest
    else
      chatCompactSum = chatCompactSum + entry[3]
      chatMinSum = chatMinSum + smallest
    end
  end

  if fullSum <= room then
    return false, widths
  end

  if compactSum <= room then
    local extra = (room - compactSum) / #tabs
    for _, entry in ipairs(tabs) do
      widths[entry[1]] = math.floor(math.min(entry[2], entry[3] + extra))
    end
    return false, widths
  end

  local function Shrink(isWhisper, groupRoom)
    local list = {}
    for _, entry in ipairs(tabs) do
      if (entry[4] and true or false) == isWhisper then
        table.insert(list, entry[3])
      end
    end
    local cap = ShareRoom(list, groupRoom)
    for _, entry in ipairs(tabs) do
      if (entry[4] and true or false) == isWhisper then
        widths[entry[1]] = cap and math.min(entry[3], cap) or entry[3]
      end
    end
  end

  if chatCompactSum + whisperMinSum <= room then
    Shrink(false, chatCompactSum)
    Shrink(true, room - chatCompactSum)
    return false, widths
  end

  local chatsRoom = room - whisperMinSum
  if chatMinSum <= chatsRoom then
    Shrink(true, whisperMinSum)
    Shrink(false, chatsRoom)
    return false, widths
  end

  return true, widths
end

function ChatDockMixin:DynamicTabWidth(tab)
  local scrollChild = self.scrollFrame and self.scrollFrame.child
  if not scrollChild or tab:GetParent() ~= scrollChild then return nil end

  local overflow, widths = self:TabLayout()
  if overflow then
    return self.scrollFrame.dynTabSize, true
  end
  return widths[tab]
end

function ChatDockMixin:UpdateOverflow()
  local overflow = self:TabLayout()
  self.tabsOverflow = overflow
  if overflow then return end

  if self.overflowButton and self.overflowButton:IsShown() then
    self.overflowButton:Hide()
    self.scrollFrame:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, -1)
  end
  if self.scrollFrame:GetHorizontalScroll() ~= 0 then
    self.scrollFrame:SetHorizontalScroll(0)
  end
end

function ChatDockMixin:UpdateHeight()
  local height = Utils.TabBarHeight()
  self:SetHeight(height)
  self.scrollFrame:SetHeight(height)
  self.scrollFrame.child:SetHeight(height)
end

local FULL_BG_EDGE = 12

function ChatDockMixin:UpdateBackground()
  local left, right = 50, 250
  if Core.db.profile.tabBarBackgroundFull then left, right = FULL_BG_EDGE, FULL_BG_EDGE end
  self:SetGradientBackground(left, right, Colors.black, Core.db.profile.tabBarOpacity or 0.4)
end

local isCreated = false

Core.Components.CreateChatDock = function (parent)
  if isCreated then
    error("ChatDock already exists. Only one ChatDock can exist at a time.")
  end

  local FadingFrameMixin = Core.Components.FadingFrameMixin
  local GradientBackgroundMixin = Core.Components.GradientBackgroundMixin

  isCreated = true
  local object = Mixin(GeneralDockManager, FadingFrameMixin, GradientBackgroundMixin, ChatDockMixin)
  AceHook:Embed(object)
  object.HookScript = nil
  FadingFrameMixin.Init(object)
  GradientBackgroundMixin.Init(object)
  ChatDockMixin.Init(object, parent)
  return object
end
