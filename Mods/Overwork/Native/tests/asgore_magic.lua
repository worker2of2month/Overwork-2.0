-- Play the HATE menu through the engine. A fixed deck makes Taunt's override
-- observable and lets the driver place ordinary and red tridents on the soul.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local swing = "ASGORE_phase1_tridentswing_2"
possible_attacks = {swing, swing}
local update, createBar, createText, createSprite, dialog = Update, CreateBarWithSprites, CreateText, CreateSprite, BattleDialog
local meter, meterLabel, face, speaker
local burnFill, hateFill, impactLabel
local menuLabels, priceLabels = {}, {}
local prices = {cleanse = 60, counter = 30, armor = 35, endure = 20, taunt = 20, extinguish = 15, heal = 100}
local ru = GetLanguage() == "ru"
local listHint = ru and "Z - Описание   X - Назад" or "Z - Details   X - Back"
local extinguishTitle = ru and "Потушить себя" or "Extinguish"
local healTitle = ru and "Лечение" or "Heal"
local spentReason = ru and "Я уже колдовал в этот ход." or "I've already cast a spell this turn."
local startSpeech, speechCount, lastLine = EnemyDialogueStarting, 0, nil

function EnemyDialogueStarting()
    startSpeech()
    local speech = enemies[1].currentdialogue
    lastLine = speech and speech[1]
    speechCount = speechCount + 1
end

function CreateBarWithSprites(...)
    local bar = createBar(...)
    if not meter then meter = bar end
    return bar
