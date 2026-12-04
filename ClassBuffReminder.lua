-- Spell families accept any rank and equivalent group/self buffs.
local _, Suite = ...
local enabled, queued, spellsDirty = false, false, true
local events = CreateFrame("Frame")
local reminder, icon, details, castButton, displayedSpell
local function HideReminder()
    if reminder and not InCombatLockdown() and reminder:IsShown() then reminder:Hide() end
end
local knownGroups = {}
local missingGroups = {}
local displayedLabels, displayedIcon
local watchingBuffs = false
local QueueRefresh
local families = {
    MAGE = {
        { label = "Intellect", spells = {1459, 23028, 61024, 61316} },
        { label = "Mage armor (any)", spells = {168, 7302, 6117, 30482}, choice = true },
    },
    PRIEST = {
        { label = "Fortitude", spells = {1243, 21562} },
        { label = "Inner Fire / Inner Will", spells = {588, 73413}, choice = true },
        { label = "Divine Spirit", spells = {14752, 27681} },
        { label = "Shadow Protection", spells = {976, 27683} },
    },
    DRUID = {
        { label = "Mark / Gift of the Wild", spells = {1126, 21849} },
        { label = "Thorns", spells = {467} },
    },
    WARLOCK = {
        { label = "Warlock armor (any)", spells = {687, 706, 28176}, choice = true },
    },
}

local function Readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function SpellName(id)
    local name = Suite.GetSpellName(id)
    if Readable(name) and type(name) == "string" and name ~= "" then return name end
end

local function KnowsSpell(id, name)
    local check = C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown
    if check then
        local known = check(id)
        if Readable(known) and known == true then return true end
    end
    -- Classic spellbooks may keep only the highest rank. Match the localized
    -- name, excluding future/unlearned and inactive-specialization entries.
    if name and C_SpellBook and C_SpellBook.FindSpellBookSlotForSpell then
        local slot = C_SpellBook.FindSpellBookSlotForSpell(name, false, true, false, false)
        return Readable(slot) and type(slot) == "number"
    end
    return false
end

local function DiscoverSpells()
    spellsDirty = false
    knownGroups = {}
    local _, class = UnitClass("player")
    if not Readable(class) or type(class) ~= "string" then return end
    if type(JmoSuiteCharDB) ~= "table" then JmoSuiteCharDB = {} end
    if type(JmoSuiteCharDB.classBuffChoices) ~= "table" then JmoSuiteCharDB.classBuffChoices = {} end
    for _, family in ipairs(families[class] or {}) do
        local group = {label = family.label, names = {}, ids = {}, learnedNames = {}, choice = family.choice, key = family.spells[1]}
        local learned
        for _, id in ipairs(family.spells) do
            local ranks = Suite.IndicatorSpellAliases and Suite.IndicatorSpellAliases[id] or {id}
            local learnedRank
            for _, rank in ipairs(ranks) do
                local name = SpellName(rank)
                group.ids[rank] = true
                if name then group.names[name] = true end
                if KnowsSpell(rank, name) then
                    learnedRank = learnedRank or rank
                    if name then group.learnedNames[name] = true end
                end
            end
            if learnedRank then
                learned = family.choice and learnedRank or learned or learnedRank
            end
        end
        if learned then
            group.cast = SpellName(learned) or learned
            local preferred = JmoSuiteCharDB.classBuffChoices[group.key]
            if group.choice and group.learnedNames[preferred] then group.cast = preferred end
            local texture = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(group.cast)
            group.icon = Readable(texture) and texture or 136116
            knownGroups[#knownGroups + 1] = group
        end
    end
end

local function MissingBuffs()
    wipe(missingGroups)
    if #knownGroups == 0 then return missingGroups end
    local buffs = Suite.GetPlayerBuffs()
    if not buffs then return missingGroups end
    local names, ids = buffs.names, buffs.ids
    for _, group in ipairs(knownGroups) do
        local present = false
        for name in pairs(group.names) do
            if names[name] then
                present = true
                if group.choice and group.learnedNames[name] then
                    group.cast = name
                    local texture = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(name)
                    if Readable(texture) and texture then group.icon=texture end
                    JmoSuiteCharDB.classBuffChoices[group.key] = name
                end
                break
            end
        end
        if not present then
            for id in pairs(group.ids) do if ids[id] then present = true; break end end
        end
        if not present then missingGroups[#missingGroups + 1] = group end
    end
    return missingGroups
end

local function CreateReminder()
    reminder = CreateFrame("Frame", "JmoSuiteClassBuffReminder", UIParent, "BackdropTemplate,SecureHandlerStateTemplate")
    Suite.PrepareReminderActions(reminder)
    reminder:SetSize(300, 104)
    Suite.AnchorReminder(reminder, 3)
    Suite.StylePanel(reminder)
    icon = reminder:CreateTexture(nil, "ARTWORK")
    Suite.StyleIcon(icon, reminder)
    icon:SetSize(40, 40)
    icon:SetPoint("TOPLEFT", 9, -9)
    local heading = reminder:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 59, -11)
    heading:SetTextColor(1, 1, 1)
    heading:SetText("Missing class buffs")
    Suite.AccentText(heading)
    details = reminder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    details:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -7)
    details:SetPoint("RIGHT", reminder, "RIGHT", -9, 0)
    details:SetJustifyH("LEFT")
    details:SetTextColor(1, 1, 1)
    Suite.TrackReminderFrame(reminder)
    castButton = Suite.CreateButton("JmoSuiteClassBuffCastButton", reminder, true)
    castButton:SetSize(150, 20)
    castButton:SetPoint("BOTTOMLEFT", reminder, "BOTTOMLEFT", 8, 6)
    castButton:SetText("Cast next buff")
    Suite.StylePrimaryButton(castButton)
    Suite.SetButtonTooltip(castButton, function() return "Cast " .. tostring(displayedSpell or "buff") .. " on yourself" end,
        "One cast per click. Armor reminders remember the last learned armor buff seen on you.")
    castButton:RegisterForClicks("AnyUp", "AnyDown")
    castButton:SetAttribute("type1", "spell")
    castButton:SetAttribute("unit", "player")
    reminder:Hide()
