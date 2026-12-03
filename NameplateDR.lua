-- Independent DR tracker. Enemy aura observations confirm CC; targeted casts
-- supply explicitly marked estimates when PvP restrictions hide those auras.
local _, Suite = ...
local events = CreateFrame("Frame")
local enabled, ticker, previewUntil = false, nil, nil
local units, records, rows, casts = {}, {}, {}, {}
local Render, Tick
local categories = {
    [1] = "Root", [2] = "Taunt", [4] = "Stun", [8] = "Charm", [16] = "Incapacitate",
    [32] = "Fear / disorient", [64] = "Silence", [128] = "Kidney Shot",
    [256] = "Proc root", [512] = "Proc stun", [1024] = "Disarm", [2048] = "Knockback",
}
local categoryOrder = {4, 128, 512, 16, 32, 8, 1, 256, 64, 1024, 2, 2048}
local stageLabels = {"50%", "25%", "IMM"}
local stageColors = {{1, 0.85, 0.2}, {1, 0.5, 0.1}, {1, 0.2, 0.2}}
local layoutRanges = {x = {0, -500, 500}, y = {-18, -500, 500}, size = {28, 16, 64}, reset = {18, 10, 30}}

local function Readable(value) return not issecretvalue or not issecretvalue(value) end
local function Text(value) return Readable(value) and type(value) == "string" and value ~= "" end
local function Numeric(value) return Readable(value) and type(value) == "number" and value == value and math.abs(value) < math.huge end
local function Accessible(frame) return frame and (not frame.IsForbidden or not frame:IsForbidden()) end
local function Settings()
    if type(JmoSuiteDB.nameplateDRLayout) ~= "table" then JmoSuiteDB.nameplateDRLayout = {} end
    local db = JmoSuiteDB.nameplateDRLayout
    for key, range in pairs(layoutRanges) do
        local number = tonumber(db[key])
        db[key] = Numeric(number) and math.max(range[2], math.min(range[3], number)) or range[1]
    end
    return db
end
local function Identity(unit)
    if not Text(unit) then return end
    local attackable, player = UnitCanAttack("player", unit), UnitIsPlayer(unit)
    if not Readable(attackable) or not attackable or not Readable(player) or (not player and not Settings().npcs) then return end
    local name, realm = UnitName(unit)
    local full = Text(name) and (name .. (Text(realm) and ("-" .. realm) or "")) or nil
    local guid = UnitGUID(unit)
    if Text(guid) then return guid, full end
    -- Names are used only if the game supplies them as ordinary, readable text.
    if full then return "name:" .. full, full end
end
local function Record(unit)
    local key, name = Identity(unit)
    if not key then return end
    local record = records[key]
    if not record then record = {groups = {}}; records[key] = record end
    units[unit] = {key = key, name = name}
    return record, key
end
local function Arm()
    if not ticker then ticker = C_Timer.NewTicker(0.1, function() Tick() end) end
end
local function Group(record, category)
    local state = record.groups[category]
    if state and state.resetAt and state.resetAt <= GetTime() then record.groups[category] = nil; state = nil end
    if not state then
        state = {stage = 0, active = {}, resetAt = GetTime() + Settings().reset}
        record.groups[category] = state
    end
    return state
end
local function Advance(state, spellID)
    state.stage = math.min(3, state.stage + 1)
    state.spell = spellID
end
local function LatestEnd(state)
    local latest = state.pending and state.pending.ends or nil
    for _, aura in pairs(state.active) do latest = math.max(latest or 0, aura.ends) end
    return latest
