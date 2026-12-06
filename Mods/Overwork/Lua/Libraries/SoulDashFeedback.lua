-- Leave heart silhouettes at equal distances along the actual, arena-clamped dash.
return function()
    local feedback, trail = {}, {}
    local spacing, lifetime = 8, 0.23
    local untilNext, crossed

    local function stamp(x,y)
        local sprite=CreateSprite("ut-heart","ArenaClipped")
        sprite.MoveToAbs(x,y)
        sprite.color32=Player.sprite.color32
        sprite.alpha=0.68
        trail[#trail+1]={sprite=sprite,age=0}
    end

    function feedback.start()
        untilNext, crossed=spacing,false
        stamp(Player.absx,Player.absy)
        Audio.PlaySound("soul_dash",0.60)
    end

    function feedback.trace(x,y)
        local dx,dy=Player.absx-x,Player.absy-y
        local distance=math.sqrt(dx*dx+dy*dy)
        while untilNext<=distance do
            stamp(x+dx*untilNext/distance,y+dy*untilNext/distance)
            untilNext=untilNext+spacing
        end
        untilNext=untilNext-distance
    end

    function feedback.passFire()
        if crossed then return end
        crossed=true
        Audio.PlaySound("soul_dash_clear",0.50)
    end

    function feedback.update(dt)
        for i=#trail,1,-1 do
            local mark=trail[i]
            mark.age=mark.age+dt
            local left=1-mark.age/lifetime
            if left<=0 then
                mark.sprite.Remove()
                table.remove(trail,i)
            else
                mark.sprite.alpha=0.68*left
                local size=0.6+0.4*left
                mark.sprite.Scale(size,size)
            end
        end
    end

    function feedback.clear()
        for _,mark in ipairs(trail) do mark.sprite.Remove() end
        trail={}
    end
    return feedback
end
