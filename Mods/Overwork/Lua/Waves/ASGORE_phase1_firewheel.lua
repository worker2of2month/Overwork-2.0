local P = require "TiredPatterns"
P.arena(216, 152)

local spokes = ({2, 2, 3, 3, 4})[P.tier]
local speed = 0.75 + 0.12 * P.tier
local windup = 1.15 - 0.07 * P.tier
local sweep = 3.2
local embers, hub, turnSign, pivotX
local linkFrames = {P.art .. "wheel_link0", P.art .. "wheel_link1", P.art .. "wheel_link2"}
local fireballFrames = {"firebullet0", "firebullet1"}
local fireballs

local function aimFireball(t, vertical)
    -- Lock the lane at the warning. Fire from the rim farther from the soul.
    local along = vertical and Player.y or Player.x
    local direction = along >= 0 and 1 or -1
    local depth = (vertical and Arena.height or Arena.width) / 2
    local start = -direction * (depth - 7)
    local x, y = vertical and Player.x or start, vertical and start or Player.y
    local angle = vertical and direction * 90 or (direction == 1 and 0 or 180)
    local guide = P.directionGuide(vertical and x or 0, vertical and 0 or y, 2 * depth, angle)
    local shot = P.piece(fireballFrames[1], x, y)
    shot.sprite.SetAnimation(fireballFrames, 0.09)
    shot.sprite.Scale(0.65, 0.65)
    shot.sprite.alpha = 0.65
    shot.ppcollision = true
    fireballs[#fireballs + 1] = {shot = shot, guide = guide, launch = t + 0.55,
                                vertical = vertical, direction = direction, depth = depth, start = start}
    Audio.PlaySound("Warning", 0.35)
end

local function advanceFireballs(t)
    for i = #fireballs, 1, -1 do
        local ball = fireballs[i]
        if t >= ball.launch then
            if ball.guide then
                ball.guide.Remove()
                ball.guide = nil
                ball.shot.sprite.alpha = 1
                ball.shot.SetVar("type", "falling")
                Audio.PlaySound("toss", 0.48)
            end
            local along = ball.start + ball.direction * (t - ball.launch) * (P.tier == 5 and 170 or 145)
            if ball.direction * along > ball.depth + 12 then
                ball.shot.Remove()
                table.remove(fireballs, i)
            elseif ball.vertical then ball.shot.y = along
            else ball.shot.x = along end
        end
    end
end

local function begin(round)
    -- Move the axle on each new windup so the same corner cannot shelter every turn.
    pivotX = ({-32, 32, 0})[round]
    hub = P.piece(P.art .. "wheel_axle", pivotX, 0)
    hub.sprite.Scale(0.7, 0.7)
    turnSign = P.piece(P.art .. "wheel_turn", pivotX, 0)
    turnSign.sprite.Scale(round % 2 == 1 and -1 or 1, 1)
    embers = {}
    fireballs = {}
    for arm = 1, spokes do
        local angle = (arm - 1) * 2 * math.pi / spokes + round * 0.45
        for radius = 12, 120, 12 do
            local flame = P.piece(linkFrames[1], pivotX, 0)
            flame.sprite.SetAnimation(linkFrames, 0.09)
            flame.sprite.Scale(0.72, 0.72)
            local hook = P.tier >= 2 and math.max(0, radius - 66) / 170 or 0
            if P.tier >= 4 and arm % 2 == 0 then hook = -hook end
            embers[#embers + 1] = {flame = flame, radius = radius, angle = angle + hook}
        end
    end
    Audio.PlaySound("trident_pickup", 0.5)
end

local function tick(round, t, previous)
    local hot = t >= windup
    local direction = round % 2 == 1 and 1 or -1
    -- A slow preview already turns the way the lit spokes will sweep.
    local turn = direction * (0.32 * math.min(t, windup) + speed * math.max(0, t - windup))
    local alpha = hot and 1 or 0.32 + 0.4 * P.ease(t / windup)
    hub.sprite.alpha = alpha
    hub.sprite.rotation = math.deg(turn)
    if not hot then
        turnSign.sprite.rotation = math.deg(turn)
        turnSign.sprite.alpha = 0.72 + 0.28 * P.ease(t / windup)
    end
    if hot and previous < windup then
        turnSign.Remove()
        hub.SetVar("type", "stream")
        Audio.PlaySound("bwoar", 0.5)
    end
    for _, ember in ipairs(embers) do
        local angle = ember.angle + turn
        ember.flame.MoveTo(pivotX + ember.radius * math.cos(angle), ember.radius * math.sin(angle))
        ember.flame.sprite.rotation = math.deg(angle)
        ember.flame.sprite.alpha = alpha
        if hot and previous < windup then ember.flame.SetVar("type", "stream") end
    end
    local first = windup + 0.18
    if P.tier >= 4 and previous < first and t >= first then aimFireball(t, false) end
    local second = windup + 1.38
    if P.tier == 5 and previous < second and t >= second then aimFireball(t, true) end
    advanceFireballs(t)
end

Update = P.play(3, windup + sweep, begin, tick)
EndingWave, OnHit = P.clear, P.hit
