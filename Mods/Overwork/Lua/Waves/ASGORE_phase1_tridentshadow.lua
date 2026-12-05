local dealDamage = require "AsgoreDamage"
local warningSign = require "FireWarningSign"
local laneHint = require "LaneHint"
local function spawnHint(image, x, y) return CreateProjectile(image, x, y, "ArenaClipped") end
local quiet = (Encounter.campaignDifficulty or 3) >= 3
local tier = Encounter.attackTier or 5
-- Tier 5 adds a fifth pulse and a slower sweep; its shelter and sparks stay at least as tight as tier 4.
local settings = ({
    {pulses = 2, warning = 1.65, blast = 1.25, shelter = 13, aim = 0.65, speed = 155, shots = {0.05}},
    {pulses = 3, warning = 1.45, blast = 1.65, shelter = 11, aim = 0.52, speed = 190, shots = {0.05, 0.90}},
    {pulses = 4, warning = 1.25, blast = 2.45, shelter = 8, aim = 0.40, speed = 235, shots = {0, 0.82, 1.62}},
    {pulses = 4, warning = 1.12, blast = 2.45, shelter = 8, aim = 0.38, speed = 255, shots = {0, 0.65, 1.30, 1.95}},
    {pulses = 5, warning = 1.18, blast = 2.60, shelter = 9, aim = 0.42, speed = 255, shots = {0.14, 0.84, 1.54, 2.24}}
})[tier]
local width, height, band = 208, 144, 4
local feet = Encounter.GetVar("asgoreFeet")
-- Bottom centre of plant_10 on its feet-registered, 402-wide canvas.
local buttX, buttY = 168, -118
Arena.Resize(width, height)
Arena.MoveTo(feet.absx + buttX - 6, Arena.y - 12, true, false)
Encounter.wavetimer = math.huge

local scene = CreateProjectile("empty", 0, 0, "ArenaClipped")
local function artwork(image, x, y)
    local sprite = CreateSprite(image, "ArenaClipped")
    sprite.SetParent(scene.sprite)
    sprite.SetAnchor(0.5, 0.5)
    sprite.MoveTo(x, y)
    return sprite
end
local rows = {}
for i = 1, height / band do
    local y = -height / 2 + (i - 0.5) * band
    rows[i] = {y = y, left = artwork("px", 0, y), right = artwork("px", 0, y)}
end
local cinders = {}
for i = 1, 24 do
    local sprite = artwork("firebullet0", 0, 0)
    sprite.SetAnimation({"firebullet0", "firebullet1"}, 0.11)
    sprite.Scale(0.44, 0.53)
    sprite.alpha = 0
    cinders[i] = sprite
end
local field = CreateProjectile("px", 0, 0, "ArenaClipped")
field.sprite.Scale(width, height)
field.sprite.alpha = 0
Audio.PlaySound("trident_pickup", 0.6)

