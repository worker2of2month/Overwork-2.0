-- Replay the real attack meter in phase two. Each duet has one fixed target:
-- FIGHT goes straight to the meter on that actor and only a press on the meter
-- scores. The mixed route exercises the menus and the spells: a dodge bot with
-- ordinary controls plays the tutorial, and phase 2.5 and the medley replay
-- asgore_phase_two_nohit's recordings. The misses route lets the meter time out
-- once before every hit, so every duet has to come back unchanged after a miss.
if not resumeAsgoreCheckpoint then phaseTwoPractice = true end
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
-- Replays test dodging only; Chara's first-time SOUL explanations would pause them.
require("Libraries/SoulLessons").skipAll()

local update, transition, createSprite = Update, EnteringState, CreateSprite
local dodge, impact = PhaseTwoDodge, PhaseTwoDefenseImpact
local route = phaseTwoTestRoute or "mixed"
-- ==== The fight's design, in one place: a rework of the decks or the duets
-- only has to change this block (see prepareSecondTurn and phaseTwoKeys in
-- Encounters/Encounter Asgore.lua). Everything else is derived from it.
-- The tutorial (2.0) and the fight with the SOULs (2.5), in play order.
local baseDeck = {"roots","ring","hedge","switchback","iris","volley"}
local soulDeck = {"afterimage","vents","hedge","switchback","scythes","fuse","bloom","thicket",
                  "iris","volley","canopy","weave","pyre","ring","tempest","concord"}
-- The duet decides who takes the strike, so it always plays the same way.
local baseTargets = {roots="king", ring="flower", hedge="king", switchback="flower", iris="king", volley="flower"}
local soulTargets = {afterimage="king", vents="flower", hedge="king", switchback="flower", scythes="king", fuse="flower",
                     bloom="king", thicket="flower", iris="flower", volley="king", canopy="flower", weave="flower",
                     pyre="king", ring="king", tempest="king", concord="flower"}
