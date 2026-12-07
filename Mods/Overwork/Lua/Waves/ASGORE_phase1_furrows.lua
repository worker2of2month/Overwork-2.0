local dealDamage = require "AsgoreDamage"
local tier = Encounter.attackTier or 1
-- In the tired reprise a fire jet burns down one trench while the grooves burn.
local jets = Encounter.asgoreTiredReprise and require("ForgeJet")()
local width, height = 216, 152
local windup = 1.24 - 0.10 * tier
local travel = 0.80 - 0.065 * tier
local flares = {"asgore_phase1/attack/forge/fire0", "asgore_phase1/attack/forge/fire1",
                "asgore_phase1/attack/forge/fire2", "asgore_phase1/attack/forge/fire3"}
local passes = tier >= 3 and 4 or 3
local round, clock, struck = 0, 0, false
local marks = {}
local sweep
local sweepProfile = ({
    [1] = {first = 3, warning = 1.30, speed = 76, gap = 38, delay = 0},
    [2] = {first = 3, warning = 1.05, speed = 88, gap = 30, delay = 0},
    [3] = {first = 2, double = 4, warning = 0.90, speed = 96, gap = 26, delay = 0.94, shift = 30},
    [4] = {first = 1, double = 2, warning = 0.76, speed = 104, gap = 23, delay = 0.80, shift = 35},
    [5] = {first = 1, double = 1, warning = 0.60, speed = 116, gap = 19, delay = 0.66, shift = 43}
})[tier]
local white, liveRow, dimRow = {1, 1, 1}, {0.83, 0.83, 0.83}, {0.40, 0.40, 0.40}

-- The two bright tips mark the safe opening as the row travels across the box.
local function startSweep()
    local sideways = round % 2 == 0
    local depth = (sideways and width or height) / 2
    local span = (sideways and height or width) / 2
    local aim = sideways and Player.y or Player.x
    local limit = span - sweepProfile.gap - 8
    local first = math.max(-limit, math.min(limit, aim))
    local turn = first > 0 and -1 or 1
    local gaps = {first}
    if tier == 1 then
        gaps[1] = 0
    elseif tier == 2 then
        gaps[1] = first + turn * 30
    end
    if sweepProfile.double and round >= sweepProfile.double then
        gaps[2] = first + turn * sweepProfile.shift
    end
    if tier == 5 then gaps[3] = first - turn * 8 end
    sweep = {start = clock, depth = depth, span = span, sideways = sideways,
             direction = round <= 2 and 1 or -1, rows = {},
             gaps = gaps}
end

