local directory = ...
local Suite, frames, timers = {}, {}, {}
local combat,dead,present,available=false,false,true,true
local listener,toggle
function InCombatLockdown() return combat end
function UnitIsDeadOrGhost() return dead end
function issecretvalue(v) return v=="secret" end
C_Timer={After=function(_,callback) timers[#timers+1]=callback end}
function CreateFrame(_,name)
    local f={scripts={},events={},shown=true,alpha=1}
    function f:SetScript(k,v) self.scripts[k]=v end
    function f:RegisterEvent(k) self.events[k]=true end
    function f:UnregisterAllEvents() self.events={} end
    function f:Hide() self.shown=false end
    function f:Show() self.shown=true end
    function f:SetAlpha(v) self.alpha=v end
    function f:SetTexture(v) self.texture=v end
    function f:CreateTexture() return CreateFrame("Texture") end
    function f:CreateFontString() return CreateFrame("FontString") end
    for _,m in ipairs({"SetSize","SetPoint","SetFrameStrata","EnableMouse","SetIgnoreParentAlpha","SetText"}) do f[m]=function() end end
    if name then _G[name]=f end
    frames[#frames+1]=f; return f
end
Suite.StylePanel=function() end; Suite.StyleIcon=function() end; Suite.AccentText=function() end
Suite.MakeWindowDraggable=function(frame) frame.draggable=true end
Suite.GetSpellName=function(id) assert(id==19705); return "Localized Well Fed" end
Suite.GetPlayerBuffs=function()
    assert(not combat,"alert read combat auras")
    if not available then return nil end
    local name="Localized Well Fed XP Boost"
    return {names=present and {[name]=true} or {},auras=present and {[name]={icon=123}} or {}}
end
Suite.WatchPlayerBuffs=function(_,callback) listener=callback end
Suite.UnwatchPlayerBuffs=function() listener=nil end
Suite.RegisterFeature=function(key,_,_,callback) assert(key=="wellFedAlert"); toggle=callback end
local function Flush() while #timers>0 do table.remove(timers,1)() end end
local function Buff(value) present=value; listener(); Flush() end
local function Event(event)
    for _,f in ipairs(frames) do if f.events[event] then f.scripts.OnEvent(f,event) end end
    Flush()
end
assert(loadfile(directory.."/WellFedAlert.lua"))("JmoSuite",Suite)
toggle(true); Flush(); assert(not JmoSuiteWellFedAlert,"existing login buff produced an alert")
Buff(false); Buff(true)
local toast=assert(JmoSuiteWellFedAlert)
assert(toast.shown and toast.alpha==1 and toast.draggable)
toast.scripts.OnUpdate(toast,1.9); assert(toast.alpha==1)
listener(); Flush(); toast.scripts.OnUpdate(toast,.5)
assert(toast.alpha<1 and toast.alpha>0,"repeated aura update restarted the alert or skipped fading")
toast.scripts.OnUpdate(toast,.5); assert(not toast.shown and toast.scripts.OnUpdate==nil)
listener(); Flush(); assert(not toast.shown,"unchanged Well Fed replayed the popup")
Buff(false); Buff(true); assert(toast.shown)
Event("PLAYER_ENTERING_WORLD"); assert(toast.shown)
-- A new login/zone observation cannot manufacture an absent-to-present change.
Buff(false); Event("PLAYER_ENTERING_WORLD"); available=false; listener(); Flush(); available=true; Buff(true)
assert(not toast.shown,"an unreadable interval was treated as a definite buff gain")
Buff(false); Buff(true); combat=true; Event("PLAYER_REGEN_DISABLED")
assert(not toast.shown and toast.scripts.OnUpdate==nil)
listener(); Flush(); combat=false; Event("PLAYER_REGEN_ENABLED"); assert(not toast.shown,"combat exit announced an existing buff")
Buff(false); Buff(true); dead=true; Event("PLAYER_DEAD"); assert(not toast.shown)
dead=false; Event("PLAYER_ALIVE"); assert(not toast.shown)
Buff(false); Buff(true); toggle(false); assert(not toast.shown and toast.scripts.OnUpdate==nil and listener==nil)
print("PASS: observed Well Fed gain, localized names, no login/repeated/restricted/combat false alerts, short fade and teardown.")
