local ru = {
    names = {cleanse = "Очищение", counter = "Ответный удар", armor = "Броня", endure = "Выдержка", taunt = "Насмешка", extinguish = "Потушить себя", heal = "Лечение"},
    reasons = {charge = "Мало заряда HATE.", maxhp = "Максимум ОЗ уже восстановлен.", active = "Заклинание уже действует.",
               wave = "Следующая атака предрешена.", notBurning = "Я и так не горю.", fullHP = "ОЗ уже полны.", turn = "Я уже колдовала в этот ход."},
    cast = {
        cleanse = "Мой максимум вырос на %d ОЗ. Теперь можно лечиться.",
        counter = "Можно бить. Если за весь свой ход Азгор меня не заденет, я ударю ещё раз.",
        armor = "Броня выдержит две атаки Азгора.",
        endure = "Я выдержу один удар красного трезубца.",
        taunt = "Я улыбаюсь. Его взгляд падает на трезубец.",
        extinguish = "Я сбила пламя.",
        heal = "Я восстановила %g ОЗ."
    },
    tutorial = function(m, coldHealAmount, burnTicksPerHit, maxHPLoss)
        return {
            ("Видишь шкалу HATE справа? Я трачу этот заряд на заклинания. Больше %d очков мне не накопить."):format(m.capacity),
            "За ход я могу колдовать только раз. После этого я могу ударить или использовать предмет.",
            ("Когда Азгор попадает в меня, мой заряд растёт на %d. В конце его хода я получаю ещё %d."):format(m.hitGain, m.phaseGain),
            ("От удара трезубцем я теряю %d ОЗ из максимума, а от красного удара — %d."):format(maxHPLoss.trident, maxHPLoss.red),
            ('За %d HATE "Очищение" вернёт весь потерянный максимум ОЗ. Потом я смогу вылечиться едой.'):format(m.costs.cleanse),
            ('"Лечение" стоит %d HATE. Я восстановлю ОЗ до своего максимума. Чёрная полоса останется.'):format(m.costs.heal),
            ("Огненный шар или искра отнимают %d от моего максимума ОЗ. Струя огня отнимает %d."):format(maxHPLoss.fire, maxHPLoss.stream),
            ("От каждого огненного удара ещё %d ОЗ горят оранжевым. Теряю по 1 в секунду. Последнее ОЗ останется."):format(burnTicksPerHit),
            ('Можно выбрать "Потушить себя" за %d HATE. Огонь погаснет, но я могу загореться снова.'):format(m.costs.extinguish),
            ('"Холодный" потушит огонь и вернёт до %d ОЗ. Чёрная полоса останется.'):format(coldHealAmount),
            "На ход я защищена от ожогов и потери максимума ОЗ от огня. Попадания всё ещё ранят.",
            '"Брони" хватит на два хода Азгора. Пока я под защитой, его удары вдвое слабее.',
            'С "Выдержкой" первый удар красным трезубцем на следующем ходу снимет 5 ОЗ вместо 33.',
            'Я выбираю "Насмешку", и Азгор бросает трезубец. Я раньше вижу замах, а первый удар вдвое слабее.',
            'Я готовлю "Ответный удар" и могу тут же выбрать FIGHT.',
            "Если за свой ход Азгор ни разу меня не заденет, я сама ударю снова. Иначе я зря потрачу заряд.",
            "Даже если я промахнусь, ответный удар засчитается. Азгор договорит, и ход снова мой.",
            "Пока мы говорим, огонь меня не жжёт. Нажми X, когда захочешь вернуться к заклинаниям."
        }
    end
}

local en = {
    names = {cleanse = "Cleanse", counter = "Counter", armor = "Armor", endure = "Endure", taunt = "Taunt", extinguish = "Extinguish", heal = "Heal"},
    reasons = {charge = "Not enough HATE.", maxhp = "Max HP is already restored.", active = "That spell is already active.",
               wave = "The next attack is already set.", notBurning = "I'm not on fire.", fullHP = "My HP is already full.", turn = "I've already cast a spell this turn."},
    cast = {
        cleanse = "I got %d max HP back. Now I can heal into it.",
        counter = "I'm ready. I can strike now, then strike again if I dodge everything.",
        armor = "My armor will last two attacks.",
        endure = "I can take one hit from the red trident.",
        taunt = "I smile. His eyes drop to the trident.",
        extinguish = "I put the fire out.",
        heal = "I recovered %g HP."
    },
    tutorial = function(m, coldHealAmount, burnTicksPerHit, maxHPLoss)
        return {
            "I'm Chara. My HATE gauge is on the right. The fire can wait while we talk.",
            "I can cast one spell each turn. After that, I can still attack or use an item.",
            ("I get %d charge for surviving a wave and %d whenever a shot hits me. I can hold %d."):format(m.phaseGain, m.hitGain, m.capacity),
            ("A trident hit takes %d off my max HP. A red strike takes %d."):format(maxHPLoss.trident, maxHPLoss.red),
            ("For %d HATE, Cleanse restores all my lost max HP. Then I can use food to heal."):format(m.costs.cleanse),
            ("Heal costs %d HATE. It refills my HP up to my current maximum. The black part stays."):format(m.costs.heal),
            ("A fireball or spark takes %d off my max HP. A stream of fire takes %d."):format(maxHPLoss.fire, maxHPLoss.stream),
            ("Each fire hit adds %d HP to the orange part of my bar. I lose one HP per second and keep my last HP."):format(burnTicksPerHit),
            ("I can spend %d HATE on Extinguish to put the fire out. I can still catch fire again."):format(m.costs.extinguish),
            ("Cold puts the fire out and heals up to %d HP."):format(coldHealAmount),
            "For one turn, fire can't burn me or reduce my max HP. Getting hit still hurts.",
            "Armor halves the damage I take from hits for two attacks. The trident can still take my max HP.",
            "With Endure, the first red trident that hits me next wave deals 5 base damage instead of 33.",
            "I Taunt him into a throw. I see it coming sooner. The first trident hit deals half damage.",
            "I can ready a Counter and still FIGHT. If I dodge every shot, I strike again.",
            "Even if my first swing misses, my Counter counts. Once Asgore has had his say, it's my turn.",
            "If a shot hits me, I lose the Counter and the charge I spent."
        }
    end
}

return {ru = ru, en = en}
