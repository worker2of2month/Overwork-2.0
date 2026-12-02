enemies = {}
revive = false
deathtext = {"[w:12]Return to battle."}
local deaths = 0
local lethalFrame, textFrame
local lastPageFrame
function OnTextAdvance(text,finished)
    if lethalFrame and Time.frameCount-lethalFrame>100 then
        if finished then
            lastPageFrame=Time.frameCount
            assert(lastPageFrame-textFrame>=36, "Cancel skipped the revival message")
            return
        end
        textFrame=Time.frameCount
        assert(Misc.cameraX==0 and Misc.cameraY==0, "battle camera offset survived into the death screen")
        assert(text.x==160 and text.y==332 and text.textMaxWidth==320)
        assert(Player.sprite.alpha == 1)
        assert(Player.hp==Player.maxhp and Player.maxhp==20)
        Player.hp=13
        assert(textFrame-lethalFrame>=359 and textFrame-lethalFrame<=363, "revival text appeared at the wrong time")
    end
end

function EncounterStarting()
    autolinebreak = false
    Input = setmetatable({}, {__index = function(_, key)
        return (key=="Cancel" or key=="Confirm" and Time.frameCount%20==0) and 1 or 0
    end})
    Player.hp = 7
    Player.Hurt(8, 0.5, true, false)
    assert(deaths == 1 and Player.hp == 9, "BeforeDeath must run during Hurt")
    assert(Player.isHurting)
    Misc.MoveCameraTo(83,-41)
    Player.sprite.alpha = .5
    Player.SetMaxHPShift(-99, 0, false, false, false)
    assert(deaths == 2 and Player.hp == Player.maxhp and Player.maxhp == 20)
    assert(autolinebreak and Misc.cameraX == 0 and Misc.cameraY == 0)
    -- The script can request revival until the heart breaks.
    revive = true
    assert(not Player.isHurting)
end

function BeforeDeath()
    deaths = deaths + 1
    if deaths == 1 then
        assert(Player.hp == 7 and Player.isHurting)
        Player.ForceHP(0)
        assert(deaths == 1 and Player.hp == 7)
        Player.Heal(2)
    else
        lethalFrame=Time.frameCount
        assert(deaths == 2 and Player.hp == 9 and Player.maxhp == 20)
    end
end

function EnteringState(next)
    if next == "ACTIONSELECT" and deaths == 2 then
        assert(autolinebreak == false)
        assert(Player.hp == 13 and Player.maxhp == 20, "revival overwrote HP set by the death text")
        assert(lastPageFrame and Time.frameCount-lastPageFrame>=179 and Time.frameCount-lastPageFrame<=182)
        DEBUG("revived player in the same encounter")
        State("DONE")
    end
end
