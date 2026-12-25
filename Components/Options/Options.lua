local Addon, ns = ...

local M = ns:NewModule("Options")
M.label = "Options panel"
M.defaults = { profile = { point = false } }

local C = ns.Canvas

local W, H = 1000, 710
local MAP_W, MAP_H = 432, 243
local BOX_W, BOX_IN = 504, 20
local CW = BOX_W - BOX_IN * 2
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

local SkinFile = C.SkinTga

local function Inset(parent)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetBackdrop({
        bgFile = SkinFile("inset_bg"), edgeFile = SkinFile("inset_border"),
        tile = true, tileSize = 128, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    return f
end

local function Carved(f, edge, back)
    f:SetBackdrop({
        bgFile = back and SkinFile("window_bg") or nil, edgeFile = SkinFile("window_border"),
        tile = true, tileSize = 192, edgeSize = edge,
        insets = { left = 5, right = 5, top = 5, bottom = 5 },
    })
end

local function SoftShadow(f, reach)
    reach = reach or 0
    local s = CreateFrame("Frame", nil, f, "BackdropTemplate")
    s:SetPoint("TOPLEFT", f, "TOPLEFT", -12 - reach, 10 + reach)
    s:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 12 + reach, -14 - reach)
    s:SetBackdrop({ edgeFile = C.WINDOW_SHADOW, edgeSize = 22 + reach })
    s:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
end

local function Piece(parent, key, w, sub)
    local t = parent:CreateTexture(nil, "ARTWORK", nil, sub or 0)
    C.ApplyTexture(t, key)
    local _, _, _, _, _, info = C.Texture(key)
    t:SetSize(w, info and w * info.h / info.w or w)
    C.Shadow(parent, t, key)
    return t
end

local function Medal(parent, size, icon)
    local m = CreateFrame("Frame", nil, parent)
    m:SetSize(size, size)
    local i = m:CreateTexture(nil, "ARTWORK", nil, 3)
    i:SetSize(size * 1.25, size * 1.25)
    i:SetPoint("CENTER")
    m.Icon = function(name) C.ApplyTexture(i, "icon/" .. name) end
    C.IconShadow(m, i)
    if icon then m.Icon(icon) end
    return m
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

local function LongButton(btn, widget)
    C.Long(btn, btn, widget, "base", "ARTWORK")
    C.Long(btn, btn, widget, "shadow_outer", "BACKGROUND")
    local hl = C.Long(btn, btn, widget, "hover_add", "HIGHLIGHT")
    if hl then hl:SetBlendMode("ADD") end
    local p = C.Long(btn, btn, widget, "pushed", "ARTWORK", 1)
    if p then
        p:Hide()
        btn:HookScript("OnMouseDown", function() p:Show() end)
        btn:HookScript("OnMouseUp", function() p:Hide() end)
        btn:HookScript("OnHide", function() p:Hide() end)
    end
    return btn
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

local function MarkReload(self, key, on)
    self.pending = self.pending or {}
    self.pending[key or "other"] = on ~= false or nil
    local n = 0
    for _ in pairs(self.pending) do n = n + 1 end
    self.needsReload = n > 0
    if not self.applyBtn then return end
    self.applyBtn:SetShown(n > 0)
    self.applyBtn.glow:SetShown(n > 0)
    C.Paint(self.reloadNote, n > 0 and "ready" or "sub")
    self.reloadNote:SetText(n == 0 and "Everything is saved" or n == 1 and "1 change needs a reload" or (n .. " changes need a reload"))
    self.reloadNote:ClearAllPoints()
    if n > 0 then
        self.reloadNote:SetPoint("RIGHT", self.applyBtn, "LEFT", -16, 0)
    else
        self.reloadNote:SetPoint("RIGHT", self.applyBtn, "RIGHT", -4, 0)
    end
end

local ONE_LINE = 18
local LINE = { 0.55, 0.41, 0.27, 0.28 }

local function Row(self, page, label, desc, reload, h)
    local row = CreateFrame("Frame", nil, page)
    row:SetHeight(h or 56)
    row.label, row.words = label, (label .. " " .. (desc or "")):lower()
    local focus = row:CreateTexture(nil, "BACKGROUND", nil, -1)
    focus:SetPoint("TOPLEFT", row, "TOPLEFT", -8, -1)
    focus:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 8, 1)
    focus:SetColorTexture(1, 0.78, 0.35, 0.1)
    focus:Hide()
    row.focus = focus
    local fs = Text(row, 16)
    fs:SetJustifyH("LEFT")
    fs:SetText(label)
    row.text = fs
    if desc and desc ~= "" then
        fs:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -9)
        local d = Text(row, 13, "muted")
        d:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -4)
        d:SetJustifyH("LEFT")
        d:SetText(desc)
        row.desc = d
    else
        fs:SetPoint("LEFT", row, "LEFT", 0, 0)
    end
    if reload and not page.reloads then
        local r = Text(row, 11, "muted")
        r:SetPoint("LEFT", fs, "RIGHT", 9, 0)
        r:SetText("needs reload")
    end
    local line = row:CreateTexture(nil, "BACKGROUND")
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
    line:SetColorTexture(LINE[1], LINE[2], LINE[3], LINE[4])
    tinsert(self.controls, row)
    return row
end

local function Watch(self, row, get, reload)
    if not reload then return function() end end
    local base = get()
    return function() MarkReload(self, row.key or row, get() ~= base) end
end

local function Click()
    PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
end

local function Switch(parent)
    local btn = CreateFrame("Button", nil, parent)
    local on, w, h = ArtTex(btn, "toggle_switch_on", "base", "ARTWORK")
    local off = ArtTex(btn, "toggle_switch_off", "base", "ARTWORK")
    on:SetAllPoints(btn); off:SetAllPoints(btn)
    local hl = ArtTex(btn, "toggle_switch_off", "hover_add", "HIGHLIGHT")
    Fit(hl, btn, "toggle_switch_off", "hover_add"); hl:SetBlendMode("ADD")
    btn:SetSize(w * 1.1, h * 1.1)
    btn.Set = function(v) on:SetShown(v); off:SetShown(not v) end
    return btn
end

local function Toggle(self, page, label, get, set, needsReload, desc)
    local row = Row(self, page, label, desc, needsReload)
    local truth = function() return get() and true or false end
    local mark = Watch(self, row, truth, needsReload)
    local btn = Switch(row)
    btn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    local state = Text(row, 14)
    state:SetPoint("RIGHT", btn, "LEFT", -9, 0)
    row.state = state
    if row.desc then row.desc:SetPoint("RIGHT", btn, "LEFT", -42, 0) end
    row.Refresh = function()
        local on = truth()
        btn.Set(on)
        state:SetText(on and "On" or "Off")
        C.Paint(state, on and "title" or "muted")
    end
    btn:SetScript("OnClick", function()
        set(not truth())
        mark()
        self:Refresh()
        Click()
    end)
    row.button = btn
    return row
end

local TRACK_H = 28
local FILL_GOLD = { 0.86, 0.62, 0.16 }

local function Slider(self, page, label, min, max, step, get, set, fmt, needsReload, desc)
    local row = Row(self, page, label, desc, needsReload, 54)
    local mark = Watch(self, row, get, needsReload)
    local te = Art().slider_track and Art().slider_track.base
    local tw = te and math.floor(TRACK_H * te.w / te.h + 0.5) or 240
    local track = CreateFrame("Frame", nil, row)
    track:SetSize(tw, TRACK_H)
    track:SetPoint("RIGHT", row, "RIGHT", -54, 0)
    if row.desc then row.desc:SetPoint("RIGHT", track, "LEFT", -10, 0) end
    local shadow = ArtTex(track, "slider_track", "shadow_outer", "BACKGROUND", -1)
    Fit(shadow, track, "slider_track", "shadow_outer")
    local tex = ArtTex(track, "slider_track", "base", "BACKGROUND", 0)
    tex:SetAllPoints(track)
    local val = Text(row, 15, "title")
    val:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    val:SetJustifyH("RIGHT")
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
    local c = FILL_GOLD
    fill:SetVertexColor(c[1], c[2], c[3])
    fill:SetPoint("LEFT", s, "LEFT", 0, TRACK_H * (0.5 - (ch[2] + ch[4]) / 2))
    fill:SetHeight(TRACK_H * (ch[4] - ch[2]))
    local function UpdateFill()
        local mn, mx = s:GetMinMaxValues()
        local pct = (mx > mn) and ((s:GetValue() - mn) / (mx - mn)) or 0
        pct = math.max(0.01, math.min(1, pct))
        local w = s:GetWidth() or 0
        if w <= 0 then return end
        local long = math.max(1, kw * kk / 2 + (w - kw * kk) * pct)
        fill:SetWidth(long)
        fill:SetTexCoord(0, math.min(1, long / w), 0, 1)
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
            mark()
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
    return row
end

local CONTROL_W = 210

local function CloseList(self)
    if self.list then self.list:Hide() end
end

