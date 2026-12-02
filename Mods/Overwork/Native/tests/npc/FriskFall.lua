local runtime=getmetatable(_ENV).__index
local player, mask, effect
local origin, direction, entered
local fallFrames, effectFrames = {}, {}
local sawBlank, sawMusicFade, sawBlack, sawLaugh

function EventPage0()
    entered = Time.frameCount
    if Map.GetName() == "test2" then
        assert(runtime.friskFallComplete and GetRealGlobal("CYFInternalCross1"))
        assert(not GetRealGlobal("CYFInternalCharacterSelected"))
        assert(not Event.Exists("Image1") and not Event.Exists("Tone"))
        return
    end
    direction = Event.GetName() == "0fromLeft" and 6 or 4
    Event.Teleport("Player", direction == 6 and 1100 or 1220, 280)
    Map.SetNoRandomEncounter(true)
    player = Event.GetSprite("Player")
    mask = Event.GetSprite("dac97760 (1)")
    assert(Event.GetDirection("dac97760 (1)") == 0)
    assert(not pcall(Event.GetDirection, "dac97760"))
    assert(not pcall(Event.SetDirection, "dac97760", 6))
    assert(not pcall(Event.GetAnimHeader, "dac97760"))
    assert(not pcall(Event.SetAnimHeader, "dac97760", "Fall"))
    runtime.Input = setmetatable({}, {__index = function(_, key)
        if Event.Exists("Image1") or Map.GetName() ~= "test" then return 0 end
        return (direction == 6 and key == "Right" or direction == 4 and key == "Left") and 2 or 0
    end})
end

function EventPage1()
    if Map.GetName() == "test2" then
        if Time.frameCount - entered == 20 then
            assert(Event.GetSprite("Image17").alpha == 1 and Event.GetSprite("Player").alpha == 1)
            print("Frisk completed the fall and returned to the crossroads")
            Misc.DestroyWindow()
        end
        return
    end
    if not effect and Event.Exists("Image1") then
        origin = Event.GetPosition("Player")
        assert(Event.GetDirection("Player") == direction)
        effect = Event.GetSprite("Image1")
    end
    if not effect then return end
    local sign = direction == 4 and 1 or -1
    local frame = mask.spritename:match("^FriskUT/Fall/f(%d)$")
    if frame and player.alpha == 0 then
        fallFrames[frame] = true
        assert(mask.xscale == sign and mask.absy == origin[2])
    end
    if not sawMusicFade and NewAudio.Exists("src") then
        local volume = NewAudio.GetVolume("src")
        sawMusicFade = volume > 0 and volume < 0.95
    end
    if effect.isactive then
        frame = effect.spritename:match("^FriskUT/Fall/ef(%d)$")
        if frame then
            effectFrames[frame] = true
            assert(effect.loopmode == "ONESHOTEMPTY" and effect.absx == origin[1] - 46 * sign)
            assert(effect.absy == origin[2] + 11)
        end
        if effect.animcomplete and effect.spritename == "blank" then sawBlank = true end
    end
    if Event.Exists("Tone") and Event.GetSprite("Tone").alpha32 == 255 then
        sawBlack = true
        if NewAudio.Exists("temp") and not NewAudio.isStopped("temp") then
            sawLaugh = NewAudio.GetAudioName("temp", false) == "secret/laugh"
        end
    end
    if not effect.isactive then
        for i = 0, 4 do assert(fallFrames[tostring(i)] and effectFrames[tostring(i)], "missing animation frame "..i) end
        assert(sawMusicFade and sawBlank and sawBlack and sawLaugh)
        runtime.friskFallComplete = true
    end
end
