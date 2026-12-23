local Core, Constants = unpack(select(2, ...).Chat)

local AceHook = Core.Libs.AceHook

local Colors = Constants.COLORS

local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

local CreateColor = CreateColor
local Mixin = Mixin
local C_Timer = C_Timer

local ASSETS = "Interface\\AddOns\\GonkastUI\\Components\\Chat\\Glass\\Assets\\Tabs\\"
local SLICE_MARGIN = 8

local function SetShape(texture, file)
  texture:SetTexture(ASSETS..file)
  if texture.SetTextureSliceMargins then
    texture:SetTextureSliceMargins(SLICE_MARGIN, SLICE_MARGIN, SLICE_MARGIN, SLICE_MARGIN)
    if texture.SetTextureSliceMode and _G.Enum and _G.Enum.UITextureSliceMode then
      texture:SetTextureSliceMode(_G.Enum.UITextureSliceMode.Stretched)
    end
  end
end

local function Readable(value)
  return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

local EditBoxMixin = {}

local LINE_ALPHA = 0.8
local LINE_HEIGHT = 2

function EditBoxMixin:GlassApplyInsets()
  local headerWidth = self.header:GetStringWidth()
  if issecretvalue and issecretvalue(headerWidth) then return end
  local Ypadding = self.header:GetLineHeight() * 0.66
  local emoteRoom = self.emoteButton and self.emoteButton:IsShown() and 20 or 0
  self.glassSettingInsets = true
  self:SetTextInsets(headerWidth + Constants.CHAT_TEXT_X - Constants.CHAT_LABEL_X, 8 + emoteRoom, Ypadding, Ypadding)
  self.glassSettingInsets = false
end

function EditBoxMixin:UpdateStyle()
  local style = Core.db.profile.editBoxStyle
  local opacity = Core.db.profile.editBoxBackgroundOpacity
  local minimal = style ~= "solid" and style ~= "framed"

  self.glassBg:SetShown(style == "solid")
  self.frameBg:SetShown(style == "framed")
  self.frameBorder:SetShown(style == "framed")

  self:SetGradientBackground(50, 250, Colors.codGray, opacity)
  for _, texture in ipairs({ self.leftBg, self.centerBg, self.rightBg, self.lineLeft, self.lineRight }) do
    texture:SetShown(minimal)
  end

  self.frameBg:SetVertexColor(Colors.codGray.r, Colors.codGray.g, Colors.codGray.b, opacity)
  self:UpdateBorderColor()
end

function EditBoxMixin:UpdateBorderColor()
  local r, g, b = self.header:GetTextColor()
  if not r or (issecretvalue and issecretvalue(r)) then
    r, g, b = Colors.apache.r, Colors.apache.g, Colors.apache.b
  end
  self.frameBorder:SetVertexColor(r, g, b, 0.9)

  self.lineLeft:SetGradient("HORIZONTAL", CreateColor(r, g, b, LINE_ALPHA), CreateColor(r, g, b, LINE_ALPHA / 2))
  self.lineRight:SetGradient("HORIZONTAL", CreateColor(r, g, b, LINE_ALPHA / 2), CreateColor(r, g, b, 0))
end

local PICKER_COLUMNS, PICKER_CELL, PICKER_ICON, PICKER_PAD = 6, 26, 20, 6

