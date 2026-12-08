-- Phase 2.5 duet: bloom. Registered in Libraries/PhaseTwoDuets.lua.
-- Flowey's buds drift through the box and burst into rings of seeds; the
-- king's fire columns erupt where gold marks glowed on the floor. The climax
-- is a true combo: Flowey's petal storm leaves one safe arm, the king's
-- columns erupt across that arm, and a bud drifts over it.
-- 1. Red, calm: two buds drift in and burst; a column under the heart, then
--    two either side of it.
-- 2. Orange: rows of columns erupt in turns, each row in the gaps of the
--    last, so the sliding heart weaves from gap to gap.
-- 3. Yellow: buds drift in again, now to be shot; after an empty breath the
--    storm, the columns on its arm and a drifting bud come inside one warning.
--    Slide along the arm to dodge each column, shoot the bud before it bursts.
--
-- Wave seconds (real = wave / 0.85), Normal, from the duet's start:
--   0.0  two buds drift in (they burst at 1.5 and 1.9)
--   1.4  a gold mark under the heart; its column erupts at 2.3
--   3.1  two marks either side of the heart; their columns erupt in turn
--   5.4  orange; five rows of columns, each in the gaps of the last, and a
--        drifting bud
--   11.1 yellow; three buds drift in, and a column under the heart meanwhile
--   15.1 the climax: the petal storm (live 0.9 later) with its safe arm level
--        towards the heart, a column on the arm where the heart waits 0.8 s
--        into the storm, a bud hovering further out on the arm, bursting
--        into it 1.7 s into the storm unless shot
--   19.1 the end
-- Hard: the rows closer together and two buds in the orange part, a longer
-- and denser storm, a second column further out on the arm and a second bud
-- nearer the eye. Easy: three rows, two yellow buds, a shorter storm and no
-- bud in the climax.
local pi = math.pi

local profiles = {
    {rows = 3, rowGap = 1.20, storm = 1.3, beat = 0.26, count = 16, columns = 1, climaxBuds = 0, orangeBuds = 0,
     yellowBuds = 2},
    {rows = 5, rowGap = 0.95, storm = 1.6, beat = 0.24, count = 18, columns = 1, climaxBuds = 1, orangeBuds = 1,
     yellowBuds = 3},
    {rows = 5, rowGap = 0.80, storm = 1.9, beat = 0.22, count = 20, columns = 2, climaxBuds = 2, orangeBuds = 2,
     yellowBuds = 3}
}

