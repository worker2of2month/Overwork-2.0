-- DuetKit: the king's magic and the first phase's echoes. Times are
-- wave-clock seconds; every move returns live, done (see DuetKit.lua).
--
-- kit.fireRing{x=0, y=0, from=20, to=<box corner>, speed=105, time=, gap=0.75, at=, spin=0, lead=0.9}
--   A ring of embers round x, y whose radius runs from `from` to `to` at a
--   steady speed: it expands when to > from, closes in when to < from. One
--   opening, gap radians wide (gold embers at its edges), at angle `at`
--   (default: a quarter turn from the heart), turning spin rad/s. Tell: the
--   ring waits translucent at its first radius for lead (an expanding one
--   with a warning sign at its centre). Danger "fire".
--   Dodge: be in the opening when the rim passes, 40 px or more from the
--   centre (the opening narrows towards it; an expanding ring spares a heart
--   inside `from`). Pairs with red, yellow, orange; a contracting ring suits
--   a squeezed box. Do not overlap another ring or the bell: two openings to
--   line up at once is a guess.
-- kit.groundWave{dir=1, side="bottom", height=46, speed=140, lead=0.9}
--   A crest of fire height px tall runs along the floor (or the ceiling) from
--   one wall to the other, leaving low flames for 0.3 s behind it. Tell: a
--   gold line across the box at the crest's height, a fire sign at the wall
--   it starts from. Danger "fire". Dodge: stay above the line while it
--   passes. Pairs with red, yellow, orange (slide above the line); a wide
--   strip box makes it a long run. Not with hazards that pin the heart low.
-- kit.columns{xs={heart x}, side="bottom", width=18, lead=0.9, hold=0.55, stagger=0}
--   Columns of fire erupt from the floor (or ceiling) through the whole box at
--   each x, in turn if stagger > 0. Tell: a gold mark glows on the floor for
--   lead, a warning sign over the column nearest the heart; the column shows
--   translucent for its last 0.3 s. Danger "fire".
--   Keep 34 px or more between columns. Pairs with every heart that can move
--   sideways (red, yellow, orange, purple rails). Not under a ceiling attack
--   that leaves no column-free space.
-- kit.thrust{at=, vertical=false, dir=1, width=0, lead=0.95}
--   The king's trident runs down a lane (a row, or a column with vertical;
--   dir -1 comes down from the top) at 300 px/s. Tell: a gold line on the
--   lane, a warning sign where it enters, the king's windup. width > 0 burns that width of the lane behind
--   the lance for 0.35 s. Danger "trident", wake "fire". Pairs with any heart.
-- kit.furrows{vertical=true, count=3, spacing=62/40, at=, lanes=, dir=1, lead=1.0, travel=0.55, hold=0.45}
--   The first phase's furrows: through the warning the trident carves 2-3
--   parallel furrows across the box, one after another (a lance drags along
--   each, leaving a grey scratch); then fire runs along all of them in
--   travel seconds and burns for hold. Lanes centre on the heart unless given.
--   Danger "fire". Dodge: stand between furrows. Pairs with red, yellow,
--   orange (circle inside a lane), purple (vertical furrows across the rails).
-- kit.bell{x=, y=, corner=1, exit=, turn=0.45, speed=120, gapHalf=0.40, lead=0.85}
--   The first phase's toll: a bell of fire rings out from near a corner
--   (corner 1-4: bottom-left, top-right, top-left, bottom-right) or from x, y,
--   with one exit (gold tips) that turns by `turn` radians as it expands.
--   Tell: the small ring at the bell's mouth for lead, with a warning sign
--   in it, then a toll and a shake. Danger "fire". Dodge: follow the exit as the rim reaches you.
--   Pairs with red, yellow, orange. Not with another ring at the same time.
-- kit.wall{from="left", gap=, halfGap=22, drift=0, speed=120, lead=0.9}
--   The first phase's vise: a wall of fire crosses the box from one side
--   with an opening at gap (default: 40 px aside from the heart), drifting by
--   `drift` as it goes. Tell: the wall waits translucent at its wall with
--   runes on it and a warning sign beside the opening. Danger "fire". Pairs with red, yellow, orange.
-- kit.closingWalls{axis="x", gaps={g1, g2}, stagger=0.6, halfGap=22, speed=120, lead=0.9}
--   Two walls close in from opposite sides (axis "x": left and right; "y":
--   bottom and top), the second stagger seconds later, each with its own
--   opening: slip through the first, then shift to the second. Both show at
--   once in the warning. Danger "fire". Pairs with red, yellow; orange with
--   halfGap 30 or more. Walls of either kind: not with a ring or the bell.
-- fireRing, thrust and bell take guide=false, for phrases that guide the
-- route bot themselves (DuetKitCombos).
return function(kit, a)
    local pi, clamp, ease = kit.pi, kit.clamp, kit.ease
    local function linear(o, t) o.p.MoveTo(o.x + o.vx * t, o.y + o.vy * t) end

    function kit.fireRing(o)
        o = o or {}
        local hx, hy = kit.heart()
        local x, y = o.x or 0, o.y or 0
        local from = o.from or 20
        local to = o.to or kit.farthest(x, y) + 12
        local speed = o.speed or 105
        local lead = o.lead or 0.9
        local time = o.time or math.abs(to - from) / speed
        local at = o.at or math.atan(hy - y, hx - x) + pi / 2
        local spin = o.spin or 0
        local spec = kit.ring{x = x, y = y, lead = lead, life = time, gapAt = at,
            gapHalf = (o.gap or 0.75) * kit.slack / 2, radius = math.max(from, to), spacing = 11,
            distance = function(t) return from + (to - from) * clamp(t / time, 0, 1) end,
            twist = function(t) return spin * t end,
            image = kit.art.ember, period = 0.11, scale = 0.8, danger = "fire", edge = kit.gold,
            rotate = to > from and "out" or "in", stride = true}
        local d = clamp(math.sqrt((hx - x) ^ 2 + (hy - y) ^ 2), 40, 80)
        if o.guide ~= false then kit.ringGuide(spec, d) end
        kit.cast(lead)
        -- An expanding ring sweeps the whole box: a sign at its centre.
        if to > from then kit.sign(x, y, lead) end
        Audio.PlaySound("Warning", 0.30)
        return lead, lead + time, spec
    end

    function kit.groundWave(o)
        o = o or {}
        local hw, hh = kit.half()
        local dir = o.dir or 1
        local up = o.side == "top" and -1 or 1
        local floor = -up * hh
        local height = o.height or 46
        local speed = o.speed or 140
        local lead = o.lead or 0.9
        local x0 = -dir * (hw + 12)
        local time = (2 * hw + 24) / speed
        local function run(ob, t) ob.p.MoveTo(ob.x + dir * speed * t, ob.y) end
        -- The crest, and a shoulder at about half its height just behind it.
        local rows = math.max(2, math.ceil((height - 8) / 10))
        for j = 0, rows - 1 do
            local y = floor + up * (7 + (height - 14) * j / (rows - 1))
            kit.put(kit.art.flame, x0, y, lead, time, {motion = run, danger = "fire", scale = 0.92, period = 0.075,
                                                       rotation = up > 0 and 0 or 180})
        end
        for j = 0, math.floor((height * 0.55 - 7) / 10) do
            kit.put(kit.art.flame, x0 - dir * 11, floor + up * (7 + 10 * j), lead, time,
                    {motion = run, danger = "fire", scale = 0.80, period = 0.075, rotation = up > 0 and 0 or 180})
        end
        -- Low flames light along the floor as the crest passes.
        for x = -hw + 6, hw - 6, 12 do
            local reach = (x - x0) * dir / speed
            kit.put(kit.art.ember, x, floor + up * 5, lead + reach, 0.30,
                    {danger = "fire", scale = 0.75, show = 0, rotation = up > 0 and 0 or 180})
        end
        local tell = kit.tell(0, lead + time)
        tell.bar(0, floor + up * height, 2 * hw, 2)
        tell.alpha(function(t)
            if t > lead then return 0.35 * (1 - clamp((t - lead) / time, 0, 1)) end
            return 0.45 + 0.40 * math.abs(math.sin(t * 9))
        end)
        -- The sign where the crest enters, only until it does.
        kit.sign(x0 + dir * 26, floor + up * 16, lead)
        -- The bot keeps above the line until the crest has passed the heart.
        local safeY = floor + up * (height + 22)
        kit.guide(0, lead + time, function(t)
            local crest = x0 + dir * speed * math.max(0, t - lead)
            if dir * (Player.x - crest) < -24 then return nil end
            return kit.inside(Player.x, safeY, 2)
        end)
        kit.cast(lead)
        Audio.PlaySound("Warning_2", 0.30)
        return lead, lead + time + 0.30
    end

    function kit.columns(o)
        o = o or {}
        local hw, hh = kit.half()
        local xs = o.xs or {(kit.aim(14))}
        local up = o.side == "top" and -1 or 1
        local floor = -up * hh
        local lead, hold = o.lead or 0.9, o.hold or 0.55
        local stagger, width = o.stagger or 0, o.width or 18
        local rise = 0.14
        local rows = math.ceil(2 * hh / 12)
        for i, x in ipairs(xs) do
            local delay = lead + (i - 1) * stagger
            -- The mark is a wave object: the bot keeps off the column's foot.
            kit.put("px", x, floor + up * 2, 0, delay, {scale = {width + 4, 4}, color = kit.gold, pulse = true})
            for j = 0, rows - 1 do
                local start = delay + rise * j / rows
                local stop = delay + rise + hold - 0.10 * j / rows
                kit.put(kit.art.flame, x, floor + up * (6 + 12 * j), start, stop - start,
                        {danger = "fire", scale = width / 16, period = 0.075, show = rise * j / rows + 0.30,
                         rotation = up > 0 and 0 or 180})
            end
        end
        local hx, hy = kit.heart()
        local gx, gy = kit.safest(function(px)
            for _, x in ipairs(xs) do if math.abs(px - x) < width / 2 + 16 then return false end end
            return true
        end, hx, hy)
        local done = lead + (#xs - 1) * stagger + rise + hold
        if gx then kit.guide(0, done, function() return gx, gy end) end
        kit.cast(lead)
        -- A column erupts through the whole box: a sign over the foot of the
        -- one nearest the heart, until the column itself starts to show.
        local near, at = 1, nil
        for i, x in ipairs(xs) do
            if not at or math.abs(x - hx) < math.abs(at - hx) then near, at = i, x end
        end
        if at then kit.sign(at, floor + up * 16, lead + (near - 1) * stagger - 0.25) end
        Audio.PlaySound("Warning", 0.30)
        return lead, done
    end

    function kit.thrust(o)
        o = o or {}
        local hw, hh = kit.half()
        local vertical = o.vertical
        local dir = o.dir or (vertical and -1 or 1)
        local at = o.at or (vertical and Player.x or Player.y)
        local lead, width = o.lead or 0.95, o.width or 0
        local speed = 300
        local half = vertical and hh or hw
        local start = -dir * (half + 22)
        local time = (2 * half + 44) / speed
        local guide = kit.put("px", vertical and at or 0, vertical and 0 or at, 0, lead,
                              {scale = vertical and {2, 2 * hh} or {2 * hw, 2}, color = kit.gold, pulse = true})
        local lance = kit.put(kit.art.lance, vertical and at or start, vertical and start or at, lead, time,
                              {motion = linear, danger = "trident",
                               rotation = vertical and (dir > 0 and 0 or 180) or (dir > 0 and 270 or 90)})
        lance.vx, lance.vy = vertical and 0 or dir * speed, vertical and dir * speed or 0
        local wake = 0
        if width > 0 then
            wake = 0.35
            local rows = math.max(1, math.floor(width / 11))
            for r = 0, rows do
                local off = -width / 2 + width * r / rows
                for along = -half + 6, half - 6, 12 do
                    local ignite = lead + (along - start) * dir / speed
                    kit.put(kit.art.ember, vertical and at + off or along, vertical and along or at + off, ignite, wake,
                            {danger = "fire", scale = 0.8, show = 0})
                end
            end
        end
        local style = vertical and "drive" or (dir > 0 and "thrustRight" or "thrustLeft")
        a.throw(lead / kit.tempo, style)
        -- The lance runs in from off the box: a sign where it enters.
        kit.sign(vertical and at or -dir * (hw - 12), vertical and -dir * (hh - 14) or at, lead)
        Audio.PlaySound("Warning_2", 0.31)
        local clear = width / 2 + 26
        if o.guide ~= false then kit.guide(0, lead + time + wake, function()
            local u = vertical and Player.x or Player.y
            if math.abs(u - at) >= clear then return nil end
            local lx, ly = kit.limits()
            local limit = vertical and lx or ly
            local side = u >= at and 1 or -1
            if math.abs(at + side * clear) > limit - 2 then side = -side end
            local target = at + side * clear
            if vertical then return target, Player.y end
            return Player.x, target
        end) end
        return lead, lead + time + wake
    end

    function kit.furrows(o)
        o = o or {}
        local hw, hh = kit.half()
        local vertical = o.vertical ~= false
        local count = o.count or 3
        local across = vertical and hw or hh
        local spacing = o.spacing or (vertical and 62 or 40)
        local lanes = o.lanes
        if not lanes then
            local hx, hy = kit.heart()
            local room = across - spacing * (count - 1) / 2 - 12
            local center = clamp(o.at or (vertical and hx or hy), -room, room)
            lanes = {}
            for i = 1, count do lanes[i] = center + (i - (count + 1) / 2) * spacing end
        end
        local dir = o.dir or 1
        local lead, travel, hold = o.lead or 1.0, o.travel or 0.55, o.hold or 0.45
        local half = vertical and hh or hw
        local steps = math.ceil(2 * half / 9)
        local carve = 0.62 * lead / #lanes
        local from = -dir * (half + 10)
        for n, lane in ipairs(lanes) do
            local carveAt = 0.08 + (n - 1) * carve
            -- A prong of the trident drags along the furrow: a warning only.
            kit.put(kit.art.lance, vertical and lane or from, vertical and from or lane, carveAt, carve,
                    {motion = function(ob, t)
                        local u = from + dir * (2 * half + 20) * t / carve
                        ob.p.MoveTo(vertical and lane or u, vertical and u or lane)
                    end, rotation = vertical and (dir > 0 and 0 or 180) or (dir > 0 and 270 or 90),
                     liveAlpha = 0.75, show = 0})
            for k = 0, steps do
                local progress = k / steps
                local along = -dir * half + dir * 2 * half * progress
                local x, y = vertical and lane or along, vertical and along or lane
                local carved = carveAt + carve * (along - from) * dir / (2 * half + 20)
                local burn = lead + travel * progress
                kit.put("px", x, y, carved, burn - carved, {scale = vertical and {2, 8} or {8, 2},
                        color = kit.dim, show = 0, liveAlpha = 0.85})
                kit.put(kit.art.flame, x, y, burn, hold, {danger = "fire", scale = 0.82, period = 0.075, show = 0})
            end
        end
        a.throw(lead / kit.tempo, "drive")
        Audio.PlaySound("trident_pickup", 0.45)
        kit.after(lead, function() Audio.PlaySound("hammerhit", 0.45) end)
        local hx, hy = kit.heart()
        local gx, gy = kit.safest(function(px, py)
            local u = vertical and px or py
            for _, lane in ipairs(lanes) do if math.abs(u - lane) < 20 then return false end end
            return true
        end, hx, hy)
        if gx then kit.guide(0, lead + travel + hold, function() return gx, gy end) end
        return lead, lead + travel + hold
    end

    function kit.bell(o)
        o = o or {}
        local hw, hh = kit.half()
        local x, y = o.x, o.y
        if not x then
            local corners = {{-1, -1}, {1, 1}, {-1, 1}, {1, -1}}
            local c = corners[o.corner or 1]
            x, y = c[1] * (hw - 34), c[2] * (hh - 28)
        end
        local exit = o.exit or math.atan(-y, -x) + 0.52
        local turn = o.turn or 0.45
        local speed = o.speed or 120
        local lead = o.lead or 0.85
        local reach = kit.farthest(x, y) + 14
        local time = (reach - 18) / speed
        local spec = kit.ring{x = x, y = y, lead = lead, life = time, gapAt = exit, gapHalf = (o.gapHalf or 0.40) * kit.slack,
            radius = reach, spacing = 10, image = kit.art.flame, period = 0.075, danger = "fire", edge = kit.gold,
            distance = function(t) return 18 + speed * math.max(0, t) end,
            twist = function(t) return turn * ease(t / math.max(0.3, time * 0.75)) end,
            size = function(d) return math.min(0.95, 0.45 + d * 0.004) end, stride = true, rotate = "out"}
        kit.after(lead, function()
            Audio.PlaySound("hammerhit", 0.6)
            Misc.ShakeScreen(4, 2, false)
        end)
        local hx, hy = kit.heart()
        if o.guide ~= false then kit.ringGuide(spec, clamp(math.sqrt((hx - x) ^ 2 + (hy - y) ^ 2), 42, 90)) end
        kit.cast(lead)
        -- The bell's rim sweeps the whole box: a sign at its mouth.
        kit.sign(x, y, lead)
        Audio.PlaySound("Warning", 0.40)
        return lead, lead + time, spec
    end

    -- One wall of fire with an opening. Returns live, done and the wall's
    -- course for guides: w.along(tc), w.gapAt(tc), tc = seconds since the cast.
    local function wall(o)
        local hw, hh = kit.half()
        local from = o.from or "left"
        local acrossX = from == "top" or from == "bottom"
        local dir = (from == "left" or from == "bottom") and 1 or -1
        local span, depth = acrossX and hw or hh, acrossX and hh or hw
        local halfGap = (o.halfGap or 22) * kit.slack
        local limit = span - halfGap - 10
        local soul = acrossX and Player.x or Player.y
        local gap = clamp(o.gap or soul + (soul > 0 and -1 or 1) * 40, -limit, limit)
        local finish = clamp(gap + (o.drift or 0), -limit, limit)
        local speed = o.speed or 120
        local lead = o.lead or 0.9
        local edge = -dir * (depth - 6)
        local time = (2 * depth + 6) / speed
        local angle = acrossX and (dir == 1 and 0 or 180) or -dir * 90
        local function slide(ob, t)
            local u = gap + (finish - gap) * ease(t / time) + ob.offset
            local along = edge + dir * speed * t
            ob.p.MoveTo(acrossX and u or along, acrossX and along or u)
        end
        local function rest(ob)
            local u = gap + ob.offset
            ob.p.MoveTo(acrossX and u or edge, acrossX and edge or u)
        end
        for side = -1, 1, 2 do
            local lip = kit.put(kit.art.lip, 0, 0, lead, time, {motion = slide, preview = rest, rotation = angle})
            lip.offset = side * halfGap
            lip.p.sprite.Scale(-side * (acrossX and dir or -dir), 1)
            local length = span - halfGap + math.max(-side * gap, -side * finish) + 8
            for i = 1, math.ceil(length / 16) do
                local tile = kit.put(kit.art.wall, 0, 0, lead, time,
                                     {motion = slide, preview = rest, rotation = angle, danger = "fire", period = 0.085})
                tile.offset = side * (halfGap + i * 16 - 8)
                if i % 2 == 1 then
                    local rune = kit.put(kit.art.rune, 0, 0, 0, lead, {motion = rest, preview = rest, rotation = angle})
                    rune.offset = tile.offset
                end
            end
        end
        -- The wall comes in from its side of the box: a sign on it, beside
        -- the opening on the heart's side.
        local aside = soul >= gap and 1 or -1
        local u = gap + aside * (halfGap + 18)
        if math.abs(u) > span - 12 then u = gap - aside * (halfGap + 18) end
        kit.sign(acrossX and u or -dir * (hw - 12), acrossX and -dir * (hh - 14) or u, lead)
        kit.after(lead, function() Audio.PlaySound("bwoar", 0.45) end)
        local w = {acrossX = acrossX, dir = dir, speed = speed}
        function w.along(tc) return edge + dir * speed * math.max(0, tc - lead) end
        function w.gapAt(tc) return gap + (finish - gap) * ease((tc - lead) / time) end
        return lead, lead + time, w
    end

    -- Guide through a set of walls: line up with the opening of whichever
    -- wall reaches the heart next, as it will be when it arrives.
    local function wallGuide(walls, life)
        kit.guide(0, life, function(tc)
            local best, bx, by = math.huge, nil, nil
            for _, w in ipairs(walls) do
                local u = w.acrossX and Player.y or Player.x
                local ahead = w.dir * (u - w.along(tc))
                if ahead > -14 then
                    local eta = math.max(0, ahead) / w.speed
                    if eta < best then
                        best = eta
                        local g = w.gapAt(tc + eta)
                        if w.acrossX then bx, by = g, Player.y else bx, by = Player.x, g end
                    end
                end
            end
            if bx then return kit.inside(bx, by, 2) end
        end)
    end

    function kit.wall(o)
        o = o or {}
        local live, done, w = wall(o)
        wallGuide({w}, done)
        kit.cast(live)
        Audio.PlaySound("Warning", 0.40)
        return live, done
    end

    function kit.closingWalls(o)
        o = o or {}
        local acrossX = o.axis == "y"
        local sides = acrossX and {"bottom", "top"} or {"left", "right"}
        local halfGap = (o.halfGap or 22) * kit.slack
        local hx, hy = kit.heart()
        -- The wall on the heart's side comes first; its opening is a little aside.
        local near = (acrossX and hy or hx) > 0 and 2 or 1
        local u = acrossX and hx or hy
        local g1 = o.gaps and o.gaps[1] or u + (u > 0 and -1 or 1) * 30
        local g2 = o.gaps and o.gaps[2] or g1 + (g1 > 0 and -1 or 1) * (2 * halfGap + 20)
        local lead, stagger = o.lead or 0.9, o.stagger or 0.6
        local l1, d1, w1 = wall{from = sides[near], gap = g1, halfGap = o.halfGap, speed = o.speed, lead = lead}
        local _, d2, w2 = wall{from = sides[3 - near], gap = g2, halfGap = o.halfGap, speed = o.speed, lead = lead + stagger}
        wallGuide({w1, w2}, math.max(d1, d2))
        kit.cast(lead)
        Audio.PlaySound("Warning", 0.40)
        return l1, math.max(d1, d2)
    end
end
