enemies = {"Asgore"}
enemypositions = {{0, 0}}
local round, elapsed, hits = 1, 0, 0
local stopAt = {36, 2, nil, 73, 36, 2} -- The fourth press arrives just outside the meter.
local previous = -1
local hpBefore = 1000

function EncounterStarting()
    Input = {Confirm=0}
    local monster = enemies[1]
    local original = monster.HandleAttack
    monster.HandleAttack = function(damage)
        local edge = 2 - 4 * (273 - 15) / 546
        local missed = round == 3 or round == 4
        local expected = ({2.2, edge, -1, -1, 2.2, edge})[round]
        assert(math.abs(Player.lasthitmultiplier - expected) < 0.00001)
        if round <= 4 then
            assert(damage == (missed and -1 or 0) and monster.hp == 1000)
        else
            local base = Player.atk + Player.weaponatk - monster.def
            assert(damage >= math.floor(base*expected+.5) and damage <= math.floor((base+2)*expected+.5))
            assert(monster.hp == hpBefore - damage)
        end
        original(damage)
        if missed then
            local missLine = GetLanguage() == "ru" and "Дрогнула рука? У меня тоже." or "Did your hand shake? Mine did, too."
            assert(monster.currentdialogue[1] == missLine)
        end
        assert(monster.landedHits == ({1, 2, 2, 2, 3, 4})[round])
        previous, hpBefore, hits = expected, monster.hp, hits + 1
    end
    Player.SetAttackAnim({"px"}, 1/60)
    State("ATTACKING")
end

function Update()
    Input.Confirm = 0
    if GetCurrentState() == "NONE" then
        elapsed = 1 -- The meter also moves on its entry frame.
        State("ATTACKING")
    elseif GetCurrentState() == "ATTACKING" then
        elapsed = elapsed + 1
        if hits < round and elapsed <= (stopAt[round] or 100) then
            assert(math.abs(Player.lasthitmultiplier - previous) < 0.00001)
        end
        if elapsed == stopAt[round] then Input.Confirm = 1 end
    end
end

function EnemyDialogueStarting()
    assert(hits == round)
    if round == 6 then
        print("Asgore received the center hit, edge hit and timeout")
        State("DONE")
    else
        if round == 4 then
            Player.atk = 100
            enemies[1].def = 10
        end
        round = round + 1
        State("NONE")
    end
end
