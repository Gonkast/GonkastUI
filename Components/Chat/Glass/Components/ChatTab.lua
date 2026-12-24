local Core, Constants, Utils = unpack(select(2, ...).Chat)

local AceHook = Core.Libs.AceHook

local UnlockMover = Constants.ACTIONS.UnlockMover

local Colors = Constants.COLORS

local ALLY_ATLAS = "friendslist-recentallies-yellow"
local ALLY_ICON_FILE = "Interface\\AddOns\\GonkastUI\\Components\\Chat\\Glass\\Assets\\allyIcon"

local BNET_TAB_NAME_WIDTH = 100

local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

local DEFAULT_CHAT_FRAME = DEFAULT_CHAT_FRAME
local ChatTypeInfo = ChatTypeInfo
local FCF_StopAlertFlash = FCF_StopAlertFlash
local CreateColor = CreateColor
local CreateFrame = CreateFrame
local GetPhysicalScreenSize = GetPhysicalScreenSize
local GetCursorPosition = GetCursorPosition
local GetTime = GetTime
local UnitClass = UnitClass
local Mixin = Mixin
local UNLOCK_WINDOW = UNLOCK_WINDOW

local tabTexs = {
  "Left", "Middle", "Right",
  "ActiveLeft", "ActiveMiddle", "ActiveRight",
  "HighlightLeft", "HighlightMiddle", "HighlightRight"
}

local ASSETS = "Interface\\AddOns\\GonkastUI\\Components\\Chat\\Glass\\Assets\\Tabs\\"

local ChatTabMixin = {}

local hoverTime, hoverValue
local function TabsHovered()
  local now = GetTime()
  if now == hoverTime then return hoverValue end
  hoverTime = now
  local ui = Core:GetModule("UIManager", true)
  local container = ui and ui.container
  local value = container and container.state and container.state.mouseOver or false
  if not value then
    local dock = _G.GeneralDockManager
    local left, right = dock and dock:GetLeft(), dock and dock:GetRight()
    local top, bottom = dock and dock:GetTop(), dock and dock:GetBottom()
    if left and right and top and bottom then
      local x, y = GetCursorPosition()
      local scale = dock:GetEffectiveScale()
      x, y = x / scale, y / scale
      value = x >= left and x <= right and y >= bottom and y <= top
    end
  end
  hoverValue = value
  return value
end

local LINE_GLOW_HEIGHT = 12
local LINE_GLOW_SPREAD = 6
local LINE_GLOW_ALPHA = 0.35

local GLOW_SATURATION = 2.5
local SKY_BLUE = 0.5
local function GlowColor(color)
  local r, g, b = color.r, color.g, color.b
  local top = math.max(r, g, b)
  local function push(c) return math.max(0, top - (top - c) * GLOW_SATURATION) end
  r, g, b = push(r), push(g), push(b)
  if b == top and b > g and math.abs(r - g) < 0.1 then
    g = g + (b - g) * SKY_BLUE
  end
  return r, g, b
end

local function InkShift(tab)
  local height = tab.Text:GetStringHeight()
  if not height or (issecretvalue and issecretvalue(height)) or height <= 0 then
    height = Core.db.profile.tabFontSize or 12
  end
  return height * 0.22
end

local function Readable(value)
  if issecretvalue and issecretvalue(value) then return nil end
  return value
end

