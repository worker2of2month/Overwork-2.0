-- Blue SOUL platforming in the phase-two strip. Vines drift across on a beat,
-- Flowey's roots can line the floor so the heart has to keep to the vines,
-- the king's trident strikes the column the heart took off from, and the
-- floor can move to the ceiling, where the vines hang and the heart stands
-- on their undersides. A vine holds the heart from the side its leaves face:
-- upright vines while the floor is the bottom, hanging ones while it is the
-- ceiling, so the art tells which vines will catch the heart after a flip.
--
-- Libraries/bluesoul.lua (still used by BlueTrident) only lands on a
-- platform's top and counts pixels per frame. This library drives the heart
-- itself, in seconds, and lands on either face. The heart moves in real
-- time; the vines, roots and trident follow the attack clock, which phase
-- 2.5 slows with tempo = 0.85.
--
--   local P = require("BluePlatforms").new{tempo = 1}
--   P.deadlyFloor(true)                          -- the roots warn, then line the floor
--   P.platform{x = 282, y = -18, w = 36, speed = -60}
--   P.strike()                                   -- the next takeoff is struck
--   P.flip("up", 1.0)                            -- a second's cast, then the slam
--   P.update(Time.dt)        each frame;         P.clear() at the end
--
-- Positions are relative to the box centre with y up, as in CreateProjectile.
-- Hazards carry the duet's "danger" values: the roots "root", the trident
-- "trident", so the phase-two spells and OnHit keep working.
--
-- The state is plain data and M.step advances it, so the route search
-- (Native/tools/route_platforms.lua) plans on copies with the same physics,
-- as it does with Libraries/SoulSlide.lua.
local M = {}
local art = "asgore_phase2/strikes/"

-- px and seconds.
local K = {
    fall = 600,     -- gravity
    jump = 215,     -- takeoff speed: about 38 px high and 0.72 s aloft
    hop = 110,      -- letting go early cuts the rise to this: a tap hops about 13 px
    speed = 150,    -- along the floor; X halves it
    slam = 240,     -- towards the new floor when gravity turns
    edge = 3,       -- the heart stays on a vine until its centre is this far past the end
    thick = 3,      -- a vine's faces are 1.5 px either side of its y
    half = 8,       -- the heart's feet are 8 px from its centre, as the box walls count it
    rootDepth = 12, -- the roots fill this much of the floor's edge
    tile = 18       -- one runner sprite: vine widths round to whole tiles
}
-- The trident: warning after the takeoff, drive, time planted, and its width.
local T = {lead = 0.50, drive = 720, hold = 0.35, rise = 360, width = 21, wait = 2.0}
M.K, M.T = K, T

local function clamp(n, a, b) return math.max(a, math.min(b, n)) end

-- Each floor: +1 when it is the bottom, -1 when it is the ceiling. Heights
-- "away from the floor" are y times this sign.
local function signOf(gravity) return gravity == "up" and -1 or 1 end

