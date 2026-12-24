local Core, Constants = unpack(select(2, ...).Chat)
local History = Core:GetModule("History")

local C_Timer = C_Timer
local date = date
local time = time

local MAX_LINES = 50
local MAX_WHISPER_TABS = 20

local pendingWhispers = {}
local reloaded = false

local SEPARATOR = "Previous session, ended %s"
local SEPARATOR_COLOR = 0.5

local function GetFrames()
  return Core:GetModule("UIManager").state.frames
end

local function IsSeparator(line)
  return Core.Components.SeparatorText(line[1]) ~= nil
end

local function CleanUp(lines)
  local cleaned = {}
  local hasMessages = false
  local pending
  for _, line in ipairs(lines) do
    if IsSeparator(line) then
      if hasMessages and not pending then
        pending = line
      end
    else
      if pending then
        table.insert(cleaned, pending)
        pending = nil
      end
      table.insert(cleaned, line)
      hasMessages = true
    end
  end
  return cleaned
end

local function Lines(smf)
  local lines = {}
  for _, message in ipairs(smf.state.messages) do
    local raw = message.raw
    if raw and type(raw.text) == "string"
      and not (issecretvalue and issecretvalue(raw.text)) then
      table.insert(lines, { raw.text, raw.r, raw.g, raw.b, message.glassTime })
    end
  end

  lines = CleanUp(lines)
  while #lines > MAX_LINES do
    table.remove(lines, 1)
  end
  return CleanUp(lines)
end

local function Save()
  local history = {}
  local whisperTabs = {}
  local total = 0

  if Core.db.profile.keepHistory ~= false then
    for _, smf in pairs(GetFrames()) do
      local chatFrame = smf.chatFrame
      if chatFrame and smf.state and not smf.state.isCombatLog then
        local lines = Lines(smf)
        if #lines > 0 then
          history[chatFrame:GetName()] = lines
          total = total + #lines
        end
      end
    end

    for _, smf in pairs(Core:GetModule("UIManager").state.temporaryFrames) do
      local chatFrame = smf.chatFrame
      local target = chatFrame and chatFrame.chatTarget
      if chatFrame and smf.state and chatFrame.chatType == "WHISPER" and type(target) == "string"
        and not (issecretvalue and issecretvalue(target)) and target ~= "" then
        local lines = Lines(smf)
        table.insert(whisperTabs, { target = chatFrame.chatTarget, lines = lines })
        total = total + #lines
      end
    end

    for _, pending in pairs(pendingWhispers) do
      if #whisperTabs >= MAX_WHISPER_TABS then break end
      table.insert(whisperTabs, { target = pending.target, lines = pending.lines, savedAt = pending.savedAt })
      total = total + #pending.lines
    end
  end

  Core.db.char.history = history
  Core.db.char.whisperTabs = whisperTabs
  Core.db.char.historySavedAt = time()
  return total
end

local function SafeSave()
  pcall(Save)
end

local function Lasting(lines)
  if reloaded then return lines end
  local kept = {}
  for _, line in ipairs(lines) do
    if not (type(line[1]) == "string" and line[1]:find("|K", 1, true)) then table.insert(kept, line) end
  end
  return kept
end

local function AlreadyShown(smf, lines)
  local current = {}
  for _, message in ipairs(smf.state.messages) do
    local text = message.raw and message.raw.text
    if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
      current[text] = true
    end
  end

  local checked, found = 0, 0
  for i = #lines, math.max(1, #lines - 4), -1 do
    checked = checked + 1
    if current[lines[i][1]] then found = found + 1 end
  end

  return found > 0 and found >= math.min(3, checked)
end

local function WindowSeparator(separator)
  local gold = Constants.COLORS.apache
  local text = Core.Components.SeparatorText(separator) or separator
  return {
    text,
    gold.r * 0.85, gold.g * 0.85, gold.b * 0.85,
  }
end

