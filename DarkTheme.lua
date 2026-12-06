-- Jmo Suite's independent theme: recolor decorative textures, not unit data.
local _, Suite = ...
local enabled = false
local records = setmetatable({}, { __mode = "k" })
local textButtons = setmetatable({}, { __mode = "k" })
local gossipHooked = false
local questHooks = {}
local queued = false
local repaintAll, pendingRepaint = false, false
local events = CreateFrame("Frame")
local areas = {
    { "windows", "Windows and menus" },
    { "units", "Unit-frame, resource and cast-bar borders" },
    { "actions", "Action bars and button borders" },
    { "auras", "Buff borders" },
    { "bags", "Bag windows" },
    { "tooltips", "Tooltip borders" },
    { "xp", "XP and reputation bar borders" },
    { "chat", "Chat backgrounds, tabs and typing box" },
}
local DARKNESS = 75
local roots = {
    windows = { "CharacterFrame", "SpellBookFrame", "PlayerSpellsFrame", "QuestFrame",
        "QuestLogFrame", "WorldMapFrame", "QuestMapFrame", "QuestInfoFrame", "GameMenuFrame", "SettingsPanel",
        "InterfaceOptionsFrame", "FriendsFrame", "GossipFrame", "MerchantFrame",
        "MailFrame", "AuctionFrame", "AuctionHouseFrame", "BankFrame", "LootFrame",
        "ClassTrainerFrame", "TradeSkillFrame", "CraftFrame", "ProfessionsFrame", "TradeFrame",
        "PVEFrame", "LFGParentFrame", "HelpFrame", "DressUpFrame", "InspectFrame" },
    units = { "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "PartyFrame",
        "TargetFrameToT", "FocusFrameToT", "PersonalResourceDisplayFrame",
        "PlayerCastingBarFrame", "CastingBarFrame", "PetCastingBarFrame", "PetCastingBar",
        "TargetFrameSpellBar", "FocusFrameSpellBar" },
    actions = { "MainActionBar", "MainMenuBar", "MicroMenu", "BagsBar", "StanceBar", "StanceBarFrame", "ShapeshiftBarFrame" },
    auras = { "BuffFrame", "DebuffFrame" },
    bags = { "ContainerFrameCombinedBags" },
    tooltips = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" },
    xp = { "StatusTrackingBarManager", "MainStatusTrackingBarContainer",
        "SecondaryStatusTrackingBarContainer", "MainMenuExpBar", "ReputationWatchBar" },
    chat = { "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton" },
}
local xpArtwork = { "BarFrameTexture", "StandaloneFrameTextureLeftCapTop",
    "StandaloneFrameTextureRightCapTop", "StandaloneFrameTextureLeftCapBottom",
    "StandaloneFrameTextureRightCapBottom" }
