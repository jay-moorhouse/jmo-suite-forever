-- Searchable, task-oriented settings. Widgets are reused when switching categories.
local _, Suite = ...
local groups = {
    {"appearance", "Appearance"}, {"reminders", "Reminders"},
    {"combat", "Combat"}, {"gathering", "Gathering"},
}
local meta = {
    darkTheme={"appearance", "Dark theme", "One consistent dark theme for windows, bars, buff borders, bags, tooltips and chat."},
    squareMinimap={"appearance", "Square minimap", "A clean square frame for the minimap."},
    lootRollPosition={"appearance", "Loot roll position", "Default: centered one-third up the screen. Drag the Loot rolls handle in Edit Mode to move it; saved per character. Pauses while LootRollMover is enabled.", "Move / preview", "OpenLootRollEditor"},
    actionBarMana={"appearance", "Show resource bar", "Show the movable mana / rage bar and separate pulsing food/drink countdown circles. Position is saved per character.", "Move / resize", "OpenManaBarEditor"},
    healthEdge={"appearance", "Health / mana markers", "Edge markers on nameplate health and personal mana bars. Plate markers pause with the nameplate master switch."},
    foodReminder={"reminders", "Well Fed", "Suggests buff food from your bags. Click Eat to use it."},
    wellFedAlert={"reminders", "Well Fed gained alert", "A small gold popup when Well Fed is newly gained. Fades after a few seconds; no alert for buffs already present at login."},
    campReminder={"reminders", "Camp Benefits", "Reminds you to rest at a campfire and shows progress while resting."},
    classBuffReminder={"reminders", "Class buffs", "Shows missing learned self buffs. Click Cast buff to apply the next one."},
    weaponStoneReminder={"reminders", "Weapon stones", "Suggests a suitable carried stone for each unenhanced weapon, with click-to-apply buttons."},
    mageReagentReminder={"reminders", "Mage travel reagents", "Warns when learned teleport or portal spells have no carried reagents."},
    trackingReminder={"gathering", "Gathering tracking", "Reminds you only when neither mode is on. Click Herbs or Minerals to choose which to track."},
    questSparkles={"gathering", "Quest sparkles", "Keeps Blizzard's quest-item sparkle enabled. Removing this effect can require restarting WoW."},
    herbSparkles={"gathering", "Herb sparkles", "Green glints on an existing herb interaction plate. Jmo does not enable targeting or create plates; no glint appears unless the game already supplies one."},
    oreSparkles={"gathering", "Ore sparkles", "Gold glints on an existing ore interaction plate. Observes the game's targeting without changing it; hidden in combat."},
    portraitCombat={"combat", "Portrait combat badge", "A clear COMBAT badge beneath your portrait."},
    actionRange={"combat", "Out-of-range spell coloring", "Spell icons turn red when your enemy target is out of range. In-range spells retain Blizzard's normal mana and usability colors."},
    battleShoutAlert={"combat", "Battle Shout warning", "Warriors: a pulsing icon while Battle Shout is missing in combat. All ranks and any caster count.", "Move / preview", "OpenBattleShoutEditor"},
    procAlerts={"combat", "Warrior proc alerts", "Glowing Overpower and Victory Rush icons while their native proc or reactive usability signal is active. Position is saved per character.", "Move / preview", "OpenProcAlertEditor"},
    nameplateModifications={"combat", "Nameplate modifications", "Master switch: disable all Jmo plate styling, opacity, friendly names/bars, widths, markers and DR icons. Gathering sparkles pause too. Individual choices are remembered."},
    activeIndicators={"combat", "Active buff indicators", "Choose buffs to display in columns beside your character, including buffs cast by other players.", "Choose buffs", "OpenActiveIndicators"},
    nameplateDR={"combat", "Diminishing returns", "Tracks crowd-control DR below enemy nameplates. Grey ~ timers are estimates, not confirmed aura timing.", "Configure", "OpenDRSettings"},
    partyClassIcons={"combat", "Friendly names / health bars", "Class icons above party members and a keybinding to switch friendly names or health bars."},
    halfWidthFriendlyPlates={"combat", "Compact friendly health bars", "Reduces friendly health-bar width while preserving names and icons."},
    partyTargets={"combat", "Party target arrows", "Shows which enemies your party members are targeting."},
}
function Suite.BuildOptions(panel, features, setEnabled)
    local category, query, rows, tabs = "all", "", {}, {}
    local function Label(parent, text, font)
        local label = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
        label:SetText(text); label:SetJustifyH("LEFT")
        return label
    end
    local title = Label(panel, "Jmo Suite", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 18, -18); Suite.AccentText(title)
    local intro = Label(panel, "Your UI, without the clutter. Changes save immediately.")
    intro:SetPoint("TOPLEFT", 18, -45)
    local search = Suite.CreateEditBox("JmoSuiteSettingsSearch", panel)
    search:SetPoint("TOPLEFT", 18, -76); search:SetPoint("TOPRIGHT", -100, -76); search:SetHeight(26)
    if search.SetAutoFocus then search:SetAutoFocus(false) end
    local hint = Label(panel, "Search settings and tools", "GameFontDisableSmall")
    hint:SetPoint("LEFT", search, "LEFT", 8, 0)
    local clear = Suite.CreateButton(nil, panel)
    clear:SetSize(70, 26); clear:SetPoint("TOPRIGHT", -18, -76); clear:SetText("Clear")
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -150); scroll:SetPoint("BOTTOMRIGHT", -30, 12)
    Suite.StyleScrollFrame(scroll)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(560, 100); scroll:SetScrollChild(content)
    local allWidgets = {}
    local function Keep(widget) allWidgets[#allWidgets+1]=widget; return widget end
    local sections = {}
    local function Section(key, text)
        local label = Keep(Label(content, text, "GameFontNormal")); Suite.AccentText(label)
        sections[key]=label
    end
    Section("start", "Get started")
    for _, group in ipairs(groups) do Section(group[1], group[2]) end
    Section("tools", "Tools and shortcuts")
    local start = Keep(Label(content, "New here? Review the recommended settings or import the shared Edit Mode layout."))
    start:SetPoint("RIGHT", content, "RIGHT", -18, 0)
    local actions = {}
    local function Action(label, method, primary)
        local button = Keep(Suite.CreateButton(nil, content))
        button:SetSize(235, 28); button:SetText(label)
        button.searchText=(label .. " " .. (type(method)=="string" and method or "")):lower()
        if primary then Suite.StylePrimaryButton(button) end
        button:SetScript("OnClick", function()
            if InCombatLockdown() then print("Jmo Suite: use settings actions after combat."); return end
            if type(method)=="function" then method() elseif Suite[method] then Suite[method]() end
        end)
        actions[#actions+1]=button
        return button
    end
    local setup = Action("Recommended settings", "OpenQuickSetup", true)
    local layout = Action("Import Jmo layout", "ImportJmoLayout")
    local utilities = {
        Action("Open Edit Mode", "OpenEditMode"), Action("Help / harm macro builder", "OpenMacroBuilder"),
        Action("What's New", "OpenUpdateNotes"), Action("Toggle swing timer", function() SlashCmdList.JMOSUITESWING("") end),
        Action("Pause reminders for 5 min", "SnoozeReminders"), Action("Resume reminders", function() Suite.ResumeReminders(true) end),
        Action("Preview DR icons", function()
            if Suite.CloseOptions then Suite.CloseOptions() end
            if Suite.HandleDRCommand then Suite.HandleDRCommand("test") end
        end),
        Action("Reload UI", function() SlashCmdList.JMOSUITERELOAD() end),
        Action("Clear chat window", function() SlashCmdList.JMOSUITECLEAR() end),
        Action("Move reminder window", "OpenReminderWindow"),
    }
    local opacity = Keep(CreateFrame("Frame", nil, content))
    opacity:SetPoint("RIGHT", content, "RIGHT", -18, 0); opacity:SetHeight(148)
    if Suite.CreateOpacityOptions then Suite.CreateOpacityOptions(opacity, 0) end
    local footer = Keep(Label(content, "Use /jmo at any time. Configure features using the buttons beside them.\nReminder cards hide in combat. Grey DR timers are estimates.\nNameplate changes pause together using the master switch under Combat."))
    footer:SetPoint("RIGHT", content, "RIGHT", -18, 0)
    local empty = Keep(Label(content, "No matching features or tools. Try another search or choose All."))
    for _, feature in ipairs(features) do
        local spec = meta[feature.key] or {"combat", feature.label, feature.description}
        local row = Keep(CreateFrame("Frame", nil, content)); row:SetPoint("RIGHT", content, "RIGHT", -18, 0)
        local check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        check:SetPoint("TOPLEFT", 0, 0); check:SetSize(26, 26); Suite.StyleCheckButton(check)
        check.Text:SetText(spec[2]); check:SetChecked(JmoSuiteDB[feature.key])
        local description = Label(row, spec[3]); description:SetPoint("TOPLEFT", 34, -30)
        description:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        description:SetTextColor(0.72, 0.72, 0.68, 1)
        local configure
        if spec[4] then
            configure = Suite.CreateButton(nil, row)
            configure:SetSize(126, 24); configure:SetPoint("TOPRIGHT", -4, -1); configure:SetText(spec[4])
            configure:SetScript("OnClick", function()
                if InCombatLockdown() then print("Jmo Suite: configure this feature after combat."); return end
                if Suite.IsNameplateFeature and Suite.IsNameplateFeature(feature.key) and not Suite.NameplatesEnabled() then
                    print("Jmo Suite: enable Nameplate modifications first."); return
                end
                if (spec[5]=="OpenManaBarEditor" or spec[5]=="OpenBattleShoutEditor" or spec[5]=="OpenProcAlertEditor" or spec[5]=="OpenLootRollEditor") and Suite.CloseOptions then Suite.CloseOptions() end
                if Suite[spec[5]] then Suite[spec[5]]() end
            end)
        end
        rows[#rows+1]={frame=row, check=check, description=description, feature=feature, spec=spec, configure=configure}
        check:SetScript("OnClick", function(self)
            if InCombatLockdown() then self:SetChecked(JmoSuiteDB[feature.key]); print("Jmo Suite: change features after combat."); return end
            setEnabled(feature, self:GetChecked())
        end)
    end
    table.sort(rows, function(a,b)
        if a.feature.key=="nameplateModifications" or b.feature.key=="nameplateModifications" then return a.feature.key=="nameplateModifications" and b.feature.key~="nameplateModifications" end
        return a.spec[2] < b.spec[2]
    end)
    local function Place(widget, y, x)
        widget:ClearAllPoints(); widget:SetPoint("TOPLEFT", x or 18, -y)
        -- Width follows the panel, so text wraps naturally at different UI scales.
        if widget == start or widget == footer or widget == opacity then widget:SetPoint("RIGHT", content, "RIGHT", -18, 0) end
        widget:Show()
    end
    local function Render(resetScroll)
        for _, widget in ipairs(allWidgets) do widget:Hide() end
        for _, tab in ipairs(tabs) do Suite.SetButtonSelected(tab, tab.category==category) end
        local y, count = 8, 0
        if query=="" and (category=="all" or category=="tools") then
            Place(sections.start,y); y=y+28
            Place(start,y); y=y+math.max(32,start:GetStringHeight()+12)
            Place(setup,y); Place(layout,y,263); y=y+48
        end
        for _, group in ipairs(groups) do
            local shown = false
            for _, row in ipairs(rows) do
                local matches = (query~="" or category=="all" or category==group[1]) and row.spec[1]==group[1] and
                    (query=="" or (row.spec[2].." "..row.spec[3].." "..row.feature.label):lower():find(query,1,true))
                if matches then
                    if not shown then Place(sections[group[1]],y); y=y+28; shown=true end
                    Place(row.frame,y); row.frame:SetPoint("RIGHT", content, "RIGHT", -18, 0)
                    row.check:SetChecked(JmoSuiteDB[row.feature.key])
                    local suspended = Suite.IsNameplateFeature and Suite.IsNameplateFeature(row.feature.key) and not Suite.NameplatesEnabled()
                    if row.check.SetEnabled then row.check:SetEnabled(not suspended) end
                    if row.configure and row.configure.SetEnabled then row.configure:SetEnabled(not suspended) end
                    row.description:SetText(row.spec[3] .. (suspended and "\n|cffcc9426Paused: Nameplate modifications is off.|r" or ""))
                    local height=math.max(72, row.description:GetStringHeight()+46)
                    row.frame:SetHeight(height); y=y+height; count=count+1
                end
            end
            if shown then y=y+12 end
        end
        if query=="" and (category=="all" or category=="tools" or category=="reminders") then
            Place(sections.tools,y); y=y+28
            local index=0
            for _, button in ipairs(utilities) do
                if category~="reminders" or button==utilities[5] or button==utilities[6] or button==utilities[10] then
                    Place(button,y+math.floor(index/2)*36,18+(index%2)*245); index=index+1
                end
            end
            y=y+math.ceil(index/2)*36+18
        end
        if query~="" then
            local index=0
            for _, button in ipairs(actions) do
                if button.searchText:find(query,1,true) then
                    if index==0 then Place(sections.tools,y); y=y+28 end
                    Place(button,y+math.floor(index/2)*36,18+(index%2)*245)
                    index=index+1; count=count+1
                end
            end
            if index>0 then y=y+math.ceil(index/2)*36+18 end
        end
        if query=="" and (category=="all" or category=="appearance") then Place(opacity,y); y=y+148 end
        if query~="" and count==0 then Place(empty,y); y=y+48 end
        Place(footer,y+8); content:SetHeight(y+footer:GetStringHeight()+32)
        if resetScroll and scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
    end
    local categories={{"all","All"},{"appearance","Appearance"},{"reminders","Reminders"},{"combat","Combat"},{"gathering","Gathering"},{"tools","Tools"}}
    for index, entry in ipairs(categories) do
        local button=Suite.CreateButton(nil,panel); button:SetSize(86,26)
        button:SetPoint("TOPLEFT",18+(index-1)*90,-114); button:SetText(entry[2]); button.category=entry[1]
        button:SetScript("OnClick",function()
            category=entry[1]
            if query~="" then search:SetText("") else Render(true) end
        end)
        tabs[#tabs+1]=button
    end
    search:SetScript("OnTextChanged",function(self)
        query=(self:GetText() or ""):lower():match("^%s*(.-)%s*$")
        if query=="" then hint:Show() else hint:Hide() end
        Render(true)
    end)
    search:SetScript("OnEscapePressed",function(self) self:SetText(""); if self.ClearFocus then self:ClearFocus() end end)
    clear:SetScript("OnClick",function() search:SetText("") end)
    scroll:SetScript("OnSizeChanged",function(_,width) content:SetWidth(math.max(1,width)); Render(false) end)
    panel:SetScript("OnShow",function() Render(false) end)
    Suite.RefreshOptions = function() Render(false) end
    Render(true)
end
