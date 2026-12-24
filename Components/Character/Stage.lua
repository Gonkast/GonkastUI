local _, ns = ...

local C = ns.Canvas
local Pad = ns.Pad
local API = ns.API

local P = { CX = 290, CY = 342, RIGHT_X = 612, INNER_W = 344, GOLD = { 1, 0.78, 0.31 } }
ns.CharacterPanel = P
P.FX = "Interface\\AddOns\\GonkastUI\\Media\\FX\\"
P.DISC = "Interface\\AddOns\\GonkastUI\\Media\\Masks\\circle"
P.Safe = function(v) return API.IsSafeNumber(v) and v or nil end
P.NoTip = function() GameTooltip:Hide() end

local CX, CY, GOLD, FX, DISC, Safe = P.CX, P.CY, P.GOLD, P.FX, P.DISC, P.Safe
local WHEEL, SHADE = 480, 700
local HOLE = "Interface\\AddOns\\GonkastUI\\Media\\Masks\\porthole"
local FLOW = "Interface\\AddOns\\GonkastUI\\Media\\Masks\\flow"
local HALF = "Interface\\AddOns\\GonkastUI\\Media\\Masks\\half"
local EDGE = "Interface\\AddOns\\GonkastUI\\Media\\Masks\\edge"
local LIP = "Interface\\AddOns\\GonkastUI\\Media\\Masks\\lip"
local TURN = 0.012
local ZOOM_STEP, FACE, CLOSEST = 0.25, 0.85, 2.4
local TOP, EYES, HEAD = 0.296, 0.235, 90
local SMALL, TUCK = 0.8, 0.6
local IRIS_WIDE, IRIS_OPEN = 2.1, 0.12
local BODY_W, BODY_H, DROP = 370, 460, 20
local AURA, HOLLOW = 0.42, 0.53
local RING_IN, RING_OUT = 126, 218
local STREAMS = { { 0.55, 0.42 }, { 0.38, -0.23 } }
local BREATH, BREATH_TIME = 0.12, 3.4
local XP_ALPHA, XP_WAIT, LIP_ALPHA = 0.82, 0.25, 0.5
local CARD_SHADE = 0.5

local V
local function Bigger(k, drop)
    BODY_W, BODY_H, DROP = BODY_W * k, BODY_H * k, drop
    SMALL, CLOSEST = SMALL / k, CLOSEST / k
end

local function Toward(now, want, el, rate)
    now = now + (want - now) * (1 - math.exp(-rate * el))
    return math.abs(want - now) < 0.002 and want or now
end

local function Shot(m, zoom)
    m:SetPortraitZoom(zoom)
    m:MakeCurrentCameraCustom()
    local x, y, z = m:GetCameraPosition()
    local tx, ty, tz = m:GetCameraTarget()
    for _, v in ipairs({ x, y, z, tx, ty, tz }) do
        if v ~= v or math.abs(v) > 1000 then return end
    end
    local mid = z
    if math.abs(x - tx) > 0.01 then mid = z + (tz - z) * x / (x - tx) end
    return { x = x, y = y, z = z, mid = mid, tx = tx, ty = ty, tz = tz }
end

local function Learn()
    local m = V.model
    V.cam = false
    if not (m.SetPortraitZoom and m.MakeCurrentCameraCustom and m.GetCameraTarget and m.SetCameraTarget) then return end
    local ok, body, face = pcall(function() return Shot(m, 0), Shot(m, 1) end)
    pcall(m.SetPortraitZoom, m, 0)
    if not (ok and body and face) or body.x <= 0.1 then return end
    local tall = (face.mid - body.mid) / EYES
    if tall < body.x * 0.1 or tall > body.x * 2 then return end
    body.tall, body.tilt = tall, (body.z - body.mid) / body.x
    V.cam = body
end

local function Box(tight)
    V.tight = tight
    local m, k = V.model, tight and SMALL or 1
    m:ClearAllPoints()
    m:SetPoint("CENTER", V.base, "TOPLEFT", CX, tight and -CY or DROP - CY)
    m:SetSize(BODY_W * k, BODY_H * k)
