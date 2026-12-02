maintalk, buytalk, talktalk = "Hello.", "Buy?", "Talk?"
buylist = {{"Starfait", "Real Knife"}, {}, {-1, 0}}
talklist = {{"Job"}, {{"[func:First][next]", "[func:Second][next]"}}}
local events = {}
local function record(name) events[#events + 1] = name end
local hint
function Start()
    Player.SetGold(1)
    hint = CreateText({"[instant]A passing thought."}, {320, 240}, 200, "Top")
    hint.SetAutoWaitTimeBetweenTexts(2)
end
function FailBuy(reason) record(reason) end
function FailSell(reason) record(reason) end
function ReturnBuy() record("declined") end
function SuccessBuy() error("unexpected purchase") end
function SuccessSell() error("unexpected sale") end
local replies = talklist[2][1]
local interrupted = false
function OnInterrupt(target)
    assert(target == "TalkInProgress")
end
function SuccessTalk(name)
    assert(name == "Job")
    if not interrupted then
        interrupted = true
        Interrupt({"[func:Aside][next]"}, "TalkInProgress")
    else
        replies[2] = "[func:Edited][next]"
    end
end
function Aside() record("aside") end
function First() record("first page") end
function Edited() record("edited page") end
local actions = {
    "Confirm", "Confirm", "Left", "Confirm", -- insufficient gold
    "Right", "Confirm",                    -- sold out
    "Left", "Confirm", "Confirm",          -- explicitly choose No
    "Confirm", "Cancel",                   -- back out with no callback
    function()
        assert(Player.GetGold() == 1 and Inventory.GetItemCount() == 0)
        Player.SetGold(100)
        for i = 1, 8 do Inventory.AddItem("Testing Dog") end
    end,
    "Confirm", "Up", "Confirm",            -- full bag
    "Cancel", "Down", "Confirm", "Confirm", -- unsellable item
    "Cancel", "Down", "Confirm",
    function() talklist = {{}, {}} end, -- the visible topic still has its own response
    "Confirm",
}
local frame = 0
function Update()
    frame = frame + 1
    Input = {}
    local action = actions[frame]
    if type(action) == "function" then action()
    elseif action then Input[action] = 1 end
    if frame == 140 then
        assert(table.concat(events, ",") == "gold,soldout,declined,full,cantsell,aside,first page,edited page",
               table.concat(events, ","))
        assert(Player.GetGold() == 100 and Inventory.GetItemCount() == 8)
        assert(not hint.isactive and hint.allLinesComplete)
        print("shop refusals and multi-page topic verified")
    end
end
