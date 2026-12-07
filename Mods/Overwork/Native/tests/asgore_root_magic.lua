resumeAsgoreCheckpoint = true
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, signal = Update, PhaseTwoSignal
local anchored, pulls = 0, 0
local markX
local ringOpenings, deliberateHits = {}, 0
local createBar, createText = CreateBarWithSprites, CreateText
local meter, meterLabel
local menuLabels = {}
function CreateBarWithSprites(...)
    local bar = createBar(...)
    if not meter then meter = bar end
    return bar
end
function CreateText(content, ...)
    local text = createText(content, ...)
    if meter and not meterLabel and content == "" then meterLabel = text end
    if type(content) == "string" then
        local title = content:match("^%[font:uidialog%]%[instant%](.+)$")
        if title then
            local spellName = title:match("^(.-) %(%d+ [^%)]+%)$")
            menuLabels[spellName or title] = text
        end
    end
    return text
end
local function checkMeter(charge)
    assert(meterLabel.alpha > 0 and math.abs(meter.currentFill-charge/150) < 0.001)
    assert(meterLabel.absx > UI.hptext.absx + UI.hptext.GetTextWidth() + 2)
    assert(meterLabel.absx + meterLabel.GetTextWidth() + 2 < meter.background.absx)
end
function PhaseTwoSignal(hint)
    if hint == "anchored" then
        assert(math.abs(Player.x-markX) > 40, "anchor moved the player back")
        anchored = anchored + 1
    elseif hint == "pull" then
        assert(Player.x==0 and Player.y==0 and phaseTwoTeleporting)
        pulls = pulls + 1
    end
    return signal(hint)
end

local frame = coroutine.yield
local function press(key)
    Input[key] = 1
    frame()
    frame()
end
local function waitFor(state, frames)
    local deadline = Time.frameCount + (frames or 1500)
    while GetCurrentState() ~= state do
        assert(Time.frameCount < deadline, "waiting for "..state.." in "..GetCurrentState())
        if GetCurrentState() == "DIALOGRESULT" or GetCurrentState() == "ENEMYDIALOGUE" then
            Input.Confirm = Time.frameCount % 2
        end
        frame()
    end
