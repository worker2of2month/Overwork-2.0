-- Compare the live projectile geometry at the same tier and with the same
-- movement on both laps. Only armed projectiles enter the samples.
local patterns = {"roots","ring","echo","hedge","bloom","afterimage","volley","vents","scythes","weave"}
local spawn, finishBattle = CreateProjectile, EndWave
local live, samples, firstLap, waveUpdate, waveCleanup
local case, frame, finished = 0, 0, false

function CreateProjectile(...)
    local p = spawn(...)
    live[#live+1] = p
    return p
end

function EndWave() finished = true end

local function sample()
    local positions = {}
    for i = #live, 1, -1 do
        local p = live[i]
        if not p.isactive then
            table.remove(live, i)
        else
            local danger = p.GetVar("danger")
            if danger then
                positions[#positions+1] = ("%s/%d/%d"):format(danger, math.floor(p.x), math.floor(p.y))
            end
        end
    end
    table.sort(positions)
    samples[#samples+1] = table.concat(positions, "|")
end

local run
local function startWave()
    local pattern = patterns[math.floor(case / 4) + 1]
    Encounter = {phaseTwoPattern=pattern, phaseTwoTarget=case%4<2 and "king" or "flower",
                 phaseTwoRound=18, phaseTwoRepeat=case%2==1, Call=function() end}
    live, samples, frame, finished = {}, {}, 0, false
    dofile(UTPRModRoot .. "/Lua/Waves/ASGORE_phase2_sixroots.lua")
    waveUpdate, waveCleanup = Update, EndingWave
    Update, OnHit = run, function() end
end

run = function()
    frame = frame + 1
    if not Encounter.phaseTwoTeleporting then
        Player.MoveTo(83*math.sin(frame/64), 38*math.sin(frame/41), true)
    end
    waveUpdate()
    if frame%12 == 0 then sample() end
    if not finished then return end
    waveCleanup()
    local trace = table.concat(samples, "\n")
    assert(trace:find("/", 1, true), "empty attack: " .. Encounter.phaseTwoPattern)
    if Encounter.phaseTwoRepeat then
        assert(trace ~= firstLap, Encounter.phaseTwoPattern .. " repeated its first lap for " .. Encounter.phaseTwoTarget)
    else
        firstLap = trace
    end
    case = case + 1
    if case == #patterns * 4 then
        print("verified distinct second laps for all ten duets and both targets")
        finishBattle()
    else
        startWave()
    end
end

startWave()
