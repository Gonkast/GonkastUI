local _, ns = ...

local M = ns:GetModule("Radial", true)
local C, Pad = ns.Canvas, ns.Pad
if not (M and Pad) then return end

local K = M.Kit
local PER, PAGES = 8, 3
local EVERY, SUB, ROW = 0.1, 20, 26
local BADGE = "UI-HUD-MicroMenu-Communities-Icon-Notification"
local OURS = {
    character = "micro-character", professions = "micro-professions", spellbook = "micro-spellbook", talents = "micro-talents",
    legacy = "micro-legacy", map = "micro-questlog", guild = "micro-guild", lfd = "micro-groupfinder",
    collections = "micro-collections", menu = "micro-menu",
}
local DRAWN = {
    bags = "bags", chat = "chat", buffs = "buffs", social = "social", tracking = "tracking", time = "time",
    calendar = "calendar", pvp = "pvp", store = "shop",
}
local SPARE = { character = "character", professions = "professions", spellbook = "journal", talents = "spells", legacy = "legacy",
    map = "questlog", guild = "guild", lfd = "groupfinder", collections = "collections", menu = "menu" }

local function Glyph(key)
    if DRAWN[key] then return "micro/" .. DRAWN[key] end
    local e = OURS[key] and C.Get(OURS[key])
    if e and e.tex then return (e.tex:gsub("^icon/", "micro/")) end
    return SPARE[key] and "micro/" .. SPARE[key]
end

local function Theirs() return _G.GamepadRadial end

local function Spot(i)
    local a = math.rad((i - 1) * 360 / PER)
    return K.X + math.cos(a) * K.R, K.Y - math.sin(a) * K.R
end

local function Item(seg, key)
    local text = seg.IconLabel:GetText() or ""
    local item = { text = text, off = seg.SegmentDisabled:IsShown() and true or false }
    item.glyph = type(key) == "string" and Glyph(key) or nil
    if not item.glyph then item.word = true end
    return item
end

local function Fill(v)
    local r = Theirs()
    v.page, v.hot, v.t = r.currentPage, nil, 0
    local buttons = r.currentPage and r.currentPage.buttons or {}
    for i, o in ipairs(v.opts) do
        local seg = r.SegmentList[i]
        o.item = nil
        if seg:IsShown() then
            o.big = true
            K.Fill(o, Item(seg, buttons[i]))
            o:SetAlpha(0)
        else
            o:Hide()
        end
    end
    local at = r.currentMainMenuPageIndex
    for i, dot in ipairs(v.dots) do
        local on = i == at
        local size, c = on and K.DOT_ON or K.DOT, C.Color(on and "title" or "text")
        dot:SetSize(size, size)
        dot.edge:SetSize(size + 3, size + 3)
        dot:SetVertexColor(c[1], c[2], c[3], on and 1 or 0.75)
        dot:SetShown(at ~= nil)
        dot.edge:SetShown(at ~= nil)
    end
    v.prev:SetShown(at ~= nil)
    v.next:SetShown(at ~= nil)
end

local function Words(v)
    local r = Theirs()
    local o = v.hot and v.opts[v.hot]
    local item = o and o.item
    if item then
        v.name:SetText(item.text)
        C.Paint(v.name, item.off and "sub" or "title")
        v.sub:SetText(item.off and "Not available" or "Release to choose")
    else
        v.name:SetText(r.HeaderText:GetText() or "")
        C.Paint(v.name, "text")
        v.sub:SetText("Tilt the right stick")
    end
    local tall = v.name:GetStringHeight()
    if not ns.API.IsSafeNumber(tall) then tall = K.NAME end
    K.Put(v.sub, v, K.X, K.Y + tall / 2 + SUB / 2 + 2)
end

