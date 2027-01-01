local _, ns = ...

local M = ns:NewModule("Cooldowns")
M.label = "Cooldown wings (the game's Cooldown Manager at both sides of your character)"
M.standDowns = { "BetterCooldownManager", "Ayije_CDM" }
M.defaults = { profile = { wings = true, follow = true, show = "fight", main = true, side = true, buffs = true, bars = true } }

local C, API = ns.Canvas, ns.API
local MEDAL, BAR, FILL = "skin/06_circular_medallion", "skin/13_bar2_small_thin", "skin/13_bar2_small_thin_fill"
local MASK, RING, GLOW = API.GetMedia("Masks\\circle"), API.GetMedia("Masks\\ring"), API.GetMedia("FX\\round_glow")
local OVERLAY = "ui-hud-cooldownmanager-iconoverlay"

local MAIN = { name = "EssentialCooldownViewer", key = "main", style = "Essential", native = 50, size = 55, font = 20, count = 15 }
local SIDE = { name = "UtilityCooldownViewer", key = "side", style = "Utility", native = 30, size = 36, font = 12, count = 10 }
local BUFF = { name = "BuffIconCooldownViewer", key = "buffs", style = "BuffIcons", native = 40, size = 31, font = 16, count = 14, aura = true }
local BARS = { name = "BuffBarCooldownViewer", key = "bars", native = 220, size = 172, font = 16, count = 14, bars = true }
local VIEWERS = { MAIN, SIDE, BUFF, BARS }

local HOLE, HOOP = 0.70, 0.75
local GAP, ROOM, NEAREST, WIDEST, SPREAD = 4, 68, 118, 300, 78
local STILL = { x = 0, feet = 115, half = 90 }
local TALLEST, ROW_GAP, PER_ROW = 105, 16, 7
local BAR_STEP, BAR_GAP, CLEAR, AURA_ROWS = 38, 18, 8, 72
local SMOOTH, LOOK = 10, 0.1
local HOLD, FADE_IN, FADE_OUT = 1, 0.2, 0.3

local VEIL = 0.45
local READY, SPENT = { 0.96, 0.90, 0.77 }, { 0.05, 0.03, 0.02, 0.82 }
local GOLD, FADED, ENDING = { 1, 0.79, 0.30, 1 }, { 0.16, 0.09, 0.03 }, { 1, 0.42, 0.20, 1 }
local LIT, RED = { 1, 0.74, 0.28 }, { 0.80, 0.16, 0.10 }

local looks = setmetatable({}, { __mode = "k" })

local function Safe(fn, ...)
    local ok, v = pcall(fn, ...)
    if ok and API.IsSafeBool(v) then return v end
end

local function Number(v, other) return API.IsSafeNumber(v) and v or other end

local function Free(f)
    if f.CanBeAccessedInContext and Safe(f.CanBeAccessedInContext, f) == false then return false end
    return not (InCombatLockdown() and f:IsProtected())
end

local function Centered()
    local cmc = _G.CooldownManagerCentered
    return type(cmc) == "table" and type(cmc.ns) == "table" and cmc.ns or nil
end

local function Square(kind)
    local cmc = kind.style and Centered()
    local set = cmc and cmc.db and cmc.db.profile
    return set and set["cooldownManager_squareIcons_" .. kind.style] == true or false
end

local function Boxed(kind, item)
    if kind ~= BUFF then return false end
    local api = (Centered() or {}).API
    if not (api and api.Affected) then return false end
    local ok, state = pcall(api.Affected, item)
    return ok and type(state) == "table" and state.buffContainerSlot ~= nil
end

local function Strip(d, owner)
    for _, r in ipairs({ owner:GetRegions() }) do
        local ok, atlas = pcall(function() return r:GetAtlas() end)
        if ok and API.IsSafeString(atlas) and atlas:lower() == OVERLAY then
            r:SetAlpha(0)
            hooksecurefunc(r, "SetAlpha", function(_, a)
                if a ~= 0 and not d.bare then r:SetAlpha(0) end
            end)
        end
    end
end

local function Unmask(tex)
    if not tex.GetNumMaskTextures then return end
    for i = tex:GetNumMaskTextures(), 1, -1 do tex:RemoveMaskTexture(tex:GetMaskTexture(i)) end
