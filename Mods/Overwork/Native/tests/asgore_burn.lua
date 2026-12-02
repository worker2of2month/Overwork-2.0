dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local start, update = EncounterStarting, Update
local mask, fill

function EncounterStarting()
    local create = CreateSprite
    CreateSprite = function(name, layer)
        local sprite = create(name, layer)
        if not fill and name == "px" then mask = sprite end
        if name == "UI/LastStand/hp_full" then fill = sprite end
        return sprite
    end
    start()
    CreateSprite = create
    assert(Inventory.GetItem(4) == (GetLanguage() == "ru" and "Холодный" or "Cold"))
    assert(mask and fill and fill.alpha == 0)
    Player.hp = 6
end

local frame = coroutine.yield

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

local function hit(wave)
    local hp = Player.hp
    local shot = wave.CreateProjectile("firebullet0", Player.x, Player.y)
    shot.SetVar("type", "spark")
    frame()
    assert(Player.hp == hp - 1, "one fireball must deal exactly one contact damage")
    shot.Remove()
    return Time.time
end

local function checkBar(visible)
    if not visible then assert(fill.alpha == 0); return end
    local bar = UI.hpbar.background
    -- Two reserved pixels cover the left frame and the last safe HP.
    -- The stock skin has 43 interior columns to share between 99 HP.
    local right = 1 + math.max(2, math.floor(43 * Player.hp / 99 + 0.5))
    local color = fill.color32
    assert(fill.alpha == 1 and color[1] == 255 and color[2] == 135 and color[3] == 60)
    assert(math.abs(mask.absx - bar.absx - 2 * bar.xscale) < 0.001)
    assert(math.abs(mask.width * mask.xscale - (right - 2) * bar.xscale) < 0.001)
    assert(math.abs(fill.absx - bar.absx) < 0.001)
end

local replay = coroutine.create(function()
    State("ENEMYDIALOGUE")
    local wave = defense()
    local lit = hit(wave)
    checkBar(true)
    while Time.time - lit < 0.55 do
        assert(Player.hp == 5)
        frame()
    end
    hit(wave)
    wave.EndWave()
    waitForState("ACTIONSELECT")
    local function checkTicks()
        local ticks = math.floor(Time.time - lit + 1e-9)
        assert(Player.hp == math.max(1, 4 - ticks), "early, delayed or duplicated burn tick")
        checkBar(Player.hp > 1)
    end
    -- Observe the first tick in the menu and the rest in a fresh wave.
    while Time.time - lit < 1.15 do checkTicks(); frame() end
    checkTicks()
    State("DEFENDING")
    wave = defense()
    while Time.time - lit < 4.2 do checkTicks(); frame() end
    checkTicks()
    assert(Player.hp == 1)
    Player.Heal(20)
    wave.EndWave()
    waitForState("ACTIONSELECT")
    checkBar(true)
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
    assert(Inventory.GetItem(4) == "Snowman Piece" and Player.hp == 21)
    checkBar(false)

    wave = defense()
    assert(Player.hp == 21)
    local protectedHit = hit(wave)
    while Time.time - protectedHit < 1.2 do
        assert(Player.hp == 20)
        checkBar(false)
        frame()
    end
    hit(wave)
    checkBar(false)
    wave.EndWave()
    waitForState("ACTIONSELECT")
    State("DEFENDING")
    wave = defense()
    local relit = hit(wave)
    checkBar(true)
    while Time.time - relit < 1.1 do
        assert(Player.hp == 18 - math.floor(Time.time - relit + 1e-9))
        frame()
    end
    print("burn timing, health bar and Cold verified", GetLanguage())
    State("DONE")
end)

function Update()
    update()
    Input = {}
    local ok, err = coroutine.resume(replay)
    assert(ok, debug.traceback(replay, err))
end
