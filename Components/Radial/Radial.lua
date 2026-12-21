local addonName, ns = ...

local M = ns:NewModule("Radial")
M.label = "Radial menu"
M.defaults = { profile = {} }

local C = ns.Canvas
local MASK = "Interface\\AddOns\\" .. addonName .. "\\Media\\Masks\\circle"
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local MOUNT_ICON = "Interface\\Icons\\Ability_Mount_RidingHorse"
local CX, CY = 960, 540
local CLOSE, CAT, CAT_R = 53, 72, 90
local OPT, OPT_HOT, ARC_R, PER, STEP = 46, 53, 172, 7, 24
local NAME_H, NAME_PAD, NAME_GAP = 28, 15, 9
local TAP = 0.3
local GROW, FAN, STAGGER, FADE_IN, FADE_OUT = 0.22, 0.24, 0.03, 0.16, 0.14
local MEDAL = "skin/06_circular_medallion"

local CATS = {
    { key = "micro", angle = -90, turn = 1, label = "Micro menu", glyph = "micromenu/11_w_emblem" },
    { key = "mounts", angle = 0, turn = 1, label = "Mounts", glyph = "micromenu/09_horseshoe" },
    { key = "emotes", angle = 90, turn = -1, label = "Emotes", portrait = true },
    { key = "text", angle = 180, turn = -1, label = "Text emotes", glyph = "micromenu/07_bookmark" },
}

local MICRO = {
    { { "CharacterMicroButton" }, "Character", "micro-character" },
    { { "SpellbookMicroButton", "PlayerSpellsMicroButton" }, "Spellbook", "micro-spellbook" },
    { { "TalentMicroButton" }, "Talents", "micro-talents" },
    { { "ProfessionMicroButton", "ProfessionsMicroButton" }, "Professions", "micro-professions" },
    { { "AchievementMicroButton" }, "Achievements", "micro-achievements", "micromenu/04_shield" },
    { { "QuestLogMicroButton" }, "Quest log", "micro-questlog" },
    { { "GuildMicroButton" }, "Guild", "micro-guild" },
    { { "LFDMicroButton" }, "Group finder", "micro-groupfinder" },
    { { "CollectionsMicroButton" }, "Collections", "micro-collections" },
    { { "EJMicroButton" }, "Adventure guide", "micro-journal", "micromenu/10_skull_banner" },
    { { "HousingMicroButton" }, "Housing", "micro-housing", "micromenu/06_home" },
    { { "StoreMicroButton" }, "Shop", "micro-shop" },
    { { "MainMenuMicroButton" }, "Game menu", "micro-menu" },
}

local EMOTES = { "WAVE", "BOW", "CHEER", "DANCE", "LAUGH", "SALUTE", "CLAP", "FLEX", "KNEEL", "POINT", "ROAR", "KISS",
    "CRY", "SIT", "SLEEP", "THANK", "YES", "NO", "SHY", "CHICKEN", "RUDE", "BEG", "TALK", "TRAIN" }
local TEXT_EMOTES = { "SPIT", "INSULT", "MOCK", "TAUNT", "RASP", "GLOAT", "SNUB", "SCOFF", "FART", "SLAP", "BONK",
    "BURP", "GOLFCLAP", "PITY", "VIOLIN", "SNIFF", "GLARE", "SMIRK", "SNICKER", "AGREE", "AMAZE", "APOLOGIZE", "BLUSH",
    "BORED", "CONGRATULATE", "GRIN", "HUG", "HUNGRY", "LOST", "PAT", "PEER", "SIGH", "SMILE", "SORRY", "WINK" }

local function Title(token)
    return token:sub(1, 1) .. token:sub(2):lower()
end

