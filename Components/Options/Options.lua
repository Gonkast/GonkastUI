local Addon, ns = ...

local M = ns:NewModule("Options")
M.label = "Options panel"
M.defaults = { profile = { point = false } }

local C = ns.Canvas

local W, H = 1000, 710
local SIDE_W = 210
local PAD = 22
local K = 0.55

local function Art() return ns.GetConfig("OptionsArt") or {} end

local function ArtTex(parent, widget, layer, drawLayer, sub)
    local info = Art()[widget]
    local e = info and info[layer]
    local tex = parent:CreateTexture(nil, drawLayer or "ARTWORK", nil, sub or 0)
    tex:SetTexture(C.SkinFile("options\\" .. widget .. "_" .. layer .. ".tga"))
    if e then
        tex:SetTexCoord(e.l, e.r, e.t, e.b)
        return tex, e.w * K, e.h * K, e
    end
    return tex, 32, 32
end

local function Fit(tex, region, widget, layer)
    local A = Art()[widget]
    local base, e = A and A.base, A and A[layer]
    if not (base and e) then tex:SetAllPoints(region) return end
    local texW = base.w / (base.r - base.l)
    local texH = base.h / (base.b - base.t)
    local function Place()
        local w, h = region:GetWidth(), region:GetHeight()
        if not (w and w > 0 and h and h > 0) then return end
        local sx, sy = w / base.w, h / base.h
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", region, "TOPLEFT", (e.l - base.l) * texW * sx, -(e.t - base.t) * texH * sy)
        tex:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", (e.r - base.r) * texW * sx, -(e.b - base.b) * texH * sy)
    end
    tex:SetAllPoints(region)
    region:HookScript("OnSizeChanged", Place)
    Place()
end

local GLOW = { 1, 0.78, 0.35 }

local function Text(parent, size, role, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    C.StyleText(fs, size)
    C.Paint(fs, role or "text")
    return fs
end

local function SkinFile(name)
    return C.SkinFile(name .. ".tga")
end

local function Inset(parent)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetBackdrop({
        bgFile = SkinFile("inset_bg"), edgeFile = SkinFile("inset_border"),
        tile = true, tileSize = 128, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    return f
end

local function MoldingH(parent, y, x0, x1)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetHeight(12)
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", x0 or 0, -y)
    t:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -(x1 or 0), -y)
    t:SetTexture(SkinFile("divider_h"), "REPEAT", "CLAMP")
    t:SetHorizTile(true)
    return t
end

local function MoldingV(parent, x, y0, y1)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetWidth(12)
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y0)
    t:SetPoint("BOTTOMLEFT", parent, "TOPLEFT", x, -y1)
    t:SetTexture(SkinFile("divider_v"), "CLAMP", "REPEAT")
    t:SetVertTile(true)
    return t
end

local function SkinButton(btn, widget, w, h)
    local base = ArtTex(btn, widget, "base", "ARTWORK")
    base:SetAllPoints(btn)
    local shadow = ArtTex(btn, widget, "shadow_outer", "BACKGROUND")
    Fit(shadow, btn, widget, "shadow_outer")
    local hl = ArtTex(btn, widget, "hover_add", "HIGHLIGHT")
    Fit(hl, btn, widget, "hover_add")
    hl:SetBlendMode("ADD")
    local pushed = Art()[widget] and Art()[widget].pushed
    if pushed then
        local p = ArtTex(btn, widget, "pushed", "ARTWORK", 1)
        Fit(p, btn, widget, "pushed")
        p:Hide()
        btn:HookScript("OnMouseDown", function() p:Show() end)
        btn:HookScript("OnMouseUp", function() p:Hide() end)
        btn:HookScript("OnHide", function() p:Hide() end)
    end
    if w then btn:SetSize(w, h) end
    btn.base = base
    return btn
end

local function MarkReload(self)
    self.needsReload = true
    if self.applyBtn and self.applyBtn.glow then self.applyBtn.glow:Show() end
    if self.reloadNote then self.reloadNote:Show() end
end

local INDENT, CONTROL_W = 8, 232
local function Toggle(self, page, label, get, set, needsReload, desc)
    local row = CreateFrame("Frame", nil, page)
    row:SetHeight(desc and 50 or 30)
    if desc then
        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(row)
        bg:SetColorTexture(0, 0, 0, 0.28)
    end
    local btn = CreateFrame("Button", nil, row)
    local on, w, h = ArtTex(btn, "toggle_switch_on", "base", "ARTWORK")
    local off = ArtTex(btn, "toggle_switch_off", "base", "ARTWORK")
    on:SetAllPoints(btn); off:SetAllPoints(btn)
    local hl = ArtTex(btn, "toggle_switch_off", "hover_add", "HIGHLIGHT")
    Fit(hl, btn, "toggle_switch_off", "hover_add"); hl:SetBlendMode("ADD")
    btn:SetSize(w, h)
    btn:SetPoint("LEFT", row, "LEFT", INDENT, 0)
    local fs = Text(row, 14)
    fs:SetPoint("LEFT", btn, "RIGHT", 10, desc and 7 or 0)
    fs:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(label)
    if desc then
        local d = Text(row, 13, "sub")
        d:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
        d:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        d:SetJustifyH("LEFT")
        d:SetText(desc)
    end
    row.Refresh = function()
        local v = get() and true or false
        on:SetShown(v); off:SetShown(not v)
        C.Paint(fs, v and "text" or "sub")
    end
    btn:SetScript("OnClick", function()
        set(not get())
        if needsReload then MarkReload(self) end
        row.Refresh()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    end)
    tinsert(self.controls, row)
    return row
end

local TRACK_H = 30
local FILL_GOLD = { 0.86, 0.62, 0.16 }
local FILL_GREEN = { 0.30, 0.62, 0.18 }

local function Slider(self, page, label, min, max, step, get, set, fmt, needsReload, color)
    local row = CreateFrame("Frame", nil, page)
    row:SetHeight(TRACK_H + 22)
    local te = Art().slider_track and Art().slider_track.base
    local tw = te and math.floor(TRACK_H * te.w / te.h + 0.5) or 240
    local track = CreateFrame("Frame", nil, row)
    track:SetSize(tw, TRACK_H)
    track:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", INDENT, 0)
    local shadow = ArtTex(track, "slider_track", "shadow_outer", "BACKGROUND", -1)
    Fit(shadow, track, "slider_track", "shadow_outer")
    local tex = ArtTex(track, "slider_track", "base", "BACKGROUND", 0)
    tex:SetAllPoints(track)
    local fs = Text(row, 14)
    fs:SetPoint("BOTTOMLEFT", track, "TOPLEFT", 0, 3)
    fs:SetText(label)
    local val = Text(row, 14, "title")
    val:SetPoint("BOTTOMRIGHT", track, "TOPRIGHT", 0, 3)
    local ch = te and te.channel or { 0.077, 0.36, 0.923, 0.65 }
    local s = CreateFrame("Slider", nil, track)
    s:SetOrientation("HORIZONTAL")
    s:SetPoint("TOPLEFT", track, "TOPLEFT", tw * ch[1], 0)
    s:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", -tw * (1 - ch[3]), 0)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(sl, d) sl:SetValue(sl:GetValue() + d * step) end)
    local knob, kw, kh = ArtTex(s, "slider_knob", "base", "OVERLAY", 2)
    local kk = (TRACK_H + 8) / kh
    knob:SetSize(kw * kk, kh * kk)
    s:SetThumbTexture(knob)
    local fill = s:CreateTexture(nil, "ARTWORK", nil, 1)
    fill:SetTexture(C.SkinFile("options\\slider_fill.tga"))
    local c = color or FILL_GOLD
    fill:SetVertexColor(c[1], c[2], c[3])
    fill:SetPoint("LEFT", s, "LEFT", 0, TRACK_H * (0.5 - (ch[2] + ch[4]) / 2))
    fill:SetHeight(TRACK_H * (ch[4] - ch[2]))
    local function UpdateFill()
        local mn, mx = s:GetMinMaxValues()
        local pct = (mx > mn) and ((s:GetValue() - mn) / (mx - mn)) or 0
        pct = math.max(0.01, math.min(1, pct))
        local w = s:GetWidth() or 0
        fill:SetWidth(math.max(1, w * pct))
        fill:SetTexCoord(0, pct, 0, 1)
    end
    s:HookScript("OnSizeChanged", UpdateFill)
    local busy
    local function Show(v)
        val:SetText(fmt and fmt(v) or tostring(v))
    end
    s:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        Show(v)
        UpdateFill()
        if busy then return end
        if get() ~= v then
            set(v)
            if needsReload then MarkReload(self) end
        end
    end)
    row.Refresh = function()
        busy = true
        local v = get()
        s:SetValue(v == min and max or min)
        s:SetValue(v)
        Show(v)
        UpdateFill()
        busy = nil
    end
    s:HookScript("OnShow", function() row.Refresh() end)
    tinsert(self.controls, row)
    return row
