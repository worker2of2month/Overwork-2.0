local runtime=getmetatable(_ENV).__index
local entered, choiceAt, decline
local sawGuide, sawFade, sawFlash, sawLaugh
local event = "caf144b2"

function EventPage0()
    entered = Time.frameCount
    decline = Event.GetName() == "0Decline"
    if Map.GetName() == "test2" then
        if runtime.visitedGuide then
            assert(not decline and GetRealGlobal("CYFInternalCross4"))
            assert(runtime.completedGuideScene)
            assert(not GetRealGlobal("CYFInternalCharacterSelected"))
            assert(not Event.Exists("Tone") and not Event.Exists("flash"))
        end
        runtime.Input = setmetatable({}, {__index = function(_, key)
            local age = Time.frameCount - entered
            if Event.Exists("CharacterSelector") then
                if age == 30 and key == "Down" then return 1 end
                if age == 35 and key == "Confirm" then return 1 end
            else
                local p = Event.GetPosition("Player")
                if p[2] < 238 then return key == "Up" and 2 or 0 end
                return key == "Left" and 2 or 0
            end
            return 0
        end})
        return
    end
    assert(Map.GetName() == "test5" and Event.GetAnimHeader("Player") == "Booster")
    assert(Event.GetPosition("Player")[1] == 2040)
    runtime.visitedGuide = true
    -- Keep both replays on the dialogue route while walking the long corridor.
    Map.SetNoRandomEncounter(true)
    local choose = General.SetChoice
    General.SetChoice = function(labels, ...)
        assert(labels[1] == "Yes" and labels[2] == "No")
        choiceAt = Time.frameCount
        return choose(labels, ...)
    end
    runtime.Input = setmetatable({}, {__index = function(_, key)
        if choiceAt then
            local age = Time.frameCount - choiceAt
            if age <= 80 then return decline and age == 80 and key == "Right" and 1 or 0 end
        end
        if key == "Confirm" and Time.frameCount % 5 == 0 then return 1 end
        local p = Event.GetPosition("Player")
        if p[2] < 214 then return key == "Up" and 2 or 0 end
        if key == "Left" and p[1] > 982 then return 2 end
        return 0
    end})
end

function EventPage1()
    if Map.GetName() == "test2" then
        if runtime.visitedGuide and Time.frameCount - entered == 20 then
            assert(Event.Exists("CharacterSelector") and Event.GetSprite("Image20").alpha == 1)
            assert(Event.GetSprite("Player").alpha == 1)
            print("Booster accepted the guide and returned to the selector")
            Misc.DestroyWindow()
        end
        return
    end
    if Event.Exists(event .. " (1)") and Event.GetPosition(event .. " (1)")[1] == 900 then sawGuide = true end
    if Event.Exists("Tone") and Event.GetSprite("Tone").alpha32 == 255 then
        assert(Event.GetSprite("Player").alpha == 0)
        sawFade = true
    end
    if Event.Exists("flash") then
        assert(sawFade)
        sawFlash = true
    end
    if sawFlash and not sawLaugh and not Event.Exists("flash") and not NewAudio.isStopped("temp") then
        assert(NewAudio.GetAudioName("temp", false) == "secret/laugh")
        sawLaugh = true
        runtime.completedGuideScene = sawGuide and choiceAt and sawFade and sawFlash
    end
    if not Event.Exists(event) then
        assert(sawGuide and choiceAt)
        if decline then
            assert(not sawFade and not Event.Exists(event .. " (1)") and not Event.Exists(event .. " (2)"))
            assert(Event.GetSprite("Player").alpha == 1 and not GetRealGlobal("CYFInternalCross4"))
            print("Booster declined the guide and stayed on the map")
            Misc.DestroyWindow()
        else
            assert(sawFade and sawFlash and sawLaugh)
        end
    end
end
