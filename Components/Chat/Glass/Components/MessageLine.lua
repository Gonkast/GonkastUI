local Core, Constants = unpack(select(2, ...).Chat)

local Colors = Constants.COLORS

local HyperlinkClick = Constants.ACTIONS.HyperlinkClick
local HyperlinkEnter = Constants.ACTIONS.HyperlinkEnter
local HyperlinkLeave = Constants.ACTIONS.HyperlinkLeave

local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

local CreateColor = CreateColor
local CreateFrame = CreateFrame
local CreateObjectPool = CreateObjectPool
local hooksecurefunc = hooksecurefunc
local Mixin = Mixin

local MessageLineMixin = {}

local measureString

local function GetMeasureString()
  if measureString == nil then
    local frame = CreateFrame("Frame", nil, _G.UIParent)
    frame:Hide()
    measureString = frame:CreateFontString(nil, "ARTWORK", "GonkGlassMessageFont")
  end
  return measureString
end

local widthCache, cacheSize, cacheFont = {}, 0, nil
local MAX_CACHE = 4000
local ESTIMATE_MARGIN = 0.97
local FULL_BG_EDGE = 12

local function MeasureWidth(text)
  local fs = GetMeasureString()

  local file, size, flags = fs:GetFont()
  local font = tostring(file)..tostring(size)..tostring(flags)
  if font ~= cacheFont or cacheSize > MAX_CACHE then
    widthCache, cacheSize, cacheFont = {}, 0, font
  end

  local cached = widthCache[text]
  if cached then return cached end

  fs:SetText(text)
  local width = fs:GetUnboundedStringWidth()
  if issecretvalue and issecretvalue(width) then
    return nil
  end

  widthCache[text] = width
  cacheSize = cacheSize + 1
  return width
end

local function VisibleText(text)
  text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
  text = text:gsub("|cn.-:", "")
  text = text:gsub("|r", "")
  text = text:gsub("|H.-|h(.-)|h", "%1")
  text = text:gsub("|T.-|t", "MM")
  text = text:gsub("|A.-|a", "MM")
  text = text:gsub("||", "|")
  return text
end

local function EstimateNumLines(text, width, indent)
  if issecretvalue and issecretvalue(text) then return nil end
  if type(text) ~= "string" or width <= 0 then return nil end

  local visible = VisibleText(text)

  local total = MeasureWidth(visible)
  if total == nil then return nil end
  if total <= width then return 1 end

  local room = width * ESTIMATE_MARGIN
  local nextRoom = math.max(1, (width - (indent or 0)) * ESTIMATE_MARGIN)
  local lines, lineWidth = 1, 0
  for word in visible:gmatch("%S+%s*") do
    local bareWidth = MeasureWidth(word:match("^%S+"))
    local wordWidth = MeasureWidth(word)
    if bareWidth == nil or wordWidth == nil then return nil end

    if lineWidth > 0 and lineWidth + bareWidth > room then
      lines = lines + 1
      lineWidth = 0
      room = nextRoom
    end

    while wordWidth > room do
      lines = lines + 1
      wordWidth = wordWidth - room
      room = nextRoom
    end

    lineWidth = lineWidth + wordWidth
  end

  return lines
end

function MessageLineMixin:Init()
  self:SetWidth(Core.db.profile.frameWidth)
  self:SetFadeInDuration(Core.db.profile.chatFadeInDuration)
  self:SetFadeOutDuration(Core.db.profile.chatFadeOutDuration)

  self:ApplyBackground()

  if self.text == nil then
    self.text = self:CreateFontString(nil, "ARTWORK", "GonkGlassMessageFont")
  end
  self.text:SetPoint("LEFT", Constants.CHAT_TEXT_X, 0)
  self.text:SetWidth(Core.db.profile.frameWidth - Constants.CHAT_TEXT_X - Constants.TEXT_XPADDING)
  self.text:SetIndentedWordWrap(Core.db.profile.indentWordWrap)

  self:SetHyperlinksEnabled(true)

  local function Secret(value) return issecretvalue and issecretvalue(value) end

  self:SetScript("OnHyperlinkClick", function (_, link, text, button)
    if Secret(link) then
      pcall(_G.SetItemRef, link, text, button, self.chatFrame)
      return
    end
    Core:Dispatch(HyperlinkClick({link, text, button, self.chatFrame}))
  end)

  self:SetScript("OnHyperlinkEnter", function (_, link, text)
    if Secret(link) then return end
    if Core.db.profile.mouseOverTooltips then
      Core:Dispatch(HyperlinkEnter({link, text}))
    end
  end)

  self:SetScript("OnHyperlinkLeave", function (_, link)
    if Secret(link) then return end
    Core:Dispatch(HyperlinkLeave(link))
  end)

  if self.subscriptions == nil then
    self.subscriptions = {
      Core:Subscribe(UPDATE_CONFIG, function (key)
        if key == "chatFadeInDuration" then
          self:SetFadeInDuration(Core.db.profile.chatFadeInDuration)
        end

        if key == "chatFadeOutDuration" then
          self:SetFadeOutDuration(Core.db.profile.chatFadeOutDuration)
        end
      end)
    }
  end
