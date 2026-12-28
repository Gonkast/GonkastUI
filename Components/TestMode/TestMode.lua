local _, ns = ...

local M = ns:NewModule("TestMode")
M.label = "Test mode (made-up party, bosses, raid and arena)"

local C = ns.Canvas
local ICON = "Interface\\Icons\\"

M.SCENES = { "off", "party", "boss", "raid", "arena", "all" }
M.SCENE_NAMES = { off = "Off", party = "Party", boss = "Dungeon boss", raid = "Raid", arena = "Arena", all = "Everything" }
M.OPTIONS = {
    { "casts", "Casting: you, your target and an arena enemy" },
    { "locked", "Your target's cast can't be interrupted" },
    { "auras", "Buffs and debuffs" },
    { "low", "Low health: you and the healer" },
    { "dead", "One member dead, one offline" },
    { "range", "One member out of range" },
    { "combo", "Full combo points" },
    { "shields", "Shields and incoming heals" },
    { "threat", "One member has aggro" },
    { "big", "Raid of 40 (off: 20)" },
}
M.opt = { casts = true, auras = true, shields = true }

local PARTY = {
    { name = "Brokk", class = "WARRIOR", role = "TANK", power = "RAGE", hp = 0.91, pw = 0.45, leader = true, shield = 0.22 },
    { name = "Thalindra", class = "DRUID", role = "HEALER", hp = 0.63, pw = 0.70, low = true, heal = 0.14, shield = 0.10 },
    { name = "Mireya", class = "MAGE", role = "DAMAGER", hp = 0.97, pw = 0.38, dead = DEAD or "Dead", range = true, threat = true },
    { name = "Velzar", class = "WARLOCK", role = "DAMAGER", hp = 0.79, pw = 0.86, dead = PLAYER_OFFLINE or "Offline" },
}
local BOSSES = {
    { name = "Gorvath the Unbroken", hp = 0.78 }, { name = "Lady Sereth", hp = 0.64 },
    { name = "Ashmaw", hp = 0.41 }, { name = "Keeper Ulmar", hp = 0.92 }, { name = "Stonebound Sentinel", hp = 0.23 },
}
local TARGET = {
    party = { name = "Den Grunt", level = "|cffffd15c62|r", tot = "Brokk", hp = 0.72 },
    boss = { name = BOSSES[1].name, level = "|cffff2020??|r", tot = "Brokk", hp = 0.78, boss = true },
}
TARGET.raid, TARGET.all = TARGET.boss, TARGET.boss
TARGET.arena = { name = "Ragnor", level = "|cffffd15c80|r", tot = "Thalindra", hp = 0.88 }
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "MONK",
    "DRUID", "DEMONHUNTER", "EVOKER" }
local NAMES = { "Brokk", "Thalindra", "Mireya", "Velzar", "Osric", "Kaelith", "Dorna", "Fenwick", "Sylvara", "Grommash",
    "Ilyana", "Torvald", "Nerissa", "Zulkan", "Auberon", "Pippa", "Ragnor", "Elowen", "Maldrek", "Quilla",
    "Harkon", "Sable", "Wrenna", "Durgan", "Lysandra", "Corvus", "Tamsin", "Ulfgar", "Vesper", "Yorick",
    "Ashlyn", "Bramwell", "Cinder", "Drogath", "Eirlys", "Faelan", "Gilda", "Hadrian", "Isolde", "Jorund" }
local RAID_ROLE = { [1] = "TANK", [6] = "TANK", [3] = "HEALER", [8] = "HEALER", [12] = "HEALER", [18] = "HEALER",
    [26] = "HEALER", [34] = "HEALER" }
