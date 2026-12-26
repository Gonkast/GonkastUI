local _, ns = ...

local M = ns:GetModule("Options")
local C, Kit = ns.Canvas, M.Kit
local Text, SkinPiece, SkinHole, WorldArt = Kit.Text, Kit.SkinPiece, Kit.SkinHole, Kit.WorldArt
local GLOW = Kit.GLOW
local PX = Kit.MAP_W / Kit.SCREEN

local ROW_W, ROW_H = 339, 132
local HUD_X, HUD_K, HUD_LOW = 22, 0.47, 10
local RING_W, RING_EDGE = 100, 18
local CARD_W, STEP = 226, 240
local MAP_H = 122
local GREEN = { 0.66, 0.83, 0.58 }

local function SkinHud(area, skin)
    local el = (ns.GetConfig("Canvas", skin) or {}).el or {}
    local orb = el["player-portrait-frame"]
    if not orb then return end
    local top = ROW_H - HUD_LOW - orb.h * HUD_K
    local function At(e) return HUD_X + (e.x - orb.x) * HUD_K, top + (e.y - orb.y) * HUD_K, e.w * HUD_K, e.h * HUD_K end
    local _, class = UnitClass("player")
    local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    for _, bar in ipairs({ { "player-health-right", 0.8, cc and { cc.r, cc.g, cc.b } }, { "player-power-right", 0.6 } }) do
        local f, r = el[bar[1] .. "-frame"], el[bar[1] .. "-fill"]
        if f and r and r.track then
            local x, y, w, h = At(f)
            SkinPiece(area, skin, f.tex, x, y, w, h, -1, true)
            local tx, ty, tw, th = At(r.track)
            SkinPiece(area, skin, r.fillTex, tx, ty, tw, th, 0):SetVertexColor(0.12, 0.12, 0.13)
            local fill = SkinPiece(area, skin, r.fillTex, tx, ty, tw * bar[2], th, 1)
            local _, l, rr, t, b = C.Texture(r.fillTex, skin)
            if l then fill:SetTexCoord(l, l + (rr - l) * bar[2], t, b) end
            local c = bar[3] or r.color
            fill:SetVertexColor(c[1], c[2], c[3])
            SkinPiece(area, skin, f.tex .. "_innershadow", x, y, w, h, 2)
            SkinPiece(area, skin, f.tex .. "_over", x, y, w, h, 3)
        end
    end
    local x, y, w, h = At(orb)
    local hole, mask = SkinHole(area, skin, orb.tex, x, y, w, h)
    local face = area:CreateTexture(nil, "ARTWORK", nil, 4)
    face:SetAllPoints(hole)
    face:AddMaskTexture(mask)
    SkinPiece(area, skin, orb.tex .. "_innershadow", x, y, w, h, 5)
    local function Face() SetPortraitTexture(face, "player") end
    area:SetScript("OnShow", Face)
    Face()
    SkinPiece(area, skin, orb.tex, x, y, w, h, 6, true)
    local faction, badge = UnitFactionGroup("player"), el["player-faction"]
    if badge and (faction == "Alliance" or faction == "Horde") then
        local bx, by, bw, bh = At(C.BadgeBox(badge))
        SkinPiece(area, skin, "icon/" .. faction:lower(), bx, by, bw, bh, 7)
    end
end

local function SkinMap(area, skin, cw)
    local key = "skin/11_minimap_ring"
    local _, _, _, _, _, info = C.Texture(key, skin)
    if not info then return end
    local h = RING_W * info.h / info.w
    local x, y = cw - RING_EDGE - RING_W, (ROW_H - h) / 2
    WorldArt(area, SkinHole(area, skin, key, x, y, RING_W, h))
    SkinPiece(area, skin, key .. "_innershadow", x, y, RING_W, h, 5)
    SkinPiece(area, skin, key, x, y, RING_W, h, 6, true)
end

