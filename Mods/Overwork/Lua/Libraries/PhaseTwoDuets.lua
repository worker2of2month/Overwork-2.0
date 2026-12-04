-- Each score begins with the partner of the enemy the player tried to strike.
-- Positions selected on one beat are reused on the reply, so the two attacks connect.
local duets = {}
local pi = math.pi
local function aimX(a) return a.clamp(Player.x, -129, 129) end
local function aimY(a) return a.clamp(Player.y, -63, 63) end

function duets.roots(a, kingFirst, secondLap)
    local function lastRow(horizontal)
        a.root(horizontal, horizontal and aimY(a) or aimX(a))
        if secondLap then
            -- The first dodge picks the position of the perpendicular row.
            a.wait(0.52)
            a.root(not horizontal, horizontal and aimX(a) or aimY(a))
        end
        a.wait(horizontal and 1.76 or 1.72)
    end
    if kingFirst then
        local tooth = aimX(a)
        a.hint("pin")
        a.plant(tooth, 8.5)
        a.cue("burrow", 1.5)
        a.tunnel(-128, tooth, 1.15)
        a.wait(1.25)
        a.surface(tooth, 1.5)
        a.root(false, tooth)
        a.wait(0.70)
        a.crossfire()
        a.wait(0.92)
        -- The knot splits under the planted weapon and races to BOTH corners.
        a.tunnel(tooth, -95, 1.12)
        a.tunnel(tooth, 95, 1.12)
        a.wait(1.20)
        a.surface(-95)
        a.surface(95)
        a.bloom(-95, -54, 0.20)
        a.bloom(95, -54, -0.20)
        a.wait(1.52)
        a.cue("king", 2.4)
        a.emberFan(1)
        a.wait(1.60)
        a.cue("flower", 1.76)
        a.hint("roots")
        lastRow(true)
    else
        local bed = aimX(a)
        a.root(false, bed)
        a.wait(0.96)
        a.root(true, aimY(a))
        a.wait(0.68)
        a.crossfire()
        a.wait(0.98)
        a.cue("king", 2.5)
        a.hint("pin")
        a.plant(bed, 6.5)
        a.cue("flower", 2.5)
        a.hint("tunnel")
        local edge = bed < 0 and 105 or -105
        a.tunnel(bed, edge, 1.20)
        a.wait(1.24)
        a.surface(edge)
        a.returning(edge, -45, edge < 0 and 0.32 or pi - 0.32)
        a.wait(1.49)
        a.cue("king", 2)
        a.emberFan(edge < 0 and -1 or 1)
        a.wait(1.65)
        a.cue("flower", 1.72)
        a.hint("roots")
        lastRow(false)
    end
end

function duets.ring(a, kingFirst, secondLap)
    local function closingRing(dir)
        local side = Player.x > 0 and 1 or -1
        local bank = a.clamp(Player.x + side * 72, -130, 130)
        local lane = a.clamp(Player.y, -40, 40)
        a.ring(dir)
        if secondLap then
            a.wait(0.52)
            -- The bud on the closed side fires through the hoop, then calls
            -- its seeds back across the exit the SOUL has just used.
            a.returning(bank, lane, side == 1 and pi or 0)
        end
    end
    if kingFirst then
        -- The king plants the two foci. Their rings expand inward across each other.
        a.hint("pin")
        a.plant(-69, 7.0)
        a.plant(69, 5.0)
        a.cue("flower", 4)
        a.hint("split")
        a.halo(-69, -32, 17, 0.22, 0.16, 40, 2.40)
        a.wait(1.11)
        a.halo(69, -32, 17, pi - 0.22, -0.16, 40, 2.40)
        a.wait(0.95)
        a.crossfire()
        a.wait(1.22)
        a.cue("king", 2.2)
        a.spears({-69, 69}, false, 1, 0.95)
        a.wait(1.82)
        a.cue("flower", 3)
        a.hint("ring")
        closingRing(-1)
        a.wait(1.16)
        a.cue("king", 2)
        a.diagonal(-1)
        a.wait(2.35)
    else
        closingRing(1)
        a.wait(1.34)
        local lane = aimY(a)
        a.cue("king", 2.6)
        a.hint("pierce")
        a.spears({lane}, true, Player.x > 0 and -1 or 1, 0.99)
        a.wait(2.12)
        -- The severed ring springs out from the far bank; its next turn closes around the SOUL.
        local x = Player.x > 0 and -96 or 96
        a.cue("flower", 4.5)
        a.hint("split")
        a.halo(x, lane, 17, x < 0 and 0 or pi, -0.24, 45, 2.50)
        a.wait(1.04)
        a.crossfire()
        a.wait(1.42)
        a.hint("ring")
        closingRing(-1)
        a.wait(2.90)
        a.cue("king", 2.2)
        a.spears({a.clamp(Player.x, -122, 122)}, false, 1, 1.0)
        a.wait(1.92)
    end
