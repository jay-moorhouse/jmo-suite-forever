-- Native aura layout drives the missing-buff visual. Never inspect its dimensions,
-- child visibility, aura fields or timers. Only the fixed, plain host is editable.
local _, Suite = ...
local events=CreateFrame("Frame")
local enabled, eligible, editing, warned=false,false,false,false
local host, container, preview, done
local bound=false
local Refresh
local WIDTH, HEIGHT, SPELL=72,88,6673
local function Public(v) return not issecretvalue or not issecretvalue(v) end
local function Draw(parent,texture)
    local image=parent:CreateTexture(nil,"ARTWORK")
    image:SetTexture(texture); image:SetSize(48,48)
    image:SetPoint("TOP",parent,"TOP",0,-10)
    Suite.StyleIcon(image,parent)
    local glow=parent:CreateTexture(nil,"OVERLAY")
    glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    glow:SetBlendMode("ADD"); glow:SetVertexColor(1,.65,.12,1)
    glow:SetSize(82,82); glow:SetPoint("CENTER",image,"CENTER")
    local pulse=glow:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local alpha=pulse:CreateAnimation("Alpha")
    alpha:SetFromAlpha(.35); alpha:SetToAlpha(1); alpha:SetDuration(.65)
    pulse:Play()
    local label=parent:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    label:SetPoint("BOTTOM",parent,"BOTTOM",0,8); label:SetText("SHOUT")
    Suite.AccentText(label)
end
local function Position()
    local saved=JmoSuiteCharDB and JmoSuiteCharDB.battleShoutPosition
    host:ClearAllPoints()
    if type(saved)=="table" and type(saved.point)=="string" and type(saved.x)=="number" and type(saved.y)=="number" then
        host:SetPoint(saved.point,UIParent,saved.point,saved.x,saved.y)
    else host:SetPoint("CENTER",UIParent,"CENTER",0,-80) end
end
local function EndEditing(save)
    if not host then return end
    if editing then
        host:StopMovingOrSizing()
        if save and not InCombatLockdown() then
            local point,_,_,x,y=host:GetPoint()
            JmoSuiteCharDB=JmoSuiteCharDB or {}
            JmoSuiteCharDB.battleShoutPosition={point=point,x=x,y=y}
        end
    end
    editing=false; host:EnableMouse(false)
    if preview then preview:Hide() end
    if done then done:Hide() end
end
local function Build()
    if container then return true end
    if InCombatLockdown() then return false end
    if not C_AddOns or not C_AddOns.LoadAddOn then return false end
    local ok,loaded=pcall(C_AddOns.LoadAddOn,"Blizzard_AuraContainer")
    if not ok or not loaded then return false end
    local texture=C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(SPELL) or 132333
    if not Public(texture) or not texture then texture=132333 end
    if not host then
        host=CreateFrame("Frame","JmoSuiteBattleShoutAlert",UIParent)
        host:SetSize(WIDTH,HEIGHT); host:SetFrameStrata("HIGH")
        host:SetIgnoreParentAlpha(true); host:SetClampedToScreen(true)
        host:SetMovable(true); host:EnableMouse(false); host:RegisterForDrag("LeftButton")
        host:SetScript("OnDragStart",function(self) if editing and not InCombatLockdown() then self:StartMoving() end end)
        host:SetScript("OnDragStop",function() EndEditing(true); Refresh() end)
        Position()
        preview=CreateFrame("Frame",nil,host)
        preview:SetAllPoints(host); preview:EnableMouse(false); Draw(preview,texture); preview:Hide()
        done=Suite.CreateButton(nil,host)
        done:SetSize(120,24); done:SetPoint("TOP",host,"BOTTOM",0,-5); done:SetText("Done moving")
        Suite.StylePrimaryButton(done)
        done:SetScript("OnClick",function() EndEditing(true); Refresh() end); done:Hide()
        host:Hide()
    end
    local native, mask
    local built,err=pcall(function()
        native=CreateFrame("AuraContainer",nil,host,"CustomAuraContainerTemplate")
        native:SetPoint("TOPLEFT",host,"TOPLEFT")
        native:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Horizontal)
        native:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right,AnchorUtil.FlowDirection.Down)
        native:SetFlowLayoutAnchorPoint("TOPLEFT")
        local ids={}
        for _,id in ipairs((Suite.IndicatorSpellAliases and Suite.IndicatorSpellAliases[SPELL]) or {SPELL,5242,6192,11549,11550,11551,25289}) do ids[id]=true end
        native:AddAuraGroup("battleShout","HELPFUL",{
            candidateFilters={includeSpellIDs=ids}, maxFrameCount=1,
            layout={elementWidth=WIDTH+1,elementHeight=HEIGHT,elementSpacing=0,groupSpacing=0,layoutIndex=1},
            initializeFrame=function(button)
                button:SetSize(WIDTH+1,HEIGHT); button:SetAlpha(0)
                button:SetMouseClickEnabled(false); button:EnableMouseMotion(false)
            end,
        })
        -- Blizzard clamps empty flow layouts to one pixel. Its group grows to
        -- WIDTH+1 while the buff is present. The native compositor then clips
        -- this decorative canvas away. Lua never reads either state.
        mask=CreateFrame("Frame",nil,host,"DisableUntrustedLayoutScriptsTemplate")
        mask:SetClipsChildren(true)
        mask:SetPoint("TOPLEFT",native,"TOPRIGHT",-1,0)
        mask:SetPoint("BOTTOMRIGHT",host,"BOTTOMRIGHT",0,0)
        local canvas=CreateFrame("Frame",nil,mask,"DisableUntrustedLayoutScriptsTemplate")
        canvas:SetAllPoints(host); canvas:EnableMouse(false)
        Draw(canvas,texture)
        native:SetUnit("player")
    end)
    if not built then
        if mask then pcall(mask.Hide,mask) end
        if native then pcall(native.Hide,native); if native.SetEnabled then pcall(native.SetEnabled,native,false) end end
        host:Hide()
        if not warned then print("Jmo Suite: Battle Shout indicator could not initialize: "..tostring(err)); warned=true end
        return false
    end
    container=native
    bound=true
    return true
