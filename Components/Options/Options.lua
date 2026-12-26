local Addon, ns = ...

local M = ns:NewModule("Options")
M.label = "Options panel"
M.defaults = { profile = { point = false } }

local C = ns.Canvas

local W, H = 1000, 710
local MAP_W, MAP_H = 432, 243
local SIDE = 240
local LIST_X, CW = 278, 406
local WIDE_X, WIDE_W = 272, 706
local VIEW_X, VIEW_W = 726, 250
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
    self.version:SetShown(n == 0)
    C.Paint(self.reloadNote, n > 0 and "ready" or "sub")
    self.reloadNote:SetText(n == 0 and "Everything is saved" or n == 1 and "1 change needs a reload" or (n .. " changes need a reload"))
    self.reloadNote:ClearAllPoints()
    self.reloadNote:SetPoint("BOTTOM", self.frame, "BOTTOMLEFT", 122, n > 0 and 54 or 42)
end

local LINE_H, IN = 29, 31

local function Hover(self, row, f)
    f:HookScript("OnEnter", function() self:Point(row) end)
end

local function Row(self, page, label, desc, reload, h)
    local row = CreateFrame("Frame", nil, page)
    local wide = page.wide and desc and desc ~= ""
    row:SetHeight(h or wide and 46 or LINE_H)
    row.label, row.words = label, (label .. " " .. (desc or "")):lower()
    row.desc, row.reload, row.info, row.sec = desc, reload and true or false, self.INFO[label], page.sec
    local glow = row:CreateTexture(nil, "BACKGROUND", nil, -1)
    glow:SetPoint("TOPLEFT", row, "TOPLEFT", -8, 0)
    glow:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 6, 0)
    glow:SetColorTexture(1, 1, 1, 1)
    glow:SetGradient("HORIZONTAL", CreateColor(1, 0.78, 0.35, 0.2), CreateColor(1, 0.78, 0.35, 0.05))
    glow:Hide()
    row.glow = glow
    row.x = page.wide and 0 or IN
    local fs = Text(row, 14)
    fs:SetJustifyH("LEFT")
    fs:SetText(label)
    row.text = fs
    row.Indent = function(x)
        row.x = x
        fs:ClearAllPoints()
        if wide then
            fs:SetPoint("TOPLEFT", row, "TOPLEFT", x, -6)
        elseif h then
            fs:SetPoint("TOPLEFT", row, "TOPLEFT", x, -8)
        else
            fs:SetPoint("LEFT", row, "LEFT", x, 0)
        end
    end
    row.Indent(row.x)
    if wide then
        local d = Text(row, 12, "muted")
        d:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
        d:SetJustifyH("LEFT")
        d:SetText(desc)
        row.under = d
    end
    row:EnableMouse(true)
    Hover(self, row, row)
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

local function Tick(self, row, kind)
    local btn = CreateFrame("Button", nil, row)
    btn:SetAllPoints(row)
    local box = CreateFrame("Frame", nil, btn)
    local on, w, h = ArtTex(box, kind .. "_checked", "base", "ARTWORK")
    local off = ArtTex(box, kind .. "_unchecked", "base", "ARTWORK")
    on:SetAllPoints(box); off:SetAllPoints(box)
    local hl = ArtTex(btn, kind .. "_unchecked", "hover_add", "HIGHLIGHT")
    Fit(hl, box, kind .. "_unchecked", "hover_add"); hl:SetBlendMode("ADD")
    box:SetSize(w * 21 / h, 21)
    row.Sub = function(x)
        box:ClearAllPoints()
        box:SetPoint("LEFT", row, "LEFT", x, 0)
        row.Indent(x + IN)
    end
    row.Sub(0)
    row.Mark = function(v) on:SetShown(v); off:SetShown(not v) end
    row.button = btn
    Hover(self, row, btn)
    return btn
end

local function Toggle(self, page, label, get, set, needsReload, desc)
    local row = Row(self, page, label, desc, needsReload)
    local truth = function() return get() and true or false end
    local mark = Watch(self, row, truth, needsReload)
    local btn = Tick(self, row, "checkbox")
    row.Refresh = function()
        local on = truth()
        row.Mark(on)
        C.Paint(row.text, on and "text" or "muted")
    end
    btn:SetScript("OnClick", function()
        set(not truth())
        mark()
        self:Refresh()
        Click()
    end)
    return row
end

local TRACK_H, TRACK_W = 21, 159
local FILL_GOLD = { 0.86, 0.62, 0.16 }

local function Slider(self, page, label, min, max, step, get, set, fmt, needsReload, desc)
    local row = Row(self, page, label, desc, needsReload)
    local mark = Watch(self, row, get, needsReload)
    local te = Art().slider_track and Art().slider_track.base
    local tw = te and math.min(TRACK_W, math.floor(TRACK_H * te.w / te.h + 0.5)) or TRACK_W
    local track = CreateFrame("Frame", nil, row)
    track:SetSize(tw, TRACK_H)
    track:SetPoint("RIGHT", row, "RIGHT", -54, 0)
    local shadow = ArtTex(track, "slider_track", "shadow_outer", "BACKGROUND", -1)
    Fit(shadow, track, "slider_track", "shadow_outer")
    local tex = ArtTex(track, "slider_track", "base", "BACKGROUND", 0)
    tex:SetAllPoints(track)
    local val = Text(row, 14, "title")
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
    Hover(self, row, s)
    local knob, kw, kh = ArtTex(s, "slider_knob", "base", "OVERLAY", 2)
    local kk = (TRACK_H + 6) / kh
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
            self:Picture()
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

local CONTROL_W = 176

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
    local high = #items * LIST_H + 12
    if (btn:GetBottom() or 0) - high < (self.frame:GetBottom() or 0) + 8 then
        pop.box:SetPoint("BOTTOMRIGHT", btn, "TOPRIGHT", 0, -2)
    else
        pop.box:SetPoint("TOPRIGHT", btn, "BOTTOMRIGHT", 0, 2)
    end
    pop.box:SetSize(btn:GetWidth(), high)
    pop:Show()
end

local function DropButton(parent, width)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width, 27)
    LongButton(btn, "dropdown_box")
    local val = Text(btn, 13)
    val:SetPoint("LEFT", btn, "LEFT", 12, 0)
    val:SetPoint("RIGHT", btn, "RIGHT", -28, 0)
    val:SetJustifyH("LEFT")
    val:SetWordWrap(false)
    btn.value = val
    return btn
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
local function ReloadButton(parent, label, width, plain)
    local btn = ActionButton(parent, label, not plain, width)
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
        cover:SetScript("OnEnter", function()
            btn:LockHighlight()
            Forward("OnEnter")()
        end)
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
    local row = Row(self, page, label, desc, nil, not page.wide and 36 or nil)
    if not page.wide then
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row, "LEFT", row.x, 0)
    end
    local btn = ActionButton(row, text, primary, 136)
    btn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    btn:SetScript("OnClick", onClick)
    Hover(self, row, btn)
    row.button = btn
    return row
end

local function Check(self, page, label, get, set, desc)
    return Toggle(self, page, label, get, set, nil, desc)
end

local function Radio(self, page, label, list, names, get, set, needsReload, desc)
    local row = Row(self, page, label, desc, needsReload)
    local mark = Watch(self, row, get, needsReload)
    for _, v in ipairs(list) do row.words = row.words .. " " .. tostring(names[v] or v):lower() end
    local btn = DropButton(row, CONTROL_W)
    btn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    Hover(self, row, btn)
    row.drop = btn
    row.Refresh = function() btn.value:SetText(names[get()] or tostring(get())) end
    row.Pick = function(v)
        if get() == v then return end
        set(v)
        mark()
        self:Refresh()
        Click()
    end
    btn:SetScript("OnClick", function()
        local items = {}
        for i, v in ipairs(list) do items[i] = { value = v, text = names[v] or tostring(v) } end
        OpenList(self, btn, items, get(), row.Pick)
    end)
    return row
end

local function Choice(self, page, label, list, names, get, set, desc)
    return Radio(self, page, label, list, names, get, set, nil, desc)
end

