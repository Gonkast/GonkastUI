local _, ns = ...

local M = ns:NewModule("GameMenu")
M.label = "Game menu"
M.standDowns = {}

local C = ns.Canvas

local DEF = { panelW = 243, panelH = 446, btnW = 190, btnH = 39, first = 70, step = 53, section = 14,
              bottom = 58, title = 16, text = 13 }
local CAP_TOP, CAP_BOTTOM = 126, 110
local DIM_ALPHA = 0.53
local PANEL_PAD = 0
local function Crown() return C.Art("menuTop") or 0 end
local PLAQUE = { cx = 229, cy = 31, w = 210, h = 28 }

local function Geo()
    local g = {}
    for k, v in pairs(DEF) do g[k] = v end
    local menu, b1, b2, b5 = C.Get("menu"), C.Get("menu-button-1"), C.Get("menu-button-2"), C.Get("menu-button-5")
    local b4, t1, title = C.Get("menu-button-4"), C.Get("menu-button-1-text"), C.Get("menu-title")
    if menu and b1 then
        g.panelW, g.panelH = menu.w, menu.h
        g.btnW, g.btnH = b1.w, b1.h
        g.first = b1.y - menu.y
        if b2 then g.step = b2.y - b1.y end
        if b4 and b5 then g.section = (b5.y - b4.y) - g.step end
        local last = C.Get("menu-button-6") or b5
        if last then g.bottom = (menu.y + menu.h) - (last.y + last.h) end
    end
    if title and title.font then g.title = title.font end
    g.panelW = (g.panelW + 2 * PANEL_PAD) * (C.Art("menuWide") or 1)
    g.first = g.first + PANEL_PAD
    g.bottom = g.bottom + PANEL_PAD
    if t1 and t1.font then g.text = t1.font end
    return g
end

local function K(f)
    return (UIParent:GetHeight() / 1080) * C.HudScale() / ((f and f:GetScale()) or 1)
end

