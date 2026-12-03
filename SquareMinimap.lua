local _, Suite = ...
local enabled = false
local applying = false
local originalMask
local originalShape
local shapeInstalled = false
local border
local hooked = false
local needsApply = true
local ConfigureEvents
local hidden = {}
local events = CreateFrame("Frame")
local SQUARE_MASK = "Interface\\Buttons\\WHITE8X8"

local function SquareShape() return "SQUARE" end

local function HideDecoration(region)
    if not Suite.CanChangeRegion(region) or hidden[region] ~= nil then return end
    local alpha = region:GetAlpha()
    if issecretvalue and issecretvalue(alpha) then return end
    hidden[region] = alpha
    region:SetAlpha(0)
end

local function RefreshButtons()
    local icons = LibStub and LibStub("LibDBIcon-1.0", true)
    -- Reposition icons without Refresh(), which also replaces drag scripts.
    if icons and icons.SetButtonRadius and type(icons.radius) == "number" then
        icons:SetButtonRadius(icons.radius)
    end
end

local function Apply()
    if not needsApply then return end
    if not Suite.CanChangeRegion(Minimap) or InCombatLockdown() or applying then return end
    if not enabled and not hooked then needsApply = false; return end
    applying = true
    if not hooked then
        originalMask = Minimap.GetMaskTexture and Minimap:GetMaskTexture()
            or "ui-hud-minimap-frame-generic-mask"
        if issecretvalue and issecretvalue(originalMask) then
            originalMask = "ui-hud-minimap-frame-generic-mask"
        end
        hooksecurefunc(Minimap, "SetMaskTexture", function(_, mask)
            if applying then return end
            if issecretvalue and issecretvalue(mask) then return end
            originalMask = mask
            if enabled then needsApply = true end
            if enabled and not InCombatLockdown() and Suite.CanChangeRegion(Minimap) then
                applying = true
                Minimap:SetMaskTexture(SQUARE_MASK)
                applying = false
                needsApply = false
            end
        end)
        hooked = true
    end
    if enabled then
        if not shapeInstalled then
            originalShape = GetMinimapShape
            GetMinimapShape = SquareShape
            shapeInstalled = true
        end
        Minimap:SetMaskTexture(SQUARE_MASK)
        HideDecoration(_G.MinimapBorder)
        HideDecoration(_G.MinimapBorderTop)
        HideDecoration(_G.MinimapCompassTexture)
        HideDecoration(_G.MinimapCompassTextureUnderlay)
        if not border then
            border = CreateFrame("Frame", nil, Minimap, "BackdropTemplate")
            border:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -2, 2)
            border:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", 2, -2)
            border:SetBackdrop({edgeFile = SQUARE_MASK, edgeSize = 2})
            border:SetBackdropBorderColor(0, 0, 0, 1)
        end
        border:Show()
    else
        if shapeInstalled then
            if GetMinimapShape == SquareShape then GetMinimapShape = originalShape end
            shapeInstalled = false
        end
        Minimap:SetMaskTexture(originalMask)
        if border then border:Hide() end
        for region, alpha in pairs(hidden) do
            if Suite.CanChangeRegion(region) then
                region:SetAlpha(alpha)
                hidden[region] = nil
            end
        end
    end
    applying = false
    needsApply = false
    RefreshButtons()
end

ConfigureEvents = function()
    events:UnregisterAllEvents()
    if enabled or needsApply then
        events:RegisterEvent("PLAYER_ENTERING_WORLD")
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        if not Minimap then events:RegisterEvent("ADDON_LOADED") end
    end
end
events:SetScript("OnEvent", function() Apply(); ConfigureEvents() end)

Suite.RegisterFeature("squareMinimap", "Square minimap",
    "Show more terrain in the same space with a square minimap and a flat black border. Changes during combat apply afterward.",
    function(value)
        enabled = value
        needsApply = true
        Apply()
        ConfigureEvents()
    end)
