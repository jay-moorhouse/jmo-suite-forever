local _, Suite = ...
local events=CreateFrame("Frame")
local enabled, editing, busy, warned=false,false,false,false
local anchor, container, original
local hooked=setmetatable({}, {__mode="k"})
local points={CENTER=true,TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
local Apply, Preview
local function Conflict()
    local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    return loaded and loaded("LootRollMover")
end
local function Position()
    if not anchor or InCombatLockdown() then return end
    local saved=JmoSuiteCharDB and JmoSuiteCharDB.lootRollPosition
    anchor:ClearAllPoints()
    if type(saved)=="table" and points[saved.point] and points[saved.relativePoint] and
        type(saved.x)=="number" and type(saved.y)=="number" then
        anchor:SetPoint(saved.point,UIParent,saved.relativePoint,saved.x,saved.y)
    else anchor:SetPoint("BOTTOM",UIParent,"BOTTOM",0,UIParent:GetHeight()/3) end
end
local function Build()
    if anchor or InCombatLockdown() then return end
    anchor=CreateFrame("Frame","JmoSuiteLootRollAnchor",UIParent,"BackdropTemplate")
    anchor:SetSize(300,76); anchor:SetFrameStrata("DIALOG"); anchor:SetClampedToScreen(true)
    anchor:SetIgnoreParentAlpha(true); anchor:SetMovable(true); anchor:EnableMouse(true)
    anchor:RegisterForDrag("LeftButton"); Suite.StylePanel(anchor)
    local title=anchor:CreateFontString(nil,"OVERLAY","GameFontNormal")
    title:SetPoint("TOP",0,-10); title:SetText("Loot rolls"); Suite.AccentText(title)
    local hint=anchor:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    hint:SetPoint("TOP",0,-29); hint:SetText("Drag to move. Saved per character.")
    local done=Suite.CreateButton(nil,anchor); done:SetSize(120,22)
    done:SetPoint("BOTTOMLEFT",8,5); done:SetText("Done"); Suite.StylePrimaryButton(done)
    done:SetScript("OnClick",function() editing=false; anchor:Hide() end)
    local reset=Suite.CreateButton(nil,anchor); reset:SetSize(150,22)
    reset:SetPoint("BOTTOMRIGHT",-8,5); reset:SetText("Reset to one-third up")
    reset:SetScript("OnClick",function()
        if InCombatLockdown() then return end
        JmoSuiteCharDB=JmoSuiteCharDB or {}; JmoSuiteCharDB.lootRollPosition=nil
        Position(); Apply()
    end)
    anchor:SetScript("OnDragStart",function(self) if editing and not InCombatLockdown() then self:StartMoving() end end)
    anchor:SetScript("OnDragStop",function(self)
        self:StopMovingOrSizing()
        if not editing or InCombatLockdown() then Position(); return end
        local point,_,relativePoint,x,y=self:GetPoint()
        JmoSuiteCharDB=JmoSuiteCharDB or {}
        JmoSuiteCharDB.lootRollPosition={point=point,relativePoint=relativePoint,x=x,y=y}
        Position(); Apply()
    end)
    Position(); anchor:Hide()
end
local function Restore()
    if not container or not original or not Suite.CanChangeRegion(container) then return end
    busy=true; container:ClearAllPoints()
    for _,point in ipairs(original) do container:SetPoint(unpack(point)) end
    busy=false; container,original=nil,nil
end
Apply=function()
    if busy then return end
    if not enabled or Conflict() then
        if anchor then editing=false; anchor:Hide() end
        Restore(); return
    end
    Build()
    local frame=_G.GroupLootContainer
    if not anchor or not frame or not Suite.CanChangeRegion(frame) then return end
    if container~=frame then
        if InCombatLockdown() then return end -- Capture native anchors only out of combat.
        Restore()
        if container then return end
        container=frame; original={}
        for index=1,frame:GetNumPoints() do original[#original+1]={frame:GetPoint(index)} end
    end
    if not hooked[frame] then
        -- Post-hook position changes; never replace Blizzard scripts or methods.
        hooked[frame]=true
        hooksecurefunc(frame,"SetPoint",function() Apply() end)
        hooksecurefunc(frame,"SetAllPoints",function() Apply() end)
    end
    busy=true
    frame:ClearAllPoints(); frame:SetPoint("BOTTOM",anchor,"BOTTOM",0,0)
    busy=false
end
Preview=function()
    if InCombatLockdown() then print("Jmo Suite: move loot rolls after combat."); return end
    if not enabled then print("Jmo Suite: enable Loot roll position under Appearance first."); return end
    if Conflict() then print("Jmo Suite: disable LootRollMover and /reload to let Jmo position loot rolls."); return end
    Build(); Apply(); editing=true; anchor:Show()
end
Suite.OpenLootRollEditor=Preview
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Enter",function() if enabled then Preview() end end,events)
    EventRegistry:RegisterCallback("EditMode.Exit",function()
        editing=false; if anchor then anchor:StopMovingOrSizing(); anchor:Hide(); Position() end
    end,events)
end
events:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_REGEN_DISABLED" then
        editing=false; if anchor then anchor:StopMovingOrSizing(); anchor:Hide() end
    elseif event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED" or event=="PLAYER_REGEN_ENABLED" then Position() end
    Apply()
    if not enabled and not container then events:UnregisterAllEvents() end
end)
Suite.RegisterFeature("lootRollPosition","Loot roll position",
    "Place loot rolls one-third up the screen. Drag the Jmo handle in Edit Mode or Move / preview. Disable LootRollMover to use this feature.",
    function(value)
        enabled=value; events:UnregisterAllEvents()
        if value then
            for _,event in ipairs({"PLAYER_ENTERING_WORLD","ADDON_LOADED","DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED",
                "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do events:RegisterEvent(event) end
            if Conflict() and not warned then
                print("Jmo Suite: loot roll positioning paused while LootRollMover is enabled. Disable it and /reload to use Jmo.")
                warned=true
            end
        elseif container then events:RegisterEvent("PLAYER_REGEN_ENABLED") end
        Apply()
    end)
