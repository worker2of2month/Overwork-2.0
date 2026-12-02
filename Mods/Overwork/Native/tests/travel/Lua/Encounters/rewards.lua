enemies = {"Reward", "Reward"}
enemypositions = {{-50, 0}, {50, 0}}
fleesuccess = true
local mode = GetRealGlobal("reward_mode")
local escape = mode == "reward_flee" or mode == "reward_custom"
local frame = 0
local result
local display = BattleDialog

function BattleDialog(lines)
    result = lines[1]
    return display(lines)
end

function EncounterStarting()
    Inventory.AddCustomItems({"Battle Token"}, {3})
    assert(Inventory.AddItem("Battle Token"))
    Input = setmetatable({}, {__index = Input})
    fleetexts = mode == "reward_custom" and {"[instant]See you.[next]"} or "ignored"
end

function Update()
    frame = frame + 1
    Input.Confirm, Input.Down = 0, 0
    if frame == 5 then
        enemies[1].Call(mode == "reward_spare" and "Spare" or "Kill", false)
        if escape then State("MERCYMENU") else enemies[2].Call("Spare", false) end
    elseif escape and frame == 8 then
        Input.Down = 1
    elseif escape and frame == 10 then
        Input.Confirm = 1
    elseif frame == 12 then
        assert(GetCurrentState() == "DIALOGRESULT" and result)
        if escape then
            assert(Inventory.ItemCount == 2)
            if mode == "reward_custom" then assert(result == fleetexts[1])
            else assert(result:find("10 EXP\rand 20 GOLD.", 1, true)) end
            Flee()
            State("DEFENDING")
        else
            assert(Inventory.ItemCount == 1 and result:find("YOU WON!", 1, true))
        end
    elseif frame == 50 then
        assert(GetCurrentState() == "DIALOGRESULT")
        SetRealGlobal("reward_dialog_checked", true)
        if escape then Input.Confirm = 1 else State("DONE") end
    end
end
