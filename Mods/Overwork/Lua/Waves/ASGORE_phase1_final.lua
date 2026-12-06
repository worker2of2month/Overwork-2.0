local P = require "TiredPatterns"
local warning = require "FireWarning"
local magic = require "FinalFurrowMagic"
local startReprise = require "FinalTridentReprise"
local startShelter = require "FinalShelter"
local floor = require "FinalForgeFloor"
local damage = require "AsgoreDamage"
local width, height = 300, 170
P.arena(width, height)

local lockAt, throwAt, pinAt = 1.65, 2.65, 3.28
local tier = Encounter.attackTier or 5
local quiet = not require("Telegraphs").detailed
local dropTimes = {8.4, 11.6, 14.8, 17.9, 20.6, 24.0, 27.1}
if tier <= 2 then
    dropTimes = {8.4, 14.8, 20.6, 27.1}
elseif tier <= 4 then
    dropTimes = {8.4, 11.6, 17.9, 20.6, 27.1}
end
local sparkCount = tier <= 2 and 4 or (tier <= 4 and 6 or 8)
local wallTimes = {5.4, 10.6, 15.7, 20.6, 25.5}
local pullTimes = {30.7, 33.65, 36.6}
local pullOrder = {1, 3, 2}
local clock, nextDrop, nextWall, nextPull = 0, 1, 1, 1
local tracks, fronts, sparks = {}, {}, {}
local side, laneY, angle
local drop, wall, castFrom, returnFrom
local releaseAt = 39.55
local reprise, catchAt, shelter, exposed
local toothSpacing = 13
local unlit = {0.40, 0.32, 0.27}

for i = 1, 3 do
    local track = {offset = (i - 2) * toothSpacing}
    track.line = P.bar(0, 0, 1, 1, P.gold)
    if quiet then track.notch = P.bar(0, 0, 2, 5, P.gold)
    else track.notch = P.piece(P.art .. "strike_mark", 0, 0) end
    tracks[i] = track
end
local weapon = P.trident(0, 0)
weapon.sprite.shader.Set("Asgore", "final_trident")
local weaponScale = 260 / weapon.sprite.width
-- The outer teeth are ten source pixels shorter than the centre tooth.
local pinDepth = 11 * weaponScale + 6
weapon.sprite.Scale(weaponScale, weaponScale)
weapon.sprite.alpha = 0

local function aim()
    side = Player.x < 0 and -1 or 1
    laneY = math.max(-65, math.min(65, Player.y))
    angle = side == 1 and 0 or 180
end

-- u is distance across the arena, measured from the side the weapon entered.
local function point(u, track)
    return side * (u - width / 2), laneY + (track and track.offset or 0)
end

local function paint(length, alpha, color)
    for _, track in ipairs(tracks) do
        local x, y = point(length / 2, track)
        track.line.MoveTo(x, y)
        track.line.sprite.rotation = angle
        track.line.sprite.Scale(math.max(0.1, length), 1.5)
        track.line.sprite.alpha = alpha
        track.line.sprite.color = color
        track.notch.MoveTo(point(width - 3, track))
        if not quiet then
            track.notch.sprite.Scale(0.55, 0.55)
            track.notch.sprite.rotation = angle - 90
        end
        track.notch.sprite.alpha = alpha
    end
end

local function pullAge()
    return nextPull > 1 and clock - pullTimes[nextPull - 1] or nil
end

-- Tip of the full-size rig's trident, relative to its centred 402 x 248 canvas.
local function handTip()
    local grip = Encounter.GetVar("asgoreSpear")
    local a = math.rad(grip.rotation)
    return {x = grip.absx - 141 * math.cos(a) - 104 * math.sin(a),
            y = grip.absy - 141 * math.sin(a) + 104 * math.cos(a),
            angle = grip.rotation + 148.64, length = 355}
end

local function flyBetween(a, b, t, arc)
    local turn = (b.angle - a.angle + 180) % 360 - 180
    local scale = (a.length + (b.length - a.length) * t) / weapon.sprite.width
    weapon.MoveToAbs(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t + arc * math.sin(math.pi*t))
    weapon.sprite.rotation = a.angle + turn * t
    weapon.sprite.Scale(scale, scale)
    weapon.sprite.alpha = 1
end

