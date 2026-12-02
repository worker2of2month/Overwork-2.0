-- World-space embers shared by the throw, the flight and the impacts of one trident.
-- The sprites sit behind the blade and have no collision. The wave owns the parent.
local M = {}
M.__index = M

function M.new(pattern, owner)
    return setmetatable({pattern = pattern, owner = owner, slots = {}, serial = 0, remainder = 0}, M)
end

function M:emit(x, y, vx, vy, size, life)
    if x < -28 or x > 668 or y < 78 or y > 510 then return end
    self.serial = self.serial + 1
    local index = (self.serial - 1) % 112 + 1
    local ember = self.slots[index]
    if not ember then
        local sprite = self.pattern.detail(self.owner, self.pattern.fireFrames[1])
        sprite.SetAnimation(self.pattern.fireFrames, 0.06 + index % 4 * 0.012)
        ember = {sprite = sprite}
        self.slots[index] = ember
    end
    ember.x, ember.y, ember.vx, ember.vy = x, y, vx, vy
    ember.life, ember.age, ember.size = life, 0, size
    ember.sprite.MoveToAbs(x, y)
    ember.sprite.Scale(size * 0.78, size)
    ember.sprite.alpha = 0.82
    ember.sprite.rotation = math.deg(math.atan(vy, vx)) - 90
end

function M:burst(x, y, count)
    for i = 1, count do
        local a = i * (2 * math.pi / count)
        local speed = 34 + i % 4 * 17
        self:emit(x, y, math.cos(a) * speed, math.sin(a) * speed, 0.84 + i % 3 * 0.26, 0.30 + i % 4 * 0.06)
    end
end

function M:trace(source, x, y, angle, dt)
    if self.source ~= source then self.lastX, self.lastY, self.remainder = x, y, 0 end
    self.source = source
    if not source then return end
    local mx, my = x - self.lastX, y - self.lastY
    local distance = math.sqrt(mx * mx + my * my)
    -- Sample by distance as well as time so a fast exit still leaves a continuous wake.
    local budget = self.remainder + distance / 3.5 + dt * 62
    local n = math.min(18, math.floor(budget))
    self.remainder = budget % 1
    local dx, dy = math.cos(angle), math.sin(angle)
    for i = 1, n do
        local f = (i - 0.5) / n
        local id = self.serial
        local side = (id % 3 - 1) * 13 + 4 * math.sin(id * 1.7)
        local back = 4 + (id * 13) % 78
        local px = self.lastX + mx * f - back * dx - side * dy
        local py = self.lastY + my * f - back * dy + side * dx
        self:emit(px, py, -dx * 77 - dy * side * 2.4, -dy * 77 + dx * side * 2.4,
                  1.15 + (id % 5) * 0.27, 0.30 + (id % 4) * 0.07)
    end
    self.lastX, self.lastY = x, y
end

function M:update(dt)
    for _, e in ipairs(self.slots) do
        if e.age < e.life then
            e.age = math.min(e.life, e.age + dt)
            local left = 1 - e.age / e.life
            e.x, e.y = e.x + e.vx * dt, e.y + e.vy * dt
            e.vy = e.vy + 60 * dt
            e.sprite.MoveToAbs(e.x, e.y)
            e.sprite.Scale(e.size * (0.25 + 0.60 * left), e.size * (0.28 + 0.90 * left))
            e.sprite.alpha = 0.82 * left * math.min(1, math.max(0, (e.y - 78) / 12))
        end
    end
end

return M
