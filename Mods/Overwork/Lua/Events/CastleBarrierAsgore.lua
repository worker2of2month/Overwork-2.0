function EventPage1()
    local king = Event.GetPosition("Asgore")
    local player = Event.GetPosition("Player")
    local dx, dy = player[1] - king[1], player[2] - king[2]
    if math.abs(dx) > math.abs(dy) then
        Event.SetDirection("Asgore", dx < 0 and 4 or 6)
    else
        Event.SetDirection("Asgore", dy < 0 and 2 or 8)
    end
    General.Wait(12)
    local russian = GetLanguage() == "ru"
    local voice = "[voice:v_fluffybuns]"
    General.SetDialog({
        voice .. (russian and "Я слышал твои шаги ещё на лестнице, дитя." or "I heard your footsteps on the stairs, child."),
        voice .. (russian and "Дай им ещё немного времени." or "Give them a little more time.")
    }, true, {"Asgore/attentive", "Asgore/downcast"}, false)
    Event.SetDirection("Asgore", 8)
end
