local Addon, ns = ...

local M = ns:NewModule("Options")
M.label = "Options panel"
M.defaults = { profile = { point = false } }

local C = ns.Canvas

local W, H = 1000, 680
local MAP_W, MAP_H = 432, 243
local STAGE = { x = 28, y = 156, w = 548, h = 308 }
local LIST_X, LIST_Y, CW, ROOM = 612, 156, 360, 454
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

local function Live(db, key)
    local function Now() return key and db.profile[key] or db.profile end
    return setmetatable({}, { __index = function(_, k) return Now()[k] end, __newindex = function(_, k, v) Now()[k] = v end })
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
    C.Paint(self.reloadNote, n > 0 and "title" or "sub")
    self.reloadNote:SetText(n == 0 and "Everything is saved" or n == 1 and "1 change needs a reload" or (n .. " changes need a reload"))
    self.reloadNote:ClearAllPoints()
    self.reloadNote:SetPoint("RIGHT", self.frame, "BOTTOMLEFT", n > 0 and W - 204 or W - 28, 37)
end

local LINE_H, SMALL_H, IN = 52, 36, 31

local function Lit(row, right)
    local wash = row:CreateTexture(nil, "BACKGROUND", nil, -1)
    wash:SetPoint("TOPLEFT", row, "TOPLEFT", -12, -1)
    wash:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", right or 12, row.mid and row.mid * 2 + 1 or 1)
    wash:SetColorTexture(1, 1, 1, 1)
    wash:SetGradient("HORIZONTAL", CreateColor(1, 0.78, 0.35, 0.24), CreateColor(1, 0.78, 0.35, 0.04))
    local edge = row:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT", wash, "TOPLEFT", 0, 0)
    edge:SetPoint("BOTTOMLEFT", wash, "BOTTOMLEFT", 0, 0)
    edge:SetWidth(2)
    edge:SetColorTexture(1, 0.78, 0.35, 1)
    local glow = {}
    glow.Show = function() wash:Show(); edge:Show() end
    glow.Hide = function() wash:Hide(); edge:Hide() end
    glow:Hide()
    row.glow = glow
end

local function Hover(self, row, f)
    f:HookScript("OnEnter", function() self:Point(row) end)
end

local function Row(self, page, label, desc, reload, h)
    local row = CreateFrame("Frame", nil, page)
    h = h or LINE_H
    row:SetHeight(h)
    row.mid = h < LINE_H and 0 or 2
    row.label, row.words = label, (label .. " " .. (desc or "")):lower()
    row.desc, row.reload, row.info, row.sec = desc, reload and true or false, self.INFO[label], page.sec
    Lit(row, h < LINE_H and 2 or nil)
    if h >= LINE_H then
        local line = row:CreateTexture(nil, "BORDER")
        line:SetHeight(1)
        line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 3)
        line:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 3)
        C.PaintLine(line, 0.5)
        row.line = line
    end
    local fs = Text(row, h < LINE_H and 14 or 15)
    fs:SetJustifyH("LEFT")
    fs:SetText(label)
    row.text = fs
    row.Indent = function(x)
        fs:ClearAllPoints()
        if h > LINE_H then fs:SetPoint("TOPLEFT", row, "TOPLEFT", x, -15) else fs:SetPoint("LEFT", row, "LEFT", x, row.mid) end
    end
    row.Indent(0)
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
    box:SetPoint("LEFT", row, "LEFT", 0, row.mid)
    row.Indent(IN)
    row.Mark = function(v) on:SetShown(v); off:SetShown(not v) end
    row.button = btn
    Hover(self, row, btn)
    return btn
end

local function Flip(self, row, btn, get, set, needsReload)
    local truth = function() return get() and true or false end
    local mark = Watch(self, row, truth, needsReload)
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

local function Toggle(self, page, label, get, set, needsReload, desc)
    local row = Row(self, page, label, desc, needsReload)
    local btn = Switch(row)
    btn:SetPoint("RIGHT", row, "RIGHT", 0, row.mid)
    btn:SetHitRectInsets(-CW, 0, -8, -8)
    Hover(self, row, btn)
    row.button, row.Mark = btn, btn.Set
    return Flip(self, row, btn, get, set, needsReload)
end

local function Check(self, page, label, get, set, desc, h)
    local row = Row(self, page, label, desc, nil, h or SMALL_H)
    return Flip(self, row, Tick(self, row, "checkbox"), get, set)
end

local TRACK_H, TRACK_W = 21, 146
local FILL_GOLD = { 0.86, 0.62, 0.16 }

local function Slider(self, page, label, min, max, step, get, set, fmt, needsReload, desc)
    local row = Row(self, page, label, desc, needsReload)
    local mark = Watch(self, row, get, needsReload)
    local te = Art().slider_track and Art().slider_track.base
    local tw = te and math.min(TRACK_W, math.floor(TRACK_H * te.w / te.h + 0.5)) or TRACK_W
    local track = CreateFrame("Frame", nil, row)
    track:SetSize(tw, TRACK_H)
    track:SetPoint("RIGHT", row, "RIGHT", -50, row.mid)
    local shadow = ArtTex(track, "slider_track", "shadow_outer", "BACKGROUND", -1)
    Fit(shadow, track, "slider_track", "shadow_outer")
    local tex = ArtTex(track, "slider_track", "base", "BACKGROUND", 0)
    tex:SetAllPoints(track)
    local val = Text(row, 14, "title")
    val:SetPoint("RIGHT", row, "RIGHT", 0, row.mid)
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
local function Secured(btn, parent)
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

local function ReloadButton(parent, label, width)
    return Secured(ActionButton(parent, label, true, width), parent)
end

local function ButtonRow(self, page, label, desc, text, onClick, primary)
    local row = Row(self, page, label, desc)
    local btn = ActionButton(row, text, primary, 140)
    btn:SetPoint("RIGHT", row, "RIGHT", 0, row.mid)
    btn:SetScript("OnClick", onClick)
    Hover(self, row, btn)
    row.button = btn
    return row
end

local function Radio(self, page, label, list, names, get, set, needsReload, desc)
    local row = Row(self, page, label, desc, needsReload)
    local mark = Watch(self, row, get, needsReload)
    for _, v in ipairs(list) do row.words = row.words .. " " .. tostring(names[v] or v):lower() end
    local btn = DropButton(row, CONTROL_W)
    btn:SetPoint("RIGHT", row, "RIGHT", 0, row.mid)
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

local function Pick(self, page, col, list, get, set, needsReload, words, small)
    local base, rows = get(), {}
    for i, it in ipairs(list) do
        local row = Row(self, page, it[2], it[3], needsReload, small and SMALL_H or nil)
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
    page.Start = function()
        for _, row in ipairs(rows) do if row.value == get() then return row end end
    end
    return rows
end

local function Needs(row, used)
    local refresh = row.Refresh
    row.Refresh = function()
        refresh()
        row:SetAlpha(used() and 1 or 0.45)
    end
    return row
end

local function Place(page, row, x, y, w)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", page, "TOPLEFT", x, -y)
    row:SetWidth(w)
    row.home = { page, x, y, w }
    return row
end

local function Column(page, x, y, width)
    local col = { x = x, y = y, w = width }
    col.Add = function(row, gap)
        if not row then return end
        Place(page, row, col.x, col.y, col.w)
        col.y = col.y + row:GetHeight() + (gap or 0)
        return row
    end
    return col
end

local function Halves(page, col)
    local n, top, w = 0, col.y, math.floor(col.w / 2) - 6
    return { Add = function(row)
        Place(page, row, col.x + n % 2 * (w + 12), top + math.floor(n / 2) * SMALL_H, w)
        n = n + 1
        col.y = top + math.ceil(n / 2) * SMALL_H + 6
        return row
    end }
end

local function Head(page, col, label)
    col.y = col.y + (col.y > 0 and 12 or 0)
    local fs = Text(page, 15, "title")
    fs:SetPoint("TOPLEFT", page, "TOPLEFT", col.x, -(col.y + 4))
    fs:SetText(label)
    col.y = col.y + 30
    return fs
end

local function Note(page, col, text)
    local fs = Text(page, 13, "muted")
    fs:SetPoint("TOPLEFT", page, "TOPLEFT", col.x, -(col.y + 10))
    fs:SetWidth(col.w)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    local high = fs:GetStringHeight()
    col.y = col.y + 12 + math.max(14, ns.API.IsSafeNumber(high) and high or 0)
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

