local _, ns = ...

local M = ns:NewModule("EditMode")
M.label = "Edit Mode (move and resize the pieces of the HUD)"
M.defaults = { profile = { lines = true, grid = false } }

local C = ns.Canvas
local WHITE = "Interface\\Buttons\\WHITE8X8"
local SNAP = 8
local MIN_W, MIN_H = 60, 22
local STEP = 0.05
local GRID = 40
local QUIET = { reserve = true, warnings = true, buffs = true, tooltip = true, mirror = true, loot = true, lootfeed = true,
    rolls = true, alerts = true, talk = true, birdy = true, padalert = true, errors = true, extra = true }
local FOES = { boss = true, raid = true, all = true }
local ONLY = { party = { party = true, boss = true, arena = true }, raid = { raid = true, all = true }, arena = { arena = true },
    bosses = FOES, bossbar = FOES, timeline = FOES, warnings = FOES }

local function Mod(name)
    local m = ns:GetModule(name, true)
    return m and m:IsEnabled() and m or nil
end

local function Named(...)
    local names = { ... }
    return function()
        local list = {}
        for _, n in ipairs(names) do list[#list + 1] = _G[n] end
        return list
    end
end
local function Cast(key)
    return function()
        local cb = Mod("CastBar")
        return { cb and cb.db.profile.castStyle == "bar" and cb[key] or nil }
    end
end
local function Bars()
    local ab = Mod("ActionBars")
    return ab and ab.rows and ab or nil
end
local function Row(key, name)
    return function()
        local ab = Bars()
        local s = ab and ab.Shape(key)
        return { s and s.on and _G[name] or nil }
    end
end
local function PlayerLabel() return C.PieceParent("target") and "You and your target" or "Your frame" end

local PIECES = {
    { key = "player", label = PlayerLabel, frames = Named("GonkastUIPlayerFrame") },
    { key = "target", label = "Target", frames = function()
        return C.PieceParent("target") and {} or { _G.GonkastUITargetFrame }
    end },
    { key = "reserve", label = "Target out of view", frames = Named("GonkastUITargetReserve") },
    { key = "playercast", label = "Your cast bar", frames = Cast("player") },
    { key = "targetcast", label = "Target cast bar", frames = Cast("target") },
    { key = "focus", label = "Focus", frames = Named("GonkastUIFocusFrame") },
    { key = "tot", label = "Target of target", frames = Named("GonkastUIToTFrame") },
    { key = "bars", label = function() return C.FreeBars() and "Action bar 1" or "Action bars" end, frames = function()
        return C.FreeBars() and { _G.GonkastUIActionBar } or { _G.GonkastUIActionBar, _G.GonkastUIPetBar, _G.GonkastUIStanceBar }
    end },
    { key = "bar2", label = "Action bar 2", frames = Row("bar2", "GonkastUIActionBar2") },
    { key = "bar3", label = "Action bar 3", frames = Row("bar3", "GonkastUIActionBar3") },
    { key = "sidebar", label = function() return C.FreeBars() and "Action bar 4" or "Side bar" end, frames = Row("sidebar", "GonkastUISideBar") },
    { key = "bar5", label = "Action bar 5", frames = Row("bar5", "GonkastUIActionBar5") },
    { key = "bar6", label = "Action bar 6", frames = Row("bar6", "GonkastUIActionBar6") },
    { key = "bar7", label = "Action bar 7", frames = Row("bar7", "GonkastUIActionBar7") },
    { key = "bar8", label = "Action bar 8", frames = Row("bar8", "GonkastUIActionBar8") },
    { key = "petbar", label = "Pet bar", frames = Row("petbar", "GonkastUIPetBar") },
    { key = "stancebar", label = "Stance bar", frames = Row("stancebar", "GonkastUIStanceBar") },
    { key = "pet", label = "Pet", frames = Named("GonkastUIPetFrame") },
    { key = "extra", label = "Extra and zone buttons", frames = function()
        local ab = Mod("ActionBars")
        return { ab and ab.extraAnchor or nil }
    end },
    { key = "dismount", label = "Dismount button", frames = Named("GonkastUIDismount") },
    { key = "bossdebuffs", label = "Boss debuffs on you", frames = Named("GonkastUIBossDebuffs") },
    { key = "party", label = "Party", frames = Named("GonkastUIPartyFrame1", "GonkastUIPartyFrame2", "GonkastUIPartyFrame3", "GonkastUIPartyFrame4") },
    { key = "raid", label = "Raid", box = function()
        local uf = Mod("UnitFrames")
        if not (uf and uf.raidHolder) then return end
        local x, y = uf.RaidSpot(1, 4)
        local x2 = uf.RaidSpot(4, 4)
        local e = C.Get("raid-health")
        local y2 = select(2, uf.RaidSpot(4, 4))
        return { x = x, y = y - 18, w = x2 + e.w - x, h = 18 + y2 - y + 4 * uf.RAID_STEP + e.h }
    end },
    { key = "arena", label = "Arena enemies", box = function()
        local uf = Mod("UnitFrames")
        local u = uf and uf.arena
        if not u or not u[3] then return end
        local a, b = u[1].button, u[3].button
        local w, h = a:GetSize()
        local step = (a:GetTop() - b:GetTop()) / 2
        local g = uf.arenaGroup
        return { x = a:GetLeft() - g:GetLeft() - 80, y = g:GetTop() - a:GetTop() - 18, w = w + 127, h = 18 + 2 * step + h + 46 }
    end },
    { key = "bosses", label = "Bosses", frames = Named("GonkastUIBossFrame1", "GonkastUIBossFrame2", "GonkastUIBossFrame3", "GonkastUIBossFrame4", "GonkastUIBossFrame5") },
    { key = "bossbar", label = "Boss bar", frames = Named("GonkastUIBossBar") },
    { key = "tracker", label = "Quest tracker", box = function()
        if not Mod("Tracker") then return end
        local i, n = C.Get("tracker-icon"), C.Get("tracker-focus-line-1-count")
        local right = n and n.x + (n.w or 54) or 320
        return { x = i.x - 6, y = i.y - 8, w = right - i.x + 12, h = 280 }
    end },
    { key = "xpbar", label = "Experience bar", frames = Named("GonkastUIXPBar") },
    { key = "menu", label = "Menu and bags", frames = function()
        local micro = C.Like() and Mod("MicroMenu")
        local list = { _G.GonkastUIBagRow }
        for _, b in ipairs(micro and micro.buttons or {}) do
            if b:IsShown() then list[#list + 1] = b end
        end
        return list
    end },
    { key = "timeline", label = "Boss timers", frames = function()
        local line = Mod("BossTimeline")
        return { line and line:Frame() or nil }
    end },
    { key = "warnings", label = "Boss warnings", fixed = true, frames = Named("GonkastUIBossWarning1", "GonkastUIBossWarning3") },
    { key = "meter", label = "Damage meter", frames = function()
        local meter = Mod("DamageMeter")
        return { meter and meter:Frame() or nil }
    end },
    { key = "minimap", label = function() return C.Like() and "Minimap" or "Minimap and menu" end, box = function()
        if not (Mod("Minimap") or Mod("MicroMenu")) then return end
        local a, b, c = C.Get("minimap-ring"), C.Get("micro-character"), C.Get("info-fps")
        local m = C.Get("micro-menu")
        if C.Like() then b, m = nil, nil end
        local x = m and math.min(a.x, m.x) or a.x
        local y = b and math.min(a.y, b.y) or a.y
        return { x = x, y = y, w = a.x + a.w - x, h = c.y + 16 - y }
    end },
    { key = "buffs", label = "Your buffs", frames = Named("GonkastUIAurasHot") },
    { key = "tooltip", label = "Tooltip", frames = function()
        local tt = Mod("Tooltip")
        return { tt and tt.anchor or nil }
    end },
    { key = "mirror", label = "Breath and fatigue", frames = function()
        local m = Mod("MirrorTimers")
        return { m and m.bars and m.bars[1] or nil }
    end },
    { key = "loot", label = "Loot row", frames = Named("GonkastUILootRow") },
    { key = "lootfeed", label = "Loot notices", frames = Named("GonkastUILootFeed") },
    { key = "rolls", label = "Loot rolls", frames = Named("GonkastUILootRolls") },
    { key = "alerts", label = "Achievements and alerts", fixed = true, frames = Named("GonkastUIGameAlerts") },
    { key = "talk", label = "NPC dialogue", frames = function()
        local d = Mod("Dialogue")
        return { d and d.mine and d.npc or nil }
    end },
    { key = "birdy", label = "Birdy's dialogue", frames = function()
        local d = Mod("Dialogue")
        return { d and d.db.profile.birdy and d.birdy or nil }
    end },
    { key = "padalert", label = "Controller notice", frames = function()
        local pad = Mod("PadAlert")
        return { pad and pad:Frame() or nil }
    end },
    { key = "errors", label = "Error messages", box = function()
        local a = _G.UIErrorsFrame and _G.UIErrorsFrame.__gonkAnchor
        local g = a and a:GetParent()
        if not g then return end
        return { x = a:GetLeft() - g:GetLeft() - 170, y = g:GetTop() - a:GetTop(), w = 340, h = 40 }
    end },
}

local function Scene()
    local test = Mod("TestMode")
    return test and (test.scene or "off")
end

local function InScene(key)
    local scene, uf = Scene(), Mod("UnitFrames")
    if not scene then return true end
    if key == "tracker" and C.Like() then
        return not (scene == "arena" or FOES[scene] or uf and uf.SideFoes and uf.SideFoes())
    end
    local only = ONLY[key]
    if not only or only[scene] then return true end
    if scene ~= "off" then return false end
    if key == "raid" then return IsInRaid() and true or false end
    if key == "party" then return IsInGroup() and not IsInRaid() end
    return false
end

local function Quiet(def)
    if QUIET[def.key] then return true end
    if def.key == "target" and (Scene() or "off") ~= "off" then return false end
    if not def.frames then return false end
    for _, f in ipairs(def.frames()) do
        if f:IsVisible() then return false end
    end
    return true
end

local function Rect(f)
    local ok, l, b, w, h = pcall(f.GetRect, f)
    local API, root = ns.API, C.Root()
    if not (ok and API.IsSafeNumber(l) and API.IsSafeNumber(b) and API.IsSafeNumber(w) and API.IsSafeNumber(h)) then return end
    local k = f:GetEffectiveScale() / root:GetEffectiveScale()
    local x0, y0 = root:GetLeft(), root:GetTop()
    return l * k - x0, y0 - (b + h) * k, (l + w) * k - x0, y0 - b * k
end

local function PieceBox(def, g)
    local k = g:GetScale()
    if def.box then
        local b = def.box()
        if not b then return end
        return b.x * k, b.y * k, b.w * k, b.h * k
    end
    local gx, gy = Rect(g)
    if not gx then return end
    local x0, y0, x1, y1
    for _, f in ipairs(def.frames()) do
        local l, t, r, b = Rect(f)
        if l then
            x0, y0 = math.min(x0 or l, l), math.min(y0 or t, t)
            x1, y1 = math.max(x1 or r, r), math.max(y1 or b, b)
        end
    end
    if x0 then return x0 - gx, y0 - gy, x1 - x0, y1 - y0 end
end

local function Round(v) return math.floor(v * 2 + 0.5) / 2 end

local function Follows(key, other)
    while key do
        if key == other then return true end
        key = C.PieceParent(key)
    end
    return false
end

local function Bounds(self, key)
    local x0, y0, x1, y1
    for k, o in pairs(self.overlays) do
        if o:IsShown() and Follows(k, key) then
            local l, t, r, b = Rect(o)
            if l then
                x0, y0 = math.min(x0 or l, l), math.min(y0 or t, t)
                x1, y1 = math.max(x1 or r, r), math.max(y1 or b, b)
            end
        end
    end
    return x0, y0, x1, y1
end

local function Inside(d, a, b, size)
    if b - a > size then return d end
    return math.max(-a, math.min(size - b, d))
end

local function MoveBy(self, key, dx, dy)
    local x0, y0, x1, y1 = Bounds(self, key)
    if not x0 then return end
    local root = C.Root()
    dx, dy = Inside(dx, x0, x1, root:GetWidth()), Inside(dy, y0, y1, root:GetHeight())
    local x, y = C.Move(key)
    local k = C.ParentSize(key)
    C.SetMove(key, Round(x + dx / k), Round(y + dy / k))
end

local function Snap(lines, a, b, d)
    local best, at
    for _, p in ipairs({ a + d, (a + b) / 2 + d, b + d }) do
        for _, line in ipairs(lines) do
            local diff = line - p
            if math.abs(diff) <= SNAP and (not best or math.abs(diff) < math.abs(best)) then best, at = diff, line end
        end
    end
    return best or 0, at
end

local function Guide(self, x, y)
    self.guideX:SetShown(x ~= nil)
    self.guideY:SetShown(y ~= nil)
    if x then
        self.guideX:ClearAllPoints()
        self.guideX:SetPoint("TOP", self.screen, "TOPLEFT", x, 0)
        self.guideX:SetPoint("BOTTOM", self.screen, "BOTTOMLEFT", x, 0)
    end
    if y then
        self.guideY:ClearAllPoints()
        self.guideY:SetPoint("LEFT", self.screen, "TOPLEFT", 0, -y)
        self.guideY:SetPoint("RIGHT", self.screen, "TOPRIGHT", 0, -y)
    end
end

local function Cursor()
    local x, y = GetCursorPosition()
    local k = C.Root():GetEffectiveScale()
    return x / k, y / k
end

local function Drag(self)
    local d = self.drag
    if not d then return end
    local cx, cy = Cursor()
    local free = IsShiftKeyDown()
    if cx == d.lastX and cy == d.lastY and free == d.free then return end
    d.lastX, d.lastY, d.free = cx, cy, free
    local dx, dy = cx - d.cx, d.cy - cy
    if not d.moving and math.abs(dx) < 3 and math.abs(dy) < 3 then return end
    d.moving = true
    local gx, gy
    if not free then
        local sx, sy
        sx, gx = Snap(d.linesX, d.l, d.r, dx)
        sy, gy = Snap(d.linesY, d.t, d.b, dy)
        dx, dy = dx + sx, dy + sy
    end
    local root = C.Root()
    dx = Inside(dx, d.x0, d.x1, root:GetWidth())
    dy = Inside(dy, d.y0, d.y1, root:GetHeight())
    C.SetMove(d.key, Round(d.x + dx / d.k), Round(d.y + dy / d.k))
    Guide(self, gx, gy)
    self:Describe()
end

local function StartDrag(self, key)
    local o = self.overlays[key]
    local l, t, r, b = Rect(o)
    local x0, y0, x1, y1 = Bounds(self, key)
    if not (l and x0) then return end
    local cx, cy = Cursor()
    local x, y = C.Move(key)
    local root = C.Root()
    local d = { key = key, cx = cx, cy = cy, x = x, y = y, k = C.ParentSize(key), l = l, t = t, r = r, b = b,
                x0 = x0, y0 = y0, x1 = x1, y1 = y1,
                linesX = { root:GetWidth() / 2 }, linesY = { root:GetHeight() / 2 } }
    for k, other in pairs(self.overlays) do
        if other:IsShown() and not Follows(k, key) then
            local ol, ot, oR, ob = Rect(other)
            if ol then
                for _, v in ipairs({ ol, (ol + oR) / 2, oR }) do d.linesX[#d.linesX + 1] = v end
                for _, v in ipairs({ ot, (ot + ob) / 2, ob }) do d.linesY[#d.linesY + 1] = v end
            end
        end
    end
    if self.db.profile.grid then
        for i = 0, math.ceil(root:GetWidth() / GRID / 2) do
            for _, way in ipairs({ -1, 1 }) do
                d.linesX[#d.linesX + 1] = root:GetWidth() / 2 + way * i * GRID
                d.linesY[#d.linesY + 1] = root:GetHeight() / 2 + way * i * GRID
            end
        end
    end
    self.drag = d
    self.screen:SetScript("OnUpdate", function() Drag(self) end)
end

local function Settle()
    if Bars() then Bars():FlyOut() end
    local uf, tr, test = Mod("UnitFrames"), Mod("Tracker"), Mod("TestMode")
    if uf then uf.LayoutRaid(uf) end
    if tr then tr:Refresh() end
    if test and test.scene then test:Update() end
end

local function StopDrag(self)
    self.screen:SetScript("OnUpdate", nil)
    Guide(self)
    if self.drag and self.drag.moving then Settle() end
    self.drag = nil
end

local LEN, THICK = 12, 2
local SIDES = { { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }
local function Dress(self, o)
    o.fill = o:CreateTexture(nil, "BACKGROUND")
    o.fill:SetTexture(WHITE)
    o.fill:SetAllPoints(o)
    o.edges, o.corners = {}, {}
    for i, p in ipairs(SIDES) do
        local t = o:CreateTexture(nil, "BORDER")
        t:SetTexture(WHITE)
        t:SetPoint(p[1]); t:SetPoint(p[2])
        if i <= 2 then t:SetHeight(THICK) else t:SetWidth(THICK) end
        o.edges[i] = t
    end
    for _, p in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        for _, size in ipairs({ { LEN, THICK }, { THICK, LEN } }) do
            local t = o:CreateTexture(nil, "BORDER")
            t:SetTexture(WHITE)
            t:SetPoint(p)
            t:SetSize(size[1], size[2])
            o.corners[#o.corners + 1] = t
        end
    end
    o.text = o:CreateFontString(nil, "OVERLAY")
    C.StyleText(o.text, C.TEXT.body)
    o.text:SetPoint("LEFT", o, "LEFT", 2, 0)
    o.text:SetPoint("RIGHT", o, "RIGHT", -2, 0)
    o.text:SetJustifyH("CENTER")
    C.Paint(o.text, "sub")
    local tag = CreateFrame("Frame", nil, o)
    tag:SetFrameLevel(self.screen:GetFrameLevel() + 72)
    tag:SetHeight(20)
    tag.back = tag:CreateTexture(nil, "BACKGROUND")
    tag.back:SetTexture(WHITE)
    tag.back:SetAllPoints(tag)
    tag.text = tag:CreateFontString(nil, "OVERLAY")
    C.StyleText(tag.text, C.TEXT.body)
    tag.text:SetPoint("CENTER")
    tag:Hide()
    o.tag = tag
end

local ICON = "Interface\\Icons\\"
local SAMPLES = {
    reserve = { lines = { { "Dungeon boss", 14, "title" }, { "78%", 13, "text" } } },
    warnings = { lines = { { "Shadow Bolt on you!", 26, "title" }, { "Move away from the others", 16, "text" } } },
    buffs = { icons = { "Spell_Holy_WordFortitude", "Spell_Nature_Regeneration", "Spell_Holy_MagicalSentry", "Spell_Nature_Bloodlust" } },
    tooltip = { plate = true, lines = { { "Den Grunt", 14, "title" }, { "Level 62 Orc", 13, "text" }, { "Health 72%", 13, "text" } } },
    mirror = { lines = { { "Breath  0:48", 13, "text" } }, bar = 0.8 },
    loot = { icons = { "INV_Misc_Coin_01", "INV_Sword_04", "INV_Potion_54" } },
    lootfeed = { icons = { "INV_Sword_04" }, lines = { { "Worn Sword", 13, "title" }, { "Looted", 13, "sub" } } },
    rolls = { icons = { "INV_Helmet_03" }, lines = { { "Iron Helm", 13, "title" }, { "Need, greed or pass", 13, "sub" } } },
    alerts = { plate = true, icons = { "INV_Misc_Note_01" }, lines = { { "Achievement earned", 14, "title" } } },
    talk = { lines = { { "Welcome, traveler. What brings you here?", 16, "text" } } },
    birdy = { lines = { { "Look over there!", 14, "text" } } },
    padalert = { lines = { { "Controller connected", 14, "title" } } },
    errors = { lines = { { "Out of range", 16, "title" } } },
    extra = { icons = { "Spell_Fire_FlameBolt" } },
}
local SAMPLE_ICON, SAMPLE_GAP = 34, 4

local function MakeSample(o)
    local it = SAMPLES[o.key]
    if not it then return end
    local f = CreateFrame("Frame", nil, o)
    local icons = it.icons and #it.icons * (SAMPLE_ICON + SAMPLE_GAP) - SAMPLE_GAP or 0
    local w, h = 0, 0
    local x = icons > 0 and it.lines and icons + 8 or 0
    for _, line in ipairs(it.lines or {}) do
        local fs = f:CreateFontString(nil, "OVERLAY")
        C.StyleText(fs, line[2])
        C.Paint(fs, line[3])
        fs:SetText(line[1])
        fs:SetPoint(x > 0 and "TOPLEFT" or "TOP", f, x > 0 and "TOPLEFT" or "TOP", x, -h)
        w, h = math.max(w, fs:GetStringWidth() or 0), h + line[2] + 5
    end
    if it.bar then
        local back, fill = f:CreateTexture(nil, "BACKGROUND"), f:CreateTexture(nil, "ARTWORK")
        back:SetColorTexture(0.05, 0.04, 0.03, 0.9)
        fill:SetColorTexture(0.2, 0.42, 0.62, 1)
        back:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -h)
        back:SetSize(w, 6)
        fill:SetPoint("LEFT", back, "LEFT", 0, 0)
        fill:SetSize(w * it.bar, 6)
        h = h + 6
    end
    for i, name in ipairs(it.icons or {}) do
        local icon, rim = f:CreateTexture(nil, "ARTWORK", nil, 1), f:CreateTexture(nil, "ARTWORK", nil, 2)
        rim:SetSize(SAMPLE_ICON, SAMPLE_ICON)
        rim:SetPoint("TOPLEFT", f, "TOPLEFT", (i - 1) * (SAMPLE_ICON + SAMPLE_GAP), 0)
        C.ApplyTexture(rim, "skin/04_square_frame")
        icon:SetTexture(ICON .. name)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetSize(SAMPLE_ICON * 0.74, SAMPLE_ICON * 0.74)
        icon:SetPoint("CENTER", rim, "CENTER", 0, 0)
    end
    f:SetSize(math.max(1, x + w, icons), math.max(h, icons > 0 and SAMPLE_ICON or 1))
    f:SetPoint("CENTER", o, "CENTER", 0, 0)
    if it.plate then
        local back = CreateFrame("Frame", nil, f)
        back:SetPoint("TOPLEFT", f, "TOPLEFT", -14, 12)
        back:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 14, -10)
        back:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
        C.Plate(back)
        C.SizePlate(back, 1)
    end
    return f
end

local function Sample(o, on)
    if on and o.key == "buffs" and C.Layout() == "corners" then return true end
    if on and not o.sample then o.sample = MakeSample(o) end
    if o.sample then o.sample:SetShown(on) end
    return on and o.sample ~= nil
end

local function Look(self, o)
    local c = C.Color("title")
    local on, hot = self.selected == o.key, o.hover
    local live, lines = on or hot, self.db.profile.lines ~= false
    for _, t in ipairs(o.edges) do
        t:SetVertexColor(c[1], c[2], c[3], on and 1 or 0.75)
        t:SetShown(live and true or false)
    end
    for _, t in ipairs(o.corners) do
        t:SetVertexColor(c[1], c[2], c[3], 0.8)
        t:SetShown(lines and not live)
    end
    o.fill:SetVertexColor(c[1], c[2], c[3], live and 0.1 or lines and 0.04 or 0)
    local full = Scene() == "all"
    local sample = Sample(o, full and o.quiet and true or false)
    o.text:SetShown((lines or full) and not live and not sample and o.quiet and true or false)
    o.tag:SetShown(live and true or false)
    if not live then return end
    o.tag.text:SetText(o.name)
    o.tag:SetWidth((o.tag.text:GetStringWidth() or 60) + 14)
    o.tag.back:SetVertexColor(0.07, 0.05, 0.035, 0.92)
    C.Paint(o.tag.text, "title")
    local l, t = Rect(o)
    local right = l and l + o.tag:GetWidth() > C.Root():GetWidth()
    local side = right and "RIGHT" or "LEFT"
    o.tag:ClearAllPoints()
    if t and t < 22 then o.tag:SetPoint("TOP" .. side, o, "BOTTOM" .. side, 0, -1)
    else o.tag:SetPoint("BOTTOM" .. side, o, "TOP" .. side, 0, 1) end
end

local function LookAll(self)
    for _, o in pairs(self.overlays) do Look(self, o) end
    if self.chat then Look(self, self.chat) end
end

local function Select(self, key)
    self.selected = key
    LookAll(self)
    self:Describe()
end

local PlaceOverlays

local function Resize(self, key, step)
    local o = key and self.overlays[key]
    if not (o and o:IsShown()) or o.fixed or self.drag or InCombatLockdown() then return end
    local l, t, r, b = Rect(o)
    if not l then return end
    C.SetPieceSize(key, C.PieceSize(key) + step * STEP, (l + r) / 2, (t + b) / 2)
    PlaceOverlays(self)
    MoveBy(self, key, 0, 0)
    Settle()
    PlaceOverlays(self)
    self:Describe()
end

local function Fit(self, key)
    PlaceOverlays(self)
    if key and self.overlays[key] and self.overlays[key]:IsShown() then
        MoveBy(self, key, 0, 0)
        PlaceOverlays(self)
    end
    Settle()
    self:Describe()
end

local function Reshape(self, field, way)
    local ab, key = Bars(), self.selected
    if not (ab and key) or self.drag or InCombatLockdown() then return end
    if field == "tall" then ab:SetShape(key, "tall", not ab.Shape(key).tall) else ab:StepShape(key, field, way) end
    Fit(self, key)
end

local function SwitchBar(self, bar)
    local ab = Bars()
    if not ab or self.drag or InCombatLockdown() then return end
    local on = bar.locked or not ab.Shape(bar.key).on
    if not bar.locked then ab:SetShape(bar.key, "on", on) end
    self.selected = on and bar.key or nil
    Fit(self, self.selected)
end

local function Home(self, key)
    if InCombatLockdown() then return end
    if Bars() then Bars():ResetShape(key) end
    C.SetPieceSize(key, 1)
    C.SetMove(key, 0, 0)
    Settle()
    PlaceOverlays(self)
    self:Describe()
end

local PAD_STEP = 4
local function MakeOverlay(self, def)
    local o = CreateFrame("Button", nil, self.screen)
    o.key, o.fixed = def.key, def.fixed
    Dress(self, o)
    o:EnableMouse(true)
    o:SetScript("OnEnter", function() o.hover = true; Look(self, o) end)
    o:SetScript("OnLeave", function() o.hover = nil; Look(self, o) end)
    o:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        Select(self, def.key)
        StartDrag(self, def.key)
    end)
    o:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            Select(self, def.key)
            Home(self, def.key)
        else
            StopDrag(self)
        end
    end)
    o.guarded = true
    o.padUse = function() o:GetScript("OnMouseUp")(o, "RightButton") end
    o.padGrab = function(dx, dy)
        if self.selected ~= def.key then Select(self, def.key) end
        if dx == 0 and dy == 0 then return end
        MoveBy(self, def.key, dx * PAD_STEP, -dy * PAD_STEP)
        Settle()
        PlaceOverlays(self)
        self:Describe()
    end
    o:EnableMouseWheel(true)
    o:SetScript("OnMouseWheel", function(_, way)
        if self.selected ~= def.key then Select(self, def.key) end
        Resize(self, def.key, way)
    end)
    return o
end

PlaceOverlays = function(self)
    local shown = {}
    for _, name in ipairs({ "PadAlert", "BossTimeline", "DamageMeter" }) do
        if Mod(name) then Mod(name):Frame() end
    end
    for _, def in ipairs(PIECES) do
        local g = C.PieceGroup(def.key)
        local x, y, w, h
        if g and InScene(def.key) then x, y, w, h = PieceBox(def, g) end
        local o = self.overlays[def.key]
        if x then
            if not o then
                o = MakeOverlay(self, def)
                self.overlays[def.key] = o
            end
            local W, H = math.max(w, MIN_W), math.max(h, MIN_H)
            o:ClearAllPoints()
            o:SetPoint("TOPLEFT", g, "TOPLEFT", x - (W - w) / 2, -(y - (H - h) / 2))
            o:SetSize(W, H)
            o.name = type(def.label) == "function" and def.label() or def.label
            o.text:SetText(o.name)
            o.quiet = Quiet(def)
            o.area = W * H
            o:Show()
            shown[#shown + 1] = o
        elseif o then
            o:Hide()
            o.hover = nil
            if self.selected == def.key then self.selected = nil end
        end
    end
    table.sort(shown, function(a, b) return a.area > b.area end)
    for i, o in ipairs(shown) do o:SetFrameLevel(self.screen:GetFrameLevel() + 2 + i) end
    LookAll(self)
end

local function BringBack(self)
    for _, def in ipairs(PIECES) do
        local o = self.overlays[def.key]
        local x, y = C.Move(def.key)
        if o and o:IsShown() and (x ~= 0 or y ~= 0 or C.PieceSize(def.key) ~= 1) then MoveBy(self, def.key, 0, 0) end
    end
end

local function Glass()
    local g = Mod("Chat") and ns.Chat
    local core = g and g[1]
    local ui = core and core.db and core:GetModule("UIManager", true)
    if ui and ui.moverFrame then return core, g[2], ui end
end
local function ChatMover(self, on)
    local core, K, ui = Glass()
    if not core then return end
    pcall(function()
        core:Dispatch(on and K.ACTIONS.UnlockMover() or K.ACTIONS.LockMover())
        if on and ui.moverDialog then ui.moverDialog:Hide() end
    end)
    local mover = ui.moverFrame
    if not self.chat then
        local o = CreateFrame("Frame", nil, mover)
        o:SetAllPoints(mover)
        o.key, o.name = "chat", "Chat"
        Dress(self, o)
        o.tag:SetFrameLevel(o:GetFrameLevel() + 4)
        mover:HookScript("OnEnter", function() o.hover = true; Look(self, o) end)
        mover:HookScript("OnLeave", function() o.hover = nil; Look(self, o) end)
        self.chat = o
    end
    if mover.bg then mover.bg:SetAlpha(0) end
    Look(self, self.chat)
end
local function ChatSpot()
    local core = Glass()
    local at = core and core.db.profile.positionAnchor
    return at and { point = at.point, xOfs = at.xOfs, yOfs = at.yOfs }
end
local function PlaceChat(at)
    local core, K = Glass()
    if not (core and at) then return end
    pcall(function()
        core:Dispatch(K.ACTIONS.SaveFramePosition({ point = at.point, xOfs = at.xOfs, yOfs = at.yOfs }))
        core:Dispatch(K.ACTIONS.UpdateConfig("framePosition"))
    end)
end

local SCENES = { "off", "party", "boss", "raid", "arena", "all" }

local function Badge(on)
    local test = Mod("TestMode")
    if test and test.badge then test.badge:SetShown(on and test.scene and true or false) end
end

local function ShowScene(self, scene)
    local test = Mod("TestMode")
    if not test or self.drag then return end
    test:SetScene(scene)
    Badge(false)
    PlaceOverlays(self)
    BringBack(self)
    self:Describe()
end

local function Grid(self)
    local root, g, n = C.Root(), self.grid, 0
    g:SetShown(self.db.profile.grid and true or false)
    if not self.db.profile.grid then return end
    local w, h = root:GetWidth(), root:GetHeight()
    local c = C.Color("title")
    local function Line(vertical, at, middle)
        n = n + 1
        local t = g.lines[n]
        if not t then
            t = g:CreateTexture(nil, "BACKGROUND")
            t:SetTexture(WHITE)
            g.lines[n] = t
        end
        t:ClearAllPoints()
        if vertical then
            t:SetSize(1, h)
            t:SetPoint("TOP", g, "TOPLEFT", at, 0)
        else
            t:SetSize(w, 1)
            t:SetPoint("LEFT", g, "TOPLEFT", 0, -at)
        end
        t:SetVertexColor(c[1], c[2], c[3], middle and 0.55 or 0.16)
        t:Show()
    end
    for i = -math.floor(w / GRID / 2), math.floor(w / GRID / 2) do Line(true, w / 2 + i * GRID, i == 0) end
    for i = -math.floor(h / GRID / 2), math.floor(h / GRID / 2) do Line(false, h / 2 + i * GRID, i == 0) end
    for i = n + 1, #g.lines do g.lines[i]:Hide() end
end

local function Advice(self)
    local now, changed = C.Layout(), false
    for key in pairs(C.PIECES) do
        local x, y = C.Move(key)
        if x ~= 0 or y ~= 0 or C.PieceSize(key) ~= 1 then changed = true break end
    end
    changed = changed or Bars() and next(Bars():Shapes()) ~= nil or false
    local name = C.LAYOUT_NAMES[now]
    if changed then return ("This is no longer the %s design. Reset all brings it back."):format(name) end
    return C.Like() and "" or ("You can move everything, but then you leave the %s design. Reset all brings it back."):format(name)
end

local CARD_W, CARD_H = 272, 146
local SHAPE_H, SHAPE_ROW, BAND = 132, 32, 36
local function Shared(x, y, l, t, r, b)
    return math.max(0, math.min(x + CARD_W, r) - math.max(x, l)) * math.max(0, math.min(y + CARD_H, b) - math.max(y, t))
end

local function PlaceCard(self, o)
    local card, root = self.card, C.Root()
    CARD_H = card:GetHeight()
    local l, t, r, b = Rect(o)
    if not l then return end
    local W, H = root:GetWidth(), root:GetHeight()
    local bl, bt, br, bb = Rect(self.panel)
    if bl then bb = bb + (self.panel.band:IsShown() and BAND or 0) + 24 end
    local gap = 26
    local cx, cy = (l + r - CARD_W) / 2, (t + b - CARD_H) / 2
    local near = self.drag and self.drag.near
    if not near then
        near = {}
        for _, other in pairs(self.overlays) do
            if other ~= o and other:IsShown() then
                local ol, ot, oR, ob = Rect(other)
                if ol then near[#near + 1] = { ol, ot, oR, ob, other.quiet and 0.2 or 1 } end
            end
        end
        if self.drag then self.drag.near = near end
    end
    local best, least, side
    for i, at in ipairs({ { cx, t - gap - CARD_H }, { cx, b + gap }, { l - gap - CARD_W, cy }, { r + gap, cy } }) do
        local x = math.max(6, math.min(W - CARD_W - 6, at[1]))
        local y = math.max(6, math.min(H - CARD_H - 6, at[2]))
        local cost = Shared(x, y, l, t, r, b) * 20 + (bl and Shared(x, y, bl, bt, br, bb) * 20 or 0)
        if self.drag and card.side ~= i then cost = cost + 20000 end
        for _, n in ipairs(near) do cost = cost + Shared(x, y, n[1], n[2], n[3], n[4]) * n[5] end
        if not least or cost < least then best, least, side = { x, y }, cost, i end
    end
    card.side = side
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", root, "TOPLEFT", best[1], -best[2])
end

M.Describe = function(self)
    local p = self.panel
    if not p then return end
    local o = self.selected and self.overlays[self.selected]
    self.card:SetShown(o and true or false)
    if o then
        local x, y = C.Move(self.selected)
        local size = C.PieceSize(self.selected)
        p.title:SetText(o.name)
        p.info:SetText((x ~= 0 or y ~= 0 or size ~= 1) and "changed" or "in its place")
        for box, v in pairs({ [p.x] = x, [p.y] = -y }) do
            if not box:HasFocus() then box:SetText(("%g"):format(v)) end
        end
        p.size:SetText(o.fixed and "-" or ("%d%%"):format(size * 100 + 0.5))
        for _, b in ipairs({ p.less, p.more }) do
            b:SetEnabled(not o.fixed)
            b:SetAlpha(o.fixed and 0.4 or 1)
        end
        local ab = Bars()
        local s = ab and ab.Shape(self.selected)
        p.shape:SetShown(s ~= nil)
        self.card:SetHeight(146 + (s and SHAPE_H or 0))
        if s then
            p.n:SetText(s.n)
            p.rows:SetText(s.lines)
            p.gap:SetText(s.gap)
            p.rows.label:SetText(s.tall and "Columns" or "Rows")
            p.way.label:SetText(s.tall and "Vertical" or "Horizontal")
            for _, b in ipairs(p.n.steps) do
                b:SetEnabled(not s.fixed)
                b:SetAlpha(s.fixed and 0.4 or 1)
            end
            if size == 1 and x == 0 and y == 0 and ab:Reshaped(self.selected) then p.info:SetText("changed") end
        end
        PlaceCard(self, o)
    end
    if not self.drag then self:Chips() end
    local advice = Advice(self)
    p.advice:SetText(advice)
    p.hint:SetShown(advice == "")
    for scene, tab in pairs(p.tabs) do
        local on = scene == Scene()
        C.Paint(tab.text, (on or tab.hover) and "title" or "sub")
        tab.line:SetShown(on)
    end
    p.lines.label:SetText(self.db.profile.lines ~= false and "Hide lines" or "Show lines")
    p.gridButton.label:SetText(self.db.profile.grid and "Hide grid" or "Show grid")
end

M.Chips = function(self)
    local ab, band = Bars(), self.panel.band
    local list = ab and C.FreeBars() and ab:Bars() or {}
    band:SetShown(#list > 0)
    self.panel.strip:SetPoint("TOP", self.panel, "BOTTOM", 0, #list > 0 and -BAND or 0)
    local x = 104
    for i, bar in ipairs(list) do
        local chip = band.chips[i] or band.Chip(i)
        local wide = #bar.name > 1
        chip.bar = bar
        chip.text:SetText(bar.name)
        chip:SetSize(wide and (chip.text:GetStringWidth() or 40) + 22 or 28, 24)
        chip:ClearAllPoints()
        chip:SetPoint("LEFT", band, "LEFT", x, 0)
        x = x + chip:GetWidth() + 5
        local c = C.Color(bar.on and "title" or "sub")
        local picked = self.selected == bar.key
        chip.rim:SetVertexColor(c[1], c[2], c[3], picked and 1 or bar.on and 0.7 or 0.25)
        chip.back:SetVertexColor(0.045, 0.04, 0.035, bar.on and 1 or 0.6)
        C.Paint(chip.text, (bar.on or chip.hover) and "title" or "sub")
        chip.text:SetAlpha((bar.on or chip.hover) and 1 or 0.6)
        chip:Show()
    end
    for i = #list + 1, #band.chips do band.chips[i]:Hide() end
    band.tip:ClearAllPoints()
    band.tip:SetPoint("LEFT", band, "LEFT", x + 8, 0)
    band:SetSize(x + 8 + (band.tip:GetStringWidth() or 200) + 16, BAND)
end

local TABS = { off = 52, party = 58, boss = 104, raid = 52, arena = 60, all = 94 }
local function BuildPanel(self)
    local Button = ns:GetModule("Options").ActionButton
    local p = CreateFrame("Frame", "GonkastUIEditModePanel", self.screen)
    self.panel = p
    p:SetFrameLevel(self.screen:GetFrameLevel() + 80)
    C.Plate(p)
    C.SizePlate(p, 1)
    p:EnableMouse(true)
    p:SetMovable(true)
    p:SetClampedToScreen(true)
    C.Draggable(p, p)
    local function Text(parent, size, role)
        local fs = parent:CreateFontString(nil, "OVERLAY")
        C.StyleText(fs, size)
        C.Paint(fs, role)
        return fs
    end
    local title = Text(p, C.TEXT.title, "title")
    title:SetPoint("LEFT", p, "LEFT", 20, 0)
    title:SetText("Edit Mode")
    local x = 122
    p.tabs = {}
    local test = Mod("TestMode")
    for _, scene in ipairs(test and SCENES or {}) do
        local tab = CreateFrame("Button", nil, p)
        tab:SetSize(TABS[scene], 30)
        tab:SetPoint("LEFT", p, "LEFT", x, 0)
        x = x + TABS[scene]
        tab.text = Text(tab, C.TEXT.head, "sub")
        tab.text:SetPoint("CENTER")
        tab.text:SetText(scene == "off" and "Solo" or test.SCENE_NAMES[scene])
        tab.line = tab:CreateTexture(nil, "ARTWORK")
        tab.line:SetTexture(WHITE)
        local c = C.Color("title")
        tab.line:SetVertexColor(c[1], c[2], c[3], 1)
        tab.line:SetSize(TABS[scene] - 14, 2)
        tab.line:SetPoint("BOTTOM", tab, "BOTTOM", 0, 2)
        tab:SetScript("OnEnter", function() tab.hover = true; self:Describe() end)
        tab:SetScript("OnLeave", function() tab.hover = nil; self:Describe() end)
        tab:SetScript("OnClick", function() ShowScene(self, scene) end)
        p.tabs[scene] = tab
    end
    x = x + 12
    for _, b in ipairs({
        { "Hide lines", 104, function() self.db.profile.lines = self.db.profile.lines == false; LookAll(self); self:Describe() end, "lines" },
        { "Show grid", 100, function() self.db.profile.grid = not self.db.profile.grid; Grid(self); self:Describe() end, "gridButton" },
        { "Undo", 74, function() self:Undo() end },
        { "Reset all", 96, function() self:ResetAll() end },
        { "Done", 78, function() self:Close() end, "done" },
    }) do
        local btn = Button(p, b[1], b[4] == "done", b[2])
        btn:SetPoint("LEFT", p, "LEFT", x, 0)
        btn:SetScript("OnClick", b[3])
        if b[4] then p[b[4]] = btn end
        x = x + b[2] + 6
    end
    p:SetSize(x + 12, 50)
    p:SetPoint("TOP", self.screen, "TOP", 0, -196)
    p.hint, p.advice = Text(p, C.TEXT.body, "sub"), Text(p, C.TEXT.body, "text")
    local strip = p:CreateTexture(nil, "BACKGROUND")
    strip:SetTexture(WHITE)
    strip:SetVertexColor(0.07, 0.05, 0.035, 0.85)
    strip:SetPoint("TOP", p, "BOTTOM", 0, 0)
    strip:SetSize(x - 20, 24)
    p.strip = strip
    local band = CreateFrame("Frame", nil, p)
    band:SetPoint("TOP", p, "BOTTOM", 0, 0)
    band:SetSize(400, BAND)
    band:EnableMouse(true)
    band.back = band:CreateTexture(nil, "BACKGROUND")
    band.back:SetTexture(WHITE)
    band.back:SetAllPoints(band)
    band.back:SetVertexColor(0.07, 0.05, 0.035, 0.92)
    band.title, band.tip = Text(band, C.TEXT.body, "title"), Text(band, C.TEXT.small, "sub")
    band.title:SetPoint("LEFT", band, "LEFT", 16, 0)
    band.title:SetText("Action bars")
    band.tip:SetText("Click to add a bar or take it away")
    band.chips = {}
    band.Chip = function(i)
        local chip = CreateFrame("Button", nil, band)
        chip.rim, chip.back = chip:CreateTexture(nil, "BACKGROUND", nil, 1), chip:CreateTexture(nil, "BACKGROUND", nil, 2)
        chip.rim:SetTexture(WHITE)
        chip.rim:SetAllPoints(chip)
        chip.back:SetTexture(WHITE)
        chip.back:SetPoint("TOPLEFT", 1, -1)
        chip.back:SetPoint("BOTTOMRIGHT", -1, 1)
        chip.text = Text(chip, C.TEXT.body, "title")
        chip.text:SetPoint("CENTER")
        chip:SetScript("OnEnter", function() chip.hover = true; self:Chips() end)
        chip:SetScript("OnLeave", function() chip.hover = nil; self:Chips() end)
        chip:SetScript("OnClick", function() SwitchBar(self, chip.bar) end)
        band.chips[i] = chip
        return chip
    end
    p.band = band
    p.hint:SetPoint("CENTER", strip, "CENTER", 0, 0)
    p.advice:SetPoint("CENTER", strip, "CENTER", 0, 0)
    p.hint:SetText("Drag to move, with Shift no snapping. Mouse wheel: size. Arrows: 1 px, with Shift 10. Right-click: back to its place.")
    p.advice:SetTextColor(1, 0.58, 0.3)

    local card = CreateFrame("Frame", nil, self.screen)
    self.card = card
    card:SetFrameLevel(self.screen:GetFrameLevel() + 76)
    card:SetSize(CARD_W, CARD_H)
    C.Plate(card)
    C.SizePlate(card, 1)
    card:EnableMouse(true)
    card:Hide()
    p.title, p.info = Text(card, C.TEXT.head, "title"), Text(card, C.TEXT.small, "sub")
    p.info:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, -17)
    p.title:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -14)
    p.title:SetPoint("RIGHT", p.info, "LEFT", -6, 0)
    p.title:SetJustifyH("LEFT")
    p.title:SetWordWrap(false)
    for i, name in ipairs({ "x", "y" }) do
        local label = Text(card, C.TEXT.body, "sub")
        label:SetPoint("LEFT", card, "TOPLEFT", 16 + (i - 1) * 122, -50)
        label:SetText(name:upper())
        local box = CreateFrame("Frame", nil, card)
        box:SetSize(94, 24)
        box:SetPoint("LEFT", label, "LEFT", 18, 0)
        local rim, back = box:CreateTexture(nil, "BACKGROUND", nil, 0), box:CreateTexture(nil, "BACKGROUND", nil, 1)
        rim:SetTexture(WHITE)
        rim:SetAllPoints(box)
        rim:SetVertexColor(0.36, 0.28, 0.2, 1)
        back:SetTexture(WHITE)
        back:SetPoint("TOPLEFT", 1, -1)
        back:SetPoint("BOTTOMRIGHT", -1, 1)
        back:SetVertexColor(0.045, 0.04, 0.035, 1)
        local edit = CreateFrame("EditBox", nil, box)
        edit:SetPoint("TOPLEFT", box, "TOPLEFT", 8, 0)
        edit:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -8, 0)
        edit:SetAutoFocus(false)
        edit:SetMaxLetters(7)
        C.StyleText(edit, C.TEXT.body)
        C.Paint(edit, "text")
        edit.frame = box
        edit:SetScript("OnEnterPressed", function()
            local v = tonumber(edit:GetText())
            edit:ClearFocus()
            if v and self.selected and not InCombatLockdown() then
                local mx, my = C.Move(self.selected)
                local k = C.ParentSize(self.selected)
                MoveBy(self, self.selected, name == "x" and (v - mx) * k or 0, name == "y" and (-v - my) * k or 0)
                Settle()
            end
            self:Describe()
        end)
        edit:SetScript("OnEscapePressed", function() edit:ClearFocus() end)
        edit:SetScript("OnEditFocusLost", function() self:Describe() end)
        p[name] = edit
    end
    local label = Text(card, C.TEXT.body, "sub")
    label:SetPoint("LEFT", card, "TOPLEFT", 16, -82)
    label:SetText("Size")
    p.size = Text(card, C.TEXT.body, "text")
    p.size:SetPoint("CENTER", card, "TOPLEFT", 172, -82)
    for i, b in ipairs({ { "less", "-", 124 }, { "more", "+", 220 } }) do
        local btn = Button(card, b[2], false, 44)
        btn:SetPoint("CENTER", card, "TOPLEFT", b[3], -82)
        btn:SetScript("OnClick", function() Resize(self, self.selected, i == 1 and -1 or 1) end)
        p[b[1]] = btn
    end
    local shape = CreateFrame("Frame", nil, card)
    p.shape = shape
    shape:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -98)
    shape:SetSize(CARD_W, SHAPE_H)
    for i, r in ipairs({ { "n", "Buttons" }, { "rows", "Rows", "lines" }, { "gap", "Space" } }) do
        local at = -16 - (i - 1) * SHAPE_ROW
        local value, name = Text(shape, C.TEXT.body, "text"), Text(shape, C.TEXT.body, "sub")
        name:SetPoint("LEFT", shape, "TOPLEFT", 16, at)
        name:SetText(r[2])
        value:SetPoint("CENTER", shape, "TOPLEFT", 172, at)
        value.label, value.steps = name, {}
        for way, x2 in pairs({ [-1] = 124, [1] = 220 }) do
            local btn = Button(shape, way < 0 and "-" or "+", false, 44)
            btn:SetPoint("CENTER", shape, "TOPLEFT", x2, at)
            btn:SetScript("OnClick", function() Reshape(self, r[3] or r[1], way) end)
            value.steps[#value.steps + 1] = btn
        end
        p[r[1]] = value
    end
    local turn = Text(shape, C.TEXT.body, "sub")
    turn:SetPoint("LEFT", shape, "TOPLEFT", 16, -16 - 3 * SHAPE_ROW)
    turn:SetText("Direction")
    p.way = Button(shape, "Horizontal", false, 140)
    p.way:SetPoint("CENTER", shape, "TOPLEFT", 172, -16 - 3 * SHAPE_ROW)
    p.way:SetScript("OnClick", function() Reshape(self, "tall") end)
    p.home = Button(card, "Back to its place", false, CARD_W - 32)
    p.home:SetPoint("BOTTOM", card, "BOTTOM", 0, 13)
    p.home:SetScript("OnClick", function() if self.selected then Home(self, self.selected) end end)
    return p
end

local KEYS = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, -1 }, DOWN = { 0, 1 } }

local function Build(self)
    if self.screen then return end
    local s = CreateFrame("Frame", nil, C.Root())
    s:SetAllPoints(C.Root())
    s:SetFrameStrata("DIALOG")
    s:Hide()
    self.screen, self.overlays = s, {}
    self.grid = CreateFrame("Frame", nil, s)
    self.grid:SetAllPoints(s)
    self.grid:SetFrameLevel(s:GetFrameLevel() + 1)
    self.grid.lines = {}
    local guides = CreateFrame("Frame", nil, s)
    guides:SetAllPoints(s)
    guides:SetFrameLevel(s:GetFrameLevel() + 70)
    local c = C.Color("title")
    for _, k in ipairs({ "guideX", "guideY" }) do
        local t = guides:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(c[1], c[2], c[3], 0.9)
        if k == "guideX" then t:SetWidth(1.5) else t:SetHeight(1.5) end
        t:Hide()
        self[k] = t
    end
    s:EnableKeyboard(true)
    s:SetScript("OnKeyDown", function(_, key)
        if InCombatLockdown() then return end
        local d = self.selected and KEYS[key]
        s:SetPropagateKeyboardInput(not (d or key == "ESCAPE"))
        if key == "ESCAPE" then
            self:Close()
        elseif d then
            local n = IsShiftKeyDown() and 10 or 1
            MoveBy(self, self.selected, d[1] * n, d[2] * n)
            Settle()
            self:Describe()
        end
    end)
    BuildPanel(self)
end

local function Snapshot()
    local t = {}
    for key in pairs(C.PIECES) do
        local x, y = C.Move(key)
        if x ~= 0 or y ~= 0 then t[key] = { x, y } end
    end
    return t
end

M.Open = function(self)
    if self.active then return end
    if InCombatLockdown() then ns:Print("Edit Mode is not available in combat.") return end
    Build(self)
    self.active = true
    local options, fd, test = ns:GetModule("Options", true), Mod("Fader"), Mod("TestMode")
    if options and options.frame then options.frame:Hide() end
    if fd then
        if test and test.scene then self.prevForced, test.prevForced = test.prevForced, true
        else self.prevForced = fd.forced end
        fd.forced = true
    end
    self.hadScene = test and test.scene ~= nil
    self.before, self.chatBefore, self.sizesBefore = Snapshot(), ChatSpot(), C.PieceSizes()
    self.shapesBefore = Bars() and Bars():Shapes()
    if Bars() then Bars():Reveal(true) end
    self.selected = nil
    if Mod("PlateHUD") then Mod("PlateHUD"):Check() end
    PlaceOverlays(self)
    self.screen:Show()
    BringBack(self)
    Grid(self)
    Badge(false)
    ChatMover(self, true)
    self:Describe()
    if ns.Pad then
        self.panel.padWhen = function() return false end
        self.screen.padClose = function() self:Close() end
        ns.Pad.Window(self.panel)
        self.card.padWhen = self.panel.padWhen
        ns.Pad.Window(self.card)
        ns.Pad.Window(self.screen)
    end
end

M.Close = function(self, quiet)
    if not self.active then return end
    self.active = nil
    StopDrag(self)
    if Bars() then Bars():Reveal(false) end
    self.screen:Hide()
    ChatMover(self, false)
    local fd, test = Mod("Fader"), Mod("TestMode")
    if test and test.scene then
        test.prevForced = self.prevForced
        if not (quiet or self.hadScene) then test:Stop() end
    end
    if fd and not (test and test.scene) then fd.forced = self.prevForced end
    Badge(true)
    self.prevForced = nil
end

M.Toggle = function(self) if self.active then self:Close() else self:Open() end end

local function Restore(self, moves, sizes, shapes)
    if Bars() and shapes then Bars():Shapes(shapes) end
    C.PieceSizes(sizes)
    for key in pairs(C.PIECES) do
        local m = moves[key]
        C.SetMove(key, m and m[1] or 0, m and m[2] or 0)
    end
    Settle()
    if self.active then PlaceOverlays(self) end
    self:Describe()
end

M.Undo = function(self)
    Restore(self, self.before or {}, self.sizesBefore or {}, self.shapesBefore)
    PlaceChat(self.chatBefore)
end

M.ResetAll = function(self)
    if InCombatLockdown() then ns:Print("Edit Mode is not available in combat.") return end
    Restore(self, {}, {}, {})
    local core = Glass()
    if core then
        PlaceChat(core.defaults.profile.positionAnchor)
        Mod("Chat"):Settle()
    end
    ns:Print("Edit Mode: every piece is back in its place and size.")
end

M.Refresh = function(self) self:Describe() end

M.OnEnable = function(self)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:SetScript("OnEvent", function()
        if not self.active then return end
        self:Close(true)
        ns:Print("Combat started: Edit Mode is closed. Your changes are saved.")
    end)
end