local LIST_H = 28
local function OpenList(self, btn, items, cur, pick)
    local pop = self.list
    if pop and pop:IsShown() and pop.owner == btn then pop:Hide() return end
    if not pop then
        pop = CreateFrame("Button", nil, self.frame)
        pop.padModal = true
        pop:SetAllPoints(self.frame)
        pop:SetFrameStrata("FULLSCREEN_DIALOG")
        pop:RegisterForClicks("AnyUp")
        pop:SetScript("OnClick", pop.Hide)
        pop.box = Inset(pop)
        pop.box:EnableMouse(true)
        local bg = pop.box:CreateTexture(nil, "BACKGROUND", nil, -8)
        bg:SetPoint("TOPLEFT", pop.box, "TOPLEFT", 3, -3)
        bg:SetPoint("BOTTOMRIGHT", pop.box, "BOTTOMRIGHT", -3, 3)
        bg:SetColorTexture(0.05, 0.04, 0.03, 0.96)
        pop.rows = {}
        self.list = pop
    end
    pop.owner = btn
    for i, it in ipairs(items) do
        local r = pop.rows[i]
        if not r then
            r = CreateFrame("Button", nil, pop.box)
            r:SetHeight(LIST_H)
            r:SetPoint("TOPLEFT", pop.box, "TOPLEFT", 6, -6 - (i - 1) * LIST_H)
            r:SetPoint("RIGHT", pop.box, "RIGHT", -6, 0)
            r.text = Text(r, 14)
            r.text:SetPoint("LEFT", r, "LEFT", 10, 0)
            r.text:SetPoint("RIGHT", r, "RIGHT", -6, 0)
            r.text:SetJustifyH("LEFT")
            r.text:SetWordWrap(false)
            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints(r)
            hl:SetColorTexture(1, 0.9, 0.7, 0.10)
            pop.rows[i] = r
        end
        r.text:SetText(it.text)
        C.Paint(r.text, it.value == cur and "title" or "text")
        r:SetScript("OnClick", function() pop:Hide(); pick(it.value) end)
        r:Show()
    end
    for i = #items + 1, #pop.rows do pop.rows[i]:Hide() end
    pop.box:ClearAllPoints()
    pop.box:SetPoint("TOPRIGHT", btn, "BOTTOMRIGHT", 0, 2)
    pop.box:SetSize(btn:GetWidth(), #items * LIST_H + 12)
    pop:Show()
end

local function DropButton(parent, width)
    local btn = LongButton(CreateFrame("Button", nil, parent), "dropdown_box")
    local e = Art().dropdown_box and Art().dropdown_box.base
    btn:SetSize(width, e and math.floor(width * e.h / e.w + 0.5) or 40)
    local val = Text(btn, 14)
    val:SetPoint("LEFT", btn, "LEFT", 16, 0)
    val:SetPoint("RIGHT", btn, "RIGHT", -42, 0)
    val:SetJustifyH("LEFT")
    val:SetWordWrap(false)
    btn.value = val
    return btn
end

local function Choice(self, page, label, list, names, get, set, desc)
    local row = Row(self, page, label, desc)
    for _, v in ipairs(list) do row.words = row.words .. " " .. tostring(names[v]):lower() end
    local btn = DropButton(row, CONTROL_W)
    btn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.Refresh = function() btn.value:SetText(names[get()] or tostring(get())) end
    btn:SetScript("OnClick", function()
        local items = {}
        for i, v in ipairs(list) do items[i] = { value = v, text = names[v] or tostring(v) } end
        OpenList(self, btn, items, get(), function(v)
            set(v)
            row.Refresh()
        end)
    end)
    return row
end

local BUTTON_H = 30
local function ActionButton(parent, label, primary, width, template)
    local widget = primary and "action_btn_primary" or "action_btn_secondary"
    local btn = CreateFrame("Button", nil, parent, template)
    btn:SetSize(width or 170, BUTTON_H)
    LongButton(btn, widget)
    local fs = Text(btn, 14, primary and "title" or "text")
    fs:SetPoint("CENTER", btn, "CENTER", 0, 1)
    fs:SetText(label)
    btn.label = fs
    local glow = C.Long(btn, btn, widget, "glow", "BACKGROUND", 1)
    glow:SetVertexColor(GLOW[1], GLOW[2], GLOW[3], 0.8)
    glow:SetBlendMode("ADD")
    glow:Hide()
    btn.glow = glow
    return btn
end

local covers = 0
local function ReloadButton(parent, label, width)
    local btn = ActionButton(parent, label, true, width)
    btn:RegisterForClicks("AnyUp")
    local armed, cover, sign = false, nil, nil
    local function Forward(event)
        return function(_, ...)
            local f = btn:GetScript(event)
            if f then f(btn, ...) end
        end
    end
    local function Build()
        covers = covers + 1
        cover = CreateFrame("Button", "GonkastUIReloadKey" .. covers, UIParent, "SecureActionButtonTemplate")
        cover:Hide()
        cover:RegisterForClicks("AnyUp")
        cover:SetAttribute("useOnKeyDown", false)
        cover:SetAttribute("type", "macro")
        cover:SetAttribute("macrotext", "/reload")
        for _, e in ipairs({ "PreClick", "PostClick", "OnMouseDown", "OnMouseUp" }) do cover:SetScript(e, Forward(e)) end
        cover:SetScript("OnEnter", function() btn:LockHighlight() end)
        cover:SetScript("OnLeave", function() btn:UnlockHighlight() end)
        cover:SetScript("OnHide", function() btn:UnlockHighlight() end)
        cover.padHome = parent
        if ns.Pad then ns.Pad.Window(cover) end
        btn.cover = cover
    end
    local function Place()
        if InCombatLockdown() then return end
        local left, bottom = btn:GetLeft(), btn:GetBottom()
        if not (armed and btn:IsVisible() and left and bottom) then
            sign = nil
            if cover and cover:IsShown() then
                cover:Hide()
                btn:SetAttribute("nodeignore", nil)
            end
            return
        end
        local scale, level = btn:GetEffectiveScale(), btn:GetFrameLevel()
        local now = table.concat({ left, bottom, scale, level }, " ")
        if now == sign then return end
        sign = now
        if not cover then Build() end
        cover:SetScale(scale / UIParent:GetEffectiveScale())
        cover:SetFrameStrata("FULLSCREEN_DIALOG")
        cover:SetFrameLevel(math.min(level + 10, 9990))
        cover:SetSize(btn:GetWidth(), btn:GetHeight())
        cover:ClearAllPoints()
        cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
        cover:Show()
        btn:SetAttribute("nodeignore", true)
    end
    local watch = CreateFrame("Frame", nil, btn)
    watch:SetScript("OnUpdate", Place)
    watch:SetScript("OnShow", Place)
    watch:SetScript("OnHide", Place)
    watch:RegisterEvent("PLAYER_REGEN_DISABLED")
    watch:SetScript("OnEvent", function()
        sign = nil
        if cover and not InCombatLockdown() then cover:Hide() end
    end)
    btn.Arm = function(on)
        armed = on and true or false
        Place()
    end
    return btn
end

local function ButtonRow(self, page, label, desc, text, onClick, primary)
    local row = Row(self, page, label, desc)
    local btn = ActionButton(row, text, primary, 160)
    btn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    btn:SetScript("OnClick", onClick)
    if row.desc then row.desc:SetPoint("RIGHT", btn, "LEFT", -10, 0) end
    row.button = btn
    return row
end

local function Check(self, page, label, get, set)
    local row = CreateFrame("Frame", nil, page)
    row:SetHeight(28)
    row.label, row.words = label, label:lower()
    local btn = CreateFrame("Button", nil, row)
    local on, w, h = ArtTex(btn, "checkbox_checked", "base", "ARTWORK")
    local off = ArtTex(btn, "checkbox_unchecked", "base", "ARTWORK")
    on:SetAllPoints(btn); off:SetAllPoints(btn)
    local hl = ArtTex(btn, "checkbox_unchecked", "hover_add", "HIGHLIGHT")
    Fit(hl, btn, "checkbox_unchecked", "hover_add"); hl:SetBlendMode("ADD")
    local k = 24 / h
    btn:SetSize(w * k, h * k)
    btn:SetPoint("LEFT", row, "LEFT", 0, 0)
    local fs = Text(row, 14)
    fs:SetPoint("LEFT", btn, "RIGHT", 9, 0)
    fs:SetText(label)
    row.text = fs
    btn:SetHitRectInsets(0, -170, 0, 0)
    row.Refresh = function()
        local v = get() and true or false
        on:SetShown(v); off:SetShown(not v)
    end
    btn:SetScript("OnClick", function()
        set(not get())
        row.Refresh()
        Click()
    end)
    row.button = btn
    tinsert(self.controls, row)
    return row
end

local function Radio(self, page, label, list, names, get, set, needsReload)
    local row = Row(self, page, label, nil, needsReload, 66)
    row.text:ClearAllPoints()
    row.text:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -9)
    local mark = Watch(self, row, get, needsReload)
    local prev, opts = nil, {}
    for _, v in ipairs(list) do
        row.words = row.words .. " " .. tostring(names[v] or v):lower()
        local b = CreateFrame("Button", nil, row)
        local on, w, h = ArtTex(b, "radio_checked", "base", "ARTWORK")
        local off = ArtTex(b, "radio_unchecked", "base", "ARTWORK")
        on:SetAllPoints(b); off:SetAllPoints(b)
        local k = 22 / h
        b:SetSize(w * k, h * k)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 18, 0) else b:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 9) end
        local t = Text(row, 14)
        t:SetPoint("LEFT", b, "RIGHT", 6, 0)
        t:SetText(names[v] or v)
        b:SetHitRectInsets(0, -44, -4, -4)
        b:SetScript("OnClick", function()
            if get() == v then return end
            set(v)
            mark()
            self:Refresh()
            Click()
        end)
        opts[#opts + 1] = { v = v, on = on, off = off, text = t, button = b }
        prev = t
    end
    row.options = opts
    row.Refresh = function()
        local cur = get()
        for _, o in ipairs(opts) do
            o.on:SetShown(cur == o.v); o.off:SetShown(cur ~= o.v)
            C.Paint(o.text, cur == o.v and "title" or "text")
        end
    end
    return row
end

local function Needs(row, used)
    local refresh = row.Refresh
    row.Refresh = function()
        refresh()
        row:SetAlpha(used() and 1 or 0.45)
    end
    return row
end

local function Column(page, x, y, width)
    local col = { x = x, y = y, w = width }
    col.Add = function(row, gap)
        if not row then return end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", page, "TOPLEFT", col.x, -col.y)
        row:SetWidth(col.w)
        local high = row.desc and row.desc:GetStringHeight()
        if ns.API.IsSafeNumber(high) and high > ONE_LINE then row:SetHeight(row:GetHeight() + high - ONE_LINE) end
        row.home = { page, col.x, col.y, col.w }
        col.y = col.y + row:GetHeight() + (gap or 0)
        return row
    end
    return col
end

local function Head(page, col, label)
    local row = CreateFrame("Frame", nil, page)
    row:SetHeight(24)
    local fs = Text(row, 13, "title")
    fs:SetPoint("LEFT", row, "LEFT", 0, 0)
    fs:SetText(label:upper())
    local line = row:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 12, 0)
    line:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    C.PaintLine(line, 0.6)
    col.y = col.y + (col.y > 0 and 12 or 4)
    col.Add(row, 2)
end

local function Note(page, col, text)
    local fs = Text(page, 13, "muted")
    fs:SetPoint("TOPLEFT", page, "TOPLEFT", col.x, -(col.y + 10))
    fs:SetWidth(col.w)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    local high = fs:GetStringHeight()
    col.y = col.y + 10 + math.max(14, ns.API.IsSafeNumber(high) and high or 0)
    return fs
end

local function Grid(self, page, col, list, make)
    local half, n = math.floor(col.w / 2), 0
    for _, it in ipairs(list) do
        if it then
            local c = Column(page, col.x + (n % 2) * half, col.y + math.floor(n / 2) * 30, half - 6)
            c.Add(make(it))
            n = n + 1
        end
    end
    col.y = col.y + math.ceil(n / 2) * 30
end

local function Module(self, page, name, label, desc)
    local m = ns:GetModule(name, true)
    if not m then return end
    local row
    row = Toggle(self, page, label,
        function() return m.db.profile.enabled ~= false end,
        function(v) m.db.profile.enabled = v; self:Refresh() end, true, desc)
    row.key = name
    return row
end

