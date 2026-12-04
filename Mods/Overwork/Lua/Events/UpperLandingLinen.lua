local key = "Overwork.UpperLanding.LinenChestOpen"

local function displayLid(open)
    Event.GetSprite("LinenChestShut").alpha = open and 0 or 1
    Event.GetSprite("LinenChestRaised").alpha = open and 1 or 0
end

function EventPage0()
    displayLid(GetRealGlobal(key))
end

function EventPage1()
    local open = not GetRealGlobal(key)
    SetRealGlobal(key, open)
    displayLid(open)
    General.PlaySound("switch", 0.18)
    local ru = GetLanguage() == "ru"
    local line
    if open then
        line = ru and "Я поднимаю крышку. В углу лежит чистая наволочка. На дне ещё виден светлый след от стопки одеял."
            or "I lift the lid. A clean pillowcase lies in the corner. A pale rectangle shows where the blankets used to be."
    else
        line = ru and "Я опускаю крышку. Мягкий край наволочки выглядывает из-под неё."
            or "I lower the lid. The soft edge of the pillowcase peeks out from underneath."
    end
    General.SetDialog({"[color:ff0000]" .. line}, true)
    if open then Inventory.SpawnBoxMenu() end
end
