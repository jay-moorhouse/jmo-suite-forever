local addonName, Suite = ...
local SIZE, SPACING, OFFSET = 22, 26, 30
local arrowTexture = "Interface\\AddOns\\" .. addonName .. "\\PartyArrowOutlined.tga"
local shown, markers = {}, setmetatable({}, { __mode = "k" })
local ticker
local enabled, queued = false, false
local events = CreateFrame("Frame")
local lastGUIDs, lastHostile, plateByGUID = {}, {}, {}
local visiblePlates

local function Readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function HostileMob(unit)
    local attackable, player = UnitCanAttack("player", unit), UnitIsPlayer(unit)
    return Readable(attackable) and attackable and Readable(player) and not player
end

local function FindPlate(unit, guid)
    -- Forever rejects party-target tokens in GetNamePlateForUnit.
    -- Match against the visible plates using readable identity results instead.
    local hasGUID = Readable(guid) and guid ~= nil
    if hasGUID and plateByGUID[guid] then return plateByGUID[guid] end
    for _, candidate in ipairs(visiblePlates) do
        if not candidate:IsForbidden() and candidate:IsVisible() then
            local token = candidate.namePlateUnitToken
            local frame = candidate.UnitFrame
            if Readable(token) and not token and frame and not frame:IsForbidden() then token = frame.unit end
            if Readable(token) and token then
                local same = UnitIsUnit(token, unit)
                if Readable(same) and same then return candidate end
            end
        end
    end
end

local function HideMarkers()
    for _, marker in ipairs(shown) do if marker:IsShown() then marker:Hide() end end
    wipe(shown)
end

local function Refresh(force)
    if not enabled then return end
    if not IsInGroup() or IsInRaid() then HideMarkers(); return end
    local changed = force
    for i = 1, 4 do
        local unit = "party" .. i .. "target"
        local guid, hostile = UnitGUID(unit), HostileMob(unit)
        if not Readable(guid) then guid = nil end
        -- A restricted identity cannot provide a stable change signature.
        -- Retain identity-based fallback checks for those targets.
        if hostile and not guid then changed = true end
        if lastGUIDs[i] ~= guid or lastHostile[i] ~= hostile then changed = true end
        lastGUIDs[i], lastHostile[i] = guid, hostile
    end
    if not changed then return end
    HideMarkers()
    visiblePlates = C_NamePlate.GetNamePlates()
    wipe(plateByGUID)
    for _, plate in ipairs(visiblePlates) do
        if not plate:IsForbidden() then
            local frame = plate.UnitFrame
            local token = plate.namePlateUnitToken
            if Readable(token) and not token and frame and not frame:IsForbidden() then token = frame.unit end
            if Readable(token) and token then
                local guid = UnitGUID(token)
                if Readable(guid) and guid then plateByGUID[guid] = plate end
            end
        end
    end

    local targets = {}
    for i = 1, 4 do
        local member = "party" .. i
        local unit = member .. "target"
        if lastHostile[i] then
            local class = UnitClassBase(member)
            local color = Readable(class) and class and RAID_CLASS_COLORS[class]
            local plate = color and FindPlate(unit, lastGUIDs[i])
            if plate and not plate:IsForbidden() and plate:IsVisible() then
                local colors = targets[plate] or {}
                targets[plate] = colors
                colors[#colors + 1] = color
            end
        end
    end

    for plate, colors in pairs(targets) do
        local frame = plate.UnitFrame
        if frame and not frame:IsForbidden() then
            local container = frame.HealthBarsContainer
            local bar = (container and container.healthBar) or frame.healthBar
            if bar and not bar:IsForbidden() and bar:IsVisible() then
                local name = frame.name
                local anchor = name and name:IsVisible() and name or bar
                local row = markers[bar] or {}
                markers[bar] = row
                for i, color in ipairs(colors) do
                    local marker = row[i]
                    if not marker then
                        marker = bar:CreateTexture(nil, "OVERLAY", nil, 7)
                        marker:SetTexture(arrowTexture)
                        marker:SetSize(SIZE, SIZE)
                        row[i] = marker
                    end
                    marker:ClearAllPoints()
                    marker:SetPoint("BOTTOM", anchor, "TOP", (i - (#colors + 1) / 2) * SPACING, OFFSET)
                    marker:SetVertexColor(color.r, color.g, color.b)
                    marker:Show()
                    shown[#shown + 1] = marker
                end
            end
        end
    end
end

local function QueueRefresh()
    if not enabled or queued or not IsInGroup() or IsInRaid() then return end
    queued = true
    C_Timer.After(0, function() queued = false; Refresh(true) end)
end

local function UpdatePolling()
    if ticker then ticker:Cancel(); ticker = nil end
    if enabled and IsInGroup() and not IsInRaid() then
        -- Some remote target changes do not deliver UNIT_TARGET. Poll only in
        -- a party, and avoid all plate scans/UI writes if targets are unchanged.
        ticker = C_Timer.NewTicker(0.5, function() Refresh(false) end)
    else
        HideMarkers()
    end
    QueueRefresh()
end

events:SetScript("OnEvent", function(_, event, unit)
    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        UpdatePolling()
    elseif event ~= "UNIT_TARGET" or (type(unit) == "string" and unit:match("^party%d$")) then
        QueueRefresh()
    end
end)

Suite.RegisterFeature("partyTargets", "Party target arrows",
    "Show class-colored arrows above enemies targeted by party members (outside raids).",
    function(value)
        enabled = value
        events:UnregisterAllEvents()
        if ticker then
            ticker:Cancel()
            ticker = nil
        end
        HideMarkers()
        wipe(lastGUIDs)
        wipe(lastHostile)
        wipe(plateByGUID)
        visiblePlates = nil
        if enabled then
            for _, event in ipairs({"GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "UNIT_TARGET",
                "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED"}) do events:RegisterEvent(event) end
            UpdatePolling()
        end
    end)
