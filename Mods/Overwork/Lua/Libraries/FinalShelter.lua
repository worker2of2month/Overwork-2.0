local P = require "TiredPatterns"

return function(floor)
    local h = Arena.height / 2
    local shaftX = Encounter.GetVar("asgoreFeet").absx + 168 - Arena.currentx
    local rockX, rockY = -54, 32
    local mark = P.bar(rockX, rockY - 8, 32, 2, P.gold)
    local slab = P.piece(P.art .. "basalt", rockX, h + 15)
    local rows, chips = {}, {}
    for i = 1, h do rows[i] = {} end
    local landed, shattered, previous = false, false, 0
    local first, breakAt, second, cool = 1.8, 2.64, 4.30, 5.94
    Audio.PlaySound("Warning", 0.6)

    -- The shader samples these same two-pixel slices, from the bottom rim upwards.
    local function covered(x, y)
        local row = rows[math.max(1, math.min(#rows, 1 + math.floor((y + h) / 2)))]
        return (x - 3 >= row[1] and x + 3 <= row[2]) or
               (x - 3 >= row[3] and x + 3 <= row[4])
    end
    local function exposed()
        return not (covered(Player.x, Player.y - 3) and covered(Player.x, Player.y + 3))
    end
    local function update(t)
        local fall = math.max(0, math.min(1, (t - 0.30) / 0.56))
        if not shattered then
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

        local swing = P.ease((t-second+.12)/1.70)
        local tilt = -.74 + .65*swing
        local shaftWidth = P.ease((t-breakAt)/.35)
        local hot = (t >= first and t < breakAt) or (t >= second and t < cool)
        local fade = 1-P.ease((t-cool)/.46)
        for i, row in ipairs(rows) do
            local y = -h + i*2 - 1
            row[1], row[2], row[3], row[4] = -500, -500, -500, -500
            if not shattered and y <= rockY then
                local lee = rockX - .36*(rockY-y)
                local half = 13+9*fall
                row[1], row[2] = lee-half, lee+half
            end
            if shaftWidth > 0 then
                local depth = h-y
                local center = shaftX+depth*tilt
                local half = (13+.064*depth)*shaftWidth
                row[3], row[4] = center-half, center+half
            end
        end
        local warn = shattered and P.ease((t-breakAt)/(second-breakAt)) or P.ease(t/first)
        local intensity = hot and 1 or (.25+.38*warn)
        floor.light(rows, intensity*fade, hot)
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
