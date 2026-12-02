local dealDamage = require "AsgoreDamage"
local presets = {
    -- Seconds for warnings and drop spacing, pixels/second for projectile speeds.
    easy   = { pointWarning = 1.05, dropInterval = 2.50, laneInterval = 5.25, sparkSpeed = 145, laneWarning = 1.35, streamSpeed = 345 },
    normal = { pointWarning = 0.86, dropInterval = 2.05, dropCount = 10, laneInterval = 4.60, sparkSpeed = 195, laneWarning = 1.12, streamSpeed = 465 },
    hard = {
        pointWarning = 0.68, fallTime = 0.20, dropInterval = 1.32, dropCount = 16, sparkSpeed = 290,
        laneInterval = 3.96, laneWarning = 0.92, streamSpeed = 620, followUpInterval = 1.32
    },
    expert = {
        pointWarning = 0.63, fallTime = 0.19, dropInterval = 1.16, dropCount = 18, sparkSpeed = 315,
        laneInterval = 3.65, laneWarning = 0.85, streamSpeed = 665, followUpInterval = 1.27, volleys = 5
    },
    master = {
        pointWarning = 0.58, fallTime = 0.18, dropInterval = 1.02, dropCount = 21, sparkSpeed = 335,
        laneInterval = 3.40, laneWarning = 0.79, streamSpeed = 710, followUpInterval = 1.24, volleys = 6
    }
}
local names = {"easy", "normal", "hard", "expert", "master"}
local settings = assert(presets[names[Encounter.attackTier] or Encounter.fireballsDifficulty or "normal"], "Unknown fireballs difficulty")
local volleys = settings.volleys or 4
Encounter.wavetimer = math.huge
Arena.Resize(216, 180)
Arena.MoveTo(Arena.x, Arena.y - 12, true, false)

local laneWidth = Arena.width / 3
local halfHeight = Arena.height / 2
local fallTime = settings.fallTime or 0.32
local halfWidth = Arena.width / 2
local dropPoints = {}
for i = 1, (settings.dropCount or 8) do
    dropPoints[i] = { x = math.random(15 - halfWidth, halfWidth - 15), y = math.random(15 - halfHeight, halfHeight - 15) }
end

-- The marker owns its artwork so interrupting the wave also removes the frame.
local function warning(x, y, width, height, signScale, color)
    local marker = CreateProjectile("empty", x, y, "ArenaClipped")
    marker.SetVar("type", "warning")
    local function part(image, dx, dy, sx, sy)
        local sprite = CreateSprite(image, "ArenaClipped")
        sprite.SetParent(marker.sprite)
        sprite.SetAnchor(0.5, 0.5)
        sprite.MoveTo(dx, dy)
        sprite.Scale(sx, sy)
        sprite.color = color
    end
    for _, sign in ipairs({-1, 1}) do
        part("px", 0, sign * (height / 2 - 1), width, 2)
        part("px", sign * (width / 2 - 1), 0, 2, height)
    end
    part("warning/warning_exclamation", 0, 0, signScale, signScale)
    return marker
end

