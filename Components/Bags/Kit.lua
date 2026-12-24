local Addon, ns = ...

local C = ns.Canvas
local Pad = ns.Pad
local Kit = {
    PAD = 22, STRIP = 52, STRIP_Y = 44, MEDAL = 72,
    CELL = 40, GAP = 4, COLS = 11, TITLE = 20,
    RED = { 1, 0.36, 0.30 },
    windows = {},
}
Kit.GRID_W = Kit.COLS * (Kit.CELL + Kit.GAP) - Kit.GAP
ns.WindowKit = Kit

local PAD, STRIP, STRIP_Y, MEDAL = Kit.PAD, Kit.STRIP, Kit.STRIP_Y, Kit.MEDAL
local PATH = "Interface\\AddOns\\" .. Addon .. "\\Media\\"
local HEX_GROW = 1.16
local QUALITY = C.QUALITY
local SkinFile = C.SkinTga

local function Text(parent, size, role, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, size)
    C.Paint(fs, role or "text")
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function EdgeColor(edge, quality)
    local q = QUALITY[quality or 1]
    if q and (quality or 1) > 1 then edge:SetVertexColor(q[1], q[2], q[3], 1) else edge:SetVertexColor(0.035, 0.037, 0.045, 1) end
end

local function ArtButton(parent, widget, w, h)
    local art = (ns.GetConfig("OptionsArt") or {})[widget] or {}
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    if w > h * 2 then
        C.Long(b, b, widget, "shadow_outer", "BACKGROUND")
        C.Long(b, b, widget, "base", "ARTWORK")
        local hl = C.Long(b, b, widget, "hover_add", "HIGHLIGHT")
        if hl then hl:SetBlendMode("ADD") end
        return b
    end
    for _, l in ipairs({ { "base", "ARTWORK" }, { "hover_add", "HIGHLIGHT" } }) do
        local e = art[l[1]]
        local t = b:CreateTexture(nil, l[2])
        t:SetTexture(C.SkinFile("options\\" .. widget .. "_" .. l[1] .. ".tga"))
        if e then t:SetTexCoord(e.l, e.r, e.t, e.b) end
        t:SetAllPoints(b)
        if l[1] == "hover_add" then t:SetBlendMode("ADD") end
    end
    return b
end

