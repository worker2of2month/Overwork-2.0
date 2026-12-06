-- Play the colour episodes inside their real duets. Ignore unrelated hits so
-- the only HP changes in this replay come from the rules under test.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
-- Chara's first-time explanations have their own test.
require("Libraries/SoulLessons").skipAll()
local update, signal, sound = Update, PhaseTwoSoulCue, Audio.PlaySound
local patterns = {"roots", "ring", "hedge", "volley", "bloom", "echo", "echo", "ring", "weave", "iris", "ring"}
local colors = {{"cyan"}, {"orange"}, {"purple"}, {"green"}, {"yellow"},
                {"cyan","orange"}, {"orange","cyan"}, {"orange"}, {"purple"}, {"cyan"}, {"orange"}}
local round, wave, active, entered, released, originalTint = 0
local colorStep, walls, bursts, lastDash, testedRecharge, outsideHit, realHit
local passed, hurt, steps = {}, {}, {}
local blocks, misses, pods, shotFirst, fans = 0, 0, {}, false, 0
local hearts, purpleBars = {}, 0
local shieldSprites, stems = {}, {}
local guardSides, guardStarts = {}, {}
local guardAxes={{1,0},{0,1},{-1,0},{0,-1}}
local phaseCue=PhaseTwoCue
function PhaseTwoCue(action, arg)
    assert(action~="shieldKing","Asgore joined the green shield attack")
    if action=="shieldFlower" then
        guardSides[#guardSides+1]=arg
        guardStarts[#guardStarts+1]=Time.frameCount
    elseif action=="shieldEnd" then
        guardStarts[#guardStarts+1]=Time.frameCount
    end
    return phaseCue(action,arg)
end
local rings, seeds, diagonal = {}, {}, false
local trail, crossedBurst, sawFadingTrail
local embers, brands, orangeWalls = {}, 0, {}
local hitFrame, heatHits, heatFrames, brandHits, lastHP = -1, {}, {}, 0, nil
local keys = {"Up", "Down", "Left", "Right", "Confirm"}

local function isOrangeFront(p) return p.GetVar("soulRule")=="orange" end
-- In phase 2.5 a cyan, orange or yellow SOUL outlasts its episode and colours
-- the duet's closing strikes. The wave signals "soulHold" when the episode ends.
local holding

-- Checks on the episode itself, made when it ends.
local function endEpisode()
    -- The relay's handoff spark is also a plain pixel; keep only the fronts.
    for i=#walls,1,-1 do
        if walls[i].p.GetVar("soulRule")~="cyan" then table.remove(walls,i) end
    end
    for i=#orangeWalls,1,-1 do
        if orangeWalls[i].p.GetVar("soulRule")~="orange" then table.remove(orangeWalls,i) end
    end
    if active=="cyan" then
        if round==1 then
            assert(#rings==1 and bursts==3 and testedRecharge, "held or cooling-down Confirm fired again")
            assert(crossedBurst[1], "the protected ring crossing made no sound")
            assert(sawFadingTrail, "no fading dash trail among "..#trail.." heart sprites")
            assert(rings[1].safe and rings[1].escaped and not rings[1].hurt, "the dash did not cross the closing ring")
            assert(#walls==2 and walls[1].hurt and walls[2].safe and not walls[2].hurt,
                   "dash away from a front must not protect once it ends; dashing into it must")
        elseif round==6 or round==7 then
            assert(#walls==1 and walls[1].safe and not walls[1].hurt, "relay dash did not cross the cyan front")
        end
    elseif active=="orange" then
        assert(#orangeWalls>=1, "the orange SOUL drew no front")
        if round==2 then
            assert(heatHits[2]==1, "a still heart must scorch exactly once before it starts moving")
            local delay=heatFrames[2]
            assert(delay>=40 and delay<=52, "the still heart scorched after "..tostring(delay).." frames")
            local crossed=false
            for _,front in ipairs(orangeWalls) do
                assert(not front.hurt, "the orange front burned a moving heart")
                crossed=crossed or front.safe
            end
            assert(crossed, "no orange front crossed the moving heart")
        elseif round==6 or round==7 or round==8 then
            assert(not heatHits[round] and brandHits==0, "a heart that keeps moving was burned")
            for _,front in ipairs(orangeWalls) do assert(not front.hurt, "the orange front burned a moving heart") end
        elseif round==11 then
            assert((heatHits[11] or 0)>=1, "a heart pressed against the wall counts as standing still")
        end
    end
end

local phaseSignal = PhaseTwoSignal
function PhaseTwoSignal(hint)
    if hint=="soulHold" and active and not holding then
        assert(active=="cyan" or active=="orange" or active=="yellow", active.." must end with its episode")
        endEpisode()
        holding=true
        if colorStep==#colors[round] then
            released=Time.frameCount
            Player.MoveTo(0,0,true)
        end
    end
    return phaseSignal(hint)
end

function PhaseTwoSoulCue(id)
    signal(id)
    if id ~= "clear" then
        colorStep = colorStep + 1
        assert(id == colors[round][colorStep], "wrong SOUL for " .. phaseTwoPattern)
        local tint = Player.sprite.color32
        assert(tint[1]~=originalTint[1] or tint[2]~=originalTint[2] or tint[3]~=originalTint[3],
               "active SOUL kept its ordinary colour")
        active, entered, holding = id, Time.time, nil
        if id=="cyan" then
            walls, rings, seeds, bursts, lastDash = {}, {}, {}, 0, nil
            trail, crossedBurst, sawFadingTrail = {}, {}, false
        elseif id=="orange" then
            orangeWalls, embers, lastHP = {}, {}, Player.hp
            -- Start the orange episodes from the middle of the box.
            Player.MoveTo(0, 0, true)
        end
    elseif active then
        if not holding then endEpisode() end
        local tint = Player.sprite.color32
        for i=1,3 do assert(tint[i]==originalTint[i], "SOUL tint survived cleanup") end
        if active=="cyan" then
            for _,mark in ipairs(trail) do assert(not mark.isactive,"dash trail survived the cyan SOUL") end
        elseif active=="orange" then
            for _,ember in ipairs(embers) do assert(not ember.isactive,"heat embers survived the orange SOUL") end
        end
        if active=="green" then
            assert(Arena.width==276 and Arena.height==144 and Arena.y==80,"green square survived its section")
            for _,s in ipairs(shieldSprites) do assert(not s.isactive,"shield art survived cleanup") end
            for _,s in ipairs(stems) do assert(not s.isactive,"stem survived cleanup") end
        end
        active, holding = nil, nil
        if colorStep==#colors[round] then
            released=Time.frameCount
            Player.MoveTo(0,0,true)
        end
    end
end

Audio.PlaySound = function(name, ...)
    if active=="green" and name=="dang" then
        local index=#guardSides
        local vine=stems[index]
        local dx,dy=table.unpack(guardAxes[guardSides[index]])
        assert(vine.spritename=="asgore_phase2/shield_vine/stop","the stem must recoil on impact")
        local angle=math.rad(vine.rotation)
        local length=vine.width * vine.xscale
        local tipX=vine.absx + math.cos(angle)*length
        local tipY=vine.absy + math.sin(angle)*length
        assert(math.abs(tipX-Player.absx-dx*24)<1 and math.abs(tipY-Player.absy-dy*24)<1,
               "the visible stem missed the blocking edge")
        blocks=blocks+1
    end
    if active=="cyan" and name=="soul_dash" then bursts=bursts+1 end
    if active=="cyan" and name=="soul_dash_clear" then
        assert(bursts>0 and not crossedBurst[bursts], "duplicate crossing cue during one dash")
        crossedBurst[bursts]=true
    end
    assert(not (active=="orange" and name=="soul_dash"), "the orange SOUL still dashes")
    return sound(name,...)
end

local function watch(nextWave)
    wave = nextWave
    local create=wave.CreateSprite
    wave.CreateSprite=function(name,layer,...)
        local sprite=create(name,layer,...)
        if active=="cyan" and name=="ut-heart" and layer=="ArenaClipped" then
            trail[#trail+1]=sprite
        end
        if active=="orange" and name=="asgore_phase2/strikes/ember0" and layer=="ArenaClipped" then
            embers[#embers+1]=sprite
        end
        if active=="green" then
            if name=="asgore_phase2/shield_vine/rest" then
                assert(#stems+1==#guardSides,"expected one stem per attack")
                if #stems>0 then assert(not stems[#stems].isactive,"previous stem remained at its wall") end
                stems[#guardSides]=sprite
            else
                assert(name:match("^Souls/Green/"),"unexpected green wave sprite: "..name)
                shieldSprites[#shieldSprites+1]=sprite
            end
        end
        return sprite
    end
    local hit, spawn = wave.OnHit, wave.CreateProjectile
    realHit=hit
    wave.OnHit = function(p)
        if not active or holding or not p.GetVar("danger") or Player.isHurting then return end
        if p.GetVar("heat") then
            -- The orange SOUL's scorch arrives as a fire hit on the heart itself.
            assert(active=="orange", "a SOUL other than orange overheated")
            local hp=Player.hp
            hit(p)
            if Player.hp<hp then
                heatHits[round]=(heatHits[round] or 0)+1
                heatFrames[round]=heatFrames[round] or math.floor((Time.time-entered)*60+0.5)
            end
            return
        end
        -- The heat tests stand still on purpose; keep the king's brands out of them.
        if active=="orange" and not isOrangeFront(p) and (round==2 or round==11) then return end
        local hp = Player.hp
        hitFrame = Time.frameCount
        hit(p)
        if active=="cyan" then
            assert(p.GetVar("soulRule")=="cyan", "an ordinary attack reached the cyan episode")
            local ring=seeds[p]
            if ring then
                if Player.hp==hp then ring.safe,passed.cyan=true,true else ring.hurt,hurt.cyan=true,true end
            end
            for _,wall in ipairs(walls) do
                if wall.p==p then
                    if Player.hp==hp then wall.safe,passed.cyan=true,true else wall.hurt,hurt.cyan=true,true end
                end
            end
        elseif active=="orange" then
            assert(p.GetVar("danger")=="fire", "only fire belongs to the orange SOUL")
            if isOrangeFront(p) then
                for _,front in ipairs(orangeWalls) do
                    if front.p==p then
                        if Player.hp==hp then front.safe,passed.orange=true,true else front.hurt,hurt.orange=true,true end
                    end
                end
            elseif Player.hp<hp then
                brandHits=brandHits+1
            end
        elseif active=="green" and Player.hp<hp then
            assert(p.GetVar("danger")=="root" and p.GetVar("shieldSide")==4,
                   "the exposed heart should be hit by the lower stem")
            misses=misses+1
        end
    end
    wave.CreateProjectile = function(name,...)
        local p=spawn(name,...)
        -- The closing strikes after "soulHold" are not part of the episode.
        if holding then return p end
        if active=="green" then assert(name=="px","the green attack drew a detached weapon or seed") end
        assert(name~="asgore_phase1/attack/forge/lane_arrow0","a SOUL drew a direction arrow")
        if name=="ut-heart" then
            assert((round==5 and active=="yellow") or ((round==6 or round==7) and active),
                   "unexpected helper heart")
            hearts[round]=(hearts[round] or 0)+1
        elseif name=="px" then
            if active=="purple" then purpleBars=purpleBars+1 end
        end
        if active=="cyan" and name=="px" then walls[#walls+1]={p=p, x=p.x, y=p.y} end
        if active=="orange" and name=="px" then orangeWalls[#orangeWalls+1]={p=p, x=p.x, y=p.y} end
        if active=="orange" and name=="asgore_phase2/strikes/ember0" then brands=brands+1 end
        if active=="cyan" and name:match("/seed0$") then
            local ring=rings[#rings]
            if not ring or ring.born~=Time.time then
                ring={born=Time.time}
                rings[#rings+1]=ring
            end
            ring[#ring+1]=p
            seeds[p]=ring
        end
        if active=="yellow" then
            if name:match("/pod0$") then pods[#pods+1]=p end
            if name:match("/ember0$") then fans=fans+1 end
        end
        return p
    end
end

local function liveFront(list)
    for _, wall in ipairs(list) do
        local p=wall.p
        if p.isactive and p.GetVar("danger") then return wall end
    end
end

local function driveCyan()
    local first=trail[1]
    if #trail>=3 and first.isactive and first.alpha>0 and first.alpha<0.6
       and math.abs(first.absx-Player.absx)>8 then sawFadingTrail=true end
    if round==10 and lastDash and Time.time-lastDash>0.04 then
        -- Interrupt an active dash after an ordinary attack hits it.
        local seed=wave.CreateProjectile("asgore_phase2/strikes/seed0",Player.x,Player.y)
        seed.SetVar("danger","root")
        local hp=Player.hp
        realHit(seed)
        assert(Player.hp<hp,"the dash shielded an unrelated projectile")
        outsideHit=true
        seed.Remove()
        wave.EndWave()
        return
    end
    if round==1 and lastDash and not testedRecharge and Time.time-lastDash>=0.36 then
        -- A fresh press after the burst ends is still inside its recovery.
        Input.Confirm=1
        testedRecharge=true
        return
    end
    local ring=rings[#rings]
    if ring and not ring.done then
        local left,right=ring[#ring/2],ring[#ring]
        if not left.isactive or not right.GetVar("danger") then return end
        local radius=(right.x-left.x)/2
        if not ring.pressed and radius<34 and (round==1 or round==10) then
            Input.Right,Input.Up,Input.Confirm=2,2,1
            ring.pressed,lastDash,ring.fromX,ring.fromY=true,Time.time,Player.x,Player.y
        elseif ring.pressed and Time.time-lastDash>0.31 then
            diagonal=Player.x-ring.fromX>31 and Player.y-ring.fromY>31
            local dx=Player.x-(right.x+left.x)/2
            ring.escaped=dx*dx+(Player.y-right.y)^2>(radius+5)^2
            ring.done=true
        end
        return
    end
    local wall=liveFront(walls)
    if not wall or wall.pressed then return end
    local p=wall.p
    local vertical=p.sprite.xscale>p.sprite.yscale
    local delta=vertical and p.y-Player.y or p.x-Player.x
    if round==1 and wall==walls[1] then
        -- Dash away from the front: it catches the heart after the burst.
        Input[vertical and (delta>0 and "Down" or "Up") or (delta>0 and "Left" or "Right")]=2
        Input.Confirm=1
        wall.pressed,lastDash=true,Time.time
    elseif math.abs(delta)<30 then
        Input.Confirm=1
        wall.pressed,lastDash=true,Time.time
    end
end

local loop={"Right","Up","Left","Down"}
local function driveOrange()
    local frames=math.floor((Time.time-entered)*60+0.5)
    if round==2 then
        -- Stand still until the heat burns once, then keep circling.
        if heatHits[2] then
            Input[loop[math.floor(frames/30)%4+1]]=2
            local ember=embers[1]
            if ember then assert(ember.isactive) end
        else
            local ember=embers[1]
            if frames>30 and ember then assert(ember.alpha>0.2, "the embers did not gather around a still heart") end
        end
    elseif round==11 then
        Input.Left=2
    else
        Input[loop[math.floor(frames/30)%4+1]]=2
    end
end

local function drive()
    local age = Time.time-entered
    if active=="cyan" then
        driveCyan()
    elseif active=="orange" then
        driveOrange()
    elseif active=="purple" then
        if age<0.7 then Input.Up=2; Input.Right=2
        elseif age>0.85 and age<1.6 then Input.Down=2 end
        if age>0.45 and age<0.65 and Player.y==(round==3 and 54 or 27) and Player.x>15 then steps[round]=1 end
        if age>1.3 and age<1.55 and steps[round]==1 and Player.y==(round==3 and 18 or 0) then steps[round]=2 end
    elseif active=="green" then
        -- Expose only the third strike. All later changes use normal arrow edges.
        local side=guardSides[#guardSides]
        if side then
            Input[({"Right","Up","Left","Down"})[#guardSides==3 and 2 or side]]=2
            local vine=stems[#guardSides]
            local dx,dy=table.unpack(guardAxes[side])
            assert(vine.isactive and vine.absx==Player.absx+dx*46 and vine.absy==Player.absy+dy*46,
                   "the stem must start on the inside edge of its own wall")
        end
        assert(Arena.currentwidth==92 and Arena.currentheight==92,"green section lost its square")
        assert(Arena.y==148 and Player.absy==199,"the lower attacker must clear the HP readout")
        assert(Player.x==0 and Player.y==0, "green directional input moved the SOUL")
    elseif active=="yellow" and pods[1] and not pods[2] then
        if pods[1].isactive then
            local distance=pods[1].x-Player.x
            if math.abs(distance)>4 then Input[distance<0 and "Left" or "Right"]=2 end
            Input.Confirm=2
        else
            shotFirst = true
        end
    end
end

function Update()
    update()
    for _,key in ipairs(keys) do rawset(Input,key,0) end
    if GetCurrentState()=="ACTIONSELECT" then
        round=round+1
        if not patterns[round] then
            assert(passed.cyan and hurt.cyan and passed.orange and outsideHit and diagonal)
            assert(not active and released, "ending an active dash did not release its controls")
            assert(steps[3]==2 and steps[9]==2, "purple failed to switch threads in both layouts")
            assert(blocks==6 and misses==1, "green shield must block six attacks and miss one")
            assert(table.concat(guardSides,",")=="2,3,4,1,2,1,4")
            assert(#guardStarts==8,"missing the start or end of a stem attack")
            -- Each wind-up lasts at least 20 frames, so the last three beats are 32, 30 and 29.
            for i, frames in ipairs({62,53,44,36,32,30,29}) do
                assert(guardStarts[i+1]-guardStarts[i]==frames,"unexpected stem tempo on beat "..i..": "..(guardStarts[i+1]-guardStarts[i]))
            end
            assert(#pods==3 and shotFirst and fans==10, "shoot one pod and let the others fire")
            assert(hearts[5]==1 and hearts[6]==2 and hearts[7]==2,
                   "only the earned shield and the two handoff hearts should appear")
            assert(brands>0, "the king never branded the orange heart's floor")
            assert(purpleBars==10,"expected four and five threads, and the rail lance's lane in the hedge")
            assert(#shieldSprites==4 and #stems==7,"missing shield or stem")
            print("verified five SOUL controls and restored movement")
            State("DONE")
            return
        end
        originalTint, released, colorStep = Player.sprite.color32, nil, 0
        Player.hp = Player.maxhp
        assert(phaseTwoSoulsActive, "SOUL controls must run in phase 2.5")
        phaseTwoPattern, phaseTwoTarget = patterns[round], "flower"
        phaseTwoRepeat = round~=6
        nextwaves={"ASGORE_phase2_sixroots"}
        State("DEFENDING")
    elseif GetCurrentState()=="DEFENDING" then
        if Wave[1]~=wave then watch(Wave[1]) end
        if active and not holding then drive() end
        if released then
            Input.Up=2
            if Time.frameCount-released>=6 then
                assert(Player.y>0 and Player.y<44, "normal movement did not resume")
                State("ACTIONSELECT")
            end
        end
    end
end