local function emit(s, name, value)
    if s.events then s.events[#s.events + 1] = {name, value} end
end

local function find(s, id)
    for _, p in ipairs(s.platforms) do
        if p.id == id then return p end
    end
end

-- Where the heart's centre rests on a vine, measured away from the floor.
local function rest(y, sign) return y * sign + K.thick / 2 + K.half end

-- The art says which way a vine holds: leaves up while the floor is the
-- bottom, hanging while it is the ceiling. A vine with both holds either way.
local function holds(p, sign) return p.both or (p.hang and sign == -1) or (not p.hang and sign == 1) end

local function stepTrident(s, dt)
    local t = s.trident
    if t.phase == "armed" and (s.takeoff or s.clock >= t.giveUp) then
        -- It locks where the heart left the ground; a heart that never jumps
        -- is struck where it stands.
        t.phase, t.x, t.at, t.sign = "locked", s.takeoff or s.heart.x, s.clock + t.lead, signOf(s.gravity)
        emit(s, "lock", t.x)
    elseif t.phase == "locked" and s.clock >= t.at then
        t.phase, t.tip = "drive", s.H / 2 + 2
        emit(s, "drive", t.x)
    end
    if t.phase == "drive" then
        t.tip = t.tip - T.drive * dt
        if t.tip <= -s.H / 2 + 4 then
            t.tip, t.phase, t.at = -s.H / 2 + 4, "planted", s.clock + T.hold
            emit(s, "impact", t.x)
        end
    elseif t.phase == "planted" and s.clock >= t.at then
        t.phase = "rise"
        emit(s, "rise")
    elseif t.phase == "rise" then
        t.tip = t.tip + T.rise * dt
        if t.tip > s.H / 2 + 60 then t.phase = "idle" end
    end
end

-- Advances the state by dt real seconds. keys: l, r, u, d held, slow for X.
function M.step(s, keys, dt)
    local world = dt * s.tempo
    s.clock = s.clock + world
    s.takeoff = nil
    local h = s.heart
    local carrier = type(h.on) == "number" and find(s, h.on)
    for i = #s.platforms, 1, -1 do
        local p = s.platforms[i]
        p.lastX, p.lastY = p.x, p.y
        p.x, p.y = p.x + p.speed * world, p.y + p.vy * world
        -- A vine that has crossed the box leaves it.
        if (p.speed < 0 and p.x + p.w / 2 < -s.W / 2 - 2) or (p.speed > 0 and p.x - p.w / 2 > s.W / 2 + 2) then
            table.remove(s.platforms, i)
            if p == carrier then carrier = nil end
        end
    end
    if s.flip and s.clock >= s.flip.at then
        local old = s.gravity
        s.gravity, s.flip = s.flip.dir, nil
        if s.deadly then s.roots[old] = false end
        -- The heart is thrown at its new floor and lands before it can do much else.
        h.on, h.vh, h.slam = nil, -K.slam, true
        carrier = nil
        emit(s, "flip", s.gravity)
    end
    local sign = signOf(s.gravity)
    local roomX, roomY = s.W / 2 - K.half, s.H / 2 - K.half
    local u = h.y * sign
    if carrier then
        h.x, u = h.x + carrier.x - carrier.lastX, rest(carrier.y, sign)
    elseif type(h.on) == "number" then
        h.on = nil -- the vine left the box under the heart
        s.takeoff = h.x
    end
    local dir = (keys.r and 1 or 0) - (keys.l and 1 or 0)
    h.x = clamp(h.x + dir * K.speed * (keys.slow and 0.5 or 1) * dt, -roomX, roomX)
    if carrier and math.abs(h.x - carrier.x) > carrier.w / 2 + K.edge then
        h.on, s.takeoff = nil, h.x
    end
    -- The arrow away from the floor jumps; only a fresh press does.
    local held = sign == 1 and keys.u or keys.d
    local before = sign == 1 and h.heldU or h.heldD
    if h.on and held and not before then
        h.on, h.vh, s.takeoff = nil, K.jump, h.x
    end
    if not held and h.vh > K.hop then h.vh = K.hop end
    if not h.on then
        local nextU = u + h.vh * dt - K.fall * dt * dt / 2
        h.vh = h.vh - K.fall * dt
        if nextU < u then
            -- Falling: the highest face crossed this frame catches the heart.
            -- Vines are one-way, so a rising heart passes through them.
            local catch, at
            for _, p in ipairs(s.platforms) do
                if holds(p, sign) and math.abs(h.x - p.x) <= p.w / 2 + K.edge then
                    local now = rest(p.y, sign)
                    if u >= rest(p.lastY or p.y, sign) - 0.01 and nextU <= now and (not at or now > at) then
                        catch, at = p, now
                    end
                end
            end
            if catch then nextU, h.vh, h.on = at, 0, catch.id
            elseif nextU <= -roomY then nextU, h.vh, h.on = -roomY, 0, "floor" end
        end
        if nextU >= roomY then nextU, h.vh = roomY, math.min(h.vh, 0) end
        if h.on and h.slam then
            h.slam = false
            emit(s, "slam")
        end
        u = nextU
    end
    h.y = u * sign
    h.heldU, h.heldD = keys.u, keys.d
    stepTrident(s, world)
end

-- What would hit the heart now ("root" or "trident"), with margin extra pixels
-- around its 8 x 8 hitbox. Scorched gaps in the roots are not counted.
function M.hazard(s, margin)
    local h, reach = s.heart, 4 + (margin or 0)
    local edge = s.H / 2 - K.rootDepth
    for side, at in pairs(s.roots) do
        if at and s.clock >= at then
            if side == "down" and h.y - reach < -edge then return "root" end
            if side == "up" and h.y + reach > edge then return "root" end
        end
    end
    local t = s.trident
    if (t.phase == "drive" or t.phase == "planted") and math.abs(h.x - t.x) < T.width / 2 + reach
       and h.y * t.sign + reach > t.tip then
        return "trident"
    end
end

-- A copy for planning: plain data only, no sprites, no events.
function M.copy(s)
    local c = {}
    for k, v in pairs(s) do c[k] = v end
    c.events = nil
    c.heart, c.trident, c.roots = {}, {}, {down = s.roots.down, up = s.roots.up}
    for k, v in pairs(s.heart) do c.heart[k] = v end
    for k, v in pairs(s.trident) do c.trident[k] = v end
    if s.flip then c.flip = {dir = s.flip.dir, at = s.flip.at} end
    c.platforms = {}
    for i, p in ipairs(s.platforms) do
        local q = {}
        for k, v in pairs(p) do q[k] = v end
        c.platforms[i] = q
    end
    return c
end

-------------------------------------------------------------------------------
-- The attack: the state above plus its sprites and sounds.

local blueGlow, gold, steel = {60, 110, 255}, {245, 196, 105}, {245, 50, 82}

function M.new(options)
    options = options or {}
    local P = {}
    local s = {
        clock = 0, tempo = options.tempo or 1, gravity = options.gravity or "down",
        W = options.width or Arena.width, H = options.height or Arena.height,
        heart = {x = Player.x, y = Player.y, vh = 0}, platforms = {}, nextId = 1,
        deadly = false, roots = {down = false, up = false},
        trident = {phase = "idle"}, events = {}
    }
    P.state = s
    local cue = options.cue or function() end
    local oldColor, oldRotation = Player.sprite.color, Player.sprite.rotation
    local vines, roots = {}, {down = {}, up = {}}
    local aim, guide, spear, shaft, glow, glowFade
    local timeline = {}
    Player.SetControlOverride(true)
    Player.sprite.color = {0, 0, 1}
    Player.sprite.rotation = s.gravity == "up" and 180 or 0

    -- A vine: x, y (its middle line), w (rounded to whole 18 px runners),
    -- speed (px/s along x), vy, hang (hangs from the ceiling and holds the
    -- heart only while gravity is up; the default when it is), both (holds
    -- either way) and fade (seconds to fade in where it stands).
    function P.platform(o)
        local tiles = math.max(1, math.floor((o.w or 36) / K.tile + 0.5))
        local p = {id = s.nextId, x = o.x or 0, y = o.y or 0, w = tiles * K.tile, speed = o.speed or 0,
                   vy = o.vy or 0, hang = o.hang, both = o.both, born = s.clock, fade = o.fade}
        if p.hang == nil then p.hang = s.gravity == "up" end
        p.lastX, p.lastY = p.x, p.y
        s.nextId = s.nextId + 1
        s.platforms[#s.platforms + 1] = p
        return p
    end
    function P.remove(p)
        for i, q in ipairs(s.platforms) do
            if q == p then table.remove(s.platforms, i) return end
        end
    end

    -- Roots warn for `warn` seconds, then line whichever edge is the floor.
    -- While on, they move with the floor: a flip grows them on the new one.
    function P.deadlyFloor(on, warn)
        s.deadly = on
        if on then s.roots[s.gravity] = s.clock + (warn or 1.0)
        else s.roots.down, s.roots.up = false, false end
    end

    -- Arms the trident: it hovers over the heart, locks on the column of the
    -- next takeoff, holds there for `lead` seconds and drives down to the
    -- floor. With x it locks on that column at once. One strike at a time:
    -- arming again cancels the one in progress.
    function P.strike(o)
        o = o or {}
        local t = s.trident
        t.lead, t.giveUp = o.lead or T.lead, s.clock + (o.wait or T.wait)
        t.phase = "armed"
        if o.x then t.phase, t.x, t.at, t.sign = "locked", o.x, s.clock + t.lead, signOf(s.gravity) end
        if t.phase == "locked" then s.events[#s.events + 1] = {"lock", t.x} end
    end

    -- The king casts for `lead` seconds while the new floor glows (and grows
    -- its roots, if the floor is deadly); then gravity turns.
    function P.flip(dir, lead)
        if dir == s.gravity and not s.flip then return end
        s.flip = {dir = dir, at = s.clock + (lead or 0)}
        if s.deadly then s.roots[dir] = s.flip.at end
        s.events[#s.events + 1] = {"cast", dir}
    end

    function P.at(time, action) timeline[#timeline + 1] = {time, action} end
    function P.now() return s.clock end
    function P.gravity() return s.gravity end

    -- Chain Break: a break burns the roots near the heart for a moment
    -- (scorch); they grow back with the same warning. A trident hit it absorbs
    -- disarms the trident and clears the roots for a moment (disperse).
    local function burn(x, y, radius, seconds)
        for _, side in pairs(roots) do
            for _, tile in ipairs(side) do
                if not radius or (tile.x - x) ^ 2 + (tile.y - y) ^ 2 <= radius ^ 2 then
                    tile.dormant = s.clock + seconds
                end
            end
        end
    end
    function P.scorch(x, y, radius) burn(x, y, radius, 1.6) end
    function P.disperse()
        local t = s.trident
        if t.phase == "drive" or t.phase == "planted" then t.phase = "rise"
        elseif t.phase ~= "rise" then t.phase = "idle" end
        burn(0, 0, nil, 0.75)
    end

    local function sprite(image, layer, tint)
        local sp = CreateSprite(image, layer)
        if tint then sp.color32 = tint end
        return sp
    end

    local function drawRoots(ox, oy)
        for side, at in pairs(s.roots) do
            local tiles = roots[side]
            if not at then
                for _, tile in ipairs(tiles) do
                    if tile.p.isactive then tile.p.Remove() end
                end
                roots[side] = {}
            else
                local sign = signOf(side)
                if #tiles == 0 then
                    for x = -s.W / 2 + 5, s.W / 2 - 5, 10 do
                        local y = -sign * (s.H / 2 - K.rootDepth / 2)
                        local p = CreateProjectile(art .. "briar0", x, y, "ArenaClipped")
                        p.sprite.rotation = side == "up" and 180 or 0
                        tiles[#tiles + 1] = {p = p, x = x, y = y, dormant = -1}
                    end
                end
                for i, tile in ipairs(tiles) do
                    local wait = math.max(at, tile.dormant) - s.clock
                    local live = wait <= 0
                    local sp = tile.p.sprite
                    if live ~= tile.live then
                        tile.live = live
                        sp.Set(art .. (live and "briar2" or "briar0"))
                        tile.p.SetVar("danger", live and "root" or nil)
                    end
                    if live then sp.alpha = 1
                    elseif tile.dormant > s.clock and wait > 0.5 then sp.alpha = 0
                    else sp.alpha = 0.30 + 0.30 * math.abs(math.sin(s.clock * 9 + i * 0.4)) end
                end
            end
        end
    end

    local function drawVines(ox, oy)
        local seen = {}
        for _, p in ipairs(s.platforms) do
            seen[p.id] = true
            local tiles = vines[p.id]
            if not tiles then
                tiles = {}
                for i = 1, p.w / K.tile do
                    local sp = sprite(art .. "runner", "ArenaClipped")
                    sp.rotation = p.hang and 180 or 0
                    tiles[i] = sp
                end
                vines[p.id] = tiles
            end
            -- The runner's stem sits 1.5 px below its middle row; hanging, above.
            local alpha = p.fade and math.min(1, (s.clock - p.born) / p.fade) or 1
            for i, sp in ipairs(tiles) do
                sp.MoveToAbs(ox + p.x - p.w / 2 + K.tile * (i - 0.5), oy + p.y + (p.hang and -1.5 or 1.5))
                sp.alpha = alpha
            end
        end
        for id, tiles in pairs(vines) do
            if not seen[id] then
                for _, sp in ipairs(tiles) do sp.Remove() end
                vines[id] = nil
            end
        end
    end

    local function drawTrident(ox, oy)
        local t = s.trident
        local sign = t.sign or signOf(s.gravity)
        local showAim = t.phase == "armed" or t.phase == "locked"
        if showAim then
            -- Over the box, outside it: the king's aim follows the heart until it locks.
            aim = aim or sprite(art .. "planted", "Top")
            aim.rotation = sign == 1 and 0 or 180
            aim.alpha = t.phase == "armed" and 0.45 or 1
            local x = t.phase == "armed" and s.heart.x or t.x
            aim.MoveToAbs(ox + x, oy + sign * (s.H / 2 + 28))
        elseif aim then aim.Remove(); aim = nil end
        if t.phase == "locked" then
            if not guide then
                guide = sprite("px", "ArenaClipped", gold)
                guide.Scale(2, s.H)
            end
            guide.MoveToAbs(ox + t.x, oy)
            guide.alpha = 0.45 + 0.40 * math.abs(math.sin(s.clock * 12))
        elseif guide then guide.Remove(); guide = nil end
        local out = t.phase == "drive" or t.phase == "planted" or t.phase == "rise"
        if out then
            if not spear then
                spear = CreateProjectile(art .. "planted", t.x, 0, "ArenaClipped")
                spear.ppcollision = true
                shaft = CreateProjectile("px", t.x, 0, "ArenaClipped")
                shaft.sprite.color32 = steel
            end
            local danger = t.phase ~= "rise" and "trident" or nil
            spear.SetVar("danger", danger)
            shaft.SetVar("danger", danger)
            spear.sprite.rotation = sign == 1 and 0 or 180
            spear.MoveTo(t.x, sign * (t.tip + 25.5))
            -- Above the head, the shaft runs on out of the box.
            local from, to = t.tip + 51, s.H / 2 + 2
            if to > from then
                shaft.sprite.Scale(3, to - from)
                shaft.MoveTo(t.x, sign * (from + to) / 2)
            else shaft.MoveTo(t.x, sign * 400) end
        elseif spear then
            spear.Remove(); shaft.Remove()
            spear, shaft = nil, nil
        end
    end

    local function drawGlow(ox, oy)
        if s.flip then
            local sign = signOf(s.flip.dir)
            if not glow then
                glow = sprite("px", "ArenaClipped", blueGlow)
                glow.Scale(s.W, 4)
            end
            glow.MoveToAbs(ox, oy - sign * (s.H / 2 - 2))
            glow.alpha = 0.35 + 0.30 * math.abs(math.sin(s.clock * 15))
            glowFade = nil
        elseif glow then
            glowFade = glowFade or s.clock
            glow.alpha = 1 - (s.clock - glowFade) / 0.25
            if glow.alpha <= 0 then glow.Remove(); glow = nil end
        end
    end

    local sounds = {
        lock = {"eyeflash"}, drive = {"spearswing"}, impact = {"hammerhit", 0.6},
        cast = {"spawn", 0.40}, flip = {"switch", 0.45}, slam = {"hammerhit", 0.30}
    }
    function P.update(dt)
        if P.cleared then return end
        -- Choreography first, so a vine placed now moves this frame.
        for i = #timeline, 1, -1 do
            if s.clock >= timeline[i][1] then
                local action = table.remove(timeline, i)[2]
                action(P)
            end
        end
        local ox, oy = Player.absx - Player.x, Player.absy - Player.y
        local keys = {l = (Input.Left or 0) > 0, r = (Input.Right or 0) > 0, u = (Input.Up or 0) > 0,
                      d = (Input.Down or 0) > 0, slow = require("SoulAction").slow()}
        M.step(s, keys, dt)
        for _, e in ipairs(s.events) do
            local sound = sounds[e[1]]
            if sound then Audio.PlaySound(sound[1], sound[2] or 0.5) end
            if e[1] == "impact" then Misc.ShakeScreen(16, 3, true) end
            if e[1] == "slam" then Misc.ShakeScreen(10, 3, true) end
            if e[1] == "flip" then Player.sprite.rotation = s.gravity == "up" and 180 or 0 end
            cue(e[1], e[2])
        end
        s.events = {}
        Player.MoveTo(s.heart.x, s.heart.y, true)
        drawRoots(ox, oy)
        drawVines(ox, oy)
        drawTrident(ox, oy)
        drawGlow(ox, oy)
    end

    function P.clear()
        if P.cleared then return end
        P.cleared = true
        for _, side in pairs(roots) do
            for _, tile in ipairs(side) do
                if tile.p.isactive then tile.p.Remove() end
            end
        end
        -- A death can discard the wave's projectiles first; sprites stay until removed.
        for _, tiles in pairs(vines) do
            for _, sp in ipairs(tiles) do
                if sp.isactive then sp.Remove() end
            end
        end
        for _, v in pairs({aim, guide, spear, shaft, glow}) do
            if v.isactive then v.Remove() end
        end
        Player.sprite.color, Player.sprite.rotation = oldColor, oldRotation
        Player.SetControlOverride(false)
        if M.active == P then M.active = nil end
    end

    -- The route search reads the running attack from here.
    M.active = P
    return P
end

return M
