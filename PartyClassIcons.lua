local _, Suite = ...
local enabled, loggedIn = false, false
local queued, fullRefresh = false, false
local pendingUnits = {}
local icons = setmetatable({}, { __mode = "k" })
local originalCVars = {}
local events = CreateFrame("Frame")
local CLASS_ICON_SIZE = 28 * 1.15
local CLASS_ICON_GAP = 44

local function Readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function Accessible(frame)
    return frame and (not frame.IsForbidden or not frame:IsForbidden())
end

local function RestoreVisuals()
    for _, icon in pairs(icons) do if icon:IsShown() then icon:Hide() end end
end

local function UpdatePlate(plate)
    local kept = false
    if Accessible(plate) and plate:IsVisible() then
        local frame = plate.UnitFrame
        if Accessible(frame) then
            local unit = plate.namePlateUnitToken
            if Readable(unit) and not unit then unit = plate.unitToken end
            if Readable(unit) and not unit then unit = frame.unit end
            if Readable(unit) and unit then
                local player = UnitIsPlayer(unit)
                local friendly = UnitIsFriend("player", unit)
                local self = UnitIsUnit("player", unit)
                if Readable(player) and player and Readable(friendly) and friendly
                    and Readable(self) and not self then
                    local inParty = UnitInParty(unit)
                    if Readable(inParty) and inParty then
                        local class = UnitClassBase(unit)
                        local coords = Readable(class) and class and CLASS_ICON_TCOORDS[class]
                        if coords then
                            local icon = icons[plate]
                            if not icon then
                                icon = plate:CreateTexture(nil, "OVERLAY", nil, 7)
                                icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                                icon:SetSize(CLASS_ICON_SIZE, CLASS_ICON_SIZE)
                                icons[plate] = icon
                            end
                            -- Reserve space for the debuff row above the name,
                            -- or above the health bar when the name is hidden.
                            local container = frame.HealthBarsContainer
                            local bar = (container and container.healthBar) or frame.healthBar
                            local name = frame.name
                            local anchor = name and name:IsShown() and name
                                or (bar and bar:IsShown() and bar) or plate
                            if icon.jmoAnchor ~= anchor then
                                icon:ClearAllPoints()
                                icon:SetPoint("BOTTOM", anchor, "TOP", 0, CLASS_ICON_GAP)
                                icon.jmoAnchor = anchor
                            end
                            if icon.jmoClass ~= class then icon:SetTexCoord(unpack(coords)); icon.jmoClass = class end
                            if not icon:IsShown() then icon:Show() end
                            kept = true
                        end
                    end
                end
            end
        end
    end
    local icon = plate and icons[plate]
    if not kept and icon and icon:IsShown() then icon:Hide() end
end

local function Refresh()
    if not enabled then return end
    if IsInGroup and not IsInGroup() then RestoreVisuals(); return end
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do UpdatePlate(plate) end
end

local function QueueRefresh(unit)
    if not enabled then return end
    if unit and IsInGroup and not IsInGroup() then return end
    if unit then pendingUnits[unit] = true else fullRefresh = true end
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        if enabled then
            if fullRefresh then
                Refresh()
            elseif not IsInGroup or IsInGroup() then
                for token in pairs(pendingUnits) do UpdatePlate(C_NamePlate.GetNamePlateForUnit(token)) end
            end
        end
        fullRefresh = false
        wipe(pendingUnits)
    end)
end

local function WriteCVar(name, value)
    -- A protected call can still report ADDON_ACTION_BLOCKED through pcall.
    -- The existing PLAYER_REGEN_ENABLED handler retries deferred changes.
    if InCombatLockdown() then return false end
    local ok, success = pcall(C_CVar.SetCVar, name, value)
    return ok and success ~= false and C_CVar.GetCVar(name) == value
end

