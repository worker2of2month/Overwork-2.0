dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update = Update
local initialHP, lastWarning, rainLaneX
local goalY = 0

local function nearestRow(shots, stride, y)
    local nearest, distance = nil, math.huge
    for i = 1, #shots, stride do
        local dy = math.abs(shots[i].y - y)
        if dy < distance then nearest, distance = i, dy end
    end
    return nearest, distance
end

function Update()
    update()
    if GetCurrentState() ~= "DEFENDING" or not Wave[1] then return end
    local wave = Wave[1]
    initialHP = initialHP or Player.hp
    assert(Player.hp == initialHP, "the route was hit at " .. Time.wave)

    if wave.warning and wave.warning.isactive and wave.warning ~= lastWarning then
        lastWarning = wave.warning
        local markedY = wave.warning.absy - (Player.absy - Player.y)
        goalY = markedY > 0 and -43 or 43
    end
    local walls = wave.FireWall
    local row, wallDistance = nearestRow(walls, 2, Player.y + 3)
    local goalX = row and (walls[row].x + walls[row+1].x)/2 or 0
    if wave.attack_number == 6 then
        goalY = 0
        local rain = wave.fireballs
        local paired = attackTier >= 4
        if paired and not rainLaneX and #rain >= 6 then
            -- Pick the nearer opening when the three pairs first appear overhead.
            local mid = (rain[3].absx + rain[4].absx)/2
            local outer = Player.absx < mid and 1 or 5
            rainLaneX = (2*mid + rain[outer].absx + rain[outer+1].absx)/4
        end
        local first, rainDistance = nearestRow(rain, paired and 1 or 8, Player.y + 7)
        if wallDistance > 20 or rainDistance < 20 then
            if rainLaneX then goalX = rainLaneX - Arena.currentx
            elseif first then goalX = (rain[first].x + rain[first+4].x)/2 end
        end
    end
    rawset(Input, "Left", Player.x > goalX + 1 and 2 or 0)
    rawset(Input, "Right", Player.x < goalX - 1 and 2 or 0)
    rawset(Input, "Up", Player.y < goalY - 1 and 2 or 0)
    rawset(Input, "Down", Player.y > goalY + 1 and 2 or 0)
end

function DefenseEnding()
    assert(initialHP and Player.hp == initialHP and Wave[1].attack_number == 6)
    print("trident and rain cleared without damage", attackTier)
    State("DONE")
end
