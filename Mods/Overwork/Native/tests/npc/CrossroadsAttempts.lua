local runtime=getmetatable(_ENV).__index
local entered, route, started, finished
local sprites, masks, slashes, sounds = {}, {}, {}, {}
local peaks, airborne = {}, false
local landed, stretched
local firstSlice, priorFrame
-- Sampled at 60 Hz from the original six-key animation with a 14/60 s period.
local sliceTicks={1,14,28,42,57,71,85}

function EventPage0()
    entered=Time.frameCount
    route=Event.GetName():sub(2)
    Map.SetNoRandomEncounter(true)
    local create=runtime.CreateSprite
    runtime.CreateSprite=function(name,...)
        local sprite=create(name,...)
        if started then
            sprites[name]=sprite
            if name=="Overworld/Chara/bigslice/0" then
                masks[#masks+1]=sprite
                if #masks==1 then firstSlice=Time.frameCount end
            end
            if name=="UI/Battle/spr_slice_o_0" then slashes[#slashes+1]=sprite end
        end
        return sprite
    end
    local play=Audio.PlaySound
    Audio.PlaySound=function(name,...)
        if started then sounds[name]=(sounds[name] or 0)+1 end
        return play(name,...)
    end
    runtime.Input=setmetatable({}, {__index=function(_,key)
        local age=Time.frameCount-entered
        if Event.Exists("CharacterSelector") then
            local arrow=route=="booster_dog" and "Down" or "Right"
            if key==arrow and age==30 or key=="Confirm" and age==36 then return 1 end
        elseif finished then
            if key=="Left" then return 2 end
        elseif started or Event.GetPage("Event1")~=1 then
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

local function checkSlice()
    local mask=masks[#masks]
    if mask and mask.isactive then
        local slash=slashes[#slashes]
        assert(mask.rotation==slash.rotation and mask.absx==490 and mask.absy==204)
        if #masks==1 and mask.currentframe~=priorFrame then
            priorFrame=mask.currentframe
            assert(Time.frameCount-firstSlice==sliceTicks[priorFrame],"first slash changed on the wrong tick")
        end
        local dog=sprites["Overworld/Dog"]
        assert(math.abs(dog.absx-490)<.001 and math.abs(dog.absy-170)<.001)
        assert(Event.GetSprite("Player").alpha==0 and Event.GetSprite("Event1").alpha==0)
    end
end

local function checkJump()
    local sprite=sprites["BoosterOW/9"]
    if not sprite or not sprite.isactive then return end
    assert(Event.GetSprite("Player").alpha==0 and sprite.z==-1)
    if sprite.spritename=="Overworld/Booster/j" then
        if not airborne then peaks[#peaks+1]=sprite.absy end
        airborne=true
        peaks[#peaks]=math.max(peaks[#peaks],sprite.absy)
        stretched=stretched or sprites["Overworld/DogStretch"].xscale>100
    else
        airborne=false
        if sprite.spritename=="Overworld/Booster/p" then landed={sprite.absx,sprite.absy} end
    end
end

function EventPage1()
    local page=Event.GetPage("Event1")
    local pos=Event.GetPosition("Player")
    if Time.frameCount-entered==3100 then error(("stalled on page %d at %g,%g"):format(page,pos[1],pos[2])) end
    if not started and page~=1 then
        assert(page==(route=="chara_dog" and 14 or 368395))
        started=true
        if route=="booster_dog" then Player.SetHP(2) end
    end
    if not started then return end
    if page~=1 then
        if route=="chara_dog" then checkSlice() else checkJump() end
    elseif not finished then
        assert(Event.GetSprite("Player").alpha==1 and Event.GetSprite("Event1").alpha==1)
        if route=="chara_dog" then
            assert(#masks==21 and #slashes==21 and sounds.slice==21)
            assert(priorFrame==7)
            for i=1,21 do assert(not masks[i].isactive and not slashes[i].isactive) end
            assert(not sprites["Overworld/Dog"].isactive and not sprites["CharaOW/9"].isactive)
            assert(pos[1]==430 and pos[2]==174,("Chara at %.12f, %.12f"):format(pos[1],pos[2]))
        else
            assert(#peaks==3 and peaks[1]==224 and peaks[2]==284 and peaks[3]>300 and stretched)
            assert(sounds.Jump==1 and sounds.sm64_impact==1 and sounds["mario-pain"]==1)
            assert(Player.GetHP()==1 and math.abs(pos[1]-landed[1])<.00051 and math.abs(pos[2]-landed[2])<.00051,
                ("HP %g, landed at %.12f, %.12f, player at %.12f, %.12f"):format(Player.GetHP(),landed[1],landed[2],pos[1],pos[2]))
            for _,name in ipairs({"BoosterOW/9","Overworld/DogButt","Overworld/DogHead","Overworld/DogStretch"}) do
                assert(not sprites[name].isactive,name)
            end
        end
        finished=pos[1]
    elseif pos[1]<finished-3 then
        print(route.." sequence finished and control returned")
        Misc.DestroyWindow()
    end
end
