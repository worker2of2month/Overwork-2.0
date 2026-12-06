local voice = "[voice:v_fluffybuns]"
local meetingX, meetingY = 320, 360

local returns = {
    {
        ru = {"Ты замёрз, дитя? У тебя руки дрожат.", "Я только потянулся к застёжке. Хотел дать тебе свой плащ."},
        en = {"Are you cold, child? Your hands are shaking.", "I was only reaching for the clasp. I wanted to give you my cloak."},
        faces = {"attentive", "wistful"}
    }, {
        ru = {"Вон у окна я растил золотые цветы. Хочешь, расскажу?", "Ты даже головы не повернул. Так и смотришь на мои руки."},
        en = {"I used to grow golden flowers by that window. Shall I tell you about them?", "You didn't even turn your head. You're still watching my hands."},
        faces = {"wistful", "stern"}
    }, {
        ru = {"Подожди у двери. Хотя бы пока я говорю.", "Слышал, как мои когти скребнули по полу? Я и не заметил, что отступил."},
        en = {"Wait by the door. At least let me finish speaking.", "Did you hear my claws scrape the floor? I didn't even realize I'd stepped back."},
        faces = {"stern", "downcast"}
    }
}

local function speak(lines, expressions, atTop)
    local portraits = {}
    for i, line in ipairs(lines) do
        lines[i] = voice .. line
        portraits[i] = "Asgore/" .. expressions[i]
    end
    General.SetDialog(lines, true, portraits, atTop or false)
end

local function glideCamera(targetY, seconds)
    local startY, started = Misc.cameraY, Time.time
    local progress
    repeat
        General.Wait(1)
        progress = math.min(1, (Time.time - started) / seconds)
        local eased = progress * progress * (3 - 2 * progress)
        Misc.cameraY = startY + (targetY - startY) * eased
    until progress == 1
end

local function walkTo(x, y)
    Event.MoveToPoint("Asgore", x, y, false, false)
    repeat
        local feet = Event.GetPosition("Asgore")[2]
        Misc.cameraY = math.max(32, feet - 245)
        General.Wait(1)
    until not Event.IsMoving("Asgore")
end

-- Once, at the first audience, Chara may rehearse the fight before it starts
-- (Encounters/Training.lua). Talking to the king afterwards starts the battle.
local function offerTraining()
    local training = require "TrainingLessons"
    if (audienceDeaths or 0) > 0 or GetAlMightyGlobal(training.askedKey) or GetAlMightyGlobal(training.doneKey) then
        return false
    end
    SetAlMightyGlobal(training.askedKey, true)
    local red, ru = "[color:ff0000]", GetLanguage() == "ru"
    General.SetChoice({red .. (ru and "Потренироваться" or "Train first"), red .. (ru and "Сразу к нему" or "Face him")},
                      red .. (ru and "Сначала прогнать всё в голове? Он не узнает." or "Run through it in my head first? He won't know."))
    if lastChoice ~= 0 then return false end
    Event.SetPage("Asgore", 2)
    Player.CanMove(true)
    General.SetBattle("Training", "fast", true)
    return true
end

local function beginBattle()
    if offerTraining() then return end
    Event.SetAnimHeader("Player", "CharaFlash")
    General.Wait(6)
    Event.SetAnimHeader("Player", "")
    Event.SetDirection("Player", 8)
    General.Wait(1)
    General.SetBattle("Encounter Asgore", "fast", true)
end

local function approachCameraY(kingY, playerY)
    -- Center the space from the child's feet to the top of the king's cloak.
    return math.max(0, (playerY + kingY + 132 - 480) / 2)
end

local function walkTowardKing(distance)
    local king = Event.GetPosition("Asgore")
    Event.MoveToPoint("Player", king[1], king[2] - distance, false, false)
    repeat
        General.Wait(1)
        Misc.cameraY = approachCameraY(king[2], Event.GetPosition("Player")[2])
    until not Event.IsMoving("Player")
end

local function approach(deaths, russian)
    glideCamera(approachCameraY(meetingY, Event.GetPosition("Player")[2]), 0.6)
    local speed = Event.GetSpeed("Player")
    Event.SetSpeed("Player", speed * (1 + deaths * 0.18))
    walkTowardKing(148 + deaths * 18)
    if deaths > 0 then
        -- His feet move north, but he keeps his eyes on the child.
        Event.SetAnimHeader("Asgore", "Backstep")
        Event.MoveToPoint("Asgore", meetingX, meetingY + deaths * 20, false, false)
        local playerY = Event.GetPosition("Player")[2]
        repeat
            General.Wait(1)
            Misc.cameraY = approachCameraY(Event.GetPosition("Asgore")[2], playerY)
        until not Event.IsMoving("Asgore")
        Event.SetDirection("Asgore", 2)
        Event.SetAnimHeader("Asgore", "SternCloak")
        local scene = returns[deaths]
        speak({(russian and scene.ru or scene.en)[2]}, {scene.faces[2]})
    else
        speak({russian and "Ты идёшь ко мне?.. Я думал, ты хотя бы оглянешься."
            or "You're coming closer?.. I thought you'd at least look back."}, {"attentive"})
    end
    walkTowardKing(100 - deaths * 17)
    Event.SetSpeed("Player", speed)
    beginBattle()
end

