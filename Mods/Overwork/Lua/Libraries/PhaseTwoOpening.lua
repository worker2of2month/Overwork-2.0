-- The first part of Six Roots is fought as the red SOUL. The king reuses the
-- furnace, bellows and bell from his solo fight; the flower cuts across their lanes.
local opening = {}
local pi = math.pi
local art = "asgore_phase2/strikes/"
local embers = {art .. "ember0", art .. "ember1", art .. "ember2"}
local petals = {art .. "seed0", art .. "seed1", art .. "seed2"}
local gold, leaf = {255, 213, 106}, {174, 245, 196}
-- The outer petals and delayed coals layer onto the same first shot. On
-- higher settings the player has to move again after clearing the first gap.
local profiles = {
    {gate = 44, fanPairs = 1, bellGap = 1.05},
    {gate = 34, fanPairs = 2, bellGap = 0.84, echoStep = 6},
    {gate = 24, fanPairs = 4, bellGap = 0.62, echoStep = 2}
}
local function aimX(a) return a.clamp(Player.x, -125, 125) end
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
    local speed = 159 + 11 * a.maxTier
    local halfGap = profiles[a.difficulty].gate + (a.breach and 15 or 0)
    local lead = math.max(0.76, (math.abs(along - gap) - halfGap + 12) / Player.speed
                                  - (edge + dir * cross) / speed + 0.36)
    local function bank(sign, openingAt, delay)
        local edgeLane = openingAt + sign * halfGap
        local at = -dir * (edge - 10)
        if a.difficulty < 3 then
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
    return lead
end

-- Take the gap between the first two petals, then step off the old aim
-- before the brighter seed follows it. All three directions lock together.
local function seedFan(a, side, y, tilt)
    local x = side * 125
    if (Player.x - x)^2 + (Player.y - y)^2 < 78^2 then x = -x end
    local heading = math.atan(Player.y - y, Player.x - x) + tilt
    local lead, speed = 0.79, 112 + 10 * a.maxTier
    local pairs = profiles[a.difficulty].fanPairs
    if a.breach then pairs = math.ceil(pairs / 2) end
    a.bud(x, y, lead)
    for sign = -1, 1, 2 do
        for i = 1, pairs do
            local angle = heading + sign * (0.25 + 0.20 * (i - 1))
            local dx, dy = math.cos(angle), math.sin(angle)
            -- Hard keeps a shorter leaf so the inner gap is still readable.
            if i == 1 then
                marker(a, x + dx * 25, y + dy * 25, a.difficulty < 3 and 16 or 8, 1, leaf, lead, math.deg(angle))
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
    local speed = 154 + 10 * a.maxTier
    local x, vx = -135 * dir, speed * dir
    local intervals = a.breach and 2 or math.ceil((a.maxTier + 2) / 2)
    for i = 0, intervals do
        local y = -48 + i * 96 / intervals
        local vy = rise * (50 + i * 6) * speed / 135
        local lead = 0.75 + i * 0.095
        local rim = 65 * rise
        local bounceX = x + vx * (rim - y) / vy
        -- Every difficulty shows the launch pitch; hard hides only the rebound points.
        marker(a, x + dir * 16, y + 16 * vy / speed, a.difficulty < 3 and 23 or 12, 2, gold, lead, math.deg(math.atan(vy, vx)))
        if a.difficulty < 3 and math.abs(bounceX) < 133 then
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
    local speed = 90 + 5 * a.maxTier
    local lead, echoLead = 0.81, 1.32
    local segments = a.breach and 28 or 35
    for i = 0, segments do
        local angle = exitAngle + gap + i * (2 * pi - 2 * gap) / segments
        local dx, dy = math.cos(angle), math.sin(angle)
        local o = projectile(a, embers, x + 18 * dx, y + 18 * dy, lead, 185 / speed, linear, "fire")
        o.vx, o.vy = dx * speed, dy * speed
        if a.difficulty >= 3 then o.previewAlpha = 0.58 end
        if profile.echoStep and i % profile.echoStep == 0 then
            local echo = projectile(a, embers, x + 18 * dx, y + 18 * dy, echoLead, 185 / speed, linear, "fire")
            echo.vx, echo.vy = dx * speed, dy * speed
            echo.previewAt = echo.start - 0.70
            if a.difficulty >= 3 then echo.previewAlpha = 0.42 end
        end
        if i == 0 or i == segments then
            o.p.sprite.color32 = gold
            if a.difficulty < 3 then
                local tip = marker(a, x + 38 * dx, y + 38 * dy, 30, 2, gold, lead, math.deg(angle))
                if i == 0 then tip.expire = function() Audio.PlaySound("hammerhit", 0.32) end end
            end
        end
    end
    if a.difficulty < 3 then Audio.PlaySound("Warning", 0.33) end
