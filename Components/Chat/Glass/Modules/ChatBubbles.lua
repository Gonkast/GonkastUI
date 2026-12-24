local Core, Constants = unpack(select(2, ...).Chat)
local ChatBubbles = Core:GetModule("ChatBubbles")

local CreateColor = CreateColor
local CreateFrame = CreateFrame
local C_ChatBubbles = C_ChatBubbles

local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

local function Secret(value)
  return _G.issecretvalue and _G.issecretvalue(value) or false
end

local ASSETS = "Interface\\AddOns\\GonkastUI\\Components\\Chat\\Glass\\Assets\\"
local ROUNDED_TEXTURE = ASSETS.."Buttons\\whisperBubble"
local TAIL_TEXTURE = ASSETS.."bubbleTail"
local FADE_TEXTURE = ASSETS.."bubbleFade"

local BUBBLE_FADE = 24
local LINE_ALPHA = 0.55
local BAR_ALPHA = 0.9
local BAR_WIDTH = 2
local NAME_GAP = 2
local PAD_X, PAD_Y = 10, 6
local MIN_WIDTH = 60
local TAIL_WIDTH, TAIL_HEIGHT = 16, 8
local SCAN_TIME = 0.3

local BUBBLE_EVENTS = {
  "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
  "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_PARTY",
}

local styled = setmetatable({}, { __mode = "k" })
local recent = {}

local function Profile() return Core.db.profile end

local ns = select(2, ...)
local PLATE_LIFT, PLATE_SIZE = 36, 0.8
local function Plates()
  return ns.Canvas and ns.Canvas.Layout and ns.Canvas.Layout() == "plates" or false
end

local function Holder(bubble)
  if bubble.glassHolder then return bubble.glassHolder end
  local holder = bubble
  for _, child in ipairs({ bubble:GetChildren() }) do
    if child.String then
      holder = child
      break
    end
  end
  bubble.glassHolder = holder
  return holder
end

local function Text(holder)
  if holder.String then return holder.String end
  for _, region in ipairs({ holder:GetRegions() }) do
    if region:IsObjectType("FontString") and region ~= holder.glassName and region ~= holder.glassCopy then return region end
  end
end

local function PlaceCopy(holder)
  local text, copy = Text(holder), holder.glassCopy
  if not (text and copy) then return end
  local lift = (Profile().bubbleLift or 20) + (Plates() and PLATE_LIFT or 0)
  if copy.glassLift == lift then return end
  copy.glassLift = lift
  copy:ClearAllPoints()
  copy:SetPoint("CENTER", text, "CENTER", 0, lift)
end

local WRAP_SLACK = 1.3
local function SizeCopy(text, copy)
  local width = text:GetWidth()
  local need = (copy.GetUnboundedStringWidth and copy:GetUnboundedStringWidth()) or copy:GetStringWidth()
  if Secret(width) or Secret(need) then return end
  if need and need > 0 and need <= width * WRAP_SLACK + 4 then width = need + 1 end
  if copy.glassWidth ~= width then
    copy.glassWidth = width
    copy:SetWidth(width)
  end
end

local function SyncCopy(holder)
  local text, copy = Text(holder), holder.glassCopy
  if not (text and copy) then return end
  local shown = text:GetText()
  local current = copy:GetText()
  if Secret(shown) or Secret(current) or current ~= shown then copy:SetText(shown) end
  local justify = text:GetJustifyH()
  if copy:GetJustifyH() ~= justify then copy:SetJustifyH(justify) end
  SizeCopy(text, copy)
  local want = holder.glassColor
  local r, g, b
  if want then
    r, g, b = want[1], want[2], want[3]
  else
    r, g, b = text:GetTextColor()
  end
  local cr, cg, cb = copy:GetTextColor()
  if Secret(r) or Secret(cr) or cr ~= r or cg ~= g or cb ~= b then copy:SetTextColor(r, g, b) end
  if text:GetAlpha() > 0 then text:SetAlpha(0) end
end

