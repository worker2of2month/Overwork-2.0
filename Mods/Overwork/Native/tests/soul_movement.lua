-- Measure actual displacement after one movement update in an empty arena.
local directions = {{1,0},{1,1},{0,1},{-1,1},{-1,0},{-1,-1},{0,-1},{1,-1}}
local cases = {}
for _, speed in ipairs({120, 200}) do
    for _, slow in ipairs({false, true}) do
        for _, axes in ipairs(directions) do
            cases[#cases+1] = {x=axes[1], y=axes[2], speed=speed, slow=slow}
        end
    end
end
local index = 0
local startX, startY
function Update()
    if index > 0 then
        local c = cases[index]
        local dx, dy = Player.absx-startX, Player.absy-startY
        local expected = c.speed * Time.dt * (c.slow and 0.5 or 1)
        assert(math.abs(math.sqrt(dx*dx+dy*dy)-expected) < 0.00001)
        assert(math.abs(dx*c.y-dy*c.x) < 0.00001 and dx*c.x+dy*c.y > 0)
    end
    index = index + 1
    local c = cases[index]
    if not c then
        print("equal movement speed in eight directions")
        EndWave()
        return
    end
    Player.speed = c.speed
    startX, startY = Player.absx, Player.absy
    Input = {Left=c.x<0 and 2 or 0, Right=c.x>0 and 2 or 0,
             Down=c.y<0 and 2 or 0, Up=c.y>0 and 2 or 0, Cancel=c.slow and 1 or -1}
end
