local dealDamage = require "AsgoreDamage"
local attack = require("BlueTrident").startPractice()
Encounter.wavetimer = math.huge
fireballsSpeed, whiteover = attack.fireSpeed, attack.whiteover

function Update()
    local done = attack.update()
    eyeflash = attack.eye
    if done then EndWave() end
end

function OnHit(bullet)
    local kind = bullet.GetVar("type")
    dealDamage(kind == 1 and "fire" or kind)
end

function EndingWave()
    attack.clear()
end
