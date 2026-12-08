-- The medley's last part (Libraries/PhaseTwoMedley.lua): the blue SOUL in
-- the strip of the scythes duet (Libraries/BlueVines.lua, played through
-- a.bluePlatforms with the king's trident pinned, so he casts his strikes).
-- Flowey's roots are already the floor, and his vines grow out of them: on
-- every beat two vines rise from the roots either side of the heart, one low
-- and one high, and the vine the heart rides is dragged back down (a sign
-- flashes over it). The king's trident strikes the column the heart takes
-- off from. The floor turns twice:
--   floor     the pairs stand where they grow
--   ceiling   a canopy grows down for the turn, its gaps plain to see; then
--             hanging pairs, the beats closing in
--   floor     a carpet of vines grows up for the turn back; the pairs now
--             drift apart as they grow, faster beats
-- and it ends on the recall: the trident the king pinned at the start tears
-- up out of the floor through its own column.
--
--   local script, length = require("MedleyClimb")(a, side, kit, hooks)
--   a.bluePlatforms{script = script, length = length, fistCast = true}
--
-- hooks.pinX: the pinned trident's x in the strip; hooks.lock() when the
-- recall locks on its column, hooks.drive() when it tears out.
-- Wave seconds from the strip's start (real = wave / 0.85), Normal:
--   0.7   pairs every 0.95; strikes on the 1st and 3rd     4.5  cast, 5.5 up
--   6.1   hanging pairs 1.2 1.1 1.05 apart; strikes 1st, 3rd  10.35 cast, 11.35 down
--   11.95 drifting pairs 1.05 1.0 0.95 0.9 apart; strikes 1st, 3rd, 4th
--   16.75 the recall locks on the stake's column; 17.65 it tears up; 18.15 the end
local profiles = {
    {floorBeat = 1.10, ceiling = {1.45, 1.35}, drifting = {1.25, 1.15},
     strikes = {{2}, {2}, {2}}, width = 72, rise = 80, sink = 13, drift = 22,
     lead = 0.66, wait = 1.1, cast = 4.6, flipLead = 1.25},
    {floorBeat = 0.95, ceiling = {1.2, 1.1, 1.05}, drifting = {1.05, 1.0, 0.95, 0.9},
     strikes = {{1, 3}, {1, 3}, {1, 3, 4}}, width = 54, rise = 90, sink = 16, drift = 28,
     lead = 0.55, wait = 0.9, cast = 4.5, flipLead = 1.0},
    {floorBeat = 0.85, ceiling = {1.1, 1.0, 0.95}, drifting = {0.95, 0.9, 0.85, 0.8},
     strikes = {{1, 2, 3}, {1, 2, 3, 4}, {1, 2, 3, 4, 5}}, width = 54, rise = 100, sink = 19, drift = 34,
     lead = 0.48, wait = 0.7, cast = 4.4, flipLead = 0.95}
}
-- Vine heights: low and high over the floor; near and far under the
-- ceiling; the carpet for the turn back. A vine grows out of the roots from
-- just beyond the edge.
local low, high, near, far, carpet, root = -22, 0, 22, -2, -24, 46
local recallLead = 0.9

return function(a, side, kit, hooks)
    local o = profiles[a.difficulty] or profiles[3]
    local lead = kit.lead(o.lead)
    local sink = kit.speed(o.sink)
    local reach = 232 - o.width / 2 - 4
    -- The score: beat times by section, the casts and the recall.
    local sections, t = {}, 0.7
    local floorBeats = {}
    while t <= o.cast - 0.55 do floorBeats[#floorBeats + 1] = t; t = t + o.floorBeat end
    sections[1] = {beats = floorBeats, hang = false, castAt = o.cast, to = "up"}
    local function follow(from, gaps, hang, to, castGap)
        local beats = {from}
        for i, gap in ipairs(gaps) do beats[i + 1] = beats[i] + gap end
        return {beats = beats, hang = hang, castAt = beats[#beats] + castGap, to = to}
    end
    sections[2] = follow(o.cast + o.flipLead + 0.6, o.ceiling, true, "down", 0.9)
    sections[3] = follow(sections[2].castAt + o.flipLead + 0.6, o.drifting, false, nil, 0.8)
    sections[3].drift = true
    local recallAt = sections[3].castAt
    local length = recallAt + recallLead + 0.5

    return function(P)
        local s = P.state
        local born = {}
        local function carrier()
            local id = s.heart.on
            if type(id) ~= "number" then return end
            for _, p in ipairs(s.platforms) do
                if p.id == id then return p end
            end
        end
        -- A vine grows out of the roots of the present floor (or ceiling, for
        -- a hanging one) to height y; with drift it then drifts sideways.
        local function grow(x, y, hang, w, drift)
            local from = hang and root or -root
            local p = P.platform{x = x, y = from, w = w or o.width, hang = hang,
                                 vy = (y > from and 1 or -1) * o.rise}
            born[p] = s.clock
            P.at(s.clock + math.abs(y - from) / o.rise, function()
                p.vy, p.y = 0, y
                if drift then p.speed = drift end
            end)
            return p
        end
        -- Flowey drags a vine back into the roots it came from.
        local function sinkVine(p, warn)
            p.vy = (p.hang and 1 or -1) * sink
            born[p] = nil
            -- The sign rides the vine down (the beat sounds the warning).
            if warn then P.flag(p, 0.45, true) end
        end
        -- One beat: the vine under the heart sinks, older vines too, and a
        -- pair rises either side of it, the low (or near) one on the side
        -- that alternates beat by beat. Drifting pairs move apart.
        local count = 0
        local function beat(hang, drifting)
            count = count + 1
            local under = carrier()
            if under then sinkVine(under, true) end
            for p, at in pairs(born) do
                if p ~= under and s.clock - at > 1.6 then sinkVine(p) end
            end
            local hx = s.heart.x
            local xs = {hx - 66, hx + 66}
            if xs[1] < -reach then xs = {hx + 66, hx + 132} elseif xs[2] > reach then xs = {hx - 66, hx - 132} end
            local odd = count % 2 == 1
            for i, x in ipairs(xs) do
                local first = (i == 1) == odd
                local y = hang and (first and near or far) or (first and low or high)
                x = math.max(-reach, math.min(reach, x))
                grow(x, y, hang, nil, drifting and (x > hx and 1 or -1) * kit.speed(o.drift) or nil)
            end
            Audio.PlaySound("Warning", 0.30)
        end
        -- A strike waits for the one before it to end, and is armed only if
        -- it is over before the deadline even when it waits for the takeoff
        -- as long as it may.
        local function strike(at, deadline)
            P.at(at, function()
                if s.trident.phase ~= "idle" then strike(s.clock + 0.05, deadline); return end
                local wait = math.min(o.wait, deadline - s.clock - lead - 0.65)
                if wait >= 0.3 then P.strike{lead = lead, wait = wait} end
            end)
        end

        born[P.platform{x = s.heart.x, y = low, w = 90}] = 0
        P.deadlyFloor(true, 0)
        for n, section in ipairs(sections) do
            local strikes = {}
            for _, k in ipairs(o.strikes[n]) do strikes[k] = true end
            for k, at in ipairs(section.beats) do
                P.at(at, function() beat(section.hang, section.drift) end)
                if strikes[k] then strike(at, section.to and section.castAt or recallAt) end
            end
            if section.to then
                -- The cast: the vines for the turn grow first, every 80 px, as
                -- the new floor glows and grows its roots.
                P.at(section.castAt, function()
                    local up = section.to == "up"
                    for x = -200, 200, 80 do grow(x, up and near or carpet, up, 54) end
                    P.flip(section.to, o.flipLead)
                end)
            end
        end
        -- The recall: the trident locks on the column it was pinned in and
        -- tears up out of the floor through the strip (a strike drives from
        -- the ceiling while the floor is the bottom; this one comes from
        -- where it was pinned).
        P.at(recallAt, function()
            P.strike{x = hooks.pinX, lead = recallLead, wait = 0}
            s.trident.sign = -1
            kit.sign(hooks.pinX, -10, recallLead)
            if hooks.lock then hooks.lock() end
        end)
        P.at(recallAt + recallLead, function()
            if hooks.drive then hooks.drive() end
        end)
    end, length
end