end

local function Zoom(z)
    local m, cam = V.model, V.cam
    V.zoom = z
    if cam == nil and z > 0 then
        Learn()
        cam = V.cam
        if cam then m:MakeCurrentCameraCustom() end
    end
    if cam then
        local near = CLOSEST ^ z
        local k = math.min(1, z / ZOOM_STEP)
        local rest = TOP * BODY_H + DROP
        local head = rest + (HEAD - rest) * k - (V.tight and 0 or DROP)
        local mid = cam.mid + cam.tall * (TOP - head / (BODY_H * near))
        local x = cam.x / near * (V.tight and SMALL or 1)
        m:SetCameraPosition(x, cam.y, mid + cam.tilt * x)
        m:SetCameraTarget(0, cam.ty, mid)
    elseif cam == false and V.step ~= V.zoomWant and m.SetPortraitZoom then
        V.step = V.zoomWant
        m:SetPortraitZoom(FACE * V.step)
    end
end

local function Iris(v)
    V.iris = v
    local size = WHEEL * (IRIS_WIDE - (IRIS_WIDE - 1) * v)
    V.hole:SetSize(size, size)
    V.fills[2]:SetAlpha(v)
    V.front:SetShown(v > 0)
    if V.feet then V.feet:SetAlpha(1 - v) end
end

local function PaintXP(v)
    V.xp = v
    local bars = ns:GetModule("StatusBars", true)
    for _, cd in ipairs(V.fills) do
        if bars and bars.Progress then bars.Progress(cd, v) else cd:Hide() end
    end
end

local function Aura()
    local c = C.ClassFill("player")
    if not c then return end
    local r, g, b = C.FillColor(c[1], c[2], c[3])
    local top = math.max(r, g, b, 0.01)
    V.aura:SetVertexColor(r / top, g / top, b / top, AURA)
end

P.ReadXP = function()
    local bars = ns:GetModule("StatusBars", true)
    if not (bars and bars.XPState) then V.xpWant = 0 return end
    local _, maxed, cur, max = bars.XPState()
    V.xpWant = not maxed and Safe(cur) and Safe(max) and max > 0 and math.min(1, cur / max) or 0
    local c = C.ClassFill("player") or GOLD
    local r, g, b = C.FillColor(c[1], c[2], c[3])
    local art = C.Texture("skin/xp_fill_ring") .. "_big"
    local size = WHEEL * C.Art("xpFill")
    for _, cd in ipairs(V.fills) do
        if cd.art ~= art then
            cd.art = art
            cd:SetSwipeTexture(art)
            cd:SetSize(size, size)
        end
        cd:SetSwipeColor(r, g, b, XP_ALPHA)
        for _, t in ipairs(cd.glow) do
            t:SetTexture(art)
            t:SetVertexColor(0.4 + r * 0.6, 0.4 + g * 0.6, 0.4 + b * 0.6)
        end
        cd.lip:SetTexture(art)
        cd.lip:SetVertexColor(0.4 + r * 0.6, 0.4 + g * 0.6, 0.4 + b * 0.6, LIP_ALPHA)
        cd.edge:SetTexture(art)
        cd.edge:SetVertexColor(0, 0, 0)
        cd.sunk:SetTexture(C.SkinTga("xp_ring_innershadow"))
    end
    V.tint = { r, g, b }
    if V.ring.tip then V.ring.tip = nil end
end

