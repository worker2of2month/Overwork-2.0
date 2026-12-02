local runtime=getmetatable(_ENV).__index
local function fail() error("text from before death ran after the lethal command") end
function EventPage0()
    runtime.AfterLethal=fail
end
function EventPage1()
    runtime.Input=setmetatable({}, {__index=function(_,key)
        return key=="Confirm" and Time.frameCount%6==0 and 1 or 0
    end})
    if GetGlobal("awaitTextRespawn") then
        assert(Player.GetHP()==7 and not runtime.oldSign.isactive)
        General.SetDialog("[instant]Back at the checkpoint.")
        print("lethal dialogue restored the checkpoint and discarded the old text")
        Misc.DestroyWindow()
        return
    end
    Player.SetHP(7)
    General.Save(true)
    SetGlobal("awaitTextRespawn",true)
    runtime.oldSign=CreateText("[w:90][func:AfterLethal]",{50,60},240)
    General.SetDialog("[w:2][instant:allowcommand][health:-7,killable][func:AfterLethal]")
    fail()
end
