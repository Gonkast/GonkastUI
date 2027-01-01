local Addon, ns = ...

local C = ns.Canvas
local P = {}
ns.Panel = P

local DIR = "Interface\\AddOns\\" .. Addon .. "\\Media\\Plumber\\"
local SHEETS = {
    panel = { "SettingsPanel.png", 1024, 1024 },
    widget = { "SettingsPanelWidget.png", 512, 512 },
    back = { "SettingsPanelBackground.jpg", 1024, 1024 },
    frame = { "ExpansionBorder_TWW.tga", 1024, 1024 },
    check = { "ChecklistButton.tga", 512, 512 },
    slide = { "EditModeSlider.png", 128, 256 },
    blue = { "EditModeHighlighted.blp", 64, 64 },
    gold = { "EditModeSelected.blp", 64, 64 },
}
P.EDGE = DIR .. "PictureEdge.tga"
local PIECES = {
    off = { "panel", 688, 16, 736, 64 }, on = { "panel", 736, 16, 784, 64 },
    offDim = { "panel", 784, 16, 832, 64 }, onDim = { "panel", 784, 64, 832, 112 },
    one = { "panel", 736, 64, 784, 112 }, dot = { "panel", 864, 40, 904, 80 },
    lens = { "panel", 984, 0, 1024, 40 }, clear = { "panel", 864, 0, 904, 40 }, clearLit = { "panel", 904, 0, 944, 40 },
    filter = { "panel", 272, 16, 320, 64 }, square = { "panel", 192, 0, 272, 80 }, tip = { "panel", 416, 80, 456, 120 },
    line = { "panel", 416, 16, 672, 64 }, close = { "frame", 646, 48, 694, 96 }, arrow = { "frame", 775, 264, 823, 312 },
    knob = { "slide", 12, 12, 52, 52 }, less = { "slide", 0, 128, 32, 160 }, more = { "slide", 0, 160, 32, 192 },
    notch = { "frame", 518, 48, 646, 176 },
}
local THREE = {
    input = { "panel", 0, 0, 192, 80, 32, 32 }, glow = { "panel", 0, 80, 192, 160, 32, 32 }, rule = { "panel", 456, 80, 736, 120, 2, 40 },
    tab = { "panel", 392, 176, 600, 272, 48, 48 }, tabOn = { "panel", 600, 176, 808, 272, 48, 48 },
    drop = { "frame", 516, 252, 756, 324, 24, 72 }, button = { "frame", 768, 448, 1006, 512, 40, 40 }, buttonLit = { "frame", 768, 576, 1006, 640, 40, 40 },
    track = { "slide", 0, 224, 64, 256, 16, 16 },
}
local NINE = {
    frame = { "frame", 0, 0, 512, 512, 128 }, menu = { "frame", 522, 330, 758, 568, 30 },
    gold = { "check", 6, 262, 90, 346, 26 }, black = { "check", 102, 262, 186, 346, 26 }, white = { "check", 198, 270, 266, 338, 20 },
    boxBlue = { "blue", 0, 0, 64, 64, 12 }, boxGold = { "gold", 0, 0, 64, 64, 20 },
}

P.NORMAL, P.HIGH, P.HEAD = { 0.843, 0.753, 0.639 }, { 1, 1, 1 }, { 0.647, 0.549, 0.455 }
P.DIM, P.READ, P.LABEL = { 0.502, 0.502, 0.502 }, { 0.702, 0.678, 0.635 }, { 1, 0.851, 0.659 }
P.WARN = { 1, 0.608, 0.314 }

