local P = require "TiredPatterns"
-- On the two lower tiers, where a round fires a lone spark, a thin fire jet
-- (Libraries/ForgeJet.lua) burns along one jaw instead. From tier 3 the slot
-- narrows and shifts, and sparks fly down it in pairs.
local jets = P.tier <= 2 and require("ForgeJet")()
local crossfire = not jets and require("ForgeVolley")()
P.arena(216, 152)

local difficulty = Encounter.campaignDifficulty or 3
local sparse = not require("Telegraphs").detailed -- see Libraries/Telegraphs.lua
local halfGap = 34 - 2 * P.tier
local windup = 1.24 - 0.08 * P.tier
local close = 0.72 - 0.05 * P.tier
local hold, release = 0.35, 0.54
local jaws, vertical, depth, shift, center, span, shiftArrows

-- A thin jet runs along one jaw, so the middle of the slot stays clear.
local jetWidth = 0.55
local function fireDownSlot(lane, side, warning, burn)
    local angle = vertical and (side == 1 and 180 or 0) or -side * 90
    if jets then
        local endOfSlot = side * span / 2
        jets.fire(vertical and endOfSlot or lane, vertical and lane or endOfSlot, angle, span, warning, burn, false, jetWidth)
    else
        local endOfSlot = side * (span / 2 - 7)
        crossfire.aim(vertical and endOfSlot or lane, vertical and lane or endOfSlot,
                      angle, 98 + 13 * P.tier, warning)
    end
end

local function begin(round)
    vertical = round % 2 == 0
    depth = vertical and 76 or 108
    span = vertical and 216 or 152
    local sign = round % 4 < 2 and 1 or -1
    local offset = ({0.45, 0.52, 0.52, 0.56, 0.60})[P.tier]
    center = sign * depth * offset
    if P.tier == 5 then
        -- From the opposite rim, allow a quarter second to read the warning
        -- and enough travel to get a whole heart inside the closing slot.
        local across = vertical and Player.y or Player.x
        local reach = Player.speed * (windup + 0.75 * close - 0.25) + halfGap - 8
        center = math.max(across - reach, math.min(across + reach, center))
    end
    -- On harder settings the closed jaws travel together, carrying the safe slot across.
    shift = P.tier >= 3 and -sign * (16 + 6 * (P.tier - 3)) or 0
    jaws = {}
    local guideSpan = sparse and 36 or span
    for _, side in ipairs({-1, 1}) do
        local edge = center + side * halfGap
        -- Both jaw textures fill the original 216 x 152 rectangular hitbox.
        local slab = P.piece(P.art .. (vertical and "vise_end_jaw" or "vise_side_jaw"), 0, 0)
        slab.sprite.alpha = 0
        local fire = P.piece("px", 0, 0)
        fire.sprite.rotation = side == 1 and 180 or 0
        local shader = fire.sprite.shader
        shader.Set("Asgore", "final_forge")
        local guide = P.bar(vertical and 0 or edge, vertical and edge or 0,
                            vertical and guideSpan or 1, vertical and 1 or guideSpan, P.gold)
        jaws[#jaws + 1] = {slab = slab, fire = fire, guide = guide, side = side, edge = edge}
    end
    shiftArrows = {}
    -- Every difficulty shows where the closed slot will slide; hard draws the arrows fainter.
    if shift ~= 0 then
        for i = 1, 2 do
            local arrow = P.piece(P.art .. "vise_shift_arrow", 0, 0)
            arrow.sprite.rotation = (vertical and 90 or 0) + (shift < 0 and 180 or 0)
            shiftArrows[i] = arrow
        end
    end
    -- A jet burns lengthwise down one half of the slot while the jaws close,
    -- so the heart keeps to the other half. It dies down before the answer.
    local side = round % 4 < 2 and 1 or -1
    local hug = jets and halfGap - 7 or halfGap * 0.5
    fireDownSlot(center + sign * hug, side, windup + 0.05, close)
    if P.tier >= 2 and (P.tier >= 3 or round % 2 == 0) then
        -- Answer from the other end of the shifted slot as the jaws hold.
        fireDownSlot(center + shift - sign * hug, -side, windup + close + hold / 2, hold / 2 + 0.25)
    end
    Audio.PlaySound("Warning", 0.48)
end

local function tick(round, t, previous)
    if jets then jets.update() else crossfire.update() end
    local extension = P.ease((t - windup) / close) * (1 - P.ease((t - windup - close - hold) / release))
    P.pose(0, 9 * extension, -6 * extension)
    if previous < windup + close and t >= windup + close then Audio.PlaySound("hammerhit", 0.6) end
    local travel = shift * P.ease((t - windup - close) / hold)
    for _, jaw in ipairs(jaws) do
        local rim = jaw.side * depth
        local edge = jaw.edge + travel
        local face = rim + (edge - rim) * extension
        jaw.slab.MoveTo(vertical and 0 or face + rim, vertical and face + rim or 0)
        -- Lava wells up at the fixed rim before the advancing bank can deal damage.
        local liveDepth = math.abs(face - rim)
        local pilot = (3 + 9 * P.ease(t / windup)) * (1 - P.ease((t - windup - close - hold) / release))
        local reach = math.max(0.01, pilot, liveDepth)
        local middle = rim - jaw.side * reach / 2
        jaw.fire.MoveTo(vertical and 0 or middle, vertical and middle or 0)
        jaw.fire.sprite.Scale(vertical and span or reach, vertical and reach or span)
        local shader = jaw.fire.sprite.shader
        shader.SetVector("lavaFront", {reach, span, vertical and 1 or 0, jaw.side * 0.83 + round * 0.37})
        shader.SetFloat("beat", t)
        shader.SetFloat("warningDepth", math.max(0, pilot - liveDepth))
        if previous < windup and t >= windup then jaw.slab.SetVar("type", "heavy") end
        jaw.guide.MoveTo(vertical and 0 or edge, vertical and edge or 0)
        jaw.guide.sprite.alpha = t < windup and 0.40 + 0.25 * P.ease(t / windup) or 0.65 * (1 - extension)
    end
    for i, arrow in ipairs(shiftArrows) do
        -- Follow the gap with a pair of arrows at the rim, clear of the soul.
        local rim = (i == 1 and -1 or 1) * (span / 2 - 9)
        arrow.MoveTo(vertical and rim or center + travel, vertical and center + travel or rim)
        arrow.sprite.alpha = (sparse and 0.45 or 1) *
            P.ease((t - windup) / close) * (1 - P.ease((t - windup - close - hold) / 0.12))
    end
end

Update = P.play(4 + P.tier, windup + close + hold + release, begin, tick)
function OnHit(p)
    if jets and jets.hit(p) or crossfire and crossfire.hit(p) then return end
    P.hit(p)
end

function EndingWave()
    if jets then jets.clear() else crossfire.clear() end
    P.clear()
end
