local _, ns = ...

local M = ns:GetModule("Dialogue")
local C = ns.Canvas
local RISE, FALL = 0.12, 0.45
local SOLID = "|[THAK]"
local STOP, BREATH, AHEAD = 9, 5, 4
local DRIFT = 0.25
local RED = { 1, 0.36, 0.3 }
local LONG, PIECE = 18, 4
local CODES = { "|c%x%x%x%x%x%x%x%x.-|r", "|H.-|h.-|h", "|T.-|t", "|A.-|a", "|K.-|k", "|n" }

local function Guarded(text)
    local list = {}
    if not text:find("|", 1, true) then return list end
    for _, pattern in ipairs(CODES) do
        local from = 1
        while true do
            local s, e = text:find(pattern, from)
            if not s then break end
            list[#list + 1] = { s, e }
            from = e + 1
        end
    end
    return list
end

local function Free(list, s, e)
    for _, g in ipairs(list) do
        if s <= g[2] and e >= g[1] then return false end
    end
    return true
end

local function Weight(word)
    local last = word:match("([%.!%?:;,])[\"'%)%]]*$")
    return strlenutf8(word) + 1 + (last and (last == "," and BREATH or STOP) or 0)
end

local function Words(text)
    local out, guarded, from = {}, Guarded(text), 1
    local function Add(s, e)
        if Free(guarded, s, e) then out[#out + 1] = { from = s, to = e, size = Weight(text:sub(s, e)) } end
    end
    while true do
        local s, e = text:find("%S+", from)
        if not s then return out end
        local word = text:sub(s, e)
        if #word > LONG and word:find("[\227-\233]") then
            local at, count, first = s, 0, s
            for char in word:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
                at, count = at + #char, count + 1
                if count == PIECE then
                    Add(first, at - 1)
                    first, count = at, 0
                end
            end
            if first <= e then Add(first, e) end
        else
            Add(s, e)
        end
        from = e + 1
    end
end

local function Time(words, seconds, cues, skip)
    if cues and cues[1] then
        local c = 1
        for _, w in ipairs(words) do
            while cues[c + 1] and cues[c + 1].from + skip <= w.from do c = c + 1 end
            w.at = cues[c].at
        end
        return
    end
    local total, sum = 0, 0
    for _, w in ipairs(words) do total = total + w.size end
    for _, w in ipairs(words) do
        w.at = sum / total * seconds
        sum = sum + w.size
    end
end

local function Width(ruler, text)
    ruler:SetText(text)
    return (ruler.GetUnboundedStringWidth or ruler.GetStringWidth)(ruler)
end

local function Ruler(f)
    if not f.ruler then
        f.ruler = f.box:CreateFontString(nil, "OVERLAY")
        f.ruler:Hide()
    end
    f.ruler:SetFont(f.text:GetFont())
    return f.ruler
end

local function Lines(f, text)
    if text:find(SOLID) then return end
    local ruler, most, lines, from = Ruler(f), f.text:GetWidth() - 1, {}, 1
    while from <= #text + 1 do
        local stop = text:find("\n", from, true) or #text + 1
        local line = { from = from, to = from - 1, w = 0 }
        lines[#lines + 1] = line
        local at = from
        while true do
            local s, e = text:find("%S+", at)
            if not s or s >= stop then break end
            local w = Width(ruler, text:sub(line.from, e))
            if w > most and line.to >= line.from then
                text = text:sub(1, s - 2) .. "\n" .. text:sub(s)
                line = { from = s }
                lines[#lines + 1] = line
                w = Width(ruler, text:sub(s, e))
            end
            if w > most then return end
            line.to, line.w, at = e, w, e + 1
        end
        from = stop + 1
    end
    return text, lines
end

M.Follow = function(f, text, o)
    M.Dim(f)
    if M.db.profile.follow == false or not (o.seconds and o.seconds > 0) then return text end
    text = text:gsub("|n", "\n")
    local broken, lines = Lines(f, text)
    local words = broken and Words(broken)
    if not (words and words[1]) then return text end
    Time(words, o.seconds, o.cues, o.skip or 0)
    f.read = { text = broken, lines = lines, words = words, seconds = o.seconds, t = o.at or 0, held = o.held, on = {} }
    return broken
end

M.KeepUp = function(f, t)
    local r = f.read
    if r and math.abs(r.t - t) > DRIFT then r.t = t end
end

M.Dim = function(f)
    f.read = nil
    for _, l in ipairs(f.lights or {}) do
        l.word = nil
        l:Hide()
    end
end

local function Smooth(v) return v * v * (3 - 2 * v) end

local function Light(f)
    f.lights = f.lights or {}
    for _, l in ipairs(f.lights) do
        if not l.word then return l end
    end
    local l = f.box:CreateFontString(nil, "OVERLAY")
    if l.SetDrawLayer then l:SetDrawLayer("OVERLAY", 2) end
    f.lights[#f.lights + 1] = l
    return l
end

local function Sit(l, fs, side)
    l.side = side
    l:ClearAllPoints()
    if side == "LEFT" then
        l:SetPoint("TOPLEFT", fs, "TOPLEFT", l.along, l.down)
    else
        l:SetPoint("TOPLEFT", fs, "TOP", l.along - l.row / 2, l.down)
    end
end

local function Turn(f, r, i)
    local w, n = r.words[i], nil
    for k, line in ipairs(r.lines) do
        if w.from >= line.from and w.to <= line.to then n = k break end
    end
    if not n then return end
    local line, l, fs = r.lines[n], Light(f), f.text
    C.StyleText(l, f.size)
    l:SetFont(fs:GetFont())
    l:SetTextColor(RED[1], RED[2], RED[3])
    local word = r.text:sub(w.from, w.to)
    local x = Width(f.ruler, r.text:sub(line.from, w.to)) - Width(f.ruler, word)
    local step = (fs:GetStringHeight() + f.spacing) / #r.lines
    l:SetText(word)
    l.along, l.down, l.row = x, -(n - 1) * step, line.w
    Sit(l, fs, fs:GetJustifyH())
    l:SetAlpha(0)
    l:Show()
    l.word = i
    return l
end

local function At(r)
    if r.t >= r.seconds then return end
    local words, i = r.words, r.now or 1
    while words[i + 1] and words[i + 1].at <= r.t do i = i + 1 end
    while i > 1 and words[i].at > r.t do i = i - 1 end
    return words[i].at <= r.t and i or nil
end

M.ReadOn = function(f, dt)
    local r = f.read
    if not f.leaving and not (r.held and r.held()) then r.t = r.t + dt end
    local now = At(r)
    if now and now ~= r.now then
        r.now = now
        r.reach = strlenutf8((r.text:sub(1, r.words[now].to):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) + AHEAD
    end
    if now and (not f.typing or f.seen >= r.reach - AHEAD) and not r.on[now] then
        local l = Turn(f, r, now)
        if l then r.on[now] = { l = l, v = 0 } end
    end
    local side = f.text:GetJustifyH()
    local fade = f.typing and f.leaving and f.v or 1
    for i, on in pairs(r.on) do
        on.v = i == now and math.min(1, on.v + dt / RISE) or on.v - dt / FALL
        if on.v > 0 then
            if on.l.side ~= side then Sit(on.l, f.text, side) end
            on.l:SetAlpha(Smooth(on.v) * fade)
        else
            on.l.word = nil
            on.l:Hide()
            r.on[i] = nil
        end
    end
    if not now and r.t >= r.seconds and not next(r.on) then f.read = nil end
end
