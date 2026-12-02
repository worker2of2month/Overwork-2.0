local dealDamage = require "AsgoreDamage"
local effects = require "TridentEffects"
local previousSpeed = Player.speed
effects.restorePlayer = function() Player.speed = previousSpeed end

require "GlobalAnimFunc"
require "AdditionalMath"

-- Register the 2x attack canvas to the planted feet in the normal 402x248 rig.
local feet = Encounter.GetVar("asgoreFeet")
local stanceX, stanceY = feet.absx + 65, feet.absy - 134
local silhouetteY = stanceY + 160
Asgore = CreateAsgoreSilhouette(stanceX, silhouetteY)

Encounter["wavetimer"] = math.huge

Arena.Resize(150, 100)
Arena.MoveTo(Arena.x, Arena.y - 16, true, false)
local splitDistance = 170
local splitLeadFrames = 4
local splitGlitch

local function updateSplitGlitch(frame)
    local moveFrame = TimeBetweenBlinks + splitLeadFrames
    if frame < moveFrame then
        splitGlitch.SetFloat("asgoreSplitPhase", (frame + 1) / (moveFrame + 1))
    else
        splitGlitch.Revert()
        splitGlitch = nil
    end
end

local function setLeftCopyAlpha(alpha)
    Asgore_left.alpha = alpha
    trident_left.alpha = alpha
    hands_left.alpha = alpha
end

--- константы
from_flash_to_blink = 70

--- здесь находятся переменные, которые нужно скейлить от сложности
local difficulties = {
    { single = 3, double = 0, pause = 15, frameTime = 0.060 },
    { single = 4, double = 0, pause = 10, frameTime = 0.047 },
    { single = 5, double = 1, pause = 5,  frameTime = 0.038 },
    { single = 6, double = 3, pause = 1,  frameTime = 0.03333 },
    { single = 8, double = 5, pause = 1, frameTime = 0.030 }
}
local difficulty = difficulties[Encounter.attackTier or 5]
TimeBetweenBlinks, SpeedOfBlinks = difficulty.pause, difficulty.frameTime
NumOfStandartBlinks, NumOfComplexBlinks = difficulty.single, difficulty.double

--- переменные
begin_timer = 0 --- время с начала волны
blinkstage = 0 --- 0 - экран становится белым, 1 - экран перестаёт быть белым, 2 - Азгор ждёт, 3 - стандартное сверкание глаз, 4 - комплексное сверкание глаз (работает только при поздних стадиях битвы), 5 - атака обычными, 6 - атака комплексными, 7 - оутро
WhatBlinkThisIs = 0 --- номер сверк. глаза
BlinkTimer = 0 --- таймер от одного обычного сверкающего глаза до следующего

--- таблички
flashcolors = {{1.0, 0.65, 0.0}, {0.25, 1.0, 1.0}, {1.0, 0.0, 0.0}}
flashc = {} --- отвечает за логику цвета обычного сверк. глаза
for i = 1, NumOfStandartBlinks do
    flashc[i] = math.random(1, 2)
end
for i = NumOfStandartBlinks + 1, NumOfStandartBlinks + NumOfComplexBlinks + 1 do
    if i == NumOfStandartBlinks + 1 then
        flashc[i] = math.random(1, 3)
    elseif flashc[i - 1] == 3 then
        flashc[i] = math.random(1, 2)
    else
        flashc[i] = 3
    end
end

