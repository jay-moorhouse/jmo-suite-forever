-- A confirmation of an observed gain, not an estimated eating countdown.
local _, Suite = ...
local enabled, queued, previous = false, false, nil
local events = CreateFrame("Frame")
local toast, icon
local function Public(v) return not issecretvalue or not issecretvalue(v) end
local function Hide()
    if not toast then return end
    toast:Hide(); toast:SetScript("OnUpdate", nil); toast:SetAlpha(1)
end
local function Show(texture)
    if not toast then
        toast=CreateFrame("Frame", "JmoSuiteWellFedAlert", UIParent, "BackdropTemplate")
        toast:SetSize(210,48); toast:SetPoint("CENTER",UIParent,"CENTER",0,140)
        toast:SetFrameStrata("HIGH"); toast:EnableMouse(false)
        toast:SetIgnoreParentAlpha(true)
        Suite.StylePanel(toast)
        Suite.MakeWindowDraggable(toast, "JmoSuiteWellFedAlert")
        icon=toast:CreateTexture(nil,"ARTWORK")
        icon:SetSize(30,30); icon:SetPoint("LEFT",10,0); Suite.StyleIcon(icon,toast)
        local label=toast:CreateFontString(nil,"OVERLAY","GameFontNormal")
        label:SetPoint("LEFT",icon,"RIGHT",12,0); label:SetText("Well Fed gained")
        Suite.AccentText(label)
    end
    icon:SetTexture(texture or 134062)
    local age=0
    toast:SetAlpha(1); toast:Show()
    toast:SetScript("OnUpdate",function(self,elapsed)
        if self.jmoWindowDragging then return end
        age=age+elapsed
        if age>=2.8 then Hide()
        elseif age>2 then self:SetAlpha(1-(age-2)/.8) end
    end)
end
local function Refresh()
    if not enabled or InCombatLockdown() then return end
    local dead=UnitIsDeadOrGhost("player")
    if not Public(dead) or dead then previous=nil; Hide(); return end
    local buffs=Suite.GetPlayerBuffs()
    if not buffs then previous=nil; Hide(); return end
    local base=(Suite.GetSpellName(19705) or "Well Fed"):lower()
    local present,texture=false,nil
    for name in pairs(buffs.names) do
        local normalized=name:lower()
        if normalized==base or normalized:sub(1,#base+1)==base.." " then
            present=true
            local aura=buffs.auras[name]
            local value=aura and aura.icon
            if Public(value) and (type(value)=="number" or type(value)=="string") then texture=value end
            break
        end
    end
    if present and previous==false then Show(texture)
    elseif not present then Hide() end
    previous=present
end
local function Queue()
    if queued then return end
    queued=true
    C_Timer.After(0,function() queued=false; Refresh() end)
end
events:SetScript("OnEvent",function(_,event)
    previous=nil
    if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_DEAD" then Hide() else Queue() end
end)
Suite.RegisterFeature("wellFedAlert", "Well Fed gained alert",
    "A small gold confirmation when Well Fed is newly gained outside combat. Fades after a few seconds; does not repeat for buffs already present at login.",
    function(value)
        enabled=value; previous=nil
        events:UnregisterAllEvents(); Suite.UnwatchPlayerBuffs("wellFedAlert")
        if enabled then
            Suite.WatchPlayerBuffs("wellFedAlert",Queue)
            for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST"}) do events:RegisterEvent(event) end
            Queue()
        else Hide() end
    end)
