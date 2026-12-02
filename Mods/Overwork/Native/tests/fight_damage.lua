enemies = {"Asgore", "Asgore", "Asgore"}
enemypositions = {{-120, 0}, {0, 10}, {120, 0}}
local labels, widths, outlines, labelY = {}, {}, {}, {}
local candidates, appliedAt = {}, nil
local damage = {14, 0, -7}
local colors = {{255, 0, 0}, {18, 52, 86}, {0, 255, 0}}
local make = CreateText
local makeSprite = CreateSprite

function CreateSprite(image, ...)
    local sprite = makeSprite(image, ...)
    if image == "bar-px" or image == "px" then candidates[#candidates+1] = sprite end
    return sprite
end

function CreateText(text, ...)
    local label = make(text, ...)
    if type(text) == "string" and text:find("[font:uidamagetext]", 1, true) then
        labels[#labels + 1] = label
    end
    return label
end

function EncounterStarting()
    State("NONE")
    Player.SetAttackAnim({"px", "empty"}, 1/60)
    enemies[2].defensemisstext = "[font:sans][color:123456]Я!"
    for i, enemy in ipairs(enemies) do
        assert(enemy.monstersprite.layer == "specialEnemyLayer")
        enemy.Call("SetDamageUIOffset", {11, 4})
        enemy.HandleAttack = function(d)
            assert(d == damage[i] and enemy.hp == 1000 - d)
            local label = labels[i]
            local letters = label.GetLetters()
            assert(#letters == 2)
            for channel = 1, 3 do
                assert(letters[1].color32[channel] == colors[i][channel])
            end
            widths[i] = label.GetTextWidth()
            assert(label.absx == enemy.monstersprite.absx + 11 - widths[i]/2)
            appliedAt = Time.frameCount
            labelY[i] = label.absy
            if d ~= 0 then
                for _, sprite in ipairs(candidates) do
                    if sprite.isactive and sprite.height * sprite.yscale == 15 and
                       math.abs(sprite.absx - (enemy.monstersprite.absx+10)) < .001 then
                        outlines[i] = sprite
                    end
                end
                assert(outlines[i], "the strike should create an outlined life bar on its target")
            end
        end
        Player.ForceAttack(i, damage[i])
    end
end

function Update()
    if appliedAt and Time.frameCount == appliedAt+2 then
        assert(labels[1].absy == labelY[1], "damage numbers rose before the shake started")
    elseif Time.frameCount == 12 then
        assert(#labels == 3)
        for i, label in ipairs(labels) do
            local x, y = label.absx, label.absy
            enemies[i].Call("Move", {6, 9})
            assert(label.absx == x + 6 and label.absy == y + 9)
            if outlines[i] then
                local root, bar = enemies[i].monstersprite, outlines[i]
                local dx, dy = bar.absx-root.absx, bar.absy-root.absy
                root.rotation = 90
                assert(math.abs(bar.absx-(root.absx-dy)) < .001 and math.abs(bar.absy-(root.absy+dx)) < .001)
                root.rotation = 0
            end
        end
    elseif Time.frameCount == 115 then
        for _, label in ipairs(labels) do assert(not label.isactive) end
        assert(not outlines[1].isactive and not outlines[3].isactive)
        print("damage, styled defense miss and healing labels verified")
        State("DONE")
    end
end
