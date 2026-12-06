-- The training before the battle (Encounters/Training.lua). Chara walks the
-- player through each kind of attack at its gentlest, then lets each SOUL take
-- the heart once, so the battle itself no longer stops to explain them.
-- wave: a first-phase attack and its tier. duet: a phase 2.5 duet, played at
-- its first tier without the actors; its SOUL explains itself when it appears.
local lessons = {
    {wave = "ASGORE_phase1_trident", tier = 1,
     ru = "Красная рамка - путь трезубца. Уйди из неё до броска.",
     en = "The red frame is where the trident flies. Leave it before the throw."},
    {wave = "ASGORE_phase1_furrows", tier = 1,
     ru = "Огонь поджигает. Оранжевое на шкале ОЗ ещё сгорит.",
     en = "Fire sets you alight. The orange part of the bar will still burn."},
    {wave = "ASGORE_phase1_bellows", tier = 1,
     ru = "HATE копится. В меню HATE есть лечение и броня. Одно заклинание за ход.",
     en = "HATE builds up. The HATE menu heals and shields. One spell a turn."},
    {wave = "ASGORE_phase1_tridentswing", tier = 1,
     ru = "Глаз вспыхнет. Оранжевый - двигайся, голубой - замри.",
     en = "His eye will flash. Orange - keep moving. Cyan - stand still."},
    {duet = "roots",
     ru = "Потом он отдаст тебе души. Голубая первая.",
     en = "Later he'll hand you the SOULs. Cyan first."},
    {duet = "ring", ru = "Оранжевая.", en = "Orange."},
    {duet = "hedge", ru = "Фиолетовая.", en = "Purple."},
    {duet = "volley", ru = "Зелёная.", en = "Green."},
    {duet = "bloom", ru = "Жёлтая.", en = "Yellow."},
    {duet = "scythes", ru = "И синяя. Последняя.", en = "And blue. The last one."}
}

local text = {
    ru = {opening = "Тренировка. Он не знает, что мы здесь.",
          skip = "C - закончить тренировку",
          closing = "Хватит. Дальше всё по-настоящему.",
          ended = "Ладно. Остальное увидишь в бою."},
    en = {opening = "Training. He doesn't know we're here.",
          skip = "C - end the training",
          closing = "That's enough. From here on it's real.",
          ended = "Fine. You'll see the rest in the fight."}
}

return {lessons = lessons, text = text, doneKey = "Overwork.Training.Done", askedKey = "Overwork.Training.Asked"}
