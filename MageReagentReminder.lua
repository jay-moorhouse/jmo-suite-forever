local _, Suite = ...
local events = CreateFrame("Frame")
local enabled, queued, spellsDirty, watching = false, false, true, false
local reminder, details, icon
local displayedText, displayedIcon
local QueueRefresh
local families = {
    {item = 17031, label = "Rune of Teleportation", spells = {3561, 3562, 3563, 3565, 3566, 3567, 53140}},
    {item = 17032, label = "Rune of Portals", spells = {10059, 11416, 11417, 11418, 11419, 11420}},
}
local known = {}
local REAGENT_ECONOMY = 1262638 -- Mage's active no-reagent-cost aura.

local function Readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function KnowsSpell(id)
    local check = C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown
    if check then
        local value = check(id)
        if Readable(value) and value == true then return true end
    end
    local name = Suite.GetSpellName(id)
    if Readable(name) and type(name) == "string" and C_SpellBook and C_SpellBook.FindSpellBookSlotForSpell then
        local slot = C_SpellBook.FindSpellBookSlotForSpell(name, false, true, false, false)
        return Readable(slot) and type(slot) == "number"
    end
    return false
end

local function Discover()
    spellsDirty = false
    wipe(known)
    local _, class = UnitClass("player")
    if not Readable(class) or class ~= "MAGE" then return end
    for _, family in ipairs(families) do
        for _, id in ipairs(family.spells) do
            if KnowsSpell(id) then known[#known + 1] = family; break end
        end
    end
end

local function Hide()
    if reminder and reminder:IsShown() then reminder:Hide() end
end

local function CreateReminder()
    reminder = CreateFrame("Frame", "JmoSuiteMageReagentReminder", UIParent, "BackdropTemplate")
    reminder:SetSize(300, 112)
    reminder:SetPoint("TOP", UIParent, "CENTER", 330, -250)
    reminder:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    reminder:SetBackdropColor(0, 0, 0, 0.85)
    reminder:SetBackdropBorderColor(0.6, 0.45, 0.1, 1)
    icon = reminder:CreateTexture(nil, "ARTWORK")
    icon:SetSize(40, 40)
    icon:SetPoint("TOPLEFT", 9, -9)
    local heading = reminder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetPoint("TOPLEFT", 59, -12)
    heading:SetTextColor(1, 1, 1)
    heading:SetText("Out of mage reagents")
    details = reminder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    details:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -7)
    details:SetPoint("RIGHT", reminder, "RIGHT", -9, 0)
    details:SetJustifyH("LEFT")
    details:SetTextColor(1, 1, 1)
    Suite.AddReminderSnoozeButton(reminder)
    reminder:Hide()
end

local function Refresh()
    if not enabled or InCombatLockdown() or Suite.RemindersSnoozed() then Hide(); return end
    local dead = UnitIsDeadOrGhost("player")
    if not Readable(dead) or dead then Hide(); return end
    if spellsDirty then Discover() end
    if #known == 0 then
        if watching then Suite.UnwatchPlayerBuffs("mageReagents"); watching = false end
        Hide(); return
    end
    if not watching then Suite.WatchPlayerBuffs("mageReagents", QueueRefresh); watching = true end
    local buffs = Suite.GetPlayerBuffs()
    if not buffs or buffs.ids[REAGENT_ECONOMY] then Hide(); return end
    local countItems = C_Item and C_Item.GetItemCount or GetItemCount
    if not countItems then Hide(); return end
    local missing, first = {}, nil
    for _, family in ipairs(known) do
        -- Only carried items count: bank/reagent-bank/account-bank stock cannot be cast with.
        local count = countItems(family.item, false, false, false, false)
        if Readable(count) and type(count) == "number" and count == 0 then
            local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(family.item)
            if not Readable(name) or type(name) ~= "string" or name == "" then name = family.label end
            missing[#missing + 1] = name
            first = first or family.item
        end
    end
    if #missing == 0 then Hide(); return end
    if not reminder then CreateReminder() end
    local text = table.concat(missing, "\n")
    if displayedText ~= text then details:SetText(text); displayedText = text end
    if displayedIcon ~= first then
        local texture = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(first)
        if not Readable(texture) then texture = nil end
        icon:SetTexture(texture or 134419)
        displayedIcon = first
    end
    if not reminder:IsShown() then reminder:Show() end
end

QueueRefresh = function()
    if queued then return end
    queued = true
    C_Timer.After(0, function() queued = false; Refresh() end)
end

events:SetScript("OnEvent", function(_, event)
    if event == "SPELLS_CHANGED" or event == "PLAYER_ENTERING_WORLD" then spellsDirty = true end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_DEAD" then Hide()
    else QueueRefresh() end
end)

Suite.RegisterFeature("mageReagentReminder", "Mage teleport / portal reagent reminder",
    "Warn when you know a Teleport or Portal spell but carry no matching runes. Checks each reagent separately. Hidden during combat, death, reminder snooze and active mage Reagent Economy.",
    function(value)
        enabled = value
        events:UnregisterAllEvents()
        Suite.UnwatchPlayerBuffs("mageReagents")
        watching = false
        if enabled then
            for _, event in ipairs({"PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "BAG_UPDATE_DELAYED",
                "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
                "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST"}) do events:RegisterEvent(event) end
            spellsDirty = true
            QueueRefresh()
        else Hide() end
    end)
Suite.RegisterReminderSnooze("mageReagentReminder", QueueRefresh)
