-- Input-only routes for Asgore's trident attacks. Each call observes the live
-- wave and writes the next set of directional keys.
local routes = {}
local function aim(x, y)
    rawset(Input, "Left", x and Player.x > x + 1 and 2 or 0)
    rawset(Input, "Right", x and Player.x < x - 1 and 2 or 0)
    rawset(Input, "Up", y and Player.y < y - 1 and 2 or 0)
    rawset(Input, "Down", y and Player.y > y + 1 and 2 or 0)
end

local function nearest(shots, stride, y)
    local idx, distance = nil, math.huge
    for i = 1, #shots, stride do
        local d = math.abs(shots[i].y - y)
        if d < distance then idx, distance = i, d end
    end
    return idx, distance
end

function routes.trident(tier, wave)
    local warning, rainLane, y = nil, nil, 0
    -- On the faster throws keep a margin from the rim so the next aim
    -- does not shift thirty pixels back toward the middle of the arena.
    local height = tier >= 4 and 36 or 43
    return function()
        if wave.warning and wave.warning.isactive and wave.warning ~= warning then
            warning = wave.warning
            y = warning.absy - (Player.absy - Player.y) > 0 and -height or height
        end
        local walls = wave.FireWall
        local row, wallDistance = nearest(walls, 2, Player.y + 3)
        local x = row and (walls[row].x + walls[row+1].x) / 2 or 0
        if wave.attack_number == 6 then
            y = 0
            local rain = wave.fireballs
            if tier >= 4 and not rainLane and #rain >= 6 then
                local mid = (rain[3].absx + rain[4].absx)/2
                local rim = Player.absx < mid and 1 or 5
                rainLane = (2*mid + rain[rim].absx + rain[rim+1].absx)/4
            end
            local first, rainDistance = nearest(rain, 1, Player.y + 7)
            if wallDistance > 20 or rainDistance < 20 then
                if rainLane then x = rainLane - Arena.currentx
                elseif first then x = (rain[first].x + rain[first+1].x)/2 end
            end
        end
        aim(x, y)
    end
end

function routes.tridentshadow(tier, wave)
    local last, vertical, y = -10, -1, -52
    local spawn = wave.CreateProjectile
    wave.CreateProjectile = function(image, x, height, ...)
        if image == "hitbox_fire" then
            if Time.wave - last > 1.2 then vertical = -vertical end
            last, y = Time.wave, height + 22*vertical
        end
        return spawn(image, x, height, ...)
    end
    return function()
        local left, right = wave.ShadowBounds(Player.y)
        aim(left and (left + right) / 2, y)
    end
end

local function bladeColor(blade)
    if not blade or not blade.isactive then return end
    local c = blade.sprite and blade.sprite.color32 or blade.color32
    if c[1] > 220 and c[2] < 40 then return "red" end
    if c[1] > 220 and c[2] < 210 then return "orange" end
    if c[2] > 220 and c[1] < 130 then return "cyan" end
end

function routes.tridentswing(tier, wave)
    return function()
        local color, center
        if wave.blinkstage == 4 then
            color, center = bladeColor(wave.trident), 0
        elseif wave.blinkstage == 5 then
            local left, right = bladeColor(wave.trident_left), bladeColor(wave.trident_right)
            if left and right then
                center = left == "red" and 42 or (right == "red" and -42 or (Player.x < 0 and -42 or 42))
                color = center < 0 and left or right
            end
        end
        if center and math.abs(Player.x-center)>8 and wave.blinkstage==5 and wave.BlinkTimer < wave.TimeBetweenBlinks+43 then
            aim(center)
        elseif color == "orange" then
            aim(Player.x < center and center + 4 or center - 4)
        else aim() end
    end
end

-- The tracking practice can start on different animation frames during a
-- practice ladder. Plan from the visible eye and fireballs at each decision.
local trackingProfiles = {
    {walk = 3.5, track = 1.7, recovery = 100},
    {walk = 4, track = 2.2, recovery = 78},
    {walk = 5, track = 3.0, recovery = 50},
    {walk = 5, track = 3.1, recovery = 47},
    {walk = 5, track = 3.2, recovery = 43}
}
local stepFrames, horizon, retained = 4, 36, 41

