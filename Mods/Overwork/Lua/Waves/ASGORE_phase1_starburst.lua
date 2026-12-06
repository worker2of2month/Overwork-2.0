local P = require "TiredPatterns"
local rings = require("DescendingFireRings")()
P.arena(216, 152)

local tier = P.tier
local difficulty = Encounter.campaignDifficulty or 3
local sparse = not require("Telegraphs").detailed -- see Libraries/Telegraphs.lua
local rays = 5 + math.ceil(tier / 2)
local speed = 130 + 10 * tier
local fuse = tier == 5 and 0.92 or 1.40 - 0.07 * tier
local echoAt = fuse + 0.70
local echoFuse = fuse - 0.05
-- Tier 5 closes its last round with a fresh shell aimed where the soul has gone.
-- It lands once the echo's shards have crossed the box and gives more time to read.
local chaseAt = tier == 5 and echoAt + 0.95 or nil
local chaseFuse = fuse + 0.15
local rounds = 2 + math.ceil(tier / 2)
local art = P.art .. "starburst_"
local shellFrames = {P.art .. "volley_cinder0", P.art .. "volley_cinder1"}
local flashFrames = {art .. "flash0", art .. "flash1", art .. "flash2"}
local shardFrames = {art .. "shard0", art .. "shard1", art .. "shard2"}
local bursts

local function clamp(value, limit)
    return math.max(-limit, math.min(limit, value))
end

local function launchBurst(x, y, axis, launchX, lead)
    local burst = {x = x, y = y, axis = axis, launchX = launchX, fuse = lead, sparks = {}}
    burst.shell = P.piece(shellFrames[1], launchX, 76)
    burst.shell.sprite.SetAnimation(shellFrames, 0.075)
    burst.flash = P.piece(flashFrames[1], x, y)
    burst.flash.sprite.alpha = sparse and 0.65 or 0
    if sparse then burst.flash.sprite.Scale(0.55, 0.55) end
    for i = 1, rays do
        local angle = axis + (i - 1) * 2 * math.pi / rays
        local dx, dy = math.cos(angle), math.sin(angle)
        local spark = {dx = dx, dy = dy}
        -- Hard keeps short, faint ray stubs so the gaps can still be read.
        local reach = sparse and 18 or 34
        spark.guide = P.bar(x + (reach / 2 + 7) * dx, y + (reach / 2 + 7) * dy, reach, 1, P.gold)
        spark.guide.sprite.rotation = math.deg(angle)
        spark.guide.sprite.alpha = sparse and 0.3 or 0.65
        if not sparse then
            spark.tip = P.piece(shardFrames[2], x + 42 * dx, y + 42 * dy)
            spark.tip.sprite.Scale(0.55, 0.55)
        end
        burst.sparks[i] = spark
    end
    Audio.PlaySound("toss", 0.45)
    return burst
end

local function begin(round)
    local side = round % 2 == 1 and -1 or 1
    local x = clamp(Player.x * 0.45, 44)
    local y = clamp(Player.y * 0.4 + (Player.y >= 0 and -20 or 20), 30)
    local axis = math.atan(Player.y - y, Player.x - x)
    bursts = {launchBurst(x, y, axis, side * 108, fuse)}
    -- One ring per pair of shells. Its lane alternates and its gap faces inward.
    rings.drop(side * 54, 38, 82 + 7 * tier, 24 + tier, -90 - side * 30,
               70 - 2 * tier, 1.30 - 0.04 * tier)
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
        burst.flash.sprite.Scale(1, 1)
        burst.flash.sprite.SetAnimation(flashFrames, 0.065)
        Audio.PlaySound("bwoar", 0.55)
        for _, spark in ipairs(burst.sparks) do
            if spark.guide then spark.guide.Remove() end
            if spark.tip then spark.tip.Remove() end
            spark.flame = P.piece(shardFrames[1], burst.x, burst.y, "falling")
            spark.flame.sprite.Scale(0.8, 0.8)
            spark.flame.sprite.SetAnimation(shardFrames, 0.075)
        end
    end
    if burst.flash and age >= 0.195 then
        burst.flash.Remove()
        burst.flash = nil
    end
    for _, spark in ipairs(burst.sparks) do
        if spark.flame then
            local x, y = burst.x + speed * age * spark.dx, burst.y + speed * age * spark.dy
            if math.abs(x) > 118 or math.abs(y) > 86 then
                spark.flame.Remove()
                spark.flame = nil
            else
                spark.flame.MoveTo(x, y)
            end
        end
    end
end

local function tick(round, t, previous)
    if t >= echoAt and previous < echoAt then
        local first = bursts[1]
        -- The echo bisects the previous gaps, even if the player has moved.
        bursts[2] = launchBurst(first.x, first.y, first.axis + math.pi / rays, -first.launchX, echoFuse)
    end
    if chaseAt and round == rounds and t >= chaseAt and previous < chaseAt then
        -- The chase lands 56 px from the heart, towards the middle of the box: its
        -- first ray points at the heart, and the rays are far enough apart there
        -- to step between them.
        local dx, dy = -Player.x, -Player.y
        local length = math.sqrt(dx * dx + dy * dy)
        if length < 1 then dx, dy, length = 0, 1, 1 end
        local x = clamp(Player.x + 56 * dx / length, 90)
        local y = clamp(Player.y + 56 * dy / length, 52)
        bursts[3] = launchBurst(x, y, math.atan(Player.y - y, Player.x - x), bursts[1].launchX, chaseFuse)
    end
    updateBurst(bursts[1], t)
    if bursts[2] then updateBurst(bursts[2], t - echoAt) end
    if bursts[3] then updateBurst(bursts[3], t - chaseAt) end
    rings.update()
end

local play = P.play(rounds, (chaseAt and chaseAt + chaseFuse or echoAt + echoFuse) + 194 / speed, begin, tick)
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
