-- On-demand macro generation. Blizzard's macro engine handles targeting and ranks.
-- No combat hooks, target events, spellbook polling, or action-bar replacements.
local _, Suite = ...
local window
local spellbookButton

local function AttachSpellbookButton()
    if spellbookButton or InCombatLockdown() then return end
    local book = PlayerSpellsFrame and PlayerSpellsFrame.SpellBookFrame or SpellBookFrame
    if not book or (Suite.CanChangeRegion and not Suite.CanChangeRegion(book)) then return end
    spellbookButton = CreateFrame("Button", "JmoSuiteSpellbookMacrosButton", book, "UIPanelButtonTemplate")
    spellbookButton:SetSize(170, 24)
    spellbookButton:SetPoint("BOTTOMLEFT", book, "BOTTOMLEFT", 24, 18)
    spellbookButton:SetText("Help / harm macros")
    spellbookButton:SetScript("OnClick", function() Suite.OpenMacroBuilder() end)
end

local spellbookEvents = CreateFrame("Frame")
spellbookEvents:RegisterEvent("ADDON_LOADED")
spellbookEvents:RegisterEvent("PLAYER_LOGIN")
spellbookEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
spellbookEvents:SetScript("OnEvent", function(self, event, addon)
    if event == "ADDON_LOADED" and addon ~= "Blizzard_PlayerSpells" and addon ~= "Blizzard_UIPanels_Game" then return end
    AttachSpellbookButton()
    if spellbookButton then self:UnregisterAllEvents() end
end)

local function Trim(value)
    return type(value) == "string" and value:match("^%s*(.-)%s*$") or ""
end

local function MacroBody(value)
    -- The client can restore cached macros with different line endings/trailing whitespace.
    return type(value) == "string" and value:gsub("\r\n", "\n"):gsub("\r", "\n"):
        gsub("[ \t]+\n", "\n"):gsub("%s+$", "") or ""
end

local function CharacterMacros()
    JmoSuiteDB.helpHarmMacros = JmoSuiteDB.helpHarmMacros or {}
    local name, realm = UnitFullName("player")
    local key = (name or UnitName("player")) .. "-" .. (realm or GetRealmName())
    local characters = JmoSuiteDB.helpHarmMacros
    characters[key] = characters[key] or {pairs = {}}
    return characters[key]
end

local function SpellName(value)
    value = Trim(value)
    if value == "" or value:find("[%c;|%[%]]") then return nil end
    local id = tonumber(value)
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id or value)
    if not name and GetSpellInfo then name = GetSpellInfo(id or value) end
    if type(name) ~= "string" or name == "" or name:find("[%c;|%[%]]") then return nil end
    return name
end

function Suite.BuildHelpHarmMacro(help, harm)
    help, harm = SpellName(help), SpellName(harm)
    if not help or not harm then return nil, "Enter two valid spell names or spell IDs (without ranks)." end
    local body = "#showtooltip\n/cast [mod:alt,@player][help] " .. help .. "; " .. harm
    if #body > 255 then return nil, "These spell names exceed WoW's 255-byte macro limit." end
    return body, help, harm
end

-- Resolve by name/body every time: macro indices can change when others are deleted.
local function FindMacro(name)
    local found
    for id = 1, (MAX_ACCOUNT_MACROS or 120) + (MAX_CHARACTER_MACROS or 18) do
        local macroName, _, body = GetMacroInfo(id)
        if macroName == name then
            if found then return nil, "Multiple macros have that name. Choose a unique name." end
            found = {id = id, body = body}
        end
    end
    return found
end

function Suite.SaveHelpHarmMacro(name, help, harm)
    if InCombatLockdown() then return nil, "Create or update macros after combat." end
    if not CreateMacro or not EditMacro or not GetMacroInfo or not GetNumMacros then
        return nil, "Macro APIs are unavailable on this client."
    end
    name = Trim(name)
    if name == "" or #name > 16 or name:find("[%c|]") then
        return nil, "Choose a macro name of 1-16 bytes."
    end
    local body, helpful, harmful = Suite.BuildHelpHarmMacro(help, harm)
    if not body then return nil, helpful end
    local data = CharacterMacros()
    local old = data.pairs[name]
    local existing, problem = FindMacro(name)
    if problem then return nil, problem end
    -- The saved name/body establish ownership. Do not infer ownership from an
    -- account/character slot boundary; client versions can use different ranges.
    if existing and (not old or MacroBody(existing.body) ~= MacroBody(old.body)) then
        return nil, "That name belongs to another or manually edited macro. Choose a new name."
    end
    local id
    if existing then
        id = existing.id
        if MacroBody(existing.body) ~= MacroBody(body) then id = EditMacro(id, name, 134400, body) end
    else
        local _, count = GetNumMacros()
        if count >= (MAX_CHARACTER_MACROS or 18) then return nil, "Your character-specific macro slots are full." end
        id = CreateMacro(name, 134400, body, true)
    end
    if not id then return nil, "WoW could not save the macro." end
    local savedName, _, savedBody = GetMacroInfo(id)
    if savedName ~= name or MacroBody(savedBody) ~= MacroBody(body) then return nil, "WoW did not save the complete macro." end
    data.pairs[name] = {help = helpful, harm = harmful, body = body}
    data.lastName = name
    return id
end