local function Pick(self, page, col, list, get, set, needsReload, words)
    local base, rows = get(), {}
    for i, it in ipairs(list) do
        local row = Row(self, page, it[2], it[3], needsReload)
        row.words = row.words .. " " .. (words or "")
        row.pic, row.value = it[4], it[1]
        local btn = Tick(self, row, "radio")
        row.Refresh = function()
            local on = get() == it[1]
            row.Mark(on)
            C.Paint(row.text, on and "title" or "text")
        end
        btn:SetScript("OnClick", function()
            if get() == it[1] then return end
            set(it[1])
            if needsReload then MarkReload(self, list, get() ~= base) end
            self:Refresh()
            Click()
        end)
        rows[i] = col.Add(row)
    end
    return rows
end

local function Needs(row, used)
    local refresh = row.Refresh
    row.Refresh = function()
        refresh()
        row:SetAlpha(used() and 1 or 0.45)
    end
    if row.Sub then row.Sub(24) end
    return row
end

local function Column(page, x, y, width)
    local col = { x = x, y = y, w = width }
    col.Add = function(row, gap)
        if not row then return end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", page, "TOPLEFT", col.x, -col.y)
        row:SetWidth(col.w)
        row.home = { page, col.x, col.y, col.w }
        col.y = col.y + row:GetHeight() + (gap or 0)
        return row
    end
    return col
end

local function Title(page, x, y, w, label, size)
    local fs = Text(page, size or 16, "title")
    fs:SetPoint("TOPLEFT", page, "TOPLEFT", x, -y)
    fs:SetText(label)
    local line = page:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetWidth(w)
    line:SetPoint("TOPLEFT", page, "TOPLEFT", x - 4, -(y + 26))
    line:SetColorTexture(1, 1, 1, 1)
    line:SetGradient("HORIZONTAL", CreateColor(0.66, 0.5, 0.31, 1), CreateColor(0.66, 0.5, 0.31, 0))
    local gem = page:CreateTexture(nil, "ARTWORK", nil, 2)
    C.ApplyTexture(gem, "skin/05_diamond_badge")
    gem:SetSize(14, 15)
    gem:SetPoint("CENTER", page, "TOPLEFT", x - 7, -(y + 26.5))
    return fs
end

local function Head(page, col, label)
    col.y = col.y + (col.y > 0 and 14 or 0)
    Title(page, col.x, col.y, col.w, label, 14)
    col.y = col.y + 36
end

local function Note(page, col, text)
    local fs = Text(page, 12, "muted")
    local x = page.wide and 0 or IN
    fs:SetPoint("TOPLEFT", page, "TOPLEFT", col.x + x, -(col.y + 8))
    fs:SetWidth(col.w - x)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    local high = fs:GetStringHeight()
    col.y = col.y + 10 + math.max(13, ns.API.IsSafeNumber(high) and high or 0)
    return fs
end

local function Module(self, page, name, label, desc)
    local m = ns:GetModule(name, true)
    if not m then return end
    local row
    row = Toggle(self, page, label,
        function() return m.db.profile.enabled ~= false end,
        function(v) m.db.profile.enabled = v; self:Refresh() end, true, desc)
    row.key = name
    row.info = self.INFO["part:" .. name] or row.info
    return row
end

local function Percent(v) return math.floor(v * 100 + 0.5) .. "%" end

local SCHEME_COLOR = {
    xp = { 0.55, 0.32, 0.72 }, shift = { 0.42, 0.72, 1 }, ctrl = { 0.45, 1, 0.5 }, alt = { 1, 0.62, 0.25 }, fourth = { 1, 0.82, 0.36 },
}

local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local SKIN_ICONS = { "Ability_Warrior_SavageBlow", "Spell_Fire_FlameBolt", "Spell_Nature_Rejuvenation", "Spell_Frost_FrostBolt02" }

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
                    t:SetTexture(file)
                    t:SetSize(w, h)
                    t:SetPoint("TOPLEFT", hole, "TOPLEFT", x, -y)
                    t:AddMaskTexture(mask)
                end
            end
            return
        end
    end
end

local function Group(name) return ns:GetModule(name, true) end

local function Halves(page, col)
    local w = math.floor(col.w / 2) - 24
    local a, b = Column(page, 0, col.y, w), Column(page, w + 40, col.y, w)
    return a, b, function() col.y = math.max(a.y, b.y) end
end

