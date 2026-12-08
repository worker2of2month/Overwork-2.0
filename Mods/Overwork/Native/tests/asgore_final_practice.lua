dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, transition, beginSpeech = Update, EnteringState, EnemyDialogueStarting
local speech, step, frames, lastWave = 0, 0, 0, nil
local create, memory, kneeling = CreateSprite, nil, nil
local memoryCels = {"Tori1", "Tori2", "Tori3", "Tori4", "Tori5", "Papaya", "Papaya2", "Papaya3", "Papaya4",
                    "MTT1", "MTT2", "MTT3", "Und1", "Und2", "Und3", "Und4", "Und5",
                    "SansReady", "SansHit", "SansWounded", "SansClutch", "SansSpent"}
local introStart, introDuration
local cel, standingY, floorY, cryingFrames = 0, nil, nil, 0
local standing = {Tori1 = true, Papaya = true, MTT1 = true, Und1 = true, SansReady = true}
local figureX, figureY, appeared, lastOpacity
local sawLowering = false
local kneelX, dodgeX = nil, nil
local createText, playSound = CreateText, Audio.PlaySound
local caption, fade, pages, bells, readFrames = nil, nil, 0, 0, 0
local stripes, walls, drops, sparks = {}, {}, 0, 0
local thrown, previousGap
local coloredSweeps = {}

