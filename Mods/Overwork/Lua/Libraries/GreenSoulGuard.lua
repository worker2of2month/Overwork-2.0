local art = "Souls/Green/"
local angles = {-90, 0, 90, 180} -- Right, up, left, down, measured from the top.
local arrows = {"Right", "Up", "Left", "Down"}

return function()
    local ring = CreateSprite(art .. "ring", "ArenaClipped")
    local trail = CreateSprite(art .. "guard", "ArenaClipped")
    local edge = CreateSprite(art .. "guard", "ArenaClipped")
    local spark = CreateSprite(art .. "impact", "ArenaClipped")
    local facing, fromAngle, turnLeft = 2, 0, 0
    local blockSide, flashLeft = 2, 0
    local turnTime, flashTime = 0.09, 0.15
    local guard = {}

    function guard.direction(current)
        for side, key in ipairs(arrows) do
            if Input[key] == 1 then return side end
        end
        if (Input[arrows[current]] or 0) > 0 then return current end
        for side, key in ipairs(arrows) do
            if (Input[key] or 0) > 0 then return side end
        end
        return current
    end

    local function onRing(sprite, angle, distance)
        local radians = math.rad(angle)
        sprite.MoveToAbs(math.floor(Player.absx - distance * math.sin(radians) + 0.5),
                         math.floor(Player.absy + distance * math.cos(radians) + 0.5))
        sprite.rotation = angle
    end

    function guard.update(dt, side)
        if side ~= facing then
            fromAngle = angles[facing]
            facing, turnLeft = side, turnTime
        end
        turnLeft = math.max(0, turnLeft - dt)
        flashLeft = math.max(0, flashLeft - dt)
        ring.MoveToAbs(Player.absx, Player.absy)
        local recoil = blockSide == side and math.sin(math.pi * flashLeft / flashTime) * 2 or 0
        onRing(edge, angles[side], 20 - recoil)

        -- The solid edge follows input immediately. Its afterimage traces the turn.
        trail.alpha = 0.32 * turnLeft / turnTime
        if turnLeft > 0 then
            local arc = (angles[side] - fromAngle + 180) % 360 - 180
            onRing(trail, fromAngle + arc * (1 - turnLeft / turnTime), 20)
        end
        spark.alpha = flashLeft / flashTime
        if flashLeft > 0 then onRing(spark, angles[blockSide], 25) end
    end

    function guard.block(side)
        blockSide, flashLeft = side, flashTime
        onRing(spark, angles[side], 25)
        spark.alpha = 1
    end

    function guard.remove()
        ring.Remove()
        trail.Remove()
        edge.Remove()
        spark.Remove()
    end

    guard.update(0, facing)
    return guard
end