end

local function king(a) a.cue("king", 2.6) end
local function flower(a) a.cue("flower", 2.6) end

function opening.roots(a, kingFirst, repeatTurn)
    local dir = kingFirst and 1 or -1
    local tooth = aimX(a)
    if kingFirst then
        a.plant(tooth, 8)
        a.cue("burrow", 1.15)
        a.tunnel(-118, tooth, 1.05)
        a.wait(1.12)
        a.surface(tooth)
    end
    flower(a)
    a.root(false, tooth)
    a.wait(1.33)
    king(a)
    if not kingFirst then a.plant(tooth, 7) end
    -- Roots claim the columns. The first furnace wall teaches the other axis.
    curtain(a, dir * 28, false, dir)
    a.wait(1.38)
    flower(a)
    a.root(false, aimX(a))
    a.wait(1.32)
    -- The root reaches the bank and opens there during the deliberate breath.
    a.tunnel(tooth, -dir * 96, 0.96)
    a.wait(1.05)
    a.surface(-dir * 96)
    seedFan(a, -dir, -52, -dir * 0.12)
    a.wait(1.49)
    king(a)
    curtain(a, -dir * 22, false, dir)
    a.wait(1.08)
    flower(a)
    a.root(false, aimX(a))
    a.wait(1.10)
    king(a)
    if kingFirst then a.spears({tooth - 40, tooth + 40}, false, 1, 0.95)
    else a.diagonal(dir) end
    a.wait(1.10)
    if repeatTurn then ricochet(a, -dir, -1)
    else bell(a, -dir * 96, -50, dir > 0 and 0.25 or pi - 0.25) end
    a.wait(3.02)
end

function opening.ring(a, kingFirst, repeatTurn)
    local dir = kingFirst and 1 or -1
    if kingFirst then a.plant(-56, 7.5); flower(a) end
    a.ring(dir)
    a.wait(1.84)
    king(a)
    bell(a, -dir * 96, -42, dir > 0 and 0.28 or pi - 0.28)
    a.wait(1.70)
    flower(a)
    seedFan(a, -dir, 40, 0)
    a.wait(1.45)
    king(a)
    a.spears({aimX(a)}, false, 1, 0.92)
    a.wait(1.45)
    -- The ringing bank goes quiet before the second bell answers across the field.
    flower(a)
    a.halo(dir * 82, 20, 19, dir > 0 and pi or 0, dir * 0.15, 44, 2.6)
    a.wait(1.16)
    king(a)
    if kingFirst then ricochet(a, -dir, 1) else a.spears({-82,82}, false, 1, 0.96) end
    a.wait(1.94)
    flower(a)
    a.ring(-dir)
    a.wait(1.16)
    king(a)
    if repeatTurn then bell(a, 0, -50, pi / 2)
    else curtain(a, dir * 18, false, -dir) end
    a.wait(3.02)
end

