-- DuetKit: attack moves for the phase 2.5 duets (Native/docs/phase2-rework.md,
-- stage 2a). A duet builds one kit from the wave's moves table at its start,
-- while the box is still the home box:
--
--     local kit = require("DuetKit")(a)
--
-- The moves are documented where they are defined:
--   DuetKitArena   the box slides, shrinks, grows and changes shape
--   DuetKitKing    fire ring, ground wave, fire columns, lane thrust,
--                  furrow fire, the bell, walls with gaps
--   DuetKitFlowey  vine whip, petal storm, closing ring of seeds
--   DuetKitCombos  phrases where one partner sets up the other
--
-- Rules every move follows
-- * Positions are box-relative like the wave's helpers: (0, 0) is the centre
--   of the live box. A move reads the live box when it is cast, so it fits a
--   box that has moved or changed shape, and its pieces follow the box.
-- * Times are wave-clock seconds, like a.wait and the helpers' delays. In
--   2.5 that clock runs at tempo 0.85, so 1.0 lasts 1.18 real seconds;
--   kit.real(s) turns real seconds into wave seconds.
-- * `lead` is the warning before the first hazard turns live (keep it at
--   0.7 or more). Meanwhile the hazard shows as a translucent preview, or a
--   gold mark shows where it will be.
-- * A move never waits. It returns two times from now: when its first hazard
--   turns live and when its last one is gone. The duet waits on them:
--       local live, done = kit.columns{xs = {-60, 60}}
--       a.wait(done)
-- * Danger: the king's fire is "fire", his trident "trident"; Flowey's
--   vines, seeds and petals are "root". Chain, rime and breach act on them
--   as on the helpers' hazards.
-- * Telegraphs are gold and the edges of an opening pale. Nothing is tinted
--   cyan or orange.
-- * The duet cues the actors (a.cue("king", s), a.cue("flower", s)) before
--   a move, as with the helpers. King moves add his gesture: a fist that
--   opens when the magic strikes, or the trident's windup and release.
-- * Easy and the breach spell widen every opening (kit.slack; kit.flowerSlack
--   is the same factor).
-- * Each move tells the route bot where a heart is safe (DuetKitGuide, read
--   by Native/tools/route_toolkit.lua). The game itself never reads it.
--
-- Building blocks, for a duet that needs a move of its own:
--   kit.half(), kit.limits()      half the live box; the heart's reach
--   kit.heart(), kit.aim(m)       the heart's spot (aim: m px inside the walls)
--   kit.put(image, x, y, delay, life, opts)  a wave object that follows the box
--   kit.after(delay, fn)          a call later on the wave clock
--   kit.ticker(life, step)        step(elapsed) first thing every frame
--   kit.tell(delay, life)         gold telegraph sprites the bot ignores
--   kit.sign(x, y, life, delay)   the warning sign, one per spot
--   kit.ring(spec)                pieces round a centre with one opening
--   kit.guide(delay, life, fn)    the bot's safe spot while a move lasts
--   kit.cast(lead)                the king's fist, opening on the strike
local pi = math.pi
local strikes = "asgore_phase2/strikes/"
local forge = "asgore_phase1/attack/forge/"
local parts = {"DuetKitArena", "DuetKitKing", "DuetKitFlowey", "DuetKitCombos"}

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function ease(t)
    t = clamp(t, 0, 1)
    return t * t * (3 - 2 * t)
end

