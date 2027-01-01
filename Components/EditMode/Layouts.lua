local _, ns = ...

local M = ns:GetModule("EditMode")
local C, Kit = ns.Canvas, M.Kit

local KINDS = { "moves", "sizes", "opacity", "seen", "loose", "rebased", "inherited" }
local SHORT = { moves = "m", sizes = "s", opacity = "o", seen = "v", loose = "l", rebased = "r", inherited = "i", shapes = "h" }
local STATE = { "moves", "sizes", "opacity", "seen", "loose", "rebased", "inherited", "mine", "mineOn", "mineOff", "layout", "layoutBars", "barMode" }
local MOST, NAME_LEN, MARK = 4, 24, "GKUI:"
M.MOST_MINE = MOST

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end

local function Profile() return ns.db.profile end
local function Shapes(create)
    local ab = ns:GetModule("ActionBars", true)
    local p = ab and ab.db and ab.db.profile
    if not p then return end
    if create then p.shapes = p.shapes or {} end
    return p.shapes, p
end

local function Live(base)
    local p, set = Profile(), {}
    for _, kind in ipairs(KINDS) do set[kind] = Copy(p[kind] and p[kind][base]) end
    local shapes = Shapes()
    set.shapes, set.bar = Copy(shapes and shapes[base]), C.LayoutBar(base)
    return set
end

local function Put(base, set)
    local p = Profile()
    for _, kind in ipairs(KINDS) do
        if set[kind] then
            p[kind] = p[kind] or {}
            p[kind][base] = Copy(set[kind])
        elseif p[kind] then
            p[kind][base] = nil
        end
    end
    local shapes = Shapes(set.shapes ~= nil)
    if shapes then shapes[base] = Copy(set.shapes) end
    C.SetLayoutBar(base, set.bar)
end

local function Apply()
    if Kit.Bars() then Kit.Bars():ApplyShapes() end
    C.ApplyMoves()
    ns.Seen.Refresh()
end

M.State = function()
    local p, out = Profile(), {}
    for _, field in ipairs(STATE) do out[field] = Copy(rawget(p, field)) end
    out.shapes = Copy((Shapes()))
    return out
end

M.Load = function(state)
    local p = Profile()
    for _, field in ipairs(STATE) do p[field] = Copy(state[field]) end
    local _, own = Shapes()
    if own then own.shapes = Copy(state.shapes) end
    Apply()
end

local function On(base)
    local p = Profile()
    return p.mineOn and p.mineOn[base]
end

