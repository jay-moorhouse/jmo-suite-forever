-- Observe Blizzard's action-range events and tint only spell icon textures.
local _, Suite = ...
local events = CreateFrame("Frame")
local enabled, queued = false, false
local entries = {}
local prefixes = {"ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
    "MultiBarLeftButton", "MultiBarRightButton", "MultiBar5Button", "MultiBar6Button",
    "MultiBar7Button", "OverrideActionBarButton", "BonusActionButton"}
local Refresh, QueueRefresh
local function Public(value) return not issecretvalue or not issecretvalue(value) end
local function EnemyTarget()
    local enemy = UnitCanAttack("player", "target")
    local dead = UnitIsDeadOrGhost("target")
    return Public(enemy) and enemy == true and Public(dead) and dead == false
end
local function Paint(entry)
    if entry.icon.IsForbidden and entry.icon:IsForbidden() then return end
    entry.painting = true
    -- Vertex tinting is a visual texture operation, including during combat;
    -- button attributes, scripts and protected layout are never changed.
    if entry.red then entry.icon:SetVertexColor(1, 0.2, 0.2, entry.native[4])
    else entry.icon:SetVertexColor(entry.native[1], entry.native[2], entry.native[3], entry.native[4]) end
    entry.painting = false
end
local function SetOutOfRange(entry, value)
    if entry.red == value then return end
    entry.red = value
    Paint(entry)
end
local function Draw(button, entry, enemy)
    if not enabled or not enemy then SetOutOfRange(entry, false); return end
    local action = button.action
    if not Public(action) or type(action) ~= "number" or action < 1 then SetOutOfRange(entry, false); return end
    local hasRange = C_ActionBar and C_ActionBar.HasRangeRequirements or ActionHasRange
    local inRange = C_ActionBar and C_ActionBar.IsActionInRange or IsActionInRange
    if not hasRange or not inRange then SetOutOfRange(entry, false); return end
    local checks = hasRange(action)
    if not Public(checks) or (checks ~= true and checks ~= 1) then SetOutOfRange(entry, false); return end
    local range = inRange(action, "target")
    SetOutOfRange(entry, Public(range) and (range == false or range == 0) or false)
end
local function Discover()
    if InCombatLockdown() then return end
    for _, prefix in ipairs(prefixes) do
        for index = 1, 12 do
            local button = _G[prefix .. index]
            if button and not entries[button] and (not button.IsForbidden or not button:IsForbidden()) then
                local icon = button.icon or button.Icon or _G[prefix .. index .. "Icon"]
                if icon and icon.GetVertexColor and (not icon.IsForbidden or not icon:IsForbidden()) then
                    local entry = {icon=icon, native={icon:GetVertexColor()}, red=false}
                    entries[button] = entry
                    hooksecurefunc(icon, "SetVertexColor", function(_, r, g, b, a)
                        if entry.painting then return end
                        -- Keep the latest native usability/resource color, even
                        -- while temporarily red. Native setters accept secrets.
                        entry.native = {r, g, b, a}
                        if enabled and entry.red then Paint(entry) end
                    end)
                end
            end
        end
    end
end
Refresh = function()
    if enabled then Discover() end
    local enemy = enabled and EnemyTarget()
    for button, entry in pairs(entries) do Draw(button, entry, enemy) end
end
QueueRefresh = function()
    if queued then return end
    queued = true
    C_Timer.After(0, function() queued=false; Refresh() end)
end
events:SetScript("OnEvent", function(_, event, slot)
    if event == "UNIT_FLAGS" or event == "UNIT_FACTION" then
        if not Public(slot) or slot ~= "target" then return end
    end
    if event == "ACTION_RANGE_CHECK_UPDATE" then
        if not Public(slot) or type(slot) ~= "number" then return end
        local enemy = EnemyTarget()
        for button, entry in pairs(entries) do
            local action = button.action
            if not Public(action) then SetOutOfRange(entry, false)
            elseif action == slot then Draw(button, entry, enemy) end
        end
    else QueueRefresh() end
end)
Suite.RegisterFeature("actionRange", "Out-of-range spell coloring",
    "Tint action-button spell icons red when a living enemy target is out of range. Restore native mana/usability colors in range, without a target, or when range is unknown.",
    function(value)
        enabled = value
        events:UnregisterAllEvents()
        if enabled then
            for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED",
                "ACTION_RANGE_CHECK_UPDATE", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED",
                "UPDATE_BONUS_ACTIONBAR", "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR",
                "UPDATE_SHAPESHIFT_FORM", "UNIT_FLAGS", "UNIT_FACTION", "ADDON_LOADED"}) do events:RegisterEvent(event) end
            QueueRefresh()
        else Refresh() end
    end)