function opening.echo(a, kingFirst, repeatTurn)
    local mark = a.mark(9)
    if kingFirst then a.spears({mark.x}, false, 1, 0.93)
    else a.root(false, mark.x) end
    a.wait(1.18)
    king(a)
    ricochet(a, kingFirst and 1 or -1, 1)
    a.wait(1.48)
    local reply = a.mark(6)
    flower(a)
    if kingFirst then a.root(true, reply.y) else seedFan(a, -1, 48, 0.15) end
    a.wait(1.86)
    flower(a)
    a.recall()
    -- The bud opens where the player stood when the mark appeared.
    a.footprint(mark, 0.70, true)
    a.wait(0.62)
    a.footprint(reply, 0.66, true)
    a.wait(1.28)
    king(a)
    curtain(a, mark.y > 0 and 22 or -22, false, -1)
    a.wait(1.36)
    flower(a)
    seedFan(a, 1, -50, -0.16)
    a.wait(1.39)
    king(a)
    if repeatTurn then a.diagonal(-1) else a.spears({mark.y}, true, 1, 0.94) end
    a.wait(1.30)
    flower(a)
    a.root(false, reply.x)
    a.wait(0.94)
    king(a)
    bell(a, reply.x, reply.y, reply.x > 0 and pi or 0)
    a.wait(2.99)
end

function opening.hedge(a, kingFirst, repeatTurn)
    local dir = kingFirst and 1 or -1
    if kingFirst then
        a.plant(-54, 6)
        a.cue("burrow", 1.25)
        a.tunnel(118, -54, 1.12)
        seedFan(a, 1, 45, 0)
        a.wait(1.24)
        a.surface(-54, 1.15)
    end
    flower(a)
    a.hedgeRow(dir, 26, 0.88)
    a.wait(1.32)
    king(a)
    curtain(a, -21, false, dir)
    a.wait(1.35)
    flower(a)
    a.hedgeRow(dir, 22, 0.76, false, repeatTurn and -28 or nil)
    a.wait(1.67)
    king(a)
    -- Sweep the lane the SOUL has just left, behind the final briar wall.
    a.spears({-21}, true, dir, 1.18)
    a.wait(1.75)
    -- From the far bank, the ignition and the thorns trade places.
    if not kingFirst then
        flower(a)
        seedFan(a, dir, -52, -0.22)
        a.wait(1.28)
    end
    king(a)
    curtain(a, 22, false, -dir)
    a.wait(0.98)
    flower(a)
    a.hedgeRow(-dir, -22, 0.82)
    a.wait(1.26)
    king(a)
    if kingFirst then a.spears({aimX(a)}, false, 1, 0.90)
    else ricochet(a, -dir, -1) end
    a.wait(2.98)
end

function opening.bloom(a, kingFirst, repeatTurn)
    local dir = kingFirst and 1 or -1
    if kingFirst then bell(a, -75, 38, -0.28); a.wait(1.20); flower(a) end
    for bank = 1, 4 do
        flower(a)
        seedFan(a, dir, bank % 2 == 0 and 52 or -52, dir * 0.18)
        a.wait(bank == 1 and 1.40 or 0.91)
        king(a)
        if bank == 4 then
            bell(a, -dir * 90, -44, dir > 0 and 0.27 or pi - 0.27)
            a.wait(0.93)
            flower(a)
            seedFan(a, -dir, 36, -dir * 0.18)
        elseif bank == 2 and repeatTurn then bell(a, dir * 86, 38, dir > 0 and pi or 0)
        elseif bank == 2 then a.spears({aimX(a)}, false, 1, 0.94)
        else curtain(a, dir * 31, true, bank == 1 and 1 or -1) end
        a.wait(bank == 4 and 3.08 or bank == 2 and 2.33 or 1.79)
        dir = -dir
    end
end

-- The cold ash settles against each plate. Once every seam shuts, walking
-- shakes the ash loose until the blue floor fades.
local function settlingPlates(a, lead, hold)
    local ash = {102, 207, 238}
    for row = -1, 1 do
        for col = -2, 2 do
            local seam = a.place("px", col * 55, row * 48 - 19, 0, lead + hold,
                function(o, t)
                    local settled = math.min(1, t / lead)
                    o.p.MoveTo(o.x, o.y + 24 * (1 - settled)^2)
                    o.p.sprite.Scale(12 + 39 * settled, t >= lead and 3 or 1)
                    o.p.sprite.alpha = t >= lead and 0.76 or 0.26 + 0.4 * settled
                end)
            seam.p.sprite.color32 = ash
        end
    end
    local stillTime, stopped = 0, false
    local plate = a.place("px", 0, 0, lead, hold, function()
        if Player.isMoving then
            stillTime = 0
        else
            stillTime = stillTime + Time.dt
            if stillTime >= 0.22 then stopped = true end
        end
    end, "root")
    plate.p.sprite.Scale(276, 144)
    plate.p.sprite.color32 = ash
    plate.p.SetVar("barrierStroke", "still")
    plate.previewAt, plate.liveAlpha = plate.start, 0.16
    Audio.PlaySound("Warning", 0.29)
    a.wait(lead)
    Audio.PlaySound("hammerhit", 0.39)
    a.wait(hold + 0.12)
    return stopped
