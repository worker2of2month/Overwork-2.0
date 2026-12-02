local runtime=getmetatable(_ENV).__index
local entered, route, npc, choiceAt
local sawHug, sawLoop, sawForeground, sawDark, sawKnockout, sawFall, sawGlitch

function EventPage0()
    entered = Time.frameCount
    route = Event.GetName():sub(2)
    if Map.GetName() == "test2" then
        if runtime.finishedSnow then
            local path = route == "Chara" and 2 or 5
            assert(GetRealGlobal("CYFInternalCross"..path) and not GetRealGlobal("CYFInternalCharacterSelected"))
            assert(not Event.Exists("Tone") and not Event.Exists("Image1"))
        end
        runtime.Input = setmetatable({}, {__index = function(_, key)
            local age = Time.frameCount - entered
            if runtime.finishedSnow then return 0 end
            if not Event.Exists("CharacterSelector") then return key == "Up" and 2 or 0 end
            if route ~= "Chara" and key == "Down" and age == 30 then return 1 end
            if key == "Right" and age == 33 or key == "Confirm" and age == 36 then return 1 end
            return 0
        end})
        return
    end
    Map.SetNoRandomEncounter(true)
    assert(Event.GetAnimHeader("Player") == (route == "Chara" and "Chara" or "Asriel"))
    local chara = route == "Chara"
    npc = chara and "bee6bcfc" or "68302eae"
    if not chara then
        assert(Event.GetSprite(npc .. " (1)").alpha == 0, "Asriel's overlay must start transparent")
    end
    -- Approach the NPC from within interaction range after the map transition.
    Event.Teleport("Player", chara and 1017 or 442, chara and 680 or 201)
    local choose = General.SetChoice
    General.SetChoice = function(labels, ...)
        assert(labels[1] == "Help" and labels[2] == "Don't help")
        choiceAt = Time.frameCount
        return choose(labels, ...)
    end
    runtime.Input = setmetatable({}, {__index = function(_, key)
        local age = Time.frameCount - entered
        if age == 28 then return key == (chara and "Right" or "Left") and 1 or 0 end
        if choiceAt and Time.frameCount - choiceAt <= 90 then
            return route == "DeclineHelp" and Time.frameCount == choiceAt + 90 and key == "Right" and 1 or 0
        end
        return age >= 30 and age % 5 == 0 and key == "Confirm" and 1 or 0
    end})
end

function EventPage1()
    if Map.GetName() == "test2" then
        if runtime.finishedSnow and Time.frameCount - entered == 20 then
            local cross = route == "Chara" and "Image18" or "Image21"
            assert(Event.GetSprite(cross).alpha == 1 and Event.GetSprite("Player").alpha == 1)
            print(route.." returned to the selector")
            Misc.DestroyWindow()
        end
        return
    end
    local actor = Event.GetSprite(npc)
    if route == "Chara" then
        if actor.spritename:lower() == "overworld/punder/secret/knockout" and actor.rotation > 0 then sawKnockout = true end
        if Event.Exists("Image1") then
            local image = Event.GetSprite("Image1")
            if image.spritename == "Overworld/Punder/Secret/fall" and image.absy == 400 then sawFall = true end
        end
        if Event.GetSprite(npc.." (1)").spritename == "FriskUT/Glitch/gg" then sawGlitch = true end
        if Event.Exists("Tone") and Event.GetSprite("Tone").alpha32 == 255 then
            assert(sawKnockout, "missing knockout animation")
            assert(sawFall, "the falling sprite did not reach its destination")
            assert(sawGlitch and Event.GetSprite("Player").alpha == 0, "missing player transformation")
            runtime.finishedSnow = true
        end
    elseif route == "AcceptHelp" then
        if actor.spritename == "AsrielOW/Huggu/h3" and actor.loopmode == "ONESHOT" then sawHug = true end
        if actor.spritename == "AsrielOW/Huggu/h8" and actor.loopmode == "LOOP" then sawLoop = true end
        local shade = Event.GetSprite(npc.." (1)")
        if shade.spritename == "black" then
            assert(actor.absz == -1 and shade.absz == -0.5)
            if shade.alpha == 0 then sawDark = true else sawForeground = true end
        end
        if Event.Exists("Tone") and Event.GetSprite("Tone").alpha32 == 255 then
            assert(choiceAt and sawHug and sawLoop and sawForeground and sawDark)
            runtime.finishedSnow = true
        end
    elseif choiceAt and Event.GetDirection(npc) == 4 then
        assert(Event.GetSprite("Player").alpha == 1 and not GetRealGlobal("CYFInternalCross5"))
        print("Asriel declined help and stayed on the map")
        Misc.DestroyWindow()
    end
end