local function BuildSize(self, page, col)
    local p = ns.db.profile
    local a, b, done = Halves(page, col)
    a.Add(Slider(self, page, "HUD scale", 0.6, 1.2, 0.05, C.HudScale, C.SetHudScale, Percent, nil, "The whole interface"))
    b.Add(Slider(self, page, "Shadows", 0, 1, 0.05,
        function() return p.shadowAlpha or 1 end, function(v) p.shadowAlpha = v end, Percent, true, "How dark they are"))
    a.Add(Slider(self, page, "Shadow size", 0, 12, 1,
        function() return C.ShadowSize() end, function(v) p.shadowSize = v end,
        function(v) return math.floor(v + 0.5) .. " px" end, true, "How far it spreads"))
    b.Add(Toggle(self, page, "Inner shadows",
        function() return p.innerShadow ~= false end, function(v) p.innerShadow = v end, true, "Depth inside bars and icons"))
    a.Add(ButtonRow(self, page, "Default look", "Shadows and text", "Reset Look",
        function() StaticPopup_Show("GONKASTUI_RESET_LOOK") end))
    b.Add(Toggle(self, page, "Combat animations",
        function() return p.juice ~= false end, function(v) p.juice = v end, nil, "Bars slide and ready abilities shine"))
    done()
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
    local a, b, done = Halves(page, col)
    a.Add(Choice(self, page, "Font", C.FontFaceOrder, names(C.FontFaces), get("face"), live("face")), 4)
    a.Add(Choice(self, page, "Text style", C.FontStyleOrder, names(C.FontStyles), get("style"), live("style")), 4)
    a.Add(Choice(self, page, "Text color", C.PaletteOrder, names(C.Palettes), get("palette"), live("palette")))
    b.Add(Slider(self, page, "Text size", -2, 4, 1, get("size"), live("size"),
        function(v) return (v > 0 and "+" or "") .. v end), 4)
    b.Add(Slider(self, page, "Text opacity", 0.6, 1, 0.05, get("alpha"), live("alpha"), Percent))
    done()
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
    if cb then
        local row = Radio(self, page, "Your casts and target's", { "bar", "health", "off" },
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
    if uf then BuildPortrait(self, page, col) end
end

local function BuildGroup(self, page, col)
    local uf = Group("UnitFrames")
    if not uf then return end
    local p = uf.db.profile
    col.Add(Toggle(self, page, "Raid frames", function() return p.raid ~= false end, function(v) p.raid = v end, true, "Off: the game's own raid frames"))
    Needs(col.Add(Toggle(self, page, "Healers' mana", function() return p.raidMana ~= false end,
        function(v) if uf:IsEnabled() then uf:SetRaidMana(v) else p.raidMana = v end end, nil,
        "A thin mana bar in the healers' raid frames")), function() return p.raid ~= false end)
    col.Add(Toggle(self, page, "Arena frames", function() return p.arena ~= false end, function(v) p.arena = v end, true, "Off: the game's own arena frames"))
    col.Add(Toggle(self, page, "Shields and incoming heals", function() return p.shields ~= false end,
        function(v) if uf:IsEnabled() then uf:SetShields(v) else p.shields = v end end, nil, "Over the health bars, yours and everyone's"))
    col.Add(Module(self, page, "GroupAlerts", "Group alerts", "Ready checks, invitations and summons"))
end

local function BuildAuras(self, page, col)
    local au = Group("Auras")
    if not au then return end
    local p, plates = au.db.profile, C.Layout() == "plates"
    local function Kind(key, label, desc)
        col.Add(Toggle(self, page, label, function() return p[key] ~= false end,
            function(v) p[key] = v end, true, desc))
    end
    if not C.Like() then
        Kind("playerBuffs", "Your buffs", plates and "By your frame" or "The short ones, by your frame")
        Kind("playerDebuffs", "Your debuffs", "By your frame")
    end
    Kind("targetBuffs", "Target buffs", "By its frame")
    Kind("targetDebuffs", "Target debuffs", "By its frame")
    if C.Like() then Note(page, col, "Yours are all by the minimap.") end
end

local function Setting(name, key, set, on)
    return function() return Group(name).db.profile[key] == true or on and Group(name).db.profile[key] ~= false end,
        function(v)
            local m = Group(name)
            if m:IsEnabled() then m[set](m, v) else m.db.profile[key] = v end
        end
end

local alertsOn, setAlerts = Setting("UnitFrames", "smallAlerts", "SetSmallAlerts", true)
local xpOn, setXP = Setting("PlateHUD", "smallText", "SetSmallText", true)
local guildOn, setGuild = Setting("NamePlates", "guild", "SetGuild")
local function part(name, field, set)
    return function() return Group(name).db.profile[field] end, function(v)
        local m = Group(name)
        if m:IsEnabled() then m[set](m, v) else m.db.profile[field] = v end
    end
end
local meterOn, setMeter = part("DamageMeter", "on", "SetOn")
local timersOn, setTimers = part("BossTimeline", "line", "SetLine")
M.EXTRAS = {
    { "meter", "DamageMeter", "Damage meter", "The damage and healing of your group.",
        "It needs the game's own damage meter turned on. Off: the game's look.", meterOn, setMeter },
    { "timers", "BossTimeline", "Boss timers", "A line with what the boss does next.",
        "Each ability comes down as its time gets closer. Off: the game's own.", timersOn, setTimers },
    { "guild", "NamePlates", "Guild under allies' names", "The guild of other players, under their name.",
        "Out in the world. In dungeons and raids the game draws those names.", guildOn, setGuild },
    { "plates", "NamePlates", "Our nameplate settings", "Sets the game's own nameplate options for this interface.",
        "Nameplates for everyone, stacked, and no names twice. Off: yours come back.",
        function() return Group("NamePlates").Recommended() end, function(v) Group("NamePlates").SetRecommended(nil, v) end },
}

local function BuildAllies(self, page, col)
    local np = Group("NamePlates")
    if not np then return end
    local p = np.db.profile
    col.Add(Toggle(self, page, "Name only", function() return p.friendlyNameOnly ~= false end,
        function(v) if np:IsEnabled() and np.SetNameOnly then np:SetNameOnly(v) else p.friendlyNameOnly = v end self:Refresh() end,
        nil, "No health bar over friendly players"))
    Needs(col.Add(Toggle(self, page, "Friendly NPCs", function() return np:NpcNames() end,
        function(v) if np:IsEnabled() then np:SetNpcNames(v) else p.npcNames = v end end, nil, "Off: no nameplates for them")),
        function() return p.friendlyNameOnly ~= false end)
    Needs(col.Add(Toggle(self, page, "Guild under the name", guildOn, setGuild, nil, "The guild of other players")),
        function() return p.friendlyNameOnly ~= false end)
    Note(page, col, "In dungeons and raids the game draws those names, without the guild.")
end

local function BuildPlates(self, page, col)
    local np, uf = Group("NamePlates"), Group("UnitFrames")
    if not np then return end
    local p = np.db.profile
    if np.Recommended then
        local row = col.Add(Toggle(self, page, "Nameplate settings", function() return np.Recommended() end,
            function(v) np.SetRecommended(nil, v) end, nil, "The game's own nameplate options, as we suggest them"))
        row.words = row.words .. " recommended"
    end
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
        col.Add(Radio(self, page, "Enemy cast bars", { "bar", "line", "off" }, { bar = "Full bar, with icon", line = "Thin line", off = "Off" },
            function() return p.castBar or "bar" end,
            function(v) if np:IsEnabled() then np:SetCastStyle(v) else p.castBar = v end end))
    end
    col.Add(Toggle(self, page, "Threat warning", function() return p.threat ~= false end,
        function(v)
            for _, m in pairs({ np, uf }) do
                if m:IsEnabled() and m.SetThreat then m:SetThreat(v) else m.db.profile.threat = v end
            end
        end, nil, "Red: it's on you, or you lost it as a tank"))
    local hud = Group("PlateHUD")
    if hud and hud.SetDamageText then
        Head(page, col, "Numbers over the world")
        col.Add(Toggle(self, page, "Our damage numbers", function() return hud.db.profile.damageText ~= false end,
            function(v) if hud:IsEnabled() then hud:SetDamageText(v) else hud.db.profile.damageText = v end end,
            nil, "Off shows the game's own instead"))
        Needs(col.Add(Slider(self, page, "Damage number size", 0.7, 2, 0.1, function() return hud.db.profile.textSize or 1 end,
            function(v) hud.db.profile.textSize = v end, Percent)), function() return hud.db.profile.damageText ~= false end)
        Needs(col.Add(Toggle(self, page, "Smaller experience text", xpOn, setXP, nil, "The experience that floats over the world")),
            function() return hud.db.profile.damageText ~= false end)
    end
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
    local only = aura("aurasTargetOnly", "Only on your target", "Off shows them on every enemy")
    Needs(only, function() return p.plateDebuffs or p.plateControl or p.plateBuffs end)
    only.Sub(0)
    Needs(col.Add(Slider(self, page, "Icon size", 0.7, 1.6, 0.1, function() return p.auraSize or 1 end,
        function(v) if np:IsEnabled() then np:SetAuraSize(v) else p.auraSize = v end end, Percent)),
        function() return p.plateDebuffs or p.plateControl or p.plateBuffs end)
    local hud = C.Layout() == "plates" and Group("PlateHUD")
    if hud and hud.SetIconSize then
        Head(page, col, "By your frame and your target's")
        for _, it in ipairs({ { "myIcons", "Your icon size", "Your buffs and debuffs" }, { "targetIcons", "Your target's icon size", "Over its bar" } }) do
            col.Add(Slider(self, page, it[2], 0.7, 1.6, 0.1, function() return hud.db.profile[it[1]] or 1 end,
                function(v) if hud:IsEnabled() then hud:SetIconSize(it[1], v) else hud.db.profile[it[1]] = v end end, Percent, nil, it[3]))
        end
    end
end

local function BuildBars(self, page, col)
    local ab = Group("ActionBars")
    local list = {
        { "paged", "Paged", "8 buttons; Alt + wheel turns the page" },
        { "stacked", "Stacked", "3 bars of 12 buttons" },
        { "dynamic", "Dynamic", "8 buttons; hold a key to show another bar" },
        { "pad", "Controller", "Like Paged, played with your controller" },
    }
    local like = C.Like()
    if like then list = { list[2], list[4] } end
    for _, it in ipairs(list) do it[4] = "bars:" .. it[1] end
    page.cards = Pick(self, page, col, list, function() return C.BarMode() end, C.SetBar, true, "action bar style buttons")
    col.y = col.y + 10
    if ab then
        local b = ab.db.profile
        if like then
            col.Add(Toggle(self, page, "Side bar", function() return b.sideBar ~= false end,
                function(v) b.sideBar = v end, true, "12 more buttons on the right edge: the game's right bar"))
        else
        Needs(col.Add(Toggle(self, page, "Honeycomb", function() return b.comb ~= false end,
            function(v) b.comb = v end, true, "Only in the Nameplates layout, without Stacked")),
            function() return C.Layout() == "plates" and C.BarMode() ~= "stacked" end).Sub(0)
        end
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
        function(v) p.modGems = v; ab:ApplyModGems() end, nil, "Show which keys you are holding")), used).Sub(0)
    Needs(col.Add(Toggle(self, page, "Mouse buttons 4 and 5", function() return p.mouseHold ~= false end,
        function(v) p.mouseHold = v; ab:ApplyMouseHold() end, nil, "Hold one to change bars. Off: use Alt")), used).Sub(0)
    Note(page, col, "Keys: Shift, Ctrl, mouse 4 or mouse 5.")
    Note(page, col, "Controller: LT, LB, RT or RB.")
end

