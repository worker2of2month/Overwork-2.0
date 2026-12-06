-- Replay the actual encounter through its menus. Only keyboard input and the
-- random seed for wave selection are supplied by the test.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local originalUpdate, start = Update, EncounterStarting
local seen = {}
local standingPositions = {}
function EncounterStarting()
    math.randomseed(42)
    -- Normal's gentler climb keeps the heuristic dodger below the master tiers;
    -- the no-hit replays cover every tier of every attack.
    SetRealGlobal("Overwork.Asgore.Difficulty", 2)
    start()
    for _, sprite in ipairs({asgoreFeet, asgoreCape, enemies[1].monstersprite}) do
        standingPositions[sprite] = {sprite.absx, sprite.absy}
    end
end
local rounds = 0
local shadowDodgeY = 0
local previous, age = "", 0
local function key(name, value) rawset(Input, name, value) end

-- Read each newly drawn warning, then steer until the heart clears it.
local targetX, targetY
local function dodgeForge(wave)
    if age == 1 then
        targetX, targetY = nil, nil
        local create = wave.CreateProjectile
        local lastMark
        wave.CreateProjectile = function(image, x, y, ...)
            local shot = create(image, x, y, ...)
            if image == "px" then
                -- A jump from one edge to the other starts the next parallel groove.
                if lastMark and math.abs(x - lastMark.x) > Arena.width * 0.8 then
                    targetY = (lastMark.y + y) / 2
                elseif lastMark and math.abs(y - lastMark.y) > Arena.height * 0.8 then
                    targetX = (lastMark.x + x) / 2
                end
                lastMark = {x = x, y = y}
            elseif wave.scriptname == "ASGORE_phase1_crown" then
                -- The ring starts at one lip and finishes at the other.
                if not lastMark or lastMark.frame ~= Time.frameCount then
                    lastMark = {x = x, y = y, frame = Time.frameCount}
                end
                targetX, targetY = (lastMark.x + x) / 2, (lastMark.y + y) / 2
            end
            return shot
        end
    end
    if targetX and math.abs(targetX - Player.x) > 2 then key(targetX > Player.x and "Right" or "Left", 2) end
    if targetY and math.abs(targetY - Player.y) > 2 then key(targetY > Player.y and "Up" or "Down", 2) end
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
    for i, left in ipairs(wave.fireballs) do
        local distance = math.abs(left.y - Player.y)
        if distance < nearest then
            -- The first two embers at this height are the lips of the opening.
            nearest, center = distance, (left.x + wave.fireballs[i + 1].x) / 2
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

local gate, gapX, gapY
local function dodgeTrail(wave)
    if age == 1 then
        local create = wave.CreateProjectile
        local lastX, lastY, lastFrame
        wave.CreateProjectile = function(name, x, y, ...)
            local shot = create(name, x, y, ...)
            if name == "asgore_phase1/attack/forge/fire0" then
                if lastFrame == Time.frameCount then
                    if x - lastX > 18 then gate, gapX, gapY = shot, (x + lastX) / 2, y / 2
                    elseif y - lastY > 18 then gate, gapX, gapY = shot, x / 2, (y + lastY) / 2 end
                end
                lastX, lastY, lastFrame = x, y, Time.frameCount
            end
            return shot
        end
    end
    if gate and gate.isactive then
        -- The opening is visible during the warning. Cross the row through it.
        if math.abs(Player.x - gapX) > 1 then key(Player.x < gapX and "Right" or "Left", 2) end
        if math.abs(Player.y - gapY) > 1 then key(Player.y < gapY and "Up" or "Down", 2) end
    else
        local leg = math.floor((age - 1) / 40) % 4
        key(({"Right", "Up", "Left", "Down"})[leg + 1], 2)
    end
end

local function steerTo(x, y)
    if math.abs(Player.x - x) > 2 then key(Player.x < x and "Right" or "Left", 2) end
    if math.abs(Player.y - y) > 2 then key(Player.y < y and "Up" or "Down", 2) end
end

