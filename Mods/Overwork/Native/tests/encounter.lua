enemies = {"Asgore"}
enemypositions = {{0, 0}}
arenasize = {120, 90}
nextwaves = {"test_projectiles", "test_projectiles"}
wavetimer = 1
local phases = {}
local frames = 0
local aimFrames, pressedAt
local input = Input
local caption, printedAt, changedAt
local dialogOrigin, sawWaveDialog
local nativeCreateText=CreateText
function CreateText(text,pos,width,layer)
    local object=nativeCreateText(text,pos,width,layer)
    if pos[1]==48 and pos[2]==224 and width==536 then caption=object end
    return object
end
encountertext="[font:monster][color:00ff00]A[w:3]Б[func:captionPrinted]"
function captionPrinted() printedAt=frames end
function EncounterStarting()
    local loads=0
    package.preload.test_owner=function()
        loads=loads+1
        package.loaded.test_owner={count=loads}
    end
    assert(require("test_owner")==package.loaded.test_owner and require("test_owner").count==1 and loads==1)
    assert(enemies[1].GetVar("package").loaded.test_owner==nil)
    assert(enemies[1].scriptname == "Asgore")
    assert(enemies[1].GetVar("name") == "Asgore")
    enemies[1].SetVar("test_value", {})
    assert(enemies[1].test_value == enemies[1].GetVar("test_value"))
    enemies[1].SetVar("sum", function(a, b) return a + b end)
    assert(enemies[1].Call("sum", {2, 5}) == 7)
    local summoned = CreateEnemy("Asgore", 16, 7)
    assert(summoned.scriptname=="Asgore" and #enemies==1)
    assert(summoned.monstersprite.absx==336 and summoned.monstersprite.absy==238)
    summoned.comments={"Summoned monster"}
    enemies[1].Call("SetActive",false)
    assert(RandomEncounterText()=="Summoned monster")
    summoned.Call("BindToArena",{true,false})
    Arena.Move(4,9,false,true)
    assert(summoned.monstersprite.absx==340 and summoned.monstersprite.absy==247)
    summoned.Call("BindToArena",{false,true})
    Arena.Move(-4,-9,false,true)
    assert(summoned.monstersprite.absx==340 and summoned.monstersprite.absy==247)
    summoned.Call("BindToArena",{true,false})
    summoned.monstersprite.layer="BelowArena"
    Arena.Move(4,9,false,true)
    local moved = summoned.monstersprite
    assert(moved.layer=="BelowArena" and moved.absx==340 and moved.absy==247,
           ("%s at %g, %g after changing layer"):format(moved.layer,moved.absx,moved.absy))
    Arena.Move(-4,-9,false,true)
    summoned.Call("BindToArena",{false,true})
    summoned.Call("SetSliceAnimOffset",{8,12})
    summoned.Call("SetBubbleOffset",{-4,5})
    summoned.Call("SetDamageUIOffset",{0,20})
    summoned.Call("Remove")
    assert(not pcall(function() return summoned.hp end))
    assert(RandomEncounterText()=="")
    enemies[1].Call("SetActive",true)
    Player.SetAttackAnim({"px","empty"},1/60)
    Player.ForceAttack(1, 3)
    assert(enemies[1].hp==1000)
    assert(hp == nil)
    State("NONE")
end
function EnemyDialogueStarting()
    phases[#phases + 1] = "dialogue"
end
function EnemyDialogueEnding()
    phases[#phases + 1] = "defense"
end
function Update()
    frames = frames + 1
    assert(frames < 178, "battle did not finish")
    if GetCurrentState()=="ATTACKING" then
        aimFrames=aimFrames+1
        Input.Confirm=aimFrames==36 and 1 or 0
    end
    if GetCurrentState()=="NONE" and enemies[1].hp==997 then
        assert(enemies[1].landedHits==1 and #enemies[1].currentdialogue>=1)
        enemies[1].currentdialogue=nil
        Player.ResetAttackAnim()
        State("ACTIONSELECT")
    elseif GetCurrentState()=="ACTIONSELECT" and caption then
        if not printedAt then assert(not caption.lineComplete)
        elseif not changedAt then
            assert(printedAt>10 and caption.lineComplete and #caption.GetLetters()==4)
            changedAt=frames
            encountertext="[instant][font:uidialog][color:ff0000]Я\nБ"
        else
            assert(frames>changedAt and caption.lineComplete and #caption.GetLetters()==6)
            assert(caption.GetTextHeight()>25)
            dialogOrigin="encounter"
            BattleDialog("[instant]From encounter Update")
        end
    end
    if GetCurrentState() == "DEFENDING" then
        assert(not caption.isactive)
        assert(Arena.width == 120 and Arena.height == 90)
        assert(Wave[1].bullets ~= Wave[2].bullets and bullets == nil)
        if Wave[1].spawntimer > 30 then
            assert(#Wave[1].bullets == 1 and #Wave[2].bullets == 1)
            saved = Wave[1].bullets[1]
            Wave[2].bullets[1].isPersistent = true
            kept = Wave[2].bullets[1]
        end
        if Wave[1].spawntimer==50 then
            local wave=Wave[1]
            wave.Update=function()
                dialogOrigin="wave"
                wave.Call("BattleDialog","[instant]From the wave")
            end
        end
    elseif GetCurrentState()=="DIALOGRESULT" and sawWaveDialog then
        State("ATTACKING")
    end
end
function DefenseEnding()
    assert(not saved.isactive and kept.isactive)
    assert(phases[1] == "dialogue" and phases[2] == "defense")
    kept.Remove()
    aimFrames=0
    Input={Confirm=0}
    Player.SetAttackAnim({"px","empty"},1/60)
    enemies[1].SetVar("BeforeDamageCalculation",function()
        assert(aimFrames==36 and Player.lasthitmultiplier==2.2)
        pressedAt=frames
        enemies[1].Call("SetDamage",7)
    end)
    enemies[1].SetVar("BeforeDamageValues",function(damage)
        assert(damage==7 and frames==pressedAt+2 and enemies[1].hp==997)
    end)
    enemies[1].SetVar("HandleAttack",function(damage)
        assert(damage==7 and enemies[1].hp==990)
        Input=input
        enemies[1].Call("Kill",false)
        assert(Player.lv==2 and Player.maxhp==24)
    end)
end
function EnteringState(next)
    if next=="DIALOGRESULT" then
        if dialogOrigin=="encounter" then
            Input={Confirm=1}
        elseif dialogOrigin=="wave" then
            sawWaveDialog=true
        else
            assert(sawWaveDialog and not enemies[1].isactive and Player.lv==2)
            State("DONE")
        end
        dialogOrigin=nil
    elseif next=="ENEMYDIALOGUE" then
        Input=input
    end
end

