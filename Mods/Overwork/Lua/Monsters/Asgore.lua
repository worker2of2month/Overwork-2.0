-- A basic monster script skeleton you can copy and modify for your own creations.
local phasePlan = require "Libraries/AsgorePhases"
local phases = phasePlan(3)

function SetFirstBattleDifficulty(difficulty)
    phases = phasePlan(difficulty)
end
local function russian()
    return GetLanguage and GetLanguage() == "ru"
end

local blockedText
function RefreshLanguage()
    local ru = russian()
    blockedText = ru and "БЛОК" or "BLOCKED"
    if phaseTwoActive then
        name = ru and "Азгор" or "Asgore"
        commands = {}
        defensemisstext = blockedText
        noattackmisstext = ru and "МИМО" or "MISS"
        check = ru and "За спиной Азгора горят шесть душ." or "Six SOULs shine behind Asgore."
        return
    end
    noattackmisstext = ru and "МИМО" or nil
    defensemisstext = noattackmisstext
    if ru then
        comments = {"На камнях остаются следы копоти.", "Азгор преграждает путь к барьеру.", "От трезубца тянет жаром."}
        commands = {"Заговорить", "Прислушаться", "Оглядеться"}
        check = "Король Подземелья. Обеими руками держит трезубец."
    else
        comments = {"Soot settles on the stones.", "Asgore stands between you and the barrier.", "Heat rolls off the trident."}
        commands = {"Talk", "Listen", "Look"}
        check = "King of the Underground. Both hands are on his trident."
    end
end

