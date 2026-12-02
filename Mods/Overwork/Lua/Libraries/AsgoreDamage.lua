local recoverySeconds = 0.4
local protectedHits = {
    falling = {damage = 2, karma = 1},
    stream  = {damage = 3, karma = 2},
    blast   = {damage = 1, karma = 1},
    trident = {damage = 2, karma = 1},
    heavy   = {damage = 2, karma = 1},
    colored = {damage = 1, karma = 1}
}

return function(kind)
    if kind == "spark" or kind == "fire" then
        Player.Hurt(1, 0, true)
        return
    end
    local hit = protectedHits[kind]
    if not hit then return end
    local before = Player.hp
    Player.Hurt(hit.damage, recoverySeconds)
    if Encounter.AddAsgoreKarma and Player.hp < before then
        Encounter.Call("AddAsgoreKarma", hit.karma)
    end
end
