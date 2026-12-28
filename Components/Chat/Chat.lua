local _, ns = ...
local C = ns.Canvas
local M = ns:NewModule("Chat")
M.label = "Chat (Glass engine)"
M.standDowns = { "Glass", "Glassy" }
M.defaults = { profile = {
    followFont = true,
    skinEditBox = false,
} }

local OWNER_DEFAULTS = {
    positionAnchor = { point = "BOTTOMLEFT", xOfs = 67, yOfs = 375 },
    alertPosition = { point = "TOPLEFT", x = 382, y = -59 },
    chatAlertPosition = { point = "TOPLEFT", x = 381, y = -126 },
    voicePosition = { point = "TOPLEFT", x = 384, y = -201 },
}
local CORNER = {
    positionAnchor = { point = "BOTTOMLEFT", xOfs = 48, yOfs = 30 },
    frameWidth = 530,
    frameHeight = 189,
}
local PLATES = {
    positionAnchor = { point = "BOTTOMLEFT", xOfs = 48, yOfs = 300 },
    frameWidth = 530,
    frameHeight = 189,
}
local CORNERS = {
    positionAnchor = { point = "BOTTOMLEFT", xOfs = 212, yOfs = 190 },
    frameWidth = 450,
    frameHeight = 156,
}
local LIKE = { x = 24, y = 24, w = 440, h = 146, leastW = 340, leastH = 100 }
local function Under()
    local s = C.Root():GetScale()
    local function Px(v, least) return math.floor(math.max(least or 0, v * s) + 0.5) end
    return {
        positionAnchor = { point = "BOTTOMLEFT", xOfs = Px(LIKE.x), yOfs = Px(LIKE.y) },
        frameWidth = Px(LIKE.w, LIKE.leastW),
        frameHeight = Px(LIKE.h, LIKE.leastH),
    }
end
local PLATES_GAP, CORNERS_X, TABS_H = 22, 264, 35
local AURA_LINE, AURA_ROOM, RAID_FLOOR = 5, 8, 70
local OWNER_GLOBAL = { whispersInTabs = true }
local MINIMAL = {
    messageFontSize = 13,
    editBoxFontSize = 12,
    chatBackgroundOpacity = 0,
    tabBarOpacity = 0,
    editBoxBackgroundOpacity = 0.35,
    messageLinePadding = 0.05,
    tabFontSize = 13,
    tabBarHeight = 26,
    messageLeading = 0,
}

local LSM_PREFIX = "GonkastUI "
local DARK = { 0.062, 0.064, 0.076 }

local function Engine()
    local g = ns.Chat
    if g then return g[1], g[2] end
end

local SkinFile = C.SkinTga

local function FontName()
    local face = C.FontFaces[C.FontSettings().face]
    return LSM_PREFIX .. (face.name or C.FontSettings().face):gsub(" %(.*", "")
end

local function RegisterFonts()
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not LSM then return end
    for key, face in pairs(C.FontFaces) do
        LSM:Register("font", LSM_PREFIX .. (face.name or key):gsub(" %(.*", ""), face.path)
    end
end

local WARM = 0.28
local function Tint(r, g, b)
    local Safe = ns.API.IsSafeNumber
    if not (Safe(r) and Safe(g) and Safe(b)) then return r, g, b end
    local hi, lo = math.max(r, g, b), math.min(r, g, b)
    if lo > 0.85 then local c = C.Color("text") return c[1], c[2], c[3] end
    if r > 0.9 and g > 0.75 and b < 0.35 then local c = C.Color("title") return c[1], c[2], c[3] end
    local c = C.Color("text")
    local k = math.max(0.75, hi)
    return r + (c[1] * k - r) * WARM, g + (c[2] * k - g) * WARM, b + (c[3] * k - b) * WARM
end

local function RestingTab(hover)
    local c = C.Color(hover and "text" or "muted")
    return c[1], c[2], c[3]
end

local function Hex(role)
    local c = C.Color(role)
    return ("|cff%02x%02x%02x"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5)
end

