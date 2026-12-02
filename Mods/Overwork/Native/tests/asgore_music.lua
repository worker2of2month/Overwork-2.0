dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update = Update
local frame = 0
local introFrames = 0

function Update()
    update()
    if GetCurrentState() == "ASGOREINTRO" and not Audio.isPlaying then
        assert(UI.fightbtn.alpha == 0 and enemies[1].landedHits == 0)
        introFrames = introFrames + 1
        return
    end
    frame = frame + 1
    local track = NewAudio.GetAudioName("src", false)
    if frame == 1 then
        assert(introFrames >= 1200 and asgoreFeet.alpha == 1 and UI.fightbtn.alpha == 1,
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
        assert(track == "cloudburst" and Audio.isPlaying and Audio.playtime < 0.25,
               "Cloudburst did not start at the end of the opening theme")
        Audio.playtime = Audio.totaltime - 0.1
    elseif frame == 101 then
        assert(track == "cloudburst" and Audio.isPlaying and Audio.playtime < 0.3,
               "Cloudburst did not repeat")
        print("Asgore music transition verified")
        State("DONE")
    end
end
