-- Compare the live projectile geometry at the same tier and with the same
-- movement on both laps. Only armed projectiles enter the samples.
local base = {"roots","ring","echo","hedge","switchback","bloom","afterimage","iris","volley","vents","fuse","scythes","weave"}
local later = {"echo","hedge","switchback","bloom","scythes","iris","volley","vents","fuse","roots","ring","afterimage","weave"}
local patterns = base
local spawn, finishBattle, createSprite = CreateProjectile, EndWave, CreateSprite
local cover, lastPull, sounds, stayCentred
local live, samples, firstLap, waveUpdate, waveHit, waveCleanup, sawFire
local case, frame, finished = 0, 0, false
-- The recall dims the screen for a third of a second, not to full black.
local recallFrames, recallAlpha = 20, 0.85
require("SoulLessons").skipAll()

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
    local pattern = patterns[math.floor(case / 4) + 1]
    stayCentred = patterns==base and pattern=="echo" and case%4<2
    Encounter = {phaseTwoPattern=pattern, phaseTwoSoulsActive=patterns==later, phaseTwoTarget=case%4<2 and "king" or "flower",
                 phaseTwoRound=18, phaseTwoRepeat=case%2==1, Call=function(event, hint)
                     if event == "PhaseTwoSoulCue" and hint ~= "clear" then
                         assert(patterns==later, "a live SOUL entered an opening duet")
                     end
                     if event == "PhaseTwoSignal" and hint == "pull" then
                         assert(cover.isactive and math.abs(cover.alpha-recallAlpha)<0.01 and sounds==1)
                         local ink=cover.color32
                         assert(ink[1]==0 and ink[2]==0 and ink[3]==0)
                         assert(cover.width*cover.xscale>=640 and cover.height*cover.yscale>=480)
                         lastPull=frame
                     end
                 end}
    cover, lastPull, sounds = nil,nil,0
    live, samples, frame, finished, sawFire = {}, {}, 0, false, false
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
    if stayCentred then assert(not lastPull and sounds==0 and not cover, "a stationary SOUL was recalled at the centre")
    elseif Encounter.phaseTwoPattern=="echo" or Encounter.phaseTwoPattern=="afterimage" then assert(lastPull) end
    local trace = table.concat(samples, "\n")
    assert(trace:find("/", 1, true), "empty attack: " .. Encounter.phaseTwoPattern)
    if patterns==base then assert(sawFire, "no live fire in " .. Encounter.phaseTwoPattern) end
    if Encounter.phaseTwoRepeat then
        assert(trace ~= firstLap, Encounter.phaseTwoPattern .. " repeated its first lap for " .. Encounter.phaseTwoTarget)
    else
        firstLap = trace
    end
    case = case + 1
    if case == #patterns * 4 then
        if patterns==later then
            print("verified both targets and laps in the opening and SOUL decks")
            finishBattle()
            return
        end
        patterns, case = later, 0
    end
    startWave()
end

startWave()
