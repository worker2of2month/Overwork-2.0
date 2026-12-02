local text = CreateText({"[instant][font:uidialog]AЯ", "[instant]B"}, {40, 400}, 250, "Top")
text.progressmode = "none"
text.HideBubble()
local a, b = table.unpack(text.GetLetters())
assert(type(a) == "userdata" and a == text.GetLetters()[1] and a ~= b)
assert(a.width > 0 and a.height > 0 and b.x > a.x and a.layer == "none")
assert(a.xpivot == 0 and a.ypivot == 0)
local x, y = b.absx, b.absy
b.Move(3, -4)
assert(b.absx == x + 3 and b.absy == y - 4)
text.MoveTo(60, 370)
assert(b.absx == x + 23 and b.absy == y - 34)
b.MoveToAbs(178, 220)
assert(b.absx == 178 and b.absy == 220)
b.SetParent(a)
a.Move(3, 7)
assert(b.absx == 181 and b.absy == 227)
a.color32 = {10, 80, 220, 192}
assert(a.color32[2] == 80 and a.alpha32 == 192)
a.SetVar("animation", {tick = 2})
assert(a.animation.tick == 2)
local regular = CreateSprite("px")
local markup=CreateText("[instant][font:uidialog][starcolor:000000]* [note] *", {0,0},500)
local stars=markup.GetLetters()
assert(#stars==10 and stars[1].color32[1]==0 and stars[10].color32[1]==255)
local mark
function Mark(value) mark=value end
markup.SetText("[instant:allowcommand][font:uidialog]A[func:Mark,[OK]]")
assert(mark=="[OK]" and #markup.GetLetters()==1)
markup.Remove()
assert(not pcall(a.SetParent, regular) and not pcall(regular.SetParent, a))
assert(not pcall(a.SetParent,b) and not pcall(a.Mask, "box") and not pcall(a.Remove))
assert(not pcall(a.Dust,false) and not pcall(function() a.layer = "Top" end))
b.SetAnimation({"px", "ut-heart"}, 1/60)
b.currentframe = 2
assert(b.currentframe == 2 and b.spritename == "px")
b.Scale(2, 3)
assert(b.xscale == 2 and b.yscale == 3)
text.NextLine()
assert(a.isactive and b.isactive and not pcall(function() return b.absx end))
local second = text.GetLetters()[1]
assert(second.isactive and second ~= a)
text.Remove()
assert(second.isactive and not pcall(function() return second.absx end))
local typing = CreateText("[novoice]ABC", {50, 300}, 200)
typing.progressmode = "none"
local function motionSample(effect)
    local text=CreateText("[instant]AB",{30,350},200)
    text.progressmode="none"
    text.SetEffect(effect,3)
    local g=text.GetLetters()[2]
    return g,g.x,g.y
end
local rotating,rx,ry=motionSample("ROTATE")
local shaking,sx,sy=motionSample("shake")
local heldX,heldY
function Update()
    if Time.frameCount == 1 then
        local letters = typing.GetLetters()
        assert(not typing.lineComplete and #letters == 3)
        letters[3].alpha32 = 77
        typing.SkipLine()
        assert(typing.lineComplete and typing.GetLetters()[3].alpha32 == 77)
        heldX,heldY=shaking.x,shaking.y
        assert(math.abs((heldX-sx)^2+(heldY-sy)^2-9)<0.0001)
    elseif Time.frameCount==2 then
        assert(shaking.x==heldX and shaking.y==heldY)
        local phase=7/60+(#"[instant]A")/3
        assert(math.abs(rotating.x-rx+3*math.sin(phase))<0.0001)
        assert(math.abs(rotating.y-ry-3*math.cos(phase))<0.0001)
        print("native letter sprites verified")
        EndWave()
    end
end