end

local function Choice(self, page, label, list, names, get, set, needsReload)
    local row = CreateFrame("Frame", nil, page)
    local fs = Text(row, 14)
    fs:SetPoint("TOPLEFT", row, "TOPLEFT", INDENT, -2)
    fs:SetText(label)
    local dd = "dropdown_box"
    local btn = SkinButton(CreateFrame("Button", nil, row), dd)
    local de = Art()[dd] and Art()[dd].base
    local dw = CONTROL_W
    local dh = de and math.floor(dw * de.h / de.w + 0.5) or 40
    btn:SetSize(dw, dh)
    row:SetHeight(dh + 22)
    btn:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", INDENT, 0)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local val = Text(btn, 14)
    val:SetPoint("LEFT", btn, "LEFT", 16, 0)
    val:SetPoint("RIGHT", btn, "RIGHT", -42, 0)
    val:SetJustifyH("LEFT")
    val:SetWordWrap(false)
    row.Refresh = function()
        local cur = get()
        val:SetText(names[cur] or tostring(cur))
    end
    btn:SetScript("OnClick", function(_, button)
        local cur, n = get(), #list
        local i = 1
        for k, v in ipairs(list) do if v == cur then i = k break end end
        i = (button == "RightButton") and ((i - 2) % n + 1) or (i % n + 1)
        set(list[i])
        if needsReload then MarkReload(self) end
        row.Refresh()
    end)
    btn:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText(label)
        GameTooltip:AddLine("Click: next. Right-click: previous.", 1, 1, 1)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    tinsert(self.controls, row)
    return row
end

local function ActionButton(parent, label, primary, width)
    local widget = primary and "action_btn_primary" or "action_btn_secondary"
    local btn = SkinButton(CreateFrame("Button", nil, parent), widget)
    local e = Art()[widget] and Art()[widget].base
    local w = width or 170
    btn:SetSize(w, e and (w * e.h / e.w) or 30)
    local fs = Text(btn, 14, primary and "title" or "text")
    fs:SetPoint("CENTER", btn, "CENTER", 0, 1)
    fs:SetText(label)
    btn.label = fs
    local glow = ArtTex(btn, widget, "glow", "BACKGROUND", 1)
    Fit(glow, btn, widget, "glow")
    glow:SetVertexColor(GLOW[1], GLOW[2], GLOW[3], 0.8)
    glow:SetBlendMode("ADD")
    glow:Hide()
    btn.glow = glow
    return btn
end

local CW = 600

local function SectionHeader(parent, label, sub)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(CW, sub and 48 or 30)
    local fs = Text(f, 16, "title")
    fs:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    fs:SetText(label)
    if sub then
        local d = Text(f, 13, "sub")
        d:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -4)
        d:SetText(sub)
    end
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    C.PaintLine(line, 0.55)
    f.text = fs
    return f
end

local function Check(self, page, label, get, set, needsReload)
    local row = CreateFrame("Frame", nil, page)
    row:SetHeight(26)
    local btn = CreateFrame("Button", nil, row)
    local on, w, h = ArtTex(btn, "checkbox_checked", "base", "ARTWORK")
    local off = ArtTex(btn, "checkbox_unchecked", "base", "ARTWORK")
    on:SetAllPoints(btn); off:SetAllPoints(btn)
    local hl = ArtTex(btn, "checkbox_unchecked", "hover_add", "HIGHLIGHT")
    Fit(hl, btn, "checkbox_unchecked", "hover_add"); hl:SetBlendMode("ADD")
    local k = 24 / h
    btn:SetSize(w * k, h * k)
    btn:SetPoint("LEFT", row, "LEFT", INDENT, 0)
    local fs = Text(row, 14)
    fs:SetPoint("LEFT", btn, "RIGHT", 10, 0)
    fs:SetText(label)
    row.Refresh = function()
        local v = get() and true or false
        on:SetShown(v); off:SetShown(not v)
    end
    btn:SetScript("OnClick", function()
        set(not get())
        if needsReload then MarkReload(self) end
        row.Refresh()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    end)
    tinsert(self.controls, row)
    return row
end

local function Radio(self, page, label, list, names, get, set, needsReload)
    local row = CreateFrame("Frame", nil, page)
    row:SetHeight(26)
    local fs = Text(row, 14)
    fs:SetPoint("LEFT", row, "LEFT", INDENT, 0)
    fs:SetText(label)
    local prev, opts = fs, {}
    for _, v in ipairs(list) do
        local b = CreateFrame("Button", nil, row)
        local on, w, h = ArtTex(b, "radio_checked", "base", "ARTWORK")
        local off = ArtTex(b, "radio_unchecked", "base", "ARTWORK")
        on:SetAllPoints(b); off:SetAllPoints(b)
        local k = 22 / h
        b:SetSize(w * k, h * k)
        b:SetPoint("LEFT", prev, "RIGHT", prev == fs and 16 or 22, 0)
        local t = Text(row, 14)
        t:SetPoint("LEFT", b, "RIGHT", 6, 0)
        t:SetText(names[v] or v)
        b:SetScript("OnClick", function()
            if get() == v then return end
            set(v)
            if needsReload then MarkReload(self) end
            row.Refresh()
        end)
        opts[#opts + 1] = { v = v, on = on, off = off, text = t }
        prev = t
    end
    row.Refresh = function()
        local cur = get()
        for _, o in ipairs(opts) do
            o.on:SetShown(cur == o.v); o.off:SetShown(cur ~= o.v)
            C.Paint(o.text, cur == o.v and "title" or "text")
        end
    end
    tinsert(self.controls, row)
    return row
end

local function Column(page, x, y, width)
    local col = { x = x, y = y, w = width }
    col.Add = function(row, gap)
        if not row then return end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", page, "TOPLEFT", col.x, -col.y)
        row:SetWidth(col.w)
        col.y = col.y + row:GetHeight() + (gap or 8)
        return row
    end
    return col
end

local function ColumnHead(page, col, label)
    local row = CreateFrame("Frame", nil, page)
    row:SetHeight(24)
    local fs = Text(row, 14, "title")
    fs:SetPoint("LEFT", row, "LEFT", INDENT, 0)
    fs:SetText(label)
    col.Add(row, 6)
end

local function NewHeader(page, col, cw, label, sub)
    local h = SectionHeader(page, label, sub)
    col.y = col.y + 14
    h:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -col.y)
    col.y = col.y + h:GetHeight() + 12
end

local function ModuleToggle(self, page, name, label)
    local m = ns:GetModule(name, true)
    if not m then return end
    return Toggle(self, page, label or m.label or name,
        function() return m.db.profile.enabled ~= false end,
        function(v) m.db.profile.enabled = v end, true)
end

local NAV_GAP = 3
local SECTIONS = {
    { head = "APPEARANCE" },
    { key = "skin", label = "Skin" },
    { key = "look", label = "Look & Text" },
    { key = "layout", label = "Layout & Bars" },
    { head = "HUD PIECES" },
    { key = "unitframes", label = "Unit Frames" },
    { key = "actionbars", label = "Action Bars" },
    { key = "minimap", label = "Minimap & Quests" },
    { key = "tooltips", label = "Chat & Tooltips" },
    { head = "EXPLORE" },
    { key = "explorer", label = "Explorer & Camera" },
    { head = "TOOLS" },
    { key = "test", label = "Test Mode" },
    { key = "profiles", label = "Profiles" },
}

local CARDS = 4

