-- Feed the swing's own OnHit handler contacts from a projectile while the
-- engine handles keyboard movement, wall clamping, and repeated contact.
require "Animations/asgore"
local rig = {asgoreFeet=asgoreFeet, HideAsgore=HideAsgore}
Encounter = {GetVar=function(name) return rig[name] end, Call=function(name) return rig[name]() end}
dofile(UTPRModRoot .. "/Lua/Waves/ASGORE_phase1_tridentswing.lua")
blinkstage = 4
local shot = CreateProjectileAbs("asgore_phase1/attack/spear_spearswing", Player.absx, Player.absy)
shot.ppcollision = false
shot.OnHit = OnHit
Arena.ResizeImmediate(150,100)
Arena.MoveTo(320,90,false,true)
Player.MoveTo(0,0)
shot.MoveToAbs(Player.absx,Player.absy)
Player.speed = 120
Input = {Right=1, Cancel=1}
shot.SetVar("color",2)
Player.maxhp = 99
Player.hp = 99
local checks = {
    -- Position, movement flag and HP after this frame's real collision.
    {1,true,93, function() Input.Right=2; Input.Cancel=2; shot.SetVar("color",1) end},
    {2,true,99, function() Player.SetControlOverride(true); shot.SetVar("color",2) end},
    {2,true,93, function() Player.SetControlOverride(false) end},
    {4,true,93, function() Input.Right=0; Input.Cancel=-1 end},
    {4,false,99, function() shot.SetVar("color",1) end},
    {4,false,93, function()
        Player.MoveTo(1000,0)
        shot.MoveToAbs(Player.absx,Player.absy)
        Input.Right=1; Input.Cancel=0
    end},
    {67,false,93, function() shot.SetVar("color",3) end},
    {67,false,66, function()
        Inventory.SetInventory({"Cowboy Hat"})
        Inventory.UseItem(1)
        AllowPlayerDef(true)
        Player.hp=98.75
    end},
    {67,false,98.75 - math.max(1, 35 - math.floor((Player.def + 12)/5)), function()
        Player.hp=98
    end},
    {67,false,98 - math.max(1, 35 - math.floor((Player.def + 12)/5))}
}
local tick=0
local function checkRepeatContact(age)
    if age == 1 then
        assert(Player.hp == 93 and Player.isHurting, "orange must grant recovery")
        local second = CreateProjectileAbs("px", Player.absx, Player.absy)
        second.SetVar("color",3)
        second.OnHit = OnHit
        shot.SetVar("color",3)
    elseif Player.hp == 93 then
        assert(age <= 10 and Player.isHurting, "trident recovery lasted too long")
    else
        assert(age >= 10 and Player.hp == 60 and Player.isHurting,
               "overlapping swings must deal one hit after recovery")
        print("orange, cyan and red swing contacts verified")
        EndWave()
    end
end
function Update()
    tick=tick+1
    if tick > #checks then
        checkRepeatContact(tick-#checks)
        return
    end
    local check=checks[tick]
    assert(math.abs(Player.x-check[1])<.0001, "movement speed at frame "..tick..": "..Player.x)
    assert(Player.isMoving==check[2] and Player.hp==check[3], "swing contact at frame "..tick)
    if not check[4] then
        AllowPlayerDef(false)
        Player.Hurt(0,0)
        Player.hp = 99
        shot.SetVar("color",1)
        return
    end
    Player.Hurt(0,0)
    Player.hp=99
    check[4]()
end
function EndingWave() RemoveAsgoreSilhouette() end
