local function king(ru, en)
    return {speaker=1, ru=ru, en=en}
end

local function flower(ru, en)
    return {speaker=2, ru=ru, en=en}
end

return {
    turns = {
        {king("Цветочек, пригнись. Древко заденет.", "Duck, little flower. Mind the shaft."),
         flower("Вижу я твою вилку, садовник.", "I can see your fork, gardener.")},
        {flower("Снизу слышно, как постукивает стекло.", "I can hear the glass tapping from down here.")},
        {king("Так меня встречали, когда я входил в зал.", "They used to greet me like that when I came in.")},
        {flower("И что ты делал? Стучал в ответ?", "What did you do? Knock back?")},
        {king("Дважды, костяшкой пальца. Чтобы знали, что я здесь.", "Twice, with one knuckle. So they'd know I was there.")},
        {flower("Слышишь? Опять. У самого окна.", "Listen. There it goes again. By the window.")},
        {king("Там всегда отвечали первыми.", "That one was always the first to answer.")},
        {flower("Я обвил подставку корнем. Теперь устоит.", "I've got a root around the base. It'll hold.")},
        {king("У тебя на лепестке сажа. Дай-ка я...", "There's soot on your petal. Let me..."),
         flower("Руки на трезубец, садовник.", "Hands on the fork, gardener.")},
        {flower("Ты и в саду такой. Травинку помнёшь и уже извиняешься.", "Same as in the garden. You'd step on one blade of grass and apologize.")},
        {king("Так это ты жил под окном? А я гадал, куда уходит вода.", "So it was you under my window. I wondered where the water went.")},
        {flower("Ты лил целую лейку! Пришлось рыть канаву.", "You'd empty the whole watering can! I had to dig a ditch.")},
        {king("А утром от окна до лютиков бежал ручеёк.", "By morning there'd be a little stream all the way to the buttercups.")},
        {flower("Ещё бы. Кто-то ведь забыл про дальнюю грядку.", "Well, somebody forgot to water the far bed.")},
        {king("Значит, это ты их поливал. Спасибо, цветочек.", "You were the one watering them. Thank you, little flower.")},
        {flower("Потом спасибо скажешь. Отдышись.", "Thank me later. Catch your breath.")},
        {king("Цветочек, это твой корень у меня под ногой?", "Little flower, is that your root under my foot?")},
        {flower("Под пяткой. А теперь попробуй отступить.", "Under your heel. Now try taking a step back.")},
        {king("Так гораздо легче. Ты давно его там держишь?", "That's much easier. How long have you had it there?")},
        {flower("С тех пор как у тебя колено подогнулось.", "Since your knee buckled.")},
        {flower("Можешь на меня опереться, садовник.", "You can lean on me, gardener.")},
        {king("Я ещё постою. А ты можешь уйти. Здесь мягкая земля.", "I can stand a little longer. You can still go. The earth is soft here.")},
        {flower("Знаю. Я сам её разрыхлил.", "I know. I loosened it myself.")},
        {king("Тогда побудь со мной ещё немного.", "Then stay with me a little longer."),
         flower("А я куда-то собирался?", "Did I say I was going anywhere?")}
    },
    flowerOpening = {
        flower("Ха! Землю поцарапал.", "Ha! You scratched the dirt."),
        king("Я вижу твои лепестки. Цел?", "I can see your petals. Are you hurt?")
    },
    quiet = {
        {king("Можно и просто постоять, дитя.", "We can stand here a while, child.")},
        {flower("Садовник, ты сам-то дышишь?", "Hey, gardener. Are you breathing?")},
        {king("Как тихо. Слышно, как оседает земля.", "It's so quiet. I can hear the soil settling.")}
    }
}
