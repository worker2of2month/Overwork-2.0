local P = require "TiredPatterns"
P.arena(216, 152)

local tier = P.tier
local halfGap = ({30, 27, 24, 21, 17})[tier]
local windup = 1.24 - 0.085 * tier
local speed = 85 + 14 * tier
local count = 4 + tier
local directions = tier == 1 and {"down", "up"} or {"down", "right", "up", "left"}
local frames = {}
for i = 0, 3 do frames[i + 1] = P.art .. "firewall_strip" .. i end
local active = {}
local elapsed, nextCast, cast, lead = 0, 0, 0, 0
local lastWall

local function isEcho(index)
    return (tier == 5 and index % 3 == 2) or (tier == 4 and index % 4 == 0)
end

local function summon()
    cast = cast + 1
    local echo = isEcho(cast)
    if not echo then lead = lead + 1 end
    -- First learn the two horizontal fronts, then read all four casting edges.
    local heading = directions[(lead - 1) % #directions + 1]
    local acrossX = heading == "up" or heading == "down"
    local direction = (heading == "down" or heading == "left") and -1 or 1
    local span = (acrossX and Arena.width or Arena.height) / 2
    local depth = (acrossX and Arena.height or Arena.width) / 2
    local edge = -direction * (depth - 5)
    local limit = span - halfGap - 14
    local soul = acrossX and Player.x or Player.y
    local turn = soul > 0 and -1 or 1
    local start = math.max(-limit, math.min(limit, soul + turn * (33 + 3 * tier)))
    if echo then
        local previousGap = lastWall.finish
        start = previousGap + (previousGap > 0 and -1 or 1) * 34
    end
    local drift = tier >= 3 and (start > 0 and -1 or 1) * (12 + 4 * (tier - 3)) or 0
    start = math.max(-limit, math.min(limit, start))
    local finish = math.max(-limit, math.min(limit, start + drift))
    local angle = acrossX and (direction == 1 and 0 or 180) or -direction * 90
    -- On tier 5 the echo follows about two thirds of the box behind, not a full box.
    local delay = echo and tier == 5 and windup * 0.6 or windup
    local wall = {acrossX = acrossX, direction = direction, edge = edge, start = start, finish = finish,
                  launch = elapsed + delay, travel = (2 * depth + 12) / speed, pieces = {}, seals = {}}
    local function piece(image, across)
        return P.piece(image, acrossX and across or edge, acrossX and edge or across)
    end
    for _, side in ipairs({-1, 1}) do
        local offset = side * halfGap
        local lip = piece(P.art .. "firewall_lip", start + offset)
        lip.sprite.Scale(-side * (acrossX and direction or -direction), 1)
        lip.sprite.rotation = angle
        wall.pieces[#wall.pieces + 1] = {p = lip, offset = offset}
        -- Tile each wing beyond the rim at both extremes of the moving gap.
        local length = span - halfGap + math.max(-side * start, -side * finish)
        for i = 1, math.ceil(length / 16) do
            local tileOffset = offset + side * (i * 16 - 8)
            local p = piece(frames[1], start + tileOffset)
            p.sprite.SetAnimation(frames, 0.085)
            p.sprite.rotation = angle
            p.ppcollision = true
            wall.pieces[#wall.pieces + 1] = {p = p, offset = tileOffset, fire = true}
            if i % 2 == 1 then
                local seal = piece(P.art .. "firewall_rune", start + tileOffset)
                seal.sprite.rotation = angle
                wall.seals[#wall.seals + 1] = seal
            end
        end
    end
    active[#active + 1] = wall
    lastWall = wall
    nextCast = wall.launch + (isEcho(cast + 1) and 0.14 or (wall.travel + 0.12))
    Encounter.Call("SetAsgoreFreeHand", "lift")
    Audio.PlaySound("Warning", 0.46)
end

function Update()
    elapsed = elapsed + Time.dt
    if cast < count and elapsed >= nextCast then summon() end
    for i = #active, 1, -1 do
        local wall = active[i]
        local age = elapsed - wall.launch
        if age >= wall.travel then
            for _, item in ipairs(wall.pieces) do item.p.Remove() end
            table.remove(active, i)
        else
            local ignite = age >= 0 and not wall.lit
            if ignite then
                wall.lit = true
                for _, seal in ipairs(wall.seals) do seal.Remove() end
                Encounter.Call("SetAsgoreFreeHand", "release")
                Audio.PlaySound("bwoar", 0.58)
            end
            local gap = wall.start + (wall.finish - wall.start) * P.ease(age / wall.travel)
            local along = wall.edge + wall.direction * math.max(0, age) * speed
            for _, item in ipairs(wall.pieces) do
                local across = gap + item.offset
                item.p.MoveTo(wall.acrossX and across or along, wall.acrossX and along or across)
                if item.fire then
                    item.p.sprite.alpha = wall.lit and 1 or (0.25 + 0.28 * P.ease(1 + age / windup))
                    if ignite then item.p.SetVar("type", "stream") end
                end
            end
        end
    end
    if cast == count and #active == 0 then EndWave() end
end

OnHit = P.hit

function EndingWave()
    P.clear()
    Encounter.Call("SetAsgoreFreeHand")
end
