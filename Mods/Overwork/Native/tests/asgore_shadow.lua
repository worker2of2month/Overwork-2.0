dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local start, choose, update, finish = EncounterStarting, EnemyDialogueEnding, Update, DefenseEnding
local tier, signChanges, swept, side, hits = 1, 0, false, nil, 0
local currentWave, previousPlant, previousTilt, dodgeY, sparkCount, lastAim, vertical
local ignite, fireHits = IgnitePlayer, 0
function IgnitePlayer()
    fireHits = fireHits + 1
    ignite()
end
function EncounterStarting()
    start()
    local hand = SetAsgoreShadowHand
    function SetAsgoreShadowHand(tilt, plant, light)
        hand(tilt, plant, light)
        if tilt then
            assert(asgoreFeet.yscale == 1 and asgoreTorso.xscale == 1)
            assert(math.abs(plant - (previousPlant or 0)) < 0.1, "trident jumped between poses")
            assert(not previousTilt or math.abs(tilt - previousTilt) < 0.10, "shadow jumped during handoff")
            if plant < 0.99 then assert(light == 0) end
            previousPlant, previousTilt = plant, tilt
            local sign = tilt > 0 and 1 or -1
            if side and side ~= sign then signChanges = signChanges + 1 end
            side = sign
            if math.abs(tilt) < 0.26 then swept = true end
        else
            previousPlant, previousTilt = nil, nil
        end
    end
end
function EnemyDialogueEnding()
    choose()
    assert(attackTier == 5, "practice should select the fifth shadow tier")
    attackTier = math.min(tier, 5)
end
function Update()
    update()
    Input = {}
    if GetCurrentState() ~= "DEFENDING" then
        Input.Confirm = Time.frameCount % 8 == 0 and 1 or 0
        return
    end
    local wave = Wave[1]
    if wave ~= currentWave then
        currentWave = wave
        dodgeY, sparkCount, lastAim, vertical = nil, 0, -10, -1
        local spawn = wave.CreateProjectile
        wave.CreateProjectile = function(name, x, y, layer)
            if name == "hitbox_fire" then
                assert(y == Player.y and math.abs(x) == Arena.width / 2 - 7)
                if Time.wave - lastAim > 1.2 then vertical = -vertical end
                lastAim, dodgeY = Time.wave, y + 22 * vertical
                sparkCount = sparkCount + 1
            end
            return spawn(name, x, y, layer)
        end
        if tier <= 5 then Player.MoveTo(-92, -57) end
        local hit = wave.OnHit
        wave.OnHit = function(shot)
            local before, previousHits = Player.hp, fireHits
            hit(shot)
            if Player.hp < before then
                assert(tier == 6 and Time.wave > 2.5,
                       "dodge failed on shadow tier " .. tier .. " at " .. Time.wave)
                assert(Player.isHurting == (shot.GetVar("type") ~= "spark"))
                assert(fireHits == previousHits + 1, "fire must ignite once per damaging hit")
                if shot.GetVar("type") ~= "spark" then assert(before - Player.hp == 10) end
                assert(math.abs(Player.x) >= Arena.width / 2 - 9)
                hits = hits + 1
            else
                assert(fireHits == previousHits, "harmless contact ignited the player")
            end
        end
    end
    if tier == 6 then
        Player.MoveTo((hits == 0 and 1 or -1) * (Arena.width / 2 - 8), 0)
        if hits >= 2 then
            print("stationary, alternating and sweeping shadows verified")
            State("DONE")
        end
        return
    end
    local left, right = wave.ShadowBounds(Player.y)
    -- On master, give the player a quarter second to read each targeting line.
    if dodgeY and (tier ~= 5 or Time.wave-lastAim >= 0.25) and math.abs(dodgeY-Player.y) > 1 then
        Input[dodgeY > Player.y and "Up" or "Down"] = 2
    end
    if left then
        local distance = (left + right) / 2 - Player.x
        if math.abs(distance) > 1 then Input[distance > 0 and "Right" or "Left"] = 2 end
    end
end
function DefenseEnding()
    finish()
    if tier == 6 then return end
    assert(Player.hp == Player.maxhp and asgoreSpear.alpha == 1)
    assert(signChanges == ({0, 2, 11, 11, 14})[tier] and swept == (tier > 1))
    assert(sparkCount == ({2, 6, 12, 16, 20})[tier])
    tier, side, signChanges, swept = tier + 1, nil, 0, false
    State("ENEMYDIALOGUE")
end