end

local function Round(owner, icon, size)
    Unmask(icon)
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", owner, "CENTER", 0, 0)
    icon:SetSize(size, size)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local mask = owner:CreateMaskTexture()
    mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    return mask
end

local function Medal(owner, size)
    local t = owner:CreateTexture(nil, "BACKGROUND", nil, 0)
    t:SetPoint("CENTER", owner, "CENTER", 0, 0)
    t:SetSize(size, size)
    C.ApplyTexture(t, MEDAL)
    return t, C.Shadow(owner, t, MEDAL)
end

local function Veil(d)
    local gray = d.gray
    if d.aura or type(gray) == "nil" then gray = false end
    if API.IsSafeBool(gray) then
        d.veil:SetAlpha(gray and VEIL or 0)
        d.track:SetAlpha((d.aura or gray) and 1 or 0)
    else
        d.veil:SetAlphaFromBoolean(gray, VEIL, 0)
        d.track:SetAlphaFromBoolean(gray, 1, 0)
    end
end

local function Tone(d, aura)
    local c = not aura and SPENT or d.ending and ENDING or GOLD
    d.busy = true
    d.cd:SetSwipeColor(c[1], c[2], c[3], c[4])
    d.busy = nil
    if d.aura == aura then return end
    d.aura = aura
    local t = aura and FADED or READY
    d.track:SetVertexColor(t[1], t[2], t[3])
    if d.text then C.Paint(d.text, aura and "text" or "title") end
    Veil(d)
end

local function Seat(d)
    if d.bare or d.seating then return end
    d.seating = true
    local n, item, icon, cd = d.kind.native, d.item, d.item.Icon, d.cd
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", item, "CENTER", 0, 0)
    icon:SetSize(n * HOLE, n * HOLE)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    cd:ClearAllPoints()
    cd:SetPoint("CENTER", item, "CENTER", 0, 0)
    cd:SetSize(n * HOOP, n * HOOP)
    cd:SetSwipeTexture(RING)
    if d.aura ~= nil then Tone(d, d.aura) end
    d.seating = nil
end

local function Wear(d, bare)
    if d.bar or (d.bare or false) == bare then return end
    d.bare = bare
    for _, t in ipairs(d.art) do t:SetShown(not bare) end
    d.track:SetShown(not bare)
    if bare then
        d.item.Icon:RemoveMaskTexture(d.mask)
        if d.glow then d.glow:Hide() end
    else
        d.item.Icon:AddMaskTexture(d.mask)
        Seat(d)
    end
end

local function Worn(d)
    local bare = Square(d.kind)
    Wear(d, bare)
    return not bare
end

local function Glow(d, on)
    local g = d.glow
    if not g then
        if not on then return end
        local n = d.kind.native
        g = CreateFrame("Frame", nil, d.item)
        g:SetAllPoints(d.item)
        g:SetFrameLevel(math.max(0, d.item:GetFrameLevel() - 1))
        local t = g:CreateTexture(nil, "BACKGROUND")
        t:SetTexture(GLOW)
        t:SetBlendMode("ADD")
        t:SetVertexColor(LIT[1], LIT[2], LIT[3])
        t:SetSize(n * 1.92, n * 1.92)
        t:SetPoint("CENTER", g, "CENTER", 0, 0)
        local beat = g:CreateAnimationGroup()
        beat:SetLooping("BOUNCE")
        local a = beat:CreateAnimation("Alpha")
        a:SetFromAlpha(1)
        a:SetToAlpha(0.5)
        a:SetDuration(0.9)
        a:SetSmoothing("IN_OUT")
        g.beat, d.glow = beat, g
    end
    g:SetShown(on)
    if on then g.beat:Play() else g.beat:Stop() end
end

local function Alert(item, on)
    local d = looks[item]
    if not d or d.bar or d.bare then return end
    local theirs = item.SpellActivationAlert
    if theirs then theirs:SetAlpha(0) end
    Glow(d, on)
end

