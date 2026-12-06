local P = require "TiredPatterns"
local tollRing = require "TollRing"
P.arena(214, 146)
local rings, elapsed, nextBeat = {}, 0, 0.1
local beat = 0
local tier = P.tier
local windup = ({0.98, 0.78, 0.73, 0.68, 0.63})[tier]
local speed = ({123, 146, 156, 169, 182})[tier]
local interval = ({1.95, 1.22, 1.16, 1.08, 1.00})[tier]
local rotation = ({0, 0.33, 0.42, 0.51, 0.62})[tier]
local origins = {{-77, -45}, {74, 43}, {-72, 43}, {76, -44}}
local count = ({5, 7, 8, 9, 10})[tier]
local answerDelay = 0.60

local function warn()
    beat = beat + 1
    local x, y = table.unpack(origins[(beat - 1) % #origins + 1])
    local axis = math.atan(-y, -x) + (beat % 2 == 0 and 0.52 or -0.52)
    local side = beat % 2 == 0 and 1 or -1
    rings[#rings + 1] = tollRing(x, y, axis, side * rotation, windup, speed, 242)
    if tier == 5 and beat % 3 == 0 then
        -- A double toll: the opposite corner answers, turning the other way. It waits
        -- long enough for the heart to walk from the first opening to the second.
        local index = (beat - 1) % #origins + 1
        local ox, oy = table.unpack(origins[index % 2 == 1 and index + 1 or index - 1])
        local answer = math.atan(-oy, -ox) - (beat % 2 == 0 and 0.52 or -0.52)
        rings[#rings + 1] = tollRing(ox, oy, answer, -side * rotation, windup + answerDelay, speed, 242)
    end
end

function Update()
    elapsed = elapsed + Time.dt
    if beat < count and elapsed >= nextBeat then
        warn()
        nextBeat = nextBeat + interval
    end
    for i = #rings, 1, -1 do
        if rings[i](Time.dt) then table.remove(rings, i) end
    end
    local since = elapsed - (nextBeat - interval)
    if beat > 0 then
        local raise = P.ease(since / windup) * (1 - P.ease((since - windup) / 0.13))
        local impact = P.ease((since - windup) / 0.10) * (1 - P.ease((since - windup - 0.10) / 0.30))
        P.pose(-9 * raise + 7 * impact, 0, 10 * raise - 7 * impact)
    end
    if beat == count and #rings == 0 then EndWave() end
end

EndingWave, OnHit = P.clear, P.hit
