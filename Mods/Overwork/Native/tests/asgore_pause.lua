dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, enter = Update, EnteringState
local wave, animation, note, bar
local age, updates, pauses, resumes = 0, 0, 0, 0
local freezeAt, width, x, waveTime, textAt, barAt

function EnteringState(next, old)
    if enter then enter(next, old) end
    if next == "PAUSE" then
        assert(old == "DEFENDING" and GetCurrentState() == old)
        pauses = pauses + 1
    elseif old == "DEFENDING" and next == old then
        resumes = resumes + 1
    end
end

function Update()
    update()
    if GetCurrentState() ~= "DEFENDING" then
        assert(Time.wave == -1)
        if resumes == 1 then
            assert(updates == freezeAt + 1 and age == 15)
            print("resumed original " .. wave.scriptname)
            State("DONE")
            return
        end
        Input = {Confirm = Time.frameCount % 8 == 0 and 1 or 0}
        return
    end
    age = age + 1
    if age == 1 then
        wave = Wave[1]
        -- This sets the next wave's duration. All three running attacks chose
        -- an unlimited timer in their own initialization.
        wavetimer = 0
        local original = wave.Update
        wave.Update = function() updates = updates + 1; original() end
        Player.hp = Player.maxhp
        bar = CreateBar(20,40,80,4)
        bar.SetLerp(0,1,60)
    elseif age == 7 then
        animation = CreateSprite("px")
        animation.SetAnimation({"px","empty"}, 0.1)
        note = CreateText("[waitall:1]Independent caption", {20,220}, 400)
        note.progressmode = "NONE"
        freezeAt, width, x = updates, Arena.currentwidth, Player.absx
        waveTime, textAt = Time.wave, note.currentReferenceCharacter
        State("PAUSE")
        assert(pauses == 1, "EnteringState missed the pause")
        Input = {Right = 2}
        barAt = bar.currentFill
    elseif age >= 8 and age <= 14 then
        assert(GetCurrentState() == "DEFENDING" and Wave[1] == wave)
        assert(updates == freezeAt and Arena.currentwidth == width and Player.absx == x)
        assert(bar.currentFill == barAt, "life bar moved during pause")
        assert(Time.wave > waveTime)
        if age == 9 then State("PAUSE"); assert(pauses == 2) end
        if age == 14 then
            assert(animation.currentframe == 2 and note.currentReferenceCharacter > textAt)
            State("DEFENDING")
            assert(resumes == 1)
            Input = {}
        end
    elseif age == 15 then
        assert(Wave[1] == wave and updates == freezeAt + 1, "resuming restarted the wave")
        assert(bar.currentFill == barAt)
        State("ACTIONSELECT")
    end
end
