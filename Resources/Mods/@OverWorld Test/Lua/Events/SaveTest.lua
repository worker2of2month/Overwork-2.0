function EventPage0()
    local spriteTest = Event.GetSprite(Event.GetName())
    spriteTest.SetAnimation({"SavePoint/0", "SavePoint/1"}, 0.2)
end

function EventPage1()
    if GetRealGlobal("CYFInternalCross2") then
        local count = 5
        for i = 1, 5 do
            if GetRealGlobal("CYFInternalCross" .. i) then
                count = count - 1
            end
        end
        local remaining = GetLanguage() == "ru" and ("Осталось: " .. count .. ".") or (count .. " left.")
        General.SetDialog({"[health:Max][color:ff0000]" .. remaining}, true)
    elseif GetLanguage() == "ru" then
        General.SetDialog({"[health:Max]Слева от тебя застыл странный кенгуру...", "Он не двигается ни на шаг. Это наполняет тебя решимостью."}, true)
    else
        General.SetDialog({"[health:Max]That weird kangaroo staying in place at your left...", 
                           "Seeing that he won't move by an inch fills you with determination."}, true)
    end
    General.Save()
end
