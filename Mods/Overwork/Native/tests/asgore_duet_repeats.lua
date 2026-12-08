-- Each duet has one fixed target, so it plays the same way every time it comes
-- up: a strike that misses scores no hit and the same duet plays again. Play
-- every duet of both decks twice with the same movement and compare the live
-- projectile geometry. Only armed projectiles enter the samples.
-- ==== The decks, in one place (phaseTwoKeys / phaseTwoSoulKeys and the
-- target tables in Encounters/Encounter Asgore.lua).
local opening = {"roots","ring","hedge","switchback","iris","volley"}
local later = {"afterimage","vents","hedge","switchback","scythes","fuse","bloom","thicket",
               "iris","volley","canopy","weave","pyre","ring","tempest","concord"}
-- The partner who is not struck leads.
local targets = {
    [opening] = {roots="king", ring="flower", hedge="king", switchback="flower", iris="king", volley="flower"},
    [later] = {afterimage="king", vents="flower", hedge="king", switchback="flower", scythes="king", fuse="flower",
               bloom="king", thicket="flower", iris="flower", volley="king", canopy="flower", weave="flower",
               pyre="king", ring="king", tempest="king", concord="flower"}
}
-- The tutorial lends each lesson duet its SOUL on every play, not only the
-- first. Volley follows its green SOUL with the yellow one.
local lessonSouls = {ring={"orange"}, hedge={"purple"}, switchback={"cyan"}, iris={"blue"}, volley={"green","yellow"}}
-- The tutorial's roots leaves a footprint and pulls the heart back to it.
local recallDuet = "roots"
-- The blue attacks each duet starts, in order: the tutorial's iris raises the
-- introductory trident and then teaches the vine platformer
-- (Libraries/BlueVines.lua), which is the blue SOUL of phase 2.5.
local blueAttacks = {["2.0/iris"]={"introductory trident","platformer"}, ["2.5/scythes"]={"platformer"},
                     ["2.5/canopy"]={"platformer"}, ["2.5/finale"]={"platformer"}}