function Suite.PickupHelpHarmMacro(name)
    if InCombatLockdown() then return nil, "Pick up macros after combat." end
    if not PickupMacro or not GetMacroInfo then return nil, "Macro APIs are unavailable on this client." end
    if GetCursorInfo and GetCursorInfo() then return nil, "Place or clear the item already on your cursor first." end
    name = Trim(name)
    local saved = CharacterMacros().pairs[name]
    local macro, problem = FindMacro(name)
    if problem then return nil, problem end
    if not saved or not macro or MacroBody(macro.body) ~= MacroBody(saved.body) then return nil, "Create or update this macro first." end
    PickupMacro(macro.id)
    return macro.id
end

function Suite.OpenMacroBuilder()
    if InCombatLockdown() then print("Jmo Suite: open the macro builder after combat."); return end
    if PlayerSpellsUtil and PlayerSpellsUtil.OpenToSpellBookTab then
        local frame, tabs = PlayerSpellsFrame, PlayerSpellsUtil.FrameTabs
        local alreadyOpen = frame and frame:IsShown() and tabs and frame.IsFrameTabActive and
            frame:IsFrameTabActive(tabs.SpellBook)
        -- Loading/populating the book from an insecure Lua stack can taint spell
        -- item data and the pet/action-bar highlight state read by later events.
        -- Pass Blizzard's function itself, never an addon-created wrapper.
        if not alreadyOpen and securecallfunction then
            securecallfunction(PlayerSpellsUtil.OpenToSpellBookTab)
        end
    else
        local bookType = BOOKTYPE_SPELL or "spell"
        if ToggleSpellBook and securecallfunction and
            (not SpellBookFrame or not SpellBookFrame:IsShown() or SpellBookFrame.bookType ~= bookType) then
            securecallfunction(ToggleSpellBook, bookType)
        end
    end
    AttachSpellbookButton()
    if window then window:Show(); return end
    window = CreateFrame("Frame", "JmoSuiteMacroBuilder", UIParent, "BackdropTemplate")
    window:SetSize(500, 400)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    window:SetBackdropColor(0.035, 0.035, 0.035, 1)
    window:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
    UISpecialFrames[#UISpecialFrames + 1] = "JmoSuiteMacroBuilder"
    local function Text(value, y, font)
        local text = window:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
        text:SetPoint("TOPLEFT", 20, y)
        text:SetWidth(460)
        text:SetJustifyH("LEFT")
        text:SetText(value)
        return text
    end
    Text("Help / harm macro builder", -20, "GameFontNormalLarge")
    Text("Alt: helpful spell on yourself. Friendly target: helpful spell. Otherwise: harmful spell. Uses your highest learned ranks.", -52)
    local function Field(label, y, maxLetters)
        Text(label, y)
        local box = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
        box:SetSize(318, 24)
        box:SetPoint("TOPLEFT", 26, y - 20)
        box:SetAutoFocus(false)
        box:SetMaxLetters(maxLetters)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        return box
    end
    local name = Field("Macro name (for example JMO2 for your second button)", -98, 16)
    local help = Field("Helpful spell: drag from spellbook, or enter name / ID", -158, 100)
    local harm = Field("Harmful spell: drag from spellbook, or enter name / ID", -218, 100)
    local function ReceiveSpell(self)
        if not GetCursorInfo then return end
        local kind, slot, bank, spellID = GetCursorInfo()
        if kind ~= "spell" then return end
        if not spellID and C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
            if type(bank) == "string" and Enum and Enum.SpellBookSpellBank then
                bank = bank == "pet" and Enum.SpellBookSpellBank.Pet or Enum.SpellBookSpellBank.Player
            end
            local info = C_SpellBook.GetSpellBookItemInfo(slot, bank)
            spellID = info and info.spellID
        end
        if not spellID and GetSpellBookItemInfo then
            local _, id = GetSpellBookItemInfo(slot, bank)
            spellID = id
        end
        local spell = spellID and SpellName(tostring(spellID))
        if spell then self:SetText(spell); ClearCursor(); self:ClearFocus() end
    end
    for _, box in ipairs({help, harm}) do
        box:SetScript("OnReceiveDrag", ReceiveSpell)
        box:SetScript("OnMouseDown", ReceiveSpell)
    end
    local status = Text("", -322)
    local function LoadPair()
        local data = CharacterMacros()
        local pair = data.pairs[Trim(name:GetText())]
        if not pair then status:SetText("No saved pair by that name on this character."); return end
        help:SetText(pair.help)
        harm:SetText(pair.harm)
        status:SetText("Loaded. Change either spell and click Create / update.")
    end
    local function Button(label, x, y, width, callback)
        local button = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
        button:SetSize(width, 24)
        button:SetPoint("TOPLEFT", x, y)
        button:SetText(label)
        button:SetScript("OnClick", callback)
        return button
    end
    Button("Close", 402, -16, 78, function() window:Hide() end)
    Button("Load pair", 362, -118, 116, LoadPair)
    Button("Create / update", 20, -284, 160, function()
        local id, problem = Suite.SaveHelpHarmMacro(name:GetText(), help:GetText(), harm:GetText())
        status:SetText(id and "Saved. Pick up the macro and place it on your bar. Updates also apply to copies already on your bars." or problem)
    end)
    Button("Pick up macro", 192, -284, 150, function()
        local id, problem = Suite.PickupHelpHarmMacro(name:GetText())
        status:SetText(id and "Click the action-bar slot where you want this macro." or problem)
    end)
    Text("Choose a different name to create another pair. Macros are character-specific. Alt+your key must be free in Key Bindings. Edit macros out of combat.", -365)
    name:SetText(CharacterMacros().lastName or "JMO2")
    if CharacterMacros().pairs[name:GetText()] then LoadPair() end
    window:Show()
end
