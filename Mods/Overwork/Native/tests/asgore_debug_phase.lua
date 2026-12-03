local attempts = GetAlMightyGlobal("Overwork.Asgore.Attempts")
dofile(UTPRModRoot.."/Lua/Encounters/Encounter Asgore.lua")
local update = Update
local checked = false
function Update()
    update()
    if not checked then
        checked = true
        assert(debugBattle and #possible_attacks > 1)
        assert(GetAlMightyGlobal("Overwork.Asgore.Attempts") == attempts)
        assert(UI.hatebtn and Player.hp == 99 and Player.maxhp == 99)
        if practicePhase == "1.5" then
            assert(enemies[1].exhausted and enemies[1].landedHits == 20)
            assert(GetCurrentState()=="DEFENDING" and Wave[1].scriptname=="ASGORE_phase1_drag")
        else
            assert(GetCurrentState()=="ACTIONSELECT")
            if practicePhase == "2" then
                assert(#enemies==2 and enemies[1].phaseTwoActive and UI.actbtn.alpha==0)
                assert(phaseTwoHits==0 and phaseTwoRound==1 and phaseTwoPattern=="roots")
            else
                assert(practicePhase=="1" and enemies[1].landedHits==0 and not enemies[1].exhausted)
            end
            State("ENEMYDIALOGUE")
        end
    end
    if GetCurrentState() ~= "DEFENDING" then
        rawset(Input,"Confirm",Time.frameCount%2)
        return
    end
    local wave=assert(Wave[1])
    if practicePhase=="2" then assert(wave.scriptname=="ASGORE_phase2_sixroots") end
    if practicePhase~="1" then
        local p=wave.CreateProjectile("px",0,0)
        p.SetVar("type","stream")
        p.SetVar("danger","trident")
        wave.OnHit(p)
        p.Remove()
    end
    Player.Hurt(7,0,true,false)
    if Player.debugInvincible then
        Player.hp=1
        Player.ForceHP(0)
        Player.SetMaxHPShift(-10,1,false,false,false)
        assert(Player.hp==99 and Player.maxhp==99 and not Player.isHurting)
        assert(AsgoreMagicCharge()==0, "blocked damage triggered hit effects")
    else
        assert(practicePhase=="1.5" and Player.hp<99 and Player.maxhp<99 and AsgoreMagicCharge()==2)
    end
    print("verified debug phase",practicePhase,Player.debugInvincible)
    State("DONE")
end
