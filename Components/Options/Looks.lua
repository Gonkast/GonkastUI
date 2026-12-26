local _, ns = ...

local M = ns:GetModule("Options")
local C, Kit = ns.Canvas, M.Kit
local Text, SkinPiece, SkinHole, WorldArt = Kit.Text, Kit.SkinPiece, Kit.SkinHole, Kit.WorldArt
local GLOW = Kit.GLOW
local PX = Kit.MAP_W / Kit.SCREEN

local ROW_W, ROW_H = 339, 132
local HUD_X, HUD_K, HUD_LOW = 22, 0.47, 10
local RING_W, RING_EDGE = 100, 18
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

local function Gold(f)
    local g = CreateFrame("Frame", nil, f)
    g:SetPoint("TOPLEFT", f, "TOPLEFT", -2, 2)
    g:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 2, -2)
    g:SetFrameLevel(f:GetFrameLevel() + 45)
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true } }) do
        local t = g:CreateTexture(nil, "OVERLAY")
        t:SetPoint(e[1]); t:SetPoint(e[2])
        if e[3] then t:SetWidth(2) else t:SetHeight(2) end
        t:SetColorTexture(GLOW[1], GLOW[2], GLOW[3], 1)
    end
    g:Hide()
    return g
end

local function SkinCard(page, skin, width)
    local card = CreateFrame("Button", nil, page, "BackdropTemplate")
    card:SetSize(ROW_W, ROW_H)
    card:SetScale(width / ROW_W)
    card:SetBackdrop({
        bgFile = C.SkinFile("window_bg.tga", skin), edgeFile = C.SkinFile("window_border.tga", skin),
        tile = true, tileSize = 192, edgeSize = 22,
        insets = { left = 5, right = 5, top = 5, bottom = 5 },
    })
    local area = CreateFrame("Frame", nil, card)
    area:SetAllPoints(card)
    SkinHud(area, skin)
    SkinMap(area, skin, ROW_W)
    return card
end

local THUMB_H, PITCH = 60, 75
local function ThumbRow(page, x, y, thumb, name, desc)
    local row = CreateFrame("Button", nil, page)
    row:SetSize(Kit.CW, THUMB_H + 10)
    row:SetPoint("TOPLEFT", page, "TOPLEFT", x, -y)
    Kit.Lit(row)
    row.label, row.desc = name, desc
    row.name = Text(row, 16)
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", thumb + 16, -14)
    row.name:SetText(name)
    row.under = Text(row, 13, "sub")
    row.under:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -6)
    row.under:SetText(desc)
    row.Mark = function(on)
        row.gold:SetShown(on)
        C.Paint(row.name, on and "title" or "text")
    end
    return row
end

local ABOUT = {
    walnut = { "Warm, dark wood", "Dark wood and bronze. The first GonkastUI skin." },
    iron = { "Cold, black metal", "Black iron, sober and dark." },
    dwarf = { "From the mountains", "Dwarf work, for a life in the mountains." },
    rexxar = { "For the Beastmaster", "Rexxar's own, for those who fight beside their beast." },
    hunter = { "Deep in the woods", "The green of the woods, for hunters." },
    winter = { "For the holidays", "Winter Veil, all year if you like." },
}

M.BuildSkin = function(self, page, col)
    local p = Kit.Live(ns.db)
    local rows, group = {}, CreateFrame("Frame", nil, page)
    local mark = Kit.Watch(self, group, function() return p.skin end, true)
    local function Chosen() return C.SkinName(p.skin) and p.skin or C.Skins[1][1] end
    group.Refresh = function()
        local chosen = Chosen()
        for key, row in pairs(rows) do
            local soon = key == chosen and key ~= C.Skin()
            row.Mark(key == chosen)
            row.under:SetText(soon and "After a reload" or row.short)
            C.Paint(row.under, soon and "title" or "sub")
        end
    end
    for i, s in ipairs(C.Skins) do
        local about = ABOUT[s[1]] or { "", "" }
        local row = ThumbRow(page, 0, (i - 1) * PITCH, 154, s[2], about[1])
        row.short, row.desc, row.pic, row.sec, row.reload = about[1], about[2], "skin:" .. s[1], page.sec, true
        local card = SkinCard(row, s[1], 154)
        card:SetPoint("LEFT", row, "LEFT", 0, 0)
        card:EnableMouse(false)
        row.gold = Gold(card)
        row:SetScript("OnEnter", function() self:Point(row) end)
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
    page.Start = function() return rows[Chosen()] end
    col.y = col.y + #C.Skins * PITCH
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

