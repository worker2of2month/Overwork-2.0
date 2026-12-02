-- Observe the actual wave sprites as the player baits consecutive strikes to opposite sides.
local body, spear, mask
local createSprite, createBullet = CreateSprite, CreateProjectileAbs
function CreateSprite(name, ...)
    local obj = createSprite(name, ...)
    if name == "asgore_phase1/attack/silhouette" then body = obj end
    return obj
end
function CreateProjectileAbs(name, x, y, layer)
    local obj = createBullet(name, x, y, layer)
    if name == "asgore_phase1/attack/trident_horizontal" then spear = obj
    elseif name == "asgore_phase1/attack/tridentswing" then mask = obj end
    return obj
end
Encounter = {Call = function(name) assert(name == "HideAsgore") end}
dofile(UTPRModRoot .. "/Lua/Waves/ASGORE_phase1_tridentswing_2.lua")
local weapon = spear.sprite
local function checkOutline()
    local startX, startY = Player.absx, Player.absy
    local a = math.rad(weapon.rotation)
    -- Place the 8x8 soul hitbox at pixel centres in the displayed PNG.
    local function probe(x, y, expected)
        local dx = (x + 0.5 - weapon.width / 2) * weapon.xscale
        local dy = (weapon.height / 2 - y - 0.5) * weapon.yscale
        Player.MoveToAbs(spear.absx + dx*math.cos(a) - dy*math.sin(a),
                         spear.absy + dx*math.sin(a) + dy*math.cos(a), true)
        assert(spear.isColliding() == expected, "wrong trident contact at "..x..","..y.." facing "..weapon.rotation)
    end
    probe(340, 4, true)    -- flared base of either outer tooth
    probe(340, 89, true)
    probe(448, 22, false)  -- empty space beyond the two shorter tips
    probe(448, 71, false)
    probe(400, 28, true)
    probe(400, 46, true)
    probe(400, 64, true)
    probe(120, 46, true)  -- shaft
    probe(120, 29, false)
    if weapon.rotation == 270 then
        probe(400, 37, false)
        probe(400, 56, false)
    end
    Player.MoveToAbs(startX, startY, true)
end
assert(spear.ppcollision and not spear.GetVar("type"))
checkOutline()
local advance = Update
local left, right, flashes = false, false, 0
local lastFlash, wasArmed, armedStrikes = nil, false, 0
local shake = Misc.ShakeScreen
local impactFrame, impacts, sawShift = nil, 0, false
function Misc.ShakeScreen(frames, amplitude, fade)
    assert(frames == 40 and amplitude == 5 and fade and not impactFrame)
    shake(frames, amplitude, fade)
    impactFrame, impacts, sawShift = Time.frameCount, impacts+1, false
end
function Update()
    Player.hp = Player.maxhp
    Player.MoveTo(flashes % 2 == 0 and -100 or 100, Player.y, true)
    local previousY = spear.y
    advance()
    local armed = spear.GetVar("type") == "red"
    if armed then
        assert(weapon.alpha32 == 255 and weapon.rotation == 270 and spear.y <= previousY,
               "spear armed during wind-up or withdrawal")
        if not wasArmed then
            assert(spear.y < previousY and not (eyeflash and eyeflash.isactive))
            checkOutline()
            armedStrikes = armedStrikes + 1
        end
    end
    wasArmed = armed
    if impactFrame then
        -- The coroutine samples immediately and then once after each subsequent Update.
        local age = math.max(0, Time.frameCount-impactFrame-1)
        local limit = math.max(0, 5*(1-age/40))
        local shift = math.max(math.abs(Misc.cameraX),math.abs(Misc.cameraY))
        assert(shift <= limit+.0001, "impact shake exceeded its envelope")
        sawShift = sawShift or shift>.001
        if age == 40 then
            assert(sawShift and shift<.0001, "camera did not shake and settle after the strike")
            impactFrame = nil
        end
    end
    assert(body and spear and mask and weapon)
    assert(math.abs(body.absx - spear.absx) < .001 and math.abs(body.absy - mask.absy - 7) < .001, "body detached")
    local c = weapon.color32
    assert(c[1] == 255 and c[2] == 0 and c[3] == 0, "spear not red")
    left = left or body.absx < 250
    right = right or body.absx > 390
    if eyeflash and eyeflash.isactive and eyeflash ~= lastFlash then
        lastFlash = eyeflash
        assert(math.abs(eyeflash.absx-body.absx-13)<.001, "eye detached")
        flashes = flashes + 1
    end
end
local finish = EndingWave
function EndingWave()
    assert(right and left and flashes >= 2, "tracking did not reach both sides")
    assert(impacts == 6 and armedStrikes == impacts and not impactFrame and not wasArmed)
    assert(math.abs(body.absx-320)<.001,"body did not return to center")
    finish()
    assert(not body.isactive and not spear.isactive, "attack sprites survived the wave")
    print("red spear, eye and moving body verified in both directions")
end
