local _, ns = ...

local C = ns.Canvas
local M = ns:GetModule("Minimap")

local FADE = 0.16
local HEX = 1.12
local MENU_ICON = 20
local GROW, SINK, SHINE = 1.12, 0.92, 0.35
local EASE, PUSH = 14, 30

local function Offered(i)
    local filter = C_Minimap.GetTrackingFilter(i)
    if not filter then return false end
    local optional = MinimapConstants and MinimapConstants.OPTIONAL_FILTERS
    return not optional or optional[filter.filterID] or filter.spellID
end

local function TrackingMenu(owner)
    local picked = {}
    local function On(i)
        if picked[i] ~= nil then return picked[i] end
        local info = C_Minimap.GetTrackingInfo(i)
        return info and info.active and true or false
    end
    local function Toggle(i)
        local want = not On(i)
        picked[i] = want
        local set = MinimapUtil and MinimapUtil.SetTrackingFilterByFilterIndex or C_Minimap.SetTracking
        set(i, want)
    end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(TRACKING or "Tracking")
        for i = 1, C_Minimap.GetNumTrackingTypes() do
            local info = Offered(i) and C_Minimap.GetTrackingInfo(i)
            if info then
                local row = root:CreateCheckbox(info.name, On, Toggle, i)
                row:AddInitializer(function(button)
                    local t = button:AttachTexture()
                    t:SetSize(MENU_ICON, MENU_ICON)
                    t:SetPoint("RIGHT")
                    t:SetTexture(info.texture)
                    if info.type == "spell" then t:SetTexCoord(0.0625, 0.9, 0.0625, 0.9) end
                    button.fontString:SetPoint("RIGHT", t, "LEFT")
                    return button.fontString:GetUnboundedStringWidth() + 60, MENU_ICON
                end)
            end
        end
    end)
end

local function Face(btn, key, atlas)
    local f = CreateFrame("Frame", nil, btn)
    f:SetAllPoints(btn)
    f:SetFrameLevel(btn:GetFrameLevel() + 1)
    local h = btn:GetHeight()
    if key then
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetSize(h * HEX, h * HEX)
        t:SetPoint("CENTER", f, "CENTER", 0, 0)
        t:SetTexture(ns.Icons[key])
        C.IconShadow(f, t)
        f.shine = f:CreateTexture(nil, "OVERLAY")
        f.shine:SetAllPoints(t)
        f.shine:SetTexture(ns.Icons[key])
        f.shine:SetBlendMode("ADD")
        f.shine:SetAlpha(0)
    elseif atlas then
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetSize(h * 0.5, h * 0.5)
        t:SetPoint("CENTER", f, "CENTER", 0, 0)
        t:SetAtlas(atlas)
    else
        local c = C.Color("title") or { 0.91, 0.67, 0.31 }
        for i = 0, 3 do
            local q = f:CreateTexture(nil, "ARTWORK")
            q:SetColorTexture(c[1], c[2], c[3], 1)
            q:SetSize(h * 0.15, h * 0.15)
            q:SetPoint("CENTER", f, "CENTER", (i % 2 == 0 and -1 or 1) * h * 0.1, (i < 2 and 1 or -1) * h * 0.1)
        end
    end
    f:SetAlpha(0)
    return f
end

local function Always() return true end

local function Feel(btn, pages)
    local over, down, size, light = false, false, 1, 0
    local f = CreateFrame("Frame", nil, btn)
    f:Hide()
    f:SetScript("OnUpdate", function(_, el)
        local to, glow = down and SINK or over and GROW or 1, over and SHINE or 0
        local k = 1 - math.exp(-math.min(el, 0.05) * (down and PUSH or EASE))
        size, light = size + (to - size) * k, light + (glow - light) * k
        if math.abs(to - size) < 0.002 and math.abs(glow - light) < 0.01 then
            size, light = to, glow
            f:Hide()
        end
        for _, p in ipairs(pages) do
            p.face:SetScale(size)
            if p.face.shine then p.face.shine:SetAlpha(light) end
        end
    end)
    btn:HookScript("OnEnter", function() over = true f:Show() end)
    btn:HookScript("OnLeave", function() over, down = false, false f:Show() end)
    btn:HookScript("OnMouseDown", function() down = true f:Show() end)
    btn:HookScript("OnMouseUp", function() down = false f:Show() end)
end

M.BuildDial = function(self, btn, level, changed)
    local dated = C.Like() and ToggleCalendar
    local pages = {}
    local function Add(p) pages[#pages + 1] = p end
    local function Calendar()
        Add({ key = "calendar", face = Face(btn, "calendar", "ui-hud-calendar-1-up"), shown = Always,
            title = CALENDAR or "Calendar", line = "Click: open the calendar", click = function() ToggleCalendar() end })
    end
    if dated then
        level:Hide()
        Calendar()
        pages[1].face:SetAlpha(1)
    else
        Add({ key = "level", face = level, shown = Always })
    end
    if MenuUtil and MenuUtil.CreateContextMenu and C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingFilter then
        Add({ key = "tracking", face = Face(btn, "tracking", "ui-hud-minimap-tracking-up"), shown = Always,
            title = TRACKING or "Tracking", line = "Click: choose what the minimap shows", click = TrackingMenu })
    end
    if ToggleCalendar and not dated then Calendar() end
    Add({ key = "addons", face = Face(btn), shown = function() return self:HasDrawer() end,
        title = "AddOns", line = "Click: addon buttons", click = function() self:ToggleDrawer() end })

    local dial = { pages = pages, at = 1 }
    local fade = CreateFrame("Frame", nil, btn)
    fade:Hide()
    fade:SetScript("OnUpdate", function(f, el)
        local busy = false
        for i, p in ipairs(pages) do
            local a, to = p.face:GetAlpha(), i == dial.at and 1 or 0
            if a ~= to then
                a = a < to and math.min(to, a + el / FADE) or math.max(to, a - el / FADE)
                p.face:SetAlpha(a)
                busy = busy or a ~= to
            end
        end
        if not busy then f:Hide() end
    end)
    local function Go(i)
        if i == dial.at then return end
        dial.at = i
        fade:Show()
        changed(pages[i])
    end
    dial.Feel = dated and function() Feel(btn, pages) end or nil
    dial.Page = function() return pages[dial.at] end
    dial.Home = function() Go(1) end
    dial.Turn = function(step)
        local i = dial.at
        repeat i = (i - 1 + step) % #pages + 1 until pages[i].shown()
        Go(i)
    end
    return dial
end
