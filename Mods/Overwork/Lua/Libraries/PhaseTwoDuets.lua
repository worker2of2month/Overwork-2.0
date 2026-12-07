-- The same terrain changes hands twice: the partner opens, a SOUL changes how
-- that space can be used, then the pair attack the player's route through it.
-- A cyan, orange or yellow SOUL stays on for that closing attack: one more
-- front to dash through, brands that chase the sliding heart, or flower buds
-- the heart can shoot before they open. Duets whose SOUL reshapes the box hand
-- the heart a second colour for the closing instead.
local duets = {}
local pi = math.pi
local function aimX(a) return a.clamp(Player.x, -122, 122) end
local function aimY(a) return a.clamp(Player.y, -59, 59) end
-- On the return lap Hard doubles the last two gates.
local function doubleGate(difficulty, beat)
    return difficulty == 3 and beat >= 2
end
local irisTravel = {0, 25, 52}
-- The relay leaves the heart in its second colour: cyan dashes one more
-- front, orange is branded while it keeps moving.
local function relayClose(a, dir, vertical, lead)
    if a.soulColor() == "cyan" then
        a.wait(a.dashFront(dir, vertical, lead) + 0.14)
    else
        a.brands(2)
        a.wait(0.60)
    end
end

function duets.roots(a, kingFirst, reprise)
    local side = kingFirst and 1 or -1
    local bed = side * 68
    if kingFirst then
        a.plant(bed, 7.5)
        a.cue("burrow", 1.8)
        a.tunnel(-bed, bed, 1.35)
        a.wait(1.40)
        a.surface(bed, 1.3)
    else
        a.root(false, bed)
        a.wait(1.48)
        a.cue("king", 2)
        a.spears({bed}, false, 1, 0.94)
    end
    a.wait(1.52)
    -- The seed bed is watered from one side, then the neighbouring furrow rises.
    a.cue("king",2)
    a.emberFan(side)
    a.wait(0.65)
    a.cue("flower",2.4)
    a.root(false,-bed)
    a.wait(2.07)
    a.soul("patience")
    -- The root follows the row where the dash landed.
    local row=aimY(a)
    a.cue("flower",2)
    a.root(true,row)
    a.wait(1.60)
    a.cue("king",2)
    a.spears({bed,-bed},false,1,0.94)
    -- A front climbs the box as the lances fall: dash through it between them.
    a.dashFront(side,true,0.90)
    a.wait(1.95)
    a.cue("flower",2.7)
    a.tunnel(bed,-bed,0.95)
    a.wait(1.00)
    a.surface(-bed)
    a.bloom(-bed,-58,side*0.19)
    if reprise then
        a.wait(0.82)
        a.cue("king",2)
        a.spears({row},true,-side,0.85)
    end
    a.wait(1.38)
    a.cue("flower",2.4)
    a.root(false,aimX(a))
    a.wait(2.05)
end

function duets.ring(a, kingFirst, reprise)
    local side=kingFirst and 1 or -1
    if kingFirst then
        a.plant(-68,5.5)
        a.cue("flower",2)
        a.halo(-68,-34,19,0.20,0.16,40,2.25)
    else
        a.ring(-1)
    end
    a.wait(1.38)
    a.cue("king",2)
    a.spears({-68,68},false,1,0.96)
    a.wait(1.12)
    a.cue("flower",3)
    a.halo(side*68,35,72,side>0 and pi or 0,-0.23,-21,2.30)
    a.wait(2.68)
    a.soul("bravery")
    -- The two rims open toward each other. The spear passes behind the
    -- first opening while the second travels into the vacated half.
    a.cue("flower",2)
    a.halo(-72*side,0,16,side>0 and 0 or pi,0.15,32,2.35)
    a.wait(0.78)
    a.cue("king",2)
    a.spears({-72*side},false,1,0.90)
    a.wait(1.03)
    a.cue("flower",3)
    a.halo(72*side,0,68,side>0 and pi or 0,-0.17,-20,2.35,reprise and -48*side or 0)
    a.wait(0.90)
    a.cue("king",2)
    -- Cut the row the player chose while slipping through the moving rim.
    a.spears({aimY(a)},true,-side,0.88)
    a.wait(1.02)
    a.cue("flower",3.2)
    a.ring(-side)
    -- The king brands the heart while it slips out through the ring's gap.
    a.wait(0.80)
    a.brands(2)
    a.wait(1.30)
