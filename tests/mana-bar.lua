local directory = ...
local Suite, frames, timers, callbacks = {}, {}, {}, {}
local toggle, combat, fraction, secretMode = nil, false, 1, false
local queries, classReads = 0, 0
local powerType = 0
local playerClass = "PRIEST"
local drinkClock, drinkAura, drinkDead, drinkListener = 100, nil, false, nil
local foodAura
local drinkTickers = {}
local regenQueries, normalRegen, castingRegen = 0, 12.6, 3
local regenTimers, spellCosts = {}, {}
local nativeRegen, boostSpell, failNative = nil, nil, false
local nativeRecovery, secondBoost
Suite.IndicatorSpellAliases={[430]={430,431}, [12051]={12051,28763}}
AnchorUtil={FlowLayoutAxis={Horizontal=1}, FlowDirection={Right=1, Down=2}}
C_AddOns={LoadAddOn=function(name) assert(name=="Blizzard_AuraContainer"); return not failNative end}
C_Spell = {GetSpellPowerCost = function(id)
    if id == 999 then error("spell data unavailable") end
    return spellCosts[id]
end}
function GetManaRegen()
    regenQueries = regenQueries + 1
    return normalRegen, castingRegen
end
function GetTime() return drinkClock end
function UnitIsDeadOrGhost() return drinkDead end
function Suite.GetSpellName(id) return ({[430] = "Localized Drink", [433] = "Localized Food", [57073] = "Localized Refreshment"})[id] end
function Suite.GetPlayerBuffs()
    assert(not combat, "drinking progress read auras during combat")
    local auras = drinkAura and {[drinkAura.name] = drinkAura} or {}
    if foodAura then auras[foodAura.name] = foodAura end
    return {auras = auras}
end
function Suite.WatchPlayerBuffs(key, callback) assert(key == "drinking"); drinkListener = callback end
function Suite.UnwatchPlayerBuffs(key) assert(key == "drinking"); drinkListener = nil end
local secrets = setmetatable({}, {__mode = "k"})
local function Secret(value)
    local result = setmetatable({}, {__lt = function() error("compared secret power") end,
        __le = function() error("compared secret power") end,
        __sub = function() error("used secret power arithmetic") end,
        __tostring = function() error("formatted secret power") end})
    secrets[result] = value
    return result
