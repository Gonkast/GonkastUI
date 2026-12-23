local _, ns = ...

local M = ns:NewModule("ActionBars")
M.label = "Action bar"
M.standDowns = { "MyCustomFrames", "Bartender4", "Dominos" }
M.defaults = { profile = {
    pages = 3,
    modGems = true,
    mouseHold = true,
    comb = true,
} }

local C = ns.Canvas
local LAB = LibStub("LibActionButton-1.0", true)
local NUM = 8

local HEX = "skin/hex_frame"
local COMB = { x = 960, y = 928, w = 62, stepX = 64, stepY = 56, hub = 45 }
local comb

M.CombBox = function(i)
    local _, _, _, _, _, t = C.Texture(HEX)
    local h = COMB.w * (t and t.h / t.w or 87 / 76)
    local row, col = math.floor((i - 1) / 4), (i - 1) % 4
    local left = COMB.x - (3.5 * COMB.stepX + COMB.w) / 2
    return { x = left + (col + row / 2) * COMB.stepX, y = COMB.y + row * COMB.stepY, w = COMB.w, h = h }
end

M.CombHub = function(pm)
    local a, z = M.CombBox(1), M.CombBox(NUM)
    return a.x - COMB.hub - (pm.x + pm.w / 2), (a.y + z.y + z.h) / 2 - (pm.y + pm.h / 2)
end

local function MoveToComb()
    local pm = C.Get("actionbar-page-medallion")
    if not pm then return end
    comb = true
    local dx, dy = M.CombHub(pm)
    for _, n in ipairs({ "medallion", "number", "up", "down", "dot-1", "dot-2", "dot-3" }) do
        local e = C.Get("actionbar-page-" .. n)
        if e then
            local m = {}
            for k, v in pairs(e) do m[k] = v end
            m.x, m.y = e.x + dx, e.y + dy
            C.Override("actionbar-page-" .. n, m)
        end
    end
    for i = 1, NUM do
        local b, key = M.CombBox(i), C.Get("action-" .. i .. "-key")
        C.Override("action-" .. i, b)
        C.Override("action-" .. i .. "-frame", { x = b.x, y = b.y, w = b.w, h = b.h, tex = HEX })
        if key then
            C.Override("action-" .. i .. "-key", { x = b.x, y = b.y + 7, w = b.w, h = 0, font = key.font, align = "CENTER" })
        end
    end
end

local EXIT_BUTTON = {
    func = function() if VehicleExit then VehicleExit() end end,
    texture = "Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up",
    tooltip = LEAVE_VEHICLE,
}

local PAGE_SNIPPET = [[
    if newstate == "possess" or newstate == "dragon" or newstate == "11" then
        if HasVehicleActionBar() then
            newstate = GetVehicleBarIndex()
        elseif HasOverrideActionBar() then
            newstate = GetOverrideBarIndex()
        elseif HasTempShapeshiftActionBar() then
            newstate = GetTempShapeshiftBarIndex()
        elseif HasBonusActionBar() then
            newstate = GetBonusBarIndex()
        else
            newstate = nil
        end
        if not newstate then newstate = 12 end
    end
    self:SetAttribute("state", newstate)
    control:ChildUpdate("state", newstate)
]]
local HOLD_SNIPPET = [[
    if newstate ~= "possess" and newstate ~= "dragon" and newstate ~= "11" then
        local third = self:GetAttribute("hold1") or self:GetAttribute("hold4")
            or self:GetAttribute("altkey") and SecureCmdOptionParse("[mod:alt]1;0") == "1"
        local fourth = self:GetAttribute("hold2") or self:GetAttribute("hold3")
        if third or fourth then
            local shift = SecureCmdOptionParse("[mod:shift]1;0") == "1"
            local ctrl = SecureCmdOptionParse("[mod:ctrl]1;0") == "1"
            local pair
            if shift and ctrl then pair = "6"
            elseif third and fourth then pair = self:GetAttribute("pair5")
            elseif shift then pair = self:GetAttribute(third and "pair1" or "pair2")
            elseif ctrl then pair = self:GetAttribute(third and "pair3" or "pair4") end
            newstate = pair or (fourth and "5" or "4")
        end
    end
]] .. PAGE_SNIPPET

local STANCE_INDEX = {
    DRUID = { cat = 1, bear = 3, moonkin = 4 },
    ROGUE = { stealth = 1 },
    EVOKER = { soar = 1 },
    WARRIOR = ns.IsForever and { battle = 1, def = 2, berserker = 3 } or nil,
}
local STANCE_PAGES = {
    DRUID = { bear = 9, cat = 7, prowl = 8 },
    ROGUE = { stealth = 7 },
    EVOKER = { soar = 7 },
    WARRIOR = ns.IsForever and { battle = 7, def = 8, berserker = 9 } or nil,
}

local MODS = { "ALT-CTRL-SHIFT-", "ALT-CTRL-", "ALT-SHIFT-", "CTRL-SHIFT-", "ALT-", "CTRL-", "SHIFT-" }

local PAIRS = 5

local function ExtraPages()
    local pages = {}
    for i = 5, 7 do
        if _G["MultiBar" .. i] then pages[#pages + 1] = i + 8 end
    end
    local _, class = UnitClass("player")
    local used = { [10] = class == "DRUID" }
    for _, page in pairs(STANCE_PAGES[class] or {}) do used[page] = true end
    for page = 10, 7, -1 do
        if not used[page] then pages[#pages + 1] = page end
    end
    return pages
end

local function ModConditions(alt)
    local s = "[mod:shift,mod:ctrl]6;"
    if alt then
        local pages = ExtraPages()
        if pages[1] then s = s .. ("[mod:shift,mod:alt]%d;"):format(pages[1]) end
        if pages[3] then s = s .. ("[mod:ctrl,mod:alt]%d;"):format(pages[3]) end
        s = s .. "[mod:alt]4;"
    end
    return s .. "[mod:ctrl]3;[mod:shift]2;"
end

local function PageDriver(dynamic, keys)
    local _, class = UnitClass("player")
    local s = "[vehicleui][overridebar][possessbar][shapeshift]possess;[bonusbar:5]dragon;"
    if dynamic then
        s = s .. ModConditions(keys)
    else
        for i = 2, 6 do s = s .. ("[bar:%d]%d;"):format(i, i) end
    end
    local idx, pages = STANCE_INDEX[class], STANCE_PAGES[class]
    if idx and pages then
        if class == "DRUID" then s = s .. ("[bonusbar:%d,stealth:1]%d;"):format(idx.cat, pages.prowl) end
        for id, bonus in pairs(idx) do
            if pages[id] then s = s .. ("[bonusbar:%d]%d;"):format(bonus, pages[id]) end
        end
    end
    return s .. "1"
end

local hider = CreateFrame("Frame")
hider:Hide()

local function PurgeKey(t, k)
    t[k] = nil
    local c = 42
    repeat
        if t[c] == nil then t[c] = nil end
        c = c + 1
    until issecurevariable(t, k)
end

local function HideBarFrame(frame, clearEvents)
    if not frame then return end
    if clearEvents then frame:UnregisterAllEvents() end
    if frame.system then PurgeKey(frame, "isShownExternal") end
    if frame.HideBase then frame:HideBase() else frame:Hide() end
    frame:SetParent(hider)
end

local function HideBlizzard()
    HideBarFrame(_G.MainMenuBar, false)
    HideBarFrame(_G.MainActionBar, false)
    HideBarFrame(_G.BagsBar, true)
    for _, n in ipairs({ "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft", "MultiBarRight",
                         "MultiBar5", "MultiBar6", "MultiBar7" }) do
        HideBarFrame(_G[n], true)
    end
    for i = 1, 12 do
        for _, pre in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
                               "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button",
                               "MultiBar6Button", "MultiBar7Button" }) do
            local b = _G[pre .. i]
            if b then
                b:Hide()
                b:UnregisterAllEvents()
                b:SetAttribute("statehidden", true)
            end
        end
    end
    if _G.MainMenuBar then
        for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID" }) do
            pcall(_G.MainMenuBar.UnregisterEvent, _G.MainMenuBar, e)
        end
    end
end

local function CountPos()
    local e = C.Get("action-4-charges")
    return {
        font = { font = C.FontPath(), size = e and e.font or 11, flags = "OUTLINE" },
        color = C.Color("text"),
        position = { anchor = comb and "BOTTOM" or "BOTTOMRIGHT", relAnchor = comb and "BOTTOM" or "BOTTOMRIGHT", offsetX = comb and 0 or -1, offsetY = 2 },
        justifyH = comb and "CENTER" or "RIGHT",
    }
end

local function ButtonConfig(i)
    return {
        outOfRangeColoring = "button",
        tooltip = "enabled",
        showGrid = true,
        colors = { range = { 0.8, 0.1, 0.1 }, mana = { 0.5, 0.5, 1.0 } },
        hideElements = { macro = true, hotkey = true, equipped = false, border = false, borderIfEmpty = true },
        keyBoundTarget = "ACTIONBUTTON" .. i,
        keyBoundClickButton = "Keybind",
        flyoutDirection = "UP",
        actionButtonUI = true,
        text = {
            count = CountPos(),
        },
    }
end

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
    btn:HookScript("PostClick", function(_, _, down)
        local again = held and not down
        held = down and true or false
        if again or not icon:IsShown() then return end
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
    end)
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

local KEY_SIZE = 12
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
                if ok and API.IsSafeBool(shown) then cdActive[btn] = nil end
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

local function KeyText(fs, binding)
    local pad = ns.Pad and ns.Pad.Key(binding)
    if fs.__gonkFixed then fs:SetWidth(pad and 0 or fs.__gonkFixed) end
    fs:SetText(pad or ShortKey(BindKey(binding)))
end

local MOD_GEM_SIZE, MOD_GEM_STEP, MOD_GEM_X = 32, 19, -10

