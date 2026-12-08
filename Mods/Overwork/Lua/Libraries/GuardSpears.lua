-- The king's spears thrown at the green SOUL's shield in its 92 px box, shared
-- by the duet (Libraries/PhaseTwoSoulBeats.lua) and the barrier
-- (Libraries/BarrierForge.lua). A red spear flies straight in from its side.
-- A yellow spear flies in, circles round the heart on a visible arc, holds for
-- a beat behind it and then strikes from the opposite side: guard the side
-- behind it.
--
-- A spear the shield stops recoils off it and fades; one that gets through
-- stabs into the heart and fades. Every spear carries shieldSide (the side to
-- guard) and shieldAt (Time.time of contact) for replays and tests.
local angles = {0, 90, 180, 270} -- right, up, left, down: where each side lies from the heart
local opposite = {3, 4, 1, 2}
local shieldRadius, startRadius, orbitRadius, heartRadius = 24, 68, 50, -6
-- A yellow spear's pause behind the heart, and how long a stopped spear recoils.
-- The hold is long enough to see where it now points before it strikes.
local aimHold, recoilTime = 0.20, 0.16
-- Afterimages trail the circling spear this many seconds apart.
local trailGap, trailAlpha = 0.035, {0.40, 0.24, 0.12}
local function unit(u) return math.max(0, math.min(1, u)) end
local function ease(u) u = unit(u); return u * u * (3 - 2 * u) end

-- The fraction of a straight flight at which the point reaches the shield.
local straightContact
do
    local low, high = 0, 1
    for _ = 1, 30 do
        local mid = (low + high) / 2
        if 62 - 74 * ease(mid) > shieldRadius then low = mid else high = mid end
    end
    straightContact = high
end
-- The part of a yellow spear's last lunge spent reaching the shield.
local lungeContact = (orbitRadius - shieldRadius) / (orbitRadius + 12)

