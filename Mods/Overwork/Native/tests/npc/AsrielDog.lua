local runtime=getmetatable(_ENV).__index
local entered, started, cursor, spun, flattened, faded
local edges={}

function EventPage0()
    entered=Time.frameCount
    Map.SetNoRandomEncounter(true)
    local map=Map.GetName()
    if map=="newhome1" then
        local pos=Event.GetPosition("Player")
        assert(runtime.passedDog and pos[1]==240 and pos[2]==200)
        runtime.visitedHome=true
    elseif not runtime.visitedHome then
        local create=runtime.CreateSprite
        runtime.CreateSprite=function(name,...)
            local sprite=create(name,...)
            if started and name=="Overworld/cursor" then cursor=sprite end
            if started and name=="UI/sq_white" then edges[#edges+1]=sprite end
            return sprite
        end
    end
    runtime.Input=setmetatable({}, {__index=function(_,key)
        local age=Time.frameCount-entered
        if map=="newhome1" or runtime.visitedHome then return key=="Left" and 2 or 0 end
        if Event.Exists("CharacterSelector") then
            if age==30 and key=="Down" or age==33 and key=="Right" or age==36 and key=="Confirm" then return 1 end
        elseif runtime.passedDog then
            if Event.GetPosition("Player")[2]<200 then return key=="Up" and 2 or 0 end
            return key=="Right" and 2 or 0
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
    if Map.GetName()~="test2" then return end
    if runtime.visitedHome then
        assert(not Event.Exists("Event1") and Event.GetAnimHeader("Player")=="Asriel")
        if Event.GetPosition("Player")[1]<460 then
            print("Asriel passed the dog and the crossroads stayed open")
            Misc.DestroyWindow()
        end
    elseif not Event.Exists("Event1") then
        assert(started and spun and flattened and faded and cursor and not cursor.isactive)
        for _,edge in ipairs(edges) do assert(not edge.isactive) end
        runtime.passedDog=true
    elseif Event.GetPage("Event1")==69 then
        assert(Event.GetAnimHeader("Player")=="Asriel")
        started=true
        if cursor and cursor.isactive then
            assert(#edges==4 and cursor.z==-1 and cursor.xpivot==0 and cursor.ypivot==1)
            local dog=Event.GetSprite("Event1")
            spun=spun or dog.xscale<-.9
            flattened=flattened or dog.xscale==0
            faded=faded or (flattened and edges[1].alpha==0)
        end
    end
end
