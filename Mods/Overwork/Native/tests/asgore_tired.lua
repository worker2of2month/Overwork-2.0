dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, choose, finish = Update, EnemyDialogueEnding, DefenseEnding
local tier, frames = 1, 0
local leaveCoverAt = {4.2, 5.55, 5.1, 5.54, 5.18}
local caveTridents
local minX, maxX, minY, maxY, baseY, startX, lastX
local observed = {}
local volleys
local curtain
local previousX, previousY, dragDirection, crossed
local burnerBanks, probeBank, probeLane

local function watchBurners(wave)
    burnerBanks, probeBank = {}, nil
    local create = wave.CreateProjectile
    wave.CreateProjectile = function(image, x, y, ...)
        local p = create(image, x, y, ...)
        if image == "asgore_phase1/attack/forge/jet_ignite0" then
            local bank = burnerBanks[#burnerBanks]
            if not bank or bank.frame ~= Time.frameCount then
                local vertical = math.abs(y) == Arena.height / 2
                bank = {frame = Time.frameCount, vertical = vertical, rim = vertical and y or x,
                        first = p, lanes = {}, jets = {}}
                burnerBanks[#burnerBanks + 1] = bank
            end
            bank.lanes[#bank.lanes + 1] = bank.vertical and x or y
            bank.jets[p] = true
        end
        return p
    end
end

-- Try both ends, an interior jet, and the space between jets at the opposite wall.
local function probeBurners()
    probeBank = nil
    for _, bank in ipairs(burnerBanks) do
        if bank.first.isactive and bank.first.GetVar("type") == "stream" and bank.first.sprite.spritename:match("/jet%d$") then
            probeBank = bank
            local lanes = bank.lanes
            local middle = math.floor(#lanes / 2)
            local rim = (bank.vertical and Arena.width or Arena.height) / 2 - 6
            assert(lanes[1] == -rim and lanes[#lanes] == rim, "burners leave the outside lane open")
            local far = bank.rim > 0 and 8 - bank.rim or -bank.rim - 8
            probeLane = math.floor(Time.frameCount / 3) % 4 + 1
            local across = ({-rim, rim, lanes[middle], (lanes[middle] + lanes[middle+1]) / 2})[probeLane]
            Player.MoveTo(bank.vertical and across or far, bank.vertical and far or across)
            if probeLane == 4 then observed[bank.vertical and "v4" or "h4"] = true end
            return
        end
    end
end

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
        if wave.scriptname == "ASGORE_phase1_brand" then watchBurners(wave) end
        if wave.scriptname == "ASGORE_phase1_bellows" then
            curtain = {}
            local create = wave.CreateProjectile
            wave.CreateProjectile = function(image, ...)
                local p = create(image, ...)
                if image == "asgore_phase1/attack/forge/fire0" then curtain[#curtain + 1] = p end
                return p
            end
        end
        if wave.scriptname == "ASGORE_phase1_cavein" then
            caveTridents = {}
            local create = wave.CreateProjectile
            wave.CreateProjectile = function(image, ...)
                local p = create(image, ...)
                if image == "asgore_phase1/attack/trident_attack" then caveTridents[#caveTridents + 1] = p end
                return p
            end
            -- Leave cover on purpose only after the shelter checks of the first round.
            local plan = wave.caveinTimeline
            local L, d = plan.launches, plan.duration
            leaveCoverAt[tier] = tier >= 4 and L[1] + d + plan.windup - (tier == 4 and 0.55 or 0.50) + 0.05
                or (L[#L] + d + 0.2)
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
            if probeBank and probeBank.jets[p] and p.GetVar("type") == "stream" then
                assert(probeLane ~= 4, "the middle of a marked gap dealt jet damage")
                observed[(probeBank.vertical and "v" or "h") .. probeLane] = true
            end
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
                    if tier >= 4 and Time.wave < leaveCoverAt[tier] + 2 then observed.reusedCoverHit = true end
                end
                if wave.scriptname == "ASGORE_phase1_cavein" and kind == "trident" then
                    local plan = wave.caveinTimeline
                    local L, d = plan.launches, plan.duration
                    if L[1] and Time.wave >= L[0] + d and Time.wave < L[1] then observed.pinHit = true end
                    assert(not (tier >= 4 and Time.wave >= leaveCoverAt[tier] and Time.wave < L[2]),
                           "a sidestep after the column locked still took the throw")
                end
                observed[kind] = true
            end
        end
    end
    if burnerBanks then probeBurners() end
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
        local plan = wave.caveinTimeline
        local L, d = plan.launches, plan.duration
        local t = Time.wave
        if t < plan.roundLength then
            -- No column throw is still in the box while a front sweeps.
            for pass = 1, #L do
                if tier >= 3 and t >= L[pass] and t < L[pass] + d then
                    for _, p in ipairs(caveTridents) do
                        assert(not p.isactive, "a column throw overlapped a fire front")
                    end
                end
            end
        end
        if tier == 1 and t < 1 then
            -- Wait in the opening throw's marked lane, close to the incoming tip.
            Player.MoveTo(70, 0)
        elseif tier >= 4 then
            -- Leave the middle rock after the first front crosses us but before it exits,
            -- so the first column pins us behind the right rock. Sidestep the second
            -- column once it locks and return to the spent middle rock for the last front.
            local crossed = L[0] + d * 187 / 240 + 0.05
            if t >= crossed and t < leaveCoverAt[tier] then
                Player.MoveTo(25, 0)
            else
                Player.MoveTo(70, 38)
            end
        elseif tier == 3 and t >= L[0] + d - 0.05 and t < leaveCoverAt[tier] then
            -- Settle on the far side of the middle rock before the column appears and stand still.
            Player.MoveTo(-60, 38)
        elseif tier == 2 and t >= 3.5 and t < leaveCoverAt[tier] then
            Player.MoveTo(-60, 38) -- The same rock still protects from the other side.
        else
            Player.MoveTo(70, t < leaveCoverAt[tier] and 38 or 62)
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
    elseif possible_attacks[1] == "ASGORE_phase1_brand" then
        for _, axis in ipairs({"h", "v"}) do
            for lane = 1, 4 do assert(observed[axis .. lane], "missing far-wall burner check " .. axis .. lane) end
        end
    elseif possible_attacks[1] == "ASGORE_phase1_cavein" then
        if tier == 1 then assert(observed.trident, "the trident failed to hit the soul inside the arena") end
        if tier >= 3 then assert(observed.pinHit, "the column between fronts missed a soul standing still") end
        assert(not observed.fire, "a spent shelter left a damaging ember")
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
