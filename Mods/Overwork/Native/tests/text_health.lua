local world = Event ~= nil
local function hp() return world and Player.GetHP() or Player.hp end
local text
local function command(tag, expected, sound)
    NewAudio.StopAll()
    text.SetText("[instant:allowcommand][health:" .. tag .. "]")
    assert(hp() == expected, tag .. " gave " .. hp())
    if sound then assert(NewAudio.GetAudioName("CollisionSoundChannel1") == "sound:" .. sound, tag) end
end
local function check()
    text=CreateText("",{40,180},400)
    Player.ForceHP(20)
    command("Max",20,"healsound")
    command("Max-1, set",19,"hurtsound")
    command(" Max , killable",20,"healsound")
    command("-100",1,"hurtsound")
    command("5, set",5,"healsound")
    command("2,unknown",5)
    command("2.5",5)
    command("oops,set",5)
    Player.ForceHP(30)
    command("3",30,"healsound")
    command("-1",29,"hurtsound")
    command("Max",20,"healsound")
    if world then
        Player.SetHP(.5)
        Player.Hurt(0)
        assert(hp()==.5)
        Player.Hurt(1)
        assert(hp()==1)
    end
    print("health commands and sound verified")
end
if world then
    function EventPage1() check() end
else
    check()
end
