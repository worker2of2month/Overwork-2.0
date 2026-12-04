local damage = require "AsgoreDamage"
local art = "asgore_phase1/attack/forge/"
local cinders = {art .. "volley_cinder0", art .. "volley_cinder1"}
local strikes = "asgore_phase2/strikes/"
local pods = {strikes .. "pod0", strikes .. "pod1", strikes .. "pod2"}
local embers = {strikes .. "ember0", strikes .. "ember1", strikes .. "ember2"}

-- Each wave owns its shots. A volley can cross a round boundary while the
-- main pattern clears its scenery, and its lane follows a moving arena.
return function(warningStyle)
    local volley, shots = {}, {}
    local burner = warningStyle == "burner"

    function volley.aim(x, y, angle, speed, warning)
        local p = CreateProjectile(cinders[1], x, y, "ArenaClipped")
        p.SetVar("forgeVolley", true)
        p.ppcollision = true
        p.sprite.alpha = burner and 0 or 0.6
        p.sprite.rotation = angle
        local mark = CreateSprite(burner and pods[1] or strikes .. "lance", "ArenaClipped")
        mark.SetParent(p.sprite)
        mark.SetAnchor(0.5, 0.5)
        mark.MoveTo(burner and 0 or 16, 0)
        -- Both phase-two sprites point up in their source textures.
        mark.rotation = angle - 90
        if burner then
            mark.SetAnimation(pods, warning / #pods)
            mark.loopmode = "ONESHOT"
            local flame = CreateSprite(embers[1], "ArenaClipped")
            flame.SetParent(mark)
            flame.SetAnchor(0.5, 0.5)
            flame.MoveTo(0, 9)
            flame.SetAnimation(embers, 0.10)
            flame.rotation = angle - 90
        else
            mark.Scale(0.5, 0.5)
        end
        local heading = math.rad(angle)
        shots[#shots + 1] = {p = p, mark = mark, age = -warning, x = x, y = y,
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
                if s.mark then
                    s.mark.Remove()
                    s.mark = nil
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
