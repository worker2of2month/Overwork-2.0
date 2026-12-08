-- The blue SOUL as phase two plays it, driven straight through its libraries.
--
-- The tutorial's iris duet raises the introductory trident (BlueTrident's
-- startPhaseTwo with the arguments moves.blueTrident(true) passes there): one
-- slam. There is no parry: the blade never turns cyan, Z under it changes
-- nothing, and stepping out from under it once the king's eye flashes avoids
-- the blow. Everything else blue is the platformer (BlueVines over
-- BluePlatforms): the iris's first vines, the scythes and canopy duets and
-- the medley's climb. The last case plays its rules on a small choreography
-- of its own, with the pieces those scripts use: drifting vines, Flowey's
-- roots, the trident on the takeoff column, lifts rising out of the floor,
-- warning flags, the cast that turns gravity and a belt of hanging vines.
-- Every case ends with both cleanups, after the attack and in the middle of
-- it, and each must remove every piece and give the heart back its colour,
-- the box and normal movement. Hits use the native collision pass.
Encounter={Call=function() end}
local makeAbs, makeRelative, makeSprite, sound = CreateProjectileAbs, CreateProjectile, CreateSprite, Audio.PlaySound
local art = "asgore_phase2/strikes/"
local cases = {"still", "dodge", "interrupt", "vines"}
local trial = 0
local made = {}
local attack, spear, volley, blade, roots, flag
local frame, flashes, flashAt, deflections, impacts, touched, slamTouched
local tint, turn, restoreAt, restoredX, away

