local _, ns = ...

local M = ns:GetModule("Dialogue")
local API = ns.API
local TALES = ns.BirdyTales

local EVERY = { often = 180, normal = 420, rare = 900 }
local ARRIVE, AGAIN, STORY, MENU_ROWS = 20, 5, 3, 5
local BUSY = { "BirdyMenu", "BirdyAsk", "BirdySkyGuardEsc", "BirdyOnboarding", "GossipFrame", "QuestFrame", "MerchantFrame", "BankFrame", "MailFrame",
    "LootFrame", "GonkastUILootRow", "GonkastUIRadial", "DUIQuestFrame", "WorldMapFrame" }

local function Shown(name)
    local f = _G[name]
    return f and f.IsShown and f:IsShown() and true or false
end

local function Place()
    if IsInInstance() then return "i" .. tostring((select(8, GetInstanceInfo()))) end
    if UnitOnTaxi("player") then return "taxi" end
    local id = C_Map.GetBestMapForUnit("player")
    for _ = 1, 5 do
        local info = id and C_Map.GetMapInfo(id)
        if not info or not info.mapType or info.mapType <= 3 or not info.parentMapID or info.parentMapID == 0 then break end
        id = info.parentMapID
    end
    return id
end

local function HasZone(place)
    return type(place) == "string" or (place and place ~= 1414 and place ~= 1415 and place ~= 947) or false
end

local function Told(self)
    local c = self.db.char
    c.told = c.told or {}
    return c.told
end

local function Fresh(self, key, list, first)
    local told = Told(self)
    for i = first, #list do
        if not told[key .. ":" .. i] then return list[i], key .. ":" .. i end
    end
end

local function NpcID(unit)
    local guid = UnitExists(unit) and UnitGUID(unit)
    if not API.IsSafeString(guid) then return end
    local kind, _, _, _, _, id = strsplit("-", guid)
    return kind == "Creature" and tonumber(id) or nil
end

local function NpcTale(self, unit)
    local id = NpcID(unit)
    local npc = id and TALES.npcs[id]
    if npc then return Fresh(self, "n" .. id, npc, 3) end
end

local function Near(self)
    local text, key = NpcTale(self, "target")
    if not text then text, key = NpcTale(self, "mouseover") end
    if text or not (C_NamePlate and C_NamePlate.GetNamePlates) then return text, key end
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local unit = plate.namePlateUnitToken
        if unit then
            text, key = NpcTale(self, unit)
            if text then return text, key end
        end
    end
end

local people = {}
for id, npc in pairs(TALES.npcs) do
    if npc[2] then
        people[npc[2]] = people[npc[2]] or {}
        table.insert(people[npc[2]], id)
    end
end
for _, list in pairs(people) do table.sort(list) end

local function OfPlace(self, place)
    local own
    if type(place) == "string" then
        own = place ~= "taxi" and TALES.instances[tonumber(place:sub(2))]
    else
        own = TALES.zones[place]
    end
    if own then
        local text, key = Fresh(self, "p" .. tostring(place), own, 1)
        if text then return text, key end
    end
    for _, id in ipairs(people[place] or {}) do
        local text, key = Fresh(self, "n" .. id, TALES.npcs[id], 3)
        if text then return text, key end
    end
end