local function Tidy(text, notice)
    if notice then
        local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        return Hex("muted") .. plain .. "|r"
    end
    text = text:gsub("^(|Hchannel:[^|]*|h)%[([^%]|]*)%](|h)", function(open, name, close)
        return Hex("muted") .. open .. name .. close .. "|r"
    end)
    return (text:gsub("(|Hplayer:[^|]*|h)%[(.-)%](|h)", function(open, name, close)
        if not name:find("|c", 1, true) then name = Hex("sub") .. name .. "|r" end
        return open .. name .. close
    end))
end

local GEM, GEM_GAP = 10, 12
local INK = 3
local PAD = 15
local LABEL_X = 2
local gemAxis = GEM_GAP
local LINE = { 0.80, 0.63, 0.30 }
local function DressTabs(line, dock)
    for _, k in ipairs({ "left", "right", "glow" }) do line[k]:Hide() end
    local gem = line.frame:CreateTexture(nil, "OVERLAY")
    gem:SetTexture(C.SkinFile("fx\\gem_seal"))
    gem:SetVertexColor(1, 0.78, 0.31)
    gem:SetSize(GEM, GEM)
    line.gem = gem
    for i, d in ipairs({ { 0, 0, 0, 0.55, 3 }, { LINE[1], LINE[2], LINE[3], 0.95, 1.25 } }) do
        local t = dock:CreateTexture(nil, "ARTWORK", nil, i)
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        t:SetHeight(d[5])
        t:SetPoint("LEFT", dock, "BOTTOMLEFT", 2 - (i == 1 and 1 or 0), 2)
        t:SetPoint("RIGHT", dock, "BOTTOMRIGHT", 0, 2)
        t:SetGradient("HORIZONTAL", CreateColor(d[1], d[2], d[3], d[4]), CreateColor(d[1], d[2], d[3], 0))
        if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
    end
end
local function MoveTabs(line, x, width)
    local Core, Constants = Engine()
    if not line.gem then return end
    local pad = Core and Core.db and Core.db.profile.tabPadding or PAD
    local left = x - width / 2
    local k = math.min(1, math.max(0, (left - Constants.TabInset) / 40))
    local gap = gemAxis + (GEM_GAP - gemAxis) * k
    line.gem:ClearAllPoints()
    line.gem:SetPoint("CENTER", line.frame:GetParent(), "LEFT", left + pad + INK - gap, 1)
end

local function Align(self)
    local Core, Constants = Engine()
    local label, icon, title = C.Get("tracker-zone1"), C.Get("tracker-icon"), C.Get("tracker-title")
    if not (Core and Core.db and label and icon and title) then return end
    local s = C.Root():GetScale()
    local axis = (icon.x + icon.w / 2 - label.x) * s
    Constants.CHAT_LABEL_X = LABEL_X
    Constants.CHAT_TEXT_X = LABEL_X + (title.x - label.x) * s
    Constants.TabInset = math.max(0, Constants.CHAT_TEXT_X - (Core.db.profile.tabPadding or PAD) - INK)
    gemAxis = Constants.CHAT_TEXT_X - LABEL_X - axis
    local at, p = Core.db.profile.positionAnchor, self.db.profile
    if (p.chatLayout or C.Layout()) ~= "corners" and not C.Like() and (at.point or ""):find("LEFT")
        and (not p.alignedX or math.abs(p.alignedX - at.xOfs) < 1) then
        at.xOfs = label.x * s - LABEL_X
        p.alignedX = at.xOfs
    end
end
local function Move(at)
    local m = _G.GonkGlassMoverFrame
    if not m or InCombatLockdown() then return end
    m:ClearAllPoints()
    m:SetPoint(at.point, at.xOfs, at.yOfs)
end
local function CornerNeed(at, Core)
    local f = _G.GonkastUIPlayerFrame
    if not (f and f:IsShown() and f:GetTop()) then return end
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if at.xOfs > f:GetRight() * k then return 0 end
    return math.floor(f:GetTop() * k + PLATES_GAP + 0.5)
end
local function AuraRows()
    local auras, e = ns:GetModule("Auras", true), C.Get("player-buff-1") or C.Get("target-aura-1")
    if not (auras and auras:IsEnabled()) then return 0 end
    local p, h = auras.db.profile, e and e.h or 31
    local n = (p.playerBuffs ~= false and 1 or 0) + (p.playerDebuffs ~= false and 1 or 0)
    return n == 0 and 0 or C.AURA_GAP + n * h + (n - 1) * AURA_LINE + AURA_ROOM - PLATES_GAP
