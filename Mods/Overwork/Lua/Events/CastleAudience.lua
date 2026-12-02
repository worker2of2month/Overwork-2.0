local voice = "[voice:v_fluffybuns]"
local meetingX, meetingY = 320, 220

local function speak(lines, atTop)
    for i, line in ipairs(lines) do lines[i] = voice .. line end
    General.SetDialog(lines, false, nil, atTop or false)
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

local function beginBattle()
    Event.SetAnimHeader("Player", "CharaFlash")
    General.Wait(6)
    Event.SetAnimHeader("Player", "")
    Event.SetDirection("Player", 8)
    General.Wait(1)
    General.SetBattle("Encounter Asgore", "fast", true)
end

function EventPage0()
    if Event.GetPage("Asgore") == 2 then
        Event.Teleport("Asgore", meetingX, meetingY)
    end
end

function EventPage1()
    Player.CanMove(false)
    local king = Event.GetPosition("Asgore")
    glideCamera(king[2] - 245, 3.2)
    local russian = GetLanguage() == "ru"
    speak(russian and {
        "Знаешь, человек...[w:18] Нет...[w:15] Что бы ты ни было...",
        "Раньше в этом зале пели птицы."
    } or {
        "You know, human...[w:18] No...[w:15] Whatever you are...",
        "Birds used to sing in this hall."
    })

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
    })

    walkTo(178, 640)
    walkTo(meetingX, 570)
    walkTo(meetingX, meetingY)
    Event.SetDirection("Asgore", 2)
    General.Wait(24)
    speak(russian and {
        "Пока ты был отвлечён в королевском зале, я убедился, что остатки королевства в сохранности.",
        "В месте, где ты их не найдёшь."
    } or {
        "While you were occupied in the royal hall, I made sure those who remain of my kingdom were safe.",
        "Somewhere you will never find them."
    }, true)
    Event.SetDirection("Asgore", 4)
    General.Wait(50)
    Event.SetDirection("Asgore", 2)
    General.Wait(35)
    speak(russian and {
        "Но я вижу теперь, что всё это значит гораздо больше.",
        "Ты — пророчество, которое нам некогда обещали. Ты тот, кто освободит Подземелье от монстров.",
        "Раньше я думал, что это я. Или что «освободить» означает свободу.",
        "Но теперь я вижу, что это означает истребление...",
        "Мне очень жаль, что я не смог узнать о твоём присутствии раньше.",
        "Я должен был встретить тебя, как и остальных людей, на выходе из Сноудена.",
        "Но я был слишком отвлечён своим несчастьем... и своими сожалениями...",
        "Я прошу простить меня, Тори, за то, что я собираюсь сделать..."
    } or {
        "But now I see how much more this means.",
        "You are the prophecy we were once promised. The one who will free the Underground of monsters.",
        "I used to think that would be me. Or that to free someone meant giving them their freedom.",
        "But now I see it means extermination...",
        "I'm so sorry I didn't learn of your presence sooner.",
        "I should have met you at the exit from Snowdin, as I did the other humans.",
        "But I was too caught up in my own misery... and in my regrets...",
        "Forgive me, Tori, for what I'm about to do..."
    }, true)
    Event.SetAnimHeader("Asgore", "SternCloak")
    General.Wait(30)
    speak(russian and {
        "Существо.[w:15] Нам пора решить раз и навсегда, кому из нас суждено остаться в живых.",
        "Я не могу позволить тебе пройти дальше..."
    } or {
        "Creature.[w:15] It is time we settled, once and for all, which of us is meant to survive.",
        "I cannot let you go any further..."
    }, true)
    beginBattle()
end

function EventPage2()
    -- A saved audience from the earlier version can resume at the challenge.
    Event.SetAnimHeader("Asgore", "SternCloak")
    beginBattle()
end
