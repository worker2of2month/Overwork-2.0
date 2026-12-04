local vines = "asgore_phase2/shield_vine/"
local sides = {{1,0,180},{0,1,-90},{-1,0,0},{0,-1,90}}

return function(side)
    local dx, dy, angle = table.unpack(sides[side])
    local vine = CreateSprite(vines .. "rest", "ArenaClipped")
    vine.SetPivot(0, 0.5)
    vine.rotation = angle
    local wall = dx ~= 0 and Arena.width / 2 or Arena.height / 2
    vine.MoveToAbs(Player.absx + dx * wall, Player.absy + dy * wall)
    local swung = false
    local strike = {}

    local function pose(prepare, drive, retreat, blocked)
        if retreat > 0.74 then return "rest" end
        if retreat > 0.41 then return "back" end
        if retreat > 0.10 then return "spring" end
        if blocked then return "stop" end
        if drive > 0.80 then return "straight" end
        if drive > 0.43 then return "reach" end
        if drive > 0.20 then return "lash" end
        if drive > 0 then return "uncoil" end
        if prepare > 0.68 then return "tense" end
        if prepare > 0.37 then return "coil" end
        if prepare > 0.13 then return "lift" end
        return "rest"
    end

    function strike.update(prepare, drive, retreat, distance, blocked)
        if drive > 0 and not swung then
            Audio.PlaySound("flowey_lunge", 0.48)
            swung = true
        end
        local lash = pose(prepare, drive, retreat, blocked)
        if vine.spritename ~= vines .. lash then vine.Set(vines .. lash) end
        local length = math.max(0, wall - distance)
        vine.Scale(length / vine.width, math.min(1, length / 9))
    end

    function strike.remove()
        vine.Remove()
    end
    return strike
end