local function Opacity()
  local own = Profile().bubbleOpacity or 0
  if own > 0 then return own end
  return math.min(0.75, Profile().chatBackgroundOpacity + 0.25)
end

local function FontFile()
  return Core.Libs.LSM:Fetch(Core.Libs.LSM.MediaType.FONT, Profile().font)
end

local function ClassColor(guid)
  if not (guid and guid ~= "" and _G.GetPlayerInfoByGUID) then return end
  local ok, _, class = pcall(_G.GetPlayerInfoByGUID, guid)
  local color = ok and class and _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[class]
  if color then return color.r, color.g, color.b end
end

local function Build(holder)
  Core.Components.GradientBackgroundMixin.SetGradientBackground(holder, BUBBLE_FADE, BUBBLE_FADE, Constants.COLORS.codGray, Opacity())
  holder.glassFill = holder:CreateTexture(nil, "BACKGROUND")
  for _, texture in ipairs({ holder.leftBg, holder.centerBg, holder.rightBg, holder.glassFill }) do
    texture:SetDrawLayer("BACKGROUND", -8)
  end
  holder.glassLineA = holder:CreateTexture(nil, "ARTWORK")
  holder.glassLineB = holder:CreateTexture(nil, "ARTWORK")
  holder.glassBar = holder:CreateTexture(nil, "ARTWORK")
  for _, line in ipairs({ holder.glassLineA, holder.glassLineB, holder.glassBar }) do
    line:SetColorTexture(1, 1, 1, 1)
  end
  holder.glassTail = holder:CreateTexture(nil, "BACKGROUND")
  holder.glassTail:SetTexture(TAIL_TEXTURE)
  holder.glassTail:SetSize(TAIL_WIDTH, TAIL_HEIGHT)
  holder.glassName = holder:CreateFontString(nil, "OVERLAY")
  holder.glassCopy = holder:CreateFontString(nil, "ARTWORK")
  holder.glassCopy:SetWordWrap(true)
  if holder.glassCopy.SetNonSpaceWrap then holder.glassCopy:SetNonSpaceWrap(true) end
  holder.glassCopy:SetJustifyV("MIDDLE")

  holder.glassBubbleParts = { holder.leftBg, holder.centerBg, holder.rightBg, holder.glassFill,
    holder.glassLineA, holder.glassLineB, holder.glassBar, holder.glassTail, holder.glassName, holder.glassCopy }

  local own = {}
  for _, part in ipairs(holder.glassBubbleParts) do own[part] = true end
  holder.glassBubbleHidden = {}
  for _, region in ipairs({ holder:GetRegions() }) do
    if region:IsObjectType("Texture") and not own[region] then
      table.insert(holder.glassBubbleHidden, region)
    end
  end
  if holder.Tail and not own[holder.Tail] then
    table.insert(holder.glassBubbleHidden, holder.Tail)
  end

  local text = Text(holder)
  if text then
    holder.glassGameFont = { text:GetFont() }
  end
end

local function Font(holder)
  local text = Text(holder)
  if not text then return end
  local profile = Profile()
  local game = holder.glassGameFont or {}
  local size = (profile.bubbleFontSize or 0) > 0 and profile.bubbleFontSize or game[2] or 14
  if Plates() then size = math.floor(size * PLATE_SIZE + 0.5) end
  text:SetFont(FontFile(), size, profile.fontFlags)
  local copy = holder.glassCopy
  copy:SetFont(FontFile(), size, profile.fontFlags)
  copy:SetShadowColor(0, 0, 0, 1)
  copy:SetShadowOffset(1, -1)

  holder.glassColor = profile.bubbleTextColor == "white" and { 1, 1, 1 } or nil

  local name = holder.glassName
  name:SetFont(FontFile(), math.max(8, size - 3), profile.fontFlags)
  name:SetShadowColor(0, 0, 0, 1)
  name:SetShadowOffset(1, -1)
end

