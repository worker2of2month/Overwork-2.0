enemies = {"Asgore"}
enemypositions = {{0, 0}}
local alternate = GetAlMightyGlobal("CrateYourFrisk") == true
local phase, aimed, speech = "aim", 0, 0
local hit, heardMeow, heardTem = false, false, false
local sound, battleDialog = Audio.PlaySound, BattleDialog

function Audio.PlaySound(name, ...)
    if name:match("^meow[1-8]$") then heardMeow = true end
    return sound(name, ...)
end

function BattleDialog(pages)
    if phase == "item" then
        local plain, voices = pages[1]:gsub("%[voice:tem[1-6]%]", "")
        assert(plain == "TEM WANT FLAKES!!!1!1" and voices == #plain-1)
    elseif phase == "mercy" then
        speech = speech + 1
        if speech == 15 then
            assert(#pages == 8 and pages[1]:find("BAD SPELING", 1, true))
        else
            assert(#pages == 1)
            if speech == 1 then assert(pages[1]:find("You know...", 1, true)) end
            if speech >= 16 then assert(pages[1]:find("dev is long gone", 1, true)) end
        end
    end
    return battleDialog(pages)
end

function EncounterStarting()
    Input = {Confirm=0}
    UI.Reset()
    assert(UI.hplabel.spritename == (alternate and "UI/spr_phname_0" or "UI/spr_hpname_0"))
    local stems = alternate and {"gifht","cat","tem","mecry"} or {"fight","act","item","mercy"}
    for i, name in ipairs({"fight","act","item","mercy"}) do
        assert(UI[name.."btn"].spritename:find("UI/Buttons/"..stems[i].."bt_", 1, true) == 1)
    end
    Player.SetAttackAnim({"px"}, 1/60)
    enemies[1].def = 0
    enemies[1].HandleAttack = function(d)
        assert(Player.lasthitmultiplier == 2.2)
        assert(alternate and d < 0 or not alternate and d > 0)
        assert(enemies[1].hp == 1000-d)
        hit, phase = true, "act"
        State("ACTIONSELECT")
    end
    State("ATTACKING")
end

function Update()
    if phase=="item" and not heardTem then
        local i=1
        while NewAudio.Exists("BubbleSound"..i) do
            if NewAudio.GetAudioName("BubbleSound"..i,false):match("^voices/tem[1-6]$") then heardTem=true end
            i=i+1
        end
    end
    local state = GetCurrentState()
    Input.Confirm = 0
    if state == "ATTACKING" then
        aimed = aimed + 1
        if aimed == 36 then Input.Confirm = 1 end
    elseif state == "ACTIONSELECT" then
        if phase == "act" and not heardMeow then SetAction("ACT")
        elseif not heardTem then phase = "item"; SetAction("ITEM")
        else phase = "mercy"; SetAction("MERCY") end
        Input.Confirm = 1
    elseif state == "ENEMYSELECT" then
        assert(not alternate and phase == "act" and hit and not heardMeow)
        print("restarted after MERCY with the normal battle menu")
        State("DONE")
    elseif state == "DIALOGRESULT" then
        if phase == "item" and not heardTem then return end
        assert(alternate and hit and heardMeow and heardTem)
        if speech == 17 then
            print("restarted after FIGHT with the alternate battle menu")
            State("DONE")
        else State("ACTIONSELECT") end
    end
end
