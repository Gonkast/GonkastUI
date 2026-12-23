local Addon, ns = ...

local MAX, LINES = 5, 12
local PATH = "AddOns/" .. Addon .. "/"
local E = { list = {} }
ns.Errors = E

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return end
    return v ~= nil and tostring(v) or nil
end

local function Ours(text)
    return text and text:gsub("\\", "/"):find(PATH, 1, true) ~= nil
end

local function Short(stack)
    local out = {}
    for line in stack:gmatch("[^\n]+") do
        out[#out + 1] = line
        if #out == LINES then break end
    end
    return table.concat(out, "\n")
end
E.Short = Short

local function Keep(message, stack)
    message, stack = Plain(message), Plain(stack)
    if not message or not (Ours(message) or Ours(stack)) then return end
    for i, e in ipairs(E.list) do
        if e.message == message then
            e.n, e.old = (e.n or 1) + 1, nil
            table.insert(E.list, table.remove(E.list, i))
            return
        end
    end
    E.list[#E.list + 1] = { message = message, stack = stack and Short(stack), n = 1 }
    if #E.list > MAX then table.remove(E.list, 1) end
end
E.Keep = Keep

E.Attach = function(store, version)
    local saved = type(store.errors) == "table" and store.errors or nil
    if not saved or saved.version ~= version or type(saved.list) ~= "table" then saved = { version = version, list = {} } end
    saved.since = saved.since or time()
    E.since = saved.since
    for _, e in ipairs(saved.list) do e.old = true end
    for _, e in ipairs(E.list) do saved.list[#saved.list + 1] = e end
    while #saved.list > MAX do table.remove(saved.list, 1) end
    store.errors, E.list = saved, saved.list
end

E.Get = function()
    local grab = _G.BugGrabber
    local db = type(grab) == "table" and type(grab.GetDB) == "function" and grab:GetDB()
    if type(db) ~= "table" then return E.list end
    local now, out = grab.GetSessionId and grab:GetSessionId(), {}
    for i = #db, 1, -1 do
        local e = db[i]
        local message, stack = Plain(e.message), Plain(e.stack)
        local past = E.since and type(e.time) == "number" and e.time < E.since
        if message and not past and (Ours(message) or Ours(stack) or message:find("'" .. Addon .. "'", 1, true)) then
            table.insert(out, 1, { message = message, stack = stack and Short(stack), n = e.counter, old = e.session ~= now })
            if #out == MAX then break end
        end
    end
    return out
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_ACTION_BLOCKED")
events:RegisterEvent("ADDON_ACTION_FORBIDDEN")
if C_ScriptErrors then
    pcall(events.RegisterEvent, events, "SCRIPT_ERROR")
elseif seterrorhandler and geterrorhandler then
    local before = geterrorhandler()
    seterrorhandler(function(message)
        pcall(function() Keep(message, debugstack(4)) end)
        return before(message)
    end)
end
events:SetScript("OnEvent", function(_, event, a, b, c)
    if event == "SCRIPT_ERROR" then return Keep(b, c) end
    if a == Addon then Keep(PATH .. " " .. event .. ": " .. (Plain(b) or "?")) end
end)
