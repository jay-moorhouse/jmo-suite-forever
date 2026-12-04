-- Known foods use an item-ID lookup; unfamiliar foods use a cached tooltip fallback.
local _, Suite = ...
local enabled = false
local events = CreateFrame("Frame")
local reminder, icon, foodText, eatButton
local function HideReminder()
    -- The secure driver owns combat hiding once an item action is attached.
    if reminder and not InCombatLockdown() and reminder:IsShown() then reminder:Hide() end
end
local candidate
local bagsDirty = true
local queued = false
local watchingBuffs = false
local QueueRefresh
local displayedName, displayedIcon
local confirmedFood, requested = {}, {}
local pendingTooltips = {}
local foodTypes, itemDetails = {}, {}
local normalizedSpellNames = {}

local function Readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function Plain(value)
    if not Readable(value) or type(value) ~= "string" then return "" end
    return value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]+:", ""):gsub("|r", ""):gsub("%-", " "):lower()
end

local function SpellName(id, fallback)
    if normalizedSpellNames[id] then return normalizedSpellNames[id] end
    local name = Suite.GetSpellName(id)
    if Readable(name) and type(name) == "string" and name ~= "" then
        name = Plain(name)
        normalizedSpellNames[id] = name
        return name
    end
    return fallback
end

local function WellFedName()
    return SpellName(19705, "well fed")
end

local function IsFoodType(itemID)
    if Suite.WellFedItems[itemID] then return true end
    if foodTypes[itemID] ~= nil then return foodTypes[itemID] end
    if not C_Item or not C_Item.GetItemInfoInstant then return false end
    local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
    if not Readable(classID) or not Readable(subclassID) or type(classID) ~= "number" or type(subclassID) ~= "number" then return false end
    local food = classID == 0 and subclassID == 5
    foodTypes[itemID] = food
    return food
end

local function IsBuffFood(bag, slot, itemID)
    if Suite.WellFedItems[itemID] then return true end
    if confirmedFood[itemID] ~= nil then return confirmedFood[itemID] end
    if not C_Item or not C_Item.GetItemInfoInstant or not C_TooltipInfo or not C_TooltipInfo.GetBagItem then return false end
    if not IsFoodType(itemID) then return false end
    local tooltip = C_TooltipInfo.GetBagItem(bag, slot)
    if not Readable(tooltip) or type(tooltip) ~= "table" or not Readable(tooltip.lines) or type(tooltip.lines) ~= "table" then return false end
    local buffName = WellFedName()
    for _, line in ipairs(tooltip.lines) do
        if Readable(line) and type(line) == "table" then
            if Plain(line.leftText):find(buffName, 1, true) or Plain(line.rightText):find(buffName, 1, true) then
                confirmedFood[itemID] = true
                return true
            end
        end
    end
    local dataID = tooltip.dataInstanceID
    if Readable(dataID) and type(dataID) == "number" then
        pendingTooltips[dataID] = itemID
        -- A tooltip update invalidates this negative result if it was loading.
        confirmedFood[itemID] = false
    end
    return false
end

local function RequestItem(itemID)
    if requested[itemID] or not C_Item or not C_Item.RequestLoadItemDataByID then return end
    requested[itemID] = true
    C_Item.RequestLoadItemDataByID(itemID)
end

local function ScanBags()
    candidate = nil
    bagsDirty = false
    if not C_Container or not C_Container.GetContainerItemInfo or not C_Item or not C_Item.GetItemInfo then return end
    local level = UnitLevel("player")
    if not Readable(level) or type(level) ~= "number" then return end
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        local slots = C_Container.GetContainerNumSlots(bag)
        if Readable(slots) and type(slots) == "number" then
            for slot = 1, slots do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if Readable(info) and type(info) == "table" then
                    local id, count = info.itemID, info.stackCount
                    if Readable(id) and type(id) == "number" and Readable(count) and type(count) == "number" and count > 0 and IsFoodType(id) then
                        local data = itemDetails[id]
                        if not data then
                            local name, _, _, _, minimumLevel = C_Item.GetItemInfo(id)
                            if Readable(name) and type(name) == "string" and Readable(minimumLevel) and type(minimumLevel) == "number" then
                                data = {name = name, level = minimumLevel}
                                itemDetails[id] = data
                            end
                        end
                        local name, minimumLevel = data and data.name, data and data.level
                        if Readable(name) and Readable(minimumLevel) and
                            (type(name) ~= "string" or type(minimumLevel) ~= "number") then RequestItem(id) end
                        if Readable(name) and type(name) == "string" and Readable(minimumLevel) and
                            type(minimumLevel) == "number" and minimumLevel <= level and IsBuffFood(bag, slot, id) then
                            local texture = info.iconFileID
                            if not Readable(texture) then texture = nil end
                            candidate = { name = name, icon = texture or 134062, id = id }
                            return
                        end
                    end
                end
            end
        end
    end