local EDGE_GLOW = { size = 512, corner = 40, straight = 60, k = 0.6 }
local ANCHOR = { { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } }
local IN, OUT = { 0, 1, -1 }, { 1, -1, 0 }
local function EdgeGlow(row)
    local f = CreateFrame("Frame", nil, row)
    f:SetFrameLevel(row:GetFrameLevel() + 2)
    local art = ns.GetConfig("OptionsArt", "walnut").skin_preview_card_frame
    local g, base, E = art.glow, art.base, EDGE_GLOW
    local S, k, c = E.size, E.k, E.corner * E.k
    f:SetPoint("TOPLEFT", row, "TOPLEFT", -(base.l - g.l) * S * k, (base.t - g.t) * S * k)
    f:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", (g.r - base.r) * S * k, -(g.b - base.b) * S * k)
    local cu, su = E.corner / S, E.straight / S
    local X = { { g.l, g.l + cu }, { g.l + cu, g.l + su }, { g.r - cu, g.r } }
    local Y = { { g.t, g.t + cu }, { g.t + cu, g.t + su }, { g.b - cu, g.b } }
    for i = 1, 3 do
        for j = 1, 3 do
            if not (i == 2 and j == 2) then
                local t = f:CreateTexture(nil, "OVERLAY")
                t:SetTexture(C.SkinFile("options\\skin_preview_card_frame_glow.tga", "walnut"))
                t:SetTexCoord(X[i][1], X[i][2], Y[j][1], Y[j][2])
                t:SetVertexColor(GLOW[1], GLOW[2], GLOW[3])
                t:SetBlendMode("ADD")
                t:SetPoint("TOPLEFT", f, ANCHOR[j == 3 and 2 or 1][i == 3 and 2 or 1], IN[i] * c, -IN[j] * c)
                t:SetPoint("BOTTOMRIGHT", f, ANCHOR[j == 1 and 1 or 2][i == 1 and 1 or 2], OUT[i] * c, -OUT[j] * c)
            end
        end
    end
    return f
end

local function SkinCard(page, skin, name, width, size)
    local row = CreateFrame("Button", nil, page, "BackdropTemplate")
    row:SetSize(ROW_W, ROW_H)
    row:SetScale((width or CARD_W) / ROW_W)
    row:SetBackdrop({
        bgFile = C.SkinFile("window_bg.tga", skin), edgeFile = C.SkinFile("window_border.tga", skin),
        tile = true, tileSize = 192, edgeSize = 22,
        insets = { left = 5, right = 5, top = 5, bottom = 5 },
    })
    local shadow = CreateFrame("Frame", nil, row, "BackdropTemplate")
    shadow:SetPoint("TOPLEFT", row, "TOPLEFT", -12, 10)
    shadow:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 12, -14)
    shadow:SetBackdrop({ edgeFile = C.WINDOW_SHADOW, edgeSize = 22 })
    shadow:SetFrameLevel(math.max(0, row:GetFrameLevel() - 1))
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -6)
    hl:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 6)
    hl:SetColorTexture(1, 0.9, 0.7, 0.08)
    local area = CreateFrame("Frame", nil, row)
    area:SetAllPoints(row)
    SkinHud(area, skin)
    SkinMap(area, skin, ROW_W)
    row.name = Text(area, size or 21)
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 20, -12)
    row.name:SetText(name)
    row.state = Text(area, 16, "title")
    row.state:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    row.halo = EdgeGlow(row)
    return row
end

