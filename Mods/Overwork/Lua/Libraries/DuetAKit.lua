-- DuetAKit: the moves batch A's phase 2.5 duets (afterimage, vents, hedge,
-- switchback) add to the toolkit (Libraries/DuetKit.lua). Times are wave
-- seconds, positions box-relative, and every move returns live, done, like
-- the kit's own:
--
--     local kit = require("DuetKit")(a)
--     local A = require("DuetAKit")(kit, a)
--
-- A.ghost(x, y, life)
--   An afterimage: a pale heart left where the heart was. It is pinned to
--   the screen, not to the box, so a box that slides away leaves it behind.
--   A.where(ghost) is its place in the box now. Not a hazard.
-- A.knot{x=, y=, delay=, life=0.45, show=0.4}
--   The thorn knot an afterimage turns into (draw it on A.where(ghost)).
--   While it warns it stays on the screen with its ghost; once live it
--   moves with the box, so a sliding box never drags it across the heart.
--   Tell: translucent for show. "root".
-- A.burst{x=, y=, n=10, speed=80, reach=130, aim=, lead=0.7, ghost=false}
--   Flowey's bud opens into a ring of n seeds flying out; one flies along
--   aim. Tell: the bud and the seeds round it, translucent. "root". With
--   ghost the seeds are pale ghost seeds that only the cyan dash crosses.
-- A.vent{x=, side="floor", lead=0.9, jet=0.5, speed=210, offsets={0}, offer=false}
--   A vent of Flowey's sprays thorns straight across the box from the floor
--   (or the ceiling) for jet seconds, one column per offset. Tell: the bud
--   on the rim and gold lines on the spray's edges. "root". With offer, a
--   yellow heart may shoot the bud before it opens and the spray never comes.
-- A.plugHedge{gap=, halfGap=17, speed=70, lead=1.0}
--   Flowey's hedge comes down from the ceiling with one opening at x = gap,
--   plugged by a bud. A yellow heart shoots the bud and the plug goes with
--   it; then the opening lets the heart through. Tell: the hedge waits
--   translucent under the ceiling. "root".
-- A.hedgeWall{from="left", gap=, halfGap=20, speed=130, lead=0.9}
--   Flowey's wall of briars crosses the box from one side with one opening
--   at height gap (pale briars at its edges). Tell: the wall waits
--   translucent at its side. "root".
-- A.fencedThrust{y=, half=24, lead=0.95, strike=1.2, from=1, budX=}
--   Flowey fences the heart's row with two closed hedges (y +- half); a bud
--   sits in the upper hedge at x = budX. Once the hedges stand, the king's
--   trident runs down the lane from side `from` (-1 left, 1 right) and its
--   wake burns the whole lane. A yellow heart shoots the bud and the thrust
--   (its gold line, lance and wake) goes with it; nothing else saves it.
--   Tell: the hedges and the bud translucent for lead, then the gold line
--   for strike. "root" hedges, "trident" lance, "fire" wake. Returns live,
--   done and the bud.
-- A.vine{x=, y=, length=, angle=function(t), life=, lead=0.95, ghost=false, path=}
--   One of Flowey's vines rooted at x, y, its pieces along angle(t) (radians;
--   angle(0) while it warns) for life seconds after lead. With ghost it is a
--   pale vine only the cyan dash crosses, and its root is a thorn bud the
--   heart cannot stand on. Tell: the vine lies translucent at its first
--   angle and pale dots trace path (points {x, y}) for lead. "root".
--   A.spin(spec, x, y, t) for a turning vine: seconds after t until it next
--   sweeps over x, y (spec.omega rad/s, spec.start its angle when live).
-- A.sign(x, y, life, delay)
--   The toolkit's warning sign (kit.art.sign), pulsing gold at x, y for life
--   seconds: for an attack that would otherwise come in unannounced.
-- A.frontSign(dir, vertical, life) / A.thrustSign(at, vertical, dir, life)
--   The sign where a cyan front (a.dashFront) or a lance (kit.thrust) will
--   come in, for the length of its warning.
-- A.quiet(move, spec)
--   Casts a kit move without the route-bot guide it would publish. The bot
--   never fires while it follows a guide, so the yellow phrases guide it
--   themselves and step aside when the heart is under a bud.
-- A.swing(kind, lead, hold)
--   The king's coloured swing (Libraries/ColoredSwing.lua) with its
--   collision: "still" (cyan) hits a heart that moves while the crescent is
--   over the box, "move" (orange) one that does not. Only over a red heart.
return function(kit, a)
    local A = {}
    local pi, clamp = kit.pi, kit.clamp
    local thorn = "asgore_phase2/thorn"
    local function still() end
    local function linear(o, t) o.p.MoveTo(o.x + o.vx * t, o.y + o.vy * t) end

    function A.ghost(x, y, life)
        local o = a.place("ut-heart", x, y, 0, life, function(o, t)
            o.p.sprite.alpha = 0.38 + 0.30 * math.abs(math.sin(t * 6))
        end)
        o.p.sprite.color32 = kit.pale
        o.p.sprite.Scale(0.9, 0.9)
        Audio.PlaySound("blink", 0.30)
        return o
    end
    function A.where(o) return o.p.x, o.p.y end

    local function settle(s)
        if not s.settled then s.x, s.y, s.settled = s.p.x, s.p.y, true end
        s.p.MoveTo(s.x, s.y)
    end
    function A.knot(o)
        local life, show = o.life or 0.45, o.show or 0.4
        for i = 0, 4 do
            local dx, dy = 0, 0
            if i > 0 then
                local angle = pi / 4 + (i - 1) * pi / 2
                dx, dy = 6 * math.cos(angle), 6 * math.sin(angle)
            end
            kit.put(kit.art.seed, o.x + dx, o.y + dy, o.delay, life,
                    {motion = settle, preview = still, danger = "root", period = 0.12, show = show, scale = 1.1,
                     color = i == 0 and kit.pale or nil})
        end
        return o.delay, o.delay + life
    end

    function A.burst(o)
        local lead, n, speed = o.lead or 0.7, o.n or 10, o.speed or 80
        local life = (o.reach or 130) / speed
        local bud = kit.put(kit.art.pod, o.x, o.y, 0, lead, {period = lead / 3})
        bud.p.sprite.loopmode = "ONESHOT"
        for i = 0, n - 1 do
            local angle = (o.aim or 0) + 2 * pi * i / n
            local dx, dy = math.cos(angle), math.sin(angle)
            local seed = kit.put(kit.art.seed, o.x + 8 * dx, o.y + 8 * dy, lead, life,
                                 {motion = linear, danger = "root", period = 0.12, show = 0.45})
            seed.vx, seed.vy = speed * dx, speed * dy
            if o.ghost and a.soulA then a.soulA.ghost(seed) end
        end
        Audio.PlaySound("Warning", 0.30)
        return lead, lead + life
    end

    function A.vent(o)
        local hw, hh = kit.half()
        local up = o.side == "ceiling" and -1 or 1
        local edge = -up * (hh - 7)
        local lead, jet = o.lead or 0.9, o.jet or 0.5
        local speed, beat = o.speed or 210, o.beat or 0.065
        local offsets = o.offsets or {0}
        local flight = (2 * hh + 6) / speed
        local bud = kit.put(kit.art.pod, o.x, edge, 0, lead, {period = lead / 3, rotation = up > 0 and 0 or 180})
        bud.p.sprite.loopmode = "ONESHOT"
        local petals = {}
        local steps = math.max(1, math.floor(jet / beat + 0.5))
        local function rise(s, t) s.p.MoveTo(s.x, s.y + up * speed * t) end
        for k = 0, steps - 1 do
            for _, off in ipairs(offsets) do
                petals[#petals + 1] = kit.put(thorn, o.x + off, edge, lead + k * beat, flight,
                                              {motion = rise, danger = "root", rotation = up > 0 and 0 or 180,
                                               show = k == 0 and 0.45 or 0})
            end
        end
        local lo, hi = math.huge, -math.huge
        for _, off in ipairs(offsets) do lo, hi = math.min(lo, off), math.max(hi, off) end
        local tell = kit.tell(0, lead)
        if hi - lo < 1 then tell.bar(o.x + lo, 0, 2, 2 * hh)
        else
            tell.bar(o.x + lo - 5, 0, 2, 2 * hh)
            tell.bar(o.x + hi + 5, 0, 2, 2 * hh)
        end
        -- A shot bud takes its petals and its gold lines with it.
        if o.offer and a.soulA then
            local parts = {tell.host}
            for _, petal in ipairs(petals) do parts[#parts + 1] = petal end
            a.soulA.offer(bud, parts)
        end
        Audio.PlaySound("Warning", 0.28)
        return lead, lead + (steps - 1) * beat + flight, bud
    end

    function A.plugHedge(o)
        local hw, hh = kit.half()
        local gap, half = o.gap, (o.halfGap or 17) * kit.flowerSlack
        local speed, lead = o.speed or 70, o.lead or 1.0
        local top = hh - 5
        local time = (2 * hh) / speed
        local function fall(s, t) s.p.MoveTo(s.x, s.y - speed * t) end
        for x = -hw + 5, hw - 5, 10 do
            local d = math.abs(x - gap)
            if d >= half then
                kit.put(kit.art.briar, x, top, lead, time, {motion = fall, danger = "root", rotation = 180,
                        color = d < half + 10 and kit.pale or nil})
            end
        end
        local plug = {}
        for x = gap - half + 6, gap + half - 6, 9 do
            if math.abs(x - gap) > 6 then
                plug[#plug + 1] = kit.put(kit.art.briar, x, top, lead, time, {motion = fall, danger = "root", rotation = 180})
            end
        end
        local bud = kit.put(kit.art.pod, gap, top, lead, time, {motion = fall, danger = "root", period = 0.2})
        if a.soulA then a.soulA.offer(bud, plug) end
        Audio.PlaySound("Warning", 0.30)
        local hedge = {bud = bud}
        function hedge.y(tc) return top - speed * math.max(0, tc - lead) end
        return lead, lead + time, hedge
    end

    function A.hedgeWall(o)
        local hw, hh = kit.half()
        local dir = o.from == "right" and -1 or 1
        local half = (o.halfGap or 20) * kit.flowerSlack
        local speed, lead = o.speed or 130, o.lead or 0.9
        local edge = -dir * (hw - 6)
        local time = (2 * hw) / speed
        local function run(s, t) s.p.MoveTo(s.x + dir * speed * t, s.y) end
        for y = -hh + 4, hh - 4, 9 do
            local d = math.abs(y - o.gap)
            if d >= half then
                kit.put(kit.art.briar, edge, y, lead, time, {motion = run, danger = "root",
                        rotation = dir > 0 and 270 or 90, color = d < half + 9 and kit.pale or nil})
            end
        end
        Audio.PlaySound("Warning_2", 0.30)
        local w = {}
        function w.x(tc) return edge + dir * speed * math.max(0, tc - lead) end
        return lead, lead + time, w
    end

    function A.vine(o)
        local lead, life = o.lead or 0.95, o.life
        local function lay(ob, t)
            local angle = o.angle(t)
            ob.p.MoveTo(o.x + ob.r * math.cos(angle), o.y + ob.r * math.sin(angle))
            ob.p.sprite.rotation = math.deg(angle) - 90
        end
        for r = 10, o.length, 9 do
            local tip = r + 9 > o.length
            local ob = kit.put(tip and kit.art.hook or kit.art.briar, o.x, o.y, lead, life,
                               {motion = lay, preview = function(ob) lay(ob, 0) end, danger = "root"})
            ob.r = r
            if o.ghost and a.soulA then a.soulA.ghost(ob) end
        end
        local root = kit.put(kit.art.pod, o.x, o.y, o.ghost and lead or 0, o.ghost and life or lead + life,
                             {danger = o.ghost and "root" or nil, period = 0.2, show = lead})
        if not o.ghost then root.liveAlpha = 0.9 end
        if o.path then kit.dots(0, lead, o.path) end
        Audio.PlaySound("Warning", 0.32)
        return lead, lead + life
    end
    function A.spin(spec, x, y, t)
        local phi = math.atan(y - spec.y, x - spec.x)
        local theta = spec.start + spec.omega * math.max(0, t - spec.lead)
        local wait = (((phi - theta) * (spec.omega > 0 and 1 or -1)) % (2 * pi)) / math.abs(spec.omega)
        return math.max(0, spec.lead - t) + wait
    end

    function A.sign(x, y, life, delay)
        local tell = kit.tell(delay or 0, life)
        local sign = tell.bar(x, y, 0.4, 0.4, kit.gold, 0, kit.art.sign)
        tell.alpha(function(t) return 0.55 + 0.45 * math.abs(math.sin(t * 9)) end)
        return sign
    end
    function A.frontSign(dir, vertical, life)
        local hw, hh = kit.half()
        if vertical then return A.sign(0, -dir * (hh - 14), life) end
        return A.sign(-dir * (hw - 12), 0, life)
    end
    function A.thrustSign(at, vertical, dir, life)
        local hw, hh = kit.half()
        if vertical then return A.sign(at, -dir * (hh - 14), life) end
        return A.sign(-dir * (hw - 12), at, life)
    end

    function A.fencedThrust(o)
        local hw, hh = kit.half()
        local half, lead, strike = o.half or 24, o.lead or 0.95, o.strike or 1.2
        local y, from = o.y, o.from or 1
        local dir = -from
        local speed = 300
        local start = -dir * (hw + 22)
        local time = (2 * hw + 44) / speed
        local wake = 0.35
        local hold = strike + time + wake + 0.1
        local budX = o.budX
        for f = -1, 1, 2 do
            for x = -hw + 4, hw - 4, 10 do
                if not (f == 1 and math.abs(x - budX) < 8) then
                    kit.put(kit.art.briar, x, y + f * half, lead, hold, {danger = "root", rotation = 90})
                end
            end
        end
        local bud = kit.put(kit.art.pod, budX, y + half, lead, hold, {danger = "root", period = 0.2, scale = 1.15})
        bud.p.sprite.color32 = kit.pale
        local parts = {}
        parts[#parts + 1] = kit.put("px", 0, y, lead, strike, {scale = {2 * hw, 2}, color = kit.gold, pulse = true})
        local lance = kit.put(kit.art.lance, start, y, lead + strike, time,
                              {motion = linear, danger = "trident", rotation = dir > 0 and 270 or 90})
        lance.vx, lance.vy = dir * speed, 0
        parts[#parts + 1] = lance
        local width = 2 * half - 16
        for row = 0, 2 do
            local off = -width / 2 + width * row / 2
            for along = -hw + 6, hw - 6, 12 do
                parts[#parts + 1] = kit.put(kit.art.ember, along, y + off, lead + strike + (along - start) * dir / speed,
                                            wake, {danger = "fire", scale = 0.8, show = 0})
            end
        end
        if a.soulA then a.soulA.offer(bud, parts) end
        kit.after(lead, function()
            a.cue("king", strike + 0.5)
            a.throw(strike / kit.tempo, dir > 0 and "thrustRight" or "thrustLeft")
            Audio.PlaySound("Warning_2", 0.31)
        end)
        -- The lance comes in from off the box: a sign at its end of the lane.
        local sign = kit.tell(lead, strike)
        sign.bar(-dir * (hw - 12), y, 0.4, 0.4, kit.gold, 0, kit.art.sign)
        parts[#parts + 1] = sign.host
        Audio.PlaySound("Warning", 0.30)
        return lead, lead + hold, bud
    end

    function A.quiet(move, spec)
        local guide = kit.guide
        kit.guide = function() return {p = {isactive = false}} end
        local results = table.pack(pcall(move, spec))
        kit.guide = guide
        if not results[1] then error(results[2], 2) end
        return table.unpack(results, 2, results.n)
    end

    function A.swing(kind, lead, hold)
        local hw, hh = kit.half()
        local plate = a.place("px", 0, 0, lead, hold, nil, "trident")
        plate.p.sprite.Scale(2 * hw, 2 * hh)
        plate.p.SetVar("barrierStroke", kind)
        -- The crescent shows the strike; the box itself stays clear.
        plate.previewAt, plate.liveAlpha = plate.start, 0
        a.swing(kind, lead, hold)
        return lead, lead + hold
    end

    return A
end
