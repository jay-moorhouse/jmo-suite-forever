-- One lazy, reusable aura snapshot for all enabled reminders.
local _, Suite = ...
local events = CreateFrame("Frame")
local listeners = {}
local listening = false
local cached, valid = false, false
local snapshot = {names = {}, ids = {}, auras = {}}
local spellNames = {}
local function Unavailable()
    cached, valid = false, false
    wipe(snapshot.names)
    wipe(snapshot.ids)
    wipe(snapshot.auras)
    return nil
end
local function Restricted(predicate, ...)
    if not predicate then return false end
    local value = predicate(...)
    return (issecretvalue and issecretvalue(value)) or value ~= false
end

function Suite.GetSpellName(id)
    if spellNames[id] then return spellNames[id] end
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
    if (not issecretvalue or not issecretvalue(name)) and type(name) == "string" and name ~= "" then
        spellNames[id] = name
        return name
    end
end

function Suite.GetPlayerBuffs()
    -- Combat lockdown is not the only aura restriction. Check before using a
    -- cached snapshot, and before invoking any API that can reject tainted code.
    if InCombatLockdown() or (C_Secrets and Restricted(C_Secrets.ShouldAurasBeSecret)) then return Unavailable() end
    if cached then return valid and snapshot or nil end
    cached, valid = true, false
    wipe(snapshot.names)
    wipe(snapshot.ids)
    wipe(snapshot.auras)
    if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then return nil end
    for index = 1, 255 do
        if C_Secrets and Restricted(C_Secrets.ShouldUnitAuraIndexBeSecret, "player", index, "HELPFUL") then return Unavailable() end
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
        if not ok or (issecretvalue and issecretvalue(aura)) then return Unavailable() end
        if not aura then valid = true; return snapshot end
        if type(aura) ~= "table" then return Unavailable() end
        local name, id = aura.name, aura.spellId
        if issecretvalue and issecretvalue(name) then return Unavailable() end
        if type(name) ~= "string" or name == "" then return Unavailable() end
        snapshot.names[name] = true
        snapshot.auras[name] = aura
        if (not issecretvalue or not issecretvalue(id)) and type(id) == "number" then snapshot.ids[id] = true end
    end
    return Unavailable()
end

local function Invalidate()
    cached = false
    for _, callback in pairs(listeners) do callback() end
end

function Suite.WatchPlayerBuffs(key, callback)
    listeners[key] = callback
    cached = false
    if listening then return end
    listening = true
    events:RegisterUnitEvent("UNIT_AURA", "player")
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_ALIVE", "PLAYER_UNGHOST",
        "ADDON_RESTRICTION_STATE_CHANGED", "PLAYER_IN_COMBAT_CHANGED", "ENCOUNTER_STATE_CHANGED"}) do
        events:RegisterEvent(event)
    end
end

function Suite.UnwatchPlayerBuffs(key)
    listeners[key] = nil
    if next(listeners) == nil then
        events:UnregisterAllEvents()
        listening, cached, valid = false, false, false
        wipe(snapshot.names)
        wipe(snapshot.ids)
        wipe(snapshot.auras)
    end
end

events:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_AURA" and unit ~= "player" then return end
    if event == "UNIT_AURA" and InCombatLockdown() then cached = false; return end
    Invalidate()
end)
