-- Phase 2.5 duet: scythes. Registered in Libraries/PhaseTwoDuets.lua.
-- The blue SOUL's platformer, the whole duet long. The box drops to the blue
-- strip, Flowey's roots line its floor and his vines drift past in two lanes,
-- one each way. Flowey drags the vine under the heart down into his roots (a
-- warning sign hangs over it as it sinks): jump off it. The king's trident
-- strikes the column the heart last took off from (his aim hovers over the
-- heart, a gold line marks the column once it locks). Halfway the king
-- casts: the ceiling glows and grows roots, a wide hanging vine fades in over
-- the heart, and gravity turns. On the ceiling, where the vines hang and hold
-- the heart on their undersides, the same again, closer together. After an
-- empty breath the climax: Flowey drags the vine under the heart up into the
-- roots as the king arms the trident, then the vine it lands on, then the
-- next. The ceiling platforms are taught here for the medley.
--
-- Wave seconds from the duet's start (real = wave / 0.85), Normal:
--   0.0  the heart drops onto a wide vine; vines fill both lanes; the roots warn
--   1.3  the roots line the floor
--   2.1, 4.4, 6.6  Flowey sinks the vine under the heart
--   3.0, 5.3, 7.4  the trident strikes where the heart takes off
--   9.0  the king casts: the ceiling glows, its roots warn, the catch vine
--        fades in over the heart and keeps pace with it
--   10.0 gravity turns; the heart lands on a hanging vine
--   10.9, 12.7  sinks; 11.4, 13.3 strikes (all over by 14.8)
--   14.8 empty breath
--   15.45 climax: a sink and a strike at once, again 1.2 later, and a last sink
--   18.85 the end
-- Hard: faster, narrower vines on a tighter beat, a shorter warning after the
-- takeoff, quicker sinks, and a sink and a strike more on each floor.
-- Easy: slower vines, fewer beats.

-- Per difficulty: vine drift (px per wave second), the beat between vines in
-- a lane, their widths, the trident's warning after a takeoff, the speed of
-- a sinking vine, the beats of the floor, the ceiling and the climax
-- ({time, "sink"} or {time, "strike", wait}: a strike waits at most `wait`
-- for a takeoff, then falls where the heart stands, and waits for the one
-- before it to end), the cast, the climax and the strip's length.
local profiles = {
    {drift = 44, beat = 1.85, widths = {54, 54}, lead = 0.66, sink = 9,
     floor = {{2.4, "sink"}, {3.3, "strike", 1.2}, {5.4, "sink"}, {6.3, "strike", 1.0}},
     ceiling = {{11.2, "sink"}, {12.0, "strike", 1.2}},
     climax = {{0, "sink"}, {0, "strike", 1.3}, {1.6, "sink"}},
     cast = 9.0, climaxAt = 15.45, length = 18.65},
    {drift = 54, beat = 1.60, widths = {54, 36}, lead = 0.56, sink = 12,
     floor = {{2.1, "sink"}, {3.0, "strike", 1.0}, {4.4, "sink"}, {5.3, "strike", 0.9},
              {6.6, "sink"}, {7.4, "strike", 0.7}},
     ceiling = {{10.9, "sink"}, {11.4, "strike", 1.0}, {12.7, "sink"}, {13.3, "strike", 0.7}},
     climax = {{0, "sink"}, {0, "strike", 1.0}, {1.2, "sink"}, {1.2, "strike", 0.8}, {2.4, "sink"}},
     cast = 9.0, climaxAt = 15.45, length = 18.85},
    {drift = 66, beat = 1.32, widths = {36, 36}, lead = 0.46, sink = 15,
     floor = {{1.9, "sink"}, {2.6, "strike", 0.8}, {3.6, "sink"}, {4.2, "strike", 0.6},
              {5.3, "sink"}, {5.9, "strike", 0.6}, {7.0, "sink"}, {7.5, "strike", 0.4}},
     ceiling = {{10.6, "sink"}, {11.0, "strike", 0.8}, {12.0, "sink"}, {12.4, "strike", 0.6},
                {13.4, "sink"}, {13.6, "strike", 0.4}},
     climax = {{0, "sink"}, {0, "strike", 0.8}, {1.1, "sink"}, {1.1, "strike", 0.6}, {2.1, "sink"},
               {2.1, "strike", 0.5}},
     cast = 9.0, climaxAt = 15.45, length = 18.85}
}

