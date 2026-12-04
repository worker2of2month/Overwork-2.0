local absorb = require("Animations/asgore_soul_absorption")
return function(baseline, kingScale, frontCapsuleY)
    local capsules = {}
    local positions = {{54,0}, {108,10}, {162,20}, {586,0}, {532,10}, {478,20}}
    local updateBarrier = require("Animations/asgore_phase_three_barrier")()

    local poses = {}
    for i = 0, 7 do
        poses[i + 1] = "asgore_phase3/idle/before_souls/idle_" .. i
    end
    for i, pos in ipairs(positions) do
        pos[2] = frontCapsuleY + math.floor(pos[2] * kingScale / 2 + 0.5)
        local glass = CreateSprite(("asgore_phase2/capsules/%03d"):format(i - 1), "BelowArena")
        glass.SetPivot(0.5, 0)
        glass.Scale(2, 2)
        glass.MoveTo(pos[1], pos[2])
        capsules[i] = glass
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
        update = updateBarrier, king = king, capsules = capsules,
        absorb = function() return absorb(king, capsules, positions) end
    }
end
