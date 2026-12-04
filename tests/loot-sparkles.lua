local directory = ...
local features, frames, writes = {}, {}, {}
local Suite = {RegisterFeature=function(key,_,_,callback) features[key]=callback end}
local combat, exists, object, cursor, hidden, near = false, false, true, "Interface\\Cursor\\GatherHerbs", false, false
local values={outlineModeShowLootEffectWhenDisabled="0",SoftTargetInteract="3",SoftTargetInteractRange="60",
    SoftTargetInteractArc="2",SoftTargetInteractOnlyInRange="0",SoftTargetIconGameObject="1",SoftTargetNameplateInteract="1"}
local original={SoftTargetInteract="0",SoftTargetInteractRange="10",SoftTargetInteractArc="0",
    SoftTargetInteractOnlyInRange="1",SoftTargetIconGameObject="0",SoftTargetNameplateInteract="0"}
JmoSuiteDB={sparkleCVars={}}
for key,value in pairs(original) do JmoSuiteDB.sparkleCVars[key]={original=value,applied=values[key]} end
-- Keep a later player/other-addon change during migration.
values.SoftTargetInteractRange="25"; original.SoftTargetInteractRange="25"
function InCombatLockdown() return combat end
function issecretvalue(v) return v=="secret" end
function UnitExists() assert(not combat); return exists end
function UnitIsGameObject() return object end
function UnitPosition() error("sparkles must not cycle targeting based on player movement") end
function UnitIsInInteractRange() return near end
function GetFileIDFromPath(path) return path=="Interface\\Cursor\\GatherHerbs" and 100 or 0 end
local plate={IsForbidden=function() return false end}
C_NamePlate={GetNamePlateForUnit=function() assert(not combat); return not hidden and plate or nil end}
local probes=0
local function Texture()
    return {Hide=function() end,SetTexture=function() end,SetBlendMode=function() end,GetTexture=function() return cursor end,
        GetAtlas=function() end,SetPoint=function() end,ClearAllPoints=function() end,SetSize=function() end,
        SetVertexColor=function(self,r,g,b) self.color={r,g,b} end,SetAlpha=function() end}
end
UIParent={CreateTexture=Texture}
function SetUnitCursorTexture() assert(not combat); probes=probes+1; return true end
function CreateFrame(_,name)
    local f={scripts={}}
    function f:SetScript(k,v) self.scripts[k]=v end
    function f:RegisterEvent() end
    function f:Hide() self.shown=false end
    function f:Show() self.shown=true end
    function f:SetPoint(_,anchor) self.anchor=anchor end
    for _,m in ipairs({"SetSize","SetFrameStrata","EnableMouse","SetIgnoreParentAlpha","ClearAllPoints"}) do f[m]=function() end end
    f.CreateTexture=Texture
    frames[#frames+1]=f; if name then _G[name]=f end; return f
end
C_CVar={GetCVar=function(k) return values[k] end,SetCVar=function(k,v)
    assert(not combat,"sparkles wrote settings in combat")
    writes[#writes+1]={k,v}; values[k]=v
end}
assert(loadfile(directory.."/LootSparkles.lua"))("JmoSuite",Suite)
features.questSparkles(true); features.herbSparkles(true); features.oreSparkles(true)
assert(values.outlineModeShowLootEffectWhenDisabled=="1")
for k,v in pairs(original) do assert(values[k]==v,"legacy interaction setting not restored: "..k) end
assert(not JmoSuiteGatheringSparkle,"glints invented a node without an existing native target")
local function Event(e,arg) frames[1].scripts.OnEvent(frames[1],e,arg) end
local function Tick() frames[1].scripts.OnUpdate(frames[1],.2) end
local before=#writes
exists=true; Event("PLAYER_SOFT_INTERACT_CHANGED")
local effect=assert(JmoSuiteGatheringSparkle)
assert(effect.shown and effect.anchor==plate and effect.stars[1].color[2]==1)
cursor=100; Tick(); assert(effect.shown,"numeric cursor identity was not recognized")
cursor="Cursor_Crosshair_Mine_64"; near=true; Tick()
assert(effect.shown and effect.stars[1].color[1]==1 and effect.brightness==1)
cursor="Interface\\Cursor\\UnableGatherHerbs"; Tick(); assert(effect.stars[1].color[1]==.6)
-- Repeated guards/plaques/nearby-unit events cannot write interaction CVars.
for i=1,100 do
    object=false; Event("PLAYER_SOFT_INTERACT_CHANGED"); Tick(); assert(not effect.shown)
    object=true; cursor="Interface\\Cursor\\Interact"; Event("PLAYER_SOFT_INTERACT_CHANGED"); Tick(); assert(not effect.shown)
end
assert(#writes==before,"walking around NPCs/plaques cycled interaction settings")
cursor="Interface\\Cursor\\GatherHerbs"; hidden=true; Tick()
assert(not effect.shown and #writes==before,"missing node anchor caused forced nameplates")
hidden=false; Tick(); assert(effect.shown)
object="secret"; Tick(); assert(not effect.shown)
object=true; cursor="secret"; Tick(); assert(not effect.shown)
cursor="Interface\\Cursor\\GatherHerbs"; Tick(); local oldProbes=probes
combat=true; Event("PLAYER_REGEN_DISABLED"); Tick()
assert(not effect.shown and probes==oldProbes and #writes==before,"combat changed targeting or read restricted targets")
combat=false; Event("PLAYER_REGEN_ENABLED"); assert(effect.shown and #writes==before)
features.herbSparkles(false); features.oreSparkles(false)
assert(frames[1].scripts.OnUpdate==nil and not effect.shown,"disabled glints kept polling")
features.questSparkles(false); assert(values.outlineModeShowLootEffectWhenDisabled=="0")
for k,v in pairs(original) do assert(values[k]==v,"glints modified native interaction preference: "..k) end
-- A reload in combat must defer restoring a legacy forced setting.
JmoSuiteDB.sparkleCVars.SoftTargetInteract={original="0",applied="3"}; values.SoftTargetInteract="3"
combat=true; before=#writes; features.herbSparkles(true); assert(#writes==before)
combat=false; Event("PLAYER_REGEN_ENABLED"); assert(values.SoftTargetInteract=="0")
before=#writes; for i=1,50 do Tick() end; assert(#writes==before)
print("PASS: passive node glints, legacy CVar cleanup, later preferences preserved, zero targeting writes for guards/plaques/movement, native-only anchors and combat deferral.")