local function platformer(a, side)
    local o = profiles[a.difficulty] or profiles[3]
    local W = 480
    local flipAt = o.cast + 1.0
    return function(P)
        local s = P.state
        local function carrier()
            local id = s.heart.on
            if type(id) ~= "number" then return end
            for _, p in ipairs(s.platforms) do
                if p.id == id then return p end
            end
        end
        -- A lane is a conveyor of vines, one every beat; it fills the strip at
        -- once (fading in) and feeds new vines at its upstream end until stop.
        local function lane(y, dir, hang, from, stop, widths, fade, clearAt)
            local spacing = o.drift * o.beat
            local entry = -dir * (W / 2 + 60)
            local k = 0
            local function make(x, born)
                k = k + 1
                return P.platform{x = x, y = y, w = widths[(k - 1) % #widths + 1], speed = dir * o.drift,
                                  hang = hang, fade = born and fade or nil}
            end
            P.at(from, function()
                for x = entry + dir * spacing, -entry, dir * spacing do
                    if not clearAt or math.abs(x - clearAt) > 80 then make(x, true) end
                end
                local t = from + spacing / o.drift
                while t < stop do
                    P.at(t, function() make(entry, false) end)
                    t = t + o.beat
                end
            end)
        end
        -- Flowey drags the vine under the heart towards the roots of the
        -- present floor, a warning sign over it; the heart has a second or so
        -- to jump off.
        local function sink(tries)
            local p = carrier()
            if not p then
                -- A heart in the air: drag the vine it lands on, if it lands soon.
                tries = tries or 6
                if tries > 0 then P.at(s.clock + 0.1, function() sink(tries - 1) end) end
                return
            end
            local away = s.gravity == "up" and -1 or 1
            p.vy = -away * o.sink
            a.cue("flower", 1.0)
            -- Until the vine reaches the roots.
            P.flag(p, math.max(0.6, (p.y * away + s.H / 2 - 12) / o.sink))
        end
        -- A strike waits for the one before it to end, and is dropped if its
        -- blade could no longer fall before the deadline.
        local function strike(at, wait, deadline)
            P.at(at, function()
                if s.trident.phase ~= "idle" then strike(s.clock + 0.05, wait, deadline); return end
                local room = deadline - o.lead - 0.5 - s.clock
                if room <= 0.1 then return end
                P.strike{lead = o.lead, wait = math.min(wait, room)}
            end)
        end
        local function beats(list, deadline, offset)
            for _, b in ipairs(list) do
                local at = b[1] + (offset or 0)
                if b[2] == "sink" then P.at(at, function() sink() end) else strike(at, b[3], deadline) end
            end
        end
        -- The floor: the heart drops onto a wide slow vine; lower vines drift
        -- one way, upper vines the other.
        local hx = s.heart.x
        P.platform{x = hx, y = -18, w = 90, speed = (hx > 0 and -1 or 1) * 14}
        P.deadlyFloor(true, 1.3)
        lane(-18, -side, false, 0, o.cast, o.widths, 0.5, hx)
        lane(0, side, false, 0.35, o.cast, o.widths, 0.5)
        beats(o.floor, o.cast)
        -- The cast: the ceiling glows and grows its roots, and a wide hanging
        -- vine fades in over the heart, moving with the vine it rides; the
        -- hanging lanes start. Only the upper hanging lane catches the heart
        -- thrown up from either floor lane.
        local catch
        P.at(o.cast, function()
            local x = math.max(-150, math.min(150, s.heart.x))
            local under = carrier()
            catch = P.platform{x = x, y = 20, w = a.difficulty == 3 and 108 or 126, hang = true, fade = 0.6,
                               speed = under and under.speed or 0}
            P.flip("up", flipAt - o.cast)
        end)
        P.at(flipAt, function() if catch then catch.speed = 0 end end)
        lane(20, -side, true, o.cast + 0.2, o.length, {54, 36}, 0.6)
        lane(-2, side, true, o.cast + 0.6, o.length, o.widths, 0.6)
        -- The ceiling's beats end with the empty breath before the climax.
        beats(o.ceiling, o.climaxAt - 0.65)
        beats(o.climax, o.length + 0.3, o.climaxAt)
    end, o.length
end

return function(a, kingFirst, reprise)
    local side = kingFirst and 1 or -1
    a.cue(kingFirst and "king" or "flower", 1.2)
    local script, length = platformer(a, side)
    a.bluePlatforms{script = script, length = length}
    a.wait(0.25)
end
