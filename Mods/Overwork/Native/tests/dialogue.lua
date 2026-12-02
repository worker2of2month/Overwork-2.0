-- Exercises the native text clock independently of a window or physical input.
local timed = CreateText({"[novoice]Я[w:2]б[func:record,{2,true,ok}]!", "[instant]Конец"}, {100,200}, 180)
timed.progressmode = "none"
timed.deleteWhenFinished = false
assert(timed.currentLine == 0 and timed.lineCount() == 2)
assert(timed.x == 100 and timed.absy == 200 and #timed.GetLetters() == 0)
local fired, notifications = 0, 0
function record(value, flag, word)
    assert(value == 2 and flag == true and word == "ok")
    fired = fired + 1
end
function OnTextAdvance(text, final)
    if text == timed then
        notifications = notifications + 1
        assert(not final and #text.GetLetters() == 3)
    end
end
local instant = CreateText("[instant][color:ff5500]Жжя", {20,20}, 140)
instant.progressmode = "none"
assert(instant.lineComplete and instant.currentReferenceCharacter == 3)
assert(#instant.GetLetters() == 3 and instant.GetTextWidth() > 0)
instant.GetLetters()[2].y = 5
assert(instant.GetLetters()[2].y == 5)
instant.color32 = {11,22,33,44}
assert(instant.color32[2] == 22 and instant.alpha32 == 44)
instant.ResetColor()
assert(instant.alpha32 == 44)
instant.ResetAlpha()
assert(instant.alpha32 == 255)
instant.scale(2,3)
instant.speed=-5
assert(instant.speed==-5 and timed.speed==nil and instant.Speed==nil)
instant.speed=nil
assert(instant.speed==nil and not pcall(function() instant.SetText=3 end))
instant.move_to_abs(17,19)
assert(instant.xscale == 2 and instant.yscale == 3 and instant.absx == 17 and instant.absy == 19)
instant.SetTail("up","25%")
instant.SetTail("right"," 25 %")
local shortBubble=CreateText("A",{80,80},16,"Top",10)
assert(shortBubble.bubbleHeight==40)
shortBubble.bubbleHeight=65
assert(shortBubble.bubbleHeight==65)
shortBubble.bubbleHeight=-1
assert(shortBubble.bubbleHeight==-1)
shortBubble.Remove()
instant.HideBubble()
instant.ShowBubble("left",4)
assert(not pcall(instant.SetTail,"sideways"))
instant.SetFont("uidialog")
assert(not pcall(instant.SetFont,"no-such-test-font"))
local metrics=CreateText("[instant][font:uidialog]AЯ   ",{0,0},160)
assert(metrics.GetTextWidth()==27 and metrics.GetTextHeight()==20)
metrics.SetText("[instant][font:monster]AЯ")
assert(metrics.GetTextWidth()==19 and metrics.GetTextHeight()==14)
metrics.SetText("[instant][font:uidialog][charspacing:1]AЯ")
assert(metrics.GetTextWidth()==25)
metrics.SetText("[instant][font:uidialog]A\r\ng")
assert(metrics.GetTextHeight()==55 and #metrics.GetLetters()==2)
metrics.SetText([[[instant][font:uidialog]A\ng]])
assert(metrics.GetTextHeight()==55 and #metrics.GetLetters()==2)
metrics.textMaxWidth=55
metrics.SetText("[instant][font:uidialog]A AA")
assert(metrics.GetTextWidth()==27 and metrics.GetTextHeight()==49)
metrics.SetFont("monster")
metrics.SetText("A\nB")
assert(metrics.GetTextHeight()==30)
metrics.SetText("[instant]A\nB")
assert(metrics.GetTextHeight()==31)
metrics.SetText("[instant]")
assert(metrics.GetTextWidth()==0 and metrics.GetTextHeight()==14)
metrics.Remove()
instant.Remove()
assert(not instant.isactive and not pcall(function() return instant.currentLine end))
local auto = CreateText({"[instant]1","[instant]2"},{0,0},20)
auto.SetWaitTime(2)
local touched = false
do
    local env = setmetatable({selfCallback=function() touched=true end}, {__index=_G})
    assert(load("local t=CreateText('[instant:allowcommand][func:selfCallback]x',{0,0},40); t.Remove()", "env-test", "t", env))()
end
assert(touched)
local replaced = CreateText("[novoice][w:1][func:replacePage]stale",{0,0},40)
replaced.progressmode = "none"
function replacePage() replaced.SetText("[instant]R") end
local storyClock = CreateText("[novoice][waitall:2]AB\nC", {0,0}, 100)
storyClock.progressmode = "none"
local secondAt
local completed = false
local frames = 0
function Update()
    frames = frames + 1
    if storyClock.isactive then
        if storyClock.currentReferenceCharacter==2 and not secondAt then secondAt=frames end
        if storyClock.lineComplete then
            -- Two 1/20 s intervals each for the line break and the following glyph.
            assert(secondAt and frames-secondAt==12)
            storyClock.Remove()
        end
    end
    if frames == 2 then
        assert(timed.currentReferenceCharacter <= 1 and not timed.lineComplete)
        timed.SetPause(true)
        assert(timed.isPaused())
    elseif frames == 5 then
        assert(timed.currentReferenceCharacter == 1)
        timed.SetPause(false)
    elseif frames == 38 then
        assert(fired == 1 and timed.lineComplete and notifications == 1)
        assert(not auto.isactive and replaced.currentReferenceCharacter == 1)
        timed.NextLine()
        assert(timed.currentLine == 1 and timed.allLinesComplete)
        timed.NextLine()
        assert(not timed.isactive)
        timed.AddText("[instant]Да")
        assert(timed.isactive and timed.currentReferenceCharacter == 2)
        timed.SetText("[instant]А[instant:stop][w:8]Б")
        assert(timed.currentReferenceCharacter == 1 and not timed.lineComplete)
        timed.SkipLine()
        assert(timed.currentReferenceCharacter == 2 and timed.lineComplete)
        playerskipdocommand = false
        timed.SetText("[instant]A[instant:stop][func:skipMarker]B[instant:stopall]C")
        timed.SkipLine()
        assert(timed.lineComplete and timed.currentReferenceCharacter==3, "plain SkipLine must reveal the whole page")
        playerskipdocommand = true
        local calls = 0
        function skipMarker() calls = calls + 1 end
        timed.SetText("[instant]A[instant:stop][func:skipMarker:skiponly]B[instant:stopall]C")
        timed.SkipLine()
        assert(calls==1 and timed.currentReferenceCharacter==2 and not timed.lineComplete)
        timed.SkipLine()
        assert(timed.lineComplete)
        playerskipdocommand = false
        BattleDialogue({"[instant:allowcommand][func:record,{2,true,ok}][next]", "[instant:allowcommand][next]"})
    elseif frames == 45 then
        assert(fired == 2)
        completed = true
        EndWave()
    end
end
function EndingWave() assert(completed) end
