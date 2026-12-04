local frames = require "Animations/asgore_rescue_frames"
local root = "asgore_phase2/"
local fireOpacity = 0.58
local guardSlash = {"UI/Battle/spr_slice_o_0", "UI/Battle/spr_slice_o_1", "UI/Battle/spr_slice_o_2"}
-- World coordinates of the exposed shaft between the two gauntlets in guard/brace.
local blockX, blockY = 349, 368
-- One heavy breath spans 48 cels; two waves travel through the cape in that time.
local breathCelTime = 0.075
local stemFrames = {"flower","idle/flowerRight","idle/flowerTip","idle/flowerRight",
                    "flower","idle/flowerLeft","idle/flowerDip","idle/flowerLeft"}
local words = {
    ru = {
        flower="Флауи", king="Азгор",
        "Я слышу вас.[w:8] Всех шестерых.",
        "Ещё шаг назад, король, и раздавишь своего спасителя.",
        "Прости, цветочек.[w:8] Прикрой их снизу. Я останусь здесь.",
        win="После двадцатого взмаха в зале слышно только дыхание Азгора. В стекле горят шесть огней.",
        farewell="Я всё ещё здесь, дитя.",
        saved="СОХРАНЕНО", ready="ВТОРАЯ ФАЗА"
    },
    en = {
        flower="Flowey", king="Asgore",
        "I can hear you.[w:8] All six of you.",
        "One more step back, king, and you'll squash the guy who saved you.",
        "Oh. Forgive me, little flower.[w:8] Watch over them from below. I'll stay here.",
        win="After the twentieth swing, all you hear is Asgore breathing. Six lights shine behind the glass.",
        farewell="I'm still here, child.",
        saved="FILE SAVED", ready="PHASE TWO"
    }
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
    local fire, soilMask, soil
    local dirt, glint = {}, {}
    local exposure = 0
    local preparations, swing, flowerAt = {}
    local dodgeAt, dodgeTarget, impactAt
    local cast, castAt, castDuration
    local idleStarted
    local soilAt, soilFrom, soilTo, soilDuration = nil, 0, 0, 0
    local dirtAt
    local saved = false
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
        end
        flower.Scale(scale,scale)
        flower.MoveToAbs(x,y)
    end
    local function endCaption()
        if caption and caption.isactive then caption.Remove() end
        caption = nil
    end
    local function line(lang, speaker, message, voice)
        endCaption()
        local prefix = speaker and (speaker .. "\n") or ""
        caption = makeText("[font:uidialog][effect:none][voice:"..voice.."]"..prefix..message,24,60,780,0.75)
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
            local glass = capsules[i] or sprite(tile("capsules",p[1]))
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
        NewAudio.PlayMusic("src","ASGORE_phase2",true,NewAudio.GetVolume("src"))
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
            capsules[i] = sprite(tile("capsules",p[1]))
            cel(capsules[i],"capsules",p)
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
            body.Set(root.."guard/raise1")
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
    local function tint(active)
        local light,shadow={255,255,255},{146,130,158}
        body.color32=active=="flower" and shadow or light
        flower.color32=active=="king" and shadow or light
    end
    function scene.cue(action,seconds)
        if stage~="battle" then return end
        local now=Time.time
        if action=="king" or action=="flower" then
            tint(action)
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
            clearDefense()
            cast,preparations,swing,dirtAt,soilAt=nil,{},nil,nil,nil
            soilFrom,soilTo=0,0
            tint(nil)
            if not idleStarted then body.Set(tile("poses",14)) end
            body.MoveTo(173,232)
            flower.Set(root.."flower")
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
            if t<0.042 then return "raise1" end
            if t<0.09 then return "raise2" end
            if t<0.15 then return "catch" end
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
        if t<0.31 then return "catch" end
        if t<0.39 then return "raise2" end
        if t<0.48 then return "raise1" end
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
        local cycle=elapsed%3.2
        local face=stemFrames[1+math.floor(cycle/0.4)]
        if cycle>=0.58 and cycle<0.68 then face="idle/flowerBlink" end
        if depth>0 then face=emerging and "burrow/peek" or "burrow/tuck" end
        local name=root..face
        if flower.spritename~=name then flower.Set(name) end
        flower.MoveToAbs(170,228-pixel(96*depth))
        flower.alpha=depth>=0.99 and 0 or 1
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
                p.idle=tonumber(body.spritename:match("/idle/king(%d+)$"))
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
            if p.idle then return root.."idle/king"..(math.floor(p.idle+p.steps*t+0.5)%48) end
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
    function scene.finishDefense()
        idleStarted=nil
        scene.cue("reset")
        UI.Hide(true)
        stage, elapsed, page = "ending", 0, 1
        endCaption()
        for _,mote in ipairs(dirt) do mote.Remove() end
        for _,ray in ipairs(glint) do ray.Remove() end
        soil.Remove()
        Arena.Hide()
        Player.sprite.alpha=0
        NewAudio.Stop("src")
        Audio.PlaySound("asgore_intro_bell",0.5)
        State("ASGORESOULS")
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
        elseif stage == "talk" or stage == "ending" then
            if stage == "talk" then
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
                end
                if t<1 then return end
            end
            if caption and not caption.isactive then page=page+1; caption=nil end
            if stage == "ending" and page > 2 then State("DONE"); return end
            if stage == "talk" and page > 3 then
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
                if stage=="ending" then
                    line(lang,page==2 and w.king or nil,page==1 and w.win or w.farewell,
                         page==1 and "none" or enemies[1].voice)
                else
                    local isFlower = page==2
                    line(lang,isFlower and w.flower or w.king,w[page],isFlower and "v_flowey" or enemies[1].voice)
                end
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
            local guard=guardCel(now)
            local gesture=not guard and castCel(now)
            local strike=not guard and not gesture and strikeCel(now)
            local celName = guard and root.."guard/"..guard or gesture and root.."casting/"..gesture
                            or strike
            if celName then
                idleStarted=nil
            else
                idleStarted=idleStarted or now
                local frame=math.floor((now-idleStarted)/breathCelTime)
                -- Lower the hand onto the planted shaft before joining the exhale at cel 27.
                celName=frame<4 and root.."idle/kingSettle"..frame or root.."idle/king"..((27+frame-4)%48)
            end
            if body.spritename~=celName then body.Set(celName) end
            body.MoveTo(173,232)
            updateFlower(now)
        end
    end
    return scene
end
