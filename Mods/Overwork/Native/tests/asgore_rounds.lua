-- Replay the actual encounter through its menus. Only keyboard input and the
-- random seed for wave selection are supplied by the test.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local originalUpdate, start = Update, EncounterStarting
local seen = {}
local standingPositions = {}
function EncounterStarting()
    math.randomseed(42)
    start()
    for _, sprite in ipairs({asgoreFeet, asgoreCape, enemies[1].monstersprite}) do
        standingPositions[sprite] = {sprite.absx, sprite.absy}
    end
end
local rounds = 0
local shadowDodgeY = 0
local previous, age = "", 0
local targetX, flashWasLit, jumpAt = 0, false, -1000

local function key(name, value) rawset(Input, name, value) end
local function dodgeBlue(wave)
    local lit = wave.eyeflash and wave.eyeflash.isactive
    if lit and not flashWasLit then targetX = Player.x >= 0 and -80 or 80 end
    flashWasLit = lit
    local stride = 0
    local walkSpeed = attackTier == 1 and 3.5 or 4
    if math.abs(targetX - Player.x) > walkSpeed / 2 then
        stride = targetX > Player.x and walkSpeed or -walkSpeed
        key(stride > 0 and "Right" or "Left", 2)
    end
    -- Jump over fire approaching along the floor. Releasing Up shortens the jump.
    if Player.y <= -26.99 then
        local speed = wave.fireballsSpeed
        local period = 1 + math.ceil(16 * wave.amountOfSpaceBetween / speed)
        for spawn = period, age, period do
            local x = -Arena.width / 2 - 48 + (age - spawn + 1) * speed
            local relativeSpeed = speed - stride
            if relativeSpeed ~= 0 then
                local framesToCross = (Player.x - x) / relativeSpeed
                if framesToCross >= -1 and framesToCross <= 9 + 8 / math.abs(relativeSpeed) then
                    jumpAt = age
                    break
                end
            end
        end
    end
    local jumpAge = age - jumpAt
    key("Up", jumpAge == 0 and 1 or jumpAge < 7 and 2 or jumpAge == 7 and -1 or 0)
end

local function dodgeThrows(wave)
    if wave.attack_number < 6 then key(wave.attack_number % 2 == 0 and "Down" or "Up", 2) end
    local center, nearest = 0, math.huge
    for i = 1, #wave.FireWall, 2 do
        local wall = wave.FireWall[i]
        local distance = math.abs(wall.y - Player.y)
        if distance < nearest then
            nearest, center = distance, (wall.x + wave.FireWall[i + 1].x) / 2
        end
    end
    -- Both banks in a rain row descend together. Follow the visible opening.
    for i = 1, #wave.fireballs, 8 do
        local left, right = wave.fireballs[i], wave.fireballs[i + 4]
        local distance = math.abs(left.y - Player.y)
        if distance < nearest then
            nearest, center = distance, (left.x + right.x) / 2
        end
    end
    if math.abs(center - Player.x) > 1 then key(Player.x < center and "Right" or "Left", 2) end
end

local lastPoint, lastLane, burstX, burstY, laneX, dodgeX, dodgeY
local function dodgeFireballs(wave)
    local point, lane = wave.pointMarker, wave.laneMarker
    if (point and point ~= lastPoint) or (lane and lane ~= lastLane) then
        if point and point ~= lastPoint then
            lastPoint, burstX, burstY = point, point.absx, point.y
        end
        if lane and lane ~= lastLane then lastLane, laneX = lane, lane.absx end

        -- Walk to the nearest gap between rays in an unmarked lane.
        local best = math.huge
        for x = -Arena.width/2 + 12, Arena.width/2 - 12, 4 do
            for y = -Arena.height/2 + 12, Arena.height/2 - 12, 4 do
                local worldX = Arena.currentx + x
                local dx, dy = math.abs(worldX - burstX), math.abs(y - burstY)
                local rayGap = math.min(dx, dy, math.abs(dx - dy) / math.sqrt(2))
                local laneClear = not laneX or math.abs(worldX - laneX) > Arena.width/6 + 12
                local distance = (x - Player.x)^2 + (y - Player.y)^2
                if laneClear and rayGap >= 21 and dx >= 26 and distance < best then
                    best, dodgeX, dodgeY = distance, worldX, y
                end
            end
        end
        assert(best < math.huge, "no gap between fireballs and the marked lane")
    end
    if dodgeX and math.abs(dodgeX - Player.absx) > 1 then key(Player.absx < dodgeX and "Right" or "Left", 2) end
    if dodgeY and math.abs(dodgeY - Player.y) > 1 then key(Player.y < dodgeY and "Up" or "Down", 2) end
