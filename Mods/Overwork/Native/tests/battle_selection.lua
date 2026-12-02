enemies = {"Asgore", "Asgore", "Asgore", "Asgore", "Asgore"}
enemypositions = {{-200, 0}, {-100, 0}, {0, 0}, {100, 0}, {200, 0}}

local actions = {
    {"ACTIONSELECT", "Down"}, {"ACTIONSELECT", "Right"}, {"ACTIONSELECT", "Confirm"},
    {"ENEMYSELECT", "Left"}, {"ENEMYSELECT", "Down"}, {"ENEMYSELECT", "Confirm"},
    {"ACTMENU", "Down"}, {"ACTMENU", "Right"}, {"ACTMENU", "Down"},
    {"ACTMENU", "Left"}, {"ACTMENU", "Confirm"},
    {"DIALOGRESULT", false}, {"MERCYMENU", "Right"}, {"MERCYMENU", "Down"},
    {"MERCYMENU", false}, {"ACTMENU", "Confirm"}, {"DIALOGRESULT", false}
}
local step = 0
local checked, custom = false, false
local showDialog = BattleDialog
function BattleDialog(lines)
    assert(lines[1] == "АСГОР 30 ATK 255 DEF\nKing of the Underground. Both hands are on his trident.", lines[1])
    checked = true
    return showDialog(lines)
end
function EncounterStarting()
    Input = setmetatable({}, {__index = Input})
    enemies[5].name = "Асгор"
    enemies[5].HandleCustomCommand = function(cmd)
        assert(cmd == "CHECK")
        custom = true
        State("DIALOGRESULT")
    end
end
function Update()
    if Time.frameCount < 40 then return end
    step = step + 1
    local action = actions[step]
    assert(action and GetCurrentState() == action[1], "unexpected state at step " .. step)
    for _, key in ipairs({"Left", "Right", "Down", "Confirm"}) do Input[key] = key == action[2] and 1 or 0 end
    if step == 8 then assert(Player.absx == 65 and Player.absy == 160) end
    if step == 9 then assert(Player.absx == 321 and Player.absy == 160) end
    if step == 12 then
        assert(checked and Player.lastenemychosen == 5)
        State("MERCYMENU")
    elseif step == 14 then
        assert(Player.absx == 65 and Player.absy == 190)
    elseif step == 15 then
        assert(Player.absx == 65 and Player.absy == 160)
        enemies[5].cancheck = false
        enemies[5].commands = {"Check"}
        State("ACTMENU")
    elseif step == 17 then
        assert(custom)
        print("battle selection and monster check verified")
        State("DONE")
    end
end
