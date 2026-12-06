-- At the first audience Chara offers to rehearse the fight. Accepting starts the
-- training battle and leaves the king waiting to be spoken to.
local runtime = getmetatable(_ENV).__index

function EventPage0()
    SetAlMightyGlobal("Overwork.Training.Asked", nil)
    SetAlMightyGlobal("Overwork.Training.Done", nil)
    local choice, fight = General.SetChoice, General.SetBattle
    local offered = false
    General.SetChoice = function(options, question, ...)
        local ru = GetLanguage() == "ru"
        assert(question:find(ru and "прогнать" or "Run through", 1, true), "unexpected choice before the battle")
        assert(options[1]:find(ru and "Потренироваться" or "Train first", 1, true))
        offered = true
        return choice(options, question, ...)
    end
    General.SetBattle = function(name, mode, noFlee)
        assert(offered, "the battle began without the training offer")
        assert(name == "Training" and GetAlMightyGlobal("Overwork.Training.Asked") == true)
        assert(Event.GetPage("Asgore") == 2, "the king must wait to be spoken to after the training")
        print("offered training before the first audience")
        return fight(name, mode, noFlee)
    end
    -- Confirm advances every line; the choice keeps its first option.
    runtime.Input = setmetatable({}, {__index = function(_, key)
        if key == "Confirm" then return Time.frameCount % 8 == 0 and 1 or 0 end
        return 0
    end})
end
