local P = require "TiredPatterns"
local startPlume = require "FinalForgePlume"
local cyan, orange = {0.25, 1, 1}, {1, 0.65, 0}
local fireFrames = {"firebullet0", "firebullet1"}
local slamWindup, slamFall, cycle = 1.1, 0.32, 2.45
local slamLength, emberSize, flameWidth = 166, 8, 24

-- One weapon throughout: withdraw it, bank it off both rims, then drive it into the floor.
return function(weapon, side, fly, floor, tier)
    local pinnedLength = weapon.sprite.width * weapon.sprite.xscale
    weapon.sprite.Set("asgore_phase1/attack/trident_horizontal")
    weapon.sprite.SetPivot(1, 0.5)
    weapon.sprite.Scale(pinnedLength / weapon.sprite.width, pinnedLength / weapon.sprite.width)
    local w, h = Arena.width / 2, Arena.height / 2
    local raisedY, plantedY = h-18, 3-h
    local points = {{side * w, 0}, {side * w / 2, 3 - h}, {-side * w / 2, h - 3}, {-side * w, 0}}
    local starts, durations = {0.92, 2.13, 3.76}, {0.52, 1.04, 0.52}
    local colors = {cyan, orange, cyan}
    local kinds = {"cyan_sweep", "orange_sweep", "cyan_sweep"}
    local leg, guide, from, lastImpact = 0, nil, nil, 0
    local fans, vents = {}, {}
    local slam, targetX, armed = 0, nil, false

    local function pose()
        return {x = weapon.absx, y = weapon.absy, angle = weapon.sprite.rotation,
                length = weapon.sprite.width * weapon.sprite.xscale}
    end
    local function world(x, y, angle, length)
        return {x = Arena.currentx + x, y = Arena.currenty + h + y, angle = angle, length = length}
    end
    local function scatter(x, y, t)
        local aim = math.atan(Player.y-y, Player.x-x)
        local halfFan = tier <= 2 and 1 or (tier <= 4 and 1.5 or 2)
        for i = -halfFan, halfFan do
            local a = aim + i * .29
            local dx, dy = math.cos(a), math.sin(a)
            local ray = P.bar(x+dx*24, y+dy*24, 38, 1, P.gold)
            ray.sprite.rotation = math.deg(a)
            local p = P.piece(fireFrames[1], x, y)
            p.sprite.SetAnimation(fireFrames, 0.09)
            p.sprite.Scale(0.65, 0.65)
            p.sprite.color = P.gold
            fans[#fans + 1] = {p = p, ray = ray, x = x, y = y, dx = dx, dy = dy, at = t + .60}
        end
    end
    local function updateFans(t)
        for i = #fans, 1, -1 do
            local f = fans[i]
            local travel = math.max(0, t - f.at) * 169
            f.p.MoveTo(f.x + f.dx * travel, f.y + f.dy * travel)
            if travel > 0 and f.ray then
                f.ray.Remove()
                f.ray = nil
                f.p.sprite.color = {1, .84, .59}
                f.p.SetVar("type", "spark")
            end
            if math.abs(f.p.x) > w + 10 or math.abs(f.p.y) > h + 10 then
                if f.ray then f.ray.Remove() end
                f.p.Remove()
                table.remove(fans, i)
            end
        end
    end
    local function bank(t)
        if leg == 0 or (leg < 3 and lastImpact == leg) then
            leg = leg + 1
            weapon.sprite.shader.SetFloat("temper", leg == 2 and -1 or 1)
            local a, b = points[leg], points[leg + 1]
            local dx, dy = b[1] - a[1], b[2] - a[2]
            guide = P.bar((a[1] + b[1])/2, (a[2] + b[2])/2, math.sqrt(dx*dx + dy*dy), 2, colors[leg])
            guide.sprite.rotation = math.deg(math.atan(dy, dx))
            guide.sprite.alpha = 0.72
            from = pose()
            Audio.PlaySound("eyeflash", 0.65)
            Encounter.Call("SetAsgoreFreeHand", "lift")
        end
        local a, b = points[leg], points[leg + 1]
        local heading = math.deg(math.atan(b[2] - a[2], b[1] - a[1]))
        local age = t - starts[leg]
        weapon.sprite.color = colors[leg]
        if age < 0 then
            floor.bank(0, 0, 0, 0)
            local windup = leg == 1 and 0 or starts[leg - 1] + durations[leg - 1]
            fly(from, world(a[1], a[2], heading, 140), P.ease((t - windup) / (starts[leg] - windup)), 0)
        else
            local f = math.min(1, age / durations[leg])
            weapon.MoveTo(a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f)
            weapon.sprite.rotation = heading
            weapon.sprite.Scale(140 / weapon.sprite.width, 140 / weapon.sprite.width)
            floor.bank(weapon.x, weapon.y, math.rad(heading), (leg == 2 and -1 or 1) * (1-P.ease((age-durations[leg])/.24)))
            weapon.SetVar("type", f < 1 and kinds[leg] or false)
            if guide then
                guide.Remove()
                guide = nil
                Encounter.Call("SetAsgoreFreeHand", "reach")
                Audio.PlaySound("spearswing", 0.6)
            end
            if f == 1 and lastImpact < leg then
                lastImpact = leg
                floor.impact(b[1], b[2], 1)
                if leg < 3 then scatter(b[1], b[2], t); Audio.PlaySound("hammerhit", 0.55) end
            end
        end
    end

    local function startSlam()
        slam, armed, from = slam + 1, false, pose()
        targetX = math.max(19 - w, math.min(w - 19, Player.x))
        local impactAt = (slam-1)*cycle + slamWindup + slamFall
        if slam == 1 then
            for side = -1, 1, 2 do
                for i = 0, 2 do
                    local x = targetX + side*(17+i*42)
                    if math.abs(x) < w-6 then
                        local p = P.prong(x, plantedY, emberSize, emberSize, 90-side*(12+i*3))
                        p.sprite.SetPivot(0, .5)
                        p.sprite.alpha = 0
                        vents[#vents+1] = {p=p, at=impactAt+i*.11, reach=56+(i%2)*8}
                    end
                end
            end
        else
            -- The tall plumes fan out at the ceiling, with lower bursts between them.
            for i = 1, 7 do
                local x = (i-4)*w/4
                local side = x < targetX and -1 or 1
                local delay = math.min(.38, math.abs(x-targetX)/525)
                local tall = i%2 == 1
                local crestY = tall and h-5 or plantedY+76
                vents[#vents+1] = {at=impactAt+delay, plume=startPlume(x, plantedY, crestY, side, tall, i)}
            end
        end
        weapon.sprite.color = {1, 0, 0}
        weapon.sprite.shader.SetFloat("temper", 0)
        Encounter.Call("SetAsgoreFreeHand", "rise")
        Audio.PlaySound("Warning", 0.65)
    end

    local function updateVents(elapsed)
        for i = #vents, 1, -1 do
            local vent = vents[i]
            local p, t = vent.p, elapsed-vent.at
            if vent.plume then
                if vent.plume(t) then table.remove(vents, i) end
            elseif t < 0 then
                p.sprite.alpha = .85*P.ease((t+.53)/.30)
            elseif t >= .59 then
                p.Remove()
                table.remove(vents, i)
            else
                if not vent.lit then
                    vent.lit = true
                    p.sprite.SetAnimation(P.prongFrames, .09)
                end
                local fade = 1-P.ease((t-.32)/.27)
                local growth = P.ease(t/.16)*fade
                local length = emberSize + (vent.reach-emberSize)*growth
                local width = emberSize + (flameWidth-emberSize)*growth
                p.sprite.Scale(length/p.sprite.width, width/p.sprite.height)
                p.sprite.alpha = fade
                p.SetVar("type", growth > .22 and "stream" or false)
            end
        end
    end

    return function(t)
        updateFans(t)
        if t < 4.65 then bank(t); return end
        if slam == 0 then floor.bank(0, 0, 0, 0) end
        local elapsed = t - 4.65
        if elapsed >= 2 * cycle then
            updateVents(elapsed)
            floor.strike(0, 0, 0)
            weapon.SetVar("type", false)
            return true
        end
        if slam < 1 + math.floor(elapsed / cycle) then startSlam() end
        local age = elapsed % cycle
        updateVents(elapsed)
        local ceilingHeat = slam == 2 and P.ease(age/.55)*(1-P.ease((age-1.95)/.45)) or 0
        floor.strike(targetX, age < slamWindup+slamFall and .38+.62*P.ease(age/slamWindup) or 0, ceilingHeat)
        if age < slamWindup then
            fly(from, world(targetX, raisedY, 270, slamLength), P.ease(age / 0.68), 16)
        else
            local fall = math.min(1, (age - slamWindup) / slamFall)
            weapon.MoveTo(targetX, raisedY + (plantedY-raisedY)*fall*fall)
            weapon.SetVar("type", age < 1.63 and "trident" or false)
            if fall == 1 and not armed then
                armed = true
                floor.impact(targetX, 2-h, 1)
                Encounter.Call("SetAsgoreFreeHand", "turn")
                Audio.PlaySound("hammerhit", 0.8)
                Misc.ShakeScreen(5, 2, false)
            end
        end
    end
end