local function LineColor(holder)
  local choice = Profile().bubbleLineColor
  if choice == "none" then return end
  if choice == "white" then return 1, 1, 1 end
  local info = holder.glassInfo
  if choice ~= "gold" and info and info.color then return info.color.r, info.color.g, info.color.b end
  local gold = Constants.COLORS.apache
  return gold.r, gold.g, gold.b
end

local function At(holder, region, point, boxPoint, x, y)
  local text = holder.glassCopy or Text(holder)
  local base, dx, dy = holder, 0, 0
  if text then
    base = text
    local extra = holder.glassPad or 0
    local padX, padY = PAD_X + extra, PAD_Y + extra
    dx = boxPoint:find("LEFT") and -padX or boxPoint:find("RIGHT") and padX or 0
    dy = boxPoint:find("TOP") and padY or boxPoint:find("BOTTOM") and -padY or 0
  end
  if boxPoint:find("TOP") then dy = dy + (holder.glassTop or 0) end
  if boxPoint:find("RIGHT") then dx = dx + (holder.glassWide or 0) + (holder.glassSide or 0) end
  if boxPoint:find("LEFT") then dx = dx - (holder.glassSide or 0) end
  region:SetPoint(point, base, boxPoint, dx + (x or 0), dy + (y or 0))
end

