local P = require "TiredPatterns"
-- The rim nozzles breathe fire jets (Libraries/ForgeJet.lua) down heated columns.
local jets = require("ForgeJet")()
local cell = 46
local columns, rows = 5, 3
P.arena(columns * cell, rows * cell)

local windup = 1.12 - 0.08 * P.tier
local burn = 0.55
local grate = P.art .. "kiln_grate_"
local hotFrames = {grate .. "hot0", grate .. "hot1", grate .. "hot2"}
local laneFrames = {P.art .. "kiln_lane0", P.art .. "kiln_lane1", P.art .. "kiln_lane2"}
local tipReach = 32
local plates, strike

local function heated(round, row, col)
    local layout = (round - 1) % P.tier
    if layout == 1 then return (col + round) % 2 == 0 end
    if layout == 2 then return (row + round) % 2 == 0 end
    if layout == 3 then return (row + col + round) % 3 ~= 0 end
    if layout == 4 then return (col - row + round) % 3 ~= 0 end
    return (row + col + round) % 2 == 0
end

local function begin(round)
    plates = {}
    for row = 1, rows do
        for col = 1, columns do
            local hot = heated(round, row, col)
            local plate = P.piece(grate .. (hot and "warning" or "cold"), (col - 3) * cell, (row - 2) * cell)
            if hot then plates[#plates + 1] = plate end
        end
    end
    if P.tier >= 2 and round > 1 then
        -- One or two columns that start hot at the rim burn their whole length
        -- with the grates. The thin jet leaves room to stand beside it on a cold grate.
        local fromBelow = P.tier >= 3 and round % 2 == 0
        local row = fromBelow and 1 or rows
        local y = (fromBelow and -1 or 1) * Arena.height / 2
        local fired = 0
        local limit = P.tier >= 4 and 2 or 1
        for i = 1, columns do
            local col = round % 2 == 0 and i or columns + 1 - i
            if heated(round, row, col) then
                jets.fire((col - 3) * cell, y, fromBelow and 90 or -90, Arena.height, windup, burn, false, 0.55)
                fired = fired + 1
                if fired == limit then break end
            end
        end
    end
    strike = nil
    if P.tier == 5 or (P.tier == 4 and round % 2 == 0) then
        local vertical = P.tier == 5 and round % 2 == 0
        local depth = (vertical and Arena.height or Arena.width) / 2
        local along = vertical and Player.y or Player.x
        local direction = along >= 0 and -1 or 1
        local lane = vertical and Player.x or Player.y
        -- Aim along a tile seam, leaving the centre of either neighbouring grate clear.
        local seam = (math.floor(lane / cell) + 0.5) * cell
        local limit = ((vertical and columns or rows) / 2 - 1) * cell
        lane = math.max(-limit, math.min(limit, seam))
        local angle = vertical and direction * 90 or (direction == 1 and 0 or 180)
        -- The last part of the warning follows the swept silhouette of the three
        -- teeth at native size. Only the straight part changes with arena depth.
        local guide = P.piece(laneFrames[1], 0, 0)
        local cap = P.piece(P.art .. "kiln_lane_tip", 0, 0)
        local capLength = cap.sprite.width
        local bodyLength = depth + tipReach - capLength
        local bodyCenter = direction * (-depth + bodyLength / 2)
        local capCenter = direction * (tipReach - capLength / 2)
        guide.MoveTo(vertical and lane or bodyCenter, vertical and bodyCenter or lane)
        cap.MoveTo(vertical and lane or capCenter, vertical and capCenter or lane)
        guide.sprite.SetAnimation(laneFrames, 0.10)
        guide.sprite.Scale(bodyLength / guide.sprite.width, 1)
        guide.sprite.rotation, cap.sprite.rotation = angle, angle
        strike = {vertical = vertical, direction = direction, depth = depth, lane = lane, angle = angle, guide = guide, cap = cap}
    end
    Audio.PlaySound("trident_pickup", 0.5)
end

local function thrust(t)
    local age = t - windup
    if age < 0 then
        Encounter.Call("SetAsgorePlantedTrident", {0.88 * P.ease(t / windup), 0})
        return
    end
    -- Drive the tip in, hold for a beat, then pull the shaft back out through its entry rim.
    local lunge = P.ease(age / 0.16)
    local grip = 1 - P.ease((age - 0.24) / 0.26)
    local extension = lunge * grip
    Encounter.Call("SetAsgorePlantedTrident", {(0.88 + 0.12 * lunge) * grip, 0})
    local tip = strike.direction * (-strike.depth - 3 + extension * (strike.depth + 3 + tipReach))
    local x, y = strike.vertical and strike.lane or tip, strike.vertical and tip or strike.lane
    if not strike.weapon then
        strike.weapon = P.piece(P.art .. "kiln_trident", x, y, "trident")
        strike.weapon.sprite.SetPivot(1, 0.5)
        strike.weapon.sprite.rotation = strike.angle
        strike.weapon.ppcollision = true
        Audio.PlaySound("spearswing", 0.62)
    end
    strike.weapon.MoveTo(x, y)
    if age >= 0.50 then
        strike.weapon.Remove()
        strike.guide.Remove()
        strike.cap.Remove()
        Encounter.Call("SetAsgorePlantedTrident")
        strike = nil
    end
end

local function tick(round, t, previous)
    jets.update()
    local heat = P.ease(t / windup)
    if strike then thrust(t)
    else P.pose(0, 0, 7 * heat * (1 - P.ease((t - windup) / 0.25))) end
    if t < windup then
        for _, plate in ipairs(plates) do plate.sprite.alpha = 0.67 + 0.33 * heat end
    elseif previous < windup then
        Audio.PlaySound("hammerhit", 0.55)
        for _, plate in ipairs(plates) do
            plate.sprite.SetAnimation(hotFrames, 0.09)
            plate.sprite.alpha = 1
            plate.SetVar("type", "stream")
        end
    end
end

Update = P.play(6 + P.tier, windup + burn, begin, tick)
function OnHit(p)
    if not jets.hit(p) then P.hit(p) end
end
function EndingWave()
    jets.clear()
    P.clear()
    Encounter.Call("SetAsgorePlantedTrident")
end
