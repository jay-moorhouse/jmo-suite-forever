local directory = ...
local Suite, events, timers = {}, {}, {}
local combat, loggedIn, nativeContext, toggle = false, false, false, nil
local scale, bits, cvarWrites = "0.5", {[1] = true, [2] = false, [3] = true, [4] = true}, 0
local baseWidth = 200
local reactions = {nameplate1 = true, nameplate2 = false, nameplate3 = true, nameplate4 = true}
local secret = {}
JmoSuiteDB = {halfWidthFriendlyPlates = true,
    friendlyPlateSizeCVars = {scale = "0.3", types = {[3] = true, [4] = false}}}
Enum = {NamePlateSimplifiedType = {FriendlyPlayer = 3, FriendlyNpc = 4}}
NamePlateSetupOptions = {insetWidth = 10, castBarToHealthBarSpacing = 4,
    horizontalScale = 1, verticalScale = 1, healthBarBorderWidth = 128, useClassicHealthBar = true}
function InCombatLockdown() return combat end
function IsLoggedIn() return loggedIn end
function issecretvalue(value) return value == secret end
function UnitIsFriend(_, unit) return reactions[unit] end
function UnitIsUnit(_, unit) return unit == "nameplate3" end
function Suite.CanChangeRegion(frame)
    return frame and not frame:IsForbidden() and not frame.denied and not (combat and frame.protected)
end
function Suite.RegisterFeature(key, label, _, callback)
    assert(key == "halfWidthFriendlyPlates" and label:find("Half%-width"))
    toggle = callback
end
local function Fire(event, unit)
    for _, frame in ipairs(events) do if frame.events[event] then frame.scripts.OnEvent(frame, event, unit) end end
end
local function Flush()
    local count = 0
    while #timers > 0 do
        count = count + 1; assert(count < 30, "recursive refresh loop")
        table.remove(timers, 1)()
    end
