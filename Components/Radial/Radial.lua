local addonName, ns = ...

local M = ns:NewModule("Radial")
M.label = "Radial menu"
M.defaults = { profile = { style = "arc", hideUnits = true } }

local C = ns.Canvas
local MASK = "Interface\\AddOns\\" .. addonName .. "\\Media\\Masks\\circle"
local ART = "Interface\\AddOns\\" .. addonName .. "\\Media\\Icons\\MicroMenu\\"
local LIGHT = "Interface\\AddOns\\" .. addonName .. "\\Media\\FX\\soft_light"
local HORSE, HOME = "micro/collections", "micro/housing"
local MEDAL = "skin/06_circular_medallion"
local CX, CY = 960, 540
local SIZE, HOT, REST = 35, 42, 0.9
local PER = 8
local CROWN_R, CROWN_NAME, CROWN_DOTS = 85, 123, 144
local ARC_STEP, ARC_WORD_STEP, ARC_BEND, ARC_NAME, ARC_DOTS = 50, 70, 2, -54, 34
local SHADE, SHADE_W, SHADE_H = 0.45, 200, 150
local ARC_ABOVE, ARC_LOWEST, ARC_HIGHEST = 80, 864, 560
local DOT, DOT_ON, DOT_STEP = 6, 8, 16
local START, MOVED, HOLD, EXACT = 18, 8, 0.14, 0.03
local ABOVE, BELOW = 44, 22
local TAP, NOTE = 0.3, 1.2
local FADE_IN, FADE_OUT, GROW, STAGGER = 0.14, 0.2, 0.16, 0.012
local LIVELY, GLOW, LEAVE, SWELL = 16, 0.7, 1.7, 0.14
local RETURN = 0.25
local PAD_SIZE, PAD_HOT, PAD_R, PAD_X, PAD_Y = 56, 70, 122, 1220, 510
local PAD_DOTS, PAD_HELP, PAD_NAME, PAD_WIDE, PAD_SHADE = -194, 192, 21, 160, 520
local STICK, STICK_KEEP, WAKE = 0.5, 0.35, 0.1

local MICRO = {
    { { "CharacterMicroButton" }, "Character", "micro-character" },
    { { "SpellbookMicroButton", "PlayerSpellsMicroButton" }, "Spellbook", "micro-spellbook" },
    { { "TalentMicroButton" }, "Talents", "micro-talents" },
    { { "ProfessionMicroButton", "ProfessionsMicroButton" }, "Professions", "micro-professions" },
    { { "AchievementMicroButton" }, "Achievements", "micro-achievements", "micro/character" },
    { { "QuestLogMicroButton" }, "Quest log", "micro-questlog" },
    { { "GuildMicroButton" }, "Guild", "micro-guild" },
    { { "LFDMicroButton" }, "Group finder", "micro-groupfinder" },
    { { "CollectionsMicroButton" }, "Collections", "micro-collections" },
    { { "EJMicroButton" }, "Adventure guide", "micro-journal", "micro/journal" },
    { { "HousingMicroButton" }, "Housing", "micro-housing", "micro/housing" },
    { { "MainMenuMicroButton" }, "Game menu", "micro-menu" },
}

local EMOTES = { "WAVE", "BOW", "CHEER", "DANCE", "LAUGH", "SALUTE", "CLAP", "FLEX", "KNEEL", "POINT", "ROAR", "KISS",
    "CRY", "SIT", "SLEEP", "THANK", "YES", "NO", "SHY", "CHICKEN", "RUDE", "BEG", "TALK", "TRAIN" }
local TEXT_EMOTES = { "SPIT", "INSULT", "MOCK", "TAUNT", "RASP", "GLOAT", "SNUB", "SCOFF", "FART", "SLAP", "BONK",
    "BURP", "GOLFCLAP", "PITY", "VIOLIN", "SNIFF", "GLARE", "SMIRK", "SNICKER", "AGREE", "AMAZE", "APOLOGIZE", "BLUSH",
    "BORED", "CONGRATULATE", "GRIN", "HUG", "HUNGRY", "LOST", "PAT", "PEER", "SIGH", "SMILE", "SORRY", "WINK" }

local MARKS = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
local FAVORITES = { "hearth", "mount:0", "ready", "mark:8", "micro:Talents", "micro:Quest log", "micro:Professions", "micro:Group finder" }

local function Title(token)
    return token:sub(1, 1) .. token:sub(2):lower()
end

local function Emote(token)
    return { id = "emote:" .. token, text = Title(token), word = true, use = function() DoEmote(token) end }
end

