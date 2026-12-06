local directory = ...
local Suite, frames, timers = {}, {}, {}
local toggle, now, combat = nil, 100, false
local secret = setmetatable({}, {__index = function() error("inspected a restricted value") end})
local units = {}
JmoSuiteDB = {}
function issecretvalue(value) return value == secret end
function GetTime() return now end
function InCombatLockdown() return combat end
function wipe(t) for key in pairs(t) do t[key] = nil end end
function UnitCanAttack(_, unit) return units[unit] and units[unit].enemy or false end
function UnitIsPlayer(unit) return units[unit] and units[unit].player or false end
function UnitGUID(unit) return units[unit] and units[unit].guid end
function UnitName(unit) return units[unit] and units[unit].name, units[unit] and units[unit].realm end
C_Timer = {NewTicker = function(interval, callback)
    local timer = {interval = interval, callback = callback}
    function timer:Cancel() self.cancelled = true end
    timers[#timers + 1] = timer
    return timer
end}
local function Object(kind, name, parent)
    local frame = {kind = kind, name = name, parent = parent, shown = true, events = {}, scripts = {}, points = {}}
    frames[#frames + 1] = frame
    function frame:SetSize(w, h) assert(not self.foreign); self.width, self.height = w, h end
    function frame:SetPoint(...) assert(not self.foreign); self.points[#self.points + 1] = {...} end
    function frame:ClearAllPoints() self.points = {} end
    function frame:SetFrameStrata() assert(not self.foreign) end
    function frame:EnableMouse() assert(not self.foreign) end
    function frame:SetMovable() assert(not self.foreign) end
    function frame:SetClampedToScreen() assert(not self.foreign) end
    function frame:RegisterForDrag() assert(not self.foreign) end
    function frame:HookScript(event, callback) self.scripts[event] = callback end
    function frame:SetBackdrop(value) self.backdrop = value end
    function frame:SetBackdropColor(...) self.background = {...} end
    function frame:SetBackdropBorderColor(...) self.border = {...} end
    function frame:SetAllPoints() end
    function frame:SetWidth() end
    function frame:SetHeight() end
    function frame:SetColorTexture(...) self.color = {...} end
    function frame:SetTexture(value) self.texture = value end
    function frame:SetTexCoord(...) self.coords = {...} end
    function frame:SetText(value) self.text = value end
    function frame:GetText() return self.text end
    function frame:SetAutoFocus() end
    function frame:ClearFocus() end
    function frame:SetChecked(value) self.checked = value end
    function frame:GetChecked() return self.checked end
    function frame:SetTextColor(...) self.color = {...} end
    function frame:IsForbidden() return self.forbidden end
    function frame:IsShown() return self.shown end
    function frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function frame:Hide() assert(not self.foreign); self.shown = false end
    function frame:Show() assert(not self.foreign); self.shown = true end
    function frame:CreateTexture() assert(not self.foreign); return Object("Texture", nil, self) end
    function frame:CreateFontString() assert(not self.foreign); return Object("FontString", nil, self) end
    function frame:SetScript(event, callback) assert(not self.foreign and event ~= "OnUpdate"); self.scripts[event] = callback end
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterAllEvents() self.events = {} end
    return frame
end
UIParent = Object("Frame", "UIParent")
function CreateFrame(kind, name, parent)
    assert(not parent or not parent.foreign, "created a child of a protected nameplate")
    local frame = Object(kind, name, parent)
    if kind == "CheckButton" then frame.Text = Object("FontString", nil, frame) end
    return frame
end
local function Unit(token, guid, name, player)
    local plate = Object("Frame", token)
    plate.foreign, plate.namePlateUnitToken = true, token
    plate.UnitFrame = {healthBar = Object("Frame", "healthBar")}
    plate.UnitFrame.healthBar.foreign = true
    local data = {enemy = true, player = player ~= false, guid = guid, name = name, plate = plate, auras = {}}
    units[token] = data
    return data
end
C_NamePlate = {
    GetNamePlates = function()
        local result = {}
        for token, unit in pairs(units) do if token:match("^nameplate") and unit.plate.shown then result[#result + 1] = unit.plate end end
        return result
    end,
    GetNamePlateForUnit = function(unit) return units[unit] and units[unit].plate end,
}
local reads = 0
local spellVisibility = {}
C_Secrets = {
    ShouldAurasBeSecret = function()
        for _, data in pairs(units) do if data.restricted then return true end end
        return false
    end,
    ShouldSpellAuraBeSecret = function(id)
        if spellVisibility[id] ~= nil then return spellVisibility[id] end
        for _, data in pairs(units) do if data.restricted then return true end end
        return false
    end,
}
C_UnitAuras = {GetAuraDataByIndex = function() error("full aura enumeration is blocked in combat") end,
GetUnitAuraBySpellID = function(unit, id)
    reads = reads + 1
    if not units[unit] then return end
    if units[unit].restricted and spellVisibility[id] ~= false then return end
    for _, aura in ipairs(units[unit].auras) do if aura.spellId == id then return aura end end
end}
function Suite.RegisterFeature(key, _, _, callback) assert(key == "nameplateDR"); toggle = callback end
local function Event(event, ...)
    for _, frame in ipairs(frames) do if frame.events[event] then frame.scripts.OnEvent(frame, event, ...) end end
end
local function Tick(seconds)
    now = now + seconds
    for _, timer in ipairs(timers) do if not timer.cancelled then timer.callback() end end
end
local function Icons(unit)
    local found = {}
    for _, frame in ipairs(frames) do
        if frame.image and frame.stage and frame:IsVisible() and frame.parent.points[1] and
            frame.parent.points[1][2] == units[unit].plate.UnitFrame.healthBar then found[#found + 1] = frame end
    end
    table.sort(found, function(a, b) return a.points[1][4] < b.points[1][4] end)
    return found
end
local function Aura(unit, spell, instance, duration, expiration)
    units[unit].auras = {{spellId = spell, auraInstanceID = instance, duration = duration, expirationTime = expiration}}
    Event("UNIT_AURA", unit)
end
local enemy = Unit("nameplate1", "Player-enemy", "Enemy")
Unit("nameplate2", "Player-friendly", "Friendly").enemy = false
Unit("nameplate3", "Creature-1", "Mob", false)
assert(loadfile(directory .. "/UITheme.lua"))("JmoSuite", Suite)
assert(loadfile(directory .. "/DRSpells.lua"))("JmoSuite", Suite)
assert(Suite.DRSpells[118][1] == 16 and Suite.DRSpells[408][1] == 128)
assert(not Suite.DRSpells[2094] and not Suite.DRSpells[6789] and not Suite.DRSpells[19244], "non-DR spells entered the lookup")
assert(loadfile(directory .. "/NameplateDR.lua"))("JmoSuite", Suite)
toggle(true)
assert(#Icons("nameplate1") == 0 and #timers == 0, "idle tracker allocated a ticker")
Aura("nameplate2", 118, 1, 10, 110); Aura("nameplate3", 118, 1, 10, 110)
assert(#Icons("nameplate2") == 0 and #Icons("nameplate3") == 0, "friendly or NPC plate tracked by default")
combat = true
Aura("nameplate1", 118, 101, 10, 110)
local icon = Icons("nameplate1")[1]
assert(icon and icon.stage.text == "50%" and icon.timer.text == "CC", "first readable CC was not tracked in combat")
assert(icon.backdrop.edgeSize == 1 and icon.border[1] == 0 and icon.width == 28, "DR icon has a thick/colored border")
assert(icon.parent.points[1][3] == "BOTTOM" and icon.parent.points[1][5] == -18, "DR row is not below health bar")
Event("UNIT_AURA", "nameplate1")
assert(icon.stage.text == "50%", "duplicate aura update advanced DR")
now = 103; enemy.auras = {}; Event("UNIT_AURA", "nameplate1")
assert(icon.timer.text == "18", "early CC break did not start reset immediately")
now = 104; Aura("nameplate1", 12824, 102, 5, 109)
assert(icon.stage.text == "25%", "different Polymorph rank did not share DR")
now = 106; enemy.auras = {}; Event("UNIT_AURA", "nameplate1")
now = 107; Aura("nameplate1", 118, 103, 2.5, 109.5)
assert(icon.stage.text == "IMM", "third application did not mark next CC immune")
enemy.auras = {}; Event("UNIT_AURA", "nameplate1")
Tick(18)
assert(#Icons("nameplate1") == 0 and timers[#timers].cancelled, "reset did not remove DR/stop idle ticker")
-- Your targeted casts are visibly estimated while enemy aura details are hidden.
enemy.restricted = true
Event("UNIT_SPELLCAST_SENT", "player", "Enemy", "Cast-1", 118)
Event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 118)
icon = Icons("nameplate1")[1]
assert(icon and icon.stage.text == "50%" and icon.timer.text:match("^~"), "restricted PvP cast was not marked as estimated")
assert(icon.timer.color[1] < 1, "estimated timer was not grey")
Event("UNIT_AURA", "nameplate1")
assert(icon.timer.text:match("^~"), "restricted aura snapshot was treated as a removal")
now = now + 0.2; enemy.restricted = false
Aura("nameplate1", 118, 104, 10, now + 9.8)
assert(icon.stage.text == "50%" and icon.timer.text == "CC" and icon.timer.color[1] == 1,
    "aura confirmation double-counted the cast or stayed estimated")
enemy.auras = {}; Event("UNIT_AURA", "nameplate1"); Tick(18)
-- Missed/resisted/immune casts cannot manufacture DR applications.
Event("UNIT_SPELLCAST_SENT", "player", "Enemy", "Cast-2", 118)
Event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 118)
Event("UNIT_COMBAT", "nameplate1", "RESIST", "", 0, 16)
assert(#Icons("nameplate1") == 0, "resisted cast left a phantom DR")
Event("UNIT_SPELLCAST_SENT", "player", "Enemy", "Cast-fail", 118)
Event("UNIT_SPELLCAST_FAILED", "player", "Cast-fail", 118)
Event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-fail", 118)
assert(#Icons("nameplate1") == 0, "failed cast was tracked")
-- No estimate for ambiguous names, ground-targeted spells or unrelated casters.
Event("UNIT_SPELLCAST_SENT", "player", "", "Cast-aoe", 122)
Event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-aoe", 122)
Event("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-enemy", 118)
assert(#Icons("nameplate1") == 0, "unattributed cast was assigned to an arbitrary enemy")
-- Auras observed before SUCCEEDED still count once; refreshes count once more.
Event("UNIT_SPELLCAST_SENT", "player", "Enemy", "Cast-3", 118)
Aura("nameplate1", 118, 105, 10, now + 10)
Event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", 118)
icon = Icons("nameplate1")[1]
assert(icon.stage.text == "50%", "aura-before-cast ordering counted twice")
now = now + 1; Aura("nameplate1", 118, 105, 5, now + 5)
assert(icon.stage.text == "25%", "refreshed aura was not counted")
-- Keep distinct groups separate, including Kidney Shot and controlled stuns.
enemy.auras[#enemy.auras + 1] = {spellId = 853, auraInstanceID = 106, duration = 3, expirationTime = now + 3}
enemy.auras[#enemy.auras + 1] = {spellId = 408, auraInstanceID = 107, duration = 5, expirationTime = now + 5}
Event("UNIT_AURA", "nameplate1")
assert(#Icons("nameplate1") == 3, "separate DR categories were combined")
local beforeReads = reads; Tick(0.1)
assert(reads == beforeReads, "countdown ticker polled enemy auras")
-- Nameplate removal hides immediately; a recycled token cannot inherit old DR.
Event("NAME_PLATE_UNIT_REMOVED", "nameplate1")
assert(#Icons("nameplate1") == 0)
enemy.guid, enemy.name, enemy.auras = "Player-other", "Other", {}
Event("NAME_PLATE_UNIT_ADDED", "nameplate1")
assert(#Icons("nameplate1") == 0, "recycled nameplate inherited another player's DR")
enemy.guid, enemy.name = "Player-enemy", "Enemy"
Event("NAME_PLATE_UNIT_ADDED", "nameplate1")
assert(#Icons("nameplate1") == 3, "returning enemy lost unexpired DR history")
-- Name-based identity works only for readable names; secrets are never keys.
enemy.guid = secret
Event("NAME_PLATE_UNIT_ADDED", "nameplate1")
Aura("nameplate1", 118, 108, 10, now + 10)
assert(#Icons("nameplate1") == 1)
enemy.name = secret; Event("NAME_PLATE_UNIT_ADDED", "nameplate1")
Tick(0.1)
assert(#Icons("nameplate1") == 0, "restricted identity was used")
enemy.guid, enemy.name = "Player-enemy", "Enemy"
-- Restricted full snapshots must not hide a never-secret CC from someone else.
enemy.auras = {}; toggle(false); enemy.restricted = true; toggle(true)
spellVisibility[853] = false
Event("ADDON_RESTRICTION_STATE_CHANGED")
Aura("nameplate1", 853, 300, 3, now + 3)
icon = Icons("nameplate1")[1]
assert(icon and icon.timer.text == "CC", "targeted readable CC was lost while all-aura reads were restricted")
-- Losing access is not evidence that this CC ended.
spellVisibility[853] = true
Event("ADDON_RESTRICTION_STATE_CHANGED")
enemy.auras = {}; Event("UNIT_AURA", "nameplate1")
assert(icon.timer.text == "CC", "a restricted nil result was treated as an early break")
assert(icon.timer.color[1] < 1, "lost access to active CC timing was still shown as certain")
spellVisibility[853] = false
Event("ADDON_RESTRICTION_STATE_CHANGED")
assert(icon.timer.text == "18", "a readable disappearance failed to confirm CC removal")
assert(icon.timer.color[1] == 1, "confirmed CC removal retained an obsolete unreadable flag")
-- Group casts with readable targets are estimates; duplicated unit aliases do not count twice.
toggle(false); enemy.auras = {}; toggle(true)
units.party1target = enemy
units.raid1target = enemy
spellVisibility[853] = true
Event("ADDON_RESTRICTION_STATE_CHANGED")
Event("UNIT_SPELLCAST_SUCCEEDED", "party1", "Group-Cast", 853)
icon = Icons("nameplate1")[1]
assert(icon and icon.stage.text == "50%" and icon.timer.text:match("^~"), "readable group cast did not produce an explicitly estimated DR")
Event("UNIT_SPELLCAST_SUCCEEDED", "raid1", "Group-Cast", 853)
assert(icon.stage.text == "50%", "duplicate group aliases advanced the same cast twice")
Event("UNIT_SPELLCAST_SUCCEEDED", "party1", secret, 853)
Event("UNIT_SPELLCAST_SUCCEEDED", "party1", "Secret-Spell", secret)
assert(icon.stage.text == "50%", "restricted group cast payload was used")
-- A later auto-attack MISS cannot undo a CC cast.
toggle(false); toggle(true)
Event("UNIT_SPELLCAST_SENT", "player", "Enemy", "Cast-melee", 853)
Event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-melee", 853)
icon = Icons("nameplate1")[1]
now = now + 0.5
Event("UNIT_COMBAT", "nameplate1", "MISS", "", 0, 1)
assert(icon and icon:IsVisible(), "a later melee miss rolled back the tracked CC")
-- Restore public aura access for the settings checks below.
enemy.restricted = false; spellVisibility[853] = nil
units.party1target, units.raid1target = nil, nil
toggle(false); toggle(true)
Aura("nameplate1", 118, 108, 10, now + 10)
-- Configuration is saved and immediately applies to visible rows.
Event("NAME_PLATE_UNIT_ADDED", "nameplate1")
Suite.HandleDRCommand("offset 12 -45"); Suite.HandleDRCommand("size 36")
icon = Icons("nameplate1")[1]
assert(icon.width == 36 and icon.parent.points[1][4] == 12 and icon.parent.points[1][5] == -45)
Suite.HandleDRCommand("size 1000"); assert(JmoSuiteDB.nameplateDRLayout.size == 64)
Suite.HandleDRCommand("npcs on")
assert(#Icons("nameplate3") == 1, "optional NPC tracking did not enable")
Suite.HandleDRCommand("test"); Tick(21)
-- The menu's DR settings edit the same live layout as the commands.
combat = false
Suite.OpenDRSettings()
local fields, apply, reset, npcs, window = {}, nil, nil, nil, nil
for _, frame in ipairs(frames) do
    if frame.name == "JmoSuiteDRSettings" then window = frame end
    if frame.kind == "EditBox" then fields[#fields + 1] = frame end
    if frame.kind == "CheckButton" then npcs = frame end
    if frame.kind == "Button" and frame.text == "Apply & preview" then apply = frame end
    if frame.kind == "Button" and frame.text == "Reset" then reset = frame end
end
assert(window and #fields == 3 and apply and reset and npcs)
fields[1]:SetText("15"); fields[2]:SetText("-50"); fields[3]:SetText("40"); npcs:SetChecked(false)
apply.scripts.OnClick()
assert(JmoSuiteDB.nameplateDRLayout.x == 15 and JmoSuiteDB.nameplateDRLayout.y == -50 and JmoSuiteDB.nameplateDRLayout.size == 40)
assert(JmoSuiteDB.nameplateDRLayout.npcs == false)
fields[1]:SetText("bad input"); fields[2]:SetText("99"); apply.scripts.OnClick()
assert(JmoSuiteDB.nameplateDRLayout.y == -50, "invalid form partially changed the layout")
combat = true; fields[1]:SetText("99"); apply.scripts.OnClick()
assert(JmoSuiteDB.nameplateDRLayout.x == 15, "settings form applied during combat")
combat = false; reset.scripts.OnClick()
assert(JmoSuiteDB.nameplateDRLayout.x == 0 and JmoSuiteDB.nameplateDRLayout.y == -18 and JmoSuiteDB.nameplateDRLayout.size == 28)
assert(fields[1]:GetText() == "0" and fields[2]:GetText() == "-18", "reset did not refresh the form")
toggle(false)
for _, frame in ipairs(frames) do if frame.image then assert(not frame:IsVisible(), "disabled DR left icons visible") end end
for _, timer in ipairs(timers) do assert(timer.cancelled, "disabled DR left a ticker running") end
local before = reads; Event("UNIT_AURA", "nameplate1"); assert(reads == before)
print("PASS: targeted combat CC reads, restriction transitions, group/pet estimates, cast deduplication, melee miss guards, DR stages/reset, early breaks, identity guards, thin borders, settings and zero aura polling.")
