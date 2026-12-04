local damage = require "AsgoreDamage"
local art = "asgore_phase1/attack/forge/"
local cinders = {art .. "volley_cinder0", art .. "volley_cinder1"}

-- Each wave owns its shots. A volley can cross a round boundary while the
-- main pattern clears its scenery, and its lane follows a moving arena.
return function()
    local volley, shots = {}, {}

    function volley.aim(x, y, angle, speed, warning)
        local p = CreateProjectile(cinders[1], x, y, "ArenaClipped")
        p.SetVar("forgeVolley", true)
        p.ppcollision = true
        p.sprite.alpha = 0.6
        local arrow = CreateSprite(art .. "starburst_ray", "ArenaClipped")
        arrow.SetParent(p.sprite)
        arrow.SetAnchor(0.5, 0.5)
        arrow.MoveTo(15, 0)
        -- SetParent preserves world rotation. Turn the shot and its arrow together.
        p.sprite.rotation = angle
        local heading = math.rad(angle)
        shots[#shots + 1] = {p = p, arrow = arrow, age = -warning, x = x, y = y,
                             vx = speed * math.cos(heading), vy = speed * math.sin(heading)}
    end

    function volley.update()
        for i = #shots, 1, -1 do
            local s = shots[i]
            s.age = s.age + Time.dt
            if not s.p.isactive then
                table.remove(shots, i)
            elseif s.age < 0 then
                s.p.MoveTo(s.x, s.y)
            else
                if s.arrow then
                    s.arrow.Remove()
                    s.arrow = nil
                    s.p.sprite.alpha = 1
                    s.p.sprite.SetAnimation(cinders, 0.08)
                    s.p.SetVar("type", "cinder")
                end
                local x, y = s.x + s.age * s.vx, s.y + s.age * s.vy
                s.p.MoveTo(x, y)
                if math.abs(x) > Arena.width / 2 + 12 or math.abs(y) > Arena.height / 2 + 12 then
                    s.p.Remove()
                    table.remove(shots, i)
                end
            end
        end
    end

    function volley.hit(p)
        if not p.GetVar("forgeVolley") then return false end
        if p.GetVar("type") == "cinder" then
            damage("cinder")
            if p.isactive then p.Remove() end
        end
        return true
    end

    function volley.clear()
        for _, s in ipairs(shots) do
            if s.p.isactive then s.p.Remove() end
        end
        shots = {}
    end

    return volley
end
