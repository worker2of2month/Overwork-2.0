local dealDamage = require "AsgoreDamage"
local effects = require "TridentEffects"
local previousColor, previousRotation = Player.sprite.color, Player.sprite.rotation
effects.restorePlayer = function()
    Player.sprite.color = previousColor
    Player.sprite.rotation = previousRotation
end


---------------------------------------
--          Setup                    --
---------------------------------------

require "GlobalAnimFunc"
require "AdditionalMath"

local blue = require "bluesoul"
blue.enableFakePlayer = true
blue.maxjump = 5
blue.Initialize() 
blue.Dir("down")

Arena.Resize(480,70)
Arena.MoveTo(Arena.x, Arena.y -10, true, false)

--переменные
local elapsedTime = 0 -- время с начала волны. Надо бы в глобальные функции вынести
local attackStage = 1 -- (*)

local currentAttackNum = 0
local tempPLYx = nil
local eyeflashStatus = false
-- от сложности

local profiles = {
    { fire = 1.25, slams = 3, recovery = 100, tracking = 1.7, spacing = 8, soulSpeed = 3.5 },
    { fire = 2.15, slams = 4, recovery = 78,  tracking = 2.2, spacing = 7, soulSpeed = 4 },
    { fire = 2.50, slams = 4, recovery = 50,  tracking = 3.0, spacing = 6, soulSpeed = 5 },
    { fire = 2.78, slams = 5, recovery = 47,  tracking = 3.1, spacing = 5.7, soulSpeed = 5 },
    { fire = 3.05, slams = 6, recovery = 43,  tracking = 3.2, spacing = 5.4, soulSpeed = 5 }
}
local profile = profiles[Encounter.attackTier or 5]
fireballsSpeed, amountOfAttacks = profile.fire, profile.slams
delayAfterHit, speedMultiplier = profile.recovery, profile.tracking
amountOfSpaceBetween = profile.spacing
blue.speed = profile.soulSpeed

--константы
local fireballsMaxAmount = 30 -- 480 (размер арены) \ 16 (16x16 - спрайт файерболла); по 15 с каждой стороны
--таблички
local fireballs = {}
--эммиторы (штука для спавна fireballs)
local emitters = {}

function EmitterConfig() -- firewall_number - номер волны огня 

    local emitter_r = {}
    local emitter_l = {}

    emitter_r.init_y = Arena.height / 2 - 8
    emitter_r.init_x = Arena.width / 2 + 16
    emitter_r.index = #emitters + 1

    emitter_l.init_y = -Arena.height / 2 +8
    emitter_l.init_x = -Arena.width / 2 - 48
    emitter_l.index = #emitters

    table.insert(emitters, emitter_l)
    table.insert(emitters, emitter_r)
end

EmitterConfig() 

--остальное
Encounter["wavetimer"] = math.huge

local Asgore = CreateAsgoreSilhouette()

local Trident = CreateProjectileAbs("asgore_phase1/attack/asgore_spear", 320, 360, "Top")
Trident.SetVar("type", "red")
Trident.sprite.Scale(0.9, 0.9)
Trident.sprite.alpha32 = 0
Trident.ppcollision = true

-- The projectile keeps its original collision mask while the mod supplies its artwork.
local weapon = effects.create("asgore_phase1/attack/trident_horizontal", "Top")
local weaponScale = Trident.sprite.width * Trident.sprite.xscale / weapon.width
weapon.Scale(weaponScale, weaponScale)
weapon.SetParent(Trident.sprite)
weapon.SetAnchor(0.5, 0.5)
weapon.MoveTo(0, 0)
weapon.color32 = {255, 0, 0}
weapon.alpha32 = 0
Trident.sprite.rotation = 30

whiteover = effects.create("bgwhite", "Top")
whiteover.alpha = 1 



HideAsgore()

-----------------------------------------
--          Attack Stages              --
-----------------------------------------

function AsgoreStartingAnimationFunc()
    if elapsedTime == 1 then Audio.PlaySound("trident_pickup") end
    weapon.alpha32 = math.min(elapsedTime * 4, 255)
    Trident.sprite.rotation = Trident.sprite.rotation - 5 * (weapon.alpha32 == 255 and 1 or 0)

    attackStage = Trident.sprite.rotation == 270 and 2 or attackStage
    --tempPLYx, attackStage = (Trident.sprite.rotation == 270) and Player.x or tempPLYx, (Trident.sprite.rotation == 270) and 2 or attackStage
end

