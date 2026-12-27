local Core, Constants, Utils = unpack(select(2, ...).Chat)
local UIManager = Core:GetModule("UIManager")

local CreateChatButtons = Core.Components.CreateChatButtons
local CreateChatDock = Core.Components.CreateChatDock
local CreateChatTab = Core.Components.CreateChatTab
local CreateEditBox = Core.Components.CreateEditBox
local CreateMainContainerFrame = Core.Components.CreateMainContainerFrame
local CreateMoverDialog = Core.Components.CreateMoverDialog
local CreateMoverFrame = Core.Components.CreateMoverFrame
local CreateSlidingMessageFramePool = Core.Components.CreateSlidingMessageFramePool

local BNToastFrame = BNToastFrame
local ChatAlertFrame = ChatAlertFrame
local CreateColor = CreateColor
local CreateFrame = CreateFrame
local hooksecurefunc = hooksecurefunc
local FCFDock_GetSelectedWindow = FCFDock_GetSelectedWindow
local FCF_RestorePositionAndDimensions = FCF_RestorePositionAndDimensions
local GENERAL_CHAT_DOCK = GENERAL_CHAT_DOCK
local GetChatWindowInfo = GetChatWindowInfo
local GetCVar = C_CVar and C_CVar.GetCVar or GetCVar
local NUM_CHAT_WINDOWS = NUM_CHAT_WINDOWS
local SetCVar = C_CVar and C_CVar.SetCVar or SetCVar
local UIParent = UIParent

local TABS_CHECK_EVERY = 0.03
local IDLE_CHECK_EVERY = 0.1
local HIDE_CHECK_EVERY = 0.25
local FRAME_EVERY = 0.03

function UIManager:OnInitialize()
  self.state = {
    frames = {},
    tabs = {},
    temporaryFrames = {},
    temporaryTabs = {}
  }
end

local function OpenSeparate(smf)
  if not (smf.state and smf.state.detached) then return false end
  local chatFrame = smf.chatFrame
  if not chatFrame or chatFrame:IsShown() or chatFrame.minimized then return true end
  local minimized = chatFrame.GetName and _G[(chatFrame:GetName() or "").."Minimized"]
  return minimized and minimized:IsShown() or false
end

function UIManager:IsSeparateWindow(chatFrame)
  for _, list in ipairs({ self.state.frames, self.state.temporaryFrames }) do
    for _, smf in pairs(list) do
      if smf.chatFrame == chatFrame then return OpenSeparate(smf) end
    end
  end
  return false
end

function UIManager:HasSeparateWindow()
  for _, list in ipairs({ self.state.frames, self.state.temporaryFrames }) do
    for _, smf in pairs(list) do
      if OpenSeparate(smf) and not smf.state.isCombatLog then return true end
    end
  end
  return false
end

local TOAST_FADE = 80
local TOAST_FADE_STEPS = 8
local TOAST_LINE_ALPHA = 0.55

function UIManager:StyleToast()
  local toast = BNToastFrame
  if not toast or toast.glassStyled then return end
  toast.glassStyled = true
  local Colors = Constants.COLORS
  local gold = Colors.apache

  local function HideBox()
    if toast.SetBackdropColor then
      toast:SetBackdropColor(0, 0, 0, 0)
      toast:SetBackdropBorderColor(0, 0, 0, 0)
    end
  end
  HideBox()

  local dark = Colors.codGray
  local center = toast:CreateTexture(nil, "BACKGROUND")
  local steps = { Left = {}, Right = {} }
  for side, list in pairs(steps) do
    for i = 1, TOAST_FADE_STEPS do
      local texture = toast:CreateTexture(nil, "BACKGROUND")
      texture:SetColorTexture(1, 1, 1, 1)
      texture:SetWidth(TOAST_FADE / TOAST_FADE_STEPS)
      texture:SetPoint("TOP")
      texture:SetPoint("BOTTOM")
      local offset = (i - 1) * TOAST_FADE / TOAST_FADE_STEPS
      if side == "Left" then
        texture:SetPoint("LEFT", toast, "LEFT", offset, 0)
      else
        texture:SetPoint("RIGHT", toast, "RIGHT", -offset, 0)
      end
      list[i] = texture
    end
  end
  center:SetPoint("TOPLEFT", steps.Left[TOAST_FADE_STEPS], "TOPRIGHT")
  center:SetPoint("BOTTOMRIGHT", steps.Right[TOAST_FADE_STEPS], "BOTTOMLEFT")
  local function Curve(t) return t * t * (3 - 2 * t) end
  local function Background()
    local opacity = math.min(0.85, Core.db.profile.chatBackgroundOpacity + 0.3)
    center:SetColorTexture(dark.r, dark.g, dark.b, opacity)
    for i = 1, TOAST_FADE_STEPS do
      local outer = CreateColor(dark.r, dark.g, dark.b, opacity * Curve((i - 1) / TOAST_FADE_STEPS))
      local inner = CreateColor(dark.r, dark.g, dark.b, opacity * Curve(i / TOAST_FADE_STEPS))
      steps.Left[i]:SetGradient("HORIZONTAL", outer, inner)
      steps.Right[i]:SetGradient("HORIZONTAL", inner, outer)
    end
  end
  Background()

  for _, side in ipairs({ "Left", "Right" }) do
    local line = toast:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 1)
    line:SetHeight(1)
    toast["glassLine"..side] = line
  end
  toast.glassLineLeft:SetPoint("TOPLEFT", toast, "TOPLEFT", 0, 0)
  toast.glassLineLeft:SetPoint("TOPRIGHT", toast, "TOP", 0, 0)
  toast.glassLineRight:SetPoint("TOPLEFT", toast, "TOP", 0, 0)
  toast.glassLineRight:SetPoint("TOPRIGHT", toast, "TOPRIGHT", 0, 0)
  toast.glassLineLeft:SetGradient("HORIZONTAL",
    CreateColor(gold.r, gold.g, gold.b, 0), CreateColor(gold.r, gold.g, gold.b, TOAST_LINE_ALPHA))
  toast.glassLineRight:SetGradient("HORIZONTAL",
    CreateColor(gold.r, gold.g, gold.b, TOAST_LINE_ALPHA), CreateColor(gold.r, gold.g, gold.b, 0))

  if toast.glow then toast.glow:SetVertexColor(gold.r, gold.g, gold.b) end

  local close = toast.CloseButton
  if close then
    close:SetAlpha(0)
    close:EnableMouse(false)
  end

  local function Fonts()
    local file = Core.Libs.LSM:Fetch(Core.Libs.LSM.MediaType.FONT, Core.db.profile.font)
    for _, key in ipairs({ "TopLine", "MiddleLine", "BottomLine", "DoubleLine" }) do
      local text = toast[key]
      if text then
        if not text.glassSize then text.glassSize = select(2, text:GetFont()) end
        text:SetFont(file, text.glassSize or 12, Core.db.profile.fontFlags)
        text:SetShadowColor(0, 0, 0, 1)
        text:SetShadowOffset(1, -1)
      end
    end
  end
  Fonts()

  if toast.ShowToast then
    hooksecurefunc(toast, "ShowToast", HideBox)
  end

  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG, function (key)
    if key == "font" or key == "fontFlags" then Fonts() end
    if key == "chatBackgroundOpacity" then Background() end
  end)
