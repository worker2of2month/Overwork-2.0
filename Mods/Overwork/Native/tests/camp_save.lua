local runtime = getmetatable(_ENV).__index
local mark = "CampTest.Stored"

local function aim(name)
    local p = Event.GetPosition(name)
    Event.Teleport("Player", p[1], p[2]-14)
    Event.SetDirection("Player", 8)
end

local function enterKeys(keys, callback)
    local previous, start = runtime.Input, Time.frameCount
    runtime.Input = setmetatable({}, {__index = function(_, k)
        return keys[Time.frameCount-start] == k and 1 or 0
    end})
    callback()
    runtime.Input = previous
end

function EventPage0()
    if Map.GetName()=="throne_ruins" then return end
    local bagItem=GetLanguage()=="ru" and "Cloudy Glasses" or "Toy Knife"
    local restored = GetRealGlobal(mark)
    if restored then
        local p = Event.GetPosition("Player")
        assert(p[1] == 426 and p[2] == 124, "saved coordinates were lost")
        assert(Inventory.GetItemID(bagItem) == -1, "deposited item reappeared in bag")
    else
        while Inventory.GetItemCount()>0 do Inventory.RemoveItem(1) end
        assert(Inventory.AddItem(bagItem))
    end
    aim("RefugeBox")
    local open, save = Inventory.SpawnBoxMenu, General.Save
    Inventory.SpawnBoxMenu = function()
        if restored then
            enterKeys({"Right","Confirm","Cancel"},open)
            assert(Inventory.GetItemID(bagItem)==1 and Inventory.GetItemCount()==1)
            print("Loaded the manual checkpoint and retrieved the deposited item")
            General.TitleScreen()
        else
            enterKeys({"Confirm","Cancel"},open)
            assert(Inventory.GetItemCount()==0)
            SetRealGlobal(mark,true)
            aim("RefugeSave")
        end
    end
    General.Save = function()
        enterKeys({"Confirm","Confirm"},save)
        print("Used the camp box and confirmed the save star")
        General.TitleScreen()
    end
    runtime.Input = setmetatable({}, {__index = function(_, k)
        return k=="Confirm" and Time.frameCount%12==0 and 1 or 0
    end})
end

function EventPage1()
    Player.Teleport("castle_refuge_yard", 472, 107, 8, true, true)
end
