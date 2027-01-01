local _, ns = ...

local M = ns:NewModule("Skycoat")
M.label = "Skycoat weather"
M.defaults = { profile = {} }

local C, API = ns.Canvas, ns.API
local MEDIA = "Interface\\AddOns\\Skycoat_Palettes\\Media\\"
local LAYOUT = "GonkastUI"
local UNSEEN, EVERY, RECHECK = 0.004, 0.03, 1

local ART = {
    snow = { class = "snow", file = "Tracker\\RailS02", thaw = "Tracker\\RailR05", stages = 9, w = 512, h = 32, box = { 1, 7, 511, 29 } },
    fringe = { class = "icefringe", file = "Tracker\\RailI03", stages = 7, w = 512, h = 32, box = { 1, 1, 510, 29 } },
    icicles = { class = "icefringe", file = "PlayerFrame\\Winter\\I03", stages = 7, w = 512, h = 64, box = { 5, 4, 495, 54 } },
    cap = { class = "snow", file = "Minimap\\StandardRing\\S02", thaw = "Minimap\\StandardRing\\R05", stages = 9, w = 240, h = 120, box = { 0, 0, 240, 120 } },
    pile = { class = "snow", file = "Minimap\\Controls\\TrackingS02", stages = 4, w = 27, h = 42, box = { 0, 0, 27, 42 } },
    dust = { class = "snow", file = "Minimap\\Controls\\AddonsS02", stages = 4, w = 27, h = 42, box = { 0, 0, 27, 42 } },
}

local RING = { size = 1.18, art = 253, x = 6.5, w = 240, h = 120 }
local EDGE = { top = 0.08, health = 0.85, power = 0.955 }
local BAR = { join = 7, tip = 18, rise = 7.4, sink = 1 }
local ICE = { start = 1.5, short = 12, long = 13, near = 4, far = 9, tip = 32 }
local TILE = { art = 23, x = 2, y = 8, w = 27, h = 42 }
local MEDAL = { x = 0.235, y = 0.115 }
local LINE = { rise = 5.5, sink = 1 }
local LONG = { ["target-health"] = { tip = 0.1, foot = 0.27 }, ["target-boss-health"] = { tip = 0.06, foot = 0.1 } }

local function Layer(name, x, y, w, h)
    local art = ART[name]
    local box = art.box
    local kx, ky = w / (box[3] - box[1]), h / (box[4] - box[2])
    local layer = { class = art.class, point = "TOPLEFT", relativePoint = "TOPLEFT", phases = {}, thaw = {},
        x = x - box[1] * kx, y = box[2] * ky - y, width = art.w * kx, height = art.h * ky }
    for i = 1, art.stages - 1 do
        layer.phases[i] = MEDIA .. art.file .. "Grow" .. i .. ".tga"
        layer.thaw[i] = MEDIA .. (art.thaw or art.file) .. "Thaw" .. i .. ".tga"
    end
    layer.phases[art.stages] = MEDIA .. art.file .. "Full.tga"
    layer.thaw[art.stages] = layer.phases[art.stages]
    return layer
end

local function Wanted(switch)
    local set = _G.SkycoatDB
    return not (switch and type(set) == "table" and set[switch] == false)
end

local function Sky()
    local sky = _G.SkycoatWeatherProfiles
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Skycoat_Palettes")
    return loaded and type(sky) == "table" and sky.RegisterTarget and sky.RegisterProfile and sky.Invalidate and sky or nil
end

