local armorDuration = 2
local baseSpells = {"cleanse", "counter", "armor", "endure", "taunt", "extinguish", "heal"}
local rootSpells = {"breach", "anchor", "chain", "extinguish", "rime", "scorch", "sap", "mend"}
local rootCosts = {breach = 35, anchor = 25, chain = 110, rime = 40, scorch = 45, sap = 35, mend = 25}
local cooldownKeys = {heal = "healCooldown", mend = "mendCooldown"}

return function(initialMaxHP)
    local magic = {
        charge = 0, capacity = 100, phaseGain = 10, hitGain = 2,
        costs = {cleanse = 60, counter = 30, armor = 35, endure = 20, taunt = 20, extinguish = 15, heal = 100},
        pages = {baseSpells}, armorPhases = 0, healCooldown = 0, mendCooldown = 0,
        counter = false, endure = false, tauntPending = false, castThisTurn = false
    }
    local inPhase, tauntedFirstHit = false, false

    function magic.enterPhaseTwo()
        magic.capacity, magic.phaseGain = 150, 30
        magic.pages[2] = rootSpells
        for id, cost in pairs(rootCosts) do magic.costs[id] = cost end
    end

    function magic.cooldown(id)
        return magic[cooldownKeys[id]]
    end

    function magic.canCast(id, canTaunt, burning, pattern)
        if not magic.costs[id] then return false, "unknown" end
        if magic.castThisTurn then return false, "turn" end
        if (magic.cooldown(id) or 0) > 0 then return false, cooldownKeys[id] end
        if id == "mend" and Player.hp >= Player.maxhp then return false, "fullHP" end
        if id == "anchor" and pattern ~= "echo" and pattern ~= "afterimage" then return false, "noEcho" end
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

    function magic.cast(id, canTaunt, burning, pattern)
        local allowed, reason = magic.canCast(id, canTaunt, burning, pattern)
        if not allowed then return false, reason end
        magic.castThisTurn = true
        magic.charge = magic.charge - magic.costs[id]
        if id == "mend" then
            Player.Heal(math.min(8, Player.maxhp - Player.hp))
            magic.mendCooldown = 3
        elseif rootCosts[id] then
            magic.rootSpell = id
        elseif id == "cleanse" then
            Player.SetMaxHPShift(initialMaxHP, 0, true, false, false)
        elseif id == "heal" then
            magic.healCooldown = 5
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
            (name == "ASGORE_phase1_trident" or name == "ASGORE_phase1_ricochet" or name == "ASGORE_phase2_sixroots")
        if tauntedFirstHit then magic.tauntPending = false end
        return tauntedFirstHit
    end

    function magic.hit(kind, damage, trident)
        if not inPhase then return damage end
        magic.charge = math.min(magic.capacity, magic.charge + magic.hitGain)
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
        if completed then
            if magic.rootSpell == "sap" and Player.hp > 0 and Player.hp < Player.maxhp then
                Player.Heal(math.min(12, Player.maxhp - Player.hp))
            end
            magic.healCooldown = math.max(0, magic.healCooldown - 1)
            magic.mendCooldown = math.max(0, magic.mendCooldown - 1)
            local bonus = counter and magic.pages[2] and 45 or 0
            magic.charge = math.min(magic.capacity, magic.charge + magic.phaseGain + bonus)
        end
        magic.armorPhases = math.max(0, magic.armorPhases - 1)
        magic.counter, magic.endure = false, false
        magic.rootSpell = nil
        inPhase, tauntedFirstHit = false, false
        return counter
    end

    return magic
end
