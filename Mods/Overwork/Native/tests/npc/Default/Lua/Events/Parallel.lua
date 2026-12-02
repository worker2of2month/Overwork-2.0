local shared = getmetatable(_ENV).__index
local expected = {"M Z A", "M Z A", "M Z A3", "M A3 Late", "Late Z Z", "Late A3"}

local function record(page)
    local frame = Time.frameCount
    shared.calls = shared.calls or {}
    if expected[frame-1] and not shared.calls[frame] then
        local actual = table.concat(shared.calls[frame - 1], " ")
        assert(actual == expected[frame - 1], ("frame %d: %s"):format(frame - 1, actual))
    end
    shared.calls[frame] = shared.calls[frame] or {}
    table.insert(shared.calls[frame], page)
end

function EventPage1()
    local name, frame = Event.GetName(), Time.frameCount
    record(name)
    if name == "Z" then
        if frame == 2 then Event.SetPage("A", 3) end
        if frame == 3 then Event.StopCoroutine("A") end
        if frame == 5 and not shared.restarted then
            shared.restarted = true
            Event.Stop()
        end
    elseif name == "M" and frame == 4 then
        Event.SetPage(name, -2)
        Event.StopCoroutine()
    elseif name == "Late" and frame == 6 then
        Event.Remove("Z")
        Event.Remove("Z")
        assert(not pcall(Event.StopCoroutine, "Z"))
        Event.SetPage("A", -1)
        Event.SetPage("M", -1)
    elseif name == "Late" and frame == 7 then
        assert(not Event.Exists("Z") and not Event.Exists("M") and Event.GetPage("A") == 3)
        Event.SetPage("Hold", 1)
    elseif name == "Hold" then
        assert(not shared.holdStarted, "actor ran its parallel page again while its ordinary page was active")
        shared.holdStarted = true
        Event.SetPage(name, 2)
    elseif name == "Late" and shared.holdFinished then
        Event.Remove("Late")
        error("removed parallel event continued executing")
    elseif name == "Self" then
        if not shared.selfStarted then
            shared.selfStarted = frame
            Event.Remove("Victim")
            Event.StopCoroutine()
        else
            assert(shared.selfStarted == frame, "event discovery used a stale scene list")
            print("parallel event scheduling verified")
            Misc.DestroyWindow()
        end
    end
end

function EventPage2()
    assert(Event.GetName() == "Hold" and shared.holdStarted)
    General.Wait(3)
    Event.Stop()
    Event.SetPage("Hold", -2)
    shared.holdFinished = true
end

function EventPage3()
    record("A3")
    if Time.frameCount == 4 then Event.SetPage("Late", 1) end
    if Time.frameCount == 6 then
        assert(Event.GetPage("A") == -1)
        Event.SetPage("A", 3)
    end
    if shared.holdFinished and not Event.Exists("Late") then
        Event.SetPage("Self", 1)
    end
end
