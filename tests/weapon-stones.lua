local directory = ...
local Suite, frames, timers, inventory = {}, {}, {}, {}
local combat, dead, level, instance = false, false, 20, 1
local enchantments, weapons = {[0] = {}, [1] = {}}, {[16] = 100, [17] = 102}
local secret = {}
local scans, enchantReads, writes, toggle = 0, 0, 0, nil
local loading, requested = {}, {}
local nativeLevels = {[2862] = 1, [287978] = 1, [2871] = 15, [12404] = 35,
    [3239] = 1, [3240] = 5, [2863] = 40, [211845] = 0}
local kinds = {[100] = {2, 7}, [101] = {2, 10}, [102] = {4, 6}, [103] = {2, 13},
    [104] = {2, 20}, [105] = {2, 3}, [106] = {2, 4}}
JmoSuiteDB = {}
UIParent = {}
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 0
Enum = {WeaponSlot = {MainHand = 0, OffHand = 1}, ItemEnchantType = {Permanent = 1, Temporary = 2, Imbue = 3}}
function InCombatLockdown() return combat end
function issecretvalue(value) return value == secret end
function UnitIsDeadOrGhost() return dead end
function UnitLevel() return level end
function GetInventoryItemID(_, slot) assert(not combat); return weapons[slot] end
function GetInstanceInfo() return nil, nil, nil, nil, nil, nil, nil, instance end
C_Timer = {After = function(_, callback) timers[#timers + 1] = callback end}
local function Control(kind, name, parent, template)
    local frame = {kind = kind, name = name, parent = parent, shown = true, events = {}, scripts = {},
        protected = (parent and parent.protected) or (template and template:find("Secure") ~= nil)}
    frames[#frames + 1] = frame
    function frame:SetScript(event, callback) assert(event ~= "OnUpdate"); self.scripts[event] = callback end
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:RegisterUnitEvent(event, unit) assert(unit == "player"); self.events[event] = true end
    function frame:UnregisterAllEvents() self.events = {} end
    function frame:SetText(text) writes = writes + 1; self.text = text end
    function frame:SetTexture(texture) writes = writes + 1; self.texture = texture end
    function frame:Show() assert(not (combat and self.protected)); writes = writes + 1; self.shown = true end
    function frame:Hide() assert(not (combat and self.protected)); writes = writes + 1; self.shown = false end
    function frame:SetAttribute(k,v) assert(not combat); self.attributes = self.attributes or {}; self.attributes[k]=v end
    function frame:RegisterForClicks() assert(not combat) end
    function frame:IsShown() return self.shown end
    function frame:CreateTexture() return Control("Texture", nil, self) end
    function frame:CreateFontString() return Control("FontString", nil, self) end
    for _, method in ipairs({"SetSize", "SetPoint", "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor",
        "SetTextColor", "SetJustifyH", "SetAllPoints", "SetHeight", "SetWidth", "SetColorTexture",
        "SetTexCoord", "SetDesaturated", "SetVertexColor", "ClearAllPoints"}) do frame[method] = function() end end
    function frame:SetSize(w,h) assert(not combat); self.width,self.height=w,h end
    function frame:SetPoint(...) assert(not combat); self.point={...} end
    return frame
end
CreateFrame = Control
function RegisterStateDriver(frame, state, condition)
    assert(not combat and state == "combat" and condition == "[combat] hide; show")
    frame.combatHide = true
end
C_Container = {
    GetContainerNumSlots = function() assert(not combat); scans = scans + 1; return #inventory end,
    GetContainerItemInfo = function(_, slot)
        local value = inventory[slot]
        return {itemID = value, stackCount = 1, iconFileID = value + 10000}
    end,
}
C_Item = {
    GetItemInfo = function(id)
        if loading[id] then return nil end
        return "Localized Stone " .. id, nil, nil, nil, nativeLevels[id]
    end,
    GetItemInfoInstant = function(id)
        if loading[id] or not kinds[id] then return nil end
        return id, nil, nil, nil, nil, kinds[id][1], kinds[id][2]
    end,
    RequestLoadItemDataByID = function(id) requested[id] = (requested[id] or 0) + 1 end,
    GetWeaponEnchantInfo = function(slot)
        assert(not combat); enchantReads = enchantReads + 1; return enchantments[slot]
    end,
}
function Suite.RegisterFeature(key, _, _, callback) assert(key == "weaponStoneReminder"); toggle = callback end
local function Flush()
    local count = 0
    while #timers > 0 do count = count + 1; assert(count < 20); table.remove(timers, 1)() end
end
local function Event(event, value)
    if event == "PLAYER_REGEN_DISABLED" then
        for _, frame in ipairs(frames) do if frame.combatHide then frame.shown=false end end
    end
    for _, frame in ipairs(frames) do if frame.events[event] then frame.scripts.OnEvent(frame, event, value) end end
    Flush()
end
local function Notice()
    for _, frame in ipairs(frames) do if frame.name == "JmoSuiteWeaponStoneReminder" then return frame end end
end
local function Text()
    for _, frame in ipairs(frames) do if frame.kind == "FontString" and frame.text and frame.text:find("hand:") then return frame.text end end
end
assert(loadfile(directory .. "/UITheme.lua"))("JmoSuite", Suite)
assert(loadfile(directory .. "/ReminderSnooze.lua"))("JmoSuite", Suite)
assert(loadfile(directory .. "/WeaponStoneReminder.lua"))("JmoSuite", Suite)
toggle(true); Flush()
assert(not Notice() and enchantReads == 0, "empty bags did weapon-enchant work or showed a reminder")
inventory = {3470}; Event("BAG_UPDATE_DELAYED")
assert(not Notice(), "crafting grinding stone was suggested as a consumable")
inventory = {3239}; Event("BAG_UPDATE_DELAYED")
assert(not Notice(), "weightstone was suggested for a sword")
weapons[16] = 101; Event("PLAYER_EQUIPMENT_CHANGED", 16)
local notice = Notice()
assert(notice and notice.shown and Text():find("Main hand: Localized Stone 3239"))
assert(notice.width==300 and notice.height==86,"single weapon reminder did not match food card size")
local mainButton, offButton
for _, frame in ipairs(frames) do
    if frame.name == "JmoSuiteWeaponStoneButton16" then mainButton = frame end
    if frame.name == "JmoSuiteWeaponStoneButton17" then offButton = frame end
end
assert(mainButton.protected and mainButton.attributes.type1 == "item" and
    mainButton.attributes.item1 == "item:3239" and mainButton.attributes["target-slot1"] == 16)
assert(not offButton.shown, "shield had an apply-stone action")
weapons[16] = 103; Event("PLAYER_EQUIPMENT_CHANGED", 16)
assert(notice.shown, "weightstone did not match a fist weapon")
weapons[16] = 100; inventory = {2862, 2871, 12404}; Event("BAG_UPDATE_DELAYED")
assert(notice.shown and Text():find("2871") and not Text():find("12404"), "wrong tier/level stone selected")
assert(mainButton.attributes.item1 == "item:2871", "main-hand action did not follow the suggested tier")
local previousScans = scans
enchantments[0] = {[0] = {hasEnchant = false}, [2] = {hasEnchant = true, enchantType = 2, enchantID = 14}}
Event("WEAPON_ENCHANT_CHANGED")
assert(not notice.shown, "sparse native enchant table did not suppress an existing stone")
enchantments[0] = {{hasEnchant = true, enchantType = 1, enchantID = 999},
    {hasEnchant = true, enchantType = 3, enchantID = 777}}
Event("WEAPON_ENCHANT_CHANGED")
assert(notice.shown, "permanent enchant or separate imbue incorrectly counted as a stone")
enchantments[0][3] = {hasEnchant = true, enchantType = 2, enchantID = 9999}
Event("WEAPON_ENCHANT_CHANGED")
assert(not notice.shown, "reminder suggested replacing a temporary oil/enhancement")
enchantments[0][3].hasEnchant = false; Event("WEAPON_ENCHANT_CHANGED")
assert(notice.shown and scans == previousScans, "expiry was missed or caused an unnecessary bag scan")
local previousWrites = writes
Event("WEAPON_ENCHANT_CHANGED")
assert(writes == previousWrites, "unchanged reminder was redrawn")
enchantments[0] = secret; Event("WEAPON_ENCHANT_CHANGED")
assert(not notice.shown, "restricted enchant table was read")
enchantments[0] = {{hasEnchant = secret}}; Event("WEAPON_ENCHANT_CHANGED")
assert(not notice.shown, "restricted enchant presence was used")
enchantments[0] = {{hasEnchant = true, enchantType = 2, enchantID = secret}}; Event("WEAPON_ENCHANT_CHANGED")
assert(not notice.shown, "restricted enchant ID was read")
enchantments[0] = {}
inventory = {2871, 3239}; weapons[17] = 106; Event("BAG_UPDATE_DELAYED")
assert(notice.shown and Text():find("Main hand:") and Text():find("Off hand:"), "dual-wield hands were not tracked separately")
assert(notice.width==340 and notice.height==110,"dual weapon actions lost their extra space")
assert(mainButton.shown and offButton.shown and offButton.attributes.item1 == "item:3239" and
    offButton.attributes["target-slot1"] == 17, "off-hand action used the wrong item or weapon slot")
enchantments[0] = {{hasEnchant = true, enchantType = 2, enchantID = 14}}
Event("WEAPON_ENCHANT_CHANGED")
assert(notice.shown and not Text():find("Main hand:") and Text():find("Off hand:"))
assert(notice.width==300 and notice.height==86 and offButton.point[4]==8,
    "off-hand-only reminder did not shrink and move its action to the left")
assert(not mainButton.shown and mainButton.attributes.item1 == nil and offButton.shown,
    "an already-enhanced hand retained a usable stone action")
combat = true; Event("PLAYER_REGEN_DISABLED")
assert(not notice.shown)
previousScans = scans; Event("BAG_UPDATE_DELAYED")
assert(scans == previousScans, "bags were scanned in combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
assert(notice.shown)
dead = true; Event("PLAYER_DEAD"); assert(not notice.shown)
dead = false; Event("PLAYER_ALIVE"); assert(notice.shown)
inventory = {}; Event("BAG_UPDATE_DELAYED"); assert(not notice.shown)
-- Usability follows the live item's required level, not just the baked-in tier.
enchantments[0] = {}; weapons[17] = 102; inventory = {2863}; Event("BAG_UPDATE_DELAYED")
assert(not notice.shown)
level = 40; Event("PLAYER_LEVEL_UP"); assert(notice.shown)
-- Loaded names replace the English fallback; missing data is requested once.
loading[287978] = true; inventory = {287978}; Event("BAG_UPDATE_DELAYED")
assert(notice.shown and Text():find("Rough Sharpening Stone") and requested[287978] == 1)
Event("BAG_UPDATE_DELAYED"); assert(requested[287978] == 1)
loading[287978] = false; Event("GET_ITEM_INFO_RECEIVED", 287978)
assert(Text():find("Localized Stone 287978"))
weapons[16] = 104; Event("PLAYER_EQUIPMENT_CHANGED", 16); assert(not notice.shown, "fishing pole prompted a weapon stone")
weapons[16] = 105; Event("PLAYER_EQUIPMENT_CHANGED", 16); assert(not notice.shown, "ranged weapon prompted a melee stone")
weapons[16] = secret; Event("PLAYER_EQUIPMENT_CHANGED", 16); assert(not notice.shown)
-- A dungeon-specific stone is suggested only in its supported instance.
weapons[16] = 100; inventory = {211845}; instance = 1; Event("PLAYER_ENTERING_WORLD")
assert(not notice.shown)
instance = 48; Event("PLAYER_ENTERING_WORLD"); assert(notice.shown)
instance = 1; Event("PLAYER_ENTERING_WORLD"); assert(not notice.shown)
local snoozeClock, wake = 200000, nil
function GetServerTime() return snoozeClock end
C_Timer.NewTimer = function(delay, callback)
    local timer = {delay = delay, callback = callback}
    function timer:Cancel() self.cancelled = true end
    wake = timer
    return timer
end
inventory = {2862}; Event("BAG_UPDATE_DELAYED"); assert(notice.shown)
for _, frame in ipairs(frames) do assert(frame.parent ~= notice or frame.text ~= "Snooze all 5m", "weapon card retained duplicate snooze") end
Suite.SnoozeReminders(); Flush()
assert(not notice.shown and wake.delay == 300)
previousScans = scans
inventory = {}; Event("BAG_UPDATE_DELAYED")
assert(scans == previousScans, "weapon reminder scanned bags while snoozed")
snoozeClock = snoozeClock + 300; wake.callback(); Flush()
assert(not notice.shown, "weapon reminder returned after the carried stone was consumed")
inventory = {2862}; Event("BAG_UPDATE_DELAYED"); assert(notice.shown)
Suite.SnoozeReminders(); Flush(); assert(not notice.shown)
Suite.ResumeReminders(false); Flush(); assert(notice.shown and wake.cancelled)
toggle(false)
previousScans, previousWrites = scans, writes
local previousReads = enchantReads
Event("BAG_UPDATE_DELAYED"); Event("WEAPON_ENCHANT_CHANGED")
assert(scans == previousScans and writes == previousWrites and enchantReads == previousReads)
print("PASS: carried weapon stones, weapon masks/levels, sparse enhancement data, dual wield, expiry, inventory changes, restrictions and zero polling.")
