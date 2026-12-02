enemies = {"Asgore", "Asgore", "Asgore", "Asgore"}
enemypositions = {{-120, 0}, {-40, 0}, {40, 0}, {120, 0}}
local stage, ticks = 0, 0
local hits, calculated, valued = {}, {}, {}

local function start(stageNumber)
    stage, ticks = stageNumber, 0
    hits, calculated, valued = {}, {}, {}
end

function EncounterStarting()
    Input = {Confirm=0}
    Player.SetAttackAnim({"px", "empty"}, 3/60)
    enemies[2].Call("SetActive", false)
    for i, monster in ipairs(enemies) do
        monster.BeforeDamageCalculation = function()
            calculated[#calculated+1] = i
            if stage == 2 and i == 1 then
                Player.ChangeTarget(3)
            end
        end
        monster.BeforeDamageValues = function(damage)
            valued[#valued+1] = i
            if stage == 3 and i == 1 then
                assert(damage == 31)
                enemies[3].Call("SetDamage", 19)
                Player.ChangeTarget(2)
            end
        end
        monster.HandleAttack = function(damage)
            hits[#hits+1] = i .. "/" .. damage
        end
    end
    Player.ChangeTarget(99) -- Ignored outside the timing meter.
    assert(not pcall(Player.MultiTarget, {1}))
    assert(not pcall(Player.ForceMultiAttack, {1, 4}, 1))
    assert(not pcall(Player.MultiTarget, {1, 2}, {1, 2, 3}))
    assert(not pcall(Player.ForceMultiAttack, {1, 2}, {false}))
    assert(not pcall(enemies[1].Call, "SetDamage", {false}))
    start(1)
    Player.ForceMultiAttack(nil, {4})
    State("NONE")
end

local function beginRound(n)
    start(n)
    local damage = Player.MultiTarget({1, 2, 3}, n == 2 and {7} or {31, 32, 33})
    assert(#damage == 3 and damage[2] == (n == 2 and 7 or 32))
    if n == 2 then
        enemies[4].Call("SetDamage", 17.8)
        enemies[4].Call("SetDamage", -478294)
    end
    State("ATTACKING")
end

function Update()
    ticks = ticks + 1
    Input.Confirm = 0
    if stage == 1 and ticks == 12 then
        assert(table.concat(hits, ",") == "1/4,3/4,4/4")
        beginRound(2)
    elseif stage >= 2 and GetCurrentState() == "ATTACKING" then
        if ticks == 3 then Input.Confirm = 1 end
        if stage == 4 and ticks == 5 then
            enemies[4].Call("SetDamage", 23)
            Player.ChangeTarget(3)
        end
    elseif stage >= 2 and GetCurrentState() == "NONE" then
        beginRound(stage+1)
    end
end

function EnemyDialogueStarting()
    if stage == 2 then
        assert(table.concat(calculated, ",") == "1" and table.concat(valued, ",") == "4")
        assert(table.concat(hits) == "4/17")
    elseif stage == 3 then
        assert(table.concat(calculated, ",") == "1,3,4" and table.concat(valued, ",") == "1")
        assert(table.concat(hits) == "3/19")
    elseif stage == 4 then
        assert(table.concat(valued, ",") == "4" and table.concat(hits) == "4/23")
        assert(enemies[1].hp == 996 and enemies[2].hp == 1000)
        assert(enemies[3].hp == 977 and enemies[4].hp == 956)
        print("shared damage, active targets and three retarget timings verified")
        State("DONE")
        return
    end
    State("NONE")
end
