-- A projectile without an OnHit callback uses the same defense and immunity as Player.Hurt.
Player.def = 35
AllowPlayerDef(true)
allowPlayerDef = false -- A mod can keep its own variable with this name.
local shot = CreateProjectile("bullet", 0, 0)
local frames = 0
function Update()
    frames = frames + 1
    if frames == 1 or frames == 2 then
        assert(Player.hp == 19 and Player.isHurting)
        if frames == 2 then
            Player.Hurt(0, 0)
            AllowPlayerDef(false)
            allowPlayerDef = true
        end
    elseif frames == 3 then
        assert(Player.hp == 16 and Player.isHurting)
        shot.Remove()
        AllowPlayerDef(true)
        Player.Hurt(3, -1, true, false)
        assert(Player.hp == 13 and Player.isHurting)
        Player.Hurt(0, 0)
        assert(not Player.isHurting)
        print("projectile defense and immunity verified")
        EndWave()
    end
end