end

function opening.afterimage(a, kingFirst, repeatTurn)
    local trail = {}
    for i = 1, 4 do
        trail[i] = a.mark(9)
        if (i % 2 == 1) == kingFirst then
            king(a)
            a.spears({trail[i].x}, false, 1, 0.90)
        else
            flower(a)
            a.root(true, trail[i].y)
        end
        a.wait(i == 1 and 1.44 or 1.20)
    end
    flower(a)
    a.recall()
    local firstStop = settlingPlates(a, repeatTurn and 0.92 or 1.08, 0.43)

    -- Release the marks in pairs. Give the rematch seeds time to travel the
    -- whole recorded route before making the floor settle again.
    local retraceTime = 0
    if repeatTurn then a.retrace(trail) end
    for i = 1, 4 do
        local mark = trail[kingFirst and i or 5-i]
        a.footprint(mark, i <= 2 and 0.64 + (i-1)*0.30 or 2.71 + (i-3)*0.43, true)
        if repeatTurn and i > 1 then
            local previous = trail[kingFirst and i-1 or 6-i]
            local dx, dy = mark.x - previous.x, mark.y - previous.y
            retraceTime = retraceTime + math.max(0.35, math.sqrt(dx*dx + dy*dy) / 170)
        end
    end
    a.wait(1.57)
    king(a)
    local source = trail[kingFirst and 2 or 3]
    bell(a, source.x, source.y, source.x > 0 and pi or 0)
    a.wait(math.max(3.43, retraceTime + 1.14 - 1.57))
    flower(a)
    local secondStop = settlingPlates(a, kingFirst and 0.90 or 1.04, repeatTurn and 0.54 or 0.43)
    local last = trail[kingFirst and 4 or 1]
    a.root(kingFirst, kingFirst and last.y or last.x)
    a.wait(1.22)
    king(a)
    a.spears({trail[2].x,trail[4].x}, false, 1, 0.94)
    a.wait(2.12)
    if not firstStop and not secondStop then
        for pulse = 1, 8 do
            if settlingPlates(a, 0.75, 0.43) then break end
        end
    end
end

function opening.volley(a, kingFirst, repeatTurn)
    local dir = kingFirst and 1 or -1
    if kingFirst then
        a.spears({-75, 75}, false, 1, 0.90)
        a.wait(1.34)
    else
        a.bud(-115, -48, 1.10)
        a.bud(115, 48, 1.10)
        a.wait(0.62)
    end
    for i = 1, 4 do
        flower(a)
        seedFan(a, dir, dir * 48, dir * 0.14)
        a.wait(i == 1 and 1.36 or 0.91)
        if i == 2 or (i == 4 and not kingFirst) then
            a.root(false, aimX(a))
            a.wait(0.60)
        end
        king(a)
        if i == 2 then a.diagonal(-dir)
        elseif i == 3 and repeatTurn then curtain(a, dir * 26, true, -1)
        elseif i == 4 then a.spears({aimY(a)}, true, dir, 0.92)
        else ricochet(a, dir, -dir) end
        if i == 4 then
            a.wait(0.88)
            ricochet(a, dir, 1)
        end
        a.wait(i == 4 and 2.98 or i == 2 and 2.03 or 1.66)
        dir = -dir
    end
end