end
local function CornerSpot(self, at, Core)
    local p, s = self.db.profile, C.Root():GetScale()
    local was, near = p.cornerSpot, function(a, b) return math.abs(a - b) < 1.5 end
    local x = math.floor(CORNERS_X * s + 0.5)
    local top = CornerNeed({ xOfs = x }, Core)
    if not top then return end
    local low = math.max(top, CORNERS.positionAnchor.yOfs)
    local own = at.xOfs == CORNERS.positionAnchor.xOfs
        or was and near(at.xOfs, was[1]) and near(at.yOfs, was[2])
        or not was and near(at.xOfs, x) and near(at.yOfs, low)
    if not own then return false end
    local y = low
    if top > 0 then
        local roof = UIParent:GetHeight() / 2 - RAID_FLOOR * s
        local room = roof - Core.db.profile.frameHeight - TABS_H * s
        y = math.floor(math.max(low, math.min(top + AuraRows() * s, room)) + 0.5)
    end
    p.cornerSpot = { x, y }
    at.xOfs, at.yOfs = x, y
    Move(at)
    return true
end
local function ClearPlate(self)
    local Core = Engine()
    local at, p = Core and Core.db and Core.db.profile.positionAnchor, self.db.profile
    if not at then return end
    local layout = p.chatLayout or C.Layout()
    if layout ~= "plates" and layout ~= "corners" then return end
    p.cleared = p.cleared or {}
    if layout == "corners" and (at.point or "") == "BOTTOMLEFT" then
        local put = CornerSpot(self, at, Core)
        if put then p.cleared[layout] = true return end
        if put == nil then
            C_Timer.After(1, function() ClearPlate(self) end)
            return
        end
    end
    if p.cleared[layout] then return end
    local point = at.point or ""
    if not point:find("BOTTOM") or point:find("RIGHT") then p.cleared[layout] = true return end
    local need
    if layout == "plates" then
        local hud = ns:GetModule("PlateHUD", true)
        if not (hud and hud.ClearBelow) then return end
        local s = C.Root():GetScale()
        local right = (at.xOfs + Core.db.profile.frameWidth) / s
        need = math.floor((hud.ClearBelow(right) + PLATES_GAP) * s + 0.5)
    else
        need = CornerNeed(at, Core)
        if not need then
            C_Timer.After(1, function() ClearPlate(self) end)
            return
        end
    end
    p.cleared[layout] = true
    if at.yOfs < need then
        at.yOfs = need
        Move(at)
    end
end

local function OldPlace(p, at, layout)
    if p.plateCleared then p.cleared = { [p.plateCleared] = true } end
    local l = p.lifted
    p.plateCleared, p.lifted = nil, nil
    if not l then return end
    if l.layout ~= layout then
        if l.to == at.yOfs then at.yOfs = l.from end
        return
    end
    p.places = {}
    for _, k in ipairs({ "split", "classic" }) do
        p.places[k] = { point = at.point, xOfs = at.xOfs, yOfs = l.from, aligned = p.alignedX }
    end
end
local function Arrive(self)
    local Core = Engine()
    local at, p, layout = Core.db.profile.positionAnchor, self.db.profile, C.Layout()
    if not p.chatLayout then OldPlace(p, at, layout)
    elseif p.chatLayout ~= layout then
        local to = p.places and p.places[layout]
        p.alignedX = to and to.aligned
        to = to or Core.defaults.profile.positionAnchor
        at.point, at.xOfs, at.yOfs = to.point, to.xOfs, to.yOfs
    end
    p.chatLayout = layout
end
local function Remember(self)
    local Core = Engine()
    local p = self.db.profile
    if not (Core and Core.db and p.chatLayout) then return end
    local at, was = Core.db.profile.positionAnchor or {}, Core.defaults.profile.positionAnchor
    p.places = p.places or {}
    p.places[p.chatLayout] = { point = at.point or was.point, xOfs = at.xOfs or was.xOfs,
        yOfs = at.yOfs or was.yOfs, aligned = p.alignedX }
end

