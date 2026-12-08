local function king(ru, en, face)
    return {speaker=1, ru=ru, en=en, face=face}
end

local function flower(ru, en, face)
    return {speaker=2, ru=ru, en=en, face=face}
end

-- The king never learns Flowey's name: he calls him "flower" until the ending.
-- Flowey remembers every load; the king only half-remembers. A turn with
-- variants plays the last one whose `from` is at or below the player's deaths.
local function after(deaths, ...)
    return {from=deaths, ...}
end

local function byDeaths(...)
    return {variants={...}}
end

local function pick(entry, deaths)
    if not (entry and entry.variants) then return entry end
    local chosen
    for _, variant in ipairs(entry.variants) do
        if deaths >= variant.from then chosen = variant end
    end
    return chosen
end

local function deathCount(deaths, lang)
    if lang == "ru" then
        local lastDigit = deaths % 10
        local few = lastDigit >= 2 and lastDigit <= 4 and (deaths % 100 < 12 or deaths % 100 > 14)
        return ("%d %s"):format(deaths, few and "раза" or "раз")
    end
    return ("%d %s"):format(deaths, deaths == 1 and "time" or "times")
end

-- Lines marked `counted` carry a %s for the number of deaths.
local function text(speech, lang, deaths)
    local line = speech[lang] or speech.en
    if speech.counted then line = line:format(deathCount(deaths, lang)) end
    return line
end

local function counted(speech)
    speech.counted = true
    return speech
end

local giveUp = king("Почему ты просто не сдашься?.. Тебе нравится то, что ты натворил?",
                    "Why won't you just give up? ...Do you like what you've done?", "watch")
local whatDoing = king("Что ты делаешь?", "What are you doing?", "afraid")

-- Each turn finishes its own exchange, so no thought is cut off by a defense.
local turns = {
    -- Phase 2.0
    byDeaths(
        after(0, flower("Видел, король? Он даже не запыхался.", "See that, King? They're not even out of breath.", "smirk"),
                 king("Значит, нас таких двое.", "That makes two of us.", "watch")),
        after(4, flower("Он уже знает, как ты бьёшь, король. Видел не раз.", "They know how you strike, King. They've seen it plenty.", "glare"),
                 king("Тогда пусть смотрит внимательнее.", "Then they'd better watch closely.", "watch")),
        after(9, flower("Я уже не считаю, сколько раз он сюда возвращался.", "I've stopped counting how many times they've come back.", "watch"),
                 king("Пусть возвращается. Я буду здесь.", "Let them. I'll be here.", "watch"))
    ),
    {flower("Ещё раз. Мне нравится смотреть, как ты промахиваешься.", "Again. I like watching you miss.", "smirk")},
    {king("Отсюда до барьера сорок шагов. Я считал.", "It's forty paces from here to the barrier. I've counted.", "watch")},
    {flower("Ты держишь трезубец ниже, чем обычно.", "You're holding the trident lower than usual.", "watch"),
     king("Откуда тебе знать, как я держу его обычно?", "How would you know how I usually hold it?", "watch")},
    byDeaths(
        after(0, giveUp,
              flower("Нравится. Поверь, я знаю этот взгляд.", "They do. Trust me, I know that look.", "smirk"),
              king("Я не тебя спрашивал, цветок.", "I wasn't asking you, flower.", "watch")),
        after(1, giveUp,
              flower("Он уже возвращался. Ты просто не помнишь.", "They've come back before. You just don't remember.", "watch"),
              king("...Мне и правда кажется, что мы уже стояли здесь.", "...It does feel like we've stood here before.", "afraid")),
        after(4, giveUp,
              counted(flower("Он умирал здесь уже %s. Я помню каждый.", "They've died here %s already. I remember every one.", "glare")),
              king("А я-то думал, почему всё время отступаю.", "So that's why I keep stepping back.", "afraid")),
        after(9, giveUp,
              flower("Он не устаёт, король. Я проверял.", "They don't get tired, King. I checked.", "afraid"),
              king("Тогда буду спрашивать, пока не устанет.", "Then I'll keep asking until they do.", "watch"))
    ),
    {king("Если бы ты пришёл иначе, я бы налил тебе чаю.", "If you'd come any other way, I'd have made you tea.", "watch"),
     flower("Чай. Ну конечно.", "Tea. Of course.", "smirk")},
    {king("Уходи, цветок. Я справлюсь сам.", "Go, flower. I can handle this alone.", "watch"),
     flower("Ты и раньше никого не слушал. С чего мне слушать тебя?", "You never listened to anyone before. Why should I listen to you?", "glare")},
    {flower("Я тоже когда-то так развлекался. Потом надоело. И тебе надоест.", "I used to do this for fun too. Then I got bored. So will you.", "glare")},
    {king("Сколько их было по дороге сюда? Ты хоть считал?", "How many were there on your way here? Did you even count?", "watch"),
     flower("Считал. До нуля.", "They counted. Down to zero.", "grin")},
    {flower("Скажи только слово, король. Корни его не выпустят.", "Just say the word, King. The roots won't let them go.", "grin"),
     king("Нет. Это мой бой.", "No. This fight is mine.", "watch")},
    {king("Ты похож на цветы, что я растил у окна.", "You look like the flowers I used to grow by the window.", "watch"),
     flower("Все цветы похожи, король.", "All flowers look the same, King.", "watch")},
    {king("Сегодня колокол ударил только раз.", "The bell rang only once tonight.", "afraid"),
     flower("Второго не будет. Звонить некому.", "There won't be a second. There's no one left to ring it.", "glare")},
    {king("Я ведь даже не знаю, как тебя зовут.", "I don't even know your name.", "watch"),
     flower("Лучше и не знать.", "Better that way.", "afraid")},
    {king("Ты дрожишь, цветок.", "You're shaking, flower.", "watch"),
     flower("Это не я. Слышишь? В капсулах что-то стучит.", "That's not me. Hear that? Something's knocking in the vessels.", "watch")},
    -- The SOULs light up after the defense that follows this turn, so the king
    -- only says they never answered.
    {king("Каждый вечер я просил у них прощения.", "Every evening, I asked them to forgive me.", "afraid"),
     flower("И что они отвечали?", "And what did they say?", "watch"),
     king("Ничего. Ни разу за все эти годы.", "Nothing. Not once in all these years.", "afraid")},
    -- Phase 2.5. Its checkpoint resumes after turn 15, so turn 16 opens every retry.
    byDeaths(
        after(0, flower("Что, руки дрожат? Наконец-то.", "What, hands shaking? Finally.", "grin")),
        after(4, flower("Что, опять руки дрожат?", "Hands shaking again?", "glare")),
        after(9, flower("Хватит возвращаться. Здесь тебе ничего не светит.", "Stop coming back. There's nothing here for you.", "afraid"))
    ),
    {king("Первого из них я тоже просил сдаться.", "I asked the first of them to give up, too.", "watch"),
     flower("А если бы сдался? Отпустил бы?", "And if they had? Would you have let them go?", "watch"),
     king("Нет. И тебя не отпущу.", "No. And I won't let you go either.", "watch")},
    {flower("Слышал? Это он ещё вежливо.", "Hear that? And he's being polite.", "grin")},
    {king("Когда всё кончится, я посажу тебя у окна.", "When this is over, I'll plant you by the window.", "watch"),
     flower("Не загадывай.", "Don't count on it.", "watch")},
    {king("Кто научил тебя так драться?", "Who taught you to fight like this?", "afraid"),
     flower("Не смотри на меня.", "Don't look at me.", "glare")},
    {flower("Только попробуй упасть. Я с ним один не останусь.", "Don't you dare fall. I'm not facing the human alone.", "afraid"),
     king("Не останешься.", "You won't have to.", "watch")},
    {king("Ты дошёл до меня. Дальше не пройдёшь.", "You made it to me. You go no further.", "watch")},
    {flower("Отойди, король. Ты мне мешаешь.", "Step aside, King. You're in my way.", "glare")},
    byDeaths(
        after(0, whatDoing, flower("То, на что у тебя духу не хватит.", "What you don't have the nerve to do.", "glare")),
        after(9, whatDoing, flower("Я видел, чем это кончается. Слишком много раз.", "I've seen how this ends. Too many times.", "afraid"))
    )
}