end
local function Discover()
    local class=UnitClassBase and UnitClassBase("player") or select(2,UnitClass("player"))
    if not Public(class) or class~="WARRIOR" then eligible=false; return end
    local name=Suite.GetSpellName(SPELL)
    local known=C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(SPELL)
    local slot=name and C_SpellBook and C_SpellBook.FindSpellBookSlotForSpell and C_SpellBook.FindSpellBookSlotForSpell(name,false,true,false,false)
    eligible=(Public(known) and known==true) or (Public(slot) and type(slot)=="number")
end
Refresh = function()
    if not InCombatLockdown() then
        if enabled then Discover() end
        if enabled and eligible then
            if not Build() then return end
            container:SetUnit("player")
            container:SetEnabled(true)
            bound=true
        elseif container then EndEditing(false); container:SetEnabled(false); bound=false end
    end
    if not host then return end
    local dead=UnitIsDeadOrGhost("player")
    if enabled and eligible and bound and Public(dead) and not dead and (InCombatLockdown() or editing) then host:Show()
    else host:Hide() end
end
function Suite.OpenBattleShoutEditor()
    if InCombatLockdown() then print("Jmo Suite: move Battle Shout after combat."); return end
    if not enabled then print("Jmo Suite: enable Battle Shout warning under Combat first."); return end
    Discover()
    if not eligible then print("Jmo Suite: Battle Shout warning requires a warrior who knows Battle Shout."); return end
    if not Build() then print("Jmo Suite: Blizzard's native aura display is unavailable."); return end
    container:SetUnit("player"); container:SetEnabled(true); bound=true
    editing=true; preview:Show(); done:Show(); host:EnableMouse(true); host:Show()
end
events:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_DEAD" then EndEditing(false) end
    Refresh()
    if not enabled and not InCombatLockdown() then events:UnregisterAllEvents() end
end)
Suite.RegisterFeature("battleShoutAlert","Missing Battle Shout in combat",
    "A pulsing icon near your character while Battle Shout is missing in combat. Any rank/caster counts. Blizzard owns combat buff visibility; no WeakAuras required.",
    function(value)
        enabled=value
        if not value then EndEditing(false) end
        events:UnregisterAllEvents()
        if value then
            for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","SPELLS_CHANGED","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST"}) do events:RegisterEvent(event) end
        elseif InCombatLockdown() and container then events:RegisterEvent("PLAYER_REGEN_ENABLED") end
        Refresh()
    end)