local elapsed, phaseTime, pulse = 0, 0, 0
local phase, side, tilt = "plant", 1, 0.65
local originX, originY = 6, height / 2
local plant, light = 0, 0
local fromTilt = tilt
local sparks, shotIndex = {}, 1
local function ease(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end
function ShadowBounds(y)
    -- Render and hit detection use the same four-pixel stair steps.
    local index = math.max(1, math.min(#rows, math.floor((y + height / 2) / band) + 1))
    local depth = originY - rows[index].y
    if depth <= 0 then return nil end
    local half = math.min(settings.shelter * (1 + depth / 225), 2 + depth * 0.39)
    local center = originX + depth * tilt
    return math.max(-width / 2, math.min(width / 2, math.floor(center - half))),
           math.max(-width / 2, math.min(width / 2, math.ceil(center + half)))
end

local function aimSpark()
    local direction = Player.x >= 0 and 1 or -1
    local y = Player.y
    local guide
    local shot = CreateProjectile("hitbox_fire", -direction * (width / 2 - 7), y, "ArenaClipped")
    if quiet then
        warningSign(shot.sprite, 0.27)
        -- The "!" alone is lost among the cinders. Pale dashes drift along the row
        -- toward the far side and stay readable on the glowing floor.
        guide = laneHint(spawnHint, 0, y, false, width, direction, {1, 0.94, 0.74}, 0.55)
    else
        local line = CreateProjectile("px", 0, y, "ArenaClipped")
        line.sprite.Scale(width, 1)
        line.sprite.color = {1, 0.82, 0.40}
        line.sprite.alpha = 0.62
        guide = {update = function() end, remove = function() line.Remove() end}
        shot.sprite.SetAnimation({"firebullet0", "firebullet1"}, 0.08)
        shot.sprite.Scale(0.84, 0.66)
        shot.sprite.color = {1, 0.90, 0.60}
    end
    sparks[#sparks + 1] = {shot = shot, guide = guide, launch = elapsed + settings.aim, dir = direction}
end

local function advanceSparks()
    for i = #sparks, 1, -1 do
        local spark = sparks[i]
        if elapsed < spark.launch then
            spark.guide.update(Time.dt)
        else
            if not spark.launched then
                spark.guide.remove()
                if quiet then
                    spark.shot.sprite.SetAnimation({"firebullet0", "firebullet1"}, 0.08)
                    spark.shot.sprite.Scale(0.84, 0.66)
                    spark.shot.sprite.color = {1, 0.90, 0.60}
                end
                spark.launched = true
                spark.shot.SetVar("type", "spark")
                Audio.PlaySound("toss", 0.42)
            end
            spark.shot.Move(spark.dir * settings.speed * math.min(Time.dt, elapsed - spark.launch), 0)
            if spark.dir * spark.shot.x > width / 2 + 8 then
                spark.shot.Remove()
                table.remove(sparks, i)
            end
        end
    end
end

local function warn()
    pulse, phaseTime, phase = pulse + 1, 0, "warning"
    if tier > 1 and pulse > 1 then side = -side end
    fromTilt = tilt
    Audio.PlaySound("Warning", 0.55)
end

local function drawFloor()
    for i, row in ipairs(rows) do
        local left, right = ShadowBounds(row.y)
        if not left or light == 0 then left, right = 0, 0 end
        local lw, rw = width / 2 + left, width / 2 - right
        row.left.MoveTo(-width / 2 + lw / 2, row.y)
        row.right.MoveTo(width / 2 - rw / 2, row.y)
        row.left.Scale(lw, band)
        row.right.Scale(rw, band)
        local glow = 0.5 + 0.5 * math.sin(i * 0.35 - elapsed * 6)
        local color
        if phase == "blast" then color = {0.72 + glow * 0.15, 0.22 + glow * 0.13, 0.055}
        elseif phase == "warning" then
            local heat = math.min(1, phaseTime / 1.5)
            color = {0.28 + 0.16 * heat, 0.11 + 0.08 * heat, 0.06}
        else color = {0.10, 0.045, 0.025} end
        row.left.color, row.right.color = color, color
        row.left.alpha, row.right.alpha = light, light
    end
    for i, sprite in ipairs(cinders) do
        local x = (i * 47 + 4 * math.sin(elapsed * 3 + i)) % width - width / 2
        local y = (i * 29 + elapsed * 39) % height - height / 2
        local left, right = ShadowBounds(y)
        sprite.MoveTo(x, y)
        sprite.alpha = phase == "blast" and (not left or x < left - 6 or x > right + 6) and 0.75 or 0
    end
end

function Update()
    elapsed, phaseTime = elapsed + Time.dt, phaseTime + Time.dt
    -- Projectiles retain their world position while the arena moves into place.
    -- Keep both the floor artwork and the contact rectangle on its current centre.
    scene.MoveTo(0, 0)
    field.MoveTo(0, 0)
    originX = feet.absx + buttX - scene.absx
    originY = feet.absy + buttY - scene.absy
    if phase == "plant" then
        plant = ease(phaseTime / 0.58)
        if phaseTime >= 0.58 then
            Audio.PlaySound("hammerhit", 0.72)
            Misc.ShakeScreen(4, 2, false)
            warn()
        end
    elseif phase == "warning" then
        local t = ease(phaseTime / 0.62)
        tilt = fromTilt + (side * 0.65 - fromTilt) * t
        light = pulse == 1 and ease(phaseTime / 0.48) or 1
        if phaseTime >= (pulse == 1 and 2.2 or settings.warning) then
            phase, phaseTime, shotIndex = "blast", 0, 1
            Audio.PlaySound("bwoar", 0.75)
        end
    elseif phase == "blast" then
        local t = math.min(1, phaseTime / settings.blast)
        if tier >= 3 then
            -- Sweep across the shaft, then pull the shadow partway back.
            tilt = side * (0.65 - 0.78 * ease(t / 0.68) + 0.35 * ease((t - 0.68) / 0.32))
        end
        if settings.shots[shotIndex] and phaseTime >= settings.shots[shotIndex] then
            aimSpark()
            shotIndex = shotIndex + 1
        end
        if t == 1 then
            if pulse < settings.pulses then warn() else phase, phaseTime = "out", 0 end
        end
    elseif phase == "out" then
        light = 1 - ease(phaseTime / 0.4)
        plant = 1 - ease((phaseTime - 0.4) / 0.55)
        if phaseTime >= 0.95 and #sparks == 0 then
            EndWave()
            return
        end
    end
    Encounter.Call("SetAsgoreShadowHand", {tilt, plant, light})
    advanceSparks()
    drawFloor()
end

function OnHit(shot)
    if shot.GetVar("type") == "spark" then dealDamage("spark"); return end
    if shot ~= field or phase ~= "blast" then return end
    local left, right = ShadowBounds(Player.y)
    if not left or Player.x < left or Player.x > right then dealDamage("blast") end
end

function EndingWave()
    Encounter.Call("SetAsgoreShadowHand")
end
