-- Confirm starts the absorption and the change into the phase 3.5 king.
-- Confirm again resets the scene. Cancel leaves.
enemies = {}
music = ""
local scene, ready

local function build()
    scene = require("Animations/asgore_barrier_battle")({
        onAscend = function() ready = true end
    })
end

function EncounterStarting()
    CreateState("ASGOREBARRIERPREVIEW")
    CreateState("ASGORESOULS")
    State("ASGOREBARRIERPREVIEW")
    UI.Hide(true)
    Arena.Hide()
    Player.sprite.alpha = 0
    build()
end

function Update()
    scene.update()
    -- The scene hides the battle again while it plays; keep the heart out of view.
    Player.sprite.alpha = 0
    if Input.Cancel == 1 then State("DONE"); return end
    if Input.Confirm ~= 1 then return end
    if ready then
        ready = false
        scene.stage.refill()
        State("ASGOREBARRIERPREVIEW")
    elseif not scene.isAscended() then
        scene.finishDefense()
    end
end