local function Layout(holder)
  local profile = Profile()
  local look = profile.bubbleLook or "glass"
  local info = holder.glassInfo
  local opacity = Opacity()
  local dark = Constants.COLORS.codGray

  Font(holder)
  PlaceCopy(holder)
  SyncCopy(holder)
  holder.glassCopy:Show()

  local name = holder.glassName
  local top = 0
  if profile.bubbleShowName and info and info.name and info.name ~= "" then
    name:SetText(info.name)
    local r, g, b = ClassColor(info.guid)
    if not r then
      local gold = Constants.COLORS.apache
      r, g, b = gold.r, gold.g, gold.b
    end
    name:SetTextColor(r, g, b)
    name:ClearAllPoints()
    name:SetPoint("BOTTOMLEFT", holder.glassCopy, "TOPLEFT", 0, NAME_GAP)
    name:Show()
    top = name:GetStringHeight() + NAME_GAP
  else
    name:Hide()
  end
  holder.glassTop = top
  holder.glassPad = profile.bubblePadding or 0
  local copyWidth = holder.glassCopy:GetWidth()
  local side = math.max(0, (MIN_WIDTH - copyWidth) / 2)
  holder.glassSide = side
  local wide = 0
  if name:IsShown() then wide = math.max(0, name:GetStringWidth() - copyWidth - side * 2) end
  holder.glassWide = wide
  if name:IsShown() then
    name:ClearAllPoints()
    name:SetPoint("BOTTOMLEFT", holder.glassCopy, "TOPLEFT", -side, NAME_GAP)
  end

  local glass = look == "glass"
  for _, texture in ipairs({ holder.leftBg, holder.centerBg, holder.rightBg }) do texture:SetShown(glass) end
  if glass then
    Core.Components.GradientBackgroundMixin.SetGradientBackground(holder, BUBBLE_FADE, BUBBLE_FADE, dark, opacity)
    for i, edge in ipairs({ holder.leftBg, holder.rightBg }) do
      edge:SetTexture(FADE_TEXTURE)
      edge:SetTexCoord(i == 1 and 0 or 1, i == 1 and 1 or 0, 0, 1)
      edge:SetGradient("HORIZONTAL", _G.CreateColor(1, 1, 1, 1), _G.CreateColor(1, 1, 1, 1))
      edge:SetVertexColor(dark.r, dark.g, dark.b, opacity)
    end
    for _, texture in ipairs({ holder.leftBg, holder.rightBg }) do texture:ClearAllPoints() end
    At(holder, holder.leftBg, "TOPLEFT", "TOPLEFT")
    At(holder, holder.leftBg, "BOTTOMLEFT", "BOTTOMLEFT")
    At(holder, holder.rightBg, "TOPRIGHT", "TOPRIGHT")
    At(holder, holder.rightBg, "BOTTOMRIGHT", "BOTTOMRIGHT")
  end
  local fill = holder.glassFill
  if look == "solid" or look == "rounded" then
    if look == "rounded" then
      fill:SetTexture(ROUNDED_TEXTURE)
      if fill.SetTextureSliceMargins then
        fill:SetTextureSliceMargins(8, 8, 8, 8)
        if fill.SetTextureSliceMode and _G.Enum and _G.Enum.UITextureSliceMode then
          fill:SetTextureSliceMode(_G.Enum.UITextureSliceMode.Stretched)
        end
      end
    else
      fill:SetTexture("Interface\\Buttons\\WHITE8x8")
      if fill.ClearTextureSlice then fill:ClearTextureSlice() end
    end
    fill:SetVertexColor(dark.r, dark.g, dark.b, opacity)
    fill:ClearAllPoints()
    At(holder, fill, "TOPLEFT", "TOPLEFT")
    At(holder, fill, "BOTTOMRIGHT", "BOTTOMRIGHT")
    fill:Show()
  else
    fill:Hide()
  end

  local tail = holder.glassTail
  if profile.bubbleTail and look ~= "underline" then
    tail:SetVertexColor(dark.r, dark.g, dark.b, opacity)
    tail:ClearAllPoints()
    At(holder, tail, "TOP", "BOTTOM")
    tail:Show()
  else
    tail:Hide()
  end

  local r, g, b = LineColor(holder)
  local where = look == "underline" and "bottom" or profile.bubbleLinePosition or "top"
  local a, b2, bar = holder.glassLineA, holder.glassLineB, holder.glassBar
  if not r then
    a:Hide() b2:Hide() bar:Hide()
  elseif where == "left" then
    a:Hide() b2:Hide()
    local inset = look == "rounded" and 4 or 0
    bar:ClearAllPoints()
    At(holder, bar, "TOPLEFT", "TOPLEFT", inset > 0 and 2 or 0, -inset)
    At(holder, bar, "BOTTOMLEFT", "BOTTOMLEFT", inset > 0 and 2 or 0, inset)
    bar:SetWidth(BAR_WIDTH)
    bar:SetVertexColor(r, g, b, BAR_ALPHA)
    bar:Show()
  else
    bar:Hide()
    local edge = where == "bottom" and "BOTTOM" or "TOP"
    a:ClearAllPoints()
    At(holder, a, edge.."LEFT", edge.."LEFT")
    At(holder, a, edge.."RIGHT", edge)
    b2:ClearAllPoints()
    At(holder, b2, edge.."LEFT", edge)
    At(holder, b2, edge.."RIGHT", edge.."RIGHT")
    a:SetHeight(1)
    b2:SetHeight(1)
    a:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0), CreateColor(r, g, b, LINE_ALPHA))
    b2:SetGradient("HORIZONTAL", CreateColor(r, g, b, LINE_ALPHA), CreateColor(r, g, b, 0))
    a:Show()
    b2:Show()
  end

  PlaceCopy(holder)
  SyncCopy(holder)
end

local visible = {}
local keeper = CreateFrame("Frame")
keeper:Hide()

local function Keep(holder)
  PlaceCopy(holder)
  SyncCopy(holder)
end

keeper:SetScript("OnUpdate", function (self)
  local any = false
  for holder in pairs(visible) do
    any = true
    Keep(holder)
  end
  if not any then self:Hide() end
end)

local function Watch(holder, on)
  visible[holder] = on or nil
  if on then keeper:Show() end
end

local function Message(holder)
  local text = Text(holder)
  local shown = text and text:GetText()
  if Secret(shown) then shown = nil end
  if shown == holder.glassText then return false end
  holder.glassText = shown
  holder.glassInfo = shown and recent[shown]
  return true
end

local function Style(bubble)
  if bubble:IsForbidden() then return end
  local holder = Holder(bubble)
  if styled[holder] then
    if Message(holder) then Layout(holder) end
    return
  end
  styled[holder] = true
  if not holder.glassBubbleParts then
    Build(holder)
    bubble:HookScript("OnShow", function () if styled[holder] then Watch(holder, true) end end)
    bubble:HookScript("OnHide", function ()
      holder.glassText = nil
      Watch(holder, false)
    end)
  end
  Watch(holder, bubble:IsShown())
  for _, region in ipairs(holder.glassBubbleHidden) do region:SetAlpha(0) end
  Message(holder)
  Layout(holder)
