local function king(ru, en, face)
    return {speaker=1, ru=ru, en=en, face=face}
end

local function flower(ru, en, face)
    return {speaker=2, ru=ru, en=en, face=face}
end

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

-- Follows the king's plea that opens the phase.
local asked = king("Я спросил. Ты ответил.", "I asked. You answered.", "watch")

return {
    pick = pick,
    text = text,
    turns = {
        -- Phase 2.0
        byDeaths(
            after(0, asked, flower("Говорил же, король. Не стоило и спрашивать.", "Told you, King. You shouldn't have bothered.", "smirk")),
            after(1, asked, flower("В прошлый раз он ответил так же.", "They gave the same answer last time.", "watch")),
            after(4, asked, flower("Не трать слова, король. Он их все уже слышал.", "Save your breath, King. They've heard it all before.", "glare")),
            after(9, asked, flower("Я уже не считаю, сколько раз он сюда возвращался.", "I've stopped counting how many times they've come back.", "watch"))
        ),
        {flower("Замахнись ещё раз. Посмотрим, кто быстрее.", "Swing again. Let's see who's faster.", "smirk")},
        {king("За мной только барьер. Туда я тебя не пущу.", "There's only the barrier behind me. I won't let you reach it.", "watch")},
        {flower("Ты держишь трезубец ниже, чем обычно.", "You're holding the trident lower than usual.", "watch"),
         king("Откуда тебе знать, как я держу его обычно?", "How would you know how I usually hold it?", "watch")},
        {king("Уйди. Вернись хоть завтра - я буду здесь.", "Leave. Come back tomorrow if you like. I'll be here.", "watch")},
        byDeaths(
            after(0, flower("Для него «завтра» наступает через минуту, король.", "For them, \"tomorrow\" is a minute away, King.", "watch")),
            after(1, flower("Он уже возвращался. Ты просто не помнишь.", "They've come back before. You just don't remember.", "watch")),
            after(4, counted(flower("Он умирал здесь уже %s. Я помню каждый.", "They've died here %s already. I remember every one.", "glare"))),
            after(9, flower("Он не устаёт, король. Я проверял.", "They don't get tired, King. I checked.", "afraid"))
        ),
        byDeaths(
            after(0, king("Значит, через минуту я попрошу снова.", "Then in a minute, I'll ask again.", "watch")),
            after(1, king("...Мне и правда кажется, что я это уже говорил.", "...I do feel like I've said this before.", "afraid")),
            after(4, king("Тогда понятно, почему ноги сами несут меня назад.", "That explains why my feet keep stepping back.", "afraid")),
            after(9, king("Тогда буду просить, пока не устанет.", "Then I'll keep asking until they do.", "watch"))
        ),
        {flower("Ты и раньше никого не слушал.", "You didn't listen to anyone before, either.", "smirk")},
        {king("Раньше?", "Before?", "watch"),
         flower("Забудь. Оговорился.", "Forget it. Slip of the tongue.", "watch")},
        {flower("Я в это тоже играл. Убить, загрузиться, снова. Быстро надоедает.", "I used to play this game too. Kill, load, again. It gets old fast.", "glare")},
        {king("Флауи, ты дрожишь.", "Flowey, you're shaking.", "watch"),
         flower("Это не я. Это пол.", "That's not me. It's the floor.", "watch")},
        {flower("Капсулы. Будто кто-то стучит изнутри.", "The vessels. Like someone's knocking from inside.", "watch")},
        {king("Каждый вечер я просил у них прощения.", "Every evening, I asked them to forgive me.", "afraid")},
        {flower("И хоть раз ответили?", "Did they ever answer?", "watch")},
        -- Phase 2.5. Its checkpoint resumes at turn 15, so turn 16 opens every retry.
        {king("Ни разу. А сейчас - все шестеро.", "Never. And now, all six of them.", "afraid")},
        byDeaths(
            after(0, flower("Не обольщайся. Они пришли не к тебе.", "Don't flatter yourself. They didn't come for you.", "grin")),
            after(4, flower("Не смотри на них так. Сколько ни возвращайся - они не передумают.", "Stop staring. Come back all you like. They won't change their minds.", "glare")),
            after(9, flower("Хватит возвращаться. Ты же видишь, за кого они.", "Stop coming back. You can see whose side they're on.", "afraid"))
        ),
        {king("Первого человека я тоже просил сдаться.", "I asked the first human to give up, too.", "watch")},
        {flower("А если бы сдался? Отпустил бы?", "And if they had? Would you have let them go?", "watch")},
        {king("Нет. Тогда - нет. А тебя ещё могу.", "No. Not back then. But you, I still can.", "afraid")},
        {flower("Ну? Он такое не каждому предлагает.", "Well? He doesn't offer that to just anyone.", "glare")},
        {flower("Только попробуй упасть. Я с ним один не останусь.", "Don't you dare fall. I'm not facing the human alone.", "afraid"),
         king("Не останешься.", "You won't have to.", "watch")},
        {king("Человек... хватит. Пожалуйста.", "Human... enough. Please.", "afraid")},
        {flower("Вот и ответ. Король, отойди.", "There's your answer. King, step back.", "glare")},
        byDeaths(
            after(0, king("Флауи, что ты делаешь?", "Flowey, what are you doing?", "afraid"),
                     flower("Не знаю. Просто отойди.", "I don't know. Just step back.", "afraid")),
            after(9, king("Флауи, что ты делаешь?", "Flowey, what are you doing?", "afraid"),
                     flower("Я видел, чем это кончается. Слишком много раз.", "I've seen how this ends. Too many times.", "afraid"))
        )
    },
    flowerOpening = {
        flower("Начал с меня? Польщён.", "Starting with me? I'm flattered.", "smirk"),
        king("Его не трогай. Ты пришёл ко мне.", "Leave him alone. It's me you came for.", "watch")
    },
    quiet = {
        {king("Вот так. Теперь разожми пальцы.", "That's it. Now open your hand.", "watch")},
        byDeaths(
            after(0, flower("Задумался? Что-то новенькое.", "Thinking it over? That's new.", "smirk")),
            after(4, flower("Передумал? Или просто устал умирать?", "Changed your mind? Or just tired of dying?", "watch"))
        ),
        {king("Не торопись. Я подожду.", "Take your time. I'll wait.", "afraid")}
    }
}
