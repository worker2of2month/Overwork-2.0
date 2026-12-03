-- Run the mod's own callbacks, attack selection, animation library and wave.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, endDefense, selectWave = Update, DefenseEnding, EnemyDialogueEnding
local frames, requestedEnd, reachedFinalPhase = 0, false, false
local contacts, damage = 0, 0
local swingTier = 1
local singleFlashes, doubleFlashes, singleSwings, doubleSwings = 0, 0, 0, 0
local attackSounds = {}
local strikeElapsed, strikeDuration, twinStrike
local checkedSingle, checkedTwin = false, false
local fixedStep = true
-- The hard wave starts five alternating throws, then switches to rain.
local volleyPhaseFrames = {4, 98, 192, 286, 380, 474}
local fourthTier, originalRows, crossed = false, 0, false
local firstPair, rainCenterX
local previousRainCount = 0
local lastTrident, reachedFarEdge, retractions = nil, false, 0
local releaseTicks = {54, 50, 46, 42, 38}
local volleyPhase = 0
function EnemyDialogueEnding()
    selectWave()
    if nextwaves[1] == "ASGORE_phase1_trident" then
        assert(attackTier == 5, "practice should select the fifth trident tier")
        attackTier = fourthTier and 4 or 3
    elseif nextwaves[1] == "ASGORE_phase1_tridentswing_2" then
        assert(attackTier == 5)
        attackTier = 3  -- This replay checks the original flash timing.
    end
    if nextwaves[1] ~= "ASGORE_phase1_tridentswing" then return end
    -- Exercise the same animation thresholds when a display tick advances less game time.
    assert(attackTier == 5, "practice should default to maximum swing difficulty")
    attackTier = swingTier
    Time.timeScale = swingTier == 3 and 0.8 or 1