local function ApplyCVars()
    loggedIn = loggedIn or (IsLoggedIn and IsLoggedIn())
    if not loggedIn then return false end
    local applied = true
    if enabled then
        -- Forever renamed nameplateShowFriends to nameplateShowFriendlyPlayers.
        local friendlyCVar = C_CVar.GetCVar("nameplateShowFriendlyPlayers") ~= nil
            and "nameplateShowFriendlyPlayers" or "nameplateShowFriends"
        local desired = {
            [friendlyCVar] = "1",
            nameplateShowOnlyNameForFriendlyPlayerUnits = JmoSuiteDB.friendlyPlateBars and "0" or "1",
        }
        for name, desiredValue in pairs(desired) do
            local value = C_CVar.GetCVar(name)
            if value ~= nil then
                if originalCVars[name] == nil then originalCVars[name] = value end
                if value ~= desiredValue and not WriteCVar(name, desiredValue) then
                    applied = false
                end
            else
                applied = false
            end
        end
    else
        for name, value in pairs(originalCVars) do
            if WriteCVar(name, value) then
                originalCVars[name] = nil
            else
                applied = false
            end
        end
    end
    return applied
end

BINDING_HEADER_JMOSUITE = "Jmo Suite"
BINDING_NAME_JMOSUITE_TOGGLE_FRIENDLY_STYLE = "Toggle friendly names / health bars"

function JmoSuite_ToggleFriendlyPlateStyle()
    if not JmoSuiteDB then return end
    if Suite.NameplatesEnabled and not Suite.NameplatesEnabled() then
        print("Jmo Suite: enable Nameplate modifications in /jmo first."); return
    end
    if not enabled then
        print("|cffffd100Jmo Suite:|r Enable Party class icons in AddOn options first.")
        return
    end
    JmoSuiteDB.friendlyPlateBars = not JmoSuiteDB.friendlyPlateBars
    local applied = ApplyCVars()
    Refresh()
    local style = JmoSuiteDB.friendlyPlateBars and "health bars" or "names only"
    local pending = not applied and " (pending; will retry after combat)" or ""
    print("|cffffd100Jmo Suite:|r Friendly plates: " .. style .. pending .. ".")
end

local function ConfigureEvents()
    events:UnregisterAllEvents()
    if enabled then
        for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
            "GROUP_ROSTER_UPDATE", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "CVAR_UPDATE"}) do
            events:RegisterEvent(event)
        end
    elseif next(originalCVars) then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        events:RegisterEvent("PLAYER_LOGOUT")
    end
end
events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_LOGOUT" then
        -- These settings are account-wide: release them before another login.
        enabled = false
        RestoreVisuals()
        ApplyCVars()
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        QueueRefresh(unit)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        -- The plate may already have been recycled; existing icons inherit its
        -- visibility and are reconsidered at its next UNIT_ADDED.
        pendingUnits[unit] = nil
    elseif event == "GROUP_ROSTER_UPDATE" then
        QueueRefresh()
    elseif event == "CVAR_UPDATE" then
        if unit == "nameplateShowFriendlyPlayers" or unit == "nameplateShowFriends" or
            unit == "nameplateShowOnlyNameForFriendlyPlayerUnits" then QueueRefresh() end
    else
        if event == "PLAYER_LOGIN" then loggedIn = true end
        ApplyCVars()
        QueueRefresh()
        if not enabled then ConfigureEvents() end
    end
end)

Suite.RegisterFeature("partyClassIcons", "Party class icons (names / health bars)",
    "Keep friendly plates on with class icons above party members. Set Key Bindings > AddOns > Jmo Suite > Toggle friendly names / health bars to switch views. Your view is remembered. Restricted plates are unsupported.",
    function(value)
        if type(JmoSuiteDB.partyClassIconCVars) ~= "table" then
            JmoSuiteDB.partyClassIconCVars = {}
        end
        -- Retain the snapshot if the client defers restoring a setting.
        originalCVars = JmoSuiteDB.partyClassIconCVars
        enabled = value
        if enabled then
            ApplyCVars()
            QueueRefresh()
        else
            RestoreVisuals()
            ApplyCVars()
        end
        ConfigureEvents()
    end, false)
