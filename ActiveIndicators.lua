-- Dependency-free native player-buff columns. Only configuration runs in addon Lua.
local _, Suite = ...
local enabled, editing, queued = false, false, false
local events = CreateFrame("Frame")
local columns, icons, native = {}, {left = {}, right = {}}, {}
local nativeErrors = {}
local editor, status, sizeLabel
local rows = {left = {}, right = {}}
local pages = {left = 1, right = 1}
local Refresh, RefreshEditor, Queue, ConfigureEvents
local SIDES = {"left", "right"}
local PAGE_SIZE, MAX_ENTRIES = 7, 40
local backdrop = {bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1}
local function Public(value, kind)
    return (not issecretvalue or not issecretvalue(value)) and type(value) == kind
end
local function Number(value, fallback, low, high)
    if not Public(value, "number") or value ~= value then return fallback end
    return math.max(low, math.min(high, value))
end
local function Settings()
    if type(JmoSuiteCharDB) ~= "table" then JmoSuiteCharDB = {} end
    if type(JmoSuiteCharDB.activeIndicators) ~= "table" then JmoSuiteCharDB.activeIndicators = {} end
    local db = JmoSuiteCharDB.activeIndicators
    db.size = Number(db.size, 44, 24, 80)
    for _, side in ipairs(SIDES) do
        if type(db[side]) ~= "table" then db[side] = {} end
        if type(db[side .. "Position"]) ~= "table" then
            db[side .. "Position"] = {x = side == "left" and -210 or 210, y = 90}
        end
    end
    return db
end
local function Describe(id)
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
    if not Public(info, "table") then return nil end
    return Public(info.name, "string") and info.name or nil,
        Public(info.iconID, "number") and info.iconID or 134400,
        Public(info.spellID, "number") and info.spellID or id
end
local function Message(text)
    if status then status:SetText(text) end
end
local function Style(icon)
    local db = JmoSuiteDB or {}
    local dark = db.darkTheme
    local darkness = dark and 75 or 0
    local shade = 1 - darkness / 100
    icon.border:SetDesaturated(darkness > 0)
    icon.border:SetVertexColor(shade, shade, shade, 1)
end
local function MakeIcon(side, id)
    if icons[side][id] then return icons[side][id] end
    local icon = CreateFrame("Frame", nil, columns[side])
    icon:EnableMouse(false)
    icon.image = icon:CreateTexture(nil, "ARTWORK")
    icon.image:SetAllPoints()
    icon.image:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local overlay = CreateFrame("Frame", nil, icon)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(icon:GetFrameLevel() + 1)
    overlay:EnableMouse(false)
    icon.border = overlay:CreateTexture(nil, "OVERLAY")
    icon.border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    icon.border:SetTexCoord(0.1875, 0.8125, 0.1875, 0.8125)
    icon.border:SetAllPoints()
    icon:Hide()
    icons[side][id] = icon
    return icon
end
local function Setup()
    if columns.left then return end
    for _, side in ipairs(SIDES) do
        local column = CreateFrame("Frame", side == "left" and "JmoSuiteIndicatorsLeft" or "JmoSuiteIndicatorsRight", UIParent, "BackdropTemplate")
        columns[side] = column
        column.live = CreateFrame("Frame", nil, column)
        column.live:SetAllPoints()
        column.live:EnableMouse(false)
        column:SetFrameStrata("MEDIUM")
        column:SetClampedToScreen(true)
        column:SetMovable(true)
        column:RegisterForDrag("LeftButton")
        column:SetBackdrop(backdrop)
        column:SetBackdropColor(0, 0, 0, 0)
        column:SetBackdropBorderColor(0, 0, 0, 0)
        column.label = column:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        column.label:SetPoint("BOTTOM", column, "TOP", 0, 6)
        column.label:SetText(side == "left" and "Left - drag" or "Right - drag")
        column:SetScript("OnDragStart", function(self)
            if editing and not InCombatLockdown() then self:StartMoving() end
        end)
        column:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            if InCombatLockdown() then return end
            local x, y = self:GetCenter()
            local cx, cy = UIParent:GetCenter()
            if Public(x, "number") and Public(y, "number") and Public(cx, "number") and Public(cy, "number") then
                Settings()[side .. "Position"] = {x = x - cx, y = y - cy}
            end
            Queue()
        end)
    end
