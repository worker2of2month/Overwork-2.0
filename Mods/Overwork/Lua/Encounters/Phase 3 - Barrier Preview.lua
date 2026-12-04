-- Confirm starts the absorption. On the white end screen, Confirm resets the scene.
enemies = {}
music = ""
local stage, sequence, finished

function EncounterStarting()
    CreateState("ASGOREBARRIERPREVIEW")
    State("ASGOREBARRIERPREVIEW")
    UI.Hide(true)
    Arena.Hide()
    Player.sprite.alpha = 0
    stage = require("Animations/asgore_barrier_stage")(92, 2, 145)
end

function Update()
    stage.update()
    if Input.Cancel == 1 then State("DONE"); return end
    if sequence and not finished then
        finished = sequence.update()
    elseif Input.Confirm == 1 then
        if finished then
            sequence.remove()
            sequence, finished = nil, false
            for i, glass in ipairs(stage.capsules) do
                glass.Set(("asgore_phase2/capsules/%03d"):format(i - 1))
            end
        else
            sequence = stage.absorb()
        end
    end
end
