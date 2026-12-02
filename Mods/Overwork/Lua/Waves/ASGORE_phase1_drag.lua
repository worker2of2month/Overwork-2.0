local P = require "TiredPatterns"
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
    local rightPalm = dx > 0
    local palm = P.piece("asgore_phase1/attack/" .. (rightPalm and "rhand" or "lhand"), 0, 0, nil, "BelowPlayer")
    -- The broad outer edge of the palm meets the rim. On the lower rim the
    -- wrist sits by the corner so the fingers extend away from the HP display.
    if dy > 0 then palm.sprite.SetPivot(7/30, 8/50)
    else palm.sprite.SetPivot(rightPalm and 28/30 or 2/30, 0.5) end
    palm.sprite.rotation = dy > 0 and -90 or (dy < 0 and 90 or 0)
    palm.sprite.alpha = 0
    local ripples = {}
    for i = 1, 2 do
        local ripple = P.piece(P.art .. "pressure", 0, 0, nil, "BelowPlayer")
        ripple.sprite.rotation = math.deg(math.atan(dy, dx))
        ripple.sprite.alpha = 0
        ripples[i] = ripple
    end
    push = {x = x0, y = y0, dx = dx, dy = dy, palm = palm, ripples = ripples}
end

local function tick(round, t, prev)
    local progress = P.ease((t - windup) / transit)
    local x, y = push.x + push.dx * progress, push.y + push.dy * progress
    Arena.MoveTo(x, y, true, true)
    local release = P.ease((t - windup - transit) / recovery)
    -- The cast appears outside the trailing wall, touches it before the shove
    -- and stays planted until the arena stops.
    local approach = P.ease((t - 0.16) / (windup - 0.28)) * (1 - release)
    local gap = 18 * (1 - approach)
    local nx, ny = push.dx / offset, push.dy / lift
    local halfW, halfH = Arena.currentwidth / 2, Arena.currentheight / 2
    local palmX = x - nx * (halfW + 4 + gap)
    if ny > 0 then palmX = x + halfW + 2 end
    local palmY = y + 5 + halfH - ny * (halfH + 4 + gap)
    push.palm.MoveToAbs(palmX, palmY)
    push.palm.sprite.alpha = 0.88 * approach
    for i, ripple in ipairs(push.ripples) do
        local pulse = (t * 1.8 + i * 0.5) % 1
        local behind = 16 + 13 * pulse
        -- On the lower corner the wake trails outward, beside the status bar.
        local rx = ny > 0 and palmX + behind or palmX - nx * behind
        local ry = ny > 0 and palmY - 5 or palmY - ny * behind
        ripple.MoveToAbs(rx, ry)
        ripple.sprite.Scale(0.65 + pulse * 0.35, 0.64 + pulse * 0.54)
        ripple.sprite.alpha = 0.70 * approach * math.sin(math.pi * pulse)
    end
    if prev < windup and t >= windup then
        Audio.PlaySound("hammerhit", 0.52)
        Misc.ShakeScreen(5, 2, false)
    end
end

Update = P.play(P.repeatAttack and 4 or 2, windup + transit + recovery, begin, tick)
EndingWave, OnHit = P.clear, P.hit
