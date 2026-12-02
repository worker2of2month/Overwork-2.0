-- Appended to an isolated copy of the actual vendor. Its original callbacks
-- still change the stock, conversation topics, sale permission and prices.
local revisiting = GetRealGlobal("merchant_saved")
local ru = GetLanguage() == "ru"
local job, shopkeeper, sell = "Job", "Shopkeeper", "Sell?"
if ru then job, shopkeeper, sell = "Работа", "Торговец", "Продать?" end
assert(maintalk:find(ru and "Привет!" or "Hello there!", 1, true))
assert(buylist[2][1] == (ru and "Вкусно!" or "Delicious!"))
print("Merchant language " .. GetLanguage())
local visits, sales, purchases, unavailable = {}, {}, {}, {}
local subjects, sawClosedEyes, sawMusicResume = {}, false, false
local finishedJob, finishedSaleOffer = false, false
-- Mark the last page of each original reply, before SuccessTalk replaces or removes it.
local jobPages, sellPages = talklist[2][1], talklist[2][4]
jobPages[#jobPages] = "[func:ReadJobReply]" .. jobPages[#jobPages]
sellPages[#sellPages] = "[func:ReadSaleOffer]" .. sellPages[#sellPages]
function ReadJobReply() finishedJob = true end
function ReadSaleOffer() finishedSaleOffer = true end
local sawDrowsyLetters = false
local function observe(hook, report)
    local original = _G[hook]
    _G[hook] = function(...)
        if original then original(...) end
        visits[hook] = (visits[hook] or 0) + 1
        if report then report(...) end
    end
end
observe("EnterMenu")
observe("EnterTalk")
observe("SuccessTalk", function(topic)
    subjects[#subjects+1] = topic
    if topic == job then assert(talklist[1][1] == shopkeeper)
    elseif topic == sell then assert(canSell) end
end)
observe("Drowsy", function()
    assert(finishedJob and subjects[#subjects] == shopkeeper)
    assert(eyeLidTop.isactive and eyeLidBottom.isactive and maintext.isactive)
    assert(maintext.alpha == .5 and maintext.alpha32 == 127)
end)
observe("Undrowsy")
observe("Undrowsy2")
observe("SuccessSell", function(item) sales[#sales+1] = item end)
observe("SuccessBuy", function(item) purchases[#purchases+1] = item end)
observe("FailBuy", function(reason) unavailable[#unavailable+1] = reason end)
observe("OnInterrupt", function(target) assert(target == "MENU") end)
observe("EnterExit", function()
    assert(Player.GetGold() == 93)
    if revisiting then
        assert(Player.GetName() == "Mira")
        Player.SetName("Visitor")
        assert(#purchases == 0 and #unavailable == 3 and Inventory.GetItemCount() == 2)
        SetRealGlobal("merchant_revisited", true)
    else
        assert(finishedSaleOffer and visits.OnInterrupt == 1)
        assert(table.concat(subjects, ",") == table.concat({job, shopkeeper, sell}, ","))
        assert(visits.Drowsy == 1 and visits.Undrowsy == 1 and visits.Undrowsy2 == 1)
        assert(sawClosedEyes and sawMusicResume and not maintext, "merchant's eyelid and music sequence did not finish")
        assert(sales[1] == "Spider Cider" and #sales == 1 and #unavailable == 0)
        assert(table.concat(purchases, ",") == "Starfait,Testing Dog,Empty Gun,Cowboy Hat")
        assert(Inventory.GetItemCount() == 4)
        SetRealGlobal("merchant_bought", true)
    end
end)
local actions = {}
local function press(...)
    for _,key in ipairs({...}) do actions[#actions+1] = key end
end
local function finishDialogue(hook, count)
    actions[#actions+1] = function() return visits[hook] == count end
end
if revisiting then
    assert(buylist[3][1] == -1)
    for i = 2, 4 do assert(buylist[3][i] == 0) end
    press("Confirm")
    for i = 2, 4 do press("Down", "Confirm") end
else
    press("Down", "Confirm") -- The merchant initially refuses to buy.
    finishDialogue("EnterMenu", 1)
    press("Down", "Confirm", "Confirm") -- Job unlocks Shopkeeper on the next visit to TALK.
    finishDialogue("EnterTalk", 2)
    press("Confirm")
    finishDialogue("EnterTalk", 3)
    press("Up", "Up", "Confirm") -- The Sell? topic unlocks selling.
    finishDialogue("EnterTalk", 4)
    press("Cancel", "Up", "Confirm", "Confirm", "Left", "Confirm") -- Sell the cider.
    press("Up", "Confirm", "Confirm", "Left", "Confirm") -- Buy Starfait.
    for i = 2, 4 do press("Down", "Confirm", "Left", "Confirm") end
end
press("Cancel", "Up", "Confirm")
local originalUpdate, tick, index = Update, 0, 1
function Update()
    originalUpdate()
    if not sawDrowsyLetters and maintext and maintext.isactive then
        local letters=maintext.GetLetters()
        if #letters>0 then
            assert(letters[1].alpha==.5 and letters[#letters].alpha32==127)
            sawDrowsyLetters = true
        end
    end
    if maintext and eyeLidBottom.absy >= 119 and not Audio.IsPlaying then
        assert(sawDrowsyLetters)
        sawClosedEyes=true
    end
    if sawClosedEyes and visits.Undrowsy and Audio.IsPlaying then sawMusicResume = true end
    tick = tick + 1
    Input = {}
    if tick < 25 then return end
    local action = actions[index]
    if type(action) == "string" then
        Input[action] = 1
        index = index + 1
    elseif type(action) == "function" and action() then
        index = index + 1
    elseif tick % 4 == 0 then Input.Cancel = 1
    elseif tick % 4 == 2 then Input.Confirm = 1 end
end