local function PlaceModGem(self, g)
    local pm, k = C.Get("actionbar-page-medallion"), MOD_GEM_SIZE
    C.Place(g, nil, self.bar, {
        x = pm.x + pm.w / 2 + MOD_GEM_X + g.x * MOD_GEM_STEP - k / 2,
        y = pm.y + pm.h / 2 + g.y * MOD_GEM_STEP - k / 2, w = k, h = k,
    })
end

local function UpdateKeys(self)
    for i, btn in ipairs(self.buttons) do
        if btn.keyText then
            local b = btn.__binding or ("ACTIONBUTTON" .. i)
            local c = ns.Pad and ns.Pad.InUse() and self.padChord and self.padChord[b]
            if c then
                local fs = btn.keyText
                if fs.__gonkFixed then fs:SetWidth(0) end
                fs:SetText(ns.Pad.Icon(c.key, c.mod) or ShortKey(c.mod .. c.key))
            elseif self.plainKeys and self.plainKeys[i] then
                KeyText(btn.keyText, b)
                btn.keyText:SetText(ShortKey(self.plainKeys[i]))
            else
                KeyText(btn.keyText, b)
            end
        end
    end
end

local PET_NUM = 10
local PET_SIZE, PET_STEP, PET_GAP = 36, 38, 14
local PET_FRAME = "skin/04_square_frame"
local petAutocast

local function PetBox(i)
    if comb then
        local a, z = M.CombBox(1), M.CombBox(NUM)
        local c, r = (i - 1) % 5, math.floor((i - 1) / 5)
        return { x = z.x + z.w + 14 + c * 34, y = (a.y + z.y + z.h) / 2 - 32 + r * 34, w = 30, h = 30 }
    end
    if C.BarMode() == "stacked" then
        local a1 = C.Get("action-1")
        local cx = 960
        if a1 then local a8 = C.Get("action-" .. NUM) or a1; cx = (a1.x + a8.x + a8.w) / 2 end
        local left = cx - ((12 - 1) * 50 + 42) / 2 - 14 - (5 * 34 - 4)
        local top = (a1 and a1.y or 946) + 44
        local c, r = (i - 1) % 5, math.floor((i - 1) / 5)
        return { x = left + c * 34, y = top + r * 34, w = 30, h = 30 }
    end
    local e = C.Get("pet-" .. i)
    if e and C.Layout() == "plates" then
        local a1, a8 = C.Get("action-1"), C.Get("action-" .. NUM)
        local p1, pn = C.Get("pet-1"), C.Get("pet-" .. PET_NUM)
        if a1 and a8 and p1 and pn then
            local dx = (a1.x + a8.x + a8.w) / 2 - (p1.x + pn.x + pn.w) / 2
            return { x = e.x + dx, y = e.y, w = e.w, h = e.h }
        end
    end
    if e then return e end
    local last = C.Get("action-" .. NUM) or { x = 1153, y = 975, w = 50, h = 50 }
    return { x = last.x + last.w + PET_GAP + (i - 1) * PET_STEP, y = last.y + last.h - PET_SIZE,
             w = PET_SIZE, h = PET_SIZE }
end

local function ShowAutoCastEnabled(overlay, on)
    if petAutocast then
        if on then petAutocast:AddActiveShine(overlay) else petAutocast:RemoveActiveShine(overlay) end
    end
    for _, sparkle in ipairs(overlay.sparkles or {}) do sparkle:SetShown(on) end
end

local function PetUpdate(b)
    local name, texture, isToken, isActive, autoCastAllowed, autoCastEnabled = GetPetActionInfo(b.id)
    if isToken then
        b.icon:SetTexture(_G[texture])
        b.tooltipName = _G[name]
    else
        b.icon:SetTexture(texture)
        b.tooltipName = name
    end
    b.isToken = isToken
    b:SetChecked(isActive and true or false)
    if b.AutoCastOverlay then
        b.AutoCastOverlay:SetShown(autoCastAllowed and true or false)
        b.AutoCastOverlay:ShowAutoCastEnabled(autoCastEnabled and true or false)
    elseif b.AutoCastable then
        b.AutoCastable:SetShown(autoCastAllowed and true or false)
        if b.AutoCastShine then
            if autoCastAllowed and autoCastEnabled then AutoCastShine_AutoCastStart(b.AutoCastShine)
            else AutoCastShine_AutoCastStop(b.AutoCastShine) end
        end
    end
    if texture then
        b.icon:SetDesaturated(not GetPetActionsUsable())
        b.icon:Show()
    else
        b.icon:Hide()
    end
    local start, duration, enable = GetPetActionCooldown(b.id)
    if b.cooldown then CooldownFrame_Set(b.cooldown, start, duration, enable) end
end

local function PetUpdateAll(self)
    for _, b in ipairs(self.petButtons or {}) do pcall(PetUpdate, b) end
end

local function PetKeys(self)
    for i, b in ipairs(self.petButtons or {}) do
        if b.HotKey then b.HotKey:SetText(ns.Pad and ns.Pad.Key("BONUSACTIONBUTTON" .. i) or ShortKey(BindKey("BONUSACTIONBUTTON" .. i))) end
    end
end

local function PetDrag(b)
    if InCombatLockdown() then return end
    local locked = GetCVarBool and GetCVarBool("lockActionBars")
    if not locked or IsModifiedClick("PICKUPACTION") then
        b:SetChecked(false)
        PickupPetAction(b.id)
        PetUpdate(b)
    end
end

local function PetReceive(b)
    if InCombatLockdown() then return end
    if GetCursorInfo() == "petaction" then
        b:SetChecked(false)
        PickupPetAction(b.id)
        PetUpdate(b)
    end
end

local function MakePetButton(bar, i)
    local box = PetBox(i)
    local ib = IconBox(box, PET_FRAME)
    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.Place(bg, nil, bar, ib)
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    local b = CreateFrame("CheckButton", "GonkastUIPetButton" .. i, bar, "PetActionButtonTemplate")
    b.id = i
    b:SetID(i)
    b:UnregisterAllEvents()
    b:SetScript("OnEvent", nil)
    C.Place(b, nil, bar, ib)
    local nt = b:GetNormalTexture()
    if nt then nt:SetAlpha(0) end
    if b.SlotBackground then b.SlotBackground:SetAlpha(0) end
    if b.SlotArt then b.SlotArt:SetAlpha(0) end
    if b.IconMask and b.icon.RemoveMaskTexture then b.icon:RemoveMaskTexture(b.IconMask) end
    b.icon:ClearAllPoints()
    b.icon:SetAllPoints(b)
    local u, v = 0.42, 0.42
    if ib.w > ib.h then v = v * ib.h / ib.w else u = u * ib.w / ib.h end
    b.icon:SetTexCoord(0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v)
    FitStateTextures(b)
    CrystalGlow(b)
    if b.cooldown then
        b.cooldown:ClearAllPoints()
        b.cooldown:SetAllPoints(b)
    end
    if b.AutoCastOverlay then b.AutoCastOverlay.ShowAutoCastEnabled = ShowAutoCastEnabled end
    local over = CreateFrame("Frame", nil, bar)
    C.Place(over, nil, bar, box)
    over:SetFrameLevel(b:GetFrameLevel() + 3)
    local ft = over:CreateTexture(nil, "ARTWORK")
    ft:SetAllPoints(over)
    C.ApplyTexture(ft, PET_FRAME)
    b.gkOver = over
    PressPop(b, bg, over, ft, PET_FRAME)
    if b.HotKey then
        b.HotKey:SetParent(over)
        b.HotKey:SetDrawLayer("OVERLAY")
        b.HotKey:ClearAllPoints()
        b.HotKey:SetPoint("TOPRIGHT", over, "TOPRIGHT", -5, -4)
        b.HotKey:SetJustifyH("RIGHT")
        C.StyleText(b.HotKey, C.TEXT.small)
        C.Paint(b.HotKey, "text")
    end
    b:SetScript("OnDragStart", PetDrag)
    b:SetScript("OnReceiveDrag", PetReceive)
    return b
end

