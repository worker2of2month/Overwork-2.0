-- Replay the real attack meter and target selection. Keep the two uninterrupted
-- single-target routes separate from the mixed route that exercises the menus.
if not resumeAsgoreCheckpoint then phaseTwoPractice = true end
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")

local update, transition, createSprite = Update, EnteringState, CreateSprite
local dodge, impact = PhaseTwoDodge, PhaseTwoDefenseImpact
local route = phaseTwoTestTarget or "mixed"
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
               volley=true,vents=true,scythes=true,weave=true}
local finished, reachedMenu = false, false
local bodyCandidates, body, bloom, activeDodge = {}, nil, nil, nil
local blocked, buried, intendedTarget = 0, 0, nil
local lore = require("Libraries/AsgoreStatusText").sixSouls
local lastStatusRound, lastStatusLine
local spear = PhaseTwoSpear
local struck, stampPoses = {}, {}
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
    assert(expectedHits < 20, "a twenty-first defense started after the finishing blow")
    assert(phaseTwoHits == expectedHits, "a missed or unconfirmed strike advanced the counter")
    defenses = defenses + 1
    activeWave, currentProjectiles, pattern, geometry = wave, {}, phaseTwoPattern,
        {rainBatches=0,fallingBatches=0,suspended={}}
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
        local p = spawn(name, x, y, ...)
        if dodgePlayer then dodgePlayer.observe(p, name, x, y, select(1,...)) end
        if name ~= "px" and currentProjectiles[#currentProjectiles] ~= name then
            currentProjectiles[#currentProjectiles+1] = name
        end
        if name:match("/planted$") then geometry.planted=true end
        if name:match("/runner$") then geometry.runner=true end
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
    for hit = 1, 20 do
        local target = route=="flowey" and 2 or 1
        if route=="mixed" then
            -- The first two defenses were a timeout and an item. On the second
            -- circuit, attack the opposite actor on each of the ten patterns.
            local round = hit+2
            local firstTarget = (round%2==1) ~= (math.floor((round-1)/10)%2==1)
            target = hit==20 and 2 or (firstTarget and 1 or 2)
        end
        -- Both an early, deliberately pressed strike and a central strike count.
        attack(target, hit % 3 == 1 and 2 or (hit % 3 == 2 and 26 or 34))
        if hit < 20 then
            waitFor("DEFENDING")
            waitFor("ACTIONSELECT")
            assert(phaseTwoHits == hit)
            checkActors()
        end
    end
    while GetCurrentState() ~= "DONE" do
        assert(Time.frameCount < 48000, "ending did not finish")
        assert(GetCurrentState() ~= "DEFENDING" and GetCurrentState() ~= "ACTIONSELECT", "extra turn after 20 hits")
        Input.Confirm = Time.frameCount % 2
        tick()
    end
end)

function Update()
    for _, key in ipairs({"Confirm","Cancel","Menu","Left","Right","Up","Down"}) do rawset(Input,key,0) end
    local state = GetCurrentState()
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
        Input[lastRound <= 10 and "Up" or "Down"] = 2
    end
    update()
end

function EnteringState(next, old)
    transition(next, old)
    if next ~= "DONE" or finished then return end
    finished = true
    assert(phaseTwoHits == 20 and expectedHits == 20)
    local expectedDefenses = route == "mixed" and 21 or (route=="asgore" and 20 or 19)
    assert(defenses == expectedDefenses, "missed defense or extra defense at the ending")
    local expectedAsgore = route == "asgore" and 20 or (route == "flowey" and 0 or 10)
    assert(contacts[1] == expectedAsgore and contacts[2] == 20-expectedAsgore)
    assert(blocked == contacts[1] and buried == contacts[2], "a counted defense never returned to idle")
    for name in pairs(names) do
        if route~="flowey" then assert(signatures.king[name], "missing the king-target version of " .. name) end
        if route~="asgore" then assert(signatures.flower[name], "missing the flower-target version of " .. name) end
    end
    for _, style in ipairs({"thrustLeft", "thrustRight", "cutLeft", "cutRight", "drive"}) do
        assert(struck[style], "missing staff strike for "..style)
    end
    assert(stampPoses.raised and stampPoses.braced and stampPoses.settled and stampPoses.second,
           "expected a full floor strike and a shorter repeated tap")
    for i=1,2 do assert(enemies[i].hp == initialHP[i]) end
    if dodgePlayer then
        assert(Player.hp > 0, "ordinary controls failed to survive all target variants")
        print(("vulnerable movement replay: %d damage over %d defenses"):format(damageTaken, defenses))
    end
    print(("twenty confirmed hits: %s, %d/%d, %d distinct target variants, no final defense"):format(
          route, contacts[1], contacts[2], route=="mixed" and 20 or 10))
end
