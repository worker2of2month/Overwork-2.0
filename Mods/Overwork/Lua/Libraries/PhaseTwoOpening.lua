-- Phase 2.0 of Six Roots. The king reuses the furnace, bellows and bell from
-- his solo fight; the flower cuts across their lanes. Each lesson duet lends
-- the heart one SOUL at the point marked a.soulLesson (see the table in
-- Waves/ASGORE_phase2_sixroots.lua).
local opening = {}
local pi = math.pi
local art = "asgore_phase2/strikes/"
local embers = {art .. "ember0", art .. "ember1", art .. "ember2"}
local petals = {art .. "seed0", art .. "seed1", art .. "seed2"}
local gold, leaf = {255, 213, 106}, {174, 245, 196}
-- See Libraries/Telegraphs.lua: the same warnings on every difficulty.
local sparse = not require("Telegraphs").detailed
-- The outer petals and delayed coals layer onto the same first shot. On
-- higher settings the player has to move again after clearing the first gap.
local profiles = {
    {gate = 44, fanPairs = 1, bellGap = 1.05},
    {gate = 34, fanPairs = 2, bellGap = 0.84, echoStep = 6},
    {gate = 24, fanPairs = 4, bellGap = 0.62, echoStep = 2}
}
local function aimX(a) return a.clamp(Player.x, -125, 125) end
-- Speeds follow the duet's own tier (lower in the tutorial than the campaign's).
local function tierOf(a) return a.tier or a.maxTier end
local function aimY(a) return a.clamp(Player.y, -60, 60) end
local function linear(o, t) o.p.MoveTo(o.x + t * o.vx, o.y + t * o.vy) end

local function marker(a, x, y, w, h, color, lead, angle)
    local o = a.place("px", x, y, 0, lead)
    o.p.sprite.Scale(w, h)
    o.p.sprite.rotation = angle or 0
    o.p.sprite.color32 = color
    o.pulse = true
    return o
end

local function projectile(a, frames, x, y, lead, life, move, kind)
    local o = a.place(frames[1], x, y, lead, life, move, kind)
    o.p.sprite.SetAnimation(frames, 0.11)
    o.p.ppcollision = true
    return o
end

-- A bellows curtain. The gold teeth straddle the actual opening and stay with
-- the leading coals. The nearest edge always gives time to reach the first gap.
local function curtain(a, gap, vertical, dir)
    local span, edge = vertical and 138 or 72, vertical and 75 or 141
    local cross, along = Player.y, Player.x
    if not vertical then cross, along = Player.x, Player.y end
    local speed = 159 + 11 * tierOf(a)
    local halfGap = profiles[a.difficulty].gate + (a.breach and 15 or 0)
    local lead = math.max(0.76, (math.abs(along - gap) - halfGap + 12) / Player.speed
                                  - (edge + dir * cross) / speed + 0.36)
    local function bank(sign, openingAt, delay)
        local edgeLane = openingAt + sign * halfGap
        local at = -dir * (edge - 10)
        if not sparse then
            local tooth = marker(a, vertical and edgeLane or at, vertical and at or edgeLane,
                                 vertical and 3 or 11, vertical and 11 or 3, gold, delay)
            tooth.start = tooth.start + delay - lead
            tooth.duration = lead
            tooth.previewAt = tooth.start
        end
        for offset = halfGap, 2 * span, 11 do
            local lane = openingAt + sign * offset
            if math.abs(lane) > span + 5 then break end
            local o = projectile(a, embers, vertical and lane or -dir * edge,
                                 vertical and -dir * edge or lane, delay, 2 * edge / speed + 0.10, linear, "fire")
            o.previewAt = o.start - lead
            o.vx, o.vy = vertical and 0 or dir * speed, vertical and dir * speed or 0
            o.p.sprite.Scale(0.85, 0.85)
            if offset == halfGap then o.p.sprite.color32 = gold end
        end
    end
    -- The trailing bank closes the inside edge of the first gate. Its teeth
    -- appear one beat later, while the leading wall is already travelling.
    for sign = -1, 1, 2 do bank(sign, gap, lead) end
    if a.difficulty == 3 then
        local trailingGap = gap > 0 and gap - 28 or gap + 28
        bank(gap > 0 and 1 or -1, trailingGap, lead + 0.48)
    end
    Audio.PlaySound("bwoar", 0.28)
    -- Also when the last bank has left the box.
    return lead, lead + 2 * edge / speed + 0.10 + (a.difficulty == 3 and 0.48 or 0)
