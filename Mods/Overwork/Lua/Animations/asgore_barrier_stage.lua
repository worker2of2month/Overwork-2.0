local absorb = require("Animations/asgore_soul_absorption")
return function(baseline, kingScale, frontCapsuleY)
    local capsules, hearts = {}, {}
    local root = "asgore_phase3/absorb/"
    local positions = {{54,0}, {108,10}, {162,20}, {586,0}, {532,10}, {478,20}}
    local updateBarrier = require("Animations/asgore_phase_three_barrier")()

    local poses = {}
    for i = 0, 7 do
        poses[i + 1] = "asgore_phase3/idle/before_souls/idle_" .. i
    end
    local function fillCapsule(i)
        local glass, heart, pos = capsules[i], hearts[i], positions[i]
        glass.Set(root .. "glass-" .. (i - 1))
        heart.Scale(2, 2)
        heart.alpha = 1
        heart.MoveTo(pos[1] - 1, pos[2] + 36)
        heart.MoveAbove(glass)
    end
    for i, pos in ipairs(positions) do
        pos[2] = frontCapsuleY + math.floor(pos[2] * kingScale / 2 + 0.5)
        local glass = CreateSprite(root .. "glass-" .. (i - 1), "BelowArena")
        glass.SetPivot(0.5, 0)
        glass.Scale(2, 2)
        glass.MoveTo(pos[1], pos[2])
        capsules[i] = glass
        local art = root .. "soul-" .. (i - 1)
        local heart = CreateSprite(art, "BelowArena")
        local shimmer = {}
        for beat = 1, 13 do
            shimmer[beat] = beat == (i * 3) % 13 + 1 and art .. "-glint" or art
        end
        heart.SetAnimation(shimmer, 0.16)
        hearts[i] = heart
        fillCapsule(i)
    end
    local center = 320
    local shadow = CreateSprite("asgore_phase3/before-souls-shadow", "BelowArena")
    shadow.SetPivot(0.5, 0.5)
    shadow.Scale(kingScale, kingScale)
    shadow.MoveTo(center, baseline + 3 * kingScale)
    local king = CreateSprite(poses[1], "BelowArena")
    king.SetPivot(0.5, 0)
    king.Scale(kingScale, kingScale)
    king.MoveTo(center, baseline)
    king.SetAnimation(poses, 0.2)
    return {
        update = updateBarrier, king = king, shadow = shadow, capsules = capsules,
        absorb = function() return absorb(king, capsules, positions, hearts) end,
        refill = function()
            for i = 1, #capsules do fillCapsule(i) end
        end
    }
end
