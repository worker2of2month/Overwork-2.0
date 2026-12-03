return function(magic)
    -- The empty HP skin already has a red bevel and its own inked border.
    local hp = UI.hpbar.background
    local bar = CreateBarWithSprites(0, 0, hp.spritename, hp.spritename)
    bar.background.shader.Set("Asgore", "charge_empty")
    local label = CreateText("", {0, 0}, 200, "BelowArena")
    label.SetFont("uibattlesmall")
    label.HideBubble()
    label.progressmode = "NONE"
    local outlineWidth = UI.hplabel.pixeloutlinewidth
    local lastCharge, lastCapacity, wasVisible, labelWidth
    return function(charge)
        local capacity = magic.capacity
        local button = UI.hatebtn
        local visible = button ~= nil and button.alpha > 0 and hp.alpha > 0
        if visible ~= wasVisible then
            bar.SetVisible(visible)
            label.alpha = visible and 1 or 0
            wasVisible = visible
        end
        if not visible then return end
        if lastCharge ~= charge or lastCapacity ~= capacity then
            bar.SetInstant(charge / capacity)
            if charge > 0 and charge < capacity then
                -- The middle row has one border pixel on the left and two on the right.
                local innerWidth = bar.background.width - 3
                local filled = math.floor(innerWidth * charge / capacity + 0.5)
                bar.mask.xscale = (1 + math.max(1, math.min(innerWidth - 1, filled))) / bar.mask.width
            end
            label.SetText(("[instant]HATE %d/%d"):format(charge, capacity))
            for _, glyph in ipairs(label.GetLetters()) do
                glyph.pixeloutlinewidth = outlineWidth
            end
            labelWidth = label.GetTextWidth()
            lastCharge, lastCapacity = charge, capacity
        end
        local barX = 640 - 6 - bar.background.width
        bar.background.MoveToAbs(barX, hp.absy)
        label.MoveToAbs(barX - 8 - labelWidth, UI.hptext.absy)
    end
end