for index = 1, 5 do xpArtwork[#xpArtwork + 1] = "StandaloneFrameTexture" .. index end
for index = 1, 4 do xpArtwork[#xpArtwork + 1] = "MainMenuBarFrameTexture" .. index end
local chatArtwork = { "Background", "TopLeftTexture", "TopRightTexture", "BottomLeftTexture",
    "BottomRightTexture", "LeftTexture", "RightTexture", "TopTexture", "BottomTexture" }
local decorationKeys = { "Border", "border", "BorderArt", "TextBorder", "Background", "Bg", "bgTexture",
    "FrameTexture", "LeftEndCap", "RightEndCap", "TopEdge", "BottomEdge",
    "LeftEdge", "RightEdge", "TopLeftCorner", "TopRightCorner",
    "BottomLeftCorner", "BottomRightCorner" }
local ignoredArtwork = { "portrait", "highlight", "selection", "selected", "aggro",
    "threat", "barfill", "bar-fill", "statusbar", "spell-icon", "shield" }
local decorativeArtwork = { "border", "background", "nineslice", "frametexture", "endcap", "corner", "edge" }
local chatSuffixes = { "", "Tab", "EditBox", "ButtonFrame" }
local chatSegments = { "Left", "Middle", "Mid", "Right" }
local castOwners = { "TargetFrame", "FocusFrame" }
local actionPrefixes = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
    "MultiBarLeftButton", "MultiBarRightButton", "MultiBar5Button", "MultiBar6Button",
    "MultiBar7Button", "PetActionButton", "StanceButton", "StanceBarButton", "ShapeshiftButton" }
local questFunctions = { "QuestInfo_Display", "QuestMapFrame_ShowQuestDetails" }
local themeEvents = {"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ADDON_LOADED", "UPDATE_CHAT_WINDOWS", "UNIT_AURA",
    "GOSSIP_SHOW", "QUEST_GREETING", "NAME_PLATE_UNIT_ADDED", "UPDATE_SHAPESHIFT_FORMS", "UPDATE_SHAPESHIFT_FORM"}
-- These shared text regions move between NPC windows and deeply nested map
-- details. Track them directly instead of relying on the frame scan's depth.
local questText = {
    header = { "QuestInfoTitleHeader", "QuestInfoDescriptionHeader", "QuestInfoObjectivesHeader" },
    body = { "QuestInfoDescriptionText", "QuestInfoObjectivesText", "QuestInfoGroupSize",
        "QuestInfoRewardText", "QuestInfoTimerText", "QuestInfoSpellObjectiveLearnLabel" },
}

local function Readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function Accessible(object)
    local kind = type(object)
    return (kind == "table" or kind == "userdata") and
        (not object.IsForbidden or not object:IsForbidden())
end

local function Active(area)
    return enabled and (area ~= "nameplates" or not Suite.NameplatesEnabled or Suite.NameplatesEnabled())
end

local function NeedsWhiteText(r, g, b)
    return (r < 0.45 and g < 0.45 and b < 0.45) or
        math.max(r, g, b) - math.min(r, g, b) <= 0.1
end

local function ReadableText(text)
    -- Embedded colors override SetTextColor, including Blizzard's quest titles.
    text = text:gsub("|c(%x%x)(%x%x)(%x%x)(%x%x)", function(alpha, red, green, blue)
        if NeedsWhiteText(tonumber(red, 16) / 255, tonumber(green, 16) / 255, tonumber(blue, 16) / 255) then
            return "|c" .. alpha .. "ffffff"
        end
        return "|c" .. alpha .. red .. green .. blue
    end)
    return text:gsub("|cnBLACK_FONT_COLOR:", "|cffffffff")
end

local function Paint(texture, record)
    if record.painting then return end
    if not Suite.CanChangeRegion(texture) or InCombatLockdown() then
        record.pending, pendingRepaint = true, true
        return
    end
    record.pending = false
    record.painting = true
    if record.text then
        local dark = Active(record.area) and DARKNESS > 0
        local r, g, b = record.r, record.g, record.b
        if dark and record.questRole == "header" then
            r, g, b = 1, 0.82, 0
        elseif dark and (record.questRole == "body" or NeedsWhiteText(r, g, b)) then
            r, g, b = 1, 1, 1
        end
        local cr, cg, cb, ca = texture:GetTextColor()
        if not Readable(cr) or not Readable(cg) or not Readable(cb) or not Readable(ca) or
            cr ~= r or cg ~= g or cb ~= b or ca ~= record.a then texture:SetTextColor(r, g, b, record.a) end
        record.paintedR, record.paintedG, record.paintedB = r, g, b
        record.textThemed = dark
        local current = texture:GetText()
        if Readable(current) and type(current) == "string" then
            if current ~= record.themedText then record.originalText = current end
            if record.textSource ~= record.originalText or record.textMode ~= dark then
                record.textSource, record.textMode = record.originalText, dark
                record.convertedText = dark and ReadableText(record.originalText) or record.originalText
            end
            local desired = record.convertedText
            record.themedText = dark and desired or nil
            if desired ~= current then texture:SetText(desired) end
        end
    else
        if record.auraRim then
            local desired = Active(record.area) and DARKNESS > 0 and 1 or 0
            local alpha = texture:GetAlpha()
            if not Readable(alpha) or alpha ~= desired then texture:SetAlpha(desired) end
        end
        local r, g, b, desaturated = record.r, record.g, record.b, record.desaturated
        if Active(record.area) and DARKNESS > 0 then
            r = 1 - DARKNESS / 100
            g, b, desaturated = r, r, true
        end
        local currentDesaturation = texture:IsDesaturated()
        if not Readable(currentDesaturation) or currentDesaturation ~= desaturated then texture:SetDesaturated(desaturated) end
        local cr, cg, cb, ca = texture:GetVertexColor()
        if not Readable(cr) or not Readable(cg) or not Readable(cb) or not Readable(ca) or
            cr ~= r or cg ~= g or cb ~= b or ca ~= record.a then texture:SetVertexColor(r, g, b, record.a) end
    end
    record.painting = false
end

local function Track(texture, area)
    if records[texture] then Paint(texture, records[texture]); return end
    if not Suite.CanChangeRegion(texture) or not texture.IsObjectType or not texture:IsObjectType("Texture") then return end
    local r, g, b, a = texture:GetVertexColor()
    if not Readable(r) or not Readable(g) or not Readable(b) or not Readable(a) then return end
    local desaturated = texture:IsDesaturated()
    if not Readable(desaturated) then return end
    local record = { area = area, r = r, g = g, b = b, a = a, desaturated = desaturated }
    records[texture] = record
    hooksecurefunc(texture, "SetVertexColor", function(self, red, green, blue, alpha)
        if record.painting or not Accessible(self) then return end
        if not Readable(red) or not Readable(green) or not Readable(blue) or not Readable(alpha) then return end
        record.r, record.g, record.b, record.a = red, green, blue, alpha or 1
        if Active(area) then Paint(self, record) end
    end)
    hooksecurefunc(texture, "SetDesaturated", function(self, value)
        if record.painting or not Readable(value) then return end
        record.desaturated = value
        if Active(area) then Paint(self, record) end
    end)
    hooksecurefunc(texture, "SetAtlas", function(self)
        if Active(area) then Paint(self, record) end
    end)
    hooksecurefunc(texture, "SetTexture", function(self)
        if Active(area) then Paint(self, record) end
    end)
    Paint(texture, record)
end

local function TrackText(text, area, questRole)
    if records[text] then
        if questRole then records[text].questRole = questRole end
        Paint(text, records[text])
        return
    end
    if not Suite.CanChangeRegion(text) then return end
    local r, g, b, a = text:GetTextColor()
    if not Readable(r) or not Readable(g) or not Readable(b) or not Readable(a) then return end
    local record = { area = area, text = true, questRole = questRole, r = r, g = g, b = b, a = a }
    records[text] = record
    hooksecurefunc(text, "SetTextColor", function(self, red, green, blue, alpha)
        if record.painting or not Accessible(self) then return end
        if not Readable(red) or not Readable(green) or not Readable(blue) or not Readable(alpha) then return end
        record.r, record.g, record.b, record.a = red, green, blue, alpha or 1
        if Active(area) then Paint(self, record) end
    end)
    local function UpdateText(self)
        if not record.painting and Active(area) then Paint(self, record) end
    end
    hooksecurefunc(text, "SetText", UpdateText)
    hooksecurefunc(text, "SetFormattedText", UpdateText)
    local function UpdateStyle()
        if record.painting or not Accessible(text) then return end
        local red, green, blue, alpha = text:GetTextColor()
        if not Readable(red) or not Readable(green) or not Readable(blue) or not Readable(alpha) then return end
        -- Setting a button's highlight font need not change its current font.
        -- Keep the original color if we are just reading our own correction.
        if not (record.textThemed and red == record.paintedR and green == record.paintedG and blue == record.paintedB) then
            record.r, record.g, record.b, record.a = red, green, blue, alpha
        end
        if Active(area) then Paint(text, record) end
    end
    hooksecurefunc(text, "SetFontObject", UpdateStyle)
    local button = text:GetParent()
    if Accessible(button) and button.GetFontString and button:GetFontString() == text and not textButtons[button] then
        textButtons[button] = true
        -- Button methods change the FontString internally without calling its
        -- hooked Lua methods. Use method post-hooks, never Blizzard scripts.
        hooksecurefunc(button, "SetText", function() UpdateText(text) end)
        hooksecurefunc(button, "SetFormattedText", function() UpdateText(text) end)
        for _, method in ipairs({ "SetNormalFontObject", "SetHighlightFontObject", "SetDisabledFontObject" }) do
            if button[method] then hooksecurefunc(button, method, UpdateStyle) end
        end
    end
    Paint(text, record)
end

local function Decorative(texture)
    if not Accessible(texture) or not texture.GetAtlas then return false end
    local atlas, name = texture:GetAtlas(), texture:GetName()
    if not Readable(atlas) or not Readable(name) then return false end
    -- Personal resource bars use an anonymous texture for their bright frame.
    -- Tint this exact background atlas; the similarly named fill stays colored.
    if atlas and atlas:lower() == "ui-hud-cooldownmanager-bar-bg" then return true end
    local identifier = ((atlas or "") .. " " .. (name or "")):lower()
    for _, excluded in ipairs(ignoredArtwork) do
        if identifier:find(excluded, 1, true) then return false end
    end
    for _, part in ipairs(decorativeArtwork) do
        if identifier:find(part, 1, true) then return true end
    end
    return false
end

local Refresh
local fullDirty = true
local dirtyAreas, dirtyRoots, dirtyUnits = {}, setmetatable({}, {__mode = "k"}), {}
local scannedFrames = setmetatable({}, {__mode = "k"})
local scanEpoch = 0
local auraRims = setmetatable({}, {__mode = "k"})
local auraHooked = false
local function Schedule()
    if not enabled and not repaintAll then return end
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        Refresh()
    end)