local function Micro(name)
    for _, m in ipairs(MICRO) do
        if m[2] == name then
            for _, n in ipairs(m[1]) do
                local b = _G[n]
                if b and b.Click then
                    local e = C.Get(m[3])
                    return { id = "micro:" .. name, text = name, glyph = e and e.tex:gsub("^icon/", "micro/") or m[4], noCombat = true, secure = { type = "click", clickbutton = b } }
                end
            end
        end
    end
end

local function Mark(i)
    return { id = "mark:" .. i, text = MARKS[i], mark = i, noCombat = true, secure = { type = "macro", macrotext = "/tm " .. i } }
end

local function Hearth()
    local count = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
    if count and count(6948) == 0 then return end
    return { id = "hearth", text = "Hearthstone", glyph = HOME, noCombat = true, secure = { type = "item", item = "item:6948" } }
end

local function Ready()
    if not DoReadyCheck then return end
    return { id = "ready", text = "Ready check", texture = ART .. "ready", use = function() DoReadyCheck() end }
end

local function Roles()
    if not InitiateRolePoll then return end
    return { id = "roles", text = "Role check", glyph = "micro/character", use = function() InitiateRolePoll() end }
end

local function Pull()
    local start = C_PartyInfo and C_PartyInfo.DoCountdown
    if not start then return end
    return { id = "pull", text = "Pull timer (10 s)", glyph = "micro/professions", use = function() start(10) end }
end

local function Mount(id)
    local J = C_MountJournal
    if not (J and J.SummonByID) then return end
    if id == 0 then
        return { id = "mount:0", text = "Random favorite mount", glyph = HORSE, noCombat = true, use = function() J.SummonByID(0) end }
    end
    local name, _, icon, _, usable, _, fav, _, _, hide, collected = J.GetMountInfoByID(id)
    if not (name and collected and usable) or hide then return end
    return { id = "mount:" .. id, text = name, icon = icon, fav = fav, noCombat = true, use = function() J.SummonByID(id) end }
end

local SINGLE = { hearth = Hearth, ready = Ready, roles = Roles, pull = Pull }
local KINDS = {
    emote = Emote, micro = Micro,
    mark = function(v) return MARKS[tonumber(v) or 0] and Mark(tonumber(v)) end,
    mount = function(v) return Mount(tonumber(v)) end,
}

local function Resolve(id)
    if SINGLE[id] then return SINGLE[id]() end
    local kind, value = tostring(id):match("^(%a+):(.+)$")
    return kind and KINDS[kind] and KINDS[kind](value)
end

local function ByName(a, b) return a.text < b.text end