function EditBoxMixin:CreateEmotePicker()
  local TP = Core:GetModule("TextProcessing")
  local picks = TP.EMOTE_PICKS
  if not picks then return end

  local button = _G.CreateFrame("Frame", nil, self)
  button:SetSize(16, 16)
  button:SetPoint("RIGHT", -6, 0)
  button:EnableMouse(false)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetAllPoints()
  button.icon:SetAlpha(0.8)
  self.emoteButton = button

  local panel = _G.CreateFrame("Frame", nil, self)
  panel:SetFrameStrata("DIALOG")
  panel:EnableMouse(false)
  local rows = math.ceil(#picks / PICKER_COLUMNS)
  panel:SetSize(PICKER_COLUMNS * PICKER_CELL + PICKER_PAD * 2, rows * PICKER_CELL + PICKER_PAD * 2)
  panel:SetPoint("BOTTOMRIGHT", button, "TOPRIGHT", PICKER_PAD, 8)
  panel:Hide()
  local panelBg = panel:CreateTexture(nil, "BACKGROUND")
  panelBg:SetAllPoints()
  SetShape(panelBg, "tabBackground")
  panelBg:SetVertexColor(Colors.codGray.r, Colors.codGray.g, Colors.codGray.b, 0.92)
  local panelBorder = panel:CreateTexture(nil, "BORDER")
  panelBorder:SetAllPoints()
  SetShape(panelBorder, "tabBorder")
  panelBorder:SetVertexColor(Colors.apache.r, Colors.apache.g, Colors.apache.b, 0.6)

  local icons, cells = {}, {}
  for i, pick in ipairs(picks) do
    local cell = _G.CreateFrame("Frame", nil, panel)
    cell:SetSize(PICKER_CELL, PICKER_CELL)
    cell:SetPoint("TOPLEFT", PICKER_PAD + ((i - 1) % PICKER_COLUMNS) * PICKER_CELL,
      -PICKER_PAD - math.floor((i - 1) / PICKER_COLUMNS) * PICKER_CELL)
    cell:EnableMouse(false)
    local highlight = cell:CreateTexture(nil, "OVERLAY")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.12)
    highlight:Hide()
    cell.highlight, cell.code = highlight, pick[2]
    local icon = cell:CreateTexture(nil, "ARTWORK")
    icon:SetSize(PICKER_ICON, PICKER_ICON)
    icon:SetPoint("CENTER")
    icons[i] = icon
    cells[i] = cell
  end

  local hovered
  local function Hover(cell)
    if cell == hovered then return end
    if hovered then hovered.highlight:Hide() end
    hovered = cell
    if cell then
      cell.highlight:Show()
      _G.GameTooltip:SetOwner(cell, "ANCHOR_TOP")
      _G.GameTooltip:SetText(cell.code)
      _G.GameTooltip:Show()
    else
      _G.GameTooltip:Hide()
    end
  end
  local function CellUnderMouse()
    for _, cell in ipairs(cells) do
      if cell:IsMouseOver() then return cell end
    end
  end
  panel:SetScript("OnUpdate", function () Hover(CellUnderMouse()) end)

  local insets
  panel:SetScript("OnShow", function ()
    panel.cursor = self:GetCursorPosition()
    insets = { self:GetHitRectInsets() }
    local reach = panel:GetHeight() + 16
    local ok, top, boxTop = pcall(function () return panel:GetTop(), self:GetTop() end)
    if ok and Readable(top) and Readable(boxTop) and top > boxTop then reach = top - boxTop end
    self:SetHitRectInsets(insets[1] or 0, insets[2] or 0, -reach, insets[4] or 0)
  end)
  panel:SetScript("OnHide", function ()
    Hover(nil)
    if insets then
      self:SetHitRectInsets(insets[1] or 0, insets[2] or 0, insets[3] or 0, insets[4] or 0)
      insets = nil
    end
  end)

  local function Refresh()
    local on = (Core.db.profile.emoteStyle == "glass" or Core.db.profile.emoteStyle == "classic")
      and Core.db.profile.emoteButton
    button:SetShown(on)
    if not on then panel:Hide() end
    local path, r, g, b = TP:EmoteTexture("smile")
    button.icon:SetTexture(path)
    button.icon:SetVertexColor(r or 1, g or 1, b or 1)
    for i, pick in ipairs(picks) do
      local file, ir, ig, ib = TP:EmoteTexture(pick[1])
      icons[i]:SetTexture(file)
      icons[i]:SetVertexColor(ir or 1, ig or 1, ib or 1)
    end
    self:GlassApplyInsets()
  end

  local hookScript = getmetatable(self).__index.HookScript
  hookScript(self, "OnMouseUp", function ()
    if button:IsShown() and button:IsMouseOver() then
      panel:SetShown(not panel:IsShown())
      return
    end
    local cell = panel:IsShown() and CellUnderMouse()
    if cell then
      local cursor = panel.cursor
      panel:Hide()
      if cursor then self:SetCursorPosition(cursor) end
      self:Insert(cell.code.." ")
    end
  end)
  hookScript(self, "OnEnterPressed", function () panel:Hide() end)
  hookScript(self, "OnEscapePressed", function () panel:Hide() end)
  hookScript(self, "OnHide", function () panel:Hide() end)

  Core:Subscribe(UPDATE_CONFIG, function (key)
    if key == "emoteStyle" or key == "emoteButton" then Refresh() end
  end)
  Refresh()
end

