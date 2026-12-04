local eventName = "Afterlight"
local flashFrames = 42

function EventPage0()
    if Event.GetPage(eventName) ~= 1 then return end
    local pos = Event.GetPosition("Player")
    if pos[1] > 460 and math.abs(pos[2] - 350) < 60 then
        Event.SetPage(eventName, -1)
        return
    end
    Player.CanMove(false)
    Screen.Flash(flashFrames, 255, 255, 255, 255, false)
end

function EventPage1()
    General.Wait(flashFrames)
    Player.CanMove(true)
    Event.SetPage(eventName, -1)
end
