-- Play the HATE menu through the engine. A fixed deck makes Taunt's override
-- observable and lets the driver place ordinary and red tridents on the soul.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local swing = "ASGORE_phase1_tridentswing_2"
possible_attacks = {swing, swing}
local update, createBar, createText, createSprite, dialog = Update, CreateBar, CreateText, CreateSprite, BattleDialog
local meter, meterLabel, tutorialButton, tutorialPages, face, speaker
local burnFill, hateFill, impactLabel
local menuLabels = {}
local ru = GetLanguage() == "ru"
local tutorialTitle = ru and "Туториал" or "Tutorial"
local extinguishTitle = ru and "Потушить себя" or "Extinguish"
local startSpeech, speechCount, lastLine = EnemyDialogueStarting, 0, nil

function EnemyDialogueStarting()
    startSpeech()
    local speech = enemies[1].currentdialogue
    lastLine = speech and speech[1]
    speechCount = speechCount + 1
end

function CreateBar(...)
    local bar = createBar(...)
    if not meter then meter = bar end
    return bar
end
function CreateText(content, ...)
    local label = createText(content, ...)
    if type(content) == "string" then
        local caption = content:match("^%[font:uidialog%]%[instant%](.+)$")
        if caption then menuLabels[caption] = label end
        if content:find("[font:uidamagetext]", 1, true) then impactLabel = content:match("([^%]]+)$") end
    end
    if meter and not meterLabel and content == "" then meterLabel = label end
    if type(content) == "string" and content:find(tutorialTitle, 1, true) then tutorialButton = label end
    if type(content) == "string" and content:match(ru and "Чара$" or "Chara$") then speaker = label end
    return label
end
function BattleDialog(pages, ...)
    if GetCurrentState() == "ASGOREMAGIC" and type(pages) == "table" and #pages > 1 then
        tutorialPages = pages
    end
    return dialog(pages, ...)
end
function CreateSprite(name, layer, ...)
    local sprite = createSprite(name, layer, ...)
    if name == "Mugshots/Chara/thinking" then face = sprite end
    if layer == "BelowArena" and name == "UI/LastStand/hp_full" then burnFill = sprite end
    if layer == "BelowArena" and name == "UI/LastStand/hp_empty" then hateFill = sprite end
    return sprite
end

local frame = coroutine.yield
local function press(key)
    Input[key] = 1
    frame()
    frame()
end
local function waitFor(state, forbidden)
    local deadline = Time.frameCount + 5500
    while GetCurrentState() ~= state do
        assert(GetCurrentState() ~= forbidden, "unexpected " .. GetCurrentState() .. " before " .. state)
        assert(Time.frameCount < deadline, "waiting for " .. state .. " from " .. GetCurrentState())
        if GetCurrentState() == "ENEMYDIALOGUE" or GetCurrentState() == "DIALOGRESULT" then
            Input.Confirm = Time.frameCount % 2
        end
        frame()
    end
end
local function charge(expected)
    assert(AsgoreMagicCharge() == expected, "expected charge " .. expected .. ", got " .. AsgoreMagicCharge())
    frame() -- Allow the encounter to redraw the meter.
    assert(math.abs(meter.currentFill - expected/100) < .001 and meter.background.alpha > 0)
    assert(meter.background.absx > UI.hptext.absx + UI.hptext.GetTextWidth())
    assert(meter.background.absx + meter.background.width * meter.background.xscale <= 640)
    assert(meterLabel.absx + meterLabel.GetTextWidth() * meterLabel.xscale <= 640)
    assert(meterLabel.alpha > 0 and meterLabel.absy + meterLabel.GetTextHeight() * meterLabel.yscale <= Arena.currenty - 5,
           "charge label overlaps the arena border")
end
local function openMenu()
    waitFor("ACTIONSELECT")
    SetAction("HATE")
    press("Confirm")
    waitFor("ASGOREMAGIC")
end
local function selectSpell(id)
    for i, option in ipairs(AsgoreMagicOptions()) do
        if option.id == id then
            for _ = 1, math.floor(i / 2) do press("Down") end
            if i % 2 == 1 then press("Right") end
            press("Confirm")
            return
        end
    end
    error("missing menu option " .. id)
