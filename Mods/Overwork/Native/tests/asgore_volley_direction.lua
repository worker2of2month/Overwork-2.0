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
local volleys = {}
local samples = {}
local function sampleStyle(difficulty, style)
    local burner = style == 2 and difficulty <= 2
    local quiet = difficulty >= 3
    local volley = makeVolley(style == 2 and "burner" or nil)
    volleys[#volleys + 1] = volley
    for _, angle in ipairs({0, 90, 180, -90, 53, 107, -71, -124}) do
        marker = nil
        volley.aim(30, 20, angle, 150, 0.35)
        assert((marker ~= nil) == burner, "only the burner uses a separate warning sprite")
        local visual = marker or projectile.sprite
        local tip = createSprite("px")
        tip.SetParent(visual)
        tip.SetAnchor(0.5, 0.5)
        -- The burner flame points up. The bright head of the cinder points right.
        tip.MoveTo(burner and 0 or 1, burner and 1 or 0)
        samples[#samples + 1] = {shot = projectile, visual = visual, tip = tip, burner = burner, quiet = quiet, angle = angle}
    end
end
for difficulty = 1, 4 do
    Encounter = {campaignDifficulty = difficulty}
    for style = 1, 2 do sampleStyle(difficulty, style) end
end

function Update()
    for _, volley in ipairs(volleys) do volley.update() end
    for _, sample in ipairs(samples) do
        if not sample.shot.GetVar("type") then
            assert(sample.shot.x == 30 and sample.shot.y == 20)
            sample.dx = sample.tip.absx - sample.visual.absx
            sample.dy = sample.tip.absy - sample.visual.absy
            if sample.quiet then
                assert(sample.visual.spritename == "warning/warning_exclamation" and sample.visual.rotation == 0 and sample.visual.alpha == 1)
                sample.dx, sample.dy = math.cos(math.rad(sample.angle)), math.sin(math.rad(sample.angle))
            elseif sample.burner then
                local x = sample.visual.absx - sample.shot.absx
                local y = sample.visual.absy - sample.shot.absy
                assert(x * sample.dx + y * sample.dy > 0 and math.abs(x * sample.dy - y * sample.dx) < 0.0001)
            else
                assert(sample.visual.spritename:match("/volley_cinder[01]$") and sample.visual.alpha >= 0.6)
            end
        end
    end
    if samples[1].shot.x < 31 then return end
    for _, sample in ipairs(samples) do
        assert(sample.shot.GetVar("type") == "cinder" and sample.visual.isactive == (not sample.burner))
        assert(sample.shot.sprite.spritename:match("/volley_cinder[01]$") and sample.shot.sprite.xscale == 1)
        local dx, dy = sample.shot.x - 30, sample.shot.y - 20
        local distance = math.sqrt(dx * dx + dy * dy)
        assert(math.abs(dx / distance - sample.dx) < 0.0001 and math.abs(dy / distance - sample.dy) < 0.0001,
               "fireball left its warning's heading")
    end
    for _, volley in ipairs(volleys) do volley.clear() end
    print("fireball directions match their warning sprites")
    EndWave()
end
