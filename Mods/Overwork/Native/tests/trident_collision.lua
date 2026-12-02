-- Hit/miss pairs from the reference pixel sampler, using the actual Overwork PNGs.
local swing = "asgore_phase1/attack/trident_horizontal"
local throw = "asgore_phase1/attack/trident_attack"
local cases = {
    -- Image, angle, scale, pivot, hit position, miss position.
    {swing,   0, 1, 1, .5, .5, 232.37, 204.27, 242.37, 214.27},
    {swing,  90, -1, 1, .5, .5, 322.37, 208.27, 332.37, 218.27},
    {swing,  35, -1.5, .75, .3, .8, 100.37, 230.27, 110.37, 240.27},
    {swing, 135, 1, -1, 0, .5, 102.37, 256.27, 112.37, 266.27},
    {throw, 270, 1, 1, .5, .5, 336.5, 148.5, 350.5, 148.5},
    {throw,  90, -1, 1, .5, .5, 339.5, 248.5, 353.5, 248.5},
    {throw,  35, -1.5, .75, .3, .8, 226.801, 202.706, 235.404, 214.993},
    {throw, 135, 1, -1, 0, .5, 201.206, 245.962, 188.478, 258.69}
}
Player.SetControlOverride(true)
local shot = CreateProjectileAbs(swing, 320, 200)
shot.ppcollision = true
local hits, frame = 0, 0
function shot.OnHit(bullet)
    assert(bullet == shot)
    hits = hits + 1
end
local function place()
    local case = cases[frame // 2 + 1]
    local image, angle, sx, sy, px, py, hitX, hitY, missX, missY = table.unpack(case)
    shot.sprite.Set(image)
    shot.sprite.Scale(sx, sy)
    shot.sprite.rotation = angle
    shot.sprite.SetPivot(px, py)
    local hit = frame % 2 == 0
    Player.MoveToAbs(hit and hitX or missX, hit and hitY or missY, true)
    assert(shot.isColliding() == hit, image .. " at " .. angle .. " degrees")
end
place()
function Update()
    frame = frame + 1
    assert(hits == (frame + 1) // 2, "OnHit disagrees with isColliding")
    if frame == #cases * 2 then
        shot.Remove()
        assert(not shot.isColliding())
        print("trident edge hits and misses verified")
        EndWave()
    else
        place()
    end
end