local function BuildSize(self, page, col)
    local p = Live(ns.db)
    col.Add(Slider(self, page, "HUD scale", 0.6, 1.2, 0.05, C.HudScale, C.SetHudScale, Percent))
    col.Add(Slider(self, page, "Shadows", 0, 1, 0.05,
        function() return p.shadowAlpha or 1 end, function(v) p.shadowAlpha = v end, Percent, true))
    col.Add(Slider(self, page, "Shadow size", 0, 12, 1,
        function() return C.ShadowSize() end, function(v) p.shadowSize = v end,
        function(v) return math.floor(v + 0.5) .. " px" end, true))
    col.Add(Toggle(self, page, "Inner shadows",
        function() return p.innerShadow ~= false end, function(v) p.innerShadow = v end, true))
    col.Add(Toggle(self, page, "Combat animations",
        function() return p.juice ~= false end, function(v) p.juice = v end))
    col.Add(ButtonRow(self, page, "Default look", nil, "Reset look",
        function() ns.Pad.Popup("GONKASTUI_RESET_LOOK") end))
end

local function BuildText(self, page, col)
    local f = Live(ns.db, "font")
    local function live(key) return function(v) f[key] = v; C.RestyleAll() end end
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
        local row = Radio(self, page, "Cast bars", { "bar", "health", "off" },
            { bar = "Separate bar", health = "Fill the health bar", off = "Off" },
            function() return cb.db.profile.enabled == false and "off" or cb.db.profile.castStyle end,
            function(v)
                cb.db.profile.enabled = v ~= "off"
                if v ~= "off" then
                    if cb:IsEnabled() then cb:SetStyle(v) else cb.db.profile.castStyle = v end
                end
                MarkReload(self, "CastBar", (v ~= "off") ~= (cb:IsEnabled() and true or false))
            end)
        row.words = row.words .. " your casts and target's"
        col.Add(row)
    end
    if not uf then return end
    col.Add(Toggle(self, page, "Hide your health and mana text", function() return uf.db.profile.quietText == true end,
        function(v) if uf:IsEnabled() then uf:SetQuietText(v) else uf.db.profile.quietText = v end end, nil,
        "Until you fight or point at each bar"))
    BuildPortrait(self, page, col)
end

local function BuildGroup(self, page, col)
    local uf = Group("UnitFrames")
    if not uf then return end
    local p = Live(uf.db)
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
    local p, plates = Live(au.db), C.Layout() == "plates"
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
    col.Add(Radio(self, page, "On your party", { "mouse", "combat", "always" },
        { mouse = "With the mouse", combat = "In combat", always = "Always" },
        function() return p.partyShow or "mouse" end,
        function(v) au:SetPartyShow(v) end, nil, "When its buffs and debuffs show"))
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
    { "plates", "NamePlates", "Suggested nameplate settings", "Sets the game's own nameplate options for this interface.",
        "Nameplates for everyone, stacked, and no names twice. Off: yours come back.",
        function() return Group("NamePlates").Recommended() end, function(v) Group("NamePlates").SetRecommended(nil, v) end },
}

local function BuildAllies(self, page, col)
    local np = Group("NamePlates")
    if not np then return end
    local p = Live(np.db)
    col.Add(Toggle(self, page, "Name only", function() return p.friendlyNameOnly ~= false end,
        function(v) if np:IsEnabled() and np.SetNameOnly then np:SetNameOnly(v) else p.friendlyNameOnly = v end self:Refresh() end,
        nil, "No health bar over friendly players"))
    Needs(col.Add(Toggle(self, page, "Friendly NPCs", function() return np:NpcNames() end,
        function(v) if np:IsEnabled() then np:SetNpcNames(v) else p.npcNames = v end end, nil, "Off: the game's own names, with what they do")),
        function() return p.friendlyNameOnly ~= false end)
    Needs(col.Add(Toggle(self, page, "Guild under the name", guildOn, setGuild, nil, "The guild of other players")),
        function() return p.friendlyNameOnly ~= false end)
    Note(page, col, "In dungeons and raids the game draws those names, without the guild.")
end

local function BuildPlates(self, page, col)
    local np, uf = Group("NamePlates"), Group("UnitFrames")
    if not np then return end
    local p = Live(np.db)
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
    col.Add(Radio(self, page, "Threat warning", { "bar", "edge", "off" },
        { bar = "Color the bar", edge = "Red edge only", off = "Off" },
        function() return p.threat == false and "off" or p.threatBar == false and "edge" or "bar" end,
        function(v)
            for _, m in pairs({ np, uf }) do
                if m:IsEnabled() and m.SetThreat then m:SetThreat(v ~= "off") else m.db.profile.threat = v ~= "off" end
            end
            if v == "off" then return end
            if np:IsEnabled() then np:SetThreatBar(v == "bar") else p.threatBar = v == "bar" end
        end, nil, "In a group. Red: it's on you"))
    col.Add(Toggle(self, page, "Class colors on enemy players", function() return p.foeClass == true end,
        function(v) if np:IsEnabled() then np:SetClassFoes(v) else p.foeClass = v end end, nil, "Off: red, like every enemy"))
    if np.Recommended then
        local row = col.Add(Toggle(self, page, "Suggested game settings", function() return np.Recommended() end,
            function(v) np.SetRecommended(nil, v) end, nil, "The game's own nameplate options, as we suggest them"))
        row.words = row.words .. " recommended nameplate settings"
    end
end

local function BuildNumbers(self, page, col)
    local hud = Group("PlateHUD")
    if hud and hud.SetDamageText then
        col.Add(Toggle(self, page, "Our damage numbers", function() return hud.db.profile.damageText ~= false end,
            function(v) if hud:IsEnabled() then hud:SetDamageText(v) else hud.db.profile.damageText = v end end,
            nil, "Off shows the game's own instead"))
        Needs(col.Add(Slider(self, page, "Number size", 0.7, 2, 0.1, function() return hud.db.profile.textSize or 1 end,
            function(v) hud.db.profile.textSize = v end, Percent)), function() return hud.db.profile.damageText ~= false end)
        Needs(col.Add(Toggle(self, page, "Smaller experience text", xpOn, setXP, nil, "The experience that floats over the world")),
            function() return hud.db.profile.damageText ~= false end)
    end
end

local function BuildPlateIcons(self, page, col)
    local np = Group("NamePlates")
    if not np then return end
    local p = Live(np.db)
    local function aura(key, label, desc)
        return col.Add(Toggle(self, page, label, function() return p[key] ~= false end,
            function(v) p[key] = v; if np:IsEnabled() then np:ApplyAuras() end end, nil, desc))
    end
    aura("plateDebuffs", "Your debuffs on enemies", "Over the name")
    aura("plateControl", "Crowd control on enemies", "Bigger, on the right")
    aura("plateBuffs", "Enemy buffs", "On the left: the important ones")
    local only = aura("aurasTargetOnly", "Only on your target", "Off shows them on every enemy")
    Needs(only, function() return p.plateDebuffs or p.plateControl or p.plateBuffs end)
    Needs(col.Add(Slider(self, page, "Icon size", 0.7, 1.6, 0.1, function() return p.auraSize or 1 end,
        function(v) if np:IsEnabled() then np:SetAuraSize(v) else p.auraSize = v end end, Percent)),
        function() return p.plateDebuffs or p.plateControl or p.plateBuffs end)
    local hud = C.Layout() == "plates" and Group("PlateHUD")
    if hud and hud.SetIconSize then
        Head(page, col, "By your frame and your target's")
        for _, it in ipairs({ { "myIcons", "Your icon size", "Your buffs and debuffs" }, { "targetIcons", "Target's icon size", "Over its bar" } }) do
            col.Add(Slider(self, page, it[2], 0.7, 1.6, 0.1, function() return hud.db.profile[it[1]] or 1 end,
                function(v) if hud:IsEnabled() then hud:SetIconSize(it[1], v) else hud.db.profile[it[1]] = v end end, Percent, nil, it[3]))
        end
    end
end

