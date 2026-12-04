-- Run the installed chest event so both branches exercise the normal Lua API.
dofile(UTPRModRoot .. "/Lua/Events/BoxTest.lua")
local boxEvent = EventPage1
local activeText, start, keys

function OnTextAdvance(text, finished)
    if not finished then activeText = text end
end

local function inputs(schedule)
    start, keys = Time.frameCount, schedule
    Input = setmetatable({}, {__index = function(_, name)
        local pressed = keys[Time.frameCount - start]
        return pressed and pressed[name] and 1 or 0
    end})
end

function EventPage0() end

function EventPage1()
    assert(not pcall(General.SetChoice, {"Yes", {}}))
    inputs({[1]={Confirm=true,Right=true}, [5]={Cancel=true}, [6]={Up=true},
            [7]={Right=true,Confirm=true}, [9]={Confirm=true}})
    boxEvent()
    assert(lastChoice == 1 and Time.frameCount == start+10 and not activeText.isactive)

    assert(Inventory.AddItem("Toy Knife"))
    inputs({[2]={Cancel=true}, [4]={Down=true}, [5]={Confirm=true},
            [8]={Confirm=true}, [9]={Cancel=true}})
    boxEvent()
    assert(lastChoice == 0 and Inventory.GetItemCount() == 0)

    -- Right column, slot ten: horizontal input must leave the heart there.
    Player.CanMove(true)
    local pos=Event.GetPosition("Player")
    inputs({[1]={Right=true}, [2]={Up=true}, [3]={Left=true},
            [4]={Down=true}, [5]={Confirm=true,Right=true}, [6]={Cancel=true}})
    Inventory.SpawnBoxMenu()
    local after=Event.GetPosition("Player")
    assert(after[1]==pos[1] and after[2]==pos[2], "box input moved the player")
    assert(Inventory.GetItemID("Toy Knife") == 1)
    Inventory.RemoveItem(1)

    inputs({[4]={Cancel=true}, [6]={Confirm=true}})
    Inventory.SpawnBoxMenu()
    assert(not activeText.isactive)

    local function openBox(buttons)
        local schedule={}
        for i,button in ipairs(buttons) do schedule[i]={[button]=true} end
        inputs(schedule)
        Inventory.SpawnBoxMenu()
    end
    for i=1,8 do assert(Inventory.AddItem("Bandage")) end
    openBox({"Confirm","Confirm","Confirm","Confirm","Confirm","Confirm","Confirm","Confirm","Cancel"})
    for _,name in ipairs({"Empty Gun","Cowboy Hat","Starfait","Starfait"}) do
        assert(Inventory.AddItem(name))
    end
    openBox({"Confirm","Confirm","Confirm","Cancel"})
    assert(Inventory.GetItemCount()==2 and Inventory.GetItemID("Starfait")==1, "full box accepted another item")
    for i=1,6 do assert(Inventory.AddItem("Testing Dog")) end
    openBox({"Right","Up","Confirm","Cancel"})
    assert(Inventory.GetItemCount()==8 and Inventory.GetItemID("Cowboy Hat")==-1, "full bag accepted another item")
    Inventory.RemoveItem(8)
    openBox({"Right","Up","Confirm","Cancel"})
    assert(Inventory.GetItemID("Cowboy Hat")==8, "tenth box slot lost its item")
    Inventory.RemoveItem(8)
    openBox({"Right","Up","Up","Confirm","Cancel"})
    assert(Inventory.GetItemID("Empty Gun")==8, "ninth box slot lost its item")

    local checked = false
    function CheckGlyphs()
        local glyphs = activeText.GetLetters()
        assert(glyphs[1].absx == 53)
        local last = glyphs[#glyphs]
        assert(last.absx > 356 and last.absy < glyphs[1].absy)
        checked = true
    end
    inputs({[145]={Confirm=true}})
    General.SetChoice({"[font:sans]Я\nЁ", "A\nB[func:CheckGlyphs]"}, "", true)
    assert(checked and lastChoice == 0)

    local function checkQuestion(markup, questionColor, starColor)
        local sampled = false
        function OnTextAdvance(text, finished)
            if finished then return end
            local glyphs = text.GetLetters()
            for index, expected in pairs({[1] = starColor, [3] = questionColor}) do
                local rgb = glyphs[index].color32
                assert(rgb[1] == expected[1] and rgb[2] == expected[2] and rgb[3] == expected[3],
                       "incorrect choice question or asterisk color")
            end
            sampled = true
        end
        inputs({[2]={Cancel=true}, [6]={Confirm=true}})
        General.SetChoice({"Y", "N"}, markup .. "Я?")
        assert(sampled)
    end
    local red, white = {255,0,0}, {255,255,255}
    checkQuestion("", white, white)
    checkQuestion("[novoice][color:ff0000]", red, red)
    checkQuestion("[color:ff0000][starcolor:00ff00]", red, {0,255,0})
    print("choice typing, two columns, Cyrillic and both chest branches verified")
end
