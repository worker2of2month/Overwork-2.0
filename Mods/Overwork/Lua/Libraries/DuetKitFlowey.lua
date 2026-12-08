-- DuetKit: Flowey's moves. Times are wave-clock seconds; every move returns
-- live, done (see DuetKit.lua). Danger "root" throughout.
--
-- kit.vineWhip{x=0, y=<below the floor>, length=<box height - 22>, from=pi-0.12, to=0.12, time=0.6, hold=0.15, back=false, lead=0.9}
--   A vine rooted at x, y lashes through an arc from angle `from` to `to`
--   (radians, smoothstep over time), holds, and with back sweeps home again.
--   Default: a windshield wiper from the middle of the floor. Tell: the vine
--   lies translucent at its first angle and pale dots trace the arc its tip
--   will follow. Dodge: be out of its reach or outside the arc. Pairs with
--   red, yellow, orange (no stopping inside the reach). Not with hazards on
--   the space beyond its reach, the only shelter.
-- kit.petalStorm{x=0, y=0, lane=<towards the heart>, width=0.85, turn=0, spin=0.9, speed=70, beat=0.24, count=18, time=2.4, lead=0.9}
--   Petals spiral in from beyond the walls to the eye x, y, a ring every beat
--   seconds for time seconds, each turning spin rad/s as it falls in at speed
--   px/s. One arm of the pinwheel, width radians wide where the petals enter
--   at angle lane, stays empty: the safe lane, a curve from the wall to the
--   eye. turn rad/s turns the lane while the storm lasts. A bud at the eye is
--   a hazard too. Tell: pale dots trace the lane, the first ring waits
--   translucent at the walls. Dodge: stay in the lane. Pairs with red,
--   yellow; orange only with turn = 0 and a wide lane. Not with other
--   hazards inside the lane.
-- kit.seedRing{x=, y=, gap=, width=0.9, time=1.25, stop=0, hold=0, after=0.6, lead=0.9, box={w, h}}
--   Seeds line the walls of the box and close in on the focus x, y (default:
--   the heart, locked when cast), all arriving together, with one opening
--   width radians wide at angle gap (default: towards the middle of the box).
--   With stop > 0 the ring halts at that radius for hold seconds, then closes
--   on the focus over after seconds. Tell: the seeds wait translucent on the
--   walls, a pale knot marks the focus and pale dots the way out. Dodge: leave
--   through the opening. Pairs with red, yellow, orange (leave early). Not
--   with hazards on the way out.
return function(kit, a)
    local pi, clamp, ease = kit.pi, kit.clamp, kit.ease

    -- Angle from an interval [lo, hi], as an unsigned distance in radians.
    local function outside(angle, lo, hi)
        local mid, half = (lo + hi) / 2, (hi - lo) / 2
        local d = math.abs((angle - mid + pi) % (2 * pi) - pi)
        return math.max(0, d - half)
    end

    function kit.vineWhip(o)
        o = o or {}
        local hw, hh = kit.half()
        local px, py = o.x or 0, o.y or -hh - 4
        local length = o.length or 2 * hh - 22
        local from, to = o.from or pi - 0.12, o.to or 0.12
        local lead, time, hold = o.lead or 0.9, o.time or 0.6, o.hold or 0.15
        local back = o.back
        local life = time + hold + (back and time or 0)
        local function angleAt(t)
            if t < time then return from + (to - from) * ease(t / time) end
            if not back or t < time + hold then return to end
            return to + (from - to) * ease((t - time - hold) / time)
        end
        local function lash(ob, t)
            local angle = angleAt(t)
            ob.p.MoveTo(px + ob.r * math.cos(angle), py + ob.r * math.sin(angle))
            ob.p.sprite.rotation = math.deg(angle) - 90
        end
        local function lie(ob) lash(ob, 0) end
        for r = 12, length, 9 do
            local tip = r + 9 > length
            local ob = kit.put(tip and kit.art.hook or kit.art.briar, px + r * math.cos(from), py + r * math.sin(from),
                               lead, life, {motion = lash, preview = lie, danger = "root", rotation = math.deg(from) - 90})
            ob.r = r
        end
        local root = kit.put(kit.art.knot, px, py, 0, lead + life, {scale = 1.6, liveAlpha = 0.9})
        root.p.sprite.color32 = kit.pale
        -- The tip's path.
        local points, steps = {}, math.max(4, math.ceil(math.abs(to - from) * length / 14))
        for k = 0, steps do
            local angle = from + (to - from) * k / steps
            points[#points + 1] = {px + length * math.cos(angle), py + length * math.sin(angle)}
        end
        kit.dots(0, lead, points)
        local lo, hi = math.min(from, to), math.max(from, to)
        local hx, hy = kit.heart()
        local gx, gy = kit.safest(function(x, y)
            local r = math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
            if r > length + 16 then return true end
            return r > 8 and outside(math.atan(y - py, x - px), lo, hi) * r > 18
        end, hx, hy)
        if gx then kit.guide(0, lead + life, function() return gx, gy end) end
        Audio.PlaySound("Warning", 0.32)
        return lead, lead + life
    end

    function kit.petalStorm(o)
        o = o or {}
        local cx, cy = o.x or 0, o.y or 0
        local hx, hy = kit.heart()
        local lane = o.lane or math.atan(hy - cy, hx - cx)
        local width = (o.width or 0.85) * kit.flowerSlack
        local turn, spin = o.turn or 0, o.spin or 0.9
        local speed, beat = o.speed or 70, o.beat or 0.24
        local count = o.count or (a.breach and 14 or 18)
        local lead, time = o.lead or 0.9, o.time or 2.4
        local R0 = kit.farthest(cx, cy) + 10
        local inner = 16
        local fall = (R0 - inner) / speed
        local function spiral(ob, t)
            local r, angle = R0 - speed * t, ob.angle + spin * t
            ob.p.MoveTo(cx + r * math.cos(angle), cy + r * math.sin(angle))
        end
        local rings = math.floor(time / beat)
        for k = 0, rings do
            local s = k * beat
            local first = lane + turn * s + width / 2
            for i = 0, count - 1 do
                local angle = first + i * (2 * pi - width) / (count - 1)
                local edge = i == 0 or i == count - 1
                local ob = kit.put(kit.art.seed, cx + R0 * math.cos(angle), cy + R0 * math.sin(angle), lead + s, fall,
                                   {motion = spiral, danger = "root", period = 0.12, show = k == 0 and lead or 0,
                                    color = edge and kit.pale or nil})
                ob.angle = angle
            end
        end
        -- The eye: a bud that pricks, so the middle is no shelter.
        kit.put(kit.art.pod, cx, cy, lead, time + fall, {danger = "root", period = 0.2})
        -- The lane as it will lie once the first petals reach the eye.
        local points = {}
        for r = inner + 8, R0, 11 do
            local angle = lane + spin * (R0 - r) / speed
            points[#points + 1] = {cx + r * math.cos(angle), cy + r * math.sin(angle)}
        end
        kit.dots(0, lead + 0.6, points)
        -- The bot sits in the lane at a fixed distance from the eye.
        local d = clamp(math.sqrt((hx - cx) ^ 2 + (hy - cy) ^ 2), 44, 70)
        kit.guide(0, lead + time + fall, function(t)
            local s = math.max(0, math.min(time, t - lead - (R0 - d) / speed))
            local angle = lane + turn * s + spin * (R0 - d) / speed
            return kit.inside(cx + d * math.cos(angle), cy + d * math.sin(angle), 4)
        end)
        Audio.PlaySound("Warning", 0.32)
        return lead, lead + time + fall
    end

    function kit.seedRing(o)
        o = o or {}
        local hw, hh = kit.half()
        local fx, fy = kit.aim(10)
        -- Cast during a squeeze, the ring is laid on the box being closed to
        -- (o.box = {w, h}, round the same centre), so it stays inside it.
        if o.box then
            hw, hh = o.box[1] / 2, o.box[2] / 2
            fx, fy = clamp(Player.x, -hw + 19, hw - 19), clamp(Player.y, -hh + 19, hh - 19)
        end
        fx, fy = o.x or fx, o.y or fy
        local gap = o.gap
        if not gap then
            gap = (math.abs(fx) < 20 and math.abs(fy) < 20) and pi / 2 or math.atan(-fy, -fx)
        end
        local width = (o.width or 0.9) * kit.flowerSlack
        local lead, time = o.lead or 0.9, o.time or 1.25
        local stop, hold, after = o.stop or 0, o.hold or 0, o.after or 0.6
        -- Distance from the focus to the wall (3 px inside it) along an angle.
        local function wall(angle)
            local dx, dy = math.cos(angle), math.sin(angle)
            local tx = dx > 0 and (hw - 3 - fx) / dx or dx < 0 and (-hw + 3 - fx) / dx or math.huge
            local ty = dy > 0 and (hh - 3 - fy) / dy or dy < 0 and (-hh + 3 - fy) / dy or math.huge
            return math.min(tx, ty)
        end
        local close = time
        local life = stop > 0 and close + hold + after or close
        local spec = kit.ring{x = fx, y = fy, lead = lead, life = life, gapAt = gap, gapHalf = width / 2,
            base = wall, spacing = 13, image = kit.art.seed, period = 0.12, danger = "root", edge = kit.pale,
            distance = function(t, base)
                if stop <= 0 then return base * (1 - clamp(t / close, 0, 1)) end
                local d = math.max(stop, base * (1 - clamp(t / close, 0, 1)))
                if t <= close + hold then return d end
                return stop * (1 - clamp((t - close - hold) / after, 0, 1))
            end}
        local knot = kit.put(kit.art.knot, fx, fy, 0, lead + life, {scale = 1.5, pulse = true})
        knot.p.sprite.color32 = kit.pale
        local out = math.min(wall(gap) - 10, 74)
        local points = {}
        for r = 12, out, 9 do points[#points + 1] = {fx + r * math.cos(gap), fy + r * math.sin(gap)} end
        kit.dots(0, lead, points)
        if o.guide ~= false then
            local gx, gy = fx + out * math.cos(gap), fy + out * math.sin(gap)
            gx, gy = clamp(gx, -hw + 11, hw - 11), clamp(gy, -hh + 11, hh - 11)
            kit.guide(0, lead + life, function() return gx, gy end)
        end
        Audio.PlaySound("Warning", 0.32)
        return lead, lead + life, spec
    end
end
