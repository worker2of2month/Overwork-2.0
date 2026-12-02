local runtime=getmetatable(_ENV).__index
function EventPage0() end

function EventPage1()
    if GetGlobal("usedLethalPie") then
        assert(Player.GetHP() == 7 and Inventory.GetItemCount() == 0)
        print("item health preserved fractional HP and restored the checkpoint on zero")
        Misc.DestroyWindow()
        return
    end
    Player.SetHP(7)
    General.Save(true)
    Player.SetMaxHP(1)
    Player.ForceHP(2.5)
    Inventory.AddItem("Snail Pie")
    Inventory.AddItem("Snail Pie")
    local firstMessage = false
    runtime.OnTextAdvance = function(text, finished)
        if finished then return end
        if text.textMaxWidth==320 then
            assert(text.x==160 and text.y==112 and Player.GetHP()==Player.GetMaxHP())
        else
            assert(not firstMessage, "a lethal item opened an ordinary item dialog")
            assert(Player.GetHP() == .5, "item rounded fractional HP up to one")
            firstMessage = true
        end
    end
    local start = Time.frameCount + 20 -- Wait for the map to fade in before using ITEM.
    local armed = false
    runtime.Input = setmetatable({}, {__index=function(_,key)
        local age = Time.frameCount-start
        if age == 20 and not armed then
            assert(firstMessage and Inventory.GetItemCount() == 1)
            Player.SetHP(1)
            SetGlobal("usedLethalPie", true)
            armed = true
        end
        if key == "Menu" and (age == 1 or age == 21) then return 1 end
        if key == "Cancel" and age == 8 then return 1 end
        if key == "Confirm" and (age >= 2 and age <= 4 or age == 10 or age >= 22 and age <= 24 or age > 24 and age%6 == 0) then return 1 end
        return 0
    end})
    Event.SetPage(Event.GetName(), -1)
    Event.Stop()
end