function EditBoxMixin:Init(parent)
  for _, part in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
    local texture = _G[self:GetName()..part]
    if texture then
      texture:Hide()
      texture:SetAlpha(0)
      self:SecureHook(texture, "Show", function () texture:Hide() end)
      self:SecureHook(texture, "SetShown", function (_, shown)
        if shown then texture:Hide() end
      end)
      self:SecureHook(texture, "SetAlpha", function (_, alpha)
        if alpha ~= 0 then texture:SetAlpha(0) end
      end)
    end
  end

  self:ClearAllPoints()

  self:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", Constants.CHAT_LABEL_X, Core.db.profile.editBoxAnchor.yOfs)

  if Core.db.profile.editBoxAnchor.position == "ABOVE" then
    self:ClearAllPoints()
    self:SetPoint("BOTTOMLEFT", parent, "TOPLEFT", Constants.CHAT_LABEL_X, Core.db.profile.editBoxAnchor.yOfs)
  end

  self:SetFontObject("GonkGlassEditBoxFont")
  self:SetWidth(Core.db.profile.frameWidth - Constants.CHAT_LABEL_X)
  self.header:SetFontObject("GonkGlassEditBoxFont")
  self.header:SetPoint("LEFT", Constants.CHAT_TEXT_X - Constants.CHAT_LABEL_X, 0)

  local bg = self:CreateTexture(nil, "BACKGROUND")
  bg:SetColorTexture(
    Colors.codGray.r, Colors.codGray.g, Colors.codGray.b, Core.db.profile.editBoxBackgroundOpacity
  )
  bg:SetAllPoints()
  self.glassBg = bg

  self.frameBg = self:CreateTexture(nil, "BACKGROUND")
  self.frameBg:SetAllPoints()
  SetShape(self.frameBg, "tabBackground")
  self.frameBorder = self:CreateTexture(nil, "BORDER")
  self.frameBorder:SetAllPoints()
  SetShape(self.frameBorder, "tabBorder")

  self.lineLeft = self:CreateTexture(nil, "BORDER")
  self.lineLeft:SetColorTexture(1, 1, 1, 1)
  self.lineLeft:SetHeight(LINE_HEIGHT)
  self.lineLeft:SetPoint("BOTTOMLEFT")
  self.lineLeft:SetPoint("BOTTOMRIGHT", self, "BOTTOM")
  self.lineRight = self:CreateTexture(nil, "BORDER")
  self.lineRight:SetColorTexture(1, 1, 1, 1)
  self.lineRight:SetHeight(LINE_HEIGHT)
  self.lineRight:SetPoint("BOTTOMLEFT", self, "BOTTOM")
  self.lineRight:SetPoint("BOTTOMRIGHT")

  self:SecureHook(self.header, "SetTextColor", function ()
    self:UpdateBorderColor()
  end)
  self:UpdateStyle()

  local Ypadding = self.header:GetLineHeight() * 0.66
  self:SetHeight(self.header:GetLineHeight() + Ypadding * 2)

  self:SecureHook(self, "SetTextInsets", function ()
    if not self.glassSettingInsets then self:GlassApplyInsets() end
  end)

  self:CreateEmotePicker()
  self:GlassApplyInsets()

  local introAg = self:CreateAnimationGroup()
  local fadeIn = introAg:CreateAnimation("Alpha")
  fadeIn:SetFromAlpha(0)
  fadeIn:SetToAlpha(1)
  fadeIn:SetDuration(0.2)
  fadeIn:SetSmoothing("OUT")
  self.glassIntro = introAg

  self.glassInitialized = false

  getmetatable(self).__index.HookScript(self, "OnShow", function ()
    if self.glassInitialized then
      if self:GetAlpha() < 1 then self:SetAlpha(1) end
      if not introAg:IsPlaying() then introAg:Play() end
      C_Timer.After(0.5, function ()
        if introAg:IsPlaying() then introAg:Stop() end
        if self:HasFocus() and self:GetAlpha() < 1 then self:SetAlpha(1) end
      end)
    else
      self.glassInitialized = true
    end
  end)

  if not self:IsHooked(self, "SetAlpha") then
    local restoring = false
    self:SecureHook(self, "SetAlpha", function (_, alpha)
      if restoring or not alpha or alpha >= 1 or not self:HasFocus() then return end
      restoring = true
      self:SetAlpha(1)
      restoring = false
    end)
    getmetatable(self).__index.HookScript(self, "OnEditFocusGained", function ()
      if self:GetAlpha() < 1 then self:SetAlpha(1) end
    end)
  end

  Core:Subscribe(UPDATE_CONFIG, function (key)
    if key == "font" or key == "editBoxFontSize" then
      Ypadding = self.header:GetLineHeight() * 0.66
      self:SetHeight(self.header:GetLineHeight() + Ypadding * 2)
      self:GlassApplyInsets()
    end

    if key == "frameWidth" then
      self:SetWidth(Core.db.profile.frameWidth - Constants.CHAT_LABEL_X)
    end

    if key == "editBoxBackgroundOpacity" then
      bg:SetColorTexture(
        Colors.codGray.r, Colors.codGray.g, Colors.codGray.b, Core.db.profile.editBoxBackgroundOpacity
      )
      self:UpdateStyle()
    end

    if key == "editBoxStyle" then
      self:UpdateStyle()
    end

    if key == "editBoxAnchor" then
      if Core.db.profile.editBoxAnchor.position == "ABOVE" then
        self:ClearAllPoints()
        self:SetPoint("BOTTOMLEFT", parent, "TOPLEFT", Constants.CHAT_LABEL_X, Core.db.profile.editBoxAnchor.yOfs)
      else
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", Constants.CHAT_LABEL_X, Core.db.profile.editBoxAnchor.yOfs)
      end
    end
  end)
