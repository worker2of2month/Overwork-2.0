local createShot, createSprite = CreateProjectile, CreateSprite
local projectile, arrow
function CreateProjectile(...)
    projectile = createShot(...)
    return projectile
end
function CreateSprite(...)
    arrow = createSprite(...)
    return arrow
end

local volley = require("ForgeVolley")()
local samples = {}
for _, angle in ipairs({0, 90, 180, -90, 53, 107, -71, -124}) do
    volley.aim(30, 20, angle, 150, 0.1)
    -- Sample the arrow's rendered positive X axis, including its parent's transform.
    local tip = createSprite("px")
    tip.SetParent(arrow)
    tip.SetAnchor(0.5, 0.5)
    tip.MoveTo(1, 0)
    samples[#samples + 1] = {shot = projectile, dx = tip.absx - arrow.absx, dy = tip.absy - arrow.absy}
end

function Update()
    volley.update()
    if samples[1].shot.x < 31 then return end
    for _, sample in ipairs(samples) do
        local dx, dy = sample.shot.x - 30, sample.shot.y - 20
        local distance = math.sqrt(dx * dx + dy * dy)
        assert(math.abs(dx / distance - sample.dx) < 0.0001 and math.abs(dy / distance - sample.dy) < 0.0001,
               "fireball left its warning arrow's heading")
    end
    volley.clear()
    print("fireball directions match their warning arrows")
    EndWave()
end
