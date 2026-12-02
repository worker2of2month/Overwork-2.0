local runtime=getmetatable(_ENV).__index
function EventPage0()
    local driver, shared = EventPage1, runtime.EventPage1
    assert(_G == _ENV and _G.EventPage1 == driver)
    assert(load("return _G.EventPage1")() == driver)
    local script = UTPRDefaultRoot .. "/Lua/Events/NPC.lua"
    dofile(script)
    assert(EventPage1 ~= driver and runtime.EventPage1 == shared)
    assert(_G.EventPage1 == EventPage1)
    local npc, other = EventPage1, {}
    assert(loadfile(script, "t", other))()
    assert(type(other.EventPage1) == "function" and EventPage1 == npc)
    EventPage1 = driver
    runtime.visits = {}
    runtime.Input = setmetatable({}, {__index = function(_, key)
        local frame = Time.frameCount - 20
        if frame == 74 then assert(not Event.Exists("Far"), "expired event survived until next frame's input") end
        if frame >= 60 then
            if key == "Confirm" and (frame == 60 or frame == 62 or frame == 67) then return 1 end
            if key == "Right" then return frame == 64 and 1 or frame == 65 and 2 or 0 end
            if key == "Up" and frame == 66 then return 1 end
            return 0
        end
        if frame >= 46 then
            if key == "Up" then return ({[46]=1, [47]=2, [48]=2, [49]=-1})[frame] or 0 end
            if key == "Right" then
                return (frame == 47 or frame == 59) and 1 or frame >= 48 and frame <= 50 and 2 or 0
            end
            if key == "Down" then return frame == 50 and 1 or 0 end
            if key == "Confirm" and (frame == 51 or frame == 53) then return 1 end
            return 0
        end
        local active = key == "Confirm" and (frame == 1 or frame == 10)
            or key == "Up" and (frame >= 2 and frame <= 8 or frame >= 36 and frame <= 40)
            or key == "Right" and (frame >= 10 and frame <= 21 or frame >= 33 and frame <= 40)
            or key == "Left" and frame >= 22 and frame <= 30
        return active and 1 or 0
    end})
end

