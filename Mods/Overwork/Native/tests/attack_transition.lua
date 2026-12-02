enemies = {"Asgore"}
enemypositions = {{0, 0}}
arenasize = {130, 100}
local create = CreateSprite
local target, reticle, sawFade, beforeMove
function CreateSprite(image, ...)
    local sprite = create(image, ...)
    if image == "UI/Battle/spr_target_0" then target = sprite end
    if image == "UI/Battle/spr_targetchoice_0" then reticle = sprite end
    return sprite
end
function EncounterStarting()
    Input = {Confirm=0}
    enemies[1].currentdialogue = {"[instant]Wait here."}
    State("NONE")
end
function EnemyDialogueStarting()
    assert(Arena.width == 130 and Arena.height == 100 and Arena.isResizing)
    assert(Player.absx == 320 and Player.absy == 160)
end
function Update()
    local frame = Time.frameCount
    if frame == 40 then
        State("ATTACKING")
    elseif frame == 42 then
        assert(target.isactive and reticle.isactive)
        Input.Confirm = 1
    elseif frame == 43 then
        Input.Confirm = 0
        local offset = reticle.absx - target.absx
        local width, height = Arena.currentwidth, Arena.currentheight
        Arena.MoveAndResize(30, 10, width - 20, height + 16, false, true)
        assert(target.absx == Arena.currentx and target.absy == Arena.currenty + Arena.currentheight/2,
               "the stopped meter must follow an immediate arena move and resize")
        assert(reticle.absx == target.absx + offset and reticle.absy == target.absy)
        Arena.MoveAndResize(-30, -10, width, height, false, true)
        State("ENEMYDIALOGUE")
    elseif frame > 43 and GetCurrentState() == "ENEMYDIALOGUE" then
        assert(not reticle.isactive)
        if target.isactive then
            assert(math.abs(target.absy - (Arena.currenty + Arena.currentheight/2)) < .0001,
                   "the fading meter must stay centered inside the shrinking arena")
            assert(target.alpha > 0 and target.alpha < 1)
            sawFade = true
        elseif beforeMove then
            assert(math.abs(Arena.currentx-beforeMove-500*Time.dt) < .0001)
            print("attack target faded with arena")
            State("DONE")
        elseif not Arena.isResizing then
            assert(sawFade)
            beforeMove=Arena.currentx
            Arena.Move(50,0,false,false)
        end
    end
end
