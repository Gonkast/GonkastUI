local _, ns = ...

local M = ns:GetModule("Chat")
local Pad = ns.Pad
local SCROLL = 20
local LEFT, RIGHT = "PADLSHOULDER", "PADRSHOULDER"

local function Party() return IsInGroup(_G.LE_PARTY_CATEGORY_HOME) end
local function Raid() return IsInRaid(_G.LE_PARTY_CATEGORY_HOME) end
local function Instance() return IsInGroup(_G.LE_PARTY_CATEGORY_INSTANCE) end
local function Officer()
    local guild = _G.C_GuildInfo
    return IsInGuild() and guild and guild.IsGuildOfficer and guild.IsGuildOfficer() or false
end
local KINDS = {
    { "SAY", "Say" }, { "PARTY", "Party", Party }, { "RAID", "Raid", Raid }, { "INSTANCE_CHAT", "Instance", Instance },
    { "GUILD", "Guild", function() return IsInGuild() end }, { "OFFICER", "Officer", Officer }, { "YELL", "Yell" },
}

local function Still() end
M.Quiet = function(chatFrame)
    if _G.ConsolePort or not (Pad and Pad.OnShortcut and chatFrame.SetGamepadFocus) then return end
    chatFrame.SetGamepadFocus, chatFrame.ClearGamepadFocus = Still, Still
end

local function Chosen()
    local dock, get = _G.GENERAL_CHAT_DOCK, _G.FCFDock_GetSelectedWindow
    return dock and get and get(dock) or nil
end

local function Beside(by)
    local list, now = _G.GENERAL_CHAT_DOCK and GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES or {}, Chosen()
    if #list < 2 then return end
    for i, f in ipairs(list) do
        if f == now then return list[(i - 1 + by) % #list + 1]:GetName() .. "Tab" end
    end
end

local function Secure(text)
    local command = text:match("^/%S+")
    return command and _G.IsSecureCmd and IsSecureCmd(command:lower()) and command or nil
end

local function Send(box)
    if Secure(box:GetText()) then return end
    if _G.AutoCompleteEditBox_OnEnterPressed and AutoCompleteEditBox_OnEnterPressed(box) then return end
    box:SendMessage()
end

local function Leave(box)
    if box:GetText() ~= "" then box:ClearChat() end
    if box:HasFocus() then box:ClearFocus() end
end

local function Aim(box, kind, to)
    if kind == "CHANNEL" then box:SetChannelTarget(to) end
    box:SetChatType(kind)
    box:SetStickyType(kind)
    box:UpdateHeader()
end

local function Answer(box, name, kind)
    box:SetTellTarget(name)
    box:SetChatType(kind)
    box:UpdateHeader()
end

local function Where(box)
    Pad.Menu(box, function(_, root)
        root:CreateTitle("Write to")
        local now, at = box:GetChatType(), box:GetChannelTarget()
        for _, k in ipairs(KINDS) do
            if not k[3] or k[3]() then
                root:CreateRadio(_G["CHAT_MSG_" .. k[1]] or k[2], function() return now == k[1] end, function() Aim(box, k[1]) end)
            end
        end
        local util = _G.ChatFrameUtil
        if util and util.GetLastTellTarget then
            local name, kind = util.GetLastTellTarget()
            if ns.API.IsSafeString(name) and kind then
                root:CreateRadio("Last whisper", function() return now == kind end, function() Answer(box, name, kind) end)
            end
        end
        local list = { GetChannelList() }
        for i = 1, #list, 3 do
            local id, name, off = list[i], list[i + 1], list[i + 2]
            if not off then
                root:CreateRadio(id .. ". " .. name, function() return now == "CHANNEL" and at == id end,
                    function() Aim(box, "CHANNEL", id) end)
            end
        end
    end)
end

M.PadChat = function(ui)
    local box = ui.editBox
    if not (box and Pad and Pad.OnShortcut and box.SendMessage and box.SetChatType) then return end
    local free = true
    local page = CreateFrame("Frame", "GonkastUIChatPad", ui.container)
    page:SetAllPoints(ui.container)
    page.padBox = box
    page.padWhen = function() return box:HasFocus() end
    page.padClose = function() Leave(box) end
    page.padSays = function() return box:GetText() ~= "" and "Cancel" or "Leave" end
    page.padWheel = function(way)
        local now = Chosen()
        for _, list in ipairs({ ui.state.frames, ui.state.temporaryFrames }) do
            for _, view in pairs(list) do
                if view.chatFrame == now then
                    if not view.state.isCombatLog then view:ScrollMessages(way > 0 and -SCROLL or SCROLL)
                    elseif way > 0 then now:ScrollUp() else now:ScrollDown() end
                end
            end
        end
    end
    page.padBinds = function()
        free = free or not (Pad.Down(LEFT) or Pad.Down(RIGHT))
        local back, on = Beside(-1), Beside(1)
        if not (free and back) then return end
        return { [LEFT] = { back, "LeftButton" }, [RIGHT] = { on, "LeftButton" } }
    end
    page.padHints = function(Add)
        if Beside(1) and Pad.Icon(RIGHT) then Add(LEFT, Pad.Icon(RIGHT) .. " Tabs") end
    end
    box.padHome = page
    box.padKeys = {
        PAD1 = { says = function()
            local command = Secure(box:GetText())
            return command and "Press Enter for " .. command or "Send"
        end, run = Send },
        PAD3 = { says = "Channel", run = Where },
    }
    Pad.Window(page, true)
    Pad.Window(box, true)
    ui.container.held = function() return Pad.active and Pad.node == box end
    local heard
    local function Talk()
        if not Pad.Theirs() then return end
        if box:HasFocus() then return Leave(box) end
        free = false
        local util = _G.ChatFrameUtil
        local open = util and util.OpenChat or _G.ChatFrame_OpenChat
        if open then open() end
        Pad.Soon()
    end
    local function Hear() heard = heard or Pad.OnShortcut("SetUpDpadBottom", "dpadBottomButton", Talk) end
    Hear()
    Pad.OnChange(Hear)
end
