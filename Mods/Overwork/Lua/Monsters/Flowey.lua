sprite = "empty"
hp, atk, def = 1, 0, 0
unkillable = true
canspare, cancheck = false, false
currentdialogue, randomdialogue, commands = {}, {}, {}
voice = "v_flowey"
dialogbubble = "top"
dialogueprefix = "[effect:none]"

function RefreshLanguage()
    local ru = GetLanguage and GetLanguage()=="ru"
    name = ru and "Флауи" or "Flowey"
    defensemisstext = ru and "МИМО" or "MISS"
    noattackmisstext = defensemisstext
end

function BeforeDamageCalculation()
    SetDamage(0)
    Encounter.Call("PhaseTwoDodge","flower")
end

function BeforeDamageValues(value)
    if value == 0 then Encounter.Call("PhaseTwoDefenseImpact","flower") end
end

function HandleAttack()
    currentdialogue={}
end

function FinishLine()
    Encounter.Call("FinishFloweyLine")
end

RefreshLanguage()
