local function language()
    return GetLanguage and GetLanguage() or "ru"
end

local openings = {
    en = "[font:uidialog]An acrid smell fills the room.",
    ru = "[font:uidialog]Едкий запах заполняет комнату."
}
local currentLanguage = language()
encountertext = openings[currentLanguage]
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
local missSplit
local bowStarted = false
local readingHate = false

local deck, appearances = {}, {}
local finalPatterns = {"ASGORE_phase1_trident", "ASGORE_phase1_tridentswing_2", "ASGORE_phase1_fireballs", "ASGORE_phase1_embertrail", "ASGORE_phase1_tridentshadow", "ASGORE_phase1_tridentswing"}
local finalStep, finalScene, sceneTime
local finalePractice = "ASGORE_phase1_final"
practice_attacks = {finalePractice}
local tiredPatterns = {"ASGORE_phase1_drag", "ASGORE_phase1_ricochet", "ASGORE_phase1_bellows",
                       "ASGORE_phase1_brand", "ASGORE_phase1_toll", "ASGORE_phase1_cavein"}
local tiredDeck = false
local tiredAttack = {}
local maxTier = { ASGORE_phase1_tridentswing = 4, ASGORE_phase1_tridentswing_2 = 3,
                  ASGORE_phase1_trident = 4, ASGORE_phase1_fireballs = 3, ASGORE_phase1_embertrail = 5, ASGORE_phase1_tridentshadow = 5 }
