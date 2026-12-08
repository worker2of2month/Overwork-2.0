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
local stepAside = flower("Отойди, король. Ты мне мешаешь.", "Step aside, King. You're in my way.", "glare")
local whatDoing = king("Что ты делаешь?", "What are you doing?", "afraid")

-- Turn n plays after the n-th confirmed strike, so each turn finishes its own
-- exchange before the next defense. Every duet has a fixed target (noted per
-- turn); the strike after the last turn plays `final` and starts the final defense.
local turns = {
    -- Phase 2.0, hits 1-6. The SOULs light up after the defense that follows turn 6.
    -- 1: king
    byDeaths(
        after(0, flower("Видел, король? Он даже не запыхался.", "See that, King? They're not even out of breath.", "smirk"),
                 king("Значит, нас таких двое.", "That makes two of us.", "watch")),
        after(4, flower("Он уже знает, как ты бьёшь, король. Видел не раз.", "They know how you strike, King. They've seen it plenty.", "glare"),
                 king("Тогда пусть смотрит внимательнее.", "Then they'd better watch closely.", "watch")),
        after(9, flower("Я уже не считаю, сколько раз он сюда возвращался.", "I've stopped counting how many times they've come back.", "watch"),
                 king("Пусть возвращается. Я буду здесь.", "Let them. I'll be here.", "watch"))
    ),
    -- 2: Flowey. The first strike at him always lands here.
    {flower("Эй, полегче! Это же я, твой лучший друг.", "Hey, easy! It's me, your best friend.", "smirk"),
     king("Его не трогай. Ты пришёл ко мне.", "Leave him alone. It's me you came for.", "watch")},
    -- 3: king
    {flower("Ты держишь трезубец ниже, чем обычно.", "You're holding the trident lower than usual.", "watch"),
     king("Откуда тебе знать, как я держу его обычно?", "How would you know how I usually hold it?", "watch")},
    -- 4: Flowey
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
    -- 5: king
    {king("Ты дрожишь, цветок.", "You're shaking, flower.", "watch"),
     flower("Это не я. Слышишь? В капсулах что-то стучит.", "That's not me. Hear that? Something's knocking in the vessels.", "watch")},
    -- 6: Flowey. The SOULs answer with the next defense, so the king only says they never did.
    {king("Каждый вечер я просил у них прощения.", "Every evening, I asked them to forgive me.", "afraid"),
     flower("И что они отвечали?", "And what did they say?", "watch"),
     king("Ничего. Ни разу за все эти годы.", "Nothing. Not once in all these years.", "afraid")},

    -- Phase 2.5, hits 7-22, one per duet (noted with its target). Its checkpoint
    -- resumes after turn 6, so turn 7 opens every retry.
    -- 7: afterimage, king
    byDeaths(
        after(0, flower("Что, руки дрожат? Наконец-то.", "What, hands shaking? Finally.", "grin")),
        after(4, flower("Что, опять руки дрожат?", "Hands shaking again?", "glare")),
        after(9, flower("Хватит возвращаться. Здесь тебе ничего не светит.", "Stop coming back. There's nothing here for you.", "afraid"))
    ),
    -- 8: vents, Flowey
    {king("Уходи, цветок. Я справлюсь сам.", "Go, flower. I can handle this alone.", "watch"),
     flower("Ты и раньше никого не слушал. С чего мне слушать тебя?", "You never listened to anyone before. Why should I listen to you?", "glare")},
    -- 9: hedge, king
    {king("Первого из них я тоже просил сдаться.", "I asked the first of them to give up, too.", "watch"),
     flower("А если бы сдался? Отпустил бы?", "And if they had? Would you have let them go?", "watch"),
     king("Нет. И тебя не отпущу.", "No. And I won't let you go either.", "watch")},
    -- 10: switchback, Flowey
    {flower("Слышал? Это он ещё вежливо.", "Hear that? And he's being polite.", "grin")},
    -- 11: scythes, king
    {king("Сколько их было по дороге сюда? Ты хоть считал?", "How many were there on your way here? Did you even count?", "watch"),
     flower("Считал. До нуля.", "They counted. Down to zero.", "grin")},
    -- 12: fuse, Flowey
    {king("Сегодня в замке непривычно тихо.", "The castle is unusually quiet today.", "afraid"),
     flower("Привыкай.", "Get used to it.", "glare")},
    -- 13: bloom, king
    {king("Я ведь даже не знаю, как тебя зовут.", "I don't even know your name.", "watch"),
     flower("Лучше и не знать.", "Better that way.", "afraid")},
    -- 14: thicket, Flowey
    {king("Ты ведь не за меня бьёшься, цветок. Тогда за что?", "You're not fighting for me, flower. So what for?", "watch"),
     flower("Чтобы он не добрался до меня.", "So they never get to me.", "afraid")},
    -- 15: iris, Flowey
    {flower("У тебя плащ порван, король.", "Your cloak is torn, King.", "watch"),
     king("Тори когда-то зашивала его по вечерам.", "Tori used to mend it in the evenings.", "watch"),
     flower("Больше не зашьёт.", "She won't anymore.", "glare")},
    -- 16: volley, king
    {flower("Знаешь, что самое мерзкое? Ты даже не злишься.", "Know what's the worst part? You're not even angry.", "glare"),
     flower("Я тоже когда-то так развлекался. Потом надоело. И тебе надоест.", "I used to do this for fun too. Then I got bored. So will you.", "glare")},
    -- 17: canopy, Flowey
    {king("Андайн вышла к нему вместо меня.", "Undyne went to face them in my place.", "afraid"),
     flower("И долго она продержалась?", "And how long did she last?", "grin"),
     king("Дольше, чем продержался бы ты.", "Longer than you would have.", "watch")},
    -- 18: weave, Flowey
    {flower("Только попробуй упасть. Я с ним один не останусь.", "Don't you dare fall. I'm not facing the human alone.", "afraid"),
     king("Не останешься.", "You won't have to.", "watch")},
    -- 19: pyre, king
    {flower("Ты нас обоих сожжёшь!", "You'll burn us both!", "afraid"),
     king("Если придётся.", "If I have to.", "watch")},
    -- 20: ring, king
    {flower("Король... он что, улыбается?", "King... is the human smiling?", "afraid"),
     king("Ты дошёл до меня. Дальше не пройдёшь.", "You made it to me. You go no further.", "watch")},
    -- 21: tempest, king
    {flower("Ты слишком медленный, король.", "You're too slow, King.", "glare"),
     king("Зато я не прячусь под землёй.", "At least I don't hide underground.", "watch")},
    -- 22: concord, Flowey. The last strike then plays `final` before the medley.
    byDeaths(
        after(0, stepAside, whatDoing, flower("То, на что у тебя духу не хватит.", "What you don't have the nerve to do.", "glare")),
        after(9, stepAside, whatDoing, flower("Я видел, чем это кончается. Слишком много раз.", "I've seen how this ends. Too many times.", "afraid"))
    )
}

return {
    pick = pick,
    text = text,
    turns = turns,
    -- Before the final defense, where they attack together. Kept short: a lost
    -- medley resumes at the 19th strike, so this replays on every retry.
    final = {
        flower("Король, он не остановится.", "King, they won't stop.", "afraid"),
        king("Значит, бьём вместе, цветок.", "Then we strike together, flower.", "watch")
    },
    -- After strikes that miss, in order; the duet replays.
    quiet = {
        {flower("Ещё раз. Мне нравится смотреть, как ты промахиваешься.", "Again. I like watching you miss.", "smirk")},
        {king("Ждёшь, что я открою спину? Не дождёшься.", "Waiting for me to turn my back? You'll be waiting a while.", "watch")},
        byDeaths(
            after(0, flower("Задумался? Что-то новенькое.", "Thinking it over? That's new.", "smirk")),
            after(4, flower("Передумал? Или просто устал умирать?", "Changed your mind? Or just tired of dying?", "watch"))
        ),
        {king("Не торопись. Я подожду.", "Take your time. I'll wait.", "afraid")}
    }
}