local function BuildBars(self, page, col)
    local ab = Group("ActionBars")
    local by, blocker
    if ab and ab.GetStandDown then by, blocker = ab:GetStandDown() end
    if by == "Bartender4" then
        C.Paint(Note(page, col, "Bartender4 has your action bars, so ours stay hidden. Explorer Mode fades its bars too."), "ready")
        Note(page, col, _G.LibStub("Masque", true) and "For our art on its buttons, type /msq and choose the GonkastUI skin."
            or "With the Masque addon, its buttons can wear our art.")
    elseif blocker then
        C.Paint(Note(page, col, "Hidden while " .. blocker .. " is on. Turn it off in the game's AddOns list and reload."), "ready")
    end
    if blocker then col.y = col.y + 10 end
    local list = {
        { "paged", "Paged", "8 buttons; Alt + wheel turns the page" },
        { "stacked", "Stacked", "The game's bars, each one your way" },
        { "dynamic", "Dynamic", "8 buttons; hold a key to show another bar" },
        { "pad", "Controller", "Like Paged, played with your controller" },
    }
    local like = C.Like()
    if like then list = { list[2], list[4] } end
    for _, it in ipairs(list) do it[4] = "bars:" .. it[1] end
    page.cards = Pick(self, page, col, list, function() return C.BarMode() end, C.SetBar, true, "action bar style buttons")
    if ab then
        local b = Live(ab.db)
        local rows = ab:IsEnabled() and ab.rows and ab:Bars() or {}
        local function Switched(key, v)
            if not ab:SetShape(key, "on", v) and InCombatLockdown() then ns:Print("Action bars can't be changed in combat.") end
        end
        if #rows > 0 and C.FreeBars() then
            Head(page, col, "Bars on screen")
            local halves = Halves(page, col)
            for _, bar in ipairs(rows) do
                if not bar.locked then
                    halves.Add(Check(self, page, tonumber(bar.name) and "Action bar " .. bar.name or bar.key == "petbar" and "Pet bar" or "Stance bar",
                        function() return ab.Shape(bar.key).on end, function(v) Switched(bar.key, v) end))
                end
            end
            Note(page, col, "Move things around: each bar has its own place, buttons, rows, direction and size.")
            col.y = col.y + 12
        elseif like then
            col.Add(Toggle(self, page, "Side bar", function() return ab.Shape("sidebar").on end,
                function(v) Switched("sidebar", v) end, nil, "12 more buttons on the right edge: the game's right bar"))
        end
        if not like then
            Needs(col.Add(Toggle(self, page, "Honeycomb", function() return b.comb ~= false end,
                function(v) b.comb = v end, true, "Only in the Nameplates layout, without Stacked")),
                function() return C.Layout() == "plates" and C.BarMode() ~= "stacked" end)
        end
        Needs(col.Add(Toggle(self, page, "Same three bars", function() return b.sameBars == true end,
            function(v) b.sameBars = v; ab:ApplySameBars() end, nil, "Bars 2 and 3 have the same spells as in Stacked")),
            function() return C.BarMode() ~= "stacked" end)
        col.Add(Toggle(self, page, "Hide empty buttons", function() return b.hideEmpty == true end,
            function(v) b.hideEmpty = v; ab:ApplyEmpty() end, nil, "They come back while you drag a spell"))
    end
    if _G.C_GamePad and not _G.ConsolePort then
        col.Add(Toggle(self, page, "Use a controller", function() return GetCVar("GamePadEnable") == "1" end,
            function(v) SetCVar("GamePadEnable", v and "1" or "0") end, nil, "Turns on the game's own support; no other addon needed"))
    end
    if ns.Pad and ns.Pad.Native() and not blocker then
        Note(page, col, "Controller: hold LT, RT or both for the other bars, in every style.")
        Note(page, col, "LB + RB and left or right on the d-pad turns the page.")
    end
end

local function BuildDynamic(self, page, col)
    local ab = Group("ActionBars")
    if not ab then return end
    local p = Live(ab.db)
    local function used() return C.BarMode() == "dynamic" end
    Needs(col.Add(Toggle(self, page, "Diamonds next to the bar", function() return p.modGems ~= false end,
        function(v) p.modGems = v; ab:ApplyModGems() end, nil, "Show which keys you are holding")), used)
    Needs(col.Add(Toggle(self, page, "Mouse buttons 4 and 5", function() return p.mouseHold ~= false end,
        function(v) p.mouseHold = v; ab:ApplyMouseHold() end, nil, "Hold one to change bars. Off: use Alt")), used)
    Note(page, col, "Keys: Shift, Ctrl, mouse 4 or mouse 5.")
    Note(page, col, "Controller: LT, LB, RT or RB.")
end

local function Bound(...)
    for i = 1, select("#", ...) do
        local key = GetBindingKey((select(i, ...)))
        if key then return GetBindingText and GetBindingText(key) or key end
    end
end

local function ActionCombat()
    local m = ns:GetModule("ActionCombat", true)
    return m and m.Active and m.Active() or false
end

local function MouseHold()
    local m = ns:GetModule("ActionBars", true)
    return not (m and m.db) or m.db.profile.mouseHold ~= false
end

local RADIAL_KEY = "GONKASTUI_RADIAL"
local CONTROLS = {
    { "radial", "Radial menu", function()
        local key = Bound(RADIAL_KEY)
        if not key then
            return "No key yet", "Mounts, group marks, emotes and game menus. It needs a key to open.",
                "Set its key in Action bars, Radial menu."
        end
        return key, "Hold the key, point at an option and release. Or tap it and click.",
            "The mouse wheel changes the theme. Right-click adds an option to Favorites."
    end },
    { "frames", "Menu of a frame", function(w)
        return "Right-click", "Right-click a frame: invite, whisper, trade, inspect, set focus...",
            w.layout == "plates" and "In combat, use the next one for you and your target." or "Left-click selects it. Your portrait opens your character."
    end },
    { "frames", "Menu in combat", function(w)
        if w.layout ~= "plates" then
            return "Right-click", "The same as out of combat: right-click the frame.", "With the Nameplates layout it is Alt + right-click."
        elseif ActionCombat() then
            return "Not available", "Action Combat Mode uses Alt + right-click for itself.", "Out of combat, free the cursor and right-click the frame."
        end
        return "Alt + right-click", "Opens your target's menu from anywhere on the screen, in combat too.", "With no target, it opens yours."
    end },
    { "bars", "Change bar", function(w)
        if w.bar == "stacked" then
            return "Not needed", "Your bars are always visible.", "In Edit Mode you add bars, turn them and move each one."
        elseif w.bar == "pad" then
            if not _G.ConsolePort then
                return "D-pad", "Left and right turn the page; up goes back to the first.", "Hold LT with X, Y or B for buttons 6, 7 and 8."
            end
            return "ConsolePort", "The buttons and modifiers are the ones you set in ConsolePort.", "Each button shows the controller button that casts it."
        elseif w.bar == "dynamic" then
            return "Hold a key", MouseHold() and "Shift: bar 2. Ctrl: bar 3. Mouse button 4: bar 4. Mouse button 5: bar 5."
                or "Shift: bar 2. Ctrl: bar 3. Alt: bar 4.", "Hold two for more bars. With a controller: LT, LB, RT and RB."
        end
        return "Alt + wheel", "Turns the page with the mouse anywhere, in combat too.", "Over the bar, the wheel alone is enough."
    end },
    { "bags", "Bags", function()
        return Bound("TOGGLEBACKPACK", "OPENALLBAGS") or "No key yet", "Opens and closes the bag window.", "/gui bags does the same."
    end },
    { "quests", "Quests", function()
        return "Click", "Click a quest to see it on the map. Right-click to follow it.", "Shift + click removes it from the list."
    end },
    { "map", "Addon buttons", function()
        return "Click", "Click the medallion on the minimap to see the buttons of your addons.",
            "Right-click it to change between experience, reputation and honor."
    end },
    { "explorer", "Show the interface", function()
        return Bound("GONKASTUI_PEEK") or "No key yet", "Explorer Mode hides the interface. Hold this key to see it.",
            "Set it in the game's Options > Keybindings > AddOns."
    end },
    { "edit", "Edit Mode", function()
        return "/gui edit", "Drag each piece where you want it, resize it with the mouse wheel. Right-click puts it back.",
            "Moving pieces takes you out of the layout's design. /gui edit reset puts them all back."
    end },
    { "all", "Options", function()
        return Bound("GONKASTUI_OPTIONS") or "/gui", "Opens and closes this window.", "/gui welcome opens the welcome again."
    end },
}
local function Native() return ns.Pad and ns.Pad.Native() or false end

local WORDS = { PADFORWARD = "Menu", PAD4 = "Y", PADLSHOULDER = "LB", PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT",
    PADDUP = "Up", PAD2 = "B", PADDRIGHT = "Right" }
local function Keys(...)
    local out = {}
    for i, key in ipairs({ ... }) do out[i] = ns.Pad.Icon(key) or WORDS[key] end
    return table.concat(out, " + ")
end