end

local function Refresh()
    if not enabled or InCombatLockdown() then
        HideReminder()
        return
    end
    if Suite.RemindersSnoozed() then
        if watchingBuffs then Suite.UnwatchPlayerBuffs("class"); watchingBuffs = false end
        HideReminder()
        return
    end
    local dead = UnitIsDeadOrGhost("player")
    if not Readable(dead) or dead then
        HideReminder()
        return
    end
    if spellsDirty then DiscoverSpells() end
    if #knownGroups == 0 then
        if watchingBuffs then Suite.UnwatchPlayerBuffs("class"); watchingBuffs = false end
        HideReminder()
        return
    end
    if not watchingBuffs then Suite.WatchPlayerBuffs("class", QueueRefresh); watchingBuffs = true end
    local missing = MissingBuffs()
    if #missing == 0 then
        HideReminder()
        return
    end
    if not reminder then CreateReminder() end
    -- A localized, rankless name casts the highest learned rank of this spell.
    if displayedSpell ~= missing[1].cast then
        castButton:SetAttribute("spell1", missing[1].cast)
        displayedSpell = missing[1].cast
    end
    local labels = {}
    for _, group in ipairs(missing) do labels[#labels + 1] = group.label end
    if displayedIcon ~= missing[1].icon then icon:SetTexture(missing[1].icon); displayedIcon = missing[1].icon end
    local labelText = table.concat(labels, "\n")
    if displayedLabels ~= labelText then
        details:SetText(labelText)
        reminder:SetHeight(86 + (#missing - 1) * 16)
        displayedLabels = labelText
    end
    if not reminder:IsShown() then reminder:Show() end
end

QueueRefresh = function()
    if queued then return end
    queued = true
    C_Timer.After(0, function() queued = false; Refresh() end)
end

events:SetScript("OnEvent", function(_, event, unit)
    if event == "SPELLS_CHANGED" or event == "PLAYER_ENTERING_WORLD" or
        event == "PLAYER_SPECIALIZATION_CHANGED" then spellsDirty = true end
    if event == "PLAYER_REGEN_DISABLED" then
        HideReminder()
    else
        QueueRefresh()
    end
end)

Suite.RegisterFeature("classBuffReminder", "Class buff reminders",
    "Out-of-combat reminders for learned self buffs: mage Intellect/armor, priest buffs, druid Mark/Thorns and warlock armor. Click Cast next buff to buff yourself. Any rank or equivalent group buff counts.",
    function(value)
        enabled = value
        events:UnregisterAllEvents()
        Suite.UnwatchPlayerBuffs("class")
        watchingBuffs = false
        if enabled then
            for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
                "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD",
                "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do events:RegisterEvent(event) end
            spellsDirty = true
            QueueRefresh()
        elseif reminder then
            HideReminder()
        end
    end)

Suite.RegisterReminderSnooze("classBuffReminder", QueueRefresh)
