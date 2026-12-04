local M = {}
M.tier = Encounter.attackTier or 1
M.repeatAttack = M.tier >= 2
M.gold = {1, 0.76, 0.26}
M.white = {1, 1, 1}
M.art = "asgore_phase1/attack/forge/"
M.fireFrames = {M.art .. "fire0", M.art .. "fire1", M.art .. "fire2", M.art .. "fire3"}
M.prongFrames = {M.art .. "prong_glow0", M.art .. "prong_glow1"}
local pieces = {}

function M.arena(width, height)
    Encounter.wavetimer = math.huge
    Arena.MoveToAndResize(Arena.x, Arena.y - 10, width, height, true, true)
end

function M.piece(image, x, y, kind, layer)
    local p = CreateProjectile(image, x, y, layer or "ArenaClipped")
    if kind then p.SetVar("type", kind) end
    pieces[#pieces + 1] = p
    return p
end

function M.bar(x, y, width, height, color, kind)
    local p = M.piece("px", x, y, kind)
    p.sprite.Scale(width, height)
    p.sprite.color = color
    return p
end

local guideFrames = {M.art .. "lane_arrow0", M.art .. "lane_arrow1", M.art .. "lane_arrow2"}
function M.directionGuide(x, y, length, angle)
    local guide = M.piece(guideFrames[1], x, y)
    guide.sprite.SetAnimation(guideFrames, 0.10)
    guide.sprite.Scale(length / guide.sprite.width, 1)
    guide.sprite.rotation = angle
    return guide
end

function M.flame(x, y, scale, kind, layer)
    local p = M.piece(M.fireFrames[1], x, y, kind, layer)
    p.sprite.Scale(scale, scale)
    p.sprite.SetAnimation(M.fireFrames, 0.075)
    return p
end

function M.prong(x, y, length, thickness, angle)
    local p = M.piece(M.art .. "prong_warning", x, y)
    p.sprite.Scale(length / p.sprite.width, thickness / p.sprite.height)
    p.sprite.rotation = angle
    p.ppcollision = true
    return p
end

-- A purely visual child follows its owner and is removed with it, even on revival.
function M.detail(owner, image)
    local sprite = CreateSprite(image)
    sprite.SetParent(owner.sprite)
    sprite.SetAnchor(0.5, 0.5)
    sprite.MoveTo(0, 0)
    return sprite
end

function M.trident(x, y, layer)
    local p = M.piece("asgore_phase1/attack/trident_attack", x, y, nil, layer)
    local scale = 322 / p.sprite.width
    p.sprite.Scale(scale, scale)
    p.sprite.SetPivot(1, 47.5 / p.sprite.height)
    p.ppcollision = true
    return p
end

function M.pose(angle, reach, lift, opacity)
    Encounter.Call("SetAsgoreTiredMotion", {angle, reach, lift, opacity or 1})
end

function M.ease(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

function M.clear()
    for _, piece in ipairs(pieces) do
        if piece.isactive then piece.Remove() end
    end
    pieces = {}
end

-- Begin each round once. Crossing a cue still fires it on a slow frame.
function M.play(rounds, duration, begin, tick)
    local round, elapsed = 0, duration
    return function()
        if elapsed >= duration then
            M.clear()
            round = round + 1
            if round > rounds then EndWave(); return end
            elapsed = 0
            begin(round)
        end
        local previous = elapsed
        elapsed = elapsed + Time.dt
        tick(round, elapsed, previous)
    end
end

local damage = require "AsgoreDamage"
function M.hit(p)
    local kind = p.GetVar("type")
    if kind then damage(kind) end
end

return M
