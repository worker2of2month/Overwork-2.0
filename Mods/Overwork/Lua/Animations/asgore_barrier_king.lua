-- Asgore at the barrier, drawn with the full phase-two animation set at 2x.
-- Phase 3.0 uses the phase-two cels. Phase 3.5 swaps to the burning cels in
-- asgore_phase3/ascended, which share every name and the floor line but carry
-- eight extra pixels of flame on the left, right and top.
local breathCelTime = 0.075
-- The ferrule leaves the stone, lands on cel 24 and the stance settles by cel 48.
local raised, contact, braced, rest = 16, 24, 32, 48
local guardLift = {"lift", "raise1", "turn", "raise2", "reach", "catch", "close"}
local guardSlash = {"UI/Battle/spr_slice_o_0", "UI/Battle/spr_slice_o_1", "UI/Battle/spr_slice_o_2"}
local looks = {
    normal = {root = "asgore_phase2/", pad = 0},
    ascended = {root = "asgore_phase3/ascended/", pad = 8}
}

local function between(first, last, t)
    return first + (last - first) * math.min(1, math.max(0, t))
end
local function pixel(v) return 2 * math.floor(v * 0.5 + 0.5) end

-- x, y: floor-line position of a phase-two cel's bottom-left corner.
return function(x, y, look)
    local king = {x = x, y = y}
    local body = CreateSprite("asgore_phase2/idle/king0", "BelowArena")
    body.SetPivot(0, 0)
    body.Scale(2, 2)
    local root, pad
    local preparations, swing, idleStarted = {}, nil, nil
    local guardAt, impactAt
    local release, releaseAt
    local glint = {}
    for i = 1, 2 do
        local ray = CreateSprite("px", "Top")
        ray.color32 = i == 1 and {255, 255, 255} or {255, 225, 147}
        ray.alpha = 0
        glint[i] = ray
    end
    king.sprite = body

    function king.setLook(name)
        local style = looks[name]
        king.look, root, pad = name, style.root, style.pad
        body.MoveTo(x - 2 * pad, y)
    end
    king.setLook(look or "normal")

    -- World position of the breastplate medallion, where the SOULs sit.
    function king.chest() return x + 180, y + 120 end
    -- The exposed shaft between the gauntlets in guard and brace.
    function king.block() return x + 176, y + 136 end

    local function idleCel(now)
        idleStarted = idleStarted or now
        local frame = math.floor((now - idleStarted) / breathCelTime)
        -- Lower the hand onto the planted shaft before joining the exhale at cel 27.
        if frame < 4 then return "idle/kingSettle" .. frame end
        return "idle/king" .. ((27 + frame - 4) % 48)
    end
    local function stampCel(frame, again)
        return "groundstrike/" .. (again and "again" or "stamp") .. math.floor(frame + 0.5)
    end
    local function settleFrame(now)
        local age = now - swing.at
        if age < 0.17 then return between(contact, braced, age / 0.17) end
        return between(braced, rest, (age - 0.17) / 0.42)
    end
    local function beginWindup(p, now)
        p.at = now
        p.duration = math.max(0.001, p.due - now)
        p.bridge = 0
        if p.kind == "fire" then return end
        if swing and swing.kind ~= "fire" then
            p.from = settleFrame(now)
            p.bridge = math.min((rest - p.from) * 0.022, p.duration * 0.36)
        elseif body.spritename:match("idle/king%d+$") then
            p.idle = tonumber(body.spritename:match("idle/king(%d+)$"))
            p.steps = (27 - p.idle + 24) % 48 - 24
            p.bridge = math.min(math.abs(p.steps) * 0.017, 0.19, p.duration * 0.24)
        end
    end

    -- kind "fire" raises a burning fist; anything else lifts the trident.
    function king.windup(seconds, style, kind)
        local now = Time.time
        local due = now + seconds
        for _, p in ipairs(preparations) do
            if p.style == style and math.abs(p.due - due) < 0.001 then return p end
        end
        local p = {style = style, due = due, kind = kind or "trident", queued = now}
        preparations[#preparations + 1] = p
        return p
    end
    -- Called in the frame a windup was queued: the cue that followed names its element.
    function king.markFire()
        local p = preparations[#preparations]
        if p and p.queued == Time.time and not p.at then p.kind = "fire" end
    end
    function king.release(style)
        local now = Time.time
        local kind = "trident"
        for i, p in ipairs(preparations) do
            if p.style == style and p.due <= now + Time.dt + 0.001 then
                kind = p.kind
                table.remove(preparations, i)
                break
            end
        end
        swing = {at = now, kind = kind}
        if kind == "fire" then release, releaseAt = "open", now end
    end

    function king.guard()
        guardAt, impactAt = Time.time, nil
        local enemy = enemies[1]
        local anchor = enemy.monstersprite
        local cx = anchor.absx + (0.5 - anchor.xpivot) * anchor.width * anchor.xscale
        local cy = anchor.absy + (0.5 - anchor.ypivot) * anchor.height * anchor.yscale
        local bx, by = king.block()
        enemy.Call("SetSliceAnimOffset", {bx - cx, by + 10 - cy})
        Player.SetAttackAnim(guardSlash, 0.075)
        Audio.PlaySound("toss", 0.32)
    end
    function king.impact()
        if not guardAt or impactAt then return end
        impactAt = Time.time
        Audio.PlaySound("hammerhit", 0.62)
    end
    function king.isGuarding() return guardAt ~= nil end
    local function endGuard()
        if guardAt then
            Player.ResetAttackAnim()
            enemies[1].Call("SetSliceAnimOffset", {0, 0})
        end
        guardAt, impactAt = nil, nil
        for _, ray in ipairs(glint) do ray.alpha = 0 end
    end

    function king.reset()
        endGuard()
        preparations, swing, release = {}, nil, nil
    end

    local function guardPose(now)
        if not guardAt then return end
        if not impactAt then
            local t = now - guardAt
            if t < 0.15 then return guardLift[1 + math.floor(t / 0.15 * #guardLift)] end
            return "brace"
        end
        local t = now - impactAt
        local size = math.max(0, 1 - t / 0.10)
        local bx, by = king.block()
        for i, ray in ipairs(glint) do
            local length = math.max(2, pixel((i == 1 and 18 or 12) * size))
            ray.Scale(i == 1 and length or 2, i == 1 and 2 or length)
            ray.MoveTo(bx, by)
            ray.alpha = size > 0 and 1 or 0
        end
        if t < 0.08 then return "recoil" end
        if t < 0.16 then return "recover" end
        if t < 0.24 then return "brace" end
        if t < 0.48 then return guardLift[#guardLift - math.floor((t - 0.24) / 0.24 * #guardLift)] end
        endGuard()
    end

    local function guardCel(now)
        local pose = guardPose(now)
        return pose and "guard/" .. pose
    end

    local function releaseCel(now)
        if not release then return end
        local t = (now - releaseAt) / 0.42
        if t < 0.08 then return "casting/unfold" end
        if t < 0.45 then return "casting/open" end
        if t < 1 then return "casting/lower" .. math.min(3, math.floor((t - 0.45) * 4 / 0.55)) end
        release = nil
        idleStarted = now - 4 * breathCelTime
    end

    local function strikeCel(now)
        local p = preparations[1]
        if p and not p.at and (not swing or now - swing.at >= 0.15) then beginWindup(p, now) end
        if swing and swing.kind ~= "fire" then
            local frame = settleFrame(now)
            if frame < rest then return stampCel(frame) end
            swing = nil
            idleStarted = now - 4 * breathCelTime
        elseif swing and not release then
            swing = nil
        end
        if not p or not p.at then return end
        local age = now - p.at
        if p.kind == "fire" then
            -- The fist rises during the first 40 % of the warning, then burns until release.
            local lift = math.min(p.duration * 0.4, 0.3)
            if age < lift then return "casting/lift" .. math.min(4, math.floor(age / lift * 5)) end
            return "casting/burn" .. (math.floor((age - lift) * 12) % 6)
        end
        if age < p.bridge then
            local t = age / p.bridge
            if p.idle then return "idle/king" .. (math.floor(p.idle + p.steps * t + 0.5) % 48) end
            return stampCel(between(p.from, rest, t))
        end
        local duration = math.max(0.001, p.duration - p.bridge)
        local drop = math.min(0.15, duration * 0.40)
        local elapsed = age - p.bridge
        if elapsed < duration - drop then return stampCel(between(0, raised, elapsed / (duration - drop))) end
        return stampCel(math.min(contact - 1, between(raised, contact, (elapsed - duration + drop) / drop)))
    end

    -- pose: optional fixed cel such as "guard/recoil" for cutscenes.
    function king.update(now, pose)
        local cel = pose or guardCel(now) or releaseCel(now) or strikeCel(now)
        if cel then
            if not cel:match("^idle/") then idleStarted = nil end
        else
            cel = idleCel(now)
        end
        local name = root .. cel
        if body.spritename ~= name then body.Set(name) end
        return cel
    end

    function king.remove()
        endGuard()
        body.Remove()
        for _, ray in ipairs(glint) do ray.Remove() end
    end
    return king
end
