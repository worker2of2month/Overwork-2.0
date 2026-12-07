-- Replay the real attack meter and target selection. Keep the two uninterrupted
-- single-target routes separate from the mixed route that exercises the menus.
if not resumeAsgoreCheckpoint then phaseTwoPractice = true end
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
-- Replays test dodging only; Chara's first-time SOUL explanations would pause them.
require("Libraries/SoulLessons").skipAll()

local update, transition, createSprite = Update, EnteringState, CreateSprite
local dodge, impact = PhaseTwoDodge, PhaseTwoDefenseImpact
local route = phaseTwoTestTarget or "mixed"
-- Without a saved difficulty the fight runs on Hard, whose phase two takes 30 strikes.
local winningHits = 30
local baseDeck = {"roots","ring","echo","hedge","switchback","bloom","afterimage","iris","volley","vents","fuse","scythes","weave"}
local soulDeck = {"echo","hedge","switchback","bloom","scythes","iris","volley","vents","fuse","roots","ring","afterimage","weave"}
local soulStart
local activeSoul, soulsByRound = nil, {}
local guardSide
local showSoulCue = PhaseTwoSoulCue
function PhaseTwoSoulCue(color)
    if color == "clear" then
        activeSoul = nil
    else
        if not phaseTwoSoulsActive then
            -- Phase 2.0 lends one SOUL in six duets of its first lap.
            local opening = {[2]="orange", [4]="purple", [5]="cyan", [6]="yellow", [8]="blue", [9]="green"}
            assert(opening[phaseTwoRound]==color,
                   ("unexpected %s SOUL in phase 2.0 round %d"):format(color, phaseTwoRound))
        end
        activeSoul = color
        local seen = soulsByRound[phaseTwoRound] or {}
        seen[color] = true
        soulsByRound[phaseTwoRound] = seen
    end
    showSoulCue(color)
