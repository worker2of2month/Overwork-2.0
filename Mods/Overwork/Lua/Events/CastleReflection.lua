local lines = {
    StairRail = {
        ru = "Я помню каждую ступень.",
        en = "I remember every step."
    },
    ThronePlaque = {
        ru = "А вот и обитель старика..",
        en = "So this is where the old man lives.."
    },
    ThroneDoor = {
        ru = "Я знаю, кто за этой дверью.",
        en = "I know who's behind that door."
    }
}

function EventPage1()
    local name = Event.GetName()
    local thought = lines[name]
    if name == "RedCoffin" then
        thought = {ru = "Я стираю пыль. Красное сердце.", en = "I brush off the dust. A red heart."}
    elseif name:match("Coffin$") then
        thought = {ru = "Я провожу пальцем по холодному камню.", en = "I run my finger over the cold stone."}
    end
    local line = GetLanguage() == "ru" and thought.ru or thought.en
    General.SetDialog({"[color:ff0000]" .. line}, true)
end
