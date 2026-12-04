-- Observe public spell-activation signals, never combat aura or log data.
local _, Suite = ...
local events=CreateFrame("Frame")
local enabled, warrior, editing=false,false,false
local host, done
local entries={
    {id=7384,label="Overpower",fallback=132223},
    {id=402927,label="Victory Rush",fallback=132342,extra=34428},
}
local Refresh
local function Public(value) return not issecretvalue or not issecretvalue(value) end
local function Finish(save)
    if not host then return end
    if editing then
        host:StopMovingOrSizing()
        if save and not InCombatLockdown() then
            local point,_,_,x,y=host:GetPoint()
            JmoSuiteCharDB=JmoSuiteCharDB or {}
            JmoSuiteCharDB.procAlertPosition={point=point,x=x,y=y}
        end
    end
    editing=false; host:EnableMouse(false); done:Hide()
end
local function Build()
    if host or InCombatLockdown() then return end
    host=CreateFrame("Frame","JmoSuiteProcAlerts",UIParent)
    host:SetSize(160,88); host:SetFrameStrata("HIGH"); host:SetIgnoreParentAlpha(true)
    host:SetClampedToScreen(true); host:SetMovable(true); host:EnableMouse(false)
    host:RegisterForDrag("LeftButton")
    host:SetScript("OnDragStart",function(self) if editing and not InCombatLockdown() then self:StartMoving() end end)
    host:SetScript("OnDragStop",function() Finish(true); Refresh() end)
    local saved=JmoSuiteCharDB and JmoSuiteCharDB.procAlertPosition
    local points={CENTER=true,TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
    if type(saved)=="table" and points[saved.point] and type(saved.x)=="number" and type(saved.y)=="number" then
        host:SetPoint(saved.point,UIParent,saved.point,saved.x,saved.y)
    else host:SetPoint("CENTER",UIParent,"CENTER",150,-80) end
    for index,entry in ipairs(entries) do
        local frame=CreateFrame("Frame",nil,host)
        frame:SetSize(80,88); frame:SetPoint("TOPLEFT",host,"TOPLEFT",(index-1)*80,0)
        frame:EnableMouse(false)
        local icon=frame:CreateTexture(nil,"ARTWORK")
        icon:SetSize(48,48); icon:SetPoint("TOP",0,-10)
        local texture=C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(entry.id)
        icon:SetTexture(Public(texture) and texture or entry.fallback); Suite.StyleIcon(icon,frame)
        local glow=frame:CreateTexture(nil,"OVERLAY")
        glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); glow:SetBlendMode("ADD")
        glow:SetVertexColor(1,.65,.12,1); glow:SetSize(82,82); glow:SetPoint("CENTER",icon,"CENTER")
        local pulse=glow:CreateAnimationGroup(); pulse:SetLooping("BOUNCE")
        local alpha=pulse:CreateAnimation("Alpha")
        alpha:SetFromAlpha(.35); alpha:SetToAlpha(1); alpha:SetDuration(.5)
        local label=frame:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        label:SetPoint("BOTTOM",0,8); label:SetText(Suite.GetSpellName(entry.id) or entry.label)
        label:SetWidth(78); Suite.AccentText(label)
        entry.frame,entry.pulse=frame,pulse
        frame:Hide()
    end
    done=Suite.CreateButton(nil,host); done:SetSize(120,24)
    done:SetPoint("TOP",host,"BOTTOM",0,-5); done:SetText("Done moving"); Suite.StylePrimaryButton(done)
    done:SetScript("OnClick",function() Finish(true); Refresh() end); done:Hide()
    host:Hide()