local lines = {
    [0] = {"Не торопишься. Я тоже.", "You're in no hurry. Neither am I."},
    [1] = {
        {"Человек. До меня дошли вести из Сноудина.",
         "А потом донесения перестали приходить."},
        {"Human. Word reached me from Snowdin.",
         "Then the reports stopped coming."}
    },
    [2] = {
        {"Я столько лет учился никого не ненавидеть. Ты управился за одно утро.",
         "Здесь, в этом зале, я обещал им, что они ещё увидят солнце."},
        {"I spent years learning not to hate anyone. You undid that in one morning.",
         "Here in this hall I promised them they'd see the sun again."}
    },
    [3] = {"Ты всё смотришь мне за плечо. Да, барьер там.", "You keep looking over my shoulder. Yes, that's the barrier."},
    [4] = {"Одной человеческой души мало, чтобы пройти сквозь него.", "One human soul alone can't pass through it."},
    [5] = {
        {"Моя душа переживёт меня на несколько мгновений.", "Тебе этого хватит."},
        {"My soul will linger for a few moments after I'm gone.", "That will be long enough for you."}
    },
    [6] = {"Если бы дело было только во мне, я бы опустил трезубец.", "If it were only my life at stake, I'd lower my trident."},
    [7] = {"Что ты сделаешь, когда выйдешь к людям?", "What will you do when you reach the surface?"},
    [8] = {"Там увидят ребёнка и протянут тебе руку.", "Someone will see a child and reach out a hand."},
    [9] = {
        {"Однажды я подал руку девочке, когда она спросила дорогу домой.",
         "А лицо у неё было совсем как у тебя.[w:5] Особенно глаза."},
        {"I held out my paw once, to a girl who asked for the way home.",
         "Her face looked so much like yours.[w:5] The eyes, especially."}
    },
    [10] = {
        {"Мы так и шли через весь дворец.", "У самых дверей она сказала мне спасибо."},
        {"We walked through the whole palace hand in hand.", "At the very last door, she thanked me."}
    },
    [11] = {"Когда мне сказали, что по лесу идёт ребёнок, я вспомнил её.", "When they told me a child was in the woods, I thought of her."},
    [12] = {"Я велел дозорным проводить тебя в город.", "I told the sentries to see you safely into town."},
    [13] = {"Я всё ждал, когда они вернутся.", "I kept waiting for them to come back."},
    [14] = {"Дозорные были совсем молодые. Один ещё заикался.", "The sentries were so young. One of them still stammered."},
    [15] = {"А я, видишь, опять смотрю на сосуды.", "And here I am, looking at those vessels again."},
    [16] = {"Шесть душ под стеклом. Я мог принять их силу.", "Six souls under glass. I could have taken their power."},
    [17] = {"Если мне не хватит сил, за это заплатят те, наверху.", "If my strength fails, the people up there will pay for it."},
    [18] = {
        {"Я хотел открыть первый сосуд. Уже взялся за крышку...", "И опять почувствовал ту ладонь в своей."},
        {"I wanted to open the first vessel. My paw was on the lid...", "And I felt that little hand in mine again."}
    },
    [19] = {
        {"Крышку я так и не поднял. Только шепнул сквозь стекло...", "Если когда-нибудь встретите моих, передайте..."},
        {"I never lifted the lid. I just whispered through the glass...", "If you ever see my children, tell them..."}
    },
    [20] = {"Скажите, что [lettereffect:shake,1]папа[lettereffect:none]...[w:10] Дальше я не смог.",
            "Tell them their [lettereffect:shake,1]dad[lettereffect:none]...[w:10] That was as far as I got."},
    [21] = {"Слышишь эхо? Раньше здесь стоял такой гомон.", "Hear that echo? This hall used to be so loud."},
    [22] = {"Папирус с порога объявлял себя во весь голос.", "Papyrus used to announce himself from the doorway."},
    [23] = {"Я говорил ему, что во дворце его и так все знают.", "I'd tell him everyone in the palace knew him already."},
    [24] = {"Он так хотел стать стражем. За что ты его убил?", "He wanted so badly to be a guard. Why did you kill him?"},
    [25] = {"Андайн велела всем уходить. А сама осталась.", "Undyne told everyone to run. She stayed behind."},
    [26] = {"Благодаря ей до дворца хоть кто-то добрался.", "She's the reason any of them reached the palace."},
    [27] = {"Этот медальон...[w:6] У сына был такой же.", "That locket...[w:6] My son had one like it."},
    [28] = {"Он носил его поверх свитера, чтобы все видели.", "He wore his over his sweater so everyone could see."},
    [29] = {"Сколько раз я застёгивал эту цепочку у него на шее.", "How many times did I fasten that chain around his neck?"},
    [30] = {"Я мог бы говорить о нём до рассвета.", "I could talk about him till dawn."},
    [31] = {"Я знаю почти всех родителей в городе.", "I know nearly every parent in the city."},
    [32] = {"Сегодня у ворот одна мать ждала сына.", "A mother waited for her son at the gates today."},
    [33] = {"Увидела следы на камне. Думала, его.", "She saw tracks on the stone. She thought they were his."},
    [34] = {"А это были твои следы. В пыли моих подданных.", "They were yours. In the dust of my people."},
    [35] = {"Наверху прячутся дети. Они слышат, как мы бьёмся.", "Children are hiding upstairs. They can hear us fighting."},
    [36] = {"Ты смотришь на моё колено. Зря. Я не упаду.", "You're watching my knee. Don't bother. I'm not going down."},
    [37] = {"Тори говорила, что я упрямее любой горы.", "Tori used to say I was more stubborn than any mountain."},
    [38] = {"Права была. Гора всё ещё стоит.", "She was right. This mountain is still standing."},
    [39] = {
        {"Ты ведь ждал, когда я его выроню?",
         "Не выроню. Он часть моей магии.",
         "У тебя был свой удар. Теперь мой."},
        {"You've been waiting for me to drop it, haven't you?",
         "I won't. It's part of my magic.",
         "You had your strike. Now it's my turn."}
    },
}

RefreshLanguage()

sprite = "asgoreempty" --Always PNG. Extension is added automatically.

name = "Asgore"
voice = "v_fluffybuns"
dialogueprefix = "[effect:none]"
hp = 1000
exhausted = false
landedHits = 0
atk = 30
def = 255
dialogbubble = "rightwide" -- See documentation for what bubbles you have available.
canspare = false
cancheck = true
xp = 10
gold = 20
autolinebreak = true
unescape = true

-- A timed-out strike skips BeforeDamageValues. A resolved strike can also heal for one HP.
local resolvedDamage
local guarding = false
local counterStrike = false
local previousMissText
function BeforeDamageCalculation()
    if phaseTwoActive then
        SetDamage(0)
        Encounter.Call("PhaseTwoDodge","king")
        return
    end
    guarding = exhausted and (counterStrike or GetCurrentState() == "ATTACKING") and Encounter.StartAsgoreGuard ~= nil
    if guarding then
        SetDamage(0)
        Encounter.Call("StartAsgoreGuard")
    end
end

