local frames = require "Animations/asgore_rescue_frames"
local root = "asgore_phase2/"
local fireOpacity = 0.58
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
    local fire, grip, sweep, soilMask
    local dirt = {}
    local exposure = 0
    local windupStart, windupLength, releaseAt, flowerAt
    local dodgeAt, dodgeTarget, stepSide = nil, nil, -1
    local cast, castAt, castDuration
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
        sweep=sprite(root.."strikes/reap0")
        sweep.SetPivot(0,1)
        sweep.Scale(2,2)
        sweep.MoveTo(326,394)
        sweep.alpha=0
        grip=sprite(root.."spark")
        grip.MoveTo(484,390)
        grip.alpha=0
        Arena.Show()
        NewAudio.PlayMusic("src","ASGORE_phase1_final",true,NewAudio.GetVolume("src"))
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
    function scene.dodge(target)
        dodgeAt,dodgeTarget=Time.time,target
        if target=="king" then stepSide=-stepSide end
        Audio.PlaySound(target=="king" and "toss" or "blink",0.36)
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
            body.Set(root.."casting/lift0")
            grip.alpha,sweep.alpha=0,0
        elseif action=="open" then
            tint("king")
            cast,castAt,castDuration=action,now,math.max(0.46,math.min(0.86,seconds or 0.72))
            body.Set(root.."casting/unfold")
            grip.alpha,sweep.alpha=0,0
        elseif action=="burrow" or action=="surface" then
            tint("flower")
            soilFrom=soilDepth(now)
            soilTo=action=="burrow" and 1 or 0
            soilAt,soilDuration,dirtAt=now,math.max(0.12,math.min(0.65,seconds or 0.32)),now
        elseif action=="reset" then
            cast,windupStart,releaseAt,dodgeAt,dodgeTarget,dirtAt,soilAt=nil,nil,nil,nil,nil,nil,nil
            soilFrom,soilTo=0,0
            tint(nil)
            body.Set(tile("poses",14))
            body.MoveTo(173,232)
            flower.Set(root.."flower")
            flower.MoveToAbs(170,228)
            grip.alpha,sweep.alpha=0,0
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
    local function dodgeOffset(now)
        local t=dodgeAt and now-dodgeAt or 1
        local out=dodgeAt and ease(t/0.16)*(1-ease((t-0.42)/0.38)) or 0
        local depth=soilDepth(now)
        local burst=dirtAt and now-dirtAt or 1
        if dodgeAt and dodgeTarget=="flower" then
            depth=math.max(depth,out)
            burst=math.min(burst,t<0.44 and t or t-0.44)
        end
        flower.MoveToAbs(170,228-pixel(84*depth))
        for i,mote in ipairs(dirt) do
            local age=burst-(i%3)*0.024
            if age>=0 and age<0.24 then
                local side=i%2==0 and 1 or -1
                mote.MoveTo(170+side*pixel(4+age*(44+i*4)),228+pixel(age*(88+i*3)-age*age*395))
                mote.alpha=1
            else mote.alpha=0 end
        end
        if dodgeAt and t>=0.80 then dodgeAt=nil end
        if dodgeAt and dodgeTarget=="king" then
            return stepSide*pixel(48*out),pixel(5*math.sin(math.pi*out))
        end
        return 0,0
    end
    function scene.spear(action,seconds)
        if action=="windup" then windupStart,windupLength=Time.time,seconds
        else releaseAt,windupStart=Time.time,nil end
    end
    function scene.finishDefense()
        scene.cue("reset")
        UI.Hide(true)
        stage, elapsed, page = "ending", 0, 1
        endCaption()
        for _,mote in ipairs(dirt) do mote.Remove() end
        grip.Remove()
        sweep.Remove()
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
            local breathing = math.floor(elapsed*1.6)%4 == 2
            local now=Time.time
            local pose,dx=breathing and 15 or 14,0
            local gesture=castCel(now)
            grip.alpha,sweep.alpha=0,0
            if not gesture and windupStart then
                local t=math.min(1,(now-windupStart)/windupLength)
                pose,dx=t<0.44 and 13 or 12,t<0.44 and -2 or -12
                grip.Scale(t<0.66 and 1 or 2,t<0.66 and 1 or 2)
                grip.MoveTo(484,t<0.44 and 388 or 384)
                grip.alpha=0.40+0.6*t
            elseif not gesture and releaseAt and now-releaseAt<0.26 then
                pose,dx=13,now-releaseAt<0.09 and 5 or 1
                local name=root.."strikes/reap"..math.min(4,math.floor((now-releaseAt)*20))
                if sweep.spritename~=name then sweep.Set(name) end
                sweep.alpha=1
            end
            local step, lift = dodgeOffset(now)
            if step~=0 then pose=13 end
            local celName = gesture and root.."casting/"..gesture or tile("poses",pose)
            if body.spritename~=celName then body.Set(celName) end
            body.MoveTo(173+dx+step,232+lift)
            local face=root..(elapsed%3.1 < 0.12 and "flower_blink" or "flower")
            if flower.spritename~=face then flower.Set(face) end
        end
    end
    return scene
end
