-- The first phase's coloured swing for phases two and three. The king sinks
-- into a dark silhouette, a star of the swing's colour flashes in his eye, and
-- when he strikes, a crescent of that colour sweeps over the whole box:
-- orange - keep moving, cyan - stand still.
-- The crescent only shows the strike. Each wave keeps its own collision.
local art = "asgore_phase1/attack/"
local colors = {move = {1.0, 0.65, 0.0}, still = {0.25, 1.0, 1.0}, red = {1.0, 0.0, 0.0}}
local M = {colors = colors}
local live = {}

-- Place the crescent so its solid band covers the box from its top rim down.
local function anchor()
    local top = Arena.currenty + 5 + Arena.currentheight
    return Arena.currentx, top + 11
end

-- side -1 sweeps towards the left, 1 towards the right. seconds: how long the
-- crescent stays over the box before the follow-through clears it.
function M.strike(kind, side, seconds)
    local frames = {art .. "spear_spearswing", art .. "spear_spearswing",
                    art .. "spear_spearswing" .. (side < 0 and "left" or "right"), "empty"}
    -- Under the heart, so the heart stays readable while the rule applies.
    local crescent = CreateSprite(frames[1], "BelowPlayer")
    crescent.color = colors[kind] or colors.still
    crescent.alpha = 0.55
    crescent.MoveTo(anchor())
    crescent.loopmode = "ONESHOTEMPTY"
    crescent.SetAnimation(frames, math.max(0.05, (seconds or 0.30) / 3))
    live[#live + 1] = crescent
    Audio.PlaySound("spearswing", 0.62)
    return crescent
end

function M.clear()
    for _, crescent in ipairs(live) do
        if crescent.isactive then crescent.Remove() end
    end
    live = {}
end

return M