local function animateThrow()
    if clock < lockAt then aim() end
    if clock < throwAt then
        local locked = clock >= lockAt
        paint(width, locked and 0.92 or 0.45, P.gold)
        local lift = P.ease(clock / lockAt)
        if clock < 2.18 then
            P.pose(-13 * lift, -9 * lift, 10 * lift)
        else
            if not castFrom then
                castFrom = handTip()
                weapon.sprite.layer = "BelowPlayer"
                Encounter.Call("SetAsgoreFreeHand", "release")
            end
            local x, y = point(-24)
            flyBetween(castFrom, {x = Arena.currentx + x, y = Arena.currenty + height/2 + y,
                       angle = angle, length = 260}, P.ease((clock - 2.18) / (throwAt - 2.18)), 38)
            P.pose(8, 10, -5, 0)
        end
        return
    end
    if clock < pinAt then
        local f = (clock - throwAt) / (pinAt - throwAt)
        local u = -24 + f * (width + pinDepth + 24)
        weapon.MoveTo(point(u))
        weapon.sprite.rotation = angle
        weapon.sprite.alpha = 1
        weapon.SetVar("type", "trident")
        paint(math.max(0, math.min(width, u)), 0.85, P.gold)
        P.pose(8, 10, -5, 0)
        return
    end
    local age = pullAge()
    local strain = age and math.sin(math.pi * math.min(1, age / 0.85)) or 0
    local x, y = point(width + pinDepth - strain * 4)
    weapon.MoveTo(x, y)
    weapon.sprite.rotation = angle
    weapon.sprite.alpha = 0.78 + 0.22 * strain
    weapon.SetVar("type", false)
    local castAge = nextDrop > 1 and clock - dropTimes[nextDrop - 1] or 2
    local lift = 0
    local hand = "release"
    if castAge < 1.48 then
        lift = P.ease(castAge / 0.45) * (1 - P.ease((castAge - 0.8) / 0.68))
        if lift > 0.97 then hand = "burn_" .. math.floor(clock * 10) % 6
        elseif lift > 0.68 then hand = "reach"
        elseif lift > 0.39 then hand = "lift"
        elseif lift > 0.14 then hand = "turn" end
    elseif strain > 0.35 then hand = strain > 0.75 and "reach" or "turn" end
    Encounter.Call("SetAsgoreFreeHand", hand)
    P.pose(3 - 13 * strain - 5 * lift, 3 - 11 * strain + 4 * lift, -2 + 5 * strain + 3 * lift, 0)
end

local function front(track, origin, direction, lead, speed)
    local pilot = P.flame(0, 0, 0.53)
    pilot.sprite.color = P.gold
    local fire = {}
    for i = 1, 4 do
        fire[i] = P.flame(0, 0, 0.84 - 0.07 * i)
        fire[i].sprite.alpha = 0
    end
    local glint = P.bar(0, 0, 1, 2, P.gold)
    glint.sprite.rotation = angle
    fronts[#fronts + 1] = {track = track, origin = origin, dir = direction, at = clock,
                           lead = lead, speed = speed, pilot = pilot, fire = fire, glint = glint}
end

local function advanceFronts()
    for i = #fronts, 1, -1 do
        local f = fronts[i]
        local age = clock - f.at
        local function place(p, distance, hot)
            local u = f.origin + f.dir * distance
            local visible = distance >= 0 and u >= 0 and u <= width
            p.sprite.alpha = visible and 1 or 0
            if visible then p.MoveTo(point(u, f.track)) end
            p.SetVar("type", visible and hot and "fire" or false)
        end
        place(f.pilot, age * f.speed, false)
        for j, flame in ipairs(f.fire) do
            place(flame, (age - f.lead) * f.speed - (j - 1) * 6, true)
        end
        local reach = f.dir > 0 and width - f.origin or f.origin
        local head = math.min(reach, age * f.speed)
        local tail = math.min(reach, math.max(0, (age - f.lead) * f.speed))
        f.glint.MoveTo(point(f.origin + f.dir * (head + tail) / 2, f.track))
        f.glint.sprite.Scale(math.max(0.1, head - tail), 2)
        f.glint.sprite.alpha = head > tail and 0.65 or 0
        if (age - f.lead) * f.speed > reach + 20 then
            f.pilot.Remove()
            f.glint.Remove()
            for _, p in ipairs(f.fire) do p.Remove() end
            table.remove(fronts, i)
        end
    end
end

local function markDrop()
    -- Lock the landing when the marker appears; leave its full frame on screen.
    local x = math.max(-width/2 + 13, math.min(width/2 - 13, Player.x))
    local y = math.max(-height/2 + 13, math.min(height/2 - 13, Player.y))
    drop = {age = 0, marker = warning(x, y, 25, 25, 0.36, P.gold, sparkCount)}
end

