local ru = GetLanguage() == "ru"
enemies = {"Watch Shield", "Watch Spear"}
enemypositions = {{-93, 2}, {84, 2}}
encountertext = ru and "Двое стражей загораживают проход." or "Two guards bar the passage."
music = "anticipation_post_genocide"
autolinebreak = true
flee = false
arenasize = {196, 124}
wavetimer = 7.5
nextwaves = {"Castle Watch Formation"}

-- Each time is the end of a pose. On the second breath he blinks and adjusts his grip.
local shieldIdle = {
    {1.15, ""}, {1.53, "-inhale"}, {1.85, "-rise"}, {2.37, "-crest"}, {2.93, "-exhale"}, {3.33, "-settle"},
    {3.85, ""}, {3.94, "-blink"}, {4.48, ""}, {4.86, "-inhale"}, {5.18, "-rise"}, {5.70, "-crest"},
    {6.06, "-exhale"}, {6.21, "-catch"}, {6.65, "-regrip"}, {6.83, "-catch"}, {7.06, "-exhale"}, {7.46, "-settle"}
}
local spearIdle = {{.53, ""}, {1.06, "-idle"}}

-- Each fall time marks the end of the corresponding drawing.
local guards = {
    {art = "CastleWatch/Shield", side = 1, idle = shieldIdle, fall = {.13, .43, .66, .78, .92, 1.31}},
    {art = "CastleWatch/Spear", side = -1, idle = spearIdle, fall = {.15, .37, .59, .71, .95, 1.24}}
}
-- Tip in the 112x96 weapon drawing (top-left origin), clockwise angle from vertical.
local spearTips = {
    [3] = {105.4, 29.0, 46}, [4] = {102.9, 93.4, 100},
    [5] = {103.2, 81.7, 84}, [6] = {101.5, 90.5, 90}
}
local oldLevel
local finalTurn = false

local function pose(i, frame, offset)
    local g, sprite = guards[i], enemies[i].monstersprite
    local image = g.art .. frame
    if sprite.spritename ~= image then sprite.Set(image) end
    local x = g.side * (offset or 0)
    if g.offset ~= x then sprite.Move(x - g.offset, 0); g.offset = x end
end

local function begin(i, phase)
    local g = guards[i]
    g.phase, g.age = phase, 0
end

function EncounterStarting()
    require("Libraries/LastStandHUD")()
    NewAudio.PlayMusic("src", music, true)
    oldLevel = Player.lv
    for i, g in ipairs(guards) do
        enemies[i].monstersprite.Scale(2, 2)
        enemies[i].Call("SetBubbleOffset", {i == 1 and 26 or -10, 0})
        enemies[i].Call("SetDamageUIOffset", {i == 1 and -136 or 137, 16})
        g.phase, g.age, g.offset = "idle", (i - 1) * .28, 0
    end
end

-- The wave calls these at its warning and release, on the same clock as its projectiles.
function GuardBeat(i, phase)
    if enemies[i].isactive then begin(i, phase) end
end

function GuardSeesSwing(i)
    begin(i, "brace")
    pose(i, "-move")
end

local function markFloor(g, sprite)
    g.floorX = sprite.absx - Arena.currentx
    g.floorY = sprite.absy - Arena.currenty - Arena.currentheight
end

local function floorPoint(g)
    return Arena.currentx + g.floorX, Arena.currenty + Arena.currentheight + g.floorY
end

local function moveSpear(g)
    if g.stage < 3 then
        local holder = enemies[2].monstersprite
        g.weapon.MoveToAbs(holder.absx, holder.absy)
        return
    end
    local stage = g.stage
    local from, to = spearTips[stage], spearTips[math.min(6, stage + 1)]
    local u = 0
    if stage < 6 then
        local start = g.fall[stage - 1]
        u = math.min(1, (g.age - start) / (g.fall[stage] - start))
        -- Gravity accelerates the drop and slows the short rebound from the stone.
        u = stage == 4 and (1 - (1 - u)^2) or u*u
    end
    local x = from[1] + (to[1] - from[1]) * u
    local y = from[2] + (to[2] - from[2]) * u
    g.weapon.rotation = (from[3] - to[3]) * u
    local floorX, floorY = floorPoint(g)
    g.weapon.MoveToAbs(floorX + (x - 56) * g.weapon.xscale, floorY + (96 - y) * g.weapon.yscale)
end

local function fallPose(i, stage)
    local g, sprite = guards[i], enemies[i].monstersprite
    g.stage = stage
    pose(i, "-fall" .. stage)
    if i == 2 then
        local art = g.art .. "-fall-weapon" .. stage
        if stage == 1 then
            g.weapon = CreateSprite(art, "BelowArena")
            g.weapon.SetPivot(.5, 0)
            g.weapon.Scale(sprite.xscale, sprite.yscale)
            markFloor(g, sprite)
            g.weapon.MoveToAbs(sprite.absx, sprite.absy)
        else
            g.weapon.Set(art)
            local tip = spearTips[stage]
            if tip then g.weapon.SetPivot(tip[1] / 112, 1 - tip[2] / 96) end
        end
        if stage == 4 then Audio.PlaySound("Overworld/chest_latch", .22) end
    elseif stage == 3 then
        Audio.PlaySound("hammerhit", .16)
    end