possible_attacks = {"ASGORE_phase1_tridentswing", "ASGORE_phase1_tridentswing_2", "ASGORE_phase1_trident", "ASGORE_phase1_fireballs", "ASGORE_phase1_embertrail", "ASGORE_phase1_tridentshadow"}
for _, name in ipairs(tiredPatterns) do
    tiredAttack[name] = true
    practice_attacks[#practice_attacks + 1] = name
    maxTier[name] = 2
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
    nextwaves = {name}
    attackTier = math.min(tier or maxTier[name], maxTier[name])
    fireballsDifficulty = ({"easy", "normal", "hard"})[math.min(3, attackTier)]
    if name == "ASGORE_phase1_tridentswing" or name == "ASGORE_phase1_tridentswing_2" then
        HideAsgore()
    else
        ShowAsgore()
    end
end

local hudOffsetY, buttonOffsetY = 0, 0
local feetRestY, capeRestY

local karma, drainTime = 0, 0
local karmaBar
function AddAsgoreKarma(amount)
    karma = math.max(0, math.min(40, math.floor(Player.hp - 1), karma + amount))
end

local function updateKarma()
    karma = math.max(0, math.min(karma, math.floor(Player.hp - 1)))
    if karma > 0 then
        drainTime = drainTime + Time.dt
        while karma > 0 do
            local frames = karma == 40 and 1 or karma >= 30 and 2 or karma >= 20 and 5 or karma >= 10 and 15 or 30
            local interval = frames / 30
            if drainTime < interval then break end
            drainTime = drainTime - interval
            karma = karma - 1
            Player.hp = Player.hp - 1
        end
    end
    if karma == 0 then drainTime = 0 end
    local bar = UI.hpbar.background
    karmaBar.alpha = karma > 0 and bar.alpha or 0
    if karmaBar.alpha > 0 then
        local width = bar.width * bar.xscale
        karmaBar.MoveTo(width * (Player.hp - karma) / Player.maxhp, 3)
        karmaBar.Scale(width * karma / Player.maxhp, bar.height * bar.yscale - 6)
    end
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
        for _, part in ipairs({fight, UI.itembtn, UI.hatebtn or UI.mercybtn}) do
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

function Update()
    backpink.yscale = 10 + math.sin(Time.time * 1.2) * 5
    updateBattleLayout()
    updateKarma()
    local selected = language()
    if selected ~= currentLanguage then
        if encountertext == openings[currentLanguage] then encountertext = openings[selected] end
        currentLanguage = selected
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
    if missSplit and not missSplit.update() then finishMissSplit() end
    local exhausted = enemies[1].exhausted
    if exhausted and not missSplit then bowStarted = true end
    if not updateOutro and not Audio.isPlaying and Audio.playtime == 0 then
        if bowStarted then Audio.LoadFile("Cloudburst") else Audio.Play() end
    end
    if missSplit then return end
    if exhausted and closedPose then revealBattlePose() end
    if not closedPose and UpdateAsgore(exhausted, finalScene, sceneTime, enemies[1].landedHits) then
        finalScene, sceneTime = "tears", Time.time
        enemies[1].currentdialogue = {language() == "ru" and "Даже зная, что остался один." or "Even knowing I'm the only one left."}
        State("ENEMYDIALOGUE")
    end
    if updateOutro and updateOutro(selected) then State("DONE") end
end

function ShowHateButton()
    if UI.hatebtn then return end
    UI.ReplaceButton("MERCY", "HATE", "UI/LastStand/hate_", function()
        readingHate = true
        BattleDialog({language() == "ru" and "Ты улыбаешься." or "You smile."})
    end)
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
    Player.lv = 20
    Player.ResetStats()
    Player.maxhp = 99
    Player.hp = Player.maxhp
    Inventory.SetInventory({
        "Butterscotch Pie", "Instant Noodles", "Steak in the Shape of Mettaton's Face",
        "Snowman Piece", "Snowman Piece", "Snowman Piece", "Legendary Hero", "Legendary Hero"
    })
    UI.SetStatusSkin("UI/spr_hpname_0", "UI/LastStand/hp_empty", "UI/LastStand/hp_full", "outline", 2)
    karmaBar = CreateSprite("px", "BelowArena")
    karmaBar.SetParent(UI.hpbar.mask)
    karmaBar.SetPivot(0, 0)
    karmaBar.SetAnchor(0, 0)
    karmaBar.color32 = {205, 43, 220}
    karmaBar.alpha = 0
    UI.SetButtonVisible("ACT", false)
    for _, name in ipairs({"FIGHT", "ITEM", "MERCY"}) do
        local x = name == "ITEM" and 265 or UI[name:lower() .. "btn"].absx
        UI.ConfigureButton(name, "UI/LastStand/" .. name:lower() .. "_", x)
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
    if #possible_attacks == 1 then
        startBattleMusic()
    else
        CreateState("ASGOREINTRO")
        backpink.alpha = 0
        updateIntro = require("Animations/asgore_intro")(closedPose, revealBattlePose)
        State("ASGOREINTRO")
    end
end

function EnemyDialogueStarting()
    revealBattlePose()
end

function EnemyDialogueEnding()
    finishMissSplit()

    if enemies[1].landedHits == 30 then
        if not finalScene then
            finalScene, sceneTime = "memories", Time.time
            State("ASGOREBOW")
        elseif finalScene == "tears" then
            finalScene, finalStep = "final", 1
            prepareWave(finalPatterns[1])
            State("DEFENDING")
        end
        return
    end
    if #possible_attacks == 1 then
        prepareWave(possible_attacks[1]) -- Standalone attack practice.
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
    local name = table.remove(deck)
    appearances[name] = (appearances[name] or 0) + 1
    prepareWave(name, appearances[name])
end

function EnteringState(newState, oldState)
    if updateIntro and oldState == "ASGOREINTRO" and newState == "ACTIONSELECT" then
        State("ASGOREINTRO")
        return
    end
    -- A timed-out FIGHT requests dialogue immediately. Finish the dodge before handing off.
    if missSplit and oldState == "ATTACKING" and newState == "ENEMYDIALOGUE" then
        State("ATTACKING")
        return
    end
    if readingHate and oldState == "DIALOGRESULT" and newState == "ENEMYDIALOGUE" then
        readingHate = false
        State("ACTIONSELECT")
    end
    if oldState == "DEFENDING" and newState == "ACTIONSELECT" and #Wave == 0 then
        karma, drainTime = 0, 0 -- Revival discards the interrupted wave.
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
    if finalStep and GetCurrentState() == "ACTIONSELECT" then
        -- Revival clears Wave. Finish the last swing before starting the epilogue.
        if finalStep < #finalPatterns or #Wave > 0 then finalStep = finalStep + 1 end
        if finalPatterns[finalStep] then
            prepareWave(finalPatterns[finalStep])
            State("DEFENDING")
        else
            finalScene, sceneTime = "outro", Time.time
            backpink.alpha = 0
            updateOutro = require("Animations/asgore_outro")()
            State("ASGOREOUTRO")
        end
    end
end

function HandleSpare()
    State("ENEMYDIALOGUE")
end

function HandleItem(item, slot)
    if item == "INSTANT NOODLES" then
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
