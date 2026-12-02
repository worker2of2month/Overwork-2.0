local runtime=getmetatable(_ENV).__index
local entered, buttons, phase
local function inventoryAfterUse()
    assert(Player.GetGold() == 93 and Player.GetHP() == 16)
    assert(Player.GetWeapon() == "Empty Gun" and Player.GetWeaponATK() == 12)
    assert(Player.GetArmor() == "Cowboy Hat" and Player.GetArmorDEF() == 12)
    assert(Inventory.GetItemCount() == 2 and Inventory.GetItemID("Stick") == 1 and Inventory.GetItemID("Bandage") == 2)
end
function EventPage0()
    entered, buttons = Time.frameCount, {}
    runtime.Input = setmetatable({}, {__index = function(_, key)
        return buttons[Time.frameCount-entered] == key and 1 or 0
    end})
    Map.SetNoRandomEncounter(true)
    if GetRealGlobal("merchant_revisited") then
        assert(Player.GetName() == "Mira")
        inventoryAfterUse()
        print("saved stock, equipment, HP and gold verified")
        Misc.DestroyWindow()
    elseif GetRealGlobal("merchant_saved") or not GetRealGlobal("merchant_bought") then
        if GetRealGlobal("merchant_saved") then inventoryAfterUse()
        else
            Player.SetGold(400)
            Player.SetHP(2)
            Inventory.AddItem("Spider Cider")
        end
        Event.Teleport("Player", 350, 769)
        Event.SetDirection("Player", 2)
        buttons[31], buttons[32] = "Down", "Confirm"
    else
        local pos = Event.GetPosition("Player")
        assert(pos[1] == 347 and pos[2] == 769 and Event.GetDirection("Player") == 2)
        assert(Player.GetGold() == 93 and Inventory.GetItemCount() == 4)
        local n = 27
        local function press(key) buttons[n] = key; n = n+1 end
        local function item(row, action)
            press("Menu"); press("Confirm")
            for i = 2, row do press("Down") end
            press("Confirm")
            if action then press(action) end
            press("Confirm")
            n=n+12; press("Cancel"); n=n+2; press("Confirm"); n=n+5
        end
        item(1,"Right") -- INFO
        item(1)         -- Consume Starfait.
        item(2)         -- Equip Empty Gun; Stick goes to the end.
        item(2)         -- Equip Cowboy Hat; Bandage goes to the end.
        item(1,"Left")  -- DROP the Testing Dog.
        phase=n
    end
end
function EventPage1()
    if phase and Time.frameCount-entered >= phase then
        inventoryAfterUse()
        SetRealGlobal("merchant_saved", true)
        Player.SetName("Mira")
        General.Save(true)
        print("saved purchases after using ITEM")
        Misc.DestroyWindow()
    end
end
