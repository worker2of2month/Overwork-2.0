local P = require "TiredPatterns"
local tollRing = require "TollRing"
local summonPalm = require "ArenaPalm"
local M = {}
local rings, embers, gusts = {}, {}, {}
local push, breath, nextMark, recordEnd

function M.ring(side, y)
    local x = side * (Arena.width / 2 - 7)
    local axis = math.atan(-y, -x)
    rings[#rings + 1] = tollRing(x, y, axis, 0.28 * side, 0.9, 164, Arena.width + 54)
end

function M.record(clock)
    nextMark, recordEnd = clock, clock + 1.25
end

function M.shove(dx)
    -- Keep the three embedded teeth at the same height on both shoves.
    push = summonPalm(dx, 0, 0.85, 1.20, 0.35)
    breath = 0
    for i = 1, 9 do
        local p = P.piece(P.art .. "gust", (i * 43) % 288 - 144, (i * 29) % 156 - 78)
        p.sprite.Scale(0.7, 0.8)
        gusts[i] = p
    end
end

function M.update(clock, dt)
    for i = #rings, 1, -1 do
        if rings[i](dt) then table.remove(rings, i) end
    end
    if nextMark and clock >= nextMark then
        local last = embers[#embers]
        if not last or (last.p.x - Player.x)^2 + (last.p.y - Player.y)^2 >= 64 then
            local p = P.piece("firebullet0", Player.x, Player.y)
            p.sprite.SetAnimation({"firebullet0", "firebullet1"}, 0.10)
            p.sprite.Scale(0.72, 0.25)
            p.sprite.color = P.gold
            embers[#embers + 1] = {p = p, ignition = recordEnd + 0.55 + (clock - recordEnd + 1.25) * 0.5}
        end
        nextMark = clock < recordEnd and clock + 0.13 or nil
    end
    for i = #embers, 1, -1 do
        local mark = embers[i]
        local age = clock - mark.ignition
        if age >= 0.65 then
            mark.p.Remove()
            table.remove(embers, i)
        elseif age >= 0 and not mark.hot then
            mark.hot = true
            mark.p.sprite.color = P.white
            mark.p.sprite.alpha = 1
            mark.p.sprite.Scale(0.8, 0.9)
            mark.p.SetVar("type", "fire")
        elseif age >= -0.35 and not mark.hot then
            -- Flicker wider than the SOUL, so even a mark under a resting heart shows before it ignites.
            mark.p.sprite.Scale(1.1, 0.5)
            mark.p.sprite.alpha = 0.55 + 0.45 * math.abs(math.sin(clock * 24))
        end
    end
    if not push then return false end
    local done = push(dt)
    breath = breath + dt
    local wind = breath < 0.85 and 35 or -31
    if breath < 2.05 then Player.Move(0, wind * dt) end
    for i, p in ipairs(gusts) do
        p.y = (p.y + 85 + wind * 2 * dt) % 170 - 85
        p.sprite.rotation = wind > 0 and 0 or 180
        p.sprite.alpha = math.min(0.65, breath * 2, math.max(0, 2.4 - breath) * 2)
        if done then p.Remove() end
    end
    if done then push, gusts = nil, {} end
    return true
end

return M