local flying = {}
local function flame(kind, layer, x, y, vx, vy, scale)
    local bullet = CreateProjectile("firebullet0", x, y, layer)
    bullet.SetVar("type", kind)
    bullet.sprite.SetAnimation({"firebullet0", "firebullet1"}, 0.1)
    bullet.sprite.Scale(scale, scale)
    flying[#flying + 1] = { bullet = bullet, vx = vx, vy = vy, stream = kind == "stream" }
end

local function burst(point)
    Audio.PlaySound("plusexplode")
    for ray = 0, 7 do
        local angle = ray * math.pi / 4
        flame("spark", "ArenaRain", point.x, point.y,
              math.cos(angle) * settings.sparkSpeed, math.sin(angle) * settings.sparkSpeed, 0.65)
    end
end

local streamRadius = 8
local function blastWave(x)
    Audio.PlaySound("bwoar")
    for _, direction in ipairs({-1, 1}) do
        local columns = direction == -1 and 4 or 3
        -- Leave room for the spawn jitter and the entire fireball inside the warning.
        local spread = laneWidth - 2 * (streamRadius + 8)
        for row = 0, 4 do
            for column = 0, columns - 1 do
                local offset = (column / (columns - 1) - 0.5) * spread + math.random(-8, 8)
                local y = -direction * (halfHeight + row * 28 + math.random(0, 32))
                flame("stream", "ArenaClipped", x + offset, y, 0, direction * settings.streamSpeed, 1)
            end
        end
    end
end

local function updateFlames(dt)
    for i = #flying, 1, -1 do
        local shot = flying[i]
        local bullet = shot.bullet
        bullet.Move(shot.vx * dt, shot.vy * dt)
        local gone
        if shot.stream then
            gone = (shot.vy > 0 and bullet.y > halfHeight + streamRadius)
                or (shot.vy < 0 and bullet.y < -halfHeight - streamRadius)
        else
            local radius = bullet.sprite.width * bullet.sprite.xscale / 2
            local outside = math.abs(bullet.x) > Arena.width / 2 + radius
            -- Rising diagonals can leave the box and become visible again above it.
            gone = bullet.y < -halfHeight - radius or bullet.absy > 480 + Misc.cameraY + radius
                or bullet.absx < Misc.cameraX - radius or bullet.absx > Misc.cameraX + 640 + radius
                or (outside and shot.vy <= 0 and bullet.y + radius < halfHeight)
        end
        if gone then
            bullet.Remove()
            table.remove(flying, i)
        end
    end
end

local elapsed, nextDrop, round = 0, 0.5, 0
local point, falling, spawnY, fallStart, impactAt
local laneX, blastAt, followUpAt
local firstLane = settings.followUpInterval and nextDrop + 2 * settings.dropInterval or math.max(3, nextDrop + settings.dropInterval)
local nextLane, lanesStarted = firstLane, 0

function Update()
    local dt = Time.dt
    elapsed = elapsed + dt
    updateFlames(dt)

    if round < #dropPoints and elapsed >= nextDrop and not pointMarker then
        round = round + 1
        point = dropPoints[round]
        pointMarker = warning(point.x, point.y, 26, 26, 0.375, {1, 0.35, 0.15})
        fallStart = elapsed + settings.pointWarning
        impactAt = fallStart + fallTime
        nextDrop = nextDrop + settings.dropInterval
    end
    if pointMarker and elapsed >= fallStart then
        if not falling then
            spawnY = 480 + Misc.cameraY + 21 - (pointMarker.absy - pointMarker.y)
            falling = CreateProjectile("bigfire", point.x, spawnY, "ArenaRain")
            falling.SetVar("type", "falling")
        end
        local fraction = math.min(1, (elapsed - fallStart) / fallTime)
        falling.MoveTo(point.x, point.y + (spawnY - point.y) * (1 - fraction))
        falling.sprite.xscale = math.floor(elapsed * 10) % 2 == 0 and 1 or -1
        if elapsed >= impactAt then
            falling.MoveTo(point.x, point.y)
            burst(point)
            pointMarker.Remove()
            falling.Remove()
            pointMarker, falling = nil, nil
        end
    end
    local mainVolley = lanesStarted < volleys and elapsed >= nextLane
    local followUp = followUpAt and elapsed >= followUpAt
    if not laneMarker and (mainVolley or followUp) then
        laneX = Player.x < -laneWidth / 2 and -laneWidth or (Player.x > laneWidth / 2 and laneWidth or 0)
        laneMarker = warning(laneX, 0, laneWidth, Arena.height, 0.65, {1, 0.85, 0.15})
        Audio.PlaySound("Warning")
        Encounter.Call("PlayAsgoreFlameGesture")
        blastAt = elapsed + settings.laneWarning
        if followUp then
            followUpAt = nil
        else
            lanesStarted = lanesStarted + 1
            nextLane = nextLane + settings.laneInterval
            if settings.followUpInterval and lanesStarted % 2 == 0 then
                followUpAt = elapsed + settings.followUpInterval
            end
        end
    end
    if laneMarker and elapsed >= blastAt then
        laneMarker.Remove()
        laneMarker = nil
        blastWave(laneX)
    end
    if round == #dropPoints and not pointMarker and lanesStarted == volleys and not followUpAt and not laneMarker and #flying == 0 then
        EndWave()
    end
end

function OnHit(bullet)
    dealDamage(bullet.GetVar("type"))
end
