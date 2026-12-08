-- Finds a no-damage input route for one phase-two or barrier defense.
-- Barrier rounds: SEARCH = {wave="barrier", round=N} for phase 3.0 (1-7) or
-- {wave="ascended", round=N} for phase 3.5 (1-5).
-- Run in battle mode with a wrapper that defines SEARCH, for example:
--   SEARCH = {wave="sixroots", pattern="echo", target="king", round=16, reprise=true,
--             souls=true, old="<previous route>", seed=1}
--   dofile(UTPRModRoot .. "/Native/tools/route_search.lua")
-- The wave is restarted in place after every hit. The old route is replayed
-- until its first hit; from a little earlier on, a dodging bot with growing
-- randomness takes over and backtracks whenever it is hit again.
-- Prints "ROUTE: <tokens>" in the format read by tests/asgore_nohit_input.lua.
-- warp = 0.85 with warpRoute = "<route>" replays a route recorded when the
-- wave's attack clock ran at full speed: its frames are read at the clock's
-- rate (frame by frame while the real-time blue SOUL lasts), and the heart
-- stands still on the extra frames. After a hit the bot repairs the route
-- for `rejoin` frames past the furthest hit, then the recording drives again.
-- The blue SOUL may start a frame apart from the recording: blueShift = -1 or 1.
local cfg = assert(SEARCH, "define SEARCH before running the route search")
-- wave "barrier" is phase 3.0 and "ascended" phase 3.5; both use the barrier forge.
local barrier = cfg.wave == "barrier" or cfg.wave == "ascended"
-- wave "phase1" replays one first-fight practice wave: {wave="phase1", attack="toll", tier=5}.
local phaseOne = cfg.wave == "phase1"
local keysOrder = {"L", "R", "U", "D", "Z"}
local keyNames = {L="Left", R="Right", U="Up", D="Down", Z="Confirm"}
local nativeEnd = EndWave
local startingHP = Player.hp
-- First-fight waves move the box relative to where it stands, so every attempt
-- has to start from the same box as a fresh defense.
local homeArena = {x = Arena.x, y = Arena.y, width = Arena.width, height = Arena.height}
-- Replays test dodging only; Chara's explanations would pause the attack.
require("SoulLessons").skipAll()

-- A private generator keeps the attacks themselves deterministic.
local seed = (cfg.seed or 1) * 7919 + 17
local function rnd()
    seed = (seed * 1103515245 + 12345) % 2147483648
    return seed / 2147483648
end

