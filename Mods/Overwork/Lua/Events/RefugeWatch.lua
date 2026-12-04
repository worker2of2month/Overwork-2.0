local defeated = "Overwork.CastleWatch.Defeated"
local aftermathSeen = "Overwork.CastleWatch.AftermathSeen"
local post = "RefugeWatch"
local fromEast, arrivalX, awaitingResult, cleared

local function showAftermath()
    for _, guard in ipairs({"WatchShield", "WatchSpear"}) do
        if Event.Exists(guard) then Event.SetPage(guard, -1) end
    end
    Event.GetSprite("WatchRemains").alpha = 1
    cleared = true
    if not GetRealGlobal(aftermathSeen) then Event.SetPage(post, 3) end
end

function EventPage0()
    arrivalX = Event.GetPosition("Player")[1]
    fromEast = arrivalX >= 550
    Event.SetPage(post, 1)
    if GetRealGlobal(defeated) then
        showAftermath()
    else
        Event.SetAnimHeader("WatchShield", "Stand")
        Event.SetAnimHeader("WatchSpear", "Stand")
        Event.GetSprite("WatchRemains").alpha = 0
    end
end

function EventPage1()
    if cleared then return end
    if GetRealGlobal(defeated) then
        showAftermath()
        return
    end
    if awaitingResult then
        -- An encounter that ended without defeating both guards leaves the passage guarded.
        arrivalX = fromEast and 603 or 488
        Event.Teleport("Player", arrivalX, 188)
        Event.Teleport("WatchShield", 550, 159)
        Event.Teleport("WatchSpear", 593, 210)
        Event.SetAnimHeader("WatchShield", "Stand")
        Event.SetAnimHeader("WatchSpear", "Stand")
        Event.GetSprite("WatchShield").xscale = 1
        Event.GetSprite("WatchSpear").xscale = 1
        awaitingResult = false
    end
    local p = Event.GetPosition("Player")
    local x, y = p[1], p[2]
    if (not fromEast and x >= 502 and (y >= 161 or x >= 535)) or
       (fromEast and x <= 588 and (x < arrivalX or Input.Left > 0)) then
        Event.SetPage(post, 2)
    end
end

function EventPage2()
    Event.SetDirection("Player", fromEast and 4 or 6)
    if fromEast then
        Event.MoveToPoint("Player", 603, 188, false, true)
        Event.SetDirection("Player", 4)
    end
    local facing = fromEast and -1 or 1
    Event.GetSprite("WatchShield").xscale = facing
    Event.SetAnimHeader("WatchShield", "Look")
    General.Wait(9)
    Event.SetAnimHeader("WatchShield", "Advance")
    Event.MoveToPoint("WatchShield", fromEast and 556 or 544, 163, false, true)
    General.Wait(5)
    Event.SetAnimHeader("WatchShield", "Lift")
    General.Wait(7)
    Event.SetAnimHeader("WatchShield", "Brace")
    General.Wait(3)
    local ru = GetLanguage() == "ru"
    local dialogAtTop = Event.GetPosition("Player")[2] < 160
    General.SetDialog({ru and "Внизу ещё одна семья. Держим проход, пока они не выйдут."
        or "There's one family still down there. Hold the passage until they're clear."}, true, nil, dialogAtTop)
    Event.GetSprite("WatchSpear").xscale = facing
    Event.SetAnimHeader("WatchSpear", "Look")
    General.Wait(8)
    Event.SetAnimHeader("WatchSpear", "Advance")
    Event.MoveToPoint("WatchSpear", fromEast and 597 or 585, 207, false, true)
    General.Wait(5)
    Event.SetAnimHeader("WatchSpear", "Lift")
    General.Wait(6)
    Event.SetAnimHeader("WatchSpear", "Level")
    General.Wait(7)
    Event.SetAnimHeader("WatchSpear", "Brace")
    General.Wait(3)
    General.SetDialog({ru and "Я слышу их шаги. Ещё немного."
        or "I can hear their footsteps. Just a little longer."}, true, nil, dialogAtTop)
    awaitingResult = true
    Event.SetPage(post, 1)
    General.SetBattle("Castle Watch", "normal")
end

function EventPage3()
    local thought = GetLanguage() == "ru" and "Я переступаю через щит. Мне всё ещё мало."
        or "I step over the shield. I still want more."
    General.SetDialog({"[color:ff0000]" .. thought}, true)
    SetRealGlobal(aftermathSeen, true)
    Event.SetPage(post, 1)
end