end

function duets.echo(a, kingFirst, secondLap)
    local function recall(mark)
        local fromX, fromY = aimX(a), aimY(a)
        a.recall(mark)
        if secondLap then
            -- A pod stays where the SOUL was just before the recall. It
            -- charges in sight, even when Anchor cancels the displacement.
            a.returning(fromX, fromY, math.atan(mark.y-fromY, mark.x-fromX))
        end
    end
    if kingFirst then
        local ghost = a.mark(7)
        a.hint("mark")
        a.spears({ghost.x}, false, 1, 1.0)
        a.wait(1.28)
        a.cue("flower", 3.2)
        a.returning(ghost.x, ghost.y, ghost.x > 0 and pi or 0)
        a.wait(3.20)
        recall(ghost)
        a.footprint(ghost, 1.05)
        a.wait(0.82)
        a.crossfire()
        a.wait(0.88)
        a.cue("king", 3.5)
        a.hint("cross")
        a.spears({ghost.y}, true, -1, 0.96)
        a.wait(2.06)
        a.spears({a.clamp(ghost.x - 42, -125, 125), a.clamp(ghost.x + 42, -125, 125)}, false, 1, 0.92)
        a.wait(1.86)
        a.cue("flower", 2)
        a.root(true, ghost.y)
        a.wait(1.75)
    else
        local mark = a.mark(6)
        a.hint("mark")
        a.wait(0.45)
        a.root(false, mark.x)
        a.wait(0.86)
        a.cue("king", 2.4)
        a.diagonal(1)
        a.wait(2.22)
        -- Return to the original mark; the new line begins its windup only AFTER the pull.
        recall(mark)
        a.plant(mark.x, 5.0)
        a.cue("burrow", 1.5)
        local far = mark.x > 0 and -87 or 87
        a.tunnel(mark.x, far, 1.15)
        a.wait(1.20)
        a.surface(far, 2.6)
        a.bloom(far, -55, 0.13)
        a.wait(1.00)
        a.crossfire()
        a.wait(1.12)
        a.cue("king", 2)
        a.spears({mark.y}, true, -1, 0.98)
        a.wait(2.14)
    end
end

function duets.hedge(a, kingFirst)
    if kingFirst then
        -- The weapon stays embedded. Follow the moving mound up to its tooth.
        local tooth = -54
        a.hint("pin")
        a.plant(tooth, 8.5)
        a.cue("burrow", 2.1)
        a.hint("tunnel")
        a.tunnel(128, tooth, 1.65)
        a.wait(1.72)
        a.surface(tooth, 2.7)
        a.wait(0.80)
        a.returning(tooth, -51, 0.53)
        a.wait(1.48)
        -- A new hedge grows out of the landing side. The king pulls his weapon back across its wake.
        a.cue("flower", 3.0)
        a.hint("hedge")
        a.hedge(1, 24)
        -- Sweep the first opening as the fourth wall sends the SOUL to the other one.
        a.wait(a.breach and 1.76 or 3.02)
        a.cue("king", 2.3)
        a.hint("pierce")
        a.spears({24}, true, -1, 1.08)
        a.wait(2.24)
    else
        local gap = -23
        a.hedge(1, gap)
        a.wait(a.breach and 1.80 or 2.50)
        -- Exactly the same lane as the open gate. The long gold warning starts while the wall is still moving.
        a.cue("king", 2.9)
        a.hint("pierce")
        a.spears({gap}, true, 1, 1.60)
        a.wait(2.82)
        a.cue("flower", 3)
        a.bloom(116, gap, pi - 0.22)
        a.wait(1.62)
        a.hint("turn")
        a.hedge(-1, 28)
        a.wait(a.breach and 2.12 or 2.90)
        a.cue("king", 2.2)
        -- The final lance cuts across the moving wall instead of repeating the first thrust.
        a.hint("cross")
        a.diagonal(-1)
        a.wait(2.12)
    end
end