M.Reach = function()
    local Core = Engine()
    local p = Core and Core.db and Core.db.profile
    local at = p and p.positionAnchor
    if not (at and at.xOfs and at.yOfs and (at.point or "") == "BOTTOMLEFT") then return end
    local s = C.Root():GetScale()
    return (at.xOfs + p.frameWidth) / s, (at.yOfs + p.frameHeight + TABS_H) / s, at.yOfs / s
end

local function MakeWay()
    local uf = ns:GetModule("UnitFrames", true)
    if uf and uf.PlaceFocus then uf:PlaceFocus() end
end

local function Realign(self)
    Align(self)
    ClearPlate(self)
    local Core, Constants = Engine()
    local ui = Core:GetModule("UIManager", true)
    local eb = ui and ui.editBox
    if not eb then return end
    eb.header:SetPoint("LEFT", Constants.CHAT_TEXT_X - Constants.CHAT_LABEL_X, 0)
    for _, key in ipairs({ "framePosition", "frameWidth", "editBoxAnchor", "editBoxFontSize" }) do
        Core:Dispatch(Constants.ACTIONS.UpdateConfig(key))
    end
    MakeWay()
end

M.Settle = function(self)
    local p = self.db.profile
    p.alignedX = nil
    if p.cleared then p.cleared[p.chatLayout or C.Layout()] = nil end
    Realign(self)
end

local function Recolor()
    local _, Constants = Engine()
    if not Constants then return end
    local gold, dark = C.Color("title"), Constants.COLORS.codGray
    local apache = Constants.COLORS.apache
    apache.r, apache.g, apache.b = gold[1], gold[2], gold[3]
    dark.r, dark.g, dark.b = DARK[1], DARK[2], DARK[3]
    Constants.Tint, Constants.RestingTab, Constants.Tidy = Tint, RestingTab, Tidy
    Constants.DressTabs, Constants.MoveTabs, Constants.Quiet = DressTabs, MoveTabs, M.Quiet
    Constants.SeparatorColor = function()
        local c = C.Color("sub")
        return c[1], c[2], c[3]
    end
end

local function FontFlags()
    local style = C.FontStyles[C.FontSettings().style]
    return style and style.flags or ""
end

