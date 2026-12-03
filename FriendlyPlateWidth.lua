-- Half-width friendly health bars. Never read restricted frame anchors or sizes.
local _, Suite = ...
local enabled, queued, loggedIn = false, false, false
local events = CreateFrame("Frame")
local records, hooked = setmetatable({}, {__mode = "k"}), setmetatable({}, {__mode = "k"})
local pending, fullRefresh = {}, false
local TYPES, SCALE = "nameplateSimplifiedTypes", "nameplateSimplifiedScale"
local Queue
local function Readable(value) return not issecretvalue or not issecretvalue(value) end
local function Accessible(frame) return frame and (not frame.IsForbidden or not frame:IsForbidden()) end
local function Editable(frame) return Accessible(frame) and Suite.CanChangeRegion(frame) end
local function DirtyLayouts()
    for _, record in pairs(records) do record.dirty = true end
end
local function SavedCVars()
    if type(JmoSuiteDB.friendlyPlateSizeCVars) ~= "table" then JmoSuiteDB.friendlyPlateSizeCVars = {} end
    local saved = JmoSuiteDB.friendlyPlateSizeCVars
    if type(saved.types) ~= "table" then saved.types = {} end
    return saved
end
local function SetType(index, value)
    if C_CVar.GetCVarBitfield(TYPES, index) == value then return true end
    local ok, result = pcall(C_CVar.SetCVarBitfield, TYPES, index, value)
    return ok and result ~= false and C_CVar.GetCVarBitfield(TYPES, index) == value
end
local function ApplyCVars()
    local saved = SavedCVars()
    if not C_CVar or not C_CVar.GetCVar or not C_CVar.SetCVar or
        not C_CVar.GetCVarBitfield or not C_CVar.SetCVarBitfield then return false end
    -- Release the shared scale override left by version 2.8.2. Never set a new scale.
    if saved.scale ~= nil then
        if tonumber(C_CVar.GetCVar(SCALE)) ~= tonumber(saved.scale) then
            local ok, result = pcall(C_CVar.SetCVar, SCALE, saved.scale)
            if not ok or result == false or tonumber(C_CVar.GetCVar(SCALE)) ~= tonumber(saved.scale) then return false end
        end
        saved.scale = nil
    end
    if enabled then
        local types = Enum and Enum.NamePlateSimplifiedType
        if not types or not types.FriendlyPlayer or not types.FriendlyNpc then return false end
        for _, index in ipairs({types.FriendlyPlayer, types.FriendlyNpc}) do
            local current = C_CVar.GetCVarBitfield(TYPES, index)
            if type(current) ~= "boolean" then return false end
            if saved.types[index] == nil then saved.types[index] = current end
            -- Native simplified mode would also shrink height and text.
            if not SetType(index, false) then return false end
        end
    else
        for index, value in pairs(saved.types) do
            if SetType(index, value) then saved.types[index] = nil end
        end
    end
    return true
end
local function Restore(frame, record)
    if InCombatLockdown() or not Editable(frame) or not securecallfunction or not frame.UpdateAnchors then return false end
    record.restoring = true
    -- Blizzard reconstructs its own layout, including level badges and Classic borders.
    -- Pass the native method itself through the barrier; no addon wrapper/options.
    securecallfunction(frame.UpdateAnchors, frame)
    record.restoring = false
    records[frame] = nil
    return true
