local ru = {
    names = {cleanse = "Очищение", counter = "Ответный удар", armor = "Броня", endure = "Выдержка", taunt = "Насмешка"},
    reasons = {charge = "Мало заряда HATE.", maxhp = "Максимум ОЗ уже восстановлен.", active = "Заклинание уже действует.",
               wave = "Следующая атака предрешена."},
    cast = {
        cleanse = "Мой максимум вырос на %d ОЗ. Теперь можно лечиться.",
        counter = "Можно бить. Если за весь свой ход Азгор меня не заденет, я ударю ещё раз.",
        armor = "Броня выдержит две атаки Азгора.",
        endure = "Я выдержу один удар красного трезубца.",
        taunt = "Я улыбаюсь. Его взгляд падает на трезубец."
    },
    tutorial = function(m)
        return {
            ("Видишь шкалу HATE справа? Я трачу этот заряд на заклинания. Больше %d очков мне не накопить."):format(m.capacity),
            ("За каждый удар, который я пропущу, получу %d очков. А в конце хода Азгора получу ещё %d."):format(m.hitGain, m.phaseGain),
            "Если меня заденет трезубец, мой максимум ОЗ упадёт на 1. Край шкалы почернеет.",
            ('"Очищение" поднимет мой максимум. Было 30 ОЗ из 40? Станет 30 из %d. Теперь можно лечиться.'):format(40 + m.cleanseAmount),
            "Когда я горю, оранжевая часть шкалы тает по 1 ОЗ в секунду. Последнее ОЗ огонь не тронет.",
            '"Холодный" потушит огонь. До конца следующего хода Азгора я больше не загорюсь.',
            "Но если в меня попадёт огненный шар, будет больно. И чёрная полоса от трезубца останется.",
            '"Брони" хватит на два хода Азгора. Пока я под защитой, его удары вдвое слабее.',
            'С "Выдержкой" первый удар красным трезубцем на следующем ходу снимет 5 ОЗ вместо 33.',
            'Я выбираю "Насмешку", и Азгор бросает трезубец. Я раньше вижу замах, а первый удар вдвое слабее.',
            'Обычно на магию уходит ход. Но я могу подготовить "Ответный удар" и тут же выбрать FIGHT.',
            "Если за свой ход Азгор ни разу меня не заденет, я сама ударю снова. Иначе я зря потрачу заряд.",
            "Пока мы говорим, огонь меня не жжёт. Нажми X, когда захочешь вернуться к заклинаниям."
        }
    end
}

local en = {
    names = {cleanse = "Cleanse", counter = "Counter", armor = "Armor", endure = "Endure", taunt = "Taunt"},
    reasons = {charge = "Not enough HATE.", maxhp = "Max HP is already restored.", active = "That spell is already active.",
               wave = "The next attack is already set."},
    cast = {
        cleanse = "I got %d max HP back. Now I can heal into it.",
        counter = "I'm ready. I can strike now, then strike again if I dodge everything.",
        armor = "My armor will last two attacks.",
        endure = "I can take one hit from the red trident.",
        taunt = "I smile. His eyes drop to the trident."
    },
    tutorial = function(m)
        return {
            "I'm Chara. My HATE gauge is on the right. The fire can wait while we talk.",
            ("I get %d charge for surviving a wave and %d whenever a shot hits me. I can hold %d."):format(m.phaseGain, m.hitGain, m.capacity),
            "The trident takes my max HP. See the black edge of my health bar? Even a pie can't fill it.",
            ("Cleanse gives me back up to %d max HP. I'll still need to heal to fill that space."):format(m.cleanseAmount),
            "When I'm burning, the orange part of my bar drains by one HP a second. The fire leaves my last HP.",
            "Cold puts me out. Until his next attack ends, fire can hurt me but can't ignite me.",
            "Armor halves the damage I take from hits for two attacks. The trident can still take my max HP.",
            "With Endure, the first red trident that hits me next wave deals 5 base damage instead of 33.",
            "I Taunt him into a throw. I see it coming sooner. The first trident hit deals half damage.",
            "I can ready a Counter and still FIGHT. If I dodge every shot, I strike again.",
            "If a shot hits me, I lose the Counter and the charge I spent. My other spells take a turn."
        }
    end
}

return {ru = ru, en = en}
