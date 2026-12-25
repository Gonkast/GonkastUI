local _, ns = ...

local M = ns:NewModule("EditMode")
M.label = "Edit Mode (move and resize the pieces of the HUD)"
M.defaults = { profile = {} }

local C = ns.Canvas
local WHITE = "Interface\\Buttons\\WHITE8X8"
local SNAP = 8
local MIN_W, MIN_H = 60, 22
local STEP = 0.05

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
    { key = "bars", label = "Action bars", frames = Named("GonkastUIActionBar", "GonkastUIActionBar2", "GonkastUIPetBar", "GonkastUIStanceBar") },
    { key = "pet", label = "Pet", frames = Named("GonkastUIPetFrame") },
    { key = "extra", label = "Extra button", frames = function()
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
        return { x = x, y = y - 18, w = x2 + e.w - x, h = 18 + 4 * uf.RAID_STEP + e.h }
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
    { key = "minimap", label = "Minimap and menu", box = function()
        if not (Mod("Minimap") or Mod("MicroMenu")) then return end
        local a, b, c = C.Get("minimap-ring"), C.Get("micro-character"), C.Get("info-fps")
        local m = C.Get("micro-menu")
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
    local dx, dy = cx - d.cx, d.cy - cy
    if not d.moving and math.abs(dx) < 3 and math.abs(dy) < 3 then return end
    d.moving = true
    local gx, gy
    if not IsShiftKeyDown() then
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
    self.drag = d
    self.screen:SetScript("OnUpdate", function() Drag(self) end)
end

local function Settle()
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

local function Edge(f, r, g, b, a)
    if not f.edges then
        f.edges = {}
        for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
            local t = f:CreateTexture(nil, "BORDER")
            t:SetTexture(WHITE)
            t:SetPoint(p[1]); t:SetPoint(p[2])
            if i <= 2 then t:SetHeight(1.5) else t:SetWidth(1.5) end
            f.edges[i] = t
        end
    end
    for _, t in ipairs(f.edges) do t:SetVertexColor(r, g, b, a) end
end

local function Look(self, o)
    local c = C.Color("title")
    local on, hot = self.selected == o.key, o.hover
    Edge(o, c[1], c[2], c[3], on and 1 or hot and 0.85 or 0.5)
    o.fill:SetVertexColor(c[1] * 0.16, c[2] * 0.16, c[3] * 0.16, on and 0.6 or hot and 0.5 or 0.35)
    C.Paint(o.text, (on or hot) and "title" or "text")
end

local function Select(self, key)
    self.selected = key
    for _, o in pairs(self.overlays) do Look(self, o) end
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

local PAD_STEP = 4
local function MakeOverlay(self, def)
    local o = CreateFrame("Button", nil, self.screen)
    o.key, o.fixed = def.key, def.fixed
    o.fill = o:CreateTexture(nil, "BACKGROUND")
    o.fill:SetTexture(WHITE)
    o.fill:SetAllPoints(o)
    o.text = o:CreateFontString(nil, "OVERLAY")
    C.StyleText(o.text, C.TEXT.body)
    o.text:SetPoint("LEFT", o, "LEFT", 2, 0)
    o.text:SetPoint("RIGHT", o, "RIGHT", -2, 0)
    o.text:SetJustifyH("CENTER")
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
            C.SetPieceSize(def.key, 1)
            C.SetMove(def.key, 0, 0)
            Settle()
            PlaceOverlays(self)
            self:Describe()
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
    if Mod("PadAlert") then Mod("PadAlert"):Frame() end
    for _, def in ipairs(PIECES) do
        local g = C.PieceGroup(def.key)
        local x, y, w, h
        if g then x, y, w, h = PieceBox(def, g) end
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
            o.area = W * H
            o:Show()
            shown[#shown + 1] = o
        elseif o then
            o:Hide()
        end
    end
    table.sort(shown, function(a, b) return a.area > b.area end)
    for i, o in ipairs(shown) do o:SetFrameLevel(self.screen:GetFrameLevel() + 2 + i * 2) end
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
local function ChatMover(on)
    local core, K, ui = Glass()
    if not core then return end
    pcall(function()
        core:Dispatch(on and K.ACTIONS.UnlockMover() or K.ACTIONS.LockMover())
        if on and ui.moverDialog then ui.moverDialog:Hide() end
    end)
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

local SCENES = { "off", "party", "boss", "raid", "arena" }

local function NextScene(self)
    local test = Mod("TestMode")
    if not test then return end
    local now = test.scene or "off"
    for i, s in ipairs(SCENES) do
        if s == now then now = SCENES[i % #SCENES + 1] break end
    end
    test:SetScene(now)
    self:Describe()
end

local FREE = { classic = true, corners = true }
local function Advice()
    local now, changed = C.Layout(), false
    for key in pairs(C.PIECES) do
        local x, y = C.Move(key)
        if x ~= 0 or y ~= 0 or C.PieceSize(key) ~= 1 then changed = true break end
    end
    local name = C.LAYOUT_NAMES[now]
    if FREE[now] then
        return changed and ("You are leaving the %s design. Reset all brings it back."):format(name) or ""
    end
    return (changed and "You are leaving the %s design. " or "%s is designed as one block. "):format(name)
        .. "Move and resize only in Classic or Corners."
end

M.Describe = function(self)
    local p = self.panel
    if not p then return end
    local o = self.selected and self.overlays[self.selected]
    if o then
        local x, y = C.Move(self.selected)
        p.info:SetText((x == 0 and y == 0) and o.name .. ": in its place"
            or ("%s: %+g, %+g"):format(o.name, x, -y))
    else
        p.info:SetText("Nothing selected")
    end
    p.advice:SetText((Advice()))
    local free = o and not o.fixed
    p.size:SetText(o and o.fixed and "This piece keeps its size" or o and ("Size: %d%%"):format(C.PieceSize(self.selected) * 100 + 0.5) or "Size")
    for _, b in ipairs({ p.less, p.more }) do
        b:SetEnabled(free or false)
        b:SetAlpha(free and 1 or 0.4)
    end
    if p.preview then
        local test = Mod("TestMode")
        p.preview.label:SetText("Preview: " .. (test and test.SCENE_NAMES[test.scene or "off"] or "Off"))
    end
end

local PANEL_W, BUTTON_W = 690, 152
local function BuildPanel(self)
    local p = CreateFrame("Frame", "GonkastUIEditModePanel", self.screen)
    self.panel = p
    p:SetSize(PANEL_W, 216)
    p:SetPoint("CENTER", self.screen, "CENTER", 0, 230)
    p:SetFrameLevel(self.screen:GetFrameLevel() + 80)
    C.Plate(p)
    C.SizePlate(p, 1)
    p:EnableMouse(true)
    p:SetMovable(true)
    p:SetClampedToScreen(true)
    C.Draggable(p, p)
    local function Line(size, role, y)
        local fs = p:CreateFontString(nil, "OVERLAY")
        C.StyleText(fs, size)
        C.Paint(fs, role)
        fs:SetPoint("TOP", p, "TOP", 0, y)
        return fs
    end
    Line(C.TEXT.title, "title", -14):SetText("EDIT MODE")
    Line(C.TEXT.body, "text", -37):SetText("Drag to move, mouse wheel to resize. Right click: back to its place and size.")
    Line(C.TEXT.body, "sub", -56):SetText("Arrow keys: 1 px, with Shift 10. Shift while dragging: no snapping.")
    p.info = Line(C.TEXT.body, "title", -80)
    p.size = Line(C.TEXT.body, "text", -112)
    p.advice = Line(C.TEXT.body, "text", -144)
    p.advice:SetTextColor(1, 0.58, 0.3)

    local Button = ns:GetModule("Options").ActionButton
    for i, b in ipairs({ { "less", "-" }, { "more", "+" } }) do
        local btn = Button(p, b[2], false, 64)
        btn:SetPoint("CENTER", p, "TOP", i == 1 and -92 or 92, -118)
        btn:SetScript("OnClick", function() Resize(self, self.selected, i == 1 and -1 or 1) end)
        p[b[1]] = btn
    end
    local list = {
        { "Preview: Off", function() NextScene(self) end, "preview" },
        { "Undo changes", function() self:Undo() end },
        { "Reset all", function() self:ResetAll() end },
        { "Done", function() self:Close() end, "done" },
    }
    if not Mod("TestMode") then table.remove(list, 1) end
    local x = (PANEL_W - #list * (BUTTON_W + 10) + 10) / 2
    for i, b in ipairs(list) do
        local btn = Button(p, b[1], b[3] == "done", BUTTON_W)
        btn:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", x + (i - 1) * (BUTTON_W + 10), 18)
        btn:SetScript("OnClick", b[2])
        if b[3] then p[b[3]] = btn end
    end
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
    self.selected = nil
    if Mod("PlateHUD") then Mod("PlateHUD"):Check() end
    PlaceOverlays(self)
    self.screen:Show()
    BringBack(self)
    for _, o in pairs(self.overlays) do Look(self, o) end
    ChatMover(true)
    self:Describe()
    if ns.Pad then
        self.panel.padWhen = function() return false end
        self.screen.padClose = function() self:Close() end
        ns.Pad.Window(self.panel)
        ns.Pad.Window(self.screen)
    end
end

M.Close = function(self, quiet)
    if not self.active then return end
    self.active = nil
    StopDrag(self)
    self.screen:Hide()
    ChatMover(false)
    local fd, test = Mod("Fader"), Mod("TestMode")
    if test and test.scene then
        test.prevForced = self.prevForced
        if not (quiet or self.hadScene) then test:Stop() end
    end
    if fd and not (test and test.scene) then fd.forced = self.prevForced end
    self.prevForced = nil
end

M.Toggle = function(self) if self.active then self:Close() else self:Open() end end

local function Restore(self, moves, sizes)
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
    Restore(self, self.before or {}, self.sizesBefore or {})
    PlaceChat(self.chatBefore)
end

M.ResetAll = function(self)
    if InCombatLockdown() then ns:Print("Edit Mode is not available in combat.") return end
    Restore(self, {}, {})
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
