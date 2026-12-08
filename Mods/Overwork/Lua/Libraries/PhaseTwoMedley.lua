-- Phase 2.5's final defense, the medley (Native/docs/phase2-rework.md): about
-- fifty real seconds in which the king and Flowey attack together, before the
-- scene in which Flowey is struck. Built like Waves/ASGORE_phase1_final.lua:
-- one clock, and parts made by factories that return update(t) -> done, t in
-- seconds since the part began. Each part hands over to the next at once.
--
--   opening  Flowey's roots grow along the floor and the king pins his trident
--            into them. Until he takes it back, his magic is cast with an
--            open hand, never thrown.
--   relay    four SOULs, one phrase each, the partners together and the
--            roots in play:
--            purple  Flowey's gate runs the threads while his vines grow up
--                    across them; the king's embers set the vines alight.
--            cyan    a ghost front climbs out of the roots: wait high, dash
--                    down through it, never into the roots; the king's fire
--                    erupts from the roots under the heart. A second front.
--            orange  the king's bell rings out from a top corner over the
--                    roots the slide must not touch; Flowey's seeds close in
--                    from every wall, the roots among them.
--            yellow  Flowey's pods hang over the box, to be shot before they
--                    burst; the king's columns erupt from the roots across it.
--   storm    the green SOUL: the roots climb round the shield's box and the
--            stems lash out of them, with the king's red and yellow tridents
--            from every side, faster and faster, ending in pairs.
--   climb    the blue SOUL in the strip, about 21 s: vines grow out of the
--            roots round the heart, the king strikes where it takes off and
--            turns the floor to the ceiling and back (Libraries/MedleyClimb.lua).
--            It ends on the recall: the pinned trident tears up out of the
--            floor through its own column.
--   catch    the trident flies back to the king; the scene follows.
--
-- At every change of SOUL nothing is left on the field but the roots and the
-- pinned trident, and nothing new strikes for at least a second. Whatever
-- enters from a wall shows a warning sign there first.
-- Times are wave seconds (the attack clock runs at tempo 0.85 in 2.5) unless
-- marked real; the green SOUL's guard is timed in real seconds, as in
-- PhaseTwoSoulBeats. The SOUL phrases come from PhaseTwoSoulBeats (a.soulD),
-- the moves from Libraries/DuetKit.lua, which the final defense plays at the
-- campaign's highest tier (kit.lead, kit.speed).
local art = "asgore_phase2/strikes/"
local gold = {245, 196, 105}
local tints = {purple = {211, 105, 255}, cyan = {66, 236, 255}, orange = {255, 157, 55},
               yellow = {255, 230, 70}, green = {0, 192, 0}}
local storm = require("DuetDStorm")
-- The storm's beats, by difficulty. {kind, edge}: a stem (s) from that edge,
-- or a red (r) or yellow (y) trident of the king's; edges 1 right, 2 up,
-- 3 left, 4 down, mirrored when Flowey leads. A yellow trident appears on its
-- edge and strikes from the opposite one. Two beats in braces are a pair, the
-- second landing a moment after the first.
local storms = {
    {{"s", 4}, {"r", 1}, {"s", 3}, {"y", 2}, {"s", 1}, {"r", 3}, {{"s", 2}, {"y", 2}}, {"r", 4},
     {"s", 3}, {{"r", 1}, {"s", 4}}},
    {{"s", 4}, {"r", 1}, {"y", 2}, {"s", 3}, {{"s", 1}, {"y", 1}}, {"r", 2}, {{"r", 3}, {"r", 1}},
     {"s", 2}, {"y", 3}, {{"s", 4}, {"y", 4}}, {"r", 3}, {{"r", 2}, {"s", 1}}},
    {{"s", 4}, {"r", 1}, {"y", 2}, {"s", 3}, {{"s", 1}, {"y", 1}}, {"r", 2}, {{"r", 3}, {"r", 1}},
     {"y", 4}, {"s", 2}, {{"r", 4}, {"y", 3}}, {{"s", 3}, {"y", 3}}, {"r", 1}, {{"r", 2}, {"s", 4}},
     {{"y", 1}, {"r", 1}}}
}
-- Real seconds: the first contact after the green SOUL arrives, the gap
-- between contacts from the first beat to the last, the gap inside a pair,
-- and the windups (stems and red tridents shorten as the storm speeds up).
local stormPace = {
    {first = 1.60, gap = {1.05, 0.80}, pair = 0.45, wind = {0.62, 0.48}, yellow = 0.42},
    {first = 1.50, gap = {0.85, 0.56}, pair = 0.36, wind = {0.56, 0.38}, yellow = 0.36},
    {first = 1.45, gap = {0.75, 0.48}, pair = 0.30, wind = {0.52, 0.35}, yellow = 0.32}
}

