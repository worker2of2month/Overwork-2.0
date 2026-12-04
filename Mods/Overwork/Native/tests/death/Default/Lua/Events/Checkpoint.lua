local runtime=getmetatable(_ENV).__index
local function boxMenu(keys)
    local start=Time.frameCount
    runtime.Input=setmetatable({}, {__index=function(_,key)
        return keys[Time.frameCount-start]==key and 1 or 0
    end})
    Inventory.SpawnBoxMenu()
end
local function checkEvents()
    assert(Event.GetAnimHeader("Walker") == "Fallen")
    assert(Event.GetSprite("Walker").spritename == "empty")
    assert(Event.GetPage("Gate") == 2)
    local gate = Event.GetSprite("Gate")
    assert(gate.spritename == "px" and gate.xpivot == .25 and gate.ypivot == .75)
    local holder = CreateSprite("px")
    assert(not pcall(gate.SetParent, holder) and not pcall(holder.SetParent, gate))
    Screen.DispImg("px", 61, 20, 30)
    local icon = Event.GetSprite("Image61")
    Event.Rotate("Image61", 0, 0, 15, false, false)
    icon.SetAnchor(.75, .25)
    icon.SetParent(holder)
    icon.MoveTo(0, 0)
    assert(icon.absx == holder.absx + .25 and icon.absy == holder.absy - .25)
    holder.z = 7
    icon.z = -2
    local attached = Event.GetPosition("Image61")
    assert(attached[1] == icon.absx and attached[2] == icon.absy and attached[3] == 5)
    Event.Teleport("Image61", 95, 125)
    assert(icon.absx == 95 and icon.absy == 125 and icon.absz == 5)
    Screen.SupprImg(61)
    holder.Remove()
    gate.z = 5
    Event.Teleport("Gate", 95, 125)
    assert(gate.absx == 95 and gate.absy == 125 and gate.absz == 5)
    local pos = Event.GetPosition("Walker")
    assert(pos[1] == 60 and pos[2] == 125)
end
function EventPage0()
    assert(not pcall(Event.Rotate, "Player", 0, 0, 0, false, true))
    if GetRealGlobal("legacy") then
        assert(Event.GetPage("Gate") == 2 and Event.GetAnimHeader("Walker") == "")
        assert(Player.GetHP() == 13 and Player.GetGold() == 7)
        assert(Player.GetLevel() == 9 and Player.GetDEF() == 12 and Player.GetATK() == 26)
        assert(GetRealGlobal("PlayerMap") == "checkpoint" and GetRealGlobal("PlayerPosX") == 73)
        assert(GetRealGlobal("PlayerPosY") == 142 and GetRealGlobal("PlayerPosZ") == 0)
        assert(Audio.GetSoundDictionary("menuconfirm") == "menuconfirm")
        DEBUG("loaded page-only checkpoint")
        Event.SetPage("Checkpoint", -1)
        return
    end
    if not GetRealGlobal("checkpoint") then return end
    local pos = Event.GetPosition("Player")
    assert(Map.GetName() == "checkpoint" and pos[1] == 73 and pos[2] == 142)
    assert(Event.GetDirection("Player") == 6 and Player.GetHP() == 17)
    assert(Event.GetSprite("Player").xpivot == .375)
    assert(Player.GetGold() == 38 and Inventory.IsItemInTheInventory("Toy Knife"))
    assert(Player.GetWeapon()=="Empty Gun" and Player.GetArmor()=="Cowboy Hat")
    assert(Player.GetLevel()==5 and Player.GetDEF()==10 and Player.GetArmorDEF()==12)
    assert(Inventory.GetItemCount()==5 and Inventory.GetItemID("Starfait")==2)
    assert(Inventory.GetItemID("Stick")==4 and Inventory.GetItemID("Bandage")==5)
    assert(GetRealGlobal("PlayerMap")=="checkpoint" and GetRealGlobal("PlayerPosX")==73)
    assert(GetRealGlobal("PlayerPosY")==142 and GetRealGlobal("PlayerPosZ")==3)
    assert(Audio.GetSoundDictionary("menuconfirm")=="blink" and Audio.afterSave=="afterSave")
    assert(GetRealGlobal("checkpoint") == true)
    checkEvents()
    -- Page zero can reposition the player before the first input after loading.
    Event.IgnoreCollision("Gate",false)
    Event.Teleport("Player",78,115)
    Event.SetPage("Checkpoint",2)