local live, driver, queue = {}, CreateFrame("Frame"), {}
driver:Hide()
driver:SetScript("OnUpdate", function(_, elapsed)
    wipe(queue)
    for _, it in pairs(live) do queue[#queue + 1] = it end
    for _, it in ipairs(queue) do
        if live[it.key] == it then
            it.t = math.min(it.d, it.t + elapsed)
            it.fn(it.ease(it.t / it.d))
            if it.t >= it.d and live[it.key] == it then
                live[it.key] = nil
                if it.done then it.done() end
            end
        end
    end
    if next(live) == nil then driver:Hide() end
end)

local function Even(t) return t end
P.Soft = function(t)
    local u = 1 - t
    return 1 - u * u * u * u
end
P.Tween = function(key, time, fn, done, ease)
    if P.still or time <= 0 then
        live[key] = nil
        fn(1)
        if done then done() end
        return
    end
    live[key] = { key = key, t = 0, d = time, fn = fn, done = done, ease = ease or P.Soft }
    fn(0)
    driver:Show()
end
P.Stop = function(key) live[key] = nil end
P.Moving = function(key) return live[key] ~= nil end

local RATE = 5
P.FadeTo = function(f, to, rate, done)
    local from = f:GetAlpha()
    P.Tween(f, math.abs(to - from) / (rate or RATE), function(t) f:SetAlpha(from + (to - from) * t) end, done, Even)
end
P.Arrive = function(f, rate)
    if not f:IsShown() then f:SetAlpha(0) end
    f:Show()
    P.FadeTo(f, 1, rate)
end

local SOUND = { on = { "IG_MAINMENU_OPTION_CHECKBOX_ON", 856 }, off = { "IG_MAINMENU_OPTION_CHECKBOX_OFF", 857 },
    tab = { "IG_CHARACTER_INFO_TAB", 841 }, step = { "SCROLLBAR_STEP", 1115 } }
P.Sound = function(kind)
    local s = SOUND[kind]
    PlaySound(SOUNDKIT and SOUNDKIT[s[1]] or s[2])
end

local TONE = {
    panel = { 0.45, 1, 0.94, 0.87 }, widget = { 0.45, 1, 0.94, 0.87 }, frame = { 0.5, 1, 0.92, 0.84 }, slide = { 0.35, 1, 0.94, 0.86 },
    back = { 0.75, 0.86, 0.90, 0.95 },
}
local function Cut(tex, sheet, x0, y0, x1, y1)
    local s, tone = SHEETS[sheet], TONE[sheet]
    tex:SetTexture(DIR .. s[1])
    tex:SetDesaturation(tone and tone[1] or 0)
    if tone then tex:SetVertexColor(tone[2], tone[3], tone[4]) else tex:SetVertexColor(1, 1, 1) end
    tex:SetTexCoord(x0 / s[2], x1 / s[2], y0 / s[3], y1 / s[3])
    return tex
end
P.Cut = Cut

P.Art = function(parent, name, layer, sub)
    local p = PIECES[name]
    return Cut(parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0), p[1], p[2], p[3], p[4], p[5])
end

P.Put = function(tex, name)
    local p = PIECES[name]
    return Cut(tex, p[1], p[2], p[3], p[4], p[5])
end

local Set = {}
Set.__index = Set
function Set:SetShown(v) for _, t in ipairs(self) do t:SetShown(v and true or false) end end
function Set:Show() self:SetShown(true) end
function Set:Hide() self:SetShown(false) end
function Set:SetAlpha(a) for _, t in ipairs(self) do t:SetAlpha(a) end end
function Set:SetVertexColor(r, g, b, a) for _, t in ipairs(self) do t:SetVertexColor(r, g, b, a or 1) end end

local function Glowing(set, top, rate)
    top, rate = top or 1, rate or RATE
    local at, want = 0, false
    Set.SetShown(set, false)
    set.SetShown = function(_, v)
        v = v and true or false
        if v == want then return end
        want = v
        local from, to = at, v and 1 or 0
        if v then Set.SetShown(set, true) end
        P.Tween(set, math.abs(to - from) / rate, function(t)
            at = from + (to - from) * t
            Set.SetAlpha(set, at * top)
        end, function() if not want then Set.SetShown(set, false) end end, Even)
    end
    set.Show, set.Hide = function() set:SetShown(true) end, function() set:SetShown(false) end
    set.Cut = function()
        want, at = false, 0
        P.Stop(set)
        Set.SetShown(set, false)
    end
    return set
end
P.Glowing = Glowing

P.Three = function(parent, name, high, layer, sub, at)
    local p = THREE[name]
    at = at or parent
    local k = high / (p[5] - p[3])
    local left, right = p[6] * k, p[7] * k
    local cuts = { { p[2], p[2] + p[6] }, { p[2] + p[6], p[4] - p[7] }, { p[4] - p[7], p[4] } }
    local out = setmetatable({}, Set)
    for i, c in ipairs(cuts) do
        out[i] = Cut(parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0), p[1], c[1], p[3], c[2], p[5])
    end
    out[1]:SetPoint("TOPLEFT", at, "TOPLEFT", 0, 0)
    out[1]:SetPoint("BOTTOMLEFT", at, "BOTTOMLEFT", 0, 0)
    out[1]:SetWidth(left)
    out[3]:SetPoint("TOPRIGHT", at, "TOPRIGHT", 0, 0)
    out[3]:SetPoint("BOTTOMRIGHT", at, "BOTTOMRIGHT", 0, 0)
    out[3]:SetWidth(right)
    out[2]:SetPoint("TOPLEFT", at, "TOPLEFT", left, 0)
    out[2]:SetPoint("BOTTOMRIGHT", at, "BOTTOMRIGHT", -right, 0)
    return out
