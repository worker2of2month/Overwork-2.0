-- Play the same tracked trident used by the duet and press the real Confirm
-- input only when the blade changes colour. Hits use the native collision pass.
Encounter={Call=function() end}
local makeBullet, sound=CreateProjectileAbs, Audio.PlaySound
local spear, attack, trial, frame, flashes, deflections, impacts, spearHits
local litLastFrame, litAt, bounced, sparks, restoreAt, restoredX
local bud, firstSeed, seedDipped
local cases={"short","held","full","interrupt"}
local tint

function CreateProjectileAbs(name,...)
    local p=makeBullet(name,...)
    if name=="asgore_phase1/attack/trident_horizontal" then spear=p end
    return p
end
function Audio.PlaySound(name,...)
    if name=="dang" then deflections=deflections+1 end
    if name=="hammerhit" then impacts=impacts+1 end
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
    if name=="px" and layer=="Top" then sparks[#sparks+1]=s end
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
    frame,flashes,deflections,impacts,spearHits=0,0,0,0,0
    litLastFrame,bounced,sparks,restoreAt=false,false,{},nil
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
    rawset(Input,"Confirm",0)
    rawset(Input,"Right",0)
    if restoreAt then
        rawset(Input,"Right",2)
        if Time.frameCount-restoreAt<3 then return end
        assert(Player.x>restoredX, "native movement was still locked after blue")
        if trial==#cases then
            print("verified blue parry, recoil, missed input and both cleanups")
            EndWave()
        else begin() end
        return
    end
    frame=frame+1
    local kind=cases[trial]
    local ink=spear.sprite.color32
    local lit=ink[3]>ink[1] and ink[1]<180
    if lit and not litLastFrame then
        flashes=flashes+1
        litAt=frame
        assert(#sparks==2 and sparks[1].alpha==0 and sparks[2].alpha==0, "the soul prompted a parry")
    end
    -- React to the blue blade, including a late press after 300 ms in
    -- the full duet and after 400 ms in the introductory exercise.
    local reaction=kind=="short" and 24 or kind=="full" and ({0,9,14,18})[flashes] or 0
    if kind=="held" then rawset(Input,"Confirm",frame==1 and 1 or 2)
    elseif lit and frame-litAt==reaction then rawset(Input,"Confirm",1) end
    litLastFrame=lit
    local y=spear.y
    local done=attack.update()
    if firstSeed and firstSeed.isactive then
        assert(firstSeed.GetVar("danger")=="root" and bud.isactive)
        assert(math.abs(bud.absy-(Player.absy-Player.y+Arena.height/2-8))<0.01)
        seedDipped=seedDipped or firstSeed.y<Arena.height/2-14
    end
    if kind~="held" and lit and Input.Confirm==1 then
        assert(sparks[1].alpha>0 and sparks[2].alpha>0, "missing feedback after a parry")
    end
    if deflections>0 and spear.y>y and spear.sprite.rotation~=270 and not spear.GetVar("danger") then
        bounced=true
    end
    if kind=="interrupt" and lit then done=true end
    if not done then return end
    if kind=="short" or kind=="full" then
        local n=kind=="short" and 1 or 4
        assert(flashes==n and deflections==n and impacts==0 and spearHits==0 and bounced and Player.hp>0)
        if kind=="short" then assert(frame>=120 and frame<=240,"opening exercise too long or short") end
    elseif kind=="held" then
        assert(flashes==1 and deflections==0 and impacts==1 and spearHits>0,"holding Confirm parried or avoided the blow")
    end
    attack.clear()
    attack.clear()
    if kind=="full" then
        assert(seedDipped and not bud.isactive and not firstSeed.isactive, "missing Flowey volley or cleanup")
    else
        assert(not bud and not firstSeed, "extra volley during introductory parry")
    end
    local restored=Player.sprite.color32
    assert(not spear.isactive and Arena.width==276 and Arena.height==144)
    for i=1,3 do assert(restored[i]==tint[i]) end
    for _,s in ipairs(sparks) do assert(not s.isactive) end
    restoreAt,restoredX=Time.frameCount,Player.x
end
