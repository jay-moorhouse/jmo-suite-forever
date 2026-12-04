local directory=...
local frames, named, toggle={}, {}, nil
local combat,dead,class=false,false,"WARRIOR"
local secret={}
local overlays,usable,learned={}, {}, {[11585]=true,[403434]=true}
local queries=0
local env=setmetatable({}, {__index=_G})
env.JmoSuiteCharDB={}
env.issecretvalue=function(v) return v==secret end
env.InCombatLockdown=function() return combat end
env.UnitIsDeadOrGhost=function() return dead end
env.UnitClassBase=function() assert(not combat); return class end
env.C_Spell={
    GetSpellTexture=function(id) assert(not combat); return id end,
    IsSpellUsable=function(name) queries=queries+1; return usable[name],false end,
}
env.C_SpellActivationOverlay={IsSpellOverlayed=function(id) queries=queries+1; return overlays[id] end}
env.C_SpellBook={IsSpellKnown=function(id) assert(not combat); return learned[id] or false end,
    FindSpellBookSlotForSpell=function() assert(not combat); return nil end}
env.C_UnitAuras=setmetatable({}, {__index=function() error("proc alerts inspected combat auras") end})
local function Widget(kind,name,parent)
    assert(not combat,"proc alerts created frames in combat")
    local f={kind=kind,parent=parent,scripts={},events={},shown=true,points={}}
    frames[#frames+1]=f; if name then named[name]=f end
    function f:SetSize(w,h) self.width,self.height=w,h end
    function f:SetPoint(...) self.points[#self.points+1]={...} end
    function f:GetPoint() return table.unpack(self.points[1]) end
    function f:SetScript(k,v) assert(k~="OnUpdate","proc polling"); self.scripts[k]=v end
    function f:RegisterEvent(e) self.events[e]=true end
    function f:UnregisterAllEvents() self.events={} end
    function f:SetText(t) self.text=t end
    function f:SetTexture(t) self.texture=t end
    function f:Show() self.shown=true end
    function f:Hide() self.shown=false end
    function f:EnableMouse(value) self.mouse=value end
    function f:CreateTexture() return Widget("Texture",nil,self) end
    function f:CreateFontString() return Widget("FontString",nil,self) end
    function f:CreateAnimationGroup()
        local a={playing=false,starts=0}
        self.animation=a
        function a:Play() self.playing=true; self.starts=self.starts+1 end
        function a:Stop() self.playing=false end
        function a:SetLooping() end
        function a:CreateAnimation() return {SetFromAlpha=function() end,SetToAlpha=function() end,SetDuration=function() end} end
        return a
    end
    for _,method in ipairs({"SetFrameStrata","SetIgnoreParentAlpha","SetClampedToScreen","SetMovable","RegisterForDrag",
        "StartMoving","StopMovingOrSizing","SetBlendMode","SetVertexColor","SetWidth"}) do f[method]=function() end end
    return f
end
env.CreateFrame=Widget; env.UIParent=Widget("Frame")
local Suite={IndicatorSpellAliases={[7384]={7384,7887,11584,11585},[402927]={402927,403434}}}
Suite.GetSpellName=function(id) assert(not combat); return id==7384 and "Localized Overpower" or "Localized Victory" end
Suite.CreateButton=function(name,parent) return Widget("Button",name,parent) end
Suite.StyleIcon=function() end; Suite.AccentText=function() end; Suite.StylePrimaryButton=function() end
Suite.RegisterFeature=function(key,_,_,callback) assert(key=="procAlerts"); toggle=callback end
assert(loadfile(directory.."/ProcAlerts.lua","t",env))("JmoSuite",Suite)
local function Event(event,...)
    for _,f in ipairs(frames) do if f.events[event] then f.scripts.OnEvent(f,event,...) end end
end
toggle(true)
local host=named.JmoSuiteProcAlerts
assert(host and not host.shown)
local icons={}
for _,f in ipairs(frames) do if f.parent==host and f.kind=="Frame" then icons[#icons+1]=f end end
assert(#icons==2)
local function Visible(a,b)
    assert(icons[1].shown==a and icons[2].shown==b,"incorrect proc visibility")
    assert(host.shown==(a or b))
end
combat=true; Event("PLAYER_REGEN_DISABLED"); Visible(false,false)
overlays[11585]=true; Event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",11585); Visible(true,false)
local pulse
for _,f in ipairs(frames) do if f.parent==icons[1] and f.animation then pulse=f.animation end end
local starts=pulse.starts
Event("SPELL_UPDATE_USABLE"); assert(pulse.starts==starts,"unrelated events restarted pulse")
overlays[403434]=true; Event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",403434); Visible(true,true)
overlays[11585]=false; Event("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",11585); Visible(false,true)
overlays[403434]=false; Event("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",403434); Visible(false,false)
usable["Localized Overpower"]=true; Event("SPELL_UPDATE_USABLE"); Visible(true,false)
usable["Localized Overpower"]=false; Event("PLAYER_TARGET_CHANGED"); Visible(false,false)
usable["Localized Victory"]=true; Event("ACTIONBAR_UPDATE_USABLE"); Visible(false,true)
dead=true; Event("PLAYER_DEAD"); Visible(false,false)
dead=false; Event("PLAYER_ALIVE"); Visible(false,true)
local previous=queries
Event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",secret); Event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",99999)
assert(queries==previous,"secret/unrelated event spell was inspected")
usable["Localized Victory"]=secret; overlays[403434]=secret
Event("SPELL_UPDATE_USABLE"); Visible(false,false)
overlays[403434]=false; usable["Localized Victory"]=false
toggle(false); Visible(false,false)
for _,f in ipairs(frames) do assert(not f.events.SPELL_UPDATE_USABLE,"disabled proc events leaked") end
combat=false; toggle(true)
env.C_SpellActivationOverlay=nil
combat=true; Event("PLAYER_REGEN_DISABLED")
Event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",403434); Visible(false,true)
Event("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",403434); Visible(false,false)
Event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",403434); Visible(false,true)
toggle(false); toggle(true); Visible(false,false)
Event("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",403434); Visible(false,true)
dead=true; Event("PLAYER_DEAD"); dead=false; Event("PLAYER_ALIVE"); Visible(false,false)
combat=false; Suite.OpenProcAlertEditor(); Visible(true,true); assert(host.mouse)
host.points={{"CENTER",env.UIParent,"CENTER",210,-100}}
host.scripts.OnDragStop(); Visible(false,false)
assert(env.JmoSuiteCharDB.procAlertPosition.x==210 and not host.mouse)
Suite.OpenProcAlertEditor(); combat=true; Event("PLAYER_REGEN_DISABLED"); Visible(false,false); assert(not host.mouse)
combat=false; learned={}; Event("SPELLS_CHANGED")
usable["Localized Overpower"]=true; Event("SPELL_UPDATE_USABLE"); Visible(false,false)
class="MAGE"; Event("PLAYER_ENTERING_WORLD"); combat=true; Event("PLAYER_REGEN_DISABLED"); Visible(false,false)
for _,f in ipairs(frames) do assert(not f.scripts.OnUpdate and not f.events.UNIT_AURA) end
print("PASS: combat proc show/hide, rank aliases, reactive usability, no secret/aura reads or polling, no pulse resets, death/class/learned gates, disable and movable preview.")