local function BuildRadial(self, page, col)
    local m = Group("Radial")
    if not m then return end
    local p = m.db.profile
    col.Add(Radio(self, page, "Shape", { "arc", "crown" }, { arc = "Arc over your bars", crown = "Crown, in the center" },
        function() return p.style end, function(v) p.style = v end))
    Needs(col.Add(Toggle(self, page, "Hide the frames while open", function() return p.hideUnits end,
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
        function(v) p.combat = v end, nil, "The row shows what could not be taken")), row).Sub(0)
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
        col.Add(Radio(self, page, "Birdy has a story", { "often", "normal", "rare", "never" },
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
        for _, it in ipairs(list) do
            if type(it) == "string" then Head(page, col, it)
            elseif type(it) == "function" then it(self, page, col) else
                local row = Module(self, page, it[1], it[2], it[3])
                if row and it[4] then Needs(row, function() return ns:GetModule(it[4], true).db.profile.enabled ~= false end) end
                col.Add(row)
            end
        end
    end
end

local function ClockRow(self, page, col)
    local m = Group("Minimap")
    if not m then return end
    col.Add(Toggle(self, page, "Clock", function() return m.db.profile.clock ~= false end,
        function(v) m.db.profile.clock = v; m:ShowClock() end, nil, "The time, under the name of the zone"))
end

local function TimersRow(self, page, col)
    local m = Group("BossTimeline")
    if not (m and m.Available()) then return end
    local row = col.Add(Toggle(self, page, "Boss timers", function() return m.db.profile.line end,
        function(v) if m:IsEnabled() then m:SetLine(v) else m.db.profile.line = v end end, nil,
        "A line with what the boss does next. Off: the game's own"))
    row.words = row.words .. " timeline encounter"
end

local function MeterRow(self, page, col)
    local m = Group("DamageMeter")
    if not (m and m.Available()) then return end
    local row = col.Add(Toggle(self, page, "Damage meter", function() return m.db.profile.on end,
        function(v) if m:IsEnabled() then m:SetOn(v) else m.db.profile.on = v end end, nil,
        "Only with the game's own damage meter turned on. Off: the game's look"))
    row.words = row.words .. " dps hps healing details recount"
end

local function WarningsRow(self, page, col)
    if not Group("UnitFrames") then return end
    local row = col.Add(Toggle(self, page, "Smaller warnings", alertsOn, setAlerts, nil, "Errors, raid warnings and what bosses say"))
    row.words = row.words .. " recommended alerts"
end

local function BagRowRow(self, page, col)
    if C.Like() then
        col.Add(Module(self, page, "BagRow", "Bag buttons and gold", "Next to the menu buttons"))
    end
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
end

local function BuildCharacter(self, page, col)
    local m = Group("Character")
    if not m then return end
    local p = m.db.profile
    col.Add(Radio(self, page, "Character style", { "circle", "classic", "hall", "ring" }, { circle = "Circle", classic = "Classic", hall = "Honeycomb", ring = "Hexagon ring" },
        function() return p.style end, function(v) p.style = v end, true)).words = "character window style circle classic honeycomb hexagon ring"
end

local function BuildHides(self, page, col)
    local m, cam = Group("Fader"), Group("Camera")
    if not m then return end
    local p, layout = m.db.profile, C.Layout()
    col.Add(Toggle(self, page, "Explorer Mode", function() return m:IsExplorer() end,
        function(v) if m:SetExplorer(v) then MarkReload(self, "Fader") end end, nil,
        "Hides what you choose when you don't need it"))
    local function used() return m:IsExplorer() end
    for _, it in ipairs({
        { "bars", "Action bars" }, { "player", layout == "split" and "Your frame and target" or layout == "plates" and "Your frame and pet" or "Your frame" },
        layout ~= "plates" and { "pet", "Pet frame" } or false, { "buffs", layout == "plates" and "Top-right buffs" or "Buffs and debuffs" },
        layout == "plates" and { "feet", "Buffs at your feet" } or false,
        { "tracker", "Quest tracker" }, { "chat", "Chat" }, { "minimap", "Minimap" }, { "micro", "Menu buttons" },
        _G.BirdyPerch and { "birdy", "Birdy, with your frame" } or false,
    }) do
        if it then
            Needs(col.Add(Check(self, page, it[2], function() return p.parts[it[1]] ~= false end,
                function(v) p.parts[it[1]] = v; m:Reapply() end, "Whether Explorer Mode hides it too")), used)
        end
    end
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
    for _, it in ipairs({
        { "combat", "Entering combat" }, { "target", "A target you can attack" }, { "friendly", "Any target, friends too" },
        { "mouseover", "Mouse over a hidden part" },
        { "dungeons", "In a dungeon or raid" }, { "pvp", "In a battleground or arena" }, { "casting", "Casting a spell" }, { "power", "Power not full" },
    }) do
        col.Add(Check(self, page, it[2], function() return p[it[1]] ~= false end, function(v) p[it[1]] = v; m:Reapply() end,
            "Brings the hidden parts back"))
    end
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
        local row = Row(self, page, label, desc, nil, 74)
        local one, two = ActionButton(row, a, false, 182), ActionButton(row, b, false, 182)
        one:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", IN, 9)
        two:SetPoint("LEFT", one, "RIGHT", 10, 0)
        Hover(self, row, one)
        Hover(self, row, two)
        one:SetScript("OnClick", onA)
        two:SetScript("OnClick", onB)
        row.words = (row.words .. " " .. a .. " " .. b):lower()
        return col.Add(row), one, two
    end
    local active = col.Add(Row(self, page, "Active profile", "The settings this character uses"))
    local drop = DropButton(active, CONTROL_W)
    drop:SetPoint("RIGHT", active, "RIGHT", 0, 0)
    drop:SetScript("OnClick", function() OpenList(self, drop, List(), Current(), Use) end)
    active.Refresh = function() drop.value:SetText(Current()) end
    Pair("Who shares these settings", "One set for everyone, or one for this character",
        "Use Character Profile", function() Use(CharKey()) end, "Use Shared Default", function() Use("Default") end)
    local copy, del
    local other = Row(self, page, "Another profile", "To copy it or delete it", nil, 74)
    other.words = other.words .. " copy into active delete selected"
    col.Add(other)
    local pick = DropButton(other, CONTROL_W)
    pick:SetPoint("TOPRIGHT", other, "TOPRIGHT", 0, -2)
    copy, del = ActionButton(other, "Copy Into Active", false, 182), ActionButton(other, "Delete Selected", false, 182)
    copy:SetPoint("BOTTOMLEFT", other, "BOTTOMLEFT", IN, 9)
    del:SetPoint("LEFT", copy, "RIGHT", 10, 0)
    for _, b in ipairs({ drop, pick, copy, del }) do Hover(self, b == drop and active or other, b) end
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
    if self.Welcome then
        col.Add(ButtonRow(self, page, "Welcome", "Set everything up step by step", "Open", function() self:Welcome() end))
    end
    Note(page, col, "Also: /gui report. Nothing is sent on its own.")
    Note(page, col, "To turn off one part: /gui off <module>. To see the names: /gui status.")
    Note(page, col, "For the game's own interface, disable GonkastUI in the AddOns list.")
end

local function BuildTest(self, page, col)
    local t = Group("TestMode")
    if not t then return end
    local list = {}
    for i, v in ipairs(t.SCENES) do list[i] = { v, v == "off" and "Nothing" or t.SCENE_NAMES[v], v == "off" and "Ends the test" or "Made-up units, to see your frames without a group" } end
    Pick(self, page, col, list, function() return t.scene or "off" end, function(v) self:TryScene(v) end, nil, "test mode show made-up units")
    Head(page, col, "Situations")
    for _, o in ipairs(t.OPTIONS) do
        col.Add(Check(self, page, o[2], function() return t.opt[o[1]] end,
            function(v) t.opt[o[1]] = v; t:Update() end, "What the made-up units are doing"))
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
    local row = Module(self, page, name, label, "Off: the game's own comes back")
    row.words = nil
    if needs then
        Needs(row, function() return PartOn(needs) end)
    end
    return row
end

local function BuildParts(self, page, col)
    for _, group in ipairs(PARTS) do
        Head(page, col, group[1])
        for k = 2, #group do col.Add(PartCheck(self, page, group[k][1], group[k][2], group[k][3])) end
    end
end

local THEMES = {
    { key = "style", label = "Style & layout", icon = "housing", book = "style", sections = {
        { "layout", "Layout", function(self, ...) return self.BuildLayout(self, ...) end },
        { "skin", "Skin", function(self, ...) return self.BuildSkin(self, ...) end },
        { "size", "Size & shadows", BuildSize }, { "text", "Text", BuildText } } },
    { key = "parts", label = "Parts on or off", icon = "professions", sections = {
        { "parts", "Parts on or off", BuildParts, sub = "Every part of the interface in one list. Turn off what you don't want and the game's own comes back.", pic = "icon:professions" } } },
    { key = "explorer", label = "Explorer & camera", icon = "eye", sections = {
        { "hides", "Explorer Mode", BuildHides, sub = "Hides the interface while you travel and brings it back when you need it.", pic = "icon:eye" },
        { "returns", "What brings it back", BuildReturns, sub = "What makes the hidden parts appear again.", pic = "icon:eye" },
        { "camera", "Camera", BuildCamera, sub = "How the camera looks at your character and at who you talk to.", pic = "icon:tracking" } } },
    { key = "unitframes", label = "You & your target", icon = "character", group = "In a fight", acts = { "move", "boss" }, sections = {
        { "you", "You & your target", BuildFrames, "UnitFrames", sub = "Your frame, your target's and what you are both casting.", pic = "at:you" },
        { "buffs", "Buffs & debuffs", BuildAuras, "Auras", sub = "What is on you and on your target, and how long it lasts.", pic = "at:Buffs" } } },
    { key = "group", label = "Group & raid", icon = "guild", acts = { "move", "raid" }, sections = {
        { "group", "Group & raid", BuildGroup, sub = "Your party, your raid and the arena.", pic = "raid" } } },
    { key = "nameplates", label = "Nameplates", icon = "spells", sections = {
        { "plates", "Nameplates", BuildPlates, "NamePlates", sub = "The bars over everyone's heads.", pic = "plate" },
        { "icons", "Icons on nameplates", BuildPlateIcons, "NamePlates", sub = "The buffs and debuffs over your enemies.", pic = "plate" },
        { "allies", "Allies", BuildAllies, "NamePlates", sub = "What you see over other players and friendly characters.", pic = "ally" } } },
    { key = "actionbars", label = "Action bars", icon = "combat", acts = { "move" }, sections = {
        { "bars", "Action bars", BuildBars, "ActionBars", sub = "Your spells. Each layout remembers the bar you choose for it.", pic = "at:Action bars" },
        { "dynamic", "Dynamic bar", BuildDynamic, "ActionBars", sub = "Only for the Dynamic bar.", pic = "bars:dynamic" },
        { "radial", "Radial menu", BuildRadial, "Radial", sub = "Hold a key and pick a mount, a mark or an emote.", pic = "icon:favorites" } } },
    { key = "alerts", label = "Bosses & damage", icon = "boss", acts = { "move", "boss" }, sections = {
        { "alerts", "Bosses & damage", Modules({
            TimersRow,
            MeterRow,
            WarningsRow,
            { "MirrorTimers", "Breath and fatigue", "The bars that appear under water" },
            { "PadAlert", "Controller notice", "When your controller connects or disconnects" } }),
            sub = "What a fight tells you.", pic = "timers" } } },
    { key = "minimap", label = "Map & quests", icon = "questlog", group = "In the world", acts = { "move" }, sections = {
        { "map", "Minimap & menu", Modules({
            { "Minimap", "Minimap", "Round, with your skin's frame" },
            ClockRow,
            { "MicroMenu", "Menu buttons", "Character, talents, map and the rest" },
            BagRowRow,
            { "Housing", "House layout", "On your own plot: just the map, with the house buttons around it" },
            { "StatusBars", "Experience", "Your level, reputation and honor" } }), sub = "The map and what is around it.", pic = "at:Minimap" },
        { "quests", "Quest tracker", BuildQuests, "Tracker", sub = "Your quests and what is left to do.", pic = "at:Quests" } } },
    { key = "chat", label = "Chat & voices", icon = "letter", acts = { "move" }, sections = {
        { "chat", "Chat", BuildChatLook, "Chat", sub = "The size and the look of the chat.", pic = "at:Chat" },
        { "messages", "Messages", BuildChatMessages, "Chat", sub = "What the chat shows and when it fades.", pic = "at:Chat" },
        { "dialogue", "Dialogue", BuildDialogue, "Dialogue", sub = "What characters say when you talk to them.", pic = "icon:letter" },
        { "voices", "Voices", BuildVoices, "Dialogue", HasVoices, sub = "Birdy and the quest narrator.", pic = "icon:letter" } } },
    { key = "windows", label = "Bags & windows", icon = "bags", sections = {
        { "windows", "Windows", Modules({
            { "Bags", "Bags", "One window for everything you carry" },
            { "Bank", "Bank", "Next to your bags. Needs Bags", "Bags" },
            { "Merchant", "Merchants", "Everything for sale at a glance. Needs Bags", "Bags" },
            { "Mail", "Mail", "Your letters and what they bring. Needs Bags", "Bags" },
            { "WorldMap", "World map", "Bigger, with your quests beside it" },
            { "GameMenu", "Game menu", "The window that opens with Escape" },
            { "Tooltip", "Tooltips", "Same frame as the rest of the HUD" } }), sub = "The windows you open while you play.", pic = "icon:bags" },
        { "character", "Character", BuildCharacter, "Character", sub = "Your gear, what else fits, and your attributes. It needs Bags.", pic = "icon:equipment" },
        { "loot", "Loot window", BuildLoot, "Loot", sub = "What you pick up.", pic = "icon:money" },
        { "notices", "Loot notices & rolls", BuildNotices, "Loot", sub = "What you won, and what your group rolls for.", pic = "icon:need" } } },
    { key = "profiles", label = "Profiles", icon = "journal", book = "profiles", sections = {
        { "profiles", "Profiles", BuildProfiles, sub = "Your settings, saved with a name. Share one between characters or keep one for each.", pic = "icon:journal" },
        { "help", "Help", BuildHelp, sub = "When something is not right.", pic = "icon:unknown" } } },
    { key = "test", label = "Test mode", icon = "need", book = "test", sections = {
        { "test", "Test mode", BuildTest, sub = "Made-up units, to see your frames without looking for a group. This window closes so you can look.", pic = "raid" } } },
}
local ALIAS = {
    skin = { "style", "skin" }, look = { "style", "size" }, layout = { "style", "layout" }, modules = { "parts", "parts" },
    tooltips = { "windows", "windows" }, dialogue = { "chat", "dialogue" }, bags = { "windows", "windows" },
    character = { "windows", "character" }, loot = { "windows", "loot" },
}
local LINKS = {
    { "Skin", "Walnut, iron, dwarf, Rexxar, hunter or winter", "style", "skin", "theme style" },
    { "Parts on or off", "Every part of the interface in one list", "parts", "parts", "modules toggle disable enable switch" },
    { "HUD layout", "Classic, Split, Corners, Nameplates or like the game", "style", "layout", "position move" },
    { "Test mode", "Made-up party, boss, raid or arena", "test", "test", "try demo" },
    { "Profiles", "Save, copy and share your settings", "profiles", "profiles", "character shared" },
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

local LIKE = {
    modern = { you = { -596, -70, 290, 690, 394, 160 }, target = { 596, -70, 1236, 690, 394, 160 }, party = { -24, -530 } },
    legacy = { you = { -876, -754, 12, 12, 392, 150 }, target = { -225, -754, 416, 12, 392, 150 }, party = { -24, -458 } },
}

local function DrawExtras(area, skin, layout, Zone)
    local corners, like = layout == "corners", LIKE[layout]
    if not corners then
        local dx, dy = like and -262 or 0, like and -24 or 0
        DrawSlots(area, skin, 1644 + dx, 44 + dy, 42, 48, 5)
        Zone("unitframes", "buffs", "Buffs", 1632 + dx, 32 + dy, 260, 66)
    end
    local x, y = corners and 256 or like and 24 or 48, corners and 590 or like and 882 or 822
    DrawPanel(area, x, y, 340, 170, 0.35)
    for i, w in ipairs({ 250, 300, 190, 270, 220 }) do
        DrawLine(area, x + 16, y - 8 + i * 28, 56, NAME, 0.8)
        DrawLine(area, x + 80, y - 8 + i * 28, w - 64, WORDS, 0.7)
    end
    Zone("chat", "chat", "Chat", x - 12, y - 12, 364, 194)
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
    elseif LIKE[layout] then
        local a, b = LIKE[layout].you, LIKE[layout].target
        Half("right", a[1], a[2], GREEN, FACE)
        Half("left", b[1], b[2], RED, FOE)
        Zone("unitframes", "you", "Your frame", a[3], a[4], a[5], a[6])
        Zone("unitframes", "you", "Your target", b[3], b[4], b[5], b[6])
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
    if LIKE[layout] then px, py = LIKE[layout].party[1], LIKE[layout].party[2] end
    for i = 1, 4 do
        local n = "party-" .. i .. "-health"
        if el[n .. "-frame"] then DrawBar(area, skin, el, n, px, py, 1 - i * 0.12, GREEN) end
    end
    Zone("unitframes", "group", "Group", 34 + px, 675 + py, 196, 350)
    Part("bars")
    if LIKE[layout] then
        for i = 1, 12 do DrawSlots(area, skin, 1866, 400 + (i - 1) * 45, 40, 45, 1, i) end
        Zone("actionbars", nil, "Action bars", 1858, 392, 56, 551)
        DrawPanel(area, 640, 1046, 640, 22, 0.85)
        DrawLine(area, 654, 1053, 380, SCHEME_COLOR.xp, 0.95)
    end
    if bars == "stacked" and LIKE[layout] then
        for i = 0, 2 do DrawSlots(area, skin, 674, 882 + i * 48, 44, 48, 12, i * 3) end
        Zone("actionbars", nil, "Action bars", 666, 874, 588, 156)
    elseif bars == "stacked" then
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
    local my = LIKE[layout] and -660 or 0
    if ring then
        local x, y, w, h = ring.x * k, (ring.y + my) * k, ring.w * k, ring.h * k
        WorldArt(area, SkinHole(area, skin, ring.tex, x, y, w, h))
        SkinPiece(area, skin, ring.tex, x, y, w, h, 6)
        Zone("minimap", "map", "Minimap", 1630, 730 + my, 256, 252)
    end
    Part("quests")
    local badge = el["tracker-icon"]
    if badge then
        local qx, qy = LIKE[layout] and 1530 - badge.x or 0, LIKE[layout] and 400 - badge.y or 0
        SkinPiece(area, skin, badge.tex, (badge.x + qx) * k, (badge.y + qy) * k, badge.w * k, badge.h * k, 2)
        for i, w in ipairs({ 170, 120, 146, 96 }) do
            DrawLine(area, (i == 1 and 98 or 60) + qx, (i == 1 and 62 or 74 + i * 20) + qy, w, i == 1 and NAME or WORDS, i == 1 and 0.95 or 0.75)
        end
        Zone("minimap", "map", "Quests", 36 + qx, 36 + qy, 260, 142)
    end
    if not parts then DrawExtras(area, skin, layout, Zone) end
    return zones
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

local OWN_NAME = { UnitFrames = "Unit frames", NamePlates = "Nameplates", ActionBars = "Action bars", Radial = "Radial menu", Loot = "Loot",
    Dialogue = "Dialogue", Auras = "Buffs and debuffs", Tracker = "Quest tracker", Chat = "Chat", Character = "Character window" }
local BOOK_TOP, BOOK_H, STEP = 14, 682, 58
local SECTION_GAP = 26

local function NavRow(parent, t)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(210, 35)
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
    hl:SetColorTexture(1, 1, 1, 1)
    hl:SetGradient("HORIZONTAL", CreateColor(1, 0.9, 0.6, 0.14), CreateColor(1, 0.9, 0.6, 0))
    local icon = b:CreateTexture(nil, "OVERLAY")
    icon:SetSize(33, 33)
    icon:SetPoint("CENTER", b, "LEFT", 22, 0)
    C.SetIcon(icon, ns.Icons[t.icon])
    C.IconShadow(b, icon, "BORDER")
    b.text = Text(b, 14)
    b.text:SetPoint("LEFT", b, "LEFT", 46, 0)
    b.text:SetWidth(162)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b.text:SetText(t.label)
    b.key = t.key
    b.on = function(v) glow:SetShown(v); edge:SetShown(v) end
    return b
end

local function BuildNav(self, f)
    self.nav = {}
    local y = 82
    for _, t in ipairs(THEMES) do
        if not t.book or t.book == "style" then
            local group = t.key == "style" and "Start here" or t.group
            if group then
                y = y + (t.key == "style" and 0 or 10)
                local head = Text(f, 12, "muted")
                head:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -y)
                head:SetText(group)
                y = y + 19
            end
            local b = NavRow(f, t)
            b:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -y)
            b:SetScript("OnClick", function() self:ClearSearch(); self:ShowSection(t.key); Click() end)
            self.nav[#self.nav + 1] = b
            y = y + 39
        end
    end
    self.navEnd = y
end

local ROOT = {
    { "options", "Options", "misc", function(self) self:ShowSection(self.lastTheme or "style", self.lastTab) end },
    { "profiles", "Profiles", "journal", function(self) self:ShowSection("profiles") end },
    { "edit", "Edit Mode", "repair", function() ns:SlashCommand("edit") end },
    { "test", "Test mode", "need", function(self) self:ShowSection("test") end },
}
local function BuildRoot(self, f)
    self.root = {}
    for i, it in ipairs(ROOT) do
        local b = CreateFrame("Button", nil, f)
        b:SetSize(84, 76)
        b:SetPoint("TOP", f, "BOTTOM", (i - 2.5) * 92, 20)
        b:SetFrameLevel(f:GetFrameLevel() + 30)
        local halo = b:CreateTexture(nil, "BACKGROUND", nil, 1)
        halo:SetTexture(ns.API.GetMedia("FX\\soft_light"))
        halo:SetVertexColor(1, 0.76, 0.32)
        halo:SetBlendMode("ADD")
        halo:SetSize(96, 96)
        local icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
        icon:SetPoint("CENTER", b, "TOP", 0, -28)
        halo:SetPoint("CENTER", icon, "CENTER", 0, 0)
        C.SetIcon(icon, ns.Icons[it[3]])
        C.IconShadow(b, icon, "BACKGROUND", 2)
        local lit = b:CreateTexture(nil, "HIGHLIGHT")
        lit:SetAllPoints(icon)
        C.SetIcon(lit, ns.Icons[it[3]])
        lit:SetBlendMode("ADD")
        lit:SetAlpha(0.35)
        b.text = Text(b, 13)
        b.text:SetPoint("TOP", b, "TOP", 0, -59)
        b.text:SetText(it[2])
        b.key, b.halo = it[1], halo
        local at, want = 50, 50
        local function Grow(_, el)
            at = at + (want - at) * math.min(1, el * 16)
            if math.abs(want - at) < 0.2 then at = want; b:SetScript("OnUpdate", nil) end
            icon:SetSize(at, at)
        end
        icon:SetSize(at, at)
        b.on = function(v)
            b.active = v
            halo:SetShown(v)
            halo:SetAlpha(0.95)
            want = v and 58 or 50
            C.Paint(b.text, v and "title" or "text")
            b:SetScript("OnUpdate", Grow)
        end
        b:SetScript("OnEnter", function() want = 60; b:SetScript("OnUpdate", Grow) end)
        b:SetScript("OnLeave", function() want = b.active and 58 or 50; b:SetScript("OnUpdate", Grow) end)
        b:SetScript("OnClick", function() Click(); self:ClearSearch(); it[4](self) end)
        self.root[i] = b
    end
end

local function Book(self, f, name, x, w)
    local panel = CreateFrame("Frame", nil, f)
    panel:SetPoint("TOPLEFT", f, "TOPLEFT", x - 26, -BOOK_TOP)
    panel:SetSize(w + 26 + 22, BOOK_H)
    panel:Hide()
    if ns.Pad then ns.Pad.Pass(panel) end
    local book = { name = name, panel = panel, w = w, list = {}, y = 26, sections = {} }
    ns.WindowKit.Scroller(book, panel, STEP)
    book.child:SetWidth(w + 27)
    local left = 0
    local function Glide(p, el)
        local part = math.abs(left) < 0.005 and left or left * (1 - math.exp(-14 * el))
        left = left - part
        book.Wheel(part)
        if left == 0 then p:SetScript("OnUpdate", nil) end
    end
    local function Track() self:Track(book) end
    panel:SetScript("OnMouseWheel", function(_, d)
        if left * d < 0 then left = 0 end
        left = math.max(-8, math.min(8, left + d * 1.6))
        book.free = true
        panel:SetScript("OnUpdate", Glide)
    end)
    panel:SetScript("OnHide", function() left = 0; panel:SetScript("OnUpdate", nil) end)
    book.thumb:HookScript("OnMouseDown", function() left = 0; book.free = true end)
    book.scroll:HookScript("OnVerticalScroll", Track)
    book.Go = function(y, smooth)
        book.free = false
        local at = book.scroll:GetVerticalScroll() or 0
        left = 0
        if smooth and panel:IsVisible() then
            left = (at - y) / STEP
            panel:SetScript("OnUpdate", Glide)
        else
            panel:SetScript("OnUpdate", nil)
            book.Wheel((at - y) / STEP)
        end
    end
    return book
end

local function BuildSection(self, book, t, d)
    local name, off = d[4], nil
    local sec = { theme = t, tab = d[1], label = d[2], sub = d.sub or "", pic = d.pic, y = book.y - 8, book = book }
    local box = CreateFrame("Frame", nil, book.child)
    box:SetPoint("TOPLEFT", book.child, "TOPLEFT", 20, -book.y)
    box:SetWidth(book.w)
    sec.title = Title(box, 0, 0, book.w, d[2], 16)
    local body = CreateFrame("Frame", nil, box)
    body.wide, body.sec = book.name == "style", sec
    local top, from = 40, #self.controls
    if name and Group(name) then
        box.sec = sec
        if not self.moduleRows[name] then
            local row = Module(self, box, name, OWN_NAME[name] or d[2], "Off: the game's own comes back")
            row:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -top)
            row:SetWidth(book.w)
            row.home = { box, 0, top, book.w }
            self.moduleRows[name] = row
            top = top + LINE_H + 2
        end
        off = { Refresh = function() body:SetAlpha(Group(name).db.profile.enabled ~= false and 1 or 0.45) end }
    end
    body:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -top)
    body:SetWidth(book.w)
    local col = Column(body, 0, 0, book.w)
    local ok, err = pcall(d[3], self, body, col)
    if not ok then ns:Print("Options: " .. d[2] .. " failed: " .. tostring(err)) end
    if off then tinsert(self.controls, off) end
    body:SetHeight(math.max(1, col.y))
    box:SetHeight(top + col.y)
    body.bottom, sec.body, sec.key = col.y, body, t.key .. "/" .. d[1]
    self.pages[sec.key], self.sections[sec.key] = body, sec
    book.sections[#book.sections + 1] = sec
    book.y = book.y + top + col.y + SECTION_GAP
    for i = from + 1, #self.controls do
        local row = self.controls[i]
        if row.words then self.entries[#self.entries + 1] = { row = row, path = t.label .. (d[2] ~= t.label and " > " .. d[2] or "") } end
    end
end

local function BuildBooks(self, f)
    self.pages, self.sections, self.entries, self.moduleRows = {}, {}, {}, {}
    self.books = {
        style = Book(self, f, "style", WIDE_X, WIDE_W), list = Book(self, f, "list", LIST_X, CW),
        profiles = Book(self, f, "profiles", LIST_X, CW), test = Book(self, f, "test", LIST_X, CW),
    }
    for _, t in ipairs(THEMES) do
        local book = self.books[t.book or "list"]
        t.first = nil
        for _, d in ipairs(t.sections) do
            if not d[5] or d[5]() then
                BuildSection(self, book, t, d)
                t.first = t.first or d[1]
            end
        end
    end
    local seen = BOOK_H - 12
    for name, book in pairs(self.books) do
        local last = book.sections[#book.sections]
        local total = book.y
        if name == "list" then
            for i = #book.sections, 1, -1 do if book.sections[i].theme == last.theme then last = book.sections[i] end end
            total = math.max(total, last.y + seen)
        end
        book.Top()
        book.Fit(seen, total)
    end
    local hidden = CreateFrame("Frame", nil, f)
    hidden:Hide()
    for _, l in ipairs(LINKS) do
        local row = ButtonRow(self, hidden, l[1], l[2], "Open", function() self:ClearSearch(); self:ShowSection(l[3], l[4]) end)
        row.words = row.words .. " " .. l[5]
        row.home = { hidden, 0, 0, CW }
        row.pic = "icon:" .. Theme(l[3]).icon
        tinsert(self.entries, 1, { row = row, path = Theme(l[3]).label })
    end
end

local ACTS = {
    move = { "Move them: Edit Mode", function() ns:SlashCommand("edit") end },
    raid = { "See a test raid", function(self) self:TryScene("raid") end },
    boss = { "See a test boss", function(self) self:TryScene("boss") end },
}
M.TryScene = function(self, scene)
    local t = Group("TestMode")
    if not t then return end
    t:SetScene(scene)
    if t.scene and self.frame then self.frame:Hide() end
end

local function BuildView(self, f)
    local v = CreateFrame("Frame", nil, f)
    v:SetPoint("TOPLEFT", f, "TOPLEFT", VIEW_X, -48)
    v:SetSize(VIEW_W, 640)
    self.view = v
    self:BuildPicture(v, VIEW_W, 216)
    v.title = Text(v, 17, "title")
    v.title:SetPoint("TOPLEFT", v, "TOPLEFT", 2, -230)
    v.title:SetWidth(VIEW_W - 4)
    v.title:SetJustifyH("LEFT")
    v.text = Text(v, 13, "sub")
    v.text:SetPoint("TOPLEFT", v.title, "BOTTOMLEFT", 0, -10)
    v.text:SetWidth(VIEW_W - 8)
    v.text:SetJustifyH("LEFT")
    v.text:SetSpacing(4)
    v.acts = {}
    for i = 1, 2 do
        local b = ActionButton(v, "", i == 1, VIEW_W - 4)
        b:SetPoint("BOTTOM", v, "BOTTOM", 0, (i - 1) * 38)
        v.acts[i] = b
    end
end

M.Point = function(self, row)
    if self.pointed == row then return end
    if self.pointed and self.pointed.glow then self.pointed.glow:Hide() end
    self.pointed = row
    if row and row.glow then row.glow:Show() end
    self:Explain()
end

M.Explain = function(self)
    local v = self.view
    if not (v and v:IsShown()) then return end
    local row, sec = self.pointed, self.sections[self.section]
    if row and row.sec then sec = row.sec end
    local info = row and row.info
    v.title:SetText(row and row.label or sec.label)
    local text = info and info[2] or row and row.desc or sec.sub
    if row and row.reload then text = text .. (text ~= "" and "\n\n" or "") .. "- Changes after a reload." end
    v.text:SetText(text)
    self.kind = row and row.pic or info and info[1] or sec.pic
    self:Picture()
    for i, b in ipairs(v.acts) do
        local act = ACTS[sec.theme.acts and sec.theme.acts[i]]
        b:SetShown(act ~= nil and not self.searching)
        if act then
            b.label:SetText(act[1])
            b:SetScript("OnClick", function() Click(); act[2](self) end)
        end
    end
end

M.MarkNav = function(self)
    local t = Theme(self.theme)
    local root = t.book ~= "style" and t.book or "options"
    if root == "options" then self.lastTheme, self.lastTab = self.theme, self.tab end
    for _, b in ipairs(self.nav) do
        local on = b.key == self.theme
        b.on(on)
        C.Paint(b.text, on and "title" or "text")
    end
    for _, b in ipairs(self.root) do b.on(b.key == root) end
end

M.Track = function(self, book)
    if not book.free or self.searching or self.book ~= book then return end
    local at, now = (book.scroll:GetVerticalScroll() or 0) + 120, book.sections[1]
    for _, s in ipairs(book.sections) do if s.y <= at then now = s end end
    if now.key == self.section then return end
    self.theme, self.tab, self.section = now.theme.key, now.tab, now.key
    self:MarkNav()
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

local RESULTS = 14
M.Search = function(self, query)
    SendHome(self)
    query = strtrim(query or ""):lower()
    local on = query ~= ""
    self.searching = on
    self.results:SetShown(on)
    if not on then self:ShowSection(self.theme, self.tab) return end
    for _, b in pairs(self.books) do b.panel:Hide() end
    self.rule:Show()
    self.view:Show()
    local hits = {}
    for rank = 1, 3 do
        for _, e in ipairs(self.entries) do
            local at = e.row.label:lower():find(query, 1, true) and 1 or e.row.words:find(query, 1, true) and 2
                or e.path:lower():find(query, 1, true) and 3
            if at == rank then hits[#hits + 1] = e end
        end
    end
    local y, room = 66, self.results:GetHeight()
    self.found = {}
    for i, path in ipairs(self.paths) do
        local e = hits[i]
        local h = e and e.row:GetHeight() + 20
        if e and #self.found == i - 1 and y + h <= room then
            path:SetPoint("TOPLEFT", self.results, "TOPLEFT", IN, -y)
            path:SetText(e.path)
            path:Show()
            e.row:SetParent(self.results)
            e.row:ClearAllPoints()
            e.row:SetPoint("TOPLEFT", self.results, "TOPLEFT", 0, -(y + 13))
            e.row:SetWidth(CW)
            self.found[i] = e
            y = y + h
        else
            path:Hide()
        end
    end
    self.count:SetText(#hits == 0 and "Nothing found. Try another word." or #hits == 1 and "1 option"
        or #hits > #self.found and ("The first " .. #self.found .. " of " .. #hits .. " options") or (#hits .. " options"))
    self.pointed = nil
    self:Point(self.found[1] and self.found[1].row)
    self:Explain()
    self:Refresh()
end

M.ClearSearch = function(self)
    if not self.searching then return end
    self.edit:SetText("")
    self.edit:ClearFocus()
    if self.searching then self:Search("") end
end

local function BuildSearch(self, f)
    local s = CreateFrame("Frame", nil, f)
    s:SetSize(204, 34)
    s:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -22)
    C.Long(s, s, "input_editbox", "base", "ARTWORK")
    local edit = CreateFrame("EditBox", nil, s)
    edit:SetPoint("TOPLEFT", s, "TOPLEFT", 16, 0)
    edit:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -14, 0)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(30)
    C.StyleText(edit, 14)
    C.Paint(edit, "text")
    local hint = Text(edit, 14, "muted")
    hint:SetPoint("LEFT", edit, "LEFT", 2, 0)
    hint:SetText("Search")
    local function Hint() hint:SetShown(edit:GetText() == "" and not edit:HasFocus()) end
    self.edit = edit
    local r = CreateFrame("Frame", nil, f)
    r:SetPoint("TOPLEFT", f, "TOPLEFT", LIST_X, -40)
    r:SetSize(CW, 650)
    r:Hide()
    Title(r, 0, 0, CW, "Search")
    self.results = r
    self.count = Text(r, 13, "sub")
    self.count:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -38)
    self.paths = {}
    for i = 1, RESULTS do self.paths[i] = Text(r, 11, "title") end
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
    local f = Window("GonkastUIOptionsFrame", W, H)
    self.frame = f
    f:SetClampRectInsets(0, 0, 0, -58)

    local pt = self.db.profile.point
    if type(pt) == "table" and pt[1] then
        f:SetPoint(pt[1], UIParent, pt[2] or pt[1], pt[3] or 0, pt[4] or 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 34)
    end
    C.Draggable(f, f, function()
        local a, _, b, x, y = f:GetPoint(1)
        self.db.profile.point = { a, b, x, y }
    end)

    local function Shade(x0, x1, alpha)
        local t = f:CreateTexture(nil, "BACKGROUND", nil, 1)
        t:SetPoint("TOPLEFT", f, "TOPLEFT", x0, -8)
        t:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", x1, 8)
        t:SetColorTexture(0.04, 0.03, 0.02, alpha)
    end
    Shade(8, SIDE, 0.55)
    Shade(SIDE, W - 8, 0.68)
    local cut = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    cut:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE, -10)
    cut:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", SIDE + 1, 10)
    C.PaintLine(cut, 0.7)
    local under = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    under:SetSize(200, 1)
    under:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -69)
    C.PaintLine(under, 0.6)
    self.rule = CreateFrame("Frame", nil, f)
    self.rule:SetAllPoints(f)

    local close = SkinButton(CreateFrame("Button", nil, f), "close_button_x")
    close:SetSize(26, 26)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -16)
    close:SetFrameLevel(f:GetFrameLevel() + 55)
    close:SetScript("OnClick", function() f:Hide() end)

    BuildNav(self, f)
    BuildRoot(self, f)
    BuildBooks(self, f)
    BuildView(self, f)
    BuildSearch(self, f)

    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = Text(f, 12, "muted")
    version:SetPoint("BOTTOM", f, "BOTTOMLEFT", 122, 22)
    version:SetText("GonkastUI " .. (getMeta and getMeta(Addon, "Version") or ""))
    self.version = version
    local apply = ReloadButton(f, "Apply & Reload", 196)
    apply.Arm(true)
    apply:SetScript("OnClick", function()
        ns:Print(InCombatLockdown() and "Leave combat, then press it again." or "Type /reload to apply your changes.")
    end)
    apply:SetPoint("BOTTOM", f, "BOTTOMLEFT", 122, 18)
    self.applyBtn = apply
    self.reloadNote = Text(f, 13)
    MarkReload(self, "none", false)

    f:SetScript("OnShow", function() self:Refresh() end)
    f:HookScript("OnHide", function()
        CloseList(self)
        self:ClearSearch()
        if self.viewer then self.viewer:Hide() end
    end)
    self:ShowSection("style")