local function FindWhisperTab(target)
  for _, smf in pairs(Core:GetModule("UIManager").state.temporaryFrames) do
    local chatFrame = smf.chatFrame
    local chatTarget = chatFrame and chatFrame.chatTarget
    if chatFrame and chatFrame.chatType == "WHISPER" and type(chatTarget) == "string"
      and not (issecretvalue and issecretvalue(chatTarget))
      and chatTarget:lower() == target:lower() then
      return smf
    end
  end
end

local function Restore()
  local history = Core.db.char.history
  if not history or Core.db.profile.keepHistory == false then return end

  local savedAt = Core.db.char.historySavedAt
  local separator = savedAt
    and string.format(SEPARATOR, date("%d %b, %H:%M", savedAt))
    or string.format(SEPARATOR, "earlier")

  local function Fill(smf, lines, tabSavedAt)
    local separator = tabSavedAt
      and string.format(SEPARATOR, date("%d %b, %H:%M", tabSavedAt)) or separator
    local at = tabSavedAt or savedAt
    local marked = not (at and time() - at < 300)
    local window = {}
    if marked then
      smf:BackFillMessage(nil, separator, SEPARATOR_COLOR, SEPARATOR_COLOR, SEPARATOR_COLOR)
      table.insert(window, WindowSeparator(separator))
    end
    for i = #lines, 1, -1 do
      local line = lines[i]
      local label = IsSeparator(line)
      if not (label and marked) then
        marked = marked or label
        smf:BackFillMessageAt(line[5], nil, line[1], line[2], line[3], line[4])
        table.insert(window, line)
      end
    end
    smf:BackFillWindow(window)
  end

  for _, smf in pairs(GetFrames()) do
    local chatFrame = smf.chatFrame
    local lines = chatFrame and history[chatFrame:GetName()]
    lines = lines and CleanUp(Lasting(lines))
    if lines and #lines > 0 and smf.state and not smf.state.didBackfill and not AlreadyShown(smf, lines) then
      Fill(smf, lines)
    end
  end

  local whisperTabs = Core.db.char.whisperTabs
  if not whisperTabs then return end
  wipe(pendingWhispers)
  for _, tab in ipairs(whisperTabs) do
    if type(tab.target) == "string" and tab.target ~= "" then
      local lines = tab.lines and CleanUp(Lasting(tab.lines))
      if lines and #lines > 0 then
        local smf = FindWhisperTab(tab.target)
        if smf then
          if smf.state and not AlreadyShown(smf, lines) then Fill(smf, lines, tab.savedAt) end
        else
          pendingWhispers[tab.target:lower()] = {
            target = tab.target, lines = lines, fill = Fill, savedAt = tab.savedAt or savedAt,
          }
        end
      end
    end
  end
end

local function WhisperTabOpened(chatType, chatTarget)
  if chatType ~= "WHISPER" or type(chatTarget) ~= "string" then return end
  if issecretvalue and issecretvalue(chatTarget) then return end
  local key = chatTarget:lower()
  if not pendingWhispers[key] then return end
  C_Timer.After(0, function ()
    local pending = pendingWhispers[key]
    local smf = pending and FindWhisperTab(pending.target)
    if not smf or not smf.state then return end
    pendingWhispers[key] = nil
    if not AlreadyShown(smf, pending.lines) then pending.fill(smf, pending.lines, pending.savedAt) end
  end)
end

function History:OnEnable()
  Core.db.RegisterCallback(self, "OnDatabaseShutdown", SafeSave)

  Core.db.global.historyDebug = nil

  local world = CreateFrame("Frame")
  world:RegisterEvent("PLAYER_ENTERING_WORLD")
  world:SetScript("OnEvent", function (self, _, _, isReload)
    self:UnregisterAllEvents()
    reloaded = isReload == true
  end)

  C_Timer.After(2, Restore)

  if _G.FCF_OpenTemporaryWindow then
    hooksecurefunc("FCF_OpenTemporaryWindow", WhisperTabOpened)
  end
end
