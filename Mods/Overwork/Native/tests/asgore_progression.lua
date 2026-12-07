-- Replay the actual strike meter, dialogue and wave transitions. Restore the
-- test player's HP during defenses so all 40 strikes can be observed.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local start, update, transition = EncounterStarting, Update, EnteringState
local prevState, age, timedOut = nil, 0, false
local seen, final, lastWave = {}, {}, nil
local firstDeck, deckSize, previousName = {}, 0, nil
local tiredSeen, defenseFrames = {}, {0, 0}
local volleys, expectsVolley = {}, {}
-- Lone cinders became fire jets: cave-in sheds a fan from tier 2, firepress
-- fires its pairs of sparks from tier 3, and kiln only uses jets.
local volleyFromTier = {
    ASGORE_phase1_cavein = 2, ASGORE_phase1_firepress = 3
}
-- The furrows reprise burns one trench with a fire jet instead of a volley.
local jets = {}
local timingAttack = {ASGORE_phase1_tridentswing = true, ASGORE_phase1_tridentshadow = true}
local tired = {ASGORE_phase1_drag=true, ASGORE_phase1_ricochet=true, ASGORE_phase1_bellows=true,
               ASGORE_phase1_brand=true, ASGORE_phase1_toll=true, ASGORE_phase1_cavein=true,
               ASGORE_phase1_kiln=true, ASGORE_phase1_vise=true}
local speeches, heard = {}, {}
local seenStatuses = {}
-- Rematches can pair any opening with a later status, in either language.
local statuses = require "Libraries/AsgoreStatusText"
for language = 1, 2 do
    local openingLines = {}
    for _, line in ipairs(statuses.openings) do openingLines[line[language]] = true end
    for _, phase in ipairs(statuses.phases) do
        for _, line in ipairs(phase.lines) do
            assert(not openingLines[line[language]], "phase status repeats a rematch opening: " .. line[language])
        end
    end
end
local heardBattleVoice = false
local bowed, knelt, lifted = false, false, false
local sawOutro = false