local function BuildPetBar(self, g)
    if not (_G.GetPetActionInfo and CreateFrame) then return end
    if AutoCastOverlayManagerMixin and not petAutocast then
        petAutocast = CreateFrame("Frame")
        Mixin(petAutocast, AutoCastOverlayManagerMixin)
        petAutocast:OnLoad()
        petAutocast:SetScript("OnUpdate", petAutocast.OnUpdate)
    end
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for i = 1, PET_NUM do
        local e = PetBox(i)
        x0, y0 = math.min(x0, e.x), math.min(y0, e.y)
        x1, y1 = math.max(x1, e.x + e.w), math.max(y1, e.y + e.h)
    end
    local bar = CreateFrame("Frame", "GonkastUIPetBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, { x = x0, y = y0, w = x1 - x0, h = y1 - y0 })
    self.petBar = bar
    self.petButtons = {}
    for i = 1, PET_NUM do
        local ok, b = pcall(MakePetButton, bar, i)
        if ok and b then self.petButtons[i] = b end
    end
    RegisterStateDriver(bar, "visibility", "[petbattle][vehicleui][overridebar][possessbar] hide; [@pet,dead] hide; [pet] show; hide")
    if ns.Blizzard then
        ns.Blizzard.Hide("PetActionBar", "silent")
        for i = 1, PET_NUM do ns.Blizzard.Hide("PetActionButton" .. i, "alpha") end
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "PLAYER_FARSIGHT_FOCUS_CHANGED",
                         "UNIT_PET", "UNIT_FLAGS", "PET_BAR_UPDATE", "PET_BAR_UPDATE_COOLDOWN",
                         "PET_BAR_UPDATE_USABLE", "PET_UI_UPDATE", "PLAYER_TARGET_CHANGED",
                         "UPDATE_VEHICLE_ACTIONBAR", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_ENTERING_WORLD" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "pet")
    ev:SetScript("OnEvent", function(_, event, unit)
        if (event == "UNIT_FLAGS" or event == "UNIT_AURA") and unit ~= "pet" then return end
        if event == "UNIT_PET" and unit ~= "player" then return end
        PetUpdateAll(self)
    end)
    PetUpdateAll(self)
end

local STANCE_NUM = 10
local PET_CLASS = { HUNTER = true, WARLOCK = true, DEATHKNIGHT = true, MAGE = true }

local function StanceBox(i, n)
    if comb then return PetBox(i) end
    if C.BarMode() == "stacked" then
        local row = math.floor((i - 1) / 5)
        local inRow = math.min(5, n - row * 5)
        return PetBox(row * 5 + 5 - inRow + (i - 1) % 5 + 1)
    end
    local p, a1, a8 = PetBox(1), C.Get("action-1"), C.Get("action-" .. NUM)
    local step = PetBox(2).x - p.x
    local cx = a1 and a8 and (a1.x + a8.x + a8.w) / 2 or 960
    return { x = cx - ((n - 1) * step + p.w) / 2 + (i - 1) * step, y = p.y, w = p.w, h = p.h }
end

local function StanceUpdate(b)
    local texture, active, castable = GetShapeshiftFormInfo(b:GetID())
    b.icon:SetTexture(texture)
    b.icon:SetDesaturated(not castable)
    b:SetChecked(false)
    b.gkOn:SetShown(active and true or false)
    local v = active and 1 or 0.7
    b.icon:SetVertexColor(v, v, v)
    if b.cooldown and GetShapeshiftFormCooldown then
        local start, duration = GetShapeshiftFormCooldown(b:GetID())
        b.cooldown:SetCooldown(start, duration)
    end
end

local function StanceUpdateAll(self)
    for i = 1, self.stanceCount or 0 do pcall(StanceUpdate, self.stanceButtons[i]) end
end

local function StanceKeys(self)
    for i, b in ipairs(self.stanceButtons or {}) do
        local cmd = "SHAPESHIFTBUTTON" .. i
        b.keyText:SetText(ns.Pad and ns.Pad.Key(cmd) or ShortKey(BindKey(cmd)))
    end
end

local function MakeStanceButton(bar, i)
    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    local b = CreateFrame("CheckButton", "GonkastUIStanceButton" .. i, bar, "ActionButtonTemplate, SecureActionButtonTemplate")
    b:SetID(i)
    b:SetAttribute("type", "spell")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.icon = b.icon or b:CreateTexture(nil, "ARTWORK")
    local nt = b:GetNormalTexture()
    if nt then nt:SetAlpha(0) end
    if b.SlotBackground then b.SlotBackground:SetAlpha(0) end
    if b.SlotArt then b.SlotArt:SetAlpha(0) end
    if b.IconMask and b.icon.RemoveMaskTexture then b.icon:RemoveMaskTexture(b.IconMask) end
    b.icon:ClearAllPoints()
    b.icon:SetAllPoints(b)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.icon:Show()
    FitStateTextures(b)
    CrystalGlow(b)
    if b.cooldown then
        b.cooldown:ClearAllPoints()
        b.cooldown:SetAllPoints(b)
    end
    local over = CreateFrame("Frame", nil, bar)
    over:SetFrameLevel(b:GetFrameLevel() + 3)
    local box = StanceBox(1, 1)
    over:SetSize(box.w, box.h)
    local ft = over:CreateTexture(nil, "ARTWORK")
    ft:SetAllPoints(over)
    C.ApplyTexture(ft, PET_FRAME)
    C.Shadow(over, over, PET_FRAME)
    C.InnerShadow(over, ft, PET_FRAME, "ARTWORK", -1)
    local on = CreateFrame("Frame", nil, over)
    on:SetAllPoints(over)
    local c = C.SELECT_COLOR
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = on:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(c[1], c[2], c[3], 0.95)
        t:SetPoint(e[1], b, e[1])
        t:SetPoint(e[2], b, e[2])
        if e[1]:sub(1, 3) == e[2]:sub(1, 3) then t:SetHeight(2) else t:SetWidth(2) end
    end
    on:Hide()
    local key = over:CreateFontString(nil, "OVERLAY")
    C.StyleText(key, C.TEXT.small)
    C.Paint(key, "text")
    key:SetPoint("TOPRIGHT", over, "TOPRIGHT", -5, -4)
    key:SetJustifyH("RIGHT")
    if b.HotKey then b.HotKey:SetAlpha(0) end
    b.gkOver, b.gkBack, b.gkOn, b.keyText = over, bg, on, key
    b:SetScript("PostClick", function() b:SetChecked(false) end)
    PressPop(b, bg, over, ft, PET_FRAME)
    b:SetScript("OnEnter", function()
        if not GameTooltip then return end
        GameTooltip_SetDefaultAnchor(GameTooltip, b)
        GameTooltip:SetShapeshift(i)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return b
end

local function StanceLayout(self)
    if InCombatLockdown() then self.pendingStances = true return end
    self.pendingStances = false
    local n = math.min(GetNumShapeshiftForms() or 0, #self.stanceButtons)
    self.stanceCount = n
    local bar = self.stanceBar
    if n > 0 then
        local a, z = StanceBox(1, n), StanceBox(n, n)
        local x0, x1 = a.x, z.x + z.w
        if n > 5 and comb then x1 = StanceBox(5, n).x + a.w; x0 = a.x
        elseif n > 5 and C.BarMode() == "stacked" then x1 = StanceBox(5, n).x + a.w; x0 = math.min(x0, StanceBox(6, n).x) end
        C.Place(bar, nil, bar:GetParent(), { x = x0, y = a.y, w = x1 - x0, h = z.y + z.h - a.y })
    end
    for i, b in ipairs(self.stanceButtons) do
        local shown = i <= n
        if shown then
            local box = StanceBox(i, n)
            local ib = IconBox(box, PET_FRAME)
            C.Place(b, nil, bar, ib)
            C.Place(b.gkBack, nil, bar, ib)
            C.Place(b.gkOver, nil, bar, box)
            local _, _, _, spell = GetShapeshiftFormInfo(i)
            b:SetAttribute("spell", spell)
        end
        b:SetShown(shown)
        b.gkBack:SetShown(shown)
        b.gkOver:SetShown(shown)
    end
    StanceUpdateAll(self)
end

local function BuildStanceBar(self, g)
    local _, class = UnitClass("player")
    if PET_CLASS[class] or not (_G.GetNumShapeshiftForms and _G.GetShapeshiftFormInfo) then return end
    local bar = CreateFrame("Frame", "GonkastUIStanceBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, StanceBox(1, 1))
    self.stanceBar, self.stanceButtons = bar, {}
    for i = 1, STANCE_NUM do
        local ok, b = pcall(MakeStanceButton, bar, i)
        if not ok then break end
        self.stanceButtons[i] = b
    end
    RegisterStateDriver(bar, "visibility", "[petbattle][vehicleui][overridebar][possessbar] hide; [@pet,dead] show; [pet] hide; show")
    if ns.Blizzard then
        ns.Blizzard.Hide("StanceBar", "silent")
        for i = 1, STANCE_NUM do ns.Blizzard.Hide("StanceButton" .. i, "alpha") end
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_SHAPESHIFT_FORMS", "UPDATE_SHAPESHIFT_FORM",
                         "UPDATE_SHAPESHIFT_USABLE", "UPDATE_SHAPESHIFT_COOLDOWN", "PLAYER_REGEN_ENABLED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_ENTERING_WORLD" or event == "UPDATE_SHAPESHIFT_FORMS"
            or (event == "PLAYER_REGEN_ENABLED" and self.pendingStances) then
            StanceLayout(self)
        else StanceUpdateAll(self) end
    end)
    StanceLayout(self)
end

local function PadKey(self, key)
    return self.dynamic and (_G.ConsolePort or self.padHold) and (key:find("^PAD") or key:find("%-PAD")) and true or false
end

local HOLD_KEYS = {
    { name = "GonkastUIMouseHold4", key = "BUTTON4" },
    { name = "GonkastUIMouseHold5", key = "BUTTON5" },
    { name = "GonkastUIPadFourth" },
    { name = "GonkastUIPadThird" },
}
local HOLD_CLICK = [[
    owner:SetAttribute("hold" .. self:GetAttribute("holdslot"), down and "1" or nil)
    local held = "0"
    for i = 1, 4 do
        if owner:GetAttribute("hold" .. i) then held = held .. i end
    end
    owner:SetAttribute("state-hold", held)
]]

local function BuildHolds(self)
    for i, h in ipairs(HOLD_KEYS) do
        local b = CreateFrame("Button", h.name, UIParent, "SecureActionButtonTemplate")
        b:RegisterForClicks("AnyDown", "AnyUp")
        b:Hide()
        b:SetAttribute("holdslot", tostring(i))
        SecureHandlerWrapScript(b, "OnClick", self.bar, HOLD_CLICK)
    end
end

local function ClearHolds(self)
    for i = 1, #HOLD_KEYS do self.bar:SetAttribute("hold" .. i, nil) end
    self.bar:SetAttribute("state-hold", "0")
end

local function BindHolds(self)
    for _, h in ipairs(HOLD_KEYS) do
        if h.key then
            SetOverrideBindingClick(self.bar, false, h.key, h.name, "LeftButton")
            for _, m in ipairs(MODS) do
                SetOverrideBindingClick(self.bar, false, m .. h.key, h.name, "LeftButton")
            end
        end
    end
end

local function PlainKeys(self)
    local mouse, out = self.db.profile.mouseHold ~= false, {}
    for i in ipairs(self.buttons) do
        for _, key in ipairs({ GetBindingKey("ACTIONBUTTON" .. i) }) do
            local held = mouse and (key == "BUTTON4" or key == "BUTTON5")
            if not out[i] and key ~= "" and not key:find("^%u+%-.") and not key:find("^PAD") and not held then out[i] = key end
        end
        if not out[i] and (GetBindingAction(tostring(i)) or "") == "" then out[i] = tostring(i) end
    end
    return out
end

local function ApplyModKeys(self)
    local keys = self.db.profile.mouseHold == false
    if self.modKeys == keys then return end
    self.modKeys = keys
    local bar, driver = self.bar, PageDriver(true, keys)
    local pages = ExtraPages()
    bar:SetAttribute("altkey", keys and "1" or nil)
    for i = 1, PAIRS do bar:SetAttribute("pair" .. i, pages[i] and tostring(pages[i]) or nil) end
    self.driver = driver
    RegisterStateDriver(bar, "page", driver)
end

local function BindWithMods(self, key, btn)
    local alt = key:match("^ALT%-") or ""
    for _, m in ipairs({ "CTRL-", "SHIFT-", "CTRL-SHIFT-" }) do
        SetOverrideBindingClick(self.bar, false, alt .. m .. key:sub(#alt + 1), btn:GetName(), "Keybind")
    end
end

local function ReassignBindings(self)
    if InCombatLockdown() then self.pendingBindings = true return end
    self.pendingBindings = false
    if self.dynamic then ApplyModKeys(self) end
    ClearOverrideBindings(self.bar)
    for i, btn in ipairs(self.buttons) do
        for _, key in ipairs({ GetBindingKey(btn.__binding or ("ACTIONBUTTON" .. i)) }) do
            if key and key ~= "" and not PadKey(self, key) then
                SetOverrideBindingClick(self.bar, false, key, btn:GetName(), "Keybind")
            end
        end
    end
    for i, b in ipairs(self.petButtons or {}) do
        for _, key in ipairs({ GetBindingKey("BONUSACTIONBUTTON" .. i) }) do
            if key and key ~= "" then SetOverrideBindingClick(self.bar, false, key, b:GetName()) end
        end
    end
    for i, b in ipairs(self.stanceButtons or {}) do
        for _, key in ipairs({ GetBindingKey("SHAPESHIFTBUTTON" .. i) }) do
            if key and key ~= "" and not PadKey(self, key) then
                SetOverrideBindingClick(self.bar, false, key, b:GetName(), "Keybind")
            end
        end
    end
    if self.dynamic then
        self.plainKeys = PlainKeys(self)
        for i, btn in ipairs(self.buttons) do
            local keys = { GetBindingKey("ACTIONBUTTON" .. i) }
            local plain = self.plainKeys[i]
            for _, key in ipairs(keys) do if key == plain then plain = nil end end
            if plain then
                SetOverrideBindingClick(self.bar, false, plain, btn:GetName(), "Keybind")
                keys[#keys + 1] = plain
            end
            for _, key in ipairs(keys) do
                local usable = key ~= "" and not PadKey(self, key)
                if usable and not self.modKeys and not key:find("SHIFT%-.") and not key:find("CTRL%-.") then
                    BindWithMods(self, key, btn)
                elseif usable and self.modKeys and not key:find("^%u+%-.") then
                    for _, m in ipairs(MODS) do
                        SetOverrideBindingClick(self.bar, false, m .. key, btn:GetName(), "Keybind")
                    end
                end
            end
        end
        if self.db.profile.mouseHold ~= false then BindHolds(self) end
    elseif _G.GonkastUIPageUp and _G.GonkastUIPageDown then
        SetOverrideBindingClick(self.bar, true, "ALT-MOUSEWHEELUP", "GonkastUIPageDown", "LeftButton")
        SetOverrideBindingClick(self.bar, true, "ALT-MOUSEWHEELDOWN", "GonkastUIPageUp", "LeftButton")
    end
    UpdateKeys(self)
    PetKeys(self)
    StanceKeys(self)
end

local NUM_PAGES = 6
local FADE_TIME, FADE_FROM, GOLD_TIME = 0.3, 0.35, 0.5
local EMPTY_DIM = 0.3
local PEEK_SCALE = 0.45

local function PageFade(self)
    local f = self.fadeFrame or CreateFrame("Frame", nil, self.bar)
    self.fadeFrame = f
    local t = 0
    if self.pageText then C.Paint(self.pageText, "title") end
    for _, btn in ipairs(self.buttons) do
        if btn.icon then btn.icon:SetAlpha(FADE_FROM) end
    end
    f:SetScript("OnUpdate", function(_, elapsed)
        t = t + elapsed
        local k = math.min(1, t / FADE_TIME)
        for _, btn in ipairs(self.buttons) do
            if btn.icon then btn.icon:SetAlpha(FADE_FROM + (1 - FADE_FROM) * k) end
        end
        if t >= GOLD_TIME then
            if self.pageText then C.Paint(self.pageText, "text") end
            f:SetScript("OnUpdate", nil)
        end
    end)
end

local function DimEmpty(self, btn)
    if not btn.gkOver then return end
    local a = (self.dragging or btn:HasAction()) and 1 or EMPTY_DIM
    btn:SetAlpha(a)
    btn.gkOver:SetAlpha(a)
    if btn.slotBg then btn.slotBg:SetAlpha(a) end
end

local function DimAll(self)
    for _, btn in ipairs(self.buttons) do DimEmpty(self, btn) end
end

local function NextPage()
    local page = GetActionBarPage and GetActionBarPage() or 1
    return page % NUM_PAGES + 1
end

local function UpdatePeek(self)
    local peek = self.peek
    if not peek then return end
    local page = NextPage()
    peek.label:SetText(page)
    for i, m in ipairs(peek.slots) do
        local tex = GetActionTexture((page - 1) * 12 + i)
        if tex then m.icon:SetTexture(tex) end
        m.icon:SetShown(tex ~= nil)
        m:SetAlpha(tex and 1 or EMPTY_DIM)
    end
end

local function ShowPeek(self, on)
    local peek = self.peek
    if not peek then return end
    if on then UpdatePeek(self) end
    peek:SetShown(on)
end

local function BuildPeek(self)
    local bar, list = self.bar, self.buttons
    local first, second = list[1], list[2]
    if not (first and first.frameBox and first.iconBox) then return end
    local fe = first.frameBox
    local gap = second and second.frameBox and math.max(4, second.frameBox.x - (fe.x + fe.w)) or 6
    local base = list[#list].frameBox
    local peek = CreateFrame("Frame", nil, bar)
    peek:SetAllPoints(bar)
    peek.canvasX, peek.canvasY = bar.canvasX, bar.canvasY
    peek:SetFrameLevel(bar:GetFrameLevel() + 12)
    peek:Hide()
    peek.slots = {}
    for i, btn in ipairs(list) do
        local f, ib = btn.frameBox, btn.iconBox
        local w, h = f.w * PEEK_SCALE, f.h * PEEK_SCALE
        local box = { x = f.x + (f.w - w) / 2, y = f.y - gap - h, w = w, h = h }
        if comb then
            box.x = COMB.x + (f.x - COMB.x) * PEEK_SCALE
            box.y = fe.y - gap - (base.y + base.h - f.y) * PEEK_SCALE
        end
        local m = CreateFrame("Frame", nil, peek)
        C.Place(m, nil, peek, box)
        local ibox = { x = box.x + (ib.x - f.x) * PEEK_SCALE, y = box.y + (ib.y - f.y) * PEEK_SCALE, w = ib.w * PEEK_SCALE, h = ib.h * PEEK_SCALE }
        local bg = m:CreateTexture(nil, "BACKGROUND")
        C.Place(bg, nil, m, ibox)
        bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
        m.icon = m:CreateTexture(nil, "ARTWORK")
        C.Place(m.icon, nil, m, ibox)
        if btn.crop then m.icon:SetTexCoord(unpack(btn.crop)) end
        if comb then
            local mask = HexMask(m, ibox)
            bg:AddMaskTexture(mask)
            m.icon:AddMaskTexture(mask)
        end
        local art = m:CreateTexture(nil, "OVERLAY")
        C.Place(art, nil, m, box)
        C.ApplyTexture(art, f.tex)
        peek.slots[i] = m
    end
    local label = peek:CreateFontString(nil, "OVERLAY")
    C.StyleText(label, KEY_SIZE)
    C.Paint(label, "title")
    local m1 = peek.slots[1]
    label:SetPoint("RIGHT", m1, "LEFT", -gap, 0)
    peek.label = label
    peek:SetScript("OnUpdate", function(f)
        if not IsAltKeyDown() then f:Hide() end
    end)
    self.peek = peek
end

local HOLDS = {
    shift = { color = { 0.42, 0.72, 1 } },
    ctrl = { color = { 0.45, 1, 0.5 } },
    third = { color = { 1, 0.62, 0.25 } },
    fourth = { color = { 1, 0.8, 0.32 } },
}
local MOD_GEMS = {
    { x = 0, y = -1, kind = "ctrl" },
    { x = -1, y = 0, kind = "shift" },
    { x = 0, y = 1, kind = "third" },
    { x = 1, y = 0, kind = "fourth" },
}
local AWAY = "[vehicleui][overridebar][possessbar][shapeshift][bonusbar:5]"

local lit = {}
local function UpdateMods(self)
    local free = SecureCmdOptionParse(AWAY .. "1;0") ~= "1"
    local bar, keys = self.bar, self.modKeys
    wipe(lit)
    if free then
        lit.shift = IsShiftKeyDown()
        lit.ctrl = IsControlKeyDown()
        lit.third = bar:GetAttribute("hold1") or bar:GetAttribute("hold4") or (keys and IsAltKeyDown())
        lit.fourth = bar:GetAttribute("hold2") or bar:GetAttribute("hold3")
    end
    for _, g in ipairs(self.modGems or {}) do
        local on = lit[g.kind] and true or false
        if g.on ~= on then
            g.on = on
            g.empty:SetShown(not on)
            g.full:SetShown(on)
            g.gem:SetShown(on)
            g.glow:SetShown(on)
        end
    end
end

local stuck, padSeen = 0, false
local function Unstick(self)
    if InCombatLockdown() or not self.driver then stuck = 0 return end
    local bar = self.bar
    local m4, m5 = bar:GetAttribute("hold1"), bar:GetAttribute("hold2")
    local p4, p3 = bar:GetAttribute("hold3"), bar:GetAttribute("hold4")
    local padDown = (p4 or p3) and ns.Pad and ns.Pad.AnyDown()
    if padDown then padSeen = true elseif not (p4 or p3) then padSeen = false end
    local lost = m4 and not IsMouseButtonDown("Button4") or m5 and not IsMouseButtonDown("Button5")
        or padSeen and not padDown
    local page
    if not (m4 or m5 or p4 or p3) then
        page = SecureCmdOptionParse(self.driver)
        if not tonumber(page) or tostring(bar:GetAttribute("state")) == tostring(page) then page = nil end
    end
    if not (lost or page) then stuck = 0 return end
    stuck = stuck + 1
    if stuck < 3 then return end
    stuck = 0
    if lost then ClearHolds(self) else bar:SetAttribute("state-page", page) end
end

M.ApplyMouseHold = function(self)
    if not self.dynamic or not self.bar then return end
    if not InCombatLockdown() then ClearHolds(self) end
    ReassignBindings(self)
    UpdateMods(self)
end

M.ApplyModGems = function(self)
    for _, g in ipairs(self.modGems or {}) do g:SetShown(self.db.profile.modGems ~= false) end
end

local function BuildModGems(self)
    local pm = C.Get("actionbar-page-medallion")
    if not pm then return end
    self.modGems = {}
    for i, d in ipairs(MOD_GEMS) do
        local k = MOD_GEM_SIZE
        local g = CreateFrame("Frame", nil, self.bar)
        g:SetFrameLevel(self.bar:GetFrameLevel() + 7)
        g:SetSize(k, k)
        g.x, g.y = d.x, d.y
        local function Layer(file, draw, sub)
            local t = g:CreateTexture(nil, draw, nil, sub)
            t:SetAllPoints(g)
            t:SetTexture(C.SkinFile("combat\\" .. file .. ".tga"))
            return t
        end
        C.GemShadow(g, k)
        g.empty = Layer("combo_empty_base", "ARTWORK", 0)
        g.full = Layer("combo_filled_base", "ARTWORK", 1)
        g.gem = Layer("combo_filled_gem_white_tintable", "ARTWORK", 2)
        g.glow = Layer("combo_filled_glow", "OVERLAY", 0)
        g.glow:SetBlendMode("ADD")
        PlaceModGem(self, g)
        g.kind = d.kind
        local tint = HOLDS[d.kind].color
        g.gem:SetVertexColor(tint[1], tint[2], tint[3])
        g.glow:SetVertexColor(tint[1], tint[2], tint[3])
        self.modGems[i] = g
    end
    local wait = 0
    CreateFrame("Frame", "GonkastUIModGemWatch", self.bar):SetScript("OnUpdate", function(_, el)
        wait = wait + el
        if wait < 0.05 then return end
        wait = 0
        Unstick(self)
        UpdateMods(self)
    end)
    self:ApplyModGems()
end

local function UpdatePage(self)
    local page = not self.dynamic and GetActionBarPage and GetActionBarPage() or 1
    if self.lastPage and page ~= self.lastPage then PageFade(self) end
    self.lastPage = page
    if self.peek and self.peek:IsShown() then UpdatePeek(self) end
    if self.pageText then self.pageText:SetText(page) end
    if self.dynamic then UpdateMods(self) end
    for i, dot in ipairs(self.dots) do
        local on = (i == page)
        dot:SetAlpha(on and 1 or 0.35)
        dot:SetDesaturated(not on)
    end
    if self.hint then
        self.hint:SetFormattedText("Bar %d", page)
    end
end

local function PageButton(self, name, action, globalName)
    local e = C.Get(name)
    if not e then return end
    local art = C.Image(self.bar, name, "OVERLAY")
    local b = CreateFrame("Button", globalName, self.bar, "SecureActionButtonTemplate")
    C.Place(b, nil, self.bar, { x = e.x - 9, y = e.y - 4, w = e.w + 18, h = e.h + 8 })
    b:SetAttribute("type", "actionbar")
    b:SetAttribute("action", action)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.art = art
    return b
end

local function FadeArrows(bar, list)
    local alpha, wait, every = -1, 0, 0.1
    local f = CreateFrame("Frame", nil, bar)
    f:SetScript("OnUpdate", function(_, el)
        wait = wait + el
        if wait < every then return end
        wait = math.min(wait, 1 / 30)
        local over = bar:IsMouseOver(6, -6, -6, 6)
        for _, b in ipairs(list) do over = over or b:IsMouseOver() end
        local to = over and 1 or 0.45
        if alpha ~= to then
            if alpha < 0 then alpha = to
            else alpha = over and math.min(1, alpha + wait / 0.12) or math.max(to, alpha - wait / 0.3) end
            for _, b in ipairs(list) do
                if b.art then
                    b.art:SetAlpha(alpha)
                    if b.art.shadow then b.art.shadow:SetAlpha(alpha * C.ShadowAlpha()) end
                end
            end
        end
        wait, every = 0, alpha == to and 0.1 or 0.03
    end)
end

local EXTRA_FRAME = "skin/04_square_frame"
local EXTRA_BOX = { x = 1235, y = 932, w = 76, h = 76 }

local function noop() end

local function PurgeKey(t, k)
    t[k] = nil
    local c = 42
    repeat
        if t[c] == nil then t[c] = nil end
        c = c + 1
    until issecurevariable(t, k)
end

local function SkinExtraButton(b)
    if not b or b.__gonkSkinned then return end
    b.__gonkSkinned = true
    local nt = b.NormalTexture or (b.GetNormalTexture and b:GetNormalTexture())
    if nt then nt:SetAlpha(0) end
    if b.style then b.style:SetAlpha(0) end
    local icon = b.Icon or b.icon
    if icon then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    local _, _, _, _, _, t = C.Texture(EXTRA_FRAME)
    local r = t and t.rect or { x = 0.18, y = 0.18, w = 0.63, h = 0.64 }
    local w, h = b:GetWidth(), b:GetHeight()
    local over = CreateFrame("Frame", nil, b)
    over:SetAllPoints(b)
    over:SetFrameLevel(b:GetFrameLevel() + 3)
    local f = over:CreateTexture(nil, "ARTWORK")
    C.ApplyTexture(f, EXTRA_FRAME)
    f:SetSize(w / r.w, h / r.h)
    f:SetPoint("TOPLEFT", b, "TOPLEFT", -r.x / r.w * w, r.y / r.h * h)
    C.Shadow(b, f, EXTRA_FRAME)
    C.InnerShadow(over, f, EXTRA_FRAME, "ARTWORK", -1)
    for _, k in ipairs({ "HotKey", "Count" }) do
        local fs = b[k]
        if fs and fs.SetParent then fs:SetParent(over) fs:SetDrawLayer("OVERLAY", 7) end
    end
end

local function StyleZone()
    local z = _G.ZoneAbilityFrame
    if not z then return end
    if z.Style then z.Style:SetAlpha(0) end
    if z.SpellButtonContainer and z.SpellButtonContainer.EnumerateActive then
        for b in z.SpellButtonContainer:EnumerateActive() do SkinExtraButton(b) end
    end
end

local function StyleExtra()
    local f = _G.ExtraActionBarFrame
    SkinExtraButton((f and f.button) or _G.ExtraActionButton1)
end

local function PlaceExtra(self)
    local c = _G.ExtraAbilityContainer
    if not (c and self.extraAnchor) then return end
    if InCombatLockdown() then self.pendingExtra = true return end
    self.pendingExtra = false
    c:SetToplevel(false)
    c:SetClampedToScreen(false)
    c:SetParent(self.extraAnchor)
    self.extraClear(c)
    self.extraSet(c, "CENTER", self.extraAnchor, "CENTER", 0, 0)
end

local function SetupExtra(self)
    local c = _G.ExtraAbilityContainer
    if not c or self.extraAnchor then return end
    local eg = C.Group("ExtraAbilityGroup", "BOTTOM", "MEDIUM")
    local a = CreateFrame("Frame", nil, eg)
    local box = EXTRA_BOX
    if C.BarMode() == "stacked" then box = { x = 1272, y = EXTRA_BOX.y, w = EXTRA_BOX.w, h = EXTRA_BOX.h } end
    if comb then box = { x = 1300, y = EXTRA_BOX.y + 22, w = EXTRA_BOX.w, h = EXTRA_BOX.h } end
    C.Place(a, nil, eg, box)
    self.extraAnchor = a
    self.extraClear = c.ClearAllPointsBase or c.ClearAllPoints
    self.extraSet = c.SetPointBase or c.SetPoint
    if c.isManagedFrame then PurgeKey(c, "isManagedFrame") end
    c:SetScript("OnShow", nil)
    c:SetScript("OnHide", nil)
    local showing = c.layoutParent and c.layoutParent.showingFrames
    if showing and showing[c] then showing[c] = nil end
    if c.SetPointBase and c.ClearAllPointsBase then
        c.SetPoint = noop
        c.ClearAllPoints = noop
    end
    if c.snappedToFrame and c.snappedToFrame.RemoveSnappedFrame then
        c.snappedToFrame:RemoveSnappedFrame(c)
        PurgeKey(c, "snappedToFrame")
    end
    if c.Selection then
        c.Selection:SetAlpha(0)
        c.Selection:EnableMouse(false)
    end
    if c.HighlightSystem then
        hooksecurefunc(c, "HighlightSystem", function()
            if EditModeMagnetismManager then EditModeMagnetismManager:UnregisterFrame(c) end
        end)
    end
    local z = _G.ZoneAbilityFrame
    if z and z.UpdateDisplayedZoneAbilities then hooksecurefunc(z, "UpdateDisplayedZoneAbilities", StyleZone) end
    if _G.ExtraActionBar_Update then hooksecurefunc("ExtraActionBar_Update", StyleExtra) end
    StyleZone()
    StyleExtra()
    PlaceExtra(self)
end

local DISMOUNT_BOX = { x = 590, y = 934, w = 52, h = 52 }

local function DismountInfo()
    if UnitOnTaxi and UnitOnTaxi("player") then return TAXI_CANCEL or "Request stop", TAXI_CANCEL_DESCRIPTION, true end
    if IsMounted and IsMounted() then
        return BINDING_NAME_DISMOUNT or "Dismount", IsFlying and IsFlying() and "You are flying: you will fall." or nil
    end
    return LEAVE_VEHICLE or "Leave vehicle", nil, true
end

local function BuildDismount(self)
    if self.dismount then return end
    if C.BarMode() ~= "stacked" then DISMOUNT_BOX.y = 946 end
    if C.BarMode() == "dynamic" then DISMOUNT_BOX.x = 565 end
    if comb then DISMOUNT_BOX.x, DISMOUNT_BOX.y = 660, 966 end
    local holder = CreateFrame("Frame", "GonkastUIDismount", C.Group("DismountGroup", "BOTTOM", "MEDIUM"))
    C.Place(holder, nil, holder:GetParent(), DISMOUNT_BOX)
    holder.canvasX, holder.canvasY = DISMOUNT_BOX.x, DISMOUNT_BOX.y
    local b = CreateFrame("Button", "GonkastUIDismountButton", holder, "SecureActionButtonTemplate")
    b:SetAllPoints(holder)
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", "/leavevehicle [canexitvehicle]\n/dismount [mounted]")
    b:RegisterForClicks("AnyUp", "AnyDown")
    local ib = IconBox(DISMOUNT_BOX, EXTRA_FRAME)
    local inner = { x = ib.x - DISMOUNT_BOX.x, y = ib.y - DISMOUNT_BOX.y, w = ib.w, h = ib.h }
    local bg = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.Place(bg, nil, b, inner)
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    local shoe = b:CreateTexture(nil, "BORDER")
    C.ApplyTexture(shoe, "micromenu/09_horseshoe")
    shoe:SetSize(inner.w * 0.9, inner.h * 0.9)
    shoe:SetPoint("CENTER", bg, "CENTER", 0, 0)
    local exit = b:CreateTexture(nil, "BORDER")
    exit:SetTexture(EXIT_BUTTON.texture)
    exit:SetTexCoord(0.14, 0.86, 0.14, 0.86)
    exit:SetAllPoints(bg)
    local frame = b:CreateTexture(nil, "ARTWORK")
    frame:SetAllPoints(b)
    C.ApplyTexture(frame, EXTRA_FRAME)
    C.Shadow(b, frame, EXTRA_FRAME)
    C.InnerShadow(b, frame, EXTRA_FRAME, "ARTWORK", -1)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(bg)
    hl:SetColorTexture(1, 0.85, 0.5, 0.22)
    hl:SetBlendMode("ADD")
    local function Look()
        local _, _, leaving = DismountInfo()
        shoe:SetShown(not leaving)
        exit:SetShown(leaving and true or false)
    end
    b:SetScript("OnEnter", function(f)
        local title, text = DismountInfo()
        GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        if text then GameTooltip:AddLine(text, 1, 0.82, 0, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:HookScript("OnShow", Look)
    b:SetScript("PostClick", function(_, _, down)
        if not down and UnitOnTaxi and UnitOnTaxi("player") and TaxiRequestEarlyLanding then TaxiRequestEarlyLanding() end
    end)
    for _, e in ipairs({ "PLAYER_MOUNT_DISPLAY_CHANGED", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE",
                         "VEHICLE_UPDATE", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED" }) do
        pcall(b.RegisterEvent, b, e)
    end
    b:SetScript("OnEvent", Look)
    Look()
    RegisterStateDriver(b, "visibility", "[petbattle] hide; [canexitvehicle][mounted] show; hide")
    self.dismount = b
end

local function RaiseArrow(btn, over)
    local a = btn.Arrow or btn.FlyoutArrowContainer
    if not a then return end
    a:SetParent(over)
    if a.SetDrawLayer then a:SetDrawLayer("OVERLAY", 7) else a:SetFrameLevel(over:GetFrameLevel() + 2) end
end

local function BuildPaged(self, g)
    local names = { "actionbar-page-up", "actionbar-page-down", "actionbar-page-medallion", "actionbar-hint" }
    for i = 1, NUM do names[#names + 1] = "action-" .. i end
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, n in ipairs(names) do
        local e = C.Get(n)
        if e then
            x0, y0 = math.min(x0, e.x), math.min(y0, e.y)
            x1, y1 = math.max(x1, e.x + (e.w or 0)), math.max(y1, e.y + (e.h or 0))
        end
    end
    local bar = CreateFrame("Frame", "GonkastUIActionBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, { x = x0, y = y0, w = x1 - x0, h = y1 - y0 })
    bar:SetAttribute("_onstate-page", self.dynamic and HOLD_SNIPPET or PAGE_SNIPPET)
    if self.dynamic then
        bar:SetAttribute("_onstate-hold", [[ local newstate = self:GetAttribute("state-page") or "1" ]] .. HOLD_SNIPPET)
    end
    self.bar = bar
    if self.dynamic then BuildHolds(self) end
    self.buttons = {}

    for i = 1, NUM do
        local e = C.Get("action-" .. i)
        local fe = C.Get("action-" .. i .. "-frame")
        if e and fe then
            local ib = IconBox(fe, fe.tex)
            if comb then ib = { x = ib.x - 1, y = ib.y - 1, w = ib.w + 2, h = ib.h + 2 } end
            local bg = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
            C.Place(bg, nil, bar, ib)
            bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
            local btn = LAB:CreateButton(i, "GonkastUIActionButton" .. i, bar, nil)
            btn.slotBg, btn.frameBox, btn.iconBox = bg, fe, ib
            C.Place(btn, nil, bar, ib)
            for k = 1, 18 do btn:SetState(k, "action", (k - 1) * 12 + i) end
            btn:SetState(0, "action", i)
            if i == NUM then for k = 16, 18 do btn:SetState(k, "custom", EXIT_BUTTON) end end
            btn:UpdateConfig(ButtonConfig(i))
            btn:SetAttribute("checkselfcast", not self.dynamic)
            btn:SetAttribute("unlockedpreventdrag", true)
            btn:SetAttribute("buttonlock", GetCVarBool and GetCVarBool("lockActionBars") or nil)
            local nt = btn:GetNormalTexture()
            if nt then nt:SetAlpha(0) end
            FitStateTextures(btn)
            CrystalGlow(btn)
            if comb then
                bg:AddMaskTexture(HexMask(bar, ib))
                HexButton(btn)
                HexGlows(btn, fe)
            else
                AssistGlow(btn, fe.w / ib.w)
            end
            if btn.icon then
                local u, v = 0.42, 0.42
                if ib.w > ib.h then v = v * ib.h / ib.w else u = u * ib.w / ib.h end
                btn.icon:SetTexCoord(0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v)
                btn.crop = { 0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v }
            end
            local over = C.Frame(bar, "action-" .. i)
            over:SetFrameLevel(btn:GetFrameLevel() + 3)
            btn.gkOver = over
            RaiseArrow(btn, over)
            local frameTex = C.Image(over, "action-" .. i .. "-frame", "ARTWORK")
            if frameTex then C.InnerShadow(over, frameTex, (C.Get("action-" .. i .. "-frame") or {}).tex, "ARTWORK", -1) end
            btn.keyText = C.Text(over, "action-" .. i .. "-key")
            local ke = C.Get("action-" .. i .. "-key")
            if btn.keyText and ke then
                local size = KEY_SIZE
                C.StyleText(btn.keyText, size)
                btn.keyText:ClearAllPoints()
                btn.keyText:SetPoint("TOPRIGHT", over, "TOPLEFT",
                    ke.x + ke.w - (over.canvasX or 0), -(ke.y - (over.canvasY or 0) + size * 0.1 - 1))
                btn.keyText.__gonkFixed = math.max(ke.w, 34)
                btn.keyText:SetWidth(btn.keyText.__gonkFixed)
                if comb then
                    btn.keyText.__gonkFixed = nil
                    btn.keyText:SetWidth(0)
                    btn.keyText:ClearAllPoints()
                    btn.keyText:SetPoint("TOP", over, "TOP", 0, over.canvasY - ke.y)
                    btn.keyText:SetJustifyH("CENTER")
                end
            end
            if btn.Count then
                C.StyleText(btn.Count, C.TEXT.small)
                C.Paint(btn.Count, "text")
            end
            CooldownText(btn)
            PressPop(btn, bg, over, frameTex, (C.Get("action-" .. i .. "-frame") or {}).tex)
            self.buttons[i] = btn
        end
    end

    self.dots = {}
    if not self.dynamic then C.Image(bar, "actionbar-page-medallion", "ARTWORK") end
    local pm = C.Get("actionbar-page-medallion")
    if pm and not self.dynamic then
        local disc = bar:CreateTexture(nil, "ARTWORK", nil, 3)
        C.ApplyTexture(disc, "fx/soft_disc")
        C.Place(disc, nil, bar, { x = pm.x + pm.w * 0.14, y = pm.y + pm.h * 0.14, w = pm.w * 0.72, h = pm.h * 0.72 })
    end
    local layer = CreateFrame("Frame", nil, bar)
    layer:SetAllPoints(bar)
    layer:SetFrameLevel(bar:GetFrameLevel() + 6)
    layer.canvasX, layer.canvasY = bar.canvasX, bar.canvasY
    local up, down
    if not self.dynamic then
        self.pageText = C.Text(layer, "actionbar-page-number")
        up = PageButton(self, "actionbar-page-up", "increment", "GonkastUIPageUp")
        down = PageButton(self, "actionbar-page-down", "decrement", "GonkastUIPageDown")
        FadeArrows(bar, { up, down })
    end
    for i = 1, 3 do
        local d = not self.dynamic and C.Image(bar, "actionbar-page-dot-" .. i, "ARTWORK")
        if d then self.dots[i] = d end
    end
    self.hint = C.Text(layer, "actionbar-hint")
    local a1, a8 = C.Get("action-1"), C.Get("action-8")
    local he = C.Get("actionbar-hint")
    if self.hint and a1 and a8 and he then
        local cx = (a1.x + a8.x + a8.w) / 2
        C.Place(self.hint, nil, layer, { x = cx - he.w / 2, y = he.y + (he.font or 12) * 0.1, w = he.w, h = he.h })
        self.hint:SetJustifyH("CENTER")
    end

    bar:SetAttribute("pages", self.db.profile.pages)
    if up then
        SecureHandlerWrapScript(up, "OnClick", bar, [[
            local p, n = tonumber(owner:GetAttribute("state")), owner:GetAttribute("pages") or 3
            if p and p >= n and p <= 6 then self:SetAttribute("action", 1)
            else self:SetAttribute("action", "increment") end
        ]])
    end
    if down then
        SecureHandlerWrapScript(down, "OnClick", bar, [[
            local p, n = tonumber(owner:GetAttribute("state")), owner:GetAttribute("pages") or 3
            if p and (p <= 1 or p > n) then self:SetAttribute("action", n)
            else self:SetAttribute("action", "decrement") end
        ]])
    end
    if up and down then
        local wheel = CreateFrame("Frame", "GonkastUIActionBarWheel", bar, "SecureHandlerBaseTemplate")
        bar:SetFrameRef("wheel", wheel)
        local ENTER = [[
            local w = owner:GetFrameRef("wheel")
            w:ClearBindings()
            w:SetBindingClick(true, "MOUSEWHEELUP", "GonkastUIPageDown", "LeftButton")
            w:SetBindingClick(true, "MOUSEWHEELDOWN", "GonkastUIPageUp", "LeftButton")
            w:SetAttribute("bound", true)
        ]]
        local LEAVE = [[
            local w = owner:GetFrameRef("wheel")
            w:ClearBindings()
            w:SetAttribute("bound", false)
        ]]
        bar:EnableMouse(true)
        local hovered = { bar, up, down }
        for _, btn in ipairs(self.buttons) do hovered[#hovered + 1] = btn end
        for _, f in ipairs(hovered) do
            SecureHandlerWrapScript(f, "OnEnter", bar, ENTER)
            SecureHandlerWrapScript(f, "OnLeave", bar, LEAVE)
        end
        SecureHandlerWrapScript(bar, "OnHide", bar, [[
            local w = owner:GetFrameRef("wheel")
            w:ClearBindings()
            w:SetAttribute("bound", false)
        ]])
        local mine = {}
        for _, f in ipairs(hovered) do mine[f] = true end
        local wait = 0
        wheel:SetScript("OnUpdate", function(w, el)
            wait = wait + el
            if wait < 0.2 then return end
            wait = 0
            if not w:GetAttribute("bound") or InCombatLockdown() then return end
            local focus
            if GetMouseFoci then focus = GetMouseFoci()[1] elseif GetMouseFocus then focus = GetMouseFocus() end
            local away = (IsMouselooking and IsMouselooking()) or not (focus and mine[focus])
            if away then
                ClearOverrideBindings(w)
                w:SetAttribute("bound", false)
            end
        end)
    end

    if self.dynamic then ApplyModKeys(self) else RegisterStateDriver(bar, "page", PageDriver()) end
    RegisterStateDriver(bar, "visibility", "[petbattle] hide; show")
    for _, btn in ipairs(self.buttons) do btn:UpdateAction() end
end

local STACK = {
    { name = "GonkastUIActionButton", binding = "ACTIONBUTTON", first = 1, paged = true },
    { name = "GonkastUIBottomLeftButton", binding = "MULTIACTIONBAR1BUTTON", first = 61 },
    { name = "GonkastUIBottomRightButton", binding = "MULTIACTIONBAR2BUTTON", first = 49 },
}
local STACK_N, STACK_SIZE, STACK_STEP, STACK_ROW = 12, 42, 50, 48

local function StackGeometry()
    local a1, a8 = C.Get("action-1"), C.Get("action-" .. NUM)
    local cx = (a1 and a8) and (a1.x + a8.x + a8.w) / 2 or 960
    local top = a1 and (a1.y - 8) or 938
    local w = (STACK_N - 1) * STACK_STEP + STACK_SIZE
    return cx - w / 2, top, w
end

local function StackBox(row, i)
    local x0, top = StackGeometry()
    return { x = x0 + (i - 1) * STACK_STEP, y = top + (row - 1) * STACK_ROW, w = STACK_SIZE, h = STACK_SIZE }
end

local function SlotButton(parent, id, name, box, setup)
    local frameTex = (C.Get("action-1-frame") or {}).tex or "skin/04_square_frame"
    local ib = IconBox(box, frameTex)
    local bg = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
    C.Place(bg, nil, parent, ib)
    bg:SetColorTexture(0.06, 0.06, 0.06, 0.9)
    local btn = LAB:CreateButton(id, name, parent, nil)
    C.Place(btn, nil, parent, ib)
    setup(btn)
    btn:SetAttribute("checkselfcast", true)
    btn:SetAttribute("unlockedpreventdrag", true)
    btn:SetAttribute("buttonlock", GetCVarBool and GetCVarBool("lockActionBars") or nil)
    local nt = btn:GetNormalTexture()
    if nt then nt:SetAlpha(0) end
    FitStateTextures(btn)
    CrystalGlow(btn)
    AssistGlow(btn, box.w / ib.w)
    if btn.icon then
        local u, v = 0.42, 0.42
        if ib.w > ib.h then v = v * ib.h / ib.w else u = u * ib.w / ib.h end
        btn.icon:SetTexCoord(0.5 - u, 0.5 + u, 0.5 - v, 0.5 + v)
    end
    local over = CreateFrame("Frame", nil, parent)
    C.Place(over, nil, parent, box)
    over:SetFrameLevel(btn:GetFrameLevel() + 3)
    RaiseArrow(btn, over)
    local ft = over:CreateTexture(nil, "ARTWORK")
    ft:SetAllPoints(over)
    C.ApplyTexture(ft, frameTex)
    C.Shadow(over, ft, frameTex)
    C.InnerShadow(over, ft, frameTex, "ARTWORK", -1)
    if btn.Count then
        C.StyleText(btn.Count, C.TEXT.small)
        C.Paint(btn.Count, "text")
    end
    CooldownText(btn)
    PressPop(btn, bg, over, ft, frameTex)
    return btn, over
end

local function MakeStackButton(self, parent, row, i)
    local def = STACK[row]
    local btn, over = SlotButton(parent, (row - 1) * STACK_N + i, def.name .. i, StackBox(row, i), function(b)
        if def.paged then
            for k = 1, 18 do b:SetState(k, "action", (k - 1) * 12 + i) end
            b:SetState(0, "action", i)
            if i == STACK_N then for k = 16, 18 do b:SetState(k, "custom", EXIT_BUTTON) end end
        else
            for k = 0, 18 do b:SetState(k, "action", def.first + i - 1) end
        end
        local cfg = ButtonConfig(i)
        cfg.keyBoundTarget = def.binding .. i
        b:UpdateConfig(cfg)
        b.__binding = def.binding .. i
    end)
    local key = over:CreateFontString(nil, "OVERLAY")
    C.StyleText(key, KEY_SIZE - 2)
    C.Paint(key, "text")
    key:SetPoint("TOPRIGHT", over, "TOPRIGHT", -4, -3)
    key:SetJustifyH("RIGHT")
    btn.keyText = key
    return btn
end

local function BuildStacked(self, g)
    local x0, top, w = StackGeometry()
    local h = (#STACK - 1) * STACK_ROW + STACK_SIZE
    local bar = CreateFrame("Frame", "GonkastUIActionBar", g, "SecureHandlerStateTemplate")
    C.Place(bar, nil, g, { x = x0, y = top, w = w, h = STACK_SIZE })
    bar:SetAttribute("_onstate-page", PAGE_SNIPPET)
    local rest = CreateFrame("Frame", "GonkastUIActionBar2", g, "SecureHandlerStateTemplate")
    C.Place(rest, nil, g, { x = x0, y = top + STACK_ROW, w = w, h = h - STACK_ROW })
    self.bar, self.bar2 = bar, rest
    self.buttons, self.dots = {}, {}
    for row = 1, #STACK do
        for i = 1, STACK_N do
            local ok, btn = pcall(MakeStackButton, self, row == 1 and bar or rest, row, i)
            if ok and btn then self.buttons[#self.buttons + 1] = btn end
        end
    end
    RegisterStateDriver(bar, "page", PageDriver())
    RegisterStateDriver(bar, "visibility", "[petbattle] hide; show")
    RegisterStateDriver(rest, "visibility", "[petbattle][vehicleui][overridebar][possessbar] hide; show")
    for _, btn in ipairs(self.buttons) do btn:UpdateAction() end
end

local PAD_STICKS = {
    PADLSTICK = "INTERACTTARGET", ["SHIFT-PADLSTICK"] = "TARGETNEARESTENEMY",
    ["CTRL-PADLSTICK"] = "OPENALLBAGS", ["CTRL-SHIFT-PADLSTICK"] = "TOGGLECHARACTER0",
    PADRSTICK = "TOGGLEGAMEMENU", ["SHIFT-PADRSTICK"] = "TOGGLEWORLDMAP",
    ["CTRL-PADRSTICK"] = "CLICK ConsolePortRaidCursorToggle:LeftButton", ["CTRL-SHIFT-PADRSTICK"] = "TOGGLEAUTORUN",
}

local function PadClick(map, key, name, button) map[key] = { click = name, button = button } end
local function PadAction(map, key, action) map[key] = { action = action } end
local function OnBar(action) return action:find("^ACTIONBUTTON") or action:find("^MULTIACTIONBAR") end

local function PadSticks(map)
    local preset = ns.Pad.Preset()
    for chord, action in pairs(PAD_STICKS) do
        local own = preset and preset[chord] or ns.Pad.Binding(chord)
        if own == "" and not map[chord] then PadAction(map, chord, action) end
    end
end

local function PadPreset(self, map)
    self.padChord = {}
    local preset = ns.Pad.Preset()
    if not preset then return end
    local mine = {}
    for i, b in ipairs(self.buttons) do mine[b.__binding or ("ACTIONBUTTON" .. i)] = b end
    for chord, action in pairs(preset) do
        local mod, key = chord:match("^(.-)(PAD.+)$")
        local btn = mine[action]
        if btn and key then
            PadClick(map, chord, btn:GetName(), "Keybind")
            local cur = self.padChord[action]
            if not cur or #mod < #cur.mod then self.padChord[action] = { key = key, mod = mod } end
        elseif not action:match("^ACTIONBUTTON") then
            PadAction(map, chord, action)
        end
    end
end

local PAD_HOLDS = { PADRTRIGGER = "GonkastUIPadThird", PADRSHOULDER = "GonkastUIPadFourth" }
local PAD_SLOTS = { "PADDLEFT", "PADRSTICK", "PAD3", "PAD4", "PAD2", "PADDUP", "PADDRIGHT", "PADDDOWN" }

local function PadDynamic(self, map)
    self.padChord = {}
    for key, name in pairs(PAD_HOLDS) do
        PadClick(map, key, name, "LeftButton")
        for _, m in ipairs(MODS) do PadClick(map, m .. key, name, "LeftButton") end
    end
    for i, key in ipairs(PAD_SLOTS) do
        local btn = self.buttons[i]
        local own = ns.Pad.Binding(key)
        if btn and (_G.ConsolePort or own == "" or OnBar(own)) then
            PadClick(map, key, btn:GetName(), "Keybind")
            for _, m in ipairs(MODS) do PadClick(map, m .. key, btn:GetName(), "Keybind") end
            self.padChord[btn.__binding or ("ACTIONBUTTON" .. i)] = { key = key, mod = "" }
        end
    end
    local preset = ns.Pad.Preset()
    local function Jump(chord)
        local own = ns.Pad.Binding(chord)
        if own ~= "" and not OnBar(own) then return end
        local action = own == "" and preset and preset[chord]
        PadAction(map, chord, action and not OnBar(action) and action or "JUMP")
    end
    Jump("PAD1")
    for _, m in ipairs(MODS) do Jump(m .. "PAD1") end
    if not _G.GonkastUIPadVoid then CreateFrame("Button", "GonkastUIPadVoid", UIParent):Hide() end
    ns.Pad.EachHold(function(key, own)
        local function Mute(prefix)
            if not prefix:find(own, 1, true) and OnBar(ns.Pad.Binding(prefix .. key)) then
                PadClick(map, prefix .. key, "GonkastUIPadVoid", "LeftButton")
            end
        end
        Mute("")
        for _, m in ipairs(MODS) do Mute(m) end
    end)
end

local PAD_PAGES = { PADDRIGHT = "GonkastUIPageUp", PADDLEFT = "GonkastUIPageDown", PADDUP = "GonkastUIPageFirst" }

local function PadPageButton(self)
    if self.pageFirst or not self.bar then return end
    local b = CreateFrame("Button", "GonkastUIPageFirst", self.bar, "SecureActionButtonTemplate")
    b:SetAttribute("type", "actionbar")
    b:SetAttribute("action", 1)
    b:RegisterForClicks("AnyDown")
    b:Hide()
    self.pageFirst = b
    local pm = C.Get("actionbar-page-medallion")
    if not pm then return end
    self.pageGlyphs = {}
    for side, key in pairs({ LEFT = "PADDLEFT", RIGHT = "PADDRIGHT" }) do
        local fs = self.bar:CreateFontString(nil, "OVERLAY")
        C.StyleText(fs, C.TEXT.small)
        C.Paint(fs, "text")
        local x = side == "LEFT" and pm.x - 2 or pm.x + pm.w + 2
        fs:SetPoint(side == "LEFT" and "RIGHT" or "LEFT", self.bar, "TOPLEFT",
            x - (self.bar.canvasX or 0), -(pm.y + pm.h / 2 - (self.bar.canvasY or 0)))
        fs.key = key
        self.pageGlyphs[#self.pageGlyphs + 1] = fs
    end
end

local function PageGlyphs(self)
    for _, fs in ipairs(self.pageGlyphs or {}) do
        fs:SetText(ns.Pad.InUse() and (ns.Pad.Icon(fs.key) or ShortKey(fs.key)) or "")
    end
end

local function PadPages(self, map)
    if not self.pageFirst then return end
    for key, button in pairs(PAD_PAGES) do
        if _G[button] then PadClick(map, key, button, "LeftButton") end
    end
    PageGlyphs(self)
end

local function UseSticks(self)
    local owner = CreateFrame("Frame", "GonkastUIPadBindings")
    self.stickOwner = owner
    if not self.dynamic then PadPageButton(self) end
    local function Sticks()
        if InCombatLockdown() then return end
        local map = {}
        if self.dynamic then
            local before = self.padHold
            self.padHold, self.padChord = ns.Pad.Connected(), nil
            if self.padHold then
                ns.Pad.HoldKeys(true)
                PadDynamic(self, map)
                if _G.ConsolePort then PadSticks(map) end
            elseif before then
                ClearHolds(self)
            end
            if (before or false) ~= (self.padHold or false) then ReassignBindings(self) end
            UpdateMods(self)
        else
            PadPreset(self, map)
            PadPages(self, map)
            PadSticks(map)
        end
        ns.Pad.Apply(owner, map)
        UpdateKeys(self)
    end
    owner:RegisterEvent("UPDATE_BINDINGS")
    owner:RegisterEvent("PLAYER_REGEN_ENABLED")
    owner:SetScript("OnEvent", Sticks)
    if self.dynamic then ns.Pad.OnChange(Sticks) end
    Sticks()
end

local function MuteConsolePortBar(self)
    local bar = _G.ConsolePortBarManager
    if self.padBarMuted or not bar then return end
    bar.RegisterOverride = function() end
    if InCombatLockdown() then return end
    self.padBarMuted = true
    if bar.hasEnvironment and bar.ClearOverrides then pcall(bar.ClearOverrides, bar) end
    local attic = CreateFrame("Frame", nil, UIParent)
    attic:Hide()
    bar:SetParent(attic)
end

local function WatchConsolePortBar(self)
    if not _G.ConsolePort then return end
    MuteConsolePortBar(self)
    if self.padBarMuted then return end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("ADDON_LOADED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function()
        MuteConsolePortBar(self)
        if self.padBarMuted then ev:UnregisterAllEvents() end
    end)
end

M.OnEnable = function(self)
    if not LAB then
        ns:Print("Action bar: LibActionButton is missing. Restart the game (new files don't load with /reload).")
        return
    end
    if not ns.HasSecureSnippets then
        ns:Print("Action bar: secure snippets don't work on this client; Blizzard's bar stays.")
        return
    end
    local g = C.Group("ActionBarGroup", "BOTTOM")
    local mode = C.BarMode()
    self.dynamic = mode == "dynamic"
    if C.Layout() == "plates" and mode ~= "stacked" and self.db.profile.comb ~= false then MoveToComb() end
    if mode == "stacked" then BuildStacked(self, g)
    else BuildPaged(self, g) end

    HideBlizzard()
    WatchConsolePortBar(self)
    BuildPetBar(self, g)
    BuildStanceBar(self, g)
    SetupExtra(self)
    BuildDismount(self)
    if ns.Pad then
        for _, b in ipairs(self.buttons) do ns.Pad.OwnKeys(b) end
        for _, b in ipairs(self.petButtons or {}) do ns.Pad.OwnKeys(b) end
        for _, b in ipairs(self.stanceButtons or {}) do ns.Pad.OwnKeys(b) end
        ns.Pad.OnChange(function()
            UpdateKeys(self); PetKeys(self); StanceKeys(self)
        end)
    end
    if ns.Pad then
        if not self.dynamic and not InCombatLockdown() then ns.Pad.HoldKeys(false) end
        if mode == "pad" or self.dynamic then UseSticks(self) end
    end
    if self.dynamic then BuildModGems(self) end
    if ns.Pad then
        local bindings = {}
        for i, btn in ipairs(self.buttons) do
            bindings[#bindings + 1] = btn.__binding or ("ACTIONBUTTON" .. i)
            if self.dynamic then bindings[#bindings + 1] = tostring(i) end
        end
        ns.Pad.WatchDevice(bindings, function()
            UpdateKeys(self)
            PetKeys(self)
            StanceKeys(self)
            PageGlyphs(self)
        end)
    end
    CooldownTicker()
    ReassignBindings(self)
    UpdatePage(self)

    local paged = mode ~= "stacked"
    if paged then
        if not self.dynamic then BuildPeek(self) end
        LAB.RegisterCallback(self, "OnButtonUpdate", function(_, btn)
            if btn.gkOver and btn:GetParent() == self.bar then DimEmpty(self, btn) end
        end)
        DimAll(self)
    end

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "UPDATE_BINDINGS", "PLAYER_REGEN_ENABLED", "ACTIONBAR_PAGE_CHANGED", "PLAYER_ENTERING_WORLD",
        "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID", "MODIFIER_STATE_CHANGED", "ACTIONBAR_SLOT_CHANGED" }) do
        ev:RegisterEvent(e)
    end
    ev:SetScript("OnEvent", function(_, event, key, down)
        if event == "UPDATE_BINDINGS" then ReassignBindings(self)
        elseif event == "PLAYER_REGEN_ENABLED" then
            if self.pendingBindings then ReassignBindings(self) end
            if self.pendingExtra then PlaceExtra(self) end
            if paged and GetActionBarPage and GetActionBarPage() ~= 1 then
                local set = (C_ActionBar and C_ActionBar.SetActionBarPage) or ChangeActionBarPage
                if set then pcall(set, 1) end
            end
        elseif event == "ACTIONBAR_SHOWGRID" or event == "ACTIONBAR_HIDEGRID" then
            self.dragging = event == "ACTIONBAR_SHOWGRID"
            if paged then DimAll(self) end
        elseif event == "MODIFIER_STATE_CHANGED" then
            if self.dynamic then UpdateMods(self)
            elseif paged and (key == "LALT" or key == "RALT") then ShowPeek(self, down == 1) end
        elseif event == "ACTIONBAR_SLOT_CHANGED" then
            if self.peek and self.peek:IsShown() then UpdatePeek(self) end
        else UpdatePage(self) end
    end)
end