end

-- Take the gap between the first two petals, then step off the old aim
-- before the brighter seed follows it. All three directions lock together.
local function seedFan(a, side, y, tilt)
    local x = side * 125
    if (Player.x - x)^2 + (Player.y - y)^2 < 78^2 then x = -x end
    local heading = math.atan(Player.y - y, Player.x - x) + tilt
    local lead, speed = 0.79, 112 + 10 * tierOf(a)
    local pairs = profiles[a.difficulty].fanPairs
    if a.breach then pairs = math.ceil(pairs / 2) end
    a.bud(x, y, lead)
    for sign = -1, 1, 2 do
        for i = 1, pairs do
            local angle = heading + sign * (0.25 + 0.20 * (i - 1))
            local dx, dy = math.cos(angle), math.sin(angle)
            -- Hard keeps a shorter leaf so the inner gap is still readable.
            if i == 1 then
                marker(a, x + dx * 25, y + dy * 25, sparse and 8 or 16, 1, leaf, lead, math.deg(angle))
            end
            local o = projectile(a, petals, x + 12 * dx, y + 12 * dy, lead, 295 / speed, linear, "root")
            o.vx, o.vy = speed * dx, speed * dy
        end
    end
    if a.difficulty >= 2 and not a.breach then
        local dx, dy = math.cos(heading), math.sin(heading)
        local follow = projectile(a, petals, x + 21 * dx, y + 21 * dy, lead + 0.42, 295 / speed, linear, "root")
        follow.p.sprite.color32 = gold
        follow.vx, follow.vy = speed * dx, speed * dy
    end
    Audio.PlaySound("blink", 0.27)
end

-- The pitch and the marked rebound are fixed at launch, as in the forge ricochet.
local function ricochet(a, dir, rise)
    local speed = 154 + 10 * tierOf(a)
    local x, vx = -135 * dir, speed * dir
    local intervals = a.breach and 2 or math.ceil((tierOf(a) + 2) / 2)
    for i = 0, intervals do
        local y = -48 + i * 96 / intervals
        local vy = rise * (50 + i * 6) * speed / 135
        local lead = 0.75 + i * 0.095
        local rim = 65 * rise
        local bounceX = x + vx * (rim - y) / vy
        -- Every difficulty shows the launch pitch; hard hides only the rebound points.
        marker(a, x + dir * 16, y + 16 * vy / speed, sparse and 12 or 23, 2, gold, lead, math.deg(math.atan(vy, vx)))
        if not sparse and math.abs(bounceX) < 133 then
            marker(a, bounceX, rim, 9, 3, gold, lead + (rim - y) / vy)
        end
        local spark = projectile(a, embers, x, y, lead, 280 / speed, function(o, t)
            local h = 65 - math.abs((o.y + o.vy * t + 65) % 260 - 130)
            o.p.MoveTo(o.x + o.vx * t, h)
        end, "fire")
        spark.vx, spark.vy = vx, vy
    end
    Audio.PlaySound("Warning_2", 0.29)
end

local function bell(a, x, y, exitAngle)
    local profile = profiles[a.difficulty]
    local gap = profile.bellGap + (a.breach and 0.37 or 0)
    local speed = 90 + 5 * tierOf(a)
    local lead, echoLead = 0.81, 1.32
    local segments = a.breach and 28 or 35
    for i = 0, segments do
        local angle = exitAngle + gap + i * (2 * pi - 2 * gap) / segments
        local dx, dy = math.cos(angle), math.sin(angle)
        local o = projectile(a, embers, x + 18 * dx, y + 18 * dy, lead, 185 / speed, linear, "fire")
        o.vx, o.vy = dx * speed, dy * speed
        if sparse then o.previewAlpha = 0.58 end
        if profile.echoStep and i % profile.echoStep == 0 then
            local echo = projectile(a, embers, x + 18 * dx, y + 18 * dy, echoLead, 185 / speed, linear, "fire")
            echo.vx, echo.vy = dx * speed, dy * speed
            echo.previewAt = echo.start - 0.70
            if sparse then echo.previewAlpha = 0.42 end
        end
        if i == 0 or i == segments then
            o.p.sprite.color32 = gold
            if not sparse then
                local tip = marker(a, x + 38 * dx, y + 38 * dy, 30, 2, gold, lead, math.deg(angle))
                if i == 0 then tip.expire = function() Audio.PlaySound("hammerhit", 0.32) end end
            end
        end
    end
    if not sparse then Audio.PlaySound("Warning", 0.33) end
    -- When the last ring (the echo on Normal and Hard) is gone.
    return (profile.echoStep and echoLead or lead) + 185 / speed