local function Shine(el)
    local on = V.xp > 0 and V.tint
    for _, cd in ipairs(V.fills) do
        for _, t in ipairs(cd.live) do t:SetShown(on and true or false) end
    end
    if not on then return end
    V.shine = (V.shine or 0) + el
    local wave = 0.5 - 0.5 * math.cos(V.shine * 2 * math.pi / BREATH_TIME)
    local stop = V.xp * 2 * math.pi - math.pi
    for _, cd in ipairs(V.fills) do
        cd:SetSwipeColor(V.tint[1], V.tint[2], V.tint[3], XP_ALPHA + BREATH * wave)
        cd.edge.turn:SetRotation(V.xp * 2 * math.pi)
        cd.lip.turn:SetRotation(V.xp * 2 * math.pi)
        for _, t in ipairs(cd.glow) do
            local late = t.side == 2
            t:SetAlpha(late and stop <= 0 and 0 or t.power * (0.8 + 0.2 * wave))
            t.stop:SetRotation(late and stop or math.min(0, stop))
            t.flow:SetRotation(V.shine * t.speed % (2 * math.pi))
        end
    end
end

local function Tip(owner)
    local bars = ns:GetModule("StatusBars", true)
    if not (bars and bars.XPState) then return end
    local level, maxed, cur, max, rested = bars.XPState()
    local t = C.Color("title")
    if owner then
        GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    else
        V.ring.tip = true
        GameTooltip:SetOwner(V.ring, "ANCHOR_NONE")
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("TOP", V.base, "TOPLEFT", CX, -(CY + 96))
    end
    GameTooltip:AddLine("Level " .. (Safe(level) or ""), t[1], t[2], t[3])
    cur, max, rested = Safe(cur), Safe(max), Safe(rested)
    if maxed then
        GameTooltip:AddLine("Max level", 1, 1, 1)
    elseif cur and max and max > 0 then
        GameTooltip:AddDoubleLine("Experience", BreakUpLargeNumbers(cur) .. " / " .. BreakUpLargeNumbers(max), 0.85, 0.76, 0.6, 1, 1, 1)
        GameTooltip:AddDoubleLine("Progress", math.floor(cur / max * 100) .. "%", 0.85, 0.76, 0.6, 1, 1, 1)
        GameTooltip:AddDoubleLine("To next level", BreakUpLargeNumbers(max - cur), 0.85, 0.76, 0.6, 1, 1, 1)
        if rested and rested > 0 then
            GameTooltip:AddDoubleLine("Rested", BreakUpLargeNumbers(rested), 0.85, 0.76, 0.6, 0.45, 0.7, 1)
        end
    end
    GameTooltip:Show()
end

P.TipXP = Tip

local function OffRing()
    if not V.ring.tip then return end
    V.ring.tip = nil
    if GameTooltip:IsOwned(V.ring) then GameTooltip:Hide() end
end

local function OnRing()
    local ring = V.ring
    local at = GetMouseFoci and GetMouseFoci()[1]
    local on = (not at or at == V.model or at == WorldFrame) and not IsMouseButtonDown()
    if on then
        local x, y = GetCursorPosition()
        local scale = ring:GetEffectiveScale()
        local cx, cy = ring:GetCenter()
        local far = math.sqrt((x / scale - cx) ^ 2 + (y / scale - cy) ^ 2)
        on = far > RING_IN and far < RING_OUT
    end
    if on and not ring.tip then Tip() elseif not on then OffRing() end
end

local function BuildRing()
    local ring = CreateFrame("Frame", nil, V.base)
    ring:SetSize(RING_OUT * 2, RING_OUT * 2)
    ring:SetPoint("CENTER", V.base, "TOPLEFT", CX, -CY)
    ring:EnableMouse(false)
    ring:SetScript("OnHide", OffRing)
    V.ring = ring
end

P.Dress = function()
    V.trying = nil
    V.cam, V.step = nil, nil
    V.model:SetUnit("player")
    V.model:SetFacing(V.model.turn or 0)
    if V.zoom > 0 then Zoom(V.zoom) end
end

P.Step = function(el)
    if V.flat then
        if V.zoom ~= V.zoomWant then
            Zoom(Toward(V.zoom, V.zoomWant, el, 13))
            V.stand:SetAlpha(1 - math.min(1, V.zoom * 5))
        end
        return
    end
    if V.zoom ~= V.zoomWant then Zoom(Toward(V.zoom, V.zoomWant, el, 13)) end
    local shut = (V.zoomWant > 0 or V.zoom > IRIS_OPEN) and 1 or 0
    local tight = V.cam and V.iris > TUCK or false
    if V.tight ~= tight then
        Box(tight)
        Zoom(V.zoom)
    end
    if V.iris ~= shut then Iris(Toward(V.iris, shut, el, 22)) end
    if V.xp ~= V.xpWant and (not V.age or V.age > XP_WAIT) then PaintXP(Toward(V.xp, V.xpWant, el, 5)) end