end
local function makeDodgePlayer()
    -- Drives the normal movement keys using sprite positions and visible telegraphs.
    -- It cannot access the wave's future attacks, collision flags or player HP.
    local player = {}
    local projectiles, directionX, directionY
    local trackingSpear, pressedParry
    local horizons = {0.04, 0.10, 0.18, 0.30, 0.45, 0.55}
    -- The orange SOUL slides; its steering is simulated on the SOUL's own physics.
    local slideMath = require("Libraries/SoulSlide")
    local lastX, lastY

    function player.reset()
        projectiles, directionX, directionY = {}, 0, 0
        trackingSpear, pressedParry = nil, false
    end

    function player.observe(sprite, name, x, y, layer)
        projectiles[#projectiles+1] = {bullet=sprite, name=name, x=x, y=y, time=Time.time, layer=layer}
        if name=="asgore_phase1/attack/trident_horizontal" then trackingSpear=sprite end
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
        if vx==directionX and vy==directionY then score=score+1.5 end
        if vx==0 and vy==0 then score=score+0.05 end
        return score
    end

    function player.move()
        -- Read the visible attacks, then steer the SOUL with its current controls.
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
        if activeSoul=="blue" and trackingSpear and trackingSpear.isactive then
            local tint=trackingSpear.sprite.color32
            local lit=tint[3]>tint[1] and tint[1]<180 and trackingSpear.sprite.alpha>0
            if lit and not pressedParry then Input.Confirm=1 end
            pressedParry=lit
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
            local nearest, blocked, lanes=math.huge,{},{}
            for _, item in ipairs(projectiles) do
                local p=item.bullet
                if p.isactive and item.name=="px" and p.sprite.color32[1]==108 then
                    lanes[#lanes+1]=p.y
                elseif p.isactive and item.name=="asgore_phase2/strikes/briar2" then
                    local ahead=(p.x-Player.x)*(item.x>0 and 1 or -1)
                    local distance=math.abs(p.x-Player.x)
                    if ahead>=-15 then
                        if distance<nearest-1 then nearest,blocked=distance,{} end
                        if distance<=nearest+1 then blocked[#blocked+1]=p.y end
                    end
                end
            end
            -- Phase 2.5 lances the thread the heart rides: leave it until the lance has passed.
            local lit={}
            for _, item in ipairs(projectiles) do
                local p=item.bullet
                if p.isactive and item.name=="asgore_phase2/strikes/lance" and math.abs(p.y)<70
                   and (p.x-Player.x)*(item.x<0 and 1 or -1)<25 then
                    lit[#lit+1]=p.y
                elseif p.isactive and item.name=="px" and p.sprite.xscale>200 and p.sprite.color32[1]==245 then
                    lit[#lit+1]=p.y
                end
            end
            for _,y in ipairs(lit) do blocked[#blocked+1]=y end
            local onLit=false
            for _,y in ipairs(lit) do if math.abs(y-Player.y)<12 then onLit=true end end
            if #blocked>0 and (Time.frameCount%9==1 or onLit) then
                for _,y in ipairs(lanes) do
                    local safe=true
                    for _,b in ipairs(blocked) do if math.abs(y-b)<12 then safe=false; break end end
                    if safe and math.abs(y-Player.y)>3 then Input[y>Player.y and "Up" or "Down"]=2; break end
                end
            end
            return
        end
        if activeSoul=="green" then
            -- Face the edge where the attacker appeared during the wind-up.
            if guardSide then Input[({"Right","Up","Left","Down"})[guardSide]]=2 end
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
        if Time.frameCount % 2 == 0 then
            local obstacles = visibleObstacles()
            local best, nextX, nextY = -math.huge, 0, 0
            for x=-1,1 do
                for y=-1,1 do
                    local score = scoreDirection(x, y, obstacles)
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
local damageTaken = 0
local expectedHits, defenses, itemCount, tick = 0, 0, nil, coroutine.yield
local contacts, vessels, initialHP = {0, 0}, {}, {}
local signatures, cuesByRound = {king={}, flower={}}, {}
local activeWave, currentProjectiles, geometry, lastRound = nil, nil, nil, 0
local pattern, defendedTarget, aimedTarget
local names = {roots=true,ring=true,echo=true,hedge=true,bloom=true,afterimage=true,
               volley=true,vents=true,scythes=true,weave=true,switchback=true,iris=true,fuse=true}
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
    if #king+#flower>0 and phaseTwoHits>0 then heardTurns[phaseTwoHits]=true end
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
    local chosen = Player.lastenemychosen == 1 and "king" or "flower"
    assert(target == chosen and target == intendedTarget and not activeDodge,
           "wrong actor defended, defended twice, or defended against a timed-out meter")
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
    if activeWave and pattern=="vents" and action=="open" then
        assert(geometry.rainBatches>=3, "the fist opened before all fire groups were suspended")
        geometry.opened=true
    end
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
    -- Hedge, switchback and volley hand the heart a second colour for their closing.
    local expectedSouls = {
        roots={"cyan"}, ring={"orange"}, echo={"cyan","orange"}, hedge={"purple","orange"},
        bloom={"yellow"}, volley={"green","yellow"}, vents={"orange"}, scythes={"blue"}, weave={"purple"},
        finale={"green","orange","cyan","blue"}
    }
    expectedSouls.switchback,expectedSouls.iris,expectedSouls.fuse,expectedSouls.afterimage =
        {"purple","cyan"},{"cyan"},{"yellow"},{"cyan","orange"}
    -- Phase 2.0 lends one SOUL in six duets of its first lap.
    local openingSouls = {[2]="orange", [4]="purple", [5]="cyan", [6]="yellow", [8]="blue", [9]="green"}
    if geometry.souls then
        for _, color in ipairs(assert(expectedSouls[pattern])) do
            assert(soulsByRound[lastRound] and soulsByRound[lastRound][color], pattern.." never called its "..color.." soul")
        end
    elseif openingSouls[lastRound] then
        local expected=openingSouls[lastRound]
        assert(soulsByRound[lastRound] and soulsByRound[lastRound][expected], pattern.." never lent its "..expected.." soul")
    else
        assert(not soulsByRound[lastRound], pattern.." called an unexpected introductory SOUL")
    end
    if geometry.testCorner then
        assert(geometry.cornerHit, pattern.." could be waited out in the corner")
    end
    local partner = defendedTarget=="king" and "flower" or "king"
    local cues = assert(cuesByRound[lastRound], pattern .. " has no actor cues")
    assert(cues[1]==partner, pattern .. " opened with the wrong actor: " .. tostring(cues[1]))
    local choreography = "," .. table.concat(cues, ",") .. ","
    if pattern=="vents" then
        assert(choreography:match(",fist,.-open,"), "Asgore's fist and palm cues must precede the rain")
        assert(geometry.fallingBatches==geometry.rainBatches and geometry.fallingBatches>=3,
               "the suspended fire did not fall in all of its original groups")
    elseif pattern=="hedge" and defendedTarget=="flower" then
        assert(geometry.planted and geometry.runner and choreography:match(",burrow,.-surface,"),
               "the planted weapon, underground runner and emerging flower must be visible")
    elseif pattern=="hedge" then
        assert(geometry.horizontalLance and choreography:find(",king,",1,true),
               "the king never swept the sideways hedge opening")
    elseif geometry.souls and pattern=="switchback" then
        assert(geometry.verticalWall, "the late gates must cross the arena vertically")
    elseif geometry.souls and pattern=="iris" then
        assert(geometry.pairedRings, "the late iris must emit paired rings")
    elseif geometry.souls and pattern=="fuse" then
        assert(geometry.oppositeBuds and geometry.centralBud, "the late fuses must meet at the centre")
    end
    -- Different aim coordinates, seed counts and windup lengths must not turn
    -- the same sequence of projectile types into two distinct patterns.
    local signature = table.concat(currentProjectiles, "|")
    local own = signatures[defendedTarget]
    local key = (geometry.souls and "2.5/" or "2.0/") .. pattern
    if not own[key] then
        for other, seen in pairs(own) do
            assert(signature ~= seen, pattern .. " duplicates the attack played by " .. other)
        end
        local opposite = signatures[partner][key]
        assert(not opposite or opposite~=signature, "changing targets only changed the label or timing of " .. pattern)
        own[key] = signature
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
    defendedTarget = aimedTarget or (lastRound%2==1 and "king" or "flower")
    assert(phaseTwoTarget==defendedTarget, "FIGHT target or non-attack fallback diverged from the played pattern")
    local deck = phaseTwoSoulsActive and soulDeck or baseDeck
    local index = phaseTwoSoulsActive and lastRound - assert(soulStart) or lastRound - 1
    if expectedHits == winningHits then
        assert(phaseTwoFinalDefense and phaseTwoPattern=="finale")
    else
        assert(not phaseTwoFinalDefense and phaseTwoPattern==deck[index % #deck + 1], "wrong phase rotation at defense "..lastRound)
    end
    assert(phaseTwoHits == expectedHits, "a missed or unconfirmed strike advanced the counter")
    defenses = defenses + 1
    activeWave, currentProjectiles, pattern, geometry = wave, {}, phaseTwoPattern,
        {rainBatches=0,fallingBatches=0,suspended={},souls=phaseTwoSoulsActive}
    geometry.testCorner = route ~= "mixed" and (pattern == "volley" or pattern == "scythes")
    if dodgePlayer then
        assert(not Player.debugInvincible, "movement replay must take ordinary collision damage")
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
        -- The other routes isolate their target or campaign save fixture.
        wave.OnHit = function() end
    end
    local spawn = wave.CreateProjectile
    wave.CreateProjectile = function(name, x, y, ...)
        local p = spawn(name, x, y, ...)
        if dodgePlayer then dodgePlayer.observe(p, name, x, y, select(1,...)) end
        if name ~= "px" and currentProjectiles[#currentProjectiles] ~= name then
            currentProjectiles[#currentProjectiles+1] = name
        end
        if name:match("/planted$") then geometry.planted=true end
        if name:match("/runner$") then geometry.runner=true end
        if pattern=="switchback" and name:match("/briar2$") and math.abs(x)<130 and math.abs(y)==68 then
            geometry.verticalWall=true
        elseif pattern=="iris" and name:match("/seed0$") then
            if geometry.ringFrame~=Time.frameCount then
                geometry.ringFrame, geometry.ringSeeds = Time.frameCount, 0
            end
            geometry.ringSeeds=geometry.ringSeeds+1
            -- A single halo has at most 25 tips at 15-degree intervals.
            if geometry.ringSeeds>25 then geometry.pairedRings=true end
        elseif pattern=="fuse" and name:match("/pod0$") then
            if geometry.budFrame==Time.frameCount and x==-geometry.budX and y==-geometry.budY then
                geometry.oppositeBuds=true
            end
            if x==0 and y==0 then geometry.centralBud=true end
            geometry.budFrame, geometry.budX, geometry.budY = Time.frameCount, x, y
        end
        if name:match("/lance$") and math.abs(x)>Arena.width/2 then geometry.horizontalLance=true end
        if name:match("/ember0$") and select(1,...)=="ArenaRain" and y>Arena.height/2 then
            if geometry.lastRain~=Time.frameCount then
                geometry.rainBatches=geometry.rainBatches+1
                geometry.lastRain=Time.frameCount
                geometry.suspended[#geometry.suspended+1]={projectile=p,y=y}
            end
        end
        return p
    end
end

local function checkSuspendedFire()
    for _, group in ipairs(geometry.suspended) do
        local p=group.projectile
        if not geometry.opened then
            assert(p.isactive and p.y==group.y and not p.GetVar("danger"), "a hanging ember moved or burned early")
        elseif not group.falling and p.isactive and p.GetVar("danger") and p.y<group.y-3 then
            assert(p.GetVar("danger")=="fire","released flames must cause fire damage")
            group.falling=true
            geometry.fallingBatches=geometry.fallingBatches+1
        end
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
        elseif state == "ACTIONSELECT" and not reachedMenu and current == "ENEMYSELECT" then
            -- A confirm on the last cinematic tick can open the default FIGHT selector.
            Input.Cancel = 1
        end
        tick()
    end
end

local function chooseButton(button)
    waitFor("ACTIONSELECT")
    aimedTarget = nil
    local steps = 0
    while UI.GetCurrentButton() ~= button do
        assert(steps < 4, "button unavailable: " .. button)
        press("Right")
        steps = steps + 1
    end
    press("Confirm")
end

local function attack(target, at)
    intendedTarget = at and (target == 1 and "king" or "flower") or nil
    chooseButton("FIGHT")
    waitFor("ENEMYSELECT")
    local previousTarget = math.max(1, Player.lastenemychosen)
    if target ~= previousTarget then press("Down") end
    press("Confirm")
    waitFor("ATTACKING")
    assert(Player.lastenemychosen == target, "selector attacked a different opponent: " .. Player.lastenemychosen)
    if at then
        for _ = 1, at do tick() end
        contacts[target] = contacts[target] + 1
        expectedHits = expectedHits + 1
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
    elseif route == "asgore" then
        attack(1)
        waitFor("DEFENDING")
        waitFor("ACTIONSELECT")
        assert(phaseTwoHits==0 and blocked==0 and not activeDodge, "timed-out attack triggered a block")
    end

    if route == "mixed" then
        -- A timeout, an item and inspecting HATE all leave the hit counter alone.
        chooseButton("HATE")
        waitFor("ASGOREMAGIC")
        press("Confirm")
        waitFor("ASGORESPELL")
        press("Cancel")
        waitFor("ASGOREMAGIC")
        press("Cancel")
        waitFor("ACTIONSELECT")
        assert(phaseTwoHits == 0 and defenses == 0)
        attack(2)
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
    assert(PhaseTwoHitGoal() == winningHits, "phase two should run on Hard")
    for hit = 1, winningHits do
        local target = route=="flowey" and 2 or 1
        if route=="mixed" then
            local baseSpells, rootSpells = AsgoreMagicOptions(1), AsgoreMagicOptions(2)
            local spell
            if hit == winningHits and baseSpells[3].available then spell = "armor"
            -- Armor cuts every hit to a third for six turns: keep it up whenever it lapses.
            elseif baseSpells[3].available then spell = "armor"
            -- Fire and roots wear down max HP, and Heal is the spell that restores it.
            elseif (Player.hp <= Player.maxhp / 2 or Player.maxhp <= 80) and baseSpells[7].available then spell = "heal"
            elseif Player.hp <= Player.maxhp - 8 and rootSpells[8].available then spell = "mend"
            elseif Player.hp <= Player.maxhp * 0.6 then
                -- Heal and Mend are both cooling down: ward the next defenses, or sap.
                if baseSpells[3].available then spell = "armor"
                elseif rootSpells[7].available and Player.hp <= Player.maxhp - 12 then spell = "sap" end
            end
            if dodgePlayer and spell then
                chooseButton("HATE")
                waitFor("ASGOREMAGIC")
                -- The menu opens on root magic. Base magic is a page away.
                local keys = {armor = {"Menu", "Down"}, heal = {"Menu", "Up"}, mend = {"Up", "Right"}, sap = {"Up"}}
                for _, key in ipairs(keys[spell]) do press(key) end
                press("Confirm")
                waitFor("ASGORESPELL")
                press("Confirm")
                waitFor("ACTIONSELECT")
            end
            -- The first two defenses were a timeout and an item. A thirteen-wave
            -- rotation puts the opposite target on each repeated pattern.
            local round = hit+2
            target = round%2==1 and 1 or 2
        end
        -- Both an early, deliberately pressed strike and a central strike count.
        attack(target, hit % 3 == 1 and 2 or (hit % 3 == 2 and 26 or 34))
        waitFor("DEFENDING")
        assert(phaseTwoSoulsActive==(hit>15), "the threshold strike changed the defense already selected")
        if hit < winningHits then
            waitFor("ACTIONSELECT")
            assert(phaseTwoHits == hit)
            assert(phaseTwoSoulsActive==(hit>=15), "wrong phase on return to the menu")
            if hit==15 then
                soulStart=phaseTwoRound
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
    while GetCurrentState() ~= "DONE" do
        assert(Time.frameCount < 58000, "ending did not finish")
        assert(GetCurrentState() ~= "DEFENDING" and GetCurrentState() ~= "ACTIONSELECT", "extra turn after the finishing blow")
        Input.Confirm = Time.frameCount % 2
        tick()
    end
end)

function Update()
    for _, key in ipairs({"Confirm","Cancel","Menu","Left","Right","Up","Down"}) do rawset(Input,key,0) end
    local state = GetCurrentState()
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
        if pattern=="vents" then checkSuspendedFire() end
    else recordWave() end
    if reachedMenu and (state == "ATTACKING" or state == "ACTIONSELECT" or state == "DEFENDING") then checkActors() end
    if reachedMenu and state == "ACTIONSELECT" then checkMenuStatus() end
    watchDefensePose()
    if coroutine.status(replay) ~= "dead" then
        local ok, err = coroutine.resume(replay)
        assert(ok, debug.traceback(replay,err))
    end
    if dodgePlayer and state == "DEFENDING" then dodgePlayer.move() end
    if state == "DEFENDING" and geometry.testCorner then
        Input[route == "asgore" and "Left" or "Right"] = 2
        Input[lastRound <= 13 and "Up" or "Down"] = 2
    end
    update()
end

local beforeDeath = BeforeDeath
function BeforeDeath()
    beforeDeath()
    error(("movement replay died in defense %d (%s)"):format(defenses, tostring(pattern)))
end

function EnteringState(next, old)
    transition(next, old)
    if next ~= "DONE" or finished then return end
    finished = true
    assert(phaseTwoHits == winningHits and expectedHits == winningHits)
    local extraDefenses = route == "mixed" and 2 or (route=="asgore" and 1 or 0)
    local expectedDefenses = winningHits + extraDefenses
    assert(defenses == expectedDefenses, "missed defense or extra defense at the ending")
    local expectedAsgore = route == "asgore" and winningHits or (route == "flowey" and 0 or math.ceil(winningHits / 2))
    assert(contacts[1] == expectedAsgore and contacts[2] == winningHits-expectedAsgore)
    assert(blocked == contacts[1] and buried == contacts[2], "a counted defense never returned to idle")
    local variants = 0
    for name in pairs(names) do
        local king, flower = signatures.king["2.0/"..name], signatures.flower["2.0/"..name]
        assert(king or flower, "missing pattern " .. name)
        if route=="asgore" then assert(king, "missing the king-target version of " .. name) end
        if route=="flowey" then assert(flower, "missing the flower-target version of " .. name) end
        variants = variants + (king and 1 or 0) + (flower and 1 or 0)
    end
    for i=1,9 do
        local key="2.5/"..soulDeck[i]
        local king,flower=signatures.king[key],signatures.flower[key]
        assert(king or flower, "missing late duet "..key)
        variants=variants+(king and 1 or 0)+(flower and 1 or 0)
    end
    for _, style in ipairs({"thrustLeft", "thrustRight", "cutLeft", "cutRight", "drive"}) do
        assert(struck[style], "missing staff strike for "..style)
    end
    assert(stampPoses.raised and stampPoses.braced and stampPoses.settled and stampPoses.second,
           "expected a full floor strike and a shorter repeated tap")
    assert(blueLift and blueStrike and blueRecovery, "missing tracked-trident pose during the blue SOUL")
    assert(intercepted and sawTilt and heardDad and spokeBeforeDust and dustSounds==1)
    assert(enemies[1].hp == initialHP[1] and body.isactive, "Asgore was lost during the ending")
    assert(enemies[2].hp == 0 and not bloom.isactive, "Flowey did not turn to dust")
    for i=1,winningHits-1 do assert(heardTurns[i],"missing dialogue before defense "..i) end
    for _,expression in ipairs({"smirk","watch","glare","grin","afraid","rest","accent"}) do
        assert(seenExpressions[expression], "missing visible Flowey expression: "..expression)
    end
    assert(not heardTurns[winningHits] and monologue==4 and lastRiseCel==12 and lastCollapseFrame==95)
    assert(titleSoundEndsAt and Time.time-titleSoundEndsAt>=0.6, "garden opened before the title sound died away")
    assert(whiteout and whiteout.alpha==1 and phaseTwoRuinsReady,"ruins must be requested under a white frame")
    if dodgePlayer then
        assert(Player.hp > 0, "ordinary controls failed to survive all target variants")
        print(("vulnerable movement replay: %d damage over %d defenses"):format(damageTaken, defenses))
    end
    print(("%d confirmed hits: %s, %d/%d, %d distinct target variants, final defense completed"):format(
          expectedHits, route, contacts[1], contacts[2], variants))
end
