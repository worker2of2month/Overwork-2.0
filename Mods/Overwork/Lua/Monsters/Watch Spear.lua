local ru = GetLanguage() == "ru"
sprite = "CastleWatch/Spear"
name = ru and "Копейщица" or "Lanceguard"
hp, atk, def = 21, 5, 0
xp, gold = 16, 0
canspare, cancheck = false, false
dialogbubble = "rightwideminus"
commands = ru and {"Осмотреть", "Заговорить"} or {"Check", "Talk"}
comments = {ru and "Копейщица прислушивается к шагам за спиной." or "The lanceguard listens for footsteps behind her."}
randomdialogue = {ru and "Не пущу!" or "No further!"}

function HandleCustomCommand(action)
    if action == "CHECK" or action == "ОСМОТРЕТЬ" then
        BattleDialog({ru and "Копейщица — АТК 5 ЗЩТ 0.\nОна поглядывает туда, откуда слышны шаги."
                         or "Lanceguard — ATK 5 DEF 0.\nShe keeps glancing back at the sound of footsteps."})
    else
        currentdialogue = {ru and "Просто дай им\nуйти." or "Just let them\nget away."}
        BattleDialog({ru and "[color:ff0000]Я спрашиваю, кого она ждёт. В ответ она качает головой."
                         or "[color:ff0000]I ask who she's waiting for. She shakes her head."})
    end
end

function BeforeDamageCalculation()
    SetDamage(99)
    Encounter.Call("GuardSeesSwing", 2)
end

function HandleAttack(damage)
    if damage > 0 then Encounter.Call("GuardHit", 2) end
end

function OnDeath()
    Encounter.Call("GuardDown", 2)
end
