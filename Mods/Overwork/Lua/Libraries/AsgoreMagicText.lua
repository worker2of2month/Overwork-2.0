local ru = {
    names = {cleanse = "Очищение", counter = "Ответный удар", armor = "Броня", endure = "Выдержка", taunt = "Насмешка", extinguish = "Потушить себя", heal = "Лечение",
             chain = "Цепной разрыв", rime = "Иней", breach = "Просвет", sap = "Живица", mend = "Малое лечение"},
    reasons = {charge = "Мало заряда HATE.", maxhp = "Максимум ОЗ уже восстановлен.", active = "Заклинание уже действует.",
               wave = "Следующая атака предрешена.", notBurning = "Я и так не горю.", fullHP = "ОЗ уже полны.", turn = "Я уже колдовал в этот ход.",
               healCooldown = "Ходов до лечения: %d.", mendCooldown = "Ходов до малого лечения: %d."},
    cast = {
        cleanse = "Мой максимум вырос на %d ОЗ. Теперь можно лечиться.",
        counter = "Можно бить. Если за весь свой ход Азгор меня не заденет, я ударю ещё раз.",
        armor = "Теперь я под защитой. Ходов брони: %d.",
        endure = "Пусть только заденет меня красным трезубцем.",
        taunt = "Я улыбаюсь. Его взгляд падает на трезубец.",
        extinguish = "Я сбил пламя.",
        heal = "Я снова в полном здравии. Огонь погас.",
        mend = "Боль немного утихла.",
        chain = "Первые два удара рассыплются, не долетев.",
        rime = "Иней ложится на арену. Всё движется медленнее.",
        breach = "Я раздвину корни и пламя. Везде будет просвет.",
        sap = "Я чувствую тёплую каплю на ладони."
    },
    phaseTwoCast = {
        counter = "Если увернусь от всех атак, ударю в ответ и получу ещё 45 HATE."
    },
    -- Phase 3 (the barrier): the same five spells against fire and steel.
    barrier = {
        title = "Магия барьера",
        names = {sap = "Второе дыхание"},
        descriptions = {
            chain = "Два первых попадания за волну рассыплются вместе\nс огнём и сталью рядом. После каждого щит на 0,75 с.",
            rime = "Вся волна на 15% медленнее, кроме копий у щита\nи моего сердца. Огонь гаснет и не подожжёт меня.",
            breach = "Шире станут проходы в стенах огня и в огненном\nдожде, а также промежутки между зубцами трезубца.",
            sap = "За каждые 3 секунды волны без попаданий\nверну 2 ОЗ. Попадание начинает отсчёт заново."
        },
        cast = {
            breach = "Теперь между ударами есть просвет. Я пройду.",
            sap = "Дыши. Пока он промахивается, я прихожу в себя."
        }
    },
    wardDescriptions = {
        chain = "Два первых попадания за волну рассыплются вместе\nсо снарядами рядом. После каждого щит на 0,75 с.",
        rime = "Вся волна на 15% медленнее, кроме копий у щита\nи моего сердца. Огонь гаснет и не подожжёт меня.",
        breach = "Проходы в стенах, кольцах и воротах станут шире.\nВсю волну корни наносят вдвое меньше урона.",
        sap = "За каждые 3 секунды волны без попаданий живица\nвернёт 2 ОЗ. Попадание начинает отсчёт заново.",
        extinguish = "Погашу ожог. До конца следующей волны огонь\nне подожжёт меня и не отнимет максимум ОЗ.",
        armor = "Шесть ходов я получаю лишь треть урона\nот попаданий и ожогов.",
        endure = "Как только трезубец попадёт, этот и все его удары\nдо конца волны нанесут не больше 2 урона.",
        taunt = "Каждый замах трезубца длится на 0,4 сек. дольше.\nВсю волну я получаю лишь треть урона от него."
    },
    rootDescriptions = {
        mend = "Сразу восстановлю до 24 ОЗ. Смогу повторить\nпосле двух атак противника.",
        extinguish = "Собью огонь сейчас. Иначе в начале следующей\nатаки ожог отнимет ещё 2 ОЗ.",
        taunt = "Увижу первый замах раньше. До конца атаки\nтрезубец наносит вдвое меньше урона.",
        counter = "Если увернусь от всех атак за ход, ударю\nв ответ и получу ещё 45 HATE."
    },
    descriptions = {
        cleanse = "Я верну весь потерянный максимум ОЗ.\nЧтобы заполнить шкалу, мне понадобится лечение.",
        counter = "Если я увернусь от всех ударов на следующем ходу\nАзгора, то сразу атакую ещё раз.",
        armor = "Четыре хода я получаю вдвое меньше урона\nот попаданий и ожогов.",
        endure = "Когда красный трезубец попадёт, этот и все его\nудары до конца атаки нанесут не больше 5 урона.",
        taunt = "Вынужу Азгора бросить трезубец. Замах увижу раньше.\nВсю атаку трезубец наносит вдвое меньше урона.",
        extinguish = "Я потушу огонь на себе. Следующее попадание\nогнём может снова меня поджечь.",
        heal = "Раз в 5 ходов я могу вернуть максимум ОЗ,\nполностью вылечиться и потушить огонь."
    }
}