end
local function Discover()
    local class=UnitClassBase and UnitClassBase("player") or select(2,UnitClass("player"))
    warrior=Public(class) and class=="WARRIOR"
    for _,entry in ipairs(entries) do
        entry.known=false; entry.ids={}; entry.glows=entry.glows or {}
        local family=Suite.IndicatorSpellAliases and Suite.IndicatorSpellAliases[entry.id] or {entry.id}
        for _,id in ipairs(family) do entry.ids[id]=true end
        if entry.extra then entry.ids[entry.extra]=true end
        entry.name=Suite.GetSpellName(entry.id) or (entry.extra and Suite.GetSpellName(entry.extra))
        if warrior then
            for id in pairs(entry.ids) do
                local known=C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(id)
                if Public(known) and known==true then entry.known=true end
            end
            local slot=entry.name and C_SpellBook and C_SpellBook.FindSpellBookSlotForSpell and
                C_SpellBook.FindSpellBookSlotForSpell(entry.name,false,true,false,false)
            if Public(slot) and type(slot)=="number" then entry.known=true end
        end
        if not entry.known then entry.glows={} end
    end
end
local function Active(entry)
    local query=C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed
    for id in pairs(entry.ids) do
        if query then
            local active=query(id)
            if Public(active) and active==true then return true end
        elseif entry.glows[id] then return true end
    end
    -- Reactive spells may have no overlay. Usability accounts for their reactive
    -- window, stance and resources. Unknown/secret results never mean active.
    local usable=C_Spell and C_Spell.IsSpellUsable or IsUsableSpell
    if usable then
        local active=usable(entry.name or entry.id)
        if Public(active) and active==true then return true end
    end
    return false
end
Refresh=function()
    if not InCombatLockdown() and enabled then Discover(); if warrior then Build() end end
    if not host then return end
    local dead=UnitIsDeadOrGhost("player")
    local visible=enabled and warrior and Public(dead) and not dead
    local any=false
    for _,entry in ipairs(entries) do
        if visible and (editing or (entry.known and Active(entry))) then
            if not entry.displayed then entry.frame:Show(); entry.pulse:Play(); entry.displayed=true end
            any=true
        elseif entry.displayed then entry.frame:Hide(); entry.pulse:Stop(); entry.displayed=false end
    end
    if any then host:Show() else host:Hide() end
end
function Suite.OpenProcAlertEditor()
    if InCombatLockdown() then print("Jmo Suite: move proc alerts after combat."); return end
    if not enabled then print("Jmo Suite: enable Warrior proc alerts under Combat first."); return end
    Discover()
    if not warrior then print("Jmo Suite: these proc alerts are for warriors."); return end
    Build(); editing=true; host:EnableMouse(true); done:Show(); Refresh()
end
events:SetScript("OnEvent",function(_,event,spellID)
    if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_DEAD" then Finish(false) end
    if event=="PLAYER_DEAD" or event=="PLAYER_ENTERING_WORLD" then
        for _,entry in ipairs(entries) do entry.glows={} end
    end
    if event=="SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or event=="SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
        if not Public(spellID) or type(spellID)~="number" then return end
        local matched=false
        for _,entry in ipairs(entries) do
            if entry.ids and entry.ids[spellID] then
                entry.glows[spellID]=event=="SPELL_ACTIVATION_OVERLAY_GLOW_SHOW"; matched=true
            end
        end
        if not matched then return end
    end
    Refresh()
end)
Suite.RegisterFeature("procAlerts","Warrior proc alerts",
    "Glowing Overpower and Victory Rush icons from native proc signals or reactive spell usability. No WeakAuras required.",
    function(value)
        enabled=value; events:UnregisterAllEvents()
        for _,entry in ipairs(entries) do entry.glows={} end
        if value then
            for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED",
                "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW","SPELL_ACTIVATION_OVERLAY_GLOW_HIDE","SPELL_UPDATE_USABLE",
                "ACTIONBAR_UPDATE_USABLE","PLAYER_TARGET_CHANGED","UPDATE_SHAPESHIFT_FORM","SPELLS_CHANGED",
                "PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST"}) do events:RegisterEvent(event) end
        else Finish(false) end
        Refresh()
    end)
