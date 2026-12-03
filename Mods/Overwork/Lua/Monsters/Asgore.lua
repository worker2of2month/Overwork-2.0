-- A basic monster script skeleton you can copy and modify for your own creations.
local phases = require "Libraries/AsgorePhases"
local function russian()
    return GetLanguage and GetLanguage() == "ru"
end

function RefreshLanguage()
    if phaseTwoActive then
        name = russian() and "Азгор" or "Asgore"
        commands = {}
        defensemisstext = russian() and "БЛОК" or "BLOCKED"
        noattackmisstext = russian() and "МИМО" or "MISS"
        check = russian() and "За спиной Азгора горят шесть душ." or "Six SOULs shine behind Asgore."
        return
    end
    if russian() then
        comments = {"На камнях остаются следы копоти.", "Азгор преграждает путь к Барьеру.", "От трезубца тянет жаром."}
        commands = {"Заговорить", "Прислушаться", "Оглядеться"}
        check = "Король подземелья. Обеими руками держит трезубец."
    else
        comments = {"Soot settles on the stones.", "Asgore stands between you and the barrier.", "Heat rolls off the trident."}
        commands = {"Talk", "Listen", "Look"}
        check = "King of the Underground. Both hands are on his trident."
    end
end

local lines = {
    [0] = {"Дрогнула рука? У меня тоже.", "Did your hand shake? Mine did, too."},
    [1] = {
        {"Человек... Ты ведь понимаешь, почему я не могу тебя пропустить?",
         "Там, за Барьером, сейчас кто-то будит своих детей.",
         "Между тобой и целым миром остался только я."},
        {"Human... You understand why I can't let you pass, don't you?",
         "Beyond the barrier, someone is waking their children right now.",
         "I'm all that stands between you and the rest of the world."}
    },
    [2] = {
        {"Я [lettereffect:shake,1]ненавижу[lettereffect:none] тебя за то, что ты сделал с моим народом.",
         "Здесь, в этом зале, я обещал им, что они ещё увидят солнце."},
        {"I [lettereffect:shake,1]hate[lettereffect:none] you for what you did to my people.",
         "Here in this hall I promised them they'd see the sun again."}
    },
    [3] = {"Ты всё смотришь мне за плечо. Да, Барьер там.", "You keep looking over my shoulder. Yes, that's the barrier."},
    [4] = {"Одной человеческой души мало, чтобы пройти сквозь него.", "One human soul alone can't pass through it."},
    [5] = {
        {"Моя душа переживёт меня на несколько мгновений.", "Тебе этого хватит."},
        {"My soul will linger for a few moments after I'm gone.", "That will be long enough for you."}
    },
    [6] = {"Если бы дело было только во мне, я бы опустил трезубец.", "If it were only my life at stake, I'd lower my trident."},
    [7] = {"Что ты сделаешь, когда выйдешь к людям?", "What will you do when you reach the surface?"},
    [8] = {"Там увидят ребёнка и протянут тебе руку.", "Someone will see a child and reach out a hand."},
    [9] = {
        {"Я тоже подал руку девочке, когда она спросила дорогу домой.",
         "А лицо у неё было совсем как у тебя.[w:5] Особенно глаза."},
        {"I held out my paw once, to a girl who asked for the way home.",
         "Her face looked so much like yours.[w:5] The eyes, especially."}
    },
    [10] = {
        {"Мы так и шли через весь дворец.", "У самых дверей она сказала мне спасибо."},
        {"We walked through the whole palace hand in hand.", "At the very last door, she thanked me."}
    },
    [11] = {"Как же мне теперь просить тебя поверить мне на слово?", "How can I ask you to take my word for anything now?"},
    [12] = {"Давай попробуем вот что. Отведи оружие в сторону.", "Let's try something. Turn your weapon aside."},
    [13] = {"Я подожду, дитя.", "I'll wait, child."},
    [14] = {"Нет?..[w:7] Тори знала бы, что ещё тебе сказать.", "No?[w:7] Tori would have known what to say next."},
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
    [21] = {"У самых дверей та девочка тоже позвала папу. Тихонько так.", "At that last door, the little girl called for her dad, too. So softly."},
    [22] = {"Я тоже обернулся. Мне так хотелось, чтобы он вошёл.", "I looked back, too. How I wished he'd come through that door."},
    [23] = {"У тех детей, за Барьером, тоже есть отцы.", "The children beyond the barrier have fathers, too."},
    [24] = {"Мне их даже не предупредить. Так далеко мой голос не дойдёт.", "I can't even warn them. My voice won't carry that far."},
    [25] = {"Я когда-то объявил людям войну. Они об этом даже не знают.", "I declared war on humankind once. They don't even know."},
    [26] = {"Пусть так и будет. Эта война останется под горой.", "Let it stay that way. This war ends under the mountain."},
    [27] = {"Этот медальон...[w:6] У моего сына был такой же.", "That locket...[w:6] My son had one just like it."},
    [28] = {"А ты о ком думаешь, когда берёшь его в руку?", "Who do you think of when you hold it in your hand?"},
    [29] = {"Я помню, как застёгивал эту цепочку.", "I remember doing up that clasp."},
    [30] = {"Он стоял так смирно, пока я возился с ней.", "He stood so still while I fumbled with it."},
    [31] = {"А потом бегом к зеркалу. Хотел увидеть сам.", "Then he ran to the mirror. He wanted to see for himself."},
    [32] = {"Помню даже след его босой лапы на плитке.", "I even remember his bare paw print on the tile."},
    [33] = {"У дверей тебя ждёт такая же пыль.", "There's dust just like that by the door."},
    [34] = {"В ней видны твои следы. Только в одну сторону.", "I can see your footprints in it. All going one way."},
    [35] = {"Ещё можно повернуть обратно.", "There's still time to turn around."},
    [36] = {"Я слышу, как звенит у тебя цепочка.", "I can hear that little chain of yours."},
    [37] = {"Убери её под ворот. Целее будет.", "Tuck it under your collar. It'll be safer there."},
    [38] = {"Вот я и снова говорю с тобой как отец.", "There I go, talking to you like a father again."},
    [39] = {
        {"Теперь я вижу, сколько в тебе решимости.",
         "Будь весь мир против тебя, ты бы всё равно сделал ещё шаг.",
         "И всё-таки... Отступи, дитя. Даю слово, я тебя отпущу."},
        {"I can see the determination in you now.",
         "If the whole world stood in your way, you'd take another step.",
         "Even so... Turn back, child. You have my word. I'll let you go."}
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
        if value == 0 then Encounter.Call("PhaseTwoDefenseImpact","king") end
        return
    end
    if guarding and value == 0 then
        previousMissText = defensemisstext
        defensemisstext = "BLOCKED"
    end
end

function BeginFinalDialogue()
    currentdialogue = russian() and {
        "Завтра там, наверху, снова разбудят детей.",
        "Я бы хотел, чтобы и тебя кто-нибудь позвал к завтраку.",
        "Прости, дитя. К Барьеру я тебя не пропущу.",
        "А здесь, под горой...[w:6] Мне ведь больше [lettereffect:shake,1]некого[lettereffect:none] защищать.",
        "Несмотря на всё...[w:8] пфф...[w:12] я всё ещё стою здесь..."
    } or {
        "Tomorrow they'll wake their children up there again.",
        "I wish someone would call you down to breakfast, too.",
        "Forgive me, child. I can't let you reach the barrier.",
        "Down here...[w:6] there's [lettereffect:shake,1]no one[lettereffect:none] left for me to protect.",
        "After everything...[w:8] huff...[w:12] I'm still standing here..."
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
    local turn = timedOut and 0 or landedHits
    if turn == phases.finaleAt then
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
        currentdialogue = {russian() and "Говори, дитя. Тебя я ещё могу выслушать." or "Speak, child. I can still hear you out."}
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