end

function MessageLineMixin:ApplyBackground()
  local width = Core.db.profile.frameWidth
  local left, right = 50, math.min(width * 0.5, width - 50)
  if Core.db.profile.messageBackgroundFull then left, right = FULL_BG_EDGE, FULL_BG_EDGE end
  self:SetGradientBackground(left, right, Colors.black, Core.db.profile.chatBackgroundOpacity)
end

function MessageLineMixin:SetTopAlpha(alpha)
  if self.glassTopAlpha == alpha then return end
  self.glassTopAlpha = alpha
  self.text:SetAlpha(alpha)
end

local TOP_MASK = "Interface\\AddOns\\GonkastUI\\Components\\Chat\\Glass\\Assets\\topFadeMask"

function MessageLineMixin:SetTopMask(owner, height)
  if not self.leftBg then return end
  local textures = { self.leftBg, self.centerBg, self.rightBg }
  if not owner then
    if self.glassMasked then
      self.glassMasked = false
      for _, texture in ipairs(textures) do texture:RemoveMaskTexture(self.glassTopMask) end
    end
    return
  end
  local mask = self.glassTopMask
  if not mask then
    mask = self:CreateMaskTexture()
    mask:SetTexture(TOP_MASK, "CLAMP", "CLAMP")
    self.glassTopMask = mask
  end
  if self.glassMaskOwner ~= owner or self.glassMaskHeight ~= height then
    self.glassMaskOwner, self.glassMaskHeight = owner, height
    mask:ClearAllPoints()
    mask:SetPoint("TOPLEFT", owner, "TOPLEFT")
    mask:SetPoint("BOTTOMRIGHT", owner, "TOPRIGHT", 0, -height)
  end
  if not self.glassMasked then
    self.glassMasked = true
    for _, texture in ipairs(textures) do texture:AddMaskTexture(mask) end
  end
end

function MessageLineMixin:UpdateFrame()
  local Ypadding = self.text:GetLineHeight() * Core.db.profile.messageLinePadding
  local stringHeight = self.text:GetStringHeight()
  local free = false
  if issecretvalue and issecretvalue(stringHeight) then
    local lineHeight = self.text:GetLineHeight()
    local numLines = self.text.GetNumLines and self.text:GetNumLines()
    if not numLines or issecretvalue(numLines) or numLines < 1 then
      local textWidth = Core.db.profile.frameWidth - Constants.CHAT_TEXT_X - Constants.TEXT_XPADDING
      local indent = Core.db.profile.indentWordWrap and lineHeight or 0
      numLines = EstimateNumLines(self.text:GetText(), textWidth, indent)
      if not numLines then
        numLines, free = 1, true
      end
    end
    stringHeight = lineHeight * numLines + Core.db.profile.messageLeading * (numLines - 1)
  end
  local messageLineHeight = (stringHeight + Ypadding * 2)
  self:SetHeight(messageLineHeight)
  self.glassHeight = messageLineHeight
  self.glassLineHeight = self.text:GetLineHeight()

  self:SetWidth(Core.db.profile.frameWidth)
  self.text:SetWidth(Core.db.profile.frameWidth - Constants.CHAT_TEXT_X - Constants.TEXT_XPADDING)
  self.text:SetIndentedWordWrap(Core.db.profile.indentWordWrap)

  self:ApplyBackground()
  if self.glassTextX ~= Constants.CHAT_TEXT_X then
    self.glassTextX, self.glassFree = Constants.CHAT_TEXT_X, nil
  end
  self:SetFreeHeight(free, Ypadding)
  if self.isSeparator then self:SetSeparator(true) end