-- Hard adds five defenses to phase 2.5. Its scenes go after the regular turn
-- they are keyed to, so the lead-in to the ending still closes the phase.
local hardExtras = {
    [16] = {king("Давно я так не дрался.", "I haven't fought like this in years.", "watch"),
            flower("Оно и видно.", "It shows.", "smirk")},
    [18] = {flower("Король... он что, улыбается?", "King... is the human smiling?", "afraid")},
    [19] = {flower("У тебя плащ порван, король.", "Your cloak is torn, King.", "watch"),
            king("Тори когда-то зашивала его по вечерам.", "Tori used to mend it in the evenings.", "watch"),
            flower("Больше не зашьёт.", "She won't anymore.", "glare")},
    [20] = {flower("Знаешь, что самое мерзкое? Ты даже не злишься.", "Know what's the worst part? You're not even angry.", "glare")},
    -- Turn 10's refusal, reversed: now the king asks for the roots himself.
    [21] = {king("Цветок. Корни.", "Flower. The roots.", "watch"),
            flower("Давно бы так.", "About time.", "grin")}
}
local hardTurns = {}
for i, turn in ipairs(turns) do
    hardTurns[#hardTurns + 1] = turn
    hardTurns[#hardTurns + 1] = hardExtras[i]
end

-- Turn n plays after the n-th confirmed swing; the swing that reaches the goal starts the ending.
local function turnsFor(hitGoal)
    return hitGoal == #hardTurns + 1 and hardTurns or turns
end

return {
    pick = pick,
    text = text,
    turnsFor = turnsFor,
    turns = turns,
    hardTurns = hardTurns,
    -- Replaces turn 1 when the very first swing goes at Flowey.
    flowerOpening = {
        flower("Эй, полегче! Это же я, твой лучший друг.", "Hey, easy! It's me, your best friend.", "smirk"),
        king("Его не трогай. Ты пришёл ко мне.", "Leave him alone. It's me you came for.", "watch")
    },
    -- Opens the turn when a later swing is the first one aimed at Flowey.
    floweyStruck = flower("Эй! Это же я, твой лучший друг. Забыл?", "Hey! It's me, your best friend. Forget already?", "glare"),
    quiet = {
        {king("Ждёшь, что я открою спину? Не дождёшься.", "Waiting for me to turn my back? You'll be waiting a while.", "watch")},
        byDeaths(
            after(0, flower("Задумался? Что-то новенькое.", "Thinking it over? That's new.", "smirk")),
            after(4, flower("Передумал? Или просто устал умирать?", "Changed your mind? Or just tired of dying?", "watch"))
        ),
        {king("Не торопись. Я подожду.", "Take your time. I'll wait.", "afraid")}
    }
}
