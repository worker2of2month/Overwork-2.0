-- Select and consume Instant Noodles through both menus, advancing the actual
-- dialogue clock. Slot seven exercises both axes and the second battle page.
local world = Event ~= nil
local function hp() return world and Player.GetHP() or Player.hp end
local paused, resumed = false, false
local pause, unpause = Audio.Pause, Audio.Unpause
function Audio.Pause()
    assert(not paused and hp() == 2)
    paused = true
    pause()
end
function Audio.Unpause()
    assert(paused and not resumed and hp() == 2)
    resumed = true
    unpause()
end

if world then
    local lastPage = -1
    function OnTextAdvance(t, final)
        if final then
            assert(lastPage == 15 and resumed and hp() == 17)
            assert(Inventory.GetItemCount() == 0)
            print("overworld menu completed delayed recovery")
        else
            assert(t.lineCount() == 16 and t.currentLine == lastPage + 1)
            lastPage = t.currentLine
        end
    end
    function EventPage0() end
    function EventPage1()
        Inventory.AddItem("Instant Noodles")
        Player.SetHP(2)
        local start = Time.frameCount
        Input = setmetatable({}, {__index = function(_, button)
            local f = Time.frameCount - start
            if f == 1 and button == "Menu" then return 1 end
            return f >= 2 and button == "Confirm" and f % 2 == 0 and 1 or 0
        end})
        Event.SetPage(Event.GetName(), -1)
        Event.Stop()
    end
else
    enemies = {"Asgore"}
    enemypositions = {{0, 0}}
    local russian = GetLanguage() == "ru"
    local caption
    local makeText = CreateText
    function CreateText(text, pos, width, layer)
        local object = makeText(text, pos, width, layer)
        if pos[1] == 48 and pos[2] == 224 and width == 536 then caption = object end
        return object
    end
    local showDialog = BattleDialog
    function BattleDialog(pages)
        assert(pages[1] == (russian and "Ты достаёшь лапшу из пачки." or
            "You remove the Instant\rNoodles from their\rpackaging."))
        return showDialog(pages)
    end
    function EncounterStarting()
        Input = setmetatable({}, {__index = Input})
        assert(not pcall(State, "ITEMMENU"))
        SetAction("ITEM")
        Inventory.AddCustomItems({"Зелёный чай"}, {3})
        Inventory.SetInventory({"Зелёный чай", "Stick", "Stick", "Stick", "Stick", "Stick", "Instant Noodles", "Bandage"})
        Inventory.AddCustomItems({"Зелёный чай"}, {0})
        Inventory.SetItem(2,"Зелёный чай")
        assert(Inventory.GetType(1)==3 and Inventory.GetType(2)==0, "old and new copies have different types")
        Player.hp = 2
    end
    local buttons = {"Confirm", "Confirm", "Down", "Right", "Right", "Confirm"}
    local usedSpecial = false
    function HandleItem(name, slot)
        if slot==1 then
            assert(name=="ЗЕЛЁНЫЙ ЧАЙ" and Inventory.GetItem(slot)=="Зелёный чай")
            usedSpecial=true
            return
        end
        assert(name == "INSTANT NOODLES" and slot == 7)
        local page = russian and "  * Палка\t* Палка\n  * Лапша\t* Бинт\n\tСТР. 2" or
            "  * Stick\t* Stick\n  * InstaNood\t* Bandage\n\tPAGE 2"
        local expectedCaption = makeText("[instant][font:uidialog]" .. page, {caption.x,caption.y}, 536)
        assert(#caption.GetLetters() == #expectedCaption.GetLetters() and
            caption.GetTextWidth() == expectedCaption.GetTextWidth(), "incorrect second item page")
        expectedCaption.Remove()
        Inventory.NoDelete = true
        assert(Player.absx == 65 and Player.absy == 160)
    end
    local frame = 0
    function Update()
        frame = frame + 1
        if frame < 7 then
            Input.Confirm, Input.Down, Input.Right = 0, 0, 0
            if frame==3 then
                assert(usedSpecial and GetCurrentState()=="ITEMMENU" and Inventory.ItemCount==8)
            end
            if buttons[frame] then Input[buttons[frame]] = 1 end
        else
            if not resumed then assert(hp() == 2) end
            Input.Confirm = frame % 2
        end
    end
    function EnemyDialogueStarting()
        assert(resumed and hp() == 6 and Inventory.ItemCount == 7 and Inventory.GetItem(7) == "Bandage")
        assert(NewAudio.GetAudioName("CollisionSoundChannel1") == "sound:healsound")
        print("battle menu completed delayed recovery", GetLanguage())
        State("DONE")
    end
end
