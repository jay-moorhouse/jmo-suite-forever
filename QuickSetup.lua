-- Explicit, one-shot setup; never enforce these preferences at login.
local _, Suite = ...
local window, status, offer, applyButton, restoreButton, bindingSummary, selectionHint
local optionButtons, selectionButtons = {}, {}
local UpdateWindow
local settings = {
    {"autoLootDefault", "1", "Auto-loot: on"}, {"cameraDistanceMaxZoomFactor", "2.6", "Maximum camera distance: 2.6 (client permitting)"},
    {"cameraSmoothStyle", "0", "Camera follow: never adjust"}, {"countdownForCooldowns", "1", "Cooldown numbers: on"},
    {"lossOfControl", "1", "Loss of control alerts: on"}, {"enableFloatingCombatText", "1", "Scrolling combat text for self: on"},
    {"profanityFilter", "0", "Mature language filter: off"}, {"enablePings", "1", "Pings: on"},
    {"cooldownViewerEnabled", "0", "Cooldown Manager: off"}, {"damageMeterEnabled", "1", "Damage Meter: on"},
    {"nameplateShowAll", "1", "Always show nameplates: on"}, {"nameplateShowEnemies", "1", "Enemy nameplates: on"},
    {"nameplateShowFriendlyPlayers", "1", "Friendly player nameplates: on"},
}
local bindings = {{"BUTTON3", "TOGGLEPINGLISTENER", "Middle Mouse: ping"}, {"CTRL-V", "JMOSUITE_TOGGLE_FRIENDLY_STYLE", "Ctrl+V: Jmo friendly names / health bars"}}
local options, validOptions = {}, {}
for _, list in ipairs({settings, bindings}) do
    for _, entry in ipairs(list) do options[#options+1]=entry; validOptions[entry[1]]=true end
end
local function Selected(key)
    local selection = JmoSuiteCharDB and JmoSuiteCharDB.quickSetupSelection
    return type(selection)~="table" or selection[key]~=false
end
local function SelectionCount()
    local count=0
    for _,entry in ipairs(options) do if Selected(entry[1]) then count=count+1 end end
    return count
end
function Suite.SetQuickSetupOption(key, selected)
    if not validOptions[key] or (JmoSuiteCharDB and JmoSuiteCharDB.quickSetupBackup) then return false end
    if type(JmoSuiteCharDB)~="table" then JmoSuiteCharDB={} end
    if type(JmoSuiteCharDB.quickSetupSelection)~="table" then JmoSuiteCharDB.quickSetupSelection={} end
    JmoSuiteCharDB.quickSetupSelection[key]=not not selected
    if UpdateWindow then UpdateWindow() end
    return true
end
local function Public(v) return not issecretvalue or not issecretvalue(v) end
local function Read(name)
    if not C_CVar or not C_CVar.GetCVar then return end
    local ok, value = pcall(C_CVar.GetCVar, name)
    if ok and Public(value) then return value end
end
local function Same(a,b) return a == b or (tonumber(a) ~= nil and tonumber(a) == tonumber(b)) end
local function Message(text)
    if status then status:SetText(#text > 140 and "Some settings need attention. See chat for details." or text) end
    print("Jmo Suite: " .. text)
    if UpdateWindow then UpdateWindow() end
end
local function SaveKeys(set, issues)
    local ok, result = pcall(SaveBindings, set)
    if not ok or result == false then issues[#issues + 1] = "keybindings could not be saved" end
end
function Suite.ApplyQuickSetup()
    if InCombatLockdown() then Message("Apply setup after combat."); return end
    if not JmoSuiteDB or not GetCurrentBindingSet or not SetBinding or not SaveBindings or not GetBindingAction then
        Message("Settings/binding APIs are unavailable."); return
    end
    JmoSuiteDB.quickSetupOffered = true
    if type(JmoSuiteCharDB) ~= "table" then JmoSuiteCharDB = {} end
    if JmoSuiteCharDB.quickSetupBackup then
        Message("Setup has already been applied. Restore previous settings before applying it again."); return
    end
    if SelectionCount()==0 then Message("Select at least one setting to apply."); return end
    local backup = {cvars = {}, keys = {}, bindingSet = GetCurrentBindingSet(), partyClassIcons = JmoSuiteDB.partyClassIcons == true}
    local issues = {}
    -- Snapshot before applying anything, including the friendly-plate feature.
    for _, setting in ipairs(settings) do
        if Selected(setting[1]) then
            local current = Read(setting[1])
            if current ~= nil then backup.cvars[setting[1]] = {before = current} end
        end
    end
    for _, binding in ipairs(bindings) do
        if Selected(binding[1]) then backup.keys[binding[1]] = {before = GetBindingAction(binding[1]) or "", applied = binding[2]} end
    end
    JmoSuiteCharDB.quickSetupBackup = backup
    for _, setting in ipairs(settings) do
        if Selected(setting[1]) then
        local name, desired = setting[1], setting[2]
        local record = backup.cvars[name]
        if record then
            local ok = pcall(C_CVar.SetCVar, name, desired)
            record.applied = Read(name)
            if not ok or not Same(record.applied, desired) then
                issues[#issues + 1] = name .. " (requested " .. desired .. ", current " .. tostring(record.applied) .. ")"
            end
        else issues[#issues + 1] = name .. " unavailable" end
        end
    end
    -- Do not enable the feature (which forces friendly plates on) when the user
    -- deliberately left the friendly-player setting unchecked.
    backup.partyClassIconsChanged=false
    if Selected("CTRL-V") and Selected("nameplateShowFriendlyPlayers") then
        if Suite.SetFeatureEnabled("partyClassIcons", true) then backup.partyClassIconsChanged=not backup.partyClassIcons
        else issues[#issues+1]="friendly-name toggle unavailable" end
    end
    for _, binding in ipairs(bindings) do
        if Selected(binding[1]) then
        local ok, result = pcall(SetBinding, binding[1], binding[2])
        if not ok or result == false or GetBindingAction(binding[1]) ~= binding[2] then
            backup.keys[binding[1]].applied = nil
            issues[#issues + 1] = binding[1] .. " could not be bound"
        end
        end
    end
    if next(backup.keys) then SaveKeys(backup.bindingSet, issues) end
    local note=Selected("CTRL-V") and not JmoSuiteDB.partyClassIcons and " Ctrl+V requires Friendly names / health bars under Combat." or ""
    Message(#issues == 0 and ("Selected settings applied. Previous settings saved for Restore." .. note) or
        "Setup applied with exceptions: " .. table.concat(issues, "; "))
end
function Suite.RestoreQuickSetup()
    if InCombatLockdown() then Message("Restore settings after combat."); return end
    local backup = JmoSuiteCharDB and JmoSuiteCharDB.quickSetupBackup
    if not backup then Message("No setup backup to restore."); return end
    if next(backup.keys) and GetCurrentBindingSet() ~= backup.bindingSet then
        Message("Switch back to the keybinding set used for setup before restoring."); return
    end
    local issues = {}
    local current = {}
    for name in pairs(backup.cvars) do current[name] = Read(name) end
    if backup.partyClassIconsChanged~=false and JmoSuiteDB.partyClassIcons == true and not backup.partyClassIcons then Suite.SetFeatureEnabled("partyClassIcons", false) end
    for name, record in pairs(backup.cvars) do
        if record.applied and Same(current[name], record.applied) then
            local ok = pcall(C_CVar.SetCVar, name, record.before)
            if not ok or not Same(Read(name), record.before) then issues[#issues + 1] = name end
        elseif current[name] ~= nil and Read(name) ~= current[name] then
            -- Disabling the friendly-plate feature also restores its CVar snapshot.
            -- Retain a later preference even if that restoration touched it.
            local ok = pcall(C_CVar.SetCVar, name, current[name])
            if not ok or not Same(Read(name), current[name]) then issues[#issues + 1] = name end
        end
    end
    for key, record in pairs(backup.keys) do
        if record.applied and GetBindingAction(key) == record.applied then
            local ok, result = pcall(SetBinding, key, record.before ~= "" and record.before or nil)
            if not ok or result == false then issues[#issues + 1] = key end
        end
    end
    if next(backup.keys) then SaveKeys(backup.bindingSet, issues) end
    if #issues == 0 then JmoSuiteCharDB.quickSetupBackup = nil end
    Message(#issues == 0 and "Previous settings restored; later manual changes were kept." or
        "Restore incomplete; retry after checking: " .. table.concat(issues, "; "))
end
function Suite.OpenQuickSetup()
    if InCombatLockdown() then Message("Open setup after combat."); return end
    JmoSuiteDB.quickSetupOffered = true
    if offer then offer:Hide() end
    if not window then
        window = CreateFrame("Frame", "JmoSuiteQuickSetup", UIParent, "BackdropTemplate")
        window:SetSize(550, 540)
        window:SetPoint("CENTER")
        window:SetFrameStrata("DIALOG")
        Suite.StylePanel(window)
        Suite.PrepareWindow(window, "JmoSuiteQuickSetup")
        local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 18, -18); title:SetText("Recommended settings setup")
        Suite.AccentText(title)
        local body = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        body:SetPoint("TOPLEFT", 18, -50); body:SetWidth(514); body:SetJustifyH("LEFT")
        body:SetText("Checked: apply the listed value. Unchecked: keep your current setting.\nApplies once; Jmo will not keep enforcing these choices.")
        selectionHint=body
        for index,spec in ipairs({{"Select all",true},{"Select none",false}}) do
            local button=Suite.CreateButton(nil,window)
            button:SetSize(100,24); button:SetPoint("TOPLEFT",18+(index-1)*110,-82); button:SetText(spec[1])
            button:SetScript("OnClick",function()
                for _,entry in ipairs(options) do Suite.SetQuickSetupOption(entry[1],spec[2]) end
            end)
            selectionButtons[#selectionButtons+1]=button
        end
        local scroll=CreateFrame("ScrollFrame",nil,window,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",18,-116); scroll:SetPoint("BOTTOMRIGHT",-36,150)
        Suite.StyleScrollFrame(scroll)
        local content=CreateFrame("Frame",nil,scroll)
        content:SetSize(480,#options*28+8); scroll:SetScrollChild(content)
        scroll:SetScript("OnSizeChanged",function(_,width) content:SetWidth(math.max(1,width)) end)
        for index,entry in ipairs(options) do
            local button=CreateFrame("CheckButton","JmoSuiteSetupOption"..index,content,"UICheckButtonTemplate")
            button:SetSize(24,24); button:SetPoint("TOPLEFT",0,-4-(index-1)*28)
            Suite.StyleCheckButton(button); button.Text:SetText(entry[3]); button:SetChecked(Selected(entry[1]))
            button:SetScript("OnClick",function(self) Suite.SetQuickSetupOption(entry[1],self:GetChecked()) end)
            optionButtons[entry[1]]=button
            if entry[1]=="CTRL-V" then
                Suite.SetButtonTooltip(button,"Jmo friendly-name shortcut",
                    "Enables Jmo's friendly-name feature only when Friendly player nameplates is also checked. Otherwise, only the binding changes; enable the feature separately under Combat.")
            end
        end
        bindingSummary = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bindingSummary:SetPoint("BOTTOMLEFT", 18, 92); bindingSummary:SetWidth(514); bindingSummary:SetJustifyH("LEFT")
        status = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        status:SetPoint("BOTTOMLEFT", 18, 56); status:SetWidth(514); status:SetJustifyH("LEFT")
        local apply = Suite.CreateButton(nil, window)
        apply:SetSize(135, 26); apply:SetPoint("BOTTOMLEFT", 18, 18); apply:SetText("Apply setup")
        apply:SetScript("OnClick", Suite.ApplyQuickSetup)
        Suite.StylePrimaryButton(apply)
        applyButton = apply
        local restore = Suite.CreateButton(nil, window)
        restore:SetSize(210, 26); restore:SetPoint("LEFT", apply, "RIGHT", 10, 0); restore:SetText("Restore previous settings")
        restore:SetScript("OnClick", Suite.RestoreQuickSetup)
        restoreButton = restore
        local close = Suite.CreateButton(nil, window)
        close:SetSize(100, 26); close:SetPoint("BOTTOMRIGHT", -18, 18); close:SetText("Close")
        close:SetScript("OnClick", function() window:Hide() end)
    end
    UpdateWindow()
    window:Show()
end
UpdateWindow = function()
    if not window then return end
    local applied = type(JmoSuiteCharDB) == "table" and JmoSuiteCharDB.quickSetupBackup ~= nil
    selectionHint:SetText(applied and "Setup has been applied. Restore previous settings to change your choices.\nOnly checked items were included." or
        "Checked: apply the listed value. Unchecked: keep your current setting.\nApplies once; Jmo will not keep enforcing these choices.")
    if applyButton.SetEnabled then applyButton:SetEnabled(not applied and SelectionCount()>0) end
    if restoreButton.SetEnabled then restoreButton:SetEnabled(applied) end
    applyButton:SetText(applied and "Setup applied" or "Apply setup")
    for key,button in pairs(optionButtons) do
        button:SetChecked(Selected(key)); button:SetEnabled(not applied)
    end
    for _,button in ipairs(selectionButtons) do button:SetEnabled(not applied) end
    local function BindingName(key)
        local action = GetBindingAction and GetBindingAction(key) or ""
        return action ~= "" and (_G["BINDING_NAME_" .. action] or action) or "Unbound"
    end
    bindingSummary:SetText("|cffcc9426Current bindings|r\nMiddle Mouse: " .. BindingName("BUTTON3") ..
        "\nCtrl+V: " .. BindingName("CTRL-V"))
end

local events = CreateFrame("Frame")
local waitingForNotes, pending = false, false
local OfferSetup
local function QueueOffer()
    if pending then return end
    pending = true
    C_Timer.After(0, function() pending = false; OfferSetup() end)
end
OfferSetup = function()
    if not JmoSuiteDB or JmoSuiteDB.quickSetupOffered or InCombatLockdown() then return end
    if JmoSuiteCharDB and JmoSuiteCharDB.quickSetupBackup then
        JmoSuiteDB.quickSetupOffered = true
        return
    end
    -- Let the welcome/update notes finish before offering another dialog.
    local notes = _G.JmoSuiteWhatsNew
    if notes and notes:IsShown() then
        if not waitingForNotes then
            waitingForNotes = true
            notes:HookScript("OnHide", QueueOffer)
        end
        return
    end
    offer = CreateFrame("Frame", "JmoSuiteSetupOffer", UIParent, "BackdropTemplate")
    offer:SetSize(440, 180)
    offer:SetPoint("CENTER")
    offer:SetFrameStrata("DIALOG")
    Suite.StylePanel(offer)
    Suite.PrepareWindow(offer, "JmoSuiteSetupOffer")
    local title = offer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 18, -18); title:SetText("Welcome to Jmo Suite")
    Suite.AccentText(title)
    local text = offer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", 18, -50); text:SetWidth(404); text:SetJustifyH("LEFT")
    text:SetText("Want to set up auto-loot, camera, nameplates and the other recommended settings?\n\nReview the list before applying. You can also find it later in /jmo.")
    local review = Suite.CreateButton(nil, offer)
    review:SetSize(180, 26); review:SetPoint("BOTTOMLEFT", 18, 18); review:SetText("Review setup")
    review:SetScript("OnClick", Suite.OpenQuickSetup)
    Suite.StylePrimaryButton(review)
    local later = Suite.CreateButton(nil, offer)
    later:SetSize(180, 26); later:SetPoint("BOTTOMRIGHT", -18, 18); later:SetText("Not now")
    later:SetScript("OnClick", function() offer:Hide() end)
    offer:Show()
    -- Account-wide: no repeat prompts on reloads, updates or alternate characters.
    JmoSuiteDB.quickSetupOffered = true
end
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", QueueOffer)
