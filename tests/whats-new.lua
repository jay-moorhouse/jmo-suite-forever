local directory = ...
local Suite, frames = {}, {}
local combat, current = false, "2.19.0"
local shown = 0
JmoSuiteDB, UISpecialFrames = {}, {}
UIParent = {}
function InCombatLockdown() return combat end
C_AddOns = {GetAddOnMetadata = function(addon, key) assert(addon == "JmoSuite" and key == "Version"); return current end}
local function Object(kind, name, parent)
    local object = {kind = kind, parent = parent, name = name, scripts = {}, events = {}, shown = false}
    frames[#frames + 1] = object
    if name then _G[name] = object end
    function object:SetScript(event, callback) self.scripts[event] = callback end
    function object:HookScript(event, callback) self.scripts[event] = callback end
    function object:RegisterEvent(event) self.events[event] = true end
    function object:SetText(text) self.text = text end
    function object:GetStringHeight() return #(self.text or "") / 4 + 14 end
    function object:SetScrollChild(child) self.child = child end
    function object:SetVerticalScroll(value) self.scroll = value end
    function object:SetWidth(value) self.width = value end
    function object:SetHeight(value) self.height = value end
    function object:CreateFontString() return Object("FontString", nil, self) end
    function object:CreateTexture() return Object("Texture", nil, self) end
    function object:Show() assert(not combat, "popup opened during combat"); self.shown = true; shown = shown + 1 end
    function object:Hide() self.shown = false end
    for _, method in ipairs({"SetSize", "SetPoint", "SetFrameStrata", "SetClampedToScreen", "SetMovable",
        "EnableMouse", "RegisterForDrag", "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor",
        "SetJustifyH", "SetTextColor", "StartMoving", "StopMovingOrSizing", "SetAllPoints", "SetColorTexture"}) do object[method] = function() end end
    return object
end
CreateFrame = Object
local function Load()
    assert(loadfile(directory .. "/UITheme.lua"))("JmoSuite", Suite)
assert(loadfile(directory .. "/ReleaseNotes.lua"))("JmoSuite", Suite)
    assert(loadfile(directory .. "/WhatsNew.lua"))("JmoSuite", Suite)
end
local function Event(event)
    local snapshot = {}
    for _, frame in ipairs(frames) do snapshot[#snapshot + 1] = frame end
    for _, frame in ipairs(snapshot) do if frame.events[event] then frame.scripts.OnEvent(frame, event) end end
end
local function Content()
    local result = {}
    for _, frame in ipairs(frames) do if frame.text then result[#result + 1] = frame.text end end
    return table.concat(result, "\n")
end
local function Reload()
    frames, UISpecialFrames, JmoSuiteWhatsNew = {}, {}, nil
    Load()
end
Load()
local notes = Suite.UpdateNotesSince("2.17.2", "2.19.0")
assert(#notes == 3 and notes[1].version == "2.19.0" and notes[3].version == "2.17.4", "skipped release selection failed")
assert(#Suite.UpdateNotesSince("2.9.0", Suite.ReleaseNotes[1].version) == #Suite.ReleaseNotes, "versions compared lexicographically")
assert(#Suite.UpdateNotesSince("2.19.0", "2.19.0") == 0)
assert(#Suite.UpdateNotesSince("2.19.0", "2.18.0") == 0, "downgrade selected newer notes")
assert(#Suite.UpdateNotesSince(nil, "2.19.0") == 1, "first install showed entire development history")
Event("PLAYER_ENTERING_WORLD")
assert(shown == 1 and JmoSuiteDB.lastSeenVersion == current and JmoSuiteWhatsNew.shown, "first install did not show once")
assert(Content():find("/jmo changes", 1, true))
assert(#UISpecialFrames == 1 and UISpecialFrames[1] == "JmoSuiteWhatsNew", "Escape close registration missing")
for _, frame in ipairs(frames) do if frame.text == "Got it" then frame.scripts.OnClick() end end
assert(not JmoSuiteWhatsNew.shown)
Event("PLAYER_ENTERING_WORLD"); Event("PLAYER_REGEN_ENABLED")
assert(shown == 1, "repeat login/combat-end replayed notes")
Reload(); Event("PLAYER_ENTERING_WORLD")
assert(shown == 1 and not JmoSuiteWhatsNew, "reload or alt login replayed account-wide notes")
-- An upgrade includes every release since the last acknowledged version.
JmoSuiteDB.lastSeenVersion = "2.17.2"
combat = true; Event("PLAYER_ENTERING_WORLD")
assert(not JmoSuiteWhatsNew and JmoSuiteDB.lastSeenVersion == "2.17.2", "combat acknowledged notes before display")
combat = false; Event("PLAYER_REGEN_ENABLED")
assert(shown == 2 and JmoSuiteDB.lastSeenVersion == "2.19.0" and JmoSuiteDB.lastUpdateFromVersion == "2.17.2")
assert(Content():find("Version 2.18.0", 1, true) and Content():find("Version 2.17.4", 1, true), "skipped update notes missing from popup")
JmoSuiteWhatsNew:Hide()
Suite.OpenUpdateNotes()
assert(shown == 3 and Content():find("Updated from 2.17.2 to 2.19.0", 1, true), "manual reopen lost last update history")
JmoSuiteWhatsNew:Hide(); combat = true; Suite.OpenUpdateNotes()
assert(shown == 3)
combat = false; Event("PLAYER_REGEN_ENABLED")
assert(shown == 4, "manual reopen did not defer until combat ended")
-- Downgrades neither replay nor reduce the high-water mark.
current = "2.18.0"; Reload(); Event("PLAYER_ENTERING_WORLD")
assert(not JmoSuiteWhatsNew and JmoSuiteDB.lastSeenVersion == "2.19.0")
Suite.OpenUpdateNotes()
assert(JmoSuiteWhatsNew.shown and not Content():find("Version 2.19.0", 1, true), "manual downgrade notes showed a future version")
assert(JmoSuiteDB.lastSeenVersion == "2.19.0", "manual viewing lowered acknowledged version")
current = "2.19.0"; Reload(); Event("PLAYER_ENTERING_WORLD")
assert(not JmoSuiteWhatsNew, "reinstalling acknowledged version replayed popup")
-- The packaged release must also upgrade from the previous public version once.
current = Suite.ReleaseNotes[1].version
if current ~= "2.19.0" then
    Reload(); Event("PLAYER_ENTERING_WORLD")
    assert(JmoSuiteWhatsNew and JmoSuiteWhatsNew.shown and JmoSuiteDB.lastSeenVersion==current,
        "latest release was not announced after upgrading from 2.19.0")
    assert(Content():find("Version "..current,1,true), "latest release changes missing from popup")
    Reload(); Event("PLAYER_ENTERING_WORLD")
    assert(not JmoSuiteWhatsNew,"latest release popup repeated after reload")
end
print("PASS: account-wide one-time update popup, skipped/semantic versions, combat deferral, reload/alt persistence, manual reopen and downgrade handling.")
