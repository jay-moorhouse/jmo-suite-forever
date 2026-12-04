-- Item IDs, levels, weapon masks and enchant IDs from client build 1.60.1.71091:
-- https://wago.tools/db2 (ItemSparse, SpellEquippedItems, ItemEffect, SpellEffect).
-- Grinding stones are reagents; usable blunt-weapon consumables are weightstones.
local _, Suite = ...
local enabled, queued, bagsDirty = false, false, true
local events = CreateFrame("Frame")
local reminder, icon, details
local actionButtons = {}
local owned, names, weaponKinds, requested = {}, {}, {}, {}
local shownText, shownIcon
local instanceID
local SHARP, BLUNT, MELEE = 33219, 9264, 42483
local stones = {
    [2862] = {SHARP, 1, 1, "Rough Sharpening Stone"},
    [287978] = {SHARP, 1, 1, "Rough Sharpening Stone"},
    [2863] = {SHARP, 5, 2, "Coarse Sharpening Stone"},
    [2871] = {SHARP, 15, 3, "Heavy Sharpening Stone"},
    [7964] = {SHARP, 25, 4, "Solid Sharpening Stone"},
    [12404] = {SHARP, 35, 5, "Dense Sharpening Stone"},
    [3239] = {BLUNT, 1, 1, "Rough Weightstone"},
    [3240] = {BLUNT, 5, 2, "Coarse Weightstone"},
    [3241] = {BLUNT, 15, 3, "Heavy Weightstone"},
    [7965] = {BLUNT, 25, 4, "Solid Weightstone"},
    [12643] = {BLUNT, 35, 5, "Dense Weightstone"},
    [18262] = {MELEE, 50, 6, "Elemental Sharpening Stone"},
    [287980] = {MELEE, 1, 6, "Elemental Sharpening Stone"},
    [23122] = {MELEE, 50, 0, "Consecrated Sharpening Stone"},
    [211845] = {MELEE, 0, 0, "Blackfathom Sharpening Stone", 48},
}
local stoneEnchants = {[40] = true, [13] = true, [14] = true, [483] = true, [1643] = true,
    [19] = true, [20] = true, [21] = true, [484] = true, [1703] = true,
    [2506] = true, [2684] = true, [7098] = true}
local function Readable(value) return not issecretvalue or not issecretvalue(value) end
local function Hide() if reminder and not InCombatLockdown() and reminder:IsShown() then reminder:Hide() end end
local function RequestItem(id)
    if requested[id] ~= nil or not C_Item.RequestLoadItemDataByID then return end
    requested[id] = true
    C_Item.RequestLoadItemDataByID(id)
end
local function ScanBags()
    bagsDirty = false
    wipe(owned)
    if not C_Container or not C_Container.GetContainerItemInfo or not C_Container.GetContainerNumSlots then return end
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        local slots = C_Container.GetContainerNumSlots(bag)
        if Readable(slots) and type(slots) == "number" then
            for slot = 1, slots do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if Readable(info) and type(info) == "table" then
                    local id, count = info.itemID, info.stackCount
                    if Readable(id) and type(id) == "number" and stones[id] and not owned[id] and
                        Readable(count) and type(count) == "number" and count > 0 then
                        if not names[id] and C_Item.GetItemInfo then
                            local name, _, _, _, level = C_Item.GetItemInfo(id)
                            if Readable(name) and type(name) == "string" and name ~= "" then
                                names[id] = {name = name, level = Readable(level) and type(level) == "number" and level or stones[id][2]}
                            else RequestItem(id) end
                        end
                        local texture = info.iconFileID
                        owned[id] = {id = id, name = names[id] and names[id].name or stones[id][4],
                            level = names[id] and names[id].level or stones[id][2],
                            icon = Readable(texture) and texture or 134422}
                    end
                end
            end
        end
    end
end
local function InMask(mask, subclass)
    return math.floor(mask / 2 ^ subclass) % 2 == 1
