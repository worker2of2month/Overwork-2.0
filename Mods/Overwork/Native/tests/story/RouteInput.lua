local runtime=getmetatable(_ENV).__index
function EventPage0()
    local events = {
        newhome1 = {"Story1", "Story2"}, newhome2 = {"Story3"},
        newhome3 = {"Story4", "Story5"}, Void = {"TheFinalChoice"}
    }
    for _, name in ipairs(events[Map.GetName()]) do
        if Event.Exists(name) then
            local sprite = Event.GetSprite(name)
            assert(sprite.width == 1 and sprite.height == 1, name .. " must expose its 1x1 texture")
            assert(sprite.xscale == 1 and sprite.yscale == 1 and sprite.rotation == 0)
        end
    end
    -- Follow the corridor and turn north at the bend in the second map.
    runtime.Input = setmetatable({}, {__index = function(_, key)
        if key == "Confirm" then return Time.frameCount % 6 == 0 and 1 or 0 end
        local p = Event.GetPosition("Player")
        local north = Map.GetName() == "newhome2" and p[1] >= 318 and p[2] < 597
        return key == (north and "Up" or "Right") and 2 or 0
    end})
end