end

local function Unstyle(holder)
  styled[holder] = nil
  Watch(holder, false)
  for _, part in ipairs(holder.glassBubbleParts or {}) do part:Hide() end
  for _, region in ipairs(holder.glassBubbleHidden or {}) do region:SetAlpha(1) end
  local text = Text(holder)
  local font = holder.glassGameFont
  if text and font and font[1] then text:SetFont(font[1], font[2], font[3]) end
  if text then text:SetAlpha(1) end
  if holder.glassCopy then holder.glassCopy.glassLift = nil end
  holder.glassText, holder.glassInfo, holder.glassColor = nil, nil, nil
end

local function StyleAll()
  for _, bubble in ipairs(C_ChatBubbles.GetAllChatBubbles()) do
    Style(bubble)
  end
end

function ChatBubbles:OnEnable()
  if not C_ChatBubbles or not C_ChatBubbles.GetAllChatBubbles then return end

  local scanner = CreateFrame("Frame")
  scanner:Hide()
  local timeLeft = 0
  scanner:SetScript("OnUpdate", function (self, elapsed)
    StyleAll()
    timeLeft = timeLeft - elapsed
    if timeLeft <= 0 then
      self:Hide()
      wipe(recent)
    end
  end)
  scanner:SetScript("OnEvent", function (self, event, message, sender, ...)
    local color = _G.ChatTypeInfo and _G.ChatTypeInfo[event:sub(10)]
    if message and not Secret(message) then
      local name = not Secret(sender) and sender or nil
      if name and _G.Ambiguate then name = _G.Ambiguate(name, "short") end
      local guid = select(10, ...)
      recent[message] = { color = color and color.r and color, name = name, guid = not Secret(guid) and guid or nil }
    end
    timeLeft = SCAN_TIME
    self:Show()
  end)

  local bubbleFont = _G.ChatBubbleFont
  local gameFont = bubbleFont and { bubbleFont:GetFont() }
  local function InstanceFont()
    if not (bubbleFont and gameFont and gameFont[1]) then return end
    local inInstance = _G.IsInInstance and _G.IsInInstance()
    if Profile().bubbleStyle and inInstance then
      local size = Profile().bubbleFontSize or 0
      if size <= 0 then size = gameFont[2] end
      if Plates() then size = math.floor(size * PLATE_SIZE + 0.5) end
      bubbleFont:SetFont(FontFile() or gameFont[1], size, Profile().fontFlags or "")
      bubbleFont.glassSet = true
    elseif bubbleFont.glassSet then
      bubbleFont:SetFont(gameFont[1], gameFont[2], gameFont[3] or "")
      bubbleFont.glassSet = nil
    end
  end
  local zones = CreateFrame("Frame")
  zones:RegisterEvent("PLAYER_ENTERING_WORLD")
  zones:RegisterEvent("ZONE_CHANGED_NEW_AREA")
  zones:SetScript("OnEvent", InstanceFont)

  local function Apply()
    InstanceFont()
    if Profile().bubbleStyle then
      for _, event in ipairs(BUBBLE_EVENTS) do scanner:RegisterEvent(event) end
      StyleAll()
    else
      scanner:UnregisterAllEvents()
      scanner:Hide()
      wipe(recent)
      for holder in pairs(styled) do Unstyle(holder) end
    end
  end
  Apply()

  Core:Subscribe(UPDATE_CONFIG, function (key)
    if key == "bubbleStyle" then
      Apply()
    elseif key == "chatBackgroundOpacity" or key == "font" or key == "fontFlags"
      or (type(key) == "string" and key:find("^bubble")) then
      InstanceFont()
      for holder in pairs(styled) do Layout(holder) end
    end
  end)
end
