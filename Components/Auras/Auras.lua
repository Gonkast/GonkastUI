local _, ns = ...

local M = ns:NewModule("Auras")
M.label = "Buffs and debuffs"
M.standDowns = { "MyCustomFrames" }
M.defaults = { profile = {
    wrapAfter = 10,
    shortMaxDuration = 300,
    playerBuffs = true,
    playerDebuffs = true,
    targetBuffs = true,
    targetDebuffs = true,
    showParty = true,
    partyShow = "mouse",
} }

local C = ns.Canvas
local API = ns.API
local function FrameKey(harmful, w)
    if w >= 20 and w <= 36 then return "skin/aura_frame" end
    if w > 36 then return "skin/hex_frame" end
    return "skin/" .. (harmful and "debuff" or "buff") .. "_frame_s"
end
local DEBUFF_COLOR = { 0.8, 0.1, 0.1 }

local function DUL()
    local ok = C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo("DisableUntrustedLayoutScriptsTemplate")
    return ok and "DisableUntrustedLayoutScriptsTemplate" or nil
end

local function Try(f, ...)
    if type(f) ~= "function" then return false end
    return pcall(f, ...)
end

local function TimeFormatter(seconds)
    local rounding = Enum and Enum.NumericRuleFormatRounding
    if C_StringUtil and C_StringUtil.CreateNumericRuleFormatter and rounding then
        local f = C_StringUtil.CreateNumericRuleFormatter()
        local ok = pcall(f.SetBreakpoints, f, {
            { threshold = 0, step = 1, rounding = rounding.Down, format = seconds },
            { threshold = 91, format = "%.0fm", components = { { div = 60, step = 1, rounding = rounding.Up } } },
            { threshold = 5401, format = "%.0fh", components = { { div = 3600, step = 1, rounding = rounding.Up } } },
        })
        if ok then return f end
    end
end
local timeFormatter, plateTimeFormatter = TimeFormatter("%.0fs"), TimeFormatter("%.0f")

local function Row(prefix)
    local first = C.Get(prefix .. "-1")
    if not first then return end
    local r = { w = first.w, h = first.h, n = 0, left = math.huge, right = -math.huge, top = math.huge }
    local i = 1
    while C.Get(prefix .. "-" .. i) do
        local e = C.Get(prefix .. "-" .. i)
        r.n = i
        r.left = math.min(r.left, e.x)
        r.right = math.max(r.right, e.x + e.w)
        r.top = math.min(r.top, e.y)
        i = i + 1
    end
    local second = C.Get(prefix .. "-2")
    r.spacing = second and math.max(0, math.abs(second.x - first.x) - first.w) or 6
    local te = C.Get(prefix .. "-1-time")
    if te then
        r.timeFont = te.font or 10
        r.timeGap = te.y - (first.y + first.h)
    end
    return r
end

