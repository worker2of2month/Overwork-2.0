local runtime=getmetatable(_ENV).__index
-- Positions are player origins just inside the exits. Only the approach uses
-- Event.Teleport. Crossing the actual exported collider uses directional input.
local exits = {
    {"test2", 590,216,"Right", "newhome1",240,200,6},
    {"newhome1",230,216,"Left", "test2",600,200,4},
    {"test2",320,426,"Up", "test",60,880,6},
    {"test",50,880,"Left", "test2",320,400,2},
    {"test2",320,66,"Down", "test4",40,240,6},
    {"test4",1190,252,"Right", "test",1480,960,4},
    {"test",1475,966,"Right", "test4",1200,240,4},
    {"test4",50,252,"Left", "test2",320,80,8},
    {"test2",50,250,"Left", "test5",2040,200,4},
    {"test5",50,170,"Left", "test",1480,280,4},
    {"test",1475,280,"Right", "test5",40,160,6},
    {"test5",2030,212,"Right", "test2",40,240,6},
    {"newhome1",1950,216,"Right", "newhome2",40,200,6},
    {"newhome2",50,196,"Left", "newhome1",1960,200,4},
    {"newhome2",590,616,"Right", "newhome3",40,120,6},
    {"newhome3",50,136,"Left", "newhome2",600,600,4},
    {"newhome3",3550,136,"Right", "Void",80,240,6},
    {"Void",1760,240,"Right", "test2",40,240,6},
    {"Secret",570,256,"Right", "test2",320,80,8}
}
-- Reposition between disconnected legs using all four choices for the two fades.
local flags = {{false,false},{true,false},{false,true},{true,true}}
local arrived
function EventPage0()
    arrived = Time.frameCount
    local shader = Event.GetSprite("Player").shader
    assert(not shader.isactive, "player kept its shader when changing rooms")
    shader.Set("portal", "tint")
    assert(shader.HasProperty(Map.GetModToLoad() .. "Tint"), "shader loaded from the wrong map mod")
    if runtime.leavingBridge then
        local pos=Event.GetPosition("Player")
        assert(Map.GetName()=="test2" and pos[1]==320 and pos[2]==80)
        print("walked off the bridge from its direct start")
        Misc.DestroyWindow()
        return
    elseif not portalRun and Map.GetName()=="test4" then
        local pos=Event.GetPosition("Player")
        assert(pos[1]==40 and pos[2]==240 and Event.GetDirection("Player")==6)
        runtime.leavingBridge=true
        runtime.Input={Left=2}
        return
    end
    if not portalRun then
        runtime.portalRun = {index=1, teleports=0}
        runtime.Input = setmetatable({}, {__index=function(_, key)
            return key == portalRun.key and 2 or 0
        end})
        return
    end
    local r=portalRun
    local map,x,y,dir,delay
    if r.scripted then
        map,x,y,dir=r.target,320,240,8
        delay=flags[r.teleports][1] and 1 or 20
        assert(math.abs(arrived-r.started-delay)<=1, "incorrect departure fade duration")
    else
        local route=exits[r.index]
        map,x,y,dir=table.unpack(route,5)
        assert(arrived-r.started>=20, "portal did not fade to black")
        r.index=r.index+1
    end
    local pos=Event.GetPosition("Player")
    assert(Map.GetName()==map and pos[1]==x and pos[2]==y and Event.GetDirection("Player")==dir,
           "wrong portal destination at exit "..r.index)
    r.entryX,r.entryY=x,y
    r.reveal=not r.scripted or not flags[r.teleports][2]
    r.scripted=false
    r.key="Up"
end
function EventPage1()
    if runtime.leavingBridge then return end
    local r=portalRun
    if r.started and not r.entryX then
        assert(Time.frameCount-r.started<90, "stuck approaching exit "..r.index)
        return
    end
    if r.entryX then
        local age=Time.frameCount-arrived
        local pos=Event.GetPosition("Player")
        if r.reveal and age<20 then
            assert(pos[1]==r.entryX and pos[2]==r.entryY, "movement during arrival fade")
            return
        end
        if r.scriptLanding then
            if r.reveal and age==20 then return end
            assert(pos[2]>r.entryY, "input remained locked after arrival")
        end
        r.entryX,r.scriptLanding=nil,nil
    end
    local route=exits[r.index]
    if not route and r.teleports==#flags then
        print("all 19 physical exits and 4 teleport fade combinations verified")
        Misc.DestroyWindow()
        return
    end
    r.started=Time.frameCount
    if Map.GetName()~=route[1] then
        r.target=route[1]
        r.teleports=r.teleports+1
        r.scripted,r.scriptLanding=true,true
        r.key=nil
        Player.Teleport(r.target,320,240,8,table.unpack(flags[r.teleports]))
        return
    end
    Event.Teleport("Player",route[2],route[3])
    r.key=route[4]
end
