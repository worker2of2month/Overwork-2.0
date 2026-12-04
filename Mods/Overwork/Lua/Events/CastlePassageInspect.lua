local thoughts = {
    ShearedKeystone = {
        "Я поднимаю обломок. На его нижней грани остался кусочек синего потолка.",
        "I lift the stone chip. A bit of blue ceiling still clings to its underside."
    },
    WaterMark = {
        "Я прикладываю ухо к решётке. Слышно, как на дне перекатывается один камешек.",
        "I put my ear to the grate. I can hear a single pebble rolling along the bottom."
    },
    IronCover = {
        "Я заглядываю в щель. Внизу та же лестница, только ступени там уже под водой.",
        "I peer through a slot. The stairs go on below. Those steps are underwater."
    }
}

local function say(lines)
    General.SetDialog({"[color:ff0000]" .. lines[GetLanguage() == "ru" and 1 or 2]}, true)
end

function EventPage1()
    local object = Event.GetName()
    if object == "WaterMark" and GetRealGlobal("Overwork.CastleSluice.Open") then
        say({"Я смотрю через решётку. Струя несёт камешек через весь акведук.",
             "I look through the grate. The current carries the pebble the length of the aqueduct."})
    else
        say(thoughts[object])
    end
end