end
local function WeaponKind(slot)
    local id = GetInventoryItemID("player", slot)
    if not Readable(id) or type(id) ~= "number" or id <= 0 then return nil end
    if weaponKinds[id] ~= nil then return weaponKinds[id] or nil end
    local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(id)
    if not Readable(class) or not Readable(subclass) or type(class) ~= "number" or type(subclass) ~= "number" then
        RequestItem(id); return nil
    end
    if class ~= 2 or subclass < 0 or subclass > 31 or not InMask(MELEE, subclass) then
        weaponKinds[id] = false; return nil
    end
    weaponKinds[id] = subclass
    return subclass
end
local function BestStone(subclass, level)
    local best, bestRank
    for id, item in pairs(owned) do
        local stone = stones[id]
        local allowed = true
        if stone[5] then
            if instanceID == nil then
                local value = GetInstanceInfo and select(8, GetInstanceInfo())
                instanceID = Readable(value) and type(value) == "number" and value or false
            end
            allowed = instanceID == stone[5]
        end
        if allowed and item.level <= level and InMask(stone[1], subclass) and
            (not bestRank or stone[3] > bestRank) then best, bestRank = item, stone[3] end
    end
    return best
end
local function HasEnhancement(slot)
    local info = C_Item.GetWeaponEnchantInfo(slot)
    if not Readable(info) or type(info) ~= "table" then return nil end
    for _, enchant in pairs(info) do
        if not Readable(enchant) or type(enchant) ~= "table" or not Readable(enchant.hasEnchant) or
            type(enchant.hasEnchant) ~= "boolean" then return nil end
        if enchant.hasEnchant then
            local kind, id = enchant.enchantType, enchant.enchantID
            if not Readable(kind) or not Readable(id) or type(kind) ~= "number" or type(id) ~= "number" then return nil end
            -- Temporary consumables share a slot (stones/oils). Imbues such as
            -- poisons are separate in Forever and do not prove a stone is present.
            if kind == Enum.ItemEnchantType.Temporary or stoneEnchants[id] then return true end
        end
    end
    return false
end
local function CreateReminder()
    reminder = CreateFrame("Frame", "JmoSuiteWeaponStoneReminder", UIParent, "BackdropTemplate,SecureHandlerStateTemplate")
    Suite.PrepareReminderActions(reminder)
    reminder:SetSize(300, 86)
    -- Shared reminder window stacks this card with the other visible reminders.
    Suite.AnchorReminder(reminder, 4)
    Suite.StylePanel(reminder)
    icon = reminder:CreateTexture(nil, "ARTWORK")
    Suite.StyleIcon(icon, reminder)
    icon:SetSize(40, 40); icon:SetPoint("TOPLEFT", 9, -10)
    local heading = reminder:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 59, -11)
    heading:SetTextColor(1, 1, 1); heading:SetText("Apply a weapon stone")
    Suite.AccentText(heading)
    details = reminder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    details:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -7)
    details:SetPoint("RIGHT", reminder, "RIGHT", -9, 0)
    details:SetJustifyH("LEFT"); details:SetTextColor(1, 1, 1)
    Suite.TrackReminderFrame(reminder)
    for index, slot in ipairs({16, 17}) do
        local button = Suite.CreateButton("JmoSuiteWeaponStoneButton" .. slot, reminder, true)
        button:SetSize(90, 20)
        button:SetPoint("BOTTOMLEFT", reminder, "BOTTOMLEFT", 8 + (index - 1) * 96, 6)
        button:SetText(slot == 16 and "Main hand" or "Off hand")
        Suite.StylePrimaryButton(button)
        Suite.SetButtonTooltip(button, slot == 16 and "Apply stone to main hand" or "Apply stone to off hand",
            "Uses the stone suggested above, only for a weapon without a temporary enhancement.")
        button:RegisterForClicks("AnyUp", "AnyDown")
        button:SetAttribute("type1", "item")
        button:SetAttribute("target-slot1", slot)
        button:Hide()
        actionButtons[slot] = button
    end
    reminder:Hide()