function opening.vents(a, kingFirst, repeatTurn)
    if not kingFirst then
        a.surface(-71)
        a.vents(0)
        a.wait(1.40)
        king(a)
    end
    a.fire(kingFirst and {-78, 0, 78} or {0, 58, -58})
    flower(a)
    a.vents(kingFirst and 22 or -21)
    a.wait(1.47)
    king(a)
    curtain(a, -24, repeatTurn, -1)
    a.wait(1.96)
    flower(a)
    -- The root crosses under the extinguished channels; the next jets open
    -- between the old ones, from the side the runner actually reaches.
    local bank = kingFirst and -88 or 88
    a.cue("burrow", 1.25)
    a.tunnel(-bank, bank, 1.28)
    a.wait(1.34)
    a.surface(bank, 1.24)
    seedFan(a, bank > 0 and 1 or -1, -48, bank > 0 and 0.16 or -0.16)
    a.wait(1.26)
    a.vents(kingFirst and -8 or 9)
    a.wait(1.20)
    king(a)
    a.diagonal(kingFirst and 1 or -1)
    a.wait(1.36)
    if kingFirst then ricochet(a, -1, 1) else curtain(a, 24, false, 1) end
    a.wait(2.98)
end

function opening.scythes(a, kingFirst, repeatTurn)
    local dir = kingFirst and 1 or -1
    if kingFirst then a.plant(-dir * 62, 7); flower(a) end
    a.scythe(-dir * 62, 0.28, dir)
    a.wait(1.46)
    king(a)
    ricochet(a, dir, -1)
    a.wait(1.67)
    a.diagonal(-dir)
    a.wait(1.80)
    if not kingFirst then a.plant(dir * 62, 6.3) end
    flower(a)
    a.scythe(dir * 62, pi - 0.28, -dir)
    a.wait(1.43)
    king(a)
    bell(a, dir * 85, 0, dir > 0 and pi or 0)
    a.wait(1.95)
    -- The king sends fire across the whole floor. Its gold-tipped opening
    -- swaps banks as the flower swings a hooked blade through the old exit.
    local bank = repeatTurn and -dir or dir
    for pass = 1, 3 do
        flower(a)
        a.scythe(-bank * 121, bank * 0.40, bank)
        a.wait(0.35)
        king(a)
        local lead = curtain(a, bank * 56, true, pass == 2 and -dir or dir)
        a.wait(lead + (pass == 3 and 1.48 or 1.20))
        bank = -bank
    end
end

function opening.weave(a, kingFirst, repeatTurn)
    local dir = kingFirst and 1 or -1
    if kingFirst then curtain(a, 28, true, 1); a.wait(1.52) end
    flower(a)
    a.weave(dir, true)
    a.wait(1.38)
    king(a)
    -- A horizontal cut can be sidestepped along the vertical weave.
    a.spears({aimY(a)}, true, dir, 1.0)
    a.wait(2.21)
    -- Turn the loom ninety degrees during its quiet beat. The next staff
    -- travels across that new opening instead of chasing the previous cut.
    flower(a)
    if repeatTurn then
        -- The opening already wove on both axes. Untie two horizontal rows
        -- so the following vertical lance can be dodged along their seam.
        a.hedgeRow(dir, dir * 24, 0.88)
        a.hedgeRow(dir, -dir * 24, 1.68)
    else a.weave(-dir, false) end
    a.wait(repeatTurn and 1.68 or 1.39)
    king(a)
    a.spears({aimX(a)}, false, 1, 0.95)
    a.wait(repeatTurn and 2.45 or 2.19)
    curtain(a, dir * 22, false, dir)
    a.wait(1.02)
    flower(a)
    a.hedgeRow(dir, -dir * 22, 0.88, repeatTurn)
    a.wait(1.24)
    king(a)
    ricochet(a, dir, 1)
    a.wait(3.02)
end

