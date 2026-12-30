local Addon, ns = ...

local M = ns:NewModule("Dialogue")
M.label = "Dialogue (NPCs and Birdy)"
M.defaults = { profile = { npc = true, birdy = true, narrator = true, follow = true, voices = {}, scale = 0.75, stories = "often" } }

local C = ns.Canvas
local API = ns.API
local SHADE = "Interface\\AddOns\\" .. Addon .. "\\Media\\FX\\dialogue_shade.tga"
local SLICE, PAD_X, PAD_Y, DIM = 48, 46, 37, 0.47
local MID, WIDTH, HEIGHT, SIZE, SPACING = 960, 640, 96, 19, 3
local NPC_Y, BIRDY_Y = 500, 300
local MOVE, FAR, AWAY, BACK, DRIFT = 0.5, 120, 0.35, 0.6, 12
local FLOOR = 0.72
local EDGE, UNDER, LOWEST, UNDER_TARGET = 40, 26, 300, 385
local BESIDE, ROOM, AIR, TALL = 0.135, 0.06, 10, 150
local HEADS, STEPS = { 0.28, 0.4, 0.17 }, { 0, 0.07, -0.08, -0.16 }
local LENS, BODY, RIDER = 0.889, 0.6, 1.2
local PANELS = {
    "DUIQuestFrame", "DUIBookFrame", "GossipFrame", "QuestFrame", "ItemTextFrame", "StackSplitFrame", "SettingsPanel", "CharacterFrame", "PlayerSpellsFrame", "SpellBookFrame", "WorldMapFrame", "MerchantFrame", "MailFrame",
    "BankFrame", "AuctionHouseFrame", "ProfessionsFrame", "TradeSkillFrame", "FriendsFrame", "PVEFrame", "CollectionsJournal",
    "ClassTrainerFrame", "TradeFrame", "QuestLogFrame",
}
local PIECES = {
    "GonkastUITrackerHot", "GonkastUIAurasHot", "GonkGlassFrame", "GonkastUIMinimapHot", "GonkastUIPlayerFrame", "GonkastUIPetFrame",
    "GonkastUIToTFrame", "GonkastUIFocusFrame", "GonkastUIActionBar", "GonkastUIActionBar2", "GonkastUIBossBar", "GonkastUILootRow",
    "GonkastUIActionBar3", "GonkastUISideBar", "GonkastUIActionBar5", "GonkastUIActionBar6", "GonkastUIActionBar7", "GonkastUIActionBar8",
}
local ROWS = { { "GonkastUIPartyFrame", 4 }, { "GonkastUIBossFrame", 5 }, { "GonkastUIArenaFrame", 5 }, { "GonkastUIRaidGroup", 8 } }
local IN, OUT, LENGTH, PACE = 0.35, 0.6, 30, 45
local CLEAR, STEP = 0.25, 0.05
local SWEEP, MIDWAY = 0.7, 0.4
local LINGER, CUT = 1, 2000
local CATCH = 3
local GLIMPSE = 0.2
local PAGES = { "DUIQuestFrame", "DUIBookFrame", "GossipFrame", "QuestFrame", "ItemTextFrame" }
local DUCK, RISE, REST = 0.12, 0.35, 0.25
local seen = 0
local SHOW, CENTERED = 30, 10
local READ, GLANCE, SHORTEST = 20, 1.5, 2.5
local REQUEST = "TALKINGHEAD_REQUESTED"

local function Leave(f) if f:IsShown() then f.leaving = true end end

local function Cursor()
    local x, y = GetCursorPosition()
    local k = C.Root():GetEffectiveScale()
    return x / k, y / k
end

local function Within(d, a, b, size) return math.max(-a, math.min(size - b, d)) end

local function Grab(f)
    if InCombatLockdown() then return end
    local root, box = C.Root(), f.box
    local k = box:GetEffectiveScale() / root:GetEffectiveScale()
    local x, y = C.Move(f.piece)
    local cx, cy = Cursor()
    f.grab = { cx = cx, cy = cy, x = x, y = y,
        l = box:GetLeft() * k - root:GetLeft(), r = box:GetRight() * k - root:GetLeft(),
        t = root:GetTop() - box:GetTop() * k, b = root:GetTop() - box:GetBottom() * k }
end

