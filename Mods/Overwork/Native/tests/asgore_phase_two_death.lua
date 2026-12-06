-- Leave the real player stationary and time out every attack. The following
-- test process reopens this same profile after a normal battle death.
resumeAsgoreCheckpoint = true
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, death = Update, BeforeDeath
local previous, age, tookDamage = nil, 0, false
local checkedBag = false

function Update()
    update()
    local state = GetCurrentState()
    if not checkedBag and state == "ACTIONSELECT" then
        checkedBag = true
        assert(Inventory.ItemCount == 8 and Inventory.GetItem(1) == "Snowman Piece")
        for slot = 2, 8 do assert(Inventory.GetItem(slot) == "HATE") end
        Player.hp = 30
        local maximum = Player.maxhp
        Inventory.UseItem(2)
        -- HATE heals 45 under the lowered maximum.
        assert(Player.hp == math.min(75, maximum - 5) and Player.maxhp == maximum - 5)
        assert(Inventory.ItemCount == 7 and Inventory.GetItem(1) == "Snowman Piece")
    end
    if state ~= previous then previous, age = state, 0 end
    age = age + 1
    local selectFight = (state == "ACTIONSELECT" or state == "ENEMYSELECT") and age == 2
    local advanceLine = (state == "ENEMYDIALOGUE" or state == "DIALOGRESULT") and age % 4 == 0
    rawset(Input, "Confirm", (selectFight or advanceLine) and 1 or 0)
    if state == "DEFENDING" then
        assert(phaseTwoHits == 0 and not Player.debugInvincible)
        if Player.hp < Player.maxhp then tookDamage = true end
    end
end

function BeforeDeath()
    assert(tookDamage and phaseTwoRound >= 1 and phaseTwoHits == 0)
    death()
    print("phase two defeat from live projectiles")
end
