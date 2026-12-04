local runtime = getmetatable(_ENV).__index

function EventPage1()
    Player.Teleport("castle_barrier_chamber", 64, 104, 8, true, true)
end

function EventPage0()
    if Map.GetName() ~= "castle_barrier_chamber" then return end
    local star = Event.GetPosition("BarrierSave")
    local king = Event.GetPosition("Asgore")
    if GetAlMightyGlobal("BarrierTest.Lost") then
        local p = Event.GetPosition("Player")
        assert(p[1] == star[1] and p[2] == star[2] - 30)
        assert(GetRealGlobal("Overwork.BarrierChallenge.Heard") and not GetRealGlobal("ow_phase_three_complete"))
        assert(Inventory.GetItemCount() == 1 and Inventory.GetItemID("Sea Tea") == 1)
        if not GetAlMightyGlobal("BarrierTest.Restored") then
            print("Restored at the barrier star after a lethal attack")
            SetAlMightyGlobal("BarrierTest.Restored", true)
            runtime.Input = setmetatable({}, {__index = function() return 0 end})
            return
        end
    else
        while Inventory.GetItemCount() > 0 do Inventory.RemoveItem(1) end
        assert(Inventory.AddItem("Sea Tea"))
        Event.Teleport("Player", king[1], king[2] - 154)
    end
    runtime.Input = setmetatable({}, {__index = function(_, key)
        local p = Event.GetPosition("Player")
        if math.abs(p[1] - king[1]) > 1.5 then
            return key == (p[1] > king[1] and "Left" or "Right") and 2 or 0
        end
        if key == "Up" then return 2 end
        if p[2] >= king[2] - 125 then
            if key == "Confirm" and Time.frameCount % 12 == 3 then return 1 end
            if key == "Cancel" and Time.frameCount % 12 == 8 then return 1 end
        end
        return 0
    end})
end