end
local function finishSpell(id, expectedCharge, previousSpeeches)
    assert(GetCurrentState() == "DIALOGRESULT", id .. " did not show a cast message")
    waitFor("ACTIONSELECT", "DEFENDING")
    assert(UI.GetCurrentButton() == "FIGHT", id .. " did not return the cursor to FIGHT")
    assert(speechCount == previousSpeeches and #Wave == 0, id .. " started the enemy turn")
    assert(AsgoreMagicCharge() == expectedCharge, "incorrect cost for " .. id)
end
local function cast(id, cost)
    openMenu()
    local before, speeches = AsgoreMagicCharge(), speechCount
    selectSpell(id)
    finishSpell(id, before - cost, speeches)
end
local function chooseExtinguish(available)
    openMenu()
    local spells = AsgoreMagicOptions()
    local option = spells[#spells]
    assert(option.id == "extinguish" and option.label == extinguishTitle and option.cost == 10)
    assert(option.available == available, "wrong Extinguish availability")
    for _ = 1, 3 do press("Down") end -- Fourth row, below Tutorial in the left column.
    for _, caption in ipairs({extinguishTitle, "10 HATE"}) do
        local label = menuLabels[caption]
        assert(label and label.isactive and label.alpha > 0, "missing menu label " .. caption)
    end
    local before, speeches = AsgoreMagicCharge(), speechCount
    press("Confirm")
    if available then
        finishSpell("extinguish", before - 10, speeches)
    else
        assert(GetCurrentState() == "ASGOREMAGIC" and AsgoreMagicCharge() == before)
        local reason = menuLabels[option.reason]
        assert(reason and reason.isactive and reason.alpha > 0, "missing refusal for Extinguish")
        press("Cancel")
        waitFor("ACTIONSELECT")
    end
    return option.reason
end
local function defense(expected)
    waitFor("DEFENDING")
    local wave = Wave[1]
    assert(wave.scriptname == (expected or swing), wave.scriptname)
    if expected == "ASGORE_phase1_trident" then
        local ordinaryWindup = ({67, 51, 40, 50, 45})[attackTier]
        while not wave.bullet do frame() end
        assert(wave.spawntimer == 4 + ordinaryWindup + 18, "Taunt did not extend the telegraph")
    end
    wave.Update = function() end
    return wave
end
local function endWave(wave)
    wave.EndWave()
    waitFor("ACTIONSELECT")
end
local function passTurn(expected)
    State("ENEMYDIALOGUE")
    return defense(expected)
end
local function hit(wave, kind, expectedDamage)
    while Player.isHurting do frame() end
    Player.Heal(999)
    local hp, limit, before = Player.hp, Player.maxhp, AsgoreMagicCharge()
    local shot = wave.CreateProjectile("px", Player.x, Player.y)
    shot.sprite.Scale(40, 40)
    shot.SetVar("type", kind)
    frame()
    assert(Player.hp == hp - expectedDamage and Player.maxhp == limit - 2, "wrong damage for " .. kind)
    for _ = 1, 3 do frame() end -- Same contact during recovery.
    assert(AsgoreMagicCharge() == math.min(100, before + 2), "contact reward")
    shot.Remove()
end
local function hitWithFire(wave)
    while Player.isHurting do frame() end
    local hp = Player.hp
    local flame = wave.CreateProjectile("px", Player.x, Player.y)
    flame.sprite.Scale(40, 40)
    flame.SetVar("type", 1) -- The tracking swing's ordinary fireball.
    frame()
    flame.Remove()
    assert(Player.hp == hp - 1, "fireball contact damage")
end

local function surviveForCharge()
    State("ENEMYDIALOGUE")
    waitFor("DEFENDING")
    local before = AsgoreMagicCharge()
    local resolve, contacts = ResolveAsgoreMagicHit, 0
    ResolveAsgoreMagicHit = function(...)
        contacts = contacts + 1
        return resolve(...)
    end
    while GetCurrentState() == "DEFENDING" do
        -- Restore HP as needed so the actual attack can run to its natural end.
        if Player.hp <= 33 then Player.Heal(999) end
        frame()
    end
    ResolveAsgoreMagicHit = resolve
    waitFor("ACTIONSELECT")
    assert(AsgoreMagicCharge() == math.min(100, before + 2 * contacts + 5), "wrong wave or direct-hit reward")
end
local function fight(miss, expectedWave)
    waitFor("ACTIONSELECT")
    assert(UI.GetCurrentButton() == "FIGHT")
    press("Confirm")
    waitFor("ENEMYSELECT")
    press("Confirm")
    waitFor("ATTACKING")
    if not miss then
        for _ = 1, 30 do frame() end
        press("Confirm")
    end
    return defense(expectedWave)
end

local function expectSpeech(step, phrase)
    local rematch = enemies[1].rematchSpeech
    if rematch and rematch[step] then phrase = rematch[step][ru and 1 or 2] end
    assert(lastLine and lastLine:find(phrase, 1, true), "wrong Asgore line for " .. step .. ": " .. tostring(lastLine))
end

local function finishCounter(wave, phrase)
    local monster = enemies[1]
    local step, hp, speeches = monster.landedHits + 1, monster.hp, speechCount
    impactLabel = nil
    wave.EndWave()
    waitFor("ENEMYDIALOGUE", "ACTIONSELECT")
    assert(monster.landedHits == step and monster.hp == hp and impactLabel == "MISS",
           "counter should advance once with Asgore's usual dodge")
    assert(speechCount == speeches + 1, "missing counter dialogue")
    expectSpeech(step, phrase)
    waitFor("DEFENDING", "ACTIONSELECT")
    local nextWave = defense()
    assert(nextWave ~= wave, "counter reused the completed wave")
    endWave(nextWave)
    assert(monster.landedHits == step and monster.hp == hp and speechCount == speeches + 1,
           "counter repeated during the following wave")
end

local replay = coroutine.create(function()
    waitFor("ASGOREINTRO")
    press("Cancel")
    openMenu()
    assert(AsgoreMagicCharge() == 0, "a new fight starts with zero charge")
    assert(tutorialButton and tutorialButton.isactive and tutorialButton.alpha > 0)
    assert(not face or not face.isactive)
    local hp = Player.hp
    IgnitePlayer()
    press("Confirm")
    waitFor("DIALOGRESULT")
    assert(tutorialPages, "missing Chara tutorial")
    assert(face and face.isactive and face.alpha > 0, "missing tutorial portrait")
    assert(speaker and speaker.isactive and speaker.alpha > 0, "missing Chara caption")
    local story = table.concat(tutorialPages, " ")
    assert(story:find(ru and "Я " or "I'm Chara", 1, true), "tutorial voice")
    local topics = ru and {"Очищени", "Брон", "Выдержк", "Насмешк", "Ответный удар", "Холодный", extinguishTitle}
                        or {"Cleanse", "Armor", "Endure", "Taunt", "Counter", "Cold", extinguishTitle}
    for _, topic in ipairs(topics) do assert(story:find(topic, 1, true), topic) end
    for _, page in ipairs(tutorialPages) do
        local sample = createText("[font:uidialog][instant]* " .. page, {0, 0}, 536)
        assert(sample.GetTextWidth() <= 536 and sample.GetTextHeight() <= 100, page)
        sample.Remove()
    end
    for _ = 1, 75 do frame() end
    assert(Player.hp == hp, "reading tutorial drained HP")
    waitFor("ASGOREMAGIC")
    press("Confirm")
    waitFor("DIALOGRESULT")
    press("Cancel")
    waitFor("ASGOREMAGIC")
    selectSpell("armor")
    assert(GetCurrentState() == "ASGOREMAGIC" and AsgoreMagicCharge() == 0)
    press("Cancel")
    waitFor("ACTIONSELECT")
    assert(UI.GetCurrentButton() == "HATE" and not face.isactive)
    charge(0)
    assert(burnFill.alpha > 0 and hateFill.alpha == 0)
    local lowChargeReason = chooseExtinguish(false)
    assert(burnFill.alpha > 0, "failed cast put out the fire")
    Inventory.UseItem(4) -- Extinguish the tutorial setup's burn.
    local wave = defense()
    for _ = 1, 6 do hit(wave, "red", 33) end
    assert(AsgoreMagicCharge() == 12, "six separate trident hits should give twelve charge")
    Player.hp = 45
    endWave(wave)
    charge(17)
    assert(burnFill.alpha == 0 and hateFill.alpha > 0)
    assert(chooseExtinguish(false) ~= lowChargeReason, "no fire and low charge should give different refusals")
    endWave(passTurn())
    charge(22)
    cast("cleanse", 20)
    assert(Player.hp == 45 and Player.maxhp == 92, "cleanse should restore five max HP only")
    endWave(passTurn())
    charge(7)

    while AsgoreMagicCharge() < 100 do surviveForCharge() end
    charge(100)
    if burnFill.alpha > 0 then
        chooseExtinguish(true)
        endWave(passTurn())
        endWave(passTurn())
    end
    wave = passTurn()
    hit(wave, "red", 33)
    endWave(wave)
    charge(100) -- Both a hit and a wave completion at capacity leave the meter full.

    local beforeCombo = speechCount
    cast("armor", 30)
    openMenu()
    selectSpell("armor")
    assert(GetCurrentState() == "ASGOREMAGIC" and AsgoreMagicCharge() == 70, "Armor can only be active once")
    press("Cancel")
    cast("endure", 15)
    assert(speechCount == beforeCombo and AsgoreMagicCharge() == 55, "two spells should leave the same turn open")

    -- Select a real item after the two spells. Only eating the pie starts the defense.
    press("Right")
    assert(UI.GetCurrentButton() == "ITEM")
    press("Confirm")
    waitFor("ITEMMENU")
    local beforePie = Inventory.ItemCount
    assert(Inventory.GetItem(1) == "Butterscotch Pie" and Player.hp < Player.maxhp)
    press("Confirm")
    wave = defense()
    assert(Inventory.ItemCount == beforePie - 1 and Player.hp == Player.maxhp)
    assert(speechCount == beforeCombo + 1 and AsgoreMagicCharge() == 55, "item should spend exactly one turn")
    hit(wave, "red", 3) -- Endure caps the first red at 5, then Armor halves it.
    hit(wave, "red", 17)
    endWave(wave)
    wave = passTurn()
    hit(wave, "red", 17)
    endWave(wave)
    wave = passTurn()
    hit(wave, "red", 33)
    endWave(wave)
    charge(78)

    cast("endure", 15)
    wave = passTurn()
    hit(wave, "red", 5)
    hit(wave, "red", 33)
    endWave(wave)
    charge(72)

    cast("taunt", 15)
    wave = passTurn("ASGORE_phase1_trident")
    hit(wave, "1hit", 3)
    hit(wave, "1hit", 5)
    endWave(wave)
    charge(66)

    local counters = {
        {afterFight = 1, phrase = ru and "ненавижу" or "hate"},
        {afterFight = 2, miss = true, phrase = ru and "Ты всё смотришь" or "You keep looking"},
        {afterFight = 4, interrupted = true},
    }
    for _, test in ipairs(counters) do
        cast("counter", 25)
        wave = fight(test.miss)
        assert(enemies[1].landedHits == test.afterFight, "wrong progress from manual FIGHT")
        if test.miss then expectSpeech(0, ru and "Дрогнула рука?" or "Did your hand shake?") end
        if test.interrupted then
            local hp, speeches = enemies[1].hp, speechCount
            hit(wave, "red", 33)
            endWave(wave)
            assert(enemies[1].landedHits == test.afterFight and enemies[1].hp == hp and speechCount == speeches,
                   "interrupted counter should return control without a strike or extra dialogue")
        else
            finishCounter(wave, test.phrase)
        end
    end
    charge(18)
    wave = passTurn()
    hitWithFire(wave)
    local afterContact = Player.hp
    for _ = 1, 61 do frame() end
    assert(Player.hp == afterContact - 1 and AsgoreMagicCharge() == 20, "burn added a second hit reward")
    endWave(wave)
    charge(25)
    assert(burnFill.alpha > 0 and hateFill.alpha > 0, "both overlays should be visible before casting")
    local burningHP, reducedMax, hateEdge = Player.hp, Player.maxhp, hateFill.x
    chooseExtinguish(true)
    local hitsBeforeFight = enemies[1].landedHits
    wave = fight()
    assert(enemies[1].landedHits == hitsBeforeFight + 1, "Extinguish should leave a full FIGHT action")
    for _ = 1, 65 do frame() end
    assert(Player.hp == burningHP and Player.maxhp == reducedMax, "Extinguish changed HP or the cap")
    assert(burnFill.alpha == 0 and hateFill.alpha > 0 and hateFill.x == hateEdge, "Extinguish changed the wrong overlay")
    hitWithFire(wave)
    for _ = 1, 61 do frame() end
    assert(Player.hp == burningHP - 2 and Player.maxhp == reducedMax, "next fireball should ignite and tick")
    assert(burnFill.alpha > 0 and hateFill.alpha > 0 and hateFill.x == hateEdge)
    endWave(wave)
    charge(22)

    -- Casting and then landing strike 20 must preserve the scripted phase opener.
    enemies[1].landedHits = 19
    cast("taunt", 15)
    wave = fight(false, "ASGORE_phase1_drag")
    assert(enemies[1].exhausted and not asgoreTauntedWave)
    endWave(wave)
    wave = passTurn("ASGORE_phase1_ricochet")
    assert(asgoreTauntedWave, "Taunt should apply to the next eligible attack")
    endWave(wave)
    print("HATE menu, tutorial, meter and six spells verified", GetLanguage())
    State("DONE")
end)

function Update()
    Input = {}
    local ok, err = coroutine.resume(replay)
    assert(ok, debug.traceback(replay, err))
    update()
end
