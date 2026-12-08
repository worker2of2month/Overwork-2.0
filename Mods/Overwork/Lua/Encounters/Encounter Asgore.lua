local function language()
    return GetLanguage and GetLanguage() or "ru"
end

local statusText = require "Libraries/AsgoreStatusText"
local history = require "Libraries/AsgoreRunHistory"
local phasePlan = require "Libraries/AsgorePhases"
local phases = phasePlan(3)
local currentLanguage = language()
local currentStatus, statusPool, statusIndex
local deaths = 0
local deathsKey = "Overwork.Asgore.Deaths"
local previewDeaths = debugBattle and audienceDeaths or nil
local function withDeathReminder(line)
    if deaths == 0 then return line end
    local reminder = statusText.deathReminders[deaths]
    if reminder then
        return {line[1] .. " " .. reminder[1], line[2] .. " " .. reminder[2]}
    end
    local lastDigit = deaths % 10
    local few = lastDigit >= 2 and lastDigit <= 4 and (deaths % 100 < 12 or deaths % 100 > 14)
    return {
        line[1] .. ("\nТы уже погиб здесь %d %s."):format(deaths, few and "раза" or "раз"),
        line[2] .. ("\nYou've died here %d %s."):format(deaths, deaths == 1 and "time" or "times")
    }
end
local function showStatus(line)
    currentStatus = line
    encountertext = "[font:uidialog]" .. line[currentLanguage == "ru" and 1 or 2]
end
showStatus(statusText.openings[1])
nextwaves = {}
wavetimer = 4.0
arenasize = {155, 130}
music = ""

enemies = {
"Asgore"
}

enemypositions = {
{0, 0}
}

autolinebreak = true
local backpink
local closedPose
local updateIntro
local updateOutro
local phaseTwo
local phaseTwoDialogue = require "Libraries/AsgorePhaseTwoDialogue"
local phaseTwoReply, quietTurns = nil, 0
local setBattleButtons
local phaseTwoInMenu, phaseTwoCounted = false, false
local phaseTwoAimPending, phaseTwoMenuFrame = false, -1
local phaseTwoCounter = false
-- Phase 2.0 is a tutorial of six duets; the SOULs join after its sixth hit.
local soulThreshold = 6
-- Training (Encounters/Training.lua): see the training section before EncounterStarting.
local training = trainingRun == true
local trainingData = training and require "Libraries/TrainingLessons"
local trainingStep, trainingBag, trainingClosing, trainingSkipHint = 0, nil, false, nil
local finishTraining
local phaseTwoHateGrant, midpointHateGrant = 7, 3
local phaseTwoSoulStartRound
local hitGoal = 23
-- Phase-two strikes by campaign difficulty: six tutorial duets, sixteen duets
-- in 2.5 and the final defense. Hard is harsher, not longer.
local phaseTwoHitGoals = {23, 23, 23}
-- The barrier fight: seven defenses before the absorption, then five in phase 3.5.
local barrierHitGoal, ascendedHitGoal = 7, 5
local barrierAscendedKey = "Overwork.Barrier.Ascended"
local introHint, introHintUntil
local function introHintText(lang)
    return "[font:uidialog][novoice][instant]" .. (lang == "ru" and "Нажми C для пропуска" or "Press C to skip intro")
end

local function showIntroHint()
    introHint = CreateText(introHintText(language()), {16, 462}, 540, "Top")
    introHint.HideBubble()
    introHint.progressmode = "none"
    introHint.Scale(0.5, 0.5)
    introHint.color32 = {210, 210, 210}
    introHintUntil = Time.time + 4
end

local attemptNumber
local rematch
local attemptKey = "Overwork.Asgore.Attempts"
local defeatKey = "Overwork.Asgore.LastDefeat"

local function rematchStage(previousAttempts)
    if fromCastleAudience or resumeAsgoreCheckpoint or deaths > 0 then return deaths end
    return previousAttempts
end

local function statusGroup(groups, hits)
    local group = groups[1]
    for _, phase in ipairs(groups) do
        if hits < phase.from then break end
        group = phase
    end
    return group
end

local function advanceStatus()
    local pool = statusGroup(statusText.phases, phases.storyHit(enemies[1].landedHits)).lines
    local newPhase = pool ~= statusPool
    if newPhase then
        statusPool = pool
        statusIndex = (attemptNumber or 1) - 1
    end
    statusIndex = statusIndex % #pool + 1
    local line = pool[statusIndex]
    showStatus(newPhase and pool ~= statusText.phases[1].lines and withDeathReminder(line) or line)
end

local function refreshActionMenu()
    if UI.hatebtn and UI.hatebtn.shader.isactive then UI.hatebtn.shader.Revert() end
    advanceStatus()
end

local function chooseAfterCounter()
    refreshActionMenu()
    SetAction("FIGHT")
    State("ACTIONSELECT")
end

local missSplit
local bowStarted = false
local magicMenu = require "Libraries/AsgoreMagicMenu"
local magicText = require "Libraries/AsgoreMagicText"
local magic, updateChargeBar
local spellMessage, counterResolved = false, false

local deck, seenTired = {}, {}
local lastAttack
local timingAttack = {ASGORE_phase1_tridentswing = true, ASGORE_phase1_tridentshadow = true}
local finale = "ASGORE_phase1_final"
local finalCue = "AsgoreFinalCue"
local finalActive, finalScene
-- The tracking trident also has a standalone version in attack practice.
practice_attacks = {finale, "ASGORE_phase1_tridentswing_2"}
local tiredPatterns = {"ASGORE_phase1_drag", "ASGORE_phase1_ricochet", "ASGORE_phase1_bellows",
                       "ASGORE_phase1_brand", "ASGORE_phase1_toll", "ASGORE_phase1_cavein",
                       "ASGORE_phase1_kiln", "ASGORE_phase1_vise"}
local tiredDeck = false
local tiredCycle = 0
local reprises = {"ASGORE_phase1_furrows", "ASGORE_phase1_crown"}
local tiredAttack = {}
possible_attacks = {"ASGORE_phase1_tridentswing", "ASGORE_phase1_furrows", "ASGORE_phase1_crown",
                    "ASGORE_phase1_trident", "ASGORE_phase1_fireballs", "ASGORE_phase1_embertrail",
                    "ASGORE_phase1_tridentshadow", "ASGORE_phase1_firewheel", "ASGORE_phase1_starburst"}