function opening.switchback(a, kingFirst, repeatTurn)
    local dir = kingFirst and 1 or -1
    if kingFirst then a.spears({-54, 54}, false, 1, 0.95); a.wait(1.38)
    else a.tunnel(112, -98, 1.05); a.wait(1.08); a.surface(-98) end
    for bank = 1, 3 do
        local gap = dir * (bank == 2 and 32 or 20)
        flower(a)
        a.hedgeRow(dir, gap, 0.82)
        a.wait(bank == 1 and 1.30 or 0.98)
        king(a)
        curtain(a, -gap, false, dir)
        a.wait(bank == 1 and 1.32 or 1.12)
        if bank == 2 and not kingFirst then
            ricochet(a, dir, 1)
        elseif bank == 3 then
            a.diagonal(-dir)
            a.wait(0.84)
            flower(a)
            a.hedgeRow(dir, gap, 0.86, repeatTurn)
        else a.spears({aimX(a)}, false, 1, 0.91) end
        a.wait(bank == 3 and 2.84 or 1.88)
        if bank == 1 and a.soulLesson then a.soulLesson() end
        if repeatTurn or bank == 1 then dir = -dir end
    end
end

function opening.iris(a, kingFirst, repeatTurn)
    local dir = kingFirst and 1 or -1
    if kingFirst then a.spears({-42, 42}, true, 1, 0.90); a.wait(1.16) end
    for pulse = 1, 3 do
        local x = a.clamp(Player.x, -80, 80)
        local y = a.clamp(Player.y, -35, 35)
        local openingAngle = x > 0 and pi or 0
        flower(a)
        local drift = repeatTurn and (x > 0 and -42 or 42) or nil
        a.halo(x, y, 94, openingAngle, dir * 0.12, -23, 2.36, drift)
        a.wait(pulse == 1 and 1.16 or 0.78)
        king(a)
        -- Both rings leave their escape sector on the same side.
        bell(a, x, y, openingAngle)
        a.wait(pulse == 1 and 1.59 or 1.23)
        if pulse == 2 and not kingFirst then
            a.diagonal(-dir)
        elseif pulse == 3 then
            a.spears({x}, false, 1, 0.92)
            a.wait(0.84)
            flower(a)
            seedFan(a, x > 0 and 1 or -1, y > 0 and -48 or 48, 0)
        else a.spears({x}, false, 1, 1.0) end
        a.wait(pulse == 3 and 3.08 or 2.10)
        if pulse == 1 and a.soulLesson then a.soulLesson() end
        dir = -dir
    end
end

function opening.fuse(a, kingFirst, repeatTurn)
    local dir = kingFirst and 1 or -1
    if kingFirst then a.plant(-88, 8); flower(a)
    else a.tunnel(110, -102, 1.05); a.wait(1.12); a.surface(-102) end
    for row = 1, 2 do
        flower(a)
        seedFan(a, dir, -dir * 49, 0.15 * dir)
        a.wait(row == 1 and 1.24 or 0.94)
        king(a)
        ricochet(a, dir, dir)
        if row == 1 then
            a.wait(1.36)
            flower(a)
            seedFan(a, -dir, -dir * 49, -0.15 * dir)
        else
            -- The ricochet lights a fuse. Follow the runner along the floor:
            -- it stops under the player's old lane before the pod bursts there.
            local lane = aimX(a)
            a.cue("burrow", 0.35)
            a.tunnel(-dir * 114, lane, 0.94)
            a.wait(1.22)
            a.surface(lane, 0.38)
            a.footprint({x=lane, y=-60}, 0.94)
        end
        a.wait(1.15)
        king(a)
        if row == 1 and repeatTurn then bell(a, -dir * 82, -dir * 44, dir > 0 and 0.26 or pi - 0.26)
        elseif row == 1 then a.diagonal(dir)
        else curtain(a, dir * 32, true, -1) end
        a.wait(row == 1 and 2.24 or 1.22)
        if row == 2 then
            -- Two ends meet on the old fuse. Its final spark travels up the
            -- central shaft or spreads outward in a bell from the lower bank.
            if kingFirst then a.spears({-82,0,82}, false, 1, 0.97)
            else bell(a, 0, -48, pi / 2) end
            a.wait(1.18)
            flower(a)
            a.root(true, aimY(a))
            a.wait(1.97)
        end
        dir = -dir
    end
end

return opening
