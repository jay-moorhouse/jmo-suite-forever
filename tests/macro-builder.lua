local directory = ...
local Suite = {}
local combat, full, cursor = false, false, nil
local macros, calls = {}, {create = 0, edit = 0, pickup = 0}
JmoSuiteDB = {}
MAX_ACCOUNT_MACROS, MAX_CHARACTER_MACROS = 120, 18
function InCombatLockdown() return combat end
function UnitFullName() return "Tester", "Realm" end
function UnitName() return "Tester" end
function GetRealmName() return "Realm" end
local names = {
    [2050] = "Lesser Heal", [585] = "Smite",
    ["Lesser Heal"] = "Lesser Heal", ["Smite"] = "Smite", ["Renew"] = "Renew",
    ["Lesser Heal(Rank 1)"] = "Lesser Heal", ["Long"] = string.rep("a", 130),
}
C_Spell = {GetSpellName = function(value) return names[value] end}
function GetMacroInfo(id)
    local macro = macros[id]
    if macro then return macro.name, 134400, macro.body end
end
function GetNumMacros()
    local count = 0
    for id in pairs(macros) do if id > 120 then count = count + 1 end end
    return 0, full and 18 or count
end
function CreateMacro(name, icon, body, perCharacter)
    assert(not combat and perCharacter and icon == 134400)
    calls.create = calls.create + 1
    local id = 121
    while macros[id] do id = id + 1 end
    macros[id] = {name = name, body = body}
    return id
end
function EditMacro(id, name, icon, body)
    assert(not combat)
    calls.edit = calls.edit + 1
    macros[id] = {name = name, body = body}
    return id
