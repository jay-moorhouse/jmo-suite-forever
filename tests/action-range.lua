local directory = ...
local env = setmetatable({}, {__index=_G})
env._G = env
local Suite, frames, pending = {}, {}, {}
local combat, enemy, dead, toggle = true, true, false
local ranges, hasRange, queries = {[1]=true, [2]=false}, {[1]=true, [2]=true}, 0
local secrets = setmetatable({}, {__mode="k"})
local function Secret(value)
    local result = setmetatable({}, {__eq=function() error("compared secret range") end,
        __lt=function() error("compared secret range") end, __tostring=function() error("formatted secret range") end})
    secrets[result] = value
    return result
end
local function Native(value) if secrets[value] ~= nil then return secrets[value] end; return value end
env.issecretvalue = function(value) return secrets[value] ~= nil end
env.InCombatLockdown = function() return combat end
env.UnitCanAttack = function() return enemy end
env.UnitIsDeadOrGhost = function() return dead end
env.C_Timer = {After=function(_, callback) pending[#pending+1]=callback end}
env.C_ActionBar = {
    HasRangeRequirements=function(slot) queries=queries+1; return hasRange[slot] or false end,
    IsActionInRange=function(slot, unit) assert(unit=="target"); queries=queries+1; return ranges[slot] end,
    EnableActionRangeCheck=function() error("changed Blizzard's range subscriptions") end,
}
local function Widget(kind, parent, foreign)
    if not foreign then assert(not combat, "created a range indicator in combat") end
    local f = {kind=kind, parent=parent, foreign=foreign, shown=true, events={}, scripts={}, alpha=1}
    frames[#frames+1]=f
    local function Own(self) assert(not self.foreign, "modified a Blizzard action button") end
    function f:SetScript(key, fn) Own(self); assert(key~="OnUpdate", "introduced polling"); self.scripts[key]=fn end
    function f:RegisterEvent(key) Own(self); self.events[key]=true end
    function f:UnregisterAllEvents() Own(self); self.events={} end
    function f:IsForbidden() return self.forbidden or false end
    function f:GetParent() return self.parent end
    function f:GetEffectiveAlpha() return self.secretAlpha or self.alpha end
    function f:IsVisible() return self.secretVisible or (self.shown and (not self.parent or self.parent:IsVisible())) end
    function f:Show() self.shown=true end
    function f:Hide() self.shown=false end
    function f:SetShown(value) Own(self); self.rawShown=value; self.shown=Native(value) end
    function f:SetAlpha(value) Own(self); self.rawAlpha=value; self.alpha=Native(value) end
    function f:SetPoint(...) Own(self); self.point={...} end
    function f:SetVertexColor(r,g,b,a)
        assert(not self.foreign or self.kind=="Texture", "modified protected button state")
        self.rawColor={r,g,b,a}
        self.color={Native(r),Native(g),Native(b),a==nil and 1 or Native(a)}
    end
    function f:GetVertexColor() return table.unpack(self.color or {1,1,1,1}) end
    function f:CreateTexture() Own(self); return Widget("Texture", self) end
    for _, method in ipairs({"SetSize", "SetFrameStrata", "EnableMouse", "SetTexture", "SetAllPoints"}) do
        f[method]=Own
    end
    return f
end
env.UIParent=Widget("Frame", nil, true)
local bar=Widget("Frame",env.UIParent,true)
env.ActionButton1=Widget("Button",bar,true); env.ActionButton1.action=1
env.MultiBarBottomLeftButton1=Widget("Button",bar,true); env.MultiBarBottomLeftButton1.action=2
env.MultiBarRightButton1=Widget("Button",bar,true); env.MultiBarRightButton1.action=3
for _,button in ipairs({env.ActionButton1,env.MultiBarBottomLeftButton1,env.MultiBarRightButton1}) do
    button.icon=Widget("Texture",button,true)
    button.icon:SetVertexColor(1,1,1,1)
end
env.hooksecurefunc=function(object, method, callback)
    local original=assert(object[method]); object[method]=function(self,...) original(self,...); callback(self,...) end
end
env.CreateFrame=function(kind, _, parent) return Widget(kind, parent) end
Suite.RegisterFeature=function(key, _, _, callback) assert(key=="actionRange"); toggle=callback end
-- The module's event frame is constructed at addon load, before combat.
combat=false
assert(loadfile(directory.."/ActionRange.lua","t",env))("JmoSuite",Suite)
local function Flush() local n=0; while #pending>0 do n=n+1; assert(n<20); table.remove(pending,1)() end end
local function Event(event, ...)
    for _, f in ipairs(frames) do if f.events[event] then f.scripts.OnEvent(f,event,...) end end
    Flush()
end
combat=true; toggle(true); Flush()
assert(env.MultiBarBottomLeftButton1.icon.color[2]==1, "icon discovery was not deferred during combat")
combat=false; Event("PLAYER_REGEN_ENABLED")
local first,second,third=env.ActionButton1.icon,env.MultiBarBottomLeftButton1.icon,env.MultiBarRightButton1.icon
assert(first.color[2]==1 and second.color[1]==1 and second.color[2]==0.2 and third.color[2]==1,
    "out-of-range spells were not colored independently")
combat=true; ranges[1]=false; Event("ACTION_RANGE_CHECK_UPDATE",1,false,true)
assert(first.color[1]==1 and first.color[2]==0.2, "combat range change did not tint the icon")
first:SetVertexColor(.4,.4,.4,1)
assert(first.color[2]==0.2, "native usability updates removed out-of-range red")
ranges[1]=true; Event("ACTION_RANGE_CHECK_UPDATE",1,true,true)
assert(first.color[1]==.4 and first.color[2]==.4, "returning in range did not restore native unusable gray")
ranges[1]=false; Event("ACTION_RANGE_CHECK_UPDATE",1,false,true)
first:SetVertexColor(Secret(.5),Secret(.7),Secret(1),1)
ranges[1]=Secret(true); Event("ACTION_RANGE_CHECK_UPDATE",1,true,true)
assert(first.color[1]==.5 and first.color[2]==.7 and env.issecretvalue(first.rawColor[1]),
    "restricted range was interpreted or native resource colors were not restored safely")
ranges[1]=nil; Event("ACTION_RANGE_CHECK_UPDATE",1,false,false)
assert(first.color[2]==.7, "unknown range was displayed as out of range")
enemy=false; Event("PLAYER_TARGET_CHANGED"); assert(second.color[2]==1)
enemy=Secret(true); Event("PLAYER_TARGET_CHANGED"); assert(second.color[2]==1)
enemy=true; dead=true; Event("UNIT_FLAGS","target"); assert(second.color[2]==1)
dead=false; Event("PLAYER_TARGET_CHANGED"); assert(second.color[2]==0.2)
env.ActionButton1.action=2; Event("ACTIONBAR_PAGE_CHANGED"); assert(first.color[2]==0.2, "paging did not recolor the new spell")
env.ActionButton1.action=Secret(1); Event("ACTIONBAR_SLOT_CHANGED"); assert(first.color[2]==.7)
env.ActionButton1.action=1; ranges[1]=false; Event("PLAYER_TARGET_CHANGED")
first:SetVertexColor(.2,.4,1,.6)
assert(first.color[2]==0.2 and first.color[4]==.6, "out-of-range tint lost the native alpha")
toggle(false); assert(first.color[1]==.2 and first.color[2]==.4 and first.color[4]==.6 and second.color[2]==1)
local before=queries; Event("ACTION_RANGE_CHECK_UPDATE",1,true,true); bar:Hide(); Flush()
assert(queries==before, "disabled indicators continued querying range")
first:SetVertexColor(.3,.3,.3,1); assert(first.color[1]==.3, "disabled range hook still overrode native colors")
assert(#frames==9, "range coloring created dot overlays or new protected children")
print("PASS: per-action red range tint, combat updates, native gray/resource color and alpha restoration, secret values, target changes, paging, disabling and no polling or protected-button writes.")