local PAD_CONTROLS = {
    [1] = { "Radial menu", function()
        return Keys("PADFORWARD"), "Point with the right stick and release: character, bags, map, spells and more.",
            "Inside: left for favorites, right for the GonkastUI options, up for emotes, B to close."
    end },
    [2] = { "Menu of your target", function()
        return Keys("PAD4"), "With a target: invite, whisper, trade, inspect, set focus...", "For yourself or an ally, target them first."
    end },
    [3] = { "Pick a target", function()
        return Keys("PADLSHOULDER") .. " / " .. Keys("PADRSHOULDER"), "The left one picks allies, the right one enemies.",
            "B cancels your spell. With nothing to cancel, it clears the target."
    end },
    [4] = { "Change bar", function()
        return Keys("PADLTRIGGER") .. " / " .. Keys("PADRTRIGGER"), "Hold one, or both, and the buttons show another bar.",
            "Hold LB and RB, then left or right, to turn the page."
    end },
    [5] = { "Bags", function()
        return Keys("PADLSHOULDER", "PADRSHOULDER", "PAD2"), "Opens your bags. They are in the radial menu too.",
            "In a window: D-pad to move, A to choose, X to use, B to close."
    end },
    [6] = { "Quests and chat", function()
        return Keys("PADLSHOULDER", "PADRSHOULDER", "PADDUP") .. " / " .. Keys("PADDDOWN"), "Up opens your quests, down the chat.",
            "In the chat: A to send, X for the channel, LB and RB for the tabs, B to leave."
    end },
    [8] = { "Show the interface", function()
        return Keys("PADLSHOULDER", "PADRSHOULDER"), "Explorer Mode hides the interface. Hold both to see it.",
            "Your bar also shows with a target, and in combat."
    end },
    [10] = { "Options", function()
        return Keys("PADFORWARD", "PADDRIGHT"), "Opens and closes this window.", "/gui welcome opens the welcome again."
    end },
}
local SHOWS = { radial = "rest:radial", frames = "at:you", bars = "at:Action bars", bags = "rest:bags", quests = "at:Quests", map = "at:Minimap",
    explorer = "hides", edit = "icon:repair", all = "icon:misc" }
local BY_KEYS, WITH_PAD = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }, { 1, 2, 3, 4, 5, 6, 7, 8, 10 }

local function BuildControls(self, page, col)
    local pad = Native()
    local function Now(i)
        local c = pad and PAD_CONTROLS[i]
        return (c and c[2] or CONTROLS[i][3])({ layout = C.Layout(), bar = C.BarMode() })
    end
    for _, i in ipairs(pad and WITH_PAD or BY_KEYS) do
        local row = Row(self, page, pad and PAD_CONTROLS[i] and PAD_CONTROLS[i][1] or CONTROLS[i][2], nil, nil, 44)
        row.pic = SHOWS[CONTROLS[i][1]]
        local key = Text(row, 14, "title")
        key:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        key:SetJustifyH("RIGHT")
        row.Refresh = function() key:SetText((Now(i))) end
        row.Tell = function()
            local _, what, more = Now(i)
            return what .. " " .. more
        end
        row.says = key
        col.Add(row)
    end
end

local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true, UNKNOWN = true, PRINTSCREEN = true }

local function StopAsking(self, hint)
    self.clash, self.hint = nil, hint
    self.catch:Hide()
    self.keyRow.Refresh()
    self:Explain()
end

local function TakeKey(self, key)
    if MODIFIERS[key] then return end
    if key == "ESCAPE" then return StopAsking(self) end
    if InCombatLockdown() then return StopAsking(self, "Keys can't be changed in combat.") end
    if C.BarMode() == "dynamic" and MouseHold() and (key == "BUTTON4" or key == "BUTTON5") then
        self.clash, self.hint = nil, "The Dynamic bar uses that button. Press another one, or Esc to cancel."
        return self:Explain()
    end
    key = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
    local used = GetBindingAction(key)
    if used and used ~= "" and used ~= RADIAL_KEY and self.clash ~= key then
        self.clash = key
        self.hint = ("%s is used by: %s. Press it again to replace it, or Esc to cancel."):format(
            GetBindingText and GetBindingText(key) or key, _G["BINDING_NAME_" .. used] or used)
        return self:Explain()
    end
    local old = { GetBindingKey(RADIAL_KEY) }
    if not SetBinding(key, RADIAL_KEY) then return StopAsking(self, "The game doesn't allow that key. Try another one.") end
    for _, k in ipairs(old) do if k ~= key then SetBinding(k) end end
    SaveBindings(GetCurrentBindingSet())
    StopAsking(self)
end

local function BuildKey(self, page, col)
    if Native() then return end
    local catch = CreateFrame("Frame", nil, self.frame)
    catch:Hide()
    catch:SetAllPoints(UIParent)
    catch:SetFrameStrata("FULLSCREEN_DIALOG")
    catch:EnableMouse(true)
    catch:EnableKeyboard(true)
    if catch.EnableGamePadButton then catch:EnableGamePadButton(true) end
    catch:SetScript("OnKeyDown", function(_, key) TakeKey(self, key) end)
    catch:SetScript("OnGamePadButtonDown", function(_, key) TakeKey(self, key) end)
    catch:SetScript("OnMouseDown", function(_, button)
        local n = button == "MiddleButton" and "3" or button:match("^Button(%d+)$")
        if n then TakeKey(self, "BUTTON" .. n) else StopAsking(self) end
    end)
    catch:RegisterEvent("PLAYER_REGEN_DISABLED")
    catch:SetScript("OnEvent", function(f)
        if f:IsShown() then StopAsking(self, "Keys can't be changed in combat.") end
    end)
    local row
    row = col.Add(ButtonRow(self, page, "Its key", "The key you hold to open it. A mouse button works too.", "", function()
        Click()
        self:Point(row)
        if InCombatLockdown() then return StopAsking(self, "Keys can't be changed in combat.") end
        self.clash, self.hint = nil, "Press a key or a mouse button. Esc cancels."
        catch:Show()
        row.Refresh()
        self:Explain()
    end))
    row.words = row.words .. " radial menu bind keybinding"
    row.Refresh = function() row.button.label:SetText(catch:IsShown() and "Press a key..." or Bound(RADIAL_KEY) or "Set a key") end
    row.Tell = function() return self.hint end
    self.catch, self.keyRow = catch, row
end

local function BuildRadial(self, page, col)
    local m = Group("Radial")
    if not m then return end
    BuildKey(self, page, col)
    local p = Live(m.db)
    col.Add(Radio(self, page, "Shape", { "arc", "crown" }, { arc = "Arc over your bars", crown = "Crown, in the center" },
        function() return p.style end, function(v) p.style = v end))
    Needs(col.Add(Toggle(self, page, "Hide the frames while open", function() return p.hideUnits end,
        function(v) p.hideUnits = v end, nil, "Yours and the target's; only with Arc")), function() return p.style == "arc" end)
    Note(page, col, "Right-click an entry of the menu to add it to Favorites or remove it.")
end

local function BuildLoot(self, page, col)
    local m = Group("Loot")
    if not m then return end
    local p, plumber = Live(m.db), m.HasPlumber()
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
    local p, plumber = Live(m.db), m.HasPlumber()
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
    local p, plumber = Live(m.db), m.HasPlumber()
    local list = plumber and { "gonkast", "plumber", "game" } or { "gonkast", "game" }
    col.Add(Radio(self, page, "NPC speech", list, { gonkast = "GonkastUI text", plumber = "Plumber", game = "The game's own" },
        function() return m:Window() end, function(v) m:SetWindow(v) end, plumber, "Who shows the words when a character talks to you"))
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
    local p = Live(m.db)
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
    GlassSlider(self, page, col, "editBoxFontSize", "Typing size", 9, 24, 1)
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
    col.Add(Needs(Slider(self, page, "They fade after", 2, 60, 1, hold, setHold, function(v) return ("%d s"):format(v) end), fading))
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
    local p = Live(m.db)
    col.Add(Slider(self, page, "Quests in the list", 2, 12, 1, function() return p.maxQuests end,
        function(v) p.maxQuests = v; m:Refresh() end, nil, nil, "Below your main quest, as many as fit"))
    col.Add(Toggle(self, page, "Quests of your zone first", function() return p.zone ~= false end,
        function(v) p.zone = v; m:Refresh() end, nil, "One of them becomes your main quest"))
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
    local p = Live(m.db)
    col.Add(Radio(self, page, "Character style", { "circle", "classic", "hall", "ring" }, { circle = "Circle", classic = "Classic", hall = "Honeycomb", ring = "Hexagon ring" },
        function() return p.style end, function(v) p.style = v end, true)).words = "character window style circle classic honeycomb hexagon ring"
end

local function BuildBags(self, page, col)
    local m = Group("Bags")
    if not m then return end
    col.Add(Choice(self, page, "Bag view", { "one", "grid", "side", "list" }, { one = "All together", grid = "By type", side = "Categories", list = "List" },
        function() return m.db.profile.view end, function(v) m:SetView(v) end,
        "The same four buttons at the top of your bags. By type folds with a click on a title and moves if you drag it.")).words = "bags inventory view all together favorites by type groups fold categories column list"