function ChatTabMixin:Init(slidingMessageFrame)
  self.slidingMessageFrame = slidingMessageFrame
  slidingMessageFrame.glassTab = self
  self.unread = 0
  self:UpdateUnread()
  self.chatFrame = slidingMessageFrame.chatFrame

  if self.classicTextures == nil then
    self.classicTextures = {}
    for _, texName in ipairs(tabTexs) do
      local texture = self[texName]
      self.classicTextures[texName] = { atlas = texture.GetAtlas and texture:GetAtlas(), file = texture:GetTexture() }
    end
  end
  for _, texName in ipairs(tabTexs) do
    self[texName]:SetTexture(nil)
  end
  self.classicShown = false

  self:SetNormalFontObject("GonkGlassChatDockFont")
  self:UpdateLayout()

  local function Adjust(fn)
    if self.adjusting then return end
    self.adjusting = true
    pcall(fn)
    self.adjusting = false
  end
  self.applyWidth = self.applyWidth or function () self:SetWidth(self.glassWidth) end
  self.applyTextColor = self.applyTextColor or function ()
    self.Text:SetTextColor(self.glassTextR, self.glassTextG, self.glassTextB)
  end

  if not self:IsHooked(self, "SetAlpha") then
    local function Solid() self:SetAlpha(1) end
    local function KeepFade() self:SetAlpha(self.glassAlpha) end
    self:SecureHook(self, "SetAlpha", function (_, alpha)
      if self:IsSeparate() then
        if self.glassAlpha and math.abs(alpha - self.glassAlpha) > 0.001 then Adjust(KeepFade) end
        return
      end
      if alpha ~= 1 and TabsHovered() then
        Adjust(Solid)
      elseif self.glassAlpha and math.abs(alpha - self.glassAlpha) > 0.001 then
        Adjust(KeepFade)
      end
    end)
  end

  if not self:IsHooked(self, "SetWidth") then
    self:SecureHook(self, "SetWidth", function ()
      local padding = Utils.TabPadding()
      local width = self:FitText() + padding * 2

      local dock = _G.GeneralDockManager
      local shrunkWidth, exact
      if dock.DynamicTabWidth then
        shrunkWidth, exact = dock:DynamicTabWidth(self)
      end
      local textLeft = padding
      if shrunkWidth and (exact or shrunkWidth < width) then
        local minPadding = Constants.TAB_SHRUNK_PADDING
        local icon = self.conversationIcon
        local iconWidth = icon and icon:IsShown() and icon:GetWidth() or 0
        local spare = shrunkWidth - (width - padding * 2) - iconWidth
        textLeft = iconWidth + math.max(minPadding, math.min(padding, spare / 2))
        self.Text:SetWidth(math.max(1, shrunkWidth - textLeft - minPadding))
        width = shrunkWidth
      end
      textLeft = textLeft + InkShift(self)
      if self.textLeft ~= textLeft then
        self.textLeft = textLeft
        self.Text:ClearAllPoints()
        self.Text:SetPoint("LEFT", self, "LEFT", textLeft, 0)
      end

      local current = Readable(self:GetWidth())
      if not current or math.abs(current - width) > 0.5 then
        self.glassWidth = width
        Adjust(self.applyWidth)
      end
      if dock.UpdateAlignment then
        dock:UpdateOverflow()
        dock:UpdateAlignment()
      end
    end)
  end

  if not self:IsHooked(self, "SetText") then
    local swapping = false
    local function SwapIcon()
      if swapping then return end
      local text = self:GetText()
      local swapped = Core:GetModule("TextProcessing"):AllyIconInTabName(text)
      if swapped ~= text then
        swapping = true
        self:SetText(swapped)
        swapping = false
      end
    end
    self:SecureHook(self, "SetText", SwapIcon)
    SwapIcon()
  end

  local icon = self.conversationIcon
  if icon and not self:IsHooked(icon, "SetAtlas") then
    local swappingIcon = false
    local function Gold()
      swappingIcon = true
      icon:SetVertexColor(Colors.apache.r, Colors.apache.g, Colors.apache.b)
      swappingIcon = false
    end
    local function SwapConversationIcon(_, atlas)
      if atlas == ALLY_ATLAS then
        swappingIcon = true
        icon:SetTexture(ALLY_ICON_FILE)
        icon:SetTexCoord(0, 1, 0, 1)
        swappingIcon = false
        icon.glassAlly = true
        Gold()
      end
    end
    self:SecureHook(icon, "SetAtlas", SwapConversationIcon)
    self:SecureHook(icon, "SetTexture", function ()
      if not swappingIcon then icon.glassAlly = false end
    end)
    self:SecureHook(icon, "SetVertexColor", function ()
      if icon.glassAlly and not swappingIcon then Gold() end
    end)
    if icon.GetAtlas then SwapConversationIcon(icon, icon:GetAtlas()) end
  end

  if not self:IsHooked(self.Text, "SetPoint") then
    local function PlaceText()
      self.Text:ClearAllPoints()
      self.Text:SetPoint("LEFT", self, "LEFT", self.textLeft or Utils.TabPadding(), 0)
    end
    self:SecureHook(self.Text, "SetPoint", function (_, point, relativeTo, _, x, y)
      if point == "LEFT" and (relativeTo == nil or relativeTo == self) and y == 0
        and x == (self.textLeft or Utils.TabPadding()) then
        return
      end
      Adjust(PlaceText)
    end)
  end

  if not self:IsHooked(self.Text, "SetTextColor") then
    self:SecureHook(self.Text, "SetTextColor", function ()
      local r, g, b = self:DesiredTextColor()
      if r then
        self.glassTextR, self.glassTextG, self.glassTextB = r, g, b
        Adjust(self.applyTextColor)
      end
    end)
  end

  self.glow:SetTexture(nil)

  if not self:IsHooked(self.glow, "Show") then
    self:SecureHook(self.glow, "Show", function ()
      local chatFrame = self.chatFrame
      local openWindow = chatFrame and not chatFrame.isDocked and chatFrame:IsVisible()
      if self.slidingMessageFrame:IsVisible() or openWindow then
        self.glow:Hide()
        return
      end

      local color = self.glowColor
      if color then
        Adjust(function () self.glow:SetAlpha(0) end)
        self:ShowAlert(color)
      else
        self.glow:SetDesaturated(false)
      end
    end)
  end

  if not self:IsHooked(self.glow, "Hide") then
    self:SecureHook(self.glow, "Hide", function ()
      self:HideAlert()
    end)
  end

  if not self:IsHooked(self.glow, "SetAlpha") then
    local function HideGlow() self.glow:SetAlpha(0) end
    self:SecureHook(self.glow, "SetAlpha", function (_, alpha)
      if self.glowColor and self.glow:IsShown() and alpha ~= 0 then
        Adjust(HideGlow)
      end
    end)
  end

  if not self.glassClickHooked then
    self.glassClickHooked = true
    getmetatable(self).__index.HookScript(self, "OnClick", function ()
      FCF_StopAlertFlash(self.chatFrame)
    end)
  end

  if self.chatFrame == DEFAULT_CHAT_FRAME then
    self:RegisterForDrag()
  end

  if self.chatFrame == DEFAULT_CHAT_FRAME then
    _G.Menu.ModifyMenu("MENU_FCF_TAB", function (owner, rootDescription)
      if owner == self then
        rootDescription:CreateButton(UNLOCK_WINDOW, function ()
          Core:Dispatch(UnlockMover())
        end)
      end
    end)
  end

  self.lineColor = self.lineColor or Constants.LiveGold()

  if self.styleBg == nil then
    self.styleBg = self:CreateTexture(nil, "BACKGROUND", nil, -8)
    self.styleShine = self:CreateTexture(nil, "BACKGROUND", nil, -7)
    self.styleBorder = self:CreateTexture(nil, "BACKGROUND", nil, -6)

    self.styleLayers = { self.styleBg, self.styleShine, self.styleBorder }
    for _, texture in ipairs(self.styleLayers) do
      texture:SetPoint("TOPLEFT", 2, -1)
      texture:SetPoint("BOTTOMRIGHT", -2, 1)
      texture:Hide()
    end

    self.styleBar = self:CreateTexture(nil, "OVERLAY")
    self.styleBar:SetColorTexture(1, 1, 1, 1)
    self.styleBar:SetPoint("BOTTOM", self, "BOTTOM", 0, 1)
    self.styleBar:Hide()

    local hookScript = getmetatable(self).__index.HookScript
    hookScript(self, "OnEnter", function () self.styleHover = true; self:UpdateStyle() end)
    hookScript(self, "OnLeave", function () self.styleHover = false; self:UpdateStyle() end)
  end
  self.styleKey = nil

  if self.subscriptions == nil then
    self.subscriptions = {
      Core:Subscribe(UPDATE_CONFIG, function (key)
        if key == "frameWidth" or key == "font" or key == "messageFontSize"
          or key == "tabFont" or key == "tabFontSize" or key == "tabBarHeight" or key == "tabPadding"
          or key == "tabBarPosition" then
          self:UpdateLayout()
        end

        if key == "tabUnreadCount" or key == "tabFont" or key == "tabFontSize" then
          self:UpdateUnread()
        end

        if key == "tabStyle" or key == "tabAccent" or key == "tabTextColor" or key == "font"
          or key == "tabLineAnimation" then
          self.styleKey = nil
          self:UpdateStyle()
        end
      end)
    }
  end
end

function ChatTabMixin:UpdateLayout()
  local padding = Utils.TabPadding()
  self:SetHeight(Utils.TabBarHeight())
  self.textLeft = nil
  self:SetWidth(self:FitText() + padding * 2)
  self.styleKey = nil
  self:PlaceSelectedLine()
end

local LINE_THICKNESS_PIXELS = 2
local LINE_WIDTH_RATIO = 0.75
local LINE_MOVE_TIME = 0.25

local SelectedLine = {}
local SelectedBox = {}
local fadingTabs = {}
local alphaFadingTabs = {}

