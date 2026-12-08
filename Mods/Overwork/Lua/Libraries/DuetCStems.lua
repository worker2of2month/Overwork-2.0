-- Batch C helper (volley, ring, concord): Flowey's targets for the yellow
-- heart. Built on a DuetKit (kit = require("DuetKit")(a)); times are wave
-- seconds. stems.bud and stems.cleared are documented where defined.
--
-- stems.drop{x=, lead=0.95, speed=110, track=60, hold=0.20} -> live, done, stem
--   A stem of briars with a hooked tip hangs from the ceiling over x and
--   grows down at speed px/s. Its root sways along the ceiling after the
--   heart at track px/s (slower than the heart walks) until the tip is
--   level with it; then it lashes down to the floor at three times that
--   speed and is gone a moment later. Tell: a pale knot on the
--   ceiling and pale dots down the stem's column for lead; the tip waits
--   translucent under the ceiling. Danger "root". A yellow heart shoots it
--   down by hitting the tip (a.soulC.offer), but only once the tip shows.
--   stem.alive() is true until it is shot or gone.
-- stems.unguided() withholds the toolkit's route-bot guides from a yellow
--   heart: the bot cannot fire while it follows a guide, and a stem is
--   answered by firing. The game never reads the guides (see stems.aim).
local pi = math.pi

