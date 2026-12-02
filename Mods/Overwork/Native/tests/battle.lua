local function near(a, b)
    assert(math.abs(a - b) < 0.00001, ("%s differs from %s"):format(a, b))
end

do
    assert(UI.fightbtn.absx==32 and UI.actbtn.absx==186 and UI.itembtn.absx==345 and UI.mercybtn.absx==499)
    assert(UI.fightbtn.absy==6 and UI.fightbtn.y==0)
    local x,y=UI.hptext.absx,UI.hptext.absy
    SetButtonLayer("Top")
    assert(UI.actbtn.x==154 and UI.hptext.absx==x and UI.hptext.absy==y)
    UI.hptext.MoveTo(10,20)
    UI.RepositionHPElements()
    local first=UI.hptext.GetLetters()[1]
    near(UI.hptext.absx,255);near(UI.hptext.absy,94)
    near(first.absx,313.1);near(first.absy,94.1)
    UI.hptext.MoveToAbs(x,y)
    UI.RepositionHPElements()
    SetButtonLayer("default")
end

do
    local initial = Player.hp
    assert(tostring(Player.lv) == "1")
    Player.hp = 4.125
    near(Player.hp, 4.125)
    Player.hp = math.huge
    assert(Player.hp == Player.maxhp)
    Player.forceHP(math.huge)
    assert(Player.hp == 999)
    Player.maxhp = Player.maxhp
    assert(Player.hp == 999)
    Player.maxhp = 28
    Player.ResetStats(true, false, false)
    assert(Player.maxhp == 20 and Player.hp == 28)
    Player.hp = 5
    Player.Hurt(0.000006, 0, true, false)
    assert(Player.hp == 4.99999)
    Player.Heal(0.000004)
    assert(Player.hp == 4.99999)
    Player.hp = initial
end

assert(not pcall(CreateSprite, "this/sprite/does/not/exist"))
local rooted=CreateSprite("/ut-heart")
assert(rooted.width==16 and rooted.height==16)
rooted.Remove()
do
    local sprite=CreateSprite("ut-heart")
    sprite.Dust(false)
    assert(sprite.isactive and sprite.alpha==0)
    sprite.alpha=1
    sprite.Dust(false,true)
    assert(not sprite.isactive and pcall(sprite.Dust,false))
    local shot=CreateProjectile("bullet",0,0)
    shot.sprite.Dust(false,true)
    assert(not shot.isactive)
end
do
    local outer=CreateSprite("px")
    local inner=CreateSprite("ut-heart")
    local shot=CreateProjectile("bullet",0,0)
    inner.SetParent(outer)
    shot.sprite.SetParent(inner)
    for _,mode in ipairs({"box","sprite","STENCIL","InvertedSprite","invertedstencil","off"}) do
        outer.Mask(mode)
        inner.Mask("stencil")
    end
    assert(not pcall(outer.Mask,"invalid") and not pcall(outer.Mask))
    outer.Remove()
    assert(not shot.isactive)
end
local bar=CreateBar(15,20,100,12)
bar.SetInstant(0.5)
assert(bar.currentFill==0.5 and not bar.hasOutline)
local function checkBar(bar, width, height, covered)
    near(bar.background.width * bar.background.xscale, width)
    near(bar.background.height * bar.background.yscale, height)
    near(bar.fill.width * bar.fill.xscale, width)
    near(bar.fill.height * bar.fill.yscale, height)
    near(bar.mask.width * bar.mask.xscale, covered)
    near(bar.mask.height * bar.mask.yscale, height)
    near(bar.fill.absx, bar.background.absx)
    near(bar.fill.absy, bar.background.absy)
