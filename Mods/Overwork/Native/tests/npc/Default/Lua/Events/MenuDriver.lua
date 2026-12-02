local runtime=getmetatable(_ENV).__index
local presses = {
    [1]="Menu", [2]="Confirm", [3]="Confirm", [4]="Confirm", [8]="Cancel", [10]="Confirm",
    [24]="Menu", [25]="Confirm", [26]="Confirm", [27]="Left", [28]="Confirm", [35]="Cancel", [40]="Confirm",
    [50]="Menu", [51]="Confirm", [52]="Up", [53]="Confirm", [300]="Confirm",
    [311]="Menu", [312]="Confirm", [313]="Confirm", [314]="Right", [315]="Confirm",
    [321]="Cancel", [324]="Confirm", [331]="Cancel", [334]="Confirm", [340]="Confirm",
    [342]="Menu", [343]="Confirm", [344]="Confirm", [345]="Confirm",
    [347]="Cancel", [348]="Down", [349]="Confirm", [350]="Confirm"
}
local phone, waitingAt, resumedAt, infoPages, checkedPhone = nil, nil, nil, 0, false
local itemFrames = 0
local walkStart

function EventPage0()
    runtime.visits = {}
    Inventory.AddItem("Toy Knife")
    runtime.OnTextAdvance = function(text, finished)
        if finished then return end
        local frame = Time.frameCount - 20
        if frame >= 315 and frame < 340 then
            assert(text.lineCount() == 2 and text.currentLine == infoPages)
            assert(text.GetTextHeight() <= 120)
            infoPages = infoPages + 1
        elseif frame >= 53 and frame < 311 then phone = text end
    end
    runtime.Input = setmetatable({}, {__index = function(_, key)
        local frame = Time.frameCount - 20
        if phone and phone.isactive then
            local printed = phone.currentReferenceCharacter
            local pause = #"* But you don't have a cellphone... "
            if printed == pause and not waitingAt then waitingAt=frame end
            if printed > pause and not resumedAt then resumedAt=frame end
        end
        return presses[frame] == key and 1 or 0
    end})
end

function EventPage1()
    local frame = Time.frameCount - 20
    if frame >= 2 and frame <= 4 then
        itemFrames = itemFrames + 1
        if itemFrames == 1 then
            walkStart = Event.GetPosition("Player")
            Event.MoveToPoint("Player", walkStart[1]+2, walkStart[2], true, false)
        elseif itemFrames == 3 then
            assert(Event.GetPosition("Player")[1] == walkStart[1]+2 and not Event.isMoving("Player"),
                   "ITEM paused scripted movement")
            Event.Teleport("Player", walkStart[1], walkStart[2]+1)
            Event.MoveToPoint("Player", walkStart[1], walkStart[2], true, false)
        end
    elseif frame == 20 then
        assert(itemFrames == 3, "parallel map event paused in ITEM")
        assert(Player.GetWeapon() == "Toy Knife" and Inventory.IsItemInTheInventory("Stick"))
    elseif frame == 45 then
        assert(Inventory.GetItemCount() == 0)
    elseif frame > 300 and not checkedPhone then
        assert(phone and not phone.isactive and waitingAt and resumedAt)
        -- [w:10] holds for half a second plus the preceding glyph's interval.
        assert(resumedAt-waitingAt >= 30 and resumedAt-waitingAt <= 33, resumedAt-waitingAt)
        checkedPhone = true
        Inventory.AddItem("Temmie Armor")
    elseif frame == 339 then
        assert(not visits.Neighbor, "inventory input reached the NPC")
    elseif frame == 341 then
        assert(visits.Neighbor == 1, "NPC interaction did not resume after ITEM")
        assert(infoPages == 2 and Inventory.GetItemID("Temmie Armor") == 1 and Player.GetArmor() == "Bandage")
        Inventory.AddItem("Temmie Armor")
        Inventory.AddItem("Starfait")
    elseif frame == 344 then
        Inventory.RemoveItem(1)
    elseif frame == 346 then
        assert(Inventory.GetItemID("Temmie Armor") == 1 and Player.GetArmor() == "Bandage",
               "USE equipped a different copy after the selected one disappeared")
    elseif frame == 349 then
        Inventory.SetArmor("Temmie Armor")
    elseif frame == 351 then
        assert(Inventory.GetItemCount() == 1 and Inventory.GetItemID("Bandage") == 1,
               "USE lost the selected Starfait when an earlier item was equipped")
        print("overworld equip, drop, empty inventory and cellphone pause verified; long INFO fits both pages")
        Event.SetPage(Event.GetName(), -2)
        Event.StopCoroutine()
    end
end
