-- How the box shows what is coming, shared by phase 2 (Waves/ASGORE_phase2_sixroots.lua
-- and every move built on its a.place, DuetKit included) and phase 3
-- (Libraries/BarrierForge.lua). It only draws: no hazard's timing, size,
-- collision, danger or spawn order changes, and every extra piece is a sprite
-- hung on an existing wave object, which the route bots never read.
--
-- Previews. A hazard that waits before it turns live shows as a steady
-- translucent copy, alpha 0.48 rising to 0.62 over its last 0.6 s, with a
-- one-pixel black outline so it reads beside the white border and over pale
-- fire. On its first live frame the outline goes, it turns opaque and a copy
-- of it pops outward by 8 px and fades in 0.18 s: the moment it starts to hurt.
-- Ghost walls (soulRule "cyan" or dashFront: only the cyan dash crosses them)
-- swap to pale lilac art with a deep violet edge (Sprites/asgore_phase2/
-- strikes/ghost_*, recolours with the same alpha), stay nearly opaque with a
-- shimmer that ripples along the wall (0.80-0.96), and a bare px wall is drawn
-- dashed. Never cyan or orange: those colours mean "stand still" and "keep moving".
-- Warning signs. The gold "!" (warning/warning_exclamation, x0.4) pulses where
-- an attack enters the box or at the heart of one that covers it, for its lead.
local M = {}
local strikes = "asgore_phase2/strikes/"
M.ghostColor = {236, 230, 255}
M.ghostAlpha = 0.88
M.gold = {245, 196, 105}
M.signArt = "warning/warning_exclamation"
M.signScale = 0.4

-- The preview's alpha t seconds before it turns live (t <= 0).
function M.previewAlpha(t)
    local ramp = 1 - math.min(1, -t / 0.6)
    return 0.48 + 0.14 * ramp
end
-- The warning sign's pulse, t seconds after it appears.
function M.signAlpha(t) return 0.55 + 0.45 * math.abs(math.sin(t * 9)) end

-- Ghost recolours by the art they replace; animated pieces keep their pace.
local ghostArt = {}
do
    local seeds = {strikes .. "ghost_seed0", strikes .. "ghost_seed1", strikes .. "ghost_seed2"}
    local fire = {strikes .. "ghost_fire0", strikes .. "ghost_fire1", strikes .. "ghost_fire2", strikes .. "ghost_fire3"}
    for i = 0, 2 do ghostArt[strikes .. "seed" .. i] = seeds end
    for i = 0, 3 do ghostArt[strikes .. "kit_fire" .. i] = fire end
    ghostArt[strikes .. "briar2"] = {strikes .. "ghost_briar"}
end
local dashColor = {82, 52, 150}

