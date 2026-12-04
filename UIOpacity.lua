local _, Suite = ...
local events = CreateFrame("Frame")
local originalIgnore = setmetatable({}, { __mode = "k" })
local initialized = false
local refreshQueued = false
local pinnedNameplates = setmetatable({}, { __mode = "k" })
local pendingUnits, pendingFrames = {}, {}
local fullRefresh = false
local function PlatesEnabled() return not Suite.NameplatesEnabled or Suite.NameplatesEnabled() end

local function Readable(value) return not issecretvalue or not issecretvalue(value) end

local function CanChangePlate(frame)
    return Suite.CanChangeRegion(frame) and frame.SetIgnoreParentAlpha
end

local function PinNameplateFrame(frame)
    if not PlatesEnabled() then return end
    if not CanChangePlate(frame) then return end
    local ignore, alpha = frame:IsIgnoringParentAlpha(), frame:GetAlpha()
    if not Readable(ignore) or not Readable(alpha) then return end
    local state=pinnedNameplates[frame]
    if state then
        state.updating=true
        if ignore~=true then frame:SetIgnoreParentAlpha(true) end
        if alpha~=1 then frame:SetAlpha(1) end
        state.updating=false
        return
    end
    state={ignore=ignore,alpha=alpha}; pinnedNameplates[frame]=state
    if ignore~=true then frame:SetIgnoreParentAlpha(true) end
    if alpha~=1 then frame:SetAlpha(1) end
    local function KeepOpaque(self, value, ignoreParent)
        if state.updating then return end
        if Readable(value) then
            if ignoreParent then state.ignore=value else state.alpha=value end
        end
        if not PlatesEnabled() then return end
        if Readable(value) and ((ignoreParent and value == true) or (not ignoreParent and value == 1)) then return end
        if not CanChangePlate(self) then return end
        state.updating = true
        -- Do not inspect alpha arguments: combat values can be restricted.
        if ignoreParent then self:SetIgnoreParentAlpha(true) else self:SetAlpha(1) end
        state.updating = false
    end
    hooksecurefunc(frame, "SetAlpha", function(self, value) KeepOpaque(self, value, false) end)
    hooksecurefunc(frame, "SetIgnoreParentAlpha", function(self, value) KeepOpaque(self, value, true) end)
end

local function PinPlate(plate)
    if not PlatesEnabled() then return end
    if not plate or (plate.IsForbidden and plate:IsForbidden()) then return end
    PinNameplateFrame(plate)
    PinNameplateFrame(plate.UnitFrame)
end

local function RefreshNameplates()
    if not PlatesEnabled() then
        for frame,state in pairs(pinnedNameplates) do
            if CanChangePlate(frame) then
                state.updating=true
                local alpha,ignore=frame:GetAlpha(),frame:IsIgnoringParentAlpha()
                if not Readable(alpha) or alpha~=state.alpha then frame:SetAlpha(state.alpha) end
                if not Readable(ignore) or ignore~=state.ignore then frame:SetIgnoreParentAlpha(state.ignore) end
                state.updating=false
            end
        end
        return
    end
    if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        PinPlate(plate)
    end
end

local function Normalize(value)
    value = tonumber(value)
    if not value or value ~= value then return 100 end
    return math.max(20, math.min(100, math.floor(value + 0.5)))
end

local function Exclude(frame)
    if not frame or not frame.SetIgnoreParentAlpha then return end
    if not Suite.CanChangeRegion(frame) then return end
    if originalIgnore[frame] == nil then
        local ignore = frame:IsIgnoringParentAlpha()
        if issecretvalue and issecretvalue(ignore) then return end
        originalIgnore[frame] = ignore
    end
    local ignore = frame:IsIgnoringParentAlpha()
    if not Readable(ignore) or ignore ~= true then frame:SetIgnoreParentAlpha(true) end
end

local function Apply(refreshPlates)
    if initialized and refreshPlates ~= false then RefreshNameplates() end
    if not initialized or InCombatLockdown() then return end
    local percent = JmoSuiteDB.uiOpacity
    if percent < 100 then
        -- Ignore inherited alpha, preserving each frame's own fades and opacity.
        -- The native indoor minimap renderer can turn black below full alpha.
        -- Exclude the terrain widget itself; its surrounding artwork may fade.
        Exclude(_G.Minimap)
        Exclude(_G.CompactRaidFrameContainer)
        Exclude(_G.CompactRaidFrameManager)
        Exclude(_G.RaidFrame)
        -- Older clients can display raid members outside the compact container.
        for index = 1, 40 do
            Exclude(_G["CompactRaidFrame" .. index])
            Exclude(_G["RaidGroupButton" .. index])
        end
    else
        for frame, ignore in pairs(originalIgnore) do
            if Suite.CanChangeRegion(frame) then
                frame:SetIgnoreParentAlpha(ignore)
                originalIgnore[frame] = nil
            end
        end
    end
    if Suite.CanChangeRegion(UIParent) then
        local alpha = UIParent:GetAlpha()
        if not Readable(alpha) or alpha ~= percent / 100 then UIParent:SetAlpha(percent / 100) end
    end