end

function duets.echo(a, kingFirst, reprise)
    local mark=a.mark(9)
    local side=mark.x>0 and -1 or 1
    if kingFirst then
        a.spears({mark.x},false,1,0.96)
        a.wait(1.48)
        a.cue("flower",3)
        a.returning(mark.x,mark.y,side>0 and 0 or pi)
    else
        a.root(true,mark.y)
        a.wait(1.45)
        a.cue("king",2.6)
        a.diagonal(side)
    end
    a.wait(1.42)
    a.cue("flower",2.5)
    a.crossfire()
    a.wait(2.46)
    a.recall()
    a.footprint(mark,0.72,true)
    a.wait(1.95)
    a.soul("relay")
    -- The king repeats the marked line after the colour handoff; the new
    -- root grows at right angles to the way the player sidesteps it.
    a.cue("king",2)
    a.spears({kingFirst and mark.y or mark.x},kingFirst,side,1.0)
    a.wait(0.94)
    local lane=kingFirst and aimX(a) or aimY(a)
    a.cue("flower",2)
    a.root(not kingFirst,lane)
    a.wait(1.05)
    a.cue("king",2.4)
    a.footprint(mark,0.90)
    if reprise then a.emberFan(-side) else a.spears({mark.y},true,-side,1.0) end
    -- A last front crosses once the embers have flown.
    a.wait(0.60)
    a.cue("flower",2.4)
    relayClose(a,-side,kingFirst,0.90)
end

function duets.hedge(a, kingFirst, reprise)
    local side=kingFirst and 1 or -1
    local hinge=-side*65
    if kingFirst then
        a.plant(hinge,8)
        a.cue("burrow",1.5)
        a.tunnel(-hinge,hinge,1.15)
        a.wait(1.20)
        a.surface(hinge,1.4)
        a.wait(1.05)
        a.hedgeRow(side,27,0.90)
    else
        a.hedgeRow(side,-26,0.84)
        a.wait(1.24)
        a.cue("king",2.4)
        a.spears({-26},true,-side,1.32)
    end
    a.wait(1.47)
    a.cue("flower",3)
    a.hedgeRow(-side,23,0.88,false,-12)
    a.wait(1.02)
    a.hedgeRow(-side,-23,0.88,false,12)
    a.wait(2.72)
    a.soul("perseverance")
    -- Off the threads the heart turns orange and slides. The hedges pivot
    -- about the planted hinge; the incoming pair shares one opening, and the
    -- warning for the blade starts after they meet.
    a.take("orange")
    a.cue("flower",2.7)
    local gap=side*42
    a.hedgeRow(side,gap,0.88,true)
    if reprise and a.difficulty >= 3 and not a.breach then a.hedgeRow(-side,gap,0.88,true) end
    a.wait(1.92)
    a.cue("king",2.1)
    a.spears({gap},false,1,1.05)
    a.wait(0.92)
    a.cue("flower",2.5)
    a.hedgeRow(side,-24,0.88,false,16)
    a.wait(1.75)
    a.cue("king",2.4)
    a.spears({-8},true,-side,0.90)
    a.wait(2.25)
end

