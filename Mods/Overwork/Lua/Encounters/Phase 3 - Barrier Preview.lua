-- Confirm switches between the two forms. Cancel exits the preview.
enemies = {}
music = ""
local updateBarrier
local king, shadow
local capsules, poses = {}, {}
local absorbed = false

local function showForm()
    local form = absorbed and "after_souls" or "before_souls"
    king.SetAnimation(poses[form], 0.2)
    shadow.Set(absorbed and "asgore_phase3/ground-shadow" or "asgore_phase3/before-souls-shadow")
    for _, glass in ipairs(capsules) do
        glass.alpha = absorbed and 0 or 1
    end
end

function EncounterStarting()
    CreateState("ASGOREBARRIERPREVIEW")
    State("ASGOREBARRIERPREVIEW")
    UI.Hide(true)
    Arena.Hide()
    Player.sprite.alpha = 0
    updateBarrier = require("Animations/asgore_phase_three_barrier")()

    for _, form in ipairs({"before_souls", "after_souls"}) do
        poses[form] = {}
        for i = 0, 7 do
            poses[form][i + 1] = "asgore_phase3/idle/" .. form .. "/idle_" .. i
        end
    end
    local positions = {{54,145}, {108,155}, {162,165}, {586,145}, {532,155}, {478,165}}
    for i, pos in ipairs(positions) do
        local glass = CreateSprite(("asgore_phase2/capsules/%03d"):format(i - 1), "BelowArena")
        glass.SetPivot(0.5, 0)
        glass.Scale(2, 2)
        glass.MoveTo(pos[1], pos[2])
        capsules[i] = glass
    end
    local center, baseline = 320, 92
    shadow = CreateSprite("asgore_phase3/before-souls-shadow", "BelowArena")
    shadow.SetPivot(0.5, 0.5)
    shadow.Scale(2, 2)
    shadow.MoveTo(center, baseline + 6)
    king = CreateSprite(poses.before_souls[1], "BelowArena")
    king.SetPivot(0.5, 0)
    king.Scale(2, 2)
    king.MoveTo(center, baseline)
    showForm()
end

function Update()
    if updateBarrier then updateBarrier() end
    if king and Input.Confirm == 1 then
        absorbed = not absorbed
        showForm()
    end
    if Input.Cancel == 1 then State("DONE") end
end