end
local function Shade()
    local db = JmoSuiteDB or {}
    local dark = db.darkTheme
    return 1 - (dark and 75 or 0) / 100
end
local function SyncNative(side, ids, size)
    local column, current = columns[side], native[side]
    local signature = size .. ":" .. Shade() .. ":" .. table.concat(ids, ",")
    if current and current.signature == signature then
        current.frame:SetUnit(enabled and "player" or nil)
        return
    end
    if current then
        current.frame:SetUnit(nil)
        current.frame:Hide()
        native[side] = nil
    end
    if not enabled or #ids == 0 then return end
    local frame, reason = Suite.CreateNativeBuffColumn(column.live, ids, size, Shade())
    if frame then
        native[side] = {frame = frame, signature = signature}
        nativeErrors[side] = nil
    elseif nativeErrors[side] ~= reason then
        nativeErrors[side] = reason
        print("Jmo Suite: " .. side .. " buff indicators: " .. reason .. ".")
        Message("Native buff display could not start. See the message in chat.")
    end
end
Refresh = function()
    -- Native buttons and their layout become restricted during combat. They
    -- keep updating themselves; configuration waits until it is safe again.
    if InCombatLockdown() then return end
    Setup()
    local db = Settings()
    for _, side in ipairs(SIDES) do
        local column = columns[side]
        for _, icon in pairs(icons[side]) do icon:Hide() end
        if editing and enabled then
            for index, id in ipairs(db[side]) do
                local icon = MakeIcon(side, id)
                local _, texture = Describe(id)
                icon:SetSize(db.size, db.size)
                icon:ClearAllPoints()
                icon:SetPoint("TOP", column, "TOP", 0, -(index - 1) * (db.size + 5))
                icon.image:SetTexture(texture or 134400)
                Style(icon)
                icon:Show()
            end
        end
        local position = db[side .. "Position"]
        column:ClearAllPoints()
        column:SetPoint("CENTER", UIParent, "CENTER",
            Number(position.x, side == "left" and -210 or 210, -10000, 10000),
            Number(position.y, 90, -10000, 10000))
        -- Fixed editing surface; never derive our dimensions or visibility
        -- from the native container's secret dimensions, shown state or count.
        column:SetSize(db.size, math.max(3, #db[side]) * (db.size + 5) - 5)
        column:EnableMouse(editing and enabled)
        column.label:SetShown(editing and enabled)
        column:SetBackdropBorderColor(1, 0.82, 0, editing and enabled and 0.8 or 0)
        column:SetShown(enabled)
        column.live:SetShown(enabled and not editing)
        SyncNative(side, db[side], db.size)
    end
end
Queue = function()
    if queued then return end
    queued = true
    C_Timer.After(0, function() queued = false; Refresh() end)
end
function Suite.RefreshIndicatorTheme() Queue() end
ConfigureEvents = function()
    events:UnregisterAllEvents()
    -- A disabled feature changed in combat still needs its deferred cleanup.
    if enabled or InCombatLockdown() then events:RegisterEvent("PLAYER_REGEN_ENABLED") end
    if not enabled then return end
    for _, event in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED"}) do
        events:RegisterEvent(event)
    end
end
local function Add(side, value)
    if InCombatLockdown() then Message("Change your lists after combat."); return false end
    local name, _, id = Describe(value)
    if not name or not Public(id, "number") or id <= 0 then Message("Enter a valid spell name, spell ID, or spell link."); return false end
    local db = Settings()
    local family = Suite.IndicatorSpellAliases and Suite.IndicatorSpellAliases[id]
    local function SameSpell(existing)
        return existing == id or (family and Suite.IndicatorSpellAliases[existing] == family)
    end
    for _, existing in ipairs(db[side]) do
        if SameSpell(existing) then Message(name .. " is already on this side."); return true end
    end
    if #db[side] >= MAX_ENTRIES then Message("This side is full (40 spells)."); return false end
    for _, candidate in ipairs(SIDES) do
        for index, existing in ipairs(db[candidate]) do
            if SameSpell(existing) then
                table.remove(db[candidate], index)
                break
            end
        end
    end
    db[side][#db[side] + 1] = id
    Setup()
    pages[side] = math.ceil(#db[side] / PAGE_SIZE)
    ConfigureEvents(); Queue(); RefreshEditor()
    Message("Added " .. name .. " to " .. side .. ".")
    return true
end
local function Drop(side)
    if InCombatLockdown() then Message("Change your lists after combat."); return end
    local kind, first, bank, spell = GetCursorInfo()
    if not Public(kind, "string") then return end
    if kind == "spell" then
        if not Public(spell, "number") and Public(first, "number") and Public(bank, "number") and C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
            local info = C_SpellBook.GetSpellBookItemInfo(first, bank)
            if Public(info, "table") then spell = info.spellID end
        end
        if Public(spell, "number") and Add(side, spell) then ClearCursor() end
    else Message("Drag a spell here, or enter any buff's name, ID, or spell link below.") end
end
local function Text(parent, text, x, y, font)
    local label = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", x, y); label:SetText(text)
    return label
end
local function Button(parent, text, x, y, width, callback)
    local button = Suite.CreateButton(nil, parent)
    button:SetPoint("TOPLEFT", x, y); button:SetSize(width, 24); button:SetText(text)
    if text == "Add left" or text == "Add right" or text == "Lock columns" then Suite.StylePrimaryButton(button) end
    button:SetScript("OnClick", callback)
    return button
end
RefreshEditor = function()
    if not editor then return end
    local db = Settings()
    sizeLabel:SetText("Icon size: " .. db.size)
    for _, side in ipairs(SIDES) do
        pages[side] = math.max(1, math.min(pages[side], math.ceil(#db[side] / PAGE_SIZE)))
        for row, control in ipairs(rows[side]) do
            local id = db[side][(pages[side] - 1) * PAGE_SIZE + row]
            control.id = id
            control:SetShown(id ~= nil)
            if id then
                local name, texture = Describe(id)
                control.image:SetTexture(texture or 134400)
                control.label:SetText((name or "Unknown spell") .. "\n|cffaaaaaa" .. id .. "|r")
            end
        end
        editor[side .. "Page"]:SetText(pages[side] .. " / " .. math.max(1, math.ceil(#db[side] / PAGE_SIZE)))
    end
end
function Suite.OpenActiveIndicators()
    if InCombatLockdown() then print("Jmo Suite: open active indicators after combat."); return end
    Setup()
    if not editor then
        editor = CreateFrame("Frame", "JmoSuiteIndicatorEditor", UIParent, "BackdropTemplate")
        editor:SetSize(730, 620); editor:SetPoint("CENTER"); editor:SetFrameStrata("DIALOG")
        editor:SetClampedToScreen(true); editor:SetMovable(true); editor:EnableMouse(true)
        editor:RegisterForDrag("LeftButton")
        editor:SetScript("OnDragStart", function(self) self:StartMoving() end)
        editor:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        Suite.StylePanel(editor)
        Suite.PrepareWindow(editor, "JmoSuiteIndicatorEditor")
        Text(editor, "Active buff indicators", 20, -18, "GameFontNormalLarge")
        Text(editor, "Drag spells into either list. Buffs on you from any caster appear while active.\nLists and positions are saved for this character. Blizzard handles the combat display.", 20, -47)
        Button(editor, "Close", 628, -12, 82, function() editor:Hide() end)
        for index, side in ipairs(SIDES) do
            local x = 20 + (index - 1) * 355
            local drop = CreateFrame("Button", nil, editor, "BackdropTemplate")
            drop:SetPoint("TOPLEFT", x, -94); drop:SetSize(335, 56)
            drop:SetBackdrop(backdrop); drop:SetBackdropColor(0.045, 0.045, 0.045, 1); drop:SetBackdropBorderColor(0.025, 0.025, 0.025, 1)
            local label = drop:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            label:SetPoint("CENTER"); label:SetText(side == "left" and "LEFT - drop a spell here" or "RIGHT - drop a spell here")
            drop:SetScript("OnReceiveDrag", function() Drop(side) end)
            drop:SetScript("OnMouseUp", function() Drop(side) end)
            for row = 1, PAGE_SIZE do
                local control = CreateFrame("Frame", nil, editor)
                control:SetPoint("TOPLEFT", x, -160 - (row - 1) * 42); control:SetSize(335, 38)
                control.image = control:CreateTexture(nil, "ARTWORK")
                control.image:SetPoint("LEFT"); control.image:SetSize(32, 32)
                Suite.StyleIcon(control.image, control)
                control.label = Text(control, "", 39, -4)
                control.label:SetWidth(190); control.label:SetJustifyH("LEFT")
                Button(control, "X", 300, -4, 30, function()
                    if InCombatLockdown() then return end
                    local list = Settings()[side]
                    for entry, id in ipairs(list) do if id == control.id then table.remove(list, entry); break end end
                    ConfigureEvents(); RefreshEditor(); Queue()
                end)
                Button(control, side == "left" and ">" or "<", 266, -4, 30, function()
                    Add(side == "left" and "right" or "left", control.id)
                end)
                rows[side][row] = control
            end
            Button(editor, "Previous", x, -460, 90, function() pages[side] = math.max(1, pages[side] - 1); RefreshEditor() end)
            Button(editor, "Next", x + 245, -460, 90, function() pages[side] = pages[side] + 1; RefreshEditor() end)
            editor[side .. "Page"] = Text(editor, "", x + 151, -467)
        end
        local entry = Suite.CreateEditBox(nil, editor)
        entry:SetPoint("TOPLEFT", 26, -506); entry:SetSize(445, 26); entry:SetAutoFocus(false)
        entry:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        Text(editor, "Any buff: spell name, ID, or spell link (including other classes)", 22, -491)
        local function AddText(side)
            local text = entry:GetText()
            local id = text:match("|Hspell:(%d+)") or text:match("^%s*(%d+)%s*$")
            if Add(side, id and tonumber(id) or text) then entry:SetText(""); entry:ClearFocus() end
        end
        Button(editor, "Add left", 484, -506, 108, function() AddText("left") end)
        Button(editor, "Add right", 600, -506, 108, function() AddText("right") end)
        Button(editor, "Move / preview", 20, -549, 150, function()
            if InCombatLockdown() then return end
            if Suite.CloseOptions then Suite.CloseOptions() end
            editing = not editing; editor:Hide(); Queue()
            print("Jmo Suite: drag the Left / Right columns. /jmo indicators lock finishes positioning.")
        end)
        sizeLabel = Text(editor, "", 195, -556)
        Button(editor, "-", 290, -549, 32, function() Settings().size = math.max(24, Settings().size - 4); RefreshEditor(); Queue() end)
        Button(editor, "+", 326, -549, 32, function() Settings().size = math.min(80, Settings().size + 4); RefreshEditor(); Queue() end)
        Button(editor, "Lock columns", 390, -549, 150, function() editing = false; Queue(); Message("Columns locked.") end)
        Button(editor, "Reset positions", 560, -549, 148, function()
            local db = Settings(); db.leftPosition, db.rightPosition = nil, nil; Settings(); Queue()
        end)
        status = Text(editor, "", 20, -590)
        status:SetWidth(690); status:SetJustifyH("LEFT")
    end
    RefreshEditor(); editor:Show()
    Message(enabled and "Changes save immediately. A spell without a buff on you stays hidden." or "Enable Active buff indicators in /jmo to show the columns.")
end
function Suite.HandleIndicatorCommand(command)
    if command == "lock" then editing = false; Queue()
    else Suite.OpenActiveIndicators() end
end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        editing = false
        if editor then editor:Hide() end
        -- Only our plain hosts/previews are changed here, never native aura
        -- buttons or their descendants. The engine owns their combat updates.
        for _, side in ipairs(SIDES) do
            local column = columns[side]
            if column then
                column:StopMovingOrSizing()
                column:EnableMouse(false)
                column.label:Hide()
                column:SetBackdropBorderColor(0, 0, 0, 0)
                for _, icon in pairs(icons[side]) do icon:Hide() end
                column.live:SetShown(enabled)
            end
        end
        return
    end
    ConfigureEvents()
    Queue()
end)
Suite.RegisterFeature("activeIndicators", "Active buff indicators",
    "Show selected buffs from any caster in left / right columns using Blizzard's native combat display. Choose buffs beside this setting to configure spells and positions.",
    function(value)
        enabled = value; editing = false
        if not value then
            for _, column in pairs(columns) do column:Hide() end
        end
        ConfigureEvents(); Queue()
    end)