function SelectedLine:Create()
  if self.frame then return true end
  local dock = _G.GeneralDockManager
  if not dock then return false end
  local frame = CreateFrame("Frame", nil, dock)
  frame:SetFrameLevel(dock:GetFrameLevel() + 20)
  frame:SetSize(1, 1)
  frame:Hide()
  self.frame = frame

  self.left = frame:CreateTexture(nil, "OVERLAY")
  self.left:SetPoint("TOPLEFT")
  self.left:SetPoint("BOTTOMRIGHT", frame, "BOTTOM")
  self.right = frame:CreateTexture(nil, "OVERLAY")
  self.right:SetPoint("TOPLEFT", frame, "TOP")
  self.right:SetPoint("BOTTOMRIGHT")
  self.glow = frame:CreateTexture(nil, "ARTWORK")
  self.glow:SetTexture(ASSETS.."tabGlow")
  self.glow:SetBlendMode("ADD")
  self.glow:SetHeight(LINE_GLOW_HEIGHT)
  for _, texture in ipairs({ self.left, self.right }) do
    texture:SetColorTexture(1, 1, 1, 1)
  end
  for _, texture in ipairs({ self.left, self.right, self.glow }) do
    if texture.SetSnapToPixelGrid then
      texture:SetSnapToPixelGrid(false)
      texture:SetTexelSnappingBias(0)
    end
  end
  if Constants.DressTabs then Constants.DressTabs(self, dock) end
  self:Place()
  return true
end

function SelectedLine:Place()
  if not self.frame then return end
  self.dirty = true
  self.bottom = Utils.TabBarAtBottom()
  self:AnchorGlow()
end

function SelectedLine:AnchorGlow()
  local up = self.mode == "bar" or self.bottom
  if up == self.glowUp then return end
  self.glowUp = up
  local glow = self.glow
  glow:ClearAllPoints()
  if up then
    glow:SetPoint("BOTTOMLEFT", self.frame, "TOPLEFT", -LINE_GLOW_SPREAD, 0)
    glow:SetPoint("BOTTOMRIGHT", self.frame, "TOPRIGHT", LINE_GLOW_SPREAD, 0)
    glow:SetTexCoord(0, 1, 1, 0)
  else
    glow:SetPoint("TOPLEFT", self.frame, "BOTTOMLEFT", -LINE_GLOW_SPREAD, 0)
    glow:SetPoint("TOPRIGHT", self.frame, "BOTTOMRIGHT", LINE_GLOW_SPREAD, 0)
    glow:SetTexCoord(0, 1, 0, 1)
  end
end

local BAR_HEIGHT = 3
local BAR_EDGE_ALPHA = 0.25
local BAR_GLOW_ALPHA = 0.45

function SelectedLine:SetMode(mode)
  if mode == self.mode then return end
  self.mode = mode
  self:AnchorGlow()
  self.color = nil
  self.dirty = true
end

function SelectedLine:Color(color)
  if self.color == color then return end
  self.color = color
  local r, g, b = color[1], color[2], color[3]
  local bar = self.mode == "bar"
  local strong = CreateColor(r, g, b, 1)
  local edge = CreateColor(r, g, b, bar and BAR_EDGE_ALPHA or 0)
  self.left:SetGradient("HORIZONTAL", edge, strong)
  self.right:SetGradient("HORIZONTAL", strong, edge)
  self.glow:SetVertexColor(r, g, b, bar and BAR_GLOW_ALPHA or LINE_GLOW_ALPHA)
end

function SelectedLine:Hide()
  if self.frame and self.frame:IsShown() then self.frame:Hide() end
  self.tab = nil
end

local function TabPlace(tab)
  local left, width = Readable(tab:GetLeft()), Readable(tab:GetWidth())
  width = width or Readable(tab.glassWidth)
  if not left then
    local ok, point, relative, relativePoint, x = pcall(tab.GetPoint, tab, 1)
    if ok and Readable(point) and Readable(relativePoint) and type(relative) == "table" and relative.GetRight
      and type(point) == "string" and point:find("LEFT") and type(relativePoint) == "string"
      and relativePoint:find("RIGHT") then
      local right = Readable(relative:GetRight())
      if right then left = right + (Readable(x) or 0) end
    end
  end
  return left, width
end

function SelectedLine:Follow(tab)
  if not self:Create() then return end
  local frame = self.frame
  local dock = frame:GetParent()
  local dockLeft = Readable(dock:GetLeft())
  local tabLeft, tabWidth = TabPlace(tab)
  if not dockLeft or not tabLeft or not tabWidth then return end

  local bar = self.mode == "bar"
  local targetX = tabLeft - dockLeft + tabWidth / 2
  local targetW = bar and (tabWidth - 2 * math.max(Utils.TabPadding() - 3, 0))
    or tabWidth * LINE_WIDTH_RATIO
  local now = GetTime()

  if tab ~= self.tab then
    local animation = Core.db.profile.tabLineAnimation or "slide"
    if animation == "off" then
      self.movedAt = nil
    elseif animation == "slide" and self.tab and frame:IsShown() and self.x then
      self.fromX, self.fromW = self.x, self.w
      self.movedAt = now
    else
      self.fromX, self.fromW = targetX, 0
      self.movedAt = now
    end
    self.tab = tab
  end

  local x, w = targetX, targetW
  if self.movedAt then
    local k = (now - self.movedAt) / LINE_MOVE_TIME
    if k < 1 then
      local ease = 1 - (1 - k) ^ 3
      x = self.fromX + (targetX - self.fromX) * ease
      w = self.fromW + (targetW - self.fromW) * ease
    else
      self.movedAt = nil
    end
  end

  local height = self.height or 1
  if bar then
    height = BAR_HEIGHT
  else
    local _, screenHeight = GetPhysicalScreenSize()
    local scale = tab:GetEffectiveScale()
    if screenHeight and screenHeight > 0 and scale and scale > 0 then
      height = LINE_THICKNESS_PIXELS * (768 / screenHeight) / scale
    end
  end

  if self.dirty or x ~= self.x or w ~= self.w or height ~= self.height then
    self.dirty = false
    self.x, self.w, self.height = x, w, height
    frame:SetSize(math.max(1, w), height)
    if Constants.MoveTabs then Constants.MoveTabs(self, x, w / (bar and 1 or LINE_WIDTH_RATIO)) end
    frame:ClearAllPoints()
    if bar then
      frame:SetPoint("BOTTOM", dock, "BOTTOMLEFT", x, 1)
    elseif self.bottom then
      frame:SetPoint("BOTTOM", dock, "BOTTOMLEFT", x, 0)
    else
      frame:SetPoint("TOP", dock, "TOPLEFT", x, 0)
    end
  end
  if not frame:IsShown() then frame:Show() end
end

Core.Components.TabLineMoving = function ()
  return SelectedLine.movedAt ~= nil or SelectedBox.movedAt ~= nil or next(fadingTabs) ~= nil
    or next(alphaFadingTabs) ~= nil
end

function ChatTabMixin:PlaceSelectedLine()
  SelectedLine:Place()
end

function ChatTabMixin:ColorSelectedLine(r, g, b)
  local color = self.lineColor
  if not color or color[1] ~= r or color[2] ~= g or color[3] ~= b then
    self.lineColor = { r, g, b }
  end
end

function ChatTabMixin:FitText()
  local width = self:FullTextWidth()
  if self:IsBattleNetWhisper() then self.Text:SetJustifyH("LEFT") end
  local current = self.Text:GetWidth()
  if (issecretvalue and issecretvalue(current)) or math.abs(current - width) > 0.5 then
    self.Text:SetWidth(width)
  end
  return width
