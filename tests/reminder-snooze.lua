local directory = ...
local Suite, timers, now, notified = {}, {}, 500000, 0
local keys = {"foodReminder", "classBuffReminder", "campReminder", "trackingReminder", "weaponStoneReminder", "mageReagentReminder"}
local cards, missing = {}, {}
JmoSuiteDB = {}
function GetServerTime() return now end
C_Timer = {NewTimer = function(delay, callback)
    local timer = {delay = delay, callback = callback}
    function timer:Cancel() self.cancelled = true end
    timers[#timers + 1] = timer
    return timer
end}
local function Load()
    assert(loadfile(directory .. "/ReminderSnooze.lua"))("JmoSuite", Suite)
    for _, key in ipairs(keys) do
        local card = cards[key] or {shown = true}
        cards[key], missing[key] = card, true
        function card:IsShown() return self.shown end
        function card:Hide() self.shown = false end
        Suite.TrackReminderFrame(card)
        Suite.RegisterReminderSnooze(key, function()
            notified = notified + 1
            card.shown = missing[key] and not Suite.RemindersSnoozed()
        end)
    end
end
local function Run(timer) timer.fired = true; timer.callback() end
Load()
assert(not Suite.RemindersSnoozed() and #timers == 0, "idle snooze allocated a timer")
Suite.SnoozeReminders()
assert(#timers == 1 and timers[1].delay == 300 and JmoSuiteDB.reminderSnoozedUntil == now + 300)
for _, card in pairs(cards) do assert(not card.shown) end
for i = 1, 100 do assert(Suite.RemindersSnoozed()) end
assert(#timers == 1, "snooze status checks created duplicate timers")
local old = timers[1]
now = now + 60; Suite.SnoozeReminders()
local current = timers[2]
assert(old.cancelled and current.delay == 300)
old.callback() -- A stale callback must not erase the newer timer or deadline.
assert(Suite.RemindersSnoozed() and #timers == 2)
now = now + 299; Run(current)
assert(Suite.RemindersSnoozed() and #timers == 3 and timers[3].delay == 1,
    "an early native wake did not wait for the full deadline")
missing.foodReminder = false
now = now + 1; Run(timers[3])
assert(JmoSuiteDB.reminderSnoozedUntil == nil and not cards.foodReminder.shown)
assert(cards.classBuffReminder.shown and cards.campReminder.shown and cards.trackingReminder.shown and cards.weaponStoneReminder.shown)
-- Saved deadlines survive a fresh module load, with only the remaining delay.
Suite.SnoozeReminders()
now = now + 110
for _, timer in ipairs(timers) do timer.cancelled = true end -- /reload destroys old UI timers.
Suite, timers = {}, {}
Load()
assert(Suite.RemindersSnoozed() and #timers == 1 and timers[1].delay == 190,
    "reload restarted the five minutes or lost the saved deadline")
Suite.ResumeReminders(false)
assert(timers[1].cancelled and not Suite.RemindersSnoozed())
for _, card in pairs(cards) do assert(card.shown) end
local previous = notified
timers[1].callback()
assert(notified == previous and JmoSuiteDB.reminderSnoozedUntil == nil, "cancelled wake revived a snooze")
-- Disabled features do not receive wake notifications.
JmoSuiteDB.classBuffReminder = false
cards.classBuffReminder.shown = false
Suite.SnoozeReminders()
now = now + 300; Run(timers[#timers])
assert(not cards.classBuffReminder.shown)
assert(not Suite.RemindersSnoozed())
print("PASS: shared five-minute snooze, one-shot timer reuse, renewal/early wake, reload persistence, cancellation and disabled-feature guards.")
