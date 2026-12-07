local P = require "TiredPatterns"
local damage = require "AsgoreDamage"
-- A rock that would shed a lone cinder vents a fire jet (Libraries/ForgeJet.lua) instead.
local crossfire = require("ForgeVolley")()
local jets = require("ForgeJet")()
local warningSign = require "FireWarningSign"
P.arena(216, 144)
local rocks, dust, side, checkedPass
local fires = {}
local tier = P.tier
local quiet = not require("Telegraphs").detailed
local sweepAt = ({2.40, 2.40, 2.23, 2.14, 2.06})[tier]
local duration = ({0.96, 0.96, 0.86, 0.80, 0.72})[tier]
local rest = ({1.02, 1.02, 0.95, 0.90, 0.84})[tier]
local sweeps = ({1, 2, 2, 3, 3})[tier]

local windup, downstroke, hold, recovery = 0.60, 0.09, 0.12, 0.25
local throwSpeed = ({400, 440, 480, 530, 580})[tier]
-- A column throw never lands with a fire front. From tier 3 it pins the heart
-- between fronts: the column appears where the heart stands, follows it only
-- briefly and the shaft has left the box before the next front starts.
local lockLead = ({windup, windup, windup, 0.55, 0.50})[tier]
local pinScale, pinRest = 0.80, 0.45
local function pinned(pass) return tier >= 3 and pass > 0 end
local launches = {}
do
    local at = sweepAt
    for pass = 0, sweeps - 1 do
        if pass > 0 then at = at + duration + rest + (pinned(pass) and pinRest or 0) end
        launches[pass] = at
    end
end
local endSweep = launches[sweeps - 1] + duration
-- Replays and tests read the schedule instead of copying it.
caveinTimeline = {launches = launches, duration = duration, rest = rest, pinRest = pinRest,
                  windup = windup, roundLength = endSweep + 0.48}
local guide, sign, shot, shotAt, shotDirection, shotVertical

-- The opening throw aims at the heart; throws with a front aim between rocks.
local function strike(t, prev, impact, direction, vertical, atHeart)
    local age = t - impact
    if age < -windup then return end
    if age >= hold + recovery then
        if prev - impact < hold + recovery then Encounter.Call("SetAsgorePlantedTrident") end
        return
    end
    if vertical and prev < impact - lockLead then
        -- Follow the soul briefly, then leave the column fixed through release.
        guide.MoveTo(Player.x, 0)
        sign.MoveTo(Player.x, -direction * (Arena.currentheight / 2 - 16))
    end
    if prev < impact - windup then
        if vertical then
            -- The head spans 41 of the sprite's 94 rows; mark it with a little margin.
            guide.sprite.Scale(Arena.currentheight / 200, pinScale * 0.5)
            guide.sprite.rotation = 90
        else
            local y = math.max(-58, math.min(58, Player.y))
            if not atHeart then
                local outerY = math.min(rocks[1].y, rocks[2].y)
                if Player.y >= rocks[3].y then outerY = math.max(rocks[1].y, rocks[2].y) end
                y = (outerY + rocks[3].y) / 2
            end
            guide.MoveTo(0, y)
            guide.sprite.Scale(Arena.currentwidth / 200, 0.27)
            guide.sprite.rotation = 0
            sign.MoveTo(-direction * (Arena.currentwidth / 2 - 16), y)
        end
        if not quiet then
            sign.sprite.rotation = vertical and 90 * direction or (direction == 1 and 0 or 180)
            Audio.PlaySound("Warning")
        end
        guide.sprite.alpha, sign.sprite.alpha = 1, 1
    end
    if vertical and age < 0 then guide.sprite.alpha = age < -lockLead and 0.55 or 1 end
    if age < 0 and not quiet then sign.sprite.alpha = math.floor((age + windup) * 10) % 2 == 0 and 1 or 0.72 end
    local plant
    if age < -downstroke then plant = 0.9 * P.ease((age + windup) / (windup - downstroke - 0.12))
    elseif age < 0 then plant = 0.9 + 0.1 * (1 + age / downstroke)^2
    else plant = 1 - P.ease((age - hold) / recovery) end
    Encounter.Call("SetAsgorePlantedTrident", {plant, 0})
    if prev < impact - downstroke and t >= impact - downstroke then Audio.PlaySound("spearswing", 0.58) end
    if prev < impact and t >= impact then
        guide.sprite.alpha, sign.sprite.alpha = 0, 0
        shotAt, shotDirection, shotVertical = impact, direction, vertical
        if vertical then
            shot = P.trident(guide.x, -direction * (Arena.currentheight / 2 + 2))
            shot.sprite.Scale(pinScale, pinScale)
            shot.sprite.rotation = 90 * direction
        else
            shot = P.trident(-direction * (Arena.currentwidth / 2 + 2), guide.y)
            shot.sprite.Scale(0.50, 0.50)
            shot.sprite.rotation = direction == 1 and 0 or 180
        end
        shot.sprite.Set(P.art .. "throw_tempered")
        shot.SetVar("type", "trident")
        Audio.PlaySound("hammerhit", 0.78)
        Misc.ShakeScreen(6, 3, true)
    end
