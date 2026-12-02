resumeAsgoreCheckpoint = true
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update = Update
function Update()
    assert(GetCurrentState() == "DEFENDING" and Wave[1].scriptname == "ASGORE_phase1_drag")
    assert(attackTier == 1 and enemies[1].exhausted and enemies[1].landedHits == 20)
    assert(Player.hp == 37 and Player.maxhp == 85 and Player.atk == 62 and Player.def == 44)
    assert(Player.weapon == "Toy Knife" and Player.armor == "Faded Ribbon" and UI.hatebtn)
    assert(Inventory.ItemCount == 3 and Inventory.GetItem(1) == "Snowman Piece")
    assert(Inventory.GetItem(2) == "Legendary Hero" and Inventory.GetItem(3) == "Snowman Piece")
    assert(GetAlMightyGlobal("Overwork.Asgore.Attempts") == 1)
    update()
    print("phase 1.5 restored with charge " .. AsgoreMagicCharge())
    State("DONE")
end