local function BuildLook(self, page, cw)
    local hdr2 = SectionHeader(page, "LOOK & TEXT", "Scale, shadows and text")
    hdr2:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    local top = hdr2:GetHeight() + 12
    local half = math.floor((cw - 40) / 2)
    local left = Column(page, 0, top, half)
    local right = Column(page, half + 40, top, half)
    local p = ns.db.profile
    ColumnHead(page, left, "What is shown")
    local tip = ns:GetModule("Tooltip", true)
    if tip then
        left.Add(Toggle(self, page, "Style tooltips",
            function() return tip.db.profile.enabled ~= false end,
            function(v) tip.db.profile.enabled = v end, true,
            "Same frame as the rest of the HUD"), 8)
    end
    left.Add(Toggle(self, page, "Inner shadows",
        function() return p.innerShadow ~= false end, function(v) p.innerShadow = v end, true,
        "Depth inside bars and icons"), 8)
    left.y = left.y + 10
    ColumnHead(page, left, "Size")
    left.Add(Slider(self, page, "HUD scale", 0.6, 1.2, 0.05,
        C.HudScale, C.SetHudScale,
        function(v) return math.floor(v * 100 + 0.5) .. "%" end))
    ColumnHead(page, right, "Shadows")
    right.Add(Slider(self, page, "Intensity", 0, 1, 0.05,
        function() return p.shadowAlpha or 1 end, function(v) p.shadowAlpha = v end,
        function(v) return math.floor(v * 100 + 0.5) .. "%" end, true), 10)
    right.Add(Slider(self, page, "Size", 0, 12, 1,
        function() return C.ShadowSize() end, function(v) p.shadowSize = v end,
        function(v) return math.floor(v + 0.5) .. " px" end, true), 18)
    ColumnHead(page, right, "Text")
    local f = p.font
    local names = {}
    for k, v in pairs(C.FontFaces) do names[k] = (v.name or k):gsub(" %(.*", "") end
    local function live(fn) return function(v) fn(v); C.RestyleAll(); if self.RestyleOwn then self:RestyleOwn() end end end
    local function list(tbl)
        local t = {}
        for k, v in pairs(tbl) do t[k] = (v.name or k):gsub(" %(.*", "") end
        return t
    end
    right.Add(Choice(self, page, "Font", C.FontFaceOrder, names,
        function() return C.FontSettings().face end, live(function(v) f.face = v end)), 12)
    right.Add(Choice(self, page, "Text style", C.FontStyleOrder, list(C.FontStyles),
        function() return C.FontSettings().style end, live(function(v) f.style = v end)), 12)
    right.Add(Choice(self, page, "Text color", C.PaletteOrder, list(C.Palettes),
        function() return C.FontSettings().palette end, live(function(v) f.palette = v end)), 12)
    left.Add(Slider(self, page, "Text size", -2, 4, 1,
        function() return C.FontSettings().size end, live(function(v) f.size = v end),
        function(v) return (v > 0 and "+" or "") .. v end), 12)
    left.Add(Slider(self, page, "Text opacity", 0.6, 1, 0.05,
        function() return C.FontSettings().alpha end, live(function(v) f.alpha = v end),
        function(v) return math.floor(v * 100 + 0.5) .. "%" end))
    MoldingV(page, half + 14, top, math.max(left.y, right.y))
end

local SCHEME = {
    classic = {
        { "target", 0.36, 0.08, 0.28, 0.07 },
        { "you", 0.22, 0.58, 0.22, 0.07 }, { "orb", 0.455, 0.55, 0.09, 0.13 }, { "you", 0.56, 0.58, 0.22, 0.07 },
        { "bar", 0.30, 0.80, 0.40, 0.07 },
    },
    split = {
        { "you", 0.22, 0.58, 0.22, 0.07 }, { "orb", 0.455, 0.55, 0.09, 0.13 }, { "target", 0.56, 0.58, 0.22, 0.07 },
        { "bar", 0.30, 0.80, 0.40, 0.07 },
    },
    corners = {
        { "orb", 0.05, 0.76, 0.09, 0.13 }, { "you", 0.15, 0.79, 0.22, 0.07 },
        { "target", 0.63, 0.11, 0.22, 0.07 }, { "orb", 0.86, 0.08, 0.09, 0.13 },
        { "bar", 0.38, 0.82, 0.30, 0.07 },
    },
    plates = {
        { "target", 0.52, 0.20, 0.22, 0.07 }, { "orb", 0.75, 0.17, 0.09, 0.13 },
        { "mob", 0.14, 0.24, 0.13, 0.045 }, { "mob", 0.33, 0.14, 0.13, 0.045 },
        { "orb", 0.35, 0.56, 0.09, 0.13 }, { "you", 0.45, 0.59, 0.22, 0.07 },
        { "bar", 0.30, 0.82, 0.40, 0.07 },
    },
    paged = { { "medal", 0.16, 0.40, 0.07, 0.16 }, { "row8", 0.25, 0.42, 0.60, 0.12 } },
    stacked = { { "row12", 0.10, 0.22, 0.80, 0.12 }, { "row12", 0.10, 0.42, 0.80, 0.12 }, { "row12", 0.10, 0.62, 0.80, 0.12 } },
    dynamic = {
        { "medal", 0.16, 0.40, 0.07, 0.16 }, { "row8", 0.25, 0.42, 0.60, 0.12 },
        { "shift", 0.10, 0.64, 0.05, 0.08 }, { "ctrl", 0.17, 0.70, 0.05, 0.08 }, { "alt", 0.24, 0.64, 0.05, 0.08 },
    },
    pad = { { "medal", 0.16, 0.40, 0.07, 0.16 }, { "row8", 0.25, 0.42, 0.60, 0.12 } },
}
local SCHEME_COLOR = {
    you = { 0.27, 0.55, 0.18 }, target = { 0.62, 0.16, 0.12 }, orb = { 0.55, 0.42, 0.26 },
    mob = { 0.42, 0.14, 0.11 }, bar = { 0.45, 0.40, 0.32 }, medal = { 0.75, 0.6, 0.3 },
    shift = { 0.42, 0.72, 1 }, ctrl = { 0.45, 1, 0.5 }, alt = { 1, 0.62, 0.25 },
}

local function DrawScheme(area, key)
    for _, it in ipairs(SCHEME[key] or {}) do
        local kind, x, y, w, h = it[1], it[2], it[3], it[4], it[5]
        local n = (kind == "row8" and 8) or (kind == "row12" and 12) or (kind == "bar" and 6) or 1
        local gap = n > 1 and 0.012 or 0
        local bw = (w - gap * (n - 1)) / n
        for i = 1, n do
            local t = area:CreateTexture(nil, "ARTWORK", nil, 1)
            local c = SCHEME_COLOR[kind] or SCHEME_COLOR.bar
            if kind == "orb" or kind == "medal" then
                t:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
                t:SetVertexColor(c[1], c[2], c[3], 1)
            else
                t:SetColorTexture(c[1], c[2], c[3], 0.95)
            end
            local function Place()
                local W, H = area:GetWidth(), area:GetHeight()
                if not (W and W > 0) then return end
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", area, "TOPLEFT", (x + (i - 1) * (bw + gap)) * W, -y * H)
                if kind == "orb" or kind == "medal" then
                    t:SetSize(bw * W, bw * W)
                elseif kind == "row8" or kind == "row12" or kind == "cell" then
                    t:SetSize(bw * W, bw * W)
                else
                    t:SetSize(bw * W, h * H)
                end
            end
            Place()
            area:HookScript("OnSizeChanged", Place)
        end
    end
end