end

local function king(a) a.cue("king", 2.6) end
local function flower(a) a.cue("flower", 2.6) end

-- Phase 2.0 is a tutorial of six duets: the duet's basics, then one SOUL in
-- each (volley teaches two). A lesson duet has three parts: the leading
-- partner warms up alone with the red heart, the SOUL's own episode
-- (a.soulLesson, Libraries/PhaseTwoSoulBeats.lua), and a closing phrase
-- by both partners that uses the SOUL just taught and is the densest part.
-- Volley has no warm-up: its two lessons fill the time. Each duet always
-- plays against the same target (Encounter Asgore.lua), so the variant below
-- its kingFirst test is the one players meet; the other mirrors it.

-- Flowey's root lines as the wave draws them (a.root), but each briar stays
-- live 0.42 s, inside the 0.48 s of recovery after a hit: one mistake costs
-- one hit.
local rootGold = {245, 196, 105}
local function roots(a, horizontal, aim)
    local half = horizontal and 138 or 72
    local spacing = 48 - 2 * (tierOf(a) - 1)
    local lanes = a.breach and {aim - spacing, aim + spacing} or {aim - spacing, aim, aim + spacing}
    local steps = math.ceil(2 * half / 10)
    for _, lane in ipairs(lanes) do
        if math.abs(lane) < (horizontal and 70 or 134) then
            local guide = a.place("px", horizontal and 0 or lane, horizontal and lane or 0, 0, 0.96)
            guide.p.sprite.color32 = rootGold
            guide.p.sprite.Scale(horizontal and 276 or 2, horizontal and 2 or 144)
            guide.pulse = true
            for i = 0, steps do
                local at = -half + 2 * half * i / steps
                -- The ends of the line grow first.
                local delay = 0.72 + 0.23 * (1 - math.abs(at) / half)
                local o = a.place(art .. "briar0", horizontal and at or lane, horizontal and lane or at,
                                  delay, 0.42, nil, "root")
                o.p.sprite.rotation = horizontal and 90 or 0
                o.liveArt = art .. "briar2"
                o.p.ppcollision = true
            end
        end
    end
    Audio.PlaySound("Warning", 0.30)
end

-- The duet's basics. Flowey's roots claim columns and rows, his seeds come
-- in a fan, the king's lances run down a gold lane. Flowey marks the heart's
-- spot, pulls the heart back to the middle and bursts a bud on the old mark
-- (as in afterimage later). At the end both strike at once and only the
-- cells between their lines are safe.
function opening.roots(a, kingFirst)
    local dir = kingFirst and 1 or -1
    if kingFirst then
        king(a); a.spears({aimX(a)}, false, 1, 0.92); a.wait(1.30)
        king(a); a.spears({aimY(a)}, true, dir, 0.92); a.wait(1.30)
    end
    flower(a)
    roots(a, false, aimX(a))
    a.wait(1.35)
    flower(a)
    seedFan(a, -dir, -50, 0)
    a.wait(1.45)
    if not kingFirst then
        king(a); a.spears({aimX(a)}, false, 1, 0.92); a.wait(1.10)
        king(a); a.spears({aimY(a)}, true, dir, 0.92); a.wait(1.25)
    end
    flower(a)
    roots(a, true, aimY(a))
    a.wait(1.30)
    -- The king's lance drives the heart off Flowey's mark.
    flower(a)
    local mark = a.mark(3)
    a.wait(0.30)
    king(a)
    a.spears({mark.x}, false, 1, 0.92)
    -- Until the lance has left the box: the pull clears the field.
    a.wait(1.75 + a.extraSpearWarning)
    flower(a)
    a.recall()
    a.footprint(mark, 0.80, true)
    a.wait(1.20)
    -- The close: the strikes come closer together, then both at once.
    king(a)
    a.spears({aimY(a)}, true, dir, 0.92)
    a.wait(0.85)
    flower(a)
    roots(a, false, aimX(a))
    a.wait(0.90)
    a.cue("duet", 2.0)
    roots(a, true, aimY(a))
    a.spears({aimX(a)}, false, 1, 0.96)
    a.wait(1.80 + a.extraSpearWarning)