end
checkBar(bar,100,12,50)
bar.AddOutline(2)
assert(bar.hasOutline and bar.outlineThickness==2)
checkBar(bar,100,12,50)
near(bar.outline.absx,13)
near(bar.background.absx,15)
bar.RemoveOutline()
bar.Destroy()
UI.StopUpdate(true)
UI.DisableButton("ACT")
UI.EnableButton("ACT")
UI.SetPlayerXPosOnButton("ACT",23)
assert(UI.GetPlayerXPosOnButton("ACT")==23)
UI.ResetPlayerPosOnButton("ACT")
assert(UI.GetPlayerXPosOnButton("ACT")==16)
UI.StopUpdate(false)
do
    local hp, name = Player.hp, Player.name
    Player.hp, Player.name = 4.125, "Иван"
    local function checkLabel(text, expected)
        local reference = CreateText("[instant][font:uibattlesmall]" .. expected, {0, 0}, 320)
        assert(text.GetTextWidth() == reference.GetTextWidth())
        assert(#text.GetLetters() == #reference.GetLetters())
        assert(text.progressmode == "NONE" and text.color32[1] == 255 and text.alpha32 == 255)
        reference.Remove()
    end
    for _, text in ipairs({UI.namelv, UI.hptext}) do
        text.SetFont("sans")
        text.color32 = {90, 3, 40, 10}
        text.progressmode = "auto"
        text.MoveToAbs(300, 450)
    end
    UI.hplabel.Set("ut-heart")
    UI.hplabel.Scale(2, 3)
    UI.hpbar.AddOutline(2)
    UI.Reset()
    checkLabel(UI.namelv, "ИВАН  LV 1")
    checkLabel(UI.hptext, "04.125 / 20")
    assert(UI.hplabel.spritename == "UI/spr_hpname_0" and UI.hplabel.xscale == 1)
    assert(UI.hpbar.background.spritename == "bar-px" and not UI.hpbar.hasOutline)
    assert(UI.hptext.absy == 63 and UI.hpbar.background.absy == 60)
    assert(UI.namelv.absx == 30 and UI.namelv.y == -11 and UI.namelv.layer == "spriteObject")
    assert(UI.hplabel.absx == 245 and UI.hplabel.absy == 65 and UI.hplabel.layer == "H")
    assert(UI.fightbtn.absx == 32 and UI.fightbtn.absy == 6 and UI.fightbtn.layer == "U")
    assert(UI.itembtn.absx == 355 and UI.itembtn.x == 323)
    assert(UI.hptext.x == 70 and math.abs(UI.hptext.GetLetters()[1].absx-313.1)<.001)
    checkBar(UI.hpbar,24,20,24*4.125/20)
    Player.hp, Player.name = hp, name
    UI.Reset()
    checkBar(UI.hpbar,24,20,24*hp/20)
end
local ax, ay = Arena.x, Arena.y
do
    local shot = CreateProjectile("bullet", 0, 0)
    local cx, cy = shot.absx, shot.absy
    local parent = CreateSprite("px")
    parent.MoveToAbs(110, 150)
    parent.rotation = 90
    shot.sprite.SetParent(parent)
    shot.sprite.SetAnchor(.5, .5)
    shot.sprite.MoveTo(4, 9)
    near(shot.x, 4 - cx)
    near(shot.y, 9 - cy)
    near(shot.absx, 101)
    near(shot.absy, 154)
    shot.y = 14 - cy
    shot.x = 6 - cx
    near(shot.absx, 96)
    near(shot.absy, 156)
    shot.Move(3, -2)
    near(shot.absx, 99)
    near(shot.absy, 154)
    shot.MoveTo(3, -7)
    near(shot.absx, cx + 3)
    near(shot.absy, cy - 7)
    shot.absx, shot.absy = 75, 100
    near(shot.x, -50 - cx)
    near(shot.y, 35 - cy)
    parent.Remove()
    near(shot.x, -50 - cx)
    near(shot.y, 35 - cy)
    near(shot.absx, 75)
    near(shot.absy, 100)
end
near(Arena.currenty, ay + 5)
near(Player.x, 0)
near(Player.y, 0)
local orb = CreateProjectile("bullet", 17, -12)
local originalX, originalY = orb.absx, orb.absy
near(originalX, Player.absx + 17)
near(originalY, Player.absy - 12)
local payload = {false, "данные", function() return 9 end}
orb.SetVar("payload", payload)
assert(orb.payload == payload and orb.GetVar("payload")[3]() == 9)
orb.payload = nil
assert(orb.GetVar("payload") == nil)
orb.Move(1, 2)
near(orb.x, 18)
orb.MoveToAbs(originalX, originalY)
Arena.Move(7, 11, true, true)
near(Player.x, 0)
near(orb.absx, originalX)
near(orb.x, 10)
orb.Remove()
assert(not orb.isactive and not pcall(orb.Move, 0, 0))
Arena.MoveTo(ax, ay, true, true)
near(orb.x, 10)
near(orb.absy, originalY)
Arena.Resize(60, 80)
assert(Arena.width == 60 and Arena.isResizing)
Arena.ResizeImmediate(50, 50)
Player.MoveTo(1000, 1000)
near(Player.x, 17)
near(Player.y, 17)
Player.sprite.Scale(-2,.5)
Player.sprite.rotation=90
Player.MoveTo(1000,-1000)
near(Player.x,9)
near(Player.y,-21)
Player.sprite.Set("px")
Player.MoveToAbs(-1000,1000)
near(Player.x,-24)
near(Player.y,24.75)
Player.sprite.Set("ut-heart")
Player.sprite.Scale(1,1)
Player.sprite.rotation=0
Player.MoveTo(0, 0)
Inventory.AddCustomItems({"Twig", "Charm"}, {1, 0})
Inventory.SetInventory({"Monster Candy", "Twig", "Charm"})
assert(Inventory.ItemCount == 3 and Inventory.GetType(2) == 1)
function HandleItem(name, index)
    if name == "TWIG" then
        assert(index == 1)
        Inventory.SetAmount(11)
    elseif name == "CHARM" then Inventory.NoDelete = true end
end
Player.hp = 3
Inventory.UseItem(1)
assert(Player.hp == 13 and Inventory.ItemCount == 2)
Inventory.UseItem(1)
assert(Player.weapon == "Twig" and Player.weaponatk == 11 and Inventory.GetItem(2) == "Stick")
Inventory.UseItem(1)
assert(Inventory.ItemCount == 2 and Inventory.GetItem(1) == "Charm")
assert(Inventory.AddItem("Faded Ribbon", 1))
Inventory.UseItem(1)
assert(Player.armor == "Faded Ribbon" and Player.armordef == 3 and Inventory.GetItem(3) == "Bandage")
Inventory.RemoveItem(1)
Inventory.SetItem(1, "Bisicle")
Inventory.UseItem(1)
assert(Inventory.GetItem(1) == "Unisicle" and not pcall(Inventory.GetItem, 7))
-- The snack is before the charm. Consuming it inside the callback shifts the
-- charm into the first slot while the outer UseItem is still running.
Inventory.SetInventory({"Monster Candy", "Charm", "Stick"})
local callbacks = {}
function HandleItem(name, slot)
    callbacks[#callbacks+1] = name
    if name == "CHARM" then
        assert(slot == 2)
        Inventory.UseItem(1)
        assert(Inventory.GetItem(1) == "Charm")
    end
end
Player.hp = 2
Inventory.UseItem(2)
assert(table.concat(callbacks, ",") == "CHARM,MONSTER CANDY" and Player.hp == 12)
assert(Inventory.ItemCount == 1 and Inventory.GetItem(1) == "Stick")

Inventory.SetInventory({"Charm", "Twig"})
function HandleItem(name)
    if name == "CHARM" then
        assert(not pcall(Inventory.UseItem, 2))
        Inventory.NoDelete = true
    else
        error("cancel this equipment change")
    end
end
Inventory.UseItem(1)
assert(Inventory.ItemCount == 2 and Inventory.GetItem(2) == "Twig")
Inventory.AddCustomItems({"STARFAIT"}, {0})
Inventory.SetInventory({"Starfait"})
function HandleItem(name)
    assert(name == "STARFAIT")
    Inventory.NoDelete = true
end
Inventory.UseItem(1)
assert(Player.hp == 12 and Inventory.GetItem(1) == "Starfait")
Inventory.SetInventory({})
Inventory.SetItem(8, "Stick")
assert(Inventory.ItemCount == 1 and Inventory.AddItem("Bandage", -1))
Inventory.SetInventory({"Stick","Stick","Stick","Stick","Stick","Stick","Stick","Bandage","Toy Knife"})
assert(Inventory.ItemCount == 8 and Inventory.GetItem(8) == "Bandage")
assert(not Inventory.AddItem("unknown", 1))
local spirit = Player.sprite
spirit.color = {1, .65, .25, .5}
assert(#spirit.color == 3 and #spirit.color32 == 3)
assert(spirit.color32[2] == 165 and spirit.color32[3] == 63 and spirit.alpha32 == 127)
local swingTint = spirit.color
spirit.alpha = .75
spirit.color = swingTint
assert(spirit.alpha == .75)
spirit.alpha32 = 64.9
assert(spirit.alpha32 == 64 and math.abs(spirit.color[2] - 165/255) < 1e-6)
spirit.color32 = {300, 16.9, -4}
assert(spirit.color32[1] == 255 and spirit.color32[2] == 16 and spirit.color32[3] == 0 and spirit.alpha32 == 64)
spirit.color32 = {255, 0, 32, 128}
assert(spirit.color32[3] == 32 and spirit.alpha32 == 128)
spirit.alpha = 1
Player.hp = 10
Player.Hurt(3, 0.2)
Player.Hurt(3)
assert(Player.hp == 7 and Player.isHurting)
Player.Hurt(0, 0)
Player.Heal(3)
assert(Player.hp == 10 and not Player.isHurting)
Player.setMaxHPShift(5, 0, false, true)
assert(Player.maxhp == 25 and Player.hp == 15 and Player.MaxHPShift == 5 and Player.maxhpshift == 5)
Player.ForceHP(29)
assert(Player.hp == 29)
Player.maxhp = 20
assert(Player.hp == 20)

assert(CreateLayer("testLayer", "Top"))
local parent = CreateSprite("px", "testLayer")
local child = CreateSprite("empty")
child.SetParent(parent)
parent.MoveTo(20, 30)
parent.Scale(2, 2)
parent.rotation = 90
child.MoveTo(2, 0)
near(child.absx, 20)
near(child.absy, 32)
assert(not pcall(parent.SetParent, child))
child.MoveToAbs(30, 20)
near(child.absx, 30)
near(child.absy, 20)
parent.Remove()
assert(not child.isactive)
-- A marker at the end of the child shows its actual world rotation.
do
    local root=CreateSprite("ut-heart")
    local arm=CreateSprite("px")
    local tip=CreateSprite("px")
    root.MoveToAbs(200,200)
    root.Scale(2,3)
    root.rotation=90
    arm.rotation=30
    arm.SetParent(root)
    arm.SetAnchor(1,.5)
    arm.MoveTo(0,4)
    near(arm.absx,196)
    near(arm.absy,216)
    tip.SetParent(arm)
    tip.MoveTo(10,0)
    local function angle(deg)
        near(tip.absx-arm.absx,10*math.cos(math.rad(deg)))
        near(tip.absy-arm.absy,10*math.sin(math.rad(deg)))
    end
    angle(30)
    root.rotation=120
    angle(60)
    arm.rotation=45
    angle(45)
    root.rotation=150
    angle(75)
    arm.Set("px")
    angle(45)
    root.rotation=180
    noscalerotationbug=true
    arm.Scale(3,2)
    near(arm.rotation,75)
    angle(75)
    arm.SetAnimation({"px","ut-heart"},1/60)
    angle(75)
    arm.StopAnimation()
    arm.Scale(-1,1)
    angle(105)
    arm.layer="Top"
    angle(105)
    root.rotation=0
    angle(105)
    noscalerotationbug=nil
    arm.Remove()
    root.Remove()
end
local anim = CreateSprite("px")
assert(anim.currentframe==0 and anim.animationpaused==nil and anim.animationspeed==0)
assert(not pcall(function() anim.animationpaused=true end))
assert(not pcall(function() anim.animationspeed=.5 end))
anim.loopmode = "oneshotempty"
anim.SetAnimation({"px", "bullet"}, 1/60)
assert(anim.currentframe == 1)
local replaced=CreateSprite("px")
replaced.SetAnimation({"px","bullet"},1/60)
replaced.animationpaused=true
replaced.SetAnimation({"bullet","px"},1/60)
assert(replaced.spritename=="bullet" and replaced.currentframe==0)
near(replaced.currenttime,-1/60)
replaced.animationpaused=false
do
    local stopped=CreateSprite("px")
    stopped.SetAnimation({"px","bullet","px"},.25)
    stopped.currenttime=.125
    stopped.currentframe=2
    near(stopped.currenttime,.375)
    stopped.animationspeed=.5
    near(stopped.currenttime,.75)
    stopped.currenttime=stopped.totaltime
    assert(stopped.currentframe==1 and stopped.currenttime==0)
    assert(not pcall(function() stopped.currenttime=2 end))
    stopped.animationpaused=true
    stopped.StopAnimation()
    assert(stopped.animcomplete and stopped.animationpaused and stopped.currentframe==1)
    near(stopped.currenttime,1.5)
    assert(not pcall(function() stopped.currentframe=2 end))
    stopped.Remove()
end
local hittarget = CreateProjectile("bullet", 0, 0)
do
    local pixel=CreateProjectile("px", -4.25, 0)
    pixel.ppcollision=true
    assert(pixel.isColliding())
    pixel.MoveTo(3.75, 0)
    assert(not pixel.isColliding())
    pixel.Remove()
end
local transparent = CreateProjectile("empty", 0, 0)
assert(hittarget.isColliding() and transparent.isColliding())
SetPPCollision(true)
assert(not transparent.isColliding())
transparent.ppcollision = false
SetPPCollision(true)
assert(transparent.ppchanged and transparent.isColliding())
transparent.ResetCollisionSystem()
assert(not transparent.ppchanged and not transparent.isColliding())
local customHits, defaultHits = 0, 0
function hittarget.OnHit(b)
    assert(b == hittarget)
    customHits = customHits + 1
    b.Remove()
end
function OnHit(b)
    defaultHits = defaultHits + 1
    b.Remove()
end
CreateProjectile("bullet", 0, 0)
collectgarbage()
local count = 0
function Update()
    count = count + 1
    if count == 1 then
        assert(customHits == 1 and defaultHits == 1)
        assert(anim.currentframe == 2)
        assert(replaced.currentframe==1 and replaced.spritename=="bullet")
    elseif count == 2 then
        assert(replaced.currentframe==2 and replaced.spritename=="px")
    elseif count == 3 then
        assert(anim.animcomplete and anim.spritename == "blank" and anim.currentframe == 4)
        EndWave()
    end
end
function EndingWave()
    assert(count == 3 and transparent.isactive)
end