local function ChoiceCards(self, page, y, cw, list, get, set)
    local n = #list
    local gap = n < CARDS and 34 or 12
    local cardW = math.floor((cw - 12 * (CARDS - 1)) / CARDS)
    local e = Art().skin_preview_card_frame and Art().skin_preview_card_frame.base
    local cardH = math.floor(cardW * ((e and e.h / e.w) or 0.7))
    local x0 = math.floor((cw - (n * cardW + (n - 1) * gap)) / 2)
    local hole = (e and e.hole) or { 0.10, 0.145, 0.90, 0.855 }
    local row = CreateFrame("Frame", nil, page)
    local cards = {}
    local tallest = 0
    for i, it in ipairs(list) do
        local card = CreateFrame("Button", nil, page)
        card:SetSize(cardW, cardH)
        card:SetPoint("TOPLEFT", page, "TOPLEFT", x0 + (i - 1) * (cardW + gap), -y)
        local shadow = ArtTex(card, "skin_preview_card_frame", "shadow_outer", "BACKGROUND", -2)
        Fit(shadow, card, "skin_preview_card_frame", "shadow_outer")
        local area = CreateFrame("Frame", nil, card)
        area:SetPoint("TOPLEFT", card, "TOPLEFT", hole[1] * cardW, -hole[2] * cardH)
        area:SetPoint("BOTTOMRIGHT", card, "TOPLEFT", hole[3] * cardW, -hole[4] * cardH)
        DrawScheme(area, it[1])
        local frame = ArtTex(card, "skin_preview_card_frame", "base", "ARTWORK", 2)
        frame:SetAllPoints(card)
        local glow = ArtTex(card, "skin_preview_card_frame", "glow", "OVERLAY", 0)
        Fit(glow, card, "skin_preview_card_frame", "glow")
        glow:SetVertexColor(GLOW[1], GLOW[2], GLOW[3])
        glow:SetBlendMode("ADD")
        local hl = ArtTex(card, "skin_preview_card_frame", "hover_add", "HIGHLIGHT")
        Fit(hl, card, "skin_preview_card_frame", "hover_add")
        hl:SetBlendMode("ADD")
        local name = Text(page, 14)
        name:SetPoint("TOP", card, "BOTTOM", 0, -4)
        name:SetText(it[2])
        local desc = Text(page, 13, "sub")
        desc:SetPoint("TOP", name, "BOTTOM", 0, -3)
        desc:SetWidth(cardW + gap - 8)
        desc:SetJustifyH("CENTER")
        desc:SetWordWrap(true)
        desc:SetText(it[3])
        tallest = math.max(tallest, cardH + 4 + 17 + 3 + 34)
        card:SetScript("OnClick", function()
            if get() == it[1] then return end
            set(it[1])
            MarkReload(self)
            row.Refresh()
        end)
        cards[i] = { v = it[1], glow = glow, name = name }
    end
    row.Refresh = function()
        local cur = get()
        for _, c in ipairs(cards) do
            c.glow:SetShown(cur == c.v)
            C.Paint(c.name, cur == c.v and "title" or "text")
        end
    end
    row.Refresh()
    tinsert(self.controls, row)
    return tallest
end

local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local SKIN_DESC = {
    walnut = "Carved dark wood, slate\nand wine red",
    iron = "Forged black iron\nand cold steel",
    dwarf = "Oak beams, steel fittings\nand green cloth",
    rexxar = "Dark wood, bound bone\nand stitched hide",
}
local SKIN_ICONS = { "Ability_Warrior_SavageBlow", "Spell_Fire_FlameBolt", "Spell_Nature_Rejuvenation", "Spell_Frost_FrostBolt02" }
local ROW_H, ROW_GAP = 106, 8
local HUD_X, HUD_K = 208, 0.44
local SLOT_X, SLOT_W, SLOT_GAP = 408, 36, 4
local MAP_W, MAP_EDGE = 74, 20

local function SkinPiece(area, skin, key, x, y, w, h, sub, shadow)
    local tex = area:CreateTexture(nil, "ARTWORK", nil, sub)
    if not C.ApplyTexture(tex, key, skin) then tex:Hide() return tex end
    tex:SetSize(w, h)
    tex:SetPoint("TOPLEFT", area, "TOPLEFT", x, -y)
    if shadow then C.Shadow(area, tex, key, 1, skin) end
    return tex
end

local function SkinHole(area, skin, key, x, y, w, h)
    local _, _, _, _, _, info = C.Texture(key, skin)
    local hole = info and info.hole or { cx = 0.5, cy = 0.5, r = 0.38 }
    local d = hole.r * w * 2 + 2
    local back = area:CreateTexture(nil, "ARTWORK", nil, 3)
    back:SetSize(d, d)
    back:SetPoint("CENTER", area, "TOPLEFT", x + hole.cx * w, -(y + hole.cy * h))
    back:SetTexture(ROUND)
    back:SetVertexColor(0.05, 0.05, 0.06)
    local mask = area:CreateMaskTexture()
    mask:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(back)
    return back, mask, d
end

local function SkinHud(area, skin)
    local el = (ns.GetConfig("Canvas", skin) or {}).el or {}
    local orb = el["player-portrait-frame"]
    if not orb then return end
    local top = (ROW_H - orb.h * HUD_K) / 2
    local function At(e) return HUD_X + (e.x - orb.x) * HUD_K, top + (e.y - orb.y) * HUD_K, e.w * HUD_K, e.h * HUD_K end
    local _, class = UnitClass("player")
    local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    for _, bar in ipairs({ { "player-health-right", 0.8, cc and { cc.r, cc.g, cc.b } }, { "player-power-right", 0.6 } }) do
        local f, r = el[bar[1] .. "-frame"], el[bar[1] .. "-fill"]
        if f and r and r.track then
            local x, y, w, h = At(f)
            SkinPiece(area, skin, f.tex, x, y, w, h, -1, true)
            local tx, ty, tw, th = At(r.track)
            SkinPiece(area, skin, r.fillTex, tx, ty, tw, th, 0):SetVertexColor(0.12, 0.12, 0.13)
            local fill = SkinPiece(area, skin, r.fillTex, tx, ty, tw * bar[2], th, 1)
            local _, l, rr, t, b = C.Texture(r.fillTex, skin)
            if l then fill:SetTexCoord(l, l + (rr - l) * bar[2], t, b) end
            local c = bar[3] or r.color
            fill:SetVertexColor(c[1], c[2], c[3])
            SkinPiece(area, skin, f.tex .. "_innershadow", x, y, w, h, 2)
        end
    end
    local x, y, w, h = At(orb)
    local hole, mask = SkinHole(area, skin, orb.tex, x, y, w, h)
    local face = area:CreateTexture(nil, "ARTWORK", nil, 4)
    face:SetAllPoints(hole)
    face:AddMaskTexture(mask)
    SkinPiece(area, skin, orb.tex .. "_innershadow", x, y, w, h, 5)
    local function Face() SetPortraitTexture(face, "player") end
    area:SetScript("OnShow", Face)
    Face()
    SkinPiece(area, skin, orb.tex, x, y, w, h, 6, true)
    local faction, badge = UnitFactionGroup("player"), el["player-faction"]
    if badge and (faction == "Alliance" or faction == "Horde") then
        local _, _, _, _, _, info = C.Texture("badges/icon_badges_" .. faction:lower(), skin)
        local bx, by, bw, bh = At(badge)
        local ih = info and bw * info.h / info.w or bh
        SkinPiece(area, skin, "badges/icon_badges_" .. faction:lower(), bx, by + (bh - ih) / 2, bw, ih, 7)
    end
end

local function SkinSlots(area, skin)
    local key = "skin/04_square_frame"
    local _, _, _, _, _, info = C.Texture(key, skin)
    if not info then return end
    local h = SLOT_W * info.h / info.w
    local y = (ROW_H - h) / 2
    local hole = info.rect or { x = 0.16, y = 0.16, w = 0.68, h = 0.68 }
    for i, name in ipairs(SKIN_ICONS) do
        local x = SLOT_X + (i - 1) * (SLOT_W + SLOT_GAP)
        local icon = area:CreateTexture(nil, "ARTWORK", nil, 0)
        icon:SetTexture("Interface\\Icons\\" .. name)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetSize(hole.w * SLOT_W + 2, hole.h * h + 2)
        icon:SetPoint("TOPLEFT", area, "TOPLEFT", x + hole.x * SLOT_W - 1, -(y + hole.y * h - 1))
        SkinPiece(area, skin, key .. "_innershadow", x, y, SLOT_W, h, 1)
        SkinPiece(area, skin, key, x, y, SLOT_W, h, 2, true)
    end
end

local CONTINENTS = { 1415, 13 }
local VIEW = { x = 0.53, y = 0.355, size = 0.38 }
local function WorldArt(area, hole, mask, d)
    for _, id in ipairs(CONTINENTS) do
        local layers = C_Map.GetMapArtLayers(id)
        local layer, tiles = layers and layers[1], C_Map.GetMapArtLayerTextures(id, 1)
        if layer and tiles and tiles[1] then
            local k = d / (VIEW.size * layer.layerHeight)
            local w, h = layer.tileWidth * k, layer.tileHeight * k
            local left, top = d / 2 - VIEW.x * layer.layerWidth * k, d / 2 - VIEW.y * layer.layerHeight * k
            local cols = math.ceil(layer.layerWidth / layer.tileWidth)
            for i, file in ipairs(tiles) do
                local x, y = left + (i - 1) % cols * w, top + math.floor((i - 1) / cols) * h
                if x < d and y < d and x + w > 0 and y + h > 0 then
                    local t = area:CreateTexture(nil, "ARTWORK", nil, 4)
                    t:SetTexture(file, nil, nil, "TRILINEAR")
                    t:SetSize(w, h)
                    t:SetPoint("TOPLEFT", hole, "TOPLEFT", x, -y)
                    t:AddMaskTexture(mask)
                end
            end
            return
        end
    end
end

