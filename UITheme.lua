-- Shared styling for controls owned by Jmo Suite. Native unit data stays untouched.
local _, Suite = ...
Suite.Theme = {accent = {0.8, 0.58, 0.15}, text = {0.94, 0.94, 0.92}, muted = {0.68, 0.68, 0.65}}
function Suite.AccentText(text)
    text:SetTextColor(0.9, 0.7, 0.28, 1)
end
local windowPoints = {TOP=true, BOTTOM=true, LEFT=true, RIGHT=true, CENTER=true,
    TOPLEFT=true, TOPRIGHT=true, BOTTOMLEFT=true, BOTTOMRIGHT=true}
local function WindowNumber(value)
    return (not issecretvalue or not issecretvalue(value)) and type(value)=="number" and
        value==value and value~=math.huge and value~=-math.huge
end
function Suite.MakeWindowDraggable(frame, key)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    local positions = JmoSuiteCharDB and JmoSuiteCharDB.windowPositions
    local saved = type(positions)=="table" and positions[key]
    if type(saved)=="table" and windowPoints[saved.point] and windowPoints[saved.relativePoint] and
        WindowNumber(saved.x) and WindowNumber(saved.y) then
        frame:ClearAllPoints()
        frame:SetPoint(saved.point, UIParent, saved.relativePoint, saved.x, saved.y)
    end
    local function Stop(self)
        if not self.jmoWindowDragging or InCombatLockdown() then return end
        self:StopMovingOrSizing()
        self.jmoWindowDragging = nil
        local point, _, relativePoint, x, y = self:GetPoint()
        if not windowPoints[point] or not windowPoints[relativePoint] or
            not WindowNumber(x) or not WindowNumber(y) then return end
        JmoSuiteCharDB = JmoSuiteCharDB or {}
        JmoSuiteCharDB.windowPositions = JmoSuiteCharDB.windowPositions or {}
        JmoSuiteCharDB.windowPositions[key] = {point=point, relativePoint=relativePoint, x=x, y=y}
    end
    frame:SetScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        self.jmoWindowDragging = true
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", Stop)
    frame:HookScript("OnHide", Stop)
    -- Finish an interrupted drag once protected-state changes are allowed again.
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", function() Stop(frame) end)
end
function Suite.PrepareWindow(frame, name, customDragging)
    if frame.EnableMouse then frame:EnableMouse(true) end
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    if not customDragging then Suite.MakeWindowDraggable(frame, name) end
    UISpecialFrames = UISpecialFrames or {}
    for _, existing in ipairs(UISpecialFrames) do if existing == name then return end end
    UISpecialFrames[#UISpecialFrames + 1] = name
end
function Suite.AnchorReminder(frame, slot)
    if Suite.AttachReminder then Suite.AttachReminder(frame, slot) end
end
function Suite.PrepareReminderActions(frame)
    -- SecureHandlerStateTemplate owns hiding protected descendants in combat.
    -- Deliberately do not show on combat exit: each reminder rechecks its need.
    frame:SetAttribute("_onstate-combat", "if newstate == 'hide' then self:Hide() end")
    RegisterStateDriver(frame, "combat", "[combat] hide; show")
end
local panelBackdrop = {bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1}
function Suite.StylePanel(frame)
    frame.jmoOwned = true
    frame:SetBackdrop(panelBackdrop)
    frame:SetBackdropColor(0.018, 0.018, 0.018, 0.99)
    frame:SetBackdropBorderColor(0.22, 0.17, 0.075, 1)
    if not frame.jmoAccentLine then
        local line = frame:CreateTexture(nil, "BORDER")
        line:SetPoint("TOPLEFT", 1, -1); line:SetPoint("TOPRIGHT", -1, -1); line:SetHeight(1)
        line:SetColorTexture(0.55, 0.4, 0.1, 1)
        frame.jmoAccentLine = line
    end
end
local function NeutralTexture(texture, shade)
    if not texture then return end
    if texture.SetDesaturated then texture:SetDesaturated(true) end
    if texture.SetVertexColor then texture:SetVertexColor(shade, shade, shade, 1) end
end
local function Surface(widget, field)
    widget.jmoOwned = true
    local fill = widget:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    local edges = {}
    for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local edge = widget:CreateTexture(nil, "BORDER")
        if side == "TOP" or side == "BOTTOM" then
            edge:SetPoint(side .. "LEFT", 0, 0); edge:SetPoint(side .. "RIGHT", 0, 0); edge:SetHeight(1)
        else
            edge:SetPoint("TOP" .. side, 0, 0); edge:SetPoint("BOTTOM" .. side, 0, 0); edge:SetWidth(1)
        end
        edges[#edges + 1] = edge
    end
    local function Paint(hover)
        if Suite.CanChangeRegion and not Suite.CanChangeRegion(widget) then return end
        local primary = widget.jmoPrimary or widget.jmoSelected
        local disabled = widget.IsEnabled and not widget:IsEnabled()
        if disabled then fill:SetColorTexture(0.025, 0.025, 0.025, 1)
        elseif primary then fill:SetColorTexture(hover and 0.22 or 0.13, hover and 0.16 or 0.095, 0.025, 1)
        elseif hover then fill:SetColorTexture(0.075, 0.068, 0.045, 1)
        else fill:SetColorTexture(field and 0.018 or 0.045, field and 0.018 or 0.045, field and 0.018 or 0.045, 1) end
        for _, edge in ipairs(edges) do
            if disabled then edge:SetColorTexture(0.075, 0.075, 0.075, 1)
            elseif hover or primary then edge:SetColorTexture(hover and 0.8 or 0.48, hover and 0.58 or 0.35, 0.15, 1)
            else edge:SetColorTexture(0.13, 0.13, 0.12, 1) end
        end
        local label = widget.GetFontString and widget:GetFontString()
        if label then
            if disabled then label:SetTextColor(0.4, 0.4, 0.38, 1)
            elseif primary then label:SetTextColor(1, 0.84, 0.5, 1)
            else label:SetTextColor(0.92, 0.92, 0.9, 1) end
        end
    end
    widget.jmoPaint = Paint
    -- InputBox and UIPanelButton art is independent of their font strings.
    for _, key in ipairs({"Left", "Middle", "Mid", "Right"}) do
        local region = widget[key]
        if region and region.SetAlpha then region:SetAlpha(0) end
    end
    Paint(false)
    if widget.HookScript then
        widget:HookScript("OnEnter", function() Paint(true) end)
        widget:HookScript("OnLeave", function() Paint(false) end)
        if widget.HasScript and widget:HasScript("OnEnable") then widget:HookScript("OnEnable", function() Paint(false) end) end
        if widget.HasScript and widget:HasScript("OnDisable") then widget:HookScript("OnDisable", function() Paint(false) end) end
    end
end
function Suite.StylePrimaryButton(button)
    button.jmoPrimary = true
    if button.jmoPaint then button.jmoPaint(false) end
end
function Suite.SetButtonSelected(button, selected)
    button.jmoSelected = selected
    if button.jmoPaint then button.jmoPaint(false) end
end
function Suite.SetButtonTooltip(button, title, body)
    if not button.HookScript then return end
    button:HookScript("OnEnter", function(self)
        if InCombatLockdown() or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(type(title) == "function" and title() or title, 1, 0.84, 0.5)
        if body then GameTooltip:AddLine(body, 0.85, 0.85, 0.82, true) end
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end
function Suite.StyleCheckButton(button)
    for _, method in ipairs({"GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture"}) do
        local texture = button[method] and button[method](button)
        if texture then texture:SetAlpha(0) end
    end
    Surface(button, true)
    for _, method in ipairs({"GetCheckedTexture", "GetDisabledCheckedTexture"}) do
        local texture = button[method] and button[method](button)
        NeutralTexture(texture, method == "GetCheckedTexture" and 1 or 0.4)
        if texture and method == "GetCheckedTexture" then texture:SetVertexColor(0.9, 0.7, 0.28, 1) end
    end
    if button.Text then button.Text:SetTextColor(0.94, 0.94, 0.94, 1) end
end
function Suite.StyleSlider(slider)
    Surface(slider, true)
    if slider.NineSlice and slider.NineSlice.Hide then slider.NineSlice:Hide() end
    NeutralTexture(slider.GetThumbTexture and slider:GetThumbTexture(), 0.8)
    local name = slider.GetName and slider:GetName()
    if name then
        for _, suffix in ipairs({"Low", "High", "Text"}) do
            local label = _G[name .. suffix]
            if label then label:SetTextColor(0.94, 0.94, 0.94, 1) end
        end
    end
end
function Suite.StyleScrollFrame(scroll)
    local bar = scroll.ScrollBar
    if not bar then return end
    Surface(bar, true)
    NeutralTexture(bar.GetThumbTexture and bar:GetThumbTexture(), 0.8)
    for _, key in ipairs({"ScrollUpButton", "ScrollDownButton", "Back", "Forward"}) do
        local button = bar[key]
        if button then
            Surface(button, true)
            for _, method in ipairs({"GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture"}) do
                NeutralTexture(button[method] and button[method](button), 0.8)
            end
        end
    end
end
function Suite.CreateButton(name, parent, secure)
    local button = CreateFrame("Button", name, parent, secure and "UIPanelButtonTemplate,SecureActionButtonTemplate" or "UIPanelButtonTemplate")
    -- Forever requires an asset in the texture setters; nil is not a clear
    -- operation. Hide the existing state textures instead.
    for _, method in ipairs({"GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture"}) do
        local texture = button[method] and button[method](button)
        if texture then texture:SetAlpha(0) end
    end
    if button.SetNormalFontObject then button:SetNormalFontObject("GameFontHighlightSmall") end
    if button.SetHighlightFontObject then button:SetHighlightFontObject("GameFontHighlightSmall") end
    if button.SetDisabledFontObject then button:SetDisabledFontObject("GameFontDisableSmall") end
    Surface(button, false)
    return button
end
function Suite.CreateEditBox(name, parent)
    local box = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
    Surface(box, true)
    if box.SetTextInsets then box:SetTextInsets(7, 7, 0, 0) end
    if box.SetTextColor then box:SetTextColor(0.94, 0.94, 0.94, 1) end
    return box
end
function Suite.StyleIcon(texture, parent)
    texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local rim = parent:CreateTexture(nil, "OVERLAY")
    rim:SetAllPoints(texture)
    rim:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    rim:SetTexCoord(0.1875, 0.8125, 0.1875, 0.8125)
    rim:SetDesaturated(true)
    rim:SetVertexColor(0.06, 0.06, 0.06, 1)
end