end

local function begin(round)
    side = P.repeatAttack and round % 2 == 0 and -1 or 1
    rocks, dust, fires = {}, {}, {}
    checkedPass = nil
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
    shot = nil
    guide = P.piece("warning/WarningTrident", 0, 0)
    sign = P.piece(quiet and "warning/warning_exclamation" or P.art .. "throw_entry", 0, 0)
    if quiet then warningSign(sign.sprite, 0.34) end
    guide.sprite.alpha, sign.sprite.alpha = 0, 0
    caveinTimeline.rocks, caveinTimeline.side = rocks, side
end

-- Falling rocks shed a fan toward the far rim. Between fronts the shorter
-- aftershocks vent toward the near rim so the rock's shadow is clear in time.
-- Where the fan would be a single cinder, the rock vents a straight jet of
-- fire instead: keep out of its column.
local function shedChips(rock, aftershock)
    local direction = rock.y > 0 and -1 or 1
    local heading = 90 * direction
    if aftershock then
        heading = -heading
    elseif tier >= 3 then
        local forward = (Player.y - rock.y) * direction
        if forward > 0 then
            local maxTurn = 5 * (tier - 2)
            local turn = math.deg(math.atan(Player.x - rock.x, forward))
            heading = heading - direction * math.max(-maxTurn, math.min(maxTurn, turn))
        end
    end
    local count = ({1, 2, 2, 3, 4})[tier]
    local warning = aftershock and 0.44 or 0.43
    if count == 1 then
        -- The jet leaves the rock's edge and runs to the rim it faces.
        local burn = aftershock and 0.40 or 0.40 + 0.04 * tier
        local angle = math.rad(heading)
        local dx, dy = math.cos(angle), math.sin(angle)
        local x, y = rock.x + 10 * dx, rock.y + 10 * dy
        local rim = Arena.currentheight / 2 - y * (dy > 0 and 1 or -1)
        jets.fire(x, y, heading, rim / math.max(0.5, math.abs(dy)), warning, burn, true, 0.55)
        return
    end
    local spread = 12 + 2 * tier
    for i = 1, count do
        local angle = heading + (i - (count + 1) / 2) * spread
        crossfire.aim(rock.x, rock.y, angle, 193 + 16 * tier, warning)
    end
end

local function shelterRock(x, y, direction)
    for _, rock in ipairs(rocks) do
        if not rock.broken and direction * (x - rock.x) > 0 and math.abs(y - rock.y) <= 13 then return rock end
    end
end

