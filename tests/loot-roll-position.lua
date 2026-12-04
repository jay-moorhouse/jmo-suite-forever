local directory=...
local frames,named,callbacks={}, {}, {}
local combat,protected,conflict=false,false,true
local height=900
local toggle
local env=setmetatable({}, {__index=_G})
env._G=env; env.JmoSuiteCharDB={}; env.unpack=table.unpack
env.InCombatLockdown=function() return combat end
env.C_AddOns={IsAddOnLoaded=function(name) assert(name=="LootRollMover"); return conflict end}
env.EventRegistry={RegisterCallback=function(_,event,fn) callbacks[event]=fn end}
local function Widget(kind,name,parent)
    assert(not combat,"created loot widgets in combat")
    local f={kind=kind,name=name,parent=parent,shown=true,points={},events={},scripts={},writes=0}
    frames[#frames+1]=f; if name then named[name]=f end
    function f:SetSize(w,h) self.width,self.height=w,h end
    function f:SetPoint(...) self.points[#self.points+1]={...}; self.writes=self.writes+1 end
    function f:SetAllPoints(p) self.points={{"TOPLEFT",p,"TOPLEFT",0,0}}; self.writes=self.writes+1 end
    function f:ClearAllPoints() self.points={}; self.writes=self.writes+1 end
    function f:GetPoint(index) assert(not combat,"native anchor read in combat"); return table.unpack(self.points[index or 1]) end
    function f:GetNumPoints() assert(not combat); return #self.points end
    function f:GetHeight() return height end
    function f:SetText(t) self.text=t end
    function f:SetScript(k,fn) assert(k~="OnUpdate"); self.scripts[k]=fn end
    function f:RegisterEvent(e) self.events[e]=true end
    function f:UnregisterAllEvents() self.events={} end
    function f:Show() self.shown=true end
    function f:Hide() self.shown=false end
    function f:CreateFontString() return Widget("FontString",nil,self) end
    for _,method in ipairs({"SetFrameStrata","SetClampedToScreen","SetIgnoreParentAlpha","SetMovable","EnableMouse",
        "RegisterForDrag","StartMoving","StopMovingOrSizing"}) do f[method]=function() end end
    return f
end
env.CreateFrame=Widget; env.UIParent=Widget("Frame")
env.GroupLootContainer=Widget("Frame")
env.GroupLootContainer:SetPoint("BOTTOM",env.UIParent,"BOTTOM",0,100)
local loot=env.GroupLootContainer
local originalSetScript=loot.SetScript
loot.SetScript=function() error("replaced Blizzard script") end
env.hooksecurefunc=function(object,method,callback)
    local prior=object[method]
    object[method]=function(...) prior(...); callback(...) end
end
local Suite={StylePanel=function() end,AccentText=function() end,StylePrimaryButton=function() end}
Suite.CanChangeRegion=function(f) return not (f==loot and combat and protected) end
Suite.CreateButton=function(name,parent) return Widget("Button",name,parent) end
Suite.RegisterFeature=function(key,_,_,fn) assert(key=="lootRollPosition"); toggle=fn end
assert(loadfile(directory.."/LootRollPosition.lua","t",env))("JmoSuite",Suite)
local function Event(e)
    for _,f in ipairs(frames) do if f.events[e] then f.scripts.OnEvent(f,e) end end
end
local function Anchored()
    assert(#loot.points==1 and loot.points[1][2]==named.JmoSuiteLootRollAnchor,"loot anchor not retained")
end
toggle(true)
assert(loot.writes==1 and not named.JmoSuiteLootRollAnchor,"fought LootRollMover")
conflict=false; Event("PLAYER_ENTERING_WORLD")
local anchor=named.JmoSuiteLootRollAnchor
assert(anchor and not anchor.shown and anchor.points[1][5]==300); Anchored()
-- Blizzard re-anchors the whole container. Preserve its own child stack/buttons.
loot:ClearAllPoints(); loot:SetPoint("TOP",env.UIParent,"TOP",0,0); Anchored()
loot:SetAllPoints(env.UIParent); Anchored()
height=1200; Event("DISPLAY_SIZE_CHANGED"); assert(anchor.points[1][5]==400)
callbacks["EditMode.Enter"](); assert(anchor.shown)
anchor:ClearAllPoints(); anchor:SetPoint("CENTER",env.UIParent,"CENTER",88,55)
anchor.scripts.OnDragStop(anchor)
assert(env.JmoSuiteCharDB.lootRollPosition.x==88); Anchored()
callbacks["EditMode.Exit"](); assert(not anchor.shown)
height=1500; Event("UI_SCALE_CHANGED"); assert(anchor.points[1][4]==88 and anchor.points[1][5]==55)
Suite.OpenLootRollEditor(); assert(anchor.shown)
local reset,done
for _,f in ipairs(frames) do
    if f.text=="Reset to one-third up" then reset=f elseif f.text=="Done" then done=f end
end
reset.scripts.OnClick(); assert(env.JmoSuiteCharDB.lootRollPosition==nil and anchor.points[1][5]==500)
done.scripts.OnClick(); assert(not anchor.shown)
combat=true; protected=true
local writes=loot.writes
loot:SetPoint("TOP",env.UIParent,"TOP",0,-10)
assert(loot.writes==writes+1,"changed protected loot frame in combat")
toggle(false); assert(loot.writes==writes+1,"restored protected frame in combat")
combat=false; Event("PLAYER_REGEN_ENABLED")
assert(#loot.points==1 and loot.points[1][2]==env.UIParent and loot.points[1][5]==100,"native position not restored")
writes=loot.writes; loot:SetPoint("RIGHT",env.UIParent,"RIGHT",0,0)
assert(loot.writes==writes+1,"disabled hook still moved loot")
toggle(true); Anchored()
combat=true; protected=false; loot:ClearAllPoints(); loot:SetPoint("TOP",env.UIParent,"TOP",0,-10); Anchored()
Event("PLAYER_REGEN_DISABLED"); assert(not anchor.shown)
combat=false; toggle(false)
env.GroupLootContainer=nil; toggle(true) -- Load-on-demand frame arrives later.
env.GroupLootContainer=loot; Event("ADDON_LOADED"); Anchored()
conflict=true; Event("ADDON_LOADED")
assert(loot.points[1][2]==env.UIParent and not anchor.shown,"late mover conflict not released")
for _,f in ipairs(frames) do assert(not f.scripts.OnUpdate) end
assert(loot.SetScript~=originalSetScript) -- Our rejecting sentinel remained untouched.
print("PASS: one-third loot anchor, native re-layout hooks, Edit Mode drag/reset, character position, resize, conflict handoff, combat deferral, restoration and no Blizzard script replacements/polling.")
