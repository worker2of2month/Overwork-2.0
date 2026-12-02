dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, transition, beginSpeech = Update, EnteringState, EnemyDialogueStarting
local patterns = {"trident", "tridentswing_2", "fireballs", "embertrail", "tridentshadow", "tridentswing"}
local speech, step, frames, lastWave = 0, 0, 0, nil
local create, memory, kneeling = CreateSprite, nil, nil
local memoryCels = {"Papaya", "Papaya2", "Papaya3", "Papaya4", "Und1", "Und2", "Und3", "Und4", "Und5",
                    "MTT1", "MTT2", "MTT3", "Tori1", "Tori2", "Tori3", "Tori4", "Tori5"}
local cel, standingY, floorY, cryingFrames = 0, nil, nil, 0
local sawLowering = false
local kneelX, dodgeX = nil, nil
local createText, playSound = CreateText, Audio.PlaySound
local caption, fade, pages, bells, readFrames = nil, nil, 0, 0, 0

function CreateText(content, ...)
    local text = createText(content, ...)
    if GetCurrentState() == "ASGOREOUTRO" then
        assert(step == #patterns and bells == 1 and #Wave == 0)
        assert(asgoreHead.spritename == "asgore_phase1/ending/bowed" and asgoreSpear.alpha == 0)
        caption, pages, readFrames = text, pages + 1, 0
        local expected = GetLanguage() == "ru" and {"удар", "двери", "дома", "второй"}
                                               or {"bell", "door", "home", "second"}
        assert(content:find(expected[pages], 1, true), "missing or out-of-order epilogue page")
    end
    return text
end

function Audio.PlaySound(name, ...)
    if name == "asgore_intro_bell" and GetCurrentState() == "ASGOREOUTRO" then
        bells = bells + 1
        assert((bells == 1 and pages == 0) or (bells == 2 and pages == 4 and not caption.isactive))
    end
    return playSound(name, ...)
end

function CreateSprite(name, ...)
    local sprite = create(name, ...)
    if name:match("^asgore_phase1/monsters/") then memory = sprite end
    if name == "asgore_phase1/ending/kneeling" then kneeling = sprite end
    if name == "px" and GetCurrentState() == "ASGOREOUTRO" and select(1, ...) == "Top" then fade = sprite end
    return sprite
end

function EnemyDialogueStarting()
    beginSpeech()
    speech = speech + 1
    local monster = enemies[1]
    assert(monster.landedHits == 30 and monster.exhausted)
    assert(#monster.currentdialogue == (speech == 1 and 5 or 1))
    if speech == 1 then
        standingY, floorY = asgoreTorso.absy, asgoreFeet.absy
    else
        assert(cel == #memoryCels and not memory.isactive, "memories must finish before the last line")
        assert(not kneeling.isactive and asgoreFeet.alpha == 1, "kneeling drawing survived the rise")
        assert(math.abs(asgoreTorso.absy - standingY) < 8 and asgoreLegs.yscale == 1, "Asgore has not stood up")
        assert(asgoreHead.spritename:match("/tear"), "last line began before the tears")
    end
end

function Update()
    update()
    local state = GetCurrentState()
    frames = frames + 1
    rawset(Input, "Confirm", state == "ENEMYDIALOGUE" and frames % 6 == 0 and 1 or 0)
    rawset(Input, "Cancel", state == "ASGOREBOW" and 2 or 0)
    rawset(Input, "Right", 0)
    if state == "ASGOREBOW" then
        kneelX = kneelX or Player.absx
        assert(Player.absx == kneelX, "the soul moved during the memories")
        rawset(Input, "Right", 2)
        rawset(Input, "Confirm", frames % 2)
    end
    if state == "ASGOREOUTRO" then
        assert(step == #patterns and speech == 2 and #Wave == 0)
        assert(asgoreHead.spritename == "asgore_phase1/ending/bowed", "Asgore raised his head again in the epilogue")
        if caption and caption.isactive then
            assert(caption.x >= 0 and caption.x + caption.GetTextWidth() <= 640 and caption.GetTextHeight() <= 110)
            if caption.lineComplete then readFrames = readFrames + 1 end
            if readFrames == 60 then rawset(Input, "Confirm", 1) end
        end
    end
    assert(state ~= "ATTACKING" and (state ~= "ACTIONSELECT" or frames == 1), "practice returned to the turn menu")
    if memory and memory.isactive then
        local name = memory.spritename:match("monsters/(.+)")
        if name ~= memoryCels[cel] then
            cel = cel + 1
            assert(name == memoryCels[cel], "skipped or repeated death cel: " .. name)
        end
        assert(speech == 1 and #Wave == 0 and asgoreFeet.absy == floorY)
        assert(kneeling and kneeling.isactive and kneeling.alpha == 1 and asgoreFeet.alpha == 0)
        assert(kneeling.absy == floorY - asgoreFeet.height / 2 + 6, "knees are off the floor")
        assert(asgoreTorso.absy < standingY - 30 and asgoreHead.spritename:match("/bowed$"))
    end
    if speech == 2 and state == "ENEMYDIALOGUE" then
        cryingFrames = cryingFrames + 1
        if asgoreHead.spritename == "asgore_phase1/ending/lower_3" then sawLowering = true end
        if cryingFrames >= 240 then
            assert(sawLowering and asgoreHead.spritename == "asgore_phase1/ending/bowed",
                   "Asgore did not lower his head after crying")
        else
            rawset(Input, "Confirm", cryingFrames <= 8 and cryingFrames % 2 or 0)
        end
    end
    if state == "DEFENDING" then
        assert(asgoreHead.spritename == "asgore_phase1/ending/bowed", "the tears restarted during the attack")
        Player.hp = Player.maxhp
        if dodgeX then
            assert(Player.absx > dodgeX, "movement did not resume in the first wave")
            dodgeX = nil
        end
        if Wave[1] ~= lastWave then
            lastWave = Wave[1]
            step = step + 1
            assert(speech == 2 and cryingFrames >= 180, "last line ended early after " .. cryingFrames .. " frames")
            assert(lastWave.scriptname == "ASGORE_phase1_" .. patterns[step], "unexpected final wave: " .. lastWave.scriptname)
            assert(attackTier == 5)
            if step == 1 then
                dodgeX = Player.absx
                rawset(Input, "Right", 1)
            end
        end
    end
end

function EnteringState(new, old)
    transition(new, old)
    if new == "DONE" then
        assert(step == #patterns)
        assert(pages == 4 and bells == 2 and readFrames >= 60 and fade and fade.alpha == 1,
               "fight ended before its epilogue")
        print("standalone finale completed all six patterns")
    end
end
