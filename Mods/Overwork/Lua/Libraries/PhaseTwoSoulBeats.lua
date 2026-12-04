local M = {}
local art = "asgore_phase2/strikes/"
local colors = {
    cyan = {66, 236, 255}, orange = {255, 157, 55}, purple = {211, 105, 255},
    green = {86, 240, 119}, yellow = {255, 230, 70}
}
local keys = {"Right", "Up", "Left", "Down"}
local axis = {{1, 0}, {0, 1}, {-1, 0}, {0, -1}}
local function held(key) return (Input[key] or 0) > 0 end
local function clamp(n, low, high) return math.max(low, math.min(high, n)) end
local function linear(o, t) o.p.MoveTo(o.x + o.vx * t, o.y + o.vy * t) end

function M.new(a)
    local self = {}
    local pieces, pods = {}, {}
    local color, oldTint, facing, guard, rail, railCount, railSpacing, lastSwitch, shotTimer, blessing
    local dash

    local function piece(image, x, y, delay, life, move, danger)
        local o = a.place(image, x, y, delay, life, move, danger)
        pieces[#pieces + 1] = o
        return o
    end
    local function heart(id, x, y, life, move)
        local o = piece("ut-heart", x, y, 0, life, move)
        o.p.sprite.color32 = colors[id]
        o.p.sprite.Scale(0.65, 0.65)
        o.memory = true
        return o
    end
    local function bar(x, y, w, h, id, life)
        local o = piece("px", x, y, 0, life)
        o.p.sprite.Scale(w, h)
        o.p.sprite.color32 = colors[id]
        return o
    end
    local function clear()
        if not color then return end
        if color == "green" or color == "purple" or dash then Player.SetControlOverride(false) end
        dash = nil
        for _, o in ipairs(pieces) do
            if o.p.isactive then o.p.Remove() end
        end
        pieces, pods = {}, {}
        Player.sprite.color = oldTint
        color, guard, blessing = nil, nil, nil
        Encounter.Call("PhaseTwoSoulCue", "clear")
    end
    self.cleanup = clear

    local function begin(id)
        clear()
        oldTint, color = Player.sprite.color, id
        Player.sprite.color32 = colors[id]
        if id=="orange" then
            dash = {left=0, cooldown=0, held=held("Confirm"), active=false}
        end
        Encounter.Call("PhaseTwoSoulCue", id)
        Audio.PlaySound("blink", 0.35)
    end

    local function orangeWalls(direction, vertical)
        -- With no arrow held, the dash goes into the advancing wall.
        dash.defaultX, dash.defaultY = vertical and 0 or -direction, vertical and -direction or 0
        local half, span = vertical and 72 or 138, vertical and 138 or 72
        local start = -direction * (half - 3)
        local flight = vertical and 1.35 or 1.68
        local lead = 0.94
        local velocity = direction * (2 * half + 13) / flight
        local count = 2
        for i = 1, count do
            local x, y = vertical and 0 or start, vertical and start or 0
            local wall = piece("px", x, y, lead, flight, linear, "fire")
            wall.p.sprite.Scale(vertical and 276 or 4, vertical and 4 or 144)
            wall.p.sprite.color32 = colors.orange
            wall.p.SetVar("soulRule", "orange")
            wall.vx, wall.vy = vertical and 0 or velocity, vertical and velocity or 0
            for at = -span + 4, span, 12 do
                local ember = piece(art .. "ember0", vertical and at or x, vertical and y or at, lead, flight, linear)
                ember.p.sprite.SetAnimation({art .. "ember0", art .. "ember1", art .. "ember2"}, 0.11)
                ember.p.sprite.Scale(0.78, 0.78)
                ember.p.sprite.color32 = colors.orange
                ember.vx, ember.vy = wall.vx, wall.vy
            end
            Audio.PlaySound("Warning_2", 0.28)
            a.wait(i == count and lead + flight + 0.14 or 1.38)
        end
    end

    local function fireCircle(introductory)
        local lead = introductory and 1.25 or 0.90
        local flight, radius, count = 1.14, 46, 28
        local cx, cy = Player.x, Player.y
        -- Follow the heart during the warning. When the flames ignite the
        -- centre locks in place; a full dash can cross even the initial rim.
        local function track(o)
            cx, cy = Player.x, Player.y
            o.p.MoveTo(cx + radius * o.dx, cy + radius * o.dy)
        end
        local function contract(o, t)
            local r = math.max(0, radius * (1 - t / flight))
            o.p.MoveTo(cx + r * o.dx, cy + r * o.dy)
        end
        for i=1,count do
            local angle = 2 * math.pi * i / count
            local dx, dy = math.cos(angle), math.sin(angle)
            local flame = piece(art.."ember0", cx+radius*dx, cy+radius*dy, lead, flight, contract, "fire")
            flame.dx, flame.dy, flame.previewMotion = dx, dy, track
            flame.p.sprite.SetAnimation({art.."ember0",art.."ember1",art.."ember2"},0.13)
            flame.p.sprite.rotation = math.deg(angle)-90
            flame.p.sprite.color32 = colors.orange
            flame.p.SetVar("soulRule","orange")
        end
        Audio.PlaySound("Warning_2",0.30)
        a.wait(lead)
        dash.defaultX, dash.defaultY = Player.x>0 and -1 or 1, 0
        Audio.PlaySound("blink",0.30)
        a.wait(flight+0.22)
    end

    local function sweep(id, direction, vertical)
        if id == "orange" then orangeWalls(direction, vertical); return end
        local half = vertical and 72 or 138
        local start = -direction * (half - 4)
        local x, y = vertical and 0 or start, vertical and start or 0
        local lead, flight = 0.80, 1.48
        local beam = piece("px", x, y, lead, flight, linear, "root")
        beam.p.sprite.Scale(vertical and 276 or 6, vertical and 6 or 144)
        beam.p.sprite.color32 = colors[id]
        beam.p.SetVar("soulRule", id)
        local speed = -2 * start / flight
        beam.vx, beam.vy = vertical and 0 or speed, vertical and speed or 0
        -- The thorns travel with the cyan beam. Find the opening first, then
        -- hold still while the strip of light passes through it.
        local span = vertical and 138 or 72
        local side = vertical and Player.x or Player.y
        local gap = clamp(side + (side>0 and -1 or 1)*46, -span+36, span-36)
        for at=-span+3,span,8 do
            if math.abs(at-gap)>23 then
                local thorn=piece(art.."briar2",vertical and at or x,vertical and y or at,lead,flight,linear,"root")
                thorn.p.sprite.rotation=vertical and (direction>0 and 0 or 180) or (direction>0 and 270 or 90)
                thorn.vx,thorn.vy=beam.vx,beam.vy
            end
        end
        a.wait(lead + flight + 0.10)
    end

    local function threadGate(dir, safe, lead)
        local speed = dir * 167
        for lane = 1, railCount do
            if lane ~= safe then
                local y = -54 + (lane-1)*railSpacing
                for j = -1, 1, 2 do
                    local node = piece(art .. "briar2", -dir * 134, y + j * 5, lead, 1.65, linear, "root")
                    node.vx, node.vy = speed, 0
                    node.p.sprite.rotation = dir > 0 and 270 or 90
                    node.p.ppcollision = true
                end
            end
        end
        Audio.PlaySound("Warning", 0.28)
    end
    local function threads(dir, secondLap, count)
        begin("purple")
        Player.SetControlOverride(true)
        railCount,railSpacing=count,108/(count-1)
        rail = clamp(1+math.floor((Player.y+54)/railSpacing+0.5),1,count)
        lastSwitch = 0
        for lane = 1,count do
            local thread = bar(0, -54+(lane-1)*railSpacing, 276, 1, "purple", math.huge)
            thread.memory = true
            thread.p.sprite.color32 = {108, 48, 134}
        end
        local first = rail == count and rail-1 or rail == 1 and 2 or rail+dir
        threadGate(dir, first, 0.90)
        a.wait(1.35)
        local second = first<=count/2 and first+2 or first-2
        threadGate(dir, second, 0.80)
        if secondLap then
            a.wait(1.28)
            threadGate(dir, second <= count/2 and count or 1, 0.90)
        end
        a.wait(2.58)
    end

    local function positionGuard()
        local dx, dy = axis[facing][1], axis[facing][2]
        guard.p.MoveTo(Player.x + 15 * dx, Player.y + 15 * dy)
        guard.p.sprite.Scale(dx == 0 and 24 or 4, dy == 0 and 24 or 4)
    end
    local function guardStrike(side, king, extraWarning)
        local dx, dy = axis[side][1], axis[side][2]
        local x, y = Player.x, Player.y
        -- Leave enough room to see the incoming projectile near an edge.
        if (dx ~= 0 and 138 - x * dx < 40) or (dy ~= 0 and 72 - y * dy < 32) then
            side = (side + 1) % 4 + 1
            dx, dy = axis[side][1], axis[side][2]
        end
        local distance = dx ~= 0 and (145 - x * dx) or (79 - y * dy)
        local arrival = 0.72
        local sx, sy = x + dx * distance, y + dy * distance
        a.cue(king and "king" or "flower", 1.4)
        local o = piece(art .. (king and "lance" or "seed0"), sx, sy, 0.70 + extraWarning, arrival + 0.25,
            function(b, t)
                linear(b, t)
                local ahead = distance * (1 - t / arrival)
                if ahead < 25 and ahead > 0 and facing == side then
                    b.p.Remove()
                    Audio.PlaySound("dang", 0.27)
                end
            end, king and "trident" or "root")
        o.vx, o.vy = -dx * distance / arrival, -dy * distance / arrival
        o.p.ppcollision = true
        if king then o.p.sprite.rotation = ({90, 180, 270, 0})[side] end
        o.p.SetVar("shieldSide", side)
    end
    local function shield(kingFirst, secondLap)
        begin("green")
        Player.SetControlOverride(true)
        facing = 2
        guard = bar(Player.x, Player.y, 24, 4, "green", math.huge)
        guard.memory = true
        positionGuard()
        local order = kingFirst and {1, 2, 3, 4} or {3, 4, 1, 2}
        local total = secondLap and 4 or 3
        for i = 1, total do
            local king = (i % 2 == 1) == kingFirst
            local extraWarning = king and a.extraSpearWarning or 0
            guardStrike(order[secondLap and (i % 4 + 1) or i], king, extraWarning)
            a.wait((i == total and 1.70 or 1.32) + extraWarning)
        end
    end

    local function awardShield(x, y)
        if blessing and blessing.p.isactive then blessing.p.Remove() end
        blessing = heart("green", x, y, math.huge, function(o, t)
            local u = math.min(1, t / 0.38)
            o.p.MoveTo(o.x + (Player.x - o.x - 12) * u, o.y + (Player.y - o.y + 10) * u)
        end)
        Audio.PlaySound("dang", 0.35)
    end
    local function podFan(x, y)
        local heading = math.atan(Player.y - y, Player.x - x)
        for i = -2, 2 do
            local angle = heading + i * 0.32
            local s = piece(art .. "seed0", x, y, 0, 1.85, linear, "root")
            s.vx, s.vy = 149 * math.cos(angle), 149 * math.sin(angle)
            s.p.ppcollision = true
        end
        Audio.PlaySound("toss", 0.36)
    end
    local function captiveBud(dir)
        local stop = clamp(Player.x + dir * 40, -105, 105)
        local x, y = stop + dir * 25, 61
        local drag, fuse = 0.38, 1.35
        local bud = piece(art .. "pod0", x, y, 0, drag + fuse, function(o, t)
            o.p.MoveTo(stop + (x - stop) * math.max(0, 1 - t / drag), y)
            if t >= drag and not o.bound then
                o.bound = true
                o.p.sprite.color32 = colors.purple
            end
        end)
        bud.p.sprite.SetAnimation({art .. "pod0", art .. "pod1", art .. "pod2"}, (drag + fuse) / 3)
        bud.p.sprite.loopmode = "ONESHOT"
        bud.expire = function() podFan(stop, y) end
        pods[#pods + 1] = bud
        Audio.PlaySound("Warning", 0.28)
    end
    local function shoot()
        local x, y = Player.x, Player.y + 5
        local shot = piece("px", x, y, 0, 0.68, function(o, t)
            local height = y + t * 252
            o.p.MoveTo(x, height)
            for _, pod in ipairs(pods) do
                if pod.p.isactive and math.abs(pod.p.x - x) <= 10
                   and o.previousY <= pod.p.y + 10 and height >= pod.p.y - 10 then
                    local bx, by = pod.p.x, pod.p.y
                    pod.expire = nil
                    pod.p.Remove()
                    o.p.Remove()
                    awardShield(bx, by)
                    return
                end
            end
            o.previousY = height
        end)
        shot.previousY = y
        shot.p.sprite.Scale(3, 8)
        shot.p.sprite.color32 = colors.yellow
        Audio.PlaySound("toss", 0.17)
    end
    local function shooting(dir, secondLap)
        begin("yellow")
        shotTimer = 0
        local total = secondLap and 3 or 2
        for i = 1, total do
            a.cue("flower", 1.75)
            captiveBud(dir)
            dir = -dir
            a.wait(i == total and 2.98 or 1.40)
        end
    end

    function self.play(soul, kingFirst, secondLap, introductory, pattern)
        local dir = kingFirst and 1 or -1
        if secondLap then dir = -dir end
        if soul == "bravery" then
            begin("orange")
            dash.defaultX, dash.defaultY = Player.x>0 and -1 or 1, 0
            for i=1,(introductory and 1 or secondLap and 3 or 2) do fireCircle(introductory) end
        elseif soul == "patience" or soul == "relay" then
            local id = "cyan"
            if soul == "relay" and secondLap then id = "orange" end
            begin(id)
            sweep(id, dir, secondLap)
            if soul == "relay" then
                id = id == "cyan" and "orange" or "cyan"
                -- Both hearts stay visible while the old beam crosses to its new owner.
                local x, y = -dir * 40, 42
                local tx, ty = dir * 40, 42
                heart(color, x, y, 0.54)
                heart(id, tx, ty, 0.54)
                local from, to = colors[color], colors[id]
                local spark = piece("px", x, y, 0, 0.54, function(o, t)
                    local u = math.min(1, t / 0.50)
                    o.p.MoveTo(x + (tx - x) * u, y + (ty - y) * u)
                    o.p.sprite.color32 = {from[1] + (to[1] - from[1]) * u,
                                          from[2] + (to[2] - from[2]) * u,
                                          from[3] + (to[3] - from[3]) * u}
                end)
                spark.p.sprite.Scale(5, 5)
                spark.p.sprite.rotation = 45
                a.wait(0.54)
                begin(id)
            end
            sweep(id, -dir, not secondLap)
        elseif soul == "perseverance" then threads(dir, secondLap, (pattern=="weave" or pattern=="switchback") and 5 or 4)
        elseif soul == "kindness" then shield(kingFirst, secondLap)
        elseif soul == "justice" then shooting(dir, secondLap)
        else error("unknown phase two SOUL: " .. tostring(soul)) end
        clear()
    end

    local function updateDash(dt)
        local dx = (held("Right") and 1 or 0) - (held("Left") and 1 or 0)
        local dy = (held("Up") and 1 or 0) - (held("Down") and 1 or 0)
        local length = math.sqrt(dx * dx + dy * dy)
        if length == 0 then dx, dy = dash.defaultX, dash.defaultY
        else dx, dy = dx / length, dy / length end
        local pressed = held("Confirm")
        dash.cooldown = math.max(0, dash.cooldown - dt)
        if pressed and not dash.held and dash.cooldown == 0 then
            dash.dx, dash.dy = dx, dy
            dash.left, dash.cooldown, dash.trail = 0.20, 0.60, 0
            Player.SetControlOverride(true)
            Audio.PlaySound("toss", 0.32)
        end
        dash.held = pressed
        dash.active = dash.left > 0
        if dash.active then
            dx, dy = dash.dx, dash.dy
            local step = math.min(dt, dash.left)
            dash.trail = dash.trail - step
            if dash.trail <= 0 then
                local spark = piece("asgore_phase2/spark", Player.x, Player.y, 0, 0.11)
                spark.p.sprite.color32 = colors.orange
                spark.p.sprite.Scale(0.5, 0.5)
                dash.trail = 0.055
            end
            Player.MoveTo(clamp(Player.x + dx * 280 * step, -129, 129),
                          clamp(Player.y + dy * 280 * step, -63, 63), true)
            dash.left = dash.left - step
            if dash.left == 0 then Player.SetControlOverride(false) end
        end
    end

    function self.update(dt)
        if dash then
            updateDash(dt)
        elseif color == "green" then
            for i, key in ipairs(keys) do
                if held(key) then facing = i; break end
            end
            positionGuard()
        elseif color == "purple" then
            local change = (held("Up") and 1 or 0) - (held("Down") and 1 or 0)
            if change ~= 0 and change ~= lastSwitch then rail = clamp(rail + change, 1, railCount) end
            lastSwitch = change
            local horizontal = (held("Right") and 1 or 0) - (held("Left") and 1 or 0)
            local dy = clamp(-54 + (rail-1)*railSpacing - Player.y, -dt*240, dt*240)
            Player.MoveTo(clamp(Player.x + horizontal * Player.speed * dt, -129, 129), Player.y + dy, true)
        elseif color == "yellow" then
            shotTimer = math.max(0, shotTimer - dt)
            if held("Confirm") and shotTimer == 0 then shoot(); shotTimer = 0.20 end
        end
    end
    function self.protects(p)
        local rule = p.GetVar("soulRule")
        if rule == "cyan" then return not Player.isMoving end
        if rule == "orange" then return dash and dash.active end
        if color == "green" and p.GetVar("shieldSide") == facing then return true end
        if color == "yellow" and blessing and blessing.p.isactive then
            blessing.p.Remove()
            blessing = nil
            p.Remove()
            Audio.PlaySound("dang", 0.34)
            return true
        end
        return false
    end
    return self
end

return M