function duets.bloom(a, kingFirst)
    if kingFirst then
        local x = 70
        a.hint("pin")
        a.plant(x, 8.5)
        a.cue("flower", 3.2)
        a.bloom(x, -47, 0.13)
        a.wait(2.45)
        a.tunnel(x, -70, 1.06)
        a.wait(1.15)
        a.surface(-70)
        a.bloom(-70, -47, 0.46)
        a.wait(0.94)
        a.crossfire()
        a.wait(1.10)
        a.cue("king", 2.2)
        a.spears({-70, 70}, false, 1, 0.95)
        a.wait(1.91)
        a.cue("flower", 3.1)
        a.hint("rebound")
        a.returning(0, -49, pi / 2)
        a.wait(1.05)
        a.cue("king", 2.2)
        a.diagonal(-1)
        a.wait(2.31)
    else
        local x, y = -70, 23
        a.bloom(x, y, 0.15)
        a.wait(1.15)
        a.cue("king", 2.2)
        a.hint("pierce")
        a.spears({y}, true, 1, 0.97)
        a.wait(2.13)
        -- The pierced bud scatters a second flowering on the far bank and below it.
        a.cue("flower", 4.3)
        a.bloom(74, y, -0.22)
        a.wait(1.05)
        a.bloom(20, -45, 0.28)
        a.wait(1.35)
        a.cue("king", 2.0)
        a.spears({20, 74}, false, 1, 0.93)
        a.wait(1.84)
        a.cue("flower", 2.8)
        a.bloom(x, y, 0.46)
        a.crossfire()
        a.wait(2.95)
    end
end

function duets.afterimage(a, kingFirst, secondLap)
    local trail = {}
    if kingFirst then
        -- Remember the spaces the player picked between alternating rows of blades.
        for i = 1, 3 do
            trail[i] = a.mark(8)
            local across = i == 2
            local lane = across and trail[i].y or trail[i].x
            local lanes = {lane}
            if not a.breach then lanes[2] = lane + (lane > 0 and -48 or 48) end
            a.spears(lanes, across, across and -1 or 1, 0.85)
            a.wait(1.32)
        end
        a.cue("flower", 4.8)
        a.recall(trail[1])
        if secondLap then a.retrace(trail) end
        for i = 1, 3 do a.footprint(trail[i], 1.02 + (i - 1) * 0.52) end
        a.wait(1.18)
        a.crossfire()
        a.wait(1.30)
        a.hint("rebound")
        a.returning(trail[3].x, trail[3].y, trail[3].x > 0 and pi or 0)
        a.wait(2.74)
        a.cue("king", 2.2)
        a.spears({trail[2].y}, true, 1, 0.96)
        a.wait(2.12)
    else
        for i = 1, 4 do
            trail[i] = a.mark(7.5)
            if i == 1 then a.root(true, trail[i].y) end
            if i == 3 then a.root(false, trail[i].x) end
            a.wait(0.73)
        end
        a.cue("king", 2.3)
        a.hint("replay")
        a.diagonal(1)
        a.wait(2.02)
        a.cue("flower", 3.4)
        a.recall(trail[1])
        if secondLap then a.retrace(trail) end
        for i = 4, 1, -1 do a.footprint(trail[i], 1.04 + (4 - i) * 0.42) end
        a.wait(1.30)
        a.crossfire()
        a.wait(1.24)
        a.cue("king", 4.0)
        a.hint("cross")
        a.spears({trail[2].y}, true, 1, 0.93)
        a.wait(2.10)
        a.spears({trail[1].x}, false, 1, 0.95)
        a.wait(1.91)
    end
end