--DEBUG(#flashc)

function Update()
    begin_timer = begin_timer + 1
    HideAsgore()
    if (blinkstage == 0) then
        if begin_timer == 1 then
            Audio.PlaySound("blink")
            whiteover = CreateProjectileAbs("bgwhite", 320, 240)
            whiteover.sprite.alpha = 1
            blinkstage = 1
        end
    elseif (blinkstage == 1) then
        if (whiteover.isactive) then
            whiteover.sprite.alpha = whiteover.sprite.alpha - 0.045
            if (whiteover.sprite.alpha == 0) then
                whiteover.Remove()
            end
        end
        if (begin_timer >= from_flash_to_blink) then
            blinkstage = 2
        end
    elseif (blinkstage == 2) then
        BlinkTimer = BlinkTimer + 1
        if (BlinkTimer == TimeBetweenBlinks and WhatBlinkThisIs <= NumOfStandartBlinks) then
            WhatBlinkThisIs = WhatBlinkThisIs + 1 --- обновляет номер сверк. глаза
            if WhatBlinkThisIs == NumOfStandartBlinks + NumOfComplexBlinks then
                Audio.PlaySound("eyeflash_final")
                eyeflash = effects.create("asgore_phase1/attack/eyeflash1", "Top")
            else
                Audio.PlaySound("eyeflash")
                eyeflash = effects.create("asgore_phase1/attack/normal_eyeflash1", "Top")
            end
            
            eyeflash.SetAnchor(0.5, 0)
            eyeflash.Scale(1, 1)
            eyeflash.color = flashcolors[flashc[WhatBlinkThisIs]]

            if (WhatBlinkThisIs % 2 == 0) then
                eyeflash.MoveTo(stanceX + 13, silhouetteY + 33)
            else
                eyeflash.MoveTo(stanceX - 11, silhouetteY + 33)
            end

            if WhatBlinkThisIs == NumOfStandartBlinks + NumOfComplexBlinks then
                eyeflash.SetAnimation({"asgore_phase1/attack/eyeflash1", "asgore_phase1/attack/eyeflash2", "asgore_phase1/attack/eyeflash3", "asgore_phase1/attack/eyeflash3",
                "asgore_phase1/attack/eyeflash4", "asgore_phase1/attack/eyeflash5", "empty"}, SpeedOfBlinks * 2)
                Audio.PlaySound("Warning_2")
            else
                eyeflash.SetAnimation({"asgore_phase1/attack/normal_eyeflash1", "asgore_phase1/attack/normal_eyeflash2", "asgore_phase1/attack/normal_eyeflash3",
                "asgore_phase1/attack/normal_eyeflash3", "asgore_phase1/attack/normal_eyeflash4", "asgore_phase1/attack/normal_eyeflash5", "empty"}, SpeedOfBlinks)
            end
        end
        if BlinkTimer >= TimeBetweenBlinks then
            if eyeflash.currentframe == 7 then
                eyeflash.Remove()
                BlinkTimer = 0
                if WhatBlinkThisIs == NumOfStandartBlinks then
                    if (NumOfComplexBlinks > 0) then
                        blinkstage = 3
                    else
                        blinkstage = 4
                        WhatBlinkThisIs = 0
                    end
                end
            end
        end
    elseif (blinkstage == 3) then
        BlinkTimer = BlinkTimer + 1
        if (BlinkTimer == TimeBetweenBlinks + 15 and WhatBlinkThisIs < NumOfComplexBlinks + NumOfStandartBlinks) then
            WhatBlinkThisIs = WhatBlinkThisIs + 1

            Audio.PlaySound("eyeflash_hard")
            eyeflash = effects.create("asgore_phase1/attack/normal_eyeflash1", "Top")
            eyeflash2 = effects.create("asgore_phase1/attack/normal_eyeflash1", "Top")

            eyeflash.SetAnchor(0.5, 0)
            eyeflash.Scale(1, 1)
            eyeflash2.color = flashcolors[flashc[WhatBlinkThisIs]]
            eyeflash.color = flashcolors[flashc[WhatBlinkThisIs + 1]]
            
            eyeflash.MoveTo(stanceX + 13, silhouetteY + 33) ---RIGHT
            eyeflash2.MoveTo(stanceX - 11, silhouetteY + 33)

        --[[if (WhatBlinkThisIs == NumOfStandartBlinks + NumOfComplexBlinks ) then
            if Player.x <= 0 then
                eyeflash.MoveTo(333, 400)
                eyeflash2.MoveTo(309, 400)
            else
                eyeflash2.MoveTo(333, 400)
                eyeflash.MoveTo(309, 400)
            end
        else
            if Player.x <= 0 then
                eyeflash2.MoveTo(335 + 22, 425)
                eyeflash.MoveTo(309, 400)
            else
                eyeflash.MoveTo(333, 400)
                eyeflash2.MoveTo(309, 400)
            end
        end]]

            if WhatBlinkThisIs == NumOfComplexBlinks + NumOfStandartBlinks then
                eyeflash2.SetAnimation({"asgore_phase1/attack/eyeflash1", "asgore_phase1/attack/eyeflash2", "asgore_phase1/attack/eyeflash3", "asgore_phase1/attack/eyeflash3",
                "asgore_phase1/attack/eyeflash4", "asgore_phase1/attack/eyeflash5", "asgore_phase1/attack/eyeflash5", "asgore_phase1/attack/normal_eyeflash5", "empty"}, SpeedOfBlinks * 2)
                eyeflash.SetAnimation({"asgore_phase1/attack/normal_eyeflash1", "asgore_phase1/attack/eyeflash1", "asgore_phase1/attack/eyeflash3", "asgore_phase1/attack/eyeflash3",
                "asgore_phase1/attack/normal_eyeflash3", "asgore_phase1/attack/normal_eyeflash4", "asgore_phase1/attack/normal_eyeflash5", "asgore_phase1/attack/normal_eyeflash5", "empty"}, SpeedOfBlinks * 2)
                eyeflash.rotation = 45
                eyeflash2.rotation = 25
                Audio.PlaySound("Warning_2")
            else
                eyeflash.SetAnimation({"asgore_phase1/attack/normal_eyeflash1", "asgore_phase1/attack/normal_eyeflash2", "asgore_phase1/attack/normal_eyeflash3",
                "asgore_phase1/attack/normal_eyeflash3", "asgore_phase1/attack/normal_eyeflash4", "asgore_phase1/attack/normal_eyeflash5", "asgore_phase1/attack/normal_eyeflash5", "asgore_phase1/attack/normal_eyeflash5", "empty"}, SpeedOfBlinks * 2)
                eyeflash2.SetAnimation({"asgore_phase1/attack/eyeflash1", "asgore_phase1/attack/eyeflash2", "asgore_phase1/attack/eyeflash3", "asgore_phase1/attack/eyeflash3",
                "asgore_phase1/attack/eyeflash4", "asgore_phase1/attack/eyeflash5", "asgore_phase1/attack/eyeflash5", "asgore_phase1/attack/normal_eyeflash5", "empty"}, SpeedOfBlinks * 2)
            end
        end
        if BlinkTimer >= TimeBetweenBlinks + 15 then
            if eyeflash2.currentframe == 9 then
                eyeflash.Remove()
                eyeflash2.Remove()
                BlinkTimer = 0
                if WhatBlinkThisIs == NumOfStandartBlinks + NumOfComplexBlinks then
                    blinkstage = 4
                    WhatBlinkThisIs = 0
                    ---DEBUG("done")
                end
            end
        end
    elseif (blinkstage == 4) then
        BlinkTimer = BlinkTimer + 1
        if (BlinkTimer == TimeBetweenBlinks) then --- ждёт
            if WhatBlinkThisIs ~= NumOfStandartBlinks + NumOfComplexBlinks then
                WhatBlinkThisIs = WhatBlinkThisIs + 1
            end
            if WhatBlinkThisIs > 1 then
                trident.Remove()
                hands.Remove()
            end
            Asgore.Remove()
            RemoveAsgoreSilhouette()
            Asgore, trident, hands = CreateAsgoreHold(GetDirection(WhatBlinkThisIs), flashcolors[flashc[WhatBlinkThisIs]], stanceX, stanceY)
        end
        if BlinkTimer == TimeBetweenBlinks + 5 then
            WindUpAsgore(Asgore, trident, hands, GetDirection(WhatBlinkThisIs), "gather")
        elseif BlinkTimer == TimeBetweenBlinks + 10 then
            WindUpAsgore(Asgore, trident, hands, GetDirection(WhatBlinkThisIs), "brace")
        end
        if BlinkTimer == TimeBetweenBlinks + 15 then --- удар анимация
            Audio.PlaySound("spearswing")
            StrikeAsgore(Asgore, GetDirection(WhatBlinkThisIs + 1), SpeedOfBlinks, false)

            trident.Remove()
            trident = CreateProjectileAbs("asgore_phase1/attack/spear_spearswing", 320, 270, "Top")
            trident.sprite.color = flashcolors[flashc[WhatBlinkThisIs]]
            trident.SetVar('color', flashc[WhatBlinkThisIs])

            hands.Remove()
        end

        if (BlinkTimer >= TimeBetweenBlinks + 15) then --- удар конец
            if Asgore.currentframe == 3 then
                trident.sprite.Set("asgore_phase1/attack/spear_spearswing" .. GetDirection(WhatBlinkThisIs + 1), 320, 270)
            end
            if Asgore.currentframe == 5 then
                Asgore.Remove()
                trident.Remove()
                Asgore, trident, hands = CreateAsgoreHold(GetDirection(WhatBlinkThisIs + 1), flashcolors[flashc[WhatBlinkThisIs]], stanceX, stanceY)

                BlinkTimer = 0

                if WhatBlinkThisIs == NumOfStandartBlinks then
                    if NumOfComplexBlinks > 0 then
                        Arena.Resize(Arena.width * 2, Arena.height)
                        blinkstage = 5
                        BlinkTimer = 0
                        splitGlitch = Misc.ScreenShader
                        splitGlitch.Set("Asgore", "split_glitch")
                        updateSplitGlitch(0)
                        Player.speed = 200
                    else
                        blinkstage = 6
                    end
                end
            end
        end
    elseif (blinkstage == 5) then
        BlinkTimer = BlinkTimer + 1
        if splitGlitch then updateSplitGlitch(BlinkTimer) end
        if BlinkTimer == TimeBetweenBlinks then
            WhatBlinkThisIs = WhatBlinkThisIs + 1

            Audio.PlaySound("pierce")
            
            if WhatBlinkThisIs ~= NumOfStandartBlinks + 1 then
                trident_right.Remove()
                hands_right.Remove()
                Asgore_right.Remove()
                Asgore_left.Remove()
                hands_left.Remove()
                trident_left.Remove()
            end
            
            local direction = GetDirection(WhatBlinkThisIs)
            local firstSplit = WhatBlinkThisIs == NumOfStandartBlinks + 1
            local separation = firstSplit and 0 or splitDistance
            Asgore_right, trident_right, hands_right = CreateAsgoreHold(direction, flashcolors[flashc[WhatBlinkThisIs + 1]], stanceX + separation, stanceY)
            Asgore_left, trident_left, hands_left = CreateAsgoreHold(direction, flashcolors[flashc[WhatBlinkThisIs]], stanceX - separation, stanceY, true)

            if firstSplit then
                setLeftCopyAlpha(0)
                Asgore.Remove()
                trident.Remove()
                hands.Remove()

                Arena.Resize(150, 20)
                Arena.MoveTo(Arena.x, Arena.y + 50, false, false)
            end
        end
        if BlinkTimer >= TimeBetweenBlinks + splitLeadFrames and Asgore_left.x ~= stanceX - splitDistance and WhatBlinkThisIs == NumOfStandartBlinks + 1 then
            if BlinkTimer == TimeBetweenBlinks + splitLeadFrames then setLeftCopyAlpha(1) end
            Asgore_left.Move(-10, 0)
            trident_left.Move(-10, 0)
            hands_left.Move(-10, 0)

            Asgore_right.Move(10, 0)
            trident_right.Move(10, 0)
            hands_right.Move(10, 0)
        end
        if BlinkTimer == TimeBetweenBlinks + 40 or BlinkTimer == TimeBetweenBlinks + 45 then
            local pose = BlinkTimer == TimeBetweenBlinks + 40 and "gather" or "brace"
            local direction = GetDirection(WhatBlinkThisIs)
            WindUpAsgore(Asgore_left, trident_left, hands_left, direction, pose)
            WindUpAsgore(Asgore_right, trident_right, hands_right, direction, pose)
        end
        local chargeFrame = BlinkTimer - TimeBetweenBlinks
        if chargeFrame >= 0 and chargeFrame < 50 then
            local splitPulse = WhatBlinkThisIs == NumOfStandartBlinks + 1 and math.max(0, 1 - chargeFrame / 16) or 0
            local windup = math.max(0, (chargeFrame - 25) / 24)
            local amplitude = 4.0 + 5.0 * splitPulse + 5.5 * windup
            RippleAsgore(Asgore_left, trident_left, hands_left, begin_timer * 0.158 + 1.7, amplitude)
            RippleAsgore(Asgore_right, trident_right, hands_right, begin_timer * 0.142, amplitude)
        end
        if BlinkTimer == TimeBetweenBlinks + 50 and WhatBlinkThisIs ~= NumOfStandartBlinks + NumOfComplexBlinks + 1 then --- анимация двух ударов
            Audio.PlaySound("spearswing")
            
            local direction = GetDirection(WhatBlinkThisIs + 1)
            StrikeAsgore(Asgore_left, direction, SpeedOfBlinks * 1.5, true)
            StrikeAsgore(Asgore_right, direction, SpeedOfBlinks * 1.5, true)

            trident_left.Remove()
            trident_left = CreateProjectileAbs("asgore_phase1/attack/spear_spearswing", 320 - 180, 270, "Top")
            trident_left.sprite.color = flashcolors[flashc[WhatBlinkThisIs]]
            trident_left.SetVar('color', flashc[WhatBlinkThisIs])

            trident_right.Remove()
            trident_right = CreateProjectileAbs("asgore_phase1/attack/spear_spearswing", 320 + 180, 270, "Top")
            trident_right.sprite.color = flashcolors[flashc[WhatBlinkThisIs + 1]]
            trident_right.SetVar('color', flashc[WhatBlinkThisIs + 1])

            hands_right.Remove()
            hands_left.Remove()
        end
        if (BlinkTimer >= TimeBetweenBlinks + 50) then --- удар конец
            if Asgore_left.currentframe == 2 then
                local direction = GetDirection(WhatBlinkThisIs + 1)
                trident_left.sprite.Set("asgore_phase1/attack/spear_spearswing" .. direction)
                trident_right.sprite.Set("asgore_phase1/attack/spear_spearswing" .. direction)
            end
            if Asgore_left.currentframe == 4 then
                Asgore_right.Remove()
                Asgore_left.Remove()
                trident_right.Remove()
                trident_left.Remove()
                local direction = GetDirection(WhatBlinkThisIs + 1)
                Asgore_right, trident_right, hands_right = CreateAsgoreHold(direction, flashcolors[flashc[WhatBlinkThisIs + 1]], stanceX + splitDistance, stanceY)
                Asgore_left, trident_left, hands_left = CreateAsgoreHold(direction, flashcolors[flashc[WhatBlinkThisIs]], stanceX - splitDistance, stanceY, true)

                if WhatBlinkThisIs ~= NumOfStandartBlinks + NumOfComplexBlinks then
                    BlinkTimer = 0
                else
                    blinkstage = 6
                    BlinkTimer = 0
                end
            end
        end
        --[[ if BlinkTimer >= TimeBetweenBlinks and WhatBlinkThisIs == NumOfStandartBlinks + NumOfComplexBlinks then ---Азгор сдвигается
            if Asgore_left.x ~= 320 then
                Asgore_left.Move(10, 0)
                trident_left.Move(10, 0)
                hands_left.Move(10, 0)

                Asgore_right.Move(-10, 0)
                trident_right.Move(-10, 0)
                hands_right.Move(-10, 0)
            elseif Asgore_left.x == 320 then
                EndWave()
            end
        end ]]--
    elseif blinkstage == 6 then
        BlinkTimer = BlinkTimer + 1
        
        if NumOfComplexBlinks > 0 and Asgore_left.x ~= stanceX then
            Asgore_left.Move(10, 0)
            trident_left.Move(10, 0)
            hands_left.Move(10, 0)

            Asgore_right.Move(-10, 0)
            trident_right.Move(-10, 0)
            hands_right.Move(-10, 0)
            if Asgore_left.x == stanceX then
                setLeftCopyAlpha(0)
            end
            --elseif Asgore_left.x == 320 then
            
        end

        if BlinkTimer == 60 then
            EndWave()
        end
    end
end

EndingWave = effects.clear

function OnHit(bullet)
    if blinkstage ~= 4 and blinkstage ~= 5 then return end
    local color = bullet.GetVar("color")
    if color == 3 then
        dealDamage("red")
    elseif (color == 1 and not Player.isMoving) or (color == 2 and Player.isMoving) then
        dealDamage("colored")
    end
end