local function Drag(f)
    local g, root = f.grab, C.Root()
    local cx, cy = Cursor()
    local x = g.x + Within(cx - g.cx, g.l, g.r, root:GetWidth())
    local y = g.y + Within(g.cy - cy, g.t, g.b, root:GetHeight())
    if math.abs(x) < CENTERED and not IsShiftKeyDown() then x = 0 end
    C.SetMove(f.piece, math.floor(x + 0.5), math.floor(y + 0.5))
end

M.PageOpen = function()
    for _, name in ipairs(PAGES) do
        local page = _G[name]
        if type(page) == "table" and page.IsVisible and page:IsVisible() then
            seen = GetTime()
            return true
        end
    end
    return GetTime() - seen < REST
end

local function Yields()
    if M.testing then return false end
    local db = M.told == "narrator" and _G.QuestNarratorDB
    return not (db and db.subtitles == "always") and M.PageOpen()
end

local function Fade(f, v)
    f.fade = v
    f:SetAlpha(v * f.veil)
end

local function Veil(f, dt)
    local to = Yields() and 0 or 1
    if f.veil == to then return end
    f.veil = to == 0 and math.max(0, f.veil - dt / DUCK) or math.min(1, f.veil + math.min(dt, STEP) / RISE)
    f.box:EnableMouse(f.veil > 0 and M.told ~= nil)
    Fade(f, f.fade)
end

local function Tick(f, dt)
    if f.yields then Veil(f, dt) end
    if f.grab then Drag(f) end
    if f.read then M.ReadOn(f, dt) end
    if f.typing and f.leaving then
        f.v = f.v - dt / CLEAR
        if f.v <= 0 then f:Hide() return end
        f.text:SetAlphaGradient(math.floor(f.at * f.v), LENGTH)
        f.shade:SetAlpha(DIM * f.v)
        return
    end
    if f.typing then
        f.at = f.at + math.min(dt, STEP) * f.pace
        local reach = f.read and f.read.reach
        if reach and f.at < reach then f.at = math.min(reach, f.at + math.min(dt, STEP) * f.pace * CATCH) end
        local at = f.at
        if f.sweep then
            f.sweep = math.min(1, f.sweep + math.min(dt, STEP) / SWEEP)
            at = math.min(at, f.long) * (1 - (1 - f.sweep) ^ 3)
            if f.sweep == 1 then f.sweep = nil end
        end
        f.seen = at
        if not f.text:SetAlphaGradient(at, LENGTH) and not f.sweep then f.typing = false end
    end
    if f.left then
        f.left = f.left - dt
        if f.left <= 0 and not (f.close and f.box:IsMouseOver()) then
            f.left, f.leaving = nil, true
            if f.close then f.close() end
        end
    end
    if f.leaving then
        f.v = f.v - dt / OUT
        if f.v <= 0 then f:Hide() return end
        Fade(f, f.v)
    elseif f.v < 1 then
        f.v = math.min(1, f.v + dt / IN)
        f.shade:SetAlpha(DIM * f.v)
        if not f.text.SetAlphaGradient then f.text:SetAlpha(f.v) end
    end
end

local function Build(name, group, anchor, piece)
    local f = CreateFrame("Frame", name, C.Group(group, anchor, "DIALOG"))
    f:SetSize(WIDTH, HEIGHT)
    f:Hide()
    f.v, f.piece, f.size, f.spacing = 0, piece, SIZE, SPACING
    f.veil, f.fade = 1, 1
    local box = CreateFrame("Button", nil, f)
    f.box = box
    box:SetPoint("TOP", f, "TOP", 0, 0)
    box:EnableMouse(false)
    box:SetScript("OnMouseDown", function(_, button)
        if M.testing and button == "LeftButton" then Grab(f) end
    end)
    box:SetScript("OnMouseUp", function(_, button)
        if not M.testing then return end
        f.grab = nil
        if button == "RightButton" and not InCombatLockdown() then C.SetMove(piece, 0, 0) end
        M:KeepTest()
    end)
    local shade = box:CreateTexture(nil, "BACKGROUND")
    shade:SetTexture(SHADE)
    shade:SetAlpha(0)
    f.shade = shade
    if shade.SetTextureSliceMargins then shade:SetTextureSliceMargins(SLICE, SLICE, SLICE, SLICE) end
    shade:SetPoint("TOPLEFT", box, "TOPLEFT", -PAD_X, PAD_Y)
    shade:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", PAD_X, -PAD_Y)
    f.text = box:CreateFontString(nil, "OVERLAY")
    f.text:SetPoint("TOP", box, "TOP", 0, 0)
    f.text:SetWidth(WIDTH)
    f.text:SetJustifyH("CENTER")
    f.text:SetJustifyV("TOP")
    f.text:SetSpacing(SPACING)
    C.StyleText(f.text, SIZE)
    f:SetScript("OnUpdate", Tick)
    f:SetScript("OnHide", function() f.v, f.left, f.leaving, f.typing, f.grab = 0, nil, nil, false, nil; M.Dim(f) end)
    return f