-- ==== End of the deck block.
local tutorialSouls, tutorialFire = {}, false
local spawn, finishBattle, createSprite = CreateProjectile, EndWave, CreateSprite
local cover, lastPull, sounds, stayCentred
local live, samples, waveUpdate, waveHit, waveCleanup, sawFire, souls
local firstPlay = {}
local frame, finished = 0, false
-- The recall dims the screen for a third of a second, not to full black.
local recallFrames, recallAlpha = 20, 0.85
require("SoulLessons").skipAll()
-- Which blue attack a wave started: the tutorial's introductory trident or
-- the platformer. The libraries need Encounter, so they are wrapped with the
-- first wave.
local blueStarted, blueWrapped
local function watchBlue()
    if blueWrapped then return end
    blueWrapped = true
    local trident = require("BlueTrident")
    local startTrident = trident.startPhaseTwo
    function trident.startPhaseTwo(reprise, introductory, ...)
        blueStarted[#blueStarted+1] = introductory and "introductory trident" or "trident"
        return startTrident(reprise, introductory, ...)
    end
    local vines = require("BlueVines")
    local startVines = vines.start
    function vines.start(...)
        blueStarted[#blueStarted+1] = "platformer"
        return startVines(...)
    end
end

-- Two plays of every duet. A stationary heart is not pulled back by the
-- tutorial's roots, and scythes also plays on Normal, which must differ.
local cases = {}
for _, deck in ipairs({opening, later}) do
    for index, pattern in ipairs(deck) do
        for play = 1, 2 do cases[#cases+1] = {deck=deck, index=index, pattern=pattern, play=play} end
        if deck == opening and pattern == recallDuet then
            cases[#cases+1] = {deck=deck, index=index, pattern=pattern, still=true}
        elseif deck == later and pattern == "scythes" then
            cases[#cases+1] = {deck=deck, index=index, pattern=pattern, difficulty=2}
        end
    end
end
-- The final defense, the medley, follows the last strike, at the last duet's
-- target. A lost medley is retried from the checkpoint before it, so it too
-- must play the same way twice.
for play = 1, 2 do
    cases[#cases+1] = {deck=later, index=#later, pattern="finale", final=true, play=play}
end
local case, current = 0, nil

function CreateProjectile(...)
    assert(not Encounter.phaseTwoTeleporting, "an attack began before the arena was visible")
    local p = spawn(...)
    live[#live+1] = p
    return p
end

function EndWave() finished = true end

function CreateSprite(name, layer, ...)
    local sprite = createSprite(name, layer, ...)
    if name=="px" and layer=="Default" then cover=sprite end
    return sprite
end

local sound=Audio.PlaySound
function Audio.PlaySound(name,...)
    if name=="transition" then
        assert(cover and cover.isactive and Encounter.phaseTwoTeleporting and Player.x==0 and Player.y==0)
        sounds=sounds+1
    end
    return sound(name,...)
end

local function sample()
    local positions = {}
    for i = #live, 1, -1 do
        local p = live[i]
        if not p.isactive then
            table.remove(live, i)
        else
            local danger = p.GetVar("danger")
            if danger then
                if danger == "fire" then sawFire=true end
                positions[#positions+1] = ("%s/%d/%d"):format(danger, math.floor(p.x), math.floor(p.y))
            end
        end
    end
    table.sort(positions)
    samples[#samples+1] = table.concat(positions, "|")
end

local run
local function startWave()
    current = cases[case + 1]
    local pattern, tutorial = current.pattern, current.deck == opening
    stayCentred = current.still
    local duet = current.final and later[#later] or pattern
    Encounter = {phaseTwoPattern=duet, phaseTwoSoulsActive=not tutorial, phaseTwoTarget=targets[current.deck][duet],
                 phaseTwoDuetIndex=current.index, phaseTwoRepeat=not tutorial, campaignDifficulty=current.difficulty,
                 phaseTwoFinalDefense=current.final,
                 Call=function(event, hint)
                     if event == "PhaseTwoSoulCue" and hint ~= "clear" then
                         if tutorial then
                             local allowed = false
                             for _, color in ipairs(lessonSouls[pattern] or {}) do allowed = allowed or color == hint end
                             assert(allowed, ("the tutorial %s duet lent an unexpected %s SOUL"):format(pattern, hint))
                             tutorialSouls[hint] = true
                         end
                         souls[#souls+1] = hint
                     end
                     if event == "PhaseTwoSignal" and hint == "pull" then
                         assert(cover.isactive and math.abs(cover.alpha-recallAlpha)<0.01 and sounds==1)
                         local ink=cover.color32
                         assert(ink[1]==0 and ink[2]==0 and ink[3]==0)
                         assert(cover.width*cover.xscale>=640 and cover.height*cover.yscale>=480)
                         lastPull=frame
                     end
                 end}
    watchBlue()
    cover, lastPull, sounds, blueStarted = nil,nil,0,{}
    live, samples, frame, finished, sawFire, souls = {}, {}, 0, false, false, {}
    dofile(UTPRModRoot .. "/Lua/Waves/ASGORE_phase2_sixroots.lua")
    assert(Player.x==0 and Player.y==0 and not cover and sounds==0, "expected to start in the visible arena centre")
    waveUpdate, waveHit, waveCleanup = Update, OnHit, EndingWave
    Update, OnHit = run, function() end
end

run = function()
    frame = frame + 1
    if frame<=3 or Encounter.phaseTwoTeleporting then
        rawset(Input,"Right",2)
    else
        if frame==4 then
            assert(Player.x>0, "directional input was locked at wave entry")
        end
        rawset(Input,"Right",0)
        if stayCentred then Player.MoveTo(0,0,true)
        else Player.MoveTo(83*math.sin(frame/64), 38*math.sin(frame/41), true) end
    end
    waveUpdate()
    if lastPull and frame-lastPull<recallFrames then
        assert(cover.isactive and math.abs(cover.alpha-recallAlpha)<0.01 and Encounter.phaseTwoTeleporting
               and Player.x==0 and Player.y==0)
        if frame-lastPull==10 then
            local p=spawn("px",0,0)
            p.SetVar("danger","trident")
            local hp=Player.hp
            waveHit(p)
            assert(Player.hp==hp, "damage during a hidden recall")
            p.Remove()
        end
    elseif cover then
        assert(not cover.isactive and not Encounter.phaseTwoTeleporting, "recall should reveal the arena after a third of a second")
    end
    if frame%12 == 0 then sample() end
    if not finished then return end
    waveCleanup()
    local pattern, tutorial = current.pattern, current.deck == opening
    local key = (tutorial and "2.0/" or "2.5/") .. pattern
    if stayCentred then assert(not lastPull and sounds==0 and not cover, "a stationary SOUL was recalled at the centre")
    elseif tutorial and pattern==recallDuet then assert(lastPull, key.." never pulled the heart back to its footprint") end
    local trace = table.concat(samples, "\n")
    assert(trace:find("/", 1, true), "empty attack: " .. key)
    -- The king brings his furnace into the tutorial, though not into every duet.
    tutorialFire = tutorialFire or (tutorial and sawFire)
    local order = table.concat(souls, ",")
    if tutorial and lessonSouls[pattern] then
        assert(souls[1] == lessonSouls[pattern][1], key .. " did not lend its " .. lessonSouls[pattern][1] .. " SOUL")
    elseif tutorial then
        assert(#souls == 0, key .. " lent a SOUL outside the lessons")
    else
        assert(#souls > 0, key .. " never called a SOUL")
    end
    local started, expectedBlue = table.concat(blueStarted, ", "), table.concat(blueAttacks[key] or {}, ", ")
    assert(started == expectedBlue, ("%s started blue attacks [%s], expected [%s]"):format(key, started, expectedBlue))
    if current.play == 1 then
        firstPlay[key] = {trace=trace, souls=order}
    elseif current.play == 2 then
        -- The repeat after a miss: same target, same SOULs, same attack.
        assert(firstPlay[key].souls == order, key .. " lent different SOULs when it played again")
        assert(firstPlay[key].trace == trace, key .. " played a different attack when it came back after a miss")
    elseif current.difficulty then
        assert(firstPlay[key].trace ~= trace, key .. " plays the same on Normal as on Hard")
    end
    case = case + 1
    if case == #cases then
        -- One lesson per SOUL: the tutorial lends every colour that 2.5 combines.
        for _, color in ipairs({"orange", "purple", "cyan", "blue", "green", "yellow"}) do
            assert(tutorialSouls[color], "the tutorial never lent the " .. color .. " SOUL")
        end
        assert(tutorialFire, "no live fire anywhere in the tutorial")
        print("verified fixed duets, their replays and SOUL lessons in the opening and SOUL decks")
        finishBattle()
        return
    end
    startWave()
end

startWave()
