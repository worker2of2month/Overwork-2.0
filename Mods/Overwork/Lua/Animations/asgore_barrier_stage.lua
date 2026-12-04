local absorb = require("Animations/asgore_soul_absorption")
return function()
    local capsules = {}
    local positions = {{54,145}, {108,155}, {162,165}, {586,145}, {532,155}, {478,165}}
    local updateBarrier = require("Animations/asgore_phase_three_barrier")()

    local poses = {}
    for i = 0, 7 do
        poses[i + 1] = "asgore_phase3/idle/before_souls/idle_" .. i
    end
    for i, pos in ipairs(positions) do
        local glass = CreateSprite(("asgore_phase2/capsules/%03d"):format(i - 1), "BelowArena")
        glass.SetPivot(0.5, 0)
        glass.Scale(2, 2)
        glass.MoveTo(pos[1], pos[2])
        capsules[i] = glass
    end
    local center, baseline = 320, 92
    local shadow = CreateSprite("asgore_phase3/before-souls-shadow", "BelowArena")
    shadow.SetPivot(0.5, 0.5)
    shadow.Scale(2, 2)
    shadow.MoveTo(center, baseline + 6)
    local king = CreateSprite(poses[1], "BelowArena")
    king.SetPivot(0.5, 0)
    king.Scale(2, 2)
    king.MoveTo(center, baseline)
    king.SetAnimation(poses, 0.2)
    return {
        update = updateBarrier, king = king, capsules = capsules,
        absorb = function() return absorb(king, capsules, positions) end
    }
end
