dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, choose, finish = Update, EnemyDialogueEnding, DefenseEnding
local tier, frames = 1, 0
local leaveCoverAt = {4.2, 5.55, 5.1, 5.54, 5.18}
local minX, maxX, minY, maxY, baseY, startX, lastX
local observed = {}
local volleys
local curtain
local previousX, previousY, dragDirection, crossed

function EnemyDialogueEnding()
    choose()
    assert(attackTier == 5 and enemies[1].exhausted and enemies[1].landedHits == 20)
    attackTier = tier
end

function Update()
    update()
    Input = {}
    if GetCurrentState() ~= "DEFENDING" then
        Input.Confirm = Time.frameCount % 8 == 0 and 1 or 0
        return
    end
    frames = frames + 1
    local wave = Wave[1]
    assert(wave.scriptname == possible_attacks[1])
    if frames == 1 then
        minX, maxX = Arena.currentx, Arena.currentx
        startX = Arena.currentx
        minY, maxY, baseY = Arena.currenty, Arena.currenty, Player.y
        local hit = wave.OnHit
        if wave.scriptname == "ASGORE_phase1_bellows" then
            curtain = {}
            local create = wave.CreateProjectile
            wave.CreateProjectile = function(image, ...)
                local p = create(image, ...)
                if image == "asgore_phase1/attack/forge/fire0" then curtain[#curtain + 1] = p end
                return p
            end
        end
        if wave.scriptname == "ASGORE_phase1_drag" then
            previousX, previousY = Arena.currentx, Arena.currenty
            dragDirection, crossed = nil, {right = {}, left = {}, up = {}, down = {}}
        end
        if wave.scriptname == "ASGORE_phase1_ricochet" then
            volleys = {pending = {}, launch = 0, impact = 0, echo = 0}
            local create = wave.CreateProjectile
            wave.CreateProjectile = function(image, x, y, layer)
                local p = create(image, x, y, layer)
                if image == "asgore_phase1/attack/forge/fire0" then
                    table.insert(volleys.pending, {p = p, born = Time.wave,
                        source = layer == "BelowPlayer" and "launch" or "impact"})
                end
                return p
            end
        end
        wave.OnHit = function(p)
            if crossed and dragDirection and p.GetVar("type") == "stream" then
                local horizontal = dragDirection == "left" or dragDirection == "right"
                crossed[dragDirection][horizontal and p.absx or p.absy] = true
            end
            local before = Player.hp
            hit(p)
            if Player.hp < before then
                local kind = p.GetVar("type")
                assert(kind, "a warning dealt damage")
                if kind == "front" then
                    assert(Time.wave >= leaveCoverAt[tier], "fire passed through solid cover")
                    if tier >= 4 and Time.wave < leaveCoverAt[tier] + 0.81 then observed.reusedCoverHit = true end
                end
                if wave.scriptname == "ASGORE_phase1_cavein" and tier == 5 and kind == "trident"
                    and Time.wave >= 2.06 and Time.wave < 2.71 then
                    observed.hitInCover = true
                end
                observed[kind] = true
            end
        end
    end
    if volleys then
        for i = #volleys.pending, 1, -1 do
            local shot = volleys.pending[i]
            if shot.p.GetVar("type") == "spark" then
                local age = Time.wave - shot.born
                assert(age >= 0.26, "a ricochet spark armed during its warning")
                volleys[shot.source] = volleys[shot.source] + 1
                if age > 0.9 then volleys.echo = volleys.echo + 1 end
                table.remove(volleys.pending, i)
            end
        end
    end
    minX, maxX = math.min(minX, Arena.currentx), math.max(maxX, Arena.currentx)
    lastX = Arena.currentx
    minY, maxY = math.min(minY, Arena.currenty), math.max(maxY, Arena.currenty)
    if wave.scriptname == "ASGORE_phase1_drag" then
        local dx, dy = Arena.currentx - previousX, Arena.currenty - previousY
        previousX, previousY = Arena.currentx, Arena.currenty
        if dx ~= 0 then dragDirection = dx > 0 and "right" or "left"
        elseif dy ~= 0 then dragDirection = dy > 0 and "up" or "down" end
        -- Camp at the trailing corner, well away from every marked opening.
        Player.MoveTo(dragDirection == "left" and 100 or -100, dragDirection == "down" and 100 or -100)
        -- The summoned palm moves the rim. Both real hands keep the idle grip.
        assert(asgoreSpear.alpha == 1 and asgoreSpear.rotation == 0)
        for _, hand in ipairs({asgoreLeftHand, asgoreRightHand}) do
            assert(hand.alpha == 1 and hand.rotation == 0 and hand.x == 0 and hand.y == 0)
            assert(hand.xpivot == 0.5 and hand.ypivot == 0.5)
        end
    end
    if wave.scriptname == "ASGORE_phase1_bellows" and math.abs(Player.y - baseY) > 10 then observed.wind = true end
    if curtain then
        local left, right = math.huge, -math.huge
        for i = #curtain, 1, -1 do
            local p = curtain[i]
            if not p.isactive or p.y > Arena.height / 2 then table.remove(curtain, i)
            elseif p.y >= Arena.height / 2 - 7 then
                left, right = math.min(left, p.x), math.max(right, p.x)
            end
        end
        if left <= right then
            assert(left <= 8 - Arena.width / 2 and right >= Arena.width / 2 - 8,
                   "the bellows curtain leaves an unmarked side exit")
        end
    end
    if wave.scriptname == "ASGORE_phase1_cavein" then
        if tier == 1 and Time.wave < 1 then
            -- Wait in the opening throw's marked lane, close to the incoming tip.
            Player.MoveTo(70, 0)
        elseif tier >= 4 then
            -- Leave the middle rock after the first front crosses us but before it exits.
            -- Use the intact right rock for the return, then try the spent middle rock again.
            if Time.wave >= (tier == 4 and 2.86 or 2.71) and Time.wave < leaveCoverAt[tier] then
                Player.MoveTo(25, 0)
            else
                Player.MoveTo(70, 38)
            end
        elseif tier >= 2 and Time.wave >= 3.5 and Time.wave < leaveCoverAt[tier] then
            Player.MoveTo(-60, 38) -- The same rock still protects from the other side.
        else
            Player.MoveTo(70, Time.wave < leaveCoverAt[tier] and 38 or 62)
        end
    end
    -- Keep the test soul alive while it samples collisions over five consecutive tiers.
    Player.SetMaxHPShift(99, 0, true, false, false)
    Player.hp = Player.maxhp
end

function DefenseEnding()
    finish()
    assert(frames > 300)
    if possible_attacks[1] == "ASGORE_phase1_drag" then
        assert(maxX - minX >= 100 and (maxY - minY > 50) == (tier >= 2))
        local horizontal = ({1, 2, 2, 3, 3})[tier]
        local vertical = ({0, 1, 2, 2, 2})[tier]
        for direction, expected in pairs({right = horizontal, left = horizontal, up = vertical, down = vertical}) do
            local count = 0
            for _ in pairs(crossed[direction]) do count = count + 1 end
            assert(count == expected, ("tier %d %s shove reached the corner with %d/%d gates"):format(tier, direction, count, expected))
        end
    elseif possible_attacks[1] == "ASGORE_phase1_ricochet" then
        assert(#volleys.pending == 0)
        local impacts = 2 * ({2, 3, 3, 4, 5})[tier]
        local fan = ({5, 5, 7, 7, 9})[tier]
        local echoes = tier == 1 and 0 or impacts * (fan - 1)
        assert(volleys.launch == 2 * ({5, 7, 7, 9, 9})[tier] and volleys.impact == impacts * fan + echoes)
        assert(volleys.echo == echoes, "delayed fan missing or on the wrong tier")
    elseif possible_attacks[1] == "ASGORE_phase1_bellows" then
        assert(observed.wind, "breathing did not move the soul")
        assert((maxX - minX > 20) == (tier >= 3), "missing lateral shove on the stronger breaths")
        assert(math.abs(lastX - startX) < 0.1, "the second palm must bring the arena back")
    elseif possible_attacks[1] == "ASGORE_phase1_cavein" then
        if tier == 1 then assert(observed.trident, "the trident failed to hit the soul inside the arena") end
        if tier == 5 then assert(observed.hitInCover, "the column missed a soul standing still in shelter") end
        assert((observed.fire == true) == (tier >= 4), "shelter ember on the wrong tier or missing its hit")
        assert(observed.front, "the wave failed to hit an exposed soul")
        if tier >= 4 then assert(observed.reusedCoverHit, "the spent rock blocked the third sweep") end
    end
    if tier == 5 then
        print("completed five phase 1.5 variants of " .. possible_attacks[1])
        State("DONE")
    else
        tier, frames, observed = tier + 1, 0, {}
        State("ENEMYDIALOGUE")
    end
end
