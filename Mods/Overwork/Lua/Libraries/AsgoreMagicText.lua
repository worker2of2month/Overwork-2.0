local ru = {
    names = {cleanse = "Очищение", counter = "Ответный удар", armor = "Броня", endure = "Выдержка", taunt = "Насмешка", extinguish = "Потушить себя"},
    reasons = {charge = "Мало заряда HATE.", maxhp = "Максимум ОЗ уже восстановлен.", active = "Заклинание уже действует.",
               wave = "Следующая атака предрешена.", notBurning = "Я и так не горю."},
    cast = {
        cleanse = "Мой максимум вырос на %d ОЗ. Теперь можно лечиться.",
        counter = "Можно бить. Если за весь свой ход Азгор меня не заденет, я ударю ещё раз.",
        armor = "Броня выдержит две атаки Азгора.",
        endure = "Я выдержу один удар красного трезубца.",
        taunt = "Я улыбаюсь. Его взгляд падает на трезубец.",
        extinguish = "Я сбила пламя."
    },
    tutorial = function(m, coldHealAmount, burnTicksPerHit, hatePerHit)
        return {
            ("Видишь шкалу HATE справа? Я трачу этот заряд на заклинания. Больше %d очков мне не накопить."):format(m.capacity),
            "После заклинания ход всё ещё мой. Я могу ударить, съесть пирог или снова открыть HATE.",
            ("Когда Азгор попадает в меня, мой заряд растёт на %d. В конце его хода я получаю ещё %d."):format(m.hitGain, m.phaseGain),
            ("Каждый удар трезубца снижает мой максимум на %d ОЗ. Край шкалы чернеет."):format(hatePerHit),
            ('"Очищение" поднимет мой максимум. Было 30 ОЗ из 40? Станет 30 из %d. Теперь можно лечиться.'):format(40 + m.cleanseAmount),
            ("От каждого огненного удара ещё %d ОЗ горят оранжевым. Теряю по 1 в секунду. Последнее ОЗ останется."):format(burnTicksPerHit),
            ('Можно выбрать "Потушить себя" за %d HATE. Огонь погаснет, но я могу загореться снова.'):format(m.costs.extinguish),
            ('"Холодный" потушит огонь и вернёт до %d ОЗ. Чёрная полоса останется.'):format(coldHealAmount),
            "До конца следующего хода Азгора я не загорюсь. Но огненный шар всё ещё ранит.",
            '"Брони" хватит на два хода Азгора. Пока я под защитой, его удары вдвое слабее.',
            'С "Выдержкой" первый удар красным трезубцем на следующем ходу снимет 5 ОЗ вместо 33.',
            'Я выбираю "Насмешку", и Азгор бросает трезубец. Я раньше вижу замах, а первый удар вдвое слабее.',
            'Я готовлю "Ответный удар" и могу тут же выбрать FIGHT.',
            "Если за свой ход Азгор ни разу меня не заденет, я сама ударю снова. Иначе я зря потрачу заряд.",
            "Даже если я промахнусь в свой ход, ответный удар засчитается. Потом Азгор снова атакует.",
            "Пока мы говорим, огонь меня не жжёт. Нажми X, когда захочешь вернуться к заклинаниям."
        }
    end
}

local en = {
    names = {cleanse = "Cleanse", counter = "Counter", armor = "Armor", endure = "Endure", taunt = "Taunt", extinguish = "Extinguish"},
    reasons = {charge = "Not enough HATE.", maxhp = "Max HP is already restored.", active = "That spell is already active.",
               wave = "The next attack is already set.", notBurning = "I'm not on fire."},
    cast = {
        cleanse = "I got %d max HP back. Now I can heal into it.",
        counter = "I'm ready. I can strike now, then strike again if I dodge everything.",
        armor = "My armor will last two attacks.",
        endure = "I can take one hit from the red trident.",
        taunt = "I smile. His eyes drop to the trident.",
        extinguish = "I put the fire out."
    },
    tutorial = function(m, coldHealAmount, burnTicksPerHit, hatePerHit)
        return {
            "I'm Chara. My HATE gauge is on the right. The fire can wait while we talk.",
            "After a spell, it's still my turn. I can attack, use an item, or open HATE again.",
            ("I get %d charge for surviving a wave and %d whenever a shot hits me. I can hold %d."):format(m.phaseGain, m.hitGain, m.capacity),
            ("Each trident hit takes %d off my max HP. That's the black edge on my bar."):format(hatePerHit),
            ("Cleanse gives me back up to %d max HP. I'll still need to heal to fill that space."):format(m.cleanseAmount),
            ("Each fire hit adds %d HP to the orange part of my bar. I lose one HP per second and keep my last HP."):format(burnTicksPerHit),
            ("I can spend %d HATE on Extinguish to put the fire out. I can still catch fire again."):format(m.costs.extinguish),
            ("Cold puts the fire out and heals up to %d HP."):format(coldHealAmount),
            "Fireballs still hurt, but I can't catch fire until his next attack ends.",
            "Armor halves the damage I take from hits for two attacks. The trident can still take my max HP.",
            "With Endure, the first red trident that hits me next wave deals 5 base damage instead of 33.",
            "I Taunt him into a throw. I see it coming sooner. The first trident hit deals half damage.",
            "I can ready a Counter and still FIGHT. If I dodge every shot, I strike again.",
            "Even if my first swing misses, my Counter still counts. Then Asgore takes his turn.",
            "If a shot hits me, I lose the Counter and the charge I spent."
        }
    end
}

return {ru = ru, en = en}
