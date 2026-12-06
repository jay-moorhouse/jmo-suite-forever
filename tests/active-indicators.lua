-- Contract checks for the native aura display. This models Blizzard's ownership
-- boundary; it does not replace an in-game combat test.
local directory = ...
local Suite, frames, pending, containers = {}, {}, {}, {}
local toggle, combat, now, engine = nil, false, 100, false
local cursor, liveAuras, loads, failLoad = nil, {}, 0, false
local secret = setmetatable({}, {__index = function() error("read restricted aura data") end,
    __lt = function() error("compared restricted data") end,
    __sub = function() error("restricted arithmetic") end,
    __tostring = function() error("formatted restricted data") end})
function issecretvalue(value) return rawequal(value, secret) end
function InCombatLockdown() return combat end
function GetTime() error("addon polled aura duration") end
function UnitIsDeadOrGhost() error("addon queried live player state") end
JmoSuiteDB = {darkTheme = true, darkThemeDarkness = 75, darkThemeAreas = {actions = true}}
JmoSuiteCharDB = {}
UISpecialFrames = {}
AnchorUtil = {FlowLayoutAxis = {Vertical = 1}, FlowDirection = {Right = 2, Down = 3}}
local RenderEngine
local function Access(frame)
    assert(not frame.frozen or engine, "addon accessed a native aura frame after initialization")