end
local function Observe(unit, initial)
    local record = Record(unit)
    if not record or not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then return end
    local seen, observed = {}, {}
    -- Build a complete readable snapshot before treating any aura as removed.
    for index = 1, 255 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, "HARMFUL")
        if not ok or not Readable(aura) then return end
        if not aura then break end
        if type(aura) ~= "table" or not Readable(aura.spellId) then return end
        local data = Numeric(aura.spellId) and Suite.DRSpells[aura.spellId]
        if data and categories[data[1]] then
            local instance = aura.auraInstanceID
            if not Numeric(instance) then instance = "spell:" .. aura.spellId end
            seen[instance] = true
            observed[#observed + 1] = {instance = instance, spell = aura.spellId, aura = aura, data = data}
        end
        if index == 255 then return end
    end
    local now, changed = GetTime(), false
    for _, observation in ipairs(observed) do
        local aura, data = observation.aura, observation.data
        local state = Group(record, data[1])
        local old = state.active[observation.instance]
        local start = Numeric(aura.expirationTime) and Numeric(aura.duration) and (aura.expirationTime - aura.duration) or nil
        local refreshed = old and start and old.start and start > old.start + 0.2
        if not old or refreshed then
            local pending = state.pending
            if pending and now - pending.time < 3 then
                state.pending = nil -- Confirmation of a cast already counted.
                state.estimated = pending.uncertain
            else
                Advance(state, observation.spell)
                state.estimated = state.estimated or (initial and true or false)
            end
            changed = true
        end
        local ending = Numeric(aura.expirationTime) and aura.expirationTime > now and aura.expirationTime
            or (old and old.ends) or (now + data[2])
        state.estimated = state.estimated or not Numeric(aura.expirationTime)
        state.active[observation.instance] = {ends = ending, start = start, spell = observation.spell}
        state.spell = observation.spell
        state.resetAt = (LatestEnd(state) or now) + Settings().reset
    end
    for _, state in pairs(record.groups) do
        local removed = false
        for instance in pairs(state.active) do
            if not seen[instance] then state.active[instance] = nil; removed = true; changed = true end
        end
        if removed then state.resetAt = (LatestEnd(state) or now) + Settings().reset end
    end
    if changed then Arm() end
    Render()
end
local function NewRow()
    local row = {icons = {}}
    row.frame = CreateFrame("Frame", nil, UIParent)
    row.frame:SetFrameStrata("MEDIUM")
    row.frame:EnableMouse(false)
    row.frame:Hide()
    return row
end
local function Icon(row, index)
    if row.icons[index] then return row.icons[index] end
    local icon = CreateFrame("Frame", nil, row.frame, "BackdropTemplate")
    icon:EnableMouse(false)
    icon:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    icon:SetBackdropColor(0, 0, 0, 0.9)
    icon:SetBackdropBorderColor(0, 0, 0, 1)
    icon.image = icon:CreateTexture(nil, "ARTWORK")
    icon.image:SetPoint("TOPLEFT", 1, -1)
    icon.image:SetPoint("BOTTOMRIGHT", -1, 1)
    icon.image:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon.stage = icon:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    icon.stage:SetPoint("TOP", 0, -1)
    icon.timer = icon:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    icon.timer:SetPoint("BOTTOM", 0, 1)
    row.icons[index] = icon
    return icon
end
local function PaintRow(row, groups, anchor, preview)
    local db, index = Settings(), 0
    for _, category in ipairs(categoryOrder) do
        local state = groups[category]
        if state and state.stage > 0 and state.resetAt > GetTime() then
            index = index + 1
            local icon = Icon(row, index)
            if icon.size ~= db.size then
                icon:SetSize(db.size, db.size)
                icon:ClearAllPoints()
                icon:SetPoint("LEFT", row.frame, "LEFT", (index - 1) * (db.size + 3), 0)
                icon.size = db.size
            end
            local data = Suite.DRSpells[state.spell]
            if icon.spell ~= state.spell then icon.image:SetTexture(data and data[3] or 136071); icon.spell = state.spell end
            local stageText = stageLabels[state.stage]
            if icon.stageText ~= stageText then
                icon.stage:SetText(stageText); icon.stageText = stageText
                local color = stageColors[state.stage]
                icon.stage:SetTextColor(color[1], color[2], color[3], 1)
            end
            local active = next(state.active) ~= nil
            local label = active and "CC" or ((state.estimated and "~" or "") .. math.ceil(state.resetAt - GetTime()))
            if icon.timeText ~= label then icon.timer:SetText(label); icon.timeText = label end
            local shade = state.estimated and 0.65 or 1
            if icon.shade ~= shade then icon.timer:SetTextColor(shade, shade, shade, 1); icon.shade = shade end
            if not icon:IsShown() then icon:Show() end
        end
    end
    for extra = index + 1, #row.icons do if row.icons[extra]:IsShown() then row.icons[extra]:Hide() end end
    if index == 0 then row.frame:Hide(); return end
    if row.count ~= index or row.size ~= db.size then
        row.frame:SetSize(index * (db.size + 3) - 3, db.size)
        row.count, row.size = index, db.size
    end
    if row.anchor ~= anchor or row.x ~= db.x or row.y ~= db.y then
        row.frame:ClearAllPoints()
        row.frame:SetPoint("TOP", anchor, preview and "CENTER" or "BOTTOM", db.x, preview and (-80 + db.y) or db.y)
        row.anchor, row.x, row.y = anchor, db.x, db.y
    end
    if not row.frame:IsShown() then row.frame:Show() end
end
local function Anchor(plate)
    if not Accessible(plate) then return end
    local frame = plate.UnitFrame
    local container = Accessible(frame) and frame.HealthBarsContainer
    local bar = (Accessible(container) and container.healthBar) or (Accessible(frame) and frame.healthBar)
    return Accessible(bar) and bar or plate
end
Render = function()
    for unit, row in pairs(rows) do
        if unit == "preview" then
            if previewUntil then PaintRow(row, row.previewGroups, row.previewAnchor or UIParent, not row.previewAnchor) else row.frame:Hide() end
        else
            local info = units[unit]
            local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)
            local key = plate and Identity(unit)
            local record = info and key == info.key and records[key]
            if enabled and record and Accessible(plate) and plate:IsShown() then PaintRow(row, record.groups, Anchor(plate))
            else row.frame:Hide() end
        end
    end
