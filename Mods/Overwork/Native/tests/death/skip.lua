enemies = {}
deathtext = {"[w:999]Wait for the player."}
local attempts = 0
local skipFrame, activeText

function EncounterStarting()
    Input = setmetatable({}, {__index = function(_, key)
        if key ~= "Menu" then return 0 end
        return Time.frameCount == skipFrame and 1 or 2
    end})
end

function Update()
    if GetCurrentState() ~= "ACTIONSELECT" then return end
    if attempts > 0 then
        assert(Time.frameCount == skipFrame + 1 and Player.sprite.alpha == 1)
        if attempts == 2 then
            assert(activeText and not activeText.isactive)
            DEBUG("skipped both revivals")
            State("DONE")
            return
        end
    end
    attempts = attempts + 1
    skipFrame = Time.frameCount + (attempts == 1 and 2 or 370)
    Player.hp = 1
    Player.ForceHP(0)
    revive = true
end

function OnTextAdvance(text, finished)
    if attempts == 2 and text.y == 332 then
        assert(not finished)
        activeText = text
    end
end
