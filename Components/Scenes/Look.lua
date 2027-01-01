local _, ns = ...

local C = ns.Canvas
local M = ns:GetModule("Scenes")

local RING = "gamepad-actionbar-circleslot-frame"
local MEDAL, SQUARE = "skin/06_circular_medallion", "skin/aura_frame"
local PRIMARY, SECONDARY = "skin/menu_button_primary_1", "skin/menu_button_secondary_1"
local MEDAL_K, SQUARE_K, STORY_K = 1.44, 1.24, 0.86
local RULE_W, RULE_H, RULE_BOTTOM = 300, 24, 73 / 128
local NARROW, NEAR, SMALL = 10.5, 0.02, 14
local CATCH_AIR, FIRST_AIR, COUNT_AIR = 9, 11, 5
local REST, LIT = 0.86, 1
local ROLES = {
    { 1, 1, 1, "text" }, { 1, 0.82, 0, "title" }, { 0.62, 0.62, 0.62, "sub", true },
    { 1, 0.82, 0.45, "title" }, { 1, 0.94, 0.8, "title" }, { 0.85, 0.82, 0.76, "sub" },
    { 0.97, 0.94, 0.88, "text" }, { 0.97, 0.9, 0.76, "text" }, { 0.8, 0.7, 0.5, "muted" },
}

local texts, frames = {}, {}

local function Close(a, b) return math.abs(a - b) < NEAR end

local function Role(info, r, g, b)
    if info.role then return info.role end
    for _, k in ipairs(ROLES) do
        if Close(r, k[1]) and Close(g, k[2]) and Close(b, k[3]) and not (k[5] and info.size > SMALL) then return k[4] end
    end
end

local function Recolor(fs, r, g, b, a)
    local info = texts[fs]
    if info.busy or not (ns.API.IsSafeNumber(r) and ns.API.IsSafeNumber(g) and ns.API.IsSafeNumber(b)) then return end
    info.r, info.g, info.b, info.a = r, g, b, a
    local role = Role(info, r, g, b)
    if not role then return end
    local c = C.Color(role)
    info.busy = true
    fs:SetTextColor(c[1], c[2], c[3], a or 1)
    info.busy = nil
end

local function Tint(role)
    local c = C.Color(role)
    return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255)
end

local function Inks(fs, text)
    local info = texts[fs]
    if info.inking or type(text) ~= "string" or issecretvalue and issecretvalue(text) then return end
    info.words = text
    local own = text:gsub("|cffffffff", Tint("title")):gsub("|cffffd100", Tint("text"))
    if own == text then return end
    info.inking = true
    fs:SetText(own)
    info.inking = nil
end

local function DressText(fs, role)
    if texts[fs] then return end
    local path, size = fs:GetFont()
    local story = type(path) == "string" and path:lower():find("morpheus") and true or false
    size = tonumber(size) or 12
    local info = { role = role, size = size, px = story and size * STORY_K or size }
    info.keep = story and (fs:GetParent():GetWidth() or 0) <= NARROW
    if fs:GetFontObject() == _G.NumberFontNormal then info.role = "title" end
    texts[fs] = info
    if not info.keep then C.SetFont(fs, info.px) end
    hooksecurefunc(fs, "SetTextColor", Recolor)
    Recolor(fs, fs:GetTextColor())
end

local function Shove(fs, dx, dy)
    local point, to, other, x, y = fs:GetPoint(1)
    if point then fs:SetPoint(point, to, other, x + dx, y + dy) end
end

local function DressRing(frame, ring)
    local size = frame:GetWidth() * MEDAL_K
    local medal = frame:CreateTexture(nil, "BACKGROUND")
    if not C.ApplyTexture(medal, MEDAL) then return medal:Hide() end
    medal:SetSize(size, size)
    medal:SetPoint("CENTER", frame)
    ring:Hide()
    for _, r in ipairs({ frame:GetRegions() }) do
        if r:GetObjectType() == "FontString" then
            local point, to = r:GetPoint(1)
            if point == "RIGHT" and to == frame then Shove(r, -COUNT_AIR, 0) end
        end
    end
