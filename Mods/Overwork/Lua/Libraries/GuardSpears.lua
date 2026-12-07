-- The king's spears thrown at the green SOUL's shield in its 92 px box, shared
-- by the duet (Libraries/PhaseTwoSoulBeats.lua) and the barrier
-- (Libraries/BarrierForge.lua). A red spear flies straight in from its side.
-- A yellow spear flies in, whips round the heart and strikes from the
-- opposite side: guard the side behind it.
--
-- Every spear carries shieldSide (the side to guard) and shieldAt (Time.time
-- of contact) for replays and tests.
local angles = {0, 90, 180, 270} -- right, up, left, down: where each side lies from the heart
local opposite = {3, 4, 1, 2}
local shieldRadius, startRadius, turnRadius = 24, 68, 44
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

    -- side: where the spear appears. lead: seconds of windup before it flies.
    -- A red spear takes flight seconds for its whole lunge. A yellow one takes
    -- approach seconds to reach its turn, whip seconds to circle the heart and
    -- flight seconds for its last lunge. exitTime: how long it fades after.
    function volley.throw(side, lead, flight, exitTime, yellow, approach, whip)
        local p = CreateProjectile(yellow and look.yellowImage or look.image, 0, 0, "BelowPlayer")
        if look.upright then p.sprite.Scale(across, along) else p.sprite.Scale(along, across) end
        p.ppcollision = true
        local shot = {p = p, side = side, start = Time.time, lead = lead, flight = flight, exitTime = exitTime,
                      yellow = yellow, approach = approach or 0, whip = whip or 0, spin = spin,
                      guard = yellow and opposite[side] or side, halfLength = look.length * along / 2}
        spin = -spin
        -- A yellow spear's last lunge runs at a constant speed from its turn.
        local contact = yellow and shot.approach + shot.whip + flight * (turnRadius - shieldRadius) / (turnRadius + 12)
                        or flight * straightContact
        shot.contact = lead + contact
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
        shots[#shots + 1] = shot
        volley.place(shot, 0)
        return shot
    end

    -- Radius of the point and the angle it lies at, age seconds after the throw.
    local function course(shot, age)
        local fa = age - shot.lead
        local home = angles[shot.side]
        if fa < 0 then return startRadius - 6 * ease(age / shot.lead), home, 0 end
        if not shot.yellow then
            local exit = unit((fa - shot.flight) / shot.exitTime)
            return 62 - 74 * ease(fa / shot.flight) - 57 * exit, home, exit
        end
        if fa < shot.approach then
            return 62 - (62 - turnRadius) * ease(fa / shot.approach), home, 0
        end
        local turned = fa - shot.approach
        if turned < shot.whip then
            return turnRadius, home + shot.spin * 180 * ease(turned / shot.whip), 0
        end
        local lunge = turned - shot.whip
        local exit = unit((lunge - shot.flight) / shot.exitTime)
        return turnRadius - (turnRadius + 12) * math.min(1, lunge / shot.flight) - 57 * exit, home + shot.spin * 180, exit
    end

    function volley.place(shot, age)
        local radius, angle, exit = course(shot, age)
        local centre = radius + shot.halfLength
        local radians = math.rad(angle)
        shot.p.MoveTo(centre * math.cos(radians), centre * math.sin(radians))
        shot.p.sprite.rotation = angle + 180 + turn
        local fa = age - shot.lead
        shot.p.sprite.alpha = fa < 0 and (0.45 + 0.55 * ease(age / shot.lead)) or 1 - ease(exit)
        if shot.mark then shot.mark.alpha = fa < 0 and (0.45 + 0.50 * math.abs(math.sin(age * 12))) or 0 end
        return radius, fa
    end

    local function finish(i)
        local shot = shots[i]
        if shot.p.isactive then shot.p.Remove() end
        if shot.mark then shot.mark.Remove() end
        table.remove(shots, i)
    end

    -- Returns the guarded side when the shield stops a spear this frame.
    function volley.update(facing)
        local blocked
        for i = #shots, 1, -1 do
            local shot = shots[i]
            local age = Time.time - shot.start
            local done = age - shot.lead >= shot.approach + shot.whip + shot.flight + shot.exitTime
            if not shot.p.isactive or done then
                finish(i)
            else
                local radius, fa = volley.place(shot, age)
                if fa >= 0 and not shot.live then
                    shot.p.SetVar("danger", "trident")
                    shot.live = true
                end
                local lunging = fa >= shot.approach + shot.whip
                if fa >= 0 and lunging and not shot.passedShield and radius <= shieldRadius then
                    shot.passedShield = true
                    if facing == shot.guard then
                        blocked = shot.guard
                        finish(i)
                    end
                end
            end
        end
        return blocked
    end

    function volley.busy() return #shots > 0 end
    -- Seconds from a throw to the spear's contact with the shield.
    function volley.contact(lead, flight, yellow, approach, whip)
        if yellow then return lead + approach + whip + flight * (turnRadius - shieldRadius) / (turnRadius + 12) end
        return lead + flight * straightContact
    end

    function volley.remove()
        for i = #shots, 1, -1 do finish(i) end
    end
    return volley
end
