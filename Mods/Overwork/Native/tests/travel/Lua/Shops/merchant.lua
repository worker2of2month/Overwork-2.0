returnscene, returnpos, returndir = "test2", {347, 769}, 2
maintalk, buytalk, exittalk = "Welcome.", "Buy?", {}
buylist = {{"Starfait", "Testing Dog", "Empty Gun", "Cowboy Hat"}, {}, {-1, 50, 100, 100}}

function Start()
    assert(Player.GetLevel() == 5 and Player.GetDEF() == 10 and Player.GetATK() == 18)
    assert(Audio.storecue=="menuconfirm")
    Audio.storecue="menumove"
    local duration = Time.frameCount - GetRealGlobal("shop_entry_frame")
    local expected = GetRealGlobal("shop_instant") and 0 or 20
    assert(math.abs(duration - expected) <= 1, "shop entry fade")
end

local inputs = {"Cancel", "Confirm", "Confirm", "Up", "Confirm"}
for i = 2, 4 do
    for _, key in ipairs({"Down", "Confirm", "Up", "Confirm"}) do table.insert(inputs, key) end
end
for _, key in ipairs({"Cancel", "Up", "Confirm"}) do table.insert(inputs, key) end
local tick = 0
function Update()
    tick = tick + 1
    Input = {}
    local key = inputs[tick - 25]
    if key then Input[key] = 1 end
end

function EnterExit()
    assert(Player.GetGold() == 40 and Inventory.GetItemCount() == 4, "all four purchases must reach the bag")
    SetRealGlobal("shop_exit_frame", Time.frameCount)
end
