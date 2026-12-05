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
    local quiet = Encounter and (Encounter.campaignDifficulty or 3) >= 3

    function volley.aim(x, y, angle, speed, warning)
        local mark, ray
        local heading = math.rad(angle)
        if quiet then
            -- Cinders fired from one spot overlap, so each gets a faint ray stub,
            -- as the starburst does: a fan reads as a fan. Created first, under the cinder.
            ray = CreateProjectile("px", x + 17 * math.cos(heading), y + 17 * math.sin(heading), "ArenaClipped")
            ray.SetVar("forgeVolley", true)
            ray.sprite.Scale(18, 1)
            ray.sprite.rotation = angle
            ray.sprite.color = {1, 0.82, 0.40}
            ray.sprite.alpha = 0.45
        end
        local p = CreateProjectile(cinders[1], x, y, "ArenaClipped")
        p.SetVar("forgeVolley", true)
        p.ppcollision = true
        p.sprite.rotation = angle
        if quiet then
            -- A dim cinder instead of a bare "!": it also faces the way the shot will fly.
            p.sprite.SetAnimation(cinders, 0.08)
            p.sprite.color = {1, 0.76, 0.26}
            p.sprite.alpha = 0.38
        elseif burner then
            p.sprite.alpha = 0
            mark = CreateSprite(pods[1], "ArenaClipped")
            mark.SetParent(p.sprite)
            mark.SetAnchor(0.5, 0.5)
            mark.MoveTo(0, 0)
            mark.rotation = angle - 90
            mark.SetAnimation(pods, warning / #pods)
            mark.loopmode = "ONESHOT"
            local flame = CreateSprite(embers[1], "ArenaClipped")
            flame.SetParent(mark)
            flame.SetAnchor(0.5, 0.5)
            flame.MoveTo(0, 9)
            flame.SetAnimation(embers, 0.10)
            flame.rotation = angle - 90
        else
            -- The bright head of the cinder faces along its flight path.
            p.sprite.SetAnimation(cinders, 0.08)
            p.sprite.alpha = 0.6
        end
        shots[#shots + 1] = {p = p, mark = mark, ray = ray, age = -warning, warning = warning, x = x, y = y,
                             vx = speed * math.cos(heading), vy = speed * math.sin(heading), angle = angle}
    end

    function volley.update()
        for i = #shots, 1, -1 do
            local s = shots[i]
            s.age = s.age + Time.dt
            if not s.p.isactive then
                if s.ray and s.ray.isactive then s.ray.Remove() end
                table.remove(shots, i)
            elseif s.age < 0 then
                s.p.MoveTo(s.x, s.y)
                if quiet then
                    -- A dim flicker, so a waiting cinder never reads as one already in flight.
                    s.p.sprite.alpha = 0.30 + 0.16 * math.abs(math.sin(s.age * 14))
                elseif not burner then
                    s.p.sprite.alpha = 1 + 0.4 * s.age / s.warning
                end
            else
                if not s.launched then
                    if s.mark then s.mark.Remove() end
                    if s.ray and s.ray.isactive then s.ray.Remove() end
                    if s.mark or quiet then
                        s.p.sprite.SetAnimation(cinders, 0.08)
                        s.p.sprite.Scale(1, 1)
                        s.p.sprite.rotation = s.angle
                        s.p.sprite.color = {1, 1, 1}
                    end
                    s.p.sprite.alpha = 1
                    s.p.SetVar("type", "cinder")
                    s.launched = true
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
            if s.ray and s.ray.isactive then s.ray.Remove() end
        end
        shots = {}
    end

    return volley
end
