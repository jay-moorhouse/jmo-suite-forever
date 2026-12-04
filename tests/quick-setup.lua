local directory = ...
local Suite = {}
local combat, set, writes, saves, clamped = false, 2, 0, 0, false
local values = {autoLootDefault="0",cameraDistanceMaxZoomFactor="1",cameraSmoothStyle="1",countdownForCooldowns="0",
    lossOfControl="0",enableFloatingCombatText="0",profanityFilter="1",enablePings="0",cooldownViewerEnabled="1",
    damageMeterEnabled="0",nameplateShowAll="0",nameplateShowEnemies="0",nameplateShowFriendlyPlayers="0"}
local keys = {BUTTON3="TOGGLEAUTORUN",["CTRL-V"]="FRIENDNAMEPLATES"}
local originals = {}
for k,v in pairs(values) do originals[k]=v end
JmoSuiteDB, JmoSuiteCharDB = {partyClassIcons=false}, {}
function InCombatLockdown() return combat end
function GetCurrentBindingSet() return set end
function GetBindingAction(k) return keys[k] or "" end
function SetBinding(k,v) assert(not combat); writes=writes+1; keys[k]=v; return true end
function SaveBindings(s) assert(not combat and s==set); saves=saves+1; return true end
C_CVar = {GetCVar=function(k) return values[k] end, SetCVar=function(k,v)
    assert(not combat); writes=writes+1
    values[k]=(clamped and k=="cameraDistanceMaxZoomFactor") and "2" or v
end}
Suite.SetFeatureEnabled=function(k,v) assert(not combat and k=="partyClassIcons"); JmoSuiteDB[k]=v; return true end
local frames, timers = {}, {}
C_Timer = {After=function(_, callback) timers[#timers+1]=callback end}
function CreateFrame(kind, name, parent)
    assert(not combat, "created setup UI in combat")
    local f = {name=name,parent=parent,shown=true,scripts={},hooks={},events={}}
    function f:SetScript(k,v) self.scripts[k]=v end
    function f:HookScript(k,v) self.hooks[k]=v end
    function f:RegisterEvent(k) self.events[k]=true end
    function f:IsShown() return self.shown end
    function f:Show() self.shown=true end
    function f:Hide() self.shown=false; if self.hooks.OnHide then self.hooks.OnHide(self) end end
    function f:SetText(v) self.text=v end
    function f:SetEnabled(v) assert(type(v)=="boolean", "SetEnabled requires a boolean"); self.enabled=v end
    function f:SetChecked(v) self.checked=v end
    function f:GetChecked() return self.checked end
    for _,m in ipairs({"SetPoint","SetSize","SetWidth","SetHeight","SetJustifyH","SetFrameStrata","SetScrollChild"}) do f[m]=function() end end
    function f:CreateFontString() return CreateFrame("FontString",nil,self) end
    if name then _G[name]=f end
    frames[#frames+1]=f
    if kind=="CheckButton" then f.Text=CreateFrame("FontString",nil,f) end
    return f
end
Suite.StylePanel=function() end
Suite.AccentText=function() end
Suite.StylePrimaryButton=function() end
Suite.StyleScrollFrame=function() end
Suite.StyleCheckButton=function() end
Suite.SetButtonTooltip=function() end
Suite.PrepareWindow=function(frame,name)
    UISpecialFrames=UISpecialFrames or {}; UISpecialFrames[#UISpecialFrames+1]=name
    frame.mouse=true; frame.clamped=true
end
Suite.CreateButton=function(name,parent) return CreateFrame("Button",name,parent) end
local function Flush() while #timers>0 do table.remove(timers,1)() end end
local function Event(event)
    for _,f in ipairs(frames) do if f.events[event] then f.scripts.OnEvent(f,event) end end
    Flush()
end
assert(loadfile(directory .. "/QuickSetup.lua"))("JmoSuite",Suite)
assert(writes==0 and saves==0, "loading addon applied setup automatically")
combat=true; Suite.ApplyQuickSetup(); assert(writes==0 and not JmoSuiteCharDB.quickSetupBackup)
combat=false; Suite.ApplyQuickSetup()
assert(values.autoLootDefault=="1" and values.cameraDistanceMaxZoomFactor=="2.6" and values.cameraSmoothStyle=="0")
assert(values.cooldownViewerEnabled=="0" and values.damageMeterEnabled=="1" and values.profanityFilter=="0")
for _,k in ipairs({"countdownForCooldowns","lossOfControl","enableFloatingCombatText","enablePings",
    "nameplateShowAll","nameplateShowEnemies","nameplateShowFriendlyPlayers"}) do assert(values[k]=="1",k) end
assert(keys.BUTTON3=="TOGGLEPINGLISTENER" and keys["CTRL-V"]=="JMOSUITE_TOGGLE_FRIENDLY_STYLE")
assert(JmoSuiteDB.partyClassIcons and saves==1)
local before=writes; Suite.ApplyQuickSetup(); assert(writes==before,"setup reapplied without restore")
combat=true; Suite.RestoreQuickSetup(); assert(writes==before); combat=false
set=1; Suite.RestoreQuickSetup(); assert(writes==before,"restored bindings in the wrong set"); set=2
values.cameraSmoothStyle="4"; keys.BUTTON3="CUSTOM"
Suite.RestoreQuickSetup()
for k,v in pairs(originals) do if k~="cameraSmoothStyle" then assert(values[k]==v,k) end end
assert(values.cameraSmoothStyle=="4" and keys.BUTTON3=="CUSTOM" and keys["CTRL-V"]=="FRIENDNAMEPLATES")
assert(not JmoSuiteDB.partyClassIcons and not JmoSuiteCharDB.quickSetupBackup)
-- Unsupported or clamped CVars are reported and do not prevent other settings.
values.damageMeterEnabled=nil; clamped=true; Suite.ApplyQuickSetup()
assert(values.damageMeterEnabled==nil and values.cameraDistanceMaxZoomFactor=="2" and values.autoLootDefault=="1")
clamped=false; Suite.RestoreQuickSetup()
assert(values.cameraDistanceMaxZoomFactor=="1" and not JmoSuiteCharDB.quickSetupBackup)
-- First-run invitation: wait for combat and update notes, and never apply anything.
JmoSuiteDB.quickSetupOffered=nil
JmoSuiteWhatsNew=CreateFrame("Frame","JmoSuiteWhatsNew")
before=writes
combat=true; Event("PLAYER_ENTERING_WORLD")
assert(not JmoSuiteSetupOffer and not JmoSuiteDB.quickSetupOffered)
combat=false; Event("PLAYER_REGEN_ENABLED")
assert(not JmoSuiteSetupOffer and not JmoSuiteDB.quickSetupOffered, "offer covered update notes")
JmoSuiteWhatsNew:Hide(); Flush()
assert(JmoSuiteSetupOffer.shown and JmoSuiteDB.quickSetupOffered and writes==before)
local review, later
for _,f in ipairs(frames) do
    if f.text=="Review setup" then review=f end
    if f.text=="Not now" then later=f end
end
later.scripts.OnClick(); Event("PLAYER_ENTERING_WORLD"); Event("PLAYER_REGEN_ENABLED")
assert(not JmoSuiteSetupOffer.shown and writes==before, "dismissed offer repeated or applied settings")
JmoSuiteCharDB={}; Event("PLAYER_ENTERING_WORLD")
assert(not JmoSuiteSetupOffer.shown, "offer repeated on an alternate character")
review.scripts.OnClick()
assert(JmoSuiteQuickSetup.shown and not JmoSuiteSetupOffer.shown and writes==before,
    "review did not open setup safely without applying it")
assert(JmoSuiteQuickSetup.mouse and JmoSuiteQuickSetup.clamped,"setup dialog does not capture clicks or stay on screen")
local apply,restore,summary
for _,f in ipairs(frames) do
    if f.text=="Apply setup" then apply=f end
    if f.text=="Restore previous settings" then restore=f end
    if f.text and f.text:find("Current bindings",1,true) then summary=f end
end
assert(apply.enabled and not restore.enabled and summary.text:find("CUSTOM",1,true),"setup buttons or binding summary did not reflect current state")
Suite.ApplyQuickSetup()
assert(not apply.enabled and restore.enabled and apply.text=="Setup applied","setup allowed applying twice or hid restoration")
Suite.RestoreQuickSetup()
assert(apply.enabled and not restore.enabled,"setup state did not refresh after restoration")
JmoSuiteCharDB=nil; Suite.OpenQuickSetup()
assert(apply.enabled and restore.enabled==false,"fresh character setup passed nil to native enabled-state API")
local none,all,checks
checks=0
for _,f in ipairs(frames) do
    if f.text=="Select none" then none=f end
    if f.text=="Select all" then all=f end
    if f.name and f.name:find("JmoSuiteSetupOption",1,true) then checks=checks+1 end
end
assert(checks==15,"not every setting and keybinding received a checkbox")
none.scripts.OnClick(); before=writes; local oldSaves=saves
assert(not apply.enabled,"empty selection should disable Apply")
Suite.ApplyQuickSetup(); assert(writes==before and saves==oldSaves and not JmoSuiteCharDB.quickSetupBackup)
local snapshot={}; for k,v in pairs(values) do snapshot[k]=v end
local oldMouse,oldCtrl=keys.BUTTON3,keys["CTRL-V"]
assert(Suite.SetQuickSetupOption("autoLootDefault",true)); Suite.ApplyQuickSetup()
assert(values.autoLootDefault=="1" and keys.BUTTON3==oldMouse and keys["CTRL-V"]==oldCtrl and saves==oldSaves,
    "CVar-only setup changed/saved unchecked bindings")
for k,v in pairs(snapshot) do if k~="autoLootDefault" then assert(values[k]==v,"unchecked setting changed: "..k) end end
assert(not Suite.SetQuickSetupOption("cameraSmoothStyle",true),"applied setup allowed selection to diverge from its backup")
JmoSuiteDB.partyClassIcons=true; set=1; Suite.RestoreQuickSetup()
assert(JmoSuiteDB.partyClassIcons and not JmoSuiteCharDB.quickSetupBackup,"CVar-only restore modified unrelated feature state")
assert(values.autoLootDefault==snapshot.autoLootDefault and saves==oldSaves,"CVar-only restore saved unrelated bindings")
-- A binding-only choice must not secretly turn on unchecked friendly nameplates.
none.scripts.OnClick(); Suite.SetQuickSetupOption("CTRL-V",true)
JmoSuiteDB.partyClassIcons=false; snapshot={}; for k,v in pairs(values) do snapshot[k]=v end
Suite.ApplyQuickSetup()
assert(keys["CTRL-V"]=="JMOSUITE_TOGGLE_FRIENDLY_STYLE" and not JmoSuiteDB.partyClassIcons)
for k,v in pairs(snapshot) do assert(values[k]==v,"binding-only setup changed unchecked setting: "..k) end
Suite.RestoreQuickSetup(); assert(keys["CTRL-V"]==oldCtrl)
all.scripts.OnClick(); assert(apply.enabled and JmoSuiteCharDB.quickSetupSelection.BUTTON3==true)
print("PASS: every setup option selectable; unchecked CVars/bindings/features untouched; empty and binding-only selections; selective backups/restoration.")
print("PASS: once-per-account setup invitation, combat/notes deferral, dismissal, alts and review without automatic changes.")
print("PASS: explicit one-shot setup, all preferences/bindings, feature prerequisite, combat/set guards, restore, later edits and unsupported/clamped settings.")