M.BuildSkin = function(self, page, col)
    local p = ns.db.profile
    local rows, group = {}, CreateFrame("Frame", nil, page)
    local mark = Kit.Watch(self, group, function() return p.skin end, true)
    group.Refresh = function()
        local chosen = C.SkinName(p.skin) and p.skin or C.Skins[1][1]
        for key, row in pairs(rows) do
            local on, used = key == chosen, key == C.Skin()
            row.halo:SetShown(on)
            C.Paint(row.name, on and "title" or "text")
            row.state:SetText(on and not used and "After a reload" or "")
        end
    end
    local k = CARD_W / ROW_W
    local tall = ROW_H * k + 8
    for i, s in ipairs(C.Skins) do
        local row = SkinCard(page, s[1], s[2])
        row:SetPoint("TOPLEFT", page, "TOPLEFT", (i - 1) % 3 * STEP / k, -(col.y + math.floor((i - 1) / 3) * tall) / k)
        row:SetScript("OnClick", function()
            if p.skin == s[1] then return end
            p.skin = s[1]
            mark()
            group.Refresh()
            Kit.Click()
        end)
        rows[s[1]] = row
    end
    page.rows = rows
    col.y = col.y + math.ceil(#C.Skins / 3) * tall
    tinsert(self.controls, group)
end

local LAYOUTS = {
    { "modern", "Blizzard Modern", "Where the game puts it today", "Everything where the game puts it today, with our art." },
    { "legacy", "Blizzard Classic", "Like the old days", "Your frame and your target's at the top left, as it always was." },
    { "corners", "Corners", "You below left, target above right", "You at the bottom left, your target at the top right. The center stays clear." },
    { "classic", "Classic", "You below, your target above", "You at the bottom, your target at the top. The first GonkastUI design." },
    { "split", "Split", "Both together, below", "One frame for both: you on the left half, your target on the right." },
    { "plates", "Nameplates", "Your bar follows your character", "Your frame stays by your character, and your target's by its nameplate." },
}
local MARKS = { ["Your frame"] = "You", ["Your target"] = "Your target", ["You and your target"] = "You and your target", ["Group"] = "Your group" }

local SHORT = { ["Your target"] = "Target", ["Your group"] = "Group" }
local FOE = { 1, 0.46, 0.36 }

local function Marks(over, zones, k, size, big)
    for _, z in ipairs(zones) do
        local label = MARKS[z[3]]
        if label and (big or label ~= "Your group") then
            local w, h = over:GetWidth(), over:GetHeight()
            local x0, y0 = math.max(1, z[4] * k), math.max(1, z[5] * k)
            local x1, y1 = math.min(w - 1, (z[4] + z[6]) * k), math.min(h - 1, (z[5] + z[7]) * k)
            local f = CreateFrame("Frame", nil, over)
            f:SetPoint("TOPLEFT", over, "TOPLEFT", x0, -y0)
            f:SetSize(x1 - x0, y1 - y0)
            local c = label == "Your target" and FOE or GLOW
            for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true } }) do
                local t = f:CreateTexture(nil, "OVERLAY")
                t:SetPoint(e[1]); t:SetPoint(e[2])
                if e[3] then t:SetWidth(1) else t:SetHeight(1) end
                t:SetColorTexture(c[1], c[2], c[3], 0.95)
            end
            local tag = CreateFrame("Frame", nil, f)
            local back = tag:CreateTexture(nil, "BACKGROUND")
            back:SetAllPoints(tag)
            back:SetColorTexture(0.06, 0.04, 0.02, 0.85)
            local fs = Text(tag, size, "title")
            fs:SetPoint("CENTER")
            fs:SetText(size < 11 and SHORT[label] or label)
            fs:SetTextColor(c[1], c[2], c[3])
            if size < 11 then C.TextScale(fs, size / 11) end
            tag:SetSize(math.ceil(fs:GetStringWidth()) + 6, size + 4)
            local mid = (x0 + x1) / 2
            local half = tag:GetWidth() / 2
            local dx = math.max(half + 1, math.min(w - half - 1, mid)) - mid
            if y0 < size + 8 or label == "Your group" and y0 < h * 0.3 then tag:SetPoint("TOP", f, "BOTTOM", dx, -1) else tag:SetPoint("BOTTOM", f, "TOP", dx, 1) end
        end
    end
end

local function Scene(owner, layout, w, h, size)
    local k = w / Kit.MAP_W
    local holder = CreateFrame("Frame", nil, owner)
    holder:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, 0)
    holder:SetSize(w, h)
    local art = CreateFrame("Frame", nil, holder)
    art:SetSize(Kit.MAP_W, Kit.MAP_H)
    art:SetScale(k)
    art:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    local bg = art:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetAllPoints(art)
    bg:SetTexture(ns.API.GetMedia("FX\\options_map"))
    if size < 11 then
        local dim = art:CreateTexture(nil, "BACKGROUND", nil, -7)
        dim:SetAllPoints(art)
        dim:SetColorTexture(0.03, 0.02, 0.01, 0.28)
    end
    local zones = Kit.DrawMap(art, layout, C.BarFor(layout, (C.BarChoice(layout))))
    local over = CreateFrame("Frame", nil, holder)
    over:SetAllPoints(holder)
    over:SetFrameLevel(holder:GetFrameLevel() + 20)
    Marks(over, zones, PX * k, size, w > 300)
    return holder
end

local function Show(owner, layout, w, h, size)
    owner.scenes = owner.scenes or {}
    local id = layout .. ":" .. C.BarFor(layout, (C.BarChoice(layout)))
    if not owner.scenes[id] then owner.scenes[id] = Scene(owner, layout, w, h, size) end
    for key, s in pairs(owner.scenes) do s:SetShown(key == id) end
