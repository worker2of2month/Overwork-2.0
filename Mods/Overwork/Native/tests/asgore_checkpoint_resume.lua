resumeAsgoreCheckpoint = true
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, transition = Update, EnteringState
local checked, sawFinale, sawOutro = false, false, false
local previous, age
local restoredFrame

local function checkRestoredState()
    assert(GetCurrentState() == "DEFENDING" and Wave[1].scriptname == "ASGORE_phase1_drag")
    -- Hard opens phase 1.5 on tier 2.
    assert(attackTier == 2 and enemies[1].exhausted and enemies[1].landedHits == 20)
    assert(Player.hp == 37 and Player.maxhp == 85 and Player.atk == 62 and Player.def == 44)
    assert(Player.weapon == (expectedWeapon or "Toy Knife") and Player.armor == "Faded Ribbon" and UI.hatebtn)
    assert(Inventory.ItemCount == 3 and Inventory.GetItem(1) == "Snowman Piece")
    assert(Inventory.GetItem(2) == "Legendary Hero" and Inventory.GetItem(3) == "Snowman Piece")
    assert(GetAlMightyGlobal("Overwork.Asgore.Attempts") == 1)
    print("phase 1.5 restored with charge " .. AsgoreMagicCharge())
end

function Update()
    if not checked then
        checked = true
        checkRestoredState()
        if finishAfterResume then
            Inventory.RemoveItem(3)
            Inventory.RemoveItem(2)
        end
        if expectedBurnTicks then
            restoredFrame = Time.frameCount
            Wave[1].Update = function() end
        elseif not finishAfterResume then
            State("DONE")
            return
        end
    end
    update()
    if expectedBurnTicks then
        local elapsed = Time.frameCount - restoredFrame
        if elapsed % 30 == 15 then
            -- Sample halfway between boundaries to tolerate the engine's first frame.
            local loss = math.min(expectedBurnTicks, math.floor((elapsed + (legacyBurnOffset or 0)) / 60))
            assert(Player.hp == 37 - loss, "wrong restored burn at frame " .. elapsed)
        end
        if elapsed == expectedBurnTicks * 60 + 75 then
            print("restored exactly " .. expectedBurnTicks .. " burn ticks")
            State("DONE")
        end
        return
    end
    local state = GetCurrentState()
    if state ~= previous then previous, age = state, 0 end
    age = age + 1
    local confirm = false
    if state=="ACTIONSELECT" and enemies[1].phaseTwoActive then
        -- Phase two fills the bag with HATE: seven beside the kept Snowman Piece.
        assert(Inventory.ItemCount == 8 and Inventory.GetItem(1) == "Snowman Piece")
        for slot = 2, 8 do assert(Inventory.GetItem(slot) == "HATE") end
        assert(sawFinale and sawOutro and UI.actbtn.alpha==0)
        assert(#enemies==2 and phaseTwoHits==0 and phaseTwoRound==1 and phaseTwoPattern=="roots")
        State("DONE")
        return
    end
    if state == "DEFENDING" then
        -- This is a checkpoint replay, with no dodge input. Bellows can also drain max HP.
        if Player.maxhp < 85 then Player.SetMaxHPShift(85, 0, true, false, false) end
        Player.ForceHP(99)
        if Wave[1].scriptname == "ASGORE_phase1_final" then sawFinale = true end
    elseif state == "ACTIONSELECT" or state == "ENEMYSELECT" then
        confirm = age == 2
    elseif state == "ATTACKING" then
        confirm = age == 36
    elseif state == "ENEMYDIALOGUE" or state == "ASGOREOUTRO" or state=="ASGORESOULS" then
        if state == "ASGOREOUTRO" then sawOutro = true end
        confirm = age % 6 == 0
    end
    rawset(Input, "Confirm", confirm and 1 or 0)
end

function EnteringState(next, old)
    transition(next, old)
    if next == "DONE" and finishAfterResume then
        assert(enemies[1].landedHits == 40 and sawFinale and sawOutro)
        print("completed the finale from the phase 1.5 checkpoint")
    end
end
