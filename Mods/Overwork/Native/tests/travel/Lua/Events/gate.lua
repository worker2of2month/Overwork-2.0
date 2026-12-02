local initialized, startingName = false, nil
local function checkReturn()
    assert(Player.GetHP() == 19 and Player.GetName() == (startingName or "Иван"))
    assert(Player.GetWeapon() == "Stick" and Player.GetArmor() == "Bandage")
    assert(Player.GetATK() == 18 and Player.GetDEF() == 11)
    assert(Inventory.GetItemCount() == 4)
    assert(Inventory.GetItemID("Stick") == 1 and Inventory.GetItemID("Bandage") == 2)
    assert(Inventory.GetItemID("Empty Gun") == 3 and Inventory.GetItemID("Cowboy Hat") == 4)
    assert(Audio.tripcue=="tripcue")
    print("travel round trip verified")
    Misc.DestroyWindow()
end
function EventPage0()
    if Event.GetName() == "parallel" then
        assert(not initialized, "map initialization repeated after battle")
        initialized, startingName = true, Player.GetName()
    elseif GetRealGlobal("trip_complete") then
        checkReturn()
    end
end

function EventPage1()
    if Event.GetName() == "parallel" then
        if GetRealGlobal("trip_complete") then
            assert(initialized)
            checkReturn()
            return
        end
        assert(not pcall(General.EnterShop, "merchant", true))
        Map.SetModToLoad("")
    end
    Player.SetName("Иван")
    Inventory.AddItem("Monster Candy")
    for _,name in ipairs({"Empty Gun", "Cowboy Hat", "Stick", "Bandage", "Stick", "Bandage"}) do
        Inventory.AddItem(name)
    end
    Inventory.SetWeapon("Empty Gun")
    Inventory.SetArmor("Cowboy Hat")
    Player.SetEXP(120)
    assert(Player.GetATK() == 18 and Player.GetDEF() == 10)
    Player.SetHP(9)
    SetRealGlobal("trip_started", true)
    Event.Teleport("Player",101,203)
    Event.GetSprite("Player").absz=4
    Audio.tripcue="menuconfirm"
    assert(not pcall(General.SetBattle,"visit","unknown"))
    local mode=Event.GetName()
    SetRealGlobal("entry_frame",Time.frameCount)
    SetRealGlobal("entry_frames",mode=="normal" and 108 or mode=="fast" and 78 or 0)
    if mode=="normal" then General.SetBattle("visit",nil,true)
    else General.SetBattle("visit.lua",mode=="fast" and "Fast" or "instant",true) end
    error("event continued after scene change")
end
