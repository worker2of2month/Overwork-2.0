local shield = Encounter.enemies[1].isactive
local spear = Encounter.enemies[2].isactive
local beats = shield and spear and {"shield", "spear", "shield"} or
              shield and {"shield", "shield", "shield"} or {"spear", "spear", "spear"}
local age, beat, launched = 0, 1, false
local warnings, pieces = {}, {}
local white, iron, gold = {242, 240, 233}, {90, 86, 102}, {221, 175, 91}
local lanes = {-42, -14, 14, 42}

local function tile(x, y, w, h, color, damage)
    local p = CreateProjectile("px", x, y, "ArenaClipped")
    p.sprite.Scale(w, h)
    p.sprite.color32 = color
    p.SetVar("damage", damage)
    return p
end

local function mark(x, y, w, h)
    warnings[#warnings + 1] = tile(x, y, w, h, gold, 0)
end

local function piece(x, y, w, h, color, damage, dx, dy)
    local p = tile(x, y, w, h, color, damage)
    pieces[#pieces + 1] = {bullet = p, dx = dx, dy = dy}
    return p
end

local function showFormation(live)
    Encounter.Call("GuardBeat", {beats[beat] == "shield" and 1 or 2, live and "release" or "warn"})
    if beats[beat] == "shield" then
        local opening = ({0, 1, -1})[beat]
        for column = -3, 3 do
            if column ~= opening and column ~= opening + 1 then
                local x = column * 27
                if live then
                    piece(x, 65, 20, 13, white, 3, 0, -117)
                    piece(x, 64, 14, 7, iron, 0, 0, -117)
                    piece(x, 57, 12, 3, white, 3, 0, -117)
                else
                    mark(x, 57, 17, 3)
                    mark(x, 52, 3, 5)
                end
            end
        end
    else
        local side = beat == 2 and 1 or -1
        local clearLane = ({3, 2, 4})[beat]
        for i, y in ipairs(lanes) do
            if i ~= clearLane then
                if live then
                    local dx = -side * 163
                    local head = piece(side * 100, y, 7, 7, white, 3, dx, 0)
                    head.sprite.rotation = 45
                    piece(side * 114, y, 25, 3, white, 3, dx, 0)
                    piece(side * 107, y, 3, 6, iron, 3, dx, 0)
                else
                    mark(side * 92, y, 8, 3)
                    mark(side * 85, y, 3, 3)
                end
            end
        end
    end
end

local function removeWarnings()
    for _, mark in ipairs(warnings) do mark.Remove() end
    warnings = {}
end

showFormation(false)

function Update()
    age = age + Time.dt
    if not launched and age >= .70 then
        removeWarnings()
        showFormation(true)
        Audio.PlaySound(beats[beat] == "shield" and "hammerhit" or "spearswing", .28)
        launched = true
    end
    for i = #pieces, 1, -1 do
        local part = pieces[i]
        local p = part.bullet
        p.Move(part.dx * Time.dt, part.dy * Time.dt)
        if math.abs(p.x) > 134 or p.y < -76 then
            p.Remove()
            table.remove(pieces, i)
        end
    end
    if launched and #pieces == 0 then
        if beat == #beats then EndWave(); return end
        beat, age, launched = beat + 1, 0, false
        showFormation(false)
    end
end

function OnHit(bullet)
    local damage = bullet.GetVar("damage")
    if damage > 0 then Player.Hurt(damage, .8) end
end

function EndingWave()
    removeWarnings()
    for _, part in ipairs(pieces) do part.bullet.Remove() end
    pieces = {}
end