end

function ChatTabMixin:FullTextWidth()
  local width = self.Text.GetUnboundedStringWidth and self.Text:GetUnboundedStringWidth() or self:GetTextWidth()
  if issecretvalue and issecretvalue(width) then
    if self:IsBattleNetWhisper() then return BNET_TAB_NAME_WIDTH end
    return self:GetTextWidth()
  end
  width = math.ceil(width) + 1
  if self:IsBattleNetWhisper() then return math.max(width, BNET_TAB_NAME_WIDTH) end
  return width
end

function ChatTabMixin:IsBattleNetWhisper()
  local name = self:GetName()
  local chatFrame = name and _G[name:gsub("Tab$", "")]
  return chatFrame and chatFrame.chatType == "BN_WHISPER"
end

function ChatTabMixin:ShowSteadyGlow(color)
  local glow = self.glow
  self.glowColor = color

  if _G.UIFrameFlashStop then
    _G.UIFrameFlashStop(glow)
  end
  if glow.GetAnimationGroups then
    for _, group in ipairs({ glow:GetAnimationGroups() }) do
      group:Stop()
    end
  end

  glow:Show()
  glow:SetAlpha(0)
end

local ALERT_WIDTH = 0.7
local ALERT_NAME_ROOM = 16
local ALERT_SEPARATE_GLOW = 0.5
local ALERT_GLOW_HEIGHT = 26
local ALERT_GLOW_LOW, ALERT_GLOW_HIGH = 0.5, 1
local ALERT_BREATH_TIME = 1.6
local ALERT_GLEAM_PART = 0.4
local ALERT_GLEAM_MIN = 10
local ALERT_GLEAM_TIME = 1.2
local ALERT_GLEAM_EVERY = 2.6
local ALERT_GLEAM_GLOW = 0.55
local ALERT_GLEAM_ROOM = 0.47
local ALERT_GLEAM_MAX_BOOST = 2.2

local alertingTabs = {}

local function Unsnapped(texture)
  if texture.SetSnapToPixelGrid then
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
  end
  return texture
end

function ChatTabMixin:CreateAlert()
  if self.alertBox then return end
  local box = self:CreateTexture(nil, "OVERLAY")
  box:SetColorTexture(1, 1, 1, 0)
  box:SetHeight(2)
  self.alertBox = box

  self.alertLine = Unsnapped(self:CreateTexture(nil, "OVERLAY"))
  self.alertLine:SetTexture(ASSETS.."alertLine")
  self.alertLine:SetAllPoints(box)
  self.alertGlow = Unsnapped(self:CreateTexture(nil, "ARTWORK"))
  self.alertGlow:SetTexture(ASSETS.."alertGlow")
  self.alertGlow:SetBlendMode("ADD")
  self.alertGlow:SetHeight(ALERT_GLOW_HEIGHT)
  self.alertGlow:SetPoint("LEFT", box, "LEFT")
  self.alertGlow:SetPoint("RIGHT", box, "RIGHT")
  self.gleamLeft = Unsnapped(self:CreateTexture(nil, "OVERLAY", nil, 1))
  self.gleamRight = Unsnapped(self:CreateTexture(nil, "OVERLAY", nil, 1))
  for _, texture in ipairs({ self.gleamLeft, self.gleamRight }) do
    texture:SetColorTexture(1, 1, 1, 1)
  end
  for _, texture in ipairs({ self.gleamLeft, self.gleamRight }) do
    texture:SetBlendMode("ADD")
    texture:SetHeight(2)
  end
  self.gleamRight:SetPoint("LEFT", self.gleamLeft, "RIGHT")
  self.gleamGlow = Unsnapped(self:CreateTexture(nil, "ARTWORK", nil, 1))
  self.gleamGlow:SetTexture(ASSETS.."alertGlow")
  self.gleamGlow:SetBlendMode("ADD")
  self.gleamGlow:SetHeight(ALERT_GLOW_HEIGHT)
  self.gleamGlow:SetPoint("CENTER", self.gleamLeft, "RIGHT")
  self.alertParts = { self.alertLine, self.alertGlow, self.gleamLeft, self.gleamRight, self.gleamGlow }
  self.alertLineParts = { self.alertLine, self.alertGlow }
  self.alertColor, self.gleamColor = { 0, 0, 0 }, { 0, 0, 0 }
  for _, texture in ipairs(self.alertParts) do
    texture:Hide()
  end
end

function ChatTabMixin:AlertHost()
  local chatFrame = self.chatFrame
  local minFrame = chatFrame and not chatFrame.isDocked and chatFrame.minFrame
  if minFrame and minFrame:IsShown() then
    local text = minFrame:GetFontString()
    if text then return minFrame, text, true end
  end
  return self, self.Text, false
end

function ChatTabMixin:MoveAlert()
  if alertingTabs[self] and self.alertInfo then self:ShowAlert(self.alertInfo) end
end