for _, name in ipairs(tiredPatterns) do
    tiredAttack[name] = true
    practice_attacks[#practice_attacks + 1] = name
end
local firepress = "ASGORE_phase1_firepress"
local passingWall = "ASGORE_phase1_vise"
tiredAttack[firepress] = true
practice_attacks[#practice_attacks + 1] = firepress

-- How quickly the attacks harden over the fight, by difficulty. The training
-- teaches the basics, so Hard opens a tier up and climbs every three strikes.
local attackRamp = {
    {start = 1, step = 3, tiredOpening = 1, tiredLap = 0},
    {start = 1, step = 2.5, tiredOpening = 1, tiredLap = 0},
    {start = 2, step = 3, tiredOpening = 2, tiredLap = 1}
}

local function shuffleDeck()
    deck = {}
    for _, name in ipairs(tiredDeck and tiredPatterns or possible_attacks) do
        deck[#deck + 1] = name
    end
    for i = #deck, 2, -1 do
        local j = math.random(i)
        deck[i], deck[j] = deck[j], deck[i]
    end
    if tiredDeck then
        tiredCycle = tiredCycle + 1
        if tiredCycle >= 2 then
            deck[#deck + 1] = reprises[1 + (tiredCycle - 2) % #reprises]
        end
    end
end

local function drawAttack(hits)
    if hits == phases.exhaustedAt - 1 and lastAttack then
        -- Close with a different dodge skill when the deck still offers one.
        for i = #deck, 1, -1 do
            if timingAttack[deck[i]] ~= timingAttack[lastAttack] then return table.remove(deck, i) end
        end
    end
    return table.remove(deck)
end

local function prepareWave(name, tier)
    asgoreTauntedWave = magic.startPhase(name)
    asgoreTiredReprise = tiredDeck and (name == reprises[1] or name == reprises[2])
    nextwaves = {name}
    local practice = #possible_attacks == 1 and practiceTier
    attackTier = math.min(tier or practice or phases.maxTier, phases.maxTier)
    -- Without a difficulty from the debug menu (--attack-tier), the tier implies one.
    if practice and not debugDifficulty then campaignDifficulty = ({1, 1, 2, 2, 3})[attackTier] end
    fireballsDifficulty = ({"easy", "normal", "hard", "expert", "master"})[attackTier]
    if name == "ASGORE_phase1_tridentswing" or name == "ASGORE_phase1_tridentswing_2" then
        HideAsgore()
    else
        ShowAsgore()
    end
end

local hudOffsetY, buttonOffsetY = 0, 0

local maxHPLoss = {fire = 1, stream = 3, trident = 4, root = 4, red = 10}
local minimumMaxHP = 1
local initialMaxHP
local burnTicksPerHit = 2
local burnTicksLeft = 0
-- Barrier embers smoulder until the next defense, leaving a turn to put them out.
local pendingBurn = 0
local nextBurnTick, burnMask, burnFill, hateMask, hateFill
local coldProtection = false
local coldIcon

local function extinguishPlayer()
    burnTicksLeft, pendingBurn = 0, 0
    nextBurnTick = nil
    burnFill.alpha = 0
end

local function isBurning()
    return pendingBurn > 0 or burnTicksLeft > 0
end

local function canTaunt()
    if phaseTwo then return phaseTwoInMenu end
    return #possible_attacks > 1 and not finalScene and enemies[1].landedHits < phases.finaleAt
       and (not enemies[1].exhausted or tiredDeck)
end

function AsgoreMagicCharge()
    return magic.charge
end

local function isCharaReason(reason)
    return reason == "turn" or reason == "notBurning" or reason == "fullHP"
end

local function spellReason(words, reason)
    if reason == "healCooldown" or reason == "mendCooldown" then
        return words.reasons[reason]:format(magic[reason])
    end
    return words.reasons[reason]
end

function AsgoreMagicOptions(page)
    local options, words = {}, magicText[language()]
    local barrier = phaseThreeBattle and words.barrier
    for _, id in ipairs(magic.pages[page or 1] or {}) do
        local available, reason = magic.canCast(id, canTaunt(), isBurning())
        options[#options + 1] = {
            id = id, label = barrier and barrier.names[id] or words.names[id], cost = magic.costs[id],
            cooldown = magic.cooldown(id),
            description = barrier and barrier.descriptions[id] or magic.strongWards and words.wardDescriptions[id]
                       or phaseTwo and words.rootDescriptions[id] or words.descriptions[id],
            available = available, reason = spellReason(words, reason),
            charaSpeaking = isCharaReason(reason)
        }
    end
    return options, magic.castThisTurn and words.reasons.turn or nil, #magic.pages, barrier and barrier.title
end

function UseAsgoreMagic(id)
    local maxBefore = Player.maxhp
    local words = magicText[language()]
    local ok, reason = magic.cast(id, canTaunt(), isBurning())
    if not ok then return false, spellReason(words, reason), isCharaReason(reason) end
    if UI.hatebtn then UI.hatebtn.shader.Set("Asgore", "spent_hate") end
    -- Rime puts the fire out and keeps new fire from catching for the next wave.
    if id == "extinguish" or id == "heal" or id == "rime" then extinguishPlayer() end
    if id == "rime" or (magic.strongWards and id == "extinguish") then coldProtection = true end
    spellMessage = true
    local line = phaseThreeBattle and words.barrier.cast[id] or phaseTwo and words.phaseTwoCast[id] or words.cast[id]
    if id == "armor" then line = line:format(magic.armorPhases) end
    if id == "cleanse" then line = line:format(Player.maxhp - maxBefore) end
    BattleDialog({"[color:ff0000]" .. line})
    return true
end

function ResolveAsgoreMagicHit(kind, damage, trident)
    return magic.hit(kind, damage, trident)
end

function FinishAsgoreCounter()
    counterResolved = true
end

function AddAsgoreHate(recovery, kind, damageFraction)
    if coldProtection and (kind == "fire" or kind == "stream") then return end
    local baseLoss = maxHPLoss[kind] or maxHPLoss.trident
    local loss = math.max(1, math.floor(baseLoss * (damageFraction or 1) + 0.5))
    local limit = math.max(minimumMaxHP, Player.maxhp - loss)
    -- SetMaxHPShift also caps current HP. Pass the triggering hit's recovery
    -- because assigning Player.maxhp directly would clear its invulnerability.
    Player.SetMaxHPShift(limit, recovery, true, false, false)
end

function IgnitePlayer()
    if coldProtection or Player.hp <= 1 then return end
    -- Only the barrier delays the burn. Six Roots fire burns at once, as in the first phase.
    if phaseThreeBattle then
        pendingBurn = burnTicksPerHit
        return
    end
    burnTicksLeft = burnTicksLeft + burnTicksPerHit
    if not nextBurnTick then nextBurnTick = Time.time + 1 end
end

local function updateBurn()
    if not isBurning() then return end
    if Player.hp <= 1 or Player.debugInvincible then
        extinguishPlayer()
        return
    end
    if not nextBurnTick then return end
    local state = GetCurrentState()
    if state == "ASGORESPELL" or (phaseTwo and (state == "ENEMYDIALOGUE" or phaseTwoTeleporting or phaseTwoLesson)) then
        nextBurnTick = nextBurnTick + Time.dt
        return
    end
    -- Allow for rounding when sixty game frames add up to one second.
    local elapsed = Time.time - nextBurnTick + 1e-9
    if elapsed >= 0 then
        local ticks = math.min(burnTicksLeft, 1 + math.floor(elapsed))
        local damage = magic.armoredDamage(burnTicksLeft) - magic.armoredDamage(burnTicksLeft - ticks)
        burnTicksLeft = burnTicksLeft - ticks
        nextBurnTick = nextBurnTick + ticks
        if damage > 0 then Player.hp = math.max(1, Player.hp - damage) end
        if Player.hp == 1 then extinguishPlayer()
        elseif burnTicksLeft == 0 then nextBurnTick = nil end
    end
end

local function statusSegment(texture)
    local mask = CreateSprite("px", "BelowArena")
    mask.SetParent(UI.hpbar.background)
    mask.SetPivot(0, 0)
    mask.SetAnchor(0, 0)
    mask.Mask("stencil")
    local fill = CreateSprite(texture, "BelowArena")
    fill.SetParent(mask)
    fill.SetPivot(0, 0)
    fill.SetAnchor(0, 0)
    fill.alpha = 0
    return mask, fill
end

local function showSegment(mask, fill, start, width)
    local bar = UI.hpbar.background
    fill.alpha = width > 0 and bar.alpha or 0
    if fill.alpha > 0 then
        mask.MoveTo(start, 0)
        mask.Scale(width, bar.height * bar.yscale)
        -- Only crop the texture. Its bevel and corners stay aligned with the HUD.
        fill.MoveTo(-start, 0)
        fill.Scale(bar.xscale, bar.yscale)
    end
end

local function hpBoundary(hp)
    local bar = UI.hpbar.background
    if hp <= 0 then return 0 end
    if hp >= initialMaxHP then return bar.width * bar.xscale end
    -- Across the middle of the skin one column on the left and two on the
    -- right are outline. Reserve an inked pixel for the final HP, the first
    -- burn tick above it and the first point taken from the maximum.
    local inner = bar.width - 3
    local pixels = math.floor(inner * hp / initialMaxHP + 0.5)
    pixels = math.min(inner - 1, math.max(hp > 1 and 2 or 1, pixels))
    return (1 + pixels) * bar.xscale
end

local function updateStatusBar()
    local bar = UI.hpbar.background
    coldIcon.alpha = coldProtection and UI.hplabel.alpha or 0
    local width = bar.width * bar.xscale
    local health = math.min(Player.hp, Player.maxhp)
    local healthEnd = hpBoundary(health)
    local safeHealth = math.max(1, Player.hp - magic.armoredDamage(burnTicksLeft + pendingBurn))
    local safeEnd = healthEnd
    if safeHealth < health then
        -- Even a single remaining tick needs one visible column on the 46px bar.
        safeEnd = math.min(hpBoundary(safeHealth), healthEnd - bar.xscale)
    end
    showSegment(burnMask, burnFill, safeEnd, healthEnd - safeEnd)
    local availableEnd = hpBoundary(Player.maxhp)
    showSegment(hateMask, hateFill, availableEnd, width - availableEnd)
end

local function setColdProtection(active)
    coldProtection = active
    updateStatusBar()
end

local function updateHudLayout()
    local bar = UI.hpbar.background
    local normalTop = bar.absy - hudOffsetY + bar.height * bar.yscale
    local offset = math.min(0, math.floor(Arena.currenty - 5 - 3 - normalTop))
    if offset ~= hudOffsetY then
        local delta = offset - hudOffsetY
        for _, part in ipairs({UI.namelv, UI.hplabel, UI.hpbar.outline or bar, UI.hptext}) do
            part.absy = part.absy + delta
        end
        hudOffsetY = offset
    end

    local fight = UI.fightbtn
    local buttonBottom = fight.absy - fight.ypivot * fight.height * fight.yscale - buttonOffsetY
    local buttonOffset = math.max(offset, 2 - buttonBottom)
    if buttonOffset ~= buttonOffsetY then
        for _, part in ipairs({fight, UI.actbtn, UI.itembtn, UI.hatebtn or UI.mercybtn}) do
            part.absy = part.absy + buttonOffset - buttonOffsetY
        end
        buttonOffsetY = buttonOffset
    end
end

local function revealBattlePose()
    if closedPose then
        closedPose.Remove()
        closedPose = nil
        ShowAsgore()
    end
end

function PlayAsgoreMissSplit()
    if not missSplit and (closedPose or asgoreFeet.alpha > 0) then
        missSplit = CreateAsgoreMissSplit(closedPose)
    end
end

local function finishMissSplit()
    if not missSplit then return end
    missSplit.remove()
    missSplit = nil
end

function PlayAsgoreFlameGesture()
    finishMissSplit()
    if enemies[1].exhausted then return false end
    revealBattlePose()
    return StartAsgoreFlameGesture()
end

local function startBattleMusic()
    NewAudio.PlayMusic("src", "ASGORE_phase1", false, NewAudio.GetVolume("src"))
end

local function startFinalAttack()
    if finalScene == "memories" then FinishAsgoreMemories() end
    finalScene, finalActive = "bowed", true
    NewAudio.PlayMusic("src", finale, true, NewAudio.GetVolume("src"))
    if NewAudio.Exists(finalCue) then NewAudio.DestroyChannel(finalCue) end
    prepareWave(finale)
    State("DEFENDING")
end

local function saveSecondPhase()
    if phaseTwoPractice or practicePhase or debugBattle or not attemptNumber then return false end
    if GetRealGlobal("Overwork.Asgore.Difficulty") == 4 then return false end
    local progress = {}
    if phaseTwoSoulsActive then
        local tickIn = nextBurnTick and math.min(1, math.max(0, nextBurnTick - Time.time)) or 0
        progress = {phaseTwoHits, phaseTwoRound, magic.mendCooldown, pendingBurn, burnTicksLeft, tickIn}
    end
    SaveAsgoreCheckpoint(attemptNumber, true, 0, 0, false, magic.charge, magic.armorPhases,
                         magic.counter, magic.endure, magic.tauntPending, false, true, magic.healCooldown,
                         table.unpack(progress))
    return true
end

local function grantHate(count)
    for _ = 1, count do
        if not Inventory.AddItem("HATE") then break end
    end
end

local function beginSecondPhase(resume, hits, round)
    phaseTwoHits, phaseTwoRound = hits or 0, round or 1
    phaseTwoFinalDefense = false
    phaseTwoSoulsActive = phaseTwoHits >= soulThreshold
    phaseTwoSoulStartRound = phaseTwoSoulsActive and phaseTwoRound or nil
    magic.enterPhaseTwo()
    -- Fill the bag with HATE (eight slots in all); the SOULs bring three more.
    local hateToAdd = phaseTwoHateGrant + (phaseTwoSoulsActive and midpointHateGrant or 0)
    local loadingMidpoint = phaseTwoSoulsActive and resumeAsgoreCheckpoint
    if loadingMidpoint then
        hateToAdd = 0
    elseif resume and resumeAsgoreCheckpoint then
        -- New saves already include the grant. Top up older phase-two saves.
        for slot = 1, Inventory.ItemCount do
            if Inventory.GetItem(slot) == "HATE" then hateToAdd = hateToAdd - 1 end
        end
    end
    grantHate(hateToAdd)
    if closedPose then closedPose.Remove(); closedPose=nil end
    SetAsgorePlantedTrident(nil)
    HideAsgore()
    if not loadingMidpoint then extinguishPlayer() end
    backpink.alpha = 0
    phaseTwo = require("Animations/asgore_phase_two")(saveSecondPhase)
    if phaseTwoSoulsActive then phaseTwo.midpoint() end
    phaseTwo.start(resume)
end

-- The 2.0 tutorial: the duet's basics, then one lesson per SOUL (volley teaches
-- green and yellow). The 2.5 fight opens with duets the tutorial never showed.
local phaseTwoKeys = {"roots", "ring", "hedge", "switchback", "iris", "volley"}
local phaseTwoSoulKeys = {
    "afterimage", "vents", "hedge", "switchback", "scythes", "fuse", "bloom", "thicket",
    "iris", "volley", "canopy", "weave", "pyre", "ring", "tempest", "concord"
}
-- Each duet has one fixed target, so it always plays the same way and can be
-- learned; the player only times the strike. The partner who is not struck leads.
local phaseTwoTargets = {
    roots = "king", ring = "flower", hedge = "king", switchback = "flower", iris = "king", volley = "flower"
}
local phaseTwoSoulTargets = {
    afterimage = "king", vents = "flower", hedge = "king", switchback = "flower", scythes = "king", fuse = "flower",
    bloom = "king", thicket = "flower", iris = "flower", volley = "king", canopy = "flower", weave = "flower",
    pyre = "king", ring = "king", tempest = "king", concord = "flower"
}

local function unlockSouls()
    if phaseTwoSoulsActive or phaseTwoHits < soulThreshold then return end
    phaseTwoSoulsActive, phaseTwoSoulStartRound = true, phaseTwoRound
    grantHate(midpointHateGrant) -- Saved with the midpoint, so a retry keeps them.
    saveSecondPhase()
    phaseTwo.midpoint()
end

local function prepareSecondTurn()
    if UI.hatebtn and UI.hatebtn.shader.isactive then UI.hatebtn.shader.Revert() end
    if phaseThreeBattle then
        local line
        phaseTwoPattern, line = phaseTwo.turn(phaseTwoRound)
        phaseTwoTarget, phaseTwoRepeat = "king", true
        phaseTwoInMenu, phaseTwoCounted, phaseTwoStagger = true, false, false
        phaseTwo.cue("reset", 0)
        showStatus(line)
        SetAction("FIGHT")
        return
    end
    -- The defense after the n-th hit of a part plays its n-th duet. A strike
    -- that misses scores no hit, so the same duet plays again.
    local deck = phaseTwoSoulsActive and phaseTwoSoulKeys or phaseTwoKeys
    local played = phaseTwoSoulsActive and phaseTwoHits - soulThreshold or phaseTwoHits
    phaseTwoDuetIndex = math.max(1, math.min(#deck, played + 1))
    phaseTwoPattern = deck[phaseTwoDuetIndex]
    phaseTwoRepeat = phaseTwoSoulsActive
    phaseTwoTarget = (phaseTwoSoulsActive and phaseTwoSoulTargets or phaseTwoTargets)[phaseTwoPattern]
    phaseTwoInMenu, phaseTwoCounted, phaseTwoStagger = true, false, false
    phaseTwo.cue("reset",0)
    local group = statusGroup(statusText.sixSouls, phaseTwoHits)
    local index = (phaseTwoRound - 1 - group.from) % #group.lines + 1
    showStatus(group.lines[index])
    phaseTwoReply = nil
    SetAction("FIGHT")
end

function OpenPhaseTwoMenu()
    enemies[1].phaseTwoActive=true
    enemies[1].hp=math.max(1,enemies[1].hp)
    enemies[2]=CreateEnemy("Flowey",0,0)
    for i,position in ipairs({{351,328},{170,254}}) do
        local enemy=enemies[i]
        enemy.Call("RefreshLanguage")
        enemy.Call("BindToArena",{false,false})
        enemy.Call("MoveTo",position)
        -- Both invisible targets anchor speech above the hall and the foreground actors.
        enemy.monstersprite.layer="Top"
    end
    -- The king's 300 px target is anchored at the feet; speech starts at its centre.
    enemies[1].Call("SetBubbleOffset",{-118,-96})
    enemies[2].Call("SetBubbleOffset",{0,50})
    enemies[1].Call("SetDamageUIOffset",{-123,40})
    if phaseTwoHits>=hitGoal then
        phaseTwo.finishDefense()
        return
    end
    NewAudio.PlayMusic("src","ASGORE_phase2",true,NewAudio.GetVolume("src"))
    setBattleButtons()
    backpink.alpha=0
    UI.background.alpha=0
    Arena.MoveToAndResize(320,90,565,130,true,true)
    prepareSecondTurn()
    State("ACTIONSELECT")
end

function PhaseTwoSignal(hint)
    return phaseTwoHits
end

-- The confirmed strike that starts the ending.
function PhaseTwoHitGoal()
    return hitGoal
end

-- Replays use this cue to identify each attack in the barrier fight.
-- The scene answers SOUL colours by sending that SOUL to the heart.
function BarrierTell(id, direction)
    if phaseThreeBattle and phaseTwo then phaseTwo.tell(id, direction) end
end

-- After the absorption the white clears on the burning king: phase 3.5 begins.
function BeginAscendedPhase()
    phaseThreeAscended, hitGoal = true, ascendedHitGoal
    phaseTwoHits, phaseTwoRound = 0, 1
    if practicePhase ~= "3.5" then SetRealGlobal(barrierAscendedKey, true) end
    UI.Hide(false)
    Arena.Show()
    Player.sprite.alpha = 1
    NewAudio.PlayMusic("src", "ASGORE_phase3", true, NewAudio.GetVolume("src"))
    prepareSecondTurn()
    State("ACTIONSELECT")
end

function FinishBarrierBattle()
    if practicePhase ~= "3.5" then
        SetRealGlobal(barrierAscendedKey, false)
        SetRealGlobal("ow_phase_three_complete", true)
    end
    State("DONE")
end

function PhaseTwoSoulCue(id)
    phaseTwoActiveSoul = id ~= "clear" and id or nil
end

function PhaseTwoDodge(target)
    if not (phaseTwoInMenu or phaseTwoCounter) or phaseTwoCounted or phaseTwoHits>=hitGoal then return end
    phaseTwoCounted=true
    phaseTwoTarget=target
    phaseTwoHits=phaseTwoHits+1
    phaseTwoStagger=not phaseThreeBattle and Player.lasthitmultiplier>=2.2
    phaseTwo.dodge(target)
    PhaseTwoSignal(target=="king" and "block" or "burrow")
end

function PhaseTwoDefenseImpact(target)
    phaseTwo.impact(target)
end

-- The training plays phase 2.5 duets without the actors' scene.
function PhaseTwoSpear(stage, seconds, style)
    if phaseTwo then phaseTwo.spear(stage,seconds,style) end
end

function PhaseTwoCue(action, seconds)
    if phaseTwo then phaseTwo.cue(action,seconds) end
end

function Update()
    if phaseTwoAimPending and GetCurrentState() == "ATTACKING" then
        phaseTwoAimPending = false
        Player.ChangeTarget(phaseTwoTarget == "king" and 1 or 2)
    end
    if phaseTwo then
        local lang=language()
        if enemies[1].phaseTwoActive then
            if lang~=currentLanguage then
                currentLanguage=lang
                showStatus(currentStatus)
                enemies[1].Call("RefreshLanguage")
                if enemies[2] then enemies[2].Call("RefreshLanguage") end
            end
            updateHudLayout()
            updateBurn()
            -- Sap heals while the attack runs; a lesson or a recall pauses it.
            if GetCurrentState() == "DEFENDING" and not (phaseTwoTeleporting or phaseTwoLesson) then
                magic.tick(Time.dt)
            end
            updateStatusBar()
            updateChargeBar(magic.charge)
            magicMenu.update(isBurning())
        end
        phaseTwo.update(lang)
        if GetCurrentState() == "ASGORECOUNTER" and not phaseTwo.isDodging() then
            State("ENEMYDIALOGUE")
        end
        return
    end
    backpink.yscale = 10 + math.sin(Time.time * 1.2) * 5
    updateHudLayout()
    updateBurn()
    updateStatusBar()
    updateChargeBar(magic.charge)
    if training and not trainingClosing then
        if GetCurrentState() == "ACTIONSELECT" and Input.Menu == 1 then finishTraining(false) end
        -- Lessons hurt, but never enough to break the heart: no hit takes more than 33.
        if Player.maxhp < 40 then Player.SetMaxHPShift(40, 0, true, false, false) end
        if Player.hp > 0 and Player.hp <= 34 then Player.hp = Player.maxhp end
    end
    local selected = language()
    if selected ~= currentLanguage then
        currentLanguage = selected
        showStatus(currentStatus)
        enemies[1].Call("RefreshLanguage")
        if introHint then introHint.SetText(introHintText(selected)) end
    end
    if introHint and (Time.time >= introHintUntil or Input.Menu == 1) then
        introHint.Remove()
        introHint = nil
    end
    if updateIntro then
        if updateIntro(selected) then
            updateIntro = nil
            backpink.alpha = 1
            startBattleMusic()
            State("ACTIONSELECT")
        end
        return
    end
    magicMenu.update(isBurning())
    if missSplit and not missSplit.update() then finishMissSplit() end
    if counterResolved and GetCurrentState() == "ASGORECOUNTER" and not missSplit and not IsAsgoreGuarding() then
        State("ENEMYDIALOGUE")
    end
    local exhausted = enemies[1].exhausted
    if exhausted and not missSplit then bowStarted = true end
    if not finalScene and not updateOutro and not Audio.isPlaying and Audio.playtime == 0 then
        if bowStarted then Audio.LoadFile("ASGORE_phase1.5") else Audio.Play() end
    end
    if missSplit then return end
    if exhausted and closedPose then revealBattlePose() end
    local hits = enemies[1].landedHits
    if hits == phases.finaleAt and not finalActive then
        local state = GetCurrentState()
        local skip = Input.Menu == 1 and (state == "ENEMYDIALOGUE" or state == "ASGOREBOW")
        if skip or (finalScene and not Audio.isPlaying) then startFinalAttack() end
    end
    if not closedPose and UpdateAsgore(exhausted, finalScene, Audio.playtime, hits, phases.storyHit(hits)) then
        finalScene = "tears"
        local lastStand = rematch and rematch.lastStand or {"За мной ещё есть живые.", "There are still people alive behind me."}
        enemies[1].currentdialogue = {"[noskip]" .. lastStand[selected == "ru" and 1 or 2]}
        State("ENEMYDIALOGUE")
    end
    if updateOutro and updateOutro(selected) then
        updateOutro = nil
        if #possible_attacks==1 then State("DONE") else beginSecondPhase(false) end
    end
end

function ShowHateButton()
    if UI.hatebtn then return end
    CreateState("ASGOREMAGIC")
    CreateState("ASGORESPELL")
    UI.ReplaceButton("MERCY", "HATE", "UI/LastStand/hate_", magicMenu.open)
end

function setBattleButtons()
    UI.SetButtonVisible("ACT", false)
    ShowHateButton()
    UI.ConfigureButton("ITEM", "UI/LastStand/item_", 265)
end

function BeforeDeath()
    if phaseTwoClearSoulWave then phaseTwoClearSoulWave() end
    if attemptNumber then
        deaths = deaths + 1
        if not previewDeaths then
            history.set(deathsKey, deaths)
            history.set(defeatKey, attemptNumber)
        end
        local exchange = require("Libraries/AsgoreCharaDeathText")[deaths]
        if exchange and not revive and deathtext == nil then
            local ru = language() == "ru"
            local pages = exchange[ru and 1 or 2]
            local style = "[font:uidialog][color:ff0000][voice:v_chara][waitall:2]"
            deathtext = {style .. (ru and "Чара\n" or "Chara\n") .. pages[1], style .. pages[2]}
        end
    end
end

function SaveAsgorePhaseCheckpoint(counterTurn)
    if not attemptNumber or debugBattle or not SaveAsgoreCheckpoint then return end
    local burnSeconds = nextBurnTick and math.max(0, nextBurnTick - Time.time + burnTicksLeft - 1) or 0
    SaveAsgoreCheckpoint(attemptNumber, UI.hatebtn ~= nil, 0, burnSeconds, false, magic.charge,
                         magic.armorPhases, magic.counter, magic.endure, magic.tauntPending, counterTurn, false, magic.healCooldown)
end

-- Attacks know three levels. TRUE GENOCIDE (4) fights exactly like Hard and
-- differs only in having no autosaves, which the save code checks directly.
local function applyCampaignDifficulty()
    local difficulty = 3
    if debugBattle and debugDifficulty then
        -- Picked in the launcher's debug menu.
        if debugDifficulty == 1 or debugDifficulty == 2 then difficulty = debugDifficulty end
    elseif not debugBattle and not practicePhase and #possible_attacks > 1 then
        local saved = GetRealGlobal("Overwork.Asgore.Difficulty")
        if saved == 1 or saved == 2 then difficulty = saved end
    end
    campaignDifficulty = difficulty
    -- The barrier fight sets its own goal after this.
    if not phaseThreeBattle then hitGoal = phaseTwoHitGoals[difficulty] end
    phases = phasePlan(difficulty)
    campaignMaxTier = phases.maxTier
    enemies[1].Call("SetFirstBattleDifficulty", {difficulty})
end

-- Training (Encounters/Training.lua): Chara walks the player through each kind
-- of attack, then through every SOUL, outside the story. Nothing it uses or
-- loses stays: the bag is restored, and HP refills between lessons.
local function trainingWords()
    return trainingData.text[language()] or trainingData.text.en
end

local function showTrainingHint()
    local lesson = trainingData.lessons[trainingStep + 1]
    if not lesson then return end
    -- Shown at once, so each lesson can be read at the player's own pace.
    showStatus({"[instant][color:ff0000]" .. lesson.ru, "[instant][color:ff0000]" .. lesson.en})
end

function finishTraining(completed)
    if trainingSkipHint then trainingSkipHint.Remove(); trainingSkipHint = nil end
    Inventory.SetInventory(trainingBag)
    if completed then SetAlMightyGlobal(trainingData.doneKey, true) end
    trainingClosing = true
    local words = trainingWords()
    BattleDialog({"[color:ff0000]" .. (completed and words.closing or words.ended)})
end

local function beginTraining()
    revive = true -- Chara does not let the heart break here.
    magic.charge = magic.capacity
    revealBattlePose()
    setBattleButtons()
    NewAudio.PlayMusic("src", "anticipation_post_genocide", true, NewAudio.GetVolume("src"))
    -- A small grey line under the buttons, like the intro's skip hint.
    trainingSkipHint = CreateText("[font:uidialog][novoice][instant]" .. trainingWords().skip, {16, 462}, 540, "Top")
    trainingSkipHint.HideBubble()
    trainingSkipHint.progressmode = "none"
    trainingSkipHint.Scale(0.5, 0.5)
    trainingSkipHint.color32 = {210, 210, 210}
    showTrainingHint()
end

local function startTrainingDefense()
    local lesson = trainingData.lessons[trainingStep + 1]
    if lesson.wave then
        prepareWave(lesson.wave, lesson.tier)
        return
    end
    -- A phase 2.5 duet on its first tier. Its SOUL explains itself when it appears.
    phaseTwoPattern, phaseTwoTarget, phaseTwoRound = lesson.duet, "king", 1
    phaseTwoRepeat, phaseTwoSoulsActive, phaseTwoSpell = false, true, nil
    phaseTwoFinalDefense, phaseTwoStagger = false, false
    nextwaves = {"ASGORE_phase2_sixroots"}
    wavetimer = math.huge
    asgoreTauntedWave = magic.startPhase("ASGORE_phase2_sixroots")
    HideAsgore()
end

local function afterTrainingDefense(completed)
    phaseTwoPattern, phaseTwoSoulsActive = nil, nil
    if completed then trainingStep = trainingStep + 1 end
    if Player.maxhp < 60 then Player.SetMaxHPShift(initialMaxHP, 0, true, false, false) end
    Player.hp = Player.maxhp
    if trainingStep >= #trainingData.lessons then
        finishTraining(true)
    else
        showTrainingHint()
    end
end

function EncounterStarting()
    applyCampaignDifficulty()
    if training then
        trainingBag = {}
        for slot = 1, Inventory.ItemCount do trainingBag[slot] = Inventory.GetItem(slot) end
    end
    enemies[1].unkillable = true
    enemies[1].Call("BindToArena", {false, true})
    -- The 318px hitbox is wider than the visible face. Leave room for the 237px balloon.
    enemies[1].Call("SetBubbleOffset", {-96, 0})
    if #possible_attacks == 1 and possible_attacks[1] == finale then
        enemies[1].landedHits = phases.finaleAt
        enemies[1].exhausted = true
        enemies[1].Call("BeginFinalDialogue")
    else
        if #possible_attacks == 1 and tiredAttack[possible_attacks[1]] then
            enemies[1].landedHits = phases.exhaustedAt
            enemies[1].exhausted = true
        end
        shuffleDeck()
    end
    CreateState("ASGOREBOW")
    CreateState("ASGOREOUTRO")
    CreateState("ASGORESOULS")
    CreateState("ASGORECOUNTER")
    Player.lv = 20
    Player.ResetStats()
    EquipAsgoreStartingGear()
    Player.maxhp = 99
    Player.hp = Player.maxhp
    initialMaxHP = Player.maxhp
    magic = require("Libraries/AsgoreMagic")(initialMaxHP)
    -- Older throne-room saves can predate the corridor's starting supplies.
    if not phaseThreeBattle and (not fromCastleAudience or (Inventory.ItemCount == 0 and not GetRealGlobal("Overwork.Castle.PackedBag"))) then
        Inventory.SetInventory(require "Libraries/AsgoreStartingItems")
    end
    require("Libraries/LastStandHUD")()
    coldIcon = CreateSprite("UI/LastStand/cold_snowflake", "BelowArena")
    coldIcon.SetParent(UI.hplabel)
    coldIcon.SetAnchor(0, 0.5)
    coldIcon.SetPivot(1, 0.5)
    coldIcon.MoveTo(-6, 0)
    coldIcon.pixeloutlinewidth = 1
    coldIcon.alpha = 0
    local bar = UI.hpbar
    bar.background.Mask("sprite")
    -- The HUD updates its fill after Encounter.Update, including on healing.
    local setFill = bar.SetInstant
    bar.SetInstant = function(fraction, unclamped)
        setFill(fraction * (Player.maxhp / initialMaxHP), unclamped)
        bar.mask.xscale = hpBoundary(fraction * Player.maxhp) / bar.mask.width
    end
    burnMask, burnFill = statusSegment(bar.fill.spritename)
    burnFill.color32 = {255, 135, 60}
    hateMask, hateFill = statusSegment(bar.background.spritename)
    hateFill.shader.Set("Asgore", "hate_hp")
    hateFill.shader.SetTexture("spritePixels", hateFill.spritename)
    updateChargeBar = require("Libraries/AsgoreChargeBar")(magic)
    updateChargeBar(magic.charge)
    if phaseThreeBattle then
        magic.enterPhaseTwo(phaseThreeBattle)
        magic.charge = 45
        phaseTwoSoulsActive, phaseTwoHits, phaseTwoRound = true, 0, 1
        -- The rehearsal entry starts in phase 3.5, and so does a retry after dying there.
        phaseThreeAscended = practicePhase == "3.5" or GetRealGlobal(barrierAscendedKey) == true
        hitGoal = phaseThreeAscended and ascendedHitGoal or barrierHitGoal
        phaseTwo = require("Animations/asgore_barrier_battle")({
            ascended = phaseThreeAscended, onAscend = BeginAscendedPhase, onFinish = FinishBarrierBattle
        })
        barrierScene = phaseTwo -- Replays inspect the king and the SOULs through this.
        enemies[1].phaseTwoActive = true
        enemies[1].Call("RefreshLanguage")
        enemies[1].Call("BindToArena", {false, false})
        -- The king is drawn at 2x, 29 px right of his phase-two place; the target follows.
        enemies[1].Call("MoveTo", {322, 328})
        enemies[1].Call("SetDamageUIOffset", {-123, 40})
        setBattleButtons()
        NewAudio.PlayMusic("src","ASGORE_phase3",true,NewAudio.GetVolume("src"))
        prepareSecondTurn()
        return
    end
    require "Animations/asgore"
    Player.name = "Chara"

	asgoreCape.layer = "BelowArena"
	asgoreFeet.layer = "BelowArena"

    backpink = CreateSprite("backpink", "BelowUI")
    backpink.SetPivot(0, 0)
    backpink.MoveTo(0, 0)
    backpink.yscale = 10

    HideAsgore()
    closedPose = CreateSprite("asgore_phase1/closed_cloak", "BelowArena")
    closedPose.MoveTo(asgoreFeet.x, asgoreFeet.y)
    if training then
        UI.background.Set("asgore_phase2/hall")
        UI.background.Scale(2, 2)
        UI.background.alpha = 1
        beginTraining()
        return
    end
    if practicePhase == "2-ending" then
        beginSecondPhase(true, hitGoal, hitGoal+1)
        return
    elseif practicePhase == "2-medley" then
        -- One strike before the final medley, as after its checkpoint.
        beginSecondPhase(true, hitGoal - 1, hitGoal)
        return
    elseif practicePhase == "2.5" then
        beginSecondPhase(true, soulThreshold, soulThreshold + 1)
        return
    elseif phaseTwoPractice or practicePhase == "2" then
        beginSecondPhase(practicePhase == "2")
        return
    end
    local retryOpening, counterTurn, resumePhaseTwo = false, false, false
    local restoredHits, restoredRound
    local castleRun = fromCastleAudience and not resumeAsgoreCheckpoint and not debugBattle and GetRealGlobal("Overwork.Castle.Run")
    if castleRun and castleRun ~= history.get("Overwork.Asgore.Run") then
        history.set(attemptKey, nil)
        history.set(deathsKey, 0)
        history.set(defeatKey, nil)
        history.set("Overwork.Asgore.Run", castleRun)
    elseif not practicePhase and (resumeAsgoreCheckpoint or #possible_attacks ~= 1) then
        -- Older saves record only the most recent defeat.
        deaths = previewDeaths or history.get(deathsKey) or (history.get(defeatKey) and 1 or 0)
    end
    if resumeAsgoreCheckpoint then
        local _, legacyBurning, burnSeconds, charge, armorPhases, counter, endure, tauntPending, healCooldown
        local mendCooldown, savedPending, savedTicks, tickIn
        attemptNumber, _, legacyBurning, burnSeconds, retryOpening, charge,
            armorPhases, counter, endure, tauntPending, counterTurn, resumePhaseTwo, healCooldown,
            restoredHits, restoredRound, mendCooldown, savedPending, savedTicks, tickIn = LoadAsgoreCheckpoint()
        applyCampaignDifficulty()
        if resumePhaseTwo then magic.enterPhaseTwo() end
        if not retryOpening then
            magic.charge = math.min(magic.capacity, charge or 0)
            magic.healCooldown = healCooldown or 0
            magic.mendCooldown = mendCooldown or 0
            magic.armorPhases, magic.counter = armorPhases or 0, counter or false
            magic.endure, magic.tauntPending = endure or false, tauntPending or false
        end
        -- Flagged checkpoints stored time elapsed in a fixed two-second burn.
        -- New checkpoints store time remaining until the last tick.
        if legacyBurning > 0 then burnSeconds = math.max(0, 2 - burnSeconds) end
        burnTicksLeft = math.ceil(burnSeconds - 1e-9)
        if burnTicksLeft > 0 then
            nextBurnTick = Time.time + (burnSeconds - burnTicksLeft + 1)
        end
        if resumePhaseTwo and (restoredHits or 0) >= soulThreshold then
            pendingBurn, burnTicksLeft = savedPending, savedTicks
            nextBurnTick = savedTicks > 0 and Time.time + tickIn or nil
        end
    end
    if resumePhaseTwo then
        beginSecondPhase(true, restoredHits, restoredRound)
        return
    end
    UI.background.Set("asgore_phase2/hall")
    UI.background.Scale(2, 2)
    UI.background.alpha = 1
    if (resumeAsgoreCheckpoint and not retryOpening) or practicePhase=="1.5" then
        if resumeAsgoreCheckpoint then
            local rematches = require("Libraries/AsgoreRematches")
            rematch = rematches[math.min(rematchStage(attemptNumber - 1), #rematches)]
            if rematch then enemies[1].rematchSpeech = rematch.speech end
        end
        setBattleButtons()
        enemies[1].landedHits = phases.exhaustedAt
        enemies[1].exhausted = true
        revealBattlePose()
        bowStarted = true
        Audio.LoadFile("ASGORE_phase1.5")
        if counterTurn then
            chooseAfterCounter()
        else
            EnemyDialogueEnding()
            State("DEFENDING")
        end
    elseif practicePhase=="1" then
        revealBattlePose()
        setBattleButtons()
        startBattleMusic()
    elseif #possible_attacks == 1 then
        setBattleButtons()
        startBattleMusic()
    else
        local previousAttempts = previewDeaths or history.get(attemptKey) or 0
        attemptNumber = previousAttempts + 1
        if not previewDeaths then history.set(attemptKey, attemptNumber) end
        local stage = rematchStage(previousAttempts)
        showStatus(withDeathReminder(statusText.openings[math.min(stage + 1, #statusText.openings)]))
        local rematches = require("Libraries/AsgoreRematches")
        rematch = rematches[math.min(stage, #rematches)]
        if rematch then
            enemies[1].rematchSpeech = rematch.speech
            if previewDeaths or retryOpening or history.get(defeatKey) == previousAttempts then
                enemies[1].openingAfterDefeat = rematch.afterDefeat
            end
        end
        if retryOpening or (previewDeaths and previewDeaths > 0) then
            revealBattlePose()
            setBattleButtons()
            startBattleMusic()
            return
        end
        if fromCastleAudience and not previewDeaths then
            SaveAsgoreCheckpoint(attemptNumber, false, 0, 0, true)
        end
        CreateState("ASGOREINTRO")
        backpink.alpha = 0
        updateIntro = require("Animations/asgore_intro")(closedPose, revealBattlePose, rematch and rematch.intro, setBattleButtons)
        State("ASGOREINTRO")
        showIntroHint()
    end
end

function FinishFloweyLine()
    phaseTwo.finishLine()
end

function EnemyDialogueStarting()
    if phaseThreeBattle or training then
        enemies[1].currentdialogue = {}
        return
    end
    if phaseTwo then
        local speech
        if phaseTwoReply then
            speech = table.remove(phaseTwoReply, 1)
            if not phaseTwoReply[1] then phaseTwoReply = nil end
        end
        if not speech and phaseTwoHits <= hitGoal then
            local exchange
            if phaseTwoHits == hitGoal then
                exchange = phaseTwoCounted and phaseTwoDialogue.final
            elseif phaseTwoCounted then
                exchange = phaseTwoDialogue.turns[phaseTwoHits]
            else
                quietTurns = quietTurns + 1
                exchange = phaseTwoDialogue.quiet[quietTurns]
            end
            exchange = phaseTwoDialogue.pick(exchange, deaths)
            if exchange then
                -- The rest of the exchange plays before the menu returns, one line per bubble.
                local lines = {table.unpack(exchange)}
                speech = table.remove(lines, 1)
                phaseTwoReply = lines[1] and lines or nil
            end
        end
        enemies[1].currentdialogue, enemies[2].currentdialogue = {}, {}
        if speech then
            local flowerTalks = speech.speaker == 2
            phaseTwo.expression(speech.face, flowerTalks)
            local line = phaseTwoDialogue.text(speech, language(), deaths)
            enemies[speech.speaker].currentdialogue = {flowerTalks and line.."[func:FinishLine]" or line}
        end
        return
    end
    revealBattlePose()
    if enemies[1].landedHits == phases.finaleAt and not finalScene and not NewAudio.Exists(finalCue) then
        showIntroHint()
        -- Decode the long battle theme during the speech so the musical handoff needs no disk read.
        NewAudio.CreateChannel(finalCue)
        NewAudio.PlayMusic(finalCue, finale, false, 0)
        NewAudio.Stop(finalCue)
    end
end

local function startSecondDefense()
    if pendingBurn > 0 then
        burnTicksLeft, pendingBurn = burnTicksLeft + pendingBurn, 0
        nextBurnTick = Time.time + 1
    end
    phaseTwoSpell=magic.rootSpell
    nextwaves={phaseThreeBattle and (phaseThreeAscended and "ASGORE_phase3_ascended" or "ASGORE_phase3_barrier")
               or "ASGORE_phase2_sixroots"}
    wavetimer=math.huge
    asgoreTauntedWave=magic.startPhase(nextwaves[1])
end

function EnemyDialogueEnding()
    if phaseTwo then
        if phaseTwoReply then
            State("ENEMYDIALOGUE")
            return
        end
        if not phaseThreeBattle then phaseTwo.expression(nil) end
        phaseTwoInMenu=false
        if not phaseThreeBattle and phaseTwoHits>=hitGoal then
            phaseTwoFinalDefense, phaseTwoSoulsActive, phaseTwoRepeat = true, true, true
            phaseTwoPattern, phaseTwoCounter, phaseTwoStagger = "finale", false, false
            startSecondDefense()
            return
        end
        if phaseThreeBattle and phaseTwoHits>=hitGoal and phaseTwoRound > hitGoal then
            extinguishPlayer()
            phaseTwo.finishDefense()
            return
        end
        if phaseTwoCounter then
            phaseTwoCounter = false
            unlockSouls()
            prepareSecondTurn()
            State("ACTIONSELECT")
            return
        end
        startSecondDefense()
        return
    end
    finishMissSplit()
    if counterResolved then
        counterResolved = false
        if enemies[1].landedHits < phases.finaleAt then
            chooseAfterCounter()
            if training then showTrainingHint() end
            return
        end
    end
    if training then
        startTrainingDefense()
        return
    end
    if enemies[1].landedHits == phases.finaleAt then
        if not finalScene then
            -- The intro begins as he falls; the memories and the rise follow its cues.
            NewAudio.PlayMusic("src", "ASGORE_phase1_final_intro", false, NewAudio.GetVolume("src"))
            finalScene = "memories"
            State("ASGOREBOW")
        elseif finalScene == "tears" then
            State("ASGOREBOW") -- The last line can be dismissed while the intro finishes.
        end
        return
    end
    if #possible_attacks == 1 then
        prepareWave(possible_attacks[1], practiceTier) -- Standalone attack practice.
        return
    end
    local openingTiredPhase = enemies[1].exhausted and not tiredDeck
    if openingTiredPhase then
        tiredDeck = true
        shuffleDeck()
        -- Open with the arena drag, keeping the remaining cards in shuffled order.
        for i, name in ipairs(deck) do
            if name == tiredPatterns[1] then
                deck[i], deck[#deck] = deck[#deck], name
                break
            end
        end
    elseif #deck == 0 then shuffleDeck() end
    local hits = enemies[1].landedHits
    local name
    if magic.tauntPending and not openingTiredPhase then
        name = tiredDeck and "ASGORE_phase1_ricochet" or "ASGORE_phase1_trident"
        for i, card in ipairs(deck) do
            if card == name then
                table.remove(deck, i)
                break
            end
        end
    else
        name = drawAttack(hits)
    end
    lastAttack = name
    local ramp = attackRamp[campaignDifficulty] or attackRamp[3]
    if tiredDeck then
        local tier = 2 + tiredCycle
        if tiredAttack[name] then
            seenTired[name] = (seenTired[name] or 0) + 1
            tier = openingTiredPhase and ramp.tiredOpening or (2 + seenTired[name])
            -- From the second lap of the deck, Hard repeats each attack a tier higher.
            if not openingTiredPhase and tiredCycle >= 2 then tier = tier + ramp.tiredLap end
        end
        -- Both fire formations take turns in the same slot and share its difficulty.
        if name == passingWall and seenTired[name] % 2 == 1 then name = firepress end
        prepareWave(name, tier)
    else
        prepareWave(name, ramp.start + math.floor(hits / ramp.step))
    end
end

function EnteringState(newState, oldState)
    magicMenu.enteringState(newState, oldState)
    if trainingClosing and oldState == "DIALOGRESULT" and newState ~= oldState and newState ~= "PAUSE" then
        trainingClosing = false
        State("DONE")
        return
    end
    if spellMessage and oldState == "DIALOGRESULT" and newState ~= oldState and newState ~= "PAUSE" then
        spellMessage = false
        if newState == "ENEMYDIALOGUE" then
            SetAction("FIGHT")
            State("ACTIONSELECT")
            return
        end
    end
    -- In phase two the duet decides who takes the strike, so FIGHT goes
    -- straight to the meter; Update aims it at the duet's target on its first
    -- frame (ChangeTarget only works once the meter runs).
    if phaseTwo and not phaseThreeBattle and newState == "ACTIONSELECT" then phaseTwoMenuFrame = Time.frameCount end
    if phaseTwo and not phaseThreeBattle and phaseTwoInMenu and newState == "ENEMYSELECT"
       and oldState == "ACTIONSELECT" and UI.GetCurrentButton() == "FIGHT" then
        -- A Z held through a cutscene lands on the frame the menu opens; that
        -- press stays in the menu instead of starting the meter.
        if Time.frameCount == phaseTwoMenuFrame then
            State("ACTIONSELECT")
            return
        end
        phaseTwoAimPending = true
        State("ATTACKING")
        return
    end
    if phaseTwo then return end
    if updateIntro and oldState == "ASGOREINTRO" and newState == "ACTIONSELECT" then
        State("ASGOREINTRO")
        return
    end
    -- A timed-out FIGHT requests dialogue immediately. Finish the dodge before handing off.
    if missSplit and oldState == "ATTACKING" and newState == "ENEMYDIALOGUE" then
        State("ATTACKING")
        return
    end
    if oldState == "DEFENDING" and newState == "ACTIONSELECT" and #Wave == 0 then
        extinguishPlayer() -- Revival discards the interrupted wave.
    end
    local screen = Misc.ScreenShader
    if newState ~= "DEFENDING" and screen.isactive and screen.HasProperty("asgoreSplitPhase") then
        screen.Revert()
    end
end

function DefenseEnding() --This built-in function fires after the defense round ends
    if phaseTwo then
        if phaseTwoClearSoulWave then phaseTwoClearSoulWave() end
        local completed=#Wave>0
        if not completed then extinguishPlayer() end
        local counterEarned = magic.endPhase(completed)
        phaseTwoSpell=nil
        setColdProtection(false)
        if completed then phaseTwoRound=phaseTwoRound+1 end
        -- Checkpoints inside 2.5: halfway through its sixteen duets (after the
        -- eighth), and with the last duet cleared, so a defeat in the final
        -- medley retries the medley (the next strike leads straight into it).
        if completed and not phaseThreeBattle and phaseTwoSoulsActive and not phaseTwoFinalDefense
           and (phaseTwoHits == hitGoal - 1 or phaseTwoHits == soulThreshold + 8) then
            saveSecondPhase()
        end
        if phaseTwoFinalDefense then
            if completed then
                phaseTwoFinalDefense = false
                extinguishPlayer()
                phaseTwo.finishDefense()
            else
                startSecondDefense()
                State("DEFENDING")
            end
            return
        end
        if phaseThreeBattle and phaseTwoHits >= hitGoal and phaseTwoRound > hitGoal then
            extinguishPlayer()
            phaseTwo.finishDefense()
            return
        end
        if counterEarned then
            phaseTwoCounter, phaseTwoCounted = true, false
            phaseTwo.cue("reset", 0)
            State("ASGORECOUNTER")
            Player.ForceAttack(phaseTwoTarget == "king" and 1 or 2)
            return
        end
        if completed then unlockSouls() end
        prepareSecondTurn()
        return
    end
    tiredInhale = nil
    SetAsgoreTiredMotion(nil)
    SetAsgoreFreeHand(nil)
    SetAsgoreTrailGesture("clear")
    SetAsgoreShadowHand(nil)
    if clearTridentEffects then clearTridentEffects() end
    asgoreCape.layer = "BelowArena"
	asgoreFeet.layer = "BelowArena"

    ShowAsgore()
    local counterEarned = magic.endPhase(#Wave > 0)
    setColdProtection(false)
    if finalActive and GetCurrentState() == "ACTIONSELECT" then
        if #Wave == 0 then
            -- Revival clears the interrupted wave; the epilogue requires a full defense.
            prepareWave(finale)
            State("DEFENDING")
            return
        end
        finalScene = "bowed"
        backpink.alpha = 0
        SetAsgorePlantedTrident(1, 0)
        updateOutro = require("Animations/asgore_outro")(#possible_attacks~=1)
        State("ASGOREOUTRO")
    end
    if counterEarned and enemies[1].landedHits < phases.finaleAt then
        State("ASGORECOUNTER")
        enemies[1].Call("LandAsgoreCounter")
    elseif not finalActive and GetCurrentState() == "ACTIONSELECT" then
        refreshActionMenu()
    end
    if training then afterTrainingDefense(#Wave > 0) end
end

function HandleSpare()
    State("ENEMYDIALOGUE")
end

function HandleItem(item, slot)
    if item == "SNOWMAN PIECE" or item == "NICE CREAM" then
        extinguishPlayer()
        setColdProtection(true)
    elseif item == "LEGENDARY HERO" then
        Player.atk = Player.atk + 4
    elseif item == "INSTANT NOODLES" then
        -- Serious-mode noodles are eaten dry. Consume this slot before the stock cooking sequence.
        Inventory.RemoveItem(slot)
        local before = Player.hp
        Player.Heal(90)
        local full = Player.hp == Player.maxhp
        if language() == "ru" then
            BattleDialog({"Лучше всухомятку.\n" .. (full and "ОЗ полностью восстановлены." or
                "Восстановлено " .. (Player.hp - before) .. " ОЗ!")})
        else
            BattleDialog({"They're better dry.\n" .. (full and "Your HP was maxed out." or
                "You recovered " .. (Player.hp - before) .. " HP!")})
        end
    end
end
