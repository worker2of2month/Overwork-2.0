-- Place projectiles on the soul. The engine resolves each contact with
-- the actual wave's OnHit, recovery frames and encounter item handlers.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local start, update = EncounterStarting, Update
local originalMax, barWidth, burnMask, burnFill, hateMask, hateFill

function EncounterStarting()
    local create, lastMask = CreateSprite
    CreateSprite = function(name, ...)
        local sprite = create(name, ...)
        if name == "px" then lastMask = sprite end
        if name == "UI/LastStand/hp_full" then burnFill, burnMask = sprite, lastMask end
        if not hateFill and name == "UI/LastStand/hp_empty" then hateFill, hateMask = sprite, lastMask end
        return sprite
    end
    start()
    CreateSprite = create
    originalMax = Player.maxhp
    local bar = UI.hpbar.background
    barWidth = bar.width * bar.xscale
    assert(originalMax == 99 and Player.hp == originalMax)
    assert(bar.width == 46 and bar.height == 24)
    assert(hateFill and hateMask and hateFill.alpha == 0 and burnFill.alpha == 0)
end

local frame = coroutine.yield
local function waitFor(state)
    while GetCurrentState() ~= state do
        if GetCurrentState() == "ENEMYDIALOGUE" or GetCurrentState() == "DIALOGRESULT" then
            Input.Confirm = Time.frameCount % 2
        end
        frame()
    end
end

local function defense(name)
    waitFor("DEFENDING")
    local wave = Wave[1]
    assert(wave.scriptname == "ASGORE_phase1_" .. name)
    wave.Update = function() end
    return wave
end

local function contact(wave, tag, value)
    local shot = wave.CreateProjectile("px", Player.x, Player.y)
    shot.sprite.Scale(40, 40) -- Keep contact while the arena finishes resizing.
    shot.SetVar(tag, value)
    frame()
    return shot
end

local function health(hp, maximum)
    assert(Player.hp == hp and Player.maxhp == maximum,
           ("expected %g/%d, got %g/%d"):format(hp, maximum, Player.hp, Player.maxhp))
end

local function close(a, b)
    assert(math.abs(a - b) < 0.001, ("expected %g, got %g"):format(b, a))
end

-- Right edges for the health values visited by this replay. The 46-pixel
-- texture has 43 interior columns, with one reserved at each nonempty end.
local edge = {[1]=2, [2]=3, [7]=4, [51]=23, [70]=31, [71]=32, [74]=33, [75]=34, [76]=34, [91]=41, [94]=42, [95]=42}
local function checkBar(burning)
    local bar = UI.hpbar.background
    local hpEdge = assert(edge[Player.hp]) * bar.xscale
    local maxEdge = assert(edge[Player.maxhp]) * bar.xscale
    close(bar.width * bar.xscale, barWidth)
    close(UI.hpbar.currentFill, Player.hp / originalMax)
    close(UI.hpbar.mask.width * UI.hpbar.mask.xscale, hpEdge)
    assert(hateFill.alpha > 0)
    close(hateMask.absx, bar.absx + maxEdge)
    close(hateMask.width * hateMask.xscale, barWidth - maxEdge)
    close(hateFill.absx, bar.absx)
    if burning then
        assert(burnFill.alpha > 0)
        -- At the HP values in this replay, the remaining burn fits one column.
        local safeEdge = hpEdge - bar.xscale
        close(burnMask.absx, bar.absx + safeEdge)
        close(burnMask.width * burnMask.xscale, hpEdge - safeEdge)
    else
        assert(burnFill.alpha == 0)
    end
end