end

local function QueueRefresh(frame, area)
    if not enabled and not repaintAll then return end
    if Accessible(frame) and frame.GetRegions then
        dirtyRoots[frame] = area or "windows"
    else
        fullDirty = true
    end
    Schedule()
end

local function QueueArea(area)
    if not Active(area) then return end
    dirtyAreas[area] = true
    Schedule()
end
Suite.RefreshNameplateTheme=function() repaintAll=true; QueueRefresh() end

local function ShouldScan(area)
    return Active(area) and (fullDirty or dirtyAreas[area])
end

local Scan
local function ScanRegions(area, fill, debuffBorder, ...)
    for index = 1, select("#", ...) do
        local region = select(index, ...)
        if region == debuffBorder then
            -- Native debuff colors convey dispel type and must stay readable.
        elseif records[region] then
            Paint(region, records[region])
        elseif Accessible(region) and (area == "windows" or area == "bags") and region:IsObjectType("FontString") then
            TrackText(region, area)
        elseif region ~= fill and Decorative(region) then
            Track(region, area)
        end
    end
end
local function ScanChildren(area, depth, buttonBorders, ...)
    for index = 1, select("#", ...) do Scan(select(index, ...), area, depth + 1, buttonBorders) end
end
Scan = function(frame, area, depth, buttonBorders)
    if not Accessible(frame) or depth > 7 or not frame.GetRegions then return end
    -- Leave the player's debuff artwork and type indicators entirely native.
    if frame == DebuffFrame then return end
    -- Jmo controls already have deliberate accent, muted and disabled states.
    -- Native-window contrast correction must not turn their labels all white.
    if frame.jmoOwned then return end
    if scannedFrames[frame] == scanEpoch then return end
    scannedFrames[frame] = scanEpoch
    local fill = frame.GetStatusBarTexture and frame:GetStatusBarTexture()
    if area == "auras" then
        -- Only native button artwork: never inspect aura IDs, timing or stacks.
        Track(frame.TempEnchantBorder, area)
        if Suite.CanChangeRegion(frame) and frame:IsObjectType("Button") and
            Accessible(frame.Icon) and frame.Icon:IsObjectType("Texture") and not auraRims[frame] then
            local rim = frame:CreateTexture(nil, "BORDER")
            rim:SetAllPoints(frame.Icon)
            rim:SetTexture("Interface\\Buttons\\UI-Quickslot2")
            rim:SetTexCoord(0.1875, 0.8125, 0.1875, 0.8125)
            auraRims[frame] = rim
            Track(rim, area)
            if records[rim] then records[rim].auraRim = true; Paint(rim, records[rim]) end
        end
    end
    if area == "actions" then
        -- Stance buttons can be anonymous children rather than StanceButtonN globals.
        -- Micro-menu normal textures contain the actual symbols, not just borders.
        buttonBorders = buttonBorders or frame == StanceBar or frame == StanceBarFrame or frame == ShapeshiftBarFrame
        if buttonBorders and frame.GetNormalTexture then Track(frame:GetNormalTexture(), area) end
        for _, key in ipairs({"BackgroundArtLeft", "BackgroundArtMiddle", "BackgroundArtRight"}) do
            Track(frame[key], area)
        end
    end
    if area == "xp" then
        for _, key in ipairs(xpArtwork) do Track(frame[key], area) end
    end
    for _, key in ipairs(decorationKeys) do
        local texture = frame[key]
        if texture ~= fill and texture ~= frame.DebuffBorder and Accessible(texture) and texture.GetObjectType and texture:GetObjectType() == "Texture" then
            Track(texture, area)
        end
    end
    ScanRegions(area, fill, frame.DebuffBorder, frame:GetRegions())
    ScanChildren(area, depth, buttonBorders, frame:GetChildren())