end
local function NativeValue(value) return secrets[value] or value end
function issecretvalue(value) return secrets[value] ~= nil end
function InCombatLockdown() return combat end
function UnitClassBase() classReads = classReads + 1; return playerClass end
function UnitPowerType() return powerType end
UIParent = {name = "UIParent"}
MultiBarBottomRight = setmetatable({}, {__index = function() error("movable bar accessed Blizzard action bar") end})
JmoSuiteDB = {}
JmoSuiteCharDB = nil
Enum = {LuaCurveType = {Linear = 0}}
EventRegistry = {RegisterCallback = function(_, event, callback, owner)
    callbacks[event] = {callback = callback, owner = owner}
end}
C_CurveUtil = {CreateCurve = function()
    local curve = {points = {}}
    function curve:SetType(value) assert(value == 0) end
    function curve:AddPoint(x, y) self.points[#self.points + 1] = {x, y} end
    return curve
end}
function UnitPowerPercent(unit, power, unmodified, curve)
    assert(unit == "player" and power == (playerClass == "WARRIOR" and 1 or 0) and unmodified == false)
    queries = queries + 1
    local result = fraction
    if curve then
        for index = 2, #curve.points do
            local left, right = curve.points[index - 1], curve.points[index]
            if fraction >= left[1] and fraction <= right[1] then
                result = left[2] + (right[2] - left[2]) * (fraction - left[1]) / (right[1] - left[1])
                break
            end
        end
    end
    return secretMode and Secret(result) or result
end
C_Timer = {After = function(_, callback) timers[#timers + 1] = callback end}
C_Timer.NewTimer = function(delay, callback)
    local timer = {delay = delay, callback = callback}
    function timer:Cancel() self.cancelled = true end
    regenTimers[#regenTimers + 1] = timer
    return timer
end
C_Timer.NewTicker = function(interval, callback)
    local ticker = {interval = interval, callback = callback}
    function ticker:Cancel() self.cancelled = true end
    drinkTickers[#drinkTickers + 1] = ticker
    return ticker
end
local function Control(kind, name, parent)
    assert(parent ~= MultiBarBottomRight, "created a child of a protected Blizzard frame")
    if parent then assert(not combat, "created display controls in combat") end
    local frame = {kind = kind, name = name, parent = parent, scripts = {}, events = {}, points = {}, shown = true}
    frames[#frames + 1] = frame
    if name then _G[name] = frame end
    function frame:SetScript(event, callback) assert(event ~= "OnUpdate", "introduced per-frame polling"); self.scripts[event] = callback end
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:RegisterUnitEvent(event, unit) assert(unit == "player"); self.events[event] = true end
    function frame:UnregisterAllEvents() self.events = {} end
    function frame:SetSize(width, height) self.width, self.height = width, height end
    function frame:GetSize() return self.width, self.height end
    function frame:SetPoint(...) self.points[#self.points + 1] = {...} end
    function frame:GetPoint(index) assert(self.name == "JmoSuiteManaBar"); return table.unpack(self.points[index]) end
    function frame:GetAlpha() error("read potentially secret alpha") end
    function frame:SetAlpha(value) self.rawAlpha, self.alpha = value, NativeValue(value) end
    function frame:SetValue(value) self.rawValue, self.value = value, NativeValue(value) end
    function frame:SetStatusBarColor(...) self.color = {...} end
    function frame:SetMinMaxValues(low, high) self.minimum, self.maximum = low, high end
    function frame:SetReverseFill(value) self.reverseFill = value end
    function frame:SetReverse(value) self.reverse = value end
    function frame:SetCooldown(start, duration) self.start, self.duration = start, duration; self.cooldownCalls = (self.cooldownCalls or 0) + 1 end
    function frame:ClearAllPoints() self.points = {} end
    function frame:EnableMouse(value) self.mouseEnabled = value end
    function frame:SetFrameStrata(value) self.strata = value end
    function frame:SetText(value) assert(not self.nativeOwned, "addon rewrote a restricted boost marker"); self.text = value end
    function frame:SetFormattedText(format, ...)
        -- Model the native formatter accepting secrets without Lua inspecting them.
        self.rawFormatArgs = {...}
        local values = {...}
        for i = 1, #values do values[i] = NativeValue(values[i]) end
        self.text = string.format(format, table.unpack(values))
    end
    function frame:SetTextColor(...) self.textColor = {...} end
    function frame:SetShown(value) self.shown = value end
    function frame:Hide() self.shown = false end
    function frame:Show() self.shown = true end
    function frame:IsShown() return self.shown end
    function frame:CreateFontString(name) return Control("FontString", name, self) end
    function frame:CreateTexture(name) return Control("Texture", name, self) end
    function frame:CreateMaskTexture() return Control("MaskTexture", nil, self) end
    function frame:CreateAnimationGroup()
        local group = {playing=false, plays=0, animations={}}
        self.pulse = group
        function group:SetLooping(value) self.looping=value end
        function group:Play() self.playing=true; self.plays=self.plays+1 end
        function group:Stop() self.playing=false end
        function group:IsPlaying() return self.playing end
        function group:CreateAnimation(kind)
            local animation = {kind=kind}
            self.animations[#self.animations+1]=animation
            function animation:SetFromAlpha(value) self.from=value end
            function animation:SetToAlpha(value) self.to=value end
            function animation:SetDuration(value) self.duration=value end
            function animation:SetSmoothing(value) self.smoothing=value end
            return animation
        end
        return group
    end
    function frame:AddMaskTexture(mask) self.mask = mask end
    function frame:SetVertexColor(...) self.color = {...} end
    function frame:SetDesaturated(value) self.desaturated = value end
    function frame:StartMoving() assert(not combat); self.moving = true end
    function frame:StartSizing(corner) assert(not combat and corner == "BOTTOMRIGHT"); self.sizing = true end
    function frame:StopMovingOrSizing() self.moving, self.sizing = false, false end
    for _, method in ipairs({"SetClampedToScreen", "SetMovable", "SetResizable", "SetResizeBounds",
        "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "RegisterForDrag", "SetStatusBarTexture",
        "SetNormalTexture", "SetHighlightTexture", "SetPushedTexture", "SetTexture", "SetTexCoord", "SetWidth", "SetHeight", "SetAllPoints", "SetColorTexture",
        "SetDrawEdge", "SetDrawBling", "SetSwipeColor", "SetHideCountdownNumbers", "SetUseCircularEdge", "SetSwipeTexture", "SetFont",
        "SetFlowLayoutAxis", "SetFlowLayoutGrowthDirection", "SetFlowLayoutAnchorPoint", "SetMouseClickEnabled", "EnableMouseMotion", "SetClipsChildren"}) do frame[method] = function() end end
    if kind == "AuraContainer" then
        if name=="JmoSuiteManaRecoveryNative" then nativeRecovery=frame else nativeRegen=frame end
        function frame:AddAuraGroup(key, filter, spec)
            assert(not combat and (key=="manaRegenBoost" or key=="manaRecovery") and filter=="HELPFUL" and spec.maxFrameCount==1)
            local ids=spec.candidateFilters.includeSpellIDs
            if key=="manaRecovery" then
                assert(ids[430] and ids[431] and ids[57073] and ids[12051] and ids[28763] and not ids[29166] and not ids[1270842],
                    "triple chevrons were not exclusive to drinking/refreshment and Evocation ranks")
            else
                assert(ids[29166] and ids[1270842] and not ids[1259691] and not ids[430] and not ids[12051],
                    "double chevrons did not preserve other boosts separately")
            end
            assert(spec.candidateFilters.isFromPlayerOrPlayerPet==nil, "external Innervate was excluded")
            self.spec=spec
            self.button=Control("Button",nil,self)
            spec.initializeFrame(self.button)
            for _, child in ipairs(frames) do if child.parent==self.button then child.nativeOwned=true end end
        end
        function frame:SetUnit(unit)
            assert(not combat and type(unit)=="string", "native SetUnit requires a string outside combat")
            self.unit=unit
        end
        function frame:SetEnabled(value) assert(not combat and type(value)=="boolean"); self.enabled=value end
    end
    if kind == "Button" then
        frame.nativeTextures = {}
        for _, state in ipairs({"Normal", "Pushed", "Highlight", "Disabled"}) do
            frame["Set" .. state .. "Texture"] = function(_, asset)
                assert(asset ~= nil, "Forever button texture setters require an asset")
            end
            frame["Get" .. state .. "Texture"] = function(self)
                if not self.nativeTextures[state] then self.nativeTextures[state] = Control("Texture", nil, self) end
                return self.nativeTextures[state]
            end
        end
    end
    return frame
end
CreateFrame = Control
function Suite.RegisterFeature(key, _, _, callback) assert(key == "actionBarMana"); toggle = callback end
local function Flush()
    local count = 0
    while #timers > 0 do count = count + 1; assert(count < 20); table.remove(timers, 1)() end
end
local function Fire(event, unit, power, spellID)
    for _, frame in ipairs(frames) do if frame.events[event] then frame.scripts.OnEvent(frame, event, unit, power, spellID) end end
end
local function Event(event, unit, power, spellID) Fire(event, unit, power, spellID); Flush() end
local function RegenMarker()
    -- Simulate native aura selection and clipping without exposing it to addon Lua.
    local function Active(container)
        return container and container.unit=="player" and
            (container.spec.candidateFilters.includeSpellIDs[boostSpell] or container.spec.candidateFilters.includeSpellIDs[secondBoost])
    end
    if Active(nativeRecovery) then return ">>>" end
    if Active(nativeRegen) then return ">>" end
    local marker=JmoSuiteManaRegenDefault
    return (marker.first.shown and ">" or "") .. (marker.second.shown and ">" or "") .. (marker.third.shown and ">" or "")
end
assert(loadfile(directory .. "/UITheme.lua"))("JmoSuite", Suite)
assert(loadfile(directory .. "/ActionBarMana.lua"))("JmoSuite", Suite)
-- Initial setup waits for combat to finish, without modifying any Blizzard UI.
combat = true; toggle(true); Flush()
assert(not JmoSuiteManaBar)
combat = false; Event("PLAYER_REGEN_ENABLED")
local display, fill, grip, done = JmoSuiteManaBar
for _, frame in ipairs(frames) do
    if frame.kind == "StatusBar" and frame.name ~= "JmoSuiteDrinkingProgress" then fill = frame end
    if frame.scripts.OnMouseDown then grip = frame end
    if frame.text == "Done" then done = frame end
end
assert(display and display.width == 400 and display.height == 12 and display.parent == UIParent)
local regenLabel = JmoSuiteManaRegenText
assert(regenLabel.shown and regenLabel.text == "13")
assert(RegenMarker()==">", "normal regeneration marker was missing")
assert(regenLabel.textColor[1]==1 and regenLabel.textColor[2]==1 and regenLabel.textColor[3]==1 and
    JmoSuiteManaRegenDefault.first.color[1]==0.67 and JmoSuiteManaRegenDefault.first.color[3]==1 and
    JmoSuiteManaRegenState.points[1][4]==6, "regen styling lost its white number, pale-blue chevrons or spacing")
assert(nativeRegen.spec.layout.elementWidth==31 and nativeRecovery.spec.layout.elementWidth==31 and JmoSuiteManaRegenState.width==30,
    "boost marker would not fully clip the normal marker")
assert(regenLabel.parent == fill and regenLabel.points[1][1] == "LEFT" and
    regenLabel.points[1][3] == "LEFT" and regenLabel.points[1][4] == 4,
    "regen value was not anchored inside the left edge")
local regenBefore = regenQueries
for i = 1, 20 do Event("UNIT_POWER_FREQUENT", "player", "MANA") end
assert(regenQueries == regenBefore, "power changes unnecessarily refreshed regeneration stats")
normalRegen, castingRegen = Secret(20), Secret(5)
Event("UNIT_AURA", "party1")
assert(regenQueries == regenBefore, "another unit refreshed player regeneration")
combat = true; Event("UNIT_AURA", "player")
assert(regenLabel.text == "20" and
    issecretvalue(regenLabel.rawFormatArgs[1]), "restricted regeneration was not passed directly to native formatting")
combat = false; normalRegen, castingRegen = 12.6, 3
Event("UNIT_STATS", "player")
assert(regenLabel.text == "13")
-- Only successful player mana-cost casts restart the five-second estimate.
spellCosts[1], spellCosts[2], spellCosts[3] = {{type = 0, cost = 20}}, {{type = 0, cost = 0}}, {{type = 1, cost = 10}}
spellCosts[4], spellCosts[5] = {{type = Secret(0), cost = 20}}, {{type = 0, cost = Secret(20)}}
for _, id in ipairs({2, 3, 4, 5, 999}) do Event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", id) end
Event("UNIT_SPELLCAST_SUCCEEDED", "party1", "cast", 1)
Event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", Secret(1))
assert(#regenTimers == 0 and regenLabel.text == "13", "free/non-mana/unknown casts started the estimate")
combat = true
normalRegen, castingRegen = Secret(20), Secret(5)
Event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1)
local firstRegenTimer = regenTimers[#regenTimers]
assert(firstRegenTimer.delay == 5 and regenLabel.text == "5" and issecretvalue(regenLabel.rawFormatArgs[1]))
assert(RegenMarker()=="", "recent casting still showed a regeneration arrow")
boostSpell=29166
assert(RegenMarker()==">>", "combat Innervate did not override the recent-cast marker")
boostSpell=1270842
assert(RegenMarker()==">>", "Read Leyline's Energized effect did not show boosted regeneration")
secondBoost=12051
assert(RegenMarker()==">>>", "Evocation did not take priority over another regeneration boost")
secondBoost=28763
assert(RegenMarker()==">>>", "Evocation rank did not show triple chevrons")
secondBoost=nil
assert(RegenMarker()==">>", "Evocation ending did not restore the remaining boost's double chevrons")
boostSpell=1259691
assert(RegenMarker()=="", "Attuned alone showed boosted regeneration")
boostSpell=nil
drinkClock = 103; Event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1)
local restartedRegenTimer = regenTimers[#regenTimers]
assert(firstRegenTimer.cancelled and restartedRegenTimer ~= firstRegenTimer)
drinkClock = 105; firstRegenTimer.callback(); Flush()
assert(regenLabel.text == "5", "stale timeout ended a restarted estimate")
Event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 2)
assert(regenTimers[#regenTimers] == restartedRegenTimer, "free cast restarted the estimate")
drinkClock = 108; restartedRegenTimer.callback(); Flush()
assert(regenLabel.text == "20", "normal regeneration did not return after five seconds")
assert(RegenMarker()==">", "normal regeneration arrow did not return after five seconds")
Event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1)
local disabledTimer = regenTimers[#regenTimers]
toggle(false)
assert(disabledTimer.cancelled, "disabled bar retained the estimate timer")
disabledTimer.callback(); Flush()
combat = false; drinkClock = 100; normalRegen, castingRegen = 12.6, 3
toggle(true); Flush()
assert(regenLabel.text == "13")
for _, state in ipairs({"Normal", "Pushed", "Highlight", "Disabled"}) do
    assert(done.nativeTextures[state].alpha == 0, "shared button theme left a native state texture visible")
end
assert(display.points[1][2] == UIParent and not display.mouseEnabled)
assert(fill.minimum == 0 and fill.maximum == 1 and fill.value == 1 and display.alpha == 0)
fraction = 0.6; Event("UNIT_POWER_FREQUENT", "player", "MANA")
assert(fill.value == 0.6 and display.alpha == 1)
fraction = 0; Event("UNIT_POWER_FREQUENT", "player", "MANA")
assert(fill.value == 0 and display.alpha == 1, "empty mana should remain visible")
fraction = 1; Event("UNIT_POWER_FREQUENT", "player", "MANA")
assert(display.alpha == 0)
local before = queries
Event("UNIT_POWER_FREQUENT", "party1", "MANA"); Event("UNIT_POWER_FREQUENT", "player", "ENERGY")
assert(queries == before)
for i = 1, 20 do Fire("UNIT_POWER_FREQUENT", "player", "MANA") end
assert(#timers == 1); Flush(); assert(queries == before + 2, "power updates were not batched")
assert(classReads == 1, "player class was repeatedly queried")
-- Drinking follows the actual aura timer, including elapsed time on reload.
local drinkLabel
for _, frame in ipairs(frames) do
    if frame.kind == "FontString" and frame.parent == JmoSuiteDrinkingProgress then drinkLabel = frame end
end
local drinkProgress = JmoSuiteDrinkingProgress
assert(drinkListener and not drinkProgress.shown and #drinkTickers == 0)
drinkAura = {name = "Localized Drink", duration = 30, expirationTime = 125}
drinkListener(); Flush()
assert(drinkProgress.kind == "Cooldown" and drinkProgress.shown and drinkProgress.start == 95 and drinkProgress.duration == 30 and drinkProgress.reverse == false and drinkLabel.text == "25s",
    "drinking progress restarted the aura or ignored localization")
assert(display.alpha == 1, "drinking indicator disappeared at full mana")
boostSpell=430; assert(RegenMarker()==">>>", "drinking did not show triple chevrons"); boostSpell=nil
local firstDrinkTicker = drinkTickers[#drinkTickers]
drinkClock = 101; firstDrinkTicker.callback()
assert(drinkLabel.text == "24s" and drinkProgress.cooldownCalls == 1, "radial drinking cooldown restarted on a text tick")
assert(not JmoSuiteEatingFrame.shown, "drinking alone showed a food circle")
assert(JmoSuiteDrinkingFrame.pulse.playing and JmoSuiteDrinkingFrame.pulse.animations[1].from==0.84,
    "drinking did not use a subtle native pulse")
foodAura = {name = "Localized Food", spellId = 1127, duration = 27, expirationTime = 127}
drinkListener(); Flush()
assert(JmoSuiteEatingFrame.shown and JmoSuiteEatingProgress.start==100 and
    JmoSuiteEatingProgress.duration==27 and JmoSuiteEatingText.text=="26s" and
    drinkProgress.cooldownCalls == 1 and drinkLabel.text == "24s",
    "food/drink did not have independent countdowns or drink timer restarted")
assert(JmoSuiteEatingFrame.points[1][4]==-38 and JmoSuiteDrinkingFrame.points[1][4]==38 and
    JmoSuiteEatingFrame.pulse.playing and JmoSuiteDrinkingFrame.pulse.plays==1,
    "two circles overlapped or drinking pulse restarted on an aura update")
foodAura.duration=Secret(27); drinkListener(); Flush()
assert(not JmoSuiteEatingFrame.shown and drinkProgress.shown and drinkProgress.cooldownCalls==1,
    "restricted food timing hid or restarted the independent drink countdown")
foodAura = nil; drinkListener(); Flush()
assert(not JmoSuiteEatingFrame.shown and not JmoSuiteEatingFrame.pulse.playing and
    JmoSuiteDrinkingFrame.points[1][4]==0 and drinkProgress.cooldownCalls == 1,
    "food circle remained after eating ended or drinking failed to recenter")
drinkAura = nil; drinkListener(); Flush()
assert(not drinkProgress.shown and drinkLabel.text == "" and firstDrinkTicker.cancelled and display.alpha == 0,
    "standing up left drinking progress running")
assert(not JmoSuiteDrinkingFrame.pulse.playing, "drinking kept pulsing after standing")

foodAura = {name="Localized Food", duration=20, expirationTime=121}
drinkListener(); Flush()
assert(JmoSuiteEatingFrame.shown and not drinkProgress.shown and JmoSuiteEatingText.text=="20s" and
    display.alpha==1 and JmoSuiteEatingFrame.points[1][4]==0, "food alone did not show its own centered countdown")
drinkAura={name="Localized Drink", duration=10, expirationTime=111}
drinkListener(); Flush()
local sharedTicker=drinkTickers[#drinkTickers]
drinkClock=111; sharedTicker.callback(); Flush()
assert(not drinkProgress.shown and JmoSuiteEatingFrame.shown and JmoSuiteEatingText.text=="10s" and
    not sharedTicker.cancelled and JmoSuiteEatingFrame.points[1][4]==0,
    "drink expiry stopped the longer food countdown or its shared ticker")
drinkAura=nil; drinkClock=101
foodAura=nil; drinkListener(); Flush()
assert(not JmoSuiteEatingFrame.shown and drinkTickers[#drinkTickers].cancelled and display.alpha==0,
    "food-only countdown left its ticker or resource display active")
drinkAura = {name = "Localized Refreshment", duration = 30, expirationTime = 131}
drinkListener(); Flush()
assert(drinkProgress.shown and drinkProgress.start == 101 and drinkProgress.duration == 30 and drinkLabel.text == "30s", "food/drink refreshment did not start full")
assert(JmoSuiteEatingFrame.shown and JmoSuiteEatingText.text=="30s" and
    JmoSuiteEatingProgress.duration==30 and JmoSuiteEatingFrame.pulse.playing,
    "combined food/drink refreshment did not show two countdowns")
toggle(false)
assert(display.alpha==0 and not drinkProgress.shown and not JmoSuiteEatingFrame.shown and
    not JmoSuiteEatingFrame.pulse.playing and not JmoSuiteDrinkingFrame.pulse.playing and drinkTickers[#drinkTickers].cancelled,
    "disabling resource bar left the drink indicator or ticker active")
toggle(true); Flush()
combat = true; Event("PLAYER_REGEN_DISABLED")
assert(not drinkProgress.shown and drinkTickers[#drinkTickers].cancelled, "drinking continued ticking in combat")
assert(not JmoSuiteEatingFrame.shown and not JmoSuiteEatingFrame.pulse.playing, "eating continued pulsing in combat")
combat = false; drinkClock = 105; Event("PLAYER_REGEN_ENABLED")
assert(drinkLabel.text == "26s", "combat end restarted drinking")
drinkAura.duration = Secret(30); drinkListener(); Flush()
assert(not drinkProgress.shown and drinkLabel.text == "", "restricted drinking duration was inspected")
drinkAura.duration, drinkAura.expirationTime = 30, Secret(131); drinkListener(); Flush()
assert(not drinkProgress.shown, "restricted drinking expiration was inspected")
drinkAura.expirationTime = 131; drinkListener(); Flush()
drinkDead = true; Event("PLAYER_DEAD")
assert(not drinkProgress.shown and drinkTickers[#drinkTickers].cancelled, "drinking remained active after death")
drinkDead = false; Event("PLAYER_ALIVE")
local expiredDrinkTicker = drinkTickers[#drinkTickers]
drinkClock = 131; expiredDrinkTicker.callback(); Flush()
assert(not drinkProgress.shown and expiredDrinkTicker.cancelled and drinkLabel.text == "", "expired drink kept ticking")
drinkAura = nil; drinkListener(); Flush()
-- Secret mana goes directly to native fill/alpha setters, including in combat.
combat, secretMode, fraction = true, true, 0.4
Event("UNIT_POWER_FREQUENT", "player", "MANA")
assert(fill.value == 0.4 and display.alpha == 1 and issecretvalue(fill.rawValue) and issecretvalue(display.rawAlpha))
fraction = 1; Event("UNIT_POWER_FREQUENT", "player", "MANA")
assert(display.alpha == 0, "full secret mana did not hide the bar")
fraction = 0.99999994; Event("UNIT_POWER_FREQUENT", "player", "MANA")
assert(display.alpha == 0, "full-mana rounding left a faint bar visible")
fraction = 1
Suite.OpenManaBarEditor(); assert(not display.mouseEnabled)
combat = false
-- Edit Mode shows a full preview, even at full mana, with independent drag/resize.
callbacks["EditMode.Enter"].callback(callbacks["EditMode.Enter"].owner)
assert(display.alpha == 1 and display.mouseEnabled and grip.shown and done.shown)
display.scripts.OnDragStart(); assert(display.moving)
display:ClearAllPoints(); display:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 210, -340)
display.scripts.OnDragStop()
assert(not display.moving and JmoSuiteCharDB.manaBarLayout.x == 210 and JmoSuiteCharDB.manaBarLayout.y == -340)
grip.scripts.OnMouseDown(grip, "LeftButton"); assert(display.sizing)
display:SetSize(530, 18); grip.scripts.OnMouseUp()
assert(JmoSuiteCharDB.manaBarLayout.width == 530 and JmoSuiteCharDB.manaBarLayout.height == 18)
callbacks["EditMode.Exit"].callback(callbacks["EditMode.Exit"].owner)
assert(not display.mouseEnabled and not grip.shown and display.alpha == 0)
Suite.OpenManaBarEditor(); assert(display.mouseEnabled)
done.scripts.OnClick(); assert(not display.mouseEnabled and display.alpha == 0)
-- Starting combat locks the editor, while subsequent secret power changes work.
Suite.OpenManaBarEditor(); combat = true; Event("PLAYER_REGEN_DISABLED")
assert(not display.mouseEnabled and not grip.shown)
fraction = 0.25; Event("UNIT_POWER_FREQUENT", "player", "MANA")
assert(display.alpha == 1 and fill.value == 0.25)
-- Non-warriors keep their mana display even when the active resource changes.
powerType, fraction = 1, 0
Event("UNIT_DISPLAYPOWER", "player")
assert(display.alpha == 1 and fill.value == 0 and fill.color[3] > fill.color[1], "non-warrior switched away from mana")
fraction = 0.4; Event("UNIT_POWER_FREQUENT", "player", "RAGE")
assert(display.alpha == 1 and fill.value == 0.4 and issecretvalue(fill.rawValue))
fraction = 1; Event("UNIT_POWER_FREQUENT", "player", "RAGE")
assert(display.alpha == 0, "full mana failed to hide after display-power change")
local normalBlue = fill.color[3]
JmoSuiteDB.darkTheme, JmoSuiteDB.darkThemeDarkness, JmoSuiteDB.darkThemeAreas = true, 75, {units = true}
Suite.RefreshManaBarTheme()
assert(fill.color[3] == normalBlue and fill.color[3] > fill.color[1], "dark mode dimmed the mana fill")
powerType, fraction = 0, 1; Event("UNIT_DISPLAYPOWER", "player")
assert(display.alpha == 0 and fill.color[3] > fill.color[1], "switching back did not restore blue/full-mana visibility")
assert(fill.color[3] == 1, "dark mode dimmed the mana fill")
toggle(false); assert(display.alpha == 0)
before = queries; Event("UNIT_POWER_FREQUENT", "player", "MANA"); assert(queries == before)
callbacks["EditMode.Enter"].callback(callbacks["EditMode.Enter"].owner)
assert(not display.mouseEnabled, "disabled feature reopened its editor")
-- A second character inherits the old shared layout once, then saves independently.
local priestSettings = JmoSuiteCharDB
local legacyLayout = {point = "BOTTOM", relativePoint = "BOTTOM", x = -100, y = 200, width = 420, height = 14}
JmoSuiteDB.manaBarLayout = legacyLayout
JmoSuiteCharDB = nil
frames, timers, callbacks = {}, {}, {}
combat, secretMode, fraction, JmoSuiteManaBar = false, false, 1, nil
powerType = 1
playerClass = "WARRIOR"
local restoredSuite = setmetatable({}, {__index = Suite})
assert(loadfile(directory .. "/ActionBarMana.lua"))("JmoSuite", restoredSuite)
toggle(true); Flush()
assert(JmoSuiteManaBar.width == 420 and JmoSuiteManaBar.height == 14)
assert(JmoSuiteManaBar.points[1][4] == -100 and JmoSuiteManaBar.points[1][5] == 200,
    "legacy shared layout was not migrated")
assert(JmoSuiteCharDB.manaBarLayout ~= legacyLayout, "character shared the legacy layout table")
local rageFill
for _, widget in ipairs(frames) do if widget.kind == "StatusBar" and widget.name ~= "JmoSuiteDrinkingProgress" then rageFill = widget end end
assert(JmoSuiteManaBar.alpha == 1 and rageFill.color[1] > rageFill.color[3], "rage was unavailable on a non-mana class")
assert(not JmoSuiteManaRegenText.shown, "warrior rage showed mana regeneration")
foodAura={name="Localized Food",duration=20,expirationTime=151}
drinkListener(); Flush()
assert(JmoSuiteEatingFrame.shown and not JmoSuiteDrinkingFrame.shown and JmoSuiteEatingText.text=="20s",
    "warrior food-only countdown was not available")
foodAura=nil; drinkListener(); Flush()
restoredSuite.OpenManaBarEditor()
JmoSuiteManaBar.scripts.OnDragStart()
JmoSuiteManaBar:ClearAllPoints(); JmoSuiteManaBar:SetPoint("CENTER", UIParent, "CENTER", -300, 25)
JmoSuiteManaBar:SetSize(600, 20)
JmoSuiteManaBar.scripts.OnDragStop()
restoredSuite.OpenManaBarEditor()
assert(priestSettings.manaBarLayout.width == 530 and priestSettings.manaBarLayout.x == 210,
    "warrior layout changed the priest layout")
assert(legacyLayout.width == 420 and legacyLayout.x == -100, "editing changed migration defaults")
fraction = 0; Event("UNIT_POWER_FREQUENT", "player", "RAGE")
assert(JmoSuiteManaBar.alpha == 0)
fraction = 1; Event("UNIT_POWER_FREQUENT", "player", "RAGE")
assert(JmoSuiteManaBar.alpha == 1, "full warrior rage hid like mana")
toggle(false)
-- Returning to the first character restores its own position and size.
JmoSuiteCharDB = priestSettings
frames, timers, callbacks = {}, {}, {}
playerClass, JmoSuiteManaBar = "PRIEST", nil
failNative=true
local returningSuite = setmetatable({}, {__index = Suite})
assert(loadfile(directory .. "/ActionBarMana.lua"))("JmoSuite", returningSuite)
toggle(true); Flush()
assert(JmoSuiteManaBar.width == 530 and JmoSuiteManaBar.height == 18 and
    JmoSuiteManaBar.points[1][4] == 210 and JmoSuiteManaBar.points[1][5] == -340,
    "returning character lost its own layout")
assert(RegenMarker()==">", "native display failure removed the normal marker")
drinkAura={name="Localized Drink",duration=20,expirationTime=151}
drinkListener(); Flush()
assert(RegenMarker()==">>>", "drinking fallback did not show triple chevrons")
drinkAura=nil; drinkListener(); Flush()
assert(RegenMarker()==">", "drinking fallback retained the boosted marker after stopping")
print("PASS: character-specific resource layout, legacy migration, character isolation, warrior rage/non-warrior mana, secret-safe combat values and batched power events.")
