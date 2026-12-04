-- A standalone overlay: combat updates never modify Blizzard's protected frames.
local _, Suite = ...
local events = CreateFrame("Frame")
local enabled, dead, indicator = false, false, nil

local function Accessible(region)
    local kind = type(region)
    return (kind == "table" or kind == "userdata") and
        (not region.IsForbidden or not region:IsForbidden())
end
local function Portrait()
    local player = _G.PlayerFrame
    if not Accessible(player) then return end
    local container = player.PlayerFrameContainer
    for _, key in ipairs({"PlayerPortrait", "portrait", "Portrait"}) do
        if Accessible(player[key]) then return player[key] end
        if Accessible(container) and Accessible(container[key]) then return container[key] end
    end
    if Accessible(_G.PlayerPortrait) then return _G.PlayerPortrait end
    if Accessible(_G.PlayerFramePortrait) then return _G.PlayerFramePortrait end
end
local function Setup()
    if InCombatLockdown() then return end
    local portrait = Portrait()
    if not portrait then return end
    if not indicator then
        indicator = CreateFrame("Frame", "JmoSuitePortraitCombat", UIParent, "BackdropTemplate")
        indicator:SetSize(88, 28)
        indicator:SetFrameStrata("HIGH")
        indicator:EnableMouse(false)
        indicator:SetIgnoreParentAlpha(true)
        indicator:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
        indicator:SetBackdropColor(0.7, 0.015, 0.015, 1)
        indicator:SetBackdropBorderColor(1, 0.25, 0.12, 1)
        local icon = indicator:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("LEFT", 4, 0)
        icon:SetSize(20, 20)
        icon:SetTexture("Interface\\Icons\\Ability_DualWield")
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local label = indicator:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label:SetPoint("CENTER", 11, 0)
        label:SetTextColor(1, 1, 1, 1)
        label:SetText("COMBAT")
        indicator:Hide()
    end
    indicator:ClearAllPoints()
    indicator:SetPoint("TOP", portrait, "BOTTOM", 0, -9)
end
local function Refresh()
    if indicator then
        if enabled and not dead and InCombatLockdown() then indicator:Show()
        else indicator:Hide() end
    end
end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_DEAD" then dead = true
    elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" or event == "PLAYER_ENTERING_WORLD" then dead = false end
    if event ~= "PLAYER_REGEN_DISABLED" then Setup() end
    Refresh()
end)
Suite.RegisterFeature("portraitCombat", "Player portrait combat indicator",
    "Show a bright red COMBAT badge attached below your portrait while you are in combat.",
    function(value)
        enabled = value
        events:UnregisterAllEvents()
        if enabled then
            Setup()
            for _, event in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
                "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "ADDON_LOADED"}) do events:RegisterEvent(event) end
        end
        Refresh()
    end)
