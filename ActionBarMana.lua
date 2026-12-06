-- Independently movable mana/rage display. Never branch on restricted power values.
local _, Suite = ...
local enabled, editing, queued = false, false, false
local events = CreateFrame("Frame")
local display, fill, grip, caption, done, visibilityCurve
local borderTextures, backgroundTextures = {}, {}
local refreshments = {food = {}, drink = {}}
local drinkTicker, refreshmentLayout
local drinkCircle = "Interface\\AddOns\\JmoSuite\\CircleFill.tga"
local watchingDrink = false
local moving, classPower, warned = false, nil, false
local paintedDarkness, paintedEditing, paintedPower
local MANA, RAGE = 0, 1
local activePower = MANA
local regenText, regenDirty = nil, true
local regenState, regenDefault, regenNative
local regenTimer, regenExpires
local MANA_CLASSES = {MAGE = true, PRIEST = true, WARLOCK = true, PALADIN = true,
    SHAMAN = true, DRUID = true, HUNTER = true, EVOKER = true}
local POINTS = {TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
    RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true}
local Update, SetEditing, QueueUpdate
local function Readable(value) return not issecretvalue or not issecretvalue(value) end
local function StopRegenEstimate()
    if regenTimer then regenTimer:Cancel(); regenTimer = nil end
    regenExpires = nil
    regenDirty = true
end
local function TrackManaCast(spellID)
    if activePower ~= MANA or not Readable(spellID) or type(spellID) ~= "number" or
        not C_Spell or not C_Spell.GetSpellPowerCost then return end
    local ok, costs = pcall(C_Spell.GetSpellPowerCost, spellID)
    if not ok or type(costs) ~= "table" then return end
    for _, cost in ipairs(costs) do
        if Readable(cost.type) and type(cost.type) == "number" and cost.type == MANA and
            Readable(cost.cost) and type(cost.cost) == "number" and cost.cost > 0 then
            StopRegenEstimate()
            regenExpires = GetTime() + 5
            local timer
            timer = C_Timer.NewTimer(5, function()
                if regenTimer ~= timer then return end
                regenTimer, regenExpires = nil, nil
                regenDirty = true
                QueueUpdate()
            end)
            regenTimer = timer
            return
        end
    end
end
local function RefreshRegen()
    if not regenDirty then return end
    regenDirty = false
    if activePower ~= MANA or not GetManaRegen then regenText:Hide(); regenState:Hide(); return end
    -- Keep restricted stats in native formatting: no arithmetic, comparisons,
    -- or caching of the returned values in addon Lua. Estimate the active rate
    -- from successful mana-cost casts; the displayed number is mana per second.
    local normal, casting = GetManaRegen()
    local recent = regenExpires and GetTime() < regenExpires
    if recent then regenText:SetFormattedText("%.0f", casting)
    else regenText:SetFormattedText("%.0f", normal) end
    -- Native aura layers show two chevrons for boosts, or three exclusively
    -- for drinking/Evocation, which take priority over other active boosts.
    -- Drinking remains available as a fallback if the native display cannot load.
    local boosted = not regenNative and refreshments.drink.deadline ~= nil
    regenDefault.first:SetShown(boosted or not recent)
    regenDefault.second:SetShown(boosted)
    regenDefault.third:SetShown(boosted)
    regenText:Show()
    regenState:Show()
end
local function RegenChevrons(owner, anchor, name, count)
    local frame = CreateFrame("Frame", name, owner)
    frame:SetSize(27, 10); frame:EnableMouse(false)
    frame:SetPoint("LEFT", anchor, "LEFT", 0, 0)
    for index, key in ipairs({"first", "second", "third"}) do
        local texture = frame:CreateTexture(nil, "OVERLAY")
        texture:SetSize(8, 10); texture:SetPoint("LEFT", frame, "LEFT", (index - 1) * 9, 0)
        texture:SetTexture("Interface\\AddOns\\JmoSuite\\RegenChevron.tga")
        texture:SetVertexColor(0.67, 0.86, 1, 1)
        texture:SetShown(index <= (count or 3))
        frame[key] = texture
    end
    return frame