end
function GetCursorInfo() return cursor end
function PickupMacro(id) assert(not combat); calls.pickup = calls.pickup + 1; cursor = "macro" end
local moduleFrames = {}
local originalCreateFrame = CreateFrame
CreateFrame = function(...)
    local frame = originalCreateFrame(...)
    moduleFrames[#moduleFrames + 1] = frame
    return frame
end
assert(loadfile(directory .. "/UITheme.lua"))("JmoSuite", Suite)
assert(loadfile(directory .. "/MacroBuilder.lua"))("JmoSuite", Suite)
CreateFrame = originalCreateFrame
local id = assert(Suite.SaveHelpHarmMacro("JMO2", "2050", "585"))
local body = macros[id].body
assert(body == "#showtooltip\n/cast [mod:alt,@player][help] Lesser Heal; Smite")
-- Interpret the emitted condition groups for the requested target/modifier cases.
local function Cast(alt, friendly)
    local first, otherwise = body:match("/cast (.-); (.+)")
    for conditions in first:gmatch("%[([^%]]+)%]") do
        local valid, unit = true, "target"
        for condition in conditions:gmatch("[^,]+") do
            if condition == "mod:alt" then valid = valid and alt
            elseif condition == "@player" then unit = "player"
            elseif condition == "help" then valid = valid and friendly
            else error("unexpected macro condition: " .. condition) end
        end
        if valid then return first:match("%] ([^%]]+)$"), unit end
    end
    return otherwise, "target"
end
local spell, unit = Cast(true, false); assert(spell == "Lesser Heal" and unit == "player")
spell, unit = Cast(true, true); assert(spell == "Lesser Heal" and unit == "player")
spell, unit = Cast(false, true); assert(spell == "Lesser Heal" and unit == "target")
spell, unit = Cast(false, false); assert(spell == "Smite" and unit == "target")
assert(Suite.SaveHelpHarmMacro("JMO2", "Lesser Heal(Rank 1)", "Smite") == id)
assert(calls.create == 1 and calls.edit == 0, "unchanged macro was rewritten")
assert(Suite.SaveHelpHarmMacro("JMO2", "Renew", "Smite") == id and calls.edit == 1)
assert(Suite.PickupHelpHarmMacro("JMO2") == id)
assert(not Suite.PickupHelpHarmMacro("JMO2") and calls.pickup == 1, "occupied cursor was replaced")
cursor = nil
combat = true
assert(not Suite.SaveHelpHarmMacro("JMO2", "Renew", "Smite"))
assert(not Suite.PickupHelpHarmMacro("JMO2"))
assert(calls.edit == 1 and calls.pickup == 1)
combat = false
macros[id].body = "/say manually edited"
assert(not Suite.SaveHelpHarmMacro("JMO2", "Renew", "Smite"))
assert(not Suite.PickupHelpHarmMacro("JMO2"))
assert(macros[id].body == "/say manually edited")
macros[1] = {name = "Other", body = "/say unrelated"}
assert(not Suite.SaveHelpHarmMacro("Other", "Renew", "Smite"))
assert(not Suite.SaveHelpHarmMacro("WayTooLongMacroName", "Renew", "Smite"))
assert(not Suite.SaveHelpHarmMacro("New", "unknown", "Smite"))
assert(not Suite.SaveHelpHarmMacro("New", "Renew\n/say injected", "Smite"))
assert(not Suite.SaveHelpHarmMacro("New", "Renew; Smite", "Smite"))
assert(not Suite.SaveHelpHarmMacro("New", "Long", "Long"))
full = true
assert(not Suite.SaveHelpHarmMacro("New", "Renew", "Smite"))
full = false
assert(calls.create == 1 and calls.edit == 1, "invalid requests mutated macros")
local second = assert(Suite.SaveHelpHarmMacro("JMO3", "Renew", "Smite"))
macros[second - 1], macros[second] = macros[second], nil
assert(Suite.SaveHelpHarmMacro("JMO3", "Lesser Heal", "Smite") == second - 1,
    "saved stale index after macros moved")
macros[second] = {name = "JMO3", body = macros[second - 1].body}
assert(not Suite.SaveHelpHarmMacro("JMO3", "Renew", "Smite"), "duplicate names were ambiguous")
-- Separate characters must not inherit ownership or overwrite each other's macros.
function UnitFullName() return "AnotherTester", "Realm" end
assert(not Suite.SaveHelpHarmMacro("JMO3", "Renew", "Smite"))
assert(calls.create == 2 and calls.edit == 2)
-- Restored macros can use another index range and CRLF/trailing newlines.
local generated = macros[second - 1]
macros[second - 1], macros[second] = nil, nil
macros[8] = {name = generated.name, body = generated.body:gsub("\n", "\r\n") .. "\r\n"}
function UnitFullName() return "Tester", "Realm" end
assert(Suite.SaveHelpHarmMacro("JMO3", "Lesser Heal", "Smite") == 8,
    "restored owned macro was rejected because of its index or line endings")
assert(calls.edit == 2, "harmless whitespace caused a macro rewrite")
assert(Suite.PickupHelpHarmMacro("JMO3") == 8)
cursor = nil
assert(Suite.SaveHelpHarmMacro("JMO3", "Renew", "Smite") == 8,
    "restored owned macro could not be updated")
assert(calls.edit == 3)
function UnitFullName() return "AnotherTester", "Realm" end
-- Exercise the actual form, spellbook drops, save/load and pickup buttons.
local controls = {}
local function Control(kind, name, parent)
    local control = {kind = kind, name = name, parent = parent, text = "", scripts = {}}
    controls[#controls + 1] = control
    for _, method in ipairs({"SetSize", "SetPoint", "SetWidth", "SetJustifyH", "SetFrameStrata",
        "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "SetAutoFocus", "SetMaxLetters", "ClearFocus",
        "SetAllPoints", "SetHeight", "SetColorTexture", "SetMovable", "SetClampedToScreen", "EnableMouse", "RegisterForDrag", "RegisterEvent"}) do
        control[method] = function() end
    end
    function control:SetText(text) self.text = text end
    function control:GetText() return self.text end
    function control:SetScript(event, handler) self.scripts[event] = handler end
    function control:HookScript(event, handler) self.scripts[event] = handler end
    function control:CreateFontString() return Control("FontString") end
    function control:CreateTexture() return Control("Texture") end
    function control:Show() self.shown = true end
    function control:Hide() self.shown = false end
    function control:IsShown() return self.shown end
    return control
end
CreateFrame = Control
UISpecialFrames = {}
local book = Control("Frame", "TestSpellBook")
PlayerSpellsFrame = {SpellBookFrame = book,
    IsShown = function() return book:IsShown() end,
    IsFrameTabActive = function(_, tab) return tab == 3 end}
local opens, nativeContext = 0, false
local nativeFunctions = {}
function securecallfunction(callback, ...)
    assert(nativeFunctions[callback], "call barrier received an addon wrapper instead of the native entry point")
    nativeContext = true
    callback(...)
    nativeContext = false
end
PlayerSpellsUtil = {FrameTabs = {SpellBook = 3}, OpenToSpellBookTab = function()
    assert(nativeContext, "spellbook initialization inherited addon execution context")
    opens = opens + 1
    book:Show()
end}
nativeFunctions[PlayerSpellsUtil.OpenToSpellBookTab] = true
ToggleSpellBook = function() error("Forever should use PlayerSpellsUtil, not ToggleSpellBook") end
local installer = moduleFrames[1]
combat = true
installer.scripts.OnEvent(installer, "ADDON_LOADED", "Blizzard_PlayerSpells")
assert(#controls == 1, "spellbook button was created in combat")
combat = false
installer.scripts.OnEvent(installer, "PLAYER_REGEN_ENABLED")
local spellbookButton = controls[2]
assert(spellbookButton.parent == book and spellbookButton.text == "Help / harm macros")
assert(not next(book.scripts), "spellbook handlers were modified")
assert(not next(installer.events), "completed installer continued listening")
spellbookButton.scripts.OnClick()
assert(opens == 1 and book:IsShown(), "builder did not open the Forever spellbook")
local fields, buttons = {}, {}
for _, control in ipairs(controls) do
    if control.kind == "EditBox" then fields[#fields + 1] = control end
    if control.kind == "Button" then buttons[control.text] = control end
end
assert(#fields == 3 and fields[1]:GetText() == "JMO2")
assert(UISpecialFrames[1] == "JmoSuiteMacroBuilder")
function ClearCursor() cursor = nil end
function GetCursorInfo() if cursor == "spell" then return "spell", 999, "spell", 2050 end; return cursor end
cursor = "spell"
fields[2].scripts.OnReceiveDrag(fields[2])
assert(fields[2]:GetText() == "Lesser Heal" and not cursor, "spellbook drop used slot instead of spell ID")
fields[1]:SetText("JMO4"); fields[3]:SetText("Smite")
buttons["Create / update"].scripts.OnClick()
assert(JmoSuiteDB.helpHarmMacros["AnotherTester-Realm"].pairs.JMO4.help == "Lesser Heal")
fields[2]:SetText("Renew")
buttons["Load pair"].scripts.OnClick()
assert(fields[2]:GetText() == "Lesser Heal")
buttons["Pick up macro"].scripts.OnClick()
assert(cursor == "macro")
local count = #controls
Suite.OpenMacroBuilder()
assert(#controls == count and book:IsShown() and opens == 1,
    "builder rebuilt controls or reinitialized the already open spellbook")
book:Hide()
Suite.OpenMacroBuilder()
assert(opens == 2 and book:IsShown(), "closed spellbook did not reopen through the native barrier")
combat = true
local previousOpens = opens
spellbookButton.scripts.OnClick()
assert(opens == previousOpens, "spellbook was opened in combat")
combat = false
-- Legacy clients still open the old spellbook without toggling an open book shut.
PlayerSpellsUtil = nil
SpellBookFrame = Control("Frame", "LegacyBook")
local legacyOpens = 0
ToggleSpellBook = function(bookType)
    assert(nativeContext, "legacy spellbook initialization inherited addon execution context")
    legacyOpens = legacyOpens + 1
    SpellBookFrame.bookType = bookType
    SpellBookFrame:Show()
end
nativeFunctions[ToggleSpellBook] = true
Suite.OpenMacroBuilder(); Suite.OpenMacroBuilder()
assert(legacyOpens == 1 and SpellBookFrame:IsShown())
print("PASS: help/harm/Alt targeting, rankless casts, macro updates, ownership, combat and cursor guards.")
print("PASS: Forever/legacy spellbook opening, spellbook button installation and combat deferral.")
print("PASS: native spellbook call barriers and no reinitialization when already visible.")
