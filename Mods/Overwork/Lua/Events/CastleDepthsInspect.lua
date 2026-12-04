local thoughts = {
    ShelterLock = {
        "Я тяну решётку на себя. По ту сторону звякает цепь.",
        "I tug on the gate. A chain rattles on the other side."
    },
    Counterweight = {
        "Я кладу ладонь на цепь. Она ещё дрожит.",
        "I lay my hand on the chain. It's still trembling."
    },
    EmptyBed = {
        "Я приподнимаю край одеяла. Простыня ещё тёплая.",
        "I lift the edge of the blanket. The sheet is still warm."
    },
    FoldedBed = {
        "Я замечаю, как ровно сложено одеяло. Даже в спешке.",
        "I notice how neatly the blanket was folded. Even in a hurry."
    },
    LastBed = {
        "Я нахожу под подушкой молочный зуб. Оставлю его здесь.",
        "I find a baby tooth under the pillow. I'll leave it here."
    },
    SealWheel = {
        "Я берусь за колесо обеими руками. Оно не поддаётся.",
        "I take the wheel in both hands. It won't budge."
    }
}

function EventPage1()
    local thought = thoughts[Event.GetName()]
    General.SetDialog({"[color:ff0000]" .. thought[GetLanguage() == "ru" and 1 or 2]}, true)
end
