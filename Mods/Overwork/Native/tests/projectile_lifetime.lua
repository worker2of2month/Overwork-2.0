enemies, enemypositions = {"Asgore"}, {{0,0}}
nextwaves, wavetimer = {"test_projectiles"}, 10
local spear = "asgore_phase1/attack/trident_horizontal"
local initial = CreateProjectileAbs(spear, 0, 0)
local kept, ordinary, after, hits = nil, nil, nil, {}
local age = 0

local function aim(b)
    b.sprite.rotation = 90
    b.sprite.Scale(-1,1)
    b.ppcollision = true
    b.MoveToAbs(Player.absx,Player.absy)
    assert(b.isColliding())
end
function OnHit(b)
    assert(b == initial or b == after, "projectile dispatched to the wrong script")
    hits[b] = (hits[b] or 0) + 1
    b.MoveToAbs(-1000,-1000)
end
function EncounterStarting()
    assert(initial.isactive, "loading the encounter discarded its projectile")
    State("NONE")
end
function EnemyDialogueStarting()
    enemies[1].currentdialogue = {"This page stays open."}
end
function DefenseEnding()
    assert(not initial.isactive and not ordinary.isactive and kept.isactive)
end
function Update()
    age = age + 1
    if age == 1 then
        aim(initial)
    elseif age == 2 then
        assert(hits[initial] == 1)
        State("DEFENDING")
    elseif age == 3 then
        local wave = Wave[1]
        wave.OnHit = function(b)
            assert(b == kept)
            hits[b] = (hits[b] or 0) + 1
            b.MoveToAbs(-1000,-1000)
        end
        kept = wave.CreateProjectileAbs(spear, -1000, -1000)
        ordinary = CreateProjectileAbs("px", -1000, -1000)
        kept.isPersistent = true
        kept.SetVar("OnHit", "user data")
        assert(kept.OnHit == nil and kept.GetVar("OnHit") == "user data")
        assert(not pcall(function() kept.OnHit = 7 end))
        aim(kept)
        Player.Hurt(0,1)
        State("ENEMYDIALOGUE")
    elseif age == 4 then
        assert(GetCurrentState() == "ENEMYDIALOGUE" and Player.isHurting)
        assert(#Wave == 0 and kept.isactive)
        aim(kept)
        after = CreateProjectileAbs(spear,-1000,-1000)
        State("ACTIONSELECT")
    elseif age == 5 then
        assert(hits[kept] == 1 and not Player.isHurting and after.isactive)
        collectgarbage()
        aim(kept)
        aim(after)
    elseif age == 6 then
        assert(hits[after] == 1 and hits[kept] == 2 and kept.isactive)
        kept.Remove()
        print("projectile contacts across battle states verified")
        State("DONE")
    end
end
