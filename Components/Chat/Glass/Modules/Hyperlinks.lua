local Core, Constants = unpack(select(2, ...).Chat)
local Hyperlinks = Core:GetModule("Hyperlinks")

local OpenCopy = Constants.ACTIONS.OpenCopy
local OpenNews = Constants.ACTIONS.OpenNews

local HYPERLINK_CLICK = Constants.EVENTS.HYPERLINK_CLICK
local HYPERLINK_ENTER = Constants.EVENTS.HYPERLINK_ENTER
local HYPERLINK_LEAVE = Constants.EVENTS.HYPERLINK_LEAVE

local BattlePetToolTip_ShowLink = BattlePetToolTip_ShowLink
local BattlePetTooltip = BattlePetTooltip
local GameTooltip = GameTooltip
local ShowUIPanel = ShowUIPanel
local UIParent = UIParent
local strmatch = strmatch
local strsplit = strsplit

local linkTypes = {
  item = true,
  enchant = true,
  spell = true,
  quest = true,
  achievement = true,
  currency = true,
  battlepet = true,
}

local function RecipeMenu(recipeID, text)
  local TradeSkill, MenuUtil = _G.C_TradeSkillUI, _G.MenuUtil
  if not (TradeSkill and TradeSkill.SetRecipeTracked and TradeSkill.IsRecipeTracked
    and MenuUtil and MenuUtil.CreateContextMenu) then
    return false
  end
  local name = type(text) == "string" and strmatch(text, "%[(.-)%]") or nil
  MenuUtil.CreateContextMenu(nil, function (_, rootDescription)
    if name then rootDescription:CreateTitle(name) end
    local tracked = TradeSkill.IsRecipeTracked(recipeID, false)
    rootDescription:CreateButton(tracked and "Untrack Recipe" or "Track Recipe", function ()
      TradeSkill.SetRecipeTracked(recipeID, not tracked, false)
    end)
  end)
  return true
end

function Hyperlinks.OpenClubTicket(link)
  if type(link) ~= "string" or (issecretvalue and issecretvalue(link)) then return false end
  if not strmatch(link, "^clubTicket:") then return false end
  local frame = _G.CommunitiesFrame
  if not (frame and frame:IsShown()) and _G.ToggleCommunitiesFrame then
    pcall(_G.ToggleCommunitiesFrame)
  end
  return true
end

function Hyperlinks:OnInitialize()
  self.state = {
    showingTooltip = nil
  }
end