end

local function BuildHides(self, page, col)
    local m, cam = Group("Fader"), Group("Camera")
    if not m then return end
    local p, layout = Live(m.db), C.Layout()
    local function used() return m:IsExplorer() end
    Head(page, col, "These hide")
    local two = Halves(page, col)
    for _, it in ipairs({
        { "bars", "Action bars" }, { "player", layout == "plates" and "Your frame and pet" or "Your frame",
            layout == "split" and "It hides while you travel. With a target it comes back whole, portrait and all. Point at the buffs beside it to see them." },
        layout ~= "plates" and { "pet", "Pet frame" } or false, { "buffs", layout == "plates" and "Top-right buffs" or "Buffs and debuffs" },
        layout == "plates" and { "feet", "Buffs at your feet" } or false,
        { "tracker", "Quest tracker" }, { "chat", "Chat" }, { "minimap", "Minimap" }, { "micro", "Menu buttons" },
        _G.BirdyPerch and { "birdy", "Birdy" } or false,
    }) do
        if it then
            Needs(two.Add(Check(self, page, it[2], function() return p.parts[it[1]] ~= false end,
                function(v) p.parts[it[1]] = v; m:Reapply() end, it[3] or "It hides while you travel. Marked on the picture: everything that hides now.")), used)
        end
    end
    col.Add(Slider(self, page, "How much stays", 0, 0.8, 0.05,
        function() return p.hiddenAlpha end, function(v) p.hiddenAlpha = v; m:Reapply() end, Percent))
    col.Add(Toggle(self, page, cam and ns:IsAddOnEnabled("DialogueUI") and "Also flying or talking" or "Also while flying",
        function() return p.flying ~= false end, function(v) p.flying = v; m:Reapply() end, nil, "Even with a target"))
    if ns.Pad and ns.Pad.Native() then
        col.Add(Needs(Toggle(self, page, "Cleaner with the gamepad", function() return p.pad ~= false end,
            function(v) p.pad = v; m:Reapply() end, nil, "Each button brings back only its own part"), used))
    end
end

local function BuildReturns(self, page, col)
    local m = Group("Fader")
    if not m then return end
    local p = Live(m.db)
    Head(page, col, "It comes back with")
    local two = Halves(page, col)
    for _, it in ipairs({
        { "combat", "Combat", "Entering combat" }, { "target", "An enemy target", "A target you can attack" },
        { "friendly", "Any target", "Any target, friends too" }, { "mouseover", "The mouse over it", "The mouse over a hidden part" },
        { "dungeons", "Dungeons, raids", "Being in a dungeon or raid" }, { "pvp", "PvP", "Being in a battleground or arena" },
        { "casting", "Casting a spell", "Casting a spell" }, { "power", "Power not full", "Your mana, rage or energy not being full" },
    }) do
        two.Add(Check(self, page, it[2], function() return p[it[1]] ~= false end, function(v) p[it[1]] = v; m:Reapply() end,
            it[3] .. " brings the hidden parts back."))
    end
    col.Add(Needs(Toggle(self, page, "Hide after the last boss", function() return p.cleared ~= false end,
        function(v) p.cleared = v; m:Reapply() end, nil, "In dungeons and raids"), function() return p.dungeons ~= false end))
    col.Add(Slider(self, page, "Health below", 0, 1, 0.05,
        function() return p.lowHealth end, function(v) p.lowHealth = v end,
        function(v) return v <= 0 and "Never" or Percent(v) end))
    col.Add(Slider(self, page, "Wait before hiding", 0.5, 5, 0.5,
        function() return p.hold end, function(v) p.hold = v end, function(v) return ("%.1f s"):format(v) end))
    end

local function BuildCamera(self, page, col)
    local cam = Group("Camera")
    if not cam then return end
    local p = Live(cam.db)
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
        local one, two = ActionButton(row, a, false, 175), ActionButton(row, b, false, 175)
        one:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 13)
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
    drop:SetPoint("RIGHT", active, "RIGHT", 0, active.mid)
    drop:SetScript("OnClick", function() OpenList(self, drop, List(), Current(), Use) end)
    active.Refresh = function() drop.value:SetText(Current()) end
    Pair("Who shares these settings", "One set for everyone, or one for this character",
        "This character", function() Use(CharKey()) end, "Shared by all", function() Use("Default") end)
    local copy, del
    local other = Row(self, page, "Another profile", "To copy it or delete it", nil, 92)
    other.words = other.words .. " copy into active delete selected"
    col.Add(other)
    local pick = DropButton(other, CONTROL_W)
    pick:SetPoint("TOPRIGHT", other, "TOPRIGHT", 0, -9)
    copy, del = ActionButton(other, "Copy into active", false, 175), ActionButton(other, "Delete it", false, 175)
    copy:SetPoint("BOTTOMLEFT", other, "BOTTOMLEFT", 0, 13)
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
        if picked then ns.Pad.Popup("GONKASTUI_DELETE_PROFILE", picked, nil, { name = picked, refresh = other.Refresh }) end
    end)
    col.Add(ButtonRow(self, page, "Start over", "Every setting of the active profile", "Reset profile",
        function() ns.Pad.Popup("GONKASTUI_RESET_ALL") end))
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
    Note(page, col, "/gui report makes that text too. Nothing is sent on its own.")
    Note(page, col, "To turn off one part, use the switch at the top right of its page, or /gui off and its name. /gui status shows the names.")
    Note(page, col, "For the game's own interface, disable GonkastUI in the AddOns list.")
    local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    Note(page, col, "GonkastUI " .. (getMeta and getMeta(Addon, "Version") or ""))
end

local function BuildTest(self, page, col)
    local t = Group("TestMode")
    if not t then return end
    local list = {}
    for i, v in ipairs(t.SCENES) do list[i] = { v, v == "off" and "Nothing" or t.SCENE_NAMES[v], v == "off" and "Ends the test." or "Made-up units, to see your frames without a group. This window closes so you can look." } end
    Pick(self, page, col, list, function() return t.scene or "off" end, function(v) self:TryScene(v) end, nil, "test mode show made-up units")
    Note(page, col, "It ends on its own when combat starts. Also: /gui test")
end

local function BuildSituations(self, page, col)
    local t = Group("TestMode")
    if not t then return end
    for _, o in ipairs(t.OPTIONS) do
        col.Add(Check(self, page, o[2], function() return t.opt[o[1]] end,
            function(v) t.opt[o[1]] = v; t:Update() end, "What the made-up units are doing while the test is on."))
    end
end

