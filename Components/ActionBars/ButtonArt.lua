local _, ns = ...

local C = ns.Canvas

local Kit = { NUM = 8 }
ns.ActionBarKit = Kit

Kit.EXIT_BUTTON = {
    func = function() if VehicleExit then VehicleExit() end end,
    texture = ns.Icons.exit,
    tooltip = LEAVE_VEHICLE,
}

local STATE_KEYS = { "SpellHighlightTexture", "Border", "NewActionTexture", "Flash", "CheckedTexture",
                     "PushedTexture", "HighlightTexture" }
local function FitStateTextures(btn)
    local seen = {}
    local function fit(t)
        if not t or seen[t] or not t.ClearAllPoints then return end
        seen[t] = true
        t:ClearAllPoints()
        t:SetAllPoints(btn)
    end
    fit(btn.GetPushedTexture and btn:GetPushedTexture())
    fit(btn.GetHighlightTexture and btn:GetHighlightTexture())
    fit(btn.GetCheckedTexture and btn:GetCheckedTexture())
    for _, k in ipairs(STATE_KEYS) do fit(btn[k]) end
end

local function HexMask(parent, box)
    local m = parent:CreateMaskTexture()
    m:SetTexture(C.SkinTga("hexagon"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    C.Place(m, nil, parent, box)
    return m
end

local function HexButton(btn)
    local mask = btn:CreateMaskTexture()
    mask:SetTexture(C.SkinTga("hexagon"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(btn)
    local seen = {}
    local function Cut(t)
        if not t or seen[t] or not t.AddMaskTexture then return end
        seen[t] = true
        pcall(t.AddMaskTexture, t, mask)
    end
    Cut(btn.icon)
    Cut(btn.GetPushedTexture and btn:GetPushedTexture())
    Cut(btn.GetHighlightTexture and btn:GetHighlightTexture())
    Cut(btn.GetCheckedTexture and btn:GetCheckedTexture())
    for _, k in ipairs(STATE_KEYS) do Cut(btn[k]) end
    local cd = btn.cooldown
    if cd and cd.SetSwipeTexture then
        cd:SetSwipeTexture(C.SkinTga("hexagon"))
        cd:SetSwipeColor(0, 0, 0, 0.8)
        if cd.SetDrawBling then cd:SetDrawBling(false) end
        if cd.SetDrawEdge then cd:SetDrawEdge(false) end
    end
end

local GLOW = "skin/action_glow"
local function CrystalGlow(btn)
    local function put(t, alpha)
        if not t or not C.ApplyTexture(t, GLOW) then return end
        t:SetBlendMode("ADD")
        t:SetVertexColor(1, 1, 1)
        t:SetAlpha(alpha)
        t:ClearAllPoints()
        t:SetAllPoints(btn)
    end
    put(btn.GetHighlightTexture and btn:GetHighlightTexture(), 0.30)
    put(btn.GetPushedTexture and btn:GetPushedTexture(), 0.55)
end

local PRESS = { depth = 0.09, down = 0.05, time = 0.38, damp = 8, swing = 22, flash = 0.42, rim = 0.35 }
local pressed, presser = {}, CreateFrame("Frame")
presser:Hide()

local function PressDraw(p, t)
    local depth, light = 0, 0
    if t < PRESS.time then
        local u = t - PRESS.down
        depth = u < 0 and t / PRESS.down or math.exp(-PRESS.damp * u) * math.cos(PRESS.swing * u)
        light = (1 - t / PRESS.time) ^ 2
    end
    local k = -PRESS.depth * depth
    for tex, r in pairs(p.box) do
        tex:SetVertexOffset(1, r[1] * k, r[4] * k)
        tex:SetVertexOffset(2, r[1] * k, r[2] * k)
        tex:SetVertexOffset(3, r[3] * k, r[4] * k)
        tex:SetVertexOffset(4, r[3] * k, r[2] * k)
    end
    p.flash:SetAlpha(PRESS.flash * light)
    if p.rim then p.rim:SetAlpha(PRESS.rim * light) end
end

presser:SetScript("OnUpdate", function(self, el)
    for p, t in pairs(pressed) do
        t = t + el
        PressDraw(p, t)
        pressed[p] = t < PRESS.time and t or nil
    end
    if not next(pressed) then self:Hide() end
end)

local function PressLight(owner, region, key, sub)
    local t = owner:CreateTexture(nil, "OVERLAY", nil, sub)
    t:SetAllPoints(region)
    C.ApplyTexture(t, key)
    t:SetBlendMode("ADD")
    t:SetVertexColor(1, 0.90, 0.68)
    t:SetAlpha(0)
    return t
end

local function PressPop(btn, back, over, frame, key)
    local icon, p, held = btn.icon, nil, false
    if not (icon and icon.SetVertexOffset) then return end
    local function Build()
        p = { flash = PressLight(btn, btn, GLOW, 6), rim = frame and key and PressLight(over, frame, key, -6), parts = { back }, box = {} }
        for _, owner in ipairs({ btn, over, btn.gkOn }) do
            for _, t in ipairs({ owner:GetRegions() }) do
                if t:GetObjectType() == "Texture" then p.parts[#p.parts + 1] = t end
            end
        end
        for _, t in ipairs(p.parts) do
            if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
        end
    end
    local function Pop()
        if not p then Build() end
        local cx, cy = btn:GetCenter()
        if not cx then return end
        for _, t in ipairs(p.parts) do
            local l, b, w, h = t:GetRect()
            local r = p.box[t] or {}
            if l then r[1], r[2], r[3], r[4] = l - cx, b - cy, l + w - cx, b + h - cy end
            p.box[t] = l and r or nil
        end
        pressed[p] = 0
        presser:Show()
    end
    btn.gkPop = Pop
    btn:HookScript("PostClick", function(_, _, down)
        local again = held and not down
        held = down and true or false
        if not again and icon:IsShown() then Pop() end
    end)
end

local READY = { time = 0.6, least = 2, reach = 0.42, size = 0.95, light = 1, flash = 0.22 }
local LIGHT = ns.API.GetMedia("FX\\soft_light")
local shining, shiner = {}, CreateFrame("Frame")
shiner:Hide()

local function ReadyDraw(r, t)
    local u = math.min(1, t / READY.time)
    local turn = u * u * (3 - 2 * u)
    local angle, w = math.pi * (0.75 - 2 * turn), r.size
    r.mask:SetPoint("CENTER", r.rim, "CENTER", math.cos(angle) * w * READY.reach, math.sin(angle) * w * READY.reach)
    local light = math.sin(math.pi * u)
    r.rim:SetAlpha(READY.light * math.min(1, light * 1.6))
    r.flash:SetAlpha(READY.flash * light)
end

shiner:SetScript("OnUpdate", function(self, el)
    for r, t in pairs(shining) do
        t = t + el
        ReadyDraw(r, t)
        shining[r] = t < READY.time and t or nil
    end
    if not next(shining) then self:Hide() end
end)

local function Shine(btn, over, frame, key)
    if not (ns.API.Juice() and btn:IsVisible()) then return end
    local r = btn.gkReady
    if not r then
        r = { rim = PressLight(over, frame, key, -5), flash = PressLight(btn, btn, GLOW, 5) }
        r.mask = over:CreateMaskTexture()
        r.mask:SetTexture(LIGHT, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        r.rim:AddMaskTexture(r.mask)
        btn.gkReady = r
    end
    r.size = math.max(1, frame:GetWidth())
    r.mask:SetSize(r.size * READY.size, r.size * READY.size)
    shining[r] = 0
    ReadyDraw(r, 0)
    shiner:Show()
end

local function Ready(btn, over, frame, key)
    local cd = btn.cooldown
    if not (cd and frame and key and btn.GetCooldownInfo) then return end
    local since, held
    local function Name() return tostring(btn._state_type) .. ":" .. tostring(btn._state_action) end
    local function Done()
        local own = since and held == Name() and GetTime() - since >= READY.least
        since = nil
        if own then Shine(btn, over, frame, key) end
    end
    local function Read()
        local info = btn:GetCooldownInfo()
        if not info then return "off" end
        if info.isActive ~= nil then return not info.isActive and "off" or info.isOnGCD and "short" or "on" end
        if not ns.API.IsSafeNumber(info.duration) or info.duration <= 0 then return "off" end
        return info.duration > READY.least and "on" or "short"
    end
    local function Watch()
        local ok, state = pcall(Read)
        if not ok then since = nil return end
        if state == "off" then
            if since then Done() end
        elseif state == "on" and (not since or held ~= Name()) then
            since, held = GetTime(), Name()
        end
    end
    for _, method in ipairs({ "SetCooldown", "SetCooldownFromDurationObject", "Clear" }) do
        if cd[method] then hooksecurefunc(cd, method, Watch) end
    end
    btn.gkCooled = Done
end

local HEX_GLOW, HEX_GLOW_SPAN = ns.API.GetMedia("FX\\hex_glow"), 256 / 172
local PROC_COLOR, ASSIST_COLOR = { 1, 0.80, 0.30 }, { 0.35, 0.75, 1 }
local function HexGlow(btn, fe, color, level, low)
    local f = CreateFrame("Frame", nil, btn)
    f:Hide()
    f:SetPoint("CENTER")
    f:SetSize(fe.w * HEX_GLOW_SPAN, fe.h * HEX_GLOW_SPAN)
    f:SetFrameLevel(btn:GetFrameLevel() + level)
    f:EnableMouse(false)
    local t = f:CreateTexture(nil, "OVERLAY")
    t:SetAllPoints(f)
    t:SetTexture(HEX_GLOW)
    t:SetBlendMode("ADD")
    t:SetVertexColor(color[1], color[2], color[3])
    local pulse = f:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local a = pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(low)
    a:SetDuration(0.45)
    a:SetSmoothing("IN_OUT")
    f.Flipbook = { Anim = pulse }
    return f
end

local LBG = LibStub("LibButtonGlow-1.0", true)
local function SquareAway(btn)
    local o = btn.__LBGoverlay
    if not o then return end
    if o.animIn then o.animIn:Stop() end
    btn.__LBGoverlay = nil
    o:Hide()
    if LBG.unusedOverlays then table.insert(LBG.unusedOverlays, o) end
end

local procHooked
local function WatchProcs()
    if procHooked or not (LBG and LBG.ShowOverlayGlow and LBG.HideOverlayGlow) then return end
    procHooked = true
    hooksecurefunc(LBG, "ShowOverlayGlow", function(btn)
        local f = btn and btn.gkProc
        if not f then return end
        SquareAway(btn)
        if not f:IsShown() then
            f:Show()
            f.Flipbook.Anim:Play()
        end
    end)
    hooksecurefunc(LBG, "HideOverlayGlow", function(btn)
        local f = btn and btn.gkProc
        if f and f:IsShown() then
            f.Flipbook.Anim:Stop()
            f:Hide()
        end
    end)
end

local function HexGlows(btn, fe)
    btn.gkProc = HexGlow(btn, fe, PROC_COLOR, 5, 0.45)
    btn.AssistedCombatHighlightFrame = HexGlow(btn, fe, ASSIST_COLOR, 6, 0.35)
    WatchProcs()
end

local ASSIST = "ActionBarButtonAssistedCombatHighlightTemplate"
local function AssistGlow(btn, out)
    if not (_G.AssistedCombatManager and C_XMLUtil and C_XMLUtil.GetTemplateInfo(ASSIST)) then return end
    if btn.AssistedCombatHighlightFrame then return end
    local f = CreateFrame("Frame", nil, btn, ASSIST)
    f:Hide()
    f:SetPoint("CENTER")
    f:SetScale(btn:GetWidth() * out / 43)
    f:SetFrameLevel(btn:GetFrameLevel() + 10)
    if f.Flipbook and f.Flipbook.Anim then
        f.Flipbook.Anim:Play()
        f.Flipbook.Anim:Stop()
    end
    btn.AssistedCombatHighlightFrame = f
end

local CD_SIZE = 17
local CD_LOW = 5000
local CD_RED = { 1, 0.35, 0.25 }
local cdActive = {}
local cdTicker

local function CooldownText(btn)
    local cd = btn.cooldown
    local fs = cd and cd.GetCountdownFontString and cd:GetCountdownFontString()
    if not fs then return end
    if btn.config then btn.config.cooldownCount = true end
    cd:SetHideCountdownNumbers(false)
    C.StyleText(fs, CD_SIZE)
    C.Paint(fs, "title")
    btn.cdText = fs
    local function Start()
        cdActive[btn] = true
        if cdTicker then cdTicker:Show() end
    end
    for _, set in ipairs({ "SetCooldown", "SetCooldownFromDurationObject" }) do
        if cd[set] then hooksecurefunc(cd, set, Start) end
    end
    Start()
end

local function CooldownTicker()
    local API, wait = ns.API, 0
    local f = CreateFrame("Frame", "GonkastUICooldownWatch")
    cdTicker = f
    f:SetScript("OnUpdate", function(_, elapsed)
        wait = wait - elapsed
        if wait > 0 then return end
        wait = 0.1
        local now = GetTime() * 1000
        for btn in pairs(cdActive) do
            local cd = btn.cooldown
            local ok, shown = pcall(cd.IsShown, cd)
            if ok and API.IsSafeBool(shown) and shown then
                local okT, start, dur = pcall(cd.GetCooldownTimes, cd)
                local low = okT and API.IsSafeNumber(start) and API.IsSafeNumber(dur) and dur > 0 and start + dur - now < CD_LOW
                if low ~= btn.cdLow then
                    btn.cdLow = low
                    if low then btn.cdText:SetTextColor(CD_RED[1], CD_RED[2], CD_RED[3]) else C.Paint(btn.cdText, "title") end
                end
            else
                if btn.cdLow then
                    btn.cdLow = false
                    C.Paint(btn.cdText, "title")
                end
                if ok and API.IsSafeBool(shown) then
                    cdActive[btn] = nil
                    if btn.gkCooled then btn.gkCooled() end
                end
            end
        end
        if not next(cdActive) then f:Hide() end
    end)
end

local function IconBox(e, frameTex)
    local _, _, _, _, _, t = C.Texture(frameTex)
    local r = t and t.rect or { x = 0.18, y = 0.18, w = 0.63, h = 0.64 }
    return { x = e.x + r.x * e.w, y = e.y + r.y * e.h, w = r.w * e.w, h = r.h * e.h }
end

local function ShortKey(key)
    if not key then return "" end
    local s = GetBindingText and GetBindingText(key, true) or key
    s = s:gsub("SHIFT%-", "s"):gsub("CTRL%-", "c"):gsub("ALT%-", "a")
    s = s:gsub("Mouse Button ", "M"):gsub("Middle Mouse", "M3"):gsub("Num Pad ", "N")
    return s
end

local function BindKey(binding)
    if ns.Pad and not ns.Pad.InUse() then return ns.Pad.BoardKey(binding) end
    return (GetBindingKey(binding))
end

local function OwnKey(binding, name)
    local board = ns.Pad and not ns.Pad.InUse()
    for _, key in ipairs({ GetBindingKey(binding) }) do
        if key ~= "" and not (board and (key:find("^PAD") or key:find("%-PAD"))) then
            local owner = (GetBindingAction(key, true) or ""):match("^CLICK (GonkastUI[^:]+)")
            if not owner or owner == name then return ShortKey(key) end
        end
    end
    return ""
end

local function KeyText(fs, binding)
    local pad = ns.Pad and ns.Pad.Key(binding)
    if fs.__gonkFixed then fs:SetWidth(pad and 0 or fs.__gonkFixed) end
    fs:SetText(pad or ShortKey(BindKey(binding)))
end

Kit.FitStateTextures = FitStateTextures
Kit.HexMask = HexMask
Kit.HexButton = HexButton
Kit.CrystalGlow = CrystalGlow
Kit.PressPop = PressPop
Kit.Ready = Ready
Kit.HexGlows = HexGlows
Kit.AssistGlow = AssistGlow
Kit.CooldownText = CooldownText
Kit.CooldownTicker = CooldownTicker
Kit.IconBox = IconBox
Kit.ShortKey = ShortKey
Kit.BindKey = BindKey
Kit.OwnKey = OwnKey
Kit.KeyText = KeyText
