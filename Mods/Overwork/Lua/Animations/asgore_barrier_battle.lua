-- The barrier fight. Phase 3.0: Asgore beside the six capsules. After the last
-- 3.0 defense he absorbs the SOULs, the screen burns white and phase 3.5 begins
-- with the same king, now in flames with the SOULs in his breastplate. After the
-- last 3.5 defense the SOULs tear free and the scene ends on white.
local scores = require("Libraries/BarrierScores").scores
local floorY, kingX = 232, 144
-- Elements whose windup raises a burning fist instead of the trident.
local fireCues = {sweep = true, vault = true, orbit = true, rain = true, ring = true}
local soulColours = {cyan = true, orange = true, blue = true, purple = true, green = true, yellow = true}
local ascendedLines = {
    {"Шесть душ горят в груди Азгора. Плащ охвачен пламенем.",
     "Six SOULs burn in Asgore's chest. His cloak is wreathed in flame."},
    {"Души вспыхивают по очереди, будто отвечают на каждый взмах трезубца.",
     "The SOULs flare in turn, as if answering every sweep of the trident."},
    {"Азгор дышит ровно. Барьер за его спиной мерцает в такт душам.",
     "Asgore breathes evenly. The barrier behind him flickers in time with the SOULs."},
    {"Пламя на плаще белеет. Азгору тяжело удерживать столько силы.",
     "The flames on his cloak turn white. So much power is hard for him to hold."},
    {"Шесть огней сливаются в один. Азгор в последний раз поднимает трезубец.",
     "Six lights merge into one. Asgore raises his trident one last time."}
}

local function ease(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

-- options.ascended starts directly in phase 3.5.
-- options.onAscend runs once the 3.5 king is on screen and the white has cleared.
-- options.onFinish runs when the closing white is complete.
return function(options)
    options = options or {}
    local stage = require("Animations/asgore_barrier_stage")(floorY, kingX)
    local king = stage.king
    local scene = {stage = stage, ascendedLines = ascendedLines}
    local step, stepAt
    local absorption, veil, freed
    if options.ascended then stage.ascend() end

    local function hideBattle()
        State("ASGORESOULS")
        UI.Hide(true)
        Arena.Hide()
        Player.sprite.alpha = 0
        NewAudio.Stop("src")
        king.reset()
    end
    local function white()
        local sheet = CreateSprite("px", "Top")
        sheet.Scale(640 / sheet.width, 480 / sheet.height)
        sheet.MoveTo(320, 240)
        return sheet
    end

    function scene.cue(action)
        if action == "reset" then king.reset() end
    end
    function scene.spear(action, seconds, style)
        if step then return end
        if action == "release" then king.release(style) else king.windup(seconds, style) end
    end
    -- Cues from the barrier waves. A SOUL colour sends that SOUL circling the
    -- king; "still" and "move" flash his eye cyan or orange before a strike that
    -- fills the box; "red" announces his own fire and trident; "gravity" flashes
    -- it blue before the blue SOUL's floor moves.
    function scene.tell(id)
        if step then return end
        if fireCues[id] then king.markFire() end
        if soulColours[id] then
            stage.lend(id)
        elseif id == "clear" or id == "recall" then
            stage.lend(nil)
        elseif id == "still" or id == "move" then
            -- The stroke plays its own eyeflash sound.
            stage.eyeFlash(id)
        elseif id == "red" then
            stage.eyeFlash("red", "eyeflash")
        elseif id == "gravity" then
            -- The blue SOUL's floor is about to move; the forge plays the cast.
            stage.eyeFlash("blue")
        end
    end
    function scene.dodge() if not step then king.guard() end end
    function scene.impact() if not step then king.impact() end end
    function scene.isDodging() return king.isGuarding() end
    function scene.isAscended() return stage.ascended == true end

    function scene.turn(round)
        if stage.ascended then
            local line = ascendedLines[math.min(#ascendedLines, round)]
            return "ascended_" .. math.min(#ascendedLines, round), line
        end
        local score = scores[math.min(#scores, round)]
        return score[1], {score[2], score[3]}
    end

    function scene.finishDefense()
        if step then return end
        hideBattle()
        stage.settle()
        if stage.ascended then
            step, stepAt = "freeing", Time.time
            Audio.PlaySound("heavydamage", 0.7)
        else
            step, stepAt = "absorbing", Time.time
            absorption = stage.absorb()
        end
    end

    -- The SOULs leave the chest one by one and rise out of the frame.
    local function updateFreeing(now)
        local t = now - stepAt
        local pose = t < 0.10 and "guard/recoil" or t < 0.22 and "guard/recover" or "guard/brace"
        king.update(now, pose)
        if not freed then
            freed = {}
            for i = 1, 6 do
                local x, y = stage.chestHeart(i)
                local heart = CreateSprite("asgore_phase3/absorb/soul-" .. (i - 1), "Top")
                heart.Scale(2, 2)
                heart.MoveTo(x, y)
                local angle = math.rad(60 + (i - 1) * 12)
                freed[i] = {heart = heart, x = x, y = y, at = 0.55 + (i - 1) * 0.16,
                            dx = math.cos(angle) * (i <= 3 and -1 or 1), dy = math.sin(angle)}
            end
        end
        for i, f in ipairs(freed) do
            local age = t - f.at
            if age >= 0 then
                if not f.sounded then
                    f.sounded = true
                    Audio.PlaySound("spawn", 0.30)
                    stage.souls[i].glow.alpha = 0
                end
                local travel = 260 * age * age + 40 * age
                f.heart.MoveTo(math.floor(f.x + f.dx * travel * 0.5 + 0.5), math.floor(f.y + f.dy * travel + 0.5))
                local scale = 2 + age
                f.heart.Scale(scale, scale)
            end
        end
        local fade = ease((t - 1.9) / 1.8)
        if fade > 0 then
            veil = veil or white()
            veil.alpha = fade
        end
        if fade >= 1 and t >= 4.6 then
            step = "done"
            if options.onFinish then options.onFinish() end
        end
    end

    -- Under the white, the king becomes the 3.5 king. Then the white clears.
    local function updateAscending(now)
        local t = now - stepAt
        veil.alpha = 1 - ease((t - 0.5) / 1.4)
        if t >= 2.1 then
            veil.Remove()
            veil, step = nil, nil
            if options.onAscend then options.onAscend() end
        end
    end

    function scene.update()
        local now = Time.time
        stage.update(now)
        if step == "absorbing" then
            king.update(now)
            if absorption.update() then
                stepAt = stepAt or now
                if not absorption.whiteAt then absorption.whiteAt = now end
                if now - absorption.whiteAt >= 0.6 then
                    veil = white()
                    absorption.remove()
                    absorption = nil
                    stage.ascend()
                    Audio.PlaySound("Boom", 0.55)
                    step, stepAt = "ascending", now
                end
            end
            return
        elseif step == "ascending" then
            king.update(now)
            updateAscending(now)
            return
        elseif step == "freeing" then
            updateFreeing(now)
            return
        elseif step == "done" then
            return
        end
        king.update(now)
    end
    return scene
end
