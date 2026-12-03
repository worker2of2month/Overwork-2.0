-- A summoned palm meets the rim before pushing the box and its soul through world-space hazards.
local P = require "TiredPatterns"

return function(dx, dy, windup, transit, recovery)
    -- MoveTo takes the arena origin, five pixels below its inner bottom edge.
    local x0, y0 = Arena.currentx, Arena.currenty - 5
    local nx, ny = dx == 0 and 0 or dx / math.abs(dx), dy == 0 and 0 or dy / math.abs(dy)
    local rightPalm = dx > 0
    local palm = CreateProjectile("asgore_phase1/attack/" .. (rightPalm and "rhand" or "lhand"), 0, 0, "BelowPlayer")
    -- The broad outer edge of the palm meets the rim. On the lower rim the
    -- wrist sits by the corner so the fingers extend away from the HP display.
    if dy > 0 then palm.sprite.SetPivot(7/30, 8/50)
    else palm.sprite.SetPivot(rightPalm and 28/30 or 2/30, 0.5) end
    palm.sprite.rotation = dy > 0 and -90 or (dy < 0 and 90 or 0)
    palm.sprite.alpha = 0
    local ripples = {}
    for i = 1, 2 do
        local ripple = CreateProjectile(P.art .. "pressure", 0, 0, "BelowPlayer")
        ripple.sprite.rotation = math.deg(math.atan(dy, dx))
        ripple.sprite.alpha = 0
        ripples[i] = ripple
    end
    local t = 0
    return function(dt)
        local prev = t
        t = t + dt
        local progress = P.ease((t - windup) / transit)
        local x, y = x0 + dx * progress, y0 + dy * progress
        Arena.MoveTo(x, y, true, true)
        local release = P.ease((t - windup - transit) / recovery)
        -- The cast appears outside the trailing wall, touches it before the shove
        -- and stays planted until the arena stops.
        local approach = P.ease((t - 0.16) / (windup - 0.28)) * (1 - release)
        local gap = 18 * (1 - approach)
        local halfW, halfH = Arena.currentwidth / 2, Arena.currentheight / 2
        local palmX = x - nx * (halfW + 4 + gap)
        if ny > 0 then palmX = x + halfW + 2 end
        local palmY = y + 5 + halfH - ny * (halfH + 4 + gap)
        palm.MoveToAbs(palmX, palmY)
        palm.sprite.alpha = 0.88 * approach
        for i, ripple in ipairs(ripples) do
            local pulse = (t * 1.8 + i * 0.5) % 1
            local behind = 16 + 13 * pulse
            -- On the lower corner the wake trails outward, beside the status bar.
            local rx = ny > 0 and palmX + behind or palmX - nx * behind
            local ry = ny > 0 and palmY - 5 or palmY - ny * behind
            ripple.MoveToAbs(rx, ry)
            ripple.sprite.Scale(0.65 + pulse * 0.35, 0.64 + pulse * 0.54)
            ripple.sprite.alpha = 0.70 * approach * math.sin(math.pi * pulse)
        end
        if prev < windup and t >= windup then
            Audio.PlaySound("hammerhit", 0.52)
            Misc.ShakeScreen(5, 2, false)
        end
        if t >= windup + transit + recovery then
            palm.Remove()
            for _, ripple in ipairs(ripples) do ripple.Remove() end
            return true
        end
    end
end