local RAID_CASE = {
    [1] = { hp = 0.58, heal = 0.16, shield = 0.16, debuff = "Ability_Warrior_Sunder" },
    [3] = { hp = 0.55, low = true, heal = 0.2 }, [4] = { hp = 0.4, threat = true, debuff = "Spell_Shadow_CurseOfSargeras" },
    [9] = { hp = 0.8, dead = DEAD or "Dead" }, [11] = { hp = 0.62, debuff = "Spell_Fire_Immolation" },
    [13] = { hp = 0.71, heal = 0.18 }, [15] = { hp = 0.97, range = true }, [17] = { hp = 0.8, dead = PLAYER_OFFLINE or "Offline" },
    [19] = { hp = 0.9, shield = 0.2 }, [20] = { hp = 0.96, range = true },
}
local ARENA = {
    { name = "Nerissa", class = "MAGE", hp = 0.62, pw = 0.8, spec = "Spell_Frost_FrostBolt02", shield = 0.12,
      dr = { { "Spell_Nature_Polymorph" }, { "Spell_Frost_FrostNova" } }, cast = { "Polymorph", "Spell_Nature_Polymorph", 1.7 } },
    { name = "Ragnor", class = "ROGUE", power = "ENERGY", hp = 0.88, pw = 0.45, spec = "Ability_Rogue_Deadliness", cd = 84,
      dr = { { "Ability_Rogue_KidneyShot", true } } },
    { name = "Sylvara", class = "PRIEST", hp = 0.97, pw = 0.7, spec = "Spell_Holy_PowerWordShield", range = true },
}
local GOOD = { "Spell_Holy_WordFortitude", "Spell_Nature_Regeneration", "Spell_Holy_MagicalSentry",
    "Ability_Warrior_BattleShout", "Spell_Holy_PowerWordShield", "Spell_Nature_Rejuvenation" }
local BAD = { "Spell_Shadow_ShadowWordPain", "Ability_Gouge", "Spell_Fire_Immolation",
    "Spell_Shadow_CurseOfTounges", "Spell_Nature_CorrosiveBreath", "Ability_Warrior_Sunder" }
local TIMES = { "28s", "4m", "9s", "12m", "14s", "42m" }

