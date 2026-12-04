local directory = ...
local Suite, frames, runtime, calls = {}, {}, {}, {}
function CreateFrame()
    local f={events={},scripts={}}
    function f:RegisterEvent(e) self.events[e]=true end
    function f:UnregisterEvent(e) self.events[e]=nil end
    function f:UnregisterAllEvents() self.events={} end
    function f:SetScript(k,v) self.scripts[k]=v end
    frames[#frames+1]=f; return f
end
function InCombatLockdown() return false end
Suite.StylePanel=function() end
Settings,InterfaceOptions_AddCategory=nil,nil
SlashCmdList={}
JmoSuiteDB={nameplateModifications=false,partyClassIcons=true,halfWidthFriendlyPlates=true,partyTargets=true,
    nameplateDR=false,herbSparkles=false,oreSparkles=true,actionBarMana=true}
assert(loadfile(directory.."/Core.lua"))("JmoSuite",Suite)
for _,key in ipairs({"partyClassIcons","halfWidthFriendlyPlates","partyTargets","nameplateDR","herbSparkles","oreSparkles","actionBarMana"}) do
    Suite.RegisterFeature(key,key,"",function(v) runtime[key]=v; calls[key]=(calls[key] or 0)+1 end)
end
local refreshes=0
for _,name in ipairs({"RefreshNameplateBorders","RefreshNameplateOpacity","RefreshNameplateTheme","RefreshNameplateHealthEdges"}) do
    Suite[name]=function() refreshes=refreshes+1 end
end
for _,f in ipairs(frames) do if f.events.ADDON_LOADED then f.scripts.OnEvent(f,"ADDON_LOADED","JmoSuite") end end
assert(not Suite.NameplatesEnabled() and runtime.actionBarMana)
assert(not runtime.partyClassIcons and JmoSuiteDB.partyClassIcons==true,"master off overwrote a child's preference")
for key,count in pairs(calls) do assert(count==1,"initialization applied feature twice: "..key) end
Suite.SetFeatureEnabled("nameplateModifications",true)
assert(runtime.partyClassIcons and runtime.halfWidthFriendlyPlates and runtime.oreSparkles)
assert(not runtime.nameplateDR and not runtime.herbSparkles,"master on enabled a feature the user had disabled")
assert(refreshes==4)
Suite.SetFeatureEnabled("nameplateModifications",false)
Suite.SetFeatureEnabled("partyTargets",true)
assert(not runtime.partyTargets and JmoSuiteDB.partyTargets,"child escaped master gating")
Suite.SetFeatureEnabled("actionBarMana",false)
Suite.SetFeatureEnabled("nameplateModifications",true)
assert(runtime.partyTargets and not runtime.actionBarMana,"master switch altered resource-bar visibility")
Suite.SetFeatureEnabled("partyTargets",false)
Suite.SetFeatureEnabled("nameplateModifications",false)
Suite.SetFeatureEnabled("nameplateModifications",true)
assert(not runtime.partyTargets and not JmoSuiteDB.partyTargets,"disabled child choice was lost")
print("PASS: nameplate master gates runtime features, retains individual choices, initializes once and leaves resource visibility independent.")