local function watchFinale(wave)
    local hit = wave.OnHit
    wave.OnHit = function(p)
        if p.GetVar("type") == "trident" then thrown = p end
        hit(p)
    end
    local spawn = wave.CreateProjectile
    wave.CreateProjectile = function(image, x, y, layer)
        local p = spawn(image, x, y, layer)
        if image == "bigfire" then drops = drops + 1 end
        if image == "asgore_phase1/attack/forge/fire0" then
            if layer == "ArenaRain" then
                sparks = sparks + 1
            else
                local list = math.abs(x) > 140 and walls or stripes
                local batch = list[#list]
                if not batch or batch.at ~= Time.wave then
                    batch = {at = Time.wave, parts = {}, startX = p.absx}
                    list[#list + 1] = batch
                end
                batch.parts[#batch.parts + 1] = p
            end
        end
        return p
    end
end

local function checkHazards()
    if thrown and thrown.isactive then
        local kind = thrown.GetVar("type")
        if kind == "cyan_sweep" or kind == "orange_sweep" then coloredSweeps[kind] = true end
    end
    if Time.wave >= 3.4 and Time.wave < 39.5 then
        assert(thrown and thrown.isactive, "the opening throw missed its marked lane")
        local tilt = math.rad(thrown.sprite.rotation)
        assert(math.abs(math.sin(tilt)) < 0.001, "the embedded shaft is tilted")
        -- The two outer tips end ten texture pixels behind the centre tip.
        local outerTipX = math.abs(thrown.x) - 10.5 * thrown.sprite.xscale
        assert(outerTipX >= Arena.width / 2, "the outer teeth came loose before retrieval")
    end
    for _, batch in ipairs(stripes) do
        local pilot = batch.parts[1]
        if not batch.y and pilot.isactive and pilot.sprite.alpha > 0 then
            batch.x, batch.y = pilot.x, pilot.y
            assert(not pilot.GetVar("type"), "the leading spark dealt damage")
        end
        if batch.parts[2].isactive and batch.parts[2].GetVar("type") == "fire" then
            assert(Time.wave - batch.at > 0.70, "the fire overtook its warning")
            batch.burned = true
        end
    end
    for i, batch in ipairs(walls) do
        local first = batch.parts[1]
        if first.isactive and first.GetVar("type") == "stream" then
            local travel = math.abs(first.absx - batch.startX)
            if not batch.entry or (not batch.passed and travel >= 225) then
                local open, hot, totalY = 0, 0, 0
                for _, part in ipairs(batch.parts) do
                    if part.sprite.alpha == 0 then
                        assert(not part.GetVar("type"), "the gap has a hitbox")
                        open = open + 1
                        totalY = totalY + part.y
                    else
                        assert(part.GetVar("type") == "stream")
                        hot = hot + 1
                    end
                end
                assert(open >= 4 and hot >= 7)
                local gap = totalY / open
                if not batch.entry then
                    assert(math.abs(first.x) >= Arena.width / 2 - 7, "the wall ignited inside the moving arena")
                    assert(not previousGap or math.abs(gap - previousGap) > 70,
                           "successive wall entrances did not alternate")
                    previousGap, batch.entry = gap, gap
                else
                    local moved = math.abs(gap - batch.entry)
                    assert(i <= 2 and moved == 0 or i > 2 and moved >= 12,
                           "the opening did not follow its marked path")
                    batch.passed = true
                end
            end
        end
    end
end

function CreateText(content, ...)
    local text = createText(content, ...)
    if GetCurrentState() == "ASGOREOUTRO" then
        assert(step == 1 and bells == 1 and #Wave == 0)
        assert(asgoreHead.spritename == "asgore_phase1/ending/bowed" and asgoreSpear.alpha == 0)
        caption, pages, readFrames = text, pages + 1, 0
        local expected = GetLanguage() == "ru" and {"лампы", "двери", "дома", "никто"}
                                               or {"lamps", "door", "home", "No one"}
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
    assert(monster.landedHits == 40 and monster.exhausted)
    assert(#monster.currentdialogue == (speech == 1 and 9 or 1))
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
    local inIntro = state == "ENEMYDIALOGUE" or state == "ASGOREBOW"
    rawset(Input, "Cancel", inIntro and frames % 9 == 1 and 1 or 0)
    rawset(Input, "Right", 0)
    if state == "ASGOREBOW" then
        if not introStart then
            assert(NewAudio.GetAudioName("src", false) == "asgore_phase1_final_intro" and Audio.isPlaying
                   and Audio.playtime < 0.1, "the intro did not start as Asgore fell")
            introStart, introDuration = Time.time - Audio.playtime, Audio.totaltime
        end
        kneelX = kneelX or Player.absx
        assert(Player.absx == kneelX, "the soul moved during the memories")
        rawset(Input, "Right", 2)
        rawset(Input, "Confirm", frames % 2)
    end
    if state == "ASGOREOUTRO" then
        assert(step == 1 and speech == 2 and #Wave == 0)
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
            if standing[name] then
                if appeared then
                    assert(Time.time - appeared > 2.2 and lastOpacity < 0.02, "memory ended abruptly")
                end
                appeared, figureX, figureY = Time.time, memory.absx, memory.absy
                assert(math.abs(figureX - kneeling.absx) >= kneeling.width / 2 and memory.alpha < 0.02)
            end
            cel = cel + 1
            assert(name == memoryCels[cel], "skipped or repeated death cel: " .. name)
        end
        assert(speech == 1 and #Wave == 0 and asgoreFeet.absy == floorY)
        assert(kneeling and kneeling.isactive and kneeling.alpha == 1 and asgoreFeet.alpha == 0)
        local width = memory.width * memory.xscale
        local left = memory.absx - width * memory.xpivot
        assert(left >= 0 and left + width <= 640 and memory.absx == figureX and memory.absy == figureY)
        assert(memory.absy >= 0 and memory.absy + memory.height * memory.yscale <= 480, "cropped memory")
        assert(memory.alpha >= 0 and memory.alpha <= 0.61)
        local age = Time.time - appeared
        -- A 2.32 s slot: fully faded in at 0.38 s, dissolving from 1.50 s.
        if age > 0.40 and age < 1.48 then assert(memory.alpha > 0.59) end
        if age > 1.53 then assert(memory.alpha <= lastOpacity, "dissolve reversed") end
        lastOpacity = memory.alpha
        assert(kneeling.absy == floorY - asgoreFeet.height / 2 + 6, "knees are off the floor")
        assert(asgoreTorso.absy < standingY - 30 and asgoreHead.spritename:match("/bowed$"))
    end
    if speech == 2 and state == "ENEMYDIALOGUE" then
        cryingFrames = cryingFrames + 1
        if asgoreHead.spritename == "asgore_phase1/ending/lower_3" then sawLowering = true end
        rawset(Input, "Confirm", 0) -- The music ends the scene even if the player never advances this line.
    end
    if state == "DEFENDING" then
        assert(asgoreHead.spritename == "asgore_phase1/ending/bowed", "the tears restarted during the attack")
        Player.SetMaxHPShift(99, 0, true, false, false)
        Player.hp = Player.maxhp
        if dodgeX then
            assert(Player.absx > dodgeX, "movement did not resume in the first wave")
            dodgeX = nil
        end
        if Wave[1] ~= lastWave then
            lastWave = Wave[1]
            watchFinale(lastWave)
            step = step + 1
            assert(speech == 2 and cryingFrames >= 180, "last line ended early after " .. cryingFrames .. " frames")
            assert(lastWave.scriptname == "ASGORE_phase1_final", "unexpected final wave: " .. lastWave.scriptname)
            assert(attackTier == 5)
            if step == 1 then
                assert(sawLowering and math.abs(Time.time - introStart - introDuration) < 0.06,
                       "final defense did not start at the end of the intro")
                assert(NewAudio.GetAudioName("src", false) == "asgore_phase1_final" and Audio.isPlaying)
                dodgeX = Player.absx
                rawset(Input, "Right", 1)
            end
        end
        checkHazards()
    end
end

function EnteringState(new, old)
    transition(new, old)
    if new == "DONE" then
        assert(step == 1)
        assert(drops == 7 and sparks == 8 * drops and #walls == 8)
        assert(coloredSweeps.cyan_sweep and coloredSweeps.orange_sweep, "missing a colored ricochet")
        for _, wall in ipairs(walls) do assert(wall.passed) end
        assert(#stripes == 1 + drops + 3)
        local middle = stripes[1]
        for i, batch in ipairs(stripes) do
            assert(batch.burned)
            if i > 1 and i <= 1 + drops then
                assert(#batch.parts == 10, "a spark did not send fire both ways along the cut")
            elseif i > 1 + drops then
                local offset = ({-13, 13, 0})[i - drops - 1]
                assert(#batch.parts == 5 and math.abs(batch.x - middle.x) < 2)
                assert(math.abs(batch.y - middle.y - offset) < 1, "the pull missed the original tooth mark")
            end
        end
        assert(pages == 4 and bells == 2 and readFrames >= 60 and fade and fade.alpha == 1,
               "fight ended before its epilogue")
        print("standalone three-furrow finale completed")
    end
end