end
local function Event(event, unit) Fire(event, unit); Flush() end
C_Timer = {After = function(_, callback) timers[#timers + 1] = callback end}
function CreateFrame()
    local frame = {events = {}, scripts = {}}
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterAllEvents() self.events = {} end
    function frame:SetScript(event, callback) self.scripts[event] = callback end
    events[#events + 1] = frame
    return frame
end
C_CVar = {
    GetCVar = function(name) if name == "nameplateSimplifiedScale" then return scale end end,
    GetCVarBitfield = function(_, index) return bits[index] end,
    SetCVar = function(name, value)
        assert(loggedIn and not combat and name == "nameplateSimplifiedScale")
        assert(tonumber(value) == 0.3, "width-only mode introduced a new overall scale")
        cvarWrites = cvarWrites + 1; scale = tostring(value); Fire("CVAR_UPDATE", name); return true
    end,
    SetCVarBitfield = function(name, index, value)
        assert(loggedIn and not combat and (index == 3 or index == 4))
        cvarWrites = cvarWrites + 1; bits[index] = value; Fire("CVAR_UPDATE", name); return true
    end,
}
function hooksecurefunc(target, key, callback)
    local original = target[key]
    target[key] = function(...) original(...); callback(...) end
end
function securecallfunction(callback, ...)
    nativeContext = true; callback(...); nativeContext = false
end
local function Region(parent)
    local region = {parent = parent, points = {}, width = 180, height = 10, fontHeight = 12, writes = 0}
    local function Write(self)
        assert(not self:IsForbidden() and not self.denied and not (combat and self.protected), "protected region write")
        self.writes = self.writes + 1
    end
    function region:IsForbidden() return self.forbidden or (self.parent and self.parent:IsForbidden()) or false end
    function region:GetPoint()
        assert(nativeContext, "addon attempted the reported restricted GetPoint measurement")
        return "LEFT", self.parent, "RIGHT", 0, 0
    end
    function region:GetWidth() error("addon measured a nameplate region") end
    function region:GetSize() error("addon measured a nameplate region") end
    function region:SetScript() error("addon assigned a Blizzard script") end
    function region:SetScale() error("width-only mode scaled the plate") end
    function region:SetHeight() error("width-only mode changed bar height") end
    function region:SetFontHeight() error("width-only mode changed font height") end
    function region:ClearAllPoints() Write(self); self.points = {} end
    function region:SetPoint(...) Write(self); self.points[#self.points + 1] = {...} end
    function region:SetWidth(width) Write(self); self.width = width end
    return region
end
local function Plate(unit)
    local plate = Region()
    plate.unitToken = unit
    local frame = Region(plate)
    frame.HealthBarsContainer, frame.CastBarsContainer = Region(frame), Region(frame)
    frame.HealthBarsContainer.healthBar = Region(frame.HealthBarsContainer)
    frame.HealthBarsContainer.healthBar.bgTexture = Region(frame.HealthBarsContainer.healthBar)
    frame.name = Region(frame)
    frame.PlayerLevelDiffFrame = Region(frame)
    function frame:UpdateAnchors()
        assert(nativeContext, "native restoration inherited addon execution context")
        self.PlayerLevelDiffFrame:GetPoint()
        local container, bar = self.HealthBarsContainer, self.HealthBarsContainer.healthBar
        container.width = baseWidth - 2 * NamePlateSetupOptions.insetWidth
        container.points = {{"BOTTOMLEFT", self.CastBarsContainer, "TOPLEFT", 0, 4},
            {"BOTTOMRIGHT", self.CastBarsContainer, "TOPRIGHT", 0, 4}}
        self.name.width = container.width - 8
        self.name.points = {{"LEFT", container, "LEFT", 4, 0}, {"RIGHT", container, "RIGHT", -4, 0}}
        if NamePlateSetupOptions.useClassicHealthBar then
            bar.points = {{"TOPLEFT", container, "TOPLEFT", 3.5, 0.5},
                {"BOTTOMRIGHT", container, "BOTTOMRIGHT", -20.75, 0.5}}
            bar.bgTexture.width = 128
        else
            bar.points = {{"TOPLEFT", container, "TOPLEFT", 0, 0},
                {"BOTTOMRIGHT", container, "BOTTOMRIGHT", 0, 0}}
        end
    end
    securecallfunction(frame.UpdateAnchors, frame)
    plate.UnitFrame = frame
    return plate
end
local friendly, enemy, self, forbidden = Plate("nameplate1"), Plate("nameplate2"), Plate("nameplate3"), Plate("nameplate4")
forbidden.UnitFrame.forbidden = true
local plates = {friendly, enemy, self, forbidden}
local lists = 0
C_NamePlate = {
    GetNamePlates = function() lists = lists + 1; return plates end,
    GetNamePlateSize = function() return baseWidth, 60 end,
    GetNamePlateForUnit = function(unit) for _, plate in ipairs(plates) do if plate.unitToken == unit then return plate end end end,
    SetNamePlateSize = function(width) baseWidth = width end,
}
local function BarWidth(frame)
    local container, bar = frame.HealthBarsContainer, frame.HealthBarsContainer.healthBar
    return container.width + bar.points[2][4] - bar.points[1][4]
end
local originalWidth = BarWidth(friendly.UnitFrame)
assert(loadfile(directory .. "/FriendlyPlateWidth.lua"))("JmoSuite", Suite)
toggle(true); Flush()
assert(cvarWrites == 0 and friendly.UnitFrame.HealthBarsContainer.width == 180, "changed protected state before login")
loggedIn = true; Event("PLAYER_LOGIN")
local frame, bar = friendly.UnitFrame, friendly.UnitFrame.HealthBarsContainer.healthBar
assert(tonumber(scale) == 0.3 and not bits[3] and not bits[4], "old scale override or native friendly shrinking remained active")
assert(bits[1] and not bits[2], "enemy/minion simplified bits were changed")
assert(BarWidth(frame) == originalWidth / 2 and bar.bgTexture.width == 64, "Classic fill/border was not half width")
assert(frame.HealthBarsContainer.height == 10 and bar.height == 10 and frame.name.fontHeight == 12,
    "bar height or text size changed")
assert(frame.name.width == 0 and #frame.name.points == 1, "ally name retained a truncating text box")
assert(enemy.UnitFrame.name.width == 172 and self.UnitFrame.name.width == 172, "enemy/self name layout was changed")
assert(enemy.UnitFrame.HealthBarsContainer.width == 180 and self.UnitFrame.HealthBarsContainer.width == 180 and
    forbidden.UnitFrame.HealthBarsContainer.width == 180, "enemy, self, or forbidden plate was resized")
local before = frame.HealthBarsContainer.writes
Event("UNIT_FACTION", "nameplate1")
assert(frame.HealthBarsContainer.writes == before, "unchanged layout was rewritten")
-- A Blizzard relayout restores normal anchors; the post-hook queues a width correction.
securecallfunction(frame.UpdateAnchors, frame); Flush()
assert(BarWidth(frame) == originalWidth / 2)
reactions.nameplate1 = false; Event("UNIT_FACTION", "nameplate1")
assert(BarWidth(frame) == originalWidth and bar.bgTexture.width == 128, "enemy did not regain native layout")
assert(frame.name.width == 172 and #frame.name.points == 2, "former ally retained the custom name layout")
reactions.nameplate1 = true; Event("UNIT_FACTION", "nameplate1")
assert(BarWidth(frame) == originalWidth / 2)
-- Modern style has no fixed border padding to adjust.
NamePlateSetupOptions.useClassicHealthBar = false
securecallfunction(frame.UpdateAnchors, frame); Flush()
assert(BarWidth(frame) == 90 and bar.height == 10 and frame.name.fontHeight == 12)
C_NamePlate.SetNamePlateSize(240); Flush()
assert(BarWidth(frame) == 110, "global native width changes were not reflected")
-- Reproduce the reported case: an incoming plate makes an existing bar full
-- width without going through the hooked layout method. Both must shrink now.
combat = true
frame.HealthBarsContainer.width = 220
reactions.nameplate5 = true
local incoming = Plate("nameplate5")
plates[#plates + 1] = incoming
local previousLists, previousCVars = lists, cvarWrites
Event("NAME_PLATE_UNIT_ADDED", "nameplate5")
assert(BarWidth(frame) == 110 and BarWidth(incoming.UnitFrame) == 110,
    "existing/incoming friendly plates were not resized during combat")
assert(lists == previousLists, "incoming plate caused an unnecessary full list scan")
assert(cvarWrites == previousCVars, "combat resize attempted protected CVar changes")
securecallfunction(frame.UpdateAnchors, frame); Flush()
assert(BarWidth(frame) == 110, "combat relayout was not corrected")
securecallfunction(incoming.UnitFrame.UpdateAnchors, incoming.UnitFrame); Flush()
assert(BarWidth(incoming.UnitFrame) == 110, "newly seen editable frame did not track combat relayouts")
-- Truly protected regions are skipped. Combat ending must retry them and
-- force cached layouts to refresh even if another reset bypassed our hook.
incoming.UnitFrame.HealthBarsContainer.protected = true
incoming.UnitFrame.HealthBarsContainer.width = 220
Event("NAME_PLATE_UNIT_ADDED", "nameplate5")
assert(BarWidth(incoming.UnitFrame) == 220, "protected container was resized in combat")
frame.HealthBarsContainer.width = 220
combat = false; Event("PLAYER_REGEN_ENABLED")
assert(BarWidth(frame) == 110 and BarWidth(incoming.UnitFrame) == 110,
    "combat-end retry trusted stale cached widths or missed a deferred plate")
assert(bar.height == 10 and frame.name.fontHeight == 12)
-- Disabling waits for combat to end, then restores native layout and saved flags.
combat = true; before = frame.HealthBarsContainer.writes; toggle(false); Flush()
assert(frame.HealthBarsContainer.writes == before and not bits[3])
combat = false; Event("PLAYER_REGEN_ENABLED")
assert(BarWidth(frame) == 220 and bits[3] and not bits[4] and tonumber(scale) == 0.3)
assert(frame.name.width == 212 and #frame.name.points == 2, "disabling did not restore native name layout")
assert(not next(events[1].events), "disabled feature kept listening after restoration")
reactions.nameplate1 = secret; toggle(true); Flush()
assert(BarWidth(frame) == 220, "restricted friendliness was used")
reactions.nameplate1 = true; frame.denied = true; frame.HealthBarsContainer.denied = true
Event("NAME_PLATE_UNIT_ADDED", "nameplate1")
assert(BarWidth(frame) == 220)
frame.HealthBarsContainer.denied = false; Event("NAME_PLATE_UNIT_ADDED", "nameplate1")
assert(BarWidth(frame) == 110, "read-only parent prevented a permitted bar write")
frame.denied = false
toggle(false); Flush()
print("PASS: width-only bars, combat arrivals/relayouts, protected-region deferral, forced combat-end refresh, unchanged heights/fonts and no region measurements.")
