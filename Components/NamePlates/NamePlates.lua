local _, ns = ...

local M = ns:NewModule("NamePlates")
M.label = "Nameplates"
M.standDowns = { "MyCustomFrames", "Plater", "Platynator", "EllesmereUINameplates", "Kui_Nameplates", "TidyPlates_ThreatPlates" }
M.defaults = { profile = { friendlyNameOnly = true, npcNames = true, guild = false, plateDebuffs = true, plateControl = true, plateBuffs = true, aurasTargetOnly = false, threat = true, threatBar = true, foeClass = false, spacing = "normal", size = 1, auraSize = 1, castBar = "bar" } }

local C = ns.Canvas
local API = ns.API
local pcall = pcall

local NEUTRAL = { 0.55, 0.47, 0.14 }
local plates = {}
local box, health

local offscreen = CreateFrame("Frame", nil, UIParent)
offscreen:Hide()
local storedParents = setmetatable({}, { __mode = "k" })
local hookedUF = setmetatable({}, { __mode = "k" })

local function ShowOnlyName(uf, show)
    if not (uf and TextureLoadingGroupMixin) then return end
    local fn = show and TextureLoadingGroupMixin.AddTexture or TextureLoadingGroupMixin.RemoveTexture
    pcall(fn, { textures = uf }, "showOnlyName")
    local hb = uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar
    if hb then pcall(fn, { textures = hb }, "showOnlyName") end
    local cb = uf.castBar or (uf.CastBarsContainer and uf.CastBarsContainer.castBar)
    if cb then
        pcall(fn, { textures = cb }, "showOnlyName")
        pcall(fn, { textures = cb }, "widgetsOnly")
    end
end

local function HideBlizzard(nameplate)
    local uf = nameplate.UnitFrame
    if not uf then return end
    uf.__gonkForcing = true
    pcall(uf.SetAlpha, uf, 0)
    uf.__gonkForcing = false
    for i = 1, uf:GetNumChildren() do
        local child = select(i, uf:GetChildren())
        if child and child ~= uf.SoftTargetFrame and child ~= uf.WidgetContainer and not child:IsForbidden() and not child:IsProtected() then
            if not storedParents[child] then storedParents[child] = uf end
            child:SetParent(offscreen)
        end
    end
    if uf.WidgetContainer then pcall(uf.WidgetContainer.SetIgnoreParentAlpha, uf.WidgetContainer, true) end
    if uf.castBar then pcall(uf.castBar.UnregisterAllEvents, uf.castBar) end
    ShowOnlyName(uf, true)
    if not hookedUF[uf] then
        hookedUF[uf] = true
        hooksecurefunc(uf, "SetAlpha", function(self, a)
            if self.__gonkForcing or not a or a == 0 then return end
            local np = self:GetParent()
            local u = np and (np.namePlateUnitToken or np.unitToken)
            if not (u and plates[u]) then return end
            self.__gonkForcing = true
            self:SetAlpha(0)
            self.__gonkForcing = false
        end)
    end
end

local function RestoreBlizzard(nameplate)
    local uf = nameplate and nameplate.UnitFrame
    if not uf then return end
    pcall(uf.SetAlpha, uf, 1)
    if uf.WidgetContainer then pcall(uf.WidgetContainer.SetIgnoreParentAlpha, uf.WidgetContainer, false) end
    ShowOnlyName(uf, false)
    for child, parent in pairs(storedParents) do
        if parent == uf and child:GetParent() == offscreen then
            pcall(child.SetParent, child, parent)
            storedParents[child] = nil
        end
    end
end

local function IsObject(unit)
    local okG, guid = pcall(UnitGUID, unit)
    if okG and API.IsSafeString(guid) then return guid:match("^GameObject%-") ~= nil end
    local okT, ctype = pcall(UnitCreatureType, unit)
    local okR, reaction = pcall(UnitReaction, "player", unit)
    return okT and ctype == nil and okR and reaction == nil
end

local PlaceRaid
PlaceRaid = function(f)
    f.raid:ClearAllPoints()
    if f.nameOnly then
        local rs = 24
        f.raid:SetSize(rs, rs)
        f.raid:SetPoint("LEFT", f.nameOnlyText, "RIGHT", 4, 0)
    else
        local rs = 28
        C.Place(f.raid, nil, f, { x = f.classBox.x + (f.classBox.w - rs) / 2, y = f.classBox.y + (f.classBox.h - rs) / 2, w = rs, h = rs })
    end
end

local QUEST_SIZE = 30
local FACTION_SIZE = 27
local SIZE, VIVID, NAME_FONT, HEALTH_FONT = 1.15, 1.4, 14, 13
local NAME_W, VEIL_W, VEIL_H, VEIL = 230, 170, 34, 0.6
local size = 1
local function PlateScale() return C.Root():GetEffectiveScale() * SIZE * size end

local AIM = { k = 1.2, size = 24, foot = 6.4, gap = 2, color = { 0.957, 0.941, 0.886 } }
local function Rescale(f)
    if InCombatLockdown() and f:IsProtected() then return end
    local k = PlateScale() * (f.isAimed and AIM.k or 1)
    f:SetScale(k)
    if f.pad then f.pad:SetScale(k) end
end

