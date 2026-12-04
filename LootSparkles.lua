-- Observe native interaction targets without changing how the game selects them.
-- No third-party addon code, assets or runtime dependencies.
local _, Suite = ...
local events = CreateFrame("Frame")
local quest, herbs, ore = false, false, false
local elapsed = 0
local probe, effect
local lookup = {}
local function Public(value) return not issecretvalue or not issecretvalue(value) end
local function Read(name)
    if not C_CVar or not C_CVar.GetCVar then return end
    local ok, value = pcall(C_CVar.GetCVar, name)
    if ok and Public(value) then return value end
end
local function Records()
    JmoSuiteDB.sparkleCVars = JmoSuiteDB.sparkleCVars or {}
    return JmoSuiteDB.sparkleCVars
end
local function Write(name, value)
    local current = Read(name)
    if current == nil then return end
    local records = Records()
    local record = records[name]
    if not record then
        record = {original = current}
        records[name] = record
    end
    value = tostring(value)
    if current == value then record.applied = value; return end
    local ok = pcall(C_CVar.SetCVar, name, value)
    if ok and Read(name) == value then record.applied = value end
end
local function Restore(name)
    local record = Records()[name]
    if not record then return end
    local current = Read(name)
    -- Keep any later change made by the player or another addon.
    if current == record.applied and current ~= record.original then
        pcall(C_CVar.SetCVar, name, record.original)
        if Read(name) ~= record.original then return end
    end
    Records()[name] = nil
end
-- Migration only. These CVars were forced by the old automatic gathering path.
-- No runtime path sets them anymore: even brief pause/resume cycles change the
-- game's implicit help/harm target and can flicker NPC/object interaction icons.
local legacyNodeCVars = {"SoftTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc",
    "SoftTargetInteractOnlyInRange", "SoftTargetIconGameObject", "SoftTargetNameplateInteract"}
local function Hide() if effect then effect:Hide() end end
local function Configure()
    if InCombatLockdown() then return end
    if quest then Write("outlineModeShowLootEffectWhenDisabled", "1")
    else Restore("outlineModeShowLootEffectWhenDisabled") end
    for _, name in ipairs(legacyNodeCVars) do Restore(name) end
    if not (herbs or ore) then Hide() end
end
local function CursorKind()
    if not SetUnitCursorTexture then return end
    if not probe then probe = UIParent:CreateTexture(nil, "BACKGROUND"); probe:Hide() end
    local ok, hasCursor = pcall(SetUnitCursorTexture, probe, "softinteract", nil, true)
    if not ok or not Public(hasCursor) or not hasCursor then return end
    local texture, atlas = probe:GetTexture(), probe:GetAtlas()
    if Public(texture) and lookup[texture] then return lookup[texture][1], lookup[texture][2] end
    for _, value in ipairs({Public(texture) and texture or false, Public(atlas) and atlas or false}) do
        if type(value) == "string" then
            local name = value:lower()
            local kind = name:find("gather", 1, true) and "herb" or name:find("mine", 1, true) and "ore"
            if kind then return kind, name:find("unable", 1, true) ~= nil end
        end
    end
end
local function CreateEffect()
    effect = CreateFrame("Frame", "JmoSuiteGatheringSparkle", UIParent)
    effect:SetSize(100, 100)
    effect:SetFrameStrata("HIGH")
    effect:EnableMouse(false)
    effect:SetIgnoreParentAlpha(true)
    effect.stars = {}
    for i = 1, 9 do
        local star = effect:CreateTexture(nil, "ARTWORK")
        star:SetTexture("Interface\\Cooldown\\star4")
        star:SetBlendMode("ADD")
        effect.stars[i] = star
    end
    local clock = 0
    effect:SetScript("OnUpdate", function(self, dt)
        clock = clock + dt
        for i, star in ipairs(self.stars) do
            local phase = (clock * .6 + i / 9) % 1
            local angle = i * 2.4
            local radius = 8 + (i % 3) * 9
            star:ClearAllPoints()
            star:SetPoint("CENTER", self, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius + phase * 24)
            local size = 12 + 22 * math.sin(phase * math.pi)
            star:SetSize(size, size)
            star:SetAlpha(math.sin(phase * math.pi) * self.brightness)
        end
    end)
