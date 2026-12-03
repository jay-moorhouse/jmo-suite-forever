-- Independently movable mana/rage display. Never branch on restricted power values.
local _, Suite = ...
local enabled, editing, queued = false, false, false
local events = CreateFrame("Frame")
local display, fill, grip, caption, done, visibilityCurve
local borderTextures = {}
local drinkFrame, drinkBar, drinkText, drinkTicker, drinkDeadline, drinkDuration, drinkSeconds
local barBackdrop = {bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1}
local watchingDrink = false
local moving, classPower, warned = false, nil, false
local paintedDarkness, paintedEditing, paintedPower
local MANA, RAGE = 0, 1
local activePower = MANA
local MANA_CLASSES = {MAGE = true, PRIEST = true, WARLOCK = true, PALADIN = true,
    SHAMAN = true, DRUID = true, HUNTER = true, EVOKER = true}
local POINTS = {TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
    RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true}
local Update, SetEditing, QueueUpdate
local function Readable(value) return not issecretvalue or not issecretvalue(value) end
local function Number(value, default, low, high)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then return default end
    return math.max(low, math.min(high, value))
end
local function ResourceType()
    if classPower ~= nil then return classPower or nil end
    local class
    if UnitClassBase then class = UnitClassBase("player")
    elseif UnitClass then local _, token = UnitClass("player"); class = token end
    if not Readable(class) or not class then return nil end
    classPower = class == "WARRIOR" and RAGE or (MANA_CLASSES[class] and MANA or false)
    return classPower or nil
end
local function StopDrinking()
    if drinkTicker then drinkTicker:Cancel(); drinkTicker = nil end
    drinkDeadline, drinkDuration = nil, nil
    if drinkBar and drinkBar:IsShown() then drinkBar:Hide() end
    if drinkFrame and drinkFrame:IsShown() then drinkFrame:Hide() end
    if drinkText and drinkSeconds ~= nil then drinkText:SetText("") end
    drinkSeconds = nil
end
local function TickDrinking()
    if not drinkDeadline then return end
    local remaining = math.max(0, drinkDeadline - GetTime())
    if remaining <= 0 then StopDrinking(); QueueUpdate(); return end
    drinkBar:SetValue(math.max(0, drinkDuration - remaining))
    local seconds = math.ceil(remaining)
    if drinkSeconds ~= seconds then
        drinkSeconds = seconds
        drinkText:SetText("Drinking: " .. seconds .. "s")
    end
end
local function RefreshDrinking()
    if activePower ~= MANA or editing or InCombatLockdown() then StopDrinking(); return end
    local dead = UnitIsDeadOrGhost("player")
    if not Readable(dead) or dead then StopDrinking(); return end
    local buffs = Suite.GetPlayerBuffs()
    if not buffs then StopDrinking(); return end
    local drinkName = Suite.GetSpellName(430) or "Drink"
    local refreshmentName = Suite.GetSpellName(57073) or "Refreshment"
    local aura = buffs.auras[drinkName] or buffs.auras[refreshmentName]
    if not aura then StopDrinking(); return end
    local duration, expiration = aura.duration, aura.expirationTime
    if not Readable(duration) or not Readable(expiration) or type(duration) ~= "number" or
        type(expiration) ~= "number" or duration <= 0 or expiration <= GetTime() then StopDrinking(); return end
    if drinkDeadline == expiration and drinkDuration == duration then return end
    StopDrinking()
    drinkDeadline, drinkDuration = expiration, duration
    drinkBar:SetMinMaxValues(0, duration)
    TickDrinking()
    drinkBar:Show()
    drinkFrame:Show()
    drinkTicker = C_Timer.NewTicker(0.1, TickDrinking)
end
local function CharacterSettings()
    if type(JmoSuiteCharDB) ~= "table" then JmoSuiteCharDB = {} end
    if type(JmoSuiteCharDB.manaBarLayout) ~= "table" then
        -- Seed each character from the former shared layout without sharing its table.
        local previous = JmoSuiteDB and JmoSuiteDB.manaBarLayout
        local layout = {}
        if type(previous) == "table" then
            for key, value in pairs(previous) do layout[key] = value end
        end
        JmoSuiteCharDB.manaBarLayout = layout
    end
    return JmoSuiteCharDB