end

P.Nine = function(parent, name, corner, out, fill, layer, sub, at)
    local p = NINE[name]
    at, out = at or parent, out or 0
    local cut, set = p[6], setmetatable({}, Set)
    local xs, ys = { p[2], p[2] + cut, p[4] - cut, p[4] }, { p[3], p[3] + cut, p[5] - cut, p[5] }
    for i = 1, 3 do
        for j = 1, 3 do
            if fill or not (i == 2 and j == 2) then
                local t = Cut(parent:CreateTexture(nil, layer or "BORDER", nil, sub or 0), p[1], xs[i], ys[j], xs[i + 1], ys[j + 1])
                local l, r = i == 3 and "RIGHT" or "LEFT", i == 1 and "LEFT" or "RIGHT"
                local u, d = j == 3 and "BOTTOM" or "TOP", j == 1 and "TOP" or "BOTTOM"
                local function X(side, far) return side == "LEFT" and (far and corner - out or -out) or (far and out - corner or out) end
                local function Y(side, far) return side == "TOP" and (far and out - corner or out) or (far and corner - out or -out) end
                t:SetPoint("TOPLEFT", at, u .. l, X(l, i > 1 and l == "LEFT" or i == 3), Y(u, j > 1 and u == "TOP" or j == 3))
                t:SetPoint("BOTTOMRIGHT", at, d .. r, X(r, i < 3 and r == "RIGHT" or i == 1), Y(d, j < 3 and d == "BOTTOM" or j == 1))
                set[#set + 1] = t
                set[i .. j] = t
            end
        end
    end
    return set
end

P.Text = function(parent, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    C.StyleText(fs, size or 12)
    P.Tint(fs, color or P.NORMAL)
    return fs
end
P.Tint = function(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

local fits = setmetatable({}, { __mode = "k" })
P.Fit = function(fs, room)
    local function Fit()
        local most = type(room) == "function" and room() or room
        C.TextScale(fs, 1)
        local w = fs:GetUnboundedStringWidth() or 0
        if most > 0 and w > most then C.TextScale(fs, math.max(0.6, most / w)) end
    end
    if not fits[fs] then hooksecurefunc(fs, "SetText", function() fits[fs]() end) end
    fits[fs] = Fit
    Fit()
    return Fit
end
C.OnRestyle(function() for _, Fit in pairs(fits) do Fit() end end)

P.Click = function(off) P.Sound(off == true and "off" or "on") end

P.Window = function(f, corner, out)
    local back = f:CreateTexture(nil, "BACKGROUND", nil, -6)
    back:SetAllPoints(f)
    Cut(back, "back", 0, 0, 1024, math.max(64, math.min(1024, 1024 * (f:GetHeight() or 1) / math.max(1, f:GetWidth() or 1))))
    f.back = back
    local rim = CreateFrame("Frame", nil, f)
    rim:SetAllPoints(f)
    rim:SetFrameLevel(f:GetFrameLevel() + 1)
    f.rim = P.Nine(rim, "frame", corner or 44, out or 7)
    f.Cover = function(h)
        Cut(back, "back", 0, 0, 1024, math.max(64, math.min(1024, 1024 * h / math.max(1, f:GetWidth() or 1))))
    end
    return rim
end

P.Lights = function(btn, lit)
    Glowing(lit, 1, 8)
    btn:HookScript("OnEnter", function() lit:SetShown(not (btn.IsEnabled and not btn:IsEnabled())) end)
    btn:HookScript("OnLeave", function() lit:SetShown(false) end)
    btn:HookScript("OnHide", lit.Cut)
end

P.Button = function(parent, label, w, h, template)
    local b = CreateFrame("Button", nil, parent, template)
    h = h or 26
    b:SetSize(w or 104, h)
    P.Three(b, "button", h, "ARTWORK", 0)
    b.lit = P.Three(b, "buttonLit", h, "ARTWORK", 1)
    P.Lights(b, b.lit)
    local fs = P.Text(b, 12, P.LABEL)
    fs:SetPoint("CENTER", b, "CENTER", 0, 0)
    fs:SetText(label or "")
    b.label = fs
    b.Fit = P.Fit(fs, function() return b:GetWidth() - 22 end)
    b:HookScript("OnSizeChanged", b.Fit)
    b:HookScript("OnMouseDown", function() fs:SetPoint("CENTER", b, "CENTER", 0, -1) end)
    b:HookScript("OnMouseUp", function() fs:SetPoint("CENTER", b, "CENTER", 0, 0) end)
    b.Live = function(v)
        b:SetEnabled(v and true or false)
        b:SetAlpha(v and 1 or 0.4)
    end
    return b
end

P.Close = function(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size or 24, size or 24)
    P.Art(b, "close"):SetAllPoints(b)
    local lit = P.Art(b, "close", "HIGHLIGHT")
    lit:SetAllPoints(b)
    lit:SetBlendMode("ADD")
    lit:SetAlpha(0.35)
    return b
end

P.Box = function(parent, size, one)
    local t = P.Art(parent, "off")
    size = size or 24
    t:SetSize(size, size)
    local now, spark
    t.Mark = function(on, dim)
        local want = on and (one and "one" or dim and "onDim" or "on") or dim and "offDim" or "off"
        if want == now then return end
        local first = now == nil
        now = want
        P.Put(t, want)
        if first or dim or P.still or not t:IsVisible() then return end
        if not spark then
            spark = parent:CreateTexture(nil, "OVERLAY")
            spark:SetPoint("CENTER", t, "CENTER", 0, 0)
            spark:SetBlendMode("ADD")
        end
        P.Put(spark, want)
        spark:Show()
        P.Tween(t, 0.3, function(k)
            spark:SetAlpha(1 - k)
            spark:SetSize(size * (1 + 0.45 * k), size * (1 + 0.45 * k))
        end, function() spark:Hide() end)
    end
    return t
end

P.Glow = function(f, left, right, high)
    local at = CreateFrame("Frame", nil, f)
    high = high or 40
    at:SetPoint("LEFT", f, "LEFT", -(left or 8), 0)
    at:SetPoint("RIGHT", f, "RIGHT", right or 8, 0)
    at:SetHeight(high)
    return Glowing(P.Three(f, "glow", high, "BACKGROUND", 0, at), 1, RATE)
end

P.Rule = function(parent, w, at, x, y)
    local hold = CreateFrame("Frame", nil, parent)
    hold:SetSize(w, 20)
    hold:SetPoint("TOPLEFT", at or parent, "TOPLEFT", x or 0, y or 0)
    hold.rule = P.Three(hold, "rule", 20, "ARTWORK", 0)
    return hold
end

P.Drop = function(parent, w, h, size)
    local b = CreateFrame("Button", nil, parent)
    h = h or 26
    b:SetSize(w or 148, h)
    P.Three(b, "drop", h, "ARTWORK", 0)
    local arrow = P.Art(b, "arrow", "ARTWORK", 2)
    size = size or h - 6
    arrow:SetSize(size, size)
    arrow:SetPoint("RIGHT", b, "RIGHT", -(h - size) / 2, 0)
    local lit = P.Art(b, "arrow", "HIGHLIGHT")
    lit:SetAllPoints(arrow)
    lit:SetBlendMode("ADD")
    lit:SetAlpha(0.4)
    local fs = P.Text(b, 12)
    fs:SetPoint("LEFT", b, "LEFT", 10, 0)
    fs:SetPoint("RIGHT", b, "RIGHT", -h, 0)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    b.value = fs
    return b
end

P.Slide = function(parent, w, min, max, step)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(w or 112, 20)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    local line = CreateFrame("Frame", nil, s)
    line:SetPoint("LEFT", s, "LEFT", 0, 0)
    line:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    line:SetHeight(16)
    line:SetFrameLevel(s:GetFrameLevel())
    P.Three(line, "track", 16, "BACKGROUND", 0)
    local knob = P.Art(s, "knob", "OVERLAY", 2)
    knob:SetSize(20, 20)
    s:SetThumbTexture(knob)
    return s
end

P.Round = function(parent, name, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size or 20, size or 20)
    local t = P.Art(b, name)
    t:SetAllPoints(b)
    local lit = P.Art(b, name, "HIGHLIGHT")
    lit:SetAllPoints(b)
    lit:SetBlendMode("ADD")
    b.art = t
    return b
end

P.Input = function(parent, w, h, left, right)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h or 40)
    P.Three(f, "input", h or 40, "ARTWORK", 0)
    local e = CreateFrame("EditBox", nil, f)
    e:SetPoint("TOPLEFT", f, "TOPLEFT", left or 14, -8)
    e:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(right or 14), 8)
    e:SetAutoFocus(false)
    C.StyleText(e, 12)
    P.Tint(e, P.HIGH)
    f.edit = e
    return f, e
end

P.Tab = function(parent, label, w)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 100, 48)
    local off, on = P.Three(b, "tab", 48, "ARTWORK", 0), P.Three(b, "tabOn", 48, "ARTWORK", 1)
    b.text = P.Text(b, 12)
    b.text:SetPoint("CENTER", b, "CENTER", 0, 4)
    b.text:SetText(label)
    P.Fit(b.text, (w or 100) - 20)
    b.on = function(v)
        b.active = v and true or false
        on:SetShown(v)
        off:SetShown(not v)
        P.Tint(b.text, v and P.HIGH or P.NORMAL)
    end
    b:SetScript("OnEnter", function() P.Tint(b.text, P.HIGH) end)
    b:SetScript("OnLeave", function() P.Tint(b.text, b.active and P.HIGH or P.NORMAL) end)
    b.on(false)
    return b
