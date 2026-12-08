-- Phase 2.5 duet: canopy. Registered in Libraries/PhaseTwoDuets.lua.
-- The second blue-SOUL platformer, built on Flowey's belt: a row of vines
-- with even gaps that carries the heart along over his roots, while the
-- king strikes fixed columns ahead of it on a steady beat (his aim and a
-- gold line mark each column as it locks). Hold back against the belt,
-- hopping back over its gaps, until the blade has risen, then go on; or run
-- ahead of it in time. Flowey changes the belt as it goes (a warning sign
-- over the vine under the heart): it stops, starts, speeds up and turns.
-- 1. The floor belt: slow at first; then Flowey turns it, faster.
-- 2. The king casts: the belt is copied onto the ceiling, a hanging vine over
--    every vine of it, and gravity turns; the floor belt falls away. On the
--    ceiling the same, quicker.
-- 3. After an empty breath the climax: Flowey turns the belt at the moment
--    the king locks a column ahead of it in its new direction, then the king
--    strikes on a tighter beat (Hard: the belt turns once more).
--
-- Wave seconds from the duet's start (real = wave / 0.85), Normal. A strike
-- waits for the one before it to end, so the beat is at most one per 1.45:
--   0.0  the heart drops onto the belt (still); the roots warn, live at 1.3
--   1.0  the belt starts; fixed strikes from 1.6
--   5.6  Flowey turns the belt, faster; strikes from 6.2
--   10.2 the cast: the hanging belt fades in over the floor belt; 11.2 gravity turns
--   11.6 strikes from below; 13.9 the belt speeds up; the last at 14.4
--   15.9 empty breath
--   16.55 climax: the belt turns as a column locks ahead; strikes every 1.1
--   20.0 the end
-- Hard: a faster belt, narrower vines (wider gaps), a shorter warning, a
-- tighter beat, and the belt turns once more in the climax. Easy: slower.
local profiles = {
    {width = 90, speeds = {36, 46, 54, 62}, lead = 0.72, beat = 1.70, climaxBeat = 1.35, turns = 1, length = 19.8},
    {width = 72, speeds = {46, 58, 66, 76}, lead = 0.58, beat = 1.45, climaxBeat = 1.10, turns = 1, length = 20.0},
    {width = 54, speeds = {54, 68, 78, 88}, lead = 0.48, beat = 1.32, climaxBeat = 0.95, turns = 2, length = 20.0}
}
local spacing = 108

