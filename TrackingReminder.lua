-- The minimap tracking menu is authoritative; tracking need not be an aura.
local _, Suite = ...
local enabled, queued = false, false
local events = CreateFrame("Frame")
local reminder, icon, heading, details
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
            if Readable(spell) and type(spell) == "number" and finders[spell] and
                Readable(info.active) and info.active == false then
                local name, texture = info.name, info.texture
                if not Readable(name) or type(name) ~= "string" or name == "" then name = finders[spell] end
                if not Readable(texture) then texture = nil end
                missing[#missing + 1] = { name = name, icon = texture or 136025 }
            end
        end
    end
    return missing
end

local function CreateReminder()
    reminder = CreateFrame("Frame", "JmoSuiteTrackingReminder", UIParent, "BackdropTemplate")
    reminder:SetSize(300, 104)
    reminder:SetPoint("TOP", UIParent, "CENTER", 0, -230)
    reminder:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    reminder:SetBackdropColor(0, 0, 0, 0.85)
    reminder:SetBackdropBorderColor(0.6, 0.45, 0.1, 1)
    icon = reminder:CreateTexture(nil, "ARTWORK")
    icon:SetSize(40, 40)
    icon:SetPoint("TOPLEFT", 9, -9)
    heading = reminder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetPoint("TOPLEFT", 59, -12)
    heading:SetPoint("RIGHT", reminder, "RIGHT", -9, 0)
    heading:SetJustifyH("LEFT")
    heading:SetTextColor(1, 1, 1)
    details = reminder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    details:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -7)
    details:SetPoint("RIGHT", reminder, "RIGHT", -9, 0)
    details:SetJustifyH("LEFT")
    details:SetTextColor(1, 1, 1)
    Suite.AddReminderSnoozeButton(reminder)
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
    if #missing == 1 then
        heading:SetText("Enable " .. missing[1].name)
        details:SetText("Gathering tracking is off")
    else
        heading:SetText("Enable gathering tracking")
        local names = {}
        for _, entry in ipairs(missing) do names[#names + 1] = entry.name end
        details:SetText(table.concat(names, "\n"))
    end
    reminder:Show()
end

local function QueueRefresh()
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
    "Remind you when an available Find Herbs or Find Minerals tracking mode is off. Checks actual minimap tracking. Hidden during combat and death.",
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