end

local function Edges(b, w, h, rest, paint)
    local top = CreateFrame("Frame", nil, b)
    top:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
    top:SetSize(w + 4, h + 4)
    top:SetFrameLevel(b:GetFrameLevel() + 40)
    local gold, black = P.Nine(top, "gold", 13, 0, false, "ARTWORK", 1), P.Nine(top, "black", 13, 0, false, "ARTWORK", 0)
    local white = Glowing(P.Nine(top, "white", 10, -2, false, "ARTWORK", 2), 0.55, 8)
    Glowing(gold)
    b.top, b.gold, b.black, b.white = top, gold, black, white
    local on, hot = false, false
    local function Look()
        gold:SetShown(on)
        black:SetShown(not on)
        white:SetShown(hot)
        if rest then rest(not (on or hot)) end
        P.Tint(b.text, (on or hot) and P.HIGH or P.NORMAL)
    end
    b.Mark = function(v)
        on = v and true or false
        b.marked = on
        Look()
    end
    b.glow = { Show = function() hot = true; Look() end, Hide = function() hot = false; Look() end }
    Look()
    return b
end

P.Card = function(parent, w, h, label, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h + 20)
    local view = CreateFrame("Frame", nil, b)
    view:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
    view:SetSize(w - 6, h - 6)
    view:SetClipsChildren(true)
    local bed = view:CreateTexture(nil, "BACKGROUND", nil, -8)
    bed:SetAllPoints(view)
    bed:SetColorTexture(0, 0, 0, 0.5)
    local veil = CreateFrame("Frame", nil, view)
    veil:SetAllPoints(view)
    veil:SetFrameLevel(b:GetFrameLevel() + 38)
    local shade = veil:CreateTexture(nil, "ARTWORK")
    shade:SetAllPoints(veil)
    shade:SetColorTexture(0, 0, 0, 0.3)
    local fs = P.Text(b, size or 12)
    fs:SetPoint("TOP", b, "TOP", 0, -(h + 4))
    fs:SetWidth(w + 6)
    fs:SetJustifyH("CENTER")
    fs:SetWordWrap(false)
    fs:SetText(label or "")
    b.view, b.text, b.label = view, fs, label
    return Edges(b, w, h, function(v) shade:SetShown(v) end)