local everyone = {}
for id in pairs(TALES.npcs) do everyone[#everyone + 1] = id end
table.sort(everyone)

local function Elsewhere(self)
    for _, id in ipairs(everyone) do
        local text, key = Fresh(self, "n" .. id, TALES.npcs[id], 3)
        if text then return text, key end
    end
end

local function Spent(self)
    local c = self.db.char
    c.spent = c.spent or {}
    return c.spent
end

local function AskBirdy(self, place)
    local menu, bub = _G.BirdyMenu, _G.BirdyBubble
    if not (menu and self.birdClick) then return false end
    if not pcall(self.birdClick, _G.BirdyPerch, "RightButton") or not menu:IsShown() then return false end
    local rows = {}
    for _, row in ipairs({ menu:GetChildren() }) do
        if row:GetObjectType() == "Button" and row:IsShown() and row.action then rows[#rows + 1] = row end
    end
    if #rows ~= MENU_ROWS then menu:Hide() return false end
    rows[STORY]:Click()
    if menu:IsShown() then menu:Hide() return false end
    if not bub:IsShown() then return false end
    if bub.info and bub.info.key == "lore_done" then bub:Hide() return false end
    Spent(self)[place] = nil
    return true
end

local function Speak(self, text, key)
    Told(self)[key] = true
    if _G.BirdyBubble:IsShown() then _G.BirdyBubble:Hide() end
    self:SayBirdy(text)
end

M.TellStory = function(self)
    local place = Place() or self.place
    if self.offered then (self:BirdyIcon()):Hide() end
    self.offered, self.wait = false, EVERY[self.db.profile.stories]
    local text, key = Near(self)
    if text then Speak(self, text, key) return true end
    self.turn2 = not self.turn2
    text, key = OfPlace(self, place)
    if text and self.turn2 then Speak(self, text, key) return true end
    if place and not self.dry[place] then
        if AskBirdy(self, place) then return true end
        self.dry[place], Spent(self)[place] = true, true
    end
    if text then Speak(self, text, key) return true end
    return false
end

local function HasMore(self)
    if Near(self) then return true end
    local place = self.place
    if not place then return false end
    return OfPlace(self, place) ~= nil or (HasZone(place) and not self.dry[place] and not Spent(self)[place])
end

local function Ready(self)
    if self.testing or InCombatLockdown() or not Shown("BirdyPerch") or Shown("BirdyBubble") or self.birdy:IsShown() then return false end
    local db = _G.BirdyDB
    if db and API.IsSafeNumber(db.muteUntil) and time() < db.muteUntil then return false end
    for _, name in ipairs(BUSY) do if Shown(name) then return false end end
    return true
end

local function Second(self)
    local every = EVERY[self.db.profile.stories]
    if not (every and self:IsEnabled()) then
        if self.offered then (self:BirdyIcon()):Hide() end
        self.offered = false
        return
    end
    if not Ready(self) then return end
    local place = Place()
    if place ~= self.place then
        self.place = place
        self.wait = math.min(self.wait or every, ARRIVE)
    end
    if not self.offered then
        self.wait = math.min(self.wait or ARRIVE, every) - 1
        if self.wait > 0 then return end
        if not HasMore(self) then self.wait = AGAIN return end
        self.offered = true
    end
    local db = _G.BirdyDB
    if db and db.autoRead then self:TellStory() return end
    local icon, away = self:BirdyIcon()
    if icon and not away and not icon:IsShown() then icon:Show() end
end

M.BirdyIcon = function()
    local fader = ns:GetModule("Fader", true)
    if fader and fader.BirdIcon then return fader.BirdIcon() end
end

M.SetStories = function(self, v)
    self.db.profile.stories = v
    if self.offered then (self:BirdyIcon()):Hide() end
    self.offered, self.wait = false, nil
end

M.StartStories = function(self)
    local perch, icon = _G.BirdyPerch, (self:BirdyIcon())
    if not (self.birdy and perch and icon) then return end
    self.dry, self.offered = {}, false
    self.birdClick = perch:GetScript("OnClick")
    local dropped = 0
    perch:HookScript("OnDragStop", function() dropped = GetTime() end)
    perch:SetScript("OnClick", function(f, button, ...)
        if button == "LeftButton" and EVERY[self.db.profile.stories] and not self.testing and GetTime() - dropped > 0.3
            and self:TellStory() then return end
        if self.birdClick then self.birdClick(f, button, ...) end
    end)
    icon:HookScript("OnClick", function(_, button)
        if button ~= "LeftButton" or self.testing or Shown("BirdyBubble") then return end
        icon:Hide()
        if self:TellStory() then return end
        local text, key = Elsewhere(self)
        if text then Speak(self, text, key) elseif self.birdClick then self.birdClick(perch, "LeftButton") end
    end)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_TARGET_CHANGED")
    ev:SetScript("OnEvent", function()
        if EVERY[self.db.profile.stories] and not self.offered and not InCombatLockdown() and NpcTale(self, "target") then self.wait = 1 end
    end)
    C_Timer.NewTicker(1, function() Second(self) end)
end