-- One per wave: it keeps the pops that are still fading.
function M.new()
    local look = {}
    local pops = {}

    local function drawnSize(s)
        return math.abs(s.xscale) * s.width, math.abs(s.yscale) * s.height
    end

    -- A bare px wall is drawn dashed: deep violet breaks every 10 px.
    local function dash(o, s)
        local w, h = drawnSize(s)
        local vertical = h >= w
        local long, short = math.max(w, h), math.min(w, h)
        if long < 24 then return end
        o.dashes = {}
        for at = -long / 2 + 8, long / 2 - 4, 10 do
            local d = CreateSprite("px", "BelowPlayer")
            d.SetParent(s)
            d.SetAnchor(0.5, 0.5)
            d.MoveTo(vertical and 0 or at, vertical and at or 0)
            d.Scale(vertical and short or 3, vertical and 3 or short)
            d.rotation = s.rotation
            d.color32 = dashColor
            d.alpha = s.alpha
            o.dashes[#o.dashes + 1] = d
        end
    end
    local function dressGhost(o)
        local s = o.p.sprite
        local art = ghostArt[s.spritename]
        if art then
            local pace = s.animationspeed
            if #art > 1 and pace and pace > 0 then s.SetAnimation(art, pace) else s.Set(art[1]) end
        elseif s.spritename == "px" and not o.dashes then
            dash(o, s)
        end
    end
    local function syncDashes(o, alpha)
        if not o.dashes then return end
        for _, d in ipairs(o.dashes) do
            if d.isactive then d.alpha = alpha end
        end
    end

    -- First sight of a wave object (preview or live): ghost walls get their look.
    function look.see(o)
        if o.seen or not o.p.isactive then return end
        o.seen = true
        local p = o.p
        if o.ghost == nil then o.ghost = p.GetVar("soulRule") == "cyan" or p.GetVar("dashFront") == true end
        if o.ghost then dressGhost(o) end
    end

    -- Every preview frame, after its alpha is set.
    function look.preview(o)
        local s = o.p.sprite
        local alpha = s.alpha
        if alpha <= 0 then return end
        o.previewed = true
        if not o.outlined and not o.painted then
            s.pixeloutlinewidth = 1
            o.outlined = true
        end
        syncDashes(o, alpha)
    end

    -- A copy of the piece that grows by 8 px and fades: the strike is live.
    local function pop(o)
        local s = o.p.sprite
        local name = s.spritename
        if name == "empty" or name == "blank" then return end
        local w, h = drawnSize(s)
        if w <= 0 or h <= 0 or math.min(w, h) > 40 then return end
        local c = CreateSprite(name, "BelowPlayer")
        c.SetParent(s)
        c.SetPivot(s.xpivot, s.ypivot)
        c.SetAnchor(s.xpivot, s.ypivot)
        c.MoveTo(0, 0)
        c.Scale(s.xscale, s.yscale)
        c.rotation = s.rotation
        c.color32 = s.color32
        c.alpha = 0.75
        pops[#pops + 1] = {s = c, parent = s, sx = s.xscale, sy = s.yscale, w = w, h = h, age = 0}
    end

    -- The first live frame, after the alpha is set (and any live art).
    function look.live(o)
        local s = o.p.sprite
        if o.outlined then
            s.pixeloutlinewidth = 0
            o.outlined = false
        end
        if o.ghost then
            -- Live art (o.liveArt) may have replaced the recolour.
            dressGhost(o)
        end
        if o.previewed and (o.danger or o.ghost) and not o.painted and s.alpha > 0 then pop(o) end
    end

    -- Every live frame, after the piece's own motion.
    function look.shine(o, clock)
        if not o.ghost then return end
        local s = o.p.sprite
        if s.alpha <= 0 then return end
        local wave = 0.5 + 0.5 * math.sin(clock * 7 - (o.p.x + o.p.y) / 18)
        s.alpha = 0.80 + 0.16 * wave
        syncDashes(o, s.alpha)
    end

    -- Once a frame: the pops grow and fade (real seconds).
    function look.update(dt)
        for i = #pops, 1, -1 do
            local p = pops[i]
            p.age = p.age + dt
            if not p.s.isactive then
                table.remove(pops, i)
            elseif p.age >= 0.18 then
                p.s.Remove()
                table.remove(pops, i)
            else
                local u = p.age / 0.18
                local kx, ky = 1 + 8 * u / p.w, 1 + 8 * u / p.h
                p.s.rotation = p.parent.rotation
                p.s.Scale(p.sx * kx, p.sy * ky)
                p.s.alpha = 0.75 * (1 - u) * (1 - u)
            end
        end
    end

    -- The warning sign hung on host (a sprite), at x, y from its anchor;
    -- hidden until the host's own update shows it.
    function look.sign(host, x, y, hidden)
        local s = CreateSprite(M.signArt, "BelowPlayer")
        s.SetParent(host)
        s.SetAnchor(0.5, 0.5)
        s.MoveTo(x, y)
        s.Scale(M.signScale, M.signScale)
        s.color32 = M.gold
        s.alpha = hidden and 0 or M.signAlpha(0)
        return s
    end
    return look
end

return M
