enemies = {"Reward"}
enemypositions = {{0,0}}
flee = true
fleesuccess = true
local frame, spared = 0, false
function EncounterStarting()
    assert(GetRealGlobal("trip_started"))
    assert(GetRealGlobal("PlayerMap")=="Hotland - Crossroads" and GetRealGlobal("ModFolder")=="travel")
    assert(GetRealGlobal("PlayerPosX")==101 and GetRealGlobal("PlayerPosY")==203 and GetRealGlobal("PlayerPosZ")==4)
    assert(Audio.tripcue=="menuconfirm")
    assert(math.abs(Time.frameCount-GetRealGlobal("entry_frame")-GetRealGlobal("entry_frames"))<=1,
           "incorrect overworld battle entry duration")
    assert(Player.name == "Иван" and Inventory.GetItem(1) == "Monster Candy")
    assert(flee and GetRealGlobal("ForceNoFlee") == true)
    assert(Player.weapon == "Empty Gun" and Player.weaponatk == 12)
    assert(Player.armor == "Cowboy Hat" and Player.armordef == 12)
    assert(Player.atk == 18 and Player.def == 10)
    Input = setmetatable({}, {__index = Input})
    State("MERCYMENU")
end
function HandleFlee(success)
    assert(spared and success)
    Player.atk, Player.def = 97, 96
    Inventory.UseItem(1)
    assert(Player.hp == 19)
    -- Leave two copies of each default in the bag. Cleanup should remove only one.
    Inventory.RemoveItem(1)
    Inventory.RemoveItem(1)
    Inventory.AddCustomItems({"Trial Blade", "Trial Vest", "Starfait"}, {1, 2, 0})
    for _,name in ipairs({"Trial Blade", "Trial Vest", "Starfait", "Starfait"}) do
        assert(Inventory.AddItem(name))
    end
    Inventory.UseItem(5)
    Inventory.UseItem(5)
    assert(Player.weapon == "Trial Blade" and Player.armor == "Trial Vest")
    SetRealGlobal("trip_complete", true)
    State("DONE")
end
function Update()
    frame = frame + 1
    Input.Down, Input.Confirm = 0, 0
    if frame == 2 then
        assert(GetCurrentState() == "MERCYMENU" and flee == false and GetRealGlobal("ForceNoFlee") == nil)
        flee = true
        Input.Down = 1
    elseif frame == 3 or frame == 7 then Input.Confirm = 1
    elseif frame == 5 then State("MERCYMENU")
    elseif frame == 6 then Input.Down = 1 end
end
function HandleSpare()
    assert(not spared)
    spared = true
    State("ACTIONSELECT")
end
