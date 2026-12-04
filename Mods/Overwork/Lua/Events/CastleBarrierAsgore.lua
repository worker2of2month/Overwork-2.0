local king = "Asgore"
local heard = "Overwork.BarrierChallenge.Heard"
local complete = "ow_phase_three_complete"
local radius = 120
local voice = "[voice:v_fluffybuns]"
local waitingForDistance = false

local function face(dx, dy)
    if math.abs(dx) > math.abs(dy) then return dx < 0 and 4 or 6 end
    return dy < 0 and 2 or 8
end

function EventPage0()
    if GetRealGlobal(complete) then
        Event.SetPage(king, -1)
    else
        Event.SetDirection(king, 8)
        Event.SetPage(king, 1)
    end
end

function EventPage1()
    if GetRealGlobal(complete) then
        Event.SetPage(king, -1)
        General.Save(true)
        return
    end
    local p, k = Event.GetPosition("Player"), Event.GetPosition(king)
    local dx, dy = p[1] - k[1], p[2] - k[2]
    if dx * dx + dy * dy > radius * radius then
        waitingForDistance = false
    elseif not waitingForDistance then
        waitingForDistance = true
        Event.SetPage(king, 2)
    end
end

function EventPage2()
    local p, k = Event.GetPosition("Player"), Event.GetPosition(king)
    Event.SetDirection("Player", face(k[1] - p[1], k[2] - p[2]))
    local russian = GetLanguage() == "ru"
    if not GetRealGlobal(heard) then
        General.Wait(18)
        General.SetDialog({
            voice .. (russian and "В саду меня однажды спросили, чем пахнет дождь наверху."
                or "Once, in the garden, someone asked me what rain smells like up there."),
            voice .. (russian and "Я ответил: «Потерпите ещё немного». Даже имени не спросил."
                or "I said, “Just a little longer.” I never even asked their name.")
        }, true, {"Asgore/wistful", "Asgore/downcast"})
    end
    Event.SetDirection(king, face(p[1] - k[1], p[2] - k[2]))
    General.Wait(12)
    if GetRealGlobal(heard) then
        General.SetDialog({voice .. (russian and "Я всё ещё здесь, дитя."
            or "I'm still here, child.")}, true, {"Asgore/attentive"})
    else
        General.SetDialog({
            voice .. (russian and "Дитя, если дверь откроется, а выйти будет некому… разве я сдержал слово?"
                or "Child, if that door opens and no one is left to step outside… have I kept my promise?"),
            voice .. (russian and "Слышишь? Кто-то ещё бежит по лестнице. Пусть успеет."
                or "Listen. Someone's still running down the stairs. Give them time.")
        }, true, {"Asgore/attentive", "Asgore/stern"})
    end
    SetRealGlobal(heard, true)
    Event.SetPage(king, 1)
    General.SaveAt("BarrierSave")
    General.SetBattle("Phase 3 - Barrier", "normal", true)
end
