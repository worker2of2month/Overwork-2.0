resumeAsgoreCheckpoint = true
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update = Update
function Update()
    update()
    assert(GetCurrentState() == "ACTIONSELECT", "continue replayed the intro or skipped the first phase")
    assert(Player.hp == 99 and UI.hatebtn and not enemies[1].exhausted)
    if GetAlMightyGlobal("Overwork.Asgore.LastDefeat") then
        print("continued directly into the fight after death")
        State("DONE")
    else
        print("dying before the later checkpoint")
        Player.Hurt(9999)
    end
end