local en = {
    names = {cleanse = "Cleanse", counter = "Counter", armor = "Armor", endure = "Endure", taunt = "Taunt", extinguish = "Extinguish", heal = "Heal",
             chain = "Chain Break", rime = "Rime", breach = "Breach", sap = "Sap", mend = "Mend"},
    reasons = {charge = "Not enough HATE.", maxhp = "Max HP is already restored.", active = "That spell is already active.",
               wave = "The next attack is already set.", notBurning = "I'm not on fire.", fullHP = "My HP is already full.", turn = "I've already cast a spell this turn.",
               healCooldown = "Turns until Heal: %d.", mendCooldown = "Turns until Mend: %d."},
    cast = {
        cleanse = "I got %d max HP back. Now I can heal into it.",
        counter = "I'm ready. I can strike now, then strike again if I dodge everything.",
        armor = "I'm protected for %d enemy turns.",
        endure = "I'm ready for the red trident.",
        taunt = "I smile. His eyes drop to the trident.",
        extinguish = "I put the fire out.",
        heal = "I'm back at full strength. The fire is out.",
        mend = "The pain eases a little.",
        chain = "The first two hits will scatter before they land.",
        rime = "Frost settles over the arena. Everything slows down.",
        breach = "I'll part the roots and the flames. There'll be a way through.",
        sap = "I feel a warm drop in my palm."
    },
    phaseTwoCast = {
        counter = "If I dodge every hit, I'll strike back and earn an extra 45 HATE."
    },
    -- Phase 3 (the barrier): the same five spells against fire and steel.
    barrier = {
        title = "Barrier magic",
        names = {sap = "Second Wind"},
        descriptions = {
            chain = "The first two hits this wave shatter, along with\nthe fire and steel near me. Each leaves a 0.75 s shield.",
            rime = "The whole wave runs 15% slower, except the shield's\nspears and my heart. Fire goes out and can't ignite me.",
            breach = "The gaps in fire walls and fire rain will be wider,\nand so will the spaces between the trident's prongs.",
            sap = "I'll recover 2 HP for every 3 seconds this wave\nwithout a hit. A hit starts the count again."
        },
        cast = {
            breach = "There's an opening between his strikes. I can get through.",
            sap = "Breathe. While he keeps missing, I'll recover."
        }
    },
    wardDescriptions = {
        chain = "The first two hits this wave shatter, along with\nthe projectiles near me. Each leaves a 0.75 s shield.",
        rime = "The whole wave runs 15% slower, except the shield's\nspears and my heart. Fire goes out and can't ignite me.",
        breach = "Gaps in walls, rings and gates will be wider.\nRoots deal half damage for the whole wave.",
        sap = "The sap restores 2 HP for every 3 seconds this\nwave without a hit. A hit starts the count again.",
        extinguish = "I'll put out the burn. Until the next wave ends,\nfire can't ignite me or lower my max HP.",
        armor = "For six enemy turns I'll take only a third\nof the damage from hits and burns.",
        endure = "Once the trident hits me, that hit and every other\ntrident hit this wave deal at most 2 damage.",
        taunt = "Each trident windup takes 0.4 seconds longer.\nI'll take a third of its damage for the whole wave."
    },
    rootDescriptions = {
        mend = "I'll restore up to 24 HP right away. I can cast it\nagain after two enemy attacks.",
        extinguish = "I'll put the fire out. Otherwise the burn costs\n2 more HP when the next attack begins.",
        taunt = "I'll see the first trident swing coming sooner.\nTrident hits deal half damage for the whole wave.",
        counter = "If I dodge every hit this turn, I'll strike back\nand earn an extra 45 HATE."
    },
    descriptions = {
        cleanse = "I'll restore all my lost max HP. I'll still need\nto heal to fill that space.",
        counter = "If I dodge every hit on Asgore's next turn,\nI'll get an extra strike.",
        armor = "For four enemy turns I'll take half damage\nfrom hits and burns.",
        endure = "Once the red trident hits me, that hit and every\nred hit for the rest of the wave deal at most 5.",
        taunt = "I'll bait a trident throw and see it coming sooner.\nTrident hits deal half damage for the whole wave.",
        extinguish = "I'll put the fire out. Another fire hit\ncan set me alight again.",
        heal = "Once every 5 turns I can restore my max HP,\nheal to full and put the fire out."
    }
}

return {ru = ru, en = en}
