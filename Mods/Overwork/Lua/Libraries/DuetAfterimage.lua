-- Phase 2.5 duet: afterimage. Registered in Libraries/PhaseTwoDuets.lua.
-- Duet 1 of 16; the king is struck, so Flowey leads (kingFirst false). The
-- other target plays the same duet mirrored.
--
-- Signature: Flowey leaves a pale afterimage where the heart is and the box
-- slides out from under it. The afterimage stays on the screen, so it ends
-- up somewhere else in the box, and there it turns into the hazard.
--   1. Red, gently: one afterimage opens into a ring of seeds (Flowey); a
--      second, left as the box slides home, rings out in fire (the king); a
--      third, left as the box slides out again, gets the king's trident down
--      its row and opens into a thorn knot.
--   2. Orange: every afterimage the sliding heart leaves turns into a thorn
--      knot a second later, so the knots chase it while the box slides
--      across, the king's columns erupt on its line and the box slides home
--      under the king's fire wave.
--   3. Cyan: a pale front of Flowey's sweeps in as the king's fire rises on
--      the heart's afterimage. Pause, then the climax: twice the afterimage
--      bursts into Flowey's pale seeds as the king's fire rises under it,
--      each time in one warning. The dash is the way out.
-- Wave seconds; tempo 0.85 makes the duet about 24 real seconds on Normal.
return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local A = require("DuetAKit")(kit, a)
    local d = a.difficulty
    local function pick(t) return t[d] or t[2] end
    local wait = a.wait
    local s = kingFirst and -1 or 1
    local pi, clamp = math.pi, kit.clamp

    -- 1. The afterimage, gently.
    a.cue("flower", 2.4)
    local hx, hy = kit.heart()
    local first = A.ghost(hx, hy, 1.6)
    local away = hx > 8 and 1 or (hx < -8 and -1 or s)
    kit.slide{dx = away * 64, lead = 0.45, time = 0.5}
    wait(0.97)
    local gx, gy = A.where(first)
    local px, py = kit.heart()
    -- One seed flies straight at the heart: standing still is not enough.
    A.burst{x = gx, y = gy, n = pick{8, 10, 12}, speed = pick{68, 78, 88}, reach = 135,
            aim = math.atan(py - gy, px - gx), lead = 0.62}
    wait(0.75)
    -- The king's afterimage: left as the box slides home, it rings out in fire.
    a.cue("king", 2.6)
    hx, hy = kit.heart()
    local second = A.ghost(hx, hy, 1.9)
    kit.slide{dx = 0, lead = 0.5, time = 0.55}
    wait(1.07)
    gx, gy = kit.inside(A.where(second))
    px, py = kit.heart()
    local ringLive, ringDone = kit.fireRing{x = gx, y = gy, from = 16, to = 118, speed = pick{100, 110, 120},
                                            gap = 0.85, at = math.atan(py - gy, px - gx) + s * 0.95, lead = 0.8}
    -- A third afterimage as the box slides out the other way (the ring
    -- slides with the box): the king's trident runs down its row and the
    -- afterimage turns into a thorn knot.
    wait(ringLive + 0.1)
    a.cue("duet", 2.4)
    hx, hy = kit.heart()
    local third = A.ghost(hx, hy, 2.0)
    kit.slide{dx = -away * 64, lead = 0.5, time = 0.55}
    wait(1.08)
    gx, gy = A.where(third)
    local thrustLead = pick{1.05, 0.95, 0.9}
    local from = gx > 0 and -1 or 1
    A.thrustSign(gy, false, from, thrustLead)
    local _, thrustDone = kit.thrust{at = gy, vertical = false, dir = from, width = 22, lead = thrustLead}
    A.knot{x = gx, y = gy, delay = 0.6, life = 0.5}
    wait(math.max(thrustDone, ringDone - ringLive - 0.1 - 1.08) + 0.05)

    -- 2. Orange: the trail. Each afterimage the sliding heart leaves turns
    -- into a thorn knot a second later, so the knots chase the heart while
    -- the box slides out from under the trail; the first is live about 1.6
    -- real seconds after the switch, with the box empty until then.
    a.take("orange")
    a.cue("flower", 3.0)
    wait(0.3)
    local count, step = pick{9, 11, 14}, pick{0.36, 0.30, 0.25}
    local fuse = 1.05
    for k = 0, count - 1 do
        kit.after(k * step, function()
            local x, y = kit.heart()
            local ghost = A.ghost(x, y, fuse)
            -- The knot warns where its afterimage lies, then stays put in the box.
            kit.after(fuse - 0.4, function()
                local kx, ky = A.where(ghost)
                A.knot{x = kx, y = ky, delay = 0.4, life = 0.45}
            end)
        end)
    end
    local laid = (count - 1) * step
    -- The box slides right across, from one side to the other, under the trail.
    wait(0.15)
    kit.slide{dx = away * 56, lead = 0.6, time = 0.75}
    wait(1.45)
    -- The king's columns on the heart's line.
    a.cue("king", 1.8)
    hx = kit.heart()
    local vx = a.soulA and a.soulA.slide() or 0
    local ahead = vx >= 0 and 1 or -1
    local xs = ({{hx}, {hx, hx + ahead * 70}, {hx - ahead * 70, hx, hx + ahead * 70}})[d]
    local lx = kit.limits()
    local kept = {}
    for _, x in ipairs(xs) do if math.abs(x) <= lx then kept[#kept + 1] = x end end
    kit.columns{xs = kept, lead = pick{1.0, 0.9, 0.85}, hold = 0.5}
    -- Then the box slides home under the king's fire wave along the floor
    -- (or the ceiling, whichever is farther from the heart).
    wait(0.4)
    kit.slide{dx = 0, lead = 0.6, time = 0.6}
    a.cue("king", 2.4)
    local high = select(2, kit.heart()) > 0
    local _, waveDone = kit.groundWave{dir = -away, side = high and "bottom" or "top", height = pick{40, 44, 50},
                                       speed = pick{165, 180, 195}, lead = 0.95}
    local elapsed = 0.15 + 1.45 + 0.4
    wait(math.max(waveDone, laid + fuse + 0.45 - elapsed) + 0.05)

    -- 3. Cyan. The afterimage's front, a pause, then the climax.
    a.take("cyan")
    wait(0.6)
    local lead = kit.lead(pick{1.18, 1.06, 1.0})
    local across = (2 * 138 + 13) / 1.30
    a.cue("duet", 2.2)
    local x, y = kit.heart()
    -- The front comes from the side nearer the heart.
    local dir = x > 0 and -1 or (x < 0 and 1 or s)
    local reach = lead + (x + dir * 135) * dir / across
    A.ghost(x, y, reach + 0.1)
    A.frontSign(dir, false, lead)
    a.dashFront(dir, false, lead)
    kit.columns{xs = {x}, lead = math.max(lead, reach - 0.06), hold = 0.42}
    -- The front leaves the box; then the box is empty for the pause.
    wait(lead + 1.30 + 0.05)
    wait(0.62)
    -- The climax: two bursts, each with the king's fire under it.
    local last
    for b = 1, 2 do
        a.cue("duet", 2.0)
        x, y = kit.heart()
        local burstLead = kit.lead(pick{1.12, 1.0, 0.94})
        A.ghost(x, y, burstLead)
        local _, done = A.burst{x = x, y = y, n = 10, speed = kit.speed(pick{72, 82, 92}), reach = 112,
                                aim = math.atan(y, x) + pi / 10, lead = burstLead, ghost = true}
        kit.columns{xs = {clamp(x, -120, 120)}, lead = burstLead, hold = 0.45}
        last = done
        if b == 1 then wait(burstLead + pick{0.66, 0.56, 0.46}) end
    end
    wait(last + 0.05)
end
