local showWarningSign = require "FireWarningSign"
local art = "asgore_phase1/attack/forge/falling_ring"
local flames = {art .. "0", art .. "1"}
local ember = "asgore_phase2/strikes/ember"
local emberFrames = {ember .. "0", ember .. "1", ember .. "2"}

return function()
    local rings, active = {}, {}
    local quietWarning = not require("Telegraphs").detailed

    local function remove(ring)
        if ring.marker and ring.marker.isactive then ring.marker.Remove() end
        for _, piece in ipairs(ring.pieces) do
            if piece.shot.isactive then piece.shot.Remove() end
        end
    end

    function rings.drop(x, offset, speed, radius, gapAngle, halfGap, warning)
        local top = Arena.height / 2
        local ring = {x = x, startY = top + offset, age = -warning, speed = speed, radius = radius,
                      distance = 2 * top + offset + radius, turn = x < 0 and 72 or -72, pieces = {}}
        -- Both gold tips travel with the opening. Adjacent flames overlap along
        -- the rest of the circumference, including at the largest radius.
        local arc = 360 - 2 * halfGap
        local steps = math.ceil(1.33 * radius * math.rad(arc) / 8)
        for i = 0, steps do
            local angle = gapAngle + halfGap + arc * i / steps
            local dx, dy = math.cos(math.rad(angle)), math.sin(math.rad(angle))
            local tip = i == 0 or i == steps
            local p = CreateProjectile(tip and art .. "_tip" or flames[1], x + radius * dx, ring.startY + radius * dy, "ArenaClipped")
            if not tip then p.sprite.SetAnimation(flames, 0.1) end
            p.sprite.rotation = angle + 90
            p.sprite.alpha = 0.38
            p.ppcollision = true
            ring.pieces[#ring.pieces + 1] = {shot = p, dx = dx, dy = dy, angle = angle}
        end
        -- Show where the ring will enter while its opening is still offscreen.
        if quietWarning then
            ring.marker = CreateProjectile("warning/warning_exclamation", x, top - 9, "ArenaClipped")
            showWarningSign(ring.marker.sprite, 0.25)
        else
            ring.marker = CreateProjectile(emberFrames[1], x, top - 6, "ArenaClipped")
            ring.marker.sprite.SetAnimation(emberFrames, 0.12)
            ring.marker.sprite.Scale(0.75, 0.75)
            Audio.PlaySound("trident_pickup", 0.30)
        end
        -- Two gold spokes under the marker frame the ring's opening, so its side
        -- is known before the ring drops into the box.
        for _, edge in ipairs({gapAngle - halfGap, gapAngle + halfGap}) do
            local spoke = CreateSprite("px", "ArenaClipped")
            spoke.SetParent(ring.marker.sprite)
            spoke.SetAnchor(0.5, 0.5)
            spoke.SetPivot(0, 0.5)
            spoke.MoveTo(0, 0)
            spoke.Scale(16, 2)
            spoke.rotation = edge
            spoke.color = {1, 0.76, 0.26}
            spoke.alpha = 0.9
        end
        active[#active + 1] = ring
    end

    function rings.update()
        for i = #active, 1, -1 do
            local ring = active[i]
            ring.age = ring.age + Time.dt
            if ring.age >= 0 then
                local y = ring.startY - ring.speed * ring.age
                local progress = math.min(1, ring.speed * ring.age / ring.distance)
                local turn = ring.turn * progress^2 * (3 - 2 * progress)
                local c, s = math.cos(math.rad(turn)), math.sin(math.rad(turn))
                local radius = ring.radius * (1 + 0.33 * math.sin(math.pi * progress)^2)
                if y + radius < -Arena.height / 2 - 8 then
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
                        piece.shot.MoveTo(ring.x + radius * (piece.dx * c - piece.dy * s),
                                          y + radius * (piece.dx * s + piece.dy * c))
                        piece.shot.sprite.rotation = piece.angle + turn + 90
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
