local directory=...
local env=setmetatable({}, {__index=_G})
local combat,restricted,indexRestricted=false,false,false
local secret={}
local calls,notifications=0,0
local list={{name="Drink",spellId=430}}
local events
env.InCombatLockdown=function() return combat end
env.issecretvalue=function(v) return v==secret end
env.wipe=function(t) for k in pairs(t) do t[k]=nil end end
env.CreateFrame=function()
    events={registered={}}
    function events:SetScript(_,fn) self.callback=fn end
    function events:RegisterUnitEvent(event,unit) assert(unit=="player"); self.registered[event]=true end
    function events:RegisterEvent(event) self.registered[event]=true end
    function events:UnregisterAllEvents() self.registered={} end
    return events
end
env.C_Secrets={ShouldAurasBeSecret=function() return restricted end,
    ShouldUnitAuraIndexBeSecret=function(unit,index,filter)
        assert(unit=="player" and filter=="HELPFUL")
        return indexRestricted and index==2 or false
    end}
env.C_UnitAuras={GetAuraDataByIndex=function(unit,index,filter)
    assert(not combat and restricted==false,"queried globally restricted auras")
    assert(not indexRestricted or index~=2,"queried a restricted aura index")
    calls=calls+1; return list[index]
end}
local Suite={}
assert(loadfile(directory.."/BuffState.lua","t",env))("JmoSuite",Suite)
Suite.WatchPlayerBuffs("test",function() notifications=notifications+1 end)
local snapshot=Suite.GetPlayerBuffs()
assert(snapshot and snapshot.names.Drink and calls==2)
Suite.GetPlayerBuffs(); assert(calls==2,"public snapshot not shared")
-- Outside combat, restriction can begin before an aura event invalidates cache.
restricted=true
assert(Suite.GetPlayerBuffs()==nil and calls==2,"cached snapshot survived restriction")
assert(not next(snapshot.names),"previous aura data survived restricted access")
restricted=false; list={{name="Food",spellId=433},{name="Private buff",spellId=999}}
indexRestricted=true
assert(Suite.GetPlayerBuffs()==nil and calls==3,"restricted second aura was read")
assert(not next(snapshot.names),"partial snapshot could masquerade as complete buff data")
indexRestricted=false
assert(Suite.GetPlayerBuffs().names.Food,"unavailable snapshot prevented safe recovery")
-- Unknown predicate values must also fail closed without touching the aura API.
local before=calls
restricted=secret; assert(Suite.GetPlayerBuffs()==nil and calls==before)
restricted=nil; assert(Suite.GetPlayerBuffs()==nil and calls==before)
restricted=false; combat=true; assert(Suite.GetPlayerBuffs()==nil and calls==before)
combat=false
assert(events.registered.ADDON_RESTRICTION_STATE_CHANGED and events.registered.ENCOUNTER_STATE_CHANGED)
events.callback(events,"ADDON_RESTRICTION_STATE_CHANGED")
assert(notifications==1 and Suite.GetPlayerBuffs().names.Food)
-- Defensive handling if access changes after the predicate check.
env.C_UnitAuras.GetAuraDataByIndex=function() error("Auras cannot be accessed when secret") end
events.callback(events,"UNIT_AURA","player")
assert(Suite.GetPlayerBuffs()==nil,"native access rejection escaped shared reader")
Suite.UnwatchPlayerBuffs("test"); assert(not next(events.registered))
print("PASS: out-of-combat aura restrictions, cached-data invalidation, per-index preflight, partial-snapshot rejection, recovery events and defensive API rejection.")
