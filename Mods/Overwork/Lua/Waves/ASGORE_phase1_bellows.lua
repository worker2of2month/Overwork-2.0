local P = require "TiredPatterns"
P.arena(208, 148)
local ash, coals, gap
local breathIn, breathOut = 1.15, 1.30
local opening = P.repeatAttack and 40 or 52

local function begin(round)
    breathIn = P.repeatAttack and round % 2 == 0 and 0.75 or 1.15
    breathOut = P.repeatAttack and round % 2 == 0 and 1.65 or 1.30
    ash, coals = {}, {}
    gap = ({-45, 28, -10, 48})[round]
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
    for side = -1, 1, 2 do P.bar(gap + side * opening / 2, -69, 4, 8, P.gold) end
    for row = 1, 2 do
        local lane = row == 1 and gap or -gap * 0.65
        for x = -106, 106, 12 do
            if math.abs(x - lane) >= opening / 2 then
                local p = P.flame(x, -82, 0.78, "fire")
                coals[#coals + 1] = {p = p, row = row}
            end
        end
    end
    Audio.PlaySound("bwoar", 0.45)
end

local function tick(round, t, prev)
    local inhale = t < breathIn
    local active = t < breathIn + breathOut
    Encounter.tiredInhale = inhale and P.ease(t / breathIn) or 1 - P.ease((t - breathIn) / breathOut)
    local heave = Encounter.tiredInhale
    P.pose(-6 * heave, -4 * heave, 7 * heave)
    if prev < breathIn and not inhale then Audio.PlaySound("toss") end
    if active then
        local wind = inhale and 43 or -52
        Player.Move(0, wind * Time.dt)
        for i, p in ipairs(ash) do
            p.MoveTo((i * 43) % 204 - 102 + 5 * math.sin(t * 3 + i), (p.y + 74 + wind * 2.4 * Time.dt) % 148 - 74)
            p.sprite.rotation = (inhale and 0 or 180) + 10 * math.sin(t * 3 + i)
            p.sprite.alpha = 0.38 + 0.22 * heave
        end
    end
    if not inhale then
        for _, coal in ipairs(coals) do
            local wait = (coal.row - 1) * 0.72
            coal.p.y = -82 + math.max(0, t - breathIn - wait) * 171 / breathOut
        end
    end
end

Update = P.play(4, 3.55, begin, tick)
EndingWave, OnHit = P.clear, P.hit