end

local TYPED_LINES = 32

local function TypedLines()
  Core.db.char.typedHistory = Core.db.char.typedHistory or {}
  return Core.db.char.typedHistory
end

local restoring = false

local function RememberLine(text)
  if restoring or type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return end
  if text == "" then return end
  local lines = TypedLines()
  for i = #lines, 1, -1 do
    if lines[i] == text then table.remove(lines, i) end
  end
  table.insert(lines, text)
  while #lines > TYPED_LINES do
    table.remove(lines, 1)
  end
end

local PROTECTED = {
  target = true, tar = true, focus = true, cast = true, use = true, castsequence = true,
  castrandom = true, userandom = true, assist = true, startattack = true, stopattack = true,
  cleartarget = true, clearfocus = true, targetenemy = true, targetfriend = true,
  targetparty = true, targetraid = true, targetlasttarget = true, targetexact = true,
  petattack = true, click = true, stopcasting = true, cancelaura = true, cancelform = true,
  equip = true, equipslot = true, swapactionbar = true, changeactionbar = true,
}
local function Recallable(text)
  if type(text) ~= "string" or text:sub(1, 1) ~= "/" then return true end
  if text:find("%s") then return false end
  local command = text:match("^/(%S+)")
  if not command then return true end
  command = command:lower()
  local IsSecure = _G.IsSecureCmd
  if IsSecure then
    local ok, secure = pcall(IsSecure, "/"..command)
    if ok then return not secure end
  end
  return not PROTECTED[command]
end

local function Browse(box, step)
  local lines = TypedLines()
  if #lines == 0 then return end
  if not box.glassHistoryIndex then
    box.glassHistoryIndex = #lines + 1
    box.glassHistoryDraft = box:GetText()
  end
  local index = box.glassHistoryIndex
  repeat
    index = math.max(1, math.min(#lines + 1, index + step))
  until index > #lines or Recallable(lines[index]) or index == 1
  if index <= #lines and not Recallable(lines[index]) then return end
  if index == box.glassHistoryIndex then return end
  box.glassHistoryIndex = index
  box.glassBrowsing = true
  box:SetText(lines[index] or box.glassHistoryDraft or "")
  box.glassBrowsing = false
  box:SetCursorPosition(#box:GetText())
end

local function KeepArrows(box)
  if box.SetAltArrowKeyMode then
    box:SetAltArrowKeyMode(Core.db.profile.arrowKeyHistory == false)
  end
end

local function ArrowKeyHistory()
  for i = 1, (_G.NUM_CHAT_WINDOWS or 10) do
    local editBox = _G["ChatFrame"..i.."EditBox"]
    if editBox then KeepArrows(editBox) end
    if editBox and editBox.AddHistoryLine and not editBox.glassArrowHooked then
      editBox.glassArrowHooked = true

      restoring = true
      for _, text in ipairs(TypedLines()) do
        editBox:AddHistoryLine(text)
      end
      restoring = false
      hooksecurefunc(editBox, "AddHistoryLine", function (_, text)
        RememberLine(text)
      end)

      editBox:HookScript("OnKeyDown", function (box, key)
        if Core.db.profile.arrowKeyHistory == false or IsAltKeyDown() then return end
        if key == "UP" then
          Browse(box, -1)
        elseif key == "DOWN" then
          Browse(box, 1)
        end
      end)
      editBox:HookScript("OnTextChanged", function (box, userInput)
        if userInput and not box.glassBrowsing then
          box.glassHistoryIndex = nil
        end
      end)
      editBox:HookScript("OnEditFocusGained", function (box)
        box.glassHistoryIndex = nil
        KeepArrows(box)
      end)
    end
  end
end

Core.Components.CreateEditBox = function (parent)
  ArrowKeyHistory()
  Core:Subscribe(UPDATE_CONFIG, function (key)
    if key == "arrowKeyHistory" then
      ArrowKeyHistory()
    end
  end)
  local GradientBackgroundMixin = Core.Components.GradientBackgroundMixin
  local object = Mixin(_G.ChatFrame1EditBox, GradientBackgroundMixin, EditBoxMixin)
  AceHook:Embed(object)
  object.HookScript = nil
  GradientBackgroundMixin.Init(object)
  object:Init(parent)
  return object
end