local fonts = {}
local function MakeFont(name, role)
    local f = CreateFont("GonkastUIMenuFont" .. name)
    f:CopyFontObject(GameFontHighlightLarge or GameFontNormal)
    fonts[#fonts + 1] = { obj = f, role = role, key = name }
    return f
end
local FONT_NORMAL = MakeFont("Normal", "text")
local FONT_HOVER = MakeFont("Hover", "title")
local FONT_DISABLED = MakeFont("Disabled", "muted")

local function StyleFonts(g, k)
    local set = C.FontSettings()
    for _, f in ipairs(fonts) do
        pcall(function()
            C.SetFont(f.obj, g.text, k)
            local c = C.Color(f.role)
            f.obj:SetTextColor(c[1], c[2], c[3], set.alpha)
        end)
    end
end

local skinned = setmetatable({}, { __mode = "k" })

local function SkinButton(b)
    if skinned[b] then return skinned[b] end
    for _, r in ipairs({ b:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == "Texture" then r:SetAlpha(0) end
    end
    local s = {}
    s.bg = b:CreateTexture(nil, "BACKGROUND", nil, 2)
    s.bg:SetAllPoints(b)
    s.hl = b:CreateTexture(nil, "HIGHLIGHT", nil, 2)
    s.hl:SetAllPoints(b)
    s.hl:SetBlendMode("ADD")
    s.hl:SetAlpha(0.22)
    b:SetNormalFontObject(FONT_NORMAL)
    b:SetHighlightFontObject(FONT_HOVER)
    b:SetDisabledFontObject(FONT_DISABLED)
    skinned[b] = s
    return s
end

local function SetArt(s, key)
    if s.key == key then return end
    s.key = key
    C.ApplyTexture(s.bg, key)
    C.ApplyTexture(s.hl, key)
end

local function BuildPanel(f)
    local p = CreateFrame("Frame", nil, f)
    p:SetPoint("CENTER", f, "CENTER", 0, 0)
    p:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
    local dim = p:CreateTexture(nil, "BACKGROUND", nil, -8)
    dim:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    dim:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0)
    dim:SetColorTexture(0, 0, 0, DIM_ALPHA)
    local path, l, r, t, b, info = C.Texture("skin/menu_panel_main")
    p.parts = {}
    if path and info then
        local vTop = (CAP_TOP + Crown()) / info.ch
        local vBot = (info.h - CAP_BOTTOM) / info.ch
        for i, v in ipairs({ { t, vTop }, { vTop, vBot }, { vBot, b } }) do
            local tex = p:CreateTexture(nil, "BACKGROUND", nil, 1)
            tex:SetTexture(path)
            tex:SetTexCoord(l, r, v[1], v[2])
            p.parts[i] = tex
        end
        p.spriteW, p.spriteH = info.w, info.h
    end
    p.title = p:CreateFontString(nil, "OVERLAY")
    p.title:SetFontObject(GameFontNormalLarge or GameFontNormal)
    p.title:SetText(MAINMENU_BUTTON or "Game Menu")
    return p
end

local function OwnButton(self, f)
    local b = self.own
    if not (ns.Pad and ns.Pad.Native()) then
        if b then b:Hide() end
        return
    end
    if not b then
        b = CreateFrame("Button", "GonkastUIMenuButton", self.panel)
        b:SetFrameLevel(f:GetFrameLevel() + 5)
        b:SetNormalFontObject(FONT_NORMAL)
        b:SetText("GonkastUI")
        b:SetScript("OnClick", function()
            if InCombatLockdown() then
                ns:Print("Leave combat to open the options.")
                return
            end
            PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION or 850)
            HideUIPanel(f)
            C_Timer.After(0, GonkastUI_ToggleOptions)
        end)
        self.own = b
    end
    b:Show()
    return b
end

local function Arrange(self)
    local f = _G.GameMenuFrame
    if not (f and f.buttonPool and self.panel) then return end
    local g, k = Geo(), K(f)
    StyleFonts(g, k)

    local list = {}
    for b in f.buttonPool:EnumerateActive() do list[#list + 1] = b end
    table.sort(list, function(a, b) return (a.layoutIndex or 0) < (b.layoutIndex or 0) end)
    local close = f.closeButton
    local byText = {}
    local logout, exit
    for i, b in ipairs(list) do
        local t = b:GetText()
        if t == EXIT_GAME then
            exit = b
            local prev = list[i - 1]
            if prev and prev ~= close then logout = prev end
        elseif t then
            byText[t] = b
        end
    end
    local want = {
        close,
        byText[GAMEMENU_OPTIONS or ""],
        byText[HUD_EDIT_MODE_MENU or ""],
        byText[ADDONS or ""],
        logout,
        exit,
    }
    local ordered, keep = {}, {}
    for i = 1, 6 do
        local b = want[i]
        if b and not keep[b] then
            keep[b] = true
            ordered[#ordered + 1] = b
            if i == 5 or (i == 6 and not logout) then ordered.secondFrom = ordered.secondFrom or #ordered end
        end
    end
    for _, b in ipairs(list) do
        if not keep[b] then b:Hide() end
    end
    local own = OwnButton(self, f)
    if own then
        local at = math.min(#ordered + 1, ordered.secondFrom or #ordered + 1)
        table.insert(ordered, at, own)
        if ordered.secondFrom then ordered.secondFrom = ordered.secondFrom + 1 end
    end
    local secondFrom = ordered.secondFrom or (#ordered + 1)

    local p = self.panel
    local ps = g.panelW / (p.spriteW or 458)
    g.first = g.first + Crown() * ps
    local rows = #ordered
    local h = g.first + (rows - 1) * g.step + g.btnH + g.bottom
    if secondFrom > 1 and secondFrom <= rows then h = h + g.section end
    if rows == 0 then h = g.panelH end
    local spare = p.spriteH and math.max(0, p.spriteH * ps - h) / (rows + 1) or 0
    h = h + spare * (rows + 1)

    local y = g.first + spare
    for i, b in ipairs(ordered) do
        if i == secondFrom and i > 1 then y = y + g.section end
        local s = SkinButton(b)
        SetArt(s, i >= secondFrom and "skin/menu_button_secondary_1" or "skin/menu_button_primary_1")
        s.bg:SetDesaturated(not b:IsEnabled())
        b:ClearAllPoints()
        b:SetSize(g.btnW * k, g.btnH * k)
        b:SetPoint("TOP", self.panel, "TOP", 0, -y * k)
        y = y + g.step + spare
    end
    p:SetSize(g.panelW * k, h * k)
    if not InCombatLockdown() then f:SetSize(g.panelW * k, h * k) end

    if p.parts[1] then
        local top, bot = (CAP_TOP + Crown()) * ps * k, CAP_BOTTOM * ps * k
        local a, m, z = p.parts[1], p.parts[2], p.parts[3]
        a:ClearAllPoints(); a:SetPoint("TOPLEFT", p, "TOPLEFT"); a:SetPoint("TOPRIGHT", p, "TOPRIGHT"); a:SetHeight(top)
        z:ClearAllPoints(); z:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT"); z:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT"); z:SetHeight(bot)
        m:ClearAllPoints(); m:SetPoint("TOPLEFT", a, "BOTTOMLEFT"); m:SetPoint("BOTTOMRIGHT", z, "TOPRIGHT")
    end
    local set = C.FontSettings()
    local plaque = C.Art("plaque") or PLAQUE
    local room = plaque.w * ps * k
    pcall(C.SetFont, p.title, g.title, k)
    p.title:SetWidth(0)
    local wide = p.title:GetStringWidth()
    if wide > room then pcall(C.SetFont, p.title, g.title * room / wide, k) end
    p.title:SetAlpha(set.alpha)
    C.Paint(p.title, "title")
    p.title:ClearAllPoints()
    p.title:SetPoint("CENTER", p, "TOPLEFT", plaque.cx * ps * k, -plaque.cy * ps * k)
    p.title:SetWidth(room + 4 * k)
    p.title:SetWordWrap(false)
    p.title:SetJustifyH("CENTER")
end

local LOGO_GAP = 4

local function PlaceLogo(panel)
    local logo = _G.GameMenuFrameConsolePort
    if not logo or logo.__gonkPlaced then return end
    logo.__gonkPlaced = true
    local busy
    local function Put()
        if busy then return end
        busy = true
        logo:ClearAllPoints()
        logo:SetPoint("BOTTOM", panel, "TOP", 0, LOGO_GAP)
        busy = false
    end
    hooksecurefunc(logo, "SetPoint", Put)
    Put()
end

local ringHooked
local function HideConsolePortArt()
    local art, ring = _G.ConsolePortMenu, _G.ConsolePortMenuRing
    if not (art and ring) then return end
    if not ringHooked then
        ringHooked = true
        ring:HookScript("OnShow", function() art:SetAlpha(1) end)
    end
    art:SetAlpha(0)
end

M.OnEnable = function(self)
    local f = _G.GameMenuFrame
    if not (f and f.buttonPool and f.Layout) then return end
    if f.Border then f.Border:SetAlpha(0) end
    if f.Header then f.Header:SetAlpha(0) end
    if f.FrameGlow then f.FrameGlow:SetAlpha(0) end
    self.panel = BuildPanel(f)
    hooksecurefunc(f, "Layout", function() Arrange(self) end)
    C.OnRestyle(function() if f:IsShown() then Arrange(self) end end)
    local function Shown()
        PlaceLogo(self.panel)
        HideConsolePortArt()
    end
    f:HookScript("OnShow", Shown)
    PlaceLogo(self.panel)
    if f:IsShown() then
        Shown()
        Arrange(self)
    end
end
