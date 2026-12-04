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
    local room=Map.GetName()
    if room=="throne_ruins" then return end
    local atBarrier=room=="castle_barrier_chamber"
    local bagItem=GetLanguage()=="ru" and "Cloudy Glasses" or "Toy Knife"
    local restored = GetRealGlobal(mark)
    if restored and not atBarrier then
        assert(NewAudio.GetAudioName("StaticKeptAudio", false) == "mus_toomuch", "legacy checkpoint restored the old score")
        local p = Event.GetPosition("Player")
        assert(p[1] == 426 and p[2] == 124, "saved coordinates were lost")
        assert(Inventory.GetItemID(bagItem) == -1, "deposited item reappeared in bag")
    elseif not restored then
        while Inventory.GetItemCount()>0 do Inventory.RemoveItem(1) end
        assert(Inventory.AddItem(bagItem))
    end
    aim(atBarrier and "BarrierBox" or "RefugeBox")
    local open, save = Inventory.SpawnBoxMenu, General.Save
    Inventory.SpawnBoxMenu = function()
        if atBarrier then
            enterKeys({"Right","Confirm","Cancel"},open)
            assert(Inventory.GetItemID(bagItem)==1 and Inventory.GetItemCount()==1)
            print("Loaded the manual checkpoint and retrieved the deposited item at the barrier")
            General.TitleScreen()
        elseif restored then
            Inventory.SpawnBoxMenu=open
            Player.Teleport("castle_barrier_chamber",64,104,6,true,true)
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
