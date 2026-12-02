enemies, nextwaves = {}, {"bullettest_bouncy"}
wavetimer = 12.5/60
local pauseAt, resumed, wave
function EncounterStarting() State("DEFENDING") end
function EnteringState(next, old)
    if next == "ACTIONSELECT" then
        assert(old == "DEFENDING" and resumed)
        assert(math.abs(Time.wave - 21/60) < .000001, "wave expired at " .. Time.wave)
    end
end
function Update()
    if GetCurrentState() == "ACTIONSELECT" then
        assert(Time.wave == -1)
        print("timed wave excluded eight paused frames")
        State("DONE")
    elseif not pauseAt and Time.wave >= 3.9/60 then
        wave = Wave[1]
        pauseAt = Time.frameCount
        State("PAUSE")
    elseif pauseAt and Time.frameCount == pauseAt+8 then
        assert(Wave[1] == wave)
        State("DEFENDING")
        resumed = true
    end
end
