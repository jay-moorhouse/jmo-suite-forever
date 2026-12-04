local addonName, Suite = ...
local features = {}
local initialized = false
local starting = false
local nameplateFeatures = {partyClassIcons=true, halfWidthFriendlyPlates=true, partyTargets=true,
    nameplateDR=true, herbSparkles=true, oreSparkles=true}
function Suite.NameplatesEnabled()
    return not JmoSuiteDB or JmoSuiteDB.nameplateModifications ~= false
end
function Suite.IsNameplateFeature(key) return nameplateFeatures[key] == true end
local function EffectiveEnabled(feature)
    return JmoSuiteDB[feature.key] and (not nameplateFeatures[feature.key] or Suite.NameplatesEnabled())
end

-- IsForbidden alone does not cover combat protection or secret security flags.
-- Script handlers on Blizzard frames must never be assigned by this suite.
function Suite.CanChangeRegion(region)
    local kind = type(region)
    if kind ~= "table" and kind ~= "userdata" then return false end
    if region.IsForbidden and region:IsForbidden() then return false end
    if region.CanChangeProtectedState then
        local allowed = region:CanChangeProtectedState()
        return (not issecretvalue or not issecretvalue(allowed)) and allowed == true
    end
    if InCombatLockdown() and region.IsProtected then
        local protected = region:IsProtected()
        if issecretvalue and issecretvalue(protected) then return false end
        if protected then return false end
    end
    return true
end

local openOptions
local optionsEvents = CreateFrame("Frame")
optionsEvents:SetScript("OnEvent", function(self)
    if InCombatLockdown() then return end
    self:UnregisterAllEvents()
    if openOptions then openOptions() end
end)

function Suite.OpenOptions()
    if not openOptions then return end
    if InCombatLockdown() then
        optionsEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
        print("Jmo Suite: settings will open after combat.")
        return
    end
    openOptions()
end
function Suite.CloseOptions()
    if InCombatLockdown() or not HideUIPanel then return end
    for _, name in ipairs({"SettingsPanel", "InterfaceOptionsFrame"}) do
        local frame = _G[name]
        if frame and frame.IsShown and frame:IsShown() then HideUIPanel(frame) end
    end
end

function Suite.RegisterFeature(key, label, description, setEnabled, defaultEnabled)
    features[#features + 1] = {
        key = key, label = label, description = description, setEnabled = setEnabled,
        defaultEnabled = defaultEnabled ~= false,
    }
end

local function SetEnabled(feature, enabled)
    enabled = not not enabled
    JmoSuiteDB[feature.key] = enabled
    feature.setEnabled(EffectiveEnabled(feature))
    if Suite.RefreshOptions then Suite.RefreshOptions() end
end
Suite.RegisterFeature("nameplateModifications", "Nameplate modifications", "Master switch for all Jmo nameplate changes.", function()
    if not initialized or starting then return end
    for _, feature in ipairs(features) do
        if nameplateFeatures[feature.key] then feature.setEnabled(EffectiveEnabled(feature)) end
    end
    if Suite.RefreshNameplateBorders then Suite.RefreshNameplateBorders() end
    if Suite.RefreshNameplateOpacity then Suite.RefreshNameplateOpacity() end
    if Suite.RefreshNameplateTheme then Suite.RefreshNameplateTheme() end
    if Suite.RefreshNameplateHealthEdges then Suite.RefreshNameplateHealthEdges() end
end)
function Suite.SetFeatureEnabled(key, enabled)
    for _, feature in ipairs(features) do
        if feature.key == key then SetEnabled(feature, enabled); return true end
    end
    return false
end

local function CreateOptions()
    local panel = CreateFrame("Frame", "JmoSuiteOptionsPanel", nil, "BackdropTemplate")
    Suite.StylePanel(panel)
    panel.name = "Jmo Suite"
    local built = false
    local function BuildOptions()
        if built then return end
        if InCombatLockdown() then optionsEvents:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
        built = true
        Suite.BuildOptions(panel, features, SetEnabled)
    end
    -- Register a lightweight category at login; build its controls on first use.
    panel:SetScript("OnShow", BuildOptions)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
        openOptions = function() Settings.OpenToCategory(category:GetID()) end
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
        openOptions = function() InterfaceOptionsFrame_OpenToCategory(panel) end
    end
end

SLASH_JMOSUITE1 = "/jmo"
SlashCmdList.JMOSUITE = function(message)
    local command = message and message:match("^%s*(.-)%s*$"):lower() or ""
    if command == "macros" and Suite.OpenMacroBuilder then
        Suite.OpenMacroBuilder()
        return
    end
    if command == "mana" and Suite.OpenManaBarEditor then
        Suite.OpenManaBarEditor()
        return
    end
    if command == "changes" and Suite.OpenUpdateNotes then Suite.OpenUpdateNotes(); return end
    if (command == "indicators" or command:match("^indicators%s")) and Suite.HandleIndicatorCommand then
        Suite.HandleIndicatorCommand(command:match("^indicators%s*(.*)$")); return
    end
    if (command == "dr" or command:match("^dr%s")) and Suite.HandleDRCommand then
        Suite.HandleDRCommand(command:match("^dr%s*(.*)$"))
        return
    end
    if command == "snooze" and Suite.SnoozeReminders then Suite.SnoozeReminders(); return end
    if command == "resume" and Suite.ResumeReminders then Suite.ResumeReminders(true); return end
    if Suite.OpenOptions then Suite.OpenOptions() end
end

SLASH_JMOSUITECLEAR1 = "/clear"
SlashCmdList.JMOSUITECLEAR = function()
    local chat = SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME
    if chat and chat.Clear and (not chat.IsForbidden or not chat:IsForbidden()) then
        chat:Clear()
    end
end

SLASH_JMOSUITERELOAD1 = "/rl"
SlashCmdList.JMOSUITERELOAD = function()
    if C_UI and C_UI.Reload then C_UI.Reload() else ReloadUI() end
end

SLASH_JMOSUITESWING1 = "/swing"
SlashCmdList.JMOSUITESWING = function(message)
    local command = (message or ""):match("^%s*(.-)%s*$"):lower()
    if command ~= "" and command ~= "show" and command ~= "hide" then
        print("Jmo Suite: /swing toggles the swing timer; /swing show or /swing hide sets it explicitly.")
        return
    end
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    local set = C_CVar and C_CVar.SetCVar or SetCVar
    local current = get and get("showSwingTimer")
    if not set or (current ~= "0" and current ~= "1") then
        print("Jmo Suite: the built-in swing timer setting is unavailable on this client.")
        return
    end
    local show = command == "show" or (command == "" and current == "0")
    set("showSwingTimer", show and "1" or "0")
    print("Jmo Suite: swing timer " .. (show and "enabled." or "disabled."))
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, _, loadedAddon)
    if loadedAddon ~= addonName or initialized then return end
    initialized = true
    starting = true
    self:UnregisterEvent("ADDON_LOADED")
    if type(JmoSuiteDB) ~= "table" then JmoSuiteDB = {} end
    for _, feature in ipairs(features) do
        if type(JmoSuiteDB[feature.key]) ~= "boolean" then
            JmoSuiteDB[feature.key] = feature.defaultEnabled
        end
    end
    for _, feature in ipairs(features) do SetEnabled(feature, JmoSuiteDB[feature.key]) end
    starting = false
    if Suite.InitializeOpacity then Suite.InitializeOpacity() end
    CreateOptions()
end)