end

local function Rim(f, edge)
    local rim = CreateFrame("Frame", nil, f, "BackdropTemplate")
    rim:SetPoint("TOPLEFT", f, "TOPLEFT", -5, 5)
    rim:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 5, -5)
    rim:SetFrameLevel(f:GetFrameLevel() + 40)
    Kit.Carved(rim, edge)
    return rim
end

local function Arrows(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    local t = f:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints(f)
    t:SetTexture(ns.API.GetMedia("FX\\move"))
    t:SetVertexColor(GREEN[1], GREEN[2], GREEN[3])
    return f
end

M.BuildLayout = function(self, page, col)
    local cards, row = {}, CreateFrame("Frame", nil, page)
    local mark = Kit.Watch(self, row, C.Layout, true)
    self.UseLayout = function(key)
        if C.Layout() == key then return end
        C.ChooseLayout(key)
        mark()
        self:Refresh()
    end
    local legend = Text(page, 12, "muted")
    legend:SetPoint("TOPRIGHT", page, "TOPRIGHT", -56, 38)
    legend:SetText("Everything can be moved")
    Arrows(page, 15):SetPoint("RIGHT", legend, "LEFT", -6, 0)
    local tall = MAP_H + 56
    for i, it in ipairs(LAYOUTS) do
        local card = CreateFrame("Button", nil, page)
        card:SetSize(CARD_W - 10, MAP_H)
        card:SetPoint("TOPLEFT", page, "TOPLEFT", (i - 1) % 3 * STEP + 5, -(col.y + 5 + math.floor((i - 1) / 3) * tall))
        local rim = Rim(card, 20)
        local halo = CreateFrame("Frame", nil, card, "BackdropTemplate")
        halo:SetPoint("TOPLEFT", card, "TOPLEFT", -5, 5)
        halo:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 5, -5)
        halo:SetFrameLevel(card:GetFrameLevel() + 41)
        EdgeGlow(halo)
        local lit = CreateFrame("Frame", nil, rim)
        lit:SetAllPoints(card)
        local wash = lit:CreateTexture(nil, "OVERLAY")
        wash:SetAllPoints(card)
        wash:SetColorTexture(1, 0.9, 0.7, 0.08)
        lit:Hide()
        card:SetScript("OnEnter", function() lit:Show() end)
        card:SetScript("OnLeave", function() lit:Hide() end)
        card:SetScript("OnClick", function() self.UseLayout(it[1]); Kit.Click() end)
        local name = Text(page, 14)
        name:SetPoint("TOPLEFT", card, "BOTTOMLEFT", -3, -10)
        name:SetText(it[2])
        local desc = Text(page, 12, "muted")
        desc:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -5)
        desc:SetWidth(CARD_W)
        desc:SetJustifyH("LEFT")
        desc:SetWordWrap(false)
        desc:SetText(it[3])
        local see = CreateFrame("Button", nil, page)
        see:SetSize(26, 26)
        see:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", 5, -4)
        for _, layer in ipairs({ "ARTWORK", "HIGHLIGHT" }) do
            local t = see:CreateTexture(nil, layer)
            t:SetAllPoints(see)
            C.SetIcon(t, ns.Icons.tracking)
            if layer == "HIGHLIGHT" then t:SetBlendMode("ADD") else C.IconShadow(see, t) end
        end
        see:SetScript("OnClick", function() self:ShowBig(i); Kit.Click() end)
        if C.FreeLayout(it[1]) then Arrows(page, 15):SetPoint("LEFT", name, "RIGHT", 8, 0) end
        cards[i] = { v = it[1], button = card, see = see, halo = halo, name = name }
    end
    row.Refresh = function()
        local cur = C.Layout()
        for i, c in ipairs(cards) do
            Show(c.button, LAYOUTS[i][1], CARD_W - 10, MAP_H, 10)
            c.halo:SetShown(cur == c.v)
            C.Paint(c.name, cur == c.v and "title" or "text")
        end
    end
    page.cards = cards
    tinsert(self.controls, row)
    col.y = col.y + 2 * tall - 6
end

