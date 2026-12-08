-- Phase 2.5 duet: fuse. Registered in Libraries/PhaseTwoDuets.lua.
-- Flowey lays vines as fuses and the king lights them: a flame runs along
-- each one, and a warning sign marks the end it will enter from. A closing
-- system in two SOULs.
-- 1. Yellow: a fuse hangs along the top of the box with Flowey's buds on it.
--    The king lights one end; any bud the flame reaches bursts into fire.
--    Shoot the buds before the flame gets there. A second fuse follows from
--    the other end, with more buds and a faster flame (Hard: one more bud
--    each, and the king's lance falls on the heart's column in the first).
-- 2. Purple: a fuse lies on the heart's thread and its neighbours (Hard: on
--    every thread), and the king lights them one by one from alternate ends;
--    hop off a thread before its flame reaches you, a burnt thread cools
--    behind the flame. Then fuses are laid on whatever thread the heart
--    rides, quicker. After an empty breath the climax: Flowey's briars close
--    the two outer threads (signs at their ends) and the king lights the two
--    middle ones from opposite ends, so the flames cross, beyond the heart.
--    Ride the thread whose flame comes later and hop across once the other
--    has passed. Hard: faster flames.
--
-- Wave seconds (real = wave / 0.85), Normal, from the duet's start:
--   0.0  yellow; Flowey lays the fuse with four buds along the top
--   1.1  the king lights it from the left (first bud bursts at 1.5)
--   4.2  the second fuse, five buds, lit from the right at 5.1
--   8.35 purple threads (once the last petals could have flown)
--   9.55, 10.1, 10.65  the king lights the heart's thread and its neighbours
--   12.9, 13.5, 14.1  fuses on the heart's thread, lit as each is laid
--   16.3 the last flame is out; an empty breath of 0.65
--   16.9 the climax: briars on the outer threads (shown from 16.3, live at
--        0.8); the middle threads lit from opposite ends at 1.0 and 2.05,
--        the flames crossing 90 px beyond the heart at 2.85
--   21.15 the end
local strikes = "asgore_phase2/strikes/"

local profiles = {
    {budSpeed = 78, buds = {-88, -8, 72}, budSpeed2 = 88, buds2 = {-92, -36, 20, 76},
     railSpeed = 140, burn = 0.55, lights = 2, gap = 0.70, relights = 2, regap = 0.75,
     crossSpeed = 145, crossBurn = 0.40},
    {budSpeed = 92, buds = {-96, -40, 16, 72}, budSpeed2 = 106, buds2 = {-100, -56, -12, 32, 76},
     railSpeed = 170, burn = 0.60, lights = 3, gap = 0.55, relights = 3, regap = 0.60,
     crossSpeed = 170, crossBurn = 0.45},
    {budSpeed = 104, buds = {-104, -60, -16, 28, 72}, budSpeed2 = 118, buds2 = {-108, -68, -28, 12, 52, 92},
     railSpeed = 185, burn = 0.60, lights = 4, gap = 0.50, relights = 4, regap = 0.50,
     crossSpeed = 185, crossBurn = 0.45, drive = true}
}

