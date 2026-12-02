local P = require "TiredPatterns"
local summonPalm = require "ArenaPalm"
P.arena(156, 106)
local originX, originY = Arena.currentx, Arena.currenty
local centerY = originY + 5 + 53
local push
local tier = P.tier
local windup = ({0.95, 0.95, 0.87, 0.79, 0.72})[tier]
local transit = ({2.20, 2.20, 2.06, 1.94, 1.86})[tier]
local clearance = ({20, 20, 19, 18, 17})[tier]
local recovery = 0.42
local offset, lift = 174, 88

local function begin(round)
    local vertical = P.repeatAttack and round == 3
    local retreat = round == 2 or round == 4
    local dx = not vertical and round <= 2 and (retreat and -offset or offset) or 0
    local dy = vertical and lift or (round == 4 and -lift or 0)
    local x0, y0 = Arena.currentx, Arena.currenty
    -- Place the gates in world space before the arena starts moving.
    local gap = retreat and -21 or 17
    local wallX = x0 + (dx > 0 and 88 or -88)
    local wallY = y0 + 58 + (dy > 0 and 63 or -63)
    if dx ~= 0 then
        local gates = tier >= 4 and 3 or (P.repeatAttack and 2 or 1)
        for gate = 1, gates do
            for y = -51, 51, 9 do
                local opening = gate % 2 == 1 and gap or -gap
                if math.abs(y - opening) > clearance then
                    local p = P.flame(0, 0, 0.80, "stream", "BelowPlayer")
                    p.MoveToAbs(wallX + (gate - 1) * (gates == 3 and 62 or 80) * (retreat and -1 or 1), centerY + y)
                end
            end
        end
    else
        local gates = tier >= 3 and 2 or 1
        for gate = 1, gates do
            local opening = gate == 1 and gap or -gap
            for x = -76, 76, 9 do
                if math.abs(x - opening) > clearance + 4 then
                    local p = P.flame(0, 0, 0.70, "stream", "BelowPlayer")
                    p.MoveToAbs(originX + x, wallY + (gate - 1) * (dy > 0 and 50 or -50))
                end
            end
        end
    end
    push = summonPalm(dx, dy, windup, transit, recovery)
end

local function tick()
    push(Time.dt)
end

Update = P.play(P.repeatAttack and 4 or 2, windup + transit + recovery, begin, tick)
EndingWave, OnHit = P.clear, P.hit
