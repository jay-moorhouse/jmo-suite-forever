-- Optional shared Edit Mode preset. Only Blizzard's import dialog creates a layout.
local _, Suite = ...

local function Manager()
    if InCombatLockdown() then return nil, "Open Edit Mode after combat." end
    if not EditModeManagerFrame and C_AddOns and C_AddOns.LoadAddOn then
        local ok, loaded = pcall(C_AddOns.LoadAddOn, "Blizzard_EditMode")
        if not ok or not loaded then return nil, "Blizzard Edit Mode could not be loaded." end
    end
    local manager = EditModeManagerFrame
    if not manager then return nil, "Edit Mode is unavailable on this client." end
    if manager.IsInitialized and not manager:IsInitialized() then return nil, "Edit Mode is still loading. Try again in a moment." end
    return manager
end
local function Open(manager)
    for _, frame in pairs({SettingsPanel = _G.SettingsPanel, InterfaceOptionsFrame = _G.InterfaceOptionsFrame}) do
        if frame.IsShown and frame:IsShown() and HideUIPanel then HideUIPanel(frame) end
    end
    if ShowUIPanel then ShowUIPanel(manager) else manager:Show() end
end
function Suite.OpenEditMode()
    local manager, reason = Manager()
    if not manager then print("Jmo Suite: " .. reason); return end
    Open(manager)
end
function Suite.ImportJmoLayout()
    local manager, reason = Manager()
    if not manager then print("Jmo Suite: " .. reason); return end
    if manager.HasActiveChanges and manager:HasActiveChanges() then
        print("Jmo Suite: save or revert your current Edit Mode changes before importing the preset.")
        return
    end
    if not C_EditMode or not C_EditMode.ConvertStringToLayoutInfo then
        print("Jmo Suite: this client cannot read Edit Mode imports."); return
    end
    local ok, layout = pcall(C_EditMode.ConvertStringToLayoutInfo, Suite.JmoLayoutPreset)
    if not ok or type(layout) ~= "table" or type(layout.systems) ~= "table" or #layout.systems == 0 then
        print("Jmo Suite: the bundled layout could not be read by this client. Your layouts were not changed.")
        return
    end
    if not manager.ShowImportLayoutDialog then
        print("Jmo Suite: the Edit Mode import dialog is unavailable."); return
    end
    Open(manager)
    manager:ShowImportLayoutDialog()
    local dialog = EditModeImportLayoutDialog
    if not dialog or not dialog.GetImportEditBox or not dialog.GetEditBox then
        print("Jmo Suite: could not access the Edit Mode import fields."); return
    end
    local code, name = dialog:GetImportEditBox(), dialog:GetEditBox()
    code:SetText(Suite.JmoLayoutPreset)
    -- SetText normally invokes this handler; its native cache makes a second
    -- call harmless and guarantees the name is filled after import validation.
    if dialog.OnImportTextChanged then dialog:OnImportTextChanged(code, false) end
    name:SetText("Jmo layout")
    name:SetFocus()
    if dialog.UpdateAcceptButtonEnabledState then dialog:UpdateAcceptButtonEnabledState() end
    print("Jmo Suite: review the preset and click Import to create Jmo layout. Bar positions/settings are included; spells, keybinds and other addons' settings are not.")
end