end

Refresh = function()
    if not JmoSuiteDB then return end
    if InCombatLockdown() then return end
    if Suite.RefreshManaBarTheme then Suite.RefreshManaBarTheme() end
    if Suite.RefreshIndicatorTheme then Suite.RefreshIndicatorTheme() end
    scanEpoch = scanEpoch + 1
    if not auraHooked and AuraFrameMixin and AuraFrameMixin.UpdateAuraButtons then
        auraHooked = true
        hooksecurefunc(AuraFrameMixin, "UpdateAuraButtons", function() QueueArea("auras") end)
    end
    for _, name in ipairs(questFunctions) do
        if not questHooks[name] and type(_G[name]) == "function" then
            questHooks[name] = true
            hooksecurefunc(name, function() QueueRefresh(QuestMapFrame or QuestFrame, "windows") end)
        end
    end
    if not gossipHooked and Accessible(GossipFrame) and GossipFrame.RegisterFontString then
        gossipHooked = true
        hooksecurefunc(GossipFrame, "RegisterFontString", function(_, text)
            if Accessible(text) then TrackText(text, "windows") end
            QueueRefresh(GossipFrame, "windows")
        end)
        if GossipFrame.Update then hooksecurefunc(GossipFrame, "Update", function() QueueRefresh(GossipFrame, "windows") end) end
    end
    if enabled then
        for _, entry in ipairs(areas) do
            local area = entry[1]
            local names = roots[area]
            if ShouldScan(area) then
                for _, name in ipairs(names) do Scan(_G[name], area, 0) end
            end
        end
        if ShouldScan("units") then
            for _, name in ipairs(castOwners) do
                local owner = _G[name]
                if Accessible(owner) then Scan(owner.spellbar or owner.castBar, "units", 0) end
            end
            -- Nameplate cast bars are pooled and may not exist at login.
            if Active("nameplates") and C_NamePlate and C_NamePlate.GetNamePlates then
                for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
                    if Accessible(plate) and Accessible(plate.UnitFrame) then
                        local frame = plate.UnitFrame
                        local container = frame.CastBarsContainer
                        if Accessible(container) then Scan(container.castBar, "nameplates", 0) end
                        Scan(frame.castBar, "nameplates", 0)
                    end
                end
            end
        end
        local windowDirty = ShouldScan("windows")
        for frame, area in pairs(dirtyRoots) do
            if Active(area) then Scan(frame, area, 0) end
            if area == "windows" then windowDirty = true end
        end
        if Active("units") and Active("nameplates") then
            for unit in pairs(dirtyUnits) do
                local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)
                if Accessible(plate) and Accessible(plate.UnitFrame) then
                    local frame = plate.UnitFrame
                    local container = frame.CastBarsContainer
                    if Accessible(container) then Scan(container.castBar, "nameplates", 0) end
                    Scan(frame.castBar, "nameplates", 0)
                end
            end
        end
        if windowDirty and Active("windows") then
            for role, names in pairs(questText) do
                for _, name in ipairs(names) do
                    local text = _G[name]
                    if Accessible(text) and text.IsObjectType and text:IsObjectType("FontString") then
                        TrackText(text, "windows", role)
                    end
                end
            end
        end
        for index = 1, 13 do
            if ShouldScan("bags") then Scan(_G["ContainerFrame" .. index], "bags", 0) end
        end
        if ShouldScan("chat") then
            for index = 1, (NUM_CHAT_WINDOWS or 10) do
                local name = "ChatFrame" .. index
                for _, suffix in ipairs(chatSuffixes) do
                    local frameName = name .. suffix
                    local frame = _G[frameName]
                    Scan(frame, "chat", 0)
                    for _, key in ipairs(chatArtwork) do
                        if Accessible(frame) then Track(frame[key], "chat") end
                        Track(_G[frameName .. key], "chat")
                    end
                    if suffix == "Tab" or suffix == "EditBox" then
                        for _, key in ipairs(chatSegments) do
                            if Accessible(frame) then Track(frame[key], "chat") end
                            Track(_G[frameName .. key], "chat")
                        end
                    end
                end
            end
        end
        for index = 1, 4 do
            if ShouldScan("units") then
                Scan(_G["PartyMemberFrame" .. index], "units", 0)
                local member = PartyFrame and PartyFrame["MemberFrame" .. index]
                if Accessible(member) then Track(member.Texture, "units") end
            end
        end
        if ShouldScan("actions") then
            for _, prefix in ipairs(actionPrefixes) do
                for index = 1, 12 do
                    local button = _G[prefix .. index]
                    if Accessible(button) and button.GetNormalTexture then Track(button:GetNormalTexture(), "actions") end
                end
            end
        end
    end
    if repaintAll or pendingRepaint then
        for texture, record in pairs(records) do
            if repaintAll or record.pending then Paint(texture, record) end
        end
    end
    repaintAll, pendingRepaint, fullDirty = false, false, false
    wipe(dirtyAreas)
    wipe(dirtyRoots)
    wipe(dirtyUnits)