function ChatTabMixin:ShowAlert(color)
  self:CreateAlert()
  self.alertInfo = color
  local host, text, minimized = self:AlertHost()
  if self.alertHost ~= host then
    self.alertHost = host
    self.alertBox:SetParent(host)
    for _, texture in ipairs(self.alertParts) do
      texture:SetParent(host)
    end
  end
  local r, g, b = GlowColor(color)
  local width = math.max(10, (Readable(self:GetWidth()) or 60) * ALERT_WIDTH)
  local nameWidth = Readable(text:GetStringWidth())
  if nameWidth then width = math.max(width, nameWidth + ALERT_NAME_ROOM) end
  if minimized then width = (nameWidth or 40) + ALERT_NAME_ROOM * 2 end
  self.alertWidth = width
  local textHeight = Readable(text:GetStringHeight())
  if not textHeight or textHeight <= 0 then textHeight = 12 end
  local y = -(textHeight / 2 + 1)
  local inkShift = 0
  local stringWidth = text:GetStringWidth()
  local justify = text:GetJustifyH()
  self.alertBox:ClearAllPoints()
  if (issecretvalue and issecretvalue(stringWidth)) or justify == "CENTER" or not stringWidth then
    self.alertBox:SetPoint("TOP", text, "CENTER", inkShift, y)
  else
    stringWidth = math.min(stringWidth, Readable(text:GetWidth()) or stringWidth)
    if justify == "RIGHT" then
      self.alertBox:SetPoint("TOP", text, "RIGHT", -stringWidth / 2 + inkShift, y)
    else
      self.alertBox:SetPoint("TOP", text, "LEFT", stringWidth / 2 + inkShift, y)
    end
  end
  self.alertBox:SetWidth(width)
  local gleam = math.max(ALERT_GLEAM_MIN, width * ALERT_GLEAM_PART)
  self.gleamLeft:SetWidth(gleam / 2)
  self.gleamRight:SetWidth(gleam / 2)
  self.gleamGlow:SetWidth(math.min(width, gleam * 1.4))

  local separate = self.chatFrame and not self.chatFrame.isDocked
  self.alertGlowStrength = separate and ALERT_SEPARATE_GLOW or 1
  local mode = separate and "BLEND" or "ADD"
  self.alertGlow:SetBlendMode(mode)
  self.gleamGlow:SetBlendMode(mode)
  if self.alertGlowHalf ~= separate then
    self.alertGlowHalf = separate
    local height = separate and ALERT_GLOW_HEIGHT / 2 or ALERT_GLOW_HEIGHT
    local bottom = separate and 0.5 or 1
    self.alertGlow:ClearAllPoints()
    self.alertGlow:SetHeight(height)
    self.alertGlow:SetTexCoord(0, 1, 0, bottom)
    self.gleamGlow:ClearAllPoints()
    self.gleamGlow:SetHeight(height)
    self.gleamGlow:SetTexCoord(0, 1, 0, bottom)
    if separate then
      self.alertGlow:SetPoint("BOTTOMLEFT", self.alertBox, "LEFT")
      self.alertGlow:SetPoint("BOTTOMRIGHT", self.alertBox, "RIGHT")
      self.gleamGlow:SetPoint("BOTTOM", self.gleamLeft, "RIGHT")
    else
      self.alertGlow:SetPoint("LEFT", self.alertBox, "LEFT")
      self.alertGlow:SetPoint("RIGHT", self.alertBox, "RIGHT")
      self.gleamGlow:SetPoint("CENTER", self.gleamLeft, "RIGHT")
    end
  end

  self.alertLine:SetVertexColor(r, g, b, 1)
  local c, gc = self.alertColor, self.gleamColor
  c[1], c[2], c[3] = r, g, b
  gc[1], gc[2], gc[3] = r + (1 - r) * 0.7, g + (1 - g) * 0.7, b + (1 - b) * 0.7
  local room = 1 - (0.2126 * r + 0.7152 * g + 0.0722 * b)
  self.gleamBoost = math.min(ALERT_GLEAM_MAX_BOOST, math.max(1, ALERT_GLEAM_ROOM / math.max(room, 0.05)))

  for _, texture in ipairs(self.alertLineParts) do
    texture:Show()
  end
  if not alertingTabs[self] then
    alertingTabs[self] = true
    self.alertStart = GetTime()
  end
  self:StepAlert(GetTime())
end

function ChatTabMixin:HideAlert()
  alertingTabs[self] = nil
  if not self.alertBox or not self.alertLine:IsShown() then return end
  for _, texture in ipairs(self.alertParts) do
    texture:Hide()
  end
end

function ChatTabMixin:StepAlert(now)
  if not alertingTabs[self] then return end
  local t = now - self.alertStart
  local wave = 0.5 - 0.5 * math.cos(2 * math.pi * t / ALERT_BREATH_TIME)
  local c = self.alertColor
  local strength = self.alertGlowStrength or 1
  self.alertGlow:SetVertexColor(c[1], c[2], c[3], (ALERT_GLOW_LOW + (ALERT_GLOW_HIGH - ALERT_GLOW_LOW) * wave) * strength)
  local k = (t % ALERT_GLEAM_EVERY) / ALERT_GLEAM_TIME
  if k < 1 then
    local ease = 0.5 - 0.5 * math.cos(math.pi * k)
    local width = self.alertWidth
    local x = width * ease
    self.gleamLeft:ClearAllPoints()
    self.gleamLeft:SetPoint("RIGHT", self.alertBox, "LEFT", x, 0)
    local strength = math.sin(math.pi * x / width) ^ 2
    local g = self.gleamColor
    self.gleamGlow:SetVertexColor(g[1], g[2], g[3], math.min(1, ALERT_GLEAM_GLOW * strength * self.gleamBoost) * (self.alertGlowStrength or 1))
    self.gleamClear = self.gleamClear or CreateColor(0, 0, 0, 0)
    self.gleamStrong = self.gleamStrong or CreateColor(0, 0, 0, 0)
    self.gleamClear:SetRGBA(g[1], g[2], g[3], 0)
    self.gleamStrong:SetRGBA(g[1], g[2], g[3], strength)
    self.gleamLeft:SetGradient("HORIZONTAL", self.gleamClear, self.gleamStrong)
    self.gleamRight:SetGradient("HORIZONTAL", self.gleamStrong, self.gleamClear)
    if not self.gleamLeft:IsShown() then
      self.gleamLeft:Show()
      self.gleamRight:Show()
      self.gleamGlow:Show()
    end
  elseif self.gleamLeft:IsShown() then
    self.gleamLeft:Hide()
    self.gleamRight:Hide()
    self.gleamGlow:Hide()
  end
end

local UNREAD_MAX = 99
local countFrom = math.huge
local countClock = CreateFrame("Frame")
countClock:RegisterEvent("PLAYER_ENTERING_WORLD")
countClock:SetScript("OnEvent", function () countFrom = GetTime() + 3 end)

function ChatTabMixin:CountUnread()
  if not Core.db.profile.tabUnreadCount or GetTime() < countFrom then return end
  self.unread = (self.unread or 0) + 1
  self:UpdateUnread()
end

function ChatTabMixin:UpdateUnread()
  local count = Core.db.profile.tabUnreadCount and self.unread or 0
  if count <= 0 then
    if self.unreadText then self.unreadText:Hide() end
    return
  end
  if not self.unreadText then
    self.unreadText = self:CreateFontString(nil, "OVERLAY")
    self.unreadText:SetPoint("BOTTOMLEFT", self.Text, "TOPRIGHT", 0, -6)
  end
  local font, size, flags = self.Text:GetFont()
  if font then self.unreadText:SetFont(font, math.max(8, math.floor((size or 12) * 0.75)), flags) end
  self.unreadText:SetTextColor(Colors.apache.r, Colors.apache.g, Colors.apache.b)
  self.unreadText:SetText(count > UNREAD_MAX and UNREAD_MAX.."+" or count)
  self.unreadText:Show()
end

Core.Components.ForgetTab = function (tab)
  if not tab then return end
  if tab.HideAlert then tab:HideAlert() end
  alertingTabs[tab] = nil
  fadingTabs[tab] = nil
  alphaFadingTabs[tab] = nil
end

Core.Components.TabAlerting = function ()
  return next(alertingTabs) ~= nil
end

local ACCENTS = {
  bronze = { 0.88, 0.62, 0.36 },
  gold = { 1.00, 0.82, 0.30 },
  cyan = { 0.30, 0.80, 0.95 },
  silver = { 0.82, 0.84, 0.88 },
  green = { 0.40, 0.90, 0.45 },
  purple = { 0.72, 0.50, 0.95 },
  red = { 0.95, 0.38, 0.32 },
}

local classAccent
local function AccentColor()
  local choice = Core.db.profile.tabAccent
  if choice == "class" then
    if not classAccent then
      local _, class = UnitClass("player")
      local color = class and _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[class]
      if not color then return nil end
      classAccent = { color.r, color.g, color.b }
    end
    return classAccent
  end
  return ACCENTS[choice]