end
local function Control(kind, name, parent, template)
    if kind == "AuraContainer" then assert(not combat and template == "CustomAuraContainerTemplate") end
    if parent then Access(parent) end
    local frame = {kind = kind, name = name, parent = parent, scripts = {}, events = {}, points = {}, shown = true, children = {}}
    frames[#frames + 1] = frame
    if parent then parent.children[#parent.children + 1] = frame end
    if name then _G[name] = frame end
    function frame:SetScript(event, fn) Access(self); assert(event ~= "OnUpdate", "introduced aura polling"); self.scripts[event] = fn end
    function frame:HookScript(event, fn) Access(self); self.scripts[event] = fn end
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:RegisterUnitEvent() error("addon subscribed to aura updates instead of using the engine") end
    function frame:UnregisterAllEvents() self.events = {} end
    function frame:SetPoint(...) Access(self); self.points[#self.points + 1] = {...} end
    function frame:ClearAllPoints() Access(self); self.points = {} end
    function frame:SetSize(w, h) Access(self); self.width, self.height = w, h end
    function frame:GetSize() error("read native layout dimensions") end
    function frame:SetText(text) Access(self); assert(text ~= secret); self.text = text end
    function frame:GetText() Access(self); return self.text or "" end
    function frame:CreateTexture() Access(self); return Control("Texture", nil, self) end
    function frame:CreateFontString() Access(self); return Control("FontString", nil, self) end
    function frame:SetTexture(texture) Access(self); self.texture = texture end
    function frame:SetVertexColor(...) Access(self); self.color = {...} end
    function frame:SetDesaturated(value) Access(self); self.desaturated = value end
    function frame:Hide() Access(self); self.shown = false end
    function frame:Show() Access(self); self.shown = true end
    function frame:SetShown(value) Access(self); self.shown = value end
    function frame:IsShown() Access(self); return self.shown end
    function frame:EnableMouse(value) Access(self); self.mouse = value end
    function frame:GetFrameLevel() Access(self); return 2 end
    function frame:GetCenter() Access(self); return self.x or 500, self.y or 400 end
    function frame:StartMoving() Access(self); assert(not combat); self.moving = true end
    function frame:StopMovingOrSizing() Access(self); self.moving = false end
    function frame:SetIcon(value) Access(self); self.image = value end
    function frame:SetDurationCooldown(value) Access(self); self.cooldown = value end
    function frame:SetDurationText(value) Access(self); self.timer = value end
    function frame:SetApplicationCount(value) Access(self); self.stacks = value end
    function frame:SetCooldown() error("addon calculated a native cooldown") end
    for _, method in ipairs({"SetAllPoints", "SetTexCoord", "SetDrawEdge", "SetDrawBling", "SetHideCountdownNumbers", "SetFrameLevel",
        "SetFrameStrata", "SetClampedToScreen", "SetMovable", "RegisterForDrag", "SetBackdrop", "SetBackdropColor",
        "SetBackdropBorderColor", "SetWidth", "SetJustifyH", "SetAutoFocus", "ClearFocus", "SetMouseClickEnabled",
        "EnableMouseMotion", "SetHeight", "SetColorTexture"}) do frame[method] = function(self) Access(self) end end
    if kind == "AuraContainer" then
        containers[#containers + 1] = frame
        frame.groups = {}
        function frame:SetFlowLayoutAxis(value) assert(not combat and value == 1); self.axis = value end
        function frame:SetFlowLayoutGrowthDirection(h, v) assert(not combat and h == 2 and v == 3) end
        function frame:SetFlowLayoutAnchorPoint(value) assert(not combat and value == "TOPLEFT") end
        function frame:AddAuraGroup(key, filter, options)
            assert(not combat and filter == "HELPFUL" and options.maxFrameCount == 1)
            assert(type(options.candidateFilters.includeSpellIDs) == "table")
            assert(options.layout.layoutIndex == #self.groups + 1)
            local group = {key = key, options = options, buttons = {}}
            self.groups[#self.groups + 1] = group
            local function Freeze(object)
                object.frozen = true
                for _, child in ipairs(object.children) do Freeze(child) end
            end
            for index = 1, 10 do
                local button = Control("AuraButton", nil, self)
                options.initializeFrame(button)
                assert(button.image and button.cooldown and button.timer and button.stacks, "missing engine display binding")
                Freeze(button)
                group.buttons[index] = button
            end
        end
        function frame:SetUnit(unit) assert(not combat and type(unit)=="string", "native SetUnit requires a string"); self.unit = unit; RenderEngine() end
        function frame:SetEnabled(value) assert(not combat and type(value)=="boolean"); self.enabled=value; RenderEngine() end
    end
    return frame
end
CreateFrame = Control
UIParent = Control("Frame", "UIParent")
local spells = {
    [12975] = {name = "Last Stand", iconID = 135871, spellID = 12975},
    [12976] = {name = "Last Stand", iconID = 135871, spellID = 12976},
    [774] = {name = "Rejuvenation", iconID = 136081, spellID = 774},
    [1058] = {name = "Rejuvenation", iconID = 136081, spellID = 1058},
    [9999999] = {name = "Unique test buff", iconID = 134400, spellID = 9999999},
    [11958] = {name = "Cold Snap", iconID = 135865, spellID = 11958},
    [6143] = {name = "Frost Ward", iconID = 135850, spellID = 6143},
}
C_Spell = {GetSpellInfo = function(id)
    if spells[id] then return spells[id] end
    for _, info in pairs(spells) do if info.name == id then return info end end
end}
C_SpellBook = {GetSpellBookItemInfo = function(slot, bank) assert(slot == 4 and bank == 0); return {spellID = 9999999} end}
C_UnitAuras = setmetatable({}, {__index = function() error("addon attempted to query auras") end})
C_AddOns = {LoadAddOn = function(name)
    assert(not combat and name == "Blizzard_AuraContainer", "loaded an external addon")
    loads = loads + 1
    return not failLoad, failLoad and "TEST_UNAVAILABLE" or nil
end}
function GetCursorInfo() if cursor then return table.unpack(cursor) end end
function ClearCursor() cursor = nil end
C_Timer = {After = function(_, fn) pending[#pending + 1] = fn end}
function Suite.RegisterFeature(key, _, _, fn) assert(key == "activeIndicators"); toggle = fn end
-- Simulate engine work, entirely outside addon callbacks. Aura values handed to
-- text/cooldown regions in combat are opaque; the addon must not inspect them.
RenderEngine = function()
    engine = true
    for _, container in ipairs(containers) do
        local placed = 0
        for _, group in ipairs(container.groups) do
            local match
            if container.unit == "player" and container.enabled~=false and container.shown then
                for _, aura in ipairs(liveAuras) do
                    if aura.helpful and group.options.candidateFilters.includeSpellIDs[aura.id] and aura.expires > now then match = aura; break end
                end
            end
            for index, button in ipairs(group.buttons) do
                button.shown = match ~= nil and index == 1
                if button.shown then
                    button.auraID = match.id
                    button.y = -placed * (group.options.layout.elementHeight + 5)
                    placed = placed + 1
                    button.timer.text = combat and secret or tostring(math.ceil(match.expires - now))
                    button.stacks.text = combat and secret or tostring(match.stacks or 1)
                    button.cooldown.durationObject = secret
                end
            end
        end
    end
    engine = false
end
local function Flush()
    local count = 0
    while #pending > 0 do count = count + 1; assert(count < 20); table.remove(pending, 1)() end
end
local function Event(event)
    for _, frame in ipairs(frames) do if frame.events[event] then frame.scripts.OnEvent(frame, event) end end
    Flush()
end
local function Click(text)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and frame.text == text then frame.scripts.OnClick(); Flush(); return end
    end
    error("missing button " .. text)
end
local function Drop(side, value)
    for _, frame in ipairs(frames) do
        if frame.scripts.OnReceiveDrag then
            for _, label in ipairs(frames) do
                if label.parent == frame and label.text == (side == "left" and "LEFT - drop a spell here" or "RIGHT - drop a spell here") then
                    cursor = value; frame.scripts.OnReceiveDrag(); Flush(); return
                end
            end
        end
    end
    error("missing drop zone")
end
local function Column(side)
    local host = (side == "left" and JmoSuiteIndicatorsLeft or JmoSuiteIndicatorsRight).live
    for index = #containers, 1, -1 do
        if containers[index].parent == host and containers[index].shown and containers[index].enabled~=false and containers[index].unit then return containers[index] end
    end
end
local function Active(side)
    local result, container = {}, Column(side)
    if container then
        for _, group in ipairs(container.groups) do
            for _, button in ipairs(group.buttons) do if button.shown then result[#result + 1] = button end end
        end
    end
    return result
end
assert(loadfile(directory .. "/UITheme.lua"))("JmoSuite", Suite)
assert(loadfile(directory .. "/IndicatorSpellAliases.lua"))("JmoSuite", Suite)
assert(Suite.IndicatorSpellAliases[12975] == Suite.IndicatorSpellAliases[12976], "Last Stand cast/aura aliases missing")
assert(Suite.IndicatorSpellAliases[774] == Suite.IndicatorSpellAliases[1058], "Rejuvenation rank aliases missing")
assert(loadfile(directory .. "/NativeBuffColumn.lua"))("JmoSuite", Suite)
assert(loadfile(directory .. "/ActiveIndicators.lua"))("JmoSuite", Suite)
toggle(true); Flush(); assert(loads == 0, "empty lists loaded the engine")
Suite.OpenActiveIndicators()
Drop("right", {"spell", 4, 0, 12975})
assert(cursor == nil and JmoSuiteCharDB.activeIndicators.right[1] == 12975)
Drop("right", {"spell", 4, 0, 12976})
assert(#JmoSuiteCharDB.activeIndicators.right == 1, "cast and buff were duplicated")
local entry
for _, frame in ipairs(frames) do if frame.kind == "EditBox" then entry = frame end end
entry:SetText("Rejuvenation"); Click("Add left")
assert(JmoSuiteCharDB.activeIndicators.left[1] == 774)
entry:SetText("|cff71d5ff|Hspell:9999999|h[Unique test buff]|h|r"); Click("Add right")
assert(JmoSuiteCharDB.activeIndicators.right[2] == 9999999)
liveAuras = {
    {id = 12976, helpful = true, expires = 120},
    {id = 1058, helpful = true, expires = 112, sourceUnit = "party2"},
    {id = 9999999, helpful = true, expires = 130},
}
RenderEngine()
assert(#Active("left") == 1 and #Active("right") == 2)
assert(Active("right")[1].auraID == 12976 and Active("right")[2].y == -49)
combat = true; Event("PLAYER_REGEN_DISABLED"); RenderEngine()
assert(#Active("left") == 1 and #Active("right") == 2, "native filtered buffs did not remain delegated in combat")
assert(rawequal(Active("right")[1].timer.text, secret), "test did not make native text opaque")
local before = #containers
Suite.RefreshIndicatorTheme(); Flush()
assert(#containers == before, "theme refresh rebuilt restricted frames in combat")
liveAuras = {{id = 1058, helpful = true, expires = 112, sourceUnit = "party2"}}
RenderEngine(); assert(#Active("right") == 0 and #Active("left") == 1, "native removal was overridden by addon Lua")
now = 113; RenderEngine(); assert(#Active("left") == 0)
combat = false; Event("PLAYER_REGEN_ENABLED")
Suite.OpenActiveIndicators()
Click("Move / preview")
assert(JmoSuiteIndicatorsLeft.mouse and not JmoSuiteIndicatorsLeft.live.shown)
JmoSuiteIndicatorsLeft.x, JmoSuiteIndicatorsLeft.y = 200, 520
JmoSuiteIndicatorsLeft.scripts.OnDragStop(JmoSuiteIndicatorsLeft); Flush()
assert(JmoSuiteCharDB.activeIndicators.leftPosition.x == -300 and JmoSuiteCharDB.activeIndicators.leftPosition.y == 120)
combat = true; Event("PLAYER_REGEN_DISABLED")
assert(not JmoSuiteIndicatorsLeft.mouse and JmoSuiteIndicatorsLeft.live.shown, "combat did not end preview through the plain host")
combat = false; Event("PLAYER_REGEN_ENABLED")
Suite.OpenActiveIndicators()
Drop("left", {"spell", 4, 0})
assert(JmoSuiteCharDB.activeIndicators.left[2] == 9999999 and #JmoSuiteCharDB.activeIndicators.right == 1)
local previous = Column("left")
Click("+")
assert(Column("left") ~= previous and previous.unit == "player" and previous.enabled == false and not previous.shown, "resizing did not retire the native display safely")
JmoSuiteDB.darkTheme = false
previous = Column("right"); Suite.RefreshIndicatorTheme(); Flush()
assert(Column("right") ~= previous and previous.enabled == false, "theme change reused immutable native styling")
combat = true; toggle(false); Flush()
assert(not JmoSuiteIndicatorsLeft.shown and not JmoSuiteIndicatorsRight.shown)
combat = false; Event("PLAYER_REGEN_ENABLED"); assert(not Column("left") and not Column("right"))
local saved = JmoSuiteCharDB
JmoSuiteCharDB = {}; toggle(true); Flush()
assert(not Column("left"), "another character inherited the spell list")
Suite.OpenActiveIndicators()
Drop("left", {"spell", 4, 0, 11958})
local coldSnapColumn=Column("left")
Drop("left", {"spell", 4, 0, 6143})
assert(Column("left")~=coldSnapColumn and coldSnapColumn.enabled==false and coldSnapColumn.unit=="player" and
    Column("left").groups[2].options.candidateFilters.includeSpellIDs[6143],
    "adding Frost Ward after Cold Snap failed to rebuild without clearing the unit")
JmoSuiteCharDB = saved; toggle(true); Flush()
assert(Column("left") and JmoSuiteCharDB.activeIndicators.leftPosition.x == -300)
failLoad = true
JmoSuiteDB.darkTheme = true
Suite.RefreshIndicatorTheme(); Flush()
assert(not Column("left") and not Column("right"), "unavailable engine left an old display or used a raw-aura fallback")
for _, frame in ipairs(frames) do assert(not frame.events.UNIT_AURA and not frame.scripts.OnUpdate) end
print("PASS: native-only buff ownership, no addon aura reads/polling, Last Stand cast/buff and Rejuvenation rank filters, any caster, native vertical groups, frozen-frame combat guards, previews, deferred styling, teardown and character settings.")