local function StyleButton(button, row, harmful, opts)
    local w, h = row.w, row.h
    local key = opts.plate and w > 36 and "skin/aura_frame" or FrameKey(harmful, w)
    button:SetSize(w, h)
    Try(button.SetTooltipAnchorPoint, button, opts.tooltip or "ANCHOR_BOTTOMLEFT")
    Try(button.SetHideTooltipInCombat, button, false)
    if opts.plate then
        Try(button.EnableMouse, button, opts.tips or false)
        Try(button.SetMouseClickEnabled, button, false)
        Try(button.SetMouseMotionEnabled, button, opts.tips or false)
    end

    local _, _, _, _, _, info = C.Texture(key)
    if info and info.shadow then
        local s = info.shadow
        local sx, sy = w / info.w, h / info.h
        local sh = button:CreateTexture(nil, "BACKGROUND", nil, -8)
        sh:SetTexture("Interface\\AddOns\\GonkastUI\\Media\\" .. s.path)
        if s.fx then
            sh:SetTexCoord(0, s.u, 0, s.v)
            local g = C.ShadowSize() * 0.6
            sh:SetPoint("TOPLEFT", button, "TOPLEFT", -s.fx * w - g, s.fy * h + g - g * 0.5)
            sh:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", s.fx * w + g, -s.fy * h - g - g * 0.5)
            sh:SetAlpha(C.ShadowAlpha())
        else
            sh:SetTexCoord(0, (info.w + 2 * s.m) / s.cw, 0, (info.h + 2 * s.m) / s.ch)
            sh:SetPoint("TOPLEFT", button, "TOPLEFT", -s.m * sx, s.m * sy - 2)
            sh:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", s.m * sx, -s.m * sy - 2)
            if math.max(w, h) < 26 then sh:SetAlpha(0.7) end
        end
    end

    local rect = info and info.rect or { w = 0.8, h = 0.8 }
    local tint = opts.color
    local edge = (harmful or tint) and math.max(2, w * 0.06) or -1
    if harmful or tint then
        local ring = button:CreateTexture(nil, "ARTWORK", nil, 1)
        C.ApplyTexture(ring, key .. "_hole")
        ring:SetAllPoints(button)
        local rc = tint or DEBUFF_COLOR
        ring:SetVertexColor(rc[1], rc[2], rc[3])
        local style = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
        if not tint and style and style.PreserveAsset then
            Try(button.AddDispelTypeTexture, button, ring, {
                style = style.PreserveAsset, showWhenHarmful = true, showWithoutDispelType = true,
            })
        end
    end
    local icon = button:CreateTexture(nil, "ARTWORK", nil, 2)
    icon:SetSize(rect.w * w - 2 * edge, rect.h * h - 2 * edge)
    icon:SetPoint("CENTER", button, "CENTER", 0, 0)
    local cut = math.max(0, 1 - (rect.w * w - 2 * edge) / (rect.h * h - 2 * edge)) * 0.42
    icon:SetTexCoord(0.08 + cut, 0.92 - cut, 0.08, 0.92)
    local shape = key:find("/hex_frame") and "hexagon" or not harmful and key:find("/buff_frame") and "circle"
    if shape then
        local mask = button:CreateMaskTexture()
        mask:SetTexture(shape == "hexagon" and C.SkinFile("hexagon") or "Interface\\AddOns\\GonkastUI\\Media\\Masks\\" .. shape, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
    end
    if not (harmful or tint) then C.InnerShadow(button, button, key, "ARTWORK", 3) end
    local frame = button:CreateTexture(nil, "ARTWORK", nil, 4)
    frame:SetAllPoints(button)
    C.ApplyTexture(frame, key)
    button:SetIcon(icon)

    local clock = opts.plate or opts.clock
    local swipe = clock and not opts.low and not opts.bare and type(button.SetDurationCooldown) == "function"
    local top = button
    if swipe then
        local cd = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
        cd:SetAllPoints(icon)
        cd:SetReverse(true)
        cd:SetDrawEdge(false)
        cd:SetDrawBling(false)
        cd:SetSwipeColor(0, 0, 0, 0.55)
        cd:SetHideCountdownNumbers(true)
        cd:EnableMouse(false)
        if not Try(button.SetDurationCooldown, button, cd) then cd:Hide() end
        top = CreateFrame("Frame", nil, button)
        top:SetAllPoints(button)
        top:SetFrameLevel(cd:GetFrameLevel() + 2)
        top:EnableMouse(false)
    end

    local count = top:CreateFontString(nil, "OVERLAY")
    C.StyleText(count, h > 36 and C.TEXT.body or C.TEXT.small)
    C.Paint(count, "text")
    if opts.low then count:SetPoint("TOPRIGHT", button, "TOPRIGHT", 1, 2)
    else count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 1) end
    if opts.textK then C.TextScale(count, opts.textK) end
    Try(button.SetApplicationCount, button, count)

    if row.timeFont and type(button.SetDurationText) == "function" then
        local time = button:CreateFontString(nil, "OVERLAY")
        C.StyleText(time, row.timeFont)
        C.Paint(time, "text")
        time:SetJustifyH("CENTER")
        time:SetWordWrap(false)
        time:SetPoint("TOP", button, "BOTTOM", 0, -((row.timeGap or 3) + row.timeFont * 0.1))
        if time.SetFixedColor then time:SetFixedColor(false) end
        local ok = Try(button.SetDurationText, button, time, { textFormatter = timeFormatter })
        if not ok then time:Hide() end
    elseif clock and not opts.bare and type(button.SetDurationText) == "function" then
        local time = top:CreateFontString(nil, "OVERLAY")
        C.StyleText(time, swipe and math.max(C.TEXT.small, w * 0.42) or C.TEXT.small)
        C.Paint(time, "text")
        time:SetJustifyH("LEFT")
        time:SetWordWrap(false)
        if opts.low then
            time:SetJustifyH("CENTER")
            time:SetPoint("CENTER", button, "BOTTOM", 0, 0)
        elseif swipe then
            time:SetJustifyH("CENTER")
            time:SetPoint("CENTER", button, "CENTER", 0, 0)
        else time:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 1) end
        if opts.textK then C.TextScale(time, opts.textK) end
        if time.SetFixedColor then time:SetFixedColor(false) end
        if not Try(button.SetDurationText, button, time, { textFormatter = plateTimeFormatter }) then time:Hide() end
    end

    Try(button.SetCancelAuraButtons, button, (not harmful and opts.cancel) and "RightButtonUp" or nil)
end

local function SortMethod(harmful)
    local m = AuraContainerSortMethod
    if not m then return end
    if harmful and m.UnitFrameDebuff then return m.UnitFrameDebuff end
    return m.ExpirationOnly or m.Default
end

local function SortDirection()
    return AuraContainerSortDirection and AuraContainerSortDirection.Normal
end

local function ValidFilter(filter)
    local check = AuraUtil and AuraUtil.IsValidFilterString
    if type(check) ~= "function" then return false end
    local ok, valid = pcall(check, filter)
    return ok and valid == true
end

