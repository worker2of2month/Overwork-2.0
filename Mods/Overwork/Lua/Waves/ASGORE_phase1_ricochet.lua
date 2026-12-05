local P = require "TiredPatterns"
local Flames = require "RicochetFlames"
local warningSign = require "FireWarningSign"
local quiet = (Encounter.campaignDifficulty or 3) >= 3
P.arena(212, 144)
local spear, carried, notches, legs, sparks
local tier = P.tier
local windup = ({1.15, 0.85, 0.80, 0.75, 0.69})[tier] + (Encounter.asgoreTauntedWave and 0.30 or 0)
local speed = ({246, 292, 311, 333, 355})[tier]
local rebounds = ({2, 3, 3, 4, 5})[tier]
local launchCount = ({5, 7, 7, 9, 9})[tier]
local fanSize = ({5, 5, 7, 7, 9})[tier]
local exitTime, entryTime = 0.36, 0.32
local awayTime = P.repeatAttack and 0.10 or 0.22
local turnTime = exitTime + awayTime + entryTime
local releaseTime, catchTime, settleTime = 0.43, 0.46, 0.32
local launchX, launchY, launchAngle, redirectAt
local round, elapsed, roundEnd = 0, 0, 0
local wake

-- Distance from a tip to the edge of the 640 x 480 view along a unit ray.
-- Leave room for the blade width and, on departure, the entire trailing shaft.
local function outside(x, y, dx, dy, trailing)
    local edgeX = dx >= 0 and 682 or -42
    local edgeY = dy >= 0 and 522 or -42
    local tx = math.abs(dx) > 0.0001 and (edgeX - x) / dx or math.huge
    local ty = math.abs(dy) > 0.0001 and (edgeY - y) / dy or math.huge
    return math.max(0, math.min(tx, ty)) + trailing
end

