local stock = {"Torn Notebook", "Burnt Pan", "Cloudy Glasses", "Stained Apron", "Snowman Piece", "Legendary Hero"}
local stockKey = "Overwork.CastleChest.Stocked"

function EventPage0()
    if Event.GetPage("CastleChest") == 1 then
        SetRealGlobal(stockKey, nil)
        Event.SetPage("CastleChest", 2)
    end
end

function EventPage2()
    local ru = GetLanguage() == "ru"
    General.SetChoice(ru and {"Открыть", "Уйти"} or {"Open", "Leave"},
                      ru and "Открыть походный сундук?" or "Open the supply chest?")
    if lastChoice ~= 0 then return end

    local stocked = GetRealGlobal(stockKey)
    local firstVisit = stocked == nil
    stocked = stocked or 0
    for i = stocked + 1, #stock do
        if not Inventory.AddItemToBox(stock[i]) then break end
        stocked = i
    end
    SetRealGlobal(stockKey, stocked)

    if firstVisit then
        General.SetDialog(ru and {
            "Рюкзак полон? Выбери вещь слева и нажми Z. Чтобы взять вещь из сундука, перейди вправо.",
            "Чтобы надеть снаряжение, закрой сундук кнопкой X. Выбери ВЕЩИ, а затем ИСП."
        } or {
            "Bag full? Choose an item on the left and press Z. Move right to take something from the chest.",
            "To equip gear, close the chest with X. Open ITEM and choose USE."
        }, true)
    end
    if stocked < #stock then
        General.SetDialog(ru and {"В сундуке тесно. Освободи место и открой его снова, чтобы достать остальные припасы."}
                            or {"The chest is packed. Make room and open it again to reach the rest of the supplies."}, true)
    end
    Inventory.SpawnBoxMenu()
end