end

function EventPage2()
    Event.MoveToPoint("Player",86,115)
    assert(Event.GetPosition("Player")[1]==78, "load granted collision immunity at a new location")
    boxMenu({"Right","Confirm","Confirm","Confirm","Cancel"})
    assert(Inventory.GetItemCount()==8 and Inventory.GetItemID("Bisicle")==7)
    Inventory.RemoveItem(2)
    Inventory.RemoveItem(2)
    assert(Inventory.GetItemID("Starfait")==4)
    Inventory.RemoveItem(4)
    assert(Inventory.GetItemID("Starfait")==5)
    if GetGlobal("awaitRespawn") then
        DEBUG("restored saved checkpoint")
    else
        DEBUG("restored events in a fresh process")
        SetAlMightyGlobal("UTPRmaster.Internal.OverworldSave.1", [[UTPR1
"checkpoint" 73 142 6 ""
9 800 7 13 52 "Test" "Stick" "Bandage"
0
0
page "checkpoint" "Gate" 2
global "legacy" b 1
end
]])
    end
    Event.SetPage("Checkpoint", -1)
end

function EventPage1()
    if not GetGlobal("returning") then
        Event.SetAnimHeader("Walker", "Fallen")
        Event.Teleport("Walker", 28, 32)
        Event.IgnoreCollision("Gate", true)
        Event.SetPage("Gate", 2)
        local gate = Event.GetSprite("Gate")
        gate.Set("px")
        gate.SetAnchor(.75, .25)
        gate.SetPivot(.25, .75)
        Event.Remove("Gate")
        assert(not Event.Exists("Gate"))
        SetGlobal("returning", true)
        Player.Teleport("crossing", 200, 100, 2)
        error("old map continued after teleport")
    end
    checkEvents()
    Event.MoveToPoint("Player", 115, 142)
    assert(Event.GetPosition("Player")[1] == 115, "restored gate blocked the player")
    Event.Teleport("Player", 73, 142)
    Event.SetDirection("Player", 6)
    Player.SetGold(38)
    Player.SetEXP(120)
    Player.SetHP(17)
    Inventory.AddItem("Toy Knife")
    for _,name in ipairs({"Empty Gun","Cowboy Hat","Starfait","Starfait"}) do Inventory.AddItem(name) end
    Player.SetWeapon("Empty Gun")
    Player.SetArmor("Cowboy Hat")
    for _,name in ipairs({"Starfait","Bisicle","Starfait"}) do assert(Inventory.AddItem(name)) end
    boxMenu({"Down","Down","Down","Down","Down","Confirm","Confirm","Confirm","Cancel"})
    assert(Inventory.GetItemCount()==5)
    Audio.menuconfirm="blink"
    SetRealGlobal("checkpoint", true)
    Event.GetSprite("Player").SetPivot(.375, .125)
    Event.GetSprite("Player").absz=3
    General.Save(true)
    assert(GetRealGlobal("PlayerPosX")==73 and GetRealGlobal("PlayerPosZ")==3)
    Audio.menuconfirm="different"
    Audio.afterSave="discard"
    Event.GetSprite("Player").SetPivot(.5, 0)
    Event.GetSprite("Gate").SetPivot(0, 0)
    Event.IgnoreCollision("Gate", false)
    Event.SetAnimHeader("Walker", "")
    SetGlobal("awaitRespawn", true)
    Event.Teleport("Player", 95, 235)
    Player.SetGold(999)
    Inventory.RemoveItem(1)
    SetRealGlobal("checkpoint", false)
    local skipFrame = Time.frameCount + 300
    runtime.Input = setmetatable({}, {__index = function(_, key)
        return key == "Menu" and Time.frameCount == skipFrame and 1 or 0
    end})
    General.GameOver({"[instant]First", "[instant]Second"}, "mus_gameover")
    error("The event that ended the game resumed")
end