end

local function DressSquare(frame, edge, icon)
    local size = icon:GetWidth() * SQUARE_K
    local art = frame:CreateTexture(nil, "OVERLAY")
    if not C.ApplyTexture(art, SQUARE) then return art:Hide() end
    art:SetSize(size, size)
    art:SetPoint("CENTER", icon)
    edge:Hide()
end

local function Nudge(fs, frame)
    local busy
    hooksecurefunc(fs, "SetPoint", function(self, point, to, other, x, y)
        if busy or point ~= "CENTER" or to ~= frame then return end
        busy = true
        local k = self:GetScale()
        self:SetPoint(point, to, other, x, y + (texts[self].size > SMALL and -CATCH_AIR or CATCH_AIR) / (k > 0 and k or 1))
        busy = nil
    end)
end

local function Words(frame)
    local list = {}
    for _, r in ipairs({ frame:GetRegions() }) do
        if r:GetObjectType() == "FontString" then list[#list + 1] = r end
    end
    return list
end

local function Breathe()
    local bar, first = _G.ImprovedForeverFishingBar, _G.ImprovedForeverFishingFirst
    for _, fs in ipairs(bar and Words(bar) or {}) do Nudge(fs, bar) end
    for _, fs in ipairs(first and Words(first) or {}) do
        local point, _, other = fs:GetPoint(1)
        if other == "CENTER" then Shove(fs, 0, point == "TOP" and -FIRST_AIR or FIRST_AIR) end
    end
end

local function DressRule(frame, rule, title)
    if not frames[frame].rule then
        local art = frame:CreateTexture(nil, "OVERLAY")
        art:SetTexture(C.SkinFile("hall_rule.tga", C.Art("hall") or "walnut"))
        art:SetTexCoord(0, 1, 0, RULE_BOTTOM)
        art:SetSize(RULE_W, RULE_H)
        art:SetPoint("TOP", title, "BOTTOM", 0, -3)
        frames[frame].rule = art
    end
    rule:Hide()
end

local function DressTexture(frame, t, camp)
    if not camp then
        if t:GetAtlas() == RING and t:GetBlendMode() ~= "ADD" then DressRing(frame, t) end
        return
    end
    if frame == _G.ImprovedForeverCampScene then return end
    local _, to = t:GetPoint(1)
    if not to or to == frame or to:GetParent() ~= frame then return end
    local kind = to:GetObjectType()
    if kind == "Texture" and t:GetNumPoints() == 2 then
        DressSquare(frame, t, to)
    elseif kind == "FontString" and Close(t:GetHeight(), 1) then
        DressRule(frame, t, to)
    end
end

local function Dress(frame, camp, role)
    local kind = frame:GetObjectType()
    if kind == "EditBox" or kind == "ScrollingMessageFrame" then return end
    local seen = frames[frame]
    if not seen then
        seen = { regions = 0, kids = 0, list = {} }
        frames[frame] = seen
    end
    local n = frame:GetNumRegions()
    if n ~= seen.regions then
        for _, r in ipairs({ frame:GetRegions() }) do
            if not seen[r] then
                seen[r] = true
                local what = r:GetObjectType()
                if what == "FontString" then
                    DressText(r, role)
                elseif what == "Texture" then
                    DressTexture(frame, r, camp)
                end
            end
        end
        seen.regions = frame:GetNumRegions()
    end
    n = frame:GetNumChildren()
    if n ~= seen.kids then seen.kids, seen.list = n, { frame:GetChildren() } end
    for _, kid in ipairs(seen.list) do Dress(kid, camp, role) end
end

local function DressSkill(line)
    local low, high = {}, C.Color("title")
    for i = 1, 3 do low[i] = high[i] * 0.55 end
    local top
    for _, bar in ipairs({ line:GetChildren() }) do
        if bar:GetObjectType() == "StatusBar" and (not top or bar:GetFrameLevel() > top:GetFrameLevel()) then top = bar end
    end
    local fill = top and top:GetStatusBarTexture()
    if not (fill and fill.SetGradient) then return end
    fill:SetGradient("VERTICAL", CreateColor(low[1], low[2], low[3], 1), CreateColor(high[1] * 0.85, high[2] * 0.85, high[3] * 0.85, 1))
    for _, kid in ipairs({ line:GetChildren() }) do
        for _, r in ipairs(kid == top and {} or { kid:GetRegions() }) do
            local _, to = r:GetPoint(1)
            if to == fill then
                if r:GetPoint(1) == "RIGHT" then
                    r:SetGradient("HORIZONTAL", CreateColor(high[1], high[2], high[3], 0), CreateColor(high[1], high[2], high[3], 0.22))
                else
                    r:SetVertexColor(high[1], high[2], high[3])
                end
            end
        end
    end
end

local function Buttons()
    for _, f in ipairs({ UIParent:GetChildren() }) do
        if not (f.IsForbidden and f:IsForbidden()) and not f:GetName() and f:GetFrameStrata() == "DIALOG"
            and f:GetNumChildren() == 2 and Close(f:GetWidth(), 240) and Close(f:GetHeight(), 30) then
            local a, b = f:GetChildren()
            if a:GetObjectType() == "Button" and b:GetObjectType() == "Button" and Close(a:GetWidth(), 112) then return f, a, b end
        end
    end
end

local function DressButton(b, key)
    for _, r in ipairs({ b:GetRegions() }) do
        if r:GetObjectType() == "FontString" then DressText(r, "text") else r:Hide() end
    end
    local art = b:CreateTexture(nil, "ARTWORK")
    C.ApplyTexture(art, key)
    art:SetAllPoints()
    art:SetVertexColor(REST, REST, REST)
    b:HookScript("OnEnter", function() art:SetVertexColor(LIT, LIT, LIT) end)
    b:HookScript("OnLeave", function() art:SetVertexColor(REST, REST, REST) end)
end

M.NewButton = function(parent, text, first)
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    b:SetSize(112, 30)
    b.label = b:CreateFontString(nil, "OVERLAY")
    C.StyleText(b.label, 14)
    b.label:SetPoint("CENTER", 0, 1)
    b.label:SetText(text)
    DressButton(b, first and PRIMARY or SECONDARY)
    b:RegisterForClicks("AnyDown", "AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "macro")
    return b
end

local function Restyle()
    for fs, info in pairs(texts) do
        if not info.keep then C.SetFont(fs, info.px) end
        if info.words then Inks(fs, info.words) end
        if info.r then Recolor(fs, info.r, info.g, info.b, info.a) end
    end
    if _G.ImprovedForeverFishingSkill then DressSkill(_G.ImprovedForeverFishingSkill) end
end

local function DressGuide()
    local guide = _G.ImprovedForeverFishingGuide
    if not guide then return end
    for _, r in ipairs({ guide:GetRegions() }) do
        if r:GetObjectType() == "FontString" and texts[r] then
            hooksecurefunc(r, "SetText", Inks)
            Inks(r, r:GetText())
        end
    end
end

local ROOTS = { "ImprovedForeverFishingBar", "ImprovedForeverFishingFirst", "ImprovedForeverFishingLoot", "ImprovedForeverFishingGuide" }

M.DressUp = function(all)
    for _, name in ipairs(ROOTS) do
        local f = _G[name]
        if f and (all or f:IsShown()) then Dress(f) end
    end
    local stage = _G.ImprovedForeverCampScene
    if stage and (all or stage:IsShown()) then Dress(stage, true) end
end

M.DressFirst = function()
    M.DressUp(true)
    DressGuide()
    Breathe()
    local line = _G.ImprovedForeverFishingSkill
    if line then
        Dress(line, nil, "sub")
        DressSkill(line)
    end
    if _G.ImprovedForeverCampScene then
        local _, cancel, leave = Buttons()
        if cancel then
            M.exits = cancel:GetParent()
            DressButton(cancel, PRIMARY)
            DressButton(leave, SECONDARY)
        end
    end
    C.OnRestyle(Restyle)
end
