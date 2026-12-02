local P = require "TiredPatterns"

-- Return one bell pulse. The same gold tips frame the opening throughout its flight.
return function(x, y, axis, turn, windup, speed, reach)
    local segments = {}
    local divisions = 74
    -- Both ends of the escape sector keep their gold colour after the bell strikes.
    for i = 5, divisions - 5 do
        local angle = axis + i * 2 * math.pi / divisions
        local edge = i == 5 or i == divisions - 5
        local p = P.piece("a_torielflameL0", x, y)
        p.sprite.SetAnimation({"a_torielflameL0", "a_torielflameR1", "a_torielflameR0", "a_torielflameL1"}, 0.09 + i % 3 * 0.012)
        p.sprite.rotation = math.deg(angle) - 90
        p.sprite.color = edge and P.gold or P.white
        p.ppcollision = true
        local core
        if i % 3 == 0 or edge then
            core = P.detail(p, P.fireFrames[1])
            core.SetAnimation(P.fireFrames, 0.075)
            core.color = edge and P.gold or P.white
        end
        segments[#segments + 1] = {p = p, core = core, angle = angle, edge = edge, index = i}
    end
    local age = 0
    Audio.PlaySound("Warning", 0.5)
    return function(dt)
        local prev = age
        age = prev + dt
        local hot = age >= windup
        if hot and prev < windup then
            Audio.PlaySound("hammerhit")
            Misc.ShakeScreen(4, 2, false)
        end
        local r = 18 + math.max(0, age - windup) * speed
        if r > reach then
            for _, s in ipairs(segments) do s.p.Remove() end
            return true
        end
        local stride = r < 32 and 3 or (r < 75 and 2 or 1)
        -- On repeat, alternate the direction of the turn. The gold tips turn with the gap.
        local twist = turn * P.ease(age / (windup + 1.15))
        for _, s in ipairs(segments) do
            local angle = s.angle + twist
            s.p.MoveTo(x + math.cos(angle) * r, y + math.sin(angle) * r)
            s.p.sprite.rotation = math.deg(angle) - 90
            local size = math.min(0.55, 0.16 + r * 0.0019) * (s.edge and 1.15 or 1)
            s.p.sprite.Scale(size, size)
            local visible = s.edge or s.index % stride == 0
            s.p.sprite.alpha = visible and (hot and 1 or 0.55 + 0.4 * P.ease(age / windup)) or 0
            s.p.SetVar("type", visible and hot and "stream" or false)
            if s.core then
                local scale = size * (s.edge and 1.05 or 1.12)
                s.core.Scale(scale, scale)
                local lag = s.edge and 0 or math.min(13, (r - 18) * 0.16)
                s.core.MoveTo(0, -size * 8 - lag)
                s.core.alpha = visible and s.p.sprite.alpha * (s.edge and 1 or 0.68) or 0
            end
        end
    end
end