end

function MessageLineMixin:SetFreeHeight(free, padding)
  if self.glassFree == free and self.glassPadding == padding then return end
  self.glassFree, self.glassPadding = free, padding
  local x = Constants.CHAT_TEXT_X
  self.text:ClearAllPoints()
  if free then
    self.text:SetPoint("BOTTOMLEFT", x, padding)
  else
    self.text:SetPoint("LEFT", x, 0)
  end
  if self.leftBg then
    self.leftBg:ClearAllPoints()
    self.leftBg:SetPoint("BOTTOMLEFT")
    self.rightBg:ClearAllPoints()
    self.rightBg:SetPoint("BOTTOMRIGHT")
    if free then
      self.leftBg:SetPoint("TOPLEFT", self.text, "TOPLEFT", -x, padding)
      self.rightBg:SetPoint("TOPRIGHT", self.text, "TOPRIGHT", x, padding)
    else
      self.leftBg:SetPoint("TOPLEFT")
      self.rightBg:SetPoint("TOPRIGHT")
    end
  end
end

function MessageLineMixin:TopAnchor()
  if self.glassFree then
    return self.text, -Constants.CHAT_TEXT_X, self.glassPadding or 0
  end
  return self, 0, 0
end

function MessageLineMixin:LayoutHeight()
  local height = self.glassHeight or 0
  if self.glassFree then height = height + (self.glassLineHeight or 0) * 2 end
  return height
end

local SEPARATOR_GAP = 8
local SEPARATOR_ALPHA = 0.55

local function SeparatorText(text)
  if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return nil end
  if not text:find("Previous session", 1, true) then return nil end
  local core = text:match("^%-*%s*(Previous session.-)%s*%-*$")
  if not core and (text:find("separatorLine", 1, true) or text:find("\226\128\148", 1, true)) then
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    core = text:match("(Previous session.-%d%d:%d%d)") or text:match("(Previous session.-earlier)")
  end
  if not core then return nil end
  return (core:gsub(", ended ", " · "))
end
Core.Components.SeparatorText = SeparatorText

local function ColorSeparatorLines(fontString)
  local alpha = fontString:GetAlpha()
  if issecretvalue and issecretvalue(alpha) then alpha = 1 end
  if fontString.glassLineAlpha == alpha then return end
  fontString.glassLineAlpha = alpha
  local gold = Colors.apache
  fontString.glassLineClear = fontString.glassLineClear or CreateColor(gold.r, gold.g, gold.b, 0)
  fontString.glassLineStrong = fontString.glassLineStrong or CreateColor(gold.r, gold.g, gold.b, 0)
  fontString.glassLineStrong:SetRGBA(gold.r, gold.g, gold.b, SEPARATOR_ALPHA * alpha)
  fontString.glassLineLeft:SetGradient("HORIZONTAL", fontString.glassLineClear, fontString.glassLineStrong)
  fontString.glassLineRight:SetGradient("HORIZONTAL", fontString.glassLineStrong, fontString.glassLineClear)
end

local function DrawSeparatorLines(fontString, show)
  if not show then
    if fontString.glassLineLeft then
      fontString.glassLineLeft:Hide()
      fontString.glassLineRight:Hide()
    end
    return
  end

  if not fontString.glassLineLeft then
    for _, side in ipairs({ "Left", "Right" }) do
      local line = fontString:GetParent():CreateTexture(nil, "ARTWORK")
      line:SetColorTexture(1, 1, 1, 1)
      line:SetHeight(1)
      fontString["glassLine"..side] = line
    end
    local function Follow()
      if not fontString.glassSeparator then return end
      local shown = fontString:IsShown()
      fontString.glassLineLeft:SetShown(shown)
      fontString.glassLineRight:SetShown(shown)
      if shown then ColorSeparatorLines(fontString) end
    end
    hooksecurefunc(fontString, "SetAlpha", Follow)
    hooksecurefunc(fontString, "SetShown", Follow)
    hooksecurefunc(fontString, "Show", Follow)
    hooksecurefunc(fontString, "Hide", Follow)
  end

  local half = fontString:GetStringWidth() / 2 + SEPARATOR_GAP
  local left, right = fontString.glassLineLeft, fontString.glassLineRight
  left:ClearAllPoints()
  left:SetPoint("LEFT", fontString, "LEFT")
  left:SetPoint("RIGHT", fontString, "CENTER", -half, 0)
  right:ClearAllPoints()
  right:SetPoint("LEFT", fontString, "CENTER", half, 0)
  right:SetPoint("RIGHT", fontString, "RIGHT")
  fontString.glassLineAlpha = nil
  ColorSeparatorLines(fontString)
  for _, line in ipairs({ left, right }) do
    line:SetShown(fontString:IsShown())
  end