local function Inset(parent, edge)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetBackdrop({
        bgFile = SkinFile("inset_bg"), edgeFile = SkinFile("inset_border"),
        tile = true, tileSize = 128, edgeSize = edge,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    return f
end

local function Strip(win)
    local s = Inset(win, 16)
    s:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", PAD, STRIP_Y)
    s:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -PAD, STRIP_Y)
    s:SetHeight(STRIP)
    return s
end

local function Medal(win, strip, art)
    art = art and C.HexIcons() and ns.Icons.Hex[art]
    local b = CreateFrame("Button", nil, win)
    b:SetSize(MEDAL, MEDAL)
    b:SetPoint("CENTER", strip, "CENTER")
    b:SetFrameLevel(strip:GetFrameLevel() + 10)
    local ring = b:CreateTexture(nil, "ARTWORK", nil, 0)
    ring:SetAllPoints(b)
    if art then
        ring:ClearAllPoints()
        ring:SetPoint("CENTER")
        ring:SetSize(MEDAL * HEX_GROW, MEDAL * HEX_GROW)
        ring:SetTexture(art)
    else
        C.ApplyTexture(ring, "skin/06_circular_medallion")
    end
    C.IconShadow(b, ring, "BACKGROUND", nil, not art)
    local side = MEDAL * 0.7
    local mask = b:CreateMaskTexture()
    mask:SetTexture(PATH .. "Masks\\circle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize(side, side)
    mask:SetPoint("CENTER")
    b.icon = b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.icon:SetSize(side, side)
    b.icon:SetPoint("CENTER")
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.icon:AddMaskTexture(mask)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetSize(side, side)
    hl:SetPoint("CENTER")
    hl:SetColorTexture(0.85, 0.90, 1, 0.16)
    hl:AddMaskTexture(mask)
    b.face = b.icon
    if art then
        b.face = ring
        b.icon:Hide()
        hl:RemoveMaskTexture(mask)
        hl:SetTexture(art)
        hl:SetVertexColor(1, 1, 1, 0.25)
        hl:SetBlendMode("ADD")
        hl:SetSize(MEDAL * HEX_GROW, MEDAL * HEX_GROW)
    end
    b.label = Text(b, 13, "title", "CENTER")
    b.label:SetPoint("TOP", b, "BOTTOM", 0, -1)
    return b
end

local function Header(F, name, texture, moved, search)
    local head = CreateFrame("Frame", nil, F)
    head:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -14)
    head:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PAD, -14)
    head:SetHeight(48)
    head:EnableMouse(true)
    if Pad then Pad.Pass(head) end
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() F:StartMoving() end)
    head:SetScript("OnDragStop", function()
        F:StopMovingOrSizing()
        moved({ "BOTTOMLEFT", "BOTTOMLEFT", F:GetLeft(), F:GetBottom() })
    end)
    local orb = head:CreateTexture(nil, "ARTWORK")
    orb:SetSize(46, 46)
    orb:SetPoint("LEFT", head, "LEFT", 8, -3)
    C.ApplyTexture(orb, "skin/06_circular_medallion")
    local icon = head:CreateTexture(nil, "OVERLAY")
    icon:SetSize(33, 33)
    icon:SetPoint("CENTER", orb, "CENTER")
    icon:SetTexture(texture)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = head:CreateMaskTexture()
    mask:SetTexture(PATH .. "Masks\\circle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    local title = Text(head, 18, "title")
    title:SetPoint("BOTTOMLEFT", orb, "RIGHT", 12, 0)
    title:SetText(name)
    F.head, F.icon, F.title = head, icon, title
    F.free = Text(head, 12, "sub")
    F.free:SetPoint("TOPLEFT", orb, "RIGHT", 12, -3)
    local close = ArtButton(head, "close_button_x", 26, 26)
    close:SetPoint("RIGHT", head, "RIGHT", 2, 0)
    close:SetScript("OnClick", function() F:Hide() end)

    local box = CreateFrame("Frame", nil, head)
    local art = ((ns.GetConfig("OptionsArt") or {}).input_editbox or {}).base
    box:SetSize(36 * (art and art.w / art.h or 5.6), 36)
    C.Long(box, box, "input_editbox", "base", "ARTWORK")
    box:SetPoint("RIGHT", close, "LEFT", -12, 0)
    local edit = CreateFrame("EditBox", nil, box)
    edit:SetPoint("TOPLEFT", box, "TOPLEFT", 16, 0)
    edit:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -14, 0)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(40)
    C.StyleText(edit, 13)
    C.Paint(edit, "text")
    local hint = Text(edit, 13, "muted")
    hint:SetPoint("LEFT", edit, "LEFT", 2, 0)
    hint:SetText("Search")
    local function Hint() hint:SetShown(edit:GetText() == "" and not edit:HasFocus()) end
    edit:SetScript("OnTextChanged", function()
        local t = strtrim(edit:GetText() or ""):lower()
        Hint()
        search(t ~= "" and t or nil)
    end)
    edit:SetScript("OnEditFocusGained", Hint)
    edit:SetScript("OnEditFocusLost", Hint)
    edit:SetScript("OnEnterPressed", function() edit:ClearFocus() end)
    edit:SetScript("OnEscapePressed", function() edit:SetText(""); edit:ClearFocus() end)
    F.edit, F.box, F.close = edit, box, close
end

