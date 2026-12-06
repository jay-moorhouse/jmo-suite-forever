-- Campfire countdown shares the reminders' lazy aura snapshot. Only visible bars tick.
local _, Suite = ...
local events = CreateFrame("Frame")
local enabled, displays = {}, {}
local queued = false
local Refresh
local CAMP_TIMERS = {1229739, 1289723}

local function Readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function Timing(aura)
    local duration, expiration = aura.duration, aura.expirationTime
    if not Readable(duration) or not Readable(expiration) or type(duration) ~= "number" or
        type(expiration) ~= "number" or duration <= 0 or expiration <= 0 then return end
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
    -- Active progress is separate from the actionable reminder list.
    frame:SetPoint("TOP", UIParent, "TOP", 0, -180)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    Suite.MakeWindowDraggable(frame, "buffProgress:" .. key)
    Suite.StylePanel(frame)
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
    label:SetText("Resting at campfire")
    Suite.AccentText(label)
    local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("CENTER")
    local display = {frame = frame, bar = bar, text = text, heading = label,
        label = "Camp Benefits"}
    frame:Hide()
    displays[key] = display
    return display
end

local function Update(key, aura, complete)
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
    local deadline, duration = Timing(aura)
    if not deadline then Hide(display); return end
    display = display or Display(key)
    if display.active and display.deadline == deadline and display.duration == duration then return end
    display.active, display.readyUntil = true, nil
    display.deadline, display.duration, display.seconds = deadline, duration, nil
    display.heading:SetText("Resting at campfire")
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
