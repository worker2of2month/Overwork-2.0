local pages = {
    {"king", ru="В последнюю ночь войны мы уходили под гору. У самого входа кто-то потянул меня за край плаща.",
             en="On the last night of the war, we went into the mountain. At the cave mouth, someone tugged at my cloak."},
    {"girl", ru="Я маму жду. Мы с ней договорились: если потеряюсь, я стою на месте.",
             en="I'm waiting for my mum. We made a deal. If I get lost, I stay put."},
    {"king", picture="war_memory_cloak", ru="Тогда и я постою. Подвинься под плащ, тут теплее.[w:8] Как тебя зовут?",
             en="Then I'll stay too. Here, there's room under my cloak.[w:8] What's your name?"},
    {"girl", ru="Нора. А мама зовёт меня Пуговкой.[w:10] Только вы так не зовите, ладно?",
             en="Nora. Mum calls me Button.[w:10] That's just for her, though. All right?"},
    {"king", ru="Хорошо, Нора. Дай-ка я этот край подержу. У тебя с него прямо в башмак капает.",
             en="All right, Nora. Here, let me hold that corner. It's dripping right into your shoe."},
    {"mother", picture="war_memory_call", ru="Пуговка?[w:14] Ты здесь, родная?", en="Button?[w:14] Are you there, love?"},
    {"girl", picture="war_memory_reunion", ru="Мама![w:8] Я здесь! Я стояла на месте, честно!", en="Mum![w:8] I'm here! I stayed put, I promise!"},
    {"king", picture="war_memory_passage", ru="Под утро мы собрались у входа. Снаружи стояли люди. Нора уснула у мамы на руках.",
             en="Near dawn we gathered at the cave mouth. The humans stood outside. Nora fell asleep in her mother's arms."},
    {"king", picture="war_memory_barrier", ru="Люди запечатали нас под горой.[w:12] Когда вспыхнул барьер, мама прикрыла Норе глаза ладонью.",
             en="The humans sealed us under the mountain.[w:12] When the barrier flared, her mother put a hand over Nora's eyes."},
    {"asriel", ru="Пап, а когда Нора выросла, ты её ещё узнавал?", en="Dad, did you still recognise Nora when she grew up?"},
    {"father", ru="Ещё бы. Стою, бывало, на рынке. И вдруг кто-то тихонько тянет меня за плащ.", en="Oh, yes. I'd be standing at the market and feel a little tug on my cloak."},
    {"asriel", ru="Вот так?", en="Like this?"},
    {"father", ru="Да, Азриэль.[w:12] Точь-в-точь.", en="Yes, Asriel.[w:12] Just like that."}
}
local names = {
    ru={girl="Девочка", mother="Мама Норы", asriel="Азриэль"},
    en={girl="Little girl", mother="Nora's mum", asriel="Asriel"}
}
local faces = {
    king="Mugshots/Asgore/young", father="Mugshots/Asgore/smiling",
    girl="Mugshots/WarMemory/nora", mother="Mugshots/WarMemory/mother", asriel="Mugshots/WarMemory/asriel"
}

return function(whiteout, kingVoice)
    local function layer(name,x,y,width,height)
        local s=CreateSprite(name,"Top")
        s.Scale(width/s.width,height/s.height)
        s.MoveTo(x,y)
        s.MoveBelow(whiteout)
        return s
    end
    local picture=layer("asgore_phase2/ending/war_memory",320,240,640,480)
    local border=layer("px",320,100,592,152)
    border.color32={223,195,147}
    local panel=layer("px",320,100,586,146)
    panel.color32={8,6,9}
    local portrait=layer(faces.king,100,100,128,128)
    portrait.alpha=0
    local previousVolume=NewAudio.GetVolume("src")
    local musicVolume=previousVolume*0.55
    local age, page, lastLang, caption, fadeOut=0,1
    local storyEnd
    return function(lang,dt)
        if age<=0.65 and age+dt>0.65 then
            NewAudio.PlayMusic("src","asgore_war_memory",true,0)
        end
        age=age+dt
        if storyEnd then
            local shade=math.max(0,math.floor(255*(1-(age-storyEnd)/0.7)))
            picture.color32={shade,shade,shade}
        end
        if fadeOut then
            fadeOut=fadeOut+dt
            whiteout.alpha=math.min(1,fadeOut/0.8)
            NewAudio.SetVolume("src",musicVolume*(1-whiteout.alpha))
            if whiteout.alpha<1 then return false end
            NewAudio.Stop("src")
            NewAudio.SetVolume("src",previousVolume)
            portrait.Remove()
            panel.Remove()
            border.Remove()
            picture.Remove()
            return true
        end
        if whiteout.alpha>0 then
            whiteout.alpha=1-math.min(1,math.max(0,(age-0.65)/0.8))
            NewAudio.SetVolume("src",musicVolume*(1-whiteout.alpha))
            if whiteout.alpha>0 then return false end
        end
        if caption and not caption.isactive then
            page=page+1
            caption=nil
        end
        local entry=pages[page]
        if not entry then fadeOut=0; return false end
        lang=names[lang] and lang or "en"
        if not caption or lastLang~=lang then
            if caption then caption.Remove() end
            if entry.picture then picture.Set("asgore_phase2/ending/"..entry.picture) end
            local who=entry[1]
            local label=names[lang][who]
            local heading=label and ("[novoice][instant][color:DFC393]"..label.."[color:FFFFFF][instant:stop]\n") or ""
            if who=="asriel" and not storyEnd then storyEnd=age end
            portrait.Set(faces[who])
            local scale=math.max(1,math.floor(128/math.max(portrait.width,portrait.height)))
            portrait.Scale(scale,scale)
            portrait.alpha=1
            local voice=(who=="king" or who=="father") and kingVoice or who=="asriel" and "v_asriel_memory" or "monsterfont"
            caption=CreateText("[font:uidialog][effect:none]"..heading.."[voice:"..voice.."]"..entry[lang],
                               {175,label and 152 or 139},525,"Top")
            caption.HideBubble()
            caption.Scale(0.8,0.8)
            caption.progressmode="manual"
            lastLang=lang
        end
        return false
    end
end
