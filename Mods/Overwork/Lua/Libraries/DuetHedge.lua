-- Phase 2.5 duet: hedge. Registered in Libraries/PhaseTwoDuets.lua.
-- Duet 3 of 16; the king is struck, so Flowey leads (kingFirst false). The
-- other target plays the same duet mirrored.
--
-- Signature: walls with gaps close on the purple threads, and the gap is on
-- a different thread each time.
--   1. Red, calmly: Flowey fences the heart's row with two hedges, each with
--      a gap, and the king's trident runs down the lane between them; then
--      the king's walls of fire close from both sides, each with an opening.
--   2. Yellow: the fence closes. Flowey fences the heart's row again, with
--      no gaps now and a bud in the upper hedge at the near end. Only a shot
--      at the bud calls off the king's thrust down the lane; then his fire
--      rises in the lane twice, chasing the heart along it.
--   3. Purple: Flowey's wall of briars crosses the threads, then the king's
--      wall of fire, each gap on another thread. Pause, then the climax: the
--      king's wall and Flowey's set off together from opposite sides, their
--      gaps two threads apart, and meet in the middle; more walls follow
--      from Flowey's side. Stand aside from the middle and hop from thread
--      to thread as each passes.
-- Wave seconds; tempo 0.85 makes the duet about 24 real seconds on Normal.
return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local A = require("DuetAKit")(kit, a)
    local d = a.difficulty
    local function pick(t) return t[d] or t[2] end
    local wait = a.wait
    local s = kingFirst and -1 or 1
    local clamp = kit.clamp

    -- 1. Flowey's fence and the king's thrust down the lane.
    a.cue("flower", 1.4)
    local hx, hy = kit.heart()
    local side = hx > 0 and 1 or -1
    local fenceLead, fenceStrike = pick{1.0, 0.9, 0.85}, pick{0.95, 0.85, 0.80}
    local laneY = clamp(hy, -18, 18)
    local _, fenceDone = kit.fencedLane{y = laneY, half = 24, lead = fenceLead, strike = fenceStrike,
                                        gaps = {-side * 70, side * 96}}
    -- The lance comes in from off the box (kit.fencedLane thrusts from the left).
    A.sign(-(kit.half() - 12), laneY, fenceStrike, fenceLead + 0.1)
    -- Then the king's walls close from both sides, the one on the heart's
    -- side first; they set off as the fence comes down.
    wait(fenceDone - 0.4)
    a.cue("king", 2.0)
    local _, viseDone = kit.closingWalls{axis = "x", halfGap = 24, speed = pick{120, 125, 135},
                                         stagger = pick{0.75, 0.65, 0.55}, lead = 0.95}
    wait(viseDone + 0.05)

    -- 2. Yellow: the closed fence. The hedges turn live a second after the
    -- switch, round the heart's row, so the heart is inside the lane.
    a.take("yellow")
    wait(0.15)
    a.cue("flower", 2.0)
    hx, hy = kit.heart()
    local hw = kit.half()
    -- The upper hedge (and its bud) stays inside the box; a heart at the rim
    -- steps a few pixels into the lane during the warning.
    laneY = clamp(hy, -38, 38)
    local near = hx > 0 and 1 or (hx < 0 and -1 or s)
    local budX = near * (hw - 14)
    local strike = pick{1.40, 1.25, 1.10}
    local _, laneDone, bud = A.fencedThrust{y = laneY, half = 24, lead = 0.95, strike = strike,
                                            from = near, budX = budX}
    -- The king's fire rises in the lane where the bud was shot from, then
    -- again further along, where the heart went.
    local fireXs = {{budX}, {budX - near * 58}}
    if d >= 3 then fireXs[2][2] = budX end
    local fireAt = {0.95 + strike - 0.45, 0.95 + strike + 0.25}
    for i, xs in ipairs(fireXs) do
        kit.after(fireAt[i], function()
            a.cue("king", 1.4)
            A.quiet(kit.columns, {xs = xs, lead = 0.9, hold = 0.45})
        end)
    end
    -- Bot: along the lane under the bud, and let go there (the bot only
    -- fires while no guide speaks); once the bud is shot, clear of the fire.
    kit.guide(0, laneDone, function(t)
        if bud.p.isactive then
            if math.abs(Player.x - budX) < 5 then return nil end
            return budX, laneY
        end
        if t < fireAt[1] then return Player.x, laneY end
        local xs = t < fireAt[2] and fireXs[1] or fireXs[2]
        return kit.safest(function(px, py)
            if math.abs(py - laneY) > 8 then return false end
            for _, x in ipairs(xs) do if math.abs(px - x) < 26 then return false end end
            return true
        end, Player.x, laneY)
    end)
    wait(math.max(laneDone, fireAt[2] + 0.9 + 0.6) + 0.05)

    -- 3. Purple: the threads. First one wall of each, from the same side.
    local heights = a.soulA.rails(pick{4, 4, 5})
    local n = #heights
    wait(0.6)
    local r0 = a.soulA.rail()
    local first = r0 + (r0 <= n / 2 and 2 or -2)
    local second = first + (first > r0 and -1 or 1)
    if second == r0 then second = first + (first > r0 and 1 or -1) end
    second = clamp(second, 1, n)
    local fromSide = Player.x > 0 and "right" or "left"
    local warmSpeed = pick{125, 130, 140}
    a.cue("flower", 2.0)
    A.hedgeWall{from = fromSide, gap = heights[first], halfGap = 20, speed = warmSpeed, lead = 1.05}
    local _, warmDone = kit.wall{from = fromSide, gap = heights[second], halfGap = 20, speed = warmSpeed,
                                 lead = 1.05 + pick{1.0, 0.9, 0.8}}
    wait(warmDone + 0.05)
    -- The pause: the box is empty.
    wait(0.62)

    -- The climax: the vise on the threads.
    r0 = a.soulA.rail()
    -- The king's gap next to the heart's thread, Flowey's two threads from
    -- it, the following walls' between and beside them.
    local gapA = r0 + (r0 <= n / 2 and 1 or -1)
    local gapB = clamp(gapA + (gapA <= n / 2 and 2 or -2), 1, n)
    local gapC = math.floor((gapA + gapB) / 2 + 0.5)
    local lead = kit.lead(pick{1.12, 1.05, 1.0})
    local wallSpeed, stagger = kit.speed(pick{125, 140, 150}), pick{0.90, 0.80, 0.72}
    a.cue("duet", 2.4)
    -- The king's wall sets off on the heart's side, Flowey's on the other,
    -- with the same warning; the walls that follow come from Flowey's side,
    -- so they keep their spacing wherever the heart stands.
    local kingFrom = Player.x > 0 and "right" or (Player.x < 0 and "left" or (s > 0 and "left" or "right"))
    local flowerFrom = kingFrom == "left" and "right" or "left"
    local last
    _, last = kit.wall{from = kingFrom, gap = heights[gapA], halfGap = 20, speed = wallSpeed, lead = lead}
    _, last = A.hedgeWall{from = flowerFrom, gap = heights[gapB], halfGap = 20, speed = wallSpeed, lead = lead}
    local follow = {gapC}
    if d >= 3 then follow[2] = gapC == r0 and gapA or r0 end
    for i, gap in ipairs(follow) do
        local move = i % 2 == 1 and kit.wall or A.hedgeWall
        _, last = move{from = flowerFrom, gap = heights[gap], halfGap = 20, speed = wallSpeed, lead = lead + i * stagger}
    end
    wait(last + 0.1)
end
