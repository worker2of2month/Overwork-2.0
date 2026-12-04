local function king(ru, en)
    return {speaker=1, ru=ru, en=en}
end

local function flower(ru, en)
    return {speaker=2, ru=ru, en=en}
end

return {
    turns = {
        {king("За мной ещё живые. Дальше хода нет.", "There are still people alive behind me. This is as far as you go."),
         flower("Слышал, идиот? А корни ты опять не заметил.", "Hear that, idiot? You missed the roots again.")},
        {flower("Глубже режь. До корня всё равно не достанешь.", "Cut deeper. You'll still never reach the root.")},
        {king("Ты этот зал уже прошёл однажды.", "You've walked this hall once before.")},
        {flower("Он помнит, где стоять. И как ты бьёшь.", "He remembers where to stand. How you swing.")},
        {king("А помнишь чай? Ты грел ладони о стакан.", "Do you remember the tea? You warmed your hands on the cup.")},
        {flower("Ты ему чай, а он считает шаги до твоей спины.", "You pour the tea. He counts the steps behind your chair.")},
        {king("Откуда знаешь, что он сделает?", "How do you know what he'll do?")},
        {flower("Я тоже сбрасывал. Я знал, кто как умрёт.", "I used to reset too. I knew how each of them would die.")},
        {king("Прикрой разрыв. Он метит между нами.", "Close the gap. He's aiming between us."),
         flower("Пусть бьёт. Я жду.", "Let him swing. I'm waiting.")},
        {flower("Опять туда же, идиот. Теперь и я твой ход запомнил.", "Same spot, idiot. Now I know your move too.")},
        {king("Постой. Ты слышишь стук за спиной?", "Wait. Hear that knocking behind us?")},
        {flower("Я убрал лозу. А стекло всё дрожит.", "I pulled my vine away. The glass is still shaking.")},
        {king("Один удар. Ещё один в ответ.", "One knock. Another in reply.")},
        {flower("Ты тоже слышишь, человек? Рука дрогнула.", "You hear it too, human? Your hand slipped.")},
        {king("Все шестеро. И каждого я помню.", "All six. I remember every one.")},
        {flower("Души проснулись. Зря ты потянулся к ним, идиот.", "The souls are awake. You should've kept your hands off them, idiot.")},
        {king("Шесть раз я опускал трезубец.", "Six times I brought my trident down.")},
        {flower("А что ты говорил им перед тем, как ударить?", "What did you tell them before you struck?")},
        {king("«Прости». Одно и то же слово. Все шесть раз.", "“Forgive me.” The same words. All six times.")},
        {flower("Рано скалишься, идиот. Он ещё держит трезубец.", "Quit grinning, idiot. He's still holding that trident.")},
        {flower("Дай мне древко, король. Перехвати.", "Let me hold the shaft, King. Get a better grip.")},
        {king("Держу. Спасибо, друг.", "I've got it. Thank you, friend.")},
        {flower("Ну же, идиот. Ты ведь хотел добраться до него?", "Come on, idiot. You wanted to get to him, didn't you?")},
        {king("Флауи, отойди. Он метит в сердце.", "Flowey, step aside. He's aiming for my heart."),
         flower("Знаю. Потому и стою здесь.", "I know. That's why I'm standing here.")}
    },
    flowerOpening = {
        flower("Идиот. Ты ударил туда, где я был.", "Idiot. You struck the spot I left behind."),
        king("Смотри на меня, человек. Пусть цветок уйдёт.", "Look at me, human. Let the flower go.")
    },
    quiet = {
        {king("Рука устала? Можешь положить оружие.", "Is your arm tired? You can put your weapon down.")},
        {flower("Что, идиот, ждёшь, кто первым отвернётся?", "What's the matter, idiot? Waiting for one of us to look away?")},
        {king("Я подожду. Решай, человек.", "I'll wait. It's your choice, human.")}
    }
}
