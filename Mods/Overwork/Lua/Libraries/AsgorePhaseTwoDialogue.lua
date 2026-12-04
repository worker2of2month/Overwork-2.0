local function king(ru, en)
    return {speaker=1, ru=ru, en=en}
end

local function flower(ru, en)
    return {speaker=2, ru=ru, en=en}
end

return {
    turns = {
        {king("Я оттесню человека от капсул.", "I'll draw the human away from the capsules."),
         flower("Хорошо. Только дай мне вылезти.", "Fine. Give me room to come up.")},
        {flower("Сверху эти трещины почти не видны, да?", "Hard to see the cracks from up there, huh?")},
        {king("За моей спиной целый город.", "There's a whole city behind me.")},
        {flower("Опять смотришь на трезубец. Очень удобно.", "Watching the trident again? Works for me.")},
        {king("Замри на миг. Дым сейчас осядет.", "Hold still a moment. The smoke will clear.")},
        {flower("Можешь бить. Ты перед замахом всегда меняешь хват.", "Go ahead. You always shift your grip before you swing.")},
        {king("Откуда ты знаешь?", "How did you know that?")},
        {flower("Из-под пола много чего видно.", "You see a lot from under the floor.")},
        {king("Между нами осталась щель.", "There's a gap between us."),
         flower("Вижу. Пусть попробует.", "I see it. Let the human try.")},
        {flower("Ну вот. Всего-то надо было дать тебе место.", "There. All it took was leaving you a little room.")},
        {king("Слышишь стук?", "Do you hear that tapping?")},
        {flower("Я думал, это ты по полу стучишь.", "I thought that was you tapping the floor.")},
        {king("Послушай. Стучат изнутри.", "Listen. It's coming from inside the glass.")},
        {flower("Сперва в одной. Теперь уже в трёх.", "First one capsule. Now I can hear three.")},
        {king("Во всех шести.", "All six.")},
        {flower("Это они сами. Я к стеклу даже не прикасался.", "They did that themselves. I never touched the glass.")},
        {king("Я помню, как здесь появилась первая капсула.", "I remember when they brought in the first capsule.")},
        {flower("Думаешь, хоть кто-то из них тебя забыл?", "You think any of them have forgotten you?")},
        {king("Нет. Я и сам помню каждое лицо.", "No. I still remember every face.")},
        {flower("Король. У тебя рука соскальзывает.", "King. Your grip's slipping.")},
        {flower("Я подержу трезубец. Перехвати.", "I'll hold your trident. Get a better grip.")},
        {king("Держу. Теперь отойди в сторону.", "I've got it. Step to one side.")},
        {flower("Я и отсюда достану.", "I can reach from here.")},
        {king("На этот раз удар пойдёт прямо.", "This next strike is coming straight through."),
         flower("Вижу.", "I see it.")}
    },
    flowerOpening = {
        flower("На земле осталась дырка. В неё ты и попал.", "See that hole in the floor? That's what you hit."),
        king("Я здесь, человек.", "Here I am, human.")
    },
    quiet = {
        {king("Я слышу каждый твой шаг.", "I can hear every step you take.")},
        {flower("Мне-то удобно ждать. Я под землёй.", "I can wait. It's nice down here.")},
        {king("Даже пепел успел осесть.", "Even the ash has settled.")}
    }
}
