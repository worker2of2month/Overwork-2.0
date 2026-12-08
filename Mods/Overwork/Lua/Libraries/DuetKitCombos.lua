-- DuetKit combos: ready phrases in which one partner sets up the other.
-- Like every kit move they never wait and return live, done (wave seconds).
-- The duet cues the partner who opens; a combo cues the hand-off itself.
--
-- kit.fencedLane{y=, half=24, gaps={upper x, lower x}, gapWidth=34, dir=1, lead=0.9, strike=0.85}
--   Flowey fences the heart's row with two hedges of briars (y +- half) across
--   the box, each with one gap (pale edges); once they turn live the king
--   thrusts his trident down the lane, and its wake burns the whole lane.
--   Tell: the hedges grow translucent for lead, then the gold line of the
--   thrust for strike. Dodge: walk along the lane to a gap and step out
--   before the lance. Danger: "root" hedges, "trident" lance, "fire" wake.
--   Pairs with red, yellow; orange only with wide gaps. Keep the lane away
--   from the walls (the default keeps 30 px beyond each hedge).
-- kit.kindledVines{vertical=false, lanes=, count=3, spacing=44/72, amp=12, wave=88, grow=0.8, lead=0.55, travel=0.6, hold=0.6}
--   Flowey lays wavy vines across the box; they grow in from one end over
--   grow (translucent) and turn live. Then the king's embers fall on their
--   ends and fire runs along them in travel seconds: each vine becomes a
--   wall of fire, twice its width, for hold. Dodge: stay in the middle of a
--   cell between vines. Danger "root", then "fire". Pairs with red, yellow,
--   purple (horizontal vines between the rails' rows only if spaced for them).
-- kit.cage{x=, y=, radius=50, gap=, width=1.0, lead=0.9, close=1.0, speed=105, after=0.7}
--   Flowey's seeds close in from the walls and halt in a cage of the given
--   radius round the heart, with one opening; the king's bell then rings out
--   from the cage's centre with its exit in the cage's opening. Stand in the
--   opening as the bell's rim passes, follow the rim out before the cage
--   closes on its centre. Danger "root" (cage) and "fire" (bell).
return function(kit, a)
    local pi, clamp = kit.pi, kit.clamp

    function kit.fencedLane(o)
        o = o or {}
        local hw, hh = kit.half()
        local half = o.half or 24
        local room = math.max(0, hh - half - 30)
        local y = clamp(o.y or Player.y, -room, room)
        local gapWidth = (o.gapWidth or 34) * kit.flowerSlack
        local side = Player.x > 0 and 1 or -1
        local gaps = o.gaps or {-side * hw * 0.55, side * hw * 0.75}
        local lead, strike = o.lead or 0.9, o.strike or 0.85
        local thrustTime = (2 * hw + 44) / 300 + 0.35
        local hold = 0.10 + strike + thrustTime + 0.20
        for f, gx in ipairs(gaps) do
            local fy = y + (f == 1 and half or -half)
            for x = -hw + 4, hw - 4, 10 do
                local d = math.abs(x - gx)
                if d >= gapWidth / 2 then
                    local edge = d < gapWidth / 2 + 10
                    kit.put(kit.art.briar, x, fy, lead, hold, {danger = "root", rotation = 90,
                            color = edge and kit.pale or nil})
                end
            end
        end
        Audio.PlaySound("Warning", 0.30)
        -- The king answers once the hedges stand.
        kit.after(lead + 0.10, function()
            a.cue("king", strike + 0.6)
            kit.thrust{at = y, dir = o.dir or 1, width = 2 * half - 16, lead = strike, guide = false}
        end)
        -- Bot: along the lane to the nearer gap, out through it, then stay out.
        kit.guide(0, lead + hold, function()
            local best, bx, bs = math.huge, nil, nil
            for f, gx in ipairs(gaps) do
                local fs = f == 1 and 1 or -1
                local d = math.abs(Player.x - gx)
                if d < best then best, bx, bs = d, gx, fs end
            end
            if math.abs(Player.y - y) < half - 3 then
                if best > 4 then return bx, y end
                return kit.inside(bx, y + bs * (half + 18), 2)
            end
            local out = Player.y > y and 1 or -1
            return kit.inside(Player.x, y + out * (half + 18), 2)
        end)
        return lead, lead + hold
    end

    function kit.kindledVines(o)
        o = o or {}
        local hw, hh = kit.half()
        local vertical = o.vertical
        local count = o.count or 3
        local spacing = o.spacing or (vertical and 72 or 44)
        local lanes = o.lanes
        if not lanes then
            lanes = {}
            for i = 1, count do lanes[i] = (i - (count + 1) / 2) * spacing end
        end
        local amp, wave = o.amp or 12, o.wave or 88
        local grow, lead, travel, hold = o.grow or 0.8, o.lead or 0.55, o.travel or 0.6, o.hold or 0.6
        local length = vertical and hh or hw
        local function across(n, along)
            return lanes[n] + amp * math.sin(2 * pi * along / wave + n * 0.6)
        end
        local steps = math.ceil(2 * length / 9)
        for n = 1, #lanes do
            local dir = n % 2 == 1 and 1 or -1
            for k = 0, steps do
                local progress = k / steps
                local along = -dir * length + dir * 2 * length * progress
                local u = across(n, along)
                local slope = amp * 2 * pi / wave * math.cos(2 * pi * along / wave + n * 0.6)
                local x, y = vertical and u or along, vertical and along or u
                local tangent = vertical and math.atan(1, slope) or math.atan(slope, 1)
                local burn = grow + lead + travel * progress
                kit.put(kit.art.briar, x, y, grow, burn - grow, {danger = "root", show = grow * (1 - progress),
                        rotation = math.deg(tangent) + 90})
                kit.put(kit.art.flame, x, y, burn, hold, {danger = "fire", scale = 1.15, period = 0.075, show = 0})
            end
            -- The king's ember falls on the vine's first end.
            local ex, ey = vertical and across(n, -dir * length) or -dir * length, vertical and -dir * length or across(n, -dir * length)
            local sx, sy = ex * 0.4, hh + 24
            local ember = kit.put(kit.art.ember, sx, sy, grow, lead, {motion = function(ob, t)
                local u = t / lead
                ob.p.MoveTo(sx + (ex - sx) * u, sy + (ey - sy) * u)
            end, show = 0, liveAlpha = 0.9, scale = 1.2})
            ember.p.sprite.rotation = math.deg(math.atan(ey - sy, ex - sx)) + 90
        end
        Audio.PlaySound("Warning", 0.30)
        kit.after(grow, function()
            a.cue("king", lead + travel)
            kit.cast(lead)
            Audio.PlaySound("toss", 0.30)
        end)
        kit.after(grow + lead, function() Audio.PlaySound("bwoar", 0.45) end)
        -- Bot: the middle of the cell the heart is in, at its own position along.
        local lx, ly = kit.limits()
        local wall = vertical and lx or ly
        kit.guide(0, grow + lead + travel + hold, function()
            local along = vertical and Player.y or Player.x
            local u = vertical and Player.x or Player.y
            local cuts = {-wall - 12}
            for n = 1, #lanes do cuts[#cuts + 1] = across(n, along) end
            cuts[#cuts + 1] = wall + 12
            table.sort(cuts)
            local best, target = math.huge, u
            for i = 1, #cuts - 1 do
                local lo, hi = cuts[i], cuts[i + 1]
                if hi - lo > 34 then
                    local mid = clamp((lo + hi) / 2, -wall + 2, wall - 2)
                    if math.abs(mid - u) < best then best, target = math.abs(mid - u), mid end
                end
            end
            if vertical then return target, Player.y end
            return Player.x, target
        end)
        return grow, grow + lead + travel + hold
    end

    function kit.cage(o)
        o = o or {}
        local hw, hh = kit.half()
        local R = o.radius or 50
        local fx, fy = kit.aim(0)
        fx = clamp(o.x or fx, -math.max(0, hw - R - 10), math.max(0, hw - R - 10))
        fy = clamp(o.y or fy, -math.max(0, hh - R - 10), math.max(0, hh - R - 10))
        local gap = o.gap or (fx > 0 and pi or 0)
        local lead, close = o.lead or 0.9, o.close or 1.0
        local speed = o.speed or 105
        local bellLead = lead + close + 0.2
        local hold = 0.2 + (R + 40 - 18) / speed + 0.1
        local _, cageDone = kit.seedRing{x = fx, y = fy, gap = gap, width = o.width or 1.0, lead = lead, time = close,
                                         stop = R, hold = hold, after = o.after or 0.7, guide = false}
        a.cue("flower", lead + close)
        kit.after(lead + close - 0.6, function() a.cue("king", 1.6) end)
        local _, bellDone, bell = kit.bell{x = fx, y = fy, exit = gap, turn = 0, speed = speed, lead = bellLead,
                                           gapHalf = 0.55, guide = false}
        -- Bot: in the opening at 38 px until the rim passes, then out behind the rim.
        local inner = math.min(38, R - 12)
        kit.guide(0, math.max(cageDone, bellDone), function(t)
            local rim = bell.distance(t - bellLead)
            local d = inner
            if t > bellLead and rim > inner + 18 then d = clamp(rim - 22, inner, R + 22) end
            return kit.inside(fx + d * math.cos(gap), fy + d * math.sin(gap), 2)
        end)
        return lead, math.max(cageDone, bellDone)
    end
end