end

local gate, gapX, entryY
local function dodgeTrail(wave)
    if age == 1 then
        local create = wave.CreateProjectile
        local lastX
        wave.CreateProjectile = function(name, x, y, ...)
            local shot = create(name, x, y, ...)
            if name == "asgore_phase1/attack/forge/fire0" then
                if lastX and x - lastX > 18 then
                    gate, gapX, entryY = shot, (x + lastX) / 2, y
                end
                lastX = x
            end
            return shot
        end
    end
    if gate and gate.isactive then
        -- The opening is visible during the warning. Cross the row through it.
        if math.abs(Player.x - gapX) > 1 then key(Player.x < gapX and "Right" or "Left", 2) end
        local targetY = entryY / 2
        if math.abs(Player.y - targetY) > 1 then key(Player.y < targetY and "Up" or "Down", 2) end
    else
        local leg = math.floor((age - 1) / 40) % 4
        key(({"Right", "Up", "Left", "Down"})[leg + 1], 2)
    end
end

function BeforeDeath() error("player died during the six-turn replay") end
function Update()
    originalUpdate()
    local state = GetCurrentState()
    if state ~= previous then age, previous = 0, state end
    age = age + 1
    for _, name in ipairs({"Confirm", "Left", "Right", "Up", "Down"}) do key(name, 0) end
    if state == "ACTIONSELECT" then
        if rounds == #possible_attacks then
            assert(Player.hp > 0)
            print("survived all six phase 1 turns through FIGHT with " .. Player.hp .. " HP")
            State("DONE")
        elseif age == 36 then key("Confirm", 1) end
    elseif state == "ENEMYSELECT" and age == 2 then key("Confirm", 1)
    elseif state == "ATTACKING" and age == 36 then key("Confirm", 1)
    elseif state == "ENEMYDIALOGUE" and age > 30 and age % 6 == 0 then key("Confirm", 1)
    elseif state == "DEFENDING" then
        local bar = UI.hpbar.background
        local arenaBottom = Arena.currenty - 5
        assert(bar.absy + bar.height * bar.yscale <= arenaBottom - 3, "arena covers HP")
        local button = UI.fightbtn
        assert(button.absy - button.height * button.ypivot * button.yscale >= 2, "button leaves screen")
        for sprite, position in pairs(standingPositions) do
            assert(sprite.absx == position[1] and sprite.absy == position[2],
                   sprite.spritename .. " moved with the arena")
        end
        local wave = Wave[1]
        if age == 1 then
            rounds = rounds + 1
            assert(not seen[wave.scriptname] and Player.lasthitmultiplier == 2.2)
            assert(attackTier == (rounds <= 3 and 1 or 2), "opening difficulty on strike " .. rounds)
            seen[wave.scriptname] = true
        end
        if wave.scriptname == "ASGORE_phase1_tridentswing" then
            if wave.blinkstage == 4 and wave.flashc[wave.WhatBlinkThisIs] == 1 then
                key(Player.x > 0 and "Left" or "Right", 2)
            end
        elseif wave.scriptname == "ASGORE_phase1_tridentswing_2" then dodgeBlue(wave)
        elseif wave.scriptname == "ASGORE_phase1_trident" then dodgeThrows(wave)
        elseif wave.scriptname == "ASGORE_phase1_fireballs" then dodgeFireballs(wave)
        elseif wave.scriptname == "ASGORE_phase1_tridentshadow" then
            if age == 1 then
                -- Move farther in the same direction for the second spark of a pulse.
                local lastAim, direction = -10, -1
                local create = wave.CreateProjectile
                wave.CreateProjectile = function(name, x, y, ...)
                    if name == "hitbox_fire" then
                        if Time.wave - lastAim > 1.2 then direction = -direction end
                        lastAim, shadowDodgeY = Time.wave, y + 22 * direction
                    end
                    return create(name, x, y, ...)
                end
            end
            if math.abs(Player.y - shadowDodgeY) > 2 then
                key(Player.y < shadowDodgeY and "Up" or "Down", 2)
            end
            local left, right = wave.ShadowBounds(Player.y)
            if not left then key("Down", 2)
            elseif math.abs(Player.x - (left + right) / 2) > 1 then
                key(Player.x < (left + right) / 2 and "Right" or "Left", 2)
            end
        elseif wave.scriptname == "ASGORE_phase1_embertrail" then dodgeTrail(wave)
        end
    end
end
