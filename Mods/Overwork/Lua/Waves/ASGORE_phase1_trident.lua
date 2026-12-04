local dealDamage = require "AsgoreDamage"
local effects = require "TridentEffects"
local warningSign = require "FireWarningSign"
local summonPalm = require "ArenaPalm"

local warningScale = 0.75
local tridentScale = 88 * warningScale / 41
local patterns = {
    { windup = 67, throwSpeed = 12, cycle = 144, wallGap = 92, sway = 18, wallPeriod = 270, wallSpeed = 1,
      rows = 12, rowInterval = 14, rainSpeed = 2.0, rainGap = 65, sweep = 16, turns = 0.5 },
    { windup = 51, throwSpeed = 15, cycle = 115, wallGap = 76, sway = 30, wallPeriod = 220, wallSpeed = 1.25,
      rows = 20, rowInterval = 11, rainSpeed = 2.4, rainGap = 55, sweep = 31, turns = 1 },
    { windup = 40, throwSpeed = 18, cycle = 94, wallGap = 66, sway = 36, wallPeriod = 175, wallSpeed = 1.5,
      rows = 29, rowInterval = 9, rainSpeed = 2.85, rainGap = 47, sweep = 39, turns = 1.5 },
    { windup = 50, throwSpeed = 16, cycle = 108, wallGap = 64, wallSpeed = 1.45,
      rows = 22, rowInterval = 6, rainSpeed = 2.45, rainSway = 8 },
    { windup = 45, throwSpeed = 18, cycle = 106, wallGap = 60, wallSpeed = 1.65,
      rows = 30, rowInterval = 5, rainSpeed = 2.95, rainSway = 10 }
}
local tier = Encounter.attackTier or 5
local quiet = (Encounter.campaignDifficulty or 3) >= 3
local original = tier >= 4
local pattern = patterns[tier]
Encounter.wavetimer = math.huge
Arena.Resize(150, 150)
Arena.MoveTo(Arena.x, Arena.y - 12, true, false)

attack_number, spawntimer = 0, 0
fireballs, FireWall = {}, {}
local frame, rainFrame, rows = 0, 0, 0
local push, returning
local shoveDistance = 24 + 6 * tier
-- Leave enough time to walk against even the fastest part of the palm's shove.
local shoveTransit = math.max(0.92, shoveDistance / 36)
local rainOriginX
local emitterSpacing = 60
local rainExtent = (Arena.width + shoveDistance) / 2
local direction = 1
local wallInterval = math.floor(15 / pattern.wallSpeed)
local extraWarning = Encounter.asgoreTauntedWave and 18 or 0
local windup, throwSpeed, cycle = pattern.windup + extraWarning, pattern.throwSpeed, pattern.cycle + extraWarning
local wallGap, retractFrame, retractSpeed = pattern.wallGap, 0, 0
local emitterHeights = {}
if original then
    for lane = 1, 3 do emitterHeights[lane] = 333 + lane * 20 + math.random(0, 55) end
end
local function advance(bullets, speed, wall)
    for i = #bullets, 1, -1 do
        local shot = bullets[i]
        local dx = 0
        local sway = original and not wall and shot.GetVar("sway")
        if sway then
            local age = rainFrame - shot.GetVar("born")
            dx = sway * (math.sin(age / 10) - math.sin((age - 1) / 10))
        end
        shot.Move(dx, -speed)
        if wall then
            local phase = math.floor(Time.wave * 10 + shot.y / 16)
            shot.sprite.xscale = phase % 2 == 0 and 1 or -1
        end
        if shot.y + shot.sprite.height * shot.sprite.yscale / 2 <= -Arena.currentheight / 2 then
            shot.Remove()
            table.remove(bullets, i)
        end
    end
end

