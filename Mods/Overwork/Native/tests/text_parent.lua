local function at(obj, x, y)
    assert(math.abs(obj.absx-x) < .001 and math.abs(obj.absy-y) < .001,
           "expected "..x..","..y.." got "..obj.absx..","..obj.absy)
end
local parent = CreateSprite("px", "Top")
parent.MoveTo(200, 180)
parent.Scale(20, 12)
parent.rotation = 90
local label = CreateText("[instant]HI", {215, 185}, 100, "Top")
label.progressmode = "none"
label.HideBubble()
local letters = label.GetLetters()
local first = letters[1]
at(first, 214.1, 185.1)
local dx, dy = first.absx-label.absx, first.absy-label.absy
label.SetParent(parent)
assert(label.layer == "spriteObject")
at(label, 215, 185)
at(first, 215+dx, 185+dy)
label.MoveTo(10, 0)
at(label, 200, 190)
parent.rotation = 180
at(label, 190, 180)
at(first, 190-dy, 180+dx)
label.SetAnchor(1, .5)
at(label, 180, 180)
assert(label.x == 20 and math.abs(label.y) < .001)
label.absx = 205
label.absy = 171
at(label, 205, 171)
assert(math.abs(label.x+5) < .001 and math.abs(label.y-9) < .001)
label.MoveToAbs(206, 172)
at(label, 206, 172)
assert(not pcall(label.SetParent, first))
assert(not pcall(label.SetParent, {}))
assert(not pcall(function() label.layer="missing-layer" end))
local sibling = CreateText("[instant]S", {200, 160}, 60, "BelowArena")
sibling.SetParent(parent)
sibling.MoveAbove(label)
label.MoveBelow(sibling)
label.layer = "Top"
assert(label.layer == "Top")
sibling.MoveAbove(label)
parent.MoveTo(33, 36)
parent.Remove()
assert(not sibling.isactive and not pcall(label.MoveBelow, sibling))
at(label, 206, 172)
at(first, 206-dy, 172+dx)
local nextParent = CreateSprite("px", "Top")
label.SetParent(nextParent)
nextParent.Remove()
assert(not label.isactive and first.isactive and not pcall(function() return first.absx end))
print("text position, glyph rotation, detachment and removal verified")
