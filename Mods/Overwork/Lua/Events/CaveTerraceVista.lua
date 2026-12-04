local vista
local lastAlpha
local lastPlayerY
local stairThreshold = 1144

local function enterHall()
    Event.Teleport("Player", 2620, 3022)
    Event.SetDirection("Player", 4)
end

local function enterCave()
    Event.Teleport("Player", 1212, 1100)
    Event.SetDirection("Player", 2)
end

function EventPage0()
    local p = Event.GetPosition("Player")
    local x, y = p[1], p[2]
    -- Older saves can put the player on the previous hall floor or in its retired approach.
    if y > 1390 and y < 2190 then
        if x > 2600 or (y < 1460 and x > 1500) then
            enterHall()
        else
            Event.Teleport("Player", x, y + 1280)
        end
    elseif (x > 1390 and y >= 1000 and y <= 1390) or (x >= 1280 and y >= 1024 and y <= 1114) then
        enterCave()
    end
    lastPlayerY = Event.GetPosition("Player")[2]
end

function EventPage1()
    local p = Event.GetPosition("Player")
    local x, y = p[1], p[2]
    -- The cut extends past both rock walls. A save above the arch can still descend.
    if x >= 1130 and x <= 1310 and lastPlayerY <= stairThreshold and y >= stairThreshold and y > lastPlayerY then
        enterHall()
    elseif x >= 2660 and x <= 2720 and y >= 2968 and y <= 3040 and Event.GetDirection("Player") == 6 then
        enterCave()
    end
    lastPlayerY = Event.GetPosition("Player")[2]
    local alpha = math.max(0, math.min(1, (575 - y) / 67))
    if alpha ~= lastAlpha then
        vista = vista or Event.GetSprite("TerraceVista")
        vista.alpha = alpha
        lastAlpha = alpha
    end
end
