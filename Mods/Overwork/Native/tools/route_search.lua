-- Finds a no-damage input route for one phase-two or barrier defense.
-- Run in battle mode with a wrapper that defines SEARCH, for example:
--   SEARCH = {wave="sixroots", pattern="echo", target="king", round=16, reprise=true,
--             souls=true, old="<previous route>", seed=1}
--   dofile(UTPRModRoot .. "/Native/tools/route_search.lua")
-- The wave is restarted in place after every hit. The old route is replayed
-- until its first hit; from a little earlier on, a dodging bot with growing
-- randomness takes over and backtracks whenever it is hit again.
-- Prints "ROUTE: <tokens>" in the format read by tests/asgore_nohit_input.lua.
local cfg = assert(SEARCH, "define SEARCH before running the route search")
local keysOrder = {"L", "R", "U", "D", "Z"}
local keyNames = {L="Left", R="Right", U="Up", D="Down", Z="Confirm"}
local nativeEnd = EndWave
local startingHP = Player.hp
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
local function remember(p, name)
    tracked[#tracked + 1] = {p = p, name = name, x = p.x, y = p.y, vx = 0, vy = 0}
    return p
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
            BarrierMode = id
        elseif id == "thrust" then BarrierFacing = args[2]
        elseif id == "temper" then BarrierSoft = args[2] * 32
        elseif id:match("^gate%d+$") then
            local gate = require("BarrierScores").scores[cfg.round][4][tonumber(id:sub(5))]
            BarrierGate = {x = gate[1], y = gate[2], frames = 140}
        elseif id == "still" or id == "move" or id == "recall" then BarrierGate = nil end
    end
end

local waveUpdate, waveCleanup
local function startWave()
    tracked, soul, guardSide, done = {}, nil, nil, false
    BarrierMode, BarrierFacing, BarrierGate, BarrierSoft = nil, nil, nil, nil
    for _, key in ipairs({"Left", "Right", "Up", "Down", "Confirm"}) do rawset(Input, key, 0) end
    Player.SetControlOverride(false)
    Player.Hurt(0, 0)
    Player.hp = startingHP
    if cfg.wave == "barrier" then
        Encounter = {phaseTwoRound = cfg.round, campaignDifficulty = cfg.difficulty or 3, Call = call}
        dofile(UTPRModRoot .. "/Lua/Waves/ASGORE_phase3_barrier.lua")
    else
        Encounter = {
            phaseTwoPattern = cfg.pattern, phaseTwoTarget = cfg.target, phaseTwoRound = cfg.round,
            phaseTwoRepeat = cfg.reprise, phaseTwoSoulsActive = cfg.souls, phaseTwoFinalDefense = cfg.pattern == "finale",
            campaignDifficulty = cfg.difficulty, Call = call
        }
        dofile(UTPRModRoot .. "/Lua/Waves/ASGORE_phase2_sixroots.lua")
    end
    waveUpdate, waveCleanup = Update, EndingWave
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
local horizons = {0.04, 0.10, 0.18, 0.30, 0.45, 0.60}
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

local function field()
    local result = {}
    for _, item in ipairs(tracked) do
        local p = item.p
        local sprite = p.sprite
        if sprite.alpha > 0.04 and not item.name:find("memory", 1, true) and not item.name:find("knot", 1, true)
           and item.name ~= "ut-heart" and item.name ~= "empty" and not item.p.GetVar("barrierStroke") then
            local angle = math.rad(sprite.rotation)
            local cosine, sine = math.cos(angle), math.sin(angle)
            local width = math.abs(sprite.width * sprite.xscale)
            local height = math.abs(sprite.height * sprite.yscale)
            local offsetX = (0.5 - sprite.xpivot) * width
            local offsetY = (0.5 - sprite.ypivot) * height
            local danger = p.GetVar("danger")
            local rule = p.GetVar("soulRule") or (p.GetVar("dashFront") and "cyan") or (p.GetVar("orangeFront") and "orange")
            if not rule and tinted(sprite, cyan) then rule = "cyan" end
            if not rule and tinted(sprite, orange) then rule = "orange" end
            local live = danger ~= nil
            result[#result + 1] = {
                x = p.x + offsetX * cosine - offsetY * sine, y = p.y + offsetX * sine + offsetY * cosine,
                vx = item.vx, vy = item.vy, cosine = cosine, sine = sine,
                width = width / 2 + 3, height = height / 2 + 3, rule = rule, live = live,
                weight = live and 1 or 0.6, name = item.name, p = p
            }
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
                dashCooldown = 38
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

local function bluePolicy(obstacles)
    local keys = ""
    for _, item in ipairs(tracked) do
        local p = item.p
        if p.isactive and item.name == "asgore_phase1/attack/trident_horizontal" then
            local c = p.sprite.color32
            if c[3] > c[1] and c[1] < 180 and p.sprite.alpha > 0 and previous:find("Z", 1, true) == nil then keys = "Z" end
        end
        if p.isactive and item.name == "hitbox_fire" then
            local ahead = (p.x - Player.x) * (item.vx > 0 and -1 or 1)
            if ahead > -6 and ahead < 34 + rnd() * 30 * temperature and math.abs(p.y - Player.y) < 14 then keys = keys .. "U" end
        end
    end
    -- Barrier rails roll along the floor; the falling blade is parried.
    if cfg.wave == "barrier" then
        for _, b in ipairs(obstacles) do
            if b.live and b.name:find("firewall_lip", 1, true) then
                local ahead = (b.x - Player.x) * (b.vx > 0 and -1 or 1)
                if ahead > -4 and ahead < 40 + rnd() * 20 and Player.y <= -62 and previous:find("U", 1, true) == nil then keys = keys .. "U" end
            end
            if b.live and b.name:find("kiln_trident", 1, true) and b.p.GetVar("parryable")
               and previous:find("Z", 1, true) == nil and rnd() < 0.5 + temperature then keys = keys .. "Z" end
        end
    end
    if rnd() < temperature * 0.1 then keys = keys .. (rnd() < 0.5 and "L" or "R") end
    return keys
end

local function stroke()
    -- Whole-box flashes: teal spares a still heart, amber a moving one.
    for _, item in ipairs(tracked) do
        local p = item.p
        if p.isactive then
            local kind = p.GetVar("barrierStroke")
            if kind then return kind end
        end
    end
end

local function policy()
    observe()
    local obstacles = field()
    local flash = stroke()
    if flash == "still" then return "" end
    if BarrierGate then
        -- Walk into the opening where both combs leave a gap.
        BarrierGate.frames = BarrierGate.frames - 1
        if BarrierGate.frames <= 0 then BarrierGate = nil
        else
            local worldShift = 0
            local dx, dy = BarrierGate.x + worldShift - Player.x, BarrierGate.y - Player.y
            return keysFor(math.abs(dx) > 1.5 and dx or 0, math.abs(dy) > 1.5 and dy or 0)
        end
    end
    local mode = soul
    if cfg.wave == "barrier" then mode = BarrierMode end
    if mode == "cyan" then return cyanPolicy(obstacles) end
    if mode == "orange" or flash == "move" then return steer(obstacles, "orange", true) end
    if mode == "green" then
        local side = guardSide or BarrierFacing
        return side and ({"R", "U", "L", "D"})[side] or ""
    end
    if mode == "purple" then return purplePolicy(obstacles) end
    if mode == "blue" then return bluePolicy(obstacles) end
    if mode == "yellow" and cfg.wave == "barrier" and BarrierSoft then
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
    -- Branch again from the furthest attempt, a little earlier each time it fails.
    temperature = math.min(1.2, 0.08 + 0.05 * stuck)
    local back = math.min(cfg.maxBack or 420, math.floor((cfg.back or 18) * (1 + stuck * 0.22)))
    local keep = math.max(cfg.floor or 0, best - back)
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
    if frameCounter <= #committed then
        observe()
        keys = committed[frameCounter]
        if keys:find("Z", 1, true) then dashCooldown = 38 end
    else
        keys = policy()
    end
    trial[frameCounter] = keys
    apply(keys)
    waveUpdate()
    if Player.hp < startingHP or Player.isHurting then
        fail(frameCounter)
        return
    end
    if done then
        local route = compress(trial)
        print(("ROUTE %s %s after %d attempts, %d frames:"):format(cfg.pattern or ("barrier" .. cfg.round),
              cfg.target or "", attempts + 1, frameCounter))
        print("ROUTE: " .. route)
        stopWave()
        nativeEnd()
    end
end
Update = Harness