local function Percent(v) return math.floor(v * 100 + 0.5) .. "%" end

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
        { "row8", 0.27, 0.42, 0.60, 0.12 },
        { "shift", 0.10, 0.44, 0.04, 0.06 }, { "ctrl", 0.15, 0.36, 0.04, 0.06 }, { "alt", 0.15, 0.52, 0.04, 0.06 }, { "fourth", 0.20, 0.44, 0.04, 0.06 },
    },
    pad = { { "medal", 0.16, 0.40, 0.07, 0.16 }, { "row8", 0.25, 0.42, 0.60, 0.12 } },
}
local SCHEME_COLOR = {
    you = { 0.27, 0.55, 0.18 }, target = { 0.62, 0.16, 0.12 }, orb = { 0.55, 0.42, 0.26 },
    mob = { 0.42, 0.14, 0.11 }, bar = { 0.45, 0.40, 0.32 }, medal = { 0.75, 0.6, 0.3 },
    shift = { 0.42, 0.72, 1 }, ctrl = { 0.45, 1, 0.5 }, alt = { 1, 0.62, 0.25 }, fourth = { 1, 0.82, 0.36 },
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
    local e = Art().skin_preview_card_frame and Art().skin_preview_card_frame.base
    local cardW, step = 152, math.floor(cw / 2)
    local cardH = math.floor(cardW * ((e and e.h / e.w) or 0.7))
    local lineH = cardH + 54
    local hole = (e and e.hole) or { 0.10, 0.145, 0.90, 0.855 }
    local row = CreateFrame("Frame", nil, page)
    local cards = {}
    local mark = Watch(self, row, get, true)
    for i, it in ipairs(list) do
        local card = CreateFrame("Button", nil, page)
        card:SetSize(cardW, cardH)
        card:SetPoint("TOPLEFT", page, "TOPLEFT", ((i - 1) % 2) * step + (step - cardW) / 2, -(y + math.floor((i - 1) / 2) * lineH))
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
        local desc = Text(page, 12, "sub")
        desc:SetPoint("TOP", name, "BOTTOM", 0, -3)
        desc:SetWidth(step - 6)
        desc:SetJustifyH("CENTER")
        desc:SetWordWrap(true)
        desc:SetText(it[3])
        card:SetScript("OnClick", function()
            if get() == it[1] then return end
            set(it[1])
            mark()
            self:Refresh()
            Click()
        end)
        cards[i] = { v = it[1], glow = glow, name = name, button = card }
    end
    row.Refresh = function()
        local cur = get()
        for _, c in ipairs(cards) do
            c.glow:SetShown(cur == c.v)
            C.Paint(c.name, cur == c.v and "title" or "text")
        end
    end
    row.cards = cards
    row.Refresh()
    tinsert(self.controls, row)
    return math.ceil(#list / 2) * lineH, row
end

local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local SKIN_DESC = {
    walnut = "Carved dark wood, slate and wine red",
    iron = "Forged black iron and cold steel",
    dwarf = "Oak beams, steel fittings and green cloth",
    rexxar = "Dark wood, bound bone and stitched hide",
    hunter = "Green leather, bronze and spear steel",
    winter = "Frosted pine, old gold and red straps",
}
local SKIN_ICONS = { "Ability_Warrior_SavageBlow", "Spell_Fire_FlameBolt", "Spell_Nature_Rejuvenation", "Spell_Frost_FrostBolt02" }
local ROW_H, ROW_GAP, SEEN = 132, 14, 3
local HUD_X, HUD_K, HUD_LOW, NAME_X = 22, 0.47, 10, 22
local RING_W, RING_EDGE = 100, 18
local ROW_PAD = 14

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
    local top = ROW_H - HUD_LOW - orb.h * HUD_K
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
            SkinPiece(area, skin, f.tex .. "_over", x, y, w, h, 3)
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
        local bx, by, bw, bh = At(C.BadgeBox(badge))
        SkinPiece(area, skin, "icon/" .. faction:lower(), bx, by, bw, bh, 7)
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
    local h = RING_W * info.h / info.w
    local x, y = cw - RING_EDGE - RING_W, (ROW_H - h) / 2
    WorldArt(area, SkinHole(area, skin, key, x, y, RING_W, h))
    SkinPiece(area, skin, key .. "_innershadow", x, y, RING_W, h, 5)
    SkinPiece(area, skin, key, x, y, RING_W, h, 6, true)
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
    row:SetPoint("TOPLEFT", page, "TOPLEFT", ROW_PAD, -y)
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
    SkinMap(area, skin, cw)
    row.name = Text(area, 18)
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", NAME_X, -12)
    row.name:SetText(name)
    local desc = Text(area, 12, "sub")
    desc:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    desc:SetJustifyH("LEFT")
    desc:SetText(SKIN_DESC[skin] or "")
    row.state = Text(area, 12, "title")
    row.state:SetPoint("BOTTOMLEFT", row.name, "BOTTOMRIGHT", 10, 1)
    row.glow = EdgeGlow(row)
    return row
end

local FULL = CW

local function Group(name) return ns:GetModule(name, true) end

local function BuildSkin(self, page)
    local p = ns.db.profile
    local rows = {}
    local group = CreateFrame("Frame", nil, page)
    local mark = Watch(self, group, function() return p.skin end, true)
    group.Refresh = function()
        local chosen = C.SkinName(p.skin) and p.skin or C.Skins[1][1]
        for key, row in pairs(rows) do
            local on, used = key == chosen, key == C.Skin()
            row.glow:SetShown(on)
            C.Paint(row.name, on and "title" or "text")
            row.state:SetText(used and "In use" or on and "Apply & Reload to use it" or "")
        end
    end
    local step, seen = ROW_H + ROW_GAP, SEEN * ROW_H + (SEEN - 1) * ROW_GAP + 2 * ROW_PAD
    local list = {}
    local panel = CreateFrame("Frame", nil, page)
    panel:SetPoint("TOPLEFT", page, "TOPLEFT", -ROW_PAD - 6, ROW_PAD)
    panel:SetSize(FULL + ROW_PAD + 14, seen + 12)
    ns.WindowKit.Scroller(list, panel, step)
    list.child:SetWidth(FULL + ROW_PAD)
    list.Fit(seen, #C.Skins * step - ROW_GAP + 2 * ROW_PAD)
    local left = 0
    local function Glide(f, el)
        local part = math.abs(left) < 0.005 and left or left * (1 - math.exp(-16 * el))
        left = left - part
        list.Wheel(part)
        if left == 0 then f:SetScript("OnUpdate", nil) end
    end
    panel:SetScript("OnMouseWheel", function(_, d)
        if left * d < 0 then left = 0 end
        left = math.max(-SEEN, math.min(SEEN, left + d))
        panel:SetScript("OnUpdate", Glide)
    end)
    local function Seek()
        left = 0
        list.Top()
        list.Fit(seen, #C.Skins * step - ROW_GAP + 2 * ROW_PAD)
        for i, s in ipairs(C.Skins) do
            if s[1] == (C.SkinName(p.skin) and p.skin or C.Skins[1][1]) then list.Wheel(2 - i) end
        end
    end
    panel:SetScript("OnShow", Seek)
    page.list = list
    for i, s in ipairs(C.Skins) do
        local row = SkinRow(list.child, s[1], s[2], ROW_PAD + (i - 1) * step, FULL - 14)
        row:SetScript("OnClick", function()
            if p.skin == s[1] then return end
            p.skin = s[1]
            mark()
            group.Refresh()
            Click()
        end)
        rows[s[1]] = row
    end
    page.rows = rows
    tinsert(self.controls, group)
end

local function BuildSize(self, page, col)
    local p = ns.db.profile
    Head(page, col, "Size")
    col.Add(Slider(self, page, "HUD scale", 0.6, 1.2, 0.05, C.HudScale, C.SetHudScale, Percent, nil, "Size of the whole interface"))
    Head(page, col, "Shadows")
    col.Add(Slider(self, page, "Shadows", 0, 1, 0.05,
        function() return p.shadowAlpha or 1 end, function(v) p.shadowAlpha = v end, Percent, true, "How dark they are"))
    col.Add(Slider(self, page, "Shadow size", 0, 12, 1,
        function() return C.ShadowSize() end, function(v) p.shadowSize = v end,
        function(v) return math.floor(v + 0.5) .. " px" end, true, "How far it spreads"))
    col.Add(Toggle(self, page, "Inner shadows",
        function() return p.innerShadow ~= false end, function(v) p.innerShadow = v end, true, "Depth inside bars and icons"))
    Head(page, col, "Effects")
    col.Add(Toggle(self, page, "Combat animations",
        function() return p.juice ~= false end, function(v) p.juice = v end, nil, "Bars slide and ready abilities shine"))
    col.Add(ButtonRow(self, page, "Default look", "Shadows and text go back to how they came", "Reset Look",
        function() StaticPopup_Show("GONKASTUI_RESET_LOOK") end))
end

local function BuildText(self, page, col)
    local f = ns.db.profile.font
    local function live(key) return function(v) f[key] = v; C.RestyleAll(); if self.RestyleOwn then self:RestyleOwn() end end end
    local function names(tbl)
        local t = {}
        for k, v in pairs(tbl) do t[k] = (v.name or k):gsub(" %(.*", ""):gsub("^%l", string.upper) end
        return t
    end
    local function get(key) return function() return C.FontSettings()[key] end end
    col.Add(Choice(self, page, "Font", C.FontFaceOrder, names(C.FontFaces), get("face"), live("face")))
    col.Add(Choice(self, page, "Text style", C.FontStyleOrder, names(C.FontStyles), get("style"), live("style")))
    col.Add(Choice(self, page, "Text color", C.PaletteOrder, names(C.Palettes), get("palette"), live("palette")))
    col.Add(Slider(self, page, "Text size", -2, 4, 1, get("size"), live("size"),
        function(v) return (v > 0 and "+" or "") .. v end))
    col.Add(Slider(self, page, "Text opacity", 0.6, 1, 0.05, get("alpha"), live("alpha"), Percent))
end

local function BuildLayout(self, page, col)
    local h, cards = ChoiceCards(self, page, col.y + 8, FULL, {
        { "classic", "Classic", "You at the bottom, target on top" },
        { "split", "Split", "Your frame's right side is the target" },
        { "corners", "Corners", "You bottom-left, target top-right" },
        { "plates", "Nameplates", "Frames on you and on your target" },
    }, function() return C.Layout() end, C.ChooseLayout)
    page.cards = cards.cards
    col.y = col.y + h + 14
    col.Add(ButtonRow(self, page, "Move and resize the pieces", "Choosing a layout resets them", "Edit Mode",
        function() ns:SlashCommand("edit") end, true))
    if self.Welcome then
        col.Add(ButtonRow(self, page, "Welcome", "Set everything up step by step", "Open",
            function() self:Welcome() end))
    end
end

local function BuildPortrait(self, page, col)
    local uf = Group("UnitFrames")
    if not uf then return end
    local function live(key)
        return function(v)
            uf.db.profile[key] = v
            if uf.AimPortraits then uf.AimPortraits() end
        end
    end
    col.Add(Slider(self, page, "Face height", -0.3, 0.3, 0.01,
        function() return uf.db.profile.portraitY end, live("portraitY"),
        function(v) return ("%+d"):format(math.floor(v * 100 + 0.5)) end, nil, "Moves the face up or down"))
    col.Add(Slider(self, page, "Face size", 0.8, 2, 0.05,
        function() return uf.db.profile.portraitZoom end, live("portraitZoom"), Percent, nil, "Brings the face closer"))
end

local function BuildFrames(self, page, col)
    local uf, cb = Group("UnitFrames"), Group("CastBar")
    Head(page, col, "You and your target")
    if cb then
        local row = Radio(self, page, "Your casts and your target's", { "bar", "health", "off" },
            { bar = "Separate bar", health = "Fill the health bar", off = "Off" },
            function() return cb.db.profile.enabled == false and "off" or cb.db.profile.castStyle end,
            function(v)
                cb.db.profile.enabled = v ~= "off"
                if v ~= "off" then
                    if cb:IsEnabled() then cb:SetStyle(v) else cb.db.profile.castStyle = v end
                end
                MarkReload(self, "CastBar", (v ~= "off") ~= (cb:IsEnabled() and true or false))
            end)
        row.words = row.words .. " cast bar"
        col.Add(row)
    end
    if uf then
        col.Add(Toggle(self, page, "Shields and incoming heals",
            function() return uf.db.profile.shields ~= false end,
            function(v) if uf:IsEnabled() then uf:SetShields(v) else uf.db.profile.shields = v end end,
            nil, "Over the health bars"))
    end
    if not uf then return end
    BuildPortrait(self, page, col)
    Head(page, col, "Your group")
    for _, it in ipairs({ { "raid", "Raid frames", "Off: the game's own raid frames" }, { "arena", "Arena frames", "Off: the game's own arena frames" } }) do
        col.Add(Toggle(self, page, it[2], function() return uf.db.profile[it[1]] ~= false end,
            function(v) uf.db.profile[it[1]] = v end, true, it[3]))
    end
end

local function BuildAuras(self, page, col)
    local au = Group("Auras")
    if not au then return end
    local p, plates = au.db.profile, C.Layout() == "plates"
    page.reloads = true
    local function used() return p.enabled ~= false end
    local function Kind(key, label, desc)
        Needs(col.Add(Toggle(self, page, label, function() return p[key] ~= false end,
            function(v) p[key] = v end, true, desc)), used)
    end
    Head(page, col, "On you")
    Kind("playerBuffs", "Your buffs", plates and "By your frame" or "The short ones, by your frame")
    Kind("playerDebuffs", "Your debuffs", "By your frame")
    Head(page, col, "On your target")
    Kind("targetBuffs", "Target buffs", "By its frame")
    Kind("targetDebuffs", "Target debuffs", "By its frame")
    Note(page, col, "These need a reload to change.")
end

local function BuildPlates(self, page, col)
    local np, uf = Group("NamePlates"), Group("UnitFrames")
    if not np then return end
    local p = np.db.profile
    col.Add(Toggle(self, page, "Allies: name only", function() return p.friendlyNameOnly ~= false end,
        function(v) if np:IsEnabled() and np.SetNameOnly then np:SetNameOnly(v) else p.friendlyNameOnly = v end end,
        nil, "No health bar over friendly players"))
    col.Add(Slider(self, page, "Size", 0.7, 1.5, 0.05, function() return p.size or 1 end,
        function(v) if np:IsEnabled() then np:SetSize(v) else p.size = v end end, Percent, nil,
        "Bar, name and icons"))
    if np.Stacking and np.Stacking() ~= nil then
        col.Add(Toggle(self, page, "Stack enemy nameplates", function() return np.Stacking() end,
            function(v) np:SetStacking(v) end, nil, "Moves them apart so they don't overlap"))
        Needs(col.Add(Radio(self, page, "Space between them", { "close", "normal", "wide" },
            { close = "Close", normal = "Normal", wide = "Wide" },
            function() return p.spacing or "normal" end,
            function(v) if np:IsEnabled() then np:SetSpacing(v) else p.spacing = v end end)), function() return np.Stacking() end)
    end
    if np.SetCastStyle then
        col.Add(Radio(self, page, "Enemy cast bars", { "bar", "line", "off" }, { bar = "With icon", line = "Thin line", off = "Off" },
            function() return p.castBar or "bar" end,
            function(v) if np:IsEnabled() then np:SetCastStyle(v) else p.castBar = v end end))
    end
    col.Add(Toggle(self, page, "Threat warning", function() return p.threat ~= false end,
        function(v)
            for _, m in pairs({ np, uf }) do
                if m:IsEnabled() and m.SetThreat then m:SetThreat(v) else m.db.profile.threat = v end
            end
        end, nil, "Red: it's on you, or you lost it as a tank"))
end

local function BuildPlateIcons(self, page, col)
    local np = Group("NamePlates")
    if not np then return end
    local p = np.db.profile
    local function aura(key, label, desc)
        return col.Add(Toggle(self, page, label, function() return p[key] ~= false end,
            function(v) p[key] = v; if np:IsEnabled() then np:ApplyAuras() end end, nil, desc))
    end
    aura("plateDebuffs", "Your debuffs on enemies", "Over the name")
    aura("plateControl", "Crowd control on enemies", "Bigger, on the right")
    aura("plateBuffs", "Enemy buffs", "On the left: the important ones")
    Needs(aura("aurasTargetOnly", "Only on your target", "Off shows them on every enemy"),
        function() return p.plateDebuffs or p.plateControl or p.plateBuffs end)
    if C.Layout() == "plates" then Note(page, col, "Your target's own icons: Unit frames, Buffs.") end
end

local function BuildBars(self, page, col)
    local p, ab = ns.db.profile, Group("ActionBars")
    local list = {
        { "paged", "Paged", "8 buttons; Alt + wheel turns the page" },
        { "stacked", "Stacked", "3 bars of 12 buttons" },
        { "dynamic", "Dynamic", "8 buttons; hold a key to show another bar" },
        { "pad", "Controller", "Like Paged, played with your controller" },
    }
    local h, cards = ChoiceCards(self, page, col.y + 8, FULL, list,
        function() return C.BarMode() end, function(v) p.barMode = v end)
    page.cards = cards.cards
    col.y = col.y + h + 8
    if ab then
        local b = ab.db.profile
        Needs(col.Add(Toggle(self, page, "Honeycomb", function() return b.comb ~= false end,
            function(v) b.comb = v end, true, "Only in the Nameplates layout, without Stacked")),
            function() return C.Layout() == "plates" and C.BarMode() ~= "stacked" end)
    end
    if _G.C_GamePad and not _G.ConsolePort then
        col.Add(Toggle(self, page, "Use a controller", function() return GetCVar("GamePadEnable") == "1" end,
            function(v) SetCVar("GamePadEnable", v and "1" or "0") end, nil, "Turns on the game's own support; no other addon needed"))
    end
    if ns.Pad and ns.Pad.Native() then
        Note(page, col, "Controller: hold LT, RT or both for the other bars, in every style.")
        Note(page, col, "LB + RB and left or right on the d-pad turns the page.")
    end
    local blocker, _
    if ab and ab.GetStandDown then _, blocker = ab:GetStandDown() end
    if blocker then
        C.Paint(Note(page, col, "Hidden while " .. blocker .. " is on. Turn it off in the game's AddOns list and reload."), "ready")
    end
end

local function BuildDynamic(self, page, col)
    local ab = Group("ActionBars")
    if not ab then return end
    local p = ab.db.profile
    local function used() return C.BarMode() == "dynamic" end
    Needs(col.Add(Toggle(self, page, "Diamonds next to the bar", function() return p.modGems ~= false end,
        function(v) p.modGems = v; ab:ApplyModGems() end, nil, "Show which keys you are holding")), used)
    Needs(col.Add(Toggle(self, page, "Mouse buttons 4 and 5", function() return p.mouseHold ~= false end,
        function(v) p.mouseHold = v; ab:ApplyMouseHold() end, nil, "Hold one to change bars. Off: use Alt")), used)
    Note(page, col, "Only for the Dynamic bar: choose it in Buttons.")
    Note(page, col, "Keys: Shift, Ctrl, mouse 4 or mouse 5.")
    Note(page, col, "Controller: LT, LB, RT or RB.")
end

local function BuildRadial(self, page, col)
    local m = Group("Radial")
    if not m then return end
    local p = m.db.profile
    col.Add(Radio(self, page, "Shape", { "arc", "crown" }, { arc = "Arc, above your bars", crown = "Crown, in the center" },
        function() return p.style end, function(v) p.style = v end))
    Needs(col.Add(Toggle(self, page, "Hide the frames while it is open", function() return p.hideUnits end,
        function(v) p.hideUnits = v end, nil, "Yours and the target's; only with Arc")), function() return p.style == "arc" end)
    Note(page, col, "Right-click an entry of the menu to add it to Favorites or remove it.")
end

local function BuildLoot(self, page, col)
    local m = Group("Loot")
    if not m then return end
    local p, plumber = m.db.profile, m.HasPlumber()
    local list = plumber and { "row", "plumber", "game" } or { "row", "game" }
    col.Add(Radio(self, page, "Loot window", list, { row = "GonkastUI row", plumber = "Plumber", game = "The game's own" },
        function() return m:Window() end, function(v) m:SetWindow(v) end, plumber))
    local function row() return m:Window() == "row" end
    Needs(col.Add(Slider(self, page, "Row size", 0.5, 1.5, 0.05, function() return p.rowScale end,
        function(v) m:SetSize("rowScale", v) end, Percent)), row)
    Needs(col.Add(Toggle(self, page, "Hide the rest while looting", function() return p.hide end,
        function(v) p.hide = v end, nil, "Never in combat")), row)
    col.Add(Toggle(self, page, "Auto loot", function() return GetCVarBool("autoLootDefault") end,
        function(v) SetCVar("autoLootDefault", v and "1" or "0") end, nil, "The row shows only what is left"))
    Needs(col.Add(Toggle(self, page, "Take everything in combat", function() return p.combat end,
        function(v) p.combat = v end, nil, "The row shows what could not be taken")), row)
    col.Add(ButtonRow(self, page, "Try it", "Made-up loot, to see both. Escape closes it", "Test loot", function() m:Test() end))
end

local function BuildNotices(self, page, col)
    local m = Group("Loot")
    if not m then return end
    local p, plumber = m.db.profile, m.HasPlumber()
    col.Add(Toggle(self, page, "Loot notices", function() return p.notices end,
        function(v) p.notices = v end, nil,
        plumber and "On the right. Plumber shows its own" or "What you pick up or win, on the right"))
    Needs(col.Add(Slider(self, page, "Notices size", 0.5, 1.5, 0.05, function() return p.feedScale end,
        function(v) m:SetSize("feedScale", v) end, Percent)), function() return p.notices end)
    if m.RollWindow then
        local own = m.HasNeed() and { "gonkast", "need", "game" } or { "gonkast", "game" }
        col.Add(Radio(self, page, "Loot rolls", own, { gonkast = "GonkastUI cards", need = "Need", game = "The game's own" },
            function() return m:RollWindow() end, function(v) if m:IsEnabled() then m:SetRolls(v) else p.rolls = v end end))
    end
    col.Add(ButtonRow(self, page, "Try it", "Made-up loot, to see both. Escape closes it", "Test loot", function() m:Test() end))
end

local function BuildDialogue(self, page, col)
    local m = Group("Dialogue")
    if not m then return end
    local p, plumber = m.db.profile, m.HasPlumber()
    local list = plumber and { "gonkast", "plumber", "game" } or { "gonkast", "game" }
    col.Add(Radio(self, page, "When an NPC talks to you", list, { gonkast = "GonkastUI text", plumber = "Plumber", game = "The game's own" },
        function() return m:Window() end, function(v) m:SetWindow(v) end, plumber))
    col.Add(Toggle(self, page, "Light up the words being read", function() return p.follow end,
        function(v) p.follow = v end, nil, "The title color moves along the text at the pace of the voice"))
    col.Add(Slider(self, page, "Text size", 0.4, 1.5, 0.05, function() return p.scale end,
        function(v) if m:IsEnabled() then m:SetSize(v) else p.scale = v end end, Percent))
    col.Add(ButtonRow(self, page, "Where it goes", "Shows the texts: drag them with the mouse", "Show & move", function() if m:IsEnabled() then m:Test() end end))
end

local function HasVoices()
    local m = Group("Dialogue")
    return m ~= nil and (m.HasBirdy() or m.HasNarrator())
end

local function BuildVoices(self, page, col)
    local m = Group("Dialogue")
    local p = m.db.profile
    if m.HasBirdy() then
        col.Add(Toggle(self, page, "Birdy in the same style", function() return p.birdy end,
            function(v) p.birdy = v; if m:IsEnabled() then m:ApplyBirdy() end end, nil, "Off: Birdy's own bubble, over the bird"))
        col.Add(Radio(self, page, "Birdy has a story for you", { "often", "normal", "rare", "never" },
            { often = "Often", normal = "Sometimes", rare = "Rarely", never = "Never" },
            function() return p.stories end, function(v) m:SetStories(v) end))
    end
    if m.HasNarrator() then
        local voice = _G.QuestNarratorAPI
        col.Add(Toggle(self, page, "Narrator in the same style", function() return p.narrator end,
            function(v) voice.Stop(); p.narrator = v end, nil, "What it reads. Point at it to pause or stop"))
        col.Add(ButtonRow(self, page, "Voices and reading", "With which voices and how fast", "Open", function() voice.OpenOptions() end))
        if voice and voice.OpenRecent then
            col.Add(ButtonRow(self, page, "Recently read", "Hear a quest or a conversation again", "Open", function() voice.OpenRecent() end))
        end
    end
end

local function Glass()
    local g = Group("Chat") and ns.Chat
    local core = g and g[1]
    if core and core.db then return core, g[2] end
end
local function GlassSetting(key)
    return function() return Glass().db.profile[key] end, function(v)
        local core, K = Glass()
        core.db.profile[key] = v
        core:Dispatch(K.ACTIONS.UpdateConfig(key))
    end
end
local function GlassSlider(self, page, col, key, label, min, max, step, fmt, desc)
    local get, set = GlassSetting(key)
    col.Add(Slider(self, page, label, min, max, step, get, set, fmt, nil, desc))
end
local function GlassToggle(self, page, col, key, label, desc)
    local get, set = GlassSetting(key)
    col.Add(Toggle(self, page, label, get, set, nil, desc))
end

local function BuildChatLook(self, page, col)
    if not Glass() then Note(page, col, "The chat module is off.") return end
    GlassSlider(self, page, col, "messageFontSize", "Message size", 9, 24, 1)
    GlassSlider(self, page, col, "editBoxFontSize", "Size of what you type", 9, 24, 1)
    GlassSlider(self, page, col, "frameWidth", "Width", 300, 800, 10)
    GlassSlider(self, page, col, "frameHeight", "Height", 100, 600, 10)
    GlassSlider(self, page, col, "chatBackgroundOpacity", "Background", 0, 1, 0.05, Percent, "Behind each message")
    col.Add(ButtonRow(self, page, "Where it goes", "Drag it with the mouse", "Edit Mode", function()
        local edit = Group("EditMode")
        if edit then edit:Open() end
    end))
end

local function BuildChatMessages(self, page, col)
    if not Glass() then Note(page, col, "The chat module is off.") return end
    local fades, setFades = GlassSetting("messageFade")
    local _, setTabs = GlassSetting("tabBarFade")
    local function fading() return fades() ~= false end
    col.Add(Toggle(self, page, "Always visible", function() return not fading() end, function(v)
        setFades(not v)
        setTabs(not v)
    end, nil, "Messages and tabs never fade"))
    local hold, setHold = GlassSetting("chatHoldTime")
    col.Add(Needs(Slider(self, page, "Time before they fade", 2, 60, 1, hold, setHold, function(v) return ("%d s"):format(v) end), fading))
    local over, setOver = GlassSetting("chatShowOnMouseOver")
    col.Add(Needs(Toggle(self, page, "Show them with the mouse over", over, setOver), fading))
    GlassToggle(self, page, col, "shortChannelNames", "Short channel names", "For new messages")
    GlassToggle(self, page, col, "keepHistory", "Keep chat history", "Messages are still there after a reload")
    GlassToggle(self, page, col, "mouseOverTooltips", "Item tooltips with the mouse over")
    col.Add(ButtonRow(self, page, "More settings", "Tabs, whispers and everything else", "Open", function()
        local config = Glass():GetModule("Config", true)
        if config and config.OnSlashCommand then
            self.frame:Hide()
            config:OnSlashCommand("")
        end
    end))
    Note(page, col, "They open in their own window. Also: /gchat.")
end

local function Modules(list)
    return function(self, page, col)
        page.reloads = true
        for _, it in ipairs(list) do
            if type(it) == "string" then Head(page, col, it)
            elseif type(it) == "function" then it(self, page, col) else
                local row = Module(self, page, it[1], it[2], it[3])
                if row and it[4] then Needs(row, function() return ns:GetModule(it[4], true).db.profile.enabled ~= false end) end
                col.Add(row)
            end
        end
        Note(page, col, "These need a reload to change.")
    end
end

local function ClockRow(self, page, col)
    local m = Group("Minimap")
    if not m then return end
    col.Add(Toggle(self, page, "Clock", function() return m.db.profile.clock ~= false end,
        function(v) m.db.profile.clock = v; m:ShowClock() end, nil, "The time, under the name of the zone"))
end

local function BuildQuests(self, page, col)
    local m = Group("Tracker")
    if not m then Note(page, col, "The quest tracker is off.") return end
    local p = m.db.profile
    col.Add(Slider(self, page, "Background", 0, 1, 0.05, function() return p.background end,
        function(v) m:SetBackground(v) end, Percent, nil, "A soft shade behind them"))
    if not _G.QuestieLoader then
        Note(page, col, "With the Questie addon, the tracker also gets quest levels, distances and its menu.")
        return
    end
    Head(page, col, "Questie")
    col.Add(Toggle(self, page, "Use Questie in the tracker", function() return p.questie end,
        function(v) p.questie = v; MarkReload(self, "Tracker") end, nil,
        "Levels, distances and its menu"))
    col.Add(Needs(Toggle(self, page, "Nearest quests first", function() return p.nearest end,
        function(v) p.nearest = v; m:Refresh() end, nil, "They change place as you move"), function() return p.questie end))
    Note(page, col, "The first one needs a reload to change.")
end

local function BuildCharacter(self, page, col)
    local m = Group("Character")
    if not m then return end
    local p = m.db.profile
    col.Add(Radio(self, page, "Style", { "circle", "classic", "hall", "ring" }, { circle = "Circle", classic = "Classic", hall = "Honeycomb", ring = "Hexagon ring" },
        function() return p.style end, function(v) p.style = v end, true)).words = "character window style circle classic honeycomb hexagon ring"
    Note(page, col, "Your gear, what else fits, and your attributes. It needs Bags.")
end

local function BuildHides(self, page, col)
    local m, cam = Group("Fader"), Group("Camera")
    if not m then return end
    local p, layout = m.db.profile, C.Layout()
    col.Add(Toggle(self, page, "Explorer Mode", function() return m:IsExplorer() end,
        function(v) if m:SetExplorer(v) then MarkReload(self, "Fader") end end, nil,
        "Hides what you choose when you don't need it"))
    Head(page, col, "What it hides")
    local function used() return m:IsExplorer() end
    Grid(self, page, col, {
        { "bars", "Action bars" }, { "player", layout == "split" and "Your frame and target" or layout == "plates" and "Your frame and pet" or "Your frame" },
        layout ~= "plates" and { "pet", "Pet frame" } or false, { "buffs", layout == "plates" and "Top-right buffs" or "Buffs and debuffs" },
        layout == "plates" and { "feet", "Buffs at your feet" } or false,
        { "tracker", "Quest tracker" }, { "chat", "Chat" }, { "minimap", "Minimap" }, { "micro", "Menu buttons" },
        _G.BirdyPerch and { "birdy", "Birdy, with your frame" } or false,
    }, function(it)
        return Needs(Check(self, page, it[2], function() return p.parts[it[1]] ~= false end,
            function(v) p.parts[it[1]] = v; m:Reapply() end), used)
    end)
    col.y = col.y + 10
    col.Add(Slider(self, page, "Opacity when hidden", 0, 0.8, 0.05,
        function() return p.hiddenAlpha end, function(v) p.hiddenAlpha = v; m:Reapply() end, Percent))
    col.Add(Toggle(self, page, cam and ns:IsAddOnEnabled("DialogueUI") and "Hidden while flying or talking" or "Hidden while flying",
        function() return p.flying ~= false end, function(v) p.flying = v; m:Reapply() end, nil, "Even with a target"))
    if ns.Pad and ns.Pad.Native() then
        col.Add(Needs(Toggle(self, page, "Cleaner with the gamepad", function() return p.pad ~= false end,
            function(v) p.pad = v; m:Reapply() end, nil, "Each button brings back only its own part"), used))
    end
end

local function BuildReturns(self, page, col)
    local m = Group("Fader")
    if not m then return end
    local p = m.db.profile
    Head(page, col, "The screen comes back with")
    Grid(self, page, col, {
        { "combat", "Entering combat" }, { "target", "A target you can attack" }, { "friendly", "Any target, friends too" },
        { "mouseover", "Mouse over a hidden part" },
        { "dungeons", "In a dungeon or raid" }, { "pvp", "In a battleground or arena" }, { "casting", "Casting a spell" }, { "power", "Power not full" },
    }, function(it)
        return Check(self, page, it[2], function() return p[it[1]] ~= false end, function(v) p[it[1]] = v; m:Reapply() end)
    end)
    col.y = col.y + 10
    col.Add(Needs(Toggle(self, page, "Hide again after the last boss", function() return p.cleared ~= false end,
        function(v) p.cleared = v; m:Reapply() end, nil, "In dungeons and raids"), function() return p.dungeons ~= false end))
    col.Add(Slider(self, page, "Health below", 0, 1, 0.05,
        function() return p.lowHealth end, function(v) p.lowHealth = v end,
        function(v) return v <= 0 and "Never" or Percent(v) end))
    col.Add(Slider(self, page, "Wait before hiding", 0.5, 5, 0.5,
        function() return p.hold end, function(v) p.hold = v end, function(v) return ("%.1f s"):format(v) end))
    Note(page, col, "The chat also comes back when a message arrives.")
end

local function BuildCamera(self, page, col)
    local cam = Group("Camera")
    if not cam then return end
    local p = cam.db.profile
    col.Add(Toggle(self, page, "Dynamic camera", function() return p.on ~= false end,
        function(v) if cam:IsEnabled() and cam.SetOn then cam:SetOn(v) else p.on = v end end,
        nil, "Centered, with pitch; follows your layout"))
    col.Add(Toggle(self, page, "Conversation camera", function() return p.talk ~= false end,
        function(v) cam:SetTalk(v) end, nil, "Frames the NPC, and eases in while you read a book"))
end

local function BuildProfiles(self, page, col)
    local db, picked = ns.db, nil
    local function Current() return db.GetCurrentProfile and db:GetCurrentProfile() or "Default" end
    local function List(others)
        local all, out, cur = {}, {}, Current()
        if db.GetProfiles then db:GetProfiles(all) end
        if #all == 0 then all[1] = cur end
        table.sort(all)
        for _, n in ipairs(all) do
            if not others or n ~= cur then out[#out + 1] = { value = n, text = n } end
        end
        return out
    end
    local function Use(name)
        if not db.SetProfile or name == Current() then return end
        db:SetProfile(name)
        MarkReload(self, "profile")
        self:Refresh()
    end
    local function CharKey()
        local n, r = UnitName("player") or "Character", GetRealmName and GetRealmName() or ""
        return r ~= "" and (n .. " - " .. r) or n
    end
    local function Pair(label, desc, a, onA, b, onB)
        local row = Row(self, page, label, desc, nil, 92)
        local one, two = ActionButton(row, a, false, 200), ActionButton(row, b, false, 200)
        one:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 9)
        two:SetPoint("LEFT", one, "RIGHT", 16, 0)
        one:SetScript("OnClick", onA)
        two:SetScript("OnClick", onB)
        row.words = (row.words .. " " .. a .. " " .. b):lower()
        return col.Add(row), one, two
    end
    local active = col.Add(Row(self, page, "Active profile", "The settings this character uses"))
    local drop = DropButton(active, 230)
    drop:SetPoint("RIGHT", active, "RIGHT", 0, 0)
    drop:SetScript("OnClick", function() OpenList(self, drop, List(), Current(), Use) end)
    active.Refresh = function() drop.value:SetText(Current()) end
    Pair("Who shares these settings", "One set for everyone, or one for this character",
        "Use Character Profile", function() Use(CharKey()) end, "Use Shared Default", function() Use("Default") end)
    local copy, del
    local other = Row(self, page, "Another profile", "To copy it or delete it", nil, 96)
    other.words = other.words .. " copy into active delete selected"
    col.Add(other)
    local pick = DropButton(other, 230)
    pick:SetPoint("TOPRIGHT", other, "TOPRIGHT", 0, -5)
    copy, del = ActionButton(other, "Copy Into Active", false, 200), ActionButton(other, "Delete Selected", false, 200)
    copy:SetPoint("BOTTOMLEFT", other, "BOTTOMLEFT", 0, 9)
    del:SetPoint("LEFT", copy, "RIGHT", 16, 0)
    other.Refresh = function()
        local list, found = List(true), false
        for _, it in ipairs(list) do found = found or it.value == picked end
        if not found then picked = list[1] and list[1].value end
        pick.value:SetText(picked or "No other profiles")
        for _, b in ipairs({ copy, del }) do
            b:SetEnabled(picked ~= nil)
            b:SetAlpha(picked and 1 or 0.45)
        end
    end
    pick:SetScript("OnClick", function()
        local list = List(true)
        if #list > 0 then OpenList(self, pick, list, picked, function(v) picked = v; other.Refresh() end) end
    end)
    copy:SetScript("OnClick", function()
        if not (picked and db.CopyProfile) then return end
        db:CopyProfile(picked)
        MarkReload(self, "profile")
        self:Refresh()
    end)
    del:SetScript("OnClick", function()
        if picked then StaticPopup_Show("GONKASTUI_DELETE_PROFILE", picked, nil, { name = picked, refresh = other.Refresh }) end
    end)
    col.Add(ButtonRow(self, page, "Start over", "Every setting of the active profile", "Reset Profile",
        function() StaticPopup_Show("GONKASTUI_RESET_ALL") end))
end

local function BuildHelp(self, page, col)
    if ns.Report then
        col.Add(ButtonRow(self, page, "Something not working?", "A text to copy with everything needed to fix it", "Make a report", function()
            self.frame:Hide()
            ns.Report.Toggle()
        end))
    end
    Note(page, col, "Also: /gui report. Nothing is sent on its own.")
    Note(page, col, "To turn off one part: /gui off <module>. To see the names: /gui status.")
    Note(page, col, "For the game's own interface, disable GonkastUI in the AddOns list.")
end

local function BuildTest(self, page, col)
    local t = Group("TestMode")
    if not t then return end
    local row = Radio(self, page, "Show made-up units", t.SCENES, t.SCENE_NAMES,
        function() return t.scene or "off" end,
        function(v)
            t:SetScene(v)
            if t.scene and self.frame then self.frame:Hide() end
        end)
    row.words = row.words .. " test mode"
    col.Add(row)
    Head(page, col, "Situations")
    for _, o in ipairs(t.OPTIONS) do
        col.Add(Check(self, page, o[2], function() return t.opt[o[1]] end,
            function(v) t.opt[o[1]] = v; t:Update() end), 0)
    end
    Note(page, col, "Ends on its own when combat starts. Also: /gui test")
end

local PARTS = {
    { "Combat", { "UnitFrames", "Unit frames" }, { "Auras", "Buffs and debuffs" }, { "CastBar", "Cast bars" }, { "NamePlates", "Nameplates" },
        { "ActionBars", "Action bars" }, { "Radial", "Radial menu" } },
    { "Map and menus", { "Minimap", "Minimap" }, { "StatusBars", "Experience wheel" }, { "MicroMenu", "Menu buttons" },
        { "Housing", "House layout" }, { "Tracker", "Quest tracker" }, { "WorldMap", "World map" }, { "GameMenu", "Game menu (Escape)" } },
    { "Windows", { "Bags", "Bags" }, { "Bank", "Bank", "Bags" }, { "Merchant", "Merchants", "Bags" }, { "Mail", "Mail", "Bags" },
        { "Character", "Character", "Bags" } },
    { "Loot, chat and the rest", { "Loot", "Loot" }, { "Dialogue", "Dialogue" }, { "Chat", "Chat" }, { "Tooltip", "Tooltips" },
        { "GroupAlerts", "Group alerts" }, { "MirrorTimers", "Breath and fatigue" }, { "PadAlert", "Controller notice" } },
}

local function PartOn(name)
    local m = Group(name)
    return m ~= nil and m.db.profile.enabled ~= false
end

local function PartCheck(self, page, name, label, needs)
    if not Group(name) then return end
    local mark
    local row = Check(self, page, label, function() return PartOn(name) end, function(v)
        Group(name).db.profile.enabled = v
        mark()
        self:Refresh()
    end)
    row.key, row.words = name, nil
    mark = Watch(self, row, function() return PartOn(name) end, true)
    if needs then
        row.text:SetText(label .. "  |cff9a8f7eneeds Bags|r")
        Needs(row, function() return PartOn(needs) end)
    end
    return row
end

local function BuildParts(self, page, col)
    page.reloads = true
    local half = math.floor(col.w / 2)
    local cols = { Column(page, col.x, col.y, half - 10), Column(page, col.x + half + 10, col.y, half - 10) }
    for i, group in ipairs(PARTS) do
        local c = cols[i <= 2 and 1 or 2]
        Head(page, c, group[1])
        for k = 2, #group do c.Add(PartCheck(self, page, group[k][1], group[k][2], group[k][3])) end
    end
    local right = cols[2]
    local fader, cam = Group("Fader"), Group("Camera")
    if fader then
        local row = Check(self, page, "Explorer Mode", function() return fader:IsExplorer() end,
            function(v) if fader:SetExplorer(v) then MarkReload(self, "Fader") end self:Refresh() end)
        row.words = nil
        right.Add(row)
    end
    if cam then
        local row = Check(self, page, "Dynamic camera", function() return cam.db.profile.on ~= false end,
            function(v) if cam:IsEnabled() and cam.SetOn then cam:SetOn(v) else cam.db.profile.on = v end self:Refresh() end)
        row.words = nil
        right.Add(row)
    end
    Note(page, cols[1], "Most need a reload to change.")
    col.y = math.max(cols[1].y, right.y)
end

local THEMES = {
    { key = "look", label = "Look", sub = "Skin, shadows and text", icon = "guild", tabs = {
        { "skin", "Skin", BuildSkin }, { "size", "Size & shadows", BuildSize }, { "text", "Text", BuildText } } },
    { key = "layout", label = "Layout", sub = "Where everything goes", icon = "housing", tabs = { { "layout", "Layout", BuildLayout } } },
    { key = "parts", label = "Parts on or off", sub = "Keep what you want", icon = "professions", tabs = { { "parts", "Parts", BuildParts } } },
    { key = "explorer", label = "Explorer & camera", sub = "A clean screen", icon = "groupfinder", tabs = {
        { "hides", "Explorer Mode", BuildHides }, { "returns", "What brings it back", BuildReturns }, { "camera", "Camera", BuildCamera } } },
    { key = "profiles", label = "Profiles & test", sub = "Save, copy and try", icon = "journal", tabs = {
        { "profiles", "Profiles", BuildProfiles }, { "test", "Test", BuildTest }, { "help", "Help", BuildHelp } } },
    { key = "unitframes", label = "Unit frames", sub = "You, your target and your group", module = "UnitFrames", icon = "character", tabs = {
        { "you", "Unit frames", BuildFrames }, { "buffs", "Buffs", BuildAuras, "Auras" } } },
    { key = "nameplates", label = "Nameplates", sub = "The bars over everyone's heads", module = "NamePlates", icon = "spells", tabs = {
        { "plates", "Bars", BuildPlates }, { "icons", "Buffs & debuffs", BuildPlateIcons } } },
    { key = "actionbars", label = "Action bars", sub = "Your spells and the radial menu", icon = "professions", tabs = {
        { "bars", "Buttons", BuildBars, "ActionBars" }, { "dynamic", "Dynamic bar", BuildDynamic, "ActionBars" },
        { "radial", "Radial menu", BuildRadial, "Radial" } } },
    { key = "minimap", label = "Minimap & quests", sub = "Map, buttons and quests", icon = "questlog", tabs = {
        { "map", "Minimap", Modules({
            { "Minimap", "Minimap", "Round, with your skin's frame" },
            ClockRow,
            { "MicroMenu", "Menu buttons", "The ring of buttons around the minimap" },
            { "Housing", "House layout", "On your own plot: just the map, with the house buttons around it" },
            { "StatusBars", "Experience wheel", "Experience, reputation and honor" },
            { "Tracker", "Quest tracker", "Your quests on the left" } }) },
        { "quests", "Quest tracker", BuildQuests, "Tracker" } } },
    { key = "character", label = "Character", sub = "Your gear and your attributes", module = "Character", icon = "equipment", tabs = { { "character", "Character", BuildCharacter } } },
    { key = "windows", label = "Bags & windows", sub = "The windows you open while you play", icon = "bags", tabs = {
        { "windows", "Windows", Modules({
            "Bags",
            { "Bags", "Bags", "One window for everything you carry" },
            { "Bank", "Bank", "Next to your bags. Needs Bags", "Bags" },
            { "Merchant", "Merchants", "Everything for sale at a glance. Needs Bags", "Bags" },
            { "Mail", "Mail", "Your letters and what they bring. Needs Bags", "Bags" },
            "Other windows",
            { "WorldMap", "World map", "Bigger, with your quests beside it" },
            { "GameMenu", "Game menu", "The window that opens with Escape" } }) } } },
    { key = "loot", label = "Loot & dialogue", sub = "What you pick up and who talks to you", icon = "money", tabs = {
        { "loot", "Loot window", BuildLoot, "Loot" }, { "notices", "Notices & rolls", BuildNotices, "Loot" }, { "dialogue", "Dialogue", BuildDialogue, "Dialogue" },
        { "voices", "Voices", BuildVoices, "Dialogue", HasVoices } } },
    { key = "alerts", label = "Tooltips & alerts", sub = "Descriptions and warnings", icon = "menu", tabs = {
        { "alerts", "Tooltips & alerts", Modules({
            { "Tooltip", "Tooltips", "Same frame as the rest of the HUD" },
            { "MirrorTimers", "Breath and fatigue", "The bars that appear under water" },
            { "GroupAlerts", "Group alerts", "Ready checks, invitations and summons" },
            { "PadAlert", "Controller notice", "When your controller connects or disconnects" } }) } } },
    { key = "chat", label = "Chat", sub = "Tabs, whispers and history", module = "Chat", icon = "shop", tabs = { { "chat", "Look", BuildChatLook }, { "messages", "Messages", BuildChatMessages } } },
}
local ALIAS = {
    skin = { "look", "skin" }, modules = { "parts", "parts" }, look = { "look", "size" }, tooltips = { "alerts", "alerts" }, dialogue = { "loot", "dialogue" }, test = { "profiles", "test" },
    bags = { "windows", "windows" },
}
local LINKS = {
    { "Skin", "Walnut, iron, dwarf, Rexxar, hunter or winter", "look", "skin", "theme style" },
    { "Parts on or off", "Every part of the interface on one page", "parts", "parts", "modules toggle disable enable switch" },
    { "HUD layout", "Classic, Split, Corners or Nameplates", "layout", "layout", "position move" },
    { "Action bar style", "Paged, Stacked, Dynamic or Controller", "actionbars", "bars", "buttons" },
}

local function Theme(key)
    for _, t in ipairs(THEMES) do if t.key == key then return t end end
end

StaticPopupDialogs["GONKASTUI_RESET_ALL"] = {
    text = "Reset every GonkastUI setting? Press Apply & Reload afterwards to finish.",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function() ns.db:ResetProfile() MarkReload(M, "profile") end,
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

M.MarkReload = function(self, key) MarkReload(self, key) end
M.ActionButton = ActionButton

local SCREEN = 1920

local function DrawBar(area, skin, el, name, dx, dy, pct, color)
    local f, r, k = el[name .. "-frame"], el[name .. "-fill"], MAP_W / SCREEN
    if not (f and r and r.track) then return end
    local t = r.track
    SkinPiece(area, skin, r.fillTex, (t.x + dx) * k, (t.y + dy) * k, t.w * k, t.h * k, 0):SetVertexColor(0.1, 0.1, 0.11)
    local fill = SkinPiece(area, skin, r.fillTex, (t.x + dx) * k, (t.y + dy) * k, t.w * k * pct, t.h * k, 1)
    local _, l, rr, top, b = C.Texture(r.fillTex, skin)
    if l then fill:SetTexCoord(l, l + (rr - l) * pct, top, b) end
    local c = color or r.color
    fill:SetVertexColor(c[1], c[2], c[3])
    SkinPiece(area, skin, f.tex, (f.x + dx) * k, (f.y + dy) * k, f.w * k, f.h * k, -1)
end

local function DrawFace(area, skin, el, dx, dy, tint)
    local o, k = el["player-portrait-frame"], MAP_W / SCREEN
    if not o then return end
    local back = SkinHole(area, skin, o.tex, (o.x + dx) * k, (o.y + dy) * k, o.w * k, o.h * k)
    back:SetVertexColor(tint[1], tint[2], tint[3])
    SkinPiece(area, skin, o.tex, (o.x + dx) * k, (o.y + dy) * k, o.w * k, o.h * k, 6)
end

local GREEN, RED = { 0.27, 0.46, 0.16 }, { 0.62, 0.14, 0.11 }
local FACE, FOE = { 0.16, 0.17, 0.2 }, { 0.3, 0.09, 0.07 }

local function DrawSlots(area, skin, x, y, size, step, n, first)
    local k, key = MAP_W / SCREEN, "skin/04_square_frame"
    for i = 1, n do
        local icon = area:CreateTexture(nil, "ARTWORK", nil, 1)
        icon:SetTexture("Interface\\Icons\\" .. SKIN_ICONS[(i - 1 + (first or 0)) % #SKIN_ICONS + 1])
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetSize(size * 0.76 * k, size * 0.76 * k)
        icon:SetPoint("TOPLEFT", area, "TOPLEFT", (x + (i - 1) * step + size * 0.12) * k, -(y + size * 0.12) * k)
        SkinPiece(area, skin, key, (x + (i - 1) * step) * k, y * k, size * k, size * k, 2)
    end
end

local function DrawComb(area, skin)
    local k, key = MAP_W / SCREEN, "skin/hex_frame"
    local file = C.SkinFile("hexagon", skin)
    for i = 1, 8 do
        local box = Group("ActionBars").CombBox(i)
        local mask = area:CreateMaskTexture()
        mask:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        local icon = area:CreateTexture(nil, "ARTWORK", nil, 1)
        icon:SetTexture("Interface\\Icons\\" .. SKIN_ICONS[(i - 1) % #SKIN_ICONS + 1])
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetSize(box.w * 0.74 * k, box.h * 0.74 * k)
        icon:SetPoint("CENTER", area, "TOPLEFT", (box.x + box.w / 2) * k, -(box.y + box.h / 2) * k)
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
        SkinPiece(area, skin, key, box.x * k, box.y * k, box.w * k, box.h * k, 2)
    end
end

local WORDS, NAME = { 0.86, 0.83, 0.76 }, { 0.95, 0.78, 0.4 }

local function DrawLine(area, x, y, w, color, alpha)
    local k = MAP_W / SCREEN
    local t = area:CreateTexture(nil, "ARTWORK", nil, 2)
    t:SetSize(w * k, 9 * k)
    t:SetPoint("TOPLEFT", area, "TOPLEFT", x * k, -y * k)
    t:SetColorTexture(color[1], color[2], color[3], alpha or 0.75)
end

local function DrawPanel(area, x, y, w, h, alpha)
    local k = MAP_W / SCREEN
    local t = area:CreateTexture(nil, "ARTWORK", nil, 0)
    t:SetSize(w * k, h * k)
    t:SetPoint("TOPLEFT", area, "TOPLEFT", x * k, -y * k)
    t:SetColorTexture(0.05, 0.045, 0.04, alpha)
end

local function DrawExtras(area, skin, layout, Zone)
    local corners = layout == "corners"
    if not corners then
        DrawSlots(area, skin, 1644, 44, 42, 48, 5)
        Zone("unitframes", "buffs", "Buffs", 1632, 32, 260, 66)
    end
    local x, y = corners and 256 or 48, corners and 590 or 822
    DrawPanel(area, x, y, 340, 170, 0.35)
    for i, w in ipairs({ 250, 300, 190, 270, 220 }) do
        DrawLine(area, x + 16, y - 8 + i * 28, 56, NAME, 0.8)
        DrawLine(area, x + 80, y - 8 + i * 28, w - 64, WORDS, 0.7)
    end
    Zone("chat", "chat", "Chat", x - 12, y - 12, 364, 194)
end

local WINDOWS = {
    { "Character", "character", "character", "equipment", "Character" }, { "Bags", "windows", "windows", "bags", "Bags" },
    { "Bank", "windows", "windows", "bank", "Bank" }, { "Merchants", "windows", "windows", "merchant", "Merchant" },
    { "Mail", "windows", "windows", "mailbox", "Mail" }, { "World map", "windows", "windows", "questlog", "WorldMap" },
    { "Game menu", "windows", "windows", "menu", "GameMenu" }, { "Loot", "loot", "loot", "money", "Loot" },
    { "Dialogue", "loot", "dialogue", "letter", "Dialogue" }, { "Tooltips", "alerts", "alerts", "tracking", "Tooltip" },
}

local function DrawWindows(area)
    local k, zones, w, h, x0, y0 = MAP_W / SCREEN, {}, 78, 98, 13, 17
    local shade = area:CreateTexture(nil, "BACKGROUND", nil, 2)
    shade:SetAllPoints(area)
    shade:SetColorTexture(0.05, 0.04, 0.03, 0.62)
    for i, it in ipairs(WINDOWS) do
        local x, y = x0 + (i - 1) % 5 * (w + 4), y0 + math.floor((i - 1) / 5) * (h + 12)
        local icon = area:CreateTexture(nil, "ARTWORK", nil, 1)
        icon:SetSize(50, 50)
        icon:SetPoint("CENTER", area, "TOPLEFT", x + w / 2, -(y + 38))
        C.ApplyTexture(icon, "icon/" .. it[4])
        C.IconShadow(area, icon, "BACKGROUND", 3)
        local name = Text(area, 13)
        name:SetPoint("CENTER", area, "TOPLEFT", x + w / 2, -(y + 80))
        name:SetText(it[1])
        zones[i] = { it[2], it[3], it[1], x / k, y / k, w / k, h / k, it[5] }
    end
    return zones
end

local function DrawMap(root, layout, bars, parts)
    local area = root
    local function Part(name)
        if not parts then return end
        if not parts[name] then
            parts[name] = CreateFrame("Frame", nil, root)
            parts[name]:SetAllPoints(root)
        end
        area = parts[name]
    end
    Part("frames")
    local skin = C.Skin()
    local el, k = (ns.GetConfig("Canvas", skin) or {}).el or {}, MAP_W / SCREEN
    local zones = {}
    local function Zone(theme, tab, label, x, y, w, h) zones[#zones + 1] = { theme, tab, label, x, y, w, h } end
    local function Bars(side, dx, dy, health)
        DrawBar(area, skin, el, "player-health-" .. side, dx, dy, 0.82, health)
        DrawBar(area, skin, el, "player-power-" .. side, dx, dy, 0.6)
    end
    local function Half(side, dx, dy, health, tint)
        Bars(side, dx, dy, health)
        DrawFace(area, skin, el, dx, dy, tint)
    end
    local function Plate(dx, dy)
        DrawBar(area, skin, el, "nameplate-health", dx, dy, 0.7, RED)
    end
    if layout == "classic" or layout == "split" then
        Bars("left", 0, 0, GREEN)
        Bars("right", 0, 0, layout == "split" and RED or GREEN)
        DrawFace(area, skin, el, 0, 0, FACE)
        Zone("unitframes", "you", layout == "split" and "You and your target" or "Your frame", 630, 750, 660, 178)
        if layout == "classic" then
            DrawBar(area, skin, el, "target-health", 0, 0, 0.75, RED)
            Zone("unitframes", "you", "Your target", 820, 56, 280, 104)
        end
    elseif layout == "corners" then
        Half("right", -765, 82, GREEN, FACE)
        Half("left", 838, -676, RED, FOE)
        Zone("unitframes", "you", "Your frame", 110, 834, 420, 178)
        Zone("unitframes", "you", "Your target", 1468, 76, 414, 178)
    else
        Half("right", -110, -190, GREEN, FACE)
        Half("left", 340, -560, RED, FOE)
        Zone("unitframes", "you", "Your frame", 765, 562, 420, 178)
        Zone("unitframes", "you", "Your target", 970, 192, 414, 178)
    end
    Part("plates")
    Plate(layout == "plates" and -560 or 0, layout == "plates" and -30 or 40)
    Plate(-720, 90)
    Zone("nameplates", nil, "Nameplates", layout == "plates" and 560 or 1120, layout == "plates" and 210 or 280, 160, 66)
    Zone("nameplates", nil, "Nameplates", 400, 330, 160, 66)
    Part("frames")
    local px, py = layout == "corners" and 0 or 1628, layout == "corners" and -240 or -310
    for i = 1, 4 do
        local n = "party-" .. i .. "-health"
        if el[n .. "-frame"] then DrawBar(area, skin, el, n, px, py, 1 - i * 0.12, GREEN) end
    end
    Zone("unitframes", "you", "Group", 34 + px, 675 + py, 196, 350)
    Part("bars")
    if bars == "stacked" then
        for i = 0, 2 do DrawSlots(area, skin, 650, 912 + i * 54, 50, 53, 12) end
        Zone("actionbars", nil, "Action bars", 640, 904, 650, 170)
    else
        local m = el["actionbar-page-medallion"]
        local ab = Group("ActionBars")
        local comb = ab and layout == "plates" and ab.db.profile.comb ~= false
        if parts and parts.comb ~= nil then comb = ab and layout == "plates" and parts.comb end
        local ox, oy = 0, 0
        if comb then ox, oy = ab.CombHub(m) end
        if m and bars ~= "dynamic" then SkinPiece(area, skin, m.tex, (m.x + ox - 6) * k, (m.y + oy - 6) * k, m.w * 1.3 * k, m.h * 1.3 * k, 2) end
        if bars == "dynamic" then
            for _, g in ipairs({ { 0, 14, "shift" }, { 17, 0, "ctrl" }, { 17, 28, "alt" }, { 34, 14, "fourth" } }) do
                local t, c = SkinPiece(area, skin, "skin/05_diamond_badge", (636 + ox + g[1]) * k, (948 + oy + g[2]) * k, 24 * k, 26 * k, 3), SCHEME_COLOR[g[3]]
                local gem = area:CreateTexture(nil, "ARTWORK", nil, 4)
                gem:SetSize(16 * k, 17 * k)
                gem:SetPoint("CENTER", t, "CENTER", 0, 0)
                gem:SetTexture(C.SkinTga("fx\\gem_seal"))
                gem:SetVertexColor(c[1], c[2], c[3])
            end
        end
        if comb then
            DrawComb(area, skin)
            Zone("actionbars", nil, "Action bars", 735, 918, 380, 144)
        else
            DrawSlots(area, skin, 701, 944, 56, 66, 8)
            Zone("actionbars", nil, "Action bars", 624, 934, 610, 76)
        end
    end
    Part("map")
    local ring = el["minimap-ring"]
    if ring then
        local x, y, w, h = ring.x * k, ring.y * k, ring.w * k, ring.h * k
        WorldArt(area, SkinHole(area, skin, ring.tex, x, y, w, h))
        SkinPiece(area, skin, ring.tex, x, y, w, h, 6)
        Zone("minimap", "map", "Minimap", 1630, 730, 256, 252)
    end
    Part("quests")
    local badge = el["tracker-icon"]
    if badge then
        SkinPiece(area, skin, badge.tex, badge.x * k, badge.y * k, badge.w * k, badge.h * k, 2)
        for i, w in ipairs({ 170, 120, 146, 96 }) do
            DrawLine(area, i == 1 and 98 or 60, i == 1 and 62 or 74 + i * 20, w, i == 1 and NAME or WORDS, i == 1 and 0.95 or 0.75)
        end
        Zone("minimap", "map", "Quests", 36, 36, 260, 142)
    end
    if not parts then DrawExtras(area, skin, layout, Zone) end
    return zones
end

local function Brackets(btn)
    local e = {}
    for _, a in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        for k = 1, 2 do
            local t = btn:CreateTexture(nil, "OVERLAY")
            t:SetPoint(a, btn, a, 0, 0)
            e[#e + 1] = { t, k }
        end
    end
    return function(on)
        local len = math.min(on and 13 or 8, btn:GetHeight() / 2)
        for _, it in ipairs(e) do
            local t, w = it[1], on and 2 or 1.5
            t:SetSize(it[2] == 1 and len or w, it[2] == 1 and w or len)
            t:SetColorTexture(1, on and 0.8 or 0.95, on and 0.4 or 0.82, on and 1 or 0.6)
        end
    end
end

local SHARED = { voices = "dialogue" }
M.RefreshMap = function(self)
    if not self.map then return end
    local layout, bars = C.Layout(), C.BarMode()
    local windows = self.view == "windows"
    local id = windows and "windows" or layout .. ":" .. bars
    self.maps = self.maps or {}
    local m = self.maps[id]
    if not m then
        m = CreateFrame("Frame", nil, self.map)
        m:SetAllPoints(self.map)
        local k = MAP_W / SCREEN
        m.zones = {}
        for i, z in ipairs(windows and DrawWindows(m) or DrawMap(m, layout, bars)) do
            local b = CreateFrame("Button", nil, m)
            b:SetFrameLevel(m:GetFrameLevel() + 3)
            b:SetPoint("TOPLEFT", m, "TOPLEFT", z[4] * k, -z[5] * k)
            b:SetSize(z[6] * k, z[7] * k)
            b.fill = b:CreateTexture(nil, "BACKGROUND")
            b.fill:SetAllPoints(b)
            b.Edge = Brackets(b)
            b.theme, b.tab, b.part = z[1], z[2], z[8]
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints(b)
            hl:SetColorTexture(1, 0.9, 0.6, 0.18)
            b:SetScript("OnClick", function() self:ClearSearch(); self:ShowSection(z[1], z[2], z[8]); Click() end)
            b:SetScript("OnEnter", function() self.mapHint:SetText(z[3]); C.Paint(self.mapHint, "title") end)
            b:SetScript("OnLeave", function() self.mapHint:SetText(self.MAP_HINT); C.Paint(self.mapHint, "sub") end)
            m.zones[i] = b
        end
        self.maps[id] = m
    end
    for k, other in pairs(self.maps) do other:SetShown(k == id) end
    self.zones = m.zones
    local exact, tab = false, SHARED[self.tab] or self.tab
    for _, b in ipairs(m.zones) do exact = exact or (b.theme == self.theme and b.tab == tab) end
    local first
    for _, b in ipairs(m.zones) do
        local on = b.theme == self.theme and (b.tab == tab or not b.tab or (not exact and (first == nil or first == b.tab)))
        if on then first = b.tab end
        if self.focus and b.part and b.part ~= self.focus then on = false end
        b.fill:SetColorTexture(1, 0.78, 0.35, on and 0.2 or 0)
        b.Edge(on)
    end
end

local function Strap(parent, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    C.Long(b, b, "sidebar_nav_active", "shadow_outer", "BACKGROUND")
    local idle = C.Long(b, b, "sidebar_nav_inactive", "base", "ARTWORK", 0)
    local act = C.Long(b, b, "sidebar_nav_active", "base", "ARTWORK", 1)
    local hl = C.Long(b, b, "sidebar_nav_inactive", "hover_add", "HIGHLIGHT")
    hl:SetBlendMode("ADD")
    b.on = function(v) act:SetShown(v); idle:SetShown(not v) end
    return b
end

local NAV_H = 40
local COLUMNS = {
    { name = "For the whole HUD", w = 152, "look", "layout", "parts", "explorer", "profiles" },
    { name = "On your screen", w = 150, "unitframes", "nameplates", "actionbars", "minimap", "chat" },
    { name = "Windows", w = 144, "character", "windows", "loot", "alerts" },
}

local function SectionRow(parent, t, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local glow = b:CreateTexture(nil, "BACKGROUND")
    glow:SetAllPoints(b)
    glow:SetColorTexture(1, 1, 1, 1)
    glow:SetGradient("HORIZONTAL", CreateColor(1, 0.78, 0.35, 0.28), CreateColor(1, 0.78, 0.35, 0))
    local edge = b:CreateTexture(nil, "ARTWORK")
    edge:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    edge:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
    edge:SetWidth(2)
    edge:SetColorTexture(1, 0.78, 0.35, 1)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(b)
    hl:SetColorTexture(1, 0.9, 0.6, 0.1)
    local icon = b:CreateTexture(nil, "OVERLAY")
    icon:SetSize(28, 28)
    icon:SetPoint("CENTER", b, "LEFT", 19, 0)
    C.ApplyTexture(icon, "icon/" .. t.icon)
    b.text = Text(b, 12)
    b.text:SetPoint("LEFT", b, "LEFT", 38, 0)
    b.text:SetWidth(w - 40)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b.text:SetText(t.label)
    b.Fit = function()
        for size = 12, 9, -1 do
            C.StyleText(b.text, size)
            if b.text:GetUnboundedStringWidth() <= w - 40 then break end
        end
    end
    b.Fit()
    b.key = t.key
    b.on = function(v) glow:SetShown(v); edge:SetShown(v) end
    return b
end

M.MAP_HINT = "Click what you want to change"

local VIEWS = { { "screen", "On your screen" }, { "windows", "Windows" } }
M.SetView = function(self, view)
    self.view = view
    for _, b in ipairs(self.views) do
        b.line:SetShown(b.view == view)
        C.Paint(b.text, b.view == view and "title" or "muted")
    end
    self:RefreshMap()
end

local function BuildMap(self, f)
    local box = Inset(f)
    box:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -84)
    box:SetSize(MAP_W + 8, MAP_H + 8)
    local map = CreateFrame("Frame", nil, box)
    map:SetPoint("TOPLEFT", box, "TOPLEFT", 4, -4)
    map:SetSize(MAP_W, MAP_H)
    map:SetFrameLevel(box:GetFrameLevel() + 1)
    SoftShadow(box)
    local rim = CreateFrame("Frame", nil, box, "BackdropTemplate")
    rim:SetPoint("TOPLEFT", box, "TOPLEFT", -2, 2)
    rim:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 2, -2)
    rim:SetFrameLevel(box:GetFrameLevel() + 12)
    Carved(rim, 26)
    local bg = map:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(map)
    bg:SetTexture(ns.API.GetMedia("FX\\options_map"))
    self.map = map
    self.mapHint = Text(f, 13, "sub")
    self.mapHint:SetPoint("TOP", box, "BOTTOM", 0, -38)
    self.mapHint:SetText(self.MAP_HINT)

    self.view, self.views = "screen", {}
    for i, v in ipairs(VIEWS) do
        local b = CreateFrame("Button", nil, f)
        b:SetSize(150, 26)
        b:SetPoint("TOP", box, "BOTTOM", i == 1 and -82 or 82, -7)
        b.text = Text(b, 15, i == 1 and "title" or "muted")
        b.text:SetPoint("CENTER", b, "CENTER", 0, 1)
        b.text:SetText(v[2])
        b.line = b:CreateTexture(nil, "OVERLAY")
        b.line:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
        b.line:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
        b.line:SetHeight(2)
        b.line:SetColorTexture(1, 0.78, 0.35, 1)
        b.line:SetShown(i == 1)
        b.view = v[1]
        b:SetScript("OnClick", function() self:SetView(v[1]); Click() end)
        self.views[i] = b
    end

    self.nav = {}
    local x = -4
    for _, col in ipairs(COLUMNS) do
        local head = Text(f, 13, "title")
        head:SetPoint("TOPLEFT", box, "BOTTOMLEFT", x + 6, -66)
        head:SetText(col.name)
        local line = f:CreateTexture(nil, "ARTWORK")
        line:SetSize(col.w - 10, 1)
        line:SetPoint("TOPLEFT", box, "BOTTOMLEFT", x + 4, -86)
        C.PaintLine(line, 0.6)
        for i, key in ipairs(col) do
            local t = Theme(key)
            local b = SectionRow(f, t, col.w, NAV_H)
            b:SetPoint("TOPLEFT", box, "BOTTOMLEFT", x, -94 - (i - 1) * (NAV_H + 6))
            b:SetScript("OnClick", function() self:ClearSearch(); self:ShowSection(t.key, t.tabs[1][1]); Click() end)
            b:SetScript("OnEnter", function() self.mapHint:SetText(t.sub); C.Paint(self.mapHint, "title") end)
            b:SetScript("OnLeave", function() self.mapHint:SetText(self.MAP_HINT); C.Paint(self.mapHint, "sub") end)
            self.nav[#self.nav + 1] = b
        end
        x = x + col.w
    end
    C.OnRestyle(function() for _, b in ipairs(self.nav) do b.Fit() end end)
end

local TOP = 102
local OWN_NAME = { Radial = "Radial menu", Loot = "Loot", Dialogue = "Dialogue", Auras = "Buffs", Tracker = "Quest tracker" }
local function BuildPages(self, box)
    SoftShadow(box)
    local rim = CreateFrame("Frame", nil, box, "BackdropTemplate")
    rim:SetPoint("TOPLEFT", box, "TOPLEFT", -2, 2)
    rim:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 2, -2)
    Carved(rim, 26)
    self.medal = Medal(box, 46)
    self.medal:SetPoint("TOPLEFT", box, "TOPLEFT", BOX_IN - 2, -11)
    self.boxTitle = Text(box, 20, "title")
    self.boxTitle:SetPoint("TOPLEFT", box, "TOPLEFT", BOX_IN + 54, -15)
    self.boxSub = Text(box, 13, "sub")
    self.boxSub:SetPoint("TOPLEFT", self.boxTitle, "BOTTOMLEFT", 0, -4)
    local sw = Switch(box)
    sw:SetPoint("TOPRIGHT", box, "TOPRIGHT", -BOX_IN, -17)
    local state = Text(box, 14)
    state:SetPoint("RIGHT", sw, "LEFT", -9, 0)
    local later = Text(box, 11, "muted")
    later:SetPoint("TOPRIGHT", sw, "BOTTOMRIGHT", 0, -3)
    later:SetText("needs reload")
    self.moduleSwitch = sw
    sw.Refresh = function()
        local m = self.moduleName and ns:GetModule(self.moduleName, true)
        sw:SetShown(m ~= nil); state:SetShown(m ~= nil); later:SetShown(m ~= nil)
        local on = not m or m.db.profile.enabled ~= false
        sw.Set(on)
        local own = OWN_NAME[self.moduleName]
        state:SetText((own and own .. ": " or "") .. (on and "On" or "Off"))
        C.Paint(state, on and "title" or "muted")
        local page = self.pages[self.section]
        if page then page:SetAlpha(on and 1 or 0.45) end
    end
    sw:SetScript("OnClick", function()
        local row = self.moduleRows[self.moduleName]
        if row then row.button:GetScript("OnClick")(row.button) end
        self:Refresh()
    end)
    tinsert(self.controls, sw)

    self.pages, self.tabs, self.entries, self.moduleRows = {}, {}, {}, {}
    local hidden = CreateFrame("Frame", nil, box)
    hidden:Hide()
    for _, t in ipairs(THEMES) do
        local x, bar = 0, CreateFrame("Frame", nil, box)
        bar:SetPoint("TOPLEFT", box, "TOPLEFT", BOX_IN, -64)
        bar:SetSize(CW, 28)
        bar:Hide()
        bar.buttons = {}
        self.tabs[t.key] = bar
        local line = bar:CreateTexture(nil, "BACKGROUND")
        line:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
        line:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
        line:SetHeight(1)
        C.PaintLine(line, 0.55)
        line:SetShown(#t.tabs > 1)
        for i = #t.tabs, 1, -1 do
            local when = t.tabs[i][5]
            if when and not when() then tremove(t.tabs, i) end
        end
        for _, d in ipairs(t.tabs) do
            local key = t.key .. "/" .. d[1]
            if #t.tabs > 1 then
                local b = CreateFrame("Button", nil, bar)
                b.text = Text(b, 14)
                b.text:SetPoint("CENTER", b, "CENTER", 0, 1)
                b.text:SetText(d[2])
                b:SetSize(math.ceil(b.text:GetStringWidth()) + 4, 28)
                b:SetPoint("LEFT", bar, "LEFT", x, 0)
                x = x + b:GetWidth() + 22
                b.line = b:CreateTexture(nil, "OVERLAY")
                b.line:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
                b.line:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
                b.line:SetHeight(2)
                b.line:SetColorTexture(1, 0.78, 0.35, 1)
                b.tab = d[1]
                b:SetScript("OnClick", function() self:ShowSection(t.key, d[1]); Click() end)
                bar.buttons[#bar.buttons + 1] = b
            end
            local page = CreateFrame("Frame", nil, box)
            page:SetPoint("TOPLEFT", box, "TOPLEFT", BOX_IN, -(#t.tabs > 1 and TOP or 66))
            page:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -BOX_IN, 12)
            page:Hide()
            local from = #self.controls
            local col = Column(page, 0, 0, CW)
            local ok, err = pcall(d[3], self, page, col)
            if not ok then ns:Print("Options: " .. t.label .. " failed: " .. tostring(err)) end
            page.bottom = col.y
            self.pages[key] = page
            for i = from + 1, #self.controls do
                local row = self.controls[i]
                if row.words then self.entries[#self.entries + 1] = { row = row, path = t.label .. (#t.tabs > 1 and " > " .. d[2] or "") } end
            end
            local name = d[4] or t.module
            if name and not self.moduleRows[name] then
                local row = Module(self, hidden, name, OWN_NAME[name] or t.label, "Turns this part of the interface on or off")
                if row then
                    self.moduleRows[name] = row
                    row.home = { hidden, 0, 0, CW }
                    self.entries[#self.entries + 1] = { row = row, path = t.label .. (OWN_NAME[name] and " > " .. OWN_NAME[name] or "") }
                end
            end
        end
    end
    for _, l in ipairs(LINKS) do
        local row = ButtonRow(self, hidden, l[1], l[2], "Open", function() self:ClearSearch(); self:ShowSection(l[3], l[4]) end)
        row.words = row.words .. " " .. l[5]
        row.home = { hidden, 0, 0, CW }
        tinsert(self.entries, 1, { row = row, path = Theme(l[3]).label })
    end
end

local function SendHome(self)
    for _, e in ipairs(self.found or {}) do
        local r, h = e.row, e.row.home
        r:SetParent(h[1])
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", h[1], "TOPLEFT", h[2], -h[3])
        r:SetWidth(h[4])
    end
    self.found = nil
end

local RESULTS = 7
M.Search = function(self, query)
    SendHome(self)
    query = strtrim(query or ""):lower()
    local on = query ~= ""
    self.searching = on
    self.results:SetShown(on)
    if not on then self:ShowSection(self.theme, self.tab) return end
    for _, p in pairs(self.pages) do p:Hide() end
    for _, b in pairs(self.tabs) do b:Hide() end
    self.moduleName = nil
    self.moduleSwitch.Refresh()
    local hits = {}
    for rank = 1, 3 do
        for _, e in ipairs(self.entries) do
            local at = e.row.label:lower():find(query, 1, true) and 1 or e.row.words:find(query, 1, true) and 2
                or e.path:lower():find(query, 1, true) and 3
            if at == rank then hits[#hits + 1] = e end
        end
    end
    local y, room = 0, self.results:GetHeight()
    self.found = {}
    for i, path in ipairs(self.paths) do
        local e = hits[i]
        local h = e and e.row:GetHeight() + 18
        if e and #self.found == i - 1 and y + h <= room then
            path:SetPoint("TOPLEFT", self.results, "TOPLEFT", 0, -(y + 5))
            path:SetText(e.path)
            path:Show()
            e.row:SetParent(self.results)
            e.row:ClearAllPoints()
            e.row:SetPoint("TOPLEFT", self.results, "TOPLEFT", 0, -(y + 18))
            e.row:SetWidth(CW)
            self.found[i] = e
            y = y + h
        else
            path:Hide()
        end
    end
    self.boxTitle:SetText("Search")
    self.medal.Icon("menu")
    self.boxSub:SetText(#hits == 0 and "Nothing found. Try another word." or #hits == 1 and "1 option"
        or #hits > #self.found and ("The first " .. #self.found .. " of " .. #hits .. " options") or (#hits .. " options"))
    self:Refresh()
end

M.ClearSearch = function(self)
    if not self.searching then return end
    self.edit:SetText("")
    self.edit:ClearFocus()
    if self.searching then self:Search("") end
end

local function BuildSearch(self, head, close, box)
    local s = CreateFrame("Frame", nil, head)
    s:SetSize(270, 42)
    s:SetPoint("RIGHT", close, "LEFT", -16, 0)
    C.Long(s, s, "input_editbox", "base", "ARTWORK")
    local edit = CreateFrame("EditBox", nil, s)
    edit:SetPoint("TOPLEFT", s, "TOPLEFT", 18, 0)
    edit:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -16, 0)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(30)
    C.StyleText(edit, 14)
    C.Paint(edit, "text")
    local hint = Text(edit, 14, "muted")
    hint:SetPoint("LEFT", edit, "LEFT", 2, 0)
    hint:SetText("Search an option...")
    local function Hint() hint:SetShown(edit:GetText() == "" and not edit:HasFocus()) end
    self.edit = edit
    self.results = CreateFrame("Frame", nil, box)
    self.results:SetPoint("TOPLEFT", box, "TOPLEFT", BOX_IN, -64)
    self.results:SetSize(CW, 552 - 64 - 10)
    self.results:Hide()
    self.paths = {}
    for i = 1, RESULTS do self.paths[i] = Text(self.results, 11, "title") end
    edit:SetScript("OnTextChanged", function() Hint(); self:Search(edit:GetText()) end)
    edit:SetScript("OnEditFocusGained", Hint)
    edit:SetScript("OnEditFocusLost", Hint)
    edit:SetScript("OnEnterPressed", function() edit:ClearFocus() end)
    edit:SetScript("OnEscapePressed", function() edit:SetText(""); edit:ClearFocus() end)
end

local function Window(name, w, h)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(w, h)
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
    if ns.Pad then ns.Pad.Window(f) end
    return f
end

M.Build = function(self)
    if self.frame then return end
    self.controls = {}
    self.theme, self.tab = "unitframes", "you"
    local f = Window("GonkastUIOptionsFrame", W, H)
    self.frame = f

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
    C.Draggable(head, f, function()
        local a, _, b, x, y = f:GetPoint(1)
        self.db.profile.point = { a, b, x, y }
    end)
    local title = Text(head, 22, "title")
    local crest = CreateFrame("Frame", nil, head)
    crest:SetSize(46, 46)
    Piece(crest, "skin/06_circular_medallion", 46, 1):SetPoint("CENTER")
    local own = crest:CreateTexture(nil, "ARTWORK", nil, 3)
    own:SetSize(32, 32)
    own:SetPoint("CENTER")
    own:SetTexture(ns.API.GetMedia("addon_icon"))
    local round = crest:CreateMaskTexture()
    round:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    round:SetAllPoints(own)
    own:AddMaskTexture(round)
    crest:SetPoint("LEFT", head, "LEFT", 2, 0)
    title:SetPoint("LEFT", crest, "RIGHT", 12, 0)
    title:SetText("GonkastUI")
    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = getMeta and getMeta(Addon, "Version") or ""
    local sub = Text(head, 13, "sub")
    sub:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 12, 1)
    sub:SetText(version)
    local close = SkinButton(CreateFrame("Button", nil, head), "close_button_x")
    local ce = Art().close_button_x and Art().close_button_x.base
    close:SetSize(ce and ce.w * K or 26, ce and ce.h * K or 26)
    close:SetPoint("RIGHT", head, "RIGHT", 0, 0)
    close:SetScript("OnClick", function() f:Hide() end)
    MoldingH(f, 64, PAD - 6, PAD - 6)
    local gem = Piece(head, "skin/05_diamond_badge", 24, 7)
    gem:SetPoint("CENTER", f, "TOP", 0, -70)

    BuildMap(self, f)
    local box = Inset(f)
    box:SetPoint("TOPLEFT", f, "TOPLEFT", 474, -84)
    box:SetSize(BOX_W, 552)
    BuildPages(self, box)
    BuildSearch(self, head, close, box)

    local apply = ReloadButton(f, "Apply & Reload", 190)
    apply.Arm(true)
    apply:SetScript("OnClick", function()
        ns:Print(InCombatLockdown() and "Leave combat, then press it again." or "Type /reload to apply your changes.")
    end)
    apply:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 16)
    self.applyBtn = apply
    self.reloadNote = Text(f, 14)
    MarkReload(self, "none", false)

    f:SetScript("OnShow", function() self:Refresh() end)
    f:SetScript("OnHide", function() CloseList(self); self:ClearSearch() end)
    self:ShowSection("unitframes", "you")
end

local SCREEN_ONLY = { unitframes = true, nameplates = true, actionbars = true, minimap = true, chat = true }
local WINDOW_ONLY = { character = true, windows = true, loot = true, alerts = true }

M.ShowSection = function(self, key, tab, part)
    if ALIAS[key] and not tab then key, tab = ALIAS[key][1], ALIAS[key][2] end
    local t = Theme(key)
    if not t then return end
    local pick = t.tabs[1]
    for _, d in ipairs(t.tabs) do if d[1] == tab then pick = d end end
    if self.searching then self:ClearSearch() end
    CloseList(self)
    self.theme, self.tab, self.section = key, pick[1], key .. "/" .. pick[1]
    for k, page in pairs(self.pages) do page:SetShown(k == self.section) end
    for k, bar in pairs(self.tabs) do
        bar:SetShown(k == key)
        for _, b in ipairs(bar.buttons) do
            local on = b.tab == pick[1]
            b.line:SetShown(on)
            C.Paint(b.text, on and "title" or "sub")
        end
    end
    for _, b in ipairs(self.nav) do
        b.on(b.key == key)
        C.Paint(b.text, b.key == key and "title" or "text")
    end
    self.boxTitle:SetText(t.label)
    self.medal.Icon(t.icon)
    self.boxSub:SetText(t.sub)
    self.moduleName = pick[4] or t.module
    self.focus = part
    for _, row in ipairs(self.controls) do
        if row.focus then row.focus:SetShown(part ~= nil and key == "windows" and row.key == part) end
    end
    self:Refresh()
    if SCREEN_ONLY[key] then self:SetView("screen") elseif WINDOW_ONLY[key] then self:SetView("windows") end
end

M.Refresh = function(self)
    for _, row in ipairs(self.controls or {}) do
        if row.Refresh then pcall(row.Refresh) end
    end
    self:RefreshMap()
end

M.Toggle = function(self, section)
    self:Build()
    if self.frame:IsShown() and not section then
        self.frame:Hide()
    else
        self.frame:Show()
        if section then self:ShowSection(section) end
    end
end

BINDING_HEADER_GONKASTUI = "GonkastUI"
BINDING_NAME_GONKASTUI_OPTIONS = "Toggle Options Panel"
function GonkastUI_ToggleOptions()
    local m = ns:GetModule("Options", true)
    if m then m:Toggle() end
end

M.Kit = {
    MAP_W = MAP_W, MAP_H = MAP_H, SCREEN = SCREEN, ICONS = SKIN_ICONS,
    Window = Window, Text = Text, Piece = Piece, Strap = Strap, Switch = Switch, ActionButton = ActionButton, SkinButton = SkinButton,
    Inset = Inset, Carved = Carved, SoftShadow = SoftShadow, SkinPiece = SkinPiece,
    DrawMap = DrawMap, DrawBar = DrawBar, DrawSlots = DrawSlots, Click = Click, ReloadButton = ReloadButton, Check = Check,
}