function AttackStagePreparing()
    tempPLYx = tempPLYx or Player.x

    local absoluteError = math.ceil(Trident.x - Player.x) -- вычисление абсолютной (вроде) погрешности
    local adjustment = (math.abs(absoluteError) > 10) and eyeflashStatus == false and -math.sign(absoluteError) * (1 * speedMultiplier + math.abs(absoluteError) * 0.1) or 0


    if Trident.y <= 240 then
        Trident.y = math.min(Trident.y + math.max(1, 10 - speedMultiplier * 3), 241)
    else
        Trident.x = Trident.x + adjustment
        Asgore.x = Asgore.x + adjustment

        Trident.y = math.min(Trident.y + 1 * speedMultiplier, 300)
    end

    --attackStage = (adjustment == 0 and Trident.y == 300) and 3 or attackStage
    if adjustment == 0 and Trident.y == 300 then
        if eyeflashStatus == false then
            Audio.PlaySound("eyeflash")
            eyeflash = effects.create("asgore_phase1/attack/normal_eyeflash1", "Top")
            eyeflash.SetAnchor(0.5, 0)
            eyeflash.Scale(1, 1)
            eyeflash.MoveToAbs(Asgore.absx + 13, Asgore.absy + 40)
            eyeflash.SetAnimation({"asgore_phase1/attack/normal_eyeflash1", "asgore_phase1/attack/eyeflash1", "asgore_phase1/attack/eyeflash3", "asgore_phase1/attack/eyeflash3","asgore_phase1/attack/normal_eyeflash3", "asgore_phase1/attack/normal_eyeflash4", "asgore_phase1/attack/normal_eyeflash5", "asgore_phase1/attack/normal_eyeflash5", "empty"}, math.max(0.030, 0.15 - 0.04 * speedMultiplier))
            eyeflashStatus = true
        else
            if eyeflash.currentframe == 9 then
                eyeflash.Remove()
                Audio.PlaySound("spearswing")
                attackStage = 3
                Misc.ShakeScreen(40, 5, true)
            end
        end
    end
end

function AttackStageHitting()
    local impactY = Arena.y + Arena.height + 20
    local previousY = Trident.y
    Trident.y = math.max(previousY - 10, impactY)
    if previousY > impactY and Trident.y == impactY then
        Audio.PlaySound("hammerhit")
    end

    WaitVar = WaitVar or elapsedTime + delayAfterHit

    if elapsedTime - WaitVar >= 0 then
        attackStage = 2
        eyeflashStatus = false
        tempPLYx = nil
        WaitVar = nil
        currentAttackNum = currentAttackNum + 1

        if currentAttackNum == amountOfAttacks then
            attackStage = 4
        end
    end
end

function AsgoreEndingAnimationFunc()

    Trident.sprite.rotation = math.min(Trident.sprite.rotation + 2, 30)
    Trident.y = math.min(Trident.y + 5 , 240)

    Trident.x = (math.abs(Trident.x) >= 11) and Trident.x - math.sign(Trident.x) * 10 or 0
    Asgore.x = Trident.x

    WaitVar = (Trident.x == 0) and (WaitVar or elapsedTime + 30) or WaitVar
    if Trident.x == 0 and elapsedTime - WaitVar >= 0 then
        EndWave()
    end
end

local attackStages = { -- (*)
    AsgoreStartingAnimationFunc, -- 1 (пропускается после первого раза)
    AttackStagePreparing,         -- 2
    AttackStageHitting,           -- 3
    AsgoreEndingAnimationFunc    -- 4
}

-----------------------------------------
--    Funcs related to fire            --
-----------------------------------------

function CreateFireball(emitter)
    local fireball = CreateProjectile("hitbox_fire", emitter.init_x, emitter.init_y, "ArenaClipped")
    fireball.sprite.SetAnimation({"firebullet0", "firebullet1"}, 0.1)

    fireball.SetVar("timeFromFireballSpawn", 0)
    fireball.SetVar("direction", math.sign(emitter.init_x))
    fireball.SetVar("type", 1)

    table.insert(fireballs, fireball)
end

function UpdateFireball(fireball)
    local timeFromFireballSpawn = fireball.GetVar("timeFromFireballSpawn") + 1
    fireball.SetVar("timeFromFireballSpawn", timeFromFireballSpawn)

    local direction = fireball.GetVar("direction")

    fireball.x = fireball.x - fireballsSpeed * direction
end

----------------------------------------
--          Update funcs              --
----------------------------------------

function Update()
    elapsedTime = elapsedTime + 1

    FireballWaitVar = FireballWaitVar or elapsedTime + (16 * amountOfSpaceBetween / fireballsSpeed) -- amountOfSpaceBetween - кол-во фаерболлов между друг другом

    if elapsedTime - FireballWaitVar >= 0 then
        for i=1,2 do
            CreateFireball(emitters[i])
            FireballWaitVar = nil
        end
    end

    for i = #fireballs, 1, -1 do
        local fireball = fireballs[i]
        UpdateFireball(fireball)
        local travel = -fireball.GetVar("direction")
        if travel * fireball.x >= (Arena.currentwidth + fireball.sprite.width) / 2 then
            fireball.Remove()
            table.remove(fireballs, i)
        end
    end

    attackStages[attackStage]()
    UpdateBlueSoulFunc()

    if whiteover.alpha > 0 and whiteover.isactive then
        UpdateWhiteoverAlpha()
    end
end

function UpdateBlueSoulFunc()
    blue.Update()
end

function UpdateWhiteoverAlpha()
    whiteover.alpha = math.max(whiteover.alpha - 0.045, 0)
end


function OnHit(bullet)
    local kind = bullet.GetVar("type")
    dealDamage(kind == 1 and "fire" or kind)
end
EndingWave = effects.clear