end
local function Refresh()
    if not enabled or InCombatLockdown() or Suite.RemindersSnoozed() then Hide(); return end
    local dead = UnitIsDeadOrGhost("player")
    if not Readable(dead) or dead then Hide(); return end
    if not C_Item or not C_Item.GetItemInfoInstant or not C_Item.GetWeaponEnchantInfo or not GetInventoryItemID or
        not Enum or not Enum.WeaponSlot or not Enum.ItemEnchantType or not Enum.ItemEnchantType.Temporary or
        not Enum.WeaponSlot.MainHand or not Enum.WeaponSlot.OffHand then Hide(); return end
    if bagsDirty then ScanBags() end
    if not next(owned) then Hide(); return end
    local level = UnitLevel("player")
    if not Readable(level) or type(level) ~= "number" then Hide(); return end
    local lines, texture, actions = {}, nil, {}
    for _, hand in ipairs({{16, Enum.WeaponSlot.MainHand, "Main hand"}, {17, Enum.WeaponSlot.OffHand, "Off hand"}}) do
        local subclass = WeaponKind(hand[1])
        local item = subclass and BestStone(subclass, level)
        if item and HasEnhancement(hand[2]) == false then
            lines[#lines + 1] = hand[3] .. ": " .. item.name
            texture = texture or item.icon
            actions[hand[1]] = item.id
        end
    end
    if #lines == 0 then Hide(); return end
    if not reminder then CreateReminder() end
    local dual = not not (actions[16] and actions[17])
    if reminder.dualStoneActions ~= dual then
        reminder:SetSize(dual and 340 or 300, dual and 110 or 86)
        reminder.dualStoneActions = dual
    end
    for slot, button in pairs(actionButtons) do
        local id = actions[slot]
        if button.stoneID ~= id then
            button:SetAttribute("item1", id and "item:" .. id or nil)
            button.stoneID = id
        end
        if id then
            local x = dual and slot == 17 and 104 or 8
            if button.stoneX ~= x then
                button:ClearAllPoints()
                button:SetPoint("BOTTOMLEFT", reminder, "BOTTOMLEFT", x, 6)
                button.stoneX = x
            end
            if not button:IsShown() then button:Show() end
        elseif button:IsShown() then button:Hide() end
    end
    local text = table.concat(lines, "\n")
    if shownText ~= text then details:SetText(text); shownText = text end
    if shownIcon ~= texture then icon:SetTexture(texture); shownIcon = texture end
    if not reminder:IsShown() then reminder:Show() end
end
local function Queue()
    if queued then return end
    queued = true
    C_Timer.After(0, function() queued = false; Refresh() end)
end
events:SetScript("OnEvent", function(_, event, value)
    if event == "PLAYER_REGEN_DISABLED" then Hide(); return end
    if event == "UNIT_INVENTORY_CHANGED" and value ~= "player" then return end
    if event == "PLAYER_EQUIPMENT_CHANGED" and value ~= 16 and value ~= 17 then return end
    if event == "GET_ITEM_INFO_RECEIVED" then
        if not Readable(value) or type(value) ~= "number" or (not stones[value] and requested[value] == nil) then return end
        requested[value] = false
        bagsDirty = true
    elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_LEVEL_UP" or event == "PLAYER_ENTERING_WORLD" then
        bagsDirty = true
        if event == "PLAYER_ENTERING_WORLD" then instanceID = nil end
    end
    -- Keep dirty bag/item state, but don't schedule refreshes for combat-time
    -- weapon charge/enchant updates. PLAYER_REGEN_ENABLED reads the final state.
    if InCombatLockdown() then return end
    Queue()
end)
Suite.RegisterFeature("weaponStoneReminder", "Sharpening stone / weightstone reminder",
    "Remind you to apply a carried, usable stone to an unenhanced main/off-hand weapon. Click Main hand or Off hand to apply it. Checks weapon type and level; hides in combat and death and preserves existing temporary enhancements.",
    function(value)
        enabled = value
        events:UnregisterAllEvents()
        if enabled then
            events:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
            for _, event in ipairs({"BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "WEAPON_ENCHANT_CHANGED",
                "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_DISABLED",
                "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST"}) do events:RegisterEvent(event) end
            bagsDirty = true
            Queue()
        else Hide() end
    end)

Suite.RegisterReminderSnooze("weaponStoneReminder", Queue)
