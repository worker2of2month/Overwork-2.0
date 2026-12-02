local P = require "TiredPatterns"
local blue = require "bluesoul"
local warning = require "FireWarning"
local cyan, orange = {0.25, 1, 1}, {1, 0.65, 0}
local fireFrames = {"firebullet0", "firebullet1"}
local brandFrames = {P.art .. "prong_glow0", P.art .. "prong_glow1"}
local slamWindup, slamFall = 1.1, 0.32

-- One weapon throughout: withdraw it, bank it off both rims, then drive it into the floor.
return function(weapon, side, fly, floor)
    local pinnedLength = weapon.sprite.width * weapon.sprite.xscale
    weapon.sprite.Set("asgore_phase1/attack/trident_horizontal")
    weapon.sprite.SetPivot(1, 0.5)
    weapon.sprite.Scale(pinnedLength / weapon.sprite.width, pinnedLength / weapon.sprite.width)
    local w, h = Arena.width / 2, Arena.height / 2
    local points = {{side * w, 0}, {side * w / 2, 3 - h}, {-side * w / 2, h - 3}, {-side * w, 0}}
    local starts, durations = {0.92, 2.13, 3.76}, {0.52, 1.04, 0.52}
    local colors = {cyan, orange, cyan}
    local kinds = {"cyan_sweep", "orange_sweep", "cyan_sweep"}
    local leg, guide, from, lastImpact = 0, nil, nil, 0
    local fans, teeth = {}, {}
    local effects, slam, mark, targetX, armed = nil, 0, nil, nil, false
    local floorWave, floorDirection

    local function pose()
        return {x = weapon.absx, y = weapon.absy, angle = weapon.sprite.rotation,
                length = weapon.sprite.width * weapon.sprite.xscale}
    end
    local function world(x, y, angle, length)
        return {x = Arena.currentx + x, y = Arena.currenty + h + y, angle = angle, length = length}
    end
    local function scatter(x, y, t)
        local aim = math.atan(Player.y-y, Player.x-x)
        for i = -2, 2 do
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

    local function clearStamp()
        if mark then mark.Remove(); mark = nil end
        for _, p in ipairs(teeth) do p.Remove() end
        teeth = {}
    end
    local function warnProng(x, y, length, direction)
        local p = P.piece(P.art .. "prong_warning", x, y)
        p.sprite.rotation = direction < 0 and 180 or 0
        p.sprite.Scale(length / p.sprite.width, 0.8)
        p.ppcollision = true
        return p
    end
    local function startSlam()
        clearStamp()
        slam, armed, from = slam + 1, false, pose()
        targetX = math.max(19 - w, math.min(w - 19, Player.x))
        mark = warning(targetX, 0, 32, 2*h, 0.45, P.gold)
        local edge = targetX < 0 and -1 or 1
        for i = 0, 2 do
            local reach = 128 - i * 12
            teeth[#teeth + 1] = warnProng(edge * (w - reach / 2), 5 - h + i * 10, reach, -edge)
        end
        if slam == 2 then
            floorDirection = -edge
            local farRim = floorDirection * w
            floorWave = warnProng((targetX + farRim) / 2, 7 - h, math.abs(farRim - targetX), floorDirection)
        end
        weapon.sprite.color = {1, 0, 0}
        weapon.sprite.shader.SetFloat("temper", 0)
        Encounter.Call("SetAsgoreFreeHand", "rise")
        Audio.PlaySound("Warning", 0.65)
    end

    return function(t)
        updateFans(t)
        if t < 4.65 then bank(t); return end
        if not effects then
            floor.bank(0, 0, 0, 0)
            local color, rotation = Player.sprite.color, Player.sprite.rotation
            effects = require "TridentEffects"
            effects.restorePlayer = function()
                Player.sprite.color, Player.sprite.rotation = color, rotation
                Player.SetControlOverride(false)
            end
            blue.SetJump(0)
            blue.speed = 2.4
            blue.Initialize()
            blue.Dir("down")
        end
        local elapsed = t - 4.65
        local cycle = 2.45
        if elapsed >= 2 * cycle then
            clearStamp()
            if floorWave then floorWave.Remove() end
            weapon.SetVar("type", false)
            effects.clear()
            return true
        end
        blue.Update()
        if slam < 1 + math.floor(elapsed / cycle) then startSlam() end
        local age = elapsed % cycle
        if age < slamWindup then
            fly(from, world(targetX, h + 16, 270, 125), P.ease(age / 0.68), 16)
        else
            local fall = math.min(1, (age - slamWindup) / slamFall)
            weapon.MoveTo(targetX, h + 16 - (2*h + 13) * fall * fall)
            weapon.SetVar("type", age < 1.63 and "trident" or false)
            if fall == 1 and not armed then
                armed = true
                floor.impact(targetX, 2-h, 1)
                Encounter.Call("SetAsgoreFreeHand", "turn")
                mark.Remove()
                mark = nil
                for _, p in ipairs(teeth) do
                    p.sprite.SetAnimation(brandFrames, 0.08)
                    p.SetVar("type", "stream")
                end
                if floorWave then
                    floorWave.sprite.SetAnimation(brandFrames, .08)
                    floorWave.sprite.Scale(28 / floorWave.sprite.width, 1.35)
                    floorWave.sprite.color = {1, .77, .39}
                    floorWave.SetVar("type", "stream")
                end
                Audio.PlaySound("hammerhit", 0.8)
                Misc.ShakeScreen(5, 2, false)
            end
            if armed and floorWave then
                floorWave.x = targetX + floorDirection * (age - slamWindup - slamFall) * 310
                if floorDirection * floorWave.x > w + 14 then
                    floorWave.Remove()
                    floorWave = nil
                end
            end
            if armed and age > 1.92 then clearStamp() end
        end
    end
end
