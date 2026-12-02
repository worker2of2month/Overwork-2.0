local t = CreateText("[instant]A", {10, 40}, 640)
t.HideBubble()
t.progressmode = "none"

local function width(font, text, expected)
    t.SetText("[instant][font:" .. font .. "]" .. text)
    assert(t.GetTextWidth() == expected, font .. " measured " .. t.GetTextWidth())
    assert(#t.GetLetters() == utf8.len(text), font .. " lost a character")
end

-- The character fonts have different Cyrillic metrics, including when the
-- active installation supplies only the Latin part of the same typeface.
width("monster", "AЯЁ", 30)
width("sans", "AЯЁ", 27)
width("/SANS.png", "AЯЁ", 27)
width("\\Papyrus", "AЯЁ", 36)
width("papyrus", "AЯЁ", 36)
for _, font in ipairs({"uidialog", "overworld", "overworldsans", "floweyend", "mtt", "uidialognew"}) do
    width(font, "AЯЁ", 42)
end
width("uidialoglilspace", "A A", 32)
width("uidamagetext", "10", 49)
width("uidamagetransp", "10", 49)
width("uibattlesmall", "LV", 27)
width("menu", "10", 19)
width("wingdings", "A0", 25)

t.SetText("[instant][font:monster]A[font:uidialog]A\n[font:monster]A")
local small, large, nextLine = table.unpack(t.GetLetters())
assert(small.height == 12 and large.height == 18)
assert(small.absy == large.absy, "switching fonts shifted the baseline")
assert(nextLine.absy == large.absy - 30, "newline lost the active font's line spacing")

t.SetText("[instant][font:sans][charspacing:0.75]AA\nA")
assert(t.GetTextWidth() == math.floor(t.GetTextWidth()) and t.GetTextHeight() == math.floor(t.GetTextHeight()))

t.SetText("[instant]A")
t.color32 = {29, 63, 97, 128}
t.SetFont("sans")
assert(t.color32[1] == 29 and t.color32[3] == 97 and t.alpha32 == 128)
t.ResetColor()
assert(t.color32[1] == 0 and t.alpha32 == 128)
t.SetFont("uidialog")
assert(t.color32[1] == 0 and t.alpha32 == 128)
t.SetText("[instant]A")
assert(t.GetLetters()[1].color32[1] == 255 and t.GetLetters()[1].alpha32 == 128)

local line = CreateText("[instant][font:uidialog]AB[color:ff0000]C[color]D", {0,0}, 160)
local a,b,c,d = table.unpack(line.GetLetters())
b.color32 = {16,32,64}
b.Move(4,3)
local x,y = b.x,b.y
line.color = {.65,.25,1,.5}
assert(#line.color == 3 and #line.color32 == 3 and line.color[1] == .65)
assert(line.alpha == .5 and line.alpha32 == 127)
for _,letter in ipairs({a,d}) do
    assert(letter.color32[1] == 165 and letter.color32[2] == 63 and letter.alpha == .5)
end
assert(b.color32[1] == 16 and b.x == x and b.y == y and b.alpha == 1)
assert(c.color32[1] == 255 and c.color32[2] == 0 and c.alpha == 1)
line.color32 = {40.5,1,2}
assert(math.abs(line.color[1] - 40.5/255) < 1e-6 and a.color32[1] == 40 and a.alpha == .5)
line.ResetColor(true)
assert(line.alpha == 1 and a.color32[1] == 255 and b.color32[1] == 16)
line.SetText("[instant][font:sans]A")
line.ResetColor()
assert(line.color32[1] == 0)
line.SetText("[instant][font:uidialog][color:ff][alpha:f]A[color:bad!]B[color:12ffaa55][alpha:100]C")
local short,invalid,long = table.unpack(line.GetLetters())
assert(short.color32[3] == 255 and short.color32[1] == 0 and short.alpha32 == 15)
assert(invalid.color32[3] == 255 and invalid.alpha32 == 15)
assert(long.color32[1] == 255 and long.color32[2] == 170 and long.color32[3] == 85 and long.alpha32 == 15)
