-- A faint dashed lane that drifts the way a shot is about to fly. It marks the
-- row or column and the direction at once, without the weight of a solid line.
-- spawn(image, x, y) must return a harmless projectile; the caller's own
-- clean-up may also remove it. Call update(dt) every frame and remove() at launch.
local spacing, dash, speed = 12, 6, 30

return function(spawn, x, y, vertical, length, direction, color, alpha)
    local count = math.ceil(length / spacing) + 2
    local dashes = {}
    for i = 1, count do
        local p = spawn("px", x, y)
        p.sprite.Scale(vertical and 1 or dash, vertical and dash or 1)
        p.sprite.color = color
        p.sprite.alpha = alpha
        dashes[i] = p
    end
    local hint, phase = {}, 0
    function hint.update(dt)
        phase = (phase + dt * speed * direction) % spacing
        for i, p in ipairs(dashes) do
            if p.isactive then
                -- The arena clips dashes that run past its rim.
                local along = (i - 2) * spacing + phase - length / 2
                p.MoveTo(vertical and x or x + along, vertical and y + along or y)
            end
        end
    end
    function hint.remove()
        for _, p in ipairs(dashes) do
            if p.isactive then p.Remove() end
        end
    end
    hint.update(0)
    return hint
end
