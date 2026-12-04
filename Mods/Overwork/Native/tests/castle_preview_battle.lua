debugBattle = true
fromCastleAudience = audienceDeaths < 5
local keys = {"Overwork.Asgore.Attempts", "Overwork.Asgore.Deaths", "Overwork.Asgore.LastDefeat"}
local original = {}
for i, key in ipairs(keys) do original[i] = GetAlMightyGlobal(key) end
assert(original[1] and original[2] == 5 and original[3], "expected the existing story profile")
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")

function Update()
    assert(GetCurrentState() == (audienceDeaths == 0 and "ASGOREINTRO" or "ACTIONSELECT"))
    local lang = GetLanguage() == "ru" and 1 or 2
    local reminder = require("Libraries/AsgoreStatusText").deathReminders[audienceDeaths]
    if reminder then
        assert(encountertext:find(reminder[lang], 1, true))
    elseif audienceDeaths > 0 then
        assert(encountertext:find(tostring(audienceDeaths), 1, true))
    end
    SaveAsgorePhaseCheckpoint(false)
    Player.Hurt(9999)
    local exchange = require("Libraries/AsgoreCharaDeathText")[audienceDeaths + 1]
    if exchange then assert(deathtext[1]:find(exchange[lang][1], 1, true)) end
    for i, key in ipairs(keys) do assert(GetAlMightyGlobal(key) == original[i], key) end
    print("preview defeat verified")
end