end

local ALERT_ART_SHARE = 0.6
local ALERT_ROUND_ICON_SIZE = 48
local ALERT_FADE_LEFT = 0.2
local ALERT_FADE_RIGHT = 0.35
local ALERT_DARK_TEXT = 0.35
local ALERT_SHIELD = "Interface\\AddOns\\GonkastUI\\Components\\Chat\\Glass\\Assets\\achievementShield"

local function StyleShield(frame, on)
  local shield = frame.Shield
  local icon = shield and shield.Icon
  if not icon or not icon.SetTexture or not icon.IsObjectType or not icon:IsObjectType("Texture") then return end
  if not on then
    local saved = icon.glassShield
    if saved then
      icon.glassShield = nil
      if saved.atlas then
        icon:SetAtlas(saved.atlas)
      else
        icon:SetTexture(saved.file)
        icon:SetTexCoord(unpack(saved.coords))
      end
    end
    return
  end
  if not icon.glassShield then
    icon.glassShield = { atlas = icon.GetAtlas and icon:GetAtlas(), file = icon:GetTexture(), coords = { icon:GetTexCoord() } }
  end
  icon:SetTexture(ALERT_SHIELD)
  icon:SetTexCoord(0, 1, 0, 1)
  local points = shield.Points
  if points and points.SetFont then
    local file = Core.Libs.LSM:Fetch(Core.Libs.LSM.MediaType.FONT, Core.db.profile.font)
    if not points.glassSize then points.glassSize = select(2, points:GetFont()) end
    points:SetFont(file, points.glassSize or 12, Core.db.profile.fontFlags)
    points:SetShadowColor(0, 0, 0, 1)
    points:SetShadowOffset(1, -1)
  end
end

