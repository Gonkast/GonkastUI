local Core, Constants = unpack(select(2, ...).Chat)

local MouseEnter = Constants.ACTIONS.MouseEnter
local MouseLeave = Constants.ACTIONS.MouseLeave

local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

local CreateFrame = CreateFrame
local Mixin = Mixin

local MainContainerFrameMixin = {}

function MainContainerFrameMixin:Init()
  self.state = {
    mouseOver = false
  }

  self:SetWidth(Core.db.profile.frameWidth)
  self:SetHeight(Core.db.profile.frameHeight)

  Core:Subscribe(UPDATE_CONFIG, function (key)
    if key == "frameWidth" then
      self:SetWidth(Core.db.profile.frameWidth)
    end

    if key == "frameHeight" then
      self:SetHeight(Core.db.profile.frameHeight)
    end
  end)
end

function MainContainerFrameMixin:OnFrame()
  local mouseOver = self:IsMouseOver()
    or (self.chatButtons ~= nil and self.chatButtons:IsMouseOverButtons())
    or (self.held ~= nil and self.held())
  if self.state.mouseOver ~= mouseOver then
    if not self.state.mouseOver then
      Core:Dispatch(MouseEnter())
    else
      Core:Dispatch(MouseLeave())
    end

    self.state.mouseOver = not self.state.mouseOver
  elseif mouseOver then
    local dock = _G.GeneralDockManager
    if dock and dock.hideAg and (dock.hideAg:IsPlaying() or not dock:IsShown()) then
      dock:Show()
    end
  end
end

Core.Components.CreateMainContainerFrame = function (name, parent)
  local frame = CreateFrame("Frame", name, parent)
  local object = Mixin(frame, MainContainerFrameMixin)
  object:Init()
  return object
end
