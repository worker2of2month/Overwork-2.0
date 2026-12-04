local lightFire = {damage = 1, recovery = 0, ignoreDefense = true, ignites = true}
local hits = {
    spark   = lightFire,
    fire    = lightFire,
    cinder  = {damage = 3, recovery = 0.25, ignites = true},
    falling = {damage = 7, recovery = 0.20, ignites = true},
    stream  = {damage = 4, recovery = 0.24, ignites = true},
    blast   = {damage = 10, recovery = 0.18, ignites = true},
    trident = {damage = 5, recovery = 0.25, trident = true},
    heavy   = {damage = 12, recovery = 0.28},
    red     = {damage = 33, recovery = 0.28, trident = true},
    colored = {damage = 6, recovery = 0.15, trident = true}
}

return function(kind)
    local hit = hits[kind]
    if not hit or Player.isHurting or Player.debugInvincible then return end
    local before = Player.hp
    local amount = hit.damage
    if Encounter and Encounter.ResolveAsgoreMagicHit then
        amount = Encounter.Call("ResolveAsgoreMagicHit", {kind, amount, hit.trident == true})
    end
    Player.Hurt(amount, hit.recovery, hit.ignoreDefense)
    if hit.ignites and Player.hp < before and Encounter and Encounter.IgnitePlayer then
        Encounter.Call("IgnitePlayer")
    end
    if (hit.trident or hit.ignites) and amount > 0 and Encounter and Encounter.AddAsgoreHate then
        local group = kind
        if hit.ignites and kind ~= "stream" then group = "fire" end
        -- A lethal hit can restore HP for revival inside Hurt. The engine
        -- clears recovery in that case, so preserve the post-hit state.
        Encounter.Call("AddAsgoreHate", {Player.isHurting and hit.recovery or 0, group, amount / hit.damage})
    end
end
