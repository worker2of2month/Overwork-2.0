-- Phase 2.5 duet: iris. Registered in Libraries/PhaseTwoDuets.lua.
-- The first phase's toll, then Flowey's iris. The king's bell rings out from
-- a corner and Flowey's vine lashes across the box (red, calm). Then the
-- king's toll ring closes on the heart: a warning sign rides over it while
-- it follows the heart, then it locks and shrinks, its one exit closing as it
-- goes, and the cyan heart dashes through its pale rim (or runs out of the
-- exit while it lasts); three rings, Flowey's seeds beside the second, so
-- that dash picks its way. The last rim's embers fly to the wall and become
-- one gate of fire for the orange heart; then Flowey's iris closes on it
-- twice, seeds from every wall with one opening to slide out through, the
-- king branding the heart's spot the second time. After an empty breath the
-- climax: the king's wall and Flowey's hedge (signs on its wall) set off
-- from opposite walls at once and cross in the middle, openings high and
-- low. Be well to one side before they meet: pass the nearer one's opening,
-- then swing to the other's.
--
-- Wave seconds (real = wave / 0.85), Normal, from the duet's start:
--   0.0  the bell (live 0.85, done 2.6); 2.7 the vine whip (live 0.9)
--   4.45 cyan; three toll rings, each locking 1.0 after it appears
--   9.6  orange; the gate (live 1.05 later), then the iris twice
--   15.95 empty breath
--   16.6 the climax: the wall and the hedge, live 0.97 later, meet in the middle
--   19.4 the end
-- Hard: a faster bell, the whip lashing back, quicker rings, a faster gate,
-- a quicker iris with a narrower opening, more brands, and the wall's
-- opening drifts as it crosses. Easy: two toll rings and slower walls.
local pi = math.pi

local profiles = {
    {bell = 140, rings = 2, ringLead = 1.10, flight = 0.95, wallSpeed = 125, halfGap = 30,
     iris = 1.25, irisWidth = 1.15, brands = 1, climaxSpeed = 140, drift = 0, seeds = false, whipBack = false},
    {bell = 150, rings = 3, ringLead = 1.00, flight = 0.85, wallSpeed = 140, halfGap = 30,
     iris = 1.10, irisWidth = 1.10, brands = 2, climaxSpeed = 160, drift = 0, seeds = true, whipBack = false},
    {bell = 160, rings = 3, ringLead = 0.92, flight = 0.80, wallSpeed = 150, halfGap = 29,
     iris = 0.95, irisWidth = 1.00, brands = 3, climaxSpeed = 165, drift = 14, seeds = true, whipBack = true}
}

