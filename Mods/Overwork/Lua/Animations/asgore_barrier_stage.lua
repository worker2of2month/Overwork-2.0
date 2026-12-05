-- The barrier chamber: light field, floor shadow, Asgore and the six SOULs.
-- In phase 3.0 the SOULs float in their capsules with the same bob as in phase
-- two. When a SOUL lends its power, it flies out of the glass to the heart and
-- returns afterwards. In phase 3.5 the SOULs burn in the king's breastplate:
-- their glow travels round the six hearts, and a lent SOUL leaves from there.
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
        local heart = CreateSprite("asgore_phase3/absorb/soul-" .. (i - 1), "Top")
        heart.Scale(2, 2)
        heart.alpha = 0
        local glow = CreateSprite("asgore_phase3/absorb/soul-" .. (i - 1), "BelowArena")
        glow.alpha = 0
        souls[i] = {glass = glass, heart = heart, glow = glow, cels = cels, base = base, x = x, y = y,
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
    local function origin(i)
        if stage.ascended then return chestHeart(i) end
        return homeOf(souls[i])
    end

    local function burst(x, y, tint)
        local ring = CreateSprite("asgore_phase2/spark", "Top")
        ring.MoveTo(x, y)
        ring.color32 = tint
        return {sprite = ring, at = Time.time}
    end
    local bursts = {}
    local tints = {{66, 236, 255}, {255, 157, 55}, {60, 110, 255}, {211, 105, 255}, {86, 240, 119}, {255, 230, 70}}

    local function sendHome(i)
        local soul = souls[i]
        if soul.state ~= "lent" and soul.state ~= "out" then return end
        soul.state, soul.at = "returning", Time.time
        soul.fromX, soul.fromY = Player.absx, Player.absy
        soul.heart.alpha = 1
    end
    local lent
    -- id: a SOUL colour, or anything else to call the current SOUL back.
    function stage.lend(id)
        local i = colorIndex[id]
        if lent and lent ~= i then sendHome(lent) end
        lent = i
        if not i then return end
        local soul = souls[i]
        if soul.state == "lent" or soul.state == "out" then return end
        soul.fromX, soul.fromY = origin(i)
        soul.state, soul.at = "out", Time.time
        if not stage.ascended then
            soul.glass.StopAnimation()
            soul.glass.Set("asgore_phase3/absorb/glass-" .. (i - 1))
        end
        soul.heart.Scale(2, 2)
        soul.heart.MoveTo(soul.fromX, soul.fromY)
        soul.heart.alpha = 1
        Audio.PlaySound("spawn", 0.22)
    end

    local function updateSoul(i, soul, now)
        if soul.state == "out" then
            local t = (now - soul.at) / flight
            local tx, ty = Player.absx, Player.absy
            local e = ease(t)
            local x = soul.fromX + (tx - soul.fromX) * e
            local y = soul.fromY + (ty - soul.fromY) * e + 46 * math.sin(math.pi * math.min(1, t))
            soul.heart.MoveTo(math.floor(x + 0.5), math.floor(y + 0.5))
            local scale = 2 - e
            soul.heart.Scale(scale, scale)
            if t >= 1 then
                soul.state = "lent"
                soul.heart.alpha = 0
                bursts[#bursts + 1] = burst(tx, ty, tints[i])
            end
        elseif soul.state == "returning" then
            local t = (now - soul.at) / homeFlight
            local hx, hy = origin(i)
            local e = ease(t)
            local x = soul.fromX + (hx - soul.fromX) * e
            local y = soul.fromY + (hy - soul.fromY) * e + 30 * math.sin(math.pi * math.min(1, t))
            soul.heart.MoveTo(math.floor(x + 0.5), math.floor(y + 0.5))
            local scale = 1 + e
            soul.heart.Scale(scale, scale)
            if t >= 1 then
                soul.state = "home"
                soul.heart.alpha = 0
                if not stage.ascended then soul.glass.SetAnimation(soul.cels, bobCel) end
            end
        end
        -- Phase 3.5: a pulse travels round the six hearts; a lent SOUL leaves a dark socket glowing.
        if stage.ascended then
            local x, y = chestHeart(i)
            local wave = (math.sin(now * 3.4 - i * math.pi / 3) + 1) / 2
            local flare = (soul.state ~= "home") and 1 or wave * wave
            soul.glow.MoveTo(x, y)
            soul.glow.Scale(1.4 + flare * 0.9, 1.4 + flare * 0.9)
            soul.glow.alpha = 0.15 + 0.45 * flare
        end
    end

    function stage.update(now)
        updateBarrier()
        for i, soul in ipairs(souls) do updateSoul(i, soul, now) end
        for k = #bursts, 1, -1 do
            local b = bursts[k]
            local t = (now - b.at) / 0.30
            if t >= 1 then
                b.sprite.Remove()
                table.remove(bursts, k)
            else
                b.sprite.Scale(1 + 3 * t, 1 + 3 * t)
                b.sprite.alpha = 1 - t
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
                if not stage.ascended then soul.glass.SetAnimation(soul.cels, bobCel) end
            end
        end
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
            soul.heart.layer = "Top"
            soul.heart.alpha = 0
            soul.heart.color32 = {255, 255, 255}
            soul.glow.MoveAbove(king.sprite)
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
            soul.heart.alpha, soul.glow.alpha = 0, 0
            soul.heart.layer = "Top"
        end
    end

    stage.souls, stage.chestHeart = souls, chestHeart
    return stage
end
