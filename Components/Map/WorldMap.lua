local Addon, ns = ...

local M = ns:NewModule("WorldMap")
M.label = "World map"
M.standDowns = { "OpenMap", "Mapster", "Leatrix_Maps" }
M.defaults = { profile = {} }

local C = ns.Canvas
local API = ns.API

local EDGE, INSET, RATIO = 30, 4, 1.5
local TALL, ROOM_Y, ROOM_X, FULL_X = 656, 160, 76, 30
local SHORT, ASIDE, TAB_DROP = 500, 12, 30
local SHADE = "Interface\\AddOns\\" .. Addon .. "\\Media\\FX\\dialogue_shade.tga"
local ROW_H, GLYPH, CORNER = 26, 15, 15
local STRIP, SLACK, GAP = 36, 56, 14
local DARK = { 0.075, 0.05, 0.04 }
local TOP = INSET + STRIP
local MID = INSET + STRIP / 2 - 1
local EVERY = 0.1
local PAINTED_BAR, PAINTED_COG = 30, 24
local PAD_PATH, PAD_END = 32, 112

local map, raw
local ours, waiting, stale
local titan
local front
local PlaceTitle
local pad, spoiled = false, false

local function Mark(name) return "Interface\\AddOns\\" .. Addon .. "\\Media\\FX\\map_" .. name .. ".tga" end

local function Fade(...)
    for i = 1, select("#", ...) do
        local r = select(i, ...)
        if r then r:SetAlpha(0) end
    end
end

local function FadeTextures(f)
    for _, r in ipairs({ f:GetRegions() }) do
        if r:GetObjectType() == "Texture" then r:SetAlpha(0) end
    end
end

local function Art(owner, widget, state, layer, sub)
    local e = ((ns.GetConfig("OptionsArt") or {})[widget] or {})[state]
    local t = owner:CreateTexture(nil, layer, nil, sub or 0)
    t:SetTexture(C.SkinFile("options\\" .. widget .. "_" .. state .. ".tga"))
    if e then t:SetTexCoord(e.l, e.r, e.t, e.b) end
    t:SetAllPoints(owner)
    if layer == "HIGHLIGHT" then t:SetBlendMode("ADD") end
    return t
end

local function Label(owner, size, role)
    local fs = owner:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, size)
    C.Paint(fs, role)
    fs:SetWordWrap(false)
    return fs
end

local function Lines(owner, at, size, r, g, b)
    for i = 1, 4 do
        local t = owner:CreateTexture(nil, "ARTWORK")
        t:SetColorTexture(r, g, b, 1)
        if i < 3 then
            local side, y = i == 1 and "TOP" or "BOTTOM", i == 1 and -at or at
            t:SetPoint(side .. "LEFT", owner, side .. "LEFT", at, y)
            t:SetPoint(side .. "RIGHT", owner, side .. "RIGHT", -at, y)
            t:SetHeight(size)
        else
            local side, x = i == 3 and "LEFT" or "RIGHT", i == 3 and at or -at
            t:SetPoint("TOP" .. side, owner, "TOP" .. side, x, -at)
            t:SetPoint("BOTTOM" .. side, owner, "BOTTOM" .. side, x, at)
            t:SetWidth(size)
        end
    end
end

local function Glyph(b, name)
    FadeTextures(b)
    for i = 1, 2 do
        local t = b:CreateTexture(nil, i == 1 and "ARTWORK" or "HIGHLIGHT", nil, 3)
        t:SetTexture(Mark(name))
        t:SetSize(GLYPH, GLYPH)
        t:SetPoint("CENTER")
        local c = C.Color(i == 1 and "text" or "title")
        t:SetVertexColor(c[1], c[2], c[3])
    end
end

local function Native()
    local u = _G.InputUtil
    return u and u.IsGamepadUIEnabled and u.IsGamepadUIEnabled() or false
end

local function Locked()
    return InCombatLockdown() and (map:IsProtected() or map.ScrollContainer:IsProtected())
end

local function Wanted(full)
    local k = UIParent:GetEffectiveScale() / map:GetEffectiveScale()
    local sw, sh = UIParent:GetSize()
    local own = M.db.profile.height
    local h = sh * k
    if not full then h = own and math.max(SHORT, math.min(own, h - EDGE)) or math.min(TALL, h - ROOM_Y) end
    local w = (h - TOP - INSET) * RATIO + 2 * INSET
    local most = sw * k - ((full or own) and FULL_X or ROOM_X)
    if w > most then
        w = most
        h = (w - 2 * INSET) / RATIO + TOP + INSET
    end
    return math.floor(w + 0.5), math.floor(h + 0.5)