-- Everything the attack under test creates, to check that its cleanup removes it.
function CreateProjectileAbs(name, ...)
    local p = makeAbs(name, ...)
    made[#made+1] = {piece = p, name = name}
    if name == "asgore_phase1/attack/trident_horizontal" then spear = p end
    return p
end
function CreateProjectile(name, ...)
    local p = makeRelative(name, ...)
    made[#made+1] = {piece = p, name = name}
    if name == art.."planted" then blade = p end
    if name == art.."briar0" then roots[#roots+1] = p end
    if name:find(art.."seed", 1, true) then volley = true end
    return p
end
function CreateSprite(name, ...)
    local s = makeSprite(name, ...)
    made[#made+1] = {piece = s, name = name}
    if name:find(art.."pod", 1, true) then volley = true end
    if name == "warning/warning_exclamation" then flag = s end
    return s
end
function Audio.PlaySound(name, ...)
    if name == "dang" then deflections = deflections + 1 end
    if name == "eyeflash" then flashes, flashAt = flashes + 1, frame end
    -- Only the trident's own slam into the floor; the platformer shares the sound.
    if name == "hammerhit" and spear and spear.isactive and spear.y < 200 then impacts = impacts + 1 end
    return sound(name, ...)
end
-- Count every frame of contact, even while the heart is invulnerable, so a
-- blow is seen whether or not an earlier hit is still blinking.
function OnHit(p)
    local kind = p.GetVar("danger")
    if not kind then return end
    touched[kind] = (touched[kind] or 0) + 1
    if kind == "trident" then slamTouched = true end
    if not Player.isHurting then Player.Hurt(kind == "trident" and 16 or 6, 0.85, false, true) end
end

local trident = require "BlueTrident"
local K = require("BluePlatforms").K
local P, vine, lift, hanging, stage, at, landX, vineX, rise, hopRise, takeoffX, low
local liftY, carrying, holdAt, topY

local function blue()
    local ink = Player.sprite.color32
    return ink[1] == 0 and ink[2] == 0 and ink[3] == 255
end
-- Where the heart's centre rests on a vine: on its top while the floor is
-- the bottom, under it while the floor is the ceiling.
local function restOn(p) return p.y + (p.hang and -1 or 1) * (K.thick / 2 + K.half) end
local function near(a, b) return math.abs(a - b) < 0.01 end
local function go(next) stage, at = next, 0 end
local function bladeIsNotCyan(p)
    if not (p and p.isactive) then return end
    local ink = p.sprite.color32
    assert(not (ink[3] > ink[1] and ink[1] < 180), "the blade turned cyan as if it could be parried")
end

local function begin()
    trial = trial + 1
    frame, flashes, flashAt, deflections, impacts, touched, slamTouched = 0, 0, nil, 0, 0, {}, false
    made, roots, volley, spear, blade, flag = {}, {}, false, nil, nil, nil
    restoreAt, away = nil, nil
    Player.hp = 99
    Player.MoveTo(0, 0, true)
    tint, turn = Player.sprite.color32, Player.sprite.rotation
    if cases[trial] == "vines" then
        -- A slow vine under the heart, as the blue strips start.
        attack = require("BlueVines").start{tempo = 0.85, length = 60, script = function(p)
            vine = p.platform{x = 0, y = -18, w = 72, speed = 24}
        end}
        P = attack.P
        go("land")
    else
        -- The tutorial's call: no second lap, introductory, no taunt, not gentle.
        attack = trident.startPhaseTwo(false, true, 0, false)
    end
    assert(blue(), "the heart did not turn blue")
end

-- Both cleanups, then the heart and the box must be as they were.
local function finish()
    attack.clear()
    attack.clear()
    for _, m in ipairs(made) do
        assert(not m.piece.isactive, ("%s left %s behind"):format(cases[trial], m.name))
    end
    assert(Arena.width == 276 and Arena.height == 144, "the home box did not come back")
    local ink = Player.sprite.color32
    for i = 1, 3 do assert(ink[i] == tint[i], "the heart kept its blue tint") end
    assert(Player.sprite.rotation == turn, "the heart stayed turned over")
    restoreAt, restoredX = Time.frameCount, Player.x
    away = Player.x > 0 and "Left" or "Right"
end

local function playTrident(kind)
    bladeIsNotCyan(spear)
    if flashAt then
        if kind == "still" and frame - flashAt == 8 then rawset(Input, "Confirm", 1) end
        -- Step out from under the point while the eye flashes, towards the roomier side.
        if kind == "dodge" and frame - flashAt < 26 then
            away = away or (Player.x > 0 and "Left" or "Right")
            rawset(Input, away, 2)
        end
    end
    local done = attack.update()
    -- Cut the attack off as the eye flashes, before the blade comes down.
    if kind == "interrupt" and flashes > 0 then done = true end
    if not done then return end
    assert(deflections == 0, "the trident was deflected")
    assert(not volley, "Flowey's bud or seeds joined the tutorial's strike")
    if kind == "still" then
        assert(flashes == 1 and impacts == 1 and slamTouched, "Z under the blade parried or avoided the blow")
    elseif kind == "dodge" then
        assert(flashes == 1 and impacts == 1 and not slamTouched, "stepping out from under the blade did not avoid it")
        assert(frame >= 120 and frame <= 240, "the tutorial's strike runs too long or too short")
    end
    finish()
end

-- The platformer, one rule at a time. Positions are relative to the box
-- centre; the heart's resting heights come from the library's own sizes.
local function playVines()
    at = at + 1
    bladeIsNotCyan(blade)
    local floor, ceiling = -Arena.height / 2 + K.half, Arena.height / 2 - K.half
    if stage == "jump" then
        rawset(Input, "Up", 2)
    elseif stage == "hop" and at == 6 then
        rawset(Input, "Up", 1)
    elseif stage == "strike" then
        if at == 1 then P.strike{lead = 0.5, wait = 3} end
        if at == 10 then rawset(Input, "Up", 1) end
        if at > 10 and at <= 40 then rawset(Input, "Right", 2) end
    elseif stage == "stand" then
        -- Armed while the heart stands still: it never takes off.
        if at == 1 then P.strike{lead = 0.4, wait = 0.3} end
        -- Z while the point hangs over the heart changes nothing here either.
        if at == 30 then rawset(Input, "Confirm", 1) end
    elseif stage == "roots" and at == 1 then
        P.deadlyFloor(true, 0.6)
    elseif stage == "lift" then
        -- A lift rises out of the roots under the heart, which jumps onto it
        -- once it is in the strip.
        if at == 1 then lift = P.platform{x = Player.x, y = -50, w = 54, vy = 46} end
        -- A full jump: Up stays held until the lift has the heart.
        if lift.y > -30 and not liftY then liftY = lift.y end
        if liftY and not carrying then rawset(Input, "Up", 2) end
    elseif stage == "flip" and at == 1 then
        P.deadlyFloor(false)
        assert(Player.sprite.rotation == 0)
        -- A hanging vine over the heart; then the king casts and gravity turns.
        hanging = P.platform{x = Player.x, y = 18, w = 72, hang = true}
        P.flip("up", 0.4)
    elseif stage == "belt" and at == 1 then
        -- The hanging vine moves along like the canopy's belt.
        hanging.speed = -40
        landX, vineX = Player.x, hanging.x
    elseif stage == "ceilingJump" then
        if at >= 4 and at < 14 then rawset(Input, "Up", 2) end
        if at >= 15 then rawset(Input, "Down", 2) end
    elseif stage == "ceiling" then
        rawset(Input, "Right", 2)
    end
    attack.update()

    if stage == "land" then
        -- The heart drops from the box's middle onto the vine and stays on it.
        assert(Player.y > restOn(vine) - 0.01, "the heart fell through the vine")
        if near(Player.y, restOn(vine)) then landX, vineX = Player.x, vine.x; go("ride") end
        assert(at < 60, "the heart never landed on the vine")
    elseif stage == "ride" then
        assert(near(Player.y, restOn(vine)), "the heart slipped off the vine it rode")
        assert(near(Player.x - landX, vine.x - vineX), "the heart did not ride along with its vine")
        if at == 30 then
            assert(vine.x - vineX > 5, "the vine never moved")
            rise = 0
            go("jump")
        end
    elseif stage == "jump" then
        rise = math.max(rise, Player.y - restOn(vine))
        -- Up stays held after landing: only a fresh press jumps again.
        if at == 75 then
            -- A full jump from a lower vine reaches past the upper lane, 18 px higher.
            assert(rise - K.half > 18 + K.thick / 2, "a held jump does not clear the upper lane")
            assert(near(Player.y, restOn(vine)), "holding Up kept the heart jumping or it missed its vine")
            hopRise = 0
            go("hop")
        end
    elseif stage == "hop" then
        hopRise = math.max(hopRise, Player.y - restOn(vine))
        if at == 60 then
            assert(near(Player.y, restOn(vine)), "the heart did not come back to its vine after a hop")
            assert(hopRise > 1 and hopRise < rise / 2, "letting go of Up early did not cut the jump short")
            go("strike")
        end
    elseif stage == "strike" then
        -- The trident locks on the column the heart takes off from and drives
        -- down there, behind a heart that has moved on.
        if at == 10 then takeoffX = Player.x end
        if blade and blade.isactive then
            assert(math.abs(blade.x - takeoffX) < 0.01, "the trident did not strike the column the heart left")
        end
        if blade and not blade.isactive then
            assert(not touched.trident, "the trident hit a heart that left its column")
            assert(near(Player.y, floor), "the heart did not come down on the floor")
            blade = nil
            go("stand")
        end
        assert(at < 240, "the trident never struck")
    elseif stage == "stand" then
        -- A heart that never jumps is struck where it stands.
        if blade and blade.isactive then
            assert(math.abs(blade.x - Player.x) < 0.01, "the trident did not strike where the heart stood")
        end
        if blade and not blade.isactive then
            assert(touched.trident, "a strike where the heart stood missed it")
            blade = nil
            go("roots")
        end
        assert(at < 240, "the trident never struck a heart that stood still")
    elseif stage == "roots" then
        -- Flowey's roots warn before they line the floor, then hurt.
        assert(#roots > 0, "no roots grew on the floor")
        if at <= 20 then assert(not touched.root, "the roots hurt before their warning ended") end
        if touched.root then liftY, carrying, holdAt, topY = nil, false, nil, nil; go("lift") end
        assert(at < 60, "Flowey's roots never hurt the heart on the floor")
    elseif stage == "lift" then
        -- The lift comes up from beyond the floor's edge, so it must not be
        -- dropped as a vine dragged out of the strip; it catches the heart
        -- coming down from its jump and carries it up past where a jump from
        -- the floor reaches. Then Flowey's flag warns over it as it sinks,
        -- and the heart rides it down.
        carrying = carrying or (liftY and near(Player.y, restOn(lift)))
        if carrying then
            assert(near(Player.y, restOn(lift)), "the heart did not stay on its lift")
            if lift.vy > 0 and lift.y >= 2 then
                assert(Player.y > floor + rise, "the lift did not carry the heart above a jump's reach")
                lift.vy, holdAt = 0, at
            end
            if holdAt and at == holdAt + 10 then
                P.flag(lift, 0.4)
                lift.vy, topY = -46, Player.y
            end
            if topY then
                -- The flag hangs above the lift (away from the floor) while it lasts.
                if at == holdAt + 11 then
                    assert(flag and flag.isactive, "no warning flag over the sinking lift")
                    local fy = flag.absy - (Player.absy - Player.y)
                    assert(math.abs(flag.absx - (Player.absx - Player.x) - lift.x) < 0.01 and fy > lift.y,
                           "the warning flag is not over its lift")
                end
                if at == holdAt + 50 then
                    assert(not flag.isactive, "the warning flag outstayed its time")
                    assert(Player.y < topY - 10, "the heart did not ride the lift down")
                    lift.vy = 0
                    go("flip")
                end
            end
        end
        assert(at < 200, "the heart never rode the lift")
    elseif stage == "flip" then
        for _, r in ipairs(roots) do assert(not r.isactive, "the roots stayed after the floor was made safe") end
        -- Gravity turns towards the ceiling; the hanging vine catches the heart
        -- on its underside, though the upright lift below would not.
        if Player.sprite.rotation == 180 then
            assert(Player.y < restOn(hanging) + 0.01, "the heart went through the hanging vine")
            if near(Player.y, restOn(hanging)) then go("belt") end
        end
        assert(at < 90, "the cast never put the heart under the hanging vine")
    elseif stage == "belt" then
        -- Under the ceiling the moving vine carries the heart along with it.
        assert(near(Player.y, restOn(hanging)), "the heart fell off the moving hanging vine")
        assert(near(Player.x - landX, hanging.x - vineX), "the belt did not carry the heart")
        if at == 30 then
            assert(vineX - hanging.x > 5, "the belt never moved")
            hanging.speed = 0
            go("ceilingJump")
        end
    elseif stage == "ceilingJump" then
        -- On the ceiling Up is the way to the floor and does nothing; Down jumps.
        if at < 15 then assert(near(Player.y, restOn(hanging)), "Up moved the heart off the ceiling vine") end
        low = math.min(low or Player.y, Player.y)
        if at == 75 then
            assert(restOn(hanging) - low > 18, "Down did not jump away from the ceiling")
            assert(near(Player.y, restOn(hanging)), "the heart did not come back under its vine")
            go("ceiling")
        end
    elseif stage == "ceiling" then
        -- Off the end of the vine the heart falls upwards and stands on the ceiling.
        if near(Player.y, ceiling) then return finish() end
        assert(at < 90, "the heart never came to rest on the ceiling")
    end
end

Arena.MoveToAndResize(320, 80, 276, 144, true, true)
Player.SetMaxHPShift(99, 0, true, true, false)
begin()

function Update()
    for _, key in ipairs({"Confirm", "Left", "Right", "Up", "Down"}) do rawset(Input, key, 0) end
    if restoreAt then
        -- Normal movement is back: the arrows move the heart again.
        rawset(Input, away, 2)
        if Time.frameCount - restoreAt < 3 then return end
        assert(away == "Right" and Player.x > restoredX or away == "Left" and Player.x < restoredX,
               "native movement was still locked after " .. cases[trial])
        if trial == #cases then
            print("verified the tutorial's blue trident without a parry, dodges, the vine platformer and both cleanups")
            EndWave()
        else begin() end
        return
    end
    frame = frame + 1
    if cases[trial] == "vines" then playVines() else playTrident(cases[trial]) end
end
