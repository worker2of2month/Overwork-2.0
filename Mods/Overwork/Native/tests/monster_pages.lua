enemies = {"Asgore", "Asgore"}
enemypositions = {{-100, 0}, {120, 0}}
local phase, prefixes, recurring, random = 1, 0, 0, 0
local caption
local create = CreateText
function CreateText(text, pos, width, ...)
    local object = create(text, pos, width, ...)
    if width == 536 then caption = object end
    return object
end

function EncounterStarting()
    encountertext = "[instant]" .. string.rep("A ", 40)
    enemies[1].dialogueprefix = "[func:Page]"
    enemies[1].Page = function()
        prefixes = prefixes + 1
        enemies[1].dialogueprefix = "[func:Unexpected]"
        enemies[1].Call("SetBubbleOffset", {-50, 32})
    end
    enemies[1].Unexpected = function() error("prefix changed inside the existing queue") end
    enemies[2].Seen = function() recurring = recurring + 1 end
    enemies[1].Random = function() random = random + 1 end
end

function Update()
    if GetCurrentState() == "ACTIONSELECT" then
        if not autolinebreak then
            assert(caption.GetTextWidth() > 536)
            autolinebreak = true
            encountertext = encountertext .. "A"
        else
            assert(caption.GetTextWidth() <= 536 and caption.GetTextHeight() > 30)
            enemies[1].currentdialogue = {"[nextthisnow]", "[finished]"}
            enemies[2].currentdialogue = "[func:Seen][finished]"
            State("ENEMYDIALOGUE")
        end
    end
end

function EnemyDialogueEnding()
    if phase == 1 then
        assert(prefixes == 2 and recurring == 1)
        assert(enemies[1].currentdialogue == nil and type(enemies[2].currentdialogue) == "string")
        enemies[1].dialogueprefix = ""
        enemies[1].randomdialogue = {"[func:Random][finished]"}
    elseif phase == 2 then
        assert(random == 1 and recurring == 2)
        enemies[1].randomdialogue = nil
    else
        assert(random == 1 and recurring == 2)
    end
end

function EnteringState(next)
    if next ~= "DEFENDING" then return end
    if phase == 3 then
        print("monster page prefixes, repeating dialogue and encounter line breaks verified")
        State("DONE")
    else
        phase = phase + 1
        State("ENEMYDIALOGUE")
    end
end