end
function CreateText(content, ...)
    local label = createText(content, ...)
    if type(content) == "string" then
        local caption = content:match("^%[font:uidialog%]%[instant%](.+)$")
        if caption then menuLabels[caption] = label end
        if caption == listHint then priceLabels = {} end
        if caption and caption:match("^%d+ HATE$") then
            priceLabels[#priceLabels + 1] = {caption = caption, text = label}
        end
        if content:find("[font:uidamagetext]", 1, true) then impactLabel = content:match("([^%]]+)$") end
    end
    if meter and not meterLabel and content == "" then meterLabel = label end
    if type(content) == "string" and content:match(ru and "Чара$" or "Chara$") then speaker = label end
    return label
end
function BattleDialog(pages, ...)
    if GetCurrentState() == "ASGORESPELL" and type(pages) == "table" then
        for _, line in ipairs(pages) do assert(line:match("^%[color:ff0000%]"), "Chara's speech color") end
    end
    return dialog(pages, ...)
end
function CreateSprite(name, layer, ...)
    local sprite = createSprite(name, layer, ...)
    if name == "Mugshots/Chara/smile" then face = sprite end
    if layer == "BelowArena" and name == "UI/LastStand/hp_full" then burnFill = sprite end
    if not hateFill and layer == "BelowArena" and name == "UI/LastStand/hp_empty" then hateFill = sprite end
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
    assert(meter, "HATE should use a textured bar")
    assert(math.abs(meter.currentFill - expected/100) < .001 and meter.background.alpha > 0)
    local skin = UI.hpbar.background
    assert(meter.background.spritename == skin.spritename and meter.fill.spritename == skin.spritename)
    assert(meter.background.xscale == skin.xscale and meter.background.yscale == skin.yscale)
    assert(meter.background.absy == skin.absy and not meter.hasOutline)
    assert(meter.background.shader.isactive and not meter.fill.shader.isactive,
           "only the uncharged area should be darkened")
    assert(meter.background.absx > UI.hptext.absx + UI.hptext.GetTextWidth())
    assert(meter.background.absx + meter.background.width * meter.background.xscale <= 640)
    local outlineWidth = UI.hplabel.pixeloutlinewidth
    assert(meterLabel.absx - outlineWidth > UI.hptext.absx + UI.hptext.GetTextWidth() + outlineWidth,
           "charge label overlaps HP")
    assert(meterLabel.absx + meterLabel.GetTextWidth() * meterLabel.xscale + outlineWidth < meter.background.absx,
           "charge label overlaps its bar")
    for _, glyph in ipairs(meterLabel.GetLetters()) do
        assert(glyph.pixeloutlinewidth == outlineWidth, "HATE digits and letters should match the HP outline")
    end
    assert(meterLabel.alpha > 0 and meterLabel.absy + meterLabel.GetTextHeight() * meterLabel.yscale <= Arena.currenty - 5,
           "charge label overlaps the arena border")
end
local function checkHateButton(spent, selected)
    local button = UI.hatebtn
    assert(button.isactive and button.alpha > 0 and button.shader.isactive == spent,
           spent and "spent HATE button should be grey" or "available HATE button should be red")
    if selected ~= nil then
        assert(button.spritename == "UI/LastStand/hate_" .. (selected and "1" or "0"), "wrong HATE button frame")
    end
end
local function openMenu()
    waitFor("ACTIONSELECT")
    SetAction("HATE")
    local _, turnNotice = AsgoreMagicOptions()
    checkHateButton(turnNotice ~= nil, true)
    press("Confirm")
    waitFor("ASGOREMAGIC")
end
local function checkMenuPrices()
    local options = AsgoreMagicOptions()
    assert(#options == 7 and options[7].id == "heal" and options[7].label == healTitle,
           "missing seventh HATE spell " .. healTitle)
    assert(#priceLabels == #options)
    for _, option in ipairs(options) do
        assert(option.cost == prices[option.id], "wrong price for " .. option.id)
        local title = menuLabels[option.label]
        local shown
        for _, tag in ipairs(priceLabels) do
            local dx = tag.text.absx - title.absx
            if dx > 0 and dx < 268 and math.abs(tag.text.absy - title.absy) < 8 then
                assert(tag.text.isactive and tag.text.alpha > 0)
                shown = tag.caption
            end
        end
        assert(shown == option.cost .. " HATE", "incorrect visible price for " .. option.id)
    end
end
local function openItems()
    waitFor("ACTIONSELECT")
    SetAction("ITEM")
    press("Confirm")
    waitFor("ITEMMENU")
end
local function visitDescription()
    openMenu()
    press("Confirm")
    waitFor("ASGORESPELL")
    press("Cancel")
    waitFor("ASGOREMAGIC")
end
local function inspectSpell(id)
    for i, option in ipairs(AsgoreMagicOptions()) do
        if option.id == id then
            for _ = 1, math.floor((i - 1) / 2) do press("Down") end
            if i % 2 == 0 then press("Right") end
            local chargeBefore = AsgoreMagicCharge()
            press("Confirm")
            assert(GetCurrentState() == "ASGORESPELL" and AsgoreMagicCharge() == chargeBefore)
            local description = menuLabels[option.description]
            local title, footer = menuLabels[option.label], menuLabels[option.reason or (ru and "Z - Применить" or "Z - Cast")]
            assert(face and face.isactive and speaker.isactive and title.isactive and footer.isactive)
            assert(face.absy >= Arena.currenty and face.absy + face.height * face.yscale <= Arena.currenty + Arena.currentheight,
                   "HATE portrait covers the battle scene")
            assert(face.absx + face.width * face.xscale < description.absx, "portrait overlaps spell text")
            assert(description and description.isactive and description.color32[1] == 255 and description.color32[2] == 0)
            assert(description.absx + description.GetTextWidth() * description.xscale <= Arena.currentx + 264)
            for _, glyph in ipairs(description.GetLetters()) do
                assert(glyph.absy + glyph.height * description.yscale <= title.absy, "description overlaps title")
                assert(glyph.absy >= footer.absy + footer.GetTextHeight() * footer.yscale, "description overlaps footer")
            end
            return
        end
    end
    error("missing menu option " .. id)
end
local function selectSpell(id)
    inspectSpell(id)
    press("Confirm")
end
local function expectSpellLimit()
    checkHateButton(true)
    local options = AsgoreMagicOptions()
    assert(#options == 7)
    for _, option in ipairs(options) do
        assert(option.available == false and option.reason == spentReason, "turn limit missing for " .. option.id)
        if GetCurrentState() == "ASGOREMAGIC" then
            local label = menuLabels[option.label]
            assert(label and label.isactive and label.color32[1] < 255,
                   "spent spell should be dimmed: " .. option.id)
        end
    end
end
local function finishSpell(id, expectedCharge, previousSpeeches)
    assert(GetCurrentState() == "DIALOGRESULT", id .. " did not show a cast message")
    waitFor("ACTIONSELECT", "DEFENDING")
    assert(UI.GetCurrentButton() == "FIGHT", id .. " did not return the cursor to FIGHT")
    checkHateButton(true, false)
    assert(speechCount == previousSpeeches and #Wave == 0, id .. " started the enemy turn")
    assert(AsgoreMagicCharge() == expectedCharge, "incorrect cost for " .. id)
    expectSpellLimit()
end
local function cast(id)
    openMenu()
    local before, speeches = AsgoreMagicCharge(), speechCount
    selectSpell(id)
    finishSpell(id, before - prices[id], speeches)
end
local function chooseExtinguish(available)
    openMenu()
    local spells = AsgoreMagicOptions()
    local option = spells[6]
    assert(option.id == "extinguish" and option.label == extinguishTitle and option.cost == prices.extinguish)
    assert(option.available == available, "wrong Extinguish availability")
    for _, caption in ipairs({extinguishTitle, prices.extinguish .. " HATE"}) do
        local label = menuLabels[caption]
        assert(label and label.isactive and label.alpha > 0, "missing menu label " .. caption)
    end
    local before, speeches = AsgoreMagicCharge(), speechCount
    selectSpell("extinguish")
    if available then
        finishSpell("extinguish", before - prices.extinguish, speeches)
    else
        assert(GetCurrentState() == "ASGORESPELL" and AsgoreMagicCharge() == before)
        local reason = menuLabels[option.reason]
        assert(reason and reason.isactive and reason.alpha > 0, "missing refusal for Extinguish")
        press("Cancel")
        press("Cancel")
        waitFor("ACTIONSELECT")
        checkHateButton(false, true)
    end
    return option.reason
end
local function checkHealRow(suffix)
    local title = menuLabels[healTitle .. (suffix or "")]
    local price = menuLabels["100 HATE"]
    assert(title and title.isactive and price.isactive, "missing Heal countdown or price in spell list")
    assert(title.absx + title.GetTextWidth() * title.xscale < price.absx, "Heal countdown overlaps price")
end
local function refuseHeal(expectedReason, suffix)
    openMenu()
    checkHealRow(suffix)
    local heal = AsgoreMagicOptions()[7]
    assert(heal.id == "heal" and not heal.available and heal.reason == expectedReason)
    local hp, cap, before, speeches = Player.hp, Player.maxhp, AsgoreMagicCharge(), speechCount
    selectSpell("heal")
    local notice = menuLabels[expectedReason]
    assert(GetCurrentState() == "ASGORESPELL" and notice and notice.isactive and notice.alpha > 0)
    assert(Player.hp == hp and Player.maxhp == cap and AsgoreMagicCharge() == before)
    press("Cancel")
    press("Cancel")
    waitFor("ACTIONSELECT")
    checkHateButton(false, true)
    local options, turnNotice = AsgoreMagicOptions()
    assert(not turnNotice and options[1].available and speechCount == speeches and #Wave == 0,
           "refused Heal should leave Cleanse and the player's turn available")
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
    frame()
    checkHateButton(false)
end
local function passTurn(expected)
    State("ENEMYDIALOGUE")
    return defense(expected)
end
local function hit(wave, kind, expectedDamage, expectedMaxLoss)
    while Player.isHurting do frame() end
    Player.Heal(999)
    local hp, limit, before = Player.hp, Player.maxhp, AsgoreMagicCharge()
    local shot = wave.CreateProjectile("px", Player.x, Player.y)
    shot.sprite.Scale(40, 40)
    shot.SetVar("type", kind)
    frame()
    assert(Player.hp == hp - expectedDamage, "wrong HP damage for " .. kind)
    assert(Player.maxhp == limit - expectedMaxLoss, "wrong max HP loss for " .. kind)
    for _ = 1, 3 do frame() end -- Same contact during recovery.
    assert(AsgoreMagicCharge() == math.min(100, before + 2), "contact reward")
    shot.Remove()
end
local function hitWithFire(wave, expectedMaxLoss)
    while Player.isHurting do frame() end
    local hp, limit = Player.hp, Player.maxhp
    local flame = wave.CreateProjectile("px", Player.x, Player.y)
    flame.sprite.Scale(40, 40)
    flame.SetVar("type", 1) -- The tracking swing's ordinary fireball.
    frame()
    flame.Remove()
    assert(Player.hp == hp - 1, "fireball contact damage")
    assert(Player.maxhp == limit - (expectedMaxLoss or 1), "fireball max HP loss")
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
        -- Keep the stationary test soul alive even after its healing cap drops below a red hit.
        if Player.hp <= 33 then Player.ForceHP(99) end
        frame()
    end
    ResolveAsgoreMagicHit = resolve
    waitFor("ACTIONSELECT")
    assert(AsgoreMagicCharge() == math.min(100, before + 2 * contacts + 10), "wrong wave or direct-hit reward")
end
local function refillCharge()
    while AsgoreMagicCharge() < 100 do endWave(passTurn()) end
    charge(100)
    if burnFill.alpha > 0 then
        chooseExtinguish(true)
        for _ = 1, 3 do endWave(passTurn()) end
        charge(100)
    end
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
    local earned = math.min(100, AsgoreMagicCharge() + 10)
    impactLabel = nil
    wave.EndWave()
    waitFor("ENEMYDIALOGUE", "ACTIONSELECT")
    checkHateButton(true)
    assert(monster.landedHits == step and monster.hp == hp and impactLabel == (ru and "МИМО" or "MISS"),
           "counter should advance once with Asgore's usual dodge")
    assert(speechCount == speeches + 1, "missing counter dialogue")
    expectSpeech(step, phrase)
    waitFor("ACTIONSELECT", "DEFENDING")
    assert(#Wave == 0 and AsgoreMagicCharge() == earned, "counter should reward only the completed defense")
    checkHateButton(false)

    SetAction("FIGHT")
    press("Confirm")
    waitFor("ENEMYSELECT")
    press("Cancel")
    openItems()
    press("Cancel")
    openMenu()
    local found = false
    for _, option in ipairs(AsgoreMagicOptions()) do
        if option.id == "counter" then found = option.available end
    end
    assert(found, "a new HATE cast should be available on the returned turn")
    press("Cancel")
    waitFor("ACTIONSELECT")
    assert(monster.landedHits == step and monster.hp == hp and speechCount == speeches + 1,
           "browsing the returned action menu should not advance the story")
    assert(AsgoreMagicCharge() == earned, "browsing the three actions should not award charge")
end

local replay = coroutine.create(function()
    waitFor("ASGOREINTRO")
    press("Menu")
    openMenu()
    checkMenuPrices()
    assert(AsgoreMagicCharge() == 0, "a new fight starts with zero charge")
    assert(not face or not face.isactive)
    local hp = Player.hp
    assert(AsgoreMagicOptions()[7].reason == (ru and "ОЗ уже полны." or "My HP is already full."))
    IgnitePlayer()
    assert(AsgoreMagicOptions()[7].reason == (ru and "Мало заряда HATE." or "Not enough HATE."),
           "burning alone should make Heal useful at full HP")
    for _, option in ipairs(AsgoreMagicOptions()) do
        inspectSpell(option.id)
        if option.id == "cleanse" then
            for _ = 1, 75 do frame() end
            assert(Player.hp == hp, "reading a spell drained HP")
        end
        press("Cancel")
        assert(GetCurrentState() == "ASGOREMAGIC" and not face.isactive)
        press("Confirm")
        assert(menuLabels[option.description].isactive, "back lost the spell selection")
        press("Cancel")
        press("Cancel")
        openMenu()
    end
    press("Cancel")
    assert(UI.GetCurrentButton() == "HATE" and not face.isactive)
    checkHateButton(false, true)
    charge(0)
    assert(burnFill.alpha > 0 and hateFill.alpha == 0)
    local lowChargeReason = chooseExtinguish(false)
    assert(burnFill.alpha > 0, "failed cast put out the fire")
    Inventory.UseItem(4) -- Extinguish the spell inspection setup's burn.
    local wave = defense()
    hit(wave, "red", 33, 10)
    for _ = 1, 5 do hitWithFire(wave, 0) end
    assert(AsgoreMagicCharge() == 12, "six separate hits should give twelve charge")
    Player.hp = 45
    endWave(wave)
    charge(22)
    assert(burnFill.alpha == 0 and hateFill.alpha > 0)
    assert(chooseExtinguish(false) ~= lowChargeReason, "no fire and low charge should give different refusals")
    wave = passTurn()
    hit(wave, "red", 33, 10)
    endWave(wave)
    endWave(passTurn())
    charge(44)
    openMenu()
    local hpBefore, maxBefore = Player.hp, Player.maxhp
    selectSpell("cleanse")
    assert(GetCurrentState() == "ASGORESPELL" and AsgoreMagicCharge() == 44)
    assert(Player.hp == hpBefore and Player.maxhp == maxBefore and hateFill.alpha > 0)
    press("Cancel")
    press("Cancel")
    checkHateButton(false, true)
    -- Spend 20, then earn 36 through three hits and three completed waves.
    cast("endure")
    endWave(passTurn())
    endWave(passTurn())
    wave = passTurn()
    for _ = 1, 3 do hit(wave, "red", 5, 2) end
    Player.hp = 45
    endWave(wave)
    charge(60)
    assert(Player.maxhp == 73)
    cast("cleanse")
    charge(0)
    assert(Player.hp == 45 and Player.maxhp == 99 and hateFill.alpha == 0,
           "cleanse should clear the entire grey bar and restore the original healing cap")
    endWave(passTurn())
    charge(10)

    surviveForCharge()
    refillCharge()
    if Player.maxhp < 99 then
        cast("cleanse")
        endWave(passTurn())
        refillCharge()
    end
    wave = passTurn()
    hit(wave, "red", 33, 10)
    endWave(wave)
    charge(100) -- Both a hit and a wave completion at capacity leave the meter full.

    -- An unsuccessful cast, reading, and backing out of ITEMS leave the allowance intact.
    local beforeArmor = speechCount
    assert(chooseExtinguish(false) ~= spentReason)
    visitDescription()
    press("Cancel")
    checkHateButton(false, true)
    openItems()
    local beforePie = Inventory.ItemCount
    press("Cancel")
    cast("armor")
    assert(speechCount == beforeArmor and AsgoreMagicCharge() == 65)

    -- The same menu visits cannot grant a second spell once Armor has been cast.
    openItems()
    press("Cancel")
    visitDescription()
    expectSpellLimit()
    selectSpell("endure")
    local notice = menuLabels[spentReason]
    assert(GetCurrentState() == "ASGORESPELL" and notice and notice.isactive and notice.alpha > 0)
    assert(AsgoreMagicCharge() == 65 and speechCount == beforeArmor, "rejected second spell should cost nothing")
    press("Cancel")
    press("Cancel")
    openItems()
    assert(Inventory.ItemCount == beforePie)
    assert(Inventory.GetItem(1) == "Butterscotch Pie" and Player.hp < Player.maxhp)
    press("Confirm")
    wave = defense()
    checkHateButton(true)
    assert(Inventory.ItemCount == beforePie - 1 and Player.hp == Player.maxhp)
    assert(speechCount == beforeArmor + 1 and AsgoreMagicCharge() == 65, "item should spend exactly one turn")
    -- An erroneously applied Endure would reduce this to 3 instead of 17.
    hit(wave, "red", 17, 5)
    local hpBeforeBurn = Player.hp
    IgnitePlayer()
    for _ = 1, 122 do frame() end
    assert(Player.hp == hpBeforeBurn - 1, "Armor should halve two ticks of burn damage")
    endWave(wave)
    charge(77)
    cast("endure")
    wave = passTurn()
    hit(wave, "red", 3, 1)
    hit(wave, "red", 3, 1)
    endWave(wave)
    wave = passTurn()
    hit(wave, "red", 17, 5)
    endWave(wave)
    charge(83)

    cast("endure")
    wave = passTurn()
    hit(wave, "red", 3, 1)
    hit(wave, "red", 3, 1)
    endWave(wave)
    charge(77)

    cast("taunt")
    wave = passTurn("ASGORE_phase1_trident")
    hit(wave, "1hit", 3, 2)
    hit(wave, "1hit", 3, 2)
    endWave(wave)
    charge(71)
    -- Earn enough for all three Counter cases while keeping the red hit survivable.
    wave = passTurn()
    for _ = 1, 5 do hitWithFire(wave) end
    endWave(wave)
    charge(91)
    chooseExtinguish(true)
    endWave(passTurn())
    endWave(passTurn())
    charge(96)

    local counters = {
        {afterFight = 1, phrase = ru and "ненавидеть" or "hate"},
        {afterFight = 2, miss = true, phrase = ru and "Ты всё смотришь" or "You keep looking"},
        {afterFight = 4, interrupted = true},
    }
    for _, test in ipairs(counters) do
        cast("counter")
        wave = fight(test.miss)
        assert(enemies[1].landedHits == test.afterFight, "wrong progress from manual FIGHT")
        if test.miss then expectSpeech(0, ru and "Дрогнула рука?" or "Did your hand shake?") end
        if test.interrupted then
            local hp, speeches = enemies[1].hp, speechCount
            hit(wave, "red", 33, 10)
            local beforeEnd = AsgoreMagicCharge()
            endWave(wave)
            assert(enemies[1].landedHits == test.afterFight and enemies[1].hp == hp and speechCount == speeches,
                   "interrupted counter should return control without a strike or extra dialogue")
            assert(AsgoreMagicCharge() == beforeEnd + 10)
        else
            finishCounter(wave, test.phrase)
            if not test.miss then
                -- Spend the returned turn on an item. On the other clean dodge the
                -- next loop iteration immediately casts Counter and chooses FIGHT.
                openItems()
                local items, before, step = Inventory.ItemCount, AsgoreMagicCharge(), enemies[1].landedHits
                assert(Inventory.GetItem(1) == "Instant Noodles")
                press("Confirm")
                local afterItem = defense()
                assert(Inventory.ItemCount == items - 1 and AsgoreMagicCharge() == before)
                endWave(afterItem)
                assert(enemies[1].landedHits == step and AsgoreMagicCharge() == before + 10,
                       "using an item should start exactly one ordinary attack")
            end
        end
    end
    charge(48)
    -- After an interrupted counter the player can also choose an ordinary FIGHT.
    SetAction("FIGHT")
    endWave(fight(true))
    assert(enemies[1].landedHits == 4, "a timed-out normal FIGHT should not advance the story")
    charge(58)
    wave = passTurn()
    hitWithFire(wave)
    local afterContact = Player.hp
    for _ = 1, 61 do frame() end
    assert(Player.hp == afterContact - 1 and AsgoreMagicCharge() == 60, "burn added a second hit reward")
    endWave(wave)
    charge(70)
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
    assert(Player.hp == burningHP - 2 and Player.maxhp == reducedMax - 1, "next fireball should reduce the cap and ignite")
    assert(burnFill.alpha > 0 and hateFill.alpha > 0)
    endWave(wave)
    charge(67)

    -- Reach the exact price boundary with normal wave completions and one fireball.
    for _ = 1, 2 do endWave(passTurn()) end
    wave = passTurn()
    Player.Heal(999)
    hitWithFire(wave)
    endWave(wave)
    local burnDeadline = Time.frameCount + 240
    while burnFill.alpha > 0 do
        assert(Time.frameCount < burnDeadline, "fireballs should finish burning before the Heal check")
        frame()
    end
    charge(99)
    assert(Player.hp < Player.maxhp and Player.maxhp < 99 and burnFill.alpha == 0 and hateFill.alpha > 0,
           ("Heal setup: HP %g/%g, fire %g, HATE %g"):format(Player.hp, Player.maxhp, burnFill.alpha, hateFill.alpha))
    refuseHeal(ru and "Мало заряда HATE." or "Not enough HATE.")
    endWave(passTurn())
    charge(100)
    Player.Heal(999)
    assert(Player.hp == Player.maxhp)
    assert(AsgoreMagicOptions()[7].available, "a reduced maximum alone should allow Heal")
    IgnitePlayer()
    cast("heal")
    charge(0)
    assert(Player.hp == 99 and Player.maxhp == 99 and hateFill.alpha == 0 and burnFill.alpha == 0,
           "Heal should restore current and max HP and extinguish burning")
    for _ = 1, 65 do frame() end
    assert(Player.hp == 99, "burn resumed after Heal")
    openMenu()
    checkHealRow(ru and " (5 ходов)" or " (5 turns)")
    press("Cancel")
    SetAction("FIGHT")
    wave = fight(true)
    -- Restore enough charge to isolate the cooldown from Heal's price.
    for _ = 1, 50 do ResolveAsgoreMagicHit("fire", 1, false) end
    Player.maxhp, Player.hp = 95, 50
    endWave(wave)
    for remaining = 4, 1, -1 do
        charge(100)
        local reason = (ru and "Ходов до лечения: %d." or "Turns until Heal: %d."):format(remaining)
        local suffixes = ru and {" (1 ход)", " (2 хода)", " (3 хода)", " (4 хода)"}
                            or {" (1 turn)", " (2 turns)", " (3 turns)", " (4 turns)"}
        refuseHeal(reason, suffixes[remaining])
        local ok, message = UseAsgoreMagic("heal")
        assert(not ok and message == reason and AsgoreMagicCharge() == 100)
        endWave(passTurn())
    end
    openMenu()
    checkHealRow()
    press("Cancel")
    cast("heal")
    assert(Player.hp == 99 and Player.maxhp == 99)
    endWave(passTurn())
    endWave(passTurn())
    charge(20)

    -- Casting and then landing strike 20 must preserve the scripted phase opener.
    enemies[1].landedHits = 19
    cast("taunt")
    wave = fight(false, "ASGORE_phase1_drag")
    assert(enemies[1].exhausted and not asgoreTauntedWave)
    endWave(wave)
    wave = passTurn("ASGORE_phase1_ricochet")
    assert(asgoreTauntedWave, "Taunt should apply to the next eligible attack")
    endWave(wave)
    assert(select(13, LoadAsgoreCheckpoint()) == 3, "the checkpoint should restore Heal's remaining turns")
    print("HATE menu, descriptions, meter and seven spells verified", GetLanguage())
    State("DONE")
end)

function Update()
    Input = {}
    local ok, err = coroutine.resume(replay)
    assert(ok, debug.traceback(replay, err))
    update()
end
