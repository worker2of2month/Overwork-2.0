local runtime=getmetatable(_ENV).__index
local entered
function EventPage0()
    entered = Time.frameCount
    local player = Event.GetSprite("Player")
    if not runtime.transferRun then
        runtime.transferRun = {player = player, leg = 0}
        SetRealGlobal("CYFInternalCharacterSelected", true)
        player.Scale(1.5, .75)
        player.color32 = {200, 80, 30}
        player.SetPivot(.4, .1)
        transferRun.overlay = CreateSprite("empty", "Top")
        transferRun.child = CreateSprite("empty")
        transferRun.child.SetParent(transferRun.overlay)
        transferRun.caption = CreateText({"Room caption"}, {40, 40}, 160, "Top")
        runtime.Input = setmetatable({}, {__index = function(_, button)
            if transferRun.held and button == "Up" then return 2 end
            return transferRun.walk and button == "Right" and 1 or 0
        end})
        return
    end
    local r = transferRun
    assert(not r.overlay.isactive and not r.child.isactive and not r.caption.isactive,
           "graphics from the previous map remained active")
    assert(r.player.isactive and r.player == player, "room change replaced the player sprite")
    assert(player.xscale == 1.5 and player.yscale == .75 and player.color32[2] == 80)
    assert(math.abs(player.xpivot - .4) < .001 and math.abs(player.ypivot - .1) < .001)
    local physical = r.leg == 1
    assert(Map.GetName() == (r.leg == 2 and "test5" or "test2"))
    assert(Event.GetDirection("Player") == (physical and 6 or 0))
    local pos = Event.GetPosition("Player")
    assert(pos[1] == (physical and 40 or 320) and pos[2] == 240)
    if r.leg == 3 then
        print("player sprite survived portal and both scripted teleports")
        Misc.DestroyWindow()
    end
    r.walk = false
end

function EventPage1()
    local r = transferRun
    local frame = Time.frameCount - entered
    if r.leg == 2 and frame == 32 then
        assert(Event.GetDirection("Player") == 8, "held direction failed to turn the player after teleport")
        r.leg, r.held = 3, false
        Player.Teleport("test2", 320, 240, 0, true, true)
        return
    end
    if frame ~= 30 then return end
    if r.leg == 0 then
        Event.Teleport("Player", 2030, 212)
        r.leg, r.walk = 1, true
    elseif r.leg == 1 then
        r.leg = 2
        Player.Teleport("test5", 320, 240)
    elseif r.leg == 2 then
        assert(r.player.spritename == "FriskUT/9" or r.player.spritename == "FriskUT/11",
               "unspecified direction lost the previous facing animation")
        r.held = true
    end
end