end

local function QueueRefresh(event, value)
    if event == "ADDON_LOADED" and (type(value) ~= "string" or
        (not value:find("^Blizzard_Compact") and not value:find("^Blizzard_CUF"))) then return end
    if event == "NAME_PLATE_UNIT_ADDED" and value then
        pendingUnits[value] = true
    elseif event == "NAME_PLATE_CREATED" and type(value) == "table" then
        pendingFrames[value] = true
    else
        fullRefresh = true
    end
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0, function()
        refreshQueued = false
        if fullRefresh then
            Apply()
        else
            for unit in pairs(pendingUnits) do PinPlate(C_NamePlate.GetNamePlateForUnit(unit)) end
            for frame in pairs(pendingFrames) do PinPlate(frame) end
        end
        fullRefresh = false
        wipe(pendingUnits)
        wipe(pendingFrames)
    end)
end

local function SetOpacity(value)
    JmoSuiteDB.uiOpacity = Normalize(value)
    Apply(false)
end
Suite.RefreshNameplateOpacity = function() QueueRefresh() end

function Suite.InitializeOpacity()
    JmoSuiteDB.uiOpacity = Normalize(JmoSuiteDB.uiOpacity)
    initialized = true
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("ADDON_LOADED")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("NAME_PLATE_CREATED")
    events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    events:SetScript("OnEvent", function(_, event, value) QueueRefresh(event, value) end)
    QueueRefresh()
end

function Suite.CreateOpacityOptions(panel, y)
    local slider = CreateFrame("Slider", "JmoSuiteUIOpacitySlider", panel, "OptionsSliderTemplate")
    Suite.StyleSlider(slider)
    slider:SetPoint("TOPLEFT", 50, y - 18)
    slider:SetWidth(260)
    slider:SetMinMaxValues(20, 100)
    slider:SetValueStep(1)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    _G[slider:GetName() .. "Low"]:SetText("20%")
    _G[slider:GetName() .. "High"]:SetText("100%")
    local label = _G[slider:GetName() .. "Text"]
    slider:SetScript("OnValueChanged", function(_, value)
        SetOpacity(value)
        label:SetText("UI opacity: " .. JmoSuiteDB.uiOpacity .. "%")
    end)
    slider:SetScript("OnShow", function(self)
        self:SetValue(JmoSuiteDB.uiOpacity)
        label:SetText("UI opacity: " .. JmoSuiteDB.uiOpacity .. "%")
    end)
    slider:SetValue(JmoSuiteDB.uiOpacity)
    label:SetText("UI opacity: " .. JmoSuiteDB.uiOpacity .. "%")

    local help = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    help:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, -24)
    help:SetPoint("RIGHT", panel, "RIGHT", -24, 0)
    help:SetJustifyH("LEFT")
    help:SetText("Fade maps, bars, menus, bags, chat and unit frames. Minimap terrain stays opaque; raid frames keep their opacity. Nameplates stay opaque when Nameplate modifications is enabled.\nCombat changes apply afterward. Set 100% to restore normal UI opacity.")

    local reset = Suite.CreateButton(nil, panel)
    reset:SetSize(100, 22)
    reset:SetPoint("LEFT", slider, "RIGHT", 24, 0)
    reset:SetText("Reset (100%)")
    reset:SetScript("OnClick", function() slider:SetValue(100) end)
end

SLASH_JMOSUITEOPACITY1 = "/jmoalpha"
SlashCmdList.JMOSUITEOPACITY = function(message)
    local value = message:match("^%s*(.-)%s*$")
    if value == "" then
        if Suite.OpenOptions then Suite.OpenOptions() end
    elseif value:lower() == "reset" or tonumber(value) then
        SetOpacity(value:lower() == "reset" and 100 or value)
        print("Jmo Suite: UI opacity " .. JmoSuiteDB.uiOpacity .. "%." ..
            (InCombatLockdown() and " Applies after combat." or ""))
    else
        print("Jmo Suite: /jmoalpha [20-100 or reset]")
    end
end
