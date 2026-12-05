local update, beforeDeath = Update, BeforeDeath
-- The driver never presses Z while defending; Chara's first-time SOUL explanations would hold the wave.
require("Libraries/SoulLessons").skipAll()
local lastState, age
local checked = false
function Update()
    update()
    if not checked then
        checked = true
        assert(phaseThreeBattle and #enemies == 1 and not Player.debugInvincible)
        assert(Inventory.ItemCount == 1 and Inventory.GetItem(1) == "Sea Tea")
        if GetAlMightyGlobal("BarrierTest.Restored") then
            print("Re-entered phase three with the saved bag")
            return
        end
        Inventory.RemoveItem(1)
    end
    if GetAlMightyGlobal("BarrierTest.Restored") then return end
    local state = GetCurrentState()
    if state ~= lastState then age, lastState = 0, state end
    age = age + 1
    local fight = (state == "ACTIONSELECT" or state == "ENEMYSELECT") and age == 2
    local advance = (state == "ENEMYDIALOGUE" or state == "DIALOGRESULT") and age % 6 == 0
    rawset(Input, "Confirm", (fight or advance or state == "ATTACKING" and age == 30) and 1 or 0)
end
function BeforeDeath()
    beforeDeath()
    deathtext = {}
    SetAlMightyGlobal("BarrierTest.Lost", true)
end
