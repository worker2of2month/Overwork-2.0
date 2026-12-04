-- On TRUE GENOCIDE the run travels with the player. A confirmed save at a
-- star includes these real globals without touching the old battle checkpoint.
local history = {}

function history.get(key)
    if GetRealGlobal("Overwork.Asgore.Difficulty") == 4 then return GetRealGlobal(key) end
    return GetAlMightyGlobal(key)
end

function history.set(key, value)
    if GetRealGlobal("Overwork.Asgore.Difficulty") == 4 then
        SetRealGlobal(key, value)
    else
        SetAlMightyGlobal(key, value)
    end
end

return history