local function Ending(item, on)
    local d = looks[item]
    if d and d.bare then return end
    if item.PandemicIcon then item.PandemicIcon:SetAlpha(0) end
    if not d or d.ending == on then return end
    d.ending = on
    if d.bar then
        local c = on and ENDING or RED
        d.art:SetVertexColor(C.FillColor(c[1], c[2], c[3]))
    elseif d.aura then Tone(d, true) end
end

local function Stacks(fs, item, size, n)
    if not fs then return end
    C.StyleText(fs, size)
    C.Paint(fs, "text")
    fs:ClearAllPoints()
    fs:SetPoint("CENTER", item, "CENTER", n * 0.25, -n * 0.26)
end

local function DressIcon(kind, item)
    local n, icon, cd = kind.native, item.Icon, item.Cooldown
    local d = looks[item]
    d.cd, d.ending, d.bare = cd, false, nil
    Strip(d, item)
    local medal, shadow = Medal(item, n)
    local mask = Round(item, icon, n * HOLE)
    d.mask = mask
    if item.OutOfRange then
        Unmask(item.OutOfRange)
        item.OutOfRange:ClearAllPoints()
        item.OutOfRange:SetAllPoints(icon)
        item.OutOfRange:AddMaskTexture(mask)
    end
    d.veil = item:CreateTexture(nil, "ARTWORK", nil, 3)
    d.veil:SetAllPoints(icon)
    d.veil:SetColorTexture(0.03, 0.02, 0.01, 1)
    d.veil:AddMaskTexture(mask)
    d.art = { medal, d.veil, shadow }
    local under = CreateFrame("Frame", nil, cd)
    under:SetAllPoints(item)
    under:SetFrameLevel(item:GetFrameLevel())
    d.track = under:CreateTexture(nil, "OVERLAY", nil, 1)
    d.track:SetTexture(RING)
    d.track:SetPoint("CENTER", item, "CENTER", 0, 0)
    d.track:SetSize(n * HOOP, n * HOOP)

    cd:ClearAllPoints()
    cd:SetPoint("CENTER", item, "CENTER", 0, 0)
    cd:SetSize(n * HOOP, n * HOOP)
    cd:SetSwipeTexture(RING)
    cd:SetReverse(false)
    cd:SetDrawEdge(false)
    cd:SetDrawBling(false)
    cd:SetDrawSwipe(true)
    hooksecurefunc(cd, "SetDrawEdge", function()
        if d.busy or d.bare then return end
        d.busy = true
        cd:SetDrawEdge(false)
        d.busy = nil
    end)
    hooksecurefunc(cd, "SetDrawSwipe", function()
        if d.busy or d.bare then return end
        d.busy = true
        cd:SetDrawSwipe(true)
        d.busy = nil
    end)
    hooksecurefunc(cd, "SetSwipeColor", function(_, r)
        if not (d.busy or d.bare) then Tone(d, kind.aura or Number(r, 0) > 0.5) end
    end)
    hooksecurefunc(icon, "SetDesaturated", function(_, gray)
        d.gray = gray
        Veil(d)
    end)
    d.text = cd.GetCountdownFontString and cd:GetCountdownFontString()
    if d.text then C.StyleText(d.text, kind.font) end
    d.gray = Safe(icon.IsDesaturated, icon)
    Tone(d, kind.aura or Number(cd.GetSwipeColor and cd:GetSwipeColor(), 0) > 0.5)
    local function Again() if not d.seating and Worn(d) then Seat(d) end end
    for _, name in ipairs({ "SetPoint", "SetAllPoints", "SetSize", "SetTexCoord" }) do hooksecurefunc(icon, name, Again) end
    for _, name in ipairs({ "SetPoint", "SetAllPoints", "SetSwipeTexture" }) do hooksecurefunc(cd, name, Again) end

    local flash = item.CooldownFlash
    if flash then
        flash:ClearAllPoints()
        flash:SetAllPoints(icon)
        if flash.Flipbook then flash.Flipbook:AddMaskTexture(mask) end
    end
    local top = item.ChargeCount or item.Applications
    if top then
        top:SetFrameLevel(cd:GetFrameLevel() + 3)
        Stacks(top.Current or top.Applications, item, kind.count, n)
    elseif item.count then
        Stacks(item.count, item, kind.count, n)
    end
    if item.DebuffBorder then item.DebuffBorder:SetAlpha(0) end
    if item.SpellActivationAlert and item.SpellActivationAlert:IsShown() then Alert(item, true) end
