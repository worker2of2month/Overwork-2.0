maintalk, buytalk = "Hello.", "Buy?"
buylist = {{"Starfait", "Empty Gun"}, {}, {10, 75}}
local events = {}
function OnInterrupt(target) table.insert(events, target) end
function Opened() table.insert(events, "opened") end
function Start()
    Player.SetGold(100)
    Inventory.AddItem("Monster Candy")
    Inventory.AddItem("Starfait")
    Interrupt({"[func:Opened][next]"}, "Buy")
end
function SuccessBuy(item) assert(item == "Empty Gun") end
function SuccessSell(item) assert(item == "Starfait") end
local keys = {
    [25]="Down", [40]="Left", [41]="Confirm", [43]="Cancel",
    [44]="Down", [45]="Confirm", [46]="Right", [65]="Left", [66]="Confirm",
}
local frame = 0
function Update()
    frame = frame + 1
    Input = {}
    if keys[frame] then Input[keys[frame]] = 1 end
    if frame == 26 then Interrupt({"[next]"}, "BuyConfirm") end
    if frame == 42 then assert(Player.GetGold() == 25 and Inventory.GetItemCount() == 3) end
    if frame == 47 then Interrupt({"[next]"}, "SellConfirm") end
    if frame == 61 then Player.SetGold(26) end
    if frame == 67 then
        assert(Player.GetGold() == 38 and Inventory.GetItemCount() == 2)
        assert(table.concat(events, ",") == "Buy,opened,BuyConfirm,SellConfirm")
        print("merchant restored both selected items")
    end
end
