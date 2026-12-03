-- Leave the real player stationary and time out every attack. The following
-- test process reopens this same profile after a normal battle death.
resumeAsgoreCheckpoint = true
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, death = Update, BeforeDeath
local previous, age, tookDamage = nil, 0, false

function Update()
    update()
    local state = GetCurrentState()
    if state ~= previous then previous, age = state, 0 end
    age = age + 1
    local selectFight = (state == "ACTIONSELECT" or state == "ENEMYSELECT") and age == 2
    rawset(Input, "Confirm", selectFight and 1 or 0)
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
