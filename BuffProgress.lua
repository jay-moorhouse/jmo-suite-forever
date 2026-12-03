-- Countdown displays share the reminders' lazy aura snapshot. Only visible bars tick.
local _, Suite = ...
local events = CreateFrame("Frame")
local enabled, displays = {}, {}
local queued = false
local Refresh
local CAMP_TIMERS = {1229739, 1289723}

local function Readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function Plain(value)
    if not Readable(value) or type(value) ~= "string" then return "" end
    return value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%-", " "):lower()
end

local function WellFed(buffs)
    local name = Plain(Suite.GetSpellName(19705) or "Well Fed")
    for auraName in pairs(buffs.names) do
        if Plain(auraName):find(name, 1, true) then return true end
    end
    return false
end

local function IsBuffFood(aura)
    local id = aura.spellId
    if not Readable(id) or type(id) ~= "number" then return false end
    local description = C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(id)
    local name = Plain(Suite.GetSpellName(19705) or "Well Fed")
    if Plain(description):find(name, 1, true) then return true end
    -- Some food spells only expose the bonus in their aura tooltip.
    local instance = aura.auraInstanceID
    if not Readable(instance) or type(instance) ~= "number" or not C_TooltipInfo or not C_TooltipInfo.GetUnitAura then return false end
    local tip = C_TooltipInfo.GetUnitAura("player", instance)
    if not Readable(tip) or type(tip) ~= "table" or not Readable(tip.lines) or type(tip.lines) ~= "table" then return false end
    for _, line in ipairs(tip.lines) do
        if Readable(line) and type(line) == "table" and
            (Plain(line.leftText):find(name, 1, true) or Plain(line.rightText):find(name, 1, true)) then return true end
    end
    return false
end

local function Timing(aura, food)
    local duration, expiration = aura.duration, aura.expirationTime
    if not Readable(duration) or not Readable(expiration) or type(duration) ~= "number" or
        type(expiration) ~= "number" or duration <= 0 or expiration <= 0 then return end
    if food then return expiration - duration + 10, 10 end
    return expiration, duration
end

local function Hide(display)
    if not display then return end
    display.active, display.readyUntil = nil, nil
    display.frame:SetScript("OnUpdate", nil)
    if display.frame:IsShown() then display.frame:Hide() end
end

local function Draw(display)
    local now = GetTime()
    if display.readyUntil then
        if now >= display.readyUntil then Hide(display) end
        return
    end
    local remaining = math.max(0, display.deadline - now)
    display.bar:SetValue(math.min(display.duration, display.duration - remaining))
    local seconds = math.ceil(remaining)
    if display.seconds ~= seconds then
        display.seconds = seconds
        display.text:SetText(seconds > 0 and (display.label .. " in " .. seconds .. "s") or "Waiting for buff...")
    end
end

local function Tick(display)
    local elapsed = 0
    display.frame:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed < 0.05 then return end
        elapsed = 0
        Draw(display)
    end)
end

local function Display(key)
    if displays[key] then return displays[key] end
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    frame:SetSize(300, 70)
    frame:SetPoint("TOP", UIParent, "CENTER", key == "foodReminder" and 0 or -330,
        key == "foodReminder" and -131 or -127)
    frame:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    frame:SetBackdropColor(0, 0, 0, 0.85)
    frame:SetBackdropBorderColor(0.6, 0.45, 0.1, 1)
    local bar = CreateFrame("StatusBar", nil, frame)
    bar:SetPoint("TOPLEFT", 9, -31)
    bar:SetSize(282, 22)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetStatusBarColor(0.8, 0.58, 0.15)
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0.15, 0.15, 0.15, 1)
    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOP", 0, -10)
    label:SetText(key == "foodReminder" and "Keep eating" or "Resting at campfire")
    local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("CENTER")
    local display = {frame = frame, bar = bar, text = text, heading = label,
        label = key == "foodReminder" and "Well Fed" or "Camp Benefits"}
    frame:Hide()
    displays[key] = display
    return display
end

local function Update(key, aura, complete, food)
    local display = displays[key]
    if complete then
        if display and display.active and not display.readyUntil then
            display.active = nil
            display.readyUntil = GetTime() + 2
            display.bar:SetValue(display.duration)
            display.bar:SetStatusBarColor(0.2, 0.75, 0.3)
            display.heading:SetText(display.label .. " ready")
            display.text:SetText("Ready!")
            Tick(display)
        elseif display and not display.readyUntil then Hide(display) end
        return
    end
    if not aura then Hide(display); return end
    local deadline, duration = Timing(aura, food)
    if not deadline then Hide(display); return end
    display = display or Display(key)
    if display.active and display.deadline == deadline and display.duration == duration then return end
    display.active, display.readyUntil = true, nil
    display.deadline, display.duration, display.seconds = deadline, duration, nil
    display.heading:SetText(food and "Keep eating" or "Resting at campfire")
    display.bar:SetStatusBarColor(0.8, 0.58, 0.15)
    display.bar:SetMinMaxValues(0, duration)
    Draw(display)
    display.frame:Show()
    Tick(display)
end

Refresh = function()
    if not next(enabled) then return end
    local dead = UnitIsDeadOrGhost("player")
    if InCombatLockdown() or not Readable(dead) or dead or Suite.RemindersSnoozed() then
        for _, display in pairs(displays) do Hide(display) end
        return
    end
    local buffs = Suite.GetPlayerBuffs()
    if not buffs then
        for _, display in pairs(displays) do Hide(display) end
        return
    end
    if enabled.foodReminder then
        local eating
        local foodName = Plain(Suite.GetSpellName(433) or "Food")
        local refreshmentName = Plain(Suite.GetSpellName(57073) or "Refreshment")
        local complete = WellFed(buffs)
        if not complete then
            for name, aura in pairs(buffs.auras) do
                local plain = Plain(name)
                if (plain == foodName or plain == refreshmentName) and IsBuffFood(aura) then eating = aura; break end
            end
        end
        Update("foodReminder", eating, complete, true)
    end
    if enabled.campReminder then
        local camp
        for _, id in ipairs(CAMP_TIMERS) do
            local name = Suite.GetSpellName(id)
            if Readable(name) and type(name) == "string" then camp = buffs.auras[name] end
            if camp then break end
            for _, aura in pairs(buffs.auras) do
                if Readable(aura.spellId) and aura.spellId == id then camp = aura; break end
            end
            if camp then break end
        end
        Update("campReminder", camp, buffs.ids[1229741] or buffs.names[Suite.GetSpellName(1229741) or "Camp Benefits"])
    end
end

local function QueueRefresh()
    if queued then return end
    queued = true
    C_Timer.After(0, function() queued = false; Refresh() end)
end

function Suite.SetBuffProgressEnabled(key, value)
    enabled[key] = value or nil
    if not value then Hide(displays[key]) end
    if next(enabled) then
        Suite.WatchPlayerBuffs("progress", QueueRefresh)
        for _, event in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST"}) do
            events:RegisterEvent(event)
        end
        QueueRefresh()
    else
        Suite.UnwatchPlayerBuffs("progress")
        events:UnregisterAllEvents()
    end
end

events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_DEAD" then
        for _, display in pairs(displays) do Hide(display) end
    else QueueRefresh() end
end)
Suite.RegisterReminderSnooze("buffProgress", QueueRefresh)
