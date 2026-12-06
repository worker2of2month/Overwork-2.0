local P = require "TiredPatterns"
local summonPalm = require "ArenaPalm"
P.arena(208, 148)
local ash, coals, gap, markers
local breathIn, breathOut = 1.15, 1.30
local tier = P.tier
local push, curtainX
local opening = ({54, 46, 42, 40, 36})[tier]
local rows = tier >= 4 and 3 or 2
local rowDelay = ({0.72, 0.72, 0.67, 0.65, 0.52})[tier]
-- Time to read the next opening before moving, on top of the walk itself.
-- The rim markers show it while the previous row is still rising.
local reaction = ({0.30, 0.26, 0.22, 0.20, 0.18})[tier]
local heartSpeed, flameWidth, heartWidth, maxJump = 120, 12.5, 8, 50
-- The exhale pushes the heart down into the rising rows.
local strength = math.max(0, tier - 2) * 4
local windUp, windDown = 43 + strength, 38 + strength
local shoveWindup, shoveTransit = 0.30, 0.50
local starts, rise

-- Rows zigzag, but never further than a short walk from the last opening.
local function openingAt(row)
    if row % 2 == 1 then return gap end
    return gap - (gap > 0 and 1 or -1) * math.min(maxJump, 1.65 * math.abs(gap))
end

local function begin(round)
    breathIn = P.repeatAttack and round % 2 == 0 and 0.75 or 1.15
    breathIn = breathIn - math.max(0, tier - 2) * 0.045
    breathOut = P.repeatAttack and round % 2 == 0 and 1.65 or 1.30
    breathOut = breathOut - math.max(0, tier - 2) * 0.08
    ash, coals = {}, {}
    gap = ({-45, 28, -10, 48})[round]
    curtainX = Arena.currentx
    local shift = 0
    -- The palm shoves the box past the curtain while it is still below the rim,
    -- so the openings stand still in the box once the fire rises.
    local firstRow = breathIn
    if tier >= 3 and (round == 2 or round == 3) then
        shift = (round == 2 and 10 or -10) * tier
        push = summonPalm(shift, 0, shoveWindup, shoveTransit, 0.32)
        firstRow = math.max(breathIn, shoveWindup + shoveTransit + 0.08)
    end
    -- Each row waits until the heart can walk from one opening to the next.
    -- A heart drifting down on the exhale meets the rows sooner, and it spends
    -- a moment inside each row while that row passes.
    rise = 171 / breathOut
    local slack = opening - flameWidth - heartWidth
    local closing = rise + windDown
    starts = {firstRow}
    for row = 2, rows do
        local walk = math.abs(openingAt(row) - openingAt(row - 1))
        local needed = reaction + math.max(0, walk - slack) / heartSpeed
        local delay = (needed * closing + flameWidth + heartWidth) / rise
        starts[row] = starts[row - 1] + math.max(rowDelay, delay)
    end
    local lanes = {}
    for row = 1, rows do lanes[row] = openingAt(row) end
    -- Replays steer by the plan: openings are relative to the box at the round's start.
    bellowsPlan = {starts = starts, rise = rise, lanes = lanes, curtainX = curtainX, opening = opening}
    for i = 1, 16 do
        local x, y = (i * 43) % 204 - 102, (i * 29) % 146 - 73
        if i % 2 == 0 then
            ash[i] = P.piece(P.art .. "gust", x, y)
            ash[i].sprite.Scale(0.75, 0.65 + i % 3 * 0.22)
        else
            ash[i] = P.bar(x, y, 2, 3, P.white)
        end
    end
    -- Two bright embers on the rim show the opening before the curtain rises.
    markers = {P.bar(gap - opening / 2, -69, 4, 8, P.gold),
               P.bar(gap + opening / 2, -69, 4, 8, P.gold)}
    for row = 1, rows do
        local lane = openingAt(row)
        -- Keep the warned opening fixed in the world and extend the same grid over the shove.
        for x = -106 + math.min(0, shift), 106 + math.max(0, shift), 12 do
            if math.abs(x - lane) >= opening / 2 then
                local p = P.flame(x, -82, 0.78, "fire")
                coals[#coals + 1] = {p = p, row = row}
            end
        end
    end
    Audio.PlaySound("bwoar", 0.45)
end

local function tick(round, t, prev)
    bellowsPlan.t = t
    if push and push(Time.dt) then push = nil end
    local inhale = t < breathIn
    local active = t < breathIn + breathOut
    Encounter.tiredInhale = inhale and P.ease(t / breathIn) or 1 - P.ease((t - breathIn) / breathOut)
    local heave = Encounter.tiredInhale
    P.pose(-6 * heave, -4 * heave, 7 * heave)
    if prev < breathIn and not inhale then Audio.PlaySound("toss") end
    if active then
        local wind = inhale and windUp or -windDown
        Player.Move(0, wind * Time.dt)
        for i, p in ipairs(ash) do
            p.MoveTo((i * 43) % 204 - 102 + 5 * math.sin(t * 3 + i), (p.y + 74 + wind * 2.4 * Time.dt) % 148 - 74)
            p.sprite.rotation = (inhale and 0 or 180) + 10 * math.sin(t * 3 + i)
            p.sprite.alpha = 0.38 + 0.22 * heave
        end
    end
    if not inhale then
        local upcoming = rows + 1
        for row = rows, 1, -1 do
            if starts[row] > t then upcoming = row end
        end
        for i, marker in ipairs(markers) do
            marker.sprite.alpha = upcoming <= rows and 1 or 0
            if upcoming <= rows then
                marker.x = curtainX - Arena.currentx + openingAt(upcoming) + (i == 1 and -0.5 or 0.5) * opening
            end
        end
        for _, coal in ipairs(coals) do
            coal.p.y = -82 + math.max(0, t - starts[coal.row]) * rise
        end
    end
end

-- The last row clears the top of the box, then a short rest.
Update = P.play(4, function() return starts[rows] + 164 / rise + 0.43 end, begin, tick)
EndingWave, OnHit = P.clear, P.hit
