-- Follow rendered fills instead of reading restricted health or mana values.
local _, Suite = ...
local enabled = false
local LINE_WIDTH = 2
local markers = setmetatable({}, { __mode = "k" })
local resourceHooks = setmetatable({}, { __mode = "k" })
local plateBars = setmetatable({}, {__mode="k"})
local function PlatesEnabled() return not Suite.NameplatesEnabled or Suite.NameplatesEnabled() end

local function AttachToBar(bar)
    if not enabled then return end
    if not bar or not bar.GetStatusBarTexture then return end
    if bar.IsForbidden and bar:IsForbidden() then return end
    if plateBars[bar] and not PlatesEnabled() then
        local marker=markers[bar]
        if marker and Suite.CanChangeRegion(marker) and marker:IsShown() then marker:Hide() end
        return
    end

    local personal = PersonalResourceDisplayFrame
    if personal and not (personal.IsForbidden and personal:IsForbidden()) and bar == personal.PowerBar then
        local powerType = UnitPowerType("player")
        if (issecretvalue and issecretvalue(powerType)) or powerType ~= 0 then
            local marker = markers[bar]
            if marker and marker:IsShown() and Suite.CanChangeRegion(marker) then marker:Hide() end
            return
        end
    end

    local fill = bar:GetStatusBarTexture()
    if not fill then return end

    local marker = markers[bar]
    if not marker then
        -- Creating child frames can change a protected parent's frame tree.
        -- Retry after combat instead of attempting protected setup now.
        if not Suite.CanChangeRegion(bar) then return end
        -- Draw just beyond the fill, clipped to the bar. At full health the
        -- entire line is outside the clip, without inspecting health or mana.
        local clip = CreateFrame("Frame", nil, bar)
        clip:SetAllPoints(bar)
        clip:SetClipsChildren(true)
        local overlay = CreateFrame("Frame", nil, clip)
        overlay:SetAllPoints(bar)
        marker = overlay:CreateTexture(nil, "OVERLAY", nil, 7)
        marker:SetColorTexture(1, 1, 1, 1)
        marker:SetWidth(LINE_WIDTH)
        markers[bar] = marker

        -- Re-anchor if another nameplate addon replaces the fill texture.
        hooksecurefunc(bar, "SetStatusBarTexture", AttachToBar)
    end

    if not Suite.CanChangeRegion(marker) then return end
    if marker.jmoFill ~= fill then
        marker:ClearAllPoints()
        marker:SetPoint("TOPLEFT", fill, "TOPRIGHT", 0, 0)
        marker:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT", 0, 0)
        marker.jmoFill = fill
    end
    if not marker:IsShown() then marker:Show() end
end

local function AttachToPlate(plate)
    if not plate then return end
    if plate.IsForbidden and plate:IsForbidden() then return end
    local frame = plate.UnitFrame
    if not frame then return end
    if frame.IsForbidden and frame:IsForbidden() then return end

    -- Forever uses the modern container; retain the older layout as a fallback.
    local container = frame.HealthBarsContainer
    local bar=(container and container.healthBar) or frame.healthBar
    if bar then plateBars[bar]=true; AttachToBar(bar) end
end

local function RefreshPersonalResource()
    local frame = PersonalResourceDisplayFrame
    if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
    if not resourceHooks[frame] and frame.UpdatePowerBar then
        resourceHooks[frame] = true
        -- A method post-hook handles resource changes without touching scripts.
        hooksecurefunc(frame, "UpdatePowerBar", function()
            AttachToBar(frame.PowerBar)
        end)
    end
    AttachToBar(frame.PowerBar)
end

local function RefreshVisiblePlates()
    if PlatesEnabled() then
        for _, plate in ipairs(C_NamePlate.GetNamePlates()) do AttachToPlate(plate) end
    else
        for bar in pairs(plateBars) do AttachToBar(bar) end
    end
    RefreshPersonalResource()
end

local function HideMarkers()
    local complete = true
    for _, marker in pairs(markers) do
        if Suite.CanChangeRegion(marker) then marker:Hide() else complete = false end
    end
    return complete
end

local events = CreateFrame("Frame")
local queued, refreshAll, refreshPersonal = false, false, false
local pendingUnits = {}
local function QueueRefresh(event, unit)
    if event == "NAME_PLATE_UNIT_ADDED" then
        pendingUnits[unit] = true
    elseif event == "UNIT_DISPLAYPOWER" or event == "ADDON_LOADED" then
        refreshPersonal = true
    else
        refreshAll = true
    end
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        if enabled then
            if refreshAll then
                RefreshVisiblePlates()
            else
                if refreshPersonal then RefreshPersonalResource() end
                for token in pairs(pendingUnits) do AttachToPlate(C_NamePlate.GetNamePlateForUnit(token)) end
            end
        end
        refreshAll, refreshPersonal = false, false
        wipe(pendingUnits)
    end)
end
Suite.RefreshNameplateHealthEdges = function() QueueRefresh() end
events:SetScript("OnEvent", function(self, event, unit)
    if not enabled then
        if HideMarkers() then self:UnregisterAllEvents() end
        return
    end
    if event == "UNIT_DISPLAYPOWER" and unit ~= "player" then return end
    if event == "ADDON_LOADED" and unit ~= "Blizzard_PersonalResourceDisplay" then return end
    QueueRefresh(event, unit)
end)

Suite.RegisterFeature("healthEdge", "Health / mana edge markers",
    "Show a thin white line on nameplate health bars and the personal resource display's mana bar. Hidden when full.",
    function(value)
        enabled = value
        if enabled then
            events:RegisterEvent("PLAYER_ENTERING_WORLD")
            events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
            events:RegisterEvent("PLAYER_REGEN_ENABLED")
            events:RegisterEvent("ADDON_LOADED")
            events:RegisterEvent("UNIT_DISPLAYPOWER")
            QueueRefresh()
        else
            events:UnregisterAllEvents()
            if not HideMarkers() then
                events:RegisterEvent("PLAYER_REGEN_ENABLED")
            end
        end
    end)
