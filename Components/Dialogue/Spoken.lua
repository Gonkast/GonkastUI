local Addon, ns = ...

local Spoken = _G.Spoken
if not (type(Spoken) == "table" and Spoken.RegisterNarrator and Spoken.GetCaption and Spoken.GetNowPlaying) then return end

local M = ns:GetModule("Dialogue")
local C = ns.Canvas
local FULL, MOST, EVERY, READ = 110, 230, 0.1, 15
local STOP, BREATH = "[%.!%?]+[\"'%)%]]*$", "[,;:]$"
local ON_SCREEN = { quests = true, gossip = true, readables = true }
local BESIDE = { side = true }

local VOICE = "Interface\\AddOns\\" .. Addon .. "\\Media\\FX\\voice_"
local SIZE, GAP, REACH, IN, OUT = 30, 8, 12, 0.15, 0.3
local OFF = 0.35
local GLYPHS = { play = "play", stop = "stop", pause = "pause", replay = "replay", queue = "more", queued = "more",
    next = "next", previous = "next", close = "close", report = "report", book = "book" }

local function Backed(b)
    local disc = b:CreateTexture(nil, "BACKGROUND")
    disc:SetTexture(VOICE .. "disc.tga")
    disc:SetVertexColor(0.04, 0.04, 0.05)
    disc:SetAlpha(0.75)
    disc:SetPoint("TOPLEFT", b, "TOPLEFT", -4, 4)
    disc:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 4, -4)
    local mark = b:CreateTexture(nil, "ARTWORK")
    mark:SetPoint("CENTER")
    mark:SetSize(b:GetWidth() * 0.5, b:GetWidth() * 0.5)
    local over = false
    local function Tint()
        local c = C.Color("title")
        local on = b:IsEnabled()
        if over and on then mark:SetVertexColor(1, 1, 1) else mark:SetVertexColor(c[1], c[2], c[3]) end
        mark:SetAlpha(on and 1 or OFF)
    end
    b:HookScript("OnEnter", function() over = true Tint() end)
    b:HookScript("OnLeave", function() over = false Tint() end)
    b:HookScript("OnHide", function() over = false Tint() end)
    b:HookScript("OnEnable", Tint)
    b:HookScript("OnDisable", Tint)
    Tint()
    return function(kind)
        mark:SetTexture(VOICE .. (GLYPHS[kind] or "play") .. ".tga")
        if kind == "previous" then mark:SetTexCoord(1, 0, 0, 1) else mark:SetTexCoord(0, 1, 0, 1) end
    end
end

local attic = CreateFrame("Frame")
attic:Hide()
local dressed = setmetatable({}, { __mode = "k" })

local function KindOf(b)
    if b.SetState then return b.state or "play" end
    if b.bar then return b.bar:GetPoint(1) == "RIGHT" and "previous" or "next" end
    return b.vignette and "book" or "report"
end

local function Dress(b)
    if dressed[b] or not (b.ring and b.glyph and b.IsEnabled) then return end
    dressed[b] = true
    for _, key in ipairs({ "ring", "glyph", "bar", "vignette" }) do
        if b[key] then b[key]:SetParent(attic) end
    end
    local Draw = Backed(b)
    Draw(KindOf(b))
    if b.SetState then hooksecurefunc(b, "SetState", function(_, state) Draw(state) end) end
end

local watched = {}
local function DressWindows()
    for _, name in ipairs({ "DUIQuestFrame", "DUIBookFrame" }) do
        local window = _G[name]
        if type(window) == "table" and window.GetChildren then
            for _, child in ipairs({ window:GetChildren() }) do
                Dress(child)
                for _, b in ipairs({ child:GetChildren() }) do Dress(b) end
            end
            if not watched[name] then
                watched[name] = true
                window:HookScript("OnShow", function() C_Timer.After(0, DressWindows) end)
            end
        end
    end
end

local due
local function DressSoon()
    if due then return end
    due = true
    C_Timer.After(0, function()
        due = nil
        DressWindows()
    end)
end
for _, name in ipairs({ "CreateRoundButton", "CreateDialogueUIRow" }) do
    if Spoken[name] then hooksecurefunc(Spoken, name, DressSoon) end
end
EventUtil.ContinueOnAddOnLoaded("DialogueUI", DressSoon)

local function Ask(name)
    return Spoken[name] and Spoken[name](Spoken)
end

