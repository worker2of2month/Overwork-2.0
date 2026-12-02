return function(capacity)
    local width = 100
    local bar = CreateBar(0, 0, width, 6)
    bar.AddOutline(1, 0.48, 0.39, 0.45)
    bar.background.color32 = {32, 15, 23}
    bar.fill.color32 = {236, 35, 61}
    local label = CreateText("", {0, 0}, 200, "BelowArena")
    label.SetFont("uibattlesmall")
    label.HideBubble()
    label.progressmode = "NONE"
    local lastCharge, wasVisible, labelWidth
    return function(charge)
        local button = UI.hatebtn
        local hp = UI.hpbar.background
        local visible = button ~= nil and button.alpha > 0 and hp.alpha > 0
        if visible ~= wasVisible then
            bar.SetVisible(visible)
            label.alpha = visible and 1 or 0
            wasVisible = visible
        end
        if not visible then return end
        if lastCharge ~= charge then
            bar.SetInstant(charge / capacity)
            label.SetText(("[instant]HATE %d/%d"):format(charge, capacity))
            labelWidth = label.GetTextWidth()
            lastCharge = charge
        end
        local center = button.absx + button.width * button.xscale / 2
        bar.outline.MoveToAbs(math.floor(center - width / 2) - 1, hp.absy)
        label.MoveToAbs(math.floor(center - labelWidth / 2), hp.absy + 10)
    end
end