end
local function UpdatePlate(plate)
    -- These two frames are only read/referenced. Check write permission on the
    -- actual bar regions below, rather than rejecting an otherwise editable bar.
    if not Accessible(plate) or not Accessible(plate.UnitFrame) then return end
    local frame = plate.UnitFrame
    local record = records[frame]
    local unit = plate.namePlateUnitToken
    if not Readable(unit) then return end
    if not unit then unit = plate.unitToken end
    if not Readable(unit) then return end
    if not unit then unit = frame.unit end
    if not Readable(unit) or type(unit) ~= "string" then return end
    local friendly, self = UnitIsFriend("player", unit), UnitIsUnit("player", unit)
    if not Readable(friendly) or not Readable(self) then return end
    if not friendly or self then if record then Restore(frame, record) end; return end
    local options = NamePlateSetupOptions
    local container, cast = frame.HealthBarsContainer, frame.CastBarsContainer
    local bar = container and container.healthBar
    if not options or not Editable(container) or not Accessible(cast) or not Editable(bar) or
        not frame.UpdateAnchors or not securecallfunction or not C_NamePlate.GetNamePlateSize then return end
    local width = C_NamePlate.GetNamePlateSize()
    local inset, spacing = options.insetWidth, options.castBarToHealthBarSpacing
    if not Readable(width) or type(width) ~= "number" or width <= 0 or
        type(inset) ~= "number" or type(spacing) ~= "number" then return end
    local classic = options.useClassicHealthBar
    local horizontal, vertical, borderWidth = options.horizontalScale, options.verticalScale, options.healthBarBorderWidth
    local background = bar.bgTexture
    if classic and (not Editable(background) or type(horizontal) ~= "number" or
        type(vertical) ~= "number" or type(borderWidth) ~= "number") then return end
    local desired = (width - 2 * inset) / 2
    if desired <= 0 then return end
    if record and not record.dirty and record.plate == plate and record.container == container and record.bar == bar and
        record.background == background and record.name == frame.name and record.width == desired and record.classic == classic and
        record.horizontal == horizontal and record.vertical == vertical and record.borderWidth == borderWidth and
        record.spacing == spacing then return end
    record = {plate = plate, container = container, bar = bar, background = background, name = frame.name,
        width = desired, classic = classic, horizontal = horizontal,
        vertical = vertical, borderWidth = borderWidth, spacing = spacing}
    records[frame] = record
    if not hooked[frame] and Editable(frame) then
        hooked[frame] = true
        hooksecurefunc(frame, "UpdateAnchors", function(self)
            local state = records[self]
            if state and state.restoring then return end
            if state then records[self] = nil end
            if enabled then Queue() end
        end)
    end
    -- Blizzard already sets the correct height. Only replace horizontal anchoring.
    container:ClearAllPoints()
    container:SetPoint("BOTTOM", cast, "TOP", 0, spacing)
    container:SetWidth(desired)
    if classic then
        -- Classic artwork has fixed horizontal padding and a fixed-width border.
        -- Halve those horizontal values too, preserving vertical padding and fonts.
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", container, "TOPLEFT", 3.5 * horizontal / 2, 0.5 * vertical)
        bar:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -20.75 * horizontal / 2, 0.5 * vertical)
        background:SetWidth(borderWidth / 2)
    end
    local name = frame.name
    if Editable(name) then
        -- Opposing left/right anchors impose a bar-sized text box and ellipsis.
        -- One centered anchor with automatic width lets the full name extend out.
        -- Blizzard's name FontString already has wordwrap=false.
        name:ClearAllPoints()
        name:SetWidth(0)
        local styles = NamePlateConstants and NamePlateConstants.NAME_ANCHOR_STYLES
        if styles and styles.InsideHealthBar and options.unitNameAnchorStyle == styles.InsideHealthBar then
            name:SetPoint("CENTER", container, "CENTER", 0, 0)
        else
            local gap = options.healthBarToNameAboveSpacing or 2
            if Readable(frame.showOnlyName) and frame.showOnlyName == true then gap = 2 end
            name:SetPoint("BOTTOM", container, "TOP", 0, gap)
        end
    end
end
local function Refresh()
    loggedIn = loggedIn or (IsLoggedIn and IsLoggedIn())
    if not loggedIn then return end
    -- CVars and native layout restoration still wait; editable bar geometry can
    -- update during combat independently of those settings.
    if InCombatLockdown() then
        if not enabled then return end
    elseif not ApplyCVars() then return end
    if enabled and C_NamePlate then
        if fullRefresh and C_NamePlate.GetNamePlates then
            for _, plate in ipairs(C_NamePlate.GetNamePlates()) do UpdatePlate(plate) end
        elseif C_NamePlate.GetNamePlateForUnit then
            for unit in pairs(pending) do UpdatePlate(C_NamePlate.GetNamePlateForUnit(unit)) end
        end
        -- A newly bound plate can make Blizzard relayout existing friendly bars.
        -- Revisit our affected bars without another complete nameplate-list scan.
        for frame, record in pairs(records) do
            if record.dirty then
                if record.plate.UnitFrame ~= frame then records[frame] = nil
                else UpdatePlate(record.plate) end
            end
        end
    else
        for frame, record in pairs(records) do Restore(frame, record) end
        local saved = SavedCVars()
        if not next(records) and not next(saved.types) and saved.scale == nil then events:UnregisterAllEvents() end
    end
    fullRefresh = false
    wipe(pending)
end
Queue = function(unit)
    if unit then pending[unit] = true else fullRefresh = true end
    if queued then return end
    queued = true
    C_Timer.After(0, function() queued = false; Refresh() end)
end
events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_LOGOUT" then enabled = false; Refresh()
    elseif event == "CVAR_UPDATE" then
        if type(unit) == "string" and unit:lower():find("nameplate", 1, true) then Queue() end
    elseif event == "NAME_PLATE_UNIT_ADDED" or event == "UNIT_FACTION" then
        if Readable(unit) and type(unit) == "string" and unit:match("^nameplate%d+$") then
            if event == "NAME_PLATE_UNIT_ADDED" then DirtyLayouts() end
            Queue(unit)
        end
    else
        if event == "PLAYER_LOGIN" then loggedIn = true end
        if event == "PLAYER_REGEN_ENABLED" then DirtyLayouts() end
        Queue()
    end
end)
if C_NamePlate and C_NamePlate.SetNamePlateSize then
    hooksecurefunc(C_NamePlate, "SetNamePlateSize", function() if enabled then Queue() end end)
end
Suite.RegisterFeature("halfWidthFriendlyPlates", "Half-width friendly health bars",
    "Make friendly health bars and borders 50% width, keeping normal height and font size. Ally names extend past the bar without truncation. Editable bars update during combat; protected changes retry afterward. Native smaller-friendly mode is disabled outside combat.",
    function(value)
        enabled = value
        events:UnregisterAllEvents()
        if enabled then
            for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
                "NAME_PLATE_UNIT_ADDED", "UNIT_FACTION", "CVAR_UPDATE"}) do events:RegisterEvent(event) end
        else
            local saved = SavedCVars()
            if next(records) or next(saved.types) or saved.scale ~= nil then
                for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_REGEN_ENABLED"}) do events:RegisterEvent(event) end
            end
        end
        Queue()
    end)
