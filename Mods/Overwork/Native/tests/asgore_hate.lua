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
        if name == "UI/LastStand/hp_empty" then hateFill, hateMask = sprite, lastMask end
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
local edge = {[1]=2, [2]=3, [3]=3, [55]=25, [74]=33, [75]=34, [89]=40, [91]=41, [94]=42, [95]=42, [97]=43}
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
    health(94, 97)
    -- One stationary projectile remains in contact through recovery.
    for _ = 1, 14 do
        frame()
        health(94, 97)
        checkBar(false)
    end
    for _ = 1, 2 do frame() end
    health(89, 95)
    spear.Remove()
    Player.Heal(90)
    health(95, 95)
    frame()
    checkBar(false)

    wave.EndWave()
    waitFor("ACTIONSELECT")
    Player.hp = 20
    assert(Inventory.GetItem(2) == "Instant Noodles")
    Inventory.UseItem(2)
    health(95, 95)
    frame()
    assert(GetCurrentState() == "DIALOGRESULT")
    nextwaves = {"ASGORE_phase1_tridentswing"}
    State("DEFENDING")
    wave = defense("tridentswing")
    local swing = contact(wave, "color", 1)
    health(95, 95) -- No hit during the telegraph.
    wave.blinkstage = 4
    swing.SetVar("color", 2)
    frame()
    health(95, 95) -- A stationary soul passes through cyan.
    swing.SetVar("color", 1)
    frame()
    health(89, 93)
    swing.Remove()
    wave.EndWave()
    waitFor("ACTIONSELECT")
    nextwaves = {"ASGORE_phase1_tridentswing_2"}
    State("DEFENDING")
    wave = defense("tridentswing_2")
    contact(wave, "type", 1).Remove() -- The swing's fireballs only ignite.
    health(88, 93)
    contact(wave, "type", "red").Remove()
    health(55, 91)
    frame()
    checkBar(true)
    wave.EndWave()
    waitFor("ACTIONSELECT")
    local cold = "Cold"
    assert(Inventory.GetItem(3) == cold)
    Inventory.UseItem(3)
    health(75, 91)
    assert(Inventory.ItemCount == 6)
    frame()
    checkBar(false)

    wave = defense("trident")
    contact(wave, "type", "fire").Remove()
    for _ = 1, 65 do frame(); health(74, 91); checkBar(false) end
    wave.EndWave()
    waitFor("ACTIONSELECT")
    -- With no fire and three HP of headroom, Cold restores exactly three.
    Inventory.AddItem(cold, 1)
    assert(Inventory.ItemCount == 7 and Inventory.GetItem(1) == cold)
    Player.hp = 88
    Inventory.UseItem(1)
    health(91, 91)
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
    health(89, 91)
    frame()
    checkBar(true)

    -- ForceHP can grant overheal. The next accepted hit must clamp it.
    Player.ForceHP(120)
    contact(wave, "type", "1hit").Remove()
    health(89, 89)
    for _ = 1, 43 do AddAsgoreHate(0) end
    health(3, 3)
    Player.hp = 2
    health(2, 3)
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