end
Tick = function()
    local now, any = GetTime(), false
    for key, record in pairs(records) do
        for category, state in pairs(record.groups) do
            for instance, aura in pairs(state.active) do if aura.ends <= now then state.active[instance] = nil end end
            if state.pending and state.pending.ends <= now then state.pending = nil end
            if state.resetAt <= now then record.groups[category] = nil else any = true end
        end
        if not next(record.groups) then records[key] = nil end
    end
    for cast, pending in pairs(casts) do if now - pending.time > 15 then casts[cast] = nil end end
    any = any or next(casts) ~= nil
    if previewUntil and now >= previewUntil then previewUntil = nil; if rows.preview then rows.preview.frame:Hide() end end
    Render()
    if not any and not previewUntil and ticker then ticker:Cancel(); ticker = nil end
end
local function AddPlate(unit)
    if not Text(unit) then return end
    if not Record(unit) then return end
    if not rows[unit] then rows[unit] = NewRow() end
    Observe(unit, true)
end
local function Destination(name)
    if not Text(name) then return end
    local found
    for _, info in pairs(units) do
        if info.name and (info.name == name or info.name:match("^[^-]+") == name) then
            if found and found ~= info.key then return end -- Ambiguous cross-realm names.
            found = info.key
        end
    end
    return found
end
local function Estimate(castGUID, spellID)
    local pending = casts[castGUID]
    casts[castGUID] = nil
    local data = Suite.DRSpells[spellID]
    if not pending or not data or not categories[data[1]] then return end
    local record = records[pending.key]
    if not record then record = {groups = {}}; records[pending.key] = record end
    local state, now = Group(record, data[1]), GetTime()
    -- UNIT_AURA can precede SUCCEEDED. Do not count that application twice.
    for _, aura in pairs(state.active) do
        if aura.start and math.abs(now - aura.start) < 1 then return end
    end
    if state.stage >= 3 then return end
    local previousStage, previousReset, uncertain = state.stage, state.resetAt, state.estimated
    local seconds = data[2] * (2 ^ -previousStage)
    Advance(state, spellID)
    state.pending = {spell = spellID, time = now, ends = now + seconds, cast = castGUID,
        previousStage = previousStage, previousReset = previousReset, uncertain = uncertain}
    state.estimated, state.resetAt = true, now + seconds + Settings().reset
    Arm(); Render()
end
local function Clear()
    if ticker then ticker:Cancel(); ticker = nil end
    previewUntil = nil
    for _, row in pairs(rows) do row.frame:Hide() end
    wipe(units); wipe(records); wipe(casts)
end
local function RefreshPlates()
    if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        if Accessible(plate) and Text(plate.namePlateUnitToken) then AddPlate(plate.namePlateUnitToken) end
    end
end
local function RejectEstimate(unit)
    local key = Text(unit) and Identity(unit)
    local record = key and records[key]
    if not record then return end
    local match, matchCategory
    for category, state in pairs(record.groups) do
        if state.pending and GetTime() - state.pending.time < 1.5 then
            if match then return end -- Combat feedback has no spell ID; do not guess between casts.
            match, matchCategory = state, category
        end
    end
    if match then
        local pending = match.pending
        match.stage, match.resetAt, match.estimated, match.pending = pending.previousStage, pending.previousReset, pending.uncertain, nil
        if match.stage == 0 then record.groups[matchCategory] = nil end
        Render()
    end