local function Window(name, w, h, free, bare)
    local F = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    F:Hide()
    F:SetSize(w, h)
    F:SetFrameStrata("HIGH")
    F:SetToplevel(not free)
    F:SetFrameLevel(10)
    F:SetClampedToScreen(true)
    F:SetMovable(true)
    F:EnableMouse(not bare)
    if not bare then
        F:SetBackdrop({
            bgFile = SkinFile("window_bg"), edgeFile = SkinFile("window_border"),
            tile = true, tileSize = 192, edgeSize = 30,
            insets = { left = 7, right = 7, top = 7, bottom = 7 },
        })
        local shadow = CreateFrame("Frame", nil, F, "BackdropTemplate")
        shadow:SetPoint("TOPLEFT", F, "TOPLEFT", -20, 18)
        shadow:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", 20, -24)
        shadow:SetBackdrop({ edgeFile = C.WINDOW_SHADOW, edgeSize = 36 })
        shadow:SetFrameLevel(F:GetFrameLevel() - 1)
    end
    if not free then ns.EscClose(F) end
    if Pad then Pad.Window(F) end
    Kit.windows[#Kit.windows + 1] = F
    return F
end

local attic
local function Banish(frame)
    if not attic then
        attic = CreateFrame("Frame", nil, UIParent)
        attic:SetSize(1, 1)
        attic:SetPoint("TOPLEFT", UIParent, "TOPLEFT")
        attic:SetAlpha(0)
        attic:SetScale(0.01)
    end
    frame:SetParent(attic)
end

local function Scroller(win, panel, step)
    local scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -15, 6)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(Kit.GRID_W + 11, 10)
    scroll:SetScrollChild(child)
    local track = CreateFrame("Frame", nil, panel)
    track:SetWidth(6)
    track:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -8, -8)
    track:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)
    local back = track:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(track)
    back:SetColorTexture(0, 0, 0, 0.4)
    local thumb = CreateFrame("Button", nil, track)
    thumb:SetSize(6, 40)
    thumb:SetHitRectInsets(-5, -5, 0, 0)
    local tex = thumb:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(thumb)
    C.PaintLine(tex)
    if Pad then Pad.Ignore(thumb) end
    local at, travel, max = 0, 1, 0
    local function To(v)
        at = math.max(0, math.min(max, v))
        thumb:SetPoint("TOP", track, "TOP", 0, max > 0 and -travel * at / max or 0)
        scroll:SetVerticalScroll(at)
    end
    local function Cursor()
        local _, y = GetCursorPosition()
        return y / thumb:GetEffectiveScale()
    end
    local y0, at0
    local function Stop() thumb:SetScript("OnUpdate", nil) end
    thumb:SetScript("OnMouseDown", function()
        y0, at0 = Cursor(), at
        thumb:SetScript("OnUpdate", function() To(at0 + (y0 - Cursor()) / math.max(1, travel) * max) end)
    end)
    thumb:SetScript("OnMouseUp", Stop)
    thumb:SetScript("OnHide", Stop)
    scroll:SetScript("OnVerticalScroll", function(_, v) if math.abs(v - at) >= 0.5 then To(v) end end)
    win.Wheel = function(delta) To(at - delta * step) end
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(_, delta) win.Wheel(delta) end)
    win.scroll, win.child, win.track, win.thumb = scroll, child, track, thumb
    win.Fit = function(shown, total, seek)
        child:SetHeight(math.max(shown, total))
        max = math.max(0, total - shown)
        local h = shown - 4
        local t = math.max(30, h * shown / math.max(shown, total))
        travel = h - t
        thumb:SetHeight(t)
        track:SetShown(max > 0)
        if seek and (seek < at or seek + Kit.TITLE + Kit.CELL > at + shown) then at = seek - 4 end
        To(at)
    end
    win.Top = function() at = 0 end
end

local function NavTab(parent, w, h, text, click)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.on = C.Long(b, b, "sidebar_nav_active", "base", "ARTWORK")
    b.off = C.Long(b, b, "sidebar_nav_inactive", "base", "ARTWORK")
    b.text = Text(b, 13, "text", "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText(text)
    b:SetScript("OnClick", click)
    return b
end

local function Say(text)
    if UIErrorsFrame then UIErrorsFrame:AddMessage(text, Kit.RED[1], Kit.RED[2], Kit.RED[3]) end
end

for name, fn in pairs({
    Text = Text, EdgeColor = EdgeColor, ArtButton = ArtButton, Inset = Inset,
    Strip = Strip, Medal = Medal, Header = Header, Window = Window,
    Banish = Banish, Scroller = Scroller, NavTab = NavTab, Say = Say,
}) do Kit[name] = fn end
