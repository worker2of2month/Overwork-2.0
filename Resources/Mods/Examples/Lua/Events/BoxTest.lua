function EventPage1()
    if GetLanguage() == "ru" then
        General.SetChoice({"Да", "Нет"}, "Открыть сундук?")
    else
        General.SetChoice({"Yes", "No"}, "Use the box?")
    end
    if lastChoice == 0 then
        Inventory.SpawnBoxMenu()
    end
end
