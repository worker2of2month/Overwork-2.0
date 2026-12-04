local P = require "TiredPatterns"
P.arena(216, 152)

local rays = 5 + P.tier
local speed = 101 + 13 * P.tier
local fuse = 1.18 - 0.08 * P.tier
local beats = P.tier >= 4 and 3 or (P.tier >= 2 and 2 or 1)
local beatInterval = 0.23
local art = P.art .. "starburst_"
local shellFrames = {art .. "shell0", art .. "shell1"}
local flashFrames = {art .. "flash0", art .. "flash1", art .. "flash2"}
local shardFrames = {art .. "shard0", art .. "shard1", art .. "shard2"}
local sparks, shell, flash, targetX, targetY, launchX

local function begin(round)
    -- Lock the burst and show its rays while the shell is still in flight.
    targetX = math.max(-68, math.min(68, Player.x))
    targetY = math.max(-40, math.min(40, Player.y))
    launchX = round % 2 == 1 and -108 or 108
    shell = P.piece(shellFrames[1], launchX, 76)
    shell.sprite.SetAnimation(shellFrames, 0.075)
    flash = P.piece(flashFrames[1], targetX, targetY)
    flash.sprite.alpha = 0
    sparks = {}
    for i = 1, rays do
        local angle = (i - 1) * 2 * math.pi / rays + round * 0.41
        local dx, dy = math.cos(angle), math.sin(angle)
        local guide = P.piece(art .. "ray", targetX + 18 * dx, targetY + 18 * dy)
        guide.sprite.rotation = math.deg(angle)
        -- Later bursts release the marked rays in two, then three beats.
        local beat = (i - 1) % beats
        guide.sprite.alpha = 1 - beat * 0.16
        sparks[i] = {guide = guide, dx = dx, dy = dy, delay = beat * beatInterval}
    end
    Audio.PlaySound("toss", 0.45)
end

local function tick(round, t, previous)
    if t < fuse then
        local u = t / fuse
        shell.MoveTo(launchX + (targetX - launchX) * u, 76 + (targetY - 76) * u + 20 * math.sin(math.pi * u))
        shell.sprite.rotation = math.deg(math.atan(targetY - 76 + 20 * math.pi * math.cos(math.pi * u), targetX - launchX))
        return
    end
    if previous < fuse then
        shell.Remove()
        flash.sprite.alpha = 1
        flash.sprite.SetAnimation(flashFrames, 0.065)
        Audio.PlaySound("bwoar", 0.55)
    end
    if flash and t - fuse >= 0.195 then
        flash.Remove()
        flash = nil
    end
    for _, spark in ipairs(sparks) do
        local age = t - fuse - spark.delay
        if age >= 0 then
            if not spark.flame then
                spark.guide.Remove()
                spark.flame = P.piece(shardFrames[1], targetX, targetY, "falling")
                spark.flame.sprite.Scale(0.8, 0.8)
                spark.flame.sprite.SetAnimation(shardFrames, 0.075)
            end
            local radius = speed * age
            spark.flame.MoveTo(targetX + radius * spark.dx, targetY + radius * spark.dy)
        end
    end
end

Update = P.play(4 + P.tier, fuse + 222 / speed + (beats - 1) * beatInterval, begin, tick)
EndingWave, OnHit = P.clear, P.hit
