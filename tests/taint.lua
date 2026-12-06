-- Behavioral checks against the real addon modules. No game client required.
local directory, benchmark = ...
local metrics = {walks = 0, auraReads = 0, plateLists = 0, unitReads = 0, ticks = 0}
local tickers = {}
local combat = false
local timers, frames, features, plates = {}, {}, {}, {}
local foreignScriptAttempts, writes, createdChildren, cvarWrites = 0, 0, 0, 0
local secret = {}
local Suite = {}
local progressClock = 1000
function GetTime() return progressClock end
local function Check(condition, message) assert(condition, message) end
function InCombatLockdown() return combat end
function issecretvalue(value) return value == secret end
function wipe(tab) for key in pairs(tab) do tab[key] = nil end end
unpack = table.unpack
local function Writable(object)
    if object.forbidden or object.denied or (combat and object.protected) then
        error("attempted protected write")
    end
    writes = writes + 1
end
local function Object(kind, parent, foreign)
    local object = { kind = kind, parent = parent, foreign = foreign, scripts = {}, events = {},
        children = {}, regions = {}, hooks = {}, alpha = 1, color = {1, 1, 1, 1},
        text = "", shown = true, protected = parent and parent.protected or false, desaturated = false }
    function object:IsForbidden() return self.forbidden or false end
    function object:IsProtected() return self.protected end
    function object:CanChangeProtectedState()
        if self.secretSecurity then return secret end
        return not self.denied and not self.forbidden and not (combat and self.protected)
    end
    function object:IsObjectType(value) return self.kind == value end
    function object:GetObjectType() return self.kind end
    function object:GetParent() return self.parent end
    function object:GetName() return self.name end
    function object:GetChildren() metrics.walks = metrics.walks + 1; return table.unpack(self.children) end
    function object:GetRegions() metrics.walks = metrics.walks + 1; return table.unpack(self.regions) end
    function object:GetAtlas() return self.atlas end
    function object:GetAlpha() return self.alpha end
    function object:SetAlpha(value) Writable(self); self.alpha = value end
    function object:IsIgnoringParentAlpha() return self.ignore or false end
    function object:SetIgnoreParentAlpha(value) Writable(self); self.ignore = value end
    function object:GetVertexColor() return table.unpack(self.color) end
    function object:SetVertexColor(...) Writable(self); self.color = {...} end
    function object:IsDesaturated() return self.desaturated end
    function object:SetDesaturated(value) Writable(self); self.desaturated = value end
    function object:GetTextColor() return table.unpack(self.color) end
    function object:SetTextColor(...) Writable(self); self.color = {...} end
    function object:GetText() return self.text end
    function object:SetText(value)
        Writable(self)
        if self.fontString then self.fontString.text = value else self.text = value end
    end
    function object:SetFormattedText(format, ...) self:SetText(string.format(format, ...)) end
    function object:SetFontObject() end
    function object:GetFontString() return self.fontString end
    function object:SetNormalFontObject() end
    function object:SetHighlightFontObject() end
    function object:SetDisabledFontObject() end
    function object:SetAtlas(value) Writable(self); self.atlas = value end
    function object:SetTexture(value) Writable(self); self.texture = value end
    function object:SetTexCoord(...) Writable(self); self.texCoords = {...} end
    function object:SetColorTexture(...) Writable(self); self.color = {...} end
    function object:SetWidth() Writable(self) end
    function object:SetHeight() Writable(self) end
    function object:GetStringHeight()
        local _, lines = self.text:gsub("\n", "\n")
        return (lines + 1) * 14
    end
    function object:SetSize() Writable(self) end
    function object:SetChecked(v) self.checked=v end
    function object:GetChecked() return self.checked end
    function object:SetAttribute(key, value) Writable(self); self.attributes = self.attributes or {}; self.attributes[key] = value end
    function object:RegisterForClicks(...) Writable(self); self.clicks = {...} end
    function object:SetFrameStrata() Writable(self) end
    function object:SetClampedToScreen() Writable(self) end
    function object:SetMovable() Writable(self) end
    function object:RegisterForDrag() Writable(self) end
    function object:StartMoving() Writable(self); self.moving = true end
    function object:StopMovingOrSizing() Writable(self); self.moving = false end
    function object:GetPoint() return table.unpack(self.point) end
    function object:EnableMouse(value) Writable(self); self.mouse = value end
    function object:SetJustifyH() end
    function object:SetScrollChild() end
    function object:SetAllPoints() Writable(self) end
    function object:SetPoint(...) Writable(self); self.point = {...} end
    function object:ClearAllPoints() Writable(self) end
    function object:SetClipsChildren() Writable(self) end
    function object:Show() Writable(self); self.shown = true end
    function object:Hide() Writable(self); self.shown = false end
    function object:IsShown() return self.shown ~= false end
    function object:IsVisible() return self:IsShown() end
    function object:SetBackdrop() Writable(self) end
    function object:SetBackdropColor() Writable(self) end
    function object:SetBackdropBorderColor() Writable(self) end
    function object:GetMaskTexture() return self.mask or "round-mask" end
    function object:SetMaskTexture(value) Writable(self); self.mask = value end
    function object:GetStatusBarTexture() return self.fill end
    function object:SetStatusBarTexture() end
    function object:SetStatusBarColor(...) Writable(self); self.barColor = {...} end
    function object:SetMinMaxValues(low, high) Writable(self); self.minimum, self.maximum = low, high end
    function object:SetValue(value) Writable(self); self.value = value end
    function object:SetScript(script, callback)
        if self.foreign then foreignScriptAttempts = foreignScriptAttempts + 1; error("forbidden script binding") end
        self.scripts[script] = callback
    end
    function object:HookScript(script, callback)
        if self.foreign then foreignScriptAttempts = foreignScriptAttempts + 1; error("forbidden script binding") end
        self.scripts[script] = callback
    end
    function object:RegisterEvent(event) self.events[event] = true end
    function object:RegisterUnitEvent(event) self.events[event] = true end
    function object:UnregisterEvent(event) self.events[event] = nil end
    function object:UnregisterAllEvents() self.events = {} end
    function object:CreateTexture()
        local texture = Object("Texture", self, false)
        self.regions[#self.regions + 1] = texture
        return texture
    end
    function object:CreateFontString()
        local text = Object("FontString", self, false)
        self.regions[#self.regions + 1] = text
        return text
    end
    if parent and kind ~= "Texture" and kind ~= "FontString" then parent.children[#parent.children + 1] = object end
    return object
end
function CreateFrame(kind, name, parent, template)
    if parent then Writable(parent); createdChildren = createdChildren + 1 end
    local frame = Object(kind or "Frame", parent, false)
    frame.name = name
    if kind == "CheckButton" then frame.Text=Object("FontString",frame,false) end
    if template and template:find("Secure") then frame.protected = true end
    frames[#frames + 1] = frame
    return frame
end
function RegisterStateDriver(frame, state, condition)
    Check(not combat and state == "combat" and condition == "[combat] hide; show", "invalid reminder combat driver")
    frame.combatHide = true
end
function hooksecurefunc(target, name, callback)
    if type(target) == "string" then callback, name, target = name, target, _G end
    local original = target[name]
    Check(type(original) == "function", "hooked a missing function: " .. name)
    if type(target) == "table" and target.hooks then
        target.hooks[name] = target.hooks[name] or {}
        table.insert(target.hooks[name], callback)
    end
    target[name] = function(...)
        local result = table.pack(original(...))
        callback(...)
        return table.unpack(result, 1, result.n)
    end
end
local function NativeHooks(object, method, ...)
    for _, callback in ipairs(object.hooks[method] or {}) do callback(object, ...) end
end
C_Timer = {
    After = function(_, callback) timers[#timers + 1] = callback end,
    NewTicker = function(interval, callback)
        local ticker = {interval = interval, callback = callback, active = true}
        function ticker:Cancel() self.active = false end
        tickers[#tickers + 1] = ticker
        return ticker
    end,
}
local function Flush()
    local count = 0
    while #timers > 0 do
        count = count + 1
        Check(count < 100, "recursive refresh loop")
        table.remove(timers, 1)()
    end
end
local function Event(event, ...)
    if event == "PLAYER_REGEN_DISABLED" then
        for _, frame in ipairs(frames) do if frame.combatHide then frame.shown = false end end
    end
    for _, frame in ipairs(frames) do
        if frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, ...) end
    end
    Flush()
end
local function RegionText(frame, index)
    local count = 0
    for _, region in ipairs(frame.regions) do
        if region.kind == "FontString" then count = count + 1; if count == index then return region.text end end
    end
end
local function Load(name) assert(loadfile(directory .. "/" .. name))("JmoSuite", Suite) end
SlashCmdList = {}
JmoSuiteDB = {}
UIParent = Object("Frame", nil, true)
C_NamePlate = {
    GetNamePlates = function() metrics.plateLists = metrics.plateLists + 1; return plates end,
    GetNamePlateForUnit = function(unit)
        if not unit then return plates[1] end
        for _, plate in ipairs(plates) do if plate.namePlateUnitToken == unit then return plate end end
    end,
}
function ShowUIPanel() end
function FCF_OpenNewWindow() end
function FCF_OpenTemporaryWindow() end
function QuestInfo_Display() end
function QuestMapFrame_ShowQuestDetails() end
Load("UITheme.lua")
Load("Core.lua")
Load("Options.lua")
local buffModule = loadfile(directory .. "/BuffState.lua")
if buffModule then buffModule("JmoSuite", Suite) end
Load("ReminderSnooze.lua")
Load("BuffProgress.lua")
Suite.RegisterFeature = function(key, _, _, callback) features[key] = callback end
local protected = Object("Frame", nil, true)
protected.protected = true
combat = true
Check(not Suite.CanChangeRegion(protected), "combat-protected frame accepted")
Check(Suite.CanChangeRegion(UIParent), "unprotected frame rejected")
protected.secretSecurity = true
combat = false
Check(not Suite.CanChangeRegion(protected), "secret security result accepted")
protected.secretSecurity = false
protected.forbidden = true
Check(not Suite.CanChangeRegion(protected), "forbidden frame accepted")
protected.forbidden = false
protected.CanChangeProtectedState = false
combat = true
Check(not Suite.CanChangeRegion(protected), "legacy protected frame accepted in combat")
combat = false
Check(Suite.CanChangeRegion(protected), "legacy protected frame rejected outside combat")

-- Gossip text can contain black escapes and be updated through its Button.
PlayerCastingBarFrame = Object("Frame", nil, true)
local cast = PlayerCastingBarFrame
cast.fill = Object("Texture", cast, true)
cast.fill.color = {1, 0.7, 0, 1}
cast.regions = {cast.fill}
for _, key in ipairs({"Border", "Background", "TextBorder", "BorderShield", "Icon", "Spark", "Flash"}) do
    cast[key] = Object("Texture", cast, true)
    cast[key].name = "PlayerCastingBarFrame" .. key
    cast.regions[#cast.regions + 1] = cast[key]
end
GossipFrame = Object("Frame", nil, true)
function GossipFrame:RegisterFontString() end
function GossipFrame:Update() end
local button = Object("Button", GossipFrame, true)
local text = Object("FontString", button, true)
button.regions = {text}; button.fontString = text
text.color = {0, 0, 0, 1}; text.text = "|cff000000[40] Quest title|r"
local art = Object("Texture", GossipFrame, true)
local grayLabel = Object("FontString", GossipFrame, true)
grayLabel.color = {0.6, 0.6, 0.6, 1}
grayLabel.text = "Track Recipe"
GossipFrame.regions = {art, grayLabel}; GossipFrame.Background = art
StanceBar = Object("Frame", nil, true)
StanceBar.BackgroundArtLeft = Object("Texture", StanceBar, true)
local stance = Object("CheckButton", StanceBar, true)
local stanceNormal = Object("Texture", stance, true)
local stanceIcon = Object("Texture", stance, true)
local stanceSelected = Object("Texture", stance, true)
stance.regions = {stanceNormal, stanceIcon, stanceSelected}
function stance:GetNormalTexture() return stanceNormal end
MicroMenu = Object("Frame", nil, true)
MicroMenu.Background = Object("Texture", MicroMenu, true)
local microButton = Object("Button", MicroMenu, true)
local microSymbol = Object("Texture", microButton, true)
microButton.regions = {microSymbol}
function microButton:GetNormalTexture() return microSymbol end
BuffFrame = Object("Frame", nil, true)
DebuffFrame = Object("Frame", nil, true)
local buffIconButton = Object("Button", BuffFrame, true)
buffIconButton.Icon = buffIconButton:CreateTexture()
local debuffIconButton = Object("Button", DebuffFrame, true)
debuffIconButton.Icon = debuffIconButton:CreateTexture()
debuffIconButton.DebuffBorder = debuffIconButton:CreateTexture()
debuffIconButton.DebuffBorder.color = {0.8, 0.1, 0.1, 1}
debuffIconButton.DebuffBorder.atlas = "debuff-type-border"
local debuffIndicator = debuffIconButton:CreateTexture()
debuffIndicator.atlas = "debuff-type-indicator-border"
debuffIndicator.color = {0.2, 0.6, 1, 1}
local targetDebuff = Object("Button", TargetFrame, true)
targetDebuff.DebuffBorder = targetDebuff:CreateTexture()
targetDebuff.DebuffBorder.atlas = "debuff-type-border"
targetDebuff.DebuffBorder.color = {0.1, 0.7, 0.2, 1}
targetDebuff.Border = targetDebuff.DebuffBorder
local function AuraRim(frame)
    for _, region in ipairs(frame.regions) do
        if region.texture == "Interface\\Buttons\\UI-Quickslot2" then return region end
    end
end
Load("DarkTheme.lua")
JmoSuiteDB.darkThemeAreas = {actions = false, auras = false, windows = false}
JmoSuiteDB.darkThemeDarkness = 0
features.darkTheme(true); Flush()
Check(JmoSuiteDB.darkThemeAreas == nil and JmoSuiteDB.darkThemeDarkness == nil,
    "obsolete customization was retained instead of applying the unified theme")
Check(AuraRim(buffIconButton) and AuraRim(buffIconButton).color[1] == 0.25 and
    not AuraRim(debuffIconButton), "buff rim was not themed or debuff received a dark rim")
Check(buffIconButton.Icon.color[1] == 1 and not debuffIconButton.Icon.desaturated and
    debuffIconButton.DebuffBorder.color[1] == 0.8 and not debuffIconButton.DebuffBorder.desaturated,
    "aura theme changed spell artwork or debuff-type colors")
Check(debuffIndicator.color[2] == 0.6 and not debuffIndicator.desaturated and
    targetDebuff.DebuffBorder.color[2] == 0.7 and not targetDebuff.DebuffBorder.desaturated,
    "debuff indicators were darkened by generic artwork scanning")
debuffIconButton.DebuffBorder:SetVertexColor(0.2, 0.6, 1, 1)
Event("UNIT_AURA", "player")
Check(debuffIconButton.DebuffBorder.color[3] == 1 and not debuffIconButton.DebuffBorder.desaturated,
    "native debuff-type update lost its color")
debuffIconButton.DebuffBorder:SetVertexColor(0.8, 0.1, 0.1, 1)
Check(microSymbol.color[1] == 1 and not microSymbol.desaturated,
    "micro-menu button symbols were darkened as action-button borders")
Check(MicroMenu.Background.color[1] == 0.25, "micro-menu background lost dark styling")
Check(stanceNormal.color[1] == 0.25 and StanceBar.BackgroundArtLeft.color[1] == 0.25,
    "anonymous stance button border or bar artwork did not match action-bar darkness")
Check(stanceIcon.color[1] == 1 and stanceSelected.color[1] == 1, "stance icon or selection was darkened")
Check(cast.Border.color[1] == 0.25 and cast.Background.color[1] == 0.25 and cast.TextBorder.color[1] == 0.25,
    "cast-bar border and background were not darkened")
Check(cast.fill.color[2] == 0.7 and cast.BorderShield.color[1] == 1 and cast.Icon.color[1] == 1
    and cast.Spark.color[1] == 1 and cast.Flash.color[1] == 1, "cast-bar fill or warning artwork was recolored")
cast.Border:SetAtlas("ui-castingbar-frame")
Check(cast.Border.color[1] == 0.25, "cast-bar atlas update lost dark styling")
Check(text.text == "|cffffffff[40] Quest title|r", "embedded black quest text remained dark")
Check(text.color[1] == 1, "black font remained dark")
Check(grayLabel.color[1] == 1 and grayLabel.color[2] == 1 and grayLabel.color[3] == 1,
    "neutral gray label did not become pure white")
button:SetFormattedText("|cff000000%s|r", "Updated quest")
Check(text.text == "|cffffffffUpdated quest|r", "native Button text update bypassed contrast correction")
features.darkTheme(false); Flush()
Check(AuraRim(buffIconButton).alpha == 0 and debuffIconButton.DebuffBorder.color[1] == 0.8,
    "disabling aura theming did not remove custom rims and restore native borders")
Check(stanceNormal.color[1] == 1 and StanceBar.BackgroundArtLeft.color[1] == 1, "stance artwork did not restore when disabled")
Check(cast.Border.color[1] == 1 and cast.TextBorder.color[1] == 1, "cast-bar colors not restored")
Check(text.text == "|cff000000Updated quest|r", "original quest text not restored")
Check(text.color[1] == 0, "original font color not restored")
Check(grayLabel.color[1] == 0.6, "original gray label color not restored")
features.darkTheme(true); Flush()
combat = true
local newAura = Object("Button", BuffFrame, true)
newAura.Icon = newAura:CreateTexture()
newAura.protected, newAura.Icon.protected = true, true
Event("UNIT_AURA", "player")
Check(not AuraRim(newAura), "aura skin created textures on a protected combat-time button")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(AuraRim(newAura) and AuraRim(newAura).color[1] == 0.25, "combat-created buff was not themed after combat")
features.darkTheme(false); Flush()
Check(AuraRim(buffIconButton).alpha == 0 and debuffIconButton.DebuffBorder.color[1] == 0.8,
    "master theme toggle failed to restore aura borders")
features.darkTheme(true); Flush()
combat = true; art.protected = true
local before = writes
NativeHooks(art, "SetVertexColor", 1, 1, 1, 1)
Check(writes == before, "theme hook wrote to protected texture in combat")
combat = false; art.protected = false

-- Map quest details can be created/reparented beyond the generic scan limit
-- while the map is already open. Quest display post-hooks must discover them.
WorldMapFrame = Object("Frame", nil, true)
local deep = WorldMapFrame
for index = 1, 12 do deep = Object("Frame", deep, true) end
QuestInfoDescriptionText = Object("FontString", deep, true)
QuestInfoDescriptionText.color = {0.19, 0.14, 0.08, 1}
QuestInfoDescriptionText.text = "Speak with the quest giver."
QuestInfoObjectivesText = Object("FontString", deep, true)
QuestInfoObjectivesText.color = {0.19, 0.14, 0.08, 1}
QuestInfoTitleHeader = Object("FontString", deep, true)
QuestInfoTitleHeader.color = {0.6, 0.4, 0.05, 1}
QuestInfoTitleHeader.text = "Quest title"
QuestInfo_Display(); Flush()
Check(QuestInfoDescriptionText.color[1] == 1, "deep quest description remained dark")
Check(QuestInfoObjectivesText.color[1] == 1, "deep quest objectives remained dark")
Check(QuestInfoTitleHeader.color[1] == 1 and QuestInfoTitleHeader.color[2] == 0.82,
    "brown quest title did not receive readable heading color")
QuestInfoTitleHeader:SetTextColor(0.6, 0.4, 0.05, 1)
QuestInfoDescriptionText:SetTextColor(0.19, 0.14, 0.08, 1)
Check(QuestInfoTitleHeader.color[1] == 1 and QuestInfoDescriptionText.color[1] == 1,
    "native quest material colors overwrote the correction")
features.darkTheme(false); Flush()
Check(QuestInfoDescriptionText.color[1] == 0.19 and QuestInfoTitleHeader.color[1] == 0.6,
    "original quest material colors not restored")
features.darkTheme(true); Flush()

-- Health-edge child frames must wait for combat to finish.
local plate = Object("Frame", nil, true)
plate.protected = true
plate.UnitFrame = Object("Frame", plate, true)
local bar = Object("Frame", plate.UnitFrame, true)
bar.fill = Object("Texture", bar, true)
plate.UnitFrame.healthBar = bar
plates = {plate}
PersonalResourceDisplayFrame = Object("Frame", nil, true)
PersonalResourceDisplayFrame.protected = true
PersonalResourceDisplayFrame.PowerBar = Object("Frame", PersonalResourceDisplayFrame, true)
PersonalResourceDisplayFrame.PowerBar.fill = Object("Texture", PersonalResourceDisplayFrame.PowerBar, true)
local resourceFill = PersonalResourceDisplayFrame.PowerBar.fill
resourceFill.atlas = "UI-HUD-CoolDownManager-Bar"
resourceFill.color = {0.1, 0.25, 1, 1}
local resourceBackground = Object("Texture", PersonalResourceDisplayFrame.PowerBar, true)
resourceBackground.atlas = "UI-HUD-CoolDownManager-Bar-BG"
PersonalResourceDisplayFrame.PowerBar.regions = {resourceFill, resourceBackground}
function PersonalResourceDisplayFrame:UpdatePowerBar() end
local powerType = 0
function UnitPowerType() return powerType end
Load("HealthEdge.lua")
combat = true; before = createdChildren
features.healthEdge(true); Flush()
Check(createdChildren == before, "health edge created protected child frames in combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(createdChildren == before + 4, "health/mana edge setup was not retried")
Check(resourceBackground.color[1] == 0.25, "personal resource border was not darkened")
Check(resourceFill.color[1] == 0.1 and resourceFill.color[3] == 1, "dark theme changed the mana fill color")
local manaBar = PersonalResourceDisplayFrame.PowerBar
local manaClip = manaBar.children[#manaBar.children]
local manaMarker = manaClip.children[1].regions[1]
Check(manaMarker.shown == true, "personal resource mana marker not shown")
powerType = 1; PersonalResourceDisplayFrame:UpdatePowerBar()
Check(manaMarker.shown == false, "mana marker remained on a non-mana resource")
manaBar:SetStatusBarTexture()
Check(manaMarker.shown == false, "texture replacement reenabled a non-mana marker")
powerType = 0; Event("UNIT_DISPLAYPOWER", "player")
Check(manaMarker.shown == true, "mana marker did not return when switching back to mana")
local clip = bar.children[#bar.children]
local marker = clip.children[1].regions[1]
combat = true; features.healthEdge(false)
Check(marker.shown == true, "protected marker changed during combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(marker.shown == false, "deferred marker removal was not retried")
Check(manaMarker.shown == false, "personal resource mana marker ignored the feature toggle")

-- Nameplate opacity hooks must not write back into protected native updates.
MinimapCluster = Object("Frame", UIParent, true)
Minimap = Object("Minimap", MinimapCluster, true); Minimap.protected = true
Load("UIOpacity.lua")
JmoSuiteDB.uiOpacity = 60
combat = true; before = writes
Suite.InitializeOpacity(); Flush()
Check(writes == before, "opacity setup wrote protected state in combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(plate.alpha == 1 and plate.ignore == true, "nameplate opacity not applied after combat")
Check(UIParent.alpha == 0.6 and Minimap.ignore == true and Minimap.alpha == 1,
    "UI fade reached native minimap terrain (indoor black-map regression)")
Check(not MinimapCluster.ignore, "minimap fix unnecessarily exempted surrounding artwork")
SlashCmdList.JMOSUITEOPACITY("reset")
Check(UIParent.alpha == 1 and Minimap.ignore == false, "reset did not restore minimap alpha inheritance")
combat = true; before = writes
SlashCmdList.JMOSUITEOPACITY("45")
Check(writes == before and UIParent.alpha == 1 and Minimap.ignore == false, "opacity shortcut changed protected minimap in combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(UIParent.alpha == 0.45 and Minimap.ignore == true, "minimap exemption was not applied after combat")
SlashCmdList.JMOSUITEOPACITY("reset")
Minimap:SetIgnoreParentAlpha(true)
SlashCmdList.JMOSUITEOPACITY("60")
SlashCmdList.JMOSUITEOPACITY("reset")
Check(Minimap.ignore == true, "reset overwrote an existing minimap alpha exemption")
Minimap:SetIgnoreParentAlpha(false)
SlashCmdList.JMOSUITEOPACITY("60")
combat = true; before = writes
NativeHooks(plate, "SetAlpha", 0.5)
Check(writes == before, "opacity hook changed a protected frame in combat")
combat = false

-- Border tinting preserves combat guards and reapplies after native updates.
local border = Object("Texture", bar, true); bar.bgTexture = border
Load("NameplateBorders.lua"); Event("PLAYER_ENTERING_WORLD")
Check(border.color[1] == 0, "nameplate border was not flattened")
combat = true; border.protected = true; before = writes
NativeHooks(border, "SetVertexColor", 1, 1, 1, 1)
Check(writes == before, "border hook wrote protected state in combat")
combat = false; border.protected = false
border:SetVertexColor(1, 1, 1, 1)
Check(border.color[1] == 0 and border.color[2] == 0 and border.color[3] == 0, "native update lost black nameplate borders")
-- The master switch restores native artwork/opacity and stops all styling hooks.
plate.UnitFrame.castBar=Object("Frame",plate.UnitFrame,true)
plate.UnitFrame.castBar.Border=Object("Texture",plate.UnitFrame.castBar,true)
Suite.RefreshNameplateTheme(); Flush()
Check(plate.UnitFrame.castBar.Border.color[1]==.25,"plate cast border was not themed")
features.healthEdge(true); Flush()
JmoSuiteDB.nameplateModifications=false
Suite.RefreshNameplateBorders(); Suite.RefreshNameplateOpacity(); Suite.RefreshNameplateTheme(); Suite.RefreshNameplateHealthEdges(); Flush()
Check(border.color[1]==1 and plate.alpha==.5 and plate.ignore==false,"master off failed to restore native border/opacity")
Check(plate.UnitFrame.castBar.Border.color[1]==1,"master off left a nameplate cast-bar theme active")
Check(not marker.shown and manaMarker.shown,"master off did not separate plate markers from personal mana markers")
border:SetVertexColor(.3,.4,.5,1); plate:SetAlpha(.35)
Check(border.color[1]==.3 and plate.alpha==.35,"disabled nameplate hooks kept overriding native updates")
JmoSuiteDB.nameplateModifications=true
Suite.RefreshNameplateBorders(); Suite.RefreshNameplateOpacity(); Suite.RefreshNameplateTheme(); Suite.RefreshNameplateHealthEdges(); Flush()
Check(border.color[1]==0 and plate.alpha==1 and marker.shown,"master on failed to reapply nameplate changes")
features.healthEdge(false); Flush()
plates = {}

-- CVar writes are deferred, rather than attempting a protected call in pcall.
local values = {nameplateShowFriendlyPlayers = "0", nameplateShowOnlyNameForFriendlyPlayerUnits = "0"}
C_CVar = {
    GetCVar = function(name) return values[name] end,
    SetCVar = function(name, value)
        Check(not combat, "attempted protected CVar write in combat")
        cvarWrites = cvarWrites + 1; values[name] = value; return true
    end,
}
Load("PartyClassIcons.lua")
combat = true; features.partyClassIcons(true); Event("PLAYER_LOGIN")
Check(cvarWrites == 0, "friendly-plate CVar changed in combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(values.nameplateShowFriendlyPlayers == "1", "deferred friendly-plate CVar not applied")
combat = true; features.partyClassIcons(false)
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(values.nameplateShowFriendlyPlayers == "0", "original CVar not restored")

-- Minimap shape and mask must change together, after combat.
-- Reuse the same native widget so square/round mask changes retain its exemption.
local round = function() return "ROUND" end
GetMinimapShape = round
local radiusUpdates = 0
LibStub = function() return {
    radius = 5,
    SetButtonRadius = function() radiusUpdates = radiusUpdates + 1 end,
    Refresh = function() error("must not reset another addon's drag scripts") end,
} end
Load("SquareMinimap.lua")
combat = true; features.squareMinimap(true)
Check(GetMinimapShape == round and Minimap.mask == nil, "minimap changed during combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(GetMinimapShape() == "SQUARE" and Minimap.mask:find("WHITE8X8", 1, true), "square minimap not applied")
combat = true; features.squareMinimap(false)
Check(GetMinimapShape() == "SQUARE", "shape restored before protected mask could restore")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(GetMinimapShape == round and Minimap.mask == "round-mask", "round minimap not restored")
Check(radiusUpdates > 0, "minimap icons not repositioned")

-- Portrait combat badge owns its overlay, never a child of the protected player frame.
local originalPlayerFrame = PlayerFrame
PlayerFrame = Object("Frame", UIParent, true); PlayerFrame.protected = true
PlayerFrame.PlayerFrameContainer = Object("Frame", PlayerFrame, true)
PlayerFrame.PlayerFrameContainer.PlayerPortrait = Object("Texture", PlayerFrame.PlayerFrameContainer, true)
Load("PortraitCombat.lua")
combat = true; before = createdChildren
features.portraitCombat(true)
Check(createdChildren == before, "combat portrait setup created controls during combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
local combatBadge
for _, frame in ipairs(frames) do if frame.name == "JmoSuitePortraitCombat" then combatBadge = frame end end
Check(combatBadge and combatBadge.parent == UIParent and not combatBadge.protected and not combatBadge.shown,
    "portrait badge was attached to protected UI or shown outside combat")
Check(combatBadge.point[2] == PlayerFrame.PlayerFrameContainer.PlayerPortrait,
    "combat badge did not anchor to Forever's actual PlayerPortrait field")
combat = true; before = createdChildren; Event("PLAYER_REGEN_DISABLED")
Check(combatBadge.shown and createdChildren == before, "combat badge did not use its existing standalone overlay")
Event("PLAYER_DEAD"); Check(not combatBadge.shown, "combat badge remained after death")
Event("PLAYER_ALIVE"); Check(combatBadge.shown, "combat badge did not return on revival in combat")
features.portraitCombat(false); Check(not combatBadge.shown, "portrait indicator ignored its toggle")
combat = false; Event("PLAYER_REGEN_ENABLED")
PlayerFrame = originalPlayerFrame

-- Opening suite settings must defer the protected Settings API during combat.
local settingsOpened = 0
local settingsPanel
Settings = {
    RegisterCanvasLayoutCategory = function(panel)
        settingsPanel = panel
        return {GetID = function() return 1 end}
    end,
    RegisterAddOnCategory = function() end,
    OpenToCategory = function()
        Check(not combat, "opened Settings during combat")
        settingsOpened = settingsOpened + 1
        if settingsPanel and settingsPanel.scripts.OnShow then settingsPanel.scripts.OnShow(settingsPanel) end
    end,
}
Suite.CreateOpacityOptions = nil
Event("ADDON_LOADED", "JmoSuite")
if Suite.GetPlayerBuffs then Check(#settingsPanel.children == 0, "settings controls were built before opening the category") end
combat = true; Suite.OpenOptions()
Check(settingsOpened == 0, "settings did not wait for combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(settingsOpened == 1, "deferred settings did not open")
Check(#settingsPanel.children > 0, "settings controls did not load on first open")
-- A food reminder must adapt to actual bags, not a list of character-specific IDs.
local inventory, auras, debuffs, dead, level = {}, {}, {}, false, 20
local itemData = {
    [1001] = {name = "Plain Bread", tip = "Restores health.", level = 1},
    [1002] = {name = "High Level Meal", tip = "Become well fed after eating.", level = 40},
    [1003] = {name = "Local Stew", tip = "If you eat for 10 seconds, you will become Well Fed.", level = 10},
    [1004] = {name = "Different Area Fish", tip = "Grants Well Fed for 15 minutes.", level = 1},
    [1005] = {name = "Uncached Meal", tip = "Grants Well Fed.", level = 1, loading = true},
    [1006] = {name = "Pending Tooltip Meal", tip = "Retrieving item information", level = 1},
}
function UnitLevel() return level end
function UnitIsDeadOrGhost() return dead end
C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and #inventory or 0 end,
    GetContainerItemInfo = function(_, slot) return {itemID = inventory[slot], stackCount = 1, iconFileID = 134062} end,
}
C_Item = {
    GetItemInfoInstant = function(id) return id, "Consumable", "Food & Drink", "", 134062, 0, 5 end,
    GetItemInfo = function(id)
        local item = itemData[id]
        if item.loading then return nil end
        return item.name, nil, nil, nil, item.level
    end,
    RequestLoadItemDataByID = function(id) itemData[id].requested = true end,
}
C_TooltipInfo = { GetBagItem = function(_, slot)
    local item = itemData[inventory[slot]]
    return {dataInstanceID = inventory[slot], lines = {{leftText = item.name}, {leftText = item.tip}}}
end }
C_Spell = { GetSpellName = function(id)
    return ({[19705] = "Well Fed", [433] = "Food", [57073] = "Refreshment"})[id]
end }
C_UnitAuras = { GetAuraDataByIndex = function(_, index)
    metrics.auraReads = metrics.auraReads + 1
    Check(not combat, "food reminder inspected auras during combat")
    return auras[index]
end }
C_UnitAuras.GetPlayerAuraBySpellID = function(id)
    metrics.auraReads = metrics.auraReads + 1
    Check(not combat, "camp reminder inspected debuffs during combat")
    for _, list in ipairs({auras, debuffs}) do
        for _, aura in ipairs(list) do
            if aura == secret then return secret end
            if aura.spellId == id then return aura end
        end
    end
end
Load("WellFedItems.lua")
Load("FoodReminder.lua")
features.foodReminder(true); Flush()
local function FoodNotice()
    for _, frame in ipairs(frames) do if frame.name == "JmoSuiteFoodReminder" then return frame end end
end
Check(not FoodNotice(), "food reminder shown with empty bags")
inventory = {1001, 1002}; Event("BAG_UPDATE_DELAYED")
Check(not FoodNotice(), "ordinary food or food above player level triggered reminder")
inventory = {1001, 1003}; Event("BAG_UPDATE_DELAYED")
local notice = FoodNotice()
Check(notice and notice.shown, "available buff food did not trigger reminder")
local eat
for _, frame in ipairs(frames) do if frame.name == "JmoSuiteEatButton" then eat = frame end end
Check(eat and eat.protected and eat.attributes.type1 == "item" and eat.attributes.item1 == "item:1003",
    "Eat button is not a secure action bound to the suggested food")
auras = {{name = "Well Fed XP Boost"}}; Event("UNIT_AURA", "player")
Check(not notice.shown, "reminder ignored existing Well Fed buff")
auras = {{name = "Food"}}; Event("UNIT_AURA", "player")
Check(not notice.shown, "reminder remained visible while eating")
auras = {{name = secret}}; Event("UNIT_AURA", "player")
Check(not notice.shown, "reminder used a restricted aura name")
auras = {}; dead = true; Event("PLAYER_DEAD")
Check(not notice.shown, "reminder shown while dead")
dead = false; Event("PLAYER_ALIVE")
Check(notice.shown, "reminder did not return after revival")
combat = true; Event("PLAYER_REGEN_DISABLED")
Check(not notice.shown, "reminder remained visible during combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(notice.shown, "reminder did not return after combat")
inventory = {}; Event("BAG_UPDATE_DELAYED")
Check(not notice.shown, "reminder remained after running out of food")
inventory = {1004}; Event("BAG_UPDATE_DELAYED")
Check(notice.shown and RegionText(notice, 2) == "Different Area Fish",
    "different buff food was not discovered automatically")
Check(eat.attributes.item1 == "item:1004", "Eat action retained an old food after inventory changed")
inventory = {1005}; Event("BAG_UPDATE_DELAYED")
Check(not notice.shown and itemData[1005].requested, "uncached item data was not requested")
itemData[1005].loading = false; Event("GET_ITEM_INFO_RECEIVED", 1005)
Check(notice.shown, "loaded item data did not update the reminder")
inventory = {1006}; Event("BAG_UPDATE_DELAYED")
Check(not notice.shown, "incomplete food tooltip produced an incorrect reminder")
itemData[1006].tip = "Grants Well Fed after eating."
Event("TOOLTIP_DATA_UPDATE", 1006)
Check(notice.shown, "late tooltip data did not update the food reminder")
-- Every shipped ID must bypass both tooltip parsing and item classification.
local getFoodType, getFoodTooltip = C_Item.GetItemInfoInstant, C_TooltipInfo.GetBagItem
C_Item.GetItemInfoInstant = function() error("known food requested item classification") end
C_TooltipInfo.GetBagItem = function() error("known food requested a tooltip") end
itemData[2687] = {name = "Known High Level Food", level = 40}
inventory = {2687}; Event("BAG_UPDATE_DELAYED")
Check(not notice.shown, "known ID bypassed the required level check")
level = 60
for id in pairs(Suite.WellFedItems) do
    itemData[id] = itemData[id] or {name = "Known Food " .. id, level = 1}
    inventory = {id}; Event("BAG_UPDATE_DELAYED")
    Check(notice.shown and RegionText(notice, 2) == itemData[id].name,
        "known food was not detected by ID: " .. id)
end
level = 20
C_Item.GetItemInfoInstant, C_TooltipInfo.GetBagItem = getFoodType, getFoodTooltip
features.foodReminder(false)
Check(not notice.shown, "food reminder ignored its settings toggle")

-- Gathering tracking is identified by spell ID, and checked in the minimap.
local tracking = {}
C_Minimap = {
    GetNumTrackingTypes = function() return #tracking end,
    GetTrackingInfo = function(index) return tracking[index] end,
    SetTracking = function() error("a reminder must not change tracking automatically") end,
}
Load("TrackingReminder.lua")
features.trackingReminder(true); Flush()
local function TrackingNotice()
    for _, frame in ipairs(frames) do if frame.name == "JmoSuiteTrackingReminder" then return frame end end
end
Check(not TrackingNotice(), "tracking reminder shown without a learned tracking ability")
tracking = {{spellID = 2383, name = "Find Herbs", active = false, texture = 136065}}
Event("MINIMAP_UPDATE_TRACKING")
local trackingNotice = TrackingNotice()
Check(trackingNotice and trackingNotice.shown, "inactive learned Find Herbs did not trigger reminder")
Check(RegionText(trackingNotice, 1) == "Enable Find Herbs", "wrong tracking reminder label")
tracking[1].active = true; Event("MINIMAP_UPDATE_TRACKING")
Check(not trackingNotice.shown, "reminder ignored active tracking")
tracking[2] = {spellID = 2580, name = "Find Minerals", active = false, texture = 136025}
Event("SPELLS_CHANGED")
Check(not trackingNotice.shown, "reminder requested minerals while herbs were already active")
tracking[1].active, tracking[2].active = false, true; Event("MINIMAP_UPDATE_TRACKING")
Check(not trackingNotice.shown, "reminder requested herbs while minerals were already active")
tracking[2].active = false
tracking[1].active = false; Event("MINIMAP_UPDATE_TRACKING")
Check(trackingNotice.shown and RegionText(trackingNotice, 2) == "Find Herbs or Find Minerals", "tracking alternatives were not offered when both were off")
local enableTracking
for _, frame in ipairs(frames) do if frame.name == "JmoSuiteEnableTrackingButton" then enableTracking = frame end end
local trackingWrites = 0
C_Minimap.SetTracking = function(index, on)
    Check(not combat and on == true, "tracking action changed in combat or switched a mode off")
    for other, entry in ipairs(tracking) do entry.active = other == index end
    trackingWrites = trackingWrites + 1
end
-- Menu order can change between showing the reminder and clicking it.
tracking[1], tracking[2] = tracking[2], tracking[1]
enableTracking.scripts.OnClick(); Flush()
Check(trackingWrites == 1 and not trackingNotice.shown, "Enable must activate just one mutually exclusive tracking mode")
Check(tracking[2].spellID==2383 and tracking[2].active, "Herbs button picked menu order instead of herb tracking")
enableTracking.scripts.OnClick(); Flush()
Check(trackingWrites == 1, "stale click switched tracking while one mode was already active")
combat = true; enableTracking.scripts.OnClick(); Check(trackingWrites == 1, "Enable accepted combat click"); combat = false
tracking[1].active, tracking[2].active = false, secret; Event("MINIMAP_UPDATE_TRACKING")
Check(not trackingNotice.shown, "reminder assumed an unreadable tracking mode was off")
tracking[1].active, tracking[2].active = secret, secret; Event("MINIMAP_UPDATE_TRACKING")
Check(not trackingNotice.shown, "restricted tracking flags were used")
tracking[1].active, tracking[2].active = false, false
dead = true; Event("PLAYER_DEAD")
Check(not trackingNotice.shown, "tracking reminder shown while dead")
dead = false; Event("PLAYER_ALIVE")
Check(trackingNotice.shown, "tracking reminder did not return after revival")
combat = true; Event("PLAYER_REGEN_DISABLED")
Check(not trackingNotice.shown, "tracking reminder remained visible during combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(trackingNotice.shown, "tracking reminder did not return after combat")
tracking = {}; Event("SKILL_LINES_CHANGED")
Check(not trackingNotice.shown, "tracking reminder remained after removing a profession")
tracking = {{spellID = 2580, name = "Find Minerals", active = false}}
Event("MINIMAP_UPDATE_TRACKING"); features.trackingReminder(false)
Check(not trackingNotice.shown, "tracking reminder ignored its settings toggle")
-- Buff families accept higher ranks, buffs from others, and any mage armor.
local playerClass = "MAGE"
local learnedNames = {}
local spellNames = {
    [1459] = "Arcane Intellect", [23028] = "Arcane Brilliance", [168] = "Frost Armor",
    [7302] = "Ice Armor", [6117] = "Mage Armor", [30482] = "Molten Armor",
    [1243] = "Power Word: Fortitude", [21562] = "Prayer of Fortitude",
}
local foodSpellName = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) return spellNames[id] or foodSpellName(id) end
C_Spell.GetSpellTexture = function() return 136116 end
C_SpellBook = {
    IsSpellKnown = function() return false end,
    FindSpellBookSlotForSpell = function(name) if learnedNames[name] then return 1 end end,
}
function UnitClass() return playerClass, playerClass end
auras = {}
Load("ClassBuffReminder.lua")
features.classBuffReminder(true); Flush()
local function ClassNotice()
    for _, frame in ipairs(frames) do if frame.name == "JmoSuiteClassBuffReminder" then return frame end end
end
Check(not ClassNotice(), "class reminder requested spells the character has not learned")
learnedNames = {["Arcane Intellect"] = true, ["Frost Armor"] = true}
Event("SPELLS_CHANGED")
local classNotice = ClassNotice()
Check(classNotice and classNotice.shown and RegionText(classNotice, 2) == "Intellect\nMage armor (any)",
    "mage's learned higher-rank spell families were not discovered")
local castBuff
for _, frame in ipairs(frames) do if frame.name == "JmoSuiteClassBuffCastButton" then castBuff=frame end end
Check(castBuff and castBuff.protected and castBuff.attributes.type1 == "spell" and
    castBuff.attributes.unit == "player" and castBuff.attributes.spell1 == "Arcane Intellect",
    "class action must cast a known rankless spell on the player")
auras = {{name = "Arcane Brilliance", spellId = 23028}, {name = "Ice Armor", spellId = 7301}}
Event("UNIT_AURA", "player")
Check(not classNotice.shown, "equivalent group intellect or higher-rank armor was rejected")
for _, armor in ipairs({"Frost Armor", "Ice Armor", "Mage Armor", "Molten Armor"}) do
    auras = {{name = "Arcane Intellect", spellId = 1461}, {name = armor}}
    Event("UNIT_AURA", "player")
    Check(not classNotice.shown, "any-armor reminder rejected " .. armor)
end
auras = {{name = "Arcane Intellect"}}; Event("UNIT_AURA", "player")
Check(classNotice.shown and RegionText(classNotice, 2) == "Mage armor (any)", "missing armor not identified")
Check(castBuff.attributes.spell1 == "Frost Armor", "class action did not advance after Intellect arrived")
learnedNames["Ice Armor"]=true
JmoSuiteCharDB.classBuffChoices[168]=nil
Event("SPELLS_CHANGED")
Check(castBuff.attributes.spell1 == "Ice Armor", "armor choice ignored a later learned variant")
auras={{name="Arcane Intellect"},{name="Frost Armor"}}; Event("UNIT_AURA","player")
auras={{name="Arcane Intellect"}}; Event("UNIT_AURA","player")
Check(castBuff.attributes.spell1=="Frost Armor", "armor reminder forgot the player's last active choice")
-- A higher rank may be learned even when both base-ID and name lookups fail.
local previousAliases, previousKnown = Suite.IndicatorSpellAliases, C_SpellBook.IsSpellKnown
Suite.IndicatorSpellAliases = {[168]={168,7300,7301}}
spellNames[7301]="Frost Armor"
learnedNames={}
C_SpellBook.IsSpellKnown=function(id) return id==7301 end
auras={{name="Frost Armor",spellId=7301}}; Event("SPELLS_CHANGED")
Event("UNIT_AURA","player")
Check(not classNotice.shown,"learned rank armor was treated as missing while active")
auras={}; Event("UNIT_AURA","player")
Check(classNotice.shown and RegionText(classNotice,2)=="Mage armor (any)" and
    castBuff.attributes.spell1=="Frost Armor","removing higher-rank Frost Armor did not show its recast reminder")
auras={{name="Frost Armor",spellId=7301}}; Event("UNIT_AURA","player")
Check(not classNotice.shown,"reapplying Frost Armor did not clear its reminder")
Suite.IndicatorSpellAliases, C_SpellBook.IsSpellKnown = previousAliases, previousKnown
learnedNames={["Arcane Intellect"]=true,["Frost Armor"]=true}
Event("SPELLS_CHANGED")
auras = {{name = secret}}; Event("UNIT_AURA", "player")
Check(not classNotice.shown, "class reminder inspected a restricted buff name")
auras = {}; combat = true; Event("PLAYER_REGEN_DISABLED")
Check(not classNotice.shown, "class reminder shown in combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(classNotice.shown, "class reminder did not return after combat")
dead = true; Event("PLAYER_DEAD")
Check(not classNotice.shown, "class reminder shown while dead")
dead = false; Event("PLAYER_ALIVE")
Check(classNotice.shown, "class reminder did not return after revival")
playerClass = "PRIEST"; learnedNames = {["Power Word: Fortitude"] = true}
Event("PLAYER_ENTERING_WORLD")
Check(classNotice.shown and RegionText(classNotice, 2) == "Fortitude", "class change retained mage reminders")
Check(castBuff.attributes.spell1 == "Power Word: Fortitude", "class action retained an unlearned spell after class change")
auras = {{name = "Prayer of Fortitude"}}; Event("UNIT_AURA", "player")
Check(not classNotice.shown, "prayer buff did not satisfy Fortitude")
auras = {}; Event("UNIT_AURA", "player"); features.classBuffReminder(false)
Check(not classNotice.shown, "class reminder ignored its settings toggle")

-- Mage travel warnings require learned spells and zero carried runes.
local previousClass, previousLearnedNames = playerClass, learnedNames
local reagentCounts, reagentReads = {[17031] = 0, [17032] = 0}, 0
C_Item.GetItemCount = function(id, bank, uses, reagentBank, accountBank)
    Check(not combat, "mage reminder read inventory in combat")
    Check(bank == false and uses == false and reagentBank == false and accountBank == false,
        "mage reagent reminder counted bank stock")
    reagentReads = reagentReads + 1
    return reagentCounts[id]
end
spellNames[3561], spellNames[10059] = "Localized Teleport", "Localized Portal"
playerClass = "WARRIOR"; learnedNames = {}; auras = {}
Load("MageReagentReminder.lua")
features.mageReagentReminder(true); Flush()
local function MageNotice()
    for _, frame in ipairs(frames) do if frame.name == "JmoSuiteMageReagentReminder" then return frame end end
end
Check(not MageNotice() and reagentReads == 0, "mage warning inspected reagents for another class")
playerClass = "MAGE"; Event("SPELLS_CHANGED")
Check(not MageNotice() and reagentReads == 0, "untrained mage got a reagent warning")
learnedNames = {["Localized Teleport"] = true}; Event("SPELLS_CHANGED")
local mageNotice = MageNotice()
Check(mageNotice and mageNotice.shown and RegionText(mageNotice, 2) == "Rune of Teleportation",
    "teleport-only mage was asked for portal runes")
learnedNames["Localized Portal"] = true; Event("SPELLS_CHANGED")
Check(RegionText(mageNotice, 2) == "Rune of Teleportation\nRune of Portals", "both missing runes were not listed")
reagentCounts[17031] = 1; Event("BAG_UPDATE_DELAYED")
Check(mageNotice.shown and RegionText(mageNotice, 2) == "Rune of Portals", "one teleport rune did not clear its warning")
reagentCounts[17032] = 1; Event("BAG_UPDATE_DELAYED")
Check(not mageNotice.shown, "restocking both runes left a warning")
reagentCounts[17031] = 0; Event("BAG_UPDATE_DELAYED")
Check(mageNotice.shown, "using the last teleport rune did not restore warning")
reagentCounts[17031] = secret; Event("BAG_UPDATE_DELAYED")
Check(not mageNotice.shown, "mage reminder compared a secret item count")
reagentCounts[17031] = 0; Event("BAG_UPDATE_DELAYED")
auras = {{name = "Localized Reagent Economy", spellId = 1262638}}; Event("UNIT_AURA", "player")
Check(not mageNotice.shown, "active no-reagent-cost aura did not suppress warning")
auras = {}; Event("UNIT_AURA", "player")
Check(mageNotice.shown, "warning failed to return when reagent exemption ended")
combat = true; local readsBeforeCombat = reagentReads; Event("PLAYER_REGEN_DISABLED"); Event("BAG_UPDATE_DELAYED")
Check(not mageNotice.shown and reagentReads == readsBeforeCombat, "mage reminder remained active in combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(mageNotice.shown, "mage warning did not return after combat")
dead = true; Event("PLAYER_DEAD")
Check(not mageNotice.shown, "mage warning shown while dead")
dead = false; Event("PLAYER_ALIVE")
Check(mageNotice.shown, "mage warning did not return after revival")
features.mageReagentReminder(false)
Check(not mageNotice.shown, "mage reagent warning ignored its toggle")
playerClass, learnedNames = previousClass, previousLearnedNames
print("PASS: mage learned-spell gating, independent rune stock, carried-only counts, secret counts, reagent exemption, combat/death and toggle.")
-- Camp Benefits reminders are gated by being inside a rest area now.
local resting = false
function IsResting() return resting end
auras = {}; dead = false; combat = false
Load("CampReminder.lua")
features.campReminder(true); Flush()
local function CampNotice()
    for _, frame in ipairs(frames) do if frame.name == "JmoSuiteCampReminder" then return frame end end
end
Check(not CampNotice(), "camp reminder shown outside a rested area")
resting = true; Event("PLAYER_UPDATE_RESTING")
local campNotice = CampNotice()
Check(campNotice and campNotice.shown, "missing Camp Benefits not detected in a rested area")
auras = {{name = "Camp Benefits", spellId = 1229741}}; Event("UNIT_AURA", "player")
Check(not campNotice.shown, "camp reminder ignored existing benefits")
auras = {{name = "Localized camp buff", spellId = 1229741}}; Event("UNIT_AURA", "player")
Check(not campNotice.shown, "camp benefits spell ID was not recognized")
auras = {{name = "Boosted Rest", spellId = 1229451}}; Event("UNIT_AURA", "player")
Check(not campNotice.shown, "Boosted Rest did not suppress the camp reminder")
auras = {}; debuffs = {{name = "Localized Boosted Rest", spellId = 1229451}}; Event("UNIT_AURA", "player")
Check(not campNotice.shown, "Boosted Rest in the debuff list was not recognized by spell ID")
debuffs = {}; Event("UNIT_AURA", "player")
Check(campNotice.shown, "camp reminder did not return after Boosted Rest expired")
debuffs = {{name = "Unrelated debuff", spellId = 99999}}; Event("UNIT_AURA", "player")
Check(campNotice.shown, "an unrelated debuff suppressed the camp reminder")
debuffs = {secret}; Event("UNIT_AURA", "player")
Check(not campNotice.shown, "camp reminder used restricted debuff data")
debuffs = {}; Event("UNIT_AURA", "player")
resting = false; Event("PLAYER_UPDATE_RESTING")
Check(not campNotice.shown, "camp reminder did not disappear on leaving a rested area")
resting = secret; Event("PLAYER_UPDATE_RESTING")
Check(not campNotice.shown, "camp reminder used restricted resting status")
resting = true; auras = {{name = secret}}; Event("UNIT_AURA", "player")
Check(not campNotice.shown, "camp reminder used a restricted aura name")
auras = {}; dead = true; Event("PLAYER_DEAD")
Check(not campNotice.shown, "camp reminder shown while dead")
dead = false; Event("PLAYER_ALIVE")
Check(campNotice.shown, "camp reminder did not return after revival")
combat = true; Event("PLAYER_REGEN_DISABLED")
Check(not campNotice.shown, "camp reminder remained visible in combat")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(campNotice.shown, "camp reminder did not return after combat")
features.campReminder(false)
Check(not campNotice.shown, "camp reminder ignored its settings toggle")
-- Progress uses real aura deadlines, never guesses that the final buff has landed.
local function Progress(label)
    for _, frame in ipairs(frames) do
        if frame.kind == "StatusBar" and frame.parent and frame.regions[2] and
            frame.regions[2].text:find(label, 1, true) then return frame.parent, frame end
    end
end
progressClock = 1009
features.campReminder(true); Flush()
auras = {{name = "Localized welcoming fire", spellId = 1289723, duration = 60, expirationTime = 1050}}
Event("UNIT_AURA", "player")
local campProgress, campBar = Progress("Camp Benefits in 41s")
Check(campProgress and campProgress.shown and not campNotice.shown, "camp countdown ignored the localized aura or overlapped reminder")
Check(campProgress.parent == UIParent and campProgress.point[1] == "TOP" and
    campProgress.point[2] == UIParent, "active camp progress was placed inside the reminder window")
campProgress.scripts.OnDragStart(campProgress)
Check(campProgress.moving, "camp progress could not be dragged")
campProgress:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 123, -234)
campProgress.scripts.OnDragStop(campProgress)
Check(not campProgress.moving and JmoSuiteCharDB.windowPositions["buffProgress:campReminder"].x == 123,
    "camp progress position was not saved")
local restoredProgress = CreateFrame("Frame", nil, UIParent)
Suite.MakeWindowDraggable(restoredProgress, "buffProgress:campReminder")
Check(restoredProgress.point[1] == "TOPLEFT" and restoredProgress.point[4] == 123 and
    restoredProgress.point[5] == -234, "recreated window lost its saved position")
local characterWindows = JmoSuiteCharDB
JmoSuiteCharDB = {}
local anotherCharacter = CreateFrame("Frame", nil, UIParent)
anotherCharacter:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Suite.MakeWindowDraggable(anotherCharacter, "buffProgress:campReminder")
Check(anotherCharacter.point[1] == "CENTER", "another character inherited a window position")
JmoSuiteCharDB = characterWindows
combat = true
restoredProgress.scripts.OnDragStart(restoredProgress)
Check(not restoredProgress.moving, "window started dragging in combat")
combat = false
restoredProgress.scripts.OnDragStart(restoredProgress)
combat = true
local beforeDragWrites = writes
restoredProgress.scripts.OnHide(restoredProgress)
Check(writes == beforeDragWrites, "hiding a dragging window caused combat writes")
combat = false; Event("PLAYER_REGEN_ENABLED")
Check(not restoredProgress.moving and not restoredProgress.jmoWindowDragging,
    "combat-interrupted drag did not stop")
restoredProgress.scripts.OnDragStart(restoredProgress)
restoredProgress.scripts.OnHide(restoredProgress)
Check(not restoredProgress.moving, "closing a window left it dragging")
Check(not restoredProgress.scripts.OnUpdate, "window dragging added polling")
auras = {}; Event("UNIT_AURA", "player")
Check(not campProgress.shown, "interrupted camp countdown remained visible")
auras = {{name = "Welcoming Campfire", spellId = 1229739, duration = 60, expirationTime = 1069}}; Event("UNIT_AURA", "player")
combat = true; Event("PLAYER_REGEN_DISABLED")
Check(not campProgress.shown and not campProgress.scripts.OnUpdate, "combat left progress ticking")
combat = false; progressClock = 1019; Event("PLAYER_REGEN_ENABLED")
Check(campProgress.shown and campBar.regions[2].text == "Camp Benefits in 50s", "combat end restarted the camp timer")
auras = {{name = "Camp Benefits", spellId = 1229741}}; Event("UNIT_AURA", "player")
Check(campProgress.shown and campBar.regions[2].text == "Ready!", "camp buff did not confirm completion")
features.campReminder(false)
Check(not campProgress.shown and not campProgress.scripts.OnUpdate, "disabled progress kept ticking")
auras = {}; inventory = {1003}
print("PASS: campfire aura countdown, interruption, confirmed completion, localization and combat resume.")
-- Clicking an actual reminder button pauses all four aura/tracking/food modules.
local reminderClock, wake = 100000, nil
function GetServerTime() return reminderClock end
C_Timer.NewTimer = function(delay, callback)
    local timer = {delay = delay, callback = callback}
    function timer:Cancel() self.cancelled = true end
    wake = timer
    return timer
end
inventory, auras, debuffs, dead, resting = {1003}, {}, {}, false, true
tracking = {{spellID = 2580, name = "Find Minerals", active = false}}
features.foodReminder(true); features.classBuffReminder(true); features.trackingReminder(true); features.campReminder(true)
Flush()
Check(notice.shown and classNotice.shown and trackingNotice.shown and campNotice.shown, "snooze fixtures were not visible")
for _, child in ipairs(notice.children) do Check(child.text ~= "Snooze all 5m", "food reminder retained a duplicate snooze button") end
Suite.SnoozeReminders(); Flush()
Check(wake and wake.delay == 300 and not notice.shown and not classNotice.shown and not trackingNotice.shown and not campNotice.shown,
    "snooze button did not pause all reminders")
local previousAuraReads = metrics.auraReads
Event("UNIT_AURA", "player"); Event("BAG_UPDATE_DELAYED"); Event("PLAYER_UPDATE_RESTING")
Check(metrics.auraReads == previousAuraReads, "snoozed reminders continued scanning player auras")
-- Conditions can change while paused; expiration must recheck before showing.
inventory, auras, resting = {}, {{name = "Prayer of Fortitude"}}, false
tracking[1].active = true
reminderClock = reminderClock + 300; wake.callback(); Flush()
Check(not notice.shown and not classNotice.shown and not trackingNotice.shown and not campNotice.shown,
    "snooze expiry blindly showed reminders whose requirements were satisfied")
inventory, auras, resting = {1003}, {}, true
tracking[1].active = false
Event("PLAYER_ENTERING_WORLD")
Check(notice.shown and classNotice.shown and trackingNotice.shown and campNotice.shown)
SlashCmdList.JMOSUITE("snooze"); Flush()
Check(not notice.shown and not classNotice.shown and not trackingNotice.shown and not campNotice.shown)
SlashCmdList.JMOSUITE("resume"); Flush()
Check(wake.cancelled and notice.shown and classNotice.shown and trackingNotice.shown and campNotice.shown,
    "resume command did not recheck reminders immediately")
features.foodReminder(false); features.classBuffReminder(false); features.trackingReminder(false); features.campReminder(false)
Flush()
if benchmark then
    CharacterFrame = Object("Frame", nil, true)
    for i = 1, 40 do
        local child = Object("Frame", CharacterFrame, true)
        for j = 1, 10 do
            local texture = Object("Texture", child, true)
            texture.name = "BenchmarkBorder" .. i .. "_" .. j
            child.regions[#child.regions + 1] = texture
        end
    end
    plates = {}
    for i = 1, 50 do
        local plate = Object("Frame", nil, true)
        plate.namePlateUnitToken = "nameplate" .. i
        plate.UnitFrame = Object("Frame", plate, true)
        plates[i] = plate
    end
    function IsInGroup() return false end
    function IsInRaid() return false end
    function UnitIsPlayer() metrics.unitReads = metrics.unitReads + 1; return false end
    function UnitIsFriend() metrics.unitReads = metrics.unitReads + 1; return false end
    function UnitIsUnit() metrics.unitReads = metrics.unitReads + 1; return false end
    Load("PartyTargets.lua")
    playerClass = "MAGE"; learnedNames = {["Arcane Intellect"] = true, ["Frost Armor"] = true}
    inventory = {1003}; auras = {{name = "Arcane Intellect"}, {name = "Frost Armor"}, {name = "Well Fed"}}
    resting = true
    features.darkTheme(true); features.partyTargets(true); features.partyClassIcons(true)
    features.foodReminder(true); features.classBuffReminder(true); features.campReminder(true)
    features.trackingReminder(true); features.squareMinimap(true); features.healthEdge(true)
    Flush()
    local function ResetMetrics()
        for key in pairs(metrics) do metrics[key] = 0 end
        writes = 0
    end
    local function Report(label)
        print(string.format("BENCH %s: walks=%d auraReads=%d plateLists=%d unitReads=%d ticks=%d writes=%d",
            label, metrics.walks, metrics.auraReads, metrics.plateLists, metrics.unitReads, metrics.ticks, writes))
    end
    ResetMetrics()
    for second = 1, 60 do
        for _, ticker in ipairs(tickers) do
            if ticker.active then
                for i = 1, math.floor(1 / ticker.interval + 0.001) do
                    if ticker.active then metrics.ticks = metrics.ticks + 1; ticker.callback(); Flush() end
                end
            end
        end
    end
    Report("solo-60s")
    if Suite.GetPlayerBuffs then
        Check(metrics.ticks == 0 and metrics.unitReads == 0 and metrics.auraReads == 0 and writes == 0,
            "solo idle work regressed")
    end
    ResetMetrics()
    for i = 1, 50 do ShowUIPanel(CharacterFrame); Flush() end
    Report("same-window-50-opens")
    if Suite.GetPlayerBuffs then Check(writes == 0 and metrics.plateLists == 0, "unchanged window caused redundant work") end
    ResetMetrics()
    for i = 1, 100 do Event("UNIT_AURA", "player") end
    Report("100-buff-events")
    -- One shared helpful snapshot plus one targeted Boosted Rest lookup per event.
    if Suite.GetPlayerBuffs then Check(metrics.auraReads <= 500 and writes == 0, "shared aura cache or reminder UI diffing regressed") end
    ResetMetrics()
    for i = 1, 50 do Event("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
    Report("50-nameplate-additions")
    if Suite.GetPlayerBuffs then Check(metrics.plateLists == 0, "a nameplate addition caused a full plate rescan") end

    -- Both party features stay functional without continuously redrawing plates.
    local grouped, targetGUID = true, "enemy-1"
    local restrictedTarget, pointingElsewhere = false, false
    function IsInGroup() return grouped end
    function IsInRaid() return false end
    function UnitGUID(unit)
        metrics.unitReads = metrics.unitReads + 1
        if unit == "party1target" and restrictedTarget then return secret end
        if unit == "party1target" or unit == "enemyA" then return targetGUID end
        return unit and ("guid-" .. unit)
    end
    function UnitCanAttack(_, unit) return unit == "party1target" and targetGUID ~= nil end
    function UnitIsPlayer(unit) metrics.unitReads = metrics.unitReads + 1; return unit == "friendA" end
    function UnitIsFriend(_, unit) metrics.unitReads = metrics.unitReads + 1; return unit == "friendA" end
    function UnitIsUnit(a, b)
        if a == "enemyA" and b == "party1target" then return not pointingElsewhere end
        return a == b
    end
    function UnitInParty(unit) return unit == "friendA" end
    function UnitClassBase() return "MAGE" end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.6, b = 1}}
    CLASS_ICON_TCOORDS = {MAGE = {0, 1, 0, 1}}
    local enemy = Object("Frame", nil, true)
    enemy.namePlateUnitToken = "enemyA"
    enemy.UnitFrame = Object("Frame", enemy, true)
    enemy.UnitFrame.healthBar = Object("Frame", enemy.UnitFrame, true)
    local friend = Object("Frame", nil, true)
    friend.namePlateUnitToken = "friendA"
    friend.UnitFrame = Object("Frame", friend, true)
    friend.UnitFrame.healthBar = Object("Frame", friend.UnitFrame, true)
    plates = {enemy, friend}
    features.partyTargets(true); features.partyClassIcons(true); Flush()
    Event("GROUP_ROSTER_UPDATE")
    local arrow = enemy.UnitFrame.healthBar.regions[1]
    local classIcon = friend.regions[1]
    Check(arrow and arrow.shown, "party target arrow did not appear")
    Check(classIcon and classIcon.shown, "party class icon did not appear")
    ResetMetrics()
    for second = 1, 10 do
        for _, ticker in ipairs(tickers) do
            if ticker.active then
                for i = 1, math.floor(1 / ticker.interval + 0.001) do
                    if ticker.active then metrics.ticks = metrics.ticks + 1; ticker.callback(); Flush() end
                end
            end
        end
    end
    Report("unchanged-party-10s")
    if Suite.GetPlayerBuffs then Check(metrics.plateLists == 0 and writes == 0, "unchanged party targets were rescanned/redrawn") end
    restrictedTarget = true; Event("UNIT_TARGET", "party1")
    Check(arrow.shown, "restricted-GUID fallback did not find the party target")
    pointingElsewhere = true
    for _, ticker in ipairs(tickers) do if ticker.active then ticker.callback(); Flush() end end
    Check(not arrow.shown, "restricted-GUID remote target change was not detected")
    restrictedTarget, pointingElsewhere = false, false
    Event("UNIT_TARGET", "party1")
    targetGUID = nil; Event("UNIT_TARGET", "party1")
    if Suite.GetPlayerBuffs then Check(not arrow.shown, "party target clear did not hide the arrow") end
    grouped = false; Event("GROUP_ROSTER_UPDATE")
    features.partyClassIcons(false); features.partyTargets(false)
    Check(not classIcon.shown, "disabling party icons did not hide them")
    features.foodReminder(false); features.classBuffReminder(false); features.campReminder(false)
    features.trackingReminder(false); features.darkTheme(false)
    features.healthEdge(false); features.squareMinimap(false)
    Flush()
    ResetMetrics()
    for i = 1, 100 do Event("UNIT_AURA", "player") end
    Report("disabled-reminders-100-buff-events")
    Check(metrics.auraReads == 0 and writes == 0, "disabled reminders continued processing buffs")
end
Check(foreignScriptAttempts == 0, "suite modified forbidden Blizzard script bindings")
print("PASS: security guards, gossip contrast/restoration, deferred health-edge setup/removal,")
print("      opacity and border hooks, CVar deferral, minimap/settings deferral, food reminder.")