end
events:SetScript("OnEvent", function(_, event, unit, arg2, arg3, arg4)
    if not enabled then return end
    if event == "NAME_PLATE_UNIT_ADDED" then AddPlate(unit)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        if Text(unit) then units[unit] = nil; if rows[unit] then rows[unit].frame:Hide() end end
    elseif event == "UNIT_AURA" then
        if Text(unit) and units[unit] then Observe(unit) end
    elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
        -- Observe a target even if its nameplate is briefly outside the screen.
        local changedUnit = event == "PLAYER_TARGET_CHANGED" and "target" or "focus"
        units[changedUnit] = nil
        Observe(changedUnit, true)
    elseif event == "UNIT_SPELLCAST_SENT" then
        if (unit == "player" or unit == "pet") and Text(arg3) and Numeric(arg4) and Suite.DRSpells[arg4] then
            local key = Destination(arg2)
            if key then casts[arg3] = {key = key, time = GetTime()}; Arm() end
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if (unit == "player" or unit == "pet") and Text(arg2) and Numeric(arg3) then Estimate(arg2, arg3) end
    elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
        if Text(arg2) then casts[arg2] = nil end
    elseif event == "UNIT_COMBAT" then
        if (Text(arg2) and (arg2 == "IMMUNE" or arg2 == "RESIST" or arg2 == "MISS")) or
            (Text(arg3) and (arg3 == "IMMUNE" or arg3 == "RESIST")) then RejectEstimate(unit) end
    elseif event == "PLAYER_ENTERING_WORLD" then Clear(); RefreshPlates() end
end)

function Suite.HandleDRCommand(message)
    local command, rest = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    local db = Settings()
    if command == "offset" then
        local x, y = rest:match("^(%-?[%d%.]+)%s+(%-?[%d%.]+)$")
        x, y = tonumber(x), tonumber(y)
        if not Numeric(x) or not Numeric(y) then print("Jmo Suite: /jmo dr offset <x> <y>; negative y moves below the nameplate."); return end
        db.x, db.y = x, y
    elseif command == "size" then
        local size = tonumber(rest)
        if not Numeric(size) then print("Jmo Suite: /jmo dr size <16-64>."); return end
        db.size = size
    elseif command == "reset" then JmoSuiteDB.nameplateDRLayout = nil
    elseif command == "npcs" then
        if rest ~= "on" and rest ~= "off" then print("Jmo Suite: /jmo dr npcs on|off."); return end
        db.npcs = rest == "on"; Clear(); if enabled then RefreshPlates() end
    elseif command == "test" then
        local row = rows.preview or NewRow(); rows.preview = row
        previewUntil = GetTime() + 20
        local targetPlate = C_NamePlate and C_NamePlate.GetNamePlateForUnit("target")
        row.previewAnchor = Accessible(targetPlate) and Anchor(targetPlate) or nil
        row.previewGroups = {
            [4] = {stage = 1, spell = 853, active = {}, resetAt = previewUntil},
            [16] = {stage = 2, spell = 118, active = {}, resetAt = previewUntil},
            [1] = {stage = 3, spell = 122, active = {}, resetAt = previewUntil},
        }
        PaintRow(row, row.previewGroups, row.previewAnchor or UIParent, not row.previewAnchor)
        print("Jmo Suite: showing sample DR icons for 20 seconds. /jmo dr offset 0 -35 moves them further below the nameplate.")
        Arm()
    else
        print("Jmo Suite DR: /jmo dr offset <x> <y>, size <16-64>, test, npcs on|off, reset. Enable/disable in /jmo.")
        print("50% / 25% / IMM = next CC duration; CC = effect active; grey ~ timers are estimates. Tracks enemy players by default.")
        return
    end
    Settings(); Render()
end
Suite.RegisterFeature("nameplateDR", "Diminishing returns on enemy nameplates",
    "Thin-bordered CC icons below enemy players: next duration (50%, 25%, IMM) and an 18-second reset after CC ends. Readable enemy auras confirm timing; your targeted casts supply grey ~ estimates when auras are hidden. /jmo dr configures offsets, size and preview.",
    function(value)
        enabled = value
        events:UnregisterAllEvents(); Clear()
        if enabled then
            Settings()
            for _, event in ipairs({"NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_AURA", "PLAYER_ENTERING_WORLD",
                "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED",
                "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_COMBAT"}) do events:RegisterEvent(event) end
            RefreshPlates()
        end
    end)