end
Core.Components.DrawSeparatorLines = DrawSeparatorLines

function MessageLineMixin:LayoutSeparator()
  local gold = Colors.apache
  for _, side in ipairs({ "Left", "Right" }) do
    local key = "separator"..side
    if not self[key] then
      self[key] = self:CreateTexture(nil, "ARTWORK")
      self[key]:SetColorTexture(1, 1, 1, 1)
      self[key]:SetHeight(side == "Left" and 3 or 1.25)
      self[key]:SetDrawLayer("ARTWORK", side == "Left" and 1 or 2)
      if self[key].SetSnapToPixelGrid then
        self[key]:SetSnapToPixelGrid(false)
        self[key]:SetTexelSnappingBias(0)
      end
    end
  end
  local from = Constants.CHAT_LABEL_X + self.text:GetStringWidth() + SEPARATOR_GAP
  self.separatorLeft:ClearAllPoints()
  self.separatorLeft:SetPoint("LEFT", from - 1, 0)
  self.separatorLeft:SetPoint("RIGHT")
  self.separatorLeft:SetGradient("HORIZONTAL",
    CreateColor(0, 0, 0, 0.55), CreateColor(0, 0, 0, 0))
  self.separatorRight:ClearAllPoints()
  self.separatorRight:SetPoint("LEFT", from, 0)
  self.separatorRight:SetPoint("RIGHT")
  self.separatorRight:SetGradient("HORIZONTAL",
    CreateColor(gold.r, gold.g, gold.b, 0.9), CreateColor(gold.r, gold.g, gold.b, 0))
end

function MessageLineMixin:SetSeparator(isSeparator)
  self.isSeparator = isSeparator
  self.text:SetJustifyH("LEFT")
  if isSeparator then
    self.text:ClearAllPoints()
    self.text:SetPoint("LEFT", Constants.CHAT_LABEL_X, 0)
    self.glassLabel = true
  elseif self.glassLabel then
    self.glassLabel, self.glassFree = nil, nil
    self.text:ClearAllPoints()
    self.text:SetPoint("LEFT", Constants.CHAT_TEXT_X, 0)
  end
  for _, texture in ipairs({ self.leftBg, self.centerBg, self.rightBg }) do
    if texture then texture:SetShown(not isSeparator) end
  end
  if isSeparator then
    self.text:SetTextColor(Constants.SeparatorColor())
    self:LayoutSeparator()
  end
  if self.separatorLeft then
    self.separatorLeft:SetShown(isSeparator)
    self.separatorRight:SetShown(isSeparator)
  end
end

function MessageLineMixin:UpdateTextures()
  self:ApplyBackground()
  if self.isSeparator then self:SetSeparator(true) end
end

local function CreateMessageLine(parent)
  local FadingFrameMixin = Core.Components.FadingFrameMixin
  local GradientBackgroundMixin = Core.Components.GradientBackgroundMixin

  local frame = CreateFrame("Frame", nil, parent)
  local object = Mixin(frame, FadingFrameMixin, GradientBackgroundMixin, MessageLineMixin)

  FadingFrameMixin.Init(object)
  GradientBackgroundMixin.Init(object)
  MessageLineMixin.Init(object)

  return object
end

local function CreateMessageLinePool(parent)
  return CreateObjectPool(
    function () return CreateMessageLine(parent) end,
    function (_, message)
      message:QuickHide()
    end
  )
end

Core.Components.CreateMessageLine = CreateMessageLine
Core.Components.CreateMessageLinePool = CreateMessageLinePool
