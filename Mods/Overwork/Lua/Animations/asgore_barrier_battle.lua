local scores = require("Libraries/BarrierScores").scores
return function(baseline, kingScale)
    local stage = require("Animations/asgore_barrier_stage")(baseline, kingScale, 244)
    local scene = {}
    local swing, impulse, absorption, whiteSince
    local centre = stage.king.x
    local castLight = CreateSprite("asgore_phase1/attack/forge/starburst_flash0","BelowArena")
    castLight.alpha = 0
    local casting
    function scene.cue(action, seconds)
        if action=="reset" then
            casting = nil
            castLight.alpha = 0
        end
    end
    function scene.spear(action, seconds, style)
        local dir = (style=="thrustLeft" or style=="cutLeft") and -1 or 1
        if action=="windup" then
            swing = {Time.time, math.max(0.08, seconds), -4*dir}
            casting = {at=Time.time, duration=swing[2], charging=true}
        else
            impulse = {Time.time, 6*dir}
            casting = {at=Time.time, duration=0.24, x=Arena.currentx+dir*108, y=Arena.currenty+Arena.currentheight}
        end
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
        casting = nil
        castLight.alpha = 0
        Audio.Stop()
        stage.king.color = {1,1,1}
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
        if casting then
            local t = math.min(1,(Time.time-casting.at)/casting.duration)
            local x, y = stage.king.x+61*kingScale, baseline+154*kingScale
            if casting.charging then
                castLight.alpha = 0.4+0.6*t
                castLight.Scale(0.4+t*0.45,0.4+t*0.45)
            else
                x, y = x+(casting.x-x)*t, y+(casting.y-y)*t
                castLight.Scale(0.7,0.7)
                castLight.alpha = 1-t
            end
            castLight.MoveTo(math.floor(x+0.5),math.floor(y+0.5))
            if t==1 then casting=nil;castLight.alpha=0 end
        end
    end
    return scene
end