end

P.Chip = function(parent, w, h, label, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local bed = b:CreateTexture(nil, "BACKGROUND")
    bed:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
    bed:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
    bed:SetColorTexture(0, 0, 0, 0.45)
    local fs = P.Text(b, size or 12)
    fs:SetPoint("LEFT", b, "LEFT", 6, 0)
    fs:SetPoint("RIGHT", b, "RIGHT", -6, 0)
    fs:SetJustifyH("CENTER")
    fs:SetWordWrap(false)
    fs:SetText(label or "")
    b.text = fs
    return Edges(b, w, h)
end

P.Haze = function(f, edge, alpha)
    local out = {}
    for i, side in ipairs({ "LEFT", "MIDDLE", "RIGHT" }) do
        local t = f:CreateTexture(nil, "BACKGROUND", nil, -8)
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        if side == "MIDDLE" then
            t:SetPoint("TOPLEFT", f, "TOPLEFT", edge, 0)
            t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -edge, 0)
            t:SetVertexColor(0, 0, 0, alpha)
        else
            t:SetPoint("TOP" .. side, f, "TOP" .. side, 0, 0)
            t:SetPoint("BOTTOM" .. side, f, "BOTTOM" .. side, 0, 0)
            t:SetWidth(edge)
            local clear, dark = CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, alpha)
            t:SetGradient("HORIZONTAL", i == 1 and clear or dark, i == 1 and dark or clear)
        end
        out[i] = t
    end
    return out
