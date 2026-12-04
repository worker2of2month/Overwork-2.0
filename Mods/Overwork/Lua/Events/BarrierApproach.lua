local lastLift = 0
local ambience
local threshold
local chamberY
local function smooth(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

local function blendRoom(x, y)
    local inChamber = y >= chamberY - 80
    local near
    if inChamber then
        -- Every part of the north wall emits sound.
        local dx = math.max(790 - x, 0, x - 2540)
        local dy = math.max(0, chamberY + 670 - y)
        near = smooth(1 - math.sqrt(dx * dx + dy * dy) / 1540)
    else
        -- This is the other side of the eastern doorway. Match its level
        -- across the room transition, then attenuate along the original caves.
        local distance = math.sqrt((x - 1212)^2 + (y - 1144)^2)
        near = smooth(1 - 277 / 1540) * smooth(1 - distance / 1140)
    end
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
    threshold.alpha = inChamber and 1 or 0
    if threshold.alpha > 0 then
        threshold.shader.SetFloat("phase", (Time.time % 6.4) * (2 * math.pi / 6.4))
        threshold.shader.SetFloat("eyeOffset", (x - 1520) * 0.065)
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
end

function EventPage1()
    local pos = Event.GetPosition("Player")
    blendRoom(pos[1], pos[2])
    local lift = 48 * smooth((pos[2] - chamberY + 100) / 360)
    if lift ~= lastLift then
        Misc.cameraY = Misc.cameraY + lift - lastLift
        lastLift = lift
    end
end
