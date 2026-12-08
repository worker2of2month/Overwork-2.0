-- Phase 2.5 duet: concord (16th, the last before the medley; Flowey is
-- struck, so the king leads). Not a relay: three combos in which the king
-- and Flowey strike as one, each with its own SOUL, each tighter than the
-- last. The king plants his two stakes and Flowey's bud blooms on the
-- heart's footprint, then Flowey's hedge and the king's lances trade rows,
-- as the old finale began. Purple: Flowey lays vines across the threads, the
-- king sets them alight, and Flowey's gate runs down the threads between the
-- burning vines; then the king lances the heart's thread and the next gate
-- opens on it behind the lance. Orange: the box closes round the
-- sliding heart while Flowey's seeds close in and the king's brands chase
-- it. Yellow: the king's walls of fire come down from the ceiling and
-- Flowey plugs each opening with buds - shoot them out of the gap; one
-- wall alone, then the climax of three. Before every change of colour the
-- box stays empty for a moment.
-- Registered in Libraries/PhaseTwoDuets.lua; helpers in DuetCStems.lua and
-- a.soulC (PhaseTwoSoulBeats.lua, batch C). The final defense is the
-- medley (PhaseTwoMedley.lua).

-- The box stays empty this long before every change of colour.
local settle = 0.15