end

local TEXT_COLORS = {
  gold = Constants.LiveGold(),
  white = { 1, 1, 1 },
  silver = { 0.75, 0.75, 0.78 },
  dark = { 0.10, 0.07, 0.04 },
}

local function Accent(alpha, height)
  return { accent = true, a = alpha, h = height }
end

local STYLES = {
  minimal = { line = true, accentDefault = Constants.LiveGold() },
  framed = {
    shape = "tabBackground", border = "tabBorder", margin = 8,
    accentDefault = ACCENTS.bronze,
    bg = { normal = { 0, 0, 0, 0.5 }, hover = { 0.08, 0.08, 0.08, 0.65 }, selected = { 0.05, 0.05, 0.05, 0.75 } },
    borderColor = { normal = { 0.45, 0.33, 0.20, 0.7 }, hover = { 0.72, 0.49, 0.30, 0.9 }, selected = Accent(1) },
  },
  solid = {
    shape = "tabBackground", margin = 8, darkTextSelected = true,
    accentDefault = ACCENTS.bronze,
    bg = { normal = { 0.10, 0.10, 0.10, 0.7 }, hover = { 0.18, 0.18, 0.18, 0.8 }, selected = Accent(0.95) },
  },
  underline = {
    accentDefault = ACCENTS.bronze,
    bar = { hover = { 1, 1, 1, 0.35, h = 1 }, selected = Accent(1, 3) },
  },
  pill = {
    shape = "tabPill", border = "tabPillBorder", margin = 15,
    accentDefault = ACCENTS.bronze,
    bg = { normal = { 0, 0, 0, 0.45 }, hover = { 0.10, 0.10, 0.10, 0.6 }, selected = Accent(0.35) },
    borderColor = { normal = { 1, 1, 1, 0.12 }, hover = { 1, 1, 1, 0.3 }, selected = Accent(1) },
  },
  glossy = {
    shape = "tabBevel", border = "tabBorder", shine = "tabShine", margin = 8,
    accentDefault = { 1.00, 0.55, 0.20 },
    bg = { normal = { 0.32, 0.24, 0.18, 0.9 }, hover = { 0.42, 0.32, 0.24, 0.92 }, selected = { 0.45, 0.22, 0.12, 0.95 } },
    borderColor = { normal = { 0, 0, 0, 0.85 }, hover = { 0.25, 0.18, 0.12, 0.9 }, selected = Accent(1) },
    shineColor = { normal = { 1, 1, 1, 0.6 }, hover = { 1, 1, 1, 0.7 }, selected = { 1, 1, 1, 0.8 } },
  },
  classic = { classic = true },
}

local function CurrentStyle()
  return STYLES[Core.db.profile.tabStyle] or STYLES.minimal
end

local function Resolve(spec, style)
  if spec.accent then
    local c = AccentColor() or style.accentDefault or ACCENTS.bronze
    return c[1], c[2], c[3], spec.a
  end
  return spec[1], spec[2], spec[3], spec[4]
end

local function SetShape(texture, file, margin)
  texture:SetTexture(ASSETS..file)
  if texture.SetTextureSliceMargins then
    texture:SetTextureSliceMargins(margin, margin, margin, margin)
    if texture.SetTextureSliceMode and _G.Enum and _G.Enum.UITextureSliceMode then
      texture:SetTextureSliceMode(_G.Enum.UITextureSliceMode.Stretched)
    end
  end
end

function ChatTabMixin:DesiredTextColor()
  if self.chatFrame and self.chatFrame.isTemporary then return nil end

  local choice = Core.db.profile.tabTextColor
  local color = TEXT_COLORS[choice]
  if color then
    return color[1], color[2], color[3]
  end

  if CurrentStyle().darkTextSelected and self.styleSelected then
    if (Core.db.profile.fontFlags or ""):find("OUTLINE") then
      return 1, 1, 1
    end
    return TEXT_COLORS.dark[1], TEXT_COLORS.dark[2], TEXT_COLORS.dark[3]
  end
  if not self.styleSelected then
    local r, g, b = Constants.RestingTab(self.styleHover)
    if r then return r, g, b end
  end
  return Colors.apache.r, Colors.apache.g, Colors.apache.b
end

function ChatTabMixin:ShowClassic(show)
  if self.classicTextures == nil or show == self.classicShown then return end
  self.classicShown = show
  for name, info in pairs(self.classicTextures) do
    local texture = self[name]
    if not show then
      texture:SetTexture(nil)
    elseif info.atlas then
      texture:SetAtlas(info.atlas)
    elseif info.file then
      texture:SetTexture(info.file)
    end
  end
end

local CLASSIC_SELECTED = { "ActiveLeft", "ActiveMiddle", "ActiveRight" }

function ChatTabMixin:TintClassic()
  local color = AccentColor()
  for _, name in ipairs(CLASSIC_SELECTED) do
    local texture = self[name]
    if texture then
      texture:SetDesaturated(color ~= nil)
      if color then
        texture:SetVertexColor(color[1], color[2], color[3])
      else
        texture:SetVertexColor(1, 1, 1)
      end
    end
  end
end

local BOX_MOVE_TIME = 0.3
local BOX_GROW_TIME = 0.28
local BOX_GROW_FROM = 0.3
local BOX_FADE_PART = 0.45
local BOX_HANDOFF = 0.08

local function BoxSlides(style)
  local animation = Core.db.profile.tabLineAnimation
  return style.shape ~= nil and not style.classic and (animation == "slide" or animation == "grow")
end

local function NewPiece(dock)
  local frame = CreateFrame("Frame", nil, dock)
  frame:SetFrameLevel(dock:GetFrameLevel())
  frame:SetSize(1, 1)
  frame:Hide()
  frame.layers = {
    frame:CreateTexture(nil, "BACKGROUND", nil, -8),
    frame:CreateTexture(nil, "BACKGROUND", nil, -7),
    frame:CreateTexture(nil, "BACKGROUND", nil, -6),
  }
  for _, texture in ipairs(frame.layers) do
    texture:SetAllPoints()
    if texture.SetSnapToPixelGrid then
      texture:SetSnapToPixelGrid(false)
      texture:SetTexelSnappingBias(0)
    end
  end
  frame.opacity = 1
  return frame
end

function SelectedBox:Create()
  if self.frame then return true end
  local dock = _G.GeneralDockManager
  if not dock then return false end
  self.frame = NewPiece(dock)
  self.ghost = NewPiece(dock)
  return true
end

local function SetPieceOpacity(frame, opacity, force)
  if frame.opacity == opacity and not force then return end
  frame.opacity = opacity
  for i, texture in ipairs(frame.layers) do
    local c = frame.colors and frame.colors[i]
    if c then texture:SetVertexColor(c[1], c[2], c[3], c[4] * opacity) end
  end
end

