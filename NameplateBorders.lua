-- Multiply decorative border artwork by black, preserving its alpha/shape.
-- The health fill and selected/focus border textures retain their own colors.
local _, Suite = ...
local hooked = setmetatable({}, { __mode = "k" })
local events = CreateFrame("Frame")
local queued = false

local function Accessible(region)
    local kind = type(region)
    return (kind == "table" or kind == "userdata") and
        (not region.IsForbidden or not region:IsForbidden())
end

local function Flatten(texture)
    if not Suite.CanChangeRegion(texture) or not texture.SetVertexColor then return end
    local state = hooked[texture]
    if not state then
        state = {}
        hooked[texture] = state
        local function Apply(self)
            if state.updating or not Suite.CanChangeRegion(self) then return end
            local r, g, b, a = self:GetVertexColor()
            if (not issecretvalue or (not issecretvalue(r) and not issecretvalue(g) and not issecretvalue(b) and not issecretvalue(a))) and
                r == 0 and g == 0 and b == 0 and a == 1 then return end
            state.updating = true
            self:SetVertexColor(0, 0, 0, 1)
            state.updating = false
        end
        state.apply = Apply
        hooksecurefunc(texture, "SetVertexColor", Apply)
        hooksecurefunc(texture, "SetAtlas", Apply)
        hooksecurefunc(texture, "SetTexture", Apply)
    end
    state.apply(texture)
end

local function FlattenPlate(plate)
    if not Accessible(plate) then return end
    local frame = plate.UnitFrame
    if not Accessible(frame) then return end
    local container = frame.HealthBarsContainer
    local bar = (container and container.healthBar) or frame.healthBar
    if Accessible(bar) then Flatten(bar.bgTexture); Flatten(bar.border) end
    if Accessible(container) then Flatten(container.border) end
    local level = frame.PlayerLevelDiffFrame
    if Accessible(level) then Flatten(level.playerLevelDiffIcon) end
end

local function Refresh()
    if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        FlattenPlate(plate)
    end
end

events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
local pendingUnits, refreshAll = {}, false
events:SetScript("OnEvent", function(_, event, unit)
    if event == "NAME_PLATE_UNIT_ADDED" then pendingUnits[unit] = true else refreshAll = true end
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        if refreshAll then
            Refresh()
        else
            for token in pairs(pendingUnits) do FlattenPlate(C_NamePlate.GetNamePlateForUnit(token)) end
        end
        refreshAll = false
        wipe(pendingUnits)
    end)
end)
