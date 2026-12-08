-- The orange SOUL slides and never comes to rest. The arrows turn its heading
-- quickly (a quarter turn in about seven frames), so reversing takes a short,
-- tight arc; its speed stays in a narrow band so the slide is easy to judge. It
-- bounces off the walls of the live box: edgeX and edgeY are the walls of the
-- 276 x 144 box, and a box that a phase 2.5 duet has moved, shrunk or grown
-- (Libraries/DuetKitArena.lua) shifts them by its change in size. Shared by
-- phase two (PhaseTwoSoulBeats) and the barrier (BarrierForge); the route
-- search and the replays simulate the same step to plan ahead.
local slide = {min = 100, max = 130, turn = 13, accel = 500, edgeX = 129, edgeY = 63}
local M = {rules = slide}

-- The walls the heart bounces off, from the live box.
function M.edges()
    if not Arena then return slide.edgeX, slide.edgeY end
    return slide.edgeX + (Arena.currentwidth - 276) / 2, slide.edgeY + (Arena.currentheight - 144) / 2
end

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
    local edgeX, edgeY = M.edges()
    if x > edgeX then x, vx = 2 * edgeX - x, -math.abs(vx)
    elseif x < -edgeX then x, vx = -2 * edgeX - x, math.abs(vx) end
    if y > edgeY then y, vy = 2 * edgeY - y, -math.abs(vy)
    elseif y < -edgeY then y, vy = -2 * edgeY - y, math.abs(vy) end
    return x, y, vx, vy
end

local function held(key) return (Input[key] or 0) > 0 end
local function arrows()
    return (held("Right") and 1 or 0) - (held("Left") and 1 or 0),
           (held("Up") and 1 or 0) - (held("Down") and 1 or 0)
end

-- A sliding heart. The owner takes the arrows away from the engine while it
-- slides (Player.SetControlOverride) and calls update every frame. Like the
-- cyan dash (Libraries/SoulDashFeedback.lua), the slide leaves dark copies of
-- the heart along its path, which fade and shrink.
local spacing, lifetime, shade, startAlpha = 8, 0.24, 0.6, 0.7
function M.new()
    local self = {vx = 0, vy = 0}
    local trail, untilNext = {}, 0
    local function stamp()
        local mark = CreateSprite("ut-heart", "ArenaClipped")
        mark.MoveToAbs(Player.absx, Player.absy)
        local c = Player.sprite.color32
        mark.color32 = {math.floor(c[1] * shade), math.floor(c[2] * shade), math.floor(c[3] * shade)}
        mark.alpha = startAlpha
        trail[#trail + 1] = {sprite = mark, age = 0}
    end
    -- Start along the held arrows, or towards the middle of the box.
    function self.launch()
        local ix, iy = arrows()
        if ix == 0 and iy == 0 then ix = Player.x > 0 and -1 or 1 end
        local length = math.sqrt(ix * ix + iy * iy)
        local speed = (slide.min + slide.max) / 2
        self.vx, self.vy = ix / length * speed, iy / length * speed
    end
    function self.update(dt)
        for i = #trail, 1, -1 do
            local mark = trail[i]
            mark.age = mark.age + dt
            local left = 1 - mark.age / lifetime
            if left <= 0 then
                mark.sprite.Remove()
                table.remove(trail, i)
            else
                mark.sprite.alpha = startAlpha * left
                local size = 0.6 + 0.4 * left
                mark.sprite.Scale(size, size)
            end
        end
        local ix, iy = arrows()
        local x, y
        x, y, self.vx, self.vy = M.step(Player.x, Player.y, self.vx, self.vy, ix, iy, dt)
        local moved = math.sqrt((x - Player.x) ^ 2 + (y - Player.y) ^ 2)
        Player.MoveTo(x, y, true)
        untilNext = untilNext - moved
        if untilNext <= 0 then
            stamp()
            untilNext = spacing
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
