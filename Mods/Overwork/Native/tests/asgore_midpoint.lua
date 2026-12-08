-- Each invocation starts a new game process against the same campaign save.
resumeAsgoreCheckpoint = true
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
-- Chara's first-time SOUL explanations have their own test.
require("Libraries/SoulLessons").skipAll()
local update, death, signal = Update, BeforeDeath, PhaseTwoSoulCue
local tick = coroutine.yield
local colors, defenses = {}, 0
-- The SOULs join after the sixth hit; the midpoint is saved on the turn after
-- it. The two empty turns and six defenses before it make that turn 9.
local soulThreshold, midpointRound = 6, 9
-- The 2.0 tutorial lends each lesson duet its SOUL every time it plays.
-- Volley follows its green SOUL with the yellow one.
local lessonSouls = {ring={"orange"}, hedge={"purple"}, switchback={"cyan"}, iris={"blue"}, volley={"green","yellow"}}

function PhaseTwoSoulCue(color)
    if color~="clear" then
        if not phaseTwoSoulsActive then
            local allowed = false
            for _, lesson in ipairs(lessonSouls[phaseTwoPattern] or {}) do allowed = allowed or lesson == color end
            assert(allowed, ("unexpected %s SOUL in the 2.0 %s duet"):format(color, tostring(phaseTwoPattern)))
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

-- The duet names the actor, so FIGHT goes straight to the meter. Only a
-- press on the meter scores; without one the meter times out.
local function fight(connect)
    local hits=phaseTwoHits
    SetAction("FIGHT")
    press("Confirm")
    waitFor("ATTACKING")
    assert(phaseTwoHits==hits, "FIGHT scored before the meter was pressed")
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

-- A spell's menu entry by id, on either page.
local function spell(id)
    for page=1,2 do
        for _, option in ipairs(AsgoreMagicOptions(page)) do
            if option.id==id then return option end
        end
    end
    error("no spell "..id)
end

local function resources()
    assert(phaseTwoHits==soulThreshold and phaseTwoRound==midpointRound and phaseTwoSoulsActive)
    -- The first duet of phase 2.5 is next. The SOULs topped the bag back up to
    -- eight HATE. Heal took the whole bar (150) and Mend (30) restored 24 HP
    -- with a two-turn cooldown.
    assert(phaseTwoPattern=="afterimage" and Inventory.ItemCount==8)
    assert(Player.hp==66 and Player.maxhp==77 and AsgoreMagicCharge()==30)
    assert(spell("heal").cooldown==3 and spell("mend").cooldown==1)
    -- A burn that is still ticking can be put out.
    assert(spell("extinguish").available, "the burn was lost")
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
    for hit=1,soulThreshold-1 do
        if hit==soulThreshold-1 and midpointCase=="write" then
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
    defend(connect and soulThreshold or soulThreshold-1,false)
    waitFor("ACTIONSELECT")
    -- The counter's free strike lands after the midpoint hit and moves on to
    -- the second duet of phase 2.5.
    local hits=midpointCase=="counterExtra" and soulThreshold+1 or soulThreshold
    local nextDuet=midpointCase=="counterExtra" and "vents" or "afterimage"
    assert(phaseTwoHits==hits and phaseTwoRound==midpointRound and phaseTwoPattern==nextDuet and phaseTwoSoulsActive)
    -- Every lesson duet lent its first SOUL; asgore_sixroots and
    -- asgore_duet_repeats check the rest of the lessons.
    for _, lesson in pairs(lessonSouls) do
        assert(colors[lesson[1]], "expected the "..lesson[1].." SOUL in phase 2.0 before the midpoint")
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
        assert(phaseTwoHits==soulThreshold and not Player.debugInvincible)
        Player.hp=1
        while true do tick() end
    end
    defend(soulThreshold,true)
    waitFor("ACTIONSELECT")
    -- A miss replays afterimage, which hands the heart cyan and then orange.
    assert(colors.cyan and colors.orange and phaseTwoHits==soulThreshold and Player.hp==64)
    assert(phaseTwoPattern=="afterimage", "a missed strike should bring the same duet back")
    item()
    defend(soulThreshold,true)
    waitFor("ACTIONSELECT")
    local goal=PhaseTwoHitGoal()
    for hit=soulThreshold+1,goal do
        fight(true)
        if hit==goal and midpointCase=="medleyDie" then
            -- Lose the final medley: the checkpoint saved after the last duet
            -- must survive the defeat (asgore_checkpoint.cmake reads it).
            waitFor("DEFENDING")
            assert(phaseTwoFinalDefense and phaseTwoPattern=="finale" and not Player.debugInvincible)
            Player.hp=1
            while true do tick() end
        end
        defend(hit,true)
        assert(phaseTwoFinalDefense == (hit==goal))
        if hit<goal then waitFor("ACTIONSELECT") end
    end
    waitFor("ASGORESOULS")
    assert(phaseTwoHits==goal and defenses==goal-soulThreshold+2, "expected two empty turns and a defense after each real hit")
    while not phaseTwoRuinsReady do
        assert(GetCurrentState()=="ASGORESOULS", "another combat turn followed the final hit")
        Input.Confirm=Time.frameCount%2
        tick()
    end
