-- Phase 2.5 duet: weave (12th; Flowey is struck, so the king leads).
-- Shape: a closing system. The space tightens phrase by phrase: the king's
-- furrows, Flowey's ring of seeds and the king's wall with one opening on
-- the red heart; then Flowey's loose ghost threads, which the cyan heart
-- dashes through while the king's fire columns pin it in place; then the
-- threads pull taut into purple rails. Flowey's gates run down the threads
-- and the king's fire walls cross them with one opening each, first from
-- one side, then from the other with his columns rising across them. In
-- the climax, inside one warning, the king burns the two outer threads,
-- Flowey's gate runs down the last three and the king's wall follows it in:
-- be on the gate's thread, then hop to the wall's. Gates, walls and ghost
-- threads show the warning sign where they will come in.
-- Registered in Libraries/PhaseTwoDuets.lua; a.soulC is in
-- PhaseTwoSoulBeats.lua (batch C).

-- The box stays empty this long before every change of colour.
local settle = 0.15

return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local tells = require("DuetCStems")(kit)
    local d = a.difficulty
    local side = kingFirst and 1 or -1
    local C = a.soulC
    -- Flowey's gates, the cyan fronts and the king's walls come in from a
    -- wall fast: each shows the warning sign where it will enter (the fronts
    -- and the walls place their own, on the wall beside the opening).
    local function gate(dir, opens, lead)
        return tells.gate(C, dir, opens, lead)
    end
    local function front(direction, lead)
        return a.dashFront(direction, true, lead)
    end
    local function wall(from, gap, speed, lead)
        return kit.wall{from = from, gap = gap, speed = speed, lead = lead}
    end

    -- Opening, red heart. The king carves three furrows across the box and
    -- fires them; Flowey's seeds close in from the walls with one way out;
    -- the king's wall of fire crosses with one opening.
    local function furrows()
        a.cue("king", 2.2)
        return kit.furrows{vertical = false, count = 3, spacing = 40, lead = 1.0, travel = 0.55, hold = 0.45}
    end
    local function seeds()
        a.cue("flower", 2.4)
        return kit.seedRing{time = 1.15, lead = 0.9}
    end
    local first, second = furrows, seeds
    if not kingFirst then first, second = seeds, furrows end
    local _, done1 = first()
    a.wait(0.75)
    local _, done2 = second()
    local wallAt = math.max(done1 - 0.75, done2) - 0.90
    a.wait(wallAt)
    a.cue("king", 2.0)
    local hy = select(2, kit.heart())
    local _, wallDone = wall(side > 0 and "left" or "right", hy + (hy > 0 and -36 or 36), 150, 0.90)
    a.wait(wallDone + settle)

    -- Cyan: Flowey's loose threads sweep the box as ghost walls. The king's
    -- columns fence the heart in, so it stands and dashes through each.
    a.take("cyan")
    a.cue("duet", 2.6)
    local hw = kit.half()
    local hx = kit.clamp(Player.x, -hw + 50, hw - 50)
    local threads = d == 3 and 4 or (d == 2 and 3 or 2)
    local _, colDone = kit.columns{xs = {hx - 38, hx + 38}, lead = 0.95,
                                   hold = 1.45 + (threads - 2) * (d == 3 and 0.72 or 0.80)}
    local cyanEnd = math.max(colDone, front(-1, 0.95))
    for i = 2, threads do
        local step = i == 2 and 0.85 or (d == 3 and 0.72 or 0.80)
        a.wait(step)
        a.cue("flower", 1.8)
        cyanEnd = math.max(cyanEnd - step, front(i % 2 == 0 and 1 or -1, 0.88))
    end
    a.wait(cyanEnd + settle)

    -- Purple: the threads pull taut. Lanes count from the bottom thread.
    C.threads(5)
    local function lane() return C.rail() end
    local function middleward(r, by)
        if r <= 3 then return math.min(5, r + by) end
        return math.max(1, r - by)
    end
    -- Flowey's gate leaves one thread open, the neighbour towards the middle.
    a.cue("flower", 2.0)
    local home = lane()
    local open = middleward(home, 1)
    if home == 3 then open = 3 + side end
    local opens = {[open] = true}
    if d == 1 then opens[middleward(open, 1)] = true end
    local gateEnd = gate(side, opens, 0.95)
    a.wait(0.90)
    a.cue("king", 2.2)
    -- The king's wall crosses from the other side, open on the thread the
    -- heart came from (Hard: two threads past the gate's).
    local gapLane = d == 3 and (open <= 3 and open + 2 or open - 2) or home
    local _, wallEnd = wall(side > 0 and "right" or "left", C.railY(gapLane), d == 3 and 160 or 140, 0.90)
    local last = math.max(gateEnd - 0.90, wallEnd)
    if d >= 2 then
        -- A second gate behind the wall, back on the first thread.
        a.wait(0.75)
        a.cue("flower", 1.6)
        last = math.max(last - 0.75, gate(side, {[open] = true}, 0.90))
    end
    a.wait(last)
    -- Then the other way: Flowey's gate from the far side while the king's
    -- columns erupt across the threads where the heart stands.
    a.cue("duet", 2.2)
    local open2 = lane() == 3 and 3 + side or 3
    local colXs = {kit.clamp(Player.x, -hw + 20, hw - 20)}
    local _, cols = kit.columns{xs = colXs, lead = 0.95, hold = 0.70}
    local turn = math.max(cols, gate(-side, {[open2] = true, [d == 1 and middleward(open2, 1) or open2] = true}, 1.05))
    -- The king's wall follows the gate in, open on the thread next to it.
    a.wait(turn - 1.40)
    a.cue("king", 2.0)
    local _, back = wall(side > 0 and "left" or "right", C.railY(middleward(open2, 1)), d == 3 and 160 or 140, 0.90)
    a.wait(back)

    -- The pause, then the climax: the outer threads burn, and the gate and
    -- the wall run down the three left, one behind the other.
    a.wait(0.60)
    a.cue("duet", 3.2)
    local A = lane() <= 3 and 2 or 4
    -- The wall's opening: the same thread on Easy, the middle one otherwise.
    local B = d == 1 and A or 3
    local lead = kit.lead(0.98)
    -- The king's fire runs along the two outer threads from his side; the
    -- flames show faintly on the threads through the whole warning.
    local hold, travel = d == 3 and 1.45 or 1.30, 0.45
    local from = side > 0 and 1 or -1
    for _, lane in ipairs({1, 5}) do
        local y = C.railY(lane)
        -- The fire lights first at the king's wall, -from * hw: the sign is there.
        tells.sign(-from * (hw - 14), y + (y > 0 and -12 or 12), lead)
        for x = -hw + 6, hw - 6, 12 do
            local progress = (from * x + hw) / (2 * hw)
            kit.put(kit.art.flame, x, y, lead + travel * progress, hold + travel * (1 - progress),
                    {danger = "fire", scale = 0.82, period = 0.075, show = lead + travel * progress})
        end
    end
    kit.cast(lead)
    Audio.PlaySound("Warning_2", 0.32)
    local burnEnd = lead + travel + hold
    -- The outer threads catch first; Flowey's gate runs in a moment later
    -- and the king's wall follows it in from the same side.
    local climaxGate = gate(side, {[A] = true}, lead + 0.40)
    local _, climaxWall = wall(side > 0 and "left" or "right", C.railY(B), kit.speed(d == 3 and 148 or 135), lead + 1.05)
    local finish = math.max(burnEnd, climaxGate, climaxWall)
    if d == 3 then
        -- Hard: a second gate follows the wall, open on the gate's thread again.
        a.wait(2.15)
        finish = math.max(finish - 2.15, gate(side, {[A] = true}, kit.lead(0.88)))
    end
    a.wait(finish)
    C.release()
end
