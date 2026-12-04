resumeAsgoreCheckpoint = true
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update = Update
function Update()
    update()
    assert(GetCurrentState() == "ACTIONSELECT", "continue replayed the intro or skipped the first phase")
    if GetAlMightyGlobal("Overwork.Asgore.Deaths") == 0 then
        local opening = require("Libraries/AsgoreStatusText").openings[1]
        assert(encountertext == "[font:uidialog]" .. opening[GetLanguage() == "ru" and 1 or 2], encountertext)
    end
    assert(Player.hp == 99 and UI.hatebtn and not enemies[1].exhausted)
    assert(Player.weapon == "Real Knife" and Player.weaponatk == 99)
    assert(Player.armor == "Cloudy Glasses" and Player.armordef == 6)
    local chosen = {"Snowman Piece", "Snowman Piece", "Legendary Hero", "Legendary Hero", "Snowman Piece",
                    "Nice Cream", "The Locket", "Butterscotch Pie"}
    assert(Inventory.ItemCount == #chosen)
    for i, name in ipairs(chosen) do assert(Inventory.GetItem(i) == name, "wrong saved item in slot " .. i) end
    if not castleTestDie and GetAlMightyGlobal("Overwork.Asgore.LastDefeat") then
        SaveAsgoreCheckpoint(1, false, 0, 0, true)
        print("continued directly into the fight after death")
        SetAlMightyGlobal("ChestTest.EmptyNextVisit", true)
        State("DONE")
    else
        print("dying before the later checkpoint")
        Player.Hurt(9999)
    end
end
