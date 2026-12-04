local inGallery
local peakVolume = 0.50
local doorwayLevel = 0.62

local function smooth(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

local function updateVista()
    local x = Event.GetPosition("Player")[1]
    local level
    if inGallery then
        Event.Teleport("Barrier", 576 + Misc.cameraX * 0.6, 168)
        -- The west wall shelters the entrance. The player passes the light near x=960.
        level = smooth((x - 64) / 836) * (1 - (1 - doorwayLevel) * smooth((x - 960) / 240))
    else
        -- On the terrace the same light is behind the player, to the west.
        level = doorwayLevel * (1 - smooth((x - 64) / 500))
    end
    NewAudio.SetVolume("src", peakVolume * level)
end

function EventPage0()
    inGallery = Map.GetName() == "broken_gallery"
    NewAudio.PlaySound("src", "Overworld/distant_barrier", true, 0)
    -- Room-local audio is released at a doorway. Both views share the same playback phase.
    local duration = NewAudio.GetTotalTime("src")
    if duration > 0 then NewAudio.SetPlayTime("src", Time.time % duration) end
    updateVista()
end

function EventPage1()
    updateVista()
end