end

local function BuffSuppressesReminder()
    local buffs = Suite.GetPlayerBuffs()
    if not buffs then return true end
    local wellFed, food, refreshment = WellFedName(), SpellName(433, "food"), SpellName(57073, "refreshment")
    for auraName in pairs(buffs.names) do
        local name = Plain(auraName)
        if name:find(wellFed, 1, true) or name == food or name == refreshment then return true end
    end
    return false
end

local function CreateReminder()
    reminder = CreateFrame("Frame", "JmoSuiteFoodReminder", UIParent, "BackdropTemplate,SecureHandlerStateTemplate")
    Suite.PrepareReminderActions(reminder)
    reminder:SetSize(300, 86)
    Suite.AnchorReminder(reminder, 2)
    Suite.StylePanel(reminder)
    icon = reminder:CreateTexture(nil, "ARTWORK")
    Suite.StyleIcon(icon, reminder)
    icon:SetSize(40, 40)
    icon:SetPoint("TOPLEFT", 9, -9)
    local label = reminder:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    label:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -2)
    label:SetTextColor(1, 1, 1)
    label:SetText("Eat for Well Fed")
    Suite.AccentText(label)
    foodText = reminder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    foodText:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -6)
    foodText:SetPoint("RIGHT", reminder, "RIGHT", -9, 0)
    foodText:SetJustifyH("LEFT")
    foodText:SetTextColor(1, 1, 1)
    Suite.TrackReminderFrame(reminder)
    eatButton = Suite.CreateButton("JmoSuiteEatButton", reminder, true)
    eatButton:SetSize(90, 20)
    eatButton:SetPoint("BOTTOMLEFT", reminder, "BOTTOMLEFT", 8, 6)
    eatButton:SetText("Eat")
    Suite.StylePrimaryButton(eatButton)
    Suite.SetButtonTooltip(eatButton, function() return "Eat " .. (displayedName or "suggested food") end)
    eatButton:RegisterForClicks("AnyUp", "AnyDown")
    eatButton:SetAttribute("type1", "item")
    reminder:Hide()
end

local function Refresh()
    if not enabled or InCombatLockdown() then
        HideReminder()
        return
    end
    if Suite.RemindersSnoozed() then
        if watchingBuffs then Suite.UnwatchPlayerBuffs("food"); watchingBuffs = false end
        HideReminder()
        return
    end
    local dead = UnitIsDeadOrGhost("player")
    if not Readable(dead) or dead then
        HideReminder()
        return
    end
    if bagsDirty then ScanBags() end
    if not candidate then
        if watchingBuffs then Suite.UnwatchPlayerBuffs("food"); watchingBuffs = false end
        HideReminder()
        return
    end
    if not watchingBuffs then Suite.WatchPlayerBuffs("food", QueueRefresh); watchingBuffs = true end
    if BuffSuppressesReminder() then
        HideReminder()
        return
    end
    if not reminder then CreateReminder() end
    if displayedIcon ~= candidate.icon then icon:SetTexture(candidate.icon); displayedIcon = candidate.icon end
    if displayedName ~= candidate.name then foodText:SetText(candidate.name); displayedName = candidate.name end
    eatButton:SetAttribute("item1", "item:" .. candidate.id)
    if not reminder:IsShown() then reminder:Show() end
end

QueueRefresh = function()
    if queued then return end
    queued = true
    C_Timer.After(0, function() queued = false; Refresh() end)
end

events:SetScript("OnEvent", function(_, event, unit)
    if event == "TOOLTIP_DATA_UPDATE" then
        if not Readable(unit) or not pendingTooltips[unit] then return end
        confirmedFood[pendingTooltips[unit]] = nil
        pendingTooltips[unit] = nil
        bagsDirty = true
    end
    if event == "BAG_UPDATE_DELAYED" or event == "GET_ITEM_INFO_RECEIVED" or
        event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LEVEL_UP" then bagsDirty = true end
    if event == "PLAYER_REGEN_DISABLED" then
        HideReminder()
    else
        QueueRefresh()
    end
end)

Suite.RegisterFeature("foodReminder", "Well Fed food reminder",
    "Remind you when Well Fed is missing and your bags contain level-appropriate buff food. Click Eat to use the suggested food. Hidden during combat and death.",
    function(value)
        enabled = value
        events:UnregisterAllEvents()
        Suite.UnwatchPlayerBuffs("food")
        watchingBuffs = false
        if enabled then
            for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED",
                "PLAYER_LEVEL_UP", "TOOLTIP_DATA_UPDATE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
                "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do events:RegisterEvent(event) end
            bagsDirty = true
            QueueRefresh()
        elseif reminder then
            HideReminder()
        end
    end)

Suite.RegisterReminderSnooze("foodReminder", QueueRefresh)
