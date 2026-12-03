local addonName, Suite = ...
local events = CreateFrame("Frame")
local window, body, scroll, subtitle
local manualPending = false

local function Version(value)
    if type(value) ~= "string" then return end
    local major, minor, patch = value:match("^(%d+)%.(%d+)%.(%d+)$")
    if major then return {tonumber(major), tonumber(minor), tonumber(patch)} end
end
local function Newer(left, right)
    local a, b = Version(left), Version(right)
    if not a then return false end
    if not b then return true end
    for index = 1, 3 do
        if a[index] ~= b[index] then return a[index] > b[index] end
    end
    return false
end
local function CurrentVersion()
    local get = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local version = get and get(addonName, "Version")
    if Version(version) then return version end
    return Suite.ReleaseNotes and Suite.ReleaseNotes[1] and Suite.ReleaseNotes[1].version
end
-- Pure selection helper also used by regression tests. Release notes are newest first.
function Suite.UpdateNotesSince(previous, current)
    local result = {}
    for _, release in ipairs(Suite.ReleaseNotes or {}) do
        if Version(release.version) and not Newer(release.version, current) and
            ((Version(previous) and Newer(release.version, previous)) or (not Version(previous) and release.version == current)) then
            result[#result + 1] = release
        end
    end
    return result
end
local function CreateWindow()
    window = CreateFrame("Frame", "JmoSuiteWhatsNew", UIParent, "BackdropTemplate")
    window:SetSize(560, 440)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) self:StartMoving() end)
    window:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    window:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    window:SetBackdropColor(0.025, 0.025, 0.025, 0.98)
    window:SetBackdropBorderColor(0.6, 0.45, 0.1, 1)
    local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 18, -16)
    title:SetText("Jmo Suite - What's New")
    subtitle = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -3, -3)
    close:SetScript("OnClick", function() window:Hide() end)
    scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 18, -76)
    scroll:SetPoint("BOTTOMRIGHT", -36, 58)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(500, 1)
    scroll:SetScrollChild(content)
    body = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    body:SetPoint("TOPLEFT")
    body:SetPoint("RIGHT", content, "RIGHT")
    body:SetJustifyH("LEFT")
    body:SetTextColor(1, 1, 1)
    local function Resize(_, width)
        if width then content:SetWidth(math.max(1, width)) end
        content:SetHeight(body:GetStringHeight() + 12)
    end
    scroll:SetScript("OnSizeChanged", Resize)
    window.ResizeNotes = Resize
    local footer = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footer:SetPoint("BOTTOMLEFT", 18, 20)
    footer:SetText("Reopen with /jmo changes")
    local done = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    done:SetSize(100, 26)
    done:SetPoint("BOTTOMRIGHT", -18, 14)
    done:SetText("Got it")
    done:SetScript("OnClick", function() window:Hide() end)
    UISpecialFrames = UISpecialFrames or {}
    UISpecialFrames[#UISpecialFrames + 1] = "JmoSuiteWhatsNew"
end
local function ShowNotes(manual)
    if type(JmoSuiteDB) ~= "table" then return end
    local current = CurrentVersion()
    if not Version(current) then return end
    local previous = JmoSuiteDB.lastSeenVersion
    if not manual and not Newer(current, previous) then return end
    if InCombatLockdown() then manualPending = manualPending or manual; return end
    local from = previous
    if manual and not Newer(current, previous) then from = JmoSuiteDB.lastUpdateFromVersion end
    if Version(from) and not Newer(current, from) then from = nil end
    local releases = Suite.UpdateNotesSince(from, current)
    if #releases == 0 then
        -- A new version still gets acknowledged, even if its notes were omitted.
        releases = {{version = current, changes = {"This version contains fixes and improvements. See the CurseForge release notes for details."}}}
    end
    local lines = {}
    for _, release in ipairs(releases) do
        lines[#lines + 1] = "|cffffd100Version " .. release.version .. "|r"
        for _, change in ipairs(release.changes) do lines[#lines + 1] = "- " .. change end
        lines[#lines + 1] = ""
    end
    if not window then CreateWindow() end
    subtitle:SetText(Version(from) and Newer(current, from) and ("Updated from " .. from .. " to " .. current)
        or ("Welcome to Jmo Suite " .. current))
    body:SetText(table.concat(lines, "\n"))
    window.ResizeNotes()
    scroll:SetVerticalScroll(0)
    window:Show()
    -- Account-wide, not per character. Showing it once also survives /reload.
    if Newer(current, previous) then
        JmoSuiteDB.lastUpdateFromVersion = Version(previous) and previous or nil
        JmoSuiteDB.lastSeenVersion = current
    end
end
function Suite.OpenUpdateNotes()
    manualPending = false
    ShowNotes(true)
end
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function()
    if InCombatLockdown() then return end
    local manual = manualPending
    manualPending = false
    ShowNotes(manual)
end)