end
local function BuildRegenState()
    regenState = CreateFrame("Frame", "JmoSuiteManaRegenState", fill)
    regenState:SetPoint("LEFT", regenText, "RIGHT", 6, 0)
    regenState:SetSize(30, 12); regenState:EnableMouse(false)
    local canvas = regenState
    local native
    local layers = {}
    local ok = C_AddOns and C_AddOns.LoadAddOn and pcall(function()
        local loaded = C_AddOns.LoadAddOn("Blizzard_AuraContainer")
        if not loaded then error("native aura display unavailable") end
        local function Tier(owner, name, key, roots, count)
            local container = CreateFrame("AuraContainer", name, owner, "CustomAuraContainerTemplate")
            layers[#layers + 1] = container
            container:SetPoint("TOPLEFT", regenState, "TOPLEFT")
            container:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Horizontal)
            container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
            container:SetFlowLayoutAnchorPoint("TOPLEFT")
            local ids = {}
            for _, root in ipairs(roots) do
                for _, id in ipairs((Suite.IndicatorSpellAliases and Suite.IndicatorSpellAliases[root]) or {root}) do ids[id] = true end
            end
            container:AddAuraGroup(key, "HELPFUL", {
                candidateFilters={includeSpellIDs=ids}, maxFrameCount=1,
                layout={elementWidth=31,elementHeight=12,elementSpacing=0,groupSpacing=0,layoutIndex=1},
                initializeFrame=function(button)
                    button:SetSize(31, 12)
                    button:SetMouseClickEnabled(false); button:EnableMouseMotion(false)
                    RegenChevrons(button, button, nil, count)
                end,
            })
            -- Native layout clips every lower-priority marker while this tier
            -- is active; Lua never inspects the aura or its restricted layout.
            local mask = CreateFrame("Frame", nil, owner, "DisableUntrustedLayoutScriptsTemplate")
            layers[#layers + 1] = mask
            mask:SetClipsChildren(true)
            mask:SetPoint("TOPLEFT", container, "TOPRIGHT", -1, 0)
            mask:SetPoint("BOTTOMRIGHT", regenState, "BOTTOMRIGHT", 0, 0)
            local lower = CreateFrame("Frame", nil, mask, "DisableUntrustedLayoutScriptsTemplate")
            lower:SetAllPoints(regenState); lower:EnableMouse(false)
            container:SetUnit("player")
            return container, lower
        end
        local recovery
        recovery, canvas = Tier(regenState, "JmoSuiteManaRecoveryNative", "manaRecovery", {430, 57073, 12051}, 3)
        -- Attuned alone is not a regen boost; Energized is the temporary Leyline effect.
        native, canvas = Tier(canvas, "JmoSuiteManaRegenNative", "manaRegenBoost", {29166, 16191, 1325257, 1259705, 1270842}, 2)
    end)
    if ok then regenNative = native
    else
        for _, layer in ipairs(layers) do
            layer:Hide(); if layer.SetEnabled then pcall(layer.SetEnabled, layer, false) end
        end
        canvas = regenState
    end
    regenDefault = RegenChevrons(canvas, regenState, "JmoSuiteManaRegenDefault")
end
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
local function StopRefreshment(state)
    if not state.deadline then return end
    state.deadline, state.duration, state.seconds = nil, nil, nil
    if state == refreshments.drink then regenDirty = true end
    state.pulse:Stop()
    state.frame:SetAlpha(1)
    state.bar:Hide(); state.frame:Hide(); state.text:SetText("")
end
local function LayoutRefreshments()
    local both = refreshments.food.deadline and refreshments.drink.deadline
    local layout = both and "both" or (refreshments.food.deadline and "food" or "drink")
    if refreshmentLayout == layout then return end
    refreshmentLayout = layout
    for kind, state in pairs(refreshments) do
        if state.frame then
            state.frame:ClearAllPoints()
            state.frame:SetPoint("BOTTOM", display, "TOP", both and (kind == "food" and -38 or 38) or 0, 9)
        end
    end
end
local function StopDrinking()
    if drinkTicker then drinkTicker:Cancel(); drinkTicker = nil end
    for _, state in pairs(refreshments) do StopRefreshment(state) end
end
local function TickDrinking()
    local now, expired = GetTime(), false
    for _, state in pairs(refreshments) do
        if state.deadline then
            local remaining = math.max(0, state.deadline - now)
            if remaining <= 0 then StopRefreshment(state); expired = true
            else
                local seconds = math.ceil(remaining)
                if state.seconds ~= seconds then state.seconds = seconds; state.text:SetText(seconds .. "s") end
            end
        end
    end
    if not refreshments.food.deadline and not refreshments.drink.deadline and drinkTicker then
        drinkTicker:Cancel(); drinkTicker = nil
    end
    if expired then LayoutRefreshments(); QueueUpdate() end
end
local function SetRefreshment(state, aura, fallback, combined)
    if not aura then StopRefreshment(state); return end
    local duration, expiration = aura.duration, aura.expirationTime
    if not Readable(duration) or not Readable(expiration) or type(duration) ~= "number" or
        type(expiration) ~= "number" or duration <= 0 or expiration <= GetTime() then StopRefreshment(state); return end
    local icon = aura.icon
    state.icon:SetTexture(not combined and Readable(icon) and type(icon) == "number" and icon or fallback)
    if state.deadline == expiration and state.duration == duration then return end
    state.deadline, state.duration, state.seconds = expiration, duration, nil
    if state == refreshments.drink then regenDirty = true end
    state.bar:SetCooldown(expiration - duration, duration)
    state.bar:Show(); state.frame:Show()
    if not state.pulse:IsPlaying() then state.pulse:Play() end
end
local function RefreshDrinking()
    if editing or InCombatLockdown() then StopDrinking(); return end
    local dead = UnitIsDeadOrGhost("player")
    if not Readable(dead) or dead then StopDrinking(); return end
    local buffs = Suite.GetPlayerBuffs()
    if not buffs then StopDrinking(); return end
    local combined = buffs.auras[Suite.GetSpellName(57073) or "Refreshment"]
    local food = buffs.auras[Suite.GetSpellName(433) or "Food"] or combined
    local drink = buffs.auras[Suite.GetSpellName(430) or "Drink"] or combined
    SetRefreshment(refreshments.food, food, "Interface\\Icons\\INV_Misc_Food_15", food == combined)
    SetRefreshment(refreshments.drink, drink, "Interface\\Icons\\INV_Drink_07", drink == combined)
    LayoutRefreshments()
    TickDrinking()
    if (refreshments.food.deadline or refreshments.drink.deadline) and not drinkTicker then
        drinkTicker = C_Timer.NewTicker(0.1, TickDrinking)
    end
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
    for _, state in pairs(refreshments) do
        if state.rim then state.rim:SetVertexColor(0.12, 0.12, 0.12, 1) end
    end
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

    regenText = fill:CreateFontString("JmoSuiteManaRegenText", "OVERLAY", "GameFontHighlightSmall")
    regenText:SetPoint("LEFT", fill, "LEFT", 4, 0)
    regenText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    regenText:SetTextColor(1, 1, 1, 1)
    BuildRegenState()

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

    for kind, state in pairs(refreshments) do
        local name = kind == "food" and "Eating" or "Drinking"
        local frame = CreateFrame("Frame", "JmoSuite" .. name .. "Frame", display)
        frame:SetPoint("BOTTOM", display, "TOP", 0, 9)
        frame:SetSize(64, 64); frame:EnableMouse(false)
        local background = frame:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints(); background:SetTexture(drinkCircle)
        background:SetVertexColor(0.015, 0.015, 0.015, 1)
        local icon = frame:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOP", 0, -7); icon:SetSize(26, 26)
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local mask = frame:CreateMaskTexture()
        mask:SetTexture(drinkCircle, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon); icon:AddMaskTexture(mask)
        local bar = CreateFrame("Cooldown", "JmoSuite" .. name .. "Progress", frame, "CooldownFrameTemplate")
        bar:SetAllPoints(frame)
        bar:SetReverse(false) -- Remaining-time ring: full at the start, empty at expiry.
        bar:SetDrawEdge(false); bar:SetUseCircularEdge(true); bar:SetDrawBling(false)
        if kind == "food" then bar:SetSwipeTexture("Interface\\AddOns\\JmoSuite\\CircleRim.tga", 0.9, 0.65, 0.18, 1)
        else bar:SetSwipeTexture("Interface\\AddOns\\JmoSuite\\CircleRim.tga", 0.1, 0.4, 1, 1) end
        bar:SetHideCountdownNumbers(true); bar:EnableMouse(false)
        local rim = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
        rim:SetTexture("Interface\\AddOns\\JmoSuite\\CircleRim.tga"); rim:SetAllPoints(frame)
        local text = bar:CreateFontString("JmoSuite" .. name .. "Text", "OVERLAY", "GameFontHighlightLarge")
        text:SetPoint("CENTER", bar, "CENTER", 0, -12)
        text:SetTextColor(1, 1, 1, 1)
        text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 20, "OUTLINE"); text:SetText("")
        -- The native animation engine handles this soft breath, with no Lua animation polling.
        local pulse = frame:CreateAnimationGroup()
        pulse:SetLooping("BOUNCE")
        local alpha = pulse:CreateAnimation("Alpha")
        alpha:SetFromAlpha(0.84); alpha:SetToAlpha(1); alpha:SetDuration(0.9); alpha:SetSmoothing("IN_OUT")
        state.frame, state.icon, state.bar, state.rim, state.text, state.pulse = frame, icon, bar, rim, text, pulse
        bar:Hide(); frame:Hide()
    end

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
    if power ~= nil and not watchingDrink then
        Suite.WatchPlayerBuffs("drinking", QueueUpdate)
        watchingDrink = true
    end
    RefreshDrinking()
    RefreshRegen()
    Suite.RefreshManaBarTheme()
    if editing then fill:SetValue(1); display:SetAlpha(1); return end
    -- The native widgets/curve consume secrets directly. No power comparisons,
    -- arithmetic, formatting, or GetAlpha reads in addon Lua.
    fill:SetValue(UnitPowerPercent("player", activePower, false))
    if refreshments.food.deadline or refreshments.drink.deadline then display:SetAlpha(1)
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
events:SetScript("OnEvent", function(_, event, unit, power, spellID)
    if event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
        if unit ~= "player" then return end
        if Readable(power) and power and power ~= "MANA" and power ~= "RAGE" then return end
    elseif event == "UNIT_DISPLAYPOWER" or event == "UNIT_STATS" or event == "UNIT_AURA" then
        if unit ~= "player" then return end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if unit ~= "player" then return end
        TrackManaCast(spellID)
    elseif event == "PLAYER_REGEN_DISABLED" and editing then
        SetEditing(false)
    end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_DEAD" then StopDrinking() end
    if event == "PLAYER_DEAD" or event == "PLAYER_ENTERING_WORLD" then StopRegenEstimate() end
    if event ~= "UNIT_POWER_FREQUENT" and event ~= "UNIT_MAXPOWER" then regenDirty = true end
    QueueUpdate()
end)
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Enter", function() if enabled then SetEditing(true) end end, events)
    EventRegistry:RegisterCallback("EditMode.Exit", function() if editing then SetEditing(false) end end, events)
end
Suite.RegisterFeature("actionBarMana", "Movable mana / rage bar",
    "Show the movable mana/rage bar, estimated current mana regeneration per second using the five-second rule, and separate pulsing food/drink countdown circles. Mana hides when full; rage hides when empty. Layout saves per character.",
    function(value)
        if not value and editing then SetEditing(false) end
        enabled = value
        regenDirty = true
        if not value then StopDrinking(); StopRegenEstimate() end
        Suite.UnwatchPlayerBuffs("drinking")
        watchingDrink = false
        events:UnregisterAllEvents()
        if enabled then
            for _, event in ipairs({"UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_STATS", "UNIT_AURA", "UNIT_SPELLCAST_SUCCEEDED"}) do
                events:RegisterUnitEvent(event, "player")
            end
            for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
                "PLAYER_REGEN_DISABLED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_EQUIPMENT_CHANGED", "SPELLS_CHANGED",
                "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST"}) do events:RegisterEvent(event) end
            QueueUpdate()
        elseif display then display:SetAlpha(0) end
    end)