local function SkinMap(area, skin, cw)
    local key = "skin/11_minimap_ring"
    local _, _, _, _, _, info = C.Texture(key, skin)
    if not info then return end
    local h = MAP_W * info.h / info.w
    local x, y = cw - MAP_EDGE - MAP_W, (ROW_H - h) / 2
    WorldArt(area, SkinHole(area, skin, key, x, y, MAP_W, h))
    SkinPiece(area, skin, key .. "_innershadow", x, y, MAP_W, h, 5)
    SkinPiece(area, skin, key, x, y, MAP_W, h, 6, true)
end

local EDGE_GLOW = { size = 512, corner = 40, straight = 60, k = 0.6 }
local ANCHOR = { { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } }
local IN, OUT = { 0, 1, -1 }, { 1, -1, 0 }
local function EdgeGlow(row)
    local f = CreateFrame("Frame", nil, row)
    f:SetFrameLevel(row:GetFrameLevel() + 2)
    local art = ns.GetConfig("OptionsArt", "walnut").skin_preview_card_frame
    local g, base, E = art.glow, art.base, EDGE_GLOW
    local S, k, c = E.size, E.k, E.corner * E.k
    f:SetPoint("TOPLEFT", row, "TOPLEFT", -(base.l - g.l) * S * k, (base.t - g.t) * S * k)
    f:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", (g.r - base.r) * S * k, -(g.b - base.b) * S * k)
    local cu, su = E.corner / S, E.straight / S
    local X = { { g.l, g.l + cu }, { g.l + cu, g.l + su }, { g.r - cu, g.r } }
    local Y = { { g.t, g.t + cu }, { g.t + cu, g.t + su }, { g.b - cu, g.b } }
    for i = 1, 3 do
        for j = 1, 3 do
            if not (i == 2 and j == 2) then
                local t = f:CreateTexture(nil, "OVERLAY")
                t:SetTexture(C.SkinFile("options\\skin_preview_card_frame_glow.tga", "walnut"))
                t:SetTexCoord(X[i][1], X[i][2], Y[j][1], Y[j][2])
                t:SetVertexColor(GLOW[1], GLOW[2], GLOW[3])
                t:SetBlendMode("ADD")
                t:SetPoint("TOPLEFT", f, ANCHOR[j == 3 and 2 or 1][i == 3 and 2 or 1], IN[i] * c, -IN[j] * c)
                t:SetPoint("BOTTOMRIGHT", f, ANCHOR[j == 1 and 1 or 2][i == 1 and 1 or 2], OUT[i] * c, -OUT[j] * c)
            end
        end
    end
    return f
end

local function SkinRow(page, skin, name, y, cw)
    local row = CreateFrame("Button", nil, page, "BackdropTemplate")
    row:SetSize(cw, ROW_H)
    row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -y)
    row:SetBackdrop({
        bgFile = C.SkinFile("window_bg.tga", skin), edgeFile = C.SkinFile("window_border.tga", skin),
        tile = true, tileSize = 192, edgeSize = 22,
        insets = { left = 5, right = 5, top = 5, bottom = 5 },
    })
    local shadow = CreateFrame("Frame", nil, row, "BackdropTemplate")
    shadow:SetPoint("TOPLEFT", row, "TOPLEFT", -12, 10)
    shadow:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 12, -14)
    shadow:SetBackdrop({ edgeFile = C.WINDOW_SHADOW, edgeSize = 22 })
    shadow:SetFrameLevel(math.max(0, row:GetFrameLevel() - 1))
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -6)
    hl:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 6)
    hl:SetColorTexture(1, 0.9, 0.7, 0.06)
    local area = CreateFrame("Frame", nil, row)
    area:SetAllPoints(row)
    SkinHud(area, skin)
    SkinSlots(area, skin)
    SkinMap(area, skin, cw)
    row.name = Text(area, 18)
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 28, -16)
    row.name:SetText(name)
    local desc = Text(area, 13, "sub")
    desc:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -5)
    desc:SetJustifyH("LEFT")
    desc:SetText(SKIN_DESC[skin] or "")
    row.state = Text(area, 13, "title")
    row.state:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 28, 12)
    row.glow = EdgeGlow(row)
    return row
end

local function BuildSkin(self, page, cw)
    local p = ns.db.profile
    local hdr = SectionHeader(page, "SKIN", "Frames, bars, gems, windows and tooltip. Applied on reload.")
    hdr:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    local y = hdr:GetHeight() + 12
    local rows = {}
    local group = CreateFrame("Frame", nil, page)
    group.Refresh = function()
        local chosen = C.SkinName(p.skin) and p.skin or C.Skins[1][1]
        for key, row in pairs(rows) do
            local on, used = key == chosen, key == C.Skin()
            row.glow:SetShown(on)
            C.Paint(row.name, on and "title" or "text")
            row.state:SetText(used and "In use" or on and "Apply & Reload to use it" or "")
        end
    end
    for i, s in ipairs(C.Skins) do
        local row = SkinRow(page, s[1], s[2], y + (i - 1) * (ROW_H + ROW_GAP), cw)
        row:SetScript("OnClick", function()
            if p.skin == s[1] then return end
            p.skin = s[1]
            MarkReload(self)
            group.Refresh()
        end)
        rows[s[1]] = row
    end
    group.Refresh()
    tinsert(self.controls, group)
end

local function BuildLayout(self, page, cw)
    local p = ns.db.profile
    local hdr = SectionHeader(page, "HUD LAYOUT", "Where your frame and your target go. Applied on reload.")
    hdr:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    local edit = ActionButton(page, "Edit Mode", true, 150)
    edit:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 4)
    edit:SetScript("OnClick", function() ns:SlashCommand("edit") end)
    local y = hdr:GetHeight() + 16
    y = y + ChoiceCards(self, page, y, cw, {
        { "classic", "Classic", "You at the bottom, target on top" },
        { "split", "Split", "Your frame's right side is the target" },
        { "corners", "Corners", "You bottom-left, target top-right; shoulder camera" },
        { "plates", "Nameplates", "Frames on you and on your target; shoulder camera" },
    }, function() return C.Layout() end, function(v) p.layout = v end) + 14
    MoldingH(page, y, 0, 0)
    y = y + 20
    local barsModule = ns:GetModule("ActionBars", true)
    local blocker, _
    if barsModule and barsModule.GetStandDown then _, blocker = barsModule:GetStandDown() end
    local hdr2 = SectionHeader(page, "ACTION BARS", blocker
        and ("Hidden while " .. blocker .. " is on. Turn it off in the game's AddOns list and reload.")
        or "How your action buttons are laid out. Applied on reload.")
    hdr2:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -y)
    y = y + hdr2:GetHeight() + 16
    local bars = {
        { "paged", "Paged", "8 buttons; Alt + mouse wheel changes the page" },
        { "stacked", "Stacked", "3 bars of 12 buttons" },
        { "dynamic", "Dynamic", _G.ConsolePort and "Hold Shift, Ctrl, Alt or LT, LB, RT to show another bar"
            or "Hold Shift, Ctrl or Alt to show another bar" },
    }
    if _G.ConsolePort then bars[4] = { "pad", "Controller", "Like Paged, played with your controller" } end
    ChoiceCards(self, page, y, cw, bars, function() return C.BarMode() end, function(v) p.barMode = v end)
end