local function expand(route)
    local frames = {}
    if not route then return frames end
    for count, keys in route:gmatch("(%d+)([LRUDZ]*)") do
        for _ = 1, tonumber(count) do frames[#frames + 1] = keys end
    end
    return frames
end

local function compress(frames)
    local out, last, run = {}, nil, 0
    for _, keys in ipairs(frames) do
        if keys == last then run = run + 1
        else
            if last then out[#out + 1] = run .. last end
            last, run = keys, 1
        end
    end
    if last then out[#out + 1] = run .. last end
    return table.concat(out, " ")
end

-- Projectiles are observed when created so the bot can read the field.
local tracked = {}
local createProjectile, createProjectileAbs = CreateProjectile, CreateProjectileAbs
local burst, burstFrame, bell = {}, -1, nil
local function remember(p, name)
    tracked[#tracked + 1] = {p = p, name = name, x = p.x, y = p.y, vx = 0, vy = 0}
    -- Group projectiles created on one frame to recognise a bell of embers.
    if frameCounter ~= burstFrame then burst, burstFrame = {}, frameCounter end
    burst[#burst + 1] = p
    return p
end

-- A bell is a ring of at least twenty embers around one point with one gap.
-- Its only safe place is inside the gap, a little way out from the centre.
local function findBell()
    if #burst < 20 then return end
    local cx, cy = 0, 0
    for _, p in ipairs(burst) do cx, cy = cx + p.x, cy + p.y end
    cx, cy = cx / #burst, cy / #burst
    local angles = {}
    for _, p in ipairs(burst) do
        local r = math.sqrt((p.x - cx) ^ 2 + (p.y - cy) ^ 2)
        if r < 10 or r > 30 then return end
        angles[#angles + 1] = math.atan(p.y - cy, p.x - cx)
    end
    table.sort(angles)
    local widest, exit = 0, 0
    for i = 1, #angles do
        local nextAngle = angles[i % #angles + 1] + (i == #angles and 2 * math.pi or 0)
        local width = nextAngle - angles[i]
        if width > widest then widest, exit = width, angles[i] + width / 2 end
    end
    -- The burst's centroid is pulled away from the gap; correct the centre.
    local shift = 18 * math.sin(widest / 2) / (math.pi - widest / 2)
    cx, cy = cx + shift * math.cos(exit), cy + shift * math.sin(exit)
    local members = {}
    for _, p in ipairs(burst) do members[p] = true end
    bell = {cx = cx, cy = cy, exit = exit, members = members, frames = 190}
    burst = {}
end
function CreateProjectile(name, ...) return remember(createProjectile(name, ...), name) end
function CreateProjectileAbs(name, ...) return remember(createProjectileAbs(name, ...), name) end

local soul, guardSide, done
local function call(event, args)
    if event == "ResolveAsgoreMagicHit" then return args[2] end
    if event == "PhaseTwoSoulCue" then
        soul = args ~= "clear" and args or nil
        if type(args) == "table" then soul = args[1] ~= "clear" and args[1] or nil end
    end
    if event == "PhaseTwoCue" and type(args) == "table" and args[1] == "shieldFlower" then guardSide = args[2] end
    if event == "BarrierTell" then
        local id = args[1]
        if id == "clear" then BarrierMode = nil
        elseif id == "cyan" or id == "orange" or id == "purple" or id == "green" or id == "yellow" or id == "blue" then
            BarrierMode, BarrierGravity = id, "down"
        elseif id == "floor" then BarrierGravity = args[2]
        elseif id == "thrust" then BarrierFacing = args[2]
        elseif id == "temper" then BarrierSoft = args[2] * 32 end
    end
end

local waveUpdate, waveCleanup
local function startWave()
    tracked, soul, guardSide, done = {}, nil, nil, false
    burst, burstFrame, bell = {}, -1, nil
    BarrierMode, BarrierFacing, BarrierSoft, BarrierGravity = nil, nil, nil, "down"
    for _, key in ipairs({"Left", "Right", "Up", "Down", "Confirm"}) do rawset(Input, key, 0) end
    Player.SetControlOverride(false)
    Player.Hurt(0, 0)
    Player.hp = startingHP
    if phaseOne then
        -- A defense starts with the heart in the middle; first-fight waves do not move it there.
        Arena.MoveToAndResize(homeArena.x, homeArena.y, homeArena.width, homeArena.height, false, true)
        Player.MoveTo(0, 0, true)
        -- The first-fight replays reseed 42 just before each practice wave (seed 1 for tridentswing).
        math.randomseed(cfg.attack == "tridentswing" and 1 or 42)
        Encounter = {attackTier = cfg.tier, campaignDifficulty = cfg.difficulty or 3,
                     asgoreTiredReprise = cfg.reprise or false, asgoreTauntedWave = cfg.taunted or false,
                     Call = call, GetVar = function() return nil end}
        dofile(UTPRModRoot .. "/Lua/Waves/ASGORE_phase1_" .. cfg.attack .. ".lua")
    elseif barrier then
        Encounter = {phaseTwoRound = cfg.round, campaignDifficulty = cfg.difficulty or 3, Call = call}
        dofile(UTPRModRoot .. "/Lua/Waves/" .. (cfg.wave == "ascended" and "ASGORE_phase3_ascended" or "ASGORE_phase3_barrier") .. ".lua")
    else
        -- A duet's tier depends on its place in its deck (Encounter Asgore.lua).
        local places = cfg.souls and {afterimage = 1, vents = 2, hedge = 3, switchback = 4, scythes = 5, fuse = 6,
                                      bloom = 7, thicket = 8, iris = 9, volley = 10, canopy = 11, weave = 12,
                                      pyre = 13, ring = 14, tempest = 15, concord = 16, finale = 16}
                       or {roots = 1, ring = 2, hedge = 3, switchback = 4, iris = 5, volley = 6}
        Encounter = {
            phaseTwoDuetIndex = cfg.index or places[cfg.pattern],
            phaseTwoPattern = cfg.pattern, phaseTwoTarget = cfg.target, phaseTwoRound = cfg.round,
            phaseTwoRepeat = cfg.reprise, phaseTwoSoulsActive = cfg.souls, phaseTwoFinalDefense = cfg.pattern == "finale",
            phaseTwoSoulLap = cfg.lap,
            campaignDifficulty = cfg.difficulty, Call = call
        }
        dofile(UTPRModRoot .. "/Lua/Waves/ASGORE_phase2_sixroots.lua")
    end
    waveUpdate, waveCleanup = Update, EndingWave
    -- A practice wave in the encounter has already advanced once when the replay
    -- reads its first input; match that, or heart-aimed shots land a frame apart.
    if phaseOne then waveUpdate() end
    local hit = OnHit
    OnHit = function(p)
        for _, item in ipairs(tracked) do
            if item.p == p then lastHit = item.name .. "/" .. tostring(p.GetVar("danger")) end
        end
        return hit(p)
    end
    if Harness then Update = Harness end
end

local function stopWave()
    if waveCleanup then waveCleanup() end
    for _, item in ipairs(tracked) do
        if item.p.isactive then item.p.Remove() end
    end
    tracked = {}
    Player.SetControlOverride(false)
    Player.sprite.color = {1, 0, 0}
    Player.sprite.rotation = 0
    Player.Hurt(0, 0)
    Player.hp = startingHP
end

function EndWave() done = true end

-------------------------------------------------------------------------------
-- The dodging bot.
local horizons = {0.04, 0.10, 0.18, 0.30, 0.45, 0.60, 0.80}
local cyan, orange = {66, 236, 255}, {255, 157, 55}
local function tinted(sprite, color)
    local c = sprite.color32
    return math.abs(c[1] - color[1]) < 4 and math.abs(c[2] - color[2]) < 4 and math.abs(c[3] - color[3]) < 4
end

local function observe()
    for i = #tracked, 1, -1 do
        local item = tracked[i]
        if not item.p.isactive then table.remove(tracked, i)
        else
            local x, y = item.p.x, item.p.y
            item.vx, item.vy = (x - item.x) * 60, (y - item.y) * 60
            item.x, item.y = x, y
        end
    end
end

-- First-fight waves mark damage with "type" (see Libraries/AsgoreDamage.lua). A fire
-- sprite without a damaging type yet is a warning: false keeps it as a softer obstacle,
-- and scenery such as gusts and guide lines is left out with nil.
local damagingTypes = {spark = true, fire = true, cinder = true, falling = true, stream = true,
                       blast = true, trident = true, heavy = true, red = true, colored = true}
local function phaseOneDanger(p, name)
    local kind = p.GetVar("type")
    if damagingTypes[kind] then return kind end
    if name == "px" or name:find("gust", 1, true) or name:find("warning", 1, true) then return nil end
    if name:find("fire", 1, true) or name:find("flame", 1, true) or name:find("ember", 1, true)
       or name:find("cinder", 1, true) or name:find("shard", 1, true) then return false end
    return nil
end

local function field()
    local result = {}
    for _, item in ipairs(tracked) do
        local p = item.p
        local sprite = p.sprite
        -- First-fight slabs such as the vise jaws collide while drawn invisible.
        local slab = phaseOne and p.GetVar("type") == "heavy"
        if (sprite.alpha > 0.04 or slab) and not item.name:find("memory", 1, true) and not item.name:find("knot", 1, true)
           and item.name ~= "ut-heart" and item.name ~= "empty" and not item.p.GetVar("barrierStroke") then
            local angle = math.rad(sprite.rotation)
            local cosine, sine = math.cos(angle), math.sin(angle)
            local width = math.abs(sprite.width * sprite.xscale)
            local height = math.abs(sprite.height * sprite.yscale)
            local offsetX = (0.5 - sprite.xpivot) * width
            local offsetY = (0.5 - sprite.ypivot) * height
            local danger = p.GetVar("danger")
            if phaseOne then danger = phaseOneDanger(p, item.name) end
            local rule = p.GetVar("soulRule") or (p.GetVar("dashFront") and "cyan") or (p.GetVar("orangeFront") and "orange")
            if not rule and tinted(sprite, cyan) then rule = "cyan" end
            if not rule and tinted(sprite, orange) then rule = "orange" end
            local live = danger ~= nil
            if phaseOne then live = danger ~= nil and danger ~= false end
            if not (phaseOne and danger == nil) then result[#result + 1] = {
                x = p.x + offsetX * cosine - offsetY * sine, y = p.y + offsetX * sine + offsetY * cosine,
                vx = item.vx, vy = item.vy, cosine = cosine, sine = sine,
                width = width / 2 + 3, height = height / 2 + 3, rule = rule, live = live,
                weight = live and 1 or 0.6, name = item.name, p = p
            } end
        end
    end
    return result
end

local function clearance(x, y, t, obstacles, ignoreRule)
    local penalty, nearest = 0, 1000
    for _, b in ipairs(obstacles) do
        if b.rule ~= ignoreRule then
            local rx, ry = x - b.x - b.vx * t, y - b.y - b.vy * t
            local dx = math.max(0, math.abs(rx * b.cosine + ry * b.sine) - b.width)
            local dy = math.max(0, math.abs(ry * b.cosine - rx * b.sine) - b.height)
            local distance = dx * dx + dy * dy
            nearest = math.min(nearest, distance)
            penalty = penalty + b.weight * math.max(0, 280 - distance) * (1.3 - t)
        end
    end
    return penalty, nearest
end

local function scoreMove(vx, vy, obstacles, ignoreRule, speedScale)
    local score = 0
    local maxX, maxY = Arena.width / 2 - 9, Arena.height / 2 - 9
    local speed = Player.speed * (speedScale or 1) / (vx ~= 0 and vy ~= 0 and math.sqrt(2) or 1)
    for _, t in ipairs(horizons) do
        local x = math.min(maxX, math.max(-maxX, Player.x + vx * speed * t))
        local y = math.min(maxY, math.max(-maxY, Player.y + vy * speed * t))
        local penalty, nearest = clearance(x, y, t, obstacles, ignoreRule)
        score = score - penalty + math.min(500, nearest) * 0.025
            - math.max(0, math.abs(x) - (maxX - 40)) * 0.15 - math.max(0, math.abs(y) - (maxY - 22)) * 0.15
    end
    return score
end

local temperature = 0.1
local direction = {0, 0}
local dashCooldown, previous = 0, ""
local purpleLatch = 0

local function keysFor(dx, dy)
    local keys = ""
    if dx < 0 then keys = keys .. "L" elseif dx > 0 then keys = keys .. "R" end
    if dy > 0 then keys = keys .. "U" elseif dy < 0 then keys = keys .. "D" end
    return keys
end

local function noise()
    return (rnd() - 0.5) * 2 * temperature * 120
end

local function steer(obstacles, ignoreRule, forbidStill)
    if frameCounter % 4 == 0 or rnd() < temperature * 0.15 then
        local best, bx, by = -math.huge, 0, 0
        for x = -1, 1 do
            for y = -1, 1 do
                local s = scoreMove(x, y, obstacles, ignoreRule) + noise()
                if x == direction[1] and y == direction[2] then s = s + 4 end
                if forbidStill then
                    local maxX, maxY = Arena.width / 2 - 9, Arena.height / 2 - 9
                    local stuck = (x == 0 or math.abs(Player.x) >= maxX - 1 and x * Player.x > 0)
                              and (y == 0 or math.abs(Player.y) >= maxY - 1 and y * Player.y > 0)
                    if stuck then s = s - 400 end
                end
                if s > best then best, bx, by = s, x, y end
            end
        end
        direction = {bx, by}
    end
    return keysFor(direction[1], direction[2])
end

-- The orange SOUL slides (Libraries/SoulSlide.lua): try each held
-- direction on the same physics and keep the one that stays clearest.
local slideMath = require("SoulSlide")
local heartVX, heartVY = 0, 0
local slideHorizons = {3, 6, 11, 18, 27, 36, 48}
local function orangePolicy(obstacles)
    if frameCounter % 3 == 0 or rnd() < temperature * 0.15 then
        local best, bx, by = -math.huge, 0, 0
        for ix = -1, 1 do
            for iy = -1, 1 do
                local x, y, vx, vy = Player.x, Player.y, heartVX, heartVY
                local score, step = 0, 0
                for _, frames in ipairs(slideHorizons) do
                    while step < frames do
                        x, y, vx, vy = slideMath.step(x, y, vx, vy, ix, iy, 1 / 60)
                        step = step + 1
                    end
                    local penalty, nearest = clearance(x, y, frames / 60, obstacles)
                    score = score - penalty + math.min(500, nearest) * 0.025
                end
                score = score + noise()
                if ix == direction[1] and iy == direction[2] then score = score + 4 end
                if score > best then best, bx, by = score, ix, iy end
            end
        end
        direction = {bx, by}
    end
    return keysFor(direction[1], direction[2])
end

local function cyanPolicy(obstacles)
    dashCooldown = math.max(0, dashCooldown - 1)
    local keys = steer(obstacles, nil, false)
    if dashCooldown > 0 then return keys end
    -- Dash when a cyan front or ring is about to reach the heart.
    local trigger = 10 + rnd() * 22 * (0.5 + temperature)
    for _, b in ipairs(obstacles) do
        if b.rule == "cyan" and b.live then
            local _, nearest = clearance(Player.x, Player.y, 0.05, {b})
            if nearest <= trigger * trigger * 0.25 then
                -- Pick the landing spot that is clearest of everything except cyan.
                local best, bk = -math.huge, ""
                local speed = math.sqrt(b.vx * b.vx + b.vy * b.vy)
                for x = -1, 1 do
                    for y = -1, 1 do
                        local crosses = speed < 40 or x * b.vx + y * b.vy < -0.3 * speed or (x == 0 and y == 0)
                        if crosses then
                            local s = scoreMove(x, y, obstacles, "cyan", 2.2) + noise()
                            if s > best then best, bk = s, keysFor(x, y) end
                        end
                    end
                end
                dashCooldown = 40
                return bk .. "Z"
            end
        end
    end
    return keys
end

local function purplePolicy(obstacles)
    local rails = {}
    for _, item in ipairs(tracked) do
        local p = item.p
        if p.isactive and item.name == "px" then
            local c = p.sprite.color32
            if (c[1] == 108 and c[2] == 48) or (c[1] == 109 and c[2] == 75) then rails[#rails + 1] = p.y end
        end
    end
    table.sort(rails)
    local horizontal = steer(obstacles, nil, false):gsub("[UD]", "")
    if #rails < 2 then return horizontal end
    purpleLatch = math.max(0, purpleLatch - 1)
    if purpleLatch > 0 then return horizontal end
    local best, target = -math.huge, Player.y
    for _, y in ipairs(rails) do
        local s = 0
        for _, t in ipairs(horizons) do
            local penalty = clearance(Player.x, y, t + 0.12, obstacles)
            s = s - penalty
        end
        s = s - math.abs(y - Player.y) * 0.4 + noise()
        if s > best then best, target = s, y end
    end
    if math.abs(target - Player.y) > 6 then
        purpleLatch = 6
        return horizontal .. (target > Player.y and "U" or "D")
    end
    return horizontal
end

-- Nothing parries the blue SOUL's trident: once the king's eye flashes it has
-- locked, so step out of the column it points down, towards the roomier side.
local blueAway, eyeFlashAt
local blueTap = 0 -- frames left in a short hop over the floor fire
local playSound = Audio.PlaySound
Audio.PlaySound = function(name, ...)
    if name == "eyeflash" then eyeFlashAt = frameCounter end
    return playSound(name, ...)
end
-- along: the heart's coordinate along the floor; room: how far it may go;
-- plus and minus: the keys that move it along. By default the floor is the bottom.
local function stepAway(columnX, reach, along, room, plus, minus)
    along, room = along or Player.x, room or Arena.width / 2 - 10
    local offset = along - columnX
    if math.abs(offset) >= reach then return "" end
    if not blueAway then
        blueAway = offset >= 0 and 1 or -1
        if along + blueAway * reach > room or along + blueAway * reach < -room then blueAway = -blueAway end
    end
    -- Turn back at a wall rather than pin the heart against it.
    if along * blueAway >= room then blueAway = -blueAway end
    return blueAway > 0 and (plus or "R") or (minus or "L")
end

-- The barrier's floors (Libraries/BarrierForge.lua): the jump key, the unit
-- vector away from the floor, and the keys that move along it.
local barrierFloors = {
    down = {jump = "U", ax = 0, ay = 1, plus = "R", minus = "L"},
    up = {jump = "D", ax = 0, ay = -1, plus = "R", minus = "L"},
    left = {jump = "R", ax = 1, ay = 0, plus = "U", minus = "D"},
    right = {jump = "L", ax = -1, ay = 0, plus = "U", minus = "D"}
}
local floorGlow = {37, 89, 255}

local function bluePolicy(obstacles)
    local keys = ""
    local away = ""
    -- In the duet the king can move the floor to the ceiling; then the seeds
    -- roll along the heart's floor and Down hops them.
    local ceiling = not barrier and require("bluesoul").Dir() == "up"
    local floorSign = ceiling and 1 or -1
    for _, item in ipairs(tracked) do
        local p = item.p
        -- Phase two's tracked trident: the eye flash lasts about 40 frames, so
        -- step out of the column shortly before the blade drops.
        local sinceFlash = eyeFlashAt and frameCounter - eyeFlashAt
        if p.isactive and item.name == "asgore_phase1/attack/trident_horizontal" and p.sprite.alpha > 0
           and math.abs(p.sprite.rotation - 270) < 1 and sinceFlash and sinceFlash >= 26 and sinceFlash < 60 then
            away = stepAway(p.absx - (Player.absx - Player.x), 34)
        end
        local hazard = item.name == (ceiling and "asgore_phase2/strikes/seed0" or "hitbox_fire")
        if p.isactive and hazard and math.abs(p.y - Player.y) < 14 and blueTap == 0
           and not barrier and Player.y * floorSign >= Arena.height / 2 - 10 then
            -- Hop by the time the ember needs to reach the heart, moving or not.
            local ahead = (p.x - Player.x) * (item.vx > 0 and -1 or 1)
            local closing = math.max(60, math.abs(item.vx) - (item.vx > 0 and 1 or -1) * heartVX) / 60
            local frames = ahead / closing
            if frames > -1 and frames < 8 + rnd() * 4 * temperature then blueTap = 5 end
        end
    end
    -- A short hop: five frames away from the floor clear the fire without
    -- reaching the other edge.
    if blueTap > 0 then
        blueTap = blueTap - 1
        keys = keys .. (ceiling and "D" or "U")
    end
    -- Barrier rails roll along the floor; the falling blade comes down the
    -- steel guide at the takeoff mark.
    local plus, minus = "R", "L"
    if barrier then
        local rule = barrierFloors[BarrierGravity or "down"]
        local across = rule.ax ~= 0
        local along = across and Player.y or Player.x
        local room = (across and Arena.height or Arena.width) / 2 - 10
        local height = across and Player.x * rule.ax or Player.y * rule.ay
        local grounded = height <= -(across and 129 or 63) + 1
        plus, minus = rule.plus, rule.minus
        for _, b in ipairs(obstacles) do
            local u, vu = across and b.y or b.x, across and b.vy or b.vx
            if b.live and b.name:find("firewall_lip", 1, true) then
                local ahead = (u - along) * (vu > 0 and -1 or 1)
                if ahead > -4 and ahead < 40 + rnd() * 20 and grounded and previous:find(rule.jump, 1, true) == nil then
                    keys = keys .. rule.jump
                end
            end
            local guide = b.name == "px" and not tinted(b.p.sprite, floorGlow)
                          and (across and b.width > 60 and b.height < 6 or not across and b.height > 60 and b.width < 6)
            if guide then away = stepAway(u, 30, along, room, plus, minus) end
            if b.live and b.name:find("kiln_trident", 1, true) then away = stepAway(u, 30, along, room, plus, minus) end
        end
    end
    if away == "" then blueAway = nil end
    keys = keys .. away
    if away == "" and rnd() < temperature * 0.1 then keys = keys .. (rnd() < 0.5 and minus or plus) end
    return keys
end

local function stroke()
    -- Whole-box strokes after the eye flash: cyan spares a still heart, orange a moving one.
    for _, item in ipairs(tracked) do
        local p = item.p
        if p.isactive then
            local kind = p.GetVar("barrierStroke")
            if kind then return kind end
        end
    end
end

-- Barrier fire rain: rows of embers fall with one dark column. Stay low and
-- slide under the gap of the next row that has not passed the heart yet.
local function rainPolicy()
    local rows = {}
    for _, item in ipairs(tracked) do
        local p = item.p
        if p.isactive and barrier and item.name == "asgore_phase2/strikes/ember0" and item.vy < -100
           and math.abs(item.vx) < 1 then
            local key = math.floor(p.y / 8 + 0.5)
            rows[key] = rows[key] or {y = p.y, xs = {}}
            rows[key].xs[#rows[key].xs + 1] = p.x
        end
    end
    local target
    for _, row in pairs(rows) do
        if #row.xs >= 6 and row.y > Player.y - 14 and (not target or row.y < target.y) then target = row end
    end
    if not target then return nil end
    table.sort(target.xs)
    local widest, gapX, previousX = -1, 0, -146
    for _, x in ipairs(target.xs) do
        if x - previousX > widest then widest, gapX = x - previousX, (x + previousX) / 2 end
        previousX = x
    end
    if 146 - previousX > widest then gapX = (146 + previousX) / 2 end
    local dx, dy = gapX - Player.x, -46 - Player.y
    return keysFor(math.abs(dx) > 2 and dx or 0, math.abs(dy) > 3 and dy or 0)
end

local function policy()
    observe()
    local obstacles = field()
    -- The blue SOUL's platforming (Lua/Libraries/BluePlatforms.lua) has its own
    -- planner in route_platforms.lua; wrappers that concatenate it define
    -- RoutePlatforms. It returns nil while no platforming runs.
    if RoutePlatforms then
        local platforming = RoutePlatforms{lib = require("BluePlatforms"), rnd = rnd, temperature = temperature}
        if platforming then return platforming end
    end
    local flash = stroke()
    if flash == "still" then return "" end
    findBell()
    if bell then
        bell.frames = bell.frames - 1
        if bell.frames <= 0 then bell = nil
        else
            -- Pick the clearest spot inside the gap, then steer there around
            -- whatever else is on the field (roots often cross the same gap).
            local others = {}
            for _, b in ipairs(obstacles) do
                if not bell.members[b.p] then others[#others + 1] = b end
            end
            local maxX, maxY = Arena.width / 2 - 10, Arena.height / 2 - 10
            if not bell.tx or frameCounter % 6 == 0 then
                local best = -math.huge
                for _, d in ipairs({28, 36, 44, 54, 64}) do
                    for _, off in ipairs({-0.35, 0, 0.35}) do
                        local x = math.max(-maxX, math.min(maxX, bell.cx + d * math.cos(bell.exit + off)))
                        local y = math.max(-maxY, math.min(maxY, bell.cy + d * math.sin(bell.exit + off)))
                        local penalty, nearest = clearance(x, y, 0.3, others)
                        local score = -penalty + math.min(500, nearest) * 0.05 - d * 0.2 + noise() * 0.2
                        if score > best then best, bell.tx, bell.ty = score, x, y end
                    end
                end
            end
            local bestScore, keys = -math.huge, ""
            for x = -1, 1 do
                for y = -1, 1 do
                    local step = Player.speed * 0.25
                    local nx, ny = Player.x + x * step, Player.y + y * step
                    local score = scoreMove(x, y, others) + noise()
                        - math.sqrt((nx - bell.tx) ^ 2 + (ny - bell.ty) ^ 2) * 4
                    if score > bestScore then bestScore, keys = score, keysFor(x, y) end
                end
            end
            return keys
        end
    end
    -- cfg.guide(frame) may return a point to drift towards while dodging,
    -- for waves whose safe spot the bot cannot read from the field alone.
    local tx, ty = nil, nil
    if cfg.guide then tx, ty = cfg.guide(frameCounter) end
    if tx then
        local bestScore, keys = -math.huge, ""
        for x = -1, 1 do
            for y = -1, 1 do
                local step = Player.speed * 0.25
                local nx, ny = Player.x + x * step, Player.y + y * step
                local score = scoreMove(x, y, obstacles) + noise()
                    - math.sqrt((nx - tx) ^ 2 + (ny - (ty or Player.y)) ^ 2) * (cfg.guideWeight or 4)
                if score > bestScore then bestScore, keys = score, keysFor(x, y) end
            end
        end
        return keys
    end
    local mode = soul
    if barrier then mode = BarrierMode end
    if barrier and not mode then
        local keys = rainPolicy()
        if keys then return keys end
    end
    if mode == "cyan" then return cyanPolicy(obstacles) end
    if mode == "orange" then return orangePolicy(obstacles) end
    if mode == "orange" or flash == "move" then return steer(obstacles, "orange", true) end
    if mode == "green" then
        -- Guard the side of the next contact: stems and red tridents strike from
        -- where they appear, yellow tridents from the opposite side.
        local side, soonest = guardSide or BarrierFacing, math.huge
        for _, item in ipairs(tracked) do
            local p = item.p
            if p.isactive then
                local at, guarded = p.GetVar("shieldAt"), p.GetVar("shieldSide")
                if at and guarded and at >= Time.time - 0.02 and at < soonest then side, soonest = guarded, at end
            end
        end
        return side and ({"R", "U", "L", "D"})[side] or ""
    end
    if mode == "purple" then return purplePolicy(obstacles) end
    if mode == "blue" then return bluePolicy(obstacles) end
    if mode == "yellow" and barrier and BarrierSoft then
        -- Stand low under the white-hot blade and keep firing at it.
        local dx = BarrierSoft - Player.x
        local keys = keysFor(math.abs(dx) > 3 and dx or 0, Player.y > -48 and -1 or 0)
        return keys .. "Z"
    end
    if mode == "yellow" then
        local keys = steer(obstacles, nil, false)
        return keys .. "Z"
    end
    return steer(obstacles, nil, false)
end

-------------------------------------------------------------------------------
-- Search loop.
local committed = expand(cfg.old)
if cfg.trim then for i = #committed, cfg.trim + 1, -1 do committed[i] = nil end end
local trial, attempts, best, stuck = {}, 0, 0, 0
local bestTrial = {}
local maxAttempts = cfg.attempts or 4000
frameCounter = 0

local soulFloor
local warpFrames = cfg.warp and expand(cfg.warpRoute)
local warpAt, warpLast, warpPrevious, warpBlue
local warpFrom = 0 -- the first frame on which the recording may drive again
local function resetWarp()
    -- warpLead runs the recording that many frames early: resumes land on other
    -- frames at the new clock, and some old dodges had a single frame to spare.
    warpAt, warpLast, warpPrevious, warpBlue = 1 - (cfg.warp or 0) + (cfg.warpLead or 0), 0, "", false
end
resetWarp()
-- Advances the recording by one frame and returns its keys for that frame.
local function warpKeys()
    if (soul == "blue") ~= warpBlue then
        warpBlue = soul == "blue"
        -- Real-time episodes start on a whole recorded frame.
        if warpBlue then warpAt = math.floor(warpAt + 1e-9) + (cfg.blueShift or 0) end
    end
    warpAt = warpAt + (soul == "blue" and 1 or cfg.warp)
    local k = math.floor(warpAt + 1e-9)
    if k > #warpFrames then return nil end
    if k > warpLast then
        warpLast, warpPrevious = k, warpFrames[k]
        return warpPrevious
    end
    -- Keep held buttons whose release and press would count as a new action.
    local keep = soul == "purple" and "UDZ" or "Z"
    return (warpPrevious:gsub("[^" .. keep .. "]", ""))
end

local function apply(keys)
    for _, letter in ipairs(keysOrder) do
        local held = keys:find(letter, 1, true)
        local was = previous:find(letter, 1, true)
        rawset(Input, keyNames[letter], held and (was and 2 or 1) or (was and -1 or 0))
    end
    previous = keys
end

local function restart()
    stopWave()
    attempts = attempts + 1
    assert(attempts <= maxAttempts, ("no route after %d attempts; best frame %d"):format(attempts, best))
    trial, frameCounter, previous, dashCooldown, purpleLatch, direction = {}, 0, "", 0, 0, {0, 0}
    blueAway, eyeFlashAt, blueTap = nil, nil, 0
    resetWarp()
    startWave()
end

local lastHit
local function culprit()
    local best, name = math.huge, "nothing"
    for _, b in ipairs(field()) do
        if b.live then
            local _, d = clearance(Player.x, Player.y, 0, {b})
            if d < best then best, name = d, b.name .. "/" .. tostring(b.rule) end
        end
    end
    return name .. (" %.0f"):format(math.sqrt(best))
end
local function fail(frame)
    lastHit = culprit()
    if frame > best then
        best, stuck, bestTrial = frame, 0, {}
        for i = 1, #trial do bestTrial[i] = trial[i] end
    else stuck = stuck + 1 end
    warpFrom = best + (cfg.rejoin or 45) + stuck * 8
    if stuck > (cfg.warpPatience or 120) then warpFrames = nil end
    -- Branch again from the furthest attempt, a little earlier each time it fails.
    temperature = math.min(1.2, 0.08 + 0.05 * stuck)
    local back = math.min(cfg.maxBack or 420, math.floor((cfg.back or 18) * (1 + stuck * 0.22)))
    -- floorAtSoul = "blue" never backs up past the frame that SOUL first took the heart.
    local keep = math.max(cfg.floor or 0, soulFloor or 0, best - back)
    committed = {}
    for i = 1, math.min(keep, #bestTrial) do committed[i] = bestTrial[i] end
    if attempts % 25 == 0 or cfg.verbose then
        print(("attempt %d: hit at %d by %s at %.0f,%.0f in %s (best %d), keeping %d"):format(attempts, frame,
              tostring(lastHit), Player.x, Player.y, tostring(soul or BarrierMode), best, keep))
    end
    restart()
end

startWave()
function Harness()
    frameCounter = frameCounter + 1
    local keys
    if cfg.floorAtSoul and soul == cfg.floorAtSoul and not soulFloor then soulFloor = frameCounter - 2 end
    local recorded = warpFrames and warpKeys()
    if frameCounter <= #committed then
        observe()
        keys = committed[frameCounter]
        if keys:find("Z", 1, true) then dashCooldown = 40 end
    elseif recorded and frameCounter >= warpFrom then
        observe()
        keys = recorded
        if keys:find("Z", 1, true) then dashCooldown = 40 end
    else
        keys = policy()
    end
    trial[frameCounter] = keys
    apply(keys)
    local fromX, fromY = Player.x, Player.y
    waveUpdate()
    heartVX, heartVY = (Player.x - fromX) * 60, (Player.y - fromY) * 60
    if Player.hp < startingHP or Player.isHurting then
        fail(frameCounter)
        return
    end
    -- cfg.margin: a route that grazes a live hazard by fewer pixels than this
    -- counts as hit. The encounter checks contact a frame apart from battle
    -- mode, so a tight graze recorded here can land in the real fight.
    if cfg.margin then
        observe()
        for _, b in ipairs(field()) do
            if b.live then
                local _, distance = clearance(Player.x, Player.y, 0, {b})
                if distance < cfg.margin * cfg.margin then
                    fail(frameCounter)
                    return
                end
            end
        end
    end
    if done then
        local route = compress(trial)
        print(("ROUTE %s %s after %d attempts, %d frames:"):format(cfg.pattern or cfg.attack or ("barrier" .. cfg.round),
              cfg.target or "", attempts + 1, frameCounter))
        print("ROUTE: " .. route)
        stopWave()
        nativeEnd()
    end
end
Update = Harness
