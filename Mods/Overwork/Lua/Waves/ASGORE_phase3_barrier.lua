-- The king strikes every cue himself. All coordinates are local to the 276 x 144 forge.
local score = require("BarrierScores")
local dashFx = require("SoulDashFeedback")()
local round = math.min(Encounter.phaseTwoRound or 1,#score.scores)
local difficulty = Encounter.campaignDifficulty or 3
local spell = Encounter.phaseTwoSpell
local forge = "asgore_phase1/attack/forge/"
local art = "asgore_phase3/attacks/"
local firewalls = {art.."firewall_0", art.."firewall_1", art.."firewall_2"}
local colors = {cyan={87,229,253}, orange={255,150,46}, purple={203,110,255},
    green={93,238,126}, yellow={255,226,73}, blue={37,89,255}}
local steel, white = {170,188,220}, {255,247,193}
local objects, blades = {}, {}
local time, nextBeat = 0, 0
local mode, guard, rail, facing, jumpSpeed, parryUntil, parryReady, guardShot
local volley, beforeVolley
local dashEnd, dashReady, dashX, dashY, dashDefault, fireReady = 0, 0, 0, 0, -1, 0
local oldColor = Player.sprite.color
-- Seconds a still orange heart may rest before it scorches, and the brands
-- the king lays under the heart while each incandescent front crosses.
local heatLimit = ({0.85, 0.62, 0.46})[difficulty]
local brandRules = ({{count=2, lead=0.66, gap=0.48}, {count=2, lead=0.58, gap=0.42}, {count=3, lead=0.50, gap=0.36}})[difficulty]
local heat
local emberArt = {"asgore_phase2/strikes/ember0","asgore_phase2/strikes/ember1","asgore_phase2/strikes/ember2"}
local lessons = require("SoulLessons")
local lesson
local ward, quenchedUntil = spell, -1
local bait = Encounter.asgoreTauntedWave
local wait = coroutine.yield
local function held(key) return (Input[key] or 0)>0 end
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function tell(id,value)
    Encounter.Call("BarrierTell",{id,value or 0})
end
local function cast(action,seconds,side)
    Encounter.Call("PhaseTwoSpear",{action,seconds or 0,side==-1 and "cutLeft" or "cutRight"})
end
local function place(image,x,y,delay,duration,motion,danger)
    local p=CreateProjectile(image,x,y,"ArenaClipped")
    local o={p=p,x=x,y=y,start=time+delay,duration=duration,motion=motion,danger=danger}
    p.sprite.alpha=0.36
    objects[#objects+1]=o
    return o
end
local function shape(image,x,y,w,h,delay,duration,kind,tint,motion)
    local o=place(image,x,y,delay,duration,motion,kind)
    if kind and image~="px" then o.p.ppcollision=true end
    o.p.sprite.Scale(w/o.p.sprite.width,h/o.p.sprite.height)
    o.p.sprite.color32=tint
    return o
end
-- Paint the original projectile rectangle with battle art. Keeping its source
-- texture preserves the native per-pixel collision mask and its animation.
local function paint(o, image, tilesX, tilesY, vertical, longProng)
    local shader = o.p.sprite.shader
    shader.Set("Asgore","barrier_attack")
    shader.SetTexture("attackInk",art..image)
    shader.SetVector("layoutInk",{tilesX or 1,tilesY or 1,vertical and 1 or 0,longProng and 1 or 0})
end
local function linear(o,t) o.p.MoveTo(o.x+o.vx*t,o.y+o.vy*t) end
local function guide(x,y,w,h,life,tint)
    return shape("px",x,y,w,h,0,life,nil,tint)
end
local function windup(seconds,side)
    local lead = seconds + (bait and 0.4 or 0)
    bait=false
    cast("windup",lead,side)
    Audio.PlaySound("Warning_2",0.30)
    return lead
end
local function clearVolleys()
    for _,o in ipairs(objects) do
        if o.danger and o.p.isactive then o.p.Remove() end
    end
end
local function setMode(id)
    if mode=="cyan" then
        dashFx.clear()
        dashEnd=0
    elseif mode=="orange" then
        for _,ember in ipairs(heat.embers) do ember.Remove() end
        heat=nil
    elseif mode=="green" then
        guard.remove()
        volley.remove()
        -- Revival can already have requested the action-menu arena.
        if Arena.width==92 and Arena.height==92 then
            Arena.MoveToAndResize(beforeVolley.x,beforeVolley.y,beforeVolley.w,beforeVolley.h,true,true)
            Player.MoveTo(beforeVolley.soulX,beforeVolley.soulY,true)
        end
        guard,volley,beforeVolley=nil,nil,nil
    end
    mode=id
    Player.SetControlOverride(id=="purple" or id=="green" or id=="blue")
    Player.sprite.color=oldColor
    if id then Player.sprite.color32=colors[id] end
    tell(id or "clear")
    if id=="green" then
        beforeVolley={x=Arena.x,y=Arena.y,w=Arena.width,h=Arena.height,soulX=Player.x,soulY=Player.y}
        Arena.MoveToAndResize(320,136,92,92,true,true)
        Player.MoveTo(0,0,true)
        facing=2
        volley=require("BarrierTridentVolley")()
        guard=require("GreenSoulGuard")()
    elseif id=="purple" then
        rail=clamp(math.floor(Player.y/42+0.5),-1,1)
    elseif id=="blue" then
        jumpSpeed,parryUntil,parryReady,guardShot=0,-1,0,nil
    elseif id=="orange" then
        heat={value=-0.30,x=Player.x,y=Player.y,moving=false,embers={}}
        for i=1,6 do
            local ember=CreateSprite(emberArt[1],"ArenaClipped")
            ember.SetAnimation(emberArt,0.10)
            ember.Scale(0.55,0.55)
            ember.alpha=0
            heat.embers[i]=ember
        end
    end
    -- Chara stops the fight the first time this SOUL appears.
    local lessonId=id=="yellow" and "yellow_barrier" or id
    if id and lessons.pending(lessonId) then
        lesson=lessons.show(lessonId,id=="purple" or id=="green" or id=="blue")
        Encounter.phaseTwoLesson=true
        wait(0)
        if heat then heat.value,heat.x,heat.y=-0.30,Player.x,Player.y end
    end
end

-- Three teeth are driven through the floor around the last marked position.
-- Step off them; the cold front that follows spans the box, so dash through it.
local function coldSteel(count)
    setMode("cyan")
    for i=1,count do
        local x=clamp(Player.x,-111,111)
        local side=i%2==1 and 1 or -1
        local lead=windup(0.65,side)
        tell("brand",side)
        for j=-1,1 do
            local at=x+j*13
            if difficulty < 3 then guide(at,0,2,144,lead,white) end
            local p=shape(forge.."prong_glow0",at,0,148,5,lead,0.28,"trident",steel)
            paint(p,"prong",148/32,1,false,true)
            p.p.sprite.rotation=90
        end
        -- The front enters on the side away from the teeth and runs toward them.
        local dir=x>0 and 1 or -1
        dashDefault=-dir
        local front=shape("px",-dir*136,0,6,144,lead+0.12,0.96,"trident",colors.cyan,linear)
        front.vx,front.vy=dir*284,0
        front.liveAlpha=0.92
        front.p.SetVar("dashFront",true)
        wait(lead)
        cast("release",0,side)
        Audio.PlaySound("hammerhit",0.35)
        tell("halt")
        wait(1.20)
    end
end

-- The king brands the floor under the heart. Ordinary fire: leave the mark.
local function brand(lead)
    local x,y=clamp(Player.x,-124,124),clamp(Player.y,-59,59)
    local core=place(emberArt[1],x,y,lead,0.26,nil,"fire")
    core.p.sprite.SetAnimation(emberArt,0.08)
    core.p.sprite.Scale(1.45,1.45)
    core.p.ppcollision=true
    for i=0,3 do
        local angle=i*math.pi/2+math.pi/4
        local spark=place(emberArt[2],x,y,lead,0.24,linear,"fire")
        spark.vx,spark.vy=105*math.cos(angle),105*math.sin(angle)
        spark.p.sprite.Scale(0.7,0.7)
        spark.p.ppcollision=true
    end
    Audio.PlaySound("Warning",0.22)
end

-- A complete incandescent front travels across the box. It spares a heart
-- that keeps moving, and the orange SOUL burns one that stops anyway.
local function bellows(count)
    setMode("orange")
    for i=1,count do
        local dir=i%2==1 and 1 or -1
        local lead=windup(0.55,dir)
        local x=-dir*137
        local wall=shape(forge.."firewall_strip0",x,0,9,144,lead,1.52,"fire",white,linear)
        wall.p.sprite.SetAnimation({forge.."firewall_strip0",forge.."firewall_strip1",forge.."firewall_strip2"},0.08)
        paint(wall,"firewall_0",1,3)
        wall.fireFrame = 1
        wall.vx,wall.vy=dir*188,0
        wall.p.SetVar("orangeFront",true)
        tell("sweep",dir)
        wait(lead)
        cast("release",0,dir)
        local spent=0
        for b=1,brandRules.count do
            wait(brandRules.gap)
            brand(brandRules.lead)
            spent=spent+brandRules.gap
        end
        wait(math.max(0.20,1.55-spent))
    end
end

local function tracks(count)
    setMode("purple")
    local lanes={1,-1,0,1,0,-1,1}
    local grooves={}
    for lane=-1,1 do grooves[#grooves+1]=guide(0,lane*42,276,2,math.huge,{109,75,135}) end
    for i=1,count do
        local safe=lanes[i]
        local lead=windup(i==1 and 0.78 or 0.54,(-1)^i)
        tell("track",safe)
        for lane=-1,1 do
            if lane~=safe then
                local y=lane*42
                if difficulty < 3 then guide(0,y,276,2,lead,colors.purple) end
                for side=-1,1,2 do
                    local tooth=shape(forge.."prong_glow0",side*144,y,145,12,lead,0.63,"trident",steel,
                        function(o,t) o.p.MoveTo(side*(143-142*math.min(t/0.32,1)),o.y) end)
                    paint(tooth,"prong",145/32,1,false,true)
                    tooth.p.sprite.rotation=side==1 and 180 or 0
                end
            end
        end
        wait(lead)
        cast("release",0,(-1)^i)
        wait(0.67)
    end
    for _,groove in ipairs(grooves) do if groove.p.isactive then groove.p.Remove() end end
end

local function honorGuard(count)
    setMode("green")
    local order=count==3 and {3,2,1} or {2,1,4,3,1,2,3,4,1,3}
    for i=1,count do
        local side=order[i]
        local tempo=(i-1)/(count-1)
        local lead=0.90-0.60*tempo+(bait and 0.40 or 0)
        local push=0.34-0.20*tempo
        local recoil=0.32-0.16*tempo
        local rest=0.21-0.14*tempo
        bait=false
        volley.prepare(side,time,lead,push,recoil)
        Audio.PlaySound("Warning_2",0.30)
        tell("thrust",side)
        wait(lead)
        Audio.PlaySound("toss",0.30)
        wait(push+recoil+rest)
    end
end

-- A forge press lowers a full rank of tempered blades. Shoot the incandescent
-- blade to open a passage; the other blades deflect shots.
local function temperedVolley(count)
    setMode("yellow")
    local lanes={0,-1,1,2,0,-2,-1}
    for i=1,count do
        local soft=lanes[i]
        local lead=windup(i==1 and 0.85 or 0.68,soft)
        tell("temper",soft)
        blades={}
        for lane=-4,4 do
            local o=shape(forge.."kiln_trident",lane*32,65,32,28,lead,1.05,"trident",
                lane==soft and {255,255,255} or {180,102,84},linear)
            paint(o,"falling_blade")
            o.vx,o.vy=0,-143
            o.soft=lane==soft
            if o.soft then o.previewAlpha=0.96 end
            blades[#blades+1]=o
        end
        wait(lead)
        cast("release")
        Audio.PlaySound("hammerhit",0.3)
        wait(1.08)
    end
    blades={}
end

-- The two furnace rails are low enough to clear with a real gravity jump.
-- A separate vertical thrust locks onto the takeoff mark, then flashes for a parry.
local function hammerfall(count)
    setMode("blue")
    for i=1,count do
        local side=i%2==1 and -1 or 1
        local lead=windup(0.45,side)
        local x=Player.x
        local bar=shape(forge.."firewall_lip",side*138,-61,18,14,lead,1.45,"fire",white,linear)
        paint(bar,"rail")
        bar.vx,bar.vy=-side*194,0
        guide(x,0,2,144,lead+0.88,steel)
        tell("vault",side)
        wait(lead)
        cast("release",0,side)
        wait(0.66)
        tell("flash")
        Audio.PlaySound("eyeflash",0.42)
        local spear=shape(forge.."kiln_trident",x,65,25,42,0.20,0.39,"trident",colors.cyan,linear)
        paint(spear,"falling_blade")
        spear.vx,spear.vy=0,-418
        spear.p.SetVar("parryable",true)
        guardShot=spear
        wait(0.61)
        guardShot=nil
        wait(0.26)
    end
end

local attacks={coldSteel,bellows,tracks,honorGuard,temperedVolley,hammerfall}
local counts={7,7,7,10,7,7}
local function recall()
    setMode(nil)
    clearVolleys()
    tell("recall")
    guide(0,0,24,2,0.54,white)
    guide(0,0,2,24,0.54,white)
    Audio.PlaySound("blink",0.38)
    wait(0.54)
    if ward~="anchor" then
        Player.SetControlOverride(true)
        place("empty",Player.x,Player.y,0,0.32,function(o,t)
            local remaining=1-math.min(1,t/0.30)
            Player.MoveTo(o.x*remaining*remaining,o.y*remaining*remaining,true)
        end)
        wait(0.33)
        Player.MoveTo(0,0,true)
        Player.SetControlOverride(false)
    end
end
local moves={place=place,paint=paint,wait=wait,recall=recall,breach=spell=="breach",
    hint=function(id) tell(id) end,
    cue=function(action,seconds) cast(action=="fist" and "windup" or "release",seconds) end}
local choreography=coroutine.create(function()
    wait(0.48)
    if round==7 then
        -- A single musical phrase changes the SOUL's discipline six times.
        for _,id in ipairs({1,3,4,5,2,6}) do
            attacks[id](3)
            setMode(nil)
            clearVolleys()
            wait(0.52)
        end
    else attacks[round](counts[round]) end
    score.coda(moves,round)
end)

local function fireShot()
    local o=place(art.."spark",Player.x,Player.y+6,0,0.65)
    o.motion=function(b,t)
        local y=b.y+300*t
        b.p.MoveTo(b.x,y)
        for _,blade in ipairs(blades) do
            if blade.p.isactive and math.abs(b.x-blade.p.x)<=16 and
                (b.previousY or b.y)<=blade.p.y+16 and y>=blade.p.y-16 then
                if blade.soft then blade.p.Remove(); Audio.PlaySound("dang",0.33) end
                b.p.Remove()
                break
            end
        end
        b.previousY=y
    end
    Audio.PlaySound("toss",0.14)
end
local strike
local function updateHeat(dt)
    local moved=math.abs(Player.x-heat.x)>0.01 or math.abs(Player.y-heat.y)>0.01
    heat.x,heat.y,heat.moving=Player.x,Player.y,moved
    if moved then
        if heat.value>0 then heat.value=math.max(0,heat.value-2*dt) end
    else
        heat.value=heat.value+dt
    end
    local f=clamp(heat.value/heatLimit,0,1)
    if f>=0.5 and not heat.warned then
        heat.warned=true
        Audio.PlaySound("Warning",0.20)
    elseif f<0.25 then
        heat.warned=false
    end
    local o,w=colors.orange,{255,244,214}
    Player.sprite.color32={o[1]+(w[1]-o[1])*f,o[2]+(w[2]-o[2])*f,o[3]+(w[3]-o[3])*f}
    local radius=19-11*f
    for i,ember in ipairs(heat.embers) do
        local angle=i*math.pi/3+time*2.4
        ember.MoveToAbs(Player.absx+radius*math.cos(angle),Player.absy+radius*math.sin(angle))
        ember.alpha=0.9*f
    end
    if heat.value>=heatLimit then
        heat.value=0
        if not Player.isHurting and not Player.debugInvincible and time>=quenchedUntil then strike(false) end
    end
end
local function updateControls(dt)
    local dx=(held("Right") and 1 or 0)-(held("Left") and 1 or 0)
    if mode=="green" then
        facing=guard.direction(facing)
        guard.update(dt,facing)
        if volley.update(time,facing) then
            guard.block(facing)
            Audio.PlaySound("dang",0.45)
            tell("blocked",facing)
        end
    elseif mode=="purple" then
        if Input.Up==1 then rail=math.min(1,rail+1) end
        if Input.Down==1 then rail=math.max(-1,rail-1) end
        Player.MoveTo(clamp(Player.x+dx*Player.speed*dt,-129,129),
            Player.y+clamp(rail*42-Player.y,-270*dt,270*dt),true)
    elseif mode=="cyan" then
        dashFx.update(dt)
        if Input.Confirm==1 and time>=dashReady then
            local dy=(held("Up") and 1 or 0)-(held("Down") and 1 or 0)
            if dx==0 and dy==0 then dx=dashDefault end
            local length=math.sqrt(dx*dx+dy*dy)
            dashX,dashY=dx/length,dy/length
            dashEnd,dashReady=time+0.19,time+0.62
            dashFx.start()
        end
        Player.SetControlOverride(time<dashEnd)
        if time<dashEnd then
            local fromX,fromY=Player.absx,Player.absy
            Player.MoveTo(clamp(Player.x+dashX*290*dt,-129,129),clamp(Player.y+dashY*290*dt,-63,63),true)
            dashFx.trace(fromX,fromY)
        end
    elseif mode=="orange" then
        updateHeat(dt)
    elseif mode=="yellow" then
        if held("Confirm") and time>=fireReady then fireShot();fireReady=time+0.17 end
    elseif mode=="blue" then
        if Player.y<=-62.8 and Input.Up==1 then jumpSpeed=238 end
        jumpSpeed=jumpSpeed-540*dt
        local y=math.max(-63,Player.y+jumpSpeed*dt)
        if y==-63 then jumpSpeed=0 end
        Player.MoveTo(clamp(Player.x+dx*Player.speed*dt,-129,129),y,true)
        if Input.Confirm==1 and time>=parryReady then
            parryUntil,parryReady=time+0.18,time+0.53
            if guardShot and guardShot.p.isactive and time>=guardShot.start-0.18 then
                guardShot.p.Remove()
                Audio.PlaySound("dang",0.45)
            end
        end
    end
end
Arena.MoveToAndResize(320,80,276,144,true,true)
Player.MoveTo(0,0,true)
Player.sprite.alpha=1
Encounter.wavetimer=math.huge

function Update()
    if lesson then
        if lesson.update() then
            lesson=nil
            Encounter.phaseTwoLesson=false
        end
        return
    end
    time=time+Time.dt
    if time>=nextBeat then
        local ok,delay=coroutine.resume(choreography)
        if not ok then error(delay) end
        if coroutine.status(choreography)=="dead" then EndWave();return end
        nextBeat=time+delay
    end
    updateControls(Time.dt)
    for i=#objects,1,-1 do
        local o=objects[i]
        local t=time-o.start
        if o.fireFrame and o.p.isactive then
            local frame = 1+math.floor(time/0.08)%#firewalls
            if frame~=o.fireFrame then
                o.p.sprite.shader.SetTexture("attackInk",firewalls[frame])
                o.fireFrame=frame
            end
        end
        if not o.p.isactive or t>=o.duration then
            if o.p.isactive then o.p.Remove() end
            table.remove(objects,i)
        elseif t>=0 then
            if not o.live then
                o.live=true
                o.p.SetVar("danger",o.danger)
                o.p.sprite.alpha=o.liveAlpha or 1
            end
            if o.motion then o.motion(o,t) end
        else
            if o.previewMotion then o.previewMotion(o) end
            o.p.sprite.alpha=o.previewAlpha or (0.36+0.18*math.abs(math.sin(t*8)))
        end
    end
end

function OnHit(p)
    local danger=p.GetVar("danger")
    if not danger or Player.isHurting or Player.debugInvincible then return end
    local stroke=p.GetVar("barrierStroke")
    if (stroke=="still" and not Player.isMoving) or (stroke=="move" and Player.isMoving) then return end
    if p.GetVar("dashFront") and time<dashEnd then
        dashFx.passFire()
        return
    end
    if p.GetVar("orangeFront") and heat and heat.moving then return end
    if p.GetVar("parryable") and time<parryUntil then p.Remove(); return end
    local coolX=p.GetVar("coolX")
    if coolX then
        local x=math.abs(Player.x-coolX)+3
        local y=math.abs(Player.y-p.GetVar("coolY"))+3
        if x*x+y*y<=16*16 then return end
    end
    if danger=="fire" and time<quenchedUntil then return end
    if ward=="scorch" and danger=="fire" then
        ward=nil
        quenchedUntil=time+0.23
        for _,o in ipairs(objects) do
            if o.danger=="fire" and o.p.isactive and
               (o.p==p or (o.p.x-Player.x)^2+(o.p.y-Player.y)^2<=38^2) then o.p.Remove() end
        end
        Audio.PlaySound("blink",0.45)
        return
    end
    if ward=="chain" then
        ward=nil
        clearVolleys()
        if p.isactive then p.Remove() end
        Audio.PlaySound("dang",0.48)
        return
    end
    strike(danger=="trident")
end
strike=function(spear)
    local base=spear and 18 or 13
    local recovery=0.62
    local amount=Encounter.Call("ResolveAsgoreMagicHit",{spear and "red" or "fire",base,spear})
    local before=Player.hp
    Player.Hurt(amount,recovery,false,true)
    if Player.isHurting then
        Encounter.Call("AddAsgoreHate",{recovery,spear and "trident" or "fire",amount/base})
        if not spear and Player.hp<before then Encounter.Call("IgnitePlayer") end
    end
end
function EndingWave()
    Encounter.phaseTwoClearSoulWave=nil
    if lesson then
        lesson.remove()
        lesson=nil
        Encounter.phaseTwoLesson=false
    end
    setMode(nil)
    for _,o in ipairs(objects) do if o.p.isactive then o.p.Remove() end end
    objects={}
end
Encounter.phaseTwoClearSoulWave=EndingWave
