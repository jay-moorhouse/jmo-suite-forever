local directory = ...
local Suite, frames, combat, configured, changes = {}, {}, false, 0, 0
function InCombatLockdown() return combat end
function issecretvalue() return false end
local function Widget(kind, name, parent, template)
    local f={kind=kind,name=name,parent=parent,shown=true,enabled=true,scripts={},hooks={},text="",width=560}
    frames[#frames+1]=f
    function f:SetScript(k,v) self.scripts[k]=v end
    function f:HookScript(k,v) self.hooks[k]=v end
    function f:SetText(t) self.text=t; if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
    function f:GetText() return self.text end
    function f:GetFontString() return self.font end
    function f:SetChecked(v) self.checked=v end
    function f:GetChecked() return self.checked end
    function f:SetWidth(w) self.width=w end
    function f:SetHeight(h) self.height=h end
    function f:SetSize(w,h) self.width,self.height=w,h end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height or 900 end
    function f:SetPoint(...) self.point={...} end
    function f:ClearAllPoints() self.point=nil end
    function f:SetTextColor(...) self.color={...} end
    function f:SetColorTexture(...) self.color={...} end
    function f:IsEnabled() return self.enabled end
    function f:HasScript(k) return k=="OnEnable" or k=="OnDisable" end
    function f:SetEnabled(v)
        self.enabled=v
        local hook=self.hooks[v and "OnEnable" or "OnDisable"]
        if hook then hook(self) end
    end
    function f:RegisterEvent(k) self.events=self.events or {}; self.events[k]=true end
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function f:Hide() self.shown=false end
    function f:Show() self.shown=true end
    function f:CreateTexture() return Widget("Texture",nil,self) end
    function f:CreateFontString() return Widget("FontString",nil,self) end
    function f:GetStringHeight() return math.max(14,math.ceil(#self.text/70)*14) end
    function f:SetVerticalScroll(v) self.scroll=v end
    function f:SetScrollChild(v) self.content=v end
    for _,m in ipairs({"SetAllPoints","SetJustifyH","SetAutoFocus","ClearFocus","SetTextInsets","SetNormalFontObject",
        "SetHighlightFontObject","SetDisabledFontObject","SetTexture","SetTexCoord","SetDesaturated","SetVertexColor"}) do f[m]=function() end end
    if kind=="CheckButton" then f.Text=Widget("FontString",nil,f) end
    if kind=="Button" then f.font=Widget("FontString",nil,f) end
    return f
end
CreateFrame=Widget
UIParent=Widget("Frame")
Suite.CanChangeRegion=function() return not combat end
assert(loadfile(directory.."/UITheme.lua"))("JmoSuite",Suite)
assert(loadfile(directory.."/Options.lua"))("JmoSuite",Suite)
JmoSuiteDB={darkTheme=true,foodReminder=true,activeIndicators=false,oreSparkles=true}
Suite.OpenActiveIndicators=function() configured=configured+1 end
Suite.OpenQuickSetup=function() configured=configured+10 end
local panel=Widget("Frame")
local features={
    {key="darkTheme",label="Dark UI theme"}, {key="foodReminder",label="Well Fed food reminder"},
    {key="activeIndicators",label="Active buff indicators"}, {key="oreSparkles",label="Ore sparkles"},
}
Suite.BuildOptions(panel,features,function(feature,v) changes=changes+1; JmoSuiteDB[feature.key]=v end)
local function Button(text)
    for _,f in ipairs(frames) do if f.kind=="Button" and f.text==text then return f end end
    error("missing button "..text)
end
local function Check(text)
    for _,f in ipairs(frames) do if f.kind=="CheckButton" and f.Text.text==text then return f end end
    error("missing checkbox "..text)
end
assert(Check("Dark theme"):IsVisible() and Check("Well Fed"):IsVisible())
assert(Button("Recommended settings").jmoPrimary and Button("All").jmoSelected)
Button("Reminders").scripts.OnClick()
assert(Check("Well Fed"):IsVisible() and not Check("Dark theme"):IsVisible())
local search
for _,f in ipairs(frames) do if f.name=="JmoSuiteSettingsSearch" then search=f end end
Button("All").scripts.OnClick(); search:SetText("   ORE  ")
assert(Check("Ore sparkles"):IsVisible() and not Check("Well Fed"):IsVisible(),"case-insensitive search did not filter features")
Button("Clear").scripts.OnClick()
assert(Check("Well Fed"):IsVisible() and search:GetText()=="")
Button("Combat").scripts.OnClick(); Button("Choose buffs").scripts.OnClick(); assert(configured==1)
Check("Active buff indicators"):SetChecked(true); Check("Active buff indicators").scripts.OnClick(Check("Active buff indicators"))
assert(JmoSuiteDB.activeIndicators and changes==1)
combat=true
Button("Choose buffs").scripts.OnClick(); Check("Active buff indicators"):SetChecked(false)
Check("Active buff indicators").scripts.OnClick(Check("Active buff indicators"))
assert(configured==1 and changes==1 and Check("Active buff indicators").checked,"combat interaction changed a feature")
combat=false
JmoSuiteDB.activeIndicators=false; Suite.RefreshOptions(); assert(not Check("Active buff indicators").checked)
Button("Tools").scripts.OnClick(); Button("Recommended settings").scripts.OnClick(); assert(configured==11)
search:SetText("macro")
assert(Button("Help / harm macro builder"):IsVisible(),"global search omitted tools")
search:SetText("setup")
assert(Button("Recommended settings"):IsVisible(),"global search omitted setup")
search:SetText("well fed")
assert(Check("Well Fed"):IsVisible(),"global search was trapped in the Tools category")
search:SetText("no such feature")
local empty
for _,f in ipairs(frames) do if f.text:find("No matching features",1,true) then empty=f end end
assert(empty and empty:IsVisible(),"empty search did not explain how to recover")
local primary=Button("Recommended settings")
primary:SetEnabled(false); assert(primary.font.color[1]==.4,"disabled primary action did not look disabled")
primary:SetEnabled(true); assert(primary.font.color[2]==.84,"enabled primary action lost gold accent")
Suite.IsNameplateFeature=function(key) return key=="oreSparkles" end
Suite.NameplatesEnabled=function() return JmoSuiteDB.nameplateModifications~=false end
JmoSuiteDB.nameplateModifications=false
Button("All").scripts.OnClick(); Suite.RefreshOptions()
assert(Check("Ore sparkles").enabled==false and Check("Ore sparkles").checked==true,
    "master off did not disable dependent controls while retaining their checked preference")
JmoSuiteDB.nameplateModifications=true; Suite.RefreshOptions()
assert(Check("Ore sparkles").enabled and Check("Ore sparkles").checked,"master on did not restore dependent control state")
print("PASS: categorized/searchable settings, inline configuration, gold primary actions, external toggle refresh and combat guards.")