local function Shadow(font, alpha)
    if not font then return end
    local style = C.FontStyles[C.FontSettings().style]
    local off = style and style.shadow or 0
    local parts = { font }
    if font.GetFontObjectForAlphabet then
        for _, a in ipairs({ "roman", "korean", "simplifiedchinese", "traditionalchinese", "russian" }) do
            local m = font:GetFontObjectForAlphabet(a)
            if m and m ~= font then parts[#parts + 1] = m end
        end
    end
    for _, part in ipairs(parts) do
        part:SetShadowColor(0, 0, 0, alpha or 1)
        part:SetShadowOffset(off, -off)
    end
end

local function HookFonts(Core)
    local Fonts = Core:GetModule("Fonts", true)
    if not Fonts then return end
    hooksecurefunc(Fonts, "UpdateMessageFont", function() Shadow(_G.GonkGlassMessageFont, 1) end)
    hooksecurefunc(Fonts, "UpdateEditBoxFont", function() Shadow(_G.GonkGlassEditBoxFont, 0.8) end)
    hooksecurefunc(Fonts, "UpdateTabFont", function() Shadow(_G.GonkGlassChatDockFont, 0.8) end)
end

local GLASS_LOOK = { "glassBg", "frameBg", "frameBorder", "leftBg", "centerBg", "rightBg", "lineLeft", "lineRight" }

local function SkinEditBox(self, eb)
    if not eb or eb.__gonkSkin then return end
    local box = CreateFrame("Frame", nil, eb, "BackdropTemplate")
    box:SetPoint("TOPLEFT", eb, "TOPLEFT", -3, 3)
    box:SetPoint("BOTTOMRIGHT", eb, "BOTTOMRIGHT", 3, -3)
    box:SetFrameLevel(math.max(0, eb:GetFrameLevel() - 1))
    box:SetBackdrop({
        bgFile = SkinFile("tooltip_bg"), edgeFile = SkinFile("tooltip_border"),
        tile = true, tileSize = 128, edgeSize = 18,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    eb.__gonkSkin = box
    local function Apply()
        local on = self.db.profile.skinEditBox
        box:SetShown(on)
        if on then
            for _, k in ipairs(GLASS_LOOK) do
                if eb[k] and eb[k].Hide then eb[k]:Hide() end
            end
        end
    end
    if eb.UpdateStyle then hooksecurefunc(eb, "UpdateStyle", Apply) end
    Apply()
end

local function Recall(g, get)
    if g.chatStyleBefore or g.chatStyleChecked or not g.version or get("chatStyle") ~= "classic" then return end
    local base = C_CVar and C_CVar.GetCVarDefault and C_CVar.GetCVarDefault("chatStyle")
    if base and base ~= "classic" then g.chatStyleBefore = base end
end

M.GiveBack = function(_, leaving)
    local store = _G.GonkastUIChatDB
    local g = type(store) == "table" and store.global
    if type(g) ~= "table" then return end
    local get, set = C_CVar and C_CVar.GetCVar or GetCVar, C_CVar and C_CVar.SetCVar or SetCVar
    Recall(g, get)
    if g.chatStyleBefore and get("chatStyle") == "classic" then pcall(set, "chatStyle", g.chatStyleBefore) end
    if not leaving then g.chatStyleBefore, g.chatStyleChecked = nil, true end
    for name, was in pairs(g.whisperModesBefore or {}) do
        if get(name) == "inline" then pcall(set, name, was) end
    end
    g.whisperModesBefore = nil
end

M.PostInitialize = function(self)
    if not self:ShouldRun() then return end
    local Core = Engine()
    if not Core then return end
    RegisterFonts()
    Recolor()
    if self.db.profile.followFont then
        Core.defaults.profile.font = FontName()
        Core.defaults.profile.fontFlags = FontFlags()
    end
    for k, v in pairs(MINIMAL) do Core.defaults.profile[k] = v end
    for k, v in pairs(OWNER_DEFAULTS) do Core.defaults.profile[k] = v end
    local own = C.Like() and Under() or C.Layout() == "corners" and CORNERS or C.Layout() == "plates" and PLATES or CORNER
    for k, v in pairs(own) do Core.defaults.profile[k] = v end
    self.db.RegisterCallback(self, "OnDatabaseShutdown", function() Remember(self) end)
    Core.defaults.global = Core.defaults.global or {}
    for k, v in pairs(OWNER_GLOBAL) do Core.defaults.global[k] = v end
    Core.defaults.char = Core.defaults.char or {}
    Core.defaults.char.defaultTabsOffered = true
    hooksecurefunc(Core, "OnInitialize", function()
        if self.db.profile.followFont and Core.db then
            Core.db.profile.font, Core.db.profile.fontFlags = FontName(), FontFlags()
        end
        if Core.db and not self.db.profile.movedToCorner then
            self.db.profile.movedToCorner = true
            local to, at = Core.defaults.profile.positionAnchor, Core.db.profile.positionAnchor
            at.point, at.xOfs, at.yOfs = to.point, to.xOfs, to.yOfs
        end
        if Core.db then Arrive(self) end
        Align(self)
    end)
    HookFonts(Core)
    local _, Constants = Engine()
    hooksecurefunc(Core, "Dispatch", function(_, kind, key)
        if kind == Constants.EVENTS.SAVE_FRAME_POSITION
            or kind == Constants.EVENTS.UPDATE_CONFIG and (key == "frameWidth" or key == "frameHeight" or key == "framePosition") then MakeWay() end
    end)
    local UIManager = Core:GetModule("UIManager", true)
    if UIManager then
        hooksecurefunc(UIManager, "OnEnable", function()
            SkinEditBox(self, UIManager.editBox)
            if M.PadChat then M.PadChat(UIManager) end
            Realign(self)
        end)
        C.OnRescale(function() Realign(self) end)
    end
    C.OnRestyle(function()
        Recolor()
        local _, Constants = Engine()
        if Core.db and Constants then
            if self.db.profile.followFont then
                Core.db.profile.font, Core.db.profile.fontFlags = FontName(), FontFlags()
            end
            Core:Dispatch(Constants.EVENTS.UPDATE_CONFIG, "font")
        end
    end)
end

M.OnEnable = function(self)
end
