local directory = ...
local Suite, frames, native, root, toggle = {}, {}, nil, nil, nil
local combat, dead, class, learned, failLoad = false, false, "WARRIOR", true, true
local present, binds = nil, 0
JmoSuiteCharDB={}
local secret={}
function issecretvalue(v) return v==secret end
function InCombatLockdown() return combat end
function UnitIsDeadOrGhost() return dead end
function UnitClassBase() assert(not combat); return class end
C_Spell={GetSpellTexture=function() assert(not combat); return 132333 end}
C_SpellBook={IsSpellKnown=function() assert(not combat); return false end,
    FindSpellBookSlotForSpell=function() assert(not combat); return learned and 8 or nil end}
Suite.GetSpellName=function() assert(not combat); return "Localized Battle Shout" end
Suite.IndicatorSpellAliases={[6673]={6673,5242,11551}}
Suite.RegisterFeature=function(key,_,_,fn) assert(key=="battleShoutAlert"); toggle=fn end
Suite.StyleIcon=function() end; Suite.AccentText=function() end; Suite.StylePrimaryButton=function() end
-- Any addon aura read is a failure, including supposedly convenient OOC readers.
C_UnitAuras=setmetatable({}, {__index=function() return function() error("Battle Shout indicator read an aura") end end})
Suite.GetPlayerBuffs=function() error("Battle Shout indicator used a raw aura snapshot") end
AnchorUtil={FlowLayoutAxis={Horizontal=0},FlowDirection={Right=0,Down=1}}
C_AddOns={LoadAddOn=function(name) assert(not combat and name=="Blizzard_AuraContainer"); return not failLoad end}
local function EngineLayout()
    if not native or not native.spec then return end
    native.engineWidth=(native.enabled~=false and native.unit and present and native.spec.candidateFilters.includeSpellIDs[present]) and native.spec.layout.elementWidth or 1
end
local function Guard(f)
    assert(not f.frozen,"addon touched native-owned/restricted display after initialization")
