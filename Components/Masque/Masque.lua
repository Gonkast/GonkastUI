local addonName, ns = ...

local M = ns:NewModule("Masque")
M.label = "Masque skin"
M.defaults = { profile = {} }

local C = ns.Canvas
local NAME = "GonkastUI"
local BUTTON, FRAME = 36, 38
local FRAME_KEY, SHADE_KEY, GLOW_KEY = "skin/04_square_frame", "skin/04_square_frame_innershadow", "skin/action_glow"
local HILIGHT, FLASH = [[Interface\Buttons\CheckButtonHilight]], [[Interface\Buttons\UI-QuickslotRed]]
local CROP = { 0.08, 0.92, 0.08, 0.92 }

local function Add(base, more)
    for k, v in pairs(more or {}) do base[k] = v end
    return base
end

local function Art(key, w, h, more)
    local path, l, r, t, b = C.Texture(key)
    return Add({ Texture = path, TexCoords = { l, r, t, b }, Width = w, Height = h }, more)
end

local function Skin()
    local _, _, _, _, _, info = C.Texture(FRAME_KEY)
    local r = info.rect
    local w, h = r.w * FRAME, r.h * FRAME
    local x, y = (r.x + r.w / 2 - 0.5) * FRAME, (0.5 - r.y - r.h / 2) * FRAME
    local k = w / BUTTON
    local function In(more) return Add({ Width = w, Height = h, OffsetX = x, OffsetY = y }, more) end
    local function At(size, more) return Add({ Width = size * k, Height = size * k, OffsetX = x, OffsetY = y }, more) end
    local function Glow(alpha) return Art(GLOW_KEY, w, h, { OffsetX = x, OffsetY = y, BlendMode = "ADD", Color = { 1, 1, 1, alpha } }) end
    return {
        API_VERSION = 120001,
        Shape = "Square",
        Author = "Gonkast",
        Description = "The frames of GonkastUI, in the art you chose there.",
        Version = C_AddOns.GetAddOnMetadata(addonName, "Version"),
        Websites = { "https://github.com/Gonkast/GonkastUI" },
        Backdrop = In({ UseColor = true, Color = { 0.06, 0.06, 0.06, 0.9 } }),
        Icon = In({ TexCoords = CROP }),
        Shadow = Art(SHADE_KEY, FRAME, FRAME),
        Normal = Art(FRAME_KEY, FRAME, FRAME),
        Disabled = { Hide = true },
        Gloss = { Hide = true },
        Pushed = Glow(0.55),
        Highlight = Glow(0.30),
        Checked = At(BUTTON, { Texture = HILIGHT, BlendMode = "ADD" }),
        SlotHighlight = At(BUTTON, { Texture = HILIGHT, BlendMode = "ADD" }),
        Flash = In({ Texture = FLASH }),
        Border = At(62, { Texture = [[Interface\Buttons\UI-ActionButton-Border]], BlendMode = "ADD" }),
        DebuffBorder = At(38, { Texture = [[Interface\Buttons\UI-Debuff-Overlays]], TexCoords = { 0.296875, 0.5703125, 0, 0.515625 } }),
        EnchantBorder = At(38, { Texture = [[Interface\Buttons\UI-TempEnchant-Border]] }),
        IconBorder = In({ Texture = [[Interface\Common\WhiteIconFrame]], RelicTexture = [[Interface\Artifacts\RelicIconFrame]] }),
        NewAction = At(44, { Atlas = "Bags-NewItem", BlendMode = "ADD" }),
        SpellHighlight = At(44, { Atlas = "Bags-NewItem", BlendMode = "ADD" }),
        IconOverlay = In({ Atlas = "AzeriteIconFrame" }),
        IconOverlay2 = In({ Atlas = "ConduitIconFrame-Corners" }),
        NewItem = At(37, { Atlas = "Bags-Glow-White", BlendMode = "ADD" }),
        QuestBorder = In({ Border = [[Interface\ContainerFrame\UI-Icon-QuestBang]], Texture = [[Interface\ContainerFrame\UI-Icon-QuestBorder]] }),
        ContextOverlay = In({ UseColor = true, Color = { 0, 0, 0, 0.8 } }),
        SearchOverlay = In({ UseColor = true, Color = { 0, 0, 0, 0.8 } }),
        Name = { Width = w, Height = 0, OffsetY = 1 },
        Count = { OffsetX = 1, OffsetY = 0 },
        HotKey = { Width = w, Height = 0, OffsetX = 1, OffsetY = -1 },
        Duration = { Width = FRAME, Height = 0, OffsetY = -(FRAME - h) / 2 },
        AutoCast_Frame = At(37, { Classic = At(34) }),
        AutoCast_Shine = At(49, { Atlas = "UI-HUD-ActionBar-PetAutoCast-Ants" }),
        AutoCast_Mask = At(30, { Atlas = "UI-HUD-ActionBar-PetAutoCast-Mask" }),
        AutoCast_Corners = At(45, { Atlas = "UI-HUD-ActionBar-PetAutoCast-Corners",
            Classic = At(58, { Texture = [[Interface\Buttons\UI-AutoCastableOverlay]] }) }),
        Cooldown = In({ Color = { 0, 0, 0, 0.8 } }),
        ChargeCooldown = "Cooldown",
        CooldownLoC = "Cooldown",
        SpellAlert = { Width = 45 * k, Height = 45 * k, AltGlow = At(52.3), Classic = At(36), Modern = At(36), ["Modern-Lite"] = At(37) },
        AssistedCombatHighlight = { Width = 52.3 * k, Height = 52.3 * k },
    }
end

local function Give()
    local msq = LibStub("Masque", true)
    if not (msq and msq.AddSkin) then return false end
    msq:AddSkin(NAME, Skin())
    return true
end

M.PostInitialize = function()
    if Give() then return end
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(self, _, name)
        if name == "Masque" and Give() then self:UnregisterAllEvents() end
    end)
end
