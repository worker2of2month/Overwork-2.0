local runtime=getmetatable(_ENV).__index
local entered, sawBlack

function EventPage0()
    Event.Teleport("Player", 350, 769)
    Event.SetDirection("Player", 2)
    runtime.Input = setmetatable({}, {__index = function(_, key)
        if not entered then return 0 end
        local frame = Time.frameCount - entered
        if key == "Down" and frame == 31 or key == "Confirm" and frame == 32 then return 1 end
        return 0
    end})
    local enterShop = General.EnterShop
    General.EnterShop = function(name, instant)
        local p = Event.GetPosition("Player")
        assert(name == "Dummy" and instant and p[1] == 350 and p[2] == 630)
        assert(sawBlack and not Event.Exists("Tone"))
        print("ladder reached the merchant")
        return enterShop(name, instant)
    end
end

function EventPage1()
    if not entered then entered = Time.frameCount - 1 end
    local frame = Time.frameCount - entered
    local player = Event.GetSprite("Player")
    if frame == 3 or frame == 5 then
        local height = frame == 3 and 58 or 54
        assert(player.height == height, string.format("frame %d: %s is %d pixels high", frame, player.spritename, player.height))
        assert(Misc.cameraX == 30 and Misc.cameraY == 769 - 240 + height / 2,
               "camera did not follow the centre of the current player frame")
        if frame == 3 then
            Event.SetAnimHeader("Player", "MK")
            player.Scale(1, 2)
        else
            player.Scale(1, 1)
            Event.SetAnimHeader("Player", "")
            Event.Teleport("Player", 20, 20)
        end
    elseif frame == 7 then
        assert(Misc.cameraX == 0 and Misc.cameraY == 0)
        Event.Teleport("Player", 1500, 1150)
    elseif frame == 9 then
        assert(Misc.cameraX == 885 and Misc.cameraY == 682)
        Event.Teleport("Player", 350, 769)
        Event.SetDirection("Player", 4)
    elseif frame == 11 then
        Event.SetDirection("Player", 2)
    end
    if Event.Exists("Tone") then
        local tone = Event.GetSprite("Tone")
        assert(math.abs(tone.absy - Misc.cameraY - 240) < 0.001)
        if tone.alpha32 == 255 then
            assert(math.abs(Misc.cameraY - 537) <= Event.GetSpeed("Player"))
            sawBlack = true
        end
    end
end
