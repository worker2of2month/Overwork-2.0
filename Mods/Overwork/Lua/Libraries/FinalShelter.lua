local P = require "TiredPatterns"

return function(floor, tier)
    local h = Arena.height / 2
    local rockX, rockY = -54, 32
    local mark = P.bar(rockX, rockY - 8, 32, 2, P.gold)
    local slab = P.piece(P.art .. "basalt", rockX, h + 15)
    local chips = {}
    local landed, shattered, previous = false, false, 0
    local first, breakAt, second = 1.8, 2.64, 4.30
    local firstLap, lastLap = 5.20, 4.55
    local cool = second + firstLap + lastLap
    local radius, width, arc = 58, 21, math.rad(20)
    local capX, capY = radius*math.cos(arc), radius*math.sin(arc)
    local orbitShape = {radius, width, capX, capY}
    local dx, dy, shadowHalf
    local slope = -.36
    -- Warning times are relative to ignition. Each vent crosses the approaching lane.
    local vents = {
        {.48, 59, -42}, {2.80, -42, 59},
        {5.22, 40, -64}, {6.42, 60, 46}, {7.62, -51, 56}, {8.82, -52, -55}
    }
    if tier <= 2 then
        vents = {vents[1], vents[3], vents[6]}
    elseif tier <= 4 then
        vents = {vents[1], vents[2], vents[3], vents[5], vents[6]}
    end
    local nextVent, shots = 1, {}
    local fireFrames = {"firebullet0", "firebullet1"}
    local chargeTime, shotSpeed = .68, 154
    Audio.PlaySound("Warning", 0.6)

    local function updateFireballs(age)
        local vent = vents[nextVent]
        if vent and age >= vent[1] then
            nextVent = nextVent + 1
            local x, y = vent[2], vent[3]
            local heading = math.atan(Player.y-y, Player.x-x)
            local vx, vy = math.cos(heading), math.sin(heading)
            local ray = P.bar(x+vx*17, y+vy*17, 26, 1, P.gold)
            ray.sprite.rotation = math.deg(heading)
            local p = P.piece(fireFrames[1], x, y)
            p.sprite.SetAnimation(fireFrames, .10)
            -- The enlarged outline is visual. Only the original hot core deals damage.
            p.sprite.Scale(.76, .76)
            p.sprite.alpha = 0
            local flame = P.detail(p, fireFrames[1])
            flame.SetAnimation(fireFrames, .10)
            flame.shader.Set("Asgore", "lava_fireball")
            flame.color = {1, .84, .60}
            p.ppcollision = true
            shots[#shots+1] = {p=p, flame=flame, ray=ray, x=x, y=y, vx=vx*shotSpeed, vy=vy*shotSpeed, launch=age+chargeTime}
            Audio.PlaySound("Warning", .28)
        end
        for i = #shots, 1, -1 do
            local shot = shots[i]
            local t = age-shot.launch
            if not shot.p.isactive then
                table.remove(shots, i)
            elseif t < 0 then
                local charge = .65 + .35*P.ease(1+t/chargeTime)
                shot.flame.Scale(charge, charge)
            else
                if shot.ray then
                    shot.ray.Remove()
                    shot.ray = nil
                    shot.flame.Scale(1, 1)
                    shot.flame.color = P.white
                    shot.p.SetVar("type", "lava_fireball")
                    Audio.PlaySound("toss", .50)
                end
                shot.p.MoveTo(shot.x+shot.vx*t, shot.y+shot.vy*t)
                if math.abs(shot.p.x) > Arena.width/2+8 or math.abs(shot.p.y) > h+8 then
                    shot.p.Remove()
                    table.remove(shots, i)
                end
            end
        end
    end

    -- The cool island is a circular arc with round ends. Its inner edge leaves the hub hot.
    local function covered(x, y)
        if not shattered then
            return y <= rockY and math.abs(x-rockX-slope*(rockY-y)) <= shadowHalf
        end
        local forward, lateral = x*dx+y*dy, math.abs(y*dx-x*dy)
        if forward*capY >= lateral*capX then
            return math.abs(math.sqrt(x*x+y*y)-radius) <= width
        end
        return (forward-capX)^2 + (lateral-capY)^2 <= width^2
    end
    local function exposed()
        local x, y = Player.x, Player.y
        return not (covered(x-3,y-3) and covered(x+3,y-3) and covered(x-3,y+3) and covered(x+3,y+3))
    end
    local function update(t)
        local fall = math.max(0, math.min(1, (t - 0.30) / 0.56))
        if not shattered then
            shadowHalf = 13+9*fall
            floor.shadow(rockX, rockY, slope, shadowHalf)
            slab.y = h + 15 + (rockY - h - 15) * fall * fall
            slab.SetVar("type", fall > 0 and fall < 1 and "heavy" or false)
            if fall == 1 and not landed then
                landed = true
                mark.Remove()
                floor.impact(rockX, rockY, .85)
                Audio.PlaySound("hammerhit", 0.6)
            end
            if t > first then
                local heat = P.ease((t-first)/(breakAt-first))
                slab.sprite.color = {1, 1-.52*heat, 1-.74*heat}
                slab.x = rockX + math.sin(t*56)*heat*2
            end
        end
        if t >= breakAt and not shattered then
            shattered = true
            slab.Remove()
            floor.impact(rockX, rockY, 1)
            Audio.PlaySound("plusexplode", .65)
            Audio.PlaySound("Warning", .6)
            for i = 1, 7 do
                local chip = P.piece(P.art .. "chip", rockX, rockY)
                chip.sprite.Scale(.60 + i%3*.20, .8)
                chips[i] = chip
            end
        end
        for i, chip in ipairs(chips) do
            if chip.isactive then
                local age = t - breakAt
                chip.MoveTo(rockX+(i-4)*age*33, rockY+age*(47+i*19%62)-age*age*126)
                chip.sprite.rotation = i*43+age*(i-4)*110
                chip.sprite.alpha = 1-P.ease((age-.45)/.45)
                if age >= .9 then chip.Remove() end
            end
        end

        local hot = (t >= first and t < breakAt) or (t >= second and t < cool)
        local fade = 1-P.ease((t-cool)/.46)
        local warn = shattered and P.ease((t-breakAt)/(second-breakAt)) or P.ease(t/first)
        if shattered then
            local age = math.max(0, t-second)
            local laps = math.min(1, age/firstLap) + math.max(0, math.min(1, (age-firstLap)/lastLap))
            local angle = math.rad(-162 + 18*warn + 360*laps)
            dx, dy = math.cos(angle), math.sin(angle)
            floor.orbit(dx, dy, orbitShape)
            updateFireballs(age)
            if previous < second+firstLap and t >= second+firstLap then
                floor.impact(0, 0, .65)
                Audio.PlaySound("hammerhit", .45)
            end
        end
        local intensity = hot and 1 or (.25+.38*warn)
        floor.light(intensity*fade, hot)
        Encounter.Call("SetAsgorePlantedTrident", {1, shattered and fade or .25})
        if (previous < first and t >= first) or (previous < second and t >= second) then
            Audio.PlaySound("bwoar")
            Misc.ShakeScreen(4, 2, true)
        end
        previous = t
        return t >= cool+.46
    end
    return update, exposed
end
