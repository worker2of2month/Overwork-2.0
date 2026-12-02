maintalk, buytalk, talktalk = "Hello.", "Buy?", "Talk?"
buylist = {{"Toy Knife", "Bandage", "Starfait", "Real Knife", "Bisicle"}, {},
           {17.9, -6.8, -1.5, -2147483648, 0.9}}
talklist = {{}, {}}

local frame, purchases, soldout = 0, {}, 0
function Start() Player.SetGold(100) end
function SuccessBuy(name) purchases[#purchases+1] = name end
function FailBuy(reason)
    assert(reason == "soldout")
    soldout = soldout + 1
end

local actions = {"Confirm"}
local function buyNext()
    for _, key in ipairs({"Confirm", "Up", "Confirm", "Down"}) do
        actions[#actions+1] = key
    end
end
buyNext()
actions[#actions+1] = function()
    assert(Player.GetGold() == 83 and Inventory.GetItemID("Toy Knife") == 1)
    Inventory.SetWeapon("Toy Knife")
    assert(Player.GetWeapon() == "Toy Knife" and Inventory.GetItemID("Stick") == 1)
end
buyNext()
actions[#actions+1] = function() assert(Player.GetGold() == 89) end
buyNext()
actions[#actions+1] = function() assert(Player.GetGold() == 29) end
buyNext()
actions[#actions+1] = "Confirm"
actions[#actions+1] = function()
    assert(soldout == 1 and Player.GetGold() == 99999 and Inventory.GetItemCount() == 4)
    assert(Inventory.GetItemID("Bisicle") == -1)
    assert(table.concat(purchases, ",") == "Toy Knife,Bandage,Starfait,Real Knife")
    print("scripted prices, balance cap and purchased equipment verified")
end

function Update()
    frame = frame + 1
    Input = {}
    local action = actions[frame]
    if type(action) == "function" then action()
    elseif action then Input[action] = 1 end
end
