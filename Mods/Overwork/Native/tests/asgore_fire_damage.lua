local karma = 0
Encounter = {
    AddAsgoreKarma = function(amount) karma = karma + amount end,
    Call = function(name, amount) Encounter[name](amount) end
}
local damage = require "AsgoreDamage"

function Update()
    Player.def = 0
    AllowPlayerDef(true)
    local start = Player.hp
    damage("fire")
    damage("spark")
    assert(Player.hp == start - 2 and not Player.isHurting and karma == 0,
           "each light contact must cost exactly one HP even at low defense")

    AllowPlayerDef(false)
    damage("falling")
    assert(Player.hp == start - 4 and Player.isHurting and karma == 1)
    damage("stream")
    damage("fire")
    damage("spark")
    assert(Player.hp == start - 4 and Player.isHurting and karma == 1,
           "protected contacts must neither damage the player nor add karma")

    Player.Hurt(0, 0)
    damage("stream")
    assert(Player.hp == start - 7 and Player.isHurting and karma == 3)
    print("fire contact damage, recovery and karma verified")
    EndWave()
end
