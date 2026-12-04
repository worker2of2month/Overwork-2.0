-- Replay the real attack meter and target selection. Keep the two uninterrupted
-- single-target routes separate from the mixed route that exercises the menus.
if not resumeAsgoreCheckpoint then phaseTwoPractice = true end
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")

local update, transition, createSprite = Update, EnteringState, CreateSprite
local dodge, impact = PhaseTwoDodge, PhaseTwoDefenseImpact
local route = phaseTwoTestTarget or "mixed"
local winningHits = 25
local patternPlays = {}
local function makeDodgePlayer()
    -- Drives the normal movement keys using sprite positions and visible telegraphs.
    -- It cannot access the wave's future attacks, collision flags or player HP.
    local player = {}
    local projectiles, directionX, directionY
    local horizons = {0.07, 0.13, 0.22, 0.32, 0.48}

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
                    local guide = item.name == "px"
                    local margin = guide and 4 or 3
                    result[#result+1] = {x=centerX, y=centerY, vx=vx, vy=vy, cosine=cosine, sine=sine,
                        width=width/2+margin, height=height/2+margin,
                        weight=guide and 0.55 or (sprite.alpha < 0.99 and 0.65 or 1)}
                end
            end
        end
        return result
    end

    local function scoreDirection(vx, vy, obstacles)
        local score = 0
        local maxX, maxY = Arena.width/2 - 9, Arena.height/2 - 9
        -- Native movement applies the player's speed independently to each held axis.
        local speed = Player.speed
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
            score = score + math.min(500,nearest)*0.018 - math.abs(x)*0.004 - math.abs(y)*0.006
        end
        if vx==directionX and vy==directionY then score=score+1.5 end
        if vx==0 and vy==0 then score=score+0.05 end
        return score
    end

    function player.move()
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
local intercepted = false
local plantedAt, endingSlash, lastSliceCel, gathered = nil, nil, -1, false
local cuts, wiltCel = 0, 0
local wounds = {"startled","bend1","bend2","bend3","buckled","torn","foldedLeft","flutter","stoop","struckLow"}
local fellOnKnees=false
local wilt = {"eyesShut","fold","fallen","remains","grains"}
local heardTurns, soulCount, heardDad = {}, 0, false
local monologue, collapse, whiteout, lastCollapseFrame = 0, nil, nil, -1
local bodyCandidates, body, bloom, activeDodge = {}, nil, nil, nil
local blocked, buried, intendedTarget = 0, 0, nil
local lore = require("Libraries/AsgoreStatusText").sixSouls
local lastStatusRound, lastStatusLine
local spear = PhaseTwoSpear
local struck, stampPoses = {}, {}
local startDialogue, makeText = EnemyDialogueStarting, CreateText
function EnemyDialogueStarting()
    startDialogue()
    if not enemies[1].phaseTwoActive then return end
    local king, flower=enemies[1].currentdialogue,enemies[2].currentdialogue
    assert(#king+#flower<=1,"the two voices should take turns")
    if #king+#flower>0 and phaseTwoHits>0 then heardTurns[phaseTwoHits]=true end
end
function CreateText(content,...)
    if intercepted and type(content)=="string" then
        if content:find("[voice:uifont]",1,true) then
            soulCount=soulCount+1
            assert(bloom.isactive and bloom.spritename=="asgore_phase2/ending/petal"..soulCount)
            assert(body.spritename=="asgore_phase2/ending/listen" and enemies[2].hp>0)
            assert(bloom.absx==305 and bloom.absy==284,"stem left the cupped hands")
            assert(vessels[("asgore_phase2/capsules/%03d"):format(soulCount-1)].alpha==1)
        elseif content:find("Папа.",1,true) or content:find("Dad.",1,true) then
            assert(soulCount==6 and bloom.isactive and enemies[2].hp>0)
            assert(content:find("[voice:v_flowey]",1,true) and not heardDad)
            assert(body.spritename=="asgore_phase2/ending/recognize")
            assert(bloom.spritename=="asgore_phase2/ending/lastLook")
            heardDad=true
        elseif heardDad and not bloom.isactive then
            assert(heardDad and wiltCel==#wilt and not bloom.isactive and enemies[2].hp==0)
            monologue=monologue+1
            assert(content:find("[voice:"..enemies[1].voice.."]",1,true))
            local pose=monologue<=2 and "ending/bow" or "groundstrike/stamp0"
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
local function flowerIdle(name)
    return name == "asgore_phase2/flower" or name == "asgore_phase2/flower_blink"
           or name:match("^asgore_phase2/idle/flower")
end

function CreateSprite(name, ...)
    local sprite = createSprite(name, ...)
    if name=="asgore_phase2/collapse/00" then
        assert(monologue==4 and not phaseTwoRuinsReady)
        collapse=sprite
    elseif collapse and name=="px" then
        whiteout=sprite
    end
    if reachedMenu and GetCurrentState()=="ASGORESOULS" and name=="UI/Battle/spr_slice_o_0" then
        assert(not gathered and cuts<#wounds and plantedAt and Time.time-plantedAt>=0.20,
               "the final blade arrived before Flowey took his stand")
        if endingSlash then
            assert(not endingSlash.isactive and lastSliceCel==5)
            assert(bloom.spritename=="asgore_phase2/ending/"..wounds[cuts],"previous cut left the wrong pose")
            if cuts>=4 then
                assert(fellOnKnees and body.spritename=="asgore_phase2/ending/stunnedKneel",
                       "Asgore must be on his knees while the strikes continue")
            end
        end
        assert(bloom.isactive and bloom.alpha==1 and bloom.absx==323 and bloom.absy==228 and enemies[2].hp>0)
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
    assert(not phaseTwoTeleporting, "an attack cue played during the teleport blackout")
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
    elseif pattern=="switchback" then
        assert((geometry.verticalWall == true) == (lastRound >= 18), "wrong gate orientation for this lap")
    elseif pattern=="iris" then
        assert((geometry.pairedRings == true) == (lastRound >= 21), "wrong ring sequence for this lap")
    elseif pattern=="fuse" then
        assert((geometry.oppositeBuds == true) == (lastRound >= 24), "wrong ignition sequence for this lap")
        assert((geometry.centralBud == true) == (lastRound >= 24), "the fuses must meet at the centre on the repeat")
    end
    -- Different aim coordinates, seed counts and windup lengths must not turn
    -- the same sequence of projectile types into two distinct patterns.
    local signature = table.concat(currentProjectiles, "|")
    local own = signatures[defendedTarget]
    if not own[pattern] then
        for other, seen in pairs(own) do
            assert(signature ~= seen, pattern .. " duplicates the attack played by " .. other)
        end
        local opposite = signatures[partner][pattern]
        assert(not opposite or opposite~=signature, "changing targets only changed the label or timing of " .. pattern)
        own[pattern] = signature
    end
    activeWave = nil
end

local function observeDefense()
    local wave = assert(Wave[1])
    if activeWave == wave then return end
    recordWave()
    assert(wave.scriptname == "ASGORE_phase2_sixroots" and names[phaseTwoPattern])
    assert(phaseTwoRound == lastRound + 1, "defense counter skipped or repeated a turn")
    lastRound = phaseTwoRound
    defendedTarget = aimedTarget or (lastRound%2==1 and "king" or "flower")
    assert(phaseTwoTarget==defendedTarget, "FIGHT target or non-attack fallback diverged from the played pattern")
    assert(expectedHits < winningHits, "a defense started after the finishing blow")
    patternPlays[phaseTwoPattern] = (patternPlays[phaseTwoPattern] or 0) + 1
    assert(phaseTwoHits == expectedHits, "a missed or unconfirmed strike advanced the counter")
    defenses = defenses + 1
    assert(phaseTwoTeleporting, "defense started without its teleport")
    activeWave, currentProjectiles, pattern, geometry = wave, {}, phaseTwoPattern,
        {rainBatches=0,fallingBatches=0,suspended={},teleportStarted=Time.time}
    geometry.testCorner = route ~= "mixed" and (pattern == "volley" or pattern == "scythes")
    if dodgePlayer then
        assert(not Player.debugInvincible, "movement replay must take ordinary collision damage")
        dodgePlayer.reset()
        local hit = wave.OnHit
        wave.OnHit = function(bullet)
            local before = Player.hp
            hit(bullet)
            damageTaken = damageTaken + math.max(0, before - Player.hp)
        end
    elseif geometry.testCorner then
        wave.OnHit = function(bullet)
            if bullet.GetVar("danger") and math.abs(Player.x)>122 and math.abs(Player.y)>58 then
                geometry.cornerHit = true
            end
        end
    else
        -- The other routes isolate their target or campaign save fixture.
        wave.OnHit = function() end
    end
    local spawn = wave.CreateProjectile
    wave.CreateProjectile = function(name, x, y, ...)
        assert(not phaseTwoTeleporting, "a projectile spawned during the teleport blackout")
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
    assert(phaseTwoHits == 0 and UI.actbtn.alpha == 0)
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
    for hit = 1, winningHits do
        local target = route=="flowey" and 2 or 1
        if route=="mixed" then
            local fullHeal = Player.hp <= Player.maxhp / 3 and AsgoreMagicOptions(1)[7].available
            local mend = Player.hp <= Player.maxhp - 8 and AsgoreMagicOptions(2)[8].available
            if dodgePlayer and (fullHeal or mend) then
                chooseButton("HATE")
                waitFor("ASGOREMAGIC")
                if fullHeal then press("Menu") end
                press("Up")
                if not fullHeal then press("Right") end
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
        if hit < winningHits then
            waitFor("DEFENDING")
            waitFor("ACTIONSELECT")
            assert(phaseTwoHits == hit)
            checkActors()
        end
    end
    while GetCurrentState() ~= "DONE" do
        assert(Time.frameCount < 48000, "ending did not finish")
        assert(GetCurrentState() ~= "DEFENDING" and GetCurrentState() ~= "ACTIONSELECT", "extra turn after the finishing blow")
        Input.Confirm = Time.frameCount % 2
        tick()
    end
end)

function Update()
    for _, key in ipairs({"Confirm","Cancel","Menu","Left","Right","Up","Down"}) do rawset(Input,key,0) end
    local state = GetCurrentState()
    if state=="ASGORESOULS" and collapse then
        local frame=tonumber(collapse.spritename:match("/(%d+)$"))
        assert(frame==lastCollapseFrame or frame==lastCollapseFrame+1,"skipped collapse frame")
        lastCollapseFrame=frame
    end
    if reachedMenu and state=="ASGORESOULS" and bloom.isactive then
        if not intercepted then
            assert(bloom.absy<=228,"Flowey left the floor before shielding Asgore")
            if bloom.absx>170 and bloom.absx<323 then assert(bloom.alpha==0,"visible flower crossed the floor") end
            if bloom.absx==323 and bloom.absy==228 then plantedAt=plantedAt or Time.time end
        elseif endingSlash.isactive then
            if body.spritename=="asgore_phase2/ending/impactKnees" then
                assert(cuts==4 and not gathered)
                fellOnKnees=true
            end
            local cel=tonumber(endingSlash.spritename:match("spr_slice_o_(%d+)$"))
            if cel then
                assert(cel==lastSliceCel or cel==lastSliceCel+1,"skipped or looped the player's finishing slash")
                lastSliceCel=cel
            end
            assert(bloom.absx==323 and bloom.absy==228,"Flowey moved out of the finishing slash")
        elseif not gathered then
            assert(lastSliceCel==5,"incomplete player slash")
            assert(bloom.absx==323 and bloom.absy==228,"Flowey rose before Asgore reached him")
            gathered=body.spritename=="asgore_phase2/ending/gather"
            if gathered then assert(cuts==#wounds and bloom.spritename=="asgore_phase2/ending/struckLow") end
        elseif heardDad then
            assert(bloom.absx==305 and bloom.absy==284,"last petals slipped out of Asgore's hands")
            if wiltCel<#wilt and bloom.spritename=="asgore_phase2/ending/"..wilt[wiltCel+1] then
                wiltCel=wiltCel+1
            end
        end
    end
    if state == "DEFENDING" then
        observeDefense()
        if phaseTwoTeleporting then
            assert(Player.x==0 and Player.y==0, "the SOUL moved during the teleport blackout")
        elseif geometry.teleportStarted then
            assert(math.abs(Time.time-geometry.teleportStarted-1)<=2*Time.dt,
                   "the teleport blackout must last one second")
            geometry.teleportStarted=nil
        end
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

function EnteringState(next, old)
    transition(next, old)
    if next ~= "DONE" or finished then return end
    finished = true
    assert(phaseTwoHits == winningHits and expectedHits == winningHits)
    local extraDefenses = route == "mixed" and 2 or (route=="asgore" and 1 or 0)
    local expectedDefenses = winningHits - 1 + extraDefenses
    assert(defenses == expectedDefenses, "missed defense or extra defense at the ending")
    local expectedAsgore = route == "asgore" and winningHits or (route == "flowey" and 0 or 13)
    assert(contacts[1] == expectedAsgore and contacts[2] == winningHits-expectedAsgore)
    for _, name in ipairs({"switchback", "iris", "fuse"}) do
        assert(patternPlays[name] == 2, name .. " must play twice before the ending")
    end
    assert(blocked == contacts[1] and buried == contacts[2], "a counted defense never returned to idle")
    local variants = 0
    for name in pairs(names) do
        local king, flower = signatures.king[name], signatures.flower[name]
        assert(king or flower, "missing pattern " .. name)
        if route=="asgore" then assert(king, "missing the king-target version of " .. name) end
        if route=="flowey" then assert(flower, "missing the flower-target version of " .. name) end
        variants = variants + (king and 1 or 0) + (flower and 1 or 0)
    end
    if route=="mixed" then assert(variants==defenses, "repeated a target variant in the mixed replay") end
    for _, style in ipairs({"thrustLeft", "thrustRight", "cutLeft", "cutRight", "drive"}) do
        assert(struck[style], "missing staff strike for "..style)
    end
    assert(stampPoses.raised and stampPoses.braced and stampPoses.settled and stampPoses.second,
           "expected a full floor strike and a shorter repeated tap")
    assert(intercepted and gathered and enemies[1].hp == initialHP[1] and body.isactive, "Asgore did not gather Flowey after the final blow")
    assert(enemies[2].hp == 0 and not bloom.isactive, "Flowey did not turn to dust")
    for i=1,winningHits-1 do assert(heardTurns[i],"missing dialogue before defense "..i) end
    assert(not heardTurns[winningHits] and monologue==4 and lastCollapseFrame==95)
    assert(whiteout and whiteout.alpha==1 and phaseTwoRuinsReady,"ruins must be requested under a white frame")
    if dodgePlayer then
        assert(Player.hp > 0, "ordinary controls failed to survive all target variants")
        print(("vulnerable movement replay: %d damage over %d defenses"):format(damageTaken, defenses))
    end
    print(("%d confirmed hits: %s, %d/%d, %d distinct target variants, no final defense"):format(
          expectedHits, route, contacts[1], contacts[2], variants))
end