local function Build(nameplate)
    local f = CreateFrame("Frame", nil, nameplate)
    f:SetIgnoreParentScale(true)
    f:SetSize(box.w, box.h)
    f.canvasX, f.canvasY = box.x, box.y
    local dx = (health.x + health.w / 2) - (box.x + box.w / 2)
    local dy = (health.y + health.h / 2) - (box.y + box.h / 2)
    f:SetPoint("CENTER", nameplate, "CENTER", -dx, dy)
    f.health = C.Bar(f, "nameplate-health")
    local fe = C.Get("nameplate-health-frame")
    f.outline = f.health.frameTex and fe and C.Select(f.health, f.health.frameTex, fe.tex)
        or C.Image(f, "nameplate-selected (outline)", "BACKGROUND", 0, true)
    if f.health.frameTex and fe then f.threat = C.Threat(f.health, f.health.frameTex, fe.tex, M.THREAT_EDGE) end
    f.name = C.Text(f, "nameplate-name")
    C.StyleText(f.name, NAME_FONT)
    f.name:ClearAllPoints()
    f.name:SetWidth(NAME_W)
    f.name:SetPoint("BOTTOM", f.health, "TOP", 0, 0)
    f.veil = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    f.veil:SetTexture("Interface\\AddOns\\GonkastUI\\Media\\FX\\soft_light.tga")
    f.veil:SetVertexColor(0, 0, 0, VEIL)
    f.veil:SetSize(VEIL_W, VEIL_H)
    f.veil:SetPoint("CENTER", f.name, "CENTER")
    if f.health.text then
        C.StyleText(f.health.text, HEALTH_FONT)
        f.health.text:ClearAllPoints()
        f.health.text:SetPoint("CENTER", f.health.bar, "CENTER", 0, 0)
    end
    local ne = C.Get("nameplate-name")
    f.nameOnlyText = f:CreateFontString(nil, "OVERLAY")
    C.StyleText(f.nameOnlyText, ne and ne.font or 12)
    f.nameOnlyText:SetWordWrap(false)
    f.nameOnlyText:SetJustifyH("CENTER")
    C.Names(f.nameOnlyText)
    f.nameOnlyText:SetPoint("CENTER", f, "CENTER", dx, -dy)
    f.nameOnlyText:Hide()
    f.guildText = f:CreateFontString(nil, "OVERLAY")
    C.StyleText(f.guildText, (ne and ne.font or 12) - 2)
    f.guildText:SetWordWrap(false)
    f.guildText:SetJustifyH("CENTER")
    C.Names(f.guildText)
    C.Paint(f.guildText, "sub")
    f.guildText:SetPoint("TOP", f.nameOnlyText, "BOTTOM", 0, -1)
    f.guildText:Hide()
    f.faction = C.Image(f, "nameplate-faction", "ARTWORK")
    if f.faction then C.Place(f.faction, nil, f, C.BadgeBox(C.Get("nameplate-faction"), FACTION_SIZE)) end
    f.marker = C.Image(f, "nameplate-marker", "ARTWORK")
    local he = C.Get("nameplate-health-frame")
    local ck, cgap = 36, 23
    f.class = f:CreateTexture(nil, "ARTWORK", nil, 2)
    f.classBox = { x = he.x + he.w + cgap - ck / 2, y = he.y + he.h / 2 - ck / 2, w = ck, h = ck }
    f.class:Hide()
    f.quest = CreateFrame("Frame", nil, f)
    f.quest.box = { x = he.x - QUEST_SIZE - 1, y = he.y + (he.h - QUEST_SIZE) / 2, w = QUEST_SIZE, h = QUEST_SIZE }
    f.quest.icon = f.quest:CreateTexture(nil, "OVERLAY")
    f.quest.icon:SetSize(QUEST_SIZE, QUEST_SIZE)
    f.quest.icon:SetPoint("CENTER", f.quest, "CENTER", 0, 0)
    f.quest.icon:SetTexture(ns.Icons.quest)
    C.IconShadow(f.quest, f.quest.icon)
    f.quest:Hide()
    f.raid = f:CreateTexture(nil, "OVERLAY")
    PlaceRaid(f)
    f.raid:SetTexture(C.RAID_ICONS)
    f.raid:Hide()
    f.hostile = C.Tint("nameplate-health-fill") or { 0.53, 0.13, 0.1 }
    f.friendly = C.Tint("player-health-left-fill") or { 0.27, 0.46, 0.16 }
    f.np = nameplate
    nameplate.__gonk = f
    return f
end

local covered
local QuestMark, UpdateFaction, Sides

local watched = {}
local function Watch(fs, f)
    if not fs or watched[fs] then return end
    watched[fs] = f or true
    local again = function() local p = watched[fs]; if type(p) == "table" then QuestMark(p) elseif covered then QuestMark(covered) end end
    hooksecurefunc(fs, "SetText", again)
    hooksecurefunc(fs, "SetFormattedText", again)
end

local function SetShownWithShadow(tex, shown)
    if not tex then return end
    tex:SetShown(shown)
    if tex.shadow then tex.shadow:SetShown(shown) end
end

local function RefreshBadge()
    local uf = ns:GetModule("UnitFrames", true)
    if uf and uf.RefreshTargetBadge then uf:RefreshTargetBadge() end
end

local function HookQuest(np, w)
    w.__gonk = true
    local function Kind(kind)
        return function()
            if w.__gonkKind == kind then return end
            w.__gonkKind = kind
            QuestMark(np.__gonk)
        end
    end
    w.Icon:SetTexture(nil)
    hooksecurefunc(w, "ShowNormalIcon", Kind("own"))
    hooksecurefunc(w, "ShowPartyIcon", Kind("party"))
    hooksecurefunc(w, "ShowNoQuest", Kind(nil))
    hooksecurefunc(w, "UpdateLayout", function() QuestMark(np.__gonk) end)
    hooksecurefunc(w, "UpdateAlpha", function() np.__gonk.quest:SetAlpha(w.Icon:GetAlpha()) end)
    w:HookScript("OnHide", Kind(nil))
    if w.unit then w:UpdateQuest() end
end

QuestMark = function(f)
    local np = f and f.np
    local w = np and np.UnitFrame and np.UnitFrame.PlumberQuestIndicator
    if not w then return end
    if not w.__gonk then HookQuest(np, w) end
    local q, kind = f.quest, f.unit and w.__gonkKind or nil
    if q.kind ~= kind then
        q.kind = kind
        q.icon:SetDesaturated(kind == "party")
        if f.unit and not f.nameOnly then UpdateFaction(f) end
    end
    q:SetShown(kind ~= nil and f ~= covered)
    Sides(f)
    if f == covered then RefreshBadge() end
    if not (f.unit and f:IsShown()) then return end
    if f.nameOnly then
        q:ClearAllPoints()
        q:SetPoint(C.NameLeft(f.nameOnlyText))
        q:SetSize(QUEST_SIZE, QUEST_SIZE)
        Watch(f.nameOnlyText, f)
    else
        C.Place(q, nil, f, q.box)
    end
    local fs
    if f == covered then
        local uf = ns:GetModule("UnitFrames", true)
        fs = uf and uf.target and uf.target.name
        Watch(fs)
    end
    local host = fs and fs:GetParent() or q
    w:ClearAllPoints()
    if fs then w:SetPoint(C.NameLeft(fs)) else w:SetPoint("CENTER", q, "CENTER") end
    w:SetFrameStrata(host:GetFrameStrata())
    w:SetFrameLevel(host:GetFrameLevel() + 10)
end

M.TargetQuest = function() return covered and covered.quest.kind ~= nil or false end

local function UpdateHealth(f)
    API.SetHealthBar(f.health.bar, f.unit)
    if f.health.text then API.SetHealthText(f.health.text, f.unit, "percent") end
end

local classFoes = false
M.ClassFoes = function() return classFoes end

local function UpdateColor(f)
    if f.shade then C.SetFillColor(f.health.bar, f.shade[1], f.shade[2], f.shade[3]) return end
    local unit, c = f.unit, f.hostile
    if API.SafeBool(UnitIsPlayer, unit) then
        if not API.SafeBool(UnitCanAttack, "player", unit) then
            c = C.ClassFill(unit) or f.friendly
        elseif classFoes then
            c = C.ClassFill(unit) or f.hostile
        end
    else
        local okR, reaction = pcall(UnitReaction, unit, "player")
        if okR and API.IsSafeNumber(reaction) then
            c = reaction >= 5 and f.friendly or reaction == 4 and NEUTRAL or f.hostile
        end
    end
    local k = math.min(VIVID, 1 / math.max(c[1], c[2], c[3], 0.01))
    C.SetFillColor(f.health.bar, c[1] * k, c[2] * k, c[3] * k)
end

local LEVEL_FALLBACK = "ffd24d"
local LEVEL_SKULL = "ff2020"

