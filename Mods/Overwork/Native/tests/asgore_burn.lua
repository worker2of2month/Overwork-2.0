dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local start, update = EncounterStarting, Update
local mask, fill, snowflake

function EncounterStarting()
    local create = CreateSprite
    CreateSprite = function(name, layer)
        local sprite = create(name, layer)
        if not fill and name == "px" then mask = sprite end
        if name == "UI/LastStand/hp_full" then fill = sprite end
        if name == "UI/LastStand/cold_snowflake" then snowflake = sprite end
        return sprite
    end
    start()
    CreateSprite = create
    assert(Inventory.GetItem(4) == "Snowman Piece")
    assert(mask and fill and fill.alpha == 0)
    assert(snowflake and snowflake.alpha == 0, "Cold indicator visible before using the item, or missing")
    Player.hp = 50
end

local frame = coroutine.yield

local function checkSnowflake()
    local label = UI.hplabel
    local left = snowflake.absx - snowflake.xpivot * snowflake.width * snowflake.xscale
    local right = left + snowflake.width * snowflake.xscale
    assert(snowflake.alpha > 0 and snowflake.alpha == label.alpha, "Cold indicator hidden during protection")
    assert(left > UI.namelv.absx + UI.namelv.GetTextWidth() and right < label.absx, "Cold indicator overlaps the HUD")
    assert(math.abs(snowflake.absy - (label.absy + label.height * label.yscale / 2)) <= 1, "Cold indicator moved away from HP")
end

local function waitForState(state)
    while GetCurrentState() ~= state do
        if GetCurrentState() == "ENEMYDIALOGUE" or GetCurrentState() == "DIALOGRESULT" then
            Input.Confirm = Time.frameCount % 2
        end
        frame()
    end
end

local function defense()
    waitForState("DEFENDING")
    -- Place individual fireballs at known times. The engine resolves the
    -- collision and dispatches the production wave's OnHit on the next frame.
    Wave[1].Update = function() end
    return Wave[1]
end

local function hit(wave, kind, damage, maxLoss)
    local hp, limit = Player.hp, Player.maxhp
    local shot = wave.CreateProjectile("firebullet0", Player.x, Player.y)
    shot.SetVar("type", kind or "spark")
    frame()
    assert(Player.hp == hp - (damage or 1), "unexpected fire contact damage")
    assert(Player.maxhp == limit - (maxLoss or 1), "unexpected fire contact max HP loss")
    shot.Remove()
    return Time.time
end

local function checkBar(ticks)
    if ticks == 0 or Player.hp == 1 then assert(fill.alpha == 0); return end
    local bar = UI.hpbar.background
    local function edge(hp)
        if hp == 1 then return 2 end
        return 1 + math.max(2, math.floor(43 * hp / 99 + 0.5))
    end
    local right = edge(Player.hp)
    local left = math.min(right - 1, edge(math.max(1, Player.hp - ticks)))
    local color = fill.color32
    assert(fill.alpha == 1 and color[1] == 255 and color[2] == 135 and color[3] == 60)
    assert(math.abs(mask.absx - bar.absx - left * bar.xscale) < 0.001)
    assert(math.abs(mask.width * mask.xscale - (right - left) * bar.xscale) < 0.001)
    assert(math.abs(fill.absx - bar.absx) < 0.001)
end

local replay = coroutine.create(function()
    State("ENEMYDIALOGUE")
    local wave = defense()
    local lit = hit(wave)
    checkBar(2)
    while Time.time - lit < 0.55 do
        assert(Player.hp == 49)
        frame()
    end
    hit(wave)
    checkBar(4)
    wave.EndWave()
    waitForState("ACTIONSELECT")
    local contacts = 2
    local function checkTicks()
        local totalBurn = contacts * 2
        local ticks = math.min(totalBurn, math.floor(Time.time - lit + 1e-9))
        assert(Player.hp == 50 - contacts - ticks, "early, delayed or duplicated burn tick")
        assert(Player.maxhp == 99 - contacts, "burn ticks reduced max HP")
        checkBar(totalBurn - ticks)
    end
    -- Observe the first tick in the menu and the rest in a fresh wave.
    while Time.time - lit < 1.15 do checkTicks(); frame() end
    checkTicks()
    State("DEFENDING")
    wave = defense()
    hit(wave) -- Three ticks remain from the first two hits. Add two more.
    contacts = contacts + 1
    checkBar(5)
    while Time.time - lit < 7.2 do checkTicks(); frame() end
    checkTicks()
    assert(Player.hp == 41)
    hit(wave)
    hit(wave)
    wave.EndWave()
    waitForState("ACTIONSELECT")
    checkBar(4)
    SetAction("ITEM")
    Input.Confirm = 1
    frame()
    assert(GetCurrentState() == "ITEMMENU")
    Input.Right = 1
    frame()
    Input.Down = 1
    frame()
    Input.Confirm = 1
    frame()
    assert(GetCurrentState() == "DIALOGRESULT" and Inventory.ItemCount == 7)
    assert(Inventory.GetItem(4) == "Snowman Piece" and Player.hp == 84 and Player.maxhp == 94)
    checkSnowflake()
    checkBar(0)

    wave = defense()
    assert(Player.hp == 84)
    UI.Hide(true)
    frame()
    assert(snowflake.alpha == 0, "Cold indicator visible while HP is hidden")
    UI.Hide(false)
    frame()
    checkSnowflake()
    local protectedHit = hit(wave, "spark", 1, 0)
    while Time.time - protectedHit < 1.2 do
        assert(Player.hp == 83)
        checkSnowflake()
        checkBar(0)
        frame()
    end
    hit(wave, "falling", 5, 0)
    while Player.isHurting do frame() end
    hit(wave, "stream", 4, 0)
    checkSnowflake()
    checkBar(0)
    wave.EndWave()
    waitForState("ACTIONSELECT")
    assert(snowflake.alpha == 0, "Cold indicator still visible after protection ended")
    State("DEFENDING")
    wave = defense()
    Player.hp = 10
    local relit = hit(wave)
    assert(snowflake.alpha == 0, "Cold indicator reappeared on the next wave")
    while Time.time - relit < 3.2 do
        local ticks = math.min(2, math.floor(Time.time - relit + 1e-9))
        assert(Player.hp == 9 - ticks, "a single spark must only cost two HP after contact")
        checkBar(2 - ticks)
        frame()
    end
    assert(Player.hp == 7)

    Player.hp = 3
    local lowHit = hit(wave)
    checkBar(2)
    while Time.time - lowHit + 1e-9 < 1 do
        assert(Player.hp == 2)
        frame()
    end
    assert(Player.hp == 1)
    checkBar(0)
    Player.Heal(99)
    local healedHP = Player.hp
    while Time.time - lowHit < 3 do
        assert(Player.hp == healedHP, "burn resumed after healing from 1 HP")
        checkBar(0)
        frame()
    end
    hit(wave, "stream", 4, 3)
    hit(wave, "stream", 0, 0) -- Overlapping flames during recovery count as one contact.
    while Player.isHurting do frame() end
    hit(wave, "falling", 5, 1)
    print("burn timing, health bar and Cold verified", GetLanguage())
    State("DONE")
end)

function Update()
    update()
    Input = {}
    local ok, err = coroutine.resume(replay)
    assert(ok, debug.traceback(replay, err))
end
