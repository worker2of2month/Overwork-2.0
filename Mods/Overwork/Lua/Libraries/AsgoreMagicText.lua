local ru = {
    names = {cleanse = "Очищение", counter = "Ответный удар", armor = "Броня", endure = "Выдержка", taunt = "Насмешка", extinguish = "Потушить себя", heal = "Лечение",
             breach = "Просвет", anchor = "Якорь", chain = "Цепной разрыв"},
    reasons = {charge = "Мало заряда HATE.", maxhp = "Максимум ОЗ уже восстановлен.", active = "Заклинание уже действует.",
               wave = "Следующая атака предрешена.", notBurning = "Я и так не горю.", fullHP = "ОЗ уже полны.", turn = "Я уже колдовала в этот ход.",
               noEcho = "Нужна атака с возвратом к метке."},
    cast = {
        cleanse = "Мой максимум вырос на %d ОЗ. Теперь можно лечиться.",
        counter = "Можно бить. Если за весь свой ход Азгор меня не заденет, я ударю ещё раз.",
        armor = "Броня выдержит две атаки Азгора.",
        endure = "Я выдержу один удар красного трезубца.",
        taunt = "Я улыбаюсь. Его взгляд падает на трезубец.",
        extinguish = "Я сбила пламя.",
        heal = "Я снова в полном здравии. Огонь погас.",
        breach = "Я раздвину корни. В их строю появится просвет.",
        anchor = "Первая метка меня не вернёт. Пусть бьёт туда, где я стояла.",
        chain = "Первая атака, которая меня заденет, рассыплется."
    },
    phaseTwoCast = {counter = "Один чистый ход принесёт мне ещё 45 HATE."},
    rootDescriptions = {
        breach = "На ход уберу среднюю полосу корней и расширю\nпроход в кольцах семян. Трезубец пройдёт как обычно.",
        anchor = "Один раз останусь на месте при возврате.\nТрезубец и корни ударят по старой метке.",
        chain = "Первое попадание за ход погасит снаряды на арене.\nЩит выдержит один раз.",
        endure = "Первый красный трезубец в следующей атаке\nнанесёт мне 5 урона вместо 10.",
        taunt = "Увижу первый замах трезубца раньше. Первое\nпопадание трезубцем нанесёт половину урона.",
        counter = "Увернусь от всех атак за ход и получу ещё\n45 HATE сверх обычного заряда."
    },
    descriptions = {
        cleanse = "Я верну весь потерянный максимум ОЗ.\nЧтобы заполнить шкалу, мне понадобится лечение.",
        counter = "Если я увернусь от всех ударов на следующем ходу\nАзгора, то сразу атакую ещё раз.",
        armor = "Два хода Азгора я получаю вдвое меньше урона.\nТрезубец всё ещё может снизить мой максимум ОЗ.",
        endure = "В следующую атаку первый удар красным трезубцем\nнанесёт мне 5 урона вместо 33.",
        taunt = "Я вынужу Азгора бросить трезубец. Увижу замах\nраньше, а первый удар трезубцем будет вдвое слабее.",
        extinguish = "Я потушу огонь на себе. Следующее попадание\nогнём может снова меня поджечь.",
        heal = "Я верну потерянный максимум ОЗ, полностью\nвылечусь и потушу огонь на себе."
    }
}

local en = {
    names = {cleanse = "Cleanse", counter = "Counter", armor = "Armor", endure = "Endure", taunt = "Taunt", extinguish = "Extinguish", heal = "Heal",
             breach = "Breach", anchor = "Anchor", chain = "Chain Break"},
    reasons = {charge = "Not enough HATE.", maxhp = "Max HP is already restored.", active = "That spell is already active.",
               wave = "The next attack is already set.", notBurning = "I'm not on fire.", fullHP = "My HP is already full.", turn = "I've already cast a spell this turn.",
               noEcho = "Requires an attack with a recall mark."},
    cast = {
        cleanse = "I got %d max HP back. Now I can heal into it.",
        counter = "I'm ready. I can strike now, then strike again if I dodge everything.",
        armor = "My armor will last two attacks.",
        endure = "I can take one hit from the red trident.",
        taunt = "I smile. His eyes drop to the trident.",
        extinguish = "I put the fire out.",
        heal = "I'm back at full strength. The fire is out.",
        breach = "I'll part the roots. There'll be a gap in their ranks.",
        anchor = "The first mark won't pull me back. Let him strike where I stood.",
        chain = "The first volley to touch me will scatter."
    },
    phaseTwoCast = {counter = "A flawless turn will earn me an extra 45 HATE."},
    rootDescriptions = {
        breach = "For one wave I'll clear the middle root lane and\nwiden the gaps in seed rings. The trident still strikes.",
        anchor = "I'll resist the first recall this turn. The trident\nand roots will still strike the marked spot.",
        chain = "The first hit this turn will clear the projectiles\non screen. The shield works once.",
        endure = "On the next wave, the first red trident to hit\nme deals 5 damage instead of 10.",
        taunt = "I'll see the first trident swing coming sooner.\nThe first trident hit deals half damage.",
        counter = "Dodge every hit this turn to earn 45 HATE\non top of the usual charge."
    },
    descriptions = {
        cleanse = "I'll restore all my lost max HP. I'll still need\nto heal to fill that space.",
        counter = "If I dodge every hit on Asgore's next turn,\nI'll get an extra strike.",
        armor = "I'll take half damage for two enemy turns.\nThe trident can still reduce my max HP.",
        endure = "On the next wave, the first red trident to hit\nme deals 5 damage instead of 33.",
        taunt = "I'll bait a trident throw. I'll see it coming\nsooner and take half damage from its first hit.",
        extinguish = "I'll put the fire out. Another fire hit\ncan set me alight again.",
        heal = "I'll restore all my lost max HP, heal to full,\nand put the fire out."
    }
}

return {ru = ru, en = en}
