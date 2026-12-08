-- Phase 2.5 duet: switchback. Registered in Libraries/PhaseTwoDuets.lua.
-- Duet 4 of 16; Flowey is struck, so the king leads (kingFirst true). The
-- other target plays the same duet mirrored.
--
-- Signature: the king's coloured swings over the red heart alternate with
-- the SOULs, so the player learns that a swing is an order and a SOUL is
-- what the heart has become: an orange swing says keep moving, the orange
-- SOUL cannot stop; a cyan swing says stand still, the cyan SOUL dashes.
--   1. Red: the king's orange swing while Flowey's seeds close in on the
--      heart's spot: keep moving and leave through the opening; a second
--      orange swing while Flowey's vine lashes across the box and back.
--   2. Orange: two of Flowey's hedges, the first gap high and the second
--      low (the switchback), then the king's fire wave runs along the side
--      the heart came down to, so it has to climb back, while his brands
--      chase the slide and his columns rise on its line.
--   3. Red: the king's cyan swing while Flowey's hedge sweeps through with
--      its gap on the heart: stand still and let it pass.
--   4. Cyan: each of Flowey's pale fronts comes with the king's lance close
--      behind it down the heart's row or column, both reaching the heart at
--      once. Dash through the front and out of the lane: a straight dash
--      stays in the lance's way. One beat, a pause, then the climax: two
--      more (three on Hard), one across the box and one along it.
-- Wave seconds; tempo 0.85 makes the duet about 24 real seconds on Normal.
return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local A = require("DuetAKit")(kit, a)
    local d = a.difficulty
    local function pick(t) return t[d] or t[2] end
    local wait = a.wait
    local s = kingFirst and 1 or -1
    local clamp = kit.clamp
    -- Flowey's hedge in the cyan swing comes from the side nearer the heart.
    local function nearSide(x) return x > 0 and -1 or 1 end
    local swingSpeed, swingGap = pick{170, 190, 205}, pick{30, 26, 22}

    -- 1. Red: the orange swing. Keep moving; Flowey's seeds close in on
    -- the heart's spot with one way out.
    local swingLead = pick{1.1, 1.0, 0.95}
    local hold = pick{0.5, 0.6, 0.8}
    local hx, hy = kit.heart()
    A.swing("move", swingLead, hold)
    a.cue("flower", 2.0)
    local _, ringDone = A.quiet(kit.seedRing, {lead = 0.9, time = pick{1.35, 1.25, 1.12}, width = pick{1.1, 0.95, 0.85}})
    wait(math.max(ringDone, swingLead + hold) + 0.05)
    -- The second orange swing: Flowey's vine lashes across the box and back.
    -- Keep moving beyond its reach or outside its arc.
    A.swing("move", swingLead, hold)
    a.cue("flower", 2.0)
    local _, whipDone = A.quiet(kit.vineWhip, {length = pick{88, 96, 104}, lead = swingLead, time = 0.6,
                                               hold = 0.12, back = true})
    wait(math.max(whipDone, swingLead + hold) + 0.05)

    -- 2. Orange: the switchback, then the fire wave. The box is empty at the
    -- switch and the first hedge sets off a second later.
    a.take("orange")
    wait(0.15)
    a.cue("flower", 2.0)
    local spacing = pick{0.74, 0.66, 0.62}
    local high = select(2, kit.heart()) < 0
    local offset, rowGap, rowSpeed = pick{50, 46, 40}, pick{34, 30, 24}, pick{150, 170, 185}
    local wallSide = s > 0 and "left" or "right"
    for k = 1, 2 do
        local up = (k == 1) == high
        A.hedgeWall{from = wallSide, gap = up and offset or -offset, halfGap = rowGap, speed = rowSpeed,
                    lead = 1.0 + (k - 1) * spacing}
    end
    -- The second gap is on the side the heart was not: the fire runs along
    -- that rim, so the heart climbs back the way it came.
    local secondHigh = not high
    local waveAt = 1.0 + spacing - 0.06
    wait(waveAt)
    a.cue("king", 2.4)
    local _, waveDone = kit.groundWave{dir = s, side = secondHigh and "top" or "bottom", height = 46,
                                       speed = pick{152, 160, 175}, lead = 0.9}
    -- The brands chase the slide once the second hedge has passed.
    wait(0.8)
    local brands, brandGap, brandLead = pick{2, 2, 3}, pick{0.48, 0.41, 0.35}, pick{0.74, 0.62, 0.52}
    a.brands(brands)
    -- The king's columns rise on the heart's line as the wave burns out.
    local columnsAt = math.max(0, waveDone - 0.8 - ((brands - 1) * brandGap + brandLead + 0.30) - 0.9)
    wait(columnsAt)
    a.cue("king", 1.6)
    hx = kit.heart()
    local vx = a.soulA.slide()
    local ahead = vx >= 0 and 1 or -1
    local cols = d >= 2 and {hx, hx + ahead * 66} or {hx}
    local lx = kit.limits()
    local kept = {}
    for _, x in ipairs(cols) do if math.abs(x) <= lx then kept[#kept + 1] = x end end
    local _, columnsDone = kit.columns{xs = kept, lead = 0.9, hold = 0.5}
    wait(columnsDone + 0.05)

    -- 3. Red: the cyan swing. Stand still; the hedge's gap is on the heart.
    -- The box stays empty for over a second after the orange goes.
    a.soulA.release()
    local pause = 0.6
    wait(pause)
    hx, hy = kit.heart()
    local dir = nearSide(hx)
    local travel = (hx + dir * (kit.half() - 6)) * dir / swingSpeed
    local lead3 = swingLead
    local delay = lead3 + hold * 0.45 - travel
    if pause + delay < 1.02 then
        lead3 = lead3 + (1.02 - pause - delay)
        delay = 1.02 - pause
    end
    A.swing("still", lead3, hold)
    a.cue("flower", 2.0)
    local from = dir > 0 and "left" or "right"
    local _, partDone = A.hedgeWall{from = from, gap = hy, halfGap = swingGap, speed = swingSpeed, lead = delay}
    wait(math.max(partDone, lead3 + hold) + 0.05)

    -- 4. Cyan, the climax: a pale front and a lance reach the heart together.
    a.take("cyan")
    wait(0.6)
    -- The climax hardens with the duet's place in the fight (DuetKit's tier).
    local lead = kit.lead(pick{1.12, 1.0, 0.95})
    local across, along = (2 * 138 + 13) / 1.30, (2 * 72 + 13) / 1.10
    -- Each front comes from the side nearer the heart, so the next one
    -- always reaches it well after the dash has cooled down.
    local function acrossBeat()
        a.cue("duet", 2.2)
        local x, y = kit.heart()
        local dir = x > 0 and -1 or (x < 0 and 1 or s)
        local reach = lead + (x + dir * 135) * dir / across
        a.dashFront(dir, false, lead)
        -- The lance follows the front in from the same side and catches it up
        -- at the heart.
        local travel = (x + dir * 160) * dir / 300
        local thrustLead = math.max(0.8, reach - travel)
        A.frontSign(dir, false, lead)
        kit.thrust{at = y, vertical = false, dir = dir, width = 20, lead = thrustLead}
        return lead + 1.30
    end
    local function alongBeat()
        a.cue("duet", 2.2)
        local x, y = kit.heart()
        local up = y > 0 and -1 or 1
        local reach = lead + (y + up * 69) * up / along
        a.dashFront(up, true, lead)
        local travel = (y + up * 94) * up / 300
        A.frontSign(up, true, lead)
        kit.thrust{at = x, vertical = true, dir = up, width = 20, lead = math.max(0.8, reach - travel)}
        return lead + 1.10
    end
    -- One beat, then the box is empty for the pause.
    wait(acrossBeat() + 0.05)
    wait(0.62)
    -- The climax: along the box, then across it (Hard: along again).
    local last = alongBeat()
    wait(lead + pick{0.42, 0.36, 0.30})
    last = acrossBeat()
    if d >= 3 then
        wait(lead + 0.30)
        last = alongBeat()
    end
    wait(last + 0.14)
end