return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local B = a.soulB
    local o = profiles[a.difficulty] or profiles[3]
    local side = kingFirst and 1 or -1
    local hw, hh = kit.half()

    -- A fuse: Flowey's vine along y from the `from` wall (-1 left, 1 right)
    -- to x = stop (default: the other wall), grown in over grow seconds; the
    -- king's ember falls on its end and lights it at `light`; the flame runs
    -- at speed and each spot burns for burn seconds. The vine itself does not
    -- hurt. Returns the time the flame reaches x and the time it is out.
    local function fuse(y, from, light, speed, burn, grow, stop)
        local x0 = from * (hw - 4)
        local length = math.abs((stop or -x0) - x0)
        local function reach(x) return light + math.abs(x - x0) / speed end
        for d = 0, length, 9 do
            local x = x0 - from * d
            local born = grow * d / length
            -- The vine is a telegraph, not a hazard (the route bot skips it too).
            local seg = kit.tell(born, reach(x) - born)
            seg.bar(x, y, nil, nil, {255, 255, 255}, 90, strikes .. "briar0")
            seg.alpha(function() return 0.75 end)
            kit.put(kit.art.flame, x, y, reach(x), burn, {danger = "fire", scale = 0.92, period = 0.075, show = 0})
        end
        -- The flame's head runs ahead of the burning vine.
        local travel = length / speed
        kit.put(kit.art.flame, x0, y, light, travel, {danger = "fire", scale = 1.25, period = 0.06, show = 0,
            motion = function(ob, t) ob.p.MoveTo(x0 - from * speed * t, y) end})
        -- The king's ember falls on the lit end.
        local sx, sy = x0 * 0.6, hh + 26
        kit.put(kit.art.ember, sx, sy, light - 0.45, 0.45, {show = 0, liveAlpha = 0.9, scale = 1.2,
            motion = function(ob, t)
                local u = t / 0.45
                ob.p.MoveTo(sx + (x0 - sx) * u, sy + (y - sy) * u)
            end})
        -- A warning sign marks the end the flame will enter from.
        local tell = kit.tell(math.max(0, light - 0.8), math.min(0.8, light))
        tell.bar(x0 - from * 6, y + (y > 0 and -12 or 12), 0.4, 0.4, kit.gold, 0, kit.art.sign)
        tell.alpha(function(t) return 0.55 + 0.45 * math.abs(math.sin(t * 10)) end)
        kit.after(light, function() Audio.PlaySound("bwoar", 0.40) end)
        return reach, light + travel + burn
    end

    -- 1. Yellow: buds on a fuse along the top; shoot them before the flame.
    -- A race: the fuse with its buds, lit `light` after it is laid; returns
    -- when the flame is out and the petals of any bud it reached have flown.
    local y = hh - 14
    local function race(list, from, light, speed, grow, drive)
        local xs = {}
        for i, x in ipairs(list) do xs[i] = -from * x end
        -- The fuse ends a little past its last bud.
        local reach, fuseOut = fuse(y, from, light, speed, 0.5, grow, xs[#xs] - from * 22)
        local buds, lastBurst = {}, 0
        for i, x in ipairs(xs) do
            local burst = reach(x)
            lastBurst = math.max(lastBurst, burst)
            local bud = kit.put(kit.art.pod, x, y - 15, 0.3, burst - 0.3, {period = (burst - 0.3) / 3})
            bud.p.sprite.loopmode = "ONESHOT"
            -- The petals wait round the bud, translucent, until it bursts.
            local petals = {}
            local count = a.difficulty == 3 and 8 or 6
            for k = 0, count - 1 do
                local heading = (k + 0.5) * 2 * math.pi / count
                local dx, dy = math.cos(heading), math.sin(heading)
                petals[#petals + 1] = kit.put(kit.art.ember, x + 13 * dx, y - 15 + 13 * dy, burst, 1.2,
                    {danger = "fire", previewAlpha = 0.45, rotation = math.deg(heading) - 90,
                     motion = function(ob, t) ob.p.MoveTo(x + (13 + 82 * t) * dx, y - 15 + (13 + 82 * t) * dy) end})
            end
            B.offer(bud, petals)
            kit.after(burst, function() if bud.p.isactive then Audio.PlaySound("blink", 0.32) end end)
            buds[i] = {o = bud, x = x, burst = burst}
        end
        -- Bot: under the next bud that can still be shot; once there, let it shoot.
        kit.guide(0, fuseOut, function(t)
            for _, b in ipairs(buds) do
                if b.o.p.isactive and b.burst - t > 0.32 then
                    if math.abs(Player.x - b.x) <= 4 then return nil end
                    return b.x, -hh * 0.35
                end
            end
        end)
        kit.after(light - 0.5, function() a.cue("king", 1.0); kit.cast(0.5) end)
        -- (the petals matter only before a change of SOUL)
        local done, petalsOut = fuseOut, math.max(fuseOut, lastBurst + 1.2)
        if drive then
            -- Hard: mid-race the king's lance falls on the heart's column.
            kit.after(light + 0.8, function()
                a.cue("king", 1.2)
                a.spears({a.clamp(Player.x, -122, 122)}, false, 1, 0.80)
            end)
            done = math.max(done, light + 0.8 + 0.8 + 0.8)
        end
        Audio.PlaySound("Warning", 0.30)
        return done, math.max(done, petalsOut)
    end
    a.take("yellow")
    a.cue("flower", 1.6)
    a.wait(race(o.buds, -side, 1.1, o.budSpeed, 0.6, o.drive) + 0.1)
    -- A second fuse from the other end, more buds, a faster flame.
    a.cue("flower", 1.4)
    a.wait(select(2, race(o.buds2, side, 0.9, o.budSpeed2, 0.5, false)) + 0.1)

    -- 2. Purple: fuses on the heart's thread and its neighbours, lit in turn.
    a.cue("king", 1.0)
    B.rails(4)
    local start = B.rail()
    local inward = start <= 2 and start + 1 or start - 1
    local outward = start <= 2 and start - 1 or start + 1
    if outward < 1 or outward > 4 then outward = start <= 2 and start + 2 or start - 2 end
    local order = {start, inward, outward}
    -- Hard lights the last thread too.
    for lane = 1, 4 do
        if lane ~= start and lane ~= inward and lane ~= outward then order[4] = lane end
    end
    a.wait(0.15)
    a.cue("flower", 1.4)
    -- The first flame comes from the far side of the heart.
    local from = Player.x > 0 and -1 or 1
    local finish = 0
    for i = 1, o.lights do
        local light = 1.05 + (i - 1) * o.gap
        local _, out = fuse(B.railY(order[i]), from, light, o.railSpeed, o.burn, 0.5)
        if i == 1 then kit.after(light - 0.5, function() a.cue("king", 1.0); kit.cast(0.5) end) end
        finish = math.max(finish, out)
        from = -from
    end
    Audio.PlaySound("Warning", 0.30)
    -- The relights: fuses laid on whatever thread the heart rides as each is
    -- called, from alternate ends, quicker.
    local relightAt = finish - 0.9
    for k = 1, o.relights do
        local callAt = relightAt + (k - 1) * o.regap
        local end_ = from
        kit.after(callAt, function()
            local _, out = fuse(B.railY(B.rail()), end_, 0.95, o.railSpeed, o.burn, 0.45)
        end)
        from = -from
        finish = math.max(finish, callAt + 0.95 + (2 * hw - 8) / o.railSpeed + o.burn)
    end
    a.wait(finish)

    -- The climax: briars close the outer threads; the middle two are lit
    -- from opposite ends and the flames cross. The briars show through the
    -- empty breath before it, signs at their ends.
    local light = kit.lead(1.0)
    local speed = kit.speed(o.crossSpeed)
    -- The flames meet 90 px to the far side of the heart: the thread lit
    -- from the end farther from that point goes first.
    local meet = (Player.x > 0 and -1 or 1) * 90
    local stagger = 2 * math.abs(meet) / speed
    local climaxOut = light + stagger + (2 * hw - 8) / speed + o.crossBurn
    local breath, closed = 0.65, kit.lead(0.8)
    local warnBriars = kit.tell(0, breath + closed)
    for _, lane in ipairs({1, 4}) do
        for _, x in ipairs({-hw + 12, hw - 12}) do
            warnBriars.bar(x, B.railY(lane) + (lane == 1 and 12 or -12), 0.4, 0.4, kit.gold, 0, kit.art.sign)
        end
        for x = -hw + 4, hw - 4, 10 do
            kit.put(kit.art.briar, x, B.railY(lane), breath + closed, climaxOut - closed,
                    {danger = "root", rotation = 90})
        end
    end
    warnBriars.alpha(function(t) return 0.55 + 0.45 * math.abs(math.sin(t * 10)) end)
    a.wait(breath)
    a.cue("duet", 2.0)
    -- Thread 2 burns from the left, thread 3 from the right (mirrored by side).
    local first = side > 0 and 2 or 3
    local leftAt = light + (meet < 0 and stagger or 0)
    local rightAt = light + (meet > 0 and stagger or 0)
    fuse(B.railY(first), -1, leftAt, speed, o.crossBurn, 0.45)
    fuse(B.railY(5 - first), 1, rightAt, speed, o.crossBurn, 0.45)
    kit.after(light + stagger - 0.5, function() a.cue("king", 1.0); kit.cast(0.5) end)
    kit.after(light - 0.5, function() a.cue("king", 1.2); kit.cast(0.5) end)
    Audio.PlaySound("Warning", 0.34)
    a.wait(climaxOut + 0.1)
end