end
local function SavePosition()
    -- Only our own, freely positioned frame is measured; no Blizzard region is read.
    local point, _, relativePoint, x, y = display:GetPoint(1)
    local width, height = display:GetSize()
    CharacterSettings().manaBarLayout = {point = point, relativePoint = relativePoint,
        x = x, y = y, width = width, height = height}
end
local function StopMoving()
    if not moving then return end
    display:StopMovingOrSizing()
    moving = false
    SavePosition()
end
function Suite.RefreshManaBarTheme()
    if not display or not fill then return end
    local db = JmoSuiteDB or {}
    -- Match the action-button artwork's darkness setting.
    local dark = db.darkTheme and (not db.darkThemeAreas or db.darkThemeAreas.actions ~= false)
    local darkness = dark and Number(db.darkThemeDarkness, 75, 0, 90) or 0
    if paintedDarkness == darkness and paintedEditing == editing and paintedPower == activePower then return end
    paintedDarkness, paintedEditing, paintedPower = darkness, editing, activePower
    -- Dark mode styles the backdrop and border; resource fills stay vivid.
    if activePower == RAGE then fill:SetStatusBarColor(1, 0.12, 0.1, 1)
    else fill:SetStatusBarColor(0.1, 0.4, 1, 1) end
    for _, frame in ipairs({display, drinkFrame}) do
        if darkness > 0 then frame:SetBackdropColor(0.01, 0.01, 0.015, 0.98)
        else frame:SetBackdropColor(0.025, 0.025, 0.025, 0.95) end
        frame:SetBackdropBorderColor(editing and 1 or 0, editing and 0.8 or 0, 0, 1)
    end
    local shade = 1 - darkness / 100
    for _, texture in ipairs(borderTextures) do
        texture:SetDesaturated(darkness > 0)
        texture:SetVertexColor(editing and 1 or shade, editing and 0.8 or shade, editing and 0 or shade, 1)
    end