return function(kit)
    local a = kit.a
    local stems = {}

    function stems.drop(o)
        local hw, hh = kit.half()
        local x = kit.clamp(o.x, -hw + 12, hw - 12)
        local lead, speed, hold = o.lead or 0.95, o.speed or 110, o.hold or 0.20
        local track = o.track or 60
        local top, floor = hh + 4, -hh + 6
        local travel = (top - floor) / speed
        local life = travel + hold
        local tipY = hh - 10
        local swaying = true
        -- The tip moves first in each frame (it is updated last-created-first,
        -- so the links read last frame's x: a pixel at most).
        local function sway()
            if not swaying then return end
            local step = track * Time.dt * kit.tempo
            x = kit.clamp(x + kit.clamp(Player.x - x, -step, step), -hw + 12, hw - 12)
        end
        -- Once level with the heart the stem stops swaying and lashes down to
        -- the floor at three times its speed; a moment there and it is gone,
        -- so an unshot stem never outstays its strike.
        local passedAt, passedY, landedAt
        local tip, parts
        local function grow(ob, t)
            if ob.offset == 0 then
                t = math.max(0, t)
                if passedAt then
                    tipY = math.max(floor, passedY - 3 * speed * (t - passedAt))
                else
                    tipY = math.max(floor, top - speed * t)
                    if tipY < Player.y + 14 then swaying, passedAt, passedY = false, t, tipY end
                end
                sway()
                if tipY <= floor then
                    landedAt = landedAt or t
                    if t - landedAt >= 0.08 then
                        for _, link in ipairs(parts) do if link.p.isactive then link.p.Remove() end end
                        ob.p.Remove()
                        return
                    end
                end
            end
            ob.p.MoveTo(x, tipY + ob.offset)
        end
        local function wait(ob)
            if ob.offset == 0 then sway() end
            ob.p.MoveTo(x, hh - 10 + ob.offset)
        end
        tip = kit.put(kit.art.hook, x, top, lead, life, {motion = grow, preview = wait, danger = "root",
                                                         rotation = 180, show = lead * 0.6})
        tip.offset = 0
        parts = {}
        -- A fixed number of links, so every play makes the same pieces.
        for k = 1, 17 do
            local link = kit.put(kit.art.briar, x, top + 9 * k, lead, life, {motion = grow, preview = wait,
                                 danger = "root", rotation = 180, show = 0})
            link.offset = 9 * k
            parts[#parts + 1] = link
        end
        -- Shootable only once the tip shows (lead * 0.6 before it grows).
        kit.after(lead * 0.4, function() a.soulC.offer(tip, parts) end, true)
        local knot = kit.put(kit.art.knot, x, hh - 3, 0, lead + 0.15, {scale = 1.4, pulse = true,
                             motion = function(ob) ob.p.MoveTo(x, hh - 3) end,
                             preview = function(ob) ob.p.MoveTo(x, hh - 3) end})
        knot.p.sprite.color32 = kit.pale
        -- Dots down the column, carried along as the root sways.
        local dots = kit.tell(0, lead)
        local marks = {}
        for y = hh - 14, -hh + 10, -12 do marks[#marks + 1] = {dots.bar(x, y, 3, 3, kit.pale, 45), y} end
        dots.alpha(function(t)
            for _, m in ipairs(marks) do m[1].MoveTo(x, m[2]) end
            return 0.45 + 0.40 * math.abs(math.sin(t * 9))
        end)
        -- A shot tip takes its warning with it.
        parts[#parts + 1] = knot
        parts[#parts + 1] = dots.host
        Audio.PlaySound("Warning", 0.30)
        local stem = {}
        function stem.alive() return tip.p.isactive end
        function stem.x() return x end
        return lead, lead + life, stem
    end

    -- stems.bud{x=, y=, lead=0.92, speed=115, count=16, gap=0.9, at=} -> live, done, bud
    --   Flowey's bud ripens at x, y for lead and bursts into a ring of seeds
    --   that spreads at speed px/s, with one opening gap radians wide at angle
    --   at (pale seeds at its edges; default: towards the heart). Tell: the
    --   bud swells, the seeds wait unseen. Danger "root". A yellow heart shoots
    --   the bud before it bursts and the ring never comes. bud.alive() is true
    --   while the bud or any of its seeds is out.
    function stems.bud(o)
        local hw, hh = kit.half()
        local x, y = o.x, o.y
        local lead, speed = o.lead or 0.92, o.speed or 115
        local count, gap = o.count or 16, (o.gap or 0.9) * kit.flowerSlack
        local at = o.at or math.atan(Player.y - y, Player.x - x)
        local life = kit.farthest(x, y) / speed
        local pod = kit.put(kit.art.pod, x, y, 0, lead, {period = lead / 3, pulse = true})
        pod.p.sprite.loopmode = "ONESHOT"
        local seeds = {}
        for i = 0, count - 1 do
            local angle = at + gap / 2 + (2 * pi - gap) * i / (count - 1)
            local dx, dy = math.cos(angle), math.sin(angle)
            local edge = i == 0 or i == count - 1
            local s = kit.put(kit.art.seed, x + 8 * dx, y + 8 * dy, lead, life, {danger = "root", period = 0.12,
                              show = 0, color = edge and kit.pale or nil,
                              motion = function(ob, t) ob.p.MoveTo(x + (8 + speed * t) * dx, y + (8 + speed * t) * dy) end})
            seeds[#seeds + 1] = s
        end
        a.soulC.offer(pod, seeds)
        Audio.PlaySound("blink", 0.30)
        local bud = {}
        function bud.alive()
            if pod.p.isactive then return true end
            for _, s in ipairs(seeds) do if s.p.isactive then return true end end
            return false
        end
        return lead, lead + life, bud
    end

    -- stems.sign(x, y, life, delay): the warning sign ("!") at x, y from
    -- delay for life seconds, pulsing; a pure tell (the route bot ignores it).
    -- For hazards that enter from a wall or out of nothing. It is kit.sign:
    -- the same size as every other sign, and one per spot.
    function stems.sign(x, y, life, delay)
        return kit.sign(x, y, life, delay)
    end
    -- A sign at the wall a hazard enters from: side "left", "right", "top" or
    -- "bottom", at u along that wall (default: its middle).
    function stems.entry(side, life, u, delay)
        local hw, hh = kit.half()
        if side == "left" then return stems.sign(-hw + 12, u or 0, life, delay) end
        if side == "right" then return stems.sign(hw - 12, u or 0, life, delay) end
        if side == "top" then return stems.sign(u or 0, hh - 12, life, delay) end
        return stems.sign(u or 0, -hh + 12, life, delay)
    end

    -- Flowey's purple gate (a.soulC.gate) with its sign on the entry wall, on
    -- the closed thread nearest the heart: never on an open one.
    function stems.gate(C, dir, open, lead)
        local hw = kit.half()
        local best
        for lane = 1, 9 do
            local y = C.railY(lane)
            if y > 54.5 then break end
            if not open[lane] and (not best or math.abs(y - Player.y) < math.abs(best - Player.y)) then best = y end
        end
        if best then stems.sign(dir > 0 and -hw + 12 or hw - 12, best, lead) end
        return C.gate(dir, open, lead)
    end

    -- Waits until nothing in list is alive (each has alive()), or at most
    -- cap wave seconds when cap is given: what is still out then carries on
    -- into the next phrase and dies by itself.
    function stems.cleared(list, cap)
        local waited = 0
        while true do
            local any = false
            for _, s in ipairs(list) do any = any or s.alive() end
            if not any or (cap and waited >= cap) then return end
            a.wait(0)
            waited = waited + Time.dt * kit.tempo
        end
    end

    -- stems.aim(fn): while the heart is yellow, the bot is guided by fn()
    -- (x, y or nil) instead; fn should go quiet once the heart is lined up,
    -- so the bot fires.
    local aimAt
    function stems.unguided()
        local guide = DuetKitGuide
        if not guide then return end
        DuetKitGuide = function()
            if a.soulColor and a.soulColor() == "yellow" then
                if aimAt then return aimAt() end
                return nil
            end
            return guide()
        end
    end
    function stems.aim(fn) aimAt = fn end
    return stems
end