local function drawTooth(index)
    local limit = sweep.span - sweepProfile.gap - 6
    local gap = math.max(-limit, math.min(limit, sweep.gaps[index]))
    local edge = sweep.direction * (sweep.depth - 3)
    local pieces = {}
    for side = -1, 1, 2 do
        for offset = sweepProfile.gap, 2 * sweep.span, 8 do
            local across = gap + side * offset
            if math.abs(across) > sweep.span + 4 then break end
            local shot = CreateProjectile(flares[1], sweep.sideways and edge or across,
                                           sweep.sideways and across or edge, "ArenaClipped")
            local tip = offset == sweepProfile.gap
            shot.sprite.SetAnimation(flares, 0.075)
            local scale = tip and 0.88 or 0.73
            shot.sprite.Scale(scale, scale)
            shot.sprite.color = tip and white or dimRow
            pieces[#pieces + 1] = {shot = shot, tip = tip}
        end
    end
    return {pieces = pieces}
end

local function updateSweep()
    for i = 1, #sweep.gaps do
        local age = clock - sweep.start - (i - 1) * sweepProfile.delay
        if age >= 0 and not sweep.rows[i] then sweep.rows[i] = drawTooth(i) end
        local row = sweep.rows[i]
        if row and row.pieces and age >= sweepProfile.warning then
            local distance = (age - sweepProfile.warning) * sweepProfile.speed
            local along = sweep.direction * (sweep.depth - 3 - distance)
            for _, piece in ipairs(row.pieces) do
                local shot = piece.shot
                if distance > sweep.depth * 2 + 8 then
                    shot.Remove()
                else
                    if not row.hot then
                        shot.SetVar("hot", true)
                        shot.sprite.Scale(0.73, 0.73)
                        shot.sprite.color = piece.tip and white or liveRow
                    end
                    if sweep.sideways then shot.x = along else shot.y = along end
                end
            end
            if not row.hot then Audio.PlaySound("toss", 0.48) end
            row.hot = true
            if distance > sweep.depth * 2 + 8 then row.pieces = nil end
        end
    end
    local last = sweep.rows[#sweep.gaps]
    return last and not last.pieces
end
Arena.Resize(width, height)
Encounter.wavetimer = math.huge

local function plant()
    sweep = nil
    round, clock, struck = round + 1, 0, false
    local sideways = round % 2 == 0
    local span = sideways and width or height
    local across = sideways and height or width
    local spacing = across * 0.23
    local aim = sideways and Player.y or Player.x
    local limit = across / 2 - spacing - 10
    local center = math.max(-limit, math.min(limit, aim))
    local direction = round <= 2 and 1 or -1
    if jets then
        -- Fill one trench from the wall for as long as the grooves burn, and
        -- leave the other free for the transition into the moving rows.
        local bank = round % 2 == 1 and 1 or -1
        local lane = center + bank * spacing / 2
        local wall = direction * span / 2
        local angle = sideways and (direction == 1 and 180 or 0) or -direction * 90
        jets.fire(sideways and wall or lane, sideways and lane or wall, angle, span, windup, travel + 0.46)
    end
    for tooth = -1, 1 do
        for step = 0, math.ceil(span / 9) do
            local progress = step / math.ceil(span / 9)
            local along = direction * (0.5 - progress) * (span - 4)
            local line = center + tooth * spacing
            local shot = CreateProjectile("px", sideways and along or line,
                                          sideways and line or along, "ArenaClipped")
            shot.sprite.Scale(sideways and 8 or 2, sideways and 2 or 8)
            shot.sprite.color = dimRow
            shot.sprite.alpha = 0
            marks[#marks + 1] = {shot = shot, progress = progress}
        end
    end
    Audio.PlaySound("trident_pickup", 0.65)
end

function Update()
    if jets then jets.update() end
    if round == 0 then
        clock = clock + Time.dt
        if clock < 0.24 then return end
        plant()
    end
    clock = clock + Time.dt
    if clock < windup then
        Encounter.Call("SetAsgorePlantedTrident", {math.min(1, clock / 0.28), 0})
    elseif clock < windup + 0.22 then
        Encounter.Call("SetAsgorePlantedTrident", {1 - (clock - windup) / 0.22, 0})
    else
        Encounter.Call("SetAsgorePlantedTrident")
    end
    if not struck and clock >= windup then
        struck = true
        Audio.PlaySound("hammerhit", 0.75)
    end
    for i = #marks, 1, -1 do
        local mark = marks[i]
        local shot = mark.shot
        local age = clock - windup - travel * mark.progress
        if age >= 0.46 then
            shot.Remove()
            table.remove(marks, i)
        elseif age >= 0 then
            if not mark.hot then
                shot.sprite.SetAnimation(flares, 0.075)
                shot.sprite.Scale(0.82, 0.82)
                shot.sprite.alpha = 1
                shot.SetVar("hot", true)
                mark.hot = true
            end
            shot.sprite.color = white
            shot.sprite.alpha = 1 - 0.55 * age
        elseif clock >= 0.42 * mark.progress then
            shot.sprite.alpha = 0.56 + 0.4 * math.min(1, clock / windup)
        end
    end
    if round >= sweepProfile.first then
        -- Introduce the first moving row after the grooves have burned out.
        if not sweep and clock >= windup + 0.14 and (tier > 2 or #marks == 0) then startSweep() end
        if not sweep or not updateSweep() then return end
    end
    if clock >= windup + travel + 0.76 then
        if round == passes then EndWave() else plant() end
    end
end

function OnHit(shot)
    if jets and jets.hit(shot) then return end
    if shot.GetVar("hot") then dealDamage("stream") end
end

function EndingWave()
    if jets then jets.clear() end
    Encounter.Call("SetAsgorePlantedTrident")
end