local function begin(round)
    local side = round % 2 == 1 and 1 or -1
    -- Reflect a straight ray against the top and bottom; the marked contact
    -- points have equal horizontal spacing for equal vertical distances.
    local bounces = rebounds
    local stride = 232 / bounces
    local path = {{x = -126 * side, y = 0}}
    notches, legs, sparks = {}, {}, {}
    local sign = round % 3 == 2 and -1 or 1
    for i = 1, bounces do
        local x = (-126 + (i - 0.5) * stride) * side
        local y = 69 * sign
        path[#path + 1] = {x = x, y = y}
        if quiet then
            notches[i] = P.piece("warning/warning_exclamation", x, y - sign * 4)
            warningSign(notches[i].sprite, 0.26)
            notches[i].sprite.alpha = i == 1 and 1 or 0.3 -- later bounces show faintly
        else
            notches[i] = P.piece(P.art .. "strike_mark", x, y)
            notches[i].sprite.rotation = sign > 0 and 0 or 180
        end
        sign = -sign
    end
    local last = path[#path]
    local endX = 108 * side
    path[#path + 1] = {x = endX, y = last.y + (endX - last.x) / (side * stride) * sign * 138}
    local centerY = Arena.currenty + 5 + Arena.currentheight / 2
    local start = windup + releaseTime + awayTime + entryTime
    for i = 2, #path do
        local a, b = path[i - 1], path[i]
        local dx, dy = b.x - a.x, b.y - a.y
        local length = math.sqrt(dx * dx + dy * dy)
        dx, dy = dx / length, dy / length
        local finish = start + length / speed
        legs[#legs + 1] = {a = a, b = b, start = start, finish = finish, dx = dx, dy = dy,
            angle = math.deg(math.atan(dy, dx)),
            entry = outside(Arena.currentx + a.x, centerY + a.y, -dx, -dy, 0),
            exit = outside(Arena.currentx + b.x, centerY + b.y, dx, dy, 322)}
        start = finish + turnTime
    end
    roundEnd = legs[#legs].finish + exitTime + awayTime + catchTime + settleTime
    wake = Flames.new(P, P.piece("empty", 0, 0, nil, "BelowPlayer"))
    spear = P.trident(path[1].x, 0, "BelowPlayer")
    spear.sprite.alpha = 0
    carried = P.piece("asgore_phase1/trident", 0, 0, nil, "BelowPlayer")
    carried.sprite.alpha = 0
    launchX = nil
    redirectAt = -1
    if not quiet then Audio.PlaySound("Warning") end
end

local function fireFan(x, y, aim, count, spacing, wait, velocity, fromHand)
    for j = 1, count do
        local angle = aim + (j - (count + 1) / 2) * spacing
        local dx, dy = math.cos(angle), math.sin(angle)
        local p = P.flame(x + 13 * dx, y + 13 * dy, 0.88, nil, fromHand and "BelowPlayer" or "ArenaClipped")
        p.sprite.rotation = math.deg(angle) + 90
        p.ppcollision = true
        p.sprite.alpha = 0.58
        p.sprite.color = P.gold
        sparks[#sparks + 1] = {p = p, vx = dx * velocity, vy = dy * velocity, wait = wait, fromHand = fromHand}
    end
end

local function scatter(point)
    local inward = point.y > 0 and -math.pi / 2 or math.pi / 2
    local aim = math.atan(Player.y - point.y, Player.x - point.x)
    local turn = (aim - inward + math.pi) % (2 * math.pi) - math.pi
    aim = inward + math.max(-0.49, math.min(0.49, turn))
    local spacing = 1.72 / (fanSize - 1)
    fireFan(point.x, point.y, aim, fanSize, spacing, 0.44, 146 + math.max(0, tier - 2) * 9)
    if P.repeatAttack then
        -- The delayed fan threads the openings between the first shots.
        fireFan(point.x, point.y, aim, fanSize - 1, spacing, 0.96, 166 + math.max(0, tier - 2) * 9)
    end
    wake:burst(Arena.currentx + point.x, Arena.currenty + 5 + Arena.currentheight / 2 + point.y, 20)
end

local function heldFlameOrigin(weapon)
    -- On the shaft just beyond the forward hand. The idle blade tip can be offscreen.
    local a = math.rad(weapon.rotation)
    local dx, dy = -62, 68
    return weapon.absx + dx * math.cos(a) - dy * math.sin(a),
           weapon.absy + dx * math.sin(a) + dy * math.cos(a), a + math.atan(dy, dx)
end

local openingHand = {"release", "turn", "lift", "rise", "reach"}
local directingHand = {"wane", "lower", "settle", "lift", "rise", "reach"}
local catchingHand = {"wane", "lower", "settle", "lower_mid", "turn", "release"}
local function handCel(frames, progress)
    return frames[1 + math.floor(math.min(0.999, math.max(0, progress)) * #frames)]
end

local function tick(t, prev)
    for i = #sparks, 1, -1 do
        local spark = sparks[i]
        local movingTime = math.min(Time.dt, math.max(0, Time.dt - spark.wait))
        spark.wait = spark.wait - Time.dt
        if spark.wait <= 0 then
            if not spark.armed then
                spark.armed = true
                spark.p.SetVar("type", "spark")
                spark.p.sprite.alpha = 1
                spark.p.sprite.color = P.white
            end
            spark.p.Move(spark.vx * movingTime, spark.vy * movingTime)
            local gone
            if spark.fromHand then
                gone = spark.p.absx < -14 or spark.p.absx > 654 or spark.p.absy < Arena.currenty - 10
            else
                gone = math.abs(spark.p.x) > 118 or math.abs(spark.p.y) > 85
            end
            if gone then
                spark.p.Remove()
                table.remove(sparks, i)
            end
        end
    end
    if t < windup then
        local ready = P.ease(t / windup)
        P.pose(-9 * ready, -8 * ready, 5 * ready)
        if not quiet then
            for i, notch in ipairs(notches) do
                notch.sprite.alpha = t >= (i - 1) * 0.15 and 1 or 0.18
            end
        end
        return
    end
    local held = Encounter.GetVar("asgoreSpear")
    if not launchX then
        launchX, launchY, launchAngle = held.absx, held.absy, held.rotation
        Audio.PlaySound("spearswing")
        carried.MoveToAbs(launchX, launchY)
        carried.sprite.rotation = launchAngle
        local castX, castY = heldFlameOrigin(carried.sprite)
        local x, y = castX - Arena.currentx, castY - (Arena.currenty + 5 + Arena.currentheight / 2)
        local aim = math.atan(Player.y - y, Player.x - x)
        fireFan(x, y, aim, launchCount, 0.14, 0.27, ({181, 212, 225, 238, 251})[tier], true)
        wake:burst(castX, castY, 24)
        Audio.PlaySound("bwoar", 0.44)
    end
    local flight = t - windup
    local catchAt = roundEnd - settleTime - catchTime
    if t >= catchAt then
        local f = math.min(1, (t - catchAt) / catchTime)
        if f < 1 then Encounter.Call("SetAsgoreFreeHand", {handCel(catchingHand, f)})
        else Encounter.Call("SetAsgoreFreeHand") end
        if prev < catchAt + catchTime and t >= catchAt + catchTime then Audio.PlaySound("trident_pickup", 0.65) end
        local brace = f < 1 and P.ease(f) or 1 - P.ease((t - catchAt - catchTime) / settleTime)
        P.pose(5 * brace, 7 * brace, -4 * brace, f < 1 and 0 or 1)
        carried.MoveToAbs(held.absx - 610 * (1-f)^1.55, held.absy + 180 * (1-f)^1.55)
        carried.sprite.rotation = held.rotation
        carried.sprite.alpha = f < 1 and 1 or 0
        return
    end
    local recoil = 1 - P.ease(flight / 0.40)
    local beat = 0.5 + 0.5 * math.sin(flight * 5)
    P.pose(5 + 8 * recoil + 2 * beat, 6 + 8 * recoil, -3 - 3 * beat, 0)
    local cel = flight < 0.38 and handCel(openingHand, flight / 0.38)
        or "burn_" .. math.floor(flight * 11) % 6
    if t - redirectAt < 0.48 then cel = handCel(directingHand, (t - redirectAt) / 0.48) end
    Encounter.Call("SetAsgoreFreeHand", {cel})
    if flight < releaseTime then
        local f = flight / releaseTime
        carried.MoveToAbs(launchX - 610 * f^1.35, launchY + 180 * f^1.35)
        carried.sprite.rotation = launchAngle
        carried.sprite.alpha = 1
        return
    end
    carried.sprite.alpha = 0
    for i, leg in ipairs(legs) do
        if t < leg.start then
            local f = math.min(1, (leg.start - t) / entryTime)
            local distance = speed * entryTime * f + (leg.entry - speed * entryTime) * f^2
            spear.MoveTo(leg.a.x - leg.dx * distance, leg.a.y - leg.dy * distance)
            spear.sprite.rotation = leg.angle
            spear.SetVar("type", false)
            spear.sprite.alpha = 1
            return
        end
        if t <= leg.finish then
            local f = (t - leg.start) / (leg.finish - leg.start)
            spear.MoveTo(leg.a.x + (leg.b.x - leg.a.x) * f, leg.a.y + (leg.b.y - leg.a.y) * f)
            spear.sprite.rotation = leg.angle
            spear.SetVar("type", "trident")
            spear.sprite.alpha = 1
            return
        end
        if notches[i] and notches[i].isactive then
            notches[i].Remove()
            if quiet and notches[i + 1] then notches[i + 1].sprite.alpha = 1 end
            redirectAt = leg.finish
            scatter(leg.b)
            Audio.PlaySound("hammerhit", 0.45)
        end
        if t < leg.finish + exitTime then
            local f = (t - leg.finish) / exitTime
            local distance = speed * exitTime * f + (leg.exit - speed * exitTime) * f^2
            spear.MoveTo(leg.b.x + leg.dx * distance, leg.b.y + leg.dy * distance)
            spear.sprite.rotation = leg.angle
            spear.SetVar("type", false)
            return
        end
    end
    if spear.isactive then spear.Remove() end
end

function Update()
    if elapsed >= roundEnd then
        P.clear()
        round = round + 1
        if round > 2 then EndWave(); return end
        begin(round)
        elapsed = 0
    end
    local previous = elapsed
    elapsed = elapsed + Time.dt
    tick(elapsed, previous)
    wake:update(Time.dt)
    if elapsed < windup and elapsed > windup * 0.28 then
        local held = Encounter.GetVar("asgoreSpear")
        local x, y, angle = heldFlameOrigin(held)
        wake:trace(held, x, y, angle, Time.dt)
    elseif carried.sprite.alpha > 0 then
        local x, y, angle = heldFlameOrigin(carried.sprite)
        wake:trace(carried, x, y, angle, Time.dt)
    elseif spear.isactive and spear.sprite.alpha > 0 then
        wake:trace(spear, spear.absx, spear.absy, math.rad(spear.sprite.rotation), Time.dt)
    else
        wake:trace(nil)
    end
end
EndingWave, OnHit = P.clear, P.hit