function duets.volley(a, kingFirst)
    local function aimedReply(x, y)
        if not a.breach then a.returning(x, y, math.atan(Player.y - y, Player.x - x)) end
    end
    if kingFirst then
        local stakes = a.breach and {-85, 85} or {-85, 0, 85}
        a.spears(stakes, false, 1, 0.95)
        a.wait(1.25)
        a.cue("flower", 4.0)
        a.hint("rebound")
        a.returning(-85, -55, 0.65)
        a.wait(0.58)
        aimedReply(85, -55)
        a.wait(0.58)
        a.returning(85, -55, pi - 0.65)
        a.wait(0.60)
        aimedReply(-85, -55)
        a.wait(0.60)
        a.cue("king", 4.4)
        a.hint("cross")
        a.diagonal(-1)
        a.wait(1.19)
        a.spears({aimX(a)}, false, 1, 0.88)
        a.wait(1.80)
        a.cue("flower", 2.2)
        a.root(true, 0)
        a.crossfire()
        a.wait(2.90)
    else
        -- Seeds ricochet back to the mouths that fired them; the king takes over their firing lanes.
        a.returning(-120, -23, 0.08)
        a.wait(0.62)
        aimedReply(120, -47)
        a.wait(0.63)
        a.returning(120, 23, pi + 0.08)
        a.wait(0.61)
        aimedReply(-120, 47)
        a.wait(0.62)
        a.cue("king", 3.9)
        a.diagonal(1)
        a.wait(1.22)
        a.diagonal(-1)
        a.wait(1.98)
        a.cue("flower", 2.2)
        a.hint("split")
        a.root(false, 0)
        a.crossfire()
        a.wait(1.65)
        a.cue("king", 2.6)
        a.hint("cross")
        a.spears(a.breach and {-75, 75} or {-75, 0, 75}, false, 1, 0.92)
        a.wait(2.35)
    end
end

function duets.vents(a, kingFirst)
    if kingFirst then
        a.fire({-77, 9, 79})
        a.cue("burrow", 1.75)
        a.hint("tunnel")
        a.tunnel(-77, 79, 1.35)
        a.wait(1.42)
        a.surface(79, 2.6)
        a.vents(23)
        a.wait(1.08)
        a.cue("king", 2)
        a.diagonal(-1)
        a.wait(2.12)
        a.cue("flower", 2.5)
        a.vents(-8)
        a.crossfire()
        a.wait(2.76)
    else
        a.surface(-70)
        a.tunnel(-70, 70, 1.18)
        a.wait(1.24)
        a.surface(70)
        a.vents(0)
        a.wait(1.38)
        a.cue("king", 4.3)
        -- The fire hangs above the three channels Flowey just opened.
        a.fire({0, -58, 58})
        a.cue("flower", 2.7)
        a.vents(28)
        a.wait(1.23)
        a.cue("king", 2.1)
        a.diagonal(1)
        a.wait(2.10)
    end
end

function duets.scythes(a, kingFirst)
    if kingFirst then
        a.hint("pin")
        a.plant(0, 7.2)
        a.cue("flower", 3.4)
        a.hint("scythes")
        a.scythe(0, 0.15, 1)
        a.wait(1.30)
        a.cue("king", 2.1)
        a.hint("cross")
        a.diagonal(1)
        a.wait(1.90)
        -- After the cut, the two halves grow shorter hooked arcs around separate hubs.
        a.cue("flower", 4.1)
        a.scythe(-71, 0.08, -1)
        a.wait(0.92)
        a.scythe(71, pi - 0.08, 1)
        a.wait(1.10)
        a.crossfire()
        a.wait(1.48)
        a.cue("king", 2)
        a.spears({-71, 71}, false, 1, 0.95)
        a.wait(1.86)
    else
        a.scythe(-50, 0.45, 1)
        a.wait(1.16)
        a.crossfire()
        a.wait(1.40)
        a.cue("king", 2.4)
        a.hint("pin")
        a.plant(52, 5.5)
        a.cue("burrow", 1.5)
        a.tunnel(-50, 52, 1.08)
        a.wait(1.14)
        a.cue("flower", 3.2)
        a.hint("turn")
        a.cue("surface", 0.36)
        a.scythe(52, pi - 0.45, -1)
        a.wait(1.44)
        a.cue("king", 2.1)
        a.diagonal(-1)
        a.wait(2.11)
        a.cue("flower", 2.6)
        a.returning(52, 0, pi)
        a.wait(3.23)
    end
end

function duets.weave(a, kingFirst)
    if kingFirst then
        a.spears({-55, 55}, false, 1, 1.0)
        a.wait(2.50)
        a.cue("flower", 4.0)
        a.weave(1, true)
        a.wait(1.27)
        a.cue("king", 2.2)
        a.hint("cross")
        a.diagonal(-1)
        a.wait(2.13)
        -- The crosswise pass turns the vertical loom on its side.
        a.cue("flower", 4)
        a.hint("turn")
        a.weave(-1, false)
        a.wait(1.42)
        a.crossfire()
        a.wait(2.56)
    else
        a.weave(1, false)
        a.wait(1.25)
        a.crossfire()
        a.wait(1.50)
        a.cue("king", 2.2)
        a.hint("pin")
        a.plant(67, 6.3)
        a.cue("flower", 4.2)
        a.hint("turn")
        a.weave(-1, false)
        a.wait(1.50)
        -- The pinned thread winds onto its own shaft and unspools as a returning fan.
        a.returning(67, -42, pi - 0.44)
        a.wait(1.41)
        a.cue("king", 2.1)
        a.diagonal(1)
        a.wait(1.96)
    end