M.Mine = function()
    local list = {}
    for id, it in pairs(Profile().mine or {}) do list[#list + 1] = { id = id, name = it.name, base = it.base } end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

M.Now = function()
    local base = C.Layout()
    local id = On(base)
    local it = id and Profile().mine and Profile().mine[id]
    return it and id or base, it and it.name or C.LAYOUT_NAMES[base], base, it ~= nil
end

local function Busy(t)
    for _, v in pairs(t or {}) do
        if type(v) ~= "table" or next(v) ~= nil then return true end
    end
    return false
end
local function Touched(set)
    for _, kind in ipairs(C.PIECE_KINDS) do
        if Busy(set[kind]) then return true end
    end
    return Busy(set.shapes)
end
M.Changed = function(base)
    local p = Profile()
    if On(base) then return Touched(p.mineOff and p.mineOff[base] or {}) end
    return Touched(Live(base))
end

M.Pending = function() return C.Layout() ~= C.Drawn() or C.BarMode() ~= C.DrawnBar() end

local function Leave(base)
    local p, on = Profile(), On(base)
    if on and p.mine[on] then
        p.mine[on].set = Live(base)
    elseif not on then
        p.mineOff = p.mineOff or {}
        p.mineOff[base] = Live(base)
    end
end

M.Use = function(id)
    local p = Profile()
    local mine = p.mine and p.mine[id]
    local base = mine and mine.base or id
    local to = mine and id or nil
    if On(base) ~= to then
        Leave(base)
        p.mineOn = p.mineOn or {}
        p.mineOn[base] = to
        if to then
            Put(base, mine.set or {})
            mine.set = nil
        else
            Put(base, p.mineOff and p.mineOff[base] or {})
            if p.mineOff then p.mineOff[base] = nil end
        end
    end
    C.UseLayout(base)
    Apply()
end

local function Free()
    local mine = Profile().mine or {}
    for i = 1, MOST do
        if not mine["u" .. i] then return "u" .. i end
    end
end

local function NewName(base)
    local taken, n = {}, 1
    for _, it in ipairs(M.Mine()) do taken[it.name] = true end
    local name = "My " .. C.LAYOUT_NAMES[base]
    while taken[n == 1 and name or name .. " " .. n] do n = n + 1 end
    return n == 1 and name or name .. " " .. n
end

M.Keep = function()
    local id, base, p = Free(), C.Layout(), Profile()
    if not id then return end
    local name = NewName(base)
    Leave(base)
    p.mine, p.mineOn = p.mine or {}, p.mineOn or {}
    p.mine[id] = { name = name, base = base }
    p.mineOn[base] = id
    return name
end

M.Remove = function()
    local id, name, base, own = M.Now()
    if not own then return end
    local p = Profile()
    p.mine[id], p.mineOn[base] = nil, nil
    Put(base, p.mineOff and p.mineOff[base] or {})
    if p.mineOff then p.mineOff[base] = nil end
    Apply()
    return name
end

local CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALUE = {}
for i = 1, 64 do VALUE[CHARS:byte(i)] = i - 1 end

local function Pack(s)
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = s:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        for j = 0, 3 do
            local at = math.floor(n / 64 ^ (3 - j)) % 64 + 1
            out[#out + 1] = (j == 2 and not b or j == 3 and not c) and "=" or CHARS:sub(at, at)
        end
    end
    return table.concat(out)
end

local function Unpack(s)
    local out, n, have = {}, 0, 0
    for i = 1, #s do
        local v = VALUE[s:byte(i)]
        if v then
            n, have = n * 64 + v, have + 6
            if have >= 8 then
                have = have - 8
                local top = math.floor(n / 2 ^ have)
                out[#out + 1] = string.char(top % 256)
                n = n - top * 2 ^ have
            end
        end
    end
    return table.concat(out)
end

local function Word(v)
    if v == true then return "+" elseif v == false then return "-" end
    return type(v) == "number" and ("%.4g"):format(v) or tostring(v)
end
local function Value(s)
    if s == "+" then return true elseif s == "-" then return false end
    return tonumber(s) or s
end

local FIELDS = { "on", "n", "lines", "tall", "gap" }
M.Code = function()
    local _, name, base = M.Now()
    local set = Live(base)
    local out = { "1", base, set.bar or "", (name:gsub("[|;]", " ")) }
    for _, kind in ipairs(KINDS) do
        for key, v in pairs(set[kind] or {}) do
            local words = {}
            for i, w in ipairs(type(v) == "table" and v or { v }) do words[i] = Word(w) end
            if #words > 0 then out[#out + 1] = SHORT[kind] .. ";" .. key .. ";" .. table.concat(words, ",") end
        end
    end
    for key, own in pairs(set.shapes or {}) do
        for _, field in ipairs(FIELDS) do
            if own[field] ~= nil then out[#out + 1] = ("h;%s;%s,%s"):format(key, field, Word(own[field])) end
        end
    end
    return MARK .. Pack(table.concat(out, "|"))
end

local LONG = {}
for kind, s in pairs(SHORT) do LONG[s] = kind end
local POINTS = { LOCAL = true, CENTER = true, TOP = true, BOTTOM = true, LEFT = true, RIGHT = true,
    TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true }
local BARS = { paged = true, stacked = true, dynamic = true }
local SEEN = {}
for _, v in ipairs(C.SEEN) do SEEN[v] = true end
local function Num(v, low, high) return type(v) == "number" and v >= low and v <= high end
local FAR = 4000
local GOOD = {
    moves = function(v) return Num(v[1], -FAR, FAR) and Num(v[2], -FAR, FAR) and { v[1], v[2] } end,
    sizes = function(v)
        return Num(v[1], 0.5, 2) and POINTS[v[2]] and Num(v[3], -FAR, FAR) and Num(v[4], -FAR, FAR) and { v[1], v[2], v[3], v[4] }
    end,
    opacity = function(v) return Num(v[1], 20, 100) and v[1] end,
    seen = function(v) return SEEN[v[1]] and v[1] end,
    loose = function(v) return v[1] == true end,
    rebased = function(v) return v[1] == true end,
    inherited = function(v) return v[1] == true end,
}
local SHAPE = { on = "boolean", tall = "boolean", n = "number", lines = "number", gap = "number" }

M.Read = function(text)
    local body = type(text) == "string" and text:gsub("%s", ""):match("^" .. MARK .. "([%w%+/=]+)$")
    if not body then return end
    local parts = {}
    for part in (Unpack(body) .. "|"):gmatch("([^|]*)|") do parts[#parts + 1] = part end
    local base, bar, name = parts[2], parts[3], parts[4]
    if parts[1] ~= "1" or not C.LAYOUT_NAMES[base] then return end
    name = (name or ""):gsub("[%c]", ""):sub(1, NAME_LEN):gsub("[\192-\255][\128-\191]*$", function(c)
        local need = c:byte() >= 240 and 4 or c:byte() >= 224 and 3 or 2
        return #c < need and "" or c
    end)
    local set = { bar = BARS[bar] and bar or nil }
    for i = 5, #parts do
        local s, key, words = parts[i]:match("^(%a);(%w+);(.+)$")
        local kind = LONG[s]
        if kind and (C.PIECES[key] or key == "rows" or kind == "inherited") then
            local v = {}
            for w in words:gmatch("[^,]+") do v[#v + 1] = Value(w) end
            if kind == "shapes" then
                if SHAPE[v[1]] == type(v[2]) then
                    set.shapes = set.shapes or {}
                    set.shapes[key] = set.shapes[key] or {}
                    set.shapes[key][v[1]] = v[2]
                end
            else
                local good = GOOD[kind](v)
                if good then
                    set[kind] = set[kind] or {}
                    set[kind][key] = good
                end
            end
        end
    end
    return { name = name ~= "" and name or nil, base = base, set = set }
end

M.Paste = function(text)
    local it = M.Read(text)
    if not it then return nil, "text" end
    local id, p = Free(), Profile()
    if not id then return nil, "full" end
    p.mine = p.mine or {}
    p.mine[id] = { name = it.name or NewName(it.base), base = it.base, set = it.set }
    M.Use(id)
    return p.mine[id].name
end