-- look.image / look.yellowImage: red and yellow art. look.upright: the art
-- points up rather than right. look.length: the art's length along its point
-- in pixels; look.scale = {along, across} the point. look.mark: an optional
-- lane arrow shown on a red spear's side during its windup.
return function(look)
    local volley = {}
    local shots = {}
    local spin = 1

    local along, across = look.scale[1], look.scale[2]
    local turn = look.upright and -90 or 0
    local function scaled(sprite)
        if look.upright then sprite.Scale(across, along) else sprite.Scale(along, across) end
    end

    -- Seconds from a throw to the spear's contact with the shield.
    function volley.contact(lead, flight, yellow, approach, whip)
        if yellow then return lead + approach + whip + aimHold + flight * lungeContact end
        return lead + flight * straightContact
    end
    -- Seconds from a throw until the spear has faded.
    function volley.length(lead, flight, exitTime, yellow, approach, whip)
        if yellow then return lead + approach + whip + aimHold + flight + exitTime end
        return lead + flight + exitTime
    end

    -- side: where the spear appears. lead: seconds of windup before it flies.
    -- A red spear takes flight seconds for its whole lunge. A yellow one takes
    -- approach seconds to reach its orbit, whip seconds to circle the heart and
    -- flight seconds for its last lunge. exitTime: how long it fades after.
    function volley.throw(side, lead, flight, exitTime, yellow, approach, whip)
        local p = CreateProjectile(yellow and look.yellowImage or look.image, 0, 0, "BelowPlayer")
        scaled(p.sprite)
        p.ppcollision = true
        local shot = {p = p, side = side, start = Time.time, lead = lead, flight = flight, exitTime = exitTime,
                      yellow = yellow, approach = approach or 0, whip = whip or 0, spin = spin,
                      guard = yellow and opposite[side] or side, halfLength = look.length * along / 2}
        spin = -spin
        shot.contact = volley.contact(lead, flight, yellow, shot.approach, shot.whip)
        shot.length = volley.length(lead, flight, exitTime, yellow, shot.approach, shot.whip)
        p.SetVar("shieldSide", shot.guard)
        p.SetVar("shieldAt", shot.start + shot.contact)
        if look.mark and not yellow then
            local mark = CreateSprite(look.mark, "BelowPlayer")
            mark.Scale(0.8, 0.8)
            mark.color32 = look.markTint or {255, 220, 116}
            mark.rotation = angles[side] + 180
            local radians = math.rad(angles[side])
            mark.MoveTo(Player.absx + 51 * math.cos(radians), Player.absy + 51 * math.sin(radians))
            shot.mark = mark
        end
        if yellow then
            shot.trail = {}
            for k = 1, #trailAlpha do
                local ghost = CreateSprite(look.yellowImage, "BelowPlayer")
                scaled(ghost)
                ghost.alpha = 0
                shot.trail[k] = ghost
            end
        end
        shots[#shots + 1] = shot
        volley.place(shot, 0)
        return shot
    end

    -- Radius of the point, the angle it lies at and how far it has faded,
    -- age seconds after the throw.
    local function course(shot, age)
        local fa = age - shot.lead
        local home = angles[shot.side]
        if shot.stoppedAt then
            -- Stopped by the shield: recoil outwards along the same line.
            local recoil = (age - shot.stoppedAt) / recoilTime
            return shieldRadius + 18 * ease(recoil), shot.stoppedAngle, unit(recoil)
        end
        if fa < 0 then return startRadius - 6 * ease(age / shot.lead), home, 0 end
        if not shot.yellow then
            local exit = unit((fa - shot.flight) / shot.exitTime)
            return math.max(heartRadius, 62 - 74 * ease(fa / shot.flight)), home, exit
        end
        if fa < shot.approach then
            return 62 - (62 - orbitRadius) * ease(fa / shot.approach), home, 0
        end
        local turned = fa - shot.approach
        if turned < shot.whip then
            -- An even arc, slow enough to follow with the eye.
            return orbitRadius, home + shot.spin * 180 * turned / shot.whip, 0
        end
        local behind = home + shot.spin * 180
        local held = turned - shot.whip
        if held < aimHold then
            -- Draw back a little before the strike.
            return orbitRadius + 4 * math.sin(math.pi * held / aimHold), behind, 0
        end
        local lunge = held - aimHold
        local exit = unit((lunge - shot.flight) / shot.exitTime)
        return math.max(heartRadius, orbitRadius - (orbitRadius + 12) * lunge / shot.flight), behind, exit
    end

    local function pose(sprite, radius, angle, halfLength)
        local centre = radius + halfLength
        local radians = math.rad(angle)
        return centre * math.cos(radians), centre * math.sin(radians), angle + 180 + turn
    end

    function volley.place(shot, age)
        local radius, angle, exit = course(shot, age)
        local x, y, rotation = pose(shot.p.sprite, radius, angle, shot.halfLength)
        shot.p.MoveTo(x, y)
        shot.p.sprite.rotation = rotation
        local fa = age - shot.lead
        shot.p.sprite.alpha = fa < 0 and not shot.stoppedAt and (0.45 + 0.55 * ease(age / shot.lead)) or 1 - ease(exit)
        if shot.mark then shot.mark.alpha = fa < 0 and (0.45 + 0.50 * math.abs(math.sin(age * 12))) or 0 end
        if shot.trail then
            -- Afterimages follow the spear round its arc and vanish once it holds.
            local circling = not shot.stoppedAt and fa >= shot.approach and fa < shot.approach + shot.whip + trailGap * #trailAlpha
            local cx, cy = Player.absx - Player.x, Player.absy - Player.y
            for k, ghost in ipairs(shot.trail) do
                if circling then
                    local r, a = course(shot, age - k * trailGap)
                    local gx, gy, gr = pose(ghost, r, a, shot.halfLength)
                    ghost.MoveToAbs(cx + gx, cy + gy)
                    ghost.rotation = gr
                    ghost.alpha = trailAlpha[k]
                else
                    ghost.alpha = 0
                end
            end
        end
        return radius, fa, exit
    end

    local function finish(i)
        local shot = shots[i]
        if shot.p.isactive then shot.p.Remove() end
        if shot.mark then shot.mark.Remove() end
        if shot.trail then
            for _, ghost in ipairs(shot.trail) do ghost.Remove() end
        end
        table.remove(shots, i)
    end

    -- Returns the guarded side when the shield stops a spear this frame.
    function volley.update(facing)
        local blocked
        for i = #shots, 1, -1 do
            local shot = shots[i]
            local age = Time.time - shot.start
            local done = shot.stoppedAt and age - shot.stoppedAt >= recoilTime or not shot.stoppedAt and age >= shot.length
            if not shot.p.isactive or done then
                finish(i)
            else
                local radius, fa, exit = volley.place(shot, age)
                if fa >= 0 and not shot.live then
                    shot.p.SetVar("danger", "trident")
                    shot.live = true
                end
                local lunging = fa >= shot.approach + (shot.yellow and shot.whip + aimHold or 0)
                if fa >= 0 and lunging and not shot.passedShield and radius <= shieldRadius then
                    shot.passedShield = true
                    if facing == shot.guard then
                        blocked = shot.guard
                        local _, angle = course(shot, age)
                        shot.stoppedAt, shot.stoppedAngle = age, angle
                        shot.p.SetVar("danger", nil)
                        volley.place(shot, age)
                    end
                end
                -- A spear that reached the heart has struck; halfway through its
                -- fade it stops being dangerous.
                if exit > 0.5 and shot.live then shot.p.SetVar("danger", nil) end
            end
        end
        return blocked
    end

    function volley.busy() return #shots > 0 end

    function volley.remove()
        for i = #shots, 1, -1 do finish(i) end
    end
    return volley
end
