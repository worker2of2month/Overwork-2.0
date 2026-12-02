function EventPage1()
    SetRealGlobal("reward_mode", Event.GetName())
    Player.SetEXP(5)
    Player.SetGold(8)
    Player.SetHP(7)
    Inventory.AddItem("Monster Candy")
    General.SetBattle("rewards", "instant")
end

function EventPage0()
    local mode = GetRealGlobal("reward_mode")
    if not mode then return end
    assert(GetRealGlobal("reward_dialog_checked"), "left before checking result")
    local earnedXP = mode == "reward_flee" or mode == "reward_victory"
    assert(Player.GetEXP() == (earnedXP and 15 or 5))
    assert(Player.GetLevel() == (earnedXP and 2 or 1))
    assert(Player.GetHP() == 7)
    local gold = {reward_flee = 28, reward_custom = 8, reward_victory = 48, reward_spare = 48}
    assert(Player.GetGold() == gold[mode])
    assert(Inventory.GetItemCount() == 1 and Inventory.GetItemID("Monster Candy") == 1)
    print("reward round trip verified", mode)
    Misc.DestroyWindow()
end