local function tick(round, t, prev)
    caveinTimeline.t, caveinTimeline.round = t, round
    for _, fleck in ipairs(dust) do
        local rock = rocks[fleck.rock]
        fleck.p.sprite.alpha = t < rock.at and 0.68 or 0
        fleck.p.y = 74 - ((t * 64 + fleck.shift) % (74 - rock.y))
    end
    for i, rock in ipairs(rocks) do
        if (i == 1 or (i == 2 and tier >= 3)) and prev < rock.at and t >= rock.at then
            shedChips(rock, false)
        end
        local fall = math.min(1, math.max(0, (t - rock.at) / 0.43))
        local y = 93 + (rock.y - 93) * fall * fall
        local breakAt = rock.breakAt or endSweep
        rock.broken = t >= breakAt
        local crumble = P.ease((t - breakAt) / 0.4)
        rock.slab.y = y - 10 * crumble
        rock.slab.sprite.alpha = 1 - crumble
        local age = t - (rock.broken and breakAt or rock.at + 0.43)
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
    local pass = 0
    for k = 1, sweeps - 1 do
        if t >= launches[k - 1] + duration then pass = k end
    end
    local direction = pass % 2 == 1 and -side or side
    local launch = launches[pass]
    local exit = pass > 0 and launches[pass - 1] + duration
    if pass > 0 and prev < launch - rest and t >= launch - rest then
        shedChips(rocks[1 + (pass - 1) % 2], true)
    end
    local coverLight = P.ease((t - launch + 0.85) / 0.45) * (1 - P.ease((t - endSweep) / 0.35))
    for _, rock in ipairs(rocks) do
        local edge = direction * Arena.currentwidth / 2
        rock.lee.x = (rock.x + edge) / 2
        rock.lee.sprite.Scale((edge - rock.x) / rock.lee.sprite.width, 1)
        rock.lee.sprite.alpha = rock.landed and not rock.broken and coverLight or 0
    end
    local sweep = t >= launch
    local front = direction * (-117 + 240 * math.max(0, t - launch) / duration)
    -- Remember cover as the front crosses the soul, even if the player leaves it before the exit.
    if tier >= 4 and sweep and checkedPass ~= pass and direction * (front - Player.x) >= 0 then
        checkedPass = pass
        local rock = shelterRock(Player.x, Player.y, direction)
        if rock then
            rock.breakAt = launch + duration
            rock.slab.sprite.color = P.gold
        end
    end
    if sweep and prev < launch then Audio.PlaySound("bwoar") end
    for i, p in ipairs(fires) do
        local y = (i - 10) * 8
        p.x = sweep and front or -103 * direction
        p.sprite.rotation = 90 * direction
        p.SetVar("direction", direction)
        p.sprite.alpha = sweep and (shelterRock(front, y, direction) and 0 or 1) or
            (t >= launch - 0.85 and 0.58 or 0)
    end
    if pinned(pass) then
        if t < launch then strike(t, prev, exit + windup, direction, true) end
    elseif t >= launch - windup then
        strike(t, prev, launch, direction, false)
    else
        strike(t, prev, rocks[1].at, -side, false, true)
    end
    if shot then
        local edge = (shotVertical and Arena.currentheight or Arena.currentwidth) / 2
        local tip = -(edge + 2) + (t - shotAt) * throwSpeed
        if shotVertical then shot.y = shotDirection * tip else shot.x = shotDirection * tip end
        if tip > edge + shot.sprite.width * shot.sprite.xscale then
            shot.Remove()
            shot = nil
        end
    end
    crossfire.update()
    jets.update()
end

-- Keep the same cover boundary for the visible flame front and its contact.
function OnHit(p)
    if crossfire.hit(p) or jets.hit(p) then return end
    local kind = p.GetVar("type")
    if kind == "heavy" or kind == "trident" then P.hit(p)
    elseif kind == "front" and p.sprite.alpha == 1 and not shelterRock(Player.x, Player.y, p.GetVar("direction")) then
        damage("stream")
    end
end

Update = P.play(3, endSweep + 0.48, begin, tick)
function EndingWave()
    crossfire.clear()
    jets.clear()
    P.clear()
    Encounter.Call("SetAsgorePlantedTrident")
end