end
local function Setup()
    if display then return true end
    if InCombatLockdown() then return false end
    if not UnitPowerPercent or not C_CurveUtil or not C_CurveUtil.CreateCurve or
        not Enum or not Enum.LuaCurveType or not Enum.LuaCurveType.Linear then
        if not warned then print("Jmo Suite: the mana bar requires native power curves on this client."); warned = true end
        return false
    end
    local manaCurve = C_CurveUtil.CreateCurve()
    manaCurve:SetType(Enum.LuaCurveType.Linear)
    manaCurve:AddPoint(0, 1)
    -- Allow for native percentage rounding just below 1 at full mana.
    manaCurve:AddPoint(0.99999, 1)
    manaCurve:AddPoint(0.999999, 0)
    manaCurve:AddPoint(1, 0)
    local rageCurve = C_CurveUtil.CreateCurve()
    rageCurve:SetType(Enum.LuaCurveType.Linear)
    rageCurve:AddPoint(0, 0)
    rageCurve:AddPoint(0.000001, 1)
    rageCurve:AddPoint(1, 1)
    visibilityCurve = {[MANA] = manaCurve, [RAGE] = rageCurve}

    display = CreateFrame("Frame", "JmoSuiteManaBar", UIParent, "BackdropTemplate")
    local saved = CharacterSettings().manaBarLayout
    local point = POINTS[saved.point] and saved.point or "BOTTOM"
    local relativePoint = POINTS[saved.relativePoint] and saved.relativePoint or point
    display:SetSize(Number(saved.width, 400, 80, 1800), Number(saved.height, 12, 6, 80))
    display:SetPoint(point, UIParent, relativePoint,
        Number(saved.x, 0, -10000, 10000), Number(saved.y, 160, -10000, 10000))
    display:SetClampedToScreen(true)
    display:SetMovable(true)
    display:SetResizable(true)
    display:SetResizeBounds(80, 6, 1800, 80)
    display:SetBackdrop(barBackdrop)
    display:SetBackdropColor(0.025, 0.025, 0.025, 0.95)
    display:SetBackdropBorderColor(0, 0, 0, 1)
    display:SetAlpha(0)
    display:EnableMouse(false)
    display:RegisterForDrag("LeftButton")
    display:SetScript("OnDragStart", function()
        if editing and not InCombatLockdown() then moving = true; display:StartMoving() end
    end)
    display:SetScript("OnDragStop", StopMoving)

    fill = CreateFrame("StatusBar", nil, display)
    fill:SetPoint("TOPLEFT", display, "TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", display, "BOTTOMRIGHT", -2, 2)
    fill:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    fill:SetStatusBarColor(0.1, 0.4, 1, 1)
    fill:SetMinMaxValues(0, 1)
    fill:EnableMouse(false)

    -- Slice the classic action-button rim into corners and edges so it keeps
    -- its bevel when the bar is wide, rather than stretching a square button.
    local function AddBorder(frame, bar)
    local outer, inner, innerEnd, outerEnd = 0.1875, 0.3125, 0.6875, 0.8125
    local function Border(left, right, top, bottom, point, relativePoint, x, y, width, height, endPoint, endRelative, endX, endY)
        local texture = bar:CreateTexture(nil, "OVERLAY")
        texture:SetTexture("Interface\\Buttons\\UI-Quickslot2")
        texture:SetTexCoord(left, right, top, bottom)
        texture:SetPoint(point, frame, relativePoint, x, y)
        if width then texture:SetWidth(width) end
        if height then texture:SetHeight(height) end
        if endPoint then texture:SetPoint(endPoint, frame, endRelative, endX, endY) end
        borderTextures[#borderTextures + 1] = texture
    end
    Border(outer, inner, outer, inner, "TOPLEFT", "TOPLEFT", 0, 0, 2, 2)
    Border(innerEnd, outerEnd, outer, inner, "TOPRIGHT", "TOPRIGHT", 0, 0, 2, 2)
    Border(outer, inner, innerEnd, outerEnd, "BOTTOMLEFT", "BOTTOMLEFT", 0, 0, 2, 2)
    Border(innerEnd, outerEnd, innerEnd, outerEnd, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0, 2, 2)
    Border(inner, innerEnd, outer, inner, "TOPLEFT", "TOPLEFT", 2, 0, nil, 2, "TOPRIGHT", "TOPRIGHT", -2, 0)
    Border(inner, innerEnd, innerEnd, outerEnd, "BOTTOMLEFT", "BOTTOMLEFT", 2, 0, nil, 2, "BOTTOMRIGHT", "BOTTOMRIGHT", -2, 0)
    Border(outer, inner, inner, innerEnd, "TOPLEFT", "TOPLEFT", 0, -2, 2, nil, "BOTTOMLEFT", "BOTTOMLEFT", 0, 2)
    Border(innerEnd, outerEnd, inner, innerEnd, "TOPRIGHT", "TOPRIGHT", 0, -2, 2, nil, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 2)
    end
    AddBorder(display, fill)

    drinkFrame = CreateFrame("Frame", "JmoSuiteDrinkingFrame", display, "BackdropTemplate")
    drinkFrame:SetPoint("BOTTOMLEFT", display, "TOPLEFT", 0, 0)
    drinkFrame:SetPoint("BOTTOMRIGHT", display, "TOPRIGHT", 0, 0)
    drinkFrame:SetSize(display:GetSize())
    drinkFrame:SetBackdrop(barBackdrop)
    drinkFrame:EnableMouse(false)
    display:SetScript("OnSizeChanged", function(_, _, height)
        drinkFrame:SetHeight(height)
    end)
    drinkBar = CreateFrame("StatusBar", "JmoSuiteDrinkingProgress", drinkFrame)
    drinkBar:SetPoint("TOPLEFT", drinkFrame, "TOPLEFT", 2, -2)
    drinkBar:SetPoint("BOTTOMRIGHT", drinkFrame, "BOTTOMRIGHT", -2, 2)
    drinkBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    drinkBar:SetStatusBarColor(0.1, 0.4, 1, 1)
    drinkBar:EnableMouse(false)
    AddBorder(drinkFrame, drinkBar)
    drinkBar:Hide()
    drinkFrame:Hide()
    drinkText = drinkBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    drinkText:SetPoint("CENTER", drinkBar, "CENTER", 0, 0)
    drinkText:SetTextColor(1, 1, 1, 1)
    drinkText:SetText("")

    caption = display:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    caption:SetPoint("BOTTOMLEFT", display, "TOPLEFT", 0, 6)
    caption:SetText("Drag to move; corner to resize. Saves for this character.")
    caption:Hide()
    done = CreateFrame("Button", nil, display, "UIPanelButtonTemplate")
    done:SetSize(54, 22)
    done:SetPoint("LEFT", display, "RIGHT", 8, 0)
    done:SetText("Done")
    done:SetScript("OnClick", function() SetEditing(false) end)
    done:Hide()

    grip = CreateFrame("Button", nil, display)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT")
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function(_, button)
        if editing and button == "LeftButton" and not InCombatLockdown() then
            moving = true; display:StartSizing("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", StopMoving)
    grip:Hide()
    Suite.RefreshManaBarTheme()
    return true
end
Update = function()
    if not enabled then StopDrinking(); if display then display:SetAlpha(0) end; return end
    local power = ResourceType()
    if not editing and power == nil then if display then display:SetAlpha(0) end; return end
    if power ~= nil then activePower = power end
    if not Setup() then return end
    if power == MANA and not watchingDrink then
        Suite.WatchPlayerBuffs("drinking", QueueUpdate)
        watchingDrink = true
    end
    RefreshDrinking()
    Suite.RefreshManaBarTheme()
    if editing then fill:SetValue(1); display:SetAlpha(1); return end
    -- The native widgets/curve consume secrets directly. No power comparisons,
    -- arithmetic, formatting, or GetAlpha reads in addon Lua.
    fill:SetValue(UnitPowerPercent("player", activePower, false))
    if drinkDeadline then display:SetAlpha(1)
    else display:SetAlpha(UnitPowerPercent("player", activePower, false, visibilityCurve[activePower])) end
end
SetEditing = function(value)
    if value and (not enabled or InCombatLockdown()) then return false end
    if value and not Setup() then return false end
    if not value then StopMoving() end
    editing = value
    if display then
        display:EnableMouse(value)
        display:SetFrameStrata(value and "DIALOG" or "MEDIUM")
        Suite.RefreshManaBarTheme()
        grip:SetShown(value); caption:SetShown(value); done:SetShown(value)
    end
    Update()
    return true
end
function Suite.OpenManaBarEditor()
    if not enabled then print("Jmo Suite: enable Movable mana / rage bar in /jmo first."); return end
    if InCombatLockdown() then print("Jmo Suite: move or resize the mana bar after combat."); return end
    SetEditing(not editing)
end
QueueUpdate = function()
    if queued then return end
    queued = true
    C_Timer.After(0, function() queued = false; Update() end)
end
events:SetScript("OnEvent", function(_, event, unit, power)
    if event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
        if unit ~= "player" then return end
        if Readable(power) and power and power ~= "MANA" and power ~= "RAGE" then return end
    elseif event == "UNIT_DISPLAYPOWER" then
        if unit ~= "player" then return end
    elseif event == "PLAYER_REGEN_DISABLED" and editing then
        SetEditing(false)
    end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_DEAD" then StopDrinking() end
    QueueUpdate()
end)
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Enter", function() if enabled then SetEditing(true) end end, events)
    EventRegistry:RegisterCallback("EditMode.Exit", function() if editing then SetEditing(false) end end, events)
end
Suite.RegisterFeature("actionBarMana", "Movable mana / rage bar",
    "Warriors get rage; mana classes get mana. While drinking, shows a matching progress bar attached above the mana bar with the drink buff's remaining time. Mana otherwise hides when full; rage hides when empty. /jmo mana moves/resizes; layout saves per character.",
    function(value)
        if not value and editing then SetEditing(false) end
        enabled = value
        if not value then StopDrinking() end
        Suite.UnwatchPlayerBuffs("drinking")
        watchingDrink = false
        events:UnregisterAllEvents()
        if enabled then
            for _, event in ipairs({"UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER"}) do
                events:RegisterUnitEvent(event, "player")
            end
            for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
                "PLAYER_REGEN_DISABLED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST"}) do events:RegisterEvent(event) end
            QueueUpdate()
        elseif display then display:SetAlpha(0) end
    end)
