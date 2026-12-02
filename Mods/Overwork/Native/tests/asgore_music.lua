dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update = Update
local frame = 0
local openingFrames, brokenFrames, hateFrames, cutsceneFrames = 0, 0, 0, 0

function Update()
    update()
    if GetCurrentState() == "ASGOREINTRO" and not Audio.isPlaying then
        assert(enemies[1].landedHits == 0)
        if UI.actbtn.alpha > 0 then
            assert(UI.mercybtn and UI.mercybtn.alpha > 0 and not UI.hatebtn)
            assert(brokenFrames == 0 and hateFrames == 0 and cutsceneFrames == 0)
            openingFrames = openingFrames + 1
        elseif UI.fightbtn.alpha > 0 and not UI.hatebtn then
            assert(openingFrames > 0 and UI.mercybtn.alpha == 0)
            brokenFrames = brokenFrames + 1
        elseif UI.fightbtn.alpha > 0 then
            assert(brokenFrames > 0 and UI.hatebtn.alpha > 0 and UI.itembtn.alpha > 0)
            hateFrames = hateFrames + 1
        else
            assert(hateFrames > 0 and UI.hatebtn.alpha == 0 and UI.itembtn.alpha == 0)
            cutsceneFrames = cutsceneFrames + 1
        end
        return
    end
    frame = frame + 1
    local track = NewAudio.GetAudioName("src", false)
    if frame == 1 then
        assert(cutsceneFrames >= 1200 and asgoreFeet.alpha == 1 and UI.fightbtn.alpha == 1,
               "battle started before the end of the intro")
        assert(track == "asgore_phase1" and Audio.isPlaying)
        Audio.playtime = Audio.totaltime - 0.1
    elseif frame == 16 then
        assert(track == "asgore_phase1" and Audio.isPlaying and Audio.playtime < 0.3,
               "opening theme did not repeat before the bow")
        Audio.playtime = Audio.totaltime - 1
        enemies[1].landedHits = 19
        enemies[1].Call("HandleAttack", 1)
    elseif frame == 50 then
        assert(asgoreHead.spritename == "asgore_phase1/ending/bowed")
        assert(track == "asgore_phase1" and Audio.isPlaying and Audio.playtime > Audio.totaltime - 0.5,
               "bow interrupted or restarted the opening theme")
    elseif frame == 85 then
        assert(track == "asgore_phase1.5" and Audio.isPlaying and Audio.playtime < 0.25,
               "ASGORE_phase1.5 did not start at the end of the opening theme")
        Audio.playtime = Audio.totaltime - 0.1
    elseif frame == 101 then
        assert(track == "asgore_phase1.5" and Audio.isPlaying and Audio.playtime < 0.3,
               "ASGORE_phase1.5 did not repeat")
        print("Asgore music transition verified")
        State("DONE")
    end
end
