local frames = require "Animations/asgore_rescue_frames"
local root = "asgore_phase2/"
local fireOpacity = 0.58
local guardSlash = {"UI/Battle/spr_slice_o_0", "UI/Battle/spr_slice_o_1", "UI/Battle/spr_slice_o_2"}
local playerSlash = {guardSlash[1], guardSlash[2], guardSlash[3],
                     "UI/Battle/spr_slice_o_3", "UI/Battle/spr_slice_o_4", "UI/Battle/spr_slice_o_5"}
-- World coordinates of the exposed shaft between the two gauntlets in guard/brace.
local blockX, blockY = 349, 368
-- One heavy breath spans 48 cels; two waves travel through the cape in that time.
local breathCelTime = 0.075
local stemFrames = {"flower","idle/flowerRight","idle/flowerTip","idle/flowerRight",
                    "flower","idle/flowerLeft","idle/flowerDip","idle/flowerLeft"}
local words = {
    ru = {
        flower="Флауи", king="Азгор",
        "Все шесть...[w:8] Вы меня заслонили.",
        "Ещё шаг назад, король, и раздавишь своего спасителя.",
        "Прости, цветочек.[w:8] Прикрой их снизу. Я останусь здесь.",
        saved="СОХРАНЕНО", ready="ВТОРАЯ ФАЗА",
        souls={"Голубая душа","Оранжевая душа","Синяя душа","Фиолетовая душа","Зелёная душа","Жёлтая душа"}
    },
    en = {
        flower="Flowey", king="Asgore",
        "All six of you...[w:8] You shielded me.",
        "One more step back, king, and you'll squash the guy who saved you.",
        "Oh. Forgive me, little flower.[w:8] Watch over them from below. I'll stay here.",
        saved="FILE SAVED", ready="PHASE TWO",
        souls={"Cyan SOUL","Orange SOUL","Blue SOUL","Purple SOUL","Green SOUL","Yellow SOUL"}
    }
}

