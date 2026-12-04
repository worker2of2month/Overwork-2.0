local scores = require("Libraries/BarrierScores").scores
return function()
    local stage = require("Animations/asgore_barrier_stage")()
    local scene = {}
    local swing, impulse, absorption, whiteSince, cueUntil
    local centre = stage.king.x
    local baseline = stage.king.y
    local hint = CreateText("", {10, 471}, 615, "Top")
    hint.HideBubble()
    hint.progressmode = "NONE"
    hint.Scale(0.65, 0.65)
    hint.pixeloutlinewidth = 1
    hint.alpha = 0
    local hints = {
        cyan={"Стой", "Hold still"}, orange={"Z — рывок", "Z to dash"},
        purple={"Вверх / вниз — нити", "Up / Down to switch threads"}, yellow={"Z — выстрел", "Z to fire"},
        green={"Стрелки — щит", "Arrows to face the strike"}, blue={"Вверх — прыжок   Z — отбить", "Up to jump   Z to parry"},
        still={"Голубой замах — стой", "Cyan swing — hold still"}, move={"Оранжевый замах — двигайся", "Orange swing — keep moving"},
        gate={"Между корнями и пламенем", "Between the roots and the flames"},
        orbit={"Держись на тёмном камне", "Stay on the dark stone"}
    }
    function scene.soul(id)
        local line = hints[id]
        hint.alpha = line and 1 or 0
        if line then hint.SetText("[font:uidialog][instant]" .. line[GetLanguage()=="ru" and 1 or 2]) end
    end
    function scene.cue(action, seconds)
        if action=="reset" then scene.soul("clear"); return end
        cueUntil = Time.time + seconds
    end
    function scene.spear(action, seconds, style)
        local dir = (style=="thrustLeft" or style=="cutLeft") and -1 or 1
        if action=="windup" then swing = {Time.time, math.max(0.08, seconds), -4*dir}
        else impulse = {Time.time, 6*dir} end
    end
    function scene.dodge() impulse = {Time.time, -8} end
    function scene.impact() Audio.PlaySound("dang", 0.32) end
    function scene.isDodging() return impulse and Time.time - impulse[1] < 0.24 end
    function scene.turn(round)
        local score = scores[math.min(#scores, round)]
        return score[1], {score[2], score[3]}
    end
    function scene.finishDefense()
        if absorption then return end
        State("ASGORESOULS")
        UI.Hide(true)
        Arena.Hide()
        Player.sprite.alpha = 0
        scene.soul("clear")
        Audio.Stop()
        stage.king.MoveTo(centre, baseline)
        for _, glass in ipairs(stage.capsules) do glass.alpha = 1 end
        absorption = stage.absorb()
    end
    function scene.update()
        stage.update()
        if absorption then
            if absorption.update() then
                whiteSince = whiteSince or Time.time
                if Time.time >= whiteSince + 1 then
                    SetRealGlobal("ow_phase_three_complete",true)
                    State("DONE")
                end
            end
            return
        end
        local shift = 0
        if swing then
            local t = (Time.time - swing[1]) / swing[2]
            if t >= 1 then swing = nil else shift = swing[3] * math.sin(t * math.pi * 0.5) end
        end
        if impulse then
            local t = (Time.time - impulse[1]) / 0.24
            if t >= 1 then impulse = nil else shift = impulse[2] * math.sin(t * math.pi) end
        end
        stage.king.MoveTo(centre + math.floor(shift + 0.5), baseline)
        local light = cueUntil and Time.time < cueUntil and (0.90 + 0.10 * math.cos(Time.time * 14)) or 1
        for _, glass in ipairs(stage.capsules) do glass.alpha = light end
    end
    return scene
end