end

local function Measure(fs, method)
    local v = fs[method] and fs[method](fs)
    return API.IsSafeNumber(v) and v > 0 and v
end

local function Say(f, name, text, o)
    local fs = f.text
    C.StyleText(fs, SIZE)
    if o.font then
        local _, px, flags = fs:GetFont()
        fs:SetFont(o.font, px, flags)
    end
    if o.color then fs:SetTextColor(o.color[1], o.color[2], o.color[3]) else C.Paint(fs, "text") end
    local size = #text
    if name then
        local c = C.Color("title")
        text = ("|cff%02x%02x%02x%s:|r %s"):format(c[1] * 255, c[2] * 255, c[3] * 255, name, text)
    end
    text = M.Follow(f, text, { seconds = o.seconds, at = o.from, cues = o.cues, held = o.held, skip = #text - size })
    fs:SetText(text)
    f.box:SetSize(math.min(WIDTH, Measure(fs, "GetWrappedWidth") or WIDTH), Measure(fs, "GetStringHeight") or fs:GetHeight())
    f.seen, f.at, f.pace, f.left, f.leaving, f.sweep = 0, 0, o.pace or PACE, o.stay, nil, nil
    f.typing = fs.SetAlphaGradient ~= nil
    Fade(f, 1)
    f.shade:SetAlpha(DIM * f.v)
    f:Show()
    if f.typing then fs:SetAlphaGradient(0, LENGTH) end
end

local running

M.HasPlumber = function()
    return ns.IsRetailContent and ns:IsAddOnEnabled("Plumber") and type(_G.PlumberDB) == "table"
end

M.Taken = function()
    if not M.HasPlumber() then return false end
    if running ~= nil then return running end
    return _G.PlumberDB.TalkingHead_MasterSwitch == true
end

M.Window = function(self)
    if M.HasPlumber() and _G.PlumberDB.TalkingHead_MasterSwitch == true then return "plumber" end
    return self.db.profile.npc and "gonkast" or "game"
end

M.SetWindow = function(self, v)
    if M.HasPlumber() then
        if running == nil then running = _G.PlumberDB.TalkingHead_MasterSwitch == true end
        _G.PlumberDB.TalkingHead_MasterSwitch = v == "plumber"
    end
    if v ~= "plumber" then self.db.profile.npc = v == "gonkast" end
    self:Claim()
end

M.Claim = function(self)
    self.mine = false
    if M.Taken() then return end
    self.mine = self:IsEnabled() and self.db.profile.npc
    local head = _G.TalkingHeadFrame
    if not (head and head.IsEventRegistered) then return end
    if self.mine and head:IsEventRegistered(REQUEST) then
        self.muted = true
        head:UnregisterEvent(REQUEST)
    elseif not self.mine and self.muted then
        self.muted = nil
        head:RegisterEvent(REQUEST)
    end
end

local function Quiet(self, fade)
    if self.voice then StopSound(self.voice, fade) end
    self.voice = nil
end

local function Narrator() return _G.QuestNarratorAPI end

M.HasNarrator = function()
    local api = Narrator()
    return api ~= nil and api.SetSubtitleProvider ~= nil
end

local function Tell(self, line, elapsed, spot)
    if not (self:IsEnabled() and (line.guest or self.db.profile.narrator)) then return false end
    if self.testing then self:Test(false) end
    local jump = not self.npc:IsShown()
    self.told, self.spot = line.guest and "guest" or "narrator", not C.Moved("talk") and spot or nil
    self:Seat(jump)
    self.npc.box:EnableMouse(true)
    Say(self.npc, line.first and line.speaker or nil, line.shown,
        { pace = strlenutf8(line.shown) / line.seconds + 10, color = line.narrate and C.Color("muted") or nil,
            seconds = line.seconds, from = elapsed, cues = line.cues, held = line.guest and line.held or not line.guest and Narrator().IsPaused or nil })
    self.npc.at = elapsed * self.npc.pace
    local late = jump and elapsed > MIDWAY
    if late then
        local s = self.seat
        self.go = { x = s.x, y = s.y, side = s.side, far = true, back = true, t = 0, v = 0 }
        self.npc.box:SetAlpha(0)
        self.npc.sweep = self.npc.typing and 0 or nil
        self.npc.long = strlenutf8(line.shown) + LENGTH
    end
    if self.npc.typing then self.npc.text:SetAlphaGradient(late and 0 or self.npc.at, LENGTH) end
    return true
end

local function Told(self, soft, who)
    if not self.told or who and self.told ~= who then return end
    self.told = nil
    self.npc.box:EnableMouse(false)
    if soft then self.npc.left = LINGER else Leave(self.npc) end
end

M.ShowGuest = Tell
M.HideGuest = function(self, soft) Told(self, soft, "guest") end

local EVENTS = {}

EVENTS[REQUEST] = function(self)
    self:Claim()
    if not self.mine then return end
    local display, _, vo, time, line, lines, name, text = C_TalkingHead.GetCurrentLineInfo()
    if not display or display == 0 then return end
    Told(self)
    self.spot = nil
    self:Seat(true)
    Quiet(self)
    if vo then
        local ok, voice = PlaySound(vo, "Talking Head", true, true)
        if ok then self.voice = voice end
    end
    if not (API.IsSafeString(text) and API.IsSafeString(name)) or text == "" then return end
    self:Test(false)
    local ok, clean = pcall(string.format, text)
    if ok then text = clean end
    if not API.IsSafeNumber(time) or time <= 0 then time = 3 + #text / 15 end
    local again = line ~= 0 and name == self.speaker
    self.speaker = name
    local last = not (line and lines) or line + 1 >= lines
    Say(self.npc, not again and name ~= "" and name or nil, text,
        { pace = strlenutf8(text) / time + 10, stay = time + (last and LINGER or 0), seconds = time })
end

EVENTS.TALKINGHEAD_CLOSE = function(self)
    if not self.mine then return end
    self.speaker = nil
    Quiet(self, CUT)
    if self.npc:IsShown() and not self.testing then self.npc.left = math.min(self.npc.left or LINGER, LINGER) end
end

EVENTS.LOADING_SCREEN_ENABLED = function(self)
    self:Test(false)
    self.speaker = nil
    Quiet(self)
    self.npc:Hide()
end

local function Closed() seen = GetTime() end
EVENTS.GOSSIP_CLOSED, EVENTS.QUEST_FINISHED, EVENTS.ITEM_TEXT_CLOSED = Closed, Closed, Closed

local function Bubble() return _G.BirdyBubble end

EVENTS.PLAYER_REGEN_DISABLED = function(self)
    self:Test(false)
    if self.birdy then
        if self.db.profile.birdy then Bubble():Hide() end
        self.birdy:Hide()
    end
end

M.HasBirdy = function() return Bubble() ~= nil and Bubble().text ~= nil end

local function ReadingTime(text)
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    local k = _G.BirdyDB and _G.BirdyDB.bubbleTime
    return math.max(SHORTEST, GLANCE + strlenutf8(plain) / READ) * (API.IsSafeNumber(k) and k or 1)
end

local function ReadingPace(text) return math.max(0.5, ReadingTime(text) - GLANCE) end

local function BirdySays(self)
    local bub = Bubble()
    if not (self.db.profile.birdy and bub:IsVisible()) then return end
    local text = bub.text:GetText()
    if not API.IsSafeString(text) or text == "" then return end
    self:Test(false)
    local r, g, b = bub.text:GetTextColor()
    local font = bub.text:GetFont()
    Say(self.birdy, not text:find("^|cffffd100") and "Birdy" or nil, text, {
        color = (r < 0.99 or g < 0.99 or b < 0.99) and { r, g, b } or nil,
        font = font ~= self.birdyFont and font or nil,
        stay = ReadingTime(text), seconds = ReadingPace(text),
    })
end

M.SayBirdy = function(self, text)
    Say(self.birdy, "Birdy", text, { stay = ReadingTime(text), seconds = ReadingPace(text) })
end

M.ApplyBirdy = function(self)
    local bub = Bubble()
    if not self.birdy then return end
    local on = self.db.profile.birdy
    bub.IsMouseOver = on and function() return self.birdy:IsShown() and self.birdy.box:IsMouseOver() end or nil
    bub:EnableMouse(not on)
    bub:SetAlpha(on and 0 or 1)
    self.birdy.box:EnableMouse(on)
    if on then BirdySays(self) else Leave(self.birdy) end
end

local NEST_X, NEST_Y = -249, 146
local MAP_X, MAP_Y = -329, -334
local function Nest()
    local perch = _G.BirdyPerch
    if not (perch and _G.BirdyDB) then return end
    local like = C.Like()
    local moved = M.db.profile.birdyMoved
    if _G.BirdyDB.pos and not (like and not (moved and moved[like])) then return end
    local s = C.Root():GetScale()
    M.nesting = true
    perch:ClearAllPoints()
    if like then perch:SetPoint("CENTER", UIParent, "TOPRIGHT", MAP_X * s, MAP_Y * s)
    else perch:SetPoint("TOPRIGHT", UIParent, "BOTTOMRIGHT", NEST_X * s, NEST_Y * s) end
    M.nesting = nil
end

local function KeepNest()
    if not _G.BirdyPerch then return end
    Nest()
    _G.BirdyPerch:HookScript("OnDragStop", function()
        local like, p = C.Like(), M.db.profile
        if not (like and _G.BirdyDB and _G.BirdyDB.pos) then return end
        p.birdyMoved = p.birdyMoved or {}
        p.birdyMoved[like] = true
    end)
    hooksecurefunc(_G.BirdyPerch, "SetPoint", function()
        if not M.nesting then Nest() end
    end)
    C.OnRescale(Nest)
end

local function BuildBirdy(self)
    local bub = Bubble()
    self.birdy = Build("GonkastUIBirdy", "BirdyDialogueGroup", "TOP", "birdy")
    self.birdy.close = function() if self.db.profile.birdy then bub:Hide() end end
    self.birdyFont = bub.text:GetFont()
    self.birdy.box:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    self.birdy.box:SetScript("OnClick", function(_, button)
        if self.testing then return end
        if bub:IsShown() then bub:Click(button) else Leave(self.birdy) end
    end)
    hooksecurefunc(bub, "Show", function() BirdySays(self) end)
    hooksecurefunc(bub, "SetAlpha", function(_, a)
        if self.db.profile.birdy and a > 0 then bub:SetAlpha(0) end
    end)
    bub:HookScript("OnHide", function() if not self.testing then Leave(self.birdy) end end)
    self:ApplyBirdy()
end

local function LetRight(self)
    local box = self.joined and not self.rightClear and self.npc.box
    if not (box and box.SetPassThroughButtons) or InCombatLockdown() then return end
    self.rightClear = true
    pcall(box.SetPassThroughButtons, box, "RightButton")
end

EVENTS.PLAYER_REGEN_ENABLED = LetRight

local function Join(self)
    if self.joined then return end
    self.joined = true
    LetRight(self)
    self.npc.box:SetScript("OnClick", function()
        if not self.told or self.testing then return end
        if self.told == "guest" then return self.PauseGuest() end
        if Narrator().TogglePause then Narrator().TogglePause() else Narrator().Stop() end
    end)
    self.npc:HookScript("OnUpdate", function(_, dt) self:Glide(dt); self:Dodge(dt) end)
    self.npc:HookScript("OnHide", function()
        self.spot = nil
        self:Seat(true)
    end)
    local window = _G.DUIQuestFrame
    if window and window.HookScript then
        window:HookScript("OnHide", function()
            if not (self.told and self.spot) or self.spot.side then return end
            self.spot = { side = true }
            self:Seat()
        end)
    end
end

M.JoinGuest = Join

M.JoinNarrator = function(self)
    if not M.HasNarrator() then return end
    Join(self)
    if Narrator().AttachControls then
        self.controls = Narrator().AttachControls(self.npc.box, { color = C.Color("title"), active = function() return self.told == "narrator" and not self.testing end })
    end
    Narrator().SetSubtitleProvider({
        Show = function(line, elapsed, spot) return Tell(self, line, elapsed, spot) end,
        Width = function() return WIDTH * self.db.profile.scale / C.Root():GetWidth() end,
        Low = function()
            local fader = ns:GetModule("Fader", true)
            return fader and fader:IsEnabled() and not InCombatLockdown() and FLOOR or nil
        end,
        Hide = function(soft) Told(self, soft, "narrator") end,
        Move = function()
            if not (self:IsEnabled() and self.db.profile.narrator) then return false end
            self:Test()
            return true
        end,
    })
end

local function Seat(self, x, y, side)
    local k, f = self.db.profile.scale, self.npc
    if (self.seat and self.seat.side or false) ~= side then
        local at, hold = side and "TOPLEFT" or "TOP", side or "TOP"
        f.box:ClearAllPoints()
        f.box:SetPoint(hold, f, hold, 0, 0)
        f.text:ClearAllPoints()
        f.text:SetPoint(at, f.box, at, 0, 0)
        f.text:SetJustifyH(side and "LEFT" or "CENTER")
    end
    self.seat = { x = x, y = y, side = side }
    f:ClearAllPoints()
    f:SetPoint("TOP", f:GetParent(), "TOPLEFT", x / k, -y / k)
end

local function Bounds(f)
    if f.IsAnchoringRestricted and f:IsAnchoringRestricted() then return end
    local l, b, w, h = f:GetRect()
    if not (API.IsSafeNumber(l) and API.IsSafeNumber(b) and API.IsSafeNumber(w) and API.IsSafeNumber(h)) then return end
    return l, b, l + w, b + h
end

local function Below(f, root)
    if not f then return end
    local ok, _, bottom, right = pcall(Bounds, f)
    if not ok or not (API.IsSafeNumber(right) and API.IsSafeNumber(bottom)) then return end
    local k = f:GetEffectiveScale() / root:GetEffectiveScale()
    if right * k < root:GetWidth() * 0.7 then return end
    return root:GetHeight() - bottom * k
end

local function Under(self, root)
    local y = EDGE
    local auras = ns:GetModule("Auras", true)
    local above = { _G.GonkastUIAurasHot }
    for _, c in ipairs(auras and auras.containers or {}) do above[#above + 1] = c end
    for _, f in ipairs(above) do
        local low = Below(f, root)
        if low and low < LOWEST then y = math.max(y, low + UNDER) end
    end
    return y
end

local function Block(list, f, root)
    if not (f and f.IsVisible and f.GetRect) or f:IsForbidden() or not f:IsVisible() then return end
    local ok, l, b, r, t = pcall(Bounds, f)
    if not ok or not l then return end
    local k, left = f:GetEffectiveScale() / root:GetEffectiveScale(), MID - root:GetWidth() / 2
    list[#list + 1] = { left + l * k, 1080 - t * k, left + r * k, 1080 - b * k }
end

local function Obstacles(root, hud)
    local list = {}
    for _, n in ipairs(PANELS) do Block(list, _G[n], root) end
    for _, f in ipairs(ns.WindowKit and ns.WindowKit.windows or {}) do Block(list, f, root) end
    list.open = #list > 0
    Block(list, _G.GonkastUITargetFrame, root)
    if not hud then return list end
    for _, n in ipairs(PIECES) do Block(list, _G[n], root) end
    for _, set in ipairs(ROWS) do
        for i = 1, set[2] do Block(list, _G[set[1] .. i], root) end
    end
    return list
end

local function Body(self, root, list)
    local cam, h = ns:GetModule("Camera", true), root:GetHeight()
    local shoulder, zoom = 0, nil
    if cam and cam.Pose then shoulder, zoom = cam:Pose() end
    if not zoom or zoom < 1 then return 0, 0 end
    local middle, half = -LENS * shoulder / zoom, LENS * (IsMounted() and RIDER or BODY) / zoom
    if self.spot.window then middle = (self.spot.x - 0.5) * root:GetWidth() / h end
    local top = 1080 - h
    list[#list + 1] = { MID + (middle - half) * h, top + h * 0.33, MID + (middle + half) * h, top + h * 0.8 }
    return middle - half, middle + half
end

local function Places(self, root, list)
    local half, h, w = WIDTH * self.db.profile.scale / 2, root:GetHeight(), root:GetWidth()
    local top, edge = 1080 - h, w / 2 - EDGE - half
    local from, to = Body(self, root, list)
    local places = {}
    local function Add(x, y, hold) places[#places + 1] = { x = math.max(MID - edge, math.min(MID + edge, x)), y = y, side = hold } end
    local function Right(at) Add(MID + math.max(BESIDE, to + ROOM) * h + half, top + h * at, "TOPLEFT") end
    local function Left(at) Add(MID + math.min(-BESIDE, from - ROOM) * h - half, top + h * at, "TOPRIGHT") end
    local function Corner() Add(MID + edge, top + Under(self, root), "TOPRIGHT") end
    if self.spot.window then Corner() end
    local first, second = Right, Left
    if from + to > 0.01 then first, second = Left, Right end
    for _, side in ipairs({ first, second }) do
        for _, at in ipairs(HEADS) do side(at) end
    end
    if list.open then Add(MID, top + h * 0.05, false) end
    Corner()
    Add(MID + edge, top + UNDER_TARGET, "TOPRIGHT")
    Add(MID, top + h * 0.05, false)
    return places
end

local function Covered(self, place, list)
    local k = self.db.profile.scale
    local half, sum = WIDTH * k / 2, 0
    local l, t, r, b = place.x - half - AIR, place.y - AIR, place.x + half + AIR, place.y + TALL * k + AIR
    for _, o in ipairs(list) do
        sum = sum + math.max(0, math.min(r, o[3]) - math.max(l, o[1])) * math.max(0, math.min(b, o[4]) - math.max(t, o[2]))
    end
    return sum
end

local function Choose(self, places, list, kind)
    local held = self.pick
    if held and held.kind == kind and places[held.at] and Covered(self, places[held.at], list) == 0 then return places[held.at] end
    local best, least
    for i, p in ipairs(places) do
        local over = Covered(self, p, list)
        if not least or over < least then best, least = i, over end
        if over == 0 then break end
    end
    self.pick = { kind = kind, at = best }
    return places[best]
end

local function Target(self)
    local spot, root = self.spot, C.Root()
    if not spot then
        self.pick, self.busy = nil, nil
        return MID, NPC_Y, false
    end
    local places, list, kind
    if spot.side then
        list = Obstacles(root, true)
        places, kind = Places(self, root, list), (spot.window and "page" or "walk") .. (list.open and " busy" or "")
    else
        local fader = ns:GetModule("Fader", true)
        list = Obstacles(root, not (fader and fader:IsEnabled()) or InCombatLockdown())
        places, kind = {}, "talk"
        for _, dy in ipairs(STEPS) do
            places[#places + 1] = { x = MID + (spot.x - 0.5) * root:GetWidth(), y = 1080 - (1 - spot.y - dy) * root:GetHeight(), side = false }
        end
    end
    self.busy = list.open and 0 or nil
    local p = Choose(self, places, list, kind)
    return p.x, p.y, p.side
end

local function Near(a, x, y, d) return math.abs(a.x - x) < d and math.abs(a.y - y) < d end

M.Seat = function(self, jump)
    local x, y, side = Target(self)
    local g, box = self.go, self.npc.box
    if jump or not self.seat then
        self.go = nil
        box:SetAlpha(1)
        return Seat(self, x, y, side)
    end
    if g and Near(g, x, y, 1) then return end
    if g and g.far and not g.back then
        g.x, g.y, g.side = x, y, side
        return
    end
    local from = self.seat
    if not g and Near(from, x, y, 1) then return end
    local far = not Near(from, x, y, FAR) or from.side ~= side
    self.go = { x0 = from.x, y0 = from.y, x = x, y = y, side = side, t = 0, far = far, v = box:GetAlpha() }
end

M.Dodge = function(self, dt)
    self.look = (self.look or 0) + dt
    if self.look < GLIMPSE then return end
    self.look = 0
    if not (self.spot and self.seat) or self.go or self.testing or self.npc.leaving then return end
    local list = Obstacles(C.Root(), false)
    if list.open then
        self.busy = 0
        if Covered(self, self.seat, list) > 0 then self:Seat() end
    elseif self.busy then
        self.busy = self.busy + 1
        if self.busy > 1 then self:Seat() end
    end
end

M.Glide = function(self, dt)
    local g, box = self.go, self.npc.box
    if not g then return end
    dt = math.min(dt, STEP)
    if not g.far then
        g.t = math.min(1, g.t + dt / MOVE)
        local k = g.t * g.t * (3 - 2 * g.t)
        Seat(self, g.x0 + (g.x - g.x0) * k, g.y0 + (g.y - g.y0) * k, g.side)
        box:SetAlpha(g.v + (1 - g.v) * k)
        if g.t == 1 then self.go = nil end
    elseif not g.back then
        g.v = math.max(0, g.v - dt / AWAY)
        box:SetAlpha(g.v)
        if g.v == 0 then g.back = true end
    else
        g.t = math.min(1, g.t + dt / BACK)
        local rest = (1 - g.t) * (1 - g.t)
        Seat(self, g.x, g.y - DRIFT * rest, g.side)
        box:SetAlpha(1 - rest)
        if g.t == 1 then self.go = nil end
    end
end

M.Fit = function(self)
    local k = self.db.profile.scale
    for f, y in pairs(self.spots) do
        f:SetScale(k)
        f:ClearAllPoints()
        f:SetPoint("TOP", f:GetParent(), "TOPLEFT", MID / k, -y / k)
    end
    self:Seat(true)
end

M.SetSize = function(self, v)
    self.db.profile.scale = v
    self:Fit()
end

M.Refresh = function(self)
    if not self.npc then return end
    self:Fit()
    self:Claim()
    self:ApplyBirdy()
end

M.KeepTest = function(self)
    self.turn = (self.turn or 0) + 1
    local turn = self.turn
    C_Timer.After(SHOW, function()
        if turn ~= self.turn or not self.testing then return end
        for f in pairs(self.spots) do if f.grab then return end end
        self:Test(false)
    end)
end

M.Test = function(self, on)
    if on == nil then on = not self.testing end
    if on == (self.testing or false) then return end
    self.testing = on
    for f in pairs(self.spots) do
        f:GetParent():SetFrameStrata(on and "FULLSCREEN_DIALOG" or "DIALOG")
        f.grab = nil
        f.box:EnableMouse(on or (f == self.birdy and self.db.profile.birdy))
        if not on then Leave(f) end
    end
    if not on then return end
    self:KeepTest()
    Say(self.npc, "Wandering Sage", "Drag this text wherever you want it, traveler. Right-click puts it back in its place.", { seconds = 6 })
    if self.birdy and self.db.profile.birdy then
        Say(self.birdy, "Birdy", "Drag me too! I will talk to you from wherever you leave me.", {})
    end
end

local function PadMarks()
    local f, db = _G.DUIQuestFrame, _G.DialogueUI_DB
    local pad = type(db) == "table" and db.InputDevice and db.InputDevice ~= 1
    local shown = (not pad or ns.Pad.InUse()) and 1 or 0
    local accept = f.AcceptButton
    for _, mark in ipairs({ f.GamePadFocusIndicator or false, accept and accept.HotkeyFrame or false }) do
        if mark then mark:SetAlpha(shown) end
    end
end

local function WatchMarks()
    local f = _G.DUIQuestFrame
    if not (ns.Pad and f and f.GamePadFocusIndicator) then return end
    hooksecurefunc(f.GamePadFocusIndicator, "Show", PadMarks)
    if f.AcquireAcceptButton then hooksecurefunc(f, "AcquireAcceptButton", PadMarks) end
    ns.Pad.WatchDevice({}, PadMarks)
    PadMarks()
end

M.OnEnable = function(self)
    self.npc = Build("GonkastUITalk", "DialogueGroup", "BOTTOM", "talk")
    self.npc.yields = true
    self.spots = { [self.npc] = NPC_Y }
    if M.HasBirdy() then
        C.Rebase("birdy", 0, C.TopDrop())
        BuildBirdy(self)
        KeepNest()
        self.spots[self.birdy] = BIRDY_Y + C.TopDrop()
    end
    self:Fit()
    if self.birdy and self.StartStories then self:StartStories() end
    self:JoinNarrator()
    WatchMarks()
    local ev = CreateFrame("Frame")
    for e in pairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event) EVENTS[event](self) end)
    self:Claim()
end
