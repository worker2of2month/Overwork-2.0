local root = "asgore_phase3/absorb/"
local angles = {150, 210, 90, 30, 330, 270}
local releaseOrder = {0, 2, 4, 1, 3, 5}
local orbitAt = 4.25
local startRamp, slowOrbit, acceleration, fastOrbit = 0.5, 5.25, 5.0, 2.5
local slowSpeed, fastSpeed = 2 * math.pi / 5, 2 * math.pi / 1.5
local pullAt = orbitAt + slowOrbit + acceleration + fastOrbit
local pullSpacing, pullDuration = 0.14, 1.15
local whiteAt = pullAt + (#angles - 1) * pullSpacing + pullDuration

local function ease(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

local function mix(a, b, t)
    return a + (b - a) * t
end

local function pixel(n)
    return math.floor(n + 0.5)
end

local function orbitAngle(elapsed)
    if elapsed < startRamp then
        return slowSpeed * elapsed * elapsed / (2 * startRamp)
    end
    -- One slow revolution first. Integrate the speed ramp so the angle
    -- stays continuous when the hearts reach and then hold their top speed.
    local angle = slowSpeed * (elapsed - startRamp / 2)
    local sinceRamp = math.max(0, elapsed - slowOrbit)
    local rampTime = math.min(sinceRamp, acceleration)
    local atTopSpeed = sinceRamp - rampTime
    return angle + (fastSpeed - slowSpeed) * (rampTime * rampTime / (2 * acceleration) + atTopSpeed)
end

-- The completed sequence holds on white until the encounter releases it.
-- positions: bottom centre of each capsule. Each heart starts where it is drawn.
return function(king, capsules, positions, hearts, chestX, chestY)
    local spirits = {}
    for i, pos in ipairs(positions) do
        local lid = CreateSprite(root .. "lid", "BelowArena")
        lid.SetPivot(0.5, 0)
        lid.Scale(2, 2)
        lid.MoveTo(pos[1], pos[2])
        lid.alpha = 0
        -- The lit pixel cluster behind the glass is the same sprite that takes flight.
        spirits[i] = {heart = hearts[i], lid = lid, x = hearts[i].absx, y = hearts[i].absy}
    end
    local glint = CreateSprite("asgore_phase2/spark", "BelowArena")
    glint.alpha = 0
    local white = CreateSprite("px", "Top")
    white.Scale(640 / white.width, 480 / white.height)
    white.MoveTo(320, 240)
    white.alpha = 0
    chestX, chestY = chestX or king.absx, chestY or king.absy + 66 * king.yscale
    local started = Time.time

    local function update()
        local t = Time.time - started
        local rotation = orbitAngle(math.max(0, t - orbitAt))
        for i, spirit in ipairs(spirits) do
            local age = t - releaseOrder[i] * 0.20
            if age >= 0 then
                if not spirit.open then
                    capsules[i].Set(root .. "open")
                    spirit.lid.alpha = 1
                    spirit.open = true
                end
                local angle = math.rad(angles[i]) + rotation
                local pull = ease((t - pullAt - releaseOrder[i] * pullSpacing) / pullDuration)
                local radius = 1 - pull
                local dx = 165 * math.cos(angle) * radius
                local orbitX = chestX + dx
                local orbitY = chestY + 28 * radius - 49 * math.sin(angle) * radius - dx * 0.16
                -- First clear the mouth of the capsule, then bank into the orbit.
                local lift = ease(age / 2.0)
                local bank = ease((age - 1.55) / 1.70)
                local x = mix(spirit.x, orbitX, bank)
                local y = mix(spirit.y + lift * 84, orbitY, bank)
                spirit.heart.MoveTo(pixel(x), pixel(y))
                local scale = 2 * (1 - 0.70 * pull)
                spirit.heart.Scale(scale, scale)
                spirit.heart.alpha = 1 - ease((pull - 0.91) / 0.09)
                local front = bank < 1 or math.sin(angle) >= 0 or pull > 0.62
                if front ~= spirit.front then
                    if front then spirit.heart.MoveAbove(king) else spirit.heart.MoveBelow(king) end
                    spirit.front = front
                end
            end
        end

        local fade = ease((t - whiteAt) / 1.5)
        local light = ease((t - whiteAt + 0.7) / 0.7) * (1 - fade)
        glint.MoveTo(chestX, chestY)
        glint.Scale(1 + 4 * light, 1 + 4 * light)
        glint.alpha = light
        white.alpha = fade
        return fade == 1
    end

    local function remove()
        for _, spirit in ipairs(spirits) do
            spirit.lid.Remove()
        end
        glint.Remove()
        white.Remove()
    end
    return {update = update, remove = remove}
end