end

P.Tile = function(parent, w, h, icon, label)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local bed = b:CreateTexture(nil, "BACKGROUND")
    bed:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
    bed:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
    bed:SetColorTexture(0, 0, 0, 0.42)
    local art = b:CreateTexture(nil, "ARTWORK")
    art:SetSize(34, 34)
    art:SetPoint("TOP", b, "TOP", 0, -6)
    C.SetIcon(art, ns.Icons[icon] or ns.Icons.unknown)
    local fs = P.Text(b, 11)
    fs:SetPoint("CENTER", b, "TOP", 0, -55)
    fs:SetWidth(w - 6)
    fs:SetJustifyH("CENTER")
    fs:SetText(label)
    b.art, b.text, b.label = art, fs, label
    return Edges(b, w, h, function(v) P.Quiet(art, v, 0.85, 0.6) end)
end

P.Quiet = function(tex, quiet, gray, light)
    tex:SetDesaturation(quiet and (gray or 0.25) or 0)
    local k = quiet and (light or 0.8) or 1
    tex:SetVertexColor(k, k, k)
end

P.Scroller = function(list, panel, step, right)
    local scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetAllPoints(panel)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(panel:GetWidth(), 10)
    scroll:SetScrollChild(child)
    local track = CreateFrame("Frame", nil, panel)
    track:SetWidth(16)
    track:SetPoint("TOPRIGHT", panel, "TOPRIGHT", right or 8, -5)
    track:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", right or 8, 5)
    track:SetFrameLevel(panel:GetFrameLevel() + 30)
    local function Rod(parent, y0, y1)
        local cap, out = 16, {}
        local rows = { { y0, y0 + 32 }, { y0 + 32, y1 - 32 }, { y1 - 32, y1 } }
        for i, c in ipairs(rows) do out[i] = Cut(parent:CreateTexture(nil, "ARTWORK"), "widget", 0, c[1], 32, c[2]) end
        out[1]:SetPoint("TOPLEFT", parent, "TOPLEFT"); out[1]:SetPoint("TOPRIGHT", parent, "TOPRIGHT"); out[1]:SetHeight(cap)
        out[3]:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT"); out[3]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT"); out[3]:SetHeight(cap)
        out[2]:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -cap); out[2]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, cap)
        return setmetatable(out, Set)
    end
    Rod(track, 0, 128)
    local thumb = CreateFrame("Button", nil, track)
    thumb:SetSize(16, 40)
    Rod(thumb, 132, 260)
    P.Lights(thumb, Rod(thumb, 264, 392))
    if ns.Pad then ns.Pad.Ignore(thumb) end
    local at, travel, max, aim = 0, 1, 0, nil
    local function Go(v)
        at = math.max(0, math.min(max, v))
        thumb:SetPoint("TOP", track, "TOP", 0, max > 0 and -travel * at / max or 0)
        scroll:SetVerticalScroll(at)
        list.at = at
        if list.OnScroll then list.OnScroll(at) end
    end
    local glide = CreateFrame("Frame", nil, panel)
    glide:Hide()
    local function To(v)
        aim = nil
        glide:Hide()
        Go(v)
        list.quiet = nil
    end
    glide:SetScript("OnUpdate", function(_, elapsed)
        if not aim then glide:Hide() return end
        local v = at + (aim - at) * math.min(1, 9 * elapsed)
        if math.abs(aim - v) < 0.4 then To(aim) else Go(v) end
    end)
    list.Glide = function(v, quiet)
        v = math.max(0, math.min(max, v))
        list.quiet = quiet or nil
        if P.still or not panel:IsVisible() then return To(v) end
        aim = v
        glide:Show()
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
    thumb:HookScript("OnHide", Stop)
    scroll:SetScript("OnVerticalScroll", function(_, v) if math.abs(v - at) >= 0.5 then To(v) end end)
    list.To, list.at = To, 0
    list.Wheel = function(delta)
        local from = aim or at
        list.Glide(from - delta * step)
        if (aim or at) ~= from then P.Sound("step") end
    end
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(_, delta) list.Wheel(delta) end)
    list.panel, list.scroll, list.child, list.track, list.thumb = panel, scroll, child, track, thumb
    list.Fit = function(shown, total)
        child:SetHeight(math.max(shown, total))
        max = math.max(0, total - shown)
        local h = track:GetHeight()
        if not (h and h > 0) then h = shown - 10 end
        local t = math.max(40, h * shown / math.max(shown, total))
        travel = h - t
        thumb:SetHeight(t)
        thumb:SetShown(max > 0)
        To(at)
    end
    return list