end
local function Widget(kind,name,parent,template)
    assert(not combat,"combat created indicator widgets")
    local f={kind=kind,name=name,parent=parent,template=template,scripts={},events={},shown=true,points={}}
    frames[#frames+1]=f
    function f:SetSize(w,h) Guard(self); self.width,self.height=w,h end
    function f:SetPoint(...) Guard(self); self.points[#self.points+1]={...} end
    function f:SetAllPoints(p) Guard(self); self.anchor=p end
    function f:ClearAllPoints() Guard(self); self.points={} end
    function f:GetPoint() Guard(self); return table.unpack(self.points[1]) end
    function f:SetScript(k,v) Guard(self); assert(k~="OnUpdate" and k~="OnShow" and k~="OnHide","indicator hooked a live visibility/size update"); self.scripts[k]=v end
    function f:RegisterEvent(e) self.events[e]=true end
    function f:UnregisterAllEvents() self.events={} end
    function f:Show() Guard(self); self.shown=true end
    function f:Hide() Guard(self); self.shown=false end
    function f:IsShown() Guard(self); return self.shown end
    function f:GetWidth() error("indicator measured native aura layout") end
    function f:GetHeight() error("indicator measured native aura layout") end
    function f:GetChildren() error("indicator inspected native aura children") end
    function f:SetText(t) Guard(self); self.text=t end
    function f:CreateTexture() Guard(self); return Widget("Texture",nil,self) end
    function f:CreateFontString() Guard(self); return Widget("FontString",nil,self) end
    function f:CreateAnimationGroup()
        Guard(self)
        local g={SetLooping=function() end,Play=function() end,CreateAnimation=function()
            return {SetFromAlpha=function() end,SetToAlpha=function() end,SetDuration=function() end}
        end}; return g
    end
    for _,m in ipairs({"SetFrameStrata","SetIgnoreParentAlpha","SetClampedToScreen","SetMovable","EnableMouse","RegisterForDrag",
        "StartMoving","StopMovingOrSizing","SetTexture","SetBlendMode","SetVertexColor","SetAlpha","SetMouseClickEnabled",
        "EnableMouseMotion","SetFlowLayoutAxis","SetFlowLayoutGrowthDirection","SetFlowLayoutAnchorPoint","SetClipsChildren"}) do
        f[m]=function(self) Guard(self) end
    end
    if kind=="AuraContainer" then
        native=f
        function f:AddAuraGroup(key,filter,spec)
            assert(not combat and key=="battleShout" and filter=="HELPFUL" and spec.maxFrameCount==1)
            assert(spec.candidateFilters.includeSpellIDs[6673] and spec.candidateFilters.includeSpellIDs[5242] and
                spec.candidateFilters.isFromPlayerOrPlayerPet==nil,"rank/other-caster matching was narrowed incorrectly")
            self.spec=spec
            local button=Widget("Button",nil,self)
            spec.initializeFrame(button); button.frozen=true
        end
        function f:SetUnit(unit) assert(not combat and type(unit)=="string"); binds=binds+1; self.unit=unit; EngineLayout() end
        function f:SetEnabled(value) assert(not combat and type(value)=="boolean"); self.enabled=value; EngineLayout() end
    end
    if name=="JmoSuiteBattleShoutAlert" then root=f end
    return f
end
CreateFrame=Widget
UIParent=Widget("Frame")
Suite.CreateButton=function(name,parent) return Widget("Button",name,parent) end
local function Event(e)
    for _,f in ipairs(frames) do if f.events[e] then f.scripts.OnEvent(f,e) end end
end
local function Rendered()
    -- Test compositor only: addon code is forbidden from reading this geometry.
    return root and root.shown and math.max(0,root.width-(native.engineWidth-1))>0
end
assert(loadfile(directory.."/BattleShoutAlert.lua"))("JmoSuite",Suite)
toggle(true); assert(not root,"unavailable native engine was replaced with guessed aura logic")
failLoad=false; Event("PLAYER_ENTERING_WORLD")
assert(root and not root.shown and native.unit=="player")
local mask
for _,f in ipairs(frames) do
    if f.template=="DisableUntrustedLayoutScriptsTemplate" and f.points[1] then mask=f end
end
assert(mask and mask.points[1][2]==native and mask.points[1][3]=="TOPRIGHT" and mask.points[1][4]==-1)
assert(mask.points[2][2]==root and native.spec.layout.elementWidth==root.width+1,
    "native clipping geometry does not invert present/absent display")
native.frozen=true; mask.frozen=true
combat=true; Event("PLAYER_REGEN_DISABLED"); assert(Rendered(),"missing shout did not render in combat")
present=5242; EngineLayout(); assert(not Rendered(),"higher-rank/other-warrior shout did not clear the warning")
present=nil; EngineLayout(); assert(Rendered(),"buff removal required addon aura processing")
dead=true; Event("PLAYER_DEAD"); assert(not Rendered())
dead=false; Event("PLAYER_ALIVE"); assert(Rendered())
local oldBinds=binds; toggle(false); assert(not Rendered() and binds==oldBinds,"disable rebound native data in combat")
combat=false; Event("PLAYER_REGEN_ENABLED"); assert(native.unit=="player" and native.enabled==false)
toggle(true); Suite.OpenBattleShoutEditor(); assert(root.shown)
root:ClearAllPoints(); root:SetPoint("CENTER",UIParent,"CENTER",120,-50)
root.scripts.OnDragStop()
assert(JmoSuiteCharDB.battleShoutPosition.x==120 and not root.shown,"preview move failed to save/finish")
class="MAGE"; Event("SPELLS_CHANGED"); assert(not root.shown and native.enabled==false)
class="WARRIOR"; learned=false; Event("SPELLS_CHANGED"); combat=true; Event("PLAYER_REGEN_DISABLED")
assert(not Rendered(),"untrained warrior received the warning")
combat=false; learned=true; Event("PLAYER_REGEN_ENABLED")
combat=true; Event("PLAYER_REGEN_DISABLED"); present=6673; EngineLayout(); assert(not Rendered())
for _,f in ipairs(frames) do assert(not f.events.UNIT_AURA and not f.scripts.OnUpdate) end
print("PASS: native combat missing-shout compositor, ranks/any caster, no aura reads/visibility hooks/polling, death/class gates, deferred teardown and movable preview.")
