-- DuetKit arena motion: the box slides, shrinks, grows and changes shape.
--
-- kit.reshape{w=, h=, dx=, dy=, lead=0.6, time=0.6} -> live, done
--   Eases the box to w x h with its centre dx, dy from the home centre
--   (each defaults to the box's present value). Tell: for lead seconds the
--   rims that will move glow gold and a thin gold outline shows where the box
--   will stand; then the box eases there over time (smoothstep), the glow
--   fading as it settles. A reshape cancels one still in progress.
-- kit.slide{dx=, dy=, lead, time}      moves the box, keeping its size.
-- kit.squeeze{w=, h=, lead, time}      resizes it round its present centre.
-- kit.restore{lead=0.45, time=0.5}     back to the home box; call it before
--                                      the duet ends: a.wait(select(2, kit.restore())).
-- kit.shapes                           preset sizes: home (276 x 144),
--                                      strip (340 x 72), square (144 x 144),
--                                      cell (112 x 96). kit.reshape(kit.shapes.strip).
-- kit.boxAt()                          {dx, dy, w, h} of the box now.
-- kit.isHome()                         true when the box is home and still.
-- Home is the box when the kit was built, the duet's 276 x 144 box.
--
-- Safety rules (the first three are enforced here, the last two are the
-- composer's):
-- * The heart is carried with the box: it keeps its place relative to the
--   centre, and a closing wall pushes it inward instead of leaving it outside.
--   Kit pieces follow the box too. The wave's static helpers (gold lines,
--   root briars, the planted stake, buds) stay where they were drawn, so slide
--   the box only when none of them is on screen; a squeeze or a grow keeps
--   the centre still and suits every helper.
-- * The box never rises into the actors or sinks onto the HP readout: it
--   stays inside the home box's top and bottom, at most 360 wide, at least
--   48 x 48.
-- * Cyan, purple, green and blue are built on the 276 x 144 box (the dash
--   limits, the rails, the shield box, the blue strip). The box cannot move
--   while the heart is cyan, purple or green, and a.soul, a.blueTrident and
--   a.take("cyan" / "purple") stop with an error unless the box is home and
--   still. The orange slide (Libraries/SoulSlide.lua) and the yellow heart
--   follow the live box.
-- * Never crush the heart: a hazard cast along a rim that is about to close
--   would leave the heart nowhere to go. Cast kit moves after a reshape
--   settles (they read the live box) and keep the wave's helpers, which are
--   drawn for 276 x 144, to boxes no larger than home.
-- * Pairs well with: red, yellow and orange hearts; a squeeze under a
--   contracting ring or a strip under the ground wave. Not with dash fronts,
--   rails, the shield, the blue strip, or the recall (which clears the driver).
return function(kit, a)
    local clamp, ease = kit.clamp, kit.ease
    local function current()
        return {cx = Arena.currentx, cy = Arena.currenty + Arena.currentheight / 2,
                w = Arena.currentwidth, h = Arena.currentheight}
    end
    local home = current()
    local motion, glow, clearGlow
    kit.shapes = {home = {w = home.w, h = home.h}, strip = {w = 340, h = 72},
                  square = {w = 144, h = 144}, cell = {w = 112, h = 96}}

    -- MoveToAndResize takes the box's bottom; the heart keeps its offset from
    -- the centre, pushed in by a closing wall.
    local function apply(g)
        local x, y = Player.x, Player.y
        Arena.MoveToAndResize(g.cx, g.cy - 5 - g.h / 2, g.w, g.h, false, true)
        local lx, ly = g.w / 2 - 9, g.h / 2 - 9
        Player.MoveTo(clamp(x, -lx, lx), clamp(y, -ly, ly), true)
    end

    local function fits(g)
        g.w = clamp(g.w, 48, 360)
        g.h = clamp(g.h, 48, home.h)
        local room = (home.h - g.h) / 2
        g.cy = clamp(g.cy, home.cy - room, home.cy + room)
        g.cx = clamp(g.cx, 24 + g.w / 2, 616 - g.w / 2)
        return g
    end

    -- A duet that waits out a move resumes a frame before the driver's last
    -- step: finish such a move at once.
    local function settle()
        if motion and motion.running() and motion.left() <= 0.03 then
            motion.stop()
            apply(motion.goal)
            clearGlow()
        end
    end
    function kit.boxAt()
        settle()
        local g = current()
        return {dx = g.cx - home.cx, dy = g.cy - home.cy, w = g.w, h = g.h}
    end
    function kit.isHome()
        settle()
        local g = current()
        return not (motion and motion.running()) and math.abs(g.cx - home.cx) < 0.5
            and math.abs(g.cy - home.cy) < 0.5 and math.abs(g.w - home.w) < 0.5 and math.abs(g.h - home.h) < 0.5
    end

    local fixedBox = {cyan = true, purple = true, green = true}
    local function assertMovable()
        local soul = a.soulColor and a.soulColor()
        if fixedBox[soul] then
            error("DuetKit: the box cannot move while the heart is " .. soul .. " (its walls assume 276 x 144)", 3)
        end
    end
    local function requireHome(what)
        if not kit.isHome() then
            error("DuetKit: restore the box (kit.restore) and let it settle before " .. what, 3)
        end
    end
    -- The SOULs that are built on the home box refuse to start in another.
    for _, name in ipairs({"soul", "blueTrident"}) do
        local f = a[name]
        if f then a[name] = function(...) requireHome("a." .. name); return f(...) end end
    end
    if a.take then
        local take = a.take
        a.take = function(id, ...)
            if fixedBox[id] then requireHome("a.take(\"" .. id .. "\")") end
            return take(id, ...)
        end
    end

    -- Gold bars over the moving rims and a thin outline of the destination.
    clearGlow = function()
        if glow and glow.p.isactive then glow.p.Remove() end
        glow = nil
    end
    local function makeGlow(from, to)
        clearGlow()
        local host = a.place("empty", 0, 0, 0, math.huge, nil, nil, "BelowPlayer")
        host.previewAlpha, host.liveAlpha, host.memory = 0, 0, true
        host.motion = kit.pin
        local function bar()
            local s = CreateSprite("px", "BelowPlayer")
            s.SetParent(host.p.sprite)
            s.SetAnchor(0.5, 0.5)
            s.color32 = kit.gold
            s.alpha = 0
            return s
        end
        local function edges(g)
            return {g.cx - g.w / 2, g.cx + g.w / 2, g.cy - g.h / 2, g.cy + g.h / 2}
        end
        local e0, e1 = edges(from), edges(to)
        host.rims, host.outline = {}, {}
        for i = 1, 4 do
            if math.abs(e0[i] - e1[i]) > 0.5 then host.rims[i] = bar() end
            host.outline[i] = bar()
        end
        -- Rims: 5 px over the border of the live box. Outline: 2 px on the
        -- inner edge of the destination, both relative to the live centre.
        function host.draw(g, rimAlpha, lineAlpha)
            for i = 1, 4 do
                local vertical = i <= 2
                local sign = (i % 2 == 0) and 1 or -1
                local rim = host.rims[i]
                if rim then
                    if vertical then
                        rim.MoveTo(sign * (g.w / 2 + 2.5), 0); rim.Scale(5, g.h + 10)
                    else
                        rim.MoveTo(0, sign * (g.h / 2 + 2.5)); rim.Scale(g.w + 10, 5)
                    end
                    rim.alpha = rimAlpha
                end
                local line = host.outline[i]
                local ox, oy = to.cx - g.cx, to.cy - g.cy
                if vertical then
                    line.MoveTo(ox + sign * (to.w / 2 - 1), oy); line.Scale(2, to.h)
                else
                    line.MoveTo(ox, oy + sign * (to.h / 2 - 1)); line.Scale(to.w, 2)
                end
                line.alpha = lineAlpha
            end
        end
        glow = host
        return host
    end

    function kit.reshape(o)
        o = o or {}
        assertMovable()
        settle()
        if motion then motion.stop(); motion = nil end
        local now = current()
        local to = fits({cx = o.dx and home.cx + o.dx or now.cx, cy = o.dy and home.cy + o.dy or now.cy,
                         w = o.w or now.w, h = o.h or now.h})
        local lead, time = o.lead or 0.6, o.time or 0.6
        local from, settled
        local host = makeGlow(now, to)
        Audio.PlaySound("Warning", 0.30)
        motion = kit.ticker(lead + time, function(t)
            if not host.p.isactive then return end
            if t < lead then
                host.draw(current(), 0.30 + 0.55 * math.abs(math.sin(t * 9)), 0.30 + 0.30 * math.abs(math.sin(t * 9)))
                return
            end
            if not from then
                from = current()
                Audio.PlaySound("bwoar", 0.30)
            end
            local u = ease((t - lead) / time)
            local g = {cx = from.cx + (to.cx - from.cx) * u, cy = from.cy + (to.cy - from.cy) * u,
                       w = from.w + (to.w - from.w) * u, h = from.h + (to.h - from.h) * u}
            if t >= lead + time then g = to end
            apply(g)
            local fade = 1 - clamp((u - 0.75) / 0.25, 0, 1)
            host.draw(g, 0.85 * fade, 0.45 * fade)
            if t >= lead + time and not settled then
                settled = true
                clearGlow()
            end
        end, true)
        motion.goal = to
        return lead, lead + time
    end

    function kit.slide(o)
        o = o or {}
        return kit.reshape{dx = o.dx, dy = o.dy, lead = o.lead, time = o.time}
    end
    function kit.squeeze(o)
        o = o or {}
        return kit.reshape{w = o.w, h = o.h, lead = o.lead, time = o.time}
    end
    function kit.restore(o)
        o = o or {}
        if kit.isHome() then return 0, 0 end
        return kit.reshape{dx = 0, dy = 0, w = home.w, h = home.h, lead = o.lead or 0.45, time = o.time or 0.5}
    end
end
