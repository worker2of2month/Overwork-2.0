local art = "asgore_phase1/attack/forge/falling_ring"
local flames = {art .. "0", art .. "1"}

return function()
    local rings, active = {}, {}

    local function remove(ring)
        if ring.marker and ring.marker.isactive then ring.marker.Remove() end
        for _, piece in ipairs(ring.pieces) do
            if piece.shot.isactive then piece.shot.Remove() end
        end
    end

    function rings.drop(x, offset, speed, radius, gapAngle, halfGap, warning)
        local top = Arena.height / 2
        local ring = {startY = top + offset, age = -warning, speed = speed, radius = radius, pieces = {}}
        -- Both gold tips travel with the opening. Adjacent flames overlap along
        -- the rest of the circumference, including at the largest radius.
        local arc = 360 - 2 * halfGap
        local steps = math.ceil(radius * math.rad(arc) / 8)
        for i = 0, steps do
            local angle = gapAngle + halfGap + arc * i / steps
            local dx, dy = radius * math.cos(math.rad(angle)), radius * math.sin(math.rad(angle))
            local tip = i == 0 or i == steps
            local p = CreateProjectile(tip and art .. "_tip" or flames[1], x + dx, ring.startY + dy, "ArenaClipped")
            if not tip then p.sprite.SetAnimation(flames, 0.1) end
            p.sprite.rotation = angle + 90
            p.sprite.alpha = 0.38
            p.ppcollision = true
            ring.pieces[#ring.pieces + 1] = {shot = p, dy = dy}
        end
        -- The small wheel remains visible even when the entire arc is above the arena.
        ring.marker = CreateProjectile(art .. "_warning", x, top - 12, "ArenaClipped")
        ring.marker.sprite.rotation = gapAngle
        active[#active + 1] = ring
        Audio.PlaySound("trident_pickup", 0.30)
    end

    function rings.update()
        for i = #active, 1, -1 do
            local ring = active[i]
            ring.age = ring.age + Time.dt
            if ring.age >= 0 then
                local y = ring.startY - ring.speed * ring.age
                if y + ring.radius < -Arena.height / 2 - 8 then
                    remove(ring)
                    table.remove(active, i)
                else
                    local launch = ring.marker ~= nil
                    if launch then
                        ring.marker.Remove()
                        ring.marker = nil
                        Audio.PlaySound("toss", 0.35)
                    end
                    for _, piece in ipairs(ring.pieces) do
                        piece.shot.y = y + piece.dy
                        if launch then
                            piece.shot.sprite.alpha = 1
                            piece.shot.SetVar("type", "stream")
                        end
                    end
                end
            end
        end
    end

    function rings.clear()
        for _, ring in ipairs(active) do remove(ring) end
        active = {}
    end

    return rings
end
