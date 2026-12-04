local thoughts = {
    AshGauge = {
        "Я стираю пепел с мерной рейки. Вчерашняя отметка воды выше моей головы.",
        "I wipe the ash off the gauge. Yesterday's water mark is higher than my head."
    },
    CoalCart = {
        "Я роняю уголёк обратно в тележку. За стеной сразу перестают шептаться.",
        "I drop a lump of coal back into the cart. The whispering behind the wall stops."
    },
    LiftBrake = {
        "Я мог бы догнать их на подъёмнике. Но цепь у рычага перекусили.",
        "I could have caught up with them in the lift. They cut the chain beside the lever."
    },
    RationBox = {
        "Я открываю ящик с пайками. Хлеб забрали. Тяжёлые банки оставили мне.",
        "I open the ration crate. They took the bread. They left the heavy tins for me."
    },
    WarmBedroll = {
        "Я кладу ладонь на одеяло. Ещё тёплое. Второй башмак унести не успели.",
        "I lay my hand on the blanket. Still warm. They left one shoe behind."
    },
    SnaggedCloth = {
        "Я вытягиваю лоскут из решётки. Такая же кайма была на одеяле во дворе.",
        "I pull a scrap of cloth from the grate. I saw that same hem on a blanket in the yard."
    }
}

function EventPage1()
    local thought = thoughts[Event.GetName()]
    General.SetDialog({"[color:ff0000]" .. thought[GetLanguage() == "ru" and 1 or 2]}, true)
end
