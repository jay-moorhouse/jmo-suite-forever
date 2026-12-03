local _, Suite = ...
local enabled, queued = false, false
local events = CreateFrame("Frame")
local reminder
local watchingBuffs = false
local QueueRefresh
local CAMP_BENEFITS = 1229741
local BOOSTED_REST = 1229451

local function Readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function MissingBenefits()
    local buffs = Suite.GetPlayerBuffs()
    if not buffs then return false end
    local name = Suite.GetSpellName(CAMP_BENEFITS)
    if not Readable(name) or type(name) ~= "string" or name == "" then name = "Camp Benefits" end
    if buffs.ids[CAMP_BENEFITS] or buffs.names[name] then return false end
    if buffs.ids[1229739] or buffs.ids[1289723] then return false end
    -- Boosted Rest is a debuff, so the shared HELPFUL snapshot cannot detect it.
    -- Query this one spell only; UNIT_AURA already schedules the next refresh.
    local getAura = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not getAura then return false end
    local ok, aura = pcall(getAura, BOOSTED_REST)
    if not ok or not Readable(aura) then return false end
    return aura == nil
end

local function CreateReminder()
    reminder = CreateFrame("Frame", "JmoSuiteCampReminder", UIParent, "BackdropTemplate")
    reminder:SetSize(300, 94)
    reminder:SetPoint("TOP", UIParent, "CENTER", -330, -127)
    reminder:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    reminder:SetBackdropColor(0, 0, 0, 0.85)
    reminder:SetBackdropBorderColor(0.6, 0.45, 0.1, 1)
    local icon = reminder:CreateTexture(nil, "ARTWORK")
    icon:SetSize(40, 40)
    icon:SetPoint("TOPLEFT", 9, -9)
    icon:SetTexture(135805)
    local heading = reminder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetPoint("TOPLEFT", 59, -12)
    heading:SetTextColor(1, 1, 1)
    heading:SetText("Camp Benefits missing")
    local details = reminder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    details:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -7)
    details:SetPoint("RIGHT", reminder, "RIGHT", -9, 0)
    details:SetJustifyH("LEFT")
    details:SetTextColor(1, 1, 1)
    details:SetText("Rest at a camp before heading out")
    Suite.AddReminderSnoozeButton(reminder)
    reminder:Hide()
end

local function Refresh()
    if not enabled or InCombatLockdown() then
        if reminder and reminder:IsShown() then reminder:Hide() end
        return
    end
    if Suite.RemindersSnoozed() then
        if watchingBuffs then Suite.UnwatchPlayerBuffs("camp"); watchingBuffs = false end
        if reminder and reminder:IsShown() then reminder:Hide() end
        return
    end
    local resting = IsResting and IsResting()
    local dead = UnitIsDeadOrGhost("player")
    -- Current rest-area status, not accumulated rested XP.
    if not Readable(resting) or resting ~= true or not Readable(dead) or dead then
        if watchingBuffs then Suite.UnwatchPlayerBuffs("camp"); watchingBuffs = false end
        if reminder and reminder:IsShown() then reminder:Hide() end
        return
    end
    if not watchingBuffs then Suite.WatchPlayerBuffs("camp", QueueRefresh); watchingBuffs = true end
    if not MissingBenefits() then
        if reminder and reminder:IsShown() then reminder:Hide() end
        return
    end
    if not reminder then CreateReminder() end
    if not reminder:IsShown() then reminder:Show() end
end

QueueRefresh = function()
    if queued then return end
    queued = true
    C_Timer.After(0, function() queued = false; Refresh() end)
end

events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_REGEN_DISABLED" then
        if reminder then reminder:Hide() end
    else
        QueueRefresh()
    end
end)

Suite.RegisterFeature("campReminder", "Camp Benefits reminder",
    "Remind you when Camp Benefits is missing in a rested area. Shows the Welcoming Campfire countdown while gaining camp benefits and confirms when the buff is ready. Hidden during combat and death.",
    function(value)
        enabled = value
        Suite.SetBuffProgressEnabled("campReminder", value)
        events:UnregisterAllEvents()
        Suite.UnwatchPlayerBuffs("camp")
        watchingBuffs = false
        if enabled then
            for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_UPDATE_RESTING",
                "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE",
                "PLAYER_UNGHOST" }) do events:RegisterEvent(event) end
            QueueRefresh()
        elseif reminder then
            reminder:Hide()
        end
    end)

Suite.RegisterReminderSnooze("campReminder", QueueRefresh)