local THEMES = {
    { key = "style", label = "Look", icon = "housing", sections = {
        { "layout", "Layout", function(self, ...) return self.BuildLayout(self, ...) end, acts = { "move" } },
        { "skin", "Skin", function(self, ...) return self.BuildSkin(self, ...) end },
        { "size", "Size & shadows", BuildSize, sub = "How big and how deep everything looks.", pic = "at:you" },
        { "text", "Text", BuildText, sub = "The letters of the whole interface. The picture changes with them.", pic = "words" } } },
    { key = "explorer", label = "Travel", icon = "eye", sections = {
        { "hides", "What hides", BuildHides, "Explorer", title = "Hide the interface while you travel", acts = { "try" },
            sub = "What is marked fades away when nothing is going on, and comes back when you need it.", pic = "hides" },
        { "returns", "What brings it back", BuildReturns, "Explorer", acts = { "try" },
            sub = "What makes the hidden parts appear again. The chat also comes back when a message arrives.", pic = "hides" },
        { "camera", "Camera", BuildCamera, sub = "How the camera looks at your character and at who you talk to.", pic = "icon:tracking" } } },
    { key = "unitframes", label = "Frames", icon = "character", sections = {
        { "you", "You & your target", BuildFrames, "UnitFrames", acts = { "move", "boss" }, sub = "Your frame, your target's and what you are both casting.", pic = "at:you" },
        { "buffs", "Buffs & debuffs", BuildAuras, "Auras", acts = { "move" }, sub = "What is on you, your target and your party, and how long it lasts.", pic = "at:Buffs" },
        { "group", "Group & raid", BuildGroup, acts = { "move", "raid" }, sub = "Your party, your raid and the arena.", pic = "raid" } } },
    { key = "nameplates", label = "Nameplates", icon = "spells", sections = {
        { "plates", "Bars", BuildPlates, "NamePlates", title = "Nameplates", sub = "The bars over everyone's heads.", pic = "plate" },
        { "icons", "Icons", BuildPlateIcons, "NamePlates", title = "Icons on nameplates", sub = "The buffs and debuffs over your enemies.", pic = "plate" },
        { "numbers", "Numbers", BuildNumbers, "NamePlates", title = "Numbers over the world", sub = "The damage and the experience that float over the world.", pic = "numbers" },
        { "allies", "Allies", BuildAllies, "NamePlates", sub = "What you see over other players and friendly characters.", pic = "ally" } } },
    { key = "actionbars", label = "Action bars", icon = "combat", sections = {
        { "bars", "Bars", BuildBars, "ActionBars", acts = { "move" }, sub = "Your spells. Each layout remembers the bar you choose for it.", pic = "at:Action bars" },
        { "dynamic", "Dynamic", BuildDynamic, "ActionBars", sub = "Only for the Dynamic bar.", pic = "bars:dynamic" },
        { "radial", "Radial menu", BuildRadial, "Radial", sub = "Hold a key and pick a mount, a mark or an emote.", pic = "rest:radial" } } },
    { key = "alerts", label = "Combat", icon = "boss", sections = {
        { "alerts", "Bosses & warnings", Modules({
            TimersRow,
            MeterRow,
            WarningsRow,
            { "MirrorTimers", "Breath and fatigue", "The bars that appear under water, or far out at sea" },
            { "PadAlert", "Controller notice", "When your controller connects or disconnects" } }),
            acts = { "move", "boss" }, sub = "What a fight tells you.", pic = "timers" } } },
    { key = "minimap", label = "World", icon = "questlog", sections = {
        { "map", "Minimap", Modules({
            ClockRow,
            { "MicroMenu", "Menu buttons", "Character, talents, map and the rest" },
            BagRowRow,
            { "Housing", "House layout", "On your own plot: just the map, with the house buttons around it" },
            { "StatusBars", "Experience", "Your level, reputation and honor" } }), "Minimap", loose = true, acts = { "move" }, sub = "The map and what is around it.", pic = "at:Minimap" },
        { "quests", "Quests", BuildQuests, "Tracker", acts = { "move" }, sub = "Your quests and what is left to do.", pic = "at:Quests" },
        { "chat", "Chat", BuildChatLook, "Chat", acts = { "move" }, sub = "The size and the look of the chat.", pic = "at:Chat" },
        { "messages", "Messages", BuildChatMessages, "Chat", sub = "What the chat shows and when it fades.", pic = "at:Chat" },
        { "dialogue", "Dialogue", BuildDialogue, "Dialogue", sub = "What characters say when you talk to them.", pic = "icon:letter" },
        { "voices", "Voices", BuildVoices, "Dialogue", HasVoices, sub = "Birdy and the quest narrator.", pic = "icon:letter" } } },
    { key = "windows", label = "Windows", icon = "bags", sections = {
        { "windows", "Windows", Modules({
            { "Bags", "Bags", "One window for everything you carry" },
            { "Bank", "Bank", "Next to your bags. Needs Bags", "Bags" },
            { "Merchant", "Merchants", "Everything for sale at a glance. Needs Bags", "Bags" },
            { "Mail", "Mail", "Your letters and what they bring. Needs Bags", "Bags" },
            { "WorldMap", "World map", "Bigger, with your quests beside it" },
            { "GameMenu", "Game menu", "The window that opens with Escape" },
            { "Tooltip", "Tooltips", "Same frame as the rest of the HUD" } }), sub = "The windows you open while you play. Turn one off and the game's own comes back.", pic = "rest:bags" },
        { "bags", "Bags", BuildBags, sub = "How your bags show what you carry.", pic = "rest:bags" },
        { "character", "Character", BuildCharacter, "Character", sub = "Your gear, what else fits, and your attributes. It needs Bags.", pic = "icon:equipment" },
        { "loot", "Loot", BuildLoot, "Loot", sub = "What you pick up.", pic = "icon:money" },
        { "notices", "Notices & rolls", BuildNotices, "Loot", sub = "What you won, and what your group rolls for.", pic = "icon:need" } } },
    { key = "test", label = "Test mode", foot = "need", sections = {
        { "test", "Made-up units", BuildTest, title = "Test mode", sub = "Made-up units, to see your frames without looking for a group. This window closes so you can look.", pic = "raid" },
        { "details", "What they do", BuildSituations, title = "What they do", sub = "What the made-up units are doing while the test is on.", pic = "raid" } } },
    { key = "profiles", label = "Profiles", foot = "journal", sections = {
        { "profiles", "Profiles", BuildProfiles, sub = "Your settings, saved with a name. Share one between characters or keep one for each.", pic = "icon:journal" },
        { "controls", "Controls", BuildControls, sub = "The keys and the clicks worth remembering.", pic = "icon:controller" },
        { "help", "Help", BuildHelp, sub = "When something is not right.", pic = "icon:unknown" } } },
}
local ALIAS = {
    skin = { "style", "skin" }, look = { "style", "size" }, layout = { "style", "layout" }, modules = { "profiles", "help" }, parts = { "profiles", "help" },
    tooltips = { "windows", "windows" }, bags = { "windows", "bags" }, character = { "windows", "character" }, loot = { "windows", "loot" },
    chat = { "minimap", "chat" }, dialogue = { "minimap", "dialogue" }, quests = { "minimap", "quests" }, group = { "unitframes", "group" },
    controls = { "profiles", "controls" }, help = { "profiles", "help" },
}
local LINKS = {
    { "Skin", "Walnut, iron, dwarf, Rexxar, hunter or winter", "style", "skin", "theme style" },
    { "HUD layout", "Classic, Split, Corners, Nameplates or like the game", "style", "layout", "position move" },
    { "Test mode", "Made-up party, boss, raid or arena", "test", "test", "try demo" },
    { "Profiles", "Save, copy and share your settings", "profiles", "profiles", "character shared" },
}

local function Theme(key)
    for _, t in ipairs(THEMES) do if t.key == key then return t end end
end

