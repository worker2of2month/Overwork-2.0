local P = require "TiredPatterns"
local damage = require "AsgoreDamage"
P.arena(216, 144)
local rocks, dust, front, side
local fires = {}
local tier = P.tier
local sweepAt = ({2.40, 2.40, 2.23, 2.14, 2.06})[tier]
local duration = ({0.96, 0.96, 0.86, 0.80, 0.72})[tier]
local rest = ({1.02, 1.02, 0.95, 0.90, 0.84})[tier]
local sweeps = ({1, 2, 2, 3, 3})[tier]
local endSweep = sweepAt + (sweeps - 1) * (duration + rest) + duration

local function begin(round)
    side = P.repeatAttack and round % 2 == 0 and -1 or 1
    rocks, dust, fires = {}, {}, {}
    front = -124 * side
    local rows = round % 2 == 0 and {42, -37, 4} or {-39, 38, 0}
    for i = 1, 3 do
        local x = ((i - 2) * 55 + (round % 3 - 1) * 8) * side
        local y = rows[i]
        local lee = P.piece(P.art .. "lee", x, y)
        lee.sprite.alpha = 0
        local slab = P.piece(P.art .. "basalt", x, 100)
        slab.sprite.Scale(25/28, 16/19)
        local mark = P.bar(x, y - 9, 29, 2, P.gold)
        local chips = {}
        for j = 1, 5 do
            local chip = P.detail(slab, P.art .. "chip")
            chip.alpha = 0
            chips[j] = chip
        end
        rocks[i] = {x = x, y = y, at = 0.55 + 0.24 * i, slab = slab, chips = chips, mark = mark, lee = lee}
        for j = 1, 4 do
            dust[#dust + 1] = {p = P.bar(x + j * 5 - 12, 72, 2, 3, P.white), rock = i, shift = j * 13}
        end
    end
    for i = 1, 19 do
        local y = (i - 10) * 8
        fires[i] = P.flame(-125 * side, y, 0.65, "front")
    end
    Audio.PlaySound("hammerhit", 0.65)
    Misc.ShakeScreen(5, 2, false)
end

local function sheltered(x, y, direction)
    for _, rock in ipairs(rocks) do
        if direction * (x - rock.x) > 0 and math.abs(y - rock.y) <= 13 then return true end
    end
    return false
end

local function tick(round, t, prev)
    for _, fleck in ipairs(dust) do
        local rock = rocks[fleck.rock]
        fleck.p.sprite.alpha = t < rock.at and 0.68 or 0
        fleck.p.y = 74 - ((t * 64 + fleck.shift) % (74 - rock.y))
    end
    for _, rock in ipairs(rocks) do
        local fall = math.min(1, math.max(0, (t - rock.at) / 0.43))
        local y = 93 + (rock.y - 93) * fall * fall
        local crumble = P.ease((t - endSweep) / 0.4)
        rock.slab.y = y - 10 * crumble
        local age = t - (t >= endSweep and endSweep or rock.at + 0.43)
        if age >= 0 then
            for j, chip in ipairs(rock.chips) do
                local spread = j - 3
                chip.MoveTo(spread * (3 + 32 * age), -5 + (45 + j % 3 * 18) * age - 158 * age^2)
                chip.rotation = spread * age * 160
                chip.alpha = math.max(0, 1 - age / 0.47)
            end
        end
        if fall > 0 and fall < 1 then rock.slab.SetVar("type", "heavy") end
        if fall == 1 and not rock.landed then
            rock.landed = true
            rock.slab.SetVar("type", false)
            rock.mark.Remove()
            Audio.PlaySound("hammerhit", 0.38)
        end
    end
    -- Flip the preview as the previous front exits, so cover is readable during the rest.
    local pass = math.max(0, math.min(sweeps - 1, math.floor((t - sweepAt + rest) / (duration + rest))))
    local direction = pass % 2 == 1 and -side or side
    local launch = sweepAt + pass * (duration + rest)
    local coverLight = P.ease((t - launch + 0.85) / 0.45) * (1 - P.ease((t - endSweep) / 0.35))
    for _, rock in ipairs(rocks) do
        local edge = direction * Arena.currentwidth / 2
        rock.lee.x = (rock.x + edge) / 2
        rock.lee.sprite.Scale((edge - rock.x) / rock.lee.sprite.width, 1)
        rock.lee.sprite.alpha = rock.landed and coverLight or 0
    end
    if t >= launch - 0.85 and prev < launch - 0.85 then Audio.PlaySound("Warning") end
    local sweep = t >= launch
    front = direction * (-117 + 240 * math.max(0, t - launch) / duration)
    if sweep and prev < launch then Audio.PlaySound("bwoar") end
    for i, p in ipairs(fires) do
        local y = (i - 10) * 8
        p.x = sweep and front or -103 * direction
        p.sprite.rotation = 90 * direction
        p.SetVar("direction", direction)
        p.sprite.alpha = sweep and (sheltered(front, y, direction) and 0 or 1) or
            (t >= launch - 0.85 and 0.58 or 0)
    end
    local lift = P.ease(t / 0.45) * (1 - P.ease((t - 0.45) / 0.20))
    local sweepArm = P.ease((t - launch + 0.85) / 0.85) * (1 - P.ease((t - launch) / duration))
    P.pose(-10 * lift + 6 * direction * sweepArm, 8 * direction * sweepArm, 9 * lift - 5 * sweepArm)
    if t > endSweep then
        for _, rock in ipairs(rocks) do
            local fade = 1 - P.ease((t - endSweep) / 0.4)
            rock.slab.sprite.alpha = fade
        end
    end
end

-- Keep the same cover boundary for the visible flame front and its contact.
function OnHit(p)
    if p.GetVar("type") == "heavy" then P.hit(p)
    elseif p.GetVar("type") == "front" and p.sprite.alpha == 1 and not sheltered(Player.x, Player.y, p.GetVar("direction")) then
        damage("stream")
    end
end

Update = P.play(3, endSweep + 0.48, begin, tick)
EndingWave = P.clear