local function platformer(a, side, o)
    local cast = 10.2
    local flip = cast + 1.0
    local climax = 16.55
    return function(P)
        local s = P.state
        local W = s.W
        local function carrier()
            local id = s.heart.on
            if type(id) ~= "number" then return end
            for _, p in ipairs(s.platforms) do
                if p.id == id then return p end
            end
        end
        -- The belt: vines `spacing` apart moving together at speed. It is fed
        -- from its upstream end, whichever that is now.
        local belt = {y = -18, hang = false, speed = 0, vines = {}}
        local function alive(p)
            for _, q in ipairs(s.platforms) do
                if q == p then return true end
            end
        end
        local function add(x)
            local p = P.platform{x = x, y = belt.y, w = o.width, hang = belt.hang, speed = belt.speed, fade = 0.4}
            belt.vines[#belt.vines + 1] = p
            return p
        end
        local function feed()
            for i = #belt.vines, 1, -1 do
                if not alive(belt.vines[i]) then table.remove(belt.vines, i) end
            end
            if belt.speed == 0 then return end
            local dir = belt.speed > 0 and 1 or -1
            -- The vine farthest upstream; another goes in behind it while the
            -- gap would show inside the strip.
            local up
            for _, p in ipairs(belt.vines) do
                if not up or p.x * dir < up.x * dir then up = p end
            end
            local x = up and up.x or 0
            while x * dir > -W / 2 - 60 + spacing do
                x = x - dir * spacing
                add(x)
            end
        end
        local function feeder()
            feed()
            P.at(s.clock + 0.1, feeder)
        end
        local function setSpeed(v)
            belt.speed = v
            for _, p in ipairs(belt.vines) do p.speed = v end
        end
        -- The belt changes speed at at (speedOf() gives the new one then);
        -- the sign goes up over the vine under the heart half a second before.
        local function shiftAt(at, speedOf)
            P.at(math.max(0, at - 0.5), function()
                a.cue("flower", 1.0)
                local p = carrier()
                if p then P.flag(p, 0.7) else P.flag({x = s.heart.x, y = belt.y}, 0.7) end
            end)
            P.at(at, function() setSpeed(speedOf()) end)
        end
        -- A strike on the fixed column where the belt will carry the heart as
        -- the blade drives. It waits for the strike before it to end and is
        -- dropped if it could no longer fall before the deadline.
        local function strike(at, deadline)
            P.at(at, function()
                if s.trident.phase ~= "idle" then strike(s.clock + 0.05, deadline); return end
                if deadline - o.lead - 0.5 - s.clock <= 0.1 then return end
                local p = carrier()
                local v = p and p.speed or belt.speed
                local x = s.heart.x + v * (o.lead + 0.15)
                P.strike{lead = o.lead, x = math.max(-W / 2 + 20, math.min(W / 2 - 20, x))}
            end)
        end
        local function strikes(from, to, beat, deadline)
            local t = from
            while t < to do
                strike(t, deadline)
                t = t + beat
            end
        end

        -- 1. The floor belt, filled round the heart, still until 1.0.
        local hx = math.max(-150, math.min(150, s.heart.x))
        for k = -4, 4 do add(hx + k * spacing) end
        P.deadlyFloor(true, 1.3)
        -- It first runs towards the side with more room.
        local dir = hx > 0 and -1 or 1
        shiftAt(1.0, function() return dir * o.speeds[1] end)
        P.at(1.0, feeder)
        strikes(1.6, 5.0, o.beat, 5.6)
        shiftAt(5.6, function() return -dir * o.speeds[2] end)
        strikes(6.2, 9.6, o.beat, cast)

        -- 2. The cast: a hanging vine over every vine of the belt, moving with
        -- it. A hanging vine catches a heart thrown up from below its resting
        -- height, y - 9.5: at 26 that is 16.5, above a heart on the floor
        -- belt (8.5), and clear of the ceiling's roots (from 27).
        P.at(cast, function()
            local floor = belt.vines
            local hanging = {y = 26, hang = true, speed = belt.speed, vines = {}}
            belt = hanging
            for _, p in ipairs(floor) do
                if alive(p) then add(p.x) end
            end
            belt.floor = floor
            P.flip("up", flip - cast)
        end)
        P.at(flip, function()
            -- The floor belt falls away.
            for _, p in ipairs(belt.floor or {}) do p.vy = -60 end
        end)
        strikes(11.6, 14.0, o.beat, climax - 0.65)
        shiftAt(13.9, function() return (belt.speed > 0 and 1 or -1) * o.speeds[3] end)
        strike(14.4, climax - 0.65)

        -- 3. The climax: the belt turns as the king locks a column ahead of
        -- it in its new direction; then strikes on a tighter beat.
        shiftAt(climax, function() return (belt.speed > 0 and -1 or 1) * o.speeds[4] end)
        -- (just after the turn, so the first column is aimed the new way)
        strikes(climax + 0.02, o.length - 0.4, o.climaxBeat, o.length + 0.3)
        if o.turns >= 2 then
            shiftAt(climax + 1.9, function() return (belt.speed > 0 and -1 or 1) * o.speeds[4] end)
        end
    end
end

return function(a, kingFirst, reprise)
    local o = profiles[a.difficulty] or profiles[3]
    local side = kingFirst and 1 or -1
    a.cue(kingFirst and "king" or "flower", 1.2)
    a.bluePlatforms{script = platformer(a, side, o), length = o.length}
    a.wait(0.25)
end