return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local B = a.soulB
    local o = profiles[a.difficulty] or profiles[3]
    local side = kingFirst and 1 or -1
    local hw, hh = kit.half()
    local live = {}
    local clock = 0
    kit.ticker(math.huge, function(t) clock = t end)

    -- A bud drifts from (x, y) to toX, easing to a stop at arrive, and bursts
    -- at `burst` into n seeds that fly out at speed for life; until then they
    -- wait round it, translucent. A yellow heart can shoot it first.
    local function drift(x, y, toX, arrive, burst, n, speed, life)
        local bud = kit.put(kit.art.pod, x, y, 0, burst, {period = burst / 3, motion = function(ob, t)
            ob.cx = x + (toX - x) * kit.ease(t / arrive)
            ob.p.MoveTo(ob.cx, y)
        end})
        bud.cx = x
        bud.p.sprite.loopmode = "ONESHOT"
        local petals = {}
        for k = 0, n - 1 do
            local heading = (k + 0.25) * 2 * pi / n
            local dx, dy = math.cos(heading), math.sin(heading)
            petals[#petals + 1] = kit.put(kit.art.seed, x + 11 * dx, y + 11 * dy, burst, life, {danger = "root",
                period = 0.12, previewAlpha = 0.40,
                preview = function(ob) ob.p.MoveTo(bud.cx + 11 * dx, y + 11 * dy) end,
                motion = function(ob, t) ob.p.MoveTo(toX + (11 + speed * t) * dx, y + (11 + speed * t) * dy) end})
        end
        B.offer(bud, petals)
        kit.after(burst, function() if bud.p.isactive then Audio.PlaySound("blink", 0.30) end end)
        local entry = {o = bud, y = y, burst = burst, made = clock}
        live[#live + 1] = entry
        return burst + life, entry
    end
    -- True while the bud can still be shot (its shot needs a moment to rise).
    local function open(b) return b and b.o.p.isactive and clock - b.made < b.burst - 0.25 end

    -- Bot only (Native/tools/route_toolkit.lua): while the yellow heart is
    -- lined up under a bud that can still be shot, no guide speaks, so the
    -- route bot fires.
    local guideOf = DuetKitGuide
    DuetKitGuide = function()
        if a.soulColor() == "yellow" then
            for _, b in ipairs(live) do
                if open(b) and b.y > Player.y + 20
                   and math.abs(b.o.cx - Player.x) <= 5 and math.abs(b.o.cx) < hw - 8 then return nil end
            end
        end
        return guideOf()
    end

    -- 1. Red, calm: buds drift in from both sides; the king answers once.
    a.cue("flower", 2.6)
    local budsOut = math.max(drift(side * (hw + 12), 38, side * 46, 1.5, 1.5, 8, 80, 1.2),
                             (drift(-side * (hw + 12), -24, -side * 36, 1.9, 1.9, 8, 80, 1.2)))
    a.wait(1.4)
    a.cue("king", 1.6)
    local _, columnOut = kit.columns{xs = {(kit.aim(14))}, lead = 0.9}
    a.wait(columnOut + 0.2)
    -- Two marks glow on either side of the heart; their columns erupt in turn.
    a.cue("king", 1.8)
    local hx = kit.aim(14)
    local pair = {hx + (hx > 0 and -1 or 1) * 44, hx + (hx > 0 and 1 or -1) * 44}
    for i, x in ipairs(pair) do pair[i] = math.max(-hw + 14, math.min(hw - 14, x)) end
    local _, pairOut = kit.columns{xs = pair, lead = 0.9, stagger = 0.45}
    a.wait(math.max(pairOut, budsOut - columnOut - 1.6) + 0.1)

    -- 2. Orange: rows of columns, each in the gaps of the one before.
    a.take("orange")
    a.wait(0.15)
    local rowA, rowB = {-104, -34, 36, 106}, {-69, 1, 71}
    local rowsOut = 0
    for r = 1, o.rows do
        local at = (r - 1) * o.rowGap
        kit.after(at, function()
            a.cue("king", 1.4)
            local _, out = kit.columns{xs = r % 2 == 1 and rowA or rowB, lead = 0.95}
        end)
        rowsOut = at + 0.95 + 0.14 + 0.55
    end
    for i = 1, o.orangeBuds do
        local from = (i % 2 == 1) and side or -side
        local at = 0.5 + (i - 1) * 1.6
        kit.after(at, function()
            a.cue("flower", 1.5)
            drift(from * (hw + 12), 30 - (i - 1) * 50, -from * 10, 1.9, 1.9, 8, 75, 1.2)
        end)
        rowsOut = math.max(rowsOut, at + 1.9 + 1.2)
    end
    a.wait(rowsOut + 0.1)

    -- 3. Yellow: buds to shoot, a breath, then the storm with its columns.
    a.take("yellow")
    a.wait(0.2)
    a.cue("flower", 2.4)
    local yellowBuds = {}
    local _, first = drift(-side * (hw + 12), 42, -side * 50, 1.2, 1.6, 8, 72, 1.3)
    local _, second = drift(side * (hw + 12), 42, side * 40, 1.6, 2.1, 8, 72, 1.3)
    yellowBuds = {first, second}
    local lastBurst = 2.1
    if o.yellowBuds >= 3 then
        -- A third bud, and the king's column under the heart while it hovers.
        kit.after(1.3, function()
            local _, third = drift(-side * (hw + 12), 42, side * 6, 1.4, 1.9, 8, 72, 1.3)
            yellowBuds[3] = third
        end)
        lastBurst = 3.2
    end
    -- Bot: under each bud in turn.
    local function budGuide()
        for i = 1, 3 do
            if open(yellowBuds[i]) then return yellowBuds[i].o.cx, -30 end
        end
    end
    kit.guide(0, lastBurst, budGuide)
    if o.yellowBuds >= 3 then
        kit.after(1.8, function()
            a.cue("king", 1.4)
            kit.columns{xs = {(kit.aim(14))}, lead = 0.9}
            -- (the newest guide speaks: keep the bot on the buds)
            kit.guide(0, lastBurst - 1.8, budGuide)
        end)
    end
    a.wait(lastBurst + 0.65)

    -- The climax. The storm's safe arm lies level towards the heart's side,
    -- so a column on it can be dodged by sliding along the arm.
    a.cue("duet", 2.4)
    local cx, cy = 0, 0
    -- The climax's warnings shorten and its petals quicken with the duet's tier.
    local spin, speed, lead = 0.9, kit.speed(110), kit.lead(0.9)
    local k = kit.lead(1)
    local R0 = kit.farthest(cx, cy) + 10
    local toward = Player.x >= 0 and 0 or pi
    local lane = toward - spin * (R0 - 52) / speed
    local function along(r)
        local angle = lane + spin * (R0 - r) / speed
        return cx + r * math.cos(angle), cy + r * math.sin(angle)
    end
    local _, stormOut = kit.petalStorm{x = cx, y = cy, lane = lane, spin = spin, speed = speed, beat = o.beat,
                                        count = o.count, time = o.storm, lead = lead}
    -- The king's columns: one on the arm where the heart waits, then (Hard)
    -- one further out, so a heart that dodged outwards must come back.
    local columns = {}
    local marks = {{52, lead + 0.8 * k}, {75, lead + 1.8 * k}}
    for i = 1, o.columns do
        local x = (along(marks[i][1]))
        kit.columns{xs = {x}, lead = marks[i][2], hold = 0.55}
        columns[#columns + 1] = {x = x, from = marks[i][2], to = marks[i][2] + 0.69}
    end
    kit.after(lead + 0.2, function() a.cue("king", 1.6) end)
    -- Flowey's buds drift in over the arm, hover where the heart can dodge a
    -- column to, and burst into the arm unless shot.
    local budEnd = 0
    local hovers = {{76, lead + 0.9 * k, lead + 1.7 * k}, {36, lead + 1.9 * k, lead + 2.6 * k}}
    local overArm = {}
    for i = 1, o.climaxBuds do
        local h = hovers[i]
        local toX = (along(h[1]))
        local x0 = (toward == 0 and -1 or 1) * (hw + 12)
        local start = (i - 1) * 0.8
        kit.after(start, function()
            local _, entry = drift(x0, 40, toX, h[2] - start, h[3] - start, 6, 58, 1.3)
            overArm[i] = {entry = entry, r = h[1], from = h[2] - 0.35}
        end)
        -- Petals of a bud that was not shot may still be flying when the duet ends.
        budEnd = math.max(budEnd, h[3] + 0.4)
    end
    -- Bot: in the arm, at a distance clear of the columns; under a bud
    -- hovering over the arm when that spot is clear.
    local held = 52
    local function clear(r, t)
        local x = along(r)
        for _, c in ipairs(columns) do
            if t > c.from - 0.6 and t < c.to + 0.05 and math.abs(x - c.x) < 20 then return false end
        end
        return true
    end
    kit.guide(0, stormOut, function(t)
        for i = 1, o.climaxBuds do
            local b = overArm[i]
            if b and t >= b.from and open(b.entry) and clear(b.r, t) then
                held = b.r
                return along(b.r)
            end
        end
        local best, pick = math.huge, held
        for _, r in ipairs({52, 74, 32, 78, 28}) do
            if clear(r, t) and math.abs(r - held) < best then best, pick = math.abs(r - held), r end
        end
        held = pick
        return along(pick)
    end)
    a.wait(math.max(stormOut, budEnd) + 0.1)
end
