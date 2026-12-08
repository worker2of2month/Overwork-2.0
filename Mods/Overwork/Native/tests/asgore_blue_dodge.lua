-- Play the same tracked trident used by the duet. There is no parry: the blade
-- never asks for one, Z under it changes nothing, and stepping out from under
-- it once the king's eye flashes avoids every blow. Hits use the native collision pass.
Encounter={Call=function() end}
local makeBullet, sound=CreateProjectileAbs, Audio.PlaySound
local spear, attack, trial, frame, flashes, flashAt, deflections, impacts, spearHits
local restoreAt, restoredX, away
local bud, firstSeed, seedDipped
local cases={"still","dodge","full","interrupt"}
local tint

function CreateProjectileAbs(name,...)
    local p=makeBullet(name,...)
    if name=="asgore_phase1/attack/trident_horizontal" then spear=p end
    return p
end
function Audio.PlaySound(name,...)
    if name=="dang" then deflections=deflections+1 end
    -- The slam onto a new floor shares the impact sound; count the blade's.
    if name=="hammerhit" and spear and spear.y<200 then impacts=impacts+1 end
    if name=="eyeflash" then flashes, flashAt=flashes+1, frame end
    return sound(name,...)
end
local makeRelative=CreateProjectile
function CreateProjectile(name,...)
    local p=makeRelative(name,...)
    if name=="asgore_phase2/strikes/seed0" and not firstSeed then firstSeed=p end
    return p
end
local makeSprite=CreateSprite
function CreateSprite(name,layer,...)
    local s=makeSprite(name,layer,...)
    if name=="asgore_phase2/strikes/pod0" then bud=s end
    return s
end
function OnHit(p)
    if Player.isHurting then return end
    local kind=p.GetVar("danger")
    if kind=="trident" then spearHits=spearHits+1; Player.Hurt(16,0.85,false,true)
    elseif kind=="fire" then Player.Hurt(6,0.85,false,true) end
end

local trident=require "BlueTrident"
local function begin()
    trial=(trial or 0)+1
    frame,flashes,flashAt,deflections,impacts,spearHits=0,0,nil,0,0,0
    restoreAt,away=nil,nil
    bud,firstSeed,seedDipped=nil,nil,false
    Player.MoveTo(0,0,true)
    tint=Player.sprite.color32
    attack=trident.startPhaseTwo(true,cases[trial]~="full")
    assert(Player.sprite.color32[3]==255 and Player.sprite.color32[1]==0)
end

Arena.MoveToAndResize(320,80,276,144,true,true)
Player.SetMaxHPShift(99,0,true,true,false)
Player.hp=99
begin()

function Update()
    for _,key in ipairs({"Confirm","Left","Right"}) do rawset(Input,key,0) end
    if restoreAt then
        rawset(Input,"Right",2)
        if Time.frameCount-restoreAt<3 then return end
        assert(Player.x>restoredX, "native movement was still locked after blue")
        if trial==#cases then
            print("verified the blue trident without a parry, dodges and both cleanups")
            EndWave()
        else begin() end
        return
    end
    frame=frame+1
    local kind=cases[trial]
    local ink=spear.sprite.color32
    assert(not (ink[3]>ink[1] and ink[1]<180), "the blade turned cyan as if it could be parried")
    if flashAt then
        if kind=="still" and frame-flashAt==8 then rawset(Input,"Confirm",1) end
        -- Step out from under the point while the eye flashes, towards the roomier side.
        if (kind=="dodge" or kind=="full") and frame-flashAt<26 then
            away=away or (Player.x>0 and "Left" or "Right")
            rawset(Input,away,2)
        elseif frame-flashAt>=26 then away=nil end
    end
    local done=attack.update()
    if firstSeed and firstSeed.isactive then
        assert(firstSeed.GetVar("danger")=="root" and bud.isactive)
        assert(math.abs(bud.absy-(Player.absy-Player.y+Arena.height/2-8))<0.01)
        seedDipped=seedDipped or firstSeed.y<Arena.height/2-14
    end
    if kind=="interrupt" and flashes>0 then done=true end
    if not done then return end
    assert(deflections==0, "the trident was deflected")
    if kind=="still" then
        assert(flashes==1 and impacts==1 and spearHits>0, "Z under the blade parried or avoided the blow")
    elseif kind=="dodge" then
        assert(flashes==1 and impacts==1 and spearHits==0, "stepping out from under the blade did not avoid it")
        assert(frame>=120 and frame<=240,"opening exercise too long or short")
    elseif kind=="full" then
        assert(flashes==4 and impacts==4 and spearHits==0 and Player.hp>0, "a dodged strike still hit")
    end
    attack.clear()
    attack.clear()
    if kind=="full" then
        assert(seedDipped and not bud.isactive and not firstSeed.isactive, "missing Flowey volley or cleanup")
    else
        assert(not bud and not firstSeed, "extra volley during the introductory strike")
    end
    local restored=Player.sprite.color32
    assert(not spear.isactive and Arena.width==276 and Arena.height==144)
    for i=1,3 do assert(restored[i]==tint[i]) end
    restoreAt,restoredX=Time.frameCount,Player.x
end