local function Travel()
    local out = {}
    if IsMounted and IsMounted() and Dismount then
        out[1] = { text = BINDING_NAME_DISMOUNT or "Dismount", glyph = HORSE, use = function() Dismount() end }
    end
    out[#out + 1] = Hearth()
    out[#out + 1] = Mount(0)
    local J = C_MountJournal
    local fav, other = {}, {}
    for _, id in ipairs(J and J.GetMountIDs and J.GetMountIDs() or {}) do
        local m = Mount(id)
        if m then
            local list = m.fav and fav or other
            list[#list + 1] = m
        end
    end
    table.sort(fav, ByName)
    table.sort(other, ByName)
    for _, m in ipairs(fav) do out[#out + 1] = m end
    for _, m in ipairs(other) do out[#out + 1] = m end
    return out
end

local function Group()
    local out = {}
    out[#out + 1] = Ready()
    for _, i in ipairs({ 8, 7, 6, 5, 4, 1 }) do out[#out + 1] = Mark(i) end
    out[#out + 1] = Micro("Group finder")
    out[#out + 1] = Mark(2)
    out[#out + 1] = Mark(3)
    out[#out + 1] = { id = "mark:none", text = "Clear mark", label = "X", noCombat = true, secure = { type = "macro", macrotext = "/tm 0" } }
    out[#out + 1] = Roles()
    out[#out + 1] = Pull()
    return out
end
SINGLE["mark:none"] = function()
    for _, item in ipairs(Group()) do
        if item.id == "mark:none" then return item end
    end
end

local function Social()
    local out = {}
    for _, list in ipairs({ EMOTES, TEXT_EMOTES }) do
        for _, token in ipairs(list) do out[#out + 1] = Emote(token) end
    end
    return out
end

local function Menu()
    local out = {}
    for _, m in ipairs(MICRO) do out[#out + 1] = Micro(m[2]) end
    return out
end

M.Favorites = function(self)
    return self.db.profile.favorites or FAVORITES
end

local function Favorites(self)
    local out = {}
    for _, id in ipairs(self:Favorites()) do out[#out + 1] = Resolve(id) end
    return out
end

local THEMES = {
    { "Favorites", Favorites }, { "Travel", Travel }, { "Group", Group }, { "Social", Social }, { "Menu", Menu },
}

local function Ease(t)
    t = 1 - t
    return 1 - t * t * t
end

local function Smooth(t) return t * t * (3 - 2 * t) end

local function Put(obj, parent, x, y)
    obj:ClearAllPoints()
    obj:SetPoint("CENTER", parent, "TOPLEFT", x, -y)
end

local function Blocked(item)
    return item.off or item.noCombat and InCombatLockdown() and true or false
end

local function Safe(v) return ns.API.IsSafeNumber(v) end

local function NewText(f, size, role)
    local fs = f:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, size)
    C.Paint(fs, role)
    return fs
end

local function NewOption(f)
    local o = CreateFrame("Frame", nil, f)
    o:SetFrameLevel(f:GetFrameLevel() + 4)
    o:SetSize(SIZE, SIZE)
    local back = o:CreateTexture(nil, "ARTWORK")
    back:SetAllPoints(o)
    C.ApplyTexture(back, MEDAL)
    o.back = back
    o.shadow = C.Shadow(o, back, MEDAL)
    local glow = o:CreateTexture(nil, "OVERLAY", nil, 0)
    glow:SetAllPoints(o)
    C.ApplyTexture(glow, MEDAL)
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0)
    o.glow = glow
    local icon = o:CreateTexture(nil, "OVERLAY", nil, 1)
    icon:SetPoint("CENTER", o, "CENTER", 0, 0)
    local mask = o:CreateMaskTexture()
    mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    o.icon, o.mask, o.masked = icon, mask, false
    o.text = NewText(o, C.TEXT.head, "text")
    o.text:SetPoint("CENTER", o, "CENTER", 0, 0)
    o:Hide()
    return o
end

local function Size(o)
    local rest, hot = o.big and PAD_SIZE or SIZE, o.big and PAD_HOT or HOT
    local size = rest + (hot - rest) * o.warm
    o:SetSize(size, size)
    o.icon:SetSize(size * o.part, size * o.part)
    o.glow:SetAlpha(o.item.word and 0 or GLOW * o.warm)
end

local function Lively(o, el)
    local k = math.min(1, el * LIVELY)
    o.now = math.abs(o.rest - o.now) < 0.01 and o.rest or o.now + (o.rest - o.now) * k
    if o.warm == o.want then return end
    o.warm = math.abs(o.want - o.warm) < 0.01 and o.want or o.warm + (o.want - o.warm) * k
    Size(o)
end

local function Paint(o, hot)
    local item = o.item
    if not item then return end
    local off = Blocked(item)
    o.want = hot and not off and 1 or 0
    local gold = C.Color("title")
    o.glow:SetVertexColor(gold[1], gold[2], gold[3])
    o.rest = off and 0.45 or hot and 1 or REST
    o.icon:SetDesaturated(off)
    if o.big and item.glyph then
        local tint = hot and not off and gold or o.tint
        if tint then o.icon:SetVertexColor(tint[1], tint[2], tint[3]) else o.icon:SetVertexColor(1, 1, 1) end
    end
    Size(o)
    C.StyleText(o.text, item.word and (hot and C.TEXT.title or C.TEXT.body) or C.TEXT.head)
    C.Paint(o.text, hot and not off and "title" or "text")
end

local function Fill(o, item)
    o.item = item
    o.warm, o.now = 0, REST
    o:SetScale(1)
    local icon, shown = o.icon, false
    o.part = 0.54
    icon:SetTexCoord(0, 1, 0, 1)
    local menu = item.glyph and ns:GetModule("MicroMenu", true)
    local tint = menu and menu.Tint and menu.Tint()
    o.tint = tint
    if tint then icon:SetVertexColor(tint[1], tint[2], tint[3]) else icon:SetVertexColor(1, 1, 1) end
    if item.glyph then
        shown = C.ApplyTexture(icon, item.glyph) and true or false
    elseif item.mark then
        icon:SetTexture(ART .. "marks")
        local col, row = (item.mark - 1) % 4, math.floor((item.mark - 1) / 4)
        icon:SetTexCoord(col / 4, (col + 1) / 4, row / 4, (row + 1) / 4)
        shown = true
    elseif item.icon or item.texture then
        icon:SetTexture(item.icon or item.texture)
        o.part = item.icon and 0.64 or 0.54
        shown = true
    end
    local round = item.icon and true or false
    if round ~= o.masked then
        if round then icon:AddMaskTexture(o.mask) else icon:RemoveMaskTexture(o.mask) end
        o.masked = round
    end
    icon:SetShown(shown)
    o.back:SetShown(not item.word)
    if o.shadow then o.shadow:SetShown(not item.word) end
    o.text:SetText(item.word and (item.short or item.text) or not shown and (item.label or item.text:sub(1, 2)) or "")
    Paint(o, false)
    o:Show()
end

M.Kit = {
    NewOption = NewOption, Fill = Fill, Paint = Paint, Lively = Lively, Put = Put, NewText = NewText, Ease = Ease, Smooth = Smooth,
    LIGHT = LIGHT, MASK = MASK, SHADE = SHADE, X = PAD_X, Y = PAD_Y, R = PAD_R, NAME = PAD_NAME, WIDE = PAD_WIDE, DARK = PAD_SHADE,
    DOTS = PAD_DOTS, HELP = PAD_HELP, DOT = DOT, DOT_ON = DOT_ON, DOT_STEP = DOT_STEP,
    FADE_IN = FADE_IN, FADE_OUT = FADE_OUT, GROW = GROW, STAGGER = STAGGER, LEAVE = LEAVE, SWELL = SWELL,
}

M.IsArc = function(self) return self.db.profile.style ~= "crown" end

M.Build = function(self)
    if self.frame then return end
    local root = C.Root()
    local keep = CreateFrame("Frame", "GonkastUIRadial", root)
    keep:SetFrameStrata("DIALOG")
    keep:SetAllPoints(root)
    keep:EnableMouse(true)
    keep:EnableMouseWheel(true)
    keep:Hide()
    ns.EscClose(keep)
    keep:SetScript("OnMouseUp", function(_, button) self:Click(button) end)
    keep:SetScript("OnMouseWheel", function(_, d) self:Turn(d > 0 and -1 or 1) end)
    keep:SetScript("OnHide", function() self:Close() end)
    if keep.EnableGamePadStick then
        keep:SetScript("OnGamePadStick", function(_, stick, x, y, len)
            if stick ~= "Camera" and ns.Pad and ns.Pad.Native() then return true end
            self:Stick(x, y, len)
            return false
        end)
        keep:EnableGamePadStick(false)
    end
    local f = CreateFrame("Frame", "GonkastUIRadialView", root)
    f:SetFrameStrata("DIALOG")
    f:SetSize(1920, 1080)
    f:EnableMouse(false)
    f:Hide()
    f:SetScript("OnHide", function() self:Closed() end)
    f:SetScript("OnUpdate", function(_, el) self:Tick(el) end)
    local back = CreateFrame("Frame")
    back:Hide()
    back:SetScript("OnUpdate", function(_, el)
        back.t = back.t + el
        local k = math.min(1, back.t / RETURN)
        self:HideUnits(back.from * (1 - Smooth(k)))
        if k >= 1 then back:Hide() end
    end)
    self.frame, self.keep, self.back = f, keep, back
    self.tweens, self.opts, self.dots = {}, {}, {}
    for k = 1, PER do self.opts[k] = NewOption(f) end
    local shade = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    shade:SetTexture(LIGHT)
    shade:SetVertexColor(0, 0, 0, SHADE)
    self.shade = shade
    self.name = NewText(f, C.TEXT.title, "title")
    self.name:SetJustifyH("CENTER")
    self.theme = NewText(f, C.TEXT.small, "text")
    self.help = NewText(f, C.TEXT.head, "text")
    self.prev, self.next = NewText(f, C.TEXT.head, "text"), NewText(f, C.TEXT.head, "text")
    for i in ipairs(THEMES) do
        local edge = f:CreateTexture(nil, "ARTWORK", nil, 0)
        edge:SetTexture(MASK)
        edge:SetVertexColor(0, 0, 0, 0.6)
        local dot = f:CreateTexture(nil, "ARTWORK", nil, 1)
        dot:SetTexture(MASK)
        dot.edge = edge
        self.dots[i] = dot
    end
end

local BARS = { "GonkastUIActionBar", "GonkastUIActionBar2", "GonkastUIActionBar3", "GonkastUIPetBar", "GonkastUIStanceBar", "GonkastUITotemBar" }

local function ArcY(f)
    local y, scale, top = ARC_LOWEST, f:GetEffectiveScale(), f:GetTop()
    if not (Safe(scale) and Safe(top)) then return y end
    for _, n in ipairs(BARS) do
        local bar = _G[n]
        local t = bar and bar:IsShown() and bar:GetTop()
        if Safe(t) then
            local at = top - t * bar:GetEffectiveScale() / scale - ARC_ABOVE
            if at > ARC_HIGHEST then y = math.min(y, at) end
        end
    end
    return y
end

M.Spot = function(self, i, n)
    if self.arc then
        local u = i - (n + 1) / 2
        return self.cx + u * self.step, self.y - ARC_BEND * u * u
    end
    local a = math.rad(-90 + (i - 1) * 360 / n)
    local r = self.pad and PAD_R or CROWN_R
    return self.cx + math.cos(a) * r, self.y + math.sin(a) * r
end

M.Cursor = function(self)
    local f = self.frame
    local x, y = GetCursorPosition()
    local s, l, t = f:GetEffectiveScale(), f:GetLeft(), f:GetTop()
    if not (Safe(x) and Safe(y) and Safe(s) and Safe(l) and Safe(t)) then return CX, CY end
    return x / s - l, t - y / s
end

M.Anchor = function(self)
    self.fromX, self.fromY = self:Cursor()
    self.still = true
end

M.Moved = function(self)
    local x, y = self:Cursor()
    return (x - self.fromX) ^ 2 + (y - self.fromY) ^ 2 >= MOVED * MOVED
end

M.Nearest = function(self, k, round, hold)
    local n, old = self.count, self.pick
    if old then
        local off = k - old
        if round then off = (off + n / 2) % n - n / 2 end
        if math.abs(off) <= 0.5 + (hold or HOLD) then return old end
    end
    local i = math.floor(k + 0.5)
    if round then return (i - 1) % n + 1 end
    return math.max(1, math.min(n, i))
end

M.Aim = function(self, dx, dy, reach)
    local n = self.count
    if n == 0 then return end
    if self.arc then
        local k = (n + 1) / 2 + dx / self.step
        if k < 0.5 or k > n + 0.5 then return end
        local i = self:Nearest(k, false, EXACT)
        local _, y = self:Spot(i, n)
        dy = dy + self.y - y
        return dy >= -ABOVE and dy <= BELOW and i or nil
    end
    if dx * dx + dy * dy < reach * reach then return end
    return self:Nearest((math.deg(math.atan2(dy, dx)) + 90) / (360 / n) + 1, true, not self.stickX and EXACT or nil)
end

M.PickAt = function(self)
    if self.stickX and self:Moved() then self.stickX, self.still = nil, false end
    if self.stickX then
        if not self.arc then return self:Aim(self.stickX * 100, self.stickY * 100, 1) end
        local n = self.count
        local side = math.acos(math.max(-1, math.min(1, self.stickX))) / math.pi
        return n > 0 and self:Nearest(1 + (n - 1) * (1 - side)) or nil
    end
    if self.pad then return end
    if self.still and not self:Moved() then return end
    self.still = false
    local x, y = self:Cursor()
    for i, dot in ipairs(self.dots) do
        if math.abs(x - dot.x) <= DOT_STEP / 2 and math.abs(y - dot.y) <= 9 then return nil, i end
    end
    return self:Aim(x - self.cx, y - self.y, START)
end

M.Stick = function(self, x, y, len)
    if len >= STICK then
        if not self.stickX then self:Anchor() end
        self.stickX, self.stickY, self.stickOff = x / len, -y / len, nil
    elseif self.stickX and not self.stickOff and not self.pad then
        self.stickOff = STICK_KEEP
    end
end

M.ShowName = function(self)
    local item = self.pick and self.opts[self.pick].item
    if self.note then
        self.name:SetText(self.note.text)
        C.Paint(self.name, "text")
    elseif item then
        self.name:SetText(Blocked(item) and item.text .. " (not in combat)" or item.text)
        C.Paint(self.name, Blocked(item) and "sub" or "title")
    elseif self.over then
        self.name:SetText(THEMES[self.over][1])
        C.Paint(self.name, "text")
    else
        self.name:SetText("")
    end
end

M.Select = function(self, i)
    if self.pick == i then return end
    local old = self.pick and self.opts[self.pick]
    self.pick = i
    if old then Paint(old, false) end
    if i then Paint(self.opts[i], true) end
    self:ShowName()
    if self.pad then self:ShowHelp() end
end

M.PaintDots = function(self)
    for i, dot in ipairs(self.dots) do
        local on = i == self.at or i == self.over
        local size = on and DOT_ON or DOT
        dot:SetSize(size, size)
        dot.edge:SetSize(size + 3, size + 3)
        local c = C.Color(i == self.at and "title" or "text")
        dot:SetVertexColor(c[1], c[2], c[3], on and 1 or 0.75)
    end
end

M.Hover = function(self, theme)
    if self.over == theme then return end
    self.over = theme
    self:PaintDots()
    self:ShowName()
end

M.Tween = function(self, o, x0, y0, x1, y1, delay)
    self.tweens[o] = { x0 = x0, y0 = y0, x1 = x1, y1 = y1, t = -delay }
    Put(o, self.frame, x0, y0)
    o:SetAlpha(0)
end

M.HideUnits = function(self, a)
    if not (self.arc and self.db.profile.hideUnits) then a = 0 end
    if a == (self.unitsHidden or 0) then return end
    self.unitsHidden = a
    local fader = ns:GetModule("Fader", true)
    if fader and fader.SetRadial then fader:SetRadial(a) end
end

M.Tick = function(self, el)
    for o, w in pairs(self.tweens) do
        w.t = w.t + el
        local k = math.max(0, math.min(1, w.t / GROW))
        local e = Ease(k)
        Put(o, self.frame, w.x0 + (w.x1 - w.x0) * e, w.y0 + (w.y1 - w.y0) * e)
        w.e = e
        if k >= 1 then self.tweens[o] = nil end
    end
    if self.note then
        self.note.t = self.note.t - el
        if self.note.t <= 0 then
            self.note = nil
            self:ShowName()
        end
    end
    if self.wake then
        self.wake = self.wake - el
        self:Anchor()
        if self.wake <= 0 then self.wake = nil end
    end
    if self.stickOff then
        self.stickOff = self.stickOff - el
        if self.stickOff <= 0 then
            self.stickX, self.stickOff = nil, nil
            self:Anchor()
        end
    end
    if not self.closing then
        local pick, theme = self:PickAt()
        self:Select(pick)
        self:Hover(theme)
    end
    local gone = self.closing and self.chosen and self.fade and math.min(1, self.fade.t / self.fade.dur) or 0
    for i = 1, self.count do
        local o = self.opts[i]
        local w = self.tweens[o]
        Lively(o, el)
        local a = o.now * (w and (w.e or 0) or 1)
        if gone > 0 and i ~= self.chosen then a = a * (1 - Smooth(math.min(1, gone * LEAVE))) end
        o:SetAlpha(a)
        if gone > 0 and i == self.chosen and not w then
            local s = 1 + SWELL * Smooth(gone)
            local x, y = self:Spot(i, self.count)
            o:SetScale(s)
            Put(o, self.frame, x / s, y / s)
        end
    end
    local fade = self.fade
    if fade then
        fade.t = fade.t + el
        local k = math.min(1, fade.t / fade.dur)
        local a = fade.from + (fade.to - fade.from) * (fade.to == 0 and Smooth(k) or Ease(k))
        self.frame:SetAlpha(a)
        if fade.to > 0 then self:HideUnits(math.max(a, self.unitsHidden or 0)) end
        if k >= 1 then
            self.fade = nil
            if fade.to == 0 then self.frame:Hide() end
        end
    end
end

M.Layout = function(self)
    self.pick, self.over = nil, nil
    for _, o in ipairs(self.opts) do
        self.tweens[o] = nil
        o.item = nil
        o:Hide()
    end
    local items, list = self.items, {}
    if #items <= PER then
        self.pages = 1
        for i, item in ipairs(items) do list[i] = item end
    else
        local per = PER - 1
        self.pages = math.ceil(#items / per)
        for i = 1, math.min(per, #items - (self.page - 1) * per) do list[i] = items[(self.page - 1) * per + i] end
        list[#list + 1] = { text = ("More (%d/%d)"):format(self.page, self.pages), label = "...", more = true, word = items[1].word, short = "More" }
    end
    self.count = #list
    self.step = ARC_STEP
    for _, item in ipairs(list) do
        if item.word then self.step = ARC_WORD_STEP end
    end
    for i, item in ipairs(list) do
        local o = self.opts[i]
        o.big = self.pad
        Fill(o, item)
        local x, y = self:Spot(i, #list)
        local x0, y0 = x, y + 10
        if not self.arc then x0, y0 = self.cx + (x - self.cx) * 0.6, self.y + (y - self.y) * 0.6 end
        self:Tween(o, x0, y0, x, y, (i - 1) * STAGGER)
    end
    C.StyleText(self.name, self.pad and PAD_NAME or C.TEXT.title)
    self.name:SetWidth(self.pad and PAD_WIDE or 0)
    Put(self.name, self.frame, self.cx, self.y + (self.pad and 0 or self.arc and ARC_NAME or CROWN_NAME))
    self.shade:SetShown(self.arc or self.pad)
    self.shade:SetSize(self.pad and PAD_SHADE or #list * self.step + SHADE_W, self.pad and PAD_SHADE or SHADE_H)
    Put(self.shade, self.frame, self.cx, self.y + 4)
    self:ShowName()
    self.theme:SetText(THEMES[self.at][1])
    local w = self.theme:GetStringWidth()
    if not Safe(w) then w = 50 end
    local dy = self.y + (self.pad and PAD_DOTS or self.arc and ARC_DOTS or CROWN_DOTS)
    local left = self.cx - (#THEMES * DOT_STEP + 6 + w) / 2
    for i, dot in ipairs(self.dots) do
        dot.x, dot.y = left + (i - 0.5) * DOT_STEP, dy
        Put(dot, self.frame, dot.x, dy)
        Put(dot.edge, self.frame, dot.x, dy)
    end
    self:PaintDots()
    self.theme:ClearAllPoints()
    self.theme:SetPoint("LEFT", self.frame, "TOPLEFT", left + #THEMES * DOT_STEP + 6, -dy)
    for _, fs in ipairs({ self.help, self.prev, self.next }) do fs:SetShown(self.pad) end
    if not self.pad then return end
    local Icon = ns.Pad.Icon
    self.prev:SetText(Icon("PADLSHOULDER", nil, 24) or "LB")
    self.next:SetText(Icon("PADRSHOULDER", nil, 24) or "RB")
    Put(self.prev, self.frame, left - 20, dy)
    Put(self.next, self.frame, left + #THEMES * DOT_STEP + 6 + w + 22, dy)
    self:ShowHelp()
    Put(self.help, self.frame, self.cx, self.y + PAD_HELP)
end

M.ShowHelp = function(self)
    local out, item = {}, self.pick and self.opts[self.pick].item
    local function Add(key, text) out[#out + 1] = (ns.Pad.Icon(key, nil, 22) or key) .. " " .. text end
    if item then
        Add("PAD1", item.more and "Next page" or "Use")
        if item.id then Add("PAD3", self.at == 1 and "Remove" or "Add to favorites") end
    end
    Add("PAD2", "Close")
    self.help:SetText(table.concat(out, "     "))
end

M.Go = function(self, i)
    self.at = (i - 1) % #THEMES + 1
    self.items = THEMES[self.at][2](self)
    self.page = 1
    self.note, self.stickX, self.stickOff = nil, nil, nil
    self:Layout()
end

M.Turn = function(self, d)
    if self.closing then return end
    self:Go(self.at + d)
end

M.More = function(self)
    self.page = self.page % self.pages + 1
    self.note, self.stickX, self.stickOff = nil, nil, nil
    self:Layout()
end

M.Pin = function(self, item)
    if not item.id then return end
    local list, had = {}, false
    for _, id in ipairs(self:Favorites()) do
        if id == item.id then had = true else list[#list + 1] = id end
    end
    if not had then list[#list + 1] = item.id end
    self.db.profile.favorites = list
    if self.at == 1 then self:Go(1) end
    self.note = { text = had and "Removed from Favorites" or "Added to Favorites", t = NOTE }
    self:ShowName()
end

M.Picked = function(self)
    if not (self.frame and self.frame:IsShown()) or self.closing then return end
    local i, theme = self:PickAt()
    return i and self.opts[i].item, theme
end

M.Use = function(self, item)
    if not item or self.closing or Blocked(item) or item.secure then return end
    if item.more then self:More() return end
    self:Close(true)
    item.use()
end

M.Click = function(self, button)
    self.still = false
    local item, theme = self:Picked()
    if self.closing then return end
    if theme then
        self:Go(theme)
    elseif not item then
        self:Close()
    elseif button == "RightButton" then
        self:Pin(item)
    elseif button == "LeftButton" then
        self:Use(item)
    end
end

M.Arm = function(self, btn, item)
    if not (item and item.secure) or InCombatLockdown() then return end
    for k, v in pairs(item.secure) do btn:SetAttribute(k, v) end
    btn.armed = item
end

M.Fired = function(self, btn)
    local item = btn.armed
    if not item then return false end
    btn.armed = nil
    if not InCombatLockdown() then
        for k in pairs(item.secure) do btn:SetAttribute(k, nil) end
    end
    self:Close(true)
    return true
end

M.ShowCatcher = function(self, on)
    local b = self.catcher
    if not b or InCombatLockdown() then return end
    b:SetShown(on and self.frame and self.frame:IsShown() and not self.closing or false)
end

M.Open = function(self, pad)
    self:Build()
    local f = self.frame
    self.closing, self.pick, self.stickX, self.stickOff, self.chosen = false, nil, nil, nil, nil
    self.pad = pad and true or false
    self.arc = not self.pad and self:IsArc()
    self.cx = self.pad and PAD_X or CX
    local side = self.arc and "BOTTOM" or "CENTER"
    f:ClearAllPoints()
    f:SetPoint(side, C.Root(), side, 0, 0)
    self.y = self.pad and PAD_Y or self.arc and ArcY(f) or CY
    self.fade = { from = f:IsShown() and f:GetAlpha() or 0, to = 1, t = 0, dur = FADE_IN }
    f:SetAlpha(self.fade.from)
    if IsMouselooking and IsMouselooking() then pcall(MouselookStop) end
    self.back:Hide()
    f:Show()
    self.keep:Show()
    self:Go(1)
    self:Anchor()
    self.wake = WAKE
    if self.keep.EnableGamePadStick then self.keep:EnableGamePadStick(ns.Pad and ns.Pad.Connected() and true or false) end
    self:ShowCatcher(true)
end

M.Close = function(self, used)
    local f, keep = self.frame, self.keep
    if not (f and f:IsShown()) or self.closing then return end
    self.closing, self.chosen = true, used and self.pick or nil
    keep:Hide()
    if keep.EnableGamePadStick then keep:EnableGamePadStick(false) end
    self:ShowCatcher(false)
    self.fade = { from = f:GetAlpha(), to = 0, t = 0, dur = FADE_OUT }
end

M.Closed = function(self)
    self.closing, self.fade, self.pick, self.note, self.stickX = false, nil, nil, nil, nil
    self.chosen, self.over = nil, nil
    wipe(self.tweens)
    self:ShowCatcher(false)
    self.back.t, self.back.from = 0, self.unitsHidden or 0
    self.back:SetShown(self.back.from > 0)
    self.frame:SetAlpha(1)
end

M.IsOpen = function(self)
    return self.frame and self.frame:IsShown() and not self.closing or false
end

M.Key = function(self, state)
    if state ~= "up" then
        if self:IsOpen() then
            self.skipUp = not self.stickX
            if self.skipUp then self:Close() end
            return
        end
        self.skipUp = false
        self.downAt = GetTime()
        self:Open()
        return
    end
    if self.skipUp then self.skipUp = false return end
    if not self:IsOpen() then return end
    local item, theme = self:Picked()
    if item then
        self:Use(item)
    elseif theme then
        self:Go(theme)
    elseif GetTime() - (self.downAt or 0) > TAP then
        self:Close()
    end
end

BINDING_NAME_GONKASTUI_RADIAL = "Radial Menu"
function GonkastUI_Radial(keystate)
    local m = ns:GetModule("Radial", true)
    if m and m:IsEnabled() then m:Key(keystate) end
end

local function SecureButton(name)
    local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
    b:SetAttribute("useOnKeyDown", false)
    if ns.Pad then ns.Pad.Ignore(b) end
    return b
end

M.BindKeys = function(self)
    if InCombatLockdown() then self.bindLater = true return end
    self.bindLater = nil
    local keys = { GetBindingKey("GONKASTUI_RADIAL") }
    local sign = table.concat(keys, " ")
    if sign == self.bound then return end
    self.bound = sign
    ClearOverrideBindings(self.keyButton)
    for _, key in ipairs(keys) do
        SetOverrideBindingClick(self.keyButton, false, key, "GonkastUIRadialKey")
    end
end

M.BuildSecure = function(self)
    if self.keyButton then return end
    local key = SecureButton("GonkastUIRadialKey")
    key:RegisterForClicks("AnyDown", "AnyUp")
    key:SetScript("PreClick", function(b, _, down)
        if not down and not self.skipUp then self:Arm(b, (self:Picked())) end
    end)
    key:SetScript("PostClick", function(b, _, down)
        if down or not self:Fired(b) then self:Key(down and "down" or "up") end
    end)
    self.keyButton = key

    local catcher = SecureButton("GonkastUIRadialClick")
    catcher:SetFrameStrata("FULLSCREEN")
    catcher:SetAllPoints(UIParent)
    catcher:RegisterForClicks("AnyUp")
    catcher:EnableMouseWheel(true)
    catcher:Hide()
    catcher:SetScript("OnMouseWheel", function(_, d) self:Turn(d > 0 and -1 or 1) end)
    catcher:SetScript("PreClick", function(b, button)
        if button ~= "LeftButton" then return end
        self.still = false
        local item, theme = self:Picked()
        if not theme then self:Arm(b, item) end
    end)
    catcher:SetScript("PostClick", function(b, button)
        if not self:Fired(b) then self:Click(button) end
    end)
    self.catcher = catcher
end

M.OnEnable = function(self)
    local ev = self.events or CreateFrame("Frame")
    self.events = ev
    local function Start()
        self:BuildSecure()
        self:BindKeys()
        if self.HookCircle then self:HookCircle() end
    end
    ev:RegisterEvent("UPDATE_BINDINGS")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            if self.catcher then self.catcher:Hide() end
        elseif not InCombatLockdown() then
            Start()
            self:ShowCatcher(self:IsOpen())
        end
        if self:IsOpen() then
            for i = 1, self.count do Paint(self.opts[i], i == self.pick) end
            self:ShowName()
        end
    end)
    if not InCombatLockdown() then Start() end
end

M.OnDisable = function(self)
    if self.frame then self.keep:Hide() self.frame:Hide() end
    if self.circle then self.circle:Hide() end
    if self.keyButton and not InCombatLockdown() then
        ClearOverrideBindings(self.keyButton)
        self.bound = nil
    end
end
