-- The sprite and projectile layer namespaces can use the same name.
assert(CreateLayer("Shared","Top"))
assert(select("#",CreateProjectileLayer("Shared"))==0)
local shot=CreateProjectileAbs("asgore_phase1/attack/trident_attack",40,90,"Shared")
local function coords()
    assert(shot.absx==40 and shot.absy==90)
end
assert(shot.layer=="Shared" and shot.sprite.layer=="BulletPool")
shot.sprite.layer="Shared"
assert(shot.sprite.layer=="Shared")
coords()
shot.layer="Top" -- Only a sprite layer has this name.
assert(shot.sprite.layer=="Shared")
shot.layer="Shared"
assert(shot.sprite.layer=="BulletPool" and shot.layer=="Shared")
coords()
shot.layer=""
assert(shot.layer=="" and shot.sprite.layer=="BulletPool")
local fallback=CreateProjectile("px",0,0,"no such layer")
assert(fallback.layer=="")
assert(CreateProjectileAbs("px",0,0,"BelowArena").sprite.layer=="BelowArena")
CreateProjectileLayer("OnlyBullets","Shared")
assert(not pcall(CreateSprite,"px","OnlyBullets"))
local sprite=CreateSprite("px","Shared")
sprite.layer="OnlyBullets"
assert(sprite.layer=="Shared")
print("sprite and projectile layers verified")
function Update() EndWave() end
