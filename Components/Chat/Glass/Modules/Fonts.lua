local Core, Constants = unpack(select(2, ...).Chat)
local Fonts = Core:GetModule("Fonts")

local LSM = Core.Libs.LSM

local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

local CreateFont = CreateFont
local CreateFontFamily = CreateFontFamily

local ALPHABETS = { "roman", "korean", "simplifiedchinese", "traditionalchinese", "russian" }

local function GameFile(alphabet)
  local chatFont = _G.ChatFontNormal
  local member = chatFont and chatFont.GetFontObjectForAlphabet and chatFont:GetFontObjectForAlphabet(alphabet)
  return member and (member:GetFont())
end

local function FileFor(alphabet, file)
  if alphabet == "roman" then return file end
  return GameFile(alphabet) or file
end

local function EachPart(font, callback)
  callback(font)
  if font.GetFontObjectForAlphabet then
    for _, alphabet in ipairs(ALPHABETS) do
      local member = font:GetFontObjectForAlphabet(alphabet)
      if member and member ~= font then callback(member, alphabet) end
    end
  end
end

function Fonts:Set(name, file, size, flags)
  local font = _G[name]
  if not font then
    if CreateFontFamily and GameFile("simplifiedchinese") then
      local members = {}
      for _, alphabet in ipairs(ALPHABETS) do
        table.insert(members, { alphabet = alphabet, file = FileFor(alphabet, file), height = size, flags = flags })
      end
      local ok, family = pcall(CreateFontFamily, name, members)
      if ok and family then font = family end
    end
    font = font or CreateFont(name)
  end

  EachPart(font, function (part, alphabet)
    part:SetFont(FileFor(alphabet or "roman", file), size, flags)
  end)
  return font
end

local function Style(font, shadowAlpha, spacing)
  EachPart(font, function (part)
    part:SetShadowColor(0, 0, 0, shadowAlpha)
    part:SetShadowOffset(1, -1)
    part:SetJustifyH("LEFT")
    part:SetJustifyV("MIDDLE")
    part:SetSpacing(spacing)
  end)
end

function Fonts:StyleLikeMessages(font)
  Style(font, 1, Core.db.profile.messageLeading)
end

local function Fetch(font)
  return LSM:Fetch(LSM.MediaType.FONT, font)
end

function Fonts:OnInitialize()
  self.fonts = {}
end

function Fonts:UpdateMessageFont()
  local profile = Core.db.profile
  self.fonts.GonkGlassMessageFont = self:Set("GonkGlassMessageFont", Fetch(profile.font), profile.messageFontSize, profile.fontFlags)
  Style(self.fonts.GonkGlassMessageFont, 1, profile.messageLeading)
end

function Fonts:UpdateEditBoxFont()
  local profile = Core.db.profile
  self.fonts.GonkGlassEditBoxFont = self:Set("GonkGlassEditBoxFont", Fetch(profile.font), profile.editBoxFontSize, profile.fontFlags)
  Style(self.fonts.GonkGlassEditBoxFont, 0, 3)
end

function Fonts:OnEnable()
  self:UpdateMessageFont()
  self:UpdateTabFont()
  self:UpdateEditBoxFont()

  Core:Subscribe(UPDATE_CONFIG, function (key)
    if key == "font" or key == "messageFontSize" or key == "messageLeading" then
      self:UpdateMessageFont()
    end

    if key == "font" or key == "tabFont" or key == "tabFontSize" then
      self:UpdateTabFont()
    end

    if key == "font" or key == "editBoxFontSize" then
      self:UpdateEditBoxFont()
    end
  end)
end

function Fonts:UpdateTabFont()
  local profile = Core.db.profile
  local font = (profile.tabFont ~= nil and profile.tabFont ~= "") and profile.tabFont or profile.font
  self.fonts.GonkGlassChatDockFont = self:Set("GonkGlassChatDockFont", Fetch(font), profile.tabFontSize or 12, profile.fontFlags)
  Style(self.fonts.GonkGlassChatDockFont, 0, 3)
end
