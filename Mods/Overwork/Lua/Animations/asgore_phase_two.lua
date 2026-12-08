local frames = require "Animations/asgore_rescue_frames"
local root = "asgore_phase2/"
local fireOpacity = 0.58
-- Vertical offsets in source pixels. Hold the extremes as each SOUL changes direction.
local soulOffsets = {0,1,2,3,3,3,2,1,0,-1,-2,-3,-3,-3,-2,-1}
local guardSlash = {"UI/Battle/spr_slice_o_0", "UI/Battle/spr_slice_o_1", "UI/Battle/spr_slice_o_2"}
local playerSlash = {guardSlash[1], guardSlash[2], guardSlash[3],
                     "UI/Battle/spr_slice_o_3", "UI/Battle/spr_slice_o_4", "UI/Battle/spr_slice_o_5"}
-- World coordinates of the exposed shaft between the two gauntlets in guard/brace.
local blockX, blockY = 349, 368
local guardLift = {"lift", "raise1", "turn", "raise2", "reach", "catch", "close"}
-- The strike lands about 0.25 s after the guard goes up. If the engine never
-- reports it, the guard (or Flowey's duck) plays out on its own after this.
local impactTimeout = 1.2
-- One heavy breath spans 48 cels; two waves travel through the cape in that time.
local breathCelTime = 0.075
local stemFrames = {"flower","idle/flowerRight","idle/flowerTip","idle/flowerRight",
                    "flower","idle/flowerLeft","idle/flowerDip","idle/flowerLeft"}
local waryStemFrames = {"idle/flowerWaryRest","idle/flowerWaryLean","idle/flowerWaryLow","idle/flowerWaryLow",
                        "idle/flowerWaryLean","idle/flowerWaryRest","idle/flowerWaryRest","idle/flowerWaryLean"}
-- Offset of the face on each swaying stem, in source pixels relative to flower.png.
local faceOffsets = {
    ["idle/flowerRight"]={2,1}, ["idle/flowerBlink"]={2,1}, ["idle/flowerTip"]={3,0},
    ["idle/flowerLeft"]={-2,0}, ["idle/flowerDip"]={-1,-1},
    ["idle/flowerWaryRest"]={1,-1}, ["idle/flowerWaryLean"]={3,-2},
    ["idle/flowerWaryLow"]={4,-3}, ["idle/flowerWaryBlink"]={4,-3}
}
local words = {
    ru = {
        "Рано обрадовался, человек.[w:8] Я ещё на ногах.",
        "Тогда не стой столбом, король. Он ждать не станет.",
        "Я тоже не стану.",
        saved="СОХРАНЕНО", ready="ВТОРАЯ ФАЗА"
    },
    en = {
        "Don't celebrate yet, human.[w:8] I'm still on my feet.",
        "Then don't just stand there, King. They won't wait.",
        "Neither will I.",
        saved="FILE SAVED", ready="PHASE TWO"
    }
}

local ending = {
    {ru="Ты снова заносишь оружие. Флауи замечает замах.", en="You raise your weapon again. Flowey sees it coming."},
    {action="shield"},
    {speaker="flower", face="afraid", ru="Король, пригнись!", en="King, duck!"},
    -- A long pause after the first cut lets the player see him hold his ground.
    -- Each entry aims at the previous pose, then leaves a lower silhouette.
    {action="slash", wound="startled",   x=0,   height=50, cel=0.10,  rest=0.70, shock=true},
    {action="slash", wound="bend1",      x=-2,  height=48, cel=0.085, rest=0.33, petal=-1},
    {action="slash", wound="bend2",      x=-6,  height=44, cel=0.080, rest=0.23},
    {action="slash", wound="bend3",      x=0,   height=37, cel=0.080, rest=0.37, fall=true},
    {action="slash", wound="buckled",    x=-9,  height=33, cel=0.070, rest=0.17, petal=1},
    {action="slash", wound="torn",       x=-5,  height=30, cel=0.065, rest=0.10},
    {action="slash", wound="foldedLeft", x=-12, height=29, cel=0.060, rest=0.10},
    {action="slash", wound="flutter",    x=-15, height=27, cel=0.060, rest=0.16, petal=-1},
    {action="slash", wound="stoop",      x=-10, height=26, cel=0.065, rest=0.58},
    {action="slash", wound="struckLow",  x=-15, height=22, cel=0.065, rest=0.82, final=true},
    {action="reach"},
    {speaker="flower", voice="v_asriel_memory", pose="recognize", bloom="lastLook", ru="Папа.", en="Dad."},
    {action="dust", ru="Азриэль?[w:12] Я здесь. Я держу тебя.", en="Asriel?[w:12] I'm here. I've got you."},
    {speaker="king", ru="Сынок?..", en="Son?.."},
    {speaker="king", ru="Ты ведь всё это время стоял рядом.", en="You were right beside me all this time."},
    {action="rise"},
    {speaker="king", ru="А я всё звал тебя цветком.", en="And I kept calling you flower."},
    {speaker="king", ru="Человек.[w:12] Ты ответишь за него.", en="Human.[w:12] You will answer for him."},
    {action="collapse"},
    {action="warMemory"},
    {action="afterDust"}
}
-- The fallen bloom rests just beyond the nearest gauntlet.
local shieldX, floorY = 264, 228
local riseFrames = {root.."ending/bow"}
for i=1,12 do riseFrames[#riseFrames+1]=root..("ending/rise/%02d"):format(i) end
riseFrames[#riseFrames+1]=root.."ending/standing"
local collapseSounds = {
    {8,"bwoar",0.48}, {35,"hammerhit",0.72}, {49,"Boom",0.58}, {63,"heavydamage",0.46}
}

local function makeText(message, x, y, width, scale)
    local text = CreateText(message, {x,y}, width, "Top")
    text.HideBubble()
    text.Scale(scale, scale)
    return text
end

return function(saveCheckpoint)
    local scene = {}
    local stage, elapsed, page, lastLang, caption, star
    local body, fx, flower, hall, capsules = nil, nil, nil, nil, {}
    local glassX = {24,67,110,616,573,530}
    local glassY = 298
    local soulsJoinedAt
    local kingIdle = root.."idle/king"
    local fire, soilMask, soil
    local dirt, glint = {}, {}
    local exposure = 0
    local preparations, swing, flowerAt = {}
    local bluePose
    local dodgeAt, dodgeTarget, impactAt
    local cast, castAt, castDuration
    local idleStarted
    local faceLayer, expression, expressionAt, speaking
    local soilAt, soilFrom, soilTo, soilDuration = nil, 0, 0, 0
    local dirtAt
    local saved = false
    local trident, droppedAt
    local whiteout, collapseCue, warMemory, wakeAt
    local function sprite(name)
        return CreateSprite(name, "BelowArena")
    end
    local function tile(group, n)
        return root .. group .. ("/%03d"):format(n-1)
    end
    local function cel(s, group, p)
        if not p then s.alpha = 0; return end
        local name = tile(group,p[1])
        if s.spritename ~= name then s.Set(name) end
        s.SetPivot(0,1)
        s.Scale(2,2)
        s.MoveTo(4+2*p[2],464-2*p[3])
        s.alpha = 1
    end
    local function createCapsule(p)
        local base = tile("capsules",p[1])
        local glass = sprite(base)
        cel(glass,"capsules",p)
        local cels = {}
        for i,offset in ipairs(soulOffsets) do
            cels[i] = offset == 0 and base or base.."_"..offset
        end
        glass.SetAnimation(cels,0.25)
        return glass
    end
    function scene.midpoint()
        soulsJoinedAt = Time.time
        kingIdle = root.."idle/kingTired"
        idleStarted = nil
    end
    local function showFlower(x,y,scale)
        if not flower then
            soil=sprite(root.."burrow/soil")
            soil.Scale(2,2)
            soil.MoveTo(x,228)
            soil.alpha=0
            soilMask=sprite("px")
            soilMask.Scale(100,96)
            soilMask.MoveTo(x,228+48)
            soilMask.alpha=0
            soilMask.Mask("box")
            flower=sprite(root.."flower")
            flower.SetParent(soilMask)
            flower.SetPivot(0.5,0)
            faceLayer=sprite(root.."faces/watch_rest")
            faceLayer.SetParent(soilMask)
            faceLayer.SetPivot(0.5,0)
            faceLayer.Scale(2,2)
            faceLayer.alpha=0
        end
        flower.Scale(scale,scale)
        flower.MoveToAbs(x,y)
    end
    -- Before a coloured swing the king sinks into a silhouette and a star
    -- flashes in his eye, as in the first phase (Libraries/ColoredSwing.lua).
    local bodyTint={255,255,255}
    local darkAt,darkFor
    local eyeFlashes={}
    local eyeFrames={"asgore_phase1/attack/normal_eyeflash1","asgore_phase1/attack/normal_eyeflash2",
        "asgore_phase1/attack/normal_eyeflash3","asgore_phase1/attack/normal_eyeflash3",
        "asgore_phase1/attack/normal_eyeflash4","asgore_phase1/attack/normal_eyeflash5","empty"}
    local eyeTints={still={0.25,1.0,1.0},move={1.0,0.65,0.0}}
    local eyeSide=1
    local function flashEye(kind)
        eyeSide=-eyeSide
        local star=CreateSprite(eyeFrames[1],"Top")
        star.Scale(1.5,1.5)
        star.color=eyeTints[kind] or eyeTints.still
        star.MoveTo(173+(eyeSide<0 and 176 or 188),232+171)
        star.loopmode="ONESHOTEMPTY"
        star.SetAnimation(eyeFrames,0.045)
        eyeFlashes[#eyeFlashes+1]={sprite=star,at=Time.time}
    end
    local function applyDarkness(now)
        for i=#eyeFlashes,1,-1 do
            local flash=eyeFlashes[i]
            if now-flash.at>0.5 then
                if flash.sprite.isactive then flash.sprite.Remove() end
                table.remove(eyeFlashes,i)
            end
        end
        local f=0
        if darkAt then
            local t=now-darkAt
            if t<0.06 then f=t/0.06 elseif t<darkFor then f=1 else f=1-(t-darkFor)/0.22 end
            if f<=0 then darkAt,f=nil,0 end
        end
        local keep=1-0.9*f
        body.color32={math.floor(bodyTint[1]*keep+0.5),math.floor(bodyTint[2]*keep+0.5),
                      math.min(255,math.floor(bodyTint[3]*keep+0.5)+math.floor(10*f))}
    end
    local function tint(active)
        local light,shadow={255,255,255},{146,130,158}
        bodyTint=active=="flower" and shadow or light
        body.color32=bodyTint
        flower.color32=active=="king" and shadow or light
        faceLayer.color32=flower.color32
    end
    function scene.expression(mood, talks)
        local wasActive=expression~=nil
        expression, expressionAt, speaking = mood, Time.time, talks
        if not faceLayer then return end
        if mood then
            tint(talks and "flower" or "king")
        else
            faceLayer.alpha=0
            if wasActive and flower.isactive then tint(nil) end
        end
    end
    function scene.finishLine()
        speaking=false
    end
    local function drawExpression(mood, age, talks, offset, blink)
        -- Two syllables and a pause keep the lips from flapping on a fixed beat.
        local beat=age%0.69
        local frame="rest"
        if blink or (blink==nil and age%2.85>2.72) then
            frame="blink"
        elseif talks and (beat<0.12 or (beat>=0.25 and beat<0.42)) then
            frame="accent"
        end
        local name=root.."faces/"..mood.."_"..frame
        if faceLayer.spritename~=name then faceLayer.Set(name) end
        faceLayer.MoveToAbs(flower.absx+(offset and offset[1]*2 or 0),flower.absy+(offset and offset[2]*2 or 0))
        faceLayer.alpha=flower.alpha
    end
    local function endCaption()
        if caption and caption.isactive then caption.Remove() end
        caption = nil
    end
    local function line(lang, message, voice)
        endCaption()
        caption = makeText("[font:uidialog][effect:none][voice:"..voice.."]"..message,24,60,780,0.75)
        caption.progressmode = "manual"
        lastLang = lang
    end
    local function showHall()
        if hall then return end
        hall=CreateSprite(root.."hall","BelowUI")
        hall.Scale(2,2)
        hall.MoveTo(320,240)
        local cels={}
        for f=0,31 do cels[#cels+1]=root..("fire/%02d"):format(f) end
        fire=CreateSprite(cels[1],"BelowUI")
        fire.Scale(2,2)
        fire.MoveTo(320,240)
        fire.alpha=fireOpacity
        fire.SetAnimation(cels,0.125)
    end
    local function openFight()
        stage, elapsed = "battle", 0
        endCaption()
        if star then star.Remove(); star = nil end
        if fx then fx.Remove(); fx = nil end
        showHall()
        hall.alpha,fire.alpha=1,fireOpacity
        if not body then body = sprite(tile("poses",14)) end
        body.Set(tile("poses",14))
        body.SetPivot(0,0)
        body.Scale(2,2)
        body.MoveTo(173,232)
        showFlower(170,228,2)
        for i,p in ipairs(frames.capsules) do
            local glass = capsules[i] or createCapsule(p)
            glass.SetPivot(0.5,0.5)
            glass.Scale(2,2)
            glass.MoveTo(glassX[i],glassY)
            glass.alpha = 1
            capsules[i] = glass
        end
        for i=1,6 do
            local mote=sprite("px")
            mote.Scale(i%3==0 and 4 or 2,2)
            mote.color32=i%2==0 and {119,101,135} or {79,66,92}
            mote.alpha=0
            dirt[i]=mote
        end
        for i=1,2 do
            local ray=CreateSprite("px","Top")
            ray.MoveTo(blockX,blockY)
            ray.color32=i==1 and {255,255,255} or {255,225,147}
            ray.alpha=0
            glint[i]=ray
        end
        Arena.Show()
        UI.Hide(false)
        Player.sprite.alpha=1
        OpenPhaseTwoMenu()
    end
    function scene.start(resume)
        UI.Hide(true)
        UI.background.alpha = 0
        Arena.Hide()
        Player.sprite.alpha = 0
        if resume then openFight(); return end
        stage, elapsed, page = "rescue", 0, 1
        showHall()
        hall.alpha,fire.alpha=0,0
        body = sprite("empty")
        for i,p in ipairs(frames.capsules) do
            capsules[i] = createCapsule(p)
            capsules[i].alpha = 0
        end
        fx = sprite("empty")
        NewAudio.Stop("src")
        Audio.PlaySound("asgore_soul_rescue",0.86)
        State("ASGORESOULS")
    end
    local function clearDefense()
        if dodgeTarget=="king" then
            Player.ResetAttackAnim()
            enemies[1].Call("SetSliceAnimOffset",{0,0})
        end
        dodgeAt,dodgeTarget,impactAt=nil,nil,nil
        for _,ray in ipairs(glint) do ray.alpha=0 end
    end
    function scene.isDodging()
        return dodgeTarget ~= nil
    end
    function scene.dodge(target)
        clearDefense()
        dodgeAt,dodgeTarget=Time.time,target
        if target=="king" then
            local enemy=enemies[1]
            local anchor=enemy.monstersprite
            local cx=anchor.absx+(0.5-anchor.xpivot)*anchor.width*anchor.xscale
            local cy=anchor.absy+(0.5-anchor.ypivot)*anchor.height*anchor.yscale
            enemy.Call("SetSliceAnimOffset",{blockX-cx,blockY+10-cy})
            Player.SetAttackAnim(guardSlash,0.075)
            body.Set(root.."guard/"..guardLift[1])
            Audio.PlaySound("toss",0.32)
        else
            dirtAt=Time.time
            Audio.PlaySound("blink",0.32)
        end
    end
    function scene.impact(target)
        if dodgeTarget~=target or impactAt then return end
        impactAt=Time.time
        if target=="king" then
            body.Set(root.."guard/recoil")
            Audio.PlaySound("hammerhit",0.62)
        else
            dirtAt=impactAt+0.20
        end
    end
    local function ease(t)
        t=math.max(0,math.min(1,t))
        return t*t*(3-2*t)
    end
    local function pixel(v) return 2*math.floor(v*0.5+0.5) end
    local function soilDepth(now)
        if not soilAt then return soilTo end
        local t=math.min(1,(now-soilAt)/soilDuration)
        if t>=1 then soilAt=nil; return soilTo end
        return soilFrom+(soilTo-soilFrom)*ease(t)
    end
    function scene.cue(action,seconds)
        if stage~="battle" then return end
        local now=Time.time
        if action=="shieldFlower" then
            cast,preparations,swing=nil,{},nil
            soilFrom,soilTo,soilAt,dirtAt=0,0,nil,nil
            if dodgeTarget=="flower" then clearDefense() end
            tint("flower")
        elseif action=="shieldEnd" then
            tint(nil)
        elseif action=="blueDrive" then
            bluePose=seconds and root.."attacks/drive"..seconds
        elseif action=="duet" then
            tint(nil)
        elseif action=="king" or action=="flower" then
            tint(action)
        elseif action=="silhouetteStill" or action=="silhouetteMove" then
            darkAt,darkFor=now,math.max(0.3,(seconds or 0.8)-0.1)
            flashEye(action=="silhouetteMove" and "move" or "still")
        elseif action=="fist" then
            tint("king")
            cast,castAt,castDuration=action,now,math.max(0.14,math.min(0.42,(seconds or 2)*0.22))
            preparations,swing={},nil
            body.Set(root.."casting/lift0")
            body.MoveTo(173,232)
        elseif action=="open" then
            tint("king")
            cast,castAt,castDuration=action,now,math.max(0.46,math.min(0.86,seconds or 0.72))
            preparations,swing={},nil
            body.Set(root.."casting/unfold")
            body.MoveTo(173,232)
        elseif action=="burrow" or action=="surface" then
            tint("flower")
            soilFrom=soilDepth(now)
            soilTo=action=="burrow" and 1 or 0
            soilAt,soilDuration,dirtAt=now,math.max(0.12,math.min(0.65,seconds or 0.32)),now
        elseif action=="reset" then
            body.alpha=1
            bluePose=nil
            scene.expression(nil)
            clearDefense()
            cast,preparations,swing,dirtAt,soilAt=nil,{},nil,nil,nil
            soilFrom,soilTo=0,0
            tint(nil)
            if not idleStarted then body.Set(tile("poses",14)) end
            body.MoveTo(173,232)
            flower.Set(root..(soulsJoinedAt and waryStemFrames[1] or "flower"))
            flower.MoveToAbs(170,228)
            flower.alpha,soil.alpha=1,0
            for _,mote in ipairs(dirt) do mote.alpha=0 end
        end
    end
    local function castCel(now)
        if not cast then return end
        local t=(now-castAt)/castDuration
        if cast=="fist" then
            if t<1 then return "lift"..math.min(4,math.floor(t*5)) end
            return "burn"..(math.floor((now-castAt-castDuration)*12)%6)
        end
        if t<0.065 then return "unfold" end
        if t<0.47 then return "open" end
        if t<1 then return "lower"..math.min(3,math.floor((t-0.47)*4/0.53)) end
        cast=nil
    end
    local function guardCel(now)
        if dodgeTarget~="king" then return end
        if not impactAt then
            local t=now-dodgeAt
            if t<0.15 then return guardLift[1+math.floor(t/0.15*#guardLift)] end
            return "brace"
        end
        local t=now-impactAt
        local size=math.max(0,1-t/0.10)
        for i,ray in ipairs(glint) do
            local length=math.max(2,pixel((i==1 and 18 or 12)*size))
            ray.Scale(i==1 and length or 2,i==1 and 2 or length)
            ray.alpha=size>0 and 1 or 0
        end
        if t<0.08 then return "recoil" end
        if t<0.16 then return "recover" end
        if t<0.24 then return "brace" end
        if t<0.48 then return guardLift[#guardLift-math.floor((t-0.24)/0.24*#guardLift)] end
        clearDefense()
    end
    local function updateFlower(now)
        local depth=soilDepth(now)
        local burst=dirtAt and now-dirtAt or 1
        local emerging=soilTo==0
        if dodgeTarget=="flower" then
            local t=now-dodgeAt
            emerging=impactAt and now-impactAt>=0.20
            local duck=ease(t/0.13)
            if emerging then duck=1-ease((now-impactAt-0.20)/0.38) end
            depth=math.max(depth,duck)
            if emerging and duck==0 then clearDefense() end
        end
        local face
        if soulsJoinedAt then
            local cycle=(now-soulsJoinedAt)%4
            face=waryStemFrames[1+math.floor(cycle/0.5)]
            if (cycle>=1.04 and cycle<1.14) or (cycle>=1.30 and cycle<1.40) then
                face="idle/flowerWaryBlink"
            end
        else
            local cycle=elapsed%3.2
            face=stemFrames[1+math.floor(cycle/0.4)]
            if cycle>=0.58 and cycle<0.68 then face="idle/flowerBlink" end
        end
        if depth>0 then face=emerging and "burrow/peek" or "burrow/tuck" end
        local name=root..face
        if flower.spritename~=name then flower.Set(name) end
        flower.MoveToAbs(170,228-pixel(96*depth))
        flower.alpha=depth>=0.99 and 0 or 1
        local mood=expression or (soulsJoinedAt and "grin")
        if mood and depth==0 then
            local age=now-(expression and expressionAt or soulsJoinedAt)
            local blink=face=="idle/flowerWaryBlink" or face=="idle/flowerBlink"
            drawExpression(mood,age,speaking,faceOffsets[face],blink)
        else
            faceLayer.alpha=0
        end
        soil.alpha=depth>0.08 and 1 or 0
        for i,mote in ipairs(dirt) do
            local age=burst-(i%3)*0.024
            if age>=0 and age<0.24 then
                local side=i%2==0 and 1 or -1
                mote.MoveTo(170+side*pixel(4+age*(44+i*4)),228+pixel(age*(88+i*3)-age*age*395))
                mote.alpha=1
            else mote.alpha=0 end
        end
    end
    -- The staff rises straight off the stone. Its ferrule returns to the sole line on cel 24.
    local raised, contact, braced, rest = 16, 24, 32, 48
    local function between(first,last,t)
        return first+(last-first)*math.min(1,math.max(0,t))
    end
    local function stampCel(frame,repeatLift)
        local series=repeatLift and "again" or "stamp"
        return root.."groundstrike/"..series..math.floor(frame+0.5)
    end
    local function settleFrame(now)
        local age=now-swing
        if age<0.17 then return between(contact,braced,age/0.17) end
        return between(braced,rest,(age-0.17)/0.42)
    end
    local function beginWindup(p,now)
        p.at=now
        p.duration=math.max(0.001,p.due-now)
        p.bridge=0
        if not p.reprise then
            if swing then
                p.from=settleFrame(now)
                p.bridge=math.min((rest-p.from)*0.022,p.duration*0.36)
            else
                p.idle=tonumber(body.spritename:match("^"..kingIdle.."(%d+)$"))
                if p.idle then
                    p.steps=(27-p.idle+24)%48-24
                    p.bridge=math.min(math.abs(p.steps)*0.017,0.19,p.duration*0.24)
                end
            end
        end
        swing=nil
    end
    function scene.spear(action,seconds,style)
        if stage~="battle" then return end
        local now=Time.time
        cast=nil
        if action=="release" then
            for i,p in ipairs(preparations) do
                if p.style==style and p.due<=now+Time.dt+0.001 then
                    table.remove(preparations,i)
                    break
                end
            end
            swing=now
            body.Set(stampCel(contact))
        else
            local due=now+seconds
            for _,p in ipairs(preparations) do
                if p.style==style and math.abs(p.due-due)<0.001 then return end
            end
            preparations[#preparations+1]={style=style,due=due,reprise=action=="repeat"}
        end
    end
    local function strikeCel(now)
        local p=preparations[1]
        if p and not p.at and (not swing or now-swing>=0.15 or p.reprise) then
            beginWindup(p,now)
        end
        if swing then
            local frame=settleFrame(now)
            if frame<rest then return stampCel(frame) end
            swing=nil
            idleStarted=now-4*breathCelTime
        end
        if not p or not p.at then return end
        local age=now-p.at
        if p.reprise then
            -- The second tap starts in the braced pose, at half the height of the first.
            return stampCel(math.min(14,between(0,15,age/p.duration)),true)
        end
        if age<p.bridge then
            local t=age/p.bridge
            if p.idle then return kingIdle..(math.floor(p.idle+p.steps*t+0.5)%48) end
            return stampCel(between(p.from,rest,t))
        end
        local duration=math.max(0.001,p.duration-p.bridge)
        local drop=math.min(0.15,duration*0.40)
        local elapsed=age-p.bridge
        if elapsed<duration-drop then
            return stampCel(between(0,raised,elapsed/(duration-drop)))
        end
        -- Only the actual release callback draws contact and starts the stone flecks.
        return stampCel(math.min(contact-1,between(raised,contact,(elapsed-duration+drop)/drop)))
    end
    local function idleCel(now)
        idleStarted=idleStarted or now
        local frame=math.floor((now-idleStarted)/breathCelTime)
        -- Lower the hand onto the planted shaft before joining the exhale at cel 27.
        return frame<4 and root.."idle/kingSettle"..frame or kingIdle..((27+frame-4)%48)
    end
    function scene.finishDefense()
        scene.cue("reset")
        body.Set(idleCel(Time.time))
        UI.Hide(true)
        stage, elapsed, page = "ending", 0, 1
        endCaption()
        for _,mote in ipairs(dirt) do
            mote.alpha=0
            mote.color32={255,255,255}
            mote.Scale(2,2)
        end
        for _,ray in ipairs(glint) do ray.Remove() end
        flower.alpha=1
        flower.Set(root.."flower")
        flower.MoveToAbs(170,228)
        Arena.Hide()
        Player.sprite.alpha=0
        NewAudio.Stop("src")
        Audio.PlaySound("asgore_intro_bell",0.5)
        State("ASGORESOULS")
    end
    local function nextEndingBeat()
        scene.expression(nil)
        endCaption()
        page, elapsed = page+1, 0
    end
    local function updateEnding(lang)
        local beat = ending[page]
        if not beat then State("DONE"); return end
        if beat.face then
            if expression~=beat.face then scene.expression(beat.face,true) end
            drawExpression(expression,elapsed,not caption or not caption.lineComplete)
        end
        if idleStarted then
            local name=idleCel(Time.time)
            if body.spritename~=name then body.Set(name) end
        end
        if droppedAt then
            local age=Time.time-droppedAt
            local fall=math.min(1,age/0.55)
            local bounce=math.max(0,math.min(1,(age-0.55)/0.22))
            trident.rotation=90*fall*fall-5*math.sin(math.pi*bounce)
            trident.Scale(2-fall,2)
            if age>=0.55 and age-Time.dt<0.55 then Audio.PlaySound("hammerhit",0.48) end
            if age>=0.77 then droppedAt=nil end
        end
        if beat.action == "shield" then
            -- Only the disturbed soil crosses the floor. Flowey resurfaces in front of the king.
            local x=170+math.floor((shieldX-170)*ease((elapsed-0.23)/0.32)+0.5)
            local depth=ease(elapsed/0.23)*(1-ease((elapsed-0.55)/0.32))
            soil.MoveTo(x,floorY)
            soilMask.MoveTo(x,floorY+48)
            local pose=depth==0 and "flower" or elapsed<0.55 and "burrow/tuck" or "burrow/peek"
            if flower.spritename~=root..pose then flower.Set(root..pose) end
            flower.MoveToAbs(x,floorY-pixel(96*depth))
            flower.alpha=depth<1 and 1 or 0
            soil.alpha=depth>0.08 and 1 or 0
            if elapsed>=1.12 then
                soil.Remove()
                soilMask.Mask("off")
                nextEndingBeat()
            end
        elseif beat.action == "slash" then
            if beat.shock then
                local dim=ease(elapsed/0.4)
                hall.alpha=1-0.65*dim
                fire.alpha=fireOpacity*(1-0.85*dim)
                local shade=255-pixel(80*dim)
                body.color32={shade,shade,shade}
                for _,glass in ipairs(capsules) do glass.alpha=1-0.65*dim end
            end
            if not fx then
                fx=CreateSprite(playerSlash[1],"Top")
                fx.MoveTo(shieldX+beat.x,floorY+beat.height)
                fx.loopmode="ONESHOTEMPTY"
                fx.SetAnimation(playerSlash,beat.cel)
                Audio.PlaySound("slice",0.75)
            end
            local sinceHit=elapsed-2*beat.cel
            if sinceHit>=0 and flower.spritename~=root.."ending/"..beat.wound then
                flower.Set(root.."ending/"..beat.wound)
                Audio.PlaySound(beat.final and "heavydamage" or "hitsound",beat.final and 0.84 or 0.58)
                if beat.shock then
                    idleStarted=nil
                    body.Set(root.."ending/stunned")
                end
                if beat.petal then dirt[1].Set(root.."ending/loosePetal") end
            end
            if beat.fall and sinceHit>=0 then
                if not trident then
                    trident=sprite(root.."ending/trident")
                    trident.SetPivot(0.5,0)
                    trident.Scale(2,2)
                    trident.MoveTo(486,232)
                    trident.MoveBelow(body)
                    droppedAt=Time.time
                end
                local pose=sinceHit<0.12 and "buckle" or sinceHit<0.25 and "giveWay"
                           or sinceHit<0.39 and "impactKnees" or "stunnedKneel"
                if body.spritename~=root.."ending/"..pose then
                    body.Set(root.."ending/"..pose)
                    if pose=="impactKnees" then Audio.PlaySound("hammerhit",0.32) end
                end
            end
            if beat.petal and sinceHit>=0 then
                local t=math.min(1,sinceHit/0.38)
                local y=beat.height+10*t-(beat.height+8)*t*t
                dirt[1].MoveTo(shieldX+beat.x+beat.petal*pixel(12+28*t),floorY+pixel(y))
                dirt[1].alpha=t<1 and 1 or 0
            end
            if elapsed>=#playerSlash*beat.cel+beat.rest then
                if beat.petal then dirt[1].Set("px"); dirt[1].alpha=0 end
                fx.Remove()
                fx=nil
                nextEndingBeat()
            end
        elseif beat.action == "reach" then
            local recovery=ease(elapsed/0.82)
            hall.alpha=0.35+0.65*recovery
            fire.alpha=fireOpacity*(0.15+0.85*recovery)
            local shade=175+pixel(80*recovery)
            body.color32={shade,shade,shade}
            for _,glass in ipairs(capsules) do glass.alpha=0.35+0.65*recovery end
            local pose=elapsed<0.16 and "stunnedKneel" or elapsed<0.36 and "lowerPaws" or elapsed<0.68 and "reach" or "listen"
            if body.spritename~=root.."ending/"..pose then body.Set(root.."ending/"..pose) end
            if elapsed>=0.82 then nextEndingBeat() end
        elseif beat.action == "dust" then
            if not caption or lastLang~=lang then line(lang,beat[lang] or beat.en,enemies[1].voice) end
            if caption.isactive then caption.progressmode=elapsed<3.25 and "none" or "manual" end
            local pose=elapsed<1.6 and "weep" or "bow"
            if body.spritename~=root.."ending/"..pose then body.Set(root.."ending/"..pose) end
            if flower.isactive then
                if elapsed>=1.12 then
                    flower.Dust(true,true)
                    enemies[2].hp=0
                    for _,mote in ipairs(dirt) do mote.Remove() end
                elseif elapsed>=0.42 and flower.spritename~=root.."ending/eyesShut" then
                    flower.Set(root.."ending/eyesShut")
                end
            end
            if not caption.isactive then nextEndingBeat() end
        elseif beat.action == "rise" then
            -- His hands brace against his knees as the rear boot comes under the hip.
            local pose=riseFrames[math.min(#riseFrames,1+math.floor(elapsed/0.115))]
            if body.spritename~=pose then body.Set(pose) end
            if elapsed>=1.9 then nextEndingBeat() end
        elseif beat.action == "collapse" then
            local frame=math.min(95,math.floor(elapsed*12))
            local name=root..("collapse/%02d"):format(frame)
            if not fx then
                fx=CreateSprite(name,"Top")
                fx.Scale(2,2)
                fx.MoveTo(320,240)
                whiteout=CreateSprite("px","Top")
                whiteout.Scale(640,480)
                whiteout.MoveTo(320,240)
                collapseCue=1
            elseif fx.spritename~=name then
                fx.Set(name)
            end
            while collapseSounds[collapseCue] and frame>=collapseSounds[collapseCue][1] do
                local cue=collapseSounds[collapseCue]
                Audio.PlaySound(cue[2],cue[3])
                collapseCue=collapseCue+1
            end
            whiteout.alpha=ease((elapsed-6.15)/1.75)
            if elapsed>=8.38 then nextEndingBeat() end
        elseif beat.action == "warMemory" then
            if not warMemory then
                warMemory=require("Animations/asgore_war_memory")(whiteout,enemies[1].voice)
            end
            if warMemory(lang,Time.dt) then nextEndingBeat() end
        elseif beat.action == "afterDust" then
            if not wakeAt and elapsed>=0.75 then
                NewAudio.PlaySound("src","intro_noise",false,0.75)
                wakeAt=elapsed+NewAudio.GetTotalTime("src")+0.65
            end
            if wakeAt and elapsed>=wakeAt then
                phaseTwoRuinsReady=true
                State("DONE")
            end
        elseif caption and not caption.isactive then
            nextEndingBeat()
        elseif not caption or lastLang ~= lang then
            if beat.pose then body.Set(root.."ending/"..beat.pose) end
            if beat.bloom then flower.Set(root.."ending/"..beat.bloom) end
            local voice = beat.speaker=="king" and enemies[1].voice or beat.speaker=="flower" and "v_flowey" or "none"
            line(lang,beat[lang] or beat.en,beat.voice or voice)
        end
    end
    function scene.update(lang)
        local w = words[lang] or words.en
        elapsed = elapsed + Time.dt
        if stage == "rescue" then
            local f = math.floor(elapsed*24)
            hall.alpha=math.min(0.72,elapsed*0.68)
            fire.alpha=fireOpacity*0.5*ease((elapsed-3.6)/2.2)
            while frames.exposures[exposure+1] and frames.exposures[exposure+1][1] <= f do
                exposure = exposure+1
                local e = frames.exposures[exposure]
                cel(body,"poses",e[2])
                cel(fx,"effects",e[3])
                for i,s in ipairs(capsules) do
                    s.alpha = math.floor(e[4]/2^(i-1)) % 2
                end
            end
            if f >= 264 then
                stage, elapsed = "talk",0
                fx.alpha=0
                body.SetPivot(0,0)
                for _,glass in ipairs(capsules) do glass.SetPivot(0.5,0.5) end
            end
        elseif stage == "ending" then
            updateEnding(lang)
        elseif stage == "talk" then
            local t=math.min(1,elapsed/1.35)
            t=t*t*(3-2*t)
            local function track(a,b) return math.floor(a+(b-a)*t+0.5) end
            local last=frames.exposures[#frames.exposures][2]
            body.MoveTo(track(4+2*last[2],173),track(464-2*(last[3]+body.height),232))
            for i,p in ipairs(frames.capsules) do
                local glass=capsules[i]
                glass.MoveTo(track(4+2*p[2]+glass.width,glassX[i]),track(464-2*p[3]-glass.height,glassY))
            end
            hall.alpha,fire.alpha=0.72+0.28*t,fireOpacity*(0.5+0.5*t)
            if page>=2 then
                if not flowerAt then flowerAt=elapsed; Audio.PlaySound("spawn",0.40) end
                local entrance=ease((elapsed-flowerAt)/0.45)
                showFlower(170,228-pixel(82*(1-entrance)),2)
                local mood=page==2 and "glare" or "watch"
                if expression~=mood then scene.expression(mood,page==2) end
                drawExpression(mood,Time.time-expressionAt,page==2 and caption and not caption.lineComplete)
            end
            if t<1 then return end
            if caption and not caption.isactive then page=page+1; caption=nil end
            if page > 3 then
                Player.SetMaxHPShift(99,0,true,true,false)
                Player.hp = Player.maxhp
                saved = saveCheckpoint()
                stage,elapsed = "save",0
                star = sprite(root.."spark")
                star.MoveTo(484,390)
                star.Scale(2,2)
                Audio.PlaySound(saved and "saved" or "ding",0.72)
                lastLang=nil
                return
            end
            if not caption or lastLang~=lang then
                local isFlower = page==2
                line(lang,w[page],isFlower and "v_flowey" or enemies[1].voice)
            end
        elseif stage == "save" then
            if lastLang~=lang then
                endCaption()
                caption=makeText("[font:uidialog][instant][novoice]"..(saved and w.saved or w.ready),0,42,640,1)
                caption.progressmode="none"
                caption.x=math.floor((640-caption.GetTextWidth())/2)
                caption.color32={255,220,86}
                lastLang=lang
            end
            if elapsed >= 0.85 then openFight() end
        elseif stage == "battle" then
            local now=Time.time
            if dodgeTarget and not impactAt and now-dodgeAt>=impactTimeout then impactAt=now end
            local guard=guardCel(now)
            local gesture=not guard and castCel(now)
            local strike=not guard and not gesture and strikeCel(now)
            local celName = bluePose or guard and root.."guard/"..guard or gesture and root.."casting/"..gesture
                            or strike
            if celName then
                idleStarted=nil
            else
                celName=idleCel(now)
            end
            if body.spritename~=celName then body.Set(celName) end
            -- The wide drive cels pad the standing character by 56 source pixels on the left.
            body.MoveTo(bluePose and 61 or 173,232)
            applyDarkness(now)
            updateFlower(now)
        end
    end
    return scene
end