return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local B = a.soulB
    local o = profiles[a.difficulty] or profiles[3]
    local side = kingFirst and 1 or -1
    local hw, hh = kit.half()

    -- 1. Red: the king's bell from the corner farthest from the heart.
    a.cue(kingFirst and "king" or "flower", 2.2)
    local corner
    if Player.x >= 0 then corner = Player.y >= 0 and 1 or 3 else corner = Player.y >= 0 and 4 or 2 end
    local _, bellOut = kit.bell{corner = corner, speed = o.bell, lead = 0.85}
    a.wait(bellOut + 0.08)
    -- Flowey answers: a vine lashes across the box from the middle of the
    -- floor (and back); only the top corners are out of its reach.
    a.cue("flower", 1.8)
    local _, whipOut = kit.vineWhip{back = o.whipBack, lead = 0.9}
    a.wait(whipOut + 0.08)

    -- 2. Cyan: the toll ring closes on the heart. It follows the heart while
    -- it warns, then locks and shrinks; its one exit, towards the middle of
    -- the box, closes from its edges as it shrinks. Run out through the exit
    -- while it lasts, or dash through the pale rim.
    a.take("cyan")
    local last = {x = 0, y = 0}
    local function tollRing(lead, flight, radius)
        local cx, cy = Player.x, Player.y
        local count, exitHalf = 30, 0.55
        local exitAt = math.atan(-Player.y, -Player.x)
        -- A warning sign rides over the ring while it follows the heart.
        local tell = kit.tell(0, lead)
        local mark = tell.bar(cx, cy + radius + 10, 0.4, 0.4, kit.gold, 0, kit.art.sign)
        tell.alpha(function(t) return 0.55 + 0.45 * math.abs(math.sin(t * 10)) end)
        kit.ticker(lead, function()
            cx, cy = Player.x, Player.y
            exitAt = math.atan(-cy, -cx)
            mark.MoveTo(cx, math.min(hh - 8, cy + radius + 10))
        end)
        local function at(ob, r)
            local angle = ob.angle + (ob.exit and exitAt or 0)
            ob.p.MoveTo(cx + r * math.cos(angle), cy + r * math.sin(angle))
        end
        for i = 0, count - 1 do
            local angle = 2 * pi * i / count
            -- Offsets from the exit: the pieces nearest its middle close it last.
            local offset = (angle + pi) % (2 * pi) - pi
            local exit = math.abs(offset) < exitHalf
            local wait = exit and flight * (1 - math.abs(offset) / exitHalf) or 0
            local piece = kit.put(kit.art.flame, cx, cy, lead + wait, flight - wait, {danger = "fire",
                period = 0.075, scale = 0.8, show = exit and 0.15 or nil,
                preview = function(ob) at(ob, radius * (1 - wait / flight)) end,
                motion = function(ob, t) at(ob, radius * math.max(0, 1 - (t + wait) / flight)) end})
            piece.angle, piece.exit = exit and offset or angle, exit
            B.ghost(piece)
        end
        kit.after(lead, function()
            last.x, last.y = cx, cy
            -- With no arrow held the dash leaves through the exit's side.
            B.dashDefault(math.cos(exitAt), math.sin(exitAt))
            Audio.PlaySound("hammerhit", 0.5)
            Misc.ShakeScreen(3, 2, false)
        end)
        Audio.PlaySound("Warning", 0.34)
        return lead + flight
    end
    a.wait(0.05)
    a.cue("king", 1.6)
    local ringOut = tollRing(o.ringLead, o.flight, 62)
    if o.rings >= 2 then
        -- The second ring waits for the dash out of the first.
        a.wait(ringOut - 0.10)
        a.cue("king", 1.4)
        if o.seeds then
            -- Flowey's seeds stand on two sides of the next ring, so the dash
            -- out of it has to pick its way.
            a.cue("flower", 1.6)
            local sx, sy = Player.x, Player.y
            local away = math.atan(-sy, -sx)
            for k = -1, 1, 2 do
                local angle = away + k * 2.0
                for j = 0, 3 do
                    local r = 34 + j * 9
                    kit.put(kit.art.seed, sx + r * math.cos(angle), sy + r * math.sin(angle), 0.75, 0.90,
                            {danger = "root", period = 0.12})
                end
            end
        end
        ringOut = tollRing(o.ringLead - 0.1, o.flight, 58)
    end
    if o.rings >= 3 then
        -- A third, smaller and quicker.
        a.wait(ringOut - 0.10)
        a.cue("king", 1.3)
        ringOut = tollRing(o.ringLead - 0.15, o.flight * 0.92, 54)
    end
    a.wait(ringOut + 0.05)

    -- The switch: the rim's embers fly to the wall, where the gate waits.
    a.take("orange")
    local from = side > 0 and "left" or "right"
    local edgeX = (from == "left" and -1 or 1) * (hw - 6)
    local fly = kit.tell(0, 0.9)
    local sparks = {}
    for i = 0, 11 do
        local angle = 2 * pi * i / 12
        sparks[i + 1] = {s = fly.bar(last.x, last.y, nil, nil, kit.gold, 0, kit.art.ember[1]),
                         tx = edgeX, ty = -hh + 8 + (2 * hh - 16) * i / 11, angle = angle}
    end
    fly.alpha(function(t) return 0.85 * (1 - math.max(0, t - 0.6) / 0.3) end)
    kit.ticker(0.9, function(t)
        local u = kit.ease(t / 0.7)
        for _, sp in ipairs(sparks) do
            local bx, by = last.x + 14 * math.cos(sp.angle), last.y + 14 * math.sin(sp.angle)
            sp.s.MoveTo(bx + (sp.tx - bx) * u, by + (sp.ty - by) * u)
        end
    end)

    -- 3. Orange: one gate of fire, its opening away from the heart's row.
    a.cue("king", 1.2)
    local gateLead = 1.05
    local _, gateOut = kit.wall{from = from, gap = 34 * (Player.y >= 0 and -1 or 1), halfGap = o.halfGap,
                                speed = o.wallSpeed, lead = gateLead}
    -- Flowey's iris: seeds line the walls and close on the heart, with one
    -- opening; its warning shows while the gate finishes crossing.
    local irisLead = 0.9
    a.wait(gateOut - irisLead)
    a.cue("flower", irisLead + o.iris)
    local _, irisOut = kit.seedRing{width = o.irisWidth, time = o.iris, lead = irisLead}
    a.wait(irisOut + 0.15)
    -- The iris again, and this time the king brands the sliding heart's spot
    -- while it closes.
    a.cue("flower", irisLead + o.iris)
    local clock = 0
    kit.ticker(math.huge, function(t) clock = t end)
    local _, iris2 = kit.seedRing{width = o.irisWidth, time = o.iris, lead = irisLead}
    a.wait(irisLead - 0.3)
    a.brands(o.brands)
    -- (brands waits for its own last burst; then the rest of the iris)
    a.wait(math.max(0, iris2 - clock) + 0.65)

    -- The climax: the king's wall and Flowey's hedge leave opposite walls at
    -- once and cross in the middle, their openings high and low.
    local strikes = "asgore_phase2/strikes/"
    local function hedge(fromSide, open, halfGap, speed, lead)
        local dir = fromSide == "left" and 1 or -1
        local x0 = -dir * (hw - 6)
        local time = (2 * hw + 6) / speed
        halfGap = halfGap * kit.flowerSlack
        for y = -hh + 4, hh - 4, 9 do
            local d = math.abs(y - open)
            if d >= halfGap then
                kit.put(kit.art.briar, x0, y, lead, time, {danger = "root", rotation = dir > 0 and 270 or 90,
                    color = d < halfGap + 9 and kit.pale or nil,
                    motion = function(ob, t) ob.p.MoveTo(x0 + dir * speed * t, y) end})
            end
        end
        -- Warning signs on the wall it comes from, on the thorns: a sign that
        -- would fall in the opening moves past its edge (or goes).
        local tell = kit.tell(0, lead)
        for _, y in ipairs({-hh * 0.5, hh * 0.5}) do
            if math.abs(y - open) < halfGap + 8 then y = open + (y > open and 1 or -1) * (halfGap + 16) end
            if math.abs(y) <= hh - 12 then tell.bar(x0 + dir * 8, y, 0.4, 0.4, kit.gold, 0, kit.art.sign) end
        end
        tell.alpha(function(t) return 0.55 + 0.45 * math.abs(math.sin(t * 10)) end)
        Audio.PlaySound("Warning", 0.32)
        return lead + time
    end
    a.cue("duet", 2.4)
    local other = from == "left" and "right" or "left"
    local open = 26 * (Player.y >= 0 and -1 or 1)
    local lead, speed = kit.lead(1.0), kit.speed(o.climaxSpeed)
    local _, wallOut = kit.wall{from = from, gap = open, halfGap = o.halfGap, speed = speed, lead = lead,
                                drift = -open / 26 * o.drift}
    kit.after(0.1, function() a.cue("flower", 1.8) end)
    local climaxOut = math.max(wallOut, hedge(other, -open, o.halfGap, speed, lead))
    a.wait(climaxOut + 0.1)
end
