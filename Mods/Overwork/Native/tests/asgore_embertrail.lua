dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local start, update, choose, finish = EncounterStarting, Update, EnemyDialogueEnding, DefenseEnding
local tier, trail, stage = 1, 0, nil
local marks, tracked, lit, touched, overlap = {}, nil, 0, 0, false
local bolts, boltHits, movingTargets = {}, 0, 0
local sawLead, lastIgnitionRank = false, {}
local trailStart, startCount, lastSide, verticalShots
local gates = {}
local corner = 1
local route = {{81, 0}, {81, 53}, {-81, 53}, {-81, -53}, {81, -53}}

function EncounterStarting()
    start()
    local animate = SetAsgoreTrailGesture
    function SetAsgoreTrailGesture(nextStage, duration)
        animate(nextStage, duration)
        stage = nextStage
        if stage == "record" then
            trail, trailStart, startCount = trail + 1, Time.wave, #marks
            for _, mark in ipairs(marks) do
                if mark.shot.isactive and mark.shot.GetVar("type") == "fire" then overlap = true end
            end
        elseif stage == "windup" then
            assert(Time.wave - trailStart >= 2.98 and duration >= ({0.82, 0.64, 0.50, 0.46, 0.42})[tier])
            assert(#marks - startCount >= (trail == 1 and 1 or 5))
            if trail == 1 then assert(#marks == 1, "standing still stacked embers") end
            local pincer = tier == 5 or (tier == 4 and trail % 2 == 0)
            for i = startCount + 1, #marks do
                local rank = i - startCount
                if pincer then
                    rank = math.min(rank, #marks - i + 1)
                    if i > (#marks + startCount + 1) / 2 then
                        marks[i].opposite = marks[#marks - i + startCount + 1]
                    end
                end
                marks[i].rank, marks[i].trail = rank, trail
            end
        end
    end
end

function EnemyDialogueEnding()
    choose()
    assert(attackTier == 5, "practice should select the fifth trail tier")
    attackTier = tier
end

function Update()
    update()
    if GetCurrentState() ~= "DEFENDING" then
        Input = {Confirm = Time.frameCount % 8 == 0 and 1 or 0}
        return
    end
    -- The replay deliberately walks into fire on all five tiers.
    Player.SetMaxHPShift(99, 0, true, false, false)
    Player.hp = Player.maxhp
    local wave = Wave[1]
    if tracked ~= wave then
        tracked = wave
        local spawn, hit = wave.CreateProjectile, wave.OnHit
        local createSprite = wave.CreateSprite
        wave.CreateSprite = function(name, layer)
            local sprite = createSprite(name, layer)
            if name == "px" then bolts[#bolts].dot = sprite end
            return sprite
        end
        wave.CreateProjectile = function(name, x, y, layer)
            assert(layer == "ArenaClipped")
            local shot = spawn(name, x, y, layer)
            if name == "hitbox_fire" then
                if math.abs(x) == Arena.width / 2 - 8 then
                    assert(not lastSide or x == -lastSide)
                    lastSide = x
                else
                    assert(tier >= 3 and stage == "strike" and math.abs(y) == Arena.height / 2 - 8)
                    verticalShots = (verticalShots or 0) + 1
                end
                bolts[#bolts + 1] = {shot = shot, x = x, y = y, tx = Player.x, ty = Player.y, at = Time.wave}
            elseif name == "asgore_phase1/attack/forge/fire0" then
                local gate = gates[#gates]
                if not gate or gate.born ~= Time.wave then
                    gate = {born = Time.wave, units = {}}
                    gates[#gates + 1] = gate
                end
                gate.units[#gate.units + 1] = {shot = shot, x = x, y = y}
            else
                assert(stage == "record" and x == Player.x and y == Player.y)
                marks[#marks + 1] = {shot = shot, x = x, y = y}
            end
            return shot
        end
        wave.OnHit = function(shot)
            local before, limit = Player.hp, Player.maxhp
            hit(shot)
            local kind = shot.GetVar("type")
            if kind == "gate_fire" then
                assert(Player.hp == before - 1 and Player.maxhp == limit - 1 and not Player.isHurting)
            elseif kind == "fire" or kind == "aimed_fire" then
                assert(Player.hp == before - 1 and Player.maxhp == limit - 1 and not Player.isHurting)
                if kind == "fire" then touched = touched + 1 else boltHits = boltHits + 1 end
            else
                assert(Player.hp == before and Player.maxhp == limit, "a warning or cooling coal dealt damage")
            end
        end
    end
    for _, gate in ipairs(gates) do
        local first = gate.units[1]
        if first.shot.isactive and not gate.hot then
            local horizontal = first.x ~= gate.units[2].x
            local opening = 0
            for i, unit in ipairs(gate.units) do
                local prev = gate.units[math.max(1, i - 1)]
                opening = math.max(opening, horizontal and unit.x - prev.x or unit.y - prev.y)
                if unit.shot.GetVar("type") == "gate_warning" then
                    assert(unit.shot.x == unit.x and unit.shot.y == unit.y)
                end
            end
            assert(opening >= ({72, 64, 58, 52, 48})[tier], "no traversable opening")
            gate.hot = first.shot.GetVar("type") == "gate_fire"
            if gate.hot then assert(Time.wave - gate.born >= ({1.02, 0.94, 0.87, 0.80, 0.74})[tier] - 0.001) end
        end
    end
    for _, bolt in ipairs(bolts) do
        if bolt.shot.isactive then
            local dx, dy = bolt.shot.x - bolt.x, bolt.shot.y - bolt.y
            if bolt.shot.GetVar("type") == "aim" then
                assert(dx == 0 and dy == 0, "aim moved before launch")
                local gx, gy = bolt.dot.absx - bolt.shot.absx, bolt.dot.absy - bolt.shot.absy
                if bolt.warned then
                    assert(math.abs(gx - bolt.gx) + math.abs(gy - bolt.gy) < 0.01, "aim changed after the warning")
                else
                    bolt.gx, bolt.gy = gx, gy
                    local offset = math.abs(gx * (bolt.ty - bolt.y) - gy * (bolt.tx - bolt.x)) / 32
                    if offset > 2 then sawLead = true end
                end
                bolt.warned = true
            else
                assert(bolt.warned and Time.wave - bolt.at >= ({0.70, 0.55, 0.43, 0.40, 0.36})[tier] - 0.001)
                assert(math.abs(dx * bolt.gy - dy * bolt.gx) < 0.1 and dx * bolt.gx + dy * bolt.gy >= 0,
                       "bolt left its telegraphed trajectory")
                if not bolt.flew and (Player.x ~= bolt.tx or Player.y ~= bolt.ty) then
                    movingTargets = movingTargets + 1
                end
                bolt.flew = true
            end
        end
    end
    for i, mark in ipairs(marks) do
        if mark.shot.isactive then
            assert(mark.shot.x == mark.x and mark.shot.y == mark.y)
            if not mark.lit and mark.shot.GetVar("type") == "fire" then
                local previous = lastIgnitionRank[mark.trail] or 0
                assert(mark.rank == previous or mark.rank == previous + 1, "trail ignited out of order")
                if mark.opposite then assert(mark.opposite.litAt == Time.wave, "opposite embers lit apart") end
                mark.litAt = Time.wave
                lastIgnitionRank[mark.trail] = mark.rank
                lit, mark.lit = lit + 1, true
            end
        end
    end
    Input = {}
    if touched > 0 then
        local target = route[corner]
        if trail > 1 and stage ~= "record" then
            -- Cut inside the path laid around the rim when Asgore arms it.
            target = {44 * math.cos(Time.wave * 1.2), 25 * math.sin(Time.wave * 1.2)}
        end
        local dx, dy = target[1] - Player.x, target[2] - Player.y
        if math.abs(dx) <= 1 and math.abs(dy) <= 1 then
            if target == route[corner] then corner = corner % #route + 1 end
        else
            if math.abs(dx) > 1 then Input[dx > 0 and "Right" or "Left"] = 2 end
            if math.abs(dy) > 1 then Input[dy > 0 and "Up" or "Down"] = 2 end
        end
    end
end

function DefenseEnding()
    finish()
    assert(trail == ({2, 2, 3, 3, 4})[tier] and touched > 0 and lit == #marks)
    if tier == 1 then assert(not overlap)
    elseif tier >= 3 then assert(overlap) end
    for _, mark in ipairs(marks) do assert(not mark.shot.isactive) end
    assert(#bolts == ({2, 3, 6, 7, 8})[tier] * trail and boltHits > 0 and movingTargets > 0)
    assert(sawLead == (tier >= 2), "unexpected lead aim on tier " .. tier)
    for _, bolt in ipairs(bolts) do assert(bolt.flew and not bolt.shot.isactive) end
    if tier >= 3 then assert(verticalShots == trail) end
    assert(#gates == ({1, 2, 3, 4, 8})[tier])
    for _, gate in ipairs(gates) do assert(gate.hot and not gate.units[1].shot.isactive) end
    if tier == 5 then
        print("five ember trail tiers verified")
        State("DONE")
    else
        tier, trail, lit, touched, overlap, marks = tier + 1, 0, 0, 0, false, {}
        gates, bolts, boltHits, movingTargets = {}, {}, 0, 0
        sawLead, lastIgnitionRank = false, {}
        lastSide, verticalShots, corner = nil, 0, 1
        Player.hp = Player.maxhp
        State("ENEMYDIALOGUE")
    end
end
