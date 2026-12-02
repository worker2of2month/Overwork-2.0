function EventPage1()
    local sprite = Event.GetSprite("Arm")
    assert(sprite.width == 20 and sprite.height == 20, "Lua received scene dimensions for the texture")
    assert(sprite.rotation == 0 and sprite.xscale == 1 and sprite.yscale == 1)
    Event.Rotate("Arm", 0, 0, 90, true, false)
    assert(not Event.IsRotating("Arm") and sprite.rotation == 0, "event ignored its authored rotation")
    local function cross()
        Event.Teleport("Player", 340, 160)
        Event.MoveToPoint("Player", 340, 240, false, true)
        return Event.GetPosition("Player")[2]
    end
    assert(cross() < 181, "authored horizontal collider did not block the player")
    sprite.rotation = 0
    assert(cross() == 240, "collider kept its previous orientation")
    sprite.Scale(1, 1)
    assert(cross() < 171, "normalizing the scene scale did not resize the collider")
    sprite.xscale = 0.1
    assert(cross() == 240, "Lua scale did not narrow the collider")
    sprite.Set("px")
    assert(sprite.width == 1 and sprite.height == 1 and sprite.xscale == 0.1)
    print("texture dimensions, scene pose and live NPC collider verified")
end
