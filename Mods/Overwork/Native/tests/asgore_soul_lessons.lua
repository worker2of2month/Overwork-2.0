-- The 2.0 tutorial's first orange and cyan SOULs stop the duet while Chara
-- explains them. The heart and every attack wait for the player; a replay
-- shows nothing.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local lessons = require("Libraries/SoulLessons")
lessons.forget()
local update, signal = Update, PhaseTwoSoulCue
local keys = {"Up", "Down", "Left", "Right", "Confirm", "Cancel"}
local run, wave, cue, cueFrame = 0, nil, nil, nil
local shown, texts, closed = {}, {}, {}
local frozen, probe, probeX, probeY, startX
local step, stepFrame, sawPause
-- The tutorial's orange lesson, its cyan lesson, then the orange duet again.
local plays = {{"ring", "flower", 2}, {"switchback", "flower", 4}, {"ring", "flower", 2}}

-- Every line must fit the box at a readable size in both languages.
for id, pair in pairs(lessons.lines) do
    for lang = 1, 2 do
        local t = CreateText("[font:uidialog]" .. pair[lang], {0, 0}, 1200, "Top")
        t.HideBubble()
        t.progressmode = "none"
        local width = t.GetTextWidth()
        assert(460 / width >= 0.62, ("%s line %d is too long for the box: %d px"):format(id, lang, width))
        t.Remove()
    end
end

function PhaseTwoSoulCue(id)
    signal(id)
    if id ~= "clear" then cue, cueFrame = id, Time.frameCount end
end

local function watch(nextWave)
    wave = nextWave
    local create = wave.CreateText
    wave.CreateText = function(content, ...)
        local text = create(content, ...)
        for id, pair in pairs(lessons.lines) do
            if type(content) == "string" and (content:find(pair[1], 1, true) or content:find(pair[2], 1, true)) then
                assert(run <= 2, "Chara explained a SOUL twice")
                assert(content:find("[voice:v_chara]", 1, true), "the explanation is not in Chara's voice")
                assert(id == cue, "Chara explained " .. id .. " while the " .. tostring(cue) .. " SOUL began")
                shown[#shown + 1] = id
                texts[id] = text
            end
        end
        return text
    end
    local spawn = wave.CreateProjectile
    wave.CreateProjectile = function(...)
        local p = spawn(...)
        if not probe then probe = p end
        return p
    end
end

local function driveLesson()
    local text = texts[cue]
    if not text then return end
    if not step then
        step, stepFrame, startX = 1, Time.frameCount, Player.x
        assert(phaseTwoLesson, "the encounter did not pause burns during the explanation")
        probe = nil
    end
    local age = Time.frameCount - stepFrame
    if step == 1 then
        -- The heart ignores the arrows and the attack clock stands still.
        Input.Right = 2
        if probe and probe.isactive then
            if not probeX then probeX, probeY = probe.x, probe.y end
            assert(probe.x == probeX and probe.y == probeY, "an attack moved during the explanation")
        end
        assert(Player.x == startX, "the heart moved during the explanation")
        if age == 2 then
            assert(not text.lineComplete, "the line should still be typing")
            Input.Confirm = 1 -- Z does not skip the typing.
        elseif age == 4 then
            assert(text.isactive and not text.lineComplete, "Z closed or skipped the typing")
            Input.Cancel = 1 -- X shows the whole line.
        elseif age == 6 then
            assert(text.lineComplete, "X did not finish the line")
            Input.Confirm = 1 -- Too soon after the line appeared in full.
        elseif age == 8 then
            assert(text.isactive, "a hasty Z closed the explanation")
        elseif age == 40 then
            Input.Confirm = 1
            step, stepFrame = 2, Time.frameCount
        end
    elseif step == 2 and age >= 2 then
        assert(not text.isactive and not phaseTwoLesson, "Z did not close the explanation")
        assert(not lessons.pending(cue), "the explanation was not remembered")
        closed[#closed + 1] = cue
        texts[cue], step, probe, probeX, probeY = nil, nil, nil, nil, nil
    end
end

-- Keep the heart alive; fire and roots also wear down max HP now.
local function refill()
    if Player.maxhp < 99 then Player.SetMaxHPShift(99, 0, true, false, false) end
    Player.hp = Player.maxhp
end

function Update()
    update()
    for _, key in ipairs(keys) do rawset(Input, key, 0) end
    local state = GetCurrentState()
    if state == "ACTIONSELECT" then
        run = run + 1
        if run > #plays then
            assert(table.concat(shown, ",") == "orange,cyan" and table.concat(closed, ",") == "orange,cyan",
                   "expected one explanation for each new SOUL: " .. table.concat(shown, ","))
            assert(not sawPause, "the replay paused for an explanation")
            print("Chara explained the orange and cyan SOULs once")
            State("DONE")
            return
        end
        refill()
        local play = plays[run]
        phaseTwoPattern, phaseTwoTarget, phaseTwoRepeat, phaseTwoDuetIndex = play[1], play[2], false, play[3]
        phaseTwoSoulsActive = false
        nextwaves = {"ASGORE_phase2_sixroots"}
        State("DEFENDING")
    elseif state == "DEFENDING" then
        if Wave[1] ~= wave then watch(Wave[1]) end
        refill()
        if run <= 2 then driveLesson()
        elseif phaseTwoLesson then sawPause = true end
    end
end
