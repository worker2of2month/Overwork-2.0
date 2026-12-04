local P = require "TiredPatterns"
local rings = require("DescendingFireRings")()
P.arena(216, 152)

local tier = P.tier
local rays = 6 + tier
local speed = 136 + 16 * tier
local fuse = 1.18 - 0.08 * tier
local echoAt = fuse + 0.32 - 0.025 * tier
local echoFuse = 0.88 - 0.045 * tier
local beats = tier >= 4 and 3 or (tier >= 2 and 2 or 1)
local beatInterval = 0.18
local art = P.art .. "starburst_"
local shellFrames = {art .. "shell0", art .. "shell1"}
local flashFrames = {art .. "flash0", art .. "flash1", art .. "flash2"}
local shardFrames = {art .. "shard0", art .. "shard1", art .. "shard2"}
local bursts

local function clamp(value, limit)
    return math.max(-limit, math.min(limit, value))
end

local function aimBurst(round, echo)
    -- Bring the shell partway toward the soul. The first marked spoke goes
    -- through the sampled position at any distance, even against the rim.
    local x = clamp(Player.x * 0.53, 62)
    local inward = Player.y >= 0 and -1 or 1
    local y = clamp(Player.y * 0.45 + inward * (echo and 29 or 19), 43)
    local axis = math.atan(Player.y - y, Player.x - x)
    local side = round % 2 == 1 and -1 or 1
    local launchX = side * (echo and -108 or 108)
    local burst = {x = x, y = y, launchX = launchX, fuse = echo and echoFuse or fuse,
                   speed = speed * (echo and 1.15 or 1), sparks = {}}
    burst.shell = P.piece(shellFrames[1], launchX, 76)
    burst.shell.sprite.SetAnimation(shellFrames, 0.075)
    burst.flash = P.piece(flashFrames[1], x, y)
    burst.flash.sprite.alpha = 0
    local count = echo and 3 + tier or rays
    for i = 1, count do
        local angle = axis + (i - 1) * 2 * math.pi / count
        local dx, dy = math.cos(angle), math.sin(angle)
        local guide = P.piece(art .. "ray", x + 18 * dx, y + 18 * dy)
        guide.sprite.rotation = math.deg(angle)
        local beat = (i - 1) % beats
        guide.sprite.alpha = 1 - beat * 0.16
        burst.sparks[i] = {guide = guide, dx = dx, dy = dy, delay = beat * beatInterval}
    end
    Audio.PlaySound("toss", echo and 0.38 or 0.48)
    return burst
end

local function dropRing(x, gapSide)
    -- Face the slit down and toward the arena interior as the ring descends.
    rings.drop(clamp(x, 82), 38, 82 + 10 * tier, 24 + 2 * tier,
               -90 + gapSide * 30, 60 - 4 * tier, 0.90 - 0.035 * tier)
end

local function begin(round)
    bursts = {aimBurst(round, false)}
    local side = round % 2 == 1 and -1 or 1
    local x = clamp(Player.x + side * (round % 3 == 1 and 58 or 34 - 4 * tier), 82)
    dropRing(x, x > 0 and -1 or 1)
end

local function updateBurst(burst, t)
    local age = t - burst.fuse
    if age < 0 then
        local u = t / burst.fuse
        burst.shell.MoveTo(burst.launchX + (burst.x - burst.launchX) * u,
                           76 + (burst.y - 76) * u + 20 * math.sin(math.pi * u))
        burst.shell.sprite.rotation = math.deg(math.atan(burst.y - 76 + 20 * math.pi * math.cos(math.pi * u), burst.x - burst.launchX))
        return
    end
    if burst.shell then
        burst.shell.Remove()
        burst.shell = nil
        burst.flash.sprite.alpha = 1
        burst.flash.sprite.SetAnimation(flashFrames, 0.065)
        Audio.PlaySound("bwoar", 0.55)
    end
    if burst.flash and age >= 0.195 then
        burst.flash.Remove()
        burst.flash = nil
    end
    for _, spark in ipairs(burst.sparks) do
        local travel = age - spark.delay
        if travel >= 0 then
            if spark.guide then
                spark.guide.Remove()
                spark.guide = nil
                spark.flame = P.piece(shardFrames[1], burst.x, burst.y, "falling")
                spark.flame.sprite.Scale(0.8, 0.8)
                spark.flame.sprite.SetAnimation(shardFrames, 0.075)
            end
            if spark.flame then
                local radius = burst.speed * travel
                local x, y = burst.x + radius * spark.dx, burst.y + radius * spark.dy
                if math.abs(x) > 118 or math.abs(y) > 86 then
                    spark.flame.Remove()
                    spark.flame = nil
                else
                    spark.flame.MoveTo(x, y)
                end
            end
        end
    end
end

local function tick(round, t, previous)
    if t >= echoAt and previous < echoAt then
        -- Sample again after the first dodge; the second shell keeps the new
        -- aim fixed through its own fuse, leaving an exit between the rays.
        bursts[2] = aimBurst(round, true)
        if tier >= 3 or (tier == 2 and round % 2 == 0) then
            local x = tier >= 4 and Player.x or -bursts[1].x
            local side = x > 0 and -1 or 1
            dropRing(x + side * 16, side)
            if tier == 5 then dropRing(x + side * 94, -side) end
        end
    end
    updateBurst(bursts[1], t)
    if bursts[2] then updateBurst(bursts[2], t - echoAt) end
    rings.update()
end

local play = P.play(4 + tier, echoAt + echoFuse + (beats - 1) * beatInterval + 206 / (speed * 1.15), begin, tick)
local entry = 0
function Update()
    entry = entry + Time.dt
    if entry >= 0.10 then play() end
end
function EndingWave()
    rings.clear()
    P.clear()
end
OnHit = P.hit
