function EventPage0()
    Player.SetName("Chara")
    Player.SetLevel(20)
    Player.SetHP(Player.GetMaxHP())
    if Event.GetPage("Entrance") == 1 then
        if Inventory.GetItemCount() == 0 then
            for _, item in ipairs(require "Libraries/AsgoreStartingItems") do
                Inventory.AddItem(item)
            end
        end
        SetRealGlobal("Overwork.Castle.PackedBag", true)
        Event.SetPage("Entrance", 2)
    end
end

function EventPage2()
    if GetLanguage() == "ru" then
        General.SetDialog({"За спиной затихает эхо.\nОтсюда видна дверь тронного зала, в другом конце коридора."}, false)
    else
        General.SetDialog({"The echo fades behind you.\nYou can see the throne room door at the far end of the corridor."}, false)
    end
end