end

local function DressBar(kind, item)
    local n, box, bar = kind.native, item.Icon, item.Bar
    local h = n * 78 / 300
    local d = looks[item]
    d.bar, d.box, d.ending, d.bare = bar, box, false, nil
    d.frame = item:CreateTexture(nil, "BACKGROUND", nil, 0)
    d.frame:SetSize(n, h)
    d.frame:SetPoint("CENTER", item, "CENTER", 0, 0)
    C.ApplyTexture(d.frame, BAR)
    C.Shadow(item, d.frame, BAR)

    Strip(d, box)
    box:SetSize(h * 0.98, h * 0.98)
    Medal(box, h * 0.98)
    Round(box, box.Icon, h * 0.98 * HOLE)
    if item.DebuffBorder then item.DebuffBorder:SetAlpha(0) end
    for _, t in ipairs({ bar.BarBG or false, bar.Pip or false }) do
        if t then t:SetAlpha(0) end
    end

    local fill = bar:GetStatusBarTexture()
    fill:SetAlpha(0)
    local path = C.Texture(FILL)
    local empty = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
    empty:SetAllPoints(bar)
    empty:SetTexture(path)
    empty:SetVertexColor(0.16, 0.14, 0.12, 0.9)
    local clip = CreateFrame("Frame", nil, bar)
    clip:SetClipsChildren(true)
    clip:SetPoint("TOPLEFT", fill, "TOPLEFT")
    clip:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    local inner = CreateFrame("Frame", nil, clip)
    inner:SetAllPoints(bar)
    d.art = inner:CreateTexture(nil, "ARTWORK")
    d.art:SetAllPoints(inner)
    d.art:SetTexture(path)
    d.art:SetVertexColor(C.FillColor(RED[1], RED[2], RED[3]))
    local top = CreateFrame("Frame", nil, bar)
    top:SetAllPoints(bar)
    top:SetFrameLevel(bar:GetFrameLevel() + 4)
    C.InnerShadow(top, d.frame, BAR, "ARTWORK", 1)
    for _, fs in ipairs({ bar.Name, bar.Duration }) do
        fs:SetParent(top)
        C.StyleText(fs, kind.font)
        C.Paint(fs, "text")
        fs:SetWordWrap(false)
    end
    C.Names(bar.Name)
    if box.Applications then Stacks(box.Applications, box, kind.count, h * 0.98) end
    box:SetFrameLevel(top:GetFrameLevel() + 2)
end

local function FaceBar(d, right)
    local n, bar, box = d.kind.native, d.bar, d.box
    local h = n * 78 / 300
    local edge, pad = right and "RIGHT" or "LEFT", h * 0.24
    local away, way = right and "LEFT" or "RIGHT", right and -1 or 1
    box:ClearAllPoints()
    box:SetPoint("CENTER", d.frame, edge, way * h * 0.12, 0)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", d.frame, "TOPLEFT", n * 0.107, -h * 0.3125)
    bar:SetSize(n * 0.786, h * 0.3482)
    bar:SetReverseFill(right)
    bar.Name:ClearAllPoints()
    bar.Name:SetPoint(edge, bar, edge, way * (6 + pad), 0)
    bar.Name:SetPoint(away, bar, away, -way * 54, 0)
    bar.Name:SetJustifyH(edge)
    bar.Duration:ClearAllPoints()
    bar.Duration:SetPoint(away, bar, away, -way * 6, 0)
end

local function Hold(d)
    if d.holding or not d.at or not Free(d.item) then return end
    d.holding = true
    d.item:SetScale(d.scale)
    d.item:ClearAllPoints()
    d.item:SetPoint("CENTER", d.at[1], "CENTER", d.at[2], d.at[3])
    d.holding = nil
end

