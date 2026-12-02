-- Observe the actual wave sprites as the player baits consecutive strikes to opposite sides.
local body, spear, mask, weapon
local createSprite, createBullet = CreateSprite, CreateProjectileAbs
function CreateSprite(name, ...)
    local obj = createSprite(name, ...)
    if name == "asgore_phase1/attack/silhouette" then body = obj end
    if name == "asgore_phase1/attack/trident_horizontal" then weapon = obj end
    return obj
end
function CreateProjectileAbs(name, x, y, layer)
    local obj = createBullet(name, x, y, layer)
    if name == "asgore_phase1/attack/asgore_spear" then spear = obj
    elseif name == "asgore_phase1/attack/tridentswing" then mask = obj end
    return obj
end
Encounter = {Call = function(name) assert(name == "HideAsgore") end}
dofile(UTPRModRoot .. "/Lua/Waves/ASGORE_phase1_tridentswing_2.lua")
-- Heart positions on either side of the teeth during the initial 30-degree wind-up.
local startX, startY = Player.absx, Player.absy
Player.MoveToAbs(spear.absx + 117.25, spear.absy + 34.25, true)
assert(not spear.isColliding(), "heart in the gap between the teeth took a hit")
Player.MoveToAbs(spear.absx + 143.75, spear.absy + 113.75, true)
assert(spear.isColliding(), "outer tooth missed the heart")
Player.MoveToAbs(startX, startY, true)
local advance = Update
local left, right, flashes = false, false, 0
local lastFlash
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
    advance()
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
    assert(spear.sprite.alpha32 == 0 and math.abs(weapon.absx - spear.absx) < .001
        and math.abs(weapon.absy - spear.absy) < .001, "visible spear detached from the collision mask")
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
    assert(impacts == 4 and not impactFrame, "all four impacts must finish their camera shake")
    assert(math.abs(body.absx-320)<.001,"body did not return to center")
    finish()
    assert(not body.isactive and not weapon.isactive, "attack sprites survived the wave")
    print("red spear, eye and moving body verified in both directions")
end
