-- Start through the practice entry point, then replay each higher setting.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local choose, step, finish = EnemyDialogueEnding, Update, DefenseEnding
local tier, current, previousEye, shots, flashes, throws = 1
local startX, palm, palmLead, excursion, returned
local lastLane, warnedX

function EnemyDialogueEnding()
    choose()
    assert(attackTier == tier and practiceTier == tier)
    current, previousEye, shots, flashes, throws = nil, nil, {drops = 0, sparks = 0}, 0, {}
    startX, palm, palmLead, excursion, returned = nil, nil, 0, 0, false
end

function Update()
    step()
    if GetCurrentState() ~= "DEFENDING" then
        Input = {Confirm = Time.frameCount % 8 == 0 and 1 or 0}
        return
    end
    -- This replay counts all casts, including after HATE has lowered the cap to 33.
    Player.ForceHP(99)
    local wave = Wave[1]
    if wave ~= current then
        current = wave
        startX = Arena.x
        local create, absolute = wave.CreateProjectile, wave.CreateProjectileAbs
        wave.CreateProjectile = function(image, x, y, layer)
            if image == "asgore_phase1/attack/lhand" or image == "asgore_phase1/attack/rhand" then
                palm = create(image, x, y, layer)
                return palm
            end
            if image == "bigfire" then shots.drops = shots.drops + 1 end
            if image == "firebullet0" and layer == "ArenaRain" then shots.sparks = shots.sparks + 1 end
            return create(image, x, y, layer)
        end
        wave.CreateProjectileAbs = function(image, x, y, layer)
            if image == "asgore_phase1/attack/trident_attack" then
                assert(math.abs(x - Arena.currentx) > Arena.currentwidth / 2)
                throws[#throws + 1] = x < Arena.currentx and "left" or "right"
            end
            return absolute(image, x, y, layer)
        end
    end
    local offset = math.abs(Arena.currentx - startX)
    if wave.laneMarker then
        if lastLane ~= wave.laneMarker then lastLane, warnedX = wave.laneMarker, wave.laneMarker.absx end
        assert(math.abs(wave.laneMarker.absx - warnedX) < 0.01, "the warned lane moved during a shove")
    end
    if palm and palm.isactive and palm.sprite.alpha > 0.1 and excursion < 0.01 then
        palmLead = palmLead + Time.dt
    end
    excursion = math.max(excursion, offset)
    if excursion > 20 and offset < 0.1 then returned = true end
    if wave.eyeflash and wave.eyeflash.isactive and wave.eyeflash ~= previousEye then
        flashes, previousEye = flashes + 1, wave.eyeflash
    end
end

function DefenseEnding()
    if current.scriptname ~= "ASGORE_phase1_tridentswing_2" then
        assert(excursion > 20 and returned, "the hand must push the arena out and back")
        assert(palmLead > 0.25, "the hand must warn before the arena starts moving")
    end
    if current.scriptname == "ASGORE_phase1_fireballs" then
        assert(shots.drops == ({8, 10, 16, 18, 21})[tier])
        assert(shots.sparks == 8 * shots.drops)
    elseif current.scriptname == "ASGORE_phase1_tridentswing_2" then
        assert(flashes == ({3, 4, 4, 5, 6})[tier])
        assert(current.fireballsSpeed == ({1.25, 2.15, 2.50, 2.78, 3.05})[tier])
    else
        assert(#throws == 5)
        for i, side in ipairs(throws) do
            local fromRight = tier ~= 1 and tier ~= 4 and i % 2 == 0
            assert(side == (fromRight and "right" or "left"))
        end
    end
    finish()
    if tier == 5 then
        print("completed all five practice tiers")
        State("DONE")
    else
        tier = tier + 1
        practiceTier = tier
        State("ENEMYDIALOGUE")
    end
end
