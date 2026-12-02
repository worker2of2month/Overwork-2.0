enemies = {"Asgore", "Asgore"}
enemypositions = {{-120, 0}, {120, 0}}
local phase, starts, ends = 1, 0, 0
local seen, waiting = {}, 0
local shortVoice, longVoice = false, false

function EncounterStarting()
    Input = setmetatable({}, {__index = Input})
    for i, enemy in ipairs(enemies) do
        enemy.EnemyDialogueStarting = function() starts = starts + 1 end
        enemy.EnemyDialogueEnding = function() ends = ends + 1 end
        enemy.Seen = function(page) seen[i .. ":" .. page] = true end
        enemy.Unexpected = function() error("the other speaker should already be on page two") end
    end
    enemies[1].font = "missing-speaker-typeface"
    enemies[1].currentdialogue = {"[speed:0]Go[next]", "[speed:0][func:Seen,2]A"}
    enemies[2].currentdialogue = {"[w:500][func:Unexpected]", "[speed:0][func:Seen,2]B[nextthisnow]", "[speed:0][func:Seen,3]C"}
    State("ENEMYDIALOGUE")
end

function Update()
    if phase==3 then
        local i=1
        while NewAudio.Exists("BubbleSound"..i) do
            local voice=NewAudio.GetAudioName("BubbleSound"..i,false)
            shortVoice=shortVoice or voice=="voices/v_sans"
            longVoice=longVoice or voice=="voices/v_papyrus"
            i=i+1
        end
    end
    Input.Confirm, Input.Cancel = 0, 0
    if phase == 1 and seen["2:3"] then
        assert(starts == 2 and seen["1:2"] and seen["2:2"])
        assert(Time.frameCount < 60)
        Input.Confirm = 1
    elseif phase == 2 then
        waiting = waiting + 1
        assert(GetCurrentState() == "ENEMYDIALOGUE")
        if waiting < 8 then Input.Cancel = 1 else Input.Confirm = 1 end
        assert(waiting < 12, "confirm did not finish single-page dialogue")
    end
end

function EnteringState(next)
    if next == "DEFENDING" then
        if phase == 1 then
            assert(ends == 2)
            phase = 2
            Input.Confirm = 0
            -- An encounter-level handler takes precedence over monster handlers.
            EnemyDialogueStarting = function()
                for _, enemy in ipairs(enemies) do enemy.currentdialogue = {"[w:500]still talking"} end
            end
            State("ENEMYDIALOGUE")
        elseif phase==2 then
            assert(waiting >= 8 and ends == 4 and starts == 2)
            phase=3
            Input.Confirm=0
            EnemyDialogueStarting=function()
                enemies[1].currentdialogue={"[speed:0]A[finished]","[speed:0][voice:v_sans]A[func:Seen,first][finished]"}
                enemies[2].currentdialogue={"[w:3][func:Seen,late][finished]","[speed:0][voice:v_papyrus]ABCDE[func:Seen,second][finished]"}
            end
            State("ENEMYDIALOGUE")
        else
            assert(ends==6 and seen["1:first"] and seen["2:late"] and seen["2:second"])
            assert(not shortVoice and longVoice)
            print("simultaneous monster dialogue and skip controls verified")
            State("DONE")
        end
    end
end
