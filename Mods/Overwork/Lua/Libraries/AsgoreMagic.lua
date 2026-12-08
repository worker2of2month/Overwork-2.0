local baseSpells = {"cleanse", "counter", "armor", "endure", "taunt", "extinguish", "heal"}
-- Root magic: five spells that work on any wave. The waves read the cast one
-- as Encounter.phaseTwoSpell: chain (Waves/ASGORE_phase2_sixroots.lua OnHit,
-- BarrierForge onHit), rime (the wave's tempo, the forge's pace, cold
-- protection), breach (the helpers' openings, half root damage), sap (tick
-- below) and mend (at once).
local rootSpells = {"chain", "rime", "breach", "sap", "mend"}
-- Six Roots refills HATE three times faster, so its own spells stay cheap
-- while the first page costs half as much again (Heal takes the whole bar).
-- Rime costs more than a wave refills, so it cannot slow every defense.
local rootCosts = {chain = 50, rime = 40, breach = 25, sap = 20, mend = 30}
local phaseTwoBaseCosts = {cleanse = 90, counter = 45, armor = 55, endure = 30, taunt = 30, extinguish = 25, heal = 150}
local mendHeal, mendCooldown = 24, 2
-- Sap heals sapHeal HP for every sapPeriod seconds of a wave without a hit:
-- about 14 HP over a clean 22-26 second defense.
local sapHeal, sapPeriod = 2, 3
local cooldownKeys = {heal = "healCooldown", mend = "mendCooldown"}

return function(initialMaxHP)
    local magic = {
        charge = 0, capacity = 100, phaseGain = 10, hitGain = 2,
        costs = {cleanse = 60, counter = 30, armor = 35, endure = 20, taunt = 20, extinguish = 15, heal = 100},
        pages = {baseSpells}, armorPhases = 0, healCooldown = 0, mendCooldown = 0,
        counter = false, endure = false, tauntPending = false, castThisTurn = false
    }
    local inPhase, tauntedWave, enduredHit = false, false, false
    local sapClock = 0

    function magic.enterPhaseTwo(barrierBattle)
        magic.strongWards = not barrierBattle
        magic.capacity, magic.phaseGain = 150, 30
        magic.pages[2] = rootSpells
        for id, cost in pairs(rootCosts) do magic.costs[id] = cost end
        if magic.strongWards then
            for id, cost in pairs(phaseTwoBaseCosts) do magic.costs[id] = cost end
        end
    end

    function magic.cooldown(id)
        return magic[cooldownKeys[id]]
    end

    function magic.canCast(id, canTaunt, burning)
        if not magic.costs[id] then return false, "unknown" end
        if magic.castThisTurn then return false, "turn" end
        if (magic.cooldown(id) or 0) > 0 then return false, cooldownKeys[id] end
        if (id == "mend" or id == "sap") and Player.hp >= Player.maxhp then return false, "fullHP" end
        if id == "extinguish" and not burning then return false, "notBurning" end
        if id == "taunt" and not canTaunt then return false, "wave" end
        if id == "cleanse" and Player.maxhp >= initialMaxHP then return false, "maxhp" end
        if id == "heal" and Player.hp >= Player.maxhp and Player.maxhp >= initialMaxHP and not burning then
            return false, "fullHP"
        end
        if (id == "counter" and magic.counter) or (id == "armor" and magic.armorPhases > 0) or
           (id == "endure" and magic.endure) or (id == "taunt" and magic.tauntPending) then
            return false, "active"
        end
        if magic.charge < magic.costs[id] then return false, "charge" end
        return true
    end

    function magic.cast(id, canTaunt, burning)
        local allowed, reason = magic.canCast(id, canTaunt, burning)
        if not allowed then return false, reason end
        magic.castThisTurn = true
        magic.charge = magic.charge - magic.costs[id]
        if id == "mend" then
            Player.Heal(math.min(mendHeal, Player.maxhp - Player.hp))
            magic.mendCooldown = mendCooldown
        elseif rootCosts[id] then
            magic.rootSpell = id
        elseif id == "cleanse" then
            Player.SetMaxHPShift(initialMaxHP, 0, true, false, false)
        elseif id == "heal" then
            magic.healCooldown = 5
            if Player.maxhp < initialMaxHP then Player.SetMaxHPShift(initialMaxHP, 0, true, false, false) end
            if Player.hp < Player.maxhp then Player.Heal(Player.maxhp - Player.hp) end
        elseif id == "armor" then
            magic.armorPhases = magic.strongWards and 6 or 4
        elseif id == "taunt" then
            magic.tauntPending = true
        elseif id == "counter" or id == "endure" then
            magic[id] = true
        end
        return true
    end

    function magic.startPhase(name)
        inPhase = true
        enduredHit = false
        sapClock = 0
        tauntedWave = magic.tauntPending and
            (name == "ASGORE_phase1_trident" or name == "ASGORE_phase1_ricochet" or
             name == "ASGORE_phase2_sixroots" or name == "ASGORE_phase3_barrier" or
             name == "ASGORE_phase3_ascended")
        if tauntedWave then magic.tauntPending = false end
        return tauntedWave
    end

    function magic.armoredDamage(damage)
        if magic.armorPhases > 0 then return math.ceil(damage / (magic.strongWards and 3 or 2)) end
        return damage
    end

    function magic.hit(kind, damage, trident)
        if not inPhase then return damage end
        sapClock = 0
        magic.charge = math.min(magic.capacity, magic.charge + magic.hitGain)
        magic.counter = false
        if kind == "red" and magic.endure then
            damage = math.min(damage, magic.strongWards and 2 or 5)
            enduredHit = true
        end
        if trident and tauntedWave then
            damage = math.ceil(damage / (magic.strongWards and 3 or 2))
        end
        return magic.armoredDamage(damage)
    end

    -- Called every frame of a defense while its attack runs (not during a
    -- SOUL lesson or a recall). Sap's clock restarts with every hit.
    function magic.tick(dt)
        if not inPhase or magic.rootSpell ~= "sap" then return end
        sapClock = sapClock + dt
        -- Allow for rounding when game frames add up to the period.
        if sapClock + 1e-9 < sapPeriod then return end
        sapClock = sapClock - sapPeriod
        if Player.hp > 0 and Player.hp < Player.maxhp then
            Player.hp = math.min(Player.maxhp, Player.hp + sapHeal)
        end
    end

    function magic.endPhase(completed)
        if not inPhase then return false end
        magic.castThisTurn = false
        local counter = completed and magic.counter
        if completed then
            magic.healCooldown = math.max(0, magic.healCooldown - 1)
            magic.mendCooldown = math.max(0, magic.mendCooldown - 1)
            magic.armorPhases = math.max(0, magic.armorPhases - 1)
            local bonus = counter and magic.pages[2] and 45 or 0
            magic.charge = math.min(magic.capacity, magic.charge + magic.phaseGain + bonus)
        end
        if enduredHit then magic.endure = false end
        magic.counter = false
        magic.rootSpell = nil
        inPhase, tauntedWave = false, false
        return counter
    end

    return magic
end
