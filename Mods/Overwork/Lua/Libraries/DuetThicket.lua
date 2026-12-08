-- Phase 2.5 duet: thicket. Registered in Libraries/PhaseTwoDuets.lua.
-- Duet 8 of 16; Flowey is struck, so the king leads (kingFirst true). The
-- other target plays the same duet mirrored.
--
-- Signature: Flowey's thicket grows round the heart - lashing vines, rings
-- of seeds closing - and the king answers with fire through it, until a
-- pale vine of Flowey's turns round the whole box like a clock hand.
--   1. Red, calmly: the king's fire columns rise beside the heart; Flowey's
--      vines lash across the box from one wall, then from the other; then
--      a ring of seeds closes on the heart with one way out.
--   2. Green: a storm on the shield (a rehearsal for the last defense's).
--      Flowey's stems and the king's yellow tridents land about half a
--      second apart, from side after side; turn the shield to each.
--   3. Cyan: a ring of pale seeds closes on the heart as the king's fire
--      rises under it: dash out through the ring. A pale vine lashes across
--      the whole box: dash through it as it passes. Pause, then the climax:
--      the pale vine turns round the box from its middle, and each time it
--      comes round to the heart the king's fire rises there, in one
--      warning: dash through the vine and out of the fire.
-- Wave seconds; tempo 0.85 makes the duet about 23 real seconds on Normal.
return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local A = require("DuetAKit")(kit, a)
    local d = a.difficulty
    local function pick(t) return t[d] or t[2] end
    local wait = a.wait
    local s = kingFirst and 1 or -1
    local pi, clamp = math.pi, kit.clamp
    local hw, hh = kit.half()
    local lx = kit.limits()

    -- 1. The thicket grows. The king opens with columns beside the heart.
    a.cue("king", 1.6)
    local hx = kit.heart()
    local cols = {}
    for _, x in ipairs({hx - 46, hx + 46}) do if math.abs(x) <= lx then cols[#cols + 1] = x end end
    kit.columns{xs = cols, lead = 1.0, hold = 0.5}
    wait(0.75)
    -- Flowey's vines lash across the box from one wall, then the other: keep
    -- beyond their reach.
    local reach = pick{112, 120, 128}
    local function lash(side, lead)
        a.cue("flower", lead + 0.6)
        return kit.vineWhip{x = side * (hw + 4), y = 0, length = reach, lead = lead, time = 0.62, hold = 0.12,
                            from = side > 0 and pi / 2 + 0.12 or pi / 2 - 0.12,
                            to = side > 0 and 3 * pi / 2 - 0.12 or -pi / 2 + 0.12}
    end
    local firstSide = kit.heart() > 0 and -1 or 1
    local _, whip = lash(firstSide, 1.0)
    wait(whip - 0.55)
    _, whip = lash(-firstSide, 0.95)
    wait(whip - 0.3)
    -- A ring of seeds closes on the heart, with one way out.
    a.cue("flower", 2.0)
    local _, ringDone = kit.seedRing{width = pick{1.05, 0.9, 0.8}, lead = 0.9, time = pick{1.35, 1.25, 1.15}}
    wait(ringDone + 0.05)

    -- 2. Green: the shield storm. The small box is quiet for a moment, then
    -- a strike lands about every half second, Flowey's stems and the king's
    -- yellow tridents in turn (a trident strikes from the side opposite the
    -- one it appears on).
    local storms = {
        {{1, 1.2}, {-2, 1.9}, {3, 2.6}, {-4, 3.3}, {2, 4.0}},
        {{1, 1.1}, {-2, 1.65}, {3, 2.2}, {-4, 2.75}, {2, 3.3}, {-1, 3.85}, {4, 4.4}},
        {{1, 1.1}, {-2, 1.58}, {3, 2.06}, {-4, 2.54}, {2, 3.02}, {-1, 3.5}, {4, 3.98}, {-3, 4.46}}
    }
    a.soulA.shieldStorm(kingFirst, storms[d], 0.45, pick{1, 2, 3})

    -- 3. Cyan. The box is home and empty; the first hazard comes over a
    -- second later.
    a.take("cyan")
    wait(0.3)
    -- Pale seeds close on the heart as the king's fire rises under it.
    a.cue("flower", 2.2)
    local fx, fy = kit.aim(14)
    local ringLead, close = kit.lead(pick{1.05, 0.95, 0.9}), pick{1.3, 1.2, 1.1}
    local _, closed, spec = A.quiet(kit.seedRing, {x = fx, y = fy, width = 0.2, lead = ringLead, time = close})
    for _, o in ipairs(spec.pieces) do a.soulA.ghost(o) end
    kit.after(ringLead + close - 1.05, function() a.cue("king", 1.3) end)
    local _, fire = kit.columns{xs = {fx}, lead = ringLead + close - 0.15, hold = 0.45}
    wait(math.max(closed, fire) - 0.2)
    -- A pale vine lashes from the floor across the whole box: dash through
    -- it as it passes (its tip's path is dotted while it warns).
    a.cue("flower", 1.8)
    local length = 206
    local from, to = pi - 0.08, 0.08
    if s < 0 then from, to = to, from end
    local sweep = pick{0.95, 0.85, 0.78}
    local path = {}
    for k = 0, 14 do
        local angle = from + (to - from) * k / 14
        path[#path + 1] = {kit.clamp(150 * math.cos(angle), -hw + 4, hw - 4), -hh - 4 + kit.clamp(150 * math.sin(angle), 0, 2 * hh - 4)}
    end
    local _, lashed = A.vine{x = 0, y = -hh - 4, length = length, lead = 1.0, life = sweep + 0.12, ghost = true, path = path,
                             angle = function(t) return from + (to - from) * kit.ease(t / sweep) end}
    wait(lashed + 0.05)
    -- The pause: the box is empty.
    wait(0.62)

    -- The climax: the pale vine turns round the box from its middle. Each
    -- time it is about to reach the heart, the king's fire rises there.
    local period = kit.lead(pick{2.0, 1.75, 1.5})
    -- It first reaches the heart half a turn in; Normal and Hard come round twice.
    local turns = pick{1.0, 1.75, 1.75}
    local x, y = kit.heart()
    local turning = {x = 0, y = 0, lead = 1.0, omega = s * 2 * pi / period, start = math.atan(y, x) + pi}
    local life = turns * period
    a.cue("duet", 2.4)
    local dots = {}
    for k = 0, 23 do
        local angle = 2 * pi * k / 24
        dots[#dots + 1] = {kit.clamp(60 * math.cos(angle), -hw + 4, hw - 4), kit.clamp(60 * math.sin(angle), -hh + 4, hh - 4)}
    end
    local _, spun = A.vine{x = 0, y = 0, length = 160, lead = turning.lead, life = life, ghost = true, path = dots,
                           angle = function(t) return turning.start + turning.omega * t end}
    -- The fire under each pass, cast while the vine is still well away.
    local clock = 0
    while true do
        x, y = kit.heart()
        local pass = A.spin(turning, x, y, clock)
        if clock + pass > turning.lead + life - 0.05 then break end
        if pass >= 0.75 then
            a.cue("king", 1.2)
            kit.columns{xs = {clamp(x, -lx, lx)}, lead = pass - 0.05, hold = 0.4}
        end
        local step = math.max(pass, 0) + 0.35
        wait(step)
        clock = clock + step
    end
    wait(math.max(0, spun - clock) + 0.1)
end