function duets.bloom(a, kingFirst, reprise)
    local side=kingFirst and 1 or -1
    local bed=side*82
    if kingFirst then
        a.plant(bed,7)
        a.cue("flower",2.6)
        a.bloom(bed,-46,0.19)
    else
        a.bloom(bed,28,0.16)
        a.wait(1.22)
        a.cue("king",2)
        a.spears({28},true,side,0.98)
    end
    a.wait(1.40)
    a.cue("flower",3)
    a.tunnel(bed,-bed,1.10)
    a.wait(1.15)
    a.surface(-bed)
    a.bloom(-bed,-46,-0.23)
    a.wait(2.35)
    a.soul("justice")
    -- The remaining flower beds open in succession. A horizontal blade
    -- cuts beneath the seed heads, then a smaller flower opens on the cut.
    a.cue("flower",3)
    a.bloom(bed,48,0.23)
    a.wait(0.68)
    a.cue("king",2.1)
    a.spears({-34},true,-side,0.96)
    a.wait(0.96)
    a.cue("flower",3)
    a.bloom(-bed, -34, -0.23)
    if reprise then
        a.wait(0.80)
        a.cue("king",2)
        a.spears({bed},false,1,0.92)
    end
    a.wait(1.85)
    a.cue("flower",2.6)
    a.bloom(bed, -34, 0.31)
    a.wait(2.55)
end

function duets.afterimage(a, kingFirst, reprise)
    local trail={}
    local count=kingFirst and 3 or 4
    for i=1,count do
        local mark=a.mark(9)
        trail[i]=mark
        if kingFirst then
            local across=i%2==0
            a.spears({across and mark.y or mark.x},across,across and -1 or 1,0.87)
        elseif i%2==1 then a.root(i==1,i==1 and mark.y or mark.x) end
        a.wait(kingFirst and 1.04 or 0.84)
    end
    a.cue(kingFirst and "flower" or "king",2.6)
    if kingFirst then a.crossfire() else a.diagonal(-1) end
    a.wait(2.50)
    a.recall()
    if reprise then a.retrace(trail) end
    -- One trail runs back, from the last footprint to the first. The hit
    -- against the first footprint points out where the next replay ends.
    for i=count,1,-1 do a.footprint(trail[i],0.72+(count-i)*0.32,true) end
    a.wait(2.75)
    a.soul("relay")
    a.cue("king",2.3)
    a.spears({trail[1].x},false,1,1.02)
    a.wait(0.90)
    a.cue("flower",2.8)
    local last=trail[count]
    a.returning(last.x,last.y,math.atan(trail[1].y-last.y,trail[1].x-last.x))
    a.wait(0.94)
    a.cue("king",2)
    a.footprint(trail[1],0.92)
    a.spears({last.y},true,last.x<0 and 1 or -1,0.88)
    -- The trail closes before the relay's last strike.
    a.wait(1.30)
    a.cue("flower",2.4)
    relayClose(a,last.x<0 and 1 or -1,true,0.90)
end

function duets.volley(a, kingFirst, reprise)
    local side=kingFirst and 1 or -1
    local bank=side*103
    if kingFirst then
        a.spears(a.breach and {-76,76} or {-76,0,76},false,1,0.94)
        a.wait(1.70)
        a.cue("flower",3)
        a.returning(bank,-47,side>0 and pi-0.18 or 0.18)
    else
        a.returning(bank,30,side<0 and 0.10 or pi-0.10)
        a.wait(1.18)
        a.cue("king",2)
        a.spears({30},true,side,1.0)
    end
    a.wait(1.45)
    a.cue("flower",3)
    a.returning(-bank,-36,math.atan(Player.y+36,Player.x+bank))
    a.wait(0.95)
    a.cue("king",2)
    a.diagonal(-side)
    a.wait(2.20)
    a.soul("kindness")
    -- The heart leaves the shield yellow: shoot the flower's buds before they
    -- fire, while the king cuts the rows.
    a.take("yellow")
    a.cue("king",2.5)
    local y=aimY(a)
    a.spears({y},true,side,0.96)
    a.wait(0.82)
    a.cue("flower",2.5)
    a.crossfire()
    a.wait(1.32)
    a.cue("king",2)
    a.spears(reprise and not a.breach and {-70,0,70} or {-70,70},false,1,0.94)
    a.wait(1.03)
    a.cue("flower",3)
    a.returning(-bank,39,math.atan(Player.y-39,Player.x+bank))
    a.wait(2.95)
end

