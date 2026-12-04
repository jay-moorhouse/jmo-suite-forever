-- The minimap tracking menu is authoritative; tracking need not be an aura.
local _, Suite = ...
local enabled, queued = false, false
local events = CreateFrame("Frame")
local reminder, icon, heading, details
local trackingButtons = {}
local QueueRefresh
local finders = { [2383] = "Find Herbs", [2580] = "Find Minerals" }

local function Readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function MissingTracking()
    local missing = {}
    if not C_Minimap or not C_Minimap.GetNumTrackingTypes or not C_Minimap.GetTrackingInfo then return missing end
    local count = C_Minimap.GetNumTrackingTypes()
    if not Readable(count) or type(count) ~= "number" then return missing end
    for index = 1, count do
        local info = C_Minimap.GetTrackingInfo(index)
        if Readable(info) and type(info) == "table" then
            local spell = info.spellID
            -- An entry in this player's tracking menu establishes availability.
            if Readable(spell) and type(spell) == "number" and finders[spell] then
                -- Herbs and minerals are alternatives, not simultaneous requirements.
                -- An unreadable flag cannot establish that all gathering tracking is off.
                if not Readable(info.active) or info.active ~= false then return {} end
                local name, texture = info.name, info.texture
                if not Readable(name) or type(name) ~= "string" or name == "" then name = finders[spell] end
                if not Readable(texture) then texture = nil end
                missing[#missing + 1] = { name = name, icon = texture or 136025, index = index, spell = spell }
            end
        end
    end
    return missing
end

local function CreateReminder()
    reminder = CreateFrame("Frame", "JmoSuiteTrackingReminder", UIParent, "BackdropTemplate")
    reminder:SetSize(300, 86)
    Suite.AnchorReminder(reminder, 5)
    Suite.StylePanel(reminder)
    icon = reminder:CreateTexture(nil, "ARTWORK")
    Suite.StyleIcon(icon, reminder)
    icon:SetSize(40, 40)
    icon:SetPoint("TOPLEFT", 9, -10)
    heading = reminder:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 59, -11)
    heading:SetPoint("RIGHT", reminder, "RIGHT", -9, 0)
    heading:SetJustifyH("LEFT")
    heading:SetTextColor(1, 1, 1)
    Suite.AccentText(heading)
    details = reminder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    details:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -7)
    details:SetPoint("RIGHT", reminder, "RIGHT", -9, 0)
    details:SetJustifyH("LEFT")
    details:SetTextColor(1, 1, 1)
    Suite.TrackReminderFrame(reminder)
    for index, spell in ipairs({2383, 2580}) do
        local button = Suite.CreateButton(spell == 2383 and "JmoSuiteEnableTrackingButton" or "JmoSuiteTrackMineralsButton", reminder)
        button:SetSize(90, 20)
        button:SetPoint("BOTTOMLEFT", reminder, "BOTTOMLEFT", 8 + (index-1)*96, 6)
        button:SetText(spell == 2383 and "Herbs" or "Minerals")
        Suite.StylePrimaryButton(button)
        Suite.SetButtonTooltip(button, "Enable " .. finders[spell], "Only one gathering tracking mode can be active at a time.")
        button:SetScript("OnClick", function()
            if not enabled or InCombatLockdown() or Suite.RemindersSnoozed() then return end
            local dead = UnitIsDeadOrGhost("player")
            if not Readable(dead) or dead or not C_Minimap.SetTracking then return end
            for _, entry in ipairs(MissingTracking()) do
                if entry.spell == spell then C_Minimap.SetTracking(entry.index, true); break end
            end
            QueueRefresh()
        end)
        trackingButtons[spell] = button
    end
    reminder:Hide()
end

local function Refresh()
    if not enabled or InCombatLockdown() or Suite.RemindersSnoozed() then
        if reminder then reminder:Hide() end
        return
    end
    local dead = UnitIsDeadOrGhost("player")
    if not Readable(dead) or dead then
        if reminder then reminder:Hide() end
        return
    end
    local missing = MissingTracking()
    if #missing == 0 then
        if reminder then reminder:Hide() end
        return
    end
    if not reminder then CreateReminder() end
    icon:SetTexture(missing[1].icon)
    local available = {}
    for _, entry in ipairs(missing) do available[entry.spell] = true end
    local actionIndex=0
    for _, spell in ipairs({2383, 2580}) do
        local button=trackingButtons[spell]
        if available[spell] then
            local x=8+actionIndex*96
            if button.trackingX~=x then
                button:ClearAllPoints()
                button:SetPoint("BOTTOMLEFT",reminder,"BOTTOMLEFT",x,6)
                button.trackingX=x
            end
            actionIndex=actionIndex+1; button:Show()
        else button:Hide() end
    end
    if #missing == 1 then
        heading:SetText("Enable " .. missing[1].name)
        details:SetText("Gathering tracking is off")
    else
        heading:SetText("Enable gathering tracking")
        local names = {}
        for _, entry in ipairs(missing) do names[#names + 1] = entry.name end
        details:SetText(table.concat(names, " or "))
    end
    reminder:Show()
end

QueueRefresh = function()
    if queued then return end
    queued = true
    C_Timer.After(0, function() queued = false; Refresh() end)
end

events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        if reminder then reminder:Hide() end
    else
        QueueRefresh()
    end
end)

Suite.RegisterFeature("trackingReminder", "Gathering tracking reminder",
    "Remind you when no gathering tracking is active. Either mode satisfies it; choose Herbs or Minerals on the card. Hidden during combat and death.",
    function(value)
        enabled = value
        events:UnregisterAllEvents()
        if enabled then
            for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "MINIMAP_UPDATE_TRACKING", "SPELLS_CHANGED",
                "SKILL_LINES_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
                "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do events:RegisterEvent(event) end
            QueueRefresh()
        elseif reminder then
            reminder:Hide()
        end
    end)

Suite.RegisterReminderSnooze("trackingReminder", QueueRefresh)
