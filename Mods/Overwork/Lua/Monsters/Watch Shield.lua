local ru = GetLanguage() == "ru"
sprite = "CastleWatch/Shield"
name = ru and "Щитоносец" or "Shieldkeeper"
hp, atk, def = 27, 4, 2
xp, gold = 18, 0
canspare, cancheck = false, false
dialogbubble = "leftwideminus"
commands = ru and {"Осмотреть", "Заговорить"} or {"Check", "Talk"}
comments = {ru and "Щитоносец упирается пятками в камень." or "The shieldkeeper digs his heels into the stone."}
randomdialogue = {ru and "Стой!" or "Halt!"}

function HandleCustomCommand(action)
    if action == "CHECK" or action == "ОСМОТРЕТЬ" then
        BattleDialog({ru and "Щитоносец - АТК 4 ЗЩТ 2.\nПод кромкой щита видны дрожащие колени."
                         or "Shieldkeeper - ATK 4 DEF 2.\nHis knees shake below the rim of his shield."})
    else
        currentdialogue = {ru and "Там ещё дети.\nЯ не отступлю." or "There are kids\nback there.\nI'm staying."}
        BattleDialog({ru and "[color:ff0000]Я прошу его отойти. Он крепче берётся за щит."
                         or "[color:ff0000]I ask him to move. He tightens his grip on the shield."})
    end
end

function BeforeDamageCalculation()
    SetDamage(99)
    Encounter.Call("GuardSeesSwing", 1)
end

function HandleAttack(damage)
    if damage > 0 then Encounter.Call("GuardHit", 1) end
end

function OnDeath()
    Encounter.Call("GuardDown", 1)
end
