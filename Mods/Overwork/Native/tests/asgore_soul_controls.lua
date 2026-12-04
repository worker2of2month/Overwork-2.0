-- Play the colour episodes inside their real duets. Ignore unrelated hits so
-- the only HP changes in this replay come from the rules under test.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, signal, sound = Update, PhaseTwoSoulCue, Audio.PlaySound
local patterns = {"roots", "ring", "hedge", "volley", "bloom", "echo", "echo", "ring", "weave", "iris"}
local colors = {{"cyan"}, {"orange"}, {"purple"}, {"green"}, {"yellow"},
                {"cyan","orange"}, {"orange","cyan"}, {"orange"}, {"purple"}, {"cyan"}}
local round, wave, active, entered, released, originalTint = 0
local colorStep, walls, bursts, lastDash, testedRecharge, outsideHit, realHit
local passed, hurt, steps = {}, {}, {}
local blocks, misses, pods, shotFirst, fans = 0, 0, {}, false, 0
local hearts, cyanBars, purpleBars, greenBars = {}, {}, 0, 0
local rings, flames, thorns, caughtThorn, diagonal = {}, {}, {}, false, false
local trail, crossedBurst, sawFadingTrail
local keys = {"Up", "Down", "Left", "Right", "Confirm"}

function PhaseTwoSoulCue(id)
    signal(id)
    if id ~= "clear" then
        colorStep = colorStep + 1
        assert(id == colors[round][colorStep], "wrong SOUL for " .. phaseTwoPattern)
        local tint = Player.sprite.color32
        assert(tint[1]~=originalTint[1] or tint[2]~=originalTint[2] or tint[3]~=originalTint[3],
               "active SOUL kept its ordinary colour")
        active, entered = id, Time.time
        if id=="orange" then
            walls, rings, flames, bursts, lastDash = {}, {}, {}, 0, nil
            trail, crossedBurst, sawFadingTrail = {}, {}, false
        end
        if id=="cyan" then thorns={} end
    elseif active then
        local tint = Player.sprite.color32
        for i=1,3 do assert(tint[i]==originalTint[i], "SOUL tint survived cleanup") end
        if active=="orange" then
            for _,mark in ipairs(trail) do assert(not mark.isactive,"dash trail survived the orange SOUL") end
            for i=#walls,1,-1 do
                if walls[i].p.GetVar("soulRule")~="orange" then table.remove(walls,i) end
            end
            if round==2 then
                assert(#rings==3 and bursts==2 and testedRecharge, "held or cooling-down Confirm fired again")
                assert(crossedBurst[1], "the protected ring crossing made no sound")
                assert(sawFadingTrail, "no fading dash trail among "..#trail.." heart sprites")
                assert(rings[1].safe and rings[1].escaped and rings[2].hurt and rings[3].hurt,
                       "escape the first closing circle, take damage walking or dashing too early")
            elseif round==6 or round==7 then
                assert(#walls==2 and walls[1].safe and walls[2].safe, "relay dash did not cross both walls")
            end
        end
        active = nil
        if colorStep==#colors[round] then
            released=Time.frameCount
            Player.MoveTo(0,0,true)
        end
    end
end

Audio.PlaySound = function(name, ...)
    if active=="green" and name=="dang" then blocks=blocks+1 end
    if active=="orange" and name=="soul_dash" then bursts=bursts+1 end
    if active=="orange" and name=="soul_dash_clear" then
        assert(bursts>0 and not crossedBurst[bursts], "duplicate fire cue during one dash")
        crossedBurst[bursts]=true
    end
    return sound(name,...)
end

local function watch(nextWave)
    wave = nextWave
    local create=wave.CreateSprite
    wave.CreateSprite=function(name,layer,...)
        local sprite=create(name,layer,...)
        if active=="orange" and name=="ut-heart" and layer=="ArenaClipped" then
            trail[#trail+1]=sprite
        end
        return sprite
    end
    local hit, spawn = wave.OnHit, wave.CreateProjectile
    realHit=hit
    wave.OnHit = function(p)
        if not active or not p.GetVar("danger") or Player.isHurting then return end
        local hp = Player.hp
        hit(p)
        if active=="cyan" then
            if p.GetVar("soulRule")=="cyan" then
                assert((Player.hp==hp)==not Player.isMoving, "wrong cyan beam collision")
                if Player.hp==hp then passed.cyan=true else hurt.cyan=true end
            else
                assert(Player.hp<hp,"the roots must still hit a stationary heart")
                assert(round~=1,("safe lane at x%.1f y%.1f clipped thorn %.1f,%.1f on sweep %d"):format(Player.x,Player.y,p.x,p.y,#cyanBars))
                if round==10 and not Player.isMoving then caughtThorn=true end
            end
        elseif active=="orange" then
            assert(p.GetVar("soulRule")=="orange" and p.GetVar("danger")=="fire")
            local ring=flames[p]
            if ring then
                if Player.hp==hp then ring.safe,passed.orange=true,true
                else ring.hurt,hurt.orange=true,true end
            end
            for i,wall in ipairs(walls) do
                if wall.p==p then
                    if Player.hp==hp then wall.safe,passed.orange=true,true
                    else
                        wall.hurt,hurt.orange=true,true
                    end
                end
            end
        elseif active=="green" and Player.hp<hp then
            assert(p.GetVar("shieldSide")==4, "shield missed an attack it faced")
            misses=misses+1
        end
    end
    wave.CreateProjectile = function(name,...)
        local p=spawn(name,...)
        assert(name~="asgore_phase1/attack/forge/lane_arrow0","a SOUL drew a direction arrow")
        if name=="ut-heart" then
            assert((round==5 and active=="yellow") or ((round==6 or round==7) and active),
                   "unexpected helper heart")
            hearts[round]=(hearts[round] or 0)+1
        elseif name=="px" then
            if active=="cyan" and round==1 then cyanBars[#cyanBars+1]=p end
            if active=="purple" then purpleBars=purpleBars+1 end
            if active=="green" then greenBars=greenBars+1 end
        end
        if active=="orange" and name=="px" then walls[#walls+1]={p=p, x=p.x, y=p.y} end
        if active=="orange" and name:match("/ember0$") and (round==2 or round==8) then
            local ring=rings[#rings]
            if not ring or ring.born~=Time.time then
                ring={born=Time.time}
                rings[#rings+1]=ring
            end
            ring[#ring+1]=p
            flames[p]=ring
        end
        if active=="cyan" and name:match("/briar2$") then thorns[#thorns+1]=p end
        if active=="yellow" then
            if name:match("/pod0$") then pods[#pods+1]=p end
            if name:match("/seed0$") then fans=fans+1 end
        end
        return p
    end
end

local function driveOrange()
    local first=trail[1]
    if #trail>=3 and first.isactive and first.alpha>0 and first.alpha<0.6
       and math.abs(first.absx-Player.absx)>8 then sawFadingTrail=true end
    if round==8 and lastDash and Time.time-lastDash>0.04 then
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
    if round==2 and lastDash and not testedRecharge and Time.time-lastDash>=0.30 then
        -- A fresh press after the burst ends is still inside its recovery.
        Input.Confirm=1
        testedRecharge=true
        return
    end
    if round==2 or round==8 then
        local ring=rings[#rings]
        if not ring then return end
        local left,right=ring[#ring/2],ring[#ring]
        if not left.isactive or not right.GetVar("danger") then return end
        local radius=(right.x-left.x)/2
        if #rings==1 then
            if not ring.pressed and radius<34 then
                Input.Right,Input.Up,Input.Confirm=2,2,1
                ring.pressed,lastDash,ring.fromX,ring.fromY=true,Time.time,Player.x,Player.y
            elseif ring.pressed and Time.time-lastDash>0.22 then
                diagonal=Player.x-ring.fromX>31 and Player.y-ring.fromY>31
                local dx=Player.x-(right.x+left.x)/2
                ring.escaped=dx*dx+(Player.y-right.y)^2>(radius+5)^2
            end
        elseif #rings==2 then
            Input.Left=2
        elseif not ring.pressed then
            -- Waste the dash toward the nearest edge; keeping Confirm down
            -- cannot launch another dash when the circle closes.
            Input.Left=2
            Input.Confirm=1
            ring.pressed=true
        else
            Input.Confirm=2
        end
        return
    end
    for _, wall in ipairs(walls) do
        local p=wall.p
        if p.isactive and p.GetVar("soulRule")=="orange" then
            local vertical=wall.y~=0
            local delta=vertical and p.y-Player.y or p.x-Player.x
            if not wall.pressed and p.GetVar("danger") and math.abs(delta)<30 then
                wall.pressed,lastDash=true,Time.time
                Input.Confirm=1
            end
        end
    end
end

local function drive()
    local age = Time.time-entered
    if active=="cyan" then
        if round==1 then
            local beam=cyanBars[#cyanBars]
            if beam and beam.isactive then
                local vertical=beam.sprite.xscale>beam.sprite.yscale
                local coordinates={}
                for _,p in ipairs(thorns) do
                    if p.isactive then coordinates[#coordinates+1]=vertical and p.x or p.y end
                end
                table.sort(coordinates)
                local gap
                for i=2,#coordinates do
                    if coordinates[i]-coordinates[i-1]>16 then gap=(coordinates[i]+coordinates[i-1])/2 end
                end
                if gap then
                    local delta=gap-(vertical and Player.x or Player.y)
                    if math.abs(delta)>3 then
                        Input[vertical and (delta>0 and "Right" or "Left") or (delta>0 and "Up" or "Down")]=2
                    elseif #cyanBars==2 and beam.GetVar("danger") then
                        Input[Time.frameCount%12<6 and "Right" or "Left"]=2
                    end
                end
            end
        end
    elseif active=="orange" then
        driveOrange()
    elseif active=="purple" then
        if age<0.7 then Input.Up=2; Input.Right=2
        elseif age>0.85 and age<1.6 then Input.Down=2 end
        if age>0.45 and age<0.65 and Player.y==(round==3 and 54 or 27) and Player.x>15 then steps[round]=1 end
        if age>1.3 and age<1.55 and steps[round]==1 and Player.y==(round==3 and 18 or 0) then steps[round]=2 end
    elseif active=="green" then
        -- The late duet strikes up, left, down, right. Expose the lower side.
        Input[age<1.5 and "Up" or age<2.9 and "Left" or age<4.2 and "Up" or "Right"]=2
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
            assert(passed.cyan and hurt.cyan and caughtThorn and passed.orange and hurt.orange and outsideHit and diagonal)
            assert(not active and released, "ending an active dash did not release its controls")
            assert(steps[3]==2 and steps[9]==2, "purple failed to switch threads in both layouts")
            assert(blocks==3 and misses==1, "green shield must block three sides and miss one")
            assert(#pods==3 and shotFirst and fans==10, "shoot one pod and let the others fire")
            assert(hearts[5]==1 and hearts[6]==2 and hearts[7]==2,
                   "only the earned shield and the two handoff hearts should appear")
            assert(#cyanBars==2 and cyanBars[1].GetVar("soulRule")=="cyan"
                   and cyanBars[2].GetVar("soulRule")=="cyan","cyan drew more than its two beams")
            assert(purpleBars==9 and greenBars==1,"expected four and five threads across the two purple layouts")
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
        if active then drive() end
        if released then
            Input.Up=2
            if Time.frameCount-released>=6 then
                assert(Player.y>0 and Player.y<44, "normal movement did not resume")
                State("ACTIONSELECT")
            end
        end
    end
end
