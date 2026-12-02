-- Each wave instance owns its timer and projectile list.
spawntimer = 0
bullets = {}

function Update()
    spawntimer = spawntimer + 1
    if spawntimer == 30 then
        bullets[1] = CreateProjectile("px", 0, Arena.height / 2)
    end
end
