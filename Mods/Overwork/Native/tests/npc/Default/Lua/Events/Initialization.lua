local shared = getmetatable(_ENV).__index

function EventPage0()
    local name = Event.GetName()
    if name == "Zeta" then
        assert(not shared.started or shared.transferring)
        shared.started = Time.frameCount
        shared.finished = nil
        shared.firstAuto = nil
        shared.lastAuto = nil
        if Event.Exists("Removed") then Event.Remove("Removed") end
        Event.MoveToPoint("Alpha", 74, 50, true, false)
        shared.Input = setmetatable({}, {__index = function(_, key)
            return key == "Right" and 1 or 0
        end})
    else
        assert(name == "Alpha", "a removed event ran its initialization")
        assert(shared.started and Time.frameCount > shared.started, "initialization pages shared a frame or ran out of order")
        assert(Event.GetPosition("Alpha")[1] > 70, "scripted movement stopped during initialization")
        assert(Event.GetPosition("Player")[1] == 320, "player input ran during initialization")
        shared.finished = Time.frameCount
    end
end

function EventPage2()
    assert(shared.finished and Time.frameCount > shared.finished)
    if Event.GetName() == "ZAuto" then
        assert(not shared.firstAuto)
        shared.firstAuto = Time.frameCount
    else
        assert(shared.firstAuto and Time.frameCount > shared.firstAuto, "automatic pages ran out of scene order")
        shared.lastAuto = Time.frameCount
    end
end

function EventPage1()
    assert(shared.finished and Time.frameCount > shared.finished, "parallel event ran during initialization")
    local x = Event.GetPosition("Player")[1]
    if shared.transferring then
        assert(Time.frameCount == shared.finished + 1 and x > 320, "instant arrival delayed player control")
        if Event.GetName() == "Zeta" then print("ordered map initialization verified") end
        Event.SetPage(Event.GetName(), -2)
        Event.StopCoroutine()
        return
    end
    if Time.frameCount - shared.finished < 20 then
        assert(x == 320, "player moved before the map finished fading in")
        return
    end
    assert(x > 320, "control did not return when the fade finished")
    assert(shared.lastAuto, "both automatic events should have run during the fade")
    if Event.GetName() == "Zeta" then
        shared.transferring = true
        Player.Teleport("initialization", 320, 200, 2, true, true)
    end
    Event.StopCoroutine()
end