end

-- The checkpoint saved after the last duet: the menu opens one strike before
-- the final medley, and that strike leads straight into it.
local function readMedleyCheckpoint()
    local goal=PhaseTwoHitGoal()
    assert(phaseTwoHits==goal-1 and phaseTwoSoulsActive and not phaseTwoFinalDefense,
           ("expected to resume after hit %d, resumed after %d"):format(goal-1, phaseTwoHits))
    fight(true)
    defend(goal,true)
    assert(phaseTwoFinalDefense and phaseTwoPattern=="finale", "the strike from the checkpoint did not start the medley")
    waitFor("ASGORESOULS")
    while not phaseTwoRuinsReady do
        assert(GetCurrentState()=="ASGORESOULS", "another combat turn followed the final hit")
        Input.Confirm=Time.frameCount%2
        tick()
    end
end

local replay=coroutine.create(function()
    waitFor("ACTIONSELECT")
    if midpointCase=="medleyResume" then readMedleyCheckpoint()
    elseif midpointCase=="resume" or midpointCase=="die" or midpointCase=="medleyDie" then readMidpoint()
    else writeMidpoint() end
end)

local transition=EnteringState
function EnteringState(nextState,oldState)
    -- The driver mashes Confirm through dialogue. Drop the press on the frame
    -- the menu opens, so it cannot also choose FIGHT.
    if nextState=="ACTIONSELECT" then rawset(Input,"Confirm",0) end
    transition(nextState,oldState)
    if midpointCase=="resume" and nextState=="DONE" then
        assert(phaseTwoHits==PhaseTwoHitGoal() and phaseTwoRuinsReady and defenses==phaseTwoHits-soulThreshold+2)
        print(("completed the ending with %d new strikes from the saved midpoint"):format(phaseTwoHits-soulThreshold))
    elseif midpointCase=="medleyResume" and nextState=="DONE" then
        assert(phaseTwoHits==PhaseTwoHitGoal() and phaseTwoRuinsReady and defenses==1)
        print("completed the medley from its checkpoint")
    end
end

function BeforeDeath()
    if midpointCase=="medleyDie" then
        assert(phaseTwoHits==PhaseTwoHitGoal() and phaseTwoFinalDefense)
        death()
        print("medley defeat from live projectiles")
        return
    end
    assert(midpointCase=="die" and phaseTwoHits==soulThreshold and phaseTwoSoulsActive)
    death()
    print("midpoint defeat from live projectiles")
end

function Update()
    for _,key in ipairs({"Confirm","Cancel","Left","Right","Up","Down"}) do rawset(Input,key,0) end
    assert(not (enemies[1].phaseTwoActive and GetCurrentState()=="ENEMYSELECT"), "FIGHT opened target selection in phase two")
    if coroutine.status(replay)~="dead" then
        local ok,err=coroutine.resume(replay)
        assert(ok,debug.traceback(replay,err))
    end
    update()
end
