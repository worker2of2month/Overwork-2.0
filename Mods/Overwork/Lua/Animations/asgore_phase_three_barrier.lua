-- Use the same light field and 6.4-second pulse as the castle barrier chamber.
return function()
    local floor = UI.background
    floor.Set("asgore_phase3/barrier-floor")
    floor.Scale(2, 2)
    floor.MoveTo(320, 240)
    floor.alpha = 1

    local field = CreateSprite("px", "Bottom")
    field.MoveAbove(floor)
    field.SetPivot(0.5, 0.5)
    field.Scale(848 / field.width, 1040 / field.height)
    field.MoveTo(350, 254)
    field.alpha = 0.74
    field.shader.Set("Overworld", "barrier_chamber")
    field.shader.SetFloat("eyeOffset", 0)
    field.shader.SetFloat("phase", 0)

    local started = Time.time
    return function()
        local elapsed = (Time.time - started) % 6.4
        field.shader.SetFloat("phase", elapsed * (2 * math.pi / 6.4))
    end
end
