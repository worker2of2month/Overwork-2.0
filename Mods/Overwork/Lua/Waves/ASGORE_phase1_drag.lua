local P = require "TiredPatterns"
local summonPalm = require "ArenaPalm"
P.arena(156, 106)
local push
local tier = P.tier
local columns = tier >= 4 and 3 or (P.repeatAttack and 2 or 1)
local rows = tier >= 3 and 2 or 1
local columnSpacing, rowSpacing = columns == 3 and 62 or 80, 50
local margin = 10
-- Leave the entire box past the last gate, with the same margin as at entry.
local offset = Arena.width + 2 * margin + (columns - 1) * columnSpacing
local lift = Arena.height + 2 * margin + (rows - 1) * rowSpacing
Arena.Move(-offset / 2, 0, true, true)
local windup = ({0.95, 0.95, 0.87, 0.79, 0.72})[tier]
local transit = ({2.20, 2.20, 2.06, 1.94, 1.86})[tier] * offset / (Arena.width + 2 * margin)
local clearance = ({20, 20, 19, 18, 17})[tier]
local recovery = 0.42

local function begin(round)
    local horizontal = round <= 2
    local retreat = round == 2 or round == 4
    local direction = retreat and -1 or 1
    local dx = horizontal and direction * offset or 0
    local dy = horizontal and 0 or direction * lift
    local centerX = Arena.currentx
    local centerY = Arena.currenty + Arena.currentheight / 2
    local gap = retreat and -21 or 17
    local gates = horizontal and columns or rows
    local spacing = horizontal and columnSpacing or rowSpacing
    local depth = (horizontal and Arena.width or Arena.height) / 2
    local span = (horizontal and Arena.height or Arena.width) / 2 - 2
    local halfGap = horizontal and clearance or clearance + 4
    for gate = 1, gates do
        local opening = gate % 2 == 1 and gap or -gap
        local distance = direction * (depth + margin + (gate - 1) * spacing)
        for across = -span, span, 9 do
            if math.abs(across - opening) > halfGap then
                local p = P.flame(0, 0, horizontal and 0.80 or 0.70, "stream", "BelowPlayer")
                p.MoveToAbs(centerX + (horizontal and distance or across),
                            centerY + (horizontal and across or distance))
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
