-- Each invocation starts a new game process against the same campaign save.
resumeAsgoreCheckpoint = true
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
-- Chara's first-time SOUL explanations have their own test.
require("Libraries/SoulLessons").skipAll()
local update, death, signal = Update, BeforeDeath, PhaseTwoSoulCue
local tick = coroutine.yield
local colors, defenses = {}, 0
-- Phase 2.0 lends the heart one SOUL in six duets of its first lap.
local openingSouls = {[2]="orange", [4]="purple", [5]="cyan", [6]="yellow", [8]="blue", [9]="green"}

function PhaseTwoSoulCue(color)
    if color~="clear" then
        if not phaseTwoSoulsActive then
            assert(openingSouls[phaseTwoRound]==color, ("unexpected %s SOUL in round %d"):format(color, phaseTwoRound))
        end
        colors[color]=true
    end
    signal(color)
end

local function waitFor(state)
    local limit=Time.frameCount+3500
    while GetCurrentState()~=state do
        assert(Time.frameCount<limit, "waiting for "..state.." in "..GetCurrentState())
        local current=GetCurrentState()
        if current=="ENEMYDIALOGUE" or current=="DIALOGRESULT" or current=="ASGORESOULS" then
            Input.Confirm=Time.frameCount%2
        end
        tick()
    end
end

local function press(key)
    Input[key]=1
    tick()
    tick()
end

local function fight(connect)
    SetAction("FIGHT")
    press("Confirm")
    waitFor("ENEMYSELECT")
    press("Confirm")
    waitFor("ATTACKING")
    if connect then
        for i=1,26 do tick() end
        press("Confirm")
    end
end

local function item()
    local before=Inventory.ItemCount
    SetAction("ITEM")
    press("Confirm")
    waitFor("ITEMMENU")
    press("Confirm")
    waitFor("DEFENDING")
    assert(Inventory.ItemCount==before-1)
end

local function defend(hits, souls)
    waitFor("DEFENDING")
    defenses=defenses+1
    assert(phaseTwoHits==hits and phaseTwoSoulsActive==souls)
    -- This replay drives the meter and inventory. Normal collision damage is
    -- covered in asgore_sixroots and exercised below in a separate death run.
    Wave[1].OnHit=function() end
end

local function cast(id)
    assert(UseAsgoreMagic(id))
    tick()
    waitFor("ACTIONSELECT")
end

local function resources()
    assert(phaseTwoHits==15 and phaseTwoRound==18 and phaseTwoSoulsActive)
    -- The SOULs topped the bag back up to eight HATE. Heal took the whole bar
    -- (150) and Mend (30) restored 24 HP with a two-turn cooldown.
    assert(phaseTwoPattern=="echo" and Inventory.ItemCount==8)
    assert(Player.hp==66 and Player.maxhp==77 and AsgoreMagicCharge()==30)
    assert(AsgoreMagicOptions(1)[7].cooldown==3 and AsgoreMagicOptions(2)[8].cooldown==1)
    assert(AsgoreMagicOptions(2)[4].available, "the burn was lost")
    for i=1,8 do assert(Inventory.GetItem(i)=="HATE") end
end

local function writeMidpoint()
    assert(phaseTwoHits==0 and phaseTwoRound==1 and phaseTwoSoulsActive==false)
    fight(false)
    defend(0,false)
    waitFor("ACTIONSELECT")
    item()
    defend(0,false)
    waitFor("ACTIONSELECT")
    for hit=1,14 do
        if hit==14 and midpointCase=="write" then
            Player.hp=30
            cast("heal")
        end
        fight(true)
        defend(hit,false)
        waitFor("ACTIONSELECT")
        assert(phaseTwoHits==hit and not phaseTwoSoulsActive)
    end
    local ordinary=midpointCase=="write"
    local connect=midpointCase~="counterOnly"
    if ordinary then
        Player.SetMaxHPShift(77,0,true,false,false)
        Player.hp=42
        cast("mend")
    else cast("counter") end
    if ordinary then
        -- Fire burns at once, so light it as the defense ends; the midpoint
        -- saves in the same call with both ticks still to come.
        local finish=DefenseEnding
        DefenseEnding=function(...)
            DefenseEnding=finish
            IgnitePlayer()
            return finish(...)
        end
    end
    fight(connect)
    defend(connect and 15 or 14,false)
    waitFor("ACTIONSELECT")
    local hits=midpointCase=="counterExtra" and 16 or 15
    assert(phaseTwoHits==hits and phaseTwoRound==18 and phaseTwoPattern=="echo" and phaseTwoSoulsActive)
    for _, color in pairs(openingSouls) do
        assert(colors[color], "expected the "..color.." SOUL in phase 2.0 before the midpoint")
    end
    if ordinary then resources() end
    print(("saved midpoint from %s at %d confirmed hits"):format(midpointCase,hits))
    State("DONE")
end

local function readMidpoint()
    resources()
    fight(false)
    if midpointCase=="die" then
        waitFor("DEFENDING")
        assert(phaseTwoHits==15 and not Player.debugInvincible)
        Player.hp=1
        while true do tick() end
    end
    defend(15,true)
    waitFor("ACTIONSELECT")
    assert(colors.cyan and colors.orange and phaseTwoHits==15 and Player.hp==64)
    item()
    defend(15,true)
    waitFor("ACTIONSELECT")
    local goal=PhaseTwoHitGoal()
    for hit=16,goal do
        fight(true)
        defend(hit,true)
        assert(phaseTwoFinalDefense == (hit==goal))
        if hit<goal then waitFor("ACTIONSELECT") end
    end
    waitFor("ASGORESOULS")
    assert(phaseTwoHits==goal and defenses==goal-13, "expected two empty turns and a defense after each real hit")
    while not phaseTwoRuinsReady do
        assert(GetCurrentState()=="ASGORESOULS", "another combat turn followed the final hit")
        Input.Confirm=Time.frameCount%2
        tick()
    end
end

local replay=coroutine.create(function()
    waitFor("ACTIONSELECT")
    if midpointCase=="resume" or midpointCase=="die" then readMidpoint() else writeMidpoint() end
end)

local transition=EnteringState
function EnteringState(nextState,oldState)
    transition(nextState,oldState)
    if midpointCase=="resume" and nextState=="DONE" then
        assert(phaseTwoHits==PhaseTwoHitGoal() and phaseTwoRuinsReady and defenses==phaseTwoHits-13)
        print(("completed the ending with %d new strikes from the saved midpoint"):format(phaseTwoHits-15))
    end
end

function BeforeDeath()
    assert(midpointCase=="die" and phaseTwoHits==15 and phaseTwoSoulsActive)
    death()
    print("midpoint defeat from live projectiles")
end

function Update()
    for _,key in ipairs({"Confirm","Cancel","Left","Right","Up","Down"}) do rawset(Input,key,0) end
    if coroutine.status(replay)~="dead" then
        local ok,err=coroutine.resume(replay)
        assert(ok,debug.traceback(replay,err))
    end
    update()
end
