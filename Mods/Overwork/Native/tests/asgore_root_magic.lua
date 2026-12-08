-- Root magic in phase two, from the phase-two checkpoint: chain, rime, breach,
-- sap and mend, each of which works on any wave. Breach is measured on the
-- halo of seeds of phase 2.5's ring, which is always struck at the king.
resumeAsgoreCheckpoint = true
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local soulThreshold = 6
local rootIds = {"chain", "rime", "breach", "sap", "mend"}
local update, signal = Update, PhaseTwoSignal
local pulls = 0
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
    if hint == "pull" then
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
    assert(#spells == (page == 2 and #rootIds or 7) and pages == 2 and spells[index].available)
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
-- The 2.0 tutorial hurts a quarter less than the 2.5 fight.
local expectedDamage = setmetatable({}, {__index = function(_, kind)
    if kind == "fire" then return 1 end
    if phaseTwoSoulsActive then return hard(kind == "root" and 16 or 18) end
    return hard(kind == "root" and 12 or 14)
end})
-- Roots and the spear cost 4 max HP, fire 1. Reduced hits cost a share of it.
local function expectedMaxLoss(kind, damage)
    if damage == 0 then return 0 end
    if kind == "fire" then return 1 end
    return math.max(1, math.floor(4 * damage / expectedDamage[kind] + 0.5))
end
-- strike: press the meter, which scores a hit and moves on to the next duet.
-- Otherwise the meter times out and the same duet plays again.
-- onFrame(n, hit): called on each frame n of the attack; hit(kind) lands a
-- contact of that danger. Returns the frames the attack lasted.
local function defend(spell, testHit, expectCounter, protectedDamage, maxLoss, strike, onFrame)
    local startHits = phaseTwoHits
    local round = phaseTwoRound
    local ring = phaseTwoPattern=="ring"
    local roots = phaseTwoPattern=="roots"
    -- The tutorial's ring throws no halo of seeds.
    local measuredRing = ring and phaseTwoSoulsActive
    local duetTarget = phaseTwoTarget
    strike = expectCounter or strike
    -- The duet names the actor, so FIGHT goes straight to the meter.
    SetAction("FIGHT")
    press("Confirm")
    waitFor("ATTACKING")
    assert(phaseTwoHits==startHits, "FIGHT scored before the meter was pressed")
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
    local spawn, seeds, lanes, spawned = wave.CreateProjectile, {}, {}, {}
    local firstSeedTick, firstRootTick
    local dodgeX
    wave.CreateProjectile = function(name, x, y, ...)
        if ring and name:match("/seed0$") then
            firstSeedTick=firstSeedTick or Time.frameCount
            if firstSeedTick==Time.frameCount then seeds[#seeds+1]={x,y} end
        end
        -- The next volley runs across these lanes and can start before they expire.
        if roots and spell=="breach" and name=="asgore_phase2/strikes/briar0" then
            firstRootTick=firstRootTick or Time.frameCount
            if firstRootTick==Time.frameCount then lanes[x]=true end
        end
        -- Move off the mark to make the return to centre observable.
        if name == "asgore_phase2/memory" and not dodgeX then
            markX = x
            dodgeX = x > 0 and -105 or 105
        end
        local p = spawn(name,x,y,...)
        spawned[#spawned+1] = p
        return p
    end
    -- The wave's live hazards within Chain Break's 60 px of the heart, and beyond.
    local function liveHazards()
        local near, far = {}, {}
        for _, p in ipairs(spawned) do
            if p.isactive and p.GetVar("danger") then
                local inside = (p.x-Player.x)^2 + (p.y-Player.y)^2 <= 56^2
                local outside = (p.x-Player.x)^2 + (p.y-Player.y)^2 > 64^2
                if inside then near[#near+1] = p elseif outside then far[#far+1] = p end
            end
        end
        return near, far
    end
    local startHP, startMax = Player.hp, Player.maxhp
    if testHit then
        -- The probe is not one of the wave's hazards.
        local probe = spawn("px",0,0)
        probe.SetVar("danger",testHit)
        if spell == "chain" then
            -- Wait for hazards both round the heart and away from it: a
            -- break clears only the near ones.
            local near, far
            for _=1,600 do
                near, far = liveHazards()
                if #near > 0 and #far > 0 then break end
                frame()
            end
            assert(#near > 0 and #far > 0, "no live hazards near and far from the heart")
            startHP, startMax = Player.hp, Player.maxhp
            for i=1,2 do
                actualHit(probe)
                actualHit(probe) -- Contacts in the same volley share a shield charge.
                assert(Player.hp == startHP and not Player.isHurting)
                if i == 1 then
                    local kept = false
                    for _, p in ipairs(near) do assert(not p.isactive, "Chain Break left a hazard by the heart") end
                    for _, p in ipairs(far) do kept = kept or p.isactive end
                    assert(kept, "Chain Break cleared hazards far from the heart")
                end
                for tick=1,46 do frame() end
            end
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
    local frames = 0
    local function hit(kind)
        local probe = spawn("px",0,0)
        probe.SetVar("danger",kind)
        actualHit(probe)
        probe.Remove()
        afterContacts = AsgoreMagicCharge()
    end
    while GetCurrentState() == "DEFENDING" do
        frames = frames + 1
        if onFrame then onFrame(frames, hit) end
        if dodgeX and not phaseTwoTeleporting then Player.MoveTo(dodgeX,35,true) end
        frame()
    end
    if roots and spell=="breach" then
        -- Two lanes either side of the aim, at the tier's spacing, and none in the middle.
        local spacing
        for x in pairs(lanes) do spacing = math.abs(x) end
        assert(spacing and spacing > 0 and lanes[-spacing] and lanes[spacing] and not lanes[0],
               "breach left middle lane live")
    end
    if measuredRing and (spell=="breach" or not spell) then
        ringOpenings[spell=="breach" and "breach" or "plain"]=largestAngularGap(seeds)
    end
    local reward = 30 + (expectCounter and 45 or 0)
    local expectedCharge = math.min(150, afterContacts + reward)
    assert(AsgoreMagicCharge()==expectedCharge,
           ("turn %d expected reward %d, had %d -> %d"):format(round,reward,afterContacts,AsgoreMagicCharge()))
    if expectCounter then
        -- The counter strikes the same actor: the duet's own target.
        assert(GetCurrentState()=="ASGORECOUNTER" and phaseTwoTarget==duetTarget)
        deliberateHits=deliberateHits+1
        if deliberateHits == PhaseTwoHitGoal() then
            waitFor("DEFENDING")
            assert(phaseTwoFinalDefense and phaseTwoPattern == "finale")
            Wave[1].OnHit = function() end
            -- The final medley runs 44-54 seconds.
            waitFor("ASGORESOULS", 3600)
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
    return frames
end

local replay = coroutine.create(function()
    waitFor("ACTIONSELECT")
    frame()
    assert(AsgoreMagicCharge()==145, "phase two checkpoint truncated at 100")
    checkMeter(145)
    local options = AsgoreMagicOptions(2)
    assert(#options == #rootIds)
    for i, id in ipairs(rootIds) do assert(options[i].id == id, "root magic out of order at " .. i) end
    -- Nothing depends on the coming duet: only Sap and Mend wait, for lost HP,
    -- and Chara says why as she does for Mend.
    for i = 1, 3 do assert(options[i].available, rootIds[i] .. " depends on the wave") end
    assert(Player.hp == Player.maxhp)
    for i = 4, 5 do
        assert(not options[i].available and options[i].charaSpeaking and options[i].reason == options[5].reason,
               rootIds[i] .. " can be cast at full HP")
    end
    assert(not UseAsgoreMagic("sap") and AsgoreMagicCharge() == 145)
    -- Roots plays until the first hit, which moves the tutorial on.
    cast(3); defend("breach","root",false,math.ceil(hard(12)/2),nil,true)
    cast(1); defend("chain","trident") -- Two charges, each clearing only round the heart.
    cast(2,1); defend(nil,false,true) -- A clean defense earns a second strike on the same target.
    cast(2,1); defend(nil,"root")  -- A hit consumes Counter.
    cast(1); defend("chain")     -- An unused shield lasts one defense.
    defend(nil,"root")
    -- The sixth hit unlocks the SOULs. Phase 2.5 opens with afterimage.
    phaseTwoHits, deliberateHits = soulThreshold-1, soulThreshold-1
    defend(nil,false,false,nil,nil,true)
    assert(phaseTwoSoulsActive and phaseTwoPattern=="afterimage")
    -- Rime: the meter times out, so the same afterimage plays with the spell
    -- and then without it. Its attack clock runs about 15 % slower.
    cast(2); local slow = defend("rime")
    local plain = defend(nil)
    assert(phaseTwoPattern=="afterimage")
    assert(slow > plain * 1.10 and slow < plain * 1.20,
           ("rime stretched afterimage from %d to %d frames"):format(plain, slow))
    print(("rime: afterimage %d -> %d frames"):format(plain, slow))
    -- Ring is the fourteenth duet of phase 2.5 and its target is the king.
    local ringIndex = 14
    phaseTwoHits, deliberateHits = soulThreshold+ringIndex-2, soulThreshold+ringIndex-2
    defend(nil,false,false,nil,nil,true)
    assert(phaseTwoPattern=="ring" and phaseTwoTarget=="king")
    cast(3); defend("breach")
    -- The meter timed out, so the same ring plays again without Breach.
    assert(phaseTwoPattern=="ring", "a missed strike should bring the ring back")
    defend(nil)
    while phaseTwoRound<12 do defend(nil) end
    cast(7,1)
    assert(Player.hp==Player.maxhp, "Heal did not restore full health before the burn tests")
    defend(nil)
    -- Extinguish is on the first page; it can only be cast while burning.
    local function extinguish() return AsgoreMagicOptions(1)[6] end
    local cap, hp = Player.maxhp, Player.hp
    defend(nil,"fire")
    -- As in the first phase, the burn starts at once and ends within the wave.
    assert(Player.hp==hp-3 and Player.maxhp==cap-1 and not extinguish().available,
           "fire did not burn for two points during its own wave")
    cap, hp = Player.maxhp, Player.hp
    IgnitePlayer()
    assert(extinguish().id == "extinguish" and extinguish().available, "an ignition left nothing to put out")
    for i=1,62 do frame() end
    assert(Player.hp==hp-1, "phase two burn waited for the next defense")
    cast(6,1)
    hp=Player.hp
    for i=1,70 do frame() end
    assert(Player.hp==hp, "Extinguish left the second tick")
    defend(nil,"fire",false,1,0)
    assert(Player.hp==hp-1 and Player.maxhp==cap and not extinguish().available,
           "Extinguish let fire burn during the wave")
    -- Rime puts the burn out and fire cannot catch for its wave: a touch costs
    -- its point of HP, but neither a burn nor max HP.
    IgnitePlayer()
    hp=Player.hp
    cast(2); defend("rime","fire",false,1,0)
    assert(Player.hp==hp-1, "rime did not put the burn out")
    assert(Player.maxhp==cap and not extinguish().available,"rime allowed a new burn")
    -- Sap: 2 HP for every 3 s of the attack without a hit. A root 150 frames
    -- in restarts the count, so the first drop comes 180 frames after it.
    Player.hp = Player.maxhp - 40
    local rises, last, hitAt = {}, nil, 150
    cast(4)
    hp = Player.hp
    defend("sap", false, false, nil, nil, false, function(n, hit)
        if last and Player.hp > last then rises[#rises+1] = {at = n, gain = Player.hp - last} end
        if n == hitAt then hit("root") end
        last = Player.hp
    end)
    assert(#rises >= 2, "sap healed fewer than twice in a clean stretch")
    assert(rises[1].at >= hitAt + 178 and rises[1].at <= hitAt + 184,
           ("the first drop of sap came %d frames after the hit"):format(rises[1].at - hitAt))
    for i, rise in ipairs(rises) do
        assert(rise.gain == 2, "sap healed " .. rise.gain)
        if i > 1 then assert(rise.at - rises[i-1].at >= 178, "sap healed too often") end
    end
    assert(Player.hp == hp - hard(16) + 2 * #rises, "sap healed outside its drops")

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

    local function mend() return AsgoreMagicOptions(2)[5] end
    local maxHP = Player.maxhp
    Player.hp = maxHP
    local charge = AsgoreMagicCharge()
    assert(mend().id == "mend" and mend().cost == 30 and not mend().available)
    assert(not UseAsgoreMagic("mend") and AsgoreMagicCharge() == charge)
    -- Mend restores up to 24 HP and is ready again after two defenses.
    Player.hp = maxHP - 30
    cast(5)
    assert(Player.hp == maxHP - 6 and Player.maxhp == maxHP and mend().cooldown == 2)
    -- Spend charge while Mend cools down so that both the last counter and
    -- the following defense can pay their full reward without hitting the cap.
    -- The turn's cast went to Mend, so the first cooldown turn casts nothing.
    local wards = {[0]={1, "chain"}}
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
    cast(5)
    assert(Player.hp == maxHP and Player.maxhp == maxHP, "Mend exceeded the current health cap")
    assert(ringOpenings.breach > ringOpenings.plain + math.rad(25),
           "Breach did not expand the navigable angle of the real ring")
    print(("ring gap for %s: %.0f to %.0f degrees"):format(
          "king",math.deg(ringOpenings.plain),math.deg(ringOpenings.breach)))
    defend(nil)
    -- Keep the closing rewards below the 150 cap so the finale's 30 still shows:
    -- Cleanse (the roots and fire have cost max HP) spends 90.
    cast(1,1); defend(nil)
    phaseTwoHits = PhaseTwoHitGoal() - 2
    deliberateHits = phaseTwoHits
    cast(2,1); defend(nil,false,true) -- The next-to-last manual hit, then the counter ends the duet.
    print("phase two HATE, counter and five root spells verified")
    State("DONE")
end)

local transition = EnteringState
function EnteringState(nextState, oldState)
    -- The driver mashes Confirm through dialogue. Drop the press on the frame
    -- the menu opens, so it cannot also choose FIGHT.
    if nextState == "ACTIONSELECT" then rawset(Input, "Confirm", 0) end
    return transition(nextState, oldState)
end

function Update()
    for _, key in ipairs({"Confirm","Cancel","Menu","Left","Right","Up","Down"}) do rawset(Input,key,0) end
    assert(not (enemies[1].phaseTwoActive and GetCurrentState() == "ENEMYSELECT"), "FIGHT opened target selection in phase two")
    local ok, err=coroutine.resume(replay)
    assert(ok,debug.traceback(replay,err))
    update()
end
