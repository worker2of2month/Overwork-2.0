enemies = {"Asgore", "Asgore"}
enemypositions = {{-80, 0}, {80, 0}}
local labels, misses, missedAt, entered = {}, 0
local make = CreateText
function CreateText(text, ...)
    local label = make(text, ...)
    if type(text) == "string" and text:find("[font:uidamagetext]", 1, true) then
        labels[#labels + 1] = label
    end
    return label
end
function EncounterStarting()
    local actor=Player
    Player=setmetatable({}, {__index=function(_,key)
        assert(key~="hp","native HUD and death checks must use the battle player")
        return actor[key]
    end})
    for i, monster in ipairs(enemies) do
        monster.Call("SetDamageUIOffset", {120, 40})
        monster.BeforeDamageCalculation = function() error("time-out should not calculate damage") end
        monster.HandleAttack = function(damage)
            assert(damage == -1 and monster.hp == 1000 and Player.lasthitmultiplier == -1)
            if i == 2 then monster.noattackmisstext = "WHIFF!" end
            misses = misses + 1
            missedAt = Time.frameCount
            monster.currentdialogue = {"[noskip][w:100]Still here."}
        end
    end
    Player.MultiTarget({1, 2})
    State("ATTACKING")
end
local positions
function EnemyDialogueStarting()
    assert(misses == 2 and Time.frameCount <= missedAt + 2)
    assert(#labels == 2)
    positions = {enemies[1].monstersprite.absx - 55, enemies[2].monstersprite.absx - 95}
    for i, monster in ipairs(enemies) do
        assert(labels[i].absx == positions[i])
        monster.Call("Move", {32, 12})
    end
    entered = true
end
function Update()
    if entered then
        local age = Time.frameCount - missedAt
        if age < 90 then
            for i, label in ipairs(labels) do assert(label.isactive and label.absx == positions[i]) end
        elseif age > 90 then
            assert(not labels[1].isactive and not labels[2].isactive)
            print("stationary misses overlap the next turn for 1.5 seconds")
            State("DONE")
        end
    end
end