local function BuildExplorer(self, page, cw)
    local hdr = SectionHeader(page, "EXPLORER & CAMERA", "A clean screen and a free camera while you explore.")
    hdr:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    local m = ns:GetModule("Fader", true)
    if not m then return end
    local p = m.db.profile
    local half = math.floor((cw - 40) / 2)
    local top = Column(page, 0, hdr:GetHeight() + 12, half)
    local cams = Column(page, half + 40, hdr:GetHeight() + 12, half)
    top.Add(Toggle(self, page, "Explorer Mode",
        function() return m:IsExplorer() end,
        function(v) if m:SetExplorer(v) then MarkReload(self) end end, nil,
        "Hides the parts you choose when you don't need them"), 14)
    local cam = ns:GetModule("Camera", true)
    if cam then
        cams.Add(Toggle(self, page, "Dynamic camera",
            function() return cam.db.profile.on ~= false end,
            function(v)
                if cam:IsEnabled() and cam.SetOn then cam:SetOn(v) else cam.db.profile.on = v end
            end, nil, "Centered, with pitch; follows your layout"), 14)
    end
    local below = math.max(top.y, cams.y)
    local left = Column(page, 0, below, half)
    local right = Column(page, half + 40, below, half)
    local y0 = below
    local function Head(col, label) ColumnHead(page, col, label) end
    Head(left, "What hides")
    for _, it in ipairs({ { "bars", "Action bars" }, { "player", ns.Canvas.Layout() == "split" and "Your frame and target" or "Your frame" }, { "pet", "Pet frame" },
                          { "buffs", ns.Canvas.Layout() == "plates" and "Buffs and debuffs, top right" or "Buffs and debuffs" },
                          ns.Canvas.Layout() == "plates" and { "feet", "Buffs and debuffs at your feet" } or false,
                          { "tracker", "Quest tracker" },
                          { "chat", "Chat (returns on new messages)" }, { "minimap", "Minimap" }, { "micro", "Menu buttons" } }) do
        if it then
            left.Add(Check(self, page, it[2], function() return p.parts[it[1]] ~= false end,
                function(v) p.parts[it[1]] = v; m:Reapply() end), 4)
        end
    end
    left.y = left.y + 10
    Head(left, cam and ns:IsAddOnEnabled("DialogueUI") and "Flying and talking" or "While flying")
    left.Add(Check(self, page, "Stay hidden, even with a target", function() return p.flying ~= false end,
        function(v) p.flying = v; m:Reapply() end), 4)
    if cam and ns:IsAddOnEnabled("DialogueUI") then
        left.Add(Check(self, page, "Conversation camera (DialogueUI)", function() return cam.db.profile.talk ~= false end,
            function(v) cam:SetTalk(v) end), 4)
    end
    Head(right, "What brings it back")
    for _, it in ipairs({ { "combat", "Entering combat" }, { "target", "A target you can attack" }, { "mouseover", "Mouse over a hidden part" },
                          { "dungeons", "Being in a dungeon or raid" }, { "casting", "Casting a spell" },
                          { "power", "Power not full" } }) do
        right.Add(Check(self, page, it[2], function() return p[it[1]] ~= false end, function(v) p[it[1]] = v; m:Reapply() end), 4)
    end
    right.y = right.y + 6
    right.Add(Slider(self, page, "Health below", 0, 1, 0.05,
        function() return p.lowHealth end, function(v) p.lowHealth = v end,
        function(v) return v <= 0 and "Never" or math.floor(v * 100 + 0.5) .. "%" end), 12)
    right.Add(Slider(self, page, "Wait before hiding", 0.5, 5, 0.5,
        function() return p.hold end, function(v) p.hold = v end,
        function(v) return ("%.1f s"):format(v) end), 12)
    right.Add(Slider(self, page, "Opacity when hidden", 0, 0.8, 0.05,
        function() return p.hiddenAlpha end, function(v) p.hiddenAlpha = v end,
        function(v) return math.floor(v * 100 + 0.5) .. "%" end))
    MoldingV(page, half + 14, y0, math.max(left.y, right.y))
end

local function ModulePage(list, extra)
    return function(self, page, cw)
        local hdr = SectionHeader(page, "MODULES")
        hdr:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
        local col = Column(page, 0, hdr:GetHeight() + 12, cw)
        for _, n in ipairs(list) do
            local row = ModuleToggle(self, page, n)
            if row then col.Add(row) end
        end
        if extra then extra(self, page, cw, col) end
    end
end

local function BuildTest(self, page, cw)
    local t = ns:GetModule("TestMode", true)
    local hdr = SectionHeader(page, "TEST MODE", "Shows made-up units to check the interface. Ends on its own when combat starts.")
    hdr:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    local col = Column(page, 0, hdr:GetHeight() + 12, cw)
    if not t then return end
    col.Add(Radio(self, page, "Show", t.SCENES, t.SCENE_NAMES,
        function() return t.scene or "off" end,
        function(v)
            t:SetScene(v)
            if t.scene and self.frame then self.frame:Hide() end
        end))
    NewHeader(page, col, cw, "SITUATIONS")
    for _, o in ipairs(t.OPTIONS) do
        col.Add(Check(self, page, o[2], function() return t.opt[o[1]] end,
            function(v) t.opt[o[1]] = v; t:Update() end), 4)
    end
    local note = Text(page, 13, "sub")
    note:SetPoint("TOPLEFT", page, "TOPLEFT", INDENT, -(col.y + 12))
    note:SetWidth(cw - 12)
    note:SetJustifyH("LEFT")
    note:SetText("Raid: a raid group, the boss target and up to 5 bosses. Arena: three enemies and two teammates.\n"
        .. "Also from chat: /gui test party | boss | raid | arena | off")
end

