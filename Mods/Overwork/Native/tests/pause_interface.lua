enemies, enemypositions = {"Asgore"}, {{0,0}}
local create, reticle = CreateSprite
local cursor, aim, page, speech, starts = 0, 0, 0, 0, 0
function CreateSprite(image,...)
    local sprite = create(image,...)
    if image == "UI/Battle/spr_targetchoice_0" then reticle = sprite end
    return sprite
end
function InResult(n) page = tonumber(n) end
function EnemyDialogueStarting()
    starts = starts + 1
    enemies[1].Seen = function(n) speech = tonumber(n) end
    enemies[1].currentdialogue = {"[instant:allowcommand][func:Seen,1]One", "[instant:allowcommand][func:Seen,2]Two"}
end
function EncounterStarting()
    Inventory.SetInventory({"Bandage","Toy Knife","Stick"})
    State("ITEMMENU")
end
function Update()
    local f = Time.frameCount
    Input = {}
    if f == 1 then Input.Right = 1
    elseif f == 2 then
        cursor = Player.absx
        assert(cursor > 250 and GetCurrentState() == "ITEMMENU")
        State("PAUSE")
    elseif f <= 6 then Input.Confirm = 1
    elseif f == 7 then State("ITEMMENU")
    elseif f == 8 then
        assert(Player.absx == cursor and Inventory.ItemCount == 3)
        BattleDialog({"[instant:allowcommand][func:InResult,1]One", "[instant:allowcommand][func:InResult,2]Two"})
    elseif f == 9 then
        assert(GetCurrentState() == "DIALOGRESULT" and page == 1)
        State("PAUSE")
    elseif f <= 13 then Input.Confirm = 1
    elseif f == 14 then
        assert(page == 1)
        State("DIALOGRESULT")
    elseif f == 15 then Input.Confirm = 1
    elseif f == 16 then assert(GetCurrentState() == "DIALOGRESULT")
    elseif f == 17 then
        assert(page == 2)
        State("ENEMYDIALOGUE")
    elseif f == 18 then
        assert(speech == 1)
        State("PAUSE")
    elseif f <= 24 then Input.Confirm = 1
    elseif f == 25 then
        assert(starts == 1 and speech == 1)
        State("ENEMYDIALOGUE")
    elseif f > 25 and f < 60 then Input.Confirm = 1
    elseif f == 60 then
        assert(starts == 1 and speech == 2, "resuming recreated the monster dialogue")
        State("ATTACKING")
    elseif f == 65 then
        aim = reticle.absx
        reticle.SetAnimation({"UI/Battle/spr_targetchoice_0","UI/Battle/spr_targetchoice_1"},.05)
        State("PAUSE")
    elseif f >= 66 and f <= 73 then
        assert(reticle.absx == aim and reticle.animationpaused and reticle.currentframe == 1)
        Input.Confirm = 1
    elseif f == 74 then State("ATTACKING")
    elseif f == 75 then
        assert(reticle.isactive and not reticle.animationpaused and reticle.absx < aim)
        print("resumed item selection, both dialogues and attack timing")
        State("DONE")
    end
end
