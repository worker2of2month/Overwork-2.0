-- The archived tracking trident and its two opposing fire streams share a
-- frame-based score between practice and the Six Roots battle.
local effects = require "TridentEffects"
local blue = require "bluesoul"
local flowerArt = "asgore_phase2/strikes/"
local seedFrames = {flowerArt.."seed0", flowerArt.."seed1", flowerArt.."seed2"}
require "GlobalAnimFunc"
require "AdditionalMath"

-- The first lap of phase 2.5's deck plays the duet's flipping trident slower;
-- a second lap repeats the same slams and flips at full pace.
local gentleProfile = { fire = 2.50, slams = 4, recovery = 78, tracking = 2.2, spacing = 6.5, soulSpeed = 5 }
local profiles = {
    { fire = 1.25, slams = 3, recovery = 100, tracking = 1.7, spacing = 8, soulSpeed = 3.5 },
    { fire = 2.15, slams = 4, recovery = 78,  tracking = 2.2, spacing = 7, soulSpeed = 4 },
    { fire = 2.50, slams = 4, recovery = 50,  tracking = 3.0, spacing = 6, soulSpeed = 5 },
    { fire = 2.78, slams = 5, recovery = 47,  tracking = 3.1, spacing = 5.7, soulSpeed = 5 },
    { fire = 3.05, slams = 6, recovery = 43,  tracking = 3.2, spacing = 5.4, soulSpeed = 5 }
}
local eyeFrames = {}
for _, name in ipairs({"normal_eyeflash1", "eyeflash1", "eyeflash3", "eyeflash3",
                       "normal_eyeflash3", "normal_eyeflash4", "normal_eyeflash5", "normal_eyeflash5"}) do
    eyeFrames[#eyeFrames + 1] = "asgore_phase1/attack/" .. name
end
eyeFrames[#eyeFrames + 1] = "empty"
-- In the duet the king casts between slams and the floor moves to the
-- ceiling or back: the floor before each slam, by the number of slams.
local floorsBySlams = {[3] = {[2] = "up", [3] = "down"}, [4] = {[2] = "up", [4] = "down"}}

local function start(profile, slams, phaseTwo, introductory, extraWarning, gentle)
    -- Keep room for a full jump between floor embers; speed up their travel
    -- independently of the bud's warning and the interval between pairs.
    local shotSpeed = phaseTwo and profile.fire * 1.40 or profile.fire
    local attack = {fireSpeed = shotSpeed}
    local previousColor, previousRotation = Player.sprite.color, Player.sprite.rotation
    local oldX, oldY, oldWidth, oldHeight = Arena.x, Arena.y, Arena.width, Arena.height
    if phaseTwo then
        -- Taller than the practice strip: with no parry the heart has to step
        -- aside under the trident, and a short hop over the floor fire must not
        -- reach Flowey's seeds along the ceiling. A full jump still can.
        Arena.MoveToAndResize(320, 80, 480, 86, true, true)
    else
        Arena.Resize(480, 70)
        Arena.MoveTo(Arena.x, Arena.y - 10, true, false)
    end
    blue.enableFakePlayer, blue.maxjump, blue.speed = true, 5, profile.soulSpeed
    blue.SetJump(0)
    local gravityActive, cleared, disarmed = phaseTwo, false, false
    local stage, tick, strikes, aimTicks = introductory and "aim" or "pickup", 0, 0, 0
    local nextPair, recoverAt, returnAt
    local floors = phaseTwo and not introductory and floorsBySlams[slams] or {}
    local castTicks, castAt, castFloor, glow = gentle and 48 or slams >= 4 and 30 or 36
    local slamming
    local balls = {}
    local leftX, rightX = -Arena.width / 2 - 48, Arena.width / 2 + 16
    local high = Arena.height / 2 - 8
    local lastBodyFrame, bud

    local silhouette
    if not phaseTwo then silhouette = CreateAsgoreSilhouette() end
    local spear = CreateProjectileAbs("asgore_phase1/attack/trident_horizontal", 320, 360, "Top")
    local weapon = spear.sprite
    spear.ppcollision = true
    weapon.Scale(0.9, 0.9)
    weapon.color32 = {255, 0, 0}
    weapon.alpha32, weapon.rotation = 0, 30
    if phaseTwo then
        blue.Initialize()
        blue.Dir("down")
        if introductory then weapon.alpha32, weapon.rotation = 255, 270 end
        if not introductory then
            bud = effects.create(flowerArt.."pod0", "Top")
            bud.MoveToAbs(Player.absx-Player.x + Arena.width/2-3, Player.absy-Player.y + high)
            bud.rotation = 90
        end
    else
        attack.whiteover = effects.create("bgwhite", "Top")
        attack.whiteover.alpha = 1
        HideAsgore()
    end

    local function armSpear(active)
        spear.SetVar("type", active and "red" or nil)
        if phaseTwo then spear.SetVar("danger", active and "trident" or nil) end
    end

    local function nextStrike()
        recoverAt, disarmed, aimTicks = nil, false, 0
        strikes = strikes + 1
        stage = strikes == slams and "return" or "aim"
        if stage == "aim" and floors[strikes + 1] then
            castFloor, castAt, stage = floors[strikes + 1], tick + 1, "cast"
        end
    end

    -- The king raises an open hand and the new floor glows; then gravity
    -- turns and slams the heart onto it. The fire keeps to the lower edge and
    -- the seeds to the upper one, so on the ceiling the seeds are hopped.
    local function cast()
        local age = tick - castAt
        if age == 0 then
            Encounter.Call("PhaseTwoCue", {"blueDrive"})
            Encounter.Call("PhaseTwoCue", {"open", castTicks / 60})
            lastBodyFrame = nil
            Audio.PlaySound("spawn", 0.40)
            glow = effects.create("px", "BelowPlayer")
            glow.Scale(Arena.width, 4)
            glow.color32 = {60, 110, 255}
            glow.MoveToAbs(Player.absx - Player.x, Player.absy - Player.y + (castFloor == "up" and 1 or -1) * (Arena.height / 2 - 2))
        end
        if spear.y <= 240 then spear.y = math.min(spear.y + math.max(1, 10 - profile.tracking * 3), 241) end
        glow.alpha = age < castTicks and 0.35 + 0.30 * math.abs(math.sin(age * 0.25)) or 1 - (age - castTicks) / 12
        if age == castTicks then
            blue.Dir(castFloor)
            blue.SetJump(-6)
            slamming = true
            Audio.PlaySound("switch", 0.45)
        end
        if age >= castTicks + 12 then
            glow.Remove()
            glow, stage = nil, "aim"
        end
    end

    local function fireball(x, y, direction)
        local p = CreateProjectile("hitbox_fire", x, y, "ArenaClipped")
        p.sprite.SetAnimation({"firebullet0", "firebullet1"}, 0.1)
        p.SetVar("type", 1)
        if phaseTwo then p.SetVar("danger", "fire") end
        balls[#balls + 1] = {p = p, dir = direction}
    end

    local function updateFire()
        nextPair = nextPair or tick + 16 * profile.spacing / profile.fire
        if bud then
            local left = nextPair - tick
            local pose = flowerArt .. (left > 12 and "pod0" or left > 5 and "pod1" or "pod2")
            if bud.spritename ~= pose then bud.Set(pose) end
        end
        -- On the first lap the bud holds its next pair while the king casts.
        if tick >= nextPair and not (gentle and stage == "cast") then
            fireball(leftX, -high, 1)
            if bud then
                -- Read the opening bud, then duck under the seed or jump the lower fire.
                local p = CreateProjectile(seedFrames[1], rightX, high, "ArenaClipped")
                p.sprite.SetAnimation(seedFrames, 0.1)
                p.ppcollision = true
                p.SetVar("danger", "root")
                balls[#balls+1] = {p=p, dir=-1, seed=true}
            else
                fireball(rightX, high, -1)
            end
            nextPair = nil
        end
        for i = #balls, 1, -1 do
            local ball = balls[i]
            local p = ball.p
            p.x = p.x + shotSpeed * ball.dir
            if ball.seed then
                local progress = (rightX-p.x)/Arena.width
                p.y = high - 8*math.sin(math.pi*progress)^2
            end
            if ball.dir * p.x >= (Arena.currentwidth + p.sprite.width) / 2 then
                p.Remove()
                table.remove(balls, i)
            end
        end
    end

    local function pickup()
        if tick == 1 then Audio.PlaySound("trident_pickup") end
        weapon.alpha32 = math.min(tick * 4, 255)
        if weapon.alpha32 == 255 then weapon.rotation = weapon.rotation - 5 end
        if weapon.rotation == 270 then stage = "aim" end
    end

    local function aim()
        local delta = math.ceil(spear.x - Player.x)
        local speed = profile.tracking
        local adjustment = 0
        -- A continuously moving target can keep the practice trident tracking.
        -- In the duet it locks its last position after a full second aloft.
        if not attack.eye and math.abs(delta) > 10 and (not phaseTwo or aimTicks < (introductory and 36 or 60)) then
            adjustment = -math.sign(delta) * (speed + math.abs(delta) * 0.1)
        end
        if spear.y <= 240 then
            spear.y = math.min(spear.y + math.max(1, 10 - speed * 3), 241)
        else
            spear.x = spear.x + adjustment
            if silhouette then silhouette.x = silhouette.x + adjustment end
            spear.y = math.min(spear.y + speed, 300)
            if spear.y == 300 then aimTicks = aimTicks + 1 end
        end
        if adjustment ~= 0 or spear.y ~= 300 then return end
        if not attack.eye then
            Audio.PlaySound("eyeflash")
            local eye = effects.create("asgore_phase1/attack/normal_eyeflash1", "Top")
            eye.SetAnchor(0.5, 0)
            local period = math.max(0.030, 0.15 - 0.04 * speed)
            if phaseTwo then
                period = (introductory and 0.10 or 0.075) + extraWarning / 8
                eye.MoveToAbs(spear.absx, spear.absy - 72)
            else
                eye.MoveToAbs(silhouette.absx + 13, silhouette.absy + 40)
            end
            eye.SetAnimation(eyeFrames, period)
            attack.eye = eye
        elseif attack.eye.currentframe == 9 then
            attack.eye.Remove()
            attack.eye = nil
            Audio.PlaySound("spearswing")
            Misc.ShakeScreen(40, 5, true)
            stage = "strike"
        end
    end

    -- There is no parry: the heart has to be out from under the point.
    local function strike()
        if not recoverAt then armSpear(not disarmed) end
        -- The point lands on the floor of either strip: 90 px above the box's bottom edge.
        local impactY, previousY = Arena.y + 90, spear.y
        spear.y = math.max(previousY - (phaseTwo and 15 or 10), impactY)
        if previousY > impactY and spear.y == impactY then
            Audio.PlaySound("hammerhit")
            if not gravityActive then
                blue.Initialize()
                blue.Dir("down")
                gravityActive = true
            end
        end
        -- The tutorial's trident stays armed about as long as a hit's recovery.
        recoverAt = recoverAt or tick + (introductory and 26 or profile.recovery)
        if tick >= recoverAt then
            armSpear(false)
            nextStrike()
        end
    end

    local function withdraw()
        weapon.rotation = math.min(weapon.rotation + 2, 30)
        spear.y = math.min(spear.y + 5, 240)
        spear.x = math.abs(spear.x) >= 11 and spear.x - math.sign(spear.x) * 10 or 0
        if silhouette then silhouette.x = spear.x end
        if spear.x == 0 then returnAt = returnAt or tick + 30 end
        return returnAt and tick >= returnAt
    end

    -- Drive frames 0–16 raise the shaft, 17–52 drive the point down, and
    -- 53–79 return it to the original grip. Follow the weapon.
    local function poseKing()
        local frame
        if stage == "pickup" then
            frame = math.min(8, math.floor(tick/8))
        elseif stage == "aim" then
            frame = attack.eye and 8 + attack.eye.currentframe or 8
        elseif stage == "cast" then
            return
        elseif stage == "strike" then
            if recoverAt and tick >= recoverAt-20 then
                frame = 53 + math.floor(26*(tick-recoverAt+20)/20)
            else
                local travel = (300-spear.y)/(300-(Arena.y+90))
                frame = 16 + math.floor(36*math.max(0, math.min(1,travel)))
            end
        else
            frame = 79
        end
        if frame ~= lastBodyFrame then
            Encounter.Call("PhaseTwoCue", {"blueDrive", frame})
            lastBodyFrame = frame
        end
    end

    function attack.update()
        tick = tick + 1
        if not introductory then updateFire() end
        local done
        if stage == "pickup" then pickup()
        elseif stage == "aim" then aim()
        elseif stage == "cast" then cast()
        elseif stage == "strike" then strike()
        else done = withdraw() end
        if gravityActive then blue.Update() end
        -- The slammed heart lands about ten frames after gravity turns.
        if slamming and blue.CheckIfGrounded() then
            slamming = false
            Audio.PlaySound("hammerhit", 0.30)
            Misc.ShakeScreen(10, 3, true)
        end
        if phaseTwo then poseKing() end
        if attack.whiteover then attack.whiteover.alpha = math.max(attack.whiteover.alpha - 0.045, 0) end
        return done
    end

    function attack.disperse()
        for _, ball in ipairs(balls) do
            if ball.p.isactive then ball.p.Remove() end
        end
        balls = {}
        if spear.isactive then
            armSpear(false)
            disarmed = true
        end
    end

    function attack.scorch(x, y, radius)
        for i = #balls, 1, -1 do
            local ball = balls[i]
            if ball.seed and (ball.p.x-x)^2 + (ball.p.y-y)^2 <= radius^2 then
                ball.p.Remove()
                table.remove(balls, i)
            end
        end
    end

    function attack.clear()
        if cleared then return end
        cleared = true
        attack.disperse()
        if spear.isactive then spear.Remove() end
        if silhouette and silhouette.isactive then silhouette.Remove() end
        effects.clear()
        blue.Dir("down")
        Player.sprite.color, Player.sprite.rotation = previousColor, previousRotation
        Player.SetControlOverride(false)
        if phaseTwo then
            Encounter.Call("PhaseTwoCue", {"blueDrive"})
            Misc.StopShake()
            -- On revival the engine has already requested the action-menu box.
            if Arena.width == 480 and Arena.height == 86 then
                -- Leave at the same height in the strip as the old 70 px one would.
                Player.MoveTo(Player.x, Player.y * 27 / 35, true)
                Arena.MoveToAndResize(oldX, oldY, oldWidth, oldHeight, true, true)
            end
        end
    end
    Encounter.clearTridentEffects = attack.clear
    return attack
end

local blueTrident = {}
function blueTrident.startPractice()
    local profile = profiles[Encounter.attackTier or 5]
    return start(profile, profile.slams, false)
end
function blueTrident.startPhaseTwo(reprise, introductory, extraWarning, gentle)
    if introductory then return start(profiles[3], 1, true, true, extraWarning or 0) end
    -- A longer eye flash too: 0.095 s a frame instead of 0.075.
    if gentle then return start(gentleProfile, reprise and 4 or 3, true, false, (extraWarning or 0) + 0.16, true) end
    return start(profiles[reprise and 5 or 3], reprise and 4 or 3, true, false, extraWarning or 0)
end
return blueTrident
