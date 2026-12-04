function EventPage1()
    local thought = GetLanguage() == "ru"
        and "Я касаюсь ветки. Под пальцами трескается обугленная кора."
        or "I touch the branch. The charred bark cracks under my fingers."
    General.SetDialog({"[color:ff0000]" .. thought}, true)
end
