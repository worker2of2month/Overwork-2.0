local runtime=getmetatable(_ENV).__index
-- Drive the crossroads selector and walk up to the dog using normal map input.
local entered, started, returned, kid
local frames, sounds = {}, {}
local barked, compressed, stretched, hit

function EventPage0()
    entered=Time.frameCount
    Map.SetNoRandomEncounter(true)
    local create=runtime.CreateSprite
    runtime.CreateSprite=function(name,...)
        local sprite=create(name,...)
        if started and name=="MonsterKidOW/9" then kid=sprite end
        return sprite
    end
    local play=Audio.PlaySound
    Audio.PlaySound=function(name,...)
        if started then sounds[name]=true end
        return play(name,...)
    end
    runtime.Input=setmetatable({}, {__index=function(_,key)
        local age=Time.frameCount-entered
        if Event.Exists("CharacterSelector") then
            if key=="Right" and (age==30 or age==33) then return 1 end
            if key=="Confirm" and age==36 then return 1 end
        elseif returned then
            if key=="Left" then return 2 end
        elseif started then
            if key=="Confirm" and age%5==0 then return 1 end
        else
            local pos=Event.GetPosition("Player")
            if pos[2]>177 then return key=="Down" and 2 or 0 end
            if key=="Right" then return 2 end
            if key=="Confirm" and pos[1]>440 and age%5==0 then return 1 end
        end
        return 0
    end})
end

function EventPage1()
    local age=Time.frameCount-entered
    local pos=Event.GetPosition("Player")
    local page=Event.GetPage("Event1")
    if age==2000 then
        error(("MK dog stalled at (%g,%g), page %d, frame %s"):format(pos[1],pos[2],page,kid and kid.spritename or "none"))
    end
    if page==2 then
        if not started then
            assert(Event.GetAnimHeader("Player")=="MK" and Event.GetDirection("Player")==6)
            started=true
        end
        local dog=Event.GetSprite("Event1")
        barked=barked or dog.spritename=="Overworld/DogBark"
        compressed=compressed or dog.xscale<.99
        stretched=stretched or dog.xscale>1.01
        if kid and kid.isactive then
            assert(Event.GetSprite("Player").alpha==0)
            frames[kid.spritename]=true
            if kid.spritename=="MonsterKidOW/f6" then
                hit=kid.rotation==0 and kid.xpivot==.5
            end
        end
    elseif started and not returned then
        assert(page==1 and kid and not kid.isactive and hit)
        for i=2,11 do assert(frames["MonsterKidOW/f"..i],"missing push animation frame "..i) end
        assert(barked and compressed and stretched and sounds["Surprised Bark"] and sounds.Bump)
        local dog=Event.GetSprite("Event1")
        assert(dog.xscale==1 and dog.yscale==1 and dog.spritename=="Overworld/Dog")
        assert(Event.GetSprite("Player").alpha==1 and Event.GetDirection("Player")==4)
        assert(pos[1]==398 and pos[2]==174)
        returned=pos[1]
    elseif returned and pos[1]<returned-3 then
        print("MK pushed the dog and regained control")
        Misc.DestroyWindow()
    end
end
