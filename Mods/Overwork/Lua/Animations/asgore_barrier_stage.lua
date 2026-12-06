-- The barrier chamber: light field, floor shadow, Asgore and the six SOULs.
-- In phase 3.0 the SOULs float in their capsules with the same bob as in phase
-- two. In phase 3.5 they burn in the king's breastplate and a glow travels
-- round the six hearts. Whenever the king uses a SOUL's power he sinks into a
-- dark silhouette, his eye flashes in that SOUL's colour, and the SOUL leaves
-- its place to circle him until the power ends.
local absorb = require("Animations/asgore_soul_absorption")
local chestOffsets = require("Animations/asgore_ascended_chest")
-- Capsule order follows the art: cyan, orange, blue | purple, green, yellow.
local capsuleX = {34, 80, 126, 606, 560, 514}
local capsuleRise = {0, 8, 16, 0, 8, 16}
local colorIndex = {cyan = 1, orange = 2, blue = 3, purple = 4, green = 5, yellow = 6}
-- Vertical offsets in source pixels. Hold the extremes as each SOUL changes direction.
local soulOffsets = {0, 1, 2, 3, 3, 3, 2, 1, 0, -1, -2, -3, -3, -3, -2, -1}
local bobCel = 0.25
local flight, homeFlight = 0.40, 0.34

