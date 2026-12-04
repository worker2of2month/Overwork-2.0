local thoughts = {
    FallenThrone = {"Я узнаю трон по бархату. Одна ножка отломана.", "I know this throne by its velvet. One leg has snapped off."},
    CoveredThrone = {"Я касаюсь ткани. На ней остаётся след моей руки.", "I touch the cloth. My hand leaves a print."},
    BuriedDoor = {"Ха-ха. А я думал, он останется. Азгор сбежал.", "Ha ha. And I thought he'd stay. Asgore ran away."},
    StainedGlass = {"Я всё ещё вижу крылья на стекле.", "I can still see the wings in the glass."},
    BrokenArch = {"Я провожу пальцем по камню. В трещине сажа.", "I trace a crack in the stone. My finger comes away black."},
    CrossedPillars = {"Я смотрю вверх. Вот откуда они упали.", "I look up. That's where they fell from."},
    FallenBeam = {"Я вижу, где колонна расколола пол.", "I can see where the pillar split the floor."},
    EmberBed = {"Я подношу ладонь к углям. Ещё тепло.", "I hold my hand over the embers. Still warm."},
    BurntFlowers = {"Я беру лепесток. На пальцах остаётся пепел.", "I pick up a petal. It turns to ash on my fingers."},
    WindowShards = {"Я вижу своё лицо в осколке.", "I see my face in a shard."},
    LooseStone = {"Я стираю с камня серую пыль.", "I wipe the grey dust off the stone."},
}

function EventPage1()
    local object = Event.GetName():gsub("%d+$", "")
    local russian = GetLanguage() == "ru"
    local pages = {"[color:ff0000]" .. thoughts[object][russian and 1 or 2]}
    if object == "BuriedDoor" then
        local exit = russian and "Что ж. Я найду другой выход." or "Well, then. I'll find another way out."
        pages[2] = "[color:ff0000]" .. exit
    end
    General.SetDialog(pages, true)
end