end

function GuardHit(i)
    local g = guards[i]
    if g.phase == "fall" or g.phase == "dust" then return end
    State("NONE")
    begin(i, "fall")
    fallPose(i, 1)
    local partner = 3 - i
    if enemies[partner].isactive and enemies[partner].hp > 0 then begin(partner, "recoil") end
end

-- Native HP and its floating number are already applied at HandleAttack. OnDeath
-- arrives after the number finishes; it must not restart the collapse.
function GuardDown(i)
    GuardHit(i)
end

local function finishGuard(i)
    enemies[i].Call("Kill", false)
    if enemies[1].isactive or enemies[2].isactive then
        local partner = 3 - i
        if enemies[partner].hp > 0 then
            finalTurn = true
            State("ENEMYDIALOGUE")
        end
        return
    end
    SetRealGlobal("Overwork.CastleWatch.Defeated", true)
    local experience = enemies[1].xp + enemies[2].xp
    local reward = ru and ("Получено " .. experience .. " ОП.") or ("Earned " .. experience .. " EXP.")
    if Player.lv > oldLevel then reward = reward .. (ru and " УР повышен." or " LOVE increased.") end
    BattleDialog({ru and "[color:ff0000]Я бью ещё раз. Лезвие высекает искру из камня."
                      or "[color:ff0000]I swing again. The blade strikes a spark from the stone.", reward})
end

local function copyPose(art, sprite)
    local part = CreateSprite(art, "BelowArena")
    part.SetPivot(.5, 0)
    part.Scale(sprite.xscale, sprite.yscale)
    part.MoveToAbs(sprite.absx, sprite.absy)
    return part
end

local function dissolve(i)
    local g, sprite = guards[i], enemies[i].monstersprite
    local body = copyPose(i == 1 and g.art .. "-ground-body" or sprite.spritename, sprite)
    if i == 1 then
        markFloor(g, sprite)
        g.weapon = copyPose(g.art .. "-ground-gear", sprite)
    end
    sprite.alpha = 0
    body.Dust(true, true)
    begin(i, "dust")
end

local function animate(i, g)
    g.age = g.age + Time.dt
    local t = g.age
    if g.phase == "idle" then
        local cycleTime = t % g.idle[#g.idle][1]
        for _, frame in ipairs(g.idle) do
            if cycleTime < frame[1] then
                pose(i, frame[2])
                break
            end
        end
    elseif g.phase == "warn" then
        local windup = i == 1 and .24 or .45
        pose(i, t < windup and "-move" or "-ready")
    elseif g.phase == "release" then
        if t < .24 then pose(i, "-ready", i == 1 and 4 or 8)
        elseif t < .45 then pose(i, "-move", 2)
        else begin(i, "idle") end
    elseif g.phase == "brace" then
        if i == 1 then pose(i, t < .18 and "-move" or "-ready")
        else pose(i, t < .32 and "-move" or "-ready", t < .32 and 0 or -2) end
    elseif g.phase == "recoil" then
        if t < .20 then pose(i, "-idle", -2)
        elseif t < .48 then pose(i, "-move", i == 1 and 2 or -4)
        elseif t < .78 then pose(i, "-ready", i == 1 and 4 or -2)
        elseif t < 1.03 then pose(i, "-move")
        else begin(i, "idle") end
    elseif g.phase == "fall" and t >= g.fall[g.stage] then
        if g.stage == #g.fall then dissolve(i)
        else fallPose(i, g.stage + 1) end
    elseif g.phase == "dust" and t >= 1.75 then
        finishGuard(i)
    end
end

function Update()
    for i, g in ipairs(guards) do
        if enemies[i].isactive then animate(i, g) end
    end
    if guards[1].weapon then guards[1].weapon.MoveToAbs(floorPoint(guards[1])) end
    if guards[2].weapon then moveSpear(guards[2]) end
end

function EnemyDialogueStarting()
    for i, guard in ipairs(enemies) do
        if guard.isactive and not guard.currentdialogue then
            if finalTurn then
                guard.currentdialogue = {ru and (i == 1 and "Ты же стояла\nза щитом..." or "Встань.\nПрошу.")
                                            or (i == 1 and "You were right\nbehind me..." or "Get up.\nPlease.")}
            elseif i == 1 then
                guard.currentdialogue = {ru and "Держи проход!" or "Hold the line!"}
            else
                guard.currentdialogue = {ru and "Они ещё\nне ушли." or "They're still\ngetting out."}
            end
        end
    end
    finalTurn = false
end

function DefenseEnding()
    if enemies[1].isactive and enemies[2].isactive then
        encountertext = ru and "На камне осталась царапина от щита." or "The shield has scored the stone."
    else
        encountertext = ru and "[color:ff0000]Я крепче сжимаю оружие." or "[color:ff0000]I tighten my grip."
    end
end