end

local function Story()
    local panel, tab = _G.SpokenPlacesPanel, _G.SpokenPlacesPanelToggle
    if panel and tab then return panel, tab end
end

local seating
local function SeatStory()
    local panel, tab = Story()
    if seating or not panel or map:IsMaximized() then return end
    seating = true
    local log = map.QuestLog
    local beside = M.side == "right" and log:IsShown()
    local rel, drop = beside and log or map, beside and 0 or 10
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", rel, "TOPRIGHT", ASIDE, -drop)
    panel:SetPoint("BOTTOMLEFT", rel, "BOTTOMRIGHT", ASIDE, drop)
    tab:ClearAllPoints()
    tab:SetPoint("TOPLEFT", rel, "TOPRIGHT", 2, -TAB_DROP)
    seating = false
end

local function StoryRoom()
    local panel, tab = Story()
    if not panel then return 0 end
    if not M.story then
        M.story = true
        hooksecurefunc(panel, "SetPoint", SeatStory)
        hooksecurefunc(tab, "SetPoint", SeatStory)
        SeatStory()
    end
    return panel:IsShown() and panel:GetWidth() + ASIDE or tab:IsShown() and tab:GetWidth() + 2 or 0
end

local function Painted()
    local canvas = _G.SmoothMapCanvas
    if not canvas then return false end
    if not M.painted then
        M.painted = canvas
        for _, h in ipairs({ map.BorderFrame:GetChildren() }) do
            if h.how == "move" then
                h:ClearAllPoints()
                h:SetPoint("TOPLEFT", M.strip)
                h:SetPoint("BOTTOMRIGHT", map, "TOPRIGHT", -INSET - (titan and 84 or 58), -TOP)
            elseif h.how and h.light then
                h:EnableMouse(false)
                h:SetAlpha(0)
            end
        end
        local cog = type(canvas.bar) == "table" and canvas.bar.cog
        if cog then
            local own
            local function Near()
                if own then return end
                own = true
                cog:SetPoint("RIGHT", -PAINTED_COG, 0)
                own = false
            end
            hooksecurefunc(cog, "SetPoint", Near)
            Near()
        end
    end
    return canvas:IsShown()
end

local function PlaceLog()
    local log = map.QuestLog
    if not (log and M.drawer) or (InCombatLockdown() and log:IsProtected()) then return end
    local left, right = map:GetLeft(), map:GetRight()
    if not (API.IsSafeNumber(left) and API.IsSafeNumber(right)) then return end
    local wide = UIParent:GetRight() * UIParent:GetEffectiveScale() / map:GetEffectiveScale()
    local need, story = log:GetWidth() + ASIDE + 8, StoryRoom()
    local side = map:IsMaximized() and "in" or wide - right >= need + story and "right" or left >= need and "left" or "in"
    local foot = side == "in" and Painted() and PAINTED_BAR or 0
    if side == M.side and foot == M.foot then return end
    M.side, M.foot = side, foot
    log:ClearAllPoints()
    if side == "in" then
        log:SetPoint("TOPRIGHT", map, "TOPRIGHT", -INSET - 6, -TOP - 10)
        log:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", -INSET - 6, INSET + 6 + foot)
    elseif side == "right" then
        log:SetPoint("TOPLEFT", map, "TOPRIGHT", ASIDE, -10)
        log:SetPoint("BOTTOMLEFT", map, "BOTTOMRIGHT", ASIDE, 10)
    else
        log:SetPoint("TOPRIGHT", map, "TOPLEFT", -ASIDE, -10)
        log:SetPoint("BOTTOMRIGHT", map, "BOTTOMLEFT", -ASIDE, 10)
    end
    M.drawer:SetShown(side == "in")
    M.shade:SetShown(side ~= "in")
    SeatStory()
end

local function Size()
    if ours then return end
    if Locked() then waiting = true return end
    ours = true
    raw.SetSize(map, Wanted(map:IsMaximized()))
    ours = false
    local area = map.ScrollContainer
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", map, "TOPLEFT", INSET, -TOP)
    area:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", -INSET, INSET)
    PlaceLog()
    PlaceTitle()
end