local function Help(v)
    local r = Theirs()
    local first, second = {}, {}
    local function Add(out, key, text) out[#out + 1] = (Pad.Icon(key, nil, 22) or key) .. " " .. text end
    if Pad.swap then
        Add(first, "PADDLEFT", "Favorites")
        Add(first, "PADDRIGHT", "GonkastUI")
    end
    local menu = r.ContextActionSelector
    for _, way in ipairs({ { "IndicatorTop", "PADDUP" }, { "IndicatorBottom", "PADDDOWN" } }) do
        local f = menu and menu[way[1]]
        local text = f and f:IsShown() and f.Label:GetText()
        if text then Add(second, way[2], text) end
    end
    Add(second, "PAD2", r.currentMainMenuPageIndex and "Close" or "Back")
    v.help:SetText(table.concat(first, "     "))
    v.more:SetText(table.concat(second, "     "))
    K.Put(v.more, v, K.X, K.Y + K.HELP + (first[1] and ROW or 0))
end

local function Marks(v)
    local r = Theirs()
    for i, o in ipairs(v.opts) do
        local seg = r.SegmentList[i]
        if o.item then
            local off = seg.SegmentDisabled:IsShown() and true or false
            if off ~= o.item.off then
                o.item.off = off
                K.Paint(o, i == v.hot)
            end
            o.mark:SetShown(seg.NotificationOverlay:IsShown())
        end
    end
end

local function Sync(v, el)
    local r = Theirs()
    if r.currentPage ~= v.page then
        Fill(v)
        v.wait = EVERY
    end
    local hot = r.currentIndex
    hot = hot and hot > 0 and v.opts[hot].item and hot or nil
    if hot ~= v.hot then
        local old = v.hot and v.opts[v.hot]
        v.hot = hot
        if old and old.item then K.Paint(old, false) end
        if hot then K.Paint(v.opts[hot], true) end
        v.wait = EVERY
    end
    v.wait = v.wait + el
    if v.wait < EVERY then return end
    v.wait = 0
    Marks(v)
    Words(v)
    Help(v)
end

local function Tick(v, el)
    v.t = v.t + el
    if not v.closing then Sync(v, el) end
    v.fade = v.closing and math.max(0, v.fade - el / K.FADE_OUT) or math.min(1, v.fade + el / K.FADE_IN)
    v:SetAlpha(v.closing and K.Smooth(v.fade) or K.Ease(v.fade))
    local gone = v.closing and v.chosen and 1 - v.fade or 0
    for i, o in ipairs(v.opts) do
        if o.item then
            K.Lively(o, el)
            local e = K.Ease(math.max(0, math.min(1, (v.t - (i - 1) * K.STAGGER) / K.GROW)))
            local x, y = Spot(i)
            local a, s = o.now * e, 1
            if gone > 0 then
                if i == v.chosen then s = 1 + K.SWELL * K.Smooth(gone)
                else a = a * (1 - K.Smooth(math.min(1, gone * K.LEAVE))) end
            end
            o:SetAlpha(a)
            o:SetScale(s)
            local k = 0.6 + 0.4 * e
            K.Put(o, v, (K.X + (x - K.X) * k) / s, (K.Y + (y - K.Y) * k) / s)
        end
    end
    if v.closing and v.fade <= 0 then v:Hide() end
end

local function Build()
    local v = CreateFrame("Frame", "GonkastUIPadCircle", C.Root())
    v:Hide()
    v:SetFrameStrata("DIALOG")
    v:SetSize(1920, 1080)
    v:SetPoint("CENTER", C.Root(), "CENTER", 0, 0)
    v:EnableMouse(false)
    local shade = v:CreateTexture(nil, "BACKGROUND", nil, -8)
    shade:SetTexture(K.LIGHT)
    shade:SetVertexColor(0, 0, 0, K.SHADE)
    shade:SetSize(K.DARK, K.DARK)
    K.Put(shade, v, K.X, K.Y)
    v.opts, v.dots = {}, {}
    for i = 1, PER do
        local o = K.NewOption(v)
        o.mark = o:CreateTexture(nil, "OVERLAY", nil, 3)
        o.mark:SetAtlas(BADGE)
        o.mark:SetSize(20, 20)
        o.mark:SetPoint("CENTER", o, "TOPRIGHT", -9, -9)
        o.mark:Hide()
        v.opts[i] = o
    end
    v.name = K.NewText(v, K.NAME, "title")
    v.name:SetWidth(K.WIDE)
    v.name:SetJustifyH("CENTER")
    K.Put(v.name, v, K.X, K.Y - 6)
    v.sub = K.NewText(v, C.TEXT.body, "sub")
    v.help, v.more = K.NewText(v, C.TEXT.head, "text"), K.NewText(v, C.TEXT.head, "text")
    K.Put(v.help, v, K.X, K.Y + K.HELP)
    v.prev, v.next = K.NewText(v, C.TEXT.head, "text"), K.NewText(v, C.TEXT.head, "text")
    v.prev:SetText(Pad.Icon("PADLSHOULDER", nil, 24) or "LB")
    v.next:SetText(Pad.Icon("PADRSHOULDER", nil, 24) or "RB")
    for i = 1, PAGES do
        local x = K.X + (i - (PAGES + 1) / 2) * K.DOT_STEP
        local edge = v:CreateTexture(nil, "ARTWORK", nil, 0)
        edge:SetTexture(K.MASK)
        edge:SetVertexColor(0, 0, 0, 0.6)
        local dot = v:CreateTexture(nil, "ARTWORK", nil, 1)
        dot:SetTexture(K.MASK)
        dot.edge = edge
        K.Put(dot, v, x, K.Y + K.DOTS)
        K.Put(edge, v, x, K.Y + K.DOTS)
        v.dots[i] = dot
    end
    K.Put(v.prev, v, K.X - 48, K.Y + K.DOTS)
    K.Put(v.next, v, K.X + 48, K.Y + K.DOTS)
    v:SetScript("OnUpdate", Tick)
    return v
end

local function Show()
    local v = M.circle or Build()
    M.circle = v
    v.closing, v.chosen, v.fade, v.wait = false, nil, 0, EVERY
    Fill(v)
    v:SetAlpha(0)
    v:Show()
end

local function Opened()
    local r = Theirs()
    local on = M:IsEnabled() and Pad.Native() and pcall(Show) or false
    r:SetAlpha(on and 0 or 1)
    if not on and M.circle then M.circle:Hide() end
    Pad.Soon()
end

local function Closed()
    local v = M.circle
    local swap = Pad.swap and not InCombatLockdown() and (Theirs().currentIndex or 0) == 0
    local left, right = swap and Pad.Down("PADDLEFT"), swap and Pad.Down("PADDRIGHT")
    Pad.Drop()
    if v and v:IsShown() then
        v.closing = true
        v.chosen = not (left or right or Pad.Down("PAD2")) and v.hot or nil
    end
    if left then
        C_Timer.After(0, function() if not InCombatLockdown() and not Theirs():IsShown() then M:Open(true) end end)
    elseif right then
        C_Timer.After(0, function() if not InCombatLockdown() then GonkastUI_ToggleOptions() end end)
    end
end

M.HookCircle = function(self)
    local r = Theirs()
    if self.hooked or not (r and r.SegmentList and r.HookScript and Pad.Soon) then return end
    self.hooked = true
    r:HookScript("OnShow", Opened)
    r:HookScript("OnHide", Closed)
    if r:IsShown() then Opened() end
end
