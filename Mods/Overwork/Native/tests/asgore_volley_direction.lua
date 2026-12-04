local createShot, createSprite = CreateProjectile, CreateSprite
local projectile, marker
function CreateProjectile(...)
    projectile = createShot(...)
    return projectile
end
function CreateSprite(...)
    marker = createSprite(...)
    return marker
end

local makeVolley = require "ForgeVolley"
local volleys = {makeVolley(), makeVolley("burner")}
local samples = {}
for _, volley in ipairs(volleys) do
    for _, angle in ipairs({0, 90, 180, -90, 53, 107, -71, -124}) do
        volley.aim(30, 20, angle, 150, 0.35)
        -- Measure the world direction of the prongs or flame tip, including animation.
        local tip = createSprite("px")
        tip.SetParent(marker)
        tip.SetAnchor(0.5, 0.5)
        tip.MoveTo(0, 1)
        samples[#samples + 1] = {shot = projectile, marker = marker, tip = tip}
    end
end

function Update()
    for _, volley in ipairs(volleys) do volley.update() end
    for _, sample in ipairs(samples) do
        if sample.marker.isactive then
            sample.dx = sample.tip.absx - sample.marker.absx
            sample.dy = sample.tip.absy - sample.marker.absy
            local x = sample.marker.absx - sample.shot.absx
            local y = sample.marker.absy - sample.shot.absy
            assert(x * sample.dx + y * sample.dy > 0 and math.abs(x * sample.dy - y * sample.dx) < 0.0001)
        end
    end
    if samples[1].shot.x < 31 then return end
    for _, sample in ipairs(samples) do
        assert(not sample.marker.isactive and sample.shot.GetVar("type") == "cinder")
        local dx, dy = sample.shot.x - 30, sample.shot.y - 20
        local distance = math.sqrt(dx * dx + dy * dy)
        assert(math.abs(dx / distance - sample.dx) < 0.0001 and math.abs(dy / distance - sample.dy) < 0.0001,
               "fireball left its warning arrow's heading")
    end
    for _, volley in ipairs(volleys) do volley.clear() end
    print("fireball directions match their warning sprites")
    EndWave()
end