local BIG_W, BIG_H = 942, 530
local function BuildBig(self)
    local f = self.frame
    local v = CreateFrame("Frame", nil, f, "BackdropTemplate")
    v:SetAllPoints(f)
    v:SetFrameLevel(f:GetFrameLevel() + 60)
    v:EnableMouse(true)
    v:EnableMouseWheel(true)
    v.padModal = true
    Kit.Carved(v, 30, true)
    local shade = v:CreateTexture(nil, "BACKGROUND", nil, 1)
    shade:SetPoint("TOPLEFT", v, "TOPLEFT", 8, -8)
    shade:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -8, 8)
    shade:SetColorTexture(0.04, 0.03, 0.02, 0.66)
    local area = CreateFrame("Frame", nil, v)
    area:SetSize(BIG_W, BIG_H)
    area:SetPoint("TOP", v, "TOP", 0, -26)
    Rim(area, 28)
    v.area = area
    v.name = Text(v, 22, "title")
    v.name:SetPoint("TOPLEFT", v, "TOPLEFT", 34, -574)
    v.desc = Text(v, 14)
    v.desc:SetPoint("TOPLEFT", v.name, "BOTTOMLEFT", 0, -10)
    v.move = Text(v, 13, "muted")
    v.move:SetPoint("TOPLEFT", v.desc, "BOTTOMLEFT", 24, -12)
    v.arrows = Arrows(v, 16)
    v.arrows:SetPoint("RIGHT", v.move, "LEFT", -7, 0)
    v.dots = {}
    for i = 1, #LAYOUTS do
        local d = v:CreateTexture(nil, "ARTWORK")
        C.ApplyTexture(d, "skin/05_diamond_badge")
        d:SetSize(14, 15)
        d:SetPoint("CENTER", v, "TOP", (i - (#LAYOUTS + 1) / 2) * 20, -585)
        local light = v:CreateTexture(nil, "ARTWORK", nil, 2)
        light:SetTexture(C.SkinTga("fx\\gem_seal"))
        light:SetSize(10, 11)
        light:SetPoint("CENTER", d, "CENTER", 0, 0)
        light:SetVertexColor(1, 0.8, 0.36)
        v.dots[i] = light
    end
    local function Turn(d) self:ShowBig((self.big - 1 + d) % #LAYOUTS + 1); Kit.Click() end
    for _, it in ipairs({ { "<", -1 }, { ">", 1 } }) do
        local b = Kit.ActionButton(v, it[1], false, 44)
        b:SetPoint("CENTER", v, "TOP", it[2] * 96, -585)
        b:SetScript("OnClick", function() Turn(it[2]) end)
        v[it[2] == 1 and "next" or "prev"] = b
    end
    v:SetScript("OnMouseWheel", function(_, d) Turn(-d) end)
    v.use = Kit.ActionButton(v, "", true, 200)
    v.use:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -30, 30)
    v.use:SetScript("OnClick", function()
        Kit.Click()
        self.UseLayout(LAYOUTS[self.big][1])
        v:Hide()
    end)
    v.back = Kit.ActionButton(v, "Back", false, 130)
    v.back:SetPoint("RIGHT", v.use, "LEFT", -12, 0)
    v.back:SetScript("OnClick", function() v:Hide(); Kit.Click() end)
    v:SetScript("OnShow", function() for _, b in ipairs(self.root) do b:Hide() end end)
    v:SetScript("OnHide", function() for _, b in ipairs(self.root) do b:Show() end end)
    v:Hide()
    self.viewer = v
end

Kit.LAYOUTS, Kit.ShowScene, Kit.Rim, Kit.EdgeGlow, Kit.SkinCard = LAYOUTS, Show, Rim, EdgeGlow, SkinCard

M.ShowBig = function(self, i)
    if not self.viewer then BuildBig(self) end
    self.big = i
    local v, it = self.viewer, LAYOUTS[i]
    Show(v.area, it[1], BIG_W, BIG_H, 14)
    v.name:SetText(it[2])
    v.desc:SetText(it[4])
    local free = C.FreeLayout(it[1])
    v.move:SetText(free and "Everything can be moved" or "Your frame and your target's stay in place; the rest can be moved")
    v.arrows:SetShown(free)
    for n, d in ipairs(v.dots) do d:SetShown(n == i) end
    v.use.label:SetText(C.Layout() == it[1] and "In use" or "Use this layout")
    v:Show()
end
