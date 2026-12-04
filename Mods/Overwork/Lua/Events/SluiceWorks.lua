local levelKey = "Overwork.CastleSluice.Level"
local openKey = "Overwork.CastleSluice.Open"
local function say(ru, en)
    General.SetDialog({"[color:ff0000]" .. (GetLanguage() == "ru" and ru or en)}, true)
end
local function level()
    return GetRealGlobal(openKey) and 2 or GetRealGlobal(levelKey) or 0
end
local function updateWorks()
    local height = level()
    Event.SetAnimHeader("WaterGauge", "Level" .. height)
    Event.GetSprite("GaugeStream").alpha = height > 0 and 0.72 or 0
    if GetRealGlobal(openKey) then
        if Event.Exists("SluiceBars") then Event.SetPage("SluiceBars", -1) end
        if Event.Exists("SluiceGate") then Event.SetPage("SluiceGate", -1) end
    end
    -- Map music is kept on StaticKeptAudio. The native transition releases src on exit.
    if height > 0 then
        if NewAudio.isStopped("src") then NewAudio.PlaySound("src", "castle_runnel", true, 0.20) end
        NewAudio.SetVolume("src", 0.10 + height * 0.045)
    else
        NewAudio.Stop("src")
    end
end
function EventPage0()
    updateWorks()
end
local function unlatch()
    SetRealGlobal(openKey, true)
    SetRealGlobal(levelKey, 2)
    updateWorks()
    General.PlaySound("switch", 0.45)
end
function EventPage1()
    local name = Event.GetName()
    if name == "WaterGauge" then
        say("Я вижу белую зарубку у второй риски. Ниже нарисованы поплавок и зубец колеса: на этой высоте они сходятся.",
            "I see a white notch on the second mark. A sketch below shows the float meeting a tooth of the wheel at that height.")
    elseif name == "SluiceGate" then
        if Event.GetPosition("Player")[1] > Event.GetPosition(name)[1] then
            unlatch()
            say("Я поднимаю внутреннюю защёлку. Дорожка свободна.", "I lift the inside catch. The walkway is clear.")
        else
            say("Я тяну решётку. Цепь уходит вдоль стены к большому колесу.", "I pull at the grate. Its chain runs along the wall to the big wheel.")
        end
    elseif GetRealGlobal(openKey) then
        say("Я слышу ровный шум воды. Стопор держит решётку наверху.",
            "I hear a steady wash of water. The catch holds the grate up.")
    elseif name == "FeedValve" then
        SetRealGlobal(levelKey, 3)
        updateWorks()
        General.PlaySound("switch", 0.25)
        say("Я открываю впуск. Поплавок доходит до верхней риски, и клапан захлопывается.",
            "I open the inlet. The float reaches the top mark and the valve snaps shut.")
    elseif name == "BleedLever" then
        local height = level()
        if height > 0 then
            SetRealGlobal(levelKey, height - 1)
            updateWorks()
            General.PlaySound("switch", 0.30)
            say("Я тяну спускной рычаг. Поплавок опускается на одно деление.",
                "I pull the bleed lever. The float drops by one mark.")
        else
            General.PlaySound("switch", 0.15)
            say("Я открываю спуск. Выходит только воздух. Впускной вентиль ещё закрыт.",
                "I open the drain. Only air escapes. The inlet valve is still shut.")
        end
    elseif level() == 2 then
        unlatch()
        say("Я поворачиваю колесо. Зубец подхватывает поплавок, и обе решётки поднимаются.",
            "I turn the wheel. Its tooth catches the float and both grates rise.")
    else
        General.PlaySound("switch", 0.18)
        if level() > 2 then
            say("Я кручу колесо, но поплавок задевает верх зубца. Нужно спустить немного воды.",
                "I turn the wheel. The float catches on top of the tooth. I need to let a little water out.")
        else
            say("Я кручу колесо вхолостую. Поплавок ниже белой зарубки на мерной рейке.",
                "I turn the wheel, but it spins free. The float is below the white notch on the gauge.")
        end
    end
end
-- Earlier epilogue saves retained page 2 on a wheel that had already opened the sluice.
EventPage2 = EventPage1
