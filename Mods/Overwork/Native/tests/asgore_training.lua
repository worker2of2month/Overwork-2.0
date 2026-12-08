-- Walk through Chara's training with ordinary menu input and confirm that it
-- teaches every lesson, leaves the SOULs to Asgore's phases and leaves nothing behind.
SetAlMightyGlobal("Overwork.Training.Done", nil)
local lessons = require("SoulLessons")
lessons.forget()
local bag = {"Bandage", "Snowman Piece"}
Inventory.SetInventory(bag)
trainingRun = true
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local plan = require("TrainingLessons").lessons
local update = Update
local previous, age, played, pressed = nil, 0, {}, false

function Update()
    update()
    for _, key in ipairs({"Confirm", "Left", "Right", "Up", "Down", "Menu"}) do rawset(Input, key, 0) end
    local state = GetCurrentState()
    if state ~= previous then previous, age = state, 0 end
    age = age + 1
    if state == "ACTIONSELECT" or state == "ENEMYSELECT" then
        if age == 2 then rawset(Input, "Confirm", 1) end
    elseif state == "ATTACKING" then
        if age == 36 then rawset(Input, "Confirm", 1) end
    elseif state == "DEFENDING" then
        local wave = Wave[1]
        if age == 1 then
            played[#played + 1] = wave.scriptname == "ASGORE_phase2_sixroots" and phaseTwoPattern or wave.scriptname
        end
        -- Read each SOUL's explanation; the test does not dodge.
        if phaseTwoLesson or Encounter and Encounter.phaseTwoLesson then
            rawset(Input, "Confirm", age % 4 == 0 and 1 or 0)
        end
        -- The orange SOUL slides on its own; steer it from side to side.
        if phaseTwoActiveSoul == "orange" then
            rawset(Input, math.floor(Time.frameCount / 30) % 2 == 0 and "Left" or "Right", 2)
        end
    else
        rawset(Input, "Confirm", age % 4 == 0 and 1 or 0)
    end
end

-- The training ends with State("DONE") from inside its own state handler.
local state = State
local function verify()
    assert(#played == #plan, ("played %d of %d lessons"):format(#played, #plan))
    for i, lesson in ipairs(plan) do
        assert(played[i] == (lesson.wave or lesson.duet), ("lesson %d played %s"):format(i, tostring(played[i])))
    end
    -- The SOULs belong to the battle: Chara still explains each of them there.
    for _, id in ipairs({"cyan", "orange", "purple", "green", "yellow", "blue"}) do
        assert(lessons.pending(id), "the training spent the " .. id .. " SOUL's explanation")
    end
    assert(Inventory.ItemCount == #bag and Inventory.GetItem(1) == bag[1] and Inventory.GetItem(2) == bag[2],
           "the training changed the bag")
    assert(GetAlMightyGlobal("Overwork.Training.Done") == true)
    print("training taught " .. #played .. " lessons and left the SOULs to the battle")
end
function State(name, ...)
    if name == "DONE" then verify() end
    return state(name, ...)
end
