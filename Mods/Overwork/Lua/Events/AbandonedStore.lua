local red = "[color:ff0000]"
local shelves = {
    BunShelf = {
        item = "Cinnamon Bunny", units = 2, spare = "SpareBun",
        question = {"Я украду булочку-зайчика?", "Do I steal the Cinnamon Bunny?"},
        taken = {"Я прячу булочку в рюкзак. На пальцах корица.", "I tuck the bun into my bag. My fingers smell of cinnamon."}
    },
    TeaShelf = {
        item = "Sea Tea", units = 2, spare = "SpareTea",
        question = {"Я украду морской чай?", "Do I steal the Sea Tea?"},
        taken = {"Я прячу бутылку в рюкзак. Внутри тихо плещется чай.", "I slip the bottle into my bag. The tea sloshes inside."}
    },
    -- This shelf name also keys its remaining stock in earlier saves.
    ApronShelf = {
        item = "Cave Cheese", units = 1,
        question = {"Я украду пещерный сыр?", "Do I steal the Cave Cheese?"},
        taken = {"Я прячу ломтик сыра в рюкзак. Сквозь бумагу проступило масляное пятно.", "I tuck the wedge of cheese into my bag. The grease has soaked through the paper."}
    }
}

local function stockKey(name)
    return "Overwork.AbandonedStore." .. name
end

local function stock(name)
    return GetRealGlobal(stockKey(name)) or shelves[name].units
end

local function showStock(name, left)
    Event.GetSprite(name).alpha = left > 0 and 1 or 0
    local spare = shelves[name].spare
    if spare then Event.GetSprite(spare).alpha = left > 1 and 1 or 0 end
end

function EventPage0()
    local name = Event.GetName()
    showStock(name, stock(name))
end

function EventPage1()
    local name = Event.GetName()
    local product = shelves[name]
    local left = stock(name)
    local ru = GetLanguage() == "ru"
    local language = ru and 1 or 2

    if left == 0 then
        General.SetDialog({red .. (ru and "Я провожу рукой по пустой полке." or "I run my hand along the empty shelf.")}, true)
        return
    end
    General.SetChoice({red .. (ru and "Заберу" or "I'll take it"), red .. (ru and "Оставлю" or "I'll leave it")},
                      red .. product.question[language])
    if lastChoice ~= 0 then return end

    if not Inventory.AddItem(product.item) then
        Audio.PlaySound("ShopFail", 0.3)
        General.SetDialog({red .. (ru and "Мой рюкзак полон. Оставлю это здесь." or "My bag is full. I'll leave this here.")}, true)
        return
    end
    SetRealGlobal(stockKey(name), left - 1)
    showStock(name, left - 1)
    Audio.PlaySound("ShopSuccess", 0.4)
    General.SetDialog({red .. product.taken[language]}, true)
end
