buylist = {{"Starfait", "Real Knife"}, {"A treat.", "Unavailable."}, {-1, 0}}
talklist = {{"Job"}, {"Hello."}}
maintalk, buytalk, talktalk = "Welcome.", "Buy?", "Talk?"
exittalk = {}
returnscene, returnpos, returndir = "test2", {320, 200}, 2
local tick, bought, sold, interrupted = 0, false, false, false
local leftSell = false
function EnterMenu()
    if tick == 29 then leftSell = true end
end
function Start()
    Player.SetGold(100)
    background.Set("px")
end
function SuccessBuy(name)
    assert(name == "Starfait")
    assert(Player.GetGold() == 100 and Inventory.GetItemCount() == 0)
    bought = true
end
function SuccessSell(name)
    if sold then
        assert(name == "Cowboy Hat" and Inventory.GetItemCount() == 2)
    else
        assert(name == "Starfait" and Player.GetGold() == 40)
        assert(Inventory.GetItemCount() == 1)
        sold = true
    end
end
function FailSell(reason) assert(reason == "empty") end
function OnInterrupt(target)
    assert(target == "MENU")
    interrupted = true
end
local keys = {"Confirm","Confirm","Up","Confirm","Cancel","Down","Confirm","Confirm","Up","Confirm","Cancel"}
local sellKeys = {
    [21]="Confirm", [22]="Confirm", [23]="Left",
    [24]="Confirm", -- the item on the confirmation screen disappears this frame
    [25]="Right", [26]="Confirm", [27]="Left", [28]="Confirm",
    [29]="Confirm"  -- Exit after selling the second of two items
}
function Update()
    tick = tick + 1
    Input = {}
    local k = keys[tick] or sellKeys[tick]
    if k then Input[k] = 1 end
    if tick == 11 then
        assert(bought and sold and Player.GetGold() == 52 and Inventory.GetItemCount() == 0)
        Interrupt({}, "MENU")
        assert(interrupted)
    end
    if tick == 20 then
        Inventory.AddItem("The Locket")
        Inventory.AddItem("Starfait")
    end
    if tick == 24 then
        Inventory.RemoveItem(1)
        Inventory.AddItem("Cowboy Hat")
    elseif tick == 25 then
        assert(Player.GetGold()==52 and Inventory.GetItemCount()==2, "sold an item under an outdated prompt")
    elseif tick == 30 then
        assert(leftSell and Inventory.GetItemCount()==1 and Inventory.GetItemID("Starfait")==1 and Player.GetGold()==122)
    end
end