end
local function Update()
    if not (herbs or ore) or InCombatLockdown() then Hide(); return end
    local exists = UnitExists("softinteract")
    if not Public(exists) or not exists then Hide(); return end
    local object = UnitIsGameObject and UnitIsGameObject("softinteract")
    if not Public(object) or not object then Hide(); return end
    local kind, blocked = CursorKind()
    if not ((kind == "herb" and herbs) or (kind == "ore" and ore)) then Hide(); return end
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit("softinteract")
    -- If the game hasn't supplied a plate, there is no safe world anchor. Do not
    -- force one into existence just to draw an effect.
    if not plate or (plate.IsForbidden and plate:IsForbidden()) then Hide(); return end
    if not effect then CreateEffect() end
    effect:ClearAllPoints()
    effect:SetPoint("CENTER", plate, "CENTER", 0, 12)
    local r, g, b = .3, 1, .35
    if kind == "ore" then r, g, b = 1, .75, .2 end
    if blocked then r, g, b = .6, .6, .6 end
    for _, star in ipairs(effect.stars) do star:SetVertexColor(r, g, b) end
    local near = UnitIsInInteractRange and UnitIsInInteractRange("softinteract")
    effect.brightness = Public(near) and near and 1 or .65
    effect:Show()
end
local function RefreshPolling()
    events:SetScript("OnUpdate", (herbs or ore) and function(_, dt)
        elapsed = elapsed + dt
        if elapsed < .15 then return end
        elapsed = 0
        Update()
    end or nil)
    Configure()
    Update()
end
events:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_REGEN_DISABLED" then
        Hide()
    elseif event == "PLAYER_REGEN_ENABLED" then
        Configure()
        Update()
    elseif event == "PLAYER_ENTERING_WORLD" then
        Configure()
        Update()
    elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then Update()
    elseif event == "CVAR_UPDATE" and Public(name) and type(name) == "string" then
        name = name:lower()
        if quest and not InCombatLockdown() and (name == "graphicsquality" or name == "raidgraphicsquality" or
            name == "outlinemodeshowlooteffectwhendisabled") then
            Write("outlineModeShowLootEffectWhenDisabled", "1")
        end
    end
end)
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "CVAR_UPDATE"}) do
    events:RegisterEvent(event)
end
for _, entry in ipairs({{"GatherHerbs", "herb"}, {"Mine", "ore"}}) do
    for _, prefix in ipairs({"", "Unable"}) do
        if GetFileIDFromPath then
            local path = "Interface\\Cursor\\" .. prefix .. entry[1]
            local id = GetFileIDFromPath(path)
            if not id or id == 0 then id = GetFileIDFromPath(path .. ".blp") end
            if Public(id) and type(id) == "number" and id > 0 then lookup[id] = {entry[2], prefix ~= ""} end
        end
    end
end
Suite.RegisterFeature("questSparkles", "Quest item sparkles",
    "Keeps Blizzard's quest-item sparkle enabled after graphics changes. Disabling may require restarting WoW to remove the effect.",
    function(enabled) quest = enabled; RefreshPolling() end)
Suite.RegisterFeature("herbSparkles", "Herb sparkles",
    "Green glints on an existing herb interaction nameplate. Does not enable Interact Key, select targets or force nameplates; requires the game to provide one. Hidden in combat.",
    function(enabled) herbs = enabled; RefreshPolling() end)
Suite.RegisterFeature("oreSparkles", "Ore sparkles",
    "Gold glints on an existing ore interaction nameplate. Does not change targeting or interaction settings. No effect if the game has not provided an interaction plate. Hidden in combat.",
    function(enabled) ore = enabled; RefreshPolling() end)
