function EventPage0() end

function EventPage1()
    General.SetDialog({
        "[novoice][speed:4]A[mugshot:{Punder/normal,Punder/veryHappy,0.1}]BCD[mugshot:null][next]",
        "[novoice][speed:4]E[mugshot:Punder/intimidated]F[next]",
        "[instant:allowcommand]G[next]"
    }, false, {
        {"Punder/normal","Punder/veryHappy",0.1,"Punder/shocked"},
        "null",
        "Punder/normal"
    }, true)
    print("static and animated portraits completed")
end
