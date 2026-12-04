local key = "Overwork.CastleBell."
local function say(ru, en)
    General.SetDialog({"[color:ff0000]" .. (GetLanguage() == "ru" and ru or en)}, true)
end

local function hide(name)
    if Event.Exists(name) then Event.SetPage(name, -1) end
end

local function updateBell()
    local fitted = GetRealGlobal(key .. "Clapper")
    local open = GetRealGlobal(key .. "Open")
    Event.GetSprite("HungClapper").alpha = fitted and 1 or 0
    Event.SetAnimHeader("SignalPlate", "Step" .. (open and 3 or GetRealGlobal(key .. "Strikes") or 0))
    if fitted then hide("FallenClapperArt") end
    if open then hide("WatchGate") end
end

function EventPage0()
    updateBell()
end

local function openGate()
    SetRealGlobal(key .. "Open", true)
    updateBell()
    General.PlaySound("switch", 0.4)
end

function EventPage1()
    local name = Event.GetName()
    if name == "FallenClapper" then
        SetRealGlobal(key .. "Clapper", true)
        hide("FallenClapper")
        updateBell()
        General.PlaySound("switch", 0.26)
        say("Я поднимаю язык и вешаю его обратно. Одна тяга прижимает к колоколу кожаную подушечку. Другая даёт ему звенеть.",
            "I hang the clapper back in place. One pull presses a leather pad to the bell. The other lets it ring.")
    elseif name == "SignalPlate" then
        say("Я читаю зарубки под словом «Караулка». Короткий звон, длинный, короткий.",
            "I read the notches under WATCH. A short ring, a long one, then a short one.")
    elseif name == "WatchGate" then
        -- A traveler returning from an older save can lift the latch from the inside.
        if Event.GetPosition("Player")[1] > Event.GetPosition(name)[1] then
            openGate()
            say("Я снимаю щеколду с внутренней стороны.", "I lift the latch from the inside.")
        else
            say("Я вижу засов с той стороны. На калитке вырезан колокол с двумя шнурами.",
                "I see the bolt on the far side. A bell with two cords is carved into the gate.")
        end
    elseif not GetRealGlobal(key .. "Clapper") then
        say("Я дёргаю шнур. Колокол качается беззвучно. Внизу, на плитах, лежит его язык.",
            "I pull the cord. The bell swings silently. Its clapper lies on the paving below.")
    elseif GetRealGlobal(key .. "Open") then
        say("Я отпускаю шнур. Калитка уже открыта.", "I let go of the cord. The gate is already open.")
    else
        local short = name == "DampedPull"
        General.PlaySound(short and "castle_bell_damped" or "castle_bell_free", 0.39)
        local strikes = GetRealGlobal(key .. "Strikes") or 0
        if short ~= (strikes ~= 1) then
            SetRealGlobal(key .. "Strikes", 0)
            updateBell()
            General.Wait(12)
            General.PlaySound("switch", 0.2)
            General.Wait(6)
            General.PlaySound("switch", 0.18)
            say("Я слышу два сухих щелчка. Три окошка на планке снова тёмные.",
                "I hear two dry clicks. All three windows on the plate are dark again.")
            return
        end
        strikes = strikes + 1
        SetRealGlobal(key .. "Strikes", strikes)
        if strikes == 3 then
            General.Wait(12)
            openGate()
            say("Я слышу, как с той стороны отодвигают засов. Калитка открыта.",
                "I hear someone draw the bolt on the far side. The gate is open.")
        else
            updateBell()
        end
    end
end
