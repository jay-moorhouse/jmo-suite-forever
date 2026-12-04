-- Independently movable mana/rage display. Never branch on restricted power values.
local _, Suite = ...
local enabled, editing, queued = false, false, false
local events = CreateFrame("Frame")
local display, fill, grip, caption, done, visibilityCurve
local borderTextures, backgroundTextures = {}, {}
local drinkFrame, drinkBar, drinkIcon, drinkRim, drinkText, drinkTicker, drinkDeadline, drinkDuration, drinkSeconds
local drinkFoodIcon
local drinkCircle = "Interface\\AddOns\\JmoSuite\\CircleFill.tga"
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
    if drinkFoodIcon then drinkFoodIcon:Hide() end
    if drinkText and drinkSeconds ~= nil then drinkText:SetText("") end
    drinkSeconds = nil
end
local function TickDrinking()
    if not drinkDeadline then return end
    local remaining = math.max(0, drinkDeadline - GetTime())
    if remaining <= 0 then StopDrinking(); QueueUpdate(); return end
    local seconds = math.ceil(remaining)
    if drinkSeconds ~= seconds then
        drinkSeconds = seconds
        drinkText:SetText(seconds .. "s")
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
    local food = buffs.auras[Suite.GetSpellName(433) or "Food"]
    local foodExpiration = food and food.expirationTime
    local eating = aura == buffs.auras[refreshmentName] or
        (Readable(foodExpiration) and type(foodExpiration) == "number" and foodExpiration > GetTime())
    drinkFoodIcon:SetShown(eating)
    drinkIcon:ClearAllPoints()
    drinkIcon:SetPoint("TOP", eating and -11 or 0, -8)
    if eating then
        local foodTexture = food and food.icon
        drinkFoodIcon:SetTexture(Readable(foodTexture) and type(foodTexture) == "number" and foodTexture or "Interface\\Icons\\INV_Misc_Food_15")
    end
    if drinkDeadline == expiration and drinkDuration == duration then return end
    StopDrinking()
    drinkFoodIcon:SetShown(eating)
    drinkDeadline, drinkDuration = expiration, duration
    local icon = aura.icon
    drinkIcon:SetTexture(Readable(icon) and type(icon) == "number" and icon or "Interface\\Icons\\INV_Drink_07")
    drinkBar:SetCooldown(expiration - duration, duration)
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
    local dark = db.darkTheme
    local darkness = dark and 75 or 0
    if paintedDarkness == darkness and paintedEditing == editing and paintedPower == activePower then return end
    paintedDarkness, paintedEditing, paintedPower = darkness, editing, activePower
    -- Dark mode styles the backdrop and border; resource fills stay vivid.
    if activePower == RAGE then fill:SetStatusBarColor(1, 0.12, 0.1, 1)
    else fill:SetStatusBarColor(0.1, 0.4, 1, 1) end
    for _, texture in ipairs(backgroundTextures) do
        local shade = darkness > 0 and 0.012 or 0.025
        texture:SetVertexColor(shade, shade, shade, 0.98)
    end
    if drinkRim then drinkRim:SetVertexColor(0.12, 0.12, 0.12, 1) end
    for _, texture in ipairs(borderTextures) do
        texture:SetVertexColor(editing and 1 or 0.015, editing and 0.8 or 0.015, editing and 0 or 0.015, 1)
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
    display:SetSize(Number(saved.width, 400, 80, 1800), Number(saved.height, 12, 12, 80))
    display:SetPoint(point, UIParent, relativePoint,
        Number(saved.x, 0, -10000, 10000), Number(saved.y, 160, -10000, 10000))
    display:SetClampedToScreen(true)
    display:SetMovable(true)
    display:SetResizable(true)
    display:SetResizeBounds(80, 12, 1800, 80)
    display:SetAlpha(0)
    display:EnableMouse(false)
    display:RegisterForDrag("LeftButton")
    display:SetScript("OnDragStart", function()
        if editing and not InCombatLockdown() then moving = true; display:StartMoving() end
    end)
    display:SetScript("OnDragStop", StopMoving)

    fill = CreateFrame("StatusBar", nil, display)
    fill:SetPoint("TOPLEFT", display, "TOPLEFT", 3, -3)
    fill:SetPoint("BOTTOMRIGHT", display, "BOTTOMRIGHT", -3, 3)
    fill:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    fill:SetStatusBarColor(0.1, 0.4, 1, 1)
    fill:SetMinMaxValues(0, 1)
    fill:EnableMouse(false)

    -- Nine slices preserve six-pixel corners while the bar stretches. The
    -- separate rim draws above the live fill with a three-pixel dark outline.
    local function Slices(owner, layer, asset, list, center)
        local function Piece(u1, u2, v1, v2, point, x, y, width, height, endPoint, endX, endY)
            local texture = owner:CreateTexture(nil, layer)
            texture:SetTexture("Interface\\AddOns\\JmoSuite\\" .. asset)
            texture:SetTexCoord(u1, u2, v1, v2)
            texture:SetPoint(point, display, point, x, y)
            if width then texture:SetWidth(width) end
            if height then texture:SetHeight(height) end
            if endPoint then texture:SetPoint(endPoint, display, endPoint, endX, endY) end
            list[#list + 1] = texture
        end
        Piece(0, .25, 0, .25, "TOPLEFT", 0, 0, 6, 6)
        Piece(.75, 1, 0, .25, "TOPRIGHT", 0, 0, 6, 6)
        Piece(0, .25, .75, 1, "BOTTOMLEFT", 0, 0, 6, 6)
        Piece(.75, 1, .75, 1, "BOTTOMRIGHT", 0, 0, 6, 6)
        Piece(.25, .75, 0, .25, "TOPLEFT", 6, 0, nil, 6, "TOPRIGHT", -6, 0)
        Piece(.25, .75, .75, 1, "BOTTOMLEFT", 6, 0, nil, 6, "BOTTOMRIGHT", -6, 0)
        Piece(0, .25, .25, .75, "TOPLEFT", 0, -6, 6, nil, "BOTTOMLEFT", 0, 6)
        Piece(.75, 1, .25, .75, "TOPRIGHT", 0, -6, 6, nil, "BOTTOMRIGHT", 0, 6)
        if center then Piece(.25, .75, .25, .75, "TOPLEFT", 6, -6, nil, nil, "BOTTOMRIGHT", -6, 6) end
    end
    Slices(display, "BACKGROUND", "RoundBarFill.tga", backgroundTextures, true)
    Slices(fill, "OVERLAY", "RoundBarRim.tga", borderTextures, false)

    drinkFrame = CreateFrame("Frame", "JmoSuiteDrinkingFrame", display)
    drinkFrame:SetPoint("BOTTOM", display, "TOP", 0, 9)
    drinkFrame:SetSize(64, 64)
    drinkFrame:EnableMouse(false)
    local drinkBackground = drinkFrame:CreateTexture(nil, "BACKGROUND")
    drinkBackground:SetAllPoints()
    drinkBackground:SetTexture(drinkCircle)
    drinkBackground:SetVertexColor(0.015, 0.015, 0.015, 1)
    drinkIcon = drinkFrame:CreateTexture(nil, "ARTWORK")
    drinkIcon:SetPoint("TOP", 0, -8)
    drinkIcon:SetSize(22, 22)
    drinkIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    drinkIcon:SetTexture("Interface\\Icons\\INV_Drink_07")
    local mask = drinkFrame:CreateMaskTexture()
    mask:SetTexture(drinkCircle, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(drinkIcon)
    drinkIcon:AddMaskTexture(mask)
    drinkFoodIcon = drinkFrame:CreateTexture("JmoSuiteDrinkingFoodIcon", "ARTWORK")
    drinkFoodIcon:SetPoint("TOP", 11, -8)
    drinkFoodIcon:SetSize(22, 22)
    drinkFoodIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local foodMask = drinkFrame:CreateMaskTexture()
    foodMask:SetTexture(drinkCircle, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    foodMask:SetAllPoints(drinkFoodIcon)
    drinkFoodIcon:AddMaskTexture(foodMask)
    drinkFoodIcon:Hide()
    drinkBar = CreateFrame("Cooldown", "JmoSuiteDrinkingProgress", drinkFrame, "CooldownFrameTemplate")
    drinkBar:SetAllPoints(drinkFrame)
    drinkBar:SetReverse(false) -- Remaining-time ring: full at the start, empty at expiry.
    drinkBar:SetDrawEdge(false)
    drinkBar:SetUseCircularEdge(true)
    drinkBar:SetDrawBling(false)
    drinkBar:SetSwipeTexture("Interface\\AddOns\\JmoSuite\\CircleRim.tga", 0.1, 0.4, 1, 1)
    drinkBar:SetHideCountdownNumbers(true)
    drinkBar:EnableMouse(false)
    drinkRim = drinkFrame:CreateTexture(nil, "BACKGROUND", nil, 1)
    drinkRim:SetTexture("Interface\\AddOns\\JmoSuite\\CircleRim.tga")
    drinkRim:SetAllPoints(drinkFrame)
    drinkBar:Hide()
    drinkFrame:Hide()
    drinkText = drinkBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    drinkText:SetPoint("CENTER", drinkBar, "CENTER", 0, -10)
    drinkText:SetTextColor(1, 1, 1, 1)
    drinkText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 20, "OUTLINE")
    drinkText:SetText("")

    caption = display:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    caption:SetPoint("BOTTOMLEFT", display, "TOPLEFT", 0, 6)
    caption:SetText("Drag to move; corner to resize. Saves for this character.")
    caption:Hide()
    done = Suite.CreateButton(nil, display)
    done:SetSize(54, 22)
    done:SetPoint("LEFT", display, "RIGHT", 8, 0)
    done:SetText("Done")
    Suite.StylePrimaryButton(done)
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
    if not enabled then print("Jmo Suite: enable Show resource bar in /jmo > Appearance first."); return end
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
    "Show the movable mana/rage bar and circular drinking indicator. Disable to hide both. Mana hides when full; rage hides when empty. Layout saves per character.",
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
