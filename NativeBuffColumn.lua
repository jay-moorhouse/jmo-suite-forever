-- Blizzard owns aura selection, visibility, timers and layout, including in combat.
-- Reference: Blizzard_AuraContainer/Blizzard_CustomAuraContainer.lua and
-- Blizzard_CustomAuraButton.lua in the client's UI source. No third-party addon API.
local _, Suite = ...

function Suite.CreateNativeBuffColumn(parent, spellIDs, size, shade)
    if InCombatLockdown() then return nil, "configure the columns outside combat" end
    if not C_AddOns or not C_AddOns.LoadAddOn then return nil, "Blizzard's aura display is unavailable" end
    local ok, loaded, reason = pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
    if not ok or not loaded then return nil, "could not load Blizzard_AuraContainer: " .. tostring(reason or loaded) end
    local container
    local built, err = pcall(function()
        container = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
        -- Only our plain parent has fixed dimensions. The native container's
        -- size becomes secret as it packs active buffs; never read it back.
        container:SetPoint("TOPLEFT", parent, "TOPLEFT")
        container:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Vertical)
        container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
        container:SetFlowLayoutAnchorPoint("TOPLEFT")
        for index, id in ipairs(spellIDs) do
            local candidates = {}
            local family = Suite.IndicatorSpellAliases and Suite.IndicatorSpellAliases[id]
            for _, member in ipairs(family or {id}) do candidates[member] = true end
            container:AddAuraGroup("spell" .. id, "HELPFUL", {
                candidateFilters = {includeSpellIDs = candidates},
                maxFrameCount = 1,
                layout = {elementWidth = size, elementHeight = size, elementSpacing = 5, groupSpacing = 5, layoutIndex = index},
                initializeFrame = function(button)
                    -- Blizzard calls this before restricting the button. All
                    -- styling and display bindings happen here, never on update.
                    button:SetSize(size, size)
                    button:SetMouseClickEnabled(false)
                    button:EnableMouseMotion(false)
                    local image = button:CreateTexture(nil, "ARTWORK")
                    image:SetAllPoints()
                    image:SetTexCoord(0.07, 0.93, 0.07, 0.93)
                    local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
                    cooldown:SetAllPoints()
                    cooldown:SetDrawEdge(false)
                    cooldown:SetDrawBling(false)
                    cooldown:SetHideCountdownNumbers(true)
                    cooldown:EnableMouse(false)
                    local overlay = CreateFrame("Frame", nil, button)
                    overlay:SetAllPoints()
                    overlay:SetFrameLevel(cooldown:GetFrameLevel() + 1)
                    overlay:EnableMouse(false)
                    local border = overlay:CreateTexture(nil, "OVERLAY")
                    border:SetAllPoints()
                    border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
                    border:SetTexCoord(0.1875, 0.8125, 0.1875, 0.8125)
                    border:SetDesaturated(shade < 1)
                    border:SetVertexColor(shade, shade, shade, 1)
                    local timer = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
                    timer:SetPoint("CENTER")
                    local stacks = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                    stacks:SetPoint("BOTTOMRIGHT", -2, 2)
                    button:SetIcon(image)
                    button:SetDurationCooldown(cooldown)
                    button:SetDurationText(timer, nil)
                    button:SetApplicationCount(stacks, nil)
                end,
            })
        end
        container:SetUnit("player")
    end)
    if not built then
        if container then
            pcall(container.Hide, container)
            if container.SetUnit then pcall(container.SetUnit, container, nil) end
        end
        return nil, "native aura setup failed: " .. tostring(err)
    end
    return container
end