local function Theirs(item, kind)
    local d = looks[item]
    if d and (not d.bare or d.art) or d and Square(kind) then return end
    if d then return DressIcon(kind, item) end
    d = { kind = kind, item = item, bare = true }
    looks[item] = d
    if kind.bars then DressBar(kind, item) elseif not Square(kind) then DressIcon(kind, item) end
    local function Moved()
        if d.holding then return end
        M.dirty = true
        if Boxed(kind, item) then d.at = nil else Hold(d) end
    end
    hooksecurefunc(item, "SetPoint", Moved)
    hooksecurefunc(item, "SetScale", Moved)
    if item.ShowPandemicStateFrame then
        hooksecurefunc(item, "ShowPandemicStateFrame", function() Ending(item, true) end)
        hooksecurefunc(item, "HidePandemicStateFrame", function() Ending(item, false) end)
    end
    local function Changed() M.dirty = true end
    item:HookScript("OnShow", Changed)
    item:HookScript("OnHide", Changed)
end

local function Earlier(a, b) return Number(a.layoutIndex, 0) < Number(b.layoutIndex, 0) end

local function Guests()
    local host = _G.CMCEssentialCustomTrackerHost
    local list = {}
    for _, item in ipairs(host and { host:GetChildren() } or {}) do
        if item.cmcEssentialInjected and item.Icon and item.Cooldown and Safe(item.IsShown, item) == true then list[#list + 1] = item end
    end
    return list
end

local function Items(kind)
    local list, f = {}, kind.frame
    if not (f and f.itemFramePool) or not M.db.profile[kind.key] or Safe(f.IsShown, f) == false then return list end
    for item in f.itemFramePool:EnumerateActive() do
        Theirs(item, kind)
        if Safe(item.IsShown, item) ~= false and not Boxed(kind, item) then list[#list + 1] = item end
    end
    for _, item in ipairs(kind == MAIN and Guests() or {}) do
        Theirs(item, kind)
        list[#list + 1] = item
    end
    table.sort(list, Earlier)
    return list
end

local function Listen(kind)
    local f = kind.frame
    if not (f and f.itemFramePool) then return end
    local on = (kind.k or 1) > 0.01 and f.tooltipsShown ~= false
    for item in f.itemFramePool:EnumerateActive() do item:SetMouseMotionEnabled(on) end
    for _, item in ipairs(kind == MAIN and Guests() or {}) do item:SetMouseMotionEnabled(on) end
end

local function Size(kind) return kind.size * Number(kind.frame and kind.frame.iconScale, 1) end

local function Put(kind, item, parent, size, x, y)
    local d, k, owner = looks[item], size / kind.native, item:GetParent() or kind.frame
    d.scale = k * parent:GetEffectiveScale() / owner:GetEffectiveScale()
    d.at = { parent, x / k, -y / k }
    if Free(item) then Hold(d) else M.waiting = true end
end

local function Wing(mains, sides, r, k)
    local seq, first, last = {}, nil, nil
    local above = math.floor(#sides / 2)
    local function Add(kind, item)
        seq[#seq + 1] = { kind = kind, item = item, size = Size(kind) * k }
    end
    for i = 1, above do Add(SIDE, sides[i]) end
    first = #seq + 1
    for _, item in ipairs(mains) do Add(MAIN, item) end
    last = #seq
    for i = above + 1, #sides do Add(SIDE, sides[i]) end
    if last < first then first, last = 1, #seq end
    local at = 0
    for i, e in ipairs(seq) do
        local before = seq[i - 1]
        if before then at = at + 2 * math.deg(math.asin(math.min(1, ((before.size + e.size) / 2 + GAP) / (2 * r)))) end
        e.at = at
    end
    if #seq == 0 then return seq, 0 end
    local middle, reach = (seq[first].at + seq[last].at) / 2, 0
    for _, e in ipairs(seq) do
        e.at = e.at - middle
        reach = math.max(reach, math.abs(e.at))
    end
    return seq, reach
end

local function Halves(list)
    local left, right, half = {}, {}, math.ceil(#list / 2)
    for i, item in ipairs(list) do
        local to = i <= half and left or right
        to[#to + 1] = item
    end
    return left, right
end

local function Wings(self, mains, sides)
    local m1, m2 = Halves(mains)
    local s1, s2 = Halves(sides)
    local r = math.min(WIDEST, math.max(NEAREST, self.half + ROOM))
    local k, left, right, a, b, wide = 1, nil, nil, nil, nil, nil
    repeat
        left, a = Wing(m1, s1, r, k)
        right, b = Wing(m2, s2, r, k)
        wide = math.max(a, b) > SPREAD
        if wide then
            if r < WIDEST then r = r + 8 else k = k - 0.05 end
        end
    until not wide or k < 0.5
    local placed = {}
    for way, seq in pairs({ [-1] = left, [1] = right }) do
        for _, e in ipairs(seq) do
            local t = math.rad(e.at)
            e.x, e.y = way * r * math.cos(t), r * math.sin(t)
            Put(e.kind, e.item, self.group, e.size, e.x, e.y)
            placed[#placed + 1] = e
        end
    end
    return placed, r
end

local function Buffs(self, list, placed, up)
    local size = Size(BUFF)
    local step, rows = size + GAP, math.ceil(#list / PER_ROW)
    local way = up and -1 or 1
    local y = math.min(self.half, TALLEST) + ROW_GAP + size / 2
    for row = 1, rows do
        local from = (row - 1) * PER_ROW
        local count = math.min(PER_ROW, #list - from)
        local wide = (count * step - GAP) / 2
        for _ = 1, 2 do
            for _, e in ipairs(placed) do
                local ey = e.y * way
                if math.abs(e.x) - e.size / 2 < wide + GAP and math.abs(ey - y) < (e.size + size) / 2 + GAP then
                    y = ey + (e.size + size) / 2 + GAP
                end
            end
        end
        for i = 1, count do
            Put(BUFF, list[from + i], self.group, size, (i - (count + 1) / 2) * step, y * way)
        end
        self.low = math.max(self.low, up and 0 or y + size / 2)
        self.high = math.max(self.high, up and y + size / 2 or 0)
        y = y + step
    end
end

local function Flank(self, list, above)
    local size = Size(BARS)
    local k = size / BARS.size
    local out = (above and 0 or self.castHalf) + BAR_GAP * k + size / 2
    for i, item in ipairs(list) do
        local right, row = i % 2 == 0, math.ceil(i / 2) - 1
        Put(BARS, item, self.bars, size, (right and 1 or -1) * out, -row * BAR_STEP * k)
        if Free(item) then FaceBar(looks[item], right) end
    end
    self.barRows = math.ceil(#list / 2) * k
    self.barBox:SetSize(2 * out + size, math.max(1, self.barRows) * BAR_STEP + 8)
end

local function Arrange(self)
    if not self.group then return end
    self.dirty, self.waiting = nil, nil
    self.drawn = self.half
    self.scale = self.group:GetEffectiveScale()
    self.low, self.high = 0, 0
    local plates = C.Drawn() == "plates"
    local placed, r = Wings(self, Items(MAIN), Items(SIDE))
    for _, e in ipairs(placed) do
        self.low = math.max(self.low, e.y + e.size / 2)
        self.high = math.max(self.high, e.size / 2 - e.y)
    end
    Buffs(self, Items(BUFF), placed, plates)
    Flank(self, Items(BARS), plates)
    for _, kind in ipairs(VIEWERS) do
        if (kind.k or 1) <= 0.01 then Listen(kind) end
    end
    if self.low == 0 and self.high == 0 then self.low, self.high = 130, 130 end
    self.box:SetSize(2 * r + Size(MAIN), self.low + self.high)
    self.box:ClearAllPoints()
    self.box:SetPoint("TOP", self.group, "CENTER", 0, self.high)
    self:Settle(true)
end

local function Limit(self)
    if C.Drawn() == "plates" then
        local hud = ns:GetModule("PlateHUD", true)
        return hud and hud.built and hud.y - CLEAR or nil
    end
    local top = self.floor
    if self.barRows > 0 then top = math.max(top, self.barTop + (self.barRows - 1) * BAR_STEP) end
    return C.Root():GetHeight() / 2 - top - CLEAR
end

local function Sites(self)
    local layout = C.Drawn()
    local cast, orb = C.Get("player-cast"), C.Get("player-portrait")
    local e, free = { x = 960, y = 678, w = 0, h = 44 }, 900
    if layout == "split" then
        local name = C.Get("player-name-left")
        local top = (name and name.y or 788) - C.AURA_GAP - AURA_ROWS
        e, free = { x = cast and cast.x or 853, y = top - 44, w = cast and cast.w or 214, h = 44 }, orb and orb.y or 770
    elseif layout ~= "corners" and cast then
        e = C.SiteBox("playercast", cast)
        free = e.y
    end
    self.castHalf = e.w / 2
    self.barTop, self.floor = 1080 - e.y, 1080 - free
    return e.x + e.w / 2 - 960, 1080 - (e.y + e.h / 2)
end

M.Settle = function(self, always)
    local x, y = self.x, self.feet - self.half
    local limit = Limit(self)
    if limit then y = math.min(y, limit - self.low) end
    if not always and math.abs(x - self.atX) < 0.05 and math.abs(y - self.atY) < 0.05 then return end
    self.atX, self.atY = x, y
    self.place()
    if self.placeBars then self.placeBars() end
end

local function Body(self)
    local hud = self.db.profile.follow and ns:GetModule("PlateHUD", true)
    if not (hud and hud.Body) then
        local k = C.Root():GetHeight() / 1080
        return STILL.x, STILL.feet * k, STILL.half * k
    end
    return hud.Body()
end

local function Anyone()
    for _, kind in ipairs(VIEWERS) do
        if kind.frame and Safe(kind.frame.IsShown, kind.frame) ~= false then return true end
    end
    return false
end

local function Dim(kind, k)
    local f = kind.frame
    if not f or kind.k == k then return end
    local turned = (k > 0.01) ~= ((kind.k or 1) > 0.01)
    kind.k, kind.busy = k, true
    f:SetAlpha(kind.own * k)
    kind.busy = nil
    if turned then Listen(kind) end
end

local function Foe()
    return UnitExists("target") and API.SafeBool(UnitCanAttack, "player", "target") and not API.SafeBool(UnitIsDead, "target") or false
end

M.Wanted = function(self)
    local fader, edit = ns:GetModule("Fader", true), ns:GetModule("EditMode", true)
    if edit and edit.active or fader and fader.forced then return true end
    local choosing = _G.CooldownViewerSettings
    if choosing and Safe(choosing.IsShown, choosing) then return true end
    if API.SafeBool(UnitIsDeadOrGhost, "player") then return false end
    local show = self.db.profile.show
    if show == "always" or show == "bars" then return true end
    return InCombatLockdown() or API.SafeBool(UnitAffectingCombat, "player") or show == "fight" and Foe() or false
end

local function Paint(self)
    local bars = self.db.profile.show == "bars" and _G.GonkastUIActionBarGroup
    local k = self.seen * (bars and bars:GetAlpha() or 1)
    for _, kind in ipairs(VIEWERS) do
        local owner = kind.bars and self.bars or self.group
        Dim(kind, self.db.profile[kind.key] and owner:GetAlpha() * k or 0)
    end
end

local function Shown(self, el, look)
    if look then
        local now = GetTime()
        if self:Wanted() then self.last = now end
        self.want = now - (self.last or -HOLD) < (self.seen > 0 and HOLD or LOOK) and 1 or 0
    end
    local to = self.want or 0
    if self.seen ~= to then
        local step = el / (to == 1 and FADE_IN or FADE_OUT)
        self.seen = self.seen < to and math.min(to, self.seen + step) or math.max(to, self.seen - step)
    end
    Paint(self)
end

local function Follow(self, el)
    self.wait = (self.wait or 0) - el
    local look = self.wait <= 0
    if look then self.wait = LOOK end
    Shown(self, el, look)
    if self.group:GetAlpha() * self.seen <= 0.01 or not Anyone() then self.live = nil return end
    if look then
        local guests = #Guests()
        if guests ~= (self.guests or 0) then self.guests, self.dirty = guests, true end
        local hud = ns:GetModule("PlateHUD", true)
        if hud and hud.ReadShoulder then hud.ReadShoulder() end
        if self.scale ~= self.group:GetEffectiveScale() then self.dirty = true end
    end
    local x, feet, half = Body(self)
    local k = self.live and 1 - math.exp(-el * SMOOTH) or 1
    self.live = true
    self.x = self.x + (x - self.x) * k
    self.feet = self.feet + (feet - self.feet) * k
    self.half = self.half + (half - self.half) * k
    if self.dirty or math.abs(self.half - self.drawn) > 0.4 then Arrange(self) else self:Settle() end
end

local function Take(self)
    local new
    for _, kind in ipairs(VIEWERS) do
        local f = _G[kind.name]
        if f and not kind.frame and f.itemFramePool then
            kind.frame, kind.own, new = f, f:GetAlpha(), true
            hooksecurefunc(f, "Layout", function() Arrange(self) end)
            hooksecurefunc(f, "SetAlpha", function(_, a)
                if kind.busy then return end
                kind.own = Number(a, 1)
                local k = kind.k
                kind.k = nil
                if k and k < 1 then Dim(kind, k) end
            end)
        end
    end
    local alerts = _G.ActionButtonSpellAlertManager
    if alerts and not self.alerts then
        self.alerts = true
        hooksecurefunc(alerts, "ShowAlert", function(_, b) Alert(b, true) end)
        hooksecurefunc(alerts, "HideAlert", function(_, b) Alert(b, false) end)
    end
    if not new then return end
    Paint(self)
    Arrange(self)
end

local function Box(name, parent)
    local f = CreateFrame("Frame", name, parent)
    f:SetSize(1, 1)
    f:EnableMouse(false)
    return f
end

local function Build(self)
    local plates = C.Drawn() == "plates"
    self.x, self.feet, self.half = STILL.x, STILL.feet, STILL.half
    self.seen = 0
    self.atX, self.atY, self.low, self.high, self.barRows = 0, 0, 0, 0, 0
    self.group = C.Group("CooldownGroup", "CENTER")
    self.bars = C.Group("CooldownBarGroup", "BOTTOM")
    self.box = Box("GonkastUICooldownWings", self.group)
    self.barBox = Box("GonkastUICooldownBars", self.bars)
    self.barBox:SetPoint("BOTTOM", self.bars, "CENTER", 0, -BAR_STEP / 2 - 4)

    local across, middle = Sites(self)
    self.place = C.Attach(self.group, function() return "CENTER", C.Root(), "CENTER", self.atX, -self.atY end)
    self.placeBars = C.Attach(self.bars, function()
        if plates then return "CENTER", self.group, "CENTER", 0, self.high + CLEAR + BAR_STEP / 2 end
        return "CENTER", C.Root(), "BOTTOM", across, middle
    end)
    hooksecurefunc(self.group, "SetAlpha", function() Paint(self) end)
    hooksecurefunc(self.bars, "SetAlpha", function() Paint(self) end)
end

M.Available = function() return _G.EssentialCooldownViewer ~= nil end

M.Running = function()
    local get = C_CVar and C_CVar.GetCVar
    return M.Available() and get and get("cooldownViewerEnabled") == "1" or false
end

M.Frames = function(self)
    if self.group and self.Running() then return self.box, self.barBox end
end

M.SetRunning = function(on)
    local set = C_CVar and C_CVar.SetCVar
    if set then pcall(set, "cooldownViewerEnabled", on and "1" or "0") end
end

M.Centered = function() return Centered() ~= nil end

M.Choose = function()
    local w = _G.CooldownViewerSettings
    if not w or InCombatLockdown() then return false end
    return pcall(w.ShowUIPanel or ShowUIPanel, w, false)
end

M.SetPart = function(self, key, on)
    self.db.profile[key] = on and true or false
    self.dirty = true
end

M.SetFollow = function(self, on)
    self.db.profile.follow = on and true or false
    self.dirty = true
end

M.OnEnable = function(self)
    if not self.db.profile.wings or self.group then return end
    Build(self)
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_MOUNT_DISPLAY_CHANGED", "UPDATE_SHAPESHIFT_FORM" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_ENABLED" then
            if self.waiting then self.dirty = true end
            return
        end
        local hud = ns:GetModule("PlateHUD", true)
        if event ~= "ADDON_LOADED" and hud and hud.ReadBody then hud.ReadBody() end
        Take(self)
    end)
    ev:SetScript("OnUpdate", function(_, el) Follow(self, el) end)
    Take(self)
end
