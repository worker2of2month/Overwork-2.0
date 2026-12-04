enemies = {"Asgore"}
enemypositions = {{0, 0}}

function EncounterStarting()
    SetRealGlobal("Overwork.Asgore.Difficulty", 4)
    -- Opening, first stagger, counter at the stagger, rescue, six-soul midpoint.
    SaveAsgoreCheckpoint(1, false, 0, 0, true)
    SaveAsgoreCheckpoint(1, true, 0, 0, false)
    SaveAsgoreCheckpoint(1, true, 0, 0, false, 0, 0, false, false, false, true)
    SaveAsgoreCheckpoint(1, true, 0, 0, false, 0, 0, false, false, false, false, true)
    SaveAsgoreCheckpoint(1, true, 0, 0, false, 0, 0, false, false, false, false, true, 0, 15, 16)
    print("checked all battle checkpoint boundaries")
    State("DONE")
end
