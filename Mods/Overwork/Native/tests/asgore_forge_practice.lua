-- Play each tier through the practice menu and observe the actual projectiles.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local choose, step, finish = EnemyDialogueEnding, Update, DefenseEnding
local tier, current = 1, nil
local pieces, warnedAt, armedAt, previousLead
local name, tired
local wheelShots, wheelRingLanes, thrusts, lastGuide
local attackWarnings, longestLead, fallingRings, ringTips

function EnemyDialogueEnding()
    choose()
    name = possible_attacks[1]
    assert(attackTier == tier and practiceTier == tier)
    tired = name == "ASGORE_phase1_kiln" or name == "ASGORE_phase1_vise" or name == "ASGORE_phase1_firepress"
    assert(enemies[1].exhausted == tired)
    current, pieces, warnedAt, armedAt = nil, {}, nil, nil
    wheelShots, wheelRingLanes, thrusts, lastGuide = {}, {}, {}, nil
    attackWarnings, longestLead, fallingRings, ringTips = {}, 0, {}, {}
end

function Update()
    step()
    if GetCurrentState() ~= "DEFENDING" then
        Input = {Confirm = Time.frameCount % 8 == 0 and 1 or 0}
        return
    end
    Player.ForceHP(99)
    local wave = Wave[1]
    if wave ~= current then
        current = wave
        assert(wave.scriptname == name)
        local create = wave.CreateProjectile
        local ringMarker = "asgore_phase2/strikes/ember0" -- every difficulty shows the ember (Libraries/Telegraphs.lua)
        wave.CreateProjectile = function(image, x, y, ...)
            local p = create(image, x, y, ...)
            if image == "asgore_phase1/attack/forge/wheel_axle" or (name == "ASGORE_phase1_starburst" and image == "asgore_phase1/attack/forge/volley_cinder0") then
                attackWarnings[#attackWarnings + 1] = {p = p, at = Time.wave}
            elseif image == "asgore_phase1/attack/forge/falling_ring_tip" then
                ringTips[#ringTips + 1] = p
            elseif #ringTips > 0 and image == ringMarker then
                assert(#ringTips == 2, "falling ring must mark both ends of its opening")
                local a, b = ringTips[1], ringTips[2]
                local dx, dy = b.x - a.x, b.y - a.y
                fallingRings[#fallingRings + 1] = {a=a, b=b, x=x, tipY=a.y, at=Time.wave,
                    startAngle=math.atan(dy,dx), startFacing=a.sprite.rotation, span=math.sqrt(dx^2+dy^2)}
                if name == "ASGORE_phase1_firewheel" then wheelRingLanes[#wheelRingLanes + 1] = x end
                ringTips = {}
            end
            if name == "ASGORE_phase1_firewheel" and image == "firebullet0" then
                wheelShots[#wheelShots + 1] = {p = p, x = x, y = y, warning = Time.wave}
            elseif name == "ASGORE_phase1_kiln" then
                if image == "asgore_phase1/attack/forge/kiln_lane0" then
                    lastGuide = Time.wave
                elseif image == "asgore_phase1/attack/forge/kiln_trident" then
                    assert(lastGuide and Time.wave - lastGuide >= 0.70, "kiln thrust without an advance warning")
                    thrusts[#thrusts + 1] = {p = p, x = x, y = y}
                    lastGuide = nil
                end
            end
            if not armedAt and tired then
                pieces[#pieces + 1] = p
            end
            return p
        end
    end
    -- Simultaneous rings and fireballs have their own cues. Time the actual
    -- shell detonation / wheel ignition from that object's first appearance.
    for i = #attackWarnings, 1, -1 do
        local warning = attackWarnings[i]
        if not warning.p.isactive or warning.p.GetVar("type") == "stream" then
            longestLead = math.max(longestLead, Time.wave - warning.at)
            table.remove(attackWarnings, i)
        end
    end
    for _, ring in ipairs(fallingRings) do
        local a, b = ring.a, ring.b
        if a.isactive and b.isactive then
            if a.GetVar("type") then
                assert(Time.wave - ring.at >= 1.08 and b.GetVar("type") == "stream" and a.ppcollision and b.ppcollision)
                local dx, dy = b.x - a.x, b.y - a.y
                local scale = math.sqrt(dx^2 + dy^2) / ring.span
                local turn = (math.deg(math.atan(dy,dx) - ring.startAngle) + 180) % 360 - 180
                local facingError = (a.sprite.rotation - ring.startFacing - turn + 180) % 360 - 180
                assert(math.abs(facingError) < 0.1, "tip sprite did not rotate with the live opening")
                if scale > 1.25 then ring.expanded = true end
                if ring.expanded and scale < 1.15 then ring.contracted = true end
                if turn * (ring.x < 0 and 1 or -1) > 50 and a.y < -10 then ring.crossed = true end
            else
                assert(not b.GetVar("type") and math.abs(a.y - ring.tipY) < 0.01, "ring moved during its warning")
            end
        end
    end
    if not armedAt then
        for _, piece in ipairs(pieces) do
            if piece.isactive then
                if piece.GetVar("type") then
                    if warnedAt then armedAt = Time.wave end
                else warnedAt = warnedAt or Time.wave end
            end
        end
    end
    for _, shot in ipairs(wheelShots) do
        if shot.p.isactive then
            if shot.p.GetVar("type") == "falling" then
                assert(Time.wave - shot.warning >= 0.54, "fireball launched without warning")
                if shot.p.x * shot.x < 0 and shot.p.y == shot.y then shot.crossed = "horizontal"
                elseif shot.p.y * shot.y < 0 and shot.p.x == shot.x then shot.crossed = "vertical" end
            else
                assert(not shot.p.GetVar("type") and shot.p.x == shot.x and shot.p.y == shot.y)
            end
        end
    end
    local thrust = thrusts[#thrusts]
    if thrust and thrust.p.isactive then
        assert(thrust.p.GetVar("type") == "trident")
        local vertical = tier == 5 and #thrusts % 2 == 0
        local along = vertical and thrust.p.y or thrust.p.x
        local start = vertical and thrust.y or thrust.x
        assert(vertical and thrust.p.x == thrust.x or not vertical and thrust.p.y == thrust.y)
        if along * start < 0 then thrust.entered = true end
        if thrust.entered and math.abs(along - start) < 8 then thrust.retracted = true end
    end
end

function DefenseEnding()
    local lead = longestLead
    if name == "ASGORE_phase1_starburst" or name == "ASGORE_phase1_firewheel" then
        assert(#fallingRings > 0, "missing descending fire ring")
        for _, ring in ipairs(fallingRings) do
            assert(ring.crossed and ring.contracted, "ring did not rotate its opening and change diameter during descent")
        end
    else
        assert(warnedAt and armedAt, "missing warning or live hazard")
        lead = armedAt - warnedAt
    end
    assert(lead > 0.6 and (not previousLead or lead < previousLead), "incorrect windup for tier " .. tier)
    if name == "ASGORE_phase1_firewheel" then
        assert(#wheelRingLanes == 3, "expected one ring for each of the three sweeps")
        for i, x in ipairs(wheelRingLanes) do
            local side = i % 2 == 1 and -1 or 1
            assert(side * x >= 70, "ring must fall on the alternating outer lane")
        end
        assert(#wheelShots == ({0, 0, 0, 3, 6})[tier], "wrong fireball count on tier " .. tier)
        for i, shot in ipairs(wheelShots) do
            assert(shot.crossed == (tier == 5 and i % 2 == 0 and "vertical" or "horizontal"),
                   "fireball did not cross the arena on its warned lane")
        end
    elseif name == "ASGORE_phase1_kiln" then
        assert(#thrusts == ({0, 0, 0, 5, 11})[tier], "wrong trident count on tier " .. tier)
        for _, thrust in ipairs(thrusts) do assert(thrust.retracted, "kiln thrust missed its return stroke") end
    end
    previousLead = lead
    finish()
    if tier == 5 then
        print("verified five tiers of " .. name)
        State("DONE")
    else
        tier = tier + 1
        practiceTier = tier
        State("ENEMYDIALOGUE")
    end
end
