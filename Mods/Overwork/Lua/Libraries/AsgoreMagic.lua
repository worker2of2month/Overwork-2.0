local maximumCharge = 100
local chargePerPhase = 10
local chargePerHit = 2
local armorDuration = 2
local costs = {cleanse = 60, counter = 30, armor = 35, endure = 20, taunt = 20, extinguish = 15, heal = 100}

return function(initialMaxHP)
    local magic = {
        charge = 0, capacity = maximumCharge, phaseGain = chargePerPhase, hitGain = chargePerHit,
        costs = costs, armorPhases = 0,
        counter = false, endure = false, tauntPending = false, castThisTurn = false
    }
    local inPhase, tauntedFirstHit = false, false

    function magic.canCast(id, canTaunt, burning)
        if not costs[id] then return false, "unknown" end
        if magic.castThisTurn then return false, "turn" end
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
        if magic.charge < costs[id] then return false, "charge" end
        return true
    end

    function magic.cast(id, canTaunt, burning)
        local allowed, reason = magic.canCast(id, canTaunt, burning)
        if not allowed then return false, reason end
        magic.castThisTurn = true
        magic.charge = magic.charge - costs[id]
        if id == "cleanse" then
            Player.SetMaxHPShift(initialMaxHP, 0, true, false, false)
        elseif id == "heal" then
            if Player.maxhp < initialMaxHP then Player.SetMaxHPShift(initialMaxHP, 0, true, false, false) end
            if Player.hp < Player.maxhp then Player.Heal(Player.maxhp - Player.hp) end
        elseif id == "armor" then
            magic.armorPhases = armorDuration
        elseif id == "taunt" then
            magic.tauntPending = true
        elseif id == "counter" or id == "endure" then
            magic[id] = true -- Counter or Endure lasts until used or the defense ends.
        end
        return true
    end

    function magic.startPhase(name)
        inPhase = true
        tauntedFirstHit = magic.tauntPending and
            (name == "ASGORE_phase1_trident" or name == "ASGORE_phase1_ricochet")
        if tauntedFirstHit then magic.tauntPending = false end
        return tauntedFirstHit
    end

    function magic.hit(kind, damage, trident)
        if not inPhase then return damage end
        magic.charge = math.min(maximumCharge, magic.charge + chargePerHit)
        magic.counter = false
        if kind == "red" and magic.endure then
            damage = 5
            magic.endure = false
        end
        if trident and tauntedFirstHit then
            damage = math.ceil(damage / 2)
            tauntedFirstHit = false
        end
        if magic.armorPhases > 0 then damage = math.ceil(damage / 2) end
        return damage
    end

    function magic.endPhase(completed)
        if not inPhase then return false end
        magic.castThisTurn = false
        local counter = completed and magic.counter
        if completed then magic.charge = math.min(maximumCharge, magic.charge + chargePerPhase) end
        magic.armorPhases = math.max(0, magic.armorPhases - 1)
        magic.counter, magic.endure = false, false
        inPhase, tauntedFirstHit = false, false
        return counter
    end

    return magic
end
