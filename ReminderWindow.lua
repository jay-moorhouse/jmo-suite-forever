-- One scroll container for our own reminder cards. All layout work stays OOC;
-- the secure state driver hides the entire action hierarchy during combat.
local _, Suite = ...
local cards=setmetatable({}, {__mode="k"})
local events=CreateFrame("Frame")
local window,scroll,content,slider,header,title,empty,done
local busy,preview=false,false
local moving=false
local offset,range=0,0
local Layout
local points={TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,CENTER=true,TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
local function Public(v) return not issecretvalue or not issecretvalue(v) end
local function Position()
    if not window or InCombatLockdown() then return end
    local saved=JmoSuiteCharDB and JmoSuiteCharDB.reminderWindowPosition
    window:ClearAllPoints()
    if type(saved)=="table" and points[saved.point] and points[saved.relativePoint] and
        type(saved.x)=="number" and type(saved.y)=="number" then
        window:SetPoint(saved.point,UIParent,saved.relativePoint,saved.x,saved.y)
    else window:SetPoint("BOTTOM",UIParent,"BOTTOM",0,UIParent:GetHeight()*.38) end
end
local function SetScroll(value)
    if InCombatLockdown() then return end
    offset=math.max(0,math.min(range,value))
    slider:SetValue(offset)
    scroll:SetVerticalScroll(offset)
end
local function StopMoving()
    if not moving or InCombatLockdown() then return end
    window:StopMovingOrSizing(); moving=false
    local point,_,relativePoint,x,y=window:GetPoint()
    JmoSuiteCharDB=JmoSuiteCharDB or {}
    JmoSuiteCharDB.reminderWindowPosition={point=point,relativePoint=relativePoint,x=x,y=y}
    Position()
end
local function Build()
    if window or InCombatLockdown() then return end
    window=CreateFrame("Frame","JmoSuiteReminderWindow",UIParent,"BackdropTemplate,SecureHandlerStateTemplate")
    window:SetFrameStrata("HIGH"); window:SetIgnoreParentAlpha(true)
    window:SetMovable(true); window:SetClampedToScreen(true); window:EnableMouse(true)
    Suite.StylePanel(window); Suite.PrepareReminderActions(window)
    -- Passive reminders must not enter UISpecialFrames: Escape should reach
    -- the game menu without dismissing or snoozing this window first.
    header=CreateFrame("Frame",nil,window)
    header:SetPoint("TOPLEFT",0,0); header:SetPoint("TOPRIGHT",-64,0); header:SetHeight(30)
    header:EnableMouse(true); header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart",function() if not InCombatLockdown() then moving=true; window:StartMoving() end end)
    header:SetScript("OnDragStop",StopMoving)
    title=header:CreateFontString(nil,"OVERLAY","GameFontNormal")
    title:SetPoint("LEFT",10,0); Suite.AccentText(title)
    done=Suite.CreateButton(nil,window)
    done:SetSize(52,20); done:SetPoint("TOPRIGHT",-8,-5); done:SetText("Done")
    done:SetScript("OnClick",function()
        if InCombatLockdown() then return end
        preview=false; Layout()
    end)
    done:Hide()
    local snooze=Suite.CreateButton(nil,window)
    snooze:SetHeight(24); snooze:SetPoint("BOTTOMLEFT",8,8); snooze:SetPoint("BOTTOMRIGHT",-8,8)
    snooze:SetText("Snooze all 5m"); Suite.StylePrimaryButton(snooze)
    snooze:SetScript("OnClick",function()
        if InCombatLockdown() then return end
        preview=false; Suite.SnoozeReminders(); Layout()
    end)
    scroll=CreateFrame("ScrollFrame",nil,window)
    scroll:SetPoint("TOPLEFT",8,-32); scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel",function(_,delta) SetScroll(offset-delta*36) end)
    content=CreateFrame("Frame",nil,scroll); scroll:SetScrollChild(content)
    slider=CreateFrame("Slider",nil,window)
    slider:SetPoint("TOPRIGHT",-9,-34); slider:SetWidth(8)
    slider:SetOrientation("VERTICAL"); slider:SetMinMaxValues(0,0); slider:SetValueStep(1)
    local thumb=slider:CreateTexture(nil,"ARTWORK")
    thumb:SetSize(8,28); thumb:SetColorTexture(.55,.4,.1,1); slider:SetThumbTexture(thumb)
    local track=slider:CreateTexture(nil,"BACKGROUND")
    track:SetAllPoints(); track:SetColorTexture(.09,.09,.09,1)
    slider:SetScript("OnValueChanged",function(_,value)
        if InCombatLockdown() then return end
        offset=math.max(0,math.min(range,value)); scroll:SetVerticalScroll(offset)
    end)
    empty=content:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    empty:SetPoint("TOPLEFT",8,-12); empty:SetText("No reminders right now.")
    window:SetScript("OnHide",function() if not InCombatLockdown() then StopMoving(); preview=false end end)
    Position(); window:Hide()
end
Layout=function()
    if busy or InCombatLockdown() then return end
    busy=true
    local visible,maxWidth,total={},300,0
    for frame,slot in pairs(cards) do
        if Suite.CanChangeRegion(frame) then
            local shown=frame:IsShown()
            if Public(shown) and shown then
                local w,h=frame:GetWidth(),frame:GetHeight()
                if Public(w) and Public(h) and type(w)=="number" and type(h)=="number" then
                    visible[#visible+1]={frame=frame,slot=slot,height=h}
                    maxWidth=math.max(maxWidth,w); total=total+h+6
                end
            end
        end
    end
    if #visible==0 and not preview then if window then window:Hide() end; busy=false; return end
    Build()
    table.sort(visible,function(a,b) return a.slot<b.slot end)
    total=math.max(1,#visible>0 and total-6 or 52)
    local screenHeight,screenWidth=UIParent:GetHeight(),UIParent:GetWidth()
    local viewport=math.min(total,math.max(100,math.min(300,screenHeight*.4)))
    local scale=math.min(1,(screenWidth-24)/(maxWidth+36))
    window:SetScale(scale); window:SetSize(maxWidth+36,viewport+74)
    scroll:SetSize(maxWidth,viewport); content:SetSize(maxWidth,total)
    slider:SetHeight(math.max(28,viewport-4))
    range=math.max(0,total-viewport)
    slider:SetMinMaxValues(0,range)
    if range>0 then slider:Show() else slider:Hide() end
    SetScroll(offset)
    title:SetText(preview and "Drag to move reminders" or "Reminders"..(#visible>0 and " ("..#visible..")" or ""))
    header:EnableMouse(true)
    if preview then done:Show() else done:Hide() end
    if #visible==0 then empty:Show() else empty:Hide() end
    local y=0
    for _,entry in ipairs(visible) do
        local frame=entry.frame
        frame:SetScale(1); frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT",content,"TOPLEFT",0,-y)
        y=y+entry.height+6
    end
    window:Show(); busy=false
end
function Suite.AttachReminder(frame,slot)
    if InCombatLockdown() then return end
    Build(); cards[frame]=slot
    frame:SetParent(content); frame:SetFrameStrata("HIGH"); frame:SetClampedToScreen(false)
    frame:SetFrameLevel(content:GetFrameLevel()+1)
    frame:HookScript("OnShow",Layout); frame:HookScript("OnHide",Layout); frame:HookScript("OnSizeChanged",Layout)
    -- OnShow only fires when a card becomes visible. A shown card under a
    -- hidden window cannot fire it, so also refresh after explicit requests.
    hooksecurefunc(frame,"Show",Layout)
    hooksecurefunc(frame,"Hide",Layout)
    Layout()
end
function Suite.OpenReminderWindow()
    if InCombatLockdown() then print("Jmo Suite: move reminders after combat."); return end
    if Suite.CloseOptions then Suite.CloseOptions() end
    Build(); preview=true; Layout()
end
events:SetScript("OnEvent",function(_,event)
    if InCombatLockdown() then return end
    StopMoving()
    if event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED" or event=="PLAYER_REGEN_ENABLED" then Position() end
    Layout()
end)
for _,event in ipairs({"DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED","PLAYER_REGEN_ENABLED"}) do events:RegisterEvent(event) end