end

M.ShowSection = function(self, key, tab, part)
    if ALIAS[key] and not tab then key, tab = ALIAS[key][1], ALIAS[key][2] end
    local t = Theme(key)
    if not t then return end
    local sec = self.sections[key .. "/" .. (tab or t.first)] or self.sections[key .. "/" .. t.first]
    if self.searching then self:ClearSearch() end
    CloseList(self)
    if self.viewer then self.viewer:Hide() end
    local book = self.books[t.book or "list"]
    local same = self.book == book
    self.theme, self.tab, self.section, self.book = key, sec.tab, sec.key, book
    for _, b in pairs(self.books) do b.panel:SetShown(b == book) end
    self.results:Hide()
    local wide = book.name == "style"
    self.rule:SetShown(not wide)
    self.view:SetShown(not wide)
    self:MarkNav()
    book.Go(sec == book.sections[1] and 0 or sec.y, same)
    if self.pointed and self.pointed.glow then self.pointed.glow:Hide() end
    self.pointed = part and self.moduleRows[part] or nil
    self:Refresh()
    self:Explain()
end

M.Refresh = function(self)
    for _, row in ipairs(self.controls or {}) do
        if row.Refresh then pcall(row.Refresh) end
    end
    self:Picture()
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

local function LooseCheck(self, page, label, get, set)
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

M.Kit = {
    MAP_W = MAP_W, MAP_H = MAP_H, SCREEN = SCREEN, ICONS = SKIN_ICONS,
    Window = Window, Text = Text, Piece = Piece, Strap = Strap, Switch = Switch, ActionButton = ActionButton, SkinButton = SkinButton,
    Inset = Inset, Carved = Carved, SoftShadow = SoftShadow, SkinPiece = SkinPiece,
    WIDE = WIDE_W, ROUND = ROUND, GLOW = GLOW, SkinHole = SkinHole, WorldArt = WorldArt, Watch = Watch, Title = Title,
    DrawMap = DrawMap, DrawBar = DrawBar, DrawSlots = DrawSlots, Click = Click, ReloadButton = ReloadButton, Check = LooseCheck,
}
