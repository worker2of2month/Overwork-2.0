local P = require "TiredPatterns"
local summonPalm = require "ArenaPalm"
P.arena(208, 148)
local ash, coals, gap, markers
local breathIn, breathOut = 1.15, 1.30
local tier = P.tier
local push, curtainX
local opening = ({52, 40, 38, 36, 30})[tier]
local rows = tier >= 4 and 3 or 2
local rowDelay = ({0.72, 0.72, 0.67, 0.65, 0.52})[tier]

local function openingAt(row)
    return row % 2 == 1 and gap or -gap * 0.65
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
    if tier >= 3 and (round == 2 or round == 3) then
        shift = (round == 2 and 12 or -12) * tier
        push = summonPalm(shift, 0, breathIn, breathOut, 0.32)
    end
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
    if push and push(Time.dt) then push = nil end
    local inhale = t < breathIn
    local active = t < breathIn + breathOut
    Encounter.tiredInhale = inhale and P.ease(t / breathIn) or 1 - P.ease((t - breathIn) / breathOut)
    local heave = Encounter.tiredInhale
    P.pose(-6 * heave, -4 * heave, 7 * heave)
    if prev < breathIn and not inhale then Audio.PlaySound("toss") end
    if active then
        local strength = math.max(0, tier - 2) * 4
        local wind = inhale and (43 + strength) or (-52 - strength)
        Player.Move(0, wind * Time.dt)
        for i, p in ipairs(ash) do
            p.MoveTo((i * 43) % 204 - 102 + 5 * math.sin(t * 3 + i), (p.y + 74 + wind * 2.4 * Time.dt) % 148 - 74)
            p.sprite.rotation = (inhale and 0 or 180) + 10 * math.sin(t * 3 + i)
            p.sprite.alpha = 0.38 + 0.22 * heave
        end
    end
    if not inhale then
        local upcoming = 2 + math.floor((t - breathIn) / rowDelay)
        for i, marker in ipairs(markers) do
            marker.sprite.alpha = upcoming <= rows and 1 or 0
            marker.x = curtainX - Arena.currentx + openingAt(upcoming) + (i == 1 and -0.5 or 0.5) * opening
        end
        for _, coal in ipairs(coals) do
            local wait = (coal.row - 1) * rowDelay
            coal.p.y = -82 + math.max(0, t - breathIn - wait) * 171 / breathOut
        end
    end
end

Update = P.play(4, 3.55 + (rows - 2) * rowDelay, begin, tick)
EndingWave, OnHit = P.clear, P.hit