function Hyperlinks:OnEnable()
  _G.hooksecurefunc("SetItemRef", function(link)
    if type(link) ~= "string" or (issecretvalue and issecretvalue(link)) then return end
    local linkType, addon, param1 = strsplit(":", link)
    if linkType == "garrmission" and addon == "Glass" then
      if param1 == "opennews" then
        Core:Dispatch(OpenNews())
      end
    end
  end)

  Core:Subscribe(HYPERLINK_CLICK, function (payload)
    local link, text, button, chatFrame = unpack(payload)

    local url = strmatch(link, "^glassurl:(.+)$")
    if url then
      Core:Dispatch(OpenCopy({ title = "GonkastUI Chat: Copy link", text = url, height = 140 }))
      return
    end

    local stamp = strmatch(link, "^glasstime:(%d+)$")
    if stamp then
      local text = Core:GetModule("TextProcessing"):StampText(stamp)
      if not text then return end
      if _G.IsShiftKeyDown() then
        local escaped = text:gsub("|", "||")
        local ChatUtil = _G.ChatFrameUtil
        local GetActive = (ChatUtil and ChatUtil.GetActiveWindow) or _G.ChatEdit_GetActiveWindow
        local active = GetActive and GetActive()
        if active then
          active:Insert(escaped)
        else
          local OpenChat = (ChatUtil and ChatUtil.OpenChat) or _G.ChatFrame_OpenChat
          if OpenChat then OpenChat(escaped) end
        end
      else
        Core:Dispatch(OpenCopy({ title = "GonkastUI Chat: Copy message", text = text, height = 140 }))
      end
      return
    end

    if Hyperlinks.OpenClubTicket(link) then return end

    if button == "RightButton" then
      local recipeID = tonumber(strmatch(link, "^enchant:(%d+)"))
      if recipeID and RecipeMenu(recipeID, text) then return end
    end

    self.fromGlass, self.clickLink, self.clickChatFrame = true, link, chatFrame
    local frameForGame = button ~= "RightButton" and chatFrame or nil
    local ok, problem = pcall(_G.SetItemRef, link, text, button, frameForGame)
    self.fromGlass = false
    if not ok then geterrorhandler()(problem) end
  end)

  local Menu, MenuUtil = _G.Menu, _G.MenuUtil
  local copyText = _G.COPY_CHARACTER_NAME
  if Menu and Menu.ModifyMenu and MenuUtil and MenuUtil.GetElementText and copyText then
    local function ChangeCopy(_, rootDescription, contextData)
      if not self.fromGlass or not rootDescription.EnumerateElementDescriptions then return end
      local name = contextData and contextData.name
      if type(name) ~= "string" then return end
      for _, description in rootDescription:EnumerateElementDescriptions() do
        if MenuUtil.GetElementText(description) == copyText and description.SetResponder then
          description:SetResponder(function ()
            Core:Dispatch(OpenCopy({ title = "GonkastUI Chat: Copy name", text = name, height = 140 }))
          end)
        end
      end
    end
    for _, which in ipairs({ "FRIEND", "FRIEND_OFFLINE", "BN_FRIEND", "BN_FRIEND_OFFLINE", "CHAT_ROSTER",
      "PLAYER", "PARTY", "RAID_PLAYER", "GUILD", "GUILD_OFFLINE",
      "COMMUNITIES_WOW_MEMBER", "COMMUNITIES_GUILD_MEMBER" }) do
      Menu.ModifyMenu("MENU_UNIT_"..which, ChangeCopy)
    end
  end

  local OPEN_SEPARATE = "Open in Separate Window"
  local MOVE_TO_TAB = "Move to New Tab"
  local SEPARATE_WIDTH, SEPARATE_HEIGHT, SEPARATE_GAP = 380, 170, 30
  local function OpenSeparate(chatFrame, chatType, chatTarget)
    local dock = _G.GENERAL_CHAT_DOCK
    local before = {}
    for _, frame in ipairs(dock and dock.DOCKED_CHAT_FRAMES or {}) do before[frame] = true end
    _G.ChatFrameUtil.PopOutChat(chatFrame, chatType, chatTarget)

    local window
    for _, frame in ipairs(dock and dock.DOCKED_CHAT_FRAMES or {}) do
      if not before[frame] then window = frame end
    end
    if not window or not _G.FCF_UnDockFrame then return end

    _G.FCF_UnDockFrame(window)
    window:SetSize(SEPARATE_WIDTH, SEPARATE_HEIGHT)
    if _G.FCF_SetChatWindowFontSize then
      _G.FCF_SetChatWindowFontSize(nil, window, Core.db.profile.messageFontSize)
    end

    local screenWidth, screenHeight = _G.UIParent:GetWidth(), _G.UIParent:GetHeight()
    local x, y = (screenWidth - SEPARATE_WIDTH) / 2, (screenHeight - SEPARATE_HEIGHT) / 2
    local glass = _G.GonkGlassFrame
    local where = Core.db.profile.windowOpenPosition or "above"
    if where ~= "center" and glass and glass:GetRight() then
      local aboveX, aboveY = glass:GetLeft(), glass:GetTop() + SEPARATE_GAP
      if where == "right" then
        x, y = glass:GetRight() + SEPARATE_GAP, glass:GetBottom()
        if x + SEPARATE_WIDTH > screenWidth then x, y = aboveX, aboveY end
      elseif where == "left" then
        x, y = glass:GetLeft() - SEPARATE_GAP - SEPARATE_WIDTH, glass:GetBottom()
        if x < 0 then x, y = aboveX, aboveY end
      else
        x, y = aboveX, aboveY
      end
      local buttons = _G[window:GetName().."ButtonFrame"]
      local leftRoom = (buttons and buttons:GetWidth() or 30) + 4
      x = math.max(leftRoom, math.min(x, screenWidth - SEPARATE_WIDTH))
      y = math.max(0, math.min(y, screenHeight - SEPARATE_HEIGHT - 30))
    end
    window:ClearAllPoints()
    window:SetPoint("BOTTOMLEFT", _G.UIParent, "BOTTOMLEFT", x, y)
    if _G.FCF_SetLocked then _G.FCF_SetLocked(window, false) end
    if _G.FCF_SetTabPosition then _G.FCF_SetTabPosition(window, 0) end
    if _G.FCF_UpdateButtonSide then _G.FCF_UpdateButtonSide(window) end
    if _G.FCF_SavePositionAndDimensions then _G.FCF_SavePositionAndDimensions(window) end
  end

  local moveText = _G.MOVE_TO_NEW_WINDOW
  local ChatFrameUtil = _G.ChatFrameUtil
  if Menu and Menu.ModifyMenu and MenuUtil and MenuUtil.GetElementText and moveText
    and ChatFrameUtil and ChatFrameUtil.PopOutChat then
    local function HoldsOne(chatFrame)
      local count = 0
      for _, name in pairs(chatFrame.channelList or {}) do
        if name then count = count + 1 end
      end
      for _, kind in pairs(chatFrame.messageTypeList or {}) do
        if kind and kind ~= "CHANNEL" then count = count + 1 end
      end
      return count <= 1
    end
    local function LoneChannel(owner, rootDescription, contextData)
      local chatFrame = contextData and contextData.chatFrame or owner
      local ui = Core:GetModule("UIManager", true)
      if not (chatFrame and ui and ui.IsSeparateWindow and ui:IsSeparateWindow(chatFrame)
        and HoldsOne(chatFrame) and rootDescription.EnumerateElementDescriptions) then
        return
      end
      for _, description in rootDescription:EnumerateElementDescriptions() do
        if MenuUtil.GetElementText(description) == moveText and description.SetEnabled then
          description:SetEnabled(false)
          if description.SetTooltip then
            description:SetTooltip(function (tooltip, element)
              _G.GameTooltip_SetTitle(tooltip, MenuUtil.GetElementText(element))
              _G.GameTooltip_AddNormalLine(tooltip, "This channel already has its own window.")
            end)
          end
        end
      end
    end

    Menu.ModifyMenu("MENU_CHAT_FRAME_CHANNEL", function (owner, rootDescription, contextData)
      if not self.fromGlass then
        local ok, problem = pcall(LoneChannel, owner, rootDescription, contextData)
        if not ok then geterrorhandler()(problem) end
        return
      end
      local chatFrame, link = self.clickChatFrame, self.clickLink
      if not chatFrame or type(link) ~= "string"
        or not rootDescription.EnumerateElementDescriptions then
        return
      end
      local _, chatType, chatTarget = strsplit(":", link)
      if not chatType then return end
      chatType = strupper(chatType)
      for _, description in rootDescription:EnumerateElementDescriptions() do
        if MenuUtil.GetElementText(description) == moveText and description.SetResponder then
          description:SetResponder(function ()
            ChatFrameUtil.PopOutChat(chatFrame, chatType, chatTarget)
          end)
          if description.AddInitializer then
            description:AddInitializer(function (button)
              if button.fontString and button.fontString.SetTextToFit then
                button.fontString:SetTextToFit(MOVE_TO_TAB)
              end
            end)
          end
        end
      end

      if rootDescription.CreateButton then
        local button = rootDescription:CreateButton(OPEN_SEPARATE, function ()
          OpenSeparate(chatFrame, chatType, chatTarget)
        end)
        if _G.FCF_CanOpenNewWindow and not _G.FCF_CanOpenNewWindow() and button.SetEnabled then
          button:SetEnabled(false)
        end
      end
    end)
  end

  Core:Subscribe(HYPERLINK_ENTER, function (payload)
    local link, text = unpack(payload)
    local t = string.match(link, "^(.-):")

    if linkTypes[t] then
      if t == "battlepet" then
        self.state.showingTooltip = BattlePetTooltip
        GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR")
        BattlePetToolTip_ShowLink(text)
      else
        self.state.showingTooltip = GameTooltip
        ShowUIPanel(GameTooltip)
        GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR")
        GameTooltip:SetHyperlink(link)
        GameTooltip:Show()
      end
    end
  end)

  Core:Subscribe(HYPERLINK_LEAVE, function (link)
    if self.state.showingTooltip then
      self.state.showingTooltip:Hide()
      self.state.showingTooltip = false
    end
  end)
end