local eye, create = nil, CreateSprite
local drops, seenDrop = {}, {}
function CreateSprite(name, ...)
    local sprite = create(name, ...)
    if name == "asgore_phase1/eye_0" then eye = sprite end
    if name == "asgore_phase1/sweat" then drops[#drops + 1] = sprite end
    return sprite
end

function EncounterStarting()
    math.randomseed(42)
    start()
    assert(asgoreHead.spritename == "asgore_phase1/ending/ready", "base head contains a lit pupil")
end

local beginSpeech = EnemyDialogueStarting
function EnemyDialogueStarting()
    beginSpeech()
    local monster = enemies[1]
    local hit = monster.landedHits
    if hit > 0 and not speeches[hit] then
        local page = assert(monster.currentdialogue[1], "missing speech after strike "..hit)
        assert(page ~= "" and not heard[page], "repeated or blank speech after strike "..hit)
        speeches[hit], heard[page] = page, true
    end
    local body = monster.monstersprite
    local left = body.absx + body.width * body.xscale / 2 + 5 + monster.GetVar("__utprBubbleX")
    assert(left >= 0 and left + 237 <= 640, "Asgore speech balloon leaves the screen")
    for _, page in ipairs(monster.currentdialogue or {}) do
        local text = CreateText("[font:monster][instant]" .. page, {0, 0}, 194)
        assert(text.GetTextWidth() <= 194 and text.GetTextHeight() <= 82, "speech page overflows: " .. page)
        text.Remove()
    end
end

function Update()
    update()
    local state, monster = GetCurrentState(), enemies[1]
    if state=="ASGORESOULS" then State("DONE"); return end -- Phase two has its own replay.
    if state == "ENEMYDIALOGUE" and asgoreFeet.alpha > 0 then
        if monster.landedHits < 10 or monster.exhausted then assert(eye.alpha == 0)
        else assert(eye.alpha > 0) end
        if monster.landedHits <= 4 then assert(asgoreLegs.yscale == 1)
        elseif monster.landedHits < 40 then assert(asgoreLegs.yscale < 1 and asgoreLegs.y <= 0) end
    end
    if state == "DEFENDING" and asgoreFeet.alpha > 0 then
        for i, threshold in ipairs({7, 24}) do
            if monster.landedHits < threshold then assert(drops[i].alpha == 0)
            elseif monster.landedHits == threshold and drops[i].alpha > 0.5 then seenDrop[i] = true end
        end
    end
    if state ~= prevState then age, prevState = 0, state end
    age = age + 1
    rawset(Input, "Confirm", 0)
    if state == "ACTIONSELECT" and age == 1 then
        assert(encountertext ~= "" and not seenStatuses[encountertext], "repeated action-menu status: "..encountertext)
        seenStatuses[encountertext] = true
        local status = CreateText("[instant]* " .. encountertext, {0, 0}, 536)
        assert(status.GetTextHeight() <= 96, "status does not fit the action menu: "..encountertext)
        status.Remove()
    end
    if state == "ACTIONSELECT" or state == "ENEMYSELECT" then
        assert(monster.landedHits < 40, "menu opened during the finale")
        if age == 2 then rawset(Input, "Confirm", 1) end
    elseif state == "ATTACKING" and timedOut and age == 36 then
        rawset(Input, "Confirm", 1)
    elseif state == "ENEMYDIALOGUE" then
        if not heardBattleVoice then
            local i = 1
            while NewAudio.Exists("BubbleSound"..i) do
                local channel = "BubbleSound"..i
                if not NewAudio.isStopped(channel) and NewAudio.GetAudioName(channel, false) == "voices/v_fluffybuns" then
                    heardBattleVoice = true
                    break
                end
                i = i + 1
            end
        end
        if not timedOut then
            assert(monster.landedHits == 0, "timeout counted as a strike")
            timedOut = true
        end
        rawset(Input, "Confirm", age % 6 == 0 and 1 or 0)
        if monster.landedHits == 40 and asgoreHead.spritename:match("/tear") then
            assert(knelt and asgoreLegs.yscale == 1, "last line preceded the kneel and rise")
            lifted = true
        end
    elseif state == "DEFENDING" then
        assert(heardBattleVoice, "Asgore's first battle line played without his voice")
        -- This replay takes hits deliberately. Give it enough HP to survive
        -- a red spear even after HATE has reduced the healing cap below 33.
        Player.ForceHP(99)
        if monster.landedHits > 0 and monster.landedHits < 40 then
            local phase = monster.exhausted and 2 or 1
            defenseFrames[phase] = defenseFrames[phase] + 1
        end
        local wave = Wave[1]
        if lastWave ~= wave then
            lastWave = wave
            local name = wave.scriptname
            local hit = monster.landedHits
            if hit >= 20 and hit < 40 then
                expectsVolley[hit] = attackTier >= (volleyFromTier[name] or math.huge)
            end
            local create = wave.CreateProjectile
            wave.CreateProjectile = function(image, ...)
                if image == "asgore_phase1/attack/forge/volley_cinder0" and name ~= "ASGORE_phase1_starburst" then
                    assert(hit >= 20 and hit < 40, "exhausted volley outside phase 1.5")
                    volleys[hit] = true
                end
                if image == "asgore_phase1/attack/forge/jet_nozzle" and name == "ASGORE_phase1_furrows" then
                    jets[hit] = true
                end
                return create(image, ...)
            end
            if monster.landedHits == 40 then
                assert(bowed and knelt and lifted and attackTier == 5)
                assert(name == "ASGORE_phase1_final" and not final[name], "unexpected finale wave")
                final[name] = true
            else
                if monster.exhausted then
                    local hit = monster.landedHits
                    if hit == 20 then assert(name == "ASGORE_phase1_drag") end
                    if hit == 28 then assert(name == "ASGORE_phase1_furrows" and attackTier == 4)
                    elseif hit == 37 then assert(name == "ASGORE_phase1_crown" and attackTier == 5)
                    else
                        local cycle = hit < 28 and 1 or (hit < 37 and 2 or 3)
                        local card = name
                        if name == "ASGORE_phase1_firepress" or name == "ASGORE_phase1_vise" then
                            assert((name == "ASGORE_phase1_firepress") == (cycle % 2 == 1))
                            card = "ASGORE_phase1_vise"
                        end
                        assert(tired[card], "wrong phase 1.5 card")
                        tiredSeen[card] = (tiredSeen[card] or 0) + 1
                        assert(tiredSeen[card] == cycle, "repeated a card before the cycle ended")
                        -- Hard opens phase 1.5 on tier 2 and repeats a tier higher from the second lap.
                        assert(attackTier == (hit == 20 and 2 or math.min(5, 2 + cycle + (cycle >= 2 and 1 or 0))))
                    end
                else
                    assert(not tired[name], "phase 1.5 attack in the opening deck")
                    if deckSize == #possible_attacks then firstDeck, deckSize = {}, 0 end
                    assert(not firstDeck[name], "repeated a card before the deck was exhausted")
                    firstDeck[name], deckSize = true, deckSize + 1
                    local hits = monster.landedHits
                    -- Hard opens on tier 2 and climbs a tier every three strikes.
                    assert(attackTier == math.min(5, 2 + hits // 3), "wrong first-phase difficulty on hit " .. hits)
                    if hits == 19 then assert(timingAttack[name] ~= timingAttack[previousName], "same closing challenge twice") end
                    previousName = name
                end
                seen[name] = (seen[name] or 0) + 1
            end
        end
    elseif state == "ASGOREBOW" and asgoreLegs.yscale < 0.4 and asgoreHead.spritename:match("/bowed$") then
        knelt = true
    elseif state == "ASGOREOUTRO" then
        assert(final.ASGORE_phase1_final)
        assert(#Wave == 0)
        sawOutro = true
        rawset(Input, "Confirm", age % 6 == 0 and 1 or 0)
    end
    assert(monster.exhausted == (monster.landedHits >= 20))
    if monster.landedHits >= 20 and monster.landedHits < 40 then
        if asgoreHead.spritename:match("/bowed$") then bowed = true end
        assert(not asgoreHead.spritename:match("/tear"))
    end
end

function EnteringState(new, old)
    transition(new, old)
    if new == "DONE" then
        for _, name in ipairs(possible_attacks) do assert(seen[name] and not final[name]) end
        local thirdDraws = 0
        for name in pairs(tired) do
            assert((tiredSeen[name] == 2 or tiredSeen[name] == 3) and not final[name])
            if tiredSeen[name] == 3 then thirdDraws = thirdDraws + 1 end
        end
        assert(thirdDraws == 2)
        for hit = 20, 39 do
            assert((volleys[hit] == true) == expectsVolley[hit], "unexpected volley pattern on hit " .. hit)
            assert((jets[hit] == true) == (hit == 28), "the fire jet belongs to the furrows reprise on hit 28 only")
        end
        assert(enemies[1].landedHits == 40 and sawOutro)
        assert(seenDrop[1] and seenDrop[2], "sweat did not appear at both stages")
        for hit = 1, 40 do assert(speeches[hit], "skipped speech after strike "..hit) end
        local relativeDuration = defenseFrames[2] / defenseFrames[1]
        assert(relativeDuration >= 0.8 and relativeDuration <= 1.2, "phase 1.5 defense time diverged from phase 1")
        print("Defense seconds, phases 1 and 1.5", defenseFrames[1] / 60, defenseFrames[2] / 60)
        print("40 strikes, tears and three-furrow finale verified")
    end
end
