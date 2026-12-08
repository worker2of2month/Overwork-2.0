-- Plans the blue SOUL's platforming (Lua/Libraries/BluePlatforms.lua) for the
-- route search. Every few frames it plays a set of short plans ahead on
-- copies of the attack's state, with the library's own step, and keeps the
-- one that stays clear of the roots and the trident and ends on the vine with
-- the most ride left. A second, shorter look from where each good plan ends
-- keeps it from walking into a corner with no vine to jump to.
--
-- The file returns one function:
--   keys = RoutePlatforms{lib = require("BluePlatforms"), rnd = rnd, temperature = temperature}
-- which gives the keys for this frame ("L", "R", "U", "D") or nil while no
-- platforming runs. rnd and temperature come from the search: the hotter it
-- is, the more the bot strays from its best plan, so retries find new ways.
-- Like route_search.lua it is concatenated into the wrapper, since dofile only
-- reads the mod's Lua folders.

local dt = 1 / 60
local horizon = 80        -- frames each plan is played ahead (1.33 s)
local followFrames = 60   -- frames of the second look
local followCount = 8     -- plans that get a second look
local replanEvery = 4
local margin = 1.5        -- px kept from hazards: the engine tests contact a frame later

-- A jump plan walks d1 until frame k, presses jump there and holds it `hold`
-- frames, steers d2 until it lands, then settles on the vine. A walking plan
-- walks d1 for `walk` frames, then settles; it keeps holding a jump already
-- rising.
local plans = {}
for _, d1 in ipairs({-1, 0, 1}) do
    for _, k in ipairs({0, 6, 14, 26}) do
        for _, hold in ipairs({3, 9, 24}) do
            for _, d2 in ipairs({-1, 0, 1}) do plans[#plans + 1] = {d1 = d1, k = k, hold = hold, d2 = d2} end
        end
    end
    for _, walk in ipairs({4, 14, 40}) do plans[#plans + 1] = {d1 = d1, walk = walk} end
end
local follows = {{d1 = 0, walk = 0}, {d1 = -1, walk = 20}, {d1 = 1, walk = 20}}
for _, d in ipairs({-1, 1}) do
    for _, k in ipairs({0, 20}) do follows[#follows + 1] = {d1 = d, k = k, hold = 24, d2 = d} end
end

local function carrier(s)
    local id = s.heart.on
    if type(id) ~= "number" then return end
    for _, p in ipairs(s.platforms) do
        if p.id == id then return p end
    end
end

-- Stay near the middle of the vine under the heart.
local function settle(s)
    local p = carrier(s)
    if not p then return 0 end
    local dx = p.x - s.heart.x
    return math.abs(dx) > 3 and (dx > 0 and 1 or -1) or 0
end

local function act(plan, f, s)
    local h = s.heart
    local d, jump
    if plan.k then
        if f < plan.k then d = plan.d1
        else
            jump = f < plan.k + plan.hold
            d = (f > plan.k and h.on) and settle(s) or plan.d2
        end
    else
        d = f < plan.walk and plan.d1 or settle(s)
        jump = not h.on and h.vh > 0 and (h.heldU or h.heldD)
    end
    local up = s.gravity ~= "up"
    return {l = d < 0, r = d > 0, u = jump and up or false, d = jump and not up or false}
end

local function letters(keys)
    return (keys.l and "L" or "") .. (keys.r and "R" or "") .. (keys.u and "U" or "") .. (keys.d and "D" or "")
end

-- Seconds before the vine under the heart carries it into a wall, at most 3.
local function rideLeft(s, p)
    local room = s.W / 2 - 8
    local edge = p.w / 2 + 3
    if p.speed < 0 then return math.min(3, (p.x + edge + room) / -p.speed) end
    if p.speed > 0 then return math.min(3, (room - p.x + edge) / p.speed) end
    return 3
end

-- How good a place the plan ends in.
local function value(s)
    local h = s.heart
    local score = -math.abs(h.x) * 0.5
    local p = carrier(s)
    if p then score = score + rideLeft(s, p) * 300
    elseif h.on == "floor" then score = score - 3000
    else score = score - 200 end
    local t = s.trident
    if t.phase == "locked" and math.abs(h.x - t.x) < 18 then score = score - 1500 end
    return score
end

local function play(lib, s, plan, frames)
    local c = lib.copy(s)
    for f = 0, frames - 1 do
        lib.step(c, act(plan, f, c), dt)
        if lib.hazard(c, margin) then return c, f end
    end
    return c
end

local function judge(c, hitAt)
    if hitAt then return -100000 + hitAt * 1000 end
    return value(c)
end

local current, frame, instance

return function(env)
    local lib = env.lib
    local P = lib and lib.active
    if not P then
        instance = nil
        return nil
    end
    local s = P.state
    local rnd = env.rnd or math.random
    if P ~= instance then instance, current, frame = P, nil, 0 end
    if not current or frame >= replanEvery then
        local scored = {}
        for i, plan in ipairs(plans) do
            local c, hitAt = play(lib, s, plan, horizon)
            local score = judge(c, hitAt) + (rnd() - 0.5) * (env.temperature or 0) * 600
            if plan == current then score = score + 40 end
            -- Hop only when it helps: a route with fewer jumps reads better.
            if plan.k then score = score - 25 end
            scored[i] = {plan = plan, score = score, ending = not hitAt and c}
        end
        table.sort(scored, function(a, b) return a.score > b.score end)
        -- Only the plans that had the second look compete from here.
        for i = #scored, followCount + 1, -1 do scored[i] = nil end
        for i = 1, #scored do
            local entry = scored[i]
            if entry.ending then
                local best = -math.huge
                for _, follow in ipairs(follows) do
                    local c, hitAt = play(lib, entry.ending, follow, followFrames)
                    best = math.max(best, judge(c, hitAt))
                end
                entry.score = entry.score + 0.7 * best
            end
        end
        table.sort(scored, function(a, b) return a.score > b.score end)
        current, frame = scored[1].plan, 0
    end
    local keys = act(current, frame, s)
    frame = frame + 1
    return letters(keys)
end