StaticPopupDialogs["GONKASTUI_RESET_ALL"] = {
    text = "Reset every GonkastUI setting? Press Apply & Reload afterwards to finish.",
    button1 = YES or "Yes", button2 = NO or "No", padCareful = true,
    OnAccept = function() ns.db:ResetProfile() MarkReload(M, "profile") end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs["GONKASTUI_DELETE_PROFILE"] = {
    text = "Delete profile \"%s\"?",
    button1 = YES or "Yes", button2 = NO or "No", padCareful = true,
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

local OWN_NAME = { UnitFrames = "Unit frames", NamePlates = "Nameplates", ActionBars = "Action bars", Radial = "Radial menu", Loot = "Loot", Minimap = "Minimap",
    Dialogue = "Dialogue", Auras = "Buffs and debuffs", Tracker = "Quest tracker", Chat = "Chat", Character = "Character window" }

local function Grower(b, icon, size)
    local at, want = size, size
    local function Grow(_, el)
        at = at + (want - at) * math.min(1, el * 16)
        if math.abs(want - at) < 0.2 then at = want; b:SetScript("OnUpdate", nil) end
        icon:SetSize(at, at)
    end
    icon:SetSize(at, at)
    return function(v) want = v; b:SetScript("OnUpdate", Grow) end
end

local function IconButton(parent, name, size, x, y)
    local b = CreateFrame("Button", nil, parent)
    local halo = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    halo:SetTexture(ns.API.GetMedia("FX\\soft_light"))
    halo:SetVertexColor(1, 0.76, 0.32)
    halo:SetBlendMode("ADD")
    halo:SetSize(size * 2.1, size * 2.1)
    halo:Hide()
    local icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
    icon:SetPoint("CENTER", b, x and "LEFT" or "TOP", x or 0, y)
    halo:SetPoint("CENTER", icon, "CENTER", 0, 0)
    C.SetIcon(icon, ns.Icons[name])
    C.IconShadow(b, icon, "BACKGROUND", 2)
    local lit = b:CreateTexture(nil, "HIGHLIGHT")
    lit:SetAllPoints(icon)
    C.SetIcon(lit, ns.Icons[name])
    lit:SetBlendMode("ADD")
    lit:SetAlpha(0.35)
    b.icon, b.halo, b.text = icon, halo, Text(b, 14)
    return b, Grower(b, icon, size)
end

local NAV_LEFT, NAV_RIGHT, NAV_ICON = 34, 726, 42
local function PlaceThemes(self, f)
    local wide, sum = {}, 0
    for i, b in ipairs(self.nav) do
        wide[i] = math.max(NAV_ICON, math.ceil(b.text:GetStringWidth()))
        sum = sum + wide[i]
    end
    local gap = (NAV_RIGHT - NAV_LEFT - sum) / (#wide - 1)
    local x = NAV_LEFT - gap / 2
    for i, b in ipairs(self.nav) do
        b:SetSize(wide[i] + gap, 84)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -11)
        x = x + wide[i] + gap
    end
end

local function BuildThemes(self, f)
    self.nav, self.foot = {}, {}
    local at = 0
    for _, t in ipairs(THEMES) do
        if t.icon then
            local b, grow = IconButton(f, t.icon, 42, nil, -30)
            b.text:SetPoint("TOP", b, "TOP", 0, -61)
            b.text:SetText(t.label)
            b.key = t.key
            b.on = function(v)
                b.active = v
                b.halo:SetShown(v)
                b.icon:SetAlpha(v and 1 or 0.85)
                C.Paint(b.text, v and "title" or "sub")
                grow(v and 52 or 42)
            end
            b:SetScript("OnEnter", function() grow(b.active and 52 or 47) end)
            b:SetScript("OnLeave", function() grow(b.active and 52 or 42) end)
            b:SetScript("OnClick", function() Click(); self:ShowSection(t.key) end)
            at = at + 1
            self.nav[at] = b
        end
    end
    PlaceThemes(self, f)
    C.OnRestyle(function() PlaceThemes(self, f) end)
    local x = 24
    for i, it in ipairs({ { "edit", "Edit Mode", "repair", function() ns:SlashCommand("edit") end },
        { "test", "Test mode", "need", function() self:ShowSection("test") end },
        { "profiles", "Profiles", "journal", function() self:ShowSection("profiles") end } }) do
        local b, grow = IconButton(f, it[3], 32, 20, 0)
        b.text:SetPoint("LEFT", b, "LEFT", 44, 0)
        b.text:SetText(it[2])
        b:SetSize(math.ceil(b.text:GetStringWidth()) + 50, 40)
        b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, 17)
        x = x + b:GetWidth() + 16
        b.key = it[1]
        b.on = function(v)
            b.active = v
            b.halo:SetShown(v)
            C.Paint(b.text, v and "title" or "text")
        end
        b:SetScript("OnEnter", function() grow(36) end)
        b:SetScript("OnLeave", function() grow(32) end)
        b:SetScript("OnClick", function() Click(); it[4]() end)
        self.foot[i] = b
    end
end

local function BuildTabs(self, f, t)
    local list, x = {}, 28
    for _, sec in ipairs(t.shown) do
        local b = CreateFrame("Button", nil, f)
        b.text = Text(b, 15)
        b.text:SetPoint("CENTER", b, "CENTER", 0, 1)
        b.text:SetText(sec.label)
        b:SetSize(math.ceil(b.text:GetStringWidth()) + 12, 32)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -108)
        x = x + b:GetWidth() + 16
        local line = b:CreateTexture(nil, "ARTWORK")
        line:SetHeight(2)
        line:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
        line:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
        line:SetColorTexture(1, 0.78, 0.35, 1)
        local wash = b:CreateTexture(nil, "HIGHLIGHT")
        wash:SetAllPoints(b)
        wash:SetColorTexture(1, 0.9, 0.7, 0.07)
        b.tab = sec.tab
        b.on = function(v) line:SetShown(v); C.Paint(b.text, v and "title" or "sub") end
        b:SetScript("OnClick", function() Click(); self:ShowSection(t.key, sec.tab) end)
        list[#list + 1] = b
    end
    self.tabs[t.key] = list
end

local function PartRow(self, f, name)
    if self.moduleRows[name] then return end
    local row
    if name == "Explorer" then
        local m = Group("Fader")
        row = m and Toggle(self, f, "Explorer Mode", function() return m:IsExplorer() end,
            function(v) if m:SetExplorer(v) then MarkReload(self, "Fader") end end, nil, "Hides what you choose when you don't need it")
    else
        row = Module(self, f, name, OWN_NAME[name], "Off: the game's own comes back.")
    end
    if not row then return end
    local w = math.ceil(row.text:GetStringWidth()) + 64
    row:SetPoint("TOPLEFT", f, "TOPLEFT", W - 28 - w, -98)
    row:SetWidth(w)
    row.button:SetHitRectInsets(0, 0, -4, -4)
    row.home = { f, W - 28 - w, 98, w }
    row.plain = true
    row.line:Hide()
    row:Hide()
    self.moduleRows[name] = row
end

local function Scrolling(parent, x, y, w, h)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", x - 18, -(y - 6))
    panel:SetSize(w + 30, h + 12)
    if ns.Pad then ns.Pad.Pass(panel) end
    local list = { panel = panel }
    ns.WindowKit.Scroller(list, panel, 58)
    list.child:SetWidth(w + 9)
    return list
end

local function BuildSection(self, f, t, d)
    local name = d[4]
    local sec = { theme = t, tab = d[1], label = d[2], title = d.title or d[2], sub = d.sub or "", pic = d.pic, acts = d.acts or {}, part = name }
    local box = CreateFrame("Frame", nil, f)
    box:SetPoint("TOPLEFT", f, "TOPLEFT", LIST_X, -LIST_Y)
    box:SetSize(CW, ROOM)
    local page = CreateFrame("Frame", nil, box)
    page:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
    page:SetWidth(CW)
    page.sec, sec.page, sec.box = sec, page, box
    local from = #self.controls
    if name then PartRow(self, f, name) end
    if self.moduleRows[name] and not self.moduleRows[name].sec then self.moduleRows[name].sec = sec end
    local first, col = #self.controls, Column(page, 0, 0, CW)
    local ok, err = pcall(d[3], self, page, col)
    if not ok then ns:Print("Options: " .. d[2] .. " failed: " .. tostring(err)) end
    page:SetHeight(math.max(1, col.y))
    page.bottom = col.y
    if col.y > ROOM then
        local list = Scrolling(box, 0, 0, CW, ROOM)
        page:SetParent(list.child)
        page:ClearAllPoints()
        page:SetPoint("TOPLEFT", list.child, "TOPLEFT", 12, 0)
        for i = first + 1, #self.controls do
            local h = self.controls[i].home
            if h and h[1] == page and h[4] == CW then
                h[4] = CW - 14
                self.controls[i]:SetWidth(h[4])
            end
        end
        list.Fit(ROOM, col.y)
        sec.list = list
    end
    if name and not d.loose then
        tinsert(self.controls, { Refresh = function()
            local m = name ~= "Explorer" and Group(name)
            page:SetAlpha((not m or m.db.profile.enabled ~= false) and 1 or 0.45)
        end })
    end
    box:Hide()
    sec.key = t.key .. "/" .. d[1]
    self.pages[sec.key], self.sections[sec.key] = page, sec
    t.shown[#t.shown + 1] = sec
    for i = from + 1, #self.controls do
        local row = self.controls[i]
        if row.words then self.entries[#self.entries + 1] = { row = row, path = t.label .. (d[2] ~= t.label and " > " .. d[2] or "") } end
    end
end

local function BuildSections(self, f)
    self.pages, self.sections, self.entries, self.moduleRows, self.tabs = {}, {}, {}, {}, {}
    for _, t in ipairs(THEMES) do
        t.shown = {}
        for _, d in ipairs(t.sections) do
            if not d[5] or d[5]() then BuildSection(self, f, t, d) end
        end
        BuildTabs(self, f, t)
    end
    local hidden = CreateFrame("Frame", nil, f)
    hidden:Hide()
    for _, l in ipairs(LINKS) do
        local row = ButtonRow(self, hidden, l[1], l[2], "Open", function() self:ShowSection(l[3], l[4]) end)
        row.words = row.words .. " " .. l[5]
        row.home = { hidden, 0, 0, CW }
        row.sec = self.sections[l[3] .. "/" .. l[4]]
        row.pic = row.sec.pic or l[4] == "skin" and "skin:" .. C.Skin() or "layout:" .. C.Layout()
        tinsert(self.entries, 1, { row = row, path = Theme(l[3]).label })
    end
end

local ACTS = {
    move = { "Move things around", function() ns:SlashCommand("edit") end },
    raid = { "See a test raid", function(self) self:TryScene("raid") end },
    boss = { "See a test boss", function(self) self:TryScene("boss") end },
    try = { "Try it now", function(self) self.frame:Hide() end, function()
        local m = Group("Fader")
        return m and m:IsExplorer() and m:IsEnabled()
    end },
}
M.TryScene = function(self, scene)
    local t = Group("TestMode")
    if not t then return end
    t:SetScene(scene)
    if t.scene and self.frame then self.frame:Hide() end
end

local function BuildView(self, f)
    local v = CreateFrame("Frame", nil, f)
    v:SetPoint("TOPLEFT", f, "TOPLEFT", STAGE.x, -STAGE.y)
    v:SetSize(STAGE.w, 446)
    self.view = v
    self:BuildPicture(v, STAGE.w, STAGE.h)
    v.title = Text(v, 19, "title")
    v.title:SetPoint("TOPLEFT", v, "TOPLEFT", 4, -(STAGE.h + 14))
    v.title:SetWidth(STAGE.w - 8)
    v.title:SetJustifyH("LEFT")
    v.text = Text(v, 14)
    v.text:SetPoint("TOPLEFT", v.title, "BOTTOMLEFT", 0, -7)
    v.text:SetWidth(STAGE.w - 8)
    v.text:SetJustifyH("LEFT")
    v.text:SetSpacing(3)
    v.acts = {}
    for i = 1, 2 do
        local b = ActionButton(v, "", false, 184)
        b:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", 4 + (i - 1) * 196, 2)
        v.acts[i] = b
    end
end

M.Point = function(self, row)
    if self.pointed == row then return end
    if self.pointed and self.pointed.glow then self.pointed.glow:Hide() end
    self.pointed = row
    if row and row.glow and not (row.plain and not self.searching) then row.glow:Show() end
    self:Explain()
end

M.Explain = function(self)
    local v = self.view
    if not (v and v:IsShown()) then return end
    local row, sec = self.pointed, self.sections[self.section]
    if row and row.sec then sec = row.sec end
    local info = row and row.info
    v.title:SetText(row and row.label or sec.title)
    local text = row and row.Tell and row.Tell() or info and info[2] or row and row.desc or sec.sub
    if row and row.reload then text = text .. (text:find("%.$") and "" or ".") .. " Changes after a reload." end
    v.text:SetText(text)
    self.kind = row and row.pic or info and info[1] or sec.pic
    self:Picture()
    local n = 0
    for _, name in ipairs(self.searching and {} or sec.acts) do
        local act = ACTS[name]
        if not act[3] or act[3]() then
            n = n + 1
            local b = v.acts[n]
            b.label:SetText(act[1])
            b:SetScript("OnClick", function() Click(); act[2](self) end)
        end
    end
    for i, b in ipairs(v.acts) do b:SetShown(i <= n) end
end

M.MarkNav = function(self)
    for _, list in ipairs({ self.nav, self.foot }) do
        for _, b in ipairs(list) do b.on(b.key == self.theme and not self.searching) end
    end
    for key, list in pairs(self.tabs) do
        for _, b in ipairs(list) do
            b:SetShown(key == self.theme and not self.searching)
            b.on(b.tab == self.tab)
        end
    end
    local part = self.sections[self.section].part
    for name, row in pairs(self.moduleRows) do row:SetShown(not self.searching and name == part) end
end

local function SendHome(self)
    for _, e in ipairs(self.found or {}) do
        local r, h = e.row, e.row.home
        r:SetParent(h[1])
        r.glow:Hide()
        Place(h[1], r, h[2], h[3], h[4])
    end
    self.found = nil
end

local RESULTS = 30
M.Search = function(self, query)
    SendHome(self)
    query = strtrim(query or ""):lower()
    local on = query ~= ""
    self.searching = on
    self.results.panel:SetShown(on)
    self.count:SetShown(on)
    if not on then self:ShowSection(self.theme, self.tab) return end
    CloseList(self)
    for _, sec in pairs(self.sections) do sec.box:Hide() end
    self:MarkNav()
    local hits = {}
    for rank = 1, 3 do
        for _, e in ipairs(self.entries) do
            local at = e.row.label:lower():find(query, 1, true) and 1 or e.row.words:find(query, 1, true) and 2
                or e.path:lower():find(query, 1, true) and 3
            if at == rank then hits[#hits + 1] = e end
        end
    end
    local y, child = 0, self.results.child
    self.found = {}
    for i = 1, math.max(#self.paths, math.min(#hits, RESULTS)) do
        local path, e = self.paths[i], i <= RESULTS and hits[i]
        if not path then
            path = Text(child, 12, "muted")
            self.paths[i] = path
        end
        path:SetShown(e and true or false)
        if e then
            path:SetPoint("TOPLEFT", child, "TOPLEFT", 12, -(y + 4))
            path:SetText(e.path)
            e.row:SetParent(child)
            e.row:Show()
            e.row:ClearAllPoints()
            e.row:SetPoint("TOPLEFT", child, "TOPLEFT", 12, -(y + 16))
            e.row:SetWidth(CW - 14)
            self.found[i] = e
            y = y + e.row:GetHeight() + 20
        end
    end
    self.results.Top()
    self.results.Fit(ROOM, y)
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
    s:SetSize(176, 34)
    s:SetPoint("TOPLEFT", f, "TOPLEFT", 756, -24)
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
    self.results, self.paths = Scrolling(f, LIST_X, LIST_Y, CW, ROOM), {}
    self.results.panel:Hide()
    self.count = Text(f, 15, "title")
    self.count:SetPoint("TOPLEFT", f, "TOPLEFT", 32, -116)
    self.count:Hide()
    edit:SetScript("OnTextChanged", function() Hint(); self:Search(edit:GetText()) end)
    edit:SetScript("OnEditFocusGained", Hint)
    edit:SetScript("OnEditFocusLost", Hint)
    edit:SetScript("OnEnterPressed", function() edit:ClearFocus() end)
    edit:SetScript("OnEscapePressed", function() edit:SetText(""); edit:ClearFocus() end)
end

local function Rule(f, y)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    t:SetHeight(1)
    t:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -y)
    t:SetPoint("TOPRIGHT", f, "TOPRIGHT", -24, -y)
    C.PaintLine(t, 0.7)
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
    local shade = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    shade:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
    shade:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
    shade:SetColorTexture(0.04, 0.03, 0.02, 0.4)
    Rule(f, h - 62)
    ns.EscClose(f)
    if ns.Pad then ns.Pad.Window(f) end
    return f
end

M.Build = function(self)
    if self.frame then return end
    self.controls = {}
    local f = Window("GonkastUIOptionsFrame", W, H)
    self.frame = f

    local pt = self.db.profile.point
    if type(pt) == "table" and pt[1] then
        f:SetPoint(pt[1], UIParent, pt[2] or pt[1], pt[3] or 0, pt[4] or 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
    end
    C.Draggable(f, f, function()
        local a, _, b, x, y = f:GetPoint(1)
        self.db.profile.point = { a, b, x, y }
    end)

    Rule(f, 100)
    local close = SkinButton(CreateFrame("Button", nil, f), "close_button_x")
    close:SetSize(30, 30)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -26, -26)
    close:SetFrameLevel(f:GetFrameLevel() + 55)
    close:SetScript("OnClick", function() f:Hide() end)

    BuildThemes(self, f)
    BuildView(self, f)
    BuildSections(self, f)
    BuildSearch(self, f)

    local apply = ReloadButton(f, "Apply & Reload", 164)
    apply.Arm(true)
    apply:SetScript("OnClick", function()
        ns:Print(InCombatLockdown() and "Leave combat, then press it again." or "Type /reload to apply your changes.")
    end)
    apply:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -26, 22)
    self.applyBtn = apply
    self.reloadNote = Text(f, 14)
    MarkReload(self, "none", false)

    f:SetScript("OnShow", function() self:Refresh() end)
    f:HookScript("OnHide", function()
        CloseList(self)
        self:ClearSearch()
        if self.catch then self.catch:Hide() end
    end)
    self:ShowSection("style")
end

M.ShowSection = function(self, key, tab, part)
    if ALIAS[key] and not tab then key, tab = ALIAS[key][1], ALIAS[key][2] end
    local t = Theme(key)
    if not t then return end
    if self.searching then self:ClearSearch() end
    local sec = self.sections[key .. "/" .. (tab or "")] or t.shown[1]
    CloseList(self)
    self.theme, self.tab, self.section, self.hint = key, sec.tab, sec.key, nil
    for _, other in pairs(self.sections) do other.box:SetShown(other == sec) end
    self:MarkNav()
    if self.pointed and self.pointed.glow then self.pointed.glow:Hide() end
    self.pointed = nil
    local first = part and self.moduleRows[part] or sec.page.Start and sec.page.Start()
    if first then self:Point(first) end
    self:Refresh()
    self:Explain()
end

M.Refresh = function(self)
    for _, row in ipairs(self.controls or {}) do
        if row.Refresh then pcall(row.Refresh) end
    end
    if self.view then self:Explain() end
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
    STAGE = STAGE, CW = CW, Lit = Lit, Rule = Rule, Secured = Secured, IconButton = IconButton, Place = Place, ROUND = ROUND, GLOW = GLOW, SkinHole = SkinHole, WorldArt = WorldArt, Watch = Watch,
    Live = Live, DrawMap = DrawMap, DrawBar = DrawBar, DrawSlots = DrawSlots, Click = Click, ReloadButton = ReloadButton, Check = LooseCheck,
}
