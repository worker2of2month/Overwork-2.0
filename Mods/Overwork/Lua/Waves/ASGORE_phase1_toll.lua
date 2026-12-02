local P = require "TiredPatterns"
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

local function warn()
    beat = beat + 1
    local x, y = table.unpack(origins[(beat - 1) % #origins + 1])
    local axis = math.atan(-y, -x) + (beat % 2 == 0 and 0.52 or -0.52)
    local segments = {}
    local divisions = 74
    -- Both ends of the escape sector keep their gold colour after the bell strikes.
    for i = 5, divisions - 5 do
        local angle = axis + i * 2 * math.pi / divisions
        local edge = i == 5 or i == divisions - 5
        local p = P.piece("a_torielflameL0", x, y)
        p.sprite.SetAnimation({"a_torielflameL0", "a_torielflameR1", "a_torielflameR0", "a_torielflameL1"}, 0.09 + i % 3 * 0.012)
        p.sprite.rotation = math.deg(angle) - 90
        p.sprite.color = edge and P.gold or P.white
        p.ppcollision = true
        local core
        if i % 3 == 0 or edge then
            core = P.detail(p, P.fireFrames[1])
            core.SetAnimation(P.fireFrames, 0.075)
            core.color = edge and P.gold or P.white
        end
        segments[#segments + 1] = {p = p, core = core, angle = angle, edge = edge, index = i}
    end
    rings[#rings + 1] = {x = x, y = y, age = 0, parts = segments, spin = beat % 2 == 0 and 1 or -1}
    Audio.PlaySound("Warning", 0.5)
end

function Update()
    elapsed = elapsed + Time.dt
    if beat < count and elapsed >= nextBeat then
        warn()
        nextBeat = nextBeat + interval
    end
    for i = #rings, 1, -1 do
        local ring = rings[i]
        local prev = ring.age
        ring.age = prev + Time.dt
        local hot = ring.age >= windup
        if hot and prev < windup then
            Audio.PlaySound("hammerhit")
            Misc.ShakeScreen(4, 2, false)
        end
        local r = 18 + math.max(0, ring.age - windup) * speed
        if r > 242 then
            for _, s in ipairs(ring.parts) do s.p.Remove() end
            table.remove(rings, i)
        else
            local stride = r < 32 and 3 or (r < 75 and 2 or 1)
            -- On repeat, alternate the direction of the turn. The gold tips turn with the gap.
            local twist = ring.spin * rotation * P.ease(ring.age / (windup + 1.15))
            for _, s in ipairs(ring.parts) do
                local angle = s.angle + twist
                s.p.MoveTo(ring.x + math.cos(angle) * r, ring.y + math.sin(angle) * r)
                s.p.sprite.rotation = math.deg(angle) - 90
                local size = math.min(0.55, 0.16 + r * 0.0019) * (s.edge and 1.15 or 1)
                s.p.sprite.Scale(size, size)
                local visible = s.edge or s.index % stride == 0
                s.p.sprite.alpha = visible and (hot and 1 or 0.55 + 0.4 * P.ease(ring.age / windup)) or 0
                s.p.SetVar("type", visible and hot and "stream" or false)
                if s.core then
                    local scale = size * (s.edge and 1.05 or 1.12)
                    s.core.Scale(scale, scale)
                    local lag = s.edge and 0 or math.min(13, (r - 18) * 0.16)
                    s.core.MoveTo(0, -size * 8 - lag)
                    s.core.alpha = visible and s.p.sprite.alpha * (s.edge and 1 or 0.68) or 0
                end
            end
        end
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
