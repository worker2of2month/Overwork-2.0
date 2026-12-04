function EventPage0()
    Player.SetName("CHARA")
    Player.SetLevel(20)
    Player.SetHP(Player.GetMaxHP())
    if Event.GetPage("Entrance") == 1 then
        -- Keep the previous fight available to Continue until this run reaches Asgore.
        local history = require "Libraries/AsgoreRunHistory"
        SetRealGlobal("Overwork.Castle.Run", (history.get("Overwork.Asgore.Run") or 0) + 1)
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
    local line = GetLanguage() == "ru" and "Я не хочу возращаться туда." or "I don't want to go back there."
    General.SetDialog({"[color:ff0000]" .. line}, true)
end