local function Again()
    if InCombatLockdown() then waiting = true return end
    waiting = false
    local w, h = map:GetSize()
    Size()
    local w2, h2 = map:GetSize()
    if math.abs(w - w2) < 0.5 and math.abs(h - h2) < 0.5 and not stale then return end
    stale = not map:IsShown()
    if stale or pad then return end
    spoiled = true
    securecallfunction(map.OnFrameSizeChanged, map)
end

PlaceTitle = function()
    local title, nav, options = M.title, map.NavBar, map.WorldMapTrackingOptionsButton
    if not title then return end
    title:SetShown(not pad)
    if pad then return end
    local list = nav.navList or {}
    local last, before = list[#list], list[#list - 1]
    title:SetWidth(0)
    local wide, left = title:GetStringWidth(), map:GetLeft()
    local stop = (M.titanButton or map.SidePanelToggle or options or map.BorderFrame.CloseButton):GetLeft()
    local arrow = last and last.MenuArrowButton
    arrow = arrow and arrow:IsShown() and arrow or nil
    local x = (map:GetWidth() - wide) / 2
    if API.IsSafeNumber(left) and API.IsSafeNumber(stop) then
        local path = before and before:IsShown() and before:GetRight()
        path = API.IsSafeNumber(path) and path - left + GAP or INSET + GAP
        local most = stop - left - GAP - (arrow and 24 or 0)
        x = math.max(path, math.min(x, most - wide))
        if x + wide > most then
            wide = math.max(20, most - x)
            title:SetWidth(wide)
        end
    end
    title:ClearAllPoints()
    title:SetPoint("LEFT", map, "TOPLEFT", x, -MID)
    if arrow then
        arrow:ClearAllPoints()
        arrow:SetPoint("LEFT", map, "TOPLEFT", x + wide + 2, -MID)
    end
end

local function Place()
    local border, nav = map.BorderFrame, map.NavBar
    border.CloseButton:ClearAllPoints()
    border.CloseButton:SetPoint("RIGHT", map, "TOPRIGHT", -INSET - 6, -MID)
    nav:ClearAllPoints()
    nav:SetPoint("TOPLEFT", map, "TOPLEFT", INSET + (pad and PAD_PATH or 4), -MID + 16)
    nav:SetPoint("BOTTOMRIGHT", map, "TOPRIGHT", pad and -PAD_END or (titan and -270 or -206) - SLACK, -MID - 16)
    local options = map.WorldMapTrackingOptionsButton
    if options then
        options:ClearAllPoints()
        options:SetPoint("RIGHT", map, "TOPRIGHT", -INSET - (pad and 8 or titan and 84 or 58), -MID)
        options:SetFrameLevel(front)
    end
    Fade(map.GamepadMapDropShadow, map.GamepadMapTrimTexture)
    PlaceTitle()
end

local function Column()
    local lib = LibStub and LibStub("Krowi_WorldMapButtons-1.4", true)
    if lib and lib.SetOffsets then
        lib.AnchorPoint = "TOPLEFT"
        lib:SetOffsets(8, -8)
        if lib.Buttons then lib.SetPoints() end
    end
    local pin = map.WorldMapTrackingPinButton
    if pin and not (lib and lib.Buttons) then
        pin:ClearAllPoints()
        pin:SetPoint("TOPLEFT", map, "TOPLEFT", INSET + 8, -TOP - 8)
    end
    for _, f in ipairs(map.overlayFrames or {}) do
        if f.RefreshMenu then
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", map, "TOPLEFT", INSET + 48, -TOP - 10)
        end
    end
end

local function BuildFrame()
    local back = CreateFrame("Frame", nil, map)
    back:SetAllPoints(map)
    back:SetFrameLevel(map:GetFrameLevel())
    local fill = back:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(back)
    fill:SetColorTexture(DARK[1], DARK[2], DARK[3], 1)
    local shadow = CreateFrame("Frame", nil, map, "BackdropTemplate")
    shadow:SetPoint("TOPLEFT", map, "TOPLEFT", -20, 18)
    shadow:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", 20, -24)
    shadow:SetFrameLevel(map:GetFrameLevel())
    shadow:SetBackdrop({ edgeFile = C.WINDOW_SHADOW, edgeSize = 36 })

    local strip = CreateFrame("Frame", nil, map)
    strip:SetFrameStrata("HIGH")
    strip:SetFrameLevel(1)
    strip:SetPoint("TOPLEFT", map, "TOPLEFT", INSET - 1, 1 - INSET)
    strip:SetPoint("TOPRIGHT", map, "TOPRIGHT", 1 - INSET, 1 - INSET)
    strip:SetHeight(STRIP + 1)
    local dark = strip:CreateTexture(nil, "BACKGROUND")
    dark:SetAllPoints(strip)
    dark:SetColorTexture(DARK[1], DARK[2], DARK[3], 1)
    local gold = C.Color("title")
    local faint, full = CreateColor(gold[1], gold[2], gold[3], 0.15), CreateColor(gold[1], gold[2], gold[3], 0.8)
    for i = 1, 2 do
        local line = strip:CreateTexture(nil, "ARTWORK")
        line:SetPoint(i == 1 and "BOTTOMLEFT" or "BOTTOMRIGHT", strip)
        line:SetPoint(i == 1 and "BOTTOMRIGHT" or "BOTTOMLEFT", strip, "BOTTOM")
        line:SetHeight(1)
        line:SetTexture("Interface\\Buttons\\WHITE8X8")
        line:SetGradient("HORIZONTAL", i == 1 and faint or full, i == 1 and full or faint)
    end

    local rim = CreateFrame("Frame", nil, map)
    rim:SetFrameStrata("HIGH")
    rim:SetFrameLevel(2)
    rim:SetAllPoints(map)
    local c = C.Art("line") or { 0.52, 0.38, 0.25 }
    Lines(rim, 0, 1, 0.07, 0.045, 0.03)
    Lines(rim, 1, 2, c[1], c[2], c[3])
    Lines(rim, 3, 1, 0.07, 0.045, 0.03)
    for _, at in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local t = rim:CreateTexture(nil, "OVERLAY")
        t:SetTexture(Mark("corner"))
        t:SetVertexColor(math.min(1, c[1] * 1.65), math.min(1, c[2] * 1.65), math.min(1, c[3] * 1.65))
        t:SetSize(CORNER, CORNER)
        t:SetPoint("CENTER", rim, at, at:find("LEFT") and 2 or -2, at:find("TOP") and -2 or 2)
    end
    M.rim, M.strip, M.back = rim, strip, back
end

local function StripFrame()
    local b = map.BorderFrame
    Fade(b.NineSlice, b.PortraitContainer, b.TitleContainer, b.Bg, b.TopTileStreaks, b.InsetBorderTop)
    if b.Tutorial then
        b.Tutorial:SetAlpha(0)
        b.Tutorial:EnableMouse(false)
    end
    Glyph(b.CloseButton, "close")
    local size = b.MaximizeMinimizeFrame
    if size and size.MaximizeButton then Glyph(size.MaximizeButton, "big") end
    if size and size.MinimizeButton then Glyph(size.MinimizeButton, "small") end
    local filter = map.WorldMapTrackingOptionsButton
    if filter then
        Glyph(filter, "filter")
        local n = filter.FilterCounter
        if n then
            n:SetScale(0.8)
            n:ClearAllPoints()
            n:SetPoint("CENTER", filter, "CENTER", 15, 9)
        end
    end
end

local function NavButton(b)
    if b.__gonkMap then return b.__gonkMap end
    FadeTextures(b)
    local own = {}
    b.__gonkMap = own
    own.next = b:CreateTexture(nil, "OVERLAY", nil, 7)
    own.next:SetTexture(Mark("next"))
    own.next:SetSize(10, 10)
    own.next:SetPoint("LEFT", b, "LEFT", 5, 0)
    local c = C.Color("muted")
    own.next:SetVertexColor(c[1], c[2], c[3])
    own.next:Hide()
    local arrow = b.MenuArrowButton
    if arrow then own.arrow = { arrow:GetPoint(1) } end
    b:HookScript("OnEnter", function() C.Paint(b.text, "title") end)
    b:HookScript("OnLeave", function() C.Paint(b.text, own.role or "text") end)
    return own
end

local function PaintNav(bar)
    if bar ~= map.NavBar then return end
    local list = bar.navList or {}
    for i, b in ipairs(list) do
        local own, last = NavButton(b), i == #list
        local apart = last and not pad
        own.role = last and "title" or "text"
        own.next:SetShown(i > 1 and not apart)
        b.text:SetAlpha(apart and 0 or 1)
        if not apart then
            C.Paint(b.text, own.role)
            if own.arrow and own.arrow[1] then
                b.MenuArrowButton:ClearAllPoints()
                b.MenuArrowButton:SetPoint(unpack(own.arrow))
            end
        end
        local at, rel, to = b:GetPoint(1)
        if rel and rel ~= bar then
            local spare = 0
            local arrow = rel.MenuArrowButton
            if rel ~= bar.overflowButton and rel.text and not (arrow and arrow:IsShown()) then
                local edge, stop = rel:GetRight(), rel.text:GetRight()
                if API.IsSafeNumber(edge) and API.IsSafeNumber(stop) then spare = math.max(0, edge - stop - 6) end
            end
            rel:SetHitRectInsets(0, spare, 0, 0)
            b:SetPoint(at, rel, to, -spare, 0)
        end
    end
    local now = list[#list]
    M.title:SetText(now and now.text:GetText() or "")
    PlaceTitle()
end

local function PlaceBumpers()
    local nav = map.NavBar
    local list = nav.navList or {}
    local before, after = nav.GamepadPreviousAreaIcon, nav.GamepadNextAreaIcon
    if not (pad and before and after and list[1]) then return end
    before:ClearAllPoints()
    before:SetPoint("RIGHT", list[1], "LEFT", -2, 0)
    after:ClearAllPoints()
    after:SetPoint("LEFT", list[#list], "RIGHT", 4, 0)
end

local function BuildNav()
    local nav = map.NavBar
    FadeTextures(nav)
    Fade(nav.overlay)
    nav:SetFrameStrata("HIGH")
    nav:SetFrameLevel(front)
    M.title = Label(M.strip, 17, "title")
    local more = nav.overflowButton
    if more then
        local own = NavButton(more)
        own.next:ClearAllPoints()
        own.next:SetPoint("CENTER")
        own.next:SetTexture(Mark("back"))
        own.next:SetSize(13, 13)
        own.next:Show()
        if more.text then more.text:SetAlpha(0) end
    end
    PaintNav(nav)
    hooksecurefunc("NavBar_CheckLength", PaintNav)
    if map.UpdateNavBarGamepadIconAnchors then hooksecurefunc(map, "UpdateNavBarGamepadIconAnchors", PlaceBumpers) end
end

local function BuildToggle()
    local t = map.SidePanelToggle
    if not t then return end
    t:SetFrameStrata("HIGH")
    t:SetFrameLevel(front)
    local wide = 0
    for k, text in pairs({ OpenButton = "Show quests", CloseButton = "Hide quests" }) do
        local b = t[k]
        FadeTextures(b)
        b:ClearAllPoints()
        b:SetAllPoints(t)
        b.gonkText = Label(b, 13, "text")
        b.gonkText:SetPoint("CENTER")
        b.gonkText:SetText(text)
        b:HookScript("OnEnter", function() C.Paint(b.gonkText, "title") end)
        b:HookScript("OnLeave", function() C.Paint(b.gonkText, "text") end)
        wide = math.max(wide, b.gonkText:GetStringWidth() or 0)
    end
    t:SetSize(math.min(100, math.ceil(wide) + 8), ROW_H)
    t:ClearAllPoints()
    t:SetPoint("RIGHT", map, "TOPRIGHT", -INSET - (titan and 120 or 94), -MID)
end

local function BuildDrawer()
    local log = map.QuestLog
    if not log then return end
    local shade = CreateFrame("Frame", nil, log)
    shade:SetFrameLevel(log:GetFrameLevel())
    shade:SetPoint("TOPLEFT", log, "TOPLEFT", -36, 36)
    shade:SetPoint("BOTTOMRIGHT", log, "BOTTOMRIGHT", 36, -36)
    for i = 1, 2 do
        local t = shade:CreateTexture(nil, "BACKGROUND", nil, i - 8)
        t:SetTexture(SHADE)
        t:SetTextureSliceMargins(48, 48, 48, 48)
        t:SetAllPoints(shade)
        t:SetAlpha(i == 1 and 1 or 0.6)
    end
    M.shade = shade
    local box = CreateFrame("Frame", nil, log)
    box:SetFrameLevel(log:GetFrameLevel())
    box:SetPoint("TOPLEFT", log, "TOPLEFT", -8, 6)
    box:SetPoint("BOTTOMRIGHT", log, "BOTTOMRIGHT", 2, -2)
    local fill = box:CreateTexture(nil, "BACKGROUND", nil, -8)
    fill:SetAllPoints(box)
    fill:SetColorTexture(DARK[1], DARK[2], DARK[3], 0.92)
    local c = C.Art("line") or { 0.52, 0.38, 0.25 }
    Lines(box, 0, 1, c[1], c[2], c[3])
    M.drawer = box
    ns.MapQuests.Build(log, box, Art, Mark)
end

local function CoordsPanel()
    for _, f in ipairs(map.overlayFrames or {}) do
        if f.PlayerCoords and f.CursorCoords then return f end
    end
end

local function Pair(x, y)
    if API.IsSafeNumber(x) and API.IsSafeNumber(y) then return ("%.1f, %.1f"):format(x * 100, y * 100) end
end

local function PlayerAt()
    local id = map:GetMapID()
    local at = id and C_Map.GetPlayerMapPosition(id, "player")
    if at then return Pair(at:GetXY()) end
end

local function CursorAt()
    local area, page = map.ScrollContainer, map.ScrollContainer.Child
    if not (page and area:IsMouseOver()) then return end
    if map.QuestLog and map.QuestLog:IsShown() and map.QuestLog:IsMouseOver() then return end
    local left, bottom, w, h = page:GetRect()
    if not (API.IsSafeNumber(left) and API.IsSafeNumber(w) and API.IsSafeNumber(h) and w > 0 and h > 0) then return end
    local x, y = GetCursorPosition()
    local k = page:GetEffectiveScale()
    x, y = (x / k - left) / w, 1 - (y / k - bottom) / h
    if x >= 0 and x <= 1 and y >= 0 and y <= 1 then return Pair(x, y) end
end

local function BuildCoords()
    local panel = CoordsPanel()
    if panel then panel:SetAlpha(0) end
    local f = CreateFrame("Frame", nil, map)
    f:SetFrameStrata("HIGH")
    f:SetFrameLevel(6)
    f:SetHeight(22)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    bg:SetColorTexture(0, 0, 0, 0.6)
    f.text = Label(f, 12, "text")
    f.text:SetPoint("LEFT", f, "LEFT", 9, 0)
    M.coords = f
    local rest, beside = 0, nil
    local driver = CreateFrame("Frame", nil, map)
    driver:SetScript("OnUpdate", function(_, elapsed)
        rest = rest - elapsed
        if rest > 0 then return end
        rest = EVERY
        PlaceLog()
        if panel and panel:GetAlpha() > 0 then panel:SetAlpha(0) end
        if Painted() then f:Hide() return end
        local me, cursor = PlayerAt(), CursorAt()
        if not (me or cursor) then f:Hide() return end
        local text = (me and "Player " .. me or "") .. (me and cursor and "    " or "") .. (cursor and "Cursor " .. cursor or "")
        if f.last ~= text then
            f.last = text
            f.text:SetText(text)
            f:SetWidth(f.text:GetStringWidth() + 18)
        end
        local rel
        if panel then rel = select(2, panel:GetPoint(1)) end
        if rel == map or rel == map.ScrollContainer then rel = nil end
        if beside ~= (rel or map) then
            beside = rel or map
            f:ClearAllPoints()
            if rel then
                f:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 6)
            else
                f:SetPoint("BOTTOMLEFT", map, "BOTTOMLEFT", INSET + 8, INSET + 8)
            end
        end
        f:Show()
    end)
end

local function ShowGrip()
    if M.grip then M.grip:SetShown(not pad and not map:IsMaximized() and (not M.titanGrip or M.titanGrip:IsShown())) end
end

local function BuildGrip()
    local g = CreateFrame("Button", nil, map)
    g:SetFrameStrata("HIGH")
    g:SetFrameLevel(front + 20)
    g:SetSize(20, 20)
    g:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", -2, 2)
    for _, layer in ipairs({ "ARTWORK", "HIGHLIGHT" }) do
        local t = g:CreateTexture(nil, layer)
        t:SetAllPoints(g)
        t:SetTexture(ns.Icons.grip)
        if layer == "HIGHLIGHT" then
            t:SetBlendMode("ADD")
            t:SetAlpha(0.4)
        end
    end
    local x0, y0, h0, moved
    local function Stop()
        if not x0 then return end
        x0 = nil
        g:SetScript("OnUpdate", nil)
        if moved then
            stale = true
            Again()
        end
    end
    local function Pull()
        if not IsMouseButtonDown("LeftButton") or InCombatLockdown() then return Stop() end
        local x, y = GetCursorPosition()
        local k = map:GetEffectiveScale()
        local wide, tall = (x - x0) / k / RATIO, (y0 - y) / k
        local step = math.abs(wide) > math.abs(tall) and wide or tall
        if math.abs(step) < 2 and not moved then return end
        moved = true
        local room = (UIParent:GetRight() * UIParent:GetEffectiveScale() / k - map:GetLeft() - 2 * INSET) / RATIO + TOP + INSET
        M.db.profile.height = math.floor(math.max(SHORT, math.min(h0 + step, room)) + 0.5)
        Size()
    end
    g:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or InCombatLockdown() then return end
        GameTooltip:Hide()
        x0, y0 = GetCursorPosition()
        h0, moved = map:GetHeight(), false
        g:SetScript("OnUpdate", Pull)
    end)
    g:SetScript("OnMouseUp", Stop)
    g:SetScript("OnHide", Stop)
    g:SetScript("OnDoubleClick", function()
        if InCombatLockdown() then return end
        M.db.profile.height = nil
        stale = true
        Again()
    end)
    g:SetScript("OnEnter", function()
        GameTooltip:SetOwner(g, "ANCHOR_TOPLEFT")
        GameTooltip:SetText("Drag to resize the map")
        GameTooltip:AddLine("Double-click for the usual size", 1, 1, 1)
        GameTooltip:Show()
    end)
    g:SetScript("OnLeave", function() GameTooltip:Hide() end)
    M.grip = g
    ShowGrip()
end

local function MoveTitan()
    local area = map.ScrollContainer
    for _, f in ipairs({ map:GetChildren() }) do
        if f:GetObjectType() == "Button" and f ~= map.SidePanelToggle and f ~= M.grip then
            local at, rel, to, x, y = f:GetPoint(1)
            if at == "TOPRIGHT" and rel == area and to == "TOPRIGHT" and x == -6 and y == -6 then
                f:ClearAllPoints()
                f:SetPoint("RIGHT", map.SidePanelToggle or map.BorderFrame.CloseButton, "LEFT", -8, 0)
                f:SetFrameLevel(front)
                M.titanButton = f
                PlaceTitle()
            elseif not M.titanGrip and rel == map and (at == "BOTTOMRIGHT" or at == "BOTTOMLEFT") and to == at then
                f:SetAlpha(0)
                f:EnableMouse(false)
                f:HookScript("OnShow", ShowGrip)
                f:HookScript("OnHide", ShowGrip)
                M.titanGrip = f
            end
        end
    end
    ShowGrip()
end

local function Ready(f)
    return f and f.ScrollContainer and f.NavBar and f.BorderFrame and f.BorderFrame.CloseButton and f.OnFrameSizeChanged
end

local function Dress()
    Place()
    PaintNav(map.NavBar)
    PlaceBumpers()
    ShowGrip()
    ns.MapQuests.SetPad(pad)
end

local function WatchPad()
    if not ns.Pad then return end
    local told
    ns.Pad.OnChange(function()
        local now = Native()
        if now == pad then return end
        pad = now
        Dress()
        if not now or not spoiled or told then return end
        told = true
        ns:Print("Type /reload so the map works with your controller.")
    end)
end

M.OnEnable = function()
    if map or not Ready(_G.WorldMapFrame) then return end
    pad = Native()
    map = _G.WorldMapFrame
    raw = getmetatable(map).__index
    titan = ns:IsAddOnEnabled("Titanview")
    front = (map.BorderFrame.TitleContainer or map.BorderFrame):GetFrameLevel() + 5

    StripFrame()
    BuildFrame()
    BuildNav()
    BuildToggle()
    BuildDrawer()
    BuildCoords()
    BuildGrip()
    Dress()
    Column()
    WatchPad()

    hooksecurefunc(map, "SetSize", Size)
    hooksecurefunc(map, "SetWidth", Size)
    hooksecurefunc(map, "SynchronizeDisplayState", function()
        Place()
        ShowGrip()
    end)
    map:HookScript("OnShow", function()
        Column()
        if titan then MoveTitan() end
        if waiting or stale then Again() end
        PlaceLog()
    end)
    Size()

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do ev:RegisterEvent(e) end
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_ENABLED" then
            ns.MapQuests.SetPad(pad)
            if not waiting then return end
        end
        Again()
    end)
end