local function ease(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

-- floorY: the line Asgore and the capsules stand on. kingX: left edge of a phase-two cel.
return function(floorY, kingX)
    local stage = {}
    local updateBarrier = require("Animations/asgore_phase_three_barrier")()
    local shadow = CreateSprite("asgore_phase3/ground-shadow", "BelowArena")
    shadow.Scale(2, 2)
    shadow.MoveTo(kingX + 176, floorY + 4)
    local king = require("Animations/asgore_barrier_king")(kingX, floorY)
    stage.king = king

    local souls, positions, hearts, capsules = {}, {}, {}, {}
    for i = 1, 6 do
        local x, y = capsuleX[i], floorY + capsuleRise[i]
        local base = ("asgore_phase2/capsules/%03d"):format(i - 1)
        local cels = {}
        -- Start each SOUL at a different point of the bob so the six don't move in lockstep.
        for k = 1, #soulOffsets do
            local offset = soulOffsets[(k + i * 5 - 1) % #soulOffsets + 1]
            cels[k] = offset == 0 and base or base .. "_" .. offset
        end
        local glass = CreateSprite(base, "BelowArena")
        glass.SetPivot(0.5, 0)
        glass.Scale(2, 2)
        glass.MoveTo(x, y)
        glass.SetAnimation(cels, bobCel)
        local heart = CreateSprite("asgore_phase3/absorb/soul-" .. (i - 1), "BelowArena")
        heart.Scale(2, 2)
        heart.alpha = 0
        -- In phase 3.5 a SOUL that is out leaves this dark socket in the breastplate.
        local socket = CreateSprite("px", "BelowArena")
        socket.Scale(10 / socket.width, 8 / socket.height)
        socket.color32 = {0, 0, 0}
        socket.alpha = 0
        local glow = CreateSprite("asgore_phase3/absorb/soul-" .. (i - 1), "BelowArena")
        glow.alpha = 0
        souls[i] = {glass = glass, heart = heart, glow = glow, socket = socket, cels = cels, base = base, x = x, y = y,
                    state = "home"}
        capsules[i], hearts[i], positions[i] = glass, heart, {x, y}
    end
    stage.capsules = capsules

    -- Current bob of a capsule's SOUL in screen pixels above its rest, read from the cel name.
    local function bob(soul)
        return 2 * (tonumber(soul.glass.spritename:match("_(%-?%d)$")) or 0)
    end
    local function homeOf(soul)
        return soul.x - 1, soul.y + 36
    end
    -- Where a SOUL sits on the ascended king this frame.
    local function chestHeart(i)
        local cel = king.sprite.spritename:match("ascended/(.+)$")
        local offset = cel and chestOffsets[cel] or {0, 0}
        local k, row = (i - 1) % 3, math.floor((i - 1) / 3)
        return kingX + 167 + 14 * k + offset[1], floorY + 126 - 10 * row + offset[2]
    end
    -- Head offset of the current cel; phase-two and ascended cels share it.
    local function headOffset()
        local name = king.sprite.spritename
        local cel = name:match("^asgore_phase2/(.+)$") or name:match("ascended/(.+)$")
        return cel and chestOffsets[cel] or {0, 0}
    end
    local function origin(i)
        if stage.ascended then return chestHeart(i) end
        return homeOf(souls[i])
    end

    -- The phase-one tell: the king sinks into a dark silhouette and a star
    -- flashes in one eye. Cyan asks the heart to stand still, orange to keep
    -- moving, red marks his own fire and trident, and a SOUL colour announces
    -- that SOUL's power.
    local eyeFrames = {"asgore_phase1/attack/normal_eyeflash1", "asgore_phase1/attack/normal_eyeflash2",
                       "asgore_phase1/attack/normal_eyeflash3", "asgore_phase1/attack/normal_eyeflash3",
                       "asgore_phase1/attack/normal_eyeflash4", "asgore_phase1/attack/normal_eyeflash5", "empty"}
    local tints = {{66, 236, 255}, {255, 157, 55}, {60, 110, 255}, {211, 105, 255}, {86, 240, 119}, {255, 230, 70}}
    local eyeTints = {still = {0.25, 1.0, 1.0}, move = {1.0, 0.65, 0.0}, red = {1.0, 0.0, 0.0}}
    for id, i in pairs(colorIndex) do
        eyeTints[id] = {tints[i][1] / 255, tints[i][2] / 255, tints[i][3] / 255}
    end
    local eyeSide, flashes, darkAt = 1, {}, nil
    local darkIn, darkHold, darkOut, darkDepth = 0.06, 0.30, 0.22, 205
    -- Before a coloured swing he stays a near-black silhouette until he strikes.
    local swingTells = {still = true, move = true}
    function stage.eyeFlash(kind, sound)
        local offset = headOffset()
        eyeSide = -eyeSide
        local star = CreateSprite(eyeFrames[1], "Top")
        star.Scale(1.5, 1.5)
        star.color = eyeTints[kind] or eyeTints.still
        star.MoveTo(kingX + (eyeSide < 0 and 176 or 188) + offset[1], floorY + 171 + offset[2])
        star.loopmode = "ONESHOTEMPTY"
        star.SetAnimation(eyeFrames, 0.045)
        flashes[#flashes + 1] = {sprite = star, at = Time.time}
        darkAt = Time.time
        darkHold, darkDepth = swingTells[kind] and 0.46 or 0.30, swingTells[kind] and 232 or 205
        if sound then Audio.PlaySound(sound, 0.42) end
    end
    local function updateDarkness(now)
        if not darkAt then return end
        local t = now - darkAt
        local f
        if t < darkIn then f = t / darkIn
        elseif t < darkIn + darkHold then f = 1
        else f = 1 - (t - darkIn - darkHold) / darkOut end
        if f <= 0 then
            darkAt = nil
            king.sprite.color32 = {255, 255, 255}
            return
        end
        local shade = math.floor(255 - darkDepth * f + 0.5)
        king.sprite.color32 = {shade, shade, math.min(255, shade + 10)}
    end

    -- A used SOUL leaves its place and circles the king until its power ends.
    local orbitPeriod, orbitRX, orbitRY = 2.4, 168, 40
    local function orbitCentre() return kingX + 180, floorY + 108 end
    local function orbitPoint(angle)
        local cx, cy = orbitCentre()
        local dx = orbitRX * math.cos(angle)
        return cx + dx, cy + orbitRY * math.sin(angle) - dx * 0.10
    end
    local trailLength = 4
    local function trailOf(soul, i)
        if soul.trail then return soul.trail end
        soul.trail, soul.history = {}, {}
        for k = 1, trailLength do
            local ghost = CreateSprite("asgore_phase3/absorb/soul-" .. (i - 1), "BelowArena")
            ghost.alpha = 0
            soul.trail[k] = ghost
        end
        return soul.trail
    end
    local function place(soul, i, x, y, scale)
        x, y = math.floor(x + 0.5), math.floor(y + 0.5)
        soul.heart.MoveTo(x, y)
        soul.heart.Scale(scale, scale)
        -- The lower half of the ellipse passes in front of the king.
        local front = soul.state ~= "orbit" or math.sin(soul.angle) < 0
        if front ~= soul.front then
            if front then soul.heart.MoveAbove(king.sprite) else soul.heart.MoveBelow(king.sprite) end
            soul.front = front
        end
        local trail = trailOf(soul, i)
        local history = soul.history
        table.insert(history, 1, {x, y, front})
        if #history > trailLength * 3 then history[#history] = nil end
        for k, ghost in ipairs(trail) do
            local h = history[k * 3]
            if h then
                ghost.MoveTo(h[1], h[2])
                ghost.Scale(scale * (1 - 0.12 * k), scale * (1 - 0.12 * k))
                ghost.alpha = 0.5 - 0.11 * k
                if h[3] then ghost.MoveBelow(soul.heart) else ghost.MoveBelow(king.sprite) end
            else
                ghost.alpha = 0
            end
        end
    end
    local function hideTrail(soul)
        if not soul.trail then return end
        soul.history = {}
        for _, ghost in ipairs(soul.trail) do ghost.alpha = 0 end
    end

    local function sendHome(i)
        local soul = souls[i]
        if soul.state ~= "orbit" and soul.state ~= "out" then return end
        soul.state, soul.at = "returning", Time.time
        soul.fromX, soul.fromY = soul.heart.absx, soul.heart.absy
    end
    local lent
    -- id: a SOUL colour, or anything else to call the current SOUL back.
    function stage.lend(id)
        local i = colorIndex[id]
        if lent and lent ~= i then sendHome(lent) end
        lent = i
        if not i then return end
        local soul = souls[i]
        if soul.state == "orbit" or soul.state == "out" then return end
        soul.fromX, soul.fromY = origin(i)
        soul.state, soul.at = "out", Time.time
        -- Enter the ellipse on the side nearest the SOUL's own place.
        local cx = orbitCentre()
        soul.angle = soul.fromX < cx and math.pi or 0
        if not stage.ascended then
            soul.glass.StopAnimation()
            soul.glass.Set("asgore_phase3/absorb/glass-" .. (i - 1))
        end
        soul.heart.alpha = 1
        place(soul, i, soul.fromX, soul.fromY, 2)
        stage.eyeFlash(id, "eyeflash")
        Audio.PlaySound("spawn", 0.22)
    end

    local function updateSoul(i, soul, now)
        local speed = 2 * math.pi / orbitPeriod
        if soul.state == "out" or soul.state == "orbit" then
            soul.angle = soul.angle + speed * Time.dt * (soul.fromX < orbitCentre() and -1 or 1)
            local ox, oy = orbitPoint(soul.angle)
            local scale = 2 + 0.25 * math.sin(now * 9)
            if soul.state == "out" then
                local e = ease((now - soul.at) / flight)
                place(soul, i, soul.fromX + (ox - soul.fromX) * e, soul.fromY + (oy - soul.fromY) * e + 30 * math.sin(math.pi * e), scale)
                if e >= 1 then soul.state = "orbit" end
            else
                place(soul, i, ox, oy, scale)
            end
        elseif soul.state == "returning" then
            local t = (now - soul.at) / homeFlight
            local hx, hy = origin(i)
            local e = ease(t)
            place(soul, i, soul.fromX + (hx - soul.fromX) * e, soul.fromY + (hy - soul.fromY) * e + 24 * math.sin(math.pi * math.min(1, t)), 2)
            if t >= 1 then
                soul.state = "home"
                soul.heart.alpha = 0
                hideTrail(soul)
                if not stage.ascended then soul.glass.SetAnimation(soul.cels, bobCel) end
            end
        end
        -- Phase 3.5: a pulse travels round the six hearts. A SOUL that is out
        -- leaves a dark socket with a faint glow in the breastplate.
        if stage.ascended then
            local x, y = chestHeart(i)
            local away = soul.state ~= "home"
            local wave = (math.sin(now * 3.4 - i * math.pi / 3) + 1) / 2
            local flare = away and 0.25 or wave * wave
            soul.glow.MoveTo(x, y)
            soul.glow.Scale(1.4 + flare * 0.9, 1.4 + flare * 0.9)
            soul.glow.alpha = 0.15 + 0.45 * flare
            soul.socket.MoveTo(x, y)
            soul.socket.alpha = away and 1 or 0
        end
    end

    function stage.update(now)
        updateBarrier()
        updateDarkness(now)
        for i, soul in ipairs(souls) do updateSoul(i, soul, now) end
        for k = #flashes, 1, -1 do
            if now - flashes[k].at >= 0.4 then
                flashes[k].sprite.Remove()
                table.remove(flashes, k)
            end
        end
    end

    -- Every SOUL goes back to its place at once, for revivals and the menu.
    function stage.settle()
        lent = nil
        for i, soul in ipairs(souls) do
            if soul.state ~= "home" then
                soul.state = "home"
                soul.heart.alpha = 0
                soul.socket.alpha = 0
                hideTrail(soul)
                if not stage.ascended then soul.glass.SetAnimation(soul.cels, bobCel) end
            end
        end
        darkAt = nil
        king.sprite.color32 = {255, 255, 255}
    end

    -- Opens the capsules and pulls the SOULs into the king's chest. Ends on white.
    function stage.absorb()
        stage.settle()
        for i, soul in ipairs(souls) do
            local x, y = homeOf(soul)
            soul.glass.StopAnimation()
            soul.glass.Set("asgore_phase3/absorb/glass-" .. (i - 1))
            soul.heart.Scale(2, 2)
            soul.heart.MoveTo(x, y + bob(soul))
            soul.heart.alpha = 1
            soul.heart.layer = "BelowArena"
        end
        local cx, cy = king.chest()
        return absorb(king.sprite, capsules, positions, hearts, cx, cy)
    end

    -- Phase 3.5 dressing: the capsules stay open and empty, the SOULs glow in the king.
    function stage.ascend()
        stage.ascended = true
        king.setLook("ascended")
        for i, soul in ipairs(souls) do
            soul.state = "home"
            soul.glass.StopAnimation()
            soul.glass.Set("asgore_phase3/absorb/open")
            soul.heart.alpha = 0
            soul.heart.color32 = {255, 255, 255}
            soul.heart.MoveAbove(king.sprite)
            soul.socket.MoveAbove(king.sprite)
            soul.glow.MoveAbove(soul.socket)
        end
    end

    -- Back to six full capsules, for the rehearsal scene.
    function stage.refill()
        stage.ascended = false
        king.setLook("normal")
        for i, soul in ipairs(souls) do
            soul.state = "home"
            soul.glass.Set(soul.base)
            soul.glass.SetAnimation(soul.cels, bobCel)
            soul.heart.alpha, soul.glow.alpha, soul.socket.alpha = 0, 0, 0
        end
    end

    stage.souls, stage.chestHeart = souls, chestHeart
    return stage
end