local function UF() return ns:GetModule("UnitFrames", true) end
local function Layer(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f:SetFrameLevel(parent:GetFrameLevel())
    f.canvasX, f.canvasY = parent.canvasX or 0, parent.canvasY or 0
    f:Hide()
    return f
end

local function Plain(parent, box)
    local b = CreateFrame("Button", nil, parent)
    C.Place(b, nil, parent, box)
    b:EnableMouse(false)
    return b
end

local function SetPct(u, v)
    u.health.bar:SetMinMaxValues(0, 1)
    u.health.bar:SetValue(v)
    local x, d, on = u.health.bar.extra, u.data or {}, M.opt.shields
    if x then ns.API.FakeShield(x, v, on and d.heal or 0, on and d.shield or 0) end
    if u.pct then u.pct:SetFormattedText("%.0f%%", v * 100) end
end

local function BuildParty(self, uf)
    if self.party then return end
    local real = uf.party and uf.party[1]
    if not real then return end
    local holder = real.button:GetParent()
    local f = Layer(holder:GetParent())
    self.party = { frame = f }
    for i, d in ipairs(PARTY) do
        local pre = "party-" .. i
        if C.Get(pre .. "-health") then
            local u = { button = Plain(f, uf.Box({ pre .. "-health" })), data = d }
            uf.PartyPieces(u, pre)
            u.name:SetText(d.name)
            uf.SetSeal(u.role, uf.ROLE_SEAL[d.role])
            uf.SetSeal(u.leader, d.leader and "icon/role_leader" or nil)
            local ga = ns:GetModule("GroupAlerts", true)
            if ga and ga:IsEnabled() then ga.Sample(u, i) end
            if u.power then
                local c = uf.POWER_COLOR[d.power or ""] or uf.partyMana
                C.SetFillColor(u.power, c[1], c[2], c[3])
                u.power:SetValue(d.pw)
            end
            self.party[#self.party + 1] = u
        end
    end
end

local function BuildBosses(self, uf)
    if self.bosses then return end
    local real = uf.bosses and uf.bosses[uf.FirstBoss()]
    if not real then return end
    local f = Layer(real.button:GetParent():GetParent())
    self.bosses = { frame = f }
    for i, d in ipairs(BOSSES) do
        local pre = "boss-" .. i
        if i >= uf.FirstBoss() and C.Get(pre .. "-health") then
            f.canvasY = uf.BossTight(i)
            local u = { index = i, button = Plain(f, uf.Box({ pre .. "-health" })), data = d }
            uf.BossPieces(u, pre)
            u.name:SetText(d.name)
            C.SetFillColor(u.health.bar, u.hostile[1], u.hostile[2], u.hostile[3])
            self.bosses[#self.bosses + 1] = u
        end
    end
end

local function RaidDebuff(u, au, name)
    local e = C.Get("raid-aura-1")
    if not (au and e) then return end
    local b = CreateFrame("Frame", nil, u.button)
    b:SetFrameLevel(u.button:GetFrameLevel() + 10)
    local icon
    b.SetIcon = function(_, t) icon = t end
    au.StyleButton(b, { w = e.w, h = e.h }, true, {})
    icon:SetTexture(ICON .. name)
    b:SetPoint("TOPLEFT", u.button, "TOPLEFT", e.x, -e.y)
    return b
end

local function BuildRaid(self, uf, au)
    if self.raid or uf.db.profile.raid == false or not uf.RaidLayers() then return end
    local f = Layer(uf.RaidGroup("TestRaidGroup"))
    self.raid = { frame = f, groups = {} }
    local e = C.Get("raid-health")
    for i, name in ipairs(NAMES) do
        local g = math.ceil(i / 5)
        local box = self.raid.groups[g]
        if not box then
            box = CreateFrame("Frame", nil, f)
            box:SetSize(e.w, e.h)
            box.canvasX, box.canvasY = 0, 0
            uf.RaidLabel(box, g)
            self.raid.groups[g] = box
        end
        local d = { name = name, class = CLASSES[(i * 5 + math.floor(i / 13)) % #CLASSES + 1], role = RAID_ROLE[i] or "DAMAGER",
            hp = 0.72 + (i * 7 % 10) * 0.028 }
        for k, v in pairs(RAID_CASE[i] or {}) do d[k] = v end
        local u = { button = Plain(box, { x = 0, y = (i - 1) % 5 * uf.RAID_STEP, w = e.w, h = e.h }), data = d }
        u.button.canvasX, u.button.canvasY = 0, 0
        uf.RaidPieces(u)
        u.name:SetText(name)
        uf.SetSeal(u.role, uf.RAID_SEAL[d.role])
        if u.SetMana then
            u.SetMana(d.role == "HEALER")
            C.SetFillColor(u.power, u.mana[1], u.mana[2], u.mana[3])
            u.power:SetValue(0.35 + (i * 3 % 7) * 0.1)
        end
        if d.debuff then u.debuff = RaidDebuff(u, au, d.debuff) end
        self.raid[i] = u
    end
end

local function PlaceRaid(self, uf, n)
    for g, box in ipairs(self.raid.groups) do
        box:SetShown(g <= n)
        local x, y, s = uf.RaidSpot(g, n)
        box:SetScale(s)
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", self.raid.frame, "TOPLEFT", x / s, -y / s)
    end
end

local function BuildArena(self, uf)
    if self.arena or uf.db.profile.arena == false or not uf.ArenaLayers() then return end
    local f = Layer(uf.ArenaGroup("TestArenaGroup"))
    uf.ArenaTitle(f)
    self.arena = { frame = f }
    for i, d in ipairs(ARENA) do
        local u = uf.ArenaPieces({ data = d }, f, i)
        u.name:SetText(d.name)
        u.spec.icon:SetTexture(ICON .. d.spec)
        u.trinket.icon:SetTexture(ICON .. "INV_Jewelry_TrinketPVP_01")
        u.spec:Show(); u.trinket:Show(); u.button:Show()
        local c = uf.POWER_COLOR[d.power or ""] or u.mana
        C.SetFillColor(u.power, c[1], c[2], c[3])
        u.power:SetValue(d.pw)
        u.dr = {}
        for n, r in ipairs(d.dr or {}) do
            local ok, t = pcall(CreateFrame, "Frame", nil, u.button, "SpellDiminishStatusTrayItemTemplate")
            if not (ok and t and t.Icon) then break end
            t:SetPoint("RIGHT", u.spec, "LEFT", -6 - (n - 1) * 28, 0)
            t.Icon:SetTexture(ICON .. r[1])
            if t.ImmunityIndicator then t.ImmunityIndicator:SetShown(r[2] or false) end
            u.dr[n] = t
        end
        self.arena[i] = u
    end
end

local function StartArena(self)
    local now = GetTime()
    for _, u in ipairs(self.arena or {}) do
        if u.data.cd then u.trinket.cd:SetCooldown(now - (120 - u.data.cd), 120) end
        for n, t in ipairs(u.dr) do
            if t.Cooldown then t.Cooldown:SetCooldown(now - 2 * n, 18) end
        end
    end
end

local function BuildTarget(self, uf)
    if self.target then return end
    local real = uf.target
    if not real then return end
    local f = Layer(real.button:GetParent())
    local t = { frame = f, hostile = C.Tint("target-health-fill") or { 0.53, 0.13, 0.1 } }
    self.target = t
    local function Side(side)
        local names = { "player-name-" .. side, "player-health-" .. side, "player-power-" .. side }
        if t.portrait then names[4] = "player-portrait" end
        local b = Plain(f, uf.Box(names))
        local set = { button = b, name = C.Text(b, names[1]) }
        set.health, set.power = C.Bar(b, names[2]), C.Bar(b, names[3])
        if real.plates then uf.KeepText(set, uf.PLATE_K) elseif C.Like() then uf.KeepText(set, C.SiteScale("target")) end
        uf.CenterName(b, set.name, names[2] .. "-text", names[1], side == "right" and "RIGHT" or real.plates and "LEFT" or nil)
        local c = uf.partyMana or { 0.12, 0.2, 0.59 }
        if set.power then
            C.SetFillColor(set.power.bar, c[1], c[2], c[3])
            set.power.bar:SetValue(0.66)
            if set.power.text then set.power.text:SetText("66%") end
        end
        t.normal = set
        return b
    end
    if uf.bossBar then
        local g = uf.bossBar.frame:GetParent()
        local bf = CreateFrame("Frame", nil, g)
        C.Place(bf, nil, g, uf.Box({ "target-boss-name", "target-boss-health" }))
        bf:Hide()
        t.big = uf.BossBarPieces(bf)
        C.SetFillColor(t.big.health.bar, t.hostile[1], t.hostile[2], t.hostile[3])
    end
    if real.split then
        f:SetFrameLevel(uf.player.button:GetFrameLevel())
        Side("right")
    elseif real.corner then
        t.portrait = true
        local b = Side("left")
        local p = {}
        uf.BuildPortrait(b, p)
        if p.model then p.model:Hide() end
        if real.plates then
            t.badge = p.faction
        elseif p.faction then
            C.Emblem(p.faction, "alliance", C.BadgeBox(C.Get("player-faction")))
            C.IconShadow(p.faction:GetParent(), p.faction)
            if p.faction.shadow then p.faction.shadow:Hide() end
            t.faction = p.faction
        end
        if p.portrait2D then
            p.portrait2D:SetTexture(ICON .. "INV_Misc_Head_Dragon_01")
            p.portrait2D:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            p.portrait2D:Show()
        end
    else
        local b = Plain(f, uf.Box({ "target-name", "target-health", "target-boss-name", "target-boss-health" }))
        t.normal = { health = C.Bar(b, "target-health"), name = C.Text(b, "target-name") }
        if C.Get("target-boss-health") then
            t.boss = { health = C.Bar(b, "target-boss-health"), name = C.Text(b, "target-boss-name") }
        end
        t.class = uf.ClassLayer(b)
    end
end

local function FakeAura(parent, au, row, harmful, i, clock)
    local b = CreateFrame("Frame", nil, parent)
    local icon
    b.SetIcon = function(_, t) icon = t end
    b.SetApplicationCount = function(_, fs) if i == 2 then fs:SetText("3") end end
    local time = TIMES[(i - 1) % #TIMES + 1]
    if clock then
        time = time:gsub("s$", "")
        b.SetDurationCooldown = function(_, cd) cd:SetCooldown(GetTime() - i * 800, 3600) end
    end
    b.SetDurationText = function(_, fs) fs:SetText(time) end
    au.StyleButton(b, row, harmful, { clock = clock })
    local list = harmful and BAD or GOOD
    icon:SetTexture(ICON .. list[(i - 1) % #list + 1])
    return b
end

local function BuildAuras(self, au)
    if self.auras or not (au and au.spots) then return end
    self.auras = {}
    for _, s in ipairs(au.spots) do
        local group = s.group:GetName() or ""
        local kind = group:match("PartyAuras") and "party" or group:match("TargetAuras") and "target"
            or group:match("PlayerAuras") and "player"
        if kind then
            local row = s.row
            local f = Layer(s.group)
            f:SetFrameLevel(s.group:GetFrameLevel() + 20)
            local n = math.max(2, row.n - 1)
            local step = row.w + row.spacing
            for i = 1, n do
                local bad = s.harmful
                if bad == nil then bad = s.container.harmful end
                if s.harmful == nil and s.container.mixed then bad = i <= math.ceil(n / 2) end
                local b = FakeAura(f, au, row, bad, i, kind == "party")
                local x
                if s.centered then x = (row.left + row.right) / 2 - (n * step - row.spacing) / 2 + (i - 1) * step
                elseif s.fromRight or s.container.anchor == "TOPRIGHT" then x = row.right - row.w - (i - 1) * step
                else x = row.left + (i - 1) * step end
                b:SetPoint("TOPLEFT", s.group, "TOPLEFT", x, -row.top)
            end
            local who
            for m = 1, kind == "party" and 4 or 0 do
                local e = C.Get("party-" .. m .. "-health")
                if e and row.top >= e.y - 12 then who = m end
            end
            self.auras[#self.auras + 1] = { frame = f, kind = kind, who = who, real = s.container:GetParent() }
        end
    end
end

local function Veil(self, frame)
    if not frame or self.veiled[frame] then return end
    self.veiled[frame] = frame:GetAlpha()
    frame:SetAlpha(0)
end

local function Unveil(self)
    for frame, a in pairs(self.veiled or {}) do frame:SetAlpha(a) end
    self.veiled = {}
end

local function ShowTarget(uf, t, d)
    local set = d.boss and t.boss or t.normal
    for _, s in ipairs({ t.normal, t.boss or nil }) do
        s.health:SetShown(s == set)
        if s.name then s.name:SetShown(s == set) end
    end
    t.health, t.name, t.data = set.health, set.name, d
    if set.name then
        set.name:SetFormattedText(t.class and "%s  %s  » |cff9fd88a%s|r" or "%s  %s", d.level, d.name, d.tot)
        uf.NameTag(t, set.name, not (t.badge or set == t.boss) and (d.boss and "worldboss" or "elite") or nil)
    end
    C.SetFillColor(set.health.bar, t.hostile[1], t.hostile[2], t.hostile[3])
    if t.class then uf.PaintClass(t, "worldboss", set == t.boss) end
    if t.badge then
        C.ClassEmblem(t.badge, d.boss and "worldboss" or "elite", C.BadgeBox(C.Get("player-faction")))
        if t.badge.shadow then t.badge.shadow:Hide() end
    end
    if t.big then
        t.big.frame:SetShown(d.boss or false)
        t.big.name:SetText(d.name)
        if t.big.select then t.big.select:SetShown(d.boss or false) end
    end
    t.frame:Show()
end

local function Drift(base, i, now)
    return math.max(0.02, math.min(1, base + 0.05 * math.sin(now * 0.8 + i * 1.7)))
end

local function Tick(self)
    local now, o = GetTime(), self.opt
    local function Move(list)
        for i, u in ipairs(list or {}) do
            local d = u.data
            if not (o.dead and d.dead) then SetPct(u, (o.low and d.low) and 0.14 or Drift(d.hp, i, now)) end
        end
    end
    local crowd = self.scene == "raid" or self.scene == "all"
    if crowd then Move(self.raid) else Move(self.party) end
    if self.scene == "arena" then
        Move(self.arena)
        local cb = ns:GetModule("CastBar", true)
        for _, u in ipairs(self.arena or {}) do
            local c = u.data.cast
            if c and o.casts and u.cast and not u.cast.casting then cb.FakeCast(u.cast, c[1], ICON .. c[2], c[3]) end
        end
    end
    if crowd or self.scene == "boss" then
        for i, u in ipairs(self.bosses or {}) do SetPct(u, Drift(u.data.hp, i, now)) end
    end
    local t = self.target
    if t and t.data then
        local v = Drift(t.data.hp, 1, now)
        t.health.bar:SetMinMaxValues(0, 1)
        t.health.bar:SetValue(v)
        if t.health.text then t.health.text:SetFormattedText("%.0f%% | 1.2M", v * 100) end
        if t.big then
            t.big.health.bar:SetMinMaxValues(0, 1)
            t.big.health.bar:SetValue(v)
            if t.big.health.text then t.big.health.text:SetFormattedText("%.0f%% | 1.2M", v * 100) end
        end
    end
    local cb = self.cb
    if cb and o.casts then
        if cb.player and not cb.player.casting then cb.FakeCast(cb.player, "Mortal Strike", ICON .. "Ability_Warrior_SavageBlow", 3) end
        if cb.target and not cb.target.casting then
            cb.FakeCast(cb.target, "Shadow Bolt", ICON .. "Spell_Shadow_ShadowBolt", 4, o.locked)
        end
    end
end

local function StopCasts(self)
    for _, u in ipairs(self.arena or {}) do
        if u.cast and u.cast.casting then u.cast.Stop() end
    end
    local cb = self.cb
    if not cb then return end
    for _, c in ipairs({ cb.player or false, cb.target or false }) do
        if c and c.casting then cb.StopCast(c) end
    end
end

M.Update = function(self)
    if not self.scene then return end
    local uf, o, scene = UF(), self.opt, self.scene
    local crowd = scene == "raid" or scene == "all"
    local inParty, foes = not crowd, crowd or scene == "boss"
    local function Person(u)
        local d = u.data
        local state = o.dead and d.dead or nil
        SetPct(u, state and 0 or d.hp)
        if u.threat then u.threat(o.threat and d.threat and not state) end
        uf.PaintPartyState(u, state, C.ClassFillOf(d.class))
        u.button:SetAlpha((o.range and d.range) and uf.OUT_OF_RANGE or 1)
    end
    if self.party then
        self.party.frame:SetShown(inParty)
        for i, u in ipairs(self.party) do
            Person(u)
            u.button:SetShown(scene ~= "arena" or i <= 2)
            if u.select then u.select:SetShown(i == 2 and scene == "party") end
        end
    end
    if self.raid then
        self.raid.frame:SetShown(crowd)
        PlaceRaid(self, uf, o.big and 8 or 4)
        for _, u in ipairs(self.raid) do
            Person(u)
            if u.debuff then u.debuff:SetShown(o.auras and true or false) end
        end
    end
    if self.arena then
        self.arena.frame:SetShown(scene == "arena")
        for i, u in ipairs(self.arena) do
            Person(u)
            if u.select then u.select:SetShown(i == 2) end
        end
        if scene == "arena" then StartArena(self) end
    end
    if self.bosses then
        self.bosses.frame:SetShown(foes)
        for _, u in ipairs(self.bosses) do
            u.button:SetShown(u.index <= (scene == "boss" and 3 or 5))
            if u.select then u.select:SetShown(u.index == 1) end
        end
    end
    if self.target then ShowTarget(uf, self.target, TARGET[scene]) end
    for _, a in ipairs(self.auras or {}) do
        local there = a.kind ~= "party" or (inParty and (scene ~= "arena" or (a.who or 1) <= 2))
        a.frame:SetShown((o.auras and there) and true or false)
    end
    if uf.player then
        uf.testHealth, uf.testCombo = o.low and 0.18 or o.shields and 0.8 or nil, o.combo and 5 or nil
        uf.testShield = o.shields
        uf.UpdatePlayerHealth(uf.player)
        uf.UpdateCombo(uf.player)
    end
    local line = ns:GetModule("BossTimeline", true)
    if line and line:IsEnabled() then line:Demo(foes) end
    local meter = ns:GetModule("DamageMeter", true)
    if meter and meter:IsEnabled() then meter:Demo(true) end
    StopCasts(self)
    Tick(self)
end

local function Badge(self)
    if self.badge then return self.badge end
    local b = CreateFrame("Button", nil, C.Root())
    b:SetSize(420, 24)
    b:SetPoint("CENTER", C.Root(), "CENTER", 0, 120)
    b:SetFrameStrata("HIGH")
    local fs = b:CreateFontString(nil, "OVERLAY")
    C.StyleText(fs, C.TEXT.head)
    C.Paint(fs, "title")
    fs:SetPoint("CENTER")
    b.text = fs
    b:SetScript("OnClick", function() self:SetScene("off") end)
    self.badge = b
    return b
end

M.Stop = function(self)
    if not self.scene then return end
    self.scene = nil
    self.ticker:Hide()
    self.badge:Hide()
    for _, p in ipairs({ self.party or false, self.bosses or false, self.target or false, self.raid or false, self.arena or false }) do
        if p then p.frame:Hide() end
    end
    if self.target and self.target.big then self.target.big.frame:Hide() end
    for _, a in ipairs(self.auras or {}) do a.frame:Hide() end
    Unveil(self)
    local line = ns:GetModule("BossTimeline", true)
    if line and line:IsEnabled() then line:Demo(false) end
    local meter = ns:GetModule("DamageMeter", true)
    if meter and meter:IsEnabled() then meter:Demo(false) end
    StopCasts(self)
    local uf, au, fd = UF(), ns:GetModule("Auras", true), ns:GetModule("Fader", true)
    if self.cb then self.cb.testTarget = nil; self.cb:Refresh() end
    if au then au.testing = nil end
    if fd then fd.forced = self.prevForced end
    if uf then
        uf.testHealth, uf.testCombo, uf.testShield = nil, nil, nil
        uf:Refresh()
    end
end

M.SetScene = function(self, scene)
    if scene == "off" then return self:Stop() end
    if not self.SCENE_NAMES[scene] then ns:Print("/gui test party | boss | raid | arena | all | loot | dialogue | off") return end
    if InCombatLockdown() then ns:Print("Test mode is not available in combat.") return end
    local uf = UF()
    if not (self:IsEnabled() and uf and uf:IsEnabled() and uf.player) then
        ns:Print("Test mode needs the Unit frames module.")
        return
    end
    local au, cb, fd = ns:GetModule("Auras", true), ns:GetModule("CastBar", true), ns:GetModule("Fader", true)
    BuildParty(self, uf)
    BuildBosses(self, uf)
    BuildTarget(self, uf)
    BuildAuras(self, au)
    if scene == "raid" or scene == "all" then BuildRaid(self, uf, au) end
    if scene == "arena" then BuildArena(self, uf) end
    if not self.scene then
        self.veiled = {}
        if fd then self.prevForced = fd.forced; fd.forced = true end
        if au then au.testing = true end
        self.cb = cb and cb:IsEnabled() and cb or nil
        if self.cb then self.cb.testTarget = self.target end
        if uf.party and uf.party[1] then Veil(self, uf.party[1].button:GetParent()) end
        local rb = uf.bosses and uf.bosses[uf.FirstBoss()]
        if rb then Veil(self, rb.button:GetParent()) end
        if uf.bossBar then Veil(self, uf.bossBar.frame) end
        Veil(self, uf.raidHolder)
        Veil(self, uf.arenaGroup)
        local t = uf.target
        if t and t.split then
            for _, r in ipairs({ t.health, t.power, t.name }) do Veil(self, r) end
        elseif t then
            Veil(self, t.button)
            Veil(self, t.model)
        end
        for _, a in ipairs(self.auras or {}) do Veil(self, a.real) end
        if t and t.corner and au then
            for _, s in ipairs(au.spots or {}) do
                if s.group:GetName() == "GonkastUIAurasGroup" then Veil(self, s.container:GetParent()) end
            end
        end
    end
    self.scene = scene
    local ph = ns:GetModule("PlateHUD", true)
    if ph then ph:Check() end
    self:Update()
    local b = Badge(self)
    b.text:SetText("TEST MODE: " .. self.SCENE_NAMES[scene] .. "  (click to end)")
    b:Show()
    self.ticker:Show()
end

M.OnEnable = function(self)
    local f = CreateFrame("Frame")
    f:Hide()
    local acc = 0
    f:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc < 0.1 then return end
        acc = 0
        Tick(self)
    end)
    self.ticker = f
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:SetScript("OnEvent", function()
        if self.scene then
            self:Stop()
            ns:Print("Combat started: test mode is off.")
        end
    end)
end