end

-- Orange. The king's fire leaves one way through; the red heart can wait in
-- it. The orange heart slides and cannot stop, so it has to steer through.
function opening.ring(a, kingFirst)
    local dir = kingFirst and 1 or -1
    king(a)
    curtain(a, dir * 28, false, dir)
    a.wait(1.20)
    king(a)
    -- Until the bell (and its echo on Normal and Hard) is gone: the lesson
    -- clears the field.
    a.wait(bell(a, -dir * 96, -42, dir > 0 and 0.28 or pi - 0.28) + 0.03)
    if a.soulLesson then a.soulLesson() end
    -- The heart stays orange. Flowey's walls open in one half and then the
    -- other (a sliding heart gets wider openings) while the king's fire
    -- chases the slide; the last bell's exit is where the walls have passed.
    flower(a)
    local row = Player.y > 0 and -34 or 34
    a.hedgeRow(-dir, row, 0.88)
    a.brands(2)
    flower(a)
    a.hedgeRow(-dir, -row, 0.88)
    a.wait(1.10)
    king(a)
    a.wait(bell(a, -dir * 96, -42, dir > 0 and 0.28 or pi - 0.28) + 0.03)
end

-- Purple. Flowey's walls open in one half, then the other; the king's lance
-- follows them along the heart's row. On the threads the openings come as
-- gates, and the lance runs down the thread the heart rides.
function opening.hedge(a, kingFirst)
    local dir = kingFirst and 1 or -1
    local row = Player.y > 0 and -24 or 24
    flower(a)
    a.hedgeRow(dir, row, 0.70)
    a.wait(1.25)
    flower(a)
    a.hedgeRow(dir, -row, 0.70)
    a.wait(1.35)
    -- From the walls' side, so it trails them.
    king(a)
    a.spears({aimY(a)}, true, dir, 0.92)
    -- Until the lance has left the box.
    a.wait(2.02 + a.extraSpearWarning)
    -- The episode closes on the threads itself (two lances, each followed
    -- by a gate that opens on the lanced thread again).
    if a.soulLesson then a.soulLesson() end
end

-- Cyan. The king's fire walls switch their gap from one half to the other.
-- Then the walls have no gap at all: the cyan heart dashes through the pale
-- ones (the lesson ends on one alone). Flowey's solid briars still need
-- their opening.
function opening.switchback(a, kingFirst)
    local dir = kingFirst and 1 or -1
    king(a)
    curtain(a, dir * 24, false, dir)
    a.wait(1.15)
    king(a)
    local _, gone = curtain(a, -dir * 24, false, dir)
    a.wait(gone)
    if a.soulLesson then a.soulLesson() end
    -- Two lances fence the heart's column while a pale front climbs the box:
    -- dash straight down through it, between them.
    a.cue("duet", 2.0)
    local x = a.clamp(Player.x, -96, 96)
    a.spears({x - 38, x + 38}, false, 1, 0.94)
    a.dashFront(1, true, 0.90)
    a.wait(1.70)
    -- Step off the row the king cuts, then dash through the front behind it.
    a.cue("duet", 2.0)
    a.spears({aimY(a)}, true, -dir, 0.90)
    a.dashFront(-dir, false, 0.95)
    a.wait(1.40)
    -- Flowey's solid wall and a pale front cross the box from opposite
    -- sides: hold the opening's row and dash along it.
    flower(a)
    a.hedgeRow(dir, Player.y > 0 and -24 or 24, 0.80)
    a.dashFront(-dir, false, 0.95)
    a.wait(0.80 + ({2.45, 2.18, 1.88})[a.difficulty])