return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local flower = require("DuetCStems")(kit)
    -- The route bot cannot fire while it follows a guide: none for yellow.
    flower.unguided()
    local d = a.difficulty
    local side = kingFirst and 1 or -1
    local C = a.soulC
    -- Flowey's gates come in from a wall fast: each shows the warning sign
    -- where it will enter.
    local function gate(dir, opens, lead)
        return flower.gate(C, dir, opens, lead)
    end

    -- Opening, red heart: the old finale's two stakes, and a bud that blooms
    -- on the spot the heart stood on.
    local stakes = d == 1 and {-side * 56} or {-56, 56}
    local function stake()
        a.cue("king", 2.0)
        a.spears(stakes, false, 1, 0.94)
        return 0.94, 0.94 + 0.80 / 1.42
    end
    local function footprint()
        a.cue("flower", 2.0)
        a.footprint(a.mark(1.6), 0.92)
        return 0.92, 0.92 + 0.62
    end
    local first, second = stake, footprint
    if not kingFirst then first, second = footprint, stake end
    local _, done1 = first()
    a.wait(0.50)
    local _, done2 = second()
    -- Then the old finale's exchange: Flowey's hedge sweeps the box with one
    -- opening and the king's lances cut the rows beside it.
    local exchangeAt = math.max(done1 - 0.50, done2) - 0.30
    a.wait(exchangeAt)
    a.cue("flower", 2.4)
    -- The sign goes on the hedge's thorns, beside its opening at 23 * side.
    flower.entry(side > 0 and "left" or "right", 0.91, 23 * side - 40 * side)
    a.hedgeRow(side, 23 * side, 0.91)
    a.wait(0.55)
    a.cue("king", 2.1)
    a.spears({-23 * side, -54 * side}, true, -side, 0.85)
    a.wait(0.36 + (2 * 134 + 12) / 200 + settle)

    -- Purple: Flowey's vines cross the threads, the king sets them alight,
    -- and Flowey's gate runs down the threads between them. Find the cell
    -- between two vines, on the open thread.
    C.threads(5)
    a.cue("flower", 2.0)
    -- Three vines, two of them fencing the heart's own cell (the third may
    -- fall outside the box).
    local hx = Player.x
    local cell = d == 1 and 48 or (d == 3 and 46 or 42)
    local lanes = {hx - cell, hx + cell, hx + (hx > 0 and -3 or 3) * cell}
    local _, vinesDone = kit.kindledVines{vertical = true, lanes = lanes, amp = 9, wave = 96, grow = 0.92,
                                          lead = 0.55, travel = 0.55, hold = d == 3 and 0.95 or 0.80}
    a.wait(0.85)
    local r = C.rail()
    local open = r <= 3 and math.min(5, r + 2) or r - 2
    local opens = {[open] = true}
    if d == 1 then opens[r <= 3 and r + 1 or r - 1] = true end
    a.cue("flower", 1.8)
    local gateDone = gate(side, opens, 0.95)
    local finish = math.max(vinesDone - 0.85, gateDone)
    if d == 3 then
        -- Hard: a second gate behind the first, back on the first thread.
        a.wait(0.70)
        finish = math.max(finish - 0.70, gate(side, {[r] = true}, 0.85))
    end
    -- The king lances the thread the heart rides; Flowey's next gate opens on
    -- that same thread behind the lance: step off, and come back.
    a.wait(finish - 0.50)
    local lit = C.rail()
    a.cue("king", 2.0)
    local _, lanced = kit.thrust{at = C.railY(lit), dir = side, lead = 0.95}
    a.wait(0.95)
    a.cue("flower", 1.6)
    a.wait(math.max(lanced - 0.95, gate(side, {[lit] = true}, 0.90)) + settle)

    -- Orange: the box closes round the sliding heart while Flowey's seeds
    -- close in (leave by the opening) and the king's brands chase it; the
    -- box opens again as the last brand lands.
    a.take("orange")
    local squeezed = {d == 3 and 184 or 204, 104}
    kit.squeeze{w = squeezed[1], h = squeezed[2], lead = 0.50, time = 0.50}
    a.wait(0.05)
    a.cue("flower", 2.0)
    local _, ringDone = kit.seedRing{time = 1.05, lead = 1.00, box = squeezed}
    a.wait(0.55)
    local brands = d == 3 and 3 or 2
    local gap, lead = C.brandPace()
    local lastBrand = (brands - 1) * gap + lead
    local backAt = lastBrand + 0.40 + 0.45
    kit.after(lastBrand, function() kit.restore{lead = 0.40, time = 0.45} end, true)
    a.brands(brands)
    -- a.brands returns 0.30 after the last brand turns live.
    a.wait(math.max(backAt - lastBrand - 0.30, ringDone - 0.55 - lastBrand - 0.30) + settle)
    if not kit.isHome() then a.wait(select(2, kit.restore()) + settle) end

    -- Yellow: walls of fire come down from the ceiling, each opening plugged
    -- by a cluster of Flowey's buds. One alone first, then the pause and the
    -- climax.
    a.take("yellow")
    local hw, hh = kit.half()
    local speed = kit.speed(d == 3 and 96 or 90)
    local halfGap = 22 * kit.slack
    local limit = hw - halfGap - 10
    -- Route bot: under the opening of the next wall down, quiet once there.
    local walls = {}
    flower.aim(function()
        local next
        for _, w in ipairs(walls) do
            if w.marker.p.isactive and w.marker.p.y > Player.y - 6 and (not next or w.marker.p.y < next.marker.p.y) then
                next = w
            end
        end
        if not next or math.abs(Player.x - next.gap) < 6 then return nil end
        return next.gap, Player.y
    end)
    -- One wall with its opening at x, plugged unless open is set.
    local function wall(x, lead, open, wallSpeed)
        wallSpeed = wallSpeed or speed
        local gap = kit.clamp(x, -limit, limit)
        local live, done = kit.wall{from = "top", gap = gap, speed = wallSpeed, lead = lead}
        local edge, time = hh - 6, (2 * hh + 6) / wallSpeed
        local marker = kit.put("empty", gap, edge, lead, time, {previewAlpha = 0, liveAlpha = 0,
                               motion = function(ob, t) ob.p.MoveTo(gap, edge - wallSpeed * t) end})
        walls[#walls + 1] = {gap = gap, marker = marker}
        if not open then
            -- A cluster of three buds fills the opening; one shot bursts them all.
            local cluster = {}
            for k = -1, 1 do
                local px = gap + k * 14
                cluster[#cluster + 1] = kit.put(kit.art.pod, px, edge, lead, time, {danger = "root", scale = 1.25,
                    period = 0.2, motion = function(ob, t) ob.p.MoveTo(px, edge - wallSpeed * t) end,
                    preview = function(ob) ob.p.MoveTo(px, edge) end})
            end
            for k, bud in ipairs(cluster) do
                local others = {}
                for j, other in ipairs(cluster) do if j ~= k then others[#others + 1] = other end end
                a.soulC.offer(bud, others)
            end
        end
        return live, done
    end
    a.cue("king", 2.4)
    local _, learnt = wall(kit.clamp(Player.x + (Player.x > 0 and -40 or 40), -limit, limit), 1.00, false, 84)
    a.wait(learnt)
    a.wait(0.60)
    a.cue("duet", 3.2)
    local x1 = kit.clamp(Player.x, -limit, limit)
    local x2 = x1 + (x1 > 0 and -1 or 1) * (d == 3 and 60 or 56)
    local _, done = wall(x1, kit.lead(0.98))
    -- Then two more, back and forth (Easy: one more, left open).
    local plan = d == 1 and {{x2, 0.85, true}} or {{x2, 0.85}, {x1, d == 3 and 0.90 or 0.95}}
    for _, w in ipairs(plan) do
        a.wait(w[2])
        a.cue("duet", 2.4)
        done = math.max(done - w[2], (select(2, wall(w[1], kit.lead(0.92), w[3]))))
    end
    a.wait(done)
end
