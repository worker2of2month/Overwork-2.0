-- Each pair is Russian / English. Numbered speeches follow the strike count;
-- zero is the line for letting the attack meter run out.
return {
    {
        intro = {
            {"Колокол ударил,\nи ты оглянулся на дверь.", "When the bell rang,\nyou looked back at the door."},
            {"Тори тоже так делала.\nДаже когда мы никого не ждали.", "Tori used to do that.\nEven when we weren't expecting anyone."},
            {"Я чуть было не сказал ей...", "I nearly turned to tell her..."},
            {"Прости. Входи, дитя.", "Forgive me. Come in, child."}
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
            [29] = {
                {"Если бы мы встретились в саду, я бы позвал тебя на чай.", "Как же я хотел бы встретить тебя там."},
                {"Had we met in the garden, I'd have asked you in for tea.", "I wish we'd met there."}
            }
        }
    },
    {
        intro = {
            {"Кого-то мне напомнили твои шаги.", "Your footsteps put me in mind of someone."},
            {"А у двери стало тихо.", "Then it went quiet at the door."},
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
            [1] = {"Я оставил дверь открытой. Ты ведь заметил?", "I left the door open. Did you notice?"},
            [3] = {"Ты глядишь в просвет между мной и стеной. Да, там можно пройти.", "You're eyeing the gap by the wall. Yes, you could fit through."},
            [12] = {"Отведи остриё, дитя. Дай мне разглядеть твоё лицо.", "Turn the blade aside, child. Let me see your face."},
            [29] = {
                {"Уже светает. Где-то ребёнок шарит под кроватью в поисках туфель.", "Я могу дать ему ещё минуту. Значит, дам."},
                {"It's nearly dawn. A child is feeling under the bed for shoes.", "I can give that child another minute. So I will."}
            }
        }
    },
    {
        intro = {
            {"Я смазал петли на этой двери.", "I oiled the hinges on that door."},
            {"Она теперь открывается бесшумно.", "It opens without a sound now."},
            {"А я уже смотрел на дверь,\nкогда ты вошёл.", "Yet I was looking at the door\nbefore it opened."},
            {"Даже пламя свечи не дрогнуло.", "Even the candle flame held still."}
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
            [29] = {
                {"Видишь полоску света у моих ног? Вот и утро.", "Я обещал им солнце, дитя.", "Как же мне хочется, чтобы и ты его увидел."},
                {"See that strip of light at my feet? Morning already.", "I promised them the sun, child.", "How I wish you could see it too."}
            }
        }
    }
}