local function fourthReturn(russian)
    local kingStopY = meetingY + 200
    local childStopY = kingStopY - 36
    local childSpeed, kingSpeed = Event.GetSpeed("Player"), Event.GetSpeed("Asgore")
    local stride = childSpeed * 1.72
    Event.Teleport("Asgore", meetingX, meetingY)
    Event.SetDirection("Asgore", 2)
    Event.SetSpeed("Player", stride)
    Event.MoveToPoint("Player", meetingX, childStopY, false, false)
    local childY
    repeat
        General.Wait(1)
        childY = Event.GetPosition("Player")[2]
        -- Keep the child's feet above the bottom dialogue box as the camera follows.
        Misc.cameraY = math.max(0, childY - 185)
    until childY >= meetingY - 120

    -- Both reach their marks together, even if the player advances the text early.
    Event.SetSpeed("Asgore", stride * (kingStopY - meetingY) / (childStopY - childY))
    Event.SetAnimHeader("Asgore", "Walk")
    Event.MoveToPoint("Asgore", meetingX, kingStopY, false, false)
    Event.SetDirection("Asgore", 2)
    speak(russian and {
        "Дитя, остановись.[w:8] Ты меня слышишь?",
        "Хоть кивни, если слышишь. Я ведь совсем рядом."
    } or {
        "Child, stop.[w:8] Can you hear me?",
        "Give me a nod if you can. I'm right here."
    }, {"attentive", "downcast"})
    while Event.IsMoving("Player") or Event.IsMoving("Asgore") do General.Wait(1) end
    Event.SetSpeed("Player", childSpeed)
    Event.SetSpeed("Asgore", kingSpeed)
    Event.SetAnimHeader("Asgore", "SternCloak")
    beginBattle()
end

function EventPage0()
    if Event.GetPage("Asgore") == 2 then
        Event.Teleport("Asgore", meetingX, meetingY)
    end
end

function EventPage1()
    Player.CanMove(false)
    local russian = GetLanguage() == "ru"
    if audienceDeaths == 4 then
        fourthReturn(russian)
        return
    end
    local scene = returns[audienceDeaths]
    if scene then
        Event.Teleport("Asgore", meetingX, meetingY)
        Event.SetDirection("Asgore", 2)
        speak({(russian and scene.ru or scene.en)[1]}, {scene.faces[1]})
        approach(audienceDeaths, russian)
        return
    end
    local king = Event.GetPosition("Asgore")
    glideCamera(king[2] - 245, 3.2)
    speak(russian and {
        "Знаешь, человек...[w:18] Нет...[w:15] Чем бы ты ни был...",
        "Раньше в этом зале пели птицы."
    } or {
        "You know, human...[w:18] No...[w:15] Whatever you are...",
        "Birds used to sing in this hall."
    }, {"attentive", "wistful"})

    Event.SetAnimHeader("Asgore", "Walk")
    Event.SetDirection("Asgore", 4)
    General.Wait(24)
    -- The window is just out of sight in the left wall.
    walkTo(178, 640)
    walkTo(134, 726)
    Event.SetDirection("Asgore", 4)
    General.Wait(36)
    speak(russian and {
        "Когда-то прямо из этого окна была видна жизнь.",
        "Тысячи монстров. У каждого своя семья, работа и мечты."
    } or {
        "I used to look out of this very window and see life.",
        "Thousands of monsters. Each with a family, a job and dreams of their own."
    }, {"wistful", "smiling"})

    walkTo(178, 640)
    walkTo(meetingX, 570)
    walkTo(meetingX, meetingY)
    Event.SetDirection("Asgore", 2)
    General.Wait(24)
    speak(russian and {
        "Пока ты был отвлечён в королевском зале...",
        "...я убедился, что остатки королевства в сохранности.",
        "В месте, где ты их не найдёшь."
    } or {
        "While you were occupied in the royal hall...",
        "...I made sure those who remain of my kingdom were safe.",
        "Somewhere you will never find them."
    }, {"attentive", "attentive", "stern"}, true)
    Event.SetDirection("Asgore", 4)
    General.Wait(50)
    Event.SetDirection("Asgore", 2)
    General.Wait(35)
    speak(russian and {
        "Но я вижу теперь, что всё это значит гораздо больше.",
        "Ты - пророчество, которое нам некогда обещали.",
        "Ты тот, кто освободит Подземелье от монстров.",
        "Раньше я думал, что это я.",
        "Или что «освободить» означает свободу.",
        "Но теперь я вижу, что это означает истребление...",
        "Мне очень жаль, что я не смог узнать о твоём присутствии раньше.",
        "Я должен был встретить тебя, как и остальных людей, на выходе из Сноудена.",
        "Но я был слишком отвлечён своим несчастьем... и своими сожалениями...",
        "Я прошу простить меня, Тори, за то, что я собираюсь сделать..."
    } or {
        "But now I see how much more this means.",
        "You are the prophecy we were once promised.",
        "The one who will free the Underground of monsters.",
        "I used to think that would be me.",
        "Or that to free someone meant giving them their freedom.",
        "But now I see it means extermination...",
        "I'm so sorry I didn't learn of your presence sooner.",
        "I should have met you at the exit from Snowdin, as I did the other humans.",
        "But I was too caught up in my own misery... and in my regrets...",
        "Forgive me, Tori, for what I'm about to do..."
    }, {"attentive", "stern", "stern", "wistful", "wistful", "shadowed",
        "downcast", "stern", "downcast", "downcast"}, true)
    Event.SetAnimHeader("Asgore", "SternCloak")
    General.Wait(30)
    speak(russian and {
        "Существо.[w:15] Нам пора решить раз и навсегда, кому из нас суждено остаться в живых.",
        "Я не могу позволить тебе пройти дальше..."
    } or {
        "Creature.[w:15] It is time we settled, once and for all, which of us is meant to survive.",
        "I cannot let you go any further..."
    }, {"stern", "shadowed"}, true)
    approach(0, russian)
end

function EventPage2()
    -- A saved audience from the earlier version can resume at the challenge.
    Player.CanMove(false)
    Event.SetAnimHeader("Asgore", "SternCloak")
    approach(0, GetLanguage() == "ru")
end