function SelectedBox:Configure(style)
  local name, accent = Core.db.profile.tabStyle, Core.db.profile.tabAccent
  if name == self.styleName and accent == self.accent then return end
  self.styleName, self.accent = name, accent
  local specs = {
    { style.shape, style.bg and style.bg.selected },
    { style.shine, style.shineColor and style.shineColor.selected },
    { style.border, style.borderColor and style.borderColor.selected },
  }
  for _, frame in ipairs({ self.frame, self.ghost }) do
    frame.colors = {}
    for i, spec in ipairs(specs) do
      local texture, file, color = frame.layers[i], spec[1], spec[2]
      if file and color then
        SetShape(texture, file, style.margin)
        frame.colors[i] = { Resolve(color, style) }
        texture:Show()
      else
        texture:Hide()
      end
    end
    SetPieceOpacity(frame, frame.opacity, true)
  end
end

function SelectedBox:Hide()
  if self.frame and self.frame:IsShown() then self.frame:Hide() end
  if self.ghost and self.ghost:IsShown() then self.ghost:Hide() end
  self.tab = nil
  self.movedAt = nil
end

function SelectedBox:Follow(tab)
  local frame = self.frame
  local dock = frame:GetParent()
  local dockLeft, dockBottom = Readable(dock:GetLeft()), Readable(dock:GetBottom())
  local tabLeft, tabWidth = TabPlace(tab)
  local tabBottom = Readable(tab:GetBottom()) or dockBottom
  local tabHeight = Readable(tab:GetHeight()) or Utils.TabBarHeight()
  if not dockLeft or not tabLeft or not dockBottom or not tabBottom or not tabWidth or not tabHeight then return end

  local targetH = math.max(1, tabHeight - 2)
  local targetX = tabLeft - dockLeft + tabWidth / 2
  local targetY = tabBottom - dockBottom + 1 + targetH / 2
  local targetW = math.max(1, tabWidth - 4)
  local now = GetTime()

  if tab ~= self.tab then
    local grow = Core.db.profile.tabLineAnimation == "grow"
    if self.tab and frame:IsShown() and self.x then
      self.growing = grow
      if grow then
        local ghost = self.ghost
        ghost.x, ghost.y, ghost.w, ghost.h = self.x, self.y, self.w, self.h
        ghost:SetSize(math.max(1, ghost.w), math.max(1, ghost.h))
        ghost:ClearAllPoints()
        ghost:SetPoint("CENTER", dock, "BOTTOMLEFT", ghost.x, ghost.y)
        SetPieceOpacity(ghost, 1)
        ghost:Show()
        self.fromX, self.fromY = targetX, targetY
        self.fromW, self.fromH = targetW * BOX_GROW_FROM, targetH * BOX_GROW_FROM
      else
        self.ghost:Hide()
        self.fromX, self.fromY, self.fromW, self.fromH = self.x, self.y, self.w, self.h
      end
      self.movedAt = now
    else
      self.movedAt = nil
    end
    self.tab = tab
  end

  local x, y, w, h = targetX, targetY, targetW, targetH
  local opacity = 1
  if self.movedAt then
    local duration = self.growing and BOX_GROW_TIME or BOX_MOVE_TIME
    local k = (now - self.movedAt) / duration
    if k < 1 then
      local ease
      if self.growing then
        local back = k - 1
        ease = 1 + 2.4 * back * back * back + 1.4 * back * back
        opacity = math.min(1, k / BOX_FADE_PART)
        opacity = opacity * opacity * (3 - 2 * opacity)
        local ghost = self.ghost
        local out = k * k
        local scale = 1 - (1 - BOX_GROW_FROM) * out
        ghost:SetSize(math.max(1, ghost.w * scale), math.max(1, ghost.h * scale))
        SetPieceOpacity(ghost, 1 - k)
      else
        ease = k < 0.5 and 4 * k * k * k or 1 - (-2 * k + 2) ^ 3 / 2
      end
      x = self.fromX + (targetX - self.fromX) * ease
      y = self.fromY + (targetY - self.fromY) * ease
      w = self.fromW + (targetW - self.fromW) * ease
      h = self.fromH + (targetH - self.fromH) * ease
    else
      self.movedAt = nil
      self.ghost:Hide()
    end
  end
  SetPieceOpacity(frame, opacity)

  if x ~= self.x or y ~= self.y or w ~= self.w or h ~= self.h then
    self.x, self.y, self.w, self.h = x, y, w, h
    frame:SetSize(math.max(1, w), math.max(1, h))
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", dock, "BOTTOMLEFT", x, y)
  end
  if not frame:IsShown() then frame:Show() end
end

local FADE_TIME = 0.2

function ChatTabMixin:FadeLayer(texture, r, g, b, a)
  local current = texture.glassColor
  local to = texture.glassTo
  if texture.glassFrom and to and to[1] == r and to[2] == g and to[3] == b and to[4] == a then
    return
  end
  if not self.styleFades or not current then
    texture:SetVertexColor(r, g, b, a)
    texture.glassColor = { r, g, b, a }
    texture.glassFrom = nil
    return
  end
  local from = texture.glassFrom or {}
  from[1], from[2], from[3] = current[1], current[2], current[3]
  from[4] = texture:IsShown() and current[4] or 0
  texture.glassFrom = from
  local target = to or {}
  target[1], target[2], target[3], target[4] = r, g, b, a
  texture.glassTo = target
  self.fadeStart = GetTime() + (self.handOffDelay or 0)
  fadingTabs[self] = true
end

function ChatTabMixin:StepStyleFade(now)
  if not self.fadeStart then return end
  local k = (now - self.fadeStart) / FADE_TIME
  local done = k >= 1
  if done then k = 1 end
  if k < 0 then k = 0 end
  local ease = k * k * (3 - 2 * k)
  for _, texture in ipairs(self.styleLayers) do
    local from, to = texture.glassFrom, texture.glassTo
    if from and to then
      local c = texture.glassColor
      for i = 1, 4 do c[i] = from[i] + (to[i] - from[i]) * ease end
      texture:SetVertexColor(c[1], c[2], c[3], c[4])
      if done then texture.glassFrom = nil end
    end
  end
  if done then
    self.fadeStart = nil
    fadingTabs[self] = nil
  end
end

local function LayerColor(spec, style, hidden)
  local r, g, b, a = Resolve(spec, style)
  return r, g, b, hidden and 0 or a
end