end

Suite.RegisterFeature("darkTheme", "Dark UI theme",
    "Apply the dark theme to all supported windows, action bars, buff borders, unit frames, bags, tooltips and chat. Debuff indicators retain their native colors. Changes during combat apply afterward.",
    function(value)
        enabled = value
        events:UnregisterAllEvents()
        if enabled then for _, event in ipairs(themeEvents) do events:RegisterEvent(event) end end
        JmoSuiteDB.darkThemeAreas, JmoSuiteDB.darkThemeDarkness = nil, nil
        repaintAll = true
        QueueRefresh()
    end)

events:SetScript("OnEvent", function(_, event, unit)
    if not enabled then return end
    if event == "NAME_PLATE_UNIT_ADDED" then
        if not Active("units") or not Active("nameplates") then return end
        dirtyUnits[unit] = true
        Schedule()
    elseif event == "UNIT_AURA" then
        if not Readable(unit) or unit ~= "player" or not Active("auras") then return end
        dirtyAreas.auras = true
        if not InCombatLockdown() then Schedule() end
    elseif event == "GOSSIP_SHOW" then
        QueueRefresh(GossipFrame, "windows")
    elseif event == "QUEST_GREETING" then
        QueueRefresh(QuestFrame, "windows")
    elseif event == "UPDATE_CHAT_WINDOWS" then
        QueueArea("chat")
    elseif event == "UPDATE_SHAPESHIFT_FORMS" or event == "UPDATE_SHAPESHIFT_FORM" then
        QueueArea("actions")
    elseif event == "PLAYER_REGEN_ENABLED" then
        -- Native unit/resource widgets may have been created during combat.
        if Active("units") then dirtyAreas.units = true end
        if Active("actions") then dirtyAreas.actions = true end
        if Active("auras") then dirtyAreas.auras = true end
        if pendingRepaint or fullDirty or next(dirtyRoots) or next(dirtyAreas) or next(dirtyUnits) then Schedule() end
    else
        QueueRefresh()
    end
end)
if FCF_OpenNewWindow then hooksecurefunc("FCF_OpenNewWindow", function() QueueArea("chat") end) end
if FCF_OpenTemporaryWindow then hooksecurefunc("FCF_OpenTemporaryWindow", function() QueueArea("chat") end) end
-- Some non-forbidden Blizzard frames still forbid replacing their scripts.
-- Refresh after window/bag functions instead of hooking each frame's OnShow.
if ShowUIPanel then
    hooksecurefunc("ShowUIPanel", function(frame)
        if type(frame) == "string" then frame = _G[frame] end
        QueueRefresh(frame, "windows")
    end)
end
for _, name in ipairs({ "ToggleAllBags", "OpenAllBags", "ToggleBag" }) do
    if type(_G[name]) == "function" then hooksecurefunc(name, function() QueueArea("bags") end) end
end