local function StyleAlert(frame)
  if not frame then return end
  if not Core.db.profile.alertStyle then
    for _, region in ipairs(frame.glassHidden or {}) do
      region.glassAlertHidden = nil
      region:Show()
    end
    frame.glassHidden = nil
    if frame.Icon and frame.Icon.SetTexCoord and frame.Icon:IsObjectType("Texture") then
      pcall(frame.Icon.SetTexCoord, frame.Icon, 0, 1, 0, 1)
    end
    for _, part in ipairs(frame.glassIconBorder or {}) do part:Hide() end
    StyleShield(frame, false)
    for _, region in ipairs({ frame:GetRegions() }) do
      local color = region.glassDarkColor
      if color then
        region.glassDarkColor = nil
        region:SetTextColor(color[1], color[2], color[3], color[4])
      end
    end
    for _, key in ipairs({ "leftBg", "rightBg", "centerBg", "glassLineLeft", "glassLineRight", "glassLineBottomLeft", "glassLineBottomRight" }) do
      if frame[key] then frame[key]:Hide() end
    end
    return
  end
  for _, key in ipairs({ "leftBg", "rightBg", "centerBg", "glassLineLeft", "glassLineRight", "glassLineBottomLeft", "glassLineBottomRight" }) do
    if frame[key] then frame[key]:Show() end
  end
  frame.glassHidden = frame.glassHidden or {}
  local Colors = Constants.COLORS
  local gold = Colors.apache
  local width = frame:GetWidth()
  if (issecretvalue and issecretvalue(width)) or not width or width <= 0 then return end

  for _, region in ipairs({ frame:GetRegions() }) do
    if region:IsObjectType("Texture") and region ~= frame.leftBg and region ~= frame.rightBg
      and region ~= frame.centerBg and region ~= frame.glassLineLeft and region ~= frame.glassLineRight then
      local layer = region:GetDrawLayer()
      local regionWidth = region:GetWidth()
      if issecretvalue and issecretvalue(regionWidth) then regionWidth = nil end
      if (layer == "BACKGROUND" or layer == "BORDER") and regionWidth and regionWidth >= width * ALERT_ART_SHARE then
        if not region.glassAlertHidden then
          region.glassAlertHidden = true
          table.insert(frame.glassHidden, region)
        end
        if not region.glassAlertHooked then
          region.glassAlertHooked = true
          local function KeepHidden()
            if region.glassAlertHidden and Core.db.profile.alertStyle and region:IsShown() then region:Hide() end
          end
          hooksecurefunc(region, "Show", KeepHidden)
          hooksecurefunc(region, "SetShown", KeepHidden)
        end
        region:Hide()
      end
    elseif region:IsObjectType("FontString") then
      local file = Core.Libs.LSM:Fetch(Core.Libs.LSM.MediaType.FONT, Core.db.profile.font)
      if not region.glassSize then region.glassSize = select(2, region:GetFont()) end
      region:SetFont(file, region.glassSize or 12, Core.db.profile.fontFlags)
      region:SetShadowColor(0, 0, 0, 1)
      region:SetShadowOffset(1, -1)
      local r, g, b, a = region:GetTextColor()
      if r and not (issecretvalue and issecretvalue(r))
        and 0.2126 * r + 0.7152 * g + 0.0722 * b < ALERT_DARK_TEXT then
        region.glassDarkColor = { r, g, b, a }
        region:SetTextColor(gold.r, gold.g, gold.b, a)
      end
    end
  end

  StyleShield(frame, true)

  local opacity = math.min(0.9, Core.db.profile.chatBackgroundOpacity + 0.45)
  Core.Components.GradientBackgroundMixin.SetGradientBackground(frame, width * ALERT_FADE_LEFT, width * ALERT_FADE_RIGHT, Colors.codGray, opacity)
  for _, texture in ipairs({ frame.leftBg, frame.centerBg, frame.rightBg }) do
    texture:SetDrawLayer("BACKGROUND", -8)
  end
  for _, texture in ipairs({ frame.leftBg, frame.rightBg }) do
    texture:SetPoint(texture == frame.leftBg and "TOPLEFT" or "TOPRIGHT", 0, -8)
    texture:SetPoint(texture == frame.leftBg and "BOTTOMLEFT" or "BOTTOMRIGHT", 0, 8)
  end

  if not frame.glassLineLeft then
    local function Line(name, edge, alpha)
      local left, right = frame:CreateTexture(nil, "ARTWORK"), frame:CreateTexture(nil, "ARTWORK")
      for _, line in ipairs({ left, right }) do
        line:SetColorTexture(1, 1, 1, 1)
        line:SetHeight(1)
      end
      local y = edge == "TOP" and -8 or 8
      left:SetPoint(edge.."LEFT", frame, edge.."LEFT", 0, y)
      left:SetPoint(edge.."RIGHT", frame, edge, 0, y)
      right:SetPoint(edge.."LEFT", frame, edge, 0, y)
      right:SetPoint(edge.."RIGHT", frame, edge.."RIGHT", 0, y)
      left:SetGradient("HORIZONTAL", CreateColor(gold.r, gold.g, gold.b, 0), CreateColor(gold.r, gold.g, gold.b, alpha))
      right:SetGradient("HORIZONTAL", CreateColor(gold.r, gold.g, gold.b, alpha), CreateColor(gold.r, gold.g, gold.b, 0))
      frame["glassLine"..name.."Left"], frame["glassLine"..name.."Right"] = left, right
    end
    Line("", "TOP", TOAST_LINE_ALPHA)
    Line("Bottom", "BOTTOM", TOAST_LINE_ALPHA * 0.5)
  end

  local border = frame.IconBorder
  if border and border.Hide then
    if not border.glassAlertHooked then
      border.glassAlertHooked = true
      local function KeepHidden()
        if Core.db.profile.alertStyle and border:IsShown() then border:Hide() end
      end
      hooksecurefunc(border, "Show", KeepHidden)
      hooksecurefunc(border, "SetShown", KeepHidden)
    end
    if not border.glassAlertHidden then
      border.glassAlertHidden = true
      table.insert(frame.glassHidden, border)
    end
    border:Hide()
  end
  local icon = frame.Icon
  local isTexture = icon and icon.SetTexCoord and icon.IsObjectType and icon:IsObjectType("Texture")
  local cut = isTexture and pcall(icon.SetTexCoord, icon, 0.08, 0.92, 0.08, 0.92)
  if isTexture and not cut and icon.SetMask and pcall(icon.SetMask, icon, "") then
    cut = pcall(icon.SetTexCoord, icon, 0.08, 0.92, 0.08, 0.92)
    if cut then
      if not icon.glassRound then
        local width, height = icon:GetSize()
        local point, relativeTo, relativePoint, x, y = icon:GetPoint()
        icon.glassRound = { width, height, point, relativeTo, relativePoint, x, y }
        frame:HookScript("OnHide", function ()
          local saved = icon.glassRound
          pcall(icon.SetTexCoord, icon, 0, 1, 0, 1)
          icon:SetSize(saved[1], saved[2])
          icon:SetPoint(saved[3], saved[4], saved[5], saved[6], saved[7])
        end)
      end
      local saved = icon.glassRound
      icon:SetSize(ALERT_ROUND_ICON_SIZE, ALERT_ROUND_ICON_SIZE)
      icon:SetPoint(saved[3], saved[4], saved[5], saved[6] + (saved[1] - ALERT_ROUND_ICON_SIZE) / 2, saved[7])
    else
      pcall(icon.SetMask, icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
    end
  end
  if cut then

    if not frame.glassIconBorder then
      local parts = {}
      local function Edge(color, inset, layerLevel)
        local edges = {}
        for i = 1, 4 do
          local edge = frame:CreateTexture(nil, "OVERLAY", nil, layerLevel)
          edge:SetColorTexture(color[1], color[2], color[3], color[4])
          edges[i] = edge
          table.insert(parts, edge)
        end
        local PixelUtil = _G.PixelUtil
        local scale = frame:GetEffectiveScale()
        local pixel = PixelUtil and PixelUtil.GetNearestPixelSize(1, scale, 1) or 1
        local o = pixel * inset
        edges[1]:SetPoint("TOPLEFT", icon, "TOPLEFT", -o, o)
        edges[1]:SetPoint("TOPRIGHT", icon, "TOPRIGHT", o, o)
        edges[1]:SetHeight(pixel)
        edges[2]:SetPoint("BOTTOMLEFT", icon, "BOTTOMLEFT", -o, -o)
        edges[2]:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", o, -o)
        edges[2]:SetHeight(pixel)
        edges[3]:SetPoint("TOPLEFT", icon, "TOPLEFT", -o, o)
        edges[3]:SetPoint("BOTTOMLEFT", icon, "BOTTOMLEFT", -o, -o)
        edges[3]:SetWidth(pixel)
        edges[4]:SetPoint("TOPRIGHT", icon, "TOPRIGHT", o, o)
        edges[4]:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", o, -o)
        edges[4]:SetWidth(pixel)
      end
      Edge({ gold.r, gold.g, gold.b, 0.85 }, 1, 2)
      Edge({ 0, 0, 0, 0.8 }, 2, 1)
      frame.glassIconBorder = parts
    end
    for _, part in ipairs(frame.glassIconBorder) do part:Show() end
  end
end

function UIManager:StyleAlerts()
  local container = _G.AlertFrame
  if not container or not container.AddAlertFrame or self.alertsHooked then return end
  self.alertsHooked = true
  hooksecurefunc(container, "AddAlertFrame", function (_, frame) StyleAlert(frame) end)
end

function UIManager:PlaceAlerts()
  local mover = self.alertMover
  local saved = Core.db.profile.alertPosition
  mover:ClearAllPoints()
  if saved and saved.point then
    mover:SetPoint(saved.point, _G.UIParent, saved.point, saved.x or 0, saved.y or 0)
  else
    mover:SetPoint("BOTTOMLEFT", self.container, "TOPLEFT", 15, 10)
  end
end

function UIManager:PlaceVoice()
  local mover = self.voiceMover
  local saved = Core.db.profile.voicePosition
  mover:ClearAllPoints()
  if saved and saved.point then
    mover:SetPoint(saved.point, _G.UIParent, saved.point, saved.x or 0, saved.y or 0)
  elseif _G.QuickJoinToastButton then
    mover:SetPoint("BOTTOMLEFT", _G.QuickJoinToastButton, "BOTTOMLEFT", 0, 0)
  else
    mover:SetPoint("BOTTOMLEFT", self.container, "TOPLEFT", 15, 60)
  end
end

function UIManager:SetupVoice()
  self.voiceMover = CreateFrame("Frame", "GonkGlassVoiceMover", _G.UIParent)
  self.voiceMover:SetSize(200, 32)
  self.voiceMover:SetFrameStrata("DIALOG")
  self:PlaceVoice()

  local hooked = {}
  local moving = false
  local function Follow(note)
    if moving then return end
    local mover = self.voiceMover
    for i = 1, note:GetNumPoints() do
      local point, relativeTo, relativePoint, x, y = note:GetPoint(i)
      if relativeTo == _G.QuickJoinToastButton then
        moving = true
        note:ClearAllPoints()
        note:SetPoint(point, mover, relativePoint, x, y)
        moving = false
        return
      end
    end
  end
  local function Scan()
    local manager = _G.VoiceActivityManager
    if not manager or not manager.GetChildren then return end
    for _, note in ipairs({ manager:GetChildren() }) do
      if not hooked[note] then
        hooked[note] = true
        hooksecurefunc(note, "SetPoint", Follow)
      end
      Follow(note)
    end
  end
  local events = CreateFrame("Frame")
  for _, event in ipairs({ "VOICE_CHAT_CHANNEL_MEMBER_SPEAKING_STATE_CHANGED",
    "VOICE_CHAT_CHANNEL_MEMBER_ACTIVE_STATE_CHANGED", "VOICE_CHAT_CHANNEL_ACTIVATED" }) do
    pcall(events.RegisterEvent, events, event)
  end
  events:SetScript("OnEvent", function () C_Timer.After(0, Scan) end)
end

function UIManager:PlaceChatAlerts()
  local mover = self.chatAlertMover
  local saved = Core.db.profile.chatAlertPosition
  mover:ClearAllPoints()
  if saved and saved.point then
    mover:SetPoint(saved.point, _G.UIParent, saved.point, saved.x or 0, saved.y or 0)
  else
    mover:SetPoint("BOTTOMLEFT", self.container, "TOPLEFT", 15, 70)
  end
end

function UIManager:OnEnable()
  self.tickerFrame = CreateFrame("Frame", "GonkGlassUpdaterFrame", UIParent)

  self.moverFrame = CreateMoverFrame("GonkGlassMoverFrame", UIParent)
  self.moverDialog = CreateMoverDialog("GonkGlassMoverDialog", UIParent)

  self.container = CreateMainContainerFrame("GonkGlassFrame", UIParent)
  self.container:SetPoint("TOPLEFT", self.moverFrame)

  C_Timer.After(5, function ()
    local EditMode, System = _G.C_EditMode, _G.Enum and _G.Enum.EditModeSystem
    if not (EditMode and EditMode.GetLayouts and System and System.ChatFrame) or InCombatLockdown() then return end
    local ok, layouts = pcall(EditMode.GetLayouts)
    if not ok or type(layouts) ~= "table" then return end
    local broken = false
    for _, layout in ipairs(layouts.layouts or {}) do
      for _, system in ipairs(layout.systems or {}) do
        local anchor = system.system == System.ChatFrame and system.anchorInfo
        if anchor and anchor.relativeTo == "GonkGlassFrame" then broken = true end
      end
    end
    if broken and _G.FCF_SavePositionAndDimensions then
      pcall(_G.FCF_SavePositionAndDimensions, _G.ChatFrame1)
    end
  end)

  local function UpdateEmbeds()
    for _, smf in pairs(self.state.frames or {}) do
      if smf.UpdateEmbed then smf:UpdateEmbed() end
    end
  end
  local function WatchDetails()
    local Details = _G.Details
    local embed = type(Details) == "table" and Details.chat_embed
    if not embed or self.detailsWatched then return end
    self.detailsWatched = true
    for _, name in ipairs({ "DoEmbed", "ReleaseEmbed", "SetTabSettings" }) do
      if type(embed[name]) == "function" then hooksecurefunc(embed, name, function () C_Timer.After(0, UpdateEmbeds) end) end
    end
    UpdateEmbeds()
  end
  C_Timer.After(1, WatchDetails)
  C_Timer.After(8, function () WatchDetails() UpdateEmbeds() end)

  self.dock = CreateChatDock(self.container)

  self.slidingMessageFramePool = CreateSlidingMessageFramePool(self.container)

  for i=1, NUM_CHAT_WINDOWS do
    local chatFrame = _G["ChatFrame"..i]
    local smf = self.slidingMessageFramePool:Acquire()
    smf:Init(chatFrame)

    self.state.frames[i] = smf
    self.state.tabs[i] = CreateChatTab(smf)
  end

  local function RememberMinimized(chatFrame, minimized)
    if not chatFrame or chatFrame.isTemporary then return end
    Core.db.char.minimizedWindows = Core.db.char.minimizedWindows or {}
    Core.db.char.minimizedWindows[chatFrame:GetName()] = minimized or nil
  end

  local function RememberSeparate(chatFrame, separate)
    if not chatFrame or chatFrame.isTemporary then return end
    Core.db.char.separateWindows = Core.db.char.separateWindows or {}
    Core.db.char.separateWindows[chatFrame:GetName()] = separate or nil
    if not separate then
      RememberMinimized(chatFrame, false)
    end
  end

  local function RestoreSeparateWindows()
    local remembered = Core.db.char.separateWindows or {}
    for i, smf in ipairs(self.state.frames) do
      local chatFrame = smf.chatFrame
      local shown = remembered[chatFrame:GetName()] or select(7, GetChatWindowInfo(i))
      local docked = chatFrame.isDocked or select(9, GetChatWindowInfo(i))
      if shown and not docked and smf.state
        and not smf.state.isCombatLog and not smf.state.detached then
        smf:ReleaseChatFrame()
        if FCF_RestorePositionAndDimensions then
          FCF_RestorePositionAndDimensions(chatFrame)
        end
        local saved = Core.db.char.windowPositions and Core.db.char.windowPositions[chatFrame:GetName()]
        if saved then
          local point, x, y = unpack(saved)
          chatFrame:ClearAllPoints()
          chatFrame:SetPoint(point, x * _G.GetScreenWidth(), y * _G.GetScreenHeight())
          _G.SetChatWindowSavedPosition(chatFrame:GetID(), point, x, y)
        end
        chatFrame:Show()
        _G.SetChatWindowShown(chatFrame:GetID(), true)

        local minimized = Core.db.char.minimizedWindows
        if minimized and minimized[chatFrame:GetName()] and _G.FCF_MinimizeFrame then
          _G.FCF_MinimizeFrame(chatFrame, (chatFrame.buttonSide or "left"):upper())
        end
      end
    end
    Core:Dispatch(Constants.EVENTS.SEPARATE_WINDOWS)
  end

  self.tickerFrame:RegisterEvent("UPDATE_CHAT_WINDOWS")
  self.tickerFrame:HookScript("OnEvent", function (_, event)
    if event == "UPDATE_CHAT_WINDOWS" then
      C_Timer.After(0, RestoreSeparateWindows)
    end
  end)

  C_Timer.After(1, function()
    local main = self.state.frames[1]
    if main then
      main:Show()
    end
    RestoreSeparateWindows()
  end)

  local function FindFrame(chatFrame)
    if not chatFrame then return nil end
    for _, smf in ipairs(self.state.frames) do
      if smf.chatFrame == chatFrame then return smf end
    end
    local name = chatFrame.GetName and chatFrame:GetName()
    return name and self.state.temporaryFrames[name]
  end

  local function StillOpen(smf, chatFrame)
    if chatFrame.isDocked or not smf.state.detached then return false end
    if chatFrame.isTemporary then
      return self.state.temporaryFrames[chatFrame:GetName()] == smf
    end
    return select(7, GetChatWindowInfo(chatFrame:GetID())) and true or false
  end

  local ShowSelectedFrame

  self:SecureHook("FCF_UnDockFrame", function (chatFrame)
    local smf = FindFrame(chatFrame)
    if not smf or not smf.state or smf.state.detached then return end
    if smf.state.isCombatLog then
      smf:ReleaseCombatLog()
      C_Timer.After(0, ShowSelectedFrame)
      return
    end

    local size = Core.db.profile.messageFontSize
    if _G.SetChatWindowSize then _G.SetChatWindowSize(chatFrame:GetID(), size) end
    smf:ReleaseChatFrame(size)

    C_Timer.After(0, function ()
      if StillOpen(smf, chatFrame) then
        chatFrame:Show()
        RememberSeparate(chatFrame, true)
      elseif chatFrame.isTemporary and not chatFrame.inUse then
        chatFrame:Hide()
      end
    end)
  end)

  if _G.FCF_SavePositionAndDimensions then
    self:SecureHook("FCF_SavePositionAndDimensions", function (chatFrame)
      local smf = FindFrame(chatFrame)
      if smf and smf.state and smf.state.detached and not chatFrame.isTemporary then
        local point, x, y = _G.GetChatWindowSavedPosition(chatFrame:GetID())
        if point then
          Core.db.char.windowPositions = Core.db.char.windowPositions or {}
          Core.db.char.windowPositions[chatFrame:GetName()] = { point, x, y }
        end
      end
    end)
  end

  if _G.FCF_MinimizeFrame then
    self:SecureHook("FCF_MinimizeFrame", function (chatFrame)
      local smf = FindFrame(chatFrame)
      if smf and smf.state and smf.state.detached then
        smf:StyleMinimizedFrame()
        RememberMinimized(chatFrame, true)
      end
      local tab = chatFrame and _G[chatFrame:GetName().."Tab"]
      if tab and tab.MoveAlert then tab:MoveAlert() end
    end)
  end
  if _G.FCF_MaximizeFrame then
    self:SecureHook("FCF_MaximizeFrame", function (chatFrame)
      RememberMinimized(chatFrame, false)
      local tab = chatFrame and _G[chatFrame:GetName().."Tab"]
      if tab and tab.glow and tab.HideAlert then
        if _G.FCF_StopAlertFlash then _G.FCF_StopAlertFlash(chatFrame) end
        tab.glowColor = nil
        tab.glow:Hide()
        tab:HideAlert()
      end
    end)
  end

  if _G.FCF_SetChatWindowFontSize then
    self:SecureHook("FCF_SetChatWindowFontSize", function (_, chatFrame)
      local smf = FindFrame(chatFrame or _G.FCF_GetCurrentChatFrame and _G.FCF_GetCurrentChatFrame())
      if smf then smf:ApplyGlassFont() end
    end)
  end

  function ShowSelectedFrame()
    local selected = FCFDock_GetSelectedWindow and FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
    if not selected then return end
    local function Sync(smf)
      if smf.state and not smf.state.detached and not smf.state.isCombatLog then
        if smf.chatFrame == selected then smf:Show() else smf:Hide() end
        if smf.chatFrame and smf.chatFrame:IsShown() then smf:HideChatFrame() end
      end
    end
    for _, smf in ipairs(self.state.frames) do Sync(smf) end
    for _, smf in pairs(self.state.temporaryFrames) do Sync(smf) end
  end

  C_Timer.After(1, function ()
    local combatLog = _G.ChatFrame2
    local smf = FindFrame(combatLog)
    if not (smf and smf.state and smf.state.isCombatLog) or smf.state.detached then return end
    if combatLog.isDocked or select(9, GetChatWindowInfo(combatLog:GetID())) then return end
    smf:ReleaseCombatLog()
    if FCF_RestorePositionAndDimensions then FCF_RestorePositionAndDimensions(combatLog) end
    local saved = Core.db.char.windowPositions and Core.db.char.windowPositions[combatLog:GetName()]
    if saved then
      local point, x, y = unpack(saved)
      combatLog:ClearAllPoints()
      combatLog:SetPoint(point, x * _G.GetScreenWidth(), y * _G.GetScreenHeight())
    end
    combatLog:Show()
    ShowSelectedFrame()
  end)

  self:SecureHook("FCF_DockFrame", function (chatFrame)
    RememberSeparate(chatFrame, false)
    local smf = FindFrame(chatFrame)
    if smf and smf.state and smf.state.isCombatLog then
      if smf.state.detached then
        smf:TakeOverCombatLog()
        C_Timer.After(0, ShowSelectedFrame)
      end
    elseif smf and smf.state and smf.state.detached then
      smf:TakeOverChatFrame()
      C_Timer.After(0, ShowSelectedFrame)
    end
  end)

  self.editBox = CreateEditBox(self.container)

  local toastWidth, toastHeight = BNToastFrame:GetSize()
  self.alertMover = CreateFrame("Frame", "GonkGlassAlertMover", _G.UIParent)
  self.alertMover:SetSize(toastWidth > 0 and toastWidth or 250, toastHeight > 0 and toastHeight or 50)
  self:PlaceAlerts()
  BNToastFrame:ClearAllPoints()
  BNToastFrame:SetPoint("BOTTOMLEFT", self.alertMover, "BOTTOMLEFT", 0, 0)

  self.chatAlertMover = CreateFrame("Frame", "GonkGlassChatAlertMover", _G.UIParent)
  self.chatAlertMover:SetSize(toastWidth > 0 and toastWidth or 250, toastHeight > 0 and toastHeight or 50)
  self:PlaceChatAlerts()
  ChatAlertFrame:ClearAllPoints()
  ChatAlertFrame:SetPoint("BOTTOMLEFT", self.chatAlertMover, "BOTTOMLEFT", 0, 0)

  local placingAlerts = false
  hooksecurefunc(ChatAlertFrame, "SetPoint", function (_, _, relativeTo)
    if placingAlerts or relativeTo == self.chatAlertMover then return end
    placingAlerts = true
    ChatAlertFrame:ClearAllPoints()
    ChatAlertFrame:SetPoint("BOTTOMLEFT", self.chatAlertMover, "BOTTOMLEFT", 0, 0)
    placingAlerts = false
  end)
  local placingToast = false
  hooksecurefunc(BNToastFrame, "SetPoint", function (_, _, relativeTo)
    if placingToast or relativeTo == self.alertMover then return end
    placingToast = true
    BNToastFrame:ClearAllPoints()
    BNToastFrame:SetPoint("BOTTOMLEFT", self.alertMover, "BOTTOMLEFT", 0, 0)
    placingToast = false
  end)
  self:StyleToast()
  self:StyleAlerts()
  self:SetupVoice()

  self.chatButtons = CreateChatButtons(self.container)
  self.container.chatButtons = self.chatButtons

  local first = Core.db.global.version == nil
  if Core.db.global.version ~= Core.Version then
    Core.db.global.version = Core.Version
  end

  local chatStyle = GetCVar("chatStyle")
  if chatStyle ~= "classic" then
    local known = Core.db.global.chatStyleBefore ~= nil
    Core.db.global.chatStyleBefore = chatStyle
    SetCVar("chatStyle", "classic")
    if not known then Utils.notify('Chat Style set to "Classic Style"') end

    self.editBox:SetFocus()
    self.editBox:ClearFocus()
  elseif first then
    Core.db.global.chatStyleChecked = true
  end

  self:SecureHook("FCF_OpenTemporaryWindow", function ()
    for _, name in ipairs(_G.CHAT_FRAMES or {}) do
      local chatFrame = _G[name]
      if chatFrame and chatFrame.isTemporary and (chatFrame.isDocked or chatFrame.inUse)
        and not self.state.temporaryFrames[name] then
        local smf = self.slidingMessageFramePool:Acquire()
        smf:Init(chatFrame)

        self.state.temporaryFrames[name] = smf
        self.state.temporaryTabs[name] = CreateChatTab(smf)
      end
    end
  end)

  self:SecureHook("FCF_Close", function (chatFrame)
    RememberSeparate(chatFrame, false)
    local name = chatFrame and chatFrame:GetName()
    local smf = name and self.state.temporaryFrames[name]
    if smf then
      self.slidingMessageFramePool:Release(smf)
      self.state.temporaryFrames[name] = nil
      Core.Components.ForgetTab(self.state.temporaryTabs[name])
      self.state.temporaryTabs[name] = nil
      chatFrame:Hide()
      C_Timer.After(0, function ()
        if not chatFrame.inUse and not chatFrame.isDocked then chatFrame:Hide() end
      end)
    end
  end)

  local ALERT_SECONDS = 10
  local ALERT_EVENTS = {
    CHAT_MSG_GUILD = "GUILD",
    CHAT_MSG_OFFICER = "OFFICER",
    CHAT_MSG_PARTY = "PARTY",
    CHAT_MSG_PARTY_LEADER = "PARTY",
    CHAT_MSG_RAID = "RAID",
    CHAT_MSG_RAID_LEADER = "RAID",
    CHAT_MSG_RAID_WARNING = "RAID_WARNING",
    CHAT_MSG_INSTANCE_CHAT = "INSTANCE_CHAT",
    CHAT_MSG_INSTANCE_CHAT_LEADER = "INSTANCE_CHAT",
  }

  local function RevealDock()
    if self.dock and not self.container.state.mouseOver then
      self.dock:Show()
      if Core.db.profile.tabBarFade ~= false then
        self.dock:HideDelay(ALERT_SECONDS)
      end
    end
  end

  local function TabHasGroup(chatFrame, group)
    for _, g in ipairs(chatFrame.messageTypeList or {}) do
      if g == group then return true end
    end
    return false
  end

  local alertFrame = CreateFrame("Frame")
  for event in pairs(ALERT_EVENTS) do
    alertFrame:RegisterEvent(event)
  end
  alertFrame:SetScript("OnEvent", function (_, event)
    if not Core.db.profile.tabAlerts then return end

    local group = ALERT_EVENTS[event]
    local info = ChatTypeInfo and (ChatTypeInfo[strsub(event, 10)] or ChatTypeInfo[group])
    if not info then return end

    local alerted = false
    for i = 3, NUM_CHAT_WINDOWS do
      local chatFrame = _G["ChatFrame"..i]
      local tab = _G["ChatFrame"..i.."Tab"]
      if chatFrame and tab and tab.glow
        and not chatFrame.isTemporary
        and chatFrame ~= _G.SELECTED_CHAT_FRAME
        and TabHasGroup(chatFrame, group) then
        tab.glowColor = info
        tab.glow:Show()
        alerted = true
      end
    end

    if alerted then
      RevealDock()
    end
  end)

  local Whispers = Core:GetModule("Whispers")
  local OnAlertFlash

  local function PutOutGlow(chatFrame)
    local tab = _G[chatFrame:GetName().."Tab"]
    if tab and tab.glow then
      if _G.UIFrameFlashStop then _G.UIFrameFlashStop(tab.glow) end
      tab.glow:Hide()
    end
  end

  if _G.FCF_StartAlertFlash then
    self:SecureHook("FCF_StartAlertFlash", function (chatFrame)
      if chatFrame and not chatFrame.isTemporary and Whispers:Active() then
        local now = _G.GetTime()
        _G.C_Timer.After(0, function ()
          if Whispers.lastAt == now and not Whispers:ShowsInTab(chatFrame) then PutOutGlow(chatFrame) else OnAlertFlash(chatFrame) end
        end)
        return
      end
      OnAlertFlash(chatFrame)
    end)
  end

  function OnAlertFlash(chatFrame)
    do
      if not chatFrame or not chatFrame.isDocked then return end

      if not Core.db.profile.tabAlerts then
        local tab = _G[chatFrame:GetName().."Tab"]
        if tab and tab.glow then
          if _G.UIFrameFlashStop then _G.UIFrameFlashStop(tab.glow) end
          tab.glow:Hide()
        end
        return
      end

      local smf = FindFrame(chatFrame)
      if smf and smf:IsVisible() then return end

      local tab = _G[chatFrame:GetName().."Tab"]
      local info = ChatTypeInfo and (ChatTypeInfo[chatFrame.chatType or "WHISPER"] or ChatTypeInfo.WHISPER)
      if tab and info and tab.glow and tab.ShowSteadyGlow then
        tab:ShowSteadyGlow(info)
      end

      RevealDock()
    end
  end

  local watched = {}
  local function HideBlizzardFrame(smf)
    local chatFrame = smf.chatFrame
    if chatFrame and not watched[chatFrame] then
      watched[chatFrame] = true
      chatFrame:HookScript("OnShow", function () self.hideDue = true end)
    end
    if smf.state and smf.state.detached then return end
    if smf.state and smf.state.embedHost and chatFrame then
      local want = smf:IsShown()
      if want and not chatFrame:IsShown() then
        chatFrame:Show()
      elseif not want and chatFrame:IsShown() then
        smf:HideChatFrame()
      end
      return
    end
    if chatFrame and chatFrame:IsShown() and smf.HideChatFrame then
      smf:HideChatFrame()
    end
  end

  local function RevealWindow(smf, now)
    local chatFrame = smf.chatFrame
    if not (smf.state and smf.state.detached and chatFrame and chatFrame.ResetAllFadeTimes) then return end
    if chatFrame:IsVisible() and chatFrame:IsMouseOver() and smf:UsesWindowStyle() then
      local every = math.max(2, (Core.db.profile.chatHoldTime or 10) - 1)
      if (not smf.revealedAt or now - smf.revealedAt >= every)
        and not IsMouseButtonDown("LeftButton") and not IsMouseButtonDown("RightButton") then
        smf.revealedAt = now
        chatFrame:ResetAllFadeTimes()
        if chatFrame.RefreshIfNecessary then
          chatFrame:RefreshIfNecessary()
        elseif chatFrame.RefreshDisplay then
          chatFrame:RefreshDisplay()
        end
      end
    else
      smf.revealedAt = nil
    end
  end

  self.timeElapsed = 0
  self.tickerFrame:SetScript("OnUpdate", function (_, elapsed)
    self.hideElapsed = (self.hideElapsed or HIDE_CHECK_EVERY) + elapsed
    if self.hideDue or self.hideElapsed >= HIDE_CHECK_EVERY then
      self.hideDue, self.hideElapsed = nil, 0
      for _, smf in pairs(self.state.frames) do
        if smf.state and not smf.state.isCombatLog then
          HideBlizzardFrame(smf)
        end
      end
      for _, smf in pairs(self.state.temporaryFrames) do
        HideBlizzardFrame(smf)
      end
    end

    self.tabsElapsed = (self.tabsElapsed or 0) + elapsed
    local over = self.container.state and self.container.state.mouseOver
    local tabsDue = self.tabsElapsed >= (over and TABS_CHECK_EVERY or IDLE_CHECK_EVERY)
      or (Core.Components.TabLineMoving and Core.Components.TabLineMoving())
      or (Core.Components.TabAlerting and Core.Components.TabAlerting())
    local selected = _G.SELECTED_CHAT_FRAME
    if FCFDock_GetSelectedWindow and GENERAL_CHAT_DOCK then
      selected = FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK) or selected
    end
    self.revealElapsed = (self.revealElapsed or 0) + elapsed
    if self.revealElapsed >= IDLE_CHECK_EVERY then
      self.revealElapsed = 0
      local now = GetTime()
      for _, smf in pairs(self.state.frames) do RevealWindow(smf, now) end
      for _, smf in pairs(self.state.temporaryFrames) do RevealWindow(smf, now) end
    end
    if selected ~= self.lastSelected then
      self.lastSelected = selected
      tabsDue = true
      self.hideDue = true
    end
    if tabsDue then
      self.tabsElapsed = 0
      local left, top = self.container:GetLeft(), self.container:GetTop()
      if left ~= self.containerLeft or top ~= self.containerTop then
        self.containerLeft, self.containerTop = left, top
        for _, smf in pairs(self.state.frames) do
          if smf.chatFrame and smf.state and not smf.state.isCombatLog and not smf.state.detached
            and smf.PlaceChatFrame then
            smf:PlaceChatFrame()
          end
        end
      end
    end
    if selected and tabsDue then
      for _, smf in pairs(self.state.frames) do
        if smf.chatFrame and smf.state and not smf.state.isCombatLog and not smf.state.detached then
          if smf.chatFrame == selected then
            if not smf:IsShown() then smf:Show() end
          elseif smf:IsShown() then
            smf:Hide()
          end
        end
      end
      for _, smf in pairs(self.state.temporaryFrames) do
        if smf.state and smf.state.detached then
        elseif smf.chatFrame == selected then
          if not smf:IsShown() then smf:Show() end
        elseif smf:IsShown() then
          smf:Hide()
        end
      end

      for _, tab in pairs(self.state.tabs) do
        if tab.UpdateSelected then tab:UpdateSelected(selected) end
      end
      for _, tab in pairs(self.state.temporaryTabs) do
        if tab.UpdateSelected then tab:UpdateSelected(selected) end
      end
    end

    self.timeElapsed = self.timeElapsed + elapsed

    if self.timeElapsed >= FRAME_EVERY then
      self.timeElapsed = 0

      self.container:OnFrame()

      for _, smf in ipairs(self.state.frames) do
        smf:OnFrame()
      end

      for _, smf in pairs(self.state.temporaryFrames) do
        smf:OnFrame()
      end
    end
  end)
end