local controls
local function Controls()
    if controls then return end
    local box = M.npc.box
    local f = CreateFrame("Frame", nil, box)
    controls = f
    M.voiceControls = f
    f:SetHeight(SIZE)
    f:SetPoint("TOP", box, "BOTTOM", 0, -GAP)
    local list = {}
    local function Add(kind, method, shown, after)
        if not Spoken[method] then return end
        local b = CreateFrame("Button", nil, f)
        b:SetSize(SIZE, SIZE)
        b.Draw, b.wanted = Backed(b), shown
        b.Draw(kind)
        b:SetScript("OnClick", after or function() Spoken[method](Spoken) end)
        list[#list + 1] = b
        f[kind] = b
        return b
    end
    Add("previous", "Previous", function() return Ask("CanPrevious") end)
    Add("pause", "Pause", nil, function() M.PauseGuest() end)
    Add("next", "Skip", function() return (Ask("GetWaitingCount") or 0) > 0 end)
    Add("close", "StopAll", nil, function()
        M:HideGuest()
        Spoken:StopAll()
    end)
    local level, want, wait, row, held = 0, 0, EVERY, nil, nil
    local function Fade(v)
        level = v
        f:SetAlpha(v)
        for _, b in ipairs(list) do b:EnableMouse(v > 0.3) end
    end
    local function Refresh()
        local paused = Spoken:IsPaused()
        if held ~= paused then
            held = paused
            f.pause.Draw(paused and "play" or "pause")
        end
        local mask, x = 0, 0
        for i, b in ipairs(list) do if not b.wanted or b.wanted() then mask = mask + 2 ^ i end end
        if mask ~= row then
            row = mask
            for _, b in ipairs(list) do
                local on = not b.wanted or b.wanted()
                b:SetShown(on)
                if on then
                    b:ClearAllPoints()
                    b:SetPoint("LEFT", f, "LEFT", x, 0)
                    x = x + SIZE + GAP
                end
            end
            f:SetWidth(x - GAP)
        end
        local near = box:IsMouseOver(REACH, -(GAP * 2 + SIZE), -REACH, REACH) or f:IsMouseOver()
        want = M.told == "guest" and not M.testing and (paused or near) and 1 or 0
    end
    Fade(0)
    f:SetScript("OnUpdate", function(_, dt)
        wait = wait + dt
        if wait >= EVERY then
            wait = 0
            Refresh()
        end
        if level ~= want then Fade(want > level and math.min(1, level + dt / IN) or math.max(0, level - dt / OUT)) end
    end)
    f:SetScript("OnHide", function()
        want, wait = 0, EVERY
        Fade(0)
    end)
end

local clip, words, pages, at
local driver = CreateFrame("Frame")
driver:Hide()

local function Join(list, from, to)
    local text, cues = list[from].text, { { from = 1, start = list[from].start } }
    for i = from + 1, to do
        text = text .. (list[i].joined and "" or " ")
        cues[#cues + 1] = { from = #text + 1, start = list[i].start }
        text = text .. list[i].text
    end
    return text, cues
end

local function Pages(list)
    local out, from, soft, size, i = {}, 1, nil, 0, 1
    local function Close(to)
        local text, cues = Join(list, from, to)
        out[#out + 1] = { text = text, cues = cues, start = list[from].start, finish = list[to].finish }
        from, soft, size = to + 1, nil, 0
    end
    while list[i] do
        local text = list[i].text
        size = size + #text + 1
        if size > MOST and i > from then
            i = soft or i - 1
            Close(i)
        elseif size >= FULL then
            if text:find(STOP) then Close(i) elseif text:find(BREATH) then soft = i end
        end
        i = i + 1
    end
    if list[from] then Close(#list) end
    return out
end

local function Hide(soft)
    at = nil
    M:HideGuest(soft)
end

local function Paused() return Spoken:IsPaused() end

local function Look()
    if not (clip and M.npc) then return end
    local key = clip.source and clip.source.key
    if Spoken:GetNowPlaying() ~= clip or (ON_SCREEN[key] and M.PageOpen()) then return Hide() end
    if clip.textOnly and M.told == "narrator" then return end
    local caption = Spoken:GetCaption()
    if not caption or caption.clip ~= clip then return end
    if caption.words ~= words then words, pages, at = caption.words, Pages(caption.words), nil end
    if #pages == 0 then return Hide() end
    local total, length = caption.totalWeight, tonumber(clip.length)
    local goal, now = (caption.progress or 0) * total, 1
    for i, page in ipairs(pages) do if page.start <= goal then now = i end end
    local page, first = pages[now], at == nil
    local rate = length and length > 0 and total > 0 and length / total or nil
    if now == at then
        if rate then M.KeepUp(M.npc, (goal - page.start) * rate) end
        return
    end
    local seconds = math.max(0.6, rate and (page.finish - page.start) * rate or #page.text / READ)
    local present = clip.present or {}
    for _, cue in ipairs(rate and page.cues or {}) do cue.at = (cue.start - page.start) * rate end
    M:JoinGuest()
    Controls()
    local shown = M:ShowGuest({
        guest = true, cues = rate and page.cues or nil, held = Paused, first = first, shown = page.text, seconds = seconds, narrate = not (key == "quests" or key == "gossip"),
        speaker = (key == "quests" or key == "gossip") and present.header or nil,
    }, rate and (goal - page.start) * rate or 0, BESIDE)
    if shown then at = now end
end

local wait = 0
driver:SetScript("OnUpdate", function(_, dt)
    wait = wait + dt
    if wait < EVERY then return end
    wait = 0
    Look()
end)

M.PauseGuest = function()
    if Spoken:IsPaused() then Spoken:Resume() else Spoken:Pause() end
end

Spoken:RegisterNarrator(Addon, {
    addon = Addon,
    title = "GonkastUI",
    description = "Floating text beside your character, after the quest window closes. Click it to pause, point at it for more.",
    Update = function(now)
        if now == clip then return end
        clip, words, pages, at = now, nil, nil, nil
        driver:SetShown(now ~= nil)
        if now then Look() else Hide(true) end
    end,
})

local function Choose()
    local env = _G.SpokenEnv
    local player = type(env) == "table" and env.Addon
    local db = player and player.db
    local key = db and db.keys and db.keys.profile
    if not (key and player.PlayerStyle and player.SetPlayerStyle and player.ApplyProfile) then
        if Spoken.SuggestNarrator then Spoken:SuggestNarrator(Addon) end
        return
    end
    local asked = M.db.profile.voices
    if asked[key] then return end
    asked[key] = true
    if player:PlayerStyle() ~= env.Defaults.profile.Frame.Style then return end
    player:SetPlayerStyle(Addon)
    player:ApplyProfile()
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
    C_Timer.After(1, function()
        if M:IsEnabled() then pcall(Choose) end
    end)
end)
