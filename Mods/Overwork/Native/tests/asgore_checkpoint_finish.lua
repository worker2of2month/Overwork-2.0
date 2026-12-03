-- Appended to the normal 30-strike input replay. Stop as soon as the
-- twentieth strike starts its dialogue, before the next wave can run.
local begin, play, finishWave = EncounterStarting, Update, DefenseEnding

function DefenseEnding()
    if enemies[1].landedHits == 19 then
        -- Clear the fire accumulated throughout the replay and equip distinct gear.
        local dialog = BattleDialog
        BattleDialog = function() end
        Inventory.SetInventory({"Snowman Piece", "Toy Knife", "Faded Ribbon"})
        for _ = 1, 3 do Inventory.UseItem(1) end
        BattleDialog = dialog
        Inventory.SetInventory({"Snowman Piece", "Legendary Hero", "Snowman Piece"})
    end
    finishWave() -- Fire protection expires at the end of this wave.
end

function EncounterStarting()
    begin()
    local monster = enemies[1]
    local strike = monster.HandleAttack
    monster.HandleAttack = function(value)
        if monster.landedHits == 19 then
            Player.maxhp, Player.hp = 85, 37
            Player.atk, Player.def = 62, 44
            IgnitePlayer()
            IgnitePlayer() -- Four outstanding one-second ticks at the checkpoint.
        end
        strike(value)
    end
end

function Update()
    play()
    if enemies[1].landedHits == 20 and GetCurrentState() == "ENEMYDIALOGUE" then
        assert(enemies[1].exhausted and AsgoreMagicCharge() == 100)
        print("stopped on the twentieth strike before the first tired wave")
        EnteringState = transition -- The full progression replay normally checks all 30 strikes on DONE.
        State("DONE")
    end
end