return function(a)
    local kit = {a = a, pi = pi, clamp = clamp, ease = ease}
    kit.tempo = a.tempo or 1
    kit.difficulty = a.difficulty or 3
    kit.art = {
        ember = {strikes .. "ember0", strikes .. "ember1", strikes .. "ember2"},
        seed = {strikes .. "seed0", strikes .. "seed1", strikes .. "seed2"},
        -- Phase 1's grey forge fire, recoloured on the embers' palette so the
        -- king's fire reads as one fire and never as a pale dash-through wall.
        flame = {strikes .. "kit_fire0", strikes .. "kit_fire1", strikes .. "kit_fire2", strikes .. "kit_fire3"},
        wall = {strikes .. "kit_firewall_strip0", strikes .. "kit_firewall_strip1",
                strikes .. "kit_firewall_strip2", strikes .. "kit_firewall_strip3"},
        lip = forge .. "firewall_lip", rune = forge .. "firewall_rune",
        briar = strikes .. "briar2", hook = strikes .. "hook", lance = strikes .. "lance",
        pod = {strikes .. "pod0", strikes .. "pod1", strikes .. "pod2"},
        knot = "asgore_phase2/knot", sign = "warning/warning_exclamation"
    }
    kit.gold, kit.pale, kit.dim = {245, 196, 105}, {178, 248, 201}, {150, 150, 150}
    -- Openings: Easy widens all of them, and so does the breach spell, the
    -- king's as much as Flowey's.
    kit.slack = (({1.25, 1.10, 1.0})[kit.difficulty] or 1) * (a.breach and 1.35 or 1)
    kit.flowerSlack = kit.slack

    function kit.real(seconds) return seconds * kit.tempo end
    -- The fight hardens duet by duet (a.tier, from the wave's fightTiers):
    -- each tier above 3 trims a warning by 3 % and speeds a move up by 4 %,
    -- each tier below gives the same back. Use them for a duet's climax.
    local tierStep = (a.tier or 3) - 3
    function kit.lead(seconds) return seconds * (1 - 0.03 * tierStep) end
    function kit.speed(value) return value * (1 + 0.04 * tierStep) end
    -- Half the live box's inner width and height.
    function kit.half() return Arena.currentwidth / 2, Arena.currentheight / 2 end
    -- How far the heart's centre can go from the centre of the live box.
    function kit.limits()
        local w, h = kit.half()
        return w - 9, h - 9
    end
    function kit.heart() return Player.x, Player.y end
    -- A point pulled margin pixels inside the heart's limits.
    function kit.inside(x, y, margin)
        local lx, ly = kit.limits()
        margin = margin or 0
        return clamp(x, -lx + margin, lx - margin), clamp(y, -ly + margin, ly - margin)
    end
    -- The heart's spot, kept margin pixels inside its limits.
    function kit.aim(margin) return kit.inside(Player.x, Player.y, margin) end
    -- Distance from a point to the farthest corner of the live box.
    function kit.farthest(x, y)
        local w, h = kit.half()
        return math.sqrt((w + math.abs(x)) ^ 2 + (h + math.abs(y)) ^ 2)
    end

    -- Every piece is placed again each frame, so it keeps its place in a box
    -- that slides. The wave's own static helpers stay where they were drawn.
    local function pin(o) o.p.MoveTo(o.x, o.y) end
    kit.pin = pin

    -- A wave object (a.place) with the kit's defaults. image may be a list of
    -- animation frames. opts: motion(o, t), preview(o) (placement while it
    -- warns; default: at x, y), danger (also turns on pixel collision),
    -- frames period, scale (number or {x, y}), rotation, color, layer,
    -- show (seconds before going live that the preview appears; default: as
    -- soon as it is placed), previewAlpha, liveAlpha, pulse, memory (survives
    -- the chain spell and a SOUL change).
    function kit.put(image, x, y, delay, life, opts)
        opts = opts or {}
        local frames = type(image) == "table" and image or nil
        local o = a.place(frames and frames[1] or image, x, y, delay, life, opts.motion or pin, opts.danger, opts.layer)
        o.previewMotion = opts.preview or pin
        local s = o.p.sprite
        if frames then s.SetAnimation(frames, opts.period or 0.11) end
        if opts.scale then
            local sx = type(opts.scale) == "table" and opts.scale[1] or opts.scale
            local sy = type(opts.scale) == "table" and opts.scale[2] or opts.scale
            s.Scale(sx, sy)
        end
        if opts.rotation then s.rotation = opts.rotation end
        if opts.color then s.color32 = opts.color end
        if opts.danger then o.p.ppcollision = true end
        if opts.show then o.previewAt = o.start - opts.show end
        o.previewAlpha, o.liveAlpha = opts.previewAlpha, opts.liveAlpha
        o.pulse, o.memory = opts.pulse, opts.memory
        return o
    end

    -- Calls fn after delay. A chain spell that disperses the attack also
    -- drops the call, unless keep is set.
    function kit.after(delay, fn, keep)
        local o = a.place("empty", 0, 0, 0, math.max(0, delay))
        o.previewAlpha, o.liveAlpha, o.memory = 0, 0, keep
        o.expire = function() fn() end
        return o
    end

    -- Runs step(elapsed) first on every frame for life seconds (math.huge:
    -- until stopped). The driver hands itself to a new object each frame, so
    -- it always comes last in the wave's list and runs before any piece moves;
    -- that is how the box can move without the pieces lagging a frame.
    -- Returns a handle: handle.stop(), handle.running(), handle.left() (seconds
    -- still to run as of the last frame).
    function kit.ticker(life, step, keep)
        local handle = {alive = true, elapsed = 0}
        local begin
        local function spawn()
            local o = a.place("empty", 0, 0, 0, math.huge)
            o.previewAlpha, o.liveAlpha, o.memory = 0, 0, keep
            o.motion = function(self, t)
                if self.handed then return end
                self.handed = true
                local now = self.start + t
                begin = begin or now
                local elapsed = now - begin
                handle.elapsed = elapsed
                if handle.alive and elapsed >= life then handle.alive = false end
                if handle.alive then spawn() end
                self.p.Remove()
                step(math.min(elapsed, life))
            end
            handle.o = o
        end
        function handle.stop()
            handle.alive = false
            if handle.o.p.isactive then handle.o.p.Remove() end
        end
        function handle.running() return handle.alive and handle.o.p.isactive end
        function handle.left() return life - handle.elapsed end
        spawn()
        return handle
    end

    -- Pure telegraphs: sprites hung on one empty wave object. They follow the
    -- box, go with the wave, and the route bot does not read them as hazards.
    -- t.bar(x, y, w, h, color, rotation, image) adds a sprite; t.alpha(f)
    -- replaces the default pulse (f(t) -> alpha). layer defaults to the box.
    function kit.tell(delay, life, layer)
        local host = kit.put("empty", 0, 0, delay, life, {previewAlpha = 0, liveAlpha = 0, layer = layer or "ArenaClipped"})
        local items, alphaAt = {}, nil
        local t = {host = host}
        function t.bar(x, y, w, h, color, rotation, image)
            local s = CreateSprite(image or "px", "BelowPlayer")
            s.SetParent(host.p.sprite)
            s.SetAnchor(0.5, 0.5)
            s.MoveTo(x, y)
            if w and h then s.Scale(w, h) end
            s.rotation = rotation or 0
            s.color32 = color or kit.gold
            s.alpha = 0
            -- One warning sign per spot (the wave's sign registry): a sign
            -- already up there that covers this one's time keeps it hidden.
            if image == kit.art.sign and a.noteSign then
                if not t.own and not a.signFree(x, y, life, delay) then return s end
                -- A telegraph that is just this sign may be stretched too.
                a.noteSign(s, x, y, host, t.own, true, function() return #items == 1 end)
            end
            items[#items + 1] = s
            return s
        end
        function t.alpha(f) alphaAt = f end
        host.motion = function(o, time)
            pin(o)
            local alpha = alphaAt and alphaAt(time) or 0.45 + 0.40 * math.abs(math.sin(time * 9))
            for _, s in ipairs(items) do s.alpha = alpha end
        end
        return t
    end
    -- Dots along a path for a telegraph: points is a list of {x, y}.
    function kit.dots(delay, life, points, color, size)
        local t = kit.tell(delay, life)
        for _, p in ipairs(points) do t.bar(p[1], p[2], size or 3, size or 3, color or kit.pale, 45) end
        return t
    end
    -- The warning sign (kit.art.sign, gold, x0.4, pulsing) at x, y from delay
    -- for life: where an attack enters the box, or at the heart of one that
    -- covers it. One sign per spot (within 24 px): a sign already up there
    -- covers this one, or this one waits for it to end.
    function kit.sign(x, y, life, delay)
        delay = delay or 0
        if not life or life <= 0 then return end
        local hw, hh = kit.half()
        x, y = clamp(x, -hw + 8, hw - 8), clamp(y, -hh + 14, hh - 14)
        local free = delay
        if a.signFree then free = a.signFree(x, y, life, delay) end
        if not free or delay + life - free < 0.1 then return end
        local t = kit.tell(free, delay + life - free)
        t.own = true
        t.bar(x, y, 0.4, 0.4, kit.gold, 0, kit.art.sign)
        t.alpha(function(time) return 0.55 + 0.45 * math.abs(math.sin(time * 9)) end)
        return t
    end

    -- The king's casting hand: a fist through the warning that opens on the strike.
    function kit.cast(lead)
        a.cue("fist", lead)
        kit.after(lead, function() a.cue("open", 0.55) end)
    end

    ---------------------------------------------------------------------------
    -- Rings. A ring is a set of pieces round a centre with one opening; each
    -- piece keeps its angle (plus a shared twist) and its distance follows
    -- spec.distance(t, base), where base is the piece's starting distance.
    -- spec: x, y, lead, life, gapAt, gapHalf, spacing (px between pieces at
    -- the widest), base(angle) (default: spec.radius), distance(t, base),
    -- twist(t), image, period, scale, size(d) (scale by distance), danger,
    -- edge (colour of the two pieces at the opening), rotate ("out"/"in"),
    -- stride (thin out the pieces drawn while the ring is small), show.
    function kit.ring(spec)
        local arc = 2 * pi - 2 * spec.gapHalf
        local widest = spec.radius or 0
        local samples = {}
        for i = 0, 63 do
            local angle = spec.gapAt + spec.gapHalf + arc * i / 63
            local b = spec.base and spec.base(angle) or spec.radius
            samples[#samples + 1] = b
            widest = math.max(widest, b)
        end
        local count = math.max(8, math.ceil(arc * widest / (spec.spacing or 11)))
        local d0 = spec.distance(0, widest)
        local twist = spec.twist or function() return 0 end
        local pieces = {}
        local function strideAt(d)
            if not spec.stride then return 1 end
            local r = d / math.max(1, widest)
            return r < 0.25 and 3 or (r < 0.5 and 2 or 1)
        end
        local function place(o, t)
            local d = spec.distance(t, o.base)
            local angle = o.angle + twist(t)
            o.p.MoveTo(spec.x + d * math.cos(angle), spec.y + d * math.sin(angle))
            if spec.rotate then o.p.sprite.rotation = math.deg(angle) + (spec.rotate == "out" and -90 or 90) end
            if spec.size then
                local s = spec.size(d) * (o.edge and 1.12 or 1)
                o.p.sprite.Scale(s, s)
            end
            return d
        end
        local function motion(o, t)
            local d = place(o, t)
            if spec.stride then
                o.p.sprite.alpha = (o.edge or o.index % strideAt(d) == 0) and 1 or 0
            end
        end
        for i = 0, count - 1 do
            local angle = spec.gapAt + spec.gapHalf + arc * i / (count - 1)
            local base = spec.base and spec.base(angle) or spec.radius
            local edge = i == 0 or i == count - 1
            local o = kit.put(spec.image, spec.x + spec.distance(0, base) * math.cos(angle),
                              spec.y + spec.distance(0, base) * math.sin(angle), spec.lead, spec.life,
                              {motion = motion, preview = function(o) place(o, 0) end, danger = spec.danger,
                               period = spec.period, scale = spec.scale, show = spec.show,
                               color = edge and spec.edge or spec.color})
            o.angle, o.base, o.index, o.edge = angle, base, i, edge
            if spec.stride and not edge and i % strideAt(d0) ~= 0 then o.previewAlpha = 0 end
            pieces[#pieces + 1] = o
        end
        spec.pieces = pieces
        return spec
    end

    -- A guide for rings: hold the heart at distance d from the centre, in the
    -- opening as it turns, until the rim has gone past that distance.
    function kit.ringGuide(spec, d, delay)
        local outward = spec.distance(spec.life, d) > spec.distance(0, d)
        kit.guide(delay or 0, (spec.lead - (delay or 0)) + spec.life, function(t)
            local live = t - (spec.lead - (delay or 0))
            local r = spec.distance(math.max(0, live), d)
            if live > 0 and ((outward and r > d + 18) or (not outward and r < d - 18)) then return nil end
            local angle = spec.gapAt + (spec.twist and spec.twist(math.max(0, live)) or 0)
            return kit.inside(spec.x + d * math.cos(angle), spec.y + d * math.sin(angle), 4)
        end)
    end

    ---------------------------------------------------------------------------
    -- Route bot guides. kit.guide(delay, life, fn) publishes fn(t) -> x, y (or
    -- nil) as the safe spot from delay to delay + life; the newest live guide
    -- wins. Only a red or yellow heart is guided: the SOULs keep their own
    -- policies in the bot.
    local guides = {}
    DuetKitGuide = function()
        local soul = a.soulColor and a.soulColor()
        if soul and soul ~= "yellow" then return nil end
        for i = #guides, 1, -1 do
            local g = guides[i]
            if not g.p.isactive then table.remove(guides, i)
            elseif g.live and g.gx then return g.gx, g.gy end
        end
    end
    function kit.guide(delay, life, fn)
        local o = a.place("empty", 0, 0, delay, life, function(o, t) o.gx, o.gy = fn(t) end)
        o.previewAlpha, o.liveAlpha = 0, 0
        guides[#guides + 1] = o
        return o
    end
    -- The point closest to (x, y) on a 12 px grid over the heart's limits for
    -- which safe(px, py) holds, or nil.
    function kit.safest(safe, x, y)
        local lx, ly = kit.limits()
        local best, bx, by = math.huge, nil, nil
        for gx = -lx + 4, lx - 4, 12 do
            for gy = -ly + 4, ly - 4, 12 do
                local d = (gx - x) ^ 2 + (gy - y) ^ 2
                if d < best and safe(gx, gy) then best, bx, by = d, gx, gy end
            end
        end
        return bx, by
    end

    for _, name in ipairs(parts) do require(name)(kit, a) end
    return kit
end
