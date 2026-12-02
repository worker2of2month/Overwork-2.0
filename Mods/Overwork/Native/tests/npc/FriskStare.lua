local runtime=getmetatable(_ENV).__index
local attempt, entered, started, ended, leaving=1,0,nil,false,false
local observed, papyrusLines={},0
local punderLeft, punderReturned, hug

function EventPage0()
    entered=Time.frameCount
    Map.SetNoRandomEncounter(true)
    local create=runtime.CreateSprite
    runtime.CreateSprite=function(name,...)
        local sprite=create(name,...)
        if started then observed[name]=sprite end
        return sprite
    end
    local dialog=General.SetDialog
    General.SetDialog=function(lines,...)
        if type(lines)=="table" and type(lines[1])=="string" and lines[1]:find("font:papyOW",1,true) then
            papyrusLines=papyrusLines+1
        end
        return dialog(lines,...)
    end
    runtime.Input=setmetatable({}, {__index=function(_,key)
        local age=Time.frameCount-entered
        if Event.Exists("CharacterSelector") then return age==36 and key=="Confirm" and 1 or 0 end
        if leaving then return key=="Left" and 2 or 0 end
        local dog,stare=Event.GetPage("Event1"),Event.GetPage("Stare")
        if dog==10 or dog==5 then return key=="Confirm" and age%5==0 and 1 or 0 end
        if stare~=1 or started then
            if started and ((attempt==1 and Time.frameCount-started==60) or (attempt==2 and hug)) then
                return key=="Cancel" and 1 or 0
            end
            return 0
        end
        local pos=Event.GetPosition("Player")
        if pos[2]>177 then return key=="Down" and 2 or 0 end
        if key=="Right" then return 2 end
        return key=="Confirm" and pos[1]>440 and age%5==0 and 1 or 0
    end})
end

function EventPage1()
    local dog,stare=Event.GetPage("Event1"),Event.GetPage("Stare")
    if stare==3 and not started then started=Time.frameCount end
    if started and attempt==2 and stare==3 then
        local p=Event.GetPosition("Punder")
        punderLeft=punderLeft or (p[1]==320 and p[2]==480)
        punderReturned=punderReturned or (punderLeft and Event.GetAnimHeader("Punder")=="Sun" and p[2]==260)
        local chara=observed["Overworld/Chara/c0"]
        if chara and chara.isactive and chara.spritename=="Overworld/Chara/c5" then hug=true end
    end
    if dog==5 and not ended then
        assert(GetGlobal("CYFOWStare")== (attempt==1 and 1 or 9))
        ended=true
    elseif ended and dog==1 and stare==1 then
        if attempt==1 then
            attempt,started,ended=2,nil,false
        elseif not leaving then
            assert(punderLeft and punderReturned and papyrusLines>=4 and hug)
            for _,name in ipairs({"Overworld/DogLegs","Overworld/DogPaws","MonsterKidOW/13","Overworld/Papyrus/0",
                                   "BoosterOW/8","CharaOW/8","AsrielOW/13","Overworld/Chara/c0","Overworld/Chara/vignette"}) do
                assert(observed[name] and not observed[name].isactive,name)
            end
            assert(not NewAudio.Exists("zzz"))
            leaving=true
        elseif Event.GetPosition("Player")[1]<425 then
            print("Frisk finished the eight staring scenes and walked away")
            Misc.DestroyWindow()
        end
    end
end
