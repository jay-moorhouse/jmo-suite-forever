-- One shared, one-shot snooze timer. The deadline survives /reload.
local _, Suite = ...
local callbacks, buttons = {}, setmetatable({}, {__mode = "k"})
local wakeTimer, armedUntil
local generation = 0
local Arm
local function Notify()
    for key, callback in pairs(callbacks) do
        if not JmoSuiteDB or JmoSuiteDB[key] ~= false then callback() end
    end
end
local function CancelWake()
    generation = generation + 1
    if wakeTimer then wakeTimer:Cancel(); wakeTimer = nil end
    armedUntil = nil
end
function Suite.RegisterReminderSnooze(key, refresh)
    callbacks[key] = refresh
end
function Suite.ResumeReminders(announce)
    if JmoSuiteDB then JmoSuiteDB.reminderSnoozedUntil = nil end
    CancelWake()
    Notify()
    if announce then print("Jmo Suite: buff reminders resumed.") end
end
Arm = function(deadline)
    if wakeTimer and armedUntil == deadline then return end
    CancelWake()
    armedUntil = deadline
    local serial = generation
    wakeTimer = C_Timer.NewTimer(math.max(0, deadline - GetServerTime()), function()
        if serial ~= generation or not JmoSuiteDB or JmoSuiteDB.reminderSnoozedUntil ~= deadline then return end
        wakeTimer, armedUntil = nil, nil
        if GetServerTime() < deadline then Arm(deadline)
        else Suite.ResumeReminders(false) end
    end)
end
function Suite.RemindersSnoozed()
    local deadline = JmoSuiteDB and JmoSuiteDB.reminderSnoozedUntil
    if type(deadline) ~= "number" then return false end
    if deadline <= GetServerTime() then Suite.ResumeReminders(false); return false end
    Arm(deadline)
    return true
end
function Suite.SnoozeReminders()
    JmoSuiteDB.reminderSnoozedUntil = GetServerTime() + 300
    Arm(JmoSuiteDB.reminderSnoozedUntil)
    for frame in pairs(buttons) do if frame:IsShown() then frame:Hide() end end
    Notify()
    print("Jmo Suite: buff reminders snoozed for 5 minutes.")
end
function Suite.AddReminderSnoozeButton(frame)
    if buttons[frame] then return end
    local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    button:SetSize(120, 20)
    button:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -8, 6)
    button:SetText("Snooze all 5m")
    button:SetScript("OnClick", Suite.SnoozeReminders)
    buttons[frame] = button
end
