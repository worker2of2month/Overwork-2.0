-- Each pair is Russian / English. Numbered speeches follow the strike count;
-- zero is the line for letting the attack meter run out.
return {
    {
        intro = {
            {"Колокол ещё звенел,\nа ты уже смотрел на меня.", "The bell was still ringing,\nbut you were already looking at me."},
            {"Тори тоже так делала.\nДаже когда мы никого не ждали.", "Tori used to do that.\nEven when we weren't expecting anyone."},
            {"Я чуть было не сказал ей...", "I nearly turned to tell her..."},
            {"Прости, дитя. Я задумался.", "Forgive me, child. My mind wandered."}
        },
        afterDefeat = {
            {"Ты прикрыл грудь рукой. Я тебя напугал, дитя?"},
            {"You covered your chest. Did I frighten you, child?"}
        },
        lastStand = {"Я ведь уже выбрал тебе чашку.[w:6] Жёлтую.", "I even had a cup picked out for you.[w:6] The yellow one."},
        speech = {
            [0] = {"Дрожит... Я про свою руку, дитя.", "It's trembling... My hand, I mean, child."},
            [1] = {"Я приготовил речь. Странно... Будто я её уже произнёс.", "I had a speech ready. Strange... I feel as if I've said it."},
            [3] = {"Ты смотришь на мои руки. Барьер у меня за спиной, дитя.", "You're watching my hands. The barrier is behind me, child."},
            [12] = {"Отведи оружие в сторону, дитя... Хоть немного.", "Turn your weapon aside, child... Just a little."},
            [39] = {
                {"Если бы мы встретились в саду, я бы позвал тебя на чай.", "Как же я хотел бы встретить тебя там."},
                {"Had we met in the garden, I'd have asked you in for tea.", "I wish we'd met there."}
            }
        }
    },
    {
        intro = {
            {"Кого-то мне напомнили твои шаги.", "Your footsteps put me in mind of someone."},
            {"Потом ты остановился.", "Then you stopped."},
            {"Я успел загадать,\nчто ты повернёшь назад.", "I had time to wish\nyou'd turn back."},
            {"Вот и ты.", "There you are."}
        },
        afterDefeat = {
            {"Шагни чуть левее, дитя. Что-то мне не по себе."},
            {"A step to your left, child. Something about that spot troubles me."}
        },
        lastStand = {"Как думаешь, дитя... он нашёл свои туфли?", "Do you think that child found those shoes?"},
        speech = {
            [0] = {"На миг я услышал, как капает воск со свечи.", "For a moment I could hear wax dripping from the candle."},
            [1] = {"Я надеялся, ты всё ещё раздумываешь.", "I hoped you were still making up your mind."},
            [3] = {"Ты так смотришь на меня... Будто знаешь, что я скажу.", "That look... As if you already know what I'm going to say."},
            [12] = {"Отведи остриё, дитя. Дай мне разглядеть твоё лицо.", "Turn the blade aside, child. Let me see your face."},
            [39] = {
                {"Уже светает. Где-то ребёнок шарит под кроватью в поисках туфель.", "Я могу дать ему ещё минуту. Значит, дам."},
                {"It's nearly dawn. A child is feeling under the bed for shoes.", "I can give that child another minute. So I will."}
            }
        }
    },
    {
        intro = {
            {"Ты так тихо подошёл.", "You came up so quietly."},
            {"Я даже шагов не услышал.", "I didn't even hear your footsteps."},
            {"Просто поднял голову.\nА ты уже здесь.", "I just looked up,\nand there you were."},
            {"Будто я тебя ждал.", "Almost as if I'd been waiting for you."}
        },
        afterDefeat = {
            {"Ты цел, дитя?.. Прости. Сам не знаю, почему спросил."},
            {"Are you hurt, child? Forgive me. What made me ask that?"}
        },
        lastStand = {"А ты всё ещё здесь, дитя. Значит, нас осталось двое.", "You're still here too, child. That makes two of us."},
        speech = {
            [0] = {"Не спеши, дитя. Дай и мне перевести дух.", "Take your time, child. Let me catch my breath too."},
            [1] = {"Как тебя...[w:6] Прости, дитя. Имя вертелось на языке.", "Your name is...[w:6] Forgive me, child. It was on the tip of my tongue."},
            [3] = {"За Барьером прошла ночь. А здесь всё ещё горит та свеча.", "Beyond the barrier a night has passed. Our candle is still lit."},
            [12] = {"Отведи клинок на ширину ладони. Я пойму.", "Move your blade aside a hand's breadth. I'll understand."},
            [39] = {
                {"Видишь полоску света у моих ног? Вот и утро.", "Я обещал им солнце, дитя.", "Как же мне хочется, чтобы и ты его увидел."},
                {"See that strip of light at my feet? Morning already.", "I promised them the sun, child.", "How I wish you could see it too."}
            }
        }
    },
    {
        intro = {
            {"Зацепился каблуком за плиту.", "My heel caught on a stone."},
            {"Я знал каждый скол в этом полу.", "I used to know every chip in this floor."},
            {"Наверное, давно пора было\nего починить.", "I suppose I should have\nfixed it years ago."},
            {"Дитя, дай мне выпрямиться.", "Let me stand up straight, child."}
        },
        afterDefeat = {
            {"Вот и край ковра. Дальше я не отступлю."},
            {"There's the edge of the carpet. I'll stand here."}
        },
        lastStand = {"Смотри, дитя. Я всё ещё на ногах.", "Look, child. I'm still on my feet."},
        speech = {
            [0] = {"Значит, ты умеешь ждать.", "So you can wait."},
            [1] = {"Близко же ты подошёл, дитя.", "You've come so close, child."},
            [3] = {"Я хотел положить тебе руку на плечо.", "I wanted to put a hand on your shoulder."},
            [12] = {"Ты бы хоть моргнул.", "I wish you'd blink."},
            [39] = {"Хватит с меня шагов назад.", "I've stepped back far enough."}
        }
    },
    {
        intro = {
            {"Слышишь ветер?", "Can you hear the wind?"},
            {"Где-то наверху открыли дверь.", "Someone upstairs has opened a door."},
            {"Оттуда пахнет дождём.", "I can smell the rain."},
            {"Жаль будет её закрывать.", "It'll be a shame to shut it."}
        },
        afterDefeat = {
            {"Крепко же ты сжал рукоять. Костяшки совсем белые."},
            {"Your knuckles are white around that grip."}
        },
        lastStand = {"Если пойдёшь наверх... там скользкие ступени.", "If you go upstairs... those steps are slippery."},
        speech = {
            [0] = {"Прислушайся. Вода в желобе.", "Listen. Water in the gutter."},
            [1] = {"Ты сжал рукоять обеими руками.", "Both hands on the grip, I see."},
            [3] = {"Вот так и я держал свой первый трезубец.", "That's how I held my first trident."},
            [12] = {"Устал я от звона железа.", "I'm tired of the sound of iron."},
            [39] = {"Теперь я слышу каждую каплю.", "I can hear every drop now."}
        }
    }
}