end
function Update()
    update()
    if GetCurrentState() ~= "DEFENDING" then return end
    -- Chaining a defense can expose the new wave before its first Update.
    if frames == 0 and Wave[1].scriptname == "ASGORE_phase1_trident" and Wave[1].spawntimer == 0 then return end
    -- Input-free replay must survive long enough to observe the ending.
    Player.hp = Player.maxhp
    frames = frames + 1
    assert(#Wave == 1 and Wave[1].scriptname == possible_attacks[1])
    assert(wavetimer == math.huge)
    local wave = Wave[1]
    if wave.scriptname == "ASGORE_phase1_trident" then
        if wave.FireWall[1] then assert(wave.FireWall[1].sprite.layer == "ArenaClipped") end
        if wave.fireballs[1] then assert(wave.fireballs[1].sprite.layer == "ArenaRain") end
        if frames == volleyPhaseFrames[volleyPhase + 1] then volleyPhase = volleyPhase + 1 end
        assert(wave.attack_number == volleyPhase, "trident volley "..tostring(wave.attack_number).." at tick "..frames)
        if fourthTier then
            if wave.warning and wave.warning.isactive then
                assert(not wave.bullet or not wave.bullet.isColliding(), "trident overlaps the soul during its warning")
            elseif wave.bullet and wave.bullet ~= lastTrident then
                local shot = wave.bullet
                assert(wave.spawntimer == releaseTicks[wave.attack_number], "unexpected warning duration")
                local tip = shot.x + (1 - shot.sprite.xpivot) * shot.sprite.width * shot.sprite.xscale
                assert(tip <= -Arena.currentwidth / 2, "trident first appeared inside the arena")
                lastTrident = shot
            end
            if wave.bullet and wave.bullet.x >= Arena.currentwidth / 2 then
                reachedFarEdge = true
            elseif reachedFarEdge and wave.bullet and wave.bullet.x <= -Arena.currentwidth / 2 then
                reachedFarEdge = false
                retractions = retractions + 1
            end
            if #wave.fireballs > previousRainCount then
                local start = previousRainCount
                originalRows = originalRows + 1
                rainCenterX = rainCenterX or (wave.fireballs[start+3].absx + wave.fireballs[start+4].absx) / 2
                for lane = 1, 3 do
                    local a, b = wave.fireballs[start + lane * 2 - 1], wave.fireballs[start + lane * 2]
                    assert(a.y == b.y and math.abs((a.absx + b.absx)/2 - rainCenterX - (lane - 2)*60) < 0.01,
                           "the falling lanes moved with the hand")
                end
                firstPair = firstPair or {wave.fireballs[1], wave.fireballs[2]}
            end
            previousRainCount = #wave.fireballs
            if firstPair and firstPair[1].isactive and firstPair[1].x > firstPair[2].x + 5 then crossed = true end
        end
    elseif wave.scriptname == "ASGORE_phase1_tridentswing_2" then
        fixedStep = fixedStep and math.abs(Time.dt - 1/60) < .0000001
        if fixedStep then
            local eyeActive = wave.eyeflash and wave.eyeflash.isactive or false
            local inFlash = frames >= 108 and frames < 594 and (frames - 108) % 157 < 15
            assert(eyeActive == inFlash, "eye flash "..tostring(eyeActive).." at tick "..frames)
        end
    end
    if wave.scriptname == "ASGORE_phase1_tridentswing" then
        if wave.blinkstage == 2 and wave.BlinkTimer == wave.TimeBetweenBlinks then
            assert(wave.eyeflash.isactive)
            singleFlashes = singleFlashes + 1
        elseif wave.blinkstage == 3 and wave.BlinkTimer == wave.TimeBetweenBlinks + 15 then
            assert(wave.eyeflash.isactive and wave.eyeflash2.isactive)
            doubleFlashes = doubleFlashes + 1
        elseif wave.blinkstage == 4 and wave.BlinkTimer == wave.TimeBetweenBlinks + 15 then
            singleSwings = singleSwings + 1
        elseif wave.blinkstage == 5 and wave.BlinkTimer == wave.TimeBetweenBlinks + 50 then
            doubleSwings = doubleSwings + 1
        end
    end
    if wave.scriptname == "ASGORE_phase1_tridentswing" and swingTier == 3 then
        if wave.blinkstage == 4 and wave.BlinkTimer == wave.TimeBetweenBlinks + 15 then
            strikeElapsed, strikeDuration, twinStrike = 0, 4 * wave.SpeedOfBlinks, false
        elseif wave.blinkstage == 5 and wave.BlinkTimer == wave.TimeBetweenBlinks + 50 then
            strikeElapsed, strikeDuration, twinStrike = 0, 3 * 1.5 * wave.SpeedOfBlinks, true
        elseif strikeElapsed then
            strikeElapsed = strikeElapsed + Time.dt
            if wave.BlinkTimer == 0 then
                assert(strikeElapsed >= strikeDuration - .000001 and strikeElapsed - Time.dt < strikeDuration + .000001,
                       "trident recovery is out of step with its animation")
                checkedSingle = checkedSingle or not twinStrike
                checkedTwin = checkedTwin or twinStrike
                strikeElapsed = nil
            end
        end
    end
    local channel = 1
    while NewAudio.Exists("MusicPlaySound" .. channel) do
        local id = "MusicPlaySound" .. channel
        if not NewAudio.isStopped(id) then attackSounds[NewAudio.GetAudioName(id,false)] = true end
        channel = channel + 1
    end
    if wave.scriptname == "ASGORE_phase1_trident" and wave.spawntimer == 3 then
        Player.MoveTo(0, wave.attack_number % 2 == 0 and -43 or 50, true)
    end
    if frames == 1 then
        local onHit = wave.OnHit
        wave.OnHit = function(bullet)
            -- A stationary soul can lose enough maximum HP to make a red hit lethal.
            if not Player.isHurting and Player.maxhp <= 33 then
                Player.SetMaxHPShift(99, 0, true, false, false)
                Player.hp = Player.maxhp
            end
            local before, maximum = Player.hp, Player.maxhp
            local kind = bullet.GetVar("type")
            onHit(bullet)
            contacts = contacts + 1
            local weapon = wave.scriptname == "ASGORE_phase1_tridentswing" or kind == "1hit" or kind == "red"
            local red = kind == "red" or (wave.scriptname == "ASGORE_phase1_tridentswing" and bullet.GetVar("color") == 3)
            local capLoss = 1
            if weapon then capLoss = red and 10 or 4
            elseif kind == "stream" then capLoss = 3 end
            local lostMax = Player.hp < before and capLoss or 0
            assert(Player.maxhp == math.max(1, maximum - lostMax), "wrong HATE on " .. wave.scriptname)
            if Player.hp < before then
                local loss = before - Player.hp
                if wave.scriptname == "ASGORE_phase1_trident" then
                    local expected = {["1hit"] = 5, stream = 4, fire = 1}
                    assert(loss == expected[bullet.GetVar("type")])
                elseif wave.scriptname == "ASGORE_phase1_tridentswing_2" then
                    assert(loss == (kind == 1 and 1 or 33),
                           ("unexpected %s hit at %g/%g HP: lost %g"):format(tostring(kind), before, maximum, loss))
                else
                    local color = bullet.GetVar("color")
                    assert((color == 1 and not Player.isMoving and loss == 6) or
                           (color == 2 and Player.isMoving and loss == 6) or
                           (color == 3 and loss == 33))
                end
                damage = damage + loss
            end
        end
        local endWave = wave.EndWave
        wave.EndWave = function()
            if wave.scriptname == "ASGORE_phase1_trident" then
                assert(#wave.fireballs == 0 and #wave.FireWall == 0, "ended with fire still in flight")
            end
            requestedEnd = true
            endWave()
        end
    end
    reachedFinalPhase = reachedFinalPhase or wave.blinkstage == 6 or
        (wave.scriptname == "ASGORE_phase1_tridentswing_2" and frames > 400 and Arena.width == 480) or wave.attack_number == 6
end
function DefenseEnding()
    endDefense()
    if possible_attacks[1] == "ASGORE_phase1_tridentswing" and swingTier == 3 then
        assert(checkedSingle and checkedTwin, "missing single or double swing recovery")
        Time.timeScale = 1
    end
    assert(contacts > 0, "no projectile contacted the player")
    if possible_attacks[1] ~= "ASGORE_phase1_tridentswing" then
        assert(damage > 0, "trident did not damage the player")
    end
    assert(frames > 120 and requestedEnd and reachedFinalPhase, "incomplete Asgore defense")
    if possible_attacks[1] == "ASGORE_phase1_trident" then
        assert(frames > volleyPhaseFrames[6] and volleyPhase == #volleyPhaseFrames)
        assert(attackSounds.warning and attackSounds.spearswing and attackSounds.bwoar)
        if not fourthTier then
            fourthTier = true
            volleyPhaseFrames = {4, 112, 212, 304, 388, 464}
            volleyPhase, frames, contacts, damage = 0, 0, 0, 0
            requestedEnd, reachedFinalPhase, attackSounds = false, false, {}
            State("ENEMYDIALOGUE")
            return
        end
        assert(retractions == 5, "not all five tridents crossed the arena and retracted")
        assert(originalRows == 22 and crossed, "missing paired fire streams")
    elseif possible_attacks[1] == "ASGORE_phase1_tridentswing_2" then
        assert(attackSounds.trident_pickup and attackSounds.eyeflash, "missing trident preparation sounds")
        assert(attackSounds.spearswing and attackSounds.hammerhit, "missing trident strike sounds")
        if fixedStep then assert(frames == 676) end
    elseif possible_attacks[1] == "ASGORE_phase1_tridentswing" then
        assert(attackSounds.warning_2 and attackSounds.spearswing)
        assert(singleFlashes == ({3, 4, 5, 6, 8})[swingTier] and doubleFlashes == ({0, 0, 1, 3, 5})[swingTier])
        assert(singleSwings == singleFlashes and doubleSwings == doubleFlashes)
    end
    if possible_attacks[1] == "ASGORE_phase1_tridentswing" and swingTier < 5 then
        swingTier = swingTier + 1
        singleFlashes, doubleFlashes, singleSwings, doubleSwings = 0, 0, 0, 0
        attackSounds = {}
        frames, requestedEnd, reachedFinalPhase, contacts, damage = 0, false, false, 0, 0
        State("ENEMYDIALOGUE")
        return
    end
    print("Completed " .. possible_attacks[1] .. " in " .. frames .. " defense frames")
    State("DONE")
end