end

-- The blue heart's first platforming: Flowey's roots line the floor of the
-- strip (with a warning), so the heart keeps to three slow vines. Flowey
-- sinks the vine under it, then the king's trident strikes the column it
-- takes off from (or, if it waits, where it stands). The same on every
-- difficulty; 2.5 builds on it (Libraries/BluePlatforms.lua).
local function firstVines()
    local script = function(P)
        local s = P.state
        local function carrier()
            local id = s.heart.on
            if type(id) ~= "number" then return end
            for _, p in ipairs(s.platforms) do
                if p.id == id then return p end
            end
        end
        -- A heart in the air gets the vine it lands on, if it lands soon.
        local function sink(tries)
            local p = carrier()
            if not p then
                if tries > 0 then P.at(s.clock + 0.1, function() sink(tries - 1) end) end
                return
            end
            p.vy = -10
            Audio.PlaySound("Warning", 0.32)
        end
        for i, x in ipairs({-120, 0, 120}) do
            P.platform{x = x, y = i == 2 and -12 or -20, w = 54, speed = -12, fade = 0.6}
        end
        P.deadlyFloor(true, 1.6)
        P.at(2.40, function() sink(6) end)
        -- A heart that does not jump is struck where it stands on its vine:
        -- walking aside along the vine is enough.
        P.at(3.55, function() P.strike{lead = 0.60, wait = 1.05} end)
    end
    return script, 5.75
end

-- Blue. Flowey's iris closes round the heart. The king's trident comes down
-- on the blue heart; then, still blue, the heart hops across Flowey's vines
-- over his roots. Back in red, the king's lances come down inside the iris:
-- step out from under each.
function opening.iris(a, kingFirst)
    local dir = kingFirst and 1 or -1
    local function iris(radius, speed, duration)
        local x, y = a.clamp(Player.x, -80, 80), a.clamp(Player.y, -35, 35)
        flower(a)
        -- The opening faces the middle of the box.
        a.halo(x, y, radius, x > 0 and pi or 0, dir * 0.12, speed, duration)
    end
    iris(94, -24, 2.00)
    a.wait(1.20)
    flower(a)
    roots(a, false, aimX(a))
    -- Until the iris and the roots are gone.
    a.wait(1.55)
    if a.soulLesson then a.soulLesson() end
    local script, length = firstVines()
    a.bluePlatforms{script = script, length = length}
    -- While the box grows back from the blue strip.
    a.wait(0.45)
    iris(90, -22, 2.50)
    a.wait(0.85)
    king(a)
    a.spears({aimX(a)}, false, 1, 0.90)
    a.wait(0.85)
    -- Two lances fence the heart in place as the iris closes.
    king(a)
    a.spears({aimX(a) - 30, aimX(a) + 30}, false, 1, 0.90)
    a.wait(1.65 + a.extraSpearWarning)
end

-- Green, then yellow. Flowey's stems and the king's yellow tridents meet the
-- green heart's shield; the yellow heart then shoots Flowey's buds before
-- they open while the king cuts its row and column.
function opening.volley(a, kingFirst)
    local dir = kingFirst and 1 or -1
    if a.soulLesson then a.soulLesson() end
    if a.secondLesson then a.secondLesson("justice") end
    -- The heart stays yellow.
    flower(a)
    a.bloom(a.clamp(Player.x, -110, 110), 56, 0.20)
    a.wait(0.55)
    king(a)
    a.spears({aimY(a)}, true, dir, 0.92)
    a.wait(0.55)
    -- The next bud opens beside the heart, towards the middle.
    flower(a)
    local side = Player.x > 0 and -1 or 1
    a.bloom(a.clamp(Player.x + side * 48, -110, 110), 56, -0.20)
    a.wait(0.70)
    -- Shoot the bud overhead, then leave the lance's column under it.
    a.cue("duet", 2.0)
    a.bloom(a.clamp(Player.x, -110, 110), 56, 0.20)
    a.spears({aimX(a)}, false, 1, 0.92)
    a.wait(1.65 + a.extraSpearWarning)
end

return opening
