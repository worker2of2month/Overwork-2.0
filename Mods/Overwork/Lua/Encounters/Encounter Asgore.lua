local function language()
    return GetLanguage and GetLanguage() or "ru"
end

local statusText = require "Libraries/AsgoreStatusText"
local currentLanguage = language()
local currentStatus, statusPool, statusIndex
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
local attemptNumber
local rematch
local attemptKey = "Overwork.Asgore.Attempts"
local defeatKey = "Overwork.Asgore.LastDefeat"

local function advanceStatus()
    local hits = enemies[1].landedHits
    local pool = statusText.phases[1].lines
    for _, phase in ipairs(statusText.phases) do
        if hits < phase.from then break end
        pool = phase.lines
    end
    if pool ~= statusPool then
        statusPool = pool
        statusIndex = (attemptNumber or 1) - 1
    end
    statusIndex = statusIndex % #pool + 1
    showStatus(pool[statusIndex])
end

local missSplit
local bowStarted = false
local magicMenu = require "Libraries/AsgoreMagicMenu"
local magicText = require "Libraries/AsgoreMagicText"
local magic, updateChargeBar
local counterPreparedMessage, counterSpeech = false, false

local deck, appearances = {}, {}
local finalPatterns = {"ASGORE_phase1_trident", "ASGORE_phase1_tridentswing_2", "ASGORE_phase1_fireballs", "ASGORE_phase1_embertrail", "ASGORE_phase1_tridentshadow", "ASGORE_phase1_tridentswing"}
local finalStep, finalScene, sceneTime
local finalePractice = "ASGORE_phase1_final"
practice_attacks = {finalePractice}
local tiredPatterns = {"ASGORE_phase1_drag", "ASGORE_phase1_ricochet", "ASGORE_phase1_bellows",
                       "ASGORE_phase1_brand", "ASGORE_phase1_toll", "ASGORE_phase1_cavein"}
