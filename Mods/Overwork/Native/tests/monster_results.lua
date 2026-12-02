enemies = {"Asgore", "Asgore"}
enemypositions = {{-95, 0}, {95, 0}}
encountertext = ""
local frames, victory = 0, false
local showResult = BattleDialog
function BattleDialog(lines)
    if type(lines) == "table" and lines[1]:find("YOU WON!", 1, true) then
        assert(lines[1]:find("10 XP and 40 gold", 1, true))
        assert(Inventory.ItemCount == 1 and Inventory.GetItem(1) == "Starfait")
        assert(not pcall(Inventory.AddItem, "Victory Token"))
        victory = true
    end
    return showResult(lines)
end
function EncounterStarting()
    Inventory.AddCustomItems({"Victory Token"}, {3})
    Inventory.SetInventory({"Victory Token", "Starfait", "Victory Token"})
    for _, enemy in ipairs(enemies) do
        enemy.Call("SetSprite", "ut-heart")
        enemy.monstersprite.Scale(4, 4)
        assert(not pcall(enemy.monstersprite.Dust, false))
    end
end
function Update()
    frames = frames + 1
    if frames == 15 then
        enemies[1].Call("Spare", false)
        enemies[1].Call("Spare", false)
        assert(not enemies[1].isactive and enemies[1].monstersprite.alpha == .4)
        assert(enemies[2].isactive and not victory)
    elseif frames == 25 then
        enemies[2].Call("Kill", false)
        assert(not enemies[2].isactive and enemies[2].monstersprite.alpha == 0)
        assert(victory and Player.lv == 2)
    elseif frames == 150 then
        print("spare and kill rewards verified")
        State("DONE")
    end
end
