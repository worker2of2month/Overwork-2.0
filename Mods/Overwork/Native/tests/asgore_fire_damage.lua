local ignitions = 0
Encounter = {
    IgnitePlayer = function() ignitions = ignitions + 1 end,
    Call = function(name) Encounter[name]() end
}
local damage = require "AsgoreDamage"
local frame = 0

local function checkHit(kind, hpLoss, ignitionCount)
    local hp, before = Player.hp, ignitions
    damage(kind)
    assert(Player.hp == hp - hpLoss and ignitions == before + ignitionCount,
           kind .. " contact at frame " .. frame)
end

function Update()
    frame = frame + 1
    if frame == 1 then
        Player.def = 0
        AllowPlayerDef(true)
        checkHit("warning", 0, 0)
        checkHit("fire", 1, 1)
        checkHit("spark", 1, 1)
        assert(not Player.isHurting)
        AllowPlayerDef(false)
        checkHit("falling", 5, 1)
        checkHit("stream", 0, 0)
        assert(Player.isHurting)
    elseif frame == 14 then
        checkHit("spark", 1, 1)
        checkHit("fire", 1, 1)
    elseif frame == 15 then
        checkHit("fire", 1, 1)
        checkHit("stream", 4, 1)
    elseif frame == 28 then
        -- Invulnerability also prevents ignition.
        checkHit("fire", 0, 0)
    elseif frame == 32 then
        checkHit("fire", 1, 1)
        Encounter = nil
        checkHit("fire", 1, 0)
        Player.hp = Player.maxhp
        Encounter = {IgnitePlayer = function() error("physical hit ignited the player") end,
                     Call = function(name) Encounter[name]() end}
        checkHit("trident", 5, 0)
        print("fire contact damage, recovery and ignition verified")
        EndWave()
    end
end
