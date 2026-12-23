local Addon, ns = ...

local M = ns:NewModule("Dialogue")
M.label = "Dialogue (NPCs and Birdy)"
M.defaults = { profile = { npc = true, birdy = true, scale = 0.75, stories = "often" } }

local C = ns.Canvas
local API = ns.API
local SHADE = "Interface\\AddOns\\" .. Addon .. "\\Media\\FX\\dialogue_shade.tga"
local SLICE, PAD_X, PAD_Y, DIM = 48, 46, 37, 0.47
local MID, WIDTH, HEIGHT, SIZE, SPACING = 960, 640, 96, 19, 3
local NPC_Y, BIRDY_Y = 500, 300
local IN, OUT, LENGTH, PACE = 0.35, 0.6, 30, 45
local CLEAR, STEP = 0.25, 0.05
local LINGER, CUT = 1, 2000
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

local function Tick(f, dt)
    if f.grab then Drag(f) end
    if f.typing and f.leaving then
        f.v = f.v - dt / CLEAR
        if f.v <= 0 then f:Hide() return end
        f.text:SetAlphaGradient(math.floor(f.at * f.v), LENGTH)
        f.shade:SetAlpha(DIM * f.v)
        return
    end
    if f.typing then
        f.at = f.at + math.min(dt, STEP) * f.pace
        if not f.text:SetAlphaGradient(f.at, LENGTH) then f.typing = false end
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
        f:SetAlpha(f.v)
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
    f.v, f.piece = 0, piece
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
    f:SetScript("OnHide", function() f.v, f.left, f.leaving, f.typing, f.grab = 0, nil, nil, false, nil end)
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
    if name then
        local c = C.Color("title")
        text = ("|cff%02x%02x%02x%s:|r %s"):format(c[1] * 255, c[2] * 255, c[3] * 255, name, text)
    end
    fs:SetText(text)
    f.box:SetSize(math.min(WIDTH, Measure(fs, "GetWrappedWidth") or WIDTH), Measure(fs, "GetStringHeight") or fs:GetHeight())
    f.at, f.pace, f.left, f.leaving = 0, o.pace or PACE, o.stay, nil
    f.typing = fs.SetAlphaGradient ~= nil
    f:SetAlpha(1)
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

local EVENTS = {}

EVENTS[REQUEST] = function(self)
    self:Claim()
    if not self.mine then return end
    local display, _, vo, time, line, lines, name, text = C_TalkingHead.GetCurrentLineInfo()
    if not display or display == 0 then return end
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
        { pace = strlenutf8(text) / time + 10, stay = time + (last and LINGER or 0) })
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
        stay = ReadingTime(text),
    })
end

M.SayBirdy = function(self, text)
    Say(self.birdy, "Birdy", text, { stay = ReadingTime(text) })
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
local function Nest()
    local perch = _G.BirdyPerch
    if not (perch and _G.BirdyDB) or _G.BirdyDB.pos then return end
    local s = C.Root():GetScale()
    M.nesting = true
    perch:ClearAllPoints()
    perch:SetPoint("TOPRIGHT", UIParent, "BOTTOMRIGHT", NEST_X * s, NEST_Y * s)
    M.nesting = nil
end

local function KeepNest()
    if not _G.BirdyPerch then return end
    Nest()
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

M.Fit = function(self)
    local k = self.db.profile.scale
    for f, y in pairs(self.spots) do
        f:SetScale(k)
        f:ClearAllPoints()
        f:SetPoint("TOP", f:GetParent(), "TOPLEFT", MID / k, -y / k)
    end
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
    Say(self.npc, "Wandering Sage", "Drag this text wherever you want it, traveler. Right-click puts it back in its place.", {})
    if self.birdy and self.db.profile.birdy then
        Say(self.birdy, "Birdy", "Drag me too! I will talk to you from wherever you leave me.", {})
    end
end

M.OnEnable = function(self)
    self.npc = Build("GonkastUITalk", "DialogueGroup", "BOTTOM", "talk")
    self.spots = { [self.npc] = NPC_Y }
    if M.HasBirdy() then
        C.Rebase("birdy", 0, C.TopDrop())
        BuildBirdy(self)
        KeepNest()
        self.spots[self.birdy] = BIRDY_Y + C.TopDrop()
    end
    self:Fit()
    if self.birdy and self.StartStories then self:StartStories() end
    local ev = CreateFrame("Frame")
    for e in pairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event) EVENTS[event](self) end)
    self:Claim()
end