local OUT = 4000
local function CreateContainer(parent, unit, row, groups, growX, perLine, opts)
    local c = CreateFrame("AuraContainer", nil, parent,
        DUL() and "CustomAuraContainerTemplate, DisableUntrustedLayoutScriptsTemplate" or "CustomAuraContainerTemplate")
    Try(c.EnableMouse, c, false)
    local layout = {
        elementWidth = row.w, elementHeight = row.h,
        elementSpacing = row.spacing,
        lineSpacing = opts.oneLine and OUT or (row.timeGap and (row.timeGap + row.timeFont * 1.2 + 4)) or row.spacing,
        groupSpacing = opts.oneLine and 0 or row.spacing, groupLineSpacing = opts.oneLine and OUT or row.spacing,
    }
    for i, g in ipairs(groups) do
        local lay = {}
        for k, v in pairs(layout) do lay[k] = v end
        lay.layoutIndex = i
        if opts.stack and i > 1 then
            lay.forceNewLine, lay.groupLineSpacing = true, opts.stack
        end
        local o = g.color and setmetatable({ color = g.color }, { __index = opts }) or opts
        c:AddAuraGroup(g.key, g.filter, {
            initializeFrame = function(button) StyleButton(button, row, g.harmful, o) end,
            candidateFilters = g.candidateFilters,
            maxFrameCount = g.max,
            sortMethod = SortMethod(g.harmful),
            sortDirection = SortDirection(),
            layout = lay,
        })
    end
    if unit then c:SetUnit(unit) end

    local anchor = (opts.up and "BOTTOM" or "TOP") .. (growX == "Left" and "RIGHT" or "LEFT")
    local flow = AnchorUtil.FlowDirection
    Try(c.SetFlowLayoutAnchorPoint, c, anchor)
    Try(c.SetFlowLayoutGrowthDirection, c, flow[growX], opts.up and flow.Up or flow.Down)
    Try(c.SetFlowLayoutMaximumLineSize, c, perLine * row.w + (perLine - 1) * row.spacing)
    for _, g in ipairs(groups) do Try(c.SetAuraGroupMaxFrameCount, c, g.key, g.max) end
    c.anchor = anchor
    c.harmful, c.mixed = groups[1].harmful, groups[1].harmful ~= groups[#groups].harmful
    return c
end

local function PlaceAt(c, group, row, centered, twin)
    M.spots = M.spots or {}
    if not twin then M.spots[#M.spots + 1] = { container = c, group = group, row = row, centered = centered } end
    c:ClearAllPoints()
    if centered then
        c:SetPoint("TOP", group, "TOPLEFT", (row.left + row.right) / 2, -row.top)
    elseif c.anchor == "TOPRIGHT" then
        c:SetPoint("TOPRIGHT", group, "TOPLEFT", row.right, -row.top)
    else
        c:SetPoint("TOPLEFT", group, "TOPLEFT", row.left, -row.top)
    end
end

local LINE_GAP = 5
local TARGET_AT = { modern = { 1455, 850 }, legacy = { 446, 206 } }
local function PlaceStack(parent, unit, group, near, far, growX, opts)
    opts.up, opts.stack = true, LINE_GAP
    local row, groups = near and near.row or far.row, {}
    for _, line in ipairs({ near or false, far or false }) do
        if line then groups[#groups + 1] = line end
    end
    local c = CreateContainer(parent, unit, row, groups, growX, row.n, opts)
    M.spots = M.spots or {}
    for _, line in ipairs(groups) do
        M.spots[#M.spots + 1] = { container = c, group = group, row = line.row,
            harmful = line.harmful or false, fromRight = growX == "Left" }
    end
    c:ClearAllPoints()
    c:SetPoint(c.anchor, group, "TOPLEFT", growX == "Left" and row.right or row.left, -(row.top + row.h))
    return c
end

local function AddItemEnchants(c, row, opts)
    local slots = AuraContainerItemEnchantmentSlot
    if not (slots and c.AddItemEnchantment) then return end
    local options = {
        initializeFrame = function(button) StyleButton(button, row, false, opts) end,
        hidePermanent = false,
    }
    if slots.MainHand then Try(c.AddItemEnchantment, c, slots.MainHand, options) end
    if slots.OffHand then Try(c.AddItemEnchantment, c, slots.OffHand, options) end
    Try(c.SetItemEnchantmentLayout, c, {
        elementWidth = row.w, elementHeight = row.h, elementSpacing = row.spacing,
        lineSpacing = row.spacing, groupSpacing = row.spacing, groupLineSpacing = row.spacing,
    })
end

local function Holder(group, secure)
    local tpl = secure and "SecureHandlerStateTemplate" or nil
    if DUL() then tpl = tpl and (tpl .. ", " .. DUL()) or DUL() end
    local f = CreateFrame("Frame", nil, group, tpl)
    f:SetAllPoints(group)
    f:SetFrameLevel(group:GetFrameLevel() + 20)
    Try(f.EnableMouse, f, false)
    return f
end

local function Suppress(frame)
    if not frame or frame.__gonkLent then return end
    frame.__gonkAlpha = true
    frame:SetAlpha(0)
    frame.__gonkAlpha = nil
    if not InCombatLockdown() then Try(frame.EnableMouse, frame, false) end
    if type(frame.auraFrames) == "table" and not InCombatLockdown() then
        for _, b in pairs(frame.auraFrames) do Try(b.EnableMouse, b, false) end
    end
    if not frame.__gonkHooked then
        frame.__gonkHooked = true
        hooksecurefunc(frame, "SetAlpha", function(f, a)
            if not f.__gonkAlpha and not f.__gonkLent and (ns.API.IsSecret(a) or a ~= 0) then
                f.__gonkAlpha = true
                f:SetAlpha(0)
                f.__gonkAlpha = nil
            end
        end)
    end
end

local function HideBlizzard(self)
    Suppress(_G.BuffFrame)
    Suppress(_G.DebuffFrame)
    if _G.EditModeManagerFrame and not self.editHooked then
        self.editHooked = true
        hooksecurefunc(_G.EditModeManagerFrame, "UpdateLayoutInfo", function()
            Suppress(_G.BuffFrame)
            Suppress(_G.DebuffFrame)
        end)
    end
    local tip = _G.BuffFrameTooltip
    if tip and not self.tipHooked then
        self.tipHooked = true
        tip:HookScript("OnShow", function(t)
            local on = _G.BuffFrame.__gonkLent or _G.DebuffFrame and _G.DebuffFrame.__gonkLent
            t:SetAlpha(on and 1 or 0)
        end)
    end
end

local function Lend(self, focus)
    local lent
    for _, n in ipairs({ "BuffFrame", "DebuffFrame" }) do
        local f = _G[n]
        if f and f.__gonkHooked then
            local on = f == focus or nil
            lent = lent or on
            if on ~= f.__gonkLent then
                f.__gonkLent = on
                if on then f:SetAlpha(1) else Suppress(f) end
            end
        end
    end
    for _, c in ipairs(self.own or {}) do Try(c.SetAlpha, c, lent and 0 or 1) end
end

local function Available()
    return C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo("CustomAuraContainerTemplate")
        and AuraContainerSortMethod and AnchorUtil and AnchorUtil.FlowDirection and true or false
end

local BAR_GAP, SITE_CLEAR = 10, 250
local function PerLine(row, least)
    local bar = C.Get("target-boss-health-frame")
    local site = C.Site("buffs")
    if site then
        bar = { x = 960, w = SITE_CLEAR - site[2] }
    end
    local x = bar and bar.x + bar.w or 1240
    local uf, tot = ns:GetModule("UnitFrames", true), C.Get("tot-health")
    if uf and tot and C.Layout() == "classic" then x = x + uf.BOSS_SIDE + tot.w end
    local room = C.Root():GetWidth() / 2 - (1920 - row.right) - (x - 960) - BAR_GAP
    return math.max(least, math.floor((room + row.spacing) / (row.w + row.spacing)))
end
M.PerLine = PerLine

local CURE, REST = "HARMFUL|RAID", "HARMFUL|!RAID"
local function PartyHarm(i, n)
    local key = "GonkastParty" .. i
    if not (ValidFilter(CURE) and ValidFilter(REST)) then
        return { { key = key .. "Harm", filter = "HARMFUL", harmful = true, max = n } }
    end
    local cure = { key = key .. "Cure", filter = CURE, harmful = true, max = n }
    return { cure, { key = key .. "Harm", filter = REST, harmful = true, max = n } }, cure
end

local function ShowCure(m, on)
    if not m.cure or m.cureOn == on then return end
    m.cureOn = on
    m.cure:SetAlpha(on and 1 or 0)
end

local function Build(self)
    if self.built then return true end
    if not Available() then return false end
    self.built = true
    local p = self.db.profile
    self.containers, self.own = {}, {}

    local buffs, debuffs = Row("buff"), Row("debuff")
    if buffs then
        local g = C.Group("AurasGroup", "TOPRIGHT")
        C.Seat(g, "buffs")
        local hideOnTarget = C.Layout() == "corners"
        local holder = Holder(g, hideOnTarget)
        if hideOnTarget then RegisterStateDriver(holder, "visibility", "[@target,exists] hide; show") end
        local opts = { tooltip = "ANCHOR_BOTTOMLEFT", cancel = true }
        local perLine = PerLine(buffs, p.wrapAfter)
        local bc = CreateContainer(holder, "player", buffs,
            { { key = "GonkastBuffs", filter = "HELPFUL", max = BUFF_MAX_DISPLAY or 32 } }, "Left", perLine, opts)
        PlaceAt(bc, g, buffs)
        AddItemEnchants(bc, buffs, opts)
        self.containers[#self.containers + 1] = bc
        self.own[#self.own + 1] = bc
        if debuffs then
            local dc = CreateContainer(holder, "player", debuffs,
                { { key = "GonkastDebuffs", filter = "HARMFUL", harmful = true, max = DEBUFF_MAX_DISPLAY or 16 } },
                "Left", perLine, opts)
            local gap = debuffs.top - (buffs.top + buffs.h)
            dc:ClearAllPoints()
            dc:SetPoint("TOPRIGHT", bc, "BOTTOMRIGHT", debuffs.right - buffs.right, -gap)
            self.containers[#self.containers + 1] = dc
            self.own[#self.own + 1] = dc
        end
        local hot = CreateFrame("Frame", "GonkastUIAurasHot", holder)
        local last = debuffs or buffs
        hot:SetPoint("TOPLEFT", g, "TOPLEFT", buffs.left - 6, -(buffs.top - 6))
        hot:SetPoint("BOTTOMRIGHT", g, "TOPLEFT", buffs.right + 6, -(last.top + last.h + 6))
    end

    local split = C.Layout() == "split"
    local corners = C.Layout() == "corners"
    local uf = ns:GetModule("UnitFrames", true)
    local nameL = C.Get("player-name-left")
    local c1, c5 = C.Get("player-combo-1"), C.Get("player-combo-5")
    local INNER_L = c1 and (c1.x - 6) or 878
    local INNER_R = c5 and (c5.x + c5.w + 6) or 1042
    local NAME_Y = nameL and nameL.y or 790
    local function Spot(r, side, line)
        local w = r.n * r.w + (r.n - 1) * r.spacing
        local top = NAME_Y - C.AURA_GAP - line * r.h - (line - 1) * LINE_GAP
        local out = {}
        for k, v in pairs(r) do out[k] = v end
        out.top = top
        if split then
            local te = C.Get("player-health-" .. side .. "-text")
            if side == "left" then out.left = te.x + C.NAME_EDGE; out.right = out.left + w
            else out.right = te.x + te.w - C.NAME_EDGE; out.left = out.right - w end
        elseif side == "left" then out.right, out.left = INNER_L, INNER_L - w
        else out.left, out.right = INNER_R, INNER_R + w end
        return out
    end

    local plates, like = C.Layout() == "plates", C.Like()
    if not (plates or like) then
        local pb = p.playerBuffs ~= false and Row("player-buff") or nil
        local pd = p.playerDebuffs ~= false and Row("player-debuff") or nil
        if pb or pd then
            local g = C.Group("PlayerAurasGroup", "BOTTOM")
            local holder = Holder(g)
            local opts = { tooltip = "ANCHOR_TOP", cancel = true }
            if corners and uf and uf.CornerPlayerShift then
                local dx, dy = uf.CornerPlayerShift()
                C.Shift(g, dx, dy, "BOTTOMLEFT")
            end
            if split or corners then
                local side = corners and "right" or "left"
                self.containers[#self.containers + 1] = PlaceStack(holder, "player", g,
                    pb and { key = "GonkastPlayerShort", filter = "HELPFUL", max = pb.n, row = Spot(pb, side, 1),
                        candidateFilters = { maxDuration = p.shortMaxDuration } },
                    pd and { key = "GonkastPlayerHarm", filter = "HARMFUL", harmful = true, max = pd.n,
                        row = Spot(pd, side, pb and 2 or 1) },
                    "Right", opts)
                if split then
                    local low = Spot(pb or pd, side, 1)
                    local high = pb and pd and Spot(pd, side, 2) or low
                    local hot = CreateFrame("Frame", "GonkastUIPlayerAurasHot", holder)
                    hot:SetPoint("TOPLEFT", g, "TOPLEFT", low.left - 6, -(high.top - 6))
                    hot:SetPoint("BOTTOMRIGHT", g, "TOPLEFT", math.max(low.right, high.right) + 6, -(low.top + low.h + 6))
                end
                pb, pd = nil, nil
            end
            if pb then
                local at = Spot(pb, "left", 1)
                local c = CreateContainer(holder, "player", at, { {
                    key = "GonkastPlayerShort", filter = "HELPFUL", max = pb.n,
                    candidateFilters = { maxDuration = p.shortMaxDuration },
                } }, "Left", pb.n, opts)
                PlaceAt(c, g, at)
                self.containers[#self.containers + 1] = c
            end
            if pd then
                local at = Spot(pd, "right", 1)
                local c = CreateContainer(holder, "player", at, { {
                    key = "GonkastPlayerHarm", filter = "HARMFUL", harmful = true, max = pd.n,
                } }, "Right", pd.n, opts)
                PlaceAt(c, g, at)
                self.containers[#self.containers + 1] = c
            end
        end
    end

    local th, td = p.targetBuffs ~= false, p.targetDebuffs ~= false
    if (th or td) and not plates then
        local ta = Row("target-aura")
        if ta and corners and uf and uf.CornerTargetShift then
            local g = C.Group("TargetAurasGroup", "TOPRIGHT")
            local dx, dy = uf.CornerTargetShift()
            C.Shift(g, dx, dy, "TOPRIGHT")
            local holder = Holder(g, true)
            RegisterStateDriver(holder, "visibility", "[@target,exists] show; hide")
            local n = ta.n + 1
            local row = {}
            for k, v in pairs(ta) do row[k] = v end
            row.n = n
            self.targetContainer = PlaceStack(holder, "target", g,
                th and { key = "GonkastTargetHelp", filter = "HELPFUL", max = n, row = Spot(row, "left", 1) },
                td and { key = "GonkastTargetHarm", filter = "HARMFUL", harmful = true, max = n, row = Spot(row, "left", th and 2 or 1) },
                "Left", { tooltip = "ANCHOR_BOTTOMLEFT" })
            self.containers[#self.containers + 1] = self.targetContainer
        elseif ta and split then
            local g = C.Group("TargetAurasGroup", "BOTTOM")
            local holder = Holder(g, true)
            RegisterStateDriver(holder, "visibility", "[@target,exists] show; hide")
            local n = ta.n + 1
            local row = {}
            for k, v in pairs(ta) do row[k] = v end
            row.n = n
            self.targetContainer = PlaceStack(holder, "target", g,
                td and { key = "GonkastTargetHarm", filter = "HARMFUL", harmful = true, max = n, row = Spot(row, "right", 1) },
                th and { key = "GonkastTargetHelp", filter = "HELPFUL", max = n, row = Spot(row, "right", td and 2 or 1) },
                "Left", { tooltip = "ANCHOR_TOPRIGHT" })
            self.containers[#self.containers + 1] = self.targetContainer
        elseif ta then
            local g = C.Group("TargetAurasGroup", like == "modern" and "BOTTOM" or like and "TOPLEFT" or "TOP")
            local holder = Holder(g, true)
            RegisterStateDriver(holder, "visibility", "[@target,exists] show; hide")
            local perLine = ta.n + 1
            local groups = {}
            if td then groups[1] = { key = "GonkastTargetHarm", filter = "HARMFUL", harmful = true, max = perLine } end
            if th then groups[#groups + 1] = { key = "GonkastTargetHelp", filter = "HELPFUL", max = perLine } end
            if like then
                local at, w = TARGET_AT[like], ta.right - ta.left
                ta.left, ta.top = at[1], at[2]
                ta.right = ta.left + w
            end
            local c = CreateContainer(holder, "target", ta, groups, "Right", perLine,
                { tooltip = "ANCHOR_BOTTOMRIGHT", stack = like and LINE_GAP or nil })
            PlaceAt(c, g, ta, not like)
            self.containers[#self.containers + 1] = c
            self.targetContainer = c
        end
    end

    if p.showParty and Row("party-1-debuff") then
        local g = uf and uf.PartyGroup and uf.PartyGroup("PartyAurasGroup") or C.Group("PartyAurasGroup", "LEFT")
        local mirror = uf and uf.PartyOnRight and uf.PartyOnRight()
        local grow = mirror and "Left" or "Right"
        self.partyContainers = {}
        self.partyFade = {}
        for i = 1, 4 do
            local unit = "party" .. i
            local pd, pb = Row("party-" .. i .. "-debuff"), Row("party-" .. i .. "-buff")
            if mirror then
                local edge = C.Get("party-1-health").x - 6
                for _, r in ipairs({ pd or false, pb or false }) do
                    if r then
                        local w = r.right - r.left
                        r.right, r.left = edge, edge - w
                    end
                end
            end
            if pd or pb then
                local holder = Holder(g, true)
                local when = "[group:raid] hide; [@" .. unit .. ",exists] show; hide"
                RegisterStateDriver(holder, "visibility", when)
                holder:SetAlpha(0)
                local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
                for _, r in ipairs({ pd, pb }) do
                    if r then
                        x0, y0 = math.min(x0, r.left), math.min(y0, r.top)
                        x1, y1 = math.max(x1, r.right), math.max(y1, r.top + r.h)
                    end
                end
                local hot = CreateFrame("Frame", nil, g)
                hot:SetPoint("TOPLEFT", g, "TOPLEFT", x0 - 4, -(y0 - 4))
                hot:SetSize(x1 - x0 + 8, y1 - y0 + 8)
                local m = { holder = holder, unit = unit, hot = hot, alpha = 0,
                            button = "GonkastUIPartyFrame" .. i, containers = {} }
                self.partyFade[#self.partyFade + 1] = m
                local opts = { tooltip = mirror and "ANCHOR_LEFT" or "ANCHOR_RIGHT", clock = true, oneLine = true }
                local function Keep(c)
                    self.containers[#self.containers + 1] = c
                    self.partyContainers[#self.partyContainers + 1] = c
                    m.containers[#m.containers + 1] = c
                end
                if pd then
                    local groups, cure = PartyHarm(i, pd.n)
                    local c = CreateContainer(holder, unit, pd, groups, grow, pd.n, opts)
                    PlaceAt(c, g, pd)
                    Keep(c)
                    if cure then
                        m.cure = Holder(g, true)
                        m.cure:SetFrameLevel(math.max(1, holder:GetFrameLevel() - 1))
                        RegisterStateDriver(m.cure, "visibility", when)
                        local own = CreateContainer(m.cure, unit, pd, { cure }, grow, pd.n, opts)
                        PlaceAt(own, g, pd, nil, true)
                        Keep(own)
                        ShowCure(m, true)
                        m.cure:HookScript("OnShow", function() M.RefreshPartyMember(m) end)
                    end
                end
                if pb then
                    local c = CreateContainer(holder, unit, pb, { {
                        key = "GonkastParty" .. i .. "Help", filter = "HELPFUL|PLAYER", max = pb.n,
                    } }, grow, pb.n, opts)
                    PlaceAt(c, g, pb)
                    Keep(c)
                end
                holder:HookScript("OnShow", function() M.RefreshPartyMember(m) end)
            end
        end
    end

    if self.partyFade then
        local FADE_IN, FADE_OUT = 0.15, 0.35
        local f = CreateFrame("Frame", "GonkastUIPartyAuraFade")
        local wait, moving = 0, false
        f:SetScript("OnUpdate", function(_, el)
            wait = wait + el
            if wait < 0.05 and not moving then return end
            el, wait = moving and wait or math.min(wait, 1 / 30), 0
            if self.testing then
                for _, m in ipairs(self.partyFade) do ShowCure(m, false) end
                return
            end
            moving = false
            local mode = self.db.profile.partyShow
            local stay = mode == "always" or mode == "combat" and UnitAffectingCombat("player")
            for _, m in ipairs(self.partyFade) do
                local b = _G[m.button]
                local want = stay or (b and b:IsVisible() and b:IsMouseOver()) or m.hot:IsMouseOver()
                    or (UnitExists(m.unit) and API.SafeBool(UnitIsUnit, m.unit, "target"))
                local t = want and 1 or 0
                if want and m.alpha == 0 then M.RefreshPartyMember(m) end
                if m.alpha ~= t then
                    local step = el / (want and FADE_IN or FADE_OUT)
                    m.alpha = want and math.min(1, m.alpha + step) or math.max(0, m.alpha - step)
                    m.holder:SetAlpha(m.alpha)
                    moving = moving or m.alpha ~= t
                end
                ShowCure(m, m.alpha < 1)
            end
        end)
        local function Grouped()
            local on = IsInGroup() or UnitExists("party1")
            f:SetShown(on and true or false)
            if on then return end
            moving = false
            for _, m in ipairs(self.partyFade) do
                m.alpha = 0
                m.holder:SetAlpha(0)
                ShowCure(m, true)
            end
        end
        f:RegisterEvent("GROUP_ROSTER_UPDATE")
        f:RegisterEvent("PLAYER_ENTERING_WORLD")
        f:SetScript("OnEvent", Grouped)
        Grouped()
    end

    HideBlizzard(self)
    if ns.Pad and ns.Pad.OnFocus and not self.focusHeard then
        self.focusHeard = true
        ns.Pad.OnFocus(function(f) Lend(self, f) end)
    end
    for _, c in ipairs(self.containers) do Try(c.UpdateAllAuras, c) end
    return true
end

local CONTROL, STEAL = { 0.64, 0.21, 0.93 }, { 1, 0.82, 0.2 }
local PLATE_CONTROL = {
    { key = "GonkastPlateControl", filter = "HARMFUL|CROWD_CONTROL|INCLUDE_NAME_PLATE_ONLY",
      harmful = true, max = 2, color = CONTROL },
}
local PLATE_OWN = {
    { key = "GonkastPlateOwn", filter = "HARMFUL|PLAYER|INCLUDE_NAME_PLATE_ONLY", without = "|!CROWD_CONTROL",
      harmful = true, max = 5 },
    { key = "GonkastPlateOthers", filter = "HARMFUL|INCLUDE_NAME_PLATE_ONLY", without = "|!PLAYER|!CROWD_CONTROL",
      needsWithout = true, harmful = true, max = 2, candidateFilters = { nameplateShowAll = true } },
}
local PLATE_HELP = {
    { key = "GonkastPlateSteal", filter = "HELPFUL|RAID_PLAYER_DISPELLABLE", max = 3, color = STEAL },
    { key = "GonkastPlateImportant", filter = "HELPFUL|IMPORTANT", without = "|!RAID_PLAYER_DISPELLABLE", max = 2 },
}
local function UpTo(g, n) return setmetatable({ max = n }, { __index = g }) end
local OTHERS = { key = "GonkastTargetOthers", filter = "HARMFUL|INCLUDE_NAME_PLATE_ONLY", without = "|!PLAYER|!CROWD_CONTROL",
    needsWithout = true, harmful = true }
local PLAIN = { key = "GonkastTargetBuffs", filter = "HELPFUL", without = "|!RAID_PLAYER_DISPELLABLE|!IMPORTANT", needsWithout = true }
local TARGET_HARM = { UpTo(PLATE_OWN[1], 6), UpTo(OTHERS, 6) }
local TARGET_HELP = { PLATE_HELP[1], PLATE_HELP[2], UpTo(PLAIN, 4) }
local AWAY_HARM = { UpTo(PLATE_CONTROL[1], 1), UpTo(PLATE_OWN[1], 3), UpTo(OTHERS, 2) }
local AWAY_HELP = { UpTo(PLATE_HELP[1], 2), UpTo(PLATE_HELP[2], 1), UpTo(PLAIN, 3) }
local PLATE_PER_LINE, PLATE_GAP = 5, 4
local HELP_SIZE, CONTROL_SIZE = 20, 30

local function PlateGroups(list)
    local out = {}
    for _, g in ipairs(list) do
        local filter = g.without and ValidFilter(g.filter .. g.without) and (g.filter .. g.without)
            or not g.needsWithout and ValidFilter(g.filter) and g.filter or nil
        if filter then out[#out + 1] = setmetatable({ filter = filter }, { __index = g }) end
    end
    return out
end

local function Ready(row)
    if row and not Available() and C_AddOns and C_AddOns.LoadAddOn then
        pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
    end
    return row and Available()
end

local function Follow(p)
    p.Set = function(unit)
        p.holder:SetShown(unit ~= nil)
        for _, c in ipairs(p.containers) do
            local on = unit ~= nil and not (p.off and p.off[p.names[c]])
            Try(c.SetEnabled, c, on)
            if p.names then Try(c.SetShown, c, on) end
            if on then
                Try(c.SetUnit, c, unit)
                Try(c.UpdateAllAuras, c)
            end
        end
    end
    return p
end

M.CreatePlate = function(f)
    local row = Row("nameplate-aura")
    if not Ready(row) then return end
    local holder = CreateFrame("Frame", nil, f, DUL())
    holder:SetAllPoints(f)
    holder:SetFrameLevel(f:GetFrameLevel() + 6)
    Try(holder.EnableMouse, holder, false)
    local p = { holder = holder, containers = {}, names = {}, by = {} }
    local opts = { plate = true, up = true }
    local bar = C.Get("nameplate-health-frame")
    local function Sized(size) return { w = size, h = size, spacing = 3 } end
    local function Make(name, list, r, grow, per)
        local groups = PlateGroups(list)
        if #groups == 0 then return end
        local c = CreateContainer(holder, nil, r, groups, grow, per, opts)
        p.containers[#p.containers + 1] = c
        p.names[c], p.by[name] = name, c
        return c
    end
    local own = Make("own", PLATE_OWN, row, "Right", PLATE_PER_LINE)
    local help = Make("help", PLATE_HELP, Sized(HELP_SIZE), "Left", 3)
    local control = Make("control", PLATE_CONTROL, Sized(CONTROL_SIZE), "Right", 2)
    local mid = bar.y + bar.h / 2 - f.canvasY
    local atLeft, atRight
    local k = 1
    p.Place = function(left, right)
        left, right = left or bar.x, right or bar.x + bar.w
        if left == atLeft and right == atRight then return end
        if InCombatLockdown() and holder:IsProtected() then return end
        atLeft, atRight = left, right
        if help then
            help:ClearAllPoints()
            help:SetPoint(help.anchor, holder, "TOPLEFT", (left - PLATE_GAP - f.canvasX) / k, -mid / k - HELP_SIZE / 2)
        end
        if control then
            control:ClearAllPoints()
            control:SetPoint(control.anchor, holder, "TOPLEFT", (right + PLATE_GAP - f.canvasX) / k, -mid / k - CONTROL_SIZE / 2)
        end
    end
    p.Scale = function(to)
        if to == p.k then return end
        if InCombatLockdown() and holder:IsProtected() then return end
        k, p.k = to, to
        for _, c in ipairs(p.containers) do c:SetScale(k) end
        if own then
            own:ClearAllPoints()
            own:SetPoint("BOTTOM", holder, "TOPLEFT", ((row.left + row.right) / 2 - f.canvasX) / k, -(row.top + row.h - f.canvasY) / k)
        end
        local left, right = atLeft, atRight
        atLeft, atRight = nil, nil
        p.Place(left, right)
    end
    p.Scale(1)
    p.Move = function(to)
        if InCombatLockdown() and holder:IsProtected() then return false end
        holder:SetParent(to)
        holder:ClearAllPoints()
        holder:SetAllPoints(to)
        holder:SetFrameLevel(to:GetFrameLevel() + 6)
        return true
    end
    return Follow(p)
end

local LOW = 0.68
local STRIPS = {
    own = TARGET_HARM, help = TARGET_HELP, control = PLATE_CONTROL,
    awayHarm = AWAY_HARM, awayHelp = AWAY_HELP,
    buffs = { { key = "GonkastFollowBuffs", filter = "HELPFUL" } },
    debuffs = { { key = "GonkastFollowDebuffs", filter = "HARMFUL", harmful = true } },
}
M.CreateStrips = function(f, list, textK)
    local base = Row("nameplate-aura")
    if not Ready(base) then return end
    local holder = CreateFrame("Frame", nil, f, DUL())
    holder:SetAllPoints(f)
    holder:SetFrameLevel(f:GetFrameLevel() + 24)
    Try(holder.EnableMouse, holder, false)
    local p = { holder = holder, containers = {} }
    local below
    local spots = {}
    for _, s in ipairs(list) do
        local row = { w = s.size, h = s.size, spacing = s.gap or 4 }
        local groups = PlateGroups(STRIPS[s.set])
        for _, g in ipairs(groups) do
            g.max = s.max or g.max
        end
        if #groups > 0 then
            local right = s.side == "RIGHT"
            local c = CreateContainer(holder, nil, row, groups, right and "Left" or "Right", s.per,
                { plate = true, up = not s.down, low = s.low and true, textK = s.low and (textK or 1) * (tonumber(s.low) or LOW) or textK, tips = true, tooltip = s.tooltip or "ANCHOR_TOP" })
            c:ClearAllPoints()
            if s.x then
                spots[c] = { s.x - f.canvasX, -(s.y - f.canvasY) }
                c:SetPoint(c.anchor, holder, "TOPLEFT", spots[c][1], spots[c][2])
            elseif below then
                c:SetPoint(c.anchor, below, right and "TOPRIGHT" or "TOPLEFT", 0, row.spacing)
            end
            below = c
            p.containers[#p.containers + 1] = c
            p[s.set] = c
        end
    end
    p.Scale = function(k)
        if k == (p.k or 1) or InCombatLockdown() and holder:IsProtected() then return end
        p.k = k
        for _, c in ipairs(p.containers) do
            c:SetScale(k)
            local at = spots[c]
            if at then
                c:ClearAllPoints()
                c:SetPoint(c.anchor, holder, "TOPLEFT", at[1] / k, at[2] / k)
            end
        end
    end
    return Follow(p)
end

local RAID_HARM = {
    { key = "GonkastRaidDispel", filter = "HARMFUL|RAID", harmful = true, max = 1 },
    { key = "GonkastRaidBoss", filter = "HARMFUL", without = "|!RAID", harmful = true, max = 1,
      candidateFilters = { isBossAura = true } },
}
M.CreateRaid = function(f)
    local row = Row("raid-aura")
    if not Ready(row) then return end
    local groups = PlateGroups(RAID_HARM)
    if #groups == 0 then return end
    local holder = CreateFrame("Frame", nil, f, DUL())
    holder:SetAllPoints(f)
    holder:SetFrameLevel(f:GetFrameLevel() + 10)
    Try(holder.EnableMouse, holder, false)
    local c = CreateContainer(holder, nil, row, groups, "Left", 2, { plate = true, bare = true })
    c:ClearAllPoints()
    c:SetPoint("TOPRIGHT", holder, "TOPLEFT", row.right - f.canvasX, -(row.top - f.canvasY))
    return Follow({ holder = holder, containers = { c } })
end

M.StyleButton = StyleButton
M.RefreshPartyMember = function(m)
    if not UnitExists(m.unit) then return end
    for _, c in ipairs(m.containers) do
        Try(c.SetEnabled, c, true)
        Try(c.SetUnit, c, m.unit)
        Try(c.UpdateAllAuras, c)
    end
end

M.SetPartyShow = function(self, mode) self.db.profile.partyShow = mode end

M.OnEnable = function(self)
    local ev = CreateFrame("Frame")
    self.events = ev
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("ADDON_LOADED")
    ev:RegisterEvent("PLAYER_TARGET_CHANGED")
    ev:RegisterEvent("GROUP_ROSTER_UPDATE")
    ev:SetScript("OnEvent", function(_, event)
        if not self.built then
            Build(self)
            return
        end
        if event == "PLAYER_TARGET_CHANGED" then
            if self.targetContainer then Try(self.targetContainer.UpdateAllAuras, self.targetContainer) end
        elseif event == "GROUP_ROSTER_UPDATE" then
            C_Timer.After(0.2, function()
                for _, m in ipairs(self.partyFade or {}) do M.RefreshPartyMember(m) end
            end)
        elseif event == "PLAYER_ENTERING_WORLD" then
            HideBlizzard(self)
            for _, c in ipairs(self.containers) do Try(c.UpdateAllAuras, c) end
        end
    end)
    if not Build(self) and C_AddOns and C_AddOns.LoadAddOn then
        pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
        Build(self)
    end
end