local FOE = { 1, 0.46, 0.36 }

local function Marks(over, zones, k, size)
    for _, z in ipairs(zones) do
        local label = MARKS[z[3]]
        if label then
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
            if size > 0 then
                local tag = CreateFrame("Frame", nil, f)
                local back = tag:CreateTexture(nil, "BACKGROUND")
                back:SetAllPoints(tag)
                back:SetColorTexture(0.06, 0.04, 0.02, 0.85)
                local fs = Text(tag, size, "title")
                fs:SetPoint("CENTER")
                fs:SetText(label)
                fs:SetTextColor(c[1], c[2], c[3])
                tag:SetSize(math.ceil(fs:GetStringWidth()) + 6, size + 4)
                local mid = (x0 + x1) / 2
                local half = tag:GetWidth() / 2
                local dx = math.max(half + 1, math.min(w - half - 1, mid)) - mid
                if y0 < size + 8 or label == "Your group" and y0 < h * 0.3 then tag:SetPoint("TOP", f, "BOTTOM", dx, -1) else tag:SetPoint("BOTTOM", f, "TOP", dx, 1) end
            end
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
    if size == 0 then
        local dim = art:CreateTexture(nil, "BACKGROUND", nil, -7)
        dim:SetAllPoints(art)
        dim:SetColorTexture(0.03, 0.02, 0.01, 0.28)
    end
    local zones = Kit.DrawMap(art, layout, C.BarFor(layout, (C.BarChoice(layout))))
    local over = CreateFrame("Frame", nil, holder)
    over:SetAllPoints(holder)
    over:SetFrameLevel(holder:GetFrameLevel() + 20)
    Marks(over, zones, PX * k, size)
    return holder
end

local function Show(owner, layout, w, h, size)
    owner.scenes = owner.scenes or {}
    local id = layout .. ":" .. C.BarFor(layout, (C.BarChoice(layout)))
    if not owner.scenes[id] then owner.scenes[id] = Scene(owner, layout, w, h, size) end
    for key, s in pairs(owner.scenes) do s:SetShown(key == id) end
end

local function Rim(f, edge, out)
    out = out or 5
    local rim = CreateFrame("Frame", nil, f, "BackdropTemplate")
    rim:SetPoint("TOPLEFT", f, "TOPLEFT", -out, out)
    rim:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", out, -out)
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

local function LayoutRows(page, x, y, pitch, enter, click)
    local rows = {}
    for i, it in ipairs(LAYOUTS) do
        local row = ThumbRow(page, x, y + (i - 1) * pitch, 108, it[2], it[3])
        row.v, row.desc, row.pic = it[1], it[4] .. (C.FreeLayout(it[1]) and " Everything can be moved in Edit Mode." or " Your frame and your target's stay in place; the rest can be moved."), "layout:" .. it[1]
        local thumb = CreateFrame("Frame", nil, row)
        thumb:SetSize(108, THUMB_H)
        thumb:SetPoint("LEFT", row, "LEFT", 0, 0)
        Rim(thumb, 12, 3)
        row.thumb, row.gold = thumb, Gold(thumb)
        if C.FreeLayout(it[1]) then Arrows(row, 18):SetPoint("TOPRIGHT", row, "TOPRIGHT", -2, -14) end
        row:SetScript("OnEnter", function() enter(row) end)
        row:SetScript("OnClick", function() click(row); Kit.Click() end)
        rows[i] = row
    end
    rows.Refresh = function(chosen)
        for _, row in ipairs(rows) do
            Show(row.thumb, row.v, 108, THUMB_H + 1, 0)
            row.Mark(row.v == chosen)
        end
    end
    return rows
end

M.BuildLayout = function(self, page, col)
    local group, rows = CreateFrame("Frame", nil, page), nil
    local mark = Kit.Watch(self, group, C.Layout, true)
    rows = LayoutRows(page, 0, 0, PITCH, function(row) self:Point(row) end, function(row)
        if C.Layout() == row.v then return end
        C.ChooseLayout(row.v)
        mark()
        self:Refresh()
    end)
    for _, row in ipairs(rows) do row.sec, row.reload = page.sec, true end
    group.Refresh = function() rows.Refresh(C.Layout()) end
    page.cards = rows
    page.Start = function()
        for _, row in ipairs(rows) do if row.v == C.Layout() then return row end end
    end
    tinsert(self.controls, group)
    col.y = col.y + #LAYOUTS * PITCH
end

Kit.ShowScene, Kit.Rim, Kit.Gold, Kit.SkinCard, Kit.LayoutRows = Show, Rim, Gold, SkinCard, LayoutRows