local function LevelColor(level)
    if API.IsSafeString(level) then return LEVEL_SKULL end
    if not API.IsSafeNumber(level) or type(GetCreatureDifficultyColor) ~= "function" then return LEVEL_FALLBACK end
    local ok, c = pcall(GetCreatureDifficultyColor, level)
    if not (ok and type(c) == "table" and c.r) then return LEVEL_FALLBACK end
    return ("%02x%02x%02x"):format(math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
end

local function UpdateName(f)
    local unit, fs = f.unit, f.name
    local okN, name = pcall(UnitName, unit)
    local okL, level = pcall(UnitLevel, unit)
    if okL and API.IsSafeNumber(level) and level < 0 then level = "??" end
    local color = okL and LevelColor(level) or LEVEL_FALLBACK
    if not (okN and okL and pcall(fs.SetFormattedText, fs, "%s  |cff%s%s|r", name, color, level)) and okN then
        pcall(fs.SetText, fs, name)
    end
end

UpdateFaction = function(f)
    if f.quest.kind then return SetShownWithShadow(f.faction, false) end
    local ok, faction = pcall(UnitFactionGroup, f.unit)
    faction = ok and API.IsSafeString(faction) and faction
    local key = faction == "Alliance" and "icon/alliance" or faction == "Horde" and "icon/horde"
    if key then C.ApplyTexture(f.faction, key) end
    SetShownWithShadow(f.faction, key and true or false)
    Sides(f)
end

local function UpdateClass(f)
    local ok, cls = pcall(UnitClassification, f.unit)
    cls = API.UnitIsBoss(f.unit) and "worldboss" or ok and API.IsSafeString(cls) and cls or nil
    if f.nameOnly or f.raid:IsShown() then cls = nil end
    C.ClassEmblem(f.class, cls, f.classBox)
    Sides(f)
end

local BADGE = 28
local SPACING = {
    close = { side = 8, top = 2, bottom = 3 },
    normal = { side = 16, top = 6, bottom = 8 },
    wide = { side = 22, top = 14, bottom = 18 },
}
local NAME_H, ALLY_W, ALLY_H = 17, 110, 18
local spacing, crowd = SPACING.normal, 0

local function Margin(key)
    local v = spacing[key]
    return v + (math.min(v, SPACING.close[key]) - v) * crowd
end

local function Fit(f, left, right)
    local b = f.pad
    if not b then return end
    local he = C.Get("nameplate-health-frame")
    local x0, y0, x1, y1
    if f.nameOnly then
        local cx, cy = he.x + he.w / 2, he.y + he.h / 2
        local w, h = ALLY_W, ALLY_H
        if f.quiet then w, h = 2, 2 end
        x0, x1 = cx - w / 2, cx + w / 2
        y0, y1 = cy - h / 2, cy + h / 2
    else
        x0 = math.min(he.x - Margin("side"), left or he.x)
        x1 = math.max(he.x + he.w + Margin("side"), right or 0)
        y0, y1 = he.y - NAME_H - Margin("top"), he.y + he.h + Margin("bottom")
        if f.castBottom then y1 = math.max(y1, f.castBottom + SPACING.close.bottom) end
    end
    if b.x0 == x0 and b.y0 == y0 and b.x1 == x1 and b.y1 == y1 then return end
    b.x0, b.y0, b.x1, b.y1 = x0, y0, x1, y1
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", f, "TOPLEFT", x0 - f.canvasX, -(y0 - f.canvasY))
    b:SetPoint("BOTTOMRIGHT", f, "TOPLEFT", x1 - f.canvasX, -(y1 - f.canvasY))
end

AIM.Place = function(f)
    if not f.isAimed then
        if f.arrow then f.arrow:Hide() end
        return
    end
    local t = f.arrow
    if not t then
        t = f:CreateTexture(nil, "OVERLAY")
        t:SetTexture(API.GetMedia("FX\\aim"))
        t:SetVertexColor(unpack(C.SELECT_COLOR))
        t:SetSize(AIM.size, AIM.size)
        f.arrow = t
    end
    local own = f.aurasShown and f.auras and not (f.auras.off and f.auras.off.own) and f.auras.by and f.auras.by.own
    t:ClearAllPoints()
    if not (own and pcall(t.SetPoint, t, "BOTTOM", own, "TOP", 0, 1 - AIM.foot)) then
        t:SetPoint("BOTTOM", f.nameOnly and f.nameOnlyText or f.name, "TOP", 0, AIM.gap - AIM.foot)
    end
    t:Show()
end

local function PadAuras(f)
    AIM.Place(f)
    local b = f.pad
    if not b then return end
    for name, tex in pairs(b.auras) do
        local c = f.aurasShown and f.auras and f.auras.by and f.auras.by[name]
        if c and not (f.auras.off and f.auras.off[name]) then
            if tex.on ~= c then
                tex.on = c
                tex:ClearAllPoints()
                pcall(tex.SetPoint, tex, "TOPLEFT", c, "TOPLEFT", 0, SPACING.close.top)
                pcall(tex.SetPoint, tex, "BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)
            end
            tex:Show()
        else
            tex.on = nil
            tex:Hide()
        end
    end
end

Sides = function(f)
    if not f.unit then return end
    local left, right
    if f.quest:IsShown() then left = f.quest.box.x
    elseif f.faction and f.faction:IsShown() then
        local e = C.Get("nameplate-faction")
        left = e and e.x + (e.w - FACTION_SIZE) / 2
    end
    if f.raid:IsShown() or f.class:IsShown() then right = f.classBox.x + (f.classBox.w + BADGE) / 2 end
    Fit(f, left, right)
    if f.auras and f.aurasShown then f.auras.Place(left, right) end
end

M.Sides = function(f) Sides(f) end
M.IsCovered = function(f) return f == covered end
M.plates = plates

local function UpdateRaid(f)
    C.PaintRaidMark(f.raid, f.unit)
    SetShownWithShadow(f.marker, false)
end

local aurasOn, aurasTargetOnly, aurasBroken = true, false, false
local aurasOff = {}

local panels = {}
local function Panel(f, fresh)
    if not fresh then
        for _, p in ipairs(panels) do
            if not p.owner.aurasShown and p.Move(f) then
                p.owner.auras = nil
                p.owner = f
                return p
            end
        end
    end
    local au = ns:GetModule("Auras", true)
    local ok, p = xpcall(function() return au and au.CreatePlate(f) end, geterrorhandler())
    if not (ok and p) then aurasBroken = true return end
    p.owner = f
    p.off = aurasOff
    p.Scale(M.auraK or 1)
    panels[#panels + 1] = p
    return p
end

local WARM = 6
local function Warm()
    if #panels >= (aurasTargetOnly and 1 or WARM) or not aurasOn or aurasBroken then return end
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(box.w, box.h)
    f:SetPoint("CENTER")
    f:Hide()
    f.canvasX, f.canvasY = box.x, box.y
    f.auras = Panel(f, true)
    if f.auras then f.auras.Set(nil) end
    C_Timer.After(0.2, Warm)
end

local function UpdateAuras(f)
    local want = aurasOn and not aurasBroken and f ~= covered and f.unit and not f.nameOnly
        and (f.isTarget or not aurasTargetOnly) and API.SafeBool(UnitCanAttack, "player", f.unit) and true or false
    if want == (f.aurasShown or false) then return end
    if want and not f.auras then
        f.auras = Panel(f)
        if not f.auras then return end
    end
    f.aurasShown = want
    if want then Sides(f) end
    f.auras.Set(want and f.unit or nil)
    PadAuras(f)
end

local SHADE = { good = { 0.2, 0.6, 0.16 }, warn = { 0.55, 0.72, 0.08 }, bad = { 1, 0.80, 0.05 } }
M.THREAT_EDGE = { 1, 0.90, 0.15 }
M.SHADE = SHADE
local threatOn, shadeOn, fighting, grouped = true, true, false, false
local isTank, otherTank = false, false

local function RoleOf(unit)
    local ok, role = pcall(UnitGroupRolesAssigned, unit)
    return ok and API.IsSafeString(role) and role or nil
end

local function ReadRoles()
    grouped = IsInGroup() and true or false
    local role = RoleOf("player")
    if not role or role == "NONE" then
        local spec = GetSpecialization and GetSpecialization()
        role = spec and GetSpecializationRole and GetSpecializationRole(spec) or nil
    end
    isTank, otherTank = role == "TANK", false
    if not (grouped and isTank) then return end
    local raid = IsInRaid()
    for i = 1, raid and 40 or 4 do
        local u = (raid and "raid" or "party") .. i
        if UnitExists(u) and RoleOf(u) == "TANK" and not API.SafeBool(UnitIsUnit, u, "player") then otherTank = true break end
    end
end

local function OnGroup(unit)
    local who = unit .. "target"
    return API.SafeBool(UnitCanAttack, "player", unit) and API.SafeBool(UnitAffectingCombat, unit)
        and (API.SafeBool(UnitPlayerOrPetInParty, who) or API.SafeBool(UnitPlayerOrPetInRaid, who))
end

local function ThreatState(f)
    local unit = f.unit
    if not (threatOn and fighting and grouped and unit) or f.nameOnly then return end
    local ok, st = pcall(UnitThreatSituation, "player", unit)
    if not ok then return end
    if type(st) == "nil" and OnGroup(unit) then st = 0 end
    if not API.IsSafeNumber(st) then return end
    if not isTank then return st >= 2 and "bad" or st == 1 and "warn" or "good" end
    if st >= 2 then
        local okL, lead = pcall(UnitThreatLeadSituation, "player", unit)
        return (st == 2 or okL and API.IsSafeNumber(lead) and lead > 0) and "warn" or "good"
    end
    local who = RoleOf(unit .. "target")
    if who == "TANK" or otherTank and (who == nil or who == "NONE") then return end
    return "bad"
end

local function TintTarget()
    local uf = ns:GetModule("UnitFrames", true)
    if uf and uf.TintTarget then uf.TintTarget(covered and covered.shade or nil) end
end

local function UpdateThreat(f)
    local state = ThreatState(f)
    local shade = shadeOn and SHADE[state] or nil
    if f.threat then f.threat(state == "bad") end
    if shade == f.shade then return end
    f.shade = shade
    if f.unit and not f.nameOnly then UpdateColor(f) end
    if f == covered then TintTarget() end
end

local function UpdateAllThreat()
    for _, f in pairs(plates) do UpdateThreat(f) end
end

local UpdateQuiet
local OTHER_ALPHA, OUTLINE_ALPHA, OUTLINE_FADE = 0.72, 0.85, 0.25
local hasTarget = false

local function Outline(f, on)
    local o = f.outline
    if on and not o:IsShown() and not f.nameOnly then
        if not o.__gonkFade and o.CreateAnimationGroup then
            local ag = o:CreateAnimationGroup()
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(0)
            a:SetToAlpha(OUTLINE_ALPHA)
            a:SetDuration(OUTLINE_FADE)
            a:SetSmoothing("OUT")
            o.__gonkFade = ag
        end
        o:Show()
        if o.__gonkFade then o.__gonkFade:Play() end
    elseif not on then
        if o.__gonkFade then o.__gonkFade:Stop() end
        o:Hide()
    end
end

AIM.Edge = function(f)
    local c = f.isAimed and AIM.color or C.SELECT_COLOR
    f.outline:SetVertexColor(c[1], c[2], c[3])
    f.outline:SetAlpha(f.nameOnly and 0 or OUTLINE_ALPHA)
    Outline(f, f.isTarget or f.isAimed)
    AIM.Place(f)
end

AIM.Plate = function(unit)
    local ok, np = pcall(C_NamePlate.GetNamePlateForUnit, unit, true)
    return ok and np or nil
end

AIM.Read = function()
    local enemy, friend, act = AIM.Plate("softenemy"), AIM.Plate("softfriend"), AIM.Plate("softinteract")
    for _, f in pairs(plates) do
        local np = f:GetParent()
        local on = not f.isTarget and (np == enemy or np == friend
            or np == act and not API.SafeBool(UnitCanAttack, "player", f.unit)) or false
        if on ~= (f.isAimed or false) then
            f.isAimed = on
            Rescale(f)
            AIM.Edge(f)
            UpdateQuiet(f)
        end
    end
end

local function StackBounds(nameplate, f)
    if not nameplate.SetStackingBoundsFrame then return end
    local b = nameplate.__gonkPad
    if not b then
        b = CreateFrame("Frame", nil, nameplate)
        b:EnableMouse(false)
        b:SetIgnoreParentScale(true)
        b.auras = {}
        for _, name in ipairs({ "core", "own", "help", "control" }) do
            local tex = b:CreateTexture(nil, "BACKGROUND")
            tex:SetColorTexture(0, 0, 0, 0)
            if name == "core" then tex:SetAllPoints(b)
            else
                tex:Hide()
                b.auras[name] = tex
            end
        end
        nameplate.__gonkPad = b
        f.pad = b
    end
    b:SetScale(PlateScale())
    b:Show()
    Sides(f)
    pcall(nameplate.SetStackingBoundsFrame, nameplate, b)
end

local CROWD_FROM, CROWD_TO = 6, 10
local function Crowd()
    local n = 0
    for _, f in pairs(plates) do if not f.nameOnly then n = n + 1 end end
    local function Step(k) return k <= CROWD_FROM and 0 or k >= CROWD_TO and 1 or 0.5 end
    local v = Step(n)
    if v < crowd then v = Step(n + 2) end
    if v == crowd then return end
    crowd = v
    for _, f in pairs(plates) do Sides(f) end
end

local function UpdateTarget()
    local tp = C_NamePlate.GetNamePlateForUnit("target", true)
    hasTarget = UnitExists("target") and true or false
    for _, f in pairs(plates) do f.isTarget = tp ~= nil and f:GetParent() == tp end
    AIM.Read()
    for _, f in pairs(plates) do
        AIM.Edge(f)
        UpdateQuiet(f)
        if not f.isTarget then UpdateAuras(f) end
    end
    for _, f in pairs(plates) do
        if f.isTarget then UpdateAuras(f) end
    end
end

local FRIENDLY_NPC = { 0.45, 0.85, 0.35 }
local ALLY_FIGHT = 0.55
local nameOnlyOn, guildOn = true, false

local function IsNameOnly(f)
    return nameOnlyOn and not API.SafeBool(UnitCanAttack, "player", f.unit)
end

local function ApplyMode(f)
    local only = IsNameOnly(f)
    if f.nameOnly == only then return only end
    f.nameOnly = only
    local holder = f.health
    if holder then holder:SetShown(not only) end
    if only then
        SetShownWithShadow(f.faction, false)
        SetShownWithShadow(f.marker, false)
    end
    AIM.Edge(f)
    f.name:SetShown(not only)
    f.veil:SetShown(not only)
    f.nameOnlyText:SetShown(only)
    if not only then f.guildText:Hide() end
    PlaceRaid(f)
    QuestMark(f)
    return only
end

local LEVEL_WORD = (_G.TOOLTIP_UNIT_LEVEL or _G.LEVEL or "Level"):gsub("%%%d*%$?s", ""):match("^%s*(.-)%s*$")
local function IsLevel(line)
    if type(line) ~= "table" then return false end
    local kind = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.UnitLevel
    if kind and API.IsSafeNumber(line.type) and line.type == kind then return true end
    return API.IsSafeString(line.leftText) and LEVEL_WORD ~= "" and line.leftText:find(LEVEL_WORD, 1, true) ~= nil
end

local function Trade(unit)
    local get = C_TooltipInfo and C_TooltipInfo.GetUnit
    if not get then return end
    local ok, data = pcall(get, unit)
    local lines = ok and type(data) == "table" and data.lines
    local line = lines and lines[2]
    if not line or IsLevel(line) or not IsLevel(lines[3]) then return end
    if API.IsSafeString(line.leftText) and line.leftText ~= "" then return line.leftText end
end

local function UpdateGuild(f)
    local under
    if not API.SafeBool(UnitIsPlayer, f.unit) then
        under = Trade(f.unit)
    elseif guildOn then
        local ok, guild = pcall(GetGuildInfo, f.unit)
        under = ok and guild or nil
    end
    f.guildText:SetShown(under ~= nil and pcall(f.guildText.SetFormattedText, f.guildText, "<%s>", under))
end

local function UpdateNameOnly(f)
    local unit, fs = f.unit, f.nameOnlyText
    UpdateGuild(f)
    local okN, name = pcall(UnitName, unit)
    if okN then pcall(fs.SetText, fs, name) end
    if API.SafeBool(UnitIsPlayer, unit) and C.PaintClass(fs, unit) then return end
    fs:SetTextColor(FRIENDLY_NPC[1], FRIENDLY_NPC[2], FRIENDLY_NPC[3])
end

UpdateQuiet = function(f)
    local quiet = f ~= covered and f.nameOnly and not API.SafeBool(UnitIsPlayer, f.unit)
    f.quest:SetIgnoreParentAlpha(quiet and true or false)
    if f == covered then
        f:SetAlpha(0)
    elseif quiet then
        local on = f.isAimed or API.SafeBool(UnitIsUnit, f.unit, "target") or API.SafeBool(UnitIsUnit, f.unit, "softinteract")
        f:SetAlpha(on and 1 or 0)
        if on and not f.guildText:IsShown() then UpdateGuild(f) end
    else
        local free = f.isTarget or f.isAimed
        local a = (hasTarget and not free) and OTHER_ALPHA or 1
        if fighting and f.nameOnly and not free then a = math.min(a, ALLY_FIGHT) end
        f:SetAlpha(a)
    end
    f.quiet = quiet and f:GetAlpha() == 0
    Sides(f)
end

local function UpdateAll(f)
    if ApplyMode(f) then
        UpdateNameOnly(f)
        UpdateRaid(f)
        UpdateClass(f)
        if f.raid:IsShown() then SetShownWithShadow(f.marker, false) end
        UpdateQuiet(f)
        UpdateAuras(f)
        UpdateThreat(f)
        M.SyncCast(f)
        return
    end
    UpdateQuiet(f)
    UpdateHealth(f)
    UpdateColor(f)
    UpdateName(f)
    UpdateFaction(f)
    UpdateRaid(f)
    UpdateClass(f)
    UpdateAuras(f)
    UpdateThreat(f)
    M.SyncCast(f)
end

local function Added(unit)
    local nameplate = C_NamePlate.GetNamePlateForUnit(unit, true)
    if not nameplate or nameplate:IsForbidden() or IsObject(unit) then return end
    local f = nameplate.__gonk or Build(nameplate)
    f.unit = unit
    f.isTarget, f.isAimed, f.aurasShown = false, false, false
    f:SetScale(PlateScale())
    f:SetFrameLevel(nameplate:GetFrameLevel() + 1)
    f:Show()
    StackBounds(nameplate, f)
    plates[unit] = f
    UpdateAll(f)
    HideBlizzard(nameplate)
    UpdateTarget()
    QuestMark(f)
    Crowd()
    C_Timer.After(0, function() if f.unit == unit then QuestMark(f) end end)
end

local function Removed(unit)
    local f = plates[unit]
    if not f then return end
    plates[unit] = nil
    local nameplate = C_NamePlate.GetNamePlateForUnit(unit, true)
    if nameplate then RestoreBlizzard(nameplate) end
    f.unit, f.isTarget = nil, false
    UpdateAuras(f)
    UpdateThreat(f)
    M.SyncCast(f)
    f:Hide()
    if f.pad then f.pad:Hide() end
    Crowd()
end

local NPC_IN_INSTANCE = ns.IsForever and "0" or "1"
local PET_IN_INSTANCE = ns.IsForever and "0" or "1"
local NPC_CVAR = { "nameplateShowFriendlyNpcs", "nameplateShowFriendlyNPCs" }
local INSTANCE_CVARS = {
    { { "nameplateShowFriendlyPlayers", "nameplateShowFriends" }, "1" },
    { { "nameplateShowOnlyNameForFriendlyPlayerUnits" }, "1" },
    { NPC_CVAR, NPC_IN_INSTANCE },
    { { "nameplateShowFriendlyPlayerPets" }, PET_IN_INSTANCE },
    { { "nameplateShowFriendlyPlayerTotems" }, PET_IN_INSTANCE },
    { { "nameplateShowFriendlyPlayerGuardians" }, PET_IN_INSTANCE },
    { { "nameplateShowFriendlyPlayerMinions" }, PET_IN_INSTANCE },
    { { "nameplateShowFriendlyPets" }, PET_IN_INSTANCE },
    { { "nameplateShowFriendlyTotems" }, PET_IN_INSTANCE },
    { { "nameplateShowFriendlyGuardians" }, PET_IN_INSTANCE },
    { { "nameplateShowFriendlyMinions" }, PET_IN_INSTANCE },
    { { "ShowClassColorInFriendlyNameplate" }, "1" },
    { { "nameplateMinScale" }, nil, 0.95 },
    { { "nameplateMaxScale" }, nil, 0.95 },
}

local function Wanted(item, before)
    if item[1] == NPC_CVAR and M.db.profile.npcNames == false then return "0" end
    if not item[3] then return item[2] end
    local n = tonumber(before)
    return n and ("%.3f"):format(n * item[3]) or before
end

local function Same(a, b)
    if a == b then return true end
    local x, y = tonumber(a), tonumber(b)
    return x ~= nil and y ~= nil and math.abs(x - y) < 0.002
end

local function CVarName(names)
    for _, n in ipairs(names) do
        local ok, v = pcall(GetCVar, n)
        if ok and v ~= nil then return n end
    end
end
local INSTANCE_NAME_SIZE = 10

local function SeenNPCs(clear)
    local g = ns.db.global
    local who = UnitGUID("player")
    if not who then return end
    g.npNpcSeen = g.npNpcSeen or {}
    local cv = CVarName(NPC_CVAR)
    g.npNpcSeen[who] = not clear and cv and GetCVar(cv) or nil
end

local function ForgetNPCs()
    local g = ns.db.global
    g.npFriendlyNpcBefore = nil
    for _, n in ipairs(NPC_CVAR) do
        if g.npInstanceCVars and g.npInstanceCVars[n] ~= nil then g.npInstanceCVars[n] = "0" end
    end
end

local function NoticeNPCs(self)
    if not nameOnlyOn then return end
    local seen, who = ns.db.global.npNpcSeen, UnitGUID("player")
    local cv = CVarName(NPC_CVAR)
    local was, now = seen and who and seen[who], cv and GetCVar(cv)
    if not was or not now or was == now then return end
    seen[who] = now
    self.db.profile.npcNames = now ~= "0"
    if now == "0" then ForgetNPCs() end
end

local function InGroupInstance()
    local ok, inInst, kind = pcall(IsInInstance)
    return ok and inInst and (kind == "party" or kind == "raid" or kind == "scenario")
end

local function ApplyInstanceCVars(self)
    local want = nameOnlyOn and InGroupInstance()
    local g = ns.db.global
    local saved = g.npInstanceCVars
    if not want and saved == nil then return end
    if want and saved then
        local missing = false
        for _, item in ipairs(INSTANCE_CVARS) do
            local cv = CVarName(item[1])
            if cv and (saved[cv] == nil or not Same(GetCVar(cv), Wanted(item, saved[cv]))) then missing = true end
        end
        if not missing then return end
    end
    if InCombatLockdown() then self.cvarPending = true return end
    self.cvarPending = false
    if want then
        local fresh = saved == nil
        saved = saved or {}
        for _, item in ipairs(INSTANCE_CVARS) do
            local cv = CVarName(item[1])
            if cv then
                if saved[cv] == nil then saved[cv] = GetCVar(cv) end
                local v = Wanted(item, saved[cv])
                if not Same(GetCVar(cv), v) then pcall(SetCVar, cv, v) end
            end
        end
        g.npInstanceCVars = saved
        if fresh and SystemFont_NamePlate and SystemFont_NamePlate.GetFont then
            local file, height, flags = SystemFont_NamePlate:GetFont()
            g.npInstanceFont = { file = file, height = height, flags = flags }
            pcall(SystemFont_NamePlate.SetFont, SystemFont_NamePlate, C.FontPath(), INSTANCE_NAME_SIZE, flags or "")
        end
    else
        for cv, v in pairs(saved) do pcall(SetCVar, cv, v) end
        g.npInstanceCVars = nil
        local f = g.npInstanceFont
        if f and SystemFont_NamePlate and SystemFont_NamePlate.SetFont then
            pcall(SystemFont_NamePlate.SetFont, SystemFont_NamePlate, f.file, f.height, f.flags or "")
        end
        g.npInstanceFont = nil
    end
    SeenNPCs(not nameOnlyOn)
end

local function ApplyWorldNPCs(self)
    if InGroupInstance() then return end
    local cv = CVarName(NPC_CVAR)
    if not cv then return end
    local g = ns.db.global
    if InCombatLockdown() then self.cvarPending = true return end
    if nameOnlyOn and self.db.profile.npcNames == false then
        g.npFriendlyNpcBefore = nil
        if GetCVar(cv) ~= "0" then pcall(SetCVar, cv, "0") end
    elseif nameOnlyOn then
        if GetCVar(cv) ~= "1" then
            if g.npFriendlyNpcBefore == nil then g.npFriendlyNpcBefore = GetCVar(cv) end
            pcall(SetCVar, cv, "1")
        end
    elseif g.npFriendlyNpcBefore ~= nil then
        pcall(SetCVar, cv, g.npFriendlyNpcBefore)
        g.npFriendlyNpcBefore = nil
    end
    SeenNPCs(not nameOnlyOn)
end

local WORLD_NAMES = { "UnitNameNPC", "UnitNameFriendlySpecialNPCName", "UnitNameInteractiveNPC" }
local function ApplyWorldNames()
    local saved, cv = ns.db.global.npRecommended, CVarName(NPC_CVAR)
    if not saved or saved.held or not cv or InCombatLockdown() or InGroupInstance() then return end
    local bare = GetCVar(cv) == "0"
    if bare == (saved.bare or false) then return end
    saved.bare = bare or nil
    for _, name in ipairs(WORLD_NAMES) do
        local was = saved.cvars[name]
        if was and was ~= "0" and GetCVar(name) == (bare and "0" or was) then pcall(SetCVar, name, bare and was or "0") end
    end
end

local function ApplyCVars(self)
    NoticeNPCs(self)
    M.TakeAgain(self)
    ApplyInstanceCVars(self)
    ApplyWorldNPCs(self)
    ApplyWorldNames()
end

local function FriendlyNonPlayer(unit)
    local okF, friend = pcall(UnitIsFriend, "player", unit)
    if not (okF and friend == true) then return false end
    local okP, isPlayer = pcall(UnitIsPlayer, unit)
    return not (okP and isPlayer == true)
end

local function WantNativeNameOnly()
    return not ns.IsForever and nameOnlyOn and InGroupInstance()
end

local function SetNativeNameOnly(uf, show)
    local mix = TextureLoadingGroupMixin
    if not (uf and mix) then return end
    local fn = show and mix.AddTexture or mix.RemoveTexture
    local function Flag(region, key)
        if region then pcall(fn, { textures = region }, key) end
    end
    Flag(uf, "showOnlyName")
    local hbc = uf.HealthBarsContainer
    Flag(hbc and hbc.healthBar, "showOnlyName")
    local cb = uf.castBar or (uf.CastBarsContainer and uf.CastBarsContainer.castBar)
    Flag(cb, "showOnlyName")
    Flag(cb, "widgetsOnly")
end

local nativeHooked, nativeApplied = false, false
local function HookNativeNameOnly()
    if nativeHooked or not NamePlateUnitFrameMixin then return end
    nativeHooked = true
    hooksecurefunc(NamePlateUnitFrameMixin, "UpdateNameClassColor", function(uf)
        local unit = uf.unit
        if unit and WantNativeNameOnly() and FriendlyNonPlayer(unit) then SetNativeNameOnly(uf, true) end
    end)
end

local function SweepNativeNameOnly()
    local want = WantNativeNameOnly()
    if not want and not nativeApplied then return end
    if want then HookNativeNameOnly() end
    nativeApplied = want
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    for _, np in ipairs(C_NamePlate.GetNamePlates(true) or {}) do
        local uf = np.UnitFrame
        if uf and uf.unit and FriendlyNonPlayer(uf.unit) then SetNativeNameOnly(uf, want) end
    end
end

M.Cover = function(self, f)
    if covered == f then return end
    local old = covered
    covered = f
    for _, p in ipairs({ old or false, f or false }) do
        if p and p.unit then UpdateQuiet(p) UpdateAuras(p) QuestMark(p) M.SyncCast(p) end
    end
    TintTarget()
    RefreshBadge()
end

M.SetNameOnly = function(self, on)
    self.db.profile.friendlyNameOnly = on and true or false
    nameOnlyOn = self.db.profile.friendlyNameOnly
    for _, f in pairs(plates) do UpdateAll(f) end
    ApplyCVars(self)
    SweepNativeNameOnly()
end

M.NpcNames = function(self)
    if self:IsEnabled() then NoticeNPCs(self) end
    return self.db.profile.npcNames ~= false
end

M.SetNpcNames = function(self, on)
    self.db.profile.npcNames = on and true or false
    if not on then ForgetNPCs() end
    if not nameOnlyOn then return end
    SeenNPCs()
    ApplyCVars(self)
end

M.SetGuild = function(self, on)
    self.db.profile.guild = on and true or false
    guildOn = self.db.profile.guild
    for _, f in pairs(plates) do if f.nameOnly then UpdateGuild(f) end end
end

M.SetAuraSize = function(self, v)
    self.db.profile.auraSize = v
    M.auraK = math.max(0.7, math.min(1.6, tonumber(v) or 1))
    for _, p in ipairs(panels) do p.Scale(M.auraK) end
end

M.ApplyAuras = function(self)
    local p = self.db.profile
    if p.auras == false then p.plateDebuffs, p.plateControl, p.plateBuffs = false, false, false end
    p.auras = nil
    aurasOff.own, aurasOff.control, aurasOff.help = not p.plateDebuffs, not p.plateControl, not p.plateBuffs
    aurasOn = (p.plateDebuffs or p.plateControl or p.plateBuffs) and true or false
    aurasTargetOnly = p.aurasTargetOnly and true or false
    aurasBroken = false
    for _, f in pairs(plates) do
        UpdateAuras(f)
        if f.aurasShown then f.auras.Set(f.unit) end
        PadAuras(f)
    end
end

local STACKING = "nameplateStackingTypes"
local function EnemyBit() return Enum and Enum.NamePlateStackType and Enum.NamePlateStackType.Enemy or 1 end

M.Stacking = function()
    local get = C_CVar and C_CVar.GetCVarBitfield
    if not get then return end
    local ok, on = pcall(get, STACKING, EnemyBit())
    if ok then return on end
end

M.SetStacking = function(self, on)
    if InCombatLockdown() then self.stackWant = on and true or false return end
    self.stackWant = nil
    ns.db.global.npStackOurs, ns.db.global.npStackHeld = nil, nil
    pcall(C_CVar.SetCVarBitfield, STACKING, EnemyBit(), on and true or false)
end

local RECOMMENDED = {}
for value, names in pairs({
    ["0"] = "UnitNameOwn UnitNameNPC UnitNameFriendlySpecialNPCName UnitNameHostleNPC UnitNameInteractiveNPC UnitNameNonCombatCreatureName "
        .. "UnitNameFriendlyPlayerName UnitNameFriendlyMinionName UnitNameFriendlyPetName UnitNameFriendlyGuardianName UnitNameFriendlyTotemName "
        .. "UnitNameEnemyPlayerName UnitNameEnemyMinionName UnitNameEnemyPetName UnitNameEnemyGuardianName UnitNameEnemyTotemName",
    ["1"] = "nameplateShowAll nameplateShowEnemies nameplateShowEnemyMinions nameplateShowEnemyPets nameplateShowEnemyGuardians nameplateShowEnemyTotems "
        .. "nameplateShowEnemyMinus nameplateShowFriendlyPlayers nameplateShowFriendlyPlayerMinions nameplateShowFriendlyPlayerPets "
        .. "nameplateShowFriendlyPlayerGuardians nameplateShowFriendlyPlayerTotems nameplateShowOnlyNameForFriendlyPlayerUnits "
        .. "nameplateUseClassColorForFriendlyPlayerUnitNames nameplateShowFriendlyRealmName nameplateShowFriendlyNpcs nameplateShowOffscreen",
}) do
    for cv in names:gmatch("%S+") do RECOMMENDED[cv] = value end
end

local function Kept(cv)
    local g = ns.db.global
    if g.npInstanceCVars and g.npInstanceCVars[cv] ~= nil then return g.npInstanceCVars, cv end
    if g.npFriendlyNpcBefore ~= nil and (cv == NPC_CVAR[1] or cv == NPC_CVAR[2]) then return g, "npFriendlyNpcBefore" end
end

local function ReadSetting(cv)
    local t, k = Kept(cv)
    if t then return t[k] end
    local ok, v = pcall(GetCVar, cv)
    return ok and v or nil
end

local function WriteSetting(cv, v)
    local t, k = Kept(cv)
    if t then t[k] = v else pcall(SetCVar, cv, v) end
end

local function StackBits()
    local kind = Enum and Enum.NamePlateStackType
    return { EnemyBit(), kind and kind.Friendly or 2 }
end

M.Recommended = function()
    local g = ns.db.global
    if g.npRecommendWant ~= nil then return g.npRecommendWant end
    return g.npRecommended ~= nil
end

M.SetRecommended = function(_, on)
    local g = ns.db.global
    on = on and true or false
    if InCombatLockdown() then g.npRecommendWant = on return end
    g.npRecommendWant = nil
    local saved = g.npRecommended
    if on == (saved ~= nil) then return end
    if on then
        saved = { cvars = {}, stack = {} }
        g.npRecommended = saved
        local off = M.db.profile.npcNames == false
        for cv, v in pairs(RECOMMENDED) do
            local was = ReadSetting(cv)
            if was ~= nil and not (off and tContains(NPC_CVAR, cv)) then
                saved.cvars[cv] = was
                if was ~= v then WriteSetting(cv, v) end
            end
        end
        ApplyWorldNames()
        if M.Stacking() == nil then return end
        for i, bit in ipairs(StackBits()) do
            local ok, was = pcall(C_CVar.GetCVarBitfield, STACKING, bit)
            saved.stack[i] = ok and was and true or false
            pcall(C_CVar.SetCVarBitfield, STACKING, bit, true)
        end
    else
        for cv, was in pairs(saved.cvars) do
            if ReadSetting(cv) == RECOMMENDED[cv] then WriteSetting(cv, was) end
        end
        for i, bit in ipairs(StackBits()) do
            if saved.stack[i] ~= nil then pcall(C_CVar.SetCVarBitfield, STACKING, bit, saved.stack[i]) end
        end
        g.npRecommended = nil
    end
end

local function LateRecommended()
    local want = ns.db.global.npRecommendWant
    if want ~= nil then M:SetRecommended(want) end
end

local function FirstStacking(self)
    local g = ns.db.global
    if g.npStacked or InCombatLockdown() then return end
    local on = M.Stacking()
    if on == nil then return end
    g.npStacked = true
    if not on then
        self:SetStacking(true)
        g.npStackOurs = true
    end
end

local function Stack(bit, on) pcall(C_CVar.SetCVarBitfield, STACKING, bit, on) end

local function LendRecommended(saved)
    if not saved or saved.held then return end
    local held = { cvars = {}, stack = {} }
    saved.held = held
    for cv, was in pairs(saved.cvars) do
        if was ~= RECOMMENDED[cv] and ReadSetting(cv) == RECOMMENDED[cv] then
            held.cvars[cv] = true
            WriteSetting(cv, was)
        end
    end
    if M.Stacking() == nil then return end
    for i, bit in ipairs(StackBits()) do
        local ok, on = pcall(C_CVar.GetCVarBitfield, STACKING, bit)
        if saved.stack[i] == false and ok and on then
            held.stack[i] = true
            Stack(bit, false)
        end
    end
end

M.GiveBack = function(self, leaving)
    local g = ns.db.global
    if leaving then NoticeNPCs(self) end
    LendRecommended(g.npRecommended)
    if g.npStackOurs and not g.npStackHeld and M.Stacking() then
        g.npStackHeld = true
        Stack(EnemyBit(), false)
    end
    nameOnlyOn = false
    ApplyInstanceCVars(self)
    if g.npFriendlyNpcBefore ~= nil then
        local cv = CVarName(NPC_CVAR)
        if cv then pcall(SetCVar, cv, g.npFriendlyNpcBefore) end
        g.npFriendlyNpcBefore = nil
    end
    SeenNPCs(true)
end

M.TakeAgain = function(self)
    local g = ns.db.global
    local saved = g.npRecommended
    local held = saved and saved.held
    if not (held or g.npStackHeld) then return end
    if InCombatLockdown() then self.cvarPending = true return end
    if held then
        saved.held = nil
        for cv in pairs(held.cvars) do
            if ReadSetting(cv) == saved.cvars[cv] then WriteSetting(cv, RECOMMENDED[cv]) end
        end
        for i, bit in ipairs(StackBits()) do
            if held.stack[i] then Stack(bit, true) end
        end
    end
    if g.npStackHeld then
        g.npStackHeld = nil
        Stack(EnemyBit(), true)
    end
end

local function ReadSize(self)
    local v = self.db.profile.size
    size = type(v) == "number" and math.max(0.7, math.min(1.5, v)) or 1
end

M.SetSize = function(self, v)
    self.db.profile.size = v
    ReadSize(self)
    for _, f in pairs(plates) do Rescale(f) end
end

M.SetSpacing = function(self, key)
    self.db.profile.spacing = key
    spacing = SPACING[key] or SPACING.normal
    for _, f in pairs(plates) do Sides(f) end
end

M.SetThreat = function(self, on)
    self.db.profile.threat = on and true or false
    threatOn = self.db.profile.threat
    UpdateAllThreat()
end

M.SetThreatBar = function(self, on)
    self.db.profile.threatBar = on and true or false
    shadeOn = self.db.profile.threatBar
    UpdateAllThreat()
end

M.SetClassFoes = function(self, on)
    self.db.profile.foeClass = on and true or false
    classFoes = self.db.profile.foeClass
    for _, f in pairs(plates) do if f.unit and not f.nameOnly then UpdateColor(f) end end
    local uf = ns:GetModule("UnitFrames", true)
    if uf and uf.RefreshTargetColor then uf.RefreshTargetColor() end
end

M.OnEnable = function(self)
    C.OnRescale(function()
        for _, f in pairs(plates) do Rescale(f) end
    end)
    if not C_NamePlate or not C_NamePlate.GetNamePlateForUnit then return end
    nameOnlyOn = self.db.profile.friendlyNameOnly ~= false
    guildOn = self.db.profile.guild == true
    ReadSize(self)
    self:SetAuraSize(self.db.profile.auraSize)
    self:ApplyAuras()
    spacing = SPACING[self.db.profile.spacing] or SPACING.normal
    threatOn = self.db.profile.threat ~= false
    shadeOn = self.db.profile.threatBar ~= false
    classFoes = self.db.profile.foeClass == true
    local items = {}
    for _, n in ipairs({ "nameplate-health", "nameplate-name", "nameplate-faction", "nameplate-marker",
                         "nameplate-selected (outline)", "nameplate-aura-1", "nameplate-aura-3" }) do
        items[#items + 1] = n
    end
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, n in ipairs(items) do
        local e = C.Get(n)
        if e then
            x0, y0 = math.min(x0, e.x), math.min(y0, e.y)
            x1, y1 = math.max(x1, e.x + (e.w or 0)), math.max(y1, e.y + (e.h or 0))
        end
    end
    box = { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }
    health = C.Get("nameplate-health")
    if not health then return end

    self:StartCasts()
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
                         "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_FACTION", "UNIT_CLASSIFICATION_CHANGED",
                         "RAID_TARGET_UPDATE", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED",
                         "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED" }) do
        ev:RegisterEvent(e)
    end
    for _, e in ipairs({ "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED", "PLAYER_SOFT_FRIEND_CHANGED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    pcall(ev.RegisterEvent, ev, "PLAYER_GUILD_UPDATE")
    pcall(ev.RegisterEvent, ev, "INSTANCE_ENCOUNTER_ENGAGE_UNIT")
    ev:RegisterEvent("UNIT_SPELLCAST_START")
    ev:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
    ev:SetScript("OnEvent", function(_, event, unit)
        if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
            ApplyCVars(self)
            FirstStacking(self)
            LateRecommended()
            SweepNativeNameOnly(); C_Timer.After(1, SweepNativeNameOnly)
        elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
            if unit and unit:match("^nameplate") and WantNativeNameOnly() and FriendlyNonPlayer(unit) then
                local np = C_NamePlate.GetNamePlateForUnit(unit, true)
                if np and np.UnitFrame then SetNativeNameOnly(np.UnitFrame, true) end
            end
        elseif event == "PLAYER_REGEN_ENABLED" then
            for _, p in ipairs(panels) do p.Scale(M.auraK) end
            for _, f in pairs(plates) do Rescale(f) Sides(f) end
            if self.stackWant ~= nil then self:SetStacking(self.stackWant) end
            FirstStacking(self)
            LateRecommended()
            if self.cvarPending then ApplyCVars(self) end
        elseif event == "PLAYER_SOFT_ENEMY_CHANGED" or event == "PLAYER_SOFT_FRIEND_CHANGED" then AIM.Read()
        elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
            AIM.Read()
            for _, f in pairs(plates) do UpdateQuiet(f) end
        elseif event == "NAME_PLATE_UNIT_ADDED" then
            Added(unit)
            if WantNativeNameOnly() and unit and FriendlyNonPlayer(unit) then
                HookNativeNameOnly()
                local np = C_NamePlate.GetNamePlateForUnit(unit, true)
                if np and np.UnitFrame then SetNativeNameOnly(np.UnitFrame, true) end
            end
        elseif event == "NAME_PLATE_UNIT_REMOVED" then Removed(unit)
        elseif event == "PLAYER_TARGET_CHANGED" then UpdateTarget()
        elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" then for _, f in pairs(plates) do UpdateClass(f) end
        elseif event == "RAID_TARGET_UPDATE" then for _, f in pairs(plates) do UpdateRaid(f) UpdateClass(f) end
        elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
            C_Timer.After(0, function()
                for _, f in pairs(plates) do Rescale(f) end
            end)
        else
            local f = unit and plates[unit]
            if not f then return end
            if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
                if not f.nameOnly then API.Live(UpdateHealth, f) end
            elseif event == "UNIT_FACTION" then UpdateAll(f)
            elseif event == "UNIT_CLASSIFICATION_CHANGED" then UpdateClass(f)
            elseif f.nameOnly then UpdateNameOnly(f)
            else UpdateName(f) end
        end
    end)
    local tv = CreateFrame("Frame")
    for _, e in ipairs({ "UNIT_THREAT_LIST_UPDATE", "UNIT_TARGET", "UNIT_THREAT_SITUATION_UPDATE", "PLAYER_REGEN_DISABLED",
                         "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED",
                         "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_ENTERING_WORLD" }) do
        pcall(tv.RegisterEvent, tv, e)
    end
    tv:SetScript("OnEvent", function(_, event, unit)
        if event == "UNIT_THREAT_LIST_UPDATE" or event == "UNIT_TARGET" then
            local f = unit and plates[unit]
            if f then UpdateThreat(f) end
            return
        elseif event == "UNIT_THREAT_SITUATION_UPDATE" then
            if unit ~= "player" then return end
        elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
            fighting = event == "PLAYER_REGEN_DISABLED"
            for _, f in pairs(plates) do if f.nameOnly then UpdateQuiet(f) end end
        else
            fighting = UnitAffectingCombat("player") and true or false
            ReadRoles()
        end
        UpdateAllThreat()
    end)
    fighting = UnitAffectingCombat("player") and true or false
    ReadRoles()
    C_Timer.After(2, Warm)
    for _, np in ipairs(C_NamePlate.GetNamePlates(true) or {}) do
        local u = np.namePlateUnitToken or np.unitToken
        if u then Added(u) end
    end
end
