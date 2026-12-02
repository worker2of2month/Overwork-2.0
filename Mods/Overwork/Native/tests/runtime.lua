assert(Time.time == 0 and Time.frameCount == 0)
local tamaño = 12
local настройки = {громкость = tamaño}
assert(настройки["громкость"] == 12)
assert(load("波の数 = 3")() == nil and _G["波の数"] == 3)
assert("sprite/" .. (10 / 10) == "sprite/1" and tostring(1.25) == "1.25")
local ok,trace=xpcall(function() error("test marker") end,debug.traceback)
assert(not ok and trace:find("test marker",1,true) and trace:find("stack traceback",1,true))
local animations,visited={},{}
for i=1,64 do animations["pose"..i]=true end
for key in pairs(animations) do
    assert(not visited[key] and not key:find("flash"))
    visited[key]=true
    animations[key.."flash"]=true
end
for i=1,64 do assert(visited["pose"..i]) end
assert(math.abs(math.atan2(1, 0) - math.pi / 2) < 1e-9 and math.pow(2, 3) == 8)
assert(Input.Confirm == 0 and Input.GetKey("A") == 0)
for _, name in ipairs({"F15","KeypadEquals","DoubleQuote","RightApple","LeftWindows","ScrollLock","SysReq","Mouse6"}) do
    assert(Input.GetKey(name) == 0)
end
for _, name in ipairs({"None","Percent","Tilde","Pipe","Clear","Help","Print","LeftCurlyBracket","RightCurlyBracket",122}) do
    assert(Input.GetKey(name) == 0)
end
for device=0,8 do
    local prefix=device==0 and "JoystickButton" or ("Joystick"..device.."Button")
    for button=0,19 do assert(Input.GetKey(prefix..button)==0) end
end
assert(not pcall(Input.GetKey,"Joystick0Button1") and not pcall(Input.GetKey,"JoystickButton20"))
assert(Input.MousePosAbsX == 0 and Input.MousePosAbsY == 0)
assert(not pcall(function() Time.frameCount = 99 end))
assert(not pcall(function() Input.Menu = 2 end))

SetGlobal("player", {hp = 20})
assert(GetGlobal("player").hp == 20)
SetRealGlobal("name", "Иван")
assert(GetRealGlobal("name") == "Иван")
assert(not pcall(SetRealGlobal, "invalid", {}))

Misc.MoveCameraTo(15, 20)
Misc.MoveCamera(-5, 2)
assert(Misc.cameraX == 10 and Misc.cameraY == 22)
Misc.ResetCamera()
assert(Misc.cameraX == 0 and Misc.cameraY == 0)

assert(NewAudio.Exists("src"))
assert(NewAudio.get_volume("src")==NewAudio.GetVolume("src"))
Audio.pause()
NewAudio.CreateChannel("test")
NewAudio.PlaySound("test", "blink", true, 0.25)
local duration = NewAudio.GetTotalTime("test")
assert(duration > 0 and NewAudio.GetVolume("test") == 0.25)
assert(NewAudio.GetAudioName("test") == "sound:blink")
NewAudio.SetPlayTime("test", duration / 2)
NewAudio.SetPitch("test", -1)
assert(NewAudio.GetPitch("test") == -1)
Audio.SetSoundDictionary("confirmation", "blink")
assert(Audio.confirmation == "blink")
assert(Audio.GetSoundDictionary("CONFIRMATION")=="blink")
Audio.PlaySound("confirmation")
assert(NewAudio.GetAudioName("MusicPlaySound1") == "sound:confirmation")
assert(NewAudio.GetTotalTime("MusicPlaySound1") == duration)
Audio.PlaySound("BLINK", .3)
assert(NewAudio.GetAudioName("MusicPlaySound2") == "sound:blink")
assert(NewAudio.GetVolume("MusicPlaySound2") == .3)
NewAudio.Pause("MusicPlaySound1")
Audio.PlaySound("blink", .8)
assert(NewAudio.GetVolume("MusicPlaySound1") == .8 and not NewAudio.isStopped("MusicPlaySound1"))
assert(not NewAudio.Exists("MusicPlaySound3"))
NewAudio.CreateChannel("MusicPlaySound1")
assert(NewAudio.GetAudioName("MusicPlaySound1") == "sound:blink")
NewAudio.SetPitch("MusicPlaySound1", -.001)
assert(NewAudio.GetPitch("MusicPlaySound1") == -.01)
NewAudio.SetPitch("MusicPlaySound1", 0)
assert(NewAudio.GetPitch("MusicPlaySound1") == .01)
Audio.Pitch(0)
assert(NewAudio.GetPitch("src") == 0)
Audio.Pitch(1)
NewAudio.PlaySound("test","confirmation",true,.25)
assert(NewAudio.GetAudioName("test")=="sound:confirmation" and NewAudio.GetTotalTime("test")==duration)
Audio.SetSoundDictionary("WithExtension","Sounds/blink.wav")
NewAudio.PlaySound("test","withextension",true,.25)
assert(NewAudio.GetTotalTime("test")==duration)
Audio.confirmation = "spawn"
assert(Audio.GetSoundDictionary("confirmation") == "spawn")
Audio.SetSoundDictionary("RESETDICTIONARY")
assert(Audio.confirmation == "confirmation")
assert(not pcall(NewAudio.Stop, "unknown"))

local t
local shifted = false
local function near(a,b) return math.abs(a-b) < .0001 end
function Update()
    if Time.frameCount == 1 then
        assert(math.abs(Time.mult - 1) < 1e-9 and Time.wave == Time.time)
        NewAudio.Pause("test")
        t = NewAudio.GetCurrentTime("test")
        Time.timeScale = 0.5
        Misc.MoveCameraTo(15,20)
        Misc.ShakeScreen(2.5,5,false)
        local x,y = Misc.cameraX,Misc.cameraY
        Misc.ShakeScreen(100,500)
        assert(x == Misc.cameraX and y == Misc.cameraY)
        shifted = not (near(x,15) and near(y,20))
        Misc.MoveCamera(-5,2)
    elseif Time.frameCount == 2 then
        assert(math.abs(Time.mult - 0.5) < 1e-9)
        assert(NewAudio.GetPlayTime("test") == t)
        NewAudio.Unpause("test")
    elseif Time.frameCount == 3 then
        assert(NewAudio.GetPlayTime("test") ~= t)
        NewAudio.StopAll()
        assert(NewAudio.isStopped("test"))
        NewAudio.DestroyChannel("test")
        assert(not NewAudio.Exists("test"))
    end
    if Time.frameCount >= 2 and Time.frameCount <= 4 then
        assert(math.abs(Misc.cameraX-10)<=5.0001 and math.abs(Misc.cameraY-22)<=5.0001)
        assert(near(Misc.debuggerX,620) and near(Misc.debuggerY,480))
        shifted = shifted or not (near(Misc.cameraX,10) and near(Misc.cameraY,22))
    elseif Time.frameCount == 5 then
        assert(shifted and near(Misc.cameraX,10) and near(Misc.cameraY,22), "camera shake did not run and restore its offset")
        Misc.ShakeScreen(40,5)
    elseif Time.frameCount == 6 then
        Misc.StopShake()
        Misc.ShakeScreen(40,50)
    elseif Time.frameCount == 7 then
        assert(near(Misc.cameraX,10) and near(Misc.cameraY,22), "stopped shake restarted before cleanup")
        EndWave()
    end
end
function EndingWave() assert(Time.frameCount == 7) end
