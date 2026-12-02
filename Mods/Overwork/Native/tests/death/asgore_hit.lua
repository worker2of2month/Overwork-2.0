-- Keep the encounter's own throw, collision detection and damage callback.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update = Update
local observed, inHit, saved, deaths = false, false, false, 0
local firstThrow
local waveEnds, defenseEnds = 0, 0
local enter, endDefense = EnteringState, DefenseEnding
revive = true
deathtext = {"[instant]Return to battle."}

local start = EncounterStarting
function EncounterStarting()
    start()
    NewAudio.CreateChannel("alreadyPaused")
    NewAudio.PlayMusic("alreadyPaused", "ASGORE_phase1", true)
    NewAudio.Pause("alreadyPaused")
    Input = setmetatable({}, {__index = function(_, key)
        return key == "Confirm" and Time.frameCount % 12 == 0 and 1 or 0
    end})
end

function Update()
    update()
    if deaths == 2 and GetCurrentState() == "ACTIONSELECT" then
        assert(NewAudio.isStopped("alreadyPaused"), "revival started an unrelated paused track")
        assert(Audio.isPlaying and Audio.playtime < .05, "battle theme did not restart from the beginning")
        assert(waveEnds == 0 and defenseEnds == 1)
        assert(firstThrow and not firstThrow.isactive, "throw survived revival")
        assert(asgoreFeet.layer == "BelowArena" and asgoreCape.layer == "BelowArena")
        print("survived first lethal projectile and revived after the second")
        State("DONE")
        return
    end
    if not firstThrow and GetCurrentState() == "DEFENDING" and Wave[1].bullet then
        firstThrow = Wave[1].bullet
        assert(firstThrow.sprite.layer == "ArenaClipped")
    end
    if not observed and GetCurrentState() == "DEFENDING" then
        local wave = Wave[1]
        assert(wave.scriptname == "ASGORE_phase1_trident")
        local ending = wave.EndingWave
        wave.EndingWave = function() waveEnds = waveEnds + 1; ending() end
        local hit = wave.OnHit
        wave.OnHit = function(bullet)
            -- Isolate the lethal spear from the fire walls in this wave.
            if bullet.GetVar("type") ~= "1hit" then return end
            local cap = Player.maxhp
            local accepted = not Player.isHurting
            if accepted then Player.hp = 1 end
            inHit = true
            hit(bullet)
            inHit = false
            assert(Player.maxhp == cap - (accepted and 4 or 0),
                   "a lethal trident hit must count once even when HP is restored")
            if deaths == 1 then
                assert(Player.hp == 4 and Player.isHurting)
                assert(bullet.isactive and #Wave == 1)
                saved = true
            elseif deaths == 2 then
                assert(not bullet.isactive and #Wave == 0, "the lethal hit must end its wave before Hurt returns")
                assert(Player.hp == Player.maxhp and not Player.isHurting)
            end
        end
        observed = true
    end
end

function BeforeDeath()
    assert(inHit and Player.hp == 1 and Player.isHurting)
    deaths = deaths + 1
    if deaths == 1 then Player.hp = 4 else assert(saved and deaths == 2) end
end

function EnteringState(next, old)
    if enter then enter(next,old) end
    if deaths == 2 and next == "ACTIONSELECT" then
        assert(old == "DEFENDING" and GetCurrentState() == old, "revival lost the interrupted state")
        assert(defenseEnds == 0)
        assert(Player.hp == Player.maxhp and Player.maxhp == 91 and #Wave == 0)
        assert(Arena.currentwidth == 565 and Arena.currentheight == 130)
    end
end

function DefenseEnding()
    assert(deaths == 2 and Player.hp == Player.maxhp and GetCurrentState() == "ACTIONSELECT")
    defenseEnds = defenseEnds + 1
    endDefense()
end
