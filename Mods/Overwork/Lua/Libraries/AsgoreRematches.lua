-- Each pair is Russian / English. Numbered speeches follow the strike count;
-- zero is the line for letting the attack meter run out.
return {
    {
        intro = {
            {"Колокол ещё звенел,\nа ты уже смотрел на меня.", "The bell was still ringing,\nbut you were already looking at me."},
            {"Тори тоже так делала.\nДаже когда мы никого не ждали.", "Tori used to do that.\nEven when we weren't expecting anyone."},
            {"Я чуть было не сказал ей...", "I nearly turned to tell her..."},
            {"А потом я увидел пыль у тебя на рукаве.", "Then I saw the dust on your sleeve."}
        },
        afterDefeat = {
            {"Ты прикрыл грудь. Помнишь, куда я ударил?"},
            {"You covered your chest. Remember where I struck?"}
        },
        lastStand = {"Первый ряд я знал по именам.[w:6] И второй тоже.", "I knew everyone in the front row by name.[w:6] The second row too."},
        speech = {
            [0] = {"Да, рука дрожит. Давай, попробуй пройти.", "Yes, my hand shakes. Go on. Try to get past me."},
            [1] = {"Я приготовил речь. Странно... Будто я её уже произнёс.", "I had a speech ready. Strange... I feel as if I've said it."},
            [3] = {"Ты смотришь на мои руки. Барьер у меня за спиной, дитя.", "You're watching my hands. The barrier is behind me, child."},
            [12] = {"Пока они ждали моего приказа, ты уже бил.", "They were waiting for my orders. You were already striking."},
            [39] = {
                {"Садовник всегда стоял в первом ряду. Был мал ростом.", "А у тебя рука поднялась."},
                {"The gardener stood in the front row. He was a little fellow.", "You struck him down all the same."}
            }
        }
    },
    {
        intro = {
            {"Кого-то мне напомнили твои шаги.", "Your footsteps put me in mind of someone."},
            {"Потом ты остановился.", "Then you stopped."},
            {"И тут я услышал,\nкак ты достаёшь оружие.", "Then I heard you\ndraw your weapon."},
            {"Вот и ты.", "There you are."}
        },
        afterDefeat = {
            {"В прошлый раз ты шагнул левее. Я запомнил."},
            {"Last time you stepped to your left. I remember."}
        },
        lastStand = {"Пусть успеют запереть двери.", "Let them have time to bolt their doors."},
        speech = {
            [0] = {"На миг я услышал, как капает воск со свечи.", "For a moment I could hear wax dripping from the candle."},
            [1] = {"Я надеялся услышать за тобой ещё чьи-нибудь шаги.", "I hoped I'd hear footsteps behind yours."},
            [3] = {"Ты так смотришь на меня... Будто знаешь, что я скажу.", "That look... As if you already know what I'm going to say."},
            [12] = {"Я отвечу за приказ. Ты ответишь за тех, кого убил.", "I'll answer for my orders. You'll answer for the dead."},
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
            {"Ты опять здесь. А они так и не вернулись."},
            {"Here you are again. My people never came back."}
        },
        lastStand = {"За каждого из них мне отвечать.", "I was their king. I answer for every one of them."},
        speech = {
            [0] = {"Я и на коленях достану тебя трезубцем.", "Even on my knees I can reach you with this trident."},
            [1] = {"Имя одного из стражей вертелось на языке.[w:6] Вспомню.", "A guard's name was on the tip of my tongue.[w:6] It'll come to me."},
            [3] = {"За Барьером прошла ночь. А здесь всё ещё горит та свеча.", "Beyond the barrier a night has passed. Our candle is still lit."},
            [12] = {"Вот так же ты стоял перед ними. С клинком в руке.", "You stood before them just like that. Blade in hand."},
            [39] = {
                {"Видишь полоску света у моих ног? Вот и утро.", "Я обещал им солнце, дитя.", "Кто из них дожил до рассвета, человек?"},
                {"See that strip of light at my feet? Morning already.", "I promised them the sun, child.", "Which of them lived to see the dawn, human?"}
            }
        }
    },
    {
        intro = {
            {"Зацепился каблуком за плиту.", "My heel caught on a stone."},
            {"Я знал каждый скол в этом полу.", "I used to know every chip in this floor."},
            {"Наверное, давно пора было\nего починить.", "I suppose I should have\nfixed it years ago."},
            {"Вот. Теперь я крепко стою.", "There. My footing's good now."}
        },
        afterDefeat = {
            {"Вот и край ковра. Дальше я не отступлю."},
            {"There's the edge of the carpet. I'll stand here."}
        },
        lastStand = {"Смотри, дитя. Я всё ещё на ногах.", "Look, child. I'm still on my feet."},
        speech = {
            [0] = {"Значит, ты умеешь ждать.", "So you can wait."},
            [1] = {"Близко же ты подошёл, дитя.", "You've come so close, child."},
            [3] = {"Ещё шаг, и ты окажешься в пределах удара.", "Another step and you'll be within reach."},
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
        lastStand = {"Я велел увести их наверх. Мимо меня ты не пройдёшь.", "I sent them upstairs. You won't get past me."},
        speech = {
            [0] = {"Прислушайся. Вода в желобе.", "Listen. Water in the gutter."},
            [1] = {"Ты сжал рукоять обеими руками.", "Both hands on the grip, I see."},
            [3] = {"Вот так и я держал свой первый трезубец.", "That's how I held my first trident."},
            [12] = {"Устал я от звона железа.", "I'm tired of the sound of iron."},
            [39] = {"Теперь я слышу каждую каплю.", "I can hear every drop now."}
        }
    }
}
