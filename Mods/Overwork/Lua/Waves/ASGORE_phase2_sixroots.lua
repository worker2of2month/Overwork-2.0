-- Gold lanes and translucent projectiles preview their own geometry before a strike.
local firstPhaseDamage = require "AsgoreDamage"
local path = "asgore_phase2/"
local pattern = Encounter.phaseTwoFinalDefense and "finale" or Encounter.phaseTwoPattern or "roots"
local repeatedDuet = Encounter.phaseTwoRepeat and pattern
-- Root magic (Libraries/AsgoreMagic.lua). Breach widens the openings of the
-- helpers below and of DuetKit, and halves root damage in strike. Chain Break
-- absorbs the wave's first two hits: each clears the projectiles within
-- chainRadius of the heart and shields it for a moment. Rime slows the
-- attack clock (tempo); the Encounter keeps fire from catching.
local spell = Encounter.phaseTwoSpell
local breach = spell == "breach"
local chainCharges, chainRadius = spell == "chain" and 2 or 0, 60
local shieldUntil = -1
local taunted, stagger = Encounter.asgoreTauntedWave, Encounter.phaseTwoStagger
local objects, clock, nextCue = {}, 0, 0
local pi = math.pi
local seedArt = {path.."strikes/seed0", path.."strikes/seed1", path.."strikes/seed2"}
local fireFrames = {path.."strikes/ember0", path.."strikes/ember1", path.."strikes/ember2"}
local gold, pale = {245, 196, 105}, {178, 248, 201}
local extraSpearWarning = taunted and 0.40 or 0
local maxTier = Encounter.campaignMaxTier or 5
local difficulty = Encounter.campaignDifficulty or 3
-- See Libraries/Telegraphs.lua: the same warnings on every difficulty.
local sparseWarnings = not require("Telegraphs").detailed
local balance = ({
    {hedgeSpeed = 0.80, extraGap = 27, damageScale = 0.60},
    {hedgeSpeed = 0.90, extraGap = 18, damageScale = 0.80},
    {hedgeSpeed = 1.00, extraGap = 0,  damageScale = 1.15}
})[difficulty]
local withSouls = Encounter.phaseTwoSoulsActive == true
-- The duet's place in its deck: 2.0 is a short tutorial of six duets, 2.5 the
-- fight of sixteen (see prepareSecondTurn in Encounters/Encounter Asgore.lua).
local position = Encounter.phaseTwoDuetIndex or 1
-- 2.0 teaches at a low tier; 2.5 ramps up duet by duet.
-- 2.5 hardens across its sixteen duets (capped by the campaign's max tier).
local fightTiers = {
    {1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2},
    {2, 2, 2, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 4, 4, 4},
    {3, 3, 3, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5}
}
local function duetTier()
    if withSouls then return fightTiers[difficulty][math.min(16, position)] end
    return difficulty == 3 and 2 or 1
end
local tier = Encounter.phaseTwoFinalDefense and maxTier or math.min(maxTier, duetTier())
local reprise = withSouls
-- The old finale also plays as an ordinary 2.5 duet, concord.
local finaleLike = pattern == "finale" or pattern == "concord"
-- Phase 2.5 runs its attack clock slower. Warnings, flights and gaps stretch
-- together, so each duet keeps its shape at a calmer speed. The actors'
-- gestures are told in real seconds. Rime slows the clock by another 15 %;
-- what runs on real time (the green shield's spears, Libraries/BlueTrident.lua,
-- the heart itself) keeps its pace.
local tempo = (Encounter.phaseTwoSoulsActive == true and 0.85 or 1) * (spell == "rime" and 0.85 or 1)

local function hint(key)
    Encounter.Call("PhaseTwoSignal", key)
end

local function clamp(value, lo, hi)
    return math.max(lo, math.min(hi, value))
end

local function place(image, x, y, delay, duration, motion, danger, layer)
    local p = CreateProjectile(image, x, y, layer or "ArenaClipped")
    local o = {p = p, x = x, y = y, start = clock + delay, duration = duration,
               motion = motion, danger = danger}
    -- Hidden until the object loop gives it its look: a piece made during the
    -- loop (a kit.after callback) is not reached until the next frame.
    p.sprite.alpha = 0
    objects[#objects + 1] = o
    return o
end

-- Previews, ghost walls, the live pop and warning signs (Libraries/AttackLook.lua).
local attackLook = require "AttackLook"
local look = attackLook.new()
-- Warning signs at the point an attack enters the box, one per spot (within
-- 24 px), DuetKit's and the duets' own included. Each entry is a sign sprite
-- on its wave object (host); own marks a sign of ours and single() a
-- telegraph that is nothing but its sign: either may be stretched to cover a
-- later attack at the same spot. moving: the sprite's own place in the box
-- counts (DuetKit's telegraphs follow the box and may move).
local signs = {}
-- When a sign wanted at x, y from delay to delay + life (wave seconds from now)
-- may start: nil if a sign there already covers it (one of ours is stretched
-- to), else delay or the end of a sign there that covers only its start.
local function signFree(x, y, life, delay)
    delay = delay or 0
    local from, to = clock + delay, clock + delay + life
    local free = delay
    for i = #signs, 1, -1 do
        local s = signs[i]
        local h = s.host
        if not s.sprite.isactive or not h.p.isactive or h.start + h.duration <= clock then
            table.remove(signs, i)
        else
            local sx, sy = s.x, s.y
            if s.moving then sx, sy = s.sprite.x, s.sprite.y end
            local a, b = h.start, h.start + h.duration
            if math.abs(sx - x) < 24 and math.abs(sy - y) < 24 and a <= from + 0.05 and b >= from - 0.05 then
                if b >= to - 0.05 then return nil end
                if s.own or (s.single and s.single()) then h.duration = to - a; return nil end
                free = math.max(free, b - clock)
            end
        end
    end
    return free
end
local function noteSign(sprite, x, y, host, own, moving, single)
    signs[#signs + 1] = {sprite = sprite, x = x, y = y, host = host, own = own, moving = moving, single = single}
end
-- The sign hangs on an empty wave object, which the route bots skip.
local function sign(x, y, life, delay)
    delay = delay or 0
    if not life or life <= 0 then return end
    local free = signFree(x, y, life, delay)
    if not free or delay + life - free < 0.1 then return end
    local host = place("empty", x, y, free, delay + life - free, function(o, t)
        if o.mark.isactive then o.mark.alpha = attackLook.signAlpha(t) end
    end)
    host.previewAlpha, host.liveAlpha = 0, 0
    host.p.sprite.alpha = 0
    host.mark = look.sign(host.p.sprite, 0, 0, free > 0)
    noteSign(host.mark, x, y, host, true)
    return host
end

local function clear(keepMemory)
    for i = #objects, 1, -1 do
        local o = objects[i]
        if not (keepMemory and o.memory) then
            if o.p.isactive then o.p.Remove() end
            table.remove(objects, i)
        end
    end
end

local function line(lane, horizontal, delay)
    local o = place("px", horizontal and 0 or lane, horizontal and lane or 0, 0, delay)
    o.p.sprite.color32 = gold
    o.p.sprite.Scale(horizontal and 276 or 2, horizontal and 2 or 144)
    o.pulse = true
end

local function linear(o, t)
    o.p.MoveTo(o.x + t * o.vx, o.y + t * o.vy)
end

local function shot(image, x, y, vx, vy, delay, duration, danger)
    local o = place(path..image, x, y, delay, duration, linear, danger or "root")
    o.vx, o.vy = vx, vy
    o.p.ppcollision = true
    return o
end

local function seed(x, y, vx, vy, delay, duration)
    local o = shot("strikes/seed0", x, y, vx, vy, delay, duration)
    o.p.sprite.SetAnimation(seedArt, 0.12)
    return o
end

local function rootLines(horizontal, aim)
    local half = horizontal and 138 or 72
    local spacing = 48 - 2 * (tier - 1)
    local lanes = breach and {aim - spacing, aim + spacing} or {aim - spacing, aim, aim + spacing}
    for _, lane in ipairs(lanes) do
        if math.abs(lane) < (horizontal and 70 or 134) then
            line(lane, horizontal, 0.96)
            for i = 0, math.ceil(2 * half / 10) do
                local at = -half + 2 * half * i / math.ceil(2 * half / 10)
                local delay = 0.72 + 0.23 * (1 - math.abs(at) / half)
                local o = place(path.."strikes/briar0", horizontal and at or lane,
                                horizontal and lane or at, delay, 0.63, nil, "root")
                o.p.sprite.rotation = horizontal and 90 or 0
                o.liveArt = path.."strikes/briar2"
                o.p.ppcollision = true
            end
        end
    end
    Audio.PlaySound("Warning", 0.30)
end

-- The king finishes the gesture even when Chain Break disperses the projectile.
local spearBeats = {}
local function spearBeat(at, action, style, seconds)
    spearBeats[#spearBeats+1] = {at=at, action=action, style=style, seconds=(seconds or 0) / tempo}
end

-- The first phase's coloured swing (Libraries/ColoredSwing.lua). The king
-- darkens and his eye flashes the colour; after lead he strikes and the
-- crescent stays over the box for hold. The caller places the collision.
local coloredSwing = require "ColoredSwing"
local swingSide = 1
local function swing(kind, lead, hold)
    local side = swingSide
    swingSide = -swingSide
    Encounter.Call("PhaseTwoCue", {kind == "move" and "silhouetteMove" or "silhouetteStill", (lead + hold) / tempo})
    Encounter.Call("PhaseTwoSpear", {"windup", lead / tempo, "drive"})
    spearBeat(clock + lead, "release", "drive")
    local strike = place("empty", 0, 0, lead, math.max(hold, 0.2), function(o)
        if o.struck then return end
        o.struck = true
        coloredSwing.strike(kind, side, hold / tempo)
    end)
    strike.previewAlpha, strike.liveAlpha = 0, 0
    Audio.PlaySound("eyeflash", 0.42)
end
local function spearWindup(delay, style)
    delay = delay + extraSpearWarning
    if stagger then delay = delay + 0.48; stagger = false end
    Encounter.Call("PhaseTwoSpear", {"windup", delay / tempo, style})
    spearBeat(clock+delay, "release", style)
    return delay
end

-- The king winds up and releases lead real seconds later, for attacks timed
-- on their own clock (the green SOUL's guard, Libraries/PhaseTwoSoulBeats.lua).
local function throw(lead, style)
    Encounter.Call("PhaseTwoSpear", {"windup", lead, style})
    spearBeat(clock + lead * tempo, "release", style)
end

local function spears(lanes, horizontal, dir, delay)
    local style = horizontal and (dir > 0 and "thrustRight" or "thrustLeft") or "drive"
    local pace = finaleLike and 1.42 or 1
    delay = spearWindup(delay, style)
    local aim, near = horizontal and Player.y or Player.x, nil
    for i, lane in ipairs(lanes) do
        line(lane, horizontal, delay)
        local x, y = horizontal and -dir * 149 or lane, horizontal and lane or 86
        local o = shot("strikes/lance", x, y, horizontal and dir * 300 * pace or 0,
                       horizontal and 0 or -248 * pace, delay, (horizontal and 1.10 or 0.80) / pace, "trident")
        o.p.sprite.rotation = horizontal and (dir > 0 and 270 or 90) or 180
        if not near or math.abs(lane - aim) < math.abs(near - aim) then near = lane end
    end
    -- The lances fly in from off the box: a sign where the one nearest the heart enters.
    if near then
        if horizontal then sign(-dir * 126, clamp(near, -58, 58), delay)
        else sign(clamp(near, -130, 130), 58, delay) end
    end
    Audio.PlaySound("Warning_2", 0.31)
end

-- Lock the diagonal to the SOUL once. The glint and the thrown weapon use the
-- same intercept, including when the player is against a wall.
local function diagonal(dir)
    local slope = Player.y > 0 and -0.46 or 0.46
    slope = slope * dir
    local intercept = Player.y - Player.x * slope
    local style = dir > 0 and "cutRight" or "cutLeft"
    local warning = spearWindup(reprise and 0.62 or 0.76, style)
    local passes = reprise and not breach and maxTier > 2 and 2 or 1
    for pass = 1, passes do
        local b = intercept + (pass-1) * (Player.y > 0 and -32 or 32)
        local lead = (pass-1) * 0.38
        local delay = warning + lead
        local guide = place("px", 0, b, lead, warning)
        guide.p.sprite.Scale(320 * math.sqrt(1+slope*slope), 2)
        guide.p.sprite.rotation = math.deg(math.atan(slope))
        guide.p.sprite.color32, guide.pulse, guide.previewAt = gold, true, guide.start
        local x, vx = -158*dir, 295*dir
        local lance = shot("strikes/lance", x, b+x*slope, vx, vx*slope, delay, 1.12, "trident")
        lance.p.sprite.rotation = math.deg(math.atan(vx*slope, vx)) - 90
        if pass > 1 then
            spearBeat(clock+delay-0.21, "repeat", style, 0.21)
            spearBeat(clock+delay, "release", style)
        end
    end
    -- The lance flies in from off the box: a sign where the first one enters.
    local ex = -126 * dir
    local ey = intercept + ex * slope
    if math.abs(ey) > 58 then
        ey = ey > 0 and 58 or -58
        ex = clamp((ey - intercept) / slope, -126, 126)
    end
    sign(ex, ey, warning)
    Audio.PlaySound("Warning_2", 0.31)
end

local function hubX(o, t)
    return o.cx + (o.travel or 0) * (1-math.cos(pi * t/o.duration)) * 0.5
end

local function orbit(o, t)
    local r, angle = o.radius + o.dr * t, o.angle + o.spin * t
    if o.reverseSweep then
        -- Slow to a stop before the return stroke while the hub keeps moving.
        angle = o.angle + o.spin * 1.55 * math.sin(pi * t / o.duration)
    end
    o.p.MoveTo(hubX(o, t) + math.cos(angle) * r, o.cy + math.sin(angle) * r)
    if o.blade then o.p.sprite.rotation = math.deg(angle) - 90 end
end

local function orbitPiece(image, cx, cy, r, angle, spin, dr, delay, duration)
    local o = place(path..image, cx + r * math.cos(angle), cy + r * math.sin(angle),
                    delay, duration, orbit, "root")
    o.cx, o.cy, o.radius, o.angle, o.spin, o.dr = cx, cy, r, angle, spin, dr
    o.p.ppcollision = true
    return o
end

local function halo(x, y, radius, opening, spin, speed, duration, travel)
    local halfGap = (breach and 90 or 45) - 3 * (tier - 1)
    local arc = 360 - 2 * halfGap
    local steps = math.ceil(arc / 15)
    for i = 0, steps do
        local angle = opening + math.rad(halfGap + arc * i / steps)
        local o = orbitPiece("strikes/seed0", x, y, radius, angle,
                             spin * (1 + 0.10 * (tier - 1)), speed, 0.72, duration)
        o.travel = travel
        o.p.sprite.SetAnimation(seedArt, 0.12)
        if i == 0 or i == steps then o.p.sprite.color32 = pale end
    end
    Audio.PlaySound("blink", 0.36)
end

local function ring(direction)
    local x, y = clamp(Player.x, -105, 105), clamp(Player.y, -40, 40)
    halo(x, y, 85, x > 0 and pi or 0, direction * 0.29, -33, 2.42)
end

local function slopingHedge(o, t)
    local rise = o.drift * (1 - math.cos(pi * t / o.duration)) / 2
    o.p.MoveTo(o.x + t * o.vx, o.y + rise)
end

-- Set once the SOULs exist: the colour the heart has now, if any.
local soulColor = function() end
local function hedgeRow(dir, gap, delay, vertical, drift)
    local opening = (breach and 34 or 21) - (tier - 1) + balance.extraGap
    -- A sliding heart cannot stop in the opening, so it gets a wider one.
    if soulColor() == "orange" then opening = opening + 10 end
    local speed = (143 + 6 * (tier - 1)) * balance.hedgeSpeed
    if finaleLike then speed = speed * 1.40 end
    local edge = vertical and 68 or 134
    local limit = (vertical and 142 or 76) + math.abs(drift or 0)
    for side = -1, 1, 2 do
        for offset = opening, limit + math.abs(gap), 9 do
            local across = gap + side * offset
            if math.abs(across) > limit then break end
            local x, y = -dir * edge, across
            local vx, vy = dir * speed, 0
            if vertical then x, y, vx, vy = y, x, vy, vx end
            local o = shot("strikes/briar2", x, y, vx, vy, delay, (2 * edge + 12) / speed)
            if drift then o.drift, o.motion = drift, slopingHedge end
            if vertical then o.p.sprite.rotation = dir > 0 and 0 or 180
            else o.p.sprite.rotation = dir > 0 and 270 or 90 end
            o.previewAt = o.start - 0.64
            if offset == opening then o.p.sprite.color32 = pale end
        end
    end
end

local function hedge(dir, gap)
    local nextGap = gap > 0 and gap - 46 or gap + 46
    local count = breach and 2 or math.min(4, maxTier)
    for i = 1, count do
        local lane = i % 2 == 1 and gap or nextGap
        local drift = repeatedDuet == "hedge" and (lane > 0 and 24 or -24) or nil
        hedgeRow(dir, lane, 0.70 + (i - 1) * 0.68, false, drift)
    end
    Audio.PlaySound("Warning_2", 0.30)
end

local function bud(x, y, delay)
    local o = place(path.."strikes/pod0", x, y, 0, delay)
    o.p.sprite.SetAnimation({path.."strikes/pod0", path.."strikes/pod1", path.."strikes/pod2"}, delay / 3)
    o.p.sprite.loopmode = "ONESHOT"
    o.pulse = true
    return o
end
-- Set once the SOULs exist: a yellow heart may shoot a flower bud before it opens.
local offerPod = function() end

local function aimBud(side, warning)
    local tx, ty = Player.x, Player.y
    local x, y = 131*side, (ty > 0 and -1 or 1) * (side == -1 and 58 or 26)
    local mark = place(path.."knot", tx, ty, 0, warning)
    mark.p.sprite.color32, mark.pulse = pale, true
    local core, seeds = bud(x, y, warning), {}
    local aim = math.atan(ty - y, tx - x)
    local speed = 150 + 6 * (tier - 1)
    local count = breach and 1 or 3
    local spread = side == 1 and math.rad(2 * (tier - 1)) or 0
    for i = 1, count do
        local angle = aim + (i - (count + 1) / 2) * spread
        local dx, dy = math.cos(angle), math.sin(angle)
        seeds[i] = seed(x, y, speed * dx, speed * dy, warning + (i-1)*0.13, 2.05)
    end
    offerPod(core, seeds)
    return mark
end

local function crossfire()
    -- Lock the second aim after the first dodge and show its own warning in full.
    local first = aimBud(-1, 0.72)
    if tier >= 2 then
        first.expire = function() aimBud(1, 0.84 - 0.04 * (tier - 2)) end
    else
        aimBud(1, 0.93)
    end
    Audio.PlaySound("toss", 0.30)
end

local function fireBloom(x, y, angle)
    local lead = 0.92
    local count = 4 + difficulty - (breach and 1 or 0)
    local core = bud(x, y, lead)
    core.p.sprite.color32 = {255, 139, 66}
    local petals = {}
    -- The same petals mark the flower and fly out along its visible spokes.
    for i = 1, count do
        local heading = angle + i * 2 * pi / count
        local dx, dy = math.cos(heading), math.sin(heading)
        local petal = shot("strikes/ember0", x + 17 * dx, y + 17 * dy,
                           92 * dx, 92 * dy, lead, 2.4, "fire")
        petal.p.sprite.SetAnimation(fireFrames, 0.11)
        petal.p.sprite.rotation = math.deg(heading) - 90
        petal.previewAlpha = 0.62
        petals[#petals + 1] = petal
    end
    offerPod(core, petals)
    Audio.PlaySound("blink", 0.30)
end

local function bloom(x, y, angle)
    local n, delay = breach and 7 or 10, 0.92
    local core, petals = bud(x, y, delay), {}
    for i = 1, n do
        local a = angle + i * 2 * pi / n
        local dx, dy = math.cos(a), math.sin(a)
        -- The buds open visibly into separate petals. Each petal then drifts outward.
        local o = seed(x + 11 * dx, y + 11 * dy, 92 * dx, 92 * dy, delay, 2.4)
        o.p.sprite.color32 = gold
        petals[#petals + 1] = o
        if not breach then
            local twist = a + pi/n
            local petal = orbitPiece("strikes/seed0", x, y, 11, twist,
                                     angle >= 0 and 0.44 or -0.44, 80, delay+0.38, 2.42)
            petal.p.sprite.SetAnimation(seedArt, 0.12)
            petal.previewAt = petal.start - 0.40
            petals[#petals + 1] = petal
        end
    end
    offerPod(core, petals)
    Audio.PlaySound("blink", 0.30)
end

local function saveMark(life)
    local x, y = clamp(Player.x, -128, 128), clamp(Player.y, -63, 63)
    local o = place(path.."memory", x, y, 0, life)
    o.p.sprite.Scale(1.6, 1.6)
    o.p.sprite.color32 = gold
    o.pulse, o.memory = true, true
    Audio.PlaySound("blink", 0.33)
    return {x = x, y = y}
end

local recallCover, recallElapsed
-- The arena stays dark for a third of a second while the heart is pulled back.
local recallDarkness = 1/3

local function finishRecall()
    if not recallCover then return end
    recallCover.Remove()
    recallCover = nil
    Encounter.phaseTwoTeleporting = false
    Player.SetControlOverride(false)
end

local function recall()
    clear(false)
    if Player.x == 0 and Player.y == 0 then return end

    recallCover = CreateSprite("px", "Default")
    local scale = math.min(Misc.WindowWidth / 640, Misc.WindowHeight / 480)
    recallCover.Scale(math.ceil(Misc.WindowWidth / scale), math.ceil(Misc.WindowHeight / scale))
    recallCover.MoveTo(320 + Misc.cameraX, 240 + Misc.cameraY)
    recallCover.color32 = {0, 0, 0}
    recallCover.alpha = 0.85
    recallElapsed = 0
    Encounter.phaseTwoTeleporting = true
    Player.SetControlOverride(true)
    Player.MoveTo(0, 0, true)
    Audio.PlaySound("transition")
    hint("pull")
    -- The attack clock resumes on reveal, so strikes on the old marks get their full warning.
    coroutine.yield(0)
end

-- The bud on an old mark bursts into a ring of seeds. After a teleport the
-- seeds cross most of the box; elsewhere they only cover the footprint.
local function footprint(mark, delay, afterTeleport)
    local reach, n = breach and 22 or 33, breach and 6 or 8
    local speed = 55
    if afterTeleport then reach, speed = breach and 64 or ({80, 100, 120})[difficulty], 80 end
    bud(mark.x, mark.y, delay)
    for i = 1, n do
        local a = 2 * pi * i / n
        local dx, dy = math.cos(a), math.sin(a)
        seed(mark.x + 7 * dx, mark.y + 7 * dy, speed * dx, speed * dy, delay, reach / speed)
    end
end

local function retrace(trail)
    local delay = 0.90
    for i = #trail, 2, -1 do
        local from, to = trail[i], trail[i-1]
        local dx, dy = to.x - from.x, to.y - from.y
        local length = math.sqrt(dx*dx + dy*dy)
        local duration = math.max(0.35, length / 170)
        local preview = place("px", (from.x+to.x)/2, (from.y+to.y)/2, 0, delay)
        preview.p.sprite.Scale(math.max(2, length), 2)
        preview.p.sprite.rotation = math.deg(math.atan(dy, dx))
        preview.p.sprite.color32, preview.pulse = pale, true
        for bead = 0, (breach and 0 or 2) do
            local o = seed(from.x, from.y, dx/duration, dy/duration, delay+bead*0.12, duration)
            o.p.sprite.color32 = pale
        end
        delay = delay + duration
    end
end

local function vents(offset)
    for i = -2, 2 do
        local x = offset + i * 56
        if math.abs(x) < 134 then
            -- The ceiling vents rake the spaces between the floor jets.
            local dir = repeatedDuet == "vents" and i % 2 ~= 0 and -1 or 1
            local shift = dir < 0 and (x > 0 and -26 or 26) or 0
            local vx = shift * 143 / 134
            bud(x, -66 * dir, 0.90)
            if dir < 0 then
                local guide = place("px", x+shift/2, 0, 0, 0.90)
                guide.p.sprite.Scale(math.sqrt(134^2 + shift^2), 2)
                guide.p.sprite.rotation = math.deg(math.atan(-134, shift))
                guide.p.sprite.color32, guide.pulse = gold, true
            else
                line(x, false, 0.90)
            end
            for bead = 0, 4 do
                local o = shot("thorn", x, -67 * dir, vx, 143 * dir, 0.90 + bead * 0.15, 1.08)
                if dir < 0 then o.p.sprite.rotation = math.deg(math.atan(-143, vx)) - 90 end
                if breach then o.p.sprite.Scale(0.65, 0.80) end
            end
            if not breach then
                -- Alternate inward and outward pairs: one lane closes as its neighbour opens.
                local side = i % 2 == 0 and 1 or -1
                local o = seed(x + 7 * side, -58 * dir, (10 + 2 * tier) * side + shift*118/134, 118 * dir, 1.07, 1.15)
                o.p.sprite.color32 = gold
            end
        end
    end
    Audio.PlaySound("Warning", 0.32)
end

local function scythe(x, angle, dir)
    local rmax = breach and 58 or 82
    local travel = (x > 0 and -1 or 1) * (reprise and 82 or 58)
    local hub = place(path.."knot", x, 0, 0.82, 2.35, function(o,t)
        o.p.MoveTo(hubX(o,t), 0)
    end, "root")
    hub.cx, hub.travel = x, travel
    hub.p.sprite.Scale(1.6, 1.6)
    for arm = 0, 1 do
        local a = angle + pi * arm
        for r = 10, rmax, 9 do
            -- A hooked tip distinguishes the direction of the sweep even while held.
            local bend = dir * 0.42 * (r / rmax) ^ 3
            local image = r + 9 > rmax and "strikes/hook" or "strikes/briar2"
            local o = orbitPiece(image, x, 0, r, a + bend,
                                 dir * 1.26, 0, 0.82, 2.35)
            o.blade, o.travel = true, travel
            o.reverseSweep = repeatedDuet == "scythes"
            o.p.sprite.rotation = math.deg(a + bend) - 90
        end
    end
    Audio.PlaySound("Warning_2", 0.32)
end

local weaveAmplitude = 35 + 3 * (tier - 1)
local function ribbon(o, t)
    local center = weaveAmplitude * math.sin(o.along / 48 - o.dir * t * 1.72) + o.offset
    if o.vertical then o.p.MoveTo(center, o.along) else o.p.MoveTo(o.along, center) end
end

local function weaveStrand(dir, vertical, offset, delay, duration)
    local half = vertical and 72 or 138
    for at = -half, half, 12 do
        local center = weaveAmplitude * math.sin(at / 48) + offset
        local o = place(path.."strikes/seed0", vertical and center or at, vertical and at or center,
                        delay, duration, ribbon, "root")
        o.offset, o.dir, o.along, o.vertical = offset, dir, at, vertical
        o.p.ppcollision = true
        o.p.sprite.SetAnimation(seedArt, 0.12)
        if offset > 0 then o.p.sprite.color32 = gold end
        if offset == 0 then o.p.sprite.color32 = pale end
    end
end

local function weave(dir, vertical)
    local opening = breach and 38 or 25
    weaveStrand(dir, vertical, -opening, 0.96, 2.85)
    weaveStrand(dir, vertical, opening, 0.96, 2.85)
    if repeatedDuet == "weave" then
        weaveStrand(-dir, not vertical, 0, 1.68, breach and 1.05 or 1.80)
    end
    Audio.PlaySound("Warning", 0.35)
end

local wait = coroutine.yield
local currentActor, surfaceAt, surfaceSeconds
local timedCue = {king = true, flower = true, duet = true, fist = true, open = true, burrow = true, surface = true}
local function cue(actor, seconds)
    if timedCue[actor] and seconds then seconds = seconds / tempo end
    if actor == "burrow" and currentActor ~= "flower" then
        Encounter.Call("PhaseTwoCue", {"flower", seconds})
        currentActor = "flower"
    elseif actor == "flower" or actor == "king" then
        currentActor = actor
    end
    Encounter.Call("PhaseTwoCue", {actor, seconds})
end

-- Stop the downward thrust at its impact point. Keep the shaft there so the
-- partner can follow it even if Chain dispersed the damaging part of the cast.
local function plant(x, hold)
    local delay = spearWindup(0.92, "drive")
    line(x, false, delay)
    local o = shot("strikes/lance", x, 88, 0, -235, delay, 0.58, "trident")
    o.p.sprite.rotation = 180
    -- The lance drives in from above the box.
    sign(clamp(x, -130, 130), 58, delay)
    wait(delay + 0.58)
    local stake = place(path.."strikes/planted", x, -71, 0, hold)
    stake.p.sprite.SetPivot(0.5, 0)
    stake.memory = true
    Audio.PlaySound("hammerhit", 0.42)
end

local function tunneling(o, t)
    local u = math.min(1, t / o.duration)
    local x = o.x + (o.to - o.x) * u
    o.p.MoveTo(x, -66 + 2.3 * math.sin(t * 20))
end

local function tunnel(from, to, seconds)
    for i = 0, 3 do
        local o = place(path.."strikes/runner", from, -66, i * 0.085, seconds, tunneling)
        o.to = to
        o.p.sprite.Scale(to < from and -1 or 1, 1)
    end
    Audio.PlaySound("bwoar", 0.26)
end

local function rise(o, t)
    local lift = math.min(1, t / 0.20)
    local sink = math.max(0, (t - 0.55) / 0.30)
    o.p.MoveTo(o.x, -70 + 11 * (lift - sink))
end

local function surface(x, seconds)
    if seconds then surfaceAt, surfaceSeconds = clock + 0.72, seconds end
    -- Shake the earth locally, exactly where the head will emerge.
    local frames = {path.."strikes/sprout0", path.."strikes/sprout1"}
    local soil = place(frames[1], x, -69, 0, 0.72, function(o, t)
        o.p.MoveTo(x + math.sin(t * 35) * 2.0, -69)
    end)
    soil.p.sprite.SetPivot(0.5, 0)
    soil.p.sprite.SetAnimation(frames, 0.18)
    soil.expire = function()
        local head = place(path.."strikes/sprout2", x, -70, 0, 0.85, rise, "root")
        head.p.sprite.SetPivot(0.5, 0)
        head.p.ppcollision = true
    end
    Audio.PlaySound("Warning", 0.32)
end

local function boomerang(o, t)
    local travel = math.sin(pi * t / o.duration)
    local x, y = o.x + o.vx * travel, o.y + o.vy * travel
    if o.bend then
        local offset = o.bend * math.sin(2 * pi * t / o.duration)
        x, y = x - o.vy * offset, y + o.vx * offset
    end
    o.p.MoveTo(x, y)
end

local function returning(x, y, heading)
    local count = breach and 3 or 5
    local spacing = breach and 0.52 or 0.39 - 0.02 * (tier - 1)
    local reach = 180 + 7 * (tier - 1)
    local core, rays = bud(x, y, 0.83), {}
    for i = 1, count do
        local a = heading + (i - (count + 1) / 2) * spacing
        local dx, dy = math.cos(a), math.sin(a)
        -- Separate the rays at the bud so the return lanes can be read before release.
        local o = place(path.."strikes/seed0", x + dx * 14, y + dy * 14, 0.83, 2.50, boomerang, "root")
        o.vx, o.vy = reach * dx, reach * dy
        if repeatedDuet == "volley" then
            o.bend = (x > 0 and -1 or 1) * 0.13
            o.p.sprite.color32 = pale
        end
        o.p.sprite.SetAnimation(seedArt, 0.11)
        o.p.ppcollision = true
        rays[i] = o
    end
    offerPod(core, rays)
    Audio.PlaySound("toss", 0.30)
end

local fireSign = require "FireWarningSign"
local function fireEntry(x, y, duration)
    local mark = place("warning/warning_exclamation", x, y, 0, duration)
    fireSign(mark.p.sprite, 0.25)
    return mark.p
end

local function emberFan(side)
    local x,y=side*126,58
    local aim=math.atan(Player.y-y,Player.x-x)
    cue("fist",0.75)
    if sparseWarnings then
        fireEntry(x, y, 0.75)
        -- Faint embers on the outer and centre rays show the spread without the full fan.
        for i=-2,2,2 do
            local angle=aim+i*0.25
            local mark=place(fireFrames[1],x+math.cos(angle)*25,y+math.sin(angle)*25,0,0.75)
            mark.liveAlpha=0.35
        end
    else
        for i=-2,2 do
            local angle=aim+i*0.25
            local dx,dy=math.cos(angle),math.sin(angle)
            local mark=place(fireFrames[1],x+dx*25,y+dy*25,0,0.75)
            mark.pulse=true
        end
        Audio.PlaySound("Warning_2",0.32)
    end
    wait(0.75)
    cue("open",0.65)
    for i=-2,2 do
        local angle=aim+i*0.25
        local ember=shot("strikes/ember0",x,y,155*math.cos(angle),155*math.sin(angle),0,1.82,"fire")
        ember.p.sprite.SetAnimation(fireFrames,0.12)
    end
    Audio.PlaySound("toss",0.32)
end
local function fall(o, t)
    o.p.MoveTo(o.x, o.y - 235 * t * t)
end

local function scatterFire(o)
    for dir = -1, 1, 2 do
        -- A translucent flash at the landing point before the sparks fly.
        local ember = shot("strikes/ember0", o.x + dir*10, -65, dir*125, 31, 0.30, 1.42, "fire")
        ember.p.sprite.SetAnimation(fireFrames, 0.12)
    end
    Audio.PlaySound("blink", 0.23)
end

local function hangingFire(lanes)
    local groups = {}
    hint("hanging")
    cue("fist", 2.65)
    for i, x in ipairs(lanes) do
        local group = {}
        local half = breach and 1 or 2
        for j = -half, half do
            -- ArenaRain shows the whole suspended group above the top border.
            local p = place(fireFrames[1], x + j * 7, 95 + (half - math.abs(j)) * 6,
                            0, math.huge, nil, nil, "ArenaRain")
            p.p.sprite.SetAnimation(fireFrames, 0.12)
            p.p.ppcollision = true
            if j == 0 and not breach then p.expire = scatterFire end
            group[#group + 1] = p
        end
        groups[i] = group
        if sparseWarnings then
            group.warning = fireEntry(x, 65, math.huge)
        else
            line(x, false, (4 - i) * 0.53 + 1.05 + (i - 1) * 0.42)
            Audio.PlaySound("blink", 0.27)
        end
        wait(0.53)
    end
    wait(0.63)
    hint("release")
    cue("open", 2.1)
    wait(0.07) -- The unfolding hand reaches the open-palm cel before the first drop.
    for _, group in ipairs(groups) do
        if group.warning and group.warning.isactive then group.warning.Remove() end
        for _, o in ipairs(group) do
            if o.p.isactive then
                -- These are the same projectiles that were held above the field.
                o.motion, o.danger, o.live = fall, "fire", false
                o.start, o.duration = clock, math.sqrt((o.y+65)/235)
            end
        end
        Audio.PlaySound("toss", 0.30)
        wait(0.42)
    end
    wait(0.63)
end

local attacks = withSouls and require("PhaseTwoDuets") or require("PhaseTwoOpening")
-- Recovery after a hit stays close to the first phase's, so a careless
-- dodge through a crowded duet costs more than one hit. The fight in 2.5
-- hurts as much as the tutorial in 2.0, never less.
local damage = {trident = 18, root = 16, recovery = 0.48}
-- The tutorial hurts a quarter less.
if not withSouls then damage = {trident = 14, root = 12, recovery = 0.48} end
local moves = {
    maxTier = maxTier,
    -- The duet's own tier (lower in the tutorial than the campaign's maximum).
    tier = tier,
    difficulty = difficulty,
    extraSpearWarning = extraSpearWarning,
    place = place, cue = cue, hint = hint, wait = wait, clamp = clamp, root = rootLines, spears = spears, plant = plant,
    throw = throw,
    diagonal = diagonal, crossfire = crossfire,
    ring = ring, halo = halo, hedge = hedge, hedgeRow = hedgeRow, bloom = pattern == "bloom" and fireBloom or bloom, returning = returning, bud = bud,
    mark = saveMark, recall = recall, footprint = footprint, retrace = retrace, vents = vents, fire = hangingFire,
    scythe = scythe, weave = weave, tunnel = tunnel, surface = surface, breach = breach, emberFan = emberFan,
    swing = swing, tempo = tempo,
    -- sign(x, y, life, delay): the warning sign where an attack enters the
    -- box, for its lead; signFree / noteSign keep one sign per spot (DuetKit's too).
    sign = sign, signFree = signFree, noteSign = noteSign
}
local kingFirst = Encounter.phaseTwoTarget == "flower"
local secondLap = Encounter.phaseTwoRepeat
-- The 2.0 tutorial lends the heart one SOUL in each lesson duet, at the point
-- the duet marks with a.soulLesson; volley follows its green SOUL with the
-- yellow one (a.secondLesson). Phase 2.5 then combines them.
local openingSouls = {ring = "bravery", hedge = "perseverance", switchback = "patience", iris = "blue", volley = "kindness"}
local openingSoul = not withSouls and openingSouls[pattern] and {pattern, openingSouls[pattern]}
local souls = (withSouls or (openingSoul and openingSoul[2] ~= "blue"))
              and require("PhaseTwoSoulBeats").new(moves)
local blueAttack
local lessons = require("SoulLessons")
local lesson

-- Chara explains each SOUL the first time it appears. The whole attack,
-- its clock and the heart wait until the player has read the line.
function moves.explain(id)
    if not lessons.pending(id) then return end
    lesson = lessons.show(id, false)
    Encounter.phaseTwoLesson = true
    wait(0)
end

local function finishLesson()
    if not lesson then return end
    lesson.remove()
    lesson = nil
    Encounter.phaseTwoLesson = false
end

-- In phase 2.5 the SOUL outlasts its own episode and colours the closing strikes.
function moves.soul(id, introductory)
    clear(true)
    souls.play(id, kingFirst, secondLap, introductory, pattern, withSouls and not introductory)
end
if souls then
    offerPod = souls.offerPod
    moves.dashFront, moves.brands, moves.soulColor = souls.front, souls.brands, souls.active
    moves.take = souls.take
    soulColor = souls.active
end

function moves.blueTrident(introductory)
    if souls then souls.cleanup() end
    clear(false)
    cue(introductory and "king" or "duet", 1.0)
    Encounter.Call("PhaseTwoSoulCue", "blue")
    if lessons.pending("blue") then
        local tint = Player.sprite.color
        Player.sprite.color = {0, 0, 1}
        moves.explain("blue")
        Player.sprite.color = tint
    end
    -- Easy and Normal play it slower; Hard at full pace.
    local gentle = withSouls and difficulty < 3
    blueAttack = require("BlueTrident").startPhaseTwo(secondLap, introductory, extraSpearWarning, gentle)
    while not blueAttack.update() do wait(0) end
    blueAttack.clear()
    blueAttack = nil
    Encounter.Call("PhaseTwoSoulCue", "clear")
end

-- The blue SOUL's platformer (Libraries/BlueVines.lua): options.script lays
-- out the vines, roots, strikes and flips, options.length ends it (wave seconds).
function moves.bluePlatforms(options)
    if souls then souls.cleanup() end
    clear(false)
    cue("duet", 1.0)
    Encounter.Call("PhaseTwoSoulCue", "blue")
    if lessons.pending("blue") then
        local tint = Player.sprite.color
        Player.sprite.color = {0, 0, 1}
        moves.explain("blue")
        Player.sprite.color = tint
    end
    options = options or {}
    options.tempo = tempo
    blueAttack = require("BlueVines").start(options)
    while not blueAttack.update() do wait(0) end
    blueAttack.clear()
    blueAttack = nil
    Encounter.Call("PhaseTwoSoulCue", "clear")
end

if openingSoul and openingSoul[2] == "blue" then
    moves.soulLesson = function() moves.blueTrident(true) end
elseif openingSoul then
    moves.soulLesson = function() moves.soul(openingSoul[2], true) end
    -- A lesson duet may teach a second SOUL right after the first.
    moves.secondLesson = function(id) moves.soul(id, true) end
end

local attack = coroutine.create(function()
    hint(stagger and "stagger" or pattern)
    cue(kingFirst and "king" or "flower", 1.0)
    wait(stagger and 0.90 or 0.48)
    if stagger then hint(pattern) end
    if Encounter.phaseTwoFinalDefense then
        require("PhaseTwoMedley")(moves, kingFirst)
    else
        attacks[pattern](moves, kingFirst, secondLap)
    end
end)

Arena.MoveToAndResize(320, 80, 276, 144, true, true)
Player.MoveTo(0, 0, true)
Player.sprite.alpha = 1
Encounter.wavetimer = math.huge

function Update()
    if recallCover then
        recallElapsed = recallElapsed + Time.dt
        if recallElapsed + 1e-9 < recallDarkness then return end
        finishRecall()
    end
    if lesson then
        -- Resume on the next frame, so the Z that closed the line does nothing else.
        if lesson.update() then
            lesson = nil
            Encounter.phaseTwoLesson = false
        end
        return
    end
    clock = clock + Time.dt * tempo
    if surfaceAt and clock >= surfaceAt then
        cue("surface", surfaceSeconds)
        surfaceAt = nil
    end
    if clock >= nextCue then
        local ok, delay = coroutine.resume(attack)
        if not ok then error(delay) end
        if coroutine.status(attack) == "dead" then EndWave(); return end
        nextCue = clock + delay
        -- A SOUL may still be half set up while Chara starts explaining it.
        if recallCover or lesson then return end
    end
    if souls then souls.update(Time.dt) end
    local index = 1
    while index <= #spearBeats do
        local beat = spearBeats[index]
        if clock >= beat.at then
            if beat.action=="release" then Audio.PlaySound("hammerhit",0.38) end
            Encounter.Call("PhaseTwoSpear",{beat.action,beat.seconds,beat.style})
            table.remove(spearBeats,index)
        else index=index+1 end
    end
    for i = #objects, 1, -1 do
        local o = objects[i]
        local t = clock - o.start
        if not o.p.isactive then
            table.remove(objects, i)
        elseif t >= o.duration then
            if o.expire then o.expire(o) end
            o.p.Remove()
            table.remove(objects, i)
        elseif t >= 0 then
            look.see(o)
            if not o.live then
                o.live = true
                if o.liveArt then o.p.sprite.Set(o.liveArt) end
                if o.danger then o.p.SetVar("danger", o.danger) end
                o.p.sprite.alpha = o.liveAlpha or 1
                -- The preview's outline goes and a copy pops: it hurts from now on.
                look.live(o)
            end
            if o.motion then o.motion(o, t) end
            if o.pulse then o.p.sprite.alpha = 0.50 + 0.40 * math.abs(math.sin(t * 9)) end
            look.shine(o, clock)
        else
            look.see(o)
            if o.previewMotion then o.previewMotion(o) end
            -- A steady outlined copy that brightens as the strike comes (Libraries/AttackLook.lua).
            o.p.sprite.alpha = (o.previewAt and clock < o.previewAt) and 0 or
                (o.previewAlpha or attackLook.previewAlpha(t))
            look.preview(o)
        end
    end
    look.update(Time.dt)
end

local function strike(danger)
    -- Fire works as in the first phase: a point per touch through DEF, no
    -- invulnerability, an immediate burn and a point of max HP.
    if danger == "fire" then
        firstPhaseDamage("fire")
        return
    end
    local spearHit = danger == "trident"
    local full = math.floor((damage[danger] or damage.root) * balance.damageScale + 0.5)
    local base = (breach and danger == "root") and math.ceil(full / 2) or full
    local recovery = damage.recovery
    local amount = Encounter.Call("ResolveAsgoreMagicHit", {spearHit and "red" or danger, base, spearHit})
    Player.Hurt(amount, recovery, false, true)
    if amount > 0 and Player.isHurting then
        -- Roots cost max HP like the first phase's trident. Breach halves both losses.
        Encounter.Call("AddAsgoreHate", {recovery, spearHit and "trident" or "root", amount / full})
    end
end

function OnHit(projectile)
    if recallCover or clock < shieldUntil then return end
    local danger = projectile.GetVar("danger")
    if not danger or Player.isHurting or Player.debugInvincible then return end
    local stroke = projectile.GetVar("barrierStroke")
    if (stroke == "still" and not Player.isMoving) or (stroke == "move" and Player.isMoving) then return end
    if souls and souls.protects(projectile) then return end
    if chainCharges > 0 then
        chainCharges = chainCharges - 1
        shieldUntil = clock + 0.75
        -- Only the hazards round the heart break; the rest of the attack goes on.
        for i = #objects, 1, -1 do
            local o = objects[i]
            if o.danger and not o.memory and o.p.isactive and (o.p == projectile or
               (o.p.x - Player.x)^2 + (o.p.y - Player.y)^2 <= chainRadius^2) then
                o.p.Remove()
                table.remove(objects, i)
            end
        end
        if blueAttack then
            -- The trident that struck is disarmed; roots and seeds break nearby.
            if danger == "trident" then blueAttack.disperse()
            else blueAttack.scorch(Player.x, Player.y, chainRadius) end
        end
        -- Sparks run out to the edge of the cleared circle.
        for i = 0, 7 do
            local angle = i * pi / 4
            local spark = place("px", Player.x, Player.y, 0, 0.20, linear)
            spark.vx, spark.vy = chainRadius / 0.20 * math.cos(angle), chainRadius / 0.20 * math.sin(angle)
            spark.p.sprite.Scale(3, 3)
            spark.liveAlpha = 0.85
        end
        hint("chain")
        Audio.PlaySound("dang", 0.55)
        return
    end
    strike(danger)
end

function EndingWave()
    Encounter.phaseTwoClearSoulWave = nil
    coloredSwing.clear()
    finishLesson()
    if souls then souls.cleanup() end
    if blueAttack then
        blueAttack.clear()
        blueAttack = nil
        Encounter.Call("PhaseTwoSoulCue", "clear")
    end
    finishRecall()
    clear(false)
end

-- A death or revival can discard a live wave without calling EndingWave.
Encounter.phaseTwoClearSoulWave = EndingWave
