CreateLayer("AsgoreMiss", "BelowArena", true)

local folder = "asgore_phase1/"
local parts = {}
local function part(name, parent)
    local sprite = CreateSprite(name and folder .. name or "empty", "BelowArena")
    if parent then
        sprite.SetParent(parent)
        sprite.SetAnchor(0.5, 0.5)
        sprite.MoveTo(0, 0)
    end
    parts[#parts + 1] = sprite
    return sprite
end

-- The body parts share the original 402 x 248 canvas. Centred anchors align their pixels.
asgoreCape = part("cape")
asgoreFeet = part("feet")

asgoreLegs = part("legs", asgoreFeet)
asgoreDress = part("tabard", asgoreLegs)
asgoreLeftUpperArm = part("upper_arm_left", asgoreDress)
asgoreRightUpperArm = part("upper_arm_right", asgoreDress)
asgoreTorso = part("torso", asgoreDress)
-- This cel has the same face and an unlit eye socket. The eye layer supplies the glow.
asgoreHead = part("ending/ready", asgoreTorso)
local eye = part("eye_0", asgoreHead)
local eyeLit = false
eye.alpha = 0
local sweat = {part("sweat", asgoreHead), part("sweat", asgoreHead)}
local sweatOpacity = {0, 0}
for _, drop in ipairs(sweat) do drop.alpha = 0 end
asgoreLeftForearm = part("forearm_left", asgoreTorso)
asgoreRightForearm = part("forearm_right", asgoreTorso)
asgoreSpear = part("trident", asgoreTorso)
asgoreLeftHand = part("hand_left", asgoreSpear)
asgoreRightHand = part("hand_right", asgoreSpear)
local flameWeapon = part(nil, asgoreTorso)
local flameFront = part(nil, asgoreTorso)
local normalArms = {asgoreLeftUpperArm, asgoreRightUpperArm, asgoreLeftForearm, asgoreRightForearm,
                    asgoreSpear, asgoreLeftHand, asgoreRightHand}

-- Freeze the visible pose on the MISS frame, including the current cape and head cels.
function CreateAsgoreMissSplit(cloak)
    local visible, copies = {}, {}
    for _, source in ipairs(cloak and {cloak} or parts) do
        if source.alpha > 0 and source.spritename ~= "empty" then
            visible[#visible + 1] = {sprite = source, alpha = source.alpha}
        end
    end
    local colors = {{255, 48, 64}, {46, 125, 255}}
    local bodyTop = asgoreFeet.absy + asgoreFeet.height * (1 - asgoreFeet.ypivot)
    for side, color in ipairs(colors) do
        local direction = side == 1 and -1 or 1
        for _, entry in ipairs(visible) do
            local source = entry.sprite
            local copy = CreateSprite(source.spritename, "AsgoreMiss")
            copy.SetPivot(source.xpivot, source.ypivot)
            copy.Scale(source.xscale, source.yscale)
            copy.MoveTo(source.absx + direction * 2, source.absy)
            copy.color32 = color
            copy.alpha = entry.alpha
            local shader = copy.shader
            shader.Set("Asgore", "miss_glitch")
            shader.SetTexture("spritePixels", source.spritename)
            -- Every layer crosses the same scanline, even when the head or trident is raised.
            shader.SetFloat("rowOffset", bodyTop - (source.absy + source.height * (1 - source.ypivot)))
            shader.SetFloat("tick", side * 13)
            shader.SetFloat("strength", 0)
            copies[#copies + 1] = {sprite = copy, x = source.absx,
                                   direction = direction, seed = side * 13}
        end
    end
    for _, entry in ipairs(visible) do entry.sprite.alpha = 0 end
    Audio.PlaySound("asgore_miss_split", 0.66)
    Audio.PlaySound("toss", 0.8)

    local elapsed, lastTick = 0, 0
    local returnAt = 0.34
    local function update()
        elapsed = elapsed + Time.dt
        local outward = math.min(1, elapsed / 0.24)
        local inward = math.max(0, math.min(1, (elapsed - returnAt) / 0.34))
        local spread = (1 - (1 - outward)^2) * (1 - inward * inward * (3 - 2 * inward))
        local distance = 2 * math.floor(58 * spread + 0.5)
        if inward > 0 and distance == 0 then
            Audio.PlaySound("asgore_miss_merge", 0.62)
            return false
        end
        local strength = math.min(1, distance / 38)
        local tick = math.floor(elapsed * 18)
        for _, copy in ipairs(copies) do
            copy.sprite.x = copy.x + copy.direction * distance
            copy.sprite.shader.SetFloat("strength", strength)
            if tick ~= lastTick then copy.sprite.shader.SetFloat("tick", copy.seed + tick) end
        end
        lastTick = tick
        return true
    end
    local function remove()
        for _, copy in ipairs(copies) do copy.sprite.Remove() end
        for _, entry in ipairs(visible) do entry.sprite.alpha = entry.alpha end
    end
    return {update = update, remove = remove}
end

-- Each PNG is already 2x nearest-neighbour. CYF only positions the layers;
-- native pixels and the shoulder/hand joints stay aligned when the layer changes.
asgoreCape.MoveTo(253, 351)
asgoreFeet.MoveTo(253, 351)

local period = 3.6
local started = Time.time
local lastFrame = 0
local lastEye = 0
local endingStarted
local eyeBeforeBow = 0
local endingCel
-- Time in seconds, head cel, and head drop in native sprite pixels.
local ending = {
    {0.00, "ready",   0},
    {0.07, "lower_1", 0},
    {0.16, "lower_2", 0},
    {0.25, "lower_3", 1},
    {0.36, "bowed",   1},
    {0.80, "lower_3", 1},
    {0.90, "lifting", 1},
    {1.02, "welling", 1},
    {1.16, "tears",   1}
}

-- After the second drop he blinks, then lowers his gaze and holds it.
local tearsAndBow = {
    {0.00, "tear_left"},       {0.22, "tears"},
    {0.76, "tear_slip"},       {0.87, "tear_fall"}, {0.98, "tear_right"},
    {1.46, "tear_right_slip"}, {1.58, "tear_right_fall"},
    {1.70, "welling"},         {2.08, "tear_blink"}, {2.18, "welling"},
    {2.85, "lifting"},         {3.00, "lower_3"},    {3.18, "bowed"}
}

local function celAt(sequence, elapsed)
    local frame = 1
    while frame < #sequence and elapsed >= sequence[frame + 1][1] do
        frame = frame + 1
    end
    return sequence[frame]
end

local function endingPose(elapsed)
    local pose = celAt(ending, elapsed)
    local name = pose[2]
    local cryingAt = ending[#ending][1]
    if elapsed >= cryingAt then
        name = celAt(tearsAndBow, elapsed - cryingAt)[2]
    end
    if name ~= endingCel then
        asgoreHead.Set(folder .. "ending/" .. name)
        endingCel = name
    end
    return pose[3]
end

local memories = {
    -- Match the standing silhouettes, keeping one scale through each character's collapse.
    {x = 74, bottomPad = 1, scale = 1.90, frames = {{0, "Tori1"}, {0.76, "Tori2"}, {1.06, "Tori3"}, {1.36, "Tori4"}, {1.66, "Tori5"}}},
    {x = 553, bottomPad = 1, scale = 2.00, frames = {{0, "Papaya"}, {0.76, "Papaya2"}, {1.06, "Papaya3"}, {1.36, "Papaya4"}}},
    {x = 538, bottomPad = 1, scale = 1.35, frames = {{0, "MTT1"}, {0.76, "MTT2"}, {1.06, "MTT3"}}},
    {x = 82, bottomPad = 1, scale = 1.50, frames = {{0, "Und1"}, {0.76, "Und2"}, {1.06, "Und3"}, {1.36, "Und4"}, {1.66, "Und5"}}},
    -- Sans battle cels from Dazz and asym's sheet, The Spriters Resource asset 76017.
    {x = 94, bottomPad = 2, scale = 0.90, frames = {{0, "SansReady"}, {0.55, "SansHit"}, {0.66, "SansWounded"},
                                {1.02, "SansClutch"}, {1.54, "SansSpent"}}}
}
local memorySprite, kneelingSprite
-- Cues in the 16.692 s intro, which starts with the fall. The final 3.37 s cover the last line and the tears.
local fallDuration, firstMemoryAt, montageDuration = 0.42, 0.70, 11.60
local memoryDuration = montageDuration / #memories
-- Each memory's fade, collapse and dissolve are timed for a 4.32 s slot and scaled to fit.
local memoryTimeline = 4.32
local riseAt = firstMemoryAt + montageDuration + 0.24
local riseDuration = 0.78

-- The floor is eight pixels above the bottom of the standing pose's canvas.
local function memoryFloorY()
    return asgoreFeet.absy - asgoreFeet.height / 2 + 8
end

local function removeMemory()
    if memorySprite then
        memorySprite.Remove()
        memorySprite = nil
    end
end

local function updateMemory(elapsed)
    local index = math.floor(elapsed / memoryDuration)
    local memory = memories[index + 1]
    if not memory then
        removeMemory()
        return
    end
    local age = (elapsed - index * memoryDuration) * memoryTimeline / memoryDuration
    -- Stretch each character's original sequence between the standing pose and the final dissolve.
    local lastCue = memory.frames[#memory.frames][1]
    local firstHit = memory.frames[2][1]
    local cue = firstHit + (lastCue - firstHit) * (age - 1.05) / 1.65
    local name = folder .. "monsters/" .. celAt(memory.frames, cue)[2]
    if not memorySprite or memorySprite.spritename ~= name then
        if memorySprite then
            memorySprite.Set(name)
        else
            memorySprite = CreateSprite(name, "BelowArena")
            memorySprite.MoveAbove(kneelingSprite)
            memorySprite.SetPivot(0.5, 0)
            memorySprite.shader.Set("Asgore", "memory")
        end
        memorySprite.shader.SetTexture("spritePixels", name)
        memorySprite.Scale(memory.scale, memory.scale)
        local y = memoryFloorY() - memory.bottomPad * memory.scale
        memorySprite.MoveTo(memory.x, math.floor(y + 0.5))
    end
    local fadeIn = math.min(1, age / 0.70)
    local dissolve = math.min(1, math.max(0, (age - 2.8) / (memoryTimeline - 2.8)))
    memorySprite.alpha = 0.60 * fadeIn * fadeIn * (3 - 2 * fadeIn) * (1 - dissolve)
    memorySprite.shader.SetFloat("dissolve", dissolve * dissolve)
end

local function kneelingPose(depth, standingFold)
    -- On the shared canvas the shins end 108 px below centre, the hem of the cape at 116 px.
    -- Fold both toward the floor while the armoured torso and weapon keep their proportions.
    standingFold = standingFold or 0
    local legFold, capeFold = 0.68 * depth + standingFold, 0.30 * depth
    asgoreLegs.yscale = 1 - legFold
    asgoreLegs.y = -math.floor(108 * legFold + 0.5)
    asgoreCape.yscale = 1 - capeFold
    asgoreCape.absy = asgoreFeet.absy - math.floor(116 * capeFold + 0.5)
    asgoreDress.yscale = 1 - 0.36 * depth
    -- Switch drawings when their horns are level. Both poses meet the same floor line.
    if depth >= 0.72 and not kneelingSprite then
        HideAsgore()
        kneelingSprite = CreateSprite(folder .. "ending/kneeling", "BelowArena")
        kneelingSprite.SetPivot(0.5, 0)
        kneelingSprite.MoveTo(asgoreFeet.absx + 66, memoryFloorY() - 2)
    elseif depth < 0.72 and kneelingSprite then
        kneelingSprite.Remove()
        kneelingSprite = nil
        ShowAsgore()
    end
    -- The dress is parented to the shins and carries the whole upper body.
    return -math.floor(46 * depth + 66 * standingFold + 0.5) - asgoreLegs.y
end

function FinishAsgoreMemories()
    removeMemory()
    kneelingPose(0)
end

local capeFrames = {"cape"}
for i = 1, 23 do
    capeFrames[i + 1] = string.format("cape_%02d", i)
end

-- Frame numbers are on a 60 Hz timeline.
local flameCels = {
    {0, "release"}, {7, "turn"}, {13, "lift"}, {19, "rise"}, {25, "reach"},
    {31, "burn_0"}, {36, "burn_1"}, {41, "burn_2"}, {46, "burn_3"},
    {51, "burn_4"}, {56, "burn_5"}, {61, "burn_0"}, {66, "burn_1"},
    {71, "burn_2"}, {76, "burn_3"}, {81, "burn_4"}, {86, "burn_5"},
    {91, "wane"}, {96, "lower"}, {101, "settle"}, {106, "lower_mid"},
    {111, "turn"}, {116, "release"}
}
local flameElapsed, flameCel, plantCel = 0, 0, -1
local trailGesture, gestureTime, windupTime
local function setFlamePose(frame)
    local i = math.max(1, flameCel)
    if frame < flameCels[i][1] then i = 1 end
    while flameCels[i + 1] and frame >= flameCels[i + 1][1] do i = i + 1 end
    if i ~= flameCel then
        flameFront.Set(folder .. "flame_hand/" .. flameCels[i][2])
        flameCel = i
    end
    local plant = math.min(10, math.floor(math.min(frame, 120 - frame) / 3))
    if plant ~= plantCel then
        flameWeapon.Set(folder .. "flame_hand/plant_" .. plant)
        -- The weapon cels extend above the body canvas. Anchor at the original body centre.
        flameWeapon.SetPivot(0.5, asgoreFeet.height / (2 * flameWeapon.height))
        plantCel = plant
    end
    -- Keep the butt and gripping hand on the floor coordinate while the chest breathes.
    flameWeapon.absy = asgoreFeet.absy
end

local function stopFlameGesture()
    trailGesture = nil
    if flameCel == 0 then return end
    flameWeapon.Set("empty")
    flameFront.Set("empty")
    for _, sprite in ipairs(normalArms) do sprite.alpha = asgoreFeet.alpha end
    flameElapsed, flameCel, plantCel = 0, 0, -1
end

-- The planted weapon and the gripping right hand are one authored cel.
-- Its canvas is registered at the feet; the left arm follows the chest.
local shadowPlantCel, shadowLeftCel
-- Registration on row 236 of the plant cels: shaft X, shaft slope, tip row
-- and bottom of the gold collar. Only bare shaft above the hand may be tucked.
local plantProfile = {
    {187.5, 1.65, 156, 223}, {206.5, 1.57, 144, 213}, {224.5, 1.36, 130, 205},
    {243.5, 1.14, 112, 193}, {266.5, 0.86, 90, 177}, {292.5, 0.64, 62, 157},
    {317.5, 0.43, 40, 143}, {339.5, 0.29, 26, 133}, {357.5, 0.14, 20, 129},
    {369.5, 0, 20, 131}, {369.5, 0, 34, 145}
}
local lowerMask, upperMask, lowerWeapon, upperWeapon
local function weaponSection(y, height)
    local mask = CreateSprite("px", "BelowArena")
    mask.SetParent(asgoreFeet)
    mask.SetAnchor(0.5, 0.5)
    mask.MoveTo(0, y)
    mask.Scale(480, height)
    mask.alpha = 0
    mask.Mask("box")
    local weapon = CreateSprite("empty", "BelowArena")
    weapon.SetParent(mask)
    weapon.SetAnchor(0.5, 0.5)
    weapon.SetPivot(0.5, 124 / 392)
    return mask, weapon
end
local function shadowCel(sprite, name)
    sprite.Set(folder .. "flame_hand/" .. name)
end

function SetAsgorePlantedTrident(plant, light)
    if not plant then
        if lowerMask then
            shadowPlantCel, shadowLeftCel = nil, nil
            lowerMask.Remove()
            upperMask.Remove()
            lowerMask, upperMask, lowerWeapon, upperWeapon = nil, nil, nil, nil
            flameFront.Set("empty")
            for _, sprite in ipairs(normalArms) do sprite.alpha = asgoreFeet.alpha end
        end
        return
    end
    if not lowerMask then
        stopFlameGesture()
        for _, sprite in ipairs(normalArms) do sprite.alpha = 0 end
        lowerMask, lowerWeapon = weaponSection(-48, 160)
        upperMask, upperWeapon = weaponSection(160, 256)

    end
    local weaponCel = math.floor(plant * 10 + 0.5)
    if weaponCel ~= shadowPlantCel then
        local name = "plant_" .. weaponCel
        shadowCel(lowerWeapon, name)
        shadowCel(upperWeapon, name)
        lowerWeapon.MoveTo(0, 48)
        shadowPlantCel = weaponCel
    end
    local shaft = plantProfile[weaponCel + 1]
    local available = math.max(1, 480 + Misc.cameraY - 8 - (asgoreFeet.absy + 32))
    local trim = math.min(math.max(0, 236 - shaft[3] - available), 236 - shaft[4] - 4)
    local scale = math.min(1, available / (236 - shaft[3] - trim))
    local x = shaft[1] - 201
    upperWeapon.Scale(scale, scale)
    upperWeapon.MoveTo(x - scale * (x - trim * shaft[2]), 32 - scale * (32 + trim) - 160)

    local lift = light
    local armCel = "release"
    if lift >= 0.98 then armCel = "burn_" .. math.floor(Time.time * 10) % 6
    elseif lift >= 0.80 then armCel = "reach"
    elseif lift >= 0.60 then armCel = "rise"
    elseif lift >= 0.40 then armCel = "lift"
    elseif lift >= 0.16 then armCel = "turn" end
    if armCel ~= shadowLeftCel then
        shadowCel(flameFront, armCel)
        shadowLeftCel = armCel
    end

end

function SetAsgoreShadowHand(tilt, plant, light)
    SetAsgorePlantedTrident(tilt and plant, light)
end

function SetAsgoreTrailGesture(stage, duration)
    if stage == "clear" then
        if trailGesture then stopFlameGesture() end
        return
    end
    if stage == "record" then
        for _, sprite in ipairs(normalArms) do sprite.alpha = 0 end
        setFlamePose(0)
    elseif stage == "windup" then
        windupTime = duration
    elseif stage == "strike" then
        setFlamePose(31)
    end
    trailGesture, gestureTime = stage, 0
end

function StartAsgoreFlameGesture()
    if flameCel ~= 0 or endingStarted or asgoreFeet.alpha == 0 then return false end
    for _, sprite in ipairs(normalArms) do sprite.alpha = 0 end
    setFlamePose(0)
    return true
end

local function updateFlameGesture()
    if flameCel == 0 then return end
    if trailGesture then
        gestureTime = gestureTime + Time.dt
        if trailGesture == "record" then
            setFlamePose(math.min(21, gestureTime * 45))
        elseif trailGesture == "windup" then
            local t = math.min(1, gestureTime / windupTime)
            -- Draw back slowly, then drive the butt of the trident down.
            setFlamePose(t < 0.75 and 21 - 16 * t / 0.75 or 5 + 26 * (t - 0.75) / 0.25)
        elseif gestureTime < 0.35 then
            setFlamePose(31 + gestureTime * 60)
        elseif gestureTime < 0.90 then
            setFlamePose(90 + (gestureTime - 0.35) * 54)
        else
            stopFlameGesture()
        end
        return
    end
    flameElapsed = flameElapsed + Time.dt
    local frame = flameElapsed * 60
    if frame >= 120 then stopFlameGesture(); return end
    setFlamePose(frame)
end

function HideAsgore()
    stopFlameGesture()
    for _, sprite in ipairs(parts) do
        sprite.alpha = 0
    end
end

function ShowAsgore()
    for _, sprite in ipairs(parts) do
        sprite.alpha = 1
    end
    if endingStarted or not eyeLit then eye.alpha = 0 end
    for i, drop in ipairs(sweat) do drop.alpha = sweatOpacity[i] end
    if flameCel ~= 0 then
        for _, sprite in ipairs(normalArms) do sprite.alpha = 0 end
    end
end

-- Pose the existing full-size weapon about the point between the two palms.
-- Hands are its children; the forearms follow half of each palm's travel.
local tiredMotion
local freeHandCel
function SetAsgoreFreeHand(cel)
    if cel == freeHandCel then return end
    local shader = flameFront.shader
    if cel and not freeHandCel then shader.Set("Asgore", "white_flame") end
    freeHandCel = cel
    for _, arm in ipairs({asgoreLeftUpperArm, asgoreLeftForearm, asgoreLeftHand}) do
        arm.alpha = cel and 0 or asgoreFeet.alpha
    end
    local image = cel and folder .. "flame_hand/" .. cel or "empty"
    flameFront.Set(image)
    if cel then shader.SetTexture("spritePixels", image) else shader.Revert() end
end

function SetAsgoreTiredMotion(angle, reach, lift, opacity)
    if angle then
        tiredMotion = {angle = angle, reach = reach, lift = lift, opacity = opacity}
    elseif tiredMotion then
        tiredMotion = nil
        asgoreSpear.rotation = 0
        asgoreSpear.MoveTo(0, 0)
        asgoreSpear.alpha = asgoreFeet.alpha
        asgoreLeftForearm.MoveTo(0, 0)
        asgoreRightForearm.MoveTo(0, 0)
    end
end

local guardStarted, guardImpact
-- The shaft slopes down to the right by 31.36 degrees in the resting sprite.
local levelShaftAngle = 31.36
local guardSlash = {"UI/Battle/spr_slice_o_0", "UI/Battle/spr_slice_o_1", "UI/Battle/spr_slice_o_2"}
local guardGlint

function StartAsgoreGuard()
    guardStarted, guardImpact = Time.time, nil
    -- The third slash cel ends ten pixels below its centre. Stop its tip
    -- against the upper edge of the level shaft, between the two gauntlets.
    local enemy = enemies[1]
    local body = enemy.monstersprite
    local centreX = body.absx + (0.5 - body.xpivot) * body.width * body.xscale
    local centreY = body.absy + (0.5 - body.ypivot) * body.height * body.yscale
    enemy.Call("SetSliceAnimOffset", {asgoreTorso.absx + 29 - centreX,
                                      asgoreTorso.absy + 24 - centreY})
    Player.SetAttackAnim(guardSlash, 0.075)
end

function AsgoreGuardImpact()
    guardImpact = Time.time
    Audio.PlaySound("hammerhit", 0.6)
    guardGlint = {CreateSprite("px", "Top"), CreateSprite("px", "Top")}
    for i, ray in ipairs(guardGlint) do
        ray.MoveTo(asgoreSpear.absx, asgoreSpear.absy + 24)
        ray.rotation = 18 + (i - 1) * 90
        ray.Scale(i == 1 and 14 or 10, 2)
    end
end

function IsAsgoreGuarding()
    return guardStarted ~= nil
end

local function updateGuard()
    if not guardStarted then return end
    local recoil = guardImpact and Time.time - guardImpact
    local state = GetCurrentState()
    local attacking = state == "ATTACKING" or state == "ASGORECOUNTER"
    if guardGlint then
        local glow = attacking and math.max(0, 1 - recoil / 0.1) or 0
        for _, ray in ipairs(guardGlint) do
            if glow == 0 then ray.Remove() else ray.alpha = glow end
        end
        if glow == 0 then guardGlint = nil end
    end
    if not attacking or (recoil and recoil >= 0.5) then
        guardStarted, guardImpact = nil, nil
        Player.ResetAttackAnim()
        enemies[1].Call("SetSliceAnimOffset", {0, 0})
        SetAsgoreTiredMotion(nil)
        for _, upper in ipairs({asgoreLeftUpperArm, asgoreRightUpperArm}) do
            upper.rotation = 0
            upper.MoveTo(0, asgoreTorso.y)
        end
        asgoreLeftForearm.rotation, asgoreRightForearm.rotation = 0, 0
        return
    end
    local t = math.min(1, (Time.time - guardStarted) / 0.14)
    if recoil then t = 1 - math.max(0, (recoil - 0.14) / 0.36) end
    local brace = t * t * (3 - 2 * t)
    local knock = recoil and 3 * math.max(0, 1 - recoil / 0.14) or 0
    SetAsgoreTiredMotion(levelShaftAngle * brace, 21 * brace, 8 * brace - knock, 1)
end

-- Joint coordinates are measured from the centre of the shared body canvas, Y up.
local function placeLimb(sprite, fromX, fromY, toX, toY, angle)
    local c, s = math.cos(angle), math.sin(angle)
    sprite.rotation = math.deg(angle)
    sprite.MoveTo(toX - fromX * c + fromY * s, toY - fromX * s - fromY * c)
end

local function braceArm(upper, forearm, sx, sy, ex, ey, wx, wy, targetX, targetY)
    local dx, dy = targetX - sx, targetY - sy
    local distance = math.sqrt(dx * dx + dy * dy)
    local upperSq = (ex - sx)^2 + (ey - sy)^2
    local forearmSq = (wx - ex)^2 + (wy - ey)^2
    -- Intersect the two fixed-length limbs, keeping the elbow bent to its resting side.
    local along = (upperSq - forearmSq + distance^2) / (2 * distance)
    local bend = math.sqrt(math.max(0, upperSq - along^2))
    local elbowX = sx + (dx * along - dy * bend) / distance
    local elbowY = sy + (dy * along + dx * bend) / distance
    local shoulderTurn = math.atan(elbowY - sy, elbowX - sx) - math.atan(ey - sy, ex - sx)
    local elbowTurn = math.atan(targetY - elbowY, targetX - elbowX) - math.atan(wy - ey, wx - ex)
    placeLimb(upper, sx, sy, sx, sy + asgoreTorso.y, shoulderTurn)
    placeLimb(forearm, ex, ey, elbowX, elbowY, elbowTurn)
end

local function poseWeapon(grip)
    local pose = tiredMotion
    local angle = math.rad(pose.angle)
    local c, s = math.cos(angle), math.sin(angle)
    local x = pose.reach + 40 * (1 - c)
    local y = 2 * grip + pose.lift - 40 * s
    asgoreSpear.rotation = pose.angle
    asgoreSpear.MoveTo(x, y)
    asgoreSpear.alpha = pose.opacity
    if guardStarted then
        -- Both hands are children of the shaft. Fit each arm to its moving wrist.
        braceArm(asgoreLeftUpperArm, asgoreLeftForearm, 8, 28, -11, 13, -31, 31,
                 x - 31*c - 31*s, y - 31*s + 31*c)
        braceArm(asgoreRightUpperArm, asgoreRightForearm, 123, 28, 131, -13, 115, -35,
                 x + 115*c + 35*s, y + 115*s - 35*c)
        return
    end
    -- Hand centres on the 402 x 248 authored canvas, relative to its centre.
    asgoreLeftForearm.MoveTo((x - 30 * (c - 1) - 43 * s) / 2, (y - 30 * s + 43 * (c - 1)) / 2)
    asgoreRightForearm.MoveTo((x + 110 * (c - 1) + 42 * s) / 2, (y + 110 * s - 42 * (c - 1)) / 2)
end

local standingFold = 0
local function fatiguePose(hits, phase)
    -- The boots stay planted. Shorten the shins about the ankle line and
    -- lower the belt by the distance the tops of the shins actually travel.
    if hits < 40 then
        local strain = math.max(0, (hits - 4) / 35)
        local sag = (1 - math.cos(2 * math.pi * phase)) / 2
        standingFold = strain * (0.12 + 0.12 * sag * sag)
    else
        -- Brace for the last speech, before the scripted fall and rise.
        -- Standalone finale practice already enters in this standing pose.
        standingFold = math.max(0, standingFold - 0.6 * Time.dt)
    end
    asgoreLegs.yscale = 1 - standingFold
    asgoreLegs.y = -math.floor(108 * standingFold + 0.5)
    return -2 * math.floor(33 * standingFold + 0.5) - asgoreLegs.y
end

local function updateSweat(hits, elapsed)
    local interval = 3.8 - 1.4 * math.min(1, hits / 39)
    for i, drop in ipairs(sweat) do
        local age = (elapsed / interval + (i - 1) * 0.5) % 1
        local visible = hits >= (i == 1 and 7 or 24)
        -- Condense at the temple, then run down the outside of the beard.
        local slide = math.max(0, (age - 0.24) / 0.66)
        drop.MoveTo(i == 1 and 93 or 43, 61 - 2 * math.floor(9 * slide * slide))
        sweatOpacity[i] = visible and math.max(0, math.min(1, age / 0.12, (0.94 - age) / 0.12)) or 0
        drop.alpha = sweatOpacity[i] * asgoreFeet.alpha
    end
end

function UpdateAsgore(exhausted, finalScene, introTime, landedHits, storyHit)
    local hits = landedHits or 0
    if exhausted and not endingStarted then
        stopFlameGesture()
        endingStarted = Time.time
        -- In the shortest fight the tenth strike also starts the bow. Keep
        -- the eye visible briefly while this cel still has an open eye.
        eyeBeforeBow = hits == 10 and 0.5 or 0
        eye.alpha = 0
    end
    local bodyTime = Time.time - started
    local phase = (bodyTime % period) / period
    local angle = phase * 2 * math.pi
    local headDrop, dressOffset, stoodUp = 0, 0, false
    if endingStarted then
        local elapsed = Time.time - endingStarted
        local poseTime = math.min(math.max(0, elapsed - eyeBeforeBow), 0.36)
        if finalScene == "memories" then
            local t = introTime
            local fall = math.min(1, t / fallDuration)
            local rise = math.max(0, math.min(1, (t - riseAt) / riseDuration))
            local easedRise = rise * rise * (3 - 2 * rise)
            dressOffset = kneelingPose(fall * fall * (1 - easedRise), standingFold * (1 - fall * fall))
            updateMemory(t - firstMemoryAt)
            poseTime = 0.36 + 0.80 * easedRise
            stoodUp = rise == 1
        elseif finalScene == "tears" then
            poseTime = ending[#ending][1] + math.max(0, introTime - riseAt - riseDuration)
        elseif finalScene == "bowed" then
            poseTime = 0.36
        end
        headDrop = endingPose(poseTime)
        -- Hold the armour at its entry position through the nod, then resume breathing from there.
        bodyTime = endingStarted - started + math.max(0, elapsed - ending[#ending][1])
    end
    local breath = 1 - math.cos((bodyTime % period) / period * 2 * math.pi)
    local rise = math.floor(breath + 0.5)
    local waist = math.floor(breath * 0.5 + 0.5)
    local chest = rise - waist + math.floor(3 * (tiredInhale or 0) + 0.5)
    local grip = math.floor(math.sin(angle) * 0.75 + 0.5)

    local fatigue = storyHit or hits
    if not finalScene then
        dressOffset = fatiguePose(fatigue, phase)
    elseif finalScene ~= "memories" then
        asgoreLegs.y, asgoreLegs.yscale = 0, 1
    end
    updateSweat(finalScene and 0 or fatigue, Time.time - started)
    asgoreDress.y = 2 * waist + dressOffset
    asgoreTorso.y = 2 * chest
    asgoreLeftUpperArm.y = 2 * chest
    asgoreRightUpperArm.y = 2 * chest
    asgoreHead.y = -2 * (math.floor(breath * 0.35 + 0.5) + headDrop)
    updateGuard()
    asgoreSpear.y = 2 * grip
    asgoreLeftForearm.y = 2 * grip
    asgoreRightForearm.y = 2 * grip
    if tiredMotion then poseWeapon(grip) end
    updateFlameGesture()
    SetGlobal("speary", 68 + grip)

    eyeLit = hits >= 10
    local eyeVisible = not endingStarted or (eyeBeforeBow > 0 and Time.time - endingStarted < eyeBeforeBow)
    eye.alpha = eyeLit and eyeVisible and asgoreFeet.alpha or 0
    local glow = math.min(3, 1 + math.floor(breath * 2))
    if eyeVisible and glow ~= lastEye then
        eye.Set(folder .. "eye_" .. glow)
        lastEye = glow
    end

    local frame = math.floor(phase * 48) % 24
    if frame ~= lastFrame then
        asgoreCape.Set(folder .. capeFrames[frame + 1])
        lastFrame = frame
    end
    return stoodUp
end
