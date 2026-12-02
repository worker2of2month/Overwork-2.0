local finish = DefenseEnding
function DefenseEnding()
    if enemies[1].landedHits == 30 and Wave[1] and Wave[1].scriptname == "ASGORE_phase1_tridentswing" then
        Inventory.SetInventory({"Toy Knife", "Faded Ribbon"})
        Inventory.UseItem(1)
        Inventory.UseItem(1)
        Inventory.SetInventory({"Snowman Piece", "Legendary Hero", "Snowman Piece"})
        Player.maxhp = 85
        Player.hp = 37
        Player.atk = 62
        Player.def = 44
        ShowHateButton()
    end
    finish()
end
