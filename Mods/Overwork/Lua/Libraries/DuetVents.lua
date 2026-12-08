-- Phase 2.5 duet: vents. Registered in Libraries/PhaseTwoDuets.lua.
-- Duet 2 of 16; Flowey is struck, so the king leads (kingFirst true). The
-- other target plays the same duet mirrored.
--
-- Signature: the first phase's furrow fire under the sliding orange heart,
-- with Flowey's vents punishing the lazy line it would like to slide on.
--   1. Red, calmly: the king carves two furrows round the heart and sets
--      them alight; Flowey's vents spray thorns up the heart's column; then
--      furrows fence the heart's row while vents spray across it.
--   2. Orange: two furrows fence the heart's row and fire runs along them
--      while Flowey's vents spray across the row ahead of the heart and
--      behind it, so it has to turn inside its lane; three furrows are
--      carved across the box and light from the floor up: slip into a lane
--      and circle there; then the row's fire runs back the other way.
--   3. Yellow: the king carves furrows across the box and Flowey hangs a
--      vent over every lane between them. Stand in a lane and shoot its
--      vent before it opens. Pause, then the climax: two more rounds, the
--      second's furrows down the first's lanes, close behind each other.
-- Wave seconds; tempo 0.85 makes the duet about 24 real seconds on Normal.
return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local A = require("DuetAKit")(kit, a)
    local d = a.difficulty
    local function pick(t) return t[d] or t[2] end
    local wait = a.wait
    local s = kingFirst and 1 or -1
    local clamp = kit.clamp

    -- The bot's safe spot for a red heart among furrows and vent sprays.
    local function shelter(life, lanes, vertical, columns, delay)
        local hx, hy = kit.heart()
        local gx, gy = kit.safest(function(px, py)
            local u = vertical and px or py
            for _, lane in ipairs(lanes) do if math.abs(u - lane) < 20 then return false end end
            for _, c in ipairs(columns) do if math.abs(px - c) < 24 then return false end end
            return true
        end, hx, hy)
        if gx then kit.guide(delay or 0, life - (delay or 0), function() return gx, gy end) end
    end

    -- 1. Furrows and vents, one after the other.
    a.cue("king", 2.0)
    local hx = kit.heart()
    local fx = clamp(hx, -80, 80)
    local _, furrowsDone = kit.furrows{vertical = true, lanes = {fx - 34, fx + 34}, lead = 1.0, travel = 0.55, hold = 0.45}
    shelter(furrowsDone, {fx - 34, fx + 34}, true, {})
    wait(1.15)
    a.cue("flower", 2.0)
    hx = kit.heart()
    local columns = {clamp(hx, -118, 118)}
    if d >= 2 then columns[2] = clamp(hx + s * 58, -118, 118) end
    if d >= 3 then columns[3] = clamp(hx - s * 58, -118, 118) end
    local ventsDone = 0
    for i, x in ipairs(columns) do
        local _, done = A.vent{x = x, side = i == 2 and "ceiling" or "floor", lead = 0.9 + (i - 1) * 0.28,
                               jet = 0.42, offsets = {-5, 5}}
        ventsDone = math.max(ventsDone, done)
    end
    -- The bot keeps to its lane until the furrows are out.
    shelter(ventsDone, {}, true, columns, furrowsDone - 1.15)
    wait(ventsDone - 0.6)
    -- Both at once: furrows fence the heart's row, vents spray across it.
    a.cue("duet", 2.2)
    local hx2, hy2 = kit.heart()
    local rows = d >= 3 and {hy2 - 24, hy2 + 24, hy2 + (hy2 > 0 and -72 or 72)} or {hy2 - 24, hy2 + 24}
    for i, y in ipairs(rows) do rows[i] = clamp(y, -60, 60) end
    local _, rowsDone = kit.furrows{vertical = false, lanes = rows, lead = 1.05, travel = 0.6, hold = 0.45}
    local cross = {clamp(hx2, -118, 118)}
    if d >= 2 then cross[2] = clamp(hx2 - s * 66, -118, 118) end
    if d >= 3 then cross[3] = clamp(hx2 + s * 66, -118, 118) end
    local crossDone = 0
    for i, x in ipairs(cross) do
        local _, done = A.vent{x = x, side = i == 2 and "ceiling" or "floor", lead = 1.15 + (i - 1) * 0.25,
                               jet = 0.42, offsets = {-5, 5}}
        crossDone = math.max(crossDone, done)
    end
    shelter(math.max(rowsDone, crossDone), rows, false, cross)
    wait(math.max(rowsDone, crossDone) + 0.05)

    -- 2. Orange: furrow fire under the sliding heart. The box is empty at
    -- the switch and the first fire comes a second later.
    a.take("orange")
    wait(0.15)
    a.cue("king", 2.6)
    local hy = select(2, kit.heart())
    local wave = s
    local _, rowDone = kit.furrows{vertical = false, count = 2, spacing = 52, at = hy, dir = wave,
                                         lead = 1.05, travel = pick{1.30, 1.15, 1.00}, hold = 0.5}
    wait(0.7)
    -- The vents spray across the heart's row ahead of it, then behind it.
    a.cue("flower", 2.0)
    hx = kit.heart()
    local vx = a.soulA and a.soulA.slide() or 0
    local ahead = vx > 0 and 1 or (vx < 0 and -1 or s)
    local sprays = {hx + ahead * 64, hx - ahead * 72}
    if d >= 3 then sprays[3] = hx + ahead * 34 end
    if d == 1 then sprays = {sprays[1]} end
    for i, x in ipairs(sprays) do
        x = clamp(x, -118, 118)
        A.vent{x = x, side = i % 2 == 1 and "floor" or "ceiling", lead = 0.85 + (i - 1) * 0.36, jet = 0.42, offsets = {-5, 5}}
    end
    wait(rowDone - 0.7 - 0.30)
    -- Three furrows across the box, lit from the floor up: one under the heart.
    a.cue("king", 2.2)
    hx = kit.heart()
    local spacing, count = pick{76, 72, 62}, d >= 3 and 4 or 3
    local _, columnsDone = kit.furrows{vertical = true, count = count, spacing = spacing,
                                       at = d >= 3 and hx + spacing / 2 or hx, dir = 1,
                                       lead = 1.0, travel = pick{0.9, 0.8, 0.65}, hold = 0.5}
    wait(columnsDone - 0.5)
    -- The row's fire runs back the other way, the vents spraying ahead again.
    a.cue("king", 2.4)
    hy = select(2, kit.heart())
    _, rowDone = kit.furrows{vertical = false, count = 2, spacing = 52, at = hy, dir = -wave,
                             lead = 1.05, travel = pick{1.30, 1.15, 1.00}, hold = 0.5}
    wait(0.7)
    a.cue("flower", 2.0)
    hx = kit.heart()
    vx = a.soulA and a.soulA.slide() or 0
    ahead = vx > 0 and 1 or (vx < 0 and -1 or -s)
    sprays = d == 1 and {hx + ahead * 60} or {hx + ahead * 60, hx - ahead * 68}
    if d >= 3 then sprays[3] = hx - ahead * 30 end
    local spraysDone = 0
    for i, x in ipairs(sprays) do
        local _, done = A.vent{x = clamp(x, -118, 118), side = i % 2 == 1 and "ceiling" or "floor",
                               lead = 0.85 + (i - 1) * 0.34, jet = 0.42, offsets = {-5, 5}}
        spraysDone = math.max(spraysDone, done)
    end
    -- The box is empty at the switch: the fire and every spray are over.
    wait(math.max(rowDone - 0.7, spraysDone) + 0.05)

    -- 3. Yellow: furrows and a vent over every lane; then the climax.
    a.take("yellow")
    wait(0.6)
    -- The lanes between the furrows, each with the vent above its middle.
    -- hold: how long the previous round's fire still burns (the bot waits
    -- in its lane until then).
    local function round(lanes, lead, hold)
        a.cue("duet", 2.4)
        local hw = kit.half()
        local lx = kit.limits()
        local _, burnt = A.quiet(kit.furrows, {vertical = true, lanes = lanes, lead = lead, travel = 0.5, hold = 0.6})
        local cuts = {-hw}
        for _, lane in ipairs(lanes) do cuts[#cuts + 1] = lane end
        cuts[#cuts + 1] = hw
        local vents, sprayed = {}, 0
        for i = 1, #cuts - 1 do
            local lo = math.max(cuts[i] + (i > 1 and 11 or 0), -lx)
            local hi = math.min(cuts[i + 1] - (i < #cuts - 1 and 11 or 0), lx)
            if hi >= lo then
                local mid = (lo + hi) / 2
                local offsets = {}
                local n = math.max(1, math.ceil((hi - lo) / 11) + 1)
                for k = 0, n - 1 do offsets[#offsets + 1] = (lo - mid) + (hi - lo) * (n > 1 and k / (n - 1) or 0.5) end
                local _, done, bud = A.vent{x = mid, side = "ceiling", lead = lead + 0.15, jet = 0.5, speed = kit.speed(220),
                                            offsets = offsets, offer = true}
                vents[#vents + 1] = {x = mid, bud = bud}
                sprayed = math.max(sprayed, done)
            end
        end
        -- Bot: stay put while the last round burns, then pick the nearest
        -- lane and go under its vent. Under an unshot bud it lets go: the
        -- bot only fires while no guide speaks.
        local target
        kit.guide(0, lead + 1.0, function(t)
            if t < (hold or 0) then return Player.x, Player.y end
            if not target then
                local best = math.huge
                for _, v in ipairs(vents) do
                    if math.abs(v.x - Player.x) < best then best, target = math.abs(v.x - Player.x), v end
                end
            end
            if target.bud.p.isactive and math.abs(Player.x - target.x) < 5 then return nil end
            return target.x, clamp(Player.y, -50, 10)
        end)
        return math.max(burnt, sprayed), lead + 0.5 + 0.6
    end
    -- One round to find the task again, then the box is empty for a pause.
    local first = round({-69, 0, 69}, kit.lead(pick{1.30, 1.15, 1.05}))
    wait(first + 0.05)
    wait(0.62)
    -- The climax (it hardens with the duet's place in the fight): two
    -- rounds, the next one's warning starting as this one's fire dies down;
    -- its furrows run down this round's lanes.
    local lead = kit.lead(pick{1.18, 1.02, 0.94})
    local _, burning = round({-104, -35, 35, 104}, lead)
    local spacing = burning - pick{0.20, 0.30, 0.36}
    wait(spacing)
    local last = round({-69, 0, 69}, lead, burning - spacing + 0.04)
    wait(last + 0.1)
end
