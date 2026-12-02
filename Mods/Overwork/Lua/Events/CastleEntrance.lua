function EventPage0()
    Player.SetName("Chara")
    Player.SetLevel(20)
    Player.SetHP(Player.GetMaxHP())
end

function EventPage1()
    if GetLanguage() == "ru" then
        General.SetDialog({"За спиной затихает эхо.\nОтсюда видна дверь тронного зала, в другом конце коридора."}, false)
    else
        General.SetDialog({"The echo fades behind you.\nYou can see the throne room door at the far end of the corridor."}, false)
    end
end
