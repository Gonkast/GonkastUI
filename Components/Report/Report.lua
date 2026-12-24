local Addon, ns = ...

local C = ns.Canvas
local Kit = ns:GetModule("Options").Kit
local W, H, PAD = 640, 560, 26
local LINK = "github.com/Gonkast/GonkastUI/issues"
local BARS = { paged = "Paged", stacked = "Stacked", dynamic = "Dynamic", pad = "Controller" }

local R = {}
ns.Report = R

local function Ask(fn, ...)
    if type(fn) ~= "function" then return end
    local out = { pcall(fn, ...) }
    if not out[1] then return end
    for i = 2, 6 do
        if issecretvalue and issecretvalue(out[i]) then out[i] = nil end
    end
    return out[2], out[3], out[4], out[5], out[6]
end

local function Meta(name, field)
    return Ask((C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata, name, field)
end

local function Clean(text)
    local target = Ask(UnitIsPlayer, "target") and Ask(UnitName, "target")
    for tag, who in pairs({ me = Ask(UnitName, "player") or "", target = target or "", realm = Ask(GetRealmName) or "" }) do
        if #who > 2 then
            local find = who:gsub("%p", "%%%0")
            if who:find("^%a+$") then find = "%f[%a]" .. find .. "%f[%A]" end
            text = text:gsub(find, "<" .. tag .. ">")
        end
    end
    return text
end

local function Client()
    local version, build, _, toc = Ask(GetBuildInfo)
    local game = ns.IsForever and "Forever" or ns.IsRetailContent and "Retail" or "Other"
    return ("%s %s (build %s, toc %s), %s"):format(game, version or "?", build or "?", tostring(toc or "?"), Ask(GetLocale) or "?")
end

local function Me()
    local _, class = Ask(UnitClass, "player")
    local _, kind = Ask(IsInInstance)
    local where = { party = "dungeon", raid = "raid", arena = "arena", pvp = "battleground" }
    return ("%s, level %s, %s%s"):format(class or "?", tostring(Ask(UnitLevel, "player") or "?"), where[kind] or "open world",
        InCombatLockdown() and ", in combat" or "")
end

local function Screen()
    local w, h = Ask(GetPhysicalScreenSize)
    return ("%s x %s, UI scale %.2f, HUD %d%%"):format(tostring(w or "?"), tostring(h or "?"), UIParent:GetEffectiveScale(), C.HudScale() * 100 + 0.5)
end

local function Moved()
    local out = {}
    for key in pairs(C.PIECES) do
        local x, y = C.Move(key)
        local k = C.PieceSize(key)
        if x ~= 0 or y ~= 0 or k ~= 1 then
            out[#out + 1] = ("%s (%d, %d)"):format(key, x, y) .. (k ~= 1 and (" %d%%"):format(k * 100 + 0.5) or "")
        end
    end
    table.sort(out)
    return #out > 0 and table.concat(out, ", ") or "none"
end

local function Off()
    local out = {}
    for _, m in ipairs(ns.orderedModules or {}) do
        if not m:IsEnabled() then
            local name = m.GetStandDown and not (m.db and m.db.profile.enabled == false) and m:GetStandDown()
            out[#out + 1] = m:GetName() .. (name and " (for " .. name .. ")" or "")
        end
    end
    return #out > 0 and table.concat(out, ", ") or "none"
end

local function AddOns()
    local api, out = C_AddOns or {}, {}
    local info, loaded = api.GetAddOnInfo or GetAddOnInfo, api.IsAddOnLoaded or IsAddOnLoaded
    for i = 1, Ask(api.GetNumAddOns or GetNumAddOns) or 0 do
        local name = Ask(info, i)
        if name and name ~= Addon and Ask(loaded, i) then
            local v = Meta(name, "Version")
            out[#out + 1] = name .. (v and v ~= "" and " " .. v or "")
        end
    end
    table.sort(out)
    return #out, #out > 0 and table.concat(out, ", ") or "none"
end

local SLOW, SETTLE = { "CountTimeOver5Ms", "CountTimeOver10Ms", "CountTimeOver50Ms" }, 5
local loading, mark, waiting, since = { 0, 0, 0 }, { 0, 0, 0 }, true, nil

local function Counts()
    local prof, kinds, out = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric, {}
    for i, kind in ipairs(SLOW) do
        out[i] = prof and kinds and kinds[kind] and Ask(prof.GetAddOnMetric, Addon, kinds[kind]) or 0
    end
    return out
end

local function Settled()
    if not waiting then return end
    waiting = false
    local now = Counts()
    for i = 1, #SLOW do loading[i] = loading[i] + math.max(0, now[i] - mark[i]) end
    since = since or GetTime()
end

local world = CreateFrame("Frame")
world:RegisterEvent("PLAYER_ENTERING_WORLD")
world:RegisterEvent("PLAYER_LEAVING_WORLD")
world:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then return C_Timer.After(SETTLE, Settled) end
    if not waiting then mark, waiting = Counts(), true end
end)

local function Speed(out)
    local fps = Ask(GetFramerate) or 0
    out[#out + 1] = ("Performance: %d FPS"):format(fps + 0.5)
    local prof, kinds = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    if prof and kinds and Ask(prof.IsEnabled) then
        local function Mine(kind) return kinds[kind] and Ask(prof.GetAddOnMetric, Addon, kinds[kind]) or 0 end
        local function All(kind) return kinds[kind] and Ask(prof.GetOverallMetric, kinds[kind]) or 0 end
        local now = Mine("RecentAverageTime")
        out[#out + 1] = ("  GonkastUI: %.2f ms per frame now (%.1f%% of the frame), %.2f average, %.1f peak (loading included)"):format(now,
            now * fps / 10, Mine("SessionAverageTime"), Mine("PeakTime"))
        local all, play = Counts(), {}
        for i = 1, #SLOW do play[i] = math.max(0, (waiting and mark[i] or all[i]) - loading[i]) end
        local slow = "%d over 5 ms, %d over 10 ms, %d over 50 ms"
        out[#out + 1] = ("  Slow frames while playing (%d min): " .. slow):format(since and (GetTime() - since) / 60 or 0, play[1], play[2], play[3])
        out[#out + 1] = ("  Slow frames in loading screens and reloads: " .. slow):format(all[1] - play[1], all[2] - play[2], all[3] - play[3])
        out[#out + 1] = ("  All addons: %.2f ms per frame now, %.2f average"):format(All("RecentAverageTime"), All("SessionAverageTime"))
        local top = {}
        for _, r in ipairs(Ask(prof.GetTopKAddOnsForMetric, kinds.RecentAverageTime, 5) or {}) do
            top[#top + 1] = ("%s %.2f"):format(r.addOnName, r.metricValue)
        end
        if #top > 0 then out[#out + 1] = "  Busiest now: " .. table.concat(top, ", ") end
    end
    Ask(UpdateAddOnMemoryUsage)
    local kb = Ask(GetAddOnMemoryUsage, Addon)
    if kb then out[#out + 1] = ("  Memory: %.1f MB"):format(kb / 1024) end
end

R.Text = function()
    local p = ns.db.profile
    local cast = ns:GetModule("CastBar", true)
    local count, addons = AddOns()
    local out = {
        "What happened: ",
        "",
        "GonkastUI " .. (Meta(Addon, "Version") or "?"),
        "Game: " .. Client(),
        "Screen: " .. Screen(),
        "Character: " .. Me(),
        ("Layout: %s. Bars: %s. Skin: %s. Cast: %s"):format(C.LAYOUT_NAMES[C.Layout()] or "?", BARS[C.BarMode()] or tostring(C.BarMode()),
            C.SkinName(p.skin) or tostring(p.skin), cast and cast.db and cast.db.profile.castStyle or "?"),
        "Moved: " .. Moved(),
        "Modules off: " .. Off(),
        "",
    }
    Speed(out)
    out[#out + 1] = ""
    out[#out + 1] = ("Addons (%d): %s"):format(count, addons)
    out[#out + 1] = ""
    local list = ns.Errors.Get()
    out[#out + 1] = #list > 0 and ("Errors (%d):"):format(#list) or "Errors: none"
    for i = #list, 1, -1 do
        local e = list[i]
        out[#out + 1] = ""
        out[#out + 1] = ("%dx%s %s"):format(e.n or 1, e.old and " (before the last reload)" or "", e.message)
        if e.stack and e.stack ~= "" then out[#out + 1] = e.stack end
    end
    return (Clean(table.concat(out, "\n")):gsub("|", "||"))
end

local function Build()
    local f = Kit.Window("GonkastUIReportFrame", W, H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -14)
    head:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -14)
    head:SetHeight(40)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() f:StartMoving() end)
    head:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    local title = Kit.Text(head, 20, "title")
    title:SetPoint("LEFT", head, "LEFT", 2, 0)
    title:SetText("Report a problem")
    local how = Kit.Text(f, 13, "text")
    how:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 2, -58)
    how:SetText("Write what happened on the first line, then press Select all and Ctrl+C.")
    local where = Kit.Text(f, 13, "text")
    where:SetPoint("TOPLEFT", how, "BOTTOMLEFT", 0, -4)
    where:SetText("Paste it at " .. LINK)
    local note = Kit.Text(f, 12, "sub")
    note:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD + 2, 34)
    note:SetText("Your character and realm names are left out.")

    local box = Kit.Inset(f)
    box:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -98)
    box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 70)
    local scroll = CreateFrame("ScrollFrame", nil, box)
    scroll:SetPoint("TOPLEFT", box, "TOPLEFT", 10, -10)
    scroll:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -10, 10)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetWidth(W - PAD * 2 - 20)
    C.StyleText(edit, 12)
    C.Paint(edit, "text")
    scroll:SetScrollChild(edit)
    local function To(v)
        scroll:SetVerticalScroll(math.max(0, math.min(v, edit:GetHeight() - scroll:GetHeight())))
    end
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function() edit:SetFocus() end)
    box:EnableMouseWheel(true)
    box:SetScript("OnMouseWheel", function(_, d) To(scroll:GetVerticalScroll() - d * 40) end)
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    edit:SetScript("OnCursorChanged", function(_, _, y, _, h)
        if not edit.typing then return end
        local top, at = -y, scroll:GetVerticalScroll()
        if top < at then To(top) elseif top + h > at + scroll:GetHeight() then To(top + h - scroll:GetHeight()) end
    end)
    edit:SetScript("OnTextChanged", function(_, user) edit.typing = user end)

    local all = Kit.ActionButton(f, "Select all", true, 150)
    all:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 24)
    all:SetScript("OnClick", function()
        edit:SetFocus()
        edit:HighlightText()
        Kit.Click()
    end)
    local close = Kit.ActionButton(f, "Close", false, 120)
    close:SetPoint("RIGHT", all, "LEFT", -10, 0)
    close:SetScript("OnClick", function() f:Hide() end)
    f:SetScript("OnShow", function()
        edit.typing = false
        edit:SetText(R.Text())
        edit:SetFocus()
        edit:SetCursorPosition(#"What happened: ")
        scroll:SetVerticalScroll(0)
    end)
    f:SetScript("OnHide", function() edit:ClearFocus() end)
    f.edit, f.scroll, f.all, f.close, f.box, f.how, f.where, f.note = edit, scroll, all, close, box, how, where, note
    R.frame = f
end

R.Toggle = function()
    if not R.frame then Build() end
    R.frame:SetShown(not R.frame:IsShown())
end