function BeforeDamageValues(value)
    resolvedDamage = value
    if phaseTwoActive then
        -- The guard recoils on every landed strike, even if the engine dealt damage.
        Encounter.Call("PhaseTwoDefenseImpact","king")
        return
    end
    if guarding and value == 0 then
        previousMissText = defensemisstext
        defensemisstext = blockedText
    end
end

function BeginFinalDialogue()
    -- The last-stand line after the memories says who is still behind him; don't repeat it here.
    currentdialogue = russian() and {
        "Сейчас...[w:10] отдышусь, и продолжим.",
        "Когда пришла первая весть, я приказал отпереть дворец.",
        "Думал, сюда ещё успеют добежать.",
        "До сих пор помню последнего. Он всё оглядывался.",
        "Он ждал сестру.[w:6] Она так и [lettereffect:shake,1]не пришла[lettereffect:none].",
        "А ты шёл следом.[w:8] Не бежал.[w:8] [lettereffect:shake,1]Шёл[lettereffect:none].",
        "Ты хоть раз остановился?[w:8] Хоть перед одним из них?",
        "На ту лестницу ты не ступишь.[w:8] Слышишь?[w:8] [lettereffect:shake,1]Не ступишь[lettereffect:none].",
        "Несмотря на всё...[w:12] я всё ещё стою здесь..."
    } or {
        "I'll catch my breath...[w:10] and then we go on.",
        "When the first message came, I had the palace gates opened.",
        "I thought they'd still have time to reach us.",
        "I remember the last one through. He kept looking back.",
        "He was waiting for his sister.[w:6] She [lettereffect:shake,1]never came[lettereffect:none].",
        "And you came after them.[w:8] Not running.[w:8] [lettereffect:shake,1]Walking[lettereffect:none].",
        "Did you stop even once?[w:8] For even one of them?",
        "You will not set foot on those stairs.[w:8] Hear me?[w:8] [lettereffect:shake,1]Not one step[lettereffect:none].",
        "After everything...[w:12] I'm still standing here..."
    }
end

function LandAsgoreCounter()
    if counterStrike or landedHits >= phases.finaleAt then return end
    counterStrike = true
    Player.ForceAttack(1)
end

function HandleAttack(attackstatus)
    local timedOut = attackstatus == -1 and resolvedDamage == nil
    resolvedDamage = nil
    if phaseTwoActive then
        currentdialogue={}
        return
    end
    if not timedOut then
        landedHits = math.min(phases.finaleAt, landedHits + 1)
        exhausted = landedHits >= phases.exhaustedAt
        if landedHits == phases.exhaustedAt and Encounter.SaveAsgorePhaseCheckpoint then
            Encounter.Call("SaveAsgorePhaseCheckpoint", {counterStrike})
        end
    end
    if guarding and attackstatus == 0 then
        defensemisstext, previousMissText = previousMissText, nil
        Encounter.Call("AsgoreGuardImpact")
    elseif (timedOut or attackstatus == 0) and Encounter.PlayAsgoreMissSplit then
        Encounter.Call("PlayAsgoreMissSplit")
    end
    guarding = false
    local turn = phases.storyHit(timedOut and 0 or landedHits)
    if turn == 40 then
        BeginFinalDialogue()
    else
        local entry = (turn == 1 and openingAfterDefeat) or (rematchSpeech and rematchSpeech[turn]) or lines[turn]
        local speech = entry[russian() and 1 or 2]
        currentdialogue = type(speech) == "table" and speech or {speech}
    end
    if counterStrike then
        counterStrike = false
        Encounter.Call("FinishAsgoreCounter")
    end
end

function HandleCustomCommand(command)
    if command == "TALK" or command == "ЗАГОВОРИТЬ" then
        currentdialogue = {russian() and "Я слушаю. Назови хоть одного, кого ты убил." or "I'm listening. Name one of the monsters you killed."}
    elseif command == "LISTEN" or command == "ПРИСЛУШАТЬСЯ" then
        local text
        if exhausted then
            text = russian() and "Слышно, как Азгор с трудом переводит дыхание." or "You hear Asgore struggling to catch his breath."
        else
            text = russian() and "Слышно, как трезубец тихо звякает о камень." or "You hear the trident chime softly against the stone."
        end
        BattleDialog({text})
        currentdialogue = {}
    elseif command == "LOOK" or command == "ОГЛЯДЕТЬСЯ" then
        BattleDialog({russian() and "На медальоне дрожит отсвет огня." or "Firelight flickers on the locket."})
        currentdialogue = {}
    end
end
