-- The orange SOUL slides and never comes to rest. The arrows turn its heading
-- quickly (a quarter turn in about seven frames), so reversing takes a short,
-- tight arc; its speed stays in a narrow band so the slide is easy to judge. It
-- bounces off the walls of the 276 x 144 box. Shared by phase two
-- (PhaseTwoSoulBeats) and the barrier (BarrierForge); the route search and the
-- replays simulate the same step to plan ahead.
local slide = {min = 100, max = 130, turn = 13, accel = 500, edgeX = 129, edgeY = 63}
local M = {rules = slide}

function M.step(x, y, vx, vy, ix, iy, dt)
    local speed = math.sqrt(vx * vx + vy * vy)
    local heading = speed > 1e-6 and math.atan(vy, vx) or 0
    if ix ~= 0 or iy ~= 0 then
        local diff = (math.atan(iy, ix) - heading + math.pi) % (2 * math.pi) - math.pi
        local step = slide.turn * dt
        heading = heading + math.max(-step, math.min(step, diff))
        speed = speed + (math.abs(diff) < math.pi / 2 and slide.accel or -slide.accel) * dt
    end
    speed = math.max(slide.min, math.min(slide.max, speed))
    vx, vy = math.cos(heading) * speed, math.sin(heading) * speed
    x, y = x + vx * dt, y + vy * dt
    if x > slide.edgeX then x, vx = 2 * slide.edgeX - x, -math.abs(vx)
    elseif x < -slide.edgeX then x, vx = -2 * slide.edgeX - x, math.abs(vx) end
    if y > slide.edgeY then y, vy = 2 * slide.edgeY - y, -math.abs(vy)
    elseif y < -slide.edgeY then y, vy = -2 * slide.edgeY - y, math.abs(vy) end
    return x, y, vx, vy
end

local function held(key) return (Input[key] or 0) > 0 end
local function arrows()
    return (held("Right") and 1 or 0) - (held("Left") and 1 or 0),
           (held("Up") and 1 or 0) - (held("Down") and 1 or 0)
end

-- A sliding heart. The owner takes the arrows away from the engine while it
-- slides (Player.SetControlOverride) and calls update every frame.
function M.new(trailArt)
    local self = {vx = 0, vy = 0}
    local trail, trailIn = {}, 0
    -- Start along the held arrows, or towards the middle of the box.
    function self.launch()
        local ix, iy = arrows()
        if ix == 0 and iy == 0 then ix = Player.x > 0 and -1 or 1 end
        local length = math.sqrt(ix * ix + iy * iy)
        local speed = (slide.min + slide.max) / 2
        self.vx, self.vy = ix / length * speed, iy / length * speed
    end
    function self.update(dt)
        local ix, iy = arrows()
        local x, y
        x, y, self.vx, self.vy = M.step(Player.x, Player.y, self.vx, self.vy, ix, iy, dt)
        Player.MoveTo(x, y, true)
        -- A short fading trail of sparks shows the slide.
        trailIn = trailIn - dt
        if trailIn <= 0 then
            trailIn = 0.05
            local mark = CreateSprite(trailArt, "ArenaClipped")
            mark.MoveToAbs(Player.absx, Player.absy)
            mark.Scale(0.45, 0.45)
            mark.alpha = 0.55
            trail[#trail + 1] = {sprite = mark, age = 0}
        end
        for i = #trail, 1, -1 do
            local mark = trail[i]
            mark.age = mark.age + dt
            if mark.age >= 0.25 then
                mark.sprite.Remove()
                table.remove(trail, i)
            else
                mark.sprite.alpha = 0.55 * (1 - mark.age / 0.25)
            end
        end
    end
    function self.clear()
        for _, mark in ipairs(trail) do mark.sprite.Remove() end
        trail = {}
    end
    self.launch()
    return self
end

return M