end
local function cast(index, page)
    page = page or 2
    assert(not UI.hatebtn.shader.isactive)
    local spells, _, pages = AsgoreMagicOptions(page)
    assert(#spells == (page == 2 and 8 or 7) and pages == 2 and spells[index].available)
    local before = AsgoreMagicCharge()
    SetAction("HATE")
    press("Confirm")
    waitFor("ASGOREMAGIC")
    if page == 1 then press("Menu") end
    for _, opt in ipairs(spells) do
        assert(menuLabels[opt.label].isactive and menuLabels[opt.cost.." HATE"].isactive)
    end
    for _=1,math.floor((index-1)/2) do press("Down") end
    if index%2==0 then press("Right") end
    press("Confirm")
    waitFor("ASGORESPELL")
    press("Confirm")
    waitFor("ACTIONSELECT")
    assert(UI.hatebtn.shader.isactive and AsgoreMagicCharge() == before-spells[index].cost)
    for _, opt in ipairs(AsgoreMagicOptions(page)) do assert(not opt.available) end
end

local function largestAngularGap(seeds)
    -- Recover the circle from three well-separated seed centers, then measure
    -- the largest free arc, including the wrap across -pi/pi.
    assert(#seeds >= 6, "no visible ring of seeds")
    local a, b, c = seeds[1], seeds[1+math.floor(#seeds/3)], seeds[1+math.floor(2*#seeds/3)]
    local bx,by,cx,cy = b[1]-a[1],b[2]-a[2],c[1]-a[1],c[2]-a[2]
    local det = 2*(bx*cy-by*cx)
    assert(math.abs(det)>1, "ring centers are collinear")
    local u,v=bx*bx+by*by,cx*cx+cy*cy
    local x,y=a[1]+(u*cy-v*by)/det,a[2]+(bx*v-cx*u)/det
    local radius=math.sqrt((x-a[1])^2+(y-a[2])^2)
    local angles={}
    for _,p in ipairs(seeds) do
        local dx,dy=p[1]-x,p[2]-y
        assert(math.abs(math.sqrt(dx*dx+dy*dy)-radius)<2, "mixed separate rings in one sample")
        angles[#angles+1]=math.atan(dy,dx)
    end
    table.sort(angles)
    local gap=2*math.pi+angles[1]-angles[#angles]
    for i=2,#angles do gap=math.max(gap,angles[i]-angles[i-1]) end
    return gap
end

-- Hard scales every phase-two hit by 1.15 before magic reduces it.
-- Fire is the first phase's: one point through DEF and no invulnerability.
local function hard(base) return math.floor(base * 1.15 + 0.5) end
local expectedDamage = {fire=1, root=hard(16), trident=hard(18)}
-- Roots and the spear cost 4 max HP, fire 1. Reduced hits cost a share of it.
local function expectedMaxLoss(kind, damage)
    if damage == 0 then return 0 end
    if kind == "fire" then return 1 end
    return math.max(1, math.floor(4 * damage / expectedDamage[kind] + 0.5))
end
local function defend(spell, testHit, expectCounter, protectedDamage, maxLoss)
    local startHits = phaseTwoHits
    local round = phaseTwoRound
    local ring = phaseTwoPattern=="ring"
    SetAction("FIGHT")
    press("Confirm")
    waitFor("ENEMYSELECT")
    local ringTarget = phaseTwoRingTarget == "king" and 1 or 2
    local strike = expectCounter or (ring and (round%2==1 and 1 or 2) ~= ringTarget)
    if strike and Player.lastenemychosen~=ringTarget then press("Down") end
    press("Confirm")
    waitFor("ATTACKING")
    -- Across a thirteen-wave rotation the fallback target swaps on each ring.
    if strike then
        for _=1,27 do frame() end
        deliberateHits=deliberateHits+1
        press("Confirm")
    end
    waitFor("DEFENDING")
    local wave = assert(Wave[1])
    assert(phaseTwoSpell==spell and phaseTwoHits==deliberateHits)
    assert(phaseTwoHits==startHits + (strike and 1 or 0))
    local actualHit = wave.OnHit
    wave.OnHit = function() end
    if spell == "anchor" then
        local createSprite = wave.CreateSprite
        wave.CreateSprite = function(name, layer, ...)
            assert(name ~= "px" or layer ~= "Default", "a blocked recall dimmed the screen")
            return createSprite(name, layer, ...)
        end
    end
    local spawn, seeds, lanes = wave.CreateProjectile, {}, {}
    local firstSeedTick, firstRootTick
    local dodgeX
    wave.CreateProjectile = function(name, x, y, ...)
        if ring and name:match("/seed0$") then
            firstSeedTick=firstSeedTick or Time.frameCount
            if firstSeedTick==Time.frameCount then seeds[#seeds+1]={x,y} end
        end
        -- The next volley runs across these lanes and can start before they expire.
        if round==1 and name=="asgore_phase2/strikes/briar0" then
            firstRootTick=firstRootTick or Time.frameCount
            if firstRootTick==Time.frameCount then lanes[x]=true end
        end
        -- Move off the mark to make the return to centre observable.
        if name == "asgore_phase2/memory" and not dodgeX then
            markX = x
            dodgeX = x > 0 and -105 or 105
        end
        return spawn(name,x,y,...)
    end
    local startHP, startMax = Player.hp, Player.maxhp
    if testHit then
        local probe = wave.CreateProjectile("px",0,0)
        probe.SetVar("danger",testHit)
        if spell == "chain" then
            for i=1,3 do
                actualHit(probe)
                actualHit(probe) -- Contacts in the same volley share a shield charge.
                assert(Player.hp == startHP and not Player.isHurting)
                for tick=1,46 do frame() end
            end
        elseif spell == "scorch" or spell == "rime" then
            actualHit(probe)
            assert(Player.hp == startHP and not Player.isHurting)
            for tick=1,65 do frame() end
        end
        actualHit(probe)
        local expected = protectedDamage or expectedDamage[testHit]
        assert(Player.hp == startHP-expected and Player.isHurting == (expected > 0 and testHit ~= "fire"),
               "wrong damage for " .. testHit)
        local lost = maxLoss or expectedMaxLoss(testHit, expected)
        assert(Player.maxhp == startMax-lost,
               ("%s cost %d max HP, expected %d"):format(testHit, startMax-Player.maxhp, lost))
        probe.Remove()
    end
    -- Count only income from the wave and Counter at its end; the preceding
    -- contact may have its own HATE income.
    local afterContacts = AsgoreMagicCharge()
    local lastAnchor = anchored
    while GetCurrentState() == "DEFENDING" do
        if anchored > lastAnchor then
            local probe = wave.CreateProjectile("px",0,0)
            probe.SetVar("danger","trident")
            actualHit(probe)
            probe.Remove()
            assert(Player.hp == startHP and not Player.isHurting, "anchor did not protect the recall")
            lastAnchor = anchored
        end
        if dodgeX and not phaseTwoTeleporting then Player.MoveTo(dodgeX,35,true) end
        frame()
    end
    if round==1 then
        -- Two lanes either side of the aim, at the tier's spacing, and none in the middle.
        local spacing
        for x in pairs(lanes) do spacing = math.abs(x) end
        assert(spacing and spacing > 0 and lanes[-spacing] and lanes[spacing] and not lanes[0],
               "breach left middle lane live")
    end
    if ring then ringOpenings[spell=="breach" and "breach" or "plain"]=largestAngularGap(seeds) end
    local reward = 30 + (expectCounter and 45 or 0)
    local expectedCharge = math.min(150, afterContacts + reward)
    assert(AsgoreMagicCharge()==expectedCharge,
           ("turn %d expected reward %d, had %d -> %d"):format(round,reward,afterContacts,AsgoreMagicCharge()))
    if expectCounter then
        assert(GetCurrentState()=="ASGORECOUNTER" and phaseTwoTarget==phaseTwoRingTarget)
        deliberateHits=deliberateHits+1
        if deliberateHits == PhaseTwoHitGoal() then
            waitFor("DEFENDING")
            assert(phaseTwoFinalDefense and phaseTwoPattern == "finale")
            Wave[1].OnHit = function() end
            waitFor("ASGORESOULS", 2400)
            assert(expectedCharge + 30 < 150, "the HATE cap masks the finale reward")
            assert(not phaseTwoFinalDefense and AsgoreMagicCharge()==expectedCharge+30)
        else
            waitFor("ENEMYDIALOGUE")
            waitFor("ACTIONSELECT")
        end
    else
        assert(GetCurrentState()=="ACTIONSELECT")
    end
    assert(phaseTwoHits==deliberateHits, "wrong number of manual and counter strikes")
    assert(phaseTwoRound==round+(deliberateHits == PhaseTwoHitGoal() and 2 or 1))
end

local replay = coroutine.create(function()
    waitFor("ACTIONSELECT")
    frame()
    assert(AsgoreMagicCharge()==145, "phase two checkpoint truncated at 100")
    checkMeter(145)
    assert(not AsgoreMagicOptions(2)[2].available)
    cast(1); defend("breach","root",false,math.ceil(hard(16)/2))
    cast(1); defend("breach")
    cast(2); defend("anchor")
    assert(anchored==1 and pulls==0)
    cast(3); defend("chain","trident")
    cast(2,1); defend(nil,false,true) -- A clean defense earns a second strike on the same target.
    cast(2,1); defend(nil,"root")  -- A hit consumes Counter.
    cast(3); defend("chain")     -- An unused shield lasts one defense.
    defend(nil,"root")
    while phaseTwoRound<12 do defend(nil) end
    cast(7,1)
    assert(Player.hp==Player.maxhp, "Heal did not restore full health before the burn tests")
    defend(nil)
    local cap, hp = Player.maxhp, Player.hp
    defend(nil,"fire")
    -- As in the first phase, the burn starts at once and ends within the wave.
    assert(Player.hp==hp-3 and Player.maxhp==cap-1 and not AsgoreMagicOptions(2)[4].available,
           "fire did not burn for two points during its own wave")
    cap, hp = Player.maxhp, Player.hp
    IgnitePlayer()
    assert(AsgoreMagicOptions(2)[4].available, "an ignition left nothing to put out")
    for i=1,62 do frame() end
    assert(Player.hp==hp-1, "phase two burn waited for the next defense")
    cast(4)
    hp=Player.hp
    for i=1,70 do frame() end
    assert(Player.hp==hp, "Extinguish left the second tick")
    defend(nil,"fire",false,1,0)
    assert(Player.hp==hp-1 and Player.maxhp==cap and not AsgoreMagicOptions(2)[4].available,
           "Extinguish let fire burn during the wave")
    IgnitePlayer()
    hp=Player.hp
    cast(5); defend("rime","fire",false,0)
    assert(Player.hp==hp, "rime did not extinguish the burn")
    assert(Player.maxhp==cap and not AsgoreMagicOptions(2)[4].available,"rime allowed a new burn")
    cast(6); defend("scorch","root",false,0)
    hp=Player.hp
    cast(7); defend("sap")
    assert(Player.hp==math.min(Player.maxhp,hp+30),"sap did not heal after the defense")

    Player.hp = Player.maxhp
    hp = Player.hp
    cast(3,1); defend(nil,"fire",false,1)
    assert(Player.hp == hp-2, "Armor did not reduce the burn")
    defend(nil)
    cast(4,1); defend(nil,"root",false,math.ceil(hard(16)/3))
    defend(nil,"trident",false,1) -- Endure waited for the spear and stacked with Armor.
    defend(nil,"trident",false,math.ceil(hard(18)/3))
    assert(not AsgoreMagicOptions(1)[3].available)
    defend(nil,"root",false,math.ceil(hard(16)/3))
    assert(AsgoreMagicOptions(1)[3].available, "Armor should expire after six defenses")
    cast(4,1); defend(nil,"trident",false,2)
    cast(5,1); defend(nil,"trident",false,math.ceil(hard(18)/3))

    local function mend() return AsgoreMagicOptions(2)[8] end
    local maxHP = Player.maxhp
    Player.hp = maxHP
    local charge = AsgoreMagicCharge()
    assert(mend().id == "mend" and mend().cost == 30 and not mend().available)
    assert(not UseAsgoreMagic("mend") and AsgoreMagicCharge() == charge)
    -- Mend restores up to 24 HP and is ready again after two defenses.
    Player.hp = maxHP - 30
    cast(8)
    assert(Player.hp == maxHP - 6 and Player.maxhp == maxHP and mend().cooldown == 2)
    -- Spend charge while Mend cools down so that both the last counter and
    -- the following defense can pay their full reward without hitting the cap.
    -- The turn's cast went to Mend, so the first cooldown turn casts nothing.
    local wards = {[0]={3, "chain"}}
    for remaining = 1, 0, -1 do
        local ward = wards[remaining]
        if ward then cast(ward[1]) end
        defend(ward and ward[2])
        assert(mend().cooldown == remaining and mend().available == (remaining == 0))
        if remaining > 0 then
            charge = AsgoreMagicCharge()
            assert(not UseAsgoreMagic("mend") and AsgoreMagicCharge() == charge)
        end
    end
    cast(8)
    assert(Player.hp == maxHP and Player.maxhp == maxHP, "Mend exceeded the current health cap")
    assert(ringOpenings.breach > ringOpenings.plain + math.rad(25),
           "Breach did not expand the navigable angle of the real ring")
    print(("ring gap for %s: %.0f to %.0f degrees"):format(
          phaseTwoRingTarget or "flower",math.deg(ringOpenings.plain),math.deg(ringOpenings.breach)))
    defend(nil)
    -- Keep the closing rewards below the 150 cap so the finale's 30 still shows.
    cast(3); defend("chain")
    phaseTwoHits = PhaseTwoHitGoal() - 2
    deliberateHits = phaseTwoHits
    cast(2,1); defend(nil,false,true) -- The next-to-last manual hit, then the counter ends the duet.
    print("phase two HATE, counter and three shield charges verified")
    State("DONE")
end)

function Update()
    for _, key in ipairs({"Confirm","Cancel","Menu","Left","Right","Up","Down"}) do rawset(Input,key,0) end
    local ok, err=coroutine.resume(replay)
    assert(ok,debug.traceback(replay,err))
    update()
end
