function EventPage1()
    local ru = GetLanguage() == "ru"
    General.SetChoice(ru and {"Открыть", "Уйти"} or {"Open", "Leave"},
                      ru and "Открыть сундук?" or "Open the box?")
    if lastChoice == 0 then
        Audio.PlaySound("Overworld/chest_latch", 0.6)
        Inventory.SpawnBoxMenu()
    end
end