function EventPage1()
    local frame = Time.frameCount - 20
    local pos = Event.GetPosition("Player")
    if frame == 9 then
        assert(visits.Near == 1 and not visits.Far and not visits.Behind)
        assert(pos[2] == 206, "player passed through solid NPC")
        Event.Teleport("Player", 360, 200)
    elseif frame == 21 then
        assert(visits.Touch == 1 and pos[1] == 396)
    elseif frame == 32 then
        assert(visits.Touch == 2, "trigger failed to rearm after leaving")
        Event.Teleport("Player", 410, 200)
    elseif frame == 41 then
        assert(pos[1] < 419 and pos[2] > 209, "diagonal movement failed to slide along the wall")
        assert(visits.Near == 1 and not visits.Behind)
        Event.Teleport("Near", 424, 320)
        Event.SetSpeed("Near", 3)
        Event.MoveToPoint("Near", 500, 396, false, false)
        Event.Teleport("Far", 350, 320)
        Event.SetSpeed("Far", 3)
        Event.MoveToPoint("Far", 356, 326, true, false)
        assert(Event.GetDirection("Far") == 6, "a diagonal scripted walk should start facing right")
        Event.SetDirection("Far", 2)
        Event.Teleport("Far", 350, 322)
        assert(Event.isMoving("Far"), "teleport interrupted a scripted walk")
    elseif frame == 42 then
        local near = Event.GetPosition("Near")
        assert(not Event.isMoving("Near") and near[1] == 424 and math.abs(near[2]-322.121) < .002,
               "a scripted walk into a wall should stop after one sliding step")
        local far = Event.GetPosition("Far")
        assert(math.abs((far[2]-322)-(far[1]-350)) < .002 and Event.GetDirection("Far") == 2)
    elseif frame == 45 then
        local far = Event.GetPosition("Far")
        assert(far[1] == 356 and far[2] == 326 and not Event.isMoving("Far"))
        Event.Teleport("Player", 200, 300)
    elseif frame == 47 or frame == 48 then
        assert(Event.GetDirection("Player") == 6, "pressing Right while holding Up should face right")
        assert(pos[1] == 200+3*(frame-46) and pos[2] == 300+3*(frame-45),
               "each held axis should advance by the player's full step")
    elseif frame == 49 then
        assert(pos[1] == 209 and pos[2] == 309 and Event.GetDirection("Player") == 6)
    elseif frame == 50 then
        assert(pos[1] == 212 and pos[2] == 306 and Event.GetDirection("Player") == 2)
        Event.Teleport("Near", pos[1]+50, pos[2]-18)
    elseif frame == 52 then
        assert(visits.Near == 1, "Confirm reached beyond the diagonal interaction distance")
        Event.Teleport("Near", pos[1]+41, pos[2]-18)
    elseif frame == 54 then
        assert(visits.Near == 2, "Confirm missed the NPC in diagonal reach after releasing the keys")
        Event.SetPage("Behind", 2)
    elseif frame == 55 then
        assert(autoVisits == 1)
        Event.SetPage("Behind", 2)
    elseif frame == 56 then
        assert(autoVisits == 2, "setting the same automatic page should rearm it")
        Event.Teleport("Player", 200, 300)
        Event.Teleport("Near", 220, 310)
        Event.SetSpeed("Near", 1)
        Event.SetPage("Near", -2)
        Event.MoveToPoint("Near", 222, 310, true, false)
    elseif frame == 59 then
        assert(Event.Exists("Near") and Event.GetPage("Near") == -2)
        assert(Event.GetPosition("Near")[1] == 222 and not Event.isMoving("Near"))
        assert(pos[1] == 200 and not Event.isMoving("Player"), "inactive NPC lost its collider")
        Event.SetPage("Near", 1)
        Event.Teleport("Near", 257, 310)
    elseif frame == 61 then
        assert(visits.Near == 2)
        Event.GetSprite("Player").Scale(2, 1)
    elseif frame == 63 then
        assert(visits.Near == 3, "widening the player did not extend talk reach")
        Event.Teleport("Player", 398, 330)
    elseif frame == 64 then
        assert(pos[1] == 398, "scaled player walked into the wall")
        Event.GetSprite("Player").xscale = .5
    elseif frame == 65 then
        assert(pos[1] == 401, "narrow player remained blocked by the wall")
        Event.GetSprite("Player").Scale(1, -2)
        Event.Teleport("Near", 200, 377)
        Event.Teleport("Player", 200, 300)
    elseif frame == 68 then
        assert(visits.Near == 4, "vertical talk reach lost the scaled collider offset")
        Event.Teleport("Touch", 200, 246)
        Event.Teleport("Near", 179, 280)
        Event.MoveToPoint("Near", 182, 280, false, false)
    elseif frame == 69 then
        assert(visits.Touch == 3, "flipped player missed the touch trigger below its feet")
        assert(Event.GetPosition("Near")[1] == 179 and not Event.isMoving("Near"),
               "NPC passed through the flipped player")
        Event.GetSprite("Player").yscale = 2
    elseif frame == 70 then
        Event.MoveToPoint("Near", 182, 280, false, false)
    elseif frame == 73 then
        assert(Event.GetPosition("Near")[1] == 182 and visits.Touch == 3)
        Event.SetPage("Far", -1)
        Event.GetSprite("Player").yscale = -2
    elseif frame == 74 then
        assert(visits.Touch == 4, "touch did not rearm after flipping away")
        print("facing, nearest event, touch re-entry and wall sliding verified")
        Event.SetPage(Event.GetName(), -2)
        Event.StopCoroutine()
    end
end