end

P.Glide = function(el)
    if V.flat then return end
    OnRing()
    Shine(el)
end

P.OpenStage = function()
    V.zoom, V.zoomWant = 0, 0
    if V.flat then V.stand:SetAlpha(1) end
    if V.tight then Box(false) end
    P.Dress()
    if V.model.SetPortraitZoom then V.model:SetPortraitZoom(0) end
end

P.LightStage = function()
    Iris(0)
    Aura()
    P.ReadXP()
    PaintXP(0)
end

P.BuildModel = function()
    local ok, m = pcall(CreateFrame, "DressUpModel", nil, V.base)
    if not (ok and m) then m = CreateFrame("PlayerModel", nil, V.base) end
    V.model = m
    Box(false)
    m:SetFrameLevel(V:GetFrameLevel() + 3)
    m:EnableMouse(true)
    if Pad then Pad.Pass(m) end
    m:EnableMouseWheel(true)
    m:SetScript("OnMouseWheel", function(_, d)
        V.zoomWant = math.max(0, math.min(1, V.zoomWant + d * ZOOM_STEP))
    end)
    m:SetScript("OnModelLoaded", function()
        V.cam, V.step = nil, nil
        if V.zoom > 0 then Zoom(V.zoom) end
    end)
    m.turn = 0
    local from
    m:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then from = GetCursorPosition() end end)
    m:SetScript("OnMouseUp", function() from = nil end)
    m:SetScript("OnHide", function() from = nil end)
    m:SetScript("OnUpdate", function(self)
        if not from then return end
        local x = GetCursorPosition()
        if x ~= from then
            self.turn = self.turn + (x - from) * TURN
            from = x
            self:SetFacing(self.turn)
        end
    end)
    V.zoom, V.zoomWant = 0, 0
end

local function Glow(parent, file, size, layer, sub, r, g, b, a)
    local t = parent:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(FX .. file)
    t:SetSize(size, size)
    t:SetPoint("CENTER", V.base, "TOPLEFT", CX, -CY)
    t:SetVertexColor(r, g, b, a)
    return t
end

