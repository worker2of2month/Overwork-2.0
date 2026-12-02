local runtime=getmetatable(_ENV).__index
-- The two maps and their original event scripts own the selector, movement,
-- bridge sequence and return. This driver only supplies buttons and observes.
local entered
local saveKey="UTPRmaster.Internal.OverworldSave.1"
local approachingStar, resumed
local function reportStarPosition()
    local pos=Event.GetPosition("Player")
    assert(math.abs(pos[1]-160)<3 and math.abs(pos[2]-254)<3 and Event.GetDirection("Player")==8)
    print(("star location %g %g"):format(pos[1],pos[2]))
end
function EventPage0()
    entered=Time.frameCount
    if Map.GetName() == "test2" then
        local p=Event.GetPosition("Player")
        resumed=not runtime.onBridge and GetAlMightyGlobal(saveKey)~=nil
        if resumed then
            reportStarPosition()
            assert(Player.GetHP()==Player.GetMaxHP(),"star healing did not survive Continue")
            assert(Event.GetAnimHeader("Player")=="MK" and GetRealGlobal("CYFInternalCharacterSelected"))
            assert(Event.GetSprite("Player").spritename:match("^MonsterKidOW/"), "wrong player after Continue")
            runtime.selectedMK=true
        else
            assert(p[1]==320 and p[2]==200)
            if not runtime.onBridge then Player.SetHP(7) end
        end
        if runtime.onBridge then
            assert(GetRealGlobal("CYFInternalCross3") and not GetRealGlobal("CYFInternalCharacterSelected"))
            assert(runtime.sawFall and runtime.sawFallen and runtime.sawGlitch)
            runtime.returned=true
        end
        runtime.Input=setmetatable({}, {__index=function(_,key)
            local age=Time.frameCount-entered
            if Event.Exists("CharacterSelector") then
                if not runtime.returned and key=="Right" and (age==30 or age==33) then return 1 end
                if runtime.returned and key=="Left" and age==30 then return 1 end
                if key=="Confirm" and age==36 then return 1 end
            elseif not runtime.returned then
                local pos=Event.GetPosition("Player")
                if resumed then
                    if pos[1]<320 then return key=="Right" and 2 or 0 end
                    return key=="Down" and 2 or 0
                end
                approachingStar=true
                if pos[1]>160 then return key=="Left" and 2 or 0 end
                if pos[2]<254 then return key=="Up" and 2 or 0 end
                if key=="Confirm" and age%5==0 then return 1 end
            end
            return 0
        end})
        return
    end
    local spawn=Event.GetPosition("Player")
    assert(spawn[1]==40 and spawn[2]==240 and Event.GetDirection("Player")==6)
    assert(runtime.selectedMK and Event.GetAnimHeader("Player")=="MK")
    runtime.onBridge=true
    local star = Event.GetSprite("Save")
    assert(star.spritename == "savepoint1" or star.spritename == "test4-14")
    assert(star.width == 40 and star.height == 38 and star.ypivot == 0)
    runtime.Input = setmetatable({}, {__index = function(_, key)
        if key == "Right" and Event.GetPosition("Player")[1]<380 then return 2 end
        if key == "Confirm" and Time.frameCount % 4 == 0 then return 1 end
        return 0
    end})
end
function EventPage1()
    if Map.GetName()=="test2" then
        local age=Time.frameCount-entered
        if not runtime.returned then
            if Event.GetAnimHeader("Player")=="MK" then runtime.selectedMK=true end
            if approachingStar and GetAlMightyGlobal(saveKey) then
                assert(runtime.selectedMK)
                reportStarPosition()
                print("MK saved at the crossroads star")
                Misc.DestroyWindow()
            end
            assert(age<1400,"MK got stuck at the crossroads")
        elseif age==20 then
            assert(Event.Exists("CharacterSelector") and Event.GetSprite("Image19").alpha==1)
        elseif age==32 then
            local selected=Event.GetSprite("Image4").color32
            assert(selected[1]==255 and selected[2]==0, "selector did not skip the completed MK")
        elseif age>36 and Event.GetAnimHeader("Player")=="Chara" then
            print("MK completed the bridge event and returned to test2")
            Misc.DestroyWindow()
        end
        return
    end
    local mk = Event.GetSprite("8ba3f2c2 (2)")
    local other = Event.GetSprite("8ba3f2c2 (1)")
    if not runtime.sawFall and mk.spritename == "MonsterKidOW/f1" then
        assert(Event.GetSprite("Player").alpha == 0 and mk.loopmode == "ONESHOT")
        runtime.sawFall = true
    elseif Event.GetAnimHeader("8ba3f2c2 (2)") == "Fallen2" and mk.spritename == "MonsterKidOW/15" then
        runtime.sawFallen = true
    end
    if other.spritename == "FriskUT/Glitch/g1" then runtime.sawGlitch = true end
end
