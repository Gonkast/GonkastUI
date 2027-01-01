local _, ns = ...

local M = ns:GetModule("EditMode")
local C, P, Kit = ns.Canvas, ns.Panel, M.Kit
local Mod, Bars, Scene, Rect, PieceBox = Kit.Mod, Kit.Bars, Kit.Scene, Kit.Rect, Kit.PieceBox
local PIECES, BY = Kit.PIECES, Kit.BY

local WHITE = "Interface\\Buttons\\WHITE8X8"
local SNAP, STEP, MOST_PAST = 7, 0.05, 40
local MIN_W, MIN_H, OUT = 60, 22, 8
local GOLD, SOFT = { 1, 0.82, 0 }, { 0.553, 0.478, 0.4 }
local TEXT, CALM, BRIGHT = 15, 0.28, 0.5
local PW, PH, CARD_W = 1220, 112, 330

local function Round(v) return math.floor(v * 2 + 0.5) / 2 end

local function Follows(key, set)
    while key do
        if set[key] then return true end
        key = C.PieceParent(key)
    end
    return false
end

local function Roots(set)
    local list = {}
    for key in pairs(set) do
        local up = C.PieceParent(key)
        if not (up and Follows(up, set)) then list[#list + 1] = key end
    end
    table.sort(list)
    return list
end

local function Bounds(self, set)
    local x0, y0, x1, y1
    for k, o in pairs(self.overlays) do
        if o:IsShown() and Follows(k, set) then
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

local function MoveBy(self, set, dx, dy)
    C.LandPieces()
    local x0, y0, x1, y1 = Bounds(self, set)
    if not x0 then return end
    local root = C.Root()
    dx, dy = Inside(dx, x0, x1, root:GetWidth()), Inside(dy, y0, y1, root:GetHeight())
    for _, key in ipairs(Roots(set)) do
        local x, y = C.Move(key)
        local k = C.ParentSize(key)
        C.SetMove(key, Round(x + dx / k), Round(y + dy / k), true)
    end
    C.ApplyMoves()
end

local function Settle()
    if Bars() then Bars():FlyOut() end
    local uf, tr, test = Mod("UnitFrames"), Mod("Tracker"), Mod("TestMode")
    if uf then uf.LayoutRaid(uf) end
    if tr then tr:Refresh() end
    if test and test.scene then test:Update() end
end

local function Glass()
    local g = Mod("Chat") and ns.Chat
    local core = g and g[1]
    local ui = core and core.db and core:GetModule("UIManager", true)
    if ui and ui.moverFrame then return core, g[2], ui end
end
local function ChatSpot()
    local core = Glass()
    local at = core and core.db.profile.positionAnchor
    return at and { point = at.point, xOfs = at.xOfs, yOfs = at.yOfs }
end
local function PlaceChat(at)
    local core, K = Glass()
    local now = ChatSpot()
    if not (core and at) or now and now.point == at.point and now.xOfs == at.xOfs and now.yOfs == at.yOfs then return end
    pcall(function()
        core:Dispatch(K.ACTIONS.SaveFramePosition({ point = at.point, xOfs = at.xOfs, yOfs = at.yOfs }))
        core:Dispatch(K.ACTIONS.UpdateConfig("framePosition"))
    end)
end

local function State()
    local s = M.State()
    s.chat = ChatSpot()
    return s
end

local function Remember(self, tag)
    if not self.active then return end
    local now = GetTime()
    self.said = nil
    if tag and tag == self.tag and now - self.tagAt < 1.2 then
        self.tagAt = now
        return
    end
    self.tag, self.tagAt = tag, now
    self.past[#self.past + 1] = State()
    if #self.past > MOST_PAST then table.remove(self.past, 1) end
    wipe(self.ahead)
end

local PlaceOverlays

local function Moved(self, fn)
    C.GlidePieces(function()
        fn()
        Settle()
    end, function()
        if not self.active then return end
        PlaceOverlays(self)
        self:Describe()
    end)
    if not self.active then return end
    PlaceOverlays(self)
    self:Describe()
end

local function Locked()
    if not InCombatLockdown() then return false end
    ns:Print("Edit Mode is not available in combat.")
    return true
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
    local root = C.Root()
    local k = root:GetEffectiveScale()
    return x / k - root:GetLeft(), root:GetTop() - y / k
end

local function Drag(self)
    local d = self.drag
    if not d then return end
    local cx, cy = Cursor()
    local free = IsShiftKeyDown()
    if cx == d.lastX and cy == d.lastY and free == d.free then return end
    d.lastX, d.lastY, d.free = cx, cy, free
    local dx, dy = cx - d.cx, cy - d.cy
    if not d.moving then
        if math.abs(dx) < 3 and math.abs(dy) < 3 then return end
        d.moving = true
        Remember(self)
    end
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
    for key, from in pairs(d.from) do
        C.SetMove(key, Round(from[1] + dx / from[3]), Round(from[2] + dy / from[3]), true)
    end
    C.ApplyMoves()
    Guide(self, gx, gy)
    self:Describe()
end

local function StartDrag(self, key)
    C.LandPieces()
    local o, set = self.overlays[key], self.picked
    local l, t, r, b = Rect(o)
    local x0, y0, x1, y1 = Bounds(self, set)
    if not (l and x0) then return end
    local cx, cy = Cursor()
    local root, p = C.Root(), self.db.profile
    local d = { key = key, cx = cx, cy = cy, l = l, t = t, r = r, b = b, x0 = x0, y0 = y0, x1 = x1, y1 = y1,
                from = {}, linesX = {}, linesY = {} }
    for _, k in ipairs(Roots(set)) do
        local x, y = C.Move(k)
        d.from[k] = { x, y, C.ParentSize(k) }
    end
    local w, h = root:GetWidth(), root:GetHeight()
    if p.snap ~= false then
        d.linesX[1], d.linesY[1] = w / 2, h / 2
        for k, other in pairs(self.overlays) do
            if other:IsShown() and not Follows(k, set) then
                local ol, ot, oR, ob = Rect(other)
                if ol then
                    for _, v in ipairs({ ol, (ol + oR) / 2, oR }) do d.linesX[#d.linesX + 1] = v end
                    for _, v in ipairs({ ot, (ot + ob) / 2, ob }) do d.linesY[#d.linesY + 1] = v end
                end
            end
        end
    end
    if p.grid then
        for i = 0, math.ceil(w / p.gridSize / 2) do
            for _, way in ipairs({ -1, 1 }) do
                d.linesX[#d.linesX + 1] = w / 2 + way * i * p.gridSize
                d.linesY[#d.linesY + 1] = h / 2 + way * i * p.gridSize
            end
        end
    end
    self.drag = d
    self.screen:SetScript("OnUpdate", function() Drag(self) end)
end

local function StopDrag(self)
    local d = self.drag
    self.screen:SetScript("OnUpdate", nil)
    Guide(self)
    self.drag = nil
    if d and d.moving then
        Settle()
        self:Describe()
    end
    return d and d.moving or false
end

local function Shine(o, v)
    o.blue:SetAlpha(math.min(1, v * 2.2))
    o.blue["22"]:SetAlpha(v)
end

local function Dress(self, o)
    o.blue = P.Nine(o, "boxBlue", 12, OUT, true, "BACKGROUND", 0)
    o.gold = P.Glowing(P.Nine(o, "boxGold", 20, OUT, true, "BACKGROUND", 1), 1, 8)
    o.light = CALM
    Shine(o, CALM)
    o.text = P.Text(o, TEXT, P.HIGH)
    o.text:SetPoint("LEFT", o, "LEFT", 2, 0)
    o.text:SetPoint("RIGHT", o, "RIGHT", -2, 0)
    o.text:SetJustifyH("CENTER")
    local tag = CreateFrame("Frame", nil, o)
    tag:SetFrameLevel(self.screen:GetFrameLevel() + 72)
    tag:SetHeight(26)
    P.Haze(tag, 20, 0.86)
    tag.text = P.Text(tag, TEXT, P.HIGH)
    tag.text:SetPoint("CENTER")
    tag:Hide()
    o.tag = tag
end

local function Lit(o, to)
    if o.light == to then return end
    local from = o.light
    o.light = to
    P.Tween(o.blue, 0.15, function(t) Shine(o, from + (to - from) * t) end)
end

local function Look(self, o)
    local on, hot = self.picked[o.key] and true or false, o.hover and not self.drag
    local pulled = on and self.drag and self.drag.moving and self.drag.key == o.key
    o.gold:SetShown(on)
    Lit(o, on and 0 or hot and BRIGHT or CALM)
    local sample = Kit.Sample(o, Scene() == "all" and o.quiet and true or false)
    o.text:SetShown(o.quiet and not sample and not pulled and true or false)
    local tag = pulled or hot and not on and not (o.quiet and not sample)
    if tag and not o.tag:IsShown() then P.Arrive(o.tag, 8) end
    o.tag:SetShown(tag and true or false)
    if not tag then return end
    if pulled then
        local x, y = C.Move(o.key)
        o.tag.text:SetText(("%+g, %+g"):format(x, 0 - y))
    else
        o.tag.text:SetText(o.name)
    end
    o.tag:SetWidth((o.tag.text:GetStringWidth() or 60) + 44)
    local l, t, r = Rect(o)
    local half, mid = o.tag:GetWidth() / 2, l and (l + r) / 2 or 0
    local dx = l and math.max(half, math.min(C.Root():GetWidth() - half, mid)) - mid or 0
    o.tag:ClearAllPoints()
    if t and t < 36 then o.tag:SetPoint("TOP", o, "BOTTOM", dx, -OUT - 2)
    else o.tag:SetPoint("BOTTOM", o, "TOP", dx, OUT + 2) end
end

local function LookAll(self)
    for _, o in pairs(self.overlays) do Look(self, o) end
    if self.chat then Look(self, self.chat) end
end

local function Choose(self, keys)
    local ghost = false
    for key in pairs(self.picked) do ghost = ghost or C.PieceSeen(key) == "never" end
    self.picked, self.list = {}, {}
    for _, key in ipairs(keys) do
        if not self.picked[key] then
            self.picked[key] = true
            self.list[#self.list + 1] = key
            ghost = ghost or C.PieceSeen(key) == "never"
        end
    end
    self.selected = #self.list == 1 and self.list[1] or nil
    if ghost then
        ns.Seen.Refresh()
        PlaceOverlays(self)
    end
    LookAll(self)
    self:Describe()
end

local function Toggle(self, key)
    local keys = {}
    for _, k in ipairs(self.list) do if k ~= key then keys[#keys + 1] = k end end
    if not self.picked[key] then keys[#keys + 1] = key end
    Choose(self, keys)
end

local function SetSize(self, key, size)
    local o = self.overlays[key]
    if not (o and o:IsShown()) or o.fixed or self.drag or InCombatLockdown() then return end
    C.LandPieces()
    local l, t, r, b = Rect(o)
    if not l then return end
    C.SetPieceSize(key, size, (l + r) / 2, (t + b) / 2)
    PlaceOverlays(self)
    MoveBy(self, { [key] = true }, 0, 0)
    Settle()
    PlaceOverlays(self)
    self:Describe()
end

local function Resize(self, key, way)
    if not key or self.drag or InCombatLockdown() then return end
    Remember(self, "size:" .. key)
    SetSize(self, key, math.floor(C.PieceSize(key) / STEP + 0.5) * STEP + way * STEP)
end

local function Fit(self, key)
    PlaceOverlays(self)
    local o = key and self.overlays[key]
    if o and o:IsShown() then
        MoveBy(self, { [key] = true }, 0, 0)
        PlaceOverlays(self)
    end
    Settle()
    self:Describe()
end

local function Reshape(self, field, value)
    local ab, key = Bars(), self.selected
    if not (ab and key) or self.drag or InCombatLockdown() then return end
    Remember(self, "shape:" .. field .. key)
    C.LandPieces()
    if ab:SetShape(key, field, value) ~= false then Fit(self, key) end
end

local function Hidden(key)
    local bar = Kit.Bar(key)
    return bar and not bar.on or C.PieceSeen(key) == "never"
end

local function Hide(key, on)
    local bar = Kit.Bar(key)
    if bar and not bar.locked then
        Bars():SetShape(key, "on", not on)
        if C.PieceSeen(key) == "never" then C.SetPieceSeen(key) end
    else
        C.SetPieceSeen(key, on and "never" or nil)
    end
end

local function Without(self, gone)
    local keys = {}
    for _, k in ipairs(self.list) do if not gone[k] then keys[#keys + 1] = k end end
    return keys
end

local function ShowPiece(self, key, on)
    if self.drag or Locked() then return end
    Remember(self)
    Hide(key, not on)
    if not on then Choose(self, Without(self, { [key] = true })) end
    Fit(self, on and Kit.Bar(key) and key or nil)
end

local function SetSeen(self, key, seen)
    if self.drag or Locked() then return end
    if seen == "never" and Kit.Bar(key) and not Kit.Bar(key).locked then return ShowPiece(self, key, false) end
    Remember(self)
    C.SetPieceSeen(key, seen)
    PlaceOverlays(self)
    self:Describe()
end

local function SetLoose(self, key, loose)
    if self.drag or Locked() then return end
    Remember(self)
    C.LandPieces()
    local set = { [key] = true }
    local l, t, r, b = Rect(self.overlays[key])
    local size = C.PieceSize(key) * C.ParentSize(key)
    C.SetPieceLoose(key, loose)
    PlaceOverlays(self)
    if l then
        C.SetPieceSize(key, size / C.ParentSize(key), (l + r) / 2, (t + b) / 2)
        PlaceOverlays(self)
        local l2, t2, r2, b2 = Rect(self.overlays[key])
        if l2 then MoveBy(self, set, (l + r - l2 - r2) / 2, (t + b - t2 - b2) / 2) end
    end
    Settle()
    PlaceOverlays(self)
    self:Describe()
end

local function Home(self, keys)
    if self.drag or Locked() then return end
    Remember(self)
    Moved(self, function()
        for _, key in ipairs(keys) do
            if Bars() then Bars():ResetShape(key) end
            C.ClearPiece(key, true)
        end
        C.ApplyMoves()
        ns.Seen.Refresh()
    end)
end

local function Arrangement(self)
    local out = {}
    for _, key in ipairs(Roots(self.picked)) do
        local o = self.overlays[key]
        local l, t, r, b = Rect(o)
        if l and o:IsShown() then out[#out + 1] = { key = key, l = l, t = t, r = r, b = b } end
    end
    return out
end

local function Shift(self, moves)
    Remember(self)
    Moved(self, function()
        for _, m in ipairs(moves) do
            local x, y = C.Move(m[1])
            local k = C.ParentSize(m[1])
            C.SetMove(m[1], Round(x + m[2] / k), Round(y + m[3] / k), true)
        end
        C.ApplyMoves()
    end)
end

local function LineUp(side)
    return function(self)
        C.LandPieces()
        local list, edge, moves = Arrangement(self), nil, {}
        local low = side == "l" or side == "t"
        for _, e in ipairs(list) do edge = not edge and e[side] or low and math.min(edge, e[side]) or not low and math.max(edge, e[side]) end
        for i, e in ipairs(list) do
            local d = edge - e[side]
            moves[i] = { e.key, (side == "l" or side == "r") and d or 0, (side == "t" or side == "b") and d or 0 }
        end
        if #list > 1 then Shift(self, moves) end
    end
end

local function SpaceOut(from, to)
    return function(self)
        C.LandPieces()
        local list, last, full, moves = Arrangement(self), nil, 0, {}
        if #list < 3 then return end
        table.sort(list, function(a, b) return a[from] < b[from] end)
        for _, e in ipairs(list) do
            last, full = math.max(last or e[to], e[to]), full + e[to] - e[from]
        end
        local at, gap = list[1][from], (last - list[1][from] - full) / (#list - 1)
        for i, e in ipairs(list) do
            local d = at - e[from]
            moves[i] = { e.key, from == "l" and d or 0, from == "t" and d or 0 }
            at = at + e[to] - e[from] + gap
        end
        Shift(self, moves)
    end
end

local function SameSize(self)
    local size = C.PieceSize(self.list[1])
    Remember(self)
    for i = 2, #self.list do SetSize(self, self.list[i], size) end
end

local function HideAll(self)
    if self.drag or Locked() then return end
    Remember(self)
    local keys = self.list
    for _, key in ipairs(keys) do Hide(key, true) end
    Choose(self, {})
    Fit(self)
end

local GROUP = {
    { "Line up left", LineUp("l") }, { "Line up right", LineUp("r") }, { "Line up top", LineUp("t") }, { "Line up bottom", LineUp("b") },
    { "Space across", SpaceOut("l", "r") }, { "Space down", SpaceOut("t", "b") }, { "Same size", SameSize }, { "Hide them", HideAll },
}

local PAD_STEP = 4
local function MakeOverlay(self, def)
    local o = CreateFrame("Button", nil, self.boxes)
    o.key, o.fixed = def.key, def.fixed
    Dress(self, o)
    o:EnableMouse(true)
    o:SetScript("OnEnter", function() o.hover = true; Look(self, o) end)
    o:SetScript("OnLeave", function() o.hover = nil; Look(self, o) end)
    o:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        P.CloseMenu(self.screen)
        if IsControlKeyDown() then
            Toggle(self, def.key)
            o.added = true
            return
        end
        o.added = nil
        if not self.picked[def.key] then Choose(self, { def.key }) end
        StartDrag(self, def.key)
    end)
    o:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            Choose(self, { def.key })
            Home(self, { def.key })
        elseif not o.added then
            local moved = StopDrag(self)
            if not moved and #self.list > 1 then Choose(self, { def.key }) end
            LookAll(self)
        end
    end)
    o.guarded = true
    o.padUse = function() o:GetScript("OnMouseUp")(o, "RightButton") end
    o.padGrab = function(dx, dy)
        if not self.picked[def.key] then Choose(self, { def.key }) end
        if dx == 0 and dy == 0 then return end
        Remember(self, "pad:" .. def.key)
        MoveBy(self, self.picked, dx * PAD_STEP, -dy * PAD_STEP)
        Settle()
        PlaceOverlays(self)
        self:Describe()
    end
    o:EnableMouseWheel(true)
    o:SetScript("OnMouseWheel", function(_, way)
        if not self.picked[def.key] then Choose(self, { def.key }) end
        Resize(self, def.key, way)
    end)
    return o
end

PlaceOverlays = function(self)
    local shown, lost = {}, {}
    for _, name in ipairs({ "PadAlert", "BossTimeline", "DamageMeter" }) do
        if Mod(name) then Mod(name):Frame() end
    end
    for _, def in ipairs(PIECES) do
        local g, key = C.PieceGroup(def.key), def.key
        local x, y, w, h
        if g and Kit.InScene(key) and (self.picked[key] or not Hidden(key)) then x, y, w, h = PieceBox(def, g) end
        local o = self.overlays[key]
        if x then
            if not o then
                o = MakeOverlay(self, def)
                self.overlays[key] = o
            end
            local W, H = math.max(w, MIN_W), math.max(h, MIN_H)
            o:ClearAllPoints()
            o:SetPoint("TOPLEFT", g, "TOPLEFT", x - (W - w) / 2, -(y - (H - h) / 2))
            o:SetSize(W, H)
            o.name = Kit.Name(def)
            o.text:SetText(o.name)
            o.quiet = Kit.Quiet(def)
            o.area = W * H
            o:Show()
            shown[#shown + 1] = o
        elseif o then
            o:Hide()
            o.hover = nil
        end
        if not x and self.picked[key] then lost[key] = true end
    end
    if next(lost) then
        self.list = Without(self, lost)
        for key in pairs(lost) do self.picked[key] = nil end
        self.selected = #self.list == 1 and self.list[1] or nil
    end
    table.sort(shown, function(a, b) return a.area > b.area end)
    for i, o in ipairs(shown) do o:SetFrameLevel(self.screen:GetFrameLevel() + 2 + i) end
    LookAll(self)
end

local function BringBack(self)
    for _, def in ipairs(PIECES) do
        local o = self.overlays[def.key]
        local x, y = C.Move(def.key)
        if o and o:IsShown() and (x ~= 0 or y ~= 0 or C.PieceSize(def.key) ~= 1) then MoveBy(self, { [def.key] = true }, 0, 0) end
    end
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
        mover:HookScript("OnDragStart", function() Remember(self) end)
        self.chat = o
    end
    if mover.bg then mover.bg:SetAlpha(0) end
    Look(self, self.chat)
end

local SCENES = {
    { "off", "Solo", "character", 86 }, { "party", "Party", "guild", 92 }, { "boss", "Dungeon boss", "boss", 142 },
    { "raid", "Raid", "role_assistant", 86 }, { "arena", "Arena", "alliance_pvp", 96 }, { "all", "Everything", "eye", 124 },
}
local SEEN = {
    { value = "always", text = "Always" }, { value = "combat", text = "In combat" }, { value = "target", text = "With a target" },
    { value = "mouse", text = "With the mouse" }, { value = "never", text = "Never" },
}
local SEEN_NAME = {}
for _, it in ipairs(SEEN) do SEEN_NAME[it.value] = it.text end
local WITH = { player = "Moves with your frame", target = "Moves with the target", bars = "Moves with the action bars" }
local TURN = { { value = "across", text = "Horizontal" }, { value = "down", text = "Vertical" } }
local HINT = "Drag to move, with Shift no snapping. Ctrl+click or a box: several. Mouse wheel: size. Arrows: 1 px, with Shift 10. Right-click: back to its place."
local NOTICE = { 1, 0.878, 0.541 }
local PANEL_Y, SHEET_Y, ROW_H, LIST_TOP = 122, 124, 26, 60
local GRID_LOW, GRID_HIGH, GRID_STEP = 20, 120, 10
local GAP_MOST = 24

local function Options() return ns:GetModule("Options", true) end

local function Badge(on)
    local test = Mod("TestMode")
    if test and test.badge then test.badge:SetShown(on and test.scene and true or false) end
end

local function ShowScene(self, scene)
    local test = Mod("TestMode")
    if not test or self.drag or Locked() then return end
    C.LandPieces()
    test:SetScene(scene)
    Badge(false)
    PlaceOverlays(self)
    BringBack(self)
    self:Describe()
end

local function Grid(self)
    local root, g, n, p = C.Root(), self.grid, 0, self.db.profile
    if not p.grid then
        if g:IsShown() then P.FadeTo(g, 0, 8, function() g:Hide() end) end
        return
    end
    local w, h = root:GetWidth(), root:GetHeight()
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
            t:SetSize(middle and 2 or 1, h)
            t:SetPoint("TOP", g, "TOPLEFT", at, 0)
        else
            t:SetSize(w, middle and 2 or 1)
            t:SetPoint("LEFT", g, "TOPLEFT", 0, -at)
        end
        if middle then t:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.45) else t:SetVertexColor(1, 1, 1, 0.14) end
        t:Show()
    end
    for i = -math.floor(w / p.gridSize / 2), math.floor(w / p.gridSize / 2) do Line(true, w / 2 + i * p.gridSize, i == 0) end
    for i = -math.floor(h / p.gridSize / 2), math.floor(h / p.gridSize / 2) do Line(false, h / 2 + i * p.gridSize, i == 0) end
    for i = n + 1, #g.lines do g.lines[i]:Hide() end
    P.Arrive(g, 8)
end

local function Shared(x, y, h, l, t, r, b)
    return math.max(0, math.min(x + CARD_W, r) - math.max(x, l)) * math.max(0, math.min(y + h, b) - math.max(y, t))
end

local function PutCard(self, x, y, quick)
    local card = self.card
    if card.x == x and card.y == y then return end
    card.x, card.y = x, y
    local fx, fy = card.nowX, card.nowY
    local function At(t)
        card.nowX, card.nowY = fx and fx + (x - fx) * t or x, fy and fy + (y - fy) * t or y
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", C.Root(), "TOPLEFT", card.nowX, -card.nowY)
    end
    if quick or not fx or not card:IsShown() then
        P.Stop("editcard")
        At(1)
    else
        P.Tween("editcard", 0.25, At)
    end
end

local function PlacePanel(self)
    local p, root = self.panel, C.Root()
    if p.moved then return end
    local x, h, best, least = (root:GetWidth() - PW) / 2, PH + 32, PANEL_Y, nil
    for y = 20, root:GetHeight() / 2, 6 do
        local cost = math.abs(y - PANEL_Y) * 20
        for _, o in pairs(self.overlays) do
            local l, t, r, b = Rect(o)
            if l and o:IsShown() then
                local w = math.max(0, math.min(x + PW, r) - math.max(x, l))
                cost = cost + w * math.max(0, math.min(y + h, b) - math.max(y, t)) * (o.quiet and 0.2 or 1)
            end
        end
        if not least or cost < least then best, least = y, cost end
    end
    p:ClearAllPoints()
    p:SetPoint("TOP", self.screen, "TOP", 0, -best)
end

local function PlaceCard(self)
    local card, root = self.card, C.Root()
    local h = card.high
    local l, t, r, b
    for _, key in ipairs(self.list) do
        local ol, ot, oR, ob = Rect(self.overlays[key])
        if ol then
            l, t, r, b = math.min(l or ol, ol), math.min(t or ot, ot), math.max(r or oR, oR), math.max(b or ob, ob)
        end
    end
    if not l then return end
    local W, H = root:GetWidth(), root:GetHeight()
    local bl, bt, br, bb = Rect(self.panel)
    if bl then
        local sheet = self.sheet and self.sheets[self.sheet]
        bb = bb + (sheet and sheet.high + 12 or 0) + 40
    end
    local gap = 28
    local cx, cy = (l + r - CARD_W) / 2, (t + b - h) / 2
    local near = self.drag and self.drag.near
    if not near then
        near = {}
        for key, other in pairs(self.overlays) do
            if not self.picked[key] and other:IsShown() then
                local ol, ot, oR, ob = Rect(other)
                if ol then near[#near + 1] = { ol, ot, oR, ob, other.quiet and 0.2 or 1 } end
            end
        end
        if self.drag then self.drag.near = near end
    end
    local spots = { { r + gap, cy }, { l - gap - CARD_W, cy }, { cx, t - gap - h }, { cx, b + gap } }
    if bl then
        for _, at in ipairs({ { br + gap, cy }, { bl - gap - CARD_W, cy }, { cx, bb }, { r + gap, bb }, { l - gap - CARD_W, bb } }) do spots[#spots + 1] = at end
    end
    local best, least, side
    for i, at in ipairs(spots) do
        local x = math.max(16, math.min(W - CARD_W - 16, at[1]))
        local y = math.max(16, math.min(H - h - 16, at[2]))
        local cost = Shared(x, y, h, l, t, r, b) * 20 + (bl and Shared(x, y, h, bl, bt, br, bb) * 20 or 0) + (math.abs(x - cx) + math.abs(y - cy)) * 5
        if self.drag and card.side ~= i then cost = cost + 20000 end
        for _, n in ipairs(near) do cost = cost + Shared(x, y, h, n[1], n[2], n[3], n[4]) * n[5] end
        if not least or cost < least then best, least, side = { x, y }, cost, i end
    end
    card.side = side
    PutCard(self, best[1], best[2], self.drag ~= nil)
end

local function Words(parent, text, x, y, size, color)
    local fs = P.Text(parent, size or TEXT, color)
    fs:SetPoint("LEFT", parent, "TOPLEFT", x, -y)
    fs:SetJustifyH("LEFT")
    fs:SetText(text or "")
    return fs
end

local function Push(parent, label, x, y, w, h, fn)
    local b = P.Button(parent, label, w, h or 34)
    C.StyleText(b.label, TEXT)
    b.Fit()
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    b:SetScript("OnClick", function()
        P.Click()
        fn()
    end)
    return b
end

local function Tick(parent, label, x, y, w, fn)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 32)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    local box = P.Box(b, 28)
    box:SetPoint("LEFT", b, "LEFT", 0, 0)
    b.text = Words(b, label, 32, 16)
    P.Fit(b.text, w - 32)
    b:SetScript("OnEnter", function() P.Tint(b.text, P.HIGH) end)
    b:SetScript("OnLeave", function() P.Tint(b.text, P.NORMAL) end)
    b:SetScript("OnClick", function()
        P.Click(b.on)
        fn(not b.on)
    end)
    b.Mark = function(on)
        b.on = on and true or false
        box.Mark(b.on)
    end
    return b
end

local function Pull(parent, x, y, w, h, fn)
    local b = P.Drop(parent, w, h, 24)
    C.StyleText(b.value, TEXT)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    b:SetScript("OnEnter", function() P.Tint(b.value, P.HIGH) end)
    b:SetScript("OnLeave", function() P.Tint(b.value, b.lit and P.HIGH or P.NORMAL) end)
    b:SetScript("OnClick", fn)
    return b
end

local function Step(parent, label, y, min, max, step, fmt, set, arrow)
    local s = { label = Words(parent, label, 24, y + 14) }
    local slide = P.Slide(parent, 120, min, max, step)
    slide:SetPoint("LEFT", parent, "TOPLEFT", 117, -(y + 14))
    local value = P.Text(parent, TEXT, P.HIGH)
    value:SetPoint("RIGHT", parent, "TOPRIGHT", -22, -(y + 14))
    s.slide, s.value = slide, value
    local busy
    slide:SetScript("OnValueChanged", function(_, v)
        if busy or s.dead then return end
        v = math.floor(v / step + 0.5) * step
        if v ~= s.v then set(v) end
    end)
    for i, name in ipairs({ "less", "more" }) do
        local way = i == 1 and -1 or 1
        local b = P.Round(parent, name, 26)
        b:SetPoint("CENTER", parent, "TOPLEFT", i == 1 and 105 or 249, -(y + 14))
        b:SetScript("OnClick", function()
            if s.dead or not s.v then return end
            P.Click()
            if arrow then return arrow(way) end
            local v = math.max(min, math.min(s.top or max, s.v + way * step))
            if v ~= s.v then set(v) end
        end)
        s[name] = b
    end
    s.Put = function(v, dead, top)
        busy = true
        s.top = top
        slide:SetMinMaxValues(min, math.max(min + step, top or max))
        slide:SetValue(v)
        s.v, s.dead = v, dead and true or false
        value:SetText(dead and "-" or fmt(v))
        busy = nil
        slide:EnableMouse(not dead)
        for _, f in ipairs({ slide, s.less, s.more, s.label, value }) do f:SetAlpha(dead and 0.4 or 1) end
    end
    return s
end

local function Percent(v) return ("%d%%"):format(v) end
local function Plain(v) return ("%d"):format(v) end

local function Rows(n, lines) return math.ceil(n / math.ceil(n / lines)) end
local function NextRows(s, way)
    for lines = s.lines + way, way > 0 and s.n or 1, way do
        if Rows(s.n, lines) == lines then return lines end
    end
end

local function Say(self, text)
    self.said = text
    self:Describe()
end

local function UseLayout(self, id)
    if self.drag or Locked() or id == M.Now() then return end
    Remember(self)
    Moved(self, function() M.Use(id) end)
end

local function Keep(self)
    if self.drag or Locked() then return end
    if #M.Mine() >= M.MOST_MINE then return Say(self, "Four of yours at most: remove one first.") end
    Remember(self)
    self.writing = nil
    Say(self, ("“%s” is saved. Changes from now on go to it."):format(M.Keep()))
end

local function Throw(self)
    if self.drag or Locked() then return end
    Remember(self)
    local name
    Moved(self, function() name = M.Remove() end)
    Say(self, ("“%s” is gone. Undo brings it back."):format(name or ""))
end

local function Write(self, mode)
    local box = self.sheets.layouts.edit
    self.writing = mode
    self.said = nil
    if mode then
        self.code = mode == "share" and M.Code() or nil
        box:SetText(self.code or "")
        self:Describe()
        box:SetFocus()
        if self.code then box:HighlightText() end
    else
        box:ClearFocus()
        self:Describe()
    end
end

local function TakeText(self)
    if self.writing ~= "paste" then return Write(self) end
    if self.drag or Locked() then return end
    local text = self.sheets.layouts.edit:GetText()
    if not M.Read(text) then return Say(self, "That text is not a layout: copy all of it.") end
    if #M.Mine() >= M.MOST_MINE then return Say(self, "Four of yours at most: remove one first.") end
    Remember(self)
    local name
    Moved(self, function() name = M.Paste(text) end)
    self.sheets.layouts.edit:ClearFocus()
    self.writing = nil
    Say(self, ("“%s” is saved. Changes from now on go to it."):format(name or ""))
end

local function Sheet(self, name)
    if name == self.sheet then name = nil end
    P.CloseMenu(self.screen)
    for key, f in pairs(self.sheets) do
        if key ~= name and f:IsShown() then
            P.Stop(f)
            f:Hide()
        end
    end
    self.sheet, self.writing = name, nil
    P.Sound(name and "on" or "off")
    self:Describe()
    if not name then return end
    local f = self.sheets[name]
    f:Show()
    P.Tween(f, 0.2, function(t)
        f:SetAlpha(t)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", self.panel, "TOPLEFT", 0, -SHEET_Y + 14 * (1 - t))
    end)
end

local function Reach(self, key)
    if self.drag or Locked() then return end
    local bar = Kit.Bar(key)
    P.Click()
    if bar and not bar.on then ShowPiece(self, key, true) end
    if not Kit.InScene(key) then ShowScene(self, Kit.FirstScene(key)) end
    Choose(self, { key })
    PlaceOverlays(self)
    self:Describe()
end

local function FitSheet(f, h)
    if f.high == h then return end
    f.high = h
    f:SetHeight(h)
    f.Cover(h)
end

local function LayoutSheet(self)
    local f = self.sheets.layouts
    local id = M.Now()
    local O = Options().Kit
    for _, card in ipairs(f.cards) do
        O.ShowScene(card.view, card.id, 180, 100, 0)
        card.Mark(card.id == id)
        card.changed:SetShown(M.Changed(card.id))
    end
    local mine = M.Mine()
    for i, chip in ipairs(f.chips) do
        local it = mine[i]
        chip:SetShown(it ~= nil)
        chip.id = it and it.id
        if it then
            chip.text:SetText(it.name)
            chip.Mark(it.id == id)
        end
    end
    local _, _, _, own = M.Now()
    f.none:SetShown(#mine == 0)
    f.remove:SetShown(own)
    f.remove:SetPoint("TOPLEFT", f, "TOPLEFT", 92 + #mine * 164, -174)
    f.box:SetShown(self.writing ~= nil)
    f.use:SetShown(self.writing ~= nil)
    f.use.label:SetText(self.writing == "share" and "Close" or "Use it")
    f.hint:SetShown(self.writing == "paste" and f.edit:GetText() == "")
    FitSheet(f, self.writing and 262 or 220)
end

local function PieceSheet(self)
    local f, most = self.sheets.pieces, 0
    for _, col in ipairs(f.cols) do
        local n = 0
        for _, row in ipairs(col.rows) do
            local there = Kit.There(row.key)
            row:SetShown(there)
            if there then
                local gone, solid = Hidden(row.key), BY[row.key].solid
                row:SetPoint("TOPLEFT", f, "TOPLEFT", col.x, -(LIST_TOP + n * ROW_H))
                n = n + 1
                row.on, row.gone = self.picked[row.key] and true or false, gone
                row.text:SetText(Kit.Name(BY[row.key]))
                local seen = C.PieceSeen(row.key)
                row.seen:SetText(gone and "hidden" or seen ~= "always" and SEEN_NAME[seen]:lower() or "")
                row.eye:SetShown(not solid)
                row.eye.art:SetAlpha(gone and 0.8 or 1)
                P.Quiet(row.eye.art, gone, 1, 0.55)
                row.Paint()
            end
        end
        most = math.max(most, n)
    end
    FitSheet(f, LIST_TOP + most * ROW_H + 20)
end

local function Strip(self)
    local s, text, color = self.strip, self.said, NOTICE
    local id, name, base, own = M.Now()
    local wait = M.Pending()
    if not text and wait then text = ("“%s” takes its place after a reload."):format(name) end
    if not text and self.writing == "share" then text, color = "Copy this text and send it to a friend: with Paste they get your layout.", P.NORMAL end
    if not text and not own and M.Changed(base) then
        text = ("This is no longer the %s design. Reset all brings it back, or save a copy of yours in the layout list."):format(C.LAYOUT_NAMES[base])
        color = P.WARN
    end
    if not text then text, color = HINT, P.NORMAL end
    if s.text:GetText() ~= text then
        s.text:SetText(text)
        s.text:SetAlpha(0)
        P.FadeTo(s.text, 1, 6)
    end
    P.Tint(s.text, color)
    if wait and not s.reload:IsShown() then P.Arrive(s.reload, 6) end
    s.reload:SetShown(wait)
    s.reload.Arm(wait)
    self.db.profile.again = wait or nil
    local sheet = self.sheet and self.sheets[self.sheet]
    local y = sheet and SHEET_Y + sheet.high + 12 or PH + 4
    if s.y == y then return end
    local from = s.now or y
    s.y = y
    P.Tween("editstrip", 0.2, function(t)
        s.now = from + (y - from) * t
        s:SetPoint("TOPLEFT", self.panel, "TOPLEFT", 0, -s.now)
    end)
end

local function Top(self)
    local p, panel = self.db.profile, self.panel
    for _, b in ipairs(panel.scenes) do b.Mark(b.scene == Scene()) end
    local _, name, base = M.Now()
    panel.layout.value:SetText(name)
    local opts = Options()
    if opts and opts.Kit and opts.Kit.ShowScene then opts.Kit.ShowScene(panel.layout.view, base, 42, 24, 0) end
    local n = 0
    for _, def in ipairs(PIECES) do
        if C.PieceSeen(def.key) == "never" and not Kit.Bar(def.key) and Kit.There(def.key) then n = n + 1 end
    end
    panel.pieces.value:SetText(n > 0 and ("Pieces: %d hidden"):format(n) or "Pieces")
    panel.snap.Mark(p.snap ~= false)
    panel.grid.Mark(p.grid)
    panel.size:SetText(p.gridSize)
    for _, f in ipairs({ panel.size, panel.less, panel.more }) do f:SetAlpha(p.grid and 1 or 0.45) end
    panel.undo.Live(#self.past > 0)
    panel.redo.Live(#self.ahead > 0)
end

local function State1(self, key)
    local o, ab = self.overlays[key], Bars()
    if C.PieceChanged(key) or ab and ab:Reshaped(key) then return "changed", P.WARN end
    if C.Drawn() == "plates" and key == "player" then return "stays by your character", SOFT end
    if C.Drawn() == "plates" and key == "target" then return "follows its nameplate", SOFT end
    return o and "in its place" or "", SOFT
end

local function OnePiece(self, key)
    local c, o, def = self.card.one, self.overlays[key], BY[key]
    local x, y = C.Move(key)
    for box, v in pairs({ [c.x] = x, [c.y] = 0 - y }) do
        if not box:HasFocus() then box:SetText(("%g"):format(v)) end
    end
    if self.drag then return self.card.high end
    c.size.Put(math.floor(C.PieceSize(key) * 100 + 0.5), o.fixed)
    c.opacity.Put(C.PieceOpacity(key), def.solid)
    c.seen.value:SetText(SEEN_NAME[C.PieceSeen(key)])
    c.seen:SetAlpha(def.solid and 0.4 or 1)
    c.seen:SetEnabled(not def.solid)
    local from = key ~= "target" and C.PieceFrom(key)
    c.with:SetShown(from and true or false)
    if from then
        c.with.text:SetText(WITH[from] or WITH.player)
        c.with.Mark(not C.PieceLoose(key))
    end
    local ab = Bars()
    local s = ab and ab.Shape(key)
    c.shape:SetShown(s ~= nil)
    if s then
        c.shape:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(from and 280 or 246))
        c.n.Put(s.n, s.fixed, s.most)
        c.rows.label:SetText(s.tall and "Columns" or "Rows")
        c.rows.Put(s.lines, false, math.max(2, s.n))
        c.gap.Put(s.gap)
        c.way.value:SetText(s.tall and "Vertical" or "Horizontal")
    end
    return (from and 354 or 322) + (s and 156 or 0)
end

local function Card(self)
    local card, n, key = self.card, #self.list, self.selected
    if n == 0 or self.lasso or self.clean then
        if card:IsShown() then
            P.Stop(card)
            card:Hide()
            card.nowX, card.nowY, card.x, card.y = nil, nil, nil, nil
        end
        return
    end
    card.one:SetShown(key ~= nil)
    card.many:SetShown(key == nil)
    local high, state, color = 300, "they move together", SOFT
    if key then
        high = OnePiece(self, key)
        state, color = State1(self, key)
        card.title:SetText(self.overlays[key].name)
    else
        card.title:SetText(n .. " pieces")
        local many = #Roots(self.picked)
        for i, b in ipairs(card.many.tools) do b.Live(i >= 7 or many > (i >= 5 and 2 or 1)) end
    end
    card.state:SetText(state)
    P.Tint(card.state, color)
    if card.high ~= high then
        card.high = high
        card:SetHeight(high)
        card.Cover(high)
    end
    PlaceCard(self)
    if not card:IsShown() then P.Arrive(card, 8) end
end

M.Describe = function(self)
    if not (self.active and self.panel) then return end
    if self.drag then
        Look(self, self.overlays[self.drag.key])
        return Card(self)
    end
    Top(self)
    if self.sheet == "layouts" then LayoutSheet(self) elseif self.sheet == "pieces" then PieceSheet(self) end
    Strip(self)
    Card(self)
end

local function BuildLayouts(self, f)
    f.cards, f.chips = {}, {}
    for i, it in ipairs(Options().Kit.LAYOUTS) do
        local card = P.Card(f, 186, 106, it[2], TEXT)
        card.id = it[1]
        card:SetPoint("TOPLEFT", f, "TOPLEFT", 26 + (i - 1) * 196, -20)
        local tag = CreateFrame("Frame", nil, card)
        tag:SetSize(62, 18)
        tag:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -7)
        tag:SetFrameLevel(card:GetFrameLevel() + 42)
        local bed, text = tag:CreateTexture(nil, "BACKGROUND"), P.Text(tag, 12, { 1, 0.702, 0.478 })
        bed:SetAllPoints(tag)
        bed:SetColorTexture(0, 0, 0, 0.72)
        text:SetPoint("CENTER")
        text:SetText("changed")
        card.changed = tag
        card:SetScript("OnEnter", card.glow.Show)
        card:SetScript("OnLeave", card.glow.Hide)
        card:SetScript("OnClick", function()
            P.Click()
            UseLayout(self, card.id)
        end)
        f.cards[i] = card
    end
    P.Rule(f, PW - 40, f, 20, -152):SetAlpha(0.8)
    Words(f, "Yours", 26, 190, TEXT, SOFT)
    f.none = Words(f, "none yet: Save a copy keeps what you have now", 92, 190, 14, SOFT)
    for i = 1, M.MOST_MINE do
        local chip = P.Chip(f, 152, 36, "", TEXT)
        chip:SetPoint("TOPLEFT", f, "TOPLEFT", 86 + (i - 1) * 164, -172)
        chip:SetScript("OnEnter", chip.glow.Show)
        chip:SetScript("OnLeave", chip.glow.Hide)
        chip:SetScript("OnClick", function()
            P.Click()
            UseLayout(self, chip.id)
        end)
        f.chips[i] = chip
    end
    local gone = CreateFrame("Button", nil, f)
    gone:SetSize(66, 32)
    gone.text = Words(gone, "Remove", 2, 16, TEXT, SOFT)
    gone:SetScript("OnEnter", function() P.Tint(gone.text, P.HIGH) end)
    gone:SetScript("OnLeave", function() P.Tint(gone.text, SOFT) end)
    gone:SetScript("OnClick", function()
        P.Click(true)
        Throw(self)
    end)
    f.remove = gone
    f.keep = Push(f, "Save a copy", 852, 173, 124, 34, function() Keep(self) end)
    f.share = Push(f, "Share", 982, 173, 98, 34, function() Write(self, self.writing ~= "share" and "share" or nil) end)
    f.paste = Push(f, "Paste", 1086, 173, 108, 34, function() Write(self, self.writing ~= "paste" and "paste" or nil) end)
    f.box, f.edit = P.Input(f, 1060, 42, 18, 18)
    f.box:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -212)
    C.StyleText(f.edit, TEXT)
    f.hint = P.Text(f.box, TEXT, P.DIM)
    f.hint:SetPoint("LEFT", f.edit, "LEFT", 2, 0)
    f.hint:SetText("Paste here the text someone gave you")
    f.use = Push(f, "Use it", 1086, 216, 108, 34, function() TakeText(self) end)
    f.edit:SetScript("OnEnterPressed", function() TakeText(self) end)
    f.edit:SetScript("OnEscapePressed", function() Write(self) end)
    f.edit:SetScript("OnTextChanged", function(_, typed)
        f.hint:SetShown(self.writing == "paste" and f.edit:GetText() == "")
        if typed and self.writing == "share" and f.edit:GetText() ~= self.code then
            f.edit:SetText(self.code)
            f.edit:HighlightText()
        end
    end)
end

local function BuildPieces(self, f)
    f.cols = {}
    for c, it in ipairs(Kit.COLUMN) do
        local col = { x = 26 + (c - 1) * 297, rows = {} }
        local art = f:CreateTexture(nil, "ARTWORK")
        art:SetSize(26, 26)
        art:SetPoint("TOPLEFT", f, "TOPLEFT", col.x, -14)
        C.SetIcon(art, ns.Icons[it[2]])
        Words(f, it[1], col.x + 33, 28, TEXT, P.HEAD)
        P.Rule(f, 270, f, col.x, -36):SetAlpha(0.8)
        for i, key in ipairs(it[3]) do
            local row = CreateFrame("Button", nil, f)
            row.key = key
            row:SetSize(270, 25)
            local eye = CreateFrame("Button", nil, row)
            eye:SetSize(30, 25)
            eye:SetPoint("LEFT", row, "LEFT", 0, 0)
            eye.art = eye:CreateTexture(nil, "ARTWORK")
            eye.art:SetSize(23, 23)
            eye.art:SetPoint("LEFT", eye, "LEFT", 3, 0)
            C.SetIcon(eye.art, ns.Icons.eye)
            local hold = CreateFrame("Frame", nil, row)
            hold:SetPoint("TOPLEFT", row, "TOPLEFT", 33, 0)
            hold:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -3, 0)
            hold:SetFrameLevel(row:GetFrameLevel())
            local glow = P.Glow(hold, 9, 0, 36)
            row.text, row.seen = P.Text(row, TEXT), P.Text(row, 13, SOFT)
            row.text:SetPoint("LEFT", row, "LEFT", 33, 0)
            row.seen:SetPoint("RIGHT", row, "RIGHT", -13, 0)
            row.Paint = function()
                glow:SetShown(row.on or row.hot)
                P.Tint(row.text, (row.on or row.hot) and P.HIGH or row.gone and SOFT or P.NORMAL)
            end
            local function Point(on)
                row.hot = on or nil
                row.Paint()
                local o = self.overlays[key]
                if o and o:IsShown() then
                    o.hover = on or nil
                    Look(self, o)
                end
            end
            for _, b in ipairs({ row, eye }) do
                b:SetScript("OnEnter", function() Point(true) end)
                b:SetScript("OnLeave", function() Point(false) end)
            end
            row:SetScript("OnHide", function()
                glow.Cut()
                if row.hot then Point(false) end
            end)
            row:SetScript("OnClick", function() Reach(self, key) end)
            eye:SetScript("OnClick", function()
                P.Click(not row.gone)
                ShowPiece(self, key, row.gone)
            end)
            row.eye = eye
            col.rows[i] = row
        end
        f.cols[c] = col
    end
end

local function NewSheet(self, name, build)
    local f = CreateFrame("Frame", nil, self.panel)
    f:SetSize(PW, 220)
    f:EnableMouse(true)
    P.Window(f, 44, 7)
    f.high = 220
    build(self, f)
    f:Hide()
    self.sheets[name] = f
end

local function Peek(self)
    if self.drag then return end
    local alt = self.active and IsAltKeyDown() and true or false
    local clean = self.active and (self.looking or alt) and true or false
    self.back:SetShown(clean and self.looking and not alt)
    if clean == (self.clean or false) then return end
    self.clean = clean
    self.watch:SetShown(clean and alt)
    P.CloseMenu(self.screen)
    if self.chat then self.chat:SetShown(not clean) end
    ns.Seen.Refresh()
    if clean then
        P.FadeTo(self.face, 0, 8, function() self.face:Hide() end)
    else
        self.face:Show()
        P.FadeTo(self.face, 1, 8)
        self:Describe()
    end
end

local function BuildPanel(self)
    local p = CreateFrame("Frame", "GonkastUIEditModePanel", self.face)
    self.panel = p
    p:SetFrameLevel(self.screen:GetFrameLevel() + 80)
    p:SetSize(PW, PH)
    p:SetPoint("TOP", self.screen, "TOP", 0, -PANEL_Y)
    p:EnableMouse(true)
    p:SetMovable(true)
    p:SetClampedToScreen(true)
    P.Window(p, 44, 7)
    local grip = CreateFrame("Frame", nil, p)
    grip:SetSize(128, 62)
    grip:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    grip:EnableMouse(true)
    C.Draggable(grip, p, function()
        p.moved = true
        self:Describe()
    end)
    Words(p, "Edit Mode", 26, 33, 20, P.HIGH)

    p.scenes = {}
    local x = 134
    for _, it in ipairs(Mod("TestMode") and SCENES or {}) do
        local b = CreateFrame("Button", nil, p)
        b.scene = it[1]
        b:SetSize(it[4], 42)
        b:SetPoint("TOPLEFT", p, "TOPLEFT", x, -13)
        x = x + it[4] + 6
        local glow = P.Glow(b, 4, 4, 42)
        local art = b:CreateTexture(nil, "ARTWORK")
        art:SetSize(28, 28)
        art:SetPoint("LEFT", b, "LEFT", 7, 0)
        C.SetIcon(art, ns.Icons[it[3]])
        b.text = Words(b, it[2], 41, 21)
        P.Fit(b.text, it[4] - 45)
        local on, hot
        local function Paint()
            glow:SetShown(on)
            P.Tint(b.text, (on or hot) and P.HIGH or P.NORMAL)
            P.Quiet(art, not (on or hot), 0.25, 0.8)
        end
        b.Mark = function(v) on = v; Paint() end
        b:SetScript("OnEnter", function() hot = true; Paint() end)
        b:SetScript("OnLeave", function() hot = nil; Paint() end)
        b:SetScript("OnClick", function()
            P.Sound("tab")
            ShowScene(self, b.scene)
        end)
        p.scenes[#p.scenes + 1] = b
    end
    p.undo = Push(p, "Undo", 834, 17, 78, 34, function() self:Undo() end)
    p.redo = Push(p, "Redo", 916, 17, 78, 34, function() self:Redo() end)
    p.reset = Push(p, "Reset all", 998, 17, 102, 34, function() self:ResetAll() end)
    p.done = Push(p, "Done", 1104, 17, 90, 34, function() self:Close() end)
    P.Rule(p, PW - 40, p, 20, -50):SetAlpha(0.8)

    p.layout = Pull(p, 24, 65, 268, 34, function() Sheet(self, "layouts") end)
    p.layout.lit = true
    P.Tint(p.layout.value, P.HIGH)
    p.layout.value:SetPoint("LEFT", p.layout, "LEFT", 60, 0)
    local view = CreateFrame("Frame", nil, p.layout)
    view:SetSize(42, 24)
    view:SetPoint("LEFT", p.layout, "LEFT", 8, 0)
    view:SetClipsChildren(true)
    p.layout.view = view
    p.pieces = Pull(p, 304, 65, 186, 34, function() Sheet(self, "pieces") end)
    p.pieces.value:SetPoint("LEFT", p.pieces, "LEFT", 40, 0)
    local eye = p.pieces:CreateTexture(nil, "ARTWORK", nil, 2)
    eye:SetSize(24, 24)
    eye:SetPoint("LEFT", p.pieces, "LEFT", 8, 0)
    C.SetIcon(eye, ns.Icons.eye)

    local own = self.db.profile
    p.snap = Tick(p, "Snap lines", 516, 66, 112, function(on)
        own.snap = on
        self:Describe()
    end)
    p.grid = Tick(p, "Grid", 640, 66, 70, function(on)
        own.grid = on
        Grid(self)
        self:Describe()
    end)
    p.size = P.Text(p, TEXT, P.HIGH)
    p.size:SetPoint("CENTER", p, "TOPLEFT", 753, -82)
    for i, name in ipairs({ "less", "more" }) do
        local b = P.Round(p, name, 26)
        b:SetPoint("CENTER", p, "TOPLEFT", i == 1 and 725 or 781, -82)
        b:SetScript("OnClick", function()
            P.Click()
            own.gridSize = math.max(GRID_LOW, math.min(GRID_HIGH, own.gridSize + (i == 1 and -GRID_STEP or GRID_STEP)))
            own.grid = true
            Grid(self)
            self:Describe()
        end)
        p[name] = b
    end
    local hold = P.Text(p, TEXT, SOFT)
    hold:SetPoint("RIGHT", p, "TOPLEFT", 1052, -82)
    hold:SetText("Hold Alt or")
    p.look = Push(p, "Just look", 1060, 65, 134, 34, function()
        self.looking = true
        Peek(self)
    end)

    self.sheets = {}
    NewSheet(self, "layouts", BuildLayouts)
    NewSheet(self, "pieces", BuildPieces)

    local s = CreateFrame("Frame", nil, p)
    s:SetSize(PW, 28)
    P.Haze(s, PW * 0.12, 0.62)
    s.text = P.Text(s, 14)
    s.text:SetPoint("CENTER")
    s.reload = Options().Kit.Secured(P.Button(s, "Reload now", 124, 30), self.screen)
    C.StyleText(s.reload.label, TEXT)
    s.reload:SetPoint("LEFT", s.text, "RIGHT", 16, 0)
    s.reload:SetScript("OnClick", function()
        ns:Print(InCombatLockdown() and "Leave combat, then press it again." or "Type /reload to see it.")
    end)
    s.reload:Hide()
    self.strip = s
end

local function Coordinate(self, parent, name, y, label)
    local f, edit = P.Input(parent, 84, 40, 10, 10)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", 40, -y)
    Words(parent, name:upper(), 24, y + 20)
    C.StyleText(edit, TEXT)
    edit:SetJustifyH("CENTER")
    edit:SetMaxLetters(7)
    edit:SetScript("OnEnterPressed", function()
        local v, key = tonumber(edit:GetText()), self.selected
        edit:ClearFocus()
        if v and key and not self.drag and not Locked() then
            local x, y0 = C.Move(key)
            local k = C.ParentSize(key)
            Remember(self)
            Moved(self, function() MoveBy(self, { [key] = true }, name == "x" and (v - x) * k or 0, name == "y" and (-v - y0) * k or 0) end)
        end
        self:Describe()
    end)
    edit:SetScript("OnEscapePressed", function() edit:ClearFocus() end)
    edit:SetScript("OnEditFocusLost", function() self:Describe() end)
    parent[name] = edit
    parent["middle" .. name] = Push(parent, label, 128, y + 3, 178, 34, function()
        local key = self.selected
        if not key or self.drag or Locked() then return end
        C.LandPieces()
        local l, t, r, b = Rect(self.overlays[key])
        if not l then return end
        local root = C.Root()
        Shift(self, { { key, name == "x" and (root:GetWidth() - l - r) / 2 or 0, name == "y" and (root:GetHeight() - t - b) / 2 or 0 } })
    end)
end

local function BuildCard(self)
    local card = CreateFrame("Frame", nil, self.face)
    self.card = card
    card:SetFrameLevel(self.screen:GetFrameLevel() + 76)
    card:SetSize(CARD_W, 322)
    card.high = 322
    card:EnableMouse(true)
    P.Window(card, 44, 7)
    card:Hide()
    card.title, card.state = P.Text(card, 18, P.HIGH), P.Text(card, 13, SOFT)
    card.title:SetPoint("CENTER", card, "TOP", 0, -28)
    card.title:SetWidth(CARD_W - 72)
    card.title:SetJustifyH("CENTER")
    card.title:SetWordWrap(false)
    card.state:SetPoint("CENTER", card, "TOP", 0, -49)
    local close = P.Close(card, 30)
    close:SetPoint("CENTER", card, "TOPRIGHT", -14, -14)
    close:SetFrameLevel(card:GetFrameLevel() + 6)
    close:SetScript("OnClick", function()
        P.Click(true)
        Choose(self, {})
    end)
    card.close = close

    local one = CreateFrame("Frame", nil, card)
    one:SetAllPoints(card)
    card.one = one
    Coordinate(self, one, "x", 60, "Center left-right")
    Coordinate(self, one, "y", 98, "Center top-bottom")
    one.size = Step(one, "Size", 142, 50, 200, 5, Percent, function(v)
        local key = self.selected
        if not key or self.drag or InCombatLockdown() then return end
        Remember(self, "size:" .. key)
        SetSize(self, key, v / 100)
    end)
    one.opacity = Step(one, "Opacity", 176, 20, 100, 5, Percent, function(v)
        local key = self.selected
        if not key or self.drag or InCombatLockdown() then return end
        Remember(self, "opacity:" .. key)
        C.SetPieceOpacity(key, v)
        self:Describe()
    end)
    Words(one, "Seen", 24, 227)
    one.seen = Pull(one, 116, 211, 190, 32, function()
        local key = self.selected
        if key then P.Menu(self.screen, one.seen, SEEN, C.PieceSeen(key), function(v) SetSeen(self, key, v) end) end
    end)
    one.with = Tick(one, "", 22, 248, 280, function(on)
        if self.selected then SetLoose(self, self.selected, not on) end
    end)
    local shape = CreateFrame("Frame", nil, one)
    shape:SetSize(CARD_W, 156)
    one.shape = shape
    P.Rule(shape, 290, shape, 20, 0):SetAlpha(0.7)
    one.n = Step(shape, "Buttons", 20, 1, 12, 1, Plain, function(v) Reshape(self, "n", v) end)
    one.rows = Step(shape, "Rows", 52, 1, 12, 1, Plain, function(v)
        local s = Bars() and Bars().Shape(self.selected)
        if s then
            local lines = Rows(s.n, math.min(v, s.n))
            if lines ~= s.lines then Reshape(self, "lines", lines) end
        end
    end, function(way)
        local s = Bars() and Bars().Shape(self.selected)
        local lines = s and NextRows(s, way)
        if lines then Reshape(self, "lines", lines) end
    end)
    one.gap = Step(shape, "Space", 84, 0, GAP_MOST, 1, Plain, function(v) Reshape(self, "gap", v) end)
    Words(shape, "Direction", 24, 134)
    one.way = Pull(shape, 116, 118, 190, 32, function()
        local s = self.selected and Bars() and Bars().Shape(self.selected)
        if not s then return end
        P.Menu(self.screen, one.way, TURN, s.tall and "down" or "across", function(v)
            if (v == "down") ~= (s.tall and true or false) then Reshape(self, "tall", v == "down") end
        end)
    end)
    local function Foot(parent, label, w, side, fn)
        local b = Push(parent, label, 0, 0, w, 36, fn)
        b:ClearAllPoints()
        b:SetPoint("BOTTOM" .. side, parent, "BOTTOM" .. side, side == "LEFT" and 24 or side == "RIGHT" and -24 or 0, 20)
        return b
    end
    one.more = Foot(one, "Options", 102, "LEFT", function()
        local def, opts = BY[self.selected], Options()
        if not (def and def.where and opts) then return end
        self:Close()
        opts:Build()
        opts.frame:Show()
        opts:ShowSection(def.where:match("^(%w+)/(%w+)$"))
    end)
    one.home = Foot(one, "Back to its place", 174, "RIGHT", function() if self.selected then Home(self, { self.selected }) end end)

    local many = CreateFrame("Frame", nil, card)
    many:SetAllPoints(card)
    card.many, many.tools = many, {}
    for i, it in ipairs(GROUP) do
        many.tools[i] = Push(many, it[1], 24 + (i - 1) % 2 * 144, 66 + math.floor((i - 1) / 2) * 40, 138, 34, function()
            if not (self.drag or Locked()) then it[2](self) end
        end)
    end
    many.home = Foot(many, "Back to their places", 282, "", function() Home(self, self.list) end)
end

local function Lasso(self)
    local d = self.rope
    if not d then return end
    local x, y = Cursor()
    if not self.lasso and math.abs(x - d.x) < 3 and math.abs(y - d.y) < 3 then return end
    self.lasso = true
    local x0, y0, x1, y1 = math.min(x, d.x), math.min(y, d.y), math.max(x, d.x), math.max(y, d.y)
    d.box:ClearAllPoints()
    d.box:SetPoint("TOPLEFT", self.screen, "TOPLEFT", x0, -y0)
    d.box:SetSize(math.max(1, x1 - x0), math.max(1, y1 - y0))
    d.box:Show()
    local keys, same = {}, true
    for _, k in ipairs(d.kept) do keys[#keys + 1] = k end
    for _, def in ipairs(PIECES) do
        local o = self.overlays[def.key]
        if o and o:IsShown() and not Hidden(def.key) then
            local l, t, r, b = Rect(o)
            if l and r > x0 and l < x1 and b > y0 and t < y1 then keys[#keys + 1] = def.key end
        end
    end
    local seen, n = {}, 0
    for _, k in ipairs(keys) do
        if not seen[k] then
            seen[k], n = true, n + 1
            same = same and self.picked[k] or false
        end
    end
    if not (same and n == #self.list) then Choose(self, keys) end
end

local function DropLasso(self)
    local d = self.rope
    self.bed:SetScript("OnUpdate", nil)
    if not d then return end
    self.rope = nil
    d.box:Hide()
    local pulled = self.lasso
    self.lasso = nil
    if pulled then self:Describe() elseif #d.kept == 0 then Choose(self, {}) end
end

local function BuildBed(self)
    local bed = CreateFrame("Frame", nil, self.face)
    bed:SetAllPoints(self.screen)
    bed:SetFrameStrata("BACKGROUND")
    bed:SetFrameLevel(0)
    bed:EnableMouse(true)
    if bed.SetPassThroughButtons then pcall(bed.SetPassThroughButtons, bed, "RightButton", "MiddleButton", "Button4", "Button5") end
    local box = CreateFrame("Frame", nil, self.face)
    box:SetFrameLevel(self.screen:GetFrameLevel() + 74)
    local fill = box:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(box)
    fill:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.1)
    for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = box:CreateTexture(nil, "ARTWORK")
        t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
        t:SetPoint(side[1], box, side[1], 0, 0)
        t:SetPoint(side[2], box, side[2], 0, 0)
        if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
    end
    box:Hide()
    bed:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or self.drag or self.clean then return end
        local x, y = Cursor()
        local kept = {}
        if IsControlKeyDown() then for i, k in ipairs(self.list) do kept[i] = k end end
        self.rope = { x = x, y = y, kept = kept, box = box }
        bed:SetScript("OnUpdate", function() Lasso(self) end)
    end)
    bed:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then DropLasso(self) end end)
    bed:SetScript("OnHide", function() DropLasso(self) end)
    self.bed = bed
end

local function Back(self)
    local menu = self.screen.menu
    if menu and menu:IsShown() then menu:Hide()
    elseif self.looking then self.looking = nil; Peek(self)
    elseif self.writing then Write(self)
    elseif self.sheet then Sheet(self)
    elseif #self.list > 0 then Choose(self, {})
    else self:Close() end
end

local KEYS = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, -1 }, DOWN = { 0, 1 } }
local function Press(self, key)
    if key == "ESCAPE" then
        Back(self)
        return true
    end
    if IsControlKeyDown() and (key == "Z" or key == "Y") then
        if key == "Y" or IsShiftKeyDown() then self:Redo() else self:Undo() end
        return true
    end
    local d = KEYS[key]
    if not d or #self.list == 0 or self.drag or self.clean then return false end
    local n = IsShiftKeyDown() and 10 or 1
    Remember(self, "arrows")
    MoveBy(self, self.picked, d[1] * n, d[2] * n)
    Settle()
    self:Describe()
    return true
end

local function Build(self)
    if self.screen then return end
    local s = CreateFrame("Frame", nil, C.Root())
    s:SetAllPoints(C.Root())
    s:SetFrameStrata("DIALOG")
    s:Hide()
    s.menuText = TEXT
    self.screen, self.overlays = s, {}
    local face = CreateFrame("Frame", nil, s)
    face:SetAllPoints(s)
    self.face = face
    self.boxes = CreateFrame("Frame", nil, face)
    self.boxes:SetAllPoints(s)
    self.grid = CreateFrame("Frame", nil, face)
    self.grid:SetAllPoints(s)
    self.grid:SetFrameLevel(s:GetFrameLevel() + 1)
    self.grid:Hide()
    self.grid.lines = {}
    local guides = CreateFrame("Frame", nil, face)
    guides:SetAllPoints(s)
    guides:SetFrameLevel(s:GetFrameLevel() + 70)
    for _, k in ipairs({ "guideX", "guideY" }) do
        local t = guides:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
        if k == "guideX" then t:SetWidth(1.5) else t:SetHeight(1.5) end
        t:Hide()
        self[k] = t
    end
    BuildBed(self)
    BuildPanel(self)
    BuildCard(self)
    local back = P.Button(s, "Back to editing", 180, 36)
    C.StyleText(back.label, TEXT)
    back:SetPoint("TOP", s, "TOP", 0, -14)
    back:SetFrameLevel(s:GetFrameLevel() + 80)
    back:SetScript("OnClick", function()
        P.Click()
        self.looking = nil
        Peek(self)
    end)
    back:Hide()
    self.back = back
    self.watch = CreateFrame("Frame", nil, s)
    self.watch:Hide()
    self.watch:SetScript("OnUpdate", function() if not IsAltKeyDown() then Peek(self) end end)
    s:EnableKeyboard(true)
    s:SetScript("OnKeyDown", function(_, key)
        if InCombatLockdown() then return end
        s:SetPropagateKeyboardInput(not Press(self, key))
    end)
    s:RegisterEvent("MODIFIER_STATE_CHANGED")
    s:SetScript("OnEvent", function(_, _, key)
        if self.active and (key == "LALT" or key == "RALT") then Peek(self) end
    end)
end

M.Open = function(self)
    if self.active or Locked() then return end
    Build(self)
    self.active = true
    local options, fd, test = Options(), Mod("Fader"), Mod("TestMode")
    if options and options.frame then options.frame:Hide() end
    if fd then
        if test and test.scene then self.prevForced, test.prevForced = test.prevForced, true
        else self.prevForced = fd.forced end
        fd.forced = true
    end
    self.hadScene = test and test.scene ~= nil
    self.past, self.ahead, self.tag = {}, {}, nil
    self.picked, self.list, self.selected = {}, {}, nil
    self.sheet, self.writing, self.said, self.looking, self.clean = nil, nil, nil, nil, nil
    for _, f in pairs(self.sheets) do f:Hide() end
    if Bars() then Bars():Reveal(true) end
    if Mod("PlateHUD") then Mod("PlateHUD"):Check() end
    ns.Seen.Refresh()
    PlaceOverlays(self)
    self.screen:Show()
    self.back:Hide()
    P.Stop(self.face)
    self.face:Show()
    self.face:SetAlpha(0)
    P.FadeTo(self.face, 1, 6)
    BringBack(self)
    PlacePanel(self)
    Grid(self)
    Badge(false)
    ChatMover(self, true)
    if self.chat then self.chat:Show() end
    self:Describe()
    if ns.Pad then
        self.panel.padWhen = function() return false end
        self.screen.padClose = function() Back(self) end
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
    DropLasso(self)
    C.LandPieces()
    P.CloseMenu(self.screen)
    self.sheets.layouts.edit:ClearFocus()
    self.picked, self.list, self.selected = {}, {}, nil
    self.looking, self.clean = nil, nil
    if Bars() then Bars():Reveal(false) end
    self.watch:Hide()
    self.screen:Hide()
    self.card:Hide()
    ChatMover(self, false)
    local fd, test = Mod("Fader"), Mod("TestMode")
    if test and test.scene then
        test.prevForced = self.prevForced
        if not (quiet or self.hadScene) then test:Stop() end
    end
    if fd and not (test and test.scene) then fd.forced = self.prevForced end
    Badge(true)
    self.prevForced = nil
    self.db.profile.again = nil
    ns.Seen.Refresh()
    if M.Pending() then
        local _, name = M.Now()
        ns:Print(("“%s” takes its place after a /reload."):format(name))
    end
end

M.Toggle = function(self) if self.active then self:Close() else self:Open() end end

local function Travel(self, from, to)
    if self.drag or Locked() then return end
    local state = table.remove(from)
    if not state then return end
    to[#to + 1] = State()
    self.tag, self.said, self.writing = nil, nil, nil
    Moved(self, function()
        M.Load(state)
        PlaceChat(state.chat)
    end)
end
M.Undo = function(self) Travel(self, self.past, self.ahead) end
M.Redo = function(self) Travel(self, self.ahead, self.past) end

M.ResetAll = function(self)
    if self.drag or Locked() then return end
    Remember(self)
    Moved(self, function()
        for key in pairs(C.PIECES) do C.ClearPiece(key, true) end
        if Bars() then Bars():Shapes({}) end
        C.ApplyMoves()
        ns.Seen.Refresh()
        local core = Glass()
        if core then
            PlaceChat(core.defaults.profile.positionAnchor)
            Mod("Chat"):Settle()
        end
    end)
    if not self.active then ns:Print("Edit Mode: every piece is back in its place and size.") end
end

M.Refresh = function(self) self:Describe() end

M.past, M.ahead, M.picked, M.list, M.overlays = {}, {}, {}, {}, {}
M.OnEnable = function(self)
    C.DrawnBar()
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function(_, event, _, reload)
        if event == "PLAYER_ENTERING_WORLD" then
            local again = self.db.profile.again
            self.db.profile.again = nil
            if again and reload then C_Timer.After(1, function() if not InCombatLockdown() then self:Open() end end) end
            return
        end
        if not self.active then return end
        self:Close(true)
        ns:Print("Combat started: Edit Mode is closed. Your changes are saved.")
    end)
end
