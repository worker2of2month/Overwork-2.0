function EventPage1()
    if GetLanguage() == "ru" then
        General.SetDialog({
            "[color:ff0000]Я вижу за решёткой лестницу вниз. Там кто-то считает детские голоса.",
            "[color:ff0000]Я задеваю колокольчик. Счёт обрывается. За решёткой тихо задвигают засов."
        }, true)
    else
        General.SetDialog({
            "[color:ff0000]I see stairs leading down behind the grate. Someone below is counting children's voices.",
            "[color:ff0000]I brush the bell. The counting stops. A bolt slides quietly shut on the other side."
        }, true)
    end
end
