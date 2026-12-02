local effects = {}
local sprites = {}

function effects.create(...)
    local sprite = CreateSprite(...)
    sprites[#sprites + 1] = sprite
    return sprite
end

function effects.clear()
    for _, sprite in ipairs(sprites) do
        if sprite.isactive then sprite.Remove() end
    end
    sprites = {}
    if effects.restorePlayer then effects.restorePlayer() end
    Encounter.clearTridentEffects = nil
end

-- A lethal hit discards the wave before its EndingWave callback can run.
Encounter.clearTridentEffects = effects.clear
return effects
