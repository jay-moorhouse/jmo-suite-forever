local directory = ...
local Suite = {}
local combat, ready, unsaved, invalid = false, true, false, false
local opens, dialogs, parsed, loads = 0, 0, 0, 0
function InCombatLockdown() return combat end
assert(loadfile(directory .. "/JmoLayoutPreset.lua"))("JmoSuite", Suite)
local tokens = {}
for token in Suite.JmoLayoutPreset:gmatch("%S+") do tokens[#tokens + 1] = token end
assert(tokens[1] == "5" and tokens[2] == "0" and tokens[3] == "59")
assert(#tokens == 593 and not Suite.JmoLayoutPreset:find("\\", 1, true), "layout export was truncated or retained Markdown escapes")
for index = 4, #tokens, 10 do
    for _, offset in ipairs({0, 1, 2, 3, 4, 6, 7, 8}) do assert(tonumber(tokens[index + offset])) end
end
local importField = {SetText = function(self, text) self.text = text end}
local nameField = {SetText = function(self, text) self.text = text end, SetFocus = function(self) self.focused = true end}
EditModeImportLayoutDialog = {
    GetImportEditBox = function() return importField end,
    GetEditBox = function() return nameField end,
    OnImportTextChanged = function(_, box) assert(box.text == Suite.JmoLayoutPreset); nameField.text = "" end,
    UpdateAcceptButtonEnabledState = function() assert(nameField.text == "Jmo layout") end,
}
local manager = {
    IsInitialized = function() return ready end,
    HasActiveChanges = function() return unsaved end,
    ShowImportLayoutDialog = function() assert(not combat); dialogs = dialogs + 1; nameField.text = "" end,
    ImportLayout = function() error("addon imported without the user clicking the native Import button") end,
}
EditModeManagerFrame = manager
SettingsPanel = {shown = true, IsShown = function(self) return self.shown end}
InterfaceOptionsFrame = nil
function HideUIPanel(frame) assert(not combat and frame == SettingsPanel); frame.shown = false end
function ShowUIPanel(frame) assert(not combat and frame == manager); opens = opens + 1 end
C_AddOns = {LoadAddOn = function(addon)
    assert(not combat and addon == "Blizzard_EditMode"); loads = loads + 1
    EditModeManagerFrame = manager
    return true
end}
C_EditMode = {
    ConvertStringToLayoutInfo = function(code)
        assert(not combat and code == Suite.JmoLayoutPreset)
        parsed = parsed + 1
        return not invalid and {systems = {{system = 0}}} or nil
    end,
    SaveLayouts = function() error("wrote layouts without native user confirmation") end,
    SetActiveLayout = function() error("changed active layout without native user confirmation") end,
}
assert(loadfile(directory .. "/LayoutPreset.lua"))("JmoSuite", Suite)
assert(opens == 0 and dialogs == 0 and parsed == 0, "preset applied automatically on load")
combat = true; Suite.ImportJmoLayout(); Suite.OpenEditMode()
assert(opens == 0 and parsed == 0)
combat = false; unsaved = true; Suite.ImportJmoLayout()
assert(opens == 0 and parsed == 0, "pending layout changes were discarded")
unsaved = false; invalid = true; Suite.ImportJmoLayout()
assert(opens == 0 and dialogs == 0, "invalid export opened an import")
invalid = false; ready = false; Suite.ImportJmoLayout()
assert(opens == 0)
ready = true; EditModeManagerFrame = nil; Suite.ImportJmoLayout()
assert(loads == 1 and opens == 1 and dialogs == 1 and not SettingsPanel.shown)
assert(importField.text == Suite.JmoLayoutPreset and nameField.text == "Jmo layout" and nameField.focused)
Suite.OpenEditMode()
assert(opens == 2 and dialogs == 1, "opening Edit Mode unexpectedly imported a preset")
print("PASS: complete 59-system preset, Markdown cleanup, no automatic writes, combat/unsaved/unready/invalid guards and native import handoff.")