local function Fill(parent, level)
    local cd = CreateFrame("Cooldown", nil, parent)
    local size = WHEEL * C.Art("xpFill")
    cd:SetSize(size, size)
    cd:SetPoint("CENTER", parent, "CENTER")
    cd:SetFrameLevel(level)
    cd:EnableMouse(false)
    cd:SetSwipeTexture((C.Texture("skin/xp_fill_ring")) .. "_big")
    cd:SetDrawEdge(false)
    cd:SetDrawBling(false)
    cd:SetHideCountdownNumbers(true)
    cd:SetReverse(false)
    cd:Hide()
    local over = CreateFrame("Frame", nil, parent)
    over:SetAllPoints(cd)
    over:SetFrameLevel(level + 1)
    cd.over, cd.glow, cd.live = over, {}, {}
    local function Mask(t, file, turn)
        local m = over:CreateMaskTexture()
        m:SetTexture(file, "CLAMP", "CLAMP")
        m:SetAllPoints(over)
        m:SetRotation(turn)
        t:AddMaskTexture(m)
        return m
    end
    for _, st in ipairs(STREAMS) do
        for side = 1, 2 do
            local t = over:CreateTexture(nil, "ARTWORK")
            t:SetAllPoints(over)
            t:SetBlendMode("ADD")
            t.side, t.power, t.speed = side, st[1], st[2]
            Mask(t, HALF, (side - 1) * math.pi)
            t.stop, t.flow = Mask(t, HALF, 0), Mask(t, FLOW, 0)
            cd.glow[#cd.glow + 1] = t
            cd.live[#cd.live + 1] = t
        end
    end
    for i, e in ipairs({ { "edge", EDGE }, { "lip", LIP } }) do
        local t = over:CreateTexture(nil, "ARTWORK", nil, i)
        t:SetAllPoints(over)
        t.turn = Mask(t, e[2], 0)
        cd[e[1]] = t
        cd.live[#cd.live + 1] = t
    end
    cd.lip:SetBlendMode("ADD")
    for _, t in ipairs(cd.live) do t:Hide() end
    cd.sunk = over:CreateTexture(nil, "ARTWORK", nil, 5)
    cd.sunk:SetAllPoints(over)
    V.fills[#V.fills + 1] = cd
end

local function Backdrop(st)
    Glow(st, "round_shade.tga", SHADE, "BACKGROUND", -8, 0.04, 0.028, 0.02, 0.92)
    for i = 1, 2 do
        local t = st:CreateTexture(nil, "BACKGROUND", nil, -7)
        t:SetTexture(FX .. "dialogue_shade.tga")
        if t.SetTextureSliceMargins then t:SetTextureSliceMargins(48, 48, 48, 48) end
        t:SetPoint("TOPLEFT", V, "TOPLEFT", P.RIGHT_X - 44, 20)
        t:SetPoint("BOTTOMRIGHT", V, "BOTTOMRIGHT", 16, -14)
        t:SetAlpha(i == 1 and 1 or CARD_SHADE)
    end
end

local function BuildStage(hall)
    local st = CreateFrame("Frame", nil, V.base)
    st:SetAllPoints(V.base)
    st:SetFrameLevel(V:GetFrameLevel())
    if not hall then Backdrop(st) end
    local box = CreateFrame("Frame", nil, st)
    box:SetSize(WHEEL, WHEEL)
    box:SetPoint("CENTER", V.base, "TOPLEFT", CX, -CY)
    local wheel = box:CreateTexture(nil, "BACKGROUND", nil, -4)
    wheel:SetAllPoints(box)
    C.ApplyTexture(wheel, "skin/10_xp_wheel")
    local light = Glow(st, "soft_light.tga", 520, "ARTWORK", 0, 1, 0.70, 0.34, AURA)
    local round = st:CreateMaskTexture()
    round:SetTexture(DISC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    round:SetPoint("CENTER", box, "CENTER")
    round:SetSize(WHEEL * HOLLOW, WHEEL * HOLLOW)
    if V.flat then light:SetSize(hall.GLOW, hall.GLOW) else light:AddMaskTexture(round) end
    V.aura = light
    V.stage, V.wheelBox = st, box
    box:SetFrameLevel(st:GetFrameLevel())
    V.fills = {}
    Fill(box, st:GetFrameLevel() + 1)
    local front = CreateFrame("Frame", nil, box)
    front:SetAllPoints(box)
    front:SetFrameLevel(V:GetFrameLevel() + 4)
    local rim = front:CreateTexture(nil, "ARTWORK")
    rim:SetAllPoints(front)
    C.ApplyTexture(rim, "skin/10_xp_wheel")
    local hole = front:CreateMaskTexture()
    hole:SetTexture(HOLE, "CLAMP", "CLAMP")
    hole:SetPoint("CENTER", front, "CENTER")
    hole:SetSize(WHEEL, WHEEL)
    rim:AddMaskTexture(hole)
    Fill(front, front:GetFrameLevel() + 1)
    front:Hide()
    if V.flat then box:Hide() end
    V.front, V.hole, V.iris, V.xp, V.xpWant = front, hole, 0, 0, 0
end

P.Toward = Toward

P.BuildStage = function(view, hall)
    V = view
    V.base = V.base or V
    if hall then Bigger(hall.BODY, hall.DROP) end
    if hall and hall.FLAT then
        V.flat, HEAD, CLOSEST, AURA = true, hall.HEAD, hall.CLOSEST, hall.AURA
    end
    BuildStage(hall)
    BuildRing()
end
