returnscene, returnpos, returndir = "shopdeath", {320,200}, 2
maintalk, buytalk, exittalk = "Welcome.[w:3][health:kill][func:AfterLethal]", "Buy?", {}
buylist={{"Starfait"},{},{0}}
function AfterLethal() error("shop text continued after death") end
function Start()
    SetAlMightyGlobal("enteredDeathShop",true)
    Player.SetGold(2)
    local entered=Time.frameCount
    Input=setmetatable({}, {__index=function(_,key)
        return key=="Confirm" and Time.frameCount-entered>150 and Time.frameCount%6==0 and 1 or 0
    end})
end
