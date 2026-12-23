local Core = unpack(select(2, ...).Chat)

local C_XMLUtil = C_XMLUtil
local CreateFrame = CreateFrame

local TEMPLATES = {
  { name = "SharedButtonSmallTemplate", scale = 1 },
  { name = "SharedButtonTemplate", scale = 1 },
  { name = "SharedButtonLargeTemplate", scale = 0.7 },
  { name = "UIPanelButtonTemplate", scale = 1 },
}

local chosen

local function ChooseTemplate()
  if chosen then return chosen end
  for _, template in ipairs(TEMPLATES) do
    if not C_XMLUtil or not C_XMLUtil.GetTemplateInfo or C_XMLUtil.GetTemplateInfo(template.name) then
      chosen = template
      return chosen
    end
  end
  chosen = TEMPLATES[#TEMPLATES]
  return chosen
end

Core.Components.CreateButton = function (parent, extraTemplate)
  local template = ChooseTemplate()
  local templates = extraTemplate and (template.name..", "..extraTemplate) or template.name
  local button = CreateFrame("Button", nil, parent, templates)
  button:SetScale(template.scale)

  local function Resize()
    if _G.DynamicResizeButton_Resize and button.padding then
      _G.DynamicResizeButton_Resize(button)
    else
      button:SetWidth(button:GetTextWidth() + 40)
    end
  end

  hooksecurefunc(button, "SetText", Resize)

  if template.name == "UIPanelButtonTemplate" then
    button:SetHeight(22)
  else
    button.padding = 40
  end

  return button
end