local function advanceDrop(dt)
    if not drop then return end
    drop.age = drop.age + dt
    local flight = (drop.age - 0.80) / 0.33
    if flight < 0 then return end
    if not drop.ball then
        drop.ball = P.piece("bigfire", drop.marker.x, 0, "falling", "ArenaRain")
        drop.ball.sprite.color = {1, .84, .57}
    end
    local y = drop.marker.absy
    drop.ball.MoveToAbs(drop.marker.absx, y + (502 - y) * (1 - math.min(1, flight * flight)))
    if flight < 1 then return end
    Audio.PlaySound("plusexplode", 0.65)
    floor.impact(drop.marker.x, drop.marker.y, .9)
    local burst = {lit = false}
    for ray = 0, sparkCount - 1 do
        local a = ray * 2 * math.pi / sparkCount
        local p = P.flame(drop.marker.x, drop.marker.y, 0.72, "spark", "ArenaRain")
        sparks[#sparks + 1] = {p = p, vx = math.cos(a) * 174, vy = math.sin(a) * 174, burst = burst}
    end
    drop.ball.Remove()
    drop.marker.Remove()
    drop = nil
end

local function advanceSparks(dt)
    for i = #sparks, 1, -1 do
        local spark = sparks[i]
        local p, dx, dy = spark.p, spark.vx * dt, spark.vy * dt
        local u = width / 2 + side * p.x
        if not spark.burst.lit then
            for _, track in ipairs(tracks) do
                local offset = p.y - laneY - track.offset
                local t = dy ~= 0 and -offset / dy
                if t and t >= 0 and t <= 1 then
                    local contact = u + side * dx * t
                    if contact >= 0 and contact <= width then
                        spark.burst.lit = true
                        for dir = -1, 1, 2 do front(track, contact, dir, 0.74, 145) end
                        Audio.PlaySound("toss", 0.45)
                        break
                    end
                end
            end
        end
        p.Move(dx, dy)
        -- Above the rim, keep diagonal sparks visible until they leave the screen.
        if (math.abs(p.x) > width / 2 + 12 and p.y < height / 2 - 12 and spark.vy <= 0) or
           p.y < -height / 2 - 12 or p.absy > 500 or p.absx < -16 or p.absx > 656 then
            p.Remove()
            table.remove(sparks, i)
        end
    end
end

local function warnWall(index, pulling)
    local gap = index % 2 == 0 and 44 or -44
    local halfGap = (pulling and 19 or 23) + (5 - tier) * 4
    local bends = {0, 0, 34, -26, 36, -70, -18, -34}
    local bend = bends[index]
    wall = {at = clock, parts = {}, markers = {}, gap = gap, bend = bend, halfGap = halfGap,
            lead = pulling and 1.22 or 1.35, speed = pulling and 215 or 190}
    local x = side * (width / 2 - 3)
    wall.rimX = Arena.currentx + x
    floor.route(x, side, gap, bend)
    floor.gate(x, gap, halfGap, .48)
    -- The bracket is interrupted at exactly the opening the wall will carry.
    for edge = -1, 1, 2 do
        local lip = math.max(-height/2, math.min(height/2, gap + edge * halfGap))
        local rim = edge * height / 2
        if math.abs(rim - lip) > 5 then
            wall.markers[#wall.markers + 1] = P.bar(x, (lip + rim)/2, 2, math.abs(rim - lip), P.gold)
            wall.markers[#wall.markers + 1] = P.bar(x - side * 4, lip, 10, 2, P.gold)
            if math.abs(rim - lip) > 30 then
                local sign = P.piece("warning/warning_exclamation", x - side * 10, (lip + rim)/2)
                sign.sprite.Scale(0.40, 0.40)
                sign.sprite.color = P.gold
                wall.markers[#wall.markers + 1] = sign
            end
        end
    end
    for y = -height/2 + 3, height/2, 8 do
        local p = P.flame(x, y, 0.84)
        local shade = #wall.parts % 3
        p.sprite.color = {1, .63 + shade*.12, .29 + shade*.12}
        p.sprite.alpha = math.abs(y - gap) >= halfGap and 0.38 or 0
        wall.parts[#wall.parts + 1] = p
    end
    Audio.PlaySound("Warning", 0.6)
end

local function advanceWall()
    if not wall then return end
    local age = clock - wall.at - wall.lead
    if not wall.hot then
        -- The warning stays on the rim until ignition. Then the wall travels in world space.
        local rimX = Arena.currentx + side * (width / 2 - 3)
        local dx = rimX - wall.rimX
        if dx ~= 0 then
            for _, p in ipairs(wall.markers) do p.Move(dx, 0) end
            for _, p in ipairs(wall.parts) do p.Move(dx, 0) end
        end
        wall.rimX = rimX
        if age < 0 then return end
        wall.hot = true
        Audio.PlaySound("bwoar", 0.70)
        for _, p in ipairs(wall.markers) do p.Remove() end
    end
    local x = wall.rimX - Arena.currentx - side * age * wall.speed
    local gap = wall.gap + wall.bend * P.ease((age*wall.speed/width-.15)/.68)
    floor.gate(x, gap, wall.halfGap, 1)
    floor.route(wall.rimX - Arena.currentx, side, wall.gap, wall.bend)
    for _, p in ipairs(wall.parts) do
        p.x = x
        local hot = math.abs(p.y - gap) >= wall.halfGap
        p.SetVar("type", hot and "stream" or false)
        p.sprite.alpha = hot and 1 or 0
    end
    if side * x < -width/2 - 12 then
        floor.gate(0, 0, 0, 0)
        for _, p in ipairs(wall.parts) do p.Remove() end
        wall = nil
    end
end

aim()
function Update()
    local dt = Time.dt
    local before = clock
    clock = clock + dt
    if magic.update(clock, dt) then paint(width, 0.84, unlit) end
    floor.update(clock)
    if before < lockAt and clock >= lockAt then Audio.PlaySound("Warning", 0.7) end
    if before < throwAt and clock >= throwAt then
        Audio.PlaySound("spearswing")
        weapon.sprite.Scale(weaponScale, weaponScale)
    end
    if before < pinAt and clock >= pinAt then
        weapon.sprite.layer = "ArenaClipped"
        floor.impact(side * width/2, laneY, 1)
        Audio.PlaySound("hammerhit")
        Misc.ShakeScreen(8, 3, true)
        paint(width, 0.84, unlit)
    end
    if clock < releaseAt then animateThrow() end
    if before < 4.65 and clock >= 4.65 then
        front(tracks[2], width, -1, 0.9, 135)
        magic.ring(side, laneY)
        Audio.PlaySound("toss", 0.55)
    end
    if dropTimes[nextDrop] and clock >= dropTimes[nextDrop] then
        markDrop()
        if nextDrop == 1 or (tier == 5 and nextDrop == 5) then magic.record(clock) end
        nextDrop = nextDrop + 1
    end
    if wallTimes[nextWall] and clock >= wallTimes[nextWall] then
        warnWall(nextWall, false)
        if nextWall == 2 and tier >= 3 then magic.shove(side * 58)
        elseif nextWall == 4 and tier == 5 then magic.shove(-side * 58)
        elseif nextWall == 3 and tier >= 3 then magic.ring(-side, -44) end
        nextWall = nextWall + 1
    end
    if pullTimes[nextPull] and clock >= pullTimes[nextPull] then
        local track = tracks[pullOrder[nextPull]]
        track.notch.sprite.color = P.gold
        track.line.sprite.color = {0.65, 0.49, 0.22}
        front(track, width, -1, 0.76, 230 + 10 * nextPull)
        warnWall(#wallTimes + nextPull, true)
        if nextPull == 2 then magic.record(clock) end
        Audio.PlaySound("trident_pickup", 0.75)
        Misc.ShakeScreen(7, 2, true)
        nextPull = nextPull + 1
    end
    advanceSparks(dt)
    advanceDrop(dt)
    advanceFronts()
    advanceWall()
    if clock < releaseAt then return end
    if not reprise then
        reprise = startReprise(weapon, side, flyBetween, floor, tier)
        for _, track in ipairs(tracks) do track.line.Remove(); track.notch.Remove() end
    end
    if not catchAt then
        if not reprise(clock - releaseAt) then return end
        catchAt = clock
        returnFrom = {x = weapon.absx, y = weapon.absy, angle = weapon.sprite.rotation,
                      length = weapon.sprite.width * weapon.sprite.xscale}
        weapon.sprite.layer = "BelowPlayer"
        P.pose(0, 0, 0, 0)
        Audio.PlaySound("spearswing", 0.45)
    end
    local age = clock - catchAt
    if age < 0.59 then
        flyBetween(returnFrom, handTip(), P.ease(age / 0.59), 32)
        return
    end
    if weapon.isactive then
        weapon.Remove()
        Encounter.Call("SetAsgoreTiredMotion")
        Encounter.Call("SetAsgoreFreeHand")
    end
    if age < 1.22 then
        Encounter.Call("SetAsgorePlantedTrident", {P.ease((age - 0.59) / 0.63), 0})
    else
        if not shelter then
            Audio.PlaySound("hammerhit", 0.42)
            shelter, exposed = startShelter(floor, tier)
        end
        if shelter(age - 1.22) then EndWave() end
    end
end

function OnHit(p)
    local kind = p.GetVar("type")
    if kind == "cyan_sweep" then
        if Player.isMoving then damage("colored") end
    elseif kind == "orange_sweep" then
        if not Player.isMoving then damage("colored") end
    elseif kind == "blast" then
        if exposed and exposed() then damage(kind) end
    elseif kind == "lava_fireball" then
        damage("fire")
        p.Remove()
    else P.hit(p) end
end
function EndingWave()
    if Encounter.clearTridentEffects then Encounter.Call("clearTridentEffects") end
    P.clear()
    Encounter.Call("SetAsgoreFreeHand")
    Encounter.Call("SetAsgoreTiredMotion")
    Encounter.Call("SetAsgorePlantedTrident")
end
