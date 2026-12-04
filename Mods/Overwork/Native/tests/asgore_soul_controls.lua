-- Play the colour episodes inside their real duets. Ignore unrelated hits so
-- the only HP changes in this replay come from the rules under test.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, signal, sound = Update, PhaseTwoSoulCue, Audio.PlaySound
local patterns = {"roots", "ring", "hedge", "volley", "bloom", "echo", "echo", "ring"}
local colors = {{"cyan"}, {"orange"}, {"purple"}, {"green"}, {"yellow"},
                {"cyan","orange"}, {"orange","cyan"}, {"orange"}}
local round, wave, active, entered, released, originalTint = 0
local colorStep, walls, bursts, lastDash, testedRecharge, outsideHit, realHit
local passed, hurt, steps = {}, {}, {}
local blocks, misses, pods, shotFirst, fans = 0, 0, {}, false, 0
local hearts, cyanBars, purpleBars, greenBars = {}, {}, 0, 0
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
        if id=="orange" then walls, bursts, lastDash = {}, 0, nil end
    elseif active then
        local tint = Player.sprite.color32
        for i=1,3 do assert(tint[i]==originalTint[i], "SOUL tint survived cleanup") end
        if active=="orange" then
            for i=#walls,1,-1 do
                if walls[i].p.GetVar("soulRule")~="orange" then table.remove(walls,i) end
            end
            if round==2 then
                assert(#walls==4 and bursts==3 and testedRecharge, "held or cooling-down Confirm fired again")
                assert(walls[1].safe and walls[2].safe and walls[3].hurt and walls[4].hurt,
                       "orange must require a timed dash for each wall")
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
    if active=="orange" and name=="toss" then bursts=bursts+1 end
    return sound(name,...)
end

local function watch(nextWave)
    wave = nextWave
    local hit, spawn = wave.OnHit, wave.CreateProjectile
    realHit=hit
    wave.OnHit = function(p)
        if not active or not p.GetVar("danger") or Player.isHurting then return end
        local hp = Player.hp
        hit(p)
        if active=="cyan" then
            assert(p.GetVar("soulRule")==active)
            local safe = not Player.isMoving
            assert((Player.hp==hp)==safe, "wrong beam collision while " .. active)
            if safe then passed[active]=true else hurt[active]=true end
        elseif active=="orange" then
            assert(p.GetVar("soulRule")=="orange" and p.GetVar("danger")=="fire")
            for i,wall in ipairs(walls) do
                if wall.p==p then
                    if Player.hp==hp then wall.safe,passed.orange=true,true
                    else
                        wall.hurt,hurt.orange=true,true
                        if round==2 and i==3 then assert(Player.isMoving,"the walking control was stationary") end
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
        if active=="yellow" then
            if name:match("/pod0$") then pods[#pods+1]=p end
            if name:match("/seed0$") then fans=fans+1 end
        end
        return p
    end
end

local function driveOrange()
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
    for i, wall in ipairs(walls) do
        local p=wall.p
        if p.isactive and p.GetVar("soulRule")=="orange" then
            local vertical=wall.y~=0
            local delta=vertical and p.y-Player.y or p.x-Player.x
            if round==2 and i==3 then
                -- Normal motion parallel to the advancing wall provides no protection.
                if p.GetVar("danger") and not wall.hurt then
                    local positive=Time.frameCount%16<8
                    Input[vertical and (positive and "Right" or "Left") or (positive and "Up" or "Down")]=2
                end
            elseif round==2 and i==4 and walls[3].hurt then
                -- Start a dash too early and keep holding the key as the wall arrives.
                Input.Confirm=wall.pressed and 2 or 1
                wall.pressed=true
            elseif not wall.pressed and p.GetVar("danger") and math.abs(delta)<30 then
                if round==2 and i==2 then
                    Input[vertical and (delta>0 and "Up" or "Down") or (delta>0 and "Right" or "Left")]=2
                    Input[vertical and "Right" or "Up"]=2
                    wall.sideStart=vertical and Player.x or Player.y
                end
                wall.pressed,lastDash=true,Time.time
                Input.Confirm=1
            elseif wall.sideStart and Time.time-lastDash>0.18 then
                local side=vertical and Player.x or Player.y
                assert(side-wall.sideStart>28,"the arrow input did not steer the diagonal dash")
                wall.sideStart=nil
            end
        end
    end
end

local function drive()
    local age = Time.time-entered
    if active=="cyan" then
        if round==1 and age>=2.38 then
            Input[Time.frameCount%16<8 and "Left" or "Right"]=2
        end
    elseif active=="orange" then
        driveOrange()
    elseif active=="purple" then
        if age<0.7 then Input.Up=2; Input.Right=2
        elseif age>0.85 and age<1.6 then Input.Down=2 end
        if age>0.45 and age<0.65 and Player.y==44 and Player.x>15 then steps.up=true end
        if age>1.3 and age<1.55 and Player.y==0 then steps.down=true end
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
            assert(passed.cyan and hurt.cyan and passed.orange and hurt.orange and outsideHit)
            assert(not active and released, "ending an active dash did not release its controls")
            assert(steps.up and steps.down, "purple failed to switch threads")
            assert(blocks==3 and misses==1, "green shield must block three sides and miss one")
            assert(#pods==3 and shotFirst and fans==10, "shoot one pod and let the others fire")
            assert(hearts[5]==1 and hearts[6]==2 and hearts[7]==2,
                   "only the earned shield and the two handoff hearts should appear")
            assert(#cyanBars==2 and cyanBars[1].GetVar("soulRule")=="cyan"
                   and cyanBars[2].GetVar("soulRule")=="cyan","cyan drew more than its two beams")
            assert(purpleBars==3 and greenBars==1,"only the three threads and the actual shield should appear")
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
