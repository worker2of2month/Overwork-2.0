local lastLift = 0
local lastPan = 0
local ambience
local threshold
local chamberY
local function smooth(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

local function wallStrength(x, y)
    local dx = math.max(-390 - x, 0, x - 1360)
    local dy = math.max(0, chamberY + 670 - y)
    return smooth(1 - math.sqrt(dx * dx + dy * dy) / 1540)
end

local function blendRoom(x, y)
    local reveal = smooth((y - 1100) / 180)
    local distance = math.sqrt((x - 1212)^2 + (y - 1100)^2)
    local cave = wallStrength(1212, 1100) * smooth(1 - distance / 1140)
    local near = cave + (wallStrength(x, y) - cave) * reveal
    local byBraziers = y < 350 and x < 640
    local track = byBraziers and "Overworld/brazier" or "Overworld/barrier_hum"
    if ambience ~= track then
        NewAudio.PlaySound("src", track, true, 0)
        if not byBraziers then
            local length = NewAudio.GetTotalTime("src")
            if length > 0 then NewAudio.SetPlayTime("src", Time.time % length) end
        end
        ambience = track
    end
    local volume = byBraziers and 0.38 * (1 - smooth((y - 230) / 120)) or 0.035 + 0.79 * near
    NewAudio.SetVolume("src", volume)
    NewAudio.SetVolume("StaticKeptAudio", 1 - smooth((near - 0.12) / 0.83))
    threshold.alpha = reveal
    if threshold.alpha > 0 then
        threshold.shader.SetFloat("phase", (Time.time % 6.4) * (2 * math.pi / 6.4))
        threshold.shader.SetFloat("eyeOffset", (x - 340) * 0.065)
    end
end

local function frameRoom(x, y)
    -- The early terrace retains its western screen edge. Past the caves the
    -- camera can follow the player into the western aisle of the audience hall.
    local pan = math.max(0, 320 - x) * (1 - smooth((y - 800) / 200))
    local lift = 48 * smooth((y - chamberY + 100) / 360)
    if pan ~= lastPan then
        Misc.cameraX = Misc.cameraX + pan - lastPan
        lastPan = pan
    end
    if lift ~= lastLift then
        Misc.cameraY = Misc.cameraY + lift - lastLift
        lastLift = lift
    end
end

function EventPage0()
    threshold = Event.GetSprite("Threshold")
    chamberY = Event.GetPosition("Threshold")[2]
    threshold.Set("px")
    threshold.SetPivot(0.5, 0)
    threshold.Scale(2240, 1280)
    threshold.shader.Set("Overworld", "barrier_chamber")
    local p = Event.GetPosition("Player")
    blendRoom(p[1], p[2])
    frameRoom(p[1], p[2])
end

function EventPage1()
    local pos = Event.GetPosition("Player")
    blendRoom(pos[1], pos[2])
    frameRoom(pos[1], pos[2])
end