end

local MENU_ROW = 24
P.CloseMenu = function(host) if host.menu then host.menu:Hide() end end
P.Menu = function(host, btn, items, cur, pick)
    local pop = host.menu
    if pop and pop:IsShown() and pop.owner == btn then pop:Hide() return end
    if not pop then
        pop = CreateFrame("Button", nil, host)
        pop.padModal = true
        pop:SetAllPoints(host)
        pop:SetFrameStrata("FULLSCREEN_DIALOG")
        pop:RegisterForClicks("AnyUp")
        pop:SetScript("OnClick", pop.Hide)
        pop.box = CreateFrame("Frame", nil, pop)
        pop.box:EnableMouse(true)
        pop:SetScript("OnHide", function() P.Sound("off") end)
        P.Nine(pop.box, "menu", 15, 0, true, "BACKGROUND")
        pop.rows = {}
        host.menu = pop
    end
    pop.owner = btn
    local wide = btn:GetWidth() + 16
    for i, it in ipairs(items) do
        local r = pop.rows[i]
        if not r then
            r = CreateFrame("Button", nil, pop.box)
            r:SetHeight(MENU_ROW)
            r.mark = P.Box(r, 18, true)
            r.mark:SetPoint("LEFT", r, "LEFT", 0, 0)
            r.text = P.Text(r, host.menuText or 12)
            r.text:SetPoint("LEFT", r, "LEFT", 23, 0)
            r.text:SetJustifyH("LEFT")
            r.text:SetWordWrap(false)
            r.glow = P.Glow(r, 6, 6, 34)
            r:SetScript("OnEnter", function() P.Tint(r.text, P.HIGH); r.glow:Show() end)
            r:SetScript("OnLeave", function() P.Tint(r.text, r.on and P.HIGH or P.NORMAL); r.glow:Hide() end)
            pop.rows[i] = r
        end
        r.on = it.value == cur
        if r.glow then r.glow.Cut() end
        r.text:SetText(it.text)
        r.mark.Mark(r.on)
        P.Tint(r.text, r.on and P.HIGH or P.NORMAL)
        wide = math.max(wide, math.ceil(r.text:GetStringWidth() or 0) + 47)
        r:SetScript("OnClick", function() pop:Hide(); pick(it.value) end)
        r:Show()
    end
    for i = #items + 1, #pop.rows do pop.rows[i]:Hide() end
    for i = 1, #items do
        local r = pop.rows[i]
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", pop.box, "TOPLEFT", 8, -8 - (i - 1) * MENU_ROW)
        r:SetWidth(wide - 16)
    end
    local high = #items * MENU_ROW + 16
    local up = (btn:GetBottom() or 0) - high < (host.menuFloor and host.menuFloor() or host:GetBottom() or 0)
    pop.box:ClearAllPoints()
    pop.box:SetSize(wide, high)
    pop:Show()
    P.Sound("on")
    P.Tween(pop.box, 0.16, function(t)
        pop.box:SetAlpha(t)
        if up then
            pop.box:SetPoint("BOTTOMRIGHT", btn, "TOPRIGHT", 8, 2 - 10 * (1 - t))
        else
            pop.box:SetPoint("TOPRIGHT", btn, "BOTTOMRIGHT", 8, -2 + 10 * (1 - t))
        end
    end)
end