local hub, spoke, wheelShots
local function dodgeWheel(wave)
    if age == 1 then
        hub, spoke, wheelShots = nil, nil, {}
        local create = wave.CreateProjectile
        wave.CreateProjectile = function(image, ...)
            local p = create(image, ...)
            if image == "asgore_phase1/attack/forge/wheel_axle" then hub, spoke = p, nil
            elseif image == "asgore_phase1/attack/forge/wheel_link0" and not spoke then spoke = p
            elseif image == "asgore_phase1/attack/forge/falling_ring0"
                or image == "asgore_phase1/attack/forge/falling_ring_tip" or image == "firebullet0" then
                wheelShots[#wheelShots + 1] = {p = p, x = p.x, y = p.y}
            end
            return p
        end
    end
    if not spoke or not spoke.isactive then return end
    -- Follow the middle of the nearest open sector at walking distance from the axle.
    local step = 2 * math.pi / ({2, 2, 3, 3, 4})[attackTier]
    local arm = math.atan(spoke.y - hub.y, spoke.x - hub.x)
    local player = math.atan(Player.y - hub.y, Player.x - hub.x)
    local angle = arm + (math.floor((player - arm) / step) + 0.5) * step
    -- Slide in or out within that sector when a hoop or a cross-shot is approaching.
    for i = #wheelShots, 1, -1 do
        local shot = wheelShots[i]
        if not shot.p.isactive then table.remove(wheelShots, i)
        else
            local x, y = shot.p.x, shot.p.y
            shot.aheadX, shot.aheadY = x + (x - shot.x) * 13, y + (y - shot.y) * 13
            shot.x, shot.y = x, y
        end
    end
    local best, targetX, targetY = -math.huge
    for radius = 27, 59, 8 do
        local x, y = hub.x + radius * math.cos(angle), hub.y + radius * math.sin(angle)
        local clear = 32
        for _, shot in ipairs(wheelShots) do
            clear = math.min(clear, math.sqrt((x - shot.aheadX)^2 + (y - shot.aheadY)^2))
        end
        local score = clear - 0.18 * math.abs(radius - 43)
        if score > best then best, targetX, targetY = score, x, y end
    end
    steerTo(targetX, targetY)
end

local rays, fallingRings, latestShard
local function dodgeStarburst(wave)
    if age == 1 then
        rays, fallingRings, latestShard, targetX, targetY = {}, {}, nil, Player.x, Player.y
        local create = wave.CreateProjectile
        local ringMarker = "asgore_phase2/strikes/ember0" -- every difficulty shows the ember (Libraries/Telegraphs.lua)
        local tip
        -- Hard hides the ray tips. Like a player, aim them from the flash
        -- at the target: the first burst points at the soul, the echo bisects it.
        local hiddenTips, flashes, firstAxis = campaignDifficulty >= 3, 0
        local count = 5 + math.ceil(attackTier / 2)
        wave.CreateProjectile = function(image, x, y, ...)
            local p = create(image, x, y, ...)
            if hiddenTips and image == "asgore_phase1/attack/forge/starburst_flash0" then
                flashes = flashes + 1
                local axis
                if flashes % 2 == 1 then
                    axis = math.atan(Player.y - y, Player.x - x)
                    firstAxis = axis
                else
                    axis = firstAxis + math.pi / count
                end
                for i = 1, count do
                    local angle = axis + (i - 1) * 2 * math.pi / count
                    rays[#rays + 1] = {x = x + 42 * math.cos(angle), y = y + 42 * math.sin(angle)}
                end
            end
            if image == "asgore_phase1/attack/forge/starburst_shard1" then rays[#rays + 1] = {x = x, y = y} end
            if image == "asgore_phase1/attack/forge/starburst_shard0" then latestShard = {p = p, x = x, y = y} end
            if image == "asgore_phase1/attack/forge/falling_ring_tip" then tip = p end
            if tip and image == ringMarker then
                fallingRings[#fallingRings + 1] = {x = x, tip = tip}
                tip = nil
            end
            return p
        end
    end
    local clear = true
    if latestShard and latestShard.p.isactive then
        -- Wait for the previous spokes to pass the soul before changing sectors.
        local s = latestShard
        local front = (s.p.x - s.x)^2 + (s.p.y - s.y)^2
        local reach = math.sqrt((Player.x - s.x)^2 + (Player.y - s.y)^2) + 10
        clear = front >= reach^2
    end
    if #rays > 1 and clear then
        local x, y = 0, 0
        for _, ray in ipairs(rays) do x, y = x + ray.x, y + ray.y end
        x, y = x / #rays, y / #rays
        -- Choose an open sector that can be reached without crossing a descending rim.
        local best = -math.huge
        for _, ray in ipairs(rays) do
            local angle = math.atan(ray.y - y, ray.x - x) + math.pi / #rays
            for radius = 48, 80, 8 do
                local tx, ty = x + radius * math.cos(angle), y + radius * math.sin(angle)
                local room = math.min(Arena.width / 2 - math.abs(tx), Arena.height / 2 - math.abs(ty))
                if room >= 8 then
                    local safety = 42
                    for _, ring in ipairs(fallingRings) do
                        if ring.tip.isactive then safety = math.min(safety, math.abs(tx - ring.x)) end
                    end
                    local walk = math.sqrt((Player.x - tx)^2 + (Player.y - ty)^2)
                    local score = safety - 0.45 * walk
                    if score > best then best, targetX, targetY = score, tx, ty end
                end
            end
        end
        rays = {}
    end
    steerTo(targetX, targetY)
end

function BeforeDeath() error(("player died during the opening-deck replay: %s, tier %s, defense %d, wave time %.2f"):format(Wave[1] and Wave[1].scriptname or previous, tostring(attackTier), rounds, Time.wave)) end
function Update()
    originalUpdate()
    local state = GetCurrentState()
    if state ~= previous then age, previous = 0, state end
    age = age + 1
    for _, name in ipairs({"Confirm", "Left", "Right", "Up", "Down"}) do key(name, 0) end
    if state == "ACTIONSELECT" then
        -- The heuristic dodger is not a no-hit route: each defense starts healthy,
        -- so only a single wave that kills a full heart fails the replay.
        if age == 1 then
            Player.SetMaxHPShift(99, 0, true, false, false)
            Player.hp = Player.maxhp
        end
        if rounds == #possible_attacks then
            assert(Player.hp > 0)
            print("survived the phase 1 deck through FIGHT with " .. Player.hp .. " HP")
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
            assert(attackTier == math.min(4, 1 + math.floor(rounds / 2.5)), "opening difficulty on strike " .. rounds)
            seen[wave.scriptname] = true
        end
        if wave.scriptname == "ASGORE_phase1_tridentswing" then
            if wave.blinkstage == 4 and wave.flashc[wave.WhatBlinkThisIs] == 1 then
                key(Player.x > 0 and "Left" or "Right", 2)
            end
        elseif wave.scriptname == "ASGORE_phase1_furrows" or wave.scriptname == "ASGORE_phase1_crown" then dodgeForge(wave)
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
        elseif wave.scriptname == "ASGORE_phase1_starburst" then dodgeStarburst(wave)
        elseif wave.scriptname == "ASGORE_phase1_firewheel" then dodgeWheel(wave)
        end
    end
end