function ChatTabMixin:UpdateStyle(isSelected)
  if self.styleBg == nil then return end
  if isSelected == nil then isSelected = self.styleSelected end

  local styleName = Core.db.profile.tabStyle or "minimal"
  local state = isSelected and "selected" or (self.styleHover and "hover" or "normal")
  local accent = Core.db.profile.tabAccent
  if self.styleKey and styleName == self.styleName and state == self.styleState
    and accent == self.styleAccent then
    return
  end
  self.styleFades = state ~= self.styleState and styleName == self.styleName
    and accent == self.styleAccent and Core.db.profile.tabLineAnimation ~= "off"
  local leaving = self.styleState == "selected" and state ~= "selected"
  if state == "selected" and BoxSlides(CurrentStyle()) then
    self.styleFades = false
  end
  self.handOffDelay = (self.styleFades and leaving and BoxSlides(CurrentStyle())
    and Core.db.profile.tabLineAnimation == "grow") and BOX_HANDOFF or nil
  self.styleKey = true
  self.styleName, self.styleState, self.styleAccent = styleName, state, accent
  self.styleSelected = isSelected
  local style = CurrentStyle()
  local hideSelected = state == "selected" and BoxSlides(style)

  self:ShowClassic(style.classic == true)
  if style.classic then
    self:TintClassic()
  end

  local bg = style.bg and style.bg[state]
  if style.shape and bg then
    SetShape(self.styleBg, style.shape, style.margin)
    self:FadeLayer(self.styleBg, LayerColor(bg, style, hideSelected))
    self.styleBg:Show()
  else
    self.styleBg:Hide()
  end

  local shine = style.shineColor and style.shineColor[state]
  if style.shine and shine then
    SetShape(self.styleShine, style.shine, style.margin)
    self:FadeLayer(self.styleShine, LayerColor(shine, style, hideSelected))
    self.styleShine:Show()
  else
    self.styleShine:Hide()
  end

  local border = style.borderColor and style.borderColor[state]
  if style.border and border then
    SetShape(self.styleBorder, style.border, style.margin)
    self:FadeLayer(self.styleBorder, LayerColor(border, style, hideSelected))
    self.styleBorder:Show()
  else
    self.styleBorder:Hide()
  end

  local bar = style.bar and style.bar[state]
  if bar and state == "selected" and Core.db.profile.tabLineAnimation ~= "off" then
    bar = nil
  end
  if bar then
    local inset = math.max(Utils.TabPadding() - 3, 0)
    self.styleBar:ClearAllPoints()
    self.styleBar:SetPoint("BOTTOMLEFT", inset, 1)
    self.styleBar:SetPoint("BOTTOMRIGHT", -inset, 1)
    self.styleBar:SetHeight(bar.h or 2)
    self.styleBar:SetColorTexture(Resolve(bar, style))
    self.styleBar:Show()
  else
    self.styleBar:Hide()
  end

  if style.line or style.bar then
    local r, g, b = Resolve(Accent(1), style)
    self:ColorSelectedLine(r, g, b)
  end

  local r, g, b = self:DesiredTextColor()
  if r then self.Text:SetTextColor(r, g, b) end
end

function ChatTabMixin:IsSeparate()
  local chatFrame = self.chatFrame
  return chatFrame ~= nil and not chatFrame.isDocked
end

function ChatTabMixin:SeparateFade(now)
  local profile = Core.db.profile
  local chatFrame = self.chatFrame
  local over = (chatFrame:IsVisible() and chatFrame:IsMouseOver()) or self:IsMouseOver()
  local alpha = 1
  if profile.tabBarFade ~= false and not over and not self.alerting and not alertingTabs[self] then
    self.glassLeftAt = self.glassLeftAt or now
    local waited = now - self.glassLeftAt - (profile.chatHoldTime or 0)
    if waited >= 0 then
      local duration = profile.chatFadeOutDuration or 0
      alpha = duration > 0 and 1 - math.min(1, waited / duration) or 0
    end
  else
    self.glassLeftAt = nil
  end
  self.glassAlpha = alpha
  if math.abs(self:GetAlpha() - alpha) > 0.001 then self:SetAlpha(alpha) end
  alphaFadingTabs[self] = (alpha > 0 and alpha < 1) or nil
end

function ChatTabMixin:UpdateSelected(selected)
  local isSelected = (self.chatFrame == selected)
  if self:IsSeparate() then
    local now = GetTime()
    self:SeparateFade(now)
    self:UpdateStyle(isSelected)
    self:StepStyleFade(now)
    self:StepAlert(now)
    return
  end

  local hovered = Core.db.profile.tabBarFade == false or TabsHovered()
  local now = GetTime()
  local dock = _G.GeneralDockManager
  if dock and not dock:IsShown() then
    self.glassLeftAt, self.glassAlpha, self.glassWasHovered = nil, nil, false
    alphaFadingTabs[self] = nil
    if self:GetAlpha() < 0.999 then self:SetAlpha(1) end
    hovered = false
  elseif hovered then
    self.glassAlpha = nil
    if self:GetAlpha() < 0.999 then self:SetAlpha(1) end
    self.glassLeftAt = nil
  elseif self.glassWasHovered then
    self.glassLeftAt = now
    alphaFadingTabs[self] = true
  end
  self.glassWasHovered = hovered
  if self.glassLeftAt then
    local profile = Core.db.profile
    local waited = now - self.glassLeftAt - (profile.chatHoldTime or 0)
    local alpha, done = 1, false
    if waited >= 0 then
      local target = self.noMouseAlpha or (isSelected and _G.CHAT_FRAME_TAB_SELECTED_NOMOUSE_ALPHA
        or _G.CHAT_FRAME_TAB_NORMAL_NOMOUSE_ALPHA) or 0.4
      local duration = profile.chatFadeOutDuration or 0
      local k = duration > 0 and math.min(1, waited / duration) or 1
      alpha = 1 + (target - 1) * k
      done = k >= 1
    end
    self.glassAlpha = alpha
    alphaFadingTabs[self] = waited >= 0 or nil
    if math.abs(self:GetAlpha() - alpha) > 0.001 then self:SetAlpha(alpha) end
    if done then
      self.glassLeftAt = nil
      self.glassAlpha = nil
      alphaFadingTabs[self] = nil
    end
  else
    alphaFadingTabs[self] = nil
  end

  self:UpdateStyle(isSelected)
  self:StepStyleFade(now)
  if isSelected and alertingTabs[self] then
    self.glowColor = nil
    self.glow:Hide()
    self:HideAlert()
  end
  if isSelected and self.unread > 0 then
    self.unread = 0
    self:UpdateUnread()
  end
  self:StepAlert(now)
  if not isSelected then return end

  local style = CurrentStyle()
  local mode = style.line and "line"
    or (style.bar and Core.db.profile.tabLineAnimation ~= "off" and "bar")
  if mode and self:IsVisible() then
    if SelectedLine:Create() then
      SelectedLine:SetMode(mode)
      SelectedLine:Color(self.lineColor)
      SelectedLine:Follow(self)
    end
  else
    SelectedLine:Hide()
  end

  if BoxSlides(style) and self:IsVisible() then
    if SelectedBox:Create() then
      SelectedBox:Configure(style)
      SelectedBox:Follow(self)
    end
  else
    SelectedBox:Hide()
  end
end

Core.Components.CreateChatTab = function (slidingMessageFrame)
  local frame = _G[slidingMessageFrame.chatFrame:GetName().."Tab"]
  local object = Mixin(frame, ChatTabMixin)
  AceHook:Embed(object)
  object.HookScript = nil
  object:Init(slidingMessageFrame)
  return object
end