local replay = coroutine.create(function()
    local wave = defense("trident")
    local spear = contact(wave, "type", "warning")
    health(99, 99)
    spear.SetVar("type", "1hit")
    frame()
    health(94, 95)
    -- One stationary projectile remains in contact through recovery.
    for _ = 1, 14 do
        frame()
        health(94, 95)
        checkBar(false)
    end
    for _ = 1, 2 do frame() end
    health(89, 91)
    spear.Remove()
    Player.Heal(90)
    health(91, 91)
    frame()
    checkBar(false)

    wave.EndWave()
    waitFor("ACTIONSELECT")
    Player.hp = 20
    assert(Inventory.GetItem(2) == "Instant Noodles")
    Inventory.UseItem(2)
    health(91, 91)
    frame()
    assert(GetCurrentState() == "DIALOGRESULT")
    nextwaves = {"ASGORE_phase1_tridentswing"}
    State("DEFENDING")
    wave = defense("tridentswing")
    local swing = contact(wave, "color", 1)
    health(91, 91) -- No hit during the telegraph.
    wave.blinkstage = 4
    swing.SetVar("color", 2)
    frame()
    health(91, 91) -- A stationary soul passes through cyan.
    swing.SetVar("color", 1)
    frame()
    health(85, 87)
    swing.Remove()
    wave.EndWave()
    waitFor("ACTIONSELECT")
    nextwaves = {"ASGORE_phase1_tridentswing_2"}
    State("DEFENDING")
    wave = defense("tridentswing_2")
    contact(wave, "type", 1).Remove()
    health(84, 86)
    contact(wave, "type", "red").Remove()
    health(51, 76)
    frame()
    checkBar(true)
    wave.EndWave()
    waitFor("ACTIONSELECT")
    local attack = Player.atk
    Player.hp = 31
    assert(Inventory.GetItem(6) == "Legendary Hero")
    Inventory.UseItem(6)
    assert(Player.atk == attack + 4)
    health(71, 76)
    assert(Inventory.ItemCount == 6)
    frame()
    checkBar(true) -- Legendary Hero leaves the current burn active.
    wave = defense("trident")
    wave.EndWave()
    waitFor("ACTIONSELECT")
    Inventory.AddItem("Nice Cream", 1)
    Player.hp = 56
    Inventory.UseItem(1)
    health(71, 76)
    assert(Player.atk == attack + 4 and Inventory.ItemCount == 6)
    frame()
    checkBar(false)

    wave = defense("trident")
    contact(wave, "type", "fire").Remove()
    for _ = 1, 65 do frame(); health(70, 76); checkBar(false) end
    wave.EndWave()
    waitFor("ACTIONSELECT")
    -- With no fire and three HP of headroom, a Snowman Piece restores exactly three.
    Inventory.AddItem("Snowman Piece", 1)
    assert(Inventory.ItemCount == 7 and Inventory.GetItem(1) == "Snowman Piece")
    Player.hp = 73
    Inventory.UseItem(1)
    health(76, 76)
    assert(Inventory.ItemCount == 6 and Inventory.GetItem(1) == "Butterscotch Pie")
    frame()
    checkBar(false)
    wave = defense("trident")
    wave.EndWave()
    waitFor("ACTIONSELECT")
    State("DEFENDING")
    wave = defense("trident")
    contact(wave, "type", "fire").Remove()
    for _ = 1, 60 do frame() end
    health(74, 75)
    frame()
    checkBar(true)

    -- ForceHP can grant overheal. The next accepted hit must clamp it.
    Player.ForceHP(120)
    contact(wave, "type", "1hit").Remove()
    health(71, 71)
    for _ = 1, 16 do AddAsgoreHate(0) end
    health(7, 7)
    Player.hp = 2
    health(2, 7)
    frame()
    checkBar(true)
    for _ = 1, 3 do AddAsgoreHate(0) end
    Player.Heal(90)
    health(1, 1)
    frame()
    checkBar(false)
    print("trident hits, HATE cap, healing and Cold verified")
    State("DONE")
end)

function Update()
    update()
    Input = {}
    local ok, err = coroutine.resume(replay)
    assert(ok, debug.traceback(replay, err))
end