local function forecastFire(balls, fireSpeed, walkSpeed)
    local future = {}
    for frame = 1, horizon do future[frame] = {} end
    for i = #balls, 1, -1 do
        local ball = balls[i]
        if not ball.shot.isactive then
            table.remove(balls, i)
        elseif math.abs(ball.shot.x - Player.x) < (walkSpeed + fireSpeed) * horizon + 18 then
            for frame = 1, horizon do
                local positions = future[frame]
                positions[#positions + 1] = ball.shot.x + frame * ball.direction * fireSpeed
                positions[#positions + 1] = ball.shot.y
            end
        end
    end
    return future
end

local function blueStep(y, velocity, up, released)
    -- The blue heart accelerates downwards by 0.2 per frame. Releasing Up
    -- cuts a rising jump. Its centre rests eight pixels inside the border.
    if y <= -26.998 then velocity = up and 5 or 0
    elseif released and velocity >= 0.2 then velocity = 0.11 end
    y = math.max(-27, math.min(27, y + velocity - 0.09))
    return y, y <= -26.998 and 0 or velocity - 0.20
end

local function fireCost(positions, x, y, t)
    local cost = 0
    for k = 1, #positions, 2 do
        local clearance = math.max(math.abs(x - positions[k]), math.abs(y - positions[k + 1])) - 12
        if clearance < 0.7 then cost = cost + 10000 - t * 10
        elseif clearance < 4 then cost = cost + (4 - clearance) * 0.35 end
    end
    return cost
end

local function chooseBlueInput(state, previousUp, velocity, future, speed)
    local paths = {{x=Player.x, y=Player.y, v=velocity, up=previousUp, cost=0}}
    for first = 1, horizon, stepFrames do
        local best = {}
        for _, path in ipairs(paths) do
            for direction = -1, 1 do
                for jump = 0, 1 do
                    local up = jump == 1
                    local x, y, v, cost = path.x, path.y, path.v, path.cost
                    for t = first, first + stepFrames - 1 do
                        x = math.max(-232, math.min(232, x + direction * speed))
                        y, v = blueStep(y, v, up, t == first and path.up and not up)
                        cost = cost + fireCost(future[t], x, y, t)
                        local frame = state.frame + t
                        if frame >= state.strike and frame <= state.release then
                            local clearance = math.abs(state.spearX - x) - 46
                            if clearance < 0 then cost = cost + 10000 - t * 10
                            elseif clearance < 5 then cost = cost + 3 end
                        end
                        cost = cost + 0.015 * math.abs(x - state.goal) + 0.06 * math.abs(direction) + 0.007 * math.abs(y)
                    end
                    -- Keep the best arrival in each small position/velocity bin.
                    local bin = math.floor(x / 4 + 0.5) * 100000 + math.floor((y + 30) / 3) * 1000
                                + math.floor((v + 10) * 1.5) * 2 + jump
                    if not best[bin] or best[bin].cost > cost then
                        best[bin] = {x=x, y=y, v=v, up=up, cost=cost,
                            direction=first == 1 and direction or path.direction,
                            jump=first == 1 and jump or path.jump}
                    end
                end
            end
        end
        paths = {}
        for _, candidate in pairs(best) do paths[#paths + 1] = candidate end
        table.sort(paths, function(a, b) return a.cost < b.cost end)
        for i = #paths, retained + 1, -1 do paths[i] = nil end
    end
    return paths[1].direction, paths[1].jump == 1
end

function routes.tridentswing_2(tier, wave, side)
    local profile = trackingProfiles[tier]
    local flashPeriod = math.max(0.03, 0.15 - 0.04 * profile.track)
    local state = {frame=0, spearX=0, strike=math.huge, release=0, goal=0}
    local balls, previousEye, lastY = {}, nil, nil
    local nextDecision, direction, up, held = 0, 0, false, false
    local spawn = wave.CreateProjectile
    wave.CreateProjectile = function(image, x, y, ...)
        local p = spawn(image, x, y, ...)
        if image == "hitbox_fire" then balls[#balls + 1] = {shot=p, direction=y < 0 and 1 or -1} end
        return p
    end
    return function()
        state.frame = state.frame + 1
        local eye = wave.eyeflash
        if eye and eye.isactive and eye ~= previousEye then
            state.spearX = eye.absx - 13 - Arena.currentx
            state.strike = state.frame + math.floor(flashPeriod * 8 * 60) + 4
            state.release = state.strike + profile.recovery + 7
            local evade = previousEye and (state.spearX > 0 and -1 or 1) or (side or 1)
            state.goal = state.spearX + evade * 66
            previousEye, nextDecision = eye, state.frame
        end
        if Player.sprite.color32[1] > 0 then
            aim(state.goal, 0)
            lastY = Player.y
            return
        end
        local velocity = Player.y <= -26.99 and 0 or (lastY and Player.y - lastY or 0) - 0.09
        lastY = Player.y
        if state.frame >= nextDecision then
            local future = forecastFire(balls, wave.fireballsSpeed, profile.walk)
            direction, up = chooseBlueInput(state, held, velocity, future, profile.walk)
            nextDecision = state.frame + stepFrames
        end
        rawset(Input, "Left", direction < 0 and 2 or 0)
        rawset(Input, "Right", direction > 0 and 2 or 0)
        rawset(Input, "Up", up and (held and 2 or 1) or (held and -1 or 0))
        held = up
    end
end

local commonCues = {
    {0, 20, 0}, {1.7, -68, -44}, {8.15, -68, 46}, {10, -70, 52}, {11.7, -22, 38},
    {13.05, -100, -44}, {14.9, -38, -57}, {17.3, -102, -15}, {18.25, -105, 46},
    {19.65, -40, 46}, {23.95, -90, -44}, {24.1, -28, 0}, {26.1, -80, -45},
    {27.22, -137, -12}, {28.52, -137, -49}, {29.65, -68, -32}, {32.66, -68, -15},
    {33.15, -68, -59}, {35.05, -100, -59}, {36.1, -68, 15}, {40, -89, 39},
    {41.35, -125, -15}, {43.66, -12, -55}, {46.94, 60, -69}, {49.1, -81, -42}
}
-- The different fire fans leave different crossings on each difficulty.
local crossings = {
    [1] = {
        {8.65, -110, 46}, {20.7, -90, 23}, {42.35, -47, -58}, {44.75, -66, -24}, {46, -3, 77}
    },
    [3] = {
        {8.85, -125, 31}, {18.34, -135, 46}, {20.9, -141, 23}, {23.47, -35, 77},
        {42.35, -47, -58}, {44.75, -66, -24}, {46.2, -77, 48}
    },
    [5] = {
        {8.65, -110, 46}, {20.7, -90, 23}, {22.38, -120, 23}, {42.09, -141, 30},
        {42.55, 16, -58}, {44.75, 30, -24}, {45.8, 30, 77}
    },
}
function routes.final(tier, wave, side, stopAt)
    local cues = {table.unpack(commonCues)}
    local group = tier <= 2 and 1 or (tier <= 4 and 3 or 5)
    for _, cue in ipairs(crossings[group]) do cues[#cues+1] = cue end
    table.sort(cues, function(a, b) return a[1] < b[1] end)
    side = side or 1
    if stopAt == "" then stopAt = nil end
    local index, warnedAt, shotCount, slowMovement = 1, -100, 0, false
    local igniteAt, firstLap, secondLap = 54.64, 5.20, 4.55
    local spawn = wave.CreateProjectile
    wave.CreateProjectile = function(image, ...)
        if image == "firebullet0" and Time.wave >= igniteAt then
            shotCount, warnedAt = shotCount + 1, Time.wave
        end
        return spawn(image, ...)
    end
    return function()
        local t = Time.wave
        local slow = t < 44
        while cues[index + 1] and t >= cues[index + 1][1] do index = index + 1 end
        local x, y = cues[index][2] * side, cues[index][3]
        if stopAt == "ceiling" and t >= 46.94 and t < 49.1 then y = 77 end
        -- Both versions enter cover behind the same slab, then run around the hub.
        if t >= 49.1 then x = -81 end
        if t >= 53.04 and stopAt ~= "rock" then
            local age = math.max(0, t-igniteAt)
            local laps = math.min(1, age/firstLap) + math.max(0, math.min(1, (age-firstLap)/secondLap))
            local angle = math.rad(-144) + (stopAt == "island" and 0 or 2*math.pi*laps)
            local radius = 58
            if not stopAt and t-warnedAt >= .22 and t-warnedAt < 1.18 then
                -- Allow ordinary reaction time, then alternate inside/outside on successive shots.
                radius = radius + (shotCount%2 == 1 and side or -side)*14
            end
            x, y = radius*math.cos(angle), radius*math.sin(angle)
        end
        if group == 1 and math.abs(x-Player.x) > 1 and math.abs(y-Player.y) > 1 then slow = false end
        rawset(Input, "Cancel", slow and (slowMovement and 2 or 1) or (slowMovement and -1 or 0))
        slowMovement = slow
        aim(x,y)
    end
end


return {
    start = function(name, tier, wave, taunted, side, stopAt)
        name = name:gsub("^ASGORE_phase1_", "")
        if name == "trident_taunted" then name = "trident" end
        return assert(routes[name], "unsupported trident route: " .. name)(tier, wave, side, stopAt)
    end
}