end

function duets.switchback(a, kingFirst, secondLap)
    local dir = kingFirst and 1 or -1
    if kingFirst then
        a.spears({-48, 48}, false, 1, 0.90)
        a.wait(0.82)
    end
    for pass = 1, 3 do
        local gap = dir * (pass == 2 and 32 or 24)
        a.cue("flower", 1.1)
        a.hedgeRow(dir, gap, 0.72)
        if secondLap then
            -- The two banks meet at one open gate. The third wall sweeps
            -- across that gate at right angles, so the SOUL has to turn.
            a.hedgeRow(-dir, gap, 0.72)
            a.wait(1.40)
            local exitX = a.clamp(Player.x + dir * 36, -94, 94)
            a.hedgeRow(dir, exitX, 0.94, true)
            a.cue("king", 2.10)
            a.spears({exitX - 36 * dir}, false, 1, 0.86)
            a.wait(2.40)
        else
            -- Cross the first wall, then change height for the second.
            a.hedgeRow(dir, -gap, 1.53)
            a.wait(0.87)
            a.cue("king", 2.45)
            a.spears({aimX(a)}, false, 1, 0.86)
            a.wait(2.65)
        end
        dir = -dir
    end
end

function duets.iris(a, kingFirst, secondLap)
    if kingFirst then
        a.spears({-42, 42}, true, 1, 0.89)
        a.wait(1.05)
    end
    for pulse = 1, 3 do
        local x = a.clamp(Player.x, -102, 102)
        local y = a.clamp(Player.y, -40, 40)
        local opening = x > 0 and pi or 0
        local turn = (pulse == 2 and -1 or 1) * (kingFirst and 1 or -1)
        a.cue("flower", 1.65)
        if secondLap then
            -- Both rings ride the same moving centre. Their pale tips mark
            -- a single rotating exit through the two contracting shells.
            local travel = x > 0 and -66 or 66
            local angle = opening - turn * 0.48
            a.halo(x, y, 62, angle, turn * 0.42, -15, 2.40, travel)
            a.halo(x, y, 102, angle, turn * 0.42, -24, 2.40, travel)
            a.wait(1.20)
        else
            a.halo(x, y, 80, opening, turn * 0.13, -28, 2.28)
            a.wait(0.56)
            a.halo(x, y, 18, opening, -turn * 0.13, 30, 2.20)
            a.wait(0.64)
        end
        a.cue("king", 2.25)
        if kingFirst then
            a.spears({x}, false, 1, 0.92)
            a.wait(2.36)
        else
            -- Fire from behind the rings, leaving the central opening ahead.
            a.emberFan(x > 0 and 1 or -1)
            a.wait(1.86)
        end
    end
end

function duets.fuse(a, kingFirst, secondLap)
    local dir = kingFirst and 1 or -1
    if kingFirst then
        a.plant(-96 * dir, 5.2)
    end
    for pass = 1, 2 do
        local y = pass == 1 and -56 or 56
        a.cue("flower", 2.1)
        a.bloom(-96 * dir, y, 0.16 * dir)
        if secondLap then a.bloom(96 * dir, -y, -0.16 * dir) end
        a.wait(1.00)
        if secondLap then
            a.bloom(-48 * dir, y / 2, -0.16 * dir)
            a.bloom(48 * dir, -y / 2, 0.16 * dir)
        else
            a.bloom(0, y, -0.16 * dir)
        end
        a.wait(0.59)
        -- The king strikes while the last bud lights. On his opening route
        -- he sweeps across the fuse; on hers he drops a lance onto her trail.
        a.cue("king", 1.9)
        if kingFirst then
            a.spears({aimY(a)}, true, dir, 0.96)
        else
            a.spears({aimX(a)}, false, 1, 0.96)
        end
        a.wait(0.54)
        a.cue("flower", 3.65)
        if secondLap then a.bloom(0, 0, 0.16 * dir)
        else a.bloom(96 * dir, y, 0.16 * dir) end
        a.wait(3.78)
        -- With two lit ends, flipping just the height crosses the other diagonal.
        if not secondLap then dir = -dir end
    end
end

return duets
