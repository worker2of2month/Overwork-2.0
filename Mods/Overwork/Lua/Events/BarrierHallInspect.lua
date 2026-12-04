function EventPage1()
    local ru = GetLanguage() == "ru"
    local arch = Event.GetName() == "CrestedArch"
    if Event.GetDirection("Player") ~= (arch and 8 or 2) then return end
    if arch then
        General.SetDialog({
            ru and "В конце виднеется старая фиолетовая дверь." or "An old purple door is visible at the far end.",
            ru and "[color:ff0000]Я узнаю эту дверь. Это дорога домой." or "[color:ff0000]I recognize that door. This is the way home."
        }, true, nil, false)
    else
        General.SetDialog(ru and "Этот проход ведёт в тронный зал." or "This passage leads to the throne room.", true)
    end
end
