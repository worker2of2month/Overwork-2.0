local function king(ru, en, face)
    return {speaker=1, ru=ru, en=en, face=face}
end

local function flower(ru, en, face)
    return {speaker=2, ru=ru, en=en, face=face}
end

return {
    turns = {
        {king("Я ведь дал тебе уйти.", "I gave you a chance to leave.", "watch"),
         flower("Ты это помнишь, да? Поэтому и не ушёл.", "You remember that, don't you? That's why you stayed.", "smirk")},
        {flower("Хочешь посмотреть, что будет, если ударить ещё раз?", "Want to see what happens if you hit him again?", "smirk")},
        {king("Тогда послушай. Я тебя не пропущу.", "Then listen to me. I can't let you through.", "watch")},
        {flower("Слышал, идиот? Или тебе надо начать сначала?", "Hear that, idiot? Or do you need to start over?", "glare")},
        {king("Можешь начать сначала. Я всё равно встречу тебя здесь.", "Start over if you like. I'll still be here.", "watch")},
        {flower("Он может и сотню раз вернуться, король.", "He could come back a hundred times, King.", "watch")},
        {king("Значит, сто раз попрошу его остановиться.", "Then I'll ask him to stop a hundred times.", "watch")},
        {flower("А на сто первый ты хоть мне дашь договорить?", "And on the hundred and first, do I get a word in?", "smirk")},
        {king("Говори. Может, тебя он услышит.", "Go ahead. Maybe he'll listen to you.", "watch"),
         flower("Ладно. Я ведь тоже так делал.", "All right. I used to do it too.", "watch")},
        {flower("Убивал. Загружался. Думал, никто не вспомнит. Знакомо, идиот?", "Kill. Load. Who'd remember? Sound familiar, idiot?", "glare")},
        {king("Флауи... Ты тоже это слышишь?", "Flowey... do you hear that too?", "watch")},
        {flower("Да. Кто-то стучит в стекло.", "Yeah. Someone's knocking on the glass.", "watch")},
        {king("Я столько раз просил у них прощения.", "I've asked them to forgive me so many times.", "afraid")},
        {flower("И что, хоть раз ответили?", "Did they ever answer you?", "watch")},
        {king("Впервые. Все шестеро.", "It's the first time. All six of them.", "afraid")},
        {flower("Ты куда смотришь, идиот? Они тебя не звали.", "What are you looking at, idiot? They weren't calling you.", "grin")},
        {king("Когда первый человек пришёл ко мне, мне тоже хотелось, чтобы он сдался.", "When the first human came to me, I wanted them to give up too.", "watch")},
        {flower("А если бы сдался? Ты бы его отпустил?", "And if they had? Would you have let them go?", "watch")},
        {king("Нет. Тогда... нет. А тебя ещё могу.", "No. Back then... no. But I can still let you go.", "afraid")},
        {flower("Эй, идиот. Он ждёт ответа.", "Hey, idiot. He's waiting for an answer.", "glare")},
        {flower("Король. У тебя рука дрожит. Давай подержу.", "King. Your hand's shaking. Let me help.", "afraid")},
        {king("Человек... пожалуйста. Положи нож.", "Human... please. Put the knife down.", "afraid")},
        {flower("Ну вот и ответ. Король, отойди.", "There's your answer. King, step back.", "glare")},
        {king("Флауи, что ты делаешь?", "Flowey, what are you doing?", "afraid"),
         flower("Мне страшно, ясно? Я уже видел, как ты умираешь.", "I'm scared, okay? I've seen you die before.", "afraid")}
    },
    flowerOpening = {
        flower("В меня первым? Ха. Меня-то за что, идиот?", "Me first? Heh. What did I do, idiot?", "smirk"),
        king("Оставь его. Это я тебя остановил.", "Leave him be. I'm the one who stopped you.", "watch")
    },
    quiet = {
        {king("Вот так. Можешь просто разжать руку.", "That's it. Just open your hand.", "watch")},
        {flower("Ну? Что тебя держит?", "Well? What's stopping you?", "watch")},
        {king("Времени хватит. Я подожду.", "There's time. I'll wait.", "afraid")}
    }
}