local function Dress(self, key, owner, parent, level, layers, switch, seen)
    local w, h = owner:GetWidth(), owner:GetHeight()
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(owner)
    f:SetFrameStrata(owner:GetFrameStrata())
    f:SetFrameLevel(level)
    f:SetIgnoreParentAlpha(true)
    f:SetAlpha(UNSEEN)
    f.owner, f.key, f.switch, f.shade = seen or owner, key, switch, UNSEEN
    f:SetScript("OnShow", function() pcall(self.sky.Invalidate, key) end)
    local function Where()
        if not Wanted(switch) then return end
        return LAYOUT, f, f, w, h
    end
    if pcall(self.sky.RegisterProfile, key, LAYOUT, { width = w, height = h, layers = layers })
        and pcall(self.sky.RegisterTarget, key, Where) then
        self.coats[#self.coats + 1] = f
    end
    return f
end

local function Lift(text, owner, level)
    if not text then return end
    local top = CreateFrame("Frame", nil, owner)
    top:SetAllPoints(owner)
    top:SetFrameLevel(level)
    text:SetParent(top)
end

local function DressUnit(self, key, u, sides, host, seen)
    local b, ring, rim = u.button, C.Get("player-portrait-frame"), host.ring
    if not (ring and rim) then return end
    local _, _, _, _, _, tex = C.Texture(ring.tex)
    local hole = tex and tex.hole or { cx = 0.5, cy = 0.545 }
    local cx, cy, r = ring.x + hole.cx * ring.w, ring.y + hole.cy * ring.h, ring.w * 0.485
    local level, layers = rim:GetParent():GetFrameLevel() + 1, {}
    for _, side in ipairs(sides) do
        local left = side == "left"
        local hp, mp = C.Get("player-health-" .. side .. "-frame"), C.Get("player-power-" .. side .. "-frame")
        local function Add(name, x0, x1, y, h)
            if left then x0, x1 = 2 * cx - x1, 2 * cx - x0 end
            layers[#layers + 1] = Layer(name, x0 - b.canvasX, y - b.canvasY, x1 - x0, h)
        end
        local function Far(e) return left and 2 * cx - e.x or e.x + e.w end
        if hp and mp then
            local join, healthEnd, powerEnd = cx + r - BAR.join, Far(hp), Far(mp)
            Add("fringe", join + ICE.near, powerEnd - ICE.far, mp.y + mp.h * EDGE.power - ICE.start, ICE.short)
            Add("icicles", powerEnd + 1, healthEnd - ICE.tip, hp.y + hp.h * EDGE.health - ICE.start, ICE.long)
            Add("snow", join, healthEnd - BAR.tip, hp.y + hp.h * EDGE.top - BAR.rise, BAR.rise + BAR.sink)
        end
        Lift(u[left and "nameL" or "nameR"] or u.name, b, level + 2)
    end
    if host == u then
        local q = 2 * r * RING.size / RING.art
        local x, y = cx - RING.art * q / 2 + RING.x * q, cy - RING.art * q / 2
        layers[#layers + 1] = Layer("cap", x - b.canvasX, y - b.canvasY, RING.w * q, RING.h * q)
    end
    Dress(self, key, b, b:GetParent(), level, layers, nil, seen)
end

local function DressBar(self, key, b, set, name, switch)
    local e, long = C.Get(name .. "-frame"), LONG[name]
    if not (e and set and set.health) then return end
    local x, y, level = e.x - b.canvasX, e.y - b.canvasY, set.health:GetFrameLevel() + 8
    Dress(self, key, b, b:GetParent(), level, {
        Layer("icicles", x + e.w * long.foot, y + e.h * EDGE.health - ICE.start, e.w * (1 - 2 * long.foot), ICE.long),
        Layer("snow", x + e.w * long.tip, y + e.h * EDGE.top - BAR.rise, e.w * (1 - 2 * long.tip), BAR.rise + BAR.sink),
    }, switch, set.health)
    Lift(set.name, b, level + 2)
end

local function DressTarget(self, uf)
    local t = uf.target
    if t.split then return DressUnit(self, "target", t, { "right" }, uf.player, t.health) end
    if t.corner then return DressUnit(self, "target", t, { "left" }, t) end
    DressBar(self, "target", t.button, t.normal, "target-health")
    DressBar(self, "GonkastUITargetBoss", t.button, t.boss, "target-boss-health", "target")
end

local function DressButton(self, key, i, btn, edge, group, medal)
    local w, level = edge:GetWidth(), edge:GetFrameLevel() + 1
    local x, y = medal and w * MEDAL.x or 0, medal and w * MEDAL.y or 0
    local q = (w - 2 * x) / TILE.art
    Dress(self, key, edge, group, level, { Layer(i % 4 == 2 and "dust" or "pile", x - TILE.x * q, y - TILE.y * q, TILE.w * q, TILE.h * q) }, "actionbar")
    Lift(btn.keyText, edge, level + 2)
end

local function DressRow(self, name, buttons)
    local n = 0
    for _, btn in ipairs(buttons) do
        if btn.gkEdge and not (btn.below or btn.side) then
            n = n + 1
            DressButton(self, "GonkastUI" .. name .. n, n, btn, btn.gkEdge, btn:GetParent():GetParent())
        end
    end
end

local function Look(self)
    local done = self.done
    local uf, bars, quests = ns:GetModule("UnitFrames", true), ns:GetModule("ActionBars", true), ns:GetModule("Tracker", true)
    if not done.player and uf and uf.player then
        done.player = true
        local p = uf.player
        DressUnit(self, "player", p, p.corner and { "right" } or p.split and { "left" } or { "left", "right" }, p, p.corner and p.healthR or p.healthL)
    end
    if not done.target and uf and uf.target then
        done.target = true
        DressTarget(self, uf)
    end
    local square = not (ns.ActionBarKit and ns.ActionBarKit.comb)
    if not done.bar and square and bars and bars.bar and bars.buttons then
        done.bar = true
        DressRow(self, "Button", bars.buttons)
        if bars.dismount then DressButton(self, "GonkastUIDismount", 0, bars.dismount, bars.dismount, bars.dismount:GetParent(), true) end
    end
    if not done.pad and square and bars and bars.padBar then
        done.pad = true
        DressRow(self, "Pad", bars.padBar.buttons)
    end
    local track = quests and quests.header and quests.header.track
    if not done.quests and track then
        done.quests = true
        Dress(self, "tracker", track, quests.group, track:GetFrameLevel() + 1,
            { Layer("snow", 0, -LINE.rise, track:GetWidth(), LINE.rise + LINE.sink) })
    end
    for _, f in ipairs(self.coats) do
        local on = Wanted(f.switch)
        if f.on == nil then f.on = on end
        if on ~= f.on then
            f.on = on
            pcall(self.sky.Invalidate, f.key)
        end
    end
end

local function Shade(self)
    for _, f in ipairs(self.coats) do
        local a = f.owner:IsVisible() and f.owner:GetEffectiveAlpha() or 0
        a = API.IsSafeNumber(a) and math.max(UNSEEN, a) or 1
        if a ~= f.shade then
            f.shade = a
            f:SetAlpha(a)
        end
    end
end

M.OnEnable = function(self)
    if self.sky then return end
    self.sky = Sky()
    if not self.sky then return end
    self.coats, self.done = {}, {}
    local shade, look = 0, 0
    Look(self)
    Shade(self)
    CreateFrame("Frame", nil, UIParent):SetScript("OnUpdate", function(_, el)
        shade, look = shade + el, look + el
        if shade < EVERY then return end
        shade = 0
        if look >= RECHECK then
            look = 0
            Look(self)
        end
        Shade(self)
    end)
end