local BUILDERS = {
    test = BuildTest,
    skin = BuildSkin,
    look = BuildLook,
    layout = BuildLayout,
    explorer = BuildExplorer,
    unitframes = ModulePage({ "UnitFrames", "NamePlates", "Auras" }, function(self, page, cw, col)
        local uf = ns:GetModule("UnitFrames", true)
        local cb = ns:GetModule("CastBar", true)
        if cb then
            NewHeader(page, col, cw, "CAST BAR")
            col.Add(Radio(self, page, "Show casts", { "bar", "health", "off" },
                { bar = "Separate bar", health = "Fill the health bar", off = "Off" },
                function() return cb.db.profile.enabled == false and "off" or cb.db.profile.castStyle end,
                function(v)
                    local was = cb.db.profile.enabled ~= false
                    cb.db.profile.enabled = v ~= "off"
                    if v ~= "off" then
                        if cb:IsEnabled() then cb:SetStyle(v) else cb.db.profile.castStyle = v end
                    end
                    if was ~= (v ~= "off") then MarkReload(self) end
                end))
        end
        local half = math.floor((cw - 40) / 2)
        if uf then
            local function own(key, label)
                return Check(self, page, label, function() return uf.db.profile[key] ~= false end,
                    function(v) uf.db.profile[key] = v and true or false end, true)
            end
            local y = col.y
            col.Add(own("raid", "GonkastUI raid frames"))
            local b = own("arena", "GonkastUI arena frames")
            b:SetPoint("TOPLEFT", page, "TOPLEFT", half + 40, -y)
            b:SetWidth(half)
        end
        col.y = col.y + 14
        local left, right = Column(page, 0, col.y, half), Column(page, half + 40, col.y, half)
        if uf then
            ColumnHead(page, left, "Portrait")
            local function live(key)
                return function(v)
                    uf.db.profile[key] = v
                    if uf.AimPortraits then uf.AimPortraits() end
                end
            end
            left.Add(Slider(self, page, "Face height", -0.3, 0.3, 0.01,
                function() return uf.db.profile.portraitY end, live("portraitY"),
                function(v) return ("%+d"):format(math.floor(v * 100 + 0.5)) end))
            left.Add(Slider(self, page, "Distance", 0.8, 2, 0.05,
                function() return uf.db.profile.portraitZoom end, live("portraitZoom"),
                function(v) return math.floor(v * 100 + 0.5) .. "%" end))
            left.Add(Toggle(self, page, "Shields and incoming heals",
                function() return uf.db.profile.shields ~= false end,
                function(v) if uf:IsEnabled() then uf:SetShields(v) else uf.db.profile.shields = v end end,
                nil, "Over the health bars"))
        end
        local np = ns:GetModule("NamePlates", true)
        if np then
            ColumnHead(page, right, "Nameplates")
            right.Add(Toggle(self, page, "Allies: name only",
                function() return np.db.profile.friendlyNameOnly ~= false end,
                function(v)
                    if np:IsEnabled() and np.SetNameOnly then np:SetNameOnly(v) else np.db.profile.friendlyNameOnly = v end
                end))
            local function auras(key)
                return function() return np.db.profile[key] ~= false end,
                    function(v)
                        np.db.profile[key] = v
                        if np:IsEnabled() then np:ApplyAuras() end
                    end
            end
            local get, set = auras("auras")
            right.Add(Toggle(self, page, "Enemies: buffs and debuffs", get, set))
            get, set = auras("aurasTargetOnly")
            right.Add(Toggle(self, page, "Only on your target", get, set, nil, "Off: on every enemy nameplate"))
            right.Add(Toggle(self, page, "Threat warning",
                function() return np.db.profile.threat ~= false end,
                function(v)
                    for _, m in ipairs({ np, uf }) do
                        if m:IsEnabled() and m.SetThreat then m:SetThreat(v) else m.db.profile.threat = v end
                    end
                end, nil, "Red: it's on you, or you lost it as a tank"))
        end
        MoldingV(page, half + 14, col.y, math.max(left.y, right.y))
    end),
    actionbars = ModulePage({ "ActionBars", "MicroMenu", "GameMenu", "Bags" }, function(self, page, cw, col)
        local ab = ns:GetModule("ActionBars", true)
        if not ab or C.BarMode() ~= "dynamic" then return end
        NewHeader(page, col, cw, "DYNAMIC BAR")
        col.Add(Check(self, page, "Show which keys you are holding",
            function() return ab.db.profile.modGems ~= false end,
            function(v) ab.db.profile.modGems = v; ab:ApplyModGems() end), 4)
    end),
    tooltips = ModulePage({ "Tooltip" }),
    minimap = ModulePage({ "Minimap", "StatusBars", "Tracker", "MirrorTimers", "GroupAlerts" }),
    profiles = function(self, page, cw)
        local hdr = SectionHeader(page, "PROFILES", "Switch between a shared default or per-character profiles")
        hdr:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
        local y0 = -(hdr:GetHeight() + 14)
        local half = math.floor((cw - 28) / 2)
        local function ListProfiles()
            local list = {}
            if ns.db and ns.db.GetProfiles then ns.db:GetProfiles(list) end
            if #list == 0 then list[1] = (ns.db and ns.db.GetCurrentProfile and ns.db:GetCurrentProfile()) or "Default" end
            table.sort(list)
            return list
        end
        local function CurrentProfile()
            return (ns.db and ns.db.GetCurrentProfile and ns.db:GetCurrentProfile()) or "Default"
        end
        local function OtherProfiles()
            local cur, out = CurrentProfile(), {}
            for _, n in ipairs(ListProfiles()) do
                if n ~= cur then out[#out + 1] = n end
            end
            return out
        end
        local function CharKey()
            local n = UnitName and UnitName("player") or "Character"
            local r = GetRealmName and GetRealmName() or ""
            return r ~= "" and (n .. " - " .. r) or n
        end

        local dd = "dropdown_box"
        local de = Art()[dd] and Art()[dd].base
        local dw = math.min(CONTROL_W, half - INDENT)
        local dh = de and math.floor(dw * de.h / de.w + 0.5) or 38

        local lTitle = Text(page, 14, "title")
        lTitle:SetPoint("TOPLEFT", page, "TOPLEFT", INDENT, y0)
        lTitle:SetText("Active profile")

        local activeBtn = SkinButton(CreateFrame("Button", nil, page), dd)
        activeBtn:SetSize(dw, dh)
        activeBtn:SetPoint("TOPLEFT", lTitle, "BOTTOMLEFT", 0, -6)
        activeBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local activeVal = Text(activeBtn, 14)
        activeVal:SetPoint("LEFT", activeBtn, "LEFT", 16, 0)
        activeVal:SetPoint("RIGHT", activeBtn, "RIGHT", -38, 0)
        activeVal:SetJustifyH("LEFT")
        activeVal:SetWordWrap(false)

        local charBtn = ActionButton(page, "Use Character Profile", false, dw)
        charBtn:SetPoint("TOPLEFT", activeBtn, "BOTTOMLEFT", 0, -14)
        local defBtn = ActionButton(page, "Use Shared Default", false, dw)
        defBtn:SetPoint("TOPLEFT", charBtn, "BOTTOMLEFT", 0, -10)

        local rX = half + 28
        local rTitle = Text(page, 14, "title")
        rTitle:SetPoint("TOPLEFT", page, "TOPLEFT", rX + INDENT, y0)
        rTitle:SetText("Copy or delete another profile")

        local copyBtn = SkinButton(CreateFrame("Button", nil, page), dd)
        copyBtn:SetSize(dw, dh)
        copyBtn:SetPoint("TOPLEFT", rTitle, "BOTTOMLEFT", 0, -6)
        copyBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local copyVal = Text(copyBtn, 14)
        copyVal:SetPoint("LEFT", copyBtn, "LEFT", 16, 0)
        copyVal:SetPoint("RIGHT", copyBtn, "RIGHT", -38, 0)
        copyVal:SetJustifyH("LEFT")
        copyVal:SetWordWrap(false)

        local doCopy = ActionButton(page, "Copy Into Active", false, dw)
        doCopy:SetPoint("TOPLEFT", copyBtn, "BOTTOMLEFT", 0, -14)
        local doDel = ActionButton(page, "Delete Selected", false, dw)
        doDel:SetPoint("TOPLEFT", doCopy, "BOTTOMLEFT", 0, -10)

        local reset = ActionButton(page, "Reset Active Profile", false, dw)
        reset:SetPoint("TOPLEFT", defBtn, "BOTTOMLEFT", 0, -24)
        reset:SetScript("OnClick", function() StaticPopup_Show("GONKASTUI_RESET_ALL") end)
        local note = Text(page, 13, "sub")
        note:SetPoint("TOPLEFT", reset, "BOTTOMLEFT", 0, -10)
        note:SetWidth(cw - INDENT * 2)
        note:SetJustifyH("LEFT")
        note:SetText("Switching or copying a profile asks for a /reload so every module applies the new settings cleanly.")

        MoldingV(page, half + 14, -y0, 210)

        local picked
        local function RefreshProfiles()
            local cur = CurrentProfile()
            activeVal:SetText(cur)
            if self.profileName then self.profileName:SetText(cur) end
            local others = OtherProfiles()
            local found = false
            for _, n in ipairs(others) do if n == picked then found = true break end end
            if not found then picked = others[1] end
            copyVal:SetText(picked or "No other profiles")
            doCopy:SetEnabled(picked ~= nil)
            doDel:SetEnabled(picked ~= nil)
            doCopy:SetAlpha(picked and 1 or 0.45)
            doDel:SetAlpha(picked and 1 or 0.45)
        end

        activeBtn:SetScript("OnClick", function(_, button)
            local list = ListProfiles()
            if #list < 2 or not (ns.db and ns.db.SetProfile) then return end
            local cur, idx = CurrentProfile(), 1
            for i, n in ipairs(list) do if n == cur then idx = i break end end
            idx = (button == "RightButton") and ((idx - 2) % #list + 1) or (idx % #list + 1)
            ns.db:SetProfile(list[idx])
            MarkReload(self)
            RefreshProfiles()
        end)
        activeBtn:SetScript("OnEnter", function(b)
            GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
            GameTooltip:SetText("Active Profile")
            GameTooltip:AddLine("Click: next profile. Right-click: previous.", 1, 1, 1)
            GameTooltip:Show()
        end)
        activeBtn:SetScript("OnLeave", GameTooltip_Hide)

        charBtn:SetScript("OnClick", function()
            if not (ns.db and ns.db.SetProfile) then return end
            local k = CharKey()
            if k ~= CurrentProfile() then
                ns.db:SetProfile(k)
                MarkReload(self)
            end
            RefreshProfiles()
        end)
        defBtn:SetScript("OnClick", function()
            if not (ns.db and ns.db.SetProfile) then return end
            if CurrentProfile() ~= "Default" then
                ns.db:SetProfile("Default")
                MarkReload(self)
            end
            RefreshProfiles()
        end)

        copyBtn:SetScript("OnClick", function(_, button)
            local others = OtherProfiles()
            if #others < 2 then return end
            local idx = 1
            for i, n in ipairs(others) do if n == picked then idx = i break end end
            idx = (button == "RightButton") and ((idx - 2) % #others + 1) or (idx % #others + 1)
            picked = others[idx]
            RefreshProfiles()
        end)
        doCopy:SetScript("OnClick", function()
            if not (picked and ns.db and ns.db.CopyProfile) then return end
            ns.db:CopyProfile(picked)
            MarkReload(self)
            RefreshProfiles()
        end)
        doDel:SetScript("OnClick", function()
            if not picked then return end
            StaticPopup_Show("GONKASTUI_DELETE_PROFILE", picked, nil, { name = picked, refresh = RefreshProfiles })
        end)

        tinsert(self.controls, { Refresh = RefreshProfiles })
        RefreshProfiles()
    end,
}

StaticPopupDialogs["GONKASTUI_RESET_ALL"] = {
    text = "Reset every GonkastUI setting and reload the interface?",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function() ns.db:ResetProfile() ReloadUI() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs["GONKASTUI_DELETE_PROFILE"] = {
    text = "Delete profile \"%s\"?",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function(_, data)
        if data and data.name and ns.db and ns.db.DeleteProfile then
            pcall(ns.db.DeleteProfile, ns.db, data.name, true)
            if data.refresh then data.refresh() end
        end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs["GONKASTUI_RESET_LOOK"] = {
    text = "Restore the default look (shadows and text)?",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function()
        local p = ns.db.profile
        p.shadowAlpha, p.innerShadow, p.shadowSize = 1, true, nil
        local f = p.font
        for k, v in pairs(C.FontDefaults) do f[k] = v end
        C.RestyleAll()
        local m = ns:GetModule("Options", true)
        if m then m:MarkReload() m:Refresh() end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

M.MarkReload = function(self) MarkReload(self) end
M.ActionButton = ActionButton

M.Build = function(self)
    if self.frame then return end
    self.controls = {}
    local f = CreateFrame("Frame", "GonkastUIOptionsFrame", UIParent, "BackdropTemplate")
    f:SetSize(W, H)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:Hide()
    f:SetBackdrop({
        bgFile = SkinFile("window_bg"), edgeFile = SkinFile("window_border"),
        tile = true, tileSize = 192, edgeSize = 30,
        insets = { left = 7, right = 7, top = 7, bottom = 7 },
    })
    local shadow = CreateFrame("Frame", nil, f, "BackdropTemplate")
    shadow:SetPoint("TOPLEFT", f, "TOPLEFT", -20, 18)
    shadow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 20, -24)
    shadow:SetBackdrop({ edgeFile = C.WINDOW_SHADOW, edgeSize = 36 })
    shadow:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
    ns.EscClose(f)
    self.frame = f
    if ns.Pad then ns.Pad.Window(f) end

    local pt = self.db.profile.point
    if type(pt) == "table" and pt[1] then
        f:SetPoint(pt[1], UIParent, pt[2] or pt[1], pt[3] or 0, pt[4] or 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    end

    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -14)
    head:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -14)
    head:SetHeight(46)
    head:EnableMouse(true)
    if ns.Pad then ns.Pad.Pass(head) end
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() f:StartMoving() end)
    head:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local a, _, b, x, y = f:GetPoint(1)
        self.db.profile.point = { a, b, x, y }
    end)
    local orb = head:CreateTexture(nil, "ARTWORK")
    orb:SetSize(42, 42)
    orb:SetPoint("LEFT", head, "LEFT", 0, 0)
    if not C.ApplyTexture(orb, "skin/06_circular_medallion") then orb:SetColorTexture(0, 0, 0, 0) end
    local icon = head:CreateTexture(nil, "OVERLAY")
    icon:SetSize(30, 30)
    icon:SetPoint("CENTER", orb, "CENTER", 0, 0)
    icon:SetTexture("Interface\\Icons\\Trade_BlackSmithing")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = head:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    local title = Text(head, 19, "title")
    title:SetPoint("LEFT", orb, "RIGHT", 12, 6)
    title:SetText("GONKASTUI — ADDON OPTIONS")
    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = getMeta and getMeta(Addon, "Version") or ""
    local sub = Text(head, 13, "sub")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    sub:SetText(version ~= "" and ("Version " .. version) or "")
    local close = SkinButton(CreateFrame("Button", nil, head), "close_button_x")
    local ce = Art().close_button_x and Art().close_button_x.base
    close:SetSize(ce and ce.w * K or 26, ce and ce.h * K or 26)
    close:SetPoint("RIGHT", head, "RIGHT", 0, 0)
    close:SetScript("OnClick", function() f:Hide() end)
    MoldingH(f, 14 + 46 + 4, PAD - 6, PAD - 6)

    local FOOT = 58
    local side = Inset(f)
    side:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -20)
    side:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, PAD + FOOT)
    side:SetWidth(SIDE_W)
    local navE = Art().sidebar_nav_active and Art().sidebar_nav_active.base
    local navH = navE and math.floor((SIDE_W - 28) * navE.h / navE.w + 0.5) or 34
    self.nav, self.pages = {}, {}
    local ny = 14
    for _, s in ipairs(SECTIONS) do
      if s.head then
        local h = Text(side, 12, "sub")
        h:SetPoint("TOPLEFT", side, "TOPLEFT", 18, -(ny + 6))
        h:SetText(s.head)
        ny = ny + 24
      else
        local b = CreateFrame("Button", nil, side)
        b:SetSize(SIDE_W - 28, navH)
        b:SetPoint("TOP", side, "TOP", 0, -ny)
        ny = ny + navH + NAV_GAP
        local on = ArtTex(b, "sidebar_nav_active", "base", "ARTWORK")
        local off = ArtTex(b, "sidebar_nav_inactive", "base", "ARTWORK")
        on:SetAllPoints(b); off:SetAllPoints(b)
        local hl = ArtTex(b, "sidebar_nav_inactive", "hover_add", "HIGHLIGHT")
        Fit(hl, b, "sidebar_nav_inactive", "hover_add"); hl:SetBlendMode("ADD")
        local fs = Text(b, 14)
        fs:SetPoint("LEFT", b, "LEFT", 18, 0)
        fs:SetText(s.label)
        b.on, b.off, b.text, b.key = on, off, fs, s.key
        b:SetScript("OnClick", function() self:ShowSection(s.key) end)
        self.nav[#self.nav + 1] = b
      end
    end

    local box = Inset(f)
    box:SetPoint("TOPLEFT", side, "TOPRIGHT", 16, 0)
    box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, PAD + FOOT)
    local IN = 20
    local content = CreateFrame("Frame", nil, box)
    content:SetPoint("TOPLEFT", box, "TOPLEFT", IN, -IN + 2)
    content:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -IN, IN)
    local cw = W - PAD * 2 - SIDE_W - 16 - IN * 2
    CW = cw
    for _, s in ipairs(SECTIONS) do if s.key then
        local page = CreateFrame("Frame", nil, content)
        page:SetAllPoints(content)
        page:Hide()
        local ok, err = pcall(BUILDERS[s.key], self, page, cw)
        if not ok then ns:Print("Options: " .. s.label .. " failed: " .. tostring(err)) end
        self.pages[s.key] = page
    end end

    local apply = ActionButton(f, "Apply & Reload", true, 190)
    apply:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, PAD)
    apply:SetScript("OnClick", function() ReloadUI() end)
    self.applyBtn = apply
    local reset = ActionButton(f, "Reset Look", false, 160)
    reset:SetPoint("RIGHT", apply, "LEFT", -12, 0)
    reset:SetScript("OnClick", function() StaticPopup_Show("GONKASTUI_RESET_LOOK") end)
    local pl = Text(f, 14)
    pl:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD + 8, PAD + 12)
    pl:SetText("Profile:")
    local pbox = CreateFrame("Frame", nil, f)
    local pe = Art().input_editbox and Art().input_editbox.base
    pbox:SetSize(34 * (pe and pe.w / pe.h or 5.6), 34)
    pbox:SetPoint("LEFT", pl, "RIGHT", 12, 0)
    ArtTex(pbox, "input_editbox", "base", "ARTWORK"):SetAllPoints(pbox)
    local pname = Text(pbox, 14)
    pname:SetPoint("LEFT", pbox, "LEFT", 14, 0)
    pname:SetPoint("RIGHT", pbox, "RIGHT", -12, 0)
    pname:SetJustifyH("LEFT")
    pname:SetWordWrap(false)
    pname:SetText((ns.db.GetCurrentProfile and ns.db:GetCurrentProfile()) or "Default")
    self.profileName = pname
    local note = Text(f, 13, "ready")
    note:SetPoint("RIGHT", reset, "LEFT", -16, 0)
    note:SetText("Some changes need a reload.")
    note:Hide()
    self.reloadNote = note

    f:SetScript("OnShow", function() self:Refresh() end)
    self:ShowSection("look")
end

M.ShowSection = function(self, key)
    self.section = key
    for _, b in ipairs(self.nav) do
        local on = b.key == key
        b.on:SetShown(on); b.off:SetShown(not on)
        C.Paint(b.text, on and "title" or "text")
    end
    for k, page in pairs(self.pages) do page:SetShown(k == key) end
end

M.Refresh = function(self)
    for _, row in ipairs(self.controls or {}) do
        if row.Refresh then pcall(row.Refresh) end
    end
end

M.Toggle = function(self, section)
    self:Build()
    if self.frame:IsShown() and not section then
        self.frame:Hide()
    else
        self.frame:Show()
        if section and self.pages[section] then self:ShowSection(section) end
    end
end

BINDING_HEADER_GONKASTUI = "GonkastUI"
BINDING_NAME_GONKASTUI_OPTIONS = "Toggle Options Panel"
function GonkastUI_ToggleOptions()
    local m = ns:GetModule("Options", true)
    if m then m:Toggle() end
end

M.OnEnable = function(self) end