local function Emotes(list)
    local out = {}
    for _, token in ipairs(list) do
        out[#out + 1] = { text = Title(token), use = function() DoEmote(token) end }
    end
    return out
end

local function Micro()
    local out = {}
    for _, m in ipairs(MICRO) do
        local b
        for _, n in ipairs(m[1]) do b = b or _G[n] end
        if b and b.Click then
            local e = C.Get(m[3])
            out[#out + 1] = { text = m[2], glyph = e and e.tex or m[4], noCombat = true, use = function() b:Click() end }
        end
    end
    return out
end

local function ByName(a, b) return a.text < b.text end

local function Mounts()
    local out = {}
    if IsMounted and IsMounted() and Dismount then
        out[#out + 1] = { text = BINDING_NAME_DISMOUNT or "Dismount", icon = MOUNT_ICON, use = Dismount }
    end
    local J = C_MountJournal
    if not (J and J.GetMountIDs and J.GetMountInfoByID and J.SummonByID) then return out end
    out[#out + 1] = { text = "Random favorite", icon = MOUNT_ICON, noCombat = true, use = function() J.SummonByID(0) end }
    local fav, other = {}, {}
    for _, id in ipairs(J.GetMountIDs() or {}) do
        local name, _, icon, _, usable, _, isFav, _, _, hide, collected = J.GetMountInfoByID(id)
        if name and collected and usable and not hide then
            local e = { text = name, icon = icon, noCombat = true, use = function() J.SummonByID(id) end }
            if isFav then fav[#fav + 1] = e else other[#other + 1] = e end
        end
    end
    table.sort(fav, ByName)
    table.sort(other, ByName)
    for _, e in ipairs(fav) do out[#out + 1] = e end
    for _, e in ipairs(other) do out[#out + 1] = e end
    return out
end

local ITEMS = {
    micro = Micro,
    mounts = Mounts,
    emotes = function() return Emotes(EMOTES) end,
    text = function() return Emotes(TEXT_EMOTES) end,
}

local function Medal(parent, d, x, y)
    local b = CreateFrame("Button", nil, parent)
    C.Place(b, nil, parent, { x = x - d / 2, y = y - d / 2, w = d, h = d })
    b:RegisterForClicks("AnyUp")
    local back = b:CreateTexture(nil, "ARTWORK")
    back:SetAllPoints(b)
    C.ApplyTexture(back, MEDAL)
    C.Shadow(b, back, MEDAL)
    local glow = b:CreateTexture(nil, "OVERLAY", nil, 3)
    glow:SetAllPoints(b)
    C.ApplyTexture(glow, MEDAL)
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0)
    b.glow = glow
    return b
end

local function Round(owner, tex, size)
    tex:SetSize(size, size)
    local m = owner:CreateMaskTexture()
    m:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(tex)
    tex:AddMaskTexture(m)
end

local function Polar(angle, r)
    local a = math.rad(angle)
    return CX + math.cos(a) * r, CY + math.sin(a) * r
end

local function Ease(t)
    t = 1 - t
    return 1 - t * t * t
end

local function Put(obj, parent, x, y)
    obj:ClearAllPoints()
    obj:SetPoint("CENTER", parent, "TOPLEFT", x, -y)
end

local function Blocked(item)
    return item.noCombat and InCombatLockdown()
end

local function Paint(opt, hot)
    local item = opt.item
    if not item then return end
    local off = Blocked(item)
    opt.icon:SetDesaturated(off)
    opt.icon:SetAlpha(off and 0.5 or 1)
    local c = off and { 0.5, 0.5, 0.5 } or C.Color("title")
    opt.initials:SetTextColor(c[1], c[2], c[3])
    opt.glow:SetAlpha(hot and not off and 0.45 or 0)
    opt:SetSize(hot and OPT_HOT or OPT, hot and OPT_HOT or OPT)
end

local function Initials(text)
    local a, b = text:match("^(%a)%a*%s+(%a)")
    if a then return a .. b:lower() end
    return text:sub(1, 2)
end

local function Fill(opt, item)
    opt.item = item
    local icon = opt.icon
    icon:SetTexCoord(0, 1, 0, 1)
    local shown = false
    if item.glyph then
        shown = C.ApplyTexture(icon, item.glyph) and true or false
        icon:SetSize(OPT * 0.5, OPT * 0.5)
    elseif item.icon then
        icon:SetTexture(item.icon)
        icon:SetSize(OPT * 0.62, OPT * 0.62)
        shown = true
    end
    local round = shown and item.icon and not item.glyph and true or false
    if round ~= opt.masked then
        if round then icon:AddMaskTexture(opt.round) else icon:RemoveMaskTexture(opt.round) end
        opt.masked = round
    end
    icon:SetShown(shown)
    opt.initials:SetText(shown and "" or Initials(item.text))
    Paint(opt, false)
    opt:Show()
end

M.Build = function(self)
    if self.frame then return end
    local root = C.Root()
    local f = CreateFrame("Frame", "GonkastUIRadial", root)
    f:SetFrameStrata("DIALOG")
    C.Place(f, nil, root, { x = 0, y = 0, w = 1920, h = 1080 })
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:Hide()
    if type(UISpecialFrames) == "table" then tinsert(UISpecialFrames, "GonkastUIRadial") end
    f:SetScript("OnMouseDown", function() self:Close() end)
    f:SetScript("OnMouseWheel", function(_, d) self:Page(d > 0 and -1 or 1) end)
    f:SetScript("OnHide", function() self:Closed() end)
    f:SetScript("OnUpdate", function(_, el) self:Tick(el) end)
    self.frame = f
    self.tweens = {}

    local close = Medal(f, CLOSE, CX, CY)
    for _, r in ipairs({ 45, -45 }) do
        local bar = close:CreateTexture(nil, "OVERLAY", nil, 2)
        bar:SetColorTexture(0.80, 0.24, 0.20, 1)
        bar:SetSize(CLOSE * 0.42, CLOSE * 0.08)
        bar:SetPoint("CENTER", close, "CENTER", 0, 0)
        bar:SetRotation(math.rad(r))
    end
    close:SetScript("OnClick", function() self:Close() end)
    close:SetScript("OnEnter", function(b) b.glow:SetAlpha(0.35) end)
    close:SetScript("OnLeave", function(b) b.glow:SetAlpha(0) end)

    self.cats = {}
    for i, cat in ipairs(CATS) do
        local x, y = Polar(cat.angle, CAT_R)
        local b = Medal(f, CAT, x, y)
        b.tx, b.ty = x, y
        local g = b:CreateTexture(nil, "OVERLAY", nil, 1)
        g:SetPoint("CENTER", b, "CENTER", 0, 0)
        if cat.portrait then
            Round(b, g, CAT * 0.62)
            b.portrait = g
        else
            g:SetSize(CAT * 0.5, CAT * 0.5)
            C.ApplyTexture(g, cat.glyph)
        end
        local dots = {}
        for d = 1, 6 do
            local t = b:CreateTexture(nil, "OVERLAY", nil, 4)
            t:SetTexture(MASK)
            t:SetSize(6, 6)
            t:Hide()
            dots[d] = t
        end
        b.dots = dots
        b:SetScript("OnEnter", function() self:OpenCat(i) end)
        b:SetScript("OnClick", function(_, button)
            if button == "RightButton" then self:Close() else self:OpenCat(i) end
        end)
        self.cats[i] = b
    end

    local label = f:CreateFontString(nil, "OVERLAY")
    C.StyleText(label, C.TEXT.small)
    C.Paint(label, "text")
    self.label = label

    local arc = CreateFrame("Frame", nil, f)
    arc:SetFrameLevel(f:GetFrameLevel() + 1)
    C.Place(arc, nil, f, { x = 0, y = 0, w = 1920, h = 1080 })
    arc:Hide()
    arc.lines = {}
    for k = 1, PER - 1 do
        local t = arc:CreateTexture(nil, "BACKGROUND")
        local c = C.Color("title")
        t:SetColorTexture(c[1], c[2], c[3], 0.45)
        arc.lines[k] = t
    end
    self.arc = arc

    self.opts = {}
    for k = 1, PER do
        local o = Medal(f, OPT, CX, CY)
        o:SetFrameLevel(f:GetFrameLevel() + 4)
        local icon = o:CreateTexture(nil, "OVERLAY", nil, 1)
        icon:SetPoint("CENTER", o, "CENTER", 0, 0)
        local m = o:CreateMaskTexture()
        m:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(icon)
        o.round = m
        o.masked = false
        o.icon = icon
        local ini = o:CreateFontString(nil, "OVERLAY")
        C.StyleText(ini, C.TEXT.head)
        ini:SetPoint("CENTER", o, "CENTER", 0, 0)
        o.initials = ini
        o:SetScript("OnEnter", function(b)
            self.hover = b
            Paint(b, true)
            self:ShowName(b)
        end)
        o:SetScript("OnLeave", function(b)
            if self.hover == b then self.hover = nil end
            Paint(b, false)
            self.name:Hide()
        end)
        o:SetScript("OnClick", function(b, button)
            if button == "RightButton" then self:Close() return end
            self:Use(b.item)
        end)
        o:Hide()
        self.opts[k] = o
    end

    local name = CreateFrame("Frame", nil, f)
    name:SetFrameLevel(f:GetFrameLevel() + 8)
    name:SetHeight(NAME_H)
    C.Plate(name, "tooltip_thin", 12, 4)
    C.SizePlate(name, 1)
    name.stone:SetVertexColor(0.62, 0.62, 0.62)
    local nt = name:CreateFontString(nil, "OVERLAY")
    C.StyleText(nt, C.TEXT.body)
    nt:SetWordWrap(false)
    nt:SetPoint("CENTER", name, "CENTER", 0, 0)
    name.text = nt
    name:Hide()
    self.name = name
end

M.ShowName = function(self, opt)
    local item, name = opt.item, self.name
    if not item then return end
    name.text:SetText(item.text)
    local c = Blocked(item) and { 0.5, 0.5, 0.5 } or C.Color("title")
    name.text:SetTextColor(c[1], c[2], c[3])
    local w = name.text:GetStringWidth()
    if not ns.API.IsSafeNumber(w) then w = 80 end
    w = w + NAME_PAD * 2
    name:SetWidth(w)
    local a = math.rad(opt.angle)
    local dx, dy = math.cos(a), math.sin(a)
    local far = OPT_HOT / 2 + NAME_GAP + math.abs(dx) * w / 2 + math.abs(dy) * NAME_H / 2
    local x, y = Polar(opt.angle, ARC_R + far)
    Put(name, self.frame, x, y)
    name:Show()
end

M.Tween = function(self, obj, x0, y0, x1, y1, delay, dur)
    self.tweens[obj] = { x0 = x0, y0 = y0, x1 = x1, y1 = y1, t = -(delay or 0), dur = dur }
    Put(obj, self.frame, x0, y0)
    obj:SetAlpha(0)
end

M.Tick = function(self, el)
    for obj, w in pairs(self.tweens) do
        w.t = w.t + el
        local k = math.max(0, math.min(1, w.t / w.dur))
        local e = Ease(k)
        Put(obj, self.frame, w.x0 + (w.x1 - w.x0) * e, w.y0 + (w.y1 - w.y0) * e)
        obj:SetAlpha(e)
        if k >= 1 then self.tweens[obj] = nil end
    end
    local fade = self.fade
    if fade then
        fade.t = fade.t + el
        local k = math.min(1, fade.t / fade.dur)
        self.frame:SetAlpha(fade.from + (fade.to - fade.from) * Ease(k))
        if k >= 1 then
            self.fade = nil
            if fade.to == 0 then self.frame:Hide() end
        end
    end
end

M.ShowDots = function(self, i, page, pages)
    local b = self.cats[i]
    for d, t in ipairs(b.dots) do
        local on = pages > 1 and d <= pages
        t:SetShown(on)
        if on then
            t:ClearAllPoints()
            local cat = CATS[i]
            local a = math.rad(cat.angle)
            local spread = (d - (math.min(pages, #b.dots) + 1) / 2) * 9
            local out = CAT / 2 + 8
            t:SetPoint("CENTER", b, "CENTER", math.cos(a) * out - math.sin(a) * spread, -(math.sin(a) * out + math.cos(a) * spread))
            local c = d == page and C.Color("title") or { 0.55, 0.52, 0.47 }
            t:SetVertexColor(c[1], c[2], c[3], 1)
        end
    end
end

M.Layout = function(self)
    for _, o in ipairs(self.opts) do
        o:Hide()
        o.item = nil
        self.tweens[o] = nil
    end
    self.tweens[self.arc] = nil
    self.arc:Hide()
    self.name:Hide()
    self.hover = nil
    for i in ipairs(CATS) do self:ShowDots(i, 0, 0) end
    local i = self.cat
    if not i then self.label:Hide() return end
    local cat, items = CATS[i], self.items
    local pages = math.max(1, math.ceil(#items / PER))
    self.page = math.max(1, math.min(self.page or 1, pages))
    local first = (self.page - 1) * PER
    local n = math.min(PER, #items - first)
    local from = self.cats[i]
    local pts = {}
    for k = 1, n do
        local angle = cat.angle + (k - (n + 1) / 2) * STEP * cat.turn
        local x, y = Polar(angle, ARC_R)
        pts[k] = { x, y }
        local o = self.opts[k]
        o.angle = angle
        Fill(o, items[first + k])
        self:Tween(o, from.tx, from.ty, x, y, (k - 1) * STAGGER, FAN)
    end
    for k, t in ipairs(self.arc.lines) do
        local a, b = pts[k], pts[k + 1]
        t:SetShown(a and b and true or false)
        if a and b then
            local dx, dy = b[1] - a[1], b[2] - a[2]
            t:SetSize(math.sqrt(dx * dx + dy * dy), 1.5)
            t:ClearAllPoints()
            t:SetPoint("CENTER", self.arc, "TOPLEFT", (a[1] + b[1]) / 2, -(a[2] + b[2]) / 2)
            t:SetRotation(-math.atan2(dy, dx))
        end
    end
    if n > 1 then
        self.arc:Show()
        self:Tween(self.arc, CX, CY, CX, CY, 0, FAN + n * STAGGER)
    end
    self:ShowDots(i, self.page, pages)
    local b = self.cats[i]
    self.label:SetText(cat.label)
    self.label:ClearAllPoints()
    if cat.angle == 90 then
        self.label:SetPoint("BOTTOM", b, "TOP", 0, 3)
    else
        self.label:SetPoint("TOP", b, "BOTTOM", 0, -3)
    end
    self.label:Show()
end

M.OpenCat = function(self, i)
    for k, b in ipairs(self.cats) do b.glow:SetAlpha(k == i and 0.35 or 0) end
    if self.cat == i then return end
    self.cat, self.page = i, 1
    self.items = ITEMS[CATS[i].key]() or {}
    self:Layout()
end

M.Page = function(self, d)
    if not self.cat then return end
    local pages = math.max(1, math.ceil(#self.items / PER))
    self.page = ((self.page or 1) - 1 + d) % pages + 1
    self:Layout()
end

M.Use = function(self, item)
    if not item or Blocked(item) or self.closing then return end
    self:Close()
    item.use()
end

M.Open = function(self)
    self:Build()
    self.cat, self.items, self.page = nil, {}, 1
    for _, b in ipairs(self.cats) do
        b.glow:SetAlpha(0)
        if b.portrait then SetPortraitTexture(b.portrait, "player") end
    end
    self:Layout()
    for _, b in ipairs(self.cats) do self:Tween(b, CX, CY, b.tx, b.ty, 0, GROW) end
    self.closing = false
    self.fade = { from = self.frame:IsShown() and self.frame:GetAlpha() or 0, to = 1, t = 0, dur = FADE_IN }
    self.frame:SetAlpha(self.fade.from)
    if IsMouselooking and IsMouselooking() then
        self.looking = true
        pcall(MouselookStop)
    end
    self.frame:Show()
end

M.Close = function(self)
    local f = self.frame
    if not (f and f:IsShown()) or self.closing then return end
    self.closing = true
    self.hover = nil
    GameTooltip_Hide()
    self.fade = { from = f:GetAlpha(), to = 0, t = 0, dur = FADE_OUT }
end

M.Closed = function(self)
    self.hover, self.closing, self.fade = nil, false, nil
    wipe(self.tweens)
    self.frame:SetAlpha(1)
    GameTooltip_Hide()
    if self.looking then
        self.looking = false
        pcall(MouselookStart)
    end
end

M.Key = function(self, state)
    local open = self.frame and self.frame:IsShown() and not self.closing
    if state ~= "up" then
        if open then
            self.skipUp = true
            self:Close()
            return
        end
        self.skipUp = false
        self.downAt = GetTime()
        self:Open()
        return
    end
    if self.skipUp then self.skipUp = false return end
    if not open then return end
    if self.hover and self.hover.item then
        self:Use(self.hover.item)
    elseif GetTime() - (self.downAt or 0) > TAP then
        self:Close()
    end
end

BINDING_NAME_GONKASTUI_RADIAL = "Radial Menu"
function GonkastUI_Radial(keystate)
    local m = ns:GetModule("Radial", true)
    if m and m:IsEnabled() then m:Key(keystate) end
end

M.OnEnable = function(self) end