local tiredDeck = false
local tiredAttack = {}
local maxTier = 5
possible_attacks = {"ASGORE_phase1_tridentswing", "ASGORE_phase1_tridentswing_2", "ASGORE_phase1_trident", "ASGORE_phase1_fireballs", "ASGORE_phase1_embertrail", "ASGORE_phase1_tridentshadow"}
for _, name in ipairs(tiredPatterns) do
    tiredAttack[name] = true
    practice_attacks[#practice_attacks + 1] = name
end

local function shuffleDeck(first)
    deck = {}
    for _, name in ipairs(tiredDeck and tiredPatterns or possible_attacks) do
        deck[#deck + 1] = name
        if not first and not tiredDeck and math.random(2) == 2 then deck[#deck + 1] = name end
    end
    for i = #deck, 2, -1 do
        local j = math.random(i)
        deck[i], deck[j] = deck[j], deck[i]
    end
end

local function prepareWave(name, tier)
    asgoreTauntedWave = magic.tauntPending
    magic.startPhase(name)
    nextwaves = {name}
    attackTier = math.min(tier or maxTier, maxTier)
    fireballsDifficulty = ({"easy", "normal", "hard", "expert", "master"})[attackTier]
    if name == "ASGORE_phase1_tridentswing" or name == "ASGORE_phase1_tridentswing_2" then
        HideAsgore()
    else
        ShowAsgore()
    end
end

local hudOffsetY, buttonOffsetY = 0, 0
local feetRestY, capeRestY

local hatePerHit = 1
local minimumMaxHP = 1
local initialMaxHP
local nextBurnTick, burnMask, burnFill, hateMask, hateFill
local coldProtection = false

local function canTaunt()
    return #possible_attacks > 1 and not finalScene and enemies[1].landedHits < 30
       and (not enemies[1].exhausted or tiredDeck)
end

function AsgoreMagicCharge()
    return magic.charge
end

function AsgoreMagicOptions()
    local options, words = {}, magicText[language()]
    for _, id in ipairs({"cleanse", "counter", "armor", "endure", "taunt"}) do
        local available, reason = magic.canCast(id, canTaunt())
        options[#options + 1] = {
            id = id, label = words.names[id], cost = magic.costs[id],
            available = available, reason = words.reasons[reason]
        }
    end
    return options
end

function AsgoreTutorialPages()
    return magicText[language()].tutorial(magic)
end

function UseAsgoreMagic(id)
    local before = Player.maxhp
    local words = magicText[language()]
    local ok, reason = magic.cast(id, canTaunt())
    if not ok then return false, words.reasons[reason] end
    counterPreparedMessage = id == "counter"
    local line = words.cast[id]
    if id == "cleanse" then line = line:format(Player.maxhp - before) end
    BattleDialog({line})
    return true
end

function ResolveAsgoreMagicHit(kind, damage, trident)
    return magic.hit(kind, damage, trident)
end

function FinishAsgoreCounter()
    counterSpeech = true
    State("ENEMYDIALOGUE")
end

function AddAsgoreHate(recovery)
    local limit = math.max(minimumMaxHP, Player.maxhp - hatePerHit)
    -- SetMaxHPShift also caps current HP. Pass the triggering hit's recovery
    -- because assigning Player.maxhp directly would clear its invulnerability.
    Player.SetMaxHPShift(limit, recovery, true, false, false)
end

function IgnitePlayer()
    if not coldProtection and not nextBurnTick then
        nextBurnTick = Time.time + 1
    end
end

local function updateBurn()
    if not nextBurnTick then return end
    if magicMenu.isReadingTutorial() then
        nextBurnTick = nextBurnTick + Time.dt
        return
    end
    -- Allow for rounding when sixty game frames add up to one second.
    local elapsed = Time.time - nextBurnTick + 1e-9
    if elapsed >= 0 then
        local ticks = 1 + math.floor(elapsed)
        nextBurnTick = nextBurnTick + ticks
        if Player.hp > 1 then Player.hp = math.max(1, Player.hp - ticks) end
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
    local width = bar.width * bar.xscale
    local safeEnd = hpBoundary(1)
    local healthEnd = hpBoundary(math.min(Player.hp, Player.maxhp))
    showSegment(burnMask, burnFill, safeEnd, nextBurnTick and healthEnd - safeEnd or 0)
    local availableEnd = hpBoundary(Player.maxhp)
    showSegment(hateMask, hateFill, availableEnd, width - availableEnd)
end

local function updateBattleLayout()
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

    if feetRestY then
        local lift = 0
        if GetCurrentState() == "DEFENDING" and asgoreFeet.alpha > 0 then
            -- The feet sprite has six transparent rows below the soles.
            local soles = feetRestY - asgoreFeet.height * asgoreFeet.ypivot + 6
            local arenaTop = Arena.currenty + Arena.currentheight + 5
            lift = math.max(0, math.ceil(arenaTop + 3 - soles))
        end
        asgoreFeet.absy = feetRestY + lift
        asgoreCape.absy = capeRestY + lift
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

local function startFinalAttack(skipped)
    if finalScene == "memories" then FinishAsgoreMemories() end
    finalScene, finalStep = skipped and "bowed" or "final", 1
    prepareWave(finalPatterns[1])
    State("DEFENDING")
end

function Update()
    backpink.yscale = 10 + math.sin(Time.time * 1.2) * 5
    updateBattleLayout()
    updateBurn()
    updateStatusBar()
    updateChargeBar(magic.charge)
    local selected = language()
    if selected ~= currentLanguage then
        currentLanguage = selected
        showStatus(currentStatus)
        enemies[1].Call("RefreshLanguage")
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
    magicMenu.update()
    if missSplit and not missSplit.update() then finishMissSplit() end
    local exhausted = enemies[1].exhausted
    if exhausted and not missSplit then bowStarted = true end
    if not updateOutro and not Audio.isPlaying and Audio.playtime == 0 then
        if bowStarted then Audio.LoadFile("Cloudburst") else Audio.Play() end
    end
    if missSplit then return end
    if exhausted and closedPose then revealBattlePose() end
    local hits = enemies[1].landedHits
    if hits == 30 and not finalStep and Input.Cancel == 1 then
        local state = GetCurrentState()
        if state == "ENEMYDIALOGUE" or state == "ASGOREBOW" then startFinalAttack(true) end
    end
    if not closedPose and UpdateAsgore(exhausted, finalScene, sceneTime, hits) then
        finalScene, sceneTime = "tears", Time.time
        local lastStand = rematch and rematch.lastStand or {"Даже зная, что остался один.", "Even knowing I'm the only one left."}
        enemies[1].currentdialogue = {"[noskip]" .. lastStand[selected == "ru" and 1 or 2]}
        State("ENEMYDIALOGUE")
    end
    if updateOutro and updateOutro(selected) then State("DONE") end
end

function ShowHateButton()
    if UI.hatebtn then return end
    CreateState("ASGOREMAGIC")
    UI.ReplaceButton("MERCY", "HATE", "UI/LastStand/hate_", magicMenu.open)
end

local function setBattleButtons()
    UI.SetButtonVisible("ACT", false)
    ShowHateButton()
    UI.ConfigureButton("ITEM", "UI/LastStand/item_", 265)
end

function BeforeDeath()
    if attemptNumber then SetAlMightyGlobal(defeatKey, attemptNumber) end
end

function EncounterStarting()
    enemies[1].unkillable = true
    -- The 318px hitbox is wider than the visible face. Leave room for the 237px balloon.
    enemies[1].Call("SetBubbleOffset", {-96, 0})
    if #possible_attacks == 1 and possible_attacks[1] == finalePractice then
        enemies[1].landedHits = 30
        enemies[1].exhausted = true
        enemies[1].Call("BeginFinalDialogue")
    else
        if #possible_attacks == 1 and tiredAttack[possible_attacks[1]] then
            enemies[1].landedHits = 20
            enemies[1].exhausted = true
        end
        shuffleDeck(true)
    end
    CreateState("ASGOREBOW")
    CreateState("ASGOREOUTRO")
    CreateState("ASGORECOUNTER")
    Player.lv = 20
    Player.ResetStats()
    Player.maxhp = 99
    Player.hp = Player.maxhp
    initialMaxHP = Player.maxhp
    magic = require("Libraries/AsgoreMagic")(initialMaxHP)
    local coldItem = language() == "ru" and "Холодный" or "Cold"
    Inventory.AddCustomItems({"Холодный", "Cold"}, {0, 0})
    Inventory.SetInventory({
        "Butterscotch Pie", "Instant Noodles", "Steak in the Shape of Mettaton's Face",
        coldItem, "Snowman Piece", "Snowman Piece", "Legendary Hero", "Legendary Hero"
    })
    UI.SetStatusSkin("UI/spr_hpname_0", "UI/LastStand/hp_empty", "UI/LastStand/hp_full", "outline", 2)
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
    updateChargeBar = require("Libraries/AsgoreChargeBar")(magic.capacity)
    updateChargeBar(magic.charge)
    for _, name in ipairs({"FIGHT", "ACT", "ITEM", "MERCY"}) do
        local button = UI[name:lower() .. "btn"]
        UI.ConfigureButton(name, "UI/LastStand/" .. name:lower() .. "_", button.absx)
    end
	require "Animations/asgore"
    feetRestY, capeRestY = asgoreFeet.absy, asgoreCape.absy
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
    local retryOpening = false
    if resumeAsgoreCheckpoint then
        local _, wasBurning, elapsed, charge
        attemptNumber, _, wasBurning, elapsed, retryOpening, charge = LoadAsgoreCheckpoint()
        if not retryOpening then magic.charge = math.min(magic.capacity, charge or 0) end
        if wasBurning > 0 then nextBurnTick = Time.time + 1 - math.min(1, elapsed) end
    end
    if resumeAsgoreCheckpoint and not retryOpening then
        local rematches = require("Libraries/AsgoreRematches")
        rematch = rematches[math.min(attemptNumber - 1, #rematches)]
        if rematch then enemies[1].rematchSpeech = rematch.speech end
        setBattleButtons()
        enemies[1].landedHits = 20
        enemies[1].exhausted = true
        revealBattlePose()
        bowStarted = true
        Audio.LoadFile("Cloudburst")
        EnemyDialogueEnding()
        State("DEFENDING")
    elseif #possible_attacks == 1 then
        setBattleButtons()
        startBattleMusic()
    else
        local previousAttempts = GetAlMightyGlobal(attemptKey) or 0
        attemptNumber = previousAttempts + 1
        SetAlMightyGlobal(attemptKey, attemptNumber)
        showStatus(statusText.openings[math.min(attemptNumber, #statusText.openings)])
        local rematches = require("Libraries/AsgoreRematches")
        rematch = rematches[math.min(previousAttempts, #rematches)]
        if rematch then
            enemies[1].rematchSpeech = rematch.speech
            if GetAlMightyGlobal(defeatKey) == previousAttempts then
                enemies[1].openingAfterDefeat = rematch.afterDefeat
            end
        end
        if retryOpening then
            revealBattlePose()
            setBattleButtons()
            startBattleMusic()
            return
        end
        if fromCastleAudience then
            SaveAsgoreCheckpoint(attemptNumber, false, 0, 0, true)
        end
        CreateState("ASGOREINTRO")
        backpink.alpha = 0
        updateIntro = require("Animations/asgore_intro")(closedPose, revealBattlePose, rematch and rematch.intro, setBattleButtons)
        State("ASGOREINTRO")
    end
end

function EnemyDialogueStarting()
    revealBattlePose()
end

function EnemyDialogueEnding()
    finishMissSplit()
    if counterSpeech then
        counterSpeech = false
        if enemies[1].landedHits < 30 then
            advanceStatus()
            State("ACTIONSELECT")
            return
        end
    end

    if enemies[1].landedHits == 30 then
        if not finalScene then
            finalScene, sceneTime = "memories", Time.time
            State("ASGOREBOW")
        elseif finalScene == "tears" then
            startFinalAttack()
        end
        return
    end
    if #possible_attacks == 1 then
        prepareWave(possible_attacks[1], practiceTier) -- Standalone attack practice.
        return
    end
    if enemies[1].exhausted and not tiredDeck then
        tiredDeck = true
        shuffleDeck(true)
        -- Open with the arena drag, keeping the other five in shuffled order.
        for i, name in ipairs(deck) do
            if name == tiredPatterns[1] then
                deck[i], deck[#deck] = deck[#deck], name
                break
            end
        end
    elseif #deck == 0 then shuffleDeck(false) end
    local name
    if magic.tauntPending then
        name = tiredDeck and "ASGORE_phase1_ricochet" or "ASGORE_phase1_trident"
        for i, card in ipairs(deck) do
            if card == name then
                table.remove(deck, i)
                break
            end
        end
    else
        name = table.remove(deck)
    end
    appearances[name] = (appearances[name] or 0) + 1
    prepareWave(name, appearances[name])
end

function EnteringState(newState, oldState)
    magicMenu.enteringState(newState, oldState)
    if counterPreparedMessage and oldState == "DIALOGRESULT" and newState == "ENEMYDIALOGUE" then
        counterPreparedMessage = false
        SetAction("FIGHT")
        State("ACTIONSELECT")
        return
    end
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
        nextBurnTick = nil -- Revival discards the interrupted wave.
        burnFill.alpha = 0
    end
    local screen = Misc.ScreenShader
    if newState ~= "DEFENDING" and screen.isactive and screen.HasProperty("asgoreSplitPhase") then
        screen.Revert()
    end
end

function DefenseEnding() --This built-in function fires after the defense round ends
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
    if finalStep and GetCurrentState() == "ACTIONSELECT" then
        -- Revival clears Wave. Finish the last swing before starting the epilogue.
        if finalStep < #finalPatterns or #Wave > 0 then finalStep = finalStep + 1 end
        if finalPatterns[finalStep] then
            prepareWave(finalPatterns[finalStep])
            State("DEFENDING")
            return -- The next wave continues the same final attack.
        else
            if attemptNumber and not debugBattle and SaveAsgoreCheckpoint then
                local elapsed = nextBurnTick and math.max(0, 1 + Time.time - nextBurnTick) or 0
                SaveAsgoreCheckpoint(attemptNumber, UI.hatebtn ~= nil, nextBurnTick and 1 or 0, elapsed, false, magic.charge)
            end
            finalScene = "bowed"
            backpink.alpha = 0
            updateOutro = require("Animations/asgore_outro")()
            State("ASGOREOUTRO")
        end
    end
    coldProtection = false
    if counterEarned and enemies[1].landedHits < 30 then
        State("ASGORECOUNTER")
        enemies[1].Call("LandAsgoreCounter")
    elseif not finalStep and GetCurrentState() == "ACTIONSELECT" then
        advanceStatus()
    end
end

function HandleSpare()
    State("ENEMYDIALOGUE")
end

function HandleItem(item, slot)
    if item == "ХОЛОДНЫЙ" or item == "COLD" then
        nextBurnTick = nil
        burnFill.alpha = 0
        coldProtection = true
        BattleDialog({language() == "ru" and "До конца следующей атаки огонь тебя не подожжёт." or
            "Flames can't set you alight until the next attack ends."})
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
    elseif item == "LEGENDARY HERO" then
        Player.atk = Player.atk + 4
    end
end