-- The SOULs each duet hands the heart. The tutorial lends each lesson duet its
-- SOUL every time the duet plays (the first listed is the lesson; volley
-- follows green with yellow). In 2.5 every listed SOUL must appear, in any order.
local lessonSouls = {ring={"orange"}, hedge={"purple"}, switchback={"cyan"}, iris={"blue"}, volley={"green","yellow"}}
local fightSouls = {
    afterimage={"orange","cyan"}, vents={"orange","yellow"}, hedge={"yellow","purple"},
    switchback={"orange","cyan"}, scythes={"blue"}, fuse={"yellow","purple"}, bloom={"orange","yellow"},
    iris={"cyan","orange"}, volley={"green","yellow"}, weave={"cyan","purple"}, ring={"orange","green","cyan"},
    concord={"purple","orange","yellow"}, tempest={"purple","yellow","green"},
    thicket={"green","cyan"}, canopy={"blue"}, pyre={"orange","purple"},
    -- The final defense is the medley of every SOUL.
    finale={"purple","cyan","orange","yellow","green","blue"}
}
-- A placeholder duet that replays another one (name = the duet it plays) is
-- left out of the distinct-duet check; remove its entry once it is built.
local placeholders = {}
-- Blue-SOUL platformer duets, compared by their vines rather than projectiles.
local platformerDuets = {scythes = true, canopy = true}
-- ==== End of the design block.
-- The SOULs join after the tutorial's last hit; every difficulty then plays
-- the whole fight and the final defense (Hard is harsher, not longer).
local soulThreshold = #baseDeck
local winningHits = #baseDeck + #soulDeck + 1
local tutorialSouls = {}
local activeSoul, soulsByRound = nil, {}
local guardSide
local showSoulCue = PhaseTwoSoulCue
function PhaseTwoSoulCue(color)
    if color == "clear" then
        activeSoul = nil
    else
        if not phaseTwoSoulsActive then
            local allowed = false
            for _, lesson in ipairs(lessonSouls[phaseTwoPattern] or {}) do allowed = allowed or lesson == color end
            assert(allowed, ("unexpected %s SOUL in the phase 2.0 %s duet"):format(color, tostring(phaseTwoPattern)))
            tutorialSouls[color] = true
        end
        activeSoul = color
        local seen = soulsByRound[phaseTwoRound] or {order={}}
        if not seen[color] then seen.order[#seen.order+1] = color end
        seen[color] = true
        soulsByRound[phaseTwoRound] = seen
    end
    showSoulCue(color)
end

-- The duet the menu must prepare after the given number of confirmed hits:
-- the n-th hit of a part plays its n-th duet, so a miss brings the same one back.
local function expectedDuet(hits)
    local souls = hits >= soulThreshold
    local deck = souls and soulDeck or baseDeck
    local index = math.min(#deck, (souls and hits - soulThreshold or hits) + 1)
    return deck[index], (souls and soulTargets or baseTargets)[deck[index]], index, souls
end
local function makeDodgePlayer()
    -- Drives the normal movement keys using sprite positions and visible telegraphs.
    -- It cannot access the wave's future attacks, collision flags or player HP,
    -- except through the helpers the game publishes for its route bots: the
    -- duet kit's safe spot and the blue platformer's planner.
    local player = {}
    local projectiles, directionX, directionY
    local horizons = {0.04, 0.10, 0.18, 0.30, 0.45, 0.55}
    -- The orange SOUL slides; its steering is simulated on the SOUL's own physics.
    local slideMath = require("Libraries/SoulSlide")
    local lastX, lastY
    local purpleLatch = 0
    local guideX, guideY

    function player.reset()
        projectiles, directionX, directionY = {}, 0, 0
    end

    function player.observe(sprite, name, x, y, layer)
        projectiles[#projectiles+1] = {bullet=sprite, name=name, x=x, y=y, time=Time.time, layer=layer}
    end

    local function visibleObstacles()
        local result = {}
        for i = #projectiles, 1, -1 do
            local item = projectiles[i]
            local bullet = item.bullet
            if not bullet.isactive then
                table.remove(projectiles, i)
            else
                local x, y = bullet.x, bullet.y
                local dt = math.max(1/60, Time.time - item.time)
                local vx, vy = (x - item.x)/dt, (y - item.y)/dt
                item.x, item.y, item.time = x, y, Time.time
                local sprite = bullet.sprite
                local angle = math.rad(sprite.rotation)
                local cosine, sine = math.cos(angle), math.sin(angle)
                local width = math.abs(sprite.width * sprite.xscale)
                local height = math.abs(sprite.height * sprite.yscale)
                local offsetX = (0.5 - sprite.xpivot) * width
                local offsetY = (0.5 - sprite.ypivot) * height
                local centerX = x + offsetX * cosine - offsetY * sine
                local centerY = y + offsetX * sine + offsetY * cosine
                local extentX = (math.abs(width*cosine) + math.abs(height*sine)) / 2
                local extentY = (math.abs(width*sine) + math.abs(height*cosine)) / 2
                local visible = sprite.alpha > 0.08 and (item.layer ~= "ArenaClipped" or
                    (math.abs(centerX) < Arena.width/2 + extentX and
                     math.abs(centerY) < Arena.height/2 + extentY))
                if visible and not item.name:find("memory",1,true) then
                    local entry = item.name == "warning/warning_exclamation"
                    local guide = item.name == "px" or entry
                    -- A sign just below the ceiling marks the column of suspended coals.
                    if entry and y >= Arena.height/2 - 7 then centerY, height = 0, Arena.height end
                    local margin = guide and 4 or 3
                    result[#result+1] = {x=centerX, y=centerY, vx=vx, vy=vy, cosine=cosine, sine=sine,
                        width=width/2+margin, height=height/2+margin,
                        weight=guide and 0.55 or (sprite.alpha < 0.99 and 0.65 or 1)}
                end
            end
        end
        return result
    end

    -- Penalty for standing at x, y after t seconds among the obstacles.
    local function danger(x, y, t, obstacles)
        local penalty, nearest = 0, 1000
        for _, bullet in ipairs(obstacles) do
            local rx, ry = x - bullet.x - bullet.vx*t, y - bullet.y - bullet.vy*t
            local dx = math.max(0, math.abs(rx*bullet.cosine + ry*bullet.sine) - bullet.width)
            local dy = math.max(0, math.abs(ry*bullet.cosine - rx*bullet.sine) - bullet.height)
            local distance = dx*dx + dy*dy
            nearest = math.min(nearest, distance)
            penalty = penalty + bullet.weight*math.max(0,280-distance)*(1.3-t)
        end
        return penalty, nearest
    end
    local function scoreSlide(ix, iy, obstacles, vx, vy)
        local x, y, score, step = Player.x, Player.y, 0, 0
        for _, t in ipairs(horizons) do
            while step < math.floor(t*60+0.5) do
                x, y, vx, vy = slideMath.step(x, y, vx, vy, ix, iy, 1/60)
                step = step + 1
            end
            local penalty, nearest = danger(x, y, t, obstacles)
            score = score - penalty + math.min(500,nearest)*0.025
        end
        if ix==directionX and iy==directionY then score=score+1.5 end
        return score
    end

    local function scoreDirection(vx, vy, obstacles)
        local score = 0
        local maxX, maxY = Arena.width/2 - 9, Arena.height/2 - 9
        local speed = Player.speed / (vx ~= 0 and vy ~= 0 and math.sqrt(2) or 1)
        for _, t in ipairs(horizons) do
            local x = math.min(maxX, math.max(-maxX, Player.x + vx*speed*t))
            local y = math.min(maxY, math.max(-maxY, Player.y + vy*speed*t))
            local nearest = 1000
            for _, bullet in ipairs(obstacles) do
                -- Measure the clearance along the rotated sprite's own axes.
                local rx, ry = x - bullet.x - bullet.vx*t, y - bullet.y - bullet.vy*t
                local dx = math.max(0, math.abs(rx*bullet.cosine + ry*bullet.sine) - bullet.width)
                local dy = math.max(0, math.abs(ry*bullet.cosine - rx*bullet.sine) - bullet.height)
                local distance = dx*dx + dy*dy
                nearest = math.min(nearest, distance)
                score = score - bullet.weight*math.max(0,280-distance)*(1.3-t)
            end
            -- Stay off the rims: on Hard the curtains and petals enter there with
            -- no lead marks, so a soul pinned to a wall has nowhere left to go.
            score = score + math.min(500,nearest)*0.025
                - math.max(0,math.abs(x)-80)*0.15 - math.max(0,math.abs(y)-40)*0.15
        end
        if guideX then
            -- Lean towards the spot the duet's kit marks as safe.
            local t = 0.30
            local x = math.min(maxX, math.max(-maxX, Player.x + vx*speed*t))
            local y = math.min(maxY, math.max(-maxY, Player.y + vy*speed*t))
            score = score - 1.5*math.sqrt((x-guideX)^2 + (y-guideY)^2)
        end
        if vx==directionX and vy==directionY then score=score+1.5 end
        if vx==0 and vy==0 then score=score+0.05 end
        return score
    end

    -- The king's whole-box swing: his eye flashes the colour, and the stroke
    -- spares a heart that keeps moving (orange) or one that stands still (cyan).
    local function swingStroke()
        for _, item in ipairs(projectiles) do
            local p = item.bullet
            if p.isactive then
                local stroke = p.GetVar("barrierStroke")
                if stroke then return stroke end
            end
        end
    end

    function player.move()
        -- Read the visible attacks, then steer the SOUL with its current controls.
        if activeSoul=="blue" then
            -- The blue SOUL's platformer (Lua/Libraries/BluePlatforms.lua) is
            -- driven by the route search's own planner, which plays the
            -- platformer's physics a second ahead (Native/tools/route_platforms.lua,
            -- prepended to this file by CMake). The tutorial's trident needs no
            -- planner: the ordinary scoring below handles it.
            -- The wave has its own module table; read the platformer it runs.
            local wave = Wave[1]
            local loaded = wave and wave.package and wave.package.loaded
            local platforms = loaded and loaded["BluePlatforms"]
            local keys = RoutePlatforms and platforms and RoutePlatforms{lib = platforms}
            if keys then
                if keys:find("L") then Input.Left=2 end
                if keys:find("R") then Input.Right=2 end
                if keys:find("U") then Input.Up=2 end
                if keys:find("D") then Input.Down=2 end
                return
            end
        end
        if phaseTwoPattern=="afterimage" and not activeSoul then
            for _,item in ipairs(projectiles) do
                local p=item.bullet
                if p.isactive and item.name=="px" and p.sprite.alpha>0.08 then
                    local c=p.sprite.color32
                    if c[1]==102 and c[2]==207 and c[3]==238 then return end -- Let the blue ash settle.
                end
            end
        end
        if activeSoul=="cyan" then
            -- Dash once through each closing ring and into each pale front as it arrives.
            for _, item in ipairs(projectiles) do
                local p=item.bullet
                if p.isactive and p.GetVar("soulRule")=="cyan" and p.GetVar("danger") and not item.dashed then
                    if item.name=="asgore_phase2/strikes/seed0" then
                        Input[Player.x>0 and "Left" or "Right"]=2
                        Input.Confirm=1
                        for _, other in ipairs(projectiles) do
                            if other.name==item.name then other.dashed=true end
                        end
                        return
                    elseif item.name=="px" then
                        local horizontal=p.sprite.xscale>p.sprite.yscale
                        local distance=horizontal and p.y-Player.y or p.x-Player.x
                        if math.abs(distance)<28 then Input.Confirm=1; item.dashed=true; return end
                    end
                end
            end
            -- In phase 2.5 the heart stays cyan for the closing strikes: steer as usual.
        end
        local slideVX, slideVY = 0, 0
        if lastX then slideVX, slideVY = (Player.x-lastX)*60, (Player.y-lastY)*60 end
        lastX, lastY = Player.x, Player.y
        if activeSoul=="orange" then
            if Time.frameCount % 3 == 0 then
                local obstacles = visibleObstacles()
                local best = -math.huge
                for x=-1,1 do
                    for y=-1,1 do
                        local score = scoreSlide(x, y, obstacles, slideVX, slideVY)
                        if score > best then best, directionX, directionY = score, x, y end
                    end
                end
            end
            if directionX < 0 then Input.Left=2 elseif directionX > 0 then Input.Right=2 end
            if directionY < 0 then Input.Down=2 elseif directionY > 0 then Input.Up=2 end
            return
        end
        if activeSoul=="purple" then
            -- Ride the threads: steer along them with the ordinary scoring and
            -- hop to the thread that stays clearest of the pieces in view
            -- (the route search's thread policy, Native/tools/route_search.lua).
            local rails={}
            for _, item in ipairs(projectiles) do
                local p=item.bullet
                if p.isactive and item.name=="px" then
                    local c=p.sprite.color32
                    if (c[1]==108 and c[2]==48) or (c[1]==109 and c[2]==75) then rails[#rails+1]=p.y end
                end
            end
            local obstacles=visibleObstacles()
            local best, along=-math.huge, 0
            for x=-1,1 do
                local score=scoreDirection(x, 0, obstacles)
                if score>best then best, along=score, x end
            end
            if along<0 then Input.Left=2 elseif along>0 then Input.Right=2 end
            purpleLatch=math.max(0, purpleLatch-1)
            if #rails<2 or purpleLatch>0 then return end
            local bestRail, target=-math.huge, Player.y
            for _, y in ipairs(rails) do
                local score=-math.abs(y-Player.y)*0.4
                for _, t in ipairs(horizons) do score=score-danger(Player.x, y, t+0.12, obstacles) end
                if score>bestRail then bestRail, target=score, y end
            end
            if math.abs(target-Player.y)>6 then
                -- One hop per press; give it time to land before the next.
                Input[target>Player.y and "Up" or "Down"]=1
                purpleLatch=6
            end
            return
        end
        if activeSoul=="green" then
            -- Guard the side of the next contact. Every stem and trident on
            -- screen marks the side to guard (a yellow trident circles round
            -- and strikes from behind); otherwise face the edge where the
            -- attacker appeared during the wind-up.
            local side, soonest = guardSide, nil
            for _, item in ipairs(projectiles) do
                local p=item.bullet
                if p.isactive then
                    local at, guarded = p.GetVar("shieldAt"), p.GetVar("shieldSide")
                    if at and guarded and at>=Time.time-0.02 and (not soonest or at<soonest) then
                        side, soonest = guarded, at
                    end
                end
            end
            if side then Input[({"Right","Up","Left","Down"})[side]]=2 end
            return
        end
        if activeSoul=="yellow" then
            Input.Confirm=2
            -- The SOUL stays on for the closing strikes: line up under a bud
            -- only while no attack is close.
            local threat=false
            for _, item in ipairs(projectiles) do
                local p=item.bullet
                if p.isactive and p.GetVar("danger") and math.abs(p.x-Player.x)<40 and math.abs(p.y-Player.y)<40 then
                    threat=true
                    break
                end
            end
            if not threat then
                for i=#projectiles,1,-1 do
                    local item = projectiles[i]
                    local p = item.bullet
                    if item.name=="asgore_phase2/strikes/pod0" and p.isactive and p.sprite.alpha>0 then
                        local dx=p.x-Player.x
                        if math.abs(dx)>3 then Input[dx>0 and "Right" or "Left"]=2 end
                        break
                    end
                end
                return
            end
        end
        local stroke = swingStroke()
        if stroke == "still" then return end
        if Time.frameCount % 2 == 0 then
            -- The duet kit publishes where a red or yellow heart is safe
            -- (DuetKitGuide, made for the route bots); the scoring leans there.
            local wave = Wave[1]
            local guide = wave and wave.DuetKitGuide
            guideX, guideY = nil, nil
            if guide then guideX, guideY = guide() end
            local obstacles = visibleObstacles()
            local best, nextX, nextY = -math.huge, 0, 0
            for x=-1,1 do
                for y=-1,1 do
                    local score = scoreDirection(x, y, obstacles)
                    -- An orange swing spares only a moving heart.
                    if stroke == "move" and x == 0 and y == 0 then score = -math.huge end
                    if score > best then best, nextX, nextY = score, x, y end
                end
            end
            directionX, directionY = nextX, nextY
        end
        if directionX < 0 then Input.Left=2 elseif directionX > 0 then Input.Right=2 end
        if directionY < 0 then Input.Down=2 elseif directionY > 0 then Input.Up=2 end
    end

    return player
end
local dodgePlayer = route == "mixed" and not resumeAsgoreCheckpoint and makeDodgePlayer()
-- Phase 2.5 and the medley outgrew the dodge bot: the mixed route plays them
-- with asgore_phase_two_nohit's recorded routes (tests/asgore_duet_routes.lua,
-- prepended by CMake as SixRootsDuetRoutes), and the bot keeps the tutorial,
-- where it takes ordinary damage and the spells answer it. A duet without a
-- route falls back to the bot. A recording starts when its defense does.
local routeDrive, routedDefenses = nil, 0
local function recordedRoute()
    if not (dodgePlayer and SixRootsDuetRoutes and phaseTwoSoulsActive) then return nil end
    local ok, drive = pcall(SixRootsDuetRoutes.start, phaseTwoPattern, phaseTwoTarget, phaseTwoRepeat, campaignDifficulty or 3)
    return ok and drive or nil
end
local damageTaken = 0
local expectedHits, defenses, itemCount, tick = 0, 0, nil, coroutine.yield
local contacts, vessels, initialHP = {0, 0}, {}, {}
local signatures, cuesByRound = {}, {}
local activeWave, currentProjectiles, geometry, lastRound = nil, nil, nil, 0
local pattern, defendedTarget, aimedTarget
local names = {}
for _, deck in ipairs({baseDeck, soulDeck}) do
    for _, name in ipairs(deck) do names[name] = true end
end
local meterPressed = false
local finished, reachedMenu = false, false
local shieldX = 264
local intercepted = false
local plantedAt, endingSlash, lastSliceCel = nil, nil, -1
local cuts, dustSounds = 0, 0
local wounds = {"startled","bend1","bend2","bend3","buckled","torn","foldedLeft","flutter","stoop","struckLow"}
local fellOnKnees=false
local heardTurns, heardDad = {}, false
local trident, sawTilt, eyesShut, spokeBeforeDust
local lastRiseCel=0
local monologue, collapse, whiteout, lastCollapseFrame = 0, nil, nil, -1
local dustClearedAt, titleSoundEndsAt
local warPicture, memoryPortrait, memoryPages=nil,nil,0
local memoryPictures={
    "war_memory","war_memory","war_memory_cloak","war_memory_cloak","war_memory_cloak",
    "war_memory_call","war_memory_reunion","war_memory_passage","war_memory_barrier",
    "war_memory_barrier","war_memory_barrier","war_memory_barrier","war_memory_barrier"
}
local memoryFaces={"Asgore/young","WarMemory/nora","Asgore/young","WarMemory/nora","Asgore/young",
                   "WarMemory/mother","WarMemory/nora","Asgore/young","Asgore/young",
                   "WarMemory/asriel","Asgore/smiling","WarMemory/asriel","Asgore/smiling"}
local bodyCandidates, body, bloom, activeDodge = {}, nil, nil, nil
local blocked, buried, intendedTarget = 0, 0, nil
local lore = require("Libraries/AsgoreStatusText").sixSouls
local lastStatusRound, lastStatusLine
local spear = PhaseTwoSpear
local struck, stampPoses = {}, {}
local blueLift, blueStrike, blueRecovery
local startDialogue, makeText = EnemyDialogueStarting, CreateText
local playSound=Audio.PlaySound
function Audio.PlaySound(name,...)
    if name=="enemydust" and heardDad then
        assert(spokeBeforeDust and eyesShut and bloom.absx==shieldX and bloom.absy==228)
        dustSounds=dustSounds+1
    end
    return playSound(name,...)
end
function EnemyDialogueStarting()
    startDialogue()
    if not enemies[1].phaseTwoActive then return end
    local king, flower=enemies[1].currentdialogue,enemies[2].currentdialogue
    assert(#king+#flower<=1,"the two voices should take turns")
    -- Count only the turns that follow a confirmed strike; timeouts have their own quiet lines.
    if #king+#flower>0 and phaseTwoHits>0 and aimedTarget then heardTurns[phaseTwoHits]=true end
end
function CreateText(content,...)
    if type(content)=="string" then
        assert(not content:find("Фаза 2.5",1,true) and not content:find("Phase 2.5",1,true))
    end
    if warPicture then
        assert(warPicture.isactive and whiteout.alpha==0 and not titleSoundEndsAt,
               "wartime dialogue must be visible between the collapse and the title sound")
        memoryPages=memoryPages+1
        local art=memoryPictures[memoryPages]
        assert(warPicture.spritename=="asgore_phase2/ending/"..art,"wrong illustration for the wartime dialogue")
        local face=memoryFaces[memoryPages]
        assert(memoryPortrait.alpha==1 and memoryPortrait.spritename=="Mugshots/"..face, "wrong memory portrait")
        local voice=face=="WarMemory/asriel" and "v_asriel_memory" or face:match("^Asgore/") and enemies[1].voice or "monsterfont"
        assert(content:find("[voice:"..voice.."]",1,true), "wrong memory voice")
        assert(not content:find("Азгор",1,true) and not content:find("Asgore",1,true), "unexpected king nameplate")
        local text=makeText(content,...)
        assert(text.GetTextWidth()*0.8<=420 and text.GetTextHeight()*0.8<=110,
               "wartime dialogue overflowed its window")
        return text
    end
    if intercepted and type(content)=="string" then
        assert(not content:find("[voice:uifont]",1,true),"the captive souls spoke during the ending")
        if content:find("Папа.",1,true) or content:find("Dad.",1,true) then
            assert(bloom.isactive and enemies[2].hp>0 and cuts==#wounds)
            assert(content:find("[voice:v_asriel_memory]",1,true) and not heardDad)
            assert(body.spritename=="asgore_phase2/ending/recognize")
            assert(bloom.spritename=="asgore_phase2/ending/lastLook")
            heardDad=true
        elseif heardDad and bloom.isactive then
            assert(content:find("[voice:"..enemies[1].voice.."]",1,true))
            spokeBeforeDust=true
        elseif heardDad then
            assert(dustSounds==1 and enemies[2].hp==0)
            monologue=monologue+1
            assert(content:find("[voice:"..enemies[1].voice.."]",1,true))
            local pose=monologue<=2 and "ending/bow" or "ending/standing"
            assert(body.spritename=="asgore_phase2/"..pose,"wrong pose during the king's last words")
        end
    end
    return makeText(content,...)
end
function PhaseTwoSpear(action, seconds, style)
    spear(action, seconds, style)
    if action == "release" then
        assert(body and body.spritename == "asgore_phase2/groundstrike/stamp24",
               "The ferrule must meet the floor on projectile release")
        struck[style]=true
    end
end
local function watchOffense()
    local name=body.spritename
    local drive=tonumber(name:match("^asgore_phase2/attacks/drive(%d+)$"))
    if drive and activeSoul=="blue" then
        assert(body.absx==61 and body.absy==232, "blue drive shifted the king's feet")
        if drive>=8 and drive<=16 then blueLift=true end
        if drive>=24 and drive<=52 then blueStrike=true end
        if drive>=57 and drive<=78 then blueRecovery=true end
    end
    local series, frame=name:match("^asgore_phase2/groundstrike/(%a+)(%d+)$")
    if not series then return end
    frame=tonumber(frame)
    if series=="again" then
        if frame>=6 and frame<=10 then stampPoses.second=true end
    elseif frame>=14 and frame<=19 then stampPoses.raised=true
    elseif frame>=26 and frame<=32 then stampPoses.braced=true
    elseif frame>=40 and frame<=47 then stampPoses.settled=true end
end

local function kingIdle(name)
    return name == "asgore_phase2/poses/013" or name:match("^asgore_phase2/idle/king")
end
local faceLayer, seenExpressions = nil, {}
local faceOffsets = {flower={0,0},flowerRight={4,2},flowerBlink={4,2},flowerTip={6,0},
                     flowerLeft={-4,0},flowerDip={-2,-2},flowerWaryRest={2,-2},flowerWaryLean={6,-4},
                     flowerWaryLow={8,-6},flowerWaryBlink={8,-6}}
local function flowerIdle(name)
    return name == "asgore_phase2/flower" or name == "asgore_phase2/flower_blink"
           or name:match("^asgore_phase2/idle/flower")
end

function CreateSprite(name, ...)
    local sprite = createSprite(name, ...)
    if name=="asgore_phase2/faces/watch_rest" then faceLayer=sprite end
    if name=="asgore_phase2/collapse/00" then
        assert(monologue==4 and not phaseTwoRuinsReady)
        collapse=sprite
    elseif name=="asgore_phase2/ending/trident" then
        assert(not trident and cuts==4)
        trident=sprite
    elseif name=="asgore_phase2/ending/war_memory" then
        assert(whiteout.alpha==1 and lastCollapseFrame==95)
        warPicture=sprite
    elseif name=="Mugshots/Asgore/young" then
        memoryPortrait=sprite
    elseif collapse and not whiteout and name=="px" then
        whiteout=sprite
    end
    if reachedMenu and GetCurrentState()=="ASGORESOULS" and name=="UI/Battle/spr_slice_o_0" then
        assert(cuts<#wounds and plantedAt and Time.time-plantedAt>=0.20,
               "the final blade arrived before Flowey took his stand")
        if endingSlash then
            assert(not endingSlash.isactive and lastSliceCel==5)
            assert(bloom.spritename=="asgore_phase2/ending/"..wounds[cuts],"previous cut left the wrong pose")
            if cuts>=4 then
                assert(fellOnKnees and body.spritename=="asgore_phase2/ending/stunnedKneel",
                       "Asgore must be on his knees while the strikes continue")
            end
        end
        assert(bloom.isactive and bloom.alpha==1 and bloom.absx==shieldX and bloom.absy==228 and enemies[2].hp>0)
        cuts,lastSliceCel=cuts+1,-1
        intercepted = true
        endingSlash = sprite
    end
    if name:match("^asgore_phase2/capsules/%d%d%d$") then vessels[name] = sprite end
    if name == "empty" or name:match("^asgore_phase2/poses/") or kingIdle(name) then
        bodyCandidates[#bodyCandidates+1] = sprite
    end
    if flowerIdle(name) then bloom = sprite end
    return sprite
end

function PhaseTwoDodge(target)
    -- Only a press on the meter scores, and only against the duet's own actor.
    assert(meterPressed and GetCurrentState() == "ATTACKING",
           "a strike scored without a press on the attack meter")
    assert(target == intendedTarget and not activeDodge,
           "wrong actor defended, defended twice, or defended against a timed-out meter")
    meterPressed = false
    activeDodge = {target=target, x=body.absx, y=body.absy, ground=bloom.absy, at=Time.time, raised=0}
    aimedTarget = target
    return dodge(target)
end

local function watchDefensePose()
    local defense = activeDodge
    if not defense then return end
    assert(Time.time - defense.at < 2, "actor never recovered from the player's strike")
    if defense.target == "king" then
        assert(body.absx == defense.x and body.absy == defense.y, "Asgore's feet moved during his guard")
        local pose = body.spritename:match("^asgore_phase2/guard/(.+)$")
        if pose == "raise1" then defense.raised = math.max(defense.raised,1) end
        if pose == "raise2" then
            assert(defense.raised >= 1, "second guard cel skipped the initial lift")
            defense.raised = 2
        end
        if pose == "brace" then
            assert(defense.raised == 2, "Asgore snapped straight into the block")
            defense.braced = true
        end
        if pose == "recoil" then
            assert(defense.contact, "trident recoiled before the blade made contact")
            defense.recoiled = true
        end
        if defense.recoiled and kingIdle(body.spritename) then
            blocked, activeDodge = blocked + 1, nil
        end
    else
        if bloom.spritename:match("^asgore_phase2/burrow/") then defense.dug = true end
        if not defense.contact and bloom.alpha == 0 then defense.hidden = true end
        if defense.hidden and not defense.contact then
            assert(bloom.alpha == 0, "Flowey reappeared during the player's swing")
        end
        if defense.contact and bloom.spritename == "asgore_phase2/burrow/peek" and bloom.alpha > 0 then
            defense.emerged = true
        end
        if defense.contact and flowerIdle(bloom.spritename) and bloom.alpha == 1 and bloom.absy == defense.ground then
            assert(defense.emerged, "Flowey snapped from underground straight into idle")
            buried, activeDodge = buried + 1, nil
        end
    end
end

function PhaseTwoDefenseImpact(target)
    local defense = assert(activeDodge, "impact fired without a confirmed attack")
    assert(target == defense.target and not defense.contact, "strike resolved on the wrong actor or twice")
    watchDefensePose()
    if target == "king" then
        assert(defense.braced and body.spritename == "asgore_phase2/guard/brace",
               "the player blade reached Asgore before his trident was braced")
        -- The last blade cel is 26x110. Its bottom two opaque pixels sit
        -- 2.5 px left and 9.5 px below the native slash anchor.
        local enemy = enemies[1]
        local anchor = enemy.monstersprite
        local x = anchor.absx + (0.5-anchor.xpivot)*anchor.width*anchor.xscale + enemy.__utprSliceX - 2.5
        local y = anchor.absy + (0.5-anchor.ypivot)*anchor.height*anchor.yscale + enemy.__utprSliceY - 9.5
        local column = math.floor((x-body.absx)/body.xscale + body.xpivot*body.width)
        local row = math.floor((body.absy-y)/body.yscale + (1-body.ypivot)*body.height)
        -- The exposed shaft slopes from row 121.5 at column 80 to 127.9 at 110.
        local shaftRow = 121.5 + (column - 80) * (6.4/30)
        assert(column >= 76 and column <= 110 and math.abs(row-shaftRow) <= 1.6,
               "the native blade tip missed the shaft in the brace sprite")
    else
        local flowerTop = bloom.absy + (1 - bloom.ypivot) * bloom.height * math.abs(bloom.yscale)
        assert(defense.dug and (bloom.alpha == 0 or flowerTop <= defense.ground),
               "visible flower pixels remained above the soil when the blade struck")
    end
    defense.contact = true
    return impact(target)
end

local phaseCue = PhaseTwoCue
function PhaseTwoCue(action, seconds)
    if action=="shieldFlower" then guardSide=seconds
    elseif action=="shieldEnd" then guardSide=nil end
    local cues = cuesByRound[phaseTwoRound] or {}
    cuesByRound[phaseTwoRound] = cues
    cues[#cues+1] = action
    return phaseCue(action, seconds)
end

local function checkActors()
    assert(#enemies == 2, "both opponents must be present in phase two")
    for i = 1, 2 do
        initialHP[i] = initialHP[i] or enemies[i].hp
        assert(enemies[i].hp == initialHP[i] and initialHP[i] > 0, "target suffered HP damage: " .. i)
    end
    local count = 0
    for _, glass in pairs(vessels) do
        assert(glass.isactive and glass.alpha == 1, "a SOUL vessel was lost after a strike")
        count = count + 1
    end
    assert(count == 6, "all six captive SOULs must remain visible")
end

local function checkMenuStatus()
    if phaseTwoRound == lastStatusRound then return end
    local group = lore[1]
    for _, candidate in ipairs(lore) do
        if candidate.from <= phaseTwoHits then group = candidate end
    end
    local language = GetLanguage() == "ru" and 1 or 2
    local found = false
    for _, line in ipairs(group.lines) do
        if encountertext == "[font:uidialog]" .. line[language] then found = true; break end
    end
    assert(found, "the menu did not show a localized lore line for this stage of the fight")
    assert(encountertext ~= lastStatusLine, "the same status line was shown on consecutive turns")
    lastStatusRound, lastStatusLine = phaseTwoRound, encountertext
end

local function recordWave()
    if not activeWave then return end
    assert(#currentProjectiles > 0, "no attack projectiles in " .. pattern)
    assert(not activeSoul, "soul controls outlived their attack")
    local seen = soulsByRound[lastRound]
    if geometry.souls then
        for _, color in ipairs(assert(fightSouls[pattern], "no SOUL list for "..pattern)) do
            assert(seen and seen[color], pattern.." never called its "..color.." soul")
        end
    elseif lessonSouls[pattern] then
        -- Every play of a lesson duet lends its SOUL again, not only the first.
        local expected=lessonSouls[pattern][1]
        assert(seen and seen.order[1]==expected, pattern.." never lent its "..expected.." soul")
    else
        assert(not seen, pattern.." called an unexpected introductory SOUL")
    end
    if geometry.testCorner then
        assert(geometry.cornerHit, pattern.." could be waited out in the corner")
    end
    local partner = defendedTarget=="king" and "flower" or "king"
    local cues = assert(cuesByRound[lastRound], pattern .. " has no actor cues")
    assert(cues[1]==partner, pattern .. " opened with the wrong actor: " .. tostring(cues[1]))
    local choreography = "," .. table.concat(cues, ",") .. ","
    -- Both partners take part in every duet: each has a cue of its own, or
    -- they strike together on a "duet" cue.
    local function acts(actor)
        return choreography:find(","..actor..",",1,true) or choreography:find(",duet,",1,true)
    end
    assert(acts("king") and (acts("flower") or choreography:find(",burrow,",1,true)),
           pattern .. " was not played by both partners: " .. choreography)
    -- Different aim coordinates, seed counts and windup lengths must not turn
    -- the same sequence of projectile types into two distinct patterns.
    local signature = table.concat(currentProjectiles, "|")
    local key = (geometry.souls and "2.5/" or "2.0/") .. pattern
    if signatures[key] then
        -- A miss brings the same duet back with the same target: it must play
        -- the same attacks again, so it can be learned.
        assert(signatures[key] == signature, pattern .. " changed between two plays of the same duet")
    else
        for other, played in pairs(signatures) do
            local standIn = geometry.souls and (placeholders[pattern] or placeholders[other:match("^2.5/(.+)$") or ""])
            -- The two platformer duets draw their vines as sprites, so their
            -- projectiles (roots and the trident) read alike although the vines
            -- play differently (scythes sinks and flips, canopy is a belt).
            local bothPlatformers = geometry.souls and platformerDuets[pattern]
                                    and platformerDuets[other:match("^2.5/(.+)$") or ""]
            assert(standIn or bothPlatformers or signature ~= played, pattern .. " duplicates the attack played by " .. other)
        end
        signatures[key] = signature
    end
    activeWave = nil
end

local function observeDefense()
    local wave = assert(Wave[1])
    if activeWave == wave then return end
    recordWave()
    assert(wave.scriptname == "ASGORE_phase2_sixroots" and (names[phaseTwoPattern] or phaseTwoPattern=="finale"))
    assert(phaseTwoRound == lastRound + 1, "defense counter skipped or repeated a turn")
    lastRound = phaseTwoRound
    assert(phaseTwoHits == expectedHits, "a missed or unconfirmed strike advanced the counter")
    if expectedHits == winningHits then
        assert(phaseTwoFinalDefense and phaseTwoPattern=="finale")
        defendedTarget = assert(aimedTarget, "the final defense started without a confirmed strike")
    else
        -- The duet was chosen by the hits before this turn's strike, if any.
        local duet, target, index, souls = expectedDuet(aimedTarget and expectedHits - 1 or expectedHits)
        assert(phaseTwoSoulsActive == souls, "the threshold strike changed the defense already selected")
        assert(not phaseTwoFinalDefense and phaseTwoPattern == duet and phaseTwoDuetIndex == index,
               ("wrong duet at defense %d: %s/%s, expected %s/%d"):format(lastRound, tostring(phaseTwoPattern),
               tostring(phaseTwoDuetIndex), duet, index))
        assert(not aimedTarget or aimedTarget == target, "the strike landed on the partner of the duet's target")
        defendedTarget = target
    end
    assert(phaseTwoTarget==defendedTarget, "FIGHT target or non-attack turn diverged from the played duet")
    defenses = defenses + 1
    activeWave, currentProjectiles, pattern, geometry = wave, {}, phaseTwoPattern,
        {souls=phaseTwoSoulsActive}
    geometry.testCorner = route == "misses" and (pattern == "volley" or pattern == "scythes")
    -- Wait out the timed-out play in a left corner and the struck play in a
    -- right one; the top corners in phase 2.0 and the bottom ones in 2.5.
    geometry.corner = {aimedTarget and "Right" or "Left", phaseTwoSoulsActive and "Down" or "Up"}
    if dodgePlayer then
        assert(not Player.debugInvincible, "movement replay must take ordinary collision damage")
        routeDrive = recordedRoute()
        if routeDrive then
            -- The recordings were made without the stagger of a central strike.
            assert(not phaseTwoStagger, "a staggered strike would shift the recorded route")
            routedDefenses = routedDefenses + 1
        end
        dodgePlayer.reset()
        local absolute=wave.CreateProjectileAbs
        wave.CreateProjectileAbs=function(name,x,y,layer)
            local p=absolute(name,x,y,layer)
            dodgePlayer.observe(p,name,p.x,p.y,layer)
            return p
        end
        local hit = wave.OnHit
        wave.OnHit = function(bullet)
            local before = Player.hp
            hit(bullet)
            damageTaken = damageTaken + math.max(0, before - Player.hp)
        end
    elseif geometry.testCorner then
        wave.OnHit = function(bullet)
            if bullet.GetVar("danger") and math.abs(Player.x)>Arena.currentwidth/2-16
                and math.abs(Player.y)>Arena.currentheight/2-14 then
                geometry.cornerHit = true
            end
        end
    else
        -- The misses route checks the duets and the meter, not the dodging.
        wave.OnHit = function() end
    end
    local spawn = wave.CreateProjectile
    wave.CreateProjectile = function(name, x, y, ...)
        local p = spawn(name, x, y, ...)
        if dodgePlayer then dodgePlayer.observe(p, name, x, y, select(1,...)) end
        if name ~= "px" and currentProjectiles[#currentProjectiles] ~= name then
            currentProjectiles[#currentProjectiles+1] = name
        end
        return p
    end
end

local function press(key)
    Input[key] = 1
    tick()
    tick()
end

local function waitFor(state)
    local limit = Time.frameCount + 3500
    while GetCurrentState() ~= state do
        assert(Time.frameCount < limit, "waiting for "..state.." from "..GetCurrentState())
        local current = GetCurrentState()
        if current == "ENEMYDIALOGUE" or current == "DIALOGRESULT" or current == "ASGORESOULS" then
            Input.Confirm = Time.frameCount % 2
        end
        tick()
    end
end

local function chooseButton(button)
    waitFor("ACTIONSELECT")
    aimedTarget, meterPressed = nil, false
    local steps = 0
    while UI.GetCurrentButton() ~= button do
        assert(steps < 4, "button unavailable: " .. button)
        press("Right")
        steps = steps + 1
    end
    press("Confirm")
end

-- Choose FIGHT and press the meter after `at` frames, or let it time out.
-- The player never picks the actor: the duet the menu prepared decides it.
local function attack(at)
    waitFor("ACTIONSELECT")
    local duet, target, index, souls = expectedDuet(expectedHits)
    assert(phaseTwoPattern == duet and phaseTwoDuetIndex == index and phaseTwoSoulsActive == souls,
           ("the menu prepared %s/%s after %d hits, expected %s/%d"):format(tostring(phaseTwoPattern),
           tostring(phaseTwoDuetIndex), expectedHits, duet, index))
    assert(phaseTwoTarget == target, duet .. " should always be struck at the " .. target)
    intendedTarget = at and target or nil
    chooseButton("FIGHT")
    -- Update fails the replay if the target selector ever opens.
    waitFor("ATTACKING")
    assert(phaseTwoHits == expectedHits and not activeDodge, "FIGHT scored before the meter was pressed")
    if at then
        for _ = 1, at do tick() end
        local slot = target == "king" and 1 or 2
        contacts[slot] = contacts[slot] + 1
        expectedHits = expectedHits + 1
        meterPressed = true
        press("Confirm")
    end
end

local replay = coroutine.create(function()
    waitFor("ACTIONSELECT")
    reachedMenu = true
    assert(phaseTwoHits == 0 and UI.actbtn.alpha == 0 and not phaseTwoSoulsActive)
    for _, candidate in ipairs(bodyCandidates) do
        if candidate.isactive and kingIdle(candidate.spritename) then body = candidate end
    end
    assert(body and bloom, "missing a visible battle actor")
    checkActors()

    if route == "mixed" then
        local x,y,flowerX,ground=body.absx,body.absy,bloom.absx,bloom.absy
        local kingFrame,flowerFrame=body.spritename,bloom.spritename
        local kingMoved,flowerMoved=false,false
        for _=1,240 do
            tick()
            assert(kingIdle(body.spritename) and flowerIdle(bloom.spritename), "unexpected attack during menu idle")
            assert(body.absx==x and body.absy==y and bloom.absx==flowerX and bloom.absy==ground,
                   "idle lifted an actor from its footprint")
            kingMoved=kingMoved or body.spritename~=kingFrame
            flowerMoved=flowerMoved or bloom.spritename~=flowerFrame
        end
        assert(kingMoved and flowerMoved, "one of the menu actors had no idle animation")
    end

    if route == "mixed" then
        -- A timeout, an item and inspecting HATE all leave the hit counter
        -- alone, so the first duet plays three times before the first hit.
        chooseButton("HATE")
        waitFor("ASGOREMAGIC")
        press("Confirm")
        waitFor("ASGORESPELL")
        press("Cancel")
        waitFor("ASGOREMAGIC")
        press("Cancel")
        waitFor("ACTIONSELECT")
        assert(phaseTwoHits == 0 and defenses == 0)
        attack(nil)
        waitFor("DEFENDING")
        waitFor("ACTIONSELECT")
        assert(phaseTwoHits == 0 and defenses == 1)
        itemCount = Inventory.ItemCount
        chooseButton("ITEM")
        waitFor("ITEMMENU")
        press("Confirm")
        waitFor("DEFENDING")
        waitFor("ACTIONSELECT")
        assert(phaseTwoHits == 0 and defenses == 2 and Inventory.ItemCount == itemCount - 1)
    end
    -- Hard is harsher, not longer: the goal is the same on every difficulty.
    assert(campaignDifficulty == 3 and PhaseTwoHitGoal() == winningHits,
           ("phase two should run on Hard with %d strikes, not %d"):format(winningHits, PhaseTwoHitGoal()))
    for hit = 1, winningHits do
        if route == "misses" then
            -- Let the meter run out: no hit, no guard or burrow, and the same
            -- duet with the same target is prepared again.
            local before, guards, burrows = defenses, blocked, buried
            attack(nil)
            waitFor("DEFENDING")
            waitFor("ACTIONSELECT")
            assert(phaseTwoHits == hit - 1 and defenses == before + 1, "a timed-out meter scored a hit")
            assert(blocked == guards and buried == burrows and not activeDodge, "a timed-out meter triggered a defense")
            checkActors()
        elseif route == "mixed" then
            -- Spells are found by id: base magic is page 1, root magic page 2.
            local function spellSlot(id)
                for page = 1, 2 do
                    for index, option in ipairs(AsgoreMagicOptions(page)) do
                        if option.id == id then return page, index, option end
                    end
                end
            end
            local function ready(id)
                local _, _, option = spellSlot(id)
                return option and option.available
            end
            local spell
            local eroded = Player.maxhp <= 85
            -- Fire and roots wear down max HP, and Heal (the whole bar) is the
            -- only spell that restores it: once max HP has worn down, save for it.
            if (eroded or Player.hp <= Player.maxhp / 2) and ready("heal") then spell = "heal"
            elseif Player.hp <= Player.maxhp * 0.45 and ready("mend") then spell = "mend"
            -- Armor cuts every hit to a third for six turns: keep it up while
            -- the bar is not being saved for Heal.
            elseif not eroded and ready("armor") then spell = "armor"
            elseif not eroded and Player.hp <= Player.maxhp - 8 and ready("mend") then spell = "mend"
            elseif not eroded and ready("sap") and Player.hp <= Player.maxhp - 12 then
                -- Sap heals during a clean defense.
                spell = "sap"
            end
            if dodgePlayer and spell then
                chooseButton("HATE")
                waitFor("ASGOREMAGIC")
                -- The menu opens on root magic, two spells to a row; base magic
                -- is a page away.
                local page, index = spellSlot(spell)
                if page == 1 then press("Menu") end
                for _ = 1, math.floor((index - 1) / 2) do press("Down") end
                if index % 2 == 0 then press("Right") end
                press("Confirm")
                waitFor("ASGORESPELL")
                press("Confirm")
                waitFor("ACTIONSELECT")
            end
        end
        -- Both an early, deliberately pressed strike and a central strike count.
        -- Where the mixed route replays a recording it strikes as the
        -- recording did, off-centre, so the duet starts without a stagger.
        local at = hit % 3 == 1 and 2 or (hit % 3 == 2 and 26 or 34)
        if dodgePlayer and SixRootsDuetRoutes and hit > soulThreshold then at = 10 end
        attack(at)
        waitFor("DEFENDING")
        assert(phaseTwoSoulsActive==(hit>soulThreshold), "the threshold strike changed the defense already selected")
        if hit < winningHits then
            waitFor("ACTIONSELECT")
            assert(phaseTwoHits == hit)
            assert(phaseTwoSoulsActive==(hit>=soulThreshold), "wrong phase on return to the menu")
            if hit==soulThreshold then
                for _=1,36 do tick() end
                assert(body.spritename:match("/kingTired%d+$") and bloom.spritename:match("/flowerWary"),
                       "both actors should change stance when the souls join")
            end
            checkActors()
        end
    end
    waitFor("ASGORESOULS")
    local openingCels={}
    for _=1,240 do
        tick()
        assert(bloom.absx==170 and bloom.absy==228 and kingIdle(body.spritename))
        openingCels[body.spritename]=true
    end
    local count=0
    for _ in pairs(openingCels) do count=count+1 end
    assert(count>=48,"Asgore stopped breathing while the opening caption was held")
    local endingLimit = Time.frameCount + 30000
    while GetCurrentState() ~= "DONE" do
        assert(Time.frameCount < endingLimit, "ending did not finish")
        assert(GetCurrentState() ~= "DEFENDING" and GetCurrentState() ~= "ACTIONSELECT", "extra turn after the finishing blow")
        Input.Confirm = Time.frameCount % 2
        tick()
    end
end)

function Update()
    for _, key in ipairs({"Confirm","Cancel","Menu","Left","Right","Up","Down"}) do rawset(Input,key,0) end
    local state = GetCurrentState()
    -- The duet already names the actor, so phase two never shows the target selector.
    assert(not (enemies[1].phaseTwoActive and state == "ENEMYSELECT"), "FIGHT opened target selection in phase two")
    if faceLayer and faceLayer.isactive and faceLayer.alpha>0 and state=="ENEMYDIALOGUE" then
        local offset=faceOffsets[bloom.spritename:match("([^/]+)$")]
        assert(offset and bloom.alpha==1,"expression visible on a hidden or wounded flower")
        assert(faceLayer.absx==bloom.absx+offset[1] and faceLayer.absy==bloom.absy+offset[2],
               "expression slipped off Flowey's face")
        local mood, frame=faceLayer.spritename:match("/faces/(%a+)_(%a+)$")
        seenExpressions[mood]=true
        seenExpressions[frame]=true
    end
    if state=="ASGORESOULS" and collapse then
        local frame=tonumber(collapse.spritename:match("/(%d+)$"))
        assert(frame==lastCollapseFrame or frame==lastCollapseFrame+1,"skipped collapse frame")
        assert(collapse.width*collapse.xscale==640 and collapse.height*collapse.yscale==480
               and collapse.absx==320 and collapse.absy==240 and collapse.xpivot==0.5 and collapse.ypivot==0.5,
               "the entire collapsing hall must stay in frame")
        lastCollapseFrame=frame
        if whiteout.alpha==1 then dustClearedAt=dustClearedAt or Time.time end
        if not titleSoundEndsAt and NewAudio.GetAudioName("src")=="sound:intro_noise" then
            assert(memoryPages==#memoryPictures and not warPicture.isactive and whiteout.alpha==1)
            assert(dustClearedAt and Time.time-dustClearedAt>=1, "title sound started before the pause")
            titleSoundEndsAt=Time.time+NewAudio.GetTotalTime("src")
        end
    end
    if reachedMenu and state=="ASGORESOULS" and bloom.isactive then
        if not intercepted then
            assert(bloom.absy<=228,"Flowey left the floor before shielding Asgore")
            if bloom.absx>170 and bloom.absx<shieldX then assert(bloom.alpha==0,"visible flower crossed the floor") end
            if bloom.absx==shieldX and bloom.absy==228 then plantedAt=plantedAt or Time.time end
        elseif endingSlash.isactive then
            if body.spritename=="asgore_phase2/ending/impactKnees" then
                assert(cuts==4)
                fellOnKnees=true
            end
            local cel=tonumber(endingSlash.spritename:match("spr_slice_o_(%d+)$"))
            if cel then
                assert(cel==lastSliceCel or cel==lastSliceCel+1,"skipped or looped the player's finishing slash")
                lastSliceCel=cel
            end
            assert(bloom.absx==shieldX and bloom.absy==228,"Flowey moved out of the finishing slash")
        else
            assert(lastSliceCel==5,"incomplete player slash")
            assert(bloom.absx==shieldX and bloom.absy==228,"Flowey left the floor")
            if bloom.spritename=="asgore_phase2/ending/eyesShut" then eyesShut=true end
        end
    end
    if trident then
        if trident.rotation>1 and trident.rotation<80 then sawTilt=true end
        if heardDad then assert(math.abs(trident.rotation-90)<0.001,"dropped trident stood upright again") end
        local cel=tonumber(body.spritename:match("^asgore_phase2/ending/rise/(%d+)$"))
        if cel then
            assert(monologue==2 and (cel==lastRiseCel or cel==lastRiseCel+1), "skipped or reversed a get-up cel")
            assert(body.xpivot==0 and body.ypivot==0 and body.absx==173 and body.absy==232
                   and trident.absx==486 and trident.absy==232, "the king or his fallen trident slid during the rise")
            lastRiseCel=cel
        end
    end
    if state == "DEFENDING" then
        observeDefense()
        watchOffense()
    else recordWave() end
    if reachedMenu and (state == "ATTACKING" or state == "ACTIONSELECT" or state == "DEFENDING") then checkActors() end
    if reachedMenu and state == "ACTIONSELECT" then checkMenuStatus() end
    watchDefensePose()
    if coroutine.status(replay) ~= "dead" then
        local ok, err = coroutine.resume(replay)
        assert(ok, debug.traceback(replay,err))
    end
    if dodgePlayer and state == "DEFENDING" then
        if routeDrive then routeDrive() else dodgePlayer.move() end
    end
    if state == "DEFENDING" and geometry.testCorner then
        Input[geometry.corner[1]] = 2
        Input[geometry.corner[2]] = 2
    end
    update()
end

local beforeDeath = BeforeDeath
function BeforeDeath()
    beforeDeath()
    error(("movement replay died in defense %d (%s)"):format(defenses, tostring(pattern)))
end

function EnteringState(next, old)
    -- The driver mashes Confirm through cinematics and dialogue. Drop the
    -- press on the frame the menu opens, so it cannot also choose FIGHT.
    if next == "ACTIONSELECT" then rawset(Input, "Confirm", 0) end
    transition(next, old)
    if next ~= "DONE" or finished then return end
    finished = true
    assert(phaseTwoHits == winningHits and expectedHits == winningHits)
    -- The mixed route adds a timeout and an item; the misses route a timeout before every hit.
    local extraDefenses = route == "mixed" and 2 or winningHits
    local expectedDefenses = winningHits + extraDefenses
    assert(defenses == expectedDefenses, "missed defense or extra defense at the ending")
    -- One strike per duet at its fixed target, and the last at concord's again.
    local expectedAsgore = 0
    for _, duet in ipairs(baseDeck) do expectedAsgore = expectedAsgore + (baseTargets[duet] == "king" and 1 or 0) end
    for _, duet in ipairs(soulDeck) do expectedAsgore = expectedAsgore + (soulTargets[duet] == "king" and 1 or 0) end
    if soulTargets[soulDeck[#soulDeck]] == "king" then expectedAsgore = expectedAsgore + 1 end
    assert(contacts[1] == expectedAsgore and contacts[2] == winningHits-expectedAsgore)
    assert(blocked == contacts[1] and buried == contacts[2], "a counted defense never returned to idle")
    local variants = 0
    for _, name in ipairs(baseDeck) do
        assert(signatures["2.0/"..name], "missing tutorial duet " .. name)
        variants = variants + 1
    end
    for _, name in ipairs(soulDeck) do
        assert(signatures["2.5/"..name], "missing late duet " .. name)
        variants = variants + 1
    end
    -- The tutorial teaches every SOUL that phase 2.5 combines.
    for _, color in ipairs({"orange", "purple", "cyan", "blue", "green", "yellow"}) do
        assert(tutorialSouls[color], "the phase 2.0 tutorial never lent the " .. color .. " SOUL")
    end
    -- The diagonal cuts are only in duets the fight no longer plays.
    for _, style in ipairs({"thrustLeft", "thrustRight", "drive"}) do
        assert(struck[style], "missing staff strike for "..style)
    end
    -- The shorter repeated tap belongs to the diagonal cut, which no played duet uses.
    assert(stampPoses.raised and stampPoses.braced and stampPoses.settled, "expected a full floor strike")
    assert(blueLift and blueStrike and blueRecovery, "missing tracked-trident pose during the blue SOUL")
    assert(intercepted and sawTilt and heardDad and spokeBeforeDust and dustSounds==1)
    assert(enemies[1].hp == initialHP[1] and body.isactive, "Asgore was lost during the ending")
    assert(enemies[2].hp == 0 and not bloom.isactive, "Flowey did not turn to dust")
    for i=1,winningHits-1 do assert(heardTurns[i],"missing dialogue before defense "..i) end
    for _,expression in ipairs({"smirk","watch","glare","grin","afraid","rest","accent"}) do
        assert(seenExpressions[expression], "missing visible Flowey expression: "..expression)
    end
    -- The king and Flowey speak once more before the final medley.
    assert(heardTurns[winningHits] and monologue==4 and lastRiseCel==12 and lastCollapseFrame==95)
    assert(titleSoundEndsAt and Time.time-titleSoundEndsAt>=0.6, "garden opened before the title sound died away")
    assert(whiteout and whiteout.alpha==1 and phaseTwoRuinsReady,"ruins must be requested under a white frame")
    if dodgePlayer then
        assert(Player.hp > 0, "ordinary controls failed to survive all target variants")
        print(("vulnerable movement replay: %d damage over %d defenses, %d on recorded routes"):format(
              damageTaken, defenses, routedDefenses))
    end
    print(("%d confirmed hits: %s, %d/%d, %d distinct duets, final defense completed"):format(
          expectedHits, route, contacts[1], contacts[2], variants))
end
