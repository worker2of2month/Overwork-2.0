local vista
local lastAlpha
function EventPage0()
    local version = "Overwork.CastleBarrier.JoinedHall"
    if GetRealGlobal(version) then return end
    local p = Event.GetPosition("Player")
    local x, y = p[1], p[2]
    -- Preserve the same floor tile on both historical layouts of the hall.
    -- Saves made on the removed switchback resume at its surviving stairs.
    if y >= 2400 then
        Event.Teleport("Player", x - 1180, y - 1420)
    elseif y > 1390 and y < 2190 then
        if x > 2600 or (y < 1460 and x > 1500) then
            Event.Teleport("Player", 1212, 1300)
        else
            Event.Teleport("Player", x - 1180, y - 140)
        end
    elseif (x > 1390 and y >= 1000 and y <= 1390)
        or (x >= 1280 and y >= 1024 and y <= 1114)
        or (y > 1150 and y <= 1390 and (x < 1180 or x > 1250 or y > 1340)) then
        Event.Teleport("Player", 1212, 1128)
    end
    SetRealGlobal(version, true)
end

function EventPage1()
    local y = Event.GetPosition("Player")[2]
    local alpha = math.max(0, math.min(1, (575 - y) / 67))
    if alpha ~= lastAlpha then
        vista = vista or Event.GetSprite("TerraceVista")
        vista.alpha = alpha
        lastAlpha = alpha
    end
end