local function wallRow()
    local center
    if original then center = -1.5 + 30 * math.cos(frame / 40)
    else center = pattern.sway * math.sin(frame * 2 * math.pi / pattern.wallPeriod) end
    for side = -1, 1, 2 do
        local wall = CreateProjectile("fire_wall", center, 86, "ArenaClipped")
        wall.Move(side * (wallGap + wall.sprite.width) / 2, 0)
        wall.SetVar("type", "stream")
        FireWall[#FireWall + 1] = wall
    end
end

local function rainShot(x, y)
    local shot = CreateProjectile("hitbox_fire", rainOriginX - Arena.currentx + x, y, "ArenaRain")
    shot.SetVar("type", "fire")
    shot.sprite.Scale(0.95, 0.95)
    shot.sprite.SetAnimation({"firebullet0", "firebullet1"}, 0.1)
    shot.ppcollision = true
    fireballs[#fireballs + 1] = shot
    return shot
end

local function rainRow()
    rows = rows + 1
    if original then
        for lane, y in ipairs(emitterHeights) do
            for side = -1, 1, 2 do
                local shot = rainShot((lane - 2) * emitterSpacing, y)
                shot.SetVar("sway", side * pattern.rainSway)
                shot.SetVar("born", rainFrame)
            end
        end
        -- Fill the outside of the two outer streams; the two inner lanes stay open.
        for column = 1, math.ceil((rainExtent - emitterSpacing) / 16) do
            local x = emitterSpacing + column * 16
            rainShot(-x, emitterHeights[1])
            rainShot(x, emitterHeights[3])
        end
        return
    end
    -- Bullets in a row share a height. The opening seen above the arena
    -- reaches the soul intact, even when the next row changes direction.
    local progress = (rows - 1) / (pattern.rows - 1)
    local center = pattern.sweep * math.sin(progress * pattern.turns * 2 * math.pi)
    local lip = pattern.rainGap / 2 + 8
    local columns = math.ceil((rainExtent + math.abs(center) - lip) / 16)
    for column = 0, columns do
        for side = -1, 1, 2 do
            local x = center + side * (lip + column * 16)
            rainShot(x, 320)
        end
    end
end

local function prepareThrow()
    direction = tier ~= 4 and tier > 1 and attack_number % 2 == 0 and -1 or 1
    local aim = math.max(-44, math.min(44, Player.y))
    if original then
        local step = attack_number - 1
        windup = pattern.windup - 4 * step + extraWarning
        throwSpeed = pattern.throwSpeed + step
        cycle = pattern.cycle - 8 * step + extraWarning
        wallGap = math.max(48, pattern.wallGap - 4 * step)
        retractFrame = 4 + windup + math.ceil(180 / throwSpeed) + 8
        retractSpeed = 7 + step
        aim = Player.y
        if aim < -43 then aim = aim + 30 elseif aim > 50 then aim = aim - 30 end
    end
    local aimY = Player.absy - Player.y + aim
    Audio.PlaySound("bwoar")
    if not quiet then Audio.PlaySound("Warning") end
    warning = effects.create("warning/WarningTrident", "ArenaClipped", -1)
    warning.color = {0.9, 0.9, 0.9}
    warning.Scale(warningScale, warningScale)
    warning.MoveToAbs(Arena.x, aimY)
    warning_sign = effects.create(quiet and "warning/warning_exclamation" or "asgore_phase1/attack/forge/throw_entry", "ArenaClipped", -1)
    if quiet then warningSign(warning_sign, 0.34)
    else warning_sign.rotation = direction == 1 and 0 or 180 end
    warning_sign.MoveToAbs(Arena.x - direction * (Arena.currentwidth / 2 - 16), aimY)
end

local function releaseThrow()
    local startX = Arena.currentx - direction * (Arena.currentwidth / 2 + 20)
    bullet = CreateProjectileAbs("asgore_phase1/attack/trident_attack", startX, warning.absy, "ArenaClipped")
    bullet.sprite.Scale(tridentScale, tridentScale)
    bullet.sprite.SetPivot(1, 47.5 / bullet.sprite.height)
    bullet.sprite.rotation = direction == 1 and 0 or 180
    bullet.ppcollision = true
    bullet.SetVar("type", "1hit")
end

function Update()
    frame = frame + 1
    spawntimer = spawntimer + 1
    if attack_number < 6 then
        if spawntimer == 4 then
            attack_number = attack_number + 1
            if attack_number < 6 then prepareThrow() end
        end
        if attack_number < 6 then
            if not quiet and warning_sign and warning_sign.isactive then
                local bright = math.floor((spawntimer - 4) / 6) % 2 == 0
                warning_sign.alpha = bright and 1 or 0.72
            end
            local wallFrame = original and frame - 1 or frame
            if wallFrame % wallInterval == 0 then wallRow() end
            if spawntimer == 4 + windup then
                releaseThrow()
                warning.Remove()
                warning_sign.Remove()
                Audio.PlaySound("spearswing")
                Misc.ShakeScreen(5, 10, false)
            end
            if spawntimer >= 4 + windup and bullet then
                if original then
                    if spawntimer >= retractFrame then bullet.Move(-direction * retractSpeed, 0)
                    else bullet.MoveTo(direction * math.min(85, direction * bullet.x + throwSpeed), bullet.y) end
                else
                    bullet.Move(direction * throwSpeed, 0)
                end
                if (original and direction * bullet.x <= -100) or
                   (not original and direction * bullet.x > Arena.width / 2 + bullet.sprite.width * tridentScale) then
                    bullet.Remove()
                    bullet = nil
                end
            end
            if spawntimer == cycle then spawntimer = 0 end
        end
    end
    if attack_number == 6 then
        if rainFrame == 0 then
            -- The same falling lanes must fit both the resting and the displaced arena.
            rainOriginX = Arena.currentx - shoveDistance / 2
            push = summonPalm(-shoveDistance, 0, 0.82, shoveTransit, 0.32)
        elseif rainFrame >= 128 and not push and not returning then
            returning = true
            push = summonPalm(shoveDistance, 0, 0.82, shoveTransit, 0.32)
        end
        if push and push(Time.dt) then push = nil end
        if rows < pattern.rows and (not original or rainFrame > 15) and rainFrame % pattern.rowInterval == 0 then rainRow() end
        rainFrame = rainFrame + 1
    end
    advance(FireWall, pattern.wallSpeed, true)
    advance(fireballs, pattern.rainSpeed, false)
    if rows == pattern.rows and #fireballs == 0 and #FireWall == 0 and returning and not push then EndWave() end
end

EndingWave = effects.clear

function OnHit(bullet)
    local kind = bullet.GetVar("type")
    dealDamage(kind == "1hit" and "trident" or kind)
end