local ending = {
    {ru="Ты снова заносишь оружие. Флауи замечает замах.", en="You raise your weapon again. Flowey sees it coming."},
    {action="shield"},
    {speaker="flower", ru="Пригнись!", en="Get down!"},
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
    {action="slash", wound="struckLow",  x=-15, height=22, cel=0.10,  rest=0.70},
    {action="gather"},
    {speaker="king", ru="Я здесь, цветочек. Больно?", en="I'm here, little flower. Does it hurt?"},
    {speaker="flower", ru="Ещё как. У тебя руки дрожат.", en="Yeah. Your hands are shaking."},
    {speaker="king", ru="Боюсь тебя уронить.", en="I'm afraid I'll drop you."},
    {speaker="flower", ru="Только не стряхивай с рук, ладно?", en="Just don't brush me off, okay?"},
    {soul=1, pose="listen", ru="Король? Вы нас слышите?", en="Your Majesty? Can you hear us?"},
    {soul=2, ru="Азгор, у вас на рукаве лепесток.", en="Asgore, there's a petal on your sleeve."},
    {soul=3, ru="Мы помним, как вы стучали по стеклу.", en="We remember how you tapped on the glass."},
    {soul=4, ru="Я всегда ждала второго стука.", en="I always waited for the second tap."},
    {soul=5, ru="Теперь наша очередь. Слышите?", en="It's our turn now. Hear that?"},
    {soul=6, ru="Азгор, мы здесь. Все шестеро.", en="Asgore, we're here. All six of us."},
    {speaker="flower", ru="Я тоже здесь...", en="I'm here too..."},
    {speaker="flower", pose="recognize", bloom="lastLook", ru="Папа.", en="Dad."},
    {speaker="king", pose="weep", ru="Я держу тебя,[w:8] сынок.", en="I've got you,[w:8] son."},
    {action="dust"},
    {speaker="king", ru="Вот и всё, человек.[w:12] Я знал, что у тебя хватит сил дойти сюда.", en="So here we are, human.[w:12] I knew you were strong enough to reach me."},
    {speaker="king", ru="Когда он встал передо мной...[w:12] Я всё ждал, что ты опустишь руку.", en="When he stepped in front of me...[w:12] I kept waiting for you to lower your hand."},
    {action="rise"},
    {speaker="king", ru="По вечерам я открывал это окно. Слышно было, как внизу зовут детей ужинать.", en="I used to open that window in the evening. I could hear them calling their children in for supper."},
    {speaker="king", ru="В тех домах ещё горит свет.[w:12] Через этот зал ты к ним не пройдёшь.", en="There are still lights in those houses.[w:12] You won't reach them through this hall."},
    {action="collapse"}
}
local soulInk = {"67dfef","ffad5c","839eff","c793ef","77e29d","ffe983"}
local shieldX, floorY = 323, 228
-- Leave the stem rooted until both hands arrive, then lift it with the palms.
local pickup = {
    {0.10,"lowerPaws"}, {0.26,"reach"}, {0.48,"gather"},
    {0.82,"scoop1",317,246}, {0.96,"scoop2",311,266}, {1.12,"kneel",305,284}
}
local wilting = {
    {0.24,"eyesShut"}, {0.87,"fold"}, {1.38,"fallen"}, {1.87,"remains"}, {2.30,"grains"}
}
local getUp = {
    {0.22,"ending/kneel"}, {0.56,"ending/sink4"}, {0.82,"ending/sink3"},
    {1.05,"ending/sink2"}, {1.26,"ending/sink1"}, {1.47,"groundstrike/stamp0"}
}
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
    local lastSoulTap = 0
    local whiteout, collapseCue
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
        endCaption()
        page, elapsed = page+1, 0
    end
    local function updateEnding(lang, w)
        local beat = ending[page]
        if not beat then State("DONE"); return end
        if beat.soul then
            -- A few specks slip from a petal once, even if the player lingers on this line.
            for i,mote in ipairs(dirt) do
                local t=(elapsed-0.09*i)/0.55
                local side=beat.soul%2==1 and -1 or 1
                if i<=2 and t>=0 and t<1 then
                    mote.MoveToAbs(flower.absx-8+side*pixel(18+7*t+i),flower.absy+22-pixel(23*t*t))
                    mote.alpha=1
                else mote.alpha=0 end
            end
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
                Audio.PlaySound("hitsound",0.58)
                if beat.shock then body.Set(root.."ending/stunned") end
                if beat.petal then dirt[1].Set(root.."ending/loosePetal") end
            end
            if beat.fall and sinceHit>=0 then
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
        elseif beat.action == "gather" then
            local recovery=ease(elapsed/1.45)
            hall.alpha=0.35+0.65*recovery
            fire.alpha=fireOpacity*(0.15+0.85*recovery)
            local shade=175+pixel(80*recovery)
            body.color32={shade,shade,shade}
            for _,glass in ipairs(capsules) do glass.alpha=0.35+0.65*recovery end
            for i=#pickup,1,-1 do
                local pose=pickup[i]
                if elapsed>=pose[1] then
                    local name=root.."ending/"..pose[2]
                    if body.spritename~=name then
                        body.Set(name)
                        if pose[3] then flower.MoveToAbs(pose[3],pose[4]) end
                    end
                    break
                end
            end
            if elapsed>=1.45 then nextEndingBeat() end
        elseif beat.action == "dust" then
            if elapsed>=2.73 and flower.isactive then
                for _,mote in ipairs(dirt) do mote.Remove() end
                enemies[2].hp = 0
                flower.Remove()
            elseif flower.isactive then
                for i=#wilting,1,-1 do
                    local cel=wilting[i]
                    if elapsed>=cel[1] then
                        local name=root.."ending/"..cel[2]
                        if flower.spritename~=name then flower.Set(name) end
                        break
                    end
                end
            end
            if elapsed>=1.38 and body.spritename~=root.."ending/bow" then body.Set(root.."ending/bow") end
            if elapsed>=3.55 then nextEndingBeat() end
        elseif beat.action == "rise" then
            for i=#getUp,1,-1 do
                local pose=getUp[i]
                if elapsed>=pose[1] then
                    if body.spritename~=root..pose[2] then
                        body.Set(root..pose[2])
                        if i==#getUp then Audio.PlaySound("trident_pickup",0.38) end
                    end
                    break
                end
            end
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
            fx.alpha=ease(elapsed/0.28)
            while collapseSounds[collapseCue] and frame>=collapseSounds[collapseCue][1] do
                local cue=collapseSounds[collapseCue]
                Audio.PlaySound(cue[2],cue[3])
                collapseCue=collapseCue+1
            end
            whiteout.alpha=ease((elapsed-6.15)/1.75)
            if elapsed>=8.38 then
                phaseTwoRuinsReady=true
                State("DONE")
            end
        elseif caption and not caption.isactive then
            if beat.soul~=5 or elapsed>=0.48 then
                if beat.soul then for _,mote in ipairs(dirt) do mote.alpha=0 end end
                nextEndingBeat()
            end
        elseif not caption or lastLang ~= lang then
            if beat.pose then body.Set(root.."ending/"..beat.pose) end
            if beat.bloom then flower.Set(root.."ending/"..beat.bloom) end
            if beat.soul then
                local n=beat.soul
                for i,glass in ipairs(capsules) do glass.alpha=i==n and 1 or 0.52 end
                flower.Set(root.."ending/petal"..n)
                local speaker="[color:"..soulInk[n].."]"..w.souls[n].."[color:ffffff]"
                line(lang,speaker,beat[lang] or beat.en,"uifont")
            else
                for _,glass in ipairs(capsules) do glass.alpha=1 end
                local voice = beat.speaker=="king" and enemies[1].voice or beat.speaker=="flower" and "v_flowey" or "none"
                line(lang,w[beat.speaker],beat[lang] or beat.en,voice)
            end
        end
        if beat.soul == 5 then
            local tap=elapsed >= 0.34 and 2 or 1
            if tap>lastSoulTap then
                lastSoulTap=tap
                Audio.PlaySound("ding",0.15)
            end
            local sinceTap=elapsed-(tap==2 and 0.34 or 0)
            capsules[5].alpha=0.72+0.28*(1-ease(sinceTap/0.18))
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
            updateEnding(lang,w)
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
                line(lang,isFlower and w.flower or w.king,w[page],isFlower and "v_flowey" or enemies[1].voice)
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
