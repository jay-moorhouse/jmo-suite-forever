local directory=...
local env=setmetatable({}, {__index=_G})
local combat=false
local frames,named,drivers={}, {}, {}
env.JmoSuiteCharDB={}; env.UISpecialFrames={}
env.InCombatLockdown=function() return combat end
env.issecretvalue=function() return false end
local function Widget(kind,name,parent,template)
    assert(not combat,"created reminder window in combat")
    local f={kind=kind,name=name,parent=parent,shown=true,width=300,height=86,scripts={},hooks={},points={},writes=0,attributes={}}
    frames[#frames+1]=f; if name then named[name]=f end
    local function Write(self) assert(not combat,"modified reminder hierarchy in combat"); self.writes=self.writes+1 end
    local function Fire(self,event,...)
        if self.scripts[event] then self.scripts[event](self,...) end
        if self.hooks[event] then self.hooks[event](self,...) end
    end
    function f:SetSize(w,h) Write(self); local changed=self.width~=w or self.height~=h; self.width,self.height=w,h; if changed then Fire(self,"OnSizeChanged") end end
    function f:SetWidth(w) self:SetSize(w,self.height) end
    function f:SetHeight(h) self:SetSize(self.width,h) end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:SetPoint(...) Write(self); self.points[#self.points+1]={...} end
    function f:GetPoint() assert(not combat); return table.unpack(self.points[1]) end
    function f:ClearAllPoints() Write(self); self.points={} end
    function f:SetParent(p) Write(self); self.parent=p end
    function f:GetFrameLevel() return self.level or (self.parent and self.parent:GetFrameLevel()+1) or 0 end
    function f:SetFrameLevel(level) Write(self); self.level=level end
    function f:SetScript(event,fn) assert(event~="OnUpdate"); self.scripts[event]=fn end
    function f:HookScript(event,fn) self.hooks[event]=fn end
    function f:RegisterEvent(event) self.events=self.events or {}; self.events[event]=true end
    function f:SetText(t) Write(self); self.text=t end
    function f:SetScale(s) Write(self); self.scale=s end
    function f:SetAttribute(k,v) Write(self); self.attributes[k]=v end
    function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function f:Show() Write(self); local wasVisible=self:IsVisible(); self.shown=true; if not wasVisible and self:IsVisible() then Fire(self,"OnShow") end end
    function f:Hide() Write(self); local wasVisible=self:IsVisible(); self.shown=false; if wasVisible then Fire(self,"OnHide") end end
    function f:IsShown() return self.shown end
    function f:CreateTexture() return Widget("Texture",nil,self) end
    function f:CreateFontString() return Widget("FontString",nil,self) end
    function f:SetScrollChild(child) Write(self); self.child=child end
    function f:SetVerticalScroll(v) Write(self); self.scroll=v end
    function f:SetMinMaxValues(a,b) Write(self); self.min,self.max=a,b end
    function f:SetValue(v) Write(self); self.value=v; Fire(self,"OnValueChanged",v) end
    function f:StartMoving() Write(self); self.moving=true end
    function f:StopMovingOrSizing() Write(self); self.moving=false end
    for _,method in ipairs({"SetFrameStrata","SetIgnoreParentAlpha","SetMovable","SetClampedToScreen","EnableMouse","RegisterForDrag",
        "EnableMouseWheel","SetOrientation","SetValueStep","SetThumbTexture","SetAllPoints","SetColorTexture","SetBackdrop",
        "SetBackdropColor","SetBackdropBorderColor","SetTextColor"}) do f[method]=function(self) Write(self) end end
    return f
end
env.CreateFrame=Widget; env.UIParent=Widget("Frame"); env.UIParent:SetSize(1280,900)
env.hooksecurefunc=function(frame,method,callback)
    local original=assert(frame[method])
    frame[method]=function(self,...) original(self,...); callback(self,...) end
end
env.RegisterStateDriver=function(frame,state,rule) assert(not combat and state=="combat" and rule=="[combat] hide; show"); drivers[frame]=true end
local Suite={CanChangeRegion=function() return not combat end,SetButtonTooltip=function() end}
Suite.CreateButton=function(name,parent) return Widget("Button",name,parent) end
assert(loadfile(directory.."/UITheme.lua","t",env))("JmoSuite",Suite)
assert(loadfile(directory.."/ReminderWindow.lua","t",env))("JmoSuite",Suite)
local function Event(event)
    for _,f in ipairs(frames) do if f.events and f.events[event] then f.scripts.OnEvent(f,event) end end
end
local cards={}
for i=1,6 do
    cards[i]=Widget("Frame",nil,env.UIParent); cards[i]:Hide(); cards[i]:SetSize(i==4 and 340 or 300,100)
    Suite.AnchorReminder(cards[i],i)
end
local root=named.JmoSuiteReminderWindow
assert(root and not root.shown and drivers[root],"empty window visible or missing secure combat hide")
local content=cards[1].parent
local scroll=content.parent
local slider,header,done,snooze
local snoozes=0
Suite.SnoozeReminders=function() snoozes=snoozes+1; for _,card in ipairs(cards) do card:Hide() end end
for _,f in ipairs(frames) do
    if f.kind=="Slider" then slider=f end
    if f.scripts.OnDragStop then header=f end
    assert(f.text~="Reset","position reset control remained in normal popup")
    if f.text=="Done" then done=f end
    if f.text=="Snooze all 5m" then assert(not snooze,"duplicate snooze all buttons"); snooze=f end
end
assert(snooze and snooze.parent==root,"shared snooze was not outside the scrolling list")
header.scripts.OnDragStart(); assert(root.moving,"normal popup could not be dragged")
header.scripts.OnDragStop()
assert(scroll.kind=="ScrollFrame" and scroll.child==content)
cards[2]:Show()
assert(root.shown and content.height==100 and cards[2]:IsVisible(), "food alone did not reopen the hidden reminder window")
for _,name in ipairs(env.UISpecialFrames) do assert(name~="JmoSuiteReminderWindow", "passive reminders consumed Escape before the game menu") end
cards[2]:Hide(); assert(not root.shown, "last reminder did not close the window")
cards[2]:Show(); assert(root.shown and cards[2]:IsVisible(), "food did not reopen the window a second time")
cards[4]:Show()
assert(root.shown and root.width==376 and content.height==206 and scroll.height==206 and not slider.shown)
assert(cards[2].points[1][5]==0 and cards[4].points[1][5]==-106,"hidden slots left empty rows")
for _,card in ipairs(cards) do card:Show() end
assert(content.height==630 and scroll.height==300 and slider.shown and slider.max==330)
scroll.scripts.OnMouseWheel(scroll,-3); assert(scroll.scroll==108)
slider:SetValue(330); assert(scroll.scroll==330)
cards[1]:SetHeight(140); assert(content.height==670 and slider.max==370,"live card height not reflected")
for i=1,5 do cards[i]:Hide() end
assert(scroll.scroll==0 and not slider.shown,"scroll was not clamped after list shrank")
Suite.OpenReminderWindow(); assert(done.shown)
header.scripts.OnDragStart(); assert(root.moving)
root:ClearAllPoints(); root:SetPoint("BOTTOMLEFT",env.UIParent,"BOTTOMLEFT",123,234)
header.scripts.OnDragStop()
assert(not root.moving and env.JmoSuiteCharDB.reminderWindowPosition.x==123)
done.scripts.OnClick(); assert(not done.shown)
header.scripts.OnDragStart(); assert(root.moving,"Done disabled normal header dragging")
header.scripts.OnDragStop()
env.UIParent:SetSize(1024,768); Event("DISPLAY_SIZE_CHANGED")
assert(root.points[1][4]==123 and root.points[1][5]==234,"resize discarded character position")
-- The engine driver hides the root. Addon callbacks must make no combat writes.
combat=true; root.shown=false
Event("PLAYER_REGEN_ENABLED"); scroll.scripts.OnMouseWheel(scroll,-1); slider.scripts.OnValueChanged(slider,20)
cards[6].hooks.OnHide(cards[6]); Suite.OpenReminderWindow(); assert(not root.shown)
header.scripts.OnDragStop() -- Mouse release after combat starts must not touch protected frames.
combat=false; Event("PLAYER_REGEN_ENABLED"); assert(root.shown)
snooze.scripts.OnClick(); assert(snoozes==1 and not root.shown,"shared footer did not snooze the list")
Suite.OpenReminderWindow(); assert(root.shown and scroll.height==52)
header.scripts.OnDragStart(); header.scripts.OnDragStop()
root:Hide(); Event("UI_SCALE_CHANGED"); assert(not root.shown,"closed empty preview reopened")
for _,f in ipairs(frames) do assert(not f.scripts.OnUpdate) end
print("PASS: shared reminder scroll hierarchy, single fixed snooze footer, normal header dragging, live resizing, wheel/slider/clamping, character position, secure combat hide and zero combat writes/polling.")
