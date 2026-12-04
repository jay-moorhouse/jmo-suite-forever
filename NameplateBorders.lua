-- Multiply decorative border artwork by black, preserving its alpha/shape.
-- The health fill and selected/focus border textures retain their own colors.
local _, Suite = ...
local hooked = setmetatable({}, { __mode = "k" })
local events = CreateFrame("Frame")
local queued = false
local function Enabled() return not Suite.NameplatesEnabled or Suite.NameplatesEnabled() end
local function Public(v) return not issecretvalue or not issecretvalue(v) end

local function Accessible(region)
    local kind = type(region)
    return (kind == "table" or kind == "userdata") and
        (not region.IsForbidden or not region:IsForbidden())
end

local function Flatten(texture)
    if not Suite.CanChangeRegion(texture) or not texture.SetVertexColor then return end
    local state = hooked[texture]
    if not state then
        if not Enabled() then return end
        local r,g,b,a=texture:GetVertexColor()
        if not Public(r) or not Public(g) or not Public(b) or not Public(a) then return end
        state = {r=r,g=g,b=b,a=a}
        hooked[texture] = state
        local function Apply(self, nr, ng, nb, na)
            if state.updating then return end
            if Public(nr) and Public(ng) and Public(nb) and Public(na) and
                type(nr)=="number" and type(ng)=="number" and type(nb)=="number" and type(na)=="number" then
                state.r,state.g,state.b,state.a=nr,ng,nb,na
            end
            if not Suite.CanChangeRegion(self) then return end
            local r, g, b, a = self:GetVertexColor()
            local dr,dg,db,da=state.r,state.g,state.b,state.a
            if Enabled() then dr,dg,db,da=0,0,0,1 end
            if (not issecretvalue or (not issecretvalue(r) and not issecretvalue(g) and not issecretvalue(b) and not issecretvalue(a))) and
                r == dr and g == dg and b == db and a == da then return end
            state.updating = true
            self:SetVertexColor(dr, dg, db, da)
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
    if not Enabled() then return end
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
    if not Enabled() then
        for texture,state in pairs(hooked) do state.apply(texture) end
        return
    end
    if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        FlattenPlate(plate)
    end
end
Suite.RefreshNameplateBorders = Refresh

events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
local pendingUnits, refreshAll = {}, false
events:SetScript("OnEvent", function(_, event, unit)
    if event == "NAME_PLATE_UNIT_ADDED" and not Enabled() then return end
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