return function(a, kingFirst)
    local soul = assert(a.soulD, "the medley needs the SOULs of phase 2.5")
    -- Built while the box is home; no move of the medley's resizes it.
    local kit = require("DuetKit")(a)
    local tempo, difficulty = a.tempo or 1, a.difficulty or 3
    local side = kingFirst and 1 or -1
    local function pick(easy, normal, hard) return ({easy, normal, hard})[difficulty] end
    local clamp, ease = kit.clamp, kit.ease
    local extra = a.extraSpearWarning or 0
    -- The medley's clock: wave seconds since it began.
    local now = 0

    -- A part's score: beats fire in order once the part's clock reaches
    -- them (a beat may add later ones); the part is done when every beat has
    -- fired and its clock has passed whatever the beats held it for.
    local function newPart()
        local p, beats, ends = {}, {}, 0
        function p.at(t, fn) beats[#beats + 1] = {t = t, fn = fn, n = #beats} end
        function p.hold(t) ends = math.max(ends, t) end
        function p.update(t)
            while true do
                local due
                for _, b in ipairs(beats) do
                    if not b.done and b.t <= t and (not due or b.t < due.t or (b.t == due.t and b.n < due.n)) then
                        due = b
                    end
                end
                if not due then break end
                due.done = true
                due.fn(due.t)
            end
            for _, b in ipairs(beats) do
                if not b.done then return false end
            end
            return t >= ends
        end
        return p
    end

    ---------------------------------------------------------------------------
    -- The through-line: Flowey's roots and the king's pinned trident.
    local floor, stake, stakeAt = {}, nil, nil
    local pinX = side * 124
    -- The trident stands in the roots, pale and harmless (only the king's
    -- strikes carry its full colour). at: the absolute spot it was pinned
    -- at, to pin it there again in another box.
    local function pin(at)
        stake = a.place(art .. "planted", pinX, -71, 0, math.huge)
        stake.p.sprite.SetPivot(0.5, 0)
        if at then stake.p.MoveToAbs(at[1], at[2]) end
        stake.memory, stake.liveAlpha = true, 0.55
        stakeAt = {stake.p.absx, stake.p.absy}
    end

    local function opening()
        local p = newPart()
        p.at(0, function()
            a.cue("flower", 1.4)
            -- Its thorns stop 5 px under the lowest a heart may go.
            for x = -133, 133, 10 do
                local o = a.place(art .. "briar0", x, -68, 0.95, math.huge, nil, "root")
                o.liveArt, o.memory = art .. "briar2", true
                floor[#floor + 1] = o
            end
            Audio.PlaySound("Warning", 0.32)
        end)
        p.at(0.40, function(at)
            local lead = 0.95 + extra
            a.cue("king", 2.0)
            a.throw(lead / tempo, "drive")
            local line = a.place("px", pinX, 0, 0, lead)
            line.p.sprite.color32, line.pulse = gold, true
            line.p.sprite.Scale(2, 144)
            local lance = a.place(art .. "lance", pinX, 88, lead, 0.58, function(o, t)
                o.p.MoveTo(o.x, o.y - 235 * t)
            end, "trident")
            lance.p.sprite.rotation, lance.p.ppcollision = 180, true
            Audio.PlaySound("Warning_2", 0.31)
            p.at(at + lead + 0.58, function()
                pin()
                Audio.PlaySound("hammerhit", 0.42)
                Misc.ShakeScreen(6, 2, true)
            end)
            -- A breath with only the roots and the stake before the first SOUL.
            p.hold(at + lead + 0.58 + 0.25)
        end)
        return p.update
    end

    ---------------------------------------------------------------------------
    -- The relay. At each change the old colour leaves the heart as a small
    -- heart that rises and fades, so the change reads even mid-dodge.
    local colour
    local function baton(id)
        local tint = tints[id]
        if not tint then return end
        local x, y = Player.x, Player.y
        local o = a.place("ut-heart", x, y, 0, 0.55, function(o, t)
            local u = t / 0.55
            o.p.MoveTo(x, y + 24 * u)
            o.p.sprite.alpha = 0.9 * (1 - u)
        end)
        o.p.sprite.color32 = tint
        o.p.sprite.Scale(0.65, 0.65)
        o.memory = true
    end
    local function become(id, count)
        if colour then baton(colour) end
        if id == "green" then soul.shield(kingFirst) else soul.become(id, count) end
        colour = id
    end
    -- A hazard is removed after the frame on which its time runs out.
    local function hold(p, at, seconds) p.hold(at + seconds + 0.05) end
    -- Gates and fronts show a warning sign where they enter the box.
    local function gate(dir, open, lead)
        kit.sign(-dir * 124, 0, lead)
        return soul.gate(dir, open, lead)
    end
    local function front(direction, vertical, lead)
        if vertical then kit.sign(0, -direction * 56, lead) else kit.sign(-direction * 124, 0, lead) end
        return soul.front(direction, vertical, lead)
    end

    -- Purple: Flowey's gate runs the threads, leaving the next one open, as
    -- his vines grow up across all of them; once they stand, the king's
    -- embers set them alight. Hop to the open thread, then slide along it
    -- into the middle of a cell between the vines. Hard sends a gate back
    -- from the other side while they burn, open two threads away.
    local function purple()
        local p = newPart()
        local lit, count
        p.at(0, function()
            become("purple", 4)
            a.cue("flower", 1.4)
        end)
        p.at(0.05, function(at)
            lit, count = soul.rail()
            hold(p, at, gate(side, lit <= count / 2 and lit + 1 or lit - 1, 0.95))
        end)
        p.at(0.95, function(at)
            a.cue("flower", 1.8)
            local _, done = kit.kindledVines{vertical = true, count = 3, spacing = 72, grow = 0.8,
                                             lead = kit.lead(0.55), travel = 0.6, hold = pick(0.5, 0.6, 0.6)}
            hold(p, at, done)
        end)
        if difficulty == 3 then
            p.at(2.35, function(at)
                local here = soul.rail()
                a.cue("flower", 1.5)
                hold(p, at, gate(-side, here + 2 <= count and here + 2 or here - 2, 0.85))
            end)
        end
        return p.update
    end

    -- Cyan: a ghost front climbs out of the roots. Wait high and dash down
    -- through it as it reaches the heart; a heart low in the box would dash
    -- into the roots. The king's fire erupts from the roots under the heart
    -- before the front arrives: step aside first. A second front crosses
    -- from the side; Hard erupts once more under the heart as it comes.
    local function cyan()
        local p = newPart()
        local frontLead = math.max(0.95, soul.cyanLead())
        p.at(0, function(at)
            become("cyan")
            a.cue("flower", 1.6)
            hold(p, at, front(1, true, frontLead))
        end)
        p.at(0.5, function(at)
            a.cue("king", 1.6)
            local _, done = kit.columns{xs = {(kit.aim(14))}, lead = kit.lead(pick(0.95, 0.9, 0.85)), hold = 0.5}
            hold(p, at, done)
        end)
        p.at(pick(1.7, 1.5, 1.45), function(at)
            a.cue("flower", 1.5)
            hold(p, at, front(-side, false, pick(1.05, 0.95, 0.9)))
        end)
        if difficulty == 3 then
            p.at(1.95, function(at)
                a.cue("king", 1.4)
                local _, done = kit.columns{xs = {(kit.aim(14))}, lead = kit.lead(0.85), hold = 0.45}
                hold(p, at, done)
            end)
        end
        return p.update
    end

    -- Orange: the king's bell rings out from a top corner and its exit turns
    -- as it spreads; the slide follows the exit, and the roots below are no
    -- place to bounce. Then Flowey's seeds close in from every wall, the
    -- roots among them, with one way out: slide out early.
    local function orange()
        local p = newPart()
        p.at(0, function() become("orange") end)
        p.at(0.05, function(at)
            a.cue("king", 2.0)
            local _, done = kit.bell{corner = side == 1 and 3 or 2, lead = kit.lead(0.95),
                                     speed = kit.speed(pick(110, 125, 140)), turn = pick(0.35, 0.45, 0.6)}
            hold(p, at, done)
            -- The seeds wait on the walls as the rim reaches the far corner.
            p.at(at + done - 0.85, function(ringAt)
                a.cue("flower", 1.8)
                local _, ringDone = kit.seedRing{lead = 0.9, time = pick(1.40, 1.20, 1.05)}
                hold(p, ringAt, ringDone)
            end)
        end)
        return p.update
    end

    -- Yellow: Flowey's pods hang over the box and burst into seeds one after
    -- another unless shot; the king's columns erupt from the roots across
    -- the box in turn. Shoot from wherever the fire is not.
    local function yellow()
        local p = newPart()
        local fuses = pick({1.40, 2.00}, {1.15, 1.65, 2.15}, {1.00, 1.40, 1.80})
        p.at(0, function(at)
            become("yellow")
            a.cue("flower", 2.0)
            local hx = Player.x
            local offsets = {side * 55, -side * 55, side * 5}
            for i, fuse in ipairs(fuses) do
                local x = clamp(hx + offsets[i], -110, 110)
                hold(p, at + 0.05, soul.pod(x, 50, fuse, pick(7, 8, 10), kit.speed(pick(95, 105, 115)), 1.3))
            end
        end)
        p.at(0.6, function(at)
            a.cue("king", 2.0)
            local xs = pick({-80, 0, 80}, {-100, -35, 30, 95}, {-112, -56, 0, 56, 112})
            for i, x in ipairs(xs) do xs[i] = -side * x end
            local _, done = kit.columns{xs = xs, stagger = pick(0.26, 0.20, 0.16), lead = kit.lead(0.85), hold = 0.4}
            hold(p, at, done)
        end)
        return p.update
    end

    ---------------------------------------------------------------------------
    -- The storm. The roots climb from the floor round the shield's box, so
    -- the stems lash out of them. Contacts are spaced from one to the next (a
    -- stem waits for the stem before it: Flowey has one arm here); each beat
    -- is thrown so that it lands on its contact, the king's with his fist.
    local function climbRound()
        local rim = {}
        for at = -40, 40, 10 do
            rim[#rim + 1] = {at, -58, 0}
            rim[#rim + 1] = {at, 58, 180}
            rim[#rim + 1] = {-58, at, 270}
            rim[#rim + 1] = {58, at, 90}
        end
        for i, r in ipairs(rim) do
            local from = floor[(i - 1) % math.max(1, #floor) + 1]
            local sx, sy = r[1], -58
            if from and from.p.isactive then sx, sy = from.p.x, from.p.y end
            local o = a.place(art .. "briar2", sx, sy, 0, math.huge, function(o, t)
                local u = ease(t / 0.45)
                o.p.MoveTo(sx + (r[1] - sx) * u, sy + (r[2] - sy) * u)
            end, nil, "BelowArena")
            o.p.sprite.rotation, o.memory = r[3], true
        end
        for _, o in ipairs(floor) do
            if o.p.isactive then o.p.sprite.layer = "BelowArena" end
        end
        if stake and stake.p.isactive then stake.p.sprite.layer = "BelowArena" end
    end

    local function shieldStorm()
        local p = newPart()
        p.at(0, function()
            become("green")
            climbRound()
            Audio.PlaySound("Warning", 0.30)
            local throws, finish = storm.plan(soul, storms[difficulty], stormPace[difficulty])
            for _, t in ipairs(throws) do
                p.at(t.at * tempo, function() storm.throw(kit, soul, t) end)
            end
            p.hold((finish + 0.10) * tempo)
        end)
        return p.update
    end

    ---------------------------------------------------------------------------
    -- The climb. moves.bluePlatforms ends the green SOUL, clears the field
    -- (the strip grows its own roots at the floor's height; the stake is
    -- pinned again where it stood) and plays the strip on its own clock until
    -- it ends: the wave's spells and its cleanup then know the platformer, as
    -- in the scythes duet. The medley's clock moves on by the strip's length.
    local function climb()
        return function()
            colour = nil
            local at = stakeAt
            local hooks = {pinX = pinX}
            -- The stake shivers through the recall's warning, then it is the
            -- trident tearing up the column.
            function hooks.lock()
                if stake and stake.p.isactive then stake.pulse = true end
                Audio.PlaySound("trident_pickup", 0.55)
            end
            function hooks.drive()
                if stake and stake.p.isactive then stake.p.Remove() end
                stake = nil
            end
            local script, length = require("MedleyClimb")(a, side, kit, hooks)
            a.bluePlatforms{script = function(P)
                if at then pin(at) end
                script(P)
            end, length = length, fistCast = true}
            now = now + length
            return true
        end
    end

    -- The catch: back in the home box the trident flies up out of it to
    -- the king's open hand.
    local function catch()
        local p = newPart()
        p.at(0, function()
            local flight = a.place(art .. "planted", pinX, 30, 0, 0.55, function(o, s)
                o.p.MoveTo(o.x, o.y + 260 * s + 300 * s * s)
            end, nil, "ArenaRain")
            flight.p.sprite.rotation, flight.liveAlpha = 180, 0.9
            a.cue("king", 1.0)
            a.cue("open", 0.6)
            Audio.PlaySound("spearswing", 0.45)
            p.hold(0.65)
        end)
        return p.update
    end

    ---------------------------------------------------------------------------
    -- One clock for the whole medley.
    for _, make in ipairs({opening, purple, cyan, orange, yellow, shieldStorm, climb, catch}) do
        local update, start = make(), now
        while not update(now - start) do
            a.wait(0)
            now = now + Time.dt * tempo
        end
    end
end
