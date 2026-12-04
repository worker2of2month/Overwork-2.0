local stock = {"Cloudy Glasses", "Cave Cheese", "Snowman Piece", "Legendary Hero", "Nice Cream"}
local stockKey = "Overwork.CastleChest.StockedV2"
local oldStockKey = "Overwork.CastleChest.Stocked"

function EventPage0()
    if Event.GetPage("CastleChest") == 1 then
        SetRealGlobal(stockKey, nil)
        SetRealGlobal(oldStockKey, nil)
        Event.SetPage("CastleChest", 2)
    end
end

function EventPage2()
    local ru = GetLanguage() == "ru"
    General.SetChoice(ru and {"Открыть", "Уйти"} or {"Open", "Leave"},
                      ru and "Открыть походный сундук?" or "Open the supply chest?")
    if lastChoice ~= 0 then return end

    local stocked = GetRealGlobal(stockKey)
    local oldStocked = GetRealGlobal(oldStockKey)
    if stocked == nil and oldStocked ~= nil then
        -- The old stock list began with two weapons, followed by the same four supplies.
        if oldStocked >= 1 then Inventory.RemoveItemFromBox("Torn Notebook") end
        if oldStocked >= 2 then Inventory.RemoveItemFromBox("Burnt Pan") end
        stocked = math.max(0, oldStocked - 2)
        SetRealGlobal(oldStockKey, nil)
    end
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
