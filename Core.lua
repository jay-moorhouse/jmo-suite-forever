local addonName, Suite = ...
local features = {}
local initialized = false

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

function Suite.RegisterFeature(key, label, description, setEnabled, defaultEnabled)
    features[#features + 1] = {
        key = key, label = label, description = description, setEnabled = setEnabled,
        defaultEnabled = defaultEnabled ~= false,
    }
end

local function SetEnabled(feature, enabled)
    enabled = not not enabled
    JmoSuiteDB[feature.key] = enabled
    feature.setEnabled(enabled)
end

local function CreateOptions()
    local panel = CreateFrame("Frame", "JmoSuiteOptionsPanel")
    panel.name = "Jmo Suite"
    local built = false
    local function BuildOptions()
        if built then return end
        built = true
        local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 0, -8)
        scroll:SetPoint("BOTTOMRIGHT", -30, 8)
        local content = CreateFrame("Frame", nil, scroll)
        local updateHeight
        content:SetSize(560, 76 + #features * 80 + 148 + (Suite.DarkThemeOptionsHeight or 312))
        scroll:SetScrollChild(content)
        scroll:SetScript("OnSizeChanged", function(_, width)
            content:SetWidth(math.max(1, width))
            if updateHeight then updateHeight() end
        end)

        local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -16)
        title:SetText("Jmo Suite")

        local subtitle = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)
        subtitle:SetText("Enable the features you want. Changes apply immediately and are saved.")

        local buttons = {}
        for index, feature in ipairs(features) do
            local button = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
            button:SetPoint("TOPLEFT", 16, -76 - (index - 1) * 80)
            button.Text:SetText(feature.label)
            button:SetChecked(JmoSuiteDB[feature.key])
            button:SetScript("OnClick", function(self)
                SetEnabled(feature, self:GetChecked())
            end)

            local description = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            description:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 34, -2)
            description:SetPoint("RIGHT", content, "RIGHT", -24, 0)
            description:SetJustifyH("LEFT")
            description:SetText(feature.description)
            buttons[index] = button
        end
        local info = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        info:SetPoint("TOPLEFT", 16, -76 - #features * 80)
        info:SetPoint("RIGHT", content, "RIGHT", -24, 0)
        info:SetJustifyH("LEFT")
        info:SetText("|cffffd100Always active (no toggles)|r\n" ..
            "- Flat black nameplate borders and level badges.\n" ..
            "- Nameplates stay at 100% opacity, independently of the UI opacity slider.\n" ..
            "- Blizzard raid frames keep their own opacity when the rest of the UI fades.\n\n" ..
            "|cffffd100Commands and other controls|r\n" ..
            "/jmo - Open all suite settings.\n" ..
            "/jmo macros - Create or update help / harm spell pairs.\n" ..
            "/jmo mana - Unlock / lock the movable mana / rage bar.\n" ..
            "/jmo dr - Nameplate DR positioning, size and preview commands.\n" ..
            "/jmo changes - Reopen What's New update notes.\n" ..
            "/jmo snooze - Pause buff reminders for 5 minutes.\n" ..
            "/jmo resume - Resume buff reminders now.\n" ..
            "/swing [show or hide] - Toggle the built-in swing timer.\n" ..
            "/clear - Clear the selected chat window.\n" ..
            "/rl - Reload the UI (same as /reload).\n" ..
            "/jmoalpha [20-100 or reset] - Opacity shortcut; no value opens settings.\n" ..
            "Key Bindings > AddOns > Jmo Suite: switch friendly names / health bars when Party class icons is enabled.")

        local adjustments = CreateFrame("Frame", nil, content)
        adjustments:SetPoint("TOPLEFT", info, "BOTTOMLEFT", -16, -24)
        adjustments:SetPoint("RIGHT", content, "RIGHT", 0, 0)
        local adjustmentsHeight = 212 + (Suite.DarkThemeOptionsHeight or 312)
        adjustments:SetHeight(adjustmentsHeight)
        local macros = CreateFrame("Button", nil, adjustments, "UIPanelButtonTemplate")
        macros:SetSize(230, 26)
        macros:SetPoint("TOPLEFT", 20, 0)
        macros:SetText("Help / harm macro builder")
        macros:SetScript("OnClick", function() if Suite.OpenMacroBuilder then Suite.OpenMacroBuilder() end end)
        local mana = CreateFrame("Button", nil, adjustments, "UIPanelButtonTemplate")
        mana:SetSize(180, 26)
        mana:SetPoint("LEFT", macros, "RIGHT", 12, 0)
        mana:SetText("Move / resize resource bar")
        mana:SetScript("OnClick", function() if Suite.OpenManaBarEditor then Suite.OpenManaBarEditor() end end)
        local snooze = CreateFrame("Button", nil, adjustments, "UIPanelButtonTemplate")
        snooze:SetSize(230, 22)
        snooze:SetPoint("TOPLEFT", 20, -32)
        snooze:SetText("Snooze reminders (5 minutes)")
        snooze:SetScript("OnClick", function() Suite.SnoozeReminders() end)
        local resume = CreateFrame("Button", nil, adjustments, "UIPanelButtonTemplate")
        resume:SetSize(180, 22)
        resume:SetPoint("LEFT", snooze, "RIGHT", 12, 0)
        resume:SetText("Resume reminders")
        resume:SetScript("OnClick", function() Suite.ResumeReminders(true) end)
        if Suite.CreateOpacityOptions then Suite.CreateOpacityOptions(adjustments, -64) end
        if Suite.CreateDarkThemeOptions then Suite.CreateDarkThemeOptions(adjustments, -212) end
        updateHeight = function()
            content:SetHeight(76 + #features * 80 + info:GetStringHeight() + 24 + adjustmentsHeight + 16)
        end
        updateHeight()
        panel:SetScript("OnShow", function()
            updateHeight()
            for index, feature in ipairs(features) do
                buttons[index]:SetChecked(JmoSuiteDB[feature.key])
            end
        end)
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
    self:UnregisterEvent("ADDON_LOADED")
    if type(JmoSuiteDB) ~= "table" then JmoSuiteDB = {} end
    for _, feature in ipairs(features) do
        if type(JmoSuiteDB[feature.key]) ~= "boolean" then
            JmoSuiteDB[feature.key] = feature.defaultEnabled
        end
        SetEnabled(feature, JmoSuiteDB[feature.key])
    end
    if Suite.InitializeOpacity then Suite.InitializeOpacity() end
    CreateOptions()
end)