function duets.vents(a, kingFirst, reprise)
    local side=kingFirst and 1 or -1
    if kingFirst then
        a.fire({-84,0,84})
        a.cue("burrow",2)
        a.tunnel(-84,84,1.25)
        a.wait(1.32)
        a.surface(84)
        a.vents(24)
    else
        a.vents(-24)
        a.wait(1.55)
        a.cue("king",4)
        a.fire({56,0,-56})
        a.cue("flower",2)
        a.surface(-56)
    end
    a.wait(2.05)
    a.soul("bravery")
    -- A row of exhausts marks the floor; on the return the ceiling
    -- exhausts line up between them. The last lance follows one chimney.
    a.cue("flower",3)
    a.vents(-side*22)
    a.wait(1.20)
    if reprise then
        a.vents(side*6)
        a.wait(0.86)
    end
    a.cue("king",2.5)
    -- Horizontal thrust crosses the breathing space between the chimneys.
    a.spears({aimY(a)},true,side,0.92)
    a.wait(1.28)
    a.cue("flower",2)
    a.vents(side*30)
    -- Brands land between the chimneys; the heart is still orange.
    a.wait(0.50)
    a.brands(2)
    a.wait(0.90)
end

function duets.scythes(a, kingFirst, reprise)
    local side=kingFirst and 1 or -1
    if kingFirst then
        a.plant(-66,5.5)
        a.cue("flower",3)
        a.scythe(-66,0.16,1)
    else
        a.scythe(68,0.42,-1)
        a.wait(1.25)
        a.cue("king",2)
        a.spears({aimX(a)},false,1,0.95)
    end
    a.wait(1.80)
    a.cue("flower",3)
    a.scythe(76*side,0.46,-side)
    a.wait(1.03)
    a.cue("king",2)
    a.spears({aimY(a)},true,-side,0.91)
    a.wait(2.19)
    a.blueTrident()
    -- As the box opens again the last blade traces the opposing arc.
    a.cue("flower",3.1)
    a.scythe(-78*side,0.18,side)
    a.wait(1.05)
    a.cue("king",2)
    if reprise then a.spears({aimY(a)},true,-side,1.0)
    else a.spears({aimX(a)},false,1,1.0) end
    a.wait(1.22)
    a.cue("flower",2.8)
    a.scythe(side*76,0.48,-side)
    a.wait(3.17)
end

function duets.weave(a, kingFirst, reprise)
    local side=kingFirst and 1 or -1
    if kingFirst then
        a.spears({-61,61},false,1,1.0)
        a.wait(1.72)
        a.cue("flower",3)
        a.weave(side,true)
    else
        a.weave(side,false)
        a.wait(1.18)
        a.cue("king",2)
        a.plant(-72,6)
    end
    a.wait(2.86)
    a.cue("king",2)
    a.diagonal(side)
    a.wait(2.10)
    a.cue("flower",3)
    a.weave(-side,not kingFirst)
    a.wait(3.52)
    a.soul("perseverance")
    -- The straight threads turn into a winding corridor; its last
    -- bend crosses the two fixed threads the king pinned at the start.
    a.cue("flower",3)
    a.weave(side,kingFirst)
    a.wait(1.43)
    a.cue("king",2.5)
    a.spears(reprise and {-61,61} or {side*61},false,1,1.16)
    a.wait(1.65)
    a.cue("king",2.4)
    a.diagonal(-side)
    a.wait(2.35)
end

function duets.switchback(a, kingFirst, reprise)
    local dir=kingFirst and 1 or -1
    if kingFirst then
        a.spears({-52,52},false,1,0.90)
        a.wait(1.32)
    else
        a.hedgeRow(-dir,0,0.82)
        a.wait(1.65)
    end
    -- First learn the bend on a single bank. The two banks meet at the
    -- second gate. After the threads, take the same bend at right angles.
    for leg=1,3 do
        local gap=dir*(leg==2 and 34 or 22)
        a.cue("flower",2.4)
        local slope=dir*(leg==2 and -12 or 12)
        a.hedgeRow(dir,gap,0.82,false,slope)
        if reprise and doubleGate(a.difficulty, leg) then
            a.hedgeRow(-dir,gap,0.82,false,slope)
        end
        a.wait(1.18)
        local exit=a.clamp(Player.x+dir*42,-84,84)
        if leg==3 or (reprise and leg==2 and a.difficulty >= 3) then
            a.hedgeRow(dir,exit,0.99,true)
            a.wait(1.06)
        end
        a.cue("king",2)
        a.spears({exit-dir*42},false,1,1.04)
        a.wait(1.66)
        if leg==2 then
            a.soul("perseverance")
            -- Off the threads the heart turns cyan for the last bend.
            a.take("cyan")
        end
        dir=-dir
    end
    a.cue("flower",2.6)
    a.hedgeRow(dir,dir*22,0.83,false,dir*14)
    -- A pale front climbs through the last bank: dash it inside the opening.
    a.wait(0.30)
    a.wait(math.max(2.22,a.dashFront(dir,true,0.95)+0.14))
end

function duets.iris(a, kingFirst, reprise)
    local side=kingFirst and 1 or -1
    if kingFirst then
        a.spears({-43,43},true,1,0.96)
        a.wait(1.62)
    else
        a.halo(-77,0,18,0,0.14,31,2.1)
        a.wait(2.0)
    end
    -- One aperture, two concentric shutters, then a moving double iris.
    -- The rims share a gap; each stroke falls on the side it has just left.
    for pulse=1,3 do
        local x=a.clamp(Player.x,-92,92)
        local y=a.clamp(Player.y,-36,36)
        local opening=x>0 and pi or 0
        local spin=(pulse==2 and -1 or 1)*side
        local travel=pulse==3 and (x>0 and -1 or 1)*irisTravel[a.difficulty] or 0
        a.cue("flower",2.2)
        a.halo(x,y,68,opening-0.23*spin,0.23*spin,-16,2.5,travel)
        if reprise and doubleGate(a.difficulty, pulse) then
            a.halo(x,y,102,opening-0.23*spin,0.23*spin,-22,2.5,travel)
        end
        a.wait(0.92)
        a.cue("king",2.4)
        if pulse==1 and not kingFirst then a.emberFan(-side)
        else a.spears({x},false,1,1.03) end
        a.wait(1.95)
        if pulse==2 then a.soul("patience") end
    end
    -- The iris opens on one side while the last lance seals the far side.
    a.cue("flower",3.2)
    a.halo(0,0,24,side>0 and 0 or pi,-side*0.18,26,2.50)
    a.wait(1.14)
    a.cue("king",2.5)
    a.spears({-side*70},false,1,0.90)
    -- The cyan heart dashes once more, after the iris has opened past the walls.
    a.wait(1.00)
    a.cue("flower",2.4)
    a.wait(a.dashFront(-side,false,0.95)+0.14)
end

function duets.fuse(a, kingFirst, reprise)
    local side=kingFirst and 1 or -1
    if kingFirst then a.plant(-94,6)
    else a.bloom(94,53,0.22); a.wait(1.57) end
    -- Light the ends before the buds nearer the centre. Both fuses cross
    -- at the player's old lane on the return, leaving room between salvos.
    for pass=1,2 do
        local y=(pass==1 and -54 or 54)*side
        a.cue("flower",3)
        a.bloom(-96,y,0.15*side)
        if reprise and a.difficulty == 3 then
            a.bloom(96,-y,-0.15*side)
        end
        a.wait(0.80)
        a.cue("king",2.1)
        local across=kingFirst==(pass==1)
        a.spears({across and aimY(a) or aimX(a)},across,side,1.05)
        a.wait(1.05)
        a.cue("flower",3)
        a.bloom(-43,y/2,-0.16*side)
        if reprise and (a.difficulty >= 3 or (a.difficulty == 2 and pass == 2)) then
            a.bloom(43,-y/2,0.16*side)
        end
        a.wait(1.40)
        if pass==2 then
            a.bloom(0,0,0.17)
            a.wait(0.68)
            a.cue("king",2)
            a.spears({across and aimX(a) or aimY(a)},not across,-side,0.90)
            a.wait(1.24)
            a.cue("flower",2.7)
            a.bloom(-96,-y,0.29*side)
            if a.difficulty >= 2 then a.bloom(96,y,-0.29*side) end
            a.wait(2.84)
        else a.soul("justice") end
        side=-side
    end
end

return duets
